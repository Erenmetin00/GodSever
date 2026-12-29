extends "res://tests/acceptance/support/player_robustness_cases.gd"
## Proves that the robustness tests can pass.


func make_player() -> CharacterBody3D:
	return ReferencePlayer.new()
