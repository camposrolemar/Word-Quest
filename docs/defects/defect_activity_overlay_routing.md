# Defect: Activity overlay hosts HomeActivitySelect.tscn where ActivitySession.tscn is expected

## Status
Resolved — 2026-11-22.

## Root cause
Two separate issues on the same Home activity path:

1. **Stale test expectation.** `test_3d_navigation.gd` still assumed the Home marker opened
   `ActivitySession.tscn` directly. Production had intentionally moved to the Day 1 branch:
   Home → `HomeActivitySelect.tscn` → ACTIVITY → `HomeWordCorner.tscn` (and DISCUSSION →
   `HomeWordCorner.tscn` on its lesson view). Two other suites already asserted that handoff
   (`test_3d_back_navigation`, `test_3d_touch_controls`), so the test was out of date, not the
   implementation.
2. **Stale session state on return.** `HomeWordCorner._back_to_village()` (BACK TO VILLAGE and
   the header VILLAGE control) called `SceneRouter.goto_scene(MAP_SCENE)` without clearing
   `GameState.active_session_id`. The overlay's non-hosted navigation path deliberately leaves
   the session id to the hosted screen, because `LevelComplete` keeps it for PLAY AGAIN. Unlike
   `WordTrailSession` and `ActivitySession`, Home did not clear it, so returning to the village
   left `"home"` behind.

## Files modified
- `scripts/ui/home_word_corner.gd` — clear `GameState.active_session_id` when leaving for the
  village.
- `scripts/tests/test_3d_navigation.gd` — follow the production route and assert the state
  cleanup instead of forcing the retired direct-to-ActivitySession path.

## Verification
- `test_3d_navigation`: **85 checks, 0 failures**; exercises Home selection → ACTIVITY →
  `HomeWordCorner` → Home Word Hunt → BACK to hub → BACK TO VILLAGE. Confirms the overlay stays
  open throughout, the router stays redirected, the 3D scene is never replaced, the session id
  is cleared on return, and aborting records no attempt. The rewards screen, PLAY AGAIN →
  preview, and NEXT MISSION routes still pass.
- `test_3d_back_navigation`: **75 checks, 0 failures** (HOME/Back/Escape, overlay close and
  control restoration).
- `test_home_word_corner`: PASS (layout and all four activity-card routes).
- Project import and main scene startup: clean.
