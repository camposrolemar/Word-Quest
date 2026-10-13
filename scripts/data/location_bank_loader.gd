class_name LocationBankLoader
extends RefCounted
## Loads and validates the ordered village location bank for WORD QUEST.
##
## Data layer only: no scene, gameplay, or presentation knowledge, and no dependency
## on any autoload. Every failure path returns a report carrying human-readable
## diagnostics instead of throwing or crashing.
##
## Beyond per-entry validation this loader enforces the cross-entry rules that make
## the journey a genuine ordered sequence rather than a loose list:
##   - exactly one location per day_index, contiguous 1..8;
##   - exactly one entry point (no unlock prerequisite) and it must be day 1;
##   - exactly one final location, which unlocks nothing;
##   - every `unlock_requires` names the immediately preceding day;
##   - no two locations share an activity mechanic.

const SUPPORTED_SCHEMA_VERSIONS: Array[int] = [1]
const EXPECTED_LOCATION_COUNT: int = 8


class LocationBankReport extends RefCounted:
	var source_path: String = ""
	var loaded: bool = false
	var locations: Array[Location] = []
	var errors: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()

	func is_valid() -> bool:
		return loaded and errors.is_empty()

	func ordered() -> Array[Location]:
		## Locations sorted by day_index, which is the authoritative play order.
		var copy: Array[Location] = locations.duplicate()
		copy.sort_custom(func(a: Location, b: Location) -> bool: return a.day_index < b.day_index)
		return copy

	func find_by_id(location_id: String) -> Location:
		for entry: Location in locations:
			if entry.id == location_id:
				return entry
		return null

	func ids_in_order() -> PackedStringArray:
		var ids: PackedStringArray = PackedStringArray()
		for entry: Location in ordered():
			ids.append(entry.id)
		return ids

	func all_messages() -> PackedStringArray:
		var all: PackedStringArray = PackedStringArray()
		for message: String in errors:
			all.append("ERROR: " + message)
		for message: String in warnings:
			all.append("WARN:  " + message)
		return all


static func load_bank(path: String) -> LocationBankReport:
	var report: LocationBankReport = LocationBankReport.new()
	report.source_path = path

	if not FileAccess.file_exists(path):
		report.errors.append("Location bank file not found: '%s'." % path)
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

	_load_locations(root, report)
	if report.errors.is_empty():
		_check_ordered_sequence(report)
	if report.errors.is_empty():
		report.loaded = true
	return report


static func _load_locations(root: Dictionary, report: LocationBankReport) -> void:
	var raw_locations: Variant = root.get("locations", null)
	if typeof(raw_locations) != TYPE_ARRAY:
		report.errors.append("'locations' must be an array, found %s." % type_string(typeof(raw_locations)))
		return

	var seen: Dictionary = {}
	for index: int in (raw_locations as Array).size():
		var entry: Location = Location.from_dictionary((raw_locations as Array)[index], index, report.errors)
		if entry == null:
			continue
		if seen.has(entry.id):
			report.errors.append("locations[%d]: duplicate location id '%s' (already used at index %s)." % [index, entry.id, seen[entry.id]])
			continue
		seen[entry.id] = index
		report.locations.append(entry)


static func _check_ordered_sequence(report: LocationBankReport) -> void:
	## Cross-entry rules. These are the ones that keep the eight sessions an honest
	## sequence: contiguous days, a single entry point at day 1, a single final
	## destination, a linear prerequisite chain, and eight distinct mechanics.
	if report.locations.size() != EXPECTED_LOCATION_COUNT:
		report.errors.append("Expected exactly %d locations, found %d." % [EXPECTED_LOCATION_COUNT, report.locations.size()])

	var ordered: Array[Location] = report.ordered()
	var by_day: Dictionary = {}
	for entry: Location in ordered:
		if by_day.has(entry.day_index):
			report.errors.append("day_index %d is claimed by both '%s' and '%s'." % [entry.day_index, by_day[entry.day_index], entry.id])
		by_day[entry.day_index] = entry.id

	for day: int in range(Location.MIN_DAY_INDEX, Location.MAX_DAY_INDEX + 1):
		if not by_day.has(day):
			report.errors.append("No location is assigned day_index %d; days must be contiguous 1-%d." % [day, Location.MAX_DAY_INDEX])

	var entry_points: Array[Location] = []
	var finals: Array[Location] = []
	for entry: Location in ordered:
		if entry.is_entry_point():
			entry_points.append(entry)
		if entry.is_final:
			finals.append(entry)

	if entry_points.size() != 1:
		report.errors.append("Expected exactly 1 entry point (empty 'unlock_requires'), found %d." % entry_points.size())
	elif entry_points[0].day_index != Location.MIN_DAY_INDEX:
		report.errors.append("Entry point '%s' must be day %d, found day %d." % [entry_points[0].id, Location.MIN_DAY_INDEX, entry_points[0].day_index])

	if finals.size() != 1:
		report.errors.append("Expected exactly 1 final location ('is_final': true), found %d." % finals.size())
	elif finals[0].day_index != Location.MAX_DAY_INDEX:
		report.errors.append("Final location '%s' must be day %d, found day %d." % [finals[0].id, Location.MAX_DAY_INDEX, finals[0].day_index])

	var activity_seen: Dictionary = {}
	for entry: Location in ordered:
		if activity_seen.has(entry.activity_type):
			report.errors.append("Activity type '%s' is claimed by both '%s' and '%s'; every session needs a distinct mechanic." % [entry.activity_type, activity_seen[entry.activity_type], entry.id])
		else:
			activity_seen[entry.activity_type] = entry.id

	for entry: Location in ordered:
		if entry.is_entry_point():
			continue
		var expected_prereq: String = ""
		for other: Location in ordered:
			if other.day_index == entry.day_index - 1:
				expected_prereq = other.id
				break
		if entry.unlock_requires != expected_prereq:
			report.errors.append("Location '%s' (day %d) must require '%s', found '%s'." % [entry.id, entry.day_index, expected_prereq, entry.unlock_requires])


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
