class_name RealScenes extends RefCounted
## Loads the scenes under test while the test runs. With preload, one missing scene
## would stop the whole script from parsing and the tests would silently disappear.

const PLAYER := "res://scenes/player/player.tscn"
const CAMERA_COURSE := "res://scenes/test/camera_course.tscn"
const CAMERA_RIG := "res://scenes/camera/camera_rig.tscn"


static func instantiate(test: GutTest, path: String) -> Node:
	if not ResourceLoader.exists(path):
		test.fail_test("missing scene: " + path)
		return null
	var scene := load(path) as PackedScene
	if scene == null or not scene.can_instantiate():
		test.fail_test("cannot load scene: " + path)
		return null
	return scene.instantiate()


static func player(test: GutTest) -> CharacterBody3D:
	var node: Node = instantiate(test, PLAYER)
	if node == null:
		return null
	if not node is Player:
		test.fail_test("the root of player.tscn is not a Player")
		node.free()
		return null
	return node as CharacterBody3D
