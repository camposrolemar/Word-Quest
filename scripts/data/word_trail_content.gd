class_name WordTrailContent
extends RefCounted
## Data model for the Word Trail sessions (Day 2 Road, Day 3 Church, Day 4 Sari-Sari Store
## and Days 5-8 Gymnasium, Farm, Libuacan Cold Spring, Maglambing Integrated School).
##
## Pure data layer: loads and validates `res://data/sessions/*.json` and knows nothing about
## scenes, autoloads or progression. Every item carries the exact choices and answer supplied
## in the curriculum content, and the validator refuses a file whose answer is missing from its
## own choices, whose find-the-word target is absent from its sentence, or whose Daily Task is
## not exactly ten two-choice listening items.
##
## Since Days 5-8 the files also carry a `content_status` (`source_verified`,
## `source_described_incomplete`, `pending_teacher_approval`) so a screen or a report can tell
## approved curriculum items apart from activities the source only described in prose.
##
## Adding another Word Trail day means adding a JSON file and one entry in FILE_BY_LOCATION;
## no screen code changes.

const SESSION_DIR: String = "res://data/sessions/"
const FILE_BY_LOCATION: Dictionary = {
	"road": "day_2_road.json",
	"church": "day_3_church.json",
	"sari_sari_store": "day_4_sari_sari_store.json",
	"gymnasium": "day_6_gymnasium.json",
	"farm": "day_5_farm.json",
	"libuacan_cold_spring": "day_7_libuacan_cold_spring.json",
	"school": "day_8_school.json",
}
const STEP_IDS: Array[String] = ["step1", "step2", "step3", "step4"]
const STEP_LABELS: Array[String] = ["LEARN", "EXPLORE", "SIMULATE", "PLAY"]
const SUPPORTED_SCHEMA_VERSIONS: Array[int] = [1]
const VALID_ITEM_KINDS: Array[String] = [
	"listen_choice", "find_sentence", "signpost", "follow_words", "fill_blank",
	"learn_card", "sentence_choice", "question", "sequence_events",
]
const STATUS_VERIFIED: String = "source_verified"
const STATUS_INCOMPLETE: String = "source_described_incomplete"
const STATUS_PENDING: String = "pending_teacher_approval"
const CONTENT_STATUSES: Array[String] = [STATUS_VERIFIED, STATUS_INCOMPLETE, STATUS_PENDING]
const DAILY_ITEM_COUNT: int = 10
const DAILY_CHOICE_COUNT: int = 2

var location_id: String = ""
var day_index: int = 0
var title: String = ""
var target_words: Array[String] = []
var learning_competency: String = ""
var learning_objectives: Array[String] = []
## `source_verified`, `source_described_incomplete` or `pending_teacher_approval`.
var content_status: String = STATUS_VERIFIED
var content_notes: Array[String] = []
var daily: Dictionary = {}
var steps: Array[Dictionary] = []
var errors: PackedStringArray = PackedStringArray()
## Non-fatal observations (e.g. a source option set where two sentences could match).
var warnings: PackedStringArray = PackedStringArray()
var loaded: bool = false


static func has_content(location_id: String) -> bool:
	return FILE_BY_LOCATION.has(location_id)


static func load_content(location: String) -> WordTrailContent:
	var content: WordTrailContent = WordTrailContent.new()
	content._load(location)
	return content


static func is_valid_item_kind(kind: String) -> bool:
	return VALID_ITEM_KINDS.has(kind)


func _load(location: String) -> void:
	if not FILE_BY_LOCATION.has(location):
		errors.append("No Word Trail content is registered for '%s'." % location)
		return
	var path: String = SESSION_DIR + str(FILE_BY_LOCATION[location])
	if not FileAccess.file_exists(path):
		errors.append("Session file not found: '%s'." % path)
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("Cannot open '%s' (error %d)." % [path, FileAccess.get_open_error()])
		return
	var raw: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("'%s' must contain a JSON object." % path)
		return
	var root: Dictionary = parsed

	var version: int = int(root.get("schema_version", -1))
	if not SUPPORTED_SCHEMA_VERSIONS.has(version):
		errors.append("Unsupported schema_version %d in '%s'." % [version, path])
		return

	location_id = str(root.get("location_id", "")).strip_edges()
	if location_id != location:
		errors.append("'location_id' is '%s', expected '%s'." % [location_id, location])
	day_index = int(root.get("day_index", 0))
	title = str(root.get("title", "")).strip_edges()
	learning_competency = str(root.get("learning_competency", "")).strip_edges()
	if title.is_empty():
		errors.append("'title' is empty.")
	if day_index < 1:
		errors.append("'day_index' must be positive.")

	target_words.clear()
	var raw_words: Variant = root.get("target_words", [])
	if typeof(raw_words) != TYPE_ARRAY:
		errors.append("'target_words' must be an array.")
	else:
		for word: Variant in (raw_words as Array):
			var clean: String = str(word).strip_edges()
			if not clean.is_empty() and not target_words.has(clean):
				target_words.append(clean)
	# Five target words for Days 2-7; the Day 8 final destination reviews ten words.
	if target_words.size() != 5 and target_words.size() != 10:
		errors.append("'target_words' must list exactly five (or ten review) words (got %d)." % target_words.size())

	learning_objectives.clear()
	var raw_objectives: Variant = root.get("learning_objectives", [])
	if typeof(raw_objectives) == TYPE_ARRAY:
		for line: Variant in (raw_objectives as Array):
			learning_objectives.append(str(line))

	content_status = str(root.get("content_status", STATUS_VERIFIED)).strip_edges()
	if content_status.is_empty():
		content_status = STATUS_VERIFIED
	if not CONTENT_STATUSES.has(content_status):
		errors.append("'content_status' must be one of %s (found '%s')." % [str(CONTENT_STATUSES), content_status])
	content_notes.clear()
	var raw_notes: Variant = root.get("status_notes", [])
	if typeof(raw_notes) == TYPE_ARRAY:
		for note: Variant in (raw_notes as Array):
			content_notes.append(str(note))

	_validate_daily(root.get("daily", {}))
	_validate_steps(root.get("steps", []))
	if errors.is_empty():
		loaded = true


func _validate_daily(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("'daily' must be an object.")
		return
	daily = (raw as Dictionary).duplicate(true)
	if str(daily.get("title", "")).strip_edges().is_empty():
		errors.append("daily: 'title' is empty.")
	if str(daily.get("instructions", "")).strip_edges().is_empty():
		errors.append("daily: 'instructions' is empty.")
	var raw_items: Variant = daily.get("items", [])
	if typeof(raw_items) != TYPE_ARRAY:
		errors.append("daily: 'items' must be an array.")
		return
	var items: Array = raw_items
	if items.size() != DAILY_ITEM_COUNT:
		errors.append("daily: must contain exactly %d items (got %d)." % [DAILY_ITEM_COUNT, items.size()])
	for index: int in items.size():
		var item: Variant = items[index]
		var label: String = "daily items[%d]" % index
		if typeof(item) != TYPE_DICTIONARY:
			errors.append("%s: must be an object." % label)
			continue
		_validate_item(item as Dictionary, label, true)


func _validate_steps(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("'steps' must be an array.")
		return
	var array: Array = raw
	if array.size() != STEP_IDS.size():
		errors.append("exactly four steps are required (got %d)." % array.size())
	var seen: Dictionary = {}
	for index: int in array.size():
		var step_variant: Variant = array[index]
		if typeof(step_variant) != TYPE_DICTIONARY:
			errors.append("steps[%d]: must be an object." % index)
			continue
		var step_data: Dictionary = step_variant
		var step_id: String = str(step_data.get("id", "")).strip_edges()
		var label: String = "step '%s'" % step_id
		if step_id.is_empty():
			errors.append("steps[%d]: 'id' is empty." % index)
			continue
		if seen.has(step_id):
			errors.append("Duplicate step id '%s'." % step_id)
		seen[step_id] = true
		if index < STEP_IDS.size() and step_id != STEP_IDS[index]:
			errors.append("steps[%d] must be '%s', found '%s'." % [index, STEP_IDS[index], step_id])
		if str(step_data.get("label", "")).strip_edges().is_empty():
			errors.append("%s: 'label' is empty." % label)
		if str(step_data.get("title", "")).strip_edges().is_empty():
			errors.append("%s: 'title' is empty." % label)
		if str(step_data.get("instructions", "")).strip_edges().is_empty():
			errors.append("%s: 'instructions' is empty." % label)
		var step_status: String = str(step_data.get("content_status", "")).strip_edges()
		if not step_status.is_empty() and not CONTENT_STATUSES.has(step_status):
			errors.append("%s: 'content_status' must be one of %s (found '%s')." % [
				label, str(CONTENT_STATUSES), step_status])
		var passage: String = str(step_data.get("passage", ""))
		if not passage.is_empty() and str(step_data.get("passage_title", "")).is_empty():
			errors.append("%s: a 'passage' needs a 'passage_title'." % label)
		for question_entry: Variant in (step_data.get("questions", []) as Array):
			if str(question_entry).strip_edges().is_empty():
				errors.append("%s: 'questions' entries must be non-empty." % label)
		var raw_parts: Variant = step_data.get("parts", [])
		if typeof(raw_parts) != TYPE_ARRAY or (raw_parts as Array).is_empty():
			errors.append("%s: 'parts' must be a non-empty array." % label)
			continue
		var part_count: int = 0
		for part_index: int in (raw_parts as Array).size():
			var part_variant: Variant = (raw_parts as Array)[part_index]
			if typeof(part_variant) != TYPE_DICTIONARY:
				errors.append("%s parts[%d]: must be an object." % [label, part_index])
				continue
			var part_data: Dictionary = part_variant
			var part_label: String = "%s part %d" % [label, part_index + 1]
			if str(part_data.get("title", "")).strip_edges().is_empty():
				errors.append("%s: 'title' is empty." % part_label)
			var raw_items: Variant = part_data.get("items", [])
			if typeof(raw_items) != TYPE_ARRAY or (raw_items as Array).is_empty():
				errors.append("%s: 'items' must be a non-empty array." % part_label)
				continue
			for item_index: int in (raw_items as Array).size():
				part_count += 1
				var item_variant: Variant = (raw_items as Array)[item_index]
				if typeof(item_variant) != TYPE_DICTIONARY:
					errors.append("%s items[%d]: must be an object." % [part_label, item_index])
					continue
				_validate_item(item_variant as Dictionary, "%s items[%d]" % [part_label, item_index], false)
		if part_count == 0:
			errors.append("%s: contains no items." % label)
		var stored: Dictionary = step_data.duplicate(true)
		stored["_item_count"] = part_count
		steps.append(stored)


## One item. `daily_mode` additionally enforces the warm-up shape: a listening prompt with
## exactly two choices.
func _validate_item(item: Dictionary, label: String, daily_mode: bool) -> void:
	var kind: String = str(item.get("kind", "")).strip_edges()
	if not VALID_ITEM_KINDS.has(kind):
		errors.append("%s: unknown kind '%s'." % [label, kind])
		return
	if daily_mode and kind != "listen_choice":
		errors.append("%s: Daily Task items must be listen_choice." % label)

	var choices: Array = []
	var raw_choices: Variant = item.get("choices", [])
	if typeof(raw_choices) == TYPE_ARRAY:
		choices = raw_choices
	elif kind in ["listen_choice", "find_sentence", "fill_blank", "sentence_choice", "question"]:
		errors.append("%s: 'choices' is missing." % label)
	if daily_mode and choices.size() != DAILY_CHOICE_COUNT:
		errors.append("%s: Daily Task items need exactly %d choices (got %d)." % [
			label, DAILY_CHOICE_COUNT, choices.size()])

	if not choices.is_empty():
		var seen: Dictionary = {}
		for option: Variant in choices:
			var key: String = str(option).strip_edges().to_lower()
			if key.is_empty():
				errors.append("%s: a choice is empty." % label)
			elif seen.has(key):
				errors.append("%s: choice '%s' is repeated." % [label, str(option)])
			seen[key] = true

	match kind:
		"listen_choice":
			var spoken: String = str(item.get("spoken", "")).strip_edges()
			if spoken.is_empty():
				errors.append("%s: 'spoken' is empty." % label)
			if not _choice_matches(choices, spoken):
				errors.append("%s: the spoken word '%s' is not one of its choices." % [label, spoken])
		"learn_card":
			var card_word: String = str(item.get("word", "")).strip_edges()
			if card_word.is_empty():
				errors.append("%s: 'word' is empty." % label)
			elif not target_words.has(card_word):
				errors.append("%s: word '%s' is not a target word." % [label, card_word])
			# Day 8's review cards carry no example sentences; the other LEARN sets do.
			var card_sentence: String = str(item.get("sentence", "")).strip_edges()
			if not card_sentence.is_empty() \
					and not _sentence_has_word(card_sentence, card_word):
				warnings.append(
					"%s: card sentence '%s' does not visibly contain the word '%s'."
					% [label, card_sentence, card_word])
		"sentence_choice":
			var spoken_word: String = str(item.get("spoken", "")).strip_edges()
			if spoken_word.is_empty():
				errors.append("%s: 'spoken' is empty." % label)
			elif not target_words.has(spoken_word):
				errors.append("%s: spoken word '%s' is not a target word." % [label, spoken_word])
			var answer_sentence: String = str(item.get("answer", "")).strip_edges()
			if answer_sentence.is_empty():
				errors.append("%s: 'answer' is empty." % label)
			elif not _choice_matches(choices, answer_sentence):
				errors.append("%s: 'answer' is not one of the sentence choices." % label)
			elif not _sentence_has_word(answer_sentence, spoken_word):
				errors.append("%s: the answer sentence does not contain the spoken word '%s'." % [
					label, spoken_word])
			# The curriculum source may accidentally offer two matching sentences; the
			# chosen answer still has to contain the word, and the ambiguity is reported.
			var matches: Array[String] = []
			for option: Variant in choices:
				if _sentence_has_word(str(option), spoken_word):
					matches.append(str(option))
			if matches.size() > 1:
				warnings.append(
					"%s: %d sentence choices contain '%s'; the validated answer is '%s'."
					% [label, matches.size(), spoken_word, answer_sentence])
		"question":
			if str(item.get("question", "")).strip_edges().is_empty():
				errors.append("%s: 'question' is empty." % label)
			if choices.size() < 2:
				errors.append("%s: a comprehension question needs at least two choices (got %d)." % [
					label, choices.size()])
			var answer_variant: String = str(item.get("answer", "")).strip_edges()
			if answer_variant.is_empty():
				errors.append("%s: 'answer' is empty." % label)
			elif not _choice_matches(choices, answer_variant):
				errors.append("%s: 'answer' is not one of its choices." % label)
		"sequence_events":
			var events: Array = []
			var raw_events: Variant = item.get("events", [])
			if typeof(raw_events) == TYPE_ARRAY:
				events = raw_events
			if events.size() < 2:
				errors.append("%s: a sequence item needs at least two events (got %d)." % [
					label, events.size()])
			var event_ids: Array[String] = []
			for event_variant: Variant in events:
				if typeof(event_variant) != TYPE_DICTIONARY:
					errors.append("%s: each event must be an object with 'id' and 'text'." % label)
					continue
				var event_data: Dictionary = event_variant
				var event_id: String = str(event_data.get("id", "")).strip_edges()
				if event_id.is_empty():
					errors.append("%s: an event is missing its 'id'." % label)
				elif event_ids.has(event_id):
					errors.append("%s: duplicate event id '%s'." % [label, event_id])
				else:
					event_ids.append(event_id)
				if not str(event_data.get("text", "")).strip_edges().is_empty():
					continue
				errors.append("%s: event '%s' has no 'text'." % [label, event_id])
			var order: Array = []
			var raw_order: Variant = item.get("order", [])
			if typeof(raw_order) == TYPE_ARRAY:
				order = raw_order
			if order.size() != events.size():
				errors.append("%s: 'order' must contain every event id once (got %d of %d)." % [
					label, order.size(), events.size()])
			else:
				var remaining: Array[String] = event_ids.duplicate()
				for event_id: Variant in order:
					var key: String = str(event_id).strip_edges()
					if not remaining.has(key):
						errors.append("%s: 'order' entry '%s' is not an event id of this item." % [
							label, key])
						continue
					remaining.erase(key)
		"signpost":
			var target: String = str(item.get("target", "")).strip_edges()
			if target.is_empty():
				errors.append("%s: 'target' is empty." % label)
			elif not target_words.has(target):
				errors.append("%s: target '%s' is not a target word." % [label, target])
		"find_sentence":
			var sentence: String = str(item.get("sentence", "")).strip_edges()
			var target: String = str(item.get("target", "")).strip_edges()
			if sentence.is_empty():
				errors.append("%s: 'sentence' is empty." % label)
			if target.is_empty():
				errors.append("%s: 'target' is empty." % label)
			elif not _sentence_has_word(sentence, target):
				errors.append("%s: target '%s' does not occur in '%s'." % [label, target, sentence])
			if not _choice_matches(choices, target):
				errors.append("%s: target '%s' is not one of its choices." % [label, target])
			if choices.size() < 3:
				errors.append("%s: a find-the-word item needs three choices (got %d)." % [label, choices.size()])
		"follow_words":
			var sentence: String = str(item.get("sentence", "")).strip_edges()
			var request: String = str(item.get("request", "")).strip_edges()
			var answer: String = str(item.get("answer", "")).strip_edges()
			if sentence.is_empty():
				errors.append("%s: 'sentence' is empty." % label)
			if request.is_empty():
				errors.append("%s: 'request' is empty." % label)
			if answer.is_empty():
				errors.append("%s: 'answer' is empty." % label)
			elif not _sentence_has_word(sentence, answer):
				errors.append("%s: answer '%s' does not occur in '%s'." % [label, answer, sentence])
		"fill_blank":
			var sentence: String = str(item.get("sentence", "")).strip_edges()
			var answer: String = str(item.get("answer", "")).strip_edges()
			if sentence.is_empty():
				errors.append("%s: 'sentence' is empty." % label)
			elif not sentence.contains("___"):
				errors.append("%s: the sentence has no blank (___)." % label)
			if answer.is_empty():
				errors.append("%s: 'answer' is empty." % label)
			elif not _choice_matches(choices, answer):
				errors.append("%s: answer '%s' is not one of its choices." % [label, answer])
			if choices.size() < 3:
				errors.append("%s: a fill-in-the-blank item needs three choices (got %d)." % [
					label, choices.size()])


func _choice_matches(choices: Array, answer: String) -> bool:
	var needle: String = answer.strip_edges().to_lower()
	for option: Variant in choices:
		if str(option).strip_edges().to_lower() == needle:
			return true
	return false


## Word-level check: "the" must match "the" in "the church." but never inside "there".
func _sentence_has_word(sentence: String, word: String) -> bool:
	var needle: String = word.strip_edges().to_lower()
	for raw: String in sentence.split(" "):
		if _strip_token_punctuation(raw.strip_edges().to_lower()) == needle:
			return true
	return false


## Characters that wrap a quoted word ("'We", 'help,'") without being part of it.
## Internal punctuation (don't) is kept.
const _TOKEN_PUNCTUATION: String = ".,!?:;\"'“”‘’"


func _strip_token_punctuation(token: String) -> String:
	var start: int = 0
	var end: int = token.length()
	while start < end and _TOKEN_PUNCTUATION.contains(token[start]):
		start += 1
	while end > start and _TOKEN_PUNCTUATION.contains(token[end - 1]):
		end -= 1
	return token.substr(start, end - start)


# --- accessors ---------------------------------------------------------------

func step(step_id: String) -> Dictionary:
	for entry: Dictionary in steps:
		if str(entry.get("id", "")) == step_id:
			return entry.duplicate(true)
	return {}


func step_index(step_id: String) -> int:
	for index: int in steps.size():
		if str(steps[index].get("id", "")) == step_id:
			return index
	return -1


## Every item in a step, in presentation order, annotated with the part it belongs to.
func flat_items(step_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var entry: Dictionary = step(step_id)
	if entry.is_empty():
		return out
	var parts: Array = entry.get("parts", [])
	for part_index: int in parts.size():
		var part_data: Dictionary = parts[part_index]
		var items: Array = part_data.get("items", [])
		for item_index: int in items.size():
			var item: Dictionary = (items[item_index] as Dictionary).duplicate(true)
			item["_part_index"] = part_index
			item["_part_title"] = str(part_data.get("title", ""))
			item["_part_instructions"] = str(part_data.get("instructions", ""))
			item["_part_item_index"] = item_index
			item["_part_item_count"] = items.size()
			out.append(item)
	return out


func item_count(step_id: String) -> int:
	return flat_items(step_id).size()


func part_titles(step_id: String) -> Array[String]:
	var out: Array[String] = []
	var entry: Dictionary = step(step_id)
	if entry.is_empty():
		return out
	for part_data: Variant in (entry.get("parts", []) as Array):
		out.append(str((part_data as Dictionary).get("title", "")))
	return out


func daily_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = daily.get("items", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item: Variant in (raw as Array):
		if typeof(item) == TYPE_DICTIONARY:
			out.append((item as Dictionary).duplicate(true))
	return out
