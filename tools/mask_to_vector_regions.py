#!/usr/bin/env python3
"""
Export vector bucket-fill polygons from coloring-page SVGs.

Primary: explicit #FFFFFF SVG paths (smooth curves, no raster trace).
Fallback: raster mask + contour trace (--trace-only or when no white paths).

Usage:
  python tools/mask_to_vector_regions.py path/to/page.svg
  python tools/mask_to_vector_regions.py --recursive assets/images
  python tools/svg_white_paths_to_vector_regions.py --recursive assets/images
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import cv2
import numpy as np

from svg_regions import build_region_mask, id_to_rgb, rasterize_svg


def _label_image(mask_rgb: np.ndarray) -> np.ndarray:
    r = mask_rgb[:, :, 0].astype(np.uint32)
    g = mask_rgb[:, :, 1].astype(np.uint32)
    b = mask_rgb[:, :, 2].astype(np.uint32)
    return (r | (g << 8) | (b << 16)).astype(np.int32)


def _contour_subpaths(
    labels: np.ndarray,
    region_id: int,
    *,
    simplify_epsilon: float = 3.0,
    expand_px: int = 0,
) -> list[list[list[int]]]:
    binary = (labels == region_id).astype(np.uint8) * 255
    if expand_px > 0:
        k = cv2.getStructuringElement(
            cv2.MORPH_ELLIPSE,
            (2 * expand_px + 1, 2 * expand_px + 1),
        )
        binary = cv2.dilate(binary, k, iterations=1)
    contours, _hierarchy = cv2.findContours(
        binary, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE
    )
    subpaths: list[list[list[int]]] = []
    for cnt in contours:
        if cnt is None or len(cnt) < 3:
            continue
        peri = cv2.arcLength(cnt, True)
        eps = max(simplify_epsilon, peri * 0.001)
        approx = cv2.approxPolyDP(cnt, eps, True)
        pts = approx.reshape(-1, 2)
        ring = [[int(x), int(y)] for x, y in pts]
        if len(ring) >= 3:
            subpaths.append(ring)
    return subpaths


def mask_to_vector_regions(
    mask_rgb: np.ndarray,
    regions_meta: list,
    *,
    simplify_epsilon: float = 3.0,
    expand_px: int = 0,
) -> list[dict]:
    labels = _label_image(mask_rgb)
    out: list[dict] = []
    for info in regions_meta:
        region_id = int(info["id"])
        subpaths = _contour_subpaths(
            labels,
            region_id,
            simplify_epsilon=simplify_epsilon,
            expand_px=expand_px,
        )
        if not subpaths:
            continue
        xs: list[int] = []
        ys: list[int] = []
        for ring in subpaths:
            for x, y in ring:
                xs.append(x)
                ys.append(y)
        out.append(
            {
                "id": region_id,
                "bbox": [min(xs), min(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1],
                "subpaths": subpaths,
            }
        )
    return out


def process_svg(
    svg_path: Path,
    *,
    max_size: int = 4096,
    simplify_epsilon: float = 2.0,
    expand_px: int = 3,
    ink_threshold: int = 200,
    dilate_passes: int = 2,
    min_region_area: int = 64,
) -> dict:
    rgb = rasterize_svg(svg_path, max_size)
    result = build_region_mask(
        rgb,
        ink_threshold=ink_threshold,
        dilate_passes=dilate_passes,
        min_region_area=min_region_area,
    )
    vector_regions = mask_to_vector_regions(
        result.mask_rgb,
        [{"id": r.id} for r in result.regions],
        simplify_epsilon=simplify_epsilon,
        expand_px=expand_px,
    )
    return {
        "schema": 1,
        "source_svg": str(svg_path).replace("\\", "/"),
        "width": result.width,
        "height": result.height,
        "region_count": len(vector_regions),
        "grid_cell_size": 128,
        "regions": vector_regions,
    }


def default_output(svg_path: Path) -> Path:
    return Path(f"{svg_path.with_suffix('')}_vector_regions.json")


def _write_vector_json(svg_path: Path, payload: dict, out_path: Path | None) -> None:
    out = out_path or default_output(svg_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    total_pts = sum(len(sp) for reg in payload["regions"] for sp in reg["subpaths"])
    print(f"Wrote {out} ({payload['region_count']} regions, {total_pts} vertices)")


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
    max_size: int,
    simplify_epsilon: float,
    expand_px: int,
    ink_threshold: int,
    dilate_passes: int,
    min_region_area: int,
    out_path: Path | None,
    sample_step: float = 2.0,
    trace_only: bool = False,
) -> bool:
    if not trace_only:
        try:
            from svg_white_paths_to_vector_regions import (
                default_output,
                process_svg_white_paths,
                write_json,
            )

            payload = process_svg_white_paths(
                svg_path,
                sample_step=sample_step,
                min_region_area=float(min_region_area),
            )
            if payload["region_count"] > 0:
                out = out_path or default_output(svg_path)
                write_json(payload, out)
                return True
        except Exception as exc:
            print(f"WARN {svg_path}: svg paths failed ({exc}), trying trace", file=sys.stderr)

    try:
        payload = process_svg(
            svg_path,
            max_size=max_size,
            simplify_epsilon=simplify_epsilon,
            expand_px=expand_px,
            ink_threshold=ink_threshold,
            dilate_passes=dilate_passes,
            min_region_area=min_region_area,
        )
        _write_vector_json(svg_path, payload, out_path)
        return True
    except Exception as exc:
        print(f"FAILED {svg_path}: {exc}", file=sys.stderr)
        return False


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Export vector region polygons from coloring SVGs.",
    )
    parser.add_argument("svg", type=Path, nargs="?", help="Coloring page SVG")
    parser.add_argument(
        "--recursive",
        type=Path,
        default=None,
        metavar="DIR",
        help="Convert every *.svg under DIR (e.g. assets/images)",
    )
    parser.add_argument("--size", type=int, default=4096, help="Raster max edge")
    parser.add_argument(
        "--epsilon", type=float, default=2.0, help="Contour simplify (px)"
    )
    parser.add_argument(
        "--expand",
        type=int,
        default=3,
        help="Expand fill contours outward into ink (px)",
    )
    parser.add_argument(
        "--ink-threshold",
        type=int,
        default=200,
        help="Gray <= this value is ink (0-255)",
    )
    parser.add_argument(
        "--dilate",
        type=int,
        default=2,
        help="Ink barrier dilation passes",
    )
    parser.add_argument(
        "--min-area",
        type=int,
        default=64,
        help="Drop fill regions smaller than this (px)",
    )
    parser.add_argument("-o", "--out", type=Path, default=None, help="Output JSON path")
    parser.add_argument(
        "--step",
        type=float,
        default=2.0,
        help="SVG white-path curve sample step (viewBox px; default method)",
    )
    parser.add_argument(
        "--trace-only",
        action="store_true",
        help="Force raster mask + contour trace (legacy)",
    )
    args = parser.parse_args()

    common = dict(
        max_size=args.size,
        simplify_epsilon=args.epsilon,
        expand_px=args.expand,
        ink_threshold=args.ink_threshold,
        dilate_passes=args.dilate,
        min_region_area=args.min_area,
        sample_step=args.step,
        trace_only=args.trace_only,
    )

    if args.recursive is not None:
        root = args.recursive.resolve()
        if not root.is_dir():
            print(f"Not a directory: {root}", file=sys.stderr)
            return 1
        ok = fail = 0
        for svg_path in _iter_coloring_svgs(root):
            if convert_one(svg_path, out_path=None, **common):
                ok += 1
            else:
                fail += 1
        print(f"Done: {ok} ok, {fail} failed")
        return 0 if fail == 0 else 1

    if args.svg is None:
        parser.error("svg path or --recursive is required")
    svg_path = args.svg.resolve()
    if not svg_path.is_file():
        print(f"SVG not found: {svg_path}", file=sys.stderr)
        return 1

    return 0 if convert_one(svg_path, out_path=args.out, **common) else 1


if __name__ == "__main__":
    raise SystemExit(main())
