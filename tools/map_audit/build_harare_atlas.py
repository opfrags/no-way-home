#!/usr/bin/env python3
"""
No Way Home — Harare World Atlas & District Metadata Registry Builder

Reads all OpenStreetMap district extracts in data/osm/*.json, projects every
road and building using the exact HarareGeo coordinate contract, and writes
data/atlas/harare_district_atlas.json.
"""

from __future__ import annotations

import argparse
import json
import math
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

ORIGIN_LAT: float = -17.8292
ORIGIN_LON: float = 31.0522
M_PER_DEG_LAT: float = 110574.0
DEFAULT_DATUM_ALTITUDE_M: float = 1490.0
M_PER_DEG_LON: float = 111320.0 * math.cos(math.radians(ORIGIN_LAT))
STREAMING_CELL_SIZE_M: float = 200.0
VISIBILITY_RANGE_END_M: float = 900.0
MIN_BUILDING_AREA_M2: float = 4.0


def to_world_xz(lat: float, lon: float) -> tuple[float, float]:
    return (lon - ORIGIN_LON) * M_PER_DEG_LON, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT


def path_to_xz(pts: list[Any]) -> list[tuple[float, float]]:
    return [to_world_xz(float(p[0]), float(p[1])) for p in pts if isinstance(p, (list, tuple)) and len(p) >= 2]


def signed_area_xz(poly: list[tuple[float, float]]) -> float:
    n = len(poly)
    if n < 3:
        return 0.0
    return 0.5 * sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))


def centroid_xz(poly: list[tuple[float, float]]) -> tuple[float, float]:
    if not poly:
        return 0.0, 0.0
    n = float(len(poly))
    return sum(p[0] for p in poly) / n, sum(p[1] for p in poly) / n


def cell_key(x: float, z: float, chunk: float = STREAMING_CELL_SIZE_M) -> tuple[int, int]:
    return math.floor(x / chunk), math.floor(z / chunk)


def polyline_length(pts: list[tuple[float, float]]) -> float:
    return sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1))


def zone_center_world(data: dict[str, Any]) -> tuple[float, float]:
    bbox = data.get("bbox", [-17.83, -17.82, 31.04, 31.06])
    return to_world_xz((float(bbox[0]) + float(bbox[1])) * 0.5, (float(bbox[2]) + float(bbox[3])) * 0.5)


def analyze_district(osm_path: Path, repo_root: Path) -> dict[str, Any]:
    with osm_path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    zone_id = str(data.get("zone") or osm_path.stem)
    center_x, center_z = zone_center_world(data)
    all_x: list[float] = []
    all_z: list[float] = []
    feature_centroids: list[tuple[float, float]] = []
    local_cells: set[tuple[int, int]] = set()
    roads_raw = data.get("roads", [])
    total_road_len = 0.0
    for r in roads_raw:
        pts = path_to_xz(r.get("pts", []))
        if len(pts) < 2:
            continue
        total_road_len += polyline_length(pts)
        for px, pz in pts:
            all_x.append(px)
            all_z.append(pz)
        feature_centroids.append(centroid_xz(pts))
        for i in range(len(pts) - 1):
            local_cells.add(cell_key((pts[i][0] + pts[i + 1][0]) * 0.5 - center_x, (pts[i][1] + pts[i + 1][1]) * 0.5 - center_z))
    buildings_raw = data.get("buildings", [])
    named_buildings: list[dict[str, Any]] = []
    buildable = 0
    for b in buildings_raw:
        poly = path_to_xz(b.get("pts", []))
        if len(poly) < 3:
            continue
        for px, pz in poly:
            all_x.append(px)
            all_z.append(pz)
        area = abs(signed_area_xz(poly))
        if area < MIN_BUILDING_AREA_M2:
            continue
        buildable += 1
        bcx, bcz = centroid_xz(poly)
        feature_centroids.append((bcx, bcz))
        local_cells.add(cell_key(bcx - center_x, bcz - center_z))
        bname = str(b.get("name", "")).strip()
        if bname:
            named_buildings.append({"name": bname, "area_m2": round(area, 2), "x": round(bcx, 2), "z": round(bcz, 2)})
    min_x, max_x = (min(all_x), max(all_x)) if all_x else (center_x, center_x)
    min_z, max_z = (min(all_z), max(all_z)) if all_z else (center_z, center_z)
    cx = sum(c[0] for c in feature_centroids) / len(feature_centroids) if feature_centroids else center_x
    cz = sum(c[1] for c in feature_centroids) / len(feature_centroids) if feature_centroids else center_z
    named_buildings.sort(key=lambda item: (-item["area_m2"], item["name"]))
    return {
        "zone": zone_id,
        "source_file": osm_path.relative_to(repo_root).as_posix(),
        "road_count": len(roads_raw),
        "total_road_length_m": round(total_road_len, 2),
        "building_count": len(buildings_raw),
        "buildable_building_count": buildable,
        "named_building_count": len(named_buildings),
        "world_bbox": {"min_x": round(min_x, 2), "max_x": round(max_x, 2), "min_z": round(min_z, 2), "max_z": round(max_z, 2)},
        "centroid": {"x": round(cx, 2), "z": round(cz, 2)},
        "occupied_local_cells": len(local_cells),
        "top_named_buildings": named_buildings[:15],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Harare World Atlas JSON from data/osm/*.json.")
    parser.add_argument("--repo-root", type=Path, default=Path(__file__).resolve().parents[2])
    args = parser.parse_args()
    repo_root = args.repo_root.resolve()
    osm_files = sorted((repo_root / "data" / "osm").glob("*.json"))
    districts = {analyze_district(p, repo_root)["zone"]: analyze_district(p, repo_root) for p in osm_files}
    atlas = {
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "origin_lat": ORIGIN_LAT,
        "origin_lon": ORIGIN_LON,
        "districts": districts,
    }
    out_path = repo_root / "data" / "atlas" / "harare_district_atlas.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(atlas, indent=2) + "\n", encoding="utf-8")
    print(f"[build_harare_atlas] Wrote {out_path} ({len(districts)} districts)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
