"""Shared helpers for HQ SVG install / metadata."""

from __future__ import annotations

import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path


def parse_svg_meta(svg_path: Path) -> dict:
    text = svg_path.read_text(encoding="utf-8", errors="replace")
    vb = (0.0, 0.0, 1024.0, 1024.0)
    m = re.search(r'viewBox=["\']([^"\']+)["\']', text)
    if m:
        parts = [float(x) for x in m.group(1).replace(",", " ").split()]
        if len(parts) == 4:
            vb = tuple(parts)  # type: ignore[assignment]
    else:
        try:
            root = ET.fromstring(text)
            raw = root.get("viewBox")
            if raw:
                parts = [float(x) for x in raw.replace(",", " ").split()]
                if len(parts) == 4:
                    vb = tuple(parts)  # type: ignore[assignment]
            else:
                w = float(str(root.get("width", "1024")).replace("px", ""))
                h = float(str(root.get("height", "1024")).replace("px", ""))
                vb = (0.0, 0.0, w, h)
        except ET.ParseError:
            pass

    path_count = len(re.findall(r"<path\b", text, flags=re.I))
    return {
        "width": int(round(vb[2])),
        "height": int(round(vb[3])),
        "viewBox": [vb[0], vb[1], vb[2], vb[3]],
        "pathCount": path_count,
        "fileBytes": svg_path.stat().st_size,
    }


def write_page_meta(
    *,
    theme_key: str,
    images_theme_dir: str,
    svg_path: Path,
    asset_filename: str,
    meta_dir: Path,
) -> None:
    rel_asset = f"assets/images/{images_theme_dir}/{asset_filename}"
    meta = {
        "theme": theme_key,
        "filename": asset_filename,
        "assetPath": rel_asset,
        "slug": Path(asset_filename).stem,
        **parse_svg_meta(svg_path),
    }
    meta_path = meta_dir / f"{Path(asset_filename).stem}.json"
    meta_path.write_text(
        json.dumps(meta, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
