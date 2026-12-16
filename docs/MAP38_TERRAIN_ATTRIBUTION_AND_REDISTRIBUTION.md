# MAP-38 — Harare Terrain & OSM Attribution, Licensing & Redistribution Review

- **Task Lane:** `MAP-38` (Phase 1 Verification — Terrain Attribution & Redistribution Review)
- **Repository:** `opfrags/no-way-home`
- **Branch:** `agent/gemini-legal/MAP-38`
- **Verification Date:** 2026-12-16
- **Scope:** Public elevation (DEM/DSM), geoid, and vector map datasets covering the Harare, Zimbabwe target bounding box `[-17.98, 30.90, -17.70, 31.25]` (`[min_lat, min_lon, max_lat, max_lon]`).
- **Raw Data Status:** **HOLD** — Zero raw DEM, GeoTIFF, `.hgt`, or `.osm.pbf` files are committed in this branch. All raw source ingestion remains gated until the hold-before-upload checklist below is signed off.

> *Disclaimer: This review summarizes verified public license terms and attribution policies for engineering planning. It is not formal legal advice; consult qualified legal counsel before commercial publication or redistribution.*

---

## 1. Source-by-Source Redistribution Matrix

| Source Dataset | Role in Pipeline | License / Terms | Official License / Policy URL | Commercial Game Use | Open-Source Repo Redistribution | Share-Alike / Copyleft Trigger | Advance Notice Required |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **OpenStreetMap (OSM)** | Vector roads, buildings, POIs, landuse (via offline Geofabrik PBF extract) | **ODbL 1.0** (database) + **DbCL 1.0** (individual contents) | https://www.openstreetmap.org/copyright<br>https://opendatacommons.org/licenses/odbl/1-0/<br>https://opendatacommons.org/licenses/dbcl/1-0/ | **Yes** (free, no royalties; requires attribution) | **Conditional** (raw/modified vector extracts are a Derivative Database under ODbL 1.0) | **Yes, for Derivative Databases only.** Baked 3D meshes/textures/game scenes are a *Produced Work* (game code/assets not forced to ODbL) provided raw OSM data cannot be reconstructed. | No |
| **Copernicus DEM GLO-30 (WorldDEM™-30)** | **Primary** 30m global DSM (EGM2008 vertical datum) | **Copernicus WorldDEM-30 Free License** (ESA / EU / DLR / Airbus) | https://dataspace.copernicus.eu/sites/default/files/media/files/2025-06/copernicus_contributing_mission_data_access_v2_cop_dem_licenses.pdf | **Yes** (worldwide free license; mandatory attribution + non-liability clause) | **Yes** (attribution + non-liability notice must accompany distribution) | **No** (no copyleft virality on game code or derived terrain meshes) | No |
| **NASA SRTM GL1 30m (V003 / SRTMGL1.003)** | **Secondary / Fallback** 30m DEM (EGM96 vertical datum) | **U.S. Government Public Domain** (NASA Earthdata Open Data Policy) | https://www.earthdata.nasa.gov/engage/open-data-services-software-policies/data-use-guidance | **Yes** (public domain in U.S.; no endorsement implication) | **Yes** (public domain; LP DAAC citation recommended) | **No** | No |
| **ALOS World 3D 30m (AW3D30 — JAXA)** | **HOLD / Optional Fallback Only** 30m optical DSM | **JAXA Terms of Use of Research Data** | https://earth.jaxa.jp/en/data/policy/ | **Conditional (HOLD)** — Free for commercial use, **requires advance notification to JAXA (§2.3)** | **Conditional** — Attribution required; verify redistribution limits & advance notice | **No** | **YES — Advance notice to JAXA required for commercial use (§2.3)** |
| **EGM2008 Geoid Model (NGA)** | Vertical datum transformation (`EPSG:3855` / `EPSG:4326+3855`) | **U.S. Government Public Domain** (NGA, 17 U.S.C. § 105) | https://earth-info.nga.mil/<br>https://epsg.io/3855 | **Yes** (public domain) | **Yes** (public domain; credit NGA / Pavlis et al. 2012) | **No** | No |

---

## 2. Commercial & Open-Source Game Compatibility Analysis

### 2.1 OpenStreetMap (ODbL 1.0 + DbCL 1.0)
- **Produced Work vs. Derivative Database Boundary:**
  - Under the [OSMF Attribution Guidelines](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines) (§1.5.10 *Computer games and simulations*) and [OSMF Legal FAQ](https://osmfoundation.org/wiki/Licence/Licence_and_Legal_FAQ), rendered 3D environments, baked terrain/road geometry, and gameplay assets generated from OSM data qualify as a **Produced Work**. A Produced Work may be distributed under a proprietary/commercial or separate open-source game license without forcing the game's source code or original 3D models under ODbL 1.0.
  - **Critical Guardrail:** Any intermediate or shipped vector database derived from OSM (for example, `data/osm/*.json`, filtered GeoJSON, road routing graphs, or building footprint tables committed to `opfrags/no-way-home`) is a **Derivative Database**. If distributed or publicly used, that Derivative Database (or the reproducible recipe/diff from the original OSM extract) **must** remain available under **ODbL 1.0**.
  - **No Live OSM Tile/API Scraping:** Never query `tile.openstreetmap.org`, Overpass, or Nominatim at game runtime; use offline Geofabrik extracts (`zimbabwe-latest.osm.pbf`) at build time only.
- **In-Game Attribution Safe Harbour (Computer Games & Simulations):**
  - Display legible attribution on a startup splash screen (visible for at least 2 seconds so a typical viewer can comprehend it) **and** include full origin/license text and links in the in-game Credits screen and root `ATTRIBUTION_HARARE_DATA.md`.

### 2.2 Copernicus DEM GLO-30 (Recommended Primary Terrain Source)
- **Why Primary:** Worldwide free license for commercial and non-commercial use, 30m resolution (1°×1° COG tiles on AWS Open Data `s3://copernicus-dem-30m/`), hydro-flattened water bodies, and native **EGM2008 (`EPSG:3855`)** vertical datum — avoiding EGM96-to-EGM2008 shift artifacts.
- **Caveat:** Copernicus DEM GLO-30 is a **Digital Surface Model (DSM)** (captures tree canopies and tall buildings in Harare CBD). Terrain-mesh builders must apply smoothing/filtering or bare-earth conditioning where road/building sockets sit.
- **Mandatory Clauses:** Every public release or repository redistribution containing Copernicus DEM GLO-30 (or heightmaps/meshes produced from it) **must** carry both the exact DLR/Airbus/Copernicus/ESA credit string **and** the mandatory non-liability disclaimer verbatim.

### 2.3 NASA SRTM GL1 30m V003 (Recommended Public-Domain Fallback)
- **Why Fallback:** U.S. Government Public Domain with zero commercial notification friction and no share-alike obligations.
- **Datum Warning:** SRTM GL1 uses **EGM96 (`EPSG:5773`)** orthometric heights. If combined with Copernicus DEM GLO-30 (`EPSG:3855`), heights **must** be transformed via GDAL/PROJ to a single vertical datum (`EPSG:3855`) before blending.
- **No Endorsement:** Marketing and in-game credits must not imply NASA endorsement.

### 2.4 ALOS World 3D 30m (AW3D30 — JAXA) — **HOLD**
- **Reason for Hold:** JAXA's *Terms of Use of Research Data* (`https://earth.jaxa.jp/en/data/policy/`, §2.3) state: *"The user can use the Research Data for commercial purposes without a fee; however, the user needs to notify JAXA thereof in advance."*
- **Policy:** Do **not** ingest AW3D30 tiles into the `no-way-home` pipeline unless the repository owner explicitly submits advance commercial notification to JAXA and logs confirmation in `HANDOFFS/`.

### 2.5 EGM2008 Geoid Model (NGA)
- Public domain (NGA). Used solely as the vertical datum grid (`us_nga_egm08_25.tif` / `us_nga_egm2008_1.tif` from PROJ CDN) to keep all Harare elevations consistent in orthometric meters above the EGM2008 geoid (`EPSG:3855`) projected to local metric UTM Zone 36S (`EPSG:32736`).

---

## 3. Required Attribution & Legal Notice Text (Verbatim)

Use the drop-in root file [`ATTRIBUTION_HARARE_DATA.md`](../ATTRIBUTION_HARARE_DATA.md) for the repository and in-game Credits screen. Exact required strings:

1. **OpenStreetMap:**
   - Short / Splash Screen: `Map data © OpenStreetMap contributors (ODbL 1.0 — https://www.openstreetmap.org/copyright)`
   - Full Data Notice: `Contains OpenStreetMap data © OpenStreetMap contributors, licensed under the Open Data Commons Open Database License (ODbL) v1.0 (https://opendatacommons.org/licenses/odbl/1-0/). Individual database contents are licensed under the Database Contents License (DbCL) v1.0 (https://opendatacommons.org/licenses/dbcl/1-0/).`
2. **Copernicus DEM GLO-30 (Adapted / Modified — Godot Heightmaps & Meshes):**
   - `produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.`
   - Unmodified distribution (if raw COG tiles are ever mirrored): `© DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.`
   - Mandatory Non-Liability Clause: `The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.`
   - DOI Citation: `https://doi.org/10.5270/ESA-c5d3d65`
3. **NASA SRTM GL1 30m (V003):**
   - `NASA JPL. (2013). NASA Shuttle Radar Topography Mission Global 1 arc second [Data set]. NASA Land Processes Distributed Active Archive Center. https://doi.org/10.5067/MEASURES/SRTM/SRTMGL1.003`
4. **ALOS World 3D 30m (AW3D30 — JAXA) *(Only if un-held after advance commercial notice)*:**
   - `Credit: AW3D30 (JAXA) — Provided by AW3D30 (Japan Aerospace Exploration Agency), © JAXA. Terms of Use: https://earth.jaxa.jp/en/data/policy/`
5. **EGM2008 Geoid Model (NGA):**
   - `Vertical datum transformations use the Earth Gravitational Model 2008 (EGM2008, EPSG:3855), derived from work by the U.S. National Geospatial-Intelligence Agency (NGA). Reference: Pavlis et al. (2012), https://doi.org/10.1029/2011JB008916.`

---

## 4. Explicit Hold-Before-Upload Checklist

**DO NOT commit or upload any raw DEM tiles (`.tif`, `.hgt`), geoid grids, or `.osm.pbf` extracts to `opfrags/no-way-home` until every box below is checked and approved by the repository owner:**

- [ ] **Root Repository License Decision:** Confirm and commit a root `LICENSE` file on `main` (currently absent on `main` as of 2026-12-16) so code, original 3D assets, and ODbL Derivative Database boundaries are legally separated.
- [ ] **Owner Sign-Off on `ATTRIBUTION_HARARE_DATA.md`:** Approve and merge `ATTRIBUTION_HARARE_DATA.md` to repository root and link it from `README.md`.
- [ ] **Storage & `.gitignore` / Git LFS Policy:** Confirm that large raw DEM/PBF binaries remain git-ignored (fetched reproducibly at build time via `data/provenance/harare_terrain_provenance_recipe.json`) rather than bloating Git history, and only verified derived Godot heightmaps/assets enter version control (or Git LFS).
- [ ] **ODbL Derivative Database Segregation:** Confirm that any OSM-derived vector JSONs in `data/osm/` carry an explicit ODbL 1.0 header/notice (or reference `ATTRIBUTION_HARARE_DATA.md`) so Share-Alike obligations are cleanly scoped to `data/osm/` and do not bleed into proprietary/other-licensed game code.
- [ ] **In-Game Splash & Credits Hook:** Wire the short attribution strings (OSM + Copernicus WorldDEM-30 + non-liability clause) into the Godot 4 startup splash (≥ 2s visibility) and Credits menu before any public build or demo release.
- [ ] **JAXA AW3D30 Commercial Gate:** Keep AW3D30 **disabled** in terrain build scripts unless the owner submits advance commercial notification to JAXA under §2.3 of `https://earth.jaxa.jp/en/data/policy/` and records proof of notification.
- [ ] **Datum & Checksum Verification:** Verify SHA-256/MD5 checksums and confirm `EPSG:32736+3855` (UTM 36S + EGM2008) alignment against `HarareGeo.to_world(lat, lon)` before baking final terrain meshes.
