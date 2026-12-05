#!/usr/bin/env python3
"""Render *_vector_regions.json as a labeled color map (+ optional line art overlay).

Usage:
  python tools/visualize_vector_regions.py assets/images/Animals/1-coloring-page-of-a-small-turtle-walking-slowly--.svg
  python tools/visualize_vector_regions.py path/to/page.svg --out preview.png --size 2048
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from svg_regions import rasterize_svg


def _palette(n: int) -> list[tuple[int, int, int]]:
    colors: list[tuple[int, int, int]] = []
    for i in range(n):
        hue = (i * 53 + 17) % 360
        hsv = np.uint8([[[hue // 2, 210, 245]]])
        rgb = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB)[0, 0]
        colors.append((int(rgb[0]), int(rgb[1]), int(rgb[2])))
    return colors


def _paint_expanded_polygon(
    canvas: np.ndarray,
    pts: np.ndarray,
    color: tuple[int, int, int],
    expand_px: float,
) -> None:
    """Match [VectorRegionFillPaint.paintExpandedPath] in the Flutter app."""
    cv2.fillPoly(canvas, [pts], color)
    if expand_px <= 0:
        return

    thickness = max(1, int(round(expand_px * 2)))
    cv2.polylines(canvas, [pts], True, color, thickness, cv2.LINE_AA)

    nudge = expand_px * 0.4
    k = 0.70710678118
    for dx, dy in (
        (nudge, 0),
        (-nudge, 0),
        (0, nudge),
        (0, -nudge),
        (nudge * k, nudge * k),
        (-nudge * k, nudge * k),
        (nudge * k, -nudge * k),
        (-nudge * k, -nudge * k),
    ):
        shifted = pts.copy()
        shifted[:, 0] = np.round(shifted[:, 0] + dx).astype(np.int32)
        shifted[:, 1] = np.round(shifted[:, 1] + dy).astype(np.int32)
        cv2.fillPoly(canvas, [shifted], color)


def render_region_map(
    vector_json: Path,
    *,
    width: int,
    height: int,
    label_regions: bool = True,
    expand_px: float = 0.0,
) -> np.ndarray:
    meta = json.loads(vector_json.read_text(encoding="utf-8"))
    regions = sorted(meta.get("regions", []), key=lambda r: r["id"])
    colors = _palette(max(len(regions), 1))

    canvas = np.full((height, width, 3), 255, dtype=np.uint8)
    for i, region in enumerate(regions):
        color = colors[i % len(colors)]
        rid = int(region["id"])
        for subpath in region.get("subpaths", []):
            pts = np.array(subpath, dtype=np.int32)
            if pts.shape[0] < 3:
                continue
            if expand_px > 0:
                _paint_expanded_polygon(canvas, pts, color, expand_px)
            else:
                cv2.fillPoly(canvas, [pts], color)

        if not label_regions:
            continue
        xs = [p[0] for ring in region.get("subpaths", []) for p in ring]
        ys = [p[1] for ring in region.get("subpaths", []) for p in ring]
        if not xs:
            continue
        cx = int(sum(xs) / len(xs))
        cy = int(sum(ys) / len(ys))
        # Skip huge border/background ids on the frame edge.
        bbox = region.get("bbox", [0, 0, 0, 0])
        area = max(1, bbox[2] * bbox[3]) if len(bbox) == 4 else 1
        if area > width * height * 0.35:
            continue
        font = cv2.FONT_HERSHEY_SIMPLEX
        scale = max(0.35, min(width, height) / 4096 * 0.9)
        thick = max(1, int(round(scale * 2)))
        text = str(rid)
        (tw, th), _ = cv2.getTextSize(text, font, scale, thick)
        tx = cx - tw // 2
        ty = cy + th // 2
        cv2.putText(canvas, text, (tx, ty), font, scale, (0, 0, 0), thick + 2, cv2.LINE_AA)
        cv2.putText(canvas, text, (tx, ty), font, scale, (255, 255, 255), thick, cv2.LINE_AA)

    return canvas


def composite_line_art(fill_rgb: np.ndarray, line_art_rgb: np.ndarray) -> np.ndarray:
    if fill_rgb.shape[:2] != line_art_rgb.shape[:2]:
        line_art_rgb = cv2.resize(
            line_art_rgb,
            (fill_rgb.shape[1], fill_rgb.shape[0]),
            interpolation=cv2.INTER_AREA,
        )
    return np.minimum(fill_rgb, line_art_rgb)


def main() -> int:
    parser = argparse.ArgumentParser(description="Visualize vector bucket-fill regions.")
    parser.add_argument("svg", type=Path, help="Coloring page SVG")
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output PNG (default: <stem>_vector_regions_preview.png next to SVG)",
    )
    parser.add_argument("--size", type=int, default=2048, help="Max raster edge in px")
    parser.add_argument(
        "--expand",
        type=float,
        default=0.0,
        help="Outward expand in mask px (app default 20 = stroke+nudge)",
    )
    parser.add_argument("--no-labels", action="store_true", help="Skip region id numbers")
    parser.add_argument(
        "--max-out",
        type=int,
        default=2400,
        help="Max width/height of saved PNG (scales down for viewing)",
    )
    args = parser.parse_args()

    svg_path = args.svg.resolve()
    vector_path = svg_path.with_suffix("") 
    vector_path = Path(f"{vector_path}_vector_regions.json")
    if not svg_path.is_file():
        print(f"Missing SVG: {svg_path}", file=sys.stderr)
        return 1
    if not vector_path.is_file():
        print(f"Missing JSON: {vector_path}", file=sys.stderr)
        return 1

    meta = json.loads(vector_path.read_text(encoding="utf-8"))
    w = int(meta.get("width", args.size))
    h = int(meta.get("height", args.size))

    region_map = render_region_map(
        vector_path,
        width=w,
        height=h,
        label_regions=not args.no_labels,
        expand_px=0.0,
    )
    expanded_map = (
        render_region_map(
            vector_path,
            width=w,
            height=h,
            label_regions=not args.no_labels,
            expand_px=args.expand,
        )
        if args.expand > 0
        else None
    )

    line_art = rasterize_svg(svg_path, args.size)
    if line_art.shape[0] != h or line_art.shape[1] != w:
        line_art = cv2.resize(line_art, (w, h), interpolation=cv2.INTER_AREA)

    overlay = composite_line_art(region_map, line_art)
    expanded_overlay = (
        composite_line_art(expanded_map, line_art)
        if expanded_map is not None
        else None
    )

    gap = max(8, w // 128)
    if expanded_map is not None:
        combined = np.full((h * 2 + gap, w * 2 + gap, 3), 255, dtype=np.uint8)
        combined[:h, :w] = cv2.cvtColor(region_map, cv2.COLOR_RGB2BGR)
        combined[:h, w + gap : w + gap + w] = cv2.cvtColor(overlay, cv2.COLOR_RGB2BGR)
        combined[h + gap : h + gap + h, :w] = cv2.cvtColor(expanded_map, cv2.COLOR_RGB2BGR)
        combined[h + gap : h + gap + h, w + gap : w + gap + w] = cv2.cvtColor(
            expanded_overlay, cv2.COLOR_RGB2BGR
        )
        banner_text = (
            f"Top: raw JSON regions  |  + SVG ink  ||  "
            f"Bottom: +{args.expand:g}px stroke+nudge expand  |  + SVG ink"
        )
    else:
        combined = np.full((h, w * 2 + gap, 3), 255, dtype=np.uint8)
        combined[:, :w] = cv2.cvtColor(region_map, cv2.COLOR_RGB2BGR)
        combined[:, w + gap :] = cv2.cvtColor(overlay, cv2.COLOR_RGB2BGR)
        banner_text = "Left: region polygons from JSON  |  Right: same + SVG line art (darken)"

    title_h = max(48, h // 24)
    banner = np.full((title_h, combined.shape[1], 3), 245, dtype=np.uint8)
    font = cv2.FONT_HERSHEY_SIMPLEX
    fs = title_h / 64
    cv2.putText(
        banner,
        banner_text,
        (12, int(title_h * 0.72)),
        font,
        fs,
        (30, 30, 30),
        max(1, int(fs * 2)),
        cv2.LINE_AA,
    )
    out_img = np.vstack([banner, combined])

    if args.max_out > 0:
        oh, ow = out_img.shape[:2]
        scale = min(1.0, args.max_out / max(oh, ow))
        if scale < 1.0:
            out_img = cv2.resize(
                out_img,
                (max(1, int(round(ow * scale))), max(1, int(round(oh * scale)))),
                interpolation=cv2.INTER_AREA,
            )

    suffix = f"_vector_regions_preview_expand{int(args.expand)}.png" if args.expand > 0 else "_vector_regions_preview.png"
    out_path = args.out or Path(f"{svg_path.with_suffix('')}{suffix}")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out_path), out_img)

    print(f"Wrote {out_path} ({meta.get('region_count', '?')} regions, {w}x{h})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
