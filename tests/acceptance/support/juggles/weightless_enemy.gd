extends Enemy
## The real enemy without juggle weight, whatever the game does about it. Proves that the search finds endless juggles.


func on_hit_received(event: HitEvent) -> void:
	event.request.hit = event.request.hit.duplicate() as HitData
	event.request.hit.juggle_weight = 0.0
	super(event)
