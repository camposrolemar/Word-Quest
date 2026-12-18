extends Node
## Production main-menu verification + screenshot tool (TEST-ONLY, not part of the game).
##
## Instantiates the real PlayerHub scene inside a normal game run (autoloads live, the real
## save is already in GameState from boot), then optionally:
##   * --test            presses every menu control through its real `pressed` signal, with
##                       SceneRouter's documented return-host hook intercepting navigation so
##                       the request is verified without leaving this scene;
##   * --capture=<path>  writes a PNG of the actual window framebuffer;
##   * --character=<id>  previews the other character (boy/girl) in memory only.
##
## A TestSaveGuard points SaveSystem at a disposable file before anything can write, and
## finish() proves the player's real save stayed byte-identical across the run.
##
##   godot --path . --resolution 1280x720 --scene res://scenes/tools/main_menu_verify.tscn \
##       -- --test --capture="C:/.../main_menu_1280x720.png"

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const DAILY_WARMUP_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const MIN_TOUCH: float = 56.0

## button name -> expected requested path ("" means "opens an overlay, no scene change")
const NAV_TARGETS: Dictionary = {
	"HomeButton": TITLE_SCENE,
	"AdventureMapButton": MAP_SCENE,
	"DailyTaskButton": DAILY_WARMUP_SCENE,
	"ProgressButton": PROGRESS_SCENE,
	"RewardsButton": "",
	"SettingsButton": SETTINGS_SCENE,
}

var _save: TestSaveGuard = null
var _capture_path: String = ""
var _run_test: bool = false
var _character_override: String = ""
## --completed seeds a finished journey so the hero's completion copy is exercised
## instead of its next-destination copy. Disposable save only, like everything here.
var _completed_journey: bool = false
var _failures: int = 0
var _nav_log: Array[String] = []
var _hub: Control = null


func _ready() -> void:
	_save = TestSaveGuard.new("main_menu_verify")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			_capture_path = argument.substr(10)
		elif argument == "--test":
			_run_test = true
		elif argument.begins_with("--character="):
			_character_override = argument.substr(12)
		elif argument == "--completed":
			_completed_journey = true

	# GameState already loaded the real save during autoload boot. The override is
	# in-memory only: set_profile() never writes, and the guard covers even that.
	if not _character_override.is_empty() and GameState.player_name.strip_edges() != "":
		GameState.set_profile(GameState.player_name, _character_override)
	if GameState.player_name.strip_edges().is_empty():
		# An isolated test save starts profile-less, and the hub redirects a
		# profile-less arrival to Character Select -- which frees this tool mid-run
		# and leaves its window open forever. Seed the same synthetic profile the
		# capture tools use; set_profile never writes and the guard covers the rest.
		var seed_character: String = _character_override if not _character_override.is_empty() else "girl"
		GameState.set_profile("Ana", seed_character)
		GameState.record_attempt("home", 5, 5)
	if _completed_journey:
		for entry: Location in GameState.progression().ordered_locations():
			GameState.record_attempt(entry.id, 5, 5)

	print("VERIFY profile name='%s' character='%s' level=%d stars=%d hearts=%d" % [
		GameState.player_name, GameState.character_id, GameState.level, GameState.stars, GameState.hearts])

	var packed: PackedScene = load("res://scenes/ui/PlayerHub.tscn") as PackedScene
	if packed == null:
		_fail("PlayerHub.tscn failed to load")
		_finish(1)
		return
	_hub = packed.instantiate() as Control
	# Deferred: the root node is still setting up its own children while this scene's
	# _ready() runs, and Godot refuses add_child() on a busy parent.
	get_tree().root.add_child.call_deferred(_hub)
	for frame: int in 60:
		if _hub.is_inside_tree():
			break
		await get_tree().process_frame
	if not _hub.is_inside_tree():
		_fail("the hub joined the scene tree")
		_finish(1)
		return

	# Long enough for the live village backdrop (~1s build), the character viewport and
	# the entry tweens to settle.
	for frame: int in 150:
		await get_tree().process_frame
	if not is_instance_valid(_hub):
		_finish(1)
		return

	if _run_test:
		await _exercise()
		for frame: int in 45:
			await get_tree().process_frame
	if not _capture_path.is_empty():
		_capture()
	_finish(0)


func _finish(_ignored: int) -> void:
	var save_ok: bool = _save.finish()
	_check(save_ok, "the real save file is byte-identical after the run (TestSaveGuard)")
	print("VERIFY RESULT %s (%d failed check(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _on_navigation(path: String) -> void:
	_nav_log.append(path)
	print("VERIFY NAV -> %s" % path)
	# The village flow shows its loading card before requesting the scene; with the
	# transition intercepted there is no real change, so the card must be put away here
	# or it would cover the rest of the run.
	if path == MAP_SCENE and _hub != null:
		var loading: Control = _hub.find_child("VillageLoadingOverlay", true, false) as Control
		if loading != null:
			loading.visible = false


func _exercise() -> void:
	if not SceneRouter.set_return_host(self, Callable(self, "_on_navigation")):
		_fail("SceneRouter accepted the preview return host")
		return

	var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
	# Controls lay out in LOGICAL canvas coordinates; under canvas_items + expand the
	# logical canvas is larger than the physical window, and it is the logical canvas the
	# screen must fit inside (the stretch mode guarantees it is fully visible).
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var wide: bool = window_size.x >= 900.0 and window_size.x > window_size.y * 1.16
	print("VERIFY layout=%s at window %dx%d (logical %.0fx%.0f)" % [
		"wide" if wide else "compact", int(window_size.x), int(window_size.y),
		viewport_size.x, viewport_size.y])

	# Profile truth: the displayed name is the stored name.
	var expected_name: String = GameState.player_name.strip_edges()
	expected_name = expected_name if not expected_name.is_empty() else "Young Explorer"
	_check(_label_with_text(expected_name), "the profile card displays '%s'" % expected_name)

	# Journey truth: the hero's one line comes from the same progression state the
	# hub reads. The completion message is expected ONLY when GameState reports a
	# genuinely finished journey -- every session completed, not merely an empty
	# current mission -- and while the journey runs the line names the real next
	# destination. Nothing destination-shaped is hardcoded on either side.
	var expected_line: String = ""
	var mission_id: String = GameState.current_mission_id()
	var progression: ProgressionService = GameState.progression()
	if GameState.is_journey_complete():
		expected_line = "ALL SESSIONS COMPLETED!"
		_check(GameState.location_count() > 0 \
				and GameState.completed_count() == GameState.location_count(),
			"all %d sessions are genuinely completed in this seed" % GameState.location_count())
	elif not mission_id.is_empty():
		var entry: Location = progression.find(mission_id) if progression != null else null
		expected_line = "Next destination: %s" % entry.display_name \
			if entry != null else ""
	_check(expected_line.is_empty() or _label_with_text(expected_line),
		"the hero shows the real location line '%s'" % expected_line)
	if progression != null and not progression.final_location_id().is_empty():
		var final_entry: Location = progression.find(progression.final_location_id())
		if final_entry != null:
			_check(_find_by_text(_hub, "Label", "Last destination: %s" % final_entry.display_name) == null,
				"the hero no longer shows a last-destination line")

	# The removed hero copy stays removed: no welcome sentence, no journey-status
	# caption or completion sentence, and the old long title is gone.
	for forbidden: String in [
		"ADVENTURE MAP",
		"Explore the village and discover new words!",
		"CONTINUE YOUR JOURNEY",
		"JOURNEY COMPLETE",
		"COMPLETE ALL SESSIONS!",
		"Explore the village and find new words!",
		"All eight places are finished!",
	]:
		_check(_find_by_text(_hub, "Label", forbidden) == null,
			"the hero no longer shows '%s'" % forbidden)

	# The menu's required hierarchy is present as separate, readable labels: the PLAY
	# title and the four tile titles. The character greeting bubble is gone.
	for required: String in [
		"PLAY",
		"DAILY TASK",
		"MY PROGRESS",
		"MY REWARDS",
		"SETTINGS",
	]:
		_check(_label_with_text(required), "the dashboard shows '%s'" % required)

	# The XP readout and its bar must stay inside the profile card's own contour. This is
	# the defect the old side-by-side readout had: the label rectangle ended on the painted
	# border, so the last glyph was cut by the rounded corner at 1280x720.
	var profile: PanelContainer = _hub.find_child("ProfilePanel", true, false) as PanelContainer
	var xp_label: Label = _hub.find_child("XpLabel", true, false) as Label
	var xp_track: Control = _hub.find_child("XpTrack", true, false) as Control
	_check(profile != null and xp_label != null and xp_track != null,
		"the profile card, XP label and XP bar all exist")
	if profile != null and xp_label != null and xp_track != null:
		var profile_rect: Rect2 = profile.get_global_rect()
		var style: StyleBox = profile.get_theme_stylebox("panel")
		var pad_l: float = style.get_margin(SIDE_LEFT) if style != null else 0.0
		var pad_r: float = style.get_margin(SIDE_RIGHT) if style != null else 0.0
		var inside: bool = xp_label.get_global_rect().position.x >= profile_rect.position.x + pad_l - 0.5 \
			and xp_label.get_global_rect().end.x <= profile_rect.end.x - pad_r + 0.5 \
			and xp_track.get_global_rect().position.x >= profile_rect.position.x + pad_l - 0.5 \
			and xp_track.get_global_rect().end.x <= profile_rect.end.x - pad_r + 0.5
		_check(inside, "the XP readout and bar stay inside the profile card (label %.0f..%.0f, card %.0f..%.0f)" % [
			xp_label.get_global_rect().position.x, xp_label.get_global_rect().end.x,
			profile_rect.position.x, profile_rect.end.x])

	# Premium top row: a compact brand card (not a full-width banner) beside a
	# profile card whose name is a headline, in wide landscape. Font sizes are
	# read from the live labels at the 1280x720 design scale.
	var brand: Control = _hub.find_child("HeaderCard", true, false) as Control
	var brand_title: Label = _find_by_text(_hub, "Label", "WORD QUEST") as Label
	var name_label: Label = _find_by_text(_hub, "Label", expected_name) as Label
	_check(brand != null and brand_title != null and name_label != null,
		"the brand card, its title and the player name label exist")
	if brand != null and brand_title != null and name_label != null:
		_check(brand_title.get_theme_font_size("font_size") >= 36,
			"the brand title is headline-sized (%dpx)" % brand_title.get_theme_font_size("font_size"))
		_check(name_label.get_theme_font_size("font_size") >= 28,
			"the player name is headline-sized (%dpx)" % name_label.get_theme_font_size("font_size"))
	if wide and profile != null and brand != null:
		_check(brand.size.x >= 380.0 and brand.size.x <= 470.0,
			"the brand card is compact, not full-width (%.0fpx wide)" % brand.size.x)
		_check(profile.global_position.x >= brand.get_global_rect().end.x - 1.0 \
				and absf(profile.global_position.y - brand.global_position.y) <= 2.0,
			"brand and profile share the top row (brand %.0f..%.0f, profile x=%.0f y=%.0f)" % [
				brand.global_position.x, brand.get_global_rect().end.x,
				profile.global_position.x, profile.global_position.y])

	# The hierarchy the redesign is built around: one tall full-width hero, then four
	# equal tiles in a 2x2 grid, each on its own pastel surface.
	var hero: Button = _hub.find_child("AdventureMapButton", true, false) as Button
	var daily: Button = _hub.find_child("DailyTaskButton", true, false) as Button
	var progress: Button = _hub.find_child("ProgressButton", true, false) as Button
	var rewards: Button = _hub.find_child("RewardsButton", true, false) as Button
	var settings_tile: Button = _hub.find_child("SettingsButton", true, false) as Button
	_check(hero != null and daily != null and progress != null \
			and rewards != null and settings_tile != null,
		"the hero and all four tiles exist")
	if hero != null and daily != null and progress != null \
			and rewards != null and settings_tile != null:
		_check(hero.size.y > daily.size.y + 4.0 and hero.size.x > daily.size.x + 4.0,
			"the hero is taller and wider than a tile (hero %.0fx%.0f, tile %.0fx%.0f)" % [
				hero.size.x, hero.size.y, daily.size.x, daily.size.y])
		_check(absf(daily.global_position.y - progress.global_position.y) <= 2.0 \
				and rewards.global_position.y > daily.global_position.y + 4.0 \
				and absf(rewards.global_position.y - settings_tile.global_position.y) <= 2.0,
			"the tiles form two rows of two (Daily/Progress over Rewards/Settings)")
		var fills: Array[Color] = []
		for tile: Button in [daily, progress, rewards, settings_tile]:
			var box: StyleBoxFlat = tile.get_theme_stylebox("normal") as StyleBoxFlat
			fills.append(box.bg_color if box != null else Color.BLACK)
		var distinct: bool = fills[0] != fills[1] and fills[0] != fills[2] \
			and fills[0] != fills[3] and fills[1] != fills[2] \
			and fills[1] != fills[3] and fills[2] != fills[3]
		_check(distinct, "each tile has its own pastel surface")

	# Every control, pressed for real.
	for button_name: String in NAV_TARGETS:
		_nav_log.clear()
		var button: Button = _hub.find_child(button_name, true, false) as Button
		if button == null:
			_fail("control '%s' exists" % button_name)
			continue
		if not button.is_visible_in_tree():
			_fail("control '%s' is visible" % button_name)
			continue
		if button.disabled:
			_fail("control '%s' is enabled" % button_name)
			continue
		var expected: String = str(NAV_TARGETS[button_name])
		button.pressed.emit()
		await get_tree().process_frame
		if expected.is_empty():
			var overlay: Control = _hub.find_child("RewardsOverlay", true, false) as Control
			_check(overlay != null and overlay.visible, "%s opens the rewards overlay" % button_name)
			if overlay != null and overlay.visible:
				var close: Button = _button_with_text(overlay, "CLOSE")
				if close != null:
					close.pressed.emit()
					await get_tree().process_frame
					_check(not overlay.visible, "CLOSE hides the rewards overlay")
				else:
					_fail("rewards overlay has a CLOSE button")
			continue
		_check(_nav_log.has(expected), "%s requests %s" % [button_name, expected.get_file()])

	# Geometry: every visible button meets the 56px floor and (unless inside a scroll
	# container, where sitting below the fold is the point) stays inside the window.
	var audit: Array = []
	_collect_buttons(_hub, audit)
	var scroll_checked: int = 0
	for record: Dictionary in audit:
		var button: Button = record["button"]
		var rect: Rect2 = record["rect"]
		_check(rect.size.x >= MIN_TOUCH - 0.5 and rect.size.y >= MIN_TOUCH - 0.5,
			"%s meets the touch floor (%dx%d)" % [button.name, int(rect.size.x), int(rect.size.y)])
		if not bool(record["scrolled"]):
			var inside: bool = rect.position.x >= -0.5 and rect.position.y >= -0.5
			inside = inside and rect.end.x <= viewport_size.x + 0.5
			inside = inside and rect.end.y <= viewport_size.y + 0.5
			_check(inside, "%s stays inside the window (%.0f,%.0f %.0fx%.0f)" % [
				button.name, rect.position.x, rect.position.y, rect.size.x, rect.size.y])
		else:
			scroll_checked += 1
	print("VERIFY audited %d buttons (%d scroll-exempt)" % [audit.size(), scroll_checked])

	# At the 1280x720 design size the wide left column must fit WITHOUT scrolling --
	# a scrollbar there would mean content is cut at the primary target resolution.
	if wide and is_equal_approx(window_size.x, 1280.0) and is_equal_approx(window_size.y, 720.0):
		var left_scroll: ScrollContainer = _hub.find_child("LeftScroll", true, false) as ScrollContainer
		_check(left_scroll != null, "the wide layout has its LeftScroll container")
		if left_scroll != null:
			await get_tree().process_frame
			_check(not left_scroll.get_v_scroll_bar().visible,
				"everything fits at 1280x720 without a scrollbar")

	# The selected character's live showcase exists.
	var stage: SubViewport = _hub.find_child("CharacterStage", true, false) as SubViewport
	_check(stage != null and stage.get_child_count() > 0,
		"the %s character showcase viewport is built" % GameState.character_id)

	SceneRouter.clear_return_host(self)


func _collect_buttons(node: Node, out: Array) -> void:
	var in_scroll: bool = node is ScrollContainer
	for child: Node in node.get_children():
		if child is Control:
			var control: Control = child
			if control is Button and control.is_visible_in_tree() and not (control as Button).disabled:
				var scrolled: bool = in_scroll or _has_scroll_ancestor(control)
				out.append({"button": control, "rect": Rect2(control.global_position, control.size), "scrolled": scrolled})
		_collect_buttons(child, out)


func _has_scroll_ancestor(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _label_with_text(text: String) -> bool:
	return _find_by_text(_hub, "Label", text) != null


func _button_with_text(root: Node, text: String) -> Button:
	return _find_by_text(root, "Button", text) as Button


func _find_by_text(node: Node, cls: String, text: String) -> Node:
	for child: Node in node.get_children():
		if child.is_class(cls):
			var value: Variant = child.get("text")
			if value != null and str(value) == text:
				return child
		var deep: Node = _find_by_text(child, cls, text)
		if deep != null:
			return deep
	return null


func _capture() -> void:
	var base: String = _capture_path.get_base_dir()
	if not base.is_empty():
		DirAccess.make_dir_recursive_absolute(base)
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		_fail("capture produced an image")
		return
	var error: int = image.save_png(_capture_path)
	if error == OK:
		print("VERIFY CAPTURE OK %s (%dx%d)" % [_capture_path, image.get_width(), image.get_height()])
	else:
		_fail("capture saved (error %d)" % error)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("VERIFY ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("VERIFY FAIL %s" % label)
