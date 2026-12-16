#!/usr/bin/env python3
"""Automated verification for No Way Home Phase 2 staging assets and scripts.

Validates every:
- .glb  : glTF 2.0 binary header (magic 'glTF', version 2, exact length) + valid JSON chunk
- .json : valid JSON syntax
- .gd   : non-empty with valid extends/class_name GDScript header
- .tscn : non-empty with valid [gd_scene header and node declarations
"""

from __future__ import annotations

import json
import re
import struct
import sys
from pathlib import Path
from typing import Dict, List, Tuple

DEFAULT_STAGING_ROOT = Path("/working_dir/c_3751b31ea6c1fd78/phase2_staging")
EXTENDS_RE = re.compile(r"^\s*extends\s+[A-Za-z_][A-Za-z0-9_.\"]*$", re.MULTILINE)
CLASS_NAME_RE = re.compile(r"^\s*class_name\s+[A-Za-z_][A-Za-z0-9_]*$", re.MULTILINE)


def verify_glb(path: Path) -> Tuple[bool, str]:
    data = path.read_bytes()
    if len(data) < 20:
        return False, f"file too small ({len(data)} bytes)"

    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        return False, f"invalid magic header {magic!r} (expected b'glTF')"
    if version != 2:
        return False, f"unsupported glTF version {version} (expected 2)"
    if total_length != len(data):
        return False, f"length mismatch (header={total_length}, actual={len(data)})"

    chunk_length, chunk_type = struct.unpack_from("<I4s", data, 12)
    if chunk_type != b"JSON":
        return False, f"first chunk type is {chunk_type!r} (expected b'JSON')"
    if 20 + chunk_length > len(data):
        return False, f"JSON chunk exceeds file size ({20 + chunk_length} > {len(data)})"

    try:
        json_bytes = data[20 : 20 + chunk_length]
        payload = json.loads(json_bytes.decode("utf-8"))
    except Exception as exc:
        return False, f"invalid glTF JSON chunk: {exc}"

    if not isinstance(payload, dict) or "asset" not in payload:
        return False, "glTF JSON chunk missing top-level 'asset' object"

    gltf_ver = payload.get("asset", {}).get("version", "?")
    meshes = len(payload.get("meshes", []))
    return True, f"glTF {gltf_ver}, {len(data)} bytes, {meshes} mesh(es)"


def verify_json(path: Path) -> Tuple[bool, str]:
    text = path.read_text(encoding="utf-8")
    if not text.strip():
        return False, "file is empty"
    try:
        parsed = json.loads(text)
    except Exception as exc:
        return False, f"JSON parse error: {exc}"

    kind = type(parsed).__name__
    size = len(parsed) if isinstance(parsed, (dict, list)) else 1
    return True, f"valid JSON ({kind}, {size} top-level entries)"


def verify_gd(path: Path) -> Tuple[bool, str]:
    text = path.read_text(encoding="utf-8")
    if not text.strip():
        return False, "file is empty"

    has_extends = bool(EXTENDS_RE.search(text))
    has_class_name = bool(CLASS_NAME_RE.search(text))
    if not has_extends and not has_class_name:
        return False, "missing valid 'extends' or 'class_name' header"

    headers = []
    if has_extends:
        headers.append(EXTENDS_RE.search(text).group(0).strip())
    if has_class_name:
        headers.append(CLASS_NAME_RE.search(text).group(0).strip())
    return True, f"{len(text.splitlines())} lines ({'; '.join(headers)})"


def verify_tscn(path: Path) -> Tuple[bool, str]:
    text = path.read_text(encoding="utf-8")
    stripped = text.lstrip()
    if not stripped:
        return False, "file is empty"
    if not stripped.startswith("[gd_scene"):
        first_line = stripped.splitlines()[0] if stripped.splitlines() else ""
        return False, f"invalid header {first_line!r} (expected '[gd_scene')"
    if "[node " not in text:
        return False, "missing '[node ' declaration"
    node_count = text.count("[node ")
    return True, f"valid Godot scene ({node_count} node(s))"


VERIFIERS = {
    ".glb": verify_glb,
    ".json": verify_json,
    ".gd": verify_gd,
    ".tscn": verify_tscn,
}


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_STAGING_ROOT
    if not root.exists():
        print(f"ERROR: staging directory not found: {root}")
        return 1

    counts: Dict[str, List[int]] = {ext: [0, 0] for ext in VERIFIERS}
    failures: List[Tuple[Path, str]] = []

    files = sorted(p for p in root.rglob("*") if p.is_file() and p.suffix.lower() in VERIFIERS)
    print(f"Verifying Phase 2 staging directory: {root}")
    print(f"Found {len(files)} verifiable file(s).\n")

    for path in files:
        ext = path.suffix.lower()
        ok, detail = VERIFIERS[ext](path)
        counts[ext][0] += 1
        rel = path.relative_to(root)
        status = "PASS" if ok else "FAIL"
        print(f"  [{status}] {rel} — {detail}")
        if ok:
            counts[ext][1] += 1
        else:
            failures.append((rel, detail))

    print("\nSummary by file type:")
    total_checked = 0
    total_passed = 0
    for ext in (".glb", ".json", ".gd", ".tscn"):
        checked, passed = counts[ext]
        total_checked += checked
        total_passed += passed
        print(f"  {ext:<6}: {passed}/{checked} passed")

    print(f"\nTOTAL: {total_passed}/{total_checked} passed, {len(failures)} failed.")
    if failures:
        print("\nFailures:")
        for rel, detail in failures:
            print(f"  - {rel}: {detail}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
