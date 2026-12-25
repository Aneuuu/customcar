#!/usr/bin/env python3
"""Scan GLB JSON chunks and repo text for denylist tokens. Denylist is NOT in the repo."""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]


def glb_strings(path: Path) -> str:
    data = path.read_bytes()
    if data[:4] != b"glTF":
        return ""
    # GLB: 12 byte header, then JSON chunk
    if len(data) < 20:
        return ""
    chunk_len = struct.unpack_from("<I", data, 12)[0]
    chunk_type = data[16:20]
    if chunk_type not in (b"JSON", b"json"):
        return ""
    payload = data[20 : 20 + chunk_len]
    try:
        return payload.decode("utf-8", errors="ignore")
    except Exception:
        return ""


def iter_text_files(root: Path):
    skip = {".git", ".godot", "__pycache__", "blender-5.2.6-linux-x64"}
    for p in root.rglob("*"):
        if any(part in skip for part in p.parts):
            continue
        if p.suffix.lower() in {".gd", ".tscn", ".json", ".md", ".py", ".svg", ".godot", ".txt", ".import"}:
            yield p


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--denylist", required=True)
    args = ap.parse_args()
    tokens = [ln.strip() for ln in Path(args.denylist).read_text(encoding="utf-8").splitlines() if ln.strip() and not ln.startswith("#")]
    hits = []
    for glb in (REPO / "assets" / "models").rglob("*.glb"):
        blob = glb_strings(glb).lower()
        for t in tokens:
            if t.lower() in blob:
                hits.append(f"{glb}: {t}")
    for p in iter_text_files(REPO):
        try:
            text = p.read_text(encoding="utf-8", errors="ignore").lower()
        except Exception:
            continue
        for t in tokens:
            if t.lower() in text:
                hits.append(f"{p}: {t}")
    for h in hits:
        print(h)
    print(f"hits={len(hits)}")
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main())
