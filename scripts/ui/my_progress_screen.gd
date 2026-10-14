extends Control
## My Progress: real, saved progress only.
##
## Every figure is read from GameState, which derives them from recorded attempts. There
## is no placeholder or illustrative percentage anywhere on this screen, and a location
## the learner has not played is never shown as finished.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const IN_PROGRESS_SCENE: String = "res://scenes/ui/InProgressScreen.tscn"

## Competencies the curriculum actually targets. Each is reported only if the project has
## recorded a real score for it; unassessed ones say so rather than inventing a number.
const COMPETENCIES: Array = [
	{"code": "EN3VWK-I-1", "label": "High-frequency words"},
	{"code": "EN3PWS-I-1", "label": "Grade 3 sight words (no verified list supplied)"},
	{"code": "EN3PWS-I-2", "label": "CCVC decoding"},
	{"code": "EN3VWK-I-4", "label": "Possessive pronouns"},
]


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()

	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.sky_backdrop())

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(16)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(16)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(8)))
	margin.add_child(column)

	column.add_child(UIKit.title_label("MY PROGRESS", 34))

	# One summary board instead of a summary board plus a separate "all finished" banner:
	# on a 720px-tall screen those two panels between them pushed the location list down
	# to three visible rows, which read as a rendering fault rather than a scroll.
	var overall: PanelContainer = UIKit.panel(false)
	column.add_child(overall)
	# The default wooden panel padding is tight enough that at 854x480 the summary line
	# was clipped against the panel's inner edge, so this board gets its own roomier box.
	# 10px put "100%" straight onto the board's carved top border; these clear it.
	var board_style: StyleBoxFlat = (UITheme.new().stylebox_wooden_panel as StyleBoxFlat).duplicate() as StyleBoxFlat
	board_style.content_margin_left = int(UIKit.px(24.0))
	board_style.content_margin_right = int(UIKit.px(24.0))
	board_style.content_margin_top = int(UIKit.px(18.0))
	board_style.content_margin_bottom = int(UIKit.px(18.0))
	overall.add_theme_stylebox_override("panel", board_style)
	var overall_box: HBoxContainer = HBoxContainer.new()
	overall_box.add_theme_constant_override("separation", int(UIKit.px(16)))
	overall.add_child(overall_box)
	var overall_text: VBoxContainer = VBoxContainer.new()
	overall_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overall_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overall_text.add_theme_constant_override("separation", 0)
	overall_box.add_child(overall_text)
	var percent_label: Label = UIKit.title_label("%d%%" % GameState.overall_progress_percent(), 30)
	percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	overall_text.add_child(percent_label)
	var summary: String = "Locations finished: %d of %d" % [
		GameState.completed_count(), maxi(GameState.location_count(), 1)]
	if GameState.is_journey_complete():
		summary = "All eight sessions finished!"
	var summary_label: Label = UIKit.body_label(summary, 16)
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	overall_text.add_child(summary_label)
	overall_box.add_child(UIKit.star_row(GameState.stars, 3, 26))

# --- per-location rows ---------------------------------------------------
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Always shown, not AUTO: the competency panel runs past the fold and a bar that only
	# appears on hover gave no hint that there was more to see.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	# A visible carved scrollbar: the competency panel still runs past the fold, and an
	# unstyled scroller just looked truncated.
	UIKit.style_scrollbar(scroll)
	column.add_child(scroll)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	scroll.add_child(stack)

	# Two columns, not one.
	#
	# Eight single-column cards are about 100px tall each, so only four ever fit above the
	# fold and the fifth was sliced through the middle. Laid out two across, the same eight
	# cards take four rows, which fits the whole set above the fold at 1280x720 AND at
	# 854x480 -- so no card is ever cut midway and only the competency panel scrolls.
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(UIKit.px(10.0)))
	grid.add_theme_constant_override("v_separation", int(UIKit.px(8.0)))
	stack.add_child(grid)

	for entry: Location in progression.ordered_locations():
		grid.add_child(_location_row(entry))

	# --- competency progress, only where real data exists --------------------
	# Inside the scroller, below the grid. As a fixed sibling it took roughly 150px of the
	# 720px screen and left only two or three location rows visible at a time.
	var comp_card: PanelContainer = _card()
	stack.add_child(comp_card)
	var comp_box: VBoxContainer = VBoxContainer.new()
	comp_box.add_theme_constant_override("separation", 0)
	comp_card.add_child(comp_box)
	comp_box.add_child(UIKit.title_label("Skill progress", 18, UITheme.COLOR_TEXT_DARK))
	var any_recorded: bool = false
	for entry: Dictionary in COMPETENCIES:
		var code: String = str(entry["code"])
		var label_text: String = str(entry["label"])
		if not GameState.competency_scores.has(code):
			comp_box.add_child(UIKit.body_label("- %s: not assessed yet" % label_text, 14, true))
			continue
		any_recorded = true
		comp_box.add_child(UIKit.body_label("- %s: %d%%" % [label_text, GameState.competency_percent(code)], 14, true))
	if not any_recorded:
		comp_box.add_child(UIKit.body_label("No skill scores recorded yet. They appear here after you play.", 14, true))

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(12)))
	column.add_child(buttons)
	var in_progress: Button = UIKit.button("IN PROGRESS", false, Vector2(220, 72), 19)
	in_progress.pressed.connect(func() -> void: SceneRouter.goto_scene(IN_PROGRESS_SCENE))
	buttons.add_child(in_progress)
	var back: Button = UIKit.button("BACK TO MAP", true, Vector2(220, 72), 19)
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(back)

## One parchment card, with padding that clears the parchment's own drawn inset.
##
## UIKit.card()'s shared 20px/14px padding sits INSIDE the border line parchment_panel.svg
## draws about 28.5px in, which put a line straight through every label on this screen.
## Raising it globally pushed the two 854x480 layouts off the bottom of the screen, so the
## roomier box is applied here, where these rows actually need it.
func _card() -> PanelContainer:
	return UIKit.padded_card(34.0, 26.0)


## One parchment card per location, tinted by state so open, done and locked read
## differently at a glance.
func _location_row(entry: Location) -> PanelContainer:
	var completed: bool = GameState.is_mission_completed(entry.id)
	var unlocked: bool = GameState.is_location_unlocked(entry.id)

	var row: PanelContainer = _card()
	# Fills its grid cell, so the two columns stay the same width and the bars and stars
	# line up down both sides of the screen.
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(12)))
	row.add_child(box)

	# Day medallion (decorative badge; holds a Label child that still hit-tests first).
	var medallion: PanelContainer = PanelContainer.new()
	medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge: StyleBoxFlat = StyleBoxFlat.new()
	badge.bg_color = UITheme.COLOR_SUCCESS if completed else (UITheme.COLOR_GREEN_PRIMARY if unlocked else UITheme.COLOR_LOCKED)
	badge.border_width_left = 3
	badge.border_width_right = 3
	badge.border_width_top = 3
	badge.border_width_bottom = 3
	badge.border_color = UITheme.COLOR_WOOD_DARKEST
	badge.corner_radius_top_left = 10
	badge.corner_radius_top_right = 10
	badge.corner_radius_bottom_left = 10
	badge.corner_radius_bottom_right = 10
	badge.content_margin_left = 10
	badge.content_margin_right = 10
	badge.content_margin_top = 4
	badge.content_margin_bottom = 4
	medallion.add_theme_stylebox_override("panel", badge)
	box.add_child(medallion)
	medallion.add_child(UIKit.title_label(str(entry.day_index), 20, UITheme.COLOR_TEXT_LIGHT))

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	box.add_child(text)
	# title_label centres by default, which stacked the location name in the middle of the
	# row above its own detail line.
	var name_label: Label = UIKit.title_label(entry.display_name, 18, UITheme.COLOR_TEXT_DARK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(name_label)
	var attempts: int = GameState.attempts_for(entry.id)
	var best_total: int = GameState.best_total(entry.id)
	# Kept short on purpose. In a two-column grid the detail line has roughly 250px, and the
	# longer "Finished - played N time(s), best P% (C of T)" wording was being clipped
	# mid-sentence by detail_label's clip_text.
	var detail: String = "Locked - finish this one first"
	if completed:
		detail = "Best %d%%  -  played %d time(s)" % [
			GameState.best_percent(entry.id), attempts,
		] if best_total > 0 else "Played %d time(s)" % attempts
	elif unlocked:
		detail = "Open - not played yet"
	var detail_label: Label = UIKit.body_label(detail, 14, true)
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail_label.clip_text = true
	text.add_child(detail_label)

	if best_total > 0:
		# Fixed width: as an expanding child the bar swallowed the row and pushed the
		# stars against the edge.
		var bar: Control = UIKit.progress_bar(GameState.best_percent(entry.id), "")
		bar.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(20.0))
		box.add_child(bar)

	box.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 20))
	return row
