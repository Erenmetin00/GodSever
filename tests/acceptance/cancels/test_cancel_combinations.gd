extends GutTest
## Phase 3 acceptance, "all cancel combinations tested": every Greatsword action, frame, follow-up and contact at 60 and
## 120 Hz with the real player. run_tests.ps1 adds up the cells of all processes and fails if one is missing.

var _table: Dictionary[StringName, Dictionary] = WeaponBible.greatsword()
var _checked: int = 0
var _waiting: int = 0


func after_each() -> void:
	await PlayerBench.set_tick_rate(get_tree(), 60)


func after_all() -> void:
	print("COVERAGE cancels checked=%d waiting=%d of=%d" % [_checked, _waiting, CancelPlan.total_cells(_table)])


func test_action(case: Array = use_parameters(CancelPlan.own_part(WeaponBible.greatsword()))) -> void:
	await PlayerBench.set_tick_rate(get_tree(), case[1])
	var lab := CancelLab.new(self, CombatKit.game())
	if await lab.open():
		lab.check(case[0])
	_checked += lab.checked
	_waiting += lab.waiting
	var findings: Array[String] = lab.finish()
	if not findings.is_empty():
		fail_test("GS-%s, %d Hz, %d wrong, first:\n    %s" % [
			String(case[0]).to_upper(), case[1], findings.size(), "\n    ".join(findings.slice(0, 12))])
	elif lab.waiting > 0:
		pending("GS-%s, %d Hz: %d cells checked and correct, %d wait for the player and weapons of Phase 3" % [
			String(case[0]).to_upper(), case[1], lab.checked, lab.waiting])
	else:
		assert_gt(lab.checked, 0, "cells checked")
