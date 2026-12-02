class_name FireBolt
extends SpearProjectile
## The Wisp's fireball: the same straight, hit-once projectile as the spear (breaks on
## the Hero, on walls or at the end of its range), drawn with the fireball from the
## Wisp's own sheet. By default it drains the Hero's MANA and never touches health;
## with `hp_damage` set it is the bigger health fireball instead.

var texture: Texture2D
var glow: Color = Color(1.0, 0.6, 0.2)
var mana_drain: int = 15
var hp_damage: int = 0

var _sprite: Sprite2D
var _age: float = 0.0


func _ready() -> void:
	super._ready()
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.position = Vector2(-30, -LIFT) # the art's flame trails to the left of its head
	_sprite.scale = Vector2.ONE * _size()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sprite.material = additive
	add_child(_sprite)
	if hp_damage > 0:
		(get_child(0) as CollisionShape2D).shape.radius = 20.0
		_sprite.position.x = -44.0
		add_child(_trail())


func _size() -> float:
	return 0.78 if hp_damage > 0 else 0.5


# Embers shed behind the health fireball while it flies; freed along with it.
func _trail() -> CPUParticles2D:
	var trail := CPUParticles2D.new()
	trail.amount = 18
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.position = Vector2(-18, -LIFT)
	trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 8.0
	trail.gravity = Vector2(0, -60)
	trail.initial_velocity_max = 30.0
	trail.scale_amount_min = 3.0
	trail.scale_amount_max = 7.0
	trail.color = Color(glow.r, glow.g, glow.b, 0.8)
	return trail


# A flickering flame while it flies.
func _process(delta: float) -> void:
	_age += delta
	if _sprite != null:
		_sprite.scale = Vector2(1.0 + 0.07 * sin(_age * 31.0), 1.0 + 0.12 * sin(_age * 23.0)) * _size()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.3)) # its shadow on the ground


# Replaces the spear's hit: mana instead of damage.
func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if body.is_in_group("player"):
		if not ("health" in body) or body.health > 0:
			# once either way: the bolt is spent below
			if hp_damage <= 0:
				FireWraith.drain_mana(body, mana_drain)
			elif body.has_method("take_damage"):
				body.take_damage(hp_damage)
		_break(true)
	elif not body.is_in_group("enemies"):
		_break() # a wall


func _break(_hit_player: bool = false) -> void:
	_spent = true
	set_deferred("monitoring", false)
	var heavy := hp_damage > 0
	CombatFx.burst(get_parent(), global_position + Vector2(0, -LIFT), glow, 30 if heavy else 12, 0.5 if heavy else 0.35,
			60.0, 260.0 if heavy else 170.0, -_direction, 160.0 if heavy else 120.0, 100.0)
	queue_free()
