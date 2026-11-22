class_name ActivityReviewMode
extends RefCounted
## TEMPORARY DEVELOPMENT REVIEW MODE.
##
## Content/UI review needs every activity open, even when earlier sessions are unfinished.
## This class is the ONE switch that relaxes the lock. It never changes progression data:
## `ProgressionService.evaluate_access()` still checks that the location exists and that
## the location bank loaded, then lets a known location through while this returns true.
## Turning the mode off restores the original sequential unlock rule immediately.
##
## ENABLE / DISABLE, in priority order:
##   1. Command line:  --activity-review  /  --no-activity-review
##   2. Environment:   WORDQUEST_ACTIVITY_REVIEW=1|true|on  /  =0|false|off
##   3. Project setting: word_quest/activity_review_mode (project.godot)
##   4. ACTIVITY_REVIEW_MODE, used when the setting is absent.
##
## The project setting is the normal switch: set it to false (or delete it) to return to
## the real progression system. Tests use `set_test_override(false)` so they always
## exercise the shipping unlock rule unless they are specifically testing review mode.

const PROJECT_SETTING: String = "word_quest/activity_review_mode"
const ENV_VAR: String = "WORDQUEST_ACTIVITY_REVIEW"
const USER_ARG_ON: String = "--activity-review"
const USER_ARG_OFF: String = "--no-activity-review"
const BANNER_TEXT: String = "REVIEW MODE: ALL ACTIVITIES OPEN"
## Default used only when the project setting is missing. The live switch is the
## `word_quest/activity_review_mode` setting; this constant keeps the source explicit.
const ACTIVITY_REVIEW_MODE: bool = true

const TRUTHY: Array[String] = ["1", "true", "on", "yes"]
const FALSY: Array[String] = ["0", "false", "off", "no"]

## -1 = no test override, 0 = forced off, 1 = forced on.
static var _test_override: int = -1
static var _announced: bool = false


static func is_enabled() -> bool:
	if _test_override != -1:
		return _test_override == 1
	for argument: String in OS.get_cmdline_user_args():
		if argument == USER_ARG_OFF:
			return false
		if argument == USER_ARG_ON:
			_announce(USER_ARG_ON)
			return true
	var value: String = OS.get_environment(ENV_VAR).strip_edges().to_lower()
	if FALSY.has(value):
		return false
	if TRUTHY.has(value):
		_announce(ENV_VAR)
		return true
	var configured: Variant = ProjectSettings.get_setting(PROJECT_SETTING, ACTIVITY_REVIEW_MODE)
	var enabled: bool = bool(configured)
	if enabled:
		_announce(PROJECT_SETTING)
	return enabled


## Test-only. Keeps the suite deterministic regardless of the developer's project setting
## or shell environment. Call `clear_test_override()` when the harness is finished.
static func set_test_override(enabled: bool) -> void:
	_test_override = 1 if enabled else 0


static func clear_test_override() -> void:
	_test_override = -1


## One-time notice in the console, so a left-on review build is visible in the log too.
static func _announce(source: String) -> void:
	if _announced:
		return
	_announced = true
	push_warning(
		"[ActivityReviewMode] TEMPORARY review mode active via %s. Every existing activity "
		% source
		+ "is enterable; no completion, score or save data is changed by the bypass."
	)
	print("[ActivityReviewMode] %s" % BANNER_TEXT)
