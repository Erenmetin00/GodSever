extends "res://tests/acceptance/support/camera_course_cases.gd"
## The real rig in the real course.


func make_course() -> Node3D:
	return RealScenes.instantiate(self, RealScenes.CAMERA_COURSE) as Node3D


func make_rig(course: Node3D) -> Node3D:
	# The rig may be a scene of its own or, if there is none, just the script.
	var rig: CameraRig
	if ResourceLoader.exists(RealScenes.CAMERA_RIG):
		rig = RealScenes.instantiate(self, RealScenes.CAMERA_RIG) as CameraRig
	else:
		rig = CameraRig.new()
	if rig == null:
		return null
	rig.config = load("res://data/camera/camera_config.tres") as CameraConfig
	rig.target = Node3D.new()
	course.add_child(rig.target)
	course.add_child(rig)
	return rig
