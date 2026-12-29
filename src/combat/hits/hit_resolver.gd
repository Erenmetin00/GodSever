class_name HitResolver extends RefCounted
## Pure: no nodes, no randomness, no side effects (Technical Architecture 6.6).


static func resolve(_request: HitRequest, _defence: DefenceState, _config: DefenseConfig) -> HitResult:
	return HitResult.new()
