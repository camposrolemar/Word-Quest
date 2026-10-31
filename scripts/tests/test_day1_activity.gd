extends Node
## Focused test for the Day 1 (Home) picture-and-word matching activity.
##
## TEST-ONLY. This exists because of three specific defects:
##   1. the ActivitySession scene root was saved without anchors, so the whole activity
##      rendered inside a 0x0 rect and collapsed into the top-left corner;
##   2. no picture was ever drawn, so "picture and word matching" showed no picture;
##   3. it was not proven that the correct answer is actually on screen and tappable.
##
## The test walks all five Day 1 questions, asserts the screen fills the viewport, that
## every option is a real visible button, and that the verified correct answer is present
## and selectable among them. It also drives the real CHECK button for a correct and for
## an incorrect answer to prove the flow and the gentle retry both work.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 900 scenes/ui/test_day1_harness.tscn

const SESSION_PATH: String = "res://data/challenges/session_1_home.json"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"

## The five verified Day 1 answers, straight from the session data.
const EXPECTED_ANSWERS: Array[String] = ["the", "a", "to", "is", "it"]

var _failures: int = 0
var _viewport: SubViewport = null
## Completing questions reaches the real session, which autosaves the attempt. A disposable
## save keeps that off the player's own profile.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_day1_activity")
	get_tree().current_scene = null

	GameState.reset_progress()
	await get_tree().process_frame

	print("== Day 1 session data ==")
	_check_data()

	await _test_screen_fills_viewport()
	await _test_every_question_shows_its_answer()
	await _test_selection_never_alters_the_answer_text()
	await _test_correct_answer_is_accepted()
	await _test_wrong_answer_keeps_the_question()

	print("")
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Day 1 is fully playable and laid out correctly.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)


func _check_data() -> void:
	var session: ChallengeSession = ChallengeSession.load_session(SESSION_PATH)
	_check(session.is_valid(), "the Day 1 session file validates")
	_check(session.item_count() == 5, "Day 1 has five questions (got %d)" % session.item_count())
	_check(session.location_id == "home", "the session belongs to Home")
	_check(session.day_index == 1, "the session is Day 1")
	_check(session.kinds_used().has("picture_match"), "every item uses the picture_match mechanic")

	var answers: Array[String] = []
	for item: Dictionary in session.items:
		answers.append(str(item.get("correct_answer", "")))
	_check(answers == EXPECTED_ANSWERS, "the verified answer order is unchanged: %s" % str(answers))

	# Every item must offer the correct answer plus distractors, and must not offer the
	# correct answer as one of its own distractors.
	for item: Dictionary in session.items:
		var answer: String = str(item.get("correct_answer", ""))
		var distractors: Array = item.get("distractors", []) as Array
		_check(distractors.size() >= 2, "%s offers at least two distractors" % str(item.get("id", "")))
		var leaked: bool = false
		for value: Variant in distractors:
			if str(value).to_lower() == answer.to_lower():
				leaked = true
		_check(not leaked, "%s does not leak its own correct answer as a distractor" % str(item.get("id", "")))


# --- screen construction ------------------------------------------------------

## Builds the real ActivitySession inside a SubViewport of the target size and returns it.
func _open_session(size: Vector2) -> Control:
	GameState.reset_progress()
	GameState.active_session_id = "home"
	UIKit.forced_viewport_size = size
	UIKit.begin(size)

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(int(size.x), int(size.y))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.handle_input_locally = false
	add_child(_viewport)

	var screen: Control = load(ACTIVITY_SCENE).instantiate() as Control
	_viewport.add_child(screen)
	return screen


func _close_session() -> void:
	if _viewport != null:
		_viewport.queue_free()
		_viewport = null
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _test_screen_fills_viewport() -> void:
	print("")
	print("== The activity fills the screen ==")
	for size: Vector2 in [Vector2(1280, 720), Vector2(854, 480)]:
		var screen: Control = await _open_session(size)

		# The original defect: a root Control saved without anchors stayed 0x0 and dumped
		# the whole activity in the corner.
		var root_rect: Rect2 = Rect2(screen.get_global_rect())
		_check(root_rect.size.x >= size.x - 2.0 and root_rect.size.y >= size.y - 2.0,
			"the activity root fills %dx%d (got %.0fx%.0f)" % [
				int(size.x), int(size.y), root_rect.size.x, root_rect.size.y])

		var picture: StoryPicture = _find_story_picture(screen)
		_check(picture != null, "a picture panel is present at %dx%d" % [int(size.x), int(size.y)])
		if picture != null:
			_check(picture.size.x > UIKit.px(120.0) and picture.size.y > UIKit.px(90.0),
				"the picture is large enough to see at %dx%d (%.0fx%.0f)" % [
					int(size.x), int(size.y), picture.size.x, picture.size.y])
			_check(picture.art != "unknown", "the picture drew a real scene at %dx%d ('%s')" % [
				int(size.x), int(size.y), picture.art])

		_print_layout(screen, size)
		await _close_session()


## Reports the measured geometry so the layout can be reviewed without a screenshot.
func _print_layout(screen: Control, size: Vector2) -> void:
	var cards: Array[Button] = _find_answer_cards(screen)
	var check_button: Button = _find_button_by_text(screen, "CHECK")
	var hint_button: Button = _find_button_by_text(screen, "HINT")
	var picture: StoryPicture = _find_story_picture(screen)
	var card_texts: Array[String] = []
	for card: Button in cards:
		card_texts.append("%s(%.0fx%.0f)" % [card.text, card.size.x, card.size.y])
	print("   info %dx%d  picture=%.0fx%.0f  answers=[%s]  HINT=%.0fx%.0f  CHECK=%.0fx%.0f" % [
		int(size.x), int(size.y),
		picture.size.x if picture != null else 0.0,
		picture.size.y if picture != null else 0.0,
		", ".join(card_texts),
		hint_button.size.x if hint_button != null else 0.0,
		hint_button.size.y if hint_button != null else 0.0,
		check_button.size.x if check_button != null else 0.0,
		check_button.size.y if check_button != null else 0.0,
	])


## Plays all five questions the way a learner would: tap the verified correct word, press
## CHECK, press NEXT. Every question is reached in order, and each one's own correct answer
## must be present and tappable before it is answered.
func _test_every_question_shows_its_answer() -> void:
	print("")
	print("== All five questions show their own correct answer and advance ==")
	var size: Vector2 = Vector2(1280, 720)
	var screen: Control = await _open_session(size)
	var picture: StoryPicture = _find_story_picture(screen)
	_check(picture != null, "a picture panel is present")

	for step: int in EXPECTED_ANSWERS.size():
		var expected: String = EXPECTED_ANSWERS[step]
		var cards: Array[Button] = _find_answer_cards(screen)
		_check(cards.size() == 3, "question %d shows three answer cards (got %d)" % [step + 1, cards.size()])

		var labels: Array[String] = []
		var all_visible: bool = true
		var big_enough: bool = true
		for card: Button in cards:
			labels.append(card.text.strip_edges().replace("v ", ""))
			if not card.visible or card.disabled:
				all_visible = false
			if card.size.x < UIKit.px(120.0) or card.size.y < UIKit.px(70.0):
				big_enough = false
		_check(all_visible, "question %d: every answer card is visible and enabled" % (step + 1))
		_check(big_enough, "question %d: every answer card is a usable touch target" % (step + 1))
		_check(labels.has(expected), "question %d: '%s' is on screen among %s" % [step + 1, expected, str(labels)])

		_check(_find_story_picture(screen) != null, "question %d: a picture is on screen" % (step + 1))

		# Answer it correctly to reach the next question.
		var card: Button = _find_card(screen, expected)
		if card == null:
			break
		card.pressed.emit()
		await get_tree().process_frame
		var check_button: Button = _find_button_by_text(screen, "CHECK")
		if check_button == null:
			_failures += 1
			print("   FAIL question %d: CHECK disappeared before answering" % (step + 1))
			break
		check_button.pressed.emit()
		await get_tree().process_frame

		var next_button: Button = _find_button_by_text(screen, "NEXT")
		_check(next_button != null, "question %d: answering correctly reveals NEXT" % (step + 1))
		if next_button == null:
			break
		next_button.pressed.emit()
		await get_tree().process_frame

	await _close_session()


func _test_selection_never_alters_the_answer_text() -> void:
	print("")
	print("== Selecting a card never changes its answer text ==")
	var screen: Control = await _open_session(Vector2(1280, 720))
	var cards: Array[Button] = _find_answer_cards(screen)
	_check(not cards.is_empty(), "the question has answer cards to select")
	if cards.is_empty():
		await _close_session()
		return

	# Snapshot the data each card must always show, then tap every card in turn and re-check.
	var expected: Dictionary = {}
	for card: Button in cards:
		expected[card] = card.text

	var drifted: int = 0
	for card: Button in cards:
		card.pressed.emit()
		await get_tree().process_frame
		for other: Button in _find_answer_cards(screen):
			if other.text != str(expected[other]):
				drifted += 1
	_check(drifted == 0,
		"every card shows only its own answer after each selection (%d drifted)" % drifted)

	# The exact regression: a selected card must not read "v  <answer>".
	var prefixed: int = 0
	for card: Button in _find_answer_cards(screen):
		if card.text != str(expected[card]) or card.text.begins_with("v"):
			prefixed += 1
	_check(prefixed == 0, "no selected card carries a stray prefix (%d bad)" % prefixed)

	# Deselecting by choosing a different card must restore every label too.
	if cards.size() >= 2:
		cards[1].pressed.emit()
		await get_tree().process_frame
		var restored: int = 0
		for other: Button in _find_answer_cards(screen):
			if other.text != str(expected[other]):
				restored += 1
		_check(restored == 0,
			"switching selection restores every answer label (%d bad)" % restored)

	await _close_session()


func _test_correct_answer_is_accepted() -> void:
	print("")
	print("== Selecting the correct answer and pressing CHECK advances ==")
	var screen: Control = await _open_session(Vector2(1280, 720))
	var session: ChallengeSession = ChallengeSession.load_session(SESSION_PATH)
	var first: Dictionary = session.items[0]
	var answer: String = str(first.get("correct_answer", ""))
	_check(answer == "the", "the first verified answer is 'the'")

	var card: Button = _find_card(screen, answer)
	_check(card != null, "the 'the' card exists and can be tapped")
	if card != null:
		card.pressed.emit()
		await get_tree().process_frame
		# The selected state is the green fill and thicker rim from _style_answer. This
		# assertion used to be `card.text.begins_with("v")`, i.e. it demanded the stray
		# prefix that made a chosen answer render as "v  preserve". It is replaced by two
		# stricter checks: the card really is filled with the selected green, and its label
		# is still exactly the answer data.
		var normal: StyleBoxFlat = card.get_theme_stylebox("normal") as StyleBoxFlat
		_check(normal != null and normal.bg_color == UITheme.COLOR_GREEN_PRIMARY,
			"the chosen card is filled with the selected green")
		_check(card.text == answer,
			"the chosen card still shows exactly its answer text ('%s', got '%s')" % [answer, card.text])

		var check_button: Button = _find_button_by_text(screen, "CHECK")
		_check(check_button != null, "a CHECK button exists")
		if check_button != null:
			check_button.pressed.emit()
			await get_tree().process_frame
			var feedback: Label = _find_of_type(screen, "Label") as Label
			_check(check_button.visible == false or (check_button.text == "CHECK" and check_button.disabled),
				"the correct answer moved the footer on to the next step")
			_check(_find_button_by_text(screen, "NEXT") != null, "a NEXT button appears after a correct answer")

	await _close_session()


func _test_wrong_answer_keeps_the_question() -> void:
	print("")
	print("== A wrong answer never removes the question or its controls ==")
	var screen: Control = await _open_session(Vector2(1280, 720))
	var session: ChallengeSession = ChallengeSession.load_session(SESSION_PATH)
	var first: Dictionary = session.items[0]
	var answer: String = str(first.get("correct_answer", ""))
	var distractors: Array = first.get("distractors", []) as Array
	var wrong: String = str(distractors[0])

	var card: Button = _find_card(screen, wrong)
	_check(card != null, "a wrong answer '%s' can be selected" % wrong)
	if card != null:
		card.pressed.emit()
		await get_tree().process_frame
		var check_button: Button = _find_button_by_text(screen, "CHECK")
		if check_button != null:
			check_button.pressed.emit()
			await get_tree().process_frame
		var cards_after: Array[Button] = _find_answer_cards(screen)
		_check(cards_after.size() == 3, "all three answer cards are still on screen after a wrong tap (got %d)" % cards_after.size())
		_check(_find_button_by_text(screen, "CHECK") != null, "CHECK is still available to try again")
		_check(_find_button_by_text(screen, "NEXT") == null, "no NEXT appears after a wrong tap")
		_check(_find_story_picture(screen) != null, "the picture is still on screen after a wrong tap")
		# The learner must still be able to change their mind and pick the right word.
		var right_card: Button = _find_card(screen, answer)
		if right_card != null:
			right_card.pressed.emit()
			await get_tree().process_frame
			var retry: Button = _find_button_by_text(screen, "CHECK")
			if retry != null:
				retry.pressed.emit()
				await get_tree().process_frame
			_check(_find_button_by_text(screen, "NEXT") != null, "the learner can correct the mistake and continue")

	await _close_session()


# --- helpers ------------------------------------------------------------------

## Scoped to the answer row rather than guessing from button size: the footer controls
## are legitimately large too, and guessing by size swept HINT and CHECK into the results.
func _find_answer_cards(node: Node) -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in node.get_children():
		if child is HBoxContainer and child.name == "AnswerRow":
			for card: Node in child.get_children():
				if card is Button:
					found.append(card)
			return found
	for child: Node in node.get_children():
		found.append_array(_find_answer_cards(child))
	return found


func _find_story_picture(node: Node) -> StoryPicture:
	for child: Node in node.get_children():
		if child is StoryPicture:
			return child
		var nested: StoryPicture = _find_story_picture(child)
		if nested != null:
			return nested
	return null


func _find_card(node: Node, word: String) -> Button:
	for card: Button in _find_answer_cards(node):
		# Exact match. This used to strip a leading "v " first, which hid a real defect:
		# selecting an answer rewrote the card's label to "v  preserve", so a learner saw a
		# letter that was not part of the word. Stripping it here meant no test could ever
		# notice. Matching the data outright is what makes the stray-prefix test below bite.
		if card.text.strip_edges() == word:
			return card
	return null


func _find_button_by_text(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		if child is Button:
			var button: Button = child
			if button.text.strip_edges().to_upper() == text:
				return button
		var nested: Button = _find_button_by_text(child, text)
		if nested != null:
			return nested
	return null


func _find_of_type(node: Node, type_name: String) -> Node:
	for child: Node in node.get_children():
		if child.is_class(type_name):
			return child
		var nested: Node = _find_of_type(child, type_name)
		if nested != null:
			return nested
	return null


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)
