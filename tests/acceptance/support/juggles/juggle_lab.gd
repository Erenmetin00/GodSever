class_name JuggleLab extends FightMeasures
## Plays moves against one enemy with unlimited health: the real player, the real enemy, real presses in the real order.
##
## A move is an input that is pressed until something starts; the next one follows on the first legal frame. Slower
## rhythms are built with WAIT. After an attack a move first waits for its contact, because leaving it earlier would be a
## feint and no combo. The enemy is locked and the stick points at it while it is out of reach.

const LIGHT := "L"
const HEAVY := "H"
const TOWARD := "T"
const LAUNCHER := "B"
const JUMP := "J"
const DASH := "D"
const ART := "A"
const CHARGE_1 := "1"
const CHARGE_2 := "2"
const WAIT := "."
const WAIT_FRAMES: int = 8
## A move that cannot start within this time is no part of a combo.
const PATIENCE_FRAMES: int = 75
## Held a little longer than the levels ask for (Combat Design 6), so that a tick more or less never decides.
const HOLDS: Dictionary[String, int] = {CHARGE_1: 26, CHARGE_2: 50}
const NEAR_M: float = 1.3
const START_M: float = 1.7
const WALL_M: float = 2.6
## Neither standing nor about to act (I-27): in the air, on the ground, or getting up.
const DOWN: Array[StringName] = [&"launched", &"knockdown", &"get_up"]
const REACTING: StringName = &"reaction"

var enemy_name: String = "levy"
var has_wall: bool = false
## Replaces the script of the enemy, for proofs with and without juggle weight.
var enemy_script: GDScript
var player: CombatActor
var enemy: CombatActor
var moves: Array[String] = []

## Real frames since the enemy went down without having stood again, and the longest such time of the current line.
var down_frames: float = 0.0
## The same without one free moment: down or reacting.
var bound_frames: float = 0.0
var hits: int = 0
var has_stood_up: bool = false
var has_come_free: bool = false

var _bench: CombatBench
var _started: int = 0
var _contacts_of_action: int = 0


func open() -> bool:
	_bench = CombatBench.create(parent, kit)
	_benches.append(_bench)
	if not _bench.add_player():
		return false
	player = _bench.player
	enemy = kit.enemy(enemy_name)
	if enemy == null:
		return false
	if enemy_script != null:
		_change_script(enemy, enemy_script)
	_bench.add(enemy, &"enemy", Vector3(0.0, 0.0, -START_M))
	if has_wall:
		_add_wall()
	_bench.source.lock_target = enemy
	FightScenario.remove_visuals(_bench)
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	_bench.make_durable(enemy)
	_bench.make_durable(player)
	_listen()
	moves = _built_moves()
	_bench.step(ticks(4))
	return true


func bench() -> CombatBench:
	return _bench


func save() -> Array:
	var roots: Array[Object] = [_bench.source, player, enemy, _bench.director.context]
	return [WorldState.of(roots), down_frames, bound_frames, hits, has_stood_up, has_come_free, _contacts_of_action]


func load_state(saved: Array) -> void:
	(saved[0] as WorldState).restore()
	down_frames = saved[1]
	bound_frames = saved[2]
	hits = saved[3]
	has_stood_up = saved[4]
	has_come_free = saved[5]
	_contacts_of_action = saved[6]
	for collider: CollisionObject3D in _bench._colliders:
		if is_instance_valid(collider) and collider.is_inside_tree():
			collider.force_update_transform()


## False if the move cannot be made here.
func play(move: String) -> bool:
	if move == WAIT:
		for _i: int in ticks(WAIT_FRAMES):
			_tick()
		return true
	_let_swing_land()
	return _charge(move) if HOLDS.has(move) else _press(move)


## Coarse description of the moment. Two lines that meet in the same one are followed only once.
func key(saved: Array) -> String:
	var way: Vector3 = enemy.global_position - player.global_position
	var state := saved[0] as WorldState
	return "|".join([
		player.call(&"current_state"), player.runner.action.id if player.runner.is_running() else &"",
		roundi(player.runner.elapsed / 2.0), player.runner.has_connected(), roundi(player.global_position.y * 5.0),
		roundi(player.velocity.y / 2.0), state.values_of("air_budget.gd"),
		enemy.call(&"current_state"), roundi(float(enemy.call(&"state_frames")) / 3.0),
		roundi(enemy.global_position.y * 5.0), roundi(enemy.velocity.y / 2.0), state.values_of("juggle_weight.gd"),
		enemy.get(&"reference_weight"),
		roundi(Vector2(way.x, way.z).length() * 5.0), player.motor.grounded, enemy.motor.grounded,
		_wall_distance(),
	])


func is_down() -> bool:
	return enemy.call(&"current_state") in DOWN


func is_bound() -> bool:
	return is_down() or enemy.call(&"current_state") == REACTING


func _tick() -> void:
	var way: Vector3 = enemy.global_position - player.global_position
	way.y = 0.0
	_bench.source.move_world = way.normalized() if way.length() > NEAR_M else Vector3.ZERO
	_bench.step()
	_bench.source.recording.clear()
	var frames: float = CombatClock.frames_per_tick()
	# Judged after the tick. An enemy that is launched again in the very tick in which it stands has not stood for anyone
	# who watches, and has not had a moment to act.
	if is_down():
		down_frames += frames
	elif down_frames > 0.0:
		has_stood_up = true
	if is_bound():
		bound_frames += frames
	elif bound_frames > 0.0:
		has_come_free = true


func _press(move: String) -> bool:
	var press: Array = {
		LIGHT: [InputActions.LIGHT, 0], HEAVY: [InputActions.HEAVY, 0],
		TOWARD: [InputActions.HEAVY, BufferedInput.Direction.TOWARD],
		LAUNCHER: [InputActions.HEAVY, BufferedInput.Direction.BACK], JUMP: [InputActions.JUMP, 0],
		DASH: [InputActions.DASH, 0], ART: [InputActions.WEAPON_ART, 0],
	}[move]
	var before: int = _started
	for _i: int in ticks(PATIENCE_FRAMES):
		_bench.source.tap(press[0], press[1])
		_tick()
		if _started > before:
			return true
	return false


func _charge(move: String) -> bool:
	if not player.motor.grounded:
		return false
	var before: int = _started
	_bench.source.hold(InputActions.HEAVY)
	for i: int in ticks(PATIENCE_FRAMES):
		_tick()
		if _started > before:
			break
	for _i: int in ticks(HOLDS[move]):
		_tick()
	_bench.source.release(InputActions.HEAVY)
	_tick()
	_tick()
	return player.runner.is_running() and player.runner.action.id == &"gs_hc"


func _let_swing_land() -> void:
	for _i: int in ticks(PATIENCE_FRAMES):
		if not player.runner.is_running() or _contacts_of_action > 0 or player.runner.phase() == ActionRunner.Phase.RECOVERY:
			return
		_tick()


## Moves of actions that do not exist yet would only repeat others.
func _built_moves() -> Array[String]:
	var result: Array[String] = [LIGHT, HEAVY, LAUNCHER, JUMP, DASH, WAIT]
	var weapon := player.get(&"weapon") as WeaponData
	for row: Array in [[TOWARD, &"th"], [ART, &"wa"], [CHARGE_1, &"hc"], [CHARGE_2, &"hc"]]:
		if weapon != null and weapon.slot(row[1]) != null:
			result.append(row[0])
	return result


func _listen() -> void:
	player.connect(&"dash_started", func(_air: bool) -> void: _started += 1)
	player.connect(&"jumped", func(_air: bool) -> void: _started += 1)
	_bench.director.context.action_started.connect(func(actor: CombatActor, _action: ActionData) -> void:
		if actor == player:
			_started += 1
			_contacts_of_action = 0)
	_bench.director.context.hit_resolved.connect(func(event: HitEvent) -> void:
		if event.attacker == player and event.result.is_contact():
			_contacts_of_action += 1
			hits += 1)


## set_script() forgets the exported values, which the scene has already filled in.
static func _change_script(actor: CombatActor, script: GDScript) -> void:
	var kept: Dictionary[StringName, Variant] = {}
	for property: Dictionary in actor.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE:
			kept[property.name] = actor.get(property.name)
	actor.set_script(script)
	for property: StringName in kept:
		actor.set(property, kept[property])


func _add_wall() -> void:
	var wall: StaticBody3D = PlayerBench._make_floor(Vector3(20.0, 20.0, 1.0))
	wall.position = Vector3(0.0, 10.0, -START_M - WALL_M)
	_bench.add_child(wall)


func _wall_distance() -> int:
	return roundi((enemy.global_position.z + START_M + WALL_M) * 2.0) if has_wall else 0
