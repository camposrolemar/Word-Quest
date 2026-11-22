extends Node
## DIAGNOSTIC TOOL — renders real game screens to PNG so the layout can be inspected.
##
## Not part of the game. Run it windowed (no --headless) so a real renderer is
## available, then capture each screen's viewport. Writes outside `res://` (see `review_paths.gd`),
## to `<project>-review/build/screenshots/`, so the captures are never imported as textures.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 scenes/tools/capture_screens.tscn

var _out_dir: String = ReviewPaths.build_screenshots() + "/"

## The mid-journey profile below is built with `record_attempt`, which autosaves. The captures
## are only diagnostic, so they write to a disposable save and never to the player's profile.
var _save: TestSaveGuard = null

const TARGETS: Array = [
	{"name": "01_title", "scene": "res://scenes/ui/TitleScreen.tscn"},
	{"name": "02_character_select", "scene": "res://scenes/ui/CharacterSelect.tscn"},
	{"name": "03_player_hub", "scene": "res://scenes/ui/PlayerHub.tscn"},
	# OFFICIAL VILLAGE: the production 3D village is captured by
	# scripts/tools/capture_world.gd. The retired 2D map capture was removed with the scene.
	{"name": "05_day1_home", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "home"},
	{"name": "06_day2_road", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "road"},
	{"name": "07_day3_church", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "church"},
	{"name": "08_day4_store", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "sari_sari_store"},
	{"name": "09_day5_farm", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "farm"},
	{"name": "10_day6_gym", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "gymnasium"},
	{"name": "11_day7_spring", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "libuacan_cold_spring"},
	{"name": "12_day8_school", "scene": "res://scenes/gameplay/ActivitySession.tscn", "session": "school"},
	{"name": "13_location_preview", "scene": "res://scenes/ui/LocationPreview.tscn", "session": "home"},
	{"name": "14_my_progress", "scene": "res://scenes/ui/MyProgressScreen.tscn"},
	{"name": "15_in_progress", "scene": "res://scenes/ui/InProgressScreen.tscn"},
	{"name": "16_settings", "scene": "res://scenes/ui/SettingsScreen.tscn"},
	{"name": "17_credits", "scene": "res://scenes/ui/CreditsScreen.tscn"},
	{"name": "18_level_complete", "scene": "res://scenes/ui/LevelComplete.tscn"},
	{"name": "19_home_word_corner", "scene": "res://scenes/ui/HomeWordCorner.tscn"},
	{"name": "20_daily_word_warmup", "scene": "res://scenes/ui/HomeWordCorner.tscn", "entry_view": "daily"},
	{"name": "21_home_activity_select", "scene": "res://scenes/ui/HomeActivitySelect.tscn"},
]

## Godot consumes --resolution as an engine argument, so OS.get_cmdline_args() never
## sees it and the logical viewport stays 1280x720 under canvas_items stretching. The
## capture size is therefore taken from the written image, not from here.
var width: int = 1280
var height: int = 720


## Optional filter, so a single screen can be re-rendered on its own:
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 scenes/tools/capture_screens.tscn -- --only=title
var _only: String = ""


func _ready() -> void:
	_save = TestSaveGuard.new("capture_screens")
	DirAccess.make_dir_recursive_absolute(_out_dir)

	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			_only = argument.substr(7)
			break

	# A mid-journey profile so screens render their full contents, and every session is
	# unlocked so each activity renders its real mechanic rather than the locked notice.
	GameState.reset_progress()
	await get_tree().process_frame
	GameState.set_profile("Ana", "ana")
	for entry: Location in GameState.progression().ordered_locations():
		GameState.record_attempt(entry.id, 5, 5)

	await get_tree().process_frame
	var live: Vector2 = get_tree().root.get_visible_rect().size
	print("CAPTURE logical=%dx%d  renderer=%s" % [int(live.x), int(live.y), str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))])

	for target: Dictionary in TARGETS:
		if not _only.is_empty() and not str(target["name"]).contains(_only):
			continue
		await _capture(target)

	print("CAPTURE DONE")
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _capture(target: Dictionary) -> void:
	var label: String = str(target["name"])

	if target.has("session"):
		GameState.active_session_id = str(target["session"])
	# A requested HomeWordCorner view (e.g. the Daily Word Warm-Up) is handed over the same
	# way production does it: the static is read in the scene's _ready() and reset there.
	if target.has("entry_view"):
		HomeWordCorner.entry_view = str(target["entry_view"])

	# Render into the REAL window viewport rather than an offscreen SubViewport, so the
	# PNG is exactly what a player sees on screen at the real window size.
	var screen: Node = load(str(target["scene"])).instantiate()
	get_tree().root.add_child(screen)

	# Long enough for the entry tweens (logo fade, character step-up, button pop) to
	# finish. At 8 frames the capture caught the title screen mid-fade and reported the
	# translucent art as a styling fault when it was only an animation in progress.
	for frame: int in 45:
		await get_tree().process_frame

	var shot_viewport: Viewport = get_tree().root
	var image: Image = shot_viewport.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED %s: no image" % label)
		screen.queue_free()
		await get_tree().process_frame
		return

	# Name the file after the pixels that were actually written. Under canvas_items
	# stretching the root viewport still reports the 1280x720 logical size, so using it
	# here would have labelled a real 854x480 capture as 1281x720.
	var shot_w: int = image.get_width()
	var shot_h: int = image.get_height()
	var suffix: String = ""
	if shot_w != 1280 or shot_h != 720:
		suffix = "_%dx%d" % [shot_w, shot_h]
	var path: String = "%s%s%s.png" % [_out_dir, label, suffix]
	var error: int = image.save_png(path)
	if error == OK:
		print("CAPTURE OK   %s  (%dx%d)" % [label, shot_w, shot_h])
	else:
		print("CAPTURE FAIL %s  error %d" % [label, error])

	screen.queue_free()
	for frame: int in 2:
		await get_tree().process_frame
