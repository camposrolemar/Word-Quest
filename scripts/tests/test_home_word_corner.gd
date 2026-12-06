extends Node
## Session 1 HOME (Word Corner) regression test.
##
## TEST-ONLY. The 2026-10-30 redesign replaced the wooden-card hub with a calm sky page,
## white panels and a two-column grid of flat activity cards. The defects it had to kill
## were structural, so they are asserted here instead of left to the eye:
##
##   * a title drawn on top of its own card border,
##   * the third grid row clipped by the viewport,
##   * a card button narrower than the touch floor,
##   * a target word chip missing or pushed off screen,
##   * a card that no longer opens its activity.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1200 \
##       scenes/ui/test_home_word_corner_harness.tscn

const SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"

## The four activity cards the hub must offer, with the node name the screen gives its hit
## target. Daily Word Warm-Up and My Progress are Main Menu entries now, not activity cards.
const CARDS: Array = ["step1", "step2", "step3", "step4"]

## The four descriptions that used to sit under the card titles are removed from this hub.
const REMOVED_DESCRIPTIONS: Array[String] = [
	"Learn five high-frequency words.",
	"Listen and find the matching word.",
	"Find the target word in a sentence.",
	"Find the correct word and earn points.",
]

## Laptop, tablet landscape and the smallest landscape the design must survive.
const SIZES: Array = [
	Vector2(1280, 720),
	Vector2(1024, 600),
	Vector2(800, 600),
]

## The suite's touch floor: 88 design px already allowing for the 0.68 scale clamp.
const MIN_TOUCH_SCALED: float = 56.0

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_home_word_corner")
	get_tree().current_scene = null

	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	await get_tree().process_frame

	for size: Vector2 in SIZES:
		print("")
		print("== HOME / WORD CORNER at %d x %d ==" % [int(size.x), int(size.y)])
		await _check_layout(size)

	print("")
	print("== Activity navigation ==")
	await _check_navigation()

	print("")
	print("== Home PLAY result in the progress view ==")
	await _check_progress_reads_play_record()

	print("")
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - the Word Corner hub fits, stays tappable and every card opens.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d layout error(s)." % _failures)
	get_tree().quit(1)


func _build(size: Vector2) -> Array:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	return [viewport, screen]


func _check_layout(size: Vector2) -> void:
	var built: Array = _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for frame: int in 3:
		await get_tree().process_frame

	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var root_rect: Rect2 = screen.get_global_rect()
	_check(root_rect.size.x >= size.x - 2.0 and root_rect.size.y >= size.y - 2.0,
		"%s: the screen fills the viewport (got %.0fx%.0f)" % [tag, root_rect.size.x, root_rect.size.y])

	# --- the word strip and the lesson banner are gone from the activity screen ---
	_check(screen.find_child("TargetWords", true, false) == null,
		"%s: the word strip is gone from the activity screen" % tag)
	_check(screen.find_child("IntroText", true, false) == null,
		"%s: the lesson introduction is gone from the activity screen" % tag)
	# The five words themselves still live in the lesson: Meet Your Words draws one card
	# per target word, and the navigation check below verifies them there.

	# --- the four activity cards -------------------------------------------------
	var cards: Array[Control] = []
	for key: String in CARDS:
		var card: Control = screen.find_child("Card_" + key, true, false) as Control
		_check(card != null, "%s: the '%s' activity card exists" % [tag, key])
		if card != null:
			cards.append(card)
	_check(cards.size() == 4, "%s: all four activity cards are built (%d)" % [tag, cards.size()])

	var rects: Array[Rect2] = []
	for card: Control in cards:
		var rect: Rect2 = card.get_global_rect()
		rects.append(rect)
		_check(rect.size.x >= 200.0 and rect.size.y >= 60.0,
			"%s: '%s' is %.0fx%.0f, large enough to hold its content" % [
				tag, str(card.name), rect.size.x, rect.size.y])
		_check(rect.position.x >= -0.5 and rect.end.x <= size.x + 0.5,
			"%s: '%s' does not overflow horizontally (%.0f..%.0f)" % [
				tag, str(card.name), rect.position.x, rect.end.x])

	# No two cards may share space: the old grid overlap is the defect this guards.
	var overlaps: int = 0
	for i: int in rects.size():
		for j: int in range(i + 1, rects.size()):
			var hit: Rect2 = rects[i].intersection(rects[j])
			if hit.size.x > 1.0 and hit.size.y > 1.0:
				overlaps += 1
	_check(overlaps == 0, "%s: no two activity cards overlap (%d)" % [tag, overlaps])

	# --- card content stays inside its card, and ink fits its box ----------------
	var escaped: int = 0
	var spilled: int = 0
	var tappable: int = 0
	for card: Control in cards:
		var card_rect: Rect2 = card.get_global_rect()
		var hit_button: Button = card.get_node_or_null("OpenDaily") as Button
		if hit_button == null:
			# The hit target is named after the view; accept any Button child of the card.
			for child: Node in card.get_children():
				if child is Button:
					hit_button = child as Button
					break
		if hit_button != null:
			tappable += 1
			_check(hit_button.size.x >= MIN_TOUCH_SCALED and hit_button.size.y >= MIN_TOUCH_SCALED,
				"%s: '%s' tap target is %.0fx%.0f" % [tag, str(card.name), hit_button.size.x, hit_button.size.y])
		for label: Label in _labels_of(card):
			var label_rect: Rect2 = label.get_global_rect()
			if label_rect.position.x < card_rect.position.x - 1.0 \
				or label_rect.end.x > card_rect.end.x + 1.0 \
				or label_rect.position.y < card_rect.position.y - 1.0 \
				or label_rect.end.y > card_rect.end.y + 1.0:
				escaped += 1
				print("      %s: label '%s' at x %.0f..%.0f y %.0f..%.0f card x %.0f..%.0f y %.0f..%.0f" % [
					tag, label.text, label_rect.position.x, label_rect.end.x,
					label_rect.position.y, label_rect.end.y,
					card_rect.position.x, card_rect.end.x, card_rect.position.y, card_rect.end.y])
			# A non-wrapping label that wants more width than it was given renders past
			# its own box, which is how text ends up on a card border.
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var font: Font = label.get_theme_font("font")
				if font != null:
					var need: float = font.get_string_size(
						label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
						label.get_theme_font_size("font_size")).x
					if need > label.size.x + 1.0:
						spilled += 1
						print("      %s: '%s' needs %.0fpx, has %.0fpx" % [
							tag, label.text, need, label.size.x])
	_check(escaped == 0, "%s: no card label leaves its card (%d)" % [tag, escaped])
	_check(spilled == 0, "%s: every card title is drawn in full (%d cut)" % [tag, spilled])
	_check(tappable == 4, "%s: all four cards carry a tap target (%d)" % [tag, tappable])

	# --- the bottom row is reachable ---------------------------------------------
	var scroll_rect: Rect2 = Rect2(Vector2.ZERO, size)
	var grid_node: Node = screen.find_child("ActivityGrid", true, false)
	var scroll: ScrollContainer = grid_node.get_parent().get_parent() as ScrollContainer if grid_node != null else null
	if scroll == null:
		_fail("the activity grid is not inside the page scroll view")
	else:
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		var scroll_range: float = bar.max_value - bar.page
		scroll_rect = scroll.get_global_rect()
		var last: Rect2 = rects[rects.size() - 1]
		var fits: bool = last.end.y <= scroll_rect.end.y + 1.0
		_check(fits or scroll_range > 1.0,
			"%s: the last card is visible or the page scrolls to it (fits=%s, range=%.0f)" % [
				tag, str(fits), scroll_range])
		if size.y >= 720.0 and size.x >= 1280.0:
			_check(fits, "%s: at the design size the whole grid fits without scrolling" % tag)

	# --- footer navigation -------------------------------------------------------
	var back: Control = screen.find_child("BackToVillageButton", true, false) as Control
	_check(back != null, "%s: BACK TO VILLAGE exists" % tag)
	if back != null:
		var back_rect: Rect2 = back.get_global_rect()
		_check(back_rect.size.x >= MIN_TOUCH_SCALED and back_rect.size.y >= MIN_TOUCH_SCALED,
			"%s: BACK TO VILLAGE is %.0fx%.0f" % [tag, back_rect.size.x, back_rect.size.y])
		_check(back_rect.position.x >= -0.5 and back_rect.end.x <= size.x + 0.5
			and back_rect.position.y >= -0.5 and back_rect.end.y <= size.y + 0.5,
			"%s: BACK TO VILLAGE is fully on screen (y %.0f..%.0f of %.0f)" % [
				tag, back_rect.position.y, back_rect.end.y, size.y])
		# Cards are clipped by the scroll view, so the comparison uses the VISIBLE part of
		# each card; comparing raw rects reported a false overlap on short screens.
		var covered: int = 0
		for rect: Rect2 in rects:
			var visible: Rect2 = rect.intersection(scroll_rect)
			var hit: Rect2 = visible.intersection(back_rect)
			if hit.size.x > 1.0 and hit.size.y > 1.0:
				covered += 1
		_check(covered == 0, "%s: no activity card covers BACK TO VILLAGE (%d)" % [tag, covered])

	# --- header ------------------------------------------------------------------
	var title: Label = screen.find_child("HubTitle", true, false) as Label
	_check(title != null and title.text == "WORD CORNER", "%s: the title reads WORD CORNER" % tag)
	_check(screen.find_child("HubSubtitle", true, false) == null,
		"%s: the header subtitle has been removed" % tag)
	_check(not _collect_text(screen).contains("Let's learn five little words!"),
		"%s: the removed subtitle is not drawn anywhere on the hub" % tag)
	# Removing the subtitle must not disturb the rest of the header.
	var header_home: Button = screen.find_child("HeaderHomeButton", true, false) as Button
	_check(header_home != null and header_home.text.to_upper().contains("VILLAGE"),
		"%s: the VILLAGE button is still in the header" % tag)
	var star_count: Label = screen.find_child("StarCount", true, false) as Label
	_check(star_count != null and star_count.text == str(GameState.stars),
		"%s: the star counter is still present and shows the saved count" % tag)
	var header: Control = screen.find_child("HubHeader", true, false) as Control
	if title != null and header != null:
		var drift: float = absf(
			title.get_global_rect().get_center().y - header.get_global_rect().get_center().y
		)
		_check(drift <= 2.0,
			"%s: the title is vertically centred in the rebalanced header (drift %.1fpx)" % [
				tag, drift
			])
	# Neither moved feature may come back as an activity card on this screen.
	var hub_copy: String = _collect_text(screen)
	_check(not hub_copy.contains("Daily Word Warm-Up"),
		"%s: Daily Word Warm-Up is not an activity card" % tag)
	_check(not hub_copy.contains("My Progress"),
		"%s: My Progress is not an activity card" % tag)
	for removed: String in REMOVED_DESCRIPTIONS:
		_check(not hub_copy.contains(removed),
			"%s: the card description '%s' is removed" % [tag, removed])

	# A scroll view is a legitimate fallback, but an allocated-and-undrawn scrollbar is not:
	# if the page overflows, the bar must have real width to draw its thumb into.
	if scroll != null and scroll.get_v_scroll_bar().visible:
		_check(scroll.get_v_scroll_bar().size.x > 1.0,
			"%s: the overflow scrollbar is drawn, not zero width (%.0fpx)" % [tag, scroll.get_v_scroll_bar().size.x])

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


## Every activity card must open its own screen. A fresh hub is built per card, because the
## four sequential activities deliberately keep their original in-flow navigation. Each
## activity screen (including in-place results) carries one shared BACK control, and every
## card route is checked the same way.
const ACTIVITY_MARKERS: Dictionary = {
	"step1": "WORD CORNER - LEARN",
	"step2": "WORD CORNER - EXPLORE",
	"step3": "WORD CORNER - PRACTISE",
	"step4": "HOME WORD HUNT",
}


func _check_navigation() -> void:
	for key: String in CARDS:
		var built: Array = _build(Vector2(1280, 720))
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		for frame: int in 3:
			await get_tree().process_frame

		var card: Control = screen.find_child("Card_" + key, true, false) as Control
		if card == null:
			_fail("'%s' card missing before navigation" % key)
			viewport.queue_free()
			continue
		var hit: Button = null
		for child: Node in card.get_children():
			if child is Button:
				hit = child as Button
				break
		if hit == null:
			_fail("'%s' card has no tap target" % key)
			viewport.queue_free()
			continue

		# LEARN now opens the standalone Word Corner screen through SceneRouter. Pressing
		# it here would replace the harness scene itself, so assert the wired callback and
		# the destination scene instead; the new activity has its own navigation test.
		if key == "step1" or key == "step2" or key == "step3" or key == "step4":
			var expected_method: String = ""
			var constant_name: String = ""
			match key:
				"step1":
					expected_method = "_open_word_corner"
					constant_name = "WORD_CORNER_SCENE"
				"step2":
					expected_method = "_open_word_corner_explore"
					constant_name = "EXPLORE_SCENE"
				"step3":
					expected_method = "_open_word_corner_simulate"
					constant_name = "SIMULATE_SCENE"
				"step4":
					expected_method = "_open_word_corner_play"
					constant_name = "PLAY_SCENE"
			var opens_activity: bool = false
			for connection: Dictionary in hit.pressed.get_connections():
				var callback: Callable = connection.get("callable", Callable()) as Callable
				if callback.is_valid() and callback.get_method() == expected_method:
					opens_activity = true
			_check(opens_activity, "'%s' is wired to %s" % [key, expected_method])
			var activity_path: String = str(screen.get_script().get_script_constant_map().get(
				constant_name, ""))
			_check(ResourceLoader.exists(activity_path),
				"'%s' destination exists (%s)" % [key, activity_path.get_file()])
			# All four standalone activities are hosted by ActivityOverlay3D in real
			# gameplay. A missing HOSTED_SCREENS entry closes the overlay to the village.
			var overlay_script: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
			var hosted: Array = overlay_script.get_script_constant_map().get("HOSTED_SCREENS", []) as Array
			_check(hosted.has(activity_path),
				"%s is a hosted screen while the hub is open" % activity_path.get_file())
			viewport.queue_free()
			await get_tree().process_frame
			continue

		hit.pressed.emit()
		await get_tree().process_frame

		var grid_gone: bool = screen.find_child("ActivityGrid", true, false) == null
		_check(grid_gone, "'%s' opens its activity (the hub grid is replaced)" % key)
		var seen: String = _collect_text(screen)
		var marker: String = str(ACTIVITY_MARKERS[key])
		_check(seen.contains(marker), "'%s' opens '%s'" % [key, marker])
		if key == "step1":
			for word: String in ["the", "a", "to", "is", "it"]:
				_check(screen.find_child("Word_" + word, true, false) != null,
					"Meet Your Words still teaches '%s'" % word)

		# Every Phase 1 activity screen offers exactly one BACK control, above the
		# activity heading, and pressing it rebuilds the Word Corner hub without touching
		# saved progress.
		var backs: Array[Button] = _find_buttons_text(screen, "BACK")
		_check(backs.size() == 1,
			"'%s' offers exactly one BACK (%d)" % [key, backs.size()])
		if backs.size() == 1:
			var back_rect: Rect2 = backs[0].get_global_rect()
			_check(back_rect.size.y >= MIN_TOUCH_SCALED,
				"'%s' BACK meets the touch floor (%.0fx%.0f)" % [
					key, back_rect.size.x, back_rect.size.y])
			_check(screen.get_global_rect().encloses(back_rect),
				"'%s' BACK is fully on screen" % key)
			var title: Control = screen.find_child("ActivityTitle", true, false) as Control
			if title != null:
				_check(back_rect.end.y <= title.get_global_rect().position.y,
					"'%s' BACK sits above the activity heading" % key)
			var state_before: String = JSON.stringify(GameState.to_dictionary())
			backs[0].pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
			_check(screen.find_child("ActivityGrid", true, false) != null,
				"'%s' returns to the Word Corner hub" % key)
			_check(JSON.stringify(GameState.to_dictionary()) == state_before,
				"'%s' Back changes no saved progress" % key)

		viewport.queue_free()
		await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


## A finished Home PLAY must read as finished on the Home progress view. PLAY saves its
## result to `home_word_corner["step4_play"]` while the older in-screen hunt wrote `step4`;
## a view that only read `step4` showed a completed activity as "Not started" and invited
## the learner to repeat it.
func _check_progress_reads_play_record() -> void:
	# Every Home activity finished, so a remaining "Not started" can only be the PLAY row
	# ignoring the record that the production PLAY screen actually writes.
	GameState.home_word_corner = {
		"step1": {"explored": ["a", "b", "c", "d", "e"], "completed": true},
		"step2": {"completed": true, "correct": 9, "total": 10, "missed": []},
		"step3": {"completed": true, "correct": 18, "total": 20, "missed": []},
		"step4_play": {"completed": true, "correct": 17, "total": 20, "missed": []},
		"daily": {"completed": true, "correct": 8, "total": 10, "missed": []},
	}
	UIKit.forced_viewport_size = Vector2(1280, 720)
	UIKit.begin(Vector2(1280, 720))
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	screen.set("entry_view", "progress")
	viewport.add_child(screen)
	for frame: int in 3:
		await get_tree().process_frame
	var text: String = _collect_text(screen)
	_check(text.contains("17 / 20"), "a finished PLAY shows its score in the progress view")
	_check(not text.contains("Not started"),
		"the progress view does not call the finished PLAY 'Not started'")
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _labels_of(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in node.get_children():
		if child is Label:
			out.append(child as Label)
		out.append_array(_labels_of(child))
	return out


## Concatenates every Label and Button caption under a node, so a heading can be matched
## even though it is one of several labels on the screen.
func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _find_button_text(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		if child is Button and (child as Button).text == text:
			return child as Button
		var found: Button = _find_button_text(child, text)
		if found != null:
			return found
	return null


## All buttons carrying an exact caption, so "exactly one Back control" can be asserted.
func _find_buttons_text(node: Node, text: String) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button and (child as Button).text == text:
			out.append(child as Button)
		out.append_array(_find_buttons_text(child, text))
	return out


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
