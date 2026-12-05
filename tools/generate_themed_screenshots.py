#!/usr/bin/env python3
"""
Build fully colored themed drawing screenshots (wood bg + framed canvas).

Uses *_vector_regions.json + SVG line art (same darken compositing as the app).

Usage:
  pip install -r tools/requirements.txt
  python tools/generate_themed_screenshots.py
  python tools/generate_themed_screenshots.py --out store/screenshots --size 2048
"""

from __future__ import annotations

import argparse
from pathlib import Path

import cv2
import numpy as np

from colored_page import render_colored_art
from showcase_pages import ROOT, SHOWCASE
from svg_regions import rasterize_svg


def draw_framed_canvas(
    colored: np.ndarray,
    frame_bgr: tuple[int, int, int],
    canvas_side: int,
) -> np.ndarray:
    outer = canvas_side
    border = max(8, outer // 48)
    inner_pad = max(4, border // 2)
    inner = outer - 2 * border - 2 * inner_pad

    frame = np.zeros((outer, outer, 3), dtype=np.uint8)
    frame[:] = frame_bgr

    x0 = border + inner_pad
    y0 = border + inner_pad
    frame[y0 : y0 + inner, x0 : x0 + inner] = (255, 255, 255)

    inset = max(2, border // 4)
    ix0, iy0 = x0 + inset, y0 + inset
    iw, ih = inner - 2 * inset, inner - 2 * inset
    art = cv2.resize(colored, (iw, ih), interpolation=cv2.INTER_AREA)
    frame[iy0 : iy0 + ih, ix0 : ix0 + iw] = cv2.cvtColor(art, cv2.COLOR_RGB2BGR)

    cv2.rectangle(frame, (0, 0), (outer - 1, outer - 1), (0, 0, 0), 2)
    return frame


def compose_screen(
    framed_canvas_bgr: np.ndarray,
    wood_bgr: np.ndarray,
    screen_w: int,
    screen_h: int,
) -> np.ndarray:
    screen = cv2.resize(wood_bgr, (screen_w, screen_h), interpolation=cv2.INTER_AREA)

    ch, cw = framed_canvas_bgr.shape[:2]
    max_side = int(min(screen_w, screen_h) * 0.78)
    scale = max_side / max(ch, cw)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    canvas = cv2.resize(framed_canvas_bgr, (nw, nh), interpolation=cv2.INTER_AREA)

    x = (screen_w - nw) // 2
    y = (screen_h - nh) // 2

    shadow = np.zeros_like(canvas)
    shadow[:] = (30, 30, 30)
    alpha_s = 0.35
    sx, sy = x + 10, y + 12
    if sy + nh <= screen_h and sx + nw <= screen_w:
        roi = screen[sy : sy + nh, sx : sx + nw].astype(np.float32)
        blended = roi * (1 - alpha_s) + shadow.astype(np.float32) * alpha_s
        screen[sy : sy + nh, sx : sx + nw] = blended.astype(np.uint8)

    screen[y : y + nh, x : x + nw] = canvas
    return screen


def render_page(
    entry: dict,
    *,
    max_edge: int,
    screen_w: int,
    screen_h: int,
    wood_bgr: np.ndarray,
) -> np.ndarray:
    colored = render_colored_art(entry, max_edge=max_edge)

    canvas_side = int(min(screen_w, screen_h) * 0.72)
    framed = draw_framed_canvas(colored, entry["frame_bgr"], canvas_side)
    return compose_screen(framed, wood_bgr, screen_w, screen_h)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate colored themed screenshots.")
    parser.add_argument("--out", type=Path, default=ROOT / "store" / "screenshots")
    parser.add_argument("--size", type=int, default=2048, help="Max vector/SVG edge px")
    parser.add_argument("--width", type=int, default=1920, help="Screenshot width")
    parser.add_argument("--height", type=int, default=1080, help="Screenshot height")
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)

    wood_svg = ROOT / "assets" / "UI" / "simple-rectangle-wodden-texture-.svg"
    print(f"Wood background: {wood_svg}")
    wood_rgb = rasterize_svg(wood_svg, max(args.width, args.height))
    wood_bgr = cv2.cvtColor(wood_rgb, cv2.COLOR_RGB2BGR)

    for entry in SHOWCASE:
        print(f"Rendering {entry['title']}...")
        screen = render_page(
            entry,
            max_edge=args.size,
            screen_w=args.width,
            screen_h=args.height,
            wood_bgr=wood_bgr,
        )
        out_path = args.out / f"themed_{entry['slug']}.png"
        if not cv2.imwrite(str(out_path), screen):
            raise RuntimeError(f"Failed to write {out_path}")
        print(f"  -> {out_path} ({screen.shape[1]}x{screen.shape[0]})")

    print(f"Done - {len(SHOWCASE)} screenshots in {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
