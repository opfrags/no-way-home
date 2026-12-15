extends RefCounted
class_name HarareInteriorRegistry
## =============================================================================
## No Way Home — HarareInteriorRegistry (MAP-10)
## -----------------------------------------------------------------------------
## Maps Harare landmark and shop archetypes across all 20 districts to interior
## visual palettes, lighting temperatures, and prop presets for `InteriorZone`.
## =============================================================================

const ARCHETYPES := {
	"cbd_office": {
		"floor_color": Color(0.32, 0.34, 0.36),
		"wall_color": Color(0.84, 0.84, 0.82),
		"light_color": Color(0.95, 0.97, 1.0),
		"light_energy": 2.4,
		"prop_set": "office_lobby",
	},
	"mall_retail": {
		"floor_color": Color(0.68, 0.64, 0.58),
		"wall_color": Color(0.90, 0.88, 0.84),
		"light_color": Color(1.0, 0.96, 0.88),
		"light_energy": 2.6,
		"prop_set": "retail_counter",
	},
	"market_stall": {
		"floor_color": Color(0.42, 0.39, 0.36),
		"wall_color": Color(0.66, 0.60, 0.52),
		"light_color": Color(1.0, 0.86, 0.62),
		"light_energy": 1.8,
		"prop_set": "market_crates",
	},
	"suburban_safehouse": {
		"floor_color": Color(0.48, 0.36, 0.24),
		"wall_color": Color(0.88, 0.84, 0.76),
		"light_color": Color(1.0, 0.90, 0.72),
		"light_energy": 1.9,
		"prop_set": "safehouse_living",
	},
	"industrial_warehouse": {
		"floor_color": Color(0.34, 0.34, 0.35),
		"wall_color": Color(0.50, 0.52, 0.54),
		"light_color": Color(0.92, 0.95, 1.0),
		"light_energy": 2.0,
		"prop_set": "warehouse_racks",
	},
}

static func resolve_archetype(landmark_name: String) -> String:
	var lower := landmark_name.to_lower()
	if lower.contains("bank") or lower.contains("parliament") or lower.contains("town house") or lower.contains("office"):
		return "cbd_office"
	if lower.contains("musika") or lower.contains("market") or lower.contains("rank") or lower.contains("siyaso"):
		return "market_stall"
	if lower.contains("estate") or lower.contains("residence") or lower.contains("villa") or lower.contains("hotel"):
		return "suburban_safehouse"
	if lower.contains("factory") or lower.contains("silo") or lower.contains("industrial") or lower.contains("depot") or lower.contains("terminus"):
		return "industrial_warehouse"
	return "mall_retail"

static func get_preset(landmark_name: String) -> Dictionary:
	var key := resolve_archetype(landmark_name)
	var preset: Dictionary = ARCHETYPES.get(key, ARCHETYPES["mall_retail"]).duplicate(true)
	preset["archetype"] = key
	return preset
