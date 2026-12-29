extends GutTest

const CONFIG: BodyMotionConfig = preload("res://data/combat/feedback/body_motion.tres")


func _action() -> ActionData:
	var hit := HitData.new()
	hit.stagger = 24.0
	var action := ActionData.new()
	action.startup_frames = 20
	action.active_frames = 5
	action.recovery_frames = 28
	action.hits = [hit]
	return action


func test_starts_and_ends_neutral_without_jumps() -> void:
	var action: ActionData = _action()
	assert_eq(BodyMotion.attack_pose(action, 0.0, CONFIG), Vector3.ZERO)
	assert_almost_eq(BodyMotion.attack_pose(action, 53.0, CONFIG), Vector3.ZERO, Vector3.ONE * 0.0001)
	var before := Vector3.ZERO
	for step: int in range(1, 531):
		var pose: Vector3 = BodyMotion.attack_pose(action, step * 0.1, CONFIG)
		assert_lt((pose - before).length(), 2.0, str(step))
		before = pose


func test_wound_up_before_and_driven_during_the_active_frames() -> void:
	var action: ActionData = _action()
	assert_almost_eq(BodyMotion.attack_pose(action, 17.0, CONFIG).x, -CONFIG.lean_back_deg, 0.01)
	assert_almost_eq(BodyMotion.attack_pose(action, 23.0, CONFIG).x, CONFIG.lean_forward_deg, 0.01)


func test_twist_follows_the_weapon() -> void:
	var action: ActionData = _action()
	action.path = HitPathData.new()
	action.path.frames = [0.0, 20.0, 25.0]
	action.path.grips = [Vector3.UP, Vector3.UP, Vector3.UP]
	action.path.directions = [Vector3.RIGHT, Vector3.RIGHT, Vector3(-0.8, 0.0, -0.6)]
	assert_almost_eq(BodyMotion.swing_side(action), 1.0, 0.001, "right to left")
	assert_lt(BodyMotion.attack_pose(action, 17.0, CONFIG).y, 0.0, "shoulders wind to the right first")
	assert_gt(BodyMotion.attack_pose(action, 25.0, CONFIG).y, 0.0)


func test_shake_ends() -> void:
	assert_almost_eq(BodyMotion.shake_share(0.0, 6.0), 1.0, 0.0001)
	assert_lt(BodyMotion.shake_share(1.0, 6.0), 0.0, "other side")
	assert_eq(BodyMotion.shake_share(6.0, 6.0), 0.0)
	assert_eq(BodyMotion.shake_share(0.0, 0.0), 0.0)
