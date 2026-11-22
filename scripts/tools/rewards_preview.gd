extends Node
## DIAGNOSTIC TOOL — opens the Player Hub's MY REWARDS overlay with a seeded profile and
## writes a PNG, so the reward collection can be inspected with zero, partial and fully
## earned stars at any window resolution.
##
## Not part of the game. Every seeded attempt is written through `record_attempt`, which
## autosaves, so a TestSaveGuard points SaveSystem at a disposable file first and `finish()`
## proves the player's real profile is byte-identical afterwards.
##
##   Godot --path . --resolution 1280x720 scenes/tools/rewards_preview.tscn -- --state=partial
##
## States:
##   zero    - a fresh profile that has never played, so nothing is earned
##   partial - mixed real ratings: 3/2/1 stars, one completed-but-0-star session, rest unplayed
##   full    - every location finished with a perfect 5/5
##
## The REAL hub scene is instantiated (autoloads live, the same overlay production builds) and
## its own `_toggle_rewards()` opens the popup, rather than the tool rebuilding any UI.

const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

var _state: String = "partial"
var _capture_path: String = ""
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("rewards_preview")

	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--state="):
			_state = argument.substr(8).strip_edges().to_lower()
		elif argument.begins_with("--capture="):
			_capture_path = argument.substr(10).strip_edges()
	if not ["zero", "partial", "full"].has(_state):
		push_warning("rewards_preview: unknown state '%s', using 'partial'." % _state)
		_state = "partial"

	GameState.reset_progress()
	await get_tree().process_frame
	GameState.set_profile("Ana", "ana")
	_seed()
	await get_tree().process_frame

	var hub: Node = load(HUB_SCENE).instantiate()
	get_tree().root.add_child(hub)
	for frame: int in 8:
		await get_tree().process_frame

	hub.call("_toggle_rewards")
	# The popup fades in over 0.16s and the hub runs its entry tweens; 45 frames is the
	# same settle window the screen-capture tool uses.
	for frame: int in 45:
		await get_tree().process_frame

	print("REWARDS state=%s total_stars=%d completed=%d" % [
		_state, GameState.stars, GameState.completed_count()])
	for entry: Location in GameState.progression().ordered_locations():
		print("REWARDS   %-20s stars=%d completed=%s" % [
			entry.id, GameState.best_stars(entry.id),
			str(GameState.is_mission_completed(entry.id))])

	_capture()
	var failures: int = _verify(hub)

	var guard_ok: bool = _save.finish()
	get_tree().quit(0 if guard_ok and failures == 0 else 1)


## Proves the popup is reading the same saved data the game reads, and that every row is
## fully visible. These are assertions about the REAL hub instance, not about this tool.
func _verify(hub: Node) -> int:
	var failures: int = 0
	var window: Vector2 = get_tree().root.get_visible_rect().size
	var overlay: Control = hub.find_child("RewardsOverlay", true, false) as Control
	var card: Control = hub.find_child("RewardsCard", true, false) as Control
	var scroll: ScrollContainer = hub.find_child("RewardsScroll", true, false) as ScrollContainer
	var total_label: Label = hub.find_child("RewardsTotalStars", true, false) as Label
	var places_label: Label = hub.find_child("RewardsPlaces", true, false) as Label
	var empty_note: Control = hub.find_child("RewardsEmptyState", true, false) as Control
	var close_button: Button = hub.find_child("RewardsCloseButton", true, false) as Button
	var tile: Button = hub.find_child("RewardTile", true, false) as Button

	failures += _expect(overlay != null and overlay.visible, "the popup opens")
	failures += _expect(card != null and _inside(card, Vector2.ZERO, window),
		"the popup card stays inside the %dx%d window" % [int(window.x), int(window.y)])
	failures += _expect(total_label != null and total_label.text == str(GameState.stars),
		"the summary shows the saved star count (%s)" % str(GameState.stars))
	failures += _expect(places_label != null and places_label.text ==
		"Places completed: %d of %d" % [
			GameState.completed_count(), maxi(GameState.location_count(), 1)],
		"the summary shows the saved completion count")

	var sum: int = 0
	for entry: Location in GameState.progression().ordered_locations():
		var location_id: String = entry.id
		var earned: int = GameState.best_stars(location_id)
		var completed: bool = GameState.is_mission_completed(location_id)
		sum += earned

		var row: Control = hub.find_child("Reward_%s" % location_id, true, false) as Control
		var stars_host: HBoxContainer = row.find_child("Stars", true, false) as HBoxContainer
		var name_label: Label = row.find_child("Name", true, false) as Label
		var status_label: Label = row.find_child("StatusText", true, false) as Label

		var filled: int = 0
		for star_holder: Node in stars_host.get_children():
			if star_holder is HBoxContainer:
				for child: Node in star_holder.get_children():
					var tex: TextureRect = child as TextureRect
					if tex != null and tex.modulate == Color.WHITE:
						filled += 1
		failures += _expect(filled == earned,
			"%s draws %d filled star(s) for its saved rating %d" % [location_id, filled, earned])

		var expected_status: String = "NOT YET"
		if completed:
			expected_status = "COMPLETED" if earned > 0 else "NO STARS YET"
		failures += _expect(status_label.text == expected_status,
			"%s reads '%s' (got '%s')" % [location_id, expected_status, status_label.text])

		# clip_text is false, so a label narrower than its text would push the row wider
		# than the card. Both checks are needed: the label must fit its own box AND the
		# row must fit the collection viewport.
		failures += _expect(
			name_label.get_combined_minimum_size().x <= name_label.size.x + 0.5,
			"%s name fits its column ('%s')" % [location_id, entry.display_name])
		failures += _expect(_inside(row, scroll.global_position, scroll.size),
			"%s row is fully inside the collection viewport" % location_id)

	failures += _expect(sum == GameState.stars,
		"the row ratings add up to the summary total (%d)" % sum)
	failures += _expect(empty_note != null and empty_note.visible == (GameState.stars <= 0),
		"the zero-star note shows only when nothing is earned")

	if close_button != null:
		close_button.pressed.emit()
		failures += _expect(not overlay.visible, "CLOSE dismisses the popup")
	if tile != null:
		tile.pressed.emit()
		failures += _expect(overlay.visible, "the My Rewards tile opens it again")

	print("REWARDS VERIFY %s (%d failed check(s))" % [
		"PASS" if failures == 0 else "FAIL", failures])
	return failures


func _expect(ok: bool, label: String) -> int:
	print("REWARDS %s %s" % ["ok  " if ok else "FAIL", label])
	return 0 if ok else 1


func _inside(control: Control, origin: Vector2, area: Vector2) -> bool:
	var start: Vector2 = control.global_position
	var end: Vector2 = start + control.size
	return start.x >= origin.x - 0.5 and start.y >= origin.y - 0.5 \
		and end.x <= origin.x + area.x + 0.5 and end.y <= origin.y + area.y + 0.5


## Seeds only through the real progression API, so stars, completion flags and the total
## counter are exactly what a player's save would hold.
func _seed() -> void:
	if _state == "zero":
		return

	var ids: Array[String] = []
	for entry: Location in GameState.progression().ordered_locations():
		ids.append(entry.id)

	if _state == "full":
		for location_id: String in ids:
			GameState.record_attempt(location_id, 5, 5)
		return

	# partial: 90%+ => 3 stars, 70% => 2, 50% => 1, 40% => 0 stars but a real completed
	# session. The remaining locations are untouched, which is what surfaces the empty
	# star slots and the "not yet" state side by side with earned rows.
	var plan: Dictionary = {
		"home": [5, 5],
		"road": [4, 5],
		"church": [3, 5],
		"sari_sari_store": [2, 5],
	}
	for location_id: String in plan.keys():
		var score: Array = plan[location_id] as Array
		GameState.record_attempt(location_id, int(score[0]), int(score[1]))


func _capture() -> void:
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("REWARDS CAPTURE FAILED: no image")
		return

	# Name the file after the pixels actually written, like capture_screens.gd does, so the
	# three required resolutions never overwrite each other.
	var suffix: String = ""
	if image.get_width() != 1280 or image.get_height() != 720:
		suffix = "_%dx%d" % [image.get_width(), image.get_height()]

	var path: String = _capture_path
	if path.is_empty():
		path = "%s/rewards_%s%s.png" % [ReviewPaths.build_screenshots(), _state, suffix]
	else:
		path = path.get_basename() + suffix + ".png"

	var folder: String = path.get_base_dir()
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
	var error: int = image.save_png(path)
	print("REWARDS CAPTURE %s (%dx%d) err=%d" % [
		path, image.get_width(), image.get_height(), error])
