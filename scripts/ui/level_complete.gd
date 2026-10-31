extends Control
## Session results screen: stars, score, best comparison, and the way forward.
##
## Every number shown here comes from the recorded attempt or from stored session
## results. Nothing is hardcoded, so the screen can never claim a score the learner did
## not earn, and a replay that scores worse still shows the stored best.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"

## Set by the activity engine right before navigating here.
static var last_result: Dictionary = {}


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()
	var location_id: String = str(last_result.get("location_id", ""))
	var entry: Location = progression.find(location_id)

	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.sky_backdrop())

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(32)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(32)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(2)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(2)))
	add_child(margin)

	var frame: VBoxContainer = VBoxContainer.new()
	frame.add_theme_constant_override("separation", int(UIKit.px(2)))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(frame)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(2)))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(column)

	var journey_done: bool = bool(last_result.get("journey_complete", false))

	# Upper half of the shared slack. See the note by the second spacer below.
	column.add_child(UIKit.spacer(0.0, true))

	# --- banner ------------------------------------------------------------
	var banner: PanelContainer = UIKit.panel(false)
	column.add_child(banner)
	var banner_box: VBoxContainer = VBoxContainer.new()
	banner_box.add_theme_constant_override("separation", int(UIKit.px(2)))
	banner.add_child(banner_box)
	if journey_done:
		banner_box.add_child(UIKit.title_label("MISSION SUCCESSFUL!", 26))
	else:
		banner_box.add_child(UIKit.title_label("MISSION COMPLETE", 24))
	banner_box.add_child(UIKit.body_label(entry.display_name if entry != null else "Mission", 14))

	var correct: int = int(last_result.get("correct", 0))
	var total: int = int(last_result.get("total", 0))
	var stars: int = int(last_result.get("stars", 0))
	banner_box.add_child(UIKit.star_row(stars, 3, 28))

	# --- parchment card with the real numbers -------------------------------
	# padded_card, not card(): card()'s 20px/14px padding sits inside the border line the
	# parchment art draws about 28.5px in, so the score, the progress captions and the
	# journey line all sat on the contour.
	var card: PanelContainer = UIKit.padded_card(40.0, 44.0)
	column.add_child(card)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", int(UIKit.px(6)))
	card.add_child(body)

	body.add_child(UIKit.body_label("You got %d out of %d correct." % [correct, total], 14, true))
	if total > 0:
		var attempt_pct: int = int(round(100.0 * float(correct) / float(total)))
		body.add_child(UIKit.progress_bar(attempt_pct, "This attempt"))

	var best_correct: int = GameState.best_correct(location_id)
	var best_total: int = GameState.best_total(location_id)
	if best_total > 0:
		body.add_child(UIKit.progress_bar(GameState.best_percent(location_id), "Your best here (%d of %d)" % [best_correct, best_total]))
	body.add_child(UIKit.body_label("Times played: %d" % GameState.attempts_for(location_id), 19, true))

	body.add_child(UIKit.hsep())
	body.add_child(UIKit.progress_bar(
		GameState.overall_progress_percent(),
		"Your journey: %d%% (%d of %d locations)" % [
			GameState.overall_progress_percent(),
			GameState.completed_count(),
			maxi(GameState.location_count(), 1),
		]
	))

	var notice: String = str(last_result.get("placeholder_notice", ""))
	if not notice.is_empty():
		body.add_child(UIKit.hsep())
		body.add_child(UIKit.body_label(notice, 17, true))

	if journey_done:
		var finale: PanelContainer = UIKit.padded_card(36.0, 44.0)
		column.add_child(finale)
		var finale_box: VBoxContainer = VBoxContainer.new()
		finale_box.add_theme_constant_override("separation", int(UIKit.px(4)))
		finale.add_child(finale_box)
		finale_box.add_child(UIKit.title_label("ALL EIGHT SESSIONS FINISHED", 26, UITheme.COLOR_TEXT_DARK))
		finale_box.add_child(UIKit.body_label("You walked the whole village: Home, Road, Church, Sari-Sari Store, Farm, Gymnasium, Cold Spring and School. What a journey!", 19, true))

	# --- actions -----------------------------------------------------------
	# Two expanding spacers, not one. A single spacer above the buttons absorbed all the
	# slack, which pinned the banner to the top of the screen and left a tall empty gap
	# above the actions. Sharing the slack keeps the buttons at the bottom and centres the
	# reward content between them.
	column.add_child(UIKit.spacer(0.0, true))

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(12)))
	column.add_child(buttons)

	var map_button: Button = UIKit.button("BACK TO MAP", false, Vector2(210, 74), 18)
	map_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(map_button)

	var replay: Button = UIKit.button("PLAY AGAIN", false, Vector2(210, 74), 18)
	replay.pressed.connect(func() -> void: SceneRouter.goto_scene(PREVIEW_SCENE))
	buttons.add_child(replay)

	if entry != null and not entry.is_final:
		var next_id: String = GameState.progression().unlocks_on_completion(entry.id)
		if GameState.is_location_unlocked(next_id):
			var next_button: Button = UIKit.button("NEXT MISSION", true, Vector2(230, 74), 19)
			next_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
			buttons.add_child(next_button)

	pass


func _on_replay() -> void:
	SceneRouter.goto_scene(PREVIEW_SCENE)
