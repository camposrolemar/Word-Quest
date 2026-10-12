class_name VocabularyWord
extends Resource
## One vocabulary entry for WORD QUEST.
##
## Pure data object. It knows nothing about scenes, gameplay, or presentation.
## Populated only from validated curriculum data in res://data/words/.
##
## Provenance rule: `definition` and `example_sentence` are transcribed from the
## approved pre-proposal. `part_of_speech` and `difficulty_tier` are NOT stated
## in the source document and are therefore engineering classifications; see
## `data/words/*.json` -> `derived_fields`.

@export var id: String = ""
@export var word: String = ""
@export var part_of_speech: String = ""
@export var definition: String = ""
@export var example_sentence: String = ""
@export var difficulty_tier: int = 1
@export var competency_code: String = ""
@export var source_day: int = 0

const VALID_PARTS_OF_SPEECH: PackedStringArray = [
	"noun",
	"verb",
	"adjective",
	"adverb",
	"pronoun",
	"preposition",
	"conjunction",
	"interjection",
]

const MIN_TIER: int = 1
const MAX_TIER: int = 3


static func from_dictionary(raw: Variant, index: int, errors: PackedStringArray) -> VocabularyWord:
	var label: String = "words[%d]" % index
	var local: PackedStringArray = []

	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: expected an object, got %s." % [label, type_string(typeof(raw))])
		return null

	var data: Dictionary = raw
	var entry: VocabularyWord = VocabularyWord.new()
	entry.id = str(data.get("id", ""))
	entry.word = str(data.get("word", "")).strip_edges()
	entry.part_of_speech = str(data.get("part_of_speech", "")).strip_edges().to_lower()
	entry.definition = str(data.get("definition", "")).strip_edges()
	entry.example_sentence = str(data.get("example_sentence", "")).strip_edges()
	entry.difficulty_tier = int(data.get("difficulty_tier", 1))
	entry.competency_code = str(data.get("competency_code", "")).strip_edges()
	entry.source_day = int(data.get("source_day", 0))

	var name: String = entry.word if not entry.word.is_empty() else entry.id
	if name.is_empty():
		label = "words[%d]" % index
	else:
		label = "words[%d] ('%s')" % [index, name]

	if entry.id.is_empty():
		local.append("%s: 'id' is empty or missing." % label)
	if entry.word.is_empty():
		local.append("%s: 'word' is empty or missing." % label)
	if entry.definition.is_empty():
		local.append("%s: 'definition' is empty or missing." % label)
	if entry.example_sentence.is_empty():
		local.append("%s: 'example_sentence' is empty or missing." % label)
	if not VALID_PARTS_OF_SPEECH.has(entry.part_of_speech):
		local.append("%s: 'part_of_speech' '%s' is not an accepted value." % [label, entry.part_of_speech])
	if entry.difficulty_tier < MIN_TIER or entry.difficulty_tier > MAX_TIER:
		local.append("%s: 'difficulty_tier' %d is outside %d-%d." % [label, entry.difficulty_tier, MIN_TIER, MAX_TIER])

	if not local.is_empty():
		for message: String in local:
			errors.append(message)
		return null
	return entry


func is_valid() -> bool:
	return not id.is_empty() \
		and not word.is_empty() \
		and not definition.is_empty() \
		and not example_sentence.is_empty() \
		and VALID_PARTS_OF_SPEECH.has(part_of_speech) \
		and difficulty_tier >= MIN_TIER \
		and difficulty_tier <= MAX_TIER


func normalized_key() -> String:
	return word.to_lower().strip_edges()


func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"word": word,
		"part_of_speech": part_of_speech,
		"definition": definition,
		"example_sentence": example_sentence,
		"difficulty_tier": difficulty_tier,
		"competency_code": competency_code,
		"source_day": source_day,
	}