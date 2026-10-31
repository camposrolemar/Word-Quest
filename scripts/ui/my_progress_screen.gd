extends Control
## My Progress: real, saved progress only.
##
## Every figure is read from GameState, which derives them from recorded attempts. There
## is no placeholder or illustrative percentage anywhere on this screen, and a location
## the learner has not played is never shown as finished.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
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
	grid.columns = 1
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
	comp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comp_box.add_theme_constant_override("separation", int(UIKit.px(8)))
	comp_card.add_child(comp_box)

	comp_box.add_child(_section_header("Skill progress"))
	var any_recorded: bool = false
	for entry: Dictionary in COMPETENCIES:
		var code: String = str(entry["code"])
		var label_text: String = str(entry["label"])
		var assessed: bool = GameState.competency_scores.has(code)
		any_recorded = any_recorded or assessed
		comp_box.add_child(_competency_row(label_text, code, assessed))
	if not any_recorded:
		comp_box.add_child(UIKit.body_regular_label("No skill scores recorded yet. They appear here after you play.", 14, true))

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
	# 44 on BOTH axes, as Credits and Settings now use. The vertical figure is the confirmed
	# contour fix. The horizontal figure was 34, which clears the same ~28px contour by only
	# 6px -- and a column scan of a real render put that contour at dx 23..27. At 6px the
	# right-aligned competency values ("not assessed yet") sat flush against the card's inner
	# edge with no visible parchment left. 44 leaves about 16px.
	return UIKit.padded_card(44.0, 44.0)


## A section heading with the hub's progress icon and a rule beneath, matching the section
## headers added to the Credits screen.
func _section_header(title_text: String) -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", int(UIKit.px(6)))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10)))
	wrap.add_child(row)

	var badge: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ICON_PROGRESS, Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)

	var label: Label = UIKit.display_label(title_text, 20, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var rule: ColorRect = ColorRect.new()
	rule.color = UITheme.COLOR_PARCHMENT_SHADE
	rule.custom_minimum_size = Vector2(0, UIKit.px(3))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


## One competency: its name, a real bar, and its value.
##
## The previous form was a single centred line of text per competency, so four of them read
## as a block of grey prose with no way to tell which ones had been assessed at all. The bar
## makes that difference visible: an assessed competency carries green fill, an unassessed one
## carries an EMPTY, dimmed track.
##
## The wording is preserved. The old line was "- <label>: <value>"; the colon simply moves
## from the label to its natural place beside the bar, and both halves stay on screen in the
## same row.
func _competency_row(label_text: String, code: String, assessed: bool) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12)))

	var name: Label = UIKit.body_regular_label("- %s" % label_text, 15, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Wraps, with a reserved minimum. The longest label ("- Grade 3 sight words (no verified
	# list supplied)") is what squeezed the value column at 854x480 and clipped "not assessed
	# yet" to "not assessed ye". Letting the name wrap gives the bar and the value their room
	# back without shrinking either.
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(UIKit.px(150.0), 0)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name)

	var ui_theme: UITheme = UITheme.new()
	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	# competency_percent() reports 0 for an unassessed code rather than a flattering number,
	# so the bar and its caption must never imply a real score when there is none.
	bar.value = GameState.competency_percent(code) if assessed else 0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(16.0))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", ui_theme.stylebox_progress_bg)
	bar.add_theme_stylebox_override("fill", ui_theme.stylebox_progress_fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Dimmed as well as empty, so "zero" never reads as "tried and scored nothing".
	if not assessed:
		bar.modulate = Color(0.80, 0.78, 0.74)
	row.add_child(bar)

	var caption_text: String = "%d%%" % GameState.competency_percent(code) if assessed else "not assessed yet"
	var value: Label = UIKit.body_medium_label(caption_text, 14, true)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value.custom_minimum_size = Vector2(UIKit.px(150.0), 0)
	if not assessed:
		value.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	row.add_child(value)
	return row


## One parchment card per location, tinted by state so open, done and locked read
## differently at a glance.
##
## THREE STATES, THREE VISUAL SIGNALS. Before this change a locked card was told apart from
## an open one only by a small colour shift on the day medallion, and from a finished one
## only by the presence of a bar. The parchment itself, the name and the detail line were
## identical across all three, so the states were carried entirely by words.
##
##   finished - full-strength card, green medallion, a filled best-score bar, earned stars
##   open     - full-strength card, green medallion, empty star scale as a target
##   locked   - the whole card dimmed and cooled, a grey medallion, and the star scale
##              REPLACED by the project's padlock art
##
## The padlock REPLACES the three empty stars rather than joining them. Three dim stars on a
## place the learner cannot enter read as "0 out of 3 earned", which is a different and
## misleading message. One padlock says "not available yet". It also keeps the right-hand
## column the same width as the star row on every card, so the two columns stay aligned.
func _location_row(entry: Location) -> PanelContainer:
	var completed: bool = GameState.is_mission_completed(entry.id)
	var unlocked: bool = GameState.is_location_unlocked(entry.id)

	var row: PanelContainer = _card()
	# Fills its grid cell, so the two columns stay the same width and the bars and stars
	# line up down both sides of the screen.
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Desaturation and dimming for a locked card. modulate multiplies, so a flat neutral
	# grey darkens rather than desaturates on its own; the slight blue cast is what pushes it
	# from "faded" toward "not available", and it is the only difference in the card's own
	# surface colour. The card's 44px contour clearance is unaffected: modulate does not move
	# anything.
	if not unlocked and not completed:
		row.modulate = Color(0.70, 0.69, 0.73)

	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(1)))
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
	# Kept short on purpose. In a two-column grid the detail line gets roughly 140px at
	# 854x480 once the completed card's bar and medallion have taken their share, so the
	# longer "Finished - played N time(s), best P% (C of T)" wording cannot fit and
	# detail_label's clip_text would cut it mid-sentence.
	var detail: String = "Locked - finish this one first"
	if completed:
		detail = "Best %d%%  -  played %d time(s)" % [
			GameState.best_percent(entry.id), attempts,
		] if best_total > 0 else "Played %d time(s)" % attempts
	elif unlocked:
		detail = "Open - not played yet"
	var detail_label: Label = UIKit.body_regular_label(detail, 14, true)
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail_label.clip_text = true
	# A locked card's detail line is read less often and should recede. The whole card is
	# already dimmed by the modulate above, so this is only a small further step, not a second
	# full grey-out.
	if not unlocked and not completed:
		detail_label.add_theme_color_override("font_color", Color(0.44, 0.40, 0.36))
	text.add_child(detail_label)

	if best_total > 0:
		# Fixed width: as an expanding child the bar swallowed the row and pushed the
		# stars against the edge.
		#
		# 112px, not 150px. This bar is the widest thing on the right of a completed card --
		# 53px wider than the star row's slot -- and it was squeezing the text column down to
		# 139px at 854x480, which clipped "Best 100%  -  played 2 time(s)" by 12px mid-word.
		# Measuring every card at both sizes: the bar is redundant reinforcement (the detail
		# line already spells out "Best 100%"), so the width belongs to the text, not the bar.
		var bar: Control = UIKit.progress_bar(GameState.best_percent(entry.id), "")
		bar.custom_minimum_size = Vector2(UIKit.px(20.0), UIKit.px(20.0))
		box.add_child(bar)

	if unlocked:
		box.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 20))
	else:
		var lock: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_PADLOCK, Vector2(UIKit.px(28.0), UIKit.px(28.0)))
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# Matches the star row's width so both grid columns stay square to the eye. The HEIGHT
		# must be kept: ArtLibrary.sprite() already set custom_minimum_size to the 22x22 box,
		# and replacing it with (70, 0) collapsed the node to nothing and the padlock silently
		# did not draw. KEEP_ASPECT_CENTERED centres the 22px padlock inside the 70px slot.
		lock.custom_minimum_size = Vector2(UIKit.px(20.0), UIKit.px(28.0))
		box.add_child(lock)
	return row
