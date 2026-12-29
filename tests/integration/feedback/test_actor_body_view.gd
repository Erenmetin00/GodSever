extends "res://tests/integration/feedback/feedback_test_case.gd"

var view: ActorBodyView
var body: MeshInstance3D
var weapon: MeshInstance3D
var rest: Transform3D


func before_each() -> void:
	super()
	view = enemy.get_node("Visual/BodyView")
	body = enemy.get_node("Visual/Body")
	weapon = enemy.get_node("Visual/Weapon")
	rest = body.transform
	view.set_physics_process(false)


## Top of the body relative to the rest pose, in the space of Visual: -Z is forward.
func _head() -> Vector3:
	return body.transform * Vector3.UP * 1.0 - rest * Vector3.UP * 1.0


func _tick(frames: int, local: float = 1.0) -> void:
	for frame: int in frames:
		enemy.runner.advance(local)
		view.update_pose(1.0, local)


func _hit(reaction: HitData.Reaction, frames: float, hitstop: float = 6.0) -> HitEvent:
	var event: HitEvent = hit_event(O.HIT, "heavy")
	event.result.reaction = reaction
	event.result.reaction_frames = frames
	event.result.hitstop_frames = hitstop
	return event


func test_attack_leans_back_drives_forward_and_settles() -> void:
	enemy.runner.request(attack(20))
	_tick(17)
	assert_gt(_head().z, 0.1, "wound up")
	_tick(6)
	assert_lt(_head().z, -0.3, "driven through")
	_tick(27)
	enemy.runner.finish_if_complete()
	_tick(20)
	assert_almost_eq(body.transform.origin, rest.origin, Vector3.ONE * 0.001)


func test_weight_scales_the_motion() -> void:
	var leans: Array[float] = []
	for stagger: float in [8.0, 24.0]:
		view.reset()
		enemy.runner.interrupt()
		enemy.runner.request(attack(20, HitData.AttackClass.NORMAL, stagger))
		_tick(23)
		leans.append(-_head().z)
	assert_gt(leans[1], leans[0] * 1.8)


func test_the_weapon_and_the_actor_never_move() -> void:
	var visual: Node3D = enemy.get_node("Visual")
	var before: Array[Transform3D] = [weapon.global_transform, visual.global_transform, enemy.global_transform]
	enemy.runner.request(attack(20))
	enemy.hit_received.emit(_hit(HitData.Reaction.NONE, 0.0))
	for frame: int in 50:
		_tick(1)
		assert_eq([weapon.global_transform, visual.global_transform, enemy.global_transform], before)


func test_no_jump_when_an_action_is_cancelled() -> void:
	enemy.runner.request(attack(20))
	_tick(17)
	var before: Vector3 = _head()
	enemy.runner.cancel()
	enemy.runner.request(attack(12))
	view.update_pose(1.0, 0.0)
	assert_almost_eq(_head(), before, Vector3.ONE * 0.001)


func test_shake_fills_the_hitstop_and_decays() -> void:
	enemy.hit_received.emit(_hit(HitData.Reaction.NONE, 0.0))
	var offsets: Array[float] = []
	for frame: int in 12:
		view.update_pose(1.0, 0.0)
		offsets.append(absf(body.transform.origin.x - rest.origin.x))
	assert_between(offsets.max() as float, 0.01, 0.06)
	assert_lt(offsets[6], offsets[0])
	assert_almost_eq(offsets[-1], 0.0, 0.0001)


func test_tilts_away_and_comes_back() -> void:
	enemy.hit_received.emit(_hit(HitData.Reaction.STUMBLE, 24.0))
	_tick(6)
	assert_lt(_head().z, -0.1, "away from the attacker")
	assert_gt(_head().x, 0.1, "along the weapon")
	_tick(20)
	assert_almost_eq(body.transform.origin, rest.origin, Vector3.ONE * 0.001)


func test_a_dead_body_stays_down_until_it_is_revived() -> void:
	enemy.health.take(5000.0)
	enemy.hit_received.emit(_hit(HitData.Reaction.NONE, 0.0))
	_tick(60)
	assert_lt(body.transform.basis.y.y, 0.2, "lies")
	assert_gt((body.transform * Vector3.ZERO).y, 0.2, "on the ground, not in it")
	enemy.health.refill()
	_tick(1)
	assert_eq(body.transform, rest)


func test_flash_is_short_and_leaves_no_overlay() -> void:
	view.flash(1.0)
	assert_not_null(body.material_overlay)
	_tick(1)
	assert_eq(body.get_instance_shader_parameter(&"flash"), 1.0, "one frame at full strength")
	assert_null(weapon.material_overlay)
	_tick(5)
	assert_null(body.material_overlay)


func test_parried_and_dodged_hits_do_not_move_the_body() -> void:
	for outcome: HitResult.Outcome in [O.PERFECT_PARRY, O.PERFECT_DODGE, O.DODGED]:
		enemy.hit_received.emit(hit_event(outcome, "heavy"))
		_tick(2)
		assert_eq(body.transform, rest)


func test_wrong_path_switches_the_view_off() -> void:
	var lost := ActorBodyView.new()
	lost.body_path = ^"../Nothing"
	lost.config = view.config
	enemy.get_node("Visual").add_child(lost)
	assert_false(lost.is_physics_processing())
	lost.flash(1.0)
	lost.reset()
