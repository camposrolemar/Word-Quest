# Decision record — learner locomotion: run-only, or a free walk cycle?

**Date:** 2026-10-16
**Status:** **Recommendation recorded, decision still open.** The prototype is unchanged.
**Applies to:** the learner avatar only. NPCs are unaffected.
**Related:** `docs/PROTOTYPE_REPORT.md` §5, `docs/ASSET_INVENTORY.md` §6 and §9.

---

## 1. Why this needs a decision

`AGENTS.md` asks that, before migration, it be documented whether run-only locomotion is
acceptable or whether a genuinely free alternative should be evaluated. This is that record.

The approved learner avatar is Kenney's `characterMedium` (from *Animated Characters:
Protagonists*, CC0, free tier). Its free tier ships **four animation files**: `idle.fbx`,
`run.fbx`, `jump.fbx` and a static `0_Targeting Pose`. There is **no walk cycle**, and there is
no paid tier of that pack that would add one — the pack is complete as published.

So the prototype plays `Run` for every ground speed between 0 and 6.2 m/s, and reports
`walk=-` rather than pretending otherwise.

---

## 2. What was measured, not assumed

Three genuinely free options were loaded and measured with the prototype's `--selfcheck` and
`measure_models.gd` passes. Nothing below is taken from a pack's marketing text.

| Option | Rig | Free clips | Walk? | Child-appropriate body? | Retargeting needed? |
|---|---|---|---|---|---|
| **A. Kenney `characterMedium`** *(current)* | 58 bones, own rig | 4 | **No** | Yes — everyday/casual clothing, and it is scaled to ≈1.66 m as a child | n/a — clips ship on the same rig |
| **B. KayKit Ranger / Mage** | 23 bones, own rig | 25, incl. `Walking_A/B/C`, `Running_A/B`, `Jump_Start/Idle/Land`, `Jump_Full_Short/Long` | **Yes** | Adult, fantasy/dungeon clothing | n/a — clips ship on the same rig |
| **C. Quaternius base character + UAL1** | 65 bones, own rig | `UAL1_Standard.glb` = **43 clips incl. `Walk`** | **Yes** | **No** — `Superhero_Male_FullBody` / `Superhero_Female_FullBody` only; adult and muscular | **None** — `UAL1_Standard.glb` binds **56 of 56 tracks** to the Quaternius base character |

Notes on the measurements:

- **Option C is a real, free walk cycle.** `assets/models/animations/quaternius/UAL1_Standard.glb`
  (7.27 MB, from the *Standard* free tier of Universal Animation Library 1, CC0) has been
  staged into the repository and imported. It binds to the Quaternius base character with zero
  retargeting, so it is not a hypothetical.
- **Option C's blocker is the body, not the animation.** The same pack's free tier ships only
  two bodies, and its *Regular* and **Teen** bodies are in the paid SOURCE tier. So the free
  path for Option C means an adult superhero silhouette, which is the wrong read for a Grade 3
  learner walking to the sari-sari store.
- **Humanoid retargeting is not needed for any of the three as presented.** Each family's clips
  ship on that family's own rig. `SkeletonProfileHumanoid` / `BoneMap` would only be needed to
  mix families — e.g. driving Kenney's 58-bone rig from Quaternius' 65-bone clips. That has
  **not** been attempted and is not assumed to work.
- **Option B is free and has walk, run and a split jump**, but it means the learner wears
  adventurer's clothing and stands at adult scale, and Kenney would take an NPC role. That is a
  casting decision, not an asset-availability one.

### One consequence that is easy to miss

Adopting a walk clip is not just swapping an animation. A walk cycle that plays at 3.40 m/s
foot-slides badly. A real walk state needs a **third speed tier** for the learner (roughly
1.5–1.8 m/s) plus the input and state-machine work to reach it — the current controller has
run and sprint only. So "add a walk" is a small feature, not a one-line clip swap.

---

## 3. Recommendation

**Keep run-only locomotion for the prototype. Do not move the learner avatar yet.**

Reasons, in order of weight:

1. **The prototype's job is to prove the pipeline, and it does.** Idle, run, jump, gravity,
   grounded jump firing, collision and animation/movement sync are all measured and passing.
   A missing walk clip does not block any of the migration questions the prototype exists to
   answer.
2. **The learner is the one character whose body has to read as a child.** Kenney is the only
   free option measured whose silhouette and clothing suit a Grade 3 learner, and it is already
   scaled to 1.66 m to match the 1.7 m capsule. Trading that for a walk cycle is a bad trade at
   this stage.
3. **There is no third party to appeal to.** Kenney's pack is complete as published; the walk
   clip does not exist at any price. Option C's free tier has the clip but not the body.
4. **The cost of reversing this later is low.** `ModelLibrary` already names characters,
   skins and animation sets in one place, and `player_3d.gd` resolves clips through a
   preference list per state (`IDLE_CLIPS`, `WALK_CLIPS`, `RUN_CLIPS`, `JUMP_CLIPS`). The
   playable Boy/Girl mapping now lives in `scripts/data/character_profiles.gd`; both share
   this rig, so changing a skin is a one-entry change rather than a controller rewrite.

**What must happen before migration builds the real learner:** pick one of the three rows in §2
and record it as a casting decision. This document recommends row A.

---

## 4. If the decision is "we want a walk cycle"

Then the recommendation changes to **Option C with a caveat**, or **Option B**:

- **Option C** gives a real `Walk` clip that binds with no retargeting, at the cost of an adult
  superhero body. It becomes the right answer only if a free or hand-modelled child body
  arrives; the animation side is already solved and staged.
- **Option B** gives walk *and* a proper jump split, at the cost of fantasy clothing and adult
  scale. It is the least work of the two, because the KayKit clips already bind to the KayKit
  rig with no retargeting.
- Either way, the learner controller needs the third speed tier described in §2 before the
  walk clip is worth having.

## 5. What this record does not claim

- It does **not** claim any of these clips look right on a Grade 3 learner in motion. Only
  Kenney has actually been rendered and inspected; Options B and C were measured structurally
  (rig size, clip count, track binding) and not played back in the village.
- It does **not** claim Kenney is close to production art. It is a free CC0 stand-in, and the
  avatar will be replaced before shipping either way.

**Zero-cost policy:** no purchase, subscription, paid tier, account, API key or payment detail
was used to produce any measurement above. Every option in §2 is CC0 1.0 from a free tier.
