extends SceneTree
## Writes scenes/characters/kael_animation_tree.tres:
##   godot --headless --path . -s src/animation/authoring/build_kael_tree.gd
##
## locomotion (state machine) -> covered by one clip with a given time -> plus an additive flinch.
## A OneShot is not used for actions: it keeps its own time, cannot start in the middle of a clip and cannot go from
## one attack to the next. The slot is seeked by KaelView instead.

const FILE := "res://scenes/characters/kael_animation_tree.tres"
const RUN_SPEED: float = 6.5
const SPRINT_SPEED: float = 8.5
## From, to. Without a cross-fade: two arms that are twisted differently would swing the weapon around once on the way.
## PoseInertia hides the cut, and WeaponView leads the weapon straight to its new place.
const TRANSITIONS: Array[Array] = [
	[KaelLocomotion.MOVE, KaelLocomotion.RISE], [KaelLocomotion.MOVE, KaelLocomotion.FALL],
	[KaelLocomotion.RISE, KaelLocomotion.FALL], [KaelLocomotion.RISE, KaelLocomotion.MOVE],
	[KaelLocomotion.RISE, KaelLocomotion.LAND], [KaelLocomotion.FALL, KaelLocomotion.LAND],
	[KaelLocomotion.FALL, KaelLocomotion.MOVE], [KaelLocomotion.FALL, KaelLocomotion.RISE],
	[KaelLocomotion.LAND, KaelLocomotion.RISE], [KaelLocomotion.LAND, KaelLocomotion.FALL],
	[KaelLocomotion.LAND, KaelLocomotion.MOVE],
]


func _init() -> void:
	var root := AnimationNodeBlendTree.new()
	root.add_node(&"loco", _locomotion(), Vector2(0, 0))
	root.add_node(&"slot_clip", _clip(KaelClips.IDLE), Vector2(0, 200))
	root.add_node(&"slot_seek", AnimationNodeTimeSeek.new(), Vector2(250, 200))
	root.add_node(&"use_slot", AnimationNodeBlend2.new(), Vector2(500, 0))
	root.add_node(&"flinch_clip", _clip(KaelClips.FLINCH_FRONT), Vector2(250, 400))
	root.add_node(&"flinch_seek", AnimationNodeTimeSeek.new(), Vector2(500, 400))
	root.add_node(&"flinch", AnimationNodeAdd2.new(), Vector2(750, 0))
	root.connect_node(&"slot_seek", 0, &"slot_clip")
	root.connect_node(&"use_slot", 0, &"loco")
	root.connect_node(&"use_slot", 1, &"slot_seek")
	root.connect_node(&"flinch_seek", 0, &"flinch_clip")
	root.connect_node(&"flinch", 0, &"use_slot")
	root.connect_node(&"flinch", 1, &"flinch_seek")
	root.connect_node(&"output", 0, &"flinch")
	print("TREE ", FILE, " ", error_string(ResourceSaver.save(root, FILE)))
	quit()


func _locomotion() -> AnimationNodeStateMachine:
	var machine := AnimationNodeStateMachine.new()
	var move := AnimationNodeBlendSpace1D.new()
	move.min_space = 0.0
	move.max_space = SPRINT_SPEED
	# Run and sprint have the same length; in step they never cross their legs.
	move.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_INDEPENDENT
	move.add_blend_point(_clip(KaelClips.IDLE), 0.0, -1, &"idle")
	move.add_blend_point(_clip(KaelClips.RUN), RUN_SPEED, -1, &"run")
	move.add_blend_point(_clip(KaelClips.SPRINT), SPRINT_SPEED, -1, &"sprint")
	machine.add_node(KaelLocomotion.MOVE, move, Vector2(200, 0))
	machine.add_node(KaelLocomotion.RISE, _clip(KaelClips.RISE), Vector2(200, 200))
	machine.add_node(KaelLocomotion.FALL, _clip(KaelClips.FALL), Vector2(500, 200))
	machine.add_node(KaelLocomotion.LAND, _clip(KaelClips.LAND), Vector2(500, 0))
	for row: Array in TRANSITIONS:
		var transition := AnimationNodeStateMachineTransition.new()
		if row[0] == KaelLocomotion.LAND and row[1] == KaelLocomotion.MOVE:
			transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
			transition.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		machine.add_transition(row[0], row[1], transition)
	return machine


func _clip(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node
