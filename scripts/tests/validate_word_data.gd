extends SceneTree
## Headless validator and self-tests for WORD QUEST curriculum data.
##
## Run with:
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tests/validate_word_data.gd
##
## Exits 0 when every bank and every self-test passes, 1 otherwise.
## Intentionally depends only on the data layer: autoloads are NOT available in
## --script mode, so nothing here may reference GameState, SaveSystem,
## AudioManager, or SceneRouter.
##
## Self-tests write their malformed fixtures to `user://` and delete them again.
## They never write into res://data/words/, so no invalid bank is ever left in
## the project.

const Loader := preload("res://scripts/data/word_bank_loader.gd")
const WORDS_DIR: String = "res://data/words"
const TMP_PREFIX: String = "user://wq_selftest_"

const VALID_WORD: String = '{"id":"w1","word":"dam","part_of_speech":"noun","definition":"a structure that holds back water","example_sentence":"The dam holds water.","difficulty_tier":1,"competency_code":"EN3VWK-I-1","source_day":1}'
const VALID_CHALLENGE: String = '{"id":"c1","type":"fill_in_the_blank","prompt_sentence":"The ______ holds water.","missing_token":"______","correct_answer":"dam","distractors":["mythical","preserve"],"learning_objective":"Identify the word.","competency_code":"EN3VWK-I-1","difficulty_tier":1,"source_day":1}'

var _failures: int = 0
var _warnings: int = 0


func _initialize() -> void:
	print("WORD QUEST - vocabulary data validator")
	print("Godot version: " + str(Engine.get_version_info()["string"]))
	print("")

	print("== Project banks ==")
	var banks: PackedStringArray = Loader.discover_banks(WORDS_DIR)
	if banks.is_empty():
		print("FAIL: no word bank .json files were discovered in %s." % WORDS_DIR)
		_failures += 1
		_finish()
		return

	for path: String in banks:
		_validate_bank(path)

	print("== Data-layer self-tests ==")
	_run_self_tests()

	_finish()


func _validate_bank(path: String) -> void:
	print("-- Checking %s" % path)
	var report = Loader.load_bank(path)

	for message: String in report.errors:
		_fail("   %s" % message)
	for message: String in report.warnings:
		_warn("   %s" % message)

	if not report.loaded:
		print("   FAILED: bank did not load.")
		print("")
		return

	print("   Loaded %d word(s) and %d challenge(s)." % [report.word_count(), report.challenge_count()])
	_check_words(report)
	_check_challenges(report)
	_check_cross_references(report)
	print("")


func _check_words(report) -> void:
	var seen_ids: Dictionary = {}
	for entry in report.words:
		if entry.id.strip_edges().is_empty():
			_fail("   Word '%s' has an empty id." % entry.word)
		if entry.definition.strip_edges().is_empty():
			_fail("   Word '%s' has an empty definition." % entry.word)
		if entry.example_sentence.strip_edges().is_empty():
			_fail("   Word '%s' is missing an example sentence." % entry.word)
		if entry.example_sentence.to_lower().find(entry.word.to_lower()) == -1:
			_warn("   Word '%s' does not appear in its own example sentence." % entry.word)
		if entry.competency_code.strip_edges().is_empty():
			_fail("   Word '%s' has no competency_code." % entry.word)
		if entry.source_day <= 0:
			_fail("   Word '%s' has no valid source_day." % entry.word)
		if seen_ids.has(entry.id):
			_fail("   Duplicate word id '%s'." % entry.id)
		seen_ids[entry.id] = true


func _check_challenges(report) -> void:
	for entry in report.challenges:
		if entry.correct_answer.strip_edges().is_empty():
			_fail("   Challenge '%s' has no correct_answer." % entry.id)
		if entry.distractors.is_empty():
			_fail("   Challenge '%s' has no distractor options." % entry.id)
		if entry.distractors.size() < 2:
			_warn("   Challenge '%s' offers only %d option(s); 3 or more is better for a multiple-choice task." % [entry.id, entry.option_count()])
		for distractor: String in entry.distractors:
			if distractor.strip_edges().is_empty():
				_fail("   Challenge '%s' has an empty distractor option." % entry.distractors)
			if distractor.to_lower() == entry.correct_answer.to_lower():
				_fail("   Challenge '%s' lists its correct answer as a distractor." % entry.id)
		if entry.prompt_sentence.find(entry.missing_token) == -1:
			_fail("   Challenge '%s' prompt does not contain its missing_token." % entry.id)
		if entry.learning_objective.strip_edges().is_empty():
			_fail("   Challenge '%s' has no learning_objective." % entry.id)
		_check_option_contract(entry)


## Guards the option-ordering contract: the data model exposes a deterministic
## base order and never a ready-to-display one that pins the answer to slot 0.
func _check_option_contract(entry) -> void:
	var label: String = "Challenge '%s'" % entry.id

	if entry.has_method("options"):
		_fail("   %s still exposes options(); the answer-position trap has returned." % label)
	if not entry.has_method("base_option_order"):
		_fail("   %s has no base_option_order()." % label)
		return

	var first: PackedStringArray = entry.base_option_order()
	var second: PackedStringArray = entry.base_option_order()
	if first != second:
		_fail("   %s base_option_order() is not deterministic." % label)
	if first.size() != entry.option_count():
		_fail("   %s base_option_order() has %d entries but option_count() is %d." % [label, first.size(), entry.option_count()])
	if entry.option_index_of(entry.correct_answer) == -1:
		_fail("   %s base option order does not contain its correct answer." % label)
	if entry.option_at(0) != entry.correct_answer:
		_fail("   %s base order[0] is no longer the correct answer; the documented contract has changed." % label)
	if entry.option_at(-1) != "" or entry.option_at(first.size()) != "":
		_fail("   %s option_at() must return \"\" for out-of-range indices." % label)
	if entry.option_index_of("definitely_not_an_option") != -1:
		_fail("   %s option_index_of() matched a value that is not an option." % label)

	var unique: Dictionary = {}
	for option: String in first:
		var key: String = option.to_lower()
		if unique.has(key):
			_fail("   %s repeats option '%s'." % [label, option])
		unique[key] = true
	if unique.has(entry.correct_answer.to_lower()) and _count_key(unique, entry.correct_answer.to_lower()) != 1:
		_fail("   %s contains its correct answer more than once." % label)


func _count_key(source: Dictionary, key: String) -> int:
	var count: int = 0
	for existing: String in source.keys():
		if existing == key:
			count += 1
	return count


func _check_cross_references(report) -> void:
	for entry in report.challenges:
		if report.find_word(entry.correct_answer) == null:
			_fail("   Challenge '%s' answer '%s' is not defined in this bank's word list." % [entry.id, entry.correct_answer])
		for distractor: String in entry.distractors:
			if report.find_word(distractor) == null:
				_warn("   Challenge '%s' distractor '%s' is not defined in this bank's word list." % [entry.id, distractor])


# --- self-tests -------------------------------------------------------------
# Fixtures live in user:// and are removed after use.

func _run_self_tests() -> void:
	_test_empty_word_id_is_rejected()
	_test_zero_challenges_is_rejected()
	_test_missing_challenges_key_is_rejected()
	_test_duplicate_prompts_warn_and_keep_both()
	_test_duplicate_prompts_ignore_case_and_padding()
	_test_valid_fixture_loads_clean()
	print("")


func _test_empty_word_id_is_rejected() -> void:
	var bad_word: String = VALID_WORD.replace('"id":"w1"', '"id":""')
	var report = _write_and_load("empty_word_id", _bank([bad_word], [VALID_CHALLENGE]))
	_expect_error(report, "'id' is empty or missing", "empty vocabulary id is rejected")


func _test_zero_challenges_is_rejected() -> void:
	var report = _write_and_load("zero_challenges", _bank([VALID_WORD], []))
	_expect_error(report, "no usable challenge entries", "empty challenges array is rejected")


func _test_missing_challenges_key_is_rejected() -> void:
	var json: String = '{"schema_version":1,"words":[%s]}' % VALID_WORD
	var report = _write_and_load("missing_challenges_key", json)
	_expect_error(report, "no usable challenge entries", "missing challenges key is rejected")


func _test_duplicate_prompts_warn_and_keep_both() -> void:
	var second: String = VALID_CHALLENGE.replace('"c1"', '"c2"')
	var report = _write_and_load("duplicate_prompts", _bank([VALID_WORD], [VALID_CHALLENGE, second]))
	_expect_warning(report, "'c2' repeats the prompt of 'c1'", "duplicate prompts are reported with both ids")
	_expect_condition(report.loaded, "duplicate-prompt bank still loads", "duplicate prompts do not invalidate the bank")
	_expect_condition(report.challenge_count() == 2, "both duplicate entries are preserved", "duplicate prompts keep both source entries")


func _test_duplicate_prompts_ignore_case_and_padding() -> void:
	var second: String = VALID_CHALLENGE \
		.replace('"c1"', '"c2"') \
		.replace('"The ______ holds water."', '"  the ______ HOLDS WATER.  "')
	var report = _write_and_load("duplicate_prompts_case", _bank([VALID_WORD], [VALID_CHALLENGE, second]))
	_expect_warning(report, "'c2' repeats the prompt of 'c1'", "duplicate detection ignores case and padding")


func _test_valid_fixture_loads_clean() -> void:
	var report = _write_and_load("valid_fixture", _bank([VALID_WORD], [VALID_CHALLENGE]))
	_expect_condition(report.is_valid(), "valid fixture loads without errors", "well-formed fixture is accepted")
	_expect_condition(report.word_count() == 1 and report.challenge_count() == 1, "valid fixture entry counts", "valid fixture reports 1 word and 1 challenge")


func _bank(words_json: Array, challenges_json: Array) -> String:
	return '{"schema_version":1,"words":[%s],"challenges":[%s]}' % [",".join(words_json), ",".join(challenges_json)]


func _write_and_load(label: String, json: String):
	var path: String = TMP_PREFIX + label + ".json"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_fail("[self-test] %s: could not write fixture to %s" % [label, path])
		return null
	file.store_string(json)
	file.close()
	var report = Loader.load_bank(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return report


func _expect_error(report, needle: String, label: String) -> void:
	if report == null:
		_fail("[self-test] %s: loader returned nothing" % label)
		return
	var found: bool = false
	for message: String in report.errors:
		if message.find(needle) != -1:
			found = true
			break
	if found:
		print("   ok   %s" % label)
		return
	_fail("[self-test] %s: expected an error containing '%s', got: %s" % [label, needle, str(report.errors)])


func _expect_warning(report, needle: String, label: String) -> void:
	if report == null:
		_fail("[self-test] %s: loader returned nothing" % label)
		return
	var found: bool = false
	for message: String in report.warnings:
		if message.find(needle) != -1:
			found = true
			break
	if found:
		print("   ok   %s" % label)
		return
	_fail("[self-test] %s: expected a warning containing '%s', got: %s" % [label, needle, str(report.warnings)])


func _expect_condition(condition: bool, detail: String, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail("[self-test] %s" % label)


func _fail(message: String) -> void:
	_failures += 1
	print(message)


func _warn(message: String) -> void:
	_warnings += 1
	print(message)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("RESULT: PASS - %d warning(s), 0 error(s)." % _warnings)
		quit(0)
		return
	print("RESULT: FAIL - %d error(s), %d warning(s)." % [_failures, _warnings])
	quit(1)