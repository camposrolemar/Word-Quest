extends Node
## Responsive layout regression test for every WORD QUEST screen.
##
## TEST-ONLY. The earlier version of this project had an oversized map HUD, clipped
## right-hand buttons and a joystick sitting on top of important text. Those are layout
## bugs, so they are asserted here rather than left to a human eye: every screen is
## built at both 1280x720 and a small landscape 854x480, and the test fails if any
## interactive control leaves the viewport, overlaps another control, or shrinks below
## the project's minimum touch target.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 900 scenes/ui/test_ui_layout_harness.tscn

const SCREENS: Array = [
	"res://scenes/ui/TitleScreen.tscn",
	"res://scenes/ui/CharacterSelect.tscn",
	"res://scenes/ui/PlayerHub.tscn",
	# LEGACY: no longer in the production flow, but still shipped, so it must stay
	# laid out correctly until it is removed. Its 3D replacement is exercised by
	# scripts/tests/test_3d_navigation.gd and the VillageWorld verify tools.
	"res://scenes/ui/VillageMap.tscn",
	"res://scenes/ui/LocationPreview.tscn",
	"res://scenes/gameplay/ActivitySession.tscn",
	"res://scenes/ui/LevelComplete.tscn",
	"res://scenes/ui/MyProgressScreen.tscn",
	"res://scenes/ui/InProgressScreen.tscn",
	"res://scenes/ui/SettingsScreen.tscn",
	"res://scenes/ui/CreditsScreen.tscn",
]

## The two resolutions the game must survive: laptop, and a small Android landscape.
const RESOLUTIONS: Array = [
	Vector2(1280, 720),
	Vector2(1024, 600),
	Vector2(960, 540),
	Vector2(800, 600),
	Vector2(854, 480),
	Vector2(800, 360),
	Vector2(960, 440),
	Vector2(2400, 1080),
]

## Smallest acceptable control, already allowing for the 0.68 scale floor.
const MIN_TOUCH_SCALED: float = 56.0

var _failures: int = 0
## The profile built below uses record_attempt, which autosaves. Point that at a disposable
## file so a layout run can never replace the developer's real progress.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_ui_layout")
	get_tree().current_scene = null

	# A real profile and a mid-journey state so screens render their full contents
	# instead of their empty or locked fallbacks.
	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	GameState.record_attempt("home", 5, 5)
	GameState.record_attempt("road", 4, 4)
	GameState.active_session_id = "church"
	await get_tree().process_frame

	for size: Vector2 in RESOLUTIONS:
		print("")
		print("== %d x %d ==" % [int(size.x), int(size.y)])
		for path: String in SCREENS:
			await _check_screen(path, size)

	await _test_component_style()
	await _test_card_padding_clears_art()
	await _test_settings_horizontal_clearance()
	await _test_credits_content_preserved()
	await _test_progress_detail_text_fits()
	await _test_character_card_ring_fits_frame()

	print("")
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - every screen fits and stays tappable at both sizes.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d layout error(s)." % _failures)
	get_tree().quit(1)


## STRICT, MEASURABLE component-style assertions.
##
## These check properties that have a single correct answer -- an icon that is present, a
## stylebox that is not the engine default, a font variation pinned to a declared weight --
## so they fail rather than warn. Subjective judgement (does this look good?) is deliberately
## NOT asserted here; that is reviewed from screenshots instead.
func _test_component_style() -> void:
	print("")
	print("== Component style (strict) ==")

	# --- typography helpers pin the weight they promise ---------------------
	# 2003265652 is the numeric tag Godot uses for the 'wght' OpenType axis.
	for spec: Array in [
		["UIKit.font_display_face()", UIKit.font_display_face(), 700],
		["UIKit.font_body_medium()", UIKit.font_body_medium(), 600],
		["UIKit.font_body_regular()", UIKit.font_body_regular(), 400],
	]:
		var font: Font = spec[1] as Font
		var want: int = int(spec[2])
		if font == null:
			_fail("typography", "%s returned null" % str(spec[0]))
			continue
		var ok: bool = font is FontVariation \
			and int(((font as FontVariation).variation_opentype).get(2003265652, -1)) == want
		_check(ok, "%s is a FontVariation pinned to wght %d" % [str(spec[0]), want])

	# The caches must not hand back a fresh resource per call.
	_check(UIKit.font_body_medium() == UIKit.font_body_medium(),
		"font_body_medium() returns one shared instance, not a new resource per label")
	_check(UIKit.font_display_face() == UIKit.font_display_face(),
		"font_display_face() returns one shared instance")

	# --- the new artwork actually imported ----------------------------------
	var verify: Dictionary = ArtLibrary.verify()
	_check((verify["problems"] as PackedStringArray).is_empty(),
		"every ArtLibrary asset resolves to a real texture (%d problem(s))" % [
			(verify["problems"] as PackedStringArray).size()])

	# --- Settings controls, built for real ----------------------------------
	UIKit.forced_viewport_size = Vector2(1280, 720)
	UIKit.begin(Vector2(1280, 720))
	var packed: PackedScene = load("res://scenes/ui/SettingsScreen.tscn")
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.add_child(packed.instantiate())
	await get_tree().process_frame
	var settings: Node = viewport.get_child(0)

	var boxes: Array = _collect_of(settings, "CheckBox")
	_check(boxes.size() >= 2, "Settings has both sound toggles (%d)" % boxes.size())
	for node: Node in boxes:
		var box: CheckBox = node as CheckBox
		var on_icon: Texture2D = box.get_theme_icon("checked")
		var off_icon: Texture2D = box.get_theme_icon("unchecked")
		_check(on_icon != null and off_icon != null,
			"'%s' has both a checked and an unchecked tick" % box.name)
		if on_icon != null and off_icon != null:
			_check(on_icon != off_icon,
				"'%s' checked and unchecked ticks are different artwork" % box.name)
		# The engine default paints its own dark rounded rectangle. A cleared surface is what
		# lets the parchment card show through, so this asserts the fix rather than the look.
		var normal: StyleBox = box.get_theme_stylebox("normal")
		var flat: StyleBoxFlat = normal as StyleBoxFlat
		_check(flat != null and flat.bg_color.a == 0.0 and flat.border_width_left == 0,
			"'%s' clears the engine's own checkbox rectangle" % box.name)

	var sliders: Array = _collect_of(settings, "HSlider")
	_check(sliders.size() >= 1, "Settings has the volume slider (%d)" % sliders.size())
	for node: Node in sliders:
		var slider: HSlider = node as HSlider
		var track: StyleBox = slider.get_theme_stylebox("slider")
		_check(track is StyleBoxTexture,
			"'%s' track is the project's carved art, not an empty engine box" % slider.name)
		# The defect this guards: a StyleBoxTexture whose minimum height is smaller than its
		# own slice margins cannot be drawn at all, so the rail vanished and only the knob
		# showed. The minimum must cover the top and bottom margins combined.
		if track is StyleBoxTexture:
			var tex: StyleBoxTexture = track as StyleBoxTexture
			var margins: float = tex.texture_margin_top + tex.texture_margin_bottom
			_check(tex.get_minimum_size().y >= margins,
				"'%s' track minimum height %.0f covers its %.0fpx slice margins" % [
					slider.name, tex.get_minimum_size().y, margins])
		_check(slider.get_theme_icon("grabber") != null,
			"'%s' has the project's knob artwork" % slider.name)

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _collect_of(node: Node, cls: String) -> Array:
	var out: Array = []
	for child: Node in node.get_children():
		if child.is_class(cls) and child is Control and (child as Control).visible:
			out.append(child)
		out.append_array(_collect_of(child, cls))
	return out


## SCOPED TO THE SCREENS AUDITED FOR THIS DEFECT. Every parchment card on them must pad
## far enough to clear the border its OWN art draws, with room left for ink that overruns a
## Label's box.
##
## parchment_panel.svg (256x256) draws its wood frame at y=4 with an 8px contour and its
## parchment inset at y=26 with a 5px contour. Row-for-row measurement of the rendered
## InProgress list card put the outer frame at y=0..7 and the inner parchment contour at
## y=24..27, so the boundary content must stay clear of is 28px, not the 28.5 the art
## geometry alone suggests. At 26px padding the first text row landed at y=28 -- one pixel
## after the contour -- and the render showed "Day 1 Home", "Home", the day medallion and
## "Player" all touching or cut by the line. Clearing it is not enough on its own either: a
## Label's box ends at the padding edge but its descenders draw lower still.
const ART_INSET: float = 28.0
## Measured descender overrun below a Label's box, plus visible breathing room.
const INK_ALLOWANCE: float = 12.0
const REQUIRED_PADDING: float = ART_INSET + INK_ALLOWANCE
const CARD_AUDIT_SCREENS: Array = [
	"res://scenes/ui/CreditsScreen.tscn",
	"res://scenes/ui/InProgressScreen.tscn",
	"res://scenes/ui/MyProgressScreen.tscn",
	"res://scenes/ui/LevelComplete.tscn",
	"res://scenes/ui/SettingsScreen.tscn",
]


func _test_card_padding_clears_art() -> void:
	print("")
	print("== Card padding clears its own art (strict) ==")
	print("   required vertical padding >= %.0fpx (measured contour %.0f + ink %.0f)" % [
		REQUIRED_PADDING, ART_INSET, INK_ALLOWANCE])

	UIKit.forced_viewport_size = Vector2(1280, 720)
	UIKit.begin(Vector2(1280, 720))
	var bad_total: int = 0
	for path: String in CARD_AUDIT_SCREENS:
		var packed: PackedScene = load(path)
		if packed == null:
			_fail("padding", "%s failed to load" % str(path))
			continue
		var viewport: SubViewport = SubViewport.new()
		viewport.size = Vector2i(1280, 720)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var screen: Node = packed.instantiate()
		viewport.add_child(screen)
		await get_tree().process_frame
		await get_tree().process_frame

		var total: int = 0
		var bad: int = 0
		for node: Node in _all_of(screen, "PanelContainer"):
			var card: PanelContainer = node as PanelContainer
			var tex: StyleBoxTexture = card.get_theme_stylebox("panel") as StyleBoxTexture
			if tex == null or tex.texture != ArtLibrary.UI_PARCHMENT:
				continue
			total += 1
			var vpad: float = tex.get_margin(SIDE_TOP)
			var bpad: float = tex.get_margin(SIDE_BOTTOM)
			if vpad < REQUIRED_PADDING or bpad < REQUIRED_PADDING:
				bad += 1
				_fail(card.name, "%s: parchment card pads %.0f/%.0f, below the required %.0fpx" % [
					str(path.get_file()), vpad, bpad, REQUIRED_PADDING])
		_check(total > 0, "%s has a parchment card to check (%d)" % [str(path.get_file()), total])
		_check(bad == 0, "%s: all %d parchment card(s) clear the contour plus ink" % [
			str(path.get_file()), total])
		bad_total += bad
		viewport.queue_free()
		await get_tree().process_frame
	_check(bad_total == 0, "no audited parchment card sits on its own contour")
	UIKit.forced_viewport_size = Vector2.ZERO


## SettingsScreen's cards must also clear the contour HORIZONTALLY.
##
## The same artwork that puts its painted contour 28px from the top and bottom puts it 28px
## from the left and right: a column-by-column scan of a real render found the outer wood
## frame at dx 0..7 and the inner parchment contour at dx 23..27. Settings was padded 32
## horizontally, which cleared that by 4px -- about one glyph side-bearing -- so its section
## labels sat hard against the side borders.
##
## SCOPED TO SettingsScreen. Credits, In Progress, My Progress and Level Complete are still
## at 32..36 horizontally and carry the same latent tightness; they are reported, not changed.
const SETTINGS_SCREEN: String = "res://scenes/ui/SettingsScreen.tscn"
const REQUIRED_H_PADDING: float = ART_INSET + INK_ALLOWANCE


func _test_settings_horizontal_clearance() -> void:
	print("")
	print("== Settings clears the contour horizontally (strict) ==")
	UIKit.forced_viewport_size = Vector2(1280, 720)
	UIKit.begin(Vector2(1280, 720))
	var packed: PackedScene = load(SETTINGS_SCREEN)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Node = packed.instantiate()
	viewport.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var total: int = 0
	var bad: int = 0
	for node: Node in _all_of(screen, "PanelContainer"):
		var card: PanelContainer = node as PanelContainer
		var tex: StyleBoxTexture = card.get_theme_stylebox("panel") as StyleBoxTexture
		if tex == null or tex.texture != ArtLibrary.UI_PARCHMENT:
			continue
		total += 1
		var lpad: float = tex.get_margin(SIDE_LEFT)
		var rpad: float = tex.get_margin(SIDE_RIGHT)
		if lpad < REQUIRED_H_PADDING or rpad < REQUIRED_H_PADDING:
			bad += 1
			_fail(card.name, "%s: parchment card pads %.0f/%.0f horizontally, below the required %.0fpx" % [
				"SettingsScreen", lpad, rpad, REQUIRED_H_PADDING])
	_check(total > 0, "SettingsScreen has a parchment card to check (%d)" % total)
	_check(bad == 0, "all Settings parchment cards clear the contour on both sides")

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


## Every sentence the Credits screen is required to carry, verbatim.
##
## Phase B1 restructured that screen into three cards and added status badges. The risk in
## that work is not layout but LOSS: a reworded gap line or a dropped source name would look
## fine and quietly misrepresent the project's provenance to a teacher reviewer. So the
## wording is asserted here rather than trusted to review.
const CREDITS_REQUIRED_TEXT: Array = [
	"WORD QUEST: SECRET SENTENCE MISSION",
	"An educational research prototype for Grade 3 English: vocabulary development and correct sentence construction.",
	"Curriculum source",
	"pre-proposal-mobile.wps - Pedagogical Innovation Content, Days 1-8",
	"Competency EN3VWK-I-1: identify high-frequency words accurately.",
	"Known content gaps for teacher review",
	"Home - four picture meanings are placeholders. Only 'dam' is verified.",
	"Sari-Sari Store - four shopping sentences are placeholders.",
	"Libuacan Cold Spring - five sentence seeds are placeholders.",
	"Gymnasium - the odd-one-out sets are placeholders; the source defines cluster sorting only.",
	"School - no Grade 3 sight-word list was ever supplied, so none is included.",
	"Day 6 Question Workshop (Who/What) - not covered by any session.",
	"Day 7 Story Comprehension (EN3CAT-I-2) - not covered; the story text was never supplied.",
	"Farm sentences follow the source wording (Bill, forest, market) and are not farm-themed.",
	"Placeholder content is marked in the data as content_source: placeholder with review_status: needs_teacher_review, and is never presented as teacher-verified.",
	"Artwork is placeholder scenery drawn in code; no production art assets are included yet.",
]

## Status chips use the roadmap's own section 6.5 vocabulary. All four documented gap states
## must stay distinct: collapsing "Unavailable - deliberately omitted" into "Uncovered / out
## of scope" would merge two states the roadmap deliberately separates.
const CREDITS_REQUIRED_BADGES: Array = ["VERIFIED", "PLACEHOLDER", "NOT SUPPLIED", "NOT COVERED", "WORDING KEPT"]


func _test_credits_content_preserved() -> void:
	print("")
	print("== Credits keeps every required string (strict) ==")
	UIKit.forced_viewport_size = Vector2(1280, 720)
	UIKit.begin(Vector2(1280, 720))
	var packed: PackedScene = load("res://scenes/ui/CreditsScreen.tscn")
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Node = packed.instantiate()
	viewport.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var seen: String = _collect_text(screen)
	var missing: Array[String] = []
	for required: String in CREDITS_REQUIRED_TEXT:
		if not seen.contains(required):
			missing.append(required.substr(0, 44))
	_check(missing.is_empty(), "all %d required credit strings are present (%d missing)" % [
		CREDITS_REQUIRED_TEXT.size(), missing.size()])
	for m: String in missing:
		_fail("Credits", "missing required text: '%s'" % m)

	var badges_missing: Array[String] = []
	for badge: String in CREDITS_REQUIRED_BADGES:
		if not seen.contains(badge):
			badges_missing.append(badge)
	_check(badges_missing.is_empty(), "all %d status badges are present (%d missing)" % [
		CREDITS_REQUIRED_BADGES.size(), badges_missing.size()])
	for b: String in badges_missing:
		_fail("Credits", "missing status badge: '%s'" % b)

	# Discrete labels, not one concatenated wall.
	var labels: int = _all_of(screen, "Label").size()
	_check(labels >= 20, "credits renders %d discrete labels rather than one text block" % labels)

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


const PROGRESS_SCREEN: String = "res://scenes/ui/MyProgressScreen.tscn"

## The detail lines My Progress can render, as patterns. The attempt counts are matched as
## numbers because a completed card's line grows with them.
const DETAIL_PATTERNS: Array = [
	"^Best [0-9]+%  -  played [0-9]+ time\\(s\\)$",
	"^Played [0-9]+ time\\(s\\)$",
	"^Open - not played yet$",
	"^Locked - finish this one first$",
]

var _detail_regexes: Array[RegEx] = []


## My Progress must draw every location card's detail line IN FULL, at both project sizes.
##
## THE DEFECT THIS GUARDS. Raising these cards to 44px of padding narrowed the text column,
## and a completed card's progress bar -- 150px wide against the ~70px star or padlock slot
## beside it -- took the shortfall out of the only part that mattered. At 854x480 "Best
## 100%  -  played 2 time(s)" was cut mid-word to "Best 100%  -  played 2 time". Nothing
## else in this file could see it: the card stayed inside the screen, the bar stayed
## tappable, and the label still reported a comfortable minimum width. That last part is the
## trap -- a Label with clip_text set reports a minimum width of 1, so a purely structural
## check passes happily on text that is visibly being cut off.
##
## So this asks the font how wide the line really wants to be, and compares it with the box
## the label was actually given.
func _test_progress_detail_text_fits() -> void:
	print("")
	print("== My Progress draws every detail line in full (strict) ==")

	# Both profiles matter. The tidy one is what the screenshots show; the 14-attempt one is
	# the longest line this screen can ever draw, and it is the case the 112px bar width was
	# chosen against.
	var profiles: Array = [
		{"name": "mid-journey", "home": 1, "road": 1},
		{"name": "14-attempt stress", "home": 14, "road": 9},
	]

	for profile: Dictionary in profiles:
		for size: Vector2 in RESOLUTIONS:
			var result: Dictionary = await _measure_progress_cards(
				size, int(profile["home"]), int(profile["road"]))
			var cards: Array = result["cards"]
			var tag: String = "%s at %dx%d" % [str(profile["name"]), int(size.x), int(size.y)]

			print("   -- %s" % tag)
			var bad_fit: int = 0
			var bad_drawn: int = 0
			var bad_edge: int = 0
			var unrecognised: Array[String] = []
			for card: Dictionary in cards:
				var verdict_fit: String = "fits" if not bool(card["clipped"]) else "CLIPPED"
				var verdict_drawn: String = "fits" if not bool(card["drawn_over"]) else "OVERFLOWS"
				var verdict_edge: String = "wrapped" if bool(card["wrapped"]) else (
					"inside" if not bool(card["outside"]) else "PAST-EDGE")
				print("      %-20s column=%5.0f needs=%5.0f %-8s drawn=%5.0f %-9s %-9s '%s'" % [
					str(card["name"]), float(card["have"]), float(card["need"]), verdict_fit,
					float(card["drawn"]), verdict_drawn, verdict_edge, str(card["text"])])
				if bool(card["clipped"]):
					bad_fit += 1
				if bool(card["drawn_over"]):
					bad_drawn += 1
				if bool(card["outside"]):
					bad_edge += 1
				if not _matches_detail_line(str(card["text"])):
					unrecognised.append(str(card["text"]))

			_check(cards.size() == 8, "%s: all 8 location cards measured (%d)" % [tag, cards.size()])
			_check(unrecognised.is_empty(),
				"%s: every detail line is one this screen declares (%d unrecognised)" % [
					tag, unrecognised.size()])
			_check(bad_fit == 0, "%s: every detail line fits its text column (%d clipped)" % [
				tag, bad_fit])
			_check(bad_drawn == 0,
				"%s: rendered text width fits the label box it was given (%d over)" % [tag, bad_drawn])
			_check(bad_edge == 0,
				"%s: rendered text stays inside the card's parchment (%d past the edge)" % [
					tag, bad_edge])


## Builds MyProgressScreen at `size` with `home_attempts` / `road_attempts` recorded, then
## measures every location card's detail line.
##
## Returns {"cards": Array}, one record per card:
##   name, text, have (the label's own box width), need (the width the font asks for),
##   drawn (the width the font would actually render), clipped, drawn_over, outside, wrapped.
func _measure_progress_cards(size: Vector2, home_attempts: int, road_attempts: int) -> Dictionary:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)

	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	GameState.record_attempt("home", 5, 5)
	for i: int in maxi(home_attempts - 1, 0):
		GameState.record_attempt("home", 3, 5)
	GameState.record_attempt("road", 4, 4)
	for i: int in maxi(road_attempts - 1, 0):
		GameState.record_attempt("road", 2, 4)
	# Church is the next unlocked location, so the grid carries a completed card, an open one
	# and locked ones together: all three detail lines under test in a single pass.
	GameState.active_session_id = "church"
	await get_tree().process_frame

	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Node = (load(PROGRESS_SCREEN) as PackedScene).instantiate()
	viewport.add_child(screen)
	for frame: int in 6:
		await get_tree().process_frame

	# The card grid is the GridContainer holding the most parchment cards. Selecting it by
	# content rather than assuming there is exactly one keeps the test honest if the screen
	# later grows a second grid.
	var grid: GridContainer = null
	var widest: int = 0
	for node: Node in _all_of(screen, "GridContainer"):
		var candidate: GridContainer = node as GridContainer
		var count: int = 0
		for child: Node in candidate.get_children():
			if child is PanelContainer:
				count += 1
		if count > widest:
			widest = count
			grid = candidate

	var cards: Array = []
	if grid != null:
		for node: Node in grid.get_children():
			var card: PanelContainer = node as PanelContainer
			if card == null:
				continue
			var record: Dictionary = _measure_detail_line(card)
			if not record.is_empty():
				cards.append(record)

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO
	return {"cards": cards}


## One location card's detail line, measured.
##
## THE TEXT COLUMN IS FOUND STRUCTURALLY, as the VBox that actually holds the labels. The
## progress bar is a VBox too -- UIKit.progress_bar() returns a column whose only child is a
## ProgressBar -- so counting Labels is what tells the two apart. An earlier probe took the
## LAST VBox in the row, which is the bar's, and duly reported all eight cards as fitting
## while the two completed ones were being cut mid-word.
func _measure_detail_line(card: PanelContainer) -> Dictionary:
	var row: HBoxContainer = null
	for child: Node in card.get_children():
		if child is HBoxContainer:
			row = child as HBoxContainer
	if row == null:
		return {}

	var column: VBoxContainer = null
	for child: Node in row.get_children():
		var candidate: VBoxContainer = child as VBoxContainer
		if candidate == null:
			continue
		var labels: int = 0
		for grandchild: Node in candidate.get_children():
			if grandchild is Label:
				labels += 1
		if labels >= 2:
			column = candidate
			break
	if column == null:
		return {}

	var column_labels: Array[Label] = []
	for child: Node in column.get_children():
		if child is Label:
			column_labels.append(child as Label)
	if column_labels.size() < 2:
		return {}

	var name_label: Label = column_labels[0]
	var detail: Label = column_labels[column_labels.size() - 1]

	# The heart of the test. A Label with clip_text set reports a minimum width of 1, so its
	# own minimum size can never reveal truncation. Clearing the clip for the measurement is
	# the only way to ask the font how wide the line really wants to be; it is restored
	# immediately so the screen is not left in a measured-up state.
	var was_clipped: bool = detail.clip_text
	detail.clip_text = false
	var need: float = detail.get_combined_minimum_size().x
	detail.clip_text = was_clipped
	var have: float = detail.size.x

	# The name above it shares that column, so a long location name ("Libuacan Cold Spring")
	# can push the detail line out just as effectively.
	var name_need: float = name_label.get_combined_minimum_size().x

	var wrapped: bool = detail.autowrap_mode != TextServer.AUTOWRAP_OFF
	var drawn: float = 0.0
	var drawn_over: bool = false
	var outside: bool = false
	var font: Font = detail.get_theme_font("font")
	if not wrapped and font != null:
		var font_size: int = detail.get_theme_font_size("font_size")
		# A second, independent opinion: what the font WOULD draw, measured straight from the
		# glyphs rather than through the label's minimum size. A stale or padded minimum
		# cannot hide a truncation on its own.
		drawn = font.get_string_size(detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		drawn_over = drawn > have + 0.5
		# And against the card's own parchment interior: text that overruns the painted
		# contour reads as a cut-off word even when the label box itself is wide enough.
		var style: StyleBox = card.get_theme_stylebox("panel")
		var inset: float = 0.0
		if style != null:
			inset = style.get_margin(SIDE_RIGHT)
		var interior_right: float = card.global_position.x + card.size.x - inset
		outside = (detail.global_position.x + drawn) > interior_right + 0.5

	return {
		"name": str(name_label.text),
		"text": str(detail.text),
		"have": have,
		"need": need,
		"name_need": name_need,
		"drawn": drawn,
		"clipped": need > have + 0.5 or name_need > have + 0.5,
		"drawn_over": drawn_over,
		"outside": outside,
		"wrapped": wrapped,
	}


## Guards against the match above quietly finding nothing and passing. A rewording of any
## detail line is a deliberate change that should be confirmed here, not slipped past.
func _matches_detail_line(text: String) -> bool:
	if _detail_regexes.is_empty():
		for pattern: String in DETAIL_PATTERNS:
			var regex: RegEx = RegEx.new()
			if regex.compile(pattern) == OK:
				_detail_regexes.append(regex)
	for regex: RegEx in _detail_regexes:
		if regex.search(text) != null:
			return true
	return false


const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const CHARACTER_REFERENCE_ART: String = "res://assets/art/backgrounds/character_select_reference.png"

## How far a card's laid-out rect may sit from the painted frame it is supposed to trace.
## Generous enough for the frame's dark outer outline (which a "warm wood" test cannot see)
## and for the 3.5px the ring is inset inside its own target, but far tighter than the 31px
## top error this exists to catch.
const CARD_FRAME_TOLERANCE: float = 6.0

## The character cards, as x windows in the reference artwork. Disjoint, so one card's post
## can never be mistaken for the other's.
const CARD_ART_WINDOWS: Array = [["Boy", 440, 830], ["Girl", 840, 1230]]


## The selected-character ring must trace the painted card, not float inside it.
##
## THE DEFECT THIS GUARDS. CharacterSelect's two choices are transparent Buttons laid over
## illustrated cards, and PressFeedback draws the selection ring on the Button's own rect.
## So "the ring fits the card" holds only if the Button rect equals the painted card. The
## old anchor_top had been measured from the vertical span of the card's SIDE POSTS (design
## y 202.8) instead of from the card itself, whose top beam begins at design y 172. The ring
## consequently started 31px INSIDE the card and cut across the character's hat -- and since
## the painted corners are correctly rounded at r=39, those top corners bulged inward and the
## whole ring read as a separate floating rounded rectangle.
##
## Measured against the SOURCE ARTWORK rather than against constants, so the assertion
## cannot be satisfied by restating the same wrong number in two places. Reading pixels out
## of a PNG needs no renderer, which is what lets this run in the headless suite.
func _test_character_card_ring_fits_frame() -> void:
	print("")
	print("== Character card ring traces the painted frame (strict) ==")
	print("   each edge within %.0f design px of the painted card" % CARD_FRAME_TOLERANCE)

	var art: Image = Image.load_from_file(ProjectSettings.globalize_path(CHARACTER_REFERENCE_ART))
	if art == null or art.get_width() <= 0:
		_fail("character-select", "the reference artwork could not be read")
		return

	for size: Vector2 in RESOLUTIONS:
		UIKit.forced_viewport_size = size
		UIKit.begin(size)
		var viewport: SubViewport = SubViewport.new()
		viewport.size = Vector2i(int(size.x), int(size.y))
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var screen: Node = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate()
		viewport.add_child(screen)
		await get_tree().process_frame
		await get_tree().process_frame

		# The artwork is drawn with STRETCH_KEEP_ASPECT_COVERED, so reference pixels map to
		# layout pixels through the same cover maths TextureRect uses.
		var map: Dictionary = _cover_map(Vector2i(art.get_width(), art.get_height()), size)
		var scale: float = map["scale"]
		var offset: Vector2 = map["offset"]
		var sizes: Array[Vector2] = []

		for spec: Array in CARD_ART_WINDOWS:
			var key: String = str(spec[0])
			var frame: Dictionary = _measure_card_frame(art, int(spec[1]), int(spec[2]))
			if frame.is_empty():
				_fail(key, "%s: the painted frame could not be measured at %dx%d" % [
					key, int(size.x), int(size.y)])
				continue

			var btn: Button = screen.get_node_or_null("CharacterRow/%sButton" % key) as Button
			if btn == null:
				_fail(key, "%s: the card hit target is missing" % key)
				continue
			sizes.append(btn.size)

			var painted: Rect2 = Rect2(
				Vector2(float(frame["left"]), float(frame["top"])) * scale + offset,
				Vector2(float(frame["right"]) - float(frame["left"]),
					float(frame["bottom"]) - float(frame["top"])) * scale)
			var actual: Rect2 = Rect2(btn.position, btn.size)
			var tag: String = "%s at %dx%d" % [key, int(size.x), int(size.y)]
			print("      %-18s painted x %.0f..%.0f y %.0f..%.0f   laid out x %.0f..%.0f y %.0f..%.0f" % [
				tag, painted.position.x, painted.end.x, painted.position.y, painted.end.y,
				actual.position.x, actual.end.x, actual.position.y, actual.end.y])

			var drift: Array[String] = []
			for edge: Array in [
				["left", actual.position.x - painted.position.x],
				["right", actual.end.x - painted.end.x],
				["top", actual.position.y - painted.position.y],
				["bottom", actual.end.y - painted.end.y],
			]:
				var offset_px: float = float(edge[1])
				if absf(offset_px) > CARD_FRAME_TOLERANCE:
					drift.append("%s is %.0fpx out" % [str(edge[0]), offset_px])
			_check(drift.is_empty(), "%s: the hit target traces the painted card (%s)" % [
				tag, "ok" if drift.is_empty() else str(drift)])

		# Both cards must be the same size, or the two rings read as different controls.
		# Compared with a tolerance because the two rects are computed from different anchor
		# fractions and land a fraction of a pixel apart; exact Vector2 equality would fail on
		# that alone and say nothing about the layout.
		var matched: bool = sizes.size() == 2 and \
			absf(sizes[0].x - sizes[1].x) < 0.5 and absf(sizes[0].y - sizes[1].y) < 0.5
		_check(matched,
			"BOY and GIRL cards are the same size at %dx%d, so one ring reads as the other (%s)" % [
				int(size.x), int(size.y), str(sizes)])

		viewport.queue_free()
		await get_tree().process_frame
		UIKit.forced_viewport_size = Vector2.ZERO


## Mirrors TextureRect's STRETCH_KEEP_ASPECT_COVERED mapping from texture pixels to layout
## pixels: the texture is scaled to cover, and the overflow is split evenly.
func _cover_map(texture_size: Vector2i, layout_size: Vector2) -> Dictionary:
	var scale: float = maxf(
		layout_size.x / float(texture_size.x),
		layout_size.y / float(texture_size.y))
	var drawn: Vector2 = Vector2(texture_size) * scale
	return {"scale": scale, "offset": (layout_size - drawn) * 0.5}


## Locates one card's painted frame in the reference artwork, in reference pixels.
##
## The side posts are columns that stay warm wood for most of the card's height; the top beam
## is the first solidly-wood row across the middle of the card; the bottom is where the left
## post stops, which the name plaque and the corner leaf sprigs cannot reach because both are
## inset from the frame's outer edge.
func _measure_card_frame(art: Image, x0: int, x1: int) -> Dictionary:
	var posts: Array[int] = []
	var samples: int = 0
	for y: int in range(250, 560, 2):
		samples += 1
	for x: int in range(x0, x1):
		var hits: int = 0
		for y: int in range(250, 560, 2):
			if _is_frame_wood(art.get_pixel(x, y)):
				hits += 1
		if float(hits) / float(samples) > 0.6:
			posts.append(x)
	if posts.size() < 4:
		return {}

	# Split the post columns at their widest gap: that gap is the inside of the card.
	var split: int = 1
	var widest: int = -1
	for i: int in range(1, posts.size()):
		var spacing: int = posts[i] - posts[i - 1]
		if spacing > widest:
			widest = spacing
			split = i
	var left: int = posts[0]
	var left_inner: int = posts[split - 1]
	var right_inner: int = posts[split]
	var right: int = posts[posts.size() - 1]
	var span: int = right - left

	# The TOP BEAM. Two conditions, and both are needed. The wood run must be at least a
	# third of the card wide, and it must BEGIN at the card's own left post. The title sign
	# and the background rail also cross these rows as wood, but their runs start far to the
	# left of this card, so requiring the run to start here rejects them without any
	# hand-tuned threshold. The scan starts below the sign anyway.
	var top: int = -1
	for y: int in range(200, 340):
		var run: Vector2i = _wood_run(art, y, left + span / 2)
		if run.y - run.x + 1 < span * 0.35:
			continue
		if run.x < left - 15 or run.x > left + span * 0.35:
			continue
		top = y
		break

	# The BOTTOM is where the card's own posts stop. Walking down from a row known to be
	# inside the card keeps the scan on the frame; a plain search for the last wood row finds
	# the fence rails behind it. Either post counts, because leaf sprigs often cover one of
	# them for long stretches while leaving the other clear.
	var anchor: int = 300
	var bottom: int = anchor
	var gap: int = 0
	for step: int in range(0, 400):
		var y: int = anchor + step
		if y >= art.get_height():
			break
		var left_frac: float = _post_wood_fraction(art, y, left, left_inner)
		var right_frac: float = _post_wood_fraction(art, y, right_inner, right)
		if left_frac > 0.6 or right_frac > 0.6:
			bottom = y
			gap = 0
		else:
			gap += 1
			if gap > 16:
				break

	if top < 0 or bottom <= top:
		return {}
	return {"left": left, "right": right, "top": top, "bottom": bottom}


## Share of one post's columns that are warm wood on row `y`.
func _post_wood_fraction(art: Image, y: int, x0: int, x1: int) -> float:
	var hits: int = 0
	for x: int in range(x0, x1 + 1):
		if _is_frame_wood(art.get_pixel(x, y)):
			hits += 1
	return float(hits) / float(x1 - x0 + 1)


## The unbroken warm-wood run on row `y` that contains `center_x`, as (start, end).
func _wood_run(art: Image, y: int, center_x: int) -> Vector2i:
	if not _is_frame_wood(art.get_pixel(center_x, y)):
		return Vector2i(-1, -1)
	var left: int = center_x
	while left > 0 and _is_frame_wood(art.get_pixel(left - 1, y)):
		left -= 1
	var right: int = center_x
	while right < art.get_width() - 1 and _is_frame_wood(art.get_pixel(right + 1, y)):
		right += 1
	return Vector2i(left, right)


## Warm, brownish, and not foliage or sky. The low-blue ceiling is what keeps the cards'
## warm PINK photo panels -- which are just as warm as the frame -- from reading as wood;
## without it the panel's sky was measured as the frame's top beam.
func _is_frame_wood(c: Color) -> bool:
	return c.r > 0.42 and c.r > c.g + 0.10 and c.g > c.b + 0.04 and c.b < 0.52


## Concatenates every Label and Button caption under a node so a phrase split across
## controls can still be matched as one string.
func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _all_of(node: Node, cls: String) -> Array:
	var out: Array = []
	for child: Node in node.get_children():
		if child.is_class(cls):
			out.append(child)
		out.append_array(_all_of(child, cls))
	return out


func _check_screen(path: String, size: Vector2) -> void:
	var label: String = path.get_file()
	UIKit.forced_viewport_size = size
	UIKit.begin(size)

	var packed: PackedScene = load(path)
	if packed == null:
		_fail(label, "scene failed to load")
		return

	# Each screen is built inside its own SubViewport of the target size. This is what
	# makes the measurement real: anchors, containers and size flags all resolve against
	# the SubViewport's own size rather than against the headless window, so a genuinely
	# clipped control is reported instead of being compared against a size we never used.
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = false
	add_child(viewport)

	var screen: Node = packed.instantiate()
	viewport.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	var buttons: Array[Rect2] = []
	var button_labels: Array[String] = []
	_collect(screen, bounds, buttons, button_labels)

	# The screen root must genuinely fill the viewport. A Control scene saved without an
	# anchor block stays 0x0, which is exactly how the Day 1 activity once collapsed into
	# the top-left corner; the layout test missed it because a Control parented straight to
	# a SubViewport is auto-sized. This assertion closes that blind spot.
	# Only Control roots apply: the village map is a Node2D world, not a screen.
	if screen is Control:
		var root_rect: Rect2 = Rect2((screen as Control).get_global_rect())
		_check(root_rect.size.x >= size.x - 2.0 and root_rect.size.y >= size.y - 2.0,
			"%s: root fills the viewport at %dx%d (got %.0fx%.0f)" % [
				label, int(size.x), int(size.y), root_rect.size.x, root_rect.size.y])

	if buttons.is_empty():
		# A screen with no buttons still has to paint something.
		var painted: int = _count_painted(screen)
		_check(painted > 0, "%s: renders visible content at %dx%d" % [label, int(size.x), int(size.y)])
	else:
		_check(buttons.size() > 0, "%s: has %d interactive control(s) at %dx%d" % [
			label, buttons.size(), int(size.x), int(size.y)])

	# Overlap between interactive controls is the exact defect that clipped the old menu.
	var overlaps: int = 0
	for i: int in buttons.size():
		for j: int in range(i + 1, buttons.size()):
			var intersection: Rect2 = buttons[i].intersection(buttons[j])
			if intersection.size.x > 2.0 and intersection.size.y > 2.0:
				overlaps += 1
				if overlaps <= 3:
					_fail(label, "'%s' overlaps '%s' by %d px at %dx%d" % [
						button_labels[i], button_labels[j],
						int(mini(intersection.size.x, intersection.size.y)),
						int(size.x), int(size.y)])
	_check(overlaps == 0, "%s: no interactive control overlaps another at %dx%d" % [
		label, int(size.x), int(size.y)])

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


## Walks the control tree, recording every visible interactive control and reporting
## anything that spills outside the viewport.
##
## Controls inside a ScrollContainer are exempt from the bounds check: sitting below the
## fold is exactly what a scroll view is for. They are still checked against each other
## for overlap, because overlapping buttons break whether or not they are scrolled.
func _collect(node: Node, bounds: Rect2, buttons: Array[Rect2], labels: Array[String]) -> void:
	var scrolled: bool = node is ScrollContainer
	for child: Node in node.get_children():
		if child is Control:
			var control: Control = child
			# is_visible_in_tree() rather than visible: hidden modal overlays still have
			# children whose own visible flag is true, and collecting those would report
			# a close button nobody can tap as an overlap on the screen underneath.
			if control.is_visible_in_tree() and control.size.length_squared() > 1.0:
				var rect: Rect2 = Rect2(control.global_position, control.size)
				var name: String = control.get("text") if control.get("text") != null else control.name
				var inside_scroll: bool = scrolled or _has_scroll_ancestor(control)
				if control is Button or control is CheckBox or control is LineEdit:
					if not inside_scroll and not bounds.encloses(rect):
						_fail(control.name, "'%s' spills outside the screen (x %.0f..%.0f, y %.0f..%.0f) scroll=%s" % [
							name, rect.position.x, rect.end.x, rect.position.y, rect.end.y, str(_has_scroll_ancestor(control))])
					if control is Button and not (control as Button).disabled:
						if rect.size.x < MIN_TOUCH_SCALED or rect.size.y < MIN_TOUCH_SCALED:
							_fail(control.name, "'%s' is only %.0fx%.0f px, below the touch minimum" % [
								name, rect.size.x, rect.size.y])
						buttons.append(rect)
						labels.append(str(name))
		_collect(child, bounds, buttons, labels)


func _has_scroll_ancestor(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _count_painted(node: Node) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		if child is Control and (child as Control).visible:
			total += 1
		total += _count_painted(child)
	return total


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)


func _fail(node_name: String, message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
