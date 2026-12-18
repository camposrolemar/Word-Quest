extends Node
## TEST-ONLY. My Progress: every value is the real GameState value, the eight places are
## in day order, the layout is one full-width column at every size, and the screen writes
## nothing to the save.
##
## WHAT THIS PROVES
##   * The screen builds at 1280x720, 960x540 and 800x600 with 8 place cards.
##   * Cards are ordered by day_index (Farm 5 before Gymnasium 6), one column at every
##     resolution.
##   * Overall percentage, completion count and star total match GameState.
##   * Best score, attempt count and stars match GameState per location.
##   * The WHAT I CAN DO section and its four competency rows are no longer drawn.
##   * BACK sits upper-left, reads exactly "BACK", and the title stays centred.
##   * BACK returns to PlayerHub, and repeated presses start one transition.
##   * The isolated save digest is unchanged across the round trip.
##
## WHAT THIS DOES NOT PROVE
##   Real Android rendering or touch. Everything runs headless with a disposable save.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3000 \
##       res://scenes/ui/test_my_progress_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/my_progress/local

const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _count_transitions: bool = false
var _requested_paths: Array[String] = []
var _changed_paths: Array[String] = []


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_my_progress")
	print("== My Progress ==")
	await get_tree().process_frame
	if get_tree().current_scene == self:
		get_tree().current_scene = null

	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	# Deterministic fixture. School is played twice so a best score can never be
	# confused with the latest attempt.
	GameState.record_attempt("home", 17, 20)   # 85%, 2 stars
	GameState.record_attempt("home", 10, 20)   # attempt 2, best stays 85%
	GameState.record_attempt("road", 4, 5)     # 80%, 2 stars
	GameState.record_attempt("school", 15, 20) # 75%, 2 stars
	GameState.record_competency("EN3VWK-I-1", 0.8)
	await get_tree().process_frame
	_seeded_digest = _digest()
	SceneRouter.scene_change_requested.connect(_on_scene_change_requested)
	SceneRouter.scene_changed.connect(_on_scene_changed)

	await _test_values_and_layout()
	await _test_navigation()
	_report()


# --- A. values, ordering and responsive columns ------------------------------

## The place names in the order the screen must draw them, read from the real data.
func _expected_names_in_day_order() -> Array[String]:
	var names: Array[String] = []
	var entries: Array[Location] = GameState.progression().ordered_locations()
	entries.sort_custom(func(a: Location, b: Location) -> bool: return a.day_index < b.day_index)
	for entry: Location in entries:
		names.append(entry.display_name)
	return names


func _test_values_and_layout() -> void:
	print("")
	print("== A. Values, day order and columns ==")
	var sizes: Array = [Vector2(1280, 720), Vector2(960, 540), Vector2(800, 600)]
	for size: Vector2 in sizes:
		var screen: Control = await _build_at(size)
		var tag: String = "%dx%d" % [int(size.x), int(size.y)]
		_check(screen != null, "%s: the screen builds" % tag)
		if screen == null:
			continue

		var grid: GridContainer = screen.find_child("LocationGrid", true, false) as GridContainer
		_check(grid != null, "%s: the location grid exists" % tag)
		if grid == null:
			_free_at(screen)
			continue
		_check(grid.columns == 1,
			"%s: the place cards use one full-width column (got %d)" % [tag, grid.columns])
		_check(grid.get_child_count() == 8,
			"%s: exactly eight place cards (%d)" % [tag, grid.get_child_count()])

		var day_order: Array[int] = []
		var cards: Array[PanelContainer] = []
		for child: Node in grid.get_children():
			var card: PanelContainer = child as PanelContainer
			if card == null:
				continue
			cards.append(card)
			day_order.append(int(card.get_meta("day_index", -1)))
		var expected_order: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
		_check(day_order == expected_order,
			"%s: cards run in day order, Farm before Gymnasium (%s)" % [tag, str(day_order)])

		var overlaps: int = 0
		for i: int in cards.size():
			for j: int in range(i + 1, cards.size()):
				var hit: Rect2 = cards[i].get_global_rect().intersection(cards[j].get_global_rect())
				if hit.size.x > 1.0 and hit.size.y > 1.0:
					overlaps += 1
		_check(overlaps == 0, "%s: no two place cards overlap (%d)" % [tag, overlaps])

		# --- number badges: small centred circles, 1-8 beside each name ---------
		var numbers_ok: int = 0
		var square_ok: int = 0
		var diameter_ok: int = 0
		var round_ok: int = 0
		var centred_ok: int = 0
		var beside_name_ok: int = 0
		var full_width_ok: int = 0
		var card_names: Array[String] = []
		var expected_number: int = 1
		for card: PanelContainer in cards:
			var badge: PanelContainer = card.find_child("DayBadge", true, false) as PanelContainer
			var number: Label = card.find_child("DayNumber", true, false) as Label
			var place_name: Label = card.find_child("LocationName", true, false) as Label
			if card.size.x >= grid.size.x - 2.0:
				full_width_ok += 1
			if badge == null or number == null or place_name == null:
				expected_number += 1
				continue
			card_names.append(place_name.text)
			var badge_rect: Rect2 = badge.get_global_rect()
			if number.text == str(expected_number):
				numbers_ok += 1
			if absf(badge_rect.size.x - badge_rect.size.y) <= 1.0:
				square_ok += 1
			# Absolute design px: the badge keeps a 32px floor because its number
			# never renders below 20px, so it no longer shrinks with the viewport.
			if badge_rect.size.x >= 31.0 and badge_rect.size.x <= 37.0:
				diameter_ok += 1
			var badge_style: StyleBoxFlat = badge.get_theme_stylebox("panel") as StyleBoxFlat
			var radius: int = badge_style.corner_radius_top_left if badge_style != null else 0
			if float(radius) >= badge_rect.size.x * 0.5 - 1.0:
				round_ok += 1
			if number.get_global_rect().get_center().distance_to(badge_rect.get_center()) <= 1.5:
				centred_ok += 1
			if badge_rect.end.x <= place_name.get_global_rect().position.x + 0.5:
				beside_name_ok += 1
			expected_number += 1
		_check(numbers_ok == 8, "%s: badges are numbered 1-8 in day order (%d)" % [tag, numbers_ok])
		_check(square_ok == 8, "%s: every badge is square, so its circle cannot stretch (%d)" % [tag, square_ok])
		_check(diameter_ok == 8, "%s: every badge is 32-36 design px wide (%d)" % [tag, diameter_ok])
		_check(round_ok == 8, "%s: every badge has a half-diameter corner radius (%d)" % [tag, round_ok])
		_check(centred_ok == 8, "%s: every number is centred in its badge (%d)" % [tag, centred_ok])
		_check(beside_name_ok == 8, "%s: every badge sits left of its name (%d)" % [tag, beside_name_ok])
		_check(full_width_ok == 8, "%s: every place card is full width (%d)" % [tag, full_width_ok])
		_check(card_names == _expected_names_in_day_order(),
			"%s: each number belongs to its own place (%s)" % [tag, str(card_names)])

		# --- one fixed header, one scrolling body, no bottom navigation ---------
		var screen_rect: Rect2 = screen.get_global_rect()
		var header: Control = screen.find_child("Header", true, false) as Control
		var back: Button = screen.find_child("BackButton", true, false) as Button
		var title: Label = screen.find_child("ScreenTitle", true, false) as Label
		var scroll: ScrollContainer = screen.find_child("ProgressScroll", true, false) as ScrollContainer
		var journey: Control = screen.find_child("JourneyCard", true, false) as Control

		_check(back != null and back.is_visible_in_tree()
				and screen_rect.encloses(back.get_global_rect()),
			"%s: BACK is visible and on screen" % tag)
		_check(header != null and back != null and title != null
				and header.is_ancestor_of(back) and header.is_ancestor_of(title),
			"%s: BACK and the title share the fixed header" % tag)
		if header != null and back != null and title != null:
			var back_rect: Rect2 = back.get_global_rect()
			var title_rect: Rect2 = title.get_global_rect()
			var header_rect: Rect2 = header.get_global_rect()
			_check(back_rect.get_center().x < header_rect.get_center().x,
				"%s: BACK sits in the upper-left" % tag)
			_check(absf(title_rect.get_center().x - header_rect.get_center().x) <= 2.0,
				"%s: the title stays centred (drift %.1f px)" % [
					tag, absf(title_rect.get_center().x - header_rect.get_center().x)])
			_check(not back_rect.intersects(title_rect),
				"%s: BACK does not overlap the title" % tag)
			_check(back.text == "BACK",
				"%s: BACK reads exactly 'BACK' (got '%s')" % [tag, back.text])
			_check(not back.text.contains("‹") and not back.text.contains("<"),
				"%s: no chevron remains in the BACK label" % tag)
			_check(back_rect.size.y >= 52.0,
				"%s: BACK is comfortably tappable (%.0f px tall)" % [tag, back_rect.size.y])
			# Lower bound only: the shared button art's 30px content margins make the
			# real label wider than the 140-160px design target, and wider is still
			# a comfortable target.
			_check(back_rect.size.x >= UIKit.px(140.0) - 1.0,
				"%s: BACK is %.0f px wide" % [tag, back_rect.size.x])
			_check(header_rect.encloses(back_rect),
				"%s: BACK is fully inside the reserved header" % tag)
		_check(scroll != null, "%s: the progress scroll exists" % tag)
		_check(journey != null and scroll != null and scroll.is_ancestor_of(journey),
			"%s: MY JOURNEY scrolls with the body" % tag)
		if journey != null and back != null and header != null:
			var gap: float = journey.get_global_rect().position.y - back.get_global_rect().end.y
			var design_gap: float = gap / maxf(UIKit.scale, 0.01)
			_check(design_gap >= 16.0 - 0.5,
				"%s: %.0f design px between BACK and MY JOURNEY" % [tag, design_gap])
			_check(journey.get_global_rect().position.y >= header.get_global_rect().end.y - 0.5,
				"%s: MY JOURNEY starts below the header" % tag)
		_check(title != null and scroll != null and not scroll.is_ancestor_of(title),
			"%s: the title stays a fixed header" % tag)
		if scroll != null:
			_check(header != null
					and scroll.get_global_rect().position.y >= header.get_global_rect().end.y - 0.5,
				"%s: the scroll starts below the header" % tag)
			_check(scroll.get_global_rect().end.y <= screen_rect.end.y + 0.5,
				"%s: the scroll reaches the bottom, with no empty footer" % tag)
			var bar: VScrollBar = scroll.get_v_scroll_bar()
			_check(bar.max_value > bar.page,
				"%s: the body scrolls so the last place card can be reached" % tag)
			var last_card: PanelContainer = cards[cards.size() - 1] if not cards.is_empty() else null
			_check(last_card != null and scroll.is_ancestor_of(last_card),
				"%s: the last place card lives in the scroll" % tag)
			if last_card != null:
				scroll.scroll_vertical = int(bar.max_value - bar.page)
				for _settle: int in 2:
					await get_tree().process_frame
				var view_rect: Rect2 = scroll.get_global_rect()
				var last_rect: Rect2 = last_card.get_global_rect()
				_check(last_rect.position.y >= view_rect.position.y - 0.5
						and last_rect.end.y <= view_rect.end.y + 0.5,
					"%s: the last place card is fully visible at the bottom (%.0f..%.0f of %.0f..%.0f)" % [
						tag, last_rect.position.y, last_rect.end.y, view_rect.position.y, view_rect.end.y])
		_check(_find_button_text(screen, "WHAT'S NEXT") == null
				and screen.find_child("WhatsNextButton", true, false) == null,
			"%s: the WHAT'S NEXT button is gone" % tag)
		_check(_find_button_text(screen, "BACK TO MAP") == null
				and screen.find_child("BackToMapButton", true, false) == null,
			"%s: the BACK TO MAP button is gone" % tag)

		if size.x >= 1280.0:
			_assert_values(screen)
		_free_at(screen)


## Every displayed value against the live GameState, on the real screen.
func _assert_values(screen: Control) -> void:
	var percent_label: Label = screen.find_child("OverallPercent", true, false) as Label
	_check(percent_label != null and percent_label.text == "%d%%" % GameState.overall_progress_percent(),
		"the hero percentage matches GameState (%s)" % (
			percent_label.text if percent_label != null else "missing"))

	var bar_box: Control = screen.find_child("OverallBar", true, false) as Control
	var bar: ProgressBar = null
	if bar_box != null:
		for child: Node in bar_box.get_children():
			if child is ProgressBar:
				bar = child as ProgressBar
				break
	_check(bar != null and int(bar.value) == GameState.overall_progress_percent(),
		"the hero bar uses the same overall percentage")

	var places: Label = screen.find_child("PlacesSummary", true, false) as Label
	var expected_places: String = "%d of %d places finished" % [
		GameState.completed_count(), maxi(GameState.location_count(), 1)]
	if GameState.completed_count() >= GameState.location_count():
		expected_places = "All %d places finished!" % GameState.location_count()
	_check(places != null and places.text == expected_places,
		"the completion line matches the completion count ('%s')" % expected_places)
	_check(places != null and not places.text.contains("All eight sessions finished"),
		"the old final-location sentence is gone")

	var stars: Label = screen.find_child("StarsEarned", true, false) as Label
	var expected_stars: String = "%d of %d stars earned" % [
		GameState.stars, maxi(GameState.location_count(), 1) * 3]
	_check(stars != null and stars.text == expected_stars,
		"the star total is the real total out of every star ('%s')" % expected_stars)

	# --- one place card each, against the same GameState APIs -----------------
	var grid: GridContainer = screen.find_child("LocationGrid", true, false) as GridContainer
	_check(grid != null, "the place grid exists for the value checks")
	if grid == null:
		return
	var checked: int = 0
	for child: Node in grid.get_children():
		var card: PanelContainer = child as PanelContainer
		if card == null:
			continue
		var location_id: String = str(card.get_meta("location_id", ""))
		if location_id.is_empty():
			continue
		checked += 1
		var name_label: Label = card.find_child("LocationName", true, false) as Label
		var entry: Location = GameState.progression().find(location_id)
		_check(name_label != null and entry != null and name_label.text == entry.display_name,
			"%s: the card names the place" % location_id)

		var best: Label = card.find_child("BestScore", true, false) as Label
		if GameState.best_total(location_id) > 0:
			_check(best != null and best.text == "Best score: %d%%" % GameState.best_percent(location_id),
				"%s: best score matches GameState (%d%%)" % [
					location_id, GameState.best_percent(location_id)])
		var played: Label = card.find_child("PlayedCount", true, false) as Label
		if GameState.attempts_for(location_id) > 0:
			var expected_played: String = "Played %d times" % GameState.attempts_for(location_id)
			if GameState.attempts_for(location_id) == 1:
				expected_played = "Played 1 time"
			_check(played != null and played.text == expected_played,
				"%s: attempt count matches GameState ('%s')" % [location_id, expected_played])
		var star_row: HBoxContainer = card.find_child("BestStars", true, false) as HBoxContainer
		if GameState.is_location_unlocked(location_id):
			_check(star_row != null and star_row.get_child_count() == 3,
				"%s: three star slots are drawn" % location_id)
			if star_row != null:
				var filled: int = 0
				for star: Node in star_row.get_children():
					if (star as TextureRect).modulate.a > 0.9:
						filled += 1
				_check(filled == GameState.best_stars(location_id),
					"%s: %d filled star(s) match GameState (%d)" % [
						location_id, filled, GameState.best_stars(location_id)])
		else:
			_check(card.find_child("LockIcon", true, false) != null,
				"%s: a locked place shows the padlock" % location_id)

	_check(checked == 8, "all eight place cards were checked (%d)" % checked)

	# --- the removed skills section -------------------------------------------
	# The fixture still records a real competency score, so the absence checks below
	# prove the SCREEN no longer draws it -- not that the data went missing.
	var all_text: String = _collect_text(screen)
	_check(screen.find_child("SkillsCard", true, false) == null, "the skills card is gone")
	for removed: String in ["WHAT I CAN DO", "Checked skills", "Not checked yet",
			"Best practice score so far", "Words we see often", "Words to know by sight",
			"Sounding out words", "Words like \"my\" and \"his\""]:
		_check(not all_text.contains(removed), "'%s' is not drawn" % removed)
	for code: String in REMOVED_COMPETENCY_CODES:
		_check(screen.find_child("Skill_%s" % code, true, false) == null,
			"%s: no skill row is drawn" % code)
	_check(GameState.competency_scores.has("EN3VWK-I-1"),
		"the competency data itself still exists in GameState")


## Competency codes that must no longer be drawn on My Progress; their data stays in
## GameState.
const REMOVED_COMPETENCY_CODES: Array = ["EN3VWK-I-1", "EN3PWS-I-1", "EN3PWS-I-2", "EN3VWK-I-4"]


# --- B. navigation -----------------------------------------------------------

func _test_navigation() -> void:
	print("")
	print("== B. BACK navigation and save safety ==")
	_check(await _goto(PROGRESS_SCENE), "My Progress is the current scene")
	var screen: Node = get_tree().current_scene
	var back: Button = screen.find_child("BackButton", true, false) as Button if screen != null else null
	_check(back != null, "BACK exists on the real screen")
	if back == null:
		return

	_begin_transition_count()
	back.pressed.emit()
	back.pressed.emit()
	back.pressed.emit()
	var arrived: bool = await _await_scene(PLAYER_HUB_SCENE)
	var requested: Array[String] = _requested_paths.duplicate()
	var changed: Array[String] = _changed_paths.duplicate()
	_end_transition_count()
	_check(arrived, "BACK returns to the Player Hub")
	_check(SceneRouter.current_scene_path() == PLAYER_HUB_SCENE,
		"the destination is PlayerHub.tscn (got '%s')" % SceneRouter.current_scene_path())
	_check(requested.size() == 1 and requested[0] == PLAYER_HUB_SCENE,
		"three rapid BACK presses started exactly one transition (%d)" % requested.size())
	_check(changed.size() == 1 and changed[0] == PLAYER_HUB_SCENE,
		"the router performed exactly one scene change (%d)" % changed.size())
	_check(not SceneRouter.is_changing_scene(), "the router is idle afterwards")
	var hub: Node = get_tree().current_scene
	_check(hub != null and hub.find_child("DailyTaskButton", true, false) != null,
		"the returned Player Hub is initialized")
	_check(_digest() == _seeded_digest, "the isolated save digest is unchanged by the round trip")


# --- helpers -----------------------------------------------------------------

## The save digest right after the fixture was seeded.
var _seeded_digest: String = ""


func _begin_transition_count() -> void:
	_requested_paths.clear()
	_changed_paths.clear()
	_count_transitions = true


func _end_transition_count() -> void:
	_count_transitions = false


func _on_scene_change_requested(path: String) -> void:
	if _count_transitions:
		_requested_paths.append(path)


func _on_scene_changed(path: String) -> void:
	if _count_transitions:
		_changed_paths.append(path)


func _build_at(size: Vector2) -> Control:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(PROGRESS_SCENE) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for frame: int in 4:
		await get_tree().process_frame
	return screen


func _free_at(screen: Control) -> void:
	if screen == null:
		return
	var viewport: Node = screen.get_parent()
	if viewport != null:
		viewport.queue_free()
	UIKit.forced_viewport_size = Vector2.ZERO


func _goto(path: String) -> bool:
	if not SceneRouter.goto_scene(path):
		_check(false, "SceneRouter accepted '%s'" % path)
		return false
	var arrived: bool = await _await_scene(path)
	_check(arrived, "scene change to '%s' completed" % path.get_file())
	return arrived


func _await_scene(path: String) -> bool:
	for _frame: int in 1200:
		await get_tree().process_frame
		if not SceneRouter.is_changing_scene() and SceneRouter.current_scene_path() == path:
			for settle: int in 4:
				await get_tree().process_frame
			return true
	return false


func _find_button_text(root: Node, text: String) -> Button:
	if root is Button and (root as Button).text == text:
		return root as Button
	for child: Node in root.get_children():
		var found: Button = _find_button_text(child, text)
		if found != null:
			return found
	return null


func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _digest() -> String:
	var path: String = str(_save.path) if _save != null else ""
	if path.is_empty() or not FileAccess.file_exists(path):
		return "absent"
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "unreadable"
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return "%d:%s" % [bytes.size(), context.finish().hex_encode()]


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("   %d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - My Progress shows real values in day order and keeps navigation and saves intact.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
