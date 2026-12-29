class_name FeedbackDirector extends Node3D
## Turns what the fight reports into sound, sparks, camera, rumble and flashes. Presentation only: it writes to
## no simulation object and uses no randomness of the fight, so removing it changes no result.
##
## Sounds and sparks start inside the tick. Camera and rumble wait for the next rendered frame, because of
## several contacts at once only the strongest may move them.

const TELEGRAPH_SCENE: PackedScene = preload("res://scenes/vfx/telegraph_view.tscn")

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
var _defiance: Defiance
var _rumble := Rumble.new()
var _flashes: FlashLimiter
var _cues: ActionCues
var _player_cues: PlayerCues
var _telegraphs: Dictionary[CombatActor, TelegraphView] = {}
## Made before the fight and used again: making one costs a noticeable part of a tick.
var _spare_telegraphs: Array[TelegraphView] = []
## Strongest profile since the last rendered frame.
var _pending: ImpactFeedbackData
var _pending_kick: Vector2 = Vector2.ZERO

@onready var _sounds: SoundPlayer = $SoundPlayer
@onready var _impacts: ImpactPool = $ImpactPool


func _ready() -> void:
	_flashes = FlashLimiter.new(config.max_flashes_per_second)
	_cues = ActionCues.new(config, _sounds)
	_player_cues = PlayerCues.new(config, _sounds)
	_player_cues.happened.connect(_on_player_event)
	for i: int in config.spare_telegraphs:
		_spare_telegraphs.append(_new_telegraph())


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
	context.severed.connect(_on_severed)
	for actor: CombatActor in context.actors:
		_on_actor_added(actor)
	_player_cues.bind(listener)


## Optional: a sound for every rank that is reached. Null ends it.
func bind_defiance(defiance: Defiance) -> void:
	if _defiance != null:
		_defiance.rank_changed.disconnect(_on_rank_changed)
	_defiance = defiance
	if defiance != null:
		defiance.rank_changed.connect(_on_rank_changed)


func unbind() -> void:
	if _context == null:
		return
	_context.hit_resolved.disconnect(_on_hit_resolved)
	_context.action_started.disconnect(_on_action_started)
	_context.actor_added.disconnect(_on_actor_added)
	_context.actor_removed.disconnect(_on_actor_removed)
	_context.severed.disconnect(_on_severed)
	for actor: CombatActor in _telegraphs.keys():
		_on_actor_removed(actor)
	_player_cues.bind(null)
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
		_camera_rig.add_zoom(_pending.camera_zoom * settings.camera_motion, config.zoom_frames_of(_pending))
	_rumble.start(_pending, settings.rumble)
	_pending = null


func _on_hit_resolved(event: HitEvent) -> void:
	var is_on_listener: bool = event.defender == _listener
	var profile: ImpactFeedbackData = config.profile_for(event, is_on_listener)
	if profile == null:
		return
	_play(profile.sound, event.position)
	_show_hit(event, profile)
	# Combat Design 6.2: later hits of one action move neither camera nor gamepad.
	var is_involved: bool = is_on_listener or event.attacker == _listener
	if is_involved and not event.request.is_later_hit:
		_remember_strongest(profile, event.direction)


## The victim is still there: it dies in the same tick and lies on the ground for a while.
func _on_severed(attacker: CombatActor, victim: CombatActor) -> void:
	var profile: ImpactFeedbackData = config.sever_hit
	if profile == null:
		return
	var place: Vector3 = victim.global_position + Vector3.UP * PlayerCues.CHEST_M
	var direction: Vector3 = (victim.global_position - attacker.global_position).normalized() + Vector3.DOWN * 0.5
	_play(profile.sound, place)
	var brightness: float = _show_impact(profile, place, direction, _ground_below(victim))
	_flash_body(victim, profile, brightness)
	if attacker == _listener:
		_remember_strongest(profile, direction)


func _on_player_event(profile: ImpactFeedbackData, place: Vector3, direction: Vector3, ground_y: float) -> void:
	_play(profile.sound, place)
	_show_impact(profile, place, direction, ground_y)
	_remember_strongest(profile, direction)


func _on_rank_changed(previous: int, current: int) -> void:
	if current > previous and is_instance_valid(_listener):
		_play(config.rank_up, _listener.global_position + Vector3.UP * PlayerCues.CHEST_M)


func _play(sound: StringName, place: Vector3) -> void:
	_sounds.volume = settings.sound
	_sounds.play(sound, place)


func _show_hit(event: HitEvent, profile: ImpactFeedbackData) -> void:
	var defender: CombatActor = event.defender
	var is_dodge: bool = event.result.outcome == HitResult.Outcome.PERFECT_DODGE
	var place: Vector3 = defender.global_position + Vector3.UP * 0.95 if is_dodge else event.position
	var share: float = config.later_hit_scale if event.request.is_later_hit else 1.0
	var brightness: float = _show_impact(profile, place, _spark_direction(event), _ground_below(defender), share)
	_flash_body(defender, profile, brightness)


## Returns the brightness that the limits for flashes allow. Looks without a bright moment do not use them up.
func _show_impact(profile: ImpactFeedbackData, place: Vector3, direction: Vector3, ground_y: float,
		share: float = 1.0) -> float:
	var style: ImpactStyle = config.styles.get(profile.sound)
	if style == null:
		return 0.0
	var brightness: float = settings.flashes
	if brightness > 0.0 and style.core != ImpactStyle.Core.NONE and not _flashes.request():
		brightness *= config.dimmed_flash
	_impacts.play(style, place, direction, profile.spark_color, profile.spark_scale * share, brightness, ground_y)
	return brightness


func _flash_body(actor: CombatActor, profile: ImpactFeedbackData, brightness: float) -> void:
	var style: ImpactStyle = config.styles.get(profile.sound)
	var body: ActorBodyView = _body_view_of(actor)
	if style != null and body != null and style.body_flash * brightness > 0.0:
		body.flash(style.body_flash * brightness)


func _ground_below(actor: CombatActor) -> float:
	return actor.global_position.y if actor.motor == null or actor.motor.grounded else NAN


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
	var view: TelegraphView = _new_telegraph() if _spare_telegraphs.is_empty() else _spare_telegraphs.pop_back()
	view.setup(actor)
	_telegraphs[actor] = view
	actor.died.connect(_on_enemy_died.bind(actor))


func _new_telegraph() -> TelegraphView:
	var view: TelegraphView = TELEGRAPH_SCENE.instantiate()
	add_child(view)
	return view


func _on_actor_removed(actor: CombatActor) -> void:
	_cues.forget(actor)
	if actor not in _telegraphs:
		return
	_telegraphs[actor].setup(null)
	_spare_telegraphs.append(_telegraphs[actor])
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
