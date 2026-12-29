extends PlayerCombatTestCase
## The new actions with the real Greatsword against a real enemy: input, data, scanner, resolver and reaction together.

const LEVY: PackedScene = preload("res://scenes/enemies/levy.tscn")

var levy: Enemy
var damage: Dictionary[StringName, Array] = {}


## The Levy stands still and only takes hits.
func _arena(hz: int, distance: float) -> void:
	await setup_combat(hz)
	player.weapon = load("res://data/weapons/greatsword/weapon_greatsword.tres")
	levy = LEVY.instantiate()
	levy.config = levy.config.duplicate()
	levy.config.attacks = [] as Array[EnemyAttackData]
	levy.config.max_health = 1000.0
	levy.position = Vector3(0.0, 0.0, -distance)
	add_child_autofree(levy)
	director.add_actor(levy)
	damage = {}
	player.hit_dealt.connect(func(event: HitEvent) -> void:
		damage.get_or_add(event.action.id, []).append(snappedf(event.result.damage, 0.01)))
	await step(3)


func test_charge_levels_multiply_the_damage(p: Array = use_parameters([
	[60, 25, 150.0], [60, 50, 240.0], [120, 25, 150.0], [120, 50, 240.0],
])) -> void:
	await _arena(p[0], 2.0)
	source.press(InputActions.HEAVY)
	await step_frames(p[1])
	source.release(InputActions.HEAVY)
	await step_frames(60.0)
	assert_eq(damage, {&"gs_hc": [p[2]]} as Dictionary[StringName, Array])


func test_pause_branch_connects(hz: int = use_parameters(RATES)) -> void:
	await _arena(hz, 2.0)
	source.tap(InputActions.LIGHT)
	await step()
	await run_to_frame(21.0)
	source.tap(InputActions.LIGHT)
	await step_frames(1.0)
	await run_to_frame(36.0)
	source.tap(InputActions.LIGHT)
	await step()
	assert_eq(action_id(), &"gs_pl")
	await step_frames(60.0)
	assert_eq(damage.get(&"gs_pl", []).size(), 1)


func test_gap_closer_reaches_from_five_metres(hz: int = use_parameters(RATES)) -> void:
	await _arena(hz, 5.0)
	source.tap(InputActions.HEAVY, TOWARD)
	await step_frames(60.0)
	assert_eq(damage, {&"gs_th": [74.0]} as Dictionary[StringName, Array])


func test_plunge_hits_on_the_way_and_on_landing(
	p: Array = use_parameters([[60, 2.0], [60, 8.0], [120, 2.0], [120, 8.0]])
) -> void:
	await _arena(p[0], 1.2)
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(0.0, p[1], 0.0)))
	await step()
	source.tap(InputActions.HEAVY)
	await step_frames(90.0)
	assert_eq(damage, {&"gs_ah": [28.0, 64.0]} as Dictionary[StringName, Array])


func test_weapon_art_strikes(hz: int = use_parameters(RATES)) -> void:
	await _arena(hz, 2.0)
	source.tap(InputActions.WEAPON_ART)
	await step_frames(60.0)
	assert_eq(damage, {&"gs_wa": [70.0]} as Dictionary[StringName, Array])


func test_sever_kills_a_broken_levy(hz: int = use_parameters(RATES)) -> void:
	await _arena(hz, 2.5)
	watch_signals(director.context)
	source.press(InputActions.SEVER)
	await step()
	assert_eq(player.current_state(), Player.STATE_GROUNDED, "not broken yet")
	levy.health.take(850.0)
	await step()
	assert_eq(player.current_state(), Player.STATE_SEVER)
	await step_frames(40.0)
	assert_eq(levy.current_state(), Enemy.STATE_SEVERED)
	assert_false(levy.is_dead())
	await step_frames(25.0)
	assert_true(levy.is_dead())
	assert_signal_emitted_with_parameters(director.context, "severed", [player, levy])
	await step_frames(30.0)
	assert_eq(player.current_state(), Player.STATE_GROUNDED)


func test_a_levy_in_the_air_is_not_severed() -> void:
	await _arena(60, 2.0)
	levy.health.take(850.0)
	levy.motor.launch(1.0)
	await step(3)
	assert_null(SeverState.find_victim(player, Vector3.ZERO))
