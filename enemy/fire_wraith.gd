class_name FireWraith
extends Enemy
## The Wisp (waves 6-7): a floating suit of armour with a flame for a head. It never
## stands still: it glides, rises, sinks, sways and drifts like a ghost, even while
## attacking. Its fire drains the Hero's MANA. Only a wisp with `fireball_damage`
## (the green one) also has a second, separate attack: a fireball that takes HEALTH.
##  - fire breath: gathers fire in its hand and launches a FireBolt at the Hero;
##  - power-up volley: plays its power-up animation, then looses fans of FireBolts,
##    one after another across the fan, aimed where the Hero stood as each fan began;
##  - flame burst: when the Hero gets close, a warning ring, then one blast.
## The attacks are spaced across all enemies by AttackGate.

const STATE_CAST: StringName = &"fire_projectile"
const STATE_POWERUP: StringName = &"power_up"
const STATE_VOLLEY: StringName = &"fire_volley"
const STATE_BURST: StringName = &"flame_burst"
const STATE_HP_FIRE: StringName = &"health_fireball"
const GLOW: Script = preload("res://enemy/spawn_effect.gd")
## Art of the health-taking fireball: deliberately the orange flame, so it can never be
## mistaken for the green mana bolts.
const HP_FIRE_ART: Texture2D = preload("res://assets/wisp_sprites/wraith_wave6_bolt.png")
## The supplied whoosh, played as the fire leaves the wisp.
const SFX_WHOOSH: AudioStream = preload("res://assets/wisp_sprites/whoosh.mp3")

## Preferred distance from the Hero.
@export var keep_distance: float = 300.0
@export var bolt_range: float = 560.0
@export var bolt_speed: float = 520.0
## 0 = aim at the Hero, 1 = lead fully for the Hero's movement.
@export var bolt_lead: float = 0.0
@export var bolt_texture: Texture2D
@export var flame_color: Color = Color(1.0, 0.4, 0.15)
## Mana taken by a fireball that hits.
@export var mana_drain: int = 15
## Power-up volley: how many fans, bolts per fan, the angle a fan covers, and timing.
@export var volley_fans: int = 1
@export var volley_bolts: int = 5
@export var volley_spread_degrees: float = 56.0
## Seconds between two bolts of a fan, and between two fans.
@export var volley_bolt_gap: float = 0.09
@export var volley_fan_gap: float = 0.45
@export var volley_speed: float = 430.0
## Mana taken by each volley bolt that hits.
@export var volley_mana_drain: int = 8
@export var volley_cooldown: float = 9.0
## Length of the power-up animation that must finish before anything is fired.
@export var powerup_time: float = 1.05
## Flame burst.
@export var burst_trigger: float = 160.0
@export var burst_radius: float = 170.0
@export var burst_mana_drain: int = 30
@export var burst_windup: float = 0.8
@export var burst_cooldown: float = 6.0
@export var whoosh_volume_db: float = 2.0
## Second attack (0 = this wisp does not have it): a fireball that takes HEALTH.
@export var fireball_damage: int = 0
@export var fireball_cooldown: float = 5.0
@export var fireball_speed: float = 430.0
@export var fireball_range: float = 640.0
## How far (pixels) and how fast the ghostly drift carries it.
@export var float_height: float = 11.0
@export var drift_strength: float = 0.55

## The single voice of this wisp: restarting it can never overlap itself.
var whoosh_player: AudioStreamPlayer2D

var _phase: StringName = &""
var _phase_left: float = 0.0
var _burst_left: float = 0.0
var _released: bool = false
var _ring: QuakeEffect
var _orbit: float = 1.0
var _volley_left: float = 0.0
var _fans_done: int = 0
var _bolts_done: int = 0
var _shot_left: float = 0.0
var _aim_angle: float = 0.0
var _fireball_left: float = 0.0
# every wisp floats to its own rhythm: random phases and pace
var _float_time: float = 0.0
var _float_rate: float = 1.0
var _phases: Array[float] = []
var _glide: Vector2 = Vector2.ZERO
var _halo: Sprite2D


## Takes `amount` mana from the Hero (never below zero) and updates the mana bar.
## The Hero's health system is never touched.
static func drain_mana(hero: Node, amount: int) -> void:
	if hero == null or not ("mana" in hero) or amount <= 0:
		return
	hero.mana = maxi(0, hero.mana - amount)
	if hero.has_signal("mana_changed"):
		hero.mana_changed.emit(hero.mana, hero.max_mana)


func _ready() -> void:
	super._ready()
	_orbit = 1.0 if randf() < 0.5 else -1.0
	_burst_left = 1.5
	_volley_left = randf_range(2.5, 5.0) # wisps do not all power up together
	_fireball_left = randf_range(1.5, 3.5)
	_float_time = randf() * 40.0
	_float_rate = randf_range(0.82, 1.2)
	for i in 4:
		_phases.append(randf() * TAU)
	_build_halo()
	whoosh_player = AudioStreamPlayer2D.new()
	whoosh_player.stream = SFX_WHOOSH
	whoosh_player.volume_db = whoosh_volume_db
	whoosh_player.max_distance = 3000.0
	whoosh_player.attenuation = 0.5
	add_child(whoosh_player)


# A soft pool of the flame's colour behind the body, so the dark armour stands out
# from the dark floor without covering it.
func _build_halo() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo = Sprite2D.new()
	_halo.texture = GLOW.glow_texture()
	_halo.material = additive
	_halo.modulate = Color(flame_color.r, flame_color.g, flame_color.b, 0.3)
	_halo.position = Vector2(0, -95)
	_halo.scale = Vector2(5.5, 6.5)
	add_child(_halo)
	move_child(_halo, 0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_dead and not _spawning:
		_float(delta)


# The ghost float, layered on the art every frame (attacking and staggered included):
# uneven rise and fall from unrelated sine waves, a sideways sway, a lean into the
# direction of travel and a slow breathing stretch.
func _float(delta: float) -> void:
	_float_time += delta * _float_rate
	var t := _float_time
	var rise := sin(t * 1.7 + _phases[0]) * 0.62 + sin(t * 0.73 + _phases[1]) * 0.5 + sin(t * 3.1 + _phases[2]) * 0.16
	var sway := sin(t * 0.97 + _phases[3]) * 8.0 + sin(t * 2.23 + _phases[0]) * 3.0
	_sprite.offset = Vector2(sway, rise * float_height - 8.0)
	_sprite.rotation = clampf(velocity.x / maxf(speed, 1.0), -1.0, 1.0) * 0.16 + sin(t * 1.31 + _phases[1]) * 0.06
	var breathe := sin(t * 2.6 + _phases[2]) * 0.028
	_sprite.scale = _base_scale * Vector2(1.0 - breathe, 1.0 + breathe)
	if _halo != null:
		_halo.position = Vector2(sway, -95.0 + rise * float_height)
		_halo.modulate.a = 0.27 + 0.07 * sin(t * 4.3 + _phases[3])


# A wandering velocity that never repeats on a short loop and is never zero for long.
func _drift() -> Vector2:
	var t := _float_time
	var wander := Vector2(sin(t * 0.83 + _phases[0]) + 0.6 * sin(t * 1.93 + _phases[1]),
			cos(t * 0.67 + _phases[2]) + 0.6 * cos(t * 1.57 + _phases[3]))
	# where the waves cancel out it would hang still: keep it creeping on a slow curl
	if wander.length() < 0.5:
		wander = Vector2.from_angle(t * 0.9 + _phases[0]) * 0.5
	return wander * speed * drift_strength


# With nobody to fight (the Hero is down) it keeps haunting the room.
func _update_taunt(_delta: float, player: Node2D) -> void:
	if is_instance_valid(player):
		_face(player)
	velocity = _drift()
	_set_state(STATE_IDLE)


func _update_animation() -> void:
	if _busy():
		return
	# its trailing "movement" frames for a fast glide, the flickering hover otherwise
	var gliding := velocity.length() > speed * 0.75
	_sprite.play(&"walk_side" if gliding else &"idle")
	if gliding and absf(velocity.x) > 5.0:
		_sprite.flip_h = velocity.x < 0.0


func _exit_tree() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()


func _busy() -> bool:
	return _phase != &""


func _can_stun() -> bool:
	# the blast is already on its way; a powering-up wisp is not knocked out of it
	return _phase != &"burst" and _phase != &"powerup" and _phase != &"volley"


func _cancel_actions() -> void:
	super._cancel_actions()
	if is_instance_valid(_ring) and _phase == &"burst" and not _released:
		_ring.queue_free()
	_phase = &""


func _engage(target: Node2D, delta: float) -> void:
	_burst_left = maxf(0.0, _burst_left - delta)
	_volley_left = maxf(0.0, _volley_left - delta)
	_fireball_left = maxf(0.0, _fireball_left - delta)
	if _phase != &"":
		# still drifting while it attacks (barely during a burst, whose ring stays put)
		velocity = _steer(_drift() * (0.25 if _phase == &"burst" else 0.6))
		_run_phase(target, delta)
		return
	_face(target)
	var distance := global_position.distance_to(target.global_position)
	if distance <= burst_trigger and _burst_left <= 0.0 and AttackGate.try_claim_heavy():
		_start_burst()
	elif _volley_left <= 0.0 and distance <= bolt_range + 80.0 and AttackGate.try_claim_heavy():
		_start_powerup()
	elif fireball_damage > 0 and _fireball_left <= 0.0 and distance <= fireball_range and AttackGate.try_claim():
		_phase = &"fireball"
		_phase_left = 0.75
		_released = false
		_set_state(STATE_HP_FIRE)
		_sprite.play(&"cast")
	elif distance <= bolt_range and _attack_timer.is_stopped() and AttackGate.try_claim():
		_phase = &"cast"
		_phase_left = 0.6
		_released = false
		_set_state(STATE_CAST)
		_sprite.play(&"cast")
	else:
		_hover(target, distance)


# Floats in toward its preferred range, backs off if the Hero is too close, and
# drifts sideways around the Hero in between, so it never sits still as a target.
func _hover(target: Node2D, distance: float) -> void:
	var to_hero := global_position.direction_to(target.global_position)
	var desired := to_hero.orthogonal() * _orbit * speed * 0.5
	if distance > keep_distance + 50.0:
		desired = to_hero * speed
	elif distance < keep_distance - 70.0:
		desired = -to_hero * speed
	# ease toward the wanted course, so it glides and swings round instead of snapping
	_glide = _glide.lerp(desired + _drift(), 0.06)
	velocity = _steer(_glide)
	_set_state(STATE_CHASE)
	if _blocked_time > 0.2:
		_orbit = -_orbit


func _run_phase(target: Node2D, delta: float) -> void:
	_phase_left -= delta
	match _phase:
		&"cast":
			_face(target)
			if not _released and (_sprite.frame >= 5 or _phase_left <= 0.1):
				_released = true
				_throw(target)
			if _phase_left <= 0.0:
				_phase = &""
		&"fireball":
			_face(target)
			if not _released and (_sprite.frame >= 5 or _phase_left <= 0.2):
				_released = true
				_throw_health_fire(target)
			if _phase_left <= 0.0:
				_phase = &""
		&"powerup":
			_face(target)
			if _phase_left <= 0.0: # only once the power-up has fully played
				_fans_done = 0
				_start_fan(target)
		&"volley":
			_run_volley(target, delta)
		&"burst":
			if not _released and _phase_left <= 0.45:
				_released = true
				_explode(target)
			elif not _released:
				_sprite.frame = mini(_sprite.frame, 2) # holds the gathering frames until release
			if _phase_left <= 0.0:
				_phase = &""


func _throw(target: Node2D) -> void:
	_attack_timer.start()
	whoosh_player.play()
	var aim := target.global_position
	if bolt_lead > 0.0 and target is CharacterBody2D:
		var flight := _hand().distance_to(aim) / bolt_speed
		aim += (target as CharacterBody2D).velocity * flight * bolt_lead
	_launch_bolt((aim - _hand()).angle(), bolt_speed, mana_drain)


# The green wisp's second attack: aimed at the Hero, takes health, once.
func _throw_health_fire(target: Node2D) -> void:
	_fireball_left = fireball_cooldown
	_attack_timer.start()
	whoosh_player.play()
	var bolt := FireBolt.new()
	bolt.texture = HP_FIRE_ART
	bolt.glow = Color(1.0, 0.45, 0.1)
	bolt.hp_damage = fireball_damage
	bolt.speed = fireball_speed
	bolt.max_distance = fireball_range + 260.0
	get_parent().add_child(bolt)
	bolt.global_position = _hand()
	bolt.launch(target.global_position - _hand())


func _hand() -> Vector2:
	return global_position + Vector2(30.0 * _facing(), 0.0)


func _launch_bolt(angle: float, bolt_velocity: float, drain: int) -> FireBolt:
	var bolt := FireBolt.new()
	bolt.texture = bolt_texture
	bolt.glow = flame_color
	bolt.mana_drain = drain
	bolt.speed = bolt_velocity
	bolt.max_distance = bolt_range + 300.0
	get_parent().add_child(bolt)
	bolt.global_position = _hand()
	bolt.launch(Vector2.from_angle(angle))
	return bolt


# ---- power-up volley ----

func _start_powerup() -> void:
	_phase = &"powerup"
	_phase_left = powerup_time
	_set_state(STATE_POWERUP)
	_sprite.play(&"powerup")
	CombatFx.burst(get_parent(), global_position + Vector2(0, -90), flame_color, 10, powerup_time, 20.0, 60.0, Vector2.UP, 180.0, -50.0)


# One fan: the casting swing plays, and the bolts leave one by one as the hand comes
# through. The aim is fixed here, so a Hero who keeps moving slips the later bolts.
func _start_fan(target: Node2D) -> void:
	_phase = &"volley"
	_set_state(STATE_VOLLEY)
	_face(target)
	_aim_angle = (target.global_position - _hand()).angle()
	_bolts_done = 0
	_shot_left = 0.0
	_sprite.play(&"cast")
	_sprite.frame = 0


func _run_volley(_target: Node2D, delta: float) -> void:
	if _bolts_done < volley_bolts:
		if _sprite.animation == &"cast" and _sprite.frame < 4:
			return # still drawing back
		_shot_left -= delta
		if _shot_left > 0.0:
			return
		_shot_left = volley_bolt_gap
		if _bolts_done == 0:
			whoosh_player.play()
		var step := deg_to_rad(volley_spread_degrees) / maxi(1, volley_bolts - 1)
		# fans alternate their sweep direction and every other one fills the gaps
		var index := _bolts_done if _fans_done % 2 == 0 else volley_bolts - 1 - _bolts_done
		var offset := -deg_to_rad(volley_spread_degrees) / 2.0 + step * index
		if _fans_done % 2 == 1:
			offset += step * 0.5
		_launch_bolt(_aim_angle + offset, volley_speed, volley_mana_drain)
		_bolts_done += 1
		if _bolts_done == volley_bolts:
			_fans_done += 1
			_shot_left = volley_fan_gap
		return
	_shot_left -= delta
	if _shot_left > 0.0:
		return
	if _fans_done < volley_fans:
		_start_fan(_target)
		return
	_phase = &""
	_volley_left = volley_cooldown
	_attack_timer.start()
	_set_state(STATE_IDLE)


func _start_burst() -> void:
	_phase = &"burst"
	_phase_left = burst_windup + 0.45
	_released = false
	_set_state(STATE_BURST)
	_sprite.play(&"burst")
	_ring = QuakeEffect.new()
	_ring.cracks = false
	_ring.radius = burst_radius
	_ring.warn_time = burst_windup
	_ring.color = flame_color
	QuakeEffect.place(_ring, get_parent(), get_tree().get_first_node_in_group("player"), global_position)


func _explode(target: Node2D) -> void:
	_burst_left = burst_cooldown
	whoosh_player.play()
	if is_instance_valid(_ring):
		_ring.erupt()
		# once, at the moment of the blast
		if _is_alive(target) and _ring.contains(target.global_position):
			drain_mana(target, burst_mana_drain)
	_sprite.play(&"burst")
	_sprite.frame = 3
	CombatFx.shake(get_tree(), 6.0, 0.3)
	CombatFx.burst(get_parent(), global_position + Vector2(0, -40), flame_color, 18, 0.5, 80.0, 220.0, Vector2.UP, 180.0, 60.0)


func _death_animation() -> void:
	if _halo != null:
		create_tween().tween_property(_halo, "modulate:a", 0.0, 0.4)
	_sprite.play(&"death")
	await _sprite.animation_finished
	var fade := create_tween()
	fade.tween_property(_sprite, "modulate:a", 0.0, 0.3)
	await fade.finished
