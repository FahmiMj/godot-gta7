extends CanvasLayer
## A wooden board hanging from two chains that drops in to announce each wave.
## "All waves cleared" uses the bloodied, half-burnt board: it catches fire, the
## chains snap after three seconds, and the whole thing falls off screen.

const BOARD: Texture2D = preload("res://assets/ui/sign_board.png")
const BOARD_BURNT: Texture2D = preload("res://assets/ui/sign_board_burnt.png")
const LINK: Texture2D = preload("res://assets/ui/chain_link.png")
const FLAME: Texture2D = preload("res://assets/torch_flame.png")
const RATTLE: AudioStream = preload("res://assets/audio/chain_rattle.wav")
const IMPACT: AudioStream = preload("res://assets/audio/sign_impact.wav")
const SNAP: AudioStream = preload("res://assets/audio/chain_snap.wav")
const CRACKLE: AudioStream = preload("res://assets/audio/fire_crackle.wav")
const FLAME_SCRIPT: Script = preload("res://scripts/torch_flame.gd")

const BOARD_SCALE: float = 0.58
const CHAIN_LENGTH: float = 92.0
## The board hangs close to the top edge so it never covers the arena's middle.
const BOARD_TOP: float = 2.0
const TITLE_TOP: float = BOARD_TOP + 42.0
const SUBTITLE_TOP: float = BOARD_TOP + 112.0

var _root: Control
var _pivot: Node2D
var _chain_left: TextureRect
var _chain_right: TextureRect
var _board: Sprite2D
var _title: Label
var _subtitle: Label
var _fire: Node2D
var _rattle: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _snap: AudioStreamPlayer
var _crackle: AudioStreamPlayer
var _tween: Tween
var _swing: Tween
var _token: int = 0


func _ready() -> void:
	layer = 25
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_pivot = Node2D.new()
	_pivot.position = Vector2(_view_size().x * 0.5, -520.0)
	_root.add_child(_pivot)

	_build_chains()
	_build_board()
	_build_audio()
	_root.visible = false
	get_viewport().size_changed.connect(_on_resize)


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _on_resize() -> void:
	if _pivot != null:
		_pivot.position.x = _view_size().x * 0.5


func _build_chains() -> void:
	_chain_left = _make_chain(-79.0)
	_chain_right = _make_chain(79.0)


func _make_chain(x: float) -> TextureRect:
	var chain := TextureRect.new()
	chain.texture = LINK
	chain.stretch_mode = TextureRect.STRETCH_TILE
	chain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chain.position = Vector2(x, 0.0)
	chain.size = Vector2(26.0, CHAIN_LENGTH)
	chain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pivot.add_child(chain)
	return chain


func _build_board() -> void:
	_board = Sprite2D.new()
	_board.texture = BOARD
	_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_board.scale = Vector2.ONE * BOARD_SCALE
	_board.position = Vector2(0.0, BOARD_TOP + BOARD.get_height() * BOARD_SCALE * 0.5)
	_pivot.add_child(_board)

	_title = Label.new()
	_title.position = Vector2(-190.0, TITLE_TOP)
	_title.size = Vector2(380.0, 72.0)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72))
	_title.add_theme_color_override("font_outline_color", Color(0.13, 0.08, 0.04))
	_title.add_theme_constant_override("outline_size", 8)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pivot.add_child(_title)

	_subtitle = Label.new()
	_subtitle.position = Vector2(-190.0, SUBTITLE_TOP)
	_subtitle.size = Vector2(380.0, 44.0)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 15)
	_subtitle.add_theme_color_override("font_color", Color(0.84, 0.64, 0.44))
	_subtitle.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
	_subtitle.add_theme_constant_override("outline_size", 5)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pivot.add_child(_subtitle)

	_fire = Node2D.new()
	_fire.position = Vector2(0.0, BOARD_TOP + 318.0 * BOARD_SCALE + 2.0)
	_fire.visible = false
	_pivot.add_child(_fire)


func _build_audio() -> void:
	_rattle = _make_audio(RATTLE, -3.0)
	_impact = _make_audio(IMPACT, -2.0)
	_snap = _make_audio(SNAP, -1.0)
	_crackle = _make_audio(CRACKLE, -10.0)
	var wav := _crackle.stream as AudioStreamWAV
	if wav != null:
		var looped := wav.duplicate() as AudioStreamWAV
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_begin = 0
		looped.loop_end = int(looped.get_length() * looped.mix_rate)
		_crackle.stream = looped


func _make_audio(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player


## Drops the normal board in, lets it swing, then reels it back up.
func show_wave(number: int) -> void:
	_token += 1
	var token := _token
	_reset_visuals()
	_board.texture = BOARD
	_title.text = "WAVE - %d" % number
	_title.add_theme_font_size_override("font_size", 34)
	_subtitle.text = "THE HORDE STIRS"
	_root.visible = true
	_pivot.position = Vector2(_view_size().x * 0.5, -520.0)
	_pivot.rotation = 0.0

	_rattle.play()
	_tween = create_tween()
	_tween.tween_property(_pivot, "position:y", 0.0, 0.9) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await _tween.finished
	if token != _token:
		return
	_impact.play()
	_start_swing()

	await get_tree().create_timer(2.1).timeout
	if token != _token:
		return
	_retract()


func _retract() -> void:
	_kill_swing()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_pivot, "position:y", -520.0, 0.55) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(_pivot, "rotation", 0.0, 0.55)
	await _tween.finished
	_root.visible = false


## The bloodied board drops in, burns for three seconds, then the chains snap.
func show_cleared() -> void:
	_token += 1
	var token := _token
	_reset_visuals()
	_board.texture = BOARD_BURNT
	_title.text = "ALL WAVES CLEARED!"
	_title.add_theme_font_size_override("font_size", 26)
	_subtitle.text = "THE DUNGEON FALLS SILENT"
	_root.visible = true
	_pivot.position = Vector2(_view_size().x * 0.5, -520.0)
	_pivot.rotation = 0.0

	_rattle.play()
	_tween = create_tween()
	_tween.tween_property(_pivot, "position:y", 0.0, 0.9) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await _tween.finished
	if token != _token:
		return
	_impact.play()
	_start_fire()
	_start_swing()

	await get_tree().create_timer(3.0).timeout
	if token != _token:
		return
	_snap.play()
	_kill_swing()
	_chain_left.visible = false
	_chain_right.visible = false

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_pivot, "position:y", _view_size().y + 620.0, 1.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_pivot, "rotation", 0.55, 1.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _tween.finished
	if token != _token:
		return
	_root.visible = false
	_stop_fire()


func _start_swing() -> void:
	_kill_swing()
	_swing = create_tween().set_loops()
	_swing.tween_property(_pivot, "rotation", 0.035, 1.15) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_swing.tween_property(_pivot, "rotation", -0.035, 1.15) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_fire() -> void:
	_stop_fire()
	_fire.visible = true
	for i in 3:
		var flame := Sprite2D.new()
		flame.texture = FLAME
		flame.hframes = 6
		flame.offset = Vector2(0.0, -80.0)
		flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flame.scale = Vector2.ONE * (0.55 if i == 1 else 0.42)
		flame.position = Vector2(float(i - 1) * 108.0, 0.0)
		flame.set_script(FLAME_SCRIPT)
		flame.set("fps", 12.0)
		flame.set("ember_count", 7)
		flame.set("ember_color", Color(1.0, 0.55, 0.18, 0.9))
		_fire.add_child(flame)
	_crackle.play()


func _stop_fire() -> void:
	if _crackle != null:
		_crackle.stop()
	if _fire == null:
		return
	_fire.visible = false
	for child in _fire.get_children():
		child.queue_free()


func _kill_swing() -> void:
	if _swing and _swing.is_valid():
		_swing.kill()
	_swing = null


func _reset_visuals() -> void:
	_kill_swing()
	_stop_fire()
	if _tween and _tween.is_valid():
		_tween.kill()
	_root.visible = true
	_chain_left.visible = true
	_chain_right.visible = true
	_pivot.rotation = 0.0
	_board.modulate = Color.WHITE
	_title.modulate = Color.WHITE
	_subtitle.visible = true
