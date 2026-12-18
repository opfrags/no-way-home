class_name ZimTokFeedController
extends Node
## =============================================================================
## No Way Home — SYS-01: Live ZimTok Viral Skit Feed Controller
## -----------------------------------------------------------------------------
## Drives the Harare smartphone's in-game ZimTok viral video feed:
##   - Loads authentic Harare ambient & reactive skits from
##     res://data/ui/sys01_zimtok_skits.json.
##   - Reacts dynamically to completed missions, Harare street events,
##     SYS-02 ZESA blackouts / diesel sabotage, and SYS-03 Shadow Heat
##     escalations (Viper's Sweep, Citywide Blackout).
##   - Tracks likes, shares, unread count, trending Harare hashtags, and
##     offline-cache mode while the phone is in Air-Gap Mode.
## =============================================================================

signal feed_updated(total_count: int)
signal skit_posted(skit: Dictionary)
signal skit_liked(skit_id: String, new_likes: int)
signal skit_shared(skit_id: String, new_shares: int)
signal viral_spike(skit_id: String, district_id: String)

const DEFAULT_SKITS_JSON_PATH: String = "res://data/ui/sys01_zimtok_skits.json"
const MAX_FEED_ITEMS: int = 32

@export var skits_json_path: String = DEFAULT_SKITS_JSON_PATH
@export var auto_load_on_ready: bool = true

var active_feed: Array[Dictionary] = []
var reactive_catalog: Array[Dictionary] = []
var liked_skit_ids: Dictionary = {}
var shared_skit_ids: Dictionary = {}
var current_index: int = 0
var unread_count: int = 0
var network_offline: bool = false

var _dynamic_seq: int = 1
var _posted_reactive_keys: Dictionary = {}


func _ready() -> void:
	add_to_group("zimtok_feed_controller")
	if auto_load_on_ready:
		load_skits_from_json(skits_json_path)


func load_skits_from_json(json_path: String = DEFAULT_SKITS_JSON_PATH) -> int:
	active_feed.clear()
	reactive_catalog.clear()
	current_index = 0
	unread_count = 0

	if not FileAccess.file_exists(json_path):
		_seed_fallback_skits()
		feed_updated.emit(active_feed.size())
		return active_feed.size()

	var raw_text: String = FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		_seed_fallback_skits()
		feed_updated.emit(active_feed.size())
		return active_feed.size()

	var root_dict: Dictionary = parsed as Dictionary
	var ambient_raw: Variant = root_dict.get("ambient_skits", [])
	if ambient_raw is Array:
		for item: Variant in (ambient_raw as Array):
			if item is Dictionary:
				active_feed.append((item as Dictionary).duplicate(true))

	var reactive_raw: Variant = root_dict.get("reactive_skits", [])
	if reactive_raw is Array:
		for item: Variant in (reactive_raw as Array):
			if item is Dictionary:
				reactive_catalog.append((item as Dictionary).duplicate(true))

	if active_feed.is_empty():
		_seed_fallback_skits()

	feed_updated.emit(active_feed.size())
	return active_feed.size()


func _seed_fallback_skits() -> void:
	active_feed.append({
		"id": "zt_fallback_001",
		"handle": "@kombihwindizw",
		"creator_name": "Tafadzwa on Fourth St",
		"district": "cbd_core",
		"caption": "Fourth Street kombi rank moving fast before ZESA cuts the CBD feeder!",
		"transcript": "Pindai mudhara! Seat iripo kumashure!",
		"hashtags": ["#Harare", "#FourthStreet", "#ZimTok"],
		"likes": 12400,
		"comments": 510,
		"shares": 1820,
		"duration_s": 18,
		"trigger_type": "ambient",
		"trigger_key": "ambient",
		"viral_score": 80,
	})


func set_network_offline(offline: bool) -> void:
	network_offline = offline


func get_feed_count() -> int:
	return active_feed.size()


func get_current_skit() -> Dictionary:
	if active_feed.is_empty():
		return {}
	current_index = clampi(current_index, 0, active_feed.size() - 1)
	return active_feed[current_index]


func next_skit() -> Dictionary:
	if active_feed.is_empty():
		return {}
	current_index = (current_index + 1) % active_feed.size()
	unread_count = maxi(0, unread_count - 1)
	return active_feed[current_index]


func prev_skit() -> Dictionary:
	if active_feed.is_empty():
		return {}
	current_index = (current_index - 1 + active_feed.size()) % active_feed.size()
	return active_feed[current_index]


func mark_all_viewed() -> void:
	unread_count = 0


func like_skit(skit_id: String) -> int:
	if network_offline:
		return -1
	for skit: Dictionary in active_feed:
		if str(skit.get("id", "")) == skit_id:
			var current_likes: int = int(skit.get("likes", 0))
			if liked_skit_ids.has(skit_id):
				liked_skit_ids.erase(skit_id)
				current_likes = maxi(0, current_likes - 1)
			else:
				liked_skit_ids[skit_id] = true
				current_likes += 1
			skit["likes"] = current_likes
			skit_liked.emit(skit_id, current_likes)
			feed_updated.emit(active_feed.size())
			return current_likes
	return -1


func share_skit(skit_id: String) -> int:
	if network_offline:
		return -1
	for skit: Dictionary in active_feed:
		if str(skit.get("id", "")) == skit_id:
			var current_shares: int = int(skit.get("shares", 0)) + 1
			skit["shares"] = current_shares
			shared_skit_ids[skit_id] = true
			skit_shared.emit(skit_id, current_shares)
			feed_updated.emit(active_feed.size())
			return current_shares
	return -1


func filter_by_district(district_id: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for skit: Dictionary in active_feed:
		if str(skit.get("district", "")) == district_id:
			results.append(skit)
	return results


func get_trending_hashtags(max_tags: int = 5) -> Array[Dictionary]:
	var counts: Dictionary = {}
	for skit: Dictionary in active_feed:
		var tags_raw: Variant = skit.get("hashtags", [])
		if tags_raw is Array:
			for t: Variant in (tags_raw as Array):
				var tag: String = str(t)
				counts[tag] = int(counts.get(tag, 0)) + 1

	var entries: Array[Dictionary] = []
	for tag_key: Variant in counts.keys():
		var tag_str: String = str(tag_key)
		entries.append({"tag": tag_str, "count": int(counts[tag_str])})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a.get("count", 0))
		var cb: int = int(b.get("count", 0))
		if ca == cb:
			return str(a.get("tag", "")) < str(b.get("tag", ""))
		return ca > cb
	)

	var limit: int = mini(max_tags, entries.size())
	var out: Array[Dictionary] = []
	for i: int in range(limit):
		out.append(entries[i])
	return out


func get_feed_snapshot() -> Dictionary:
	return {
		"total_count": active_feed.size(),
		"unread_count": unread_count,
		"current_index": current_index,
		"network_offline": network_offline,
		"trending_hashtags": get_trending_hashtags(5),
		"top_skit": get_current_skit().duplicate(true),
	}


# -----------------------------------------------------------------------------
# Reactive triggers (missions, Harare street events, ZESA, Shadow Heat)
# -----------------------------------------------------------------------------

func on_mission_completed(mission_id: String, district_id: String = "cbd_core") -> Dictionary:
	var matched: Dictionary = _find_reactive_skit("mission_completed", mission_id)
	if not matched.is_empty():
		var copy: Dictionary = matched.duplicate(true)
		if district_id != "":
			copy["district"] = district_id
		return _push_live_skit(copy, "mission:" + mission_id)

	var synthesized: Dictionary = {
		"id": "zt_dyn_%03d" % _dynamic_seq,
		"handle": "@harare_street_buzz",
		"creator_name": "Harare Live Cam",
		"district": district_id,
		"caption": "Word around %s — something big just went down (%s)! 🔥👀" % [_format_district(district_id), mission_id],
		"transcript": "Everyone on the street is talking! Whole corner went quiet then blew up on ZimTok.",
		"hashtags": ["#Harare", "#" + _format_district_tag(district_id), "#ZimTok"],
		"likes": 24500,
		"comments": 1420,
		"shares": 5100,
		"duration_s": 21,
		"trigger_type": "mission_completed",
		"trigger_key": mission_id,
		"viral_score": 92,
	}
	_dynamic_seq += 1
	return _push_live_skit(synthesized, "mission:" + mission_id)


func on_street_event(event_type: String, district_id: String = "cbd_core", detail: String = "") -> Dictionary:
	var matched: Dictionary = _find_reactive_skit("street_event", event_type)
	if not matched.is_empty():
		var copy: Dictionary = matched.duplicate(true)
		copy["district"] = district_id
		if detail != "":
			copy["caption"] = str(copy.get("caption", "")) + " — " + detail
		return _push_live_skit(copy, "event:" + event_type + ":" + district_id)

	var headline: String = detail if detail != "" else ("Wild scene in %s right now (%s)!" % [_format_district(district_id), event_type])
	var synthesized: Dictionary = {
		"id": "zt_dyn_%03d" % _dynamic_seq,
		"handle": "@harare_witness_zw",
		"creator_name": "Street Lens Harare",
		"district": district_id,
		"caption": headline,
		"transcript": "Only in Harare! Caught this live on my Tecno before the crowd scattered.",
		"hashtags": ["#Harare", "#" + _format_district_tag(district_id), "#ZimTok"],
		"likes": 18900,
		"comments": 930,
		"shares": 3450,
		"duration_s": 17,
		"trigger_type": "street_event",
		"trigger_key": event_type,
		"viral_score": 88,
	}
	_dynamic_seq += 1
	return _push_live_skit(synthesized, "event:" + event_type + ":" + str(_dynamic_seq))


func on_zesa_blackout_started(district_id: String, duration_s: float, reason: String = "schedule") -> Dictionary:
	var key: String = "diesel_sabotage" if reason.contains("diesel") or reason.contains("sabotage") else "zesa_blackout"
	var trigger_kind: String = "street_event" if key == "diesel_sabotage" else "zesa_blackout"
	var matched: Dictionary = _find_reactive_skit(trigger_kind, key)
	var entry: Dictionary = matched.duplicate(true) if not matched.is_empty() else {
		"id": "zt_zesa_%03d" % _dynamic_seq,
		"handle": "@zesa_watch_harare",
		"creator_name": "Harare Grid Memes",
		"district": district_id,
		"caption": "ZESA feeder dropped in %s (%.0fs)! Counting 12 seconds for gensets ⚡" % [_format_district(district_id), duration_s],
		"transcript": "Lights out across the block — grab your powerbank!",
		"hashtags": ["#ZESA", "#Harare", "#LoadShedding", "#ZimTok"],
		"likes": 31200,
		"comments": 1840,
		"shares": 6700,
		"duration_s": 20,
		"trigger_type": "zesa_blackout",
		"trigger_key": key,
		"viral_score": 94,
	}
	_dynamic_seq += 1
	entry["district"] = district_id
	entry["id"] = "%s_%d" % [str(entry.get("id", "zt_zesa")), _dynamic_seq]
	return _push_live_skit(entry, "")


func on_shadow_heat_tier_changed(_previous_tier: int, new_tier: int, _reason: String = "") -> Dictionary:
	if new_tier < 3:
		return {}
	var key: String = "CITYWIDE_BLACKOUT" if new_tier >= 4 else "VIPERS_SWEEP"
	var matched: Dictionary = _find_reactive_skit("shadow_heat", key)
	if matched.is_empty():
		return {}
	var copy: Dictionary = matched.duplicate(true)
	_dynamic_seq += 1
	copy["id"] = "%s_%d" % [str(copy.get("id", "zt_heat")), _dynamic_seq]
	return _push_live_skit(copy, "")


func _find_reactive_skit(trigger_type: String, trigger_key: String) -> Dictionary:
	for skit: Dictionary in reactive_catalog:
		if str(skit.get("trigger_type", "")) == trigger_type and str(skit.get("trigger_key", "")) == trigger_key:
			return skit
	return {}


func _push_live_skit(skit: Dictionary, dedupe_key: String) -> Dictionary:
	if dedupe_key != "" and _posted_reactive_keys.has(dedupe_key):
		return {}
	if dedupe_key != "":
		_posted_reactive_keys[dedupe_key] = true

	active_feed.push_front(skit)
	while active_feed.size() > MAX_FEED_ITEMS:
		active_feed.pop_back()

	current_index = 0
	unread_count += 1
	skit_posted.emit(skit)
	if int(skit.get("viral_score", 0)) >= 90:
		viral_spike.emit(str(skit.get("id", "")), str(skit.get("district", "cbd_core")))
	feed_updated.emit(active_feed.size())
	return skit


func _format_district(district_id: String) -> String:
	match district_id:
		"cbd_core":
			return "Harare CBD"
		"avenues":
			return "The Avenues"
		"mbare":
			return "Mbare Musika"
		"industrial_west":
			return "Workington"
		"highlands":
			return "Highlands"
		"borrowdale":
			return "Borrowdale"
		"mount_pleasant":
			return "Mount Pleasant"
	return district_id.replace("_", " ").capitalize()


func _format_district_tag(district_id: String) -> String:
	return _format_district(district_id).replace(" ", "")
