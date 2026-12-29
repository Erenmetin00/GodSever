class_name DefenseTestBase extends GutTest
## Shared by the tests of DefenseComponent. Every timer is checked at 60 and 120 Hz and under slows.
## "Frame n" is the tick, or the group of ticks, that plays the n-th authored frame after an event.

const O := HitResult.Outcome
const D := DefenceState.Dodge
const R := HitData.Reaction
## Authored frames per tick: 60 Hz, 120 Hz, perfect dodge slow at 60 and 120 Hz, status slow, odd rate.
const STEPS: Array[float] = [1.0, 0.5, 0.3, 0.15, 0.4, 1.0 / 3.0]

var config: DefenseConfig = preload("res://data/combat/defense_config.tres")
var defense: DefenseComponent


func before_each() -> void:
	defense = DefenseComponent.new()
	defense.config = config
	defense.has_hit_immunity = true
	add_child_autofree(defense)


func _note(outcome: O) -> void:
	var result := HitResult.new()
	result.outcome = outcome
	defense.note_result(result)


func _advance(frames: int) -> void:
	for i: int in frames:
		defense.advance(1.0)


## Outcome of a plain hit against the current state.
func _outcome() -> O:
	var request := HitRequest.new()
	request.hit = HitData.new()
	return HitResolver.resolve(request, defense.snapshot(), config).outcome


## Ticks of length `step` whose state gives `outcome`, 1-based.
func _ticks_with(outcome: O, step: float, frames: float) -> Array[int]:
	var result: Array[int] = []
	for tick: int in range(1, roundi(frames / step) + 1):
		defense.advance(step)
		if _outcome() == outcome:
			result.append(tick)
	return result


## Ticks that end inside the authored frames first..last, computed without adding fractions up.
func _ticks_in(first: int, last: int, step: float) -> Array[int]:
	var result: Array[int] = []
	for tick: int in range(1, 1000):
		var time: float = tick * step
		if time > first - 1 + 0.0001 and time < last + 0.0001:
			result.append(tick)
	return result
