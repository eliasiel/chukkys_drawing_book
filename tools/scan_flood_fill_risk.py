#!/usr/bin/env python3
"""Scan shipped SVGs for flood-fill risk (gaps, bleed, thin barriers, odd fills).

Usage:
  python tools/scan_flood_fill_risk.py
  python tools/scan_flood_fill_risk.py --dir assets/HQ
  python tools/scan_flood_fill_risk.py --json report.json
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import deque
from dataclasses import asdict, dataclass, field
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from svg_regions import rasterize_svg  # noqa: E402

# Match [UIConfig.floodFillBarrierLuminanceMax].
BARRIER_LUM_MAX = 76
# Fraction of canvas filled from an interior seed → likely open path / big gap.
BLEED_AREA_RATIO = 0.55
# Connected paper component smaller than this is hard to tap.
TINY_REGION_PX = 120
# Gray fringe (AA) as fraction of non-ink pixels.
GRAY_FRINGE_WARN = 0.045
# 1-pixel barrier segments as fraction of ink perimeter.
THIN_BARRIER_WARN = 0.12

PAPER_RGB = (254, 254, 254)
INK_RGB = (29, 28, 29)

FILL_HEX_RE = re.compile(
    r'\bfill\s*=\s*["\']([^"\']+)["\']', re.I
)
NON_STANDARD_FILL = re.compile(
    r'\bfill\s*=\s*["\'](?!#(?:FEFEFE|FFFFFF|1D1C1D|252323|000000|000|none|transparent))[^"\']+["\']',
    re.I,
)
STANDARD_FILLS = {
    "#FEFEFE", "#FFFFFF", "#1D1C1D", "#252323", "#000000", "#000",
    "NONE", "TRANSPARENT", "WHITE",
}


@dataclass
class SvgRiskReport:
    path: str
    theme: str
    width: int
    height: int
    issues: list[str] = field(default_factory=list)
    severity: str = "ok"  # ok | warn | bad
    bleed_ratio_max: float = 0.0
    tiny_regions: int = 0
    gray_fringe_ratio: float = 0.0
    thin_barrier_ratio: float = 0.0
    region_count: int = 0
    path_count: int = 0


def _lum(r: np.ndarray, g: np.ndarray, b: np.ndarray) -> np.ndarray:
    return ((0.299 * r + 0.587 * g + 0.114 * b).astype(np.float32))


def _is_ink(px: np.ndarray) -> np.ndarray:
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    return _lum(r, g, b) < BARRIER_LUM_MAX


def _is_paper(px: np.ndarray) -> np.ndarray:
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    lum = _lum(r, g, b)
    return lum >= BARRIER_LUM_MAX


def _structural_issues(text: str) -> list[str]:
    issues: list[str] = []
    if re.search(r"<(?:line|polyline)\b", text, re.I):
        issues.append("open line/polyline elements")
    if re.search(r"<image\b", text, re.I):
        issues.append("embedded raster image")
    if re.search(r"<(?:filter|mask|clipPath)\b", text, re.I):
        issues.append("filter/mask/clipPath (render ambiguity)")
    if re.search(r"url\s*\(\s*#", text, re.I):
        issues.append("gradient/pattern/url fill")
    if re.search(r"\b(?:fill-opacity|stroke-opacity|opacity)\s*=\s*[\"']0\.", text, re.I):
        issues.append("partial opacity")
    exotic = set()
    for m in FILL_HEX_RE.finditer(text):
        v = m.group(1).strip().upper()
        if v not in STANDARD_FILLS and not v.startswith("URL("):
            exotic.add(v)
    if exotic:
        issues.append(f"exotic fill colors: {', '.join(sorted(exotic)[:5])}")
    if re.search(r'\bfill\s*=\s*["\'](?:#E0E0E0|#808080|#C0C0C0|gray|grey)', text, re.I):
        issues.append("gray pre-filled regions")
    # Stroke-only shapes (classic coloring-book stroke model).
    stroke_only = len(re.findall(r'fill\s*=\s*["\']none["\']', text, re.I))
    if stroke_only >= 3:
        issues.append(f"stroke-only shapes ({stroke_only} fill=none)")
    return issues


def _flood_area(paper: np.ndarray, ink: np.ndarray, sx: int, sy: int) -> int:
    h, w = paper.shape
    if not (0 <= sx < w and 0 <= sy < h):
        return 0
    if ink[sy, sx] or not paper[sy, sx]:
        return 0
    seen = np.zeros((h, w), dtype=np.uint8)
    q: deque[tuple[int, int]] = deque([(sx, sy)])
    seen[sy, sx] = 1
    count = 0
    while q:
        x, y = q.popleft()
        count += 1
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if nx < 0 or ny < 0 or nx >= w or ny >= h:
                continue
            if seen[ny, nx] or ink[ny, nx] or not paper[ny, nx]:
                continue
            seen[ny, nx] = 1
            q.append((nx, ny))
    return count


def _analyze_raster(px: np.ndarray) -> tuple[list[str], dict]:
    issues: list[str] = []
    h, w = px.shape[:2]
    total = h * w
    ink = _is_ink(px)
    paper = _is_paper(px)

    r, g, b = px[..., 0].astype(np.int16), px[..., 1].astype(np.int16), px[..., 2].astype(np.int16)
    lum = _lum(r, g, b)
    gray_fringe = np.sum((lum >= BARRIER_LUM_MAX) & (lum < 240) & paper) / max(1, np.sum(paper))
    if gray_fringe > GRAY_FRINGE_WARN:
        issues.append(f"high anti-alias fringe ({gray_fringe:.1%} of paper)")

    ink_u8 = ink.astype(np.uint8) * 255
    # Erode ink by 1px; pixels that disappear were 1px-thin barriers.
    kernel = np.ones((3, 3), np.uint8)
    eroded = cv2.erode(ink_u8, kernel, iterations=1)
    thin = np.sum((ink_u8 > 0) & (eroded == 0))
    ink_px = max(1, int(np.sum(ink)))
    thin_ratio = thin / ink_px
    if thin_ratio > THIN_BARRIER_WARN:
        issues.append(f"thin 1px barriers ({thin_ratio:.1%} of ink)")

    # Connected paper components.
    paper_u8 = (paper.astype(np.uint8) * 255)
    n_labels, labels, stats, _ = cv2.connectedComponentsWithStats(paper_u8, connectivity=4)
    tiny = 0
    region_count = max(0, n_labels - 1)
    for i in range(1, n_labels):
        area = stats[i, cv2.CC_STAT_AREA]
        if area < TINY_REGION_PX:
            tiny += 1
    if tiny > 8:
        issues.append(f"many tiny fill regions ({tiny} under {TINY_REGION_PX}px)")

    # Test bleed inside non-background paper components (not the outer sky/paper).
    border_touch = np.zeros(n_labels, dtype=bool)
    for i in range(1, n_labels):
        x, y, bw, bh, _area = stats[i]
        if x <= 0 or y <= 0 or x + bw >= w or y + bh >= h:
            border_touch[i] = True

    interior_labels = [
        i for i in range(1, n_labels)
        if not border_touch[i] and stats[i, cv2.CC_STAT_AREA] >= TINY_REGION_PX
    ]
    interior_labels.sort(key=lambda i: stats[i, cv2.CC_STAT_AREA], reverse=True)

    bleed_max = 0.0
    for label_id in interior_labels[:12]:
        cx = stats[label_id, cv2.CC_STAT_LEFT] + stats[label_id, cv2.CC_STAT_WIDTH] // 2
        cy = stats[label_id, cv2.CC_STAT_TOP] + stats[label_id, cv2.CC_STAT_HEIGHT] // 2
        expected = stats[label_id, cv2.CC_STAT_AREA]
        filled = _flood_area(paper, ink, cx, cy)
        ratio = filled / total
        bleed_max = max(bleed_max, ratio)
        # Region should not grow much beyond its own component.
        if filled > expected * 1.35 and filled > total * 0.08:
            issues.append(
                f"interior region {label_id} bleeds ({filled}px vs {expected}px expected)"
            )
            break

    # Background-only bleed check (center) — informational, not flagged unless extreme.
    bg_area = _flood_area(paper, ink, w // 2, h // 2)
    bg_ratio = bg_area / total
    bleed_max = max(bleed_max, bg_ratio)

    stats_out = {
        "bleed_ratio_max": round(bleed_max, 4),
        "tiny_regions": tiny,
        "gray_fringe_ratio": round(float(gray_fringe), 4),
        "thin_barrier_ratio": round(float(thin_ratio), 4),
        "region_count": region_count,
    }
    return issues, stats_out


def scan_svg(svg_path: Path, images_root: Path, raster_size: int) -> SvgRiskReport:
    rel = svg_path.relative_to(images_root)
    theme = rel.parts[0] if len(rel.parts) > 1 else "root"
    text = svg_path.read_text(encoding="utf-8", errors="replace")
    path_count = len(re.findall(r"<path\b", text, re.I))

    report = SvgRiskReport(
        path=str(rel).replace("\\", "/"),
        theme=theme,
        width=0,
        height=0,
        path_count=path_count,
    )

    report.issues.extend(_structural_issues(text))

    try:
        px = rasterize_svg(svg_path, max_size=raster_size)
    except Exception as exc:  # noqa: BLE001
        report.issues.append(f"rasterize failed: {exc}")
        report.severity = "bad"
        return report

    report.width = px.shape[1]
    report.height = px.shape[0]
    raster_issues, stats = _analyze_raster(px)
    report.issues.extend(raster_issues)
    report.bleed_ratio_max = stats["bleed_ratio_max"]
    report.tiny_regions = stats["tiny_regions"]
    report.gray_fringe_ratio = stats["gray_fringe_ratio"]
    report.thin_barrier_ratio = stats["thin_barrier_ratio"]
    report.region_count = stats["region_count"]

    if any("bleeds" in i or "rasterize failed" in i for i in report.issues):
        report.severity = "bad"
    elif report.issues:
        report.severity = "warn"
    return report


def main() -> None:
    ap = argparse.ArgumentParser(description="Scan SVGs for flood-fill risk")
    ap.add_argument(
        "--dir",
        type=Path,
        default=ROOT / "assets" / "images",
        help="Root folder containing theme subdirs of .svg files",
    )
    ap.add_argument("--size", type=int, default=512, help="Raster max edge (px)")
    ap.add_argument("--json", type=Path, default=None, help="Write full JSON report")
    args = ap.parse_args()

    root: Path = args.dir.resolve()
    svgs = sorted(root.rglob("*.svg"))
    if not svgs:
        print(f"No SVGs under {root}")
        sys.exit(1)

    reports: list[SvgRiskReport] = []
    for svg in svgs:
        reports.append(scan_svg(svg, root, args.size))

    bad = [r for r in reports if r.severity == "bad"]
    warn = [r for r in reports if r.severity == "warn"]
    ok = [r for r in reports if r.severity == "ok"]

    print(f"Scanned {len(reports)} SVGs under {root}")
    print(f"  bad:  {len(bad)}")
    print(f"  warn: {len(warn)}")
    print(f"  ok:   {len(ok)}")
    print()

    def _print_group(title: str, items: list[SvgRiskReport]) -> None:
        if not items:
            return
        print(f"=== {title} ({len(items)}) ===")
        for r in sorted(items, key=lambda x: (-x.bleed_ratio_max, x.path)):
            issue_str = "; ".join(r.issues[:4])
            if len(r.issues) > 4:
                issue_str += f" (+{len(r.issues) - 4} more)"
            print(f"  [{r.theme}] {r.path}")
            print(f"    {issue_str}")
            if r.bleed_ratio_max > 0:
                print(
                    f"    bleed_max={r.bleed_ratio_max:.0%} regions={r.region_count} "
                    f"thin_bar={r.thin_barrier_ratio:.0%} gray={r.gray_fringe_ratio:.1%}"
                )
        print()

    _print_group("BAD — likely open paths / major bleed", bad)
    _print_group("WARN — tolerance / thin barriers / odd structure", warn)

    if args.json:
        args.json.write_text(
            json.dumps([asdict(r) for r in reports], indent=2),
            encoding="utf-8",
        )
        print(f"Wrote {args.json}")


if __name__ == "__main__":
    main()
