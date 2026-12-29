extends "res://tests/acceptance/support/combat/combat_cases.gd"
## The real scenes and components.


func offence() -> OffenceMeasures:
	var measures: OffenceMeasures = super()
	measures.swing_frames = 1.5
	measures.dash_distance = 6.0
	return measures
