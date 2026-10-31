class_name ChallengeSession
extends RefCounted
## One playable session: the ordered activity items for a single village location.
##
## Data layer only. Holds no scene or presentation knowledge and depends on no
## autoload, so a whole session can be loaded, scored, and asserted on headlessly.
##
## Each item carries its own `kind` so the eight sessions can use eight genuinely
## different mechanics instead of one generic question template. Every item must also
## carry provenance (`content_source` / `review_status`) so placeholder teaching copy
## is never presented as verified curriculum.
##
## A session may also be *explicitly empty*: `"content_status": "awaiting_new_content"`
## with `"items": []`. That is a valid placeholder for a location whose old teaching
## content was removed and whose replacement has not been supplied yet. The marker is
## required precisely so a truncated file cannot masquerade as a finished placeholder.

const SUPPORTED_SCHEMA_VERSIONS: Array[int] = [1]

const CONTENT_STATUS_AWAITING: String = "awaiting_new_content"
const VALID_CONTENT_STATUSES: PackedStringArray = ["", CONTENT_STATUS_AWAITING]

## Mechanics the session layer understands. `sentence_challenge` reuses the existing
## validated SentenceChallenge shape; the old Church items were removed with the rest of
## the teaching content and will be replaced by the next content pass.
const VALID_ITEM_KINDS: PackedStringArray = [
	"picture_match",
	"sequence",
	"sentence_challenge",
	"fill_in_the_blank",
	"choose_correct_word",
	"meaning_match",
	"word_hunt",
	"odd_one_out",
	"cluster_sort",
	"sentence_build",
	"mixed_review",
]

const CONTENT_SOURCE_PREPROPOSAL: String = "preproposal"
const CONTENT_SOURCE_PLACEHOLDER: String = "placeholder"
const VALID_CONTENT_SOURCES: PackedStringArray = [CONTENT_SOURCE_PREPROPOSAL, CONTENT_SOURCE_PLACEHOLDER]
const REVIEW_VERIFIED: String = "verified"
const REVIEW_NEEDED: String = "needs_teacher_review"
const VALID_REVIEW_STATUSES: PackedStringArray = [REVIEW_VERIFIED, REVIEW_NEEDED]

var session_id: String = ""
var location_id: String = ""
var day_index: int = 0
var title: String = ""
var activity_type: String = ""
## "" for a normal session, or CONTENT_STATUS_AWAITING for a location that has no
## replacement teaching content yet.
var content_status: String = ""
var instructions: String = ""
var items: Array[Dictionary] = []
var errors: PackedStringArray = PackedStringArray()
var warnings: PackedStringArray = PackedStringArray()
var loaded: bool = false


static func load_session(path: String) -> ChallengeSession:
	var session: ChallengeSession = ChallengeSession.new()
	session._load(path)
	return session


func _load(path: String) -> void:
	if not FileAccess.file_exists(path):
		errors.append("Session file not found: '%s'." % path)
		return

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("Cannot open '%s' for reading (error %d)." % [path, FileAccess.get_open_error()])
		return
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed == null or typeof(parsed) != TYPE_DICTIONARY:
		errors.append("'%s' must contain a JSON object at the top level." % path)
		return

	var root: Dictionary = parsed
	var version: int = int(root.get("schema_version", -1))
	if not SUPPORTED_SCHEMA_VERSIONS.has(version):
		errors.append("Unsupported schema_version %d in '%s'." % [version, path])
		return

	session_id = str(root.get("session_id", "")).strip_edges()
	location_id = str(root.get("location_id", "")).strip_edges()
	day_index = int(root.get("day_index", 0))
	title = str(root.get("title", "")).strip_edges()
	activity_type = str(root.get("activity_type", "")).strip_edges()
	content_status = str(root.get("content_status", "")).strip_edges()
	instructions = str(root.get("instructions", "")).strip_edges()

	if session_id.is_empty():
		errors.append("'session_id' is empty or missing.")
	if location_id.is_empty():
		errors.append("'location_id' is empty or missing.")
	if title.is_empty():
		errors.append("'title' is empty or missing.")
	if instructions.is_empty():
		errors.append("'instructions' is empty or missing.")
	if day_index < Location.MIN_DAY_INDEX or day_index > Location.MAX_DAY_INDEX:
		errors.append("'day_index' %d is outside %d-%d." % [day_index, Location.MIN_DAY_INDEX, Location.MAX_DAY_INDEX])
	if not VALID_CONTENT_STATUSES.has(content_status):
		errors.append("'content_status' must be one of %s, found '%s'." % [str(VALID_CONTENT_STATUSES), content_status])

	var raw_items: Variant = root.get("items", null)
	if typeof(raw_items) != TYPE_ARRAY:
		errors.append("'items' must be an array, found %s." % type_string(typeof(raw_items)))
		return

	var seen: Dictionary = {}
	for index: int in (raw_items as Array).size():
		var item: Dictionary = (raw_items as Array)[index] as Dictionary
		var accepted: Dictionary = _validate_item(item, index, seen)
		if not accepted.is_empty():
			items.append(accepted)

	# An empty session is only acceptable when the file says so out loud. A file whose
	# items were lost or half-written must still fail validation rather than quietly
	# render as "content coming soon".
	var awaiting: bool = content_status == CONTENT_STATUS_AWAITING
	if items.is_empty() and not awaiting:
		errors.append("'%s' contains no usable items and is not marked '%s'." % [path, CONTENT_STATUS_AWAITING])
	if not items.is_empty() and awaiting:
		errors.append("'%s' is marked '%s' but still contains items." % [path, CONTENT_STATUS_AWAITING])
	if errors.is_empty():
		loaded = true


func _validate_item(item: Dictionary, index: int, seen: Dictionary) -> Dictionary:
	var label: String = "items[%d]" % index
	var local: PackedStringArray = []

	var item_id: String = str(item.get("id", "")).strip_edges()
	if item_id.is_empty():
		local.append("%s: 'id' is empty or missing." % label)
	elif seen.has(item_id):
		local.append("%s: duplicate item id '%s'." % [label, item_id])

	var kind: String = str(item.get("kind", "")).strip_edges()
	if not VALID_ITEM_KINDS.has(kind):
		local.append("%s: 'kind' '%s' is not one of %s." % [label, kind, str(VALID_ITEM_KINDS)])
		_report(label, local)
		return {}

	var content_source: String = str(item.get("content_source", "")).strip_edges()
	var review_status: String = str(item.get("review_status", "")).strip_edges()
	if not VALID_CONTENT_SOURCES.has(content_source):
		local.append("%s: 'content_source' must be one of %s, found '%s'." % [label, str(VALID_CONTENT_SOURCES), content_source])
	if not VALID_REVIEW_STATUSES.has(review_status):
		local.append("%s: 'review_status' must be one of %s, found '%s'." % [label, str(VALID_REVIEW_STATUSES), review_status])
	# The safeguard that matters most: provisional copy must never be stamped verified.
	if content_source == CONTENT_SOURCE_PLACEHOLDER and review_status == REVIEW_VERIFIED:
		local.append("%s: placeholder content cannot be marked '%s'." % [label, REVIEW_VERIFIED])

	match kind:
		"picture_match":
			local.append_array(_need_strings(item, label, ["prompt", "correct_answer", "distractors"]))
		"sequence", "sentence_build":
			local.append_array(_validate_ordering(item, label))
		"fill_in_the_blank", "choose_correct_word", "sentence_challenge":
			local.append_array(_validate_sentence_challenge(item, label))
		"meaning_match":
			local.append_array(_validate_meaning(item, label))
		"word_hunt":
			local.append_array(_validate_word_hunt(item, label))
		"odd_one_out":
			local.append_array(_validate_odd_one_out(item, label))
		"cluster_sort":
			local.append_array(_validate_cluster_sort(item, label))
		"mixed_review":
			local.append_array(_validate_mixed_review(item, label))

	if not local.is_empty():
		_report(label, local)
		return {}
	seen[item_id] = true

	var accepted: Dictionary = item.duplicate(true)
	accepted["id"] = item_id
	accepted["kind"] = kind
	accepted["content_source"] = content_source
	accepted["review_status"] = review_status
	return accepted


func _report(label: String, local: PackedStringArray) -> void:
	for message: String in local:
		errors.append(message)


func _need_strings(item: Dictionary, label: String, keys: Array) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	for key: String in keys:
		var value: Variant = item.get(key, null)
		if typeof(value) == TYPE_STRING and str(value).strip_edges().is_empty():
			local.append("%s: '%s' is empty." % [label, key])
		elif typeof(value) != TYPE_STRING and typeof(value) != TYPE_ARRAY:
			local.append("%s: '%s' must be a string or array." % [label, key])
	return local


func _validate_ordering(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var tokens: Variant = item.get("tokens", null)
	var order: Variant = item.get("correct_order", null)
	if typeof(tokens) != TYPE_ARRAY or (tokens as Array).size() < 2:
		local.append("%s: 'tokens' must be an array with at least 2 entries." % label)
		return local
	if typeof(order) != TYPE_ARRAY or (order as Array).size() != (tokens as Array).size():
		local.append("%s: 'correct_order' must have the same length as 'tokens'." % label)
		return local
	# Every token must be used exactly once: prevents a "correct answer" that is not a
	# real permutation of the words the learner was given. Comparison is case-insensitive
	# because a sentence legitimately starts with a capitalised word.
	var pool: Dictionary = {}
	for token: Variant in tokens as Array:
		var key: String = str(token).to_lower().strip_edges()
		pool[key] = int(pool.get(key, 0)) + 1
	for entry: Variant in order as Array:
		var key: String = str(entry).to_lower().strip_edges()
		if not pool.has(key):
			local.append("%s: 'correct_order' references '%s' which is not in 'tokens'." % [label, str(entry)])
		else:
			pool[key] = int(pool[key]) - 1
	for key: String in pool:
		if int(pool[key]) != 0:
			local.append("%s: token '%s' is not used exactly once in 'correct_order'." % [label, key])
	return local


func _validate_sentence_challenge(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var prompt: String = str(item.get("prompt_sentence", "")).strip_edges()
	var missing: String = str(item.get("missing_token", "")).strip_edges()
	var answer: String = str(item.get("correct_answer", "")).strip_edges()
	var distractors: Variant = item.get("distractors", [])
	if prompt.is_empty():
		local.append("%s: 'prompt_sentence' is empty." % label)
	if missing.is_empty():
		local.append("%s: 'missing_token' is empty." % label)
	elif not prompt.is_empty() and not prompt.contains(missing):
		local.append("%s: 'missing_token' '%s' does not appear in 'prompt_sentence'." % [label, missing])
	if answer.is_empty():
		local.append("%s: 'correct_answer' is empty." % label)
	if typeof(distractors) != TYPE_ARRAY or (distractors as Array).is_empty():
		local.append("%s: 'distractors' must be a non-empty array." % label)
	elif not answer.is_empty():
		for distractor: Variant in distractors as Array:
			if str(distractor).to_lower() == answer.to_lower():
				local.append("%s: 'correct_answer' must not also appear in 'distractors'." % label)
	return local


func _validate_meaning(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var word: String = str(item.get("word", "")).strip_edges()
	var meaning: String = str(item.get("correct_meaning", "")).strip_edges()
	var distractors: Variant = item.get("distractors", [])
	if word.is_empty():
		local.append("%s: 'word' is empty." % label)
	if meaning.is_empty():
		local.append("%s: 'correct_meaning' is empty." % label)
	if typeof(distractors) != TYPE_ARRAY or (distractors as Array).is_empty():
		local.append("%s: 'distractors' must be a non-empty array." % label)
	elif not meaning.is_empty():
		for distractor: Variant in distractors as Array:
			if str(distractor).to_lower() == meaning.to_lower():
				local.append("%s: 'correct_meaning' must not also appear in 'distractors'." % label)
	return local


func _validate_word_hunt(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var sentence: String = str(item.get("sentence", "")).strip_edges()
	var target: String = str(item.get("target_word", "")).strip_edges()
	if sentence.is_empty():
		local.append("%s: 'sentence' is empty." % label)
	if target.is_empty():
		local.append("%s: 'target_word' is empty." % label)
	elif not sentence.is_empty() and not sentence.to_lower().contains(target.to_lower()):
		# The hunt must be solvable from the sentence actually shown.
		local.append("%s: 'target_word' '%s' does not occur in 'sentence'." % [label, target])
	return local


func _validate_odd_one_out(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var words: Variant = item.get("words", null)
	var odd: String = str(item.get("odd_word", "")).strip_edges()
	if typeof(words) != TYPE_ARRAY or (words as Array).size() < 4:
		local.append("%s: 'words' must be an array with at least 4 entries." % label)
		return local
	if odd.is_empty():
		local.append("%s: 'odd_word' is empty." % label)
		return local
	var found: bool = false
	for word: Variant in words as Array:
		if str(word).to_lower() == odd.to_lower():
			found = true
	if not found:
		local.append("%s: 'odd_word' '%s' is not present in 'words'." % [label, odd])
	return local


func _validate_cluster_sort(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var words: Variant = item.get("tokens", null)
	var clusters: Variant = item.get("clusters", null)
	if typeof(words) != TYPE_ARRAY or (words as Array).is_empty():
		local.append("%s: 'tokens' must be a non-empty array of words to sort." % label)
		return local
	if typeof(clusters) != TYPE_DICTIONARY or (clusters as Dictionary).is_empty():
		local.append("%s: 'clusters' must be a non-empty object mapping word -> cluster." % label)
		return local
	# Every word must have a cluster and every cluster key must be a listed word.
	for word: Variant in words as Array:
		if not (clusters as Dictionary).has(str(word)):
			local.append("%s: word '%s' has no cluster assignment." % [label, word])
	for key: Variant in clusters:
		var found: bool = false
		for word: Variant in words as Array:
			if str(word) == str(key):
				found = true
				break
		if not found:
			local.append("%s: cluster key '%s' is not one of 'tokens'." % [label, key])
	return local


## Mixed review items reuse whichever shape an earlier day used, so they must carry a
## prompt under either `prompt` or `prompt_sentence` plus an answer and some options.
func _validate_mixed_review(item: Dictionary, label: String) -> PackedStringArray:
	var local: PackedStringArray = PackedStringArray()
	var prompt: String = str(item.get("prompt", "")).strip_edges()
	var prompt_sentence: String = str(item.get("prompt_sentence", "")).strip_edges()
	if prompt.is_empty() and prompt_sentence.is_empty():
		local.append("%s: a mixed_review item needs 'prompt' or 'prompt_sentence'." % label)
	var distractors: Variant = item.get("distractors", [])
	if typeof(distractors) != TYPE_ARRAY or (distractors as Array).is_empty():
		local.append("%s: 'distractors' must be a non-empty array." % label)
	var has_answer: bool = not str(item.get("correct_answer", "")).strip_edges().is_empty()
	if not has_answer:
		has_answer = not str(item.get("target_word", "")).strip_edges().is_empty()
	if not has_answer:
		has_answer = not str(item.get("correct_meaning", "")).strip_edges().is_empty()
	if not has_answer:
		local.append("%s: a mixed_review item needs a correct answer field." % label)
	return local


func is_valid() -> bool:
	return loaded and errors.is_empty()


func item_count() -> int:
	return items.size()


## True when this location is deliberately waiting for replacement teaching content.
func is_awaiting_content() -> bool:
	return loaded and content_status == CONTENT_STATUS_AWAITING and items.is_empty()


func has_content() -> bool:
	return not items.is_empty()


func placeholder_count() -> int:
	var count: int = 0
	for item: Dictionary in items:
		if str(item.get("content_source", "")) == CONTENT_SOURCE_PLACEHOLDER:
			count += 1
	return count


## Every distinct mechanic used by this session, for the "sessions must not collapse
## into one template" test.
func kinds_used() -> PackedStringArray:
	var kinds: PackedStringArray = PackedStringArray()
	for item: Dictionary in items:
		var kind: String = str(item.get("kind", ""))
		if not kinds.has(kind):
			kinds.append(kind)
	return kinds


func items_of_kind(kind: String) -> Array[Dictionary]:
	var filtered: Array[Dictionary] = []
	for item: Dictionary in items:
		if str(item.get("kind", "")) == kind:
			filtered.append(item)
	return filtered


func contains_sight_words() -> bool:
	## Deliberate guard for the documented gap: the supplied pre-proposal never
	## enumerated a Grade 3 sight-word list, so none may appear in shipped content.
	for item: Dictionary in items:
		if str(item.get("kind", "")).contains("sight"):
			return true
		if str(item.get("source_document", "")).to_lower().contains("sight_word"):
			return true
	return false


func all_messages() -> PackedStringArray:
	var all: PackedStringArray = PackedStringArray()
	for message: String in errors:
		all.append("ERROR: " + message)
	for message: String in warnings:
		all.append("WARN:  " + message)
	return all
