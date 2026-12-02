class_name FlameComet
extends SpearProjectile
## The hybrid sub-boss's molten comet: a straight, hit-once projectile (breaks on the
## Hero, on walls or at the end of its range) that takes the Hero's HEALTH.

const ART: Texture2D = preload("res://assets/sub_boss/hybrid_comet.png")

var _sprite: Sprite2D
var _age: float = 0.0


func _ready() -> void:
	super._ready()
	(get_child(0) as CollisionShape2D).shape.radius = 26.0
	_sprite = Sprite2D.new()
	_sprite.texture = ART
	# the art flies to the right: its glowing head sits over the hit point
	_sprite.position = Vector2(-ART.get_width() * 0.3, -LIFT)
	add_child(_sprite)


func _process(delta: float) -> void:
	_age += delta
	if _sprite != null:
		_sprite.scale = Vector2.ONE * (1.0 + 0.08 * sin(_age * 28.0))


func _draw() -> void:
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.35))


func _break(_hit_player: bool = false) -> void:
	_spent = true
	set_deferred("monitoring", false)
	var at := global_position + Vector2(0, -LIFT)
	CombatFx.burst(get_parent(), at, Color(1.0, 0.55, 0.15), 28, 0.5, 80.0, 260.0, Vector2.UP, 180.0, 160.0)
	CombatFx.burst(get_parent(), at, Color(0.4, 0.34, 0.32), 10, 0.6, 60.0, 180.0, Vector2.UP, 150.0, 420.0)
	queue_free()
