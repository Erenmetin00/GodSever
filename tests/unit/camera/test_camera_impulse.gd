extends GutTest

const CONFIG: CameraConfig = preload("res://data/camera/camera_config.tres")

var impulse: CameraImpulse


func before_each() -> void:
	impulse = CameraImpulse.new(CONFIG)


## Largest kick seen while running, and leaves the impulse at the end of that time.
func _peak(seconds: float, fps: int) -> float:
	var peak: float = 0.0
	for frame: int in roundi(seconds * fps):
		impulse.advance(1.0 / fps)
		peak = maxf(peak, impulse.kick().length())
	return peak


func test_nothing_without_an_event() -> void:
	impulse.advance(0.1)
	assert_eq(impulse.kick(), Vector2.ZERO)
	assert_eq(impulse.zoom(), 0.0)


func test_kick_peaks_fast_at_the_asked_angle_and_ends_exactly() -> void:
	impulse.add_kick(Vector2(-0.6, 0.8))
	assert_almost_eq(_peak(4.0 / 60.0, 1000), 1.0, 0.01, "peak within 4 frames")
	_peak(0.6, 60)
	assert_eq(impulse.kick(), Vector2.ZERO, "exactly zero, no drift")


func test_kick_swings_back_a_little() -> void:
	impulse.add_kick(Vector2(1.0, 0.0))
	var lowest: float = 0.0
	for frame: int in 60:
		impulse.advance(1.0 / 120.0)
		lowest = minf(lowest, impulse.kick().x)
	assert_between(lowest, -0.2, -0.01)


func test_the_curve_does_not_depend_on_the_frame_rate() -> void:
	var values: Array[Vector2] = []
	for fps: int in [30, 60, 240]:
		impulse.reset()
		impulse.add_kick(Vector2(1.0, 0.5))
		_peak(0.1, fps)
		values.append(impulse.kick())
	assert_almost_eq(values[0], values[1], Vector2.ONE * 0.0001)
	assert_almost_eq(values[0], values[2], Vector2.ONE * 0.0001)


func test_many_kicks_stay_below_the_limit() -> void:
	var worst: float = 0.0
	for hit: int in 50:
		impulse.add_kick(Vector2(1.5, 1.5))
		worst = maxf(worst, _peak(0.03, 120))
	assert_lte(worst, CONFIG.kick_limit_deg + 0.0001)
	_peak(1.0, 60)
	assert_eq(impulse.kick(), Vector2.ZERO)


func test_zoom_rises_returns_and_is_not_summed() -> void:
	impulse.add_zoom(0.04, 20.0)
	impulse.advance(2.0 / 60.0)
	assert_almost_eq(impulse.zoom(), 0.04, 0.0001)
	impulse.add_zoom(0.02, 20.0)
	assert_almost_eq(impulse.zoom(), 0.04, 0.0001, "a weaker one is ignored")
	impulse.add_zoom(0.04, 20.0)
	impulse.advance(1.0 / 60.0)
	assert_almost_eq(impulse.zoom(), 0.04, 0.0001, "no jump and no sum")
	impulse.advance(20.0 / 60.0)
	assert_eq(impulse.zoom(), 0.0)


func test_zoom_is_limited_and_ignores_nonsense() -> void:
	impulse.add_zoom(0.9, 20.0)
	impulse.advance(2.0 / 60.0)
	assert_almost_eq(impulse.zoom(), CONFIG.zoom_limit, 0.0001)
	impulse.reset()
	impulse.add_zoom(-1.0, 20.0)
	impulse.add_zoom(0.04, 0.0)
	impulse.add_kick(Vector2(INF, 0.0))
	impulse.advance(1.0 / 60.0)
	assert_eq(impulse.zoom(), 0.0)
	assert_eq(impulse.kick(), Vector2.ZERO)
