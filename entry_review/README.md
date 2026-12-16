# Explicit public-entrance placement prototype

The production fallback guesses the opening from the longest building edge. This isolated adapter instead consumes explicit, reviewer-approved, zone-local trigger and landing poses, a pinned footprint SHA, and a bespoke room scene. It cannot mount an unapproved record, a duplicate, a changed footprint, a missing marker, or a missing interior. A status flag is not evidence by itself: review the public reference, floor heights, footprint registration, continuous public approach and gameplay clearance before an actual record is approved. No records from real locations are supplied.

Reproduce with Godot 4.3: `godot --headless --path . --fixed-fps 60 res://entry_review/fixture.tscn`. The 13 checks use a synthetic scene and the existing player, doorway and streaming systems. Solo and local two-player entry/exit work; both share the same room instance and the final exit unloads it. The fixture also tests denial of the locked alternate.

No production scene binds this adapter yet. This is a tested path for replacing guessed placements, not a shortcut around the district suite, not an ENet acceptance test, and not evidence that any real doorway is fixed. All eight existing failures remain release blockers.
