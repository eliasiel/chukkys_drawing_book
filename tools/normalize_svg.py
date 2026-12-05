#!/usr/bin/env python3
"""
Normalize coloring-page SVG fills: paper -> #FFFFFF, ink -> #000000.

Usage:
  python tools/normalize_svg.py assets/images/Animals/turtle.svg
  python tools/normalize_svg.py --recursive assets/images
  python tools/normalize_svg.py path/to/page.svg --dry-run
"""

from __future__ import annotations

import argparse
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

SVG_NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG_NS)
ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")

FILL_ATTR_RE = re.compile(r"\bfill\s*:\s*([^;\"']+)", re.I)
STYLE_FILL_RE = re.compile(r'fill="([^"]+)"')


def _parse_rgb(value: str) -> tuple[int, int, int] | None:
    v = value.strip().lower()
    if v in ("none", "transparent"):
        return None
    if v == "white":
        return (255, 255, 255)
    if v == "black":
        return (0, 0, 0)
    if v.startswith("#"):
        h = v[1:]
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        if len(h) == 6:
            try:
                return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
            except ValueError:
                return None
    return None


def _luminance(r: int, g: int, b: int) -> float:
    return 0.299 * r + 0.587 * g + 0.114 * b


def normalize_fill_color(
    raw: str,
    *,
    paper_min_lum: float,
    ink_max_lum: float,
) -> tuple[str | None, bool]:
    """Return (normalized_hex_or_none, changed)."""
    rgb = _parse_rgb(raw)
    if rgb is None:
        return None, False
    r, g, b = rgb
    lum = _luminance(r, g, b)
    if lum >= paper_min_lum:
        target = "#FFFFFF"
    elif lum <= ink_max_lum:
        target = "#000000"
    else:
        # Anti-alias fringe between paper and ink → treat as ink.
        target = "#000000"
    current = f"#{r:02X}{g:02X}{b:02X}"
    return target, current != target


def _set_style_fill(style: str, new_fill: str) -> str:
    if FILL_ATTR_RE.search(style):
        return FILL_ATTR_RE.sub(f"fill:{new_fill}", style, count=1)
    sep = ";" if style.strip() and not style.strip().endswith(";") else ""
    return f"{style}{sep}fill:{new_fill}"


def normalize_svg_tree(
    root: ET.Element,
    *,
    paper_min_lum: float,
    ink_max_lum: float,
) -> dict[str, int]:
    stats = {"paper": 0, "ink": 0, "unchanged": 0, "skipped": 0}

    for el in root.iter():
        tag = el.tag.split("}")[-1] if "}" in el.tag else el.tag
        if tag not in ("path", "rect", "circle", "ellipse", "polygon", "polyline"):
            continue

        fill_raw = el.get("fill")
        if fill_raw is not None:
            norm, changed = normalize_fill_color(
                fill_raw, paper_min_lum=paper_min_lum, ink_max_lum=ink_max_lum
            )
            if norm is None:
                stats["skipped"] += 1
            elif changed:
                el.set("fill", norm)
                stats["paper" if norm == "#FFFFFF" else "ink"] += 1
            else:
                stats["unchanged"] += 1

        style = el.get("style")
        if style and "fill" in style.lower():
            m = FILL_ATTR_RE.search(style)
            if m:
                norm, changed = normalize_fill_color(
                    m.group(1), paper_min_lum=paper_min_lum, ink_max_lum=ink_max_lum
                )
                if norm is None:
                    stats["skipped"] += 1
                elif changed:
                    el.set("style", _set_style_fill(style, norm))
                    stats["paper" if norm == "#FFFFFF" else "ink"] += 1
                else:
                    stats["unchanged"] += 1

    return stats


def normalize_file(
    svg_path: Path,
    *,
    paper_min_lum: float,
    ink_max_lum: float,
    dry_run: bool,
    backup: bool,
) -> bool:
    try:
        tree = ET.parse(svg_path)
    except ET.ParseError as exc:
        print(f"  parse error: {exc}", file=sys.stderr)
        return False

    stats = normalize_svg_tree(
        tree.getroot(),
        paper_min_lum=paper_min_lum,
        ink_max_lum=ink_max_lum,
    )
    changed = stats["paper"] + stats["ink"]
    print(
        f"  {svg_path.name}: "
        f"{changed} fills normalized "
        f"(paper->white {stats['paper']}, ink->black {stats['ink']}, "
        f"unchanged {stats['unchanged']})"
    )
    if dry_run or changed == 0:
        return True

    if backup:
        bak = svg_path.with_suffix(svg_path.suffix + ".bak")
        shutil.copy2(svg_path, bak)
        print(f"  backup -> {bak.name}")

    tree.write(svg_path, encoding="utf-8", xml_declaration=True)
    return True


def _iter_svgs(root: Path) -> list[Path]:
    return sorted(p for p in root.rglob("*.svg") if p.is_file())


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Normalize SVG paper/ink fills to #FFFFFF / #000000.",
    )
    parser.add_argument("svg", type=Path, nargs="?", help="Single SVG file")
    parser.add_argument(
        "--recursive",
        type=Path,
        default=None,
        metavar="DIR",
        help="Normalize every *.svg under DIR",
    )
    parser.add_argument(
        "--paper-min-lum",
        type=float,
        default=250.0,
        help="Luminance >= this -> white (default 250)",
    )
    parser.add_argument(
        "--ink-max-lum",
        type=float,
        default=40.0,
        help="Luminance <= this -> black (default 40)",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Report changes without writing files",
    )
    parser.add_argument(
        "--backup",
        action="store_true",
        help="Keep .svg.bak before overwriting",
    )
    args = parser.parse_args()

    if args.recursive is not None:
        paths = _iter_svgs(args.recursive.resolve())
    elif args.svg is not None:
        paths = [args.svg.resolve()]
    else:
        parser.error("svg path or --recursive is required")
        return 1

    ok = fail = 0
    for path in paths:
        if not path.is_file():
            print(f"Missing: {path}", file=sys.stderr)
            fail += 1
            continue
        print(path)
        if normalize_file(
            path,
            paper_min_lum=args.paper_min_lum,
            ink_max_lum=args.ink_max_lum,
            dry_run=args.dry_run,
            backup=args.backup,
        ):
            ok += 1
        else:
            fail += 1

    if len(paths) > 1:
        print(f"Done: {ok} ok, {fail} failed")
    return 0 if fail == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
