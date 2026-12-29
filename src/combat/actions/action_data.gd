class_name ActionData extends Resource
## One attack or other committed action. Frames are authored, 1-based and inclusive (Combat Design 2).
## Read-only at runtime.

## Combat Design 5.3.
enum Commitment { FREE, FIRM, COMMIT }

## cancel_frame of an action that follows through to its end.
const FINISHER: int = -1

@export var id: StringName
## Combat Design 5.2.
@export var priority: int = 20
@export var startup_frames: int
@export var active_frames: int
@export var recovery_frames: int
@export var cancel_frame: int = FINISHER
@export var commitment: Commitment = Commitment.FREE
## Named now, used by the AnimationTree from Phase 3 on.
@export var animation: StringName
@export var turn_limit_deg: float = 60.0
## x = frame, y = metres moved forward since the start. Rising frames, first key (0, 0).
@export var motion_keys: PackedVector2Array
@export var hits: Array[HitData]
## Weapon pose over the whole action. Hits, visuals and trails all read this one path.
@export var path: HitPathData
## Input action -> id of the action that continues the string.
@export var followups: Dictionary[StringName, StringName]
@export var requires: Array[StringName]
@export_group("Air")
@export var is_air: bool = false
## Height is held this long from the start.
@export var air_hold_frames: int = 0
@export_group("Armour")
## Reactions up to this strength are ignored while the armour frames run.
@export var armour: HitData.Reaction = HitData.Reaction.NONE
@export var armour_first_frame: int = 0
@export var armour_last_frame: int = 0

@export_group("String")
## A Light pressed this many frames after the Cancel frame continues with `pause_followup` instead (plan, I-21).
@export var pause_followup: StringName
@export var pause_first_frame: int = 0
@export var pause_last_frame: int = 0
@export_group("Charge")
## x = frames Heavy was held, y = ChargeMult. Rising. Empty = not a charged attack.
@export var charge_levels: PackedVector2Array
## The hold is the first part of the startup, so the release skips this many frames (plan, I-20).
@export var charge_skip_frames: int = 0
@export_group("Special")
## The Active phase lasts until the ground is reached; the last hit group strikes on landing (plan, I-22).
@export var is_plunge: bool = false
## One hit taken in these frames is absorbed: this share of its damage, no reaction.
@export var absorb_first_frame: int = 0
@export var absorb_last_frame: int = 0
@export var absorb_damage_share: float = 1.0


func total_frames() -> int:
	return startup_frames + active_frames + recovery_frames


func last_active_frame() -> int:
	return startup_frames + active_frames


func is_finisher() -> bool:
	return cancel_frame == FINISHER


func is_launcher() -> bool:
	return hits.any(func(hit: HitData) -> bool: return hit.flags & HitData.FLAG_LAUNCH != 0)


## Metres forward after `elapsed` frames. Each segment eases in and out, so keys set the rhythm.
func motion_at(elapsed: float) -> float:
	if motion_keys.is_empty():
		return 0.0
	for i: int in range(1, motion_keys.size()):
		var to: Vector2 = motion_keys[i]
		if elapsed < to.x:
			var from: Vector2 = motion_keys[i - 1]
			return lerpf(from.y, to.y, smoothstep(from.x, to.x, elapsed))
	return motion_keys[-1].y
