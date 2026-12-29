class_name PlayerCombatConfig extends Resource
## How Kael moves while he fights, data/player/player_combat_config.tres. Defence timing is in DefenseConfig,
## attack timing in ActionData. The design documents name none of these numbers; all are provisional. Defaults are 0
## on purpose.

@export_group("Attacks")
## A run stops within this time when an attack starts.
@export var attack_brake_frames: float
@export var air_attack_brake_frames: float
## First frame of a dash that a light attack may replace: the one after the i-frames.
@export var dash_attack_frame: float
@export var air_dash_attack_frame: float
## Attack motion ends this far from the body of an enemy, metres.
@export var enemy_gap_m: float
## Attack motion ends this far before a ledge, metres.
@export var ledge_margin_m: float
@export_group("Charge and plunge")
## A hold releases by itself after this time, counted from the start of the neutral heavy.
@export var charge_limit_frames: float
## A charge carried by a dash or jump is lost after this time without a release.
@export var carried_charge_frames: float
## m/s
@export var plunge_fall_speed: float
## A plunge that finds no ground ends after falling this long.
@export var plunge_max_fall_frames: float
@export_group("Sever")
@export var sever_range_m: float
## To each side of the facing.
@export var sever_angle_deg: float
## Largest difference in height to the victim, metres.
@export var sever_height_m: float
@export var sever_frames: float
## The victim dies on this frame.
@export var sever_kill_frame: float
## From the frame after this one any action ends the Sever; the victim then dies at once.
@export var sever_skip_frames: float
## Kael closes in to this distance within the approach frames.
@export var sever_distance_m: float
@export var sever_approach_frames: float
@export var sever_hitstop_frames: float
@export_group("Aerial pursuit")
## Horizontal distance to the launched enemy that a pursuit aims for, metres.
@export var pursuit_distance_m: float
## Smaller = Kael closes in more sharply.
@export var pursuit_approach_frames: float
## While pursuing, attacks wait in the buffer until Kael rises no faster than this, m/s. An aerial attack holds the
## height, so an early press would otherwise leave him hanging far below his target.
@export var pursuit_attack_speed: float
@export_group("Reactions")
## 1 = even knockback, higher = most of it at the start.
## How much a knockback leans towards the swing instead of straight away from the attacker.
@export var knockback_sweep_share: float = 0.35
@export var knockback_ease: float
