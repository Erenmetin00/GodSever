extends GutTest


func test_kael_has_the_hit_immunity_that_fairness_rule_4_promises() -> void:
	var player: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	assert_true((player.get_node("DefenseComponent") as DefenseComponent).has_hit_immunity)
	player.free()
