# Attribution & Data Licensing Notice — Harare Map & Terrain Data

This project (*No Way Home*, `opfrags/no-way-home`) uses or is designed to process public geospatial and elevation datasets covering Harare, Zimbabwe. The notices below satisfy the attribution, license, and disclaimer requirements of each upstream data provider.

> **Status:** Draft drop-in notice authored under `MAP-38` — pending repository owner approval before merging to `main` and wiring into the in-game Credits & Startup Splash UI.

---

## 1. OpenStreetMap (Vector Roads, Buildings & Landmarks)

Map data **© OpenStreetMap contributors**.

- **Copyright & License Summary:** https://www.openstreetmap.org/copyright
- **Database License:** Open Data Commons Open Database License (ODbL) v1.0 — https://opendatacommons.org/licenses/odbl/1-0/
- **Contents License:** Open Data Commons Database Contents License (DbCL) v1.0 — https://opendatacommons.org/licenses/dbcl/1-0/
- **Attribution Guidelines:** https://osmfoundation.org/wiki/Licence/Attribution_Guidelines

Any derived vector databases extracted or adapted from OpenStreetMap (such as files under `data/osm/`) are made available under the **Open Database License (ODbL) v1.0**. Rendered 3D game scenes, meshes, and visual assets generated from OpenStreetMap data are distributed as a Produced Work.

---

## 2. Copernicus DEM GLO-30 (Primary 30m Elevation Data)

Heightmaps and terrain meshes derived from Copernicus DEM GLO-30 are:

> **produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.**

*(If unmodified Copernicus WorldDEM-30 data are distributed, the applicable notice is: `© DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.`)*

**Mandatory Disclaimer:**

> **The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.**

- **Dataset Portal:** https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM
- **License Terms (PDF):** https://dataspace.copernicus.eu/sites/default/files/media/files/2025-06/copernicus_contributing_mission_data_access_v2_cop_dem_licenses.pdf
- **DOI:** https://doi.org/10.5270/ESA-c5d3d65

---

## 3. NASA SRTM GL1 30m V003 (Public-Domain Fallback Elevation Data)

Elevation fallback data sourced from NASA Shuttle Radar Topography Mission (SRTM) Global 1 arc second V003 (U.S. Government Public Domain):

> **NASA JPL. (2013). NASA Shuttle Radar Topography Mission Global 1 arc second [Data set]. NASA Land Processes Distributed Active Archive Center. https://doi.org/10.5067/MEASURES/SRTM/SRTMGL1.003**

- **Catalog Page:** https://www.earthdata.nasa.gov/data/catalog/lpcloud-srtmgl1-003
- **NASA Data Use & Citation Guidance:** https://www.earthdata.nasa.gov/engage/open-data-services-software-policies/data-use-guidance

Use of NASA SRTM data does not imply endorsement by NASA or any NASA employee. NASA incurs no liability for any use of this material.

---

## 4. ALOS World 3D 30m — AW3D30 (JAXA) *(Optional / Currently on HOLD)*

> **Note:** AW3D30 is currently **disabled/on hold** pending advance commercial notification to JAXA under §2.3 of the JAXA Terms of Use of Research Data. Include the following credit whenever AW3D30 data are enabled:

> **Credit: AW3D30 (JAXA) — Provided by AW3D30 (Japan Aerospace Exploration Agency), © JAXA.**

- **Dataset Page:** https://www.eorc.jaxa.jp/ALOS/en/dataset/aw3d30/aw3d30_e.htm
- **Terms of Use of Research Data:** https://earth.jaxa.jp/en/data/policy/

---

## 5. EGM2008 Geoid Model (Vertical Datum Reference)

Vertical datum transformations (`EPSG:3855`, EGM2008 height) use the **Earth Gravitational Model 2008 (EGM2008)**, derived from work by the **U.S. National Geospatial-Intelligence Agency (NGA)** (U.S. Government Public Domain).

- **NGA Geomatics Portal:** https://earth-info.nga.mil/
- **EPSG Vertical CRS:** https://epsg.io/3855
- **Reference:** Pavlis, N. K., Holmes, S. A., Kenyon, S. C., & Factor, J. K. (2012). *The development and evaluation of the Earth Gravitational Model 2008 (EGM2008).* Journal of Geophysical Research: Solid Earth, 117(B4). https://doi.org/10.1029/2011JB008916

---

## 6. In-Game Display Placement (Godot 4 Build Checklist)

- **Startup Splash Screen (≥ 2 seconds legible):**
  `Map data © OpenStreetMap contributors (ODbL 1.0) | Terrain produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 & © Airbus Defence and Space GmbH 2014-2018 (COPERNICUS / EU / ESA).`
- **Credits / Legal Screen:** Include full attribution text, license URLs, and the Copernicus non-liability disclaimer from Sections 1–5 above.
