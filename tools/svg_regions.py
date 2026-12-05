#!/usr/bin/env python3
"""SVG rasterization and connected-component region detection for coloring pages."""

from __future__ import annotations

import re
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np

try:
    import cairosvg
except ImportError as exc:  # pragma: no cover
    raise SystemExit(
        "cairosvg is required. Install with:\n"
        "  pip install -r tools/requirements.txt\n"
        f"Original error: {exc}"
    ) from exc


def _parse_view_box(svg_path: Path) -> tuple[float, float, float, float]:
    text = svg_path.read_text(encoding="utf-8", errors="replace")
    m = re.search(r'viewBox=["\']([^"\']+)["\']', text)
    if m:
        parts = [float(x) for x in m.group(1).replace(",", " ").split()]
        if len(parts) == 4:
            return parts[0], parts[1], parts[2], parts[3]
    try:
        root = ET.fromstring(text)
    except ET.ParseError:
        return 0.0, 0.0, 1024.0, 1024.0
    vb = root.get("viewBox")
    if vb:
        parts = [float(x) for x in vb.replace(",", " ").split()]
        if len(parts) == 4:
            return parts[0], parts[1], parts[2], parts[3]
    w = float(root.get("width", "1024").replace("px", ""))
    h = float(root.get("height", "1024").replace("px", ""))
    return 0.0, 0.0, w, h


def rasterize_svg(svg_path: Path, max_size: int) -> np.ndarray:
    """Rasterize SVG to RGB uint8 array (white paper, dark ink)."""
    _, _, vb_w, vb_h = _parse_view_box(svg_path)
    if vb_w <= 0 or vb_h <= 0:
        vb_w, vb_h = 1024.0, 1024.0
    scale = max_size / max(vb_w, vb_h)
    out_w = max(1, int(round(vb_w * scale)))
    out_h = max(1, int(round(vb_h * scale)))

    png_bytes = cairosvg.svg2png(
        url=str(svg_path.resolve()),
        output_width=out_w,
        output_height=out_h,
        background_color="white",
    )
    arr = np.frombuffer(png_bytes, dtype=np.uint8)
    bgr = cv2.imdecode(arr, cv2.IMREAD_COLOR)
    if bgr is None:
        raise RuntimeError(f"Failed to decode rasterized PNG for {svg_path}")
    return cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)


def id_to_rgb(region_id: int) -> tuple[int, int, int]:
    if region_id < 0:
        region_id = 0
    return (
        region_id & 0xFF,
        (region_id >> 8) & 0xFF,
        (region_id >> 16) & 0xFF,
    )


def rgb_to_id(r: int, g: int, b: int) -> int:
    return r | (g << 8) | (b << 16)


@dataclass
class RegionInfo:
    id: int
    rgb: list[int]
    pixel_count: int
    bbox: list[int]
    touches_border: bool
    centroid: list[float]


@dataclass
class MaskResult:
    mask_rgb: np.ndarray
    ink_mask: np.ndarray
    regions: list[RegionInfo]
    width: int
    height: int
    label_image: np.ndarray


def _touches_border(labels: np.ndarray, label: int, h: int, w: int) -> bool:
    top = np.any(labels[0, :] == label)
    bottom = np.any(labels[h - 1, :] == label)
    left = np.any(labels[:, 0] == label)
    right = np.any(labels[:, w - 1] == label)
    return bool(top or bottom or left or right)


def build_region_mask(
    rgb: np.ndarray,
    *,
    ink_threshold: int = 200,
    dilate_passes: int = 1,
    min_region_area: int = 64,
    treat_border_as_background: bool = False,
) -> MaskResult:
    """Label enclosed bright regions separated by dark ink."""
    h, w = rgb.shape[:2]
    gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)

    _, ink = cv2.threshold(gray, ink_threshold, 255, cv2.THRESH_BINARY_INV)

    if dilate_passes > 0:
        k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
        ink = cv2.dilate(ink, k, iterations=dilate_passes)

    fillable = cv2.bitwise_not(ink)
    k_small = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    fillable = cv2.morphologyEx(fillable, cv2.MORPH_OPEN, k_small, iterations=1)

    num_labels, labels, stats, centroids = cv2.connectedComponentsWithStats(
        fillable, connectivity=8
    )

    mask_rgb = np.zeros((h, w, 3), dtype=np.uint8)
    regions: list[RegionInfo] = []
    next_id = 1

    for label in range(1, num_labels):
        area = int(stats[label, cv2.CC_STAT_AREA])
        if area < min_region_area:
            continue

        x = int(stats[label, cv2.CC_STAT_LEFT])
        y = int(stats[label, cv2.CC_STAT_TOP])
        bw = int(stats[label, cv2.CC_STAT_WIDTH])
        bh = int(stats[label, cv2.CC_STAT_HEIGHT])
        cx, cy = float(centroids[label][0]), float(centroids[label][1])
        border = _touches_border(labels, label, h, w)

        if treat_border_as_background and border:
            continue

        region_id = next_id
        next_id += 1
        color = id_to_rgb(region_id)
        mask_rgb[labels == label] = color

        regions.append(
            RegionInfo(
                id=region_id,
                rgb=list(color),
                pixel_count=area,
                bbox=[x, y, bw, bh],
                touches_border=border,
                centroid=[round(cx, 2), round(cy, 2)],
            )
        )

    mask_rgb[ink == 255] = (0, 0, 0)

    return MaskResult(
        mask_rgb=mask_rgb,
        ink_mask=ink,
        regions=regions,
        width=w,
        height=h,
        label_image=labels,
    )
