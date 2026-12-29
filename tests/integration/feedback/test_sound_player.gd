extends GutTest

const SCENE: PackedScene = preload("res://scenes/vfx/feedback_director.tscn")

var sounds: SoundPlayer


func before_each() -> void:
	sounds = SoundPlayer.new()
	sounds.bank = load("res://data/audio/sound_bank.tres")
	add_child_autofree(sounds)
	sounds.set_process(false)


func _wait_gap() -> void:
	sounds._process(0.05)


func test_same_sound_in_the_same_moment_plays_once() -> void:
	assert_true(sounds.play(&"light", Vector3.ZERO))
	assert_false(sounds.play(&"light", Vector3.ZERO))
	assert_true(sounds.play(&"heavy", Vector3.ZERO))
	assert_eq(sounds.playing_voices(&"light"), 1)


func test_voices_per_event_are_limited_and_the_newest_wins() -> void:
	var limit: int = sounds.bank.find(&"heavy").max_voices
	for hit: int in limit + 3:
		_wait_gap()
		assert_true(sounds.play(&"heavy", Vector3.ZERO))
	assert_eq(sounds.playing_voices(&"heavy"), limit)


func test_telegraphs_take_voices_but_never_lose_them() -> void:
	sounds.free()
	sounds = SoundPlayer.new()
	sounds.voice_count = 2
	sounds.bank = load("res://data/audio/sound_bank.tres")
	add_child_autofree(sounds)
	sounds.set_process(false)
	for id: StringName in [&"light", &"heavy", &"telegraph_clash", &"telegraph_crushing"]:
		_wait_gap()
		assert_true(sounds.play(id, Vector3.ZERO), id)
	_wait_gap()
	assert_false(sounds.play(&"finisher", Vector3.ZERO))
	assert_eq(sounds.playing_voices(&"telegraph_clash"), 1)


func test_no_recording_twice_in_a_row() -> void:
	var last: AudioStream = null
	for hit: int in 40:
		_wait_gap()
		sounds.play(&"light", Vector3.ZERO)
		var newest: AudioStream = sounds.bank.find(&"light").streams[sounds._last_stream[&"light"]]
		assert_ne(newest, last)
		last = newest


func test_muted_unknown_and_missing_bank() -> void:
	assert_false(sounds.play(&"nothing", Vector3.ZERO))
	assert_false(sounds.play(&"", Vector3.ZERO))
	sounds.volume = 0.0
	assert_false(sounds.play(&"light", Vector3.ZERO))
	sounds.volume = 1.0
	sounds.bank = null
	assert_false(sounds.play(&"light", Vector3.ZERO))
