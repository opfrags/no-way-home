extends Node3D
## =============================================================================
## No Way Home — ZoneRoot (one per Harare district, Phase 1)
## -----------------------------------------------------------------------------
## Drop this script on a Node3D, point `data_file` at data/osm/<zone>.json and
## the district builds itself at true Harare coordinates through HarareGeo.
## Zone agents only author this tiny scene plus their enterable-building list —
## never a giant mesh file — so parallel agents cannot collide.
##
## Required node hierarchy:
##   CbdCore (Node3D, THIS SCRIPT)      # children are generated at runtime
##
## Exported parameters:
##   data_file        — res://data/osm/<zone>.json (ODbL, see data/osm/README.md)
##   zone_display_name— shown in the HUD / debug tools
##   chunk_size       — streaming cell size in metres (keep 200 across zones)
##   stream_distance  — visibility_range_end for cells
##   enterable_names  — OSM building names to make walk-in/walk-out
##   interior_scene   — room used for those interiors until bespoke ones land
##   build_on_ready   — false in tests that want to build manually
##
## Extension notes for other agents:
##   Add finished frontages as normal child scenes; they win over the massing
##   because they are drawn after it. Delete the massing for that block by
##   filtering names in a subclass of build_zone().
## =============================================================================

class_name ZoneRoot

signal zone_built(stats: Dictionary)

@export_file("*.json") var data_file: String = ""
@export var zone_display_name: String = ""
@export var chunk_size: float = 200.0
@export var stream_distance: float = 900.0
@export var enterable_names: PackedStringArray = PackedStringArray()
@export var interior_scene: PackedScene
@export var build_on_ready: bool = true

var stats: Dictionary = {}
var doorways: Array = []


func _ready() -> void:
	if build_on_ready:
		build_zone()


func build_zone() -> Dictionary:
	if data_file == "" or not FileAccess.file_exists(data_file):
		push_warning("ZoneRoot %s: missing OSM data file '%s'" % [name, data_file])
		stats = {"roads": 0, "buildings": 0, "cells": 0}
		zone_built.emit(stats)
		return stats
	var text: String = FileAccess.get_file_as_string(data_file)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("ZoneRoot %s: could not parse '%s'" % [name, data_file])
		stats = {"roads": 0, "buildings": 0, "cells": 0}
		zone_built.emit(stats)
		return stats
	var data: Dictionary = parsed as Dictionary
	stats = ZoneBuilder.build_into(self, data, {
		"chunk_size": chunk_size,
		"stream_distance": stream_distance,
	})
	doorways = ZoneBuilder.attach_doorways(self, enterable_names, interior_scene)
	stats["doorways"] = doorways.size()
	zone_built.emit(stats)
	print("[zone] %s: %d roads, %d buildings, %d cells, %d enterable" % [
		zone_display_name if zone_display_name != "" else name,
		int(stats.get("roads", 0)), int(stats.get("buildings", 0)),
		int(stats.get("cells", 0)), doorways.size()])
	return stats


## Every building footprint in this zone, for signage / mission placement.
func get_building_index() -> Array:
	return get_meta("building_index", [])
