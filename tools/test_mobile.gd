extends SceneTree
## Headless smoke test for the Android/touch plumbing.
##
## Run it with:
##   godot --headless --script res://tools/test_mobile.gd
##
## It spawns the real player and a goblin, then drives the same entry points the
## on-screen controls use: set_touch_move(), mobile_aim_point() and mobile_action().

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const GOBLIN_SCENE := preload("res://enemy/enemy.tscn")

var _failures: int = 0
var _arena: Node2D
var _player: Node2D
var _goblin: Node2D


func _initialize() -> void:
	_run()


func _run() -> void:
	_arena = Node2D.new()
	_arena.name = "Arena"
	root.add_child(_arena)

	_player = PLAYER_SCENE.instantiate()
	_arena.add_child(_player)
	_player.global_position = Vector2(400, 300)

	await create_timer(1.6).timeout
	_check("player finished spawning", not _player._spawning)
	_check("player exposes set_touch_move", _player.has_method("set_touch_move"))
	_check("player exposes mobile_action", _player.has_method("mobile_action"))

	_goblin = GOBLIN_SCENE.instantiate()
	_arena.add_child(_goblin)
	_goblin.global_position = Vector2(520, 300)
	_goblin.max_health = 1000
	_goblin._health = 1000
	_goblin.set_physics_process(false)
	await process_frame

	await _test_move()
	await _test_aim()
	await _test_melee()
	await _test_spell()

	print("")
	if _failures == 0:
		print("ALL MOBILE CHECKS PASSED")
		quit(0)
	else:
		print("%d MOBILE CHECK(S) FAILED" % _failures)
		quit(1)


func _test_move() -> void:
	var start: Vector2 = _player.global_position
	_player.set_touch_move(Vector2.RIGHT)
	for i in 8:
		await physics_frame
	_player.set_touch_move(Vector2.ZERO)
	await physics_frame
	await physics_frame
	_check("joystick moves the Hero right", _player.global_position.x > start.x + 20.0)
	_check("releasing the stick stops the Hero", _player.velocity.length() < 1.0)


func _test_aim() -> void:
	var aim: Vector2 = _player.mobile_aim_point()
	_check("touch aim locks onto the nearest enemy", aim.distance_to(_goblin.global_position) < 4.0)


func _test_melee() -> void:
	var before: int = _goblin._health
	_player.mobile_action(&"melee")
	for i in 4:
		await physics_frame
	_check("touch punch damages the enemy in front", _goblin._health < before)


func _test_spell() -> void:
	var mana_before: int = _player.mana
	var health_before: int = _goblin._health
	_player.mobile_action(&"attack")
	await create_timer(2.2).timeout
	_check("touch dark fire spends mana", _player.mana < mana_before)
	_check("touch dark fire damages the enemy", _goblin._health < health_before)


func _check(label: String, ok: bool) -> void:
	if ok:
		print("  ok   %s" % label)
	else:
		_failures += 1
		print("  FAIL %s" % label)
