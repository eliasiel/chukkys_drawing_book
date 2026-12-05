#!/usr/bin/env python3
"""
Pre-color SVG pages and bundle PNGs for in-app demo mode (LOAD_DEMO_DRAWING).

Outputs:
  assets/demo/themed/<slug>_colored.png  — full colored page (1600×900)
  assets/demo/themed/manifest.json       — maps SVG asset path → colored PNG
  store/screenshots/themed_<slug>.png    — reference copies

Usage:
  pip install -r tools/requirements.txt
  python tools/generate_demo_colored_assets.py
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import cv2

from colored_page import letterbox_colored_page, render_colored_art, svg_asset_key
from showcase_pages import ROOT, SHOWCASE

OUT_DIR = ROOT / "assets" / "demo" / "themed"
STORE_DIR = ROOT / "store" / "screenshots"
CANVAS_W = 1600
CANVAS_H = 900


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate pre-colored demo PNGs for the app.")
    parser.add_argument("--size", type=int, default=2048, help="Max SVG raster edge px")
    args = parser.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    STORE_DIR.mkdir(parents=True, exist_ok=True)

    manifest: dict = {
        "version": 1,
        "canvasWidth": CANVAS_W,
        "canvasHeight": CANVAS_H,
        "pages": {},
    }

    for entry in SHOWCASE:
        slug = entry["slug"]
        print(f"Coloring {entry['title']}...")
        colored = render_colored_art(entry, max_edge=args.size)
        canvas = letterbox_colored_page(colored, canvas_w=CANVAS_W, canvas_h=CANVAS_H)

        png_name = f"{slug}_colored.png"
        out_path = OUT_DIR / png_name
        store_path = STORE_DIR / f"themed_{slug}.png"
        bgr = cv2.cvtColor(canvas, cv2.COLOR_RGB2BGR)
        if not cv2.imwrite(str(out_path), bgr):
            raise RuntimeError(f"Failed to write {out_path}")
        if not cv2.imwrite(str(store_path), bgr):
            raise RuntimeError(f"Failed to write {store_path}")

        svg_key = svg_asset_key(entry["svg"])
        asset_key = f"assets/demo/themed/{png_name}"
        manifest["pages"][svg_key] = {
            "asset": asset_key,
            "title": entry["title"],
        }
        print(f"  -> {out_path}")
        print(f"  -> {store_path}")

    manifest_path = OUT_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Wrote {manifest_path} ({len(manifest['pages'])} pages)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
