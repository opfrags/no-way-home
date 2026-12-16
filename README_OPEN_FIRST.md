# No Way Home — Game Version 3 (Harare Open World)

Welcome to **No Way Home (V3)**, built for **Godot 4.3**. Follow the three steps below to launch Harare on your laptop in under two minutes.

---

## Quick Start (3 Steps)

1. **Extract the ZIP**
   - Unzip the downloaded archive into a normal folder (for example, `Desktop/NoWayHome_V3/` or `Documents/NoWayHome_V3/`).
   - Do **not** open `project.godot` directly from inside a zipped preview window.
2. **Open in Godot 4.3**
   - Download **Godot 4.3 (Standard)** from [godotengine.org/download](https://godotengine.org/download) if you don't already have it installed.
   - Launch Godot 4.3, click **Import**, browse to the extracted folder, select `project.godot`, and click **Import & Edit**.
   - On the very first launch, wait 15–45 seconds while Godot imports the 3D models and PBR textures (progress bar at bottom right).
3. **Press `F5` to Play**
   - Once importing finishes, press **`F5`** (or click the **Play** icon in the top-right corner) to launch `v3_harare_world.tscn`.

---

## Controls

| Key / Input | Action |
| :--- | :--- |
| **`W A S D`** | Move character |
| **`Mouse`** | Orbit camera / look around |
| **`Shift`** (hold) | Run / sprint |
| **`C`** or **`Ctrl`** | **Slide** (while running) / **Crouch** (while standing or walking) |
| **`Space`** | Jump |
| **`Q`** | Open / toggle **Harare Fast-Travel Map** |
| **`Esc`** | Close Harare Map (or release/recapture mouse cursor) |
| **`T`** | Cycle **Time-of-Day** preset (Morning / Harare Noon / Golden Dusk / Harare Night) |
| **`Tab`** | Switch active playable character |
| **`E`** | Interact with nearby doors, NPCs, or vehicles (when prompted) |
| **`F5` / `F8`** | Start / stop game from the Godot Editor |

---

## Using the Harare Fast-Travel Map (`Q` / `Esc`)

1. Press **`Q`** at any time during gameplay to open the interactive **Harare Map** overlay. Your mouse cursor unlocks automatically.
2. Click any landmark pin or destination button — including **Harare CBD**, **Eastgate Centre**, **Mbare Musika**, **Highlands Park**, **Westgate**, **Borrowdale**, and more — to teleport directly to that district.
3. Press **`Esc`** (or **`Q`** again) to close the map overlay cleanly and return to third-person camera control.

---

## HUD Overview

- **Top-Left Card**: Displays your current **Harare district / landmark**, **active character name**, color-coded **6-state locomotion badge** (`IDLE` / `WALK` / `RUN` / `SLIDE` / `CROUCH` / `JUMP`), **live speed (`m/s`)**, **compass heading** (`N · 000°`), **time-of-day preset**, and color-coded **live FPS counter**.
- **Top-Center Toast**: Brief confirmation banner when teleporting, switching characters, or changing time of day.
- **Bottom Bar**: Unobtrusive quick-reference control strip (`WASD Move | Shift Run | C/Ctrl Slide·Crouch | Space Jump | Q Harare Map | Esc Close Map | T Time | Tab Character`).

---

## Troubleshooting

- **First launch feels slow or textures pop in:** Godot 4.3 builds its `.godot/` import cache once on first open. Subsequent launches are instant.
- **Black screen or Vulkan driver warning on an older laptop GPU:**
  - In Godot's top-right renderer dropdown, switch from **Forward+** to **Compatibility**, or launch from terminal with:
    `godot --rendering-driver opengl3 --path .`
- **Mouse cursor is locked or won't click UI:**
  - Press **`Esc`** to close the map or release the mouse cursor; click back into the game window to recapture camera look.
- **Wrong Godot version warning:**
  - Make sure you are opening the project in **Godot 4.3** (not Godot 3.x).
- **Low frame rate on battery power:**
  - Plug in your charger (or switch laptop power mode to Balanced/Performance) and reduce window resolution in `Project Settings -> Display -> Window`.

---

## Automated QA & Screenshot Commands (Developers)

- **Headless V3 Smoke Test & Regression Suite** (verifies Idle/Walk/Run/Slide/Crouch/Jump, character visibility & `<0.5m` root-motion anchor, matte materials, terrain-conformed roads, NRZ train & Harare traffic, `Q`/`Esc` map, and 5 landmark teleports):
  ```bash
  Godot_v4.3-stable_linux.x86_64 --headless --path . --script res://scripts/v3/v3_smoke_test.gd
  ```
  Prints `V3_SMOKE_TEST_PASS` and exits `0` when all checks pass.

- **Automated V3 Gameplay Screenshots (requires GPU or `xvfb-run`):**
  ```bash
  xvfb-run -a Godot_v4.3-stable_linux.x86_64 --rendering-driver opengl3 --path . --script res://scripts/v3/v3_screenshot_capture.gd -- --out-dir=./screenshots/v3
  ```
