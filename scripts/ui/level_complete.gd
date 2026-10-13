extends Control
## Session results screen: stars, score, best comparison, and the way forward.
##
## Every number shown here comes from the recorded attempt or from stored session
## results. Nothing is hardcoded, so the screen can never claim a score the learner
## did not earn.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"

## Set by the activity engine right before navigating here.
static var last_result: Dictionary = {}


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()
	var location_id: String = str(last_result.get("location_id", ""))
	var entry: Location = progression.find(location_id)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.22, 0.40, 0.28)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.35)))

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)

	var journey_done: bool = bool(last_result.get("journey_complete", false))
	if journey_done:
		column.add_child(UIKit.title_label("MISSION SUCCESSFUL!", 62))
	else:
		column.add_child(UIKit.title_label("MISSION COMPLETE", 56))

	var name_text: String = entry.display_name if entry != null else "Mission"
	column.add_child(UIKit.body_label(name_text, 30))

	var correct: int = int(last_result.get("correct", 0))
	var total: int = int(last_result.get("total", 0))
	var stars: int = int(last_result.get("stars", 0))
	column.add_child(UIKit.star_row(stars, 3, 56))

	var card: PanelContainer = UIKit.panel(true)
	column.add_child(card)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)

	body.add_child(UIKit.body_label("You got %d out of %d correct." % [correct, total], 28, true))
	if total > 0:
		body.add_child(UIKit.body_label("This attempt: %d%%" % int(round(100.0 * float(correct) / float(total))), 26, true))

	var best_correct: int = GameState.best_correct(location_id)
	var best_total: int = GameState.best_total(location_id)
	if best_total > 0:
		body.add_child(UIKit.body_label("Your best here: %d of %d (%d%%)" % [best_correct, best_total, GameState.best_percent(location_id)], 24, true))
	body.add_child(UIKit.body_label("Times played: %d" % GameState.attempts_for(location_id), 22, true))
	body.add_child(UIKit.body_label("Overall journey: %d%% (%d of %d locations)" % [
		GameState.overall_progress_percent(), GameState.completed_count(), maxi(GameState.location_count(), 1)], 24, true))

	if str(last_result.get("placeholder_notice", "")) != "":
		body.add_child(UIKit.hsep())
		body.add_child(UIKit.body_label(str(last_result.get("placeholder_notice", "")), 20, true))

	# What completing this session opened, or that the journey is finished.
	var body_spacer: Control = Control.new()
	body_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body_spacer)

	if journey_done:
		column.add_child(UIKit.body_label("You finished all eight sessions! The School was your last mission.", 26))

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)

	var map_button: Button = UIKit.button("BACK TO MAP", false, Vector2(260, 88))
	map_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(map_button)

	var replay: Button = UIKit.button("PLAY AGAIN", false, Vector2(260, 88))
	replay.pressed.connect(_on_replay)
	buttons.add_child(replay)

	if entry != null and not entry.is_final and GameState.is_location_unlocked(GameState.progression().unlocks_on_completion(entry.id)):
		var next_button: Button = UIKit.button("NEXT MISSION", true, Vector2(300, 88))
		next_button.pressed.connect(_on_next)
		buttons.add_child(next_button)


func _on_replay() -> void:
	SceneRouter.goto_scene(PREVIEW_SCENE)


func _on_next() -> void:
	SceneRouter.goto_scene(MAP_SCENE)
