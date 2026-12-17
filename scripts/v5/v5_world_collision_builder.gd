class_name V5WorldCollisionBuilder
extends RefCounted
## =============================================================================
## No Way Home (V5) — Universal Building, Floor, Wall & Object Collision Builder
## -----------------------------------------------------------------------------
## Guarantees that EVERY building, walkable interior (Joina City, Econet Tech
## Shop, enterable lobbies), exterior Harare CBD landmark, OSM commercial block,
## streetscape fixture, world prop, and ground/sidewalk surface has solid
## StaticBody3D collision on collision_layer = 1 (LAYER_WORLD) BEFORE NPCs spawn.
##
## Public API:
##   - V5WorldCollisionBuilder.build_world_collisions(showcase_root: Node) -> Dictionary
##   - V5WorldCollisionBuilder.ensure_prop_collisions(prop_root: Node) -> int
##   - V5WorldCollisionBuilder.get_building_exclusion_aabbs(root: Node) -> Array[AABB]
##   - V5WorldCollisionBuilder.count_scene_colliders(root: Node) -> Dictionary
## =============================================================================

const LAYER_WORLD: int = 1
const MIN_COLLIDER_EXTENT_M: float = 0.15
const ECONET_MIN_EXTENT_M: float = 0.32
const MAX_TRIMESH_FACES: int = 16000

const OPEN_CANOPY_LANDMARKS: PackedStringArray = [
	"fourth_street_kombi_rank",
	"first_street_mall_canopy",
]

const CONCAVE_ARCADE_LANDMARKS: PackedStringArray = [
	"jason_moyo_verandah_arcade",
	"fourth_street_kombi_rank",
	"first_street_mall_canopy",
]

const ENTERABLE_LANDMARK_IDS: PackedStringArray = [
	"rbz_tower",
	"joina_city_tower",
	"eastgate_biomimetic_centre",
	"karigamombe_centre",
	"meikles_hotel",
	"old_mutual_centre",
	"parliament_zimbabwe",
	"anglican_cathedral_harare",
	"zb_life_towers",
]

const PASS_THROUGH_KEYWORDS: PackedStringArray = [
	"door_glass",
	"doorglass",
	"glass_door",
	"sliding_door",
	"revolving_door",
	"doorway",
	"entrance_trigger",
	"portal_trigger",
	"walkable_trigger",
	"no_collision",
]

const DECORATIVE_SKIP_KEYWORDS: PackedStringArray = [
	"downlight",
	"pendant_bulb",
	"pendantbulb",
	"pendant_cord",
	"pendantcord",
	"bulb",
	"lamp_lens",
	"neon_",
	"neonpink",
	"neonblue",
	"neopink",
	"led_warm",
	"ledwarm",
	"cool_led",
	"emissive_",
	"beacon_",
	"decal",
	"marking",
	"poster",
	"menu",
	"banner",
	"ads",
	"carpet",
	"rug",
	"foliage",
	"leaf",
	"leaves",
	"frond",
	"shrub",
	"grass",
	"soil",
	"wire",
	"festoon",
	"string_light",
	"sky",
	"water",
	"puddle",
	"litter",
	"dust",
	"halo",
	"marker_ring",
	"marker_chevron",
	"chevron",
	"sign_text",
	"shadow",
	"indoor_ficus",
]

const JOINA_DOORWAY_SKIP_MODULES: PackedStringArray = [
	"joinav2_exterior_shell",
	"joinav2_ground_arcade",
]

const JOINA_DOORWAY_SKIP_KEYWORDS: PackedStringArray = [
	"door",
	"vestibule",
	"entrance",
	"portal",
	"glass",
	"window",
	"curtain",
	"canopy_poly",
]

const ECONET_SKIP_KEYWORDS: PackedStringArray = [
	"glass",
	"door",
	"window",
	"sign",
	"lightbox",
	"phone",
	"laptop",
	"tablet",
	"router",
	"box_",
	"card_",
	"brochure",
	"screen",
	"monitor",
	"logo",
	"ceiling",
	"track_light",
	"spotlight",
]

const PROP_GROUP_CONTAINERS: PackedStringArray = [
	"streetscaperoot",
	"v10worldpropsroot",
	"v5cbdstreetscape",
	"v5v10worldprops",
	"v5hararenightmarket",
	"v5hararesignage",
	"v5harareshops",
	"constructionzoneroot",
	"harareroastcaferoot",
	"commuterbikesroot",
]

const STREETSCAPE_PROP_CONTAINERS: PackedStringArray = [
	"HarareTrafficRobots",
	"HarareCBDStreetlights",
	"HarareMedianFences",
	"HararePalmPlanters",
	"HarareMedianBenchPlanters",
	"HarareCornerBollardGrates",
]


# =============================================================================
# MAIN ENTRY POINT
# =============================================================================

static func build_world_collisions(showcase_root: Node) -> Dictionary:
	var t_start_ms: int = Time.get_ticks_msec()
	var stats: Dictionary = {
		"created_ground_bodies": 0,
		"created_exterior_box_bodies": 0,
		"created_exterior_trimesh_bodies": 0,
		"created_interior_trimesh_bodies": 0,
		"created_interior_box_bodies": 0,
		"created_prop_box_bodies": 0,
		"created_prop_trimesh_bodies": 0,
		"normalized_existing_bodies": 0,
		"skipped_small_or_decorative": 0,
		"ground_verified": false,
		"building_exclusion_aabb_count": 0,
		"elapsed_ms": 0,
	}

	if showcase_root == null:
		return stats

	# 1. Ground / Road / Sidewalk Plane verification on LAYER_WORLD
	_ensure_ground_plane_collision(showcase_root, stats)

	# 2. Exterior Harare CBD Buildings (OSM Architecture + 34 Landmarks)
	_ensure_exterior_building_collisions(showcase_root, stats)

	# 3. Walkable Interiors & Architecture (Joina City, Econet Shop, Enterables)
	_ensure_walkable_interior_collisions(showcase_root, stats)

	# 4. Streetscape & World Props (Streetlights, Robots, Planters, Benches, Construction, Cafe, Bikes, Market)
	_ensure_street_and_prop_collisions(showcase_root, stats)

	# 5. Audit final counts & building exclusion footprints
	var counts: Dictionary = count_scene_colliders(showcase_root)
	var exclusion_aabbs: Array[AABB] = get_building_exclusion_aabbs(showcase_root)
	stats["building_exclusion_aabb_count"] = exclusion_aabbs.size()
	stats["counts"] = counts
	stats["total_static_bodies"] = int(counts.get("total_static_bodies", 0))
	stats["total_collision_shapes"] = int(counts.get("total_collision_shapes", 0))
	stats["elapsed_ms"] = Time.get_ticks_msec() - t_start_ms
	return stats


# =============================================================================
# 1. GROUND / ROAD / SIDEWALK PLANE
# =============================================================================

static func _ensure_ground_plane_collision(showcase_root: Node, stats: Dictionary) -> void:
	var ground_root: Node = showcase_root.get_node_or_null("GroundRoot")
	var has_valid_ground: bool = false

	if ground_root != null:
		var stack: Array[Node] = [ground_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is StaticBody3D:
				var sb: StaticBody3D = cur as StaticBody3D
				_enforce_world_layer(sb, stats)
				if _has_enabled_collision_shape(sb):
					has_valid_ground = true
			for ch: Node in cur.get_children():
				stack.append(ch)

	if not has_valid_ground:
		var parent_target: Node = ground_root if ground_root != null else showcase_root
		var body := StaticBody3D.new()
		body.name = "V5UniversalGroundFallback"
		body.collision_layer = LAYER_WORLD
		body.collision_mask = LAYER_WORLD
		body.add_to_group("v5_world_collision")
		body.add_to_group("v5_cbd_urban_surface")

		var col := CollisionShape3D.new()
		col.name = "GroundPlaneShape"
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(Vector3.UP, 0.0)
		col.shape = plane
		body.add_child(col)
		parent_target.add_child(body)
		stats["created_ground_bodies"] = int(stats["created_ground_bodies"]) + 1
		has_valid_ground = true

	# Also normalize any existing road/sidewalk StaticBody3D under RoadsRoot
	var roads_root: Node = showcase_root.get_node_or_null("RoadsRoot")
	if roads_root != null:
		_normalize_existing_static_bodies(roads_root, stats)

	stats["ground_verified"] = has_valid_ground


# =============================================================================
# 2. EXTERIOR HARARE CBD BUILDINGS & LANDMARKS
# =============================================================================

static func _ensure_exterior_building_collisions(showcase_root: Node, stats: Dictionary) -> void:
	# 2a. OSM / Procedural CBD Architecture chunks
	var arch_root: Node = showcase_root.get_node_or_null("ArchitectureRoot")
	if arch_root != null:
		_normalize_existing_static_bodies(arch_root, stats)
		for child: Node in arch_root.get_children():
			if child is Node3D and not _has_static_body_descendant(child):
				var chunk_aabb: AABB = _compute_local_hierarchy_aabb(child as Node3D)
				if chunk_aabb.size.x >= 1.0 and chunk_aabb.size.y >= 2.0 and chunk_aabb.size.z >= 1.0:
					_add_box_collider(
						child as Node3D,
						child.name + "_AutoBuildingCol",
						chunk_aabb.get_center(),
						chunk_aabb.size,
						["v5_world_collision", "v5_building_collision"]
					)
					stats["created_exterior_box_bodies"] = int(stats["created_exterior_box_bodies"]) + 1

	# 2b. All 34 Harare CBD Landmarks
	var landmarks_root: Node = showcase_root.get_node_or_null("LandmarksRoot")
	if landmarks_root == null:
		return

	for lm: Node in landmarks_root.get_children():
		if not (lm is Node3D):
			continue
		var lm_node: Node3D = lm as Node3D
		var lid: String = lm_node.name

		# Normalize any existing StaticBody3D colliders on this landmark
		_normalize_existing_static_bodies(lm_node, stats)

		# Joina City is handled in the walkable interior+exterior pass
		if lid == "joina_city_tower":
			continue

		# Enterable landmarks have doorway-cutout perimeter hulls in EnterablesRoot
		if ENTERABLE_LANDMARK_IDS.has(lid):
			continue

		# Concave arcades & open canopies: generate exact trimesh colliders on columns/walls/structure
		# so players & NPCs can walk freely beneath canopies/verandahs without phasing through pillars!
		if CONCAVE_ARCADE_LANDMARKS.has(lid):
			var added_tri: int = _build_trimesh_for_subtree(lm_node, false, false, stats, "exterior", MIN_COLLIDER_EXTENT_M)
			if added_tri == 0 and not _has_static_body_descendant(lm_node):
				var bb: AABB = _compute_local_hierarchy_aabb(lm_node)
				if bb.size.length() >= 0.5:
					_add_box_collider(
						lm_node,
						lid + "_AutoExteriorCol",
						bb.get_center(),
						bb.size,
						["v5_world_collision", "v5_building_collision"]
					)
					stats["created_exterior_box_bodies"] = int(stats["created_exterior_box_bodies"]) + 1
			continue

		# All other solid exterior Harare CBD buildings & landmarks
		if not _has_static_body_descendant(lm_node):
			var bb: AABB = _compute_local_hierarchy_aabb(lm_node)
			if bb.size.x >= 0.5 and bb.size.y >= 0.5 and bb.size.z >= 0.5:
				var col_size := Vector3(
					maxf(bb.size.x * 0.96, 1.0),
					maxf(bb.size.y, 1.5),
					maxf(bb.size.z * 0.96, 1.0)
				)
				_add_box_collider(
					lm_node,
					lid + "_AutoExteriorCol",
					bb.get_center(),
					col_size,
					["v5_world_collision", "v5_building_collision"]
				)
				stats["created_exterior_box_bodies"] = int(stats["created_exterior_box_bodies"]) + 1


# =============================================================================
# 3. WALKABLE INTERIORS & ARCHITECTURE (JOINA CITY, ECONET SHOP, ENTERABLES)
# =============================================================================

static func _ensure_walkable_interior_collisions(showcase_root: Node, stats: Dictionary) -> void:
	# 3a. Joina City V2 Modular PBR (Floors, Walls, Columns, Stairs, Escalators, Kiosks, Footbridge, Planters)
	var landmarks_root: Node = showcase_root.get_node_or_null("LandmarksRoot")
	if landmarks_root != null:
		var joina: Node = landmarks_root.get_node_or_null("joina_city_tower")
		if joina is Node3D:
			_normalize_existing_static_bodies(joina, stats)
			var modules_root: Node = joina.find_child("ModulesRoot", true, false)
			if modules_root != null:
				_build_trimesh_for_subtree(modules_root, true, false, stats, "interior", MIN_COLLIDER_EXTENT_M)
			var palms_root: Node = joina.find_child("AtriumPalmsRoot", true, false)
			if palms_root != null:
				# Give each terracotta palm planter a tight ground-level box collider (skip fronds)
				var shared_planter_box := BoxShape3D.new()
				shared_planter_box.size = Vector3(1.16, 0.84, 1.16)
				for palm_node: Node in palms_root.get_children():
					if palm_node is Node3D and not _has_static_body_descendant(palm_node):
						_add_shared_box_collider(
							palm_node as Node3D,
							palm_node.name + "_PlanterCol",
							Vector3(0.0, 0.42, 0.0),
							shared_planter_box,
							["v5_world_collision", "v5_interior_collision"]
						)
						stats["created_interior_box_bodies"] = int(stats["created_interior_box_bodies"]) + 1

	# 3b. Joina City Econet Tech Shop (Counters, Walls, Display Tables — keeping 3.0m glass doorway open)
	var props_root: Node = showcase_root.get_node_or_null("V10WorldPropsRoot")
	var econet_shop: Node = null
	if props_root != null:
		econet_shop = props_root.get_node_or_null("V5JoinaEconetShop")
	if econet_shop == null:
		econet_shop = showcase_root.find_child("V5JoinaEconetShop", true, false)
	if econet_shop != null:
		_normalize_existing_static_bodies(econet_shop, stats)
		var model_root: Node = econet_shop.get_node_or_null("ShopModelRoot")
		if model_root == null:
			model_root = econet_shop.get_node_or_null("ModelRoot")
		if model_root != null:
			_build_trimesh_for_subtree(model_root, false, true, stats, "interior", ECONET_MIN_EXTENT_M)

	# 3c. Enterable CBD Buildings (9 hero lobbies & furnished interiors)
	var enterables_root: Node = showcase_root.get_node_or_null("EnterablesRoot")
	if enterables_root != null:
		_normalize_existing_static_bodies(enterables_root, stats)
		_build_trimesh_for_subtree(enterables_root, false, false, stats, "interior", 0.25)


# =============================================================================
# 4. STREETSCAPE & WORLD PROPS
# =============================================================================

static func _ensure_street_and_prop_collisions(showcase_root: Node, stats: Dictionary) -> void:
	# 4a. StreetscapeRoot (V5CBDStreetscape: traffic robots, streetlights, median fences, palm planters, benches, bollards; V5HarareSignage)
	var street_root: Node = showcase_root.get_node_or_null("StreetscapeRoot")
	if street_root != null:
		_normalize_existing_static_bodies(street_root, stats)
		ensure_prop_collisions(street_root, stats)

	# 4b. V10WorldPropsRoot (V5V10WorldProps, V5HarareNightMarket, V5HarareShops — skip V5JoinaEconetShop already handled above)
	var props_root: Node = showcase_root.get_node_or_null("V10WorldPropsRoot")
	if props_root != null:
		for child: Node in props_root.get_children():
			if child.name == "V5JoinaEconetShop":
				continue
			_normalize_existing_static_bodies(child, stats)
			ensure_prop_collisions(child, stats)


## Reusable helper: generates tight StaticBody3D colliders on LAYER_WORLD = 1
## for every streetscape fixture or world prop under prop_root lacking one.
static func ensure_prop_collisions(prop_root: Node, stats: Dictionary = {}) -> int:
	if prop_root == null:
		return 0
	var created: int = 0
	# Cache computed {center, shape} per discrete prop archetype for O(1) instancing
	var archetype_cache: Dictionary = {}
	var stack: Array[Node] = [prop_root]

	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur == null:
			continue

		# Never add static collision to NPCs, player, lights, or existing physics bodies
		if _is_excluded_ancestor_type(cur):
			continue

		var lname: String = cur.name.to_lower()
		if lname == "npcsroot" or lname.contains("festoon") or lname.contains("stringlight") or lname.contains("marker"):
			continue

		# Handle discrete streetscape & world prop instances with cached BoxShape3D archetypes
		if cur is Node3D and _is_discrete_prop_instance(cur as Node3D):
			var prop_node: Node3D = cur as Node3D
			if not _has_static_body_descendant(prop_node):
				if _attach_tight_prop_box_cached(prop_node, archetype_cache, stats):
					created += 1
			continue

		# If an individual prop/stall/kiosk container (not a top-level root) ALREADY has a
		# StaticBody3D direct child (e.g. NightMarket stalls, Signage poles, Construction scaffolds,
		# CoffeeCounter), do not explode its decorative sub-meshes into redundant StaticBody3Ds.
		if cur != prop_root and cur is Node3D and not (cur is MeshInstance3D):
			if not PROP_GROUP_CONTAINERS.has(lname) and _has_static_body_child(cur):
				continue

		# Handle standalone MeshInstance3D props (e.g. barstools, pergola posts, bike racks, uncollided stalls/benches)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.visible and mi.mesh != null and not _has_static_body_child(mi):
				if _should_skip_mesh(mi, false, false):
					if stats.has("skipped_small_or_decorative"):
						stats["skipped_small_or_decorative"] = int(stats["skipped_small_or_decorative"]) + 1
					continue
				var aabb: AABB = mi.get_aabb()
				if _is_too_small(aabb, MIN_COLLIDER_EXTENT_M):
					if stats.has("skipped_small_or_decorative"):
						stats["skipped_small_or_decorative"] = int(stats["skipped_small_or_decorative"]) + 1
					continue
				# Skip overhead canopy/beam meshes strictly above walking head clearance (Y > 2.35m)
				var world_bottom_y: float = _estimate_local_bottom_y(mi, aabb)
				if world_bottom_y > 2.35 and (lname.contains("beam") or lname.contains("fascia") or lname.contains("canopy") or lname.contains("trim") or lname.contains("shade") or lname.contains("awning")):
					continue
				_add_box_collider(
					mi,
					mi.name + "_PropCol",
					aabb.get_center(),
					_clamp_box_size(aabb.size),
					["v5_world_collision", "v5_prop_collision"]
				)
				created += 1
				if stats.has("created_prop_box_bodies"):
					stats["created_prop_box_bodies"] = int(stats["created_prop_box_bodies"]) + 1
			continue

		for ch: Node in cur.get_children():
			stack.append(ch)

	return created


# =============================================================================
# BUILDING EXCLUSION AABBS HELPER (FOR V5NPCCrowdManager)
# =============================================================================

## Returns world-space AABBs of all solid exterior building footprints
## (OSM CBD blocks + non-enterable landmarks) for fast NPC spawn/path checks.
static func get_building_exclusion_aabbs(root: Node) -> Array[AABB]:
	var result: Array[AABB] = []
	if root == null:
		return result

	# 1. OSM / Procedural CBD Architecture building BoxShape3D colliders
	var arch_root: Node = root.get_node_or_null("ArchitectureRoot")
	if arch_root != null:
		var stack: Array[Node] = [arch_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is CollisionShape3D and cur.get_parent() is StaticBody3D:
				var cs: CollisionShape3D = cur as CollisionShape3D
				if not cs.disabled and cs.shape is BoxShape3D:
					var box: BoxShape3D = cs.shape as BoxShape3D
					if box.size.x >= 1.5 and box.size.y >= 2.0 and box.size.z >= 1.5:
						var local_bb := AABB(-box.size * 0.5, box.size)
						var world_bb: AABB = _transform_aabb(local_bb, _get_world_transform_safe(cs))
						result.append(world_bb)
			for ch: Node in cur.get_children():
				stack.append(ch)

	# 2. Non-enterable solid exterior Harare CBD Landmarks
	var landmarks_root: Node = root.get_node_or_null("LandmarksRoot")
	if landmarks_root != null:
		for lm: Node in landmarks_root.get_children():
			if not (lm is Node3D):
				continue
			var lm_node: Node3D = lm as Node3D
			var lid: String = lm_node.name
			# Skip open canopies and walkable enterable buildings (NPCs can enter/walk under them)
			if OPEN_CANOPY_LANDMARKS.has(lid) or ENTERABLE_LANDMARK_IDS.has(lid):
				continue

			var added_from_col: bool = false
			var lstack: Array[Node] = [lm_node]
			while not lstack.is_empty():
				var cur: Node = lstack.pop_back()
				if cur is CollisionShape3D and cur.get_parent() is StaticBody3D:
					var cs: CollisionShape3D = cur as CollisionShape3D
					if not cs.disabled and cs.shape is BoxShape3D:
						var box: BoxShape3D = cs.shape as BoxShape3D
						if box.size.x >= 1.5 and box.size.y >= 1.5 and box.size.z >= 1.5:
							var local_bb := AABB(-box.size * 0.5, box.size)
							result.append(_transform_aabb(local_bb, _get_world_transform_safe(cs)))
							added_from_col = true
				for ch: Node in cur.get_children():
					lstack.append(ch)

			if not added_from_col:
				var local_bb: AABB = _compute_local_hierarchy_aabb(lm_node)
				if local_bb.size.x >= 1.5 and local_bb.size.y >= 2.0 and local_bb.size.z >= 1.5:
					result.append(_transform_aabb(local_bb, _get_world_transform_safe(lm_node)))

	return result


# =============================================================================
# COLLIDER AUDIT & COUNTING
# =============================================================================

static func count_scene_colliders(root: Node) -> Dictionary:
	var counts: Dictionary = {
		"ground_bodies": 0,
		"ground_shapes": 0,
		"architecture_bodies": 0,
		"architecture_shapes": 0,
		"landmarks_bodies": 0,
		"landmarks_shapes": 0,
		"joina_city_bodies": 0,
		"joina_city_shapes": 0,
		"enterables_bodies": 0,
		"enterables_shapes": 0,
		"econet_shop_bodies": 0,
		"econet_shop_shapes": 0,
		"streetscape_bodies": 0,
		"streetscape_shapes": 0,
		"world_props_bodies": 0,
		"world_props_shapes": 0,
		"other_bodies": 0,
		"other_shapes": 0,
		"total_static_bodies": 0,
		"total_collision_shapes": 0,
	}
	if root == null:
		return counts

	var stack: Array[Array] = [[root, "other"]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0] as Node
		var bucket: String = str(pair[1])

		# Refine bucket based on known hierarchy containers
		if cur.name == "GroundRoot":
			bucket = "ground"
		elif cur.name == "ArchitectureRoot":
			bucket = "architecture"
		elif cur.name == "LandmarksRoot":
			bucket = "landmarks"
		elif cur.name == "joina_city_tower":
			bucket = "joina_city"
		elif cur.name == "EnterablesRoot":
			bucket = "enterables"
		elif cur.name == "V5JoinaEconetShop":
			bucket = "econet_shop"
		elif cur.name == "StreetscapeRoot":
			bucket = "streetscape"
		elif cur.name == "V10WorldPropsRoot":
			bucket = "world_props"

		if cur is StaticBody3D:
			var b_key: String = bucket + "_bodies"
			counts[b_key] = int(counts.get(b_key, 0)) + 1
			counts["total_static_bodies"] = int(counts["total_static_bodies"]) + 1
		elif cur is CollisionShape3D and cur.get_parent() is StaticBody3D:
			var s_key: String = bucket + "_shapes"
			counts[s_key] = int(counts.get(s_key, 0)) + 1
			counts["total_collision_shapes"] = int(counts["total_collision_shapes"]) + 1

		for ch: Node in cur.get_children():
			stack.append([ch, bucket])

	return counts


# =============================================================================
# INTERNAL TRIMESH & BOX COLLISION BUILDERS
# =============================================================================

static func _build_trimesh_for_subtree(
	subtree_root: Node,
	is_joina_modules: bool,
	is_econet_shop: bool,
	stats: Dictionary,
	category: String,
	min_extent: float = MIN_COLLIDER_EXTENT_M
) -> int:
	var created: int = 0
	var stack: Array[Array] = [[subtree_root, ""]]

	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var cur: Node = item[0] as Node
		var module_tag: String = str(item[1])
		if cur == null:
			continue

		if _is_excluded_ancestor_type(cur):
			continue
		if cur.name == "NPCsRoot" or cur.name == "CollisionRoot" or cur.name == "OccludersRoot":
			continue

		var cur_lower: String = cur.name.to_lower()
		if is_joina_modules and cur_lower.begins_with("joinav2_"):
			module_tag = cur_lower

		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if not mi.visible or mi.mesh == null:
				continue
			if _has_static_body_child(mi):
				_normalize_existing_static_bodies(mi, stats)
				continue
			if _should_skip_mesh(mi, is_joina_modules and JOINA_DOORWAY_SKIP_MODULES.has(module_tag), is_econet_shop):
				stats["skipped_small_or_decorative"] = int(stats["skipped_small_or_decorative"]) + 1
				continue
			var aabb: AABB = mi.get_aabb()
			if _is_too_small(aabb, min_extent):
				stats["skipped_small_or_decorative"] = int(stats["skipped_small_or_decorative"]) + 1
				continue

			# Zero-copy face budget check to guarantee fast boot with zero hangs/OOM
			var face_count: int = _estimate_mesh_face_count_fast(mi.mesh)
			if face_count <= 0:
				continue

			if face_count <= MAX_TRIMESH_FACES:
				var before_children: int = mi.get_child_count()
				mi.create_trimesh_collision()
				var added_body: StaticBody3D = _find_new_static_body_child(mi, before_children)
				if added_body != null:
					added_body.collision_layer = LAYER_WORLD
					added_body.collision_mask = LAYER_WORLD
					added_body.add_to_group("v5_world_collision")
					added_body.add_to_group("v5_" + category + "_collision")
					created += 1
					if category == "interior":
						stats["created_interior_trimesh_bodies"] = int(stats["created_interior_trimesh_bodies"]) + 1
					elif category == "exterior":
						stats["created_exterior_trimesh_bodies"] = int(stats["created_exterior_trimesh_bodies"]) + 1
					else:
						stats["created_prop_trimesh_bodies"] = int(stats["created_prop_trimesh_bodies"]) + 1
			else:
				# High-poly decorative/sculpted mesh fallback -> tight BoxShape3D
				_add_box_collider(
					mi,
					mi.name + "_HighPolyBoxCol",
					aabb.get_center(),
					_clamp_box_size(aabb.size),
					["v5_world_collision", "v5_" + category + "_collision"]
				)
				created += 1
				if category == "interior":
					stats["created_interior_box_bodies"] = int(stats["created_interior_box_bodies"]) + 1
				elif category == "exterior":
					stats["created_exterior_box_bodies"] = int(stats["created_exterior_box_bodies"]) + 1
				else:
					stats["created_prop_box_bodies"] = int(stats["created_prop_box_bodies"]) + 1
			continue

		for ch: Node in cur.get_children():
			stack.append([ch, module_tag])

	return created


static func _attach_tight_prop_box_cached(prop_node: Node3D, archetype_cache: Dictionary, stats: Dictionary) -> bool:
	var cache_key: String = _get_prop_archetype_key(prop_node)
	var center: Vector3 = Vector3.ZERO
	var shape: BoxShape3D = null

	if not cache_key.is_empty() and archetype_cache.has(cache_key):
		var cached: Dictionary = archetype_cache[cache_key] as Dictionary
		if not bool(cached.get("valid", false)):
			return false
		center = cached["center"] as Vector3
		shape = cached["shape"] as BoxShape3D
	else:
		var aabb: AABB = _compute_local_hierarchy_aabb(prop_node)
		if aabb.size.length() < MIN_COLLIDER_EXTENT_M:
			if not cache_key.is_empty():
				archetype_cache[cache_key] = {"valid": false}
			return false

		var parent_name: String = prop_node.get_parent().name.to_lower() if prop_node.get_parent() != null else ""
		var lname: String = prop_node.name.to_lower() + " " + parent_name
		center = aabb.get_center()
		var sz: Vector3 = aabb.size

		# For tall poles/streetlights/traffic robots/palm trees: keep collider tight around the
		# ground-level trunk/post/planter base so overhanging lamp arms or palm fronds don't block sidewalks!
		if lname.contains("streetlight") or lname.contains("lamp"):
			sz = Vector3(clampf(sz.x, 0.24, 0.45), minf(sz.y, 3.2), clampf(sz.z, 0.24, 0.45))
			center = Vector3(0.0, sz.y * 0.5, 0.0)
		elif lname.contains("trafficrobot") or lname.contains("robot"):
			sz = Vector3(clampf(sz.x, 0.28, 0.55), minf(sz.y, 3.2), clampf(sz.z, 0.28, 0.55))
			center = Vector3(0.0, sz.y * 0.5, 0.0)
		elif lname.contains("palmplanter") or lname.contains("palm_planter"):
			# Ground-level brick/timber planter plinth & lower trunk
			sz = Vector3(clampf(sz.x * 0.42, 0.9, 1.8), minf(sz.y, 3.0), clampf(sz.z * 0.42, 0.9, 1.8))
			center = Vector3(0.0, sz.y * 0.5, 0.0)
		elif lname.contains("bicycle") or lname.contains("bike"):
			sz = Vector3(maxf(sz.x * 0.9, 0.45), maxf(sz.y, 0.95), maxf(sz.z * 0.9, 0.45))
		elif lname.contains("barrel"):
			sz = Vector3(maxf(sz.x * 0.92, 0.50), maxf(sz.y, 0.85), maxf(sz.z * 0.92, 0.50))
		else:
			sz = Vector3(
				maxf(sz.x * 0.94, 0.22),
				maxf(sz.y, 0.35),
				maxf(sz.z * 0.94, 0.22)
			)

		shape = BoxShape3D.new()
		shape.size = _clamp_box_size(sz)
		if not cache_key.is_empty():
			archetype_cache[cache_key] = {"valid": true, "center": center, "shape": shape}

	_add_shared_box_collider(
		prop_node,
		prop_node.name + "_PropCol",
		center,
		shape,
		["v5_world_collision", "v5_prop_collision"]
	)
	if stats.has("created_prop_box_bodies"):
		stats["created_prop_box_bodies"] = int(stats["created_prop_box_bodies"]) + 1
	return true


static func _add_box_collider(
	parent_node: Node3D,
	col_name: String,
	center_pos: Vector3,
	box_size: Vector3,
	groups: PackedStringArray
) -> StaticBody3D:
	var box := BoxShape3D.new()
	box.size = _clamp_box_size(box_size)
	return _add_shared_box_collider(parent_node, col_name, center_pos, box, groups)


static func _add_shared_box_collider(
	parent_node: Node3D,
	col_name: String,
	center_pos: Vector3,
	shared_box: BoxShape3D,
	groups: PackedStringArray
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = LAYER_WORLD
	body.collision_mask = LAYER_WORLD
	body.position = center_pos
	for g: String in groups:
		body.add_to_group(g)

	var col := CollisionShape3D.new()
	col.name = "Shape"
	col.shape = shared_box
	body.add_child(col)

	parent_node.add_child(body)
	return body


# =============================================================================
# FILTERING & GEOMETRY HELPERS
# =============================================================================

static func _get_prop_archetype_key(node: Node3D) -> String:
	var parent: Node = node.get_parent()
	if parent != null and STREETSCAPE_PROP_CONTAINERS.has(parent.name):
		return "streetscape:" + parent.name
	var lname: String = node.name.to_lower()
	for prefix: String in [
		"trafficrobot",
		"cbdstreetlight",
		"hararemedianfence",
		"hararepalmplanter",
		"hararemedianbenchplanter",
		"hararecornerbollardgrate",
		"sitetrafficbarrel",
		"commuterbike",
		"bikerack_",
	]:
		if lname.begins_with(prefix):
			return prefix
	return ""


static func _is_discrete_prop_instance(node: Node3D) -> bool:
	if node is MeshInstance3D:
		return false
	var parent: Node = node.get_parent()
	if parent != null and STREETSCAPE_PROP_CONTAINERS.has(parent.name):
		return true
	var lname: String = node.name.to_lower()
	return (
		lname.begins_with("trafficrobot")
		or lname.begins_with("cbdstreetlight")
		or lname.begins_with("hararemedianfence")
		or lname.begins_with("hararepalmplanter")
		or lname.begins_with("hararemedianbenchplanter")
		or lname.begins_with("hararecornerbollardgrate")
		or lname.begins_with("sitetrafficbarrel")
		or lname.begins_with("commuterbike")
		or lname.begins_with("bikerack_")
		or lname.begins_with("harareroast_pourover")
	)


static func _is_excluded_ancestor_type(node: Node) -> bool:
	return (
		node is CharacterBody3D
		or node is RigidBody3D
		or node is Area3D
		or node is Skeleton3D
		or node is Light3D
		or node is Camera3D
		or node is ReflectionProbe
		or node is OccluderInstance3D
	)


static func _should_skip_mesh(mi: MeshInstance3D, skip_joina_doorway: bool, skip_econet_glass_door: bool) -> bool:
	if mi.has_meta("walkable_trigger") and bool(mi.get_meta("walkable_trigger")):
		return true
	if mi.has_meta("no_collision") and bool(mi.get_meta("no_collision")):
		return true

	var lname: String = mi.name.to_lower()
	for kw: String in PASS_THROUGH_KEYWORDS:
		if lname.contains(kw):
			return true

	for kw: String in DECORATIVE_SKIP_KEYWORDS:
		if lname.contains(kw):
			return true

	if skip_joina_doorway:
		for kw: String in JOINA_DOORWAY_SKIP_KEYWORDS:
			if lname.contains(kw):
				return true

	if skip_econet_glass_door:
		for kw: String in ECONET_SKIP_KEYWORDS:
			if lname.contains(kw):
				return true

	# Check primary material name for transparent doorway glass or foliage
	var mat: Material = mi.material_override
	if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_surface_override_material(0)
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
	if mat != null:
		var mname: String = mat.resource_name.to_lower()
		for kw: String in PASS_THROUGH_KEYWORDS:
			if mname.contains(kw):
				return true
		if mname.contains("foliage") or mname.contains("leaf") or mname.contains("leaves") or mname.contains("carpet") or mname.contains("downlight"):
			return true
		if skip_joina_doorway and (mname.contains("glass") or mname.contains("door")):
			return true

	return false


static func _is_too_small(aabb: AABB, min_extent: float = MIN_COLLIDER_EXTENT_M) -> bool:
	var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	return max_dim < min_extent


static func _clamp_box_size(sz: Vector3) -> Vector3:
	return Vector3(
		maxf(sz.x, 0.08),
		maxf(sz.y, 0.08),
		maxf(sz.z, 0.08)
	)


## Zero-copy O(1) face count estimate that avoids copying vertex/index buffers into GDScript RAM.
static func _estimate_mesh_face_count_fast(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	if mesh is ArrayMesh:
		var am: ArrayMesh = mesh as ArrayMesh
		var total_faces: int = 0
		var surf_count: int = am.get_surface_count()
		for s: int in range(surf_count):
			var idx_len: int = am.surface_get_array_index_len(s)
			if idx_len > 0:
				total_faces += int(idx_len / 3)
			else:
				total_faces += int(am.surface_get_array_len(s) / 3)
		return total_faces
	if mesh is PrimitiveMesh:
		return 64
	return 256


static func _estimate_local_bottom_y(mi: MeshInstance3D, aabb: AABB) -> float:
	if mi.is_inside_tree():
		var world_bb: AABB = _transform_aabb(aabb, mi.global_transform)
		return world_bb.position.y
	return mi.position.y + aabb.position.y


static func _find_new_static_body_child(mi: MeshInstance3D, start_index: int) -> StaticBody3D:
	var count: int = mi.get_child_count()
	for i: int in range(count - 1, maxi(0, start_index) - 1, -1):
		var ch: Node = mi.get_child(i)
		if ch is StaticBody3D:
			return ch as StaticBody3D
	return null


static func _has_static_body_child(node: Node) -> bool:
	for ch: Node in node.get_children():
		if ch is StaticBody3D:
			return true
	return false


static func _has_static_body_descendant(node: Node) -> bool:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is StaticBody3D:
			return true
		for ch: Node in cur.get_children():
			stack.append(ch)
	return false


static func _has_enabled_collision_shape(body: StaticBody3D) -> bool:
	for ch: Node in body.get_children():
		if ch is CollisionShape3D:
			var cs: CollisionShape3D = ch as CollisionShape3D
			if not cs.disabled and cs.shape != null:
				return true
	return false


static func _normalize_existing_static_bodies(root_node: Node, stats: Dictionary) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is StaticBody3D:
			_enforce_world_layer(cur as StaticBody3D, stats)
		for ch: Node in cur.get_children():
			stack.append(ch)


static func _enforce_world_layer(body: StaticBody3D, stats: Dictionary) -> void:
	var changed: bool = false
	if (body.collision_layer & LAYER_WORLD) == 0:
		body.collision_layer |= LAYER_WORLD
		changed = true
	if (body.collision_mask & LAYER_WORLD) == 0:
		body.collision_mask |= LAYER_WORLD
		changed = true
	if changed and stats.has("normalized_existing_bodies"):
		stats["normalized_existing_bodies"] = int(stats["normalized_existing_bodies"]) + 1


static func _compute_local_hierarchy_aabb(root_node: Node3D) -> AABB:
	var combined := AABB()
	var has_bounds: bool = false
	var stack: Array[Array] = [[root_node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var cur: Node = item[0] as Node
		var xform: Transform3D = item[1] as Transform3D
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var bb: AABB = _transform_aabb(mi.get_aabb(), xform)
				if not has_bounds:
					combined = bb
					has_bounds = true
				else:
					combined = combined.merge(bb)
		for ch: Node in cur.get_children():
			if ch is Node3D:
				stack.append([ch, xform * (ch as Node3D).transform])
			else:
				stack.append([ch, xform])
	return combined if has_bounds else AABB()


static func _get_world_transform_safe(node: Node3D) -> Transform3D:
	if node.is_inside_tree():
		return node.global_transform
	var chain: Array[Transform3D] = []
	var cur: Node = node
	while cur != null:
		if cur is Node3D:
			chain.append((cur as Node3D).transform)
		cur = cur.get_parent()
	var out := Transform3D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		out = out * chain[i]
	return out


static func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p0: Vector3 = xform * aabb.get_endpoint(0)
	var out := AABB(p0, Vector3.ZERO)
	for i: int in range(1, 8):
		out = out.expand(xform * aabb.get_endpoint(i))
	return out
