"""
Assign sensible fill colors per SVG region using *_regions.json metadata.

All color tuples are RGB (matching composite_line_art / Flutter darken).
"""

from __future__ import annotations

import json
import math
from pathlib import Path

# --- Natural palette (RGB) ---
SKY = (170, 214, 255)          # light blue
CLOUD = (255, 252, 252)        # white
SUN = (255, 210, 80)           # yellow
GRASS = (60, 170, 80)          # green
SAND = (245, 220, 190)         # tan sand
GROUND = (50, 150, 70)         # darker green
WATER = (80, 180, 220)         # blue water
MOUNTAIN = (140, 130, 110)     # brown-grey
PLANT = (50, 140, 60)          # green
TRUNK = (100, 80, 60)          # brown
BACKDROP = (245, 235, 220)     # cream wall / indoor bg
SKIN = (235, 190, 160)         # peach skin
WHITE = (255, 255, 255)
DARK = (65, 70, 75)            # faces, hooves
SPACE_SKY = (20, 25, 35)       # dark space
STAR = (255, 210, 80)          # yellow stars

SUBJECT: dict[str, tuple[int, int, int]] = {
    "animals": (220, 200, 180),
    "dinosaurs": (70, 160, 90),
    "fantasy": (255, 150, 180),
    "space": (210, 200, 200),
    "beach": (255, 180, 100),
    "monsters": (255, 160, 200),
    "transportation": (220, 80, 80),
    "holidays": (90, 170, 110),
    "family": (235, 190, 160),
}

FOOD = (
    (255, 200, 80),   # yellow pancake
    (230, 170, 120),  # orange cheese
    (255, 180, 200),  # pink frosting
    (255, 220, 100),  # golden bread
    (255, 200, 150),  # donut tan
)

BUNNY = (210, 190, 180)
TURTLE = (55, 140, 70)
TURTLE_SHELL = (90, 170, 100)
DINO = (70, 160, 90)
DINO_DARK = (45, 110, 55)


def theme_from_svg_path(svg: Path) -> str:
    parts = {p.lower() for p in svg.parts}
    if "animals" in parts:
        return "animals"
    if "dinosaurs" in parts:
        return "dinosaurs"
    if "fantasy" in parts:
        return "fantasy"
    if "space" in parts:
        return "space"
    if "the beach" in parts:
        return "beach"
    if "monsters" in parts:
        return "monsters"
    if "transportation" in parts:
        return "transportation"
    if "holidays" in parts:
        return "holidays"
    if "family" in parts:
        return "family"
    return "animals"


def load_regions_meta(svg_path: Path) -> dict[int, dict]:
    stem = svg_path.with_suffix("")
    path = Path(f"{stem}_regions.json")
    if not path.is_file():
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    return {int(r["id"]): r for r in data.get("regions", [])}


def _centroid(meta: dict, w: int, h: int) -> tuple[float, float]:
    c = meta.get("centroid") or [w * 0.5, h * 0.5]
    return float(c[0]) / w, float(c[1]) / h


def _area(meta: dict, w: int, h: int) -> float:
    return float(meta.get("pixel_count", 0)) / (w * h)


def _bbox(meta: dict, w: int, h: int) -> tuple[float, float, float, float]:
    b = meta.get("bbox") or [0, 0, w, h]
    return b[0] / w, b[1] / h, b[2] / w, b[3] / h


def _dist(a: tuple[float, float], b: tuple[float, float]) -> float:
    return math.hypot(a[0] - b[0], a[1] - b[1])


def _detect_outdoor(regions: dict[int, dict], w: int, h: int) -> bool:
    for meta in regions.values():
        nx, ny = _centroid(meta, w, h)
        if _area(meta, w, h) > 0.08 and ny < 0.28 and meta.get("touches_border"):
            return True
    return False


def _assign_backgrounds(
    regions: dict[int, dict], w: int, h: int, theme: str,
) -> dict[int, tuple[int, int, int]]:
    colors: dict[int, tuple[int, int, int]] = {}
    outdoor = _detect_outdoor(regions, w, h) and theme != "family"

    for rid, meta in sorted(regions.items(), key=lambda x: -x[1]["pixel_count"]):
        if rid in colors:
            continue
        nx, ny = _centroid(meta, w, h)
        area = _area(meta, w, h)
        bx, by, bw, bh = _bbox(meta, w, h)
        touches = bool(meta.get("touches_border"))

        if theme == "space" and area > 0.06:
            colors[rid] = SPACE_SKY
            continue

        if area > 0.28 and 0.22 < ny < 0.58 and not outdoor:
            colors[rid] = BACKDROP
            continue

        if area > 0.08 and ny < 0.38 and (touches or by < 0.08):
            colors[rid] = SKY if theme != "space" else SPACE_SKY
            continue

        if area > 0.08 and ny > 0.62 and (touches or by + bh > 0.88):
            colors[rid] = SAND if theme == "beach" else (SPACE_SKY if theme == "space" else GRASS)
            continue

        if theme == "beach" and area > 0.06 and ny > 0.55:
            colors[rid] = SAND
            continue

        if nx > 0.65 and 0.05 < ny < 0.72 and area > 0.04 and bh > bw * 0.7:
            colors[rid] = WATER
            continue

        if theme == "beach" and area > 0.05 and 0.35 < ny < 0.55 and bw > 0.3:
            colors[rid] = WATER
            continue

    return colors


def _assign_celestial_and_scenery(
    regions: dict[int, dict], w: int, h: int, theme: str,
    colors: dict[int, tuple[int, int, int]],
) -> None:
    for rid, meta in regions.items():
        if rid in colors:
            continue
        nx, ny = _centroid(meta, w, h)
        area = _area(meta, w, h)
        bx, by, bw, bh = _bbox(meta, w, h)
        touches = bool(meta.get("touches_border"))

        if ny < 0.20 and 0.0008 < area < 0.05 and 0.12 < nx < 0.62:
            colors[rid] = SUN
            continue

        if ny < 0.34 and area < 0.025 and not touches:
            colors[rid] = CLOUD
            continue

        if 0.30 < ny < 0.58 and bw > 0.10 and 0.012 < area < 0.12:
            colors[rid] = MOUNTAIN if theme in ("dinosaurs", "beach") else GRASS
            continue

        if nx < 0.20 and 0.20 < ny < 0.55 and area > 0.004:
            colors[rid] = PLANT if bw < 0.16 else TRUNK
            continue

        if nx > 0.72 and 0.30 < ny < 0.65 and area > 0.004 and theme != "space":
            colors[rid] = PLANT
            continue

        if theme == "space" and area < 0.015 and not touches:
            colors[rid] = STAR
            continue


def _has_two_characters(regions: dict[int, dict], w: int, h: int) -> bool:
    left = right = False
    for meta in regions.values():
        nx, ny = _centroid(meta, w, h)
        area = _area(meta, w, h)
        if 0.008 < area < 0.12 and 0.30 < ny < 0.75:
            left |= nx < 0.42
            right |= nx > 0.55
    return left and right


def _anchor_color(
    meta: dict, w: int, h: int, theme: str, *, two_characters: bool,
) -> tuple[int, int, int]:
    nx, ny = _centroid(meta, w, h)
    area = _area(meta, w, h)

    if two_characters:
        return BUNNY if nx < 0.50 else (TURTLE if area > 0.015 else TURTLE_SHELL)

    if theme == "beach":
        if ny > 0.72:
            return SAND
        if ny < 0.42:
            return SKY
        return WATER if nx > 0.45 else SAND

    if theme == "family":
        if ny > 0.62:
            return GRASS
        return SKIN if ny < 0.58 else FOOD[int(nx * 10) % len(FOOD)]

    if theme == "holidays":
        if ny > 0.55 and area > 0.008:
            return GRASS
        return SKIN if ny < 0.50 else (255, 200, 180)

    if theme == "animals":
        if area > 0.035:
            return WHITE
        if 0.38 < ny < 0.58:
            return DARK
        if ny > 0.55:
            return DARK
        return WHITE

    if theme == "dinosaurs":
        if 0.15 < nx < 0.85 and 0.20 < ny < 0.85:
            return DINO
        return DINO if area > 0.04 else DINO_DARK

    if theme == "fantasy":
        if area > 0.04:
            return (255, 150, 180)
        return SKIN if ny < 0.45 else (180, 120, 240)

    if theme == "monsters":
        return SUBJECT["monsters"] if area > 0.05 else (180, 230, 120)

    if theme == "transportation":
        if ny > 0.55:
            return GRASS
        return SUBJECT["transportation"] if area > 0.03 else (255, 200, 80)

    if theme == "space":
        return SUBJECT["space"] if area > 0.01 else STAR

    return SUBJECT.get(theme, WHITE)


def _is_background_color(c: tuple[int, int, int]) -> bool:
    return c in {
        SKY, CLOUD, SUN, GRASS, SAND, GROUND, WATER, MOUNTAIN,
        PLANT, TRUNK, BACKDROP, SPACE_SKY, STAR,
    }


def _color_small_region(
    meta: dict, w: int, h: int, theme: str, *,
    two_chars: bool,
    subject_anchors: list[tuple[tuple[float, float], tuple[int, int, int]]],
) -> tuple[int, int, int]:
    nx, ny = _centroid(meta, w, h)
    area = _area(meta, w, h)

    if two_chars and 0.22 < ny < 0.82:
        return BUNNY if nx < 0.50 else (TURTLE if area > 0.003 else TURTLE_SHELL)

    if theme == "family":
        if ny > 0.64:
            return GRASS if area > 0.01 else FOOD[int(nx * 10) % len(FOOD)]
        return SKIN

    if theme == "holidays":
        if ny > 0.58:
            return GRASS if area > 0.008 else (255, 200, 180)
        return SKIN

    if theme == "dinosaurs" and 0.18 < nx < 0.82 and 0.22 < ny < 0.82:
        return DINO_DARK if area < 0.008 else DINO

    if theme == "animals" and not two_chars and 0.25 < nx < 0.75 and 0.35 < ny < 0.78:
        return DARK if 0.40 < ny < 0.58 else WHITE

    if subject_anchors:
        pt = _centroid(meta, w, h)
        _, nearest = min(
            ((c, _dist(pt, pos)) for pos, c in subject_anchors),
            key=lambda x: x[1],
        )
        return nearest

    return SUBJECT.get(theme, WHITE)


def assign_region_colors(
    regions: dict[int, dict], *, width: int, height: int, theme: str,
) -> dict[int, tuple[int, int, int]]:
    w, h = width, height
    colors = _assign_backgrounds(regions, w, h, theme)
    _assign_celestial_and_scenery(regions, w, h, theme, colors)

    two_chars = theme == "animals" and _has_two_characters(regions, w, h)

    for rid, meta in regions.items():
        if rid in colors:
            continue
        if _area(meta, w, h) >= 0.008:
            colors[rid] = _anchor_color(meta, w, h, theme, two_characters=two_chars)

    subject_anchors = [
        (_centroid(regions[rid], w, h), c)
        for rid, c in colors.items()
        if rid in regions and not _is_background_color(c) and _area(regions[rid], w, h) >= 0.008
    ]

    for rid, meta in regions.items():
        if rid not in colors:
            colors[rid] = _color_small_region(
                meta, w, h, theme, two_chars=two_chars, subject_anchors=subject_anchors,
            )

    return colors


def build_fill_semantic(
    vector_json: Path,
    svg_path: Path,
    width: int,
    height: int,
    *,
    theme: str | None = None,
    overrides: dict[int, tuple[int, int, int]] | None = None,
) -> "np.ndarray":
    import cv2
    import numpy as np

    theme = theme or theme_from_svg_path(svg_path)
    regions_meta = load_regions_meta(svg_path)
    vector = json.loads(vector_json.read_text(encoding="utf-8"))
    auto = assign_region_colors(regions_meta, width=width, height=height, theme=theme)
    overrides = overrides or {}

    fill = np.full((height, width, 3), 255, dtype=np.uint8)
    for region in sorted(vector.get("regions", []), key=lambda r: r["id"]):
        rid = int(region["id"])
        color = overrides.get(rid, auto.get(rid, WHITE))
        for subpath in region.get("subpaths", []):
            pts = np.array(subpath, dtype=np.int32)
            if pts.shape[0] >= 3:
                cv2.fillPoly(fill, [pts], color)

    return fill
