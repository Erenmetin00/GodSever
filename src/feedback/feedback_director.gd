class_name FeedbackDirector extends Node3D
## Turns what the fight reports into sound, sparks, camera, rumble and flashes. Presentation only: it writes to
## no simulation object and uses no randomness of the fight, so removing it changes no result.
##
## Sounds and sparks start inside the tick. Camera and rumble wait for the next rendered frame, because of
## several contacts at once only the strongest may move them.

const TELEGRAPH_SCENE: PackedScene = preload("res://scenes/vfx/telegraph_view.tscn")
## State of the player in which a raised guard is heard.
const GUARD_STATE: StringName = &"guard"

@export var config: FeedbackConfig

var settings := FeedbackSettings.new()
## Callable() -> int and Callable(device, weak, strong, seconds), see Rumble.
var rumble_device_provider: Callable:
	set(value):
		_rumble.device_provider = value
	get:
		return _rumble.device_provider
var rumble_output: Callable:
	set(value):
		_rumble.output = value
	get:
		return _rumble.output

var _context: CombatContext
var _camera_rig: CameraRig
var _listener: CombatActor
var _rumble := Rumble.new()
var _flashes: FlashLimiter
var _cues: ActionCues
var _telegraphs: Dictionary[CombatActor, TelegraphView] = {}
## Strongest profile since the last rendered frame.
var _pending: ImpactFeedbackData
var _pending_kick: Vector2 = Vector2.ZERO

@onready var _sounds: SoundPlayer = $SoundPlayer
@onready var _impacts: ImpactPool = $ImpactPool


func _ready() -> void:
	_flashes = FlashLimiter.new(config.max_flashes_per_second)
	_cues = ActionCues.new(config, _sounds)


## Call after adding this node to the tree. `camera_rig` and `listener` may be null. Binding again replaces the old one.
func bind(context: CombatContext, camera_rig: CameraRig, listener: CombatActor) -> void:
	unbind()
	_context = context
	_camera_rig = camera_rig
	_listener = listener
	context.hit_resolved.connect(_on_hit_resolved)
	context.action_started.connect(_on_action_started)
	context.actor_added.connect(_on_actor_added)
	context.actor_removed.connect(_on_actor_removed)
	for actor: CombatActor in context.actors:
		_on_actor_added(actor)
	for link: Array in _listener_links():
		listener.connect(link[0], link[1])


func unbind() -> void:
	if _context == null:
		return
	_context.hit_resolved.disconnect(_on_hit_resolved)
	_context.action_started.disconnect(_on_action_started)
	_context.actor_added.disconnect(_on_actor_added)
	_context.actor_removed.disconnect(_on_actor_removed)
	for actor: CombatActor in _telegraphs.keys():
		_on_actor_removed(actor)
	for link: Array in _listener_links():
		if _listener.is_connected(link[0], link[1]):
			_listener.disconnect(link[0], link[1])
	_context = null
	_listener = null


func _process(delta: float) -> void:
	_flashes.advance(delta)
	_sounds.volume = settings.sound
	_cues.update()
	if _pending == null:
		return
	if is_instance_valid(_camera_rig) and settings.camera_motion > 0.0:
		_camera_rig.add_kick(_pending_kick * settings.camera_motion)
		_camera_rig.add_zoom(_pending.camera_zoom * settings.camera_motion, config.zoom_frames)
	_rumble.start(_pending, settings.rumble)
	_pending = null


func _on_hit_resolved(event: HitEvent) -> void:
	var is_on_listener: bool = event.defender == _listener
	var profile: ImpactFeedbackData = config.profile_for(event, is_on_listener)
	if profile == null:
		return
	_sounds.volume = settings.sound
	_sounds.play(profile.sound, event.position)
	_show_impact(event, profile)
	# Combat Design 6.2: later hits of one action move neither camera nor gamepad.
	var is_involved: bool = is_on_listener or event.attacker == _listener
	if is_involved and not event.request.is_later_hit:
		_remember_strongest(profile, event.direction)


func _show_impact(event: HitEvent, profile: ImpactFeedbackData) -> void:
	var style: ImpactStyle = config.styles.get(profile.sound)
	if style == null:
		return
	var size: float = profile.spark_scale * (config.later_hit_scale if event.request.is_later_hit else 1.0)
	var brightness: float = settings.flashes
	if brightness > 0.0 and not _flashes.request():
		brightness *= config.dimmed_flash
	var defender: CombatActor = event.defender
	var is_standing: bool = defender.motor == null or defender.motor.grounded
	var is_dodge: bool = event.result.outcome == HitResult.Outcome.PERFECT_DODGE
	var place: Vector3 = defender.global_position + Vector3.UP * 0.95 if is_dodge else event.position
	_impacts.play(style, place, _spark_direction(event), profile.spark_color, size, brightness,
			defender.global_position.y if is_standing else NAN)
	var body: ActorBodyView = _body_view_of(defender)
	if body != null and style.body_flash * brightness > 0.0:
		body.flash(style.body_flash * brightness)


## Along the weapon; a blocked blow throws its sparks back at the attacker.
func _spark_direction(event: HitEvent) -> Vector3:
	if event.result.outcome not in [HitResult.Outcome.GUARDED, HitResult.Outcome.PERFECT_PARRY]:
		return event.direction
	var back: Vector3 = event.attacker.global_position - event.defender.global_position
	back.y = 0.0
	return (back.normalized() + Vector3.UP * 0.5).normalized()


func _remember_strongest(profile: ImpactFeedbackData, direction: Vector3) -> void:
	if _pending != null and FeedbackConfig.strength(profile) <= FeedbackConfig.strength(_pending):
		return
	_pending = profile
	_pending_kick = profile.camera_kick_deg
	if is_instance_valid(_camera_rig):
		# The picture is knocked to the side the weapon travels to.
		var right: Vector3 = _camera_rig.view_forward().cross(Vector3.UP).normalized()
		_pending_kick.y *= clampf(direction.dot(right) * 1.5, -1.0, 1.0)


func _on_action_started(actor: CombatActor, action: ActionData) -> void:
	_sounds.volume = settings.sound
	_cues.begin(actor, action, _is_enemy(actor))


func _on_actor_added(actor: CombatActor) -> void:
	if not _is_enemy(actor) or actor in _telegraphs:
		return
	var view: TelegraphView = TELEGRAPH_SCENE.instantiate()
	view.setup(actor)
	add_child(view)
	_telegraphs[actor] = view
	actor.died.connect(_on_enemy_died.bind(actor))


func _on_actor_removed(actor: CombatActor) -> void:
	_cues.forget(actor)
	if actor not in _telegraphs:
		return
	_telegraphs[actor].queue_free()
	_telegraphs.erase(actor)
	actor.died.disconnect(_on_enemy_died)


func _on_enemy_died(actor: CombatActor) -> void:
	_sounds.play(config.enemy_death, actor.global_position + Vector3.UP)


func _is_enemy(actor: CombatActor) -> bool:
	return actor.team != (_listener.team if is_instance_valid(_listener) else CombatActor.Team.PLAYER)


func _body_view_of(actor: CombatActor) -> ActorBodyView:
	for node: Node in actor.find_children("*", "Node", true, false):
		if node is ActorBodyView:
			return node
	return null


## Movement sounds. Signals the listener does not have are left out.
func _listener_links() -> Array[Array]:
	if not is_instance_valid(_listener):
		return []
	var links: Array[Array] = [
		[&"jumped", _on_jumped], [&"landed", _on_landed],
		[&"dash_started", _on_dash_started], [&"state_changed", _on_state_changed],
	]
	return links.filter(func(link: Array) -> bool: return _listener.has_signal(link[0]))


func _on_jumped(_is_air_jump: bool) -> void:
	_sounds.play(config.jump, _listener.global_position)


func _on_landed() -> void:
	_sounds.play(config.land, _listener.global_position)


func _on_dash_started(_is_air_dash: bool) -> void:
	_sounds.play(config.dash, _listener.global_position)


func _on_state_changed(_previous: StringName, current: StringName) -> void:
	if current == GUARD_STATE:
		_sounds.play(config.guard_up, _listener.global_position + Vector3.UP)
