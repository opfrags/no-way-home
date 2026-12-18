# HARARE: GOLD & STATIC — MASTER GITHUB MISSION TASKBOARD (opfrags/no-way-home)

**Document:** `MISSION_TASKBOARD.md` *(Companion to existing `TASKS.md` — does NOT replace `TASKS.md`)*
**Repository:** `opfrags/no-way-home` (Godot 4.3 + Blender PBR Pipeline)
**Scope:** Complete 64+ Hour Harare Open-World Production — **32 Main Missions (`M01-M32`)**, **5 Canonical Playable Endings (`E01-E05`)**, **24 Core Faction Side Missions (`S01-S06`)**, and **4 Harare Nightlife & Cultural Event Missions (`S07_01-S07_04` / `NITE-01-NITE-04`)** = **65 Playable Mission Scripts (95 Total Files, 377,285+ Words, 3,250+ Photo Reference Slots + 500+ Video/Ambience/Motion Reference Targets, 100% Approved)**.
**Setting Lock:** **100% Harare, Zimbabwe.** Non-Harare cities are strictly excluded. Zero gun shops. Zero generic police chases (4-Tier Shadow Heat only).

## 1. AGENT CLAIMING, ANTI-COLLISION & QUALITY GATES (MANDATORY)
1. **Check & Lock via `TASK_LOCKS.json`:** Register `agent_id`, `task_id`, `branch`, and `timestamp` in `TASK_LOCKS.json` on `main` BEFORE editing any file. Never touch another agent's locked task. Release lock on merge.
2. **Dedicated Branch Rule:** Branch off latest `main` as `agent/<agent-name>/<task-id>`.
3. **Strict Blender PBR Standard (NO Low-Poly Blockouts):** All buildings, enterable interiors, vehicles, guns, props, and NPCs MUST be authored in Blender with embedded PBR textures (Albedo, Roughness, Metallic, Normal, AO), exported as `.glb` into Godot 4.3 `ZoneRoot` sockets. Remove/replace legacy placeholder filler buildings on the existing Harare map as each `LOC-*` district lands.
4. **MANDATORY 50-IMAGE + VIDEO / AMBIENCE / CROWD-NOISE / HUMAN-MOVEMENT REFERENCE GATE:** Before modeling, animating, or sound-designing ANY mission or district, the assigned agent MUST gather and ground their work in **~50 real-world reference photos per mission** (`assets/references/<mission_id>/img_01..50.jpg`: 1-15 Architecture/Streets, 16-25 Interiors/ZESA Blackout Lighting, 26-35 Props/Signage/Road Wear, 36-42 Vehicles/Traffic, 43-50 Characters/Wardrobe/Crowd Motion) PLUS **6-10 real Harare reference videos & field-audio clips** (`vid_01..08.mp4`, `audio_01..06.wav`) studying real Harare street ambience, crowd noises, kombi/hwindi body language, walking gaits, hand gestures, and nightlife energy. Exact numbered lookup tables live in:
   - `references/mission_media_packs/00_MEDIA_REF_PIPELINE_AND_ACT1.md` (Pipeline + M01-M06: 300 photo slots + 48 video/audio/motion refs)
   - `references/mission_media_packs/01_ACT2_MEDIA_PACKS.md` (M07-M14: 400 photo slots + 64 video/audio/motion refs)
   - `references/mission_media_packs/02_ACT3_MEDIA_PACKS.md` (M15-M21: 350 photo slots + 56 video/audio/motion refs)
   - `references/mission_media_packs/03_ACT4_MEDIA_PACKS.md` (M22-M27: 300 photo slots + 48 video/audio/motion refs)
   - `references/mission_media_packs/04_ACT5_AND_ENDINGS_MEDIA_PACKS.md` (M28-M32 & E01-E05: 500 photo slots + 80 video/audio/motion refs)
   - `references/mission_media_packs/05_SIDE_ARCS_01_TO_03_MEDIA_PACKS.md` (S01-S03: 550 photo slots + 88 video/audio/motion refs)
   - `references/mission_media_packs/06_SIDE_ARCS_04_TO_06_MEDIA_PACKS.md` (S04-S06: 650 photo slots + 104 video/audio/motion refs)
   - `references/mission_media_packs/07_HARARE_AFTER_DARK_NIGHTLIFE_PACKS.md` (S07_01-04 Nightlife: 200 photo slots + 40 video/audio/motion refs)
   - `references/mission_media_packs/08_HARARE_AMBIENCE_CROWD_AND_LOCOMOTION_BIBLE.md` (14-District Video/Audio Ambience, Crowd Noise & Zimbabwean Human Movement/Gesture Mocap Guide)
   - Plus `references/00_MASTER_REFERENCE_INDEX.md`, `LOCATION_PROMPTS.md`, `VEHICLES_GUNS_PROPS_PROMPTS.md`, `CHARACTERS_AND_COMMUNITY_PROMPTS.md`, and `bible/00-06`.
5. **Visual Preview Screenshot Gate:** Every PR MUST include in-engine Godot 4.3 screenshots (Daytime + ZESA Blackout lighting states; PBR close-ups; reference comparison board) approved before merging to `main`.

## 2. HARARE MAP REFINEMENT, FILLER REMOVAL & PBR DISTRICTS (LOC-01 to LOC-14)
| Task ID | Status | Owner | Branch Rule | Missions Supported | Reference Pointers | Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| LOC-01 | DONE | gemini-loc01-coordinator (10 sub-agents) | merged->main (a510ef0) | M01, M05, M11, M19, M22, M25, M28, M30, M32, E01, E03, S06_01-04 | references/LOCATION_PROMPTS.md (CBD), mission_media_packs/00, 03, 04, 06, 08 | Strip CBD filler blocks; mount PBR Joina City (sky-ramps, 2nd-floor glass booth, service lifts, rooftop), Inez Terrace, Samora Machel Ave, First St, Gulf Complex, Copacabana, Market Square, Fourth St Rank, Africa Unity Square under ZoneRoot_CBD. Wire ZESA 12s gensets + Bench Vision + CBD crowd ambience/movement refs. |
| LOC-02 | DONE | gemini-loc02-coordinator (10 sub-agents + 3 PBR 3D agents) | merged->main (adc910e) | M01, M02, M11, M14, M22, M27 | references/LOCATION_PROMPTS.md (Avenues), mission_media_packs/00, 01, 03, 08 | Replace Avenues filler flats with 1950s-70s walk-up blocks, climbable fire escapes, rooftop water tanks, Flat 3B Safehouse interior, King's Cutz Barbershop interior in ZoneRoot_Avenues. |
| LOC-03 | DONE | gemini-loc03-coordinator (10 sub-agents) | merged->main (1228785) | M03, M18, M31, E05, S02_02-03 | references/LOCATION_PROMPTS.md (Mbare), mission_media_packs/00, 02, 05, 08 | Build PBR Mbare Musika stalls, Magaba/Siyaso metalworking yards, Matapi Flats, Stodart Hall, Mbare Flyover in ZoneRoot_Mbare with crowd-blend navmesh & Mbare vendor movement/audio refs. |
| LOC-04 | CLAIMED | gemini-loc04-06-coordinator (10 sub-agents) | agent/gemini/LOC-04 | M03, M04, M10, M12, M24, M29, S05_01-04 | references/LOCATION_PROMPTS.md (Graniteside/Msasa), mission_media_packs/00, 01, 06, 08 | Build Graniteside yards, Bheki's Foundry & Lathe Shop interior, Msasa Fuel Depot (bulk tanks, Bay 2 gantry, sabotagable fuel valves) in ZoneRoot_IndustrialEast. |
| LOC-05 | CLAIMED | gemini-loc04-06-coordinator (10 sub-agents) | agent/gemini/LOC-05 | M09, M12, M13, M24, S05_02 | references/LOCATION_PROMPTS.md (Southerton/Workington), mission_media_packs/01, 03, 06, 08 | Build Southerton/Workington yards (Lytton Rd), Workington ZESA Substation switchgear & turbine hall, rail sidings in ZoneRoot_IndustrialWest. |
| LOC-06 | CLAIMED | gemini-loc04-06-coordinator (10 sub-agents) | agent/gemini/LOC-06 | M07, M21, M29, E05, S01_01, S02_01, S02_04 | references/LOCATION_PROMPTS.md (Warren Park/Highfield), mission_media_packs/01, 05, 08 | Build KwaMereki open-air gochi-gochi butcheries/braai drums, Highfield (Machipisa) council homes, Mdhara Chibwe's yard w/ 1978 Peugeot 504 in ZoneRoot_WestHighDensity. |
| LOC-07 | OPEN | UNCLAIMED | agent/<name>/LOC-07 | M02, M17, M25, S04_01-03 | references/LOCATION_PROMPTS.md (Avondale/Westgate/Belvedere), mission_media_packs/02, 03, 06, 08 | Build Avondale Shopping Centre, Mai Moyo's garden flat interior, Second St Ext ex-Jap dealerships, Westgate & Belvedere in ZoneRoot_MidRingWest. |
| LOC-08 | OPEN | UNCLAIMED | agent/<name>/LOC-08 | M06, M12, M13, M21, S07_01 (NITE-01) | references/LOCATION_PROMPTS.md (Highlands), mission_media_packs/01, 07, 08 | Build Highlands Fortified Solar Mansion (3m electric durawall, 60kVA Generator House, Subterranean Vault, 90s sabotaged blackout) + Highlands Park & Queen of Hearts Market (1 Hurworth Rd) fairy-lit lounge, Design Quarters & footbridge in ZoneRoot_Highlands. |
| LOC-09 | OPEN | UNCLAIMED | agent/<name>/LOC-09 | M06, M17, M23, M32, E02 | references/LOCATION_PROMPTS.md (Borrowdale), mission_media_packs/02, 03, 04, 08 | Build Borrowdale Village wine bar & courtyard + Borrowdale Brooke gated golf-estate Board fortress in ZoneRoot_Borrowdale. |
| LOC-10 | OPEN | UNCLAIMED | agent/<name>/LOC-10 | M08, M28, S03_01-03 | references/LOCATION_PROMPTS.md (Mount Pleasant), mission_media_packs/01, 04, 05, 08 | Build Mount Pleasant Megachurch (6,000-seat auditorium, AV booth, vault, satellite uplink, 94 dB choir bass masking) in ZoneRoot_MountPleasant. |
| LOC-11 | OPEN | UNCLAIMED | agent/<name>/LOC-11 | M15, S02_01-04, S03_01, S07_03 (NITE-03) | references/LOCATION_PROMPTS.md (Chitungwiza/Glen View/KuGusha), mission_media_packs/02, 05, 07, 08 | Build Seke Rd into Chitungwiza Unit L (retired kernel engineer's rig), Glen View Area 8, and KuGusha Christmas Lights festive night-drive corridor in ZoneRoot_SouthHighDensity. |
| LOC-12 | OPEN | UNCLAIMED | agent/<name>/LOC-12 | M09, M10, M32, E04 | references/LOCATION_PROMPTS.md (Airport Rd/RGM Intl), mission_media_packs/01, 04, 08 | Build Airport Rd palm-lined expressway, RGM International Airport cargo terminal, forklift customs bay, private charter hangar in ZoneRoot_Airport. |
| LOC-13 | OPEN | UNCLAIMED | agent/<name>/LOC-13 | M04, M18, M19, M20, S01_02-04 | references/LOCATION_PROMPTS.md (Outer Granite/Kopje), mission_media_packs/00, 02, 05, 08 | Build Harare Kopje triangulation overlook, Epworth Balancing Rocks, Domboshava granite domes, Mabvuku Quarry, Mazowe Rd Tollgate in ZoneRoot_OuterGranite. |
| LOC-14 | OPEN | UNCLAIMED | agent/<name>/LOC-14 | M16, S07_02, S07_04 | references/LOCATION_PROMPTS.md (Chivero/Donnybrook/Old Hararians), mission_media_packs/02, 07, 08 | Build Lake Chivero floating bullion lodge & reed shoreline, Borrowdale Racecourse/Donnybrook Burnouts spinning pit, and Old Hararians Sports Club (Milton Park) for Ama2K Fest. |

## 3. AUTHENTIC HARARE VEHICLES (VEH-01 to VEH-08)
| Task ID | Status | Owner | Branch Rule | Reference Pointers | Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- |
| VEH-01 | OPEN | UNCLAIMED | agent/<name>/VEH-01 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, mission_media_packs/00-08 | Hero Honda Fit (GE6) w/ detailed cabin, cracked dash, trunk weapon/disguise stash, Hood-Mounted EMP Coil toggle, seamless enter/exit animations. |
| VEH-02 | OPEN | UNCLAIMED | agent/<name>/VEH-02 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, mission_media_packs/00, 08 | Toyota HiAce/Quantum Kombi w/ 3 Harare route liveries, animated sliding door for hwindi, crowd-boarding trigger. |
| VEH-03 | OPEN | UNCLAIMED | agent/<name>/VEH-03 | references/VEHICLES_GUNS_PROPS_PROMPTS.md | Syndicate White Toyota Hilux GD-6 Twin-Cab (bull-bar, tinted glass, interactable fuel flap, Tier 1-3 Shadow Heat AI). |
| VEH-04 | OPEN | UNCLAIMED | agent/<name>/VEH-04 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, mission_media_packs/06, 07 | Ex-Jap & Burnout Pack: Toyota Mark X, Toyota Altezza, BMW E30 Gusheshe w/ drift physics & volumetric tire-smoke particles for Donnybrook Burnouts & S04 races. |
| VEH-05 | OPEN | UNCLAIMED | agent/<name>/VEH-05 | references/VEHICLES_GUNS_PROPS_PROMPTS.md | 10,000L Diesel Bowser w/ climbable rear ladder & sabotagable top catwalk hatch (M12). |
| VEH-06 | OPEN | UNCLAIMED | agent/<name>/VEH-06 | references/VEHICLES_GUNS_PROPS_PROMPTS.md | Viper Matte-Black Land Cruiser 300 (shortable child-lock relay for M01), Fortuner, Mercedes-Maybach Papa Gold variant, Govt Motorcade sedans. |
| VEH-07 | OPEN | UNCLAIMED | agent/<name>/VEH-07 | references/VEHICLES_GUNS_PROPS_PROMPTS.md | Mdhara Chibwe's 1978 Peugeot 504, Syndicate Armored Van (M23), Airport Cargo Forklift (M10), Lake Chivero Boat (M16). |
| VEH-08 | OPEN | UNCLAIMED | agent/<name>/VEH-08 | references/VEHICLES_GUNS_PROPS_PROMPTS.md | Harare Civilian & Utility Traffic Pack: Toyota Wish/Vitz, ZUPCO bus, ZESA utility pickup, City of Harare van. |

## 4. SCARCE INTERACTABLE GUNS, BENCH-TECH & LOOTABLE BODIES (WPN-01 to WPN-06)
| Task ID | Status | Owner | Branch Rule | Reference Pointers | Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- |
| WPN-01 | OPEN | UNCLAIMED | agent/<name>/WPN-01 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, bible/04 | Worn CZ-75 (9x19mm, 12-rd cap earned in M04): PBR blued steel wear, witness-hole mag-check animation, physical brass casing drop & pickup. |
| WPN-02 | OPEN | UNCLAIMED | agent/<name>/WPN-02 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, bible/04 | Vintage Tokarev TT-33 (7.62x25mm, unlocked S01_04): bakelite grips, half-cock safety, unsuppressable 164 dB crack. |
| WPN-03 | OPEN | UNCLAIMED | agent/<name>/WPN-03 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, bible/04 | Scarce Scavenged Drops (Syndicate Makarov PM w/ jam clearing; Sawed-Off Double-Barrel w/ 4 shells from S05_04). Zero gun shops. |
| WPN-04 | OPEN | UNCLAIMED | agent/<name>/WPN-04 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, bible/04 | Bheki's Finite Suppressors: Mk. I Oil-Filter (4-shot durability) & Mk. II Machined Monocore (10-shot durability). |
| WPN-05 | OPEN | UNCLAIMED | agent/<name>/WPN-05 | references/VEHICLES_GUNS_PROPS_PROMPTS.md, bible/04 | Bench-Tech & Non-Lethal Toolkit: Micro-soldering iron, Titanium Spudger, Capacitor Taser, RFID Skimmer, Induction Cloner, EMP Coil, Diesel Sabotage Kit. |
| WPN-06 | OPEN | UNCLAIMED | agent/<name>/WPN-06 | bible/06_GTA6_Gameplay_Systems_and_Zim_Community.md, bible/04 | GTA 6-Style Persistent Lootable Bodies & Brass System: downed/dead bodies stay persistent and lootable for individual bullets, physical USD bills, burner phones, keys, keycards; body-drag/trunk-hide & brass policing. |

## 5. CORE GTA 6-LEVEL GAMEPLAY SYSTEMS & SMARTPHONE UI (SYS-01 to SYS-08)
| Task ID | Status | Owner | Branch Rule | Reference Pointers | Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- |
| SYS-01 | OPEN | UNCLAIMED | agent/<name>/SYS-01 | bible/06, ambient_world/ZimTok_Skits_and_Nightlife_Barks.md | In-Game Harare Smartphone UI: Physical USD Cash Ledger, Air-Gap Mode toggle (kills GPS/minimap, blocks RF trace), IMEI Ping Radar, Burner SIM Swap, Calls/Texts, ZESA Schedule App, live ZimTok Viral Skit Feed reacting to missions. |
| SYS-02 | DONE (controller + tests; mounted in live V13 loader) | hermes-agent | agent/hermes/SYS-02 | bible/01, bible/05 | ZESA Load-Shedding & Diesel Sabotage Controller: dynamic power cuts with exact 12-second generator switchover blind spot (and 90s/extended blackout when diesel is contaminated). |
| SYS-03 | DONE (director + tests; mounted in live V13 loader) | hermes-agent | agent/hermes/SYS-03 | bible/01, bible/04 | 4-Tier Shadow Heat AI Director (NO generic police chases): Tier 1 Static Spotters -> Tier 2 Silent ZRP Box-In -> Tier 3 Viper's Sweep (Air-Gap Mode) -> Tier 4 Citywide Blackout. |
| SYS-04 | IN PROGRESS | hermes-agent | agent/hermes/SYS-04 | bible/01, bible/05 | Dual-Protagonist Switching (Tendai <-> Aria) & Partner AI: seamless mid-mission switch, Aria Fast-Talk & Sync CQC takedowns. |
| SYS-05 | IN PROGRESS | hermes-agent | agent/hermes/SYS-05 | bible/05 | Bench Vision (Tendai: wiring, RF signals, CCTV cones, ZESA relays) & Street Read (Aria: NPC tells, guard shifts, crowd exits, social disguises). |
| SYS-06 | IN PROGRESS | hermes-agent | agent/hermes/SYS-06 | bible/05, mission_media_packs/08 | Natural Camera & Blocking Rig: handheld follow, steadicam, motivated OTS rack-focus, seamless gameplay-to-cutscene handoffs, car-window framing, [CAMERA]/[ANIMATION & BLOCKING] parser + real Harare locomotion/gesture mocap. |
| SYS-07 | OPEN | UNCLAIMED | agent/<name>/SYS-07 | bible/03, bible/04, mission_media_packs/08 | Dynamic Harare Weather, Field-Audio Ambience & Crowd Acoustic Engine: Highveld sun, thunderstorms (thunderclap masking), choir bass, industrial noise, district crowd noise floors & ZESA audio curves. |
| SYS-08 | OPEN | UNCLAIMED | agent/<name>/SYS-08 | bible/00, bible/06 | GTA 6-Style Physical USD Money System + 7-Pillar Faction Trust & 5-Ending State Machine (register/body/safe looting, off-grid phone repairs, Avondale rent, Ending 1-5 branching). |

## 6. CORE CAST & UNIQUE ZIMBABWEAN COMMUNITY NPCs (NPC-01 to NPC-08)
| Task ID | Status | Owner | Branch Rule | Reference Pointers | Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- |
| NPC-01 | OPEN | UNCLAIMED | agent/<name>/NPC-01 | bible/02, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md, mission_media_packs/08 | 6 Core Protagonists & Antagonists Blender PBR rigs w/ facial blendshapes & authentic Harare movement/gestures. |
| NPC-02 | OPEN | UNCLAIMED | agent/<name>/NPC-02 | bible/02, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md | 9 Faction Leads & Supporting PBR rigs. |
| NPC-03 | OPEN | UNCLAIMED | agent/<name>/NPC-03 | bible/06, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md, mission_media_packs/07, 08 | Zimbabwean TikTok Influencers & Skit Creators (6+ distinct funny creators w/ ring-lights, gimbals, filming street skits at Highlands Park, Borrowdale, Burnouts, Ama2K Fest). |
| NPC-04 | OPEN | UNCLAIMED | agent/<name>/NPC-04 | bible/02, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md | Government Officials, Motorcade Escorts & Corrupt ZRP Officers (uniformed traffic stallers + plainclothes CID watchers). |
| NPC-05 | OPEN | UNCLAIMED | agent/<name>/NPC-05 | bible/02, bible/04, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md | Gold Mafia Enforcers, Street Spotters & Viper's Tactical Hit Squad. |
| NPC-06 | OPEN | UNCLAIMED | agent/<name>/NPC-06 | bible/02, bible/03, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md, mission_media_packs/08 | Ghetto Mafia, Ghetto Boys (Mbare/Highfield), Copacabana Hwindis, KwaMereki Braai Masters & Magaba Welders. |
| NPC-07 | OPEN | UNCLAIMED | agent/<name>/NPC-07 | bible/06, references/CHARACTERS_AND_COMMUNITY_PROMPTS.md, mission_media_packs/07 | Uptown Kids (Borrowdale/Highlands/Avondale "Ama2K" / Salads crowd, club-goers, festival youth). |
| NPC-08 | OPEN | UNCLAIMED | agent/<name>/NPC-08 | bible/06, ambient_world/Street_NPC_Interactions_and_Cues.md, mission_media_packs/08 | Zimbabwean School Kids (authentic blazers/hats/satchels, non-combatant), Street Vendors, Random Everyday Harare Pedestrians & 25+ proximity-triggered street interaction scripts. |

## 7. HARARE NIGHTLIFE & CULTURAL EVENT MISSIONS (NITE-01 to NITE-04)
| Task ID | Status | Owner | Branch Rule | Mission Script | Media Reference Pack (50 Photos + 10 Videos/Audio/Motion) | Acceptance Criteria |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| NITE-01 | OPEN | UNCLAIMED | agent/<name>/NITE-01 | side_arcs/07_Harare_After_Dark/S07_01_Queen_of_Hearts_Highlands_Park.md | references/mission_media_packs/07_HARARE_AFTER_DARK_NIGHTLIFE_PACKS.md | Highlands Park & Queen of Hearts Night Market (1 Hurworth Rd): fairy-lit stalls, craft bars, Design Quarters, footbridge, Aria badge clone + Tendai PA relay tap + Zim TikTok food/lifestyle influencers. |
| NITE-02 | OPEN | UNCLAIMED | agent/<name>/NITE-02 | side_arcs/07_Harare_After_Dark/S07_02_Donnybrook_Burnouts.md | references/mission_media_packs/07_HARARE_AFTER_DARK_NIGHTLIFE_PACKS.md | Borrowdale Racecourse / Donnybrook Burnouts: BMW Gusheshe & ex-Jap spinning blowout under floodlights, tire-smoke & rev-roar stealth hardware swap, drift extraction, skit creators live-streaming. |
| NITE-03 | OPEN | UNCLAIMED | agent/<name>/NITE-03 | side_arcs/07_Harare_After_Dark/S07_03_KuGusha_Christmas_Lights.md | references/mission_media_packs/07_HARARE_AFTER_DARK_NIGHTLIFE_PACKS.md | KuGusha Christmas Lights Festive Run: high-glare December light displays, family crowds, roof-relay climb & dead-drop synced to ZESA switchovers dodging Tier 2 silent ZRP box-ins. |
| NITE-04 | OPEN | UNCLAIMED | agent/<name>/NITE-04 | side_arcs/07_Harare_After_Dark/S07_04_Ama2K_Fest_Old_Hararians.md | references/mission_media_packs/07_HARARE_AFTER_DARK_NIGHTLIFE_PACKS.md | Ama2K Fest at Old Hararians Sports Club (Milton Park): Afrobeats/Zimdancehall mainstage, VIP passes, backstage generators, VIP booth infiltration & RF triangulation ambush, viral Zim TikTok comedy duo. |

## 8. MISSION SCRIPTING, CUTSCENES & INTEGRATION (MSN-01 to MSN-12)
- **MSN-01:** Act I Part 1 (`M01_Cold_Boot`, `M02_Memory_Lane`, `M03_Static_and_Solder`) — Strictly UNARMED. Media Pack: `mission_media_packs/00`.
- **MSN-02:** Act I Part 2 (`M04_Iron_and_Sweat` [earn CZ-75 w/ 12 rds], `M05_Dead_Drop_on_Fourth`, `M06_The_Architects_Test`). Media Pack: `mission_media_packs/00`.
- **MSN-03:** Act II Part 1 (`M07_Gochi_Gochi_Wiretap`, `M08_The_Miracle_Wash`, `M09_Ex_Jap_Express`, `M10_Customs_Clearance`). Media Pack: `mission_media_packs/01`.
- **MSN-04:** Act II Part 2 (`M11_The_Dirty_Badge`, `M12_Diesel_and_Dust`, `M13_The_Blackout_Protocol`, `M14_Smoke_in_the_Avenues`). Media Pack: `mission_media_packs/01`.
- **MSN-05:** Act III Part 1 (`M15_Chitungwiza_Ghost`, `M16_Waterline`, `M17_The_Counter_Ledger`, `M18_Rumbis_Gamble`). Media Pack: `mission_media_packs/02`.
- **MSN-06:** Act III Part 2 (`M19_Signal_Jam`, `M20_Blood_on_the_Tarmac`, `M21_The_Chikwanda_Tape`). Media Pack: `mission_media_packs/02`.
- **MSN-07:** Act IV (`M22_Citywide_Red` through `M27_The_Final_Call`). Media Pack: `mission_media_packs/03`.
- **MSN-08:** Act V (`M28_Prep_Public_Burn` through `M32_The_Boardroom_of_Dust`) & All 5 Playable Endings (`E01-E05`). Media Pack: `mission_media_packs/04`.
- **MSN-09:** Side Arcs 01 & 02 (`01_Echoes_of_the_Bush` [4] & `02_KwaMereki_Nights` [4] — Ending 5 prerequisites). Media Pack: `mission_media_packs/05`.
- **MSN-10:** Side Arcs 03 & 04 (`03_The_Prophets_Lamb` [3] & `04_Mushikashika_Midnight` [5]). Media Packs: `mission_media_packs/05` & `06`.
- **MSN-11:** Side Arcs 05 & 06 (`05_Bhekis_Iron` [4] & `06_Joina_City_Underground` [4]). Media Pack: `mission_media_packs/06`.
- **MSN-12:** Ambient World & Living Harare (`Radio_Scripts_and_Street_Barks.md`, `In_Car_Banter_and_Safehouse_Dialogues.md`, `Street_NPC_Interactions_and_Cues.md`, `ZimTok_Skits_and_Nightlife_Barks.md`). Media Pack: `mission_media_packs/08`.
