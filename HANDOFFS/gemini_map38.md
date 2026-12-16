# Handoff Note — `MAP-38` (Terrain Attribution & Redistribution Review)

- **Agent:** `gemini-legal`
- **Branch:** `agent/gemini-legal/MAP-38` (created from `main`)
- **Status:** Draft PR ready for owner & integrator review (**DO NOT SELF-MERGE**; raw DEM/OSM uploads remain on **HOLD**)
- **Verification Date:** 2026-12-16

---

## Section 8 — Deliverables Authored

1. `docs/MAP38_TERRAIN_ATTRIBUTION_AND_REDISTRIBUTION.md` — Source-by-source redistribution matrix, commercial/open-source game compatibility analysis (including ODbL Produced Work vs. Derivative Database boundary), verbatim required attribution/disclaimer text, and explicit hold-before-upload checklist.
2. `ATTRIBUTION_HARARE_DATA.md` — Drop-in root attribution notice ready for owner approval and in-game Credits / Startup Splash integration.
3. `data/provenance/harare_terrain_provenance_recipe.json` — Machine-readable provenance recipe pinning public source URLs, Harare bounding box `[-17.98, 30.90, -17.70, 31.25]` (`[min_lat, min_lon, max_lat, max_lon]`), EPSG codes (`EPSG:4326`, `EPSG:4979`, `EPSG:3855`, `EPSG:5773`, `EPSG:32736`, compound `EPSG:32736+3855`), EGM2008 vertical datum conversion commands, and MD5/SHA-256 verification steps.
4. `HANDOFFS/gemini_map38.md` — This Section 8 handoff note.

---

## Pinned Official Sources Verified (2026-12-16)

- **OpenStreetMap:**
  - Copyright & License: https://www.openstreetmap.org/copyright
  - ODbL 1.0: https://opendatacommons.org/licenses/odbl/1-0/
  - DbCL 1.0: https://opendatacommons.org/licenses/dbcl/1-0/
  - OSMF Attribution Guidelines (incl. §1.5.10 Computer games & simulations): https://osmfoundation.org/wiki/Licence/Attribution_Guidelines
  - OSMF Legal FAQ: https://osmfoundation.org/wiki/Licence/Licence_and_Legal_FAQ
  - Geofabrik Zimbabwe Extract: https://download.geofabrik.de/africa/zimbabwe/ (`zimbabwe-latest.osm.pbf` + `.md5`)
- **Copernicus DEM GLO-30 (WorldDEM™-30):**
  - Collection Portal: https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM
  - Official License PDF: https://dataspace.copernicus.eu/sites/default/files/media/files/2025-06/copernicus_contributing_mission_data_access_v2_cop_dem_licenses.pdf
  - DOI: https://doi.org/10.5270/ESA-c5d3d65
  - AWS Open Data COG Mirror: https://registry.opendata.aws/copernicus-dem/ (`s3://copernicus-dem-30m/`, tiles `S18_00_E030_00` & `S18_00_E031_00`)
- **NASA SRTM GL1 30m (V003 / SRTMGL1.003):**
  - LP DAAC Catalog & Citation: https://www.earthdata.nasa.gov/data/catalog/lpcloud-srtmgl1-003 (`https://doi.org/10.5067/MEASURES/SRTM/SRTMGL1.003`)
  - NASA Earthdata Data Use & Citation Guidance: https://www.earthdata.nasa.gov/engage/open-data-services-software-policies/data-use-guidance
- **ALOS World 3D 30m (AW3D30 — JAXA):**
  - Official Dataset Page: https://www.eorc.jaxa.jp/ALOS/en/dataset/aw3d30/aw3d30_e.htm
  - JAXA Earth Overview: https://earth.jaxa.jp/en/data/2552/index.html
  - Terms of Use of Research Data (§2.3 advance commercial notification): https://earth.jaxa.jp/en/data/policy/
- **EGM2008 Geoid Model (NGA):**
  - NGA Portal: https://earth-info.nga.mil/
  - EPSG:3855 Reference: https://epsg.io/3855
  - Reference Paper (Pavlis et al., 2012): https://doi.org/10.1029/2011JB008916
  - PROJ CDN Grids: `https://cdn.proj.org/us_nga_egm08_25.tif` / `https://cdn.proj.org/us_nga_egm2008_1.tif`

---

## Zero Shared-File Collisions & Strict Rules Compliance

- Did **not** modify `main`, `README.md`, `project.godot`, `scripts/**`, `scenes/**`, `tests/**`, or any other agent's handoff/lock files.
- Did **not** upload or commit any raw terrain, DEM, GeoTIFF, `.hgt`, or `.osm.pbf` files.
- Opened as a **Draft PR** only (`draft: true`); not self-merged.

---

## Unresolved Checks (Owner / Integrator Action Required)

1. **Missing Root `LICENSE` on `main`:** Checked `main` on 2026-12-16 — no root `LICENSE` file currently exists. Owner must choose and commit the repository's primary license (and explicitly note ODbL 1.0 scoping for `data/osm/` Derivative Databases) before releasing public builds.
2. **Owner Approval of `ATTRIBUTION_HARARE_DATA.md`:** Review and approve the root notice file, then add a link to it from `README.md` in a follow-up integration commit.
3. **JAXA AW3D30 Commercial Notification Gate:** AW3D30 is pinned as `HOLD_DISABLED` because JAXA's Terms of Use (§2.3) require advance notification before commercial use. Keep Copernicus DEM GLO-30 (primary) + NASA SRTM GL1 (fallback) unless the owner notifies JAXA and records approval.
4. **In-Game UI Attribution Hook:** Wire the short splash-screen notice (≥ 2s visibility) and full Credits/Legal screen text (including the Copernicus non-liability clause) into Godot 4 before any playable build leaves private development.
5. **Raw Data `.gitignore` / Build-Time Fetch Verification:** Confirm `.gitignore` excludes `*.tif`, `*.tiff`, `*.hgt`, `*.osm.pbf`, and `*.gtx` before any terrain agent executes `data/provenance/harare_terrain_provenance_recipe.json`.
6. **Runtime SHA-256 Pinning:** Because raw files are intentionally held out of Git, the first terrain ingestion lane that runs the recipe after root sign-off must record the concrete `sha256sum` values and exact Geofabrik snapshot date in a build manifest.

---

## Verification Commands for Integrator

```bash
# Validate provenance JSON syntax
python3 -m json.tool data/provenance/harare_terrain_provenance_recipe.json > /dev/null && echo "JSON OK"

# Confirm no raw DEM/OSM binaries are tracked in this branch
git ls-files | grep -E '\.(tif|tiff|hgt|pbf|gtx)$' && exit 1 || echo "OK: zero raw terrain/OSM binaries"
```
