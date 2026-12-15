# Session 8 Step 4 PLAY — Visual Enhancement Asset Manifest

Phase 2 (visual enhancement) downloaded **no new assets**. Every 3D element
below was already vendored in this repository or is code-built. This manifest
records what the PLAY story vignettes and backdrop decor actually use, with
licenses, per the free-asset policy (CC0 preferred; no paid/subscription or
unverified assets).

## Already vendored (reused, not downloaded in this phase)

| Asset | Path | License | Used for |
|---|---|---|---|
| Kenney Animated Characters: Protagonists (rig + Idle/Run/Jump + school skins) | `assets/models/characters/kenney/` | CC0 1.0 (see `docs/ASSET_INVENTORY.md` §3–4) | All Player3D vignette rigs (Jelian, classmates, Lola) and the backdrop guide/classmates |
| Quaternius purse bag | `assets/models/story_props/purse_bag_quaternius.glb` | CC0 (Quaternius, via Poly Pizza pack already in repo) | Purse prop in StoryScene (recoloured pink in code) |
| Quaternius open book | `assets/models/story_props/book2_open_quaternius.glb` | CC0 (Quaternius, already in repo) | Book prop in StoryScene |
| Quaternius Casual2 adult figure | `assets/models/story_props/casual2_quaternius.glb` | CC0 (Quaternius via Poly Pizza, `docs/ASSET_INVENTORY.md` §15) | Adult shopkeeper in the Stage 5 shop vignette (apron panel + counter goods added in code); same casting Libuacan Word Quest already uses |
| "Woman" by Quaternius | `assets/models/story_props/quaternius_woman.glb` | **CC0 1.0** (model page https://poly.pizza/m/AQsd9ngvKU) | Lola Nena in return/lola vignettes (Phase 6): rigged adult-proportioned base scaled to 1.42 m, dressed as a grandmother in code — grey hair cap + bun over the painted hairline, muted mauve palette, hunch, cane held via aimed arms. Downloaded in Phase 6 after verifying the license on the model page. Replaces the Phase-5 Aya Kawa chibi figure (removed; its CC BY attribution no longer applies to shipped content). |

Full vendoring history and verbatim license checks: `docs/ASSET_INVENTORY.md`.

## Code-built in this phase (no license encumbrance)

- Trash bin, reading table, throw-motion dots, platform (`SchoolStoryScene`, pre-existing code).
- Ball (two-tone sphere + band) — deliberately **not** the vendored
  `beach_ball_normalgamer.glb`, which is CC BY 3.0; the code-built ball avoids
  an attribution obligation for an identical read at card size.
- Lola's cane (cylinder + torus hook) in `SchoolStoryScene`.
- Foreground flower beds (soil box, stems, sphere heads) in
  `School3DPresentation._build_flower_beds()` — PLAY-only opt-in.
- Completion trophy (drawn `Control`, pre-existing).

## Sources evaluated but not used

- **Quaternius / Kenney / KayKit character packs:** already vendored (above).
  No free pack offers true Grade-3 proportions beyond the Kenney school
  skins in use (`docs/ASSET_INVENTORY.md` §6).
- **Poly Pizza individual models:** not downloaded this phase; the two
  Quaternius props above were already in the repo from prior Libuacan work.
- **KayKit/Quaternius adult figures** (`farmer`, `worker` GLBs, already
  vendored for Libuacan): not used — construction/farmer reads fight the
  shopkeeper role. Casual2 (above) is used for the shopkeeper only.
- **Lola Nena** history: Phase 4 Kenney-rig elder attempt (rejected on
  render — painted school uniform) → Phase 5 Aya Kawa "Grandmother" GLB
  (CC BY 3.0; rejected in Phase 6 for chibi proportions, head ≈ half her
  height) → Phase 6 Quaternius Woman (CC0, table above): adult proportions
  (~1/7 head), rigged with `Female_Idle`, dressed elder via grey cap/bun,
  muted palette, hunch and cane. Research across Quaternius, Kenney,
  KayKit, Poly Pizza, and OpenGameArt found no CC0 rigged grandmother;
  the only true elderly model (CDmir "Old Lady", CC0, `.blend`-only) was
  converted with a portable Blender and rejected on render (untextured
  clay mannequin, stiff bind pose, stray chair prop, style clash).

## Performance notes

- Vignettes: 320×240 own-world viewports, `UPDATE_ALWAYS` (the house pattern
  proven by School EXPLORE's three live StudentVignettes on top of the
  backdrop). Pool of 3 persistent instances, built once and re-parented;
  hidden rigs pause their AnimationPlayers; at most 3 rigs skin per visible
  vignette. No per-rebuild rig construction.
- Backdrop: existing 1280×720 presentation viewport unchanged; flower beds
  add ~26 low-poly primitive meshes, shadows swept off, no textures.
- No new textures, no new downloads, no increase in backdrop viewport count.
