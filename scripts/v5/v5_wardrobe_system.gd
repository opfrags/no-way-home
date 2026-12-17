class_name V5WardrobeSystem
extends Node
## Wave 2 Agent G — Protagonist Wardrobe & Streetwear Swapper for "No Way Home" (Harare, Zimbabwe).
## Cycles through 6 curated streetwear colorways live in-game on protagonist_streetwear.glb via [O],
## strictly overriding only clothing materials while leaving skin, head, eyes, hair, and watch untouched.

signal outfit_changed(index: int, outfit_name: String)

const TOAST_TOTAL_DURATION: float = 2.5
const TOAST_FADE_IN: float = 0.16
const TOAST_FADE_OUT: float = 0.28
const COLOR_TRANSITION_DURATION: float = 0.22

## Protected non-clothing materials in protagonist_streetwear.glb (NEVER modified).
const PROTECTED_MATERIALS: Dictionary = {
	"ARM.001": true,
	"HEAD": true,
	"EYES": true,
	"Hair_Textured": true,
	"Watch_MatteBlack": true,
	"Watch_Dial": true,
	"Metal_BrushedSteel": true, # Shared by watch case & belt buckle
}

## Protected mesh node names in protagonist_streetwear.glb (secondary safety guard).
const PROTECTED_MESH_NODES: Dictionary = {
	"ARM": true,
	"HEAD": true,
	"EYES.002": true,
	"Hair_Fade": true,
	"Watch_Left": true,
}

## Exact clothing material names in protagonist_streetwear.glb mapped to palette slots.
const CLOTHING_MATERIAL_SLOTS: Dictionary = {
	"Overshirt_Olive_Twill": "overshirt",
	"Button_DarkHorn": "buttons",
	"Tee_Cream_Cotton": "tee",
	"Pants_Charcoal_Denim": "pants",
	"Belt_Espresso_Leather": "belt",
	"Sneaker_White_Midsole": "sneaker_midsole",
	"Sneaker_OffWhite_Leather": "sneaker_upper",
	"Sneaker_Charcoal_Suede": "sneaker_suede",
	"Sneaker_Olive_Accent": "sneaker_accent",
	"Sneaker_Laces": "sneaker_laces",
}

## Matte streetwear roughness per slot (matches Harare sunlight PBR calibration).
const SLOT_ROUGHNESS: Dictionary = {
	"overshirt": 0.84,
	"buttons": 0.42,
	"tee": 0.88,
	"pants": 0.86,
	"belt": 0.52,
	"sneaker_midsole": 0.56,
	"sneaker_upper": 0.50,
	"sneaker_suede": 0.88,
	"sneaker_accent": 0.66,
	"sneaker_laces": 0.84,
}

## 6 curated Pinterest-referenced Harare streetwear fits.
const OUTFITS: Array[Dictionary] = [
	{
		"id": "harare_olive_classic",
		"name": "Harare Olive Classic",
		"restore_original_textures": true,
		"accent_hex": "#5C6B4B",
		"colors": {
			"overshirt": Color(0.28, 0.32, 0.24, 1.0),      # Olive-drab overshirt (#47523D)
			"buttons": Color(0.08, 0.07, 0.06, 1.0),        # Dark horn buttons
			"tee": Color(0.92, 0.89, 0.84, 1.0),            # Cream tee (#EBE3D6)
			"pants": Color(0.16, 0.18, 0.21, 1.0),          # Charcoal cargo/denim (#292E36)
			"belt": Color(0.15, 0.10, 0.08, 1.0),           # Espresso leather belt
			"sneaker_midsole": Color(0.93, 0.91, 0.87, 1.0),# Off-white midsole
			"sneaker_upper": Color(0.90, 0.88, 0.84, 1.0),  # White/off-white leather upper
			"sneaker_suede": Color(0.19, 0.21, 0.24, 1.0),  # Charcoal suede overlay
			"sneaker_accent": Color(0.27, 0.32, 0.23, 1.0), # Olive heel/eyelet accent
			"sneaker_laces": Color(0.94, 0.92, 0.89, 1.0),  # Cream-white laces
		},
	},
	{
		"id": "midnight_cbd",
		"name": "Midnight CBD",
		"restore_original_textures": false,
		"accent_hex": "#3B4F75",
		"colors": {
			"overshirt": Color(0.11, 0.12, 0.14, 1.0),      # Matte black workwear overshirt (#1C1F24)
			"buttons": Color(0.06, 0.06, 0.07, 1.0),        # Matte obsidian buttons
			"tee": Color(0.95, 0.96, 0.97, 1.0),            # Crisp white tee (#F2F5F7)
			"pants": Color(0.12, 0.17, 0.27, 1.0),          # Dark indigo denim (#1F2B45)
			"belt": Color(0.09, 0.09, 0.10, 1.0),           # Matte black leather belt
			"sneaker_midsole": Color(0.96, 0.96, 0.96, 1.0),# Crisp white midsole
			"sneaker_upper": Color(0.93, 0.93, 0.94, 1.0),  # Crisp white leather upper
			"sneaker_suede": Color(0.11, 0.12, 0.14, 1.0),  # Matte black suede overlay
			"sneaker_accent": Color(0.15, 0.16, 0.19, 1.0), # Charcoal-black accent
			"sneaker_laces": Color(0.96, 0.96, 0.96, 1.0),  # Crisp white laces
		},
	},
	{
		"id": "highveld_sand",
		"name": "Highveld Sand",
		"restore_original_textures": false,
		"accent_hex": "#C4AA84",
		"colors": {
			"overshirt": Color(0.71, 0.62, 0.48, 1.0),      # Warm khaki/sandstone overshirt (#B59E7A)
			"buttons": Color(0.20, 0.15, 0.10, 1.0),        # Warm tortoise horn buttons
			"tee": Color(0.09, 0.09, 0.10, 1.0),            # Jet-black tee (#17171A)
			"pants": Color(0.20, 0.22, 0.18, 1.0),          # Olive-charcoal cargos (#33382E)
			"belt": Color(0.29, 0.20, 0.13, 1.0),           # Saddle-brown leather belt
			"sneaker_midsole": Color(0.93, 0.89, 0.82, 1.0),# Warm cream midsole
			"sneaker_upper": Color(0.89, 0.84, 0.75, 1.0),  # Cream leather upper
			"sneaker_suede": Color(0.65, 0.53, 0.38, 1.0),  # Warm tan suede overlay
			"sneaker_accent": Color(0.54, 0.41, 0.27, 1.0), # Sandstone ochre accent
			"sneaker_laces": Color(0.93, 0.89, 0.82, 1.0),  # Warm cream laces
		},
	},
	{
		"id": "avondale_indigo",
		"name": "Avondale Indigo",
		"restore_original_textures": false,
		"accent_hex": "#334C7A",
		"colors": {
			"overshirt": Color(0.12, 0.18, 0.30, 1.0),      # Deep navy overshirt (#1F2E4D)
			"buttons": Color(0.08, 0.10, 0.15, 1.0),        # Dark navy-horn buttons
			"tee": Color(0.62, 0.64, 0.67, 1.0),            # Heather-grey tee (#9EA3AB)
			"pants": Color(0.17, 0.18, 0.20, 1.0),          # Washed black denim (#2B2E33)
			"belt": Color(0.11, 0.12, 0.14, 1.0),           # Charcoal-black leather belt
			"sneaker_midsole": Color(0.95, 0.95, 0.96, 1.0),# Crisp white midsole
			"sneaker_upper": Color(0.92, 0.93, 0.94, 1.0),  # White leather upper
			"sneaker_suede": Color(0.13, 0.19, 0.31, 1.0),  # Deep navy suede overlay
			"sneaker_accent": Color(0.18, 0.26, 0.42, 1.0), # Heritage navy accent
			"sneaker_laces": Color(0.95, 0.95, 0.96, 1.0),  # Crisp white laces
		},
	},
	{
		"id": "msasa_terracotta",
		"name": "Msasa Terracotta",
		"restore_original_textures": false,
		"accent_hex": "#B85639",
		"colors": {
			"overshirt": Color(0.61, 0.27, 0.17, 1.0),      # Burnt rust/terracotta jacket (#9C452B)
			"buttons": Color(0.18, 0.11, 0.08, 1.0),        # Warm umber horn buttons
			"tee": Color(0.93, 0.91, 0.87, 1.0),            # Off-white tee (#EDE8DE)
			"pants": Color(0.27, 0.30, 0.34, 1.0),          # Slate-grey trousers (#454D57)
			"belt": Color(0.28, 0.16, 0.11, 1.0),           # Cognac-espresso belt
			"sneaker_midsole": Color(0.94, 0.91, 0.85, 1.0),# Warm cream midsole
			"sneaker_upper": Color(0.91, 0.87, 0.80, 1.0),  # Cream leather upper
			"sneaker_suede": Color(0.56, 0.25, 0.16, 1.0),  # Burnt rust suede overlay
			"sneaker_accent": Color(0.66, 0.32, 0.21, 1.0), # Terracotta clay accent
			"sneaker_laces": Color(0.94, 0.91, 0.85, 1.0),  # Warm cream laces
		},
	},
	{
		"id": "borrowdale_clean",
		"name": "Borrowdale Clean",
		"restore_original_textures": false,
		"accent_hex": "#2E5E44",
		"colors": {
			"overshirt": Color(0.78, 0.74, 0.68, 1.0),      # Warm stone/oatmeal overshirt (#C7BDAD)
			"buttons": Color(0.17, 0.14, 0.12, 1.0),        # Espresso horn buttons
			"tee": Color(0.13, 0.26, 0.19, 1.0),            # Forest-green tee (#214230)
			"pants": Color(0.14, 0.15, 0.17, 1.0),          # Dark charcoal trousers (#24262B)
			"belt": Color(0.14, 0.11, 0.09, 1.0),           # Dark espresso leather belt
			"sneaker_midsole": Color(0.97, 0.97, 0.97, 1.0),# Crisp white midsole
			"sneaker_upper": Color(0.95, 0.95, 0.94, 1.0),  # Crisp white leather upper
			"sneaker_suede": Color(0.89, 0.89, 0.87, 1.0),  # Soft pearl-white suede overlay
			"sneaker_accent": Color(0.84, 0.83, 0.80, 1.0), # Subtle stone-white accent
			"sneaker_laces": Color(0.98, 0.98, 0.98, 1.0),  # Crisp white laces
		},
	},
]

var _player: Node3D = null
var _current_index: int = 0
var _original_textures: Dictionary = {} # material_name -> Texture2D
var _color_tween: Tween = null

# Bottom-right toast HUD elements
var _toast_layer: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_style: StyleBoxFlat = null
var _toast_swatch: ColorRect = null
var _toast_label: Label = null
var _toast_tween: Tween = null


func _ready() -> void:
	name = "V5WardrobeSystem"
	_ensure_toast_ui()
	if _player != null:
		apply_outfit(_current_index, false, false)


## Binds the wardrobe swapper to the player Node3D and applies the initial fit cleanly.
func setup(p_player: Node3D) -> void:
	_player = p_player
	_original_textures.clear()
	_cache_original_clothing_textures()
	_ensure_toast_ui()
	apply_outfit(_current_index, false, false)


## Applies outfit by index (wrapped modulo 6). Optional smooth transition and toast flags.
func apply_outfit(index: int, smooth: bool = false, show_toast: bool = false) -> void:
	if OUTFITS.is_empty():
		return
	var wrapped: int = posmod(index, OUTFITS.size())
	_current_index = wrapped
	var outfit: Dictionary = OUTFITS[wrapped]
	var colors: Dictionary = outfit.get("colors", {})
	var restore_orig_tex: bool = bool(outfit.get("restore_original_textures", false))

	if _player != null and is_instance_valid(_player):
		_cache_original_clothing_textures()
		_apply_palette_to_player(colors, restore_orig_tex, smooth and is_inside_tree())

	var outfit_name: String = String(outfit.get("name", "Harare Olive Classic"))
	outfit_changed.emit(_current_index, outfit_name)

	if show_toast:
		_show_outfit_toast(outfit)


## Cycles forward to the next streetwear fit with smooth material blend and toast notification.
func next_outfit() -> void:
	apply_outfit(_current_index + 1, true, true)


## Cycles backward to the previous streetwear fit with smooth material blend and toast notification.
func previous_outfit() -> void:
	apply_outfit(_current_index - 1, true, true)


func get_current_outfit_index() -> int:
	return _current_index


func get_current_outfit_name() -> String:
	if _current_index >= 0 and _current_index < OUTFITS.size():
		return String(OUTFITS[_current_index].get("name", ""))
	return ""


func get_outfit_count() -> int:
	return OUTFITS.size()


func get_outfit_names() -> PackedStringArray:
	var names := PackedStringArray()
	for entry: Dictionary in OUTFITS:
		names.append(String(entry.get("name", "")))
	return names


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed:
		return
	if key_event.keycode != KEY_O:
		return
	if _player == null or not is_instance_valid(_player):
		return
	if _player.has_method("is_input_locked") and bool(_player.call("is_input_locked")):
		return

	next_outfit()
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# -----------------------------------------------------------------------------
# Material Discovery & Safe Clothing-Only Overrides
# -----------------------------------------------------------------------------
func _cache_original_clothing_textures() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	for mesh_inst: MeshInstance3D in _collect_player_meshes():
		if PROTECTED_MESH_NODES.has(mesh_inst.name):
			continue
		if mesh_inst.mesh == null:
			continue
		var surf_count: int = mesh_inst.mesh.get_surface_count()
		for surf_idx: int in range(surf_count):
			var mat_name: String = _resolve_surface_material_name(mesh_inst, surf_idx)
			if not CLOTHING_MATERIAL_SLOTS.has(mat_name) or PROTECTED_MATERIALS.has(mat_name):
				continue
			if _original_textures.has(mat_name):
				continue
			var src_mat: Material = mesh_inst.mesh.surface_get_material(surf_idx)
			if src_mat is StandardMaterial3D:
				var std_src: StandardMaterial3D = src_mat as StandardMaterial3D
				if std_src.albedo_texture != null:
					_original_textures[mat_name] = std_src.albedo_texture


func _apply_palette_to_player(colors: Dictionary, restore_orig_tex: bool, smooth: bool) -> void:
	if _color_tween != null and _color_tween.is_valid():
		_color_tween.kill()
		_color_tween = null

	var pending_tweens: Array[Dictionary] = []

	for mesh_inst: MeshInstance3D in _collect_player_meshes():
		if PROTECTED_MESH_NODES.has(mesh_inst.name):
			continue
		if mesh_inst.mesh == null:
			continue
		var surf_count: int = mesh_inst.mesh.get_surface_count()
		for surf_idx: int in range(surf_count):
			var mat_name: String = _resolve_surface_material_name(mesh_inst, surf_idx)
			if PROTECTED_MATERIALS.has(mat_name):
				continue
			if not CLOTHING_MATERIAL_SLOTS.has(mat_name):
				continue

			var slot: String = String(CLOTHING_MATERIAL_SLOTS[mat_name])
			if not colors.has(slot):
				continue

			var target_color: Color = colors[slot] as Color
			var work_mat: StandardMaterial3D = _get_or_create_override_material(mesh_inst, surf_idx, mat_name)
			if work_mat == null:
				continue

			# Keep fabric normal maps & matte streetwear calibration intact.
			work_mat.roughness = float(SLOT_ROUGHNESS.get(slot, 0.82))
			work_mat.metallic = 0.0
			work_mat.metallic_specular = 0.18
			work_mat.clearcoat_enabled = false
			work_mat.rim_enabled = false

			var had_texture: bool = work_mat.albedo_texture != null
			var orig_tex: Texture2D = _original_textures.get(mat_name, null) as Texture2D

			if restore_orig_tex and orig_tex != null:
				# Fit 0 ("Harare Olive Classic"): restore authentic baked GLB fabric textures cleanly.
				if smooth and not had_texture:
					pending_tweens.append({
						"mat": work_mat,
						"from": work_mat.albedo_color,
						"to": target_color,
						"restore_tex": orig_tex,
					})
				else:
					work_mat.albedo_texture = orig_tex
					work_mat.albedo_color = Color.WHITE
			else:
				# Clear baked olive/charcoal albedo texture so colorway is 100% true while keeping normal_texture weave.
				var start_color: Color = work_mat.albedo_color
				if had_texture:
					# Approximate starting visual color from Fit 0 so tween never flashes white.
					var base_colors: Dictionary = OUTFITS[0].get("colors", {})
					start_color = base_colors.get(slot, target_color) as Color
					work_mat.albedo_texture = null
					work_mat.albedo_color = start_color

				if smooth:
					pending_tweens.append({
						"mat": work_mat,
						"from": work_mat.albedo_color,
						"to": target_color,
						"restore_tex": null,
					})
				else:
					work_mat.albedo_color = target_color

	if smooth and not pending_tweens.is_empty():
		_color_tween = create_tween()
		_color_tween.set_parallel(true)
		_color_tween.set_trans(Tween.TRANS_CUBIC)
		_color_tween.set_ease(Tween.EASE_OUT)
		for item: Dictionary in pending_tweens:
			var mat: StandardMaterial3D = item["mat"] as StandardMaterial3D
			var to_col: Color = item["to"] as Color
			_color_tween.tween_property(mat, "albedo_color", to_col, COLOR_TRANSITION_DURATION)
		_color_tween.chain().tween_callback(func() -> void:
			for item: Dictionary in pending_tweens:
				var restore_tex: Texture2D = item["restore_tex"] as Texture2D
				if restore_tex != null:
					var mat: StandardMaterial3D = item["mat"] as StandardMaterial3D
					if is_instance_valid(mat):
						mat.albedo_texture = restore_tex
						mat.albedo_color = Color.WHITE
		)


func _collect_player_meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if _player == null or not is_instance_valid(_player):
		return result
	if _player is MeshInstance3D:
		result.append(_player as MeshInstance3D)
	for child: Node in _player.find_children("*", "MeshInstance3D", true, false):
		if child is MeshInstance3D:
			result.append(child as MeshInstance3D)
	return result


func _resolve_surface_material_name(mesh_inst: MeshInstance3D, surf_idx: int) -> String:
	var override_mat: Material = mesh_inst.get_surface_override_material(surf_idx)
	if override_mat != null and not override_mat.resource_name.is_empty():
		return override_mat.resource_name
	if mesh_inst.mesh != null:
		var base_mat: Material = mesh_inst.mesh.surface_get_material(surf_idx)
		if base_mat != null and not base_mat.resource_name.is_empty():
			return base_mat.resource_name
	return ""


func _get_or_create_override_material(mesh_inst: MeshInstance3D, surf_idx: int, mat_name: String) -> StandardMaterial3D:
	var existing: Material = mesh_inst.get_surface_override_material(surf_idx)
	if existing is StandardMaterial3D and existing.has_meta("v5_wardrobe_owned"):
		return existing as StandardMaterial3D

	var base_source: Material = existing
	if base_source == null and mesh_inst.mesh != null:
		base_source = mesh_inst.mesh.surface_get_material(surf_idx)

	var dup: StandardMaterial3D = null
	if base_source is StandardMaterial3D:
		dup = (base_source as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		dup = StandardMaterial3D.new()

	dup.resource_name = mat_name
	dup.set_meta("v5_wardrobe_owned", true)
	mesh_inst.set_surface_override_material(surf_idx, dup)
	return dup


# -----------------------------------------------------------------------------
# Sleek 2.5-Second Bottom-Right Toast UI
# -----------------------------------------------------------------------------
func _ensure_toast_ui() -> void:
	if _toast_layer != null and is_instance_valid(_toast_layer):
		return

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "WardrobeToastLayer"
	_toast_layer.layer = 95
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "WardrobeToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_right = -24.0
	_toast_panel.offset_bottom = -28.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_panel.visible = false

	_toast_style = StyleBoxFlat.new()
	_toast_style.bg_color = Color(0.07, 0.08, 0.10, 0.88)
	_toast_style.border_color = Color(0.85, 0.78, 0.62, 0.75)
	_toast_style.set_border_width_all(1)
	_toast_style.border_width_left = 3
	_toast_style.set_corner_radius_all(8)
	_toast_style.content_margin_left = 14.0
	_toast_style.content_margin_right = 16.0
	_toast_style.content_margin_top = 10.0
	_toast_style.content_margin_bottom = 10.0
	_toast_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	_toast_style.shadow_size = 8
	_toast_style.shadow_offset = Vector2(0.0, 3.0)
	_toast_panel.add_theme_stylebox_override("panel", _toast_style)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	_toast_panel.add_child(hbox)

	_toast_swatch = ColorRect.new()
	_toast_swatch.name = "OutfitSwatch"
	_toast_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_swatch.custom_minimum_size = Vector2(10.0, 18.0)
	_toast_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_swatch.color = Color("#5C6B4B")
	hbox.add_child(_toast_swatch)

	_toast_label = Label.new()
	_toast_label.name = "OutfitToastLabel"
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.text = "Outfit: Harare Olive Classic  [O] Next Fit"
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.95, 1.0))
	hbox.add_child(_toast_label)

	_toast_layer.add_child(_toast_panel)


func _show_outfit_toast(outfit: Dictionary) -> void:
	_ensure_toast_ui()
	if _toast_panel == null or _toast_label == null:
		return

	var outfit_name: String = String(outfit.get("name", "Harare Olive Classic"))
	var accent_col: Color = Color(String(outfit.get("accent_hex", "#5C6B4B")))
	_toast_label.text = "Outfit: %s  [O] Next Fit" % outfit_name
	if _toast_swatch != null:
		_toast_swatch.color = accent_col
	if _toast_style != null:
		_toast_style.border_color = accent_col.lightened(0.18)

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
		_toast_tween = null

	_toast_panel.visible = true
	if not is_inside_tree():
		_toast_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return

	var hold_duration: float = maxf(0.1, TOAST_TOTAL_DURATION - TOAST_FADE_IN - TOAST_FADE_OUT)
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, TOAST_FADE_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(hold_duration)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, TOAST_FADE_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void:
		if _toast_panel != null and is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)
