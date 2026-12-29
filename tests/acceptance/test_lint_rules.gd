extends GutTest
## Every rule must find a planted mistake and accept correct code.


func test_length_limits() -> void:
	assert_eq(LintSourceRules.check_length("src/a.gd", "x\n".repeat(300)), {})
	assert_has(LintSourceRules.check_length("src/a.gd", "x\n".repeat(301)), "warning")
	assert_has(LintSourceRules.check_length("src/a.gd", "x\n".repeat(500)), "warning")
	assert_has(LintSourceRules.check_length("src/a.gd", "x\n".repeat(501)), "error")


func test_function_length_counts_the_header() -> void:
	var fine: String = "func a() -> void:\n" + "\tpass\n".repeat(39) + "\n\n# note\nfunc b() -> void:\n\tpass\n"
	assert_eq(LintSourceRules.check_functions("a.gd", fine).size(), 0)
	var long: String = "static func a(\n\t\tx: int,\n) -> void:\n" + "\tpass\n".repeat(38) + "func b() -> void:\n\tpass\n"
	assert_eq(LintSourceRules.check_functions("a.gd", long).size(), 1)
	var inner: String = "class B:\n\tfunc a() -> void:\n" + "\t\tpass\n".repeat(40)
	assert_eq(LintSourceRules.check_functions("a.gd", inner).size(), 1)


func test_names() -> void:
	assert_eq(LintSourceRules.check_names("src/hit_resolver.gd", "class_name HitResolver extends Node"), [])
	assert_eq(LintSourceRules.check_names("src/HitResolver.gd", "").size(), 1)
	assert_eq(LintSourceRules.check_names("src/a.gd", "class_name hit_resolver").size(), 1)
	assert_eq(LintSourceRules.check_names("src/a.gd", "@abstract class_name bad extends Node").size(), 1)


func test_velocity_only_in_motor() -> void:
	for line: String in ["velocity = a", "\tbody.velocity.y += 1.0", "velocity*=2.0", "body.set(&\"velocity\", a)"]:
		assert_eq(LintSourceRules.check_access("src/a.gd", line).size(), 1, line)
		assert_eq(LintSourceRules.check_access("src/actors/player/motor.gd", line), [], line)
	for line: String in ["if velocity == a:", "body.linear_velocity = a", "# velocity = a", "var v := velocity",
			"print(\"velocity = 1\")", "if velocity.x >= 1.0:"]:
		assert_eq(LintSourceRules.check_access("src/a.gd", line), [], line)


func test_input_singleton() -> void:
	var read: String = "if Input.is_action_pressed(a):"
	assert_eq(LintSourceRules.check_access("src/camera/a.gd", read).size(), 1)
	assert_eq(LintSourceRules.check_access("src/ui/a.gd", read).size(), 1)
	assert_eq(LintSourceRules.check_access("src/actors/player/input/a.gd", read), [])
	assert_eq(LintSourceRules.check_access("src/debug/a.gd", read), [])
	assert_eq(LintSourceRules.check_access("src/camera/a.gd", "var x := PlayerInput.new()"), [])
	var mouse: String = "Input.mouse_mode = Input.MOUSE_MODE_CAPTURED"
	assert_eq(LintSourceRules.check_access("src/ui/a.gd", mouse), [])
	assert_eq(LintSourceRules.check_access("src/camera/a.gd", mouse).size(), 2)


func test_time_scale() -> void:
	assert_eq(LintSourceRules.check_access("src/combat/a.gd", "Engine.time_scale = 0.5").size(), 1)
	assert_eq(LintSourceRules.check_access("src/debug/a.gd", "Engine.time_scale = 0.5"), [])
	assert_eq(LintSourceRules.check_access("src/combat/a.gd", "return Engine.time_scale").size(), 1)
	assert_eq(LintSourceRules.check_access("src/core/combat_clock.gd", "return Engine.time_scale / 2.0"), [])
	assert_eq(LintSourceRules.check_access("src/core/combat_clock.gd", "Engine.time_scale *= 2.0").size(), 1)


func test_simulation_is_repeatable() -> void:
	for line: String in ["var a := randf()", "\tif randi_range(0, 3) == 1:", "randomize()", "attacks.shuffle()",
			"return attacks.pick_random()", "var r := RandomNumberGenerator.new()", "func _process(delta: float) -> void:"]:
		assert_eq(LintSimulationRules.check("src/combat/a.gd", line).size(), 1, line)
		assert_eq(LintSimulationRules.check("src/actors/enemies/levy.gd", line).size(), 1, line)
		for free: String in ["src/vfx/a.gd", "src/actors/player/input/a.gd", "src/actors/enemies/levy_visual.gd"]:
			assert_eq(LintSimulationRules.check(free, line), [], "%s in %s" % [line, free])
	for line: String in ["context.random.randf()", "# randf()", "func _physics_process(delta: float) -> void:",
			"reseed(1)", "random.randi_range(0, 2)", "func _process_hits() -> void:"]:
		assert_eq(LintSimulationRules.check("src/combat/a.gd", line), [], line)
	assert_eq(LintSimulationRules.check("src/combat/combat_context.gd", "var random := RandomNumberGenerator.new()"), [])


func test_autoloads() -> void:
	var settings := ConfigFile.new()
	settings.set_value("autoload", "Settings", "*res://a.gd")
	assert_eq(LintProjectRules.check_autoloads(settings), [])
	settings.set_value("autoload", "EventBus", "*res://b.gd")
	assert_eq(LintProjectRules.check_autoloads(settings).size(), 1)


func test_config_must_match_the_design_table() -> void:
	var document: String = FileAccess.get_file_as_string(LintProjectRules.DESIGN_DOCUMENT)
	var config := load(LintProjectRules.MOVEMENT_CONFIG).duplicate() as MovementConfig
	assert_eq(LintProjectRules.check_movement(document, config), [])
	config.run_speed = 6.6
	config.air_dashes = 2
	assert_eq(LintProjectRules.check_movement(document, config).size(), 2)
	assert_eq(LintProjectRules.check_movement("", config).size(), LintProjectRules.MOVEMENT_ROWS.size())
