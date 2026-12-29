extends GutTest

var stick: StickFlick
var mouse: MouseFlick


func before_each() -> void:
	stick = StickFlick.new()
	mouse = MouseFlick.new()


func test_stick_flick_fires_once_until_recentred() -> void:
	assert_eq(stick.update(Vector2.ZERO, 1.0), 0)
	assert_eq(stick.update(Vector2(0.5, 0.0), 1.0), 0)
	assert_eq(stick.update(Vector2(0.9, 0.0), 1.0), 1)
	assert_eq(stick.update(Vector2(1.0, 0.0), 1.0), 0)
	assert_eq(stick.update(Vector2(0.5, 0.0), 1.0), 0)
	assert_eq(stick.update(Vector2(0.9, 0.0), 1.0), 0, "never went back to the centre")
	stick.update(Vector2(0.1, 0.0), 1.0)
	assert_eq(stick.update(Vector2(-0.9, 0.0), 1.0), -1)


func test_slow_or_vertical_stick_is_no_flick() -> void:
	for i: int in 30:
		assert_eq(stick.update(Vector2(i / 30.0, 0.0), 1.0), 0)
	stick.update(Vector2.ZERO, 1.0)
	assert_eq(stick.update(Vector2(0.75, 0.9), 1.0), 0)


func test_mouse_flick_fires_once_per_movement() -> void:
	var fired: Array[int] = []
	for i: int in 10:
		var side: int = mouse.update(Vector2(-60.0, 2.0), 1.0)
		if side != 0:
			fired.append(side)
	assert_eq(fired, [-1] as Array[int])
	for i: int in 20:
		assert_eq(mouse.update(Vector2.ZERO, 1.0), 0)
	assert_eq(mouse.update(Vector2(400.0, 0.0), 1.0), 1)


func test_slow_or_vertical_mouse_is_no_flick() -> void:
	for i: int in 60:
		assert_eq(mouse.update(Vector2(10.0, 0.0), 1.0), 0)
	for i: int in 10:
		assert_eq(mouse.update(Vector2(80.0, 100.0), 1.0), 0)


func test_mouse_flick_is_the_same_at_120_hz() -> void:
	var first_60: float = _frames_until_flick(1.0)
	var first_120: float = _frames_until_flick(0.5)
	assert_almost_eq(first_120, first_60, 1.0)


func _frames_until_flick(step: float) -> float:
	mouse = MouseFlick.new()
	for i: int in 100:
		if mouse.update(Vector2(50.0 * step, 0.0), step) != 0:
			return i * step
	return -1.0
