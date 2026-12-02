extends CanvasLayer
## On-screen controls for Android and other touch devices.
##
## A left-thumb joystick feeds Player.set_touch_move(); a right-thumb grid fires
## the Hero's abilities through Player.mobile_action(), which auto-aims at the
## nearest enemy. The whole layer stays hidden on desktop, so keyboard and mouse
## play is untouched.
##
## This is an autoload (see project.godot), so it does not need a node in the map.

const JOYSTICK_RADIUS: float = 120.0
const KNOB_RADIUS: float = 46.0
const JOYSTICK_DEADZONE: float = 0.15
const BUTTON_SIZE: float = 76.0
const BUTTON_GAP: float = 8.0
const GRID_COLUMNS: int = 6
const EDGE_MARGIN: float = 16.0
const JOYSTICK_MARGIN: float = 30.0
const COOLDOWN_REFRESH: float = 0.1

## Same ids as Player.ABILITY_INFO, with labels short enough for a thumb button.
const BUTTONS: Array[Dictionary] = [
	{"id": &"melee", "label": "Punch"},
	{"id": &"attack", "label": "Fire"},
	{"id": &"flash", "label": "Step"},
	{"id": &"snare", "label": "Snare"},
	{"id": &"nova", "label": "Nova"},
	{"id": &"lance", "label": "Lance"},
	{"id": &"hex", "label": "Hex"},
	{"id": &"orbs", "label": "Orbs"},
	{"id": &"gravity", "label": "Gravity"},
	{"id": &"lightning", "label": "Bolt"},
	{"id": &"shockwave", "label": "Wave"},
	{"id": &"pact", "label": "Pact"},
]

## Draws the joystick base and knob. Kept as a child Control so the CanvasLayer
## itself (which cannot draw) stays a plain container.
class Pad extends Control:
	var center: Vector2 = Vector2.ZERO
	var knob: Vector2 = Vector2.ZERO
	var radius: float = 120.0
	var knob_radius: float = 46.0
	var active: bool = false

	func _draw() -> void:
		draw_circle(center, radius, Color(0.04, 0.02, 0.08, 0.32))
		draw_arc(center, radius, 0.0, TAU, 64,
				Color(0.62, 0.45, 0.9, 0.55 if active else 0.3), 3.0, true)
		var knob_center := center + knob * radius
		draw_circle(knob_center, knob_radius, Color(0.55, 0.38, 0.85, 0.55 if active else 0.32))
		draw_arc(knob_center, knob_radius, 0.0, TAU, 48,
				Color(0.82, 0.68, 1.0, 0.75), 2.0, true)


var _player: Node = null
var _view: Pad
var _buttons: Array[Button] = []
var _bars: Array[ProgressBar] = []
var _ids: Array[StringName] = []
var _joystick_center: Vector2 = Vector2.ZERO
var _joystick_value: Vector2 = Vector2.ZERO
## Touch index driving the stick (-1 idle, -2 the desktop test mouse).
var _joystick_id: int = -1
var _cooldown_clock: float = 0.0


func _ready() -> void:
	if not _touch_enabled():
		set_process(false)
		set_process_input(false)
		visible = false
		return
	layer = 25
	_build_ui()
	_layout()
	get_viewport().size_changed.connect(_layout)
	_adapt_desktop_hud.call_deferred()


## True in an exported Android/iOS build, or on any machine with a touchscreen.
## `-- --touch-ui` forces it on for testing the layout on a desktop.
func _touch_enabled() -> bool:
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() \
			or OS.get_cmdline_user_args().has("--touch-ui")


func _build_ui() -> void:
	_view = Pad.new()
	_view.name = "Pad"
	_view.radius = JOYSTICK_RADIUS
	_view.knob_radius = KNOB_RADIUS
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)

	for info: Dictionary in BUTTONS:
		var id: StringName = info["id"]
		var button := Button.new()
		button.name = "Touch_%s" % id
		button.text = String(info["label"])
		button.focus_mode = Control.FOCUS_NONE
		# The grid is drawn by Buttons but hit-tested by hand in _input(), so one
		# thumb can hold the stick while the other taps several buttons at once.
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_font_size_override("font_size", 11)
		button.add_theme_color_override("font_color", Color(0.94, 0.9, 1.0))
		button.add_theme_color_override("font_outline_color", Color.BLACK)
		button.add_theme_constant_override("outline_size", 4)
		button.add_theme_stylebox_override("normal", _box(Color(0.09, 0.06, 0.14, 0.82),
				Color(0.5, 0.36, 0.72, 0.95), 2))
		button.add_theme_stylebox_override("hover", _box(Color(0.17, 0.11, 0.24, 0.9),
				Color(0.78, 0.58, 1.0, 1.0), 2))
		button.add_theme_stylebox_override("pressed", _box(Color(0.24, 0.16, 0.34, 0.95),
				Color(0.9, 0.72, 1.0, 1.0), 2))
		button.add_theme_stylebox_override("disabled", _box(Color(0.06, 0.04, 0.09, 0.6),
				Color(0.26, 0.2, 0.34, 0.7), 1))
		button.pivot_offset = Vector2(BUTTON_SIZE, BUTTON_SIZE) * 0.5
		add_child(button)

		var cooldown := ProgressBar.new()
		cooldown.name = "Cooldown"
		cooldown.show_percentage = false
		cooldown.max_value = 1.0
		cooldown.value = 1.0
		cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown.anchor_left = 0.0
		cooldown.anchor_top = 1.0
		cooldown.anchor_right = 1.0
		cooldown.anchor_bottom = 1.0
		cooldown.offset_left = 6.0
		cooldown.offset_top = -8.0
		cooldown.offset_right = -6.0
		cooldown.offset_bottom = -4.0
		button.add_child(cooldown)

		_buttons.append(button)
		_bars.append(cooldown)
		_ids.append(id)


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(10)
	return style


## Places the stick bottom-left and the ability grid bottom-right, in the
## stretched 1280x720 canvas space (so it follows any phone aspect ratio).
func _layout() -> void:
	if _view == null:
		return
	var view := get_viewport().get_visible_rect().size
	_joystick_center = Vector2(JOYSTICK_MARGIN + JOYSTICK_RADIUS,
			view.y - JOYSTICK_MARGIN - JOYSTICK_RADIUS)
	_view.center = _joystick_center
	_view.queue_redraw()

	var rows := ceili(float(_buttons.size()) / float(GRID_COLUMNS))
	var grid_width := GRID_COLUMNS * BUTTON_SIZE + (GRID_COLUMNS - 1) * BUTTON_GAP
	var grid_height := rows * BUTTON_SIZE + (rows - 1) * BUTTON_GAP
	var left := view.x - EDGE_MARGIN - grid_width
	var top := view.y - EDGE_MARGIN - grid_height
	# Never let the grid slide onto the stick on very narrow windows.
	left = maxf(left, _joystick_center.x + JOYSTICK_RADIUS + 12.0)

	for i in _buttons.size():
		var column := i % GRID_COLUMNS
		var row := floori(float(i) / float(GRID_COLUMNS))
		_buttons[i].position = Vector2(left + column * (BUTTON_SIZE + BUTTON_GAP),
				top + row * (BUTTON_SIZE + BUTTON_GAP))
		_buttons[i].size = Vector2(BUTTON_SIZE, BUTTON_SIZE)


func _input(event: InputEvent) -> void:
	# The same touch also arrives as an emulated mouse event (device -1) so the
	# GUI keeps working. Ignore that copy or every tap would fire twice.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if _ui_blocking():
		# A boon may open while a thumb is still on the stick: let go of it.
		if _joystick_id != -1:
			_release_stick()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var slot := _button_at(event.position)
			if slot >= 0:
				_fire(slot)
				get_viewport().set_input_as_handled()
			elif _joystick_id == -1 and _inside_stick(event.position):
				_joystick_id = event.index
				_update_stick(event.position)
				get_viewport().set_input_as_handled()
		elif event.index == _joystick_id:
			_release_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _joystick_id:
		_update_stick(event.position)
		get_viewport().set_input_as_handled()
	# Desktop debugging: only reachable when a touchscreen is present, or when
	# the layer was forced on for a layout check.
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var slot := _button_at(event.position)
			if slot >= 0:
				_fire(slot)
				get_viewport().set_input_as_handled()
			elif _joystick_id == -1 and _inside_stick(event.position):
				_joystick_id = -2
				_update_stick(event.position)
				get_viewport().set_input_as_handled()
		elif _joystick_id == -2:
			_release_stick()
	elif event is InputEventMouseMotion and _joystick_id == -2:
		_update_stick(event.position)


## Index of the ability button under a canvas-space point, or -1.
func _button_at(point: Vector2) -> int:
	for i in _buttons.size():
		if _buttons[i].get_global_rect().has_point(point):
			return i
	return -1


## Fires a button and gives it a quick squash so the press is readable.
func _fire(slot: int) -> void:
	_press(_ids[slot])
	var button := _buttons[slot]
	button.scale = Vector2(0.9, 0.9)
	var tween := create_tween()
	tween.tween_property(button, "scale", Vector2.ONE, 0.12) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A boon screen or an open satchel must win over the game controls.
func _ui_blocking() -> bool:
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var canvas := node as CanvasLayer
		if canvas.layer > layer and canvas.is_visible_in_tree():
			return true
	var scene := get_tree().current_scene
	if scene != null:
		var bag := scene.find_child("BagPanel", true, false) as Control
		if bag != null and bag.visible:
			return true
	return false


func _inside_stick(point: Vector2) -> bool:
	return point.distance_to(_joystick_center) <= JOYSTICK_RADIUS * 1.5


func _update_stick(point: Vector2) -> void:
	var offset := (point - _joystick_center) / JOYSTICK_RADIUS
	if offset.length() > 1.0:
		offset = offset.normalized()
	if offset.length() < JOYSTICK_DEADZONE:
		offset = Vector2.ZERO
	_joystick_value = offset
	_view.knob = offset
	_view.active = true
	_view.queue_redraw()
	_push_move()


func _release_stick() -> void:
	_joystick_id = -1
	_joystick_value = Vector2.ZERO
	_view.knob = Vector2.ZERO
	_view.active = false
	_view.queue_redraw()
	_push_move()


func _push_move() -> void:
	if is_instance_valid(_player) and _player.has_method("set_touch_move"):
		_player.set_touch_move(_joystick_value)


func _press(id: StringName) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player) and _player.has_method("mobile_action"):
		_player.mobile_action(id)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if not is_instance_valid(_player):
			return
	_push_move()
	_cooldown_clock -= delta
	if _cooldown_clock <= 0.0:
		_cooldown_clock = COOLDOWN_REFRESH
		_refresh_buttons()


## Greys locked abilities and fills each button's bottom bar as it recharges.
func _refresh_buttons() -> void:
	if not _player.has_method("ability_status"):
		return
	var status: Dictionary = {}
	for info: Dictionary in _player.ability_status():
		status[info["id"]] = info
	for i in _buttons.size():
		var info: Dictionary = status.get(_ids[i], {})
		var locked := bool(info.get("locked", false))
		_buttons[i].disabled = locked
		_buttons[i].modulate = Color(1.0, 1.0, 1.0, 0.42) if locked else Color.WHITE
		var left := float(info.get("left", 0.0))
		var total := maxf(float(info.get("total", 0.0)), 0.001)
		_bars[i].value = clampf(1.0 - left / total, 0.0, 1.0)


## On a phone the debug panel and the top-right cooldown list would sit under
## the thumbs, and the satchel button under the joystick. Tuck them away once
## the main scene exists.
func _adapt_desktop_hud() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var scene := get_tree().current_scene
	if scene == null:
		return
	var debug_panel := scene.get_node_or_null("DebugUI/Panel") as Control
	if debug_panel != null:
		debug_panel.visible = false
	var cooldowns := scene.find_child("Cooldowns", true, false) as Control
	if cooldowns != null:
		cooldowns.visible = false
	var bag := scene.find_child("BagButton", true, false) as Control
	if bag != null:
		bag.anchor_left = 0.0
		bag.anchor_top = 0.0
		bag.anchor_right = 0.0
		bag.anchor_bottom = 0.0
		bag.offset_left = 16.0
		bag.offset_top = 88.0
		bag.offset_right = 94.0
		bag.offset_bottom = 146.0
	# The satchel opens top-right on a phone: bottom-left belongs to the stick.
	var bag_panel := scene.find_child("BagPanel", true, false) as Control
	if bag_panel != null:
		bag_panel.anchor_left = 1.0
		bag_panel.anchor_top = 0.0
		bag_panel.anchor_right = 1.0
		bag_panel.anchor_bottom = 0.0
		bag_panel.offset_left = -312.0
		bag_panel.offset_top = 90.0
		bag_panel.offset_right = -16.0
		bag_panel.offset_bottom = 398.0
