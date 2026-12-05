"""Shared contour tracing and vector region JSON export."""

from __future__ import annotations

import json
from pathlib import Path

import cv2
import numpy as np


def label_image_rgb(mask_rgb: np.ndarray) -> np.ndarray:
    r = mask_rgb[:, :, 0].astype(np.uint32)
    g = mask_rgb[:, :, 1].astype(np.uint32)
    b = mask_rgb[:, :, 2].astype(np.uint32)
    return (r | (g << 8) | (b << 16)).astype(np.int32)


def contour_subpaths(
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
    contours, _ = cv2.findContours(binary, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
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


def regions_from_labels(
    labels: np.ndarray,
    region_ids: list[int],
    *,
    simplify_epsilon: float = 2.0,
    expand_px: int = 3,
) -> list[dict]:
    out: list[dict] = []
    for region_id in region_ids:
        subpaths = contour_subpaths(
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
                "id": int(region_id),
                "bbox": [
                    min(xs),
                    min(ys),
                    max(xs) - min(xs) + 1,
                    max(ys) - min(ys) + 1,
                ],
                "subpaths": subpaths,
            }
        )
    return out


def regions_from_label_image(
    labels: np.ndarray,
    *,
    simplify_epsilon: float = 2.0,
    expand_px: int = 3,
    min_area: int = 64,
) -> list[dict]:
    ids: list[int] = []
    for label in np.unique(labels):
        lid = int(label)
        if lid <= 0:
            continue
        if int(np.count_nonzero(labels == lid)) < min_area:
            continue
        ids.append(lid)
    return regions_from_labels(
        labels,
        ids,
        simplify_epsilon=simplify_epsilon,
        expand_px=expand_px,
    )


def build_vector_payload(
    svg_path: Path,
    width: int,
    height: int,
    regions: list[dict],
) -> dict:
    return {
        "schema": 1,
        "source_svg": str(svg_path).replace("\\", "/"),
        "width": int(width),
        "height": int(height),
        "region_count": len(regions),
        "grid_cell_size": 128,
        "regions": regions,
    }


def write_vector_json(payload: dict, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    total_pts = sum(len(sp) for reg in payload["regions"] for sp in reg["subpaths"])
    print(f"Wrote {out_path} ({payload['region_count']} regions, {total_pts} vertices)")


def default_vector_json_path(svg_path: Path) -> Path:
    return Path(f"{svg_path.with_suffix('')}_vector_regions.json")
