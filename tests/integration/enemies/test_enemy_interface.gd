extends EnemyTestCase

const HUD: PackedScene = preload("res://scenes/ui/vitals_hud.tscn")


func _bar() -> HealthBar3D:
	return enemy.get_node("Visual/HealthBar")


func test_bar_appears_with_the_first_hit_and_fades() -> void:
	await setup(LEVY)
	assert_false(_bar().visible)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 90.0))
	assert_true(_bar().visible)
	assert_almost_eq(_bar().get_instance_shader_parameter(&"health") as float, 0.5, 0.001)
	assert_eq(_bar().opacity(), 1.0)
	_bar()._process(_bar().visible_seconds + 0.25)
	assert_almost_eq(_bar().opacity(), 0.5, 0.01)
	_bar()._process(1.0)
	assert_false(_bar().visible)


func test_hud_trail_follows_later() -> void:
	await setup(LEVY)
	var hud: VitalsHud = HUD.instantiate()
	add_child_autofree(hud)
	hud.set_process(false)
	hud.bind(enemy)
	enemy.health.take(90.0)
	assert_almost_eq(hud.shown_share(), 0.5, 0.001)
	hud._process(hud.trail_hold_seconds)
	assert_almost_eq(hud.trail_share(), 1.0, 0.001)
	hud._process(5.0)
	assert_almost_eq(hud.trail_share(), 0.5, 0.001)


func test_interface_survives_a_freed_actor() -> void:
	await setup(LEVY)
	var hud: VitalsHud = HUD.instantiate()
	add_child_autofree(hud)
	hud.bind(enemy)
	var bar: HealthBar3D = (load("res://scenes/ui/health_bar_3d.tscn") as PackedScene).instantiate()
	add_child_autofree(bar)
	bar.bind(enemy)
	enemy.on_hit_received(make_hit(HitData.Reaction.FLINCH, 14.0, 0.0, 20.0))
	enemy.free()
	await wait_process_frames(3)
	assert_true(bar.visible)
	hud.bind(opponent)
	assert_almost_eq(hud.shown_share(), 1.0, 0.001)
