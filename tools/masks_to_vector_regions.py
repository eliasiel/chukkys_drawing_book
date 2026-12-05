#!/usr/bin/env python3
"""
Convert hand-labeled region masks (e.g. from SAM) into _vector_regions.json.

Usage:
  # Folder of binary masks: region_001.png, region_002.png, ...
  python tools/masks_to_vector_regions.py page.svg --mask-dir masks/turtle/

  # Single RGB label PNG (unique colour per region, like build_region_mask output)
  python tools/masks_to_vector_regions.py page.svg --label-png labels.png

  # Integer label array saved from numpy
  python tools/masks_to_vector_regions.py page.svg --label-npy labels.npy
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import cv2
import numpy as np

from region_contours import (
    build_vector_payload,
    default_vector_json_path,
    label_image_rgb,
    regions_from_label_image,
    write_vector_json,
)
from svg_regions import rasterize_svg


def _load_mask_dir(mask_dir: Path, h: int, w: int) -> np.ndarray:
    labels = np.zeros((h, w), dtype=np.int32)
    paths = sorted(mask_dir.glob("*.png"))
    if not paths:
        raise FileNotFoundError(f"No PNG masks in {mask_dir}")
    for idx, path in enumerate(paths, start=1):
        gray = cv2.imread(str(path), cv2.IMREAD_GRAYSCALE)
        if gray is None:
            raise RuntimeError(f"Failed to read {path}")
        if gray.shape[:2] != (h, w):
            gray = cv2.resize(gray, (w, h), interpolation=cv2.INTER_NEAREST)
        labels[gray > 127] = idx
    return labels


def _load_label_png(path: Path) -> np.ndarray:
    bgr = cv2.imread(str(path), cv2.IMREAD_COLOR)
    if bgr is None:
        raise RuntimeError(f"Failed to read {path}")
    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    return label_image_rgb(rgb)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Export SAM / hand-drawn masks to vector_regions.json.",
    )
    parser.add_argument("svg", type=Path, help="Source coloring page SVG")
    parser.add_argument("--mask-dir", type=Path, default=None, help="Folder of binary masks")
    parser.add_argument("--label-png", type=Path, default=None, help="RGB label image")
    parser.add_argument("--label-npy", type=Path, default=None, help="int32 label array (.npy)")
    parser.add_argument("--size", type=int, default=4096, help="Expected raster edge")
    parser.add_argument("--epsilon", type=float, default=2.0)
    parser.add_argument("--expand", type=int, default=3)
    parser.add_argument("--min-area", type=int, default=64)
    parser.add_argument("-o", "--out", type=Path, default=None)
    args = parser.parse_args()

    sources = [args.mask_dir, args.label_png, args.label_npy]
    if sum(x is not None for x in sources) != 1:
        parser.error("Provide exactly one of --mask-dir, --label-png, --label-npy")
        return 1

    svg_path = args.svg.resolve()
    if not svg_path.is_file():
        print(f"SVG not found: {svg_path}", file=sys.stderr)
        return 1

    rgb = rasterize_svg(svg_path, args.size)
    h, w = rgb.shape[:2]

    if args.mask_dir is not None:
        labels = _load_mask_dir(args.mask_dir.resolve(), h, w)
    elif args.label_png is not None:
        labels = _load_label_png(args.label_png.resolve())
        if labels.shape[:2] != (h, w):
            print(
                f"Warning: label PNG {labels.shape[:2]} != SVG raster {h}x{w}",
                file=sys.stderr,
            )
    else:
        labels = np.load(str(args.label_npy.resolve()))
        if labels.shape[:2] != (h, w):
            print(
                f"Warning: label npy {labels.shape[:2]} != SVG raster {h}x{w}",
                file=sys.stderr,
            )

    regions = regions_from_label_image(
        labels,
        simplify_epsilon=args.epsilon,
        expand_px=args.expand,
        min_area=args.min_area,
    )
    for reg in regions:
        reg["id"] = regions.index(reg) + 1

    payload = build_vector_payload(svg_path, w, h, regions)
    out = args.out or default_vector_json_path(svg_path)
    write_vector_json(payload, out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
