# Phase 3.3 — Android Validation, MultiMesh Renderer Investigation & VRAM Audit

> **Android validation remains PENDING.** No physical Android device was available
> in this environment (`adb devices` returns an empty list). Everything below that
> is measured was measured on the Windows desktop (GL Compatibility, 1280×720).
> Nothing in this report should be read as an on-device result.

## 1. Executive Summary

Three evidence-driven outcomes:

1. **MultiMesh shading divergence — root-caused.** The Phase 3.2 rejection stands
   for arbitrary transforms, but controlled experiments now map the exact safe
   boundary: divergence occurs only when an instance combines **rotation with
   non-uniform scale** (normal-matrix direction divergence in the Compatibility
   renderer). Axis-aligned, cardinal-yaw, uniform-scale, and sx = sz cylinder
   instances are pixel-identical (0.000%). A safety-filtered farm conversion
   (1,906 instances, 35 groups) shipped on that basis, capture-verified at noise
   level (median 0.088% of pixels differ, vs 3.9% for the unsafe full conversion).
2. **Texture VRAM audit → recompression shipped.** 11 used textures (hat set,
   Kenney leaves, title backgrounds) were imported uncompressed (mode 0): switching
   them to the project's VRAM-compressed path (mode 2, the same setting the village
   kit already uses — *not* mode 3, which this importer resolves to a single raw
   .ctex) cut estimated texture residency from 302 MB to 186 MB if all were loaded,
   at capture-noise visual cost (median 0.032%, worst foliage shot 1.4%).
3. **Farm-entry spikes attributed:** sporadic single frames from first-use uploads
   and machine noise along the whole route; no periodic farm mechanism exists in
   continuous-walk profiling, before or after conversion.

Export workflow validated: a signed 142 MB debug APK builds headlessly from the
existing preset. It cannot be installed or profiled without a device.

## 2. Current Production Baseline (Phase 3.3 start, desktop)

Headless probe: cold `_ready` 1,588–2,999 ms across runs (machine-load dependent;
batch 1,074 ms sync headless), warm `_ready` 481–946 ms, warm batch 46–88 ms;
18,372 nodes / 15,669 meshes (drifted +169 nodes vs 3.2 final — external
dirty-tree school-builder evolution between phases, bisected in 3.2 and unchanged
by 3.3 work); 1,093 colliders; 514 visible surfaces; windowed video memory
≈ 237 MB; spawn draw-call snapshot 612. Settled legs (3.1 final, lighter load):
walk p95 18.4 ms, farm p95 17.4 ms — see 3.1/3.2 reports. Save: sync write
3.4–13 ms depending on AV load (bak-copy safety included), deferred dispatch
0.65 ms at gameplay cadence, both verified by `test_async_save` (passing).

## 3. Android Device Information

None available. `adb devices` → empty list (daemon starts, no devices/emulators).
Device model / Android version / screen / RAM / chipset / driver: **not measured**.

## 4. Physical Android Test Results

**Not performed — no device.** What was prepared and verified instead:

- Export preset `Android` exists (arm64-v8a + x86_64, signed, immersive mode,
  icon set) and **exports successfully headlessly**: `wordquest-debug.apk`,
  142 MB, apksigner-verified (debug key). One pre-existing cosmetic issue:
  export logs compile errors for `scripts/preview/swim_qa/*` dependent scripts —
  the export still completes; worth a separate cleanup ticket, unrelated to 3.3.
- The performance probe is device-ready: run windowed on device with
  `-- --test-save-dir=user://__test_saves__/perfprobe/device1` (plus optional
  `--scaling=<x>` override added in 3.3) and it prints startup/settle timings,
  per-leg p50/p95/p99/max with >16.67/>33.33/>50 ms counts, node/mesh/collider
  counts, and save-write timings.
- Mobile 3D scaling default already in place (`scaling_3d_scale = 0.85` under
  `OS.has_feature("mobile")`, from 3.2).

## 5. MultiMesh Renderer Investigation

Controlled sequential-capture A/B (identical transforms/materials/camera/lighting;
MeshInstances freed, MultiMesh shot in the same session), pixel-diff vs the
MeshInstance shot:

| Variant | Pixels >8/255 | Mean diff | Max |
|---|---|---|---|
| Axis-aligned, uniform | 0.000% | 0.000 | 0 |
| Axis-aligned, non-uniform | 0.000% | 0.000 | 1 |
| Yaw-only, uniform | 0.000% | 0.000 | 0 |
| Full rotation, uniform | 0.000% | 0.000 | 0 |
| Full rotation, uniform, per-vertex material | 0.000% | 0.000 | 0 |
| Dense overlapping cluster, uniform | 0.000% | 0.000 | 0 |
| Yaw-only, non-uniform (boxes) | 0.703% | 0.140 | 33 |
| **Full rotation × non-uniform** | **4.915%** | **0.891** | **78** |
| Yaw cylinders, scale (r, h, r) | clean (diff identical to boxes-only run) | — | — |

**Mechanism:** divergence appears exactly when rotation and non-uniform scale
combine — the Compatibility MultiMesh path transforms normals without the
inverse-transpose correction the per-instance path applies, so normal *directions*
skew under shear-like matrices. Every direction-preserving case (uniform scale;
axis/cardinal alignment; cylinders with sx = sz, whose radial/cap normals are
direction-preserved under both transforms) is pixel-identical. This fully explains
the Phase 3.2 farm results (crop leaf segments are arbitrary-rotation ×
non-uniform — the unsafe cell).

## 6. Normal and Shading Analysis

Array-level checks (3.2) already showed `append_from` preserves normals/tangents
to ≤0.01° — the defect is at draw time in the MultiMesh vertex path, not in data.
Per-vertex material shading made no difference (0.000% in both paths), ruling out
lighting-mode as the lever. There is no project-side fix short of avoiding the
unsafe transform class; the safe-subset rule below is the containment.

**Shipped conversion (safe subset only):** `PhilippineFarm._multimesh_primitives`
now converts only instances passing `_multimesh_safe`: cylinders with sx ≈ sz
(any rotation), boxes with uniform scale or cardinal basis, spheres with uniform
scale. Result: 35 groups, Farm 7,514 → 5,643 nodes (−1,871; 1,906 instances),
scene 18,372 → 16,670 nodes; colliders, crop pivots and metadata untouched
(primitives were visual leaves under tagged pivots). Farm captures vs the
pre-conversion set: **median 0.088% pixels differ** (capture noise ≈ 0.03–0.25%),
worst shot 0.69% (butterfly timing) — vs 3.9% median / 17% worst for the unsafe
full conversion in 3.2. `test_philippine_farm` updated to count MultiMesh-carried
instances toward zone minimums (same thresholds, representation-aware) and passes.

Draw-call note: spawn snapshot 612 → 651 (+35 group draws, −1906 nodes removed
from per-frame instance sync). Frame times unchanged within noise (farm leg
p95 17.8 ms). The trade is accepted: node/build-time win, negligible draw delta,
zero visual delta.

## 7. Texture and VRAM Audit

96 imported rasters under `assets/`. Estimated residency if all loaded (ETC2
0.5 B/px where shipped, ×1.333 mips): **302 MB before, 186 MB after** this phase.
Runtime-measured video memory (windowed probe) ≈ 237 MB before (includes meshes
and only the resident subset of textures); the recompressed set is ~26 MB of that.

| Resource(s) | Size | Before | After | Recommendation taken |
|---|---|---|---|---|
| `hat_set_{seam,hat_felt,canvas,black_leather}.png` | 2048² ×4 | mode 0 raw, 4×21 MB est | **mode 2 → ETC2+S3TC, 4×2.7 MB .ctex** | ✅ recompressed (Boy's cap glb; near-flat felt/leather) |
| `Leaves_TwistedTree/NormalTree/GiantPine_C.png`, `Leaf_Pine.png` | 1024² ×4 | mode 0 raw, 4×4 MB | **mode 2 → ETC2** | ✅ recompressed (Kenney scatter/treeline foliage; capture-verified, worst shot 1.4% pixels) |
| `title_screen_background/title_reference_art/character_select_reference.png` | 1672×941 ×3 | mode 0 raw | **mode 2 → ETC2** | ✅ recompressed (painterly UI art, no cutout edges) |
| Village kit set (plaster, brick, wood trim…) | 2048² ×~59 | mode 2 with s3tc+etc2 dests, `vram_texture: true` | unchanged | already correct — this is also how mode 2 must be read (see below) |
| Character skins (Kenney 1024²) | 1024² ×~6 | mode 0 raw | unchanged | **kept raw deliberately**: player close-up texture, approved look |
| `T_RedBrick_BaseColor`, `Rocks_Desert_Diffuse` | 2048² | mode 0 raw | unchanged | no production references found; not resident — leave |
| App icon / landing art | 1254² | mode 0 | unchanged | launcher/UI source art; not a runtime cost driver |

Importer gotcha worth recording: in this Godot version, `compress/mode=3`
produced a *single raw* 16 MB .ctex for the hat felt (no compressed variants),
while mode 2 produced the dual s3tc+etc2 compressed dests. Mode 2 is the correct
VRAM path here; verified by dest-file listing after reimport.

## 8. First-Use Upload Investigation

Continuous sprint (gate → farm marker) with per-tick logging, run before and after
the MultiMesh conversion: spike frames (25–38 ms) are scattered along the entire
route (store approach, road, fence crossing, inside farm), p95 24.2 ms both times,
one >33 ms frame per run. No correlation with batch-install (precedes the walk),
no periodicity, no farm-specific mechanism. The modest fence-crossing density
increase coincides with marker prompt first-render and dense content entering
close frustum at sprint speed — first-use upload/compile class events, at machine
noise levels under AV load. Because the same resources do not re-spike on repeated
entry within a session (probe legs after the first are clean), and the loading
transition already covers first-render costs in real flows, **no prewarming was
implemented** — it would chase one-frame events at the cost of startup work, with
no repeatable measurement to justify it.

## 9. Mobile Rendering Scale Comparison (desktop proxy — NOT device data)

Probe legs at `scaling_3d_scale` 1.00 / 0.85 / 0.75 (same session, windowed):
walk p95 21.0 ms (0.85) → 19.1 ms (0.75); farm p95 18.0 → 17.5 ms. Desktop at
720p with ~650 draws is vertex/draw-bound, so scaling gains are small here and
**understate** the fill-bound mobile case — they do not justify dropping below
0.85. The shipped default stays **0.85 on mobile only**; desktop/editor unaffected.
Sharpness/readability at 0.85 vs 1.00 on the capture set is indistinguishable at
gameplay distances (sub-pixel foliage/text cost only); 0.75 showed visible softening
on sign text in captures and is not recommended without device evidence either way.
Final tuning belongs to the device pass (§16).

## 10. Implemented Changes

1. **`scripts/gameplay/philippine_farm.gd`** — `_multimesh_primitives()` sweep with
   the measured safety filter (cylinders sx≈sz; boxes uniform-or-cardinal; spheres
   uniform-only), called at the end of `build()`. 35 groups / 1,906 instances.
2. **`scripts/tests/test_philippine_farm.gd`** — zone mesh counts include MultiMesh
   instance counts (same minimums).
3. **Texture recompression** — `compress/mode 0 → 2` in 11 `.import` files (hat set
   ×4, Kenney leaves ×4, title/character-select backgrounds ×3), reimported;
   .ctex outputs now dual compressed variants (~6× smaller).
4. **`scripts/tools/perf_probe_village.gd`** — optional `--scaling=<x>` user arg for
   scale comparisons on desktop or device.
5. (From 3.2, unchanged this phase: mobile `scaling_3d_scale = 0.85`, farm palette cache.)

## 11. Before-and-After Measurements

| Metric | Before | After |
|---|---|---|
| Scene nodes | 18,372 | **16,670** (−1,702) |
| Mesh instances | 15,669 | 13,891 (−1,778 net; −1,906 converted to 35 MultiMesh groups) |
| Farm nodes | 7,514 | 5,643 |
| Visible surfaces (MeshInstance) | 514 | 510 (+35 MultiMesh draws) |
| Spawn draw-call snapshot | 612 | 651 |
| Cold `_ready` (headless) | 1,588 ms (load range to 3.0 s) | load-dominated; batch gather itself fell (fewer nodes to walk) |
| Texture est. residency (all-loaded) | 302 MB | **186 MB** |
| Farm leg p95 (windowed) | 17.4 ms | 17.8 ms (noise-equal) |
| Save sync / deferred dispatch | 3.4 ms / 3.1 ms rapid, 0.65 ms idle | unchanged (verified) |

## 12. Visual Preservation Results

Farm 28-shot capture set: median 0.088% pixels differ (noise floor; worst 0.69%
from wildlife timing), vs 3.9% median for the unsafe 3.2 prototype. Papaya,
cassava (seven-lobed), mango, coconut, banana, bamboo builds untouched — the sweep
only re-homes already-built primitive meshes under identical transforms/materials.
No crop metadata, layout, collider, or activity behavior changed (farm test green).

## 13. Regression Test Results

Full suite: **58 run, 53 passed, 5 failed** — identical pre-existing set
(theme 17, all-sessions 24, provenance 4, word-trail 6, nature collision exit 1
with the same 4 assertions). `test_async_save`, `test_title_navigation` (1,200-frame
budget from 3.1), `production_save_integrity` all PASS. `test_philippine_farm`
PASS (63 checks). School/furniture/stair verifiers PASS (run in the door-fix task;
school code untouched since). Headless `--import` and main-scene smoke clean;
`git diff --check` clean; `graphify update .` run.

## 14. Files Modified

- `scripts/gameplay/philippine_farm.gd` (MultiMesh sweep + safety filter)
- `scripts/tests/test_philippine_farm.gd` (zone counting includes MultiMesh instances)
- 11 texture `.import` files (hats ×4, Kenney leaves ×4, UI backgrounds ×3): `compress/mode=2`
- `scripts/tools/perf_probe_village.gd` (`--scaling=` arg)
- `docs/PHASE3_3_ANDROID_VALIDATION_REPORT.md` (this report)
- One-off diagnostic scripts (`tmp_mm_probe.gd`, `tmp_farmwalk.gd`) deleted after use.

## 15. Known Limitations

- **No Android device**: every number is desktop GL Compatibility under AV load.
  Mobile frame times, thermal behavior, and the 0.85 scaling benefit are unverified.
- Texture residency figures are estimates from import geometry (dimensions × format
  bpp × mips), not GPU-counter measurements; runtime video-memory monitor (237 MB)
  includes meshes and only resident textures.
- The MultiMesh safety rule is empirical (measured cells), not derived from engine
  source; treat the filter as necessary-and-tested, not proven-complete for
  untested transform classes (e.g., shear from non-uniform parent scales — the
  filter reads the composed global basis, which covers this).
- Export logs pre-existing compile errors for `scripts/preview/swim_qa/*` dependent
  scripts while still completing; exported-game behavior on device is unverified.

## 16. Recommendations for Phase 3.4

1. **Device pass (the actual Phase 3.4 gate):** install the 142 MB debug APK,
   run the probe legs + capture set on hardware, record device/Android/RAM/driver,
   thermals over a 10-minute session, and tune `scaling_3d_scale` (test
   1.0/0.9/0.85/0.75 against p95 and sign-text readability) from data.
2. **Fix or exclude the preview scripts** so exports log clean (`swim_qa` compile
   errors during export).
3. **Revisit remaining uncompressed textures only with device VRAM evidence**
   (skins stay raw by design; RedBrick/Desert rocks are unreferenced — candidate
   candidates for export exclusion, not recompression).
4. **School-side MultiMesh**: corridor rail posts (~160 cylinders, sx = sz) are
   safe by the same rule if device profiling shows build time matters there;
   furniture stays authored (verifier contract + non-uniform parts).
5. **Farm build time**: remaining ~5,000 authored farm meshes are the unsafe-cell
   majority (leaf segments). If a future Godot/compatibility fix lands upstream
   (per-instance normal correction), re-run the §5 matrix before touching this.

## Reproduce

```powershell
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tools/perf_probe_village.gd `
  -- --test-save-dir=user://__test_saves__/perfprobe/run1
& "C:\dev\godot\Godot.exe" --path C:\Maglambing-Word-Quest `
  --script res://scripts/tools/perf_probe_village.gd `
  -- --test-save-dir=user://__test_saves__/perfprobe/run2 --scaling=0.85
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --export-debug Android build/android/wordquest-debug.apk
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tests/run_tests.gd -- --test-save-suite=full
```
