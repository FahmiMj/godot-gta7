class_name QuakeEffect
extends Node2D
## A ground effect, drawn underneath the Hero and the enemies.
##
## Earthquake (cracks = true): the floor itself breaks open. The crack systems cut from
## the supplied earthquake map are laid straight onto the floor, running out unevenly
## from the point of impact - no disc, ring or marker. While the Golem winds up only
## faint hairline fractures creep out from under it (the warning); erupt() is the
## impact, where the full cracks split open, then fade away.
##
## Flame burst (cracks = false): a pulsing warning ring, then a bright blast ring.
##
## Purely visual: the attacker decides who gets hurt, using contains().

const FLATTEN: float = 0.6
const BRANCHES: Array[Texture2D] = [
	preload("res://assets/golem_sprites/quake_branch_0.png"),
	preload("res://assets/golem_sprites/quake_branch_1.png"),
	preload("res://assets/golem_sprites/quake_branch_2.png"),
	preload("res://assets/golem_sprites/quake_branch_3.png"),
]
## Crack systems laid round one slam, and how squashed their spread is (the floor is
## seen from a slight angle, like the damage area).
const ARMS: int = 5
const SPREAD_FLATTEN: float = 0.68
const LINGER: float = 1.1
const FADE: float = 1.0

var radius: float = 200.0
var warn_time: float = 1.0
var color: Color = Color(0.4, 0.8, 1.0)
## False for a flame burst: no ground cracks.
var cracks: bool = true

var _time: float = 0.0
var _erupted: bool = false
var _erupt_time: float = 0.0
var _arms: Array[Dictionary] = [] # texture, angle, reach, mirrored


## Adds `effect` to the arena just beneath the Hero (and so beneath the enemies too,
## which are drawn after the Hero) at world position `at`. `hero` may be null.
static func place(effect: Node2D, fallback_parent: Node, hero: Node, at: Vector2) -> void:
	if hero != null and hero.get_parent() != null:
		var parent := hero.get_parent()
		parent.add_child(effect)
		parent.move_child(effect, hero.get_index())
	else:
		fallback_parent.add_child(effect)
	effect.global_position = at


## True if `point` (world) is inside the damage area (an ellipse; never drawn).
func contains(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y / FLATTEN).length() <= radius


## The impact.
func erupt() -> void:
	_erupted = true
	_erupt_time = 0.0
	if cracks:
		CombatFx.burst(get_parent(), global_position, Color(0.5, 0.45, 0.4), 18, 0.6, 60.0, 200.0, Vector2.UP, 150.0, 260.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not cracks:
		return
	var turn := randf() * TAU
	var first := randi() % BRANCHES.size()
	for i in ARMS:
		_arms.append({
			"texture": BRANCHES[(first + i) % BRANCHES.size()],
			# uneven spacing and length, so it never reads as a wheel or a circle
			"angle": turn + TAU * i / ARMS + randf_range(-0.38, 0.38),
			"reach": radius * randf_range(0.95, 1.3),
			"mirror": randf() < 0.5,
		})


func _process(delta: float) -> void:
	_time += delta
	if _erupted:
		_erupt_time += delta
		if _erupt_time > (LINGER + FADE if cracks else 0.8):
			queue_free()
	queue_redraw()


func _draw() -> void:
	if cracks:
		_draw_cracks()
	else:
		_draw_burst()


func _draw_cracks() -> void:
	var warn := clampf(_time / warn_time, 0.0, 1.0)
	var grow := 0.18 + 0.3 * warn # hairlines creeping out during the wind-up
	var strength := 0.25 + 0.35 * warn
	if _erupted:
		grow = lerpf(0.5, 1.0, clampf(_erupt_time / 0.12, 0.0, 1.0)) # splits open
		strength = clampf(1.0 - (_erupt_time - LINGER) / FADE, 0.0, 1.0)
	var flash := clampf(1.0 - _erupt_time / 0.35, 0.0, 1.0) if _erupted else 0.0
	for arm: Dictionary in _arms:
		var texture: Texture2D = arm["texture"]
		var size := texture.get_size()
		var length: float = arm["reach"] * grow
		var scale_to := length / size.x
		# squash the whole direction onto the floor, then lay the branch along it
		var base := Transform2D(Vector2(1.0, 0.0), Vector2(0.0, SPREAD_FLATTEN), Vector2.ZERO)
		var lay := Transform2D(float(arm["angle"]), Vector2(scale_to, scale_to * (-1.0 if arm["mirror"] else 1.0)), 0.0, Vector2.ZERO)
		draw_set_transform_matrix(base * lay)
		var at := Vector2(-6.0, -size.y / 2.0)
		# Shrunk to fit a slam the art's fissures get hair-thin, so dark copies nudged a
		# few world pixels each way widen the splits (only once the ground has broken).
		if _erupted:
			var shade := Color(0.12, 0.08, 0.06, strength * 0.9)
			for step: Vector2 in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4), Vector2(3, 3), Vector2(-3, -3)]:
				draw_texture(texture, at + step / scale_to, shade)
		# then the artwork's own colours, so it belongs to the floor, and a brighter
		# pass that lifts the broken slab edges and embers out of the dim arena
		draw_texture(texture, at, Color(1.0, 1.0, 1.0, strength))
		draw_texture(texture, at, Color(2.1 + flash * 1.5, 1.7 + flash, 1.45 + flash * 0.6, strength * 0.75))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_burst() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, FLATTEN))
	var warn := clampf(_time / warn_time, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_time * 16.0)
	if not _erupted:
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.08 + 0.16 * warn))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(color.r, color.g, color.b, 0.5 + 0.4 * pulse), 4.0)
		draw_arc(Vector2.ZERO, radius * warn, 0.0, TAU, 64, Color(1, 1, 1, 0.55), 2.0)
	else:
		var k := clampf(_erupt_time / 0.35, 0.0, 1.0)
		var f := clampf(1.0 - _erupt_time / 0.7, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * k, Color(color.r, color.g, color.b, 0.35 * f))
		draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 64, Color(1, 1, 1, 0.8 * f), 5.0)
