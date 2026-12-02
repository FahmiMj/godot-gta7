class_name Poison
extends Node
## The Shadow Wolf poison on the Hero. One instance lives under the Hero once it has
## been bitten. A bite starts a countdown that belongs to the wolf that bit first;
## further bites (by any wolf) only cut the time left, never reset or extend it.
## Killing that one wolf ends the poison at once; if the countdown runs out first,
## the Hero dies. The small toxic bar on the HUD shows the time left.

signal started(owner_wolf: Node)
signal cleared
signal fatal

const UNDER: Texture2D = preload("res://assets/wolf_sprites/poison_under.png")
const FILL: Texture2D = preload("res://assets/wolf_sprites/poison_fill.png")

## Seconds left before the poison kills, and the countdown it started with.
var time_left: float = 0.0
var duration: float = 0.0

var _owner_ref: WeakRef
var _player: Node2D
var _bar: TextureProgressBar


## The poison on `player`, created on first use.
static func of(player: Node2D) -> Poison:
	var existing := player.get_node_or_null("Poison") as Poison
	if existing != null:
		return existing
	var poison := Poison.new()
	poison.name = "Poison"
	player.add_child(poison)
	return poison


## Called when `wolf` lands a poisonous bite on `player`.
static func bite(player: Node2D, wolf: Node, countdown: float, cut: float) -> void:
	of(player).apply(wolf, countdown, cut)


## Called when a wolf goes down: ends the poison if that wolf owns it.
static func wolf_down(tree: SceneTree, wolf: Node) -> void:
	var player := tree.get_first_node_in_group("player")
	if player == null:
		return
	var poison := player.get_node_or_null("Poison") as Poison
	if poison != null and poison.is_active() and poison.owner_wolf() == wolf:
		poison.clear()


func is_active() -> bool:
	return _owner_ref != null


## The wolf that must die to end the poison (null when not poisoned).
func owner_wolf() -> Node:
	return null if _owner_ref == null else _owner_ref.get_ref()


func apply(wolf: Node, countdown: float, cut: float) -> void:
	if not is_active():
		duration = countdown
		time_left = countdown
		_owner_ref = weakref(wolf)
		set_process(true)
		_show_bar()
		started.emit(wolf)
	else:
		# a new bite only ever shortens the race, never resets it
		time_left = maxf(0.0, time_left - cut)
		_pulse()
		_show_cut(cut) # says why the bar just jumped
	_update_bar()
	if time_left <= 0.0:
		_kill_hero()


func clear() -> void:
	if not is_active():
		return
	_owner_ref = null
	time_left = 0.0
	set_process(false)
	if is_instance_valid(_bar):
		_bar.visible = false
	cleared.emit()


func _ready() -> void:
	_player = get_parent() as Node2D
	set_process(false)


func _process(delta: float) -> void:
	var wolf := owner_wolf()
	# the owner is gone (freed with the scene, or no longer a living wolf): it's over
	if wolf == null or not is_instance_valid(wolf) or bool(wolf.get("is_dead")):
		clear()
		return
	if "health" in _player and _player.health <= 0:
		clear() # the Hero died of something else; a revive starts clean
		return
	time_left = maxf(0.0, time_left - delta)
	_update_bar()
	if time_left <= 0.0:
		_kill_hero()


func _kill_hero() -> void:
	clear()
	fatal.emit()
	if _player.has_method("take_damage") and "health" in _player and _player.health > 0:
		# far beyond any armour reduction, so it is always lethal
		_player.take_damage(_player.health * 100 + 100000)


# ---- HUD bar: small, toxic green, only while poisoned ----

func _show_bar() -> void:
	if not is_instance_valid(_bar):
		_bar = TextureProgressBar.new()
		_bar.texture_under = UNDER
		_bar.texture_progress = FILL
		_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.step = 0.0
		_bar.scale = Vector2(0.85, 0.85)
		_bar.position = Vector2(8, 122) # under the health/mana bars and the wave number
		_hud().add_child(_bar)
	_bar.max_value = duration
	_bar.visible = true


func _update_bar() -> void:
	if not is_instance_valid(_bar):
		return
	_bar.value = time_left
	# the last few seconds throb so the danger is impossible to miss
	_bar.modulate = Color(1, 1, 1, 0.55 + 0.45 * absf(sin(time_left * 6.0))) if time_left < 4.0 else Color.WHITE


func _pulse() -> void:
	if not is_instance_valid(_bar):
		return
	_bar.pivot_offset = _bar.size / 2.0
	var tween := _bar.create_tween()
	tween.tween_property(_bar, "scale", Vector2(1.0, 1.0), 0.08)
	tween.tween_property(_bar, "scale", Vector2(0.85, 0.85), 0.2)


# A short "-3s" beside the bar when another bite cuts the countdown.
func _show_cut(cut: float) -> void:
	if not is_instance_valid(_bar) or cut <= 0.0:
		return
	var label := Label.new()
	label.text = "-%ss" % String.num(cut, 1).trim_suffix(".0")
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.2))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = _bar.position + Vector2(_bar.size.x * 0.85 + 6.0, 8.0)
	_bar.get_parent().add_child(label)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 14.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


# The existing HUD layer (the one holding the health and mana bars), so no second HUD
# is made. Falls back to a layer of its own in a scene without it.
func _hud() -> Node:
	var scene := get_tree().current_scene
	var hud := scene.find_child("DebugUI", true, false) if scene != null else null
	if hud == null:
		hud = CanvasLayer.new()
		hud.layer = 20
		add_child(hud)
	return hud
