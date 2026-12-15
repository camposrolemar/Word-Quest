# PHASE 15A — H2: PLAYERHUB AVATAR BUILD DEFERRAL

Result: **H2 ACCEPTED** — on the "demonstrably moved out of the frame" criterion.
The stagger is proven mechanistically (forensic offsets); the pipeline first-frame
hitch delta is inside this session's load noise and is reported as such below.

## 1. Baseline hashes and worktree state

Before editing (Phase 14 accepted state verified): `village_world.gd 5C052E34…`,
`static_mesh_batcher.gd D531B04F…` (S1 intact: default cadence 256, hub passes 8,
budget 48.0), `player_3d.gd 0718546E…`, `philippine_farm.gd AA1B3E60…`,
`player_hub.gd 29E7D36E…`, `PlayerHub.tscn 5455AF1B…`. Adaptive absent.
Worktree 530 pre-existing entries, all preserved. Only editor PID 133016 running.

**Session-load disclosure:** the desktop ran ~2.2–2.5× slower than during Phase 14
(merge wall 9.7–11.7 s vs 4.4–5.0 s; first-frame hitch 354–461 ms vs 204–229 ms),
verified stable across repeated runs. At the usual 6 s linger the *unmodified
baseline itself* misses cache completion this session (2 runs), so A/B used a 15 s
linger for **both** arms. First-frame metrics are linger-independent; completion
comparisons are same-session.

## 2. Exact avatar build call paths

`PlayerHub._ready` (`player_hub.gd:186-190`, windowed only):

```gdscript
if _defer_heavy_builds:
	_build_portrait_avatar()   # awaiting 1 process frame (player_hub.gd:613)
	_build_showcase_avatar()   # was: awaiting 1 process frame (player_hub.gd:1296)
```

Both functions then `Player3D.new()` + `VillageWorld.configure_avatar(...)` (portrait:
`_portrait_char_id`; showcase: `GameState.character_id`) and `add_child` into their
SubViewports — the synchronous model build happens inside that frame. Single call
sites each (grep-verified); no signals exist in `player_hub.gd`, so there is no
readiness signal to falsify — views simply populate when built, as before.

## 3. Baseline timing breakdown

Pipeline probe, same session, unmodified code:

| Component | Value | Source |
|---|---|---|
| First-frame hitch (activation interval) | 354.3 / 372.7 / 385.7 ms (@6 s), 363.6 ms (@15 s) | pipeline probe |
| Showcase/portrait marks | same poll (+52/+53 ms) — heuristic artifact, see §5 | pipeline probe |
| Hub `_ready` sync | 27–41 ms (Phase 13) | forensic probe |
| Cold avatar build (incl. synthesis) | 49–53 ms (Phase 13) | forensic probe |
| Merge start | backdrop built +1 012 ms after activation | pipeline probe |
| Merge completion | 11 965 ms after activation (wall 9 804 ms) @15 s | pipeline probe |
| Hub window | avg 43.1, >33/>50/>100 = 107/103/95 (@15 s) | pipeline probe |

Phase 13's decomposition (teardown ≈110 ms, ready ≈27–41 ms, avatars ≈50 ms combined,
renders remainder) was measured at normal load; absolute values scale ~2.2× now.

## 4. Exact H2 implementation

`_build_showcase_avatar` now waits for two frame-counter increments before building
(`player_hub.gd:1293-1301`):

```gdscript
func _build_showcase_avatar() -> void:
	var target_frame: int = Engine.get_process_frames() + 2
	while Engine.get_process_frames() < target_frame:
		await get_tree().process_frame
	if not is_inside_tree() or _character_viewport == null or not is_instance_valid(_character_viewport):
		return
	...
```

Portrait is unchanged (one yielded frame). Why a frame counter: an earlier v1 used a
second consecutive `await process_frame`, which empirically resumed within the same
frame emission (forensic offsets unchanged) — back-to-back awaits are not a safe
one-frame deferral in this engine. The counter wait guarantees a distinct frame.
No delays in seconds, no lifecycle changes, guards and single-creation preserved.

## 5. Sequential A/B results

15 s linger both arms (see §1). Forensic stagger proof uses corrected detection
(actual Player3D child; the old `child_count > 2` heuristic fired on pre-existing
camera/light children and could not distinguish builds — its earlier "same frame"
marks were an artifact).

| Metric | Baseline | H2 (v2, runs 1–3) |
|---|---|---|
| First-frame hitch | 363.6 (@15 s); 354–386 (@6 s) | 328.5 / 461.4 / 375.9 — overlapping, load noise dominates |
| Portrait built | offset +51–61 ms (forensic) | **51 ms** |
| Showcase built | same frame as portrait (forensic) | **95 ms — one frame later** |
| Both avatars ready | same frame | portrait frame+1, showcase frame+2 |
| Frames >33.3 / >50 / >100 | 107 / 103 / 95 (@15 s) | 103–120 / 102–115 / 91–110 |
| Avg / max frame (hub window) | 43.1 / 363.6 | 42.0–59.6 / 328.5–461.4 |
| Merge completion | 11 965 ms (wall 9 804) | 11 761 / 13 299 / 14 075 (wall 9 719–11 692) |
| Completion before map tap | yes @15 s | **yes 3/3 @15 s** |
| Map entry | 2 797 ms (cache 98.1) | 2 799 / 3 091 / 3 123 (cache 95.7–119.5) |

The pipeline hitch cannot resolve a ~25–55 ms avatar-build shift under ±60 ms session
noise; the forensic offsets prove the showcase build no longer shares the portrait's
frame. Under Phase 13 (normal load) numbers the moved contribution is ~25 ms warm.

## 6. First-frame comparison

Mechanism: proven moved (forensic: portrait 51 ms, showcase 95 ms after `_ready`).
Magnitude at normal load (Phase 13): one warm avatar ≈ 25 ms of the 204–229 ms spike.
This session's absolutes are load-inflated and the hitch distributions overlap;
no reduction is claimed beyond the moved contribution.

## 7. Both-avatar readiness and visual validation

- Forensic probe: a Player3D node appears in each viewport exactly once
  (portrait +51 ms, showcase +95 ms); RESULT PASS; no duplicates, no blanks created
  (viewports render fallback-free once filled; hub fade-in covers frame+1/+2).
- Pipeline probe ×3: RESULT PASS (avatar viewport readiness checks, backdrop built,
  merge complete, map entry, repeat entry).
- Identity preserved by construction: same `configure_avatar` calls/ids; only the
  showcase wait changed. Journey #4 and Character selection #3 pass (§10).
- Limitation: no screenshot diff was captured this phase; visual validation rests on
  probe node checks + functional tests, not pixel comparison.

## 8. Phase 14 S1 preservation

`static_mesh_batcher.gd` and `village_world.gd` hashes unchanged (`D531B04F…`,
`5C052E34…`); cadence-8 hub path, 48 ms budget, default 256 all intact. Merge walls
this session are the same class as baseline@15 s (9.7–11.7 s vs 9.8 s) — S1 behavior
under load unchanged by H2.

## 9. PlayerHub cache completion and map entry

All three H2 runs complete before the map tap (@15 s: offsets 11.8–14.1 s vs tap at
~16.1 s). Map entries are cache hits comparable to baseline (2 763–3 123 ms vs
2 797 ms; cache apply 96–120 ms under load vs 98.1 ms). Repeat entries normal.
Note: at the standard 6 s linger the *baseline itself* misses completion under this
session's load — a machine-state property, not an H2 effect.

## 10. Regression results (sequential, save-isolated)

| Test | Result |
|---|---|
| Journey #4 | PASS |
| Touch #9 | PASS |
| Transition #21 (29 checks) | PASS |
| Walk #59 / #60 | PASS |
| Camera Toggle harness (56 checks) | PASS |
| Title input #2 | PASS |
| Character selection #3 | PASS |
| `test_save_isolation` | PASS |
| `test_save_write_protection` | PASS |

Known baselines re-run, unchanged, not relabelled: `test_title_navigation` FAIL
(2 engine errors, documented race), `test_3d_camera` FAIL (6/119, identical to
12F/12G/14 baseline).

## 11. Production save integrity

Before: 8 237 bytes, SHA-256 `27F4D166E5CE8ED0B9207464E01B9ABE44AA00EBF7D6615754CF0FDD6B9D36BB`,
mtime 2026-12-14 15:08:43. After: **identical size, hash, and mtime**.
All probes/tests isolated under `user://__test_saves__/phase15a_*/`.

## 12. Files changed and explicitly untouched

Changed:
- `scripts/ui/player_hub.gd` → `5597F4BA…` (showcase frame-counter wait only)
- `scripts/tools/phase13_forensic_probe.gd` → `742B337A…` (dev probe: Player3D detection)
- `docs/PHASE15A_H2_REPORT.md` (new)

Untouched (hash-verified): `village_world.gd` (`5C052E34…`), `static_mesh_batcher.gd`
(`D531B04F…`), `player_3d.gd` (`0718546E…`), `philippine_farm.gd` (`AA1B3E60…`),
`PlayerHub.tscn` (`5455AF1B…`), `phase12e_pipeline_probe.gd` (`72FC48B7…`).
No H1 teardown changes, no S1 changes, no asset/config changes. Graph refreshed.

## 13. Android validation status

**ANDROID VALIDATION: NOT RUN — NO DEVICE ATTACHED** (`adb devices` empty).
Desktop-only evidence. Hypothesis: avatar builds cost more on low-end cores, so the
stagger's benefit likely grows there — unmeasured, not claimed.

## 14. Final decision: H2 ACCEPTED

Criteria: (1) contribution demonstrably moved out of the shared frame — forensic
offsets 51 ms vs 95 ms, guaranteed by frame counter; the pipeline hitch delta is
within session load noise and is not claimed as a measured reduction. (2) Both
avatars ready reliably, exactly once — yes. (3) No visual/functional regression —
probe + tests pass. (4) Merge completes before tap in all 3 H2 runs (@15 s). (5) S1
preserved — hashes + merge behavior. (6) Map entry comparable — yes. (7) No duplicate
creation — single call sites, guards intact. (8) Navigation/selection correct — tests pass.

**Is H1 still necessary?** Yes, if the remaining first-frame spike matters: H2 removes
only the second avatar (~25 ms at normal load) from the shared frame. The dominant
component remains CharacterSelect teardown (~110 ms of the 204–229 ms normal-load
spike) plus `_ready` (~27–41 ms), untouched here by design. H1 (splitting teardown
from the activation frame) is the next lever, with its own router-level risks.

STOP — awaiting explicit approval before any further phase.
