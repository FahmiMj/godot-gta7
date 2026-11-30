extends Node
## The player's satchel: twelve slots, and identical items stack in one slot.
## Autoloaded as "Inventory" so the chest, the HUD and the bag all share it.

signal changed

const CAPACITY: int = 12

const ITEMS: Dictionary = {
	&"potion_1": {
		"name": "Swiftwater Draught",
		"icon": preload("res://assets/ui/item_potion_1.png"),
		"description": "A crackling blue brew. Move 1.5x faster for 2 waves.",
	},
	&"potion_2": {
		"name": "Crimson Draught",
		"icon": preload("res://assets/ui/item_potion_2.png"),
		"description": "A warm red brew. Restores all health.",
	},
	&"potion_3": {
		"name": "Amethyst Draught",
		"icon": preload("res://assets/ui/item_potion_3.png"),
		"description": "A violet brew. Restores all mana.",
	},
	&"potion_4": {
		"name": "Verdant Draught",
		"icon": preload("res://assets/ui/item_potion_4.png"),
		"description": "A bitter green brew. All attacks deal 1.5x damage for 2 waves.",
	},
}

var _slots: Array[Dictionary] = []


func clear() -> void:
	if _slots.is_empty():
		return
	_slots.clear()
	changed.emit()


## A copy of the occupied slots, each {"id": StringName, "count": int}.
func slots() -> Array[Dictionary]:
	return _slots.duplicate(true)


func count_of(id: StringName) -> int:
	for slot in _slots:
		if slot["id"] == id:
			return int(slot["count"])
	return 0


func is_full() -> bool:
	return _slots.size() >= CAPACITY


## Adds to an existing stack first, then to a free slot. False when the bag is full.
func add_item(id: StringName, amount: int = 1) -> bool:
	if amount <= 0 or not ITEMS.has(id):
		return false
	for slot in _slots:
		if slot["id"] == id:
			slot["count"] = int(slot["count"]) + amount
			changed.emit()
			return true
	if _slots.size() >= CAPACITY:
		return false
	_slots.append({"id": id, "count": amount})
	changed.emit()
	return true


func remove_item(id: StringName, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	for i in _slots.size():
		var slot := _slots[i]
		if slot["id"] != id:
			continue
		slot["count"] = int(slot["count"]) - amount
		if int(slot["count"]) <= 0:
			_slots.remove_at(i)
		changed.emit()
		return true
	return false


func item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {}) as Dictionary


func item_name(id: StringName) -> String:
	return String(item(id).get("name", String(id)))


## Uses one item on the player. Refuses (and keeps it) when it would do nothing.
func use_item(id: StringName, player: Node) -> bool:
	if count_of(id) <= 0 or player == null:
		return false
	if player.has_method("consume_potion"):
		if not bool(player.call("consume_potion", id)):
			return false
		remove_item(id)
		return true
	# Fallback for a plain player object: only health potions can be used.
	if not ("health" in player and "max_health" in player):
		return false
	var health := int(player.get("health"))
	var maximum := int(player.get("max_health"))
	if health <= 0 or health >= maximum:
		return false
	if player.has_method("heal"):
		player.heal(maximum - health)
	else:
		player.set("health", maximum)
		if player.has_signal("health_changed"):
			player.emit_signal("health_changed", maximum, maximum)
	remove_item(id)
	return true
