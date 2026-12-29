extends MovementTestCase
## Strings against real targets with the real weapon: every hit must keep the next one possible.

const WEAPON: WeaponData = preload("res://data/weapons/greatsword/weapon_greatsword.tres")

var director: CombatDirector
var enemy: Enemy
var hits: Array[StringName] = []


func _setup(kind: String, distance_m: float, hz: int) -> void:
	await use_rate(hz)
	add_floor()
	hits = []
	director = CombatDirector.new()
	director.defense_config = load("res://data/combat/defense_config.tres")
	add_child_autofree(director)
	player = PLAYER_SCENE.instantiate()
	player.weapon = WEAPON
	source = ScriptedIntentSource.new()
	player.add_child(source)
	add_child_autofree(player)
	enemy = (load("res://scenes/enemies/%s.tscn" % kind) as PackedScene).instantiate()
	enemy.position = Vector3(0.0, 0.0, -distance_m)
	enemy.rotation.y = PI
	add_child_autofree(enemy)
	director.add_actor(player)
	director.add_actor(enemy)
	director.context.hit_resolved.connect(func(event: HitEvent) -> void:
		if event.attacker == player:
			hits.append(event.action.id))
	await step(5)


## Locked on, like a player who watches one enemy. Soft targeting comes with Phase 3.
func _play(frames: float) -> void:
	var played: float = 0.0
	while played < frames:
		source.lock_direction = (enemy.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
		await step()
		played += CombatClock.frames_per_tick()


## Keeps pressing like a player who mashes the button.
func _mash(action: StringName, frames: int) -> void:
	for i: int in frames / 6:
		source.press(action)
		await _play(6.0)


func _make_tough() -> void:
	enemy.health.maximum = 5000.0
	enemy.health.refill()


func test_the_whole_light_string_connects(p: Array = use_parameters([
		["training_dummy", 1.0, 60], ["training_dummy", 2.5, 60], ["training_dummy", 3.4, 60], ["training_dummy", 2.5, 120],
		["levy", 1.0, 60], ["levy", 2.5, 60], ["levy", 3.4, 60], ["levy", 2.5, 120]])) -> void:
	await _setup(p[0], p[1], p[2])
	_make_tough()
	await _mash(InputActions.LIGHT, 126)
	assert_eq(hits.slice(0, 4), [&"gs_l1", &"gs_l2", &"gs_l3", &"gs_l4"] as Array[StringName], str(p))


func test_launcher_pursuit_and_air_string_connect(hz: int = use_parameters([60, 120])) -> void:
	await _setup("levy", 2.0, hz)
	_make_tough()
	source.press(InputActions.HEAVY, BufferedInput.Direction.BACK)
	await _play(18.0)
	source.press(InputActions.JUMP)
	await _play(26.0)
	await _mash(InputActions.LIGHT, 90)
	assert_eq(hits.slice(0, 4), [&"gs_bh", &"gs_al1", &"gs_al2", &"gs_al3"] as Array[StringName])


## The first press comes while Kael still rises. It must wait for the enemy instead of cutting the pursuit short.
func test_mashing_right_after_the_jump_still_connects(p: Array = use_parameters([
		[60, 1], [60, 3], [60, 5], [120, 1], [120, 4]])) -> void:
	await _setup("levy", 2.0, p[0])
	_make_tough()
	source.press(InputActions.HEAVY, BufferedInput.Direction.BACK)
	await _play(18.0)
	source.press(InputActions.JUMP)
	await _play(p[1])
	await _mash(InputActions.LIGHT, 108)
	assert_eq(hits.slice(0, 4), [&"gs_bh", &"gs_al1", &"gs_al2", &"gs_al3"] as Array[StringName], str(p))


func test_dash_attack_connects_from_afar() -> void:
	await _setup("training_dummy", 7.0, 60)
	source.move = Vector2(0.0, 1.0)
	source.press(InputActions.DASH)
	await _play(4.0)
	source.press(InputActions.LIGHT)
	await _play(50.0)
	assert_eq(hits.slice(0, 1), [&"gs_dl"] as Array[StringName])
