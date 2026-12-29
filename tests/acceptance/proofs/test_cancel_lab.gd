extends GutTest
## Proves the cancel combinations test: correct stand-ins for unbuilt actions pass, planted mistakes are found.

const Mistakes := preload("res://tests/acceptance/combat/test_cancel_matrix.gd")


func after_each() -> void:
	await PlayerBench.set_tick_rate(get_tree(), 60)


func lab(slot: StringName, rate: int = 60, runner: GDScript = null) -> CancelLab:
	await PlayerBench.set_tick_rate(get_tree(), rate)
	var result := CancelLab.new(self, CombatKit.game())
	result.weapon = ReferenceWeapon.completed(result.kit.weapon())
	if runner != null:
		result.spoil_player = func(player: CombatActor) -> void: player.get_node(^"ActionRunner").set_script(runner)
	if await result.open():
		result.check(slot)
	return result


func test_actions_from_the_table_pass(slot: StringName = use_parameters([&"pl", &"th", &"wa", &"sw"])) -> void:
	var measured: CancelLab = await lab(slot)
	assert_gt(measured.checked, 500, "cells")
	var findings: Array[String] = measured.finish()
	assert_eq(findings, [] as Array[String])


func test_a_frame_too_early_is_caught() -> void:
	assert_gt((await lab(&"l1", 60, Mistakes.EarlyRunner)).finish().size(), 0)


func test_jump_out_of_a_whiff_is_caught() -> void:
	var findings: Array[String] = (await lab(&"h", 60, Mistakes.MashingRunner)).finish()
	assert_gt(findings.size(), 0)
	for finding: String in findings:
		assert_string_contains(finding, "whiff, JUMP")


func test_half_a_frame_is_caught_at_120_hz() -> void:
	assert_eq((await lab(&"l1", 60, Mistakes.HalfFrameRunner)).finish().size(), 0, "correct at 60 Hz")
	assert_gt((await lab(&"l1", 120, Mistakes.HalfFrameRunner)).finish().size(), 0, "wrong at 120 Hz")


func test_open_finisher_is_caught() -> void:
	assert_gt((await lab(&"l4", 60, Mistakes.OpenFinisherRunner)).finish().size(), 0)


## A weapon whose second light has no pause branch, or a player who ignores it.
func test_unbuilt_answers_wait_instead_of_passing() -> void:
	var measured := CancelLab.new(self, CombatKit.game())
	var weapon: WeaponData = measured.kit.weapon()
	measured.weapon = WeaponData.new()
	measured.weapon.actions = weapon.actions.duplicate()
	measured.weapon.actions.erase(&"h")
	if await measured.open():
		measured.check(&"l1")
		measured.check(&"h")
	assert_has(measured.unbuilt, CancelRules.Kind.HEAVY)
	assert_gt(measured.waiting, CancelRules.new(&"h", measured.table).cell_count())
	assert_eq(measured.finish(), [] as Array[String])


func test_parts_share_every_case_once() -> void:
	var table: Dictionary[StringName, Dictionary] = WeaponBible.greatsword()
	assert_eq(table.size(), 16, "actions in the Weapon Bible")
	for count: int in [1, 4, 5]:
		var all: Array = []
		for part: Array in CancelPlan.parts(table, count):
			all.append_array(part)
		assert_eq(all.size(), 34)
		for slot: StringName in CancelPlan.slots(table):
			for rate: int in CancelPlan.RATES:
				assert_eq(all.count([slot, rate]), 1)
