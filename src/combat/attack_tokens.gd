class_name AttackTokens extends RefCounted
## Limits how many enemies attack at once and keeps attacks on the screen (Combat Design 7.5, rule 6).
## The view comes from Kael's intent, never from the camera node, so recordings repeat it.

## Guardian; Pilgrim 1, Heretic 3 (Combat Design 13).
var limit: int = 2

var _holders: Array[CombatActor] = []


## True if `actor` may attack now. Asking again while holding a token is allowed.
func acquire(actor: CombatActor) -> bool:
	_drop_the_gone()
	if actor in _holders:
		return true
	if _holders.size() >= limit:
		return false
	_holders.append(actor)
	return true


func release(actor: CombatActor) -> void:
	_holders.erase(actor)


func count() -> int:
	_drop_the_gone()
	return _holders.size()


func _drop_the_gone() -> void:
	_holders.assign(_holders.filter(func(holder: Variant) -> bool: return is_instance_valid(holder) and not holder.is_dead()))
