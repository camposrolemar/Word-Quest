extends SceneTree
## Content audit for the Day 5-8 Word Trail sessions (Gymnasium, Farm, Libuacan Cold
## Spring, Maglambing Integrated School).
##
## Every expectation below is transcribed from the supplied 5-to-8-session curriculum
## transcription, NOT read back from the JSON under test: Daily Task answer keys, per-step
## answer sequences, learn-card word orders, item counts, exact passages, content statuses,
## and the Day 8 review-word-only distractor rule.
##
## Run: Godot --headless --script res://scripts/tests/test_days_5_8_content.gd

var _failures: int = 0

const GYM_WORDS: Array = ["her", "she", "said", "thank", "you"]
const FARM_WORDS: Array = ["we", "can", "help", "they", "are"]
const SPRING_WORDS: Array = ["the", "we", "was", "and", "said"]
const REVIEW_WORDS: Array = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

const REVIEW_PASSAGE: String = "At school, Jelian shared her story. They read how she returned the purse. 'We can help,' said Jelian."
const PURSE_PASSAGE: String = "We found a purse near the Libuacan Cold Spring. The purse was wet, and a visitor said it belonged to her. We gave it to the caretaker, who helped return it to its owner."


func _initialize() -> void:
	_check_gym()
	_check_farm()
	_check_spring()
	_check_school()
	_check_review_word_choices()

	if _failures == 0:
		print("RESULT: PASS - Day 5-8 content matches the supplied transcription.")
	else:
		print("RESULT: FAIL - %d error(s)." % _failures)
	quit(0 if _failures == 0 else 1)


# =============================================================================
# Day 5 - Gymnasium
# =============================================================================

func _check_gym() -> void:
	print("== Day 6 gymnasium ==")
	var content: WordTrailContent = WordTrailContent.load_content("gymnasium")
	_check(content.loaded, "gymnasium content loads")
	if not content.loaded:
		_print_errors(content)
		return
	_check(content.day_index == 6, "gymnasium is day 6 (got %d)" % content.day_index)
	_check(content.title == "Gym Word Badges", "gymnasium title")
	_check(content.target_words == _strings(GYM_WORDS), "gymnasium target words")
	_check(content.content_status == WordTrailContent.STATUS_VERIFIED,
		"gymnasium is fully source-verified")
	_check(content.steps.size() == 4, "gymnasium has four steps")

	_check_answers(content.daily_items(), [
		"her", "she", "said", "thank", "you", "she", "her", "thank", "you", "said",
	], "gym daily")
	_check_spoken(content.daily_items(), "gym daily")
	_check_choice_counts(content.daily_items(), 2, "gym daily")

	var explore: Array = content.flat_items("step2")
	_check(explore.size() == 20, "gym EXPLORE has 20 items (got %d)" % explore.size())
	_check_answers(explore, [
		"her", "she", "said", "thank", "you", "she", "her", "you", "said", "thank",
		"her", "she", "you", "thank", "said", "she", "her", "you", "thank", "said",
	], "gym explore")
	_check_spoken(explore, "gym explore")
	_check_choice_counts(explore, 3, "gym explore")

	# The client-supplied Kind Words SIMULATE sequence: 20 fill-in-the-blank items with the
	# three supplied choices and the exact answer key, preserved in order.
	var simulate: Array = content.flat_items("step3")
	_check(simulate.size() == 20, "gym SIMULATE has 20 items (got %d)" % simulate.size())
	_check_answers(simulate, [
		"her", "she", "said", "thank", "you", "she", "her", "you", "said", "thank",
		"her", "she", "you", "thank", "said", "she", "her", "you", "thank", "said",
	], "gym simulate")
	_check_choice_counts(simulate, 3, "gym simulate")
	for index: int in simulate.size():
		var item: Dictionary = simulate[index]
		_check(str(item.get("kind", "")) == "fill_blank",
			"gym SIMULATE item %d is fill_blank" % (index + 1))
		_check(_sentence_has_word(str(item.get("sentence", "")), "___"),
			"gym SIMULATE item %d has one blank" % (index + 1))
		_check(not str(item.get("girl_line", "")).strip_edges().is_empty(),
			"gym SIMULATE item %d has a girl clue" % (index + 1))

	var play: Array = content.flat_items("step4")
	_check(play.size() == 20, "gym PLAY has 20 items (got %d)" % play.size())
	_check_answers(play, [
		"She", "said", "Thank", "her", "you", "She", "said", "her", "You", "She",
		"said", "her", "Thank", "She", "said", "her", "You", "thank", "her", "you",
	], "gym play")
	_check_choice_counts(play, 3, "gym play")

	var learn: Array = content.flat_items("step1")
	_check(learn.size() == 20, "gym LEARN has 20 word cards (got %d)" % learn.size())
	_check_targets(learn, [
		"her", "she", "said", "thank", "you", "she", "her", "you", "said", "thank",
		"you", "her", "she", "said", "thank", "you", "she", "her", "said", "thank",
	], "gym learn cards")
	_check_sentences(learn, 20, [
		"I gave the ball to her.", "She can run.", "She said hello.",
		"Thank you for helping.", "You can do it.", "She is happy.",
		"This is her bag.", "I see you.", "He said thank you.",
		"Thank her for the help.", "You are kind.", "I helped her.",
		"She likes to play.", "She said yes.", "Thank you, teacher.",
		"Can you help?", "She can jump.", "I will help her.", "He said hello.",
		"We thank you.",
	], "gym learn sentences")


# =============================================================================
# Day 6 - Farm
# =============================================================================

func _check_farm() -> void:
	print("== Day 5 farm ==")
	var content: WordTrailContent = WordTrailContent.load_content("farm")
	_check(content.loaded, "farm content loads")
	if not content.loaded:
		_print_errors(content)
		return
	_check(content.day_index == 5, "farm is day 5 (got %d)" % content.day_index)
	_check(content.title == "The Helpful Farm Mission", "farm title")
	_check(content.target_words == _strings(FARM_WORDS), "farm target words")
	_check(content.content_status == WordTrailContent.STATUS_VERIFIED,
		"farm is fully source-verified")
	_check(content.steps.size() == 4, "farm has four steps")

	_check_answers(content.daily_items(), [
		"we", "can", "help", "they", "are", "help", "we", "are", "they", "can",
	], "farm daily")
	_check_spoken(content.daily_items(), "farm daily")

	var explore: Array = content.flat_items("step2")
	_check(explore.size() == 20, "farm EXPLORE has 20 items (got %d)" % explore.size())
	_check_answers(explore, [
		"we", "can", "help", "they", "are", "we", "help", "can", "are", "they",
		"help", "we", "can", "they", "are", "we", "help", "can", "they", "are",
	], "farm explore")
	_check_spoken(explore, "farm explore")
	_check_choice_counts(explore, 3, "farm explore")

	# Round two of LEARN drops the picture clues (items 11-20).
	var learn: Array = content.flat_items("step1")
	_check(learn.size() == 20, "farm LEARN has 20 word cards (got %d)" % learn.size())
	_check_targets(learn, [
		"we", "can", "help", "they", "are", "we", "can", "help", "they", "are",
		"we", "can", "help", "they", "are", "we", "can", "help", "they", "are",
	], "farm learn cards")
	for index: int in learn.size():
		var card: Dictionary = learn[index]
		var expected_clue: bool = index < 10
		_check(bool(card.get("picture_clue", true)) == expected_clue,
			"farm learn card %d picture_clue is %s" % [index + 1, str(expected_clue)])

	# SIMULATE mixes find-the-word and fill-in-the-blank items with the farm scene.
	var simulate: Array = content.flat_items("step3")
	_check(simulate.size() == 20, "farm SIMULATE has 20 items (got %d)" % simulate.size())
	for index: int in simulate.size():
		var item: Dictionary = simulate[index]
		var kind: String = str(item.get("kind", ""))
		_check(kind in ["find_sentence", "fill_blank"],
			"farm simulate item %d is find_sentence or fill_blank (got '%s')" % [index + 1, kind])
	_check_answers(simulate, [
		"they", "are", "help", "can", "We", "can", "we", "can", "we", "are",
		"help", "help", "they", "are", "are", "can", "they", "can", "are", "They",
	], "farm simulate")
	_check_choice_counts(simulate, 3, "farm simulate")
	_check_sentences(simulate, 20, [
		"They are ready to help.", "They are ready to help.", "They are ready to help.",
		"We ___ help.", "___ can help.", "They ___ plant seeds.",
		"We can water the plants.", "We can water the plants.", "We can water the plants.",
		"They ___ busy on the farm.", "They help the farmer.", "We ___ the farmer.",
		"They are carrying baskets.", "They are carrying baskets.", "We ___ ready to work.",
		"We ___ gather the crops.", "They can plant vegetables.",
		"They can plant vegetables.", "The farm workers ___ helpful.",
		"___ can help on the farm.",
	], "farm simulate sentences")

	var play: Array = content.flat_items("step4")
	_check(play.size() == 20, "farm PLAY has 20 items (got %d)" % play.size())
	_check_answers(play, [
		"we", "can", "help", "they", "are", "we", "can", "help", "they", "are",
		"can", "We", "help", "They", "are", "can", "help", "are", "They", "can",
	], "farm play")


# =============================================================================
# Day 7 - Libuacan Cold Spring
# =============================================================================

func _check_spring() -> void:
	print("== Day 7 libuacan_cold_spring ==")
	var content: WordTrailContent = WordTrailContent.load_content("libuacan_cold_spring")
	_check(content.loaded, "libuacan content loads")
	if not content.loaded:
		_print_errors(content)
		return
	_check(content.day_index == 7, "libuacan is day 7 (got %d)" % content.day_index)
	_check(content.title == "Libuacan Community Story Hunt", "libuacan title")
	_check(content.target_words == _strings(SPRING_WORDS), "libuacan target words")
	_check(content.content_status == WordTrailContent.STATUS_VERIFIED,
		"libuacan is fully source-verified")
	_check(content.steps.size() == 4, "libuacan has four steps")

	_check_answers(content.daily_items(), [
		"the", "and", "was", "said", "we", "and", "said", "the", "we", "was",
	], "libuacan daily")
	_check_spoken(content.daily_items(), "libuacan daily")

	var learn: Array = content.flat_items("step1")
	_check(learn.size() == 20, "libuacan LEARN has 20 word cards (got %d)" % learn.size())
	_check_targets(learn, [
		"the", "we", "was", "and", "said", "we", "the", "and", "said", "was",
		"the", "we", "said", "and", "was", "we", "the", "and", "was", "said",
	], "libuacan learn cards")

	# EXPLORE: three sentence strips per item; the answer is the sentence containing
	# the spoken word, and each option set keeps the source A/B/C order.
	var explore: Array = content.flat_items("step2")
	_check(explore.size() == 20, "libuacan EXPLORE has 20 items (got %d)" % explore.size())
	for index: int in explore.size():
		var item: Dictionary = explore[index]
		_check(str(item.get("kind", "")) == "sentence_choice",
			"libuacan explore item %d is sentence_choice" % (index + 1))
		_check((item.get("choices", []) as Array).size() == 3,
			"libuacan explore item %d has three sentence strips" % (index + 1))
		var spoken: String = str(item.get("spoken", ""))
		_check(content.target_words.has(spoken),
			"libuacan explore item %d speaks a target word" % (index + 1))
		_check(_sentence_has_word(str(item.get("answer", "")), spoken),
			"libuacan explore item %d answer contains '%s'" % [index + 1, spoken])
		# Word-boundary-aware: exactly one strip may carry the spoken word, or the
		# learner would have two defensible answers.
		var matches: int = 0
		for choice: Variant in item.get("choices", []):
			if _sentence_has_word(str(choice), spoken):
				matches += 1
		_check(matches == 1,
			"libuacan explore item %d has exactly one sentence containing '%s' (got %d)"
			% [index + 1, spoken, matches])
	var item8: Dictionary = explore[7] if explore.size() > 7 else {}
	_check(str((item8.get("choices", []) as Array)[0] if not item8.is_empty() else "")
		== "Our guide said welcome.",
		"libuacan explore item 8 option A is the revised unambiguous sentence")
	var item16: Dictionary = explore[15] if explore.size() > 15 else {}
	_check(str((item16.get("choices", []) as Array)[0] if not item16.is_empty() else "")
		== "We enjoy our visit.",
		"libuacan explore item 16 option A is the revised unambiguous sentence")
	_check_spoken(explore, "libuacan explore")
	_check_answers(explore, [
		"We visit the spring.", "The water is blue.", "The path was clean.",
		"We walked and looked around.", "The visitor said hello.",
		"We keep the place clean.", "We saw trees and flowers.",
		"The water was clear.", "The guide said follow me.", "The day was sunny.",
		"We enjoy the view.", "The spring is beautiful.",
		"Trees and flowers grow nearby.", "The spring was peaceful.",
		"Mother said be careful.", "The rocks are near the water.",
		"We walk on the path.", "The day was sunny.", "We read and learn.",
		"The visitor said thank you.",
	], "libuacan explore")
	_check(content.step("step2").get("content_status", "") == WordTrailContent.STATUS_VERIFIED,
		"libuacan explore keeps source status")

	_check(content.step("step3").get("passage", "") == PURSE_PASSAGE,
		"The Lost Purse passage is exact")
	var simulate: Array = content.flat_items("step3")
	_check(simulate.size() == 20, "libuacan SIMULATE has 20 items (got %d)" % simulate.size())
	_check_answers(simulate, [
		"we", "the", "was", "and", "said", "we", "the", "A purse",
		"Near the cold spring", "The purse was lost.", "A visitor",
		"We gave it to the caretaker.", "We found a purse.",
		"A visitor explained that the purse belonged to her.",
		"The caretaker helped return it to its owner.", "Return the purse to its owner.",
		"Giving the purse to the caretaker.", "Happy and relieved.",
		"Honesty and kindness.",
		"The purse was wet, and a visitor said it belonged to her.",
	], "libuacan simulate")

	var play: Array = content.flat_items("step4")
	_check(play.size() == 20, "libuacan PLAY has 20 items (got %d)" % play.size())
	_check_answers(play, [
		"the", "and", "was", "said", "we", "we", "the", "was", "and", "said",
		"We", "was", "said", "and", "The", "A purse", "A purse was lost.",
		"The caretaker", "Returning the purse to its owner", "__sequence:B-A-C",
	], "libuacan play")
	var sequence_item: Dictionary = play[19]
	_check(str(sequence_item.get("kind", "")) == "sequence_events",
		"libuacan play item 20 is a sequence puzzle")
	_check(_sequence_answer(sequence_item) == "B-A-C",
		"libuacan play item 20 order is B-A-C (got %s)" % _sequence_answer(sequence_item))
	_check(int(content.step("step4").get("pass_threshold", 0)) == 16,
		"libuacan play keeps the 16/20 completion threshold")


# =============================================================================
# Day 8 - Maglambing Integrated School (final destination)
# =============================================================================

func _check_school() -> void:
	print("== Day 8 school ==")
	var content: WordTrailContent = WordTrailContent.load_content("school")
	_check(content.loaded, "school content loads")
	if not content.loaded:
		_print_errors(content)
		return
	_check(content.day_index == 8, "school is day 8 (got %d)" % content.day_index)
	_check(content.title == "Maglambing Word Quest Final Challenge", "school title")
	_check(content.target_words == _strings(REVIEW_WORDS), "school reviews the ten words")
	_check(content.content_status != WordTrailContent.STATUS_VERIFIED,
		"school is not fully source-verified")

	_check_answers(content.daily_items(), [
		"I", "the", "we", "can", "said", "they", "is", "help", "it", "a",
	], "school daily")
	_check_spoken(content.daily_items(), "school daily")

	# LEARN: the described ten review cards and nothing else.
	var learn: Array = content.flat_items("step1")
	_check(learn.size() == 10, "school LEARN has exactly the 10 review cards (got %d)" % learn.size())
	_check_targets(learn, ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"],
		"school learn cards")
	for index: int in learn.size():
		var card: Dictionary = learn[index]
		_check(str((card.get("sentence", "") as String)).is_empty(),
			"school learn card %d carries no invented sentence" % (index + 1))
	_check(content.step("step1").get("content_status", "") == WordTrailContent.STATUS_INCOMPLETE,
		"school step1 is source_described_incomplete")

	# EXPLORE: the stated ten-word matching activity, one item per review word.
	var explore: Array = content.flat_items("step2")
	_check(explore.size() == 10, "school EXPLORE has exactly 10 items (got %d)" % explore.size())
	_check_answers(explore, ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"],
		"school explore")
	_check_spoken(explore, "school explore")
	_check_choice_counts(explore, 3, "school explore")
	_check(content.step("step2").get("content_status", "") == WordTrailContent.STATUS_INCOMPLETE,
		"school step2 is source_described_incomplete")

	# SIMULATE: the exact passage plus the words that actually occur in it, and no
	# invented Lola Nena story text.
	_check(content.step("step3").get("passage", "") == REVIEW_PASSAGE,
		"the final passage is exact")
	var simulate: Array = content.flat_items("step3")
	_check(simulate.size() == 7, "school SIMULATE has 6 tap items + 1 order task (got %d)" % simulate.size())
	var requests: Array = []
	for item: Variant in simulate:
		if str((item as Dictionary).get("kind", "")) == "follow_words":
			requests.append(str((item as Dictionary).get("request", "")))
	_check_answers_one_field(simulate, "request", ["they", "the", "we", "can", "help", "said"],
		"school simulate tap requests")
	_check(_sequence_answer(simulate[6]) == "A-B-C", "school simulate event order follows the source instruction")
	_check(content.step("step3").get("content_status", "") == WordTrailContent.STATUS_INCOMPLETE,
		"school step3 is source_described_incomplete")
	_check(content.step("step3").get("questions", []).size() == 4,
		"school step3 carries the source's discussion points")

	# PLAY: exactly the three source example questions, marked pending approval.
	var play: Array = content.flat_items("step4")
	_check(play.size() == 3,
		"school PLAY keeps only the three example questions (got %d)" % play.size())
	_check_answers(play, ["they", "help", "is"], "school play")
	_check_answers_one_field(play, "request", ["", "help", ""], "school play kinds")
	_check(str(play[0].get("kind", "")) == "listen_choice", "school play 1: tap 'they'")
	_check(str(play[1].get("kind", "")) == "follow_words", "school play 2: find 'help' in the passage")
	_check(str(play[2].get("kind", "")) == "fill_blank", "school play 3: complete 'It ___ a purse'")
	_check(str(play[2].get("sentence", "")) == "It ___ a purse.",
		"school play 3 uses the exact source sentence")
	_check(bool(content.step("step4").get("final_report", false)),
		"school play ends with the final progress report")
	_check(content.step("step4").get("content_status", "") == WordTrailContent.STATUS_PENDING,
		"school step4 is pending_teacher_approval (choice sets were not supplied)")


## Day 8 rule the teacher approved for this build: any choice not supplied by the source is
## drawn strictly from the ten approved review words - never new vocabulary.
func _check_review_word_choices() -> void:
	print("== Day 8 review-word-only choice sets ==")
	var content: WordTrailContent = WordTrailContent.load_content("school")
	if not content.loaded:
		return
	for step_id: String in ["step2", "step4"]:
		for item: Variant in content.flat_items(step_id):
			var choices: Array = (item as Dictionary).get("choices", [])
			for choice: Variant in choices:
				_check(_review_word(str(choice)),
					"school %s choice '%s' comes from the ten review words" % [step_id, str(choice)])


# =============================================================================
# Helpers
# =============================================================================

func _review_word(word: String) -> bool:
	for entry: Variant in REVIEW_WORDS:
		if _same(str(entry), word):
			return true
	return false


func _sequence_answer(item: Dictionary) -> String:
	var parts: Array[String] = []
	for event_id: Variant in item.get("order", []):
		parts.append(str(event_id))
	return "-".join(parts)


func _check_answers(items: Array, expected: Array, label: String) -> void:
	_check(items.size() == expected.size(), "%s answer-key length is %d (got %d)" % [
		label, expected.size(), items.size()])
	for index: int in mini(items.size(), expected.size()):
		var item: Dictionary = items[index]
		var expected_value: String = str(expected[index])
		var answer: String = ""
		if expected_value.begins_with("__sequence:"):
			answer = "__sequence:" + _sequence_answer(item)
		elif answer.is_empty():
			answer = str(item.get("answer", ""))
			if answer.is_empty():
				answer = str(item.get("target", ""))
		_check(_same(answer, expected_value), "%s item %d answer is '%s' (got '%s')" % [
			label, index + 1, expected_value, answer])


func _check_answers_one_field(items: Array, field: String, expected: Array, label: String) -> void:
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get(field, ""))
		_check(_same(actual, str(expected[index])), "%s item %d %s is '%s' (got '%s')" % [
			label, index + 1, field, str(expected[index]), actual])


func _check_choice_counts(items: Array, wanted: int, label: String) -> void:
	for index: int in items.size():
		var item: Dictionary = items[index]
		if str(item.get("kind", "")) == "sequence_events":
			continue
		var choices: Array = item.get("choices", [])
		_check(choices.size() == wanted, "%s item %d has %d choices (got %d)" % [
			label, index + 1, wanted, choices.size()])
		var seen: Dictionary = {}
		for option: Variant in choices:
			var key: String = str(option).strip_edges().to_lower()
			_check(not seen.has(key), "%s item %d repeats choice '%s'" % [label, index + 1, str(option)])
			seen[key] = true
		var answer: String = str(item.get("answer", item.get("target", "")))
		if not choices.is_empty():
			_check(_contains_choice(choices, answer), "%s item %d answer is one of its choices" % [
				label, index + 1])


func _check_spoken(items: Array, label: String) -> void:
	for index: int in items.size():
		var item: Dictionary = items[index]
		if str(item.get("kind", "")) != "listen_choice":
			continue
		_check(_same(str(item.get("spoken", "")), str(item.get("answer", ""))),
			"%s item %d speaks its own answer" % [label, index + 1])


func _check_targets(items: Array, expected: Array, label: String) -> void:
	_check(items.size() == expected.size(), "%s has %d targets (got %d)" % [
		label, expected.size(), items.size()])
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get(
			"word", (items[index] as Dictionary).get("target", "")))
		_check(_same(actual, str(expected[index])), "%s item %d word is '%s' (got '%s')" % [
			label, index + 1, str(expected[index]), actual])


func _check_sentences(items: Array, wanted: int, expected: Array, label: String) -> void:
	_check(items.size() == wanted, "%s has %d items (got %d)" % [label, wanted, items.size()])
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get("sentence", ""))
		_check(actual == str(expected[index]), "%s item %d sentence mismatch: expected '%s', got '%s'" % [
			label, index + 1, str(expected[index]), actual])


func _contains_choice(choices: Array, answer: String) -> bool:
	for option: Variant in choices:
		if _same(str(option), answer):
			return true
	return false


## Word-level containment used for sentence-strip answers.
func _sentence_has_word(sentence: String, word: String) -> bool:
	var needle: String = word.strip_edges().to_lower()
	for raw: String in sentence.split(" "):
		if raw.strip_edges().to_lower().trim_suffix(".").trim_suffix(",").trim_suffix("!") \
				.trim_suffix("?").trim_suffix(":").trim_suffix(";") == needle:
			return true
	return false


func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(str(value))
	return out


func _same(a: String, b: String) -> bool:
	return a.strip_edges().to_lower() == b.strip_edges().to_lower()


func _print_errors(content: WordTrailContent) -> void:
	for message: String in content.errors:
		print("   loader error: %s" % message)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	print("   FAIL %s" % message)
