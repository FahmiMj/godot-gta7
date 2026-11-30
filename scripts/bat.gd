extends Sprite2D
## One bat crossing the camera. It drifts on a sine, flaps through four frames and
## frees itself once it has left the other side of the view.

const TEX: Texture2D = preload("res://assets/ui/bats.png")

var _velocity: Vector2 = Vector2.ZERO
var _life: float = 1.0
var _age: float = 0.0
var _phase: float = 0.0
var _wobble: float = 40.0


func _ready() -> void:
	texture = TEX
	hframes = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2.ONE * 3.0
	z_index = 6


func setup(from: Vector2, to: Vector2, seconds: float, phase: float) -> void:
	global_position = from
	_life = maxf(0.5, seconds)
	_velocity = (to - from) / _life
	_phase = phase
	_wobble = 46.0
	if _velocity.x < 0.0:
		flip_h = true


func _process(delta: float) -> void:
	_age += delta
	global_position += _velocity * delta
	global_position.y += sin(_age * 7.0 + _phase) * _wobble * delta
	rotation = sin(_age * 5.0 + _phase) * 0.15
	frame = int(_age * 16.0) % 4
	if _age >= _life:
		queue_free()
