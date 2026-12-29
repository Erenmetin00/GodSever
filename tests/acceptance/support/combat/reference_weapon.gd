class_name ReferenceWeapon extends RefCounted
## Greatsword straight from the table of the Weapon Bible, with one simple forward swing for every action.

const FOLLOWUPS: Dictionary[StringName, StringName] = {l1 = &"l2", l2 = &"l3", l3 = &"l4", al1 = &"al2", al2 = &"al3"}
const REACTIONS: Dictionary[StringName, HitData.Reaction] = {
	h = HitData.Reaction.STUMBLE, l4 = HitData.Reaction.STUMBLE, bh = HitData.Reaction.LAUNCH,
	al3 = HitData.Reaction.KNOCKDOWN,
}
const HITSTOPS: Dictionary[StringName, int] = {h = 6, l4 = 6, bh = 7}


static func greatsword() -> WeaponData:
	var weapon := WeaponData.new()
	weapon.id = &"greatsword"
	var table: Dictionary[StringName, Dictionary] = WeaponBible.greatsword()
	for slot: StringName in WeaponBible.PHASE_2_SLOTS:
		weapon.actions[slot] = _action(slot, table[slot])
	return weapon


## The weapon of the game, with stand-ins from the table for actions nobody has built yet. Proves tests before the
## real actions exist; a result with stand-ins says nothing about the game.
static func completed(real: WeaponData) -> WeaponData:
	var weapon := WeaponData.new()
	weapon.id = real.id
	weapon.actions = real.actions.duplicate()
	var table: Dictionary[StringName, Dictionary] = WeaponBible.greatsword()
	for slot: StringName in table:
		if weapon.slot(slot) == null:
			weapon.actions[slot] = _action(slot, table[slot])
	return weapon


static func _action(slot: StringName, row: Dictionary) -> ActionData:
	var action := ActionData.new()
	action.id = StringName("gs_" + slot)
	action.startup_frames = row.startup
	action.active_frames = row.active
	action.recovery_frames = row.recovery
	action.cancel_frame = row.cancel
	action.commitment = row.tag
	action.is_air = slot.begins_with("al")
	action.air_hold_frames = 10 if action.is_air else 0
	if FOLLOWUPS.has(slot):
		action.followups[InputActions.LIGHT] = StringName("gs_" + FOLLOWUPS[slot])
	action.path = _swing(action)
	action.hits = [_hit(slot, row)]
	return action


static func _hit(slot: StringName, row: Dictionary) -> HitData:
	var hit := HitData.new()
	hit.first_frame = row.startup + 1
	hit.last_frame = row.startup + row.active
	hit.power = row.power
	hit.stagger = row.stagger
	hit.hitstop_frames = HITSTOPS.get(slot, 3)
	hit.reaction = REACTIONS.get(slot, HitData.Reaction.FLINCH)
	if slot == &"bh":
		hit.flags = HitData.FLAG_LAUNCH
		hit.launch_height_m = 3.2
	return hit


## Raised until the hit begins, then across the front.
static func _swing(action: ActionData) -> HitPathData:
	var path := HitPathData.new()
	path.frames = [0.0, action.startup_frames, action.last_active_frame(), action.total_frames()]
	var grip := Vector3(0.0, 1.1, -0.3)
	path.grips = [grip, grip, grip, grip]
	path.directions = [Vector3.UP, Vector3(0.5, 0.2, -1.0).normalized(), Vector3(-0.5, 0.0, -1.0).normalized(),
		Vector3(-0.7, 0.7, -0.1).normalized()]
	path.length_m = 2.2
	path.radius_m = 0.25
	return path
