extends Node
## Production test for Session 1 HOME / LEARN: Word Corner (Activity 1).
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##       scenes/ui/test_word_corner_activity_harness.tscn
##
## Verifies the full six-step learning flow: card selection, pronunciation request,
## picture clues, speaker replay, 0/5-5/5 exploration progress, sentence stage after
## all words are explored, sentence word selection feedback, completion save, and
## HOME/BACK navigation.

const SCREEN: String = "res://scenes/ui/WordCornerActivity.tscn"
const WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const WELCOME: String = "Hello, young learner! Tap a word to hear it. Look at the picture and say the word."
const INSTRUCTIONS: Array[String] = [
	"Tap each word card.",
	"Listen to the word.",
	"Look at the picture clue.",
	"Repeat the word.",
	"Tap the speaker if you want to hear it again.",
	"When you are ready, find the words in a simple sentence.",
]
const SIZES: Array = [Vector2(1280, 720), Vector2(1024, 600), Vector2(800, 600)]
const MIN_TOUCH: float = 52.0

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_activity")
	get_tree().current_scene = null
	WordCornerActivity.suppress_navigation = true
	GameState.reset_progress()

	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame
	await _check_dynamic_name("AWD")
	GameState.set_profile("Maria", "girl")
	await get_tree().process_frame
	await _check_dynamic_name("Maria")
	await _check_empty_name_fallback()
	GameState.set_profile("Maria", "girl")
	await get_tree().process_frame

	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_cards_and_speakers()
	await _check_progress_and_sentence()
	await _check_completion_and_replay()
	await _check_home_navigation()

	WordCornerActivity.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Word Corner Activity 1 follows the full six-step learning flow.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Word Corner error(s)." % _failures)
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
	for frame: int in 4:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _check_dynamic_name(expected: String) -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "%s's Word Corner" % expected,
		"title uses the saved name '%s' verbatim (got '%s')" % [
			expected, "null" if title == null else title.text])

	var sign: Label = screen.find_child("DestinationLabel", true, false) as Label
	_check(sign != null and sign.text == "DESTINATION: HOME", "destination sign reads DESTINATION: HOME")

	var welcome: Label = screen.find_child("WelcomeText", true, false) as Label
	_check(welcome != null and welcome.text == WELCOME, "welcome bubble carries the exact message")

	var numbers: int = 0
	for index: int in INSTRUCTIONS.size():
		var instruction: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(instruction != null and instruction.text == INSTRUCTIONS[index],
			"instruction %d reads '%s'" % [index + 1, INSTRUCTIONS[index]])
		if instruction != null:
			numbers += 1
	_check(numbers == 6, "all six instructions are present (%d)" % numbers)
	_check(screen.find_child("RoomBackdrop", true, false) != null, "illustrated home interior is drawn")
	_check(screen.find_child("GuideFigure", true, false) != null, "child guide figure is present")

	await _release(viewport)


## A save with no name (or a corrupted/empty profile) must not render "'s Word Corner".
func _check_empty_name_fallback() -> void:
	GameState.player_name = ""
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "Learner's Word Corner",
		"an empty saved name falls back to 'Learner' (got '%s')" % [
			"null" if title == null else title.text])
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
			"%s: instruction strip is on screen (y %.0f..%.0f of %.0f, min %.0f)" % [
				tag, strip_rect.position.y, strip_rect.end.y, size.y,
				strip.get_combined_minimum_size().y])
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(home != null and home.size.x >= MIN_TOUCH and home.size.y >= MIN_TOUCH,
		"%s: HOME button is a real touch target" % tag)

	await _release(viewport)


func _check_cards_and_speakers() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var fills: Array[String] = []
	for word: String in WORDS:
		var label: Label = screen.find_child("Word_%s" % word, true, false) as Label
		_check(label != null and label.text == word, "card '%s' reads lowercase '%s'" % [word, word])
		_check(screen.find_child("Clue_%s" % word, true, false) != null,
			"card '%s' carries its picture clue" % word)
		var card: PanelContainer = screen.find_child("Card_%s" % word, true, false) as PanelContainer
		if card != null:
			fills.append(str(card.get_meta("fill", Color.WHITE)))
		var tap: Control = screen.find_child("Tap_%s" % word, true, false) as Control
		_check(tap != null and tap.mouse_filter == Control.MOUSE_FILTER_STOP,
			"card '%s' has its own tap target" % word)
	var unique: Dictionary = {}
	for fill: String in fills:
		unique[fill] = true
	_check(unique.size() == 5, "all five cards have different background colours (%d)" % unique.size())

	# Tapping a card highlights it and requests that word's real recording.
	for word: String in WORDS:
		var tap: Control = screen.find_child("Tap_%s" % word, true, false) as Control
		if tap == null:
			_fail("tap target for '%s' missing" % word)
			continue
		screen.set("last_spoken_word", "")
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		tap.gui_input.emit(event)
		await get_tree().process_frame
		_check(screen.get("last_spoken_word") == word,
			"tapping '%s' requests its pronunciation" % word)
		_check(screen.get("selected_word") == word,
			"tapping '%s' highlights that card" % word)
		_check(screen.get("last_play_ok") == Session1Audio.has_word(word),
			"pronunciation of '%s' uses the recorded audio honestly" % word)
		var status: Label = screen.find_child("StatusLine", true, false) as Label
		_check(status != null and not status.text.is_empty(),
			"card '%s' gives visible feedback" % word)

	# The speaker button is independent and can be pressed again for the same word.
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

	await _release(viewport)


func _check_progress_and_sentence() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var progress: Label = screen.find_child("ProgressLine", true, false) as Label
	_check(progress != null and progress.text == "Words explored: 0/5",
		"progress starts at 0/5 (got '%s')" % ("null" if progress == null else progress.text))

	# Explore words one by one, verifying progress and no duplicates.
	for i: int in WORDS.size():
		var word: String = WORDS[i]
		await _tap_card(screen, word)
		await get_tree().process_frame
		var expected: int = i + 1
		var explored: Array = screen.get("explored_words") as Array
		_check(explored.size() == expected,
			"after tapping '%s', explored count is %d (got %d)" % [word, expected, explored.size()])
		_check(progress != null and progress.text == "Words explored: %d/5" % expected,
			"progress shows %d/5 after '%s'" % [expected, word])
		# Re-tap same word should not increase progress.
		await _tap_card(screen, word)
		await get_tree().process_frame
		var explored_again: Array = screen.get("explored_words") as Array
		_check(explored_again.size() == expected,
			"re-tapping '%s' does not duplicate progress (got %d)" % [word, explored_again.size()])

	_check(int((screen.get("explored_words") as Array).size()) == 5, "all five words explored")
	_check(bool(screen.get("sentence_stage")), "sentence stage appears after 5/5 explored")

	var sentence_panel: Control = screen.find_child("SentencePanel", true, false) as Control
	_check(sentence_panel != null and sentence_panel.visible,
		"sentence panel is visible after exploring all words")
	var cards_row: Control = screen.find_child("WordCards", true, false) as Control
	_check(cards_row == null or not cards_row.visible,
		"word cards are hidden during sentence stage")

	var status: Label = screen.find_child("StatusLine", true, false) as Label
	_check(status != null and status.text.find("Great job! You have explored all five words") != -1,
		"transition message shown after 5/5 (got '%s')" % ("null" if status == null else status.text))

	# Sentence buttons should be present and individually clickable.
	var sentence_buttons: Array = _sentence_buttons(screen)
	_check(sentence_buttons.size() > 0, "sentence has clickable word buttons (%d)" % sentence_buttons.size())

	# Tap a non-target word - gentle feedback, no found progress.
	var non_target: Button = _find_sentence_button(screen, "cat")
	if non_target != null:
		non_target.pressed.emit()
		await get_tree().process_frame
		await get_tree().create_timer(0.05).timeout
		var feedback: Label = screen.find_child("SentenceFeedback", true, false) as Label
		_check(feedback != null and feedback.text.to_lower().find("try again") != -1,
			"non-target word gives gentle corrective feedback")
		var found: Array = screen.get("sentence_targets_found") as Array
		_check(found.is_empty(), "non-target tap does not count as found")

	# Find target words in sentence. "The cat is a pet." -> the, is, a
	for target_word: String in ["The", "is", "a"]:
		var btn: Button = _find_sentence_button(screen, target_word)
		if btn == null:
			_fail("sentence target button '%s' missing" % target_word)
			continue
		btn.pressed.emit()
		await get_tree().process_frame
		var found_after: Array = screen.get("sentence_targets_found") as Array
		_check(found_after.has(target_word.to_lower()),
			"target '%s' recorded as found" % target_word.to_lower())
		_check(btn.disabled, "found target '%s' becomes disabled" % target_word.to_lower())
		# Tapping again should not duplicate.
		var count_before: int = found_after.size()
		btn.pressed.emit()
		await get_tree().process_frame
		var count_after: int = (screen.get("sentence_targets_found") as Array).size()
		_check(count_after == count_before,
			"re-tapping found '%s' does not duplicate" % target_word.to_lower())

	_check(bool(screen.get("sentence_completed")), "sentence stage completes after finding targets")
	_check(bool(screen.get("activity_completed")), "activity marked completed")
	var done_feedback: Label = screen.find_child("SentenceFeedback", true, false) as Label
	_check(done_feedback != null and done_feedback.text.find("found all the target words") != -1,
		"completion feedback shown in sentence area")

	var continue_btn: Button = screen.find_child("SentenceContinue", true, false) as Button
	_check(continue_btn != null and continue_btn.visible,
		"continue/back button visible after completion")

	await _release(viewport)


func _check_completion_and_replay() -> void:
	GameState.reset_progress()
	# Complete the activity.
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for word: String in WORDS:
		await _tap_card(screen, word)
		await get_tree().process_frame
	for target_word: String in ["The", "is", "a"]:
		var btn: Button = _find_sentence_button(screen, target_word)
		if btn != null:
			btn.pressed.emit()
			await get_tree().process_frame
	_check(bool(screen.get("activity_completed")), "activity completed after full flow")
	var step1: Dictionary = GameState.home_word_corner.get("step1", {}) as Dictionary
	_check(bool(step1.get("completed", false)), "step1 completion recorded in GameState.home_word_corner")
	var explored_saved: Array = step1.get("explored", []) as Array
	_check(explored_saved.size() == 5, "all 5 words saved in step1 explored")
	await _release(viewport)

	# Replay should not corrupt saved progression.
	var built2: Array = await _build(Vector2(1280, 720))
	var viewport2: SubViewport = built2[0] as SubViewport
	var screen2: Control = built2[1] as Control
	_check(int((screen2.get("explored_words") as Array).size()) == 0,
		"replay starts with fresh in-screen exploration state")
	var step1_after: Dictionary = GameState.home_word_corner.get("step1", {}) as Dictionary
	_check(bool(step1_after.get("completed", false)),
		"replay does not corrupt saved step1 completion")
	# Partial replay (no completion) must not downgrade.
	await _tap_card(screen2, "the")
	await get_tree().process_frame
	var step1_partial: Dictionary = GameState.home_word_corner.get("step1", {}) as Dictionary
	_check(bool(step1_partial.get("completed", false)),
		"partial replay does not downgrade saved completion")
	await _release(viewport2)


func _check_home_navigation() -> void:
	GameState.reset_progress()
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
		var script_constants: Dictionary = screen.get_script().get_script_constant_map()
		var destination: String = str(script_constants.get("HUB_SCENE", ""))
		_check(ResourceLoader.exists(destination),
			"HOME returns to the Session 1 activity-selection scene (%s)" % destination.get_file())
		_check(destination == "res://scenes/ui/HomeWordCorner.tscn",
			"HOME destination is HomeWordCorner hub")
	await _release(viewport)


func _tap_card(screen: Control, word: String) -> void:
	var tap: Control = screen.find_child("Tap_%s" % word, true, false) as Control
	if tap == null:
		_fail("tap target for '%s' missing" % word)
		return
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	tap.gui_input.emit(event)


func _sentence_buttons(screen: Control) -> Array:
	var out: Array = []
	var row: Node = screen.find_child("SentenceRow", true, false)
	if row == null:
		return out
	for child: Node in row.get_children():
		if child is Button:
			out.append(child)
	return out


func _find_sentence_button(screen: Control, token_text: String) -> Button:
	var want: String = token_text.strip_edges().to_lower()
	for child: Variant in _sentence_buttons(screen):
		var btn: Button = child as Button
		if btn == null:
			continue
		var cleaned: String = btn.text.strip_edges().to_lower().replace(".", "").replace(",", "").replace("!", "").replace("?", "")
		if cleaned == want:
			return btn
	return null


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
