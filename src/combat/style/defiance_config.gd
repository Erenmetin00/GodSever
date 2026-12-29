class_name DefianceConfig extends Resource
## Numbers of Defiance (Combat Design 10). Values live in data/combat/style/defiance_config.tres.

## Kinds that are not found through an action.
const PERFECT_DODGE := &"perfect_dodge"
const PERFECT_PARRY := &"perfect_parry"
const SEVER := &"sever"

## Rising points, the first one starts at 0.
@export var ranks: Array[DefianceRank]
@export_group("Points")
## Kind of action -> points.
@export var points: Dictionary[StringName, float]
## Slot of the Weapon Bible (the part of the id after the weapon) -> kind, where the action itself does not show it.
@export var kind_of_slot: Dictionary[StringName, StringName]
## Points never rise above this, otherwise a long fight could not be lost again.
@export var max_points: float
@export_group("Freshness")
## Multiplier of the first, second, third ... occurrence; the last one holds for all further ones.
@export var freshness: PackedFloat32Array
## Actions looked at, the present one included.
@export var freshness_window: int
@export_group("Decay")
## After a rank was reached, decay alone cannot take it away for this long. Without it a rank that was just
## reached would be lost in the next tick.
@export var rank_hold_frames: float
## Enemies farther away than this do not count as attackable.
@export var attackable_range_m: float


func rank_at(value: float) -> int:
	var found: int = 0
	for index: int in ranks.size():
		if value >= ranks[index].points:
			found = index
	return found


## -1 for an unknown id.
func index_of(id: StringName) -> int:
	for index: int in ranks.size():
		if ranks[index].id == id:
			return index
	return -1


func freshness_of(occurrence: int) -> float:
	return freshness[clampi(occurrence, 1, freshness.size()) - 1]


## Ids are <weapon>_<slot>. Slots outside the table are judged by what the action is: the last light of a string is
## FIRM and counts as heavy, as in I-32.
func kind_of(action: ActionData) -> StringName:
	var slot := StringName(String(action.id).get_slice("_", 1))
	if kind_of_slot.has(slot):
		return kind_of_slot[slot]
	if action.is_launcher():
		return &"launcher"
	if action.is_air:
		return &"aerial"
	return &"light" if action.commitment == ActionData.Commitment.FREE else &"heavy"
