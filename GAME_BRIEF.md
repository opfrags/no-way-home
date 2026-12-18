# No Way Home — Game Brief & Story Bible

## Concept & Tone
- **Genre:** Grounded, realistic open-world crime thriller set in **Harare, Zimbabwe** (no sci-fi, zero non-Harare cities, zero gun shops, 4-Tier Shadow Heat only).
- **Dialogue & Voice:** Authentic Harare banter mixing **Shona and English**—grounded, human, and funny before things escalate.
- **Engine:** **Unreal Engine 5.4 / 5.5 (C++20 + Blueprints, Lumen + Nanite + VSM + Chaos Vehicles + World Partition + Enhanced Input)**, targeting photorealistic AAA-grade visual fidelity backed by real Harare reference imagery (`docs/visual_targets/`).

## Story Premise (56+ Hour Gold Mafia Campaign)
- You play a 20-year-old young man in Harare (**Tendai Moyo / Jeremy**) who repairs phones for a living out of Avenues Flat 3B, saving from every job to open his own shop.
- **Opening:** Catch a kombi into town, haggle over a screen replacement, and deliver a repaired phone before heading home. The customer never shows—then your cousin calls from the phone you just fixed: *"If anyone asks, you haven't seen me since Sunday."* (You had breakfast with him that morning.)
- **City-Wide Investigation (`LOC-01`–`LOC-14`):** Leads pull you across **Harare CBD (Joina City & Copacabana)**, **The Avenues**, **Mbare**, **Graniteside & Msasa**, **Southerton & Workington**, **Warren Park & Highfield**, **Avondale / Westgate / Belvedere**, **Highlands (Queen of Hearts)**, **Borrowdale**, **Mount Pleasant**, **South High Density**, **Airport Rd & RGM Intl**, **Outer Granite (Domboshava / Epworth)**, and **Lake Chivero / Donnybrook / Old Hararians** — uncovering the Gold Mafia network and the people caught in its crossfire.
- **Full Scope:** **32 Main Missions (`M01`–`M32`)**, **5 Canonical Playable Endings (`E01`–`E05`)**, **24 Core Faction Side Missions (`S01`–`S06`)**, and **4 Harare Nightlife & Cultural Event Missions (`NITE-01`–`NITE-04`)** populated by **160 unique Harare characters** (10 core storyline + 10 side-quest leads + 140 rotating district citizens).

## Core Gameplay Modes
- **Single-Player & Two-Player Co-op:** Full campaign playable solo (with seamless character switching via `ANWHPlayerController` so solo players never miss half the story) or in 2-player co-op (**Player 1: Tendai / Munashe**, **Player 2: Aria / Tariro**).
- **Asymmetric Co-op Moments:** Players can split up inside and outside locations (e.g., one negotiating or badge-cloning inside a venue while the other tracks a lead outside), piece clues together over the Harare smartphone UI, and reunite for rescues or tense encounters.

## Strict Build Order
1. **Phase 1 — Complete Base Harare World & Core UE5 Systems:**
   - Full 14-district Harare World Partition map (`LOC-01`–`LOC-14`) with Nanite real-world references and 100% enterable buildings
   - Character movement, Enhanced Input camera, Control Rig / IK Rig locomotion, Chaos Cloth, and solo/co-op character switching
   - Zimbabwean RHD Chaos Vehicles & driving physics with visible interiors and seated AI drivers
   - Scarce weapons, unarmed CQC, stealth, and 4-Tier Shadow Heat system
   - 160-character Harare NPC cast & district rotation (`UHarareCharacterRotatorSubsystem`) + ZESA 12s/90s blackout dynamics
2. **Phase 2 — Campaign & Cultural Event Missions:**
   - Opening phone-repair / kombi mission (`M01`), Gold Mafia campaign (`M02`–`M32`), 5 endings (`E01`–`E05`), 6 side-quest arcs (`S01`–`S06`), and Harare After Dark nightlife events (`NITE-01`–`NITE-04`).
