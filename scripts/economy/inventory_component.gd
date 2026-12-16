extends Node
class_name InventoryComponent
## =============================================================================
## No Way Home — InventoryComponent (SYS-07)
## Per-character inventory for Munashe, Tariro, and Gary supporting weapons,
## ammo, medkits, mission items, tactical gear, and keycard/key checks matching
## LockedDoorway.can_interact().
## =============================================================================

signal item_added(category: String, item_id: String, quantity: int)
signal item_removed(category: String, item_id: String, quantity: int)
signal weapon_equipped(weapon_id: String)
signal medkit_used(character_id: String, heal_amount: float)

@export var character_id: String = "munashe"
@export var max_medkits: int = 5

var weapons: Array[String] = []
var equipped_weapon: String = ""
var ammo: Dictionary = {}
var medkits: int = 1
var mission_items: Dictionary = {}
var gear: Dictionary = {}
var keys: PackedStringArray = PackedStringArray()

func has_key(key_id: String) -> bool:
	if key_id.is_empty():
		return false
	if keys.has(key_id):
		return true
	if int(mission_items.get(key_id, 0)) > 0:
		return true
	if int(gear.get(key_id, 0)) > 0:
		return true
	return false

func add_key(key_id: String) -> void:
	if key_id.is_empty():
		return
	if not keys.has(key_id):
		keys.append(key_id)
		item_added.emit("key", key_id, 1)

func remove_key(key_id: String) -> bool:
	var idx := keys.find(key_id)
	if idx == -1:
		return false
	keys.remove_at(idx)
	item_removed.emit("key", key_id, 1)
	return true

func add_weapon(weapon_id: String, auto_equip: bool = false) -> void:
	if weapon_id.is_empty():
		return
	if not weapons.has(weapon_id):
		weapons.append(weapon_id)
		item_added.emit("weapon", weapon_id, 1)
	if auto_equip or equipped_weapon.is_empty():
		equip_weapon(weapon_id)

func has_weapon(weapon_id: String) -> bool:
	return weapons.has(weapon_id)

func equip_weapon(weapon_id: String) -> bool:
	if not weapons.has(weapon_id):
		return false
	equipped_weapon = weapon_id
	weapon_equipped.emit(weapon_id)
	return true

func add_ammo(ammo_type: String, amount: int) -> void:
	if ammo_type.is_empty() or amount <= 0:
		return
	ammo[ammo_type] = int(ammo.get(ammo_type, 0)) + amount
	item_added.emit("ammo", ammo_type, amount)

func get_ammo(ammo_type: String) -> int:
	return int(ammo.get(ammo_type, 0))

func consume_ammo(ammo_type: String, amount: int) -> int:
	if ammo_type.is_empty() or amount <= 0:
		return 0
	var current := int(ammo.get(ammo_type, 0))
	var taken := mini(current, amount)
	if taken <= 0:
		return 0
	ammo[ammo_type] = current - taken
	item_removed.emit("ammo", ammo_type, taken)
	return taken

func add_medkit(count: int = 1) -> int:
	if count <= 0:
		return 0
	var space := maxi(0, max_medkits - medkits)
	var added := mini(space, count)
	if added > 0:
		medkits += added
		item_added.emit("medkit", "first_aid_kit", added)
	return added

func use_medkit(health_component: Node = null, heal_amount: float = 40.0) -> bool:
	if medkits <= 0:
		return false
	medkits -= 1
	if health_component != null and health_component.has_method("heal"):
		health_component.heal(heal_amount)
	item_removed.emit("medkit", "first_aid_kit", 1)
	medkit_used.emit(character_id, heal_amount)
	return true

func add_mission_item(item_id: String, quantity: int = 1) -> void:
	if item_id.is_empty() or quantity <= 0:
		return
	mission_items[item_id] = int(mission_items.get(item_id, 0)) + quantity
	item_added.emit("mission_item", item_id, quantity)

func remove_mission_item(item_id: String, quantity: int = 1) -> bool:
	var current := int(mission_items.get(item_id, 0))
	if quantity <= 0 or current < quantity:
		return false
	var remaining := current - quantity
	if remaining <= 0:
		mission_items.erase(item_id)
	else:
		mission_items[item_id] = remaining
	item_removed.emit("mission_item", item_id, quantity)
	return true

func has_mission_item(item_id: String, min_quantity: int = 1) -> bool:
	return int(mission_items.get(item_id, 0)) >= min_quantity

func add_gear(item_id: String, quantity: int = 1) -> void:
	if item_id.is_empty() or quantity <= 0:
		return
	gear[item_id] = int(gear.get(item_id, 0)) + quantity
	item_added.emit("gear", item_id, quantity)

func has_gear(item_id: String) -> bool:
	return int(gear.get(item_id, 0)) > 0

func add_item_from_catalog(item_def: Dictionary, quantity: int = 1) -> void:
	var item_id := str(item_def.get("id", ""))
	var category := str(item_def.get("category", "mission_item"))
	if item_id.is_empty() or quantity <= 0:
		return
	match category:
		"weapon":
			add_weapon(item_id, false)
			var ammo_type := str(item_def.get("ammo_type", ""))
			var starting_ammo := int(item_def.get("mag_size", 0))
			if not ammo_type.is_empty() and starting_ammo > 0:
				add_ammo(ammo_type, starting_ammo * quantity)
		"ammo":
			var ammo_type := str(item_def.get("ammo_type", item_id))
			var per_pack := int(item_def.get("ammo_amount", 15))
			add_ammo(ammo_type, per_pack * quantity)
		"medkit":
			add_medkit(quantity)
		"key":
			var key_id := str(item_def.get("key_id", item_id))
			add_key(key_id)
			if key_id != item_id:
				add_key(item_id)
		"gear":
			add_gear(item_id, quantity)
		_:
			add_mission_item(item_id, quantity)

func to_save_dict() -> Dictionary:
	return {
		"character_id": character_id,
		"weapons": weapons.duplicate(),
		"equipped_weapon": equipped_weapon,
		"ammo": ammo.duplicate(true),
		"medkits": medkits,
		"mission_items": mission_items.duplicate(true),
		"gear": gear.duplicate(true),
		"keys": Array(keys)
	}

func from_save_dict(data: Dictionary) -> void:
	if data.has("character_id"):
		character_id = str(data["character_id"])
	weapons.clear()
	for w in data.get("weapons", []):
		weapons.append(str(w))
	equipped_weapon = str(data.get("equipped_weapon", ""))
	ammo = {}
	var raw_ammo = data.get("ammo", {})
	if typeof(raw_ammo) == TYPE_DICTIONARY:
		for k in raw_ammo.keys():
			ammo[str(k)] = int(raw_ammo[k])
	medkits = clampi(int(data.get("medkits", 0)), 0, max_medkits)
	mission_items = {}
	var raw_mission = data.get("mission_items", {})
	if typeof(raw_mission) == TYPE_DICTIONARY:
		for k in raw_mission.keys():
			mission_items[str(k)] = int(raw_mission[k])
	gear = {}
	var raw_gear = data.get("gear", {})
	if typeof(raw_gear) == TYPE_DICTIONARY:
		for k in raw_gear.keys():
			gear[str(k)] = int(raw_gear[k])
	keys = PackedStringArray()
	for key_val in data.get("keys", []):
		keys.append(str(key_val))
