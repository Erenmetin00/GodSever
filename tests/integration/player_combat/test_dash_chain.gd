extends PlayerCombatTestCase


## Dashes `gap` frames after the previous dash started; returns whether it had i-frames.
func _dash_after(gap: float) -> bool:
	await step_frames(gap - 1.0)
	await step(roundi(CombatClock.ticks_per_frame()) - 1)
	await press_and_step(InputActions.DASH)
	assert_eq(player.dash_frame(), 1)
	assert_eq(defense.calls[-1], "dodge air=false iframes=%s" % player.dash_has_iframes())
	return player.dash_has_iframes()


func test_third_dash_within_40_frames_has_no_iframes(hz: int = use_parameters(RATES)) -> void:
	await setup_combat(hz)
	assert_true(await _dash_after(5.0))
	assert_true(await _dash_after(21.0))
	assert_false(await _dash_after(40.0))
	assert_false(await _dash_after(21.0), "the chain goes on")
	assert_true(await _dash_after(41.0), "cleared after 40 frames")
	assert_true(await _dash_after(21.0))
	assert_false(await _dash_after(21.0))


func test_perfect_dodge_clears_the_chain() -> void:
	await setup_combat()
	var enemy: DummyActor = add_enemy(Vector3(0.0, 0.0, 30.0))
	await _dash_after(5.0)
	await _dash_after(21.0)
	apply(hit_event(enemy, player, HitResult.Outcome.PERFECT_DODGE))
	assert_true(await _dash_after(21.0))
	assert_true(await _dash_after(21.0))
	assert_false(await _dash_after(21.0))


func test_dash_passes_through_bodies() -> void:
	await setup_combat()
	add_enemy(Vector3(0.0, 0.0, -2.0))
	await press_and_step(InputActions.DASH)
	assert_false(player.is_solid())
	await step(19)
	assert_almost_eq(player.global_position.z, -4.5, 0.01)
	await step()
	assert_true(player.is_solid())
