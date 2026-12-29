extends GutTest
## End to end: intent, action, scanner, resolver and reaction in one arena. Subclasses choose the kit.

const RATES: Array[int] = [60, 120]
const CLASSES := HitData.AttackClass
const REACTIONS := HitData.Reaction


func kit() -> CombatKit:
	return CombatKit.game()


func offence() -> OffenceMeasures:
	return OffenceMeasures.new(self, kit())


func defence() -> DefenceMeasures:
	return DefenceMeasures.new(self, kit())


func clash() -> ClashMeasures:
	return ClashMeasures.new(self, kit())


func expect_correct(findings: Array[String]) -> void:
	assert_eq(findings.size(), 0, "%d Hz, %d wrong, first: %s" % [
		Engine.physics_ticks_per_second, findings.size(), "\n    ".join(findings.slice(0, 8))])


func at_rate(rate: int) -> void:
	await PlayerBench.set_tick_rate(get_tree(), rate)


func after_each() -> void:
	await at_rate(60)


func test_numbers_of_the_weapon() -> void:
	var parts: CombatKit = kit()
	var weapon: WeaponData = parts.weapon()
	expect_correct(parts.problems if weapon == null else WeaponBible.compare(weapon))


func test_light_string(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	expect_correct(await offence().light_string())


func test_single_attacks(slot: StringName = use_parameters([&"h", &"bh", &"dl"])) -> void:
	expect_correct(await offence().single_attack(slot))


func test_no_press_is_lost_in_hitstop(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	expect_correct(await offence().presses_in_hitstop(rate, 30))


func test_riposte(slot: StringName = use_parameters([&"l1", &"h", &"bh"])) -> void:
	expect_correct(await offence().riposte(slot))


## The design promises the pursuit, not its exact rhythm, so one of several natural rhythms must work.
func test_launcher_and_air_pursuit() -> void:
	var seen: Array[String] = []
	for delay: int in [2, 6, 10, 14]:
		var measures: OffenceMeasures = offence()
		var actions: Array[StringName] = await measures.pursuit(delay)
		var problems: Array[String] = measures.finish()
		if actions == [&"gs_bh", &"gs_al1", &"gs_al2", &"gs_al3"] and problems.is_empty():
			gut.p("pursuit works with the first light %df after the jump" % delay)
			pass_test("connected")
			return
		seen.append("%df: %s %s" % [delay, actions, problems])
	fail_test("no rhythm connects: " + "\n    ".join(seen))


## Weapon Bible 1.2 and 10.2. Own time leaves hitstop out, as the formula there does; real time is what players see.
func test_string_dps_on_the_dummy() -> void:
	var measures: OffenceMeasures = offence()
	var dps: Dictionary = await measures.string_dps(4)
	expect_correct(measures.finish())
	if dps.is_empty():
		return
	gut.p("string DPS: own time %.2f, real time %.2f" % [dps.own, dps.real])
	assert_almost_eq(dps.damage as float, 1000.0, 0.01, "four strings of 250")
	# K-18: 250 Power in (22-1) + (21-1) + (24-1) + 56 = 120 frames, the same counting as in the document.
	assert_almost_eq(dps.own as float, 125.0, 0.01, "without hitstop")
	assert_between(dps.real as float, 100.0, 125.001, "with hitstop")


func test_dash_windows(air: bool = use_parameters([false, true])) -> void:
	expect_correct(await defence().dash_windows(air))
	await at_rate(120)
	expect_correct(await defence().dash_windows(air))


func test_guard_windows(attack: HitData.AttackClass = use_parameters(
		[CLASSES.NORMAL, CLASSES.CRUSHING, CLASSES.UNPARRYABLE, CLASSES.CLASH])) -> void:
	expect_correct(await defence().guard_windows(attack))
	await at_rate(120)
	expect_correct(await defence().guard_windows(attack))


func test_rewards(rate: int = use_parameters(RATES)) -> void:
	await at_rate(rate)
	expect_correct(await defence().rewards())


func test_stun_lengths(row: Array = use_parameters([
		[REACTIONS.FLINCH, 14.0], [REACTIONS.STUMBLE, 24.0], [REACTIONS.KNOCKDOWN, 40.0], [REACTIONS.GUARD_BREAK, 40.0]])) -> void:
	expect_correct(await defence().stun(row[0], row[1]))


func test_guard_release(after_parry: bool = use_parameters([false, true])) -> void:
	expect_correct(await defence().guard_release(after_parry))


func test_third_dash() -> void:
	expect_correct(await defence().third_dash(0, false))
	expect_correct(await defence().third_dash(25, false))
	expect_correct(await defence().third_dash(0, true))


## Boss Bible 12.
func test_levy_numbers() -> void:
	var measures: DefenceMeasures = defence()
	var bench: CombatBench = await measures.arena("levy", 6.0, false)
	if bench != null:
		var levy := bench.get_node("levy") as CombatActor
		measures.expect(levy.health.maximum, 180.0, "health")
		measures.expect(levy.poise.maximum if levy.poise != null else 0.0, 10.0, "poise")
	expect_correct(measures.finish())


func test_windows_against_real_enemies(scene: String = use_parameters(["levy", "sparring_dummy"])) -> void:
	expect_correct(await defence().real_enemy(scene))


func test_trades_hurt_both() -> void:
	for swapped: bool in [false, true]:
		expect_correct(await clash().trade(30.0, swapped))
		expect_correct(await clash().trade(500.0, swapped))


func test_no_tunnelling() -> void:
	for speed: float in [1.0, 5.0]:
		expect_correct(await clash().arc(speed))
		expect_correct(await clash().weapon_actions(speed))
