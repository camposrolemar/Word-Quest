extends Control
## My Progress: real, saved progress only.
##
## Every figure is read from GameState, which derives them from recorded attempts. There
## is no placeholder or illustrative percentage anywhere on this screen, and a location
## the learner has not played is never shown as finished.
##
## PRESENTATION ONLY. This screen reads progress and navigates; it never records an
## attempt or a competency and never writes a save.

## My Progress is opened from the Player Hub (the main menu), so its one navigation
## control is BACK to that screen.
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

func _ready() -> void:
	var progression: ProgressionService = GameState.progression()

	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.calm_backdrop())

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(16)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(16)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(10)))
	margin.add_child(column)

	column.add_child(_header())

	# --- the scrolling body: journey, places, skills --------------------------
	# Only this part scrolls. The header above stays fixed and there is no bottom
	# navigation any more, so the body takes the whole remaining height.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "ProgressScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# AUTO: the bar appears only when the content really does not fit.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UIKit.style_scrollbar(scroll)
	column.add_child(scroll)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	scroll.add_child(stack)

	stack.add_child(_journey_card())
	stack.add_child(_section_header("PLACES I'VE VISITED"))

	# One full-width card per place at every resolution: the eight cards stay equal
	# width, and the wider column is what lets the score lines keep their large type.
	var grid: GridContainer = GridContainer.new()
	grid.name = "LocationGrid"
	grid.columns = 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(UIKit.px(14.0)))
	grid.add_theme_constant_override("v_separation", int(UIKit.px(14.0)))
	stack.add_child(grid)

	# Sorted for presentation only. locations.json keeps its own order and ids, day
	# indices, unlocks and saved data are untouched.
	var entries: Array[Location] = progression.ordered_locations()
	entries.sort_custom(func(a: Location, b: Location) -> bool: return a.day_index < b.day_index)
	for entry: Location in entries:
		grid.add_child(_location_row(entry))


# =============================================================================
# MY JOURNEY
# =============================================================================

## Overall progress board: the real completion percentage, a full-width bar and the
## two counts it is made of. The completion sentence is driven by the completion
## COUNT, never by is_journey_complete(): that flag only asks whether the final
## location is done, so it used to read "All eight sessions finished!" beside 50%.
func _journey_card() -> PanelContainer:
	var card: PanelContainer = UIKit.padded_card(22.0, 16.0)
	card.name = "JourneyCard"
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", int(UIKit.px(6)))
	card.add_child(box)
	box.add_child(_section_header("MY JOURNEY"))

	var percent: int = GameState.overall_progress_percent()
	var completed: int = GameState.completed_count()
	var total: int = maxi(GameState.location_count(), 1)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(16)))
	box.add_child(row)

	var percent_label: Label = UIKit.display_label(
		"%d%%" % percent, 56, UITheme.COLOR_TEXT_DARK)
	percent_label.name = "OverallPercent"
	percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	percent_label.custom_minimum_size = Vector2(UIKit.px(130.0), 0.0)
	percent_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(percent_label)

	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", int(UIKit.px(4)))
	row.add_child(details)

	var bar: Control = UIKit.progress_bar(percent, "")
	bar.name = "OverallBar"
	details.add_child(bar)

	var places_text: String = "%d of %d places finished" % [completed, total]
	if completed >= total:
		places_text = "All %d places finished!" % total
	var places: Label = UIKit.body_medium_label(places_text, 24, true)
	places.name = "PlacesSummary"
	details.add_child(places)

	details.add_child(_stars_summary())
	return card


## Total stars earned out of every star the eight sessions can award. The old row
## capped the display at three, so any total above three looked like a full 3/3.
func _stars_summary() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "StarsSummary"
	row.add_theme_constant_override("separation", int(UIKit.px(6)))
	var icon: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(22.0), UIKit.px(22.0)))
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var star_max: int = maxi(GameState.location_count(), 1) * 3
	var earned: int = GameState.stars
	var text: String = "%d of %d stars earned" % [earned, star_max]
	if earned > star_max:
		# A migrated or stale save can hold more stars than the current journey has
		# slots. Show the real number rather than a denominator it exceeds.
		text = "%d stars earned" % earned
	var label: Label = UIKit.body_medium_label(text, 22, true)
	label.name = "StarsEarned"
	row.add_child(label)
	return row


# =============================================================================
# PLACES
# =============================================================================

## One place card: day badge, name, honest score lines, a real bar when score data
## exists, and earned stars (or the padlock when the place is closed).
##
## best_percent and best_stars are independent maxima, so they are drawn as separate
## indicators rather than one combined claim about a single attempt.
func _location_row(entry: Location) -> PanelContainer:
	var completed: bool = GameState.is_mission_completed(entry.id)
	var unlocked: bool = GameState.is_location_unlocked(entry.id)

	var card: PanelContainer = UIKit.padded_card(22.0, 18.0)
	card.name = "LocationCard_%s" % entry.id
	card.set_meta("location_id", entry.id)
	card.set_meta("day_index", entry.day_index)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not unlocked and not completed:
		card.modulate = Color(0.70, 0.69, 0.73)

	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(10)))
	card.add_child(box)

	# Small circular number badge. It must not stretch: as a plain HBox child the
	# panel filled the whole card height, so the number read as a level bar instead
	# of a badge. SHRINK_CENTER keeps it at its own size, and half that diameter on
	# every corner is what makes it a circle rather than a capsule.
	#
	# The 32px floor is deliberate: UIKit.sfont() never draws the number below 20px,
	# so the circle cannot shrink past the size that holds it at small viewports.
	const BADGE_DIAMETER: float = 34.0
	var day_label: Label = UIKit.title_label(
		str(entry.day_index), 20, UITheme.COLOR_TEXT_LIGHT)
	day_label.name = "DayNumber"
	day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var diameter: float = maxf(UIKit.px(BADGE_DIAMETER), 32.0)
	var medallion: PanelContainer = PanelContainer.new()
	medallion.name = "DayBadge"
	medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medallion.custom_minimum_size = Vector2(diameter, diameter)
	medallion.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	medallion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge: StyleBoxFlat = StyleBoxFlat.new()
	badge.bg_color = UITheme.COLOR_SUCCESS if completed else (
		UITheme.COLOR_GREEN_PRIMARY if unlocked else UITheme.COLOR_LOCKED)
	badge.set_border_width_all(2)
	badge.border_color = UITheme.COLOR_WOOD_DARKEST
	badge.set_corner_radius_all(int(round(diameter / 2.0)))
	medallion.add_theme_stylebox_override("panel", badge)
	box.add_child(medallion)
	medallion.add_child(day_label)

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	box.add_child(text)

	var location_name: Label = UIKit.title_label(
		entry.display_name, 24, UITheme.COLOR_TEXT_DARK)
	location_name.name = "LocationName"
	location_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(location_name)

	var best_total: int = GameState.best_total(entry.id)
	var attempts: int = GameState.attempts_for(entry.id)
	var best_percent: int = GameState.best_percent(entry.id)
	if completed:
		if best_total > 0:
			text.add_child(_detail("Best score: %d%%" % best_percent, "BestScore"))
		else:
			# A migrated completion can carry no scored attempt at all. Saying
			# "Best score: 0%" or "Played 0 times" would invent a failed run.
			text.add_child(_detail("Finished!", "FinishedLine"))
		if attempts > 0:
			text.add_child(_detail(_played_text(attempts), "PlayedCount"))
	elif unlocked:
		text.add_child(_detail("Ready to play!", "ReadyLine"))
	else:
		text.add_child(_detail("Not open yet", "LockedLine"))

	if best_total > 0:
		var bar: Control = UIKit.progress_bar(best_percent, "")
		bar.name = "BestBar"
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(UIKit.px(120.0), 0.0)
		text.add_child(bar)

	if unlocked:
		var stars: HBoxContainer = UIKit.star_row(GameState.best_stars(entry.id), 3, 20)
		stars.name = "BestStars"
		box.add_child(stars)
	else:
		var lock: TextureRect = ArtLibrary.sprite(
			ArtLibrary.UI_PADLOCK, Vector2(UIKit.px(24.0), UIKit.px(28.0)))
		lock.name = "LockIcon"
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(lock)
	return card


func _detail(line: String, node_name: String) -> Label:
	var label: Label = UIKit.body_regular_label(line, 22, true)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _played_text(attempts: int) -> String:
	if attempts == 1:
		return "Played 1 time"
	return "Played %d times" % attempts


# =============================================================================
# CHROME
# =============================================================================

## Section heading with the hub's progress icon and a rule beneath.
func _section_header(title_text: String) -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", int(UIKit.px(6)))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10)))
	wrap.add_child(row)

	var badge: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_PROGRESS, Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)

	var label: Label = UIKit.display_label(title_text, 30, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var rule: ColorRect = ColorRect.new()
	rule.color = UITheme.COLOR_CARD_EDGE
	rule.custom_minimum_size = Vector2(0, UIKit.px(3))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


## Fixed header: BACK pinned to the upper-left, the title centred on the header itself.
## The button is anchored rather than placed in a row, so it cannot shift the title.
func _header() -> Control:
	var header: Control = Control.new()
	header.name = "Header"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The button's own height plus 8px above and below: the header reserves a real
	# region, so the 10px column gap below it leaves ~18px between BACK and the first
	# card instead of the button's edge nearly touching it.
	header.custom_minimum_size = Vector2(0.0, UIKit.px(88.0) + UIKit.px(16.0))

	# The title is centred on the whole header by this container, so the button
	# cannot shift it.
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "TitleCentre"
	UIKit.full_rect(centre)
	header.add_child(centre)
	var title: Label = UIKit.display_label("MY PROGRESS", 48, UITheme.COLOR_TEXT_DARK)
	title.name = "ScreenTitle"
	centre.add_child(title)

	var back: Button = UIKit.button("BACK", false, Vector2(160, 60), 24)
	back.name = "BackButton"
	back.tooltip_text = "Back to the Player Hub"
	back.pressed.connect(_on_back_pressed)
	header.add_child(back)
	# Explicit offsets: the preset helper measured the button at zero size before
	# layout and pushed it below the header. These pin it to the left edge and centre
	# it vertically on the header's reserved height.
	var back_size: Vector2 = back.get_combined_minimum_size()
	back.anchor_left = 0.0
	back.anchor_right = 0.0
	back.anchor_top = 0.5
	back.anchor_bottom = 0.5
	back.offset_left = 0.0
	back.offset_right = back_size.x
	back.offset_top = -back_size.y / 2.0
	back.offset_bottom = back_size.y / 2.0
	return header


## Leaves this screen for the Player Hub. The router guard makes a repeated tap a
## no-op instead of a second transition.
func _on_back_pressed() -> void:
	if SceneRouter.is_changing_scene():
		return
	SceneRouter.goto_scene(PLAYER_HUB_SCENE)
