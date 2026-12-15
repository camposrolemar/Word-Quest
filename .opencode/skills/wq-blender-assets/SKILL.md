---
name: Word Quest Blender Assets
description: "Turn heavy AI-generated or reference models into game-ready low-poly Cartoon 3D assets for Word Quest (props, buildings, furniture) with headless Blender rebuild/reduce and texture baking, strict triangle and texture budgets for low-end Android (Helio A22 class), GLB export verification, and ETC2/ASTC delivery. Use whenever the user mentions Blender, low-poly cleanup, retopology, polycount, baking, normal maps, game-ready models, or making a 3D asset from a picture. No Blender MCP bridge in this project — headless blender -b only."
license: MIT
---

# Word Quest Blender Assets

Read `AGENTS.md` §1/§7 (GL Compatibility, approved Cartoon 3D), `wq-project-core`,
`wq-3d-environment` and `wq-mobile-performance` first. This is an **offline asset-prep
role**: work in scratch space, copy results into `res://assets/models/` only when the
director assigns that explicit file scope. Production player rigs/bones belong to
`wq-character-animation` — this skill does props and buildings, and characters only
when explicitly assigned.

## Hard constraints (project overrides the source skill)

- **No Blender MCP bridge, no socket server** (the upstream skill's `127.0.0.1:9876`
  add-on pattern is rejected here: any local process could execute Blender Python).
  Run jobs headless instead: `blender -b -P <job>.py`. Job scripts live in a
  scratch/temp directory, never in asset folders, and must assign a `result` dict.
- **No paid generation by default.** Meshy/Tripo/image generation: state count and
  cost before any call and get director approval. Reuse an existing asset first.
- **GL Compatibility only.** Delivery is flat-lit `StandardMaterial3D`-friendly
  albedo/normal/ORM textures — no PBR/HDRI/ray-traced previews as truth. Check the
  asset in Godot's GL Compatibility renderer (or a check render matching it), not
  only in Blender EEVEE/Cycles.

## Budgets (Helio A22 class — lower than the upstream desktop table)

Detail goes into textures; silhouette stays in geometry. One material per mesh where
possible — in Word Quest every material is a draw the batcher cannot merge away.

| Type | Triangles | Texture (ETC2/ASTC, mipmaps) |
|---|---|---|
| Small prop | 50–500 | ≤512 |
| Medium prop | 500–2,000 | ≤1024 |
| Building (shared kit pieces) | 150–5,000 | ≤1024 |
| Distinctive building | ≤8,000 | ≤1024 |
| Hero character (only if assigned) | ≤8,000 | ≤1024 |
| Villager/NPC | ≤3,000 | ≤512 |

Going over budget is a question for the human, with what it buys and what it costs —
never a silent delivery.

## Layout conventions

- Raw input: scratch `<name>/` (source GLB/FBX/OBJ + reference image).
- Output: `<name>.glb`, `<name>.blend`, `textures/<name>_{albedo,normal,orm}.png`,
  `compare.png`, `report.md` (triangles before/after, geometry-vs-texture decisions,
  known limits). One Blender file per model; never discard work you did not make —
  if the open file holds other things, work in a new scene and say so.
- ORM packing: R = AO, G = Roughness, B = Metallic (Godot/glTF convention).
  Normal maps OpenGL-style (green up), imported as normal maps.

## The loop (every asset)

1. **Inspect**: import into a fresh scene; report triangles/dimensions/materials;
   render orthographic views and look at them.
2. **Measure before modelling**: ray-cast the source mesh or measure the reference
   in pixels. Scale anchors: door ≈ 2.0–2.1 m, adult ≈ 1.75–1.9 m — match the
   existing village scale (`wq-3d-environment`), do not invent a new one.
3. **Build/reduce**: rebuild clean low-poly for props/buildings (a Meshy-style
   0.5–1.2M-triangle dump is never shipped as-is), or masked decimation passes for
   organic shapes. Anything sticking out of the silhouette (posts, brackets, eaves,
   barge boards) must be real geometry — baked projections streak and expose
   undersides.
4. **UV + bake**: semantic seams (never `smart_project` on a decimated character —
   ~1200 islands), bake albedo from base colour (not the DIFFUSE pass, which turns
   metal black), split sharp edges before selected-to-active bakes.
5. **Review the way the user will**: renders from the actual game camera
   (`VillageWorld` follow angle) **and** perspective close-ups from low angles.
   Zoom into anything suspicious — bake artifacts hide in overviews.
6. **Export, then verify by re-importing** (background Blender re-import or GLB
   inspection): one mesh where intended, correct material maps,
   `doubleSided: false`, clean transforms, ground at z = 0, scale matches village.
7. **Deliver**: `compare.png` (original vs result, overview + close-ups at game
   camera) and `report.md`. Show the image and summarise; list what was not checked.

## Hard-won rules

- Decimate's vertex-group mask is a hard boundary, not a soft weight — use two
  masked passes for per-region budgets. QuadriFlow melts faces/hands at ~12k.
- Drop large hidden faces (plinth tops under walls, roof caps under trim): they
  waste atlas space and VRAM on a phone.
- Every texture ships VRAM-compressed (ETC2/ASTC) with mipmaps; lossless costs
  roughly 4× the memory and headless imports stay lossless unless set.
- Signs/letters are built by script/geometry, never generated images (fake text).
- Characters: no finger bones, ≤4 weight influences per vertex (glTF/Godot carry
  four) — but any rig change to the production player needs
  `wq-character-animation` review first. Mixamo use needs an Adobe-account/licence
  check and the known chin-weight fix; never retarget onto the shipped rig blind.

## Provenance

Adapted from Setcode `blender-game-assets` v1.0.0
(https://github.com/setcodes/gamedev-skills, MIT, Egor Maximov): MCP-bridge
requirement removed in favour of headless jobs, budgets lowered for GL
Compatibility low-end Android, paths/scale bound to Word Quest's village.
Delivery scripts from upstream are **not** vendored by default — vendor a named
script subset only under a separate explicit approval, keeping the MIT notice.
