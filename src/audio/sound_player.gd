class_name SoundPlayer extends Node3D
## Plays sound events in the world with a fixed number of voices. Own random numbers, never those of the fight.

const TELEGRAPH_BUS: StringName = &"Telegraph"
## Full volume at about the distance of the camera from the fight.
const UNIT_SIZE_M: float = 5.0
const MAX_DISTANCE_M: float = 45.0
## Above the audible range: switches the engine's distance filter off, which would dull telegraphs.
const NO_FILTER_HZ: float = 20500.0

@export var bank: SoundBank
@export var voice_count: int = 24

## 0..1, accessibility. 0 plays nothing at all.
var volume: float = 1.0

var _voices: Array[AudioStreamPlayer3D] = []
var _ids: Array[StringName] = []
var _started: PackedFloat64Array = []
var _last_stream: Dictionary[StringName, int] = {}
var _last_time: Dictionary[StringName, float] = {}
var _time: float = 0.0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	for index: int in voice_count:
		var voice := AudioStreamPlayer3D.new()
		voice.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		voice.unit_size = UNIT_SIZE_M
		voice.max_db = 0.0
		voice.max_distance = MAX_DISTANCE_M
		voice.attenuation_filter_cutoff_hz = NO_FILTER_HZ
		add_child(voice)
		_voices.append(voice)
		_ids.append(&"")
		_started.append(0.0)


func _process(delta: float) -> void:
	_time += delta


## Returns false if nothing was started: unknown, muted, too soon after the last one or no voice left.
func play(id: StringName, at: Vector3) -> bool:
	var event: SoundEvent = bank.find(id) if bank != null else null
	if event == null or event.streams.is_empty() or volume <= 0.0:
		return false
	var gap: float = CombatClock.frames_to_seconds(event.min_gap_frames)
	if _time - _last_time.get(id, -INF) < gap:
		return false
	var slot: int = _free_slot(id, event)
	if slot < 0:
		return false
	_last_time[id] = _time
	_ids[slot] = id
	_started[slot] = _time
	_start(_voices[slot], event, _next_stream(id, event), at)
	return true


func playing_voices(id: StringName) -> int:
	var count: int = 0
	for slot: int in _voices.size():
		if _ids[slot] == id and _voices[slot].playing:
			count += 1
	return count


func _start(voice: AudioStreamPlayer3D, event: SoundEvent, stream: AudioStream, at: Vector3) -> void:
	voice.stop()
	voice.stream = stream
	voice.bus = event.bus
	voice.volume_db = event.volume_db + linear_to_db(volume)
	voice.pitch_scale = 1.0 + _random.randf_range(-event.pitch_spread, event.pitch_spread)
	voice.global_position = at
	voice.play()


## Never the same recording twice in a row, because repetition is what makes sounds feel cheap.
func _next_stream(id: StringName, event: SoundEvent) -> AudioStream:
	var count: int = event.streams.size()
	var index: int = _random.randi_range(0, count - 1)
	if count > 1 and index == _last_stream.get(id, -1):
		index = (index + _random.randi_range(1, count - 1)) % count
	_last_stream[id] = index
	return event.streams[index]


func _free_slot(id: StringName, event: SoundEvent) -> int:
	if playing_voices(id) >= event.max_voices:
		return _oldest(func(slot: int) -> bool: return _ids[slot] == id)
	for slot: int in _voices.size():
		if not _voices[slot].playing:
			return slot
	# Telegraphs may take any voice but never lose one.
	return _oldest(func(slot: int) -> bool: return _voices[slot].bus != TELEGRAPH_BUS)


func _oldest(is_allowed: Callable) -> int:
	var found: int = -1
	for slot: int in _voices.size():
		if _voices[slot].playing and is_allowed.call(slot) and (found < 0 or _started[slot] < _started[found]):
			found = slot
	return found
