class_name FeedbackConfig extends Resource
## Which feedback belongs to which result. Values live in data/combat/feedback/feedback_config.tres.

@export_group("Profiles")
## For hits whose data names no profile.
@export var fallback: ImpactFeedbackData
@export var guard: ImpactFeedbackData
@export var guard_break: ImpactFeedbackData
@export var parry: ImpactFeedbackData
@export var perfect_dodge: ImpactFeedbackData
@export var player_hit: ImpactFeedbackData
## The shield of an enemy holds, and gives way.
@export var shield: ImpactFeedbackData
@export var shield_break: ImpactFeedbackData
## A stance such as GS-WA swallowed the blow.
@export var absorb: ImpactFeedbackData
## One per charge level, first level first.
@export var charge_levels: Array[ImpactFeedbackData]
@export var plunge_land: ImpactFeedbackData
@export var sever_start: ImpactFeedbackData
## The moment the victim is cut.
@export var sever_hit: ImpactFeedbackData
## Sound id of the profile -> how the impact looks.
@export var styles: Dictionary[StringName, ImpactStyle]
@export_group("Sounds")
@export var swing_light: StringName
@export var swing_heavy: StringName
@export var swing_aerial: StringName
## Actions with at least this stagger swing heavily.
@export var heavy_stagger: float
@export var telegraphs: Dictionary[HitData.AttackClass, StringName]
@export var enemy_death: StringName
@export var dash: StringName
@export var jump: StringName
@export var land: StringName
@export var guard_up: StringName
@export var rank_up: StringName
@export_group("Limits")
@export var zoom_frames: float
## Sound id of the profile -> frames, where the zoom has to last longer.
@export var long_zooms: Dictionary[StringName, float]
## Bright flashes per second (Art Direction 6); further ones are dimmed to `dimmed_flash`.
@export var max_flashes_per_second: int
## Telegraphs made in advance, one per enemy that may be in the fight at once.
@export var spare_telegraphs: int
@export var dimmed_flash: float
## Sparks and flashes of later hits of one action.
@export var later_hit_scale: float


## The profile of a resolved contact, null if it gets no feedback.
func profile_for(event: HitEvent, is_on_listener: bool) -> ImpactFeedbackData:
	match event.result.outcome:
		HitResult.Outcome.PERFECT_DODGE:
			return perfect_dodge
		HitResult.Outcome.PERFECT_PARRY:
			return parry
		HitResult.Outcome.GUARDED:
			return _shield_profile(event.result) if event.result.guard_damage > 0.0 else guard
		HitResult.Outcome.GUARD_BROKEN:
			return shield_break if event.result.guard_damage > 0.0 else guard_break
		HitResult.Outcome.HIT:
			if event.result.was_absorbed:
				return absorb
			if is_on_listener:
				return player_hit
			var own: ImpactFeedbackData = event.request.hit.feedback
			return own if own != null else fallback
	return null


## The owner of the shield adds the reaction when the blow took the rest of its guard value.
func _shield_profile(result: HitResult) -> ImpactFeedbackData:
	return shield_break if result.reaction == HitData.Reaction.GUARD_BREAK else shield


func zoom_frames_of(profile: ImpactFeedbackData) -> float:
	return long_zooms.get(profile.sound, zoom_frames)


func swing_for(action: ActionData) -> StringName:
	if action.hits.is_empty():
		return &""
	if action.is_air:
		return swing_aerial
	return swing_heavy if strongest_stagger(action) >= heavy_stagger else swing_light


static func strongest_stagger(action: ActionData) -> float:
	var strongest: float = 0.0
	for hit: HitData in action.hits:
		strongest = maxf(strongest, hit.stagger)
	return strongest


## Order of importance when several contacts happen at once.
static func strength(profile: ImpactFeedbackData) -> float:
	return (profile.camera_kick_deg.length() + profile.camera_zoom * 25.0
			+ profile.rumble_strong + profile.rumble_weak * 0.5)
