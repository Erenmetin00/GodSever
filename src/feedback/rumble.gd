class_name Rumble extends RefCounted
## Vibration of the gamepad that was used last. Devices belong to the input folder, so both ends are callables.

## Callable() -> int, device number or -1 if keyboard and mouse were used last.
var device_provider: Callable
## Callable(device: int, weak: float, strong: float, seconds: float), like Input.start_joy_vibration.
var output: Callable


## Returns true if a vibration was sent.
func start(profile: ImpactFeedbackData, share: float) -> bool:
	var weak: float = clampf(profile.rumble_weak * share, 0.0, 1.0)
	var strong: float = clampf(profile.rumble_strong * share, 0.0, 1.0)
	if profile.rumble_frames <= 0.0 or (weak <= 0.0 and strong <= 0.0):
		return false
	if not device_provider.is_valid() or not output.is_valid():
		return false
	var device: int = device_provider.call()
	if device < 0:
		return false
	output.call(device, weak, strong, CombatClock.frames_to_seconds(profile.rumble_frames))
	return true
