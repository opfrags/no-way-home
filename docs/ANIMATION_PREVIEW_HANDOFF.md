# Character motion preview handoff

This is an opt-in Godot 4.3 review utility. No gameplay scene, avatar, Phase 1 entrance, project default, or task lock changes. The two animations in the smoke fixture are original torso movement test tracks generated in code; they are not mocap, not a full locomotion asset, and are not wired to a playable character.

## Use the bridge with an imported character

1. Get the character model and source motions through an approved team location. Keep private files and unlicensed source assets outside public Git.
2. In an isolated preview, import the model and retarget approved in-place Idle and Walk clips to its skeleton. Check the rest pose, facing, bone map, root channels and looping. Keep the movement controller authoritative for world translation.
3. Instantiate the bridge and call `configure(animation_player, idle_name, walk_name, authored_stride_speed)`. Provide exact names, including the library prefix if any. If it returns false, check missing clips, loop flags or stride speed instead of running with a guessed fallback.
4. Call `apply_ground_speed(actual_horizontal_speed_in_m_s)` after movement. Inspect the silhouette, transition, shoulders and foot contacts from the game camera. The bridge selects/blends clips and scales playback; it is not a foot IK solver.
5. Repeat on both approved characters and capture in-engine evidence before integrating. Do not mark either character retargeted based on the synthetic test.

```sh
godot --headless --path . --script res://preview/locomotion/smoke.gd
```

## Public repository limits

The privately tested Rokoko motion data, its exports, source meshes, textures and Drive links are not included. Use the [publisher's resource page](https://www.rokoko.com/mocap/free-mocap-assets) to obtain eligible packs through the publisher, and confirm the exact pack's redistribution rights before adding motion files or derivatives to public Git. Permission to use a clip in a game is not by itself proof that the raw clip may be republished.
