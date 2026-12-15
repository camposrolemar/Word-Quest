# PHASE 15B — FORENSIC REPORT: CHARACTERSELECT TEARDOWN

Read-only investigation. No production code changed. Evidence: static call-path tracing,
a dedicated component-timing probe (`scripts/tools/phase15b_teardown_probe.gd`), and two
pipeline-probe reproductions at the current 48 ms S1 + H2 state.

**Session-load qualification:** this desktop ran ~2.2× slower than Phase 13/14
(merge wall ~10 s vs ~4.4 s). Absolute milliseconds below are session values;
Phase 13's normal-load teardown equivalent was ~110 ms. Ratios and mechanisms are
load-independent.

## 1. Accepted baseline and hashes

Verified before and after (identical): `village_world.gd 5C052E34…` (S1 hub cadence 8,
live unchanged), `static_mesh_batcher.gd D531B04F…` (default cadence 256),
`player_hub.gd 5597F4BA…` (H2 frame-counter wait at :1299-1301),
`PlayerHub.tscn 5455AF1B…`, `CharacterSelect.gd EEB48D01…`,
`CharacterSelect.tscn F55CC8ED…`, `scene_router.gd F3C2503C…`,
`player_3d.gd 0718546E…`, `philippine_farm.gd AA1B3E60…`. Adaptive absent.
Worktree 531→533 entries (only the new probe files added by this phase).

## 2. Complete teardown call sequence

1. `CharacterSelect._on_start_pressed` (`CharacterSelect.gd:329`) → profile save →
   `SceneRouter.goto_scene_faded(HUB_SCENE)` (`scene_router.gd:125`) →
   `goto_scene_async` (`scene_router.gd:335`): threaded load of PlayerHub while the
   loading card polls destination readiness (`_poll_finishing`, :608).
2. Load ready → `_perform_change.call_deferred()` (`scene_router.gd:548`).
3. Deferred flush executes `_perform_change` (`scene_router.gd:728`) →
   `get_tree().change_scene_to_packed(packed)` (`scene_router.gd:735`).
   The engine swap is atomic from script level: old scene freed recursively,
   new scene instantiated, PlayerHub `_ready` runs — all inside that one flush.
4. During the free, in tree order: CharacterSelect UI nodes (no `_exit_tree` exists
   in `CharacterSelect.gd`; its `scene_change_failed` connection at :263 is
   auto-disconnected by the engine), the `ViewportContainer/SubViewport`
   (`CharacterSelect.gd:147` holds the village), the village subtree
   (16 806 nodes: scenery roots + both previews, which are village children,
   `CharacterSelect.gd:203`), including `VillageWorld._exit_tree`
   (`village_world.gd:728`; hub_mode branch returns after
   `_capture_player_position` at :749-750 — the player was freed pre-tree at
   `CharacterSelect.gd:143-145`, progression/touch systems are not connected in
   hub_mode), then RenderingServer/PhysicsServer detach per node as each
   GeometryInstance3D/collider is destroyed.
5. PlayerHub becomes current; router finishing poll counts ready frames and hides
   the card (`scene_router.gd:629-661`). Avatar builds resume on following frames
   (H2-staggered). The hub's own deferred merge starts ~1 s later (backdrop build).

No `queue_free` is involved in the swap; nothing is deferred today.

## 3. Exact timing breakdown

Dedicated probe (two fresh CharacterSelect instances per run; frees timed with
`Time.get_ticks_usec()` around `remove_child`+`free()`):

| Component | Run 1 | Run 2 | Nodes |
|---|---:|---:|---:|
| Boy preview free | 0.8 ms | 1.2 ms | ~30 |
| Girl preview free | 2.6 ms | 2.2 ms | ~31 |
| **VillageWorld subtree free** | **235.0 ms** | **255.4 ms** | **16 806** |
| ViewportContainer (incl. SubViewport) | 0.1 ms | 0.1 ms | few |
| CS remainder (UI root) | 0.4 ms | 0.5 ms | ~15 |
| **Whole-tree free (one shot)** | **250.1 ms** | **268.4 ms** | **16 821** |

≈110 ms at Phase 13 normal load. Per-node cost ≈14 µs this session (≈6.5 µs normal).
The cost is engine-side recursive object destruction + server detach, executed
synchronously on the main thread inside `free()`. It is **not** script callbacks:
the only `_exit_tree` in the subtree is the village root's cheap hub_mode branch;
Player3D and the farm builder have none; activity UI scripts with `_exit_tree` are
not part of a hub_mode village. `free()` is indivisible from GDScript — there is no
yield point inside it.

## 4. VillageWorld cleanup findings

16 806 of 16 821 CS nodes (98%). Freeing it is 98–99% of teardown. The subtree is
plain engine nodes (builders attach no per-node scripts with exit callbacks);
cost is per-node C++ destruction, RenderingServer instance/RID release, and physics
body/shape detach for the colliders the builders created. No cleanup work is
duplicated: engine frees each node once, auto-disconnects signals, and refcounted
Resources (meshes/materials shared with the hub's own village instance) survive on
the hub's references. The in-flight deferred merge of the CS village (hub_mode)
abandons cleanly at its next `_slice_wait` validity check when freed — verified by
design (`static_mesh_batcher.gd:300-307`) and by absence of errors in probe logs.

## 5. SubViewport cleanup findings

Measured 0.1 ms for the container+SubViewport free (after the village is out).
Render-target release is server-side and does not block in `free()`; no measured
spike contribution. The SubViewport itself is Category-A trivial.

## 6. Avatar cleanup findings

Previews are village children (61 nodes total). Detached frees: boy 0.8–1.2 ms,
girl 2.2–2.6 ms. Player3D has no `_exit_tree`; skeleton/mesh destruction is included
in those figures. Negligible either way.

## 7. Rendering and physics cleanup findings

Included inseparably in the village per-node cost (no separate engine counters
exposed to GDScript measure the split; this report does not invent one).
Physics: hub_mode village carries building/ground colliders; their detach is part
of node destruction. Rendering: ~14k GeometryInstance3D server instances released
during the same free; the probe's exit-time RID/GL leak spam is shutdown noise from
`--quit-after` with a just-freed world, not teardown behavior (RESULT PASS printed
before exit noise; same class as all prior probes).

## 8. Safe deferral classification

| Operation | Duration | Class | Mechanism / notes |
|---|---|---|---|
| CS UI root + signal disconnects | 0.4–0.5 ms | A | Deferrable, worthless (sub-ms) |
| SubViewport container + RT | 0.1 ms | A | Server-side release already async |
| Preview nodes | 3.4 ms combined | A | Deferrable, worthless |
| VillageWorld subtree free | 235–255 ms (sess.) | **B** | See below |
| Scene swap + hub `_ready` | 27–41 ms (ready) | C | Transition correctness; must stay |
| Village merge coroutine state | — | **C** | Must not be left running detached (below) |

Village free (B) conditions: (a) village must be detached from CS but kept **in the
tree** (e.g. invisible holder under the router) until freed — out-of-tree,
`scene.get_tree()` returns null and the batcher's `_slice_wait` (`:303`) would error;
(b) its in-flight deferred merge must be quiesced or it keeps consuming CPU in
parallel with the hub's merge and may store a cache entry under the same
`scene_file_path` key after the hub's own store (same content, but ordering must be
owned); (c) freeing must be leaf-up chunked so `_exit_tree` order matches engine
behavior (only the root has one); (d) repeated transitions must flush any pending
teardown first. Benefit if chunked at ~10–16 ms/frame: removes ~98% of teardown
from the swap flush. Risks: §9.

## 9. Transition and lifecycle risks

- **Router ownership:** SceneTree owns the swap; today there is no pending-free
  concept. Any deferral needs an owner that outlives CS — the router (autoload) —
  holding the detached village, with `is_instance_valid` guards and flush-on-next-swap.
- **Loading overlay timing:** the card hides after destination ready frames
  (`scene_router.gd:629-661`); a deferred village kept invisible under the router is
  never rendered (ViewportContainer gone with CS shell, or holder sets
  `visible=false` recursively) — no visible artifact if detached from its SubViewport
  before swap completes its first present.
- **Hub interactive while cleanup pending:** safe if village is out of CS's viewport
  and invisible; hub input is its own tree branch.
- **Merge coroutine:** the CS village's deferred merge is the sharp edge (see §8B).
  Pre-freeing the village during the load window (proposal H1-a) avoids post-swap
  merge competition entirely because the village is gone before the hub exists.
- **H2 guard:** unaffected — disjoint subtrees; showcase waits on frame counter only.
- **Repeated transitions:** pending list must be flushed synchronously at the next
  swap or bounded to one entry, or frees pile up (memory) — flush-on-swap reintroduces
  one spike, acceptable rare path (rapid BACK/START mashing is already router-locked).
- **Failure path (H1-a only):** if the async hub load fails after village slicing
  began, CS remains current with no backdrop — `_on_scene_change_failed` re-enables
  START (`CharacterSelect.gd:314`) but the 3D backdrop is gone. Mitigation: begin
  slicing only once the threaded load is known-good (poll
  `ResourceLoader.load_threaded_get_status` for the hub path from CS), or accept the
  degraded failure backdrop (UI remains fully usable). This is the main design risk.

## 10. Sequential reproduction results

Teardown probe ×2 runs (each: components on instance 1, whole-tree on instance 2):
village 235.0 / 255.4 ms; whole-tree 250.1 / 268.4 ms; counts identical (16 821).
Pipeline probe ×2 @15 s linger (current load; not comparable to Phase 13 absolutes):

| Metric | Pipe 1 | Pipe 2 |
|---|---|---|
| First-frame hitch | 333.8 ms | 362.7 ms |
| Hub window >33/>50/>100 | 111/110/104 | 108/105/96 |
| Avg/max hub window | 50.7 / 333.8 | 45.1 / 362.7 |
| Merge completion | 13 108 ms (wall 10 879) | 12 211 ms (wall 10 112) |
| Before map tap (@15 s) | yes | yes |
| Map entry | 2 928 ms (cache 103.3) | 2 859 ms (cache 112.2) |

## 11. Recommended minimal H1 implementation (proposal only)

**H1-a (recommended): slice the village free during the async-load window.**
In `CharacterSelect._on_start_pressed`, after `goto_scene_faded` is initiated:
hide+detach the village from its SubViewport, then free it leaf-up in
budget-sliced chunks (~8–16 ms/frame by node count) across the hub's threaded-load
window; the swap then frees only the CS shell (~4 ms). Start slicing only after the
hub threaded load reports loaded (poll status in CS) to protect the failure path.
Expected benefit: ~98% of teardown (≈110 ms normal load) leaves the swap frame;
swap frame becomes ready+render only. Costs: village invisible a few frames earlier
(loading card is up — no visible change in practice); failure-path backdrop loss if
the gate above is not implementable acceptably.

Rejected alternatives: router-held post-swap deferral (H1-b) needs a batcher cancel
API to quiesce the CS merge — larger blast radius; whole-village one-frame deferral
(H1-c) merely relocates the 235 ms spike into hub early frames.

Honest priority note: at normal load the entire spike is ~110 ms once per journey,
inside a transition whose router-measured ready total is ~283 ms behind a fade/card.
H1-a is safe-by-design but its user-visible gain is small. Recommend implementing
only if device data (Android) shows teardown dominating entry latency.

## 12. Regression strategy (for any future H1)

Pipeline probe (first-frame hitch, marks, merge completion, map cache hit) ×3;
journey #4 (START flow incl. failure feedback), transition #21 (29 checks),
character selection #3, title input #2; a forced load-failure check for the CS
failure path; rapid START/BACK mashing (router supersession); save isolation +
fingerprint. Headless suites cannot measure this (windowed path only) — visual
check via hub screenshot after START.

## 13. Production save integrity

Before: 8 237 bytes, SHA-256 `27F4D166E5CE8ED0B9207464E01B9ABE44AA00EBF7D6615754CF0FDD6B9D36BB`,
mtime 2026-12-14 15:08:43. After: **identical**. All runs isolated
(`__test_saves__/phase15b/…`).

## 14. Files changed and explicitly untouched

Changed (additions only): `scripts/tools/phase15b_teardown_probe.gd`,
`scenes/tools/phase15b_teardown_probe.tscn`, this report.
Untouched (hash-verified in §1): all production scripts/scenes/assets/config.
S1 and H2 states intact. Editor PID 133016 never touched; only self-spawned probes ran.

## 15. Android validation status

**ANDROID VALIDATION: NOT RUN — NO DEVICE ATTACHED.**
Hypotheses only: per-node free cost scales with CPU speed, so 16 806-node teardown
likely multiplies on Helio A22-class hardware (plausibly several hundred ms);
SubViewport RT release on mobile GL may also synchronize more than desktop.
No device numbers exist; do not extrapolate the desktop figures into guarantees.

## 16. Final decision and implementation recommendation

Investigation complete; **no implementation (read-only phase)**. Teardown cost is
98%+ the recursive free of CharacterSelect's own VillageWorld (16 806 nodes),
executed atomically by the engine scene swap. Everything else is sub-5 ms.
The smallest safe H1 is H1-a (chunked leaf-up free during the load window, gated on
load success), with the merge-coroutine and failure-path constraints documented above.
Given the benefit (~110 ms once per journey, behind the transition card at normal
load), H1 is **deferred unless device evidence elevates it** — S1 (Phase 14) and H2
(Phase 15A) already removed the recurring/visible stutters; teardown is a one-frame,
behind-card cost on desktop-class hardware.

STOP — awaiting explicit approval before any H1 implementation.
