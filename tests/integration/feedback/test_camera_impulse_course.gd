extends "res://tests/integration/camera/test_camera_course.gd"
## The whole camera course again while kicks and zooms run all the time. The camera must stay out of geometry.

const KICKS: Array[Vector2] = [Vector2(2.0, 0.0), Vector2(-2.0, 0.0), Vector2(0.0, 2.0), Vector2(0.0, -2.0), Vector2(-1.4, 1.4)]


## Runs for every checked position, so every place is seen with a different disturbance.
func _check(pivot: Vector3, label: String, violations: Array[String]) -> void:
	super(pivot, label, violations)
	rig.add_kick(KICKS[checked % KICKS.size()])
	rig.add_zoom(0.04, 20.0)


func test_the_disturbance_is_really_there() -> void:
	target.global_position = course.points()[0].global_position
	rig.snap()
	rig.add_kick(Vector2(2.0, 0.0))
	rig.add_zoom(0.04, 20.0)
	rig.update_rig(2.0 / 60.0)
	assert_almost_eq(camera.rotation_degrees.x, 2.0, 0.1)
	assert_almost_eq(camera.fov, 90.0 * 0.96, 0.01)
