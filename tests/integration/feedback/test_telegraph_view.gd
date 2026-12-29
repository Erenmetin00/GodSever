extends "res://tests/integration/feedback/feedback_test_case.gd"

var view: TelegraphView
var symbol: MeshInstance3D
var glint: MeshInstance3D


func before_each() -> void:
	super()
	view = _bound_views()[0]
	symbol = view.get_node("Symbol")
	glint = view.get_node("Glint")
	view.set_process(false)


func _bound_views() -> Array[Node]:
	return feedback.find_children("*", "TelegraphView", false, false).filter(
			func(node: Node) -> bool: return (node as TelegraphView).shown_actor() != null)


func _value(parameter: StringName) -> Variant:
	return symbol.get_instance_shader_parameter(parameter)


func _tick(frames: int) -> void:
	for frame: int in frames:
		director.tick()
	# Between ticks the picture lags behind; the end of the tick is what this test is about.
	enemy.local_frames = 0.0
	view._process(DELTA)


func test_only_enemies_have_one() -> void:
	assert_eq(_bound_views().size(), 1)
	assert_eq(view.shown_actor(), enemy)


func test_each_class_has_its_own_shape_and_colour() -> void:
	var seen: Dictionary = {}
	for attack_class: HitData.AttackClass in [HitData.AttackClass.CRUSHING, HitData.AttackClass.UNPARRYABLE, HitData.AttackClass.CLASH]:
		enemy.runner.interrupt()
		enemy.runner.request(attack(30, attack_class))
		_tick(5)
		assert_true(symbol.visible)
		assert_eq(_value(&"shape"), attack_class)
		seen[(_value(&"tint") as Color).to_html(false)] = true
	assert_eq(seen.keys(), ["ffa31a", "ff2b3a", "ffffff"])


func test_grows_until_the_first_active_frame_then_goes() -> void:
	enemy.runner.request(attack(30, HitData.AttackClass.CRUSHING))
	var last: float = -1.0
	for frame: int in 30:
		_tick(1)
		assert_gt(_value(&"progress") as float, last, str(frame))
		last = _value(&"progress")
	assert_almost_eq(last, 1.0, 0.0001, "full at the end of the startup")
	assert_almost_eq(_value(&"opacity") as float, 1.0, 0.0001)
	_tick(3)
	assert_lt(_value(&"opacity") as float, 0.6, "fades")
	_tick(2)
	assert_false(symbol.visible, "gone after the last active frame")


func test_follows_the_local_time() -> void:
	enemy.runner.request(attack(30, HitData.AttackClass.CRUSHING))
	enemy.clock.set_slow(&"test", 0.5)
	_tick(30)
	assert_almost_eq(_value(&"progress") as float, 0.5, 0.0001)
	enemy.clock.add_hitstop(5.0)
	_tick(5)
	assert_almost_eq(_value(&"progress") as float, 0.5, 0.0001)


func test_interrupted_attack_hides_it_at_once() -> void:
	enemy.runner.request(attack(30, HitData.AttackClass.CLASH))
	_tick(10)
	enemy.runner.interrupt()
	_tick(1)
	assert_false(symbol.visible)


func test_normal_attacks_only_glint_shortly_before_the_hit() -> void:
	var action: ActionData = attack(30)
	action.path = HitPathData.new()
	action.path.frames = [0.0, 60.0]
	action.path.grips = [Vector3.UP, Vector3.UP]
	action.path.directions = [Vector3.UP, Vector3.FORWARD]
	action.path.length_m = 1.0
	enemy.runner.request(action)
	_tick(3)
	assert_false(symbol.visible)
	assert_almost_eq(glint.get_instance_shader_parameter(&"opacity") as float, 0.0, 0.0001)
	_tick(16)
	assert_almost_eq(glint.get_instance_shader_parameter(&"opacity") as float, 1.0, 0.01)
	assert_almost_eq(glint.global_position, enemy.global_position + action.path.tip_at(19.0), Vector3.ONE * 0.001)


func test_later_hit_gets_its_own_progress() -> void:
	var action: ActionData = attack(20)
	var second: HitData = HitData.new()
	second.first_frame = 41
	second.last_frame = 44
	second.attack_class = HitData.AttackClass.UNPARRYABLE
	action.hits.append(second)
	assert_eq(TelegraphView.next_hit(action, 0.0), action.hits[0])
	assert_eq(TelegraphView.next_hit(action, 25.0), second)
	assert_null(TelegraphView.next_hit(action, 44.0))
	assert_almost_eq(TelegraphView.progress_of(action, second, 32.5), 0.5, 0.0001)
