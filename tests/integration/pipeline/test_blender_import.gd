extends GutTest
## Phase 1 acceptance 7: size, direction and animation survive Blender -> glb -> Godot.

const FIGURE: String = "res://assets/test/pipeline_test_figure.glb"
const CLIP: String = "kael_test_wave"

var figure: Node3D
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var player: AnimationPlayer


func before_each() -> void:
	figure = (load(FIGURE) as PackedScene).instantiate() as Node3D
	add_child_autofree(figure)
	skeleton = figure.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	mesh = figure.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	player = figure.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer


func _bounds() -> AABB:
	return mesh.global_transform * mesh.mesh.get_aabb()


func test_height_is_1_85_m_and_origin_is_between_the_feet() -> void:
	assert_almost_eq(_bounds().size.y, 1.85, 0.001)
	assert_almost_eq(_bounds().position.y, 0.0, 0.001)
	assert_almost_eq(_bounds().get_center().x, 0.0, 0.001)


func test_figure_faces_positive_z() -> void:
	# The arrow is the only part that reaches 0.6 m from the body.
	assert_almost_eq(_bounds().end.z, 0.60, 0.001)
	assert_gt(_bounds().position.z, -0.2)


func test_left_arm_is_on_the_figures_left() -> void:
	# Facing +Z with Y up, the figure's own left is +X.
	assert_gt(_bone_position("LeftUpperArm").x, 0.1)
	assert_lt(_bone_position("RightUpperArm").x, -0.1)


func test_skeleton_names_match_the_humanoid_profile() -> void:
	var profile := SkeletonProfileHumanoid.new()
	assert_eq(skeleton.get_bone_count(), 11)
	for i: int in skeleton.get_bone_count():
		assert_ne(profile.find_bone(skeleton.get_bone_name(i)), -1, skeleton.get_bone_name(i))


func test_skin_is_bound() -> void:
	assert_not_null(mesh.skin)


func test_clip_length_and_motion() -> void:
	assert_true(player.has_animation(CLIP), str(player.get_animation_list()))
	assert_almost_eq(player.get_animation(CLIP).length, 1.0, 0.001)
	player.play(CLIP)
	player.seek(0.0, true)
	var rest: Vector3 = _bone_position("LeftLowerArm")
	player.seek(0.5, true)
	var raised: Vector3 = _bone_position("LeftLowerArm")
	assert_gt(raised.y - rest.y, 0.3, "elbow rises when the arm swings 120 degrees")
	assert_almost_eq(_bone_position("RightLowerArm").y, 1.18, 0.001, "right arm stays still")


func _bone_position(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
