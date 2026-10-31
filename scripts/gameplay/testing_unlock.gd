class_name TestingUnlock
extends RefCounted
## TEMPORARY TESTING-ONLY OVERRIDE -- remove once the replacement content is approved.
##
## The eight sessions currently hold content-pending placeholders, so the normal journey
## cannot advance and only Home is enterable on a fresh profile. This flag lets a reviewer
## walk into every location and inspect its placeholder without replaying the journey.
##
## It relaxes exactly ONE read-only decision: `ProgressionService.evaluate_access()` no
## longer reports LOCKED for a known location. It never unlocks, completes, scores or saves
## anything, and it is off unless explicitly requested.
##
## ENABLE either form:
##   environment:  WORDQUEST_TESTING_UNLOCK=1
##   command line: "<godot>" --path "<project>" -- --testing-unlock
##
## DISABLE: unset the environment variable / omit the argument. Normal progression is the
## default and is unaffected.

const ENV_VAR: String = "WORDQUEST_TESTING_UNLOCK"
const USER_ARG: String = "--testing-unlock"
## Short marker drawn on the village HUD while the override is active.
const BANNER_TEXT: String = "TESTING: ALL LOCATIONS UNLOCKED"

static var _announced: bool = false


static func is_enabled() -> bool:
	var value: String = OS.get_environment(ENV_VAR).strip_edges().to_lower()
	if value == "1" or value == "true":
		_announce(ENV_VAR)
		return true
	for argument: String in OS.get_cmdline_user_args():
		if argument == USER_ARG:
			_announce(USER_ARG)
			return true
	return false


## One-time console notice, so an accidentally left-on flag is visible in the log too.
static func _announce(source: String) -> void:
	if _announced:
		return
	_announced = true
	push_warning(
		"[TestingUnlock] TESTING-ONLY override active via %s. Every location is enterable; "
		% source
		+ "no progress is read, changed or saved. Disable by removing the flag."
	)
	print("[TestingUnlock] %s" % BANNER_TEXT)
