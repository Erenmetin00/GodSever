class_name EncounterPool extends RefCounted
## Enemies that were created before the fight and wait outside the scene tree (K-26).
##
## Outside, because then nothing can find them: no query, no lock, no tick. They have been in the tree once, so
## their _ready() is done and coming back costs only the entering. Nothing here is ever freed during a fight.

var _host: Node
var _scenes: Dictionary[Enemy, PackedScene] = {}
var _resting: Array[Enemy] = []


func _init(host: Node) -> void:
	_host = host


func prepare(scene: PackedScene) -> void:
	var enemy: Enemy = scene.instantiate() as Enemy
	_host.add_child(enemy)
	_host.remove_child(enemy)
	_scenes[enemy] = scene
	_resting.append(enemy)


## A rested enemy of this kind, new again and in the tree at `at` (world space). Null if there is none.
func take(scene: PackedScene, at: Transform3D) -> Enemy:
	for enemy: Enemy in _resting:
		if _scenes[enemy] == scene:
			_resting.erase(enemy)
			_host.add_child(enemy)
			enemy.respawn(at)
			return enemy
	return null


## Leaving the tree also makes the director, the lock and the feedback forget it.
func give_back(enemy: Enemy) -> void:
	enemy.leave_fight()
	if enemy.get_parent() == _host:
		_host.remove_child(enemy)
	_resting.append(enemy)


func resting_count() -> int:
	return _resting.size()


## Enemies in the tree are freed together with the host.
func free_resting() -> void:
	for enemy: Enemy in _resting:
		enemy.free()
	_resting.clear()
	_scenes.clear()
