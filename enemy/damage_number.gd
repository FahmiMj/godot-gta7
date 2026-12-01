class_name DamageNumber
extends Label
## Floating "-N" shown above an enemy when it loses health. Spawned through show_at();
## it rises a little, fades out and frees itself. Each hit gets its own number; quick
## hits on the same enemy are stacked upward so they never print on top of each other.

const RISE: float = 46.0
const LIFETIME: float = 0.8
const STACK_STEP: float = 40.0
const STACK_MSEC: int = 450


## Shows `amount` of health lost at `pos` (world space). Zero or less shows nothing.
## Pass the hit enemy as `target` so rapid hits on it stack instead of overlapping.
static func show_at(parent: Node, pos: Vector2, amount: int, target: Node = null,
		color: Color = Color(1.0, 0.86, 0.3)) -> void:
	if amount <= 0 or parent == null:
		return
	if target != null:
		var now := Time.get_ticks_msec()
		var slot := 0
		if now - int(target.get_meta(&"_dmg_msec", -100000)) < STACK_MSEC:
			slot = (int(target.get_meta(&"_dmg_slot", 0)) + 1) % 4
		target.set_meta(&"_dmg_msec", now)
		target.set_meta(&"_dmg_slot", slot)
		pos.y -= slot * STACK_STEP
	var label := DamageNumber.new()
	label.text = "-%d" % amount
	label.add_theme_font_size_override("font_size", 46)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 50
	parent.add_child(label)
	label.reset_size()
	label.pivot_offset = label.size / 2.0
	label.global_position = pos + Vector2(randf_range(-10.0, 10.0), 0.0) - label.size / 2.0
	label.scale = Vector2.ONE * 1.3
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.12)
	tween.tween_property(label, "position:y", label.position.y - RISE, LIFETIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(label, "modulate:a", 0.0, LIFETIME * 0.5).set_delay(LIFETIME * 0.5)
	tween.chain().tween_callback(label.queue_free)
