#!/usr/bin/env python3
"""Copy assets/HQ/<theme>/*.svg into assets/images/<theme> with app names."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))

from hq_asset_meta import write_page_meta

THEMES: dict[str, dict] = json.loads(
    (TOOLS / "install_hq_themes.json").read_text(encoding="utf-8")
)


def _write_meta(
    theme_key: str,
    hq_dir: Path,
    src_name: str,
    dst_name: str,
    images_theme_dir: str,
) -> None:
    write_page_meta(
        theme_key=theme_key,
        images_theme_dir=images_theme_dir,
        svg_path=hq_dir / src_name,
        asset_filename=dst_name,
        meta_dir=hq_dir,
    )


def install_theme(key: str) -> None:
    cfg = THEMES[key]
    hq_dir = ROOT / "assets" / "HQ" / cfg["hq_dir"]
    dst_dir = ROOT / "assets" / "images" / cfg["dst_dir"]
    sources: list[str] = cfg["hq_sources"]
    targets: list[str] = cfg["targets"]

    if not hq_dir.is_dir():
        raise SystemExit(f"Missing HQ folder: {hq_dir}")

    if len(sources) != len(targets):
        raise SystemExit(f"{key}: HQ_SOURCES and TARGETS length mismatch")

    dst_dir.mkdir(parents=True, exist_ok=True)

    print(f"Installing HQ {key} SVGs:")
    for src_name, dst_name in zip(sources, targets, strict=True):
        src = hq_dir / src_name
        dst = dst_dir / dst_name
        if not src.is_file():
            raise SystemExit(f"Missing source: {src}")
        shutil.copy2(src, dst)
        _write_meta(key, hq_dir, src_name, dst_name, cfg["dst_dir"])
        print(f"  {src_name} -> {dst_name}")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Copy HQ vendor SVGs into shipped assets/images paths."
    )
    parser.add_argument(
        "--theme",
        choices=sorted(THEMES.keys()),
        action="append",
        help="Theme to install (repeatable). Default: all themes.",
    )
    args = parser.parse_args()
    keys = args.theme if args.theme else sorted(THEMES.keys())
    for key in keys:
        install_theme(key)


if __name__ == "__main__":
    main()
