class_name PlayerStates extends RefCounted
## Kael's state machine: owns the states and changes between them. Player decides when.

var current: PlayerState
var airborne: AirborneState
var dash: DashState
var attack: AttackState
var guard: GuardState
var reaction: ReactionState
var sever: SeverState

var _player: Player
var _by_id: Dictionary[StringName, PlayerState] = {}


func _init(player: Player) -> void:
	_player = player
	airborne = AirborneState.new(player)
	dash = DashState.new(player)
	attack = AttackState.new(player)
	guard = GuardState.new(player)
	reaction = ReactionState.new(player)
	sever = SeverState.new(player)
	var grounded := GroundedState.new(player)
	for state: PlayerState in [
		grounded, airborne, dash, attack, guard, reaction, sever, ChargeState.new(player), DeadState.new(player),
	] as Array[PlayerState]:
		_by_id[state.id()] = state
	current = grounded


## `restart` also enters a state again that is already running.
func change(next: StringName, intent: PlayerIntent, restart: bool = false) -> void:
	var previous: StringName = current.id()
	if previous == next and not restart:
		return
	current.exit(intent)
	current = _by_id[next]
	current.enter(intent)
	if previous != next:
		_player.state_changed.emit(previous, next)
	if previous == Player.STATE_DASH:
		_player.dash_ended.emit()
	if next == Player.STATE_DASH:
		_player.dash_started.emit(dash.is_air_dash)
