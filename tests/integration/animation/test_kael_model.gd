extends GutTest
## Size, direction, skeleton and budget of the G1 Kael.

const SOCKETS: Array[StringName] = [&"weapon_r", &"weapon_l", &"back", &"hip_l", &"chest_fx", &"lock_on"]
## Asset Pipeline 5, Performance Budget 4.
const MAX_BONES: int = 90
const MAX_TRIANGLES: int = 60000
const MAX_MATERIALS: int = 5

var model: Node3D
var skeleton: Skeleton3D
var body: MeshInstance3D


func before_each() -> void:
	model = (load("res://assets/characters/kael/kael.glb") as PackedScene).instantiate() as Node3D
	add_child_autofree(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	body = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D


func test_is_1_85_m_tall_and_stands_on_the_origin() -> void:
	var bounds: AABB = body.global_transform * body.mesh.get_aabb()
	assert_almost_eq(bounds.end.y, 1.85, 0.015)
	assert_almost_eq(bounds.position.y, 0.0, 0.005)


func test_faces_positive_z_and_the_scene_turns_it_once() -> void:
	var toes: Vector3 = _rest(&"LeftToes").origin - _rest(&"LeftFoot").origin
	assert_gt(toes.z, 0.1)
	assert_gt(_rest(&"LeftHand").origin.x, 0.5, "his left is +X when he looks along +Z")
	var scene: Node3D = (load("res://scenes/characters/kael.tscn") as PackedScene).instantiate() as Node3D
	assert_almost_eq((scene.get_node("Model") as Node3D).basis * Vector3.BACK, Vector3.FORWARD, Vector3.ONE * 0.0001)
	scene.free()


func test_bones_are_named_like_the_humanoid_profile() -> void:
	var profile := SkeletonProfileHumanoid.new()
	assert_lte(skeleton.get_bone_count(), MAX_BONES)
	for i: int in skeleton.get_bone_count():
		var bone: StringName = skeleton.get_bone_name(i)
		if bone not in SOCKETS:
			assert_ne(profile.find_bone(bone), -1, bone)
			var parent: int = skeleton.get_bone_parent(i)
			var wanted: StringName = profile.get_bone_parent(profile.find_bone(bone))
			assert_eq(StringName(skeleton.get_bone_name(parent)) if parent >= 0 else &"", wanted, "parent of %s" % bone)
	for i: int in profile.bone_size:
		if profile.is_required(i):
			assert_ne(skeleton.find_bone(profile.get_bone_name(i)), -1, "required: %s" % profile.get_bone_name(i))


func test_has_all_sockets() -> void:
	for socket: StringName in SOCKETS:
		assert_ne(skeleton.find_bone(socket), -1, socket)
	assert_gt(_rest(&"back").origin.z, -1.0)
	assert_lt(_rest(&"back").origin.z, 0.0, "behind him")
	assert_gt(_rest(&"chest_fx").origin.z, 0.0, "in front of him")
	assert_gt(_rest(&"hip_l").origin.x, 0.0, "on his left")


func test_stays_in_the_budget() -> void:
	var triangles: int = 0
	for surface: int in body.mesh.get_surface_count():
		triangles += body.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size() / 3
	gut.p("Kael: %d triangles, %d materials, %d bones" % [triangles, body.mesh.get_surface_count(), skeleton.get_bone_count()])
	assert_between(triangles, 500, MAX_TRIANGLES)
	assert_lte(body.mesh.get_surface_count(), MAX_MATERIALS)


func _rest(bone: StringName) -> Transform3D:
	return model.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(bone))
