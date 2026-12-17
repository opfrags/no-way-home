# No Way Home — V10 Playable Build (Harare, Zimbabwe)

**Engine:** Godot 4.3 (Forward+)  
**Main Scene:** `res://scenes/v5/v5_harare_cbd_test.tscn`  
**Setting:** Central Business District (CBD), Harare, Zimbabwe  

---

## Quick Start: How to Open & Play in Godot 4.3

1. Download or sync the `Game_Version_5_Persist/` folder to your computer (keep the folder structure intact).
2. Open **Godot Engine 4.3** (Standard or .NET, Forward+ renderer).
3. In the Godot Project Manager, click **Import**, navigate to `Game_Version_5_Persist/project.godot`, and click **Import & Edit**.
4. Wait a few seconds for Godot to finish importing assets on first launch.
5. Press **`F5`** (or click the **Play** icon in the top-right corner) to launch directly into Harare CBD (`res://scenes/v5/v5_harare_cbd_test.tscn`).
6. Press **`F1`** in-game at any time to toggle the built-in Controls & Feature Guide overlay.

---

## V10 Playable Features

- **Streetwear Protagonist + 6 Outfits**: Play as the Streetwear Protagonist with live outfit cycling (`O`) across 6 curated streetwear styles, or swap live (`C`) between the Streetwear Protagonist and Freya (with real-time damped 3D hair physics and locomotion animations).
- **512 Unique Story-Driven Harare Citizens**: Explore a living CBD populated by 512 named citizens featuring a custom Black Zimbabwean PBR skin-tone shader, distinct daily routines, dialogue (`E`), and a searchable Harare Story Directory (`N`).
- **Aria Blake & Jacket Man**: Encounter key narrative characters **Aria Blake** and **Jacket Man** in Harare CBD and uncover their storylines through dialogue and missions.
- **8 Harare Missions**: Take on 8 playable Harare story missions with live objective tracking and quick mission cycling (`J`).
- **16-Vehicle Kombi & CBD Traffic System**: Dynamic Harare road traffic with 16 active vehicles—including iconic Zimbabwean kombis and CBD sedans—navigating the real street grid.
- **Harare Construction Zone**: Detailed urban construction site with scaffolding, barriers, and environmental storytelling props.
- **Joina Pour-Over Coffee Bar**: Visit the Harare Roast / Joina City Pour-Over Coffee Bar and nearby street kiosks (`F`) to browse and interact.
- **TM Pick n Pay Loading Bay**: Grounded Harare retail district landmark featuring the TM Pick n Pay loading bay and surrounding commercial frontages.
- **Bicycles**: Urban bicycles staged and integrated across the CBD streetscape.
- **Dynamic Day-Night Cycle**: Real-time Harare Highveld sun, sky, and street-lighting progression (`T` to step time of day, `Shift + T` for continuous live cycle).
- **Highveld Weather System**: Cycle through Harare weather presets (`G`) from crisp Highveld sunshine to overcast skies and tropical rain.
- **Free-Cam Photo Mode**: Detach the camera (`P`) to frame cinematic shots of Harare CBD with free-fly controls and HUD hiding.
- **Radar Minimap & Fast-Travel Map**: Live HUD radar minimap for street-level navigation plus an interactive Harare CBD Teleport Map (`Tab` / `Q`) for instant travel between landmarks.
- **Harare CBD Audio Soundscape**: Layered city ambience, street atmosphere, and toggleable audio mute (`M`).

---

## Complete Controls

### Movement & Combat
| Key / Input | Action | Details |
| :--- | :--- | :--- |
| **`W` `A` `S` `D`** | Move | Walk and explore Harare CBD streets & plazas |
| **`Mouse`** | Look / Camera | Orbit third-person camera around your character |
| **`Shift`** | Sprint | Fast dash across avenues and intersections |
| **`Space`** | Jump | Jump / vault curbs and urban obstacles |
| **`Ctrl`** | Crouch | Low-profile movement |
| **`Left Click`** | Punch Combo | Chain close-quarters melee strikes |

### Harare Citizens, Shops & Story
| Key / Input | Action | Details |
| :--- | :--- | :--- |
| **`E`** | Talk / Interact | Speak with any of the 512 Harare Citizens, Aria Blake, or Jacket Man |
| **`F`** | Shop & Street Kiosks | Browse Joina Pour-Over Coffee Bar & Harare street kiosks |
| **`N`** | Harare Story Directory | Open the 512-Citizen Harare Story Directory |
| **`J`** | Cycle Story Mission | Cycle through the 8 Harare Story Missions |

### Character, Wardrobe & Emotes
| Key / Input | Action | Details |
| :--- | :--- | :--- |
| **`C`** | Swap Character | Switch live between Streetwear Protagonist & Freya |
| **`O`** | Cycle Outfits | Cycle through all 6 Streetwear Outfits |
| **`1` – `4`** | Character Emotes | `1` Greet · `2` Chill · `3` Phone · `4` Ready |

### World, Navigation, Camera & Audio
| Key / Input | Action | Details |
| :--- | :--- | :--- |
| **`Tab` / `Q`** | Harare Teleport Map | Open fast-travel map across Harare CBD landmarks |
| **`T`** | Time of Day | Step Harare Day-Night Cycle (`Shift + T` toggles Live Cycle) |
| **`G`** | Highveld Weather | Cycle Harare weather conditions |
| **`P`** | Free-Cam Photo Mode | Toggle detached cinematic camera (`WASD` move, `E`/`Q` up/down, `Shift`/`Ctrl` speed, `H` hide HUD, `F12` or `Space` capture) |
| **`M`** | Mute Ambience | Toggle Harare CBD ambient soundscape |
| **`F1`** | Controls Overlay | Toggle the in-game Controls & Feature Guide |
| **`Esc`** | Close / Release Mouse | Dismiss open menus/overlays or release mouse cursor |

---

## Build Verification Notes

- Verified for **Godot 4.3 (Forward+)** with `run/main_scene="res://scenes/v5/v5_harare_cbd_test.tscn"`.
- All `.glb` and `.gltf` 3D assets audited with `extensionsRequired == []` for clean, zero-error Godot glTF 2.0 import.
- Every uploadable project file (excluding `.godot/` local import cache) is `<= 5.5 MB` for reliable unpacked Google Drive sync and download.
