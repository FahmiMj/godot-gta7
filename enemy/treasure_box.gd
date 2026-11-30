extends Area2D
## Reward dropped when a batch of enemies is cleared.
## Click the chest with the mouse, from anywhere: it bursts open in a golden glow and a
## potion rises out. Click the potion to put it in the satchel, where it can be drunk
## later. Neither click needs the player to be anywhere near.

## Emitted once, when the potion has been drunk.
signal collected

## The potion shown in this chest. The wave director sets it per wave; when left empty
## the potion from the scene (the original health potion) is used.
var potion_texture: Texture2D
## Inventory entry this chest's potion becomes when collected.
@export var potion_id: StringName = &"potion_1"

const GLOW: Script = preload("res://enemy/spawn_effect.gd")

@onready var _chest_sprite: Sprite2D = $Sprite2D
@onready var _potion: Sprite2D = $Potion
@onready var _prompt: Label = $Prompt
@onready var _chest_click: Area2D = $ChestClick
@onready var _potion_click: Area2D = $PotionClick

var _opened: bool = false
var _taken: bool = false


func _ready() -> void:
	add_to_group("pickups")
	if potion_texture != null:
		# All potion art is drawn on a similar canvas; keep the on-screen size the same.
		_potion.scale *= 2080.0 / potion_texture.get_width()
		_potion.texture = potion_texture
	_chest_click.input_event.connect(_on_click_area_input.bind(&"chest"))
	_potion_click.input_event.connect(_on_click_area_input.bind(&"potion"))
	Inventory.changed.connect(_refresh_prompt)
	_update_prompt()


func _on_click_area_input(_viewport: Node, event: InputEvent, _shape: int, target: StringName) -> void:
	if _taken or not _is_left_click(event):
		return
	if target == &"chest":
		if not _opened:
			_open() # no distance check: the chest opens remotely, and only once
		else:
			_collect_potion() # a clean second click anywhere on the chest also works
	elif target == &"potion" and _opened:
		_collect_potion()


func _is_left_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _open() -> void:
	_opened = true
	_potion.show()
	_potion_click.get_node("CollisionShape2D").set_deferred("disabled", false)
	_play_open_effect()
	_update_prompt()


func _collect_potion() -> void:
	if _taken:
		return
	if not Inventory.add_item(potion_id):
		# Bag full: keep the potion here and tell the player why it stayed.
		_prompt.text = "Bag is full"
		_prompt.modulate = Color(1.0, 0.5, 0.5)
		create_tween().tween_property(_prompt, "modulate", Color.WHITE, 0.6)
		return
	_taken = true # one potion, one pick-up
	_potion.hide()
	_potion_click.get_node("CollisionShape2D").set_deferred("disabled", true)
	_chest_click.get_node("CollisionShape2D").set_deferred("disabled", true)
	collected.emit()
	queue_free()


# Chest pops, a golden flash and sparks burst out, and the potion rises from inside.
func _play_open_effect() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var base := _chest_sprite.scale
	var pop := create_tween()
	pop.tween_property(_chest_sprite, "scale", base * 1.12, 0.12)
	pop.tween_property(_chest_sprite, "scale", base, 0.2)

	# A soft golden glow around the chest: swells as it opens, breathes once or twice,
	# then fades away completely.
	var glow := Sprite2D.new()
	glow.texture = GLOW.glow_texture()
	glow.material = additive
	glow.modulate = Color(1.0, 0.78, 0.32, 0.0)
	glow.position = Vector2(0, -10)
	glow.scale = Vector2.ONE * 3.0
	glow.z_index = -1 # behind the chest, so it never hides it
	add_child(glow)
	var light := create_tween().set_parallel(true)
	light.tween_property(glow, "modulate:a", 0.6, 0.25)
	light.tween_property(glow, "scale", Vector2.ONE * 5.0, 0.5).set_ease(Tween.EASE_OUT)
	light.chain().tween_property(glow, "modulate:a", 0.3, 0.45)
	light.chain().tween_property(glow, "modulate:a", 0.45, 0.4)
	light.chain().tween_property(glow, "modulate:a", 0.0, 0.8)
	light.chain().tween_callback(glow.queue_free)

	var sparks := _sparkles(22, 0.7, 0.9, 60.0, 150.0)
	sparks.position = Vector2(0, -8)
	add_child(sparks)
	sparks.emitting = true
	get_tree().create_timer(1.2).timeout.connect(sparks.queue_free)
	# a few slow twinkles drifting up while the glow lasts
	var twinkle := _sparkles(12, 1.4, 0.15, 15.0, 45.0)
	twinkle.position = Vector2(0, -20)
	twinkle.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	twinkle.emission_rect_extents = Vector2(40, 18)
	twinkle.gravity = Vector2(0, -25)
	twinkle.scale_amount_max = 0.25
	add_child(twinkle)
	twinkle.emitting = true
	get_tree().create_timer(2.0).timeout.connect(twinkle.queue_free)

	create_tween().tween_property(_potion, "position:y", -60.0, 0.3).from(-14.0).set_ease(Tween.EASE_OUT)


func _sparkles(amount: int, life: float, burst: float, v_min: float, v_max: float) -> CPUParticles2D:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var p := CPUParticles2D.new()
	p.texture = GLOW.glow_texture()
	p.material = additive
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = burst
	p.direction = Vector2.UP
	p.spread = 70.0
	p.gravity = Vector2(0, 90)
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.35
	p.color = Color(1.0, 0.85, 0.4, 0.9)
	return p


func _update_prompt() -> void:
	_prompt.visible = not _taken
	_prompt.text = "Click to collect" if _opened else "Click to open"
	_prompt.reset_size()
	_prompt.position.x = -_prompt.size.x * _prompt.scale.x / 2.0


func _refresh_prompt() -> void:
	if not _taken:
		_update_prompt()
