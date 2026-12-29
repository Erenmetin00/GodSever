class_name CancelLab extends FightMeasures
## Presses every follow-up in every frame of an action, with the real player in the real tick order.
##
## A cell is one frame of one action, one follow-up and one kind of contact. Cells in which the press must act are
## played one by one. A run of cells in which it must wait is played once with a new press in every tick: each press
## that starts nothing proves its own cell, and the first one that acts must fall on the first legal frame.
## Frames are counted here from the actor's own time, never read from ActionRunner.

const K := CancelRules.Kind
const TARGET := &"target"
## High enough that no aerial attack reaches the ground.
const SKY_M: float = 60.0
const PLUNGE_HEIGHT_M: float = 4.0
const DISTANCE_M: float = 1.6
const MAX_TICKS: int = 400
const SETTLE_TICKS: int = 3
const DIRECTIONS := BufferedInput.Direction
const PRESSES: Dictionary[CancelRules.Kind, Array] = {
	K.DASH: [InputActions.DASH, DIRECTIONS.NEUTRAL], K.GUARD: [InputActions.GUARD, DIRECTIONS.NEUTRAL],
	K.JUMP: [InputActions.JUMP, DIRECTIONS.NEUTRAL], K.LIGHT: [InputActions.LIGHT, DIRECTIONS.NEUTRAL],
	K.HEAVY: [InputActions.HEAVY, DIRECTIONS.NEUTRAL], K.HEAVY_TOWARD: [InputActions.HEAVY, DIRECTIONS.TOWARD],
	K.HEAVY_BACK: [InputActions.HEAVY, DIRECTIONS.BACK], K.ART: [InputActions.WEAPON_ART, DIRECTIONS.NEUTRAL],
	K.SEVER: [InputActions.SEVER, DIRECTIONS.NEUTRAL],
}

## Slot -> action of the weapon under test. Missing slots cannot be measured.
var weapon: WeaponData
var table: Dictionary[StringName, Dictionary] = WeaponBible.greatsword()
## Called with the player before he enters the tree, for planted mistakes.
var spoil_player: Callable
## Follow-ups that do nothing even from standing, because nobody has built them yet.
var unbuilt: Array[CancelRules.Kind] = []
var checked: int = 0
var waiting: int = 0

var _bench: CombatBench
var _target: CancelTarget
var _seen: Array[StringName] = []
var _openers: Dictionary[StringName, WeaponData] = {}
var _start_local: float = 0.0
## Own frames at landing, for the plunge.
var _landed_local: float = -1.0
var _contacts: int = 0


## False if a part is missing.
func open() -> bool:
	weapon = weapon if weapon != null else kit.weapon()
	_bench = CombatBench.create(parent, kit)
	_benches.append(_bench)
	var player: CombatActor = kit.player()
	if player == null or weapon == null:
		return false
	if spoil_player.is_valid():
		spoil_player.call(player)
	_bench.source = FightIntentSource.new()
	_bench.add_child(_bench.source)
	player.set(&"intent_source", _bench.source)
	player.set(&"weapon", weapon)
	_bench.player = player
	_bench.add(player, PLAYER, Vector3.ZERO, 0.0)
	_target = CancelTarget.make(kit)
	_bench.add(_target, TARGET, Vector3(0.0, 0.0, -DISTANCE_M))
	FightScenario.remove_visuals(_bench)
	_listen(player)
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	for kind: CancelRules.Kind in K.values():
		if not _works_from_standing(kind):
			unbuilt.append(kind)
	return true


## Cells of one action at the current tick rate, whether measured or not.
static func cells_of(rules: CancelRules) -> int:
	return (rules.total() - 1) * K.size() * CancelRules.Contact.size()


func check(slot: StringName) -> void:
	var rules := CancelRules.new(slot, table)
	if weapon.slot(slot) == null:
		waiting += cells_of(rules)
		return
	for contact: CancelRules.Contact in CancelRules.Contact.values():
		for kind: CancelRules.Kind in K.values():
			_check_kind(rules, contact, kind)


func _check_kind(rules: CancelRules, contact: CancelRules.Contact, kind: CancelRules.Kind) -> void:
	var frame: int = 2
	while frame <= rules.total():
		var wanted: StringName = rules.answer(kind, frame, contact)
		var last: int = frame
		var must_wait: bool = wanted == CancelRules.NOTHING
		if must_wait:
			while last < rules.total() and rules.answer(kind, last + 1, contact) == CancelRules.NOTHING:
				last += 1
			wanted = rules.answer(kind, last + 1, contact)
		if not _can_measure(kind, wanted):
			waiting += last - frame + 1
		elif must_wait:
			_hammer(rules, contact, kind, frame, last)
		else:
			_press_once(rules, contact, kind, frame, wanted)
		frame = last + 1


## A press that nobody answers yet proves nothing, neither where it should act nor where it should wait.
func _can_measure(kind: CancelRules.Kind, wanted: StringName) -> bool:
	return kind not in unbuilt and (not wanted.begins_with("gs_") or weapon.slot(_slot_of(wanted)) != null)


static func _slot_of(id: StringName) -> StringName:
	return StringName(id.trim_prefix("gs_"))


func _press_once(rules: CancelRules, contact: CancelRules.Contact, kind: CancelRules.Kind, frame: int,
		wanted: StringName) -> void:
	if not _begin(rules, contact) or not _run_to(rules, frame):
		return
	# At 120 Hz every other cell is pressed in the second half of its frame.
	if ticks(1) > 1 and frame % 2 == 0:
		_step(rules)
	_press(kind)
	_step(rules)
	checked += 1
	if _seen != [wanted]:
		_report(rules, contact, kind, frame, "gave %s, expected %s" % [_seen, wanted])
	_check_contact(rules, contact, frame)


func _hammer(rules: CancelRules, contact: CancelRules.Contact, kind: CancelRules.Kind, first: int, last: int) -> void:
	if not _begin(rules, contact) or not _run_to(rules, first):
		return
	var limit: int = _bench.tick + MAX_TICKS
	while _bench.tick < limit:
		var frame: int = _next_frame(rules)
		if frame > last:
			break
		_press(kind)
		_step(rules)
		if not _seen.is_empty():
			_report(rules, contact, kind, frame, "gave %s although it has to wait until after %d" % [_seen, last])
			break
	checked += last - first + 1
	if _seen.is_empty():
		var wanted: StringName = rules.answer(kind, last + 1, contact)
		_press(kind)
		_step(rules)
		if _seen != ([] as Array[StringName] if wanted == CancelRules.NOTHING else [wanted] as Array[StringName]):
			_report(rules, contact, kind, last + 1, "gave %s, expected %s after waiting" % [_seen, wanted])
	_check_contact(rules, contact, last)


func _press(kind: CancelRules.Kind) -> void:
	_bench.source.tap(PRESSES[kind][0], PRESSES[kind][1])


func _step(rules: CancelRules) -> void:
	_seen.clear()
	_bench.step()
	if rules != null and rules.slot == CancelRules.PLUNGE and _landed_local < 0.0 and _bench.player.motor.grounded:
		_landed_local = _own_time()


## Everything back to the start, then the action as if a Light press had led to it.
func _begin(rules: CancelRules, contact: CancelRules.Contact) -> bool:
	var height: float = (PLUNGE_HEIGHT_M if rules.slot == CancelRules.PLUNGE else SKY_M) if rules.is_air else 0.0
	_reset(height, contact)
	if rules.is_air and rules.slot == CancelRules.PLUNGE:
		_target.global_position.y = 0.0
	_bench.player.set(&"weapon", _opener(rules.slot))
	_bench.source.tap(InputActions.LIGHT)
	_step(null)
	_bench.player.set(&"weapon", weapon)
	var wanted: Array[StringName] = [StringName("gs_" + rules.slot)]
	if _seen != wanted:
		_note("%s does not start, only %s" % [rules.slot, _seen])
		return false
	_start_local = _bench.starts[-1].local
	return true


func _reset(height: float, contact: CancelRules.Contact) -> void:
	for action: StringName in _bench.source._held.duplicate():
		_bench.source.release(action)
	_bench.player.call(&"revive", Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.0)))
	_target.global_position = Vector3(0.0, height, -DISTANCE_M)
	_target.clock.reset()
	_target.contact = contact
	_target.was_severed = false
	_landed_local = -1.0
	_bench.hits.clear()
	_bench.starts.clear()
	_bench.step(SETTLE_TICKS)
	_bench.source.buffer.clear()
	_target.global_position.y = _bench.player.global_position.y
	_contacts = 0


## The real weapon, but its opening attacks are the one under test. Strings and all other inputs see the real one again
## from the next tick on.
func _opener(slot: StringName) -> WeaponData:
	if not _openers.has(slot):
		var changed := WeaponData.new()
		changed.id = weapon.id
		changed.actions = weapon.actions.duplicate()
		changed.actions[&"l1"] = weapon.slot(slot)
		changed.actions[&"al1"] = weapon.slot(slot)
		_openers[slot] = changed
	return _openers[slot]


func _own_time() -> float:
	return _bench.local_time(PLAYER)


## Frame that the coming tick plays. Every finished fall of a plunge counts as its tabled Active.
func _next_frame(rules: CancelRules) -> int:
	var played: float = _own_time() - _start_local
	if rules.slot == CancelRules.PLUNGE and played >= rules.startup() - ActionRunner.EPSILON:
		if _landed_local < 0.0:
			return rules.startup() + 1
		played = rules.last_active() + _own_time() - _landed_local
	return floori(played + ActionRunner.EPSILON) + 1


func _run_to(rules: CancelRules, frame: int) -> bool:
	for _i: int in MAX_TICKS:
		if _next_frame(rules) >= frame:
			return true
		_step(rules)
		if not _seen.is_empty():
			_note("%s: %s without a press" % [rules.slot, _seen])
			return false
		if rules.slot == CancelRules.PLUNGE and frame <= rules.last_active() and _next_frame(rules) > rules.startup():
			return true
	_note("%s never reaches frame %d" % [rules.slot, frame])
	return false


## Without the contact it claims to have, a cell would prove nothing.
func _check_contact(rules: CancelRules, contact: CancelRules.Contact, frame: int) -> void:
	if frame <= rules.last_active():
		return
	var wanted: HitResult.Outcome = O.GUARDED if contact == CancelRules.Contact.GUARDED else O.HIT
	var is_right: bool = _bench.hits.is_empty() if contact == CancelRules.Contact.WHIFF else (
		not _bench.hits.is_empty() and _bench.hits[0].outcome == wanted)
	if not is_right:
		_note("%s: contact is not %s" % [rules.slot, CancelRules.Contact.find_key(contact)])


func _works_from_standing(kind: CancelRules.Kind) -> bool:
	_reset(0.0, CancelRules.Contact.HIT)
	_seen.clear()
	_press(kind)
	_bench.step()
	# Any other answer, such as the neutral heavy for Toward + Heavy, means that nobody has built it.
	return _seen.size() == 1 and _seen[0] == CancelRules.GROUND_ATTACKS.get(kind, _seen[0])


func _listen(player: CombatActor) -> void:
	player.connect(&"dash_started", func(_air: bool) -> void: _seen.append(CancelRules.DASHED))
	player.connect(&"guard_started", func() -> void: _seen.append(CancelRules.GUARDED))
	player.connect(&"jumped", func(_air: bool) -> void: _seen.append(CancelRules.JUMPED))
	_bench.director.context.action_started.connect(func(actor: CombatActor, action: ActionData) -> void:
		if actor == _bench.player and not _target.was_severed:
			_seen.append(action.id))
	_target.severed_now.connect(func() -> void: _seen.assign([CancelRules.SEVERED]))


func _report(rules: CancelRules, contact: CancelRules.Contact, kind: CancelRules.Kind, frame: int, what: String) -> void:
	_note("%s, %s, %s on frame %d: %s" % [
		rules.slot, CancelRules.Contact.find_key(contact).to_lower(), K.find_key(kind), frame, what])


func _note(finding: String) -> void:
	if finding not in findings:
		findings.append(finding)
