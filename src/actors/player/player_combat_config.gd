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
