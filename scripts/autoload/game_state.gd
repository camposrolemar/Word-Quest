extends Node
## Player session state and long-term progression for WORD QUEST.
## Persists exclusively through SaveSystem. Reads nothing from AudioManager
## or SceneRouter, keeping the autoload dependency chain one-directional:
## GameState -> SaveSystem.
##
## Progression rules are NOT decided here. Every unlock / lock / completion question is
## answered by the authoritative `ProgressionService`, and this autoload only stores
## and serialises the result. That split is what stops the map and the session entry
## point from disagreeing about whether a location is open.

signal progress_loaded(from_disk: bool)
signal profile_changed
signal progression_changed
signal journey_completed

const MAX_HEARTS: int = 3
const BASE_EXPERIENCE_TO_NEXT_LEVEL: int = 200

var player_name: String = ""
var character_id: String = ""
var level: int = 1
var experience: int = 0
var experience_to_next_level: int = BASE_EXPERIENCE_TO_NEXT_LEVEL
var stars: int = 0
var hearts: int = MAX_HEARTS
var unlocked_locations: Array[String] = ["home"]
var completed_missions: Dictionary = {}
var competency_scores: Dictionary = {}
## location_id -> { completed, best_correct, best_total, best_stars, best_percent, attempts }
var session_results: Dictionary = {}
## Home Word Corner (Session 1) per-activity progress. Stored separately so the
## generic session_results record (which only keeps one best per location) is not
## overloaded and old saves still migrate cleanly.
var home_word_corner: Dictionary = {}
## Day 2-4 trail progress (Road, Church, Sari-Sari Store): per-location Daily Task record
## plus one record per LEARN/EXPLORE/SIMULATE/PLAY step. This is an additive key; a save
## written before it existed simply loads an empty dictionary, so no migration is needed.
var word_trail: Dictionary = {}

## Locations that carry a Daily Word Warm-Up, in journey order. Home's record lives in
## `home_word_corner["daily"]` (the original shape); the rest live in `word_trail`.
## Days 1-4 keep the original behaviour (the task opens as soon as the destination is
## unlocked). Days 5-8 use the stricter approved rule: the destination's own MAIN SESSION
## (LEARN-EXPLORE-SIMULATE-PLAY) must be completed first.
const DAILY_LOCATION_IDS: Array[String] = [
	"home", "road", "church", "sari_sari_store",
	"farm", "gymnasium", "libuacan_cold_spring", "school",
]
const DAILY_MAIN_GATED_IDS: Array[String] = [
	"gymnasium", "farm", "libuacan_cold_spring", "school",
]
var active_session_id: String = ""
var journey_complete: bool = false

var _progression: ProgressionService = null
## Guards the many internal mutations so one player action triggers one write.
var _save_suspended: int = 0


func _init() -> void:
	_progression = ProgressionService.new()


func _ready() -> void:
	if _progression == null or not _progression.is_ready():
		push_warning("[GameState] Location bank did not load; progression features are unavailable.")
	else:
		unlocked_locations = _progression.fresh_unlocked_ids()
	# Restore the player's saved progress exactly once, right here at startup. SaveSystem is
	# registered before GameState, so the file is available; load_progress() reads it through
	# the normal v1->v2 migration path, keeps every stored value when the payload is valid,
	# and falls back to these in-memory defaults only when the file is missing or unreadable.
	# Nothing on screen needs to (or should) load the save again after this.
	if SaveSystem.has_save():
		load_progress()


func progression() -> ProgressionService:
	return _progression


# --- profile -----------------------------------------------------------------

func has_profile() -> bool:
	return player_name != "" and character_id != ""


## Updates the in-memory profile only. Screens that confirm a user edit call
## `save_progress()` afterwards; tests and throwaway profiles must not write the real save.
func set_profile(name_text: String, character: String) -> bool:
	var clean_name: String = name_text.strip_edges()
	var clean_character: String = character.strip_edges()
	if clean_name.is_empty() or clean_character.is_empty():
		return false
	player_name = clean_name
	character_id = clean_character
	profile_changed.emit()
	progression_changed.emit()
	return true


# --- unlock / completion -----------------------------------------------------

func is_location_unlocked(location_id: String) -> bool:
	if _progression == null or not _progression.is_ready():
		return false
	# Authoritative answer, not the cached list: a stale cache can never open a door.
	return _progression.can_start_session(location_id, unlocked_locations)


func unlock_location(location_id: String) -> bool:
	if location_id.is_empty() or unlocked_locations.has(location_id):
		return false
	unlocked_locations.append(location_id)
	_progression_changed(true)
	return true


func is_mission_completed(mission_id: String) -> bool:
	if completed_missions.has(mission_id):
		return bool(completed_missions[mission_id])
	return bool(_result_for(mission_id).get("completed", false))


func set_mission_completed(mission_id: String, completed: bool) -> void:
	if completed_missions.get(mission_id, false) == completed:
		return
	completed_missions[mission_id] = completed
	_reconcile_unlocks()
	_progression_changed(true)


## Records one finished attempt and returns the merged result.
##
## Best values use max-style updates, so replaying can never lower a stored best, and
## the attempt counter moves exactly once per recorded attempt.
func record_attempt(location_id: String, correct: int, total: int) -> Dictionary:
	if location_id.is_empty():
		return {}
	var existing: Dictionary = _result_for(location_id)
	var merged: Dictionary = _progression.merge_attempt(existing, correct, total)
	session_results[location_id] = merged
	completed_missions[location_id] = bool(merged.get("completed", false))
	_reconcile_unlocks()
	_sync_derived_totals()
	_progression_changed(true)
	if _progression.is_journey_complete(_completed_ids()):
		if not journey_complete:
			journey_complete = true
			journey_completed.emit()
	return merged


func result_for(location_id: String) -> Dictionary:
	return _result_for(location_id).duplicate(true)


func best_correct(location_id: String) -> int:
	return int(_result_for(location_id).get("best_correct", 0))


func best_total(location_id: String) -> int:
	return int(_result_for(location_id).get("best_total", 0))


func best_stars(location_id: String) -> int:
	return int(_result_for(location_id).get("best_stars", 0))


func best_percent(location_id: String) -> int:
	return int(_result_for(location_id).get("best_percent", 0))


func attempts_for(location_id: String) -> int:
	return int(_result_for(location_id).get("attempts", 0))


func completed_count() -> int:
	return _completed_ids().size()


func location_count() -> int:
	return 0 if _progression == null else _progression.location_count()


## Overall journey progress: completed locations / total locations x 100, derived
## only from real completion records.
func overall_progress_percent() -> int:
	if _progression == null:
		return 0
	return _progression.overall_progress_percent(_completed_ids())


func current_mission_id() -> String:
	if _progression == null:
		return ""
	return _progression.current_mission_id(_completed_ids())


func is_journey_complete() -> bool:
	if _progression == null:
		return journey_complete
	return _progression.is_journey_complete(_completed_ids())


func competency_percent(competency_code: String) -> int:
	## Competency scores are real stored 0..1 values. Nothing is synthesised: an
	## unassessed competency reports 0 rather than a flattering number.
	var value: float = float(competency_scores.get(competency_code, 0.0))
	return int(round(clampf(value, 0.0, 1.0) * 100.0))


func record_competency(competency_code: String, ratio: float) -> void:
	if competency_code.is_empty():
		return
	var clamped: float = clampf(ratio, 0.0, 1.0)
	# Keep the best observed ratio so one weak replay cannot erase earlier evidence.
	var previous: float = float(competency_scores.get(competency_code, 0.0))
	competency_scores[competency_code] = maxf(previous, clamped)
	progression_changed.emit()


func add_stars(amount: int) -> void:
	if amount <= 0:
		return
	stars += amount
	progression_changed.emit()


func spend_experience(amount: int) -> bool:
	if amount <= 0 or experience < amount:
		return false
	experience -= amount
	while experience >= experience_to_next_level:
		experience -= experience_to_next_level
		level += 1
		experience_to_next_level += BASE_EXPERIENCE_TO_NEXT_LEVEL
	progression_changed.emit()
	return true


# --- serialisation -----------------------------------------------------------

func to_dictionary() -> Dictionary:
	return {
		"player_name": player_name,
		"character_id": character_id,
		"level": level,
		"experience": experience,
		"experience_to_next_level": experience_to_next_level,
		"stars": stars,
		"hearts": hearts,
		"unlocked_locations": Array(unlocked_locations),
		"completed_missions": completed_missions.duplicate(true),
		"competency_scores": competency_scores.duplicate(true),
		"session_results": session_results.duplicate(true),
		"home_word_corner": home_word_corner.duplicate(true),
		"word_trail": word_trail.duplicate(true),
		"active_session_id": active_session_id,
		"journey_complete": journey_complete,
	}


func apply_save(data: Dictionary) -> void:
	player_name = str(data.get("player_name", ""))
	character_id = str(data.get("character_id", ""))
	level = int(data.get("level", 1))
	experience = int(data.get("experience", 0))
	experience_to_next_level = int(data.get("experience_to_next_level", BASE_EXPERIENCE_TO_NEXT_LEVEL))
	stars = int(data.get("stars", 0))
	hearts = int(data.get("hearts", MAX_HEARTS))

	session_results.clear()
	var stored_results: Variant = data.get("session_results", {})
	if typeof(stored_results) == TYPE_DICTIONARY:
		for key: Variant in stored_results:
			var location_id: String = str(key)
			if location_id.is_empty():
				continue
			var entry: Variant = stored_results[key]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var record: Dictionary = entry
			session_results[location_id] = {
				"completed": bool(record.get("completed", false)),
				"best_correct": int(record.get("best_correct", 0)),
				"best_total": int(record.get("best_total", 0)),
				"best_stars": int(record.get("best_stars", 0)),
				"best_percent": int(record.get("best_percent", 0)),
				"attempts": int(record.get("attempts", 0)),
			}

	completed_missions.clear()
	var stored_missions: Variant = data.get("completed_missions", {})
	if typeof(stored_missions) == TYPE_DICTIONARY:
		for key: Variant in stored_missions:
			var mission_id: String = str(key)
			if mission_id.is_empty():
				continue
			var value: Variant = stored_missions[key]
			if typeof(value) == TYPE_DICTIONARY:
				completed_missions[mission_id] = bool((value as Dictionary).get("completed", false))
			else:
				completed_missions[mission_id] = bool(value)

	# Any completion recorded without a matching result record still counts.
	for location_id: String in completed_missions:
		if bool(completed_missions[location_id]) and not session_results.has(location_id):
			session_results[location_id] = {
				"completed": true,
				"best_correct": 0,
				"best_total": 0,
				"best_stars": 0,
				"best_percent": 0,
				"attempts": 0,
			}

	competency_scores.clear()
	var stored_scores: Variant = data.get("competency_scores", {})
	if typeof(stored_scores) == TYPE_DICTIONARY:
		for key: Variant in stored_scores:
			competency_scores[str(key)] = float(stored_scores[key])

	active_session_id = str(data.get("active_session_id", ""))

	home_word_corner.clear()
	var stored_home: Variant = data.get("home_word_corner", {})
	if typeof(stored_home) == TYPE_DICTIONARY:
		home_word_corner = (stored_home as Dictionary).duplicate(true)

	word_trail.clear()
	var stored_trail: Variant = data.get("word_trail", {})
	if typeof(stored_trail) == TYPE_DICTIONARY:
		word_trail = (stored_trail as Dictionary).duplicate(true)

	_reconcile_unlocks()
	journey_complete = is_journey_complete()
	profile_changed.emit()
	progression_changed.emit()


func save_progress() -> bool:
	if _save_suspended > 0:
		return true
	return SaveSystem.write_save(to_dictionary())


func load_progress() -> bool:
	if not SaveSystem.has_save():
		progress_loaded.emit(false)
		return false
	var payload: Dictionary = SaveSystem.read_save()
	if payload.is_empty():
		push_warning("[GameState] No readable save found; starting from a fresh profile.")
		progress_loaded.emit(false)
		reset_progress()
		return false
	apply_save(payload)
	progress_loaded.emit(true)
	return true


func reset_progress() -> void:
	player_name = ""
	character_id = ""
	level = 1
	experience = 0
	experience_to_next_level = BASE_EXPERIENCE_TO_NEXT_LEVEL
	stars = 0
	hearts = MAX_HEARTS
	completed_missions.clear()
	competency_scores.clear()
	session_results.clear()
	home_word_corner.clear()
	word_trail.clear()
	active_session_id = ""
	journey_complete = false
	unlocked_locations = []
	if _progression != null and _progression.is_ready():
		unlocked_locations = _progression.fresh_unlocked_ids()
	else:
		unlocked_locations = ["home"]
	profile_changed.emit()
	progression_changed.emit()


# --- Daily Tasks and Day 2-4 trail records -----------------------------------

## The saved Daily Task record for one destination, or {} when it has never been played.
## Home keeps its original `home_word_corner["daily"]` shape; Road, Church and Store use
## `word_trail[location]["daily"]`. Reading both here is what lets one Player Hub card
## describe every destination without duplicating the screens.
func daily_record(location_id: String) -> Dictionary:
	var daily: Variant = null
	if location_id == "home":
		daily = home_word_corner.get("daily", {})
	else:
		var entry: Variant = word_trail.get(location_id, {})
		if typeof(entry) == TYPE_DICTIONARY:
			daily = (entry as Dictionary).get("daily", {})
	if typeof(daily) != TYPE_DICTIONARY:
		return {}
	return (daily as Dictionary).duplicate(true)


func daily_completed(location_id: String) -> bool:
	return bool(daily_record(location_id).get("completed", false))


func daily_correct(location_id: String) -> int:
	return int(daily_record(location_id).get("correct", 0))


## Records a finished Daily Task. Keeps the best score so a replay can never lower it,
## and never touches the main-session completion record, so a warm-up cannot unlock a
## location on its own.
func record_daily(location_id: String, correct: int, total: int, missed: Array) -> Dictionary:
	if location_id.is_empty():
		return {}
	var existing: Dictionary = daily_record(location_id)
	var record: Dictionary = {
		"completed": true,
		"correct": maxi(int(existing.get("correct", 0)), correct),
		"total": maxi(int(existing.get("total", 0)), total),
		"attempts": int(existing.get("attempts", 0)) + 1,
		"missed": missed.duplicate(),
	}
	if location_id == "home":
		var home: Dictionary = home_word_corner.duplicate(true)
		home["daily"] = record
		home_word_corner = home
	else:
		var trail: Dictionary = word_trail.duplicate(true)
		var entry: Variant = trail.get(location_id, {})
		var per_location: Dictionary = entry.duplicate(true) if typeof(entry) == TYPE_DICTIONARY else {}
		per_location["daily"] = record
		trail[location_id] = per_location
		word_trail = trail
	progression_changed.emit()
	save_progress()
	return record


## The unlocked destinations that carry a Daily Task, in journey order.
## Days 5-8 additionally require that destination's own main session to be complete;
## Review Mode stays a pure access bypass and never satisfies this gate (it never writes
## completion records, so it can never mark a main session complete).
func available_daily_locations() -> Array[String]:
	var out: Array[String] = []
	for location_id: String in DAILY_LOCATION_IDS:
		if not is_location_unlocked(location_id):
			continue
		if daily_requires_main(location_id) and not word_trail_completed(location_id):
			continue
		out.append(location_id)
	if out.is_empty():
		out.append("home")
	return out


## True when the Daily Task at `location_id` additionally waits for that location's own
## main session to be finished. Days 1-4 keep the original unlock-only behaviour.
func daily_requires_main(location_id: String) -> bool:
	return DAILY_MAIN_GATED_IDS.has(location_id)


## The destination whose Daily Task the single Player Hub card should point at: the first
## available task that has not been completed. When all available tasks are complete it
## returns the most advanced one so its real completion state is what the card shows.
func next_daily_location() -> String:
	var available: Array[String] = available_daily_locations()
	for location_id: String in available:
		if not daily_completed(location_id):
			return location_id
	return available[available.size() - 1]


## One Day 2-4 step record, or {} when that step has never been finished.
func word_trail_step(location_id: String, step_id: String) -> Dictionary:
	var entry: Variant = word_trail.get(location_id, {})
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	var steps: Variant = (entry as Dictionary).get("steps", {})
	if typeof(steps) != TYPE_DICTIONARY:
		return {}
	var record: Variant = (steps as Dictionary).get(step_id, {})
	if typeof(record) != TYPE_DICTIONARY:
		return {}
	return (record as Dictionary).duplicate(true)


func word_trail_step_completed(location_id: String, step_id: String) -> bool:
	return bool(word_trail_step(location_id, step_id).get("completed", false))


## True once a Day 2-4 destination's PLAY step has been finished. This is the value that
## records main-activity completion; it is deliberately independent of the Daily Task.
func word_trail_completed(location_id: String) -> bool:
	return word_trail_step_completed(location_id, "step4")


## Records one finished Day 2-4 step. Step completion alone never calls record_attempt(),
## so finishing LEARN/EXPLORE/SIMULATE cannot unlock the next location.
func record_word_trail_step(
	location_id: String, step_id: String, correct: int, total: int, missed: Array
) -> Dictionary:
	if location_id.is_empty() or step_id.is_empty():
		return {}
	var existing: Dictionary = word_trail_step(location_id, step_id)
	var record: Dictionary = {
		"completed": true,
		"correct": maxi(int(existing.get("correct", 0)), correct),
		"total": total,
		"attempts": int(existing.get("attempts", 0)) + 1,
		"missed": missed.duplicate(),
	}
	var trail: Dictionary = word_trail.duplicate(true)
	var entry: Variant = trail.get(location_id, {})
	var per_location: Dictionary = entry.duplicate(true) if typeof(entry) == TYPE_DICTIONARY else {}
	var steps: Variant = per_location.get("steps", {})
	var step_map: Dictionary = steps.duplicate(true) if typeof(steps) == TYPE_DICTIONARY else {}
	step_map[step_id] = record
	per_location["steps"] = step_map
	trail[location_id] = per_location
	word_trail = trail
	progression_changed.emit()
	save_progress()
	return record


# --- internals ---------------------------------------------------------------

func _result_for(location_id: String) -> Dictionary:
	var entry: Variant = session_results.get(location_id, {})
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


func _completed_ids() -> Array[String]:
	var ids: Array[String] = []
	for location_id: String in session_results:
		if bool((session_results[location_id] as Dictionary).get("completed", false)):
			ids.append(location_id)
	return ids


## Recomputes the unlocked set from real completion records rather than trusting the
## stored list. This is what repairs a legacy `["church"]` default and what makes the
## unlock rule idempotent: it can only ever open the location after the highest
## completed one.
func _reconcile_unlocks() -> void:
	if _progression == null or not _progression.is_ready():
		return
	var derived: Array[String] = _progression.derive_unlocked_ids(_completed_ids())
	var changed: bool = derived.size() != unlocked_locations.size()
	if not changed:
		for index: int in derived.size():
			if derived[index] != unlocked_locations[index]:
				changed = true
				break
	if changed:
		unlocked_locations = derived


## Keeps the legacy total-star counter consistent with stored per-session results so a
## migrated v1 save cannot claim stars it never recorded.
func _sync_derived_totals() -> void:
	var earned: int = 0
	for location_id: String in session_results:
		earned += int((session_results[location_id] as Dictionary).get("best_stars", 0))
	stars = earned


## Single funnel for progression mutations: reconcile, then autosave exactly once.
func _progression_changed(autosave: bool = true) -> void:
	progression_changed.emit()
	if autosave:
		save_progress()


## Batch helper so a multi-step change writes once instead of once per field.
func begin_batch() -> void:
	_save_suspended += 1


func end_batch() -> void:
	_save_suspended = maxi(0, _save_suspended - 1)
	if _save_suspended == 0:
		save_progress()
