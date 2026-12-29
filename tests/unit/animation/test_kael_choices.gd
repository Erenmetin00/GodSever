extends GutTest
## Pure choices: which clip belongs to a hit, which state follows which.


func test_flinch_direction() -> void:
	assert_eq(KaelClips.flinch(Vector3(0, 0, -2)), KaelClips.FLINCH_FRONT)
	assert_eq(KaelClips.flinch(Vector3(0, 0, 2)), KaelClips.FLINCH_BACK)
	assert_eq(KaelClips.flinch(Vector3(2, 0, -1)), KaelClips.FLINCH_RIGHT)
	assert_eq(KaelClips.flinch(Vector3(-2, 0, 1)), KaelClips.FLINCH_LEFT)


func test_reaction_clips() -> void:
	var front := Vector3(0, 0, -1)
	assert_eq(KaelClips.reaction(HitData.Reaction.FLINCH, front), &"")
	assert_eq(KaelClips.reaction(HitData.Reaction.NONE, front), &"")
	assert_eq(KaelClips.reaction(HitData.Reaction.STUMBLE, front), KaelClips.STUMBLE_FRONT)
	assert_eq(KaelClips.reaction(HitData.Reaction.STUMBLE, -front), KaelClips.STUMBLE_BACK)
	assert_eq(KaelClips.reaction(HitData.Reaction.LAUNCH, front), KaelClips.KNOCKDOWN)
	assert_eq(KaelClips.reaction(HitData.Reaction.GUARD_BREAK, front), KaelClips.GUARD_BREAK)


func test_locomotion() -> void:
	assert_eq(KaelLocomotion.choose(&"move", false, 3.0, false, false), KaelLocomotion.RISE)
	assert_eq(KaelLocomotion.choose(&"rise", false, -1.0, false, false), KaelLocomotion.FALL)
	assert_eq(KaelLocomotion.choose(&"fall", true, 0.0, false, true), KaelLocomotion.LAND)
	assert_eq(KaelLocomotion.choose(&"land", true, 0.0, false, false), KaelLocomotion.LAND)
	assert_eq(KaelLocomotion.choose(&"fall", true, 0.0, true, true), KaelLocomotion.MOVE)
	assert_eq(KaelLocomotion.choose(&"land", true, 0.0, true, false), KaelLocomotion.MOVE)


func test_timer_stops_in_hitstop_and_is_smooth_between_ticks() -> void:
	var timer := ClipTimer.new()
	timer.restart(5.0)
	timer.advance(1.0)
	assert_almost_eq(timer.shown(0.5), 5.5, 0.0001)
	timer.advance(0.0)
	assert_almost_eq(timer.shown(0.5), 6.0, 0.0001)
	assert_almost_eq(timer.shown(0.0), 6.0, 0.0001)


func test_motion_keys_describe_the_samples() -> void:
	var action := ActionData.new()
	action.motion_keys = PackedVector2Array([Vector2(0, 0), Vector2(8, 0.1), Vector2(16, 1.0), Vector2(20, 1.1)])
	var samples := PackedFloat32Array()
	for frame: int in 39:
		samples.append(action.motion_at(frame))
	var found := ActionData.new()
	found.motion_keys = ClipAudit.motion_keys(samples)
	assert_lte(found.motion_keys.size(), 10)
	assert_lte(ClipAudit.motion_error(samples, found), 0.021)
