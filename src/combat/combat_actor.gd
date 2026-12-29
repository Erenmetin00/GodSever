@abstract class_name CombatActor extends CharacterBody3D
## Anything that fights. Holds the components and the steps CombatDirector calls in order.
## Without a director the actor runs its own steps, so movement works in scenes without combat.

signal hit_received(event: HitEvent)
signal hit_dealt(event: HitEvent)
signal died

enum Team { PLAYER, ENEMY }

## Collision layer of the hurtbox Area3D; the area's owner is the actor.
const HURTBOX_LAYER: int = 1 << 3

@export var team: Team = Team.ENEMY
@export var body_radius_m: float = 0.35
## Share of an overlap this actor gives way, relative to the other one. 0 = never moves.
@export var push_weight: float = 1.0

var clock: CombatClock
var motor: Motor
var runner: ActionRunner
var scanner: HitScanner
var defense: DefenseComponent
var health: HealthComponent
## Only regular enemies.
var poise: PoiseComponent
var context: CombatContext
## Authored frames that pass for this actor in the current tick, 0 in hitstop.
var local_frames: float = 0.0

var _pose_before: Transform3D


func _ready() -> void:
	clock = $CombatClock
	motor = $Motor
	runner = $ActionRunner
	scanner = $HitScanner
	defense = $DefenseComponent
	health = $HealthComponent
	poise = get_node_or_null("PoiseComponent") as PoiseComponent
	runner.action_started.connect(_on_action_started)


func _physics_process(_delta: float) -> void:
	if context == null:
		tick_clock()
		decide()
		move()


## Step 1.
func tick_clock() -> void:
	local_frames = clock.advance()
	_pose_before = global_transform


## Steps 2 and 3: read intent or think, change state, request actions. Must not move the body.
@abstract func decide() -> void


## Step 4: advance the action and move the body. Must do nothing while local_frames is 0.
@abstract func move() -> void


## Step 5.
func collect_hits(events: Array[HitEvent]) -> void:
	if local_frames > 0.0 and runner.is_running():
		scanner.scan(self, runner.action, runner.previous_elapsed, runner.elapsed, _pose_before, global_transform, events)


## What the resolver sees of this actor for one attack. Overridden where the direction matters (shields).
func defence_against(_event: HitEvent) -> DefenceState:
	var state: DefenceState = defense.snapshot()
	state.is_broken = is_broken()
	return state


## Takes 25% more damage and may be severed (Combat Design 8 and 9).
func is_broken() -> bool:
	return false


func can_be_severed() -> bool:
	return is_broken() and not is_dead()


## Someone severs this actor: it stands still and cannot be hurt until end_sever().
func begin_sever(_by: CombatActor) -> void:
	pass


## Asked by the attacker after begin_sever() and in every tick; false = not taken, released or gone.
func is_severed_by(_by: CombatActor) -> bool:
	return false


## `is_completed` false = the attacker was stopped, the victim goes on.
func end_sever(_by: CombatActor, _is_completed: bool) -> void:
	pass


## Multipliers of the attack side. Overridden where riposte, charge or weapon level exist.
func fill_request(_request: HitRequest) -> void:
	pass


## Step 7, attacking side.
func on_hit_dealt(event: HitEvent) -> void:
	if event.result.is_contact():
		runner.mark_connected()
	hit_dealt.emit(event)


## Step 7, defending side.
func on_hit_received(event: HitEvent) -> void:
	defense.note_result(event.result)
	health.take(event.result.damage)
	_let_poise_answer(event.result)
	if health.is_depleted():
		runner.interrupt()
		_die(event)
		died.emit()
	elif event.result.reaction != HitData.Reaction.NONE:
		runner.interrupt()
		_react(event)
	hit_received.emit(event)


## Poise only matters where a reaction is still possible; armour has already answered the others.
func _let_poise_answer(result: HitResult) -> void:
	if poise == null or result.outcome != HitResult.Outcome.HIT or result.reaction == HitData.Reaction.NONE:
		return
	if not poise.take(result.stagger):
		result.reaction = HitData.Reaction.NONE
		result.reaction_frames = 0.0


func is_dead() -> bool:
	return health != null and health.is_depleted()


## Whether bodies push each other apart right now. Dashes pass through.
func is_solid() -> bool:
	return not is_dead()


## The running action is already interrupted.
@abstract func _react(event: HitEvent) -> void


@abstract func _die(event: HitEvent) -> void


func _on_action_started(action: ActionData) -> void:
	scanner.begin(action)
	if context != null:
		context.action_started.emit(self, action)
