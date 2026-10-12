class_name WordBankLoader
extends RefCounted
## Loads and validates word-bank JSON for WORD QUEST.
##
## Data layer only: no scene, gameplay, or presentation knowledge, and no
## dependency on any autoload. Every failure path returns a report carrying
## human-readable diagnostics instead of throwing or crashing.

const SUPPORTED_SCHEMA_VERSIONS: Array[int] = [1]


class WordBankReport extends RefCounted:
	var source_path: String = ""
	var loaded: bool = false
	var words: Array[VocabularyWord] = []
	var challenges: Array[SentenceChallenge] = []
	var errors: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()

	func is_valid() -> bool:
		return loaded and errors.is_empty()

	func word_count() -> int:
		return words.size()

	func challenge_count() -> int:
		return challenges.size()

	func find_word(normalized: String) -> VocabularyWord:
		var key: String = normalized.to_lower().strip_edges()
		for entry: VocabularyWord in words:
			if entry.normalized_key() == key:
				return entry
		return null

	func challenge_ids() -> PackedStringArray:
		var ids: PackedStringArray = PackedStringArray()
		for entry: SentenceChallenge in challenges:
			ids.append(entry.id)
		return ids

	func all_messages() -> PackedStringArray:
		var all: PackedStringArray = PackedStringArray()
		for message: String in errors:
			all.append("ERROR: " + message)
		for message: String in warnings:
			all.append("WARN:  " + message)
		return all


static func load_bank(path: String) -> WordBankReport:
	var report: WordBankReport = WordBankReport.new()
	report.source_path = path

	if not FileAccess.file_exists(path):
		report.errors.append("Word bank file not found: '%s'." % path)
		return report

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		report.errors.append("Cannot open '%s' for reading (error %d)." % [path, FileAccess.get_open_error()])
		return report
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed == null:
		report.errors.append("'%s' is not valid JSON; nothing was loaded." % path)
		return report
	if typeof(parsed) != TYPE_DICTIONARY:
		report.errors.append("'%s' must contain a JSON object at the top level, found %s." % [path, type_string(typeof(parsed))])
		return report

	var root: Dictionary = parsed
	var version: int = int(root.get("schema_version", -1))
	if not SUPPORTED_SCHEMA_VERSIONS.has(version):
		report.errors.append("Unsupported schema_version %d in '%s'. Expected one of %s." % [version, path, str(SUPPORTED_SCHEMA_VERSIONS)])
		return report

	_load_words(root, report)
	_load_challenges(root, report)

	if report.words.is_empty():
		report.errors.append("'%s' contains no usable word entries." % path)
	if report.challenges.is_empty():
		report.errors.append("'%s' contains no usable challenge entries; a word bank must ship at least one sentence challenge." % path)
	if report.errors.is_empty():
		report.loaded = true
	return report


static func _load_words(root: Dictionary, report: WordBankReport) -> void:
	var raw_words: Variant = root.get("words", null)
	if typeof(raw_words) != TYPE_ARRAY:
		report.errors.append("'words' must be an array, found %s." % type_string(typeof(raw_words)))
		return

	var seen: Dictionary = {}
	for index: int in (raw_words as Array).size():
		var entry: VocabularyWord = VocabularyWord.from_dictionary((raw_words as Array)[index], index, report.errors)
		if entry == null:
			continue
		var key: String = entry.normalized_key()
		if seen.has(key):
			report.errors.append("words[%d]: duplicate word '%s' (already defined as id '%s')." % [index, entry.word, seen[key]])
			continue
		seen[key] = entry.id
		report.words.append(entry)


static func _load_challenges(root: Dictionary, report: WordBankReport) -> void:
	var raw_challenges: Variant = root.get("challenges", [])
	if typeof(raw_challenges) != TYPE_ARRAY:
		report.errors.append("'challenges' must be an array, found %s." % type_string(typeof(raw_challenges)))
		return

	var seen: Dictionary = {}
	var prompt_origins: Dictionary = {}
	for index: int in (raw_challenges as Array).size():
		var entry: SentenceChallenge = SentenceChallenge.from_dictionary((raw_challenges as Array)[index], index, report.errors)
		if entry == null:
			continue
		if seen.has(entry.id):
			report.errors.append("challenges[%d]: duplicate challenge id '%s'." % [index, entry.id])
			continue
		seen[entry.id] = true

		var prompt_key: String = entry.prompt_sentence.strip_edges().to_lower()
		if prompt_origins.has(prompt_key):
			report.warnings.append("challenges[%d]: challenge '%s' repeats the prompt of '%s'. Both entries are kept because the duplication comes from the approved source; a teacher must decide whether to keep both." % [index, entry.id, prompt_origins[prompt_key]])
		else:
			prompt_origins[prompt_key] = entry.id
		report.challenges.append(entry)


static func discover_banks(directory_path: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return found
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and file_name.to_lower().ends_with(".json"):
			found.append(directory_path.path_join(file_name))
		file_name = directory.get_next()
	directory.list_dir_end()
	found.sort()
	return found