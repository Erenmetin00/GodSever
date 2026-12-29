class_name EnemySeveredState extends EnemyState
## Held by an execution (plan, Contracts: Sever). Stands still until the attacker lets go or is gone.

## Untyped, because it may be freed while it is held here.
var _attacker: Variant


func id() -> StringName:
	return Enemy.STATE_SEVERED


func begin(attacker: CombatActor) -> void:
	_attacker = attacker
	enemy.runner.interrupt()
	enemy.motor.stop()
	enemy.defense.set_invulnerable(true)
	enemy.change_state(id())


## `is_completed` false = nothing happened to the victim, it goes on.
func end(is_completed: bool) -> void:
	let_go()
	if is_completed:
		enemy.die_in_place()
		return
	enemy.brain.disturbed()
	enemy.change_state(Enemy.STATE_IDLE)


func let_go() -> void:
	_attacker = null
	enemy.defense.set_invulnerable(false)


func is_held_by(attacker: CombatActor) -> bool:
	return is_attacker_here() and _attacker == attacker


## False when the attacker was freed, died, or left the arena.
func is_attacker_here() -> bool:
	if not is_instance_valid(_attacker):
		return false
	var attacker: CombatActor = _attacker
	return attacker.is_inside_tree() and not attacker.is_dead() and attacker.context == enemy.context


func move(frames: float) -> void:
	enemy.walk(Vector3.ZERO, frames)
