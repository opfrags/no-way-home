# Eastgate art walk-around

Open `res://preview/landmarks/eastgate_walkaround.tscn` in Godot 4.3 and run the current scene (F6). A/D or the left/right arrow keys move the eye-height inspection camera around the existing Eastgate GLB. This scene is deliberately detached: its neutral viewing pad is not city ground, an entrance, or a playable district. It does not change the game's default scene or share collision with it. No source photos, new mesh files or private avatars are bundled.

The existing release asset is pinned byte-for-byte. The independently confirmed architecture source is [Arup's 1997 Eastgate article and photograph](https://www.arup.com/globalassets/downloads/arup-journal/the-arup-journal-1997-issue-1.pdf#page=3). It supports inspection of the overall form, not acceptance of the game's placement, landscaping, thresholds, or whole façade. Compare further details from eye-height imagery before any map placement. Update the pin only after validating a replacement.

```sh
godot --headless --path . res://preview/landmarks/eastgate_walkaround.tscn -- --smoke
```

The smoke test checks the exact model loads, has nonempty bounds, and the inspection camera moves at a consistent 1.65 m eye height around the model. It is not a character, terrain or collision test.
