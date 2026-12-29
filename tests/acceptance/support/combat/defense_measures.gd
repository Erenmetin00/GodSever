class_name DefenseMeasures extends RefCounted
## Drives a DefenseComponent like an actor does: begin and end calls, advance(), then hits read snapshot().
## The frames are judged by the reference resolver, so only what a hit would do counts, not how it is stored.

const OUTCOME := HitResult.Outcome

var component: DefenseComponent
var config: DefenseConfig
## Ticks per authored frame.
var ticks: int


static func create(subject: DefenseComponent, data: DefenseConfig, ticks_per_frame: int) -> DefenseMeasures:
	var result := DefenseMeasures.new()
	result.component = subject
	result.config = data
	result.ticks = ticks_per_frame
	subject.config = data
	# Fairness rule 4 protects Kael only, so the component has it switched off by default.
	subject.has_hit_immunity = true
	subject.reset()
	return result


func play(frames: int) -> void:
	for _i: int in frames * ticks:
		component.advance(1.0 / ticks)


## What a normal hit would do on each of the next frames. A frame whose ticks disagree is IGNORED + 100.
func outcomes(frames: int) -> Array[int]:
	var result: Array[int] = []
	for _frame: int in frames:
		var seen: int = -1
		for _tick: int in ticks:
			component.advance(1.0 / ticks)
			var now: int = ReferenceResolver.resolve(
				DefenceMatrix.request(HitData.AttackClass.NORMAL), component.snapshot(), config).outcome
			seen = now if seen in [-1, now] else 100
		result.append(seen)
	return result


## [[outcome, count], ...] -> flat list, so that expectations read like the design table.
static func spans(parts: Array[Array]) -> Array[int]:
	var result: Array[int] = []
	for part: Array in parts:
		for _i: int in part[1] as int:
			result.append(part[0])
	return result


func note(outcome: HitResult.Outcome) -> void:
	var result := HitResult.new()
	result.outcome = outcome
	result.damage = 10.0 if outcome == OUTCOME.HIT else 0.0
	component.note_result(result)


## Guard pressed, held for `held` frames, released, and pressed again `pause` frames later: is the window short?
func second_guard_is_narrow(held: int, pause: int) -> bool:
	component.begin_guard()
	play(held)
	component.end_guard()
	play(pause)
	component.begin_guard()
	var seen: Array[int] = outcomes(12)
	return seen[5] != OUTCOME.PERFECT_PARRY


## Number of frames after a hit in which has_riposte() answers yes. An actor asks before it calls advance().
func riposte_frames() -> float:
	var count: int = 0
	while component.has_riposte() and count < 1000:
		count += 1
		component.advance(1.0 / ticks)
	return float(count) / ticks
