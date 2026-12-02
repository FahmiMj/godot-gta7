extends Control
## Animated boon selection: drifting embers, blue skulls and flames, and a slowly
## turning summoning ring behind the three gift buttons.

signal chosen(id: StringName)

const SKULL: Texture2D = preload("res://assets/ui/skull.png")
const RING: Texture2D = preload("res://assets/summon_ring.png")
const FLAME: Texture2D = preload("res://assets/torch_flame_blue.png")
const FLAME_SCRIPT: Script = preload("res://scripts/torch_flame.gd")
const GLOW: Script = preload("res://enemy/spawn_effect.gd")
const THEME: AudioStream = preload("res://assets/audio/boon_theme.wav")
const CHIME: AudioStream = preload("res://assets/audio/boon_chosen.wav")

var _choices: Array = []
var _picked: bool = false
var _buttons: Array[Button] = []
var _panel: PanelContainer
var _title: Label
var _decor: Node2D
var _music: AudioStreamPlayer


func setup(choices: Array) -> void:
	_choices = choices


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_start_music()
	_animate_in()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.0, 0.045, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	_decor = Node2D.new()
	add_child(_decor)
	_build_decor()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var center := CenterContainer.new()
	margin.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(clampf(_view_size().x * 0.58, 340.0, 700.0), 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.025, 0.09, 0.96)
	style.border_color = Color(0.52, 0.36, 0.82, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	_title = Label.new()
	_title.text = "CHOOSE A BOON"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", Color(0.95, 0.84, 1.0))
	_title.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.3))
	_title.add_theme_constant_override("outline_size", 8)
	box.add_child(_title)

	var subtitle := Label.new()
	subtitle.text = "The horde grows. Take one gift."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.72, 0.64, 0.86))
	box.add_child(subtitle)

	var divider := HSeparator.new()
	box.add_child(divider)

	for boon: Dictionary in _choices:
		var button := Button.new()
		button.text = "%s  —  %s" % [boon["name"], boon["text"]]
		button.custom_minimum_size = Vector2(0.0, 56.0)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_stylebox_override("normal", _button_box(
				Color(0.11, 0.06, 0.18, 0.98), Color(0.36, 0.24, 0.58, 1.0)))
		button.add_theme_stylebox_override("hover", _button_box(
				Color(0.22, 0.1, 0.34, 1.0), Color(0.78, 0.55, 1.0, 1.0)))
		button.add_theme_stylebox_override("pressed", _button_box(
				Color(0.3, 0.12, 0.42, 1.0), Color(0.95, 0.75, 1.0, 1.0)))
		button.pressed.connect(_choose.bind(boon["id"]))
		box.add_child(button)
		_buttons.append(button)

	var footer := Label.new()
	footer.text = "Every gift stacks. Choose wisely."
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color(0.58, 0.52, 0.7))
	box.add_child(footer)

	var glow := create_tween().set_loops()
	glow.tween_property(_title, "modulate", Color(1.0, 0.86, 1.0), 1.1) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glow.tween_property(_title, "modulate", Color(0.82, 0.7, 1.0), 1.1) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _build_decor() -> void:
	var view := _view_size()
	var centre := view * 0.5

	var halo := Sprite2D.new()
	halo.texture = GLOW.glow_texture()
	halo.position = centre
	halo.scale = Vector2.ONE * 22.0
	halo.modulate = Color(0.38, 0.18, 0.75, 0.34)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = additive
	_decor.add_child(halo)

	var ring := Sprite2D.new()
	ring.texture = RING
	ring.position = centre
	ring.scale = Vector2.ONE * 2.6
	ring.modulate = Color(0.52, 0.34, 0.95, 0.28)
	ring.material = additive
	_decor.add_child(ring)
	var spin := create_tween().set_loops()
	spin.tween_property(ring, "rotation", TAU, 24.0).from(0.0)

	for side in [-1.0, 1.0]:
		var skull := Sprite2D.new()
		skull.texture = SKULL
		skull.position = Vector2(centre.x + side * view.x * 0.37, centre.y)
		skull.scale = Vector2.ONE * 1.2
		skull.modulate = Color(0.78, 0.88, 1.0, 0.95)
		_decor.add_child(skull)
		_bob(skull, skull.position, 26.0, 1.8, 0.35 if side > 0.0 else 0.0)

	var flame_spots := [
		Vector2(view.x * 0.09, view.y * 0.88),
		Vector2(view.x * 0.91, view.y * 0.88),
		Vector2(view.x * 0.2, view.y * 0.94),
		Vector2(view.x * 0.8, view.y * 0.94),
	]
	for i in flame_spots.size():
		_decor.add_child(_make_flame(flame_spots[i], 1.1 if i < 2 else 0.85))

	var embers := CPUParticles2D.new()
	embers.texture = GLOW.glow_texture()
	embers.material = additive
	embers.amount = 54
	embers.lifetime = 4.2
	embers.preprocess = 3.0
	embers.position = Vector2(centre.x, view.y + 30.0)
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(view.x * 0.62, 30.0)
	embers.direction = Vector2.UP
	embers.spread = 16.0
	embers.gravity = Vector2(0.0, -16.0)
	embers.initial_velocity_min = 22.0
	embers.initial_velocity_max = 78.0
	embers.scale_amount_min = 0.2
	embers.scale_amount_max = 0.55
	embers.color = Color(0.62, 0.42, 1.0, 0.7)
	_decor.add_child(embers)
	embers.emitting = true


func _make_flame(at: Vector2, flame_scale: float) -> Sprite2D:
	var flame := Sprite2D.new()
	flame.texture = FLAME
	flame.hframes = 6
	flame.offset = Vector2(0.0, -80.0)
	flame.position = at
	flame.scale = Vector2.ONE * flame_scale
	flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flame.set_script(FLAME_SCRIPT)
	flame.set("fps", 9.0)
	flame.set("ember_count", 8)
	flame.set("ember_color", Color(0.52, 0.78, 1.0, 0.9))
	return flame


func _bob(node: Node2D, base: Vector2, distance: float, duration: float, delay: float) -> void:
	var bob := create_tween().set_loops()
	bob.tween_interval(delay)
	bob.tween_property(node, "position:y", base.y - distance, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(node, "position:y", base.y + distance * 0.4, duration * 1.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(node, "position:y", base.y, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var sway := create_tween().set_loops()
	sway.tween_property(node, "rotation", 0.06, duration * 1.4)
	sway.tween_property(node, "rotation", -0.06, duration * 1.4)


func _button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(10)
	return style


## The dark ritual loop plays under the three choices and fades out on a pick.
func _start_music() -> void:
	_music = AudioStreamPlayer.new()
	_music.stream = _looped(THEME)
	_music.volume_db = -30.0
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", -9.0, 1.2)


func _looped(stream: AudioStream) -> AudioStream:
	var wav := stream.duplicate() as AudioStreamWAV
	if wav == null:
		return stream
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


## The confirming chime outlives the screen, which is freed as soon as a boon is picked.
func _play_chime() -> void:
	var player := AudioStreamPlayer.new()
	player.stream = CHIME
	player.volume_db = -4.0
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _animate_in() -> void:
	modulate.a = 0.0
	_panel.scale = Vector2(0.92, 0.92)
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.32)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.46) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _choose(id: StringName) -> void:
	if _picked:
		return
	_picked = true
	for button in _buttons:
		button.disabled = true
	_play_chime()
	if _music != null:
		create_tween().tween_property(_music, "volume_db", -40.0, 0.3)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.32)
	await tween.finished
	chosen.emit(id)
