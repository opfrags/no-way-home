"""Fast 1-click Harare map rebuild for No Way Home (UE 5.4 / 5.5).

Run via UnrealEditor-Cmd:
    UnrealEditor-Cmd.exe NoWayHome.uproject -run=pythonscript \
        -script="Tools/UE5Import/rebuild_harare_map.py" -unattended -nop4 -nosplash -NullRHI

What this script does (without re-importing or re-downloading the 588 MB asset pack):
  1. Self-heals any (0, 0) landmark coordinates in ue5_harare_world_placement_manifest.json
     to their real Harare, Zimbabwe GPS-derived coordinates relative to Samora Machel Ave x Julius Nyerere Way.
  2. Converts all imported foliage materials to BLEND_MASKED + TwoSided with alpha cutout
     and disables Nanite on alpha-card foliage meshes.
  3. Rebuilds /Game/Maps/L_Harare_Persistent from a clean level with:
       - 35 km x 35 km Harare Highveld ground plane at Z = 0
       - Paved Harare CBD road grid (7 E-W avenues x 7 N-S streets) with lane markings & sidewalks
       - Normalized bounding-box scale + exact flush-to-ground Z placement
       - Crisp Harare Highveld sunlight and calibrated fog density (0.00045)
"""

from __future__ import annotations

import importlib.util
import json
from pathlib import Path
from typing import Any

import unreal

PROJECT_DIR = Path(unreal.Paths.project_dir()).resolve()
TOOLS_DIR = PROJECT_DIR / "Tools" / "UE5Import"
MANIFEST_PATH = PROJECT_DIR / "Content" / "Environment" / "Harare" / "ue5_harare_world_placement_manifest.json"

# Real Harare, Zimbabwe coordinates (x_cm, y_cm, lat, lon) relative to CBD origin (-17.8292, 31.0522)
HARARE_ZERO_COORD_FIXES: dict[str, tuple[float, float, float, float]] = {
    "africa_unity_square": (-7418.0, -2211.0, -17.829, 31.0515),
    "airport_road_welcome_arch": (410426.4, 764588.2, -17.898, 31.091),
    "airport_welcome_arch": (342295.0, 744163.0, -17.8965, 31.0845),
    "arcadia_community_hall": (98556.0, 207879.0, -17.848, 31.0615),
    "arcadia_hub": (77361.0, 224465.0, -17.8495, 31.0595),
    "arundel_village": (-118691.0, -604840.0, -17.7745, 31.041),
    "avondale_clock_pavilion": (-158670.0, -296722.4, -17.8025, 31.0372),
    "avondale_district": (-148363.0, -336145.0, -17.7988, 31.0382),
    "avondale_flea_market": (-142005.0, -342779.0, -17.7982, 31.0388),
    "avondale_shopping_centre": (-152602.0, -350520.0, -17.7975, 31.0378),
    "belvedere_district": (-357131.0, -35384.0, -17.826, 31.0185),
    "bluff_hill_hub": (-685650.0, -549553.0, -17.7795, 30.9875),
    "bluff_hill_industrial": (-717442.0, -505323.0, -17.7835, 30.9845),
    "bluff_hill_overlook": (-679107.6, -691241.0, -17.767, 30.988),
    "bluff_hill_plaza": (-648559.0, -582725.0, -17.7765, 30.991),
    "borrowdale_brooke_golf": (755592.0, -1229583.0, -17.718, 31.1235),
    "borrowdale_brooke_hub": (702606.0, -1190882.0, -17.7215, 31.1185),
    "borrowdale_district": (405879.0, -770701.0, -17.7595, 31.0905),
    "borrowdale_hellenic": (437671.0, -803873.0, -17.7565, 31.0935),
    "borrowdale_racecourse": (347594.0, -720942.0, -17.764, 31.085),
    "braeside_shops": (178036.0, 196822.0, -17.847, 31.069),
    "brooke_village_shops": (654917.0, -1157710.0, -17.7245, 31.114),
    "budiriro_civic_hall": (-1257908.0, 865794.0, -17.9075, 30.9335),
    "cbd_origin": (0.0, 0.0, -17.8292, 31.0522),
    "charles_prince_airport": (-1353284.0, -859160.0, -17.7515, 30.9245),
    "chiremba_balancing_rocks": (1020527.0, 666761.0, -17.8895, 31.1485),
    "chisipite_courtyard": (764789.4, -482312.9, -17.7858, 31.1245),
    "chisipite_village": (766190.0, -483208.0, -17.7855, 31.1245),
    "chitungwiza_aquatic_complex": (209828.0, 1982592.0, -18.0085, 31.072),
    "chitungwiza_corridor_hub": (257516.0, 1949420.0, -18.0055, 31.0765),
    "chitungwiza_makoni": (395282.0, 1860960.0, -17.9975, 31.0895),
    "copacabana_rank": (-80540.0, 29855.0, -17.8319, 31.0446),
    "cranborne_clock": (236321.0, 274224.0, -17.854, 31.0745),
    "cranborne_clock_monument": (278201.4, 286720.6, -17.855, 31.0785),
    "dzivarasekwa_clock_plaza": (-1239741.6, -307835.6, -17.8015, 30.935),
    "dzivarasekwa_plaza": (-1056558.0, -239946.0, -17.8075, 30.9525),
    "eastgate_centre": (55106.0, 28749.0, -17.8318, 31.0574),
    "eastlea_district": (172737.0, -85142.0, -17.8215, 31.0685),
    "first_street_mall": (-27553.0, 2211.0, -17.8294, 31.0496),
    "food_lovers_greendale": (686709.0, -151486.0, -17.8155, 31.117),
    "fourth_street_rank": (74182.0, 22115.0, -17.8312, 31.0592),
    "glen_lorne_gatehouse": (967540.0, -682242.0, -17.7675, 31.1435),
    "glen_view_complex": (-982376.0, 821565.0, -17.9035, 30.9595),
    "graniteside_gateway": (3179.0, 246580.0, -17.8515, 31.0525),
    "greendale_district": (713203.0, -134900.0, -17.817, 31.1195),
    "greystone_park_hub": (766190.0, -914447.0, -17.7465, 31.1245),
    "greystone_park_shops": (729099.0, -881275.0, -17.7495, 31.121),
    "gunhill_diplomatic_ridge": (215127.0, -510852.0, -17.783, 31.0725),
    "gunhill_hub": (183334.0, -483208.0, -17.7855, 31.0695),
    "gwanzura_stadium": (-516092.0, 710991.0, -17.8935, 31.0035),
    "harare_gardens": (-42389.0, -39807.0, -17.8256, 31.0482),
    "harare_institute_of_tech": (-484300.0, 102834.0, -17.8385, 31.0065),
    "harare_railway_station_nrz": (-63584.0, 88459.0, -17.8372, 31.0462),
    "harare_showgrounds": (-176976.0, -26538.0, -17.8268, 31.0355),
    "harare_sports_club": (-33912.0, -107257.0, -17.8195, 31.049),
    "harare_traffic_robot": (2115.6, -2222.6, -17.829, 31.0524),
    "hatfield_airport_junction": (231023.0, 539601.0, -17.878, 31.074),
    "hatfield_district": (405879.0, 511958.0, -17.8755, 31.0905),
    "herald_house": (-19075.0, -6634.0, -17.8286, 31.0504),
    "highfield_machipisa": (-600871.0, 644646.0, -17.8875, 30.9955),
    "highlands_enterprise_gate": (373027.0, -309607.0, -17.8012, 31.0874),
    "highlands_park_district": (400581.0, -333933.0, -17.799, 31.09),
    "highlands_park_mall": (413297.0, -342779.0, -17.7982, 31.0912),
    "highlands_sports_club": (336996.0, -367106.0, -17.796, 31.084),
    "joina_city": (-46628.0, 23221.0, -17.8313, 31.0478),
    "joina_city_tower": (-46543.2, 23337.7, -17.8313, 31.0478),
    "kambuzuma_council_hall": (-680351.0, 312924.0, -17.8575, 30.988),
    "kambuzuma_hub": (-706844.0, 279752.0, -17.8545, 30.9855),
    "kambuzuma_section2_shops": (-733338.0, 246580.0, -17.8515, 30.983),
    "kamfinsa_arcade": (775367.4, -182256.5, -17.8128, 31.1255),
    "kilwinning_market": (421004.4, 492314.8, -17.8735, 31.092),
    "kuwadzana_terminus": (-1204921.0, 36489.0, -17.8325, 30.9385),
    "longcheng_plaza": (-516092.0, -40912.0, -17.8255, 31.0035),
    "mabelreign_stortford": (-526689.0, -450036.0, -17.7885, 31.0025),
    "mabvuku_community_hall": (1423227.0, 180236.0, -17.8455, 31.1865),
    "machipisa_market_hall": (-594483.6, 714578.8, -17.8935, 30.996),
    "marlborough_water_tower": (-410118.0, -715414.0, -17.7645, 31.0135),
    "mbare_magaba": (-113392.0, 263166.0, -17.853, 31.0415),
    "mbare_market_stall": (-137514.0, 328950.7, -17.8588, 31.0392),
    "mbare_musika": (-139885.0, 335039.0, -17.8595, 31.039),
    "mbare_stodart_hall": (-166379.0, 368211.0, -17.8625, 31.0365),
    "meikles_hotel": (-2119.0, 8846.0, -17.83, 31.052),
    "mount_hampden_hub": (-1189025.0, -980791.0, -17.7405, 30.94),
    "mount_hampden_junction": (-1088350.0, -892332.0, -17.7485, 30.9495),
    "mount_pleasant_district": (-28613.0, -532967.0, -17.781, 31.0495),
    "msasa_gantry_crane": (659009.4, 114466.0, -17.8395, 31.1145),
    "msasa_industrial_park": (670813.0, 97305.0, -17.838, 31.1155),
    "msasa_park_shops": (707904.0, 213408.0, -17.8485, 31.119),
    "mufakose_hub": (-1120142.0, 412441.0, -17.8665, 30.9465),
    "mufakose_magandanga": (-1088350.0, 390326.0, -17.8645, 30.9495),
    "mufakose_rutendo_hall": (-1151934.0, 440085.0, -17.869, 30.9435),
    "national_botanic_gardens": (-18016.0, -306290.0, -17.8015, 31.0505),
    "national_heroes_acre": (-712143.0, 36489.0, -17.8325, 30.985),
    "national_sports_stadium": (-611468.0, -74085.0, -17.8225, 30.9945),
    "new_parliament_zimbabwe": (-1236713.0, -1013964.0, -17.7375, 30.9355),
    "newlands_gunhill_edge": (236321.0, -273118.0, -17.8045, 31.0745),
    "parirenyatwa_canopy": (-67699.2, -174477.2, -17.8135, 31.0458),
    "parirenyatwa_hospital": (-60405.0, -184659.0, -17.8125, 31.0465),
    "pomona_farmers_market": (130348.0, -947619.0, -17.7435, 31.0645),
    "quinington_ridge_overlook": (835073.0, -969734.0, -17.7415, 31.131),
    "rbz_tower": (-4239.0, -17692.0, -17.8276, 31.0518),
    "reps_theatre": (-166379.0, -364894.0, -17.7962, 31.0365),
    "rgm_airport": (430253.0, 1134489.0, -17.9318, 31.0928),
    "rgm_airport_tower": (429466.8, 1140214.3, -17.9318, 31.0928),
    "ridgeway_corner_veranda": (559541.0, -306290.0, -17.8015, 31.105),
    "ridgeway_district": (572258.0, -331722.0, -17.7992, 31.1062),
    "ridgeway_north_estate_villa": (500339.4, -274496.0, -17.8045, 31.0995),
    "ridgeway_north_villa": (584975.0, -358260.0, -17.7968, 31.1074),
    "royal_harare_golf": (56166.0, -190187.0, -17.812, 31.0575),
    "rufaro_stadium": (-187573.0, 307396.0, -17.857, 31.0345),
    "rugare_hub": (-537287.0, 224465.0, -17.8495, 31.0015),
    "rugare_nrz_depot": (-484300.0, 268695.0, -17.8535, 31.0065),
    "rugare_shops": (-569079.0, 202350.0, -17.8475, 30.9985),
    "safehouse_weapon_locker": (495050.4, -268939.4, -17.805, 31.099),
    "sam_levys_village": (415417.0, -793921.0, -17.7574, 31.0914),
    "samora_machel_bridge": (-131407.0, 3317.0, -17.8295, 31.0398),
    "seke_road_manyame_bridge": (204529.0, 1551353.0, -17.9695, 31.0715),
    "southerton_grain_silos": (-356478.6, 358956.4, -17.8615, 31.0185),
    "southerton_silos": (-357131.0, 357154.0, -17.8615, 31.0185),
    "stortford_parade_arcade": (-568038.6, -424524.2, -17.791, 30.9985),
    "sunningdale_community_ground": (29673.0, 395855.0, -17.865, 31.055),
    "sunningdale_hub": (56166.0, 423498.0, -17.8675, 31.0575),
    "sunningdale_shops": (72062.0, 456671.0, -17.8705, 31.059),
    "uz_great_hall": (11635.8, -502316.6, -17.784, 31.0533),
    "uz_south_gate": (10597.0, -494266.0, -17.7845, 31.0532),
    "vainona_civic_rotunda": (336380.4, -674571.2, -17.7685, 31.084),
    "vainona_rotunda": (215127.0, -848103.0, -17.7525, 31.0725),
    "warren_park_shops": (-675052.0, 69662.0, -17.8355, 30.9885),
    "waterfalls_parktown": (-219366.0, 722048.0, -17.8945, 31.0315),
    "westgate_goodhope": (-887000.0, -748586.0, -17.7615, 30.9685),
    "westgate_mall": (-802221.0, -671184.0, -17.7685, 30.9765),
    "westgate_traffic_circle": (-770429.0, -615897.0, -17.7735, 30.9795),
    "workington_foundry": (-272352.0, 235523.0, -17.8505, 31.0265),
    "workington_foundry_hall": (-308877.6, 253381.0, -17.852, 31.023),
    "zb_life_towers": (-40270.0, -7740.0, -17.8285, 31.0484),
    "zindoga_shops": (-155781.0, 600417.0, -17.8835, 31.0375),
    "zrp_roadblock_barrier": (19040.4, 0.0, -17.8292, 31.054),
}


def _load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, str(path))
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load Python module from {path}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def patch_zero_coord_landmarks() -> int:
    """Patch any (0, 0) landmarks in the local Harare placement manifest to real Harare coordinates."""
    if not MANIFEST_PATH.exists():
        unreal.log_warning(f"[NWH Rebuild] Manifest not found at {MANIFEST_PATH}")
        return 0

    data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    patched = 0
    for lm in data.get("landmarks", []):
        lid = lm.get("id")
        if lid not in HARARE_ZERO_COORD_FIXES:
            continue
        loc = lm.get("ue5_location_cm") or {}
        x_cm = float(loc.get("x_cm", 0.0))
        y_cm = float(loc.get("y_cm", 0.0))
        if abs(x_cm) < 1.0 and abs(y_cm) < 1.0:
            fx, fy, lat, lon = HARARE_ZERO_COORD_FIXES[lid]
            lm["ue5_location_cm"] = {"x_cm": fx, "y_cm": fy, "z_cm": 0.0}
            lm["godot_pos_m"] = [round(fx / 100.0, 2), 0.0, round(fy / 100.0, 2)]
            lm["lat"] = lat
            lm["lon"] = lon
            patched += 1

    if patched > 0:
        MANIFEST_PATH.write_text(json.dumps(data, indent=2), encoding="utf-8")
        unreal.log(f"[NWH Rebuild] Patched {patched} zero-coordinate Harare landmarks in {MANIFEST_PATH.name}")
    else:
        unreal.log("[NWH Rebuild] Manifest already has valid non-zero Harare coordinates.")
    return patched


def run() -> dict[str, Any]:
    unreal.log("[NWH Rebuild] Starting fast Harare CBD map rebuild...")
    patched_coords = patch_zero_coord_landmarks()

    mod03 = _load_module("nwh_03_import", TOOLS_DIR / "03_import_vehicles_and_environment.py")
    foliage_fixed = mod03.fix_foliage_materials()

    mod04 = _load_module("nwh_04_world", TOOLS_DIR / "04_build_harare_world_partition.py")
    world_summary = mod04.run()

    summary = {
        "manifest_coords_patched": patched_coords,
        "foliage_materials_fixed": foliage_fixed,
        "world_rebuild": world_summary,
    }
    unreal.log(f"[NWH Rebuild] COMPLETE: {json.dumps(summary)}")
    return summary


if __name__ == "__main__":
    run()
