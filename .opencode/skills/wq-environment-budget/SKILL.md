---
name: Word Quest Environment Budget
description: "Build and check Word Quest's non-character 3D art (village, location sets, props, signs) against numeric budgets for low-end Android GL Compatibility: triangles, materials-as-draws, texture VRAM and texel density at the game camera, shadow-casting lights, and node counts, plus readability checks (value before hue, calm clean zone at character height) measured through the game camera with the HUD on. Use when adding or reviewing a set, prop, material, or location, judging why a scene looks noisy/flat or costs too much, or setting a per-location budget. Supplements wq-3d-environment and wq-mobile-performance; never replaces them."
license: MIT
---

# Word Quest Environment Budget

Read `AGENTS.md` §1/§7, `wq-project-core`, `wq-3d-environment`,
`wq-mobile-performance` and `wq-blender-assets` first. The bar: **through the
game's own camera, under the HUD, in every light state that ships, the player and
the interactables are the clearest things on screen, the place reads at a glance,
and the set stays inside its stated budget — shown with numbers against an
approved baseline, not by eye.** Where this skill and `wq-mobile-performance`
disagree on a threshold, the performance skill wins.

## Project facts this skill adapts to (do not import upstream assumptions)

- Renderer is **GL Compatibility**, Cartoon 3D: no PBR/HDRI pipelines, no toon/ink
  post stack, no SSR/SDFGI/volumetric fog. Flat-lit `StandardMaterial3D` base
  colours; directional shadows used sparingly; baked `LightmapGI` where already
  established. Forward+ advice in upstream sources is context only, never a spec.
- Existing machinery to reuse, never rebuild: `scripts/gameplay/static_mesh_batcher.gd`
  (static mesh batching — the reason material count is the budget that matters),
  location builders under `scripts/gameplay/`, capture tools under
  `scripts/tools/`, and the single production `VillageWorld.tscn`.
- Scale anchor: match the existing village (door ≈ 2.0–2.1 m). The CharacterSelect-
  owned `VillageWorld` instance has been measured around ~16,806 nodes
  (`docs/PHASE15C_INCREMENTAL_CLEANUP_FEASIBILITY.md`) — every new set reports its
  node count delta against that baseline class, because node/light/material counts,
  not triangles alone, are what stutter low-end devices.

## The six-line brief (before any asset work)

For each set/prop/location state: (1) screen + game camera, (2) the learning beat
or core verb the place serves (LEARN/EXPLORE/SIMULATE/PLAY in that location),
(3) light states that ship, (4) HUD keep-clear zones (joystick, RUN/camera,
signposts, NEXT/BACK — nothing glowing or high-contrast inside them),
(5) the one-line read ("farm yard", not "green area"), (6) the budget: triangles,
**materials**, texture count/size/VRAM estimate, shadow-casting lights, nodes.

## Build order

1. **Blockout first** — plain materials through the game camera; fix layout,
   silhouette, HUD conflicts and scale while change is free. A layout that fails
   in grey will not be saved by colour.
2. **Value pass** — capture every shipping light state; check in grayscale that
   the player/interactables hold the strongest light–dark step against what is
   behind them.
3. **Surfaces** — procedural/flat colours first (free, exact control for signs and
   kit pieces), baked textures from `wq-blender-assets` second. Anything carrying
   letters (signposts, boards) is built geometrically — generators invent fake
   text, and Grade 3 learners must never see it.
4. **Engine check shot** — same camera/seed/state as the approved baseline, then
   again with the HUD composited over.
5. **Measure** (below), one change per pass, re-shoot, re-measure.
6. **Human chooses** between options: one image per option, same size/camera,
   numbers beside each. List what nobody checked (other aspects, real device).

## Budget rules

- **Materials are draws.** One mesh per material inside a batch; keep the location
  inside its brief's material cap, fold colour-only variants into one material,
  reuse the same material/image across variants instead of exporting copies.
- **Triangles near the camera path and interactables;** far/roof/background pieces
  built cheap — auto-LOD does not help a merged static set, so build the cheap
  version directly.
- **Texel density follows the camera.** Size textures by pixels-per-metre at the
  gameplay distance and the 0.85 mobile 3D scale, not by desktop close-ups: a
  ~1 m prop at village distance needs a few hundred pixels per metre, not 2048².
- **Every texture ships ETC2/ASTC VRAM-compressed with mipmaps**, normal maps as
  normal maps; lossless costs ≈4× memory. Never ship a second copy of an image a
  set already uses.
- **Lights are cost.** Each shadow-casting light redraws what it covers; count
  shadowed directionals/omnis in the brief. Prefer baked GI and unshadowed fill
  aligned with the established village lighting rig.
- Every proposal states its numbers against the brief; going over is a human
  question with what it buys and what it costs, on **Helio A22-class** assumptions.
  Desktop FPS is reported as desktop-only — never as device evidence.

## Readability checks (numbers filter; a person decides)

- **Value before hue:** ground stays calmer/darker at character height (the clean
  zone); detail and the brightest accents go to margins, signposts, and the
  destination being taught — never a glowing/high-contrast patch inside the
  play/HUD footprint that competes with the player or tap targets.
- Per check shot, compare against the baseline: ground value, strongest edge step
  behind the player spawn/interactable, brightest tile location.
- Shoot each place **with the HUD on** and in each shipping light state; a set
  that reads clean can still put its landmark under a panel.

## Don'ts

- Hand-place anything that a rebuildable script/builder does not reproduce.
- Generate or buy a prop/texture without stating count and cost and getting
  approval (see `wq-blender-assets`); never as a side effect of other work.
- Compare shots with different cameras, seeds, heights, or light rigs.
- Copy budget numbers into reports without naming the measuring conditions —
  values live in briefs/builders; point at them, don't duplicate them stale.
- Trade Grade 3 readability, touch targets, or progression behaviour for frame
  time or looks. Visual work never changes scoring, unlocks, saves, or voices.

## Provenance

Adapted from twglhk `art-craft`
(https://github.com/twglhk/gamedev-agent-skills, MIT): six-line brief, blockout→
value→surface order, materials-as-draws, texel-density sizing, clean-zone
readability, and measure-then-judge discipline retained; Forward+ toon/PBR/post
guidance and desktop budgets replaced with GL Compatibility/Android constraints
and Word Quest's existing batcher/builders/capture tools.
