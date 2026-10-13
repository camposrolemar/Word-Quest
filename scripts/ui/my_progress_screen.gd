extends Control
## My Progress: real, saved progress only.
##
## Every figure is read from GameState, which derives them from recorded attempts. There
## is no placeholder or illustrative percentage anywhere on this screen.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const IN_PROGRESS_SCENE: String = "res://scenes/ui/InProgressScreen.tscn"

## Competencies the curriculum actually targets. Each is reported only if the project
## has recorded a real score for it; unassessed ones stay blank rather than guessing.
const COMPETENCIES: Array = [
	{"code": "EN3VWK-I-1", "label": "High-frequency words"},
	{"code": "EN3PWS-I-1", "label": "Grade 3 sight words (no verified list)"},
	{"code": "EN3PWS-I-2", "label": "CCVC decoding"},
	{"code": "EN3VWK-I-4", "label": "Possessive pronouns"},
]


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()

	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.24, 0.42, 0.30)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.35)))

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	column.add_child(UIKit.title_label("MY PROGRESS", 54))
	column.add_child(UIKit.star_row(GameState.stars, 3, 40))
	column.add_child(UIKit.hsep())

	var summary: PanelContainer = UIKit.panel(true)
	column.add_child(summary)
	var summary_box: VBoxContainer = VBoxContainer.new()
	summary_box.add_theme_constant_override("separation", 8)
	summary.add_child(summary_box)
	summary_box.add_child(UIKit.body_label("Overall journey: %d%%" % GameState.overall_progress_percent(), 32, true))
	summary_box.add_child(UIKit.body_label("Locations finished: %d of %d" % [GameState.completed_count(), maxi(GameState.location_count(), 1)], 24, true))
	if GameState.is_journey_complete():
		summary_box.add_child(UIKit.body_label("All eight sessions finished. Great work!", 26, true))

	# --- per-location breakdown, read from saved results --------------------
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for entry: Location in progression.ordered_locations():
		var row: PanelContainer = UIKit.panel(false)
		list.add_child(row)
		var row_box: HBoxContainer = HBoxContainer.new()
		row_box.add_theme_constant_override("separation", 18)
		row.add_child(row_box)

		var label: VBoxContainer = VBoxContainer.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_box.add_child(label)
		label.add_child(UIKit.body_label("Day %d - %s" % [entry.day_index, entry.display_name], 24, true))

		var completed: bool = GameState.is_mission_completed(entry.id)
		var attempts: int = GameState.attempts_for(entry.id)
		var best_total: int = GameState.best_total(entry.id)
		var detail: String = "Locked"
		if completed:
			detail = "Finished - played %d time(s), best %s" % [
				attempts,
				("%d%% (%d/%d)" % [GameState.best_percent(entry.id), GameState.best_correct(entry.id), best_total]) if best_total > 0 else "score not recorded",
			]
		elif GameState.is_location_unlocked(entry.id):
			detail = "Open - not played yet"
		label.add_child(UIKit.body_label(detail, 20, true))

		row_box.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 24))

	# --- competency progress, only where real data exists ------------------
	column.add_child(UIKit.hsep())
	var comp_card: PanelContainer = UIKit.panel(true)
	column.add_child(comp_card)
	var comp_box: VBoxContainer = VBoxContainer.new()
	comp_box.add_theme_constant_override("separation", 4)
	comp_card.add_child(comp_box)
	comp_box.add_child(UIKit.body_label("Skill progress", 24, true))
	var any_recorded: bool = false
	for entry: Dictionary in COMPETENCIES:
		var code: String = str(entry["code"])
		var label_text: String = str(entry["label"])
		if not GameState.competency_scores.has(code):
			comp_box.add_child(UIKit.body_label("%s - not assessed yet" % label_text, 20, true))
			continue
		any_recorded = true
		comp_box.add_child(UIKit.body_label("%s - %d%%" % [label_text, GameState.competency_percent(code)], 20, true))
	if not any_recorded:
		comp_box.add_child(UIKit.body_label("No skill scores recorded yet. They appear here after you play.", 20, true))

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	var in_progress: Button = UIKit.button("IN PROGRESS", false, Vector2(260, 88))
	in_progress.pressed.connect(func() -> void: SceneRouter.goto_scene(IN_PROGRESS_SCENE))
	buttons.add_child(in_progress)
	var back: Button = UIKit.button("BACK TO MAP", true, Vector2(260, 88))
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(back)
