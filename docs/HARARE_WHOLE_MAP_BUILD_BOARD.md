# Whole Harare map build board

**Scope:** Build the complete Greater Harare game map, not just the current district scenes or landmark samples. The [MAP-39 audit](MAP39_HARARE_COVERAGE_AUDIT.md) is the starting inventory: 8 partial OSM extracts, 14 synthetic stubs, and 11 named uncovered areas. These bounds do not establish final city coverage. MAP-40 resolves the outer Greater Harare boundary and discovers any remaining unnamed gaps. Revision baseline: `02e9914e5643fb78e880dcf24bacd32f4bef5aef`.

Use [MAP_ALIGNMENT.md](MAP_ALIGNMENT.md): one metre per Godot unit, the shared Harare origin, +X east, +Z south, +Y up, and the correct measured relief datum. Paragraph names below are ownership labels, not survey boundaries or promises about buildings. Paths live in the task lock file. Do not modify another agent’s paths. Claim one lane first and use `agent/<agent-name>/<task-id>`; shared integration goes to MAP-42. Existing MAP-28–39 owners and reservations remain intact.

## Foundation and integration tasks

- [ ] `MAP-40` **Freeze the whole-map boundary and publish the cell ownership ledger.** Audit the entire Greater Harare envelope against authoritative municipal/metro references, including all named gaps and fringe connectors. Pin source/date and rasterize a 200 m inclusion grid at the existing Harare origin. Assign every intersecting cell exactly one owner, including parks, water, industrial land and gaps with no named suburb. Record edge polygons and unresolved boundary discrepancies; leave no in-scope unassigned or silently excluded cell.
- [ ] `MAP-41` **Build reproducible source-based terrain, road and footprint intake.** Extend existing MAP-29/MAP-31/MAP-32/MAP-33 work in one intake pipeline; consume MAP-38/39 provenance work. Use the existing coordinate and elevation contract, stable feature type/ID/version, valid clipping, source permissions and metrics. Keep water/park topology and source gaps visible. Never turn a synthetic stub into a source-backed claim.
- [ ] `MAP-42` **Integrate city streaming, seams and shared feature ownership.** Implement only shared streaming/ownership; district owners stay out of shared files. Use stable cell/feature ownership, eliminate doubled collision and geometry at intersections, coordinate both directions of every actual boundary crossing, verify no holes or jumps, and prove native solo plus two-player traversal.
- [ ] `MAP-43` **Set the zone-wide Blender and public-building acceptance pack.** Publish a reusable real-reference/native-render checklist and a scene-ready material/LOD convention. Review street-level realism, public interiors where evidence permits, and use MAP-28/#41 for the eight existing entrance blockers rather than duplicating them. Keep private/restricted details out; do not claim guessed interiors or unapproved assets.

## Zone build tasks

Each row is a claimable task in [TASK_LOCKS.json](../TASK_LOCKS.json). Teams can collect references in parallel now, but must use the frozen cell owner ledger before changing production scene/data. The audit names listed below are assigned once; boundary connectors are coordination targets, not permission to build media outside your own cells.

| Task | Zone to build | Baseline | Additional audited names assigned | Seam coordination |
|---|---|---|---|---|
| `MAP-44` | Borrowdale / Sam Levy’s Village | Existing OSM extract; partial, unchecked | Borrowdale | Vainona, Greystone Park and Borrowdale Brooke |
| `MAP-45` | Central Harare CBD Core | Existing OSM extract; partial, unchecked | CBD | Central Core/Frontages/Eastgate, Mbare and Eastlea |
| `MAP-46` | Central Harare / First Street Frontages | Existing OSM extract; partial, unchecked | Central overlap subzone, no separate suburb claim | First Street, CBD Core and Eastlea/Milton Park |
| `MAP-47` | Eastgate / Fourth Street | Existing OSM extract; partial, unchecked | Central overlap subzone, no separate suburb claim | CBD Core, Eastlea and Mbare |
| `MAP-48` | Highlands Park | Existing OSM extract; partial, unchecked | Highlands | Ridgeway, Eastlea and Chisipite |
| `MAP-49` | Mbare / Musika | Existing OSM extract; partial, unchecked | Mbare | CBD, Southerton and Sunningdale |
| `MAP-50` | Ridgeway | Existing OSM extract; partial, unchecked | Ridgeway | Highlands Park and Chisipite/Glen Lorne |
| `MAP-51` | Westgate | Existing OSM extract; partial, unchecked | Westgate | Bluff Hill, Mount Hampden and Mabelreign |
| `MAP-52` | Avondale / Mount Pleasant / Alexandra Park | Replace synthetic stub entirely | Avondale, Mount Pleasant, Alexandra Park | CBD fringe, Marlborough and Vainona |
| `MAP-53` | Belvedere / Warren Park / Westlea | Replace synthetic stub entirely | Belvedere, Warren Park, Westlea | Eastlea/Milton Park, Westlea and Kambuzuma |
| `MAP-54` | Budiriro / Glen View | Replace synthetic stub entirely | Budiriro, Glen View | Mufakose and Highfield/Glen Norah |
| `MAP-55` | Chisipite / Glen Lorne | Replace synthetic stub entirely | Chisipite, Glen Lorne | Ridgeway, Highlands and Greystone Park |
| `MAP-56` | Eastlea / Milton Park | Replace synthetic stub entirely | Eastlea, Milton Park | Central Core, Belvedere and Highlands |
| `MAP-57` | Greendale / Msasa | Replace synthetic stub entirely | Greendale, Msasa | Eastlea, Highlands and Mabvuku |
| `MAP-58` | Hatfield / Cranborne / Braeside | Replace synthetic stub entirely | Hatfield, Cranborne, Braeside | Arcadia, Sunningdale and Waterfalls |
| `MAP-59` | Highfield / Glen Norah | Replace synthetic stub entirely | Highfield, Glen Norah | Mbare, Southerton and Glen View |
| `MAP-60` | Kuwadzana / Dzivarasekwa / Marimba | Replace synthetic stub entirely | Kuwadzana, Dzivarasekwa, Marimba, Tynwald | Mufakose, Warren Park and Westgate |
| `MAP-61` | Mabelreign / Marlborough / Emerald Hill | Replace synthetic stub entirely | Mabelreign, Marlborough, Emerald Hill, Strathaven | Avondale, Westgate and Bluff Hill |
| `MAP-62` | Mabvuku / Tafara / Epworth | Replace synthetic stub entirely | Mabvuku, Tafara, Epworth | Msasa, Highlands fringe and Airport Road |
| `MAP-63` | Southerton / Workington / Lochinvar | Replace synthetic stub entirely | Southerton, Workington, Lochinvar | Mbare, Rugare and Highfield |
| `MAP-64` | Vainona / Pomona / Groombridge | Replace synthetic stub entirely | Vainona, Pomona, Groombridge | Mount Pleasant, Borrowdale and Greystone Park |
| `MAP-65` | Waterfalls / Airport Road / Parktown | Replace synthetic stub entirely | Waterfalls, Airport Road, Parktown | Hatfield, Highfield and the Chitungwiza corridor |
| `MAP-66` | Chitungwiza Corridor | Add missing district/corridor | Chitungwiza Corridor | Waterfalls, Hatfield and the documented outer metro boundary |
| `MAP-67` | Borrowdale Brooke | Add missing district/corridor | Borrowdale Brooke | Borrowdale, Greystone Park and northeastern edge |
| `MAP-68` | Greystone Park | Add missing district/corridor | Greystone Park | Borrowdale, Borrowdale Brooke and Glen Lorne |
| `MAP-69` | Sunningdale | Add missing district/corridor | Sunningdale | Mbare, Hatfield and Arcadia |
| `MAP-70` | Arcadia | Add missing district/corridor | Arcadia | CBD fringe, Sunningdale and Braeside |
| `MAP-71` | Rugare | Add missing district/corridor | Rugare | Southerton, Workington and Kambuzuma |
| `MAP-72` | Kambuzuma | Add missing district/corridor | Kambuzuma | Warren Park, Rugare and Mufakose |
| `MAP-73` | Mufakose | Add missing district/corridor | Mufakose | Kambuzuma, Kuwadzana and Budiriro |
| `MAP-74` | Bluff Hill | Add missing district/corridor | Bluff Hill | Westgate, Mabelreign and Mount Hampden corridor |
| `MAP-75` | Gunhill | Add missing district/corridor | Gunhill | Highlands fringe and northern inner-city approaches |
| `MAP-76` | Mount Hampden | Add missing district/corridor | Mount Hampden | Westgate, Bluff Hill and confirmed metropolitan edge |

## When there is no usable map

Do not put a whole zone on hold just because a map, floor plan, or footprint is missing. Start building the parts visible in dated public photographs, aerials, the owner’s approved reference photos, or a public walkthrough. Triangulate with more than one view where possible. Anchor location and scale to unchanged real features that can be verified independently, and use reliable elevation or measured controls where available. Save your reference links, known measurements, and which dimensions were inferred.

Label the result **reference-derived** until registration and dimensions are checked. Keep building the rest of the zone while unresolved parts remain on **HOLD**. Do not invent streets, façades, or doorway locations hidden from the reference. Never claim surveyed accuracy from a visual estimate. Approvals and the same final Godot/realism checks still apply.

## Final-product gate: AAA realism, no gaps

- **Art acceptance is at player eye level in Godot.** Finished zones need proportionally accurate silhouettes and believable façade, roof, street, storefront and interior detail where sourced. Check close-ups in daylight and low light against matched Harare references; inspect materials, texture sharpness, real thickness and joints, normal/shadow artifacts, and the transition to neighboring streets. Repeated generic cladding, obviously simplified vehicles or trees, blurry signage, and blocky rooms fail. Keep optimization artifacts out of the player’s view; LODs are allowed only if they preserve the look from gameplay distances. No polygon-count substitute for visual review.
- **Temporary geometry is not a deliverable.** A private planning blockout, document, imported GLB, or passing smoke test may help the team build, but no low-poly-looking placeholders count as part of the finished map. Hand in a coherent, fully reviewed zone, not one hero asset surrounded by unfinished blocks.
- **100% coverage accounting.** The denominator is every intersecting 200 m cell in the finalized Greater Harare boundary, not the 33 known zone labels. The final report must show total in-scope cells, verified production-ready cells, unresolved cells, and duplicate or unassigned cells. Phase 1 cannot receive final sign-off while any in-scope cell is unassigned, unresolved, or covered only by placeholders. Parks, industrial land, water, outer approach routes and narrow seams are mapped features, not blank space to omit. Where no map is usable, build from the approved references described above; mark the exact feature still unverified if the references don’t resolve it.

## Pre-submit look-alike review: author must pass before handoff

1. Pick dated real viewpoints from the approved/reference-first source pack. Include a player-eye exterior view, a wider volume/roofline check, and the door approach for any claimed public entry. Save source links and date; do not redistribute unlicensed references.
2. Render actual Godot geometry from comparable camera height, direction, field of view, and light. Compare silhouette, floors/bays and spacing, materials and weathering, roof/ground relationships, visible signs, paved approaches and context. Cross-check dimensions or disclose the estimated parts. No synthetic image, detached lighting pass, or clean import counts as a likeness check.
3. Mark each result **PASS**, **REWORK**, or **HOLD**. If it does not look like the real reference, change the actual geometry, materials or placement and rerun the comparison before submitting. If evidence cannot support more, keep the work in a private WIP or HOLD and name the missing view or measurement; never submit it as finished. Keep unrelated areas moving.
4. A finished handoff includes the matched Godot frame, source links, observed differences and corrections, final state and verification receipt. The integrator rechecks it; no submission, technical pass or automation can waive realism.

## What a complete zone delivers

- **Coverage:** One compact manifest for every assigned cell with measured/source-backed relief, real road and water/park extents, mapped footprints, usable terrain boundaries, source IDs and version/credit. No rectangular voids, synthetic filler, or hidden unlabeled gaps. If evidence is missing, mark the cell or feature HOLD and state what evidence is missing.
- **Appearance:** Complete coherent blocks, not individual showcase buildings. Model recognizable blocks and landmarks from documented public imagery and dimensions. Send street-level Godot views matched to references and one district overview. Temporary shells stay labeled and never count as final; no low-poly-looking release assets. Only approved third-party assets.
- **Buildings:** Account for every public-facing building shell. Track public entry coverage and test documented visitor routes and appropriate first public interiors when evidence exists. Do not reproduce sensitive/restricted interiors or private access details; record the scope or evidence gap instead of claiming a finished replica.
- **Playable:** Clean Godot 4.3 import, core and district smoke tests, stable spawn and physics, and two-way travel into neighboring cells in solo and local co-op. Include a practical performance check and a source/geometry/collision handoff. Open entrance checks are still tracked under [MAP-28 / issue #41](https://github.com/opfrags/no-way-home/issues/41).
- **Final city accounting:** MAP-40 assigns an owner to every scoped cell even if a named neighborhood did not appear in the audit. New cells not covered by the 33 named zones need additional tracked task IDs before final sign-off, not a map hole. MAP-77 cannot pass on a partial buffer, demonstration scene, or selectively cropped map.

- [ ] `MAP-77` **Prove full map coverage and submit Phase 1 for sign-off.** Test the assembled city against the complete MAP-40 cell ledger, not a list of showcases. Require zero unassigned in-scope cells, zero duplicate feature/ground ownership, connected mapped routes, complete zone handoffs, approved visuals, and all outstanding public entrance and traversal acceptance. Report unknowns explicitly and keep Phase 2 locked until owner sign-off.

## Playable Godot assembly

- [/] `MAP-78` **Assemble the whole terrain map inside the playable Godot game** (Toji). Start with measured Central, Highlands Park and Ridgeway in an opt-in playable scene; keep the default game untouched while review is underway. MAP-42 owns shared streaming and seam rules, MAP-78 consumes those results. The final build must load every cleared zone, with measurable terrain continuity and no cloned or flattened ground. A pilot is not the whole map.
