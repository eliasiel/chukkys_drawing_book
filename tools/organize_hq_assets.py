#!/usr/bin/env python3
"""Rename generic HQ SVGs to content-based filenames and write per-page meta JSON.

Steps:
  1. Rename assets/HQ/<theme>/image*.svg -> descriptive target names (in HQ folder).
  2. Rewrite tools/install_hq_themes.json so hq_sources == targets.
  3. Copy renamed HQ files into assets/images/<theme>/ (same as install_hq.py).
  4. Write assets/images/<theme>/<stem>.meta.json for each shipped page.

Usage:
  python tools/organize_hq_assets.py
  python tools/organize_hq_assets.py --meta-only   # skip rename; refresh meta + copy
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))

from hq_asset_meta import parse_svg_meta, write_page_meta
THEMES_PATH = TOOLS / "install_hq_themes.json"


def _load_themes() -> dict[str, dict]:
    return json.loads(THEMES_PATH.read_text(encoding="utf-8"))


def _save_themes(themes: dict[str, dict]) -> None:
    THEMES_PATH.write_text(
        json.dumps(themes, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )


def _parse_svg_meta(svg_path: Path) -> dict:
    return parse_svg_meta(svg_path)


def rename_hq_sources(themes: dict[str, dict]) -> None:
    """Rename generic image*.svg in HQ folders to descriptive target names."""
    for key, cfg in themes.items():
        hq_dir = ROOT / "assets" / "HQ" / cfg["hq_dir"]
        sources: list[str] = cfg["hq_sources"]
        targets: list[str] = cfg["targets"]
        if len(sources) != len(targets):
            raise SystemExit(f"{key}: hq_sources/targets length mismatch")

        print(f"Renaming HQ {key} ({hq_dir.name}):")
        # Two-phase rename avoids collisions when source and target names overlap.
        temps: list[tuple[Path, str]] = []
        for i, (src_name, dst_name) in enumerate(zip(sources, targets, strict=True)):
            src = hq_dir / src_name
            if not src.is_file():
                raise SystemExit(f"Missing HQ source: {src}")
            if src_name == dst_name:
                print(f"  ok {dst_name}")
                continue
            tmp = hq_dir / f"__hq_rename_{i:02d}.svg"
            src.rename(tmp)
            temps.append((tmp, dst_name))
            print(f"  {src_name} -> {dst_name}")

        for tmp, dst_name in temps:
            dst = hq_dir / dst_name
            if dst.exists():
                dst.unlink()
            tmp.rename(dst)

        cfg["hq_sources"] = list(targets)


def install_and_write_meta(themes: dict[str, dict]) -> None:
    for key, cfg in themes.items():
        hq_dir = ROOT / "assets" / "HQ" / cfg["hq_dir"]
        dst_dir = ROOT / "assets" / "images" / cfg["dst_dir"]
        dst_dir.mkdir(parents=True, exist_ok=True)

        print(f"Installing {key} -> {cfg['dst_dir']}:")
        for name in cfg["targets"]:
            src = hq_dir / name
            dst = dst_dir / name
            if not src.is_file():
                raise SystemExit(f"Missing HQ file: {src}")
            shutil.copy2(src, dst)
            write_page_meta(
                theme_key=key,
                images_theme_dir=cfg["dst_dir"],
                svg_path=src,
                asset_filename=name,
                meta_dir=hq_dir,
            )
            meta = _parse_svg_meta(dst)
            print(f"  {name} ({meta['width']}x{meta['height']}, {meta['pathCount']} paths)")


def prune_unused_images(themes: dict[str, dict]) -> None:
    """Remove files under assets/images not referenced by install targets."""
    allowed: set[str] = set()
    for cfg in themes.values():
        dst_dir = cfg["dst_dir"]
        for name in cfg["targets"]:
            allowed.add(f"{dst_dir}/{name}")

    images_root = ROOT / "assets" / "images"
    removed = 0
    for theme_dir in sorted(images_root.iterdir()):
        if not theme_dir.is_dir():
            continue
        rel_theme = theme_dir.name
        for f in theme_dir.iterdir():
            if not f.is_file():
                continue
            rel = f"{rel_theme}/{f.name}"
            if rel in allowed:
                continue
            if f.suffix.lower() in {".svg", ".json", ".bak", ".png", ".idx"}:
                f.unlink()
                removed += 1
                print(f"Removed unused: assets/images/{rel}")
    if removed == 0:
        print("No unused files under assets/images.")


def main() -> None:
    parser = argparse.ArgumentParser(description="Organize HQ SVG assets.")
    parser.add_argument(
        "--meta-only",
        action="store_true",
        help="Skip HQ rename; copy + write meta only.",
    )
    parser.add_argument(
        "--skip-prune",
        action="store_true",
        help="Do not delete unreferenced files under assets/images.",
    )
    args = parser.parse_args()

    themes = _load_themes()
    if not args.meta_only:
        rename_hq_sources(themes)
        _save_themes(themes)
    install_and_write_meta(themes)
    if not args.skip_prune:
        prune_unused_images(themes)


if __name__ == "__main__":
    main()
