extends "res://tests/acceptance/support/player_input_cases.gd"
## Proves the input tests: a correct reader passes, a leaking one is caught.


func make_player() -> CharacterBody3D:
	return ReferencePlayer.new()


func make_input() -> IntentSource:
	return ReferenceInput.new()


func test_one_lost_press_in_200_is_noticed() -> void:
	var input := ReferenceInput.new()
	input.drop_every = EVENT_COUNT
	var buffer := CountingBuffer.new()
	input.buffer = buffer
	add_child_autofree(input)
	await _send_random_presses(input)
	assert_eq(buffer.pushes.size(), EVENT_COUNT - 1)
