extends GutTest


func test_three_per_second_and_same_moment_counts_once() -> void:
	var limiter := FlashLimiter.new(3)
	for flash: int in 3:
		assert_true(limiter.request())
		assert_true(limiter.request(), "same moment")
		limiter.advance(0.1)
	assert_false(limiter.request())
	limiter.advance(0.65)
	assert_false(limiter.request(), "0.95 s after the first")
	limiter.advance(0.1)
	assert_true(limiter.request())
	assert_true(limiter.request())
	limiter.advance(0.01)
	assert_false(limiter.request())


func test_never_more_than_three_in_any_second() -> void:
	var limiter := FlashLimiter.new(3)
	var granted: PackedFloat64Array = []
	for frame: int in 600:
		if limiter.request():
			granted.append(frame / 60.0)
		limiter.advance(1.0 / 60.0)
	for index: int in range(3, granted.size()):
		assert_gte(granted[index] - granted[index - 3], 0.999)
	assert_gt(granted.size(), 25)
