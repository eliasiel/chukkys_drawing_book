"""Coloring pages pre-colored for Play screenshots and in-app demo mode."""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets" / "images"

WOOD_SVG = ROOT / "assets" / "UI" / "simple-rectangle-wodden-texture-.svg"
SHOWCASE: tuple[dict, ...] = (
    {
        "slug": "animals_turtle",
        "title": "Animals — Turtle",
        "svg": ASSETS / "Animals" / "1-coloring-page-of-a-small-turtle-walking-slowly--.svg",
        "frame_bgr": (102, 138, 255),
        "theme": "animals",
    },
    {
        "slug": "animals_sheep",
        "title": "Animals — Sheep",
        "svg": ASSETS / "Animals" / "coloring-page-of-a-fluffy-sheep-standing-in-a-fiel.svg",
        "frame_bgr": (102, 138, 255),
        "theme": "animals",
    },
    {
        "slug": "dinosaurs_trex",
        "title": "Dinosaurs — T-Rex",
        "svg": ASSETS / "Dinosaurs" / "coloring-page-of-a-friendly-tyrannosaurus-rex-stan (1).svg",
        "frame_bgr": (106, 187, 102),
        "theme": "dinosaurs",
    },
    {
        "slug": "fantasy_unicorn",
        "title": "Fantasy — Unicorn",
        "svg": ASSETS / "Fantasy" / "coloring-page-of-a-magical-unicorn-standing-on-a-h.svg",
        "frame_bgr": (122, 64, 236),
        "theme": "fantasy",
    },
    {
        "slug": "space_rocket",
        "title": "Space — Rocket",
        "svg": ASSETS / "Space" / "coloring-page-of-a-rocket-ship-launching-into-spac.svg",
        "frame_bgr": (192, 107, 92),
        "theme": "space",
    },
    {
        "slug": "beach_umbrella",
        "title": "The Beach — Umbrella",
        "svg": ASSETS / "The Beach" / "coloring-page-of-a-beach-umbrella-and-chair-facing.svg",
        "frame_bgr": (209, 208, 77),
        "theme": "beach",
    },
    {
        "slug": "monsters_cartoon",
        "title": "Monsters — Friendly cartoon monster",
        "svg": ASSETS / "Monsters" / "coloring-page-of-a-friendly-cartoon-monster-with-b.svg",
        "frame_bgr": (188, 71, 171),
        "theme": "monsters",
    },
    {
        "slug": "transportation_train",
        "title": "Transportation — Train",
        "svg": ASSETS / "Transportation" / "coloring-page-of-a-cheerful-train-with-rounded-wag.svg",
        "frame_bgr": (246, 182, 41),
        "theme": "transportation",
    },
    {
        "slug": "holidays_christmas",
        "title": "Holidays — Christmas tree",
        "svg": ASSETS / "Holidays" / "coloring-page-of-a-family-decorating-a-christmas-t.svg",
        "frame_bgr": (67, 112, 255),
        "theme": "holidays",
    },
    {
        "slug": "family_birthday",
        "title": "Family — Birthday",
        "svg": ASSETS / "Family" / "coloring-page-of-a-family-celebrating-a-birthday-w.svg",
        "frame_bgr": (40, 202, 255),
        "theme": "family",
    },
)
