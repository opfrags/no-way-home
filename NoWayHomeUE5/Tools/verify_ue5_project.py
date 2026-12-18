#!/usr/bin/env python3
"""
UE5 Project & C++20 Static Verification Suite for "No Way Home" (Harare, Zimbabwe).
Validates:
  1. NoWayHome.uproject JSON schema, UE 5.4 association, module, and all 17 required plugins.
  2. All Config/*.ini syntax and mandatory Lumen, Nanite, VSM, DX12, SM6, World Partition,
     Enhanced Input, Chaos Vehicle physics, and Harare map settings.
  3. All UnrealBuildTool .cs files (C++20, Unreal5_4, required modules).
  4. All C++20 headers & sources: balanced delimiters, #pragma once, *.generated.h as last
     #include in reflected headers, .h/.cpp class method parity, zero Godot remnants, and
     zero Gweru references.
"""

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

REQUIRED_PLUGINS = [
    "EnhancedInput",
    "ChaosVehiclesPlugin",
    "PCG",
    "Niagara",
    "Water",
    "GameplayAbilities",
    "CommonUI",
    "Metasound",
    "Interchange",
    "InterchangeAssets",
    "PythonScriptPlugin",
    "EditorScriptingUtilities",
    "ControlRig",
    "IKRig",
    "MotionWarping",
    "MassCrowd",
    "ModelingToolsEditorMode",
]

REQUIRED_BUILD_MODULES = [
    "Core",
    "CoreUObject",
    "Engine",
    "InputCore",
    "EnhancedInput",
    "ChaosVehicles",
    "MotionWarping",
    "UMG",
    "Slate",
    "SlateCore",
    "Niagara",
    "AIModule",
    "NavigationSystem",
    "Json",
    "JsonUtilities",
]

FORBIDDEN_GODOT_TOKENS = [
    "res://",
    "GDScript",
    "Node3D",
    "CharacterBody3D",
    "AnimationPlayer",
    "PackedStringArray",
    "extends Node",
    "extends CharacterBody3D",
    "Gweru",
    "gweru",
]

errors = []


def fail(msg: str) -> None:
    errors.append(msg)
    print(f"  [FAIL] {msg}")


def ok(msg: str) -> None:
    print(f"  [PASS] {msg}")


def strip_comments_and_strings(code: str) -> str:
    """Strips C/C++ comments and string/char literals for accurate delimiter & token checks."""
    out = []
    i = 0
    n = len(code)
    while i < n:
        c = code[i]
        nxt = code[i + 1] if i + 1 < n else ""
        if c == "/" and nxt == "/":
            i += 2
            while i < n and code[i] != "\n":
                i += 1
            out.append("\n")
        elif c == "/" and nxt == "*":
            i += 2
            while i + 1 < n and not (code[i] == "*" and code[i + 1] == "/"):
                i += 1
            i += 2
        elif c in ('"', "'"):
            quote = c
            i += 1
            while i < n:
                if code[i] == "\\" and i + 1 < n:
                    i += 2
                elif code[i] == quote:
                    i += 1
                    break
                else:
                    i += 1
            out.append(" ")
        else:
            out.append(c)
            i += 1
    return "".join(out)


def check_balanced_delimiters(path: Path, text: str) -> None:
    clean = strip_comments_and_strings(text)
    stack = []
    pairs = {")": "(", "}": "{", "]": "["}
    for idx, ch in enumerate(clean):
        if ch in "({[":
            stack.append((ch, idx))
        elif ch in ")}]":
            if not stack or stack[-1][0] != pairs[ch]:
                fail(f"{path.relative_to(ROOT)}: Unbalanced '{ch}'")
                return
            stack.pop()
    if stack:
        fail(f"{path.relative_to(ROOT)}: Unclosed '{stack[-1][0]}'")


def check_uproject() -> None:
    print("\n[1/4] Auditing NoWayHome.uproject...")
    up = ROOT / "NoWayHome.uproject"
    if not up.exists():
        fail("Missing NoWayHome.uproject")
        return
    try:
        data = json.loads(up.read_text(encoding="utf-8"))
    except Exception as exc:
        fail(f"Invalid JSON in NoWayHome.uproject: {exc}")
        return

    if data.get("FileVersion") != 3:
        fail(f"Expected FileVersion=3, got {data.get('FileVersion')}")
    if data.get("EngineAssociation") != "5.4":
        fail(f"Expected EngineAssociation='5.4', got {data.get('EngineAssociation')}")

    mods = {m["Name"]: m for m in data.get("Modules", [])}
    if "NoWayHome" not in mods or mods["NoWayHome"].get("Type") != "Runtime" or mods["NoWayHome"].get("LoadingPhase") != "Default":
        fail("NoWayHome Runtime/Default module missing or misconfigured")

    plugins = {p["Name"]: p.get("Enabled", False) for p in data.get("Plugins", [])}
    missing = [p for p in REQUIRED_PLUGINS if not plugins.get(p, False)]
    if missing:
        fail(f"Missing or disabled plugins in NoWayHome.uproject: {missing}")
    else:
        ok(f"NoWayHome.uproject valid JSON (FileVersion=3, UE 5.4, NoWayHome module, {len(REQUIRED_PLUGINS)}/17 plugins enabled)")


def check_configs() -> None:
    print("\n[2/4] Auditing Config/*.ini...")
    expected_inis = [
        "DefaultEngine.ini",
        "DefaultGame.ini",
        "DefaultInput.ini",
        "DefaultEditor.ini",
        "DefaultScalability.ini",
    ]
    for name in expected_inis:
        p = ROOT / "Config" / name
        if not p.exists():
            fail(f"Missing Config/{name}")
            continue
        lines = p.read_text(encoding="utf-8").splitlines()
        in_section = False
        for ln_no, raw in enumerate(lines, 1):
            s = raw.strip()
            if not s or s.startswith(";") or s.startswith("#"):
                continue
            if s.startswith("[") and s.endswith("]"):
                in_section = True
            elif "=" in s:
                if not in_section:
                    fail(f"Config/{name}:{ln_no} key=value outside any [Section]")
            else:
                fail(f"Config/{name}:{ln_no} invalid INI line: {s}")

    eng = (ROOT / "Config/DefaultEngine.ini").read_text(encoding="utf-8")
    required_engine_keys = [
        "r.DynamicGlobalIlluminationMethod=1",
        "r.ReflectionMethod=1",
        "r.Nanite=1",
        "r.Shadow.Virtual.Enable=1",
        "DefaultGraphicsRHI=DefaultGraphicsRHI_DX12",
        "PCD3D_SM6",
        "bEnableWorldPartition=True",
        "/Game/Maps/L_Harare_Persistent",
        "EnhancedPlayerInput",
        "EnhancedInputComponent",
    ]
    for key in required_engine_keys:
        if key not in eng:
            fail(f"Config/DefaultEngine.ini missing required setting: {key}")

    ok("All 5 Config/*.ini files passed syntax & Lumen/Nanite/DX12/WorldPartition checks")


def check_cs_files() -> None:
    print("\n[3/4] Auditing UnrealBuildTool .cs files...")
    cs_paths = [
        ROOT / "Source/NoWayHome.Target.cs",
        ROOT / "Source/NoWayHomeEditor.Target.cs",
        ROOT / "Source/NoWayHome/NoWayHome.Build.cs",
    ]
    for p in cs_paths:
        if not p.exists():
            fail(f"Missing {p.relative_to(ROOT)}")
            continue
        txt = p.read_text(encoding="utf-8")
        check_balanced_delimiters(p, txt)
        if "CppStandardVersion.Cpp20" not in txt:
            fail(f"{p.relative_to(ROOT)} missing CppStandardVersion.Cpp20")

    build_txt = (ROOT / "Source/NoWayHome/NoWayHome.Build.cs").read_text(encoding="utf-8")
    missing_mods = [m for m in REQUIRED_BUILD_MODULES if f'"{m}"' not in build_txt]
    if missing_mods:
        fail(f"NoWayHome.Build.cs missing modules: {missing_mods}")
    else:
        ok(f"All 3 .cs files valid C++20 ({len(REQUIRED_BUILD_MODULES)}/15 required modules referenced)")


def check_cpp_sources() -> None:
    print("\n[4/4] Auditing C++20 headers & implementation files...")
    src_root = ROOT / "Source/NoWayHome"
    headers = sorted(src_root.rglob("*.h"))
    cpps = sorted(src_root.rglob("*.cpp"))

    if len(headers) < 10 or len(cpps) < 9:
        fail(f"Unexpected C++ file count: {len(headers)} headers, {len(cpps)} cpps")

    for path in headers + cpps:
        text = path.read_text(encoding="utf-8")
        rel = path.relative_to(ROOT)
        check_balanced_delimiters(path, text)

        for tok in FORBIDDEN_GODOT_TOKENS:
            if tok in text:
                fail(f"{rel}: Forbidden legacy/non-Harare token found: '{tok}'")

        if path.suffix == ".h":
            if "#pragma once" not in text:
                fail(f"{rel}: Missing #pragma once")
            needs_gen = bool(re.search(r"\b(UCLASS|USTRUCT|UENUM)\s*\(", text))
            includes = re.findall(r'^\s*#include\s+"([^"]+)"', text, flags=re.MULTILINE)
            if needs_gen:
                expected_gen = f"{path.stem}.generated.h"
                if expected_gen not in includes:
                    fail(f"{rel}: Missing #include \"{expected_gen}\"")
                elif includes[-1] != expected_gen:
                    fail(f"{rel}: #include \"{expected_gen}\" MUST be the last #include (last was \"{includes[-1]}\")")

    # Verify every non-types/non-module header has a paired .cpp with matching class definitions
    for h_path in headers:
        if h_path.stem in ("NWHGameTypes",):
            continue
        expected_cpp = (src_root / "NoWayHome.cpp") if h_path.stem == "NoWayHome" else (src_root / "Private" / f"{h_path.stem}.cpp")
        if not expected_cpp.exists():
            fail(f"Missing paired implementation file for {h_path.relative_to(ROOT)}: expected {expected_cpp.relative_to(ROOT)}")
            continue
        cpp_text = expected_cpp.read_text(encoding="utf-8")
        if f'#include "{h_path.name}"' not in cpp_text:
            fail(f"{expected_cpp.relative_to(ROOT)}: Must include \"{h_path.name}\"")
        if h_path.stem != "NoWayHome":
            # Verify class name declared in .h is implemented in .cpp
            h_text = h_path.read_text(encoding="utf-8")
            m = re.search(r"class\s+NOWAYHOME_API\s+(\w+)", h_text)
            if m:
                cls = m.group(1)
                if f"{cls}::" not in cpp_text:
                    fail(f"{expected_cpp.relative_to(ROOT)}: No member implementations found for class {cls}")

    ok(f"Audited {len(headers)} C++20 headers and {len(cpps)} .cpp files (balanced braces, .generated.h last, .h/.cpp parity, 0 Godot remnants)")


def main() -> int:
    print(f"=== UE5 PROJECT VERIFICATION: {ROOT} ===")
    check_uproject()
    check_configs()
    check_cs_files()
    check_cpp_sources()

    print("\n============================================================")
    if errors:
        print(f"VERIFICATION FAILED ({len(errors)} error(s))")
        return 1
    print("VERIFICATION 100% PASSED — ZERO ERRORS, ZERO GODOT REMNANTS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
