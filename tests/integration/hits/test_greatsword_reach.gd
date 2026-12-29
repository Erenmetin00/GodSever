extends ScanTestCase
## Every Greatsword action against the standard enemy capsule, without the step of the attack.

const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const REACH_M: float = 3.2
const RADIUS_M: float = 0.35
## 28 m/s (plan, I-22).
const FALL_M_PER_FRAME: float = 28.0 / 60.0
const SLOTS: Array[StringName] = [&"l1", &"l2", &"l3", &"l4", &"h", &"bh", &"dl", &"al1", &"al2", &"al3",
		&"pl", &"hc", &"th", &"wa", &"sw"]
const RATES: Array[float] = [1.0, 0.5, 0.3]


func _hits_at(slot: StringName, distance: float, frames: float = 1.0) -> int:
	var target: ScanTestActor = await spawn(Vector3(0, 0, -distance))
	events.clear()
	play((load(WEAPON) as WeaponData).slot(slot), frames)
	target.free()
	return events.size()


func test_reaches_3_2_m(slot: StringName = use_parameters(SLOTS)) -> void:
	for frames: float in RATES:
		# The nearest point of the target is 5 cm inside the reach.
		assert_eq(await _hits_at(slot, REACH_M + RADIUS_M - 0.05, frames), 1, "%s at full reach" % slot)
	assert_eq(await _hits_at(slot, REACH_M + RADIUS_M + 0.15), 0, "%s does not reach farther" % slot)


func test_hits_a_touching_target(slot: StringName = use_parameters(SLOTS)) -> void:
	for frames: float in RATES:
		assert_eq(await _hits_at(slot, RADIUS_M * 2.0, frames), 1, "%s against a touching target" % slot)


func test_hits_everything_between(slot: StringName = use_parameters(SLOTS)) -> void:
	for distance: float in [1.0, 1.5, 2.0, 2.5, 3.0]:
		assert_eq(await _hits_at(slot, distance), 1, "%s at %.1f m" % [slot, distance])


func test_cleave_is_the_widest() -> void:
	var h: Array[bool] = []
	for degrees: float in [-100.0, -60.0, 60.0, 100.0]:
		var angle: float = deg_to_rad(degrees)
		var target: ScanTestActor = await spawn(Vector3(sin(angle), 0, -cos(angle)) * 2.2)
		events.clear()
		play((load(WEAPON) as WeaponData).slot(&"h"), 1.0)
		h.append(events.size() == 1)
		target.free()
	assert_eq(h, [true, true, true, true] as Array[bool])


func test_turning_weight_hits_all_around() -> void:
	for degrees: int in range(0, 360, 45):
		var target: ScanTestActor = await spawn(_around(degrees, 2.2))
		events.clear()
		play((load(WEAPON) as WeaponData).slot(&"pl"), 1.0)
		assert_eq(events.size(), 1, "%d degrees" % degrees)
		target.free()


func _around(degrees: float, distance: float) -> Vector3:
	return Vector3(sin(deg_to_rad(degrees)), 0, -cos(deg_to_rad(degrees))) * distance


## Falls like the runner will let it fall: the frame before the landing group repeats until the ground is there.
func _plunge(height: float, frames: float) -> void:
	var action: ActionData = (load(WEAPON) as WeaponData).slot(&"ah")
	var hold: float = action.hits[1].first_frame - 1.0
	var runner: ActionRunner = attacker.runner
	events.clear()
	attacker.position.y = height
	attacker.force_update_transform()
	runner.interrupt()
	runner.request(action)
	while not runner.is_complete():
		var before: Transform3D = attacker.global_transform
		var is_falling: bool = runner.elapsed >= action.startup_frames and attacker.position.y > 0.0
		if is_falling and runner.elapsed + frames > hold:
			runner.elapsed = hold - frames
		runner.advance(frames)
		if is_falling:
			attacker.position.y = maxf(attacker.position.y - FALL_M_PER_FRAME * frames, 0.0)
			attacker.force_update_transform()
			if attacker.position.y <= 0.0:
				# Landed: whatever was left of the fall is over.
				attacker.scanner.scan(attacker, action, runner.previous_elapsed, runner.elapsed, before,
						attacker.global_transform, events)
				runner.elapsed = hold
				continue
		attacker.scanner.scan(attacker, action, runner.previous_elapsed, runner.elapsed, before,
				attacker.global_transform, events)


func _groups() -> Array[int]:
	var result: Array[int] = []
	for event: HitEvent in events:
		result.append(event.request.hit.group)
	return result


func test_plunge_hits_on_the_way_down_and_on_landing() -> void:
	for height: float in [1.0, 3.0, 5.0]:
		for frames: float in RATES:
			var target: ScanTestActor = await spawn(Vector3(0, 0, -1.2))
			_plunge(height, frames)
			assert_eq(_groups(), [0, 1] as Array[int], "from %.0f m at rate %.1f" % [height, frames])
			target.free()


func test_the_landing_strikes_around_him() -> void:
	for degrees: int in range(0, 360, 45):
		for distance: float in [0.75, 1.0]:
			var target: ScanTestActor = await spawn(_around(degrees, distance))
			_plunge(3.0, 1.0)
			assert_true(1 in _groups(), "%d degrees at %.2f m" % [degrees, distance])
			target.free()


func test_the_plunge_is_not_a_room_clearer() -> void:
	for degrees: int in range(0, 360, 45):
		var target: ScanTestActor = await spawn(_around(degrees, 3.2))
		_plunge(3.0, 1.0)
		assert_eq(events.size(), 0, "%d degrees" % degrees)
		target.free()


func test_the_weapon_art_does_not_strike_while_it_absorbs() -> void:
	await spawn(Vector3(0, 0, -1.5))
	var action: ActionData = (load(WEAPON) as WeaponData).slot(&"wa")
	play(action, 1.0)
	assert_eq(events.size(), 1)
	assert_gt(event_elapsed[0], float(action.absorb_last_frame))
