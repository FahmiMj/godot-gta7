class_name WispGolem
extends Enemy
## Wave 7's sub-boss: stones and wisp-fire fused into one creature. It appears (rocks
## gather, fire pours in) only after the whole wave is dead, then fights with:
##  - rock slam (near): the floor cracks open, takes HEALTH inside the area;
##  - molten comet (far): a thrown fireball with debris, takes HEALTH;
##  - soul flare (mid): a fan of wisp bolts that drains MANA.
## One attack at a time with a breather between. Too massive to be stunned.

const STATE_APPEAR: StringName = &"appearing"
const STATE_SLAM: StringName = &"rock_slam"
const STATE_COMET: StringName = &"molten_comet"
const STATE_FLARE: StringName = &"soul_flare"
const APPEAR_SOUND: AudioStream = preload("res://assets/sub_boss/sound.mp3")
const SLAM_SOUND: AudioStream = preload("res://assets/audio/hammer_slam.wav")
const FIRE_SOUND: AudioStream = preload("res://assets/wisp_sprites/whoosh.mp3")
const DEATH_SOUND: AudioStream = preload("res://assets/golem_sprites/SPAWN_DIE.mp3")
const FLARE_ART: Texture2D = preload("res://assets/wisp_sprites/wraith_wave6_bolt.png")
const GLOW: Script = preload("res://enemy/spawn_effect.gd")
const FIRE: Color = Color(1.0, 0.55, 0.12)
const ROCK: Color = Color(0.36, 0.31, 0.3)

@export var slam_damage: int = 34
@export var slam_radius: float = 270.0
@export var slam_windup: float = 1.0
@export var slam_cooldown: float = 6.5
@export var comet_damage: int = 24
@export var comet_speed: float = 480.0
@export var comet_cooldown: float = 3.4
@export var flare_bolts: int = 7
@export var flare_spread_degrees: float = 96.0
@export var flare_mana_drain: int = 10
@export var flare_cooldown: float = 10.0
## Breather after any attack.
@export var attack_gap: float = 1.2
## Seconds of drifting rubble and fire before the body starts to rise.
@export var gather_time: float = 1.1

var _phase: StringName = &""
var _phase_left: float = 0.0
var _released: bool = false
var _slam_left: float = 2.5
var _comet_left: float = 1.0
var _flare_left: float = 5.0
var _gap: float = 0.8
var _hurt_left: float = 0.0
var _quake: QuakeEffect
var _embers: CPUParticles2D
var _halo: Sprite2D


func _ready() -> void:
	super._ready()
	var cell := _sprite.sprite_frames.get_frame_texture(&"idle", 0).get_height()
	_sprite.position.y = 14.0 - (cell / 2.0 - 2.0) * _sprite.scale.y
	_base_position = _sprite.position
	# its own bar replaces the ordinary one
	_hp_bar.queue_free()
	_hp_bar = HybridHealthBar.create(self, max_health, hp_bar_height)
	_build_glow()


func _build_glow() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo = Sprite2D.new()
	_halo.texture = GLOW.glow_texture()
	_halo.material = additive
	_halo.modulate = Color(FIRE.r, FIRE.g, FIRE.b, 0.3)
	_halo.position = Vector2(0, -110)
	_halo.scale = Vector2(8.0, 9.0)
	add_child(_halo)
	move_child(_halo, 0) # behind the body
	_embers = CPUParticles2D.new()
	_embers.texture = GLOW.glow_texture()
	_embers.material = additive
	_embers.amount = 14
	_embers.lifetime = 1.1
	_embers.position = Vector2(0, -70)
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.emission_rect_extents = Vector2(70, 70)
	_embers.direction = Vector2.UP
	_embers.spread = 20.0
	_embers.gravity = Vector2(0, -50)
	_embers.initial_velocity_min = 15.0
	_embers.initial_velocity_max = 50.0
	_embers.scale_amount_min = 0.12
	_embers.scale_amount_max = 0.3
	_embers.color = Color(FIRE.r, FIRE.g, FIRE.b, 0.8)
	add_child(_embers)


func _draw() -> void:
	draw_set_transform(Vector2(0, 10), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 74.0, Color(0, 0, 0, 0.35))


# ---- the appearance ----

## Rubble rolls in and fire streams into it, then the body rises out of the heap.
## Until it has finished, the boss cannot be hurt, targeted or collided with.
func spawn_in(_duration: float) -> void:
	_spawning = true
	_set_state(STATE_APPEAR)
	remove_from_group("enemies")
	$CollisionShape2D.set_deferred("disabled", true)
	_hp_bar.visible = false
	_embers.emitting = false
	_halo.visible = false
	_sprite.visible = false
	_play(APPEAR_SOUND, 2.0)
	_gather(Color(0.62, 0.55, 0.5), 46, 340.0, 1.0, false)
	_gather(Color(0.48, 0.4, 0.37), 30, 260.0, 0.9, false)
	await get_tree().create_timer(gather_time * 0.5).timeout
	_gather(FIRE, 46, 300.0, 0.9, true)
	await get_tree().create_timer(gather_time * 0.5).timeout
	_sprite.visible = true
	_halo.visible = true
	_sprite.play(&"appear")
	_gather(FIRE, 40, 220.0, 0.9, true)
	CombatFx.shake(get_tree(), 6.0, 1.2)
	await _sprite.animation_finished
	CombatFx.shockwave(get_parent(), global_position, 240.0)
	CombatFx.burst(get_parent(), global_position + Vector2(0, -130), FIRE, 44, 0.8, 90.0, 320.0, Vector2.UP, 180.0, 80.0)
	CombatFx.shake(get_tree(), 20.0, 0.5)
	_sprite.play(&"idle")
	_embers.emitting = true
	_hp_bar.visible = true
	add_to_group("enemies")
	$CollisionShape2D.set_deferred("disabled", false)
	_spawning = false
	_set_state(STATE_IDLE)


# Particles that start on a wide ring and are pulled into the body.
func _gather(color: Color, amount: int, reach: float, life: float, glow: bool) -> void:
	var p := CPUParticles2D.new()
	if glow:
		p.texture = GLOW.glow_texture()
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = additive
		p.scale_amount_min = 0.25
		p.scale_amount_max = 0.7
	else:
		p.scale_amount_min = 13.0 # chunks of stone
		p.scale_amount_max = 28.0
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.35
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RING
	p.emission_ring_radius = reach
	p.emission_ring_inner_radius = reach * 0.8
	p.gravity = Vector2.ZERO
	p.spread = 0.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	# accelerate toward the centre, arriving about when the particle dies
	p.radial_accel_min = -2.0 * reach / (life * life)
	p.radial_accel_max = p.radial_accel_min * 0.85
	p.color = color
	p.z_index = 4
	add_child(p)
	p.position = Vector2(0, -80)
	p.emitting = true
	get_tree().create_timer(life * 2.0 + 0.2).timeout.connect(p.queue_free)


# ---- combat ----

func _exit_tree() -> void:
	if is_instance_valid(_quake) and not _quake.get("_erupted"):
		_quake.queue_free()


func _can_stun() -> bool:
	return false


func _busy() -> bool:
	return _phase != &""


func _cancel_actions() -> void:
	super._cancel_actions()
	if _phase == &"slam" and not _released and is_instance_valid(_quake):
		_quake.queue_free()
	_phase = &""


func _physics_process(delta: float) -> void:
	_hurt_left = maxf(0.0, _hurt_left - delta)
	super._physics_process(delta)


func _engage(target: Node2D, delta: float) -> void:
	_slam_left = maxf(0.0, _slam_left - delta)
	_comet_left = maxf(0.0, _comet_left - delta)
	_flare_left = maxf(0.0, _flare_left - delta)
	if _phase != &"":
		_run_phase(target, delta)
		return
	_gap = maxf(0.0, _gap - delta)
	_face(target)
	var distance := global_position.distance_to(target.global_position)
	if _gap <= 0.0:
		if _slam_left <= 0.0 and distance <= slam_radius * 0.8:
			_start_slam()
			return
		if _flare_left <= 0.0 and distance <= 760.0:
			_start_cast(&"flare", STATE_FLARE)
			return
		if _comet_left <= 0.0 and distance <= 820.0:
			_start_cast(&"comet", STATE_COMET)
			return
	if distance > 160.0:
		velocity = _steer(global_position.direction_to(target.global_position) * speed)
		_set_state(STATE_CHASE)
	else:
		_set_state(STATE_IDLE)


func _start_slam() -> void:
	_phase = &"slam"
	_phase_left = slam_windup + 0.55
	_released = false
	_set_state(STATE_SLAM)
	_sprite.play(&"attack")
	_quake = QuakeEffect.new()
	_quake.radius = slam_radius
	_quake.warn_time = slam_windup
	QuakeEffect.place(_quake, get_parent(), get_tree().get_first_node_in_group("player"), global_position)


func _start_cast(kind: StringName, next_state: StringName) -> void:
	_phase = kind
	_phase_left = 1.0
	_released = false
	_set_state(next_state)
	_sprite.play(&"attack")


func _run_phase(target: Node2D, delta: float) -> void:
	_phase_left -= delta
	if not _released:
		_face(target)
		match _phase:
			&"slam":
				if _phase_left <= 0.55:
					_released = true
					_slam(target)
				else:
					_sprite.frame = mini(_sprite.frame, 2) # holds the fire gathered
			&"comet":
				if _sprite.frame >= 6 or _phase_left <= 0.15:
					_released = true
					_throw_comet(target)
			&"flare":
				if _sprite.frame >= 4 or _phase_left <= 0.3:
					_released = true
					_flare(target)
	if _phase_left <= 0.0:
		_phase = &""
		_gap = attack_gap
		_set_state(STATE_IDLE)


func _slam(target: Node2D) -> void:
	_slam_left = slam_cooldown
	_sprite.frame = 7
	if is_instance_valid(_quake):
		_quake.erupt()
		if _is_alive(target) and target.has_method("take_damage") and _quake.contains(target.global_position):
			target.take_damage(slam_damage) # once, at the impact
	CombatFx.shake(get_tree(), 24.0, 0.5)
	CombatFx.burst(get_parent(), global_position, FIRE, 36, 0.7, 90.0, 300.0, Vector2.UP, 180.0, 200.0)
	CombatFx.burst(get_parent(), global_position, ROCK, 22, 0.8, 80.0, 260.0, Vector2.UP, 150.0, 480.0)
	_play(SLAM_SOUND, 5.0)


func _throw_comet(target: Node2D) -> void:
	_comet_left = comet_cooldown
	var comet := FlameComet.new()
	comet.damage = comet_damage
	comet.speed = comet_speed
	comet.max_distance = 1100.0
	get_parent().add_child(comet)
	var hand := global_position + Vector2(70.0 * _facing(), 0.0)
	comet.global_position = hand
	comet.launch(target.global_position - hand)
	_play(FIRE_SOUND, 6.0)


func _flare(target: Node2D) -> void:
	_flare_left = flare_cooldown
	var aim := (target.global_position - global_position).angle()
	var spread := deg_to_rad(flare_spread_degrees)
	for i in flare_bolts:
		var bolt := FireBolt.new()
		bolt.texture = FLARE_ART
		bolt.glow = FIRE
		bolt.mana_drain = flare_mana_drain
		bolt.speed = 400.0
		bolt.max_distance = 900.0
		get_parent().add_child(bolt)
		bolt.global_position = global_position
		bolt.launch(Vector2.from_angle(aim - spread / 2.0 + spread * i / maxi(1, flare_bolts - 1)))
	_play(FIRE_SOUND, 4.0)


# ---- looks, damage, death ----

func _update_animation() -> void:
	if _busy() or _hurt_left > 0.0:
		return
	if velocity != Vector2.ZERO and absf(velocity.x) > 5.0:
		_sprite.flip_h = velocity.x < 0.0
	_sprite.play(&"walk_side" if velocity != Vector2.ZERO else &"idle")


# A heavy hover: the body rises and settles on its fire.
func _apply_pose() -> void:
	if _spawning or is_dead:
		return
	_sprite.offset = Vector2(0.0, sin(_clock * 2.1) * 3.0 - 2.0)
	_halo.modulate.a = 0.26 + 0.08 * sin(_clock * 3.7)


func take_damage(amount: int) -> void:
	var before := _health
	super.take_damage(amount)
	if is_dead or _health >= before:
		return
	# the rocks flinch and the fire flares; an attack under way is not interrupted
	CombatFx.burst(get_parent(), global_position + Vector2(0, -120), FIRE, 10, 0.4, 70.0, 200.0, Vector2.UP, 180.0, 120.0)
	if not _busy() and _hurt_left <= 0.0:
		_hurt_left = 0.5
		_sprite.play(&"hurt")


func _die() -> void:
	super._die()
	# let the bar be seen running out, then take it away with the body
	_hp_bar.visible = true
	_hp_bar.set_health(0)
	var fade := _hp_bar.create_tween()
	fade.tween_interval(0.7)
	fade.tween_property(_hp_bar, "modulate:a", 0.0, 0.4)
	fade.tween_callback(_hp_bar.hide)


# The rocks collapse and the fire disperses.
func _death_animation() -> void:
	_embers.emitting = false
	create_tween().tween_property(_halo, "modulate:a", 0.0, 1.2)
	_play(DEATH_SOUND, 3.0, 0.3)
	_sprite.self_modulate = Color.WHITE
	_sprite.play(&"death")
	CombatFx.shake(get_tree(), 16.0, 0.8)
	CombatFx.burst(get_parent(), global_position + Vector2(0, -110), FIRE, 40, 1.1, 60.0, 240.0, Vector2.UP, 180.0, -60.0)
	await _sprite.animation_finished
	CombatFx.crumble(get_parent(), global_position + Vector2(0, -30), ROCK)
	await get_tree().create_timer(0.5).timeout
	var fade := create_tween()
	fade.tween_property(_sprite, "modulate:a", 0.0, 0.6)
	await fade.finished


# Full-volume, not positional, on a node of its own under the arena so it is never cut
# off or drowned by distance.
func _play(stream: AudioStream, volume_db: float, from: float = 0.0) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = volume_db
	get_parent().add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play(from)
	return voice
