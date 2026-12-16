extends Node
class_name HarareEconomyManager
## =============================================================================
## No Way Home — HarareEconomyManager (SYS-07)
## Manages crew USD cash balance, Mbare Musika fence payouts, gear/shop
## purchases, and safehouse stash deposits across Harare, Zimbabwe.
## =============================================================================

signal balance_changed(new_cash_usd: int, new_stash_usd: int)
signal transaction_completed(tx_type: String, amount_usd: int, item_or_source: String, success: bool)

const DEFAULT_CATALOG_PATH := "res://data/economy/harare_items_catalog.json"
const DEFAULT_FENCE_CUT := 0.20

@export var starting_cash_usd: int = 350
@export var starting_stash_usd: int = 0

var cash_usd: int = 350
var safehouse_stash_usd: int = 0
var items_catalog: Dictionary = {}
var transaction_log: Array[Dictionary] = []

func _ready() -> void:
	cash_usd = maxi(0, starting_cash_usd)
	safehouse_stash_usd = maxi(0, starting_stash_usd)
	if FileAccess.file_exists(DEFAULT_CATALOG_PATH):
		load_catalog(DEFAULT_CATALOG_PATH)

func load_catalog(json_path: String = DEFAULT_CATALOG_PATH) -> int:
	if not FileAccess.file_exists(json_path):
		return 0
	var raw := FileAccess.get_file_as_string(json_path)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("items"):
		return 0
	items_catalog.clear()
	for entry in parsed["items"]:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			items_catalog[str(entry["id"])] = entry
	return items_catalog.size()

func get_item_definition(item_id: String) -> Dictionary:
	return items_catalog.get(item_id, {})

func get_total_wealth_usd() -> int:
	return cash_usd + safehouse_stash_usd

func add_cash(amount_usd: int, source: String = "mission_payout") -> bool:
	if amount_usd <= 0:
		transaction_completed.emit("payout", 0, source, false)
		return false
	cash_usd += amount_usd
	_record_transaction("payout", amount_usd, source, true)
	balance_changed.emit(cash_usd, safehouse_stash_usd)
	transaction_completed.emit("payout", amount_usd, source, true)
	return true

func receive_mbare_fence_payout(item_id: String, quantity: int = 1, custom_unit_value: int = -1, fence_cut: float = DEFAULT_FENCE_CUT) -> int:
	if quantity <= 0:
		transaction_completed.emit("mbare_fence_payout", 0, item_id, false)
		return 0
	var unit_value := custom_unit_value
	if unit_value < 0:
		var item_def := get_item_definition(item_id)
		unit_value = int(item_def.get("fence_value_usd", int(item_def.get("price_usd", 0) * 0.6)))
	if unit_value <= 0:
		transaction_completed.emit("mbare_fence_payout", 0, item_id, false)
		return 0
	var clamped_cut := clampf(fence_cut, 0.0, 0.95)
	var gross := unit_value * quantity
	var net_payout := maxi(1, int(round(float(gross) * (1.0 - clamped_cut))))
	cash_usd += net_payout
	_record_transaction("mbare_fence_payout", net_payout, item_id, true)
	balance_changed.emit(cash_usd, safehouse_stash_usd)
	transaction_completed.emit("mbare_fence_payout", net_payout, item_id, true)
	return net_payout

func purchase_item(item_id: String, inventory: InventoryComponent = null, quantity: int = 1, custom_unit_price: int = -1) -> bool:
	if quantity <= 0:
		transaction_completed.emit("shop_purchase", 0, item_id, false)
		return false
	var item_def := get_item_definition(item_id)
	var unit_price := custom_unit_price if custom_unit_price >= 0 else int(item_def.get("price_usd", -1))
	if unit_price < 0:
		transaction_completed.emit("shop_purchase", 0, item_id, false)
		return false
	var total_cost := unit_price * quantity
	if cash_usd < total_cost:
		_record_transaction("shop_purchase", total_cost, item_id, false)
		transaction_completed.emit("shop_purchase", total_cost, item_id, false)
		return false
	cash_usd -= total_cost
	if inventory != null:
		if not item_def.is_empty():
			inventory.add_item_from_catalog(item_def, quantity)
		else:
			inventory.add_mission_item(item_id, quantity)
	_record_transaction("shop_purchase", -total_cost, item_id, true)
	balance_changed.emit(cash_usd, safehouse_stash_usd)
	transaction_completed.emit("shop_purchase", total_cost, item_id, true)
	return true

func deposit_to_safehouse_stash(amount_usd: int, safehouse_id: String = "ridgeway_north") -> bool:
	if amount_usd <= 0 or cash_usd < amount_usd:
		_record_transaction("safehouse_deposit", amount_usd, safehouse_id, false)
		transaction_completed.emit("safehouse_deposit", amount_usd, safehouse_id, false)
		return false
	cash_usd -= amount_usd
	safehouse_stash_usd += amount_usd
	_record_transaction("safehouse_deposit", amount_usd, safehouse_id, true)
	balance_changed.emit(cash_usd, safehouse_stash_usd)
	transaction_completed.emit("safehouse_deposit", amount_usd, safehouse_id, true)
	return true

func withdraw_from_safehouse_stash(amount_usd: int, safehouse_id: String = "ridgeway_north") -> bool:
	if amount_usd <= 0 or safehouse_stash_usd < amount_usd:
		_record_transaction("safehouse_withdrawal", amount_usd, safehouse_id, false)
		transaction_completed.emit("safehouse_withdrawal", amount_usd, safehouse_id, false)
		return false
	safehouse_stash_usd -= amount_usd
	cash_usd += amount_usd
	_record_transaction("safehouse_withdrawal", amount_usd, safehouse_id, true)
	balance_changed.emit(cash_usd, safehouse_stash_usd)
	transaction_completed.emit("safehouse_withdrawal", amount_usd, safehouse_id, true)
	return true

func to_save_dict() -> Dictionary:
	return {
		"currency": "USD",
		"cash_usd": cash_usd,
		"safehouse_stash_usd": safehouse_stash_usd
	}

func from_save_dict(data: Dictionary) -> void:
	cash_usd = maxi(0, int(data.get("cash_usd", starting_cash_usd)))
	safehouse_stash_usd = maxi(0, int(data.get("safehouse_stash_usd", 0)))
	balance_changed.emit(cash_usd, safehouse_stash_usd)

func _record_transaction(tx_type: String, amount_usd: int, item_or_source: String, success: bool) -> void:
	transaction_log.append({
		"timestamp_unix": int(Time.get_unix_time_from_system()),
		"type": tx_type,
		"amount_usd": amount_usd,
		"item_or_source": item_or_source,
		"success": success,
		"cash_after_usd": cash_usd,
		"stash_after_usd": safehouse_stash_usd
	})
