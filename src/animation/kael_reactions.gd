class_name KaelReactions extends RefCounted
## What happens to Kael and is over after a while: dashes, parry and hit reactions as clips for the whole body, and the
## additive flinch. Listens to the player and remembers; KaelView shows it.

## Clip with a fixed length, empty if none.
var clip: StringName
## The clip shown now has to begin again, even if it is the same one.
var must_restart: bool = false
var flinch_clip: StringName = KaelClips.FLINCH_FRONT

var _config: KaelViewConfig
var _clips: AnimationPlayer
var _player: Player
var _frames: float = 0.0
## The states `clip` may be seen in.
var _states: Array[StringName] = []
var _is_tech_roll: bool = false
var _flinch_time := ClipTimer.new()
var _flinch_strength: float = 0.0


static func create(player: Player, clips: AnimationPlayer, config: KaelViewConfig) -> KaelReactions:
	var reactions := KaelReactions.new()
	reactions._player = player
	reactions._clips = clips
	reactions._config = config
	return reactions


## The player's runner must exist.
func listen() -> void:
	_player.runner.action_started.connect(_on_action_started)
	_player.guard_started.connect(_ask_restart)
	_player.dash_started.connect(_on_dash_started)
	_player.tech_rolled.connect(_on_tech_rolled)
	_player.hit_received.connect(_on_hit_received)


func reset() -> void:
	clip = &""
	_flinch_strength = 0.0


## Ends the clip or goes on to the next one. `elapsed` = frames it has been shown.
func expire(elapsed: float) -> void:
	if clip == &"" or must_restart:
		return
	var get_up: float = _frames_of(KaelClips.GET_UP)
	if _player.current_state() not in _states:
		clip = &""
	elif clip == KaelClips.KNOCKDOWN and elapsed >= _frames - get_up:
		_start(KaelClips.GET_UP, get_up, _states)
	elif elapsed >= _frames or (clip == KaelClips.PARRY and _player.motor.horizontal().length() > _config.still_speed):
		clip = &""


func advance(local_frames: float) -> void:
	_flinch_time.advance(local_frames)


func flinch_frame(fraction: float) -> float:
	return _flinch_time.shown(fraction)


## 0 as soon as the flinch is over.
func flinch_amount(fraction: float) -> float:
	if flinch_frame(fraction) >= _config.flinch_frames:
		_flinch_strength = 0.0
	return _flinch_strength


func _start(wanted: StringName, frames: float, states: Array[StringName]) -> void:
	clip = wanted
	_frames = frames
	_states = states
	must_restart = true


func _frames_of(name: StringName) -> float:
	return _clips.get_animation(name).length * CombatClock.FRAMES_PER_SECOND


func _ask_restart() -> void:
	must_restart = true


func _on_action_started(_action: ActionData) -> void:
	must_restart = true


func _on_tech_rolled() -> void:
	_is_tech_roll = true


func _on_dash_started(is_air_dash: bool) -> void:
	var wanted: StringName = KaelClips.AIR_DASH if is_air_dash else KaelClips.DASH
	if _is_tech_roll:
		wanted = KaelClips.TECH_ROLL
	_is_tech_roll = false
	_start(wanted, _frames_of(wanted), [Player.STATE_DASH])


func _on_hit_received(event: HitEvent) -> void:
	var result: HitResult = event.result
	if not result.is_contact() or _player.is_dead():
		return
	if result.outcome == HitResult.Outcome.PERFECT_PARRY:
		_start(KaelClips.PARRY, _frames_of(KaelClips.PARRY), [Player.STATE_GUARD, Player.STATE_GROUNDED])
		return
	var from := Vector3.FORWARD
	if is_instance_valid(event.attacker) and event.attacker.is_inside_tree():
		from = _player.global_transform.affine_inverse() * event.attacker.global_position
	var wanted: StringName = KaelClips.reaction(result.reaction, from)
	if wanted != &"" and _player.current_reaction() == result.reaction:
		_start(wanted, result.reaction_frames, [Player.STATE_REACTION])
		return
	flinch_clip = KaelClips.flinch(from)
	_flinch_time.restart()
	_flinch_strength = 1.0 if result.reaction != HitData.Reaction.NONE else _config.jolt_strength
