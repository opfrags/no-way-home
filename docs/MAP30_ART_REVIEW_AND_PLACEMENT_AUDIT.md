# MAP-30 — Mapped-Site Art Review, Rights Audit & Placement Compatibility Report

- **Task:** `MAP-30` (`agent/gemini/MAP-30`)
- **Baseline `main` SHA:** `a1dafcf97be4105970c31ecba05f4e88647f9d3c`
- **Generated (UTC):** `2026-12-16T07:51:23Z`
- **Policy Compliance (`AGENTS.md` Section 8):** Zero unapproved binary `.glb` overwrites on `main`. All 11 unmatched Phase 2/3 assets (`characters/`, `vehicles/`, `props/`) are explicitly **held out of `main`**. This draft PR delivers the verified 44-site comparison dataset, manifest path mismatch report, and automated placement verifier for integrator (`toji`) and owner review.

## Executive Summary

- **Matched Harare Landmark Sites:** `44 / 44` exact 1-to-1 path matches between `main` (`1127.3 KB` total across 44 flat untextured silhouettes) and local 1:1 walkable PBR candidates (`847,624` total triangles, `513.66 MB` unoptimized).
- **Rights & Provenance:** **100% cleared for public redistribution.** Every local candidate is procedurally authored via original Python + PIL PBR scripts with zero third-party copyrighted meshes, textures, or scans.
- **Performance & LFS Optimization Gate (Blocker Before Binary Merge):** Local candidates currently average **11.1 MB** each (`7.25–17.91 MB`) because each `.glb` embeds 30–87 uncompressed PNG PBR textures. Before replacing any approved `.glb` on `main`, textures should be deduplicated/compressed (target `< 2.5 MB` per landmark) and verified in Godot 4.3 headless import + solo/co-op walkthrough.
- **Manifest Path Mismatches Found:** `scripts/world/environment/harare_full_map_manifest.gd` on `main` references **6 `.glb` filenames** that do not match the actual committed filenames under `assets/blender/` (documented below; left untouched in this PR to avoid colliding with `MAP-27`/`MAP-28`).

## 1. Exact 44-Site Mapped Comparison (`main` vs. Local PBR Walkable Candidates)

| Mapped Site (`.glb`) | `main` Size | Candidate Tris | Candidate Size | PBR Imgs | 1:1 Dimensions (W×D×H m) | Rights | Recommendation |
|---|---:|---:|---:|---:|---|---|---|
| `avondale_mount_pleasant/avondale_clock_pavilion.glb` | 35.8 KB | 13,818 | 9.50 MB | 42 | 32.0×28.0×23.39 | Original (Cleared) | Optimize textures, then owner-approve |
| `avondale_mount_pleasant/uz_great_hall.glb` | 28.1 KB | 12,914 | 9.62 MB | 48 | 50.0×54.41×20.68 | Original (Cleared) | Optimize textures, then owner-approve |
| `belvedere_warren_park/longcheng_plaza_arch.glb` | 24.4 KB | 30,020 | 10.53 MB | 45 | 45.33×18.28×19.69 | Original (Cleared) | Optimize textures, then owner-approve |
| `belvedere_warren_park/national_sports_stadium_bowl.glb` | 58.0 KB | 26,254 | 12.77 MB | 66 | 244.2×184.0×54.22 | Original (Cleared) | Optimize textures, then owner-approve |
| `borrowdale/borrowdale_racecourse_grandstand.glb` | 4.8 KB | 29,154 | 12.05 MB | 63 | 78.0×46.5×30.93 | Original (Cleared) | Optimize textures, then owner-approve |
| `borrowdale/sam_levys_clock_tower.glb` | 10.0 KB | 14,751 | 9.35 MB | 57 | 35.38×29.02×12.3 | Original (Cleared) | Optimize textures, then owner-approve |
| `budiriro_glen_view/budiriro_civic_hall.glb` | 9.7 KB | 12,818 | 10.71 MB | 48 | 38.4×28.34×13.1 | Original (Cleared) | Optimize textures, then owner-approve |
| `budiriro_glen_view/glen_view_complex_hall.glb` | 26.8 KB | 12,152 | 11.64 MB | 57 | 42.0×30.0×10.55 | Original (Cleared) | Optimize textures, then owner-approve |
| `central_harare/africa_unity_square_fountain.glb` | 10.6 KB | 46,704 | 13.90 MB | 39 | 35.74×35.74×8.66 | Original (Cleared) | Optimize textures, then owner-approve |
| `central_harare/eastgate_biomimetic_centre.glb` | 11.3 KB | 66,474 | 17.91 MB | 57 | 83.6×62.0×38.92 | Original (Cleared) | Optimize textures, then owner-approve |
| `central_harare/first_street_mall_canopy.glb` | 11.2 KB | 49,566 | 15.71 MB | 54 | 21.6×51.0×10.1 | Original (Cleared) | Optimize textures, then owner-approve |
| `central_harare/fourth_street_kombi_rank.glb` | 8.0 KB | 26,730 | 15.76 MB | 87 | 56.33×37.0×14.5 | Original (Cleared) | Optimize textures, then owner-approve |
| `central_harare/joina_city_tower.glb` | 9.4 KB | 31,376 | 11.15 MB | 57 | 88.0×68.6×104.82 | Original (Cleared) | Optimize textures, then owner-approve |
| `central_harare/rbz_tower.glb` | 10.1 KB | 22,034 | 12.50 MB | 57 | 76.0×62.7×122.09 | Original (Cleared) | Optimize textures, then owner-approve |
| `chisipite_glen_lorne/chisipite_courtyard_pavilion.glb` | 41.1 KB | 14,809 | 12.74 MB | 48 | 35.38×26.0×7.88 | Original (Cleared) | Optimize textures, then owner-approve |
| `chisipite_glen_lorne/glen_lorne_estate_gatehouse.glb` | 13.9 KB | 13,854 | 12.63 MB | 48 | 34.44×24.0×9.45 | Original (Cleared) | Optimize textures, then owner-approve |
| `eastlea_milton_park/harare_sports_club_pavilion.glb` | 47.3 KB | 16,731 | 8.10 MB | 45 | 42.0×24.3×14.75 | Original (Cleared) | Optimize textures, then owner-approve |
| `eastlea_milton_park/parirenyatwa_canopy.glb` | 32.2 KB | 15,762 | 13.53 MB | 57 | 42.87×30.48×19.22 | Original (Cleared) | Optimize textures, then owner-approve |
| `greendale_msasa/kamfinsa_arcade.glb` | 16.2 KB | 13,060 | 8.77 MB | 51 | 41.37×20.23×10.67 | Original (Cleared) | Optimize textures, then owner-approve |
| `greendale_msasa/msasa_gantry_crane.glb` | 47.1 KB | 12,178 | 7.25 MB | 36 | 44.0×24.0×20.05 | Original (Cleared) | Optimize textures, then owner-approve |
| `hatfield_cranborne/cranborne_clock_monument.glb` | 11.3 KB | 15,862 | 9.36 MB | 42 | 22.62×22.62×23.61 | Original (Cleared) | Optimize textures, then owner-approve |
| `hatfield_cranborne/kilwinning_market_canopy.glb` | 21.2 KB | 11,252 | 10.83 MB | 66 | 35.61×20.04×6.53 | Original (Cleared) | Optimize textures, then owner-approve |
| `highfield_glen_norah/gwanzura_stadium_grandstand.glb` | 30.8 KB | 17,238 | 10.26 MB | 60 | 45.4×29.4×21.2 | Original (Cleared) | Optimize textures, then owner-approve |
| `highfield_glen_norah/machipisa_market_hall.glb` | 43.4 KB | 14,144 | 11.06 MB | 63 | 36.13×24.04×11.48 | Original (Cleared) | Optimize textures, then owner-approve |
| `highlands_park/highlands_enterprise_gate.glb` | 4.8 KB | 10,510 | 8.94 MB | 42 | 46.18×15.06×8.82 | Original (Cleared) | Optimize textures, then owner-approve |
| `highlands_park/highlands_park_mall_pavilion.glb` | 5.5 KB | 10,118 | 11.03 MB | 48 | 37.15×23.0×6.59 | Original (Cleared) | Optimize textures, then owner-approve |
| `kuwadzana_dzivarasekwa/dzivarasekwa_clock_plaza.glb` | 29.3 KB | 12,856 | 11.16 MB | 63 | 32.4×28.48×21.51 | Original (Cleared) | Optimize textures, then owner-approve |
| `kuwadzana_dzivarasekwa/kuwadzana_terminus_canopy.glb` | 81.5 KB | 11,236 | 10.18 MB | 57 | 44.0×28.0×12.23 | Original (Cleared) | Optimize textures, then owner-approve |
| `mabelreign_marlborough/marlborough_water_tower.glb` | 62.9 KB | 17,196 | 14.10 MB | 48 | 27.04×27.04×35.73 | Original (Cleared) | Optimize textures, then owner-approve |
| `mabelreign_marlborough/stortford_parade_arcade.glb` | 22.8 KB | 14,138 | 13.94 MB | 60 | 38.0×20.7×10.05 | Original (Cleared) | Optimize textures, then owner-approve |
| `mabvuku_tafara_epworth/chiremba_balancing_rocks.glb` | 42.3 KB | 16,114 | 11.47 MB | 30 | 28.0×26.0×12.19 | Original (Cleared) | Optimize textures, then owner-approve |
| `mabvuku_tafara_epworth/mabvuku_community_hall.glb` | 12.7 KB | 12,498 | 11.51 MB | 45 | 34.0×27.0×10.04 | Original (Cleared) | Optimize textures, then owner-approve |
| `mbare/mbare_musika_market_shed.glb` | 13.9 KB | 17,480 | 11.84 MB | 75 | 52.0×36.0×7.9 | Original (Cleared) | Optimize textures, then owner-approve |
| `mbare/rufaro_stadium_stand.glb` | 7.4 KB | 19,342 | 11.93 MB | 75 | 68.0×42.0×31.22 | Original (Cleared) | Optimize textures, then owner-approve |
| `ridgeway/ridgeway_corner_veranda.glb` | 5.5 KB | 11,787 | 11.58 MB | 51 | 28.56×22.06×7.77 | Original (Cleared) | Optimize textures, then owner-approve |
| `ridgeway/ridgeway_north_estate_villa.glb` | 8.8 KB | 14,096 | 11.96 MB | 54 | 32.0×28.1×10.6 | Original (Cleared) | Optimize textures, then owner-approve |
| `southerton_workington/southerton_grain_silos.glb` | 75.7 KB | 13,456 | 9.10 MB | 42 | 46.0×28.0×41.0 | Original (Cleared) | Optimize textures, then owner-approve |
| `southerton_workington/workington_foundry_hall.glb` | 58.5 KB | 12,812 | 9.90 MB | 48 | 50.0×30.0×25.57 | Original (Cleared) | Optimize textures, then owner-approve |
| `vainona_pomona/pomona_farmers_market.glb` | 32.7 KB | 13,808 | 12.50 MB | 51 | 28.15×36.0×9.96 | Original (Cleared) | Optimize textures, then owner-approve |
| `vainona_pomona/vainona_civic_rotunda.glb` | 68.4 KB | 16,124 | 10.12 MB | 39 | 31.7×31.7×19.01 | Original (Cleared) | Optimize textures, then owner-approve |
| `waterfalls_airport_road/airport_road_welcome_arch.glb` | 6.3 KB | 21,806 | 14.04 MB | 48 | 36.0×28.0×17.19 | Original (Cleared) | Optimize textures, then owner-approve |
| `waterfalls_airport_road/rgm_airport_control_tower.glb` | 12.7 KB | 18,972 | 14.83 MB | 60 | 36.0×30.0×39.73 | Original (Cleared) | Optimize textures, then owner-approve |
| `westgate/westgate_mall_fountain_court.glb` | 8.7 KB | 21,582 | 12.32 MB | 66 | 58.0×48.2×13.4 | Original (Cleared) | Optimize textures, then owner-approve |
| `westgate/westgate_traffic_circle_monument.glb` | 4.2 KB | 22,038 | 13.58 MB | 51 | 42.0×42.0×18.05 | Original (Cleared) | Optimize textures, then owner-approve |

## 2. Manifest Placement Path Mismatches Found on `main`

| Manifest Path (Broken on `main`) | Actual Committed File on `main` |
|---|---|
| `assets/blender/southerton_workington/southerton_industrial_silo.glb` | `assets/blender/southerton_workington/southerton_grain_silos.glb` |
| `assets/blender/southerton_workington/workington_factory_hall.glb` | `assets/blender/southerton_workington/workington_foundry_hall.glb` |
| `assets/blender/eastlea_milton_park/eastlea_shopping_canopy.glb` | `assets/blender/eastlea_milton_park/parirenyatwa_canopy.glb` |
| `assets/blender/eastlea_milton_park/milton_park_sports_pavilion.glb` | `assets/blender/eastlea_milton_park/harare_sports_club_pavilion.glb` |
| `assets/blender/vainona_pomona/pomona_wholesale_arcade.glb` | `assets/blender/vainona_pomona/pomona_farmers_market.glb` |
| `assets/blender/vainona_pomona/vainona_garden_pavilion.glb` | `assets/blender/vainona_pomona/vainona_civic_rotunda.glb` |

## 3. Unmatched Local Assets Held Out of `main` (11 Phase 2/3 Files)

- `assets/blender/characters/gary.glb` — 14,256 tris, 2.28 MB, 0.87×0.33×1.82 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/characters/munashe_jeremy.glb` — 13,852 tris, 2.54 MB, 0.83×0.33×1.8 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/characters/tariro.glb` — 16,952 tris, 2.42 MB, 0.71×0.3×1.7 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/characters/zrp_officer.glb` — 16,244 tris, 2.00 MB, 0.82×0.33×1.8 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/props/harare_traffic_robot.glb` — 6,282 tris, 2.76 MB, 3.33×0.76×5.55 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/props/mbare_market_stall.glb` — 11,834 tris, 4.77 MB, 3.54×2.51×2.59 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/props/safehouse_weapon_locker.glb` — 5,526 tris, 2.02 MB, 1.84×1.51×2.11 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/props/zrp_roadblock_barrier.glb` — 5,442 tris, 2.05 MB, 3.24×1.01×1.26 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/vehicles/harare_kombi.glb` — 16,760 tris, 3.34 MB, 2.18×4.98×2.53 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/vehicles/mushikashika_sedan.glb` — 15,088 tris, 3.17 MB, 2.12×4.42×1.56 m (`HELD_OUT_OF_MAIN`)
- `assets/blender/vehicles/zrp_patrol_van.glb` — 16,820 tris, 3.35 MB, 2.25×5.4×2.91 m (`HELD_OUT_OF_MAIN`)
