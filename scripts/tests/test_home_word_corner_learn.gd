extends Node
## Production test for Session 1 HOME / Activity 1 LEARN: Word Corner.
##
## Run via the full suite (scripts/tests/run_tests.gd) or standalone:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3600 \
##       scenes/ui/test_home_word_corner_learn_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/home_word_corner_learn/local
##
## Verifies the tap-only learning contract: exact five words in order with the
## correct 3D picture clues, per-card pronunciation requests and speaker replay,
## no advancement/scoring/stars, honest explored-only save, dynamic learner
## name (title + greeting bubble), the live 3D HOME + selected-character guide
## (boy and girl profiles each build exactly one matching Player3D) built
## exactly once, HOME navigation wiring, and layout at four target sizes.

const SCREEN: String = "res://scenes/ui/WordCornerActivity.tscn"
const WORDS: Array[String] = ["the", "a", "to", "is", "it"]
## Exact object-to-word mapping for the 3D clues (WordClue3D MODEL_PATHS).
const MODEL_PATHS: Dictionary = {
	"the": "res://assets/models/story_props/book2_open_quaternius.glb",
	"a": "res://assets/models/word_corner/apple_kenney.glb",
	"to": "procedural:arrow",
	"is": "procedural:star",
	"it": "res://assets/models/word_corner/cat_quaternius.glb",
}
const INSTRUCTIONS: Array[String] = [
	"Tap each word card.",
	"Listen to the word.",
	"Look at the picture clue.",
	"Repeat the word.",
	"Tap the speaker if you want to hear it again.",
	"When you are ready, find the words in a simple sentence.",
]
## Logical canvas sizes under canvas_items+expand (approved D8): landscape
## windows always produce a 720-tall logical canvas (width follows aspect).
const SIZES: Array = [Vector2(1280, 720), Vector2(1229, 720), Vector2(960, 720)]
const MIN_TOUCH: float = 88.0

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_home_word_corner_learn")
	get_tree().current_scene = null
	WordCornerActivity.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame

	await _check_content_and_presentation()
	await _check_selected_character()
	await _check_empty_name_fallback()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame

	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_card_taps_and_speakers()
	await _check_no_advancement_no_scoring()
	await _check_presentation_built_once()
	await _check_home_navigation()

	WordCornerActivity.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - HOME Word Corner LEARN follows the tap-only learning spec over the live 3D HOME.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d HOME Word Corner LEARN error(s)." % _failures)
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
	for frame: int in 6:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _check_content_and_presentation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "AWD's Word Corner",
		"title uses the saved name verbatim (got '%s')" % ("null" if title == null else title.text))
	var title_name: Label = screen.find_child("TitleName", true, false) as Label
	_check(title_name != null and title_name.text == "AWD's" and title_name.visible,
		"visible sign line 1 is the pink learner name (got '%s')" % (
			"null" if title_name == null else title_name.text))
	var title_words: Label = screen.find_child("TitleWords", true, false) as Label
	_check(title_words != null and title_words.text == "Word Corner" and title_words.visible,
		"visible sign line 2 is 'Word Corner' (got '%s')" % (
			"null" if title_words == null else title_words.text))
	var sign: Label = screen.find_child("DestinationLabel", true, false) as Label
	_check(sign != null and sign.text == "DESTINATION: HOME", "destination sign reads DESTINATION: HOME")
	var welcome: Label = screen.find_child("WelcomeText", true, false) as Label
	_check(welcome != null and welcome.text.begins_with("Hello, AWD!"),
		"greeting bubble uses the dynamic learner name (got '%s')" % ("null" if welcome == null else welcome.text))
	_check(welcome != null and welcome.text.find("Tap a word to hear it.") != -1
		and welcome.text.find("Look at the picture and say the word.") != -1,
		"greeting bubble explains tap + picture + say")

	var numbers: int = 0
	for index: int in INSTRUCTIONS.size():
		var instruction: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(instruction != null and instruction.text == INSTRUCTIONS[index],
			"instruction %d reads '%s'" % [index + 1, INSTRUCTIONS[index]])
		if instruction != null:
			numbers += 1
	_check(numbers == 6, "all six instructions are present (%d)" % numbers)

	# Exact five words, exact order, exact 3D clues (parented under their card).
	for word: String in WORDS:
		var label: Label = screen.find_child("Word_%s" % word, true, false) as Label
		_check(label != null and label.text == word, "card '%s' reads lowercase '%s'" % [word, word])
		var card_node: Node = screen.find_child("Card_%s" % word, true, false)
		var clue: Node = screen.find_child("Clue_%s" % word, true, false)
		_check(clue != null and clue.has_meta("model_path")
			and str(clue.get_meta("word")) == word
			and str(clue.get_meta("model_path")) == str(MODEL_PATHS[word])
			and clue.find_child("ClueModel", true, false) != null
			and clue.find_child("ClueViewport", true, false) is SubViewport,
			"card '%s' 3D clue is %s" % [word, str(MODEL_PATHS[word]).get_file()])
		_check(card_node != null and clue != null and card_node.is_ancestor_of(clue)
			and label != null and card_node.is_ancestor_of(label),
			"card '%s' word label and clue live under the same card" % word)
	var cards_row: Control = screen.find_child("WordCards", true, false) as Control
	if cards_row != null:
		var ordered: Array[String] = []
		for child: Node in cards_row.get_children():
			if str(child.name).begins_with("Card_"):
				ordered.append(str(child.name).substr(5))
		_check(ordered == WORDS, "cards appear in exact order the,a,to,is,it (got %s)" % str(ordered))

	# Live 3D HOME presentation: container + own-world viewport + house + girl + bag.
	var backdrop: SubViewportContainer = screen.find_child("RoomBackdrop", true, false) as SubViewportContainer
	_check(backdrop != null, "RoomBackdrop is the live 3D SubViewport container")
	var inner: SubViewport = screen.find_child("RoomBackdropViewport", true, false) as SubViewport
	_check(inner != null and inner.own_world_3d, "presentation viewport uses its own 3D world")
	var home_root: Node3D = screen.find_child("HomeRoot", true, false) as Node3D
	_check(home_root != null, "production Filipino HOME is built in the presentation viewport")
	if home_root != null:
		_check(home_root.find_child("SofaBase", true, false) != null, "HOME interior has the sala sofa")
		_check(home_root.find_child("HomeDoorHinge", true, false) != null, "HOME interior has the wooden door")
		_check(home_root.find_child("HomeInteriorZone", true, false) == null,
			"village camera interior zone is pruned from the presentation copy")
		_check(home_root.find_child("BlueSchoolBag", true, false) != null, "blue school bag prop is present")
	var guide: Node = screen.find_child("WordCornerGuide", true, false)
	_check(guide != null, "existing Player3D guide avatar is present in the presentation")
	if guide != null:
		_check(not bool(guide.get("simulate_physics")), "guide avatar physics is disabled")
		_check(not bool(guide.get("control_enabled")), "guide avatar controls are disabled")
		_check(bool(guide.get("visible")), "guide avatar is visible")
		var player: Node = guide.get_node_or_null("Model/PrototypeAnimPlayer")
		_check(player != null and bool(player.call("is_playing")),
			"guide avatar idle animation is playing")
	_check(screen.find_child("GuideFigure", true, false) == null,
		"no 2D guide figure substitutes for the 3D guide")
	_check(screen.find_child("SentencePanel", true, false) == null,
		"no sentence-quiz stage exists on the LEARN screen")

	await _release(viewport)


## The guide must be the learner's SELECTED character: boy profile builds the
## boy rig, girl profile builds the girl rig, exactly one Player3D either way,
## positioned back-left of the first card and fully in front of the camera.
func _check_selected_character() -> void:
	for character_id: String in ["boy", "girl"]:
		GameState.set_profile("AWD", character_id)
		await get_tree().process_frame
		var built: Array = await _build(Vector2(1280, 720))
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		var profile: Dictionary = CharacterProfiles.appearance(character_id)
		var players: Array[Node] = screen.find_children("*", "Player3D", true, false)
		_check(players.size() == 1,
			"%s profile builds exactly one Player3D guide (got %d)" % [character_id, players.size()])
		if players.size() == 1:
			var avatar: Node = players[0]
			_check(str(avatar.name) == "WordCornerGuide",
				"%s profile guide node is WordCornerGuide" % character_id)
			_check(str(avatar.get("character_key")) == str(profile["model"]),
				"%s profile guide uses the profile model (got '%s')" % [
					character_id, str(avatar.get("character_key"))])
			_check(bool(avatar.get("wear_skirt")) == bool(profile.get("wear_skirt", false)),
				"%s profile guide skirt matches the selected character" % character_id)
			var camera: Camera3D = screen.find_child("HomeCamera", true, false) as Camera3D
			var card: Control = screen.find_child("Card_the", true, false) as Control
			if camera != null and card != null and avatar is Node3D:
				var feet: Vector3 = (avatar as Node3D).global_position
				var head: Vector3 = feet + Vector3(0.0, 1.66, 0.0)
				_check(not camera.is_position_behind(feet) and not camera.is_position_behind(head),
					"%s guide is fully in front of the presentation camera" % character_id)
				var head_screen: Vector2 = camera.unproject_position(head)
				var feet_screen: Vector2 = camera.unproject_position(feet)
				_check(head_screen.x < card.get_global_rect().position.x,
					"%s guide head (x %.0f) stays left of the first card (x %.0f)" % [
						character_id, head_screen.x, card.get_global_rect().position.x])
				_check(feet_screen.y > head_screen.y and feet_screen.y <= 720.0,
					"%s guide feet (y %.0f) are below the head and on screen" % [
						character_id, feet_screen.y])
				_check(feet_screen.y - head_screen.y < 720.0 * 0.55,
					"%s guide height %.0fpx is under 55%% of frame height (not foreground-dominant)" % [
						character_id, feet_screen.y - head_screen.y])
		await _release(viewport)


func _check_empty_name_fallback() -> void:
	GameState.player_name = ""
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "Learner's Word Corner",
		"empty saved name falls back in the title (got '%s')" % ("null" if title == null else title.text))
	var welcome: Label = screen.find_child("WelcomeText", true, false) as Label
	_check(welcome != null and welcome.text.begins_with("Hello, young learner!"),
		"empty saved name falls back in the greeting (got '%s')" % ("null" if welcome == null else welcome.text))
	await _release(viewport)


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]

	var cards: Array[Control] = []
	for word: String in WORDS:
		var card: Control = screen.find_child("Card_%s" % word, true, false) as Control
		_check(card != null, "%s: card '%s' exists" % [tag, word])
		if card != null:
			cards.append(card)
	_check(cards.size() == 5, "%s: five cards built (%d)" % [tag, cards.size()])

	var rects: Array[Rect2] = []
	for card: Control in cards:
		var rect: Rect2 = card.get_global_rect()
		rects.append(rect)
		_check(rect.position.x >= -1.0 and rect.end.x <= size.x + 1.0
			and rect.position.y >= -1.0 and rect.end.y <= size.y + 1.0,
			"%s: '%s' is fully on screen (x %.0f..%.0f y %.0f..%.0f)" % [
				tag, str(card.name), rect.position.x, rect.end.x, rect.position.y, rect.end.y])
		var speaker: Button = screen.find_child(
			"Speak_%s" % str(card.name).substr(5), true, false) as Button
		if speaker != null:
			_check(speaker.size.x >= MIN_TOUCH and speaker.size.y >= MIN_TOUCH,
				"%s: speaker on '%s' is %.0fx%.0f" % [
					tag, str(card.name), speaker.size.x, speaker.size.y])
	var overlaps: int = 0
	for i: int in rects.size():
		for j: int in range(i + 1, rects.size()):
			var hit: Rect2 = rects[i].intersection(rects[j])
			if hit.size.x > 1.0 and hit.size.y > 1.0:
				overlaps += 1
	_check(overlaps == 0, "%s: word cards do not overlap (%d)" % [tag, overlaps])

	var strip: Control = screen.find_child("InstructionsPanel", true, false) as Control
	if strip != null and not rects.is_empty():
		var strip_rect: Rect2 = strip.get_global_rect()
		_check(strip_rect.position.y >= rects[0].end.y - 1.0,
			"%s: instruction strip sits below the cards" % tag)
		_check(strip_rect.end.y <= size.y + 1.0,
			"%s: instruction strip is on screen (y %.0f..%.0f of %.0f)" % [
				tag, strip_rect.position.y, strip_rect.end.y, size.y])
	var welcome: Control = screen.find_child("WelcomeBubble", true, false) as Control
	if welcome != null:
		var wr: Rect2 = welcome.get_global_rect()
		_check(wr.position.x >= -1.0 and wr.end.x <= size.x + 1.0 and wr.position.y >= -1.0,
			"%s: greeting bubble is on screen" % tag)
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(home != null and home.size.x >= MIN_TOUCH and home.size.y >= MIN_TOUCH,
		"%s: HOME button is a real touch target" % tag)

	await _release(viewport)


func _check_card_taps_and_speakers() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	for word: String in WORDS:
		var tap: Control = screen.find_child("Tap_%s" % word, true, false) as Control
		_check(tap != null and tap.mouse_filter == Control.MOUSE_FILTER_STOP,
			"card '%s' has its own tap target" % word)
		if tap == null:
			continue
		screen.set("last_spoken_word", "")
		await _tap_card(screen, word)
		await get_tree().process_frame
		_check(screen.get("last_spoken_word") == word,
			"tapping '%s' requests its pronunciation" % word)
		_check(screen.get("selected_word") == word,
			"tapping '%s' selects that card" % word)
		_check(bool(screen.get("last_play_ok")) == Session1Audio.has_word(word),
			"pronunciation of '%s' uses the recorded audio honestly" % word)
		var status: Label = screen.find_child("StatusLine", true, false) as Label
		_check(status != null and not status.text.is_empty(),
			"card '%s' gives visible feedback" % word)
		# All five cards remain visible: no advancement away from the row.
		var still_visible: bool = true
		for other: String in WORDS:
			var other_card: Control = screen.find_child("Card_%s" % other, true, false) as Control
			if other_card == null or not other_card.visible or not other_card.is_visible_in_tree():
				still_visible = false
		_check(still_visible, "after tapping '%s' all five cards stay visible" % word)

	# Approved D6 split: speaker presses are audio-only. They must not select,
	# explore, or save -- card-body taps (above) own exploration state.
	var selected_before_speakers: String = str(screen.get("selected_word"))
	var explored_before_speakers: Array = (screen.get("explored_words") as Array).duplicate()
	var saved_before_speakers: Dictionary = GameState.home_word_corner.duplicate(true)
	for word: String in WORDS:
		var speaker: Button = screen.find_child("Speak_%s" % word, true, false) as Button
		if speaker == null:
			_fail("speaker for '%s' missing" % word)
			continue
		screen.set("last_spoken_word", "")
		speaker.pressed.emit()
		await get_tree().process_frame
		_check(screen.get("last_spoken_word") == word,
			"speaker on '%s' replays its own word" % word)
		_check(str(screen.get("selected_word")) == selected_before_speakers,
			"speaker on '%s' does not select its card (audio-only)" % word)
		_check((screen.get("explored_words") as Array) == explored_before_speakers,
			"speaker on '%s' does not mark exploration" % word)
	_check(GameState.home_word_corner == saved_before_speakers,
		"speaker presses do not save exploration progress")

	# Six rapid presses on one speaker still leave exactly one narration.
	Session1Audio.stop_voice()
	var rapid: Button = screen.find_child("Speak_the", true, false) as Button
	if rapid != null:
		for press: int in 6:
			rapid.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var voice_players: int = 0
		for child: Node in AudioManager.get_children():
			if child is AudioStreamPlayer and (child as AudioStreamPlayer).playing \
					and (child as AudioStreamPlayer).bus == &"Voice":
				voice_players += 1
		var expected_voices: int = 1 if Session1Audio.has_word("the") else 0
		_check(voice_players == expected_voices,
			"six rapid speaker presses leave %d narration playing (%d)" % [
				expected_voices, voice_players])
		Session1Audio.stop_voice()

	await _release(viewport)


func _check_no_advancement_no_scoring() -> void:
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame
	var results_before: Dictionary = GameState.session_results.duplicate(true)
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	# Fresh-screen speaker immutability (approved D6): on an untouched screen,
	# every speaker press must play audio only -- no selection, no exploration,
	# no save. (The post-tap loop elsewhere cannot prove the save half.)
	var fresh_saved: Dictionary = GameState.home_word_corner.duplicate(true)
	for word: String in WORDS:
		var fresh_speaker: Button = screen.find_child("Speak_%s" % word, true, false) as Button
		if fresh_speaker == null:
			_fail("fresh speaker for '%s' missing" % word)
			continue
		fresh_speaker.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("selected_word")) == "",
			"fresh speaker on '%s' selects nothing" % word)
		_check((screen.get("explored_words") as Array).is_empty(),
			"fresh speaker on '%s' explores nothing" % word)
		Session1Audio.stop_voice()
	_check(GameState.home_word_corner == fresh_saved,
		"fresh speaker presses save nothing")

	for word: String in WORDS:
		await _tap_card(screen, word)
		await get_tree().process_frame
	# Replay every word again: free revisiting, no new state beyond explored.
	for word: String in WORDS:
		await _tap_card(screen, word)
		await get_tree().process_frame

	var explored: Array = screen.get("explored_words") as Array
	_check(explored.size() == 5, "all five words explored after free tapping (%d)" % explored.size())
	_check(bool(screen.get("activity_completed")),
		"exploration completion is recorded once all five were tapped")
	var step1: Dictionary = GameState.home_word_corner.get("step1", {}) as Dictionary
	_check(bool(step1.get("completed", false)), "step1 explored-completion saved honestly")
	var saved: Array = step1.get("explored", []) as Array
	_check(saved.size() == 5, "saved explored list has exactly the five tapped words")
	_check(not step1.has("stars") and not step1.has("correct") and not step1.has("best_stars"),
		"no score/star fields are written by tapping cards")
	_check(GameState.session_results == results_before,
		"tapping cards never records a session attempt (no stars/unlocks)")
	_check(screen.find_child("SentencePanel", true, false) == null,
		"exploring all five does not advance to a sentence task")

	await _release(viewport)


func _check_presentation_built_once() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var before: int = _count_named(screen, "HomeRoot")
	var players_before: int = screen.find_children("*", "Player3D", true, false).size()
	# Force a 2D rebuild through the screen's own resize path.
	viewport.size = Vector2i(1024, 600)
	for frame: int in 6:
		await get_tree().process_frame
	var after: int = _count_named(screen, "HomeRoot")
	var players_after: int = screen.find_children("*", "Player3D", true, false).size()
	_check(before == 1 and after == 1,
		"HOME presentation is built exactly once across rebuilds (before %d, after %d)" % [before, after])
	_check(players_before == 1 and players_after == 1,
		"exactly one Player3D guide before and after rebuild (before %d, after %d)" % [
			players_before, players_after])
	_check(_count_named(screen, "RoomBackdrop") == 1, "exactly one 3D backdrop container exists")
	await _release(viewport)


func _check_home_navigation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	if home == null:
		_fail("HOME button missing")
	else:
		screen.set("home_press_count", 0)
		home.pressed.emit()
		await get_tree().process_frame
		_check(int(screen.get("home_press_count")) == 1, "HOME button handles a tap")
		var constants: Dictionary = screen.get_script().get_script_constant_map()
		var destination: String = str(constants.get("HUB_SCENE", ""))
		_check(destination == "res://scenes/ui/HomeWordCorner.tscn"
			and ResourceLoader.exists(destination),
			"HOME returns to the HomeWordCorner hub (%s)" % destination.get_file())
	# Production route wiring: the screen is a hosted overlay screen.
	var overlay_script: GDScript = load("res://scripts/gameplay/activity_overlay.gd") as GDScript
	var hosted: Array = overlay_script.get_script_constant_map().get("HOSTED_SCREENS", []) as Array
	_check(hosted.has(SCREEN), "WordCornerActivity is registered as a hosted overlay screen")
	await _release(viewport)


func _count_named(root: Node, node_name: String) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back() as Node
		if str(node.name) == node_name:
			count += 1
		for child: Node in node.get_children():
			stack.append(child)
	return count


func _tap_card(screen: Control, word: String) -> void:
	var tap: Control = screen.find_child("Tap_%s" % word, true, false) as Control
	if tap == null:
		_fail("tap target for '%s' missing" % word)
		return
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	tap.gui_input.emit(event)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
