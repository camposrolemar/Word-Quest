# Village entry performance

This note records the measured work behind the Player Hub -> `VillageWorld` entry
optimisation. It is deliberately separate from the art/design notes so the numbers can be
re-checked without reading the whole village commentary.

Everything below was measured on a **desktop Windows run at 1280 x 720 with the GL
Compatibility renderer**. No physical Android device was attached during this pass
(`adb devices -l` returned no device), so Android numbers are still unmeasured. The APK
built from this change is for separate device verification, not evidence that the same
timings apply there.

## What used to happen

`PlayerHub` called `SceneRouter.goto_scene(VillageWorld.tscn)` from the button handler.
That call did the full `ResourceLoader.load()` synchronously on the main thread, then
deferred the actual scene change. The learner therefore waited inside the button press
before any loading feedback could paint.

The village then built itself in `_ready()`: ground, meadow grass, NPCs, seven locations,
HUD, and a static-mesh batch that walked the authored tree and merged hundreds of
surfaces.

## Measured desktop baseline (before the async work)

| Measure | Baseline |
|---|---:|
| Press -> first interactive frame | 2935.5 ms |
| Press -> synchronous load returned | 1416.8 ms |
| Load returned -> scene ready / first world frame | 1508.7 ms |
| Static batch inside `_ready()` | 573.3 ms (with debug instrumentation) |
| Steady draw calls | 510.2 |

Phase totals from that run were about 417 ms of non-batch `_ready()` work plus the 573 ms
batch; the rest of the 1508 ms was the first village frame. The synchronous load was the
single largest removable block.

## What changed

1. **Background prewarm.** `SceneRouter.prewarm_scene(path)` starts
   `ResourceLoader.load_threaded_request(..., true)` while the Player Hub is still live.
   The finished `PackedScene` is held in `SceneRouter` until `goto_scene_async()` asks for
   it. The hub starts this 0.2 s after it becomes current, with a `Timer` child so a quick
   exit cannot resume a coroutine on a freed node.
2. **Async transition with progress.** `SceneRouter.goto_scene_async(path, progress)` joins
   an existing prewarm or starts one, reports 0..1 progress, keeps
   `is_changing_scene()` true for the whole load, and calls
   `change_scene_to_packed()` only when the PackedScene is ready. The original synchronous
   `goto_scene()` remains and is used as a fallback if the threaded request cannot start.
3. **Real loading card.** The hub builds a hidden parchment loading card once, then shows
   it on the Play press with a progress bar, percentage, and three status lines. Because the
   card is already laid out, pressing Play does not add UI construction to the frame being
   optimised.
4. **Cheaper batching.** `StaticMeshBatcher` caches each material class's storage-property
   names instead of calling `get_property_list()` for every material during gather, and
   counts triangles from index/array sizes instead of copying vertex arrays. The merge now
   produces **one ArrayMesh per authored root** (six meshes) instead of one MeshInstance3D
   per material group (69 nodes). Draw calls stay effectively unchanged because the
   surfaces still use their own materials.
5. **Comment migration.** Long commentary moved to `docs/VILLAGE_WORLD_DESIGN.md`. This is
   a source-navigation improvement, not the main fix: the isolated parse saving was about
   59 ms once dependencies were warm.

## Measured desktop results (same probe, same 1280 x 720 window)

### Warm prewarm (learner waits on the hub, then presses Play)

| Measure | Result |
|---|---:|
| Press -> first interactive frame | **1120.9 ms** |
| Press -> scene ready / first world frame | 1111.3 ms |
| Village `_ready()` | 700.9 ms |
| First village frame (derived) | ~410 ms |
| Router dispatch | 3.0 ms |
| Post-ready frame interval | 9.6 ms |
| Static batch inside `_ready()` | 409.5 ms |
| Steady draw calls | 511.1 |

`_ready()` measured 695-753 ms across the instrumented runs (700.9 ms in the final
windowed run). The remaining approximately 0.41 s is the first village frame: texture
upload and shader compilation for the materials the camera now sees. That work is real; it
is not hidden by the loading card. The probe's `press_to_scene_ready_ms` includes that
first frame because `_await_scene` resumes on the process frame after `_ready()` and after
the frame has been drawn.

### Subsequent entry (back to the hub, then Play again)

| Measure | Result |
|---|---:|
| Press -> first interactive frame | **748.4 ms** |
| Press -> scene ready / first world frame | 739.5 ms |
| Village `_ready()` | 630.3 ms |
| First village frame (derived) | ~109 ms |
| Static batch inside `_ready()` | 427.5 ms |
| Prewarmed before press | true |

The second arrival is faster because the engine has already uploaded the village textures
and compiled the shaders it needs. The ResourceLoader cache also means the second prewarm
does not read the PackedScene from storage again, but `_ready()` and the batch still run.

### Immediate press (learner presses Play before prewarm finishes)

| Measure | Result |
|---|---:|
| Press -> first interactive frame | **2481.6 ms** |
| Async load dispatch | 1386.3 ms |
| Load -> scene ready / first world frame | 1085.7 ms |
| Static batch inside `_ready()` | 419.0 ms |
| Steady draw calls | 511.1 |

This path still saves about 0.45 s against the baseline, but the learner waits for the
threaded load. The difference from the prewarmed path is the value of starting the load
while the hub is on screen. That run reported `village_prewarmed_before_press=false`, so
it measured the real no-prewarm path rather than a cached one.

### Batcher-only comparison

The batch change alone reduced the windowed batch from about 573 ms with instrumentation
to about 400-428 ms, and the headless batch to about 153-157 ms. The property-name cache
cut gather to roughly 90 ms. The per-root mesh grouping reduced 69 batched
`MeshInstance3D` nodes to six without changing material assignment or draw-call count.

## What was preserved

- Village layout, buildings, props, NPCs, player rig, animations, joystick, camera,
  collisions, jump, interactions, activity overlay, progression, save/load, and keyboard
  support were not changed.
- GL Compatibility remains the renderer.
- The batcher still hides originals rather than deleting them, so authored geometry,
  collision shapes and navigation tests keep their nodes.
- `SceneRouter` still validates paths and still has the synchronous API for every existing
  caller. The return-host path is untouched.
- The loading card adds no new interactive targets, keeps the existing Play button at its
  88 x 88 minimum, and uses the existing parchment / wood / green palette.

## How to reproduce

Windowed (real renderer, 1280 x 720):

```powershell
& "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
  "res://scenes/tools/transition_probe.tscn"
```

Immediate press (no prewarm wait):

```powershell
& "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
  "res://scenes/tools/transition_probe.tscn" -- --wait-frames=8
```

Second entry in the same process:

```powershell
& "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
  "res://scenes/tools/transition_probe.tscn" -- --second-entry
```

The probe prints one `TRANSITION_JSON=` line. `static_batch_ms` comes from
`StaticMeshBatcher.last_batch_ms` and `village_ready_ms` from
`VillageWorld.last_ready_ms`. The per-phase `VWPROF` prints used while locating the cost
were temporary and are not shipped.

Headless API regression:

```powershell
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
  --quit-after 2400 "res://scenes/ui/test_3d_transition_harness.tscn"
```

Full suite:

```powershell
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
  --script res://scripts/tests/run_tests.gd
```

## Remaining limits

- Android remains unmeasured. The phone's storage read speed, ETC2 texture upload, and
  lower GPU throughput will change the split between load, `_ready()` and first-frame
  upload.
- The first frame after `_ready()` is still dominated by engine-side texture/shader work.
  Reducing that would mean changing texture formats or warming the actual render pipeline,
  both of which are larger decisions than this pass.
- The prewarm holds the village `PackedScene` and its resources in memory while the hub is
  visible. That is the intended trade for a fast entry; it is not a second live village
  instance.
