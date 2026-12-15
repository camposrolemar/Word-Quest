# Roadside Electrical Infrastructure

Provincial distribution poles, overhead wires and household service drops along the village
street. Decorative only: the line adds no colliders, lights, shadows or per-frame work.

- Geometry: `scripts/gameplay/electrical/` (`utility_pole.gd`, `utility_wire.gd`,
  `electrical_geometry.gd`, `electrical_line_manager.gd`)
- Isolated QA stage: `scenes/world/ElectricalTestScene.tscn`
- Village integration: `VillageWorld._setup_electrical()` → `Electrical/ElectricalLine`
- QA capture tool: `scripts/tools/capture_electrical_qa.gd`
- Test: `scripts/tests/test_electrical_infrastructure.gd`

## 1. Asset decision

Candidate free sources were checked against their original pages, not third-party
listings:

| Candidate | Original source | Licence (verified on the source) | Attribution | Format |
|---|---|---|---|---|
| Utility Pole (Kenney) | `mint.gg/free-3d-models/utility-pole` (Kenney release) | CC0 1.0 Universal | Not required | GLB, 416 tris, 1 texture |
| Electric Pole PSX | `notsospecialgames.itch.io/electric-pole` | CC0 | Not required | Model pack |
| Modular Electricity Poles | `polyhaven.com/a/modular_electricity_poles` | CC0 (site-wide licence) | Not required | glTF/FBX/Blend, 8K textures, 188 MB |

All three are usable in a commercial product with no attribution. None was imported.

**Why custom geometry instead:** the line needs three things a downloaded pole does not
give this project: a *single* merged draw call for the whole street (the village is a
1,300-draw-call scene on Helio-A22-class phones), attachment points the wire geometry can
be generated from so no cable end can float beside an insulator, and silhouette/proportions
matched to the village's own chunky low-poly kit. A 416-triangle GLB would still need one
MeshInstance3D per pole and hand-placed insulator anchors. The project already builds every
3D location procedurally (`FilipinoHouse`, `GymnasiumInterior`, `PhilippineFarm`), so
generated geometry keeps one pipeline, adds no textures and no import settings. No third-party
asset, texture or shader was added, so there is nothing new to attribute.

## 2. Design

Concrete barangay pole, not a city pole:

- 9.0 m tapered 8-sided shaft, 0.205 m radius at the foot to 0.112 m at the top, on a
  0.30 m footing collar sunk 2 cm into the grass. Weathered grey-brown albedo with a
  deterministic three-tone banding down the facets (vertex colour, no texture).
- One 2.30 m timber crossarm at 8.0 m with a bolt plate and two raked braces.
- Three ceramic insulators at 0, ±0.95 m: metal pin, two skirts, cap; conductor seat at
  8.37 m (inside the cap).
- A lower steel bracket at 6.25 m with two small insulators for the secondary
  (household) pair, seats at 6.43 m.
- Two transformers on twelve poles (indices 1 and 9, z = -26 and z = -158), not one per
  pole: 0.60 m galvanised can from 6.42 m to 7.28 m on the road side, lid, two bushings,
  strap and bracket. The line is ~180 m long, so one can at the north end would leave the
  School at the end of a long low-voltage run; two cans is one per ~90 m.
- Conductors: 2.6 cm primary, 1.9 cm secondary, near-black, 6-sided, 10 segments per
  span. Sag scales with the square of the span (`UtilityWire.sag_for_span()`), so the
  shipped 18 m spans keep 0.55 m (primary) and 0.42 m (secondary) and the 24 m Gymnasium
  span hangs proportionally deeper.
- Service drops: two 1.3 cm near-black wires from a pole's secondary pair to two anchors
  on a building, each ending in a 0.16 x 0.22 x 0.16 m grey service head on the wall.

## 3. Placement

Measured against the built village (mesh AABBs within a 0.75 m footprint, terrain excluded),
not assumed from a world axis:

| Pole | Position | Nearest static object | Gap |
|---|---|---|---|
| 1 | (5.2, 0, -8) | clover patch | 5.88 m |
| 2 | (5.2, 0, -26) | flower group | 1.69 m |
| 3 | (5.2, 0, -44) | clover patch | 0.79 m |
| 4 | (5.2, 0, -62) | flower group | 1.90 m |
| 5 | (5.2, 0, -78) | medium rock | 0.59 m |
| 6 | (5.2, 0, -87) | Gymnasium yard fence | 1.19 m |
| 7 | (5.2, 0, -111) | Gymnasium yard fence | 0.70 m |
| 8 | (5.2, 0, -122) | medium rock | 1.96 m |
| 9 | (5.2, 0, -140) | School D roof gutter | 0.05 m |
| 10 | (5.2, 0, -158) | School C roof gable trim | 2.10 m |
| 11 | (5.2, 0, -176) | School C roof gutter | 0.05 m |
| 12 | (5.2, 0, -186) | School C roof gutter | 0.05 m |

- Asphalt half-width is 3.5 m, the pale shoulder 0.65 m and the curb 0.18 m, so the shaft
  (4.995 m at its widest) stands 1.52 m outside the asphalt and 0.93 m outside the shoulder,
  on walkable grass.
- Spans: 18, 18, 18, 16, 9, 24, 11, 18, 18, 18, 10 m. Three deliberate exceptions to the
  18 m nominal spacing:
  - **z = -87 → -111 (24 m)** skips over the Gymnasium: its arched roof reaches x = 4.4,
    so a 9 m shaft at x = 5.2 would grow through the roof. The span crosses above the
    ridge (verified clear by the placement probe).
  - **z = -122** sits 4.7 m south of the School's front building so the School service
    drop can pass under its roof eave.
  - **z = -186** is the last clear roadside spot before the School C frontage; the line
    covers the whole usable corridor from the Home compound to the far end of the School.
- The School poles at -140, -176 and -186 stand 0.05 m from the roof gutters (x 5.51..5.53,
  y 3.42..3.52). The shaft is 0.205 m at the foot and the collar 0.30 m, so the collar
  reaches x = 5.50 and the shaft x = 5.405: no AABB intersection at any height.
- The opposite (west) verge was left without a line: the ROAD signpost stands at x = -5.8,
  z = -14 and the church's walkway and planting begin at z = -26, so no continuous clear run
  exists there. The east verge is clear from the cottage's yard fence (ends z = -1.1) to the
  School.
- The line crosses above the fallen-tree roadblock (z = -20) at 8.1 m, well clear of the
  tree's canopy, and never enters the road, a marker ring, a doorway or the spawn.
- The Cold Spring's 18 m boundary ring used to place a tree at (7, -118), on the verge.
  `_electrical_verge_clear()` now drops ring/scatter trees that would grow through the
  conductors, so the secondary pair runs clear of foliage.

## 4. Service connections

Five drops, each a two-wire branch from the pole's secondary pair (6.43 m) to two anchors:

| Building | Pole | Anchors | Attachment |
|---|---|---|---|
| Home | 1 (z = -8) | (8.85, 2.55 / 2.25, 1.00) | rear wall of the FilipinoHouse, under the 3.05 m eave |
| Church | 2 (z = -26) | (-7.00, 4.45 / 4.15, -34.00) | east nave wall, under the 5.12 m eave; crosses the street |
| Sari-Sari Store | 4 (z = -62) | (10.686, 2.05 / 1.75, -56.50) | road-facing wall, south of the tin serving awning |
| Gymnasium | 6 (z = -87) | (5.15 / 5.45, 4.70, -91.40) | south eave fascia (an open court has no wall) |
| School | 8 (z = -122) | (12.50, 2.95 / 2.65, -127.25) | south end wall of building D, under the 3.55 m eave |

**Not connected, with reasons:**

- **Farm barn** — the kit roof (`Roof_RoundTiles_4x4`) has a 2.11 m eave overhanging
  0.76 m, so any anchor at a usable height (≥ 2.5 m) would sit inside the roof plane.
- **Cold Spring shelter** — same kit roof, 2.48 m eave overhanging 0.76 m. The shelter is
  also set back from the road behind the spring basin and its ring of trees.

Both are documented rather than forced: a drop that clips a roof reads worse than no drop.

## 5. Architecture

1. `UtilityPole.append()` writes one pole into a `SurfaceTool` and returns the next index
   plus its attachment points; `UtilityPole.attachments()` is the same transform, so the two
   cannot disagree.
2. `ElectricalLineManager.build(specs, drops)` folds every pole, then every span between
   consecutive poles (3 primary + 2 secondary cables per span), then every service drop
   (2 wires + 2 service heads), into ONE `ArrayMesh` with ONE vertex-colour
   `StandardMaterial3D`. `SurfaceTool.commit()` gives one surface.
3. The manager owns exactly one `MeshInstance3D` with shadows off. Nothing is re-generated
   per frame, nothing animates, nothing collides.
4. Pole specs live in `ElectricalLineManager.village_road_section()` and the drops in
   `village_service_drops()`, so the isolated stage, the village and the test all build the
   identical network.

## 6. Measured cost (desktop, headless)

| Measure | Before (5 poles) | After (12 poles) |
|---|---|---|
| Poles | 5 | 12 |
| Pole spans | 4 | 11 |
| Cable spans (primary + secondary) | 20 | 55 |
| Service drops (2 wires each) | 0 | 5 |
| Total cables | 20 | 65 |
| Scene nodes added | 2 | 2 (one container, one MeshInstance3D) |
| Mesh resources | 1 | 1 |
| Materials | 1 (shared, static) | 1 (shared, static) |
| Surfaces | 1 | 1 |
| Vertices | 8,732 | 25,180 |
| Triangles | 4,240 | 12,292 |
| Build cost | 11.3 / 12.6 / 17.3 ms | 19.6 / 22.8 / 28.7 ms (min/median/max, 20 builds) |
| Draw calls | 1 | 1 |
| Colliders / lights / shadow casters | 0 / 0 / 0 | 0 / 0 / 0 |

Rendering impact was not profiled on a device; the draw-call and triangle counts above are
the whole of the change. Android hardware was not available for an FPS measurement.

## 7. QA

Captured at 1280x720 from the isolated stage and from the real village (road level, elevated,
side-on, along the line, and close-ups of the Home, Church, Gymnasium and School drops):
`C:/Maglambing-Word-Quest-review/build/screenshots/electrical_qa/`.

The shots were inspected: pole proportions, insulator seats, sag, cable thickness, grounding
on the grass, no clipping with the road, fences, houses, the Gymnasium roof, the School
roofs or the fallen tree. One defect was found and fixed: a Cold Spring boundary tree at
(7, -118) had the secondary pair running through its canopy; the ring now skips the
electrical verge.

## 8. Not done / limits

- Poles carry no collision, so a learner can walk through a shaft. The spec asked for no
  unnecessary physics bodies on decorative infrastructure; adding capsule colliders on the
  verge would also need navigation and camera checks.
- The Farm barn and Cold Spring shelter are not connected (see §4).
- Android device performance: not measured.
