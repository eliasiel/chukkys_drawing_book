"""Print largest regions per showcase page."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from showcase_pages import SHOWCASE
from semantic_colors import load_regions_meta

slug = sys.argv[1] if len(sys.argv) > 1 else None
for entry in SHOWCASE:
    if slug and entry["slug"] != slug:
        continue
    meta = load_regions_meta(entry["svg"])
    w = h = 4096
    big = sorted(meta.items(), key=lambda x: -x[1]["pixel_count"])[:10]
    print("===", entry["slug"], f"({len(meta)} regions) ===")
    for rid, m in big:
        nx, ny = m["centroid"][0] / w, m["centroid"][1] / h
        a = m["pixel_count"] / (w * h)
        print(
            f"  id={rid:3d} area={a:.4f} ny={ny:.2f} nx={nx:.2f} "
            f"border={m.get('touches_border')}"
        )
