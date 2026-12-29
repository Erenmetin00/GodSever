class_name CombatKit extends RefCounted
## The parts under test. The same cases run with the real scenes and components and with small reference fakes.

const PLAYER := "res://scenes/player/player.tscn"
const ENEMIES := "res://scenes/enemies/%s.tscn"
const WEAPON := "res://data/weapons/greatsword/weapon_greatsword.tres"
const CONFIG := "res://data/combat/defense_config.tres"

var is_reference: bool = false
## Why something could not be created. A test must fail with it instead of skipping.
var problems: Array[String] = []
## Callable(HitScanner) and Callable() -> CombatDirector, for planted mistakes.
var spoil_scanner: Callable
var spoiled_director: Callable


static func game() -> CombatKit:
	return CombatKit.new()


static func fakes() -> CombatKit:
	var kit := CombatKit.new()
	kit.is_reference = true
	return kit


func config() -> DefenseConfig:
	return load(CONFIG) as DefenseConfig


func director() -> CombatDirector:
	var result: CombatDirector
	if spoiled_director.is_valid():
		result = spoiled_director.call()
	else:
		result = ReferenceDirector.new() if is_reference else CombatDirector.new()
	result.defense_config = config()
	return result


func scanner() -> HitScanner:
	var result: HitScanner = ReferenceScanner.new() if is_reference else HitScanner.new()
	if spoil_scanner.is_valid():
		spoil_scanner.call(result)
	return result


func defense() -> DefenseComponent:
	var result: DefenseComponent = ReferenceDefense.new() if is_reference else DefenseComponent.new()
	result.config = config()
	return result


func weapon() -> WeaponData:
	if is_reference:
		return ReferenceWeapon.greatsword()
	if not ResourceLoader.exists(WEAPON):
		problems.append("missing: " + WEAPON)
		return null
	return load(WEAPON) as WeaponData


func player() -> CombatActor:
	if is_reference:
		return ReferenceFighter.create(self)
	var actor: CombatActor = _actor(PLAYER)
	if actor != null and actor.get(&"weapon") == null and weapon() != null:
		actor.set(&"weapon", weapon())
	return actor


## levy, training_dummy or sparring_dummy.
func enemy(name: String) -> CombatActor:
	return ReferenceEnemy.create(self, name) if is_reference else _actor(ENEMIES % name)


## Hits when told to; everything else about it is under control of the test.
func probe() -> ProbeActor:
	return ProbeActor.create(self)


func _actor(path: String) -> CombatActor:
	if not ResourceLoader.exists(path):
		problems.append("missing: " + path)
		return null
	var scene := load(path) as PackedScene
	var node: Node = scene.instantiate() if scene != null and scene.can_instantiate() else null
	if node is CombatActor:
		return node as CombatActor
	problems.append("%s: root is no CombatActor" % path)
	if node != null:
		node.free()
	return null
