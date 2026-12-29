extends GutHookScript
## Keeps one harmless engine warning from failing random tests.
##
## With --fixed-fps the physics steps follow each other so fast that Jolt sometimes
## reports "job system exceeded the maximum number of jobs", waits and continues.
## GUT counts every engine warning as a failure, which made about every third run red.
## Only this warning is ignored, recognised by its source; the runner prints how often.

const SOURCE_FILE := "jolt_job_system.cpp"
const SOURCE_FUNCTION := "CreateJob"


func run() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	# Tests resume from these two signals. This connection is older, so it runs first.
	tree.physics_frame.connect(_forgive_job_warnings)
	tree.process_frame.connect(_forgive_job_warnings)


func _forgive_job_warnings() -> void:
	var errors: Array = gut.error_tracker.get_current_test_errors()
	for error: GutTrackedError in errors:
		if error.file.ends_with(SOURCE_FILE) and error.function == SOURCE_FUNCTION:
			error.handled = true
