extends SceneTree
## Content audit for the Day 2-4 Word Trail sessions.
##
## These expectations are transcribed from the supplied curriculum content, not read back
## from the JSON under test. Every Daily Task answer key, every step's answer sequence, the
## exact supplied sentences, the choice counts and the target words are checked here.
##
## Run: Godot --headless --script res://scripts/tests/test_word_trail_content.gd

var _failures: int = 0


func _initialize() -> void:
	_check_session(
		"road",
		"The Safe Road Word Trail",
		2,
		["we", "can", "help", "said", "and"],
		["we", "can", "help", "said", "and", "we", "can", "help", "said", "and"],
		[[10, 10], [5, 5], [10, 10], [20]],
		[
			[["we", "can", "help", "said", "and", "can", "we", "and", "said", "help"],
				["we", "can", "help", "said", "and", "we", "help", "and", "can", "said"]],
			[["we", "can", "help", "said", "and"], ["we", "can", "help", "and", "said"]],
			[["we", "can", "help", "said", "and", "we", "said", "can", "and", "help"],
				["we", "can", "help", "and", "said", "we", "and", "said", "can", "help"]],
			[["we", "can", "help", "said", "and", "we", "said", "can", "and", "help",
				"we", "can", "help", "and", "said", "we", "and", "said", "can", "help"]],
		],
		[[2, 0], [3, 3], [3, 3], [3]]
	)

	_check_session(
		"church",
		"The Kindness Words at Church",
		3,
		["they", "went", "to", "the", "we"],
		["they", "went", "to", "the", "we", "they", "to", "went", "we", "the"],
		[[10], [10, 5], [10, 10], [20]],
		[
			[["they", "went", "to", "the", "we", "they", "to", "went", "we", "the"]],
			[["they", "went", "to", "the", "we", "they", "to", "went", "we", "the"],
				["they", "went", "to", "the", "we"]],
			[["they", "went", "to", "the", "church", "we", "went", "to", "the", "church"],
				["They", "went", "to", "the", "church", "We", "went", "to", "the", "church"]],
			[["They", "went", "to", "the", "They", "They", "went", "to", "the", "We",
				"to", "They", "went", "the", "We", "to", "They", "went", "the", "We"]],
		],
		[[3], [3, 3], [0, 0], [5]]
	)

	_check_session(
		"sari_sari_store",
		"Return-the-Purse Mission",
		4,
		["is", "this", "your", "yes", "it"],
		["is", "this", "your", "yes", "it", "this", "is", "your", "it", "yes"],
		[[20], [20], [20], [20]],
		[
			[["is", "this", "your", "yes", "it", "this", "is", "your", "it", "yes",
				"is", "this", "it", "your", "yes", "this", "your", "is", "yes", "it"]],
			[["Is", "this", "your", "it", "This", "Is", "it", "your", "It", "this",
				"is", "Is", "This", "your", "it", "It", "this", "Yes", "is", "your"]],
			[["Is", "it", "this", "is", "your", "Yes", "Is", "it", "this", "is",
				"your", "Yes", "Is", "it", "this", "is", "your", "Yes", "Is", "it"]],
			[["Is", "this", "your", "it", "is", "This", "this", "Yes", "is", "your",
				"Yes", "this", "it", "It", "your", "Is", "is", "Yes", "is", "it"]],
		],
		[[3], [3], [3], [3]]
	)

	_check_road_sentences()
	_check_church_sentences()
	_check_store_sentences()
	_check_daily_shape()

	if _failures == 0:
		print("RESULT: PASS - Day 2-4 content matches the supplied answer keys and sentences.")
	else:
		print("RESULT: FAIL - %d error(s)." % _failures)
	quit(0 if _failures == 0 else 1)


func _check_session(
	location: String,
	title: String,
	day: int,
	words: Array,
	daily_answers: Array,
	counts: Array,
	step_answers: Array,
	choice_counts: Array
) -> void:
	print("== %s ==" % location)
	var content: WordTrailContent = WordTrailContent.load_content(location)
	_check(content != null and content.loaded, "%s content loads" % location)
	if content == null or not content.loaded:
		return
	_check(content.title == title, "%s title is '%s' (got '%s')" % [location, title, content.title])
	_check(content.day_index == day, "%s day_index is %d" % [location, day])
	_check(content.target_words == _strings(words), "%s target words are %s" % [location, str(words)])

	var daily: Array = content.daily_items()
	_check(daily.size() == 10, "%s Daily Task has 10 items (got %d)" % [location, daily.size()])
	_check_answers(daily, daily_answers, "%s Daily Task" % location)
	_check_choice_counts(daily, 2, "%s Daily Task" % location)
	_check_spoken_matches_answer(daily, "%s Daily Task" % location)

	_check(content.steps.size() == 4, "%s has four steps (got %d)" % [location, content.steps.size()])
	for step_index: int in mini(counts.size(), content.steps.size()):
		var step_id: String = "step%d" % (step_index + 1)
		var expected_counts: Array = counts[step_index]
		var parts: Array = content.step(step_id).get("parts", [])
		_check(parts.size() == expected_counts.size(), "%s %s has %d part(s) (got %d)" % [
			location, step_id, expected_counts.size(), parts.size()])
		var flat: Array = content.flat_items(step_id)
		var expected_total: int = 0
		for count: int in expected_counts:
			expected_total += count
		_check(flat.size() == expected_total, "%s %s has %d items (got %d)" % [
			location, step_id, expected_total, flat.size()])
		for part_index: int in mini(parts.size(), expected_counts.size()):
			var items: Array = (parts[part_index] as Dictionary).get("items", [])
			_check(items.size() == int(expected_counts[part_index]), "%s %s part %d has %d items (got %d)" % [
				location, step_id, part_index + 1, int(expected_counts[part_index]), items.size()])
			var expected_answers: Array = step_answers[step_index][part_index]
			_check_answers(items, expected_answers, "%s %s part %d" % [location, step_id, part_index + 1])
			var wanted_choices: int = int(choice_counts[step_index][part_index])
			if wanted_choices > 0:
				_check_choice_counts(items, wanted_choices, "%s %s part %d" % [location, step_id, part_index + 1])


func _check_answers(items: Array, expected: Array, label: String) -> void:
	_check(items.size() == expected.size(), "%s answer-key length is %d (got %d)" % [
		label, expected.size(), items.size()])
	for index: int in mini(items.size(), expected.size()):
		var item: Dictionary = items[index]
		# Signpost items carry their requested word as `target`; every other kind uses
		# `answer`. The learner sees the same single correct word either way.
		var answer: String = str(item.get("answer", ""))
		if answer.is_empty():
			answer = str(item.get("target", ""))
		_check(_same(answer, str(expected[index])), "%s item %d answer is '%s' (got '%s')" % [
			label, index + 1, str(expected[index]), answer])


func _check_choice_counts(items: Array, wanted: int, label: String) -> void:
	for index: int in items.size():
		var item: Dictionary = items[index]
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
			_check(_contains(choices, answer), "%s item %d answer '%s' is one of its choices" % [
				label, index + 1, answer])


func _check_spoken_matches_answer(items: Array, label: String) -> void:
	for index: int in items.size():
		var item: Dictionary = items[index]
		_check(_same(str(item.get("spoken", "")), str(item.get("answer", ""))),
			"%s item %d speaks its own answer" % [label, index + 1])


func _check_road_sentences() -> void:
	var content: WordTrailContent = WordTrailContent.load_content("road")
	print("== Road sentences ==")
	_check_sentences(_part_items(content, "step2", 1), 5, [
		"We can help.", "We can help.", "We can help.", "We can help and share.",
		"We said we can help.",
	], "road step2")
	_check_sentences(_part_items(content, "step3", 1), 10, [
		"We can help.", "We can help.", "We can help.", "We can help and share.",
		"We said we can help.", "We said we can help.", "We can help and share.",
		"They said we can help.", "They said we can help.",
		"We said we can help and share.",
	], "road step3")
	var play: Array = content.flat_items("step4")
	_check(play.size() == 20, "road play has 20 items")
	var play_sentences: Array = [
		"We can help.", "We can help.", "We can help.", "We can help and share.",
		"We said we can help.", "We said we can help.", "We can help and share.",
		"They said we can help.", "They said we can help.",
		"We said we can help and share.",
	]
	for index: int in range(10, play.size()):
		_check_sentences([play[index]], 1, [play_sentences[index - 10]],
			"road play item %d" % (index + 1))
	_check_targets(_part_items(content, "step1", 1), [
		"we", "can", "help", "said", "and", "we", "help", "and", "can", "said",
	], "road learn follow path")
	_check_targets(_part_items(content, "step2", 1), ["we", "can", "help", "and", "said"],
		"road explore find")
	_check_targets(_part_items(content, "step3", 1), [
		"we", "can", "help", "and", "said", "we", "and", "said", "can", "help",
	], "road simulate find")


func _check_church_sentences() -> void:
	var content: WordTrailContent = WordTrailContent.load_content("church")
	print("== Church sentences ==")
	_check_sentences(_part_items(content, "step2", 1), 5, [
		"They went to the church.", "They went to the church.",
		"They went to the church.", "They went to the church.",
		"We went to the church.",
	], "church explore sentences")
	var simulate: Array = _part_items(content, "step3", 0)
	_check_sentences(simulate, 10, [
		"They went to the church.", "They went to the church.",
		"They went to the church.", "They went to the church.",
		"They went to the church.",
		"We went to the church.", "We went to the church.",
		"We went to the church.", "We went to the church.",
		"We went to the church.",
	], "church simulate")
	_check_requests(simulate, [
		"they", "went", "to", "the", "church", "we", "went", "to", "the", "church",
	], "church simulate requests")
	_check_requests(_part_items(content, "step3", 1), [
		"first word", "went", "to", "the", "last word",
		"first word", "went", "to", "the", "last word",
	], "church follow requests")
	var play: Array = content.flat_items("step4")
	_check_sentences(play, 20, [
		"_____ went to the church.", "They _____ to the church.",
		"They went _____ the church.", "They went to _____ church.",
		"_____ can help others.", "_____ went to pray together.",
		"We _____ to the church.", "We went _____ the church.",
		"We went to _____ church.", "_____ can show kindness.",
		"They went _____ pray.", "_____ went with their family.",
		"We _____ to pray.", "They went to _____ altar.",
		"_____ can help clean the church.", "We went _____ the church together.",
		"_____ went to listen to the story.", "They _____ to the church on Sunday.",
		"We went to _____ church to pray.", "_____ can be kind to everyone.",
	], "church play")
	for index: int in play.size():
		var choices: Array = (play[index] as Dictionary).get("choices", [])
		_check(choices.size() == 5, "church play item %d offers the five-word bank (got %d)" % [
			index + 1, choices.size()])


func _check_store_sentences() -> void:
	var content: WordTrailContent = WordTrailContent.load_content("sari_sari_store")
	print("== Sari-Sari Store sentences ==")
	var explore: Array = content.flat_items("step2")
	_check_sentences(explore, 20, [
		"___ this your purse?", "Is ___ your purse?", "Is this ___ purse?",
		"Yes, ___ is!", "___ is a snack.", "___ this your bag?",
		"Yes, ___ is my bag.", "Is this ___ notebook?", "___ is your pencil.",
		"Is ___ your book?", "Yes, it ___.", "___ this your coin?",
		"___ is a bottle.", "Is this ___ wallet?", "Yes, ___ is.",
		"___ is my snack.", "Is ___ your bag?", "___, it is!",
		"This ___ a pencil.", "Is this ___ purse?",
	], "store explore")
	var simulate: Array = content.flat_items("step3")
	_check_sentences(simulate, 20, [
		"___ this your purse?", "Yes, ___ is!", "Is ___ your bag?",
		"Yes, it ___.", "Is this ___ notebook?", "___, it is!",
		"___ this your coin?", "Yes, ___ is.", "Is ___ your pencil?",
		"Yes, it ___.", "Is this ___ snack?", "___, it is my snack!",
		"___ this your bottle?", "Yes, ___ is!", "Is ___ your book?",
		"Yes, it ___.", "Is this ___ wallet?", "___, it is!",
		"___ this your bag?", "Yes, ___ is!",
	], "store simulate")
	_check_speakers(simulate, [
		"Customer", "Storekeeper", "Customer", "Storekeeper", "Customer", "Storekeeper",
		"Customer", "Storekeeper", "Customer", "Storekeeper", "Customer", "Storekeeper",
		"Customer", "Storekeeper", "Customer", "Storekeeper", "Customer", "Storekeeper",
		"Customer", "Storekeeper",
	], "store simulate speakers")
	var play: Array = content.flat_items("step4")
	_check_sentences(play, 20, [
		"___ this your purse?", "Is ___ your purse?", "Is this ___ purse?",
		"Yes, ___ is!", "Yes, it ___.", "___ is a bag.",
		"Is ___ your notebook?", "___, it is my notebook!", "This ___ a pencil.",
		"Is this ___ snack?",
		"Customer: Is this your coin? Storekeeper: ___, it is!",
		"Customer: Is ___ your bottle?", "Storekeeper: Yes, ___ is.",
		"___ is my purse.", "Is this ___ book?", "Customer: ___ this your bag?",
		"Storekeeper: Yes, it ___.", "___, this is my purse!",
		"This ___ your pencil.",
		"Customer: Is this your purse? Storekeeper: Yes, ___ is!",
	], "store play")


func _check_daily_shape() -> void:
	print("== Daily Task shape ==")
	for location: String in ["road", "church", "sari_sari_store"]:
		var content: WordTrailContent = WordTrailContent.load_content(location)
		var daily: Array = content.daily_items()
		_check(daily.size() == 10, "%s Daily Task is ten items" % location)
		for index: int in daily.size():
			var item: Dictionary = daily[index]
			_check(str(item.get("kind", "")) == "listen_choice", "%s Daily item %d is listen_choice" % [
				location, index + 1])
			_check((item.get("choices", []) as Array).size() == 2, "%s Daily item %d has two choices" % [
				location, index + 1])
			_check(_contains(content.target_words, str(item.get("spoken", ""))),
				"%s Daily item %d speaks a target word" % [location, index + 1])


func _part_items(content: WordTrailContent, step_id: String, part_index: int) -> Array:
	var parts: Array = content.step(step_id).get("parts", [])
	if part_index < 0 or part_index >= parts.size():
		return []
	return (parts[part_index] as Dictionary).get("items", [])


func _check_sentences(items: Array, wanted: int, expected: Array, label: String) -> void:
	_check(items.size() == wanted, "%s has %d sentences (got %d)" % [label, wanted, items.size()])
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get("sentence", ""))
		_check(actual == str(expected[index]), "%s item %d sentence mismatch: '%s' (got '%s')" % [
			label, index + 1, str(expected[index]), actual])


func _check_targets(items: Array, expected: Array, label: String) -> void:
	_check(items.size() == expected.size(), "%s has %d targets (got %d)" % [
		label, expected.size(), items.size()])
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get("target", ""))
		_check(_same(actual, str(expected[index])), "%s item %d target is '%s' (got '%s')" % [
			label, index + 1, str(expected[index]), actual])


func _check_requests(items: Array, expected: Array, label: String) -> void:
	_check(items.size() == expected.size(), "%s has %d requests (got %d)" % [
		label, expected.size(), items.size()])
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get("request", ""))
		_check(_same(actual, str(expected[index])), "%s item %d request is '%s' (got '%s')" % [
			label, index + 1, str(expected[index]), actual])


func _check_speakers(items: Array, expected: Array, label: String) -> void:
	for index: int in mini(items.size(), expected.size()):
		var actual: String = str((items[index] as Dictionary).get("speaker", ""))
		_check(actual == str(expected[index]), "%s item %d speaker is '%s' (got '%s')" % [
			label, index + 1, str(expected[index]), actual])


func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(str(value))
	return out


func _contains(choices: Array, answer: String) -> bool:
	for option: Variant in choices:
		if _same(str(option), answer):
			return true
	return false


func _same(a: String, b: String) -> bool:
	return a.strip_edges().to_lower() == b.strip_edges().to_lower()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	print("   FAIL %s" % message)
