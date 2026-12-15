class_name ProgressionService
extends RefCounted
## Single authoritative source of WORD QUEST progression rules.
##
## The world map and the session entry point both consult this service, so a locked
## location cannot be reached by tapping the map, launching a session scene directly,
## or manipulating navigation. It is deliberately a pure `RefCounted` with no scene and
## no autoload knowledge, so every rule here is headlessly testable.

const LOCATIONS_PATH: String = "res://data/locations/locations.json"

## Why a session cannot be started. Returned by `evaluate_access()` so the UI can
## explain the block in child-friendly words instead of silently doing nothing.
enum Access {
	ALLOWED,
	LOCKED,
	UNKNOWN_LOCATION,
	BANK_INVALID,
}

const ACCESS_MESSAGES: Dictionary = {
	Access.LOCKED: "Finish the previous session first, then this place will open!",
	Access.UNKNOWN_LOCATION: "That place is not part of our village journey.",
	Access.BANK_INVALID: "The village map could not be loaded. Please restart the game.",
}


var _bank: LocationBankLoader.LocationBankReport = null
var _ordered: Array[Location] = []


func _init() -> void:
	reload()


func reload() -> bool:
	_bank = LocationBankLoader.load_bank(LOCATIONS_PATH)
	_ordered = _bank.ordered() if _bank.is_valid() else []
	return _bank.is_valid()


func is_ready() -> bool:
	return _bank != null and _bank.is_valid()


func bank_errors() -> PackedStringArray:
	if _bank == null:
		var empty: PackedStringArray = PackedStringArray(["Location bank was never loaded."])
		return empty
	return _bank.errors


func all_locations() -> Array[Location]:
	return _ordered.duplicate()


func location_count() -> int:
	return _ordered.size()


func ordered_locations() -> Array[Location]:
	return _ordered.duplicate()


func ids_in_order() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for entry: Location in _ordered:
		ids.append(entry.id)
	return ids


func find(location_id: String) -> Location:
	for entry: Location in _ordered:
		if entry.id == location_id:
			return entry
	return null


func index_of(location_id: String) -> int:
	for position: int in _ordered.size():
		if _ordered[position].id == location_id:
			return position
	return -1


func first_location_id() -> String:
	return _ordered[0].id if not _ordered.is_empty() else ""


func final_location_id() -> String:
	return _ordered[_ordered.size() - 1].id if not _ordered.is_empty() else ""


func next_after(location_id: String) -> String:
	var position: int = index_of(location_id)
	if position < 0 or position >= _ordered.size() - 1:
		return ""
	return _ordered[position + 1].id


func is_first(location_id: String) -> bool:
	return not _ordered.is_empty() and _ordered[0].id == location_id


func is_final_location(location_id: String) -> bool:
	var entry: Location = find(location_id)
	return entry != null and entry.is_final


## Locations a brand-new player owns: the entry point and nothing else.
func fresh_unlocked_ids() -> Array[String]:
	var unlocked: Array[String] = []
	if not _ordered.is_empty():
		unlocked.append(_ordered[0].id)
	return unlocked


## Rebuilds the unlocked set from completed locations only.
##
## This is derived rather than incremented, so replaying a session, loading a stale
## save, or running the completion path twice can never unlock a second location.
func derive_unlocked_ids(completed_ids: Array[String]) -> Array[String]:
	var unlocked: Dictionary = {}
	if _ordered.is_empty():
		return []
	# The entry point is always owned.
	unlocked[_ordered[0].id] = true
	for index: int in _ordered.size():
		var entry: Location = _ordered[index]
		if not completed_ids.has(entry.id):
			continue
		# A location that was actually completed is always reachable again, even
		# when an earlier location is incomplete (review mode or a legacy save can
		# produce that order). Dropping it made earned progress look reset.
		unlocked[entry.id] = true
		# Completion still opens the next location, exactly as in the sequential path.
		if index + 1 < _ordered.size():
			unlocked[_ordered[index + 1].id] = true
	# Return in journey order so the stored list stays canonical.
	var result: Array[String] = []
	for entry: Location in _ordered:
		if unlocked.has(entry.id):
			result.append(entry.id)
	return result


## Highest day_index whose own session is complete.
func highest_completed_day(completed_ids: Array[String]) -> int:
	var highest: int = 0
	for entry: Location in _ordered:
		if completed_ids.has(entry.id):
			highest = entry.day_index
	return highest


func is_journey_complete(completed_ids: Array[String]) -> bool:
	var final_id: String = final_location_id()
	return not final_id.is_empty() and completed_ids.has(final_id)


## Ordered ids that should carry a completion mark.
func completed_ids_in_order(completed_ids: Array[String]) -> Array[String]:
	var ids: Array[String] = []
	for entry: Location in _ordered:
		if completed_ids.has(entry.id):
			ids.append(entry.id)
	return ids


## The one location a new or active player should be pointed at: the first location
## in the journey that is unlocked but not yet completed.
func current_mission_id(completed_ids: Array[String]) -> String:
	var unlocked: Array[String] = derive_unlocked_ids(completed_ids)
	for entry: Location in _ordered:
		if unlocked.has(entry.id) and not completed_ids.has(entry.id):
			return entry.id
	return ""


## Overall journey progress, derived only from real completion records.
##
## Formula: completed locations / total locations, as a whole percentage. No
## fabricated scores and no partial credit, so a screen can never imply mastery the
## learner has not demonstrated.
func overall_progress_percent(completed_ids: Array[String]) -> int:
	if _ordered.is_empty():
		return 0
	var done: int = completed_ids_in_order(completed_ids).size()
	return int(round(100.0 * float(done) / float(_ordered.size())))


## The single gate every entry point must pass.
##
## `unlocked_ids` is passed in rather than read from GameState so the map, the session
## scene, and the tests all evaluate the identical rule.
##
## TEMPORARY: when `ActivityReviewMode` is enabled, a known location is allowed through
## even if it is not in `unlocked_ids`. That is the ONLY behaviour the switch changes; it
## never mutates the list it is given, records completion or writes a save. Invalid ids and
## a failed location bank still fail before the review check, so review mode cannot invent
## an activity that has no content or no place in the journey.
func evaluate_access(location_id: String, unlocked_ids: Array[String]) -> Access:
	if not is_ready():
		return Access.BANK_INVALID
	var entry: Location = find(location_id)
	if entry == null:
		return Access.UNKNOWN_LOCATION
	if not unlocked_ids.has(location_id) and not ActivityReviewMode.is_enabled():
		return Access.LOCKED
	return Access.ALLOWED


func can_start_session(location_id: String, unlocked_ids: Array[String]) -> bool:
	return evaluate_access(location_id, unlocked_ids) == Access.ALLOWED


func access_message(location_id: String, unlocked_ids: Array[String]) -> String:
	var access: Access = evaluate_access(location_id, unlocked_ids)
	if access == Access.ALLOWED:
		var entry: Location = find(location_id)
		return entry.instruction
	return ACCESS_MESSAGES.get(access, ACCESS_MESSAGES[Access.UNKNOWN_LOCATION])


## What completing `location_id` unlocks: the next location, or "" at the end of the
## journey. Completing the final destination unlocks nothing by design.
func unlocks_on_completion(location_id: String) -> String:
	return next_after(location_id)


func stars_for_score(correct: int, total: int) -> int:
	## Three-star scale. A session must have at least one scored item to earn stars.
	if total <= 0:
		return 0
	var ratio: float = float(correct) / float(total)
	if ratio >= 0.9:
		return 3
	if ratio >= 0.7:
		return 2
	if ratio >= 0.5:
		return 1
	return 0


## One recorded attempt, merged into existing results with max-style updates so a
## replay can never lower a stored best.
func merge_attempt(existing: Dictionary, correct: int, total: int) -> Dictionary:
	var merged: Dictionary = {
		"completed": bool(existing.get("completed", false)) or total > 0,
		"best_correct": maxi(int(existing.get("best_correct", 0)), correct),
		"best_total": maxi(int(existing.get("best_total", 0)), total),
		"best_stars": maxi(int(existing.get("best_stars", 0)), stars_for_score(correct, total)),
		"attempts": int(existing.get("attempts", 0)) + 1,
	}
	# Percentage is derived from the stored best pair, never from a single weak run.
	merged["best_percent"] = _percent(int(merged["best_correct"]), int(merged["best_total"]))
	return merged


func _percent(correct: int, total: int) -> int:
	if total <= 0:
		return 0
	return int(round(100.0 * float(correct) / float(total)))
