extends "res://tests/integration/style/style_test_case.gd"

const HUD: PackedScene = preload("res://scenes/ui/defiance_hud.tscn")
const TEXTS: String = "res://data/combat/style/defiance_texts.csv"

var style: Defiance
var hud: DefianceHud
var _english: Translation


func before_all() -> void:
	_english = load("res://data/combat/style/defiance_texts.en.translation")
	TranslationServer.add_translation(_english)


func after_all() -> void:
	TranslationServer.remove_translation(_english)


func before_each() -> void:
	super()
	style = Defiance.new(CONFIG)
	style.bind(director.context, player)
	hud = HUD.instantiate()
	add_child_autofree(hud)
	hud.set_process(false)
	hud.bind(style)


func _show(seconds: float) -> void:
	for frame: int in roundi(seconds * 60.0):
		hud._process(1.0 / 60.0)


func _line() -> BondLine:
	return hud.get_node("%BondLine")


func test_every_rank_has_a_text() -> void:
	for rank: DefianceRank in CONFIG.ranks:
		var text: String = tr(rank.name_key)
		assert_ne(text, String(rank.name_key))
		assert_false(text.is_empty())


func test_hidden_until_something_was_done() -> void:
	_show(1.0)
	assert_false(hud.is_shown())
	strike(&"gs_l1")
	_show(1.0)
	assert_true(hud.is_shown())
	assert_eq(hud.shown_name(), "Bound")


func test_rank_and_progress_are_shown() -> void:
	style._set_points(725.0)
	_show(1.0)
	assert_eq(hud.shown_name(), "Unchained")
	assert_almost_eq(_line().filled, 125.0 / 300.0, 0.001)
	assert_eq([_line().bonds, _line().cuts], [5, 3.0])


func test_hidden_after_the_fight_but_not_at_once() -> void:
	style._set_points(400.0)
	_show(1.0)
	enemy.free()
	_show(2.0)
	assert_true(hud.is_shown())
	_show(2.0)
	assert_false(hud.is_shown())


func test_a_reward_lights_up_and_fades() -> void:
	strike(&"gs_h", ActionData.Commitment.FIRM)
	hud._process(1.0 / 60.0)
	assert_gt(_line().fresh_opacity, 0.9)
	assert_lt(_line().fresh_from, _line().filled)
	_show(1.0)
	assert_eq(_line().fresh_opacity, 0.0)


func test_scale_stays_within_its_limits_and_on_screen() -> void:
	for wanted: float in [0.1, 1.0, 9.0]:
		hud.interface_scale = wanted
		var panel: Control = hud.get_node("%Panel")
		assert_between(panel.scale.x, 0.8, 1.5)
		var place: Rect2 = panel.get_global_rect()
		assert_true(panel.get_viewport_rect().encloses(Rect2(place.position, place.size)), str(wanted))


func test_binds_again_and_works_without_a_fight() -> void:
	hud.bind(Defiance.new(CONFIG))
	assert_eq(style.rewarded.get_connections().size(), 0)
	_show(0.1)
	assert_false(hud.is_shown())
