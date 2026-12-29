class_name KaelView extends Node3D
## Kael's animated body. Root of scenes/characters/kael.tscn, placed below `Visual` of a Player.
##
## Reads only. Every tick it asks the player what he does and picks a clip; every rendered frame it shows the moment
## between the last two ticks. Attack clips are set to the frame of the ActionRunner instead of being played, so a
## Riposte or a released charge begins later in the clip and nothing can drift. The tree has no clock of its own.

## After CombatDirector, so that the choice belongs to the same tick as the player's state.
const UPDATE_PRIORITY: int = 100
## Before WeaponView, which reads the place of the weapon from the clips between attacks.
const PROCESS_PRIORITY: int = -10
const SOCKET := &"weapon_r"

const SLOT_SEEK := &"parameters/slot_seek/seek_request"
const SLOT_AMOUNT := &"parameters/use_slot/blend_amount"
const FLINCH_SEEK := &"parameters/flinch_seek/seek_request"
const FLINCH_AMOUNT := &"parameters/flinch/add_amount"
const SPEED := &"parameters/loco/move/blend_position"
const PLAYBACK := &"parameters/loco/playback"

@export var config: KaelViewConfig
@export var tree: AnimationTree
@export var clips: AnimationPlayer
@export var model: Node3D

## Counts every cut to another clip. WeaponView starts a blend of its own when it changes.
var cuts: int = 0
var cut_frames: float = 0.0
## Frames that passed for Kael since the last rendered frame.
var shown_step: float = 0.0

var _player: Player
var _skeleton: Skeleton3D
## Place of the model in this scene; it holds the half turn from +Z to -Z.
var _model_rest: Transform3D
var _socket: int
var _inertia: PoseInertia
var _hands: HandGrip
var _weapon: WeaponView
var _slot_node: AnimationNodeAnimation
var _flinch_node: AnimationNodeAnimation
var _playback: AnimationNodeStateMachinePlayback
## Clip that covers the locomotion, empty if none.
var _slot: StringName
var _slot_is_action: bool = false
var _slot_time := ClipTimer.new()
var _shown_frame: float = 0.0
var _reactions: KaelReactions
var _life := ClipTimer.new()
var _shown_life: float = 0.0
var _loco: StringName = KaelLocomotion.MOVE
## State the tree showed last; it changes later than _loco, and from LAND by itself.
var _drawn_loco: StringName = KaelLocomotion.MOVE
var _speed: float = 0.0
var _has_landed: bool = false


func _ready() -> void:
	process_physics_priority = UPDATE_PRIORITY
	process_priority = PROCESS_PRIORITY
	_player = _find_player()
	_model_rest = model.transform
	# The engine draws a skinned mesh where its last tick left it, not between two ticks. In a jump the hands were
	# 15 cm away from the weapon. So the model is placed by hand in every rendered frame, like the weapon.
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skeleton = find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_socket = _skeleton.find_bone(SOCKET)
	# Not made earlier: a Kael that never enters the tree would leave them behind.
	_inertia = PoseInertia.new()
	_hands = HandGrip.new()
	_hands.weapon = _weapon
	_skeleton.add_child(_inertia)
	_skeleton.add_child(_hands)
	# The tree swaps the clip in two of its nodes, so every Kael needs his own copy.
	tree.tree_root = tree.tree_root.duplicate(true) as AnimationRootNode
	var root := tree.tree_root as AnimationNodeBlendTree
	_slot_node = root.get_node(&"slot_clip") as AnimationNodeAnimation
	_flinch_node = root.get_node(&"flinch_clip") as AnimationNodeAnimation
	tree.active = true
	_playback = tree.get(PLAYBACK)
	_playback.start(KaelLocomotion.MOVE)
	if _player == null:
		set_physics_process(false)
		return
	_reactions = KaelReactions.create(_player, clips, config)
	# Children are ready first; the player makes his runner in his own _ready.
	if _player.is_node_ready():
		_connect_player()
	else:
		_player.ready.connect(_connect_player, CONNECT_ONE_SHOT)


func _physics_process(_delta: float) -> void:
	_reactions.expire(_slot_time.elapsed())
	_choose_slot()
	_choose_locomotion()
	_life.advance(_player.local_frames)
	_slot_time.advance(_player.local_frames)
	_reactions.advance(_player.local_frames)
	# The kill belongs to one frame of the player's state, so the state leads. The timer only smooths it.
	if _slot == KaelClips.SEVER:
		_slot_time.follow(_player.sever_frame())


func _process(_delta: float) -> void:
	var fraction: float = Engine.get_physics_interpolation_fraction()
	var life: float = _life.shown(fraction)
	shown_step = maxf(life - _shown_life, 0.0)
	_shown_life = life
	model.global_transform = get_global_transform_interpolated() * _model_rest
	if _slot != &"":
		tree.set(SLOT_SEEK, CombatClock.frames_to_seconds(_slot_frame(fraction)))
	_show_flinch(fraction)
	_inertia.advance(shown_step)
	tree.advance(CombatClock.frames_to_seconds(shown_step))
	_cover_locomotion_change()


func _show_flinch(fraction: float) -> void:
	var amount: float = 0.0 if _reactions == null else _reactions.flinch_amount(fraction)
	tree.set(FLINCH_AMOUNT, amount)
	if amount > 0.0:
		_flinch_node.animation = _reactions.flinch_clip
		tree.set(FLINCH_SEEK, CombatClock.frames_to_seconds(_reactions.flinch_frame(fraction)))


## Called by the weapon that is carried, so that the hands follow it.
func hold(weapon: WeaponView) -> void:
	_weapon = weapon
	if _hands != null:
		_hands.weapon = weapon


## Place of the weapon in the clips, in the actor's space: +Y = along the blade, +X = along its edge.
func carried_weapon() -> Transform3D:
	# The model's own transform holds the rendered moment, see _process.
	var rig: Transform3D = (_skeleton.get_parent() as Node3D).transform * _skeleton.transform
	var pose: Transform3D = _model_rest * rig * _skeleton.get_bone_global_pose(_socket)
	var node: Node3D = self
	while node != null and node != _player:
		pose = node.transform * pose
		node = node.get_parent() as Node3D
	return pose


## Name of the clip that covers the locomotion, empty if none. For tests and debug views.
func shown_clip() -> StringName:
	return _slot


func shown_frame() -> float:
	return _shown_frame


func locomotion() -> StringName:
	return _loco


func hands() -> HandGrip:
	return _hands


func skeleton() -> Skeleton3D:
	return _skeleton


## Neutral pose at once, nothing left over from before.
func reset() -> void:
	if _reactions != null:
		_reactions.reset()
	_speed = 0.0
	_has_landed = false
	_show(&"", false, 0.0)
	_enter_locomotion(KaelLocomotion.MOVE)
	_inertia.stop()


func _find_player() -> Player:
	var node: Node = get_parent()
	while node != null and node is not Player:
		node = node.get_parent()
	return node as Player


func _connect_player() -> void:
	_reactions.listen()
	_player.jumped.connect(_on_jumped)
	_player.landed.connect(func() -> void: _has_landed = true)
	_player.revived.connect(reset)


## Frame of the clip in the slot at the rendered moment.
func _slot_frame(fraction: float) -> float:
	if _slot_is_action:
		if _player.runner.is_running():
			_shown_frame = WeaponView.next_frame(_player, _shown_frame)
		return _shown_frame
	_shown_frame = _slot_time.shown(fraction)
	var clip: Animation = clips.get_animation(_slot)
	var length: float = clip.length * CombatClock.FRAMES_PER_SECOND
	return fmod(_shown_frame, length) if clip.loop_mode != Animation.LOOP_NONE else minf(_shown_frame, length)


func _choose_slot() -> void:
	var action: ActionData = _player.runner.action
	var is_action: bool = action != null and clips.has_animation(action.animation)
	var wanted: StringName = _reactions.clip
	if is_action:
		wanted = action.animation
	elif wanted == &"":
		wanted = KaelClips.HELD.get(_player.current_state(), &"")
	if wanted != _slot or (_reactions.must_restart and wanted != &""):
		_show(wanted, is_action, _blend_into(wanted, action if is_action else null))
	_reactions.must_restart = false


func _blend_into(clip: StringName, action: ActionData) -> float:
	if action != null:
		# Never longer than WeaponView takes, or the hands would arrive after the weapon.
		return minf(config.attack_blend_frames, (action.startup_frames - _player.runner.previous_elapsed) * 0.5)
	return config.locomotion_blend_frames if clip == &"" else config.clip_blend_frames


## Cuts to a clip; the inertia hides the cut.
func _show(clip: StringName, is_action: bool, blend_frames: float) -> void:
	_slot = clip
	_slot_is_action = is_action
	_slot_time.restart()
	_shown_frame = 0.0
	if clip != &"":
		_slot_node.animation = clip
	tree.set(SLOT_AMOUNT, 0.0 if clip == &"" else 1.0)
	_cut(blend_frames)


func _cut(blend_frames: float) -> void:
	cuts += 1
	cut_frames = blend_frames
	_inertia.start(blend_frames)


func _choose_locomotion() -> void:
	var speed: float = _player.motor.horizontal().length()
	_speed = move_toward(_speed, speed, config.speed_change * _player.local_frames)
	tree.set(SPEED, _speed)
	var wanted: StringName = KaelLocomotion.choose(
			_loco, _player.motor.grounded, _player.velocity.y, speed > config.still_speed, _has_landed)
	_has_landed = false
	if wanted == _loco:
		return
	if _slot != &"":
		_enter_locomotion(wanted)
	elif _loco == KaelLocomotion.LAND and wanted == KaelLocomotion.MOVE:
		# The transition of the tree waits for the end of the clip, a run does not.
		_enter_locomotion(wanted)
	else:
		_loco = wanted
		_playback.travel(wanted)


## The tree cuts from state to state; the inertia hides it.
func _cover_locomotion_change() -> void:
	var state: StringName = _playback.get_current_node()
	if state == _drawn_loco:
		return
	_drawn_loco = state
	if _slot == &"":
		var is_quick: bool = state in [KaelLocomotion.RISE, KaelLocomotion.LAND]
		_cut(config.clip_blend_frames if is_quick else config.locomotion_blend_frames)


## Without a transition of the tree.
func _enter_locomotion(state: StringName) -> void:
	_loco = state
	_playback.start(state)


func _on_jumped(_is_air_jump: bool) -> void:
	# Also a jump out of the air starts the clip again.
	_enter_locomotion(KaelLocomotion.RISE)
	_cut(config.clip_blend_frames)
