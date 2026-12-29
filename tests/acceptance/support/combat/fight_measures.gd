@abstract class_name FightMeasures extends RefCounted
## Base of the end-to-end measurements. Every measurement returns what differs from the design, empty = correct.
## So the same code judges the real game and proves with planted mistakes that it would notice them.

const O := HitResult.Outcome
## Long enough to find the ground, short enough that no enemy has done anything yet.
const SETTLE_FRAMES: int = 10
const PLAYER := &"player"

var parent: Node
var kit: CombatKit
var findings: Array[String] = []

var _benches: Array[CombatBench] = []


func _init(test: Node, parts: CombatKit) -> void:
	parent = test
	kit = parts


## Arena with a player and one enemy scene, after settling. Null and a finding if something is missing.
func arena(enemy: String = "", distance: float = 1.8, durable: bool = true) -> CombatBench:
	var bench: CombatBench = _new_bench()
	var is_complete: bool = bench.add_player()
	if enemy != "" and is_complete:
		is_complete = bench.add_enemy(enemy, distance) != null
	return await _settled(bench, is_complete, durable)


## Arena with a player and a probe in front of him.
func duel(distance: float = 1.8) -> CombatBench:
	var bench: CombatBench = _new_bench()
	var is_complete: bool = bench.add_player()
	bench.add(kit.probe(), &"probe", Vector3(0.0, 0.0, -distance))
	return await _settled(bench, is_complete, true)


func finish() -> Array[String]:
	for bench: CombatBench in _benches:
		bench.free()
	_benches.clear()
	for problem: String in kit.problems:
		if problem not in findings:
			findings.append(problem)
	return findings


func drop(bench: CombatBench) -> void:
	_benches.erase(bench)
	bench.free()


func expect(actual: Variant, expected: Variant, what: String) -> bool:
	var same: bool = is_equal_approx(actual, expected) if actual is float and expected is float else actual == expected
	if not same:
		findings.append("%s: %s, expected %s" % [what, actual, expected])
	return same


static func ticks(frames: int) -> int:
	return frames * roundi(CombatClock.ticks_per_frame())


static func names(outcomes: Array[int]) -> Array[String]:
	var result: Array[String] = []
	for outcome: int in outcomes:
		result.append(DefenceMatrix.outcome_name(outcome as HitResult.Outcome) if outcome >= 0 else "no contact")
	return result


## Lets the probe strike so that the contact falls into the tick with index `at_tick`.
static func strike_at(bench: CombatBench, at_tick: int, action: ActionData, attacker: StringName = &"probe") -> void:
	var probe := bench.get_node(NodePath(attacker)) as ProbeActor
	bench.step(at_tick - ticks(action.startup_frames) - bench.tick)
	probe.attack(action)


func _new_bench() -> CombatBench:
	var bench: CombatBench = CombatBench.create(parent, kit)
	_benches.append(bench)
	return bench


func _settled(bench: CombatBench, is_complete: bool, durable: bool) -> CombatBench:
	if not is_complete or not kit.problems.is_empty():
		return null
	# New bodies are known to the physics server from the next step on; benches need a running physics frame.
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	if durable:
		for actor: CombatActor in bench.director.context.actors:
			bench.make_durable(actor)
	bench.step(ticks(SETTLE_FRAMES))
	return bench
