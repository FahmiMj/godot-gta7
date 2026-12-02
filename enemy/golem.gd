class_name Golem
extends Enemy
## Waves 5-7. A slow stone giant. It walks the Hero down with heavy, audible steps and,
## once the Hero is inside its quake, charges its crystal (the ground cracks spread to
## warn where it will hit), lifts itself and slams: a Hero still inside takes one hit.
## On death it crumbles to rubble, its core gone dark.
## Wave 7 golems (`regenerates`) break into dead rubble at 0 health, re-assemble with
## the core lit again, a fresh health pool and a stronger quake; only the second defeat
## is final.

const STATE_PREPARE: StringName = &"preparing_attack"
const STATE_SLAM: StringName = &"earthquake_slam"
const STATE_BROKEN: StringName = &"broken"
const STATE_REGEN: StringName = &"regenerating"
const SLAM_SOUND: AudioStream = preload("res://assets/audio/hammer_slam.wav")
const STEPS_SOUND: AudioStreamMP3 = preload("res://assets/golem_sprites/footseps.mp3")
const WINDUP_SOUND: AudioStream = preload("res://assets/audio/hammer_jump.wav")
const CRUMBLE_SOUND: AudioStream = preload("res://assets/golem_sprites/SPAWN_DIE.mp3")
## Time between two footfalls in the supplied walking recording.
const STEP_SECONDS: float = 0.6
## Golems allowed to close in on the Hero at once; the rest keep their ring spots, so
## the fight never collapses into one heap.
const MAX_ADVANCING: int = 2

## Ground ellipse hit by the quake (its half-width). This is the Golem's attack range.
@export var quake_radius: float = 260.0
@export var quake_damage: int = 28
## It starts the slam once the Hero is this far inside the quake (share of the radius):
## 1 would slam with the Hero on the very rim, 0.5 only when they are halfway in.
@export_range(0.3, 1.0) var attack_reach: float = 0.85
## Warning time between the cracks appearing and the slam.
@export var quake_windup: float = 1.0
@export var quake_color: Color = Color(0.4, 0.8, 1.0)
## Camera shake when the fists hit the ground (one short, decaying jolt).
@export var quake_shake: float = 18.0
@export var step_volume_db: float = 9.0
@export var slam_volume_db: float = 7.0
@export var death_volume_db: float = 2.0
## Wave 7: survives its first defeat once, rebuilding with phase_two_health.
@export var regenerates: bool = false
@export var phase_two_health: int = 200
## Quake damage, radius and speed multiplier for the rebuilt golem.
@export var phase_two_power: float = 1.25
## How long it lies in pieces before rebuilding.
@export var regen_time: float = 2.4

static var _advancing: Array = []
## The one golem currently voicing the footsteps, so the recording never overlaps itself.
static var _stepper: Golem

## 1, or 2 after it has regenerated.
var combat_phase: int = 1
var regenerating: bool = false
var step_player: AudioStreamPlayer

var _phase: StringName = &""
var _phase_left: float = 0.0
var _quake: QuakeEffect
var _audio: AudioStreamPlayer
var _windup_audio: AudioStreamPlayer


func _ready() -> void:
	super._ready()
	# each golem's sheet has its own cell height; frames sit on the cell's bottom edge,
	# so place the sprite from that to keep the feet on the ground
	var cell := _sprite.sprite_frames.get_frame_texture(&"idle", 0).get_height()
	_sprite.position.y = 14.0 - (cell / 2.0 - 2.0) * _sprite.scale.y
	_base_position = _sprite.position
	# not positional: with the camera this far out, distance fading buried these
	# under the dungeon ambience
	_audio = _voice(SLAM_SOUND, slam_volume_db)
	_windup_audio = _voice(WINDUP_SOUND, 4.0)
	var loop := STEPS_SOUND.duplicate() as AudioStreamMP3
	loop.loop = true
	step_player = _voice(loop, step_volume_db)


func _voice(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.volume_db = volume_db
	add_child(voice)
	return voice


func _exit_tree() -> void:
	_stop_steps()
	if is_instance_valid(_quake) and not _quake.get("_erupted"):
		_quake.queue_free()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_steps()


# Footsteps sound only while this golem really is walking, and only one golem voices
# them at a time (the first walking one keeps the role until it stops).
func _update_steps() -> void:
	var walking := not is_dead and not _spawning and state == STATE_CHASE and get_real_velocity().length() > 15.0
	if not walking:
		_stop_steps()
		return
	if not is_instance_valid(_stepper):
		_stepper = self
	if _stepper == self and not step_player.playing:
		step_player.play()


func _stop_steps() -> void:
	if step_player != null and step_player.playing:
		step_player.stop()
	if _stepper == self:
		_stepper = null


func _busy() -> bool:
	return _phase != &""


# Too heavy to be knocked out of its slam.
func _can_stun() -> bool:
	return _phase == &""


func _cancel_actions() -> void:
	super._cancel_actions()
	_release_advance()
	if _phase == &"windup" and is_instance_valid(_quake):
		_quake.queue_free() # the warning goes with the cancelled attack
	_phase = &""


func _engage(target: Node2D, delta: float) -> void:
	if _phase != &"":
		_phase_left -= delta
		if _phase == &"windup":
			_face(target)
			if _phase_left <= 0.0:
				_slam(target)
		elif _phase_left <= 0.0:
			_phase = &""
			_set_state(STATE_IDLE)
		return
	_face(target)
	if _attack_timer.is_stopped() and _claim_advance():
		# ready and its turn: walk in until the Hero is inside its quake, then slam
		var d := target.global_position - global_position
		var inside := Vector2(d.x, d.y / QuakeEffect.FLATTEN).length() <= quake_radius * attack_reach
		if inside and AttackGate.try_claim_heavy():
			_start_windup()
		elif not inside:
			velocity = _steer(d.normalized() * speed)
			_set_state(STATE_CHASE)
		else:
			_set_state(STATE_IDLE)
	else:
		# recovering: spread out to its own spot on the golems' ring around the Hero
		velocity = _steer_toward_slot(target)
		_set_state(STATE_CHASE if velocity != Vector2.ZERO else STATE_IDLE)


func _claim_advance() -> bool:
	_advancing = _advancing.filter(func(g) -> bool: return is_instance_valid(g) and not g.is_dead and g.is_inside_tree())
	if self in _advancing:
		return true
	if _advancing.size() >= MAX_ADVANCING:
		return false
	_advancing.append(self)
	return true


func _release_advance() -> void:
	_advancing.erase(self)


func _start_windup() -> void:
	_phase = &"windup"
	_phase_left = quake_windup
	_set_state(STATE_PREPARE)
	_sprite.play(&"charge")
	_windup_audio.play()
	_quake = QuakeEffect.new()
	_quake.radius = quake_radius
	_quake.warn_time = quake_windup
	_quake.color = quake_color
	QuakeEffect.place(_quake, get_parent(), get_tree().get_first_node_in_group("player"), global_position)


func _slam(target: Node2D) -> void:
	_release_advance()
	_phase = &"slam"
	_phase_left = 0.5
	_attack_timer.start() # cooldown runs from the slam
	_set_state(STATE_SLAM)
	_sprite.play(&"slam")
	if is_instance_valid(_quake):
		_quake.erupt()
		# one check, at the moment of impact: the quake can hurt the Hero only once
		if _is_alive(target) and target.has_method("take_damage") and _quake.contains(target.global_position):
			target.take_damage(quake_damage)
	CombatFx.shake(get_tree(), quake_shake, 0.45)
	CombatFx.burst(get_parent(), global_position, Color(0.55, 0.5, 0.45), 30, 0.7, 80.0, 260.0, Vector2.UP, 180.0, 160.0)
	_audio.play()


# While walking, the supplied walk cycle is driven by the footstep recording (one cycle
# is two footfalls), so the feet land when they are heard, with a small drop on each.
# Raises itself while charging, squashes on the slam.
func _apply_pose() -> void:
	super._apply_pose()
	if _spawning or is_dead:
		return
	var walking := _phase == &"" and state == STATE_CHASE and velocity != Vector2.ZERO \
			and String(_sprite.animation).begins_with("walk")
	_sprite.speed_scale = 0.0 if walking else 1.0
	if _phase == &"windup":
		var k := 1.0 - clampf(_phase_left / quake_windup, 0.0, 1.0)
		_sprite.offset = Vector2(sin(_clock * 50.0) * 2.0 * k, -12.0 * k) # trembling with power
		_sprite.rotation = 0.0
		_sprite.scale = _base_scale * Vector2(1.0 - 0.04 * k, 1.0 + 0.07 * k)
	elif _phase == &"slam" and _phase_left > 0.35:
		_sprite.offset = Vector2(0, 6.0)
		_sprite.scale = _base_scale * Vector2(1.1, 0.9)
	elif walking:
		var time := _clock
		if is_instance_valid(_stepper) and _stepper.step_player.playing:
			time = _stepper.step_player.get_playback_position()
		var stride := time / STEP_SECONDS # one footfall per whole number
		var count := _sprite.sprite_frames.get_frame_count(_sprite.animation)
		_sprite.frame = int(fposmod(stride / 2.0, 1.0) * count) % count
		var lift := sin(fposmod(stride, 1.0) * PI) # 0 at the footfall, 1 mid-step
		var land := pow(1.0 - lift, 4.0)
		_sprite.offset = Vector2(0.0, -4.0 * lift)
		_sprite.rotation = 0.0
		_sprite.scale = _base_scale * Vector2(1.0 + 0.025 * land, 1.0 - 0.025 * land)


# ---- defeat and regeneration ----

func _die() -> void:
	_stop_steps()
	_sprite.speed_scale = 1.0 # walking drives frames by hand; the crumble must play
	if regenerates and combat_phase == 1:
		_break_apart()
		return
	super._die()


# The crumble frames have the core put out: the dead golem keeps no blue light.
func _death_animation() -> void:
	_play_crumble_sound()
	_sprite.self_modulate = Color.WHITE
	_sprite.play(&"crumble")
	CombatFx.crumble(get_parent(), _sprite.global_position, Color(0.5, 0.48, 0.45))
	await _sprite.animation_finished
	CombatFx.crumble(get_parent(), global_position + Vector2(0, -30), Color(0.42, 0.4, 0.38))
	await get_tree().create_timer(0.8).timeout # the rubble lies there for a moment
	var fade := create_tween()
	fade.tween_property(_sprite, "modulate:a", 0.0, 0.7)
	await fade.finished


# On its own node under the arena, so it is not cut off when the golem is removed.
func _play_crumble_sound() -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = CRUMBLE_SOUND
	voice.volume_db = death_volume_db
	get_parent().add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play(0.3) # the recording opens with a short silence


# First defeat (wave 7): crumbles into dead rubble, then rebuilds with the core relit.
# It is not a real death: `died` is not sent, so the wave cannot end while it lies there.
func _break_apart() -> void:
	combat_phase = 2
	regenerating = true
	is_dead = true # untargetable while in pieces
	_set_state(STATE_BROKEN)
	_cancel_actions()
	_stun_left = 0.0
	remove_from_group("enemies")
	$CollisionShape2D.set_deferred("disabled", true)
	_hp_bar.visible = false
	velocity = Vector2.ZERO
	_sprite.offset = Vector2.ZERO
	_sprite.rotation = 0.0
	_sprite.scale = _base_scale
	_play_crumble_sound()
	_sprite.play(&"crumble")
	await _sprite.animation_finished
	CombatFx.crumble(get_parent(), _sprite.global_position, Color(0.5, 0.48, 0.45))
	_set_state(STATE_REGEN)
	# sparks gather over the rubble while it pulls itself together
	for i in int(regen_time / 0.4):
		await get_tree().create_timer(0.4).timeout
		CombatFx.burst(get_parent(), global_position + Vector2(0, -20), quake_color, 4 + i * 2, 0.6, 30.0, 90.0, Vector2.UP, 50.0, -60.0)
	_sprite.play(&"spawn") # the rocks fly back together and the core returns
	await _sprite.animation_finished
	_rebuild()


func _rebuild() -> void:
	max_health = phase_two_health
	_health = phase_two_health
	_hp_bar.bar.max_value = phase_two_health
	_hp_bar.set_health(_health)
	_hp_bar.visible = true
	quake_damage = roundi(quake_damage * phase_two_power)
	quake_radius *= minf(phase_two_power, 1.15)
	speed *= minf(phase_two_power, 1.15)
	_attack_timer.wait_time = attack_cooldown / phase_two_power
	_sprite.modulate = _sprite.modulate * Color(1.0, 0.85, 0.85) # angrier second phase
	CombatFx.burst(get_parent(), global_position + Vector2(0, -40), quake_color, 24, 0.7, 70.0, 220.0, Vector2.UP, 140.0, 120.0)
	add_to_group("enemies")
	$CollisionShape2D.set_deferred("disabled", false)
	regenerating = false
	is_dead = false
	_set_state(STATE_IDLE)
