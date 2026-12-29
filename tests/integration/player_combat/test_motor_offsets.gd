extends PlayerCombatTestCase
## launch() and slide_by(), which enemies rely on as well.


func test_launch_reaches_the_height(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	var enemy: DummyActor = add_enemy(Vector3(5.0, 0.0, 0.0))
	await step(3)
	enemy.motor.launch(3.2)
	var peak: float = 0.0
	for tick: int in hz:
		await step()
		peak = maxf(peak, enemy.global_position.y)
	assert_almost_eq(peak, 3.2, 0.03)


func test_slide_by_on_the_ground_and_in_the_air() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(5.0, 0.0, 0.0))
	await step(3)
	assert_true(enemy.motor.grounded)
	enemy.motor.slide_by(Vector3(0.0, 0.0, 0.5))
	assert_almost_eq(enemy.global_position, Vector3(5.0, 0.0, 0.5), Vector3.ONE * 0.005)
	assert_true(enemy.motor.grounded)
	enemy.motor.launch(3.2)
	await step(5)
	var speed: float = enemy.velocity.y
	var height: float = enemy.global_position.y
	enemy.motor.slide_by(Vector3(0.5, 9.0, 0.0))
	assert_eq(enemy.velocity.y, speed)
	assert_almost_eq(enemy.global_position, Vector3(5.5, height, 0.5), Vector3.ONE * 0.005)
	assert_false(enemy.motor.grounded)


func test_slide_by_stops_at_walls() -> void:
	await setup_combat()
	add_box(Vector3(1.0, 4.0, 10.0), Vector3(7.0, 2.0, 0.0))
	var enemy: DummyActor = add_enemy(Vector3(5.0, 0.0, 0.0))
	await step(3)
	for i: int in 5:
		enemy.motor.slide_by(Vector3(0.5, 0.0, 0.0))
	assert_almost_eq(enemy.global_position.x, 6.15, 0.01)
