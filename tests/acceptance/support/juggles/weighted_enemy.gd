extends Enemy
## The real enemy with the smallest juggle weight that follows Combat Design 6 and I-26. Proves that the search comes to
## an end when the rule holds. The game never uses it.

const LIMIT: float = 100.0

## Read by JuggleLab.key().
var reference_weight: float = 0.0


func decide() -> void:
	super()
	if current_state() not in JuggleLab.DOWN:
		reference_weight = 0.0


func on_hit_received(event: HitEvent) -> void:
	var launches: bool = event.request.hit.flags & HitData.FLAG_LAUNCH != 0
	if event.result.outcome == HitResult.Outcome.HIT and (is_airborne() or launches):
		if reference_weight >= LIMIT and event.result.reaction == HitData.Reaction.LAUNCH:
			event.result.reaction = HitData.Reaction.NONE
		reference_weight += event.request.hit.juggle_weight
	super(event)


func _react_in_air(event: HitEvent) -> void:
	if reference_weight < LIMIT:
		super(event)
	else:
		change_state(STATE_LAUNCHED)
