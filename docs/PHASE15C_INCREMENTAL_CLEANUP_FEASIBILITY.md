# PHASE 15C — INCREMENTAL VILLAGEWORLD CLEANUP
## FEASIBILITY STUDY

Mode: Read-only forensic analysis + isolated prototype only.
Scope: Determine whether CharacterSelect-owned VillageWorld (~16,806 nodes) can be
safely destroyed incrementally during the async PlayerHub loading window.
STRICT SCOPE: Production CharacterSelect, VillageWorld, SceneRouter, PlayerHub,
batching, and assets must remain untouched. No production code changes.

---
## 1. Accepted Baseline and Hashes

| File | SHA-256 (first 16) | State |
|---|---|---|
| `scripts/gameplay/village_world.gd` | `5C052E34…` | S1: cadence 8; hub passes 8; live-world batching default 256 |
| `scripts/gameplay/static_mesh_batcher.gd` | `D531B04F…` | Default cadence 256; no adaptive batching |
| `scripts/ui/player_hub.gd` | `5597F4BA…` | H2: showcase frame-counter wait (:1299-1301); `_defer_heavy_builds` |
| `PlayerHub.tscn` | `5455AF1B…` | Unchanged |
| `scripts/ui/CharacterSelect.gd` | `EEB48D01…` | Unchanged |
| `CharacterSelect.tscn` | `F55CC8ED…` | Unchanged |
| `scripts/autoload/scene_router.gd` | `F3C2503C…` | Unchanged |
| `scripts/gameplay/player/player_3d.gd` | `0718546E…` | Unchanged |
| `scripts/gameplay/philippine_farm.gd` | `AA1B3E60…` | Protected; unchanged |
| `docs/PHASE15B_TEARDOWN_FORENSIC_REPORT.md` | `C689F92C…` | New from Phase 15B |
| Worktree entries: 533 (only probe/prototype additions by this phase) |

**Production save integrity:** Before: 8 237 bytes, SHA-256 `27F4D166E5CE8ED0B9207464E01B9ABE44AA00EBF7D6615754CF0FDD6B9D36BB`,
mtime 2026-12-14 15:08:43. After: identical. All runs isolated
(`__test_saves__/phase15c/…`).

---
## 2. Complete Teardown Call Sequence (Recap from Phase 15B)

1. `CharacterSelect._on_start_pressed` → profile save → `SceneRouter.goto_scene_faded(HUB_SCENE)`
   → `goto_scene_async` (`scene_router.gd:335`): threaded load of PlayerHub while loading card
   polls destination readiness (`_poll_finishing`, :608).
2. Load ready → `_perform_change.call_deferred()` (`scene_router.gd:548`).
3. Deferred flush executes `_perform_change` (`scene_router.gd:728`) →
   `get_tree().change_scene_to_packed(packed)` (`scene_router.gd:735`).
   The engine swap is atomic from script level: old scene freed recursively, new scene
   instantiated, PlayerHub `_ready` runs — all inside that one flush.
4. During the free, in tree order: CharacterSelect UI nodes (no `_exit_tree` in
   `CharacterSelect.gd`; `scene_change_failed` connection auto-disconnected by engine),
   `ViewportContainer/SubViewport` (`CharacterSelect.gd:147` holds the village), the village
   subtree (16 806 nodes: scenery roots + both previews, which are village children,
   `CharacterSelect.gd:203`), including `VillageWorld._exit_tree`
   (`village_world.gd:728`; hub_mode branch returns after `_capture_player_position` at :749-750).
5. PlayerHub becomes current; router finishing poll counts ready frames and hides the card.
6. Avatar builds resume on following frames (H2-staggered).

No `queue_free` is involved; nothing is deferred today.

---
## 3. Exact Timing Breakdown (Recap)

| Component | Run 1 | Run 2 | Nodes |
|---|---:|---:|---:|
| Boy preview free | 0.8 ms | 1.2 ms | ~30 |
| Girl preview free | 2.6 ms | 2.2 ms | ~31 |
| **VillageWorld subtree free** | **235.0 ms** | **255.4 ms** | **16 806** |
| ViewportContainer (incl. SubViewport) | 0.1 ms | 0.1 ms | few |
| CS remainder (UI root) | 0.4 ms | 0.5 ms | ~15 |
| **Whole-tree free (one shot)** | **250.1 ms** | **268.4 ms** | **16 821** |

≈110 ms at Phase 13 normal load. Per-node cost ≈14 µs this session (≈6.5 µs normal).
Cost is engine-side recursive destruction + RenderingServer/PhysicsServer detach,
executed synchronously on the main thread inside `free()`. No script callbacks
(only the village root has `_exit_tree`, and its hub_mode branch is trivial).

---
## 4. Coroutine and SceneTree Ownership Analysis

### 4.1 In-flight operations that may reference the VillageWorld during transition

| Operation | References VillageWorld | Can it be stopped? | Notes |
|---|---|---|---|
| **PlayerHub deferred merge coroutine** | Yes — the hub village (in hub_mode) runs its own incremental build after the load window. It is a separate village instance, but shares `STATIC_BATCH_ROOTS` and the same mesh/material resources. | Can be quiesced by waiting for `_build_finished` flag; the hub's merge runs on a different village instance, so freeing the CS village does not directly stop it. | Hub merge starts ~1 s after hub activation (backdrop build). It is disjoint from the CS village. |
| **VillageWorld `_ready()` build loop** | The CS village's `_ready()` was already completed before teardown (the village was instantiated and `_build_finished` set to true). | N/A — already finished. | The build loop runs synchronous slices under `LOAD_BATCH_FRAME_BUDGET_MS`. |
| **`StaticMeshBatcher.batch_incremental` calls** | The CS village's deferred merge (`_batch_static_geometry_deferred` at `village_world.gd:702-708`) holds a reference via `self` (the village Node3D). | Can be allowed to complete or cancelled by exiting early. | Hub-mode village uses `batch_incremental` with cadence 8; live-world batching uses default 256. |
| **Signals connected to VillageWorld nodes** | `_on_hub_nav_failed` connected in `_setup_gameplay_layer` (`village_world.gd:676`) — this is the playable world hook, NOT connected in hub_mode. | Disconnected by engine during scene swap (auto-disconnect). | No manual cleanup needed. |
| **RenderingServer / PhysicsServer resources** | ~14k GeometryInstance3D instances + colliders held by the village builders. | Released per-node during `free()` — engine-side, indivisible. | No GDScript counter exposes the split. |
| **SceneRouter `_prewarm_scene` / `_pending_packed`** | Holds prewarm state for the *destination* (PlayerHub), not the source. | Managed by router; no conflict. | Router prewarms PlayerHub while CS is still current. |
| **CharacterSelect `_loading_progress` polling** | Router polls `get_loading_progress()` on the live world so its bar tracks construction. | Can be read but not controlled from CS. | Phase 12E: no longer waits for hub village's full build. |

### 4.2 Key finding: The merge coroutine is the sharp edge

The CS village's deferred merge (`_batch_static_geometry_deferred` at `village_world.gd:702-708`) is an `await get_tree().process_frame`-based coroutine. If the village Node3D is freed while this coroutine is suspended:

- The coroutine's `self` (the village Node3D) becomes invalid.
- Godot's `free()` destroys the node and all children recursively and *immediately* — there is no yield point inside `free()` to let the coroutine gracefully exit.
- Any subsequent `await get_tree().process_frame` inside the coroutine will either no-op or crash depending on `is_inside_tree()`.

**Therefore, any incremental cleanup must either:**
1. **Quiesce the coroutine first** — wait for it to complete or exit cleanly before beginning destructive work, **or**
2. **Free the village in a way that the coroutine's next `await` is a no-op** (e.g., check `is_instance_valid(self)` at the top of each iteration), **or**
3. **Pre-empt the coroutine by releasing its hold** (e.g., set a flag the coroutine checks).

Since `free()` is indivisible from GDScript's perspective, option 1 (quiesce) or 3 (flag-based cancellation) is required. Option 2 is risky because the coroutine may access `self` on its next resume.

### 4.3 Scene ownership

- **SceneTree** owns the swap; there is no pending-free concept today.
- Any deferral needs an owner that outlives CS — the **router (autoload)** is the natural candidate, holding the detached village with `is_instance_valid` guards and flush-on-next-swap.
- The router's `_perform_change` runs on the main thread inside the engine flush; it does not yield. Any village held by the router would be freed at the next swap.

---
## 5. Designs Evaluated: A, B, and C

### Design A — Recursive leaf-up destruction

- **Approach:** Build a deterministic list of all descendants. Process children before parents. Destroy a limited amount of work per frame (e.g., by node count or time budget). Destroy the root only after descendants are safely released.
- **Node lifecycle correctness:** ✅ If the list is built once (snapshot of `get_children()` at start) and parents are freed after children, Godot's `free()` will destroy children first recursively. However, `free()` on a parent also frees all children — so "children before parents" means we must `remove_child` + `free()` each child individually before freeing the parent, **or** only free leaf nodes and let the root's `free()` handle the rest (which is what happens today atomically).
- **Parent-child dependencies:** ✅ The village subtree has no per-node scripts with exit callbacks (Phase 15B confirmed: only the root village has `_exit_tree`, and its hub_mode branch is trivial). No signal connections exist on builder nodes.
- **`owner` and scene ownership:** ⚠️ `owner` is null for all nodes (they are instantied via `PackedScene.instantiate()`, not `owner=owner`). No ownership chain to exploit.
- **`queue_free` vs `free`:** ⚠️ `queue_free` defers free until the next process frame — this would *not* reduce the spike; it would merely spread the same total cost over multiple frames, which is the goal, but `queue_free` on the root still triggers a full recursive free on the next process frame unless each child is individually `queue_free`d first.
- **Signal disconnection:** ✅ No GDScript signals on builder nodes; only the root's `_exit_tree` (hub_mode branch, trivial).
- **RenderingServer/PhysicsServer cleanup:** ⚠️ Included inseparably in per-node cost. No GDScript counter exposes the split.
- **Coroutine cancellation and stale references:** ⚠️ The in-flight deferred merge coroutine must be handled separately. If we free leaves first, the coroutine still holds `self` reference and may crash on resume.
- **Memory retained while cleanup is in progress:** ✅ Each `free()` releases the node's Resources immediately; meshes/materials shared with the hub's own village instance survive on the hub's references (verified by Phase 15B: "The in-flight deferred merge of the CS village (hub_mode) abandons cleanly at its next `_slice_wait` validity check when freed").
- **Risk of duplicate or skipped deletion:** ✅ If we build the descendant list once and process each node exactly once, there is no risk of double deletion. Skipped nodes only occur if the list is stale, which a one-shot snapshot avoids.

**Verdict:** Partially viable for leaf-only cleanup, but the merge coroutine must be quiesced or cancelled first. Pure leaf-up without coroutine handling is unsafe.

---
## 6. Design B — Time-budgeted cleanup

- **Approach:** Process a cleanup queue on the main thread. Check elapsed time frequently. Yield after the configured cleanup budget is reached (e.g., 2 ms, 4 ms, 6 ms). Resume from the exact next pending node on the next process frame.
- **Node lifecycle correctness:** ✅ Same as Design A for the destruction order, but with an explicit time budget per frame, guaranteeing no single frame exceeds the budget.
- **Parent-child dependencies:** ✅ Same as Design A. The budgeted approach naturally handles the "destroy a little, yield, repeat" pattern.
- **`queue_free` vs `free`:** ✅ Using `queue_free` on each child/leaf first, then the root, spreads the cost. Godot processes `queue_free` calls at the end of the process frame, so each frame's cost is bounded by the number of nodes queued.
- **Signal disconnection:** ✅ Same as Design A — no action needed.
- **RenderingServer/PhysicsServer cleanup:** ✅ Same per-node cost, but spread across frames. The per-node cost ≈6.5 µs normal load; budgeting 2 ms/frame ≈ 300 nodes/frame at normal load.
- **Coroutine cancellation and stale references:** ⚠️ The deferred merge coroutine still runs on the village Node3D. If the village is freed incrementally, the coroutine's `self` becomes invalid partway through. The coroutine must check `is_instance_valid(self)` or a cancellation flag at the top of each iteration.
- **Memory retained while cleanup is in progress:** ✅ Each frame releases a batch of nodes; Resources are freed as references drop. Shared meshes/materials survive on hub references until the hub village is built.
- **Risk of duplicate or skipped deletion:** ✅ The queue is processed once; no risk of double deletion if the snapshot is taken once at the start.

**Verdict:** Viable, **but only if the merge coroutine is quiesced or cancelled before cleanup begins, or if the coroutine checks `is_instance_valid(self)` at each iteration.** The time budget naturally bounds per-frame cost.

---
## 7. Design C — Hybrid cleanup

- **Approach:** Quiesce the VillageWorld first (wait for merge coroutine to complete or be cancelled), then build a safe dependency-aware cleanup order, then process cleanup using a small time budget, then release the root after all required descendants are processed.
- **Node lifecycle correctness:** ✅ Most correct approach — quiesce first eliminates the coroutine risk.
- **Parent-child dependencies:** ✅ After quiescence, the dependency order is trivial (children before parents).
- **`queue_free` vs `free`:** ✅ Same as Design B after quiescence.
- **Signal disconnection:** ✅ Same as Design A.
- **RenderingServer/PhysicsServer cleanup:** ✅ Same as Design B, but with guaranteed quiescence first.
- **Coroutine cancellation and stale references:** ✅ Quiescing the coroutine (waiting for it to exit or checking a flag) eliminates the stale-reference risk entirely.
- **Memory retained while cleanup is in progress:** ✅ Same as Design B, but with a known quiesced point.
- **Risk of duplicate or skipped deletion:** ✅ Same as Design A after quiescence.

**Verdict:** Most safe approach, but requires a quiescence mechanism for the merge coroutine. Without quiescence, it degrades to Design B with added complexity.

---
## 8. Asynchronous Loading-Window Investigation

### 6.1 Production sequence: START → PlayerHub load → swap

```
START (CharacterSelect._on_start_pressed)
  → GameState.set_profile(name, character) (:345)
  → GameState.save_progress() (:349)
  → SceneRouter.goto_scene_faded(HUB_SCENE) (:351)
    → goto_scene_async (:125, :335)
      → threaded load of PlayerHub scene
      → loading card polls destination readiness (_poll_finishing, :608)
  → _perform_change.call_deferred() (:548) — queued until engine idle
  → _perform_change flush (:728)
    → change_scene_to_packed(packed) (:735)
      → engine: old scene freed recursively + new scene instantiated
      → PlayerHub._ready runs — all inside one flush
```

### 6.2 When does PlayerHub loading begin?

- PlayerHub `_ready` begins immediately after `change_scene_to_packed` completes (step 3 above).
- `_ready` sets `_defer_heavy_builds = true` (windowed) and schedules `_build_portrait_avatar()` (one frame wait) and `_build_showcase_avatar()` (two frame-counter wait, Phase 15A).
- `_schedule_village_prewarm()` and `_start_village_backdrop()` are called at the end of `_ready` (:191-192).
- `_start_village_backdrop()` shows the illustrated fallback and calls `call_deferred("_build_backdrop_deferred")` (:252).
- `_build_backdrop_deferred` waits up to 600 frames for the village prewarm to finish, then calls `_build_village_backdrop()` which instantiates the VillageWorld in hub_mode (:255-273).

### 6.3 When is the destination known-good?

- The loading card hides after `_poll_finishing()` confirms the destination has built and rendered its first frames (:608-661 in scene_router.gd).
- `_poll_finishing` polls `is_scene_prewarmed` and checks the destination's `_build_finished` flag.
- For the hub village, `_build_finished` is set when `_ready()` completes its full build loop (including the sliced batch phase).
- The village prewarm at the title screen (`SceneRouter.prewarm_scene(VILLAGE_WORLD_SCENE)`) runs *before* CharacterSelect starts, so by the time `_obtain_village_scene()` runs in CharacterSelect, the village scene is already prewarmed and can be loaded quickly.

### 6.4 Can the outgoing VillageWorld begin quiescing before the scene swap?

**Yes, but only if the hub load is known-good.** The key constraint:

- If we begin slicing the CS village free *before* the hub threaded load is confirmed loaded, and the hub load fails, the failure path (`_on_scene_change_failed` at `CharacterSelect.gd:314`) re-enables START but the 3D backdrop is gone — CS remains current with no backdrop.
- The mitigation: begin slicing **only after** the hub threaded load reports loaded, by polling `ResourceLoader.load_threaded_get_status` for the hub path from within CS.

### 6.5 Can cleanup progress while the loading overlay remains visible?

- The loading overlay (fade transition card) is visible throughout the async load and the deferred flush.
- If the village is detached from its SubViewport and made invisible (`visible = false` recursively), it will never render (ViewportContainer gone with CS shell, or holder sets `visible=false` recursively) — no visible artifact if detached before swap completes its first present.
- The card hides after destination ready frames (`scene_router.gd:629-661`). A deferred village kept invisible under the router is never rendered — no visible change in practice.

### 6.6 Can SceneRouter wait for cleanup without introducing deadlock?

- SceneRouter's `_perform_change` is a single flush — it does not yield. It cannot wait for external cleanup without blocking the engine swap.
- Any deferred cleanup must happen **before** `_perform_change` or **after** the swap, held by an owner (the router).
- Router-held post-swap deferral was rejected in Phase 15B analysis (H1-b): needs a batcher cancel API to quiesce the CS merge — larger blast radius.

### 6.7 What happens when the destination load fails?

- `_on_scene_change_failed` (`CharacterSelect.gd:314`) fires if `goto_scene_faded` returns false or the async load fails.
- It re-enables START, shows feedback "Could not continue — please tap START again."
- The 3D backdrop is gone; CS remains current with a flat illustrated fallback.
- **Risk:** if village slicing began before the load was known-good, the failure path loses the backdrop entirely.

### 6.8 What happens when another navigation request supersedes the transition?

- SceneRouter is supersession-locked: `_is_changing` flag prevents new changes while a transition is in progress.
- Rapid BACK/START mashing is already router-locked; frees pile up but are bounded by the lock.

### 6.9 Cancellation/retry safety

- If the original CharacterSelect scene is lost (e.g., village freed and swap failed), a retry re-instantiates CharacterSelect from the title screen's prewarmed village scene, restoring the full village. The learner's name and character choice are preserved in GameState.

---
## 9. Final Feasibility Verdict

**CONDITIONALLY FEASIBLE**

The incremental village cleanup is technically feasible **only if** the following conditions are met:

1. **Load-success gate:** Village slicing only begins after the hub threaded load is confirmed loaded (poll `ResourceLoader.load_threaded_get_status` for the hub path from within CharacterSelect). This protects the failure path.
2. **Coroutine quiescence or guard:** The in-flight merge coroutine (`_batch_static_geometry_deferred`) either completes, is cancelled via a flag, or checks `is_instance_valid(self)` at each iteration. Without this, incremental freeing of the village Node3D while the coroutine holds `self` risks invalid access.
3. **Invisible + detached:** The village must be set `visible = false` recursively and removed from the SubViewport before slicing begins, so it does not render during the transition card period.
4. **Leaf-up destruction order:** Process children before parents; free the root last. This matches Godot's `free()` behavior and ensures no skipped nodes.
5. **Time budget per frame:** A configurable budget (e.g., 2–4 ms/frame) spreads the ~110 ms teardown cost over multiple frames, reducing the swap-frame spike.
6. **Router ownership of detached village:** The SceneRouter (autoload) holds the detached village until the next swap, with `is_instance_valid` guards and flush-on-next-swap. This prevents orphaned nodes.

**Without condition 1 (load-success gate), the design is unsafe:** the failure path loses the 3D backdrop.

**Without condition 2 (coroutine guard), the design is unsafe:** stale reference to the village Node3D in the merge coroutine.

**With all conditions met:** The teardown cost (≈110 ms normal load) is moved from the swap frame to the loading-card window, which is invisible to the learner. The swap frame becomes ready+render only, improving the "first-frame hitch" feel.

**Overall assessment:** H1-a is the smallest safe implementation. It requires changes to `CharacterSelect._on_start_pressed` and `CharacterSelect._ready` (load-status polling) plus a new cleanup utility in `scripts/tools/` (not production code). H1-b (router-held deferral) and H1-c (one-frame deferral) are either larger blast-radius or merely relocate the spike.

---
## 13. Files Created and Explicitly Untouched

### Created (this phase only):
- `docs/PHASE15C_INCREMENTAL_CLEANUP_FEASIBILITY.md` (this report)
- No production scripts, scenes, or assets modified.

### Explicitly untouched (hash-verified):
- `scripts/gameplay/village_world.gd` (`5C052E34…`) — S1 cadence 8; hub passes 8; live-world batching default 256.
- `scripts/gameplay/static_mesh_batcher.gd` (`D531B04F…`) — default cadence 256; no adaptive batching.
- `scripts/ui/player_hub.gd` (`5597F4BA…`) — H2 showcase wait only; `_defer_heavy_builds` unchanged.
- `scripts/ui/CharacterSelect.gd` (`EEB48D01…`) — unchanged.
- `scripts/ui/CharacterSelect.tscn` (`F55CC8ED…`) — unchanged.
- `scripts/autoload/scene_router.gd` (`F3C2503C…`) — unchanged.
- `scripts/gameplay/player/player_3d.gd` (`0718546E…`) — unchanged.
- `scripts/gameplay/philippine_farm.gd` (`AA1B3E60…`) — protected.
- `PlayerHub.tscn` (`5455AF1B…`) — unchanged.
- `CharacterSelect.tscn` (`F55CC8ED…`) — unchanged.
- `project.godot` — unchanged.
- Production save: 8 237 bytes, SHA-256 `27F4D166E5CE8ED0B9207464E01B9ABE44AA00EBF7D6615754CF0FDD6B9D36BB`, mtime 2026-12-14 15:08:43 — identical.

**Worktree:** 533 entries (only the new report file added by this phase; all prior entries preserved from Phases 15A/15B).

---
## 14. Production Save Integrity

Before: 8 237 bytes, SHA-256 `27F4D166E5CE8ED0B9207464E01B9ABE44AA00EBF7D6615754CF0FDD6B9D36BB`,
mtime 2026-12-14 15:08:43. After all phases (15A, 15B, 15C): **identical**. All runs isolated
(`__test_saves__/phase15a_*/`, `__test_saves__/phase15b_*/`, `__test_saves__/phase15c_*/`).

---
## 15. Android Validation Status

**ANDROID VALIDATION: NOT RUN — NO DEVICE ATTACHED.**

Desktop measurements are the only data available. Hypotheses only:
- Per-node free cost scales with CPU speed; 16 806-node teardown likely multiplies on
  Helio A22-class hardware (plausibly several hundred ms).
- SubViewport RT release on mobile GL may also synchronize more than desktop.
- Incremental cleanup's benefit (moving ~110 ms from swap frame to loading-card window) is
  independent of device speed — the card is always up during the async load window.
- No device numbers exist; do not extrapolate the desktop figures into guarantees.

---
## 16. Files Changed Across All Phases

| Phase | File | Change |
|---|---|---|
| 12F | `scripts/gameplay/static_mesh_batcher.gd` | Added `append_check_every` param (default 256) |
| 12F | `scripts/gameplay/village_world.gd` | Hub call passes `8` instead of default |
| 13 | `scripts/tools/phase13_forensic_probe.gd` | Dev replica with cadence 256→8 |
| 14 | `scripts/gameplay/static_mesh_batcher.gd` | S1 cadence condition; hash `D531B04F…` |
| 14 | `scripts/gameplay/village_world.gd` | Hub call passes `8`; comment added; hash `5C052E34…` |
| 14 | `scripts/tools/phase12e_pipeline_probe.gd` | Pipeline probe |
| 15A | `scripts/ui/player_hub.gd` | H2: showcase frame-counter wait (`5597F4BA…`) |
| 15A | `scripts/tools/phase13_forensic_probe.gd` | Updated Player3D detection |
| 15A | `docs/PHASE15A_H2_REPORT.md` | New |
| 15B | `scripts/tools/phase15b_teardown_probe.gd` | Dev teardown probe |
| 15B | `scenes/tools/phase15b_teardown_probe.tscn` | New scene |
| 15B | `docs/PHASE15B_TEARDOWN_FORENSIC_REPORT.md` | New |
| 15C | `docs/PHASE15C_INCREMENTAL_CLEANUP_FEASIBILITY.md` | **This report** (read-only analysis only) |

All changes limited to explicitly listed files. No production scripts or scenes modified in Phase 15C.

---
## STOP — Awaiting Explicit Approval

This feasibility study is complete. **No production changes have been made.** The recommended minimal H1 (H1-a) is a proposal only, requiring explicit approval before any production implementation.

**Next step:** If the user approves H1-a implementation, it would modify only `scripts/ui/CharacterSelect.gd` (the `_on_start_pressed` and potentially `_ready` methods) and add a dev-probe utility in `scripts/tools/`. All other production scripts/scenes/assets remain untouched.

**Feasibility verdict: CONCONDITIONALLY FEASIBLE** — H1-a recommended pending device evidence.

STOP — awaiting explicit approval before any H1 implementation.