extends EnemyTestCase
## Plan I-26 and I-27: launching and holding an enemy has an end.

const BEFORE_ME := Vector3(0.0, 0.0, -1.5)
const LIGHT: float = 8.0
const LAUNCHER: float = 25.0


func _weighted(event: HitEvent, weight: float) -> HitEvent:
	event.request.hit.juggle_weight = weight
	return event


func _launch() -> void:
	enemy.on_hit_received(_weighted(make_launch(), LAUNCHER))


func _light() -> void:
	enemy.on_hit_received(_weighted(make_hit(HitData.Reaction.FLINCH, 14.0, 0.2, 1.0), LIGHT))


## Fills the weight completely in the air.
func _fill() -> void:
	_launch()
	await step(20)
	for i: int in 10:
		_light()


func test_the_launcher_and_every_air_hit_count() -> void:
	await setup(LEVY, BEFORE_ME)
	make_tough()
	_light()
	assert_eq(enemy.juggle_share(), 0.0, "standing targets gain nothing")
	_launch()
	assert_almost_eq(enemy.juggle_share(), 0.25, 0.001)
	await step(20)
	_light()
	assert_almost_eq(enemy.juggle_share(), 0.33, 0.001)
	var unbroken: HitEvent = _weighted(make_hit(HitData.Reaction.FLINCH, 14.0), LIGHT)
	unbroken.result.stagger = 1.0
	enemy.on_hit_received(unbroken)
	assert_almost_eq(enemy.juggle_share(), 0.41, 0.001, "also when the poise held")


func test_a_launch_that_poise_or_shield_prevents_does_not_count() -> void:
	await setup(LEVY, BEFORE_ME)
	var weak: HitEvent = _weighted(make_launch(), LAUNCHER)
	weak.result.stagger = 1.0
	enemy.on_hit_received(weak)
	assert_eq(enemy.juggle_share(), 0.0)


func test_at_100_it_drops_and_nothing_holds_it(hz: int = use_parameters([60, 120])) -> void:
	await setup(LEVY, BEFORE_ME, hz)
	make_tough()
	await _fill()
	assert_eq(enemy.juggle_share(), 1.0)
	var height: float = enemy.global_position.y
	var before: float = enemy.health.current
	await step()
	while enemy.is_airborne():
		assert_lt(enemy.global_position.y, height)
		height = enemy.global_position.y
		_light()
		_launch()
		await step()
	assert_lt(enemy.health.current, before, "it still takes damage")


func test_the_weight_clears_only_when_it_stands() -> void:
	await setup(LEVY, BEFORE_ME)
	make_tough()
	await _fill()
	assert_gt(await ticks_until(state_is(Enemy.STATE_KNOCKDOWN), 100), 0)
	await step(5)
	_launch()
	assert_eq(enemy.current_state(), Enemy.STATE_KNOCKDOWN, "cannot be relaunched from the ground")
	assert_eq(enemy.juggle_share(), 1.0)
	assert_gt(await ticks_until(state_is(Enemy.STATE_GET_UP), 100), 0)
	_launch()
	_light()
	assert_eq(enemy.current_state(), Enemy.STATE_GET_UP)
	assert_gt(await ticks_until(func() -> bool: return enemy.juggle_share() == 0.0, 60), 0)
	assert_true(enemy.current_state() in [Enemy.STATE_IDLE, Enemy.STATE_CIRCLE, Enemy.STATE_APPROACH])
	_launch()
	assert_eq(enemy.current_state(), Enemy.STATE_LAUNCHED, "a new round may begin")


func test_a_finisher_still_drives_a_full_target_down() -> void:
	await setup(LEVY, BEFORE_ME)
	make_tough()
	await _fill()
	var slam: HitEvent = _weighted(make_hit(HitData.Reaction.KNOCKDOWN, 40.0), 18.0)
	slam.request.hit.flags = HitData.FLAG_SLAM
	enemy.on_hit_received(slam)
	assert_between(await ticks_until(state_is(Enemy.STATE_KNOCKDOWN), 100), 2, 10)


## The proof of I-27: someone who can hit at any moment with whatever is worst for the enemy.
## Longest time without standing: 100 / 8 hits, each just before it would have stood up, then fall, lying, getting up.
func test_no_sequence_of_hits_keeps_it_from_standing(p: Array = use_parameters([[60, 1], [120, 4]])) -> void:
	await setup(LEVY, BEFORE_ME, p[0])
	make_tough()
	var random := RandomNumberGenerator.new()
	random.seed = p[1]
	var frame: float = CombatClock.frames_per_tick()
	var longest: float = 0.0
	var down: float = 0.0
	var next: float = 0.0
	var rounds: int = 0
	for i: int in roundi(4000.0 / frame):
		next -= frame
		if next <= 0.0:
			next = random.randf_range(3.0, 30.0)
			match random.randi_range(0, 3):
				0:
					_launch()
				1, 2:
					_light()
				3:
					enemy.on_hit_received(_weighted(make_hit(HitData.Reaction.KNOCKDOWN, 40.0, 0.5, 1.0), 18.0))
			enemy.clock.add_hitstop(3.0)
		await step()
		if enemy.current_state() in [Enemy.STATE_IDLE, Enemy.STATE_CIRCLE, Enemy.STATE_APPROACH, Enemy.STATE_ATTACK]:
			rounds += 1 if down > 60.0 else 0
			down = 0.0
		else:
			down += frame
			longest = maxf(longest, down)
	gut.p("JUGGLE hz=%d seed=%d: stood up %d times, longest without standing %.0f frames" % [p[0], p[1], rounds, longest])
	assert_gt(rounds, 5)
	assert_lt(longest, 550.0)


func test_relaunching_at_the_worst_moment_ends(gap: int = use_parameters([2, 10, 24, 40, 80, 99])) -> void:
	await setup(LEVY, BEFORE_ME)
	make_tough()
	var launches: int = 0
	for i: int in 1500:
		if i % gap == 0:
			_launch()
			launches += 1
		await step()
		if i > gap and enemy.juggle_share() == 0.0:
			break
	assert_eq(enemy.juggle_share(), 0.0, "stood up although it was launched every %d frames" % gap)
	assert_lt(launches, 60)


func test_the_body_darkens() -> void:
	await setup(LEVY, BEFORE_ME)
	make_tough()
	var capsule: MeshInstance3D = enemy.get_node("Visual/Body/Lean/Capsule")
	var material: StandardMaterial3D = capsule.material_override
	var before: float = material.albedo_color.get_luminance()
	_launch()
	await wait_process_frames(2)
	var part: float = material.albedo_color.get_luminance()
	assert_lt(part, before)
	await _fill()
	await wait_process_frames(2)
	assert_lt(material.albedo_color.get_luminance(), part)
	assert_lt(material.albedo_color.get_luminance(), before * 0.4)
