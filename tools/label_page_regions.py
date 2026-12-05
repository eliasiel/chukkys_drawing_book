#!/usr/bin/env python3
"""
Interactive region labeling: click fillable areas on a rasterized SVG page.

Uses the same ink/fill detection as the auto pipeline (no SAM required).
Optional SAM mode when segment-anything is installed (see requirements-sam.txt).

Usage:
  pip install -r tools/requirements-sam.txt
  python tools/label_page_regions.py assets/images/Animals/turtle.svg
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
    regions_from_label_image,
    write_vector_json,
)
from svg_regions import build_region_mask, rasterize_svg

ROOT = Path(__file__).resolve().parents[1]


def _build_palette(label_ids: list[int]) -> dict[int, tuple[int, int, int]]:
    """Distinct saturated RGB per region id."""
    palette: dict[int, tuple[int, int, int]] = {0: (255, 255, 255)}
    for i, lid in enumerate(sorted(set(label_ids)), start=0):
        hue = (i * 53 + 17) % 360
        hsv = np.uint8([[[hue // 2, 210, 245]]])  # OpenCV H: 0-179
        rgb = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB)[0, 0]
        palette[lid] = (int(rgb[0]), int(rgb[1]), int(rgb[2]))
    return palette


def _render_region_view(
    labels: np.ndarray,
    ink_mask: np.ndarray,
    palette: dict[int, tuple[int, int, int]],
    *,
    highlight: int = 0,
) -> np.ndarray:
    """Fill each region with its own color; black ink on top; yellow ring on selection."""
    h, w = labels.shape
    out = np.full((h, w, 3), 255, dtype=np.uint8)

    for lid in np.unique(labels):
        lid = int(lid)
        if lid <= 0:
            continue
        rgb = palette.get(lid, (200, 200, 200))
        out[labels == lid] = rgb

    out[ink_mask] = (0, 0, 0)

    if highlight > 0:
        sel = (labels == highlight).astype(np.uint8) * 255
        contours, _ = cv2.findContours(sel, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        cv2.drawContours(out, contours, -1, (255, 230, 0), thickness=max(3, w // 512))
        # Brighter fill on selected region
        m = labels == highlight
        boosted = out[m].astype(np.float32)
        boosted = np.clip(boosted * 0.55 + np.array([255, 255, 120], dtype=np.float32) * 0.45, 0, 255)
        out[m] = boosted.astype(np.uint8)
        out[ink_mask & m] = (0, 0, 0)

    return out


def _run_gradio(svg_path: Path, *, max_size: int, ink_threshold: int, dilate: int) -> int:
    try:
        import gradio as gr
    except ImportError:
        print(
            "Gradio required: pip install -r tools/requirements-sam.txt",
            file=sys.stderr,
        )
        return 1

    page_rgb = rasterize_svg(svg_path, max_size)
    result = build_region_mask(
        page_rgb,
        ink_threshold=ink_threshold,
        dilate_passes=dilate,
    )
    labels = result.label_image.copy()
    ink_mask = result.ink_mask > 0
    h, w = page_rgb.shape[:2]
    max_preview = 1200
    scale = min(1.0, max_preview / max(h, w))
    preview_h, preview_w = int(h * scale), int(w * scale)

    def _rebuild_palette() -> dict[int, tuple[int, int, int]]:
        ids = [int(x) for x in np.unique(labels) if int(x) > 0]
        return _build_palette(ids)

    palette = _rebuild_palette()
    state = {"highlight": 0, "removed": set()}

    def _show(highlight: int = 0) -> np.ndarray:
        frame = _render_region_view(labels, ink_mask, palette, highlight=highlight)
        if scale < 1.0:
            frame = cv2.resize(frame, (preview_w, preview_h), interpolation=cv2.INTER_NEAREST)
        return frame

    def _map_click(px: float, py: float) -> tuple[int, int]:
        """Preview click coords -> full-resolution mask coords."""
        x = int(round(px * w / max(preview_w, 1)))
        y = int(round(py * h / max(preview_h, 1)))
        return max(0, min(w - 1, x)), max(0, min(h - 1, y))

    def on_click(evt: gr.SelectData | None = None):
        if evt is None or evt.index is None:
            return _show(state["highlight"]), "Click a fillable area on the page"
        ix = evt.index
        if isinstance(ix, (list, tuple)):
            if len(ix) < 2 or ix[0] is None or ix[1] is None:
                return _show(state["highlight"]), "Click inside the image"
            px, py = float(ix[0]), float(ix[1])
        else:
            return _show(state["highlight"]), "Click inside the image"
        x, y = _map_click(px, py)
        lid = int(labels[y, x])
        state["highlight"] = lid
        px_count = int(np.count_nonzero(labels == lid)) if lid > 0 else 0
        rgb = palette.get(lid, (255, 255, 255))
        info = f"Region {lid} at ({x}, {y}) — {px_count:,} px — color RGB{rgb}"
        if lid == 0:
            info += " (ink / not fillable — click inside a colored region)"
        return _show(lid), info

    def remove_highlighted():
        lid = state["highlight"]
        if lid <= 0:
            return _show(0), "Nothing to remove (click a colored region first)"
        labels[labels == lid] = 0
        state["removed"].add(lid)
        state["highlight"] = 0
        palette.clear()
        palette.update(_rebuild_palette())
        return _show(0), f"Removed region {lid} ({len(palette) - 1} regions left)"

    def export_json():
        regions = regions_from_label_image(labels, expand_px=3)
        for i, reg in enumerate(regions, start=1):
            reg["id"] = i
        payload = build_vector_payload(svg_path, w, h, regions)
        out = default_vector_json_path(svg_path)
        write_vector_json(payload, out)
        return f"Exported {out.name} ({len(regions)} regions)"

    region_count = len(palette) - 1
    preview = _show(0)

    with gr.Blocks(title="Label page regions") as demo:
        gr.Markdown(
            f"### {svg_path.name}\n"
            f"**{region_count} fill regions** — each area has a **different color**. "
            "Click a region to highlight it (yellow outline). Export writes `_vector_regions.json`."
        )
        info = gr.Textbox(label="Selection", interactive=False)
        img = gr.Image(
            value=preview,
            label="Region map (click a colored area)",
            type="numpy",
            interactive=True,
            sources=[],
            buttons=["fullscreen"],
            height=preview_h,
            width=preview_w,
        )
        img.select(fn=on_click, inputs=None, outputs=[img, info])
        with gr.Row():
            gr.Button("Remove highlighted region").click(
                remove_highlighted, None, [img, info]
            )
            gr.Button("Export JSON", variant="primary").click(export_json, None, info)

    demo.launch()
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Interactive SVG region labeling UI.")
    parser.add_argument("svg", type=Path, help="Coloring page SVG")
    parser.add_argument("--size", type=int, default=4096)
    parser.add_argument("--ink-threshold", type=int, default=200)
    parser.add_argument("--dilate", type=int, default=2)
    args = parser.parse_args()

    svg_path = args.svg.resolve()
    if not svg_path.is_file():
        print(f"SVG not found: {svg_path}", file=sys.stderr)
        return 1

    return _run_gradio(
        svg_path,
        max_size=args.size,
        ink_threshold=args.ink_threshold,
        dilate=args.dilate,
    )


if __name__ == "__main__":
    raise SystemExit(main())
