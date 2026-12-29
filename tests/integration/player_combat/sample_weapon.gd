class_name SampleWeapon extends RefCounted
## A weapon with the shape of the Greatsword table, built in code so that these tests do not depend on tuning.


static func create() -> WeaponData:
	var weapon := WeaponData.new()
	var free := ActionData.Commitment.FREE
	var firm := ActionData.Commitment.FIRM
	weapon.actions = {
		&"l1": action(&"l1", [12, 4, 22, 22], free, &"l2"),
		&"l2": action(&"l2", [11, 4, 22, 21], free, &"l3"),
		&"l3": action(&"l3", [13, 5, 24, 24], free, &"l4"),
		&"l4": action(&"l4", [18, 6, 32, ActionData.FINISHER], firm),
		&"h": action(&"h", [20, 5, 28, 32], firm),
		&"bh": action(&"bh", [15, 5, 28, 26], firm),
		&"dl": action(&"dl", [9, 5, 24, 22], free),
		&"al1": air(action(&"al1", [9, 4, 18, 18], free, &"al2")),
		&"al2": air(action(&"al2", [9, 4, 18, 18], free, &"al3")),
		&"al3": air(action(&"al3", [12, 5, 24, ActionData.FINISHER], firm)),
	}
	var launch: HitData = weapon.slot(&"bh").hits[0]
	launch.flags = HitData.FLAG_LAUNCH
	launch.reaction = HitData.Reaction.LAUNCH
	launch.launch_height_m = 3.2
	return weapon


## numbers: startup, active, recovery, cancel frame.
static func action(
	id: StringName, numbers: Array[int], commitment: ActionData.Commitment, light: StringName = &""
) -> ActionData:
	var result := ActionData.new()
	result.id = id
	result.startup_frames = numbers[0]
	result.active_frames = numbers[1]
	result.recovery_frames = numbers[2]
	result.cancel_frame = numbers[3]
	result.commitment = commitment
	if light != &"":
		result.followups = {InputActions.LIGHT: light}
	var hit := HitData.new()
	hit.first_frame = numbers[0] + 1
	hit.last_frame = numbers[0] + numbers[1]
	result.hits = [hit]
	return result


static func air(result: ActionData) -> ActionData:
	result.is_air = true
	result.air_hold_frames = 10
	return result
