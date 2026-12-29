class_name CrowdCensus extends RefCounted
## What really took part in a crowd benchmark, so that a cheap run is never taken for the real thing.

const FEEDBACK_FOLDERS: Array[String] = ["src/feedback/", "src/vfx/", "src/audio/", "src/ui/"]


## Scene -> how many are in the fight now.
static func enemy_kinds(director: CombatDirector, player: CombatActor) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	if director == null or player == null:
		return result
	for enemy: CombatActor in director.context.opponents_of(player):
		var kind: String = enemy.scene_file_path.get_file().get_basename()
		result[kind] = result.get(kind, 0) + 1
	return result


static func animation_trees(root: Node) -> int:
	return root.find_children("*", "AnimationTree", true, false).filter(
		func(tree: Node) -> bool: return (tree as AnimationTree).active).size()


static func feedback_scripts(root: Node) -> Array[String]:
	var result: Array[String] = []
	for node: Node in root.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script == null:
			continue
		var path: String = script.resource_path.trim_prefix("res://")
		if path not in result and FEEDBACK_FOLDERS.any(func(folder: String) -> bool: return path.begins_with(folder)):
			result.append(path)
	return result
