extends Node2D
## Every 15-30 seconds a small flock of bats crosses the view with a leathery flutter.
## They are pure decoration: no collision, no damage, no interaction.

const BAT: Script = preload("res://scripts/bat.gd")
const FLAP: AudioStream = preload("res://assets/audio/bat_flap.wav")
const SCREECH: AudioStream = preload("res://assets/audio/bat_screech.wav")

@export var min_delay: float = 15.0
@export var max_delay: float = 30.0
@export var first_delay_min: float = 7.0
@export var first_delay_max: float = 12.0

var _rng := RandomNumberGenerator.new()
var _timer: float = 0.0
var _flap: AudioStreamPlayer
var _screech: AudioStreamPlayer


func _ready() -> void:
	_rng.randomize()
	_timer = _rng.randf_range(first_delay_min, first_delay_max)
	_flap = _make_audio(FLAP, -15.0)
	_screech = _make_audio(SCREECH, -21.0)


func _make_audio(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_spawn_flock()
	_timer = _rng.randf_range(min_delay, max_delay)


func _spawn_flock() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var centre := camera.get_screen_center_position()
	var view := get_viewport().get_visible_rect().size / camera.zoom
	var from_left := _rng.randf() < 0.5
	var margin := 120.0
	var start_x := centre.x - view.x * 0.5 - margin
	var end_x := centre.x + view.x * 0.5 + margin
	if not from_left:
		start_x = centre.x + view.x * 0.5 + margin
		end_x = centre.x - view.x * 0.5 - margin
	var base_y := _rng.randf_range(centre.y - view.y * 0.33, centre.y + view.y * 0.33)
	var speed := _rng.randf_range(250.0, 350.0)
	var count := _rng.randi_range(2, 4)

	for i in count:
		var y := base_y + _rng.randf_range(-64.0, 64.0)
		var bat := Sprite2D.new()
		bat.set_script(BAT)
		add_child(bat)
		var start := Vector2(start_x + _rng.randf_range(0.0, 90.0), y)
		var finish := Vector2(end_x, y + _rng.randf_range(-100.0, 100.0))
		var flight := absf(finish.x - start.x) / speed
		bat.call("setup", start, finish, flight, _rng.randf() * TAU)

	if _flap != null:
		_flap.pitch_scale = _rng.randf_range(0.9, 1.1)
		_flap.play()
	if _screech != null and _rng.randf() < 0.4:
		_screech.pitch_scale = _rng.randf_range(0.85, 1.15)
		_screech.play()
