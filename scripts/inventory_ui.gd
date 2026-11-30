extends CanvasLayer
## Bottom-left square "INVENTORY" button and the 12-slot bag it opens.

const SLOT_SIZE: int = 62
const COLUMNS: int = 4
const SLOT_COUNT: int = 12

var _button: Button
var _panel: PanelContainer
var _footer: Label
var _slots: Array[Button] = []
var _last_total: int = 0
var _pulse_tween: Tween


func _ready() -> void:
	_build_button()
	_build_panel()
	Inventory.changed.connect(_on_inventory_changed)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		_panel.visible = false
		get_viewport().set_input_as_handled()


func _build_button() -> void:
	_button = Button.new()
	_button.name = "BagButton"
	_button.text = "INVENTORY"
	_button.tooltip_text = "Open your satchel"
	_button.focus_mode = Control.FOCUS_NONE
	_button.add_theme_font_size_override("font_size", 9)
	_button.anchor_left = 0.0
	_button.anchor_top = 1.0
	_button.anchor_right = 0.0
	_button.anchor_bottom = 1.0
	_button.offset_left = 16.0
	_button.offset_top = -92.0
	_button.offset_right = 92.0
	_button.offset_bottom = -16.0
	_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button.add_theme_stylebox_override("normal", _box(Color(0.08, 0.06, 0.12, 0.92),
			Color(0.42, 0.3, 0.6, 1.0), 2))
	var hover := _box(Color(0.16, 0.1, 0.22, 0.95), Color(0.72, 0.52, 0.98, 1.0), 2)
	_button.add_theme_stylebox_override("hover", hover)
	_button.add_theme_stylebox_override("pressed", hover)
	_button.pressed.connect(_toggle)
	add_child(_button)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "BagPanel"
	_panel.anchor_left = 0.0
	_panel.anchor_top = 1.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 16.0
	_panel.offset_top = -408.0
	_panel.offset_right = 312.0
	_panel.offset_bottom = -100.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.visible = false
	var style := _box(Color(0.05, 0.03, 0.09, 0.97), Color(0.5, 0.36, 0.72, 1.0), 2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	var header := Label.new()
	header.text = "SATCHEL  —  12 SLOTS"
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color", Color(0.86, 0.78, 1.0))
	box.add_child(header)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for i in SLOT_COUNT:
		var slot := _make_slot(i)
		grid.add_child(slot)
		_slots.append(slot)

	_footer = Label.new()
	_footer.text = "Click an item to use it."
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.add_theme_font_size_override("font_size", 10)
	_footer.add_theme_color_override("font_color", Color(0.66, 0.6, 0.78))
	box.add_child(_footer)


func _make_slot(index: int) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	slot.clip_contents = true
	slot.focus_mode = Control.FOCUS_NONE
	slot.add_theme_stylebox_override("normal", _box(Color(0.1, 0.08, 0.14, 0.95),
			Color(0.28, 0.22, 0.38, 1.0), 1))
	slot.add_theme_stylebox_override("disabled", _box(Color(0.07, 0.05, 0.1, 0.9),
			Color(0.2, 0.16, 0.28, 1.0), 1))
	slot.add_theme_stylebox_override("hover", _box(Color(0.18, 0.13, 0.25, 1.0),
			Color(0.7, 0.5, 0.95, 1.0), 2))
	slot.add_theme_stylebox_override("pressed", _box(Color(0.22, 0.16, 0.3, 1.0),
			Color(0.85, 0.65, 1.0, 1.0), 2))
	slot.pressed.connect(_on_slot_pressed.bind(index))
	return slot


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(4)
	return style


func _refresh() -> void:
	var slots := Inventory.slots()
	for i in _slots.size():
		var slot := _slots[i]
		for child in slot.get_children():
			child.queue_free()
		if i >= slots.size():
			slot.disabled = true
			slot.tooltip_text = "Empty slot"
			continue

		var id: StringName = slots[i]["id"]
		var count := int(slots[i]["count"])
		var info := Inventory.item(id)
		slot.disabled = false
		slot.tooltip_text = "%s\n%s" % [info.get("name", ""), info.get("description", "")]

		var icon := TextureRect.new()
		icon.texture = info.get("icon") as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 5.0
		icon.offset_top = 5.0
		icon.offset_right = -5.0
		icon.offset_bottom = -5.0
		slot.add_child(icon)

		if count > 1:
			var amount := Label.new()
			amount.text = "x%d" % count
			amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			amount.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			amount.add_theme_font_size_override("font_size", 11)
			amount.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
			amount.add_theme_color_override("font_outline_color", Color.BLACK)
			amount.add_theme_constant_override("outline_size", 4)
			amount.anchor_left = 1.0
			amount.anchor_top = 1.0
			amount.anchor_right = 1.0
			amount.anchor_bottom = 1.0
			amount.offset_left = -36.0
			amount.offset_top = -24.0
			amount.offset_right = -4.0
			amount.offset_bottom = -2.0
			slot.add_child(amount)


func _toggle() -> void:
	_panel.visible = not _panel.visible
	if not _panel.visible:
		return
	_refresh()
	_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, 0.16)


func _on_slot_pressed(index: int) -> void:
	var slots := Inventory.slots()
	if index >= slots.size():
		return
	var id: StringName = slots[index]["id"]
	var player := get_tree().get_first_node_in_group("player")
	if Inventory.use_item(id, player):
		_footer.text = "Drank the %s." % Inventory.item_name(id)
		_footer.add_theme_color_override("font_color", Color(0.7, 1.0, 0.78))
	else:
		_footer.text = "That would do nothing right now."
		_footer.add_theme_color_override("font_color", Color(1.0, 0.62, 0.62))


func _on_inventory_changed() -> void:
	_refresh()
	var total := 0
	for slot in Inventory.slots():
		total += int(slot["count"])
	if total > _last_total:
		_pulse_button()
	_last_total = total


func _pulse_button() -> void:
	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_button.pivot_offset = _button.size * 0.5
	_button.scale = Vector2(1.16, 1.16)
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_button, "scale", Vector2.ONE, 0.32) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
