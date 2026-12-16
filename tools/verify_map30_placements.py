#!/usr/bin/env python3
"""Verify MAP-30 mapped-site GLB presence, header validity, and manifest path alignment."""
import json, os, re, struct, sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COMPARISON_JSON = os.path.join(REPO_ROOT, "data", "art", "map30_asset_comparison.json")
MANIFEST_GD = os.path.join(REPO_ROOT, "scripts", "world", "environment", "harare_full_map_manifest.gd")

def check_glb_header(path: str):
    if not os.path.isfile(path):
        return False, "missing"
    with open(path, "rb") as fh:
        hdr = fh.read(12)
    if len(hdr) < 12:
        return False, "truncated"
    magic, version, _ = struct.unpack("<III", hdr)
    if magic != 0x46546C67 or version != 2:
        return False, f"invalid glTF2 header (magic={hex(magic)}, v={version})"
    return True, "ok"

def main() -> int:
    with open(COMPARISON_JSON, "r", encoding="utf-8") as fh:
        data = json.load(fh)
    missing_or_bad = []
    for entry in data["matched_sites"]:
        ok, reason = check_glb_header(os.path.join(REPO_ROOT, entry["path"]))
        if not ok:
            missing_or_bad.append((entry["path"], reason))
    manifest_missing = []
    if os.path.isfile(MANIFEST_GD):
        text = open(MANIFEST_GD, "r", encoding="utf-8").read()
        for rel in sorted(set(re.findall(r"res://(assets/blender/[^\"]+\.glb)", text))):
            if not os.path.isfile(os.path.join(REPO_ROOT, rel)):
                manifest_missing.append(rel)
    print(f"MAP-30 Matched GLB Check: {len(data['matched_sites']) - len(missing_or_bad)}/{len(data['matched_sites'])} valid on disk")
    for p, r in missing_or_bad:
        print(f"  [FAIL] {p}: {r}")
    print(f"Manifest GLB Path Check: {len(manifest_missing)} broken reference(s) in harare_full_map_manifest.gd")
    for p in manifest_missing:
        print(f"  [MISMATCH] {p}")
    return 1 if missing_or_bad else 0

if __name__ == "__main__":
    sys.exit(main())
