extends Node
## Runs the wave sequence: summon an encounter's enemies, fight until every one is
## dead, drop the treasure chest, wait until its reward is collected, count down,
## then start the next encounter. The current wave is shown on the HUD and on the
## hanging board. What each wave contains, and the stats its
## enemies get, is defined in WAVES below.

signal wave_started(number: int)
signal wave_cleared(number: int)
signal chest_collected(number: int)
signal all_waves_cleared
signal sub_boss_spawned(boss: Node2D)
signal boon_chosen(id: StringName)

const GOBLIN: PackedScene = preload("res://enemy/enemy.tscn")
const SPEAR_GOBLIN: PackedScene = preload("res://enemy/spear_goblin.tscn")
const HAMMER_GOBLIN: PackedScene = preload("res://enemy/hammer_goblin.tscn")
const GHOUL: PackedScene = preload("res://enemy/ghoul.tscn")
const GHOUL_WAVE_4: PackedScene = preload("res://enemy/ghoul_wave4.tscn")
const GOLEM: PackedScene = preload("res://enemy/golem.tscn")
const SHADOW_WOLF: PackedScene = preload("res://enemy/shadow_wolf.tscn")
const FIRE_WRAITH: PackedScene = preload("res://enemy/fire_wraith.tscn")
const SUB_BOSS: PackedScene = preload("res://enemy/wisp_golem.tscn")
## The potion in each wave's chest, by wave order.
const POTIONS: Array[Texture2D] = [
	preload("res://assets/portions/wave_1.webp"),
	preload("res://assets/portions/wave_2.webp"),
	preload("res://assets/portions/wave_3.webp"),
	preload("res://assets/portions/wave_4.webp"),
]
const SPAWN_EFFECT: Script = preload("res://enemy/spawn_effect.gd")
const WAVE_SIGN: Script = preload("res://scripts/wave_sign.gd")
const BOON_SCREEN: Script = preload("res://scripts/boon_screen.gd")
## Inventory ids for the four potion colours. Each chest picks one at random, so a
## run can hand out any mix of heals, speed, mana and strength.
const POTION_IDS: Array[StringName] = [&"potion_1", &"potion_2", &"potion_3", &"potion_4"]
## One is offered after each chest except the last. Every boon stacks.
const BOONS: Array[Dictionary] = [
	{"id": &"power", "name": "Bloodthirst", "text": "All attacks +20% damage"},
	{"id": &"swiftness", "name": "Windstep", "text": "Move 12% faster"},
	{"id": &"vitality", "name": "Iron Heart", "text": "+20 max health, heal 20"},
	{"id": &"focus", "name": "Deep Well", "text": "+20 max mana, restore 20"},
	{"id": &"haste", "name": "Quickening", "text": "All cooldowns 8% shorter"},
	{"id": &"armor", "name": "Stone Skin", "text": "Take 12% less damage"},
	{"id": &"unlock_gravity", "name": "Gravity Well", "text": "Unlock G — drags and damages", "unlock": &"gravity"},
	{"id": &"unlock_lightning", "name": "Chain Lightning", "text": "Unlock X — leaps between foes", "unlock": &"lightning"},
	{"id": &"unlock_shockwave", "name": "Shockwave", "text": "Unlock V — hurls enemies back", "unlock": &"shockwave"},
]

## One entry per wave, each a list of groups. A group spawns `count` copies of `scene`
## with `stats` set on top of the scene's own defaults (anything left out keeps the
## default). Stats live inside their own wave's entry, so changing a later wave can
## never alter an earlier one.
const WOLF_WHITE: SpriteFrames = preload("res://assets/wolf_sprites/wolf_white_frames.tres")
## Dark rim for the pale wolves (the black ones get a light rim from their scene).
const WOLF_WHITE_RIM: Color = Color(0.12, 0.08, 0.25, 0.9)
const WOLF_W7: Dictionary = {
	"max_health": 120, "speed": 265.0, "attack_damage": 22, "attack_cooldown": 1.8,
	"leap_range": 330.0, "poison_time": 26.0, "poison_cut": 3.0, "revive_uses": 2,
	"revive_health_ratio": 0.6, "damage_resistance": 0.2}
const WOLF_W7_WHITE: Dictionary = {
	"frames_override": WOLF_WHITE, "outline_color": WOLF_WHITE_RIM, "sprite_brightness": 1.0,
	"revive_color": Color(0.75, 0.9, 1.0),
	"max_health": 120, "speed": 265.0, "attack_damage": 22, "attack_cooldown": 1.8,
	"leap_range": 330.0, "poison_time": 26.0, "poison_cut": 3.0, "revive_uses": 2,
	"revive_health_ratio": 0.6, "damage_resistance": 0.2}

## Difficulty climbs wave by wave. Besides health and damage, enemies get shorter
## cooldowns, more speed and reach, and `damage_resistance` (a share of every hit
## shrugged off). Wave 4 is the elite wave: 4 buffed goblins + 3 buffed ghouls.
const WAVES: Array = [
	[
		{"scene": GOBLIN, "count": 3, "color": Color(0.6, 0.25, 1.0), "ring_size": 210.0, "stats": {
			"max_health": 60, "attack_damage": 12, "attack_cooldown": 0.85, "speed": 160.0,
			"damage_resistance": 0.1}},
	],
	[
		{"scene": SPEAR_GOBLIN, "count": 5, "color": Color(0.6, 0.25, 1.0), "ring_size": 210.0, "stats": {
			"max_health": 45, "attack_damage": 22, "attack_cooldown": 1.6, "speed": 140.0,
			"throw_range": 440.0, "projectile_speed": 640.0, "windup_time": 0.45,
			"damage_resistance": 0.15}},
	],
	[
		{"scene": HAMMER_GOBLIN, "count": 4, "color": Color(0.6, 0.25, 1.0), "ring_size": 260.0, "stats": {
			"max_health": 130, "attack_damage": 34, "attack_cooldown": 2.0, "speed": 105.0,
			"jump_range": 380.0, "damage_resistance": 0.25, "stun_immunity": 0.8}},
		{"scene": GHOUL, "count": 2, "color": Color(0.95, 0.2, 0.4), "ring_size": 280.0, "stats": {
			"max_health": 160, "speed": 105.0, "scream_damage": 10, "scream_cooldown": 3.2,
			"teleport_cooldown_min": 5.0, "teleport_cooldown_max": 7.0, "damage_resistance": 0.2}},
	],
	[
		# 4 elite goblins: two sword brawlers keep up the pressure, a spear thrower and
		# a hammer bruiser punish from range and with the telegraphed slam.
		{"scene": GOBLIN, "count": 2, "color": Color(0.95, 0.15, 0.15), "ring_size": 230.0, "stats": {
			"elite": true, "max_health": 150, "attack_damage": 16, "attack_cooldown": 0.75,
			"speed": 190.0, "stun_time": 0.2, "stun_immunity": 1.0, "damage_resistance": 0.3}},
		{"scene": SPEAR_GOBLIN, "count": 1, "color": Color(0.95, 0.15, 0.15), "ring_size": 230.0, "stats": {
			"elite": true, "max_health": 120, "attack_damage": 26, "attack_cooldown": 1.3,
			"speed": 160.0, "throw_range": 480.0, "projectile_speed": 720.0, "windup_time": 0.4,
			"stun_time": 0.2, "stun_immunity": 1.0, "damage_resistance": 0.3}},
		{"scene": HAMMER_GOBLIN, "count": 1, "color": Color(0.95, 0.15, 0.15), "ring_size": 290.0, "stats": {
			"elite": true, "max_health": 240, "attack_damage": 40, "attack_cooldown": 1.7,
			"speed": 125.0, "jump_range": 420.0, "stun_immunity": 1.2, "damage_resistance": 0.35}},
		# 3 elite ghouls in the wave 4 art: they hit health as well as mana
		{"scene": GHOUL_WAVE_4, "count": 3, "color": Color(0.95, 0.15, 0.15), "ring_size": 300.0, "stats": {
			"elite": true, "max_health": 320, "speed": 130.0, "hover_distance": 150.0,
			"scream_damage": 18, "scream_mp_drain": 25, "scream_cooldown": 2.6, "scream_windup": 0.6,
			"scream_radius": 280.0, "teleport_cooldown_min": 4.0, "teleport_cooldown_max": 6.0,
			"damage_resistance": 0.35}},
	],
	# ---- Wave 5: golems + poisonous shadow wolves ----
	[
		{"scene": GOLEM, "count": 4, "scatter": true, "color": Color(0.35, 0.7, 1.0), "ring_size": 300.0, "stats": {
			"quake_shake": 18.0, "max_health": 200, "speed": 75.0, "damage_resistance": 0.25, "attack_cooldown": 3.2,
			"quake_radius": 260.0, "quake_damage": 28, "quake_windup": 1.0}},
		# black wolves (the scene's own art)
		{"scene": SHADOW_WOLF, "count": 2, "scatter": true, "color": Color(0.5, 0.25, 0.9), "ring_size": 240.0, "stats": {
			"max_health": 90, "speed": 230.0, "attack_damage": 14, "attack_cooldown": 2.4,
			"poison_time": 30.0, "poison_cut": 3.0, "revive_uses": 0, "damage_resistance": 0.1}},
	],
	# ---- Wave 6: wider quakes, harder bites, one revival per wolf, red wisps ----
	[
		{"scene": GOLEM, "count": 3, "scatter": true, "color": Color(0.35, 0.7, 1.0), "ring_size": 300.0, "stats": {
			"frames_override": preload("res://assets/golem_sprites/golem_wave6_frames.tres"), "quake_shake": 24.0,
			"max_health": 240, "speed": 82.0, "damage_resistance": 0.3, "attack_cooldown": 3.0,
			"quake_radius": 320.0, "quake_damage": 36, "quake_windup": 1.0}},
		# white wolves
		{"scene": SHADOW_WOLF, "count": 3, "scatter": true, "color": Color(0.85, 0.85, 1.0), "ring_size": 240.0, "stats": {
			"frames_override": WOLF_WHITE, "outline_color": WOLF_WHITE_RIM, "sprite_brightness": 1.0,
			"revive_color": Color(0.75, 0.9, 1.0), "max_health": 110, "speed": 250.0, "attack_damage": 18, "attack_cooldown": 2.0,
			"leap_range": 310.0, "poison_time": 28.0, "poison_cut": 3.0,
			"revive_uses": 1, "revive_health_ratio": 0.5, "damage_resistance": 0.15}},
		# red wisps (the scene's own art): they drain mana only
		{"scene": FIRE_WRAITH, "count": 2, "scatter": true, "color": Color(1.0, 0.3, 0.15), "ring_size": 260.0, "stats": {
			"max_health": 160, "attack_cooldown": 2.0, "bolt_speed": 520.0, "mana_drain": 15,
			# power-up: one fan of 5
			"volley_fans": 1, "volley_bolts": 5, "volley_spread_degrees": 56.0, "volley_speed": 430.0,
			"volley_mana_drain": 8, "volley_cooldown": 9.0,
			"burst_radius": 170.0, "burst_mana_drain": 30, "burst_windup": 0.8, "damage_resistance": 0.25}},
	],
	# ---- Wave 7: regenerating golems, double-reviving wolves, green wisps ----
	[
		# "sub_boss": appears only once every enemy of this wave is permanently dead
		{"scene": GOLEM, "sub_boss": SUB_BOSS, "count": 4, "scatter": true, "color": Color(1.0, 0.25, 0.2), "ring_size": 300.0, "stats": {
			"frames_override": preload("res://assets/golem_sprites/golem_wave7_frames.tres"), "quake_shake": 30.0,
			"quake_color": Color(1.0, 0.35, 0.2), "max_health": 240, "speed": 85.0,
			"damage_resistance": 0.3, "attack_cooldown": 2.8, "quake_radius": 340.0,
			"quake_damage": 40, "quake_windup": 0.95,
			"regenerates": true, "phase_two_health": 200, "phase_two_power": 1.25, "regen_time": 2.4}},
		# 2 black + 2 white wolves: one pack, same AI, two looks
		{"scene": SHADOW_WOLF, "count": 2, "scatter": true, "color": Color(0.5, 0.25, 0.9), "ring_size": 240.0, "stats": WOLF_W7},
		{"scene": SHADOW_WOLF, "count": 2, "scatter": true, "color": Color(0.85, 0.85, 1.0), "ring_size": 240.0, "stats": WOLF_W7_WHITE},
		{"scene": FIRE_WRAITH, "count": 4, "scatter": true, "color": Color(0.4, 1.0, 0.3), "ring_size": 260.0, "stats": {
			"frames_override": preload("res://assets/wisp_sprites/wraith_wave7_frames.tres"),
			"bolt_texture": preload("res://assets/wisp_sprites/wraith_wave7_bolt.png"),
			"flame_color": Color(0.45, 1.0, 0.3), "outline_color": Color(0.75, 1.0, 0.7, 0.9),
			"skin_color": Color(0.2, 0.6, 0.2), "max_health": 190, "mana_drain": 22,
			"attack_cooldown": 1.7, "bolt_speed": 680.0, "bolt_lead": 0.6,
			# second ability: the health fireball (wave 7's green wisps only)
			"fireball_damage": 18, "fireball_cooldown": 6.0, "fireball_speed": 430.0,
			# power-up: three wide fans of 8, sweeping back and forth
			"volley_fans": 3, "volley_bolts": 8, "volley_spread_degrees": 120.0, "volley_speed": 500.0,
			"volley_bolt_gap": 0.06, "volley_fan_gap": 0.35, "volley_mana_drain": 9, "volley_cooldown": 8.0,
			"burst_radius": 210.0, "burst_mana_drain": 45, "burst_windup": 0.8, "damage_resistance": 0.3}},
	],
]

@export var treasure_scene: PackedScene
## Distance from a shared marker for the 2nd, 3rd... enemy placed on it.
@export var spawn_spread: float = 120.0
## Quiet pause before an encounter's summoning circles appear (the same length the
## old wave banner used to take, so the progression timing is unchanged).
@export var encounter_delay: float = 2.3
## Length of the summoning animation; enemies become active when it ends.
@export var spawn_duration: float = 1.3
## Seconds shown in the countdown after the chest reward is collected.
@export var next_wave_countdown: int = 5
## Scattered spawns (waves 5-7): distance band from the arena centre, minimum gap
## between two enemies, and minimum distance from the Hero.
@export var scatter_min_radius: float = 260.0
@export var scatter_max_radius: float = 820.0
@export var scatter_gap: float = 280.0
@export var scatter_hero_gap: float = 360.0
## Quiet moment between the last enemy falling and the sub-boss assembling.
@export var sub_boss_delay: float = 1.6
## Wave the run starts at (1 = from the beginning). Handy for testing later waves.
@export_range(1, 7) var first_wave: int = 1

var current_wave: int = 0
## Temporary debug switch: keep cycling the wave list instead of stopping after WAVES.
var endless: bool = false

var _alive: int = 0
## The sub-boss still owed to the running wave (null once summoned, or if none).
var _pending_boss: PackedScene
var _wave_label: Label
var _countdown: Label
var _sign: CanvasLayer
var _run_active: bool = false
var _finished: bool = false


func _ready() -> void:
	add_to_group("wave_spawner")
	Inventory.clear()
	_build_hud()
	# Deferred so every spawn point has joined its group first.
	_run_waves.call_deferred()


func _run_waves() -> void:
	if get_tree().get_nodes_in_group("spawn_points").is_empty():
		push_warning("Spawner: no spawn_points, no waves started.")
		return
	_run_active = true
	_finished = false
	var index := clampi(first_wave, 1, WAVES.size()) - 1
	if current_wave == 0:
		current_wave = index
	while true:
		current_wave += 1
		var player := get_tree().get_first_node_in_group("player")
		if is_instance_valid(player) and player.has_method("begin_wave"):
			player.begin_wave(current_wave)
		await get_tree().create_timer(encounter_delay).timeout
		_spawn_wave(WAVES[index])
		_announce_wave(current_wave)
		wave_started.emit(current_wave)
		await wave_cleared
		await chest_collected # the next wave never starts before the reward is taken
		var last := index == WAVES.size() - 1
		if last and not endless:
			break
		await _offer_boon()
		await _count_down()
		index = 0 if last else index + 1
	_run_active = false
	_finished = true
	_sign.call("show_cleared")
	all_waves_cleared.emit()


## Temporary debug switch: keep cycling the waves forever. If the normal run has
## already ended, this also starts a fresh endless run.
func enable_endless() -> void:
	if endless:
		return
	endless = true
	if _finished and not _run_active:
		_run_waves.call_deferred()


func _spawn_wave(groups: Array) -> void:
	_pending_boss = (groups[0] as Dictionary).get("sub_boss")
	var points := get_tree().get_nodes_in_group("spawn_points")
	points.shuffle()
	var total := 0
	for group: Dictionary in groups:
		total += group["count"]
	if bool(groups[0].get("scatter", false)):
		_spawn_scattered(groups, points)
		return
	# Each enemy gets its own marker. Only when there are more enemies than markers
	# does one share, and then it starts spawn_spread away.
	var i := 0
	for group: Dictionary in groups:
		for n in group["count"]:
			var point: Node2D = points[i % points.size()]
			var lap := floori(float(i) / points.size()) # how many times round the markers
			var spot := point.global_position + Vector2.RIGHT.rotated(TAU * i / total) * spawn_spread * lap
			_spawn_one(group, spot)
			i += 1


## Big waves: every enemy gets its own spot, spread over the arena around the spawn
## markers. Spots are kept apart from each other and from the Hero, inside the walls
## (a clear line from the arena centre) and on open ground. The order is shuffled so
## each type ends up mixed around the room rather than in one corner.
func _spawn_scattered(groups: Array, points: Array) -> void:
	var entries: Array = []
	for group: Dictionary in groups:
		for n in group["count"]:
			entries.append(group)
	entries.shuffle()
	var spots := _scatter_spots(entries.size(), points)
	for k in entries.size():
		_spawn_one(entries[k], spots[k])


func _scatter_spots(count: int, points: Array) -> Array[Vector2]:
	var centre := Vector2.ZERO
	for point: Node2D in points:
		centre += point.global_position
	centre /= maxf(1.0, points.size())
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var hero := player.global_position if player != null else centre
	var exclude: Array[RID] = []
	if player is CollisionObject2D:
		exclude.append((player as CollisionObject2D).get_rid())
	var spots: Array[Vector2] = []
	var gap := scatter_gap
	var tries := 0
	while spots.size() < count:
		tries += 1
		if tries % 60 == 0:
			gap *= 0.85 # the room is crowded: accept slightly closer neighbours
		var spot := CombatFx.free_spot(get_viewport().world_2d, centre, scatter_min_radius, scatter_max_radius,
				60.0, hero, scatter_hero_gap, exclude)
		if spot == Vector2.INF:
			if tries > 600: # never hang: fall back to the old ring around a marker
				spot = centre + Vector2.from_angle(TAU * spots.size() / count) * scatter_min_radius
			else:
				continue
		var clear := tries > 600
		if not clear:
			clear = true
			for other in spots:
				if other.distance_to(spot) < gap:
					clear = false
					break
		if clear:
			spots.append(spot)
	return spots


func _spawn_one(group: Dictionary, spot: Vector2) -> void:
	# The circle goes in first so the enemy is drawn on top of it.
	var effect := SPAWN_EFFECT.new() as Node2D
	effect.set("color", group["color"])
	effect.set("size", group["ring_size"])
	effect.set("duration", spawn_duration)
	add_child(effect)
	effect.global_position = spot

	var enemy := (group["scene"] as PackedScene).instantiate() as Node2D
	var stats: Dictionary = group["stats"]
	for key: String in stats:
		enemy.set(key, stats[key]) # before add_child, so _ready sees the wave's values
	add_child(enemy)
	enemy.global_position = spot
	enemy.call("spawn_in", spawn_duration)
	enemy.connect("died", _on_enemy_died.bind(enemy))
	_alive += 1


func _on_enemy_died(_points: int, enemy: Node2D) -> void:
	_alive -= 1
	if _alive > 0:
		return
	if _pending_boss != null:
		var boss := _pending_boss
		_pending_boss = null # summoned exactly once
		_alive = 1 # held for it from this moment, so the wave cannot end meanwhile
		_summon_sub_boss.call_deferred(boss)
		return
	# Last enemy of the wave: only now does the chest appear, where it fell.
	if treasure_scene == null:
		wave_cleared.emit(current_wave)
		chest_collected.emit(current_wave)
		return
	var box := treasure_scene.instantiate() as Node2D
	var potion_index := randi() % POTIONS.size()
	box.set("potion_texture", POTIONS[potion_index])
	box.set("potion_id", POTION_IDS[potion_index])
	# Spawner is a plain Node, so local position equals world position.
	box.position = enemy.global_position
	box.connect("collected", func() -> void: chest_collected.emit(current_wave))
	# Deferred: the enemy dies mid-physics, where new Area2Ds can't be added yet.
	add_child.call_deferred(box)
	wave_cleared.emit(current_wave)


## The whole wave is dead: a breath of quiet, then the sub-boss assembles on open
## ground well away from the Hero. Its death is what ends the wave.
func _summon_sub_boss(scene: PackedScene) -> void:
	_countdown.text = "THE STONES ARE STIRRING..."
	_countdown.modulate.a = 1.0
	await get_tree().create_timer(sub_boss_delay).timeout
	var spot := _scatter_spots(1, get_tree().get_nodes_in_group("spawn_points"))[0]
	var boss := scene.instantiate() as Node2D
	add_child(boss)
	boss.global_position = spot
	boss.call("spawn_in", spawn_duration)
	boss.connect("died", _on_enemy_died.bind(boss))
	create_tween().tween_property(_countdown, "modulate:a", 0.0, 1.5)
	sub_boss_spawned.emit(boss)


## Between waves: three random gifts, pick one. The game waits for the choice.
func _offer_boon() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var unlocks: Array = []
	var stats: Array = []
	for boon: Dictionary in BOONS:
		var unlock: StringName = boon.get("unlock", &"")
		if unlock != &"" and is_instance_valid(player) and player.has_method("has_attack") \
				and player.has_attack(unlock):
			continue # this attack is already unlocked: don't offer it again
		if unlock == &"":
			stats.append(boon)
		else:
			unlocks.append(boon)
	unlocks.shuffle()
	stats.shuffle()
	# Always show a new attack if one is left, then fill the rest with stat boons.
	var choices: Array = []
	if not unlocks.is_empty():
		choices.append(unlocks.pop_front())
	while choices.size() < 3 and not stats.is_empty():
		choices.append(stats.pop_front())
	while choices.size() < 3 and not unlocks.is_empty():
		choices.append(unlocks.pop_front())
	choices.shuffle()

	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)

	var screen = BOON_SCREEN.new()
	screen.setup(choices)
	layer.add_child(screen)

	var chosen: StringName = await screen.chosen
	boon_chosen.emit(chosen)
	if is_instance_valid(player) and player.has_method("apply_boon"):
		player.apply_boon(chosen)
	if is_instance_valid(layer):
		layer.queue_free()
	await get_tree().process_frame


func _announce_wave(number: int) -> void:
	_wave_label.text = "WAVE - %d" % number
	_wave_label.modulate.a = 1.0
	_flash_wave_label()
	_sign.call("show_wave", number)
	_flash_glyphs()


func _flash_wave_label() -> void:
	_wave_label.pivot_offset = Vector2(0.0, _wave_label.size.y * 0.5)
	_wave_label.scale = Vector2(1.22, 1.22)
	var tween := create_tween()
	tween.tween_property(_wave_label, "scale", Vector2.ONE, 0.34) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Makes the carved hieroglyphs blaze for a moment as the summoning begins.
func _flash_glyphs() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for node_name in ["GlyphGlow", "CorridorGlyphs"]:
		var glyph := scene.find_child(node_name, true, false) as CanvasItem
		if glyph == null:
			continue
		var material := glyph.material as ShaderMaterial
		if material == null:
			continue
		material.set_shader_parameter("flash", 1.0)
		var tween := create_tween()
		tween.tween_method(
			func(value: float) -> void: material.set_shader_parameter("flash", value),
			1.0, 0.0, 1.6
		).set_ease(Tween.EASE_OUT)


func _count_down() -> void:
	for seconds in range(next_wave_countdown, 0, -1):
		_countdown.text = "NEXT ENCOUNTER IN: %d" % seconds
		_countdown.modulate.a = 1.0
		await get_tree().create_timer(1.0).timeout
	_countdown.modulate.a = 0.0


# Top-centre countdown, top-left wave number, and the hanging wave sign.
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_countdown = _make_label(layer, 16, 84)

	_wave_label = Label.new()
	_wave_label.anchor_left = 0.0
	_wave_label.anchor_top = 0.0
	_wave_label.anchor_right = 0.0
	_wave_label.anchor_bottom = 0.0
	_wave_label.offset_left = 14.0
	_wave_label.offset_top = 84.0
	_wave_label.offset_right = 300.0
	_wave_label.offset_bottom = 120.0
	_wave_label.add_theme_font_size_override("font_size", 18)
	_wave_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.56))
	_wave_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_wave_label.add_theme_constant_override("outline_size", 6)
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_wave_label)

	_sign = WAVE_SIGN.new()
	add_child(_sign)


func _make_label(parent: Node, font_size: int, top: float) -> Label:
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + font_size * 1.6
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.92, 0.82, 1.0))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	parent.add_child(label)
	return label
