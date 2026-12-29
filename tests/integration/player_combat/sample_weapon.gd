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
		&"pl": action(&"pl", [16, 10, 28, 32], firm),
		&"hc": action(&"hc", [38, 5, 34, ActionData.FINISHER], ActionData.Commitment.COMMIT),
		&"th": action(&"th", [18, 6, 28, 32], firm),
		&"ah": air(action(&"ah", [14, 8, 30, ActionData.FINISHER], ActionData.Commitment.COMMIT)),
		&"wa": action(&"wa", [6, 20, 24, 34], ActionData.Commitment.COMMIT),
	}
	_add_specials(weapon)
	var launch: HitData = weapon.slot(&"bh").hits[0]
	launch.flags = HitData.FLAG_LAUNCH
	launch.reaction = HitData.Reaction.LAUNCH
	launch.launch_height_m = 3.2
	return weapon


static func _add_specials(weapon: WeaponData) -> void:
	var second: ActionData = weapon.slot(&"l2")
	second.pause_followup = &"pl"
	second.pause_first_frame = 14
	second.pause_last_frame = 30
	var charged: ActionData = weapon.slot(&"hc")
	charged.charge_levels = [Vector2(20.0, 1.0), Vector2(45.0, 1.6)]
	charged.charge_skip_frames = 20
	var plunge: ActionData = weapon.slot(&"ah")
	plunge.is_plunge = true
	plunge.hits[0].last_frame = 18
	var landing := HitData.new()
	landing.group = 1
	landing.first_frame = 19
	landing.last_frame = 22
	plunge.hits.append(landing)
	var art: ActionData = weapon.slot(&"wa")
	art.absorb_first_frame = 1
	art.absorb_last_frame = 20
	art.absorb_damage_share = 0.5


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
