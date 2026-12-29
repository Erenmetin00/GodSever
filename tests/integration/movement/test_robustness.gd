extends MovementTestCase
## Random but repeatable input in a cluttered arena. Looks for tunnelling, launches and lost speed limits.

const SECONDS := 6
const HALF_ARENA := 12.0


func _build_arena(random: RandomNumberGenerator) -> void:
	add_floor()
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var size := Vector3(0.3, 30.0, 30.0) if side.x != 0.0 else Vector3(30.0, 30.0, 0.3)
		add_box(size, side * HALF_ARENA + Vector3.UP * 14.0)
	for i: int in 30:
		var size := Vector3(random.randf_range(0.5, 4.0), random.randf_range(0.1, 2.0), random.randf_range(0.5, 4.0))
		var at := Vector3(random.randf_range(-11.0, 11.0), random.randf_range(0.0, 1.0), random.randf_range(-11.0, 11.0))
		if at.length() > 3.0:
			add_box(size, at, Vector3(random.randf_range(-40.0, 40.0), random.randf_range(0.0, 90.0), 0.0))


func test_random_input_never_leaves_the_arena(p: Array = use_parameters([[60, 1], [60, 2], [120, 3], [120, 4]])) -> void:
	var hz: int = p[0]
	var random := RandomNumberGenerator.new()
	random.seed = p[1]
	await use_rate(hz)
	_build_arena(random)
	await spawn()
	var highest_step: float = 0.0
	var fastest: float = 0.0
	var outside: int = 0
	var before: Vector3 = player.global_position
	for tick: int in SECONDS * hz:
		if tick % roundi(hz * 0.25) == 0:
			source.move = Vector2.from_angle(random.randf_range(-PI, PI)) * float(random.randi_range(0, 3) > 0)
			source.dash_held = random.randf() < 0.5
			source.press(InputActions.JUMP if random.randf() < 0.5 else InputActions.DASH)
		var was_grounded: bool = player.motor.grounded
		await step()
		var now: Vector3 = player.global_position
		if was_grounded and player.motor.grounded:
			highest_step = maxf(highest_step, now.y - before.y)
		fastest = maxf(fastest, Vector2(now.x - before.x, now.z - before.z).length() * hz)
		if now.y < -0.02 or absf(now.x) > HALF_ARENA or absf(now.z) > HALF_ARENA or not now.is_finite():
			outside += 1
		before = now
	gut.p("highest climb in a tick %.3f m, fastest %.2f m/s" % [highest_step, fastest])
	assert_eq(outside, 0)
	# Launch speed of a dash without direction: twice the mean speed.
	assert_lt(fastest, 2.0 * 4.5 * 3.0 + 0.5)
	assert_lt(highest_step, 0.46, "a step, or a dash up the steepest slope")
