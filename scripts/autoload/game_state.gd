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
## True only after the registration screen saved a valid name and character
## successfully. A save written before this key existed counts as completed when
## it already carries a usable profile (see `apply_save`), so returning players
## are never sent through registration again.
var profile_completed: bool = false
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
## Where the learner was standing in the production village when the game last closed.
##
## Written only by `VillageWorld` from the live `Player3D`, and read only by that world when
## it builds. Nothing in this layer decides what a legal spot in the world is: bounds belong
## to the world that has them, while this layer only rejects transforms no body could have.
## `player_world_id` keeps a position saved in one world from being applied in another, and
## `has_saved_position` is what makes a first-time player fall back to the default spawn.
var player_position: Vector3 = Vector3.ZERO
var player_rotation_y: float = 0.0
var player_world_id: String = ""
var has_saved_position: bool = false

## Anything beyond this magnitude cannot be a transform this game produced (the village is
## roughly 400 m across), so it is treated as corrupt data rather than restored.
const MAX_TRANSFORM_EXTENT: float = 10000.0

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


## The registration gate: a profile is only "done" when registration actually
## completed (the explicit flag) and the profile it guards is still usable.
func has_completed_profile() -> bool:
	return profile_completed and has_profile()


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


## The one registration write path: applies the profile, marks registration
## complete and persists it. Nothing is kept when the write fails, so a failed
## save can never look like a finished registration.
func complete_profile(name_text: String, character: String) -> bool:
	var previous_name: String = player_name
	var previous_character: String = character_id
	var previous_completed: bool = profile_completed
	if not set_profile(name_text, character):
		return false
	profile_completed = true
	if save_progress():
		return true
	player_name = previous_name
	character_id = previous_character
	profile_completed = previous_completed
	profile_changed.emit()
	progression_changed.emit()
	return false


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
		"profile_completed": profile_completed,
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
		"player_transform": _player_transform_dictionary(),
		"active_session_id": active_session_id,
		"journey_complete": journey_complete,
	}


## Saved as three plain numbers plus a facing angle: JSON has no vector type, and a numeric
## array survives a round trip exactly where a stringified Vector3 would not. The object is
## additive -- a save written before it existed simply loads with no resume point.
func _player_transform_dictionary() -> Dictionary:
	return {
		"has_saved_position": has_saved_position,
		"world_id": player_world_id,
		"position": [player_position.x, player_position.y, player_position.z],
		"rotation_y": player_rotation_y,
	}


func apply_save(data: Dictionary) -> void:
	player_name = str(data.get("player_name", ""))
	character_id = str(data.get("character_id", ""))
	# Legacy v2 saves predate the explicit flag: a usable profile counts as
	# completed, an incomplete one never does. An explicitly stored false is
	# respected as-is.
	var legacy_complete: bool = not player_name.strip_edges().is_empty() \
		and not character_id.strip_edges().is_empty()
	profile_completed = bool(data.get("profile_completed", legacy_complete))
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

	_apply_player_transform(data.get("player_transform", {}))
	_backfill_activity_records()

	_reconcile_unlocks()
	journey_complete = is_journey_complete()
	profile_changed.emit()
	progression_changed.emit()


func save_progress() -> bool:
	if _save_suspended > 0:
		return true
	return SaveSystem.write_save(to_dictionary())


## Background variant of `save_progress()`: the payload snapshot and serialization happen
## here on the main thread; only the disk write moves to SaveSystem's worker. Returns
## true when the write was QUEUED (see `SaveSystem.write_save_async` for the durability
## contract). For non-critical, repeatable progress only -- the village's moving
## position checkpoint. Anything a learner would notice losing (activity completion,
## progression, profile) keeps the synchronous `save_progress()`.
func save_progress_async() -> bool:
	if _save_suspended > 0:
		return true
	return SaveSystem.write_save_async(to_dictionary())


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
	profile_completed = false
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
	# A reset is the one flow allowed to drop the resume point, so a new game really does
	# start at the village spawn instead of wherever the previous learner stopped.
	clear_player_position()
	active_session_id = ""
	journey_complete = false
	unlocked_locations = []
	if _progression != null and _progression.is_ready():
		unlocked_locations = _progression.fresh_unlocked_ids()
	else:
		unlocked_locations = ["home"]
	profile_changed.emit()
	progression_changed.emit()


# --- player position ---------------------------------------------------------

## Records where the learner is standing, and writes it through the same single save path as
## every other piece of progression.
##
## This is the only method that writes a position, so the file can never hold a transform
## from two competing writers. A transform that cannot be real (NaN, infinity, an absurd
## magnitude, a missing world id) is rejected *without* touching the stored one, so corrupt
## input can never erase a good resume point. Bounds inside a world are not checked here:
## only the world knows them, and it validates before calling.
func save_player_position(position: Vector3, rotation_y: float, world_id: String,
		defer_disk_write: bool = false) -> bool:
	var clean_world: String = world_id.strip_edges()
	if clean_world.is_empty() or not is_valid_player_position(position, rotation_y):
		push_warning("[GameState] Rejected an invalid player position; keeping the previous one.")
		return false
	player_position = position
	player_rotation_y = wrapf(rotation_y, -PI, PI)
	player_world_id = clean_world
	has_saved_position = true
	# `defer_disk_write` is the moving checkpoint's path: the in-memory resume point is
	# updated above either way, and the disk flush lands on SaveSystem's worker instead
	# of hitching the frame the learner is walking on. Stop/exit/pause callers keep the
	# default synchronous write.
	return save_progress_async() if defer_disk_write else save_progress()


## True when `position` and `rotation_y` are numbers a body could actually occupy. Only
## non-finite values and magnitudes no world in this game produces are rejected.
static func is_valid_player_position(position: Vector3, rotation_y: float) -> bool:
	if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		return false
	if not is_finite(rotation_y):
		return false
	return (
		absf(position.x) <= MAX_TRANSFORM_EXTENT
		and absf(position.y) <= MAX_TRANSFORM_EXTENT
		and absf(position.z) <= MAX_TRANSFORM_EXTENT
	)


## The stored transform for `world_id`, or {} when there is none, when it was saved in a
## different world, or when it is not a usable transform. Callers treat {} as "use the
## default spawn", which is what keeps a first-time or corrupted player in a safe place.
func saved_player_position(world_id: String) -> Dictionary:
	if not has_saved_position or player_world_id != world_id:
		return {}
	if not is_valid_player_position(player_position, player_rotation_y):
		return {}
	return {"position": player_position, "rotation_y": player_rotation_y}


## Drops the resume point. Only a real new-game/reset may do this: leaving the village,
## opening an overlay or reselecting the same character must never call it.
func clear_player_position() -> void:
	player_position = Vector3.ZERO
	player_rotation_y = 0.0
	player_world_id = ""
	has_saved_position = false


## Reads the stored transform back out of a save payload. Anything missing, malformed or
## out of range leaves the resume point cleared, which is the same state as a fresh profile
## and therefore falls back to the spawn instead of raising.
func _apply_player_transform(stored: Variant) -> void:
	clear_player_position()
	if typeof(stored) != TYPE_DICTIONARY:
		return
	var data: Dictionary = stored
	if not bool(data.get("has_saved_position", false)):
		return
	var world_id: String = str(data.get("world_id", "")).strip_edges()
	if world_id.is_empty():
		return
	var rotation_value: Variant = data.get("rotation_y", 0.0)
	if typeof(rotation_value) != TYPE_FLOAT and typeof(rotation_value) != TYPE_INT:
		return
	var raw: Variant = data.get("position", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	var coords: Array = raw
	if coords.size() != 3:
		return
	for value: Variant in coords:
		if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
			return
	var position: Vector3 = Vector3(
		float(coords[0]), float(coords[1]), float(coords[2])
	)
	var rotation_y: float = float(rotation_value)
	if not is_valid_player_position(position, rotation_y):
		push_warning("[GameState] Ignoring a corrupt saved player position.")
		return
	player_position = position
	player_rotation_y = wrapf(rotation_y, -PI, PI)
	player_world_id = world_id
	has_saved_position = true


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
##
## `details` carries optional learning data (first-attempt results, per-item attempts,
## word recognition, readiness). It is merged into the same dictionary, so it rides the
## existing save with no schema change: old saves simply lack the keys and every reader
## uses defaults. The five core fields are written AFTER the merge, so details can never
## overwrite them.
func record_daily(location_id: String, correct: int, total: int, missed: Array,
		details: Dictionary = {}) -> Dictionary:
	if location_id.is_empty():
		return {}
	var existing: Dictionary = daily_record(location_id)
	var record: Dictionary = details.duplicate(true)
	record["completed"] = true
	record["correct"] = maxi(int(existing.get("correct", 0)), correct)
	record["total"] = maxi(int(existing.get("total", 0)), total)
	record["attempts"] = int(existing.get("attempts", 0)) + 1
	record["missed"] = missed.duplicate()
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


## Activity ids an older build wrote to an additive one-off key instead of the canonical
## `word_trail[location]["steps"][activity_id]` record every reader uses. Value is
## `[location_id, activity_id]`.
##
## Those screens stored a real, fully-scored result -- it was simply saved where no hub,
## progress view or Daily Task gate looks, so a finished activity read as "not started" and
## the learner was asked to do it again. Nothing is invented by the backfill: it copies the
## stored score and totals that the old key already holds.
const LEGACY_STEP_KEYS: Dictionary = {
	"road_activity1_learn": ["road", "step1"],
	"road_activity2_explore": ["road", "step2"],
	"road_activity3_simulate": ["road", "step3"],
	"road_activity4_play": ["road", "step4"],
}


## Repairs saves written before every activity shared one completion shape. Runs on load,
## never on save, and only fills a canonical record that is missing: a real canonical score
## is always kept, so this can never lower a stored best or duplicate a reward.
func _backfill_activity_records() -> void:
	_backfill_word_trail_steps()


func _backfill_word_trail_steps() -> void:
	if word_trail.is_empty():
		return
	var trail: Dictionary = word_trail.duplicate(true)
	var changed: bool = false
	for legacy_key: String in LEGACY_STEP_KEYS:
		var stored: Variant = trail.get(legacy_key, {})
		if typeof(stored) != TYPE_DICTIONARY:
			continue
		var legacy: Dictionary = stored
		if not bool(legacy.get("completed", false)):
			continue
		var ids: Array = LEGACY_STEP_KEYS[legacy_key]
		var record: Dictionary = {
			"completed": true,
			"correct": _safe_int(legacy.get("score", legacy.get("correct", 0)), 0),
			"total": _safe_int(legacy.get("total", 0), 0),
			"attempts": maxi(_safe_int(legacy.get("attempts", 0), 1), 1),
			"missed": _string_array(legacy.get("missed", [])),
		}
		if _fill_missing_step_record(trail, str(ids[0]), str(ids[1]), record):
			changed = true
	if changed:
		word_trail = trail


## Adds `record` at `trail[location]["steps"][step_id]` unless a completed record is already
## there. Returns true when the trail was changed.
func _fill_missing_step_record(
	trail: Dictionary, location_id: String, step_id: String, record: Dictionary
) -> bool:
	var existing_entry: Variant = trail.get(location_id, {})
	var per_location: Dictionary = (
		existing_entry.duplicate(true) if typeof(existing_entry) == TYPE_DICTIONARY else {}
	)
	var existing_steps: Variant = per_location.get("steps", {})
	var steps: Dictionary = (
		existing_steps.duplicate(true) if typeof(existing_steps) == TYPE_DICTIONARY else {}
	)
	var current: Variant = steps.get(step_id, {})
	if typeof(current) == TYPE_DICTIONARY and bool((current as Dictionary).get("completed", false)):
		return false
	steps[step_id] = record
	per_location["steps"] = steps
	trail[location_id] = per_location
	return true


static func _string_array(value: Variant) -> Array:
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for entry: Variant in value:
		out.append(str(entry))
	return out


## Safe integer conversion for legacy/canonical save values. Accepts ints, floats,
## bools and numeric strings; returns `default` for null, empty/malformed strings,
## and unexpected container/object Variants so a bad field never crashes load.
static func _safe_int(value: Variant, default: int = 0) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			var f: float = float(value)
			if is_nan(f) or is_inf(f):
				return default
			return int(f)
		TYPE_BOOL:
			return 1 if bool(value) else 0
		TYPE_STRING:
			var s: String = str(value).strip_edges()
			if s.is_empty() or not s.is_valid_float():
				return default
			return int(float(s))
		_:
			return default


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
		"correct": maxi(_safe_int(existing.get("correct", 0), 0), correct),
		"total": total,
		"attempts": _safe_int(existing.get("attempts", 0), 0) + 1,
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
