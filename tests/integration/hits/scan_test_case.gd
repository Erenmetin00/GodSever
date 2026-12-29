class_name ScanTestCase extends GutTest
## An attacker at the origin facing -Z. The tests drive runner and scanner themselves, one call per tick.

var attacker: ScanTestActor
var events: Array[HitEvent]
## Elapsed frames at the end of the tick of each event.
var event_elapsed: Array[float]


func before_each() -> void:
	events = []
	event_elapsed = []
	attacker = await spawn(Vector3.ZERO, CombatActor.Team.PLAYER)


func spawn(at: Vector3, team: CombatActor.Team = CombatActor.Team.ENEMY, radius: float = 0.35,
		height: float = 1.85) -> ScanTestActor:
	var actor: ScanTestActor = ScanTestActor.create(team, radius, height)
	actor.position = at
	add_child_autofree(actor)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return actor


## Level sweep from right to left through straight ahead, `arc_deg` during the active frames only.
func sweep_action(startup: int = 12, active: int = 4, arc_deg: float = 160.0) -> ActionData:
	var action := ActionData.new()
	action.id = &"test_sweep"
	action.startup_frames = startup
	action.active_frames = active
	action.recovery_frames = 10
	action.hits = [hit_data(startup + 1, startup + active)]
	action.path = HitPathData.new()
	action.path.length_m = 2.4
	action.path.radius_m = 0.14
	for i: int in 5:
		var angle: float = deg_to_rad(arc_deg * (0.5 - i / 4.0))
		action.path.frames.append(startup + active * i / 4.0)
		action.path.grips.append(Vector3(0.0, 1.0, -0.3))
		action.path.directions.append(Vector3(sin(angle), 0.0, -cos(angle)))
	return action


func hit_data(first: int, last: int, group: int = 0) -> HitData:
	var hit := HitData.new()
	hit.first_frame = first
	hit.last_frame = last
	hit.group = group
	return hit


## One tick of `frames`. `mover` gets the elapsed frames and may move actors before the scan.
func play(action: ActionData, frames: float, mover: Callable = Callable()) -> void:
	attacker.runner.interrupt()
	attacker.runner.request(action)
	while not attacker.runner.is_complete():
		tick(frames, mover)


func tick(frames: float, mover: Callable = Callable()) -> void:
	var before: Transform3D = attacker.global_transform
	attacker.runner.advance(frames)
	if mover.is_valid():
		mover.call(attacker.runner.elapsed)
	var known: int = events.size()
	attacker.scanner.scan(attacker, attacker.runner.action, attacker.runner.previous_elapsed,
			attacker.runner.elapsed, before, attacker.global_transform, events)
	for i: int in range(known, events.size()):
		event_elapsed.append(attacker.runner.elapsed)


func defenders() -> Array[CombatActor]:
	var result: Array[CombatActor] = []
	for event: HitEvent in events:
		result.append(event.defender)
	return result
