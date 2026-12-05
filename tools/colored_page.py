"""Render a coloring SVG with semantic region fills (matches app darken compositing)."""

from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np

from semantic_colors import build_fill_semantic, theme_from_svg_path
from showcase_pages import ASSETS
from svg_regions import rasterize_svg


@dataclass
class PageAssets:
    svg: Path
    vector: Path


def page_assets(svg: Path) -> PageAssets:
    stem = svg.with_suffix("")
    vector = Path(f"{stem}_vector_regions.json")
    if not svg.is_file():
        raise FileNotFoundError(f"Missing SVG: {svg}")
    if not vector.is_file():
        raise FileNotFoundError(
            f"Missing vector regions: {vector} "
            f"(run: python tools/mask_to_vector_regions.py {svg})"
        )
    return PageAssets(svg=svg, vector=vector)


def svg_asset_key(svg_path: Path) -> str:
    return "assets/images/" + svg_path.relative_to(ASSETS).as_posix()


def composite_line_art(fill_rgb: np.ndarray, line_art_rgb: np.ndarray) -> np.ndarray:
    """Match Flutter [BlendMode.darken] over white paper + ink."""
    if fill_rgb.shape[:2] != line_art_rgb.shape[:2]:
        line_art_rgb = cv2.resize(
            line_art_rgb,
            (fill_rgb.shape[1], fill_rgb.shape[0]),
            interpolation=cv2.INTER_AREA,
        )
    return np.minimum(fill_rgb, line_art_rgb)


def render_colored_art(entry: dict, *, max_edge: int = 2048) -> np.ndarray:
    """Full colored page art (semantic fills + line art)."""
    assets = page_assets(entry["svg"])
    meta = json.loads(assets.vector.read_text(encoding="utf-8"))
    src_w, src_h = int(meta["width"]), int(meta["height"])
    theme = entry.get("theme") or theme_from_svg_path(entry["svg"])
    overrides = entry.get("color_overrides") or {}
    fill_rgb = build_fill_semantic(
        assets.vector,
        entry["svg"],
        src_w,
        src_h,
        theme=theme,
        overrides=overrides,
    )
    line_art = rasterize_svg(assets.svg, max_edge)
    return composite_line_art(fill_rgb, line_art)


def letterbox_colored_page(
    colored_rgb: np.ndarray,
    *,
    canvas_w: int = 1600,
    canvas_h: int = 900,
) -> np.ndarray:
    """White canvas at reference landscape size — matches in-app [BoxFit.contain]."""
    h, w = colored_rgb.shape[:2]
    scale = min(canvas_w / w, canvas_h / h)
    nw = max(1, int(round(w * scale)))
    nh = max(1, int(round(h * scale)))
    resized = cv2.resize(colored_rgb, (nw, nh), interpolation=cv2.INTER_AREA)
    canvas = np.full((canvas_h, canvas_w, 3), 255, dtype=np.uint8)
    x0 = (canvas_w - nw) // 2
    y0 = (canvas_h - nh) // 2
    canvas[y0 : y0 + nh, x0 : x0 + nw] = resized
    return canvas
