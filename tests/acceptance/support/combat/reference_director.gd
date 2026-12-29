class_name ReferenceDirector extends CombatDirector
## The real order of a tick with the resolver of the tests.


func _resolve(events: Array[HitEvent]) -> void:
	for event: HitEvent in events:
		event.attacker.fill_request(event.request)
		event.result = ReferenceResolver.resolve(event.request, event.defender.defense.snapshot(), defense_config)
