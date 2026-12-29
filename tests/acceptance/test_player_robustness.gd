extends "res://tests/acceptance/support/player_robustness_cases.gd"
## Determinism and independence from Visual, real player.


func make_player() -> CharacterBody3D:
	return RealScenes.player(self)
