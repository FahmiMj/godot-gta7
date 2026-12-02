class_name HybridHealthBar
extends EnemyHpBar
## The sub-boss's own bar, from the supplied art (stone frame, molten ends, red fill),
## floating above its head. It holds no health of its own: the boss passes in its real
## health, and the red fill slides there.

const UNDER: Texture2D = preload("res://assets/sub_boss/hp_under.png")
const FILL: Texture2D = preload("res://assets/sub_boss/hp_fill.png")
const SLIDE: float = 0.22

## The health the fill is heading to (the boss's real health, never below 0).
var target: int = 0

var _slide: Tween


static func create(boss: Node2D, max_health: int, height: float) -> HybridHealthBar:
	var hp := HybridHealthBar.new()
	hp.bar = TextureProgressBar.new()
	hp.bar.texture_under = UNDER
	hp.bar.texture_progress = FILL
	hp.bar.min_value = 0
	hp.bar.max_value = max_health
	hp.bar.value = max_health
	hp.bar.step = 0.0
	hp.target = max_health
	hp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hp.bar.position = -UNDER.get_size() / 2.0
	hp.add_child(hp.bar)
	hp.scale = Vector2(1.25, 1.25)
	hp.position = Vector2(0, -height)
	hp.z_index = 30 # above the boss, its flames and the scenery
	boss.add_child(hp)
	return hp


func set_health(health: int) -> void:
	target = clampi(health, 0, int(bar.max_value))
	if _slide != null and _slide.is_valid():
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(bar, "value", float(target), SLIDE).set_ease(Tween.EASE_OUT)
