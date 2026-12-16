# Harare map alignment handoff

Use this companion to [MAP_CONTRACT.md](../MAP_CONTRACT.md) for every terrain tile, road, building, and imported Blender scene. Do not change the world origin, scale, axes, or shipping runtime here.

## Dimensions everyone uses

| Field | Value |
|---|---|
| Horizontal scale | 1 Godot unit = 1 metre; export Blender at metric scale 1.0 |
| Engine axes | +X east, +Z south, +Y up; north is −Z |
| Shared origin | Latitude −17.8292°, longitude 31.0522° in `HarareGeo` |
| Source coordinate order | `[lat, lon]`; project with `HarareGeo.to_world(lat, lon)` |
| Zone streaming | 200 m cells; visibility range 900 m |
| Legacy runtime | Flat ground Y=0. Existing visual offsets are not survey heights. |
| Measured relief candidate only | Registered DSM height referenced to EGM2008 minus 1481.50 m; query the registered terrain sampler at world X/Z. No source coverage means HOLD, not Y=0. |
| Relief sample grid | Source-resampled 32 m spacing; 1024 m chunks with a shared edge sample. Not an architectural survey. |

The unused 1490.0 m helper constant is **not** the candidate relief datum. Do not add an 8.5 m correction, use GPS ellipsoid height directly, or mix candidate and legacy Y values in the same placement. Building heights are measured from their own verified ground elevations; floor heights and doorway offsets are site-specific. A DSM can include roofs and vegetation and does not establish sill levels or road widths.

## Place and verify before handoff

1. Start with the frozen OSM row or documented public survey, record its source ID/version and keep a pinned commit. Never scale to fit a render, assume a road width from the map symbol, or guess a building's dimensions from a bounding box.
2. Model in metres at real dimensions. Use one parent placement transform; when authoring a district in local space, subtract the projected district origin once and let its Godot parent add it back once. For Blender/GLB, verify the exported basis and scales in Godot rather than applying a second axis conversion. Deliver a source-backed reference length and a second independent anchor point so a rotation or scale mismatch is obvious.
3. Verify these projection sanity checks in the exported scene: origin→(0, 0, 0) for the horizontal projection; longitude 31.0532° at origin latitude → X +105.973687 m; latitude −17.8282° at origin longitude → Z −110.574000 m. Y for an enabled relief placement comes from terrain, not the projection. Compare the neighboring tile border samples; never hide a gap with an invented wall, join, or foundation.
4. Report task ID, owner/branch, frozen commit/source ID, export scale/axes, local origin and world XYZ, key verified dimensions in metres, elevation datum, adjacent seam checks, and Godot pass/fail. Record guessed or unverified items as HOLD. One owner per folder/task; hand shared-file changes to the integrator. Preserve source attribution and required asset approval.

## Release gate

The measured relief is still opt-in for testing. Only merge runtime upgrades when the intended branch is synchronized with main, the full zone and co-op checks pass, and all eight real entrance fixes pass. Draft PR #30 remains the release checkpoint; this handoff does not change it.
