# Graph Report - Maglambing-Word-Quest  (2026-12-15)

## Corpus Check
- 158 files · ~691,089 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 1664 file(s) not represented in the graph (top: .uid 445, .gd 433, .import 398)
- WARNING: 1664 of 2139 files seen (78%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 2476 nodes · 3202 edges · 261 communities (127 shown, 134 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 30 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `5180d2b6`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- VILLAGE_WORLD_DESIGN.md
- Asset Inventory — Cartoon 3D Migration
- (`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.
- 6.2 Verified content — reproduce exactly
- 3. Verified results
- layer are in the block inside the function.
- the cross clear above all of it.
- AGENTS.md — WORD QUEST: SECRET SENTENCE MISSION
- Village entry performance
- WORD QUEST: SECRET SENTENCE MISSION — MASTER ROADMAP
- out is what stops a "still walking" direction from being carried into the next scene.
- WORD QUEST — Cartoon 3D Prototype Report
- 9. Phase Mapping (detailed requirements → Phase 0–7)
- decides what is in the world.
- 4. Authoritative Phase Structure (Phase 0–7)
- Decision record — learner locomotion: run-only, or a free walk cycle?
- sure of it.
- 2. Files added or changed
- World-background pass — Stage 1 apron, Stage 2 ridge bands (accepted)
- Stage 1 repair pass — cottage silhouette, terrain, animation (this pass)
- location instead of pinning itself to a coordinate the layout has left behind.
- 7. Existing Project Architecture (preserve and build upon)
- Stage 4A — treeline optimization (crown-only proxy)
- restores the default, which is also how leaving a marker behaves.
- 10. Test Inventory
- Title Redesign Preview — Asset and License Record
- apron's rim -- a treeline laid out on the flat plane would sink into it.
- cannot leave the pad overlapping RUN/JUMP/ENTER or hanging off the canvas.
- rather than hand-typed, which is why the numbers in this file stay trustworthy.
- scene that owns it.
- 5. Game Design Requirements
- entrance check probes.
- nothing here is a mesh.
- the reference design language is explicit that signage is a wooden plank.
- the one hook where the parent still gets to speak first.
- toCsv
- 1 cm above the asphalt, which is enough to avoid z-fighting without reading as a raised slab.
- is a planted foot, and the ground speed itself would be a foot moving along with the body.
- already blocks the footprint.
- changes; the `Input` bindings and `_update_interaction()` are untouched.
- cue, the same way the reference art repeats the wooden signpost across the adventure map.
- it. That also makes a second call on the same instance a no-op.
- measure it, and the rim asks for the same two keys seventeen times.
- the plate still exactly 90 x 236 m, and a reach plus triangle budget on the whole apron.
- the seam's shading identical on both sides of it.
- still be placed on the drawn surface rather than on a plane through it.
- `segments = 64` and `rings = 10` is about 1,200 triangles -- one blended draw, cheap for Android.
- running off the top of it. The foot carries a small collider so the learner cannot stand inside it.
- 4.4 m south gate spans both the church door and the marker.
- a new bright hue.
- a pattern laid on the ground rather than as distance.
- a wall growing straight out of the plain.
- about the layout, so each of them filters through this rather than trusting its own geometry.
- `_add_solid_nature_collider()`, because the kit scenes themselves carry none.
- and every soft plant are deliberately absent: decorative ground cover must never block the learner.
- and the learner walks through its canopy.
- angle: every normal is `Vector3.UP`, so the sun treats the whole ring the way it treats the plate.
- approached head-on by a learner walking -z.
- apron's edge -- rather than from lightening toward the horizon, which only glows.
- as a child standing next to the KayKit adult-scale NPCs (2.28 m as imported).
- at one. The village is the only owner of this; the overlay is told an id and nothing else.
- because the samples past that are the eave board's own bottom edge, not the tile surface.
- beside the curb rather than a tuft growing out of it.
- bounds centre therefore lands its origin exactly on the wall head, as the cottage's does.
- build hands out the table it used rather than leaving the placement unmeasurable.
- building as the Church's 0.757 m eave on an 8 m wall.
- builds, with a little margin for leaves.
- cannot stand in a doorway now that the field covers the whole street.
- cantilever past each wall.
- case if the event reaches this far.
- clear of the play area instead of drifting toward it.
- clears nothing.
- collision-free; the medium rocks get a tight collider from `_add_solid_nature_collider()`.
- deep instead of being a single ring of trunks.
- desktop tester can click-and-hold the pad, so both sentences are true on their device.
- directional banding a product of sine waves produced in the first ground pass.
- doorway head, and it is 1.9 m above the learner's head as they walk under it.
- doorway was this file's own AABB collider, which filled the hole in.
- dropped on purpose -- see the triangle figures below and `_treeline_mesh()`.
- every ring further out is paler than the one in front of it.
- expected surface.
- form has to come from the silhouette and the colour, which is where haze puts it anyway.
- geometry applies here unchanged -- which is the reuse this stage is meant to prove.
- half-span, placed at 68% of the height so the silhouette reads as a cross rather than a plus.
- Integer harmonics again, so u = 0 and u = 1 agree and the ring closes without a step.
- `INTERACT_RANGE`, which would open the prompt on the first frame.
- is a hard edge, not a gradient across the roadway.
- is *inside* the shell -- see ROOF_6X8_RIDGE_TOP_Y.
- reaches the Church only after finishing the activity.
- its start normal times the radius, which is the only fact the sampler needs.
- keep the build code below readable.
- keeps the shoreline from reading as a drawn circle.
- learner avatar. Both share the same 23-bone rig and its 25 free clips.
- learner the way the first layout put the Church, the Farm and the School.
- leaving a seam along the top of the wall.
- looks like a forest; the cheaper tree looked like 48 saplings standing in a field.
- markers, spawn, NPCs and existing scenery. The batch casts no shadows and has no collision.
- meant not to have.
- measured samples in `ROOF_6X8_PROFILE`. Below the first sample the ridge is flat.
- measured, so "movement and animation are synchronised" is a number rather than a claim.
- move the camera, so only `camera_offset` matters here.
- named-node lookups and the layout verification tools keep working unchanged.
- origin, and a wall is 2.0 wide x 3.123 tall with its outer face 0.314 from its origin.
- the crests do not rise and fall in unison and the horizon does not read as one strip.
- screen-space fog pass on low-end Android (see the Stage 1 note in docs/PROTOTYPE_REPORT.md).
- which is what hides the rim behind a fold of land instead of leaving it on the skyline.
- rather than a machined oval.
- plate's vertex colours continuous across it, so there is no colour step where the meshes meet.
- which *is* readable headlessly and is derived from these transforms, so the two have to agree.
- to an empty horizon.
- the whole apron at 768 triangles, fine enough that the rounding reads as a curve.
- unambiguous outward normal to offset along; the rounding that matters is added by the outer rings.
- outside.
- tree, signpost, marker and entrance exactly where it was.
- roughly 4 px of rise and fall, 8 m at the far crest as roughly 7 px.
- the other primitives are handled so a later shape change cannot silently bypass the road check.
- same physics query as the buildings, without adding a layer or mask any other system has to know.
- the Farm beds, the markers, the spawn and the existing scenery.
- start on a shoulder at 5-12 m from the centreline, the rest anywhere in the open field.
- ratio against the same numbers.
- why the far ridge's blue-grey needs an albedo carrying more red than blue.
- Select, and it is reached through SceneRouter like every other production transition.
- Position, yaw and scale all come from one fixed seed, so the horizon is the same in every capture.
- than a fixed 47, which is what stops the horizon reading as a fence.
- Village World design notes
- the high end is set by the camera, not by taste.
- proportion for that reason, and because Stage 3 already found wider crowns read as flat blobs.
- table the plain is drawn from, so what is being hidden is float noise rather than metres.
- through the water; a desaturated tint keeps them reading as stones.
- the shell that is actually there rather than a triangle guessed from a wall-height constant.
- other tree and rock was already clear. Checked by `_nudge_solid_nature_clear_of_road()`.
- the whole ring whenever any part of it is on screen.
- road past them has to step around nobody.
- the 3.123 m wall head, instead of floating most of a metre up.
- them: a CharacterBody3D that never calls move_and_slide pushes nothing.
- shopfront is the one that needs it.
- that and filled the right third of its arrival frame.
- stays inside GL Compatibility.
- sill and the box have to land.
- protect; a child who taps HOME should get where they meant to go.
- restores the controls if SceneRouter rejects the request.
- request returns to the hub.
- step runs, instead of costing a frame of latency on the device that can least afford one.
- square store would not have exercised the roof choice at all.
- what makes a small shop read as a place people stop, rather than a shed in a field.
- swallow the door.
- rather than from the cottage's single triangle.
- the ridge is solid tiles.
- unchanged; the roof's pitch flattens by the same 13% and is reported as a deliberate consequence.
- outside that width.
- under either gable.
- so a rebuild or a repeated pass cannot stack a second collider on the same tree.
- system.
- that a confirmation screen would protect.
- release only has to clear the pad's own table to stop the learner.
- their StyleBox drop shadows are UI chrome, not 3D shadows, so they must stay untouched.
- build_graph
- Word Quest — Godot Architecture Graph (Stage 2 initial static index)
- 11. Milestone Tracker
- Project Stability Checkpoint — 2026-11-22
- Defect: TitleScreen settings/sound buttons below touch minimum at small landscape sizes
- Defect: Activity overlay hosts HomeActivitySelect.tscn where ActivitySession.tscn is expected
- Natural-Walk Checkpoint — 2026-11-22
- WORD_QUEST_UI_UX_QA_CHECKLIST.md
- WORD_QUEST_UI_UX_STANDARD.md
- WORD_QUEST_UI_UX_WORKFLOW.md
- Phase 3.0 — Whole 3D Village Performance Report
- Phase 3.1 — Complete Performance Stabilization Report
- Phase 3.2 — MultiMesh Evaluation, Farm-Entry Spikes, Android Readiness
- Phase 3.3 — Android Validation, MultiMesh Renderer Investigation & VRAM Audit
- charts.tsx
- index.ts
- package.json
- compilerOptions
- compilerOptions
- QA Log — Teacher Dashboard Revision
- .oxlintrc.json
- Word Quest — Teacher Dashboard
- 6. Educational Content Safeguards
- tsconfig.json
- cdp-blue-shots.mjs
- cdp-login-test.mjs
- cdp-remember-test.mjs
- App.tsx
- mockApi.ts
- App.tsx
- Session 8 Step 4 PLAY — Visual Enhancement Asset Manifest
- Session 8 Step 4 PLAY — Content Review (final_quest, 20 items)
- Environments and Lighting
- Performance optimization
- Level design
- Godot Animation (4.x)
- Godot Audio (4.x)
- Godot 3D Essentials (4.x)
- Audio buses & effects reference (Godot 4.7)
- Performance and Lifecycle
- Android and iOS Export
- Viewports, Safe Areas, and Touch
- Godot Mobile
- Word Quest QA & Regression
- Word Quest AI Development Team — Project Rules
- AnimationTree & Tween reference (Godot 4.7)
- Android
- Stretch Strategies
- godot-3d-essentials/LOCAL_NOTES.md
- godot-3d-gameplay/LOCAL_NOTES.md
- godot-animation/LOCAL_NOTES.md
- godot-audio/LOCAL_NOTES.md
- godot-mobile/LOCAL_NOTES.md
- level-design/LOCAL_NOTES.md
- performance-optimization/LOCAL_NOTES.md
- Word Quest AI Skills Guide
- 3D Animation Pipeline
- Audio design
- Rigging and Skinning Pipeline
- Word Quest Project Core
- Word Quest Mobile UI/UX Designer
- Word Quest 3D Environment Artist
- Word Quest Educational Game Designer
- Word Quest Game Director
- Word Quest Mobile Performance Specialist
- Word Quest Game Mechanics & Level Designer
- Word Quest Audio Specialist
- Word Quest Character & Animation Specialist
- 3d-animation-pipeline/LOCAL_NOTES.md
- audio-design/LOCAL_NOTES.md
- rigging-skinning-pipeline/LOCAL_NOTES.md
- godot_architecture_graph.py
- process_file_phase_b
- build_graph
- godot_architecture_query.py
- godot_scene_architecture_graph.py
- WORD QUEST Development Protocol
- HOME_LEARN_ASSET_MANIFEST.md
- Roadside Electrical Infrastructure
- PHASE 15D — H1-a INCREMENTAL CHARACTER SELECTION VILLAGE CLEANUP
- PHASE 12E — STARTUP / GAMEPLAY-ENTRY PERFORMANCE REPORT
- PHASE 12F — PLAYERHUB BATCH BUDGET A/B AND BATCHING PROFILE
- PHASE 13 — FORENSIC REPORT: HUB FIRST FRAME & SCHOOL CHUNK SPIKES
- PHASE 12G — ADAPTIVE PLAYERHUB BATCHING EVALUATION
- PHASE 14 — SCHOOL CHUNK: FINE-GRAINED TIME CHECKS (S1)
- PHASE 15A — H2: PLAYERHUB AVATAR BUILD DEFERRAL
- PHASE 15C — INCREMENTAL VILLAGEWORLD CLEANUP
- PHASE 15B — FORENSIC REPORT: CHARACTERSELECT TEARDOWN
- Word Quest Environment Budget
- Word Quest Blender Assets
- Word Quest Visual QA

## God Nodes (most connected - your core abstractions)
1. `useAppContext()` - 31 edges
2. `navigate()` - 30 edges
3. `Asset Inventory — Cartoon 3D Migration` - 25 edges
4. `(`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.` - 25 edges
5. `_s()` - 24 edges
6. `ProgressPage()` - 21 edges
7. `WordsPage()` - 21 edges
8. `LearnerDetailPage()` - 20 edges
9. `formatPercent()` - 20 edges
10. `EmptyState()` - 19 edges

## Surprising Connections (you probably didn't know these)
- `1. Analyzer scope and limitations` --references--> `load()`  [INFERRED]
  godot-graph/REPORT.md → scripts/tools/process_simulate_word_clips.py
- `1. Executive summary` --references--> `load()`  [INFERRED]
  godot-graph-stage3/REPORT.md → scripts/tools/process_simulate_word_clips.py
- `OverviewPage()` --calls--> `ChartArea()`  [EXTRACTED]
  teacher-dashboard-prototype/src/pages/OverviewPage.tsx → teacher-dashboard-prototype/src/components/charts.tsx
- `ActivityPage()` --calls--> `ChartBars()`  [EXTRACTED]
  teacher-dashboard-prototype/src/pages/ActivityPage.tsx → teacher-dashboard-prototype/src/components/charts.tsx
- `ProgressPage()` --calls--> `ChartBars()`  [EXTRACTED]
  teacher-dashboard-prototype/src/pages/ProgressPage.tsx → teacher-dashboard-prototype/src/components/charts.tsx

## Import Cycles
- None detected.

## Communities (261 total, 134 thin omitted)

### Community 0 - "VILLAGE_WORLD_DESIGN.md"
Cohesion: 0.00
Nodes (664): 0.02 m outside the wall, so the outline reaches it and no further., (0.24, 0.43, 0.19) renders (86, 217, 112), the apron's rim (0.255, 0.365, 0.215) renders (90, 181,, 0.45 puts the avatar at about 1.66 m, which matches the 1.7 m collision capsule and reads, 0.71 m clear of the ridge). Seated against the ridge and not at the gable's apex because the apex, 0.859 at |x| = 2.875), which is not a roof surface but the gable end's own rake boards. The shell, 11.2 x 11.4 m rectangle, not a 6 m ring: a 6 m circle cuts through the 8 x 8 m roof's 6.73 m, 121) -- which is right for the meadow but 10-20 % light out at the far rings, where the capture, 14 m tree ring, the Gymnasium's 12 m yard depth, the Cold Spring's 18 m tree ring -- do not (+656 more)

### Community 1 - "Asset Inventory — Cartoon 3D Migration"
Cohesion: 0.05
Nodes (40): 10.1 Stage 1 — the rounded apron, 10.2 Stage 2 — the hazy plain and two ridge bands, 10.3 Sky/ground colour, and fog stays off, 10.4 Verification, 10.5 Visual limits — stated, not glossed, 10. Procedural backdrop — Stage 1 apron, Stage 2 ridge bands, 11.1 Stage 3 — the forest edge, 11.2 Stage 4A — the crown-only proxy (+32 more)

### Community 2 - "(`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost."
Cohesion: 0.08
Nodes (25): Original line 2360, Original line 2390, Original line 2403, Original line 2428, Original line 2434, Original line 2443, Original line 2466, Original line 2502 (+17 more)

### Community 3 - "6.2 Verified content — reproduce exactly"
Cohesion: 0.18
Nodes (11): 6.2 Verified content — reproduce exactly, Church, Cold Spring — one verified seed, Farm, Gymnasium — verified 11-word CCVC list, Home — focus vocabulary (verified), Road — four approved sentence puzzles (verbatim), School — five approved ownership cards (verbatim) (+3 more)

### Community 4 - "3. Verified results"
Cohesion: 0.13
Nodes (15): 3.10 The activity round trip, 3.11 Regression suite — the round trip is now covered by a test, 3.12 Everything else still passes, 3.13 Stage 1 — the Sari-Sari Store, 3.14 Automated play-through — the avatar now walks the village in a test, 3.1 Renderer and device, 3.2 Learner avatar — Kenney `characterMedium`, 3.3 Scale (+7 more)

### Community 5 - "layer are in the block inside the function."
Cohesion: 0.13
Nodes (15): layer are in the block inside the function., Original line 2969, Original line 2973, Original line 2996, Original line 3046, Original line 3060, Original line 3082, Original line 3119 (+7 more)

### Community 6 - "the cross clear above all of it."
Cohesion: 0.13
Nodes (15): Original line 3848, Original line 3939, Original line 3968, Original line 4010, Original line 4017, Original line 4035, Original line 4059, Original line 4076 (+7 more)

### Community 7 - "AGENTS.md — WORD QUEST: SECRET SENTENCE MISSION"
Cohesion: 0.10
Nodes (20): 10. Preserving Existing Work, 11.1 Think Before Coding, 11.2 Simplicity First, 11.3 Surgical Changes, 11.4 Goal-Driven Execution, 11.5 Word Quest Scope, 11. Karpathy-Inspired Coding Guidelines, 1. Project Identity (+12 more)

### Community 8 - "Village entry performance"
Cohesion: 0.15
Nodes (12): Batcher-only comparison, How to reproduce, Immediate press (learner presses Play before prewarm finishes), Measured desktop baseline (before the async work), Measured desktop results (same probe, same 1280 x 720 window), Remaining limits, Subsequent entry (back to the hub, then Play again), Village entry performance (+4 more)

### Community 9 - "WORD QUEST: SECRET SENTENCE MISSION — MASTER ROADMAP"
Cohesion: 0.15
Nodes (12): 12. Phase 0 — Actual Verified Evidence, 13. How to Resume Work, 14. Document Control, 1.1 Amendment — art direction (2026-10-15, user-approved), 1. Project Identity, 2. Verified Baseline Commit, 3. Approval Rules, 8. Technical Requirements (+4 more)

### Community 10 - "out is what stops a "still walking" direction from being carried into the next scene."
Cohesion: 0.18
Nodes (11): Original line 769, Original line 773, Original line 785, Original line 792, Original line 802, Original line 818, Original line 831, Original line 837 (+3 more)

### Community 11 - "WORD QUEST — Cartoon 3D Prototype Report"
Cohesion: 0.20
Nodes (9): 1. What this is, 4. Review screenshots, 5. Animation limitations — verified, not assumed, 6. What is still unverified, 7. Known limitations and open items, 8. Readiness verdict, Behaviour, Scope guards honoured (+1 more)

### Community 12 - "9. Phase Mapping (detailed requirements → Phase 0–7)"
Cohesion: 0.20
Nodes (10): 9. Phase Mapping (detailed requirements → Phase 0–7), Cross-phase dependencies (explicit), Phase 0 — Secure and initialize, Phase 1 — Architecture and data *(requires separate approval)*, Phase 2 — Interface and navigation, Phase 3 — Core gameplay, Phase 4 — World and unique locations, Phase 5 — Integrate Days 1–8 (+2 more)

### Community 13 - "decides what is in the world."
Cohesion: 0.22
Nodes (9): decides what is in the world., Original line 3594, Original line 3618, Original line 3647, Original line 3655, Original line 3687, Original line 3700, Original line 3723 (+1 more)

### Community 14 - "4. Authoritative Phase Structure (Phase 0–7)"
Cohesion: 0.22
Nodes (9): 4. Authoritative Phase Structure (Phase 0–7), Phase 0 — Secure and initialize, Phase 1 — Architecture and data, Phase 2 — Interface and navigation, Phase 3 — Core gameplay, Phase 4 — World and unique locations, Phase 5 — Integrate Days 1–8, Phase 6 — Rewards and polish (+1 more)

### Community 15 - "Decision record — learner locomotion: run-only, or a free walk cycle?"
Cohesion: 0.25
Nodes (7): 1. Why this needs a decision, 2. What was measured, not assumed, 3. Recommendation, 4. If the decision is "we want a walk cycle", 5. What this record does not claim, Decision record — learner locomotion: run-only, or a free walk cycle?, One consequence that is easy to miss

### Community 16 - "sure of it."
Cohesion: 0.25
Nodes (8): Original line 5014, Original line 5042, Original line 5070, Original line 5087, Original line 5107, Original line 5117, Original line 5134, sure of it.

### Community 17 - "2. Files added or changed"
Cohesion: 0.29
Nodes (7): 2. Files added or changed, Deliberately **not** modified, Modified, New — 3D prototype code, New — assets and documentation, New — data access, New — tests

### Community 18 - "World-background pass — Stage 1 apron, Stage 2 ridge bands (accepted)"
Cohesion: 0.29
Nodes (7): Files changed by these stages, Stage 1 — the rim stops being a cut line, Stage 2 — land behind the horizon, and two crests, The problem, Verified, Visual limits — what these stages do not buy, World-background pass — Stage 1 apron, Stage 2 ridge bands (accepted)

### Community 19 - "Stage 1 repair pass — cottage silhouette, terrain, animation (this pass)"
Cohesion: 0.29
Nodes (7): Files changed this pass, Stage 1 repair pass — cottage silhouette, terrain, animation (this pass), Standing gate for approval, What changed, What is still real but not verified by me, What was verified, What was wrong

### Community 20 - "location instead of pinning itself to a coordinate the layout has left behind."
Cohesion: 0.29
Nodes (7): location instead of pinning itself to a coordinate the layout has left behind., Original line 4673, Original line 4685, Original line 4704, Original line 4728, Original line 4743, Original line 4757

### Community 21 - "7. Existing Project Architecture (preserve and build upon)"
Cohesion: 0.29
Nodes (7): 7.1 Verified project configuration, 7.2 Autoload order (significant — do not reorder), 7.3 Existing systems, 7.4 Existing UI, 7.5 Existing fonts (preserve licenses and import files), 7.6 Known limitations (verified), 7. Existing Project Architecture (preserve and build upon)

### Community 22 - "Stage 4A — treeline optimization (crown-only proxy)"
Cohesion: 0.33
Nodes (6): Files changed by Stage 4A, How the proxy is built, Stage 4A — treeline optimization (crown-only proxy), The spacing experiment that was reverted, Verified, What Stage 3 built, and what the measurement showed

### Community 23 - "restores the default, which is also how leaving a marker behaves."
Cohesion: 0.33
Nodes (6): Original line 4801, Original line 4825, Original line 4840, Original line 4853, Original line 4876, restores the default, which is also how leaving a marker behaves.

### Community 24 - "10. Test Inventory"
Cohesion: 0.33
Nodes (6): 10.1 Preserve these existing tests (unmodified unless approved), 10.2 Planned new tests, 10.3 Required coverage, 10.4 Test discipline, 10.5 Verification commands, 10. Test Inventory

### Community 25 - "Title Redesign Preview — Asset and License Record"
Cohesion: 0.40
Nodes (4): Artwork, Fonts, Preview-only files, Title Redesign Preview — Asset and License Record

### Community 26 - "apron's rim -- a treeline laid out on the flat plane would sink into it."
Cohesion: 0.40
Nodes (5): apron's rim -- a treeline laid out on the flat plane would sink into it., Original line 1293, Original line 1318, Original line 1324, Original line 1330

### Community 27 - "cannot leave the pad overlapping RUN/JUMP/ENTER or hanging off the canvas."
Cohesion: 0.40
Nodes (5): cannot leave the pad overlapping RUN/JUMP/ENTER or hanging off the canvas., Original line 5182, Original line 5219, Original line 5229, Original line 5252

### Community 28 - "rather than hand-typed, which is why the numbers in this file stay trustworthy."
Cohesion: 0.40
Nodes (5): Original line 2182, Original line 2213, Original line 2252, Original line 2275, rather than hand-typed, which is why the numbers in this file stay trustworthy.

### Community 29 - "scene that owns it."
Cohesion: 0.40
Nodes (5): Original line 4603, Original line 4613, Original line 4632, Original line 4638, scene that owns it.

### Community 30 - "5. Game Design Requirements"
Cohesion: 0.40
Nodes (5): 5.1 Eight sequential playable sessions, 5.2 Progression rules, 5.3 Activity differentiation, 5.4 Visual and usability rules, 5. Game Design Requirements

### Community 31 - "entrance check probes."
Cohesion: 0.50
Nodes (4): entrance check probes., Original line 4196, Original line 4204, Original line 4256

### Community 32 - "nothing here is a mesh."
Cohesion: 0.50
Nodes (4): nothing here is a mesh., Original line 958, Original line 980, Original line 995

### Community 33 - "the reference design language is explicit that signage is a wooden plank."
Cohesion: 0.50
Nodes (4): Original line 3522, Original line 3546, Original line 3551, the reference design language is explicit that signage is a wooden plank.

### Community 34 - "the one hook where the parent still gets to speak first."
Cohesion: 0.50
Nodes (4): Original line 680, Original line 712, Original line 719, the one hook where the parent still gets to speak first.

### Community 35 - "toCsv"
Cohesion: 0.46
Nodes (7): exportClassCsv(), exportLearnersCsv(), exportWordsCsv(), notify(), downloadCsv(), escapeCell(), toCsv()

### Community 36 - "1 cm above the asphalt, which is enough to avoid z-fighting without reading as a raised slab."
Cohesion: 0.67
Nodes (3): 1 cm above the asphalt, which is enough to avoid z-fighting without reading as a raised slab., Original line 1676, Original line 1708

### Community 37 - "is a planted foot, and the ground speed itself would be a foot moving along with the body."
Cohesion: 0.67
Nodes (3): 2026-10-24 -- fence placement correction, is a planted foot, and the ground speed itself would be a foot moving along with the body., Original line 5327

### Community 38 - "already blocks the footprint."
Cohesion: 0.67
Nodes (3): already blocks the footprint., Original line 2315, Original line 2334

### Community 39 - "changes; the `Input` bindings and `_update_interaction()` are untouched."
Cohesion: 0.67
Nodes (3): changes; the `Input` bindings and `_update_interaction()` are untouched., Original line 4575, Original line 4598

### Community 40 - "cue, the same way the reference art repeats the wooden signpost across the adventure map."
Cohesion: 0.67
Nodes (3): cue, the same way the reference art repeats the wooden signpost across the adventure map., Original line 4467, Original line 4474

### Community 41 - "it. That also makes a second call on the same instance a no-op."
Cohesion: 0.67
Nodes (3): it. That also makes a second call on the same instance a no-op., Original line 1863, Original line 1869

### Community 42 - "measure it, and the rim asks for the same two keys seventeen times."
Cohesion: 0.67
Nodes (3): measure it, and the rim asks for the same two keys seventeen times., Original line 3284, Original line 3296

### Community 43 - "the plate still exactly 90 x 236 m, and a reach plus triangle budget on the whole apron."
Cohesion: 0.67
Nodes (3): Original line 1035, Original line 1044, the plate still exactly 90 x 236 m, and a reach plus triangle budget on the whole apron.

### Community 44 - "the seam's shading identical on both sides of it."
Cohesion: 0.67
Nodes (3): Original line 1068, Original line 1084, the seam's shading identical on both sides of it.

### Community 45 - "still be placed on the drawn surface rather than on a plane through it."
Cohesion: 0.67
Nodes (3): Original line 1522, Original line 1564, still be placed on the drawn surface rather than on a plane through it.

### Community 46 - "`segments = 64` and `rings = 10` is about 1,200 triangles -- one blended draw, cheap for Android."
Cohesion: 0.67
Nodes (3): Original line 3336, Original line 3375, `segments = 64` and `rings = 10` is about 1,200 triangles -- one blended draw, cheap for Android.

### Community 47 - "running off the top of it. The foot carries a small collider so the learner cannot stand inside it."
Cohesion: 0.67
Nodes (3): Original line 4303, Original line 4335, running off the top of it. The foot carries a small collider so the learner cannot stand inside it.

### Community 156 - "build_graph"
Cohesion: 0.33
Nodes (4): build_graph(), Indexer, ev(), snippet()

### Community 157 - "Word Quest — Godot Architecture Graph (Stage 2 initial static index)"
Cohesion: 0.05
Nodes (38): 10. Ambiguous or unresolved patterns, 11. Per-file source evidence (representative files), 12. Baseline comparison, 13. Graphify preservation verification, 1. Analyzer scope and limitations, 2. Source files scanned, 3. GDScript declarations found, 4. Class and inheritance inventory (+30 more)

### Community 158 - "11. Milestone Tracker"
Cohesion: 0.50
Nodes (4): 11. Milestone Tracker, Checkbox view, Deliberate omissions (unchanged from §6.3), Deviations from this roadmap, and why

### Community 159 - "Project Stability Checkpoint — 2026-11-22"
Cohesion: 0.22
Nodes (8): Defect documents, Files included, Final critical regression results, Frozen movement baseline, Known limitations, Project Stability Checkpoint — 2026-11-22, Purpose, Stability confirmation

### Community 160 - "Defect: TitleScreen settings/sound buttons below touch minimum at small landscape sizes"
Cohesion: 0.29
Nodes (6): Defect: TitleScreen settings/sound buttons below touch minimum at small landscape sizes, Fix, Measured clickable areas, Root cause, Status, Verification

### Community 161 - "Defect: Activity overlay hosts HomeActivitySelect.tscn where ActivitySession.tscn is expected"
Cohesion: 0.33
Nodes (5): Defect: Activity overlay hosts HomeActivitySelect.tscn where ActivitySession.tscn is expected, Files modified, Root cause, Status, Verification

### Community 162 - "Natural-Walk Checkpoint — 2026-11-22"
Cohesion: 0.20
Nodes (9): Corrections, Files committed, Final test results, Known limitations, Natural-Walk Checkpoint — 2026-11-22, Purpose, Root cause, Scope (+1 more)

### Community 164 - "WORD_QUEST_UI_UX_QA_CHECKLIST.md"
Cohesion: 0.25
Nodes (7): Character & Learning Content, Mobile-First Layout, Readability (Grade 3), Scope & Safety, Technical Verification, Touch & Interaction, Visual Consistency

### Community 165 - "WORD_QUEST_UI_UX_STANDARD.md"
Cohesion: 0.25
Nodes (7): 1. Visual Identity, 2. Target Audience, 3. Layout (Mobile-First), 4. Touch Interaction, 5. Character Integration, 6. Activity Screen Structure, 7. Content & UX Rules

### Community 166 - "WORD_QUEST_UI_UX_WORKFLOW.md"
Cohesion: 0.50
Nodes (3): Safety / Scope (before starting), Useful existing infrastructure, Workflow

### Community 168 - "Phase 3.0 — Whole 3D Village Performance Report"
Cohesion: 0.22
Nodes (8): A. Baseline (before), B. Bottlenecks (measured, ranked), C. Optimizations applied, D. Before → after, E. Functional QA, F. Regression results, G. Remaining bottlenecks / next phase, Phase 3.0 — Whole 3D Village Performance Report

### Community 169 - "Phase 3.1 — Complete Performance Stabilization Report"
Cohesion: 0.13
Nodes (14): A. Cold and warm loading, B. Time to first frame / playable / full / background, C. Remaining frame-time spike investigation, D. Before → after movement (settled, windowed), E. Async save architecture and correctness, F. Draw-call and rendering breakdown, G. MultiMesh and visibility optimizations, H. Files modified (Phase 3.1) (+6 more)

### Community 170 - "Phase 3.2 — MultiMesh Evaluation, Farm-Entry Spikes, Android Readiness"
Cohesion: 0.12
Nodes (16): 10. Regression Test Results, 11. Files Modified (Phase 3.2), 12. Known Limitations, 13. Remaining Bottlenecks, 14. Phase 3.3 Recommendations, 1. Executive Summary, 2. Initial Performance Baseline (Phase 3.2 start), 3. Bottleneck Investigation (+8 more)

### Community 171 - "Phase 3.3 — Android Validation, MultiMesh Renderer Investigation & VRAM Audit"
Cohesion: 0.11
Nodes (18): 10. Implemented Changes, 11. Before-and-After Measurements, 12. Visual Preservation Results, 13. Regression Test Results, 14. Files Modified, 15. Known Limitations, 16. Recommendations for Phase 3.4, 1. Executive Summary (+10 more)

### Community 173 - "charts.tsx"
Cohesion: 0.25
Nodes (7): AreaPoint, BarEntry, BarGroup, ChartArea(), ChartBars(), formatTick(), niceCeil()

### Community 174 - "index.ts"
Cohesion: 0.06
Nodes (43): LocationDef, locationName(), LOCATIONS, STEP_META, STEP_ORDER, EMPTY_DAILY(), IMPORT_INFO, location() (+35 more)

### Community 175 - "package.json"
Cohesion: 0.07
Nodes (31): @fontsource-variable/inter, oxlint, react-dom, @types/node, @types/react, @types/react-dom, typescript, vite (+23 more)

### Community 176 - "compilerOptions"
Cohesion: 0.10
Nodes (19): compilerOptions, allowArbitraryExtensions, allowImportingTsExtensions, erasableSyntaxOnly, jsx, lib, module, moduleDetection (+11 more)

### Community 177 - "compilerOptions"
Cohesion: 0.12
Nodes (16): compilerOptions, allowImportingTsExtensions, erasableSyntaxOnly, lib, module, moduleDetection, noEmit, noFallthroughCasesInSwitch (+8 more)

### Community 178 - "QA Log — Teacher Dashboard Revision"
Cohesion: 0.29
Nodes (6): Checks performed, Defects found and fixed in this revision, QA Log — Teacher Dashboard Revision, Revision summary, Screenshots (revised), Tonyo import verification (2026-12-10)

### Community 179 - ".oxlintrc.json"
Cohesion: 0.33
Nodes (5): plugins, rules, react/only-export-components, react/rules-of-hooks, $schema

### Community 180 - "Word Quest — Teacher Dashboard"
Cohesion: 0.33
Nodes (5): Notes, Pages, Run it, Sign-in (prototype limitation — developer note), Word Quest — Teacher Dashboard

### Community 181 - "6. Educational Content Safeguards"
Cohesion: 0.40
Nodes (5): 6.1 Provenance and placeholder policy, 6.3 Content exclusions — deliberate, not oversights, 6.4 Required content validation, 6.5 Registered content gaps, 6. Educational Content Safeguards

### Community 183 - "cdp-blue-shots.mjs"
Cohesion: 0.24
Nodes (7): evaluate(), page, pending, send(), shot(), targets, ws

### Community 184 - "cdp-login-test.mjs"
Cohesion: 0.25
Nodes (7): evaluate(), page, pending, results, send(), targets, ws

### Community 185 - "cdp-remember-test.mjs"
Cohesion: 0.25
Nodes (7): evaluate(), page, pending, results, send(), targets, ws

### Community 186 - "App.tsx"
Cohesion: 0.13
Nodes (36): lucide-react, react, App(), Shell(), TITLES, AppShell(), ClassSelector(), Header() (+28 more)

### Community 187 - "mockApi.ts"
Cohesion: 0.19
Nodes (22): ALL_DETAILS, delay(), detailsForClass(), emptySeries(), getActivityReport(), getDashboard(), getLearners(), getLocationReport() (+14 more)

### Community 188 - "App.tsx"
Cohesion: 0.15
Nodes (43): RoutedPages(), ChartLegend(), Avatar(), AVATAR_PAIRS, Card(), CHIP_META, ChipStatus, EmptyState() (+35 more)

### Community 189 - "Session 8 Step 4 PLAY — Visual Enhancement Asset Manifest"
Cohesion: 0.33
Nodes (5): Already vendored (reused, not downloaded in this phase), Code-built in this phase (no license encumbrance), Performance notes, Session 8 Step 4 PLAY — Visual Enhancement Asset Manifest, Sources evaluated but not used

### Community 190 - "Session 8 Step 4 PLAY — Content Review (final_quest, 20 items)"
Cohesion: 0.29
Nodes (6): Corrections applied in this audit (data only, documented), Decisions recorded (no change), Per-item verdicts, Provenance, Session 8 Step 4 PLAY — Content Review (final_quest, 20 items), Still requiring teacher approval

### Community 191 - "Environments and Lighting"
Cohesion: 0.05
Nodes (39): Camera Rig With Collision, Camera Tuning Order, Controller and Camera Failure Modes, Controllers and Cameras, Focused Verification, Grounded Controller Decisions, Jump Buffer Pattern, Recommended Scene Boundaries (+31 more)

### Community 192 - "Performance optimization"
Cohesion: 0.13
Nodes (14): 1. Frame budget split, 2. Where each engine reports the split, 3. Headless CPU frame-time check (Godot), 4. Object pooling (stop allocating and freeing in hot loops), 5. Cut draw calls and state changes, 6. Kill per-frame allocations (GC spikes are periodic hitches), Core workflow, Gotchas (+6 more)

### Community 193 - "Level design"
Cohesion: 0.15
Nodes (12): 1. Measure the real jump (headless), 2. Pacing as data, with a check, 3. Gating and the critical path (a small graph), Check it, Core workflow, Gotchas, Level design, Patterns (+4 more)

### Community 194 - "Godot Animation (4.x)"
Cohesion: 0.17
Nodes (11): 1. Play a clip and continue when it ends, 2. State machine: travel between states, 3. Blend space: blend run direction by a 2D parameter, 4. Tween: pop a UI element in, Godot Animation (4.x), Gotchas, Patterns, References (+3 more)

### Community 195 - "Godot Audio (4.x)"
Cohesion: 0.17
Nodes (11): 1. One-shot SFX that can overlap, 2. Volume slider and mute for a bus, 3. Crossfade between two music players, 4. Song time for beat sync, Godot Audio (4.x), Gotchas, Patterns, References (+3 more)

### Community 196 - "Godot 3D Essentials (4.x)"
Cohesion: 0.18
Nodes (10): 1. Sun and environment from code, 2. A material from code, 3. Fill a GridMap from code, Godot 3D Essentials (4.x), Gotchas, Patterns, References, Related skills (+2 more)

### Community 197 - "Audio buses & effects reference (Godot 4.7)"
Cohesion: 0.20
Nodes (9): Audio buses & effects reference (Godot 4.7), AudioServer API, Effects, Polyphony and interactive music, Positional audio (2D/3D), Procedural / generated audio, Side-chain ducking (music dips under dialogue/SFX), Sync-to-beat recipe (+1 more)

### Community 198 - "Performance and Lifecycle"
Cohesion: 0.20
Nodes (10): Application Lifecycle, Assets and Memory, CPU and Scene Tree, Establish Budgets, Frame Pacing and Stalls, GPU, Measurement Loop, Performance and Lifecycle (+2 more)

### Community 199 - "Android and iOS Export"
Cohesion: 0.22
Nodes (9): Android and iOS Export, Command-Line Automation, Device and Distribution Checks, Export Failure Triage, Host and Toolchain, iOS, Preset and Xcode Review, Release Checklist (+1 more)

### Community 200 - "Viewports, Safe Areas, and Touch"
Cohesion: 0.22
Nodes (9): Choose the Content Model, Device Matrix, Input Emulation, Orientation and Camera, Safe Area, Touch Architecture, Touch Rules, Viewports, Safe Areas, and Touch (+1 more)

### Community 201 - "Godot Mobile"
Cohesion: 0.22
Nodes (9): Godot Mobile, Inspect Before Editing, Mobile Workflow, Performance Priorities, Pitfalls, References, Typed Touch Example, Verification (+1 more)

### Community 202 - "Word Quest QA & Regression"
Cohesion: 0.20
Nodes (9): 0. Read first, 1. Exact commands (PowerShell), 2. Save isolation — mandatory, fail closed, 3. Known red baseline — do not claim green, 4. Regression checklist, 5. Detect unrelated regressions / preserve work, 6. Honest reporting, Known verification gaps (verified 2026-12-11 — do not call these passes) (+1 more)

### Community 203 - "Word Quest AI Development Team — Project Rules"
Cohesion: 0.22
Nodes (8): 1. Project preservation (non-negotiable), 2. Mobile UI standards (Grade 3, landscape), 3. Visual standards, 4. Gameplay standards, 5. Development standards, 6. Multi-agent workflow, 7. Toolchain Coordination, Word Quest AI Development Team — Project Rules

### Community 204 - "AnimationTree & Tween reference (Godot 4.7)"
Cohesion: 0.29
Nodes (6): AnimatedSprite2D (sprite sheets), AnimationPlayer essentials, AnimationTree nodes, AnimationTree & Tween reference (Godot 4.7), Root motion, Tween (create_tween) details

### Community 205 - "Android"
Cohesion: 0.40
Nodes (5): Android, Device Checks, Preset Review, Signing, Toolchain

### Community 207 - "Stretch Strategies"
Cohesion: 0.50
Nodes (4): Aspect, Canvas Items, Stretch Strategies, Viewport

### Community 215 - "Word Quest AI Skills Guide"
Cohesion: 0.13
Nodes (14): 10. Concise installation report, 11. Controlled multi-agent test (Phase 5), 1. Installation locations, 2.1 Custom Word Quest skills (10) — created because no verified open-source skill covers them, 2.2 Open-source skills installed (10) — prose only, with attribution, 2. Installed skills (20), 3. Agent responsibilities (10), 4. How OpenCode discovers and invokes skills (+6 more)

### Community 216 - "3D Animation Pipeline"
Cohesion: 0.15
Nodes (12): 3D Animation Pipeline, Common Failure Modes, Inputs, Notes, Outputs, Process, Purpose, Quality Bar (+4 more)

### Community 217 - "Audio design"
Cohesion: 0.15
Nodes (12): 1. Bus routing and slider-to-gain mapping, 2. Ducking via sidechain (music dips under voice), 3. SFX variation (kill the "machine gun" repeat), 4. Beat-synced events (quantize to the music grid), Audio design, Gotchas, Patterns, References (+4 more)

### Community 218 - "Rigging and Skinning Pipeline"
Cohesion: 0.15
Nodes (12): Common Failure Modes, Inputs, Notes, Outputs, Process, Purpose, Quality Bar, Related Agents (+4 more)

### Community 219 - "Word Quest Project Core"
Cohesion: 0.18
Nodes (10): Architecture layers, Eight locations (all must be preserved), Exact system names (do not guess), Quality gates (always), Read these first, Renderer and UI constraints, Road EXPLORE — worked map (controlled-test target), Skill precedence (+2 more)

### Community 220 - "Word Quest Mobile UI/UX Designer"
Cohesion: 0.25
Nodes (7): Evidence-based review (no eyeballing-only verdicts), Existing components — reuse before inventing, Non-negotiable layout rules, Road EXPLORE example, Verified implementation facts (2026-12-11 controlled test), Visual language (from `wordquest.docx`, §7), Word Quest Mobile UI/UX Designer

### Community 221 - "Word Quest 3D Environment Artist"
Cohesion: 0.29
Nodes (6): Art direction and scale, GL Compatibility rules (hard), Location builders and props, Review workflow, The world is fixed, Word Quest 3D Environment Artist

### Community 222 - "Word Quest Educational Game Designer"
Cohesion: 0.29
Nodes (6): Child-friendly instruction rules, Learning flow, Learning goal, Source discipline, Verification, Word Quest Educational Game Designer

### Community 223 - "Word Quest Game Director"
Cohesion: 0.29
Nodes (6): 1. Intake — understand before assigning, 2. Delegate — narrow, parallel, read-only, 3. Integrate — review before applying, 4. Report, Controlled-test protocol (analysis only), Word Quest Game Director

### Community 224 - "Word Quest Mobile Performance Specialist"
Cohesion: 0.29
Nodes (6): GL Compatibility boundaries, Measurement first, Non-negotiable tradeoff, Reporting, Word Quest Mobile Performance Specialist, Word Quest-specific surfaces

### Community 225 - "Word Quest Game Mechanics & Level Designer"
Cohesion: 0.33
Nodes (5): Difficulty and pacing (Grade 3), Every activity must have, Fixed structure, Review checklist, Word Quest Game Mechanics & Level Designer

### Community 226 - "Word Quest Audio Specialist"
Cohesion: 0.40
Nodes (4): Established architecture — preserve it, Hard rules, Verification, Word Quest Audio Specialist

### Community 227 - "Word Quest Character & Animation Specialist"
Cohesion: 0.40
Nodes (4): Established systems — preserve them, Hard rules, Review criteria, Word Quest Character & Animation Specialist

### Community 241 - "godot_architecture_graph.py"
Cohesion: 0.12
Nodes (10): build_report(), gather_parens(), Literal, main(), mask_and_collect(), line_of(), md_table(), raw_baseline_counts() (+2 more)

### Community 242 - "process_file_phase_b"
Cohesion: 0.21
Nodes (11): attr_call_inner(), attr_int(), attr_str(), classify_ext(), parse_scene_file(), placeholder_ext_node(), placeholder_scene_node(), placeholder_sub_node() (+3 more)

### Community 243 - "build_graph"
Cohesion: 0.18
Nodes (6): git_value(), parse_autoloads(), build_graph(), build_uid_map(), directory_key(), git_value()

### Community 244 - "godot_architecture_query.py"
Cohesion: 0.06
Nodes (54): _add_global_options(), AmbiguousMatch, _build_parser(), add_sub(), build_unified(), adjacency_sort_key(), pick_stage(), _candidate_base_key() (+46 more)

### Community 245 - "godot_scene_architecture_graph.py"
Cohesion: 0.14
Nodes (12): build_report(), edge_key(), loc_num(), unres_key(), main(), md_table(), normalize_res_path(), parse_quoted() (+4 more)

### Community 246 - "WORD QUEST Development Protocol"
Cohesion: 0.11
Nodes (18): 1. Purpose and scope, 2. Tool responsibility matrix, 3. Conflict-resolution hierarchy, 4. Task classification, 5.1 New gameplay activity, 5.2 Existing activity modification, 5.3 Bug fixing, 5.4 Visual and UX correction (+10 more)

### Community 248 - "Roadside Electrical Infrastructure"
Cohesion: 0.20
Nodes (9): 1. Asset decision, 2. Design, 3. Placement, 4. Service connections, 5. Architecture, 6. Measured cost (desktop, headless), 7. QA, 8. Not done / limits (+1 more)

### Community 249 - "PHASE 15D — H1-a INCREMENTAL CHARACTER SELECTION VILLAGE CLEANUP"
Cohesion: 0.18
Nodes (10): 1. Pre-implementation inspection, 2. Files changed (exact), 3. Evidence per safety condition, 4. Failure/fallback behaviour observed, 5. Targeted + regression results (sequential, save-isolated), 6. Before/after performance (windowed pipeline probe, same invocation), 7. Production-save integrity — CHANGED BY EXTERNAL PROCESS, 8. Remaining risks / limitations (+2 more)

### Community 250 - "PHASE 12E — STARTUP / GAMEPLAY-ENTRY PERFORMANCE REPORT"
Cohesion: 0.11
Nodes (17): 10. Measured results vs baseline, 11. Cold / warm, rapid START, boy/girl, repeat entry, no-gray, 12. Regression results (PASS / FAIL / NOT RUN), 13. Save protection, 14. Files changed in this phase, 15. Estimates, limits and risks, 16. Recommended next steps (not done here), 1. Scope and constraints (+9 more)

### Community 251 - "PHASE 12F — PLAYERHUB BATCH BUDGET A/B AND BATCHING PROFILE"
Cohesion: 0.13
Nodes (14): 10. Production-save integrity, 11. Android validation, 12. Animation and live batching untouched, 1. Baseline 6 ms results (Run A, unchanged code), 2. Experimental 48 ms results (Run B, hub path only), 3. Successful cache completions before map selection, 4. Map-entry cold / warm, 5. PlayerHub maximum frame times (+6 more)

### Community 252 - "PHASE 13 — FORENSIC REPORT: HUB FIRST FRAME & SCHOOL CHUNK SPIKES"
Cohesion: 0.11
Nodes (18): 10. Proposed optimization options (not implemented), 11. Risks and regression strategy (per proposal), 12. Production save integrity, 13. Files changed and explicitly untouched, 14. Android validation status, 15. Final recommendation, 1. Investigation summary, 2. Accepted baseline hashes and configuration (+10 more)

### Community 253 - "PHASE 12G — ADAPTIVE PLAYERHUB BATCHING EVALUATION"
Cohesion: 0.12
Nodes (15): 10. Production-save integrity, 11. Android validation status, 12. Remaining bottlenecks, 13. Final selected batching strategy, 14. Preservation confirmation, 1. Baseline reproduction (Part A — fixed 48 ms, hub-only), 2. Exact causes of long PlayerHub frames (Part B), 3. Fixed vs adaptive comparison (Parts C–D) (+7 more)

### Community 254 - "PHASE 14 — SCHOOL CHUNK: FINE-GRAINED TIME CHECKS (S1)"
Cohesion: 0.12
Nodes (16): 10. Mesh output and ordering equivalence, 11. Regression test results (sequential, save-isolated), 12. Production save integrity, 13. Files changed and explicitly untouched, 14. Android validation status, 15. Final decision: S1 ACCEPTED, 1. Baseline hashes and worktree state, 2. Exact S1 source location (+8 more)

### Community 255 - "PHASE 15A — H2: PLAYERHUB AVATAR BUILD DEFERRAL"
Cohesion: 0.12
Nodes (15): 10. Regression results (sequential, save-isolated), 11. Production save integrity, 12. Files changed and explicitly untouched, 13. Android validation status, 14. Final decision: H2 ACCEPTED, 1. Baseline hashes and worktree state, 2. Exact avatar build call paths, 3. Baseline timing breakdown (+7 more)

### Community 256 - "PHASE 15C — INCREMENTAL VILLAGEWORLD CLEANUP"
Cohesion: 0.06
Nodes (31): 13. Files Created and Explicitly Untouched, 14. Production Save Integrity, 15. Android Validation Status, 16. Files Changed Across All Phases, 1. Accepted Baseline and Hashes, 2. Complete Teardown Call Sequence (Recap from Phase 15B), 3. Exact Timing Breakdown (Recap), 4.1 In-flight operations that may reference the VillageWorld during transition (+23 more)

### Community 257 - "PHASE 15B — FORENSIC REPORT: CHARACTERSELECT TEARDOWN"
Cohesion: 0.11
Nodes (17): 10. Sequential reproduction results, 11. Recommended minimal H1 implementation (proposal only), 12. Regression strategy (for any future H1), 13. Production save integrity, 14. Files changed and explicitly untouched, 15. Android validation status, 16. Final decision and implementation recommendation, 1. Accepted baseline and hashes (+9 more)

### Community 258 - "Word Quest Environment Budget"
Cohesion: 0.22
Nodes (8): Budget rules, Build order, Don'ts, Project facts this skill adapts to (do not import upstream assumptions), Provenance, Readability checks (numbers filter; a person decides), The six-line brief (before any asset work), Word Quest Environment Budget

### Community 259 - "Word Quest Blender Assets"
Cohesion: 0.25
Nodes (7): Budgets (Helio A22 class — lower than the upstream desktop table), Hard constraints (project overrides the source skill), Hard-won rules, Layout conventions, Provenance, The loop (every asset), Word Quest Blender Assets

### Community 260 - "Word Quest Visual QA"
Cohesion: 0.25
Nodes (7): Evidence rules (non-negotiable), Per-screen minimums for Word Quest, Project numbers (these override the upstream 1080p defaults), Provenance, The ten passes (run in order; a pass-1 fail stops the review), Tooling status, Word Quest Visual QA

## Knowledge Gaps
- **134 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `(`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.` connect `(`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.` to `VILLAGE_WORLD_DESIGN.md`?**
  _High betweenness centrality (0.009) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `_s()` (e.g. with `_mismatch_warnings()` and `_scene_root_and_hierarchy()`) actually correct?**
  _`_s()` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Should `VILLAGE_WORLD_DESIGN.md` be split into smaller, more focused modules?**
  _Cohesion score 0.0030075187969924814 - nodes in this community are weakly interconnected._
- **Why does `already blocks the footprint.` connect `already blocks the footprint.` to `VILLAGE_WORLD_DESIGN.md`?**
  _High betweenness centrality (0.009) - this node is a cross-community bridge._
- **Should `Asset Inventory — Cartoon 3D Migration` be split into smaller, more focused modules?**
  _Cohesion score 0.04878048780487805 - nodes in this community are weakly interconnected._
- **Why does `layer are in the block inside the function.` connect `layer are in the block inside the function.` to `VILLAGE_WORLD_DESIGN.md`?**
  _High betweenness centrality (0.007) - this node is a cross-community bridge._
- **Should `(`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.` be split into smaller, more focused modules?**
  _Cohesion score 0.08 - nodes in this community are weakly interconnected._