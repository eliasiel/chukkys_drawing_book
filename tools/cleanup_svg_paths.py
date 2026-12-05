#!/usr/bin/env python3
"""Automatic SVG path cleanup for coloring pages (join / close / normalize).

Uses svgpathtools for path geometry; optional shapely validates paper polygons.

Typical fixes:
  • Normalize fills to #FFFFFF (paper) and #000000 (ink)
  • Close nearly-closed subpaths (Illustrator "Close Path" within tolerance)
  • Join ink paths whose endpoints meet (Join Paths)
  • Drop degenerate sliver paths
  • Snap coordinates to reduce noise
  • Report self-intersections on paper regions (shapely)
  • Repair invalid paper polygons with shapely make_valid (--repair-paper)

Usage:
  python tools/cleanup_svg_paths.py assets/images/Holidays/coloring-page-of-santa-claus-carrying-a-big-sack-o.svg
  python tools/cleanup_svg_paths.py page.svg --preview --backup
  python tools/cleanup_svg_paths.py page.svg --in-place
"""

from __future__ import annotations

import argparse
import json
import math
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from svgpathtools import CubicBezier, Line, Path as SvgPath, QuadraticBezier, svg2paths2, wsvg

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from normalize_svg import normalize_svg_tree  # noqa: E402
from svg_regions import rasterize_svg  # noqa: E402

try:
    from shapely.geometry import GeometryCollection, MultiPolygon, Polygon
    from shapely.validation import explain_validity, make_valid

    _HAS_SHAPELY = True
except ImportError:
    _HAS_SHAPELY = False


SVG_NS = "http://www.w3.org/2000/svg"
FILL_ATTR_RE = re.compile(r"\bfill\s*:\s*([^;\"']+)", re.I)


def _parse_rgb(value: str) -> tuple[int, int, int] | None:
    v = value.strip().lower()
    if v in ("none", "transparent"):
        return None
    if v == "white":
        return (255, 255, 255)
    if v == "black":
        return (0, 0, 0)
    if v.startswith("#"):
        h = v[1:]
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        if len(h) == 6:
            try:
                return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
            except ValueError:
                return None
    return None


def _luminance(r: int, g: int, b: int) -> float:
    return 0.299 * r + 0.587 * g + 0.114 * b


def _fill_kind(attr: dict, *, paper_min_lum: float, ink_max_lum: float) -> str:
    fill = attr.get("fill") or ""
    if not fill and "style" in attr:
        m = FILL_ATTR_RE.search(attr["style"])
        if m:
            fill = m.group(1).strip()
    rgb = _parse_rgb(fill)
    if rgb is None:
        return "ink"
    lum = _luminance(*rgb)
    if lum >= paper_min_lum:
        return "paper"
    return "ink"


def _path_bbox_area(path: SvgPath) -> float:
    if len(path) == 0:
        return 0.0
    xmin, xmax, ymin, ymax = path.bbox()
    return max(0.0, xmax - xmin) * max(0.0, ymax - ymin)


def _snap_complex(z: complex, grid: float) -> complex:
    if grid <= 0:
        return z
    return complex(round(z.real / grid) * grid, round(z.imag / grid) * grid)


def _snap_path(path: SvgPath, grid: float) -> SvgPath:
    if grid <= 0:
        return path
    segs = []
    for seg in path:
        if isinstance(seg, Line):
            segs.append(Line(_snap_complex(seg.start, grid), _snap_complex(seg.end, grid)))
        elif isinstance(seg, QuadraticBezier):
            segs.append(
                QuadraticBezier(
                    _snap_complex(seg.start, grid),
                    _snap_complex(seg.control, grid),
                    _snap_complex(seg.end, grid),
                )
            )
        elif isinstance(seg, CubicBezier):
            segs.append(
                CubicBezier(
                    _snap_complex(seg.start, grid),
                    _snap_complex(seg.control1, grid),
                    _snap_complex(seg.control2, grid),
                    _snap_complex(seg.end, grid),
                )
            )
        else:
            segs.append(seg)
    return SvgPath(*segs)


def _close_if_near(path: SvgPath, tol: float) -> tuple[SvgPath, bool]:
    if len(path) == 0 or path.isclosed():
        return path, False
    if abs(path.start - path.end) <= tol:
        return SvgPath(*path, Line(path.end, path.start)), True
    return path, False


def _flatten_ring(path: SvgPath, step: float = 4.0) -> list[tuple[float, float]]:
    ring: list[tuple[float, float]] = []
    for sub in path.continuous_subpaths():
        for seg in sub:
            length = float(seg.length(error=1e-3))
            n = max(2, int(math.ceil(length / step)) + 1)
            for i in range(n):
                t = i / (n - 1) if n > 1 else 0.0
                z = seg.point(t)
                pt = (float(z.real), float(z.imag))
                if ring and ring[-1] == pt:
                    continue
                ring.append(pt)
    return ring


@dataclass
class CleanupStats:
    paper_paths: int = 0
    ink_paths: int = 0
    closed_gaps: int = 0
    ink_joined: int = 0
    dropped_slivers: int = 0
    snapped: int = 0
    invalid_paper: list[int] = field(default_factory=list)
    self_intersect_paper: list[int] = field(default_factory=list)
    repaired_paper: int = 0
    paper_paths_added: int = 0


def _join_ink_in_order(
    ordered: list[tuple[SvgPath, dict, str]],
    tol: float,
) -> tuple[list[tuple[SvgPath, dict, str]], int]:
    """Join touching ink paths without changing z-order (first path in group wins)."""
    ink_positions = [i for i, (_, _, kind) in enumerate(ordered) if kind == "ink"]
    if len(ink_positions) <= 1 or tol <= 0:
        return ordered, 0

    n = len(ink_positions)
    parent = list(range(n))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def union(a: int, b: int) -> None:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra

    for i in range(n):
        si, ei = ordered[ink_positions[i]][0].start, ordered[ink_positions[i]][0].end
        for j in range(i + 1, n):
            sj, ej = ordered[ink_positions[j]][0].start, ordered[ink_positions[j]][0].end
            if (
                abs(si - sj) <= tol
                or abs(si - ej) <= tol
                or abs(ei - sj) <= tol
                or abs(ei - ej) <= tol
            ):
                union(i, j)

    groups: dict[int, list[int]] = {}
    for gi in range(n):
        groups.setdefault(find(gi), []).append(ink_positions[gi])

    joined = 0
    remove: set[int] = set()
    for positions in groups.values():
        if len(positions) == 1:
            continue
        joined += len(positions) - 1
        positions.sort()
        keep = positions[0]
        chain = ordered[keep][0]
        used = {keep}
        while len(used) < len(positions):
            end = chain.end
            found = False
            for pos in positions:
                if pos in used:
                    continue
                p = ordered[pos][0]
                if abs(end - p.start) <= tol:
                    chain = SvgPath(*chain, *p)
                    used.add(pos)
                    found = True
                    break
                if abs(end - p.end) <= tol:
                    chain = SvgPath(*chain, *p.reversed())
                    used.add(pos)
                    found = True
                    break
            if not found:
                for pos in positions:
                    if pos not in used:
                        chain = SvgPath(*chain, *ordered[pos][0])
                        used.add(pos)
                        break
        _, attr, kind = ordered[keep]
        ordered[keep] = (chain, attr, kind)
        remove.update(p for p in positions if p != keep)

    if not remove:
        return ordered, joined
    return [item for i, item in enumerate(ordered) if i not in remove], joined


def _polygons_from_geom(geom) -> list[Polygon]:
    if geom.is_empty:
        return []
    if isinstance(geom, Polygon):
        return [geom] if geom.area > 0 else []
    if isinstance(geom, MultiPolygon):
        return [p for p in geom.geoms if not p.is_empty and p.area > 0]
    if isinstance(geom, GeometryCollection):
        out: list[Polygon] = []
        for g in geom.geoms:
            out.extend(_polygons_from_geom(g))
        return out
    return []


def _ring_to_svg_path(coords) -> SvgPath:
    pts = [(float(x), float(y)) for x, y in coords]
    if len(pts) < 3:
        return SvgPath()
    if pts[0] != pts[-1]:
        pts.append(pts[0])
    segs = [
        Line(complex(a[0], a[1]), complex(b[0], b[1]))
        for a, b in zip(pts[:-1], pts[1:])
    ]
    return SvgPath(*segs)


def _polygon_to_svg_path(poly: Polygon) -> SvgPath:
    combined = SvgPath()
    for ring in (poly.exterior, *poly.interiors):
        part = _ring_to_svg_path(ring.coords)
        if len(part) > 0:
            combined = SvgPath(*combined, *part)
    return combined


def _repair_paper_in_order(
    ordered: list[tuple[SvgPath, dict, str]],
    stats: CleanupStats,
    *,
    min_area: float,
    flatten_step: float,
) -> list[tuple[SvgPath, dict, str]]:
    if not _HAS_SHAPELY:
        return ordered

    repaired: list[tuple[SvgPath, dict, str]] = []
    paper_idx = 0
    for path, attr, kind in ordered:
        if kind != "paper":
            repaired.append((path, attr, kind))
            continue

        ring = _flatten_ring(path, step=flatten_step)
        if len(ring) < 4:
            repaired.append((path, attr, kind))
            paper_idx += 1
            continue

        poly = Polygon(ring)
        if poly.is_valid and poly.area >= min_area:
            repaired.append((path, attr, kind))
            paper_idx += 1
            continue

        stats.invalid_paper.append(paper_idx)
        if "Self-intersection" in explain_validity(poly):
            stats.self_intersect_paper.append(paper_idx)

        valid_geom = make_valid(poly)
        polys = _polygons_from_geom(valid_geom)
        polys = [p for p in polys if p.area >= min_area]
        if not polys:
            repaired.append((path, attr, kind))
            paper_idx += 1
            continue

        stats.repaired_paper += 1
        if len(polys) > 1:
            stats.paper_paths_added += len(polys) - 1

        for i, fixed in enumerate(polys):
            new_path = _polygon_to_svg_path(fixed)
            if len(new_path) == 0:
                continue
            repaired.append((new_path, dict(attr) if i > 0 else attr, kind))
        paper_idx += 1

    return repaired


def _check_paper_shapely(path: SvgPath, idx: int, stats: CleanupStats) -> None:
    if not _HAS_SHAPELY:
        return
    ring = _flatten_ring(path)
    if len(ring) < 4:
        return
    poly = Polygon(ring)
    if not poly.is_valid:
        stats.invalid_paper.append(idx)
        if "Self-intersection" in explain_validity(poly):
            stats.self_intersect_paper.append(idx)
        make_valid(poly)


def cleanup_paths(
    paths: list[SvgPath],
    attrs: list[dict],
    *,
    join_tol: float,
    close_tol: float,
    snap_grid: float,
    min_area: float,
    paper_min_lum: float,
    ink_max_lum: float,
    check_shapely: bool,
    repair_paper: bool,
) -> tuple[list[SvgPath], list[dict], CleanupStats]:
    stats = CleanupStats()
    ordered: list[tuple[SvgPath, dict, str]] = []

    for path, attr in zip(paths, attrs):
        if _path_bbox_area(path) < min_area:
            stats.dropped_slivers += 1
            continue
        if snap_grid > 0:
            path = _snap_path(path, snap_grid)
            stats.snapped += 1
        path, closed = _close_if_near(path, close_tol)
        if closed:
            stats.closed_gaps += 1
        kind = _fill_kind(attr, paper_min_lum=paper_min_lum, ink_max_lum=ink_max_lum)
        if kind == "paper":
            stats.paper_paths += 1
        else:
            stats.ink_paths += 1
        ordered.append((path, dict(attr), kind))

    ordered, joined = _join_ink_in_order(ordered, join_tol)
    stats.ink_joined = joined

    if repair_paper and _HAS_SHAPELY:
        ordered = _repair_paper_in_order(
            ordered,
            stats,
            min_area=min_area,
            flatten_step=4.0,
        )
    elif check_shapely:
        paper_idx = 0
        for path, _, kind in ordered:
            if kind == "paper":
                _check_paper_shapely(path, paper_idx, stats)
                paper_idx += 1

    out_paths = [p for p, _, _ in ordered]
    out_attrs = [a for _, a, _ in ordered]
    return out_paths, out_attrs, stats


def _read_svg_meta(svg_path: Path) -> dict[str, str]:
    root = ET.fromstring(svg_path.read_text(encoding="utf-8", errors="replace"))
    if root.tag.split("}")[-1] != "svg":
        return {}
    return {k: root.get(k) for k in ("width", "height", "viewBox") if root.get(k)}


def cleanup_file(
    svg_path: Path,
    out_path: Path,
    *,
    join_tol: float,
    close_tol: float,
    snap_grid: float,
    min_area: float,
    paper_min_lum: float,
    ink_max_lum: float,
    normalize: bool,
    check_shapely: bool,
    repair_paper: bool,
    dry_run: bool,
) -> CleanupStats:
    paths, attrs, _ = svg2paths2(str(svg_path.resolve()))
    cleaned_paths, cleaned_attrs, stats = cleanup_paths(
        paths,
        attrs,
        join_tol=join_tol,
        close_tol=close_tol,
        snap_grid=snap_grid,
        min_area=min_area,
        paper_min_lum=paper_min_lum,
        ink_max_lum=ink_max_lum,
        check_shapely=check_shapely,
        repair_paper=repair_paper,
    )
    if dry_run:
        return stats

    wsvg(
        cleaned_paths,
        attributes=cleaned_attrs,
        svg_attributes={"xmlns": SVG_NS, "version": "1.1", **_read_svg_meta(svg_path)},
        filename=str(out_path),
    )
    if normalize:
        tree = ET.parse(out_path)
        normalize_svg_tree(tree.getroot(), paper_min_lum=paper_min_lum, ink_max_lum=ink_max_lum)
        tree.write(out_path, encoding="utf-8", xml_declaration=True)
    return stats


def _compare_preview(original: Path, cleaned: Path, out_png: Path, *, raster_size: int = 2048) -> None:
    import cv2

    a = rasterize_svg(original, raster_size)
    b = rasterize_svg(cleaned, raster_size)
    h, w = max(a.shape[0], b.shape[0]), max(a.shape[1], b.shape[1])

    def pad(img: np.ndarray) -> np.ndarray:
        out = np.full((h, w, 3), 255, dtype=np.uint8)
        out[: img.shape[0], : img.shape[1]] = img
        return out

    a, b = pad(a), pad(b)
    diff = np.clip(cv2.absdiff(a, b).astype(np.int16) * 4, 0, 255).astype(np.uint8)
    label_h = 48
    canvas = np.full((h * 2 + label_h * 2 + 8, w, 3), 255, dtype=np.uint8)
    canvas[label_h : label_h + h, :w] = a
    canvas[label_h + h + label_h : label_h + h + label_h + h, :w] = b
    canvas[-8:, :w] = diff[:8]
    cv2.putText(canvas, "ORIGINAL", (12, 32), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (0, 0, 0), 2)
    cv2.putText(canvas, "CLEANED", (12, h + label_h + 32), cv2.FONT_HERSHEY_SIMPLEX, 1.0, (0, 0, 0), 2)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out_png), cv2.cvtColor(canvas, cv2.COLOR_RGB2BGR))
    print(f"Preview -> {out_png}")


def _region_counts(svg_path: Path) -> int | None:
    vjson = Path(f"{svg_path.with_suffix('')}_vector_regions.json")
    if vjson.is_file():
        meta = json.loads(vjson.read_text(encoding="utf-8"))
        return int(meta.get("region_count", len(meta.get("regions", []))))
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Join/close/normalize coloring-page SVG paths.")
    parser.add_argument("svg", type=Path)
    parser.add_argument("-o", "--out", type=Path, default=None)
    parser.add_argument("--in-place", action="store_true")
    parser.add_argument("--join-tol", type=float, default=4.0)
    parser.add_argument("--close-tol", type=float, default=4.0)
    parser.add_argument("--snap-grid", type=float, default=0.0, help="Snap coords (0=off)")
    parser.add_argument("--min-area", type=float, default=32.0)
    parser.add_argument("--no-normalize", action="store_true")
    parser.add_argument("--no-shapely", action="store_true")
    parser.add_argument(
        "--repair-paper",
        action="store_true",
        help="Rewrite invalid paper paths with shapely make_valid (can greatly increase SVG size)",
    )
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--backup", action="store_true")
    args = parser.parse_args()

    svg_path = args.svg.resolve()
    if not svg_path.is_file():
        print(f"Missing: {svg_path}", file=sys.stderr)
        return 1

    if args.in_place:
        out_path = svg_path
        if not args.dry_run and args.backup:
            bak = svg_path.with_suffix(svg_path.suffix + ".bak")
            shutil.copy2(svg_path, bak)
            print(f"Backup -> {bak.name}")
    else:
        out_path = args.out or svg_path.with_name(f"{svg_path.stem}_cleaned.svg")

    check_shapely = not args.no_shapely and _HAS_SHAPELY
    repair_paper = args.repair_paper and _HAS_SHAPELY
    if args.repair_paper and not _HAS_SHAPELY:
        print("Warning: shapely not installed; paper repair skipped", file=sys.stderr)
    before_paths, _, _ = svg2paths2(str(svg_path))
    before_regions = _region_counts(svg_path)

    stats = cleanup_file(
        svg_path,
        out_path,
        join_tol=args.join_tol,
        close_tol=args.close_tol,
        snap_grid=args.snap_grid,
        min_area=args.min_area,
        paper_min_lum=250.0,
        ink_max_lum=40.0,
        normalize=not args.no_normalize,
        check_shapely=check_shapely,
        repair_paper=repair_paper,
        dry_run=args.dry_run,
    )

    after_count = len(svg2paths2(str(out_path))[0]) if not args.dry_run else None
    print(f"\n{svg_path.name}")
    print(f"  paths: {len(before_paths)} -> {after_count if after_count is not None else '?'}")
    print(f"  paper: {stats.paper_paths}  ink: {stats.ink_paths}")
    print(
        f"  closed: {stats.closed_gaps}  joined: {stats.ink_joined}  "
        f"dropped: {stats.dropped_slivers}  snapped: {stats.snapped}"
    )
    if check_shapely or repair_paper:
        print(
            f"  invalid paper: {len(stats.invalid_paper)}  "
            f"self-intersect: {len(stats.self_intersect_paper)}  "
            f"repaired: {stats.repaired_paper}  "
            f"paper paths added: {stats.paper_paths_added}"
        )
    if before_regions is not None:
        print(f"  vector_regions (existing): {before_regions}")

    if not args.dry_run:
        print(f"  wrote -> {out_path}")
        if args.preview:
            _compare_preview(svg_path, out_path, out_path.with_name(f"{svg_path.stem}_cleanup_preview.png"))
        print(
            "\nRegenerate regions:\n"
            f'  python tools/svg_white_paths_to_vector_regions.py "{out_path}" --preview'
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
