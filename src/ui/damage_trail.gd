class_name DamageTrail extends RefCounted
## Second value of a bar: stays for a moment after damage, then runs after the real value.

## Share of the whole bar, 0..1.
var value: float = 1.0

var _hold_seconds: float
var _share_per_second: float
var _target: float = 1.0
var _hold_left: float = 0.0


func _init(hold_seconds: float, share_per_second: float) -> void:
	_hold_seconds = hold_seconds
	_share_per_second = share_per_second


func set_target(share: float) -> void:
	if share < _target:
		_hold_left = _hold_seconds
	_target = share
	# Healing has no trail.
	value = maxf(value, share)


func snap(share: float) -> void:
	_target = share
	value = share
	_hold_left = 0.0


func advance(seconds: float) -> void:
	var held: float = minf(_hold_left, seconds)
	_hold_left -= held
	value = move_toward(value, _target, _share_per_second * (seconds - held))
