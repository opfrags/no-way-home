# No Way Home — Full Harare Edition (V4 · Godot 4.3)

Welcome to **No Way Home — Full Harare Edition (V4)**, built for **Godot 4.3**. Explore **all 33 Greater Harare districts** (`MAP-44` through `MAP-76`), **48 Hero PBR Landmarks**, **8 Enterable Public Buildings**, active **NRZ rail** and **RGM International Airport**, drivable Harare vehicles, missions, ZRP Heat, and a Burner Phone — all launchable on your laptop in three steps.

---

## Quick Start (3 Steps)

1. **Extract the Archive**
   - Unzip the downloaded folder into a normal directory (e.g., `Desktop/NoWayHome_FullHarare/` or `Documents/NoWayHome_FullHarare/`).
   - Do **not** open `project.godot` directly from inside a compressed ZIP preview.
2. **Open in Godot 4.3**
   - Install **Godot 4.3 (Standard)** from [godotengine.org/download](https://godotengine.org/download) if not already installed.
   - Launch Godot 4.3, click **Import**, select `project.godot`, and click **Import & Edit**.
   - On first launch, wait 15–45 seconds while Godot imports 3D models and PBR textures.
3. **Press `F5` to Play**
   - Once importing finishes, press **`F5`** (or click **Play** at top-right) to launch `v4_harare_world.tscn`.

---

## Controls

| Key / Input | Action |
| :--- | :--- |
| **`W A S D`** | Move character / steer & drive vehicle |
| **`Mouse`** | Orbit camera / look around |
| **`Shift`** (hold) | Run / sprint |
| **`C`** or **`Ctrl`** | **Slide** (while running) / **Crouch** (standing or walking) |
| **`Space`** | Jump (on foot) / Handbrake (driving) |
| **`E`** | **Enter / Exit** any of the 8 Enterable Public Buildings & interact |
| **`F`** | **Enter / Exit** nearby drivable vehicles (Kombi, Mushikashika, ZRP, Sedan) |
| **`Q`** | Open / toggle **Full 33-District Harare Map** |
| **`Esc`** | Close Map / Burner Phone (or release/recapture mouse cursor) |
| **`P`** | Open / toggle **Burner Phone** (Missions, Contacts, Fast-Cash Jobs) |
| **`T`** | Cycle **Time of Day** (Dawn / Midday / Golden Hour / Harare Night) |
| **`Tab`** | Switch active **Crew Member** |
| **`F5` / `F8`** | Start / stop game from the Godot Editor |

---

## Full Greater Harare Map (`Q` / `Esc`) — 33 Districts & 114+ Locations

Press **`Q`** at any time to open the interactive **Full Greater Harare Map**:

- **All 33 Greater Harare Districts (`MAP-44`–`MAP-76`)**, including all 11 newly added districts:
  - *Chitungwiza Corridor (`MAP-66`), Borrowdale Brooke (`MAP-67`), Greystone Park (`MAP-68`), Sunningdale (`MAP-69`), Arcadia (`MAP-70`), Rugare (`MAP-71`), Kambuzuma (`MAP-72`), Mufakose (`MAP-73`), Bluff Hill (`MAP-74`), Gunhill (`MAP-75`), and Mount Hampden (`MAP-76`)*.
- **48 Hero PBR Landmarks** marked with gold halos (`★`), including **RBZ Tower**, **Eastgate Centre**, **Joina City**, **Sam Levy's Village**, **New Parliament of Zimbabwe (Mount Hampden)**, **Chiremba Balancing Rocks**, **National Sports Stadium**, **Rufaro Stadium**, **NRZ Harare Railway Station**, and **RGM International Airport**.
- **8 Enterable Public Buildings** highlighted with emerald **`[E]`** diamond badges:
  1. Joina City (CBD Core)
  2. Meikles Hotel & Arcade (First Street)
  3. Eastgate Centre (Eastgate / Fourth St)
  4. Highlands Park Shopping Centre (Highlands Park)
  5. Ridgeway Corner Veranda (Ridgeway)
  6. Sam Levy's Village (Borrowdale)
  7. Westgate Shopping Mall (Westgate)
  8. Mbare Musika Rebuilt Market Hall (Mbare)
- **Filter, Search & Ground-Snapped Teleport**: Filter by Region, any of the 33 Districts, **`[E] Enterable (8)`**, **`Hero PBR (48)`**, or Category; search by name or `MAP-` code; then click **Teleport Here `[Enter]`** (or double-click any pin/row) for instant ground-snapped fast travel. Press **`Esc`** (or **`Q`**) to close.

---

## V4 HUD Overview

- **Top-Left Card**: Current **Harare District**, **Active Mission Objective**, **Crew Character** + color-coded **Locomotion / Driving State** (`IDLE`, `WALK`, `RUN`, `SLIDE`, `CROUCH`, `JUMP`, `DRIVING`), live speed (**`m/s`** on foot / **`km/h`** driving), compass heading, Time of Day, and live **FPS**.
- **Top-Right Card**: **Cash (USD)** balance, **ZRP Heat Stars** (`☆`–`★★★★★`), and contextual `[E]` / `[F]` prompts.
- **Bottom Control Strip**: `WASD Move | Shift Run | C Slide/Crouch | Space Jump | E Enter | F Drive | Q Map | P Phone | T Time | Tab Crew`.

---

## Troubleshooting

- **Black screen or Vulkan error on older laptop GPUs:** Switch Godot's top-right renderer from **Forward+** to **Compatibility**, or run `godot --rendering-driver opengl3 --path .`.
- **Mouse cursor locked or won't click UI:** Press **`Esc`** to close open overlays or release mouse capture; click inside the viewport to resume camera look.
- **First launch takes 15–45 seconds:** Normal while Godot 4.3 builds `.godot/` import caches. Subsequent launches are instant.

---

## Automated Godot 4.3 QA & Screenshot Commands (Developers)

- **Headless Full V4 QA Suite** (verifies 0 import/script errors, all 33 districts, 48 Hero PBR landmarks, 8 enterables, zero untextured surfaces, zero character glare/disappearing/blob, all 6 locomotion states, `F` Driving, `E` Interior, `P` Burner Phone, and `Q`/`Esc` teleport across 12 districts):
  ```bash
  Godot_v4.3-stable_linux.x86_64 --headless --path . --script res://scripts/v4/v4_full_qa_test.gd
  ```
  Prints **`V4_FULL_QA_PASS`** and exits `0` when all checks pass.

- **Automated V4 Gameplay Screenshots (10 PNGs via GPU or `xvfb-run`):**
  ```bash
  xvfb-run -a Godot_v4.3-stable_linux.x86_64 --rendering-driver opengl3 --path . --script res://scripts/v4/v4_screenshot_capture.gd -- --out-dir=./screenshots/v4
  ```
