extends GutTest
## Every action has a clip that fits its data (Phase 3 plan, Contracts). This is also the import check: a clip whose
## length differs from the action fails here instead of being stretched in the game.

const MODEL := "res://assets/characters/kael/kael.glb"
const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const ACTIONS: int = 16

var sampler: ClipSampler
var weapon: WeaponData


func before_all() -> void:
	weapon = load(WEAPON)


func before_each() -> void:
	sampler = ClipSampler.create((load(MODEL) as PackedScene).instantiate() as Node3D)
	add_child_autofree(sampler)


func test_every_action_fits_its_clip() -> void:
	assert_eq(weapon.actions.size(), ACTIONS)
	for slot: StringName in weapon.actions:
		var action: ActionData = weapon.actions[slot]
		assert_eq(action.animation, StringName("kael_gs_" + slot))
		assert_eq(ClipAudit.check(sampler, action), [] as Array[String], "%s" % slot)


func test_attacks_stand_in_place_and_do_not_loop() -> void:
	for slot: StringName in weapon.actions:
		var clip: StringName = weapon.actions[slot].animation
		assert_eq(sampler.clips.get_animation(clip).loop_mode, Animation.LOOP_NONE, clip)
		for way: float in sampler.travel(clip):
			assert_almost_eq(way, 0.0, 0.0001, clip)


func test_a_wrong_length_is_found() -> void:
	var action: ActionData = weapon.slot(&"l1").duplicate() as ActionData
	action.recovery_frames += 1
	var findings: Array[String] = ClipAudit.check(sampler, action)
	assert_eq(findings.size(), 1)
	assert_string_contains(findings[0], "38.00 frames, the action 39")


func test_a_moved_path_is_found() -> void:
	var action: ActionData = weapon.slot(&"l1").duplicate() as ActionData
	action.path = action.path.duplicate() as HitPathData
	# A shallow copy shares its packed arrays with the loaded resource.
	action.path.grips = action.path.grips.duplicate()
	action.path.directions = action.path.directions.duplicate()
	for i: int in action.path.grips.size():
		action.path.grips[i] += Vector3(0.0, 0.06, 0.0)
		action.path.directions[i] = action.path.directions[i].rotated(Vector3.UP, deg_to_rad(6.0))
	var findings: Array[String] = ClipAudit.check(sampler, action)
	assert_eq(findings.size(), 2, str(findings))


func test_a_missing_clip_is_found() -> void:
	var action: ActionData = weapon.slot(&"l1").duplicate() as ActionData
	action.animation = &"kael_gs_nothing"
	assert_string_contains(ClipAudit.check(sampler, action)[0], "missing")


func test_the_view_finds_all_its_clips() -> void:
	var constants: Dictionary = (load("res://src/animation/kael_clips.gd") as Script).get_script_constant_map()
	var checked: int = 0
	for key: String in constants:
		if constants[key] is StringName:
			checked += 1
			assert_true(sampler.clips.has_animation(constants[key]), constants[key])
	assert_gt(checked, 20)


func test_loops_close() -> void:
	for clip: StringName in [KaelClips.IDLE, KaelClips.RUN, KaelClips.SPRINT, KaelClips.FALL, KaelClips.GUARD, KaelClips.CHARGE]:
		assert_eq(sampler.clips.get_animation(clip).loop_mode, Animation.LOOP_LINEAR, clip)
		for bone: StringName in [&"Hips", &"Head", &"LeftFoot", &"RightFoot", &"LeftHand", &"weapon_r"]:
			var first: Vector3 = sampler.bone_at(clip, 0.0, bone).origin
			var last: Vector3 = sampler.bone_at(clip, sampler.frames_of(clip) - 0.001, bone).origin
			assert_lt(first.distance_to(last), 0.01, "%s %s" % [clip, bone])


func test_the_charge_is_held_where_its_release_goes_on() -> void:
	var release: ActionData = weapon.slot(&"hc")
	var grip: Vector3 = sampler.grip_at(KaelClips.CHARGE, 0.0)
	assert_lt(grip.distance_to(release.path.grip_at(release.charge_skip_frames)), 0.02)


func test_planted_feet_stand_still_in_the_world() -> void:
	# While the blade cuts the front foot carries the weight, although Kael still moves forward.
	for slot: StringName in [&"l1", &"l2", &"l3", &"l4", &"h", &"bh"]:
		var action: ActionData = weapon.slot(slot)
		var landed: float = action.startup_frames + 2.0
		var before: Vector3 = sampler.bone_at(action.animation, landed, &"LeftToes").origin
		for frame: float in range(landed, action.last_active_frame() + 4.0):
			var now: Vector3 = sampler.bone_at(action.animation, frame, &"LeftToes").origin
			var slip: float = (now.z - action.motion_at(frame)) - (before.z - action.motion_at(landed))
			assert_almost_eq(slip, 0.0, 0.02, "%s at %.0f" % [slot, frame])
			assert_lt(now.y, 0.04, "%s at %.0f" % [slot, frame])


func test_hit_path_and_motion_can_be_read_back() -> void:
	var action: ActionData = weapon.slot(&"l1")
	var path: HitPathData = sampler.hit_path(action.animation, action.path)
	assert_eq(path.frames, action.path.frames)
	for i: int in path.frames.size():
		assert_almost_eq(path.grips[i], action.path.grips[i], Vector3.ONE * 0.001)
		assert_almost_eq(path.directions[i], action.path.directions[i], Vector3.ONE * 0.002)


func test_the_sever_clip_fits_the_rules() -> void:
	var config: PlayerCombatConfig = load("res://data/player/player_combat_config.tres")
	assert_almost_eq(sampler.frames_of(KaelClips.SEVER), config.sever_frames, 0.01)
	var raised: Vector3 = sampler.direction_at(KaelClips.SEVER, config.sever_kill_frame - 6.0)
	var struck: Vector3 = sampler.direction_at(KaelClips.SEVER, config.sever_kill_frame)
	assert_gt(raised.y, 0.5, "still above his head")
	assert_lt(struck.y, 0.0, "has cut through")
	assert_lt(struck.z, -0.7, "to the front, where the victim stands")


## An elbow that changes sides between two frames looks like a broken arm. A fast swing stays below this.
func test_no_arm_flips_between_two_frames() -> void:
	for clip: StringName in sampler.clips.get_animation_list():
		for bone: StringName in [&"LeftUpperArm", &"RightUpperArm"] as Array[StringName]:
			var last: Quaternion = sampler.bone_at(clip, 0.0, bone).basis.get_rotation_quaternion()
			for frame: int in range(1, roundi(sampler.frames_of(clip)) + 1):
				var now: Quaternion = sampler.bone_at(clip, frame, bone).basis.get_rotation_quaternion()
				assert_lt(rad_to_deg(last.angle_to(now)), 90.0, "%s %s, frame %d" % [clip, bone, frame])
				last = now
