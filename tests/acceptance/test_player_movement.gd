extends "res://tests/acceptance/support/player_movement_cases.gd"
## Acceptance criterion 1 against the real player.


func make_player() -> CharacterBody3D:
	return RealScenes.player(self)
