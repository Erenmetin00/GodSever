extends ScanTestCase
## Every Greatsword action against the standard enemy capsule, without the step of the attack.

const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const REACH_M: float = 3.2
const RADIUS_M: float = 0.35
const SLOTS: Array[StringName] = [&"l1", &"l2", &"l3", &"l4", &"h", &"bh", &"dl", &"al1", &"al2", &"al3"]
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
