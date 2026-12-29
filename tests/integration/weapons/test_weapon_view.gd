extends ScanTestCase
## View and trail against the simulation. _process is called by hand, so every moment can be checked.

const SCENE: PackedScene = preload("res://scenes/weapons/greatsword.tscn")
const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const SLOTS: Array[StringName] = [&"l1", &"l2", &"l3", &"l4", &"h", &"bh", &"dl", &"al1", &"al2", &"al3"]
const DELTA: float = 1.0 / 60.0

var view: WeaponView


func before_each() -> void:
	await super()
	view = SCENE.instantiate()
	attacker.get_node("Visual").add_child(view)
	view.set_process(false)


func _action(slot: StringName) -> ActionData:
	return (load(WEAPON) as WeaponData).slot(slot)


## One tick of the runner followed by one rendered frame.
func _show(frames: float) -> void:
	attacker.local_frames = frames
	# Zero local frames mean that the pose of the tick's end is shown, without interpolation.
	attacker.runner.advance(frames)
	attacker.local_frames = 0.0
	view._process(DELTA)


func test_blade_lies_on_the_path_in_active_frames(slot: StringName = use_parameters(SLOTS)) -> void:
	var action: ActionData = _action(slot)
	# Riposte is the hardest case: least time to blend.
	for skip: int in [0, action.startup_frames / 2]:
		attacker.runner.interrupt()
		view._process(1.0)
		attacker.runner.request(action, skip)
		while attacker.runner.elapsed < action.last_active_frame():
			_show(0.5)
			var elapsed: float = attacker.runner.elapsed
			if elapsed < action.startup_frames:
				continue
			assert_almost_eq(view.global_position, attacker.global_transform * action.path.grip_at(elapsed), Vector3.ONE * 0.001)
			var tip: Vector3 = view.global_transform * Vector3(0, 0, -action.path.length_m)
			assert_almost_eq(tip, attacker.global_transform * action.path.tip_at(elapsed), Vector3.ONE * 0.003)


func test_leaning_visual_does_not_move_the_blade() -> void:
	var visual: Node3D = attacker.get_node("Visual")
	visual.rotation_degrees = Vector3(20, 0, 15)
	attacker.runner.request(_action(&"l1"))
	for i: int in 14:
		_show(1.0)
	assert_almost_eq(view.global_position, _action(&"l1").path.grip_at(14.0), Vector3.ONE * 0.001)


func test_no_jumps_through_a_whole_string_and_back() -> void:
	view._process(DELTA)
	var last_grip: Vector3 = view.shown_grip()
	var last_direction: Vector3 = view.shown_direction()
	var largest_grip: float = 0.0
	var largest_turn: float = 0.0
	for slot: StringName in [&"l1", &"l2", &"l3", &"l4", &""]:
		if slot == &"":
			attacker.runner.interrupt()
		else:
			assert_true(attacker.runner.request(_action(slot)))
		var ticks: int = 40 if slot in [&"l4", &""] else _action(slot).cancel_frame - 1
		for i: int in ticks:
			_show(1.0)
			largest_grip = maxf(largest_grip, view.shown_grip().distance_to(last_grip))
			largest_turn = maxf(largest_turn, view.shown_direction().angle_to(last_direction))
			last_grip = view.shown_grip()
			last_direction = view.shown_direction()
	assert_lt(largest_grip, 0.5)
	assert_lt(rad_to_deg(largest_turn), 62.0, "the fastest frame of a strike, nothing faster")
	assert_almost_eq(view.shown_grip(), view.carry_grip, Vector3.ONE * 0.001, "back in the carry pose")


func test_hitstop_holds_the_pose() -> void:
	attacker.runner.request(_action(&"l1"))
	for i: int in 14:
		_show(1.0)
	var pose: Transform3D = view.global_transform
	var sections: int = view.trail.section_count()
	for i: int in 5:
		view._process(DELTA)
	assert_true(view.global_transform.is_equal_approx(pose))
	assert_eq(view.trail.section_count(), sections, "the trail waits too")


func test_shows_the_moment_between_two_ticks() -> void:
	attacker.runner.request(_action(&"l1"))
	attacker.runner.advance(5.0)
	attacker.runner.advance(1.0)
	attacker.local_frames = 1.0
	assert_almost_eq(WeaponView.displayed_frame(attacker), 5.0 + Engine.get_physics_interpolation_fraction(), 0.001)
	attacker.local_frames = 0.0
	assert_eq(WeaponView.displayed_frame(attacker), 6.0, "hitstop")


func test_trail_exists_only_around_active_frames() -> void:
	var action: ActionData = _action(&"l1")
	attacker.runner.request(action)
	while not attacker.runner.is_complete():
		_show(1.0)
		var elapsed: float = attacker.runner.elapsed
		if elapsed <= action.startup_frames or elapsed > action.last_active_frame() + view.trail.fade_frames:
			assert_eq(view.trail.section_count(), 0, "at %.0f" % elapsed)
		elif elapsed <= action.last_active_frame():
			assert_gt(view.trail.section_count(), 1, "at %.0f" % elapsed)


func test_trail_is_the_path_at_any_frame_rate() -> void:
	var action: ActionData = _action(&"l1")
	for frames: float in [0.3, 1.0, 4.0]:
		attacker.runner.interrupt()
		view._process(1.0)
		attacker.position = Vector3.ZERO
		attacker.reset_physics_interpolation()
		attacker.runner.request(action)
		while attacker.runner.elapsed < 15.99:
			_show(minf(frames, 16.0 - attacker.runner.elapsed))
		var points: PackedVector3Array = view.trail.outer_points()
		assert_almost_eq(points[0], action.path.tip_at(12.0), Vector3.ONE * 0.002)
		assert_almost_eq(points[-1], action.path.tip_at(16.0), Vector3.ONE * 0.002)
		for at: float in [12.5, 13.25, 14.0, 15.75]:
			assert_lt(_distance_to(points, action.path.tip_at(at)), 0.002, "%.2f with %.1f per frame" % [at, frames])


func _distance_to(points: PackedVector3Array, wanted: Vector3) -> float:
	var nearest: float = INF
	for point: Vector3 in points:
		nearest = minf(nearest, point.distance_to(wanted))
	return nearest


func test_trail_fades_after_an_interruption() -> void:
	attacker.runner.request(_action(&"l1"))
	for i: int in 14:
		_show(1.0)
	attacker.runner.interrupt()
	for i: int in 8:
		view._process(DELTA)
	assert_eq(view.trail.section_count(), 0)


func test_weapon_without_actor_or_path_is_harmless() -> void:
	var lonely: WeaponView = SCENE.instantiate()
	add_child_autofree(lonely)
	lonely._process(DELTA)
	assert_eq(lonely.trail.section_count(), 0)
	var action: ActionData = sweep_action()
	action.path = null
	attacker.runner.request(action)
	for i: int in 20:
		_show(1.0)
	assert_almost_eq(view.shown_grip(), view.carry_grip, Vector3.ONE * 0.001)


func test_freeing_the_view_changes_nothing() -> void:
	await spawn(Vector3(0, 0, -1.5))
	play(_action(&"l1"), 1.0)
	var with_view: Vector3 = events[0].position
	view.free()
	events.clear()
	play(_action(&"l1"), 1.0)
	assert_eq(events.size(), 1)
	assert_eq(events[0].position, with_view)


func test_model_is_as_long_as_the_hit_capsule() -> void:
	var farthest: float = 0.0
	for part: Node in view.get_node("Model").get_children():
		var box: AABB = (part as MeshInstance3D).transform * (part as MeshInstance3D).get_aabb()
		farthest = maxf(farthest, -box.position.z)
	assert_almost_eq(farthest, _action(&"l1").path.length_m, 0.01)


func test_debug_view_draws_and_clears() -> void:
	var debug := HitDebugView.new()
	add_child_autofree(debug)
	assert_eq(debug.mesh.get_surface_count(), 0)
	debug.enabled = true
	var idle: int = debug.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	attacker.runner.request(_action(&"l1"))
	attacker.runner.advance(13.0)
	attacker.runner.advance(1.0)
	debug.refresh()
	assert_gt(debug.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), idle, "swept capsules")
	debug.enabled = false
	assert_eq(debug.mesh.get_surface_count(), 0)
