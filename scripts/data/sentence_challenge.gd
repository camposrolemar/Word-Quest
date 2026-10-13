class_name SentenceChallenge
extends Resource
## One sentence-completion task for WORD QUEST.
##
## Pure data object with no scene, gameplay, or presentation knowledge. The
## missing word is represented as a blank token inside `prompt_sentence`; this
## class never rewrites the sentence, it only stores and checks the pieces.
##
## Provenance: prompts, correct answers, and distractors are transcribed from the
## approved pre-proposal. `type` and `difficulty_tier` are engineering values.

@export var id: String = ""
@export var type: String = "fill_in_the_blank"
@export var prompt_sentence: String = ""
@export var missing_token: String = ""
@export var correct_answer: String = ""
@export var distractors: PackedStringArray = PackedStringArray()
@export var learning_objective: String = ""
@export var competency_code: String = ""
@export var difficulty_tier: int = 1
@export var source_day: int = 0

## Which village location this challenge belongs to. Optional on purpose: existing
## schema_version 1 banks ship without it, so the loader must keep accepting them.
## Once Phase 5 assigns sessions it becomes required for playable content.
@export var location_id: String = ""

## Provenance. `content_source` records where the wording came from and
## `review_status` records whether a teacher has signed it off. Placeholder copy must
## never carry REVIEW_VERIFIED.
@export var content_source: String = CONTENT_SOURCE_PREPROPOSAL
@export var review_status: String = REVIEW_VERIFIED
@export var source_activity: String = ""

const CONTENT_SOURCE_PREPROPOSAL: String = "preproposal"
const CONTENT_SOURCE_PLACEHOLDER: String = "placeholder"
const VALID_CONTENT_SOURCES: PackedStringArray = [CONTENT_SOURCE_PREPROPOSAL, CONTENT_SOURCE_PLACEHOLDER]
const REVIEW_VERIFIED: String = "verified"
const REVIEW_NEEDED: String = "needs_teacher_review"
const VALID_REVIEW_STATUSES: PackedStringArray = [REVIEW_VERIFIED, REVIEW_NEEDED]

## `arrange_words` is deliberately NOT listed here. The source lesson (Day 4)
## includes token-arrangement sets, but those need a token-set challenge shape
## rather than a single missing word. Supporting them honestly requires a
## separate model and is deferred; declaring the type now would imply a
## capability this class does not have.

const VALID_TYPES: PackedStringArray = [
	"fill_in_the_blank",
	"choose_correct_word",
]

const BLANK_TOKEN: String = "______"
const MIN_DISTRACTORS: int = 1
const MIN_TIER: int = 1
const MAX_TIER: int = 3


static func from_dictionary(raw: Variant, index: int, errors: PackedStringArray) -> SentenceChallenge:
	var label: String = "challenges[%d]" % index
	var local: PackedStringArray = []

	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: expected an object, got %s." % [label, type_string(typeof(raw))])
		return null

	var data: Dictionary = raw
	var entry: SentenceChallenge = SentenceChallenge.new()
	entry.id = str(data.get("id", ""))
	entry.type = str(data.get("type", "")).strip_edges().to_lower()
	entry.prompt_sentence = str(data.get("prompt_sentence", "")).strip_edges()
	entry.missing_token = str(data.get("missing_token", "")).strip_edges()
	entry.correct_answer = str(data.get("correct_answer", "")).strip_edges()
	entry.learning_objective = str(data.get("learning_objective", "")).strip_edges()
	entry.competency_code = str(data.get("competency_code", "")).strip_edges()
	entry.difficulty_tier = int(data.get("difficulty_tier", 1))
	entry.source_day = int(data.get("source_day", 0))
	entry.location_id = str(data.get("location_id", "")).strip_edges()
	entry.content_source = str(data.get("content_source", CONTENT_SOURCE_PREPROPOSAL)).strip_edges()
	entry.review_status = str(data.get("review_status", REVIEW_VERIFIED)).strip_edges()
	entry.source_activity = str(data.get("source_activity", "")).strip_edges()

	if not VALID_CONTENT_SOURCES.has(entry.content_source):
		local.append("%s: 'content_source' must be one of %s, found '%s'." % [label, str(VALID_CONTENT_SOURCES), entry.content_source])
	if not VALID_REVIEW_STATUSES.has(entry.review_status):
		local.append("%s: 'review_status' must be one of %s, found '%s'." % [label, str(VALID_REVIEW_STATUSES), entry.review_status])
	if entry.content_source == CONTENT_SOURCE_PLACEHOLDER and entry.review_status == REVIEW_VERIFIED:
		local.append("%s: placeholder content cannot be marked '%s'." % [label, REVIEW_VERIFIED])

	var raw_distractors: Variant = data.get("distractors", [])
	if typeof(raw_distractors) != TYPE_ARRAY:
		local.append("%s: 'distractors' must be an array, got %s." % [label, type_string(typeof(raw_distractors))])
	else:
		var seen: PackedStringArray = PackedStringArray()
		for position: int in (raw_distractors as Array).size():
			var value: String = str((raw_distractors as Array)[position]).strip_edges()
			if value.is_empty():
				local.append("%s: 'distractors[%d]' is empty." % [label, position])
				continue
			var key: String = value.to_lower()
			if seen.has(key):
				local.append("%s: duplicate distractor '%s'." % [label, value])
				continue
			seen.append(key)
			entry.distractors.append(value)

	if entry.id.is_empty():
		local.append("%s: 'id' is empty or missing." % label)
	if not VALID_TYPES.has(entry.type):
		local.append("%s: 'type' '%s' is not an accepted value." % [label, entry.type])
	if entry.prompt_sentence.is_empty():
		local.append("%s: 'prompt_sentence' is empty or missing." % label)
	if entry.missing_token.is_empty():
		local.append("%s: 'missing_token' is empty or missing." % label)
	if entry.correct_answer.is_empty():
		local.append("%s: 'correct_answer' is empty or missing." % label)
	if entry.learning_objective.is_empty():
		local.append("%s: 'learning_objective' is empty or missing." % label)
	if entry.distractors.size() < MIN_DISTRACTORS:
		local.append("%s: needs at least %d distractor option(s), found %d." % [label, MIN_DISTRACTORS, entry.distractors.size()])
	if not entry.correct_answer.is_empty():
		var answer_key: String = entry.correct_answer.to_lower()
		for distractor: String in entry.distractors:
			if distractor.to_lower() == answer_key:
				local.append("%s: correct_answer '%s' must not also appear in 'distractors'." % [label, entry.correct_answer])
				break
	if not entry.missing_token.is_empty() and not entry.prompt_sentence.is_empty():
		if not entry.prompt_sentence.contains(entry.missing_token):
			local.append("%s: 'missing_token' '%s' does not appear inside 'prompt_sentence'." % [label, entry.missing_token])
	if entry.difficulty_tier < MIN_TIER or entry.difficulty_tier > MAX_TIER:
		local.append("%s: 'difficulty_tier' %d is outside %d-%d." % [label, entry.difficulty_tier, MIN_TIER, MAX_TIER])

	if not local.is_empty():
		for message: String in local:
			errors.append(message)
		return null
	return entry


func is_valid() -> bool:
	if id.is_empty() or prompt_sentence.is_empty() or correct_answer.is_empty():
		return false
	if not VALID_TYPES.has(type):
		return false
	if distractors.size() < MIN_DISTRACTORS:
		return false
	for distractor: String in distractors:
		if distractor.is_empty() or distractor.to_lower() == correct_answer.to_lower():
			return false
	return prompt_sentence.contains(missing_token)


func option_count() -> int:
	return distractors.size() + 1


## OPTION ORDERING CONTRACT
##
## The presentation layer MUST shuffle or arrange options before displaying
## them. Never render `base_option_order()` directly: by construction the
## correct answer is always element 0, so displaying it unmodified leaks the
## answer to any learner who notices.
##
## To build a display order:
##   1. Take `base_option_order()` (or read `correct_answer` / `distractors`).
##   2. Shuffle in the presentation layer using a session-scoped RNG, so the
##      answer position varies per attempt.
##   3. Use `option_index_of()` to confirm where the answer ended up, e.g. to
##      highlight it after a wrong tap.
##
## No randomness lives in this class on purpose: the data model stays pure and
## deterministic so content can be validated and diffed in tests.
func base_option_order() -> PackedStringArray:
	var all: PackedStringArray = PackedStringArray()
	all.append(correct_answer)
	for distractor: String in distractors:
		all.append(distractor)
	return all


## Safe accessor for the stable base order. Out-of-range returns "".
func option_at(index: int) -> String:
	if index < 0 or index >= option_count():
		return ""
	return base_option_order()[index]


## Position of `candidate` within the base order, or -1 if it is not an option.
## Case-insensitive so it still resolves after the learner retypes a word.
func option_index_of(candidate: String) -> int:
	var key: String = candidate.to_lower().strip_edges()
	for index: int in base_option_order().size():
		if base_option_order()[index].to_lower().strip_edges() == key:
			return index
	return -1


func solved_sentence() -> String:
	return prompt_sentence.replace(missing_token, correct_answer)


func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"type": type,
		"prompt_sentence": prompt_sentence,
		"missing_token": missing_token,
		"correct_answer": correct_answer,
		"distractors": Array(distractors),
		"learning_objective": learning_objective,
		"competency_code": competency_code,
		"difficulty_tier": difficulty_tier,
		"source_day": source_day,
		"location_id": location_id,
		"content_source": content_source,
		"review_status": review_status,
		"source_activity": source_activity,
	}