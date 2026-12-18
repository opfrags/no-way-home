#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) - One-Click Master Auto-Importer Runner.

Executes Steps 01 through 04 sequentially inside Unreal Editor Python:
  01_import_textures_and_materials.py
  02_import_characters_and_anims.py
  03_import_vehicles_and_environment.py
  04_build_harare_world_partition.py

Writes a structured execution report to Tools/UE5Import/ue5_import_report.json.
"""

from __future__ import annotations

import importlib.util
import json
import sys
import time
import traceback
from pathlib import Path
from typing import Any

import unreal

SCRIPT_DIR = Path(__file__).resolve().parent
REPORT_PATH = SCRIPT_DIR / "ue5_import_report.json"

PIPELINE_STEPS = [
    "01_import_textures_and_materials.py",
    "02_import_characters_and_anims.py",
    "03_import_vehicles_and_environment.py",
    "04_build_harare_world_partition.py",
]


def _log(msg: str) -> None:
    unreal.log(f"[NWH-MasterImport] {msg}")


def _err(msg: str) -> None:
    unreal.log_error(f"[NWH-MasterImport] {msg}")


def _run_step(script_name: str) -> dict[str, Any]:
    script_path = SCRIPT_DIR / script_name
    if not script_path.exists():
        raise FileNotFoundError(f"Importer step not found: {script_path}")

    module_name = f"nwh_import_{script_path.stem}"
    spec = importlib.util.spec_from_file_location(module_name, str(script_path))
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load Python module spec for {script_path}")

    module = importlib.util.module_from_spec(spec)
    sys.modules[module_name] = module
    spec.loader.exec_module(module)

    if not hasattr(module, "run"):
        raise AttributeError(f"{script_name} does not expose a run() entry point")

    t0 = time.perf_counter()
    output = module.run()
    elapsed = round(time.perf_counter() - t0, 2)
    return {
        "script": script_name,
        "status": "ok",
        "elapsed_sec": elapsed,
        "result": output,
    }


def main() -> int:
    _log("==============================================================")
    _log("  NO WAY HOME (HARARE, ZIMBABWE) - UE5 ONE-CLICK AUTO-IMPORT  ")
    _log("==============================================================")

    t_start = time.perf_counter()
    report: dict[str, Any] = {
        "project": "NoWayHomeUE5",
        "steps": [],
        "status": "ok",
    }

    for idx, step_script in enumerate(PIPELINE_STEPS, start=1):
        _log(f"[{idx}/{len(PIPELINE_STEPS)}] Running {step_script}...")
        try:
            step_res = _run_step(step_script)
            report["steps"].append(step_res)
            _log(f"[{idx}/{len(PIPELINE_STEPS)}] {step_script} OK ({step_res['elapsed_sec']}s)")
        except Exception as exc:
            tb = traceback.format_exc()
            _err(f"[{idx}/{len(PIPELINE_STEPS)}] FAILED {step_script}: {exc}\n{tb}")
            report["steps"].append(
                {
                    "script": step_script,
                    "status": "error",
                    "error": str(exc),
                }
            )
            report["status"] = "failed"
            break

    report["total_elapsed_sec"] = round(time.perf_counter() - t_start, 2)

    try:
        REPORT_PATH.write_text(json.dumps(report, indent=2), encoding="utf-8")
        _log(f"Saved import report to {REPORT_PATH}")
    except Exception as exc:
        _err(f"Could not write report {REPORT_PATH}: {exc}")

    _log(f"Pipeline finished with status={report['status']} in {report['total_elapsed_sec']}s.")
    return 0 if report["status"] == "ok" else 1


if __name__ == "__main__":
    raise SystemExit(main())
