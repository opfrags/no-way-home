# SYS-07 — Dynamic Harare Weather, Field-Audio Ambience & Crowd Acoustic Engine

**Task:** `SYS-07` · **Date:** 2026-12-18 · **Engine:** Godot 4.3 Forward+ (strict-typed GDScript) · **Setting:** 100% Harare, Zimbabwe

## Staged Files
- `scripts/systems/harare_weather_director.gd` — `class_name HarareWeatherDirector` (`extends Node`)
- `scripts/systems/harare_acoustic_engine.gd` — `class_name HarareAcousticEngine` (`extends Node`)
- `scenes/systems/harare_weather_and_acoustics.tscn` — Self-contained scene wiring both controllers, lightning directional light hook, and 6 field-audio `AudioStreamPlayer` bus nodes
- `data/weather/sys07_harare_weather_presets.json` — 6 Highveld weather presets, rain slickness/friction & visibility curves, and thunderclap masking envelope
- `data/audio/sys07_district_acoustics.json` — All 14 Harare district acoustic profiles (`LOC-01`–`LOC-14`), sub-zone overrides, Mount Pleasant 94 dB choir bass config, and ZESA silence-to-12s-generator curve
- `tests/test_sys07_weather_and_acoustics.gd` — Headless `SceneTree` regression suite (30 checks)

## Architecture & Core Math

### 1. Real dB SPL Energy Summation
`HarareAcousticEngine.combine_spl_db(levels_db: PackedFloat64Array) -> float` computes true logarithmic SPL combination:
```
L_total = 10 * log10(sum_i(10^(L_i / 10)))
```
Distance attenuation (`distance_attenuate_spl_db`) uses free-field inverse-square loss `L(d) = max(0, L_0 - 20 * log10(max(d, r_0) / r_0))`.

### 2. Harare Highveld Weather (`HarareWeatherDirector`)
- **Presets:** `HIGHVELD_CLEAR_SUN`, `HIGHVELD_GOLDEN_HOUR`, `HIGHVELD_OVERCAST`, `HARARE_SUMMER_THUNDERSTORM`, `POST_STORM_DRIZZLE`, `DRY_WINTER_HAZE`.
- **Rain Slickness & Visibility Curves:** Piecewise-linear interpolation driven by `rain_intensity` (`0.0` to `1.0`), modeling initial tarmac oil-film slickness (`0.42` slickness / `0.78` friction at `0.25` rain) down to storm peak (`0.85` slickness / `0.58` friction / `210 m` visibility at `1.0` rain).
- **Thunderclap Masking Window:** Cloud-to-ground Highveld strikes emit `lightning_flashed`, followed by a `168.0 dB` thunderclap peak holding above `164.0 dB` for `1.85 s` (configurable `1.4–2.4 s`), explicitly masking `164.0 dB` TT-33 / unsuppressed gunshots.

### 3. Acoustic Masking Layers & ZESA 12s Curve (`HarareAcousticEngine`)
- **Mount Pleasant (`LOC-10`) Choir Bass:** `24.0 s` cycle with `9.5 s` `94.0 dB` crescendo window (masks footsteps `66 dB`, lockpicking `74 dB`, thermal drill `88 dB`, suppressed CZ-75 `92 dB`; drops to `52.0 dB` acoustic-only on ZESA blackout).
- **Industrial Hum:** Graniteside (`LOC-04`, `83.0 dB`), Workington (`LOC-05`, `85.0 dB`), Siyaso (`LOC-03`, `76.0 dB`), RGM Airport (`LOC-12`, `80.0 dB`).
- **Crowd Floors:** Copacabana (`LOC-01`, `78.0 dB`), Mbare Musika (`LOC-03`, `74.0 dB` / district `79.0 dB`), plus all remaining districts `LOC-01`–`LOC-14`.
- **ZESA Silence-to-12s-Diesel-Generator Curve:**
  1. `BLACKOUT_DROP` (`0.35 s`): grid hum and industrial hum drop to `0.0 dB`.
  2. `SILENCE_BLIND_SPOT_12S` (`12.0 s`): matches `SYS-02` `ZesaGridController.GENERATOR_SWITCHOVER_BLIND_SPOT_S`; generator = `0.0 dB` (eerie silence exposes footsteps).
  3. `GENSET_CRANK_RAMP` (`3.5 s` crank + `5.5 s` ramp) -> `GENSET_STEADY_ROAR` (`74–89 dB` by district).
  4. `SABOTAGED_EXTENDED_SILENCE` (`90.0 s`): triggered when diesel is contaminated (matches `SYS-02` `EXTENDED_BLACKOUT_S`).

## Weapon, Stealth & SYS-02 Integration APIs
- `HarareWeatherDirector.is_thunderclap_masking_active() -> bool`
- `HarareWeatherDirector.can_thunder_mask_shot(shot_spl_db: float = 164.0) -> bool`
- `HarareAcousticEngine.load_district_profile(district_id: String, sub_zone_id: String = "") -> Dictionary`
- `HarareAcousticEngine.evaluate_sound_masking(event_spl_db: float, event_name: String = "", distance_to_listener_m: float = 1.0, masking_margin_db: float = 0.0) -> Dictionary`
- `HarareAcousticEngine.is_gunshot_masked(gunshot_spl_db: float = 164.0, distance_to_listener_m: float = 1.0) -> bool`
- `HarareAcousticEngine.is_stealth_action_masked(action_spl_db: float, action_name: String = "stealth_action", distance_to_listener_m: float = 1.0) -> bool`
- `HarareAcousticEngine.bind_zesa_controller(zesa_controller: Node) -> void` (also listens via group `"zesa_power_consumer"` / `set_district_power(id, powered)`)

## 14-District Acoustic Summary (`LOC-01`–`LOC-14`)
| District | Name | Day Crowd (dB) | Night Crowd (dB) | Industrial Hum (dB) | Generator Roar (dB) |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `LOC-01` | Harare CBD (Copacabana / Joina City) | 76.0 | 62.0 | 54.0 | 84.0 |
| `LOC-02` | Harare Avenues | 61.0 | 51.0 | 40.0 | 78.0 |
| `LOC-03` | Mbare (Musika / Siyaso) | 79.0 | 64.0 | 76.0 | 82.0 |
| `LOC-04` | Industrial East (Graniteside / Msasa) | 63.0 | 49.0 | 83.0 | 88.0 |
| `LOC-05` | Industrial West (Southerton / Workington) | 62.0 | 48.0 | 85.0 | 89.0 |
| `LOC-06` | West High Density (Warren Park / Highfield) | 72.0 | 67.0 | 44.0 | 76.0 |
| `LOC-07` | Mid-Ring West (Avondale / Westgate) | 65.0 | 52.0 | 43.0 | 79.0 |
| `LOC-08` | Highlands & Queen of Hearts | 55.0 | 63.0 | 41.0 | 85.0 |
| `LOC-09` | Borrowdale & Borrowdale Brooke | 56.0 | 49.0 | 36.0 | 81.0 |
| `LOC-10` | Mount Pleasant Megachurch (94 dB Choir) | 60.0 | 47.0 | 42.0 | 83.0 |
| `LOC-11` | South High Density (Chitungwiza / Glen View) | 73.0 | 65.0 | 51.0 | 79.0 |
| `LOC-12` | Airport Road & RGM International | 66.0 | 56.0 | 80.0 | 87.0 |
| `LOC-13` | Outer Granite (Kopje / Epworth / Mabvuku) | 50.0 | 39.0 | 68.0 | 74.0 |
| `LOC-14` | Lake Chivero, Donnybrook & Old Hararians | 64.0 | 70.0 | 48.0 | 82.0 |

## Verification
```bash
godot --headless --path . --script res://tests/test_sys07_weather_and_acoustics.gd
# Expected: SYS07_WEATHER_AND_ACOUSTICS_TEST_OK
```
