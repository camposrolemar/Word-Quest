class_name PrototypeUI
extends RefCounted
## The sizing rules the prototype's own controls share.
##
## The prototype HUD and its overlay scaffolding are drawn under the project's `canvas_items` +
## `expand` stretch, which keeps the logical canvas 720 tall and merely widens it with the
## aspect. One logical pixel is therefore worth `window_height / 720` *physical* pixels -- 0.667
## on an 854x480 window -- so a control laid out at the AGENTS.md floor of 88 x 88 px hands a
## Grade 3 learner a 59 px button. Every rule below converts the requirement instead of assuming
## the two are the same thing, which is the mistake this module exists to prevent.
##
## Scope: `scripts/gameplay/prototype/` only. The project's stretch settings and every shipped 2D
## control are untouched, and this file goes with the rest of the prototype when it is deleted.

## AGENTS.md section 6: minimum touch target, measured at the 1280x720 base resolution.
const MIN_TOUCH_PHYSICAL: float = 88.0
## Upper bound on the converted size, so a very short window cannot let one control eat the
## screen -- an 854x480 window wants 132 logical px, a 480-tall one would want 132 too, and
## anything shorter stops being a game screen.
const MAX_TOUCH_LOGICAL: float = 140.0
## AGENTS.md section 6: critical UI stays out of the outer 5% of the viewport, which is where
## Android's gesture bars and rounded corners live.
const SAFE_FRACTION: float = 0.05
## AGENTS.md section 6: minimum clearance between adjacent touch targets.
const MIN_CLEARANCE: float = 16.0


## The logical size of a control whose *physical* size meets MIN_TOUCH_PHYSICAL at the window's
## current height. Returns the floor itself at 720 tall or more.
static func touch_size() -> float:
	return touch_size_for_window_height(float(DisplayServer.window_get_size().y))


## The same conversion for an arbitrary window height, so the prototype's `--verify` pass can
## print the table for the three review sizes without opening three windows.
static func touch_size_for_window_height(window_height: float) -> float:
	if window_height <= 0.0:
		# No window to convert from (a headless run). The floor is the only honest answer.
		return MIN_TOUCH_PHYSICAL
	return clampf(
		MIN_TOUCH_PHYSICAL * 720.0 / window_height, MIN_TOUCH_PHYSICAL, MAX_TOUCH_LOGICAL
	)


## The safe-area inset on one axis of the logical canvas, in logical pixels. Never below the
## 24 px the prototype's first layout used.
static func safe_inset(axis_size: float) -> float:
	return roundf(maxf(24.0, axis_size * SAFE_FRACTION))
