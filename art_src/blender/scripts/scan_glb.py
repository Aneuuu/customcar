#!/usr/bin/env python3
"""Scan versioned files, GLB JSON, blend strings, and git log for denylist tokens.

The denylist file must stay outside the repository. Hits print location +
denylist line number only, never the token text.
Exit: 0 no hits, 1 hits, 2 missing/empty list or scan error.
"""

from __future__ import annotations

import argparse
import os
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]


def is_cjk(token: str) -> bool:
    return any("\u4e00" <= ch <= "\u9fff" for ch in token)


def load_tokens(path: Path) -> list[tuple[int, str]]:
    raw = path.read_text(encoding="utf-8")
    out: list[tuple[int, str]] = []
    for i, line in enumerate(raw.splitlines(), 1):
        tok = line.strip()
        if not tok or tok.startswith("#"):
            continue
        out.append((i, tok))
    return out


def token_in(text: str, token: str) -> bool:
    if is_cjk(token):
        return token in text
    pat = r"(?<![A-Za-z0-9])" + re.escape(token) + r"(?![A-Za-z0-9])"
    return re.search(pat, text, re.IGNORECASE) is not None


def glb_strings(path: Path) -> str:
    data = path.read_bytes()
    if data[:4] != b"glTF" or len(data) < 20:
        return ""
    chunk_len = struct.unpack_from("<I", data, 12)[0]
    chunk_type = data[16:20]
    if chunk_type not in (b"JSON", b"json"):
        return ""
    return data[20 : 20 + chunk_len].decode("utf-8", errors="ignore")


def blend_strings(path: Path) -> str:
    data = path.read_bytes()
    chunks: list[str] = []
    buf = bytearray()
    for b in data:
        if 32 <= b < 127:
            buf.append(b)
        else:
            if len(buf) >= 4:
                chunks.append(buf.decode("ascii"))
            buf.clear()
    if len(buf) >= 4:
        chunks.append(buf.decode("ascii"))
    return "\n".join(chunks)


def git_ls_files(root: Path) -> list[Path]:
    r = subprocess.run(
        ["git", "ls-files", "-z"],
        cwd=root,
        capture_output=True,
        check=False,
    )
    if r.returncode != 0:
        raise RuntimeError(r.stderr.decode("utf-8", errors="ignore")[:400])
    names = [n for n in r.stdout.decode("utf-8", errors="ignore").split("\0") if n]
    return [root / n for n in names]


def git_log_text(root: Path, base: str) -> list[tuple[str, str]]:
    r = subprocess.run(
        ["git", "log", f"{base}..HEAD", "--format=%H%x09%s%x09%b"],
        cwd=root,
        capture_output=True,
        check=False,
    )
    if r.returncode != 0:
        raise RuntimeError(r.stderr.decode("utf-8", errors="ignore")[:400])
    rows: list[tuple[str, str]] = []
    for line in r.stdout.decode("utf-8", errors="replace").splitlines():
        if not line.strip():
            continue
        parts = line.split("\t", 2)
        sha = parts[0] if parts else ""
        body = " ".join(parts[1:])
        rows.append((sha, body))
    return rows


def scan(root: Path, tokens: list[tuple[int, str]], *, base: str, with_git: bool) -> list[str]:
    hits: list[str] = []
    files = git_ls_files(root) if with_git else [p for p in root.rglob("*") if p.is_file()]
    text_suffix = {
        ".gd",
        ".tscn",
        ".json",
        ".md",
        ".py",
        ".svg",
        ".godot",
        ".txt",
        ".import",
        ".tres",
        ".cfg",
        ".yml",
        ".yaml",
        ".toml",
        ".csv",
        ".xml",
        ".shader",
        ".gdshader",
    }
    for path in files:
        rel = str(path.relative_to(root)) if path.is_relative_to(root) else str(path)
        for lineno, tok in tokens:
            if token_in(rel, tok):
                hits.append(f"path:{rel} denylist#{lineno}")
        suf = path.suffix.lower()
        blob = ""
        try:
            if suf == ".glb":
                blob = glb_strings(path)
            elif suf == ".blend":
                blob = blend_strings(path)
            elif suf in text_suffix or path.name in {"Makefile", "LICENSE", "Dockerfile"}:
                blob = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        if not blob:
            continue
        for lineno, tok in tokens:
            if token_in(blob, tok):
                hits.append(f"file:{rel} denylist#{lineno}")
    if with_git:
        for sha, body in git_log_text(root, base):
            for lineno, tok in tokens:
                if token_in(body, tok):
                    hits.append(f"git:{sha[:12]} denylist#{lineno}")
    return hits


def write_minimal_glb(path: Path, node_name: str) -> None:
    payload = (
        '{"asset":{"version":"2.0"},"nodes":[{"name":"%s"}],"scenes":[{"nodes":[0]}],"scene":0}'
        % node_name
    ).encode("utf-8")
    while len(payload) % 4:
        payload += b" "
    header = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(payload))
    chunk = struct.pack("<I4s", len(payload), b"JSON") + payload
    path.write_bytes(header + chunk)


def control_test() -> int:
    probe = "zxqwvprobe"
    with tempfile.TemporaryDirectory(prefix="a20ctrl_") as td:
        root = Path(td)
        (root / "assets" / "models").mkdir(parents=True)
        (root / f"{probe}_slot.gd").write_text("print('ok')\n", encoding="utf-8")
        (root / "note.gd").write_text(f"var mark = {probe}\n", encoding="utf-8")
        (root / "decoy.gd").write_text(f"var x = foo{probe}bar\n", encoding="utf-8")
        write_minimal_glb(root / "assets" / "models" / "probe.glb", probe)
        den = root / "list.txt"
        den.write_text(probe + "\n", encoding="utf-8")
        tokens = load_tokens(den)
        hits = scan(root, tokens, base="HEAD", with_git=False)
        kinds = {h.split(":", 1)[0] for h in hits}
        nested = any(h.startswith("file:decoy.gd") for h in hits)
        path_hit = any("zxqwvprobe_slot.gd" in h for h in hits)
        text_hit = any(h.startswith("file:note.gd") for h in hits)
        glb_hit = any("probe.glb" in h for h in hits)
        ok = path_hit and text_hit and glb_hit and not nested
        print("control path=%s text=%s glb=%s nested=%s kinds=%s n=%d" % (path_hit, text_hit, glb_hit, nested, sorted(kinds), len(hits)))
        return 0 if ok else 1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--denylist")
    ap.add_argument("--root", default=str(REPO))
    ap.add_argument("--base", default="main")
    ap.add_argument("--control-test", action="store_true")
    args = ap.parse_args()
    if args.control_test:
        return control_test()
    if not args.denylist:
        print("denylist missing", file=sys.stderr)
        return 2
    dpath = Path(args.denylist)
    if not dpath.is_file():
        print("denylist missing", file=sys.stderr)
        return 2
    try:
        tokens = load_tokens(dpath)
    except OSError as e:
        print(f"denylist read error {e}", file=sys.stderr)
        return 2
    if not tokens:
        print("denylist empty", file=sys.stderr)
        return 2
    root = Path(args.root).resolve()
    try:
        hits = scan(root, tokens, base=args.base, with_git=True)
    except Exception as e:
        print(f"scan error {e}", file=sys.stderr)
        return 2
    for h in hits:
        print(h)
    print(f"hits={len(hits)} tokens={len(tokens)}")
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main())
