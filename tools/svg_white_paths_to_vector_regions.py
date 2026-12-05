#!/usr/bin/env python3
"""Build *_vector_regions.json from explicit #FFFFFF SVG paths (no raster trace).

Usage:
  python tools/svg_white_paths_to_vector_regions.py path/to/page.svg
  python tools/svg_white_paths_to_vector_regions.py path/to/page.svg --preview
  python tools/svg_white_paths_to_vector_regions.py path/to/page.svg --compare-preview
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
from pathlib import Path

import cv2
import numpy as np
from svgpathtools import svg2paths2

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from svg_regions import _parse_view_box, rasterize_svg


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
    m = re.match(
        r"rgb\(\s*([0-9.]+)%?\s*,\s*([0-9.]+)%?\s*,\s*([0-9.]+)%?\s*\)", v
    )
    if m:
        parts = [float(m.group(i)) for i in range(1, 4)]
        if "%" in v or max(parts) <= 100:
            parts = [p * 255 / 100 for p in parts]
        return (int(round(parts[0])), int(round(parts[1])), int(round(parts[2])))
    return None


def _luminance(r: int, g: int, b: int) -> float:
    return 0.299 * r + 0.587 * g + 0.114 * b


def _is_paper_fill(attr: dict, *, paper_min_lum: float = 250.0) -> bool:
    fill = attr.get("fill") or ""
    if not fill and "style" in attr:
        m = re.search(r"\bfill\s*:\s*([^;\"']+)", attr["style"], re.I)
        if m:
            fill = m.group(1).strip()
    rgb = _parse_rgb(fill)
    if rgb is None:
        return False
    return _luminance(*rgb) >= paper_min_lum


def _flatten_subpath(subpath, step: float) -> list[list[int]]:
    ring: list[list[int]] = []
    for seg in subpath:
        length = float(seg.length(error=1e-3))
        n = max(2, int(math.ceil(length / step)) + 1)
        for i in range(n):
            t = i / (n - 1) if n > 1 else 0.0
            z = seg.point(t)
            x, y = int(round(z.real)), int(round(z.imag))
            if ring and ring[-1][0] == x and ring[-1][1] == y:
                continue
            ring.append([x, y])
    return ring if len(ring) >= 3 else []


def process_svg_white_paths(
    svg_path: Path,
    *,
    sample_step: float = 3.0,
    min_region_area: float = 64.0,
    paper_min_lum: float = 250.0,
) -> dict:
    _, _, vb_w, vb_h = _parse_view_box(svg_path)
    width = max(1, int(round(vb_w)))
    height = max(1, int(round(vb_h)))

    paths, attrs, _ = svg2paths2(str(svg_path.resolve()))
    raw_regions: list[dict] = []

    for path, attr in zip(paths, attrs):
        if not _is_paper_fill(attr, paper_min_lum=paper_min_lum):
            continue
        subpaths: list[list[list[int]]] = []
        for sub in path.continuous_subpaths():
            ring = _flatten_subpath(sub, sample_step)
            if ring:
                subpaths.append(ring)
        if not subpaths:
            continue

        xs = [x for ring in subpaths for x, _y in ring]
        ys = [y for ring in subpaths for _x, y in ring]
        bw = max(xs) - min(xs) + 1
        bh = max(ys) - min(ys) + 1
        area = bw * bh
        if area < min_region_area:
            continue
        raw_regions.append(
            {
                "bbox": [min(xs), min(ys), bw, bh],
                "area": area,
                "subpaths": subpaths,
            }
        )

    # Largest first (background), same spirit as connected-components ordering.
    raw_regions.sort(key=lambda r: r["area"], reverse=True)

    regions: list[dict] = []
    for i, reg in enumerate(raw_regions, start=1):
        regions.append(
            {
                "id": i,
                "bbox": reg["bbox"],
                "subpaths": reg["subpaths"],
            }
        )

    return {
        "schema": 1,
        "source_svg": str(svg_path.resolve()),
        "source_method": "svg_white_paths",
        "width": width,
        "height": height,
        "region_count": len(regions),
        "grid_cell_size": 128,
        "regions": regions,
    }


def default_output(svg_path: Path) -> Path:
    return Path(f"{svg_path.with_suffix('')}_vector_regions.json")


def _iter_coloring_svgs(root: Path) -> list[Path]:
    return sorted(
        p
        for p in root.rglob("*.svg")
        if p.is_file()
        and "_mask" not in p.stem
        and not p.name.startswith(".")
        and "Test" not in p.parts
    )


def convert_one(
    svg_path: Path,
    *,
    sample_step: float,
    min_region_area: float,
    out_path: Path | None,
) -> bool:
    try:
        payload = process_svg_white_paths(
            svg_path,
            sample_step=sample_step,
            min_region_area=min_region_area,
        )
        if payload["region_count"] <= 0:
            print(f"SKIP {svg_path}: no white fill paths", file=sys.stderr)
            return False
        out = out_path or default_output(svg_path)
        write_json(payload, out)
        return True
    except Exception as exc:
        print(f"FAILED {svg_path}: {exc}", file=sys.stderr)
        return False


def write_json(payload: dict, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    total_pts = sum(len(sp) for reg in payload["regions"] for sp in reg["subpaths"])
    print(
        f"Wrote {out_path} ({payload['region_count']} regions, "
        f"{total_pts} vertices, method=svg_white_paths)"
    )


def _render_preview(
    svg_path: Path,
    vector_json: Path,
    out_path: Path,
    *,
    raster_size: int = 2048,
    max_out: int = 2400,
    title: str,
) -> None:
    from visualize_vector_regions import composite_line_art, render_region_map

    meta = json.loads(vector_json.read_text(encoding="utf-8"))
    w = int(meta["width"])
    h = int(meta["height"])

    region_map = render_region_map(vector_json, width=w, height=h)
    line_art = rasterize_svg(svg_path, raster_size)
    if line_art.shape[0] != h or line_art.shape[1] != w:
        line_art = cv2.resize(line_art, (w, h), interpolation=cv2.INTER_AREA)
    overlay = composite_line_art(region_map, line_art)

    gap = max(8, w // 128)
    combined = np.full((h, w * 2 + gap, 3), 255, dtype=np.uint8)
    combined[:, :w] = cv2.cvtColor(region_map, cv2.COLOR_RGB2BGR)
    combined[:, w + gap :] = cv2.cvtColor(overlay, cv2.COLOR_RGB2BGR)

    title_h = max(48, h // 24)
    banner = np.full((title_h, combined.shape[1], 3), 245, dtype=np.uint8)
    font = cv2.FONT_HERSHEY_SIMPLEX
    fs = title_h / 64
    cv2.putText(
        banner,
        title,
        (12, int(title_h * 0.72)),
        font,
        fs,
        (30, 30, 30),
        max(1, int(fs * 2)),
        cv2.LINE_AA,
    )
    out_img = np.vstack([banner, combined])

    if max_out > 0:
        oh, ow = out_img.shape[:2]
        scale = min(1.0, max_out / max(oh, ow))
        if scale < 1.0:
            out_img = cv2.resize(
                out_img,
                (max(1, int(round(ow * scale))), max(1, int(round(oh * scale)))),
                interpolation=cv2.INTER_AREA,
            )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out_path), out_img)
    print(f"Wrote {out_path}")


def _compare_preview(
    svg_path: Path,
    traced_json: Path,
    from_svg_json: Path,
    out_path: Path,
    *,
    raster_size: int = 2048,
    max_out: int = 2400,
) -> None:
    from visualize_vector_regions import composite_line_art, render_region_map

    meta = json.loads(from_svg_json.read_text(encoding="utf-8"))
    w, h = int(meta["width"]), int(meta["height"])

    traced_map = render_region_map(traced_json, width=w, height=h)
    svg_map = render_region_map(from_svg_json, width=w, height=h)
    line_art = rasterize_svg(svg_path, raster_size)
    if line_art.shape[0] != h or line_art.shape[1] != w:
        line_art = cv2.resize(line_art, (w, h), interpolation=cv2.INTER_AREA)

    traced_overlay = composite_line_art(traced_map, line_art)
    svg_overlay = composite_line_art(svg_map, line_art)

    gap = max(8, w // 128)
    combined = np.full((h * 2 + gap, w * 2 + gap, 3), 255, dtype=np.uint8)
    combined[:h, :w] = cv2.cvtColor(traced_map, cv2.COLOR_RGB2BGR)
    combined[:h, w + gap : w + gap + w] = cv2.cvtColor(traced_overlay, cv2.COLOR_RGB2BGR)
    combined[h + gap : h + gap + h, :w] = cv2.cvtColor(svg_map, cv2.COLOR_RGB2BGR)
    combined[h + gap : h + gap + h, w + gap : w + gap + w] = cv2.cvtColor(
        svg_overlay, cv2.COLOR_RGB2BGR
    )

    title_h = max(48, h // 24)
    banner = np.full((title_h, combined.shape[1], 3), 245, dtype=np.uint8)
    font = cv2.FONT_HERSHEY_SIMPLEX
    fs = title_h / 64
    cv2.putText(
        banner,
        "Top: raster trace JSON  |  Bottom: SVG #FFFFFF paths  (each: regions | + ink)",
        (12, int(title_h * 0.72)),
        font,
        fs,
        (30, 30, 30),
        max(1, int(fs * 2)),
        cv2.LINE_AA,
    )
    out_img = np.vstack([banner, combined])

    if max_out > 0:
        oh, ow = out_img.shape[:2]
        scale = min(1.0, max_out / max(oh, ow))
        if scale < 1.0:
            out_img = cv2.resize(
                out_img,
                (max(1, int(round(ow * scale))), max(1, int(round(oh * scale)))),
                interpolation=cv2.INTER_AREA,
            )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out_path), out_img)
    print(f"Wrote {out_path}")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Export vector regions from explicit white SVG paths.",
    )
    parser.add_argument("svg", type=Path, nargs="?", help="Coloring page SVG")
    parser.add_argument(
        "--recursive",
        type=Path,
        default=None,
        metavar="DIR",
        help="Convert every *.svg under DIR (e.g. assets/images)",
    )
    parser.add_argument("-o", "--out", type=Path, default=None, help="Output JSON")
    parser.add_argument(
        "--step",
        type=float,
        default=2.0,
        help="Sample SVG curves every N viewBox units (lower = smoother)",
    )
    parser.add_argument("--min-area", type=float, default=64.0)
    parser.add_argument("--preview", action="store_true", help="Write preview PNG")
    parser.add_argument(
        "--compare-preview",
        action="store_true",
        help="Write 2x2 compare vs existing *_vector_regions.json",
    )
    parser.add_argument("--size", type=int, default=2048, help="Line art raster edge")
    parser.add_argument("--max-out", type=int, default=2400, help="Preview max dimension")
    args = parser.parse_args()

    if args.recursive is not None:
        ok = fail = 0
        for svg_path in _iter_coloring_svgs(args.recursive):
            if convert_one(
                svg_path,
                sample_step=args.step,
                min_region_area=args.min_area,
                out_path=None,
            ):
                ok += 1
            else:
                fail += 1
        print(f"Done: {ok} ok, {fail} failed")
        return 0 if fail == 0 else 1

    if args.svg is None:
        parser.error("svg path or --recursive DIR required")
        return 2

    svg_path = args.svg.resolve()
    if not svg_path.is_file():
        print(f"Missing SVG: {svg_path}", file=sys.stderr)
        return 1

    if not convert_one(
        svg_path,
        sample_step=args.step,
        min_region_area=args.min_area,
        out_path=args.out,
    ):
        return 1

    out_json = args.out or default_output(svg_path)
    stem = svg_path.with_suffix("")
    if args.preview:
        _render_preview(
            svg_path,
            out_json,
            Path(f"{stem}_vector_regions_preview_from_svg.png"),
            raster_size=args.size,
            max_out=args.max_out,
            title="SVG #FFFFFF paths -> regions  |  same + line art (no raster trace)",
        )

    if args.compare_preview:
        traced = Path(f"{stem}_vector_regions.json")
        if not traced.is_file():
            print(f"Missing traced JSON for compare: {traced}", file=sys.stderr)
            return 1
        _compare_preview(
            svg_path,
            traced,
            out_json,
            Path(f"{stem}_vector_regions_preview_compare.png"),
            raster_size=args.size,
            max_out=args.max_out,
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
