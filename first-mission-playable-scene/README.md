# No Way Home — First Mission Playable Scene (AMA2K Fest, Harare, Zimbabwe)

**Unreal Engine 5.4 / 5.5 Playable Project** — Milton Park / Old Hararians Sports Club, Harare, Zimbabwe.  
Pure **Blueprint + Editor Python** (zero C++ compiler popup, zero third-party paid plugins, 100% CC0-1.0 characters & animations).

## Quick Start (Zero-Error Launch)
1. Extract the binary `Content/RawAssets/` pack from `FirstMissionPlayableScene_UE5.zip` into `first-mission-playable-scene/Content/RawAssets/` (20 verified binary FBXs, 5 PBR reference PNG textures, `crowd_instances.json`, and `AMA2K_Fest_RefAudio.wav`).
2. Double-click **`FirstMissionPlayableScene.uproject`** (or run `OPEN_AND_PLAY_UE5.bat` / `./OPEN_AND_PLAY_UE5.sh`) in **Unreal Engine 5.4 or 5.5**.
3. On first launch, `Content/Python/init_unreal.py` automatically imports all characters, 24 fps animations, props, PBR textures, and environment modules, wires emissive/PBR materials, sets up exact **midnight Harare festival lighting + volumetric concert spotlights + filmic post-processing**, and saves **`/Game/Maps/L_AMA2K_Fest_Harare`**.
4. Press **Play (`Alt + P`)**!

## Midnight Harare Lighting & PBR Textures Included
- **5 Reference PBR Textures** (`stage_led_center.png`, `vip_banner.png`, `camo_woodland.png`, `gen_decal_red.png`, `gen_decal_yellow.png`) wired to custom UE5 emissive/PBR materials (`M_AMA2K_StageLED_Emissive`, `M_AMA2K_VIPBanner_Emissive`, `M_AMA2K_CamoBucketHat`, `M_OldHararians_MidnightTurf`, `M_VIP_FestoonBulb_Emissive`, `M_AMA2K_PyroSpark_Emissive`).
- **Midnight Atmosphere**: Deep-indigo midnight sky + `0.18 lux` Harare moonlight, dense volumetric festival haze (`ExponentialHeightFog` `VolumetricFog=True`), **6 volumetric magenta/cyan/gold main-stage concert SpotLights**, Old Hararians perimeter stadium floodlights, warm DSLR on-camera interview LED key light, VIP festoon warm tungsten glow, and an unbound filmic midnight `PostProcessVolume`.
- **V16 Polished 24 FPS Walk**: Relaxed upright Harare posture (`~4.5°` torso lean), level forward gaze, centered arm swing, hip-width leg stride, quaternion-hemisphere-aligned NLA transition (eliminating the frame-54 leg pop), and `97.9 cm/s` zero-slide locomotion tuning.
