class_name ShadowWolf
extends Enemy
## Waves 5-7. A fast pack hunter. The pack spreads into slots around the Hero; a wolf
## whose cooldown is ready crouches (warning), leaps along the line it locked, and bites
## on landing. A bite that connects hurts and poisons (see Poison). A missed leap does
## nothing. Wolves with `revive_uses` (waves 6-7) can howl to raise a fallen packmate.
##
## A beaten wolf first "falls": it stops counting as alive, ends any poison it owns,
## and leaves a wisp of shadow. It tells the wave it is dead only once no living
## packmate can still revive it, so the wave never ends while a revival is possible.

const STATE_CROUCH: StringName = &"crouching"
const STATE_LEAP: StringName = &"hunting_leap"
const STATE_BITE: StringName = &"poison_bite"
const STATE_HOWL: StringName = &"howling"
const STATE_FALLEN: StringName = &"fallen"
const STATE_REVIVING: StringName = &"reviving"
const PACK: StringName = &"shadow_wolves"

## Leaps when the Hero is within this distance (and farther than leap_min).
@export var leap_range: float = 280.0
@export var leap_min: float = 70.0
## Warning crouch before the leap.
@export var crouch_time: float = 0.45
@export var leap_time: float = 0.32
## The bite lands if the Hero is this close when the wolf touches down.
@export var bite_radius: float = 80.0
## Poison countdown started by a first bite, and how much each later bite cuts it.
@export var poison_time: float = 30.0
@export var poison_cut: float = 3.0
## How many fallen packmates this wolf can raise (0 = no howl).
@export var revive_uses: int = 0
## Health a raised wolf comes back with, as a share of its maximum.
@export var revive_health_ratio: float = 0.6
@export var howl_time: float = 1.6
## Seconds between howls.
@export var howl_cooldown: float = 4.0
## The howl. Assign the supplied recording in the Inspector.
@export var howl_sound: AudioStream
## Howl loudness. It plays at full volume wherever the wolf is (not faded by distance),
## so it is always heard over the music.
@export var howl_volume_db: float = 2.0
## Colour of the revival effect (wave 7 uses a stronger one).
@export var revive_color: Color = Color(0.55, 0.3, 1.0)

## Revivals this wolf has performed, and the names of the wolves that raised it.
var revives_done: int = 0
var raised_by: Array[String] = []
## True while it lies fallen (it may still be raised).
var fallen: bool = false

var _phase: StringName = &""
var _phase_left: float = 0.0
var _leap_from: Vector2 = Vector2.ZERO
var _leap_to: Vector2 = Vector2.ZERO
var _howl_left: float = 0.0
var _howl_target: ShadowWolf
var _corpse_ready: bool = false
var _reserved_by: ShadowWolf
var _ring_left: float = 0.0
## The howl now playing (kept so tests and callers can check it).
var howl_player: AudioStreamPlayer


func _ready() -> void:
	super._ready()
	# the black and white sheets have different cell heights: stand each on its paws
	var cell := _sprite.sprite_frames.get_frame_texture(&"idle", 0).get_height()
	_sprite.position.y = 12.0 - (cell / 2.0 - 2.0) * _sprite.scale.y
	_base_position = _sprite.position
	add_to_group(PACK)
	_howl_left = randf_range(1.0, howl_cooldown)


func revives_left() -> int:
	return maxi(0, revive_uses - revives_done)


func _busy() -> bool:
	return _phase != &""


func _can_stun() -> bool:
	return _phase == &"" or _phase == &"crouch" or _phase == &"recover"


func _cancel_actions() -> void:
	super._cancel_actions()
	if _phase == &"howl":
		_release_target()
	_phase = &""
	_sprite.rotation = 0.0


func _update_animation() -> void:
	if _busy() or _taunt != &"":
		return
	if velocity == Vector2.ZERO:
		_sprite.play(&"idle")
		return
	if absf(velocity.x) > 5.0:
		_sprite.flip_h = velocity.x < 0.0
	_sprite.play(&"run" if velocity.length() > speed * 0.6 else &"walk_side")


func _engage(target: Node2D, delta: float) -> void:
	_howl_left = maxf(0.0, _howl_left - delta)
	if _phase != &"":
		_run_phase(target, delta)
		return
	var distance := global_position.distance_to(target.global_position)
	if revives_left() > 0 and _howl_left <= 0.0:
		var fallen_mate := _find_fallen_mate()
		if fallen_mate != null:
			_start_howl(fallen_mate)
			return
	if distance <= leap_range and distance >= leap_min and _attack_timer.is_stopped() and AttackGate.try_claim():
		_phase = &"crouch"
		_phase_left = crouch_time
		_set_state(STATE_CROUCH)
		_face(target)
		_sprite.play(&"crouch")
		return
	# Waiting for the next leap: the pack fans out into slots around the Hero instead
	# of queueing in a line, so leaps come from different sides.
	velocity = _steer_toward_slot(target) if not _attack_timer.is_stopped() else \
			_steer(global_position.direction_to(target.global_position) * speed)
	_set_state(STATE_CHASE if velocity != Vector2.ZERO else STATE_IDLE)
	if velocity == Vector2.ZERO:
		_face(target)


func _run_phase(target: Node2D, delta: float) -> void:
	_phase_left -= delta
	match _phase:
		&"crouch":
			_face(target)
			if _phase_left <= 0.0:
				_phase = &"leap"
				_phase_left = leap_time
				_set_state(STATE_LEAP)
				_sprite.play(&"leap")
				_leap_from = global_position
				var to_hero := target.global_position - global_position
				# commits to the spot it saw: a Hero who moves away makes it miss
				_leap_to = global_position + to_hero.normalized() * minf(to_hero.length() + 20.0, leap_range + 40.0)
		&"leap":
			var k := clampf(1.0 - _phase_left / leap_time, 0.0, 1.0)
			velocity = (_leap_from.lerp(_leap_to, k) - global_position) / maxf(delta, 0.001)
			_sprite.offset.y = -sin(PI * k) * 34.0
			if _phase_left <= 0.0:
				_bite(target)
		&"bite":
			if _phase_left <= 0.0:
				_phase = &"recover"
				_phase_left = 0.35
				_sprite.play(&"idle")
		&"recover":
			if _phase_left <= 0.0:
				_phase = &""
				_set_state(STATE_IDLE)
		&"howl":
			var raised := minf(1.0, (howl_time - _phase_left) * 4.0)
			_sprite.rotation = -0.4 * _facing() * raised # head thrown back
			_sprite.offset.y = -4.0 * raised + sin(_clock * 30.0) * 1.5 * raised # the body shakes with the howl
			_ring_left -= delta
			if _ring_left <= 0.0: # rings of sound roll out while it howls
				_ring_left = 0.4
				_ring(global_position, 110.0 + 50.0 * revive_uses, 0.6 + 0.2 * revive_uses)
			if _phase_left <= 0.0:
				_finish_howl()


func _bite(target: Node2D) -> void:
	_phase = &"bite"
	_phase_left = 0.33
	_attack_timer.start()
	_set_state(STATE_BITE)
	_sprite.offset.y = 0.0
	_sprite.play(&"bite")
	if _is_alive(target) and target.has_method("take_damage") \
			and global_position.distance_to(target.global_position) <= bite_radius:
		target.take_damage(attack_damage)
		if _is_alive(target): # a bite that killed outright needs no poison
			Poison.bite(target, self, poison_time, poison_cut)
		CombatFx.burst(get_parent(), target.global_position + Vector2(0, -50), Color(0.4, 1.0, 0.2), 10, 0.5, 40.0, 120.0, Vector2.UP, 160.0, 120.0)


# ---- howl and revival ----

func _find_fallen_mate() -> ShadowWolf:
	var best: ShadowWolf = null
	for node in get_tree().get_nodes_in_group(PACK):
		var wolf := node as ShadowWolf
		if wolf != null and wolf != self and wolf.fallen and wolf._corpse_ready and wolf._reserved_by == null:
			if best == null or wolf.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
				best = wolf
	return best


func _start_howl(mate: ShadowWolf) -> void:
	mate._reserved_by = self # nobody else may raise this one meanwhile
	_howl_target = mate
	_phase = &"howl"
	_phase_left = howl_time
	_set_state(STATE_HOWL)
	_sprite.play(&"howl")
	_ring_left = 0.0
	_play_howl()


# The howl gets a player of its own under the arena: it is not faded by distance,
# and it keeps sounding even if this wolf is struck down or removed mid-howl.
func _play_howl() -> void:
	if howl_sound == null:
		push_warning("ShadowWolf: no howl_sound assigned")
		return
	howl_player = AudioStreamPlayer.new()
	howl_player.stream = howl_sound
	howl_player.volume_db = howl_volume_db
	get_parent().add_child(howl_player)
	howl_player.finished.connect(howl_player.queue_free)
	howl_player.play()


func _finish_howl() -> void:
	_phase = &""
	_sprite.rotation = 0.0
	_sprite.offset = Vector2.ZERO
	_howl_left = howl_cooldown
	var mate := _howl_target
	_howl_target = null
	if is_instance_valid(mate) and mate.fallen and mate._reserved_by == self and revives_left() > 0:
		revives_done += 1
		mate._raise(self)
	elif is_instance_valid(mate) and mate._reserved_by == self:
		mate._reserved_by = null
	_set_state(STATE_IDLE)
	recheck_pack(get_tree())


func _release_target() -> void:
	if is_instance_valid(_howl_target) and _howl_target._reserved_by == self:
		_howl_target._reserved_by = null
	_howl_target = null
	recheck_pack(get_tree())


## Brings this fallen wolf back into the fight.
func _raise(by: ShadowWolf) -> void:
	raised_by.append(String(by.name))
	_reserved_by = null
	fallen = false
	_corpse_ready = false
	_set_state(STATE_REVIVING)
	_ring(global_position, 120.0, 1.0)
	CombatFx.burst(get_parent(), global_position + Vector2(0, -30), revive_color, 24, 0.8, 30.0, 140.0, Vector2.UP, 120.0, -40.0)
	_sprite.rotation = 0.0
	_sprite.position = _base_position
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var crowded := false
	for other: Node2D in get_tree().get_nodes_in_group("enemies"):
		if other.global_position.distance_to(global_position) < separation_radius:
			crowded = true
	if crowded and player != null:
		var spot := CombatFx.free_spot(get_world_2d(), global_position, 60.0, 180.0, 45.0,
				player.global_position, 140.0, [get_rid()])
		if spot != Vector2.INF:
			global_position = spot
	_sprite.play(&"revive")
	create_tween().tween_property(_sprite, "modulate:a", 1.0, 0.5)
	await _sprite.animation_finished
	if not is_inside_tree():
		return
	_health = maxi(1, roundi(max_health * revive_health_ratio))
	_hp_bar.set_health(_health)
	_hp_bar.visible = true
	add_to_group("enemies")
	$CollisionShape2D.set_deferred("disabled", false)
	is_dead = false
	_attack_timer.start() # a breath before it hunts again
	_set_state(STATE_IDLE)


func _ring(at: Vector2, radius: float, strength: float) -> void:
	var ring := QuakeEffect.new()
	ring.cracks = false
	ring.radius = radius
	ring.warn_time = 0.01
	ring.color = revive_color
	ring.modulate.a = strength
	get_parent().add_child(ring)
	ring.global_position = at
	ring.erupt()


# ---- falling and final death ----

func _die() -> void:
	_mark_dead(false) # not yet: a packmate may still raise it
	fallen = true
	_set_state(STATE_FALLEN)
	Poison.wolf_down(get_tree(), self) # the Hero beat the wolf that poisoned them
	await _death_animation()
	if not is_inside_tree() or not fallen:
		return
	_corpse_ready = true
	# a packmate that can still howl answers promptly
	for node in get_tree().get_nodes_in_group(PACK):
		var mate := node as ShadowWolf
		if mate != null and mate != self and not mate.is_dead and mate.revives_left() > 0:
			mate._howl_left = minf(mate._howl_left, randf_range(0.8, 1.6))
	recheck_pack(get_tree())


func _death_animation() -> void:
	_sprite.offset = Vector2.ZERO
	_sprite.play(&"death")
	await _sprite.animation_finished
	var fade := create_tween()
	fade.tween_property(_sprite, "modulate:a", 0.35, 0.4) # a lingering wisp of shadow


## When no living wolf can raise anyone any more, every fallen wolf that is not being
## raised right now is dead for good: it tells the wave and fades away.
static func recheck_pack(tree: SceneTree) -> void:
	if tree == null:
		return
	var wolves := tree.get_nodes_in_group(PACK)
	for node in wolves:
		var wolf := node as ShadowWolf
		if wolf != null and not wolf.fallen and not wolf.is_dead and wolf.revives_left() > 0:
			return # someone can still howl
	for node in wolves:
		var wolf := node as ShadowWolf
		if wolf != null and wolf.fallen and wolf._corpse_ready and wolf._reserved_by == null:
			wolf._finish()


func _finish() -> void:
	fallen = false
	remove_from_group(PACK)
	_announce_death()
	var fade := create_tween()
	fade.tween_property(_sprite, "modulate:a", 0.0, 0.5)
	fade.tween_callback(queue_free)
