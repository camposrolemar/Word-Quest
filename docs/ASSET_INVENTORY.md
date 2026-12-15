# Asset Inventory — Cartoon 3D Migration

**Project:** WORD QUEST: SECRET SENTENCE MISSION
**Compiled:** 2026-10-15 — **revised 2026-10-16** after the prototype review-and-fix pass, and
again after **Stage 1 of the location expansion** (the Sari-Sari Store) — and **2026-10-21** to
record the procedural village backdrop (Stage 1 apron, Stage 2 ridge bands) in §10 and the distant
treeline (Stage 3, optimized in Stage 4A) in §11. **2026-10-24:** Boy and Girl now both use the
already-staged Kenney `characterMedium.fbx` rig with different CC0 skins; the Girl adds a
project-authored brown-haired skin derivative and a separate low-poly Head-bone hair layer.
No external model or texture was added.
**Status:** Phase 1 audit + 3D prototype + review-and-fix pass + **Stage 1 of the location
expansion** + the **procedural village backdrop** (§10) + the **distant treeline** (§11).
Android debug exports are built under `build/android/`; no commit, no migration yet.
**Prototype results:** see `docs/PROTOTYPE_REPORT.md`.
**Learner locomotion:** see `docs/DECISION_RUN_ONLY_LOCOMOTION.md`.

---

## 1. Policy this inventory was built under

The project budget is **zero**. The user approved a **FREE ASSETS ONLY** policy with these
binding rules, all of which were followed:

1. No purchases of assets, plugins, tools or subscriptions.
2. No paid-only, Pro, Extra, Source or subscription-gated content was selected.
3. itch.io name-your-own-price packs were taken through the **free** path only.
   **No payment information, no email address, no account, and no API key was ever used.**
4. No credentials, keys or payment details were requested or used to bypass any restriction.
5. Free-tier contents were inspected **after** download and are reported per pack below,
   including what the free tier does *not* contain.
6. Nothing was silently substituted. Every unavailable item is listed as a gap in §6.
7. All packs are CC0 1.0; licence text was read verbatim out of each archive (§4).
8. Donations are optional and were not required for any download.
9. No paid plugins or tools were installed. Only Godot 4.7.2's built-in importers are used.
10. The Kenney All-in-1 bundle was **not** purchased. Kenney packs were taken individually
    from the official `kenney.nl/assets/<pack>` pages.

**Method (zero-cost, no credentials).** itch.io pack pages expose a JSON endpoint
(`POST <pack>/download_url`) that returns the same signed download page a visitor reaches by
clicking *"No thanks, just take me to the downloads"*. From that page, each free upload is
resolved through `POST <pack>/file/<upload_id>` to a short-lived signed CDN URL. Paid
uploads never appear on that page at all, so there is no way for this process to fetch or
trip over paid content. The throwaway helper is kept outside the repository at
`C:\dev\wordquest-assets\fetch_itch_free.ps1`.

---

## 2. Download staging area

All 8 archives were downloaded to **`C:\dev\wordquest-assets\`**, deliberately **outside the
repository**, so that:

- no third-party pack is redistributed wholesale through this repo,
- `.gitignore` does not need to change,
- the original archives remain available to re-derive the imported subset.

**Total staged: 8 archives, 436 MB.** Only the specific files listed in §5 were copied into
`assets/models/`.

| # | Archive | Size | Source (official page) | Licence | Free tier contents |
|---|---|---|---|---|---|
| 1 | `kaykit-adventurers__Free-2.0.zip` | 12.42 MB | https://kaylousberg.itch.io/kaykit-adventurers | CC0 1.0 | **Free 2.0** upload: 6 rigged character GLBs, 31 props/weapons (glTF), 70 FBX, 44 PNG, **2 animation GLBs** (Rig_Medium_General 15 clips, Rig_Medium_MovementBasic 11 clips) |
| 2 | `kaykit-character-animations__Free-1.1.zip` | 14.17 MB | https://kaylousberg.itch.io/kaykit-character-animations | CC0 1.0 | **Free 1.1** upload: **14 animation GLBs** — `Rig_Medium_{General, MovementBasic, MovementAdvanced, CombatMelee, CombatRanged, Simulation, Special, Tools}` + `Rig_Large_{General, MovementBasic, MovementAdvanced, CombatMelee, Simulation, Special}` |
| 3 | `kenney_animated-characters-protagonists.zip` | 0.55 MB | https://kenney.nl/assets/animated-characters-protagonists | CC0 1.0 | 1 rigged model (`characterMedium.fbx`), 3 animations (`idle.fbx`, `run.fbx`, `jump.fbx`), 4 skin PNGs |
| 4 | `universal-base-characters__Universal-Base-CharactersStandard.zip.zip` | 122.99 MB | https://quaternius.itch.io/universal-base-characters | CC0 1.0 | **Standard (free)**: **2 base characters** — `Superhero_Male_FullBody`, `Superhero_Female_FullBody` (Godot/UE glTF + Unity FBX) — plus 8 hairstyles and textures |
| 5 | `universal-animation-library__Universal-Animation-LibraryStandard.zip.zip` | 15.17 MB | https://quaternius.itch.io/universal-animation-library | CC0 1.0 | **Standard (free)**: `UAL1_Standard.glb` (**65-bone rig, 43 clips**) + `UAL1_Standard_RM.glb` (root motion) + FBX equivalents |
| 6 | `universal-animation-library-2__Universal-Animation-Library-2Standard.zip.zip` | 17.87 MB | https://quaternius.itch.io/universal-animation-library-2 | CC0 1.0 | **Standard (free)**: `UAL2_Standard.glb` (**43 clips**) + `_RM` variant + `Mannequin_F` + `.blend` |
| 7 | `stylized-nature-megakit__Stylized-Nature-MegaKitStandard.zip.zip` | 99.27 MB | https://quaternius.itch.io/stylized-nature-megakit | CC0 1.0 | **Standard (free)**: **68 of 116 models** — trees (Common/Pine/Twisted/Dead), bushes, ferns, flowers, clover, grasses, mushrooms, plants, rocks, pebbles, rock paths. glTF + FBX + OBJ + 21 shared textures |
| 8 | `medieval-village-megakit__Medieval-Village-MegaKitStandard.zip.zip` | 153.54 MB | https://quaternius.itch.io/medieval-village-megakit | CC0 1.0 | **Standard (free)**: **176 modular models** — Roof 39, Prop 23, Overhang 20, Wall 20, Stairs 15, Floor 12, Door 8, Corner 8, WindowShutters 8, Window 6, HoleCover 5, Balcony 4, DoorFrame 4, Stair 4 |

`kenney_animated-characters-protagonists.zip` was fetched directly from the official
`kenney.nl` download link; it needs no account or payment.

---

## 3. Licences (verified, not assumed)

Licence files were opened **from inside each archive** and read. All eight packs are
**CC0 1.0 Universal (Public Domain Dedication)**.

| Pack family | Licence file found in archive | Licence |
|---|---|---|
| KayKit Adventurers 2.0 | `KayKit_Adventurers_2.0_FREE/License.txt` | CC0 1.0 |
| KayKit Character Animations 1.1 | `KayKit_Character_Animations_1.1/License.txt` | CC0 1.0 |
| Kenney Animated Characters: Protagonists | `License.txt` | CC0 1.0 |
| Quaternius Universal Base Characters | `License_Standard.txt` | CC0 1.0 |
| Quaternius Universal Animation Library 1 & 2 | `License.txt` | CC0 1.0 |
| Quaternius Stylized Nature MegaKit | `License_Standard.txt` | CC0 1.0 |
| Quaternius Medieval Village MegaKit | `License_Standard.txt` | CC0 1.0 |

CC0 imposes **no attribution requirement** and does not restrict commercial or educational
use. Courtesy credits are still recorded in §7.

Each Quaternius `License_Standard.txt` explicitly states that the Standard build "only
contains a portion of the models" and that the PRO / SOURCE builds hold the remainder —
those are **paid tiers and were not used**.

---

## 4. What was imported into the repository

`assets/models/` — **281 files, 118.30 MB** (source: the archives in §2). 166 of those are
staged *source* files and 115 are Godot-generated `.import` sidecars.

| Folder | Files | Source files | Size | Contents |
|---|---|---|---|---|
| `characters/kaykit/` | 8 | 4 | 0.83 MB | `Ranger.glb`, `Mage.glb` + their `.import` sidecars (textures are embedded in the GLB) |
| `characters/kenney/` | 16 | 8 | 1.99 MB | `characterMedium.fbx`, `idle.fbx`, `run.fbx`, `jump.fbx`, 4 skin PNGs |
| `characters/quaternius/` | 17 | 9 | 14.78 MB | `Superhero_Male_FullBody.gltf` + `.bin` + 7 textures |
| `animations/kaykit/` | 4 | 2 | 1.45 MB | `Rig_Medium_General.glb`, `Rig_Medium_MovementBasic.glb` |
| `animations/quaternius/` | 2 | 1 | 7.27 MB | `UAL1_Standard.glb` — staged during the review-and-fix pass for the locomotion comparison; **not yet used by the prototype** |
| `nature/` | 88 | 52 | 39.31 MB | 16 nature models (`gltf` + `bin`) and 20 shared textures |
| `village/` | 146 | 90 | 52.67 MB | **34** Medieval Village modular pieces (68 `gltf`/`bin` files) and 22 shared textures. **10 of the 34 were added in Stage 1** (§5.6); the other 24 predate it. |

Redundant files were deliberately **not** copied — the KayKit external texture PNGs (the GLBs
embed their textures) and Kenney's `Preview.png`.

**Playable Boy and Girl (2026-10-24).** The two selectable characters are not two rigs. Both use
the already-staged `characters/kenney/characterMedium.fbx`, its 58-bone skeleton and its
`idle` / `run` / `jump` clips. **Boy** uses `skaterMaleA.png`. **Girl** uses
`kenney_skater_girl`, a project-authored derivative of the pack's female skin: the source SVG
(`skaterFemaleGirl.svg`) recolours the hair brown and removes the painted eye-covering locks
and teal streak so both eyes stay clear; `skaterFemaleGirl.png` is the rasterised texture.
Neither changes the mesh, skeleton or clips. The Girl also carries a separate low-poly 3D hair
layer (`scenes/gameplay/player/GirlHair.tscn`, `scripts/gameplay/player/girl_hair.gd`) attached
to the `Head` bone through a `BoneAttachment3D`; it is project-authored geometry, not an
external asset. `scripts/data/character_profiles.gd` owns the skin/hair mapping and
`scripts/data/model_library.gd` registers `kenney_skater_girl`. Ranger and Mage remain in
`characters/kaykit/` as village NPCs only. The pack's original textures, model and animations
are unmodified; only the Girl derivative SVG/PNG was added.

**School Uniform V2 (2026-10-28).** The two playable profiles now wear two further
project-authored derivatives: `characters/kenney/schoolBoyV2.png`
(`kenney_school_boy_v2`) and `characters/kenney/schoolGirlV2.png`
(`kenney_school_girl_v2`). Both are painted **over the original Kenney atlases**
(`skaterMaleA.png`, the girl derivative above), which stay in the repository unchanged —
the previews under `build/_inspect/school_uniform_v1/backup/` are still byte-identical
to them. The Boy gets a white polo with a shaded collar, placket, buttons and chest
pocket over navy shorts; the Girl gets a white blouse with a navy-trimmed collar and bow
over a navy lower garment. Same mesh, skeleton, clips and hair layer as above; only the
albedo changes. The generator, the measured UV atlas and every verification screenshot
live in `build/_inspect/school_uniform_v2/` (see its `README.md`). The earlier
`kenney_skater_*` keys stay registered in `scripts/data/model_library.gd` so the look
can be switched back without restoring a file.

Visual QA for this work is repeatable: `scenes/tools/capture_girl_appearance.tscn` writes the
studio pair/front/side/back and the production village idle/walk/run/jump views;
`scenes/tools/capture_android_landscape.tscn` renders the real selection screen and village at
2400 x 1080 (20:9) into an off-screen SubViewport, because the desktop window cannot be sized
above the physical screen. Both tools use `TestSaveGuard` and write to the review build folder.

Every texture `uri` inside every imported `.gltf` (Quaternius, nature, village) was checked
against the files actually present; the only unresolved references were the two Quaternius
normal maps described in §5.1.

Stage 1's **ten** additional village pieces were staged the same way, through a helper extended
to resolve each `.gltf`'s buffer **and** image URIs
(`C:\dev\wordquest-assets\stage_village.ps1`, kept outside the repository). Because the kit
shares its 22 textures across every piece, the ten additions needed only **20 new files**
(10 `.gltf` + 10 `.bin`) and **0.03 MB** of new model data — no texture was copied twice.

`scripts/data/model_library.gd` is the single place that names every one of these files,
mirroring the existing `scripts/ui/art_library.gd` pattern. It also owns the two measurement
helpers the prototype builds on: `bounds_of()` for static kit pieces and
`skeleton_joint_bounds()` for skinned characters (see §5.5).

---

## 5. Character & animation findings (measured, not assumed)

Verified with Godot **4.7.2.stable**, renderer **`gl_compatibility`**, on a real GPU
(OpenGL 3.3.0 Core, AMD Radeon(TM) Graphics). Rig and binding facts below come from the
prototype's `--selfcheck` pass, which loads each character, plays a clip, and measures whether
bone rotation actually changes:

| Character | Bones | Clips available | Animation result |
|---|---|---|---|
| KayKit Ranger | 23 | 25 (Rig_Medium General + MovementBasic) | **MOVES** — `lowerleg.l` rotated 8.43° over 0.53 s |
| KayKit Mage | 23 | 25 | **MOVES** — `lowerleg.l` rotated 8.43° |
| Kenney characterMedium | 58 | 4 (`Root\|Idle`, `Root\|Run`, `Root\|Jump`, pose) | **MOVES** — `LeftLeg` rotated 8.66° |
| Quaternius Superhero M | 65 | 0 imported | Static T-pose (see below) |

**Headline result: no humanoid retargeting is required for KayKit.** Its characters and its
animation files ship on the *same* 23-bone rig, so clips bind directly. Kenney's do the same
on a 58-bone rig. `SkeletonProfileHumanoid` / `BoneMap` is therefore **not** needed for the
two packs the prototype uses. It would only be needed if we mixed rig families — e.g. driving
a KayKit character from Quaternius' 65-bone Universal Animation Library.

### Problems found and how they are handled

1. **Quaternius glTF references two textures it does not ship (a real defect in the free
   build).** `Superhero_Male_FullBody.gltf` in the *Godot - UE* folder points at
   `T_Hair_1_Normal_png.png` and `T_Eye_Normal_png.png`, but the pack ships
   `T_Hair_1_Normal.png` and `T_Eye_Normal.png`. Import produced
   `ERROR: Can't open file from path ...` and dropped the normal maps. **Worked around** by
   rewriting those two URIs in the imported `.gltf` (documented in the file's header
   comment) instead of duplicating ~8 MB of PNGs.
2. **Animation tracks are authored relative to the *animation file's* scene root**, e.g.
   `Rig_Medium/Skeleton3D:hips`. They never bind to a character until the prefix is trimmed.
   `ModelLibrary._rebase_animation()` deep-copies each clip and rebases its tracks to
   `Skeleton3D:<bone>`, so the imported resource Godot caches is never mutated in place.
3. **Kenney's FBX carries no material**, so the character imports as a plain white mannequin.
   Fixed by applying one of the pack's four original skin textures
   (`ModelLibrary.SKINS` → `skaterMaleA`, `skaterFemaleA`, `cyborgFemaleA`, `criminalMaleA`)
   plus the project's `kenney_skater_girl` derivative for Girl.
4. **Kenney's clip names arrive library-prefixed** (`Root|Idle`, `Root|Run`), so clip lookup
   matches on the segment after the last `|` rather than on an exact name.
5. **Kenney imports at roughly twice human scale.** Its mesh AABB is
   `3.619 × 3.765 × 1.048` — that is a T-pose *arm span*, not a standing height — while its
   skeleton joints span **3.698 units**. A naive AABB-driven scale would be wrong in both
   directions, so `ModelLibrary.skeleton_joint_bounds()` measures joint positions instead,
   and the prototype corrects with `model_scale = 0.45` (≈1.66 m). The same trap applies to
   any skinned pack, so the helper is worth keeping.
6. **Kenney's free tier ships no walk cycle.** Only `Idle`, `Run`, `Jump` and a static
   `0_Targeting Pose`. Locomotion therefore falls back to `Run` at every speed. The
   prototype reports this as `walk=-` rather than papering over it.
   **Documented in `docs/DECISION_RUN_ONLY_LOCOMOTION.md`.** That record also measures the two
   genuinely free alternatives (KayKit's 25 clips incl. `Walking_A/B/C`, and
   `UAL1_Standard.glb`'s 43 clips incl. `Walk`, which binds **56/56 tracks** with zero
   retargeting) and recommends keeping Kenney as the learner avatar.
7. **The Medieval Village kit is a construction set, not a library of buildings.** Its 176
   free models are walls, corners, floors, roofs, doors, windows and props on a fixed grid.
   Nothing in it is a finished house, so every building will have to be assembled. The
   prototype measured the grid rather than guessing it: a floor tile is exactly
   `2.000 × 0.020 × 2.000` centred on its origin, a wall is `2.0 × 3.123 × 0.406` with its
   outer face 0.314 m from the origin, and a roof ridge runs along local Z. Those numbers are
   what the cottage in `village_3d.gd` is placed from.

### Staged village pieces that are deliberately unplaced — reviewed, not forgotten

A count of `ModelLibrary.VILLAGE` keys against `village_3d.gd` shows **twelve** staged pieces
that the prototype never places: five from the original pass, and seven staged in Stage 1 that
the Sari-Sari Store did not need. Each was **checked against its measured bounds** to decide
whether the prototype needs it, and the answer is no for all twelve. They stay in the staging
folder because later locations will want them; plastering them onto the prototype to "use
everything" would add clutter for no reason.

#### 5.5 The five original pieces

| Piece | Measured bounds (m) | What it is | Verdict |
|---|---|---|---|
| `corner_brick` | 0.531 × 3.016 × 0.576 | A brick exterior corner, the material alternative to `Corner_Exterior_Wood` (which the cottage uses). Same role, different material. | **Not needed now.** Worth keeping: the Church or Sari-Sari Store can take it for a masonry corner against a plaster wall. |
| `roof_2x4` | 3.293 × 2.666 × 4.232 | A half-width round-tile roof (footprint ≈3.29 × 4.00 m). The cottage uses the full 4×4. | **Not needed on a 4×4 m building.** Will be needed for anything narrower, or for a porch roof. |
| `roof_front_supports` | 5.486 × 0.231 × 0.655 | Decorative trim along the front of a roof — exposed rafters / fascia for a wide roof span. | **Not needed.** Only visible where the underside is deliberately exposed. |
| `roof_support` | 0.200 × 0.743 × 0.765 | A single rafter brace for an exposed underside. | **Not needed.** The cottage's roof is a closed shell, now with a gable infill (§5.8). |
| `prop_metal_fence` | 1.949 × 2.868 × 0.156 | A 1.95 m wide, 2.87 m tall metal fence panel. | **Not needed** — the yard uses the wooden fence, which matches the reference palette. Right for the Church or Gymnasium district later. |

*Files:* each maps to `assets/models/village/<File>.gltf` — `Corner_Exterior_Brick`,
`Roof_2x4_RoundTile`, `Roof_FrontSupports`, `Roof_Support2`, `Prop_MetalFence_Simple`.

#### 5.6 The seven pieces Stage 1 staged and did not place

Stage 1 staged **ten** pieces and placed **three** — `roof_4x6` (the store's measured roof),
`floor_brick` (its paved apron) and `shutters_closed` (the shop's closed shutters). The other
seven were staged because the location plan already calls for them, and are **not yet placed**.

Their bounds are deliberately **not** tabulated here. This inventory measures a piece when the
building that needs it is being composed, never in advance, so a column of pre-emptive numbers
would be exactly the kind of guessed figure this document exists to avoid. The "read as" column
below comes from the piece's own filename in the kit, not from a measurement.

| Piece | File | Read as | Staged for | Status |
|---|---|---|---|---|
| `roof_6x8` | `Roof_RoundTiles_6x8` | A 6 × 8 m round-tile roof | Church or School | Unplaced — the store needed the 4×6 variant only |
| `stairs_straight` | `Stairs_Exterior_Straight` | Straight exterior steps | A building with a raised floor | Unplaced — the store's floor is at ground level |
| `overhang_long` | `Overhang_Plaster_Long` | A plaster overhang, long bay | A building with a projecting upper floor | Unplaced — both current buildings are single-storey |
| `overhang_short` | `Overhang_Plaster_Short` | A plaster overhang, short bay | The same | Unplaced — same reason |
| `prop_border_corner` | `Prop_ExteriorBorder_Corner` | Paved-border corner trim | Edging a path or apron | Unplaced — the store's apron uses the brick floor tile alone |
| `prop_border` | `Prop_ExteriorBorder_Straight1` | The straight run of that border | The same | Unplaced — same reason |
| `prop_support` | `Prop_Support` | A structural prop / brace | An exposed support | Unplaced — nothing built so far needs a visible brace |

**Staging method:** `C:\dev\wordquest-assets\stage_village.ps1`, outside the repository, which
resolves each `.gltf`'s buffer and image URIs. The ten pieces added **20 files** and **0.03 MB**;
the kit's 22 shared textures were not copied a second time (§4).

---

## 6. Gaps — things that are NOT available for free (reported, not substituted)

| Gap | Detail |
|---|---|
| **No child body type** | Quaternius *Universal Base Characters* free tier ships **only** `Superhero_Male_FullBody` and `Superhero_Female_FullBody` — adult, muscular, semi-realistic proportions. The Regular and **Teen** bodies are in the paid SOURCE tier. No free pack inspected contains true Grade-3 proportions. |
| **No walk cycle for Kenney** | The *Animated Characters: Protagonists* free tier contains **three usable clips only** — `Idle`, `Run`, `Jump`. There is no walk. Movement at any speed therefore plays `Run`. KayKit's free tier does have `Walking_A/B/C`, but only for the 23-bone KayKit rig, which cannot drive Kenney's 58-bone rig without a retargeting step. Quaternius' free UAL1 does contain a `Walk` clip that binds cleanly to its own base character, but the free tier of that pack ships no child-proportioned body to put it on. **Full comparison and recommendation: `docs/DECISION_RUN_ONLY_LOCOMOTION.md`.** |
| **No Church / School / Gymnasium / Cold Spring models** | Absent from every free tier. These must be **assembled** from the Medieval Village modular kit (Wall / Roof / Door / Window / Floor / Stairs pieces) plus the nature kit and water. The **Sari-Sari Store** was the first to be built this way (Stage 1 — `docs/PROTOTYPE_REPORT.md` §3.13); like the others, it has no model of its own in any free pack. |
| **Libuacan Cold Spring** | Modelled as a **spring pool**, not a waterfall (as recorded earlier in the audit). |
| Quaternius PRO / SOURCE tiers | Paid. Not downloaded, not used. |
| Stylized Nature MegaKit completeness | Free tier = 68 of 116 models. |
| Medieval Village MegaKit completeness | Free tier = 176 models (subset). |
| KayKit EXTRA / SOURCE tiers | Paid. Only the FREE uploads were taken. |
| Kenney All-in-1 bundle | Paid. Deliberately not purchased; individual packs used instead. |
| 3D audio / voice-over / music | Not sourced. Out of scope for this phase. |
| Android device performance | **Not verified.** No physical Android device test has been run. The prototype was verified on desktop GL Compatibility only. |

---

## 7. Recommended attribution (courtesy — CC0 does not require it)

> 3D characters and animations: **KayKit** by Kay Lousberg (CC0) — kaylousberg.com
> 3D character and animations: **Animated Characters: Protagonists** by **Kenney** (CC0) — kenney.nl
> 3D characters, animation libraries, nature and village kits: **Quaternius** (CC0) — quaternius.com

---

## 8. Verification performed

| Check | Result |
|---|---|
| `Godot --headless --import` on the real project | **exit 0, zero errors, zero warnings** |
| Main 2D scene headless smoke (`--quit-after 120`) | **exit 0, zero errors, zero warnings** |
| `scripts/tests/run_tests.gd` (full existing suite) | **15 tests run, 15 passed, 0 failed — SUITE RESULT: PASS** (includes `test_activity_return_flow` and `test_prototype_playthrough`) |
| Prototype scene `--selfcheck` (rig/binding diagnostics) | Rig sizes and bone-motion deltas as tabulated in §5 |
| Prototype scene `--verify` (movement / gravity / jump / collision / doorway / store doorway / progression gating / touch / round trip) | Speeds, jump rise, grounded state, stop position, both doorway pass-throughs, the fresh-save unlock gate and the activity round trip all measured; see `docs/PROTOTYPE_REPORT.md` §3.6–§3.13 |
| Prototype scene rendered in a **real window** at 1280×720, 854×480 and 1280×576 | **48 PNGs** (16 shots × 3 sizes) captured on the AMD Radeon GPU, in the external review set (`<project>-review/prototype_screens/`, see §8 *Screenshots*), plus 4 archived "before" frames in its `before/` subfolder and 4 superseded frames in the same folder |
| Manual visual review of the captured frames | Confirmed: learner avatar renders with its skin, Cartoon 3D style reads correctly, cottage and NPCs render, the 2D activity overlay and the real rewards screen render, the doorway is enterable, no clipping at any tested size |
| Android device test | **Not run** — Android performance remains unverified |
| APK export | **Not run** (out of scope for this phase) |

### Screenshots

**The screenshots live outside the repository.** Review captures are build output, not assets:
`res://docs/` is marked with an empty `.gdignore` so Godot never imports them, and the PNGs and
their generated `.import` sidecars were removed from the project once the external copy was
verified byte-for-byte.

> **Removed 2026-10-21.** The whole development capture archive — `world_screens/`,
> `prototype_screens/`, the per-stage before/after folders and `build/screenshots/` — was
> deleted after a verified backup (629 + 198 files, 355.84 MB). It held only development
> evidence, never a runtime asset. The capture harness still writes to these paths when re-run.

Captures are written to the sibling review directory that `scripts/tools/review_paths.gd`
derives from the project path — `C:\Maglambing-Word-Quest-review\` by default,
`<project>-review\` on any machine, overridable with `WORD_QUEST_REVIEW_ROOT`:

| Set | Location (written on capture) |
|---|---|
| Production village shots (20) | `<project>-review/world_screens/` |
| Historical before/after pairs and superseded layout frames | `<project>-review/world_screens/<pair>/` |
| Prototype shots (48 + 4 before + 4 superseded) | `<project>-review/prototype_screens/` |
| 2D UI sheets and per-screen captures | `<project>-review/build/screenshots/` |

**Removed 2026-10-21 — the 48-PNG prototype set** (16 shots at each of three resolutions), from
the prototype after the review-and-fix pass and Stage 1. The index below is kept as the
historical record of what that set contained. Full index also in `docs/PROTOTYPE_REPORT.md` §4.

| File pattern | Shows |
|---|---|
| `01_player_idle_{1280x720,854x480,1280x576}.png` | Kenney learner avatar at rest |
| `02_player_run_*` | Running, `Run` clip |
| `03_player_jump_*` | Airborne, feet clear of the ground shadow |
| `04_scale_player_vs_npcs_*` | Learner beside both KayKit NPCs at the same depth |
| `05_cottage_*` | The kit-bashed cottage from measured modular pieces — open doorway, gable infill, signpost |
| `06_village_overview_*` | Village as a whole |
| `07_interaction_prompt_*` | Standing in the gold ring, signpost prompt, ENTER button, touching the hint band |
| `08_activity_overlay_*` | The real 2D activity running over the 3D world |
| `08_activity_overlay_with_chrome_*` | Same frame with the prototype close strip |
| `09_gable_*` | Close-up of the filled gable triangle |
| `10_doorway_*` | The doorway from inside the aperture, learner standing through it |
| `11_rewards_overlay_*` | The real rewards screen hosted over the village after 5 correct answers |
| `12_back_in_the_village_*` | Back in the same world after the rewards screen's own exit button |
| `13_store_from_the_road_*` | The assembled Sari-Sari Store from the road (Stage 1) |
| `14_store_doorway_*` | The learner standing inside the store through the open west doorway |
| `15_village_with_store_*` | Cottage and store together, opposite sides of the road |

`<project>-review/prototype_screens/before/` held the four pre-fix frames kept for comparison:
`05_cottage`, `07_interaction_prompt`, `08_activity_overlay` and
`08_activity_overlay_with_chrome`, all at 1280×720.

**Superseded:** `prototype_01_player_default.png`, `prototype_02_review_lineup.png`,
`prototype_03_village_overview.png`, `prototype_04_player_closeup.png` are from the earlier
pass. They show the old review lineup, in which the Quaternius Superhero was still a
candidate avatar. Deleted in the 2026-10-21 cleanup.

---

## 9. Decisions

### Resolved

1. **Which character leads the game?** — **Kenney `characterMedium` is the learner avatar.**
   KayKit Ranger and Mage are **NPCs and supporting characters only**. Quaternius Superhero
   is **not** the learner avatar and is not currently used at all (its free tier ships no
   animation clips, so it renders as a static T-pose).
   The trade-off that came with that choice is real and is recorded in §6: Kenney's free tier
   has **no walk cycle**, so the learner plays `Run` for all movement. KayKit's free tier does
   have walk/run/split-jump, but on a different rig.

### Still open

2. **Accept run-only locomotion, or move the learner to a KayKit rig?** **Recommendation
   recorded, decision still open — see `docs/DECISION_RUN_ONLY_LOCOMOTION.md`.** All three free
   options were measured (Kenney 58-bone / 4 clips; KayKit 23-bone / 25 clips incl.
   `Walking_A/B/C`; Quaternius base + `UAL1_Standard.glb` = 43 clips incl. `Walk`, binding
   56/56 tracks with no retargeting). The record recommends **keeping Kenney as the learner
   avatar** and accepting run-only for the prototype, because Kenney is the only measured free
   option that reads as a Grade 3 child, and `ModelLibrary` makes the swap cheap later. Two
   things would change the recommendation: a free or hand-modelled child body to put the
   Quaternius `Walk` clip on, or a decision that adult scale is acceptable for the learner.
3. **Do we need a true child-proportioned body?** If yes, it must either be assembled from the
   free packs or hand-modelled, because no free tier provides one.
4. **Environment composition** — confirm assembling Church / School / Gymnasium / Cold Spring
   from the Medieval Village modular kit is acceptable. **Stage 1 has now demonstrated it** for
   the Sari-Sari Store (`docs/PROTOTYPE_REPORT.md` §3.13): a 4 × 6 m building assembled from
   measured pieces, costing one interaction-table row and no new systems. Twelve pieces are
   staged and unplaced (§5.5–5.6) and are the natural start for the remaining buildings.
   **Awaiting approval before the remaining six locations are scheduled.**
5. **Touch-target sizing at low physical resolutions.** The **prototype now solves this for its
   own controls** (see `docs/PROTOTYPE_REPORT.md` §3.9): a shared `PrototypeUI` module converts
   the 88 px floor into 132 logical px at 854×480 and 110 at 1280×576, so every prototype
   control measures **88 × 88 physical px** at all three tested sizes, with 16 px clearance, a
   5% safe inset and nothing clipped. **The shipped 2D controls were deliberately not touched**,
   so the question for migration is whether the same rule should be applied project-wide. That
   is a decision for whoever owns the 2D theme, not a prototype change.
6. **Prototype scaffolding placement.** The prototype's own close strip (`PrototypeChrome`) now
   sits in the bottom-left safe area so it cannot clip or cover a hosted screen's action row.
   When the 3D world becomes a real screen, that strip should be replaced by an in-world exit
   or a proper back button rather than kept as a separate overlay button.

Nothing in this phase was committed, exported, or migrated. All existing 2D scenes, scripts,
resources and the progression/save contract are untouched.

---

## 10. Procedural backdrop — Stage 1 apron, Stage 2 ridge bands

**Nothing in this section was imported.** The village backdrop is generated in code
(`scripts/gameplay/village_world.gd`, `_setup_apron()` and `_setup_ridges()`) as two `ArrayMesh`
surfaces carrying per-vertex colour, attached as plain `MeshInstance3D` nodes. No file was
downloaded, staged, copied into `assets/`, licensed, or named in `scripts/data/model_library.gd`.
The §4 counts (281 files, 118.30 MB) are unchanged by both stages, and §6 gains no gap because
there was no asset to find. They are **terrain-shaped meshes, not imported terrain assets**: no
heightmap, no `Terrain` node, no collision shape, no dedicated texture — just the shared ground
material recipe plus vertex colour.

| | Stage 1 — apron | Stage 2 — ridge bands |
|---|---|---|
| Shape | 5 closed rings × 96 stations | 9 closed rings × 96 stations |
| Vertices | 480 | 864 |
| Triangles | **768** | **1,536** |
| Draw calls | 1 | 1 |
| AABB | x −115…115, z −266…110, y −0.02…3.22 | x −705…705, z −856…700, y 1.31…33.79 |
| Collision | **none** | **none** |
| Shadows | `SHADOW_CASTING_SETTING_OFF` | `SHADOW_CASTING_SETTING_OFF` |

Together that is **2,304 triangles** — 0.7 % of the 333,657-triangle world recorded when Stage 2
was accepted (the world measures **370,617** triangles today, after Stage 4A; see §11).

### 10.1 Stage 1 — the rounded apron

The plate is a 90 × 236 m rectangle, and before this stage the ground simply stopped at its rim: a
perfectly straight cut with nothing past it but the procedural sky's own ground colour. From the
overview camera and from the far end of the street the village read as a green island.

The apron carries land past that rim. Five concentric loops, each the exact offset of the one
inside it along that loop's outward normal, so the plate's hard 90° corners round off
progressively — 0.05 m corner radius at the seam, 70.05 m at the apron's own edge. 96 stations
around it, one every ~6.8 m of the 652 m rim: coarse enough to keep the whole surface at 768
triangles, fine enough that the rounding reads as a curve rather than as a chamfer.

| Ring offset from the plate rim | 0 | 10 | 25 | 45 | 70 m |
|---|---|---|---|---|---|
| Ring height | −0.02 | 0.55 | 1.30 | 2.05 | 2.60 m |
| Height wobble | 0 | 0.22 | 0.38 | 0.52 | 0.62 m |
| Haze mix | 0 | 0.10 | 0.20 | 0.34 | 0.50 |

- **Seam.** Held 2 cm *outside* the plate and 2 cm *below* it: no overlap, no crack, no z-fight.
- **Material transition.** Vertex colour starts at the plate's own `_ground_colour()` at the seam
  and walks toward `APRON_HAZE_COLOUR` `(0.27, 0.30, 0.24)` over the five rings. The haze colour
  was calibrated in **albedo space from a measured render**, not taken from the art's sRGB hex:
  the first attempt mixed the menu horizon `#C8EEFB` straight in and clipped to (166, 255, 255)
  against the plate's (85, 216, 111) — a cyan glow, not haze. On this build one unit of albedo is
  worth roughly 400 rendered levels, so distance is read from a small desaturation toward a cool
  olive: 85, 216, 111 at the seam to about 90, 187, 120 at the apron's edge.
- **Cost and safety.** 768 triangles, one draw call, **no collider at all**, no shadow pass
  (`SHADOW_CASTING_SETTING_OFF`). It is background surface, not walkable ground: nothing here can
  be stood on, blocked by, or walked into, and `verify_layout.gd` asserts that.

Effect: the rim sits behind a fold of land instead of on the skyline, and the learner's horizon
becomes a soft green fold rather than a cut line.

### 10.2 Stage 2 — the hazy plain and two ridge bands

Stage 2 closes the horizon behind the apron: a hazy plain that hands the meadow out into distance,
then **two crests** separated by a saddle — near crest, saddle, far crest, back slope — as **one
continuous mesh, not two bands with a valley between them**.

- **The camera set the numbers.** The rig sits 5.75 m above the ground (`FollowCamera3D.offset.y`
  4.6 + `LOOK_HEIGHT` 1.15) and pitches 27.6° down through a 62° vertical field, which leaves about
  **3.4° — roughly 40 px — between the horizon and the top of the frame**. A mountain would be cut
  off; a low ridge line fits. Both crests are therefore placed to land between roughly 0.7° and
  2.6° above the horizon from player level.
- **Why they are far.** A band 30 m past the apron's rim read as a berm — "pool coping". Distance
  has to be in front of the land for it to read as distant, so the mesh spends its first ~170 m as
  plain, rising barely 1.5 m, before the ground starts to lift ~260 m past the apron's rim. First
  crest 330 m past that rim, second 490 m.
- **The join.** Ring 0 sits at 66 m from the plate — 4 m *inside* the apron's rim at 70 — and
  0.55 m *below* the apron's edge height at the same station, so the two surfaces overlap and one
  hides the other's seam from every camera. Rings 0–1 also carry the apron's own rim colour *per
  station*, tracking the meadow's local tone instead of stepping to one fixed green (the first
  attempt did step, and drew a hard line down the apron's east rim).

| Ring offset from the plate rim | 66 | 76 | 140 | 240 | 330 | 400 | 470 | 560 | 660 m |
|---|---|---|---|---|---|---|---|---|---|
| Height | −0.55* | 0.15* | 1.8 | 3.6 | 2.2 | 14.0 | 7.0 | 26.0 | 13.0 m |
| Wobble | 0 | 0 | 0.5 | 0.7 | 0.5 | 6.0 | 1.5 | 8.0 | 5.0 m |

`*` relative to the apron's outer edge at the same station, so they inherit its 0.62 m wobble and
the join cannot open. Ring 4's 2.2 m is the shallow dip before the first crest — it stops that
crest reading as a wall growing straight out of the plain. The crest wobbles are metres, not
centimetres, because at 400–700 m out a metre of height is about a tenth of a pixel: 6 m at the
near crest reads as ~4 px of rise and fall, 8 m at the far crest as ~7 px. The first attempt's
1.6 m drew a horizon dead parallel to the plate's rim.

- **Colour.** One intended *screen* tone per ring, converted to albedo at build time through
  `RIDGE_LIT_GAIN` `(1.62, 2.10, 2.35)` — a measured lit-path gain, per channel, not a colour-space
  law. The fit came off the captures: the plate's (0.24, 0.43, 0.19) renders (86, 217, 112), the
  apron's rim (0.255, 0.365, 0.215) renders (90, 181, 121); the first fit was 10–20 % light out at
  the far rings (176, 187, 199 against an intended 150, 176, 190) and was raised until the far
  crest measured (149, 172, 186) and the plain a ring in measured (86, 171, 119). Distance is
  expressed as a **lightening, not a darkening** — each ring further out is paler than the one in
  front of it, into the menu art's mountain blues (`#7C9BB8` / `#5A7B9C`).
- **Cost and safety.** 1,536 triangles, one draw call, no collider, no shadow pass.

### 10.3 Sky/ground colour, and fog stays off

| Setting | Value | Why |
|---|---|---|
| `ground_bottom_color` | `(0.56, 0.64, 0.68)` | retuned by Stage 2 so the sky's ground half carries the same haze tone the ridges do |
| `ground_horizon_color` | `(0.66, 0.76, 0.81)` | same; the far ridge and the sky below the horizon are now one colour family instead of a blue-grey band over a green field |
| `sky_top_color` | `(0.32, 0.62, 0.94)` | carries the review-and-fix pass's value; not moved by this pass |
| `sky_horizon_color` | `(0.62, 0.78, 0.88)` | same |
| `fog_enabled` | **`false`** | and it stays false |

**Fog remains disabled on purpose.** The aerial perspective in these two stages is **baked into the
vertex colours** — the apron's five-step haze ramp and the ridge ring tones — rather than bought
with a screen-space fog pass, which is exactly the per-pixel cost this project is avoiding on
low-end Android under GL Compatibility. Nothing in Stage 1 or Stage 2 turns fog on, and no
Vulkan-only feature (SDFGI, volumetric fog, SSR, compute) is involved.

### 10.4 Verification

Run on 2026-10-20 with **Godot 4.7.2.stable**, `gl_compatibility`, headless; the apron and ridge
blocks are unchanged from their acceptance runs.

| Command | Result |
|---|---|
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import` | **exit 0**, no errors |
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 5` | **exit 0**, no errors |
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tools/verify_layout.gd` | **0 check(s) failed**, exit 0 — prints the blocks below |
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tests/run_tests.gd` | **15 test(s) run, 15 passed, 0 failed — SUITE RESULT: PASS**, exit 0 |

```
  backdrop     : x -115.0 .. 115.0, z -266.0 .. 110.0, y -0.02 .. 3.22
                 1 mesh(es), 768 triangles, 0 collision node(s)
  plate intact : x -45.0 .. 45.0, z -196.0 .. 40.0, unchanged by the apron
  ridges       : x -705.0 .. 705.0, z -856.0 .. 700.0, y 1.31 .. 33.79
                 1 mesh(es), 1536 triangles, 0 collision node(s)
  ridge join   : ring 0 is 4.00 m inside and 0.55 m below the apron rim at all 96 stations
```

`verify_layout.gd` also carries the two budgets that keep these stages from drifting:
`BACKDROP_MAX_REACH` 76 m / `BACKDROP_TRIANGLE_BUDGET` 1,200 for the apron, and the ridge join
assertion above for Stage 2. The "plate intact" line exists because the apron's seam is derived
from the plate's own bounds: if a later change moved the plate, the apron would follow it silently,
so the check pins the plate's rectangle separately.

### 10.5 Visual limits — stated, not glossed

- **The ridges are a silhouette, not scenery.** No texture, no detail geometry, no parallax: the
  colour ramp and the wobbled heights are doing all the work. That is deliberate at 400–700 m, and
  it is also the reason they cannot be inspected for craft the way the buildings can.
- **From player level they occupy a narrow strip.** At 5.75 m eye height the visible horizon is
  ~3.4° ≈ 40 px at the top of a 720 px frame, and the HUD title band covers much of it. The bands
  read clearly in the overview capture (camera 105 m up) and as a thin pale band from the street;
  they do not dominate a destination view, and were never meant to.
- **No FPS claim, no device verification.** 2,304 triangles, two draw calls and zero collision is
  small, but "small" has not been measured on a phone. Desktop GL Compatibility rendering is the
  only evidence behind these two stages; Android performance remains unverified.
- **Nothing was committed, exported or migrated** for either stage, and no game script, scene,
  test, screenshot, project setting or other documentation file was changed to write this section.

---

## 11. Distant treeline — Stage 3, and the Stage 4A crown-only proxy

This is the one backdrop element that **does** come from an imported asset, which is why it has its
own section rather than joining §10: the treeline repeats `tree_pine_1`
(`assets/models/nature/Pine_1.gltf`, Stylized Nature MegaKit, CC0) — already counted in §4 and already
named in `scripts/data/model_library.gd`. **No file on disk was changed, added or re-exported** for
either stage and no licence is added by them: the asset is used exactly as imported, and Stage 4A only
*reads* it.

| | Stage 3 — as built | Stage 4A — crown-only proxy |
|---|---|---|
| Asset | `tree_pine_1`, 2 surfaces | same asset, crown surface only |
| Triangles per instance | 3,947 (3,177 bark + 770 leaves) | **770** |
| Surfaces / draw calls for the batch | 2 / 2 | **1 / 1** |
| Instances | 48 | 48 — **budget unchanged** |
| Treeline triangles | 189,456 | **36,960** |
| Instance AABB | x −369.5…369.1, z −534.1…373.4, y 1.05…20.78 | **identical** |
| Collision | none | none |
| Shadows | `SHADOW_CASTING_SETTING_OFF` | `SHADOW_CASTING_SETTING_OFF` |

### 11.1 Stage 3 — the forest edge

48 instances of `tree_pine_1` in **one `MultiMeshInstance3D`** (`Treeline/DistantTrees`), planted
258–345 m out from the plate's rim on the Minkowski-sum ring described in `village_world.gd`, from a
fixed seed. Two surfaces per tree meant two draw calls for the whole forest. Cost: **189,456
triangles** (48 × 3,947), no collision, no shadow pass.

### 11.2 Stage 4A — the crown-only proxy

Measured with `scripts/tools/measure_treeline.gd`, **3,177 of each tree's 3,947 triangles (80 %) are
its trunk**, which at 258–345 m resolves to a 1–2 px brown foot while the crown is the entire readable
silhouette. The batch now draws the **crown surface alone**:

- the mesh is rebuilt in memory from `surface_get_arrays()`, which returns a **copy**, so the
  **imported resource is not modified**; the crown's material is carried over unchanged;
- the crown is **stretched vertically back into the original tree's bounding box** (crown bottom
  y 2.159 → tree base y −0.235, top → 7.082). That is what preserves the **overall bounds and the
  ground contact**, and with them the culling box, the plate clearance and the crown angle — the
  instance AABB is unchanged, so no trunk floats and no silhouette height is lost;
- **770 triangles per instance, 36,960 for the batch** — a saving of **152,496 triangles**;
- the **world total falls from 523,113 to 370,617 triangles**: −152,496, **≈ 29.2 %** of the previous
  world total;
- **one surface, so one draw call** for the batch instead of two; collision stays at none and shadows
  stay off;
- the **48-instance ceiling and the verifier's triangle budget are unchanged**.

**The trade-off, stated plainly.** This is a **distant proxy, not a complete tree**. The foliage cards
are stretched 1.486× in Y, there is no trunk, and nothing about it is meant to hold up at close range.
It is never nearer than 258 m, and at that distance only the outline and the colour read; staged in a
foreground it would look wrong. What it does preserve is exactly what the horizon uses: height, width,
position and colour.

**A wider crown was tried and reverted.** `TREELINE_CROWN_WIDTH` 1.25 — the only constant that changes
how much horizon one instance covers without adding instances — was captured against 1.0. It changed
**0.137 %** of the frame and made the crowns read as squat cones, so it was reverted to the asset's own
proportion. `treeline_probe.gd` explains why: **18 of the 48 trees are on screen at roughly one every
70 px**, so the separated-line read in the overview is a **density** limit, not a spacing or width one.

### 11.3 Verification

Run 2026-10-21, Godot 4.7.2.stable, `gl_compatibility`, headless.

| Command | Result |
|---|---|
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import` | **exit 0**, no errors |
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 5` | **exit 0**, no errors |
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tools/verify_layout.gd` | **0 check(s) failed**, exit 0 |
| `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tests/run_tests.gd` | **15 run, 15 passed, 0 failed — SUITE RESULT: PASS**, exit 0 |

```
  treeline     : x -369.5 .. 369.1, z -534.1 .. 373.4, y 1.05 .. 20.78
                 48 instance(s) of one 770-triangle mesh (1 surface(s)) = 36960 triangles, 1 batch node(s)
  weight       : 1893 nodes, 833 meshes, 370617 triangles
```

The verifier was **strengthened, not relaxed**, by this change: `TREELINE_MAX_TRIANGLES_PER_INSTANCE`
(1,000) fails the run if the batch ever falls back to the whole tree, and every Stage 3 treeline check —
no collision, one batch, ≤ 48 instances, ≥ 250 m clearance, trunk-foot heights, crown angle ≤ 3.0° — is
unchanged.

**Not verified:** the missing-crown-surface fallback was not exercised by deliberately breaking the
asset, and **no physical Android device was tested — no FPS claim is supported**. 370,617 triangles is
measured geometry, not a runtime measurement.

---

## 12. Phase 2.7 — Philippine farm free-asset integration (2026-12-08)

Asset-first pass for the farm's coconut row, banana clusters and bamboo clumps. Candidates were
downloaded to the staging area outside the repository (`C:\dev\wordquest-assets\` for the previously
staged Quaternius archive; the Vinish GLBs to the session temp dir), measured in-engine (Godot 4.7.2,
`gl_compatibility`: bounds, triangle counts, surface/material inspection), photographed in a preview
scene, and only then integrated. Only the files listed as **integrated** were copied into
`assets/models/nature/`.

| Asset | Creator | Source | Licence | Format / size | Triangles | Farm use |
|---|---|---|---|---|---|---|
| Coconut Palm (`CoconutPalm_Vinish.glb`) | vinish.dev | https://vinish.dev/free-3d-models/jungle | CC BY 4.0 | GLB, 506 KB | 6,884 (6 surfaces, 1 mesh) | **Integrated** — replaces the procedural coconut crown/trunk at the five existing coconut positions; scaled to 4.9–5.6 m total height. Ringed trunk, 18 pinnate fronds + 2 dry, nut cluster. |
| Banana Plant (`BananaPlant_Vinish.glb`) | vinish.dev | same | CC BY 4.0 | GLB, 363 KB | 6,825 (5 surfaces, 1 mesh) | **Integrated** — replaces procedural banana plants in the three clusters (mother + pups by scale), 3.1–3.5 m. Torn paddle leaves, 2 suckers, hanging bunch + purple bud modelled in. |
| Bamboo Clump (`BambooClump_Vinish.glb`) | vinish.dev | same | CC BY 4.0 | GLB, 670 KB | 15,534 (4 surfaces, 1 mesh) | **Integrated** — two clumps (behind the nipa shelter; scenery outside the west fence), 5.6–6.6 m, each with one trunk capsule collider. |

Attribution (CC BY 4.0 condition): the three lines in `scripts/ui/credits_screen.gd` (`CLOSING_NOTES`)
carry the required credit. No model was recoloured or otherwise modified; only uniform in-game
scaling/rotation is applied.

**Audited and rejected** (previewed in the same harness, not integrated):

| Candidate | Source / licence | Why rejected |
|---|---|---|
| Quaternius `Plant_7`, `Plant_7_Big` (from the already-staged Standard zip, §2 #7) | quaternius.itch.io/stylized-nature-megakit, CC0 | 1.0–1.3 m flat card rosettes (48–112 tris); read as ornamental groundcover, not any farm crop. |
| Quaternius `Plant_1_Big` | same | 1.8 m yellow-green bromeliad-like rosette; not a recognizable listed crop. |
| Quaternius `CommonTree_2/4/5`, `Grass_Wispy_Tall` | same | Generic round-canopy trees in the existing village family; using them for named species (mango, lanzones…) would erase the species silhouettes Phase 2.5 built. Filler vegetation is already covered by the integrated subset (§5). |
| Kenney Nature Kit (330 assets) | kenney.nl/assets/nature-kit, CC0 | Download is served through the site's JS modal; no direct file link is exposed (direct media URL returns 403), and the Kenney itch slug does not exist. Not retrieved; background filler need is already met by the Quaternius subset above. |
| Mint vegetable/crop models (68 GLBs) | mint.gg, CC0 stated by source | Harvested produce items (single eggplant/tomato/pepper…) at 13,790–19,984 triangles each in a realistic style. Unsuitable as growing plants by the brief's own rule, and a style/performance mismatch (one realistic pepper ≈ 60× a whole procedural chili plant). None integrated; the Phase 2.5 procedural crops remain. |

**Rendering/performance notes.** All three integrated models use alpha cut-out (MASK → Godot
ALPHA_SCISSOR, transp=2) leaf surfaces with embedded textures; they render correctly under
`gl_compatibility` (verified in windowed captures). Because the batcher skips instances with any
non-opaque surface, these trees draw unbatched (coconut 5 instances × 6 surfaces, banana 9 × 5,
bamboo 2 × 4); every other farm surface still batches. Whole-village headless ready time and batch
surface counts are recorded in the Phase 2.7 report; no leaf colliders were added — each tree keeps
the single trunk/cluster capsule it had procedurally.

---

## 13. Phase 2.7C — botanical replacement pass (2026-12-08)

Stage 12 prototype comparison (procedural vs candidate vs custom v2, one light, consistent scale;
screenshots retained outside the repo under `crop_prototype_27c/`) drove these integrations. Blender
was not available in the development environment and was not installed (project rule: ask first), so
"refined" models below are either used as published or replaced by in-engine custom geometry built
from the same shared meshes/materials as the rest of the farm.

| Asset | Creator | Source | Licence | Format / size | Triangles | Farm use |
|---|---|---|---|---|---|---|
| Taro Plant (`TaroPlant_Polyfork.glb`) | Polyfork | https://polyfork.dev/asset/taro-plant-8c0493 | CC BY 4.0 for the mesh files (commercial use otherwise attribution-free) | GLB, 154 KB, vertex colours, 1 material | 738 | **Integrated** — replaces the procedural gabi plant (same 6 positions, wet patch, tags). Faceted heart leaves with veins on long stalks. |
| Pineapple (`Pineapple_Polyfork.glb`) | Polyfork | https://polyfork.dev/asset/pineapple-bb287a | CC BY 4.0 for the mesh files | GLB, 18 KB, vertex colours, 1 material | 140 | **Integrated as fruit only** — crosshatched body + crown on the new custom rosette plant (36 positions, same tags). |

Attribution: both credit lines are in `scripts/ui/credits_screen.gd` (`CLOSING_NOTES`), per each
licence's file-sharing condition. Polyfork vertex-coloured GLBs import white in Godot unless
`vertex_color_use_as_albedo` is enabled; `PhilippineFarm._place_imported` now enables it on
per-instance material duplicates wherever the mesh carries a colour array (no-op for textured models).

**Audited and rejected in the prototype:**

| Candidate | Source / licence | Why rejected |
|---|---|---|
| Polyfork Banana Plant (779 tris, 3.8 × 5.9 × 3.65 m) | polyfork.dev, CC BY 4.0 (files) | Dry-season look: brown scraggly strips, sparse crown — less recognizable than the integrated Vinish banana. Vinish retained (Phase 2.7B scale fixes kept). |
| Mint Pumpkin Vine Plant (19,124 tris, 1.6 MB, realistic) | mint.gg, CC0 | Growing plant with lobed leaves/blossom, but ~19k realistic triangles per plant at 9 patch positions, and a style clash with the flat storybook crops. Custom v2 squash retained. |
| Polyfork Pumpkin Vine (773 tris) | polyfork.dev, CC BY 4.0 (files) | Correct flat style, but dark teal foliage off-palette and small fruit; custom v2 (veined lobed leaves, blossoms, ribbed fruit) matched the palette better. |
| Small Cassava Plant — free3d.com/3d-model/1552 | free3d.com (page bot-blocked, licence unverifiable) | Rejected on licence-verification grounds alone: the brief requires the exact licence verified before integration, and the listing could not be read. Custom v2 cassava built instead. |
| Kenney Nature Kit | kenney.nl, CC0 | Still not retrievable (JS-gated download; see §12). Polyfork catalogue searched instead: no cassava or papaya exists there (coverage "none"), so both are custom v2 builds. |

**Custom v2 generators integrated** (in-engine geometry, shared meshes/materials):
pineapple rosette (three arching rings with leaf roll), cassava (ringed woody forks, seven
curved palmate leaflets per hand), papaya (single tapered ringed trunk, layered lobed crown,
fruit half-embedded in the trunk), squash (veined lobed leaves, blossoms, ribbed fruit),
pechay (stalk-to-blade two-tone curved leaves), kamote (petiole-connected heart leaves on
trailing vines), and leaf-canopy orchard trees (curved-leaf canopies over small cores;
rambutan fruit gains low-poly spine cones). All keep their Phase 2.5 positions, tags, and
colliders; no new colliders were added.

---

## 14. Phase 2.7D — final botanical polish: asset-source investigation (2026-12-08)

Sources checked before any new modelling (brief §2):

| Source | Finding | Outcome |
|---|---|---|
| Poly Haven (CC0) — `api.polyhaven.com/assets?type=models` | 522 models; plant-adjacent entries are photogrammetry scans (nettle_plant, weed_plant_02, potted_plant_*, island_tree_*, bananas fruit scan). No stylized growing papaya/pineapple/crop plants exist there. | **Rejected** — scanned realism incompatible with the storybook direction. |
| Sketchfab downloadable models | Search pages are JS-rendered and the public search API requires an account token; no candidate could be license-verified or downloaded without credentials (project policy: no accounts). | **Not used** — unverifiable licence/download fails the brief's verify-first rule. |
| ambientCG (CC0) | PBR surfaces/HDRIs library with a small scanned 3D section; no stylized growing-plant models. | **Not used** — wrong asset class. |
| Polyfork catalogue (API `q=` search) | `cassava` and `papaya` return **0 results (coverage: none)**; pumpkin/banana/taro already audited in §13. | Confirms §13 choices; papaya and cassava remain custom procedural (v2 in §13, refined in 2.7D). |

No new files were integrated in Phase 2.7D. Refinements were in-engine geometry only (palmate
papaya lobes, three-segment tapered pineapple leaves with fold roll, species canopy tuning,
petiole-visible kamote, muddy segmented gabi puddles at higher roughness). Blender remains
unavailable in this environment and was not installed.

---

---

## 15. Phase 2.8D — papaya/cassava/mango prototype investigation (2026-12-08, NOT integrated)

Prototype-first pass per brief: existing production builds were compared side by side with downloaded
candidates and improved custom builds (in-engine geometry; Blender unavailable and not installed) in
`scripts/preview/botany_prototype_27d.gd` (temporary harness, removed after capture; screenshots
retained outside the repo under `botany_prototype_27d/`). **No production generator was changed.**

| Candidate | Source / licence (verified) | Measured | Verdict |
|---|---|---|---|
| JellyLion Low Poly Papaya (`PapayaTree_JellyLion.glb`, staged for the prototype only) | jellylion.itch.io/low-poly-papaya-tree, CC0 | 6,648 tris, 9 mesh instances, bounds 6.44 × 5.69 × 6.27 m | Authentic palmate leaf cards, but chartreuse tint off-palette, washed-pale trunk, one oversized fruit. **Not recommended** over the custom build. |
| Stephen Andrew Malcolm — Papaya Trees 01 | sketchfab.com (CC BY 4.0 verified via public API metadata: 5,540 verts, downloadable) | — | **Excluded**: file download requires a Sketchfab account token (401 without one); project policy forbids accounts. Licence itself is fine if the author/user supplies the file later. |
| Improved custom papaya (prototype) | project-authored | ~450 instances (batched), ≈2.3k tris equiv. | **Recommended winner** — seven-lobe palmate blades on petioles, layered young/old leaves, ringed tapered trunk, trunk-attached fruit; matches palette exactly. Awaiting approval to integrate (would replace `_papaya_v2` crown in `philippine_farm.gd`). |
| Improved custom cassava (prototype) | project-authored | ~95 instances | **Recommended winner** — palmate hands of seven tapered lobes on reddish petioles at woody fork tips. Free3D's Small Cassava remains licence-unverifiable (bot-blocked page) and Polyfork has no cassava (catalogue coverage "none"). |
| Improved custom mango (prototype, two iterations) | project-authored | ~225 instances | **Rejected by its own prototype**: seg-box leaf sprays read as crossed sticks at close range in both iterations. Current production mango retained. Mint's CC0 mango (dome canopy) and Sketchfab's high-poly tropical mango were not imported per brief guidance. |

Attribution note: no 2.8D candidate is integrated, so no credits change was made. If the JellyLion or
Sketchfab papaya is later approved, JellyLion (CC0) needs no credit; the Sketchfab model (CC BY 4.0)
would need a Credits-screen line like the Vinish/Polyfork entries.

---

## 16. Phase 2.8E — asset-first investigation (2026-12-08, nothing integrated)

Free-asset search across Sketchfab, Polyfork, Mint, Vinish, Poly Haven, OpenGameArt, itch.io, CGTrader
and Free3D for papaya, whole-plant cassava and mango. Method per candidate: licence verified from the
source page/API metadata, actual download attempted only where access is account-free, in-engine
audit (bounds/triangles/materials) and side-by-side prototype capture against the current production
build. Production farm code was not modified in this phase.

| Candidate | Source / licence (verified) | Download | Verdict |
|---|---|---|---|
| JellyLion Papaya Tree | jellylion.itch.io/low-poly-papaya-tree, CC0 (publisher-stated; no licence file inside the archive) | Yes (3.2 MB GLB measured 6,648 tris, 9 instances, 1 textured + alpha materials) | Prototyped raw and adapted (Godot-side material tints on trunk/foliage, fruit nodes scaled 0.55). Adaptation fixes the washed trunk and oversized fruit, but the current production papaya still matches the palette better and reads more palmate. **Retained as documented fallback, not integrated.** |
| Papaya Trees 01 — Stephen Andrew Malcolm | sketchfab.com, CC BY 4.0 (verified via public API: 5,540 verts) | **No** — API download returns 401 without an account token; project policy forbids accounts | Excluded on access grounds despite a compatible licence. |
| "Papaya" scan (Sketchfab) | sketchfab.com uid 621b70cd…, **CC BY-NC** | Account-walled | Rejected: non-commercial licence + photogrammetry scan. |
| Mint mango tree | mint.gg, CC0 stated | Yes (19,430 tris, 1 textured surface, 3.18 MB GLB) | **Rejected visually**: single smooth dome canopy with bump fruit dots — exactly the generic-ball failure the brief excludes. Photographed in prototype for the record. |
| Sketchfab mango results (130k–4.3M faces, photogrammetry scans) | sketchfab.com, various CC BY | Account-walled | Rejected: scan realism + polygon counts unsuitable for Android storybook farm. |
| Cassava whole-plant searches (Sketchfab "Singkong/Cassava" 121k faces CC BY; "My Cassava" booth model; Free3D Small Cassava page bot-blocked) | sketchfab.com / free3d.com | Sketchfab account-walled; Free3D page unreachable (403) | **No verified free whole-plant cassava asset exists in reach.** The 121k-face scan is also far too heavy. Current production cassava retained per brief §Cassava. |
| Poly Haven models (522), ambientCG, Vinish trees/farm packs, Kenney Nature Kit, OpenGameArt, CGTrader, itch.io search | polyhaven.com / ambientcg.com / vinish.dev / kenney.nl / opengameart.org / cgtrader.com / itch.io | — | No stylized papaya/cassava/mango plants: Poly Haven is photogrammetry scans, ambientCG is PBR surfaces, Vinish trees are generic species (oak/pine/apple/fan palm…), Kenney/OGA/CGTrader downloads are account- or bot-gated, and itch.io's only papaya tree asset is the JellyLion one above. |

Bottom line: no verified free downloadable asset beats the current production papaya, cassava or mango
at this time. The JellyLion papaya is the only viable off-the-shelf fallback (CC0, adaptable in-engine)
if a future phase prefers an imported model over the custom build.

---

## 17. Phase 2.8G — refined papaya crown integrated (2026-12-08)

The user approved the Phase 2.8F custom papaya prototype (`botany_prototype_28f/` screenshots) for
production integration. **Papaya only** — cassava and mango keep their Phase 2.8 builds unchanged.

- **Change (one file):** `scripts/gameplay/philippine_farm.gd` — the crown block inside `_papaya_v2`
  plus two new papaya-only helpers, `_lobe_cone` (flattened pointed cone lobe) and `_palmate_blade`
  (seven-lobe palmate fan from one petiole junction). Three age layers: drooping mature ring on long
  petioles, mid ring, small upright young centre leaves. Trunk, ring bands, half-embedded fruit,
  mulch disc, collider, `crop_id` tag, positions and scale are untouched. No external asset, no
  licence/credit change.
- **Placements:** 3 papaya trees (orchard offsets +5.4/−4.0, −4.9/−3.0, +4.4/+1.1), all tagged
  `papaya` with unchanged metadata.
- **Measured counts (production, tagged tree):** 301 → 141 mesh instances per tree (−160/tree;
  farm authored total 7,420 → 6,940, −480). Triangles by the shared primitive-mesh formula:
  ~4,648 → 5,128 per tree (+480/tree, +1,440 farm) — the Phase 2.8F table compared the old specimen
  *including* its unchanged 4-instance mulch disc (305) against the refined tree alone (141), which
  overstated the saving as −164/tree; the production-consistent figure is −160/tree. Batch surfaces
  stay 70. Isolated first-build profile in a fresh process: 156.4 ms (method differs from the 89 ms
  warm Phase 2.8 baseline, so no build-time improvement is claimed); whole-world ready time in the
  current working tree measured 2.53–2.95 s across repeated headless runs (it includes the unrelated
  school build, so it is not papaya-attributable; Phase 2.8 baseline was 1,374 ms). Android FPS
  remains unverified on a physical device.
- **Verification:** production captures in `farm28g_after/` (28 `capture_location` farm views plus
  papaya overhead and gameplay-with-Tonyo poses): palmate crown reads from front, side,
  three-quarter and overhead; fruit stays attached to the trunk; cassava and mango visually
  unchanged. `test_philippine_farm` PASS, `test_3d_fence_layout` PASS, `test_3d_navigation` PASS,
  `test_3d_nature_collision` same 4 pre-existing `NatureShape005`/`NatureShape029` failures; full
  suite 52/57 passed with the same five pre-existing failure groups as the Phase 2.8 baseline
  (theme, sessions, provenance, word-trail content, nature shapes). No new regressions.

---

## 18. Phase 2.9B — mango botanical redesign integrated (2026-12-08)

The user approved the Phase 2.9A prototype (`botany_prototype_29a/` screenshots). **Mango only** —
papaya (2.8G), cassava, and all other trees are unchanged.

- **Change (one file):** `scripts/gameplay/philippine_farm.gd` — `_mango_v2` replaced (branch
  hierarchy + leaf sprays + fruit from tertiary points), plus `_build_mango_leaf_mesh`,
  `_mango_spray_xf`, `_mango_leaf_clumps`, a shared `_mango_leaf_mesh` created in `_ensure_meshes`,
  and three two-sided `mango_leaf_*` palette materials (flat blades must not vanish from below;
  closed-geometry trees keep the single-sided materials). Positions, scale parameter `s`, trunk
  collider, `crop_id` tag, and fruit count/size (4 clusters × 3) are preserved.
- **Custom geometry:** one shared lanceolate blade (unit length, widest past the middle, pointed
  both ends, raised midrib ridge, arch-to-droop centreline, tip twist; 20 tris). Trunk with root
  flare and bark bands → 5 secondary limbs → 4 tertiary branches each → continuation twigs;
  terminal sprays of 5–9 blades along every branch (deep/mid/light greens). Agreed refinements:
  spray/branch elevation caps remove the prototype's crown fountain, inner filler sprays improve
  centre density, leaf elevation clamp (≤0.95 rad) trims upright edge leaves.
- **Optimization:** instead of ~740 leaf nodes/tree (prototype), leaf transforms are merged per
  tone into **3 ArrayMesh clumps** via `SurfaceTool.append_from` — identical leaf geometry, one
  MeshInstance3D per tone per tree.
- **Measurements (production):** mango tagged tree 37 → 68 instances (farm authored total
  6,940 → **7,002**, +62 across 2 trees); triangles/tree 3,952 → **17,136** (prototype candidate
  was 16,636 at a slightly lower leaf count; the increase is more/larger leaves, accepted for
  recognizability); batch surfaces 70 → **73** (the three new mango-leaf materials); isolated
  specimen build 7.7 ms incl. mulch disc (old mango 1.0 ms; prototype unmerged 5.3 ms — merging
  trades a little build CPU for 10× fewer nodes). Whole-world ready measured 1,471 ms in the
  probe run (this working tree shows large run-to-run variance; no improvement claimed). Android
  FPS remains unverified on a physical device.
- **Verification:** captures in `farm29b_after/` (28 production farm views + 7 mango poses:
  front/side/three-quarter/overhead/leaf and branch close-ups/gameplay with Tonyo) — broad leafy
  canopy, visible branching, fruit attached, no crown fountain; papaya and cassava captures
  unchanged. `test_philippine_farm` PASS, `test_3d_fence_layout` PASS, `test_3d_navigation` PASS,
  `test_3d_nature_collision` same 4 pre-existing failures; full suite 51/57 with the same five
  baseline failure groups plus the intermittent `production_save_integrity` flake (passed in the
  2.8G run; a suite child wrote the production file during this run — no save code was touched).

---

## 19. Phase 2.9D — mango trunk/bark/branch integration (2026-12-08)

The user approved the Phase 2.9C trunk prototype (`botany_prototype_29c/`). **Trunk and branches
only** — the 2.9B foliage (leaf mesh, sprays, clumps, tones), fruit arrangement, papaya, cassava,
positions, scale, collider, and tags are unchanged.

- **Change (one file):** `scripts/gameplay/philippine_farm.gd` — the trunk/branch rendering inside
  `_mango_v2` replaced with the approved woody build, plus helpers `_mango_bark_color`,
  `_mango_add_tube`, `_mango_add_branch` and a vertex-coloured `mango_bark` palette material
  (`_mat_vertex_bark`). Spray-point collection, `_mango_spray_xf` calls, `_mango_leaf_clumps`, and
  the fruit loop are byte-identical to 2.9B (same rng draw order, so foliage transforms are
  unchanged).
- **Geometry:** one merged vertex-coloured bark mesh per tree — trunk tube on a wandering spine
  (radius 0.68 m buried → 0.62 m at ground → 0.16 m at the 2.58 m crown junction) with the root
  flare integrated into the profile and groove lobes at the base; curved tapered branch tubes
  (bézier, collar flares, bases embedded in parent wood) at the exact production endpoints.
  Longitudinal groove/ridge vertex-colour modulation in warm browns; no bands, no gray pole, no
  separate fin cones (rejected in prototyping as spikes).
- **Measurements (production, tagged mango tree):** 68 → **20 instances** (one woody mesh + 3 leaf
  clumps + 4 fruit stems + 12 fruit); triangles 17,136 → **18,368** per tree (leaf geometry
  identical; tubes cost slightly more than rods); farm authored total 7,002 → **6,906** (−96
  across 2 trees); batch surfaces 73 → **74** (the new `mango_bark` material). Specimen build:
  30.4 ms first build / 25.8 ms steady-state in-process (2.9B mango was 7.7 ms — bark tube
  generation in GDScript is the added CPU cost, ~18 ms/tree at build time only); whole-world ready
  shows large run-to-run variance in this tree and no improvement is claimed. Android FPS
  unverified on device.
- **Verification:** captures in `farm29d_after/` (28 production views + 8 trunk poses: front, side,
  three-quarter, trunk/root/junction/leaf close-ups, gameplay with Tonyo) — warm tapered trunk,
  integrated flare, organic limb emergence, identical foliage/fruit; papaya and cassava captures
  unchanged. Regression results recorded in the Phase 2.9D report (farm/fence/navigation PASS;
  nature same 4 pre-existing failures; full suite compared against the established baseline).

---

## 20. Phase 2.9E — mango junction/trunk polish (2026-12-08)

User-requested direct production refinement of the 2.9D woody structure (no prototype cycle).
Foliage, fruit, positions, collider, and tags untouched; rng draw order unchanged.

- **Junctions:** limb tubes now start on the trunk axis deep inside the wood (1.50 m) and exit
  once gradually — previously their bases sat outside the trunk wall, so open tube ends pierced
  the surface as angular star/rosette knots. Collars softened and lengthened (limb 0.15→0.08 with
  `exp(-3t)` decay, tertiary 0.30→0.12, twig 0.25→0.10), groove noise scaled down near exits
  (limbs 0.55, tertiary 0.7, twigs 0.8 of full), and branch spines sampled with more rings
  (limbs 9, tertiary 7) for smooth taper (`pow(t, 0.85)` profile). Tertiary embedding deepened
  0.16 → 0.22 m.
- **Trunk/root:** ten-ring spine with a gentler flare shoulder (0.66 buried → 0.60 ground →
  0.48 at 0.30 m → smooth taper to 0.16 m), removing the slightly pedestal-like bulge while
  keeping the integrated flare and wandering spine. No bands, no fins.
- **Measurements (production):** mango tagged tree still **20 instances**; triangles/tree
  18,368 → **19,348** (+980 from extra smoothing rings); farm authored total unchanged at
  **6,906**; batch surfaces unchanged at **74**. Specimen build 35.8 ms first / 32.1 ms
  steady-state (2.9D was 25.8 ms steady — the extra rings cost ~6 ms/tree at build time only).
- **Verification:** captures in `farm29e_after/` (28 production views + front/side/three-quarter/
  trunk/root/junction/leaf close-ups and gameplay with Tonyo) — smooth organic limb emergence, no
  star knots, balanced base, identical foliage/fruit. `test_philippine_farm` 63/63,
  `test_3d_fence_layout` 35/35, `test_3d_navigation` PASS, `test_3d_nature_collision` same 4
  pre-existing failures; import clean, smoke exit 0, `git diff --check` clean. Full-suite baseline
  unchanged (the independent `test_title_navigation` issue and intermittent
  `production_save_integrity` flake are documented in the 2.9D report and are not caused by this
  change).

---

## 21. Phase 2.9F — mango junction/branching correction (2026-12-08)

Direct production correction of the remaining angular junction wedges (user screenshots after
2.9E). Foliage, fruit, endpoints, rng draw order, collider, and tags untouched.

- **Root cause:** limb tube bases started *outside* the trunk wall, so open tube ends pierced the
  surface at an angle; the exp collar bulge plus full groove-noise lobes at the exit rings formed
  the triangular wedges, and all five limbs converged at one height (mechanical V/X cluster).
- **Fixes in `_mango_add_branch` / `_mango_add_tube` / `_mango_v2`:**
  - Radius **ramps in** from 22% at the buried base to full working diameter by t=0.55
    (smoothstep) — the collar multiplier is removed entirely; taper after emergence unchanged
    (`pow(t, 0.85)`).
  - Groove noise **fades in** over the same zone (15% at base → full by t=0.45 via new
    `noise_ramp`), so emergence rings are round, not lobed; trunk noise scaled to 0.8.
  - Limb spines start on the trunk axis at **staggered heights** (1.90/1.38/1.52/1.72/1.62 m) so
    branches emerge at distributed heights around the trunk; tertiary embedding deepened to
    0.22 m with the same ramp.
- **Measurements (production):** mango tagged tree unchanged at **20 instances**; triangles/tree
  unchanged at **19,348** (same ring counts — radius profile only); farm authored total unchanged
  at **6,906**; batch surfaces unchanged at **74**. Specimen build 40.5 ms first / 38.4 ms
  steady-state this run (2.9E measured 32.1 ms steady; this tree shows large run-to-run variance,
  world ready 1.4–3.4 s across phases — no ready-time claim made).
- **Verification:** captures in `farm29f_after/` (28 production views + central/left/right/upper
  junction close-ups, trunk/root close-ups, front/side/three-quarter, gameplay with Tonyo) — no
  triangular wedges or star knots at any junction, continuous trunk silhouette, identical foliage
  and fruit. `test_philippine_farm` 63/63, `test_3d_fence_layout` 35/35, `test_3d_navigation`
  PASS, `test_3d_nature_collision` same 4 pre-existing failures; import clean, smoke exit 0,
  `git diff --check` clean. The independent `test_title_navigation` issue and intermittent
  `production_save_integrity` flake (2.9D report) are unaffected by this change.

---

## 22. Phase 2.9G — mango branch density pruning (2026-12-08)

Direct production pruning of redundant woody branches (user-requested after reviewing the 2.9F
screenshot). Foliage transforms, fruit anchors, rng draw order, collider, and tags untouched.

- **Pruned:** the k=2 tertiary on every limb (the near-parallel inner branch crowding its
  neighbours) — 5 tertiary tubes removed; continuation twigs removed on k=0 tertiaries as well —
  10 twig tubes removed (15 tertiaries and 10 twigs remain, all five limbs retained). The two
  near-vertical central leaders (limbs 0 and 3) run slimmer (0.175 → 0.155 m base radius) so the
  trunk stays dominant; all other diameters unchanged.
- **Spray preservation:** rng draws and spray entries are identical to 2.9F. Removed branches'
  sprays are redirected to the nearest remaining support (limb endpoint for pruned tertiaries,
  tertiary tip for removed twigs) with identical leaf directions/lengths/counts; fruit anchors
  (k=1 tertiaries, retained) and fruit transforms are exactly as before.
- **Measurements (production):** mango tagged tree still **20 instances** (merged woody mesh);
  triangles/tree 19,348 → **18,368** (−980 = 5 tertiary tubes × 84 tris + 10 twigs × 56 tris);
  farm authored total unchanged at **6,906**; batch surfaces unchanged at **74**. Specimen build
  15.3 ms first / 13.6 ms steady-state this run (2.9F measured 38.4 ms steady under heavier
  machine load — this tree's timings vary widely run-to-run; fewer tubes also reduce generation
  work). No ready-time claim made.
- **Verification:** captures in `farm29g_after/` (28 production views + front/side/three-quarter/
  overhead/central-junction/trunk-close/gameplay-with-Tonyo) — dominant trunk, staggered limbs
  with clear gaps, no crowded V/X bundle, full canopy and fruit intact.
  `test_philippine_farm` 63/63, `test_3d_fence_layout` 35/35, `test_3d_navigation` PASS,
  `test_3d_nature_collision` same 4 pre-existing failures; import clean, smoke exit 0,
  `git diff --check` clean. The independent `test_title_navigation` issue and intermittent
  `production_save_integrity` flake (2.9D report) are unaffected.

## 14. Poly Pizza "Purse" by jeremy (CC BY 3.0) — evaluated, NOT adopted (2026-12-10)

- **Source evaluated:** https://poly.pizza/m/2dTPEuZyLyJ ("Purse" by jeremy),
  GLB 24,448 bytes, 520 triangles, CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/).
- **Outcome:** downloaded and test-framed in the Libuacan SIMULATE purse slot, then
  rejected on proportions alone (long shoulder strap renders small or cropped in the
  ~150px story frame at every framing) and removed from the repo. No attribution is
  owed for an unshipped asset. The shipped story object is the procedural low-poly
  purse in `scripts/ui/libuacan_lost_purse.gd` (Sari-Sari diorama pattern), which
  fills the frame by design. Revisit if a short-handled purse asset appears.


## 15. Story-object models for Libuacan PLAY answer cards (2026-12-10)

Small stylized 3D models rendered once into cached snapshot textures by the
PLAY screen's shared story renderer (`scripts/ui/libuacan_word_quest.gd`).
All files live in `assets/models/story_props/` with generated `.import` files:

| File | Source | Licence | Use |
|---|---|---|---|
| `purse_bag_quaternius.glb` | Quaternius "Bag" via Poly Pizza (poly.pizza/m/Wq1JPPqHZS) | CC0 (QAL terms, no redistribution as standalone pack) | Pink handbag (recoloured Brown/DarkBrown surfaces to storybook pink; code-added torus handle) |
| `beach_ball_normalgamer.glb` | the_normalgamer via Poly Pizza (poly.pizza/m/4IwPTeOmq6c) | CC BY 3.0 - ATTRIBUTION REQUIRED (see credits screen) | Item 16 beach ball |
| `book2_open_quaternius.glb` | Quaternius "Book2_Open" via Poly Pizza (poly.pizza/m/FsCIGEfTEs) | CC0 (QAL) | Item 16 open book; metallic overridden to 0 for GL Compatibility |
| `cottage_creativetrio.glb` | CreativeTrio "Cottage" via Poly Pizza (poly.pizza/m/YDGLLT0emC) | CC0 | Item 17 closed cottages (plank X-braces added in code) |
| `farmer_quaternius.glb` | Quaternius Farmer via Poly Pizza (poly.pizza/m/7pn3R6hPvE) | CC0 (QAL) | Item 18 farmer (+ code hoe/basket) |
| `worker_quaternius.glb` | Quaternius Worker via Poly Pizza (poly.pizza/m/Yg2bQZO6Hj) | CC0 (QAL) | Item 18 caretaker (+ code key ring/key) |
| `casual2_quaternius.glb` | Quaternius Casual2 via Poly Pizza (poly.pizza/m/kZ3DmIoGip) | CC0 (QAL) | Item 18 shopkeeper (+ code apron/counter) and action scenes |
| `key_quaternius.glb` | Quaternius Key via Poly Pizza (poly.pizza/m/bg6e1lfNsO) | CC0 (QAL) | Caretaker key prop |
| `hoe_creativetrio.glb` | CreativeTrio Hoe via Poly Pizza (poly.pizza/m/qSLKS3hk81) | CC0 | Farmer hoe prop |

No textures or external dependencies in any file (flat PBR factors only);
all imported cleanly under GL Compatibility and were visually verified in the
running activity captures. The rejected jeremy long-strap purse (section 14)
remains unshipped.
