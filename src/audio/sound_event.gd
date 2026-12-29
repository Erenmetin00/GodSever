class_name SoundEvent extends Resource
## One kind of sound: interchangeable recordings plus how often and how loud it may play.

@export var streams: Array[AudioStream]
@export var volume_db: float = 0.0
## Random change of pitch up or down, 0.05 = 5 %.
@export var pitch_spread: float = 0.04
## The oldest voice stops when one more is asked for.
@export var max_voices: int = 3
## Requests closer together than this are one sound: several targets hit by one swing.
@export var min_gap_frames: float = 2.0
@export var bus: StringName = &"SFX"
## Time from the start of the file to its loudest point, for sounds that have to meet a moment.
@export var lead_frames: float = 0.0
