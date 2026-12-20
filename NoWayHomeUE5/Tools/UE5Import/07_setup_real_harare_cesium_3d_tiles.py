#!/usr/bin/env python3
"""
No Way Home — 100% Real-Life Harare, Zimbabwe Map Builder (Cesium for Unreal + Google Photorealistic 3D Tiles).

Removes all procedural placeholder buildings and loads Google's actual 3D photogrammetry mesh
of Harare, Zimbabwe (every real street, Joina City, RBZ Tower, Eastgate, Sam Levy's Village,
Mbare Musika, RGM International Airport, Borrowdale, Avondale, Highlands, Lake Chivero)
at exact real-world GPS coordinates & 1,490m Highveld elevation with collision enabled for
driving and walking.

Prerequisite:
  1. Install free "Cesium for Unreal" plugin from Fab / Epic Games Launcher (Engine 5.4/5.5).
  2. Open Window -> Cesium -> Connect to Cesium ion (free account) and create a default project token.
  3. Run this script in Unreal Engine's Output Log (Python):
       py "Tools/UE5Import/07_setup_real_harare_cesium_3d_tiles.py"
"""
import unreal

HARARE_ORIGIN_LAT = -17.829200   # Samora Machel Ave x Julius Nyerere Way, Harare CBD
HARARE_ORIGIN_LON = 31.052200
HARARE_ORIGIN_HEIGHT_M = 1490.0  # Harare Highveld elevation (meters)
GOOGLE_PHOTOREALISTIC_3D_TILES_ION_ID = 2275207

# Exact real-world Harare GPS anchors for all 14 districts (LOC-01..LOC-14)
HARARE_REAL_GPS_ANCHORS = [
    ("LOC-01_JoinaCity_RBZ_CBD", -17.8292, 31.0522, 1492.0),
    ("LOC-02_The_Avenues", -17.8218, 31.0496, 1498.0),
    ("LOC-03_Mbare_Musika_Matapi", -17.8583, 31.0389, 1465.0),
    ("LOC-04_Graniteside_Msasa", -17.8432, 31.1125, 1502.0),
    ("LOC-05_Southerton_Workington_ZESA", -17.8485, 31.0238, 1468.0),
    ("LOC-06_WarrenPark_Highfield_KwaMereki", -17.8825, 30.9968, 1455.0),
    ("LOC-07_Avondale_ShoppingCentre", -17.8012, 31.0365, 1508.0),
    ("LOC-08_Highlands_QueenOfHearts", -17.8054, 31.0962, 1522.0),
    ("LOC-09_SamLevys_Borrowdale", -17.7604, 31.0847, 1536.0),
    ("LOC-10_MountPleasant", -17.7795, 31.0458, 1528.0),
    ("LOC-11_Chitungwiza_KuGusha", -18.0127, 31.0756, 1442.0),
    ("LOC-12_RGM_International_Airport", -17.9318, 31.0928, 1490.0),
    ("LOC-13_Epworth_BalancingRocks_Kopje", -17.8878, 31.1536, 1515.0),
    ("LOC-14_LakeChivero_Donnybrook_OldHararians", -17.8995, 30.7932, 1372.0),
]


def clear_fake_placeholders(actor_sub):
    removed = 0
    for actor in actor_sub.get_all_level_actors():
        folder = str(actor.get_folder_path())
        label = actor.get_actor_label()
        if "Harare_14Districts" in folder or label.startswith(("LOC-", "Joina", "RBZ_", "Eastgate_", "Mbare", "SamLevy")):
            actor_sub.destroy_actor(actor)
            removed += 1
    unreal.log(f"[HARARE REAL] Removed {removed} placeholder actors.")


def setup_real_harare():
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    clear_fake_placeholders(actor_sub)

    geo_cls = unreal.load_class(None, "/Script/CesiumRuntime.CesiumGeoreference")
    tileset_cls = unreal.load_class(None, "/Script/CesiumRuntime.Cesium3DTileset")
    if not geo_cls or not tileset_cls:
        raise RuntimeError(
            "CesiumForUnreal plugin is not installed/enabled yet. "
            "Install the free 'Cesium for Unreal' plugin from Fab/Epic Launcher, restart UE5, and re-run."
        )

    # 1. Georeference locked to real Harare CBD
    georef = None
    for a in actor_sub.get_all_level_actors():
        if a.get_class() == geo_cls:
            georef = a
            break
    if not georef:
        georef = actor_sub.spawn_actor_from_class(geo_cls, unreal.Vector(0, 0, 0))
    georef.set_actor_label("CesiumGeoreference_Harare")
    georef.set_editor_property("origin_latitude", HARARE_ORIGIN_LAT)
    georef.set_editor_property("origin_longitude", HARARE_ORIGIN_LON)
    georef.set_editor_property("origin_height", HARARE_ORIGIN_HEIGHT_M)

    # 2. Google Photorealistic 3D Tiles of Real Harare
    tileset = actor_sub.spawn_actor_from_class(tileset_cls, unreal.Vector(0, 0, 0))
    tileset.set_actor_label("Harare_Google_Photorealistic_3D_Tiles")
    tileset.set_editor_property("ion_asset_id", GOOGLE_PHOTOREALISTIC_3D_TILES_ION_ID)
    tileset.set_editor_property("create_physics_meshes", True)
    tileset.set_editor_property("maximum_screen_space_error", 8.0)
    tileset.set_editor_property("show_credits_on_screen", True)
    tileset.set_folder_path("Harare_RealLife_Cesium")

    # 3. Real Harare Geospatially Accurate SunSky (CAT UTC+2, Golden/Blue Hour)
    sunsky_cls = unreal.load_class(None, "/CesiumForUnreal/CesiumSunSky.CesiumSunSky_C")
    if sunsky_cls:
        sun = actor_sub.spawn_actor_from_class(sunsky_cls, unreal.Vector(0, 0, 0))
        sun.set_actor_label("Harare_Real_SunSky")
        sun.set_folder_path("Harare_RealLife_Cesium")
        for prop, val in [("time_zone", 2.0), ("solar_time", 17.5)]:
            try:
                sun.set_editor_property(prop, val)
            except Exception:
                pass

    # 4. Spawn 14 Real-World GPS Bookmark Anchors across Harare
    for name, lat, lon, elev in HARARE_REAL_GPS_ANCHORS:
        anchor = actor_sub.spawn_actor_from_class(unreal.TargetPoint, unreal.Vector(0, 0, 0))
        anchor.set_actor_label(f"GPS_{name}")
        anchor.set_folder_path("Harare_RealLife_Cesium/District_GPS_Anchors")
        try:
            ue_pos = georef.transform_longitude_latitude_height_position_to_unreal(
                unreal.Vector(lon, lat, elev)
            )
            anchor.set_actor_location(ue_pos, False, False)
        except Exception:
            pass

    unreal.EditorLevelLibrary.save_current_level()
    unreal.log("[HARARE REAL] Google Photorealistic 3D Tiles for Harare, Zimbabwe configured and saved!")


if __name__ == "__main__":
    setup_real_harare()
