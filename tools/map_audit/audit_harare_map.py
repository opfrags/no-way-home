#!/usr/bin/env python3
"""
No Way Home — Offline OSM, Scene (.tscn), Script (.gd) & Asset Audit Tool

Standalone Python 3 CI/offline validator for the Harare map repository.
Usage:
    python3 tools/map_audit/audit_harare_map.py
    python3 tools/map_audit/audit_harare_map.py --repo-root /path/to/no-way-home --json
"""

from __future__ import annotations

import argparse
import json
import re
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any

SKIP_DIRS: frozenset[str] = frozenset({".git", ".godot", ".import", "__pycache__", ".venv"})
GATED_ASSET_EXTS: frozenset[str] = frozenset({".glb", ".gltf", ".fbx", ".blend", ".obj"})

SAFE_EXPORT_TYPES: frozenset[str] = frozenset({
    "bool", "int", "float", "String", "StringName", "NodePath",
    "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i",
    "Rect2", "Rect2i", "Transform2D", "Transform3D", "Basis", "Quaternion",
    "Plane", "AABB", "Color", "Array", "Dictionary",
    "PackedByteArray", "PackedInt32Array", "PackedInt64Array",
    "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray",
    "PackedVector2Array", "PackedVector3Array", "PackedColorArray",
    "Resource", "PackedScene", "Script", "Material", "StandardMaterial3D",
    "ShaderMaterial", "ORMMaterial3D", "Mesh", "ArrayMesh", "PrimitiveMesh",
    "BoxMesh", "CylinderMesh", "SphereMesh", "PlaneMesh", "QuadMesh", "CapsuleMesh",
    "Texture", "Texture2D", "AudioStream", "Shape3D", "BoxShape3D", "SphereShape3D",
    "CapsuleShape3D", "ConcavePolygonShape3D", "ConvexPolygonShape3D",
    "Curve", "Curve2D", "Curve3D", "Gradient", "Environment", "Font", "Theme",
    "StyleBox", "Callable", "Variant",
})

KNOWN_NODE_TYPES: frozenset[str] = frozenset({
    "Node", "Node2D", "Node3D", "Marker2D", "Marker3D", "Area2D", "Area3D",
    "StaticBody2D", "StaticBody3D", "RigidBody2D", "RigidBody3D",
    "CharacterBody2D", "CharacterBody3D", "VehicleBody3D", "VehicleWheel3D",
    "PhysicsBody3D", "CollisionObject3D", "CollisionShape2D", "CollisionShape3D",
    "Camera2D", "Camera3D", "SpringArm3D", "MeshInstance3D", "MultiMeshInstance3D",
    "GeometryInstance3D", "VisualInstance3D", "Light3D", "DirectionalLight3D",
    "OmniLight3D", "SpotLight3D", "RayCast2D", "RayCast3D", "ShapeCast3D",
    "AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D",
    "AnimationPlayer", "Timer", "Control", "CanvasLayer", "Label", "Button",
    "Panel", "PanelContainer", "VBoxContainer", "HBoxContainer", "MarginContainer",
    "TextureRect", "ColorRect", "ProgressBar", "CSGShape3D", "CSGBox3D",
    "CSGCylinder3D", "CSGCombiner3D", "Path3D", "PathFollow3D",
    "NavigationAgent3D", "NavigationRegion3D", "WorldEnvironment",
})

VARIANT_INFERENCE_PATTERNS: tuple[tuple[re.Pattern[str], str], ...] = (
    (re.compile(r"\.get\s*\("), "Dictionary/Object .get() returns Variant"),
    (re.compile(r"\.get_meta\s*\("), ".get_meta() returns Variant"),
    (re.compile(r"\bJSON\.parse_string\s*\("), "JSON.parse_string() returns Variant"),
    (re.compile(r"\b[a-z_][a-z0-9_]*\.new\s*\("), "dynamic/Variant .new() returns Variant"),
    (re.compile(r"\.pop_(?:back|front|at)\s*\("), "Array .pop_*() returns Variant"),
    (re.compile(r"\[\s*[^\]]+\s*\]\s*$"), "untyped Array/Dictionary indexing returns Variant"),
)


@dataclass
class Finding:
    severity: str
    category: str
    rule: str
    file: str
    line: int
    message: str


def iter_repo_files(repo_root: Path) -> list[Path]:
    files: list[Path] = []
    for p in sorted(repo_root.rglob("*")):
        if any(part in SKIP_DIRS for part in p.parts):
            continue
        if p.is_file():
            files.append(p)
    return files


def discover_custom_node_classes(gd_files: list[Path]) -> set[str]:
    custom_nodes: set[str] = set()
    extends_re = re.compile(r"^\s*extends\s+([A-Za-z_][A-Za-z0-9_]*)")
    class_re = re.compile(r"^\s*class_name\s+([A-Za-z_][A-Za-z0-9_]*)")
    class_parents: dict[str, str] = {}
    for gd in gd_files:
        text = gd.read_text(encoding="utf-8", errors="replace")
        parent = ""
        cname = ""
        for line in text.splitlines()[:40]:
            m_ext = extends_re.match(line)
            if m_ext and not parent:
                parent = m_ext.group(1)
            m_cls = class_re.match(line)
            if m_cls and not cname:
                cname = m_cls.group(1)
        if cname and parent:
            class_parents[cname] = parent
    changed = True
    while changed:
        changed = False
        for cname, parent in class_parents.items():
            if cname not in custom_nodes and (parent in KNOWN_NODE_TYPES or parent in custom_nodes):
                custom_nodes.add(cname)
                changed = True
    return custom_nodes


def audit_tscn(path: Path, repo_root: Path) -> list[Finding]:
    findings: list[Finding] = []
    rel = path.relative_to(repo_root).as_posix()
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    declared_load_steps: int | None = None
    header_line = 1
    ext_ids: set[str] = set()
    sub_ids: set[str] = set()
    ext_count = 0
    sub_count = 0

    header_re = re.compile(r"^\[gd_scene\b([^\]]*)\]")
    ext_re = re.compile(r"^\[ext_resource\b([^\]]*)\]")
    sub_re = re.compile(r"^\[sub_resource\b([^\]]*)\]")
    node_re = re.compile(r"^\[node\b([^\]]*)\]")
    section_re = re.compile(r"^\[")
    attr_id_re = re.compile(r'\bid="([^"]+)"')
    attr_path_re = re.compile(r'\bpath="([^"]+)"')
    attr_type_re = re.compile(r'\btype="([^"]+)"')
    attr_name_re = re.compile(r'\bname="([^"]+)"')
    load_steps_re = re.compile(r"\bload_steps=(\d+)")
    ext_ref_re = re.compile(r'ExtResource\(\s*"([^"]+)"\s*\)')
    sub_ref_re = re.compile(r'SubResource\(\s*"([^"]+)"\s*\)')

    current_static_body: dict[str, Any] | None = None

    def flush_static_body() -> None:
        nonlocal current_static_body
        if current_static_body is not None and not current_static_body["has_collision_layer"]:
            findings.append(Finding("WARNING", "tscn", "static_body_collision_layer", rel, current_static_body["line"],
                f"StaticBody3D node '{current_static_body['name']}' does not explicitly set `collision_layer`."))
        current_static_body = None

    for idx, line in enumerate(lines, start=1):
        stripped = line.strip()
        if section_re.match(stripped):
            flush_static_body()
        m_hdr = header_re.match(stripped)
        if m_hdr:
            header_line = idx
            m_ls = load_steps_re.search(m_hdr.group(1))
            if m_ls:
                declared_load_steps = int(m_ls.group(1))
            continue
        m_ext = ext_re.match(stripped)
        if m_ext:
            ext_count += 1
            attrs = m_ext.group(1)
            m_id = attr_id_re.search(attrs)
            if m_id:
                ext_ids.add(m_id.group(1))
            else:
                findings.append(Finding("ERROR", "tscn", "ext_resource_missing_id", rel, idx, "[ext_resource] missing id."))
            m_path = attr_path_re.search(attrs)
            if m_path and m_path.group(1).startswith("res://"):
                target = repo_root / m_path.group(1)[len("res://"):]
                if not target.exists():
                    findings.append(Finding("ERROR", "tscn", "ext_resource_missing_file", rel, idx, f"Missing: {m_path.group(1)}"))
            continue
        m_sub = sub_re.match(stripped)
        if m_sub:
            sub_count += 1
            m_id = attr_id_re.search(m_sub.group(1))
            if m_id:
                sub_ids.add(m_id.group(1))
            else:
                findings.append(Finding("ERROR", "tscn", "sub_resource_missing_id", rel, idx, "[sub_resource] missing id."))
            continue
        m_node = node_re.match(stripped)
        if m_node:
            attrs = m_node.group(1)
            m_type = attr_type_re.search(attrs)
            if m_type and m_type.group(1) == "StaticBody3D":
                m_name = attr_name_re.search(attrs)
                current_static_body = {"name": m_name.group(1) if m_name else "<unnamed>", "line": idx, "has_collision_layer": False}
            continue
        if current_static_body is not None and re.match(r"^collision_layer\s*=", stripped):
            current_static_body["has_collision_layer"] = True

    flush_static_body()
    expected_load_steps = 1 + ext_count + sub_count
    if declared_load_steps is None and expected_load_steps > 1:
        findings.append(Finding("ERROR", "tscn", "load_steps_missing", rel, header_line, f"Expected load_steps={expected_load_steps}."))
    elif declared_load_steps is not None and declared_load_steps != expected_load_steps:
        findings.append(Finding("ERROR", "tscn", "load_steps_mismatch", rel, header_line, f"load_steps={declared_load_steps} != {expected_load_steps}."))

    for idx, line in enumerate(lines, start=1):
        for ref_id in ext_ref_re.findall(line):
            if ref_id not in ext_ids:
                findings.append(Finding("ERROR", "tscn", "unresolved_ext_resource", rel, idx, f'Unresolved ExtResource("{ref_id}").'))
        for ref_id in sub_ref_re.findall(line):
            if ref_id not in sub_ids:
                findings.append(Finding("ERROR", "tscn", "unresolved_sub_resource", rel, idx, f'Unresolved SubResource("{ref_id}").'))
    return findings


def audit_gd(path: Path, repo_root: Path, custom_node_classes: set[str]) -> list[Finding]:
    findings: list[Finding] = []
    rel = path.relative_to(repo_root).as_posix()
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    comment_lines = [ln.strip() for ln in lines[:15] if ln.strip().startswith("#")]
    if len(comment_lines) < 2:
        findings.append(Finding("WARNING", "gd", "missing_header_comment", rel, 1, "Missing AGENTS.md header comment."))
    node_types = KNOWN_NODE_TYPES | custom_node_classes
    export_re = re.compile(r"^\s*@export(?:_[a-z_]+)?(?:\([^)]*\))?\s+var\s+([A-Za-z_][A-Za-z0-9_]*)\s*:\s*([A-Za-z_][A-Za-z0-9_]*)")
    walrus_re = re.compile(r"^\s*(?:var|const)\s+([A-Za-z_][A-Za-z0-9_]*)\s*:=\s*(.+)$")
    for idx, raw_line in enumerate(lines, start=1):
        code_line = raw_line.split("#", 1)[0].rstrip()
        if not code_line.strip():
            continue
        m_exp = export_re.match(code_line)
        if m_exp:
            var_name, var_type = m_exp.group(1), m_exp.group(2)
            if var_type in node_types and var_type not in SAFE_EXPORT_TYPES:
                findings.append(Finding("ERROR", "gd", "node_typed_export", rel, idx, f"Node-typed @export `{var_name}: {var_type}` — use NodePath."))
        m_wal = walrus_re.match(code_line)
        if m_wal:
            var_name, rhs = m_wal.group(1), m_wal.group(2).strip()
            for pat, reason in VARIANT_INFERENCE_PATTERNS:
                if pat.search(rhs):
                    findings.append(Finding("ERROR", "gd", "variant_inferred_type", rel, idx, f"`{var_name} := {rhs}` ({reason})."))
                    break
    return findings


def audit_repo(repo_root: Path) -> dict[str, Any]:
    all_files = iter_repo_files(repo_root)
    tscn_files = [p for p in all_files if p.suffix == ".tscn"]
    gd_files = [p for p in all_files if p.suffix == ".gd"]
    gated_assets = [p for p in all_files if p.suffix.lower() in GATED_ASSET_EXTS]
    custom_node_classes = discover_custom_node_classes(gd_files)
    findings: list[Finding] = []
    for tscn in tscn_files:
        findings.extend(audit_tscn(tscn, repo_root))
    for gd in gd_files:
        findings.extend(audit_gd(gd, repo_root, custom_node_classes))
    for asset in gated_assets:
        findings.append(Finding("WARNING", "asset_gate", "external_3d_asset_approval", asset.relative_to(repo_root).as_posix(), 0, "3D asset requires owner approval."))
    errors = [f for f in findings if f.severity == "ERROR"]
    warnings = [f for f in findings if f.severity == "WARNING"]
    return {
        "repo_root": str(repo_root),
        "counts": {
            "tscn_scanned": len(tscn_files),
            "gd_scanned": len(gd_files),
            "gated_3d_assets_found": len(gated_assets),
            "errors": len(errors),
            "warnings": len(warnings),
        },
        "passed": len(errors) == 0,
        "findings": [asdict(f) for f in findings],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Offline CI validator for No Way Home.")
    parser.add_argument("--repo-root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    report = audit_repo(args.repo_root.resolve())
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        c = report["counts"]
        print(f"[audit_harare_map] Status: {'PASS' if report['passed'] else 'FAIL'}")
        print(f"  Scanned: {c['tscn_scanned']} .tscn, {c['gd_scanned']} .gd, {c['gated_3d_assets_found']} 3D asset(s)")
        print(f"  Results: {c['errors']} error(s), {c['warnings']} warning(s)")
        for item in report["findings"]:
            loc = f"{item['file']}:{item['line']}" if item["line"] else item["file"]
            print(f"  [{item['severity']}] ({item['category']}/{item['rule']}) {loc} — {item['message']}")
    if report["counts"]["errors"] > 0 or (args.strict and report["counts"]["warnings"] > 0):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
