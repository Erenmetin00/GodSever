class_name CancelRules extends RefCounted
## What may follow which Greatsword action on which frame, written from the documents: Weapon Bible 2 for the
## numbers, Combat Design 5.3 for the rules, I-03, I-04, I-20 to I-24 for the open points. Knows no game class
## but ActionData's enum, so the game would have to be wrong in the same way to pass.

enum Kind { DASH, GUARD, JUMP, LIGHT, HEAVY, HEAVY_TOWARD, HEAVY_BACK, ART, SEVER }
enum Contact { HIT, WHIFF, GUARDED }

const TAGS := ActionData.Commitment
const DASHED := &"dash"
const GUARDED := &"guard"
const JUMPED := &"jump"
const SEVERED := &"sever"
## Nothing may happen.
const NOTHING := &""
const AIR_SLOTS: Array[StringName] = [&"al1", &"al2", &"al3", &"ah"]
const LAUNCHER := &"bh"
const PLUNGE := &"ah"
const CHARGED := &"hc"
## Not in the table: Heavy held longer than its first 20 frames (I-20).
const HOLD := &"hold"
## I-20: the hold begins after frame 20, the release starts HC on frame 21, and at 60f it releases by itself.
const HOLD_FROM: int = 21
const HOLD_TO: int = 59
const LOCK_BEFORE_ACTIVE: int = 4
const LOCK_AFTER_ACTIVE: int = 8
## I-21, counted from the Cancel frame of L2.
const PAUSE_FROM: int = 14
const STRING: Dictionary[StringName, StringName] = {
	&"l1": &"gs_l2", &"l2": &"gs_l3", &"l3": &"gs_l4", &"al1": &"gs_al2", &"al2": &"gs_al3",
}
const GROUND_ATTACKS: Dictionary[Kind, StringName] = {
	Kind.LIGHT: &"gs_l1", Kind.HEAVY: &"gs_h", Kind.HEAVY_TOWARD: &"gs_th", Kind.HEAVY_BACK: &"gs_bh", Kind.ART: &"gs_wa",
}
## [input, direction].
const DIRECTIONS := BufferedInput.Direction
const PRESSES: Dictionary[CancelRules.Kind, Array] = {
	Kind.DASH: [InputActions.DASH, DIRECTIONS.NEUTRAL], Kind.GUARD: [InputActions.GUARD, DIRECTIONS.NEUTRAL],
	Kind.JUMP: [InputActions.JUMP, DIRECTIONS.NEUTRAL], Kind.LIGHT: [InputActions.LIGHT, DIRECTIONS.NEUTRAL],
	Kind.HEAVY: [InputActions.HEAVY, DIRECTIONS.NEUTRAL], Kind.HEAVY_TOWARD: [InputActions.HEAVY, DIRECTIONS.TOWARD],
	Kind.HEAVY_BACK: [InputActions.HEAVY, DIRECTIONS.BACK], Kind.ART: [InputActions.WEAPON_ART, DIRECTIONS.NEUTRAL],
	Kind.SEVER: [InputActions.SEVER, DIRECTIONS.NEUTRAL],
}

var slot: StringName
var is_air: bool
var _row: Dictionary


func _init(of_slot: StringName, table: Dictionary[StringName, Dictionary]) -> void:
	slot = of_slot
	is_air = slot in AIR_SLOTS
	_row = table[slot] if slot != HOLD else {}


## Frame on which the action begins.
func first() -> int:
	return HOLD_FROM if slot in [CHARGED, HOLD] else 1


## Follow-ups the documents speak about. For the hold these are only the three of I-20.
func kinds() -> Array:
	return [Kind.DASH, Kind.GUARD, Kind.JUMP] if slot == HOLD else Kind.values()


func contacts() -> Array:
	return [Contact.WHIFF] if slot == HOLD else Contact.values()


## Frames after the first one, which the press that starts the action has for itself.
func cell_count() -> int:
	return (total() - first()) * kinds().size() * contacts().size()


func total() -> int:
	if slot == HOLD:
		return HOLD_TO
	return _row.startup + _row.active + _row.recovery


func startup() -> int:
	return _row.startup


func last_active() -> int:
	return _row.startup + _row.active


## What pressing `kind` for `frame` starts in that very frame, NOTHING if it has to wait. Frames count from 1; for the
## plunge the caller counts Recovery on from the tabled end of Active, however long the fall was.
func answer(kind: Kind, frame: int, contact: Contact) -> StringName:
	if slot == HOLD:
		return {Kind.DASH: DASHED, Kind.GUARD: GUARDED, Kind.JUMP: JUMPED}[kind]
	if frame > total():
		return _after_the_end(kind)
	if frame > startup() and frame <= last_active():
		return NOTHING
	match kind:
		Kind.DASH:
			return DASHED if _may_defend(frame) else NOTHING
		Kind.GUARD:
			# Combat Design 6 names no guard in the air. The plunge has landed when its Recovery begins.
			return GUARDED if _may_defend(frame) and not _is_flying(frame) else NOTHING
		Kind.JUMP:
			return JUMPED if _may_jump(frame, contact) else NOTHING
		Kind.SEVER:
			# Combat Design 5.3 does not name Sever. It shares the buffer family of the essences, so their column counts.
			return SEVERED if _may_cast(frame) and not _is_flying(frame) else NOTHING
		Kind.ART:
			return _unless_itself(&"gs_wa") if _may_cast(frame) and not _is_flying(frame) else NOTHING
	return _attack(kind, frame) if _from_cancel(frame) else NOTHING


func _after_the_end(kind: Kind) -> StringName:
	match kind:
		Kind.DASH:
			return DASHED
		Kind.JUMP:
			return JUMPED
		Kind.GUARD:
			return NOTHING if _is_flying(total()) else GUARDED
		Kind.SEVER:
			return NOTHING if _is_flying(total()) else SEVERED
	if not _is_flying(total()):
		return GROUND_ATTACKS[kind]
	# I-10: the string is spent for this airtime. The plunge is still there.
	return &"gs_ah" if kind in [Kind.HEAVY, Kind.HEAVY_TOWARD, Kind.HEAVY_BACK] else NOTHING


func _attack(kind: Kind, frame: int) -> StringName:
	if is_air:
		return STRING.get(slot, NOTHING) if kind == Kind.LIGHT else &"gs_ah"
	if kind == Kind.LIGHT and slot == &"l2" and frame >= _row.cancel + PAUSE_FROM:
		return &"gs_pl"
	if kind == Kind.LIGHT and STRING.has(slot):
		return STRING[slot]
	return _unless_itself(GROUND_ATTACKS[kind])


## Rule 4: an attack cancels into itself only through its string.
func _unless_itself(id: StringName) -> StringName:
	return NOTHING if id == StringName("gs_" + slot) else id


func _is_flying(frame: int) -> bool:
	return is_air and not (slot == PLUNGE and frame > last_active())


func _is_finisher() -> bool:
	return _row.cancel == ActionData.FINISHER


func _from_cancel(frame: int) -> bool:
	return not _is_finisher() and frame >= _row.cancel


func _after_lock(frame: int) -> bool:
	return frame > last_active() + LOCK_AFTER_ACTIVE


func _may_defend(frame: int) -> bool:
	match _row.tag:
		TAGS.FREE:
			return true
		TAGS.FIRM:
			return frame <= startup() - LOCK_BEFORE_ACTIVE or (_after_lock(frame) if _is_finisher() else _from_cancel(frame))
	return _after_lock(frame)


func _may_jump(frame: int, contact: Contact) -> bool:
	match _row.tag:
		TAGS.FREE:
			return _from_cancel(frame)
		TAGS.FIRM:
			var launches: bool = slot == LAUNCHER and frame > last_active()
			return contact != Contact.WHIFF and (launches or _from_cancel(frame))
	return false


## I-04: only arts and essences may follow a COMMIT finisher early.
func _may_cast(frame: int) -> bool:
	return _from_cancel(frame) or (_is_finisher() and _row.tag == TAGS.COMMIT and _after_lock(frame))
