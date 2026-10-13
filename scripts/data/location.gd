class_name Location
extends Resource
## One playable location in the WORD QUEST village journey.
##
## Pure data object: no scene, gameplay, presentation, or autoload knowledge.
## Ordered progression is expressed by `day_index` (contiguous 1..8); `unlock_requires`
## names the location that must be completed first, and is empty only for the very
## first location (Home).

@export var id: String = ""
@export var day_index: int = 0
@export var display_name: String = ""
@export var activity_type: String = ""
@export var difficulty: String = ""
@export var unlock_requires: String = ""
@export var is_final: bool = false
@export var instruction: String = ""

## Eight approved activity mechanics, one per session. A location may not reuse a
## mechanic already claimed by another location, which is what stops every session
## collapsing into the same fill-in-the-blank question.
const VALID_ACTIVITY_TYPES: PackedStringArray = [
	"picture_match",
	"sequence",
	"sentence_challenge",
	"meaning_match",
	"word_hunt",
	"odd_one_out",
	"sentence_build",
	"mixed_review",
]

const VALID_DIFFICULTIES: PackedStringArray = ["easy", "medium", "hard", "final"]
const MIN_DAY_INDEX: int = 1
const MAX_DAY_INDEX: int = 8


static func from_dictionary(raw: Variant, index: int, errors: PackedStringArray) -> Location:
	var label: String = "locations[%d]" % index
	var local: PackedStringArray = []

	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: expected an object, got %s." % [label, type_string(typeof(raw))])
		return null

	var data: Dictionary = raw
	var entry: Location = Location.new()
	entry.id = str(data.get("id", "")).strip_edges()
	entry.day_index = int(data.get("day_index", 0))
	entry.display_name = str(data.get("display_name", "")).strip_edges()
	entry.activity_type = str(data.get("activity_type", "")).strip_edges()
	entry.difficulty = str(data.get("difficulty", "")).strip_edges()
	entry.unlock_requires = str(data.get("unlock_requires", "")).strip_edges()
	entry.is_final = bool(data.get("is_final", false))
	entry.instruction = str(data.get("instruction", "")).strip_edges()

	if entry.id.is_empty():
		local.append("%s: 'id' is empty or missing." % label)
	if entry.display_name.is_empty():
		local.append("%s: 'display_name' is empty or missing." % label)
	if entry.instruction.is_empty():
		local.append("%s: 'instruction' is empty or missing." % label)
	if not VALID_ACTIVITY_TYPES.has(entry.activity_type):
		local.append("%s: 'activity_type' '%s' is not one of %s." % [label, entry.activity_type, str(VALID_ACTIVITY_TYPES)])
	if not VALID_DIFFICULTIES.has(entry.difficulty):
		local.append("%s: 'difficulty' '%s' is not one of %s." % [label, entry.difficulty, str(VALID_DIFFICULTIES)])
	if entry.day_index < MIN_DAY_INDEX or entry.day_index > MAX_DAY_INDEX:
		local.append("%s: 'day_index' %d is outside %d-%d." % [label, entry.day_index, MIN_DAY_INDEX, MAX_DAY_INDEX])

	if not local.is_empty():
		for message: String in local:
			errors.append(message)
		return null
	return entry


func is_valid() -> bool:
	return not id.is_empty() \
			and not display_name.is_empty() \
			and not instruction.is_empty() \
			and VALID_ACTIVITY_TYPES.has(activity_type) \
			and VALID_DIFFICULTIES.has(difficulty) \
			and day_index >= MIN_DAY_INDEX \
			and day_index <= MAX_DAY_INDEX


## Home is the entry point: nothing is required before it.
func is_entry_point() -> bool:
	return unlock_requires.is_empty()


func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"day_index": day_index,
		"display_name": display_name,
		"activity_type": activity_type,
		"difficulty": difficulty,
		"unlock_requires": unlock_requires,
		"is_final": is_final,
		"instruction": instruction,
	}
