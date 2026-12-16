extends Node
class_name FactionReputationManager
## SYS-19: Harare underworld faction standing (-100..+100) & perk thresholds.

signal reputation_changed(faction_id: String, new_value: int, tier: String)

var standings: Dictionary = {
	"mbare_syndicate": 10,
	"cbd_fixers": 0,
	"borrowdale_brokers": -5,
	"zrp_internal": 0,
}

func adjust_reputation(faction_id: String, delta: int) -> int:
	var cur := int(standings.get(faction_id, 0))
	var nxt := clampi(cur + delta, -100, 100)
	standings[faction_id] = nxt
	reputation_changed.emit(faction_id, nxt, get_tier(faction_id))
	return nxt

func get_tier(faction_id: String) -> String:
	var val := int(standings.get(faction_id, 0))
	if val >= 60: return "ALLIED"
	if val >= 20: return "TRUSTED"
	if val <= -50: return "HOSTILE"
	if val <= -20: return "SUSPICIOUS"
	return "NEUTRAL"
