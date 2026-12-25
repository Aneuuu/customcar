#!/usr/bin/env python3
"""Write original Inkscape-compatible SVG icons. No logos or brand marks."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "art_src" / "ui"
ASSETS = ROOT / "assets" / "ui"

SVG = """<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
     width="64" height="64" viewBox="0 0 64 64" inkscape:version="1.3">
  <rect width="64" height="64" rx="12" fill="#1e232b"/>
  {inner}
</svg>
"""

ICONS = {
    "slot_platform": '<rect x="10" y="36" width="44" height="8" rx="2" fill="#c5ccd6"/><rect x="14" y="28" width="36" height="8" fill="#8b93a0"/>',
    "slot_engine": '<rect x="16" y="22" width="32" height="22" rx="3" fill="#b7bec8"/><rect x="20" y="18" width="24" height="8" fill="#8d949e"/><circle cx="22" cy="40" r="4" fill="#2c3138"/>',
    "slot_tires": '<circle cx="32" cy="32" r="18" fill="#2a2e34" stroke="#d0d5dc" stroke-width="4"/><circle cx="32" cy="32" r="6" fill="#c5ccd6"/>',
    "slot_suspension": '<rect x="30" y="12" width="4" height="40" fill="#c5ccd6"/><path d="M22 20 h20 M20 26 h24 M22 32 h20 M20 38 h24" stroke="#e2b340" stroke-width="3"/>',
    "slot_body": '<rect x="12" y="30" width="40" height="14" rx="4" fill="#c5ccd6"/><rect x="22" y="20" width="22" height="12" rx="3" fill="#9aa3ae"/>',
    "icon_install": '<path d="M18 32 h28 M32 18 v28" stroke="#7dcea0" stroke-width="5" stroke-linecap="round"/>',
    "icon_compare": '<rect x="12" y="16" width="16" height="32" fill="#6ea8d6"/><rect x="36" y="16" width="16" height="32" fill="#d6a56e"/>',
    "icon_camera": '<rect x="14" y="22" width="36" height="24" rx="4" fill="#c5ccd6"/><circle cx="32" cy="34" r="8" fill="#1e232b"/><rect x="26" y="16" width="12" height="8" fill="#c5ccd6"/>',
    "map_straight": '<rect x="18" y="12" width="28" height="40" fill="#3d3f45"/><rect x="30" y="12" width="4" height="40" fill="#e2e2a0"/>',
    "map_corner": '<path d="M16 48 h20 a12 12 0 0 0 12-12 v-20" fill="none" stroke="#c5ccd6" stroke-width="8"/>',
    "map_mixed": '<rect x="12" y="14" width="16" height="36" fill="#4a4d52"/><rect x="36" y="14" width="16" height="36" fill="#7a6a4a"/>',
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    ASSETS.mkdir(parents=True, exist_ok=True)
    for name, inner in ICONS.items():
        svg = SVG.format(inner=inner)
        (OUT / f"{name}.svg").write_text(svg, encoding="utf-8")
        (ASSETS / f"{name}.svg").write_text(svg, encoding="utf-8")
    print("wrote", len(ICONS), "svg icons")


if __name__ == "__main__":
    main()
