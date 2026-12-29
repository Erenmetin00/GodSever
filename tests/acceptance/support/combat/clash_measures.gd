class_name ClashMeasures extends FightMeasures
## Contacts between two probes: trades and tunnelling. Needs no player, only scanner, resolver and director.

const SPEED: float = 5.0


## Both strike on the same tick. `swapped` changes the order in the tree and in the director.
func trade(power: float, swapped: bool) -> Array[String]:
	var bench: CombatBench = _new_bench()
	var order: Array[StringName] = [&"left", &"right"]
	if swapped:
		order.reverse()
	for actor_name: StringName in order:
		var probe: ProbeActor = kit.probe()
		probe.team = CombatActor.Team.PLAYER if actor_name == &"left" else CombatActor.Team.ENEMY
		bench.add(probe, actor_name, Vector3(-1.0 if actor_name == &"left" else 1.0, 0.0, 0.0), 0.0)
	if await _settled(bench, true, false) == null:
		return finish()
	for actor: CombatActor in bench.director.context.actors:
		actor.health.maximum = 100.0
		actor.health.refill()
		(actor as ProbeActor).attack(ProbeActor.blast(5, HitData.AttackClass.NORMAL, HitData.Reaction.STUMBLE, power))
	var fighters: Array[CombatActor] = bench.director.context.actors.duplicate()
	bench.step(ticks(20))
	expect(bench.hits.size(), 2, "contacts")
	for actor: CombatActor in fighters:
		expect(actor.health.current, maxf(100.0 - power, 0.0), "%s: health" % actor.name)
	return finish()


## A swing over a wide arc against capsules all around, normal and at five times the speed.
func arc(speed: float) -> Array[String]:
	for degrees: int in range(-60, 61, 15):
		for distance: float in [0.9, 1.6, 2.3]:
			await _swing_once(thin_arc(), speed, degrees, distance, 1)
	# In reach but outside the arc, and in the arc but out of reach.
	await _swing_once(thin_arc(), speed, 180, 1.6, 0)
	await _swing_once(thin_arc(), speed, 0, 3.4, 0)
	return finish()


## Every action of the weapon once at five times the speed: one contact per hit group.
func weapon_actions(speed: float) -> Array[String]:
	var weapon: WeaponData = kit.weapon()
	if weapon == null:
		return finish()
	for slot: StringName in WeaponBible.PHASE_2_SLOTS:
		var action: ActionData = weapon.slot(slot)
		if action == null:
			findings.append("%s is missing" % slot)
			continue
		var groups: Dictionary[int, bool] = {}
		for hit: HitData in action.hits:
			groups[hit.group] = true
		await _swing_once(action, speed, 0, 1.6, groups.size())
	return finish()


func _swing_once(action: ActionData, speed: float, degrees: int, distance: float, expected: int) -> void:
	var bench: CombatBench = _new_bench()
	var attacker: ProbeActor = kit.probe()
	attacker.team = CombatActor.Team.PLAYER
	attacker.speed = speed
	bench.add(attacker, &"attacker", Vector3.ZERO, 0.0)
	bench.add(kit.probe(), &"target", Vector3(0.0, 0.0, -distance).rotated(Vector3.UP, deg_to_rad(degrees)))
	if await _settled(bench, true, true) == null:
		return
	attacker.attack(action)
	bench.step(ticks(action.total_frames() + 20))
	expect(bench.hits.size(), expected, "%s at %.0fx speed, target %d degrees, %.1f m: contacts" % [
		action.id, speed, degrees, distance])
	drop(bench)


## 160 degrees within 4 frames with a blade of 10 cm. At five times the speed all of it passes in one tick.
static func thin_arc() -> ActionData:
	var action := ActionData.new()
	action.id = &"thin_arc"
	action.startup_frames = 11
	action.active_frames = 4
	action.recovery_frames = 10
	var hit := HitData.new()
	hit.first_frame = 12
	hit.last_frame = 15
	hit.power = 10.0
	action.hits = [hit]
	var path := HitPathData.new()
	for i: int in 9:
		path.frames.append(11.0 + i * 0.5)
		path.grips.append(Vector3(0.0, 1.0, 0.0))
		path.directions.append(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-80.0 + i * 20.0)))
	path.length_m = 2.4
	path.radius_m = 0.05
	action.path = path
	return action
