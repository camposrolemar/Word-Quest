class_name ActivityOverlay3D
extends CanvasLayer
## Hosts the shipped 2D screens over the 3D village, and hands control back to the village
## afterwards without rebuilding it.
##
## This overlay does not reimplement any learning content. It sets the same
## `GameState.active_session_id` the shipped flow sets and instantiates the real
## `scenes/gameplay/ActivitySession.tscn` unchanged, on a layer above the 3D world, so the
## eight mechanics, the progression gate and the scoring are literally the same code that
## ships in 2D. The trigger is a world interaction instead of a map marker tap.
##
## ROUND TRIP. `ActivitySession` and `LevelComplete` navigate with `SceneRouter` when the
## learner finishes, quits or replays. Replacing the scene would destroy the village and throw
## away where the learner was standing. So for as long as it is open this overlay registers
## itself as the router's *return host*: every navigation request is handed back here, and the
## village node -- world, NPCs, prop scatter, camera and the learner's position -- is never
## unloaded, re-instantiated or repositioned. A request for one of `HOSTED_SCREENS` swaps the
## hosted screen and keeps the overlay open; a request for anything else means the learner is
## leaving this place, so the overlay closes and the village reappears exactly as it was.
##
## Progression is untouched by all of this. `GameState.record_attempt()` still runs exactly
## once, inside the real `ActivitySession._finish()`, and `LevelComplete` still reads the same
## `last_result` it reads in 2D. The overlay scores nothing, stores nothing and has no
## completion state of its own, so there is no second progression implementation to drift.
##
## Production 3D world activity overlay.

signal closed

const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const HOME_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
## Road, Church and Sari-Sari Store share the four-step Word Trail screen. It is hosted and
## torn down exactly like ActivitySession; the village, camera and player position survive.
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const WORD_TRAIL_LOCATIONS: Array[String] = [
	"road", "church", "sari_sari_store",
	"gymnasium", "farm", "libuacan_cold_spring", "school",
]
## The Home door opens the Day 1 selection screen first; its own nine cards are reached
## through the two choices on it.
const HOME_ACTIVITY_SCENE: String = "res://scenes/ui/HomeActivitySelect.tscn"

## Screens that belong to the activity round trip: a navigation request for one of these keeps
## the overlay open and swaps the hosted screen, exactly as the shipped 2D flow would have
## changed scene. An explicit list rather than a guess at scene names by substring -- these are
## the same paths the hosted screens themselves navigate to, and `_verify_hosted_screens()`
## fails loudly if one stops loading.
const HOSTED_SCREENS: Array[String] = [
	"res://scenes/ui/LevelComplete.tscn",
	"res://scenes/ui/LocationPreview.tscn",
	"res://scenes/ui/HomeActivitySelect.tscn",
	"res://scenes/ui/HomeWordCorner.tscn",
	# Session 1 HOME / LEARN opens this lesson from the hub. It is a hosted screen, not a
	# place change: leaving it out made the router close the overlay and drop the player
	# back in the village instead of showing the lesson.
	"res://scenes/ui/WordCornerActivity.tscn",
	"res://scenes/ui/WordCornerExplore.tscn",
	"res://scenes/ui/WordCornerSimulate.tscn",
	# Session 1 HOME / PLAY opens the two-part Home Word Hunt as its own screen.
	"res://scenes/ui/WordCornerPlay.tscn",
	"res://scenes/ui/WordTrailSession.tscn",
	# Session 2 ROAD / Activity 1 LEARN opens the Safe Road Word Trail as its own screen.
	"res://scenes/ui/SafeRoadWordTrail.tscn",
	"res://scenes/ui/SafeRoadExplore.tscn",
	"res://scenes/ui/SafeRoadSimulate.tscn",
	# Session 2 ROAD / Activity 4 PLAY: The Safe Road Word Trail.
	"res://scenes/ui/SafeRoadPlay.tscn",
	# Session 3 CHURCH / Activity 1 LEARN: Church Word Path.
	"res://scenes/ui/ChurchWordPath.tscn",
	# Session 3 CHURCH / Activity 2 EXPLORE: Church Word Match.
	"res://scenes/ui/ChurchWordMatch.tscn",
	# Session 3 CHURCH / Activity 3 SIMULATE: The Kindness Words at Church.
	"res://scenes/ui/ChurchKindnessWords.tscn",
	# Session 3 CHURCH / Activity 4 PLAY: The Kindness Words at Church.
	"res://scenes/ui/ChurchKindnessPlay.tscn",
	# Session 4 SARI-SARI STORE / Activity 1 LEARN: Store Word Cards.
	"res://scenes/ui/SariSariWordCards.tscn",
	# Session 4 SARI-SARI STORE / Activity 2 EXPLORE: Complete the Store Messages.
	"res://scenes/ui/SariSariStoreMessages.tscn",
	# Session 4 SARI-SARI STORE / Activity 3 SIMULATE: Customer and Storekeeper Dialogue.
	"res://scenes/ui/SariSariStoreDialogue.tscn",
	# Session 4 SARI-SARI STORE / Activity 4 PLAY: Return-the-Purse Mission.
	"res://scenes/ui/SariSariReturnPurse.tscn",
	# Day 5 FARM / Activity 1 LEARN: The Helpful Farm Mission.
	"res://scenes/ui/FarmWordCards.tscn",
	# Day 5 FARM / Activity 2 EXPLORE: The Helpful Farm Mission signboards.
	"res://scenes/ui/FarmExploreSignboards.tscn",
	# Day 5 FARM / Activity 3 SIMULATE: The Helpful Farm Mission simulation.
	"res://scenes/ui/FarmSimulateMission.tscn",
	# Day 5 FARM / Activity 4 PLAY: The Farm Helper Challenge.
	"res://scenes/ui/FarmHelperChallenge.tscn",
	# Day 6 GYMNASIUM / Activity 1 LEARN: Gym Word Badges.
	"res://scenes/ui/GymWordBadges.tscn",
	# Day 6 GYMNASIUM / Activity 2 EXPLORE: Gym Word Hunt.
	"res://scenes/ui/GymWordHunt.tscn",
	# Day 6 GYMNASIUM / Activity 3 SIMULATE: Kind Words Challenge.
	"res://scenes/ui/GymKindWords.tscn",
	# Day 6 GYMNASIUM / Activity 4 PLAY: Gym Sentence Builder.
	"res://scenes/ui/GymSentenceBuilder.tscn",
	# Session 7 LIBUACAN / Activity 1 LEARN: Cold Spring Word Cards.
	"res://scenes/ui/LibuacanWordCards.tscn",
	# Session 8 SCHOOL / Activity 1 LEARN: Maglambing Word Quest Final Challenge.
	"res://scenes/ui/SchoolWordCards.tscn",
	# Session 8 SCHOOL / Activity 2 EXPLORE: Final Challenge - Find the Word.
	"res://scenes/ui/SchoolWordExplore.tscn",
	# Session 8 SCHOOL / Activity 3 SIMULATE: Maglambing Word Quest Final Challenge.
	"res://scenes/ui/SchoolWordSimulate.tscn",
	# Session 8 SCHOOL / Activity 4 PLAY: Maglambing Word Quest Final Challenge.
	"res://scenes/ui/SchoolWordPlay.tscn",
	# Session 7 LIBUACAN / Activity 2 EXPLORE: Libuacan Community Story Hunt.
	"res://scenes/ui/LibuacanStoryHunt.tscn",
	# Session 7 LIBUACAN / Activity 3 SIMULATE (Lost Purse screen).
	"res://scenes/ui/LibuacanLostPurse.tscn",
	# Session 7 LIBUACAN / Activity 4 PLAY: Libuacan Word Quest.
	"res://scenes/ui/LibuacanWordQuest.tscn",
]

## The one hosted screen that plays IN the live village (its live mode detects the host
## village and builds its dressing into it; see SafeRoadWordTrail). Every other hosted
## screen either presents its own backdrop world or is flat 2D, so while one of those is
## on top the retained host village must not keep rendering underneath the overlay.
const LIVE_WORLD_HOSTED_SCREEN: String = "res://scenes/ui/SafeRoadWordTrail.tscn"

## Hosted screens whose own buttons already return the learner to the village. The prototype
## close strip is hidden while one of these is on top, so a 88 x 88 scaffolding button cannot
## land on top of the rewards screen's own action row.
const SELF_NAVIGATING_SCREENS: Array[String] = [
	"res://scenes/ui/LevelComplete.tscn",
	"res://scenes/ui/LocationPreview.tscn",
	"res://scenes/ui/HomeActivitySelect.tscn",
	"res://scenes/ui/HomeWordCorner.tscn",
	# Session 1 HOME / LEARN opens this lesson from the hub. It is a hosted screen, not a
	# place change: leaving it out made the router close the overlay and drop the player
	# back in the village instead of showing the lesson.
	"res://scenes/ui/WordCornerActivity.tscn",
	"res://scenes/ui/WordCornerExplore.tscn",
	"res://scenes/ui/WordCornerSimulate.tscn",
	"res://scenes/ui/WordCornerPlay.tscn",
	"res://scenes/ui/WordTrailSession.tscn",
	"res://scenes/ui/SafeRoadWordTrail.tscn",
	"res://scenes/ui/SafeRoadExplore.tscn",
	"res://scenes/ui/SafeRoadSimulate.tscn",
	# Session 2 ROAD / Activity 4 PLAY: The Safe Road Word Trail.
	"res://scenes/ui/SafeRoadPlay.tscn",
	# Session 3 CHURCH / Activity 1 LEARN: Church Word Path.
	"res://scenes/ui/ChurchWordPath.tscn",
	# Session 3 CHURCH / Activity 2 EXPLORE: Church Word Match.
	"res://scenes/ui/ChurchWordMatch.tscn",
	# Session 3 CHURCH / Activity 3 SIMULATE: The Kindness Words at Church.
	"res://scenes/ui/ChurchKindnessWords.tscn",
	# Session 3 CHURCH / Activity 4 PLAY: The Kindness Words at Church.
	"res://scenes/ui/ChurchKindnessPlay.tscn",
	# Session 4 SARI-SARI STORE / Activity 1 LEARN: Store Word Cards.
	"res://scenes/ui/SariSariWordCards.tscn",
	# Session 4 SARI-SARI STORE / Activity 2 EXPLORE: Complete the Store Messages.
	"res://scenes/ui/SariSariStoreMessages.tscn",
	# Session 4 SARI-SARI STORE / Activity 3 SIMULATE: Customer and Storekeeper Dialogue.
	"res://scenes/ui/SariSariStoreDialogue.tscn",
	# Session 4 SARI-SARI STORE / Activity 4 PLAY: Return-the-Purse Mission.
	"res://scenes/ui/SariSariReturnPurse.tscn",
	# Day 5 FARM / Activity 1 LEARN: The Helpful Farm Mission.
	"res://scenes/ui/FarmWordCards.tscn",
	# Day 5 FARM / Activity 2 EXPLORE: The Helpful Farm Mission signboards.
	"res://scenes/ui/FarmExploreSignboards.tscn",
	# Day 5 FARM / Activity 3 SIMULATE: The Helpful Farm Mission simulation.
	"res://scenes/ui/FarmSimulateMission.tscn",
	# Day 5 FARM / Activity 4 PLAY: The Farm Helper Challenge.
	"res://scenes/ui/FarmHelperChallenge.tscn",
	# Day 6 GYMNASIUM / Activity 1 LEARN: Gym Word Badges.
	"res://scenes/ui/GymWordBadges.tscn",
	# Day 6 GYMNASIUM / Activity 2 EXPLORE: Gym Word Hunt.
	"res://scenes/ui/GymWordHunt.tscn",
	# Day 6 GYMNASIUM / Activity 3 SIMULATE: Kind Words Challenge.
	"res://scenes/ui/GymKindWords.tscn",
	# Day 6 GYMNASIUM / Activity 4 PLAY: Gym Sentence Builder.
	"res://scenes/ui/GymSentenceBuilder.tscn",
	# Session 7 LIBUACAN / Activity 1 LEARN: Cold Spring Word Cards.
	"res://scenes/ui/LibuacanWordCards.tscn",
	# Session 8 SCHOOL / Activity 1 LEARN: Maglambing Word Quest Final Challenge.
	"res://scenes/ui/SchoolWordCards.tscn",
	# Session 8 SCHOOL / Activity 2 EXPLORE: Final Challenge - Find the Word.
	"res://scenes/ui/SchoolWordExplore.tscn",
	# Session 8 SCHOOL / Activity 3 SIMULATE: Maglambing Word Quest Final Challenge.
	"res://scenes/ui/SchoolWordSimulate.tscn",
	# Session 8 SCHOOL / Activity 4 PLAY: Maglambing Word Quest Final Challenge.
	"res://scenes/ui/SchoolWordPlay.tscn",
	# Session 7 LIBUACAN / Activity 2 EXPLORE: Libuacan Community Story Hunt.
	"res://scenes/ui/LibuacanStoryHunt.tscn",
	# Session 7 LIBUACAN / Activity 3 SIMULATE (Lost Purse screen).
	"res://scenes/ui/LibuacanLostPurse.tscn",
	# Session 7 LIBUACAN / Activity 4 PLAY: Libuacan Word Quest.
	"res://scenes/ui/LibuacanWordQuest.tscn",
]

var _screen: Control = null
var _chrome: Control = null
var _location_id: String = ""
var _pending_path: String = ""
var _nav_in_progress: bool = false
var _chrome_forced_hidden: bool = false


func _ready() -> void:
	# Above the prototype HUD (layer 1) so the D-pad and hint sit behind the activity
	# instead of on top of it.
	layer = 20
	visible = false


func is_open() -> bool:
	return _screen != null


## Scene file of the hosting screen currently on top, or "" when the overlay is closed.
func hosted_screen() -> String:
	return "" if _screen == null else _screen.scene_file_path


## True while a navigation request from a hosted screen is waiting to be applied.
func has_pending_navigation() -> bool:
	return _nav_in_progress


func open(location_id: String) -> bool:
	if is_open():
		return false
	if not _verify_hosted_screens():
		return false

	_location_id = location_id
	# The exact handoff the shipped 2D flow uses before entering the activity scene.
	GameState.active_session_id = location_id
	_chrome_forced_hidden = false
	var scene_path: String = ACTIVITY_SCENE
	if location_id == "home":
		scene_path = HOME_ACTIVITY_SCENE
	elif WORD_TRAIL_LOCATIONS.has(location_id):
		scene_path = WORD_TRAIL_SCENE
	if not _show_screen(scene_path):
		_location_id = ""
		GameState.active_session_id = ""
		return false

	# From here on the router hands navigation back to this overlay instead of replacing the
	# scene. That single registration is what keeps the village alive behind the activity.
	if not SceneRouter.set_return_host(self, _on_host_navigation):
		_shutdown()
		GameState.active_session_id = ""
		return false

	visible = true
	if _chrome == null:
		_chrome = _build_chrome()
	if _chrome.get_parent() == null:
		add_child(_chrome)
	move_child(_chrome, get_child_count() - 1)
	_apply_chrome_visibility()
	print("ActivityOverlay3D: opened '%s' on %s (router -> return host '%s')" % [
		location_id, scene_path.get_file(), SceneRouter.return_host_name(),
	])
	return true


## Closes the overlay and hands control back to the village. This is the *abort* path: the
## learner pressed ESC or CLOSE, so no attempt is recorded and the half-finished session id is
## cleared, exactly as `ActivitySession`'s own QUIT button clears it.
func close() -> void:
	_shutdown()
	GameState.active_session_id = ""
	closed.emit()


## Hides the prototype-only close strip. Used before a review screenshot so the capture shows
## the real activity rather than the prototype's scaffolding.
func set_chrome_visible(is_visible: bool) -> void:
	_chrome_forced_hidden = not is_visible
	_apply_chrome_visibility()


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# --- the round trip -------------------------------------------------------------

## Called by SceneRouter instead of a scene change, while this overlay is open. The work is
## deferred: the request always arrives from inside a hosted screen's own signal handler, and
## retiring that screen in the middle of its own `pressed` emission is the one thing worth not
## doing. One frame later the handler has returned and the tree is ours to rearrange.
func _on_host_navigation(path: String) -> void:
	if _nav_in_progress:
		# A second request from the same frame. The first one already decides where the
		# learner goes, and acting on both would retire two screens for one tap.
		push_warning("ActivityOverlay3D: ignoring '%s'; a navigation is already pending." % path)
		return
	if not is_open():
		return
	_pending_path = path
	_nav_in_progress = true
	_apply_navigation.call_deferred()


func _apply_navigation() -> void:
	var path: String = _pending_path
	_pending_path = ""
	_nav_in_progress = false
	if not is_open():
		return
	if HOSTED_SCREENS.has(path):
		if _show_screen(path):
			return
		push_error("ActivityOverlay3D: could not host '%s'; returning to the village." % path)
	_close_from_navigation()


## Closes because a hosted screen navigated away from this place (BACK TO MAP, NEXT MISSION).
## The hosted screen has already made its own state decision -- `ActivitySession` clears the
## session id on QUIT, `LevelComplete` deliberately leaves it set -- so this path does not
## touch it. That mirrors the shipped 2D flow, where the same navigation lands on the map.
func _close_from_navigation() -> void:
	_shutdown()
	closed.emit()


func _shutdown() -> void:
	# Restore the host village before the screen retires and the overlay hides, so the
	# village's overlay-closed restore re-enables player/camera/HUD on a visible world.
	var host := get_parent() as Node3D
	if host != null and ("hub_mode" in host) and not bool(host.get("hub_mode")):
		host.visible = true
	SceneRouter.clear_return_host(self)
	_retire_screen()
	if _chrome != null:
		_chrome.visible = false
		_chrome.queue_free()
		_chrome = null
	_location_id = ""
	_pending_path = ""
	_nav_in_progress = false
	_chrome_forced_hidden = false
	visible = false


## Swaps in a different hosted screen. Returns false when the scene cannot be used, leaving
## whatever was already on screen untouched.
func _show_screen(path: String) -> bool:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		push_error("ActivityOverlay3D: cannot load '%s'." % path)
		return false
	var instance: Node = packed.instantiate()
	var screen: Control = instance as Control
	if screen == null:
		push_error("ActivityOverlay3D: '%s' is not a Control." % path)
		instance.queue_free()
		return false
	_retire_screen()
	_screen = screen
	add_child(screen)
	if _chrome != null and _chrome.get_parent() == self:
		move_child(_chrome, get_child_count() - 1)
	_apply_chrome_visibility()
	# The screen's _ready (hence any live-mode detection) ran inside add_child above, so
	# the host-visibility decision lands before the first frame is drawn.
	_apply_host_world_visibility()
	return true


## Retires the current screen the safe way: hidden immediately, so it cannot take another tap
## or draw another frame, then freed at the end of the frame. Deliberately not `remove_child()`
## -- a hosted screen calls back into this overlay from inside its own signal handler, and
## pulling a node out of the tree underneath a signal it is still emitting is the operation
## worth avoiding. A hidden Control receives no GUI input, so hiding is enough.
func _retire_screen() -> void:
	if _screen == null:
		return
	_screen.visible = false
	_screen.queue_free()
	_screen = null


func _apply_chrome_visibility() -> void:
	if _chrome == null:
		return
	# The content-pending placeholder is a finished screen with its own BACK TO VILLAGE
	# action, so the prototype close strip would only be clutter drawn over it (it used to
	# overlap the placeholder's footer). Hide the scaffolding for that screen alone; real
	# activity screens keep it.
	var pending: bool = false
	if _screen != null and _screen.has_method("is_content_pending"):
		pending = bool(_screen.call("is_content_pending"))
	_chrome.visible = not _chrome_forced_hidden and not SELF_NAVIGATING_SCREENS.has(hosted_screen()) and not pending


## Keeps exactly one world drawing. While a presentation-backed hosted screen is on top,
## the retained live village would otherwise keep rendering to the root viewport under the
## overlay -- frozen and occluded, but fully drawn every frame. Hiding the host root is
## pure draw suppression: it frees nothing, disables no collision and alters no
## processing, input or marker logic (those already gate on is_open()). The live-mode
## Road LEARN screen is exempt: it needs the village visible. hub_mode hosts (previews)
## are never hidden. Restored in _shutdown, before closed.emit().
func _apply_host_world_visibility() -> void:
	var host := get_parent() as Node3D
	if host == null or not ("hub_mode" in host) or bool(host.get("hub_mode")):
		return
	host.visible = hosted_screen() == LIVE_WORLD_HOSTED_SCREEN


## A typo in HOSTED_SCREENS would silently turn "replay" into "you are back in the village",
## so the list is checked before the overlay is allowed to open.
func _verify_hosted_screens() -> bool:
	for path: String in HOSTED_SCREENS:
		if not ResourceLoader.exists(path):
			push_error("ActivityOverlay3D: hosted screen '%s' does not exist." % path)
			return false
	return true


## The prototype's own way out of a hosted screen, for a reviewer who cannot guess at ESC.
##
## Deliberately placed in the bottom-LEFT safe area. The hosted screens are the shipped 2D
## screens drawn at full size, so there is nowhere to put scaffolding that does not land on top
## of something -- but every one of them keeps its action row on the RIGHT (HINT / CHECK, and
## the rewards screen's BACK TO MAP / PLAY AGAIN / NEXT MISSION), and the left end of their
## footer is decoration. Anchored centre-bottom it also hung 18 px off the bottom edge of a
## 720-tall canvas, which clipped the label and the button's own outline.
func _build_chrome() -> Control:
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	var margin_x: float = UIKit.safe_inset(canvas.x, true)
	var margin_y: float = UIKit.safe_inset(canvas.y, false)
	# Converting the floor matters here too: a fixed 88 logical px strip is a 59 px target on an
	# 854x480 window, which is precisely the defect this prototype is meant to expose.
	var target: float = UIKit.touch_size()

	var holder: Control = Control.new()
	holder.name = "PrototypeChrome"
	holder.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	holder.offset_left = margin_x
	holder.offset_right = margin_x + 560.0
	# Exactly as tall as the button, so the row cannot overflow its own rect.
	holder.offset_top = -(margin_y + target)
	holder.offset_bottom = -margin_y

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", int(UIKit.MIN_CLEARANCE))
	holder.add_child(row)

	var button: Button = Button.new()
	button.text = "CLOSE"
	button.custom_minimum_size = Vector2(target, target)
	button.add_theme_font_size_override("font_size", int(roundf(target * 0.24)))
	button.focus_mode = Control.FOCUS_NONE
	button.modulate = Color(1, 1, 1, 0.9)
	button.pressed.connect(close)
	row.add_child(button)

	var hint: Label = Label.new()
	hint.text = "PROTOTYPE â€” ESC or CLOSE returns to the village"
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	hint.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.06))
	hint.add_theme_constant_override("outline_size", 6)
	row.add_child(hint)
	return holder

