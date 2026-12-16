# MAP-29 composed Godot 4.3 preview
A private native test build combined GitHub baseline `d48d0267` and runtime draft `79c9c686` in one test checkout. It loaded three registered terrain tiles, 211 mapped road traces and 17 mapped building footprint outlines from the MAP-31/32/33 handoffs. Terrain was the sole floor in that preview; the uncovered gap stayed open. This does not turn on replacement terrain in the existing full-world scene.

## Independent verification
- Three sampled tile centers each hit the registered terrain exactly once and matched the shared height sampler within 1 mm. The open city gap had no height and no collision.
- Both of the repository's existing local-co-op players walked, grounded, from opposite sides of the Highlands Park/Ridgeway seam to the other side in Godot 4.3. No teleport across the seam was used. This is local co-op, not a network-server or enterable-building test.
- Native review frames verified visually: source relief, road centerlines rather than pavement, and a small set of building outlines. No new colliding building or façade was admitted. Eight source roads are withheld, including the differing-height or out-of-coverage candidates.
- The unmodified GitHub runtime path still yields 42/42 core and 531/539 district checks. The eight real entrance checks continue to block the merge.

## Next
Build a single opt-in Central district trial with dressed GitHub roads and buildings on the same height datum. Compare fallback collision and disable only the old overlapping floor in that isolated zone. Recheck building foundations, authored collision, entrance thresholds, seam movements, and current default fallback. Until then keep all runtime GitHub settings and assets unchanged; staged data is not the full city.

Map data: OpenStreetMap contributors, Open Database License. Relief: adapted Copernicus GLO-30. Raw datasets and visual/executable candidate artifacts are not included in this checkpoint.
