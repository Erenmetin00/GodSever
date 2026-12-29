extends GutTest
## Base of the acceptance tests of Phase 3. Written from Combat Design and the interpretations of the plan. A test whose
## feature does not exist yet says so and stays pending; it never passes.

const PLAYER := &"player"
const O := HitResult.Outcome
const REACTIONS := HitData.Reaction
const RATES: Array[int] = [60, 120]
const SEVER := "res://src/actors/player/states/sever_state.gd"
const CHARGE := "res://src/actors/player/states/charge_state.gd"
const WEIGHT := "res://src/combat/defence/juggle_weight.gd"
const GUARD_VALUE := "res://src/combat/defence/guard_value_component.gd"
const SHIELDBEARER := "res://scenes/enemies/shieldbearer.tscn"
const LANCER := "res://scenes/enemies/lancer.tscn"
const ENCOUNTER := "res://src/world/encounter.gd"
const DEFIANCE := "res://src/combat/style/defiance.gd"
const SAVES := "res://src/core/save/save_store.gd"
const WEAPON_FOLDER := "res://data/weapons/greatsword/attack_gs_%s.tres"

var _measures: Array[DefenceMeasures] = []


func after_each() -> void:
	for measures: DefenceMeasures in _measures:
		assert_eq(measures.finish(), [] as Array[String])
	_measures.clear()
	await PlayerBench.set_tick_rate(get_tree(), 60)


func at_rate(rate: int) -> void:
	await PlayerBench.set_tick_rate(get_tree(), rate)


## False and pending if one of the files does not exist.
func needs(files: Array) -> bool:
	for file: String in files:
		if not ResourceLoader.exists(file):
			pending("needs %s, which does not exist yet" % file.trim_prefix("res://"))
			return false
	return true


## Player and one enemy with unlimited health. Freed after the test.
func arena(enemy: String, distance: float = 1.8) -> CombatBench:
	return await _opened().arena(enemy, distance)


## Player and a probe that attacks on command.
func duel(distance: float = 1.8) -> CombatBench:
	return await _opened().duel(distance)


func _opened() -> DefenceMeasures:
	var measures := DefenceMeasures.new(self, CombatKit.game())
	_measures.append(measures)
	return measures


static func ticks(frames: float) -> int:
	return roundi(frames * CombatClock.ticks_per_frame())


static func actor(bench: CombatBench, actor_name: String) -> CombatActor:
	return bench.get_node(NodePath(actor_name)) as CombatActor


static func attack_of(bench: CombatBench, slot: String) -> Array[Dictionary]:
	return bench.starts_of(PLAYER).filter(func(start: Dictionary) -> bool: return start.action == StringName("gs_" + slot))


## Lets own time of the player pass; hitstop does not count.
static func step_own_frames(bench: CombatBench, frames: float) -> void:
	var until: float = bench.local_time(PLAYER) + frames - 0.001
	bench.step_until(func() -> bool: return bench.local_time(PLAYER) >= until, ticks(frames) + 400)


## Makes a blast reach everyone within `radius_m`, however high. HitScanner looks for neighbours only as far as the
## weapon is long, so the capsule must be longer than its radius.
static func widen(action: ActionData, radius_m: float = 20.0) -> void:
	var grip := Vector3(0.0, 1.0, radius_m)
	action.path.grips = [grip, grip]
	action.path.length_m = radius_m * 2.0
	action.path.radius_m = radius_m
