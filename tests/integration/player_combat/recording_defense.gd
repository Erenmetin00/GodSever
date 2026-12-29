class_name RecordingDefense extends DefenseComponent
## Stands in for the real component: writes down what the player tells it.

var calls: Array[String] = []
var frames: float = 0.0
var armour: HitData.Reaction = HitData.Reaction.NONE
var riposte: bool = false
var absorb: float = 1.0


func begin_dodge(is_air: bool, has_iframes: bool) -> void:
	calls.append("dodge air=%s iframes=%s" % [is_air, has_iframes])


func end_dodge() -> void:
	calls.append("end_dodge")


func begin_guard() -> void:
	calls.append("guard")


func end_guard() -> void:
	calls.append("end_guard")


func advance(advanced: float) -> void:
	frames += advanced


func set_armour(value: HitData.Reaction) -> void:
	armour = value


func set_absorb(share: float) -> void:
	absorb = share
	calls.append("absorb %.1f" % share)


func set_invulnerable(value: bool) -> void:
	super(value)
	calls.append("invulnerable %s" % value)


## The real one ends the guard by itself after a guard break; only calls of the player are of interest here.
func note_result(_result: HitResult) -> void:
	pass


func has_riposte() -> bool:
	return riposte


func consume_riposte() -> void:
	riposte = false


func reset() -> void:
	calls.append("reset")
