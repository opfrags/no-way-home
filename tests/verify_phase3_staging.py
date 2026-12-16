#!/usr/bin/env python3
"""Automated QA verification suite for No Way Home Phase 3 staging (P3-10).

Validates every file under /working_dir/c_3751b31ea6c1fd78/phase3_staging/ matching:
- .glb  : glTF 2.0 binary header (magic 'glTF', version 2, exact length), valid JSON chunk,
          and bounds-checked optional BIN chunk
- .json : non-empty, strict valid JSON syntax (no NaN/Infinity)
- .gd   : non-empty valid UTF-8 with valid extends and/or class_name GDScript header
- .tscn : non-empty valid UTF-8 with [gd_scene header, well-formed section headers,
          and at least one [node declaration
"""

from __future__ import annotations

import argparse
import json
import re
import struct
import sys
from pathlib import Path
from typing import Dict, List, Tuple

DEFAULT_STAGING_ROOT = Path("/working_dir/c_3751b31ea6c1fd78/phase3_staging")

EXTENDS_RE = re.compile(
    r"^[ \t]*extends[ \t]+[A-Za-z_][A-Za-z0-9_.\"]*[ \t]*$", re.MULTILINE
)
CLASS_NAME_RE = re.compile(
    r"^[ \t]*class_name[ \t]+[A-Za-z_][A-Za-z0-9_]*(?:[ \t]+extends[ \t]+[A-Za-z_][A-Za-z0-9_.\"]*)?[ \t]*$",
    re.MULTILINE,
)
TSCN_SECTION_RE = re.compile(r"^\[[a-z_]+(?:\s+[^\]]*)?\]\s*$", re.MULTILINE)


def _reject_json_constant(token: str) -> None:
    raise ValueError(f"invalid non-standard JSON constant: {token!r}")


def verify_glb(path: Path) -> Tuple[bool, str]:
    try:
        data = path.read_bytes()
    except OSError as exc:
        return False, f"read error: {exc}"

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
    json_end = 20 + chunk_length
    if json_end > len(data):
        return False, f"JSON chunk exceeds file size ({json_end} > {len(data)})"

    try:
        payload = json.loads(
            data[20:json_end].decode("utf-8"),
            parse_constant=_reject_json_constant,
        )
    except Exception as exc:
        return False, f"invalid glTF JSON chunk: {exc}"

    if not isinstance(payload, dict) or "asset" not in payload:
        return False, "glTF JSON chunk missing top-level 'asset' object"

    # Validate any trailing chunks (e.g. BIN\x00)
    offset = json_end
    bin_bytes = 0
    while offset < len(data):
        if offset + 8 > len(data):
            return False, f"truncated trailing chunk header at byte {offset}"
        c_len, c_type = struct.unpack_from("<I4s", data, offset)
        if offset + 8 + c_len > len(data):
            return False, f"chunk {c_type!r} exceeds file size ({offset + 8 + c_len} > {len(data)})"
        if c_type == b"BIN\x00":
            bin_bytes += c_len
        offset += 8 + c_len

    gltf_ver = payload.get("asset", {}).get("version", "?")
    meshes = len(payload.get("meshes", []))
    nodes = len(payload.get("nodes", []))
    return True, f"glTF {gltf_ver}, {len(data)} bytes, {meshes} mesh(es), {nodes} node(s), {bin_bytes}B BIN"


def verify_json(path: Path) -> Tuple[bool, str]:
    try:
        text = path.read_text(encoding="utf-8")
    except Exception as exc:
        return False, f"UTF-8 read error: {exc}"

    if not text.strip():
        return False, "file is empty"
    try:
        parsed = json.loads(text, parse_constant=_reject_json_constant)
    except Exception as exc:
        return False, f"JSON parse error: {exc}"

    kind = type(parsed).__name__
    size = len(parsed) if isinstance(parsed, (dict, list)) else 1
    return True, f"valid JSON ({kind}, {size} top-level entries)"


def verify_gd(path: Path) -> Tuple[bool, str]:
    try:
        text = path.read_text(encoding="utf-8")
    except Exception as exc:
        return False, f"UTF-8 read error: {exc}"

    if not text.strip():
        return False, "file is empty"

    extends_match = EXTENDS_RE.search(text)
    class_match = CLASS_NAME_RE.search(text)
    if not extends_match and not class_match:
        return False, "missing valid 'extends' or 'class_name' header"

    if text.count('"""') % 2 != 0:
        return False, "unterminated triple-quoted string"

    headers: List[str] = []
    if extends_match:
        headers.append(extends_match.group(0).strip())
    if class_match:
        headers.append(class_match.group(0).strip())
    return True, f"{len(text.splitlines())} lines ({'; '.join(headers)})"


def verify_tscn(path: Path) -> Tuple[bool, str]:
    try:
        text = path.read_text(encoding="utf-8")
    except Exception as exc:
        return False, f"UTF-8 read error: {exc}"

    stripped = text.lstrip()
    if not stripped:
        return False, "file is empty"
    if not stripped.startswith("[gd_scene"):
        first_line = stripped.splitlines()[0] if stripped.splitlines() else ""
        return False, f"invalid header {first_line!r} (expected '[gd_scene')"
    if "[node " not in text:
        return False, "missing '[node ' declaration"

    for lineno, line in enumerate(text.splitlines(), start=1):
        s = line.strip()
        if s.startswith("[") and not s.endswith("]"):
            return False, f"unclosed section header at line {lineno}: {s!r}"

    node_count = text.count("[node ")
    ext_count = text.count("[ext_resource ")
    return True, f"valid Godot scene ({node_count} node(s), {ext_count} ext_resource(s))"


VERIFIERS = {
    ".glb": verify_glb,
    ".json": verify_json,
    ".gd": verify_gd,
    ".tscn": verify_tscn,
}


def verify_directory(root: Path) -> Dict[str, object]:
    counts: Dict[str, List[int]] = {ext: [0, 0] for ext in VERIFIERS}
    results: List[Dict[str, object]] = []
    failures: List[Tuple[str, str]] = []

    files = sorted(
        p for p in root.rglob("*") if p.is_file() and p.suffix.lower() in VERIFIERS
    )
    for path in files:
        ext = path.suffix.lower()
        ok, detail = VERIFIERS[ext](path)
        counts[ext][0] += 1
        rel = str(path.relative_to(root))
        if ok:
            counts[ext][1] += 1
        else:
            failures.append((rel, detail))
        results.append({"file": rel, "ext": ext, "ok": ok, "detail": detail})

    return {
        "root": str(root),
        "total_checked": sum(v[0] for v in counts.values()),
        "total_passed": sum(v[1] for v in counts.values()),
        "total_failed": len(failures),
        "by_type": {ext: {"checked": v[0], "passed": v[1]} for ext, v in counts.items()},
        "results": results,
        "failures": [{"file": f, "detail": d} for f, d in failures],
    }


def main(argv: List[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify No Way Home Phase 3 staging assets and scripts."
    )
    parser.add_argument(
        "root",
        nargs="?",
        default=str(DEFAULT_STAGING_ROOT),
        help=f"Staging root directory (default: {DEFAULT_STAGING_ROOT})",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Emit machine-readable JSON summary.",
    )
    args = parser.parse_args(argv)

    root = Path(args.root)
    if not root.exists():
        msg = f"ERROR: staging directory not found: {root}"
        if args.json:
            print(json.dumps({"error": msg}, indent=2))
        else:
            print(msg)
        return 1

    report = verify_directory(root)
    if args.json:
        print(json.dumps(report, indent=2))
        return 0 if report["total_failed"] == 0 else 1

    print(f"Verifying Phase 3 staging directory: {root}")
    print(f"Found {report['total_checked']} verifiable file(s).\n")
    for item in report["results"]:
        status = "PASS" if item["ok"] else "FAIL"
        print(f"  [{status}] {item['file']} — {item['detail']}")

    print("\nSummary by file type:")
    for ext in (".glb", ".json", ".gd", ".tscn"):
        info = report["by_type"][ext]
        print(f"  {ext:<6}: {info['passed']}/{info['checked']} passed")

    print(
        f"\nTOTAL: {report['total_passed']}/{report['total_checked']} passed, "
        f"{report['total_failed']} failed."
    )
    if report["failures"]:
        print("\nFailures:")
        for fail in report["failures"]:
            print(f"  - {fail['file']}: {fail['detail']}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
