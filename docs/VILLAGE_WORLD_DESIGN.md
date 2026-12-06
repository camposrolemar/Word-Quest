# Village World design notes

This file preserves the long-form commentary that used to live in scripts/gameplay/village_world.gd. The production script now keeps only short comments and inline notes; the rationale, measurements and rejected alternatives are here.

**Correction to an earlier assumption:** removing those comments was first estimated at roughly 1.1 s of compile time. That estimate was wrong. Once the script's dependencies were warm, an isolated A/B parse measured about 584 ms with the comments and about 525 ms fully stripped, so the real saving was roughly **59 ms**, not 1.1 s. The comment migration still makes the file easier to navigate, but it is not the loading fix. The measured entry-performance work is in `docs/LOADING_PERFORMANCE.md`.

Each section names the code line that followed the comment block in the original file, so the notes can be read next to the code they explain.

## Original line 3

Before: `const HUD_TITLE_TOP: float = 4.0`

# Throwaway Cartoon 3D village used to review the approved art-direction change.
#
# Scope: prove the pipeline, not ship a level. It builds a painted grass field with a cartoon
# asphalt street, scatters a subset of the CC0 nature kit, places a cottage kit-bashed from the
# CC0 Medieval Village modular kit, puts the Kenney learner avatar under player control, stands
# two KayKit characters in the village as NPCs, and opens the real 2D activity engine as an
# overlay from a world interaction.
#
# Everything here is additive. No existing 2D scene, script or resource is touched, and
# ActivitySession.tscn is instantiated unchanged rather than reimplemented.
#
# HUD bands are in design pixels. They are named here because the HOME button sits below the
# hint band, and `test_3d_back_navigation.gd` checks that placement at more than one aspect
# ratio against the same numbers.

## Original line 22

Before: `const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"`

# The Player Hub is the menu between the 3D journey and the rest of the game. Returning here
# keeps the learner in the adventure flow instead of forcing them back through Character
# Select, and it is reached through SceneRouter like every other production transition.

## Original line 26

Before: `const GROUND_HALF_X: float = 45.0`

--- world -------------------------------------------------------------------
# The village is one street and the learner walks it in one direction: **forward is -z**.
# `CameraRig.offset` keeps the camera behind the player on the +z side looking down -z, the
# player spawns at yaw 0, and every building's entrance faces +z -- so a learner walking -z
# meets each entrance head-on. The journey table below therefore runs along *descending* z.
# That is what makes progress monotonic, and it is why no destination can end up behind the
# learner the way the first layout put the Church, the Farm and the School.

## Original line 47

Before: `const ROAD_KEEP_CLEAR: float = ROAD_HALF_WIDTH + 1.5`

# Half-width of the strip either side of the centreline that nothing may be planted in.
# Boundary rings, crop rows and vegetation are generated on circles and grids that know nothing
# about the street, so without this test a tree or a fence piece lands in the middle of the road
# and the learner walks through its canopy.

## Original line 52

Before: `const ROAD_SHOULDER_WIDTH: float = 0.65`

# Cartoon road dressing. The asphalt stays exactly `ROAD_HALF_WIDTH` wide, so the route and every
# clearance measured against it are unchanged; the pale shoulder and low curb are visual additions
# outside that width.

## Original line 63

Before: `const GRASS_DEEP: Color = Color(0.16, 0.30, 0.12)`

# Grass and road palette. The greens stay close to the accepted plate colour so the apron and ridge
# bands continue to inherit the same meadow tone at the seam; the variation is in the blend, not in
# a new bright hue.

## Original line 77

Before: `const GROUND_DETAIL_CLUSTERS: int = 22`

# A limited second pass of small ground cover, clustered so it reads as meadow patches rather than a
# uniform sprinkle. Main clusters fill the meadow; the roadside quota makes sure there is readable
# detail from the follow camera instead of leaving the verge bare. Grass, clover, flowers, ferns and
# pebbles stay non-colliding; the few medium rocks in this pass get a tight collider through
# `_add_solid_nature_collider()`, because the kit scenes themselves carry none.

## Original line 88

Before: `const MEADOW_GRASS_CLUSTERS: int = 100`

# The visible meadow layer: one `MultiMeshInstance3D` repeating the kit's 155-triangle
# `Grass_Common_Short` surface. The first scatter and the MeadowDetails pass are deliberately
# sparse so they read as accents; this pass fills the grassy verge and the near meadow with
# readable tufts without adding hundreds of nodes or a second material. Clusters are seeded and
# positioned through the same clearances as every other ground prop: road, sites, Farm field,
# markers, spawn, NPCs and existing scenery. The batch casts no shadows and has no collision.

## Original line 97

Before: `const MEADOW_GRASS_ROAD_MARGIN: float = (`

# Keeps the whole tuft outside the asphalt, concrete shoulder and curb. The mesh's own half-width
# is under 0.5 m even at the top of the scale range, so this leaves a visible strip of soil/grass
# beside the curb rather than a tuft growing out of it.

## Original line 106

Before: `const APRON_RING_OFFSETS: PackedFloat32Array = [0.0, 10.0, 25.0, 45.0, 70.0]`

--- backdrop apron -----------------------------------------------------------
# Stage 1 of the world-background treatment: the ground no longer stops at the plate rim.
#
# The plate is a 90 x 236 m rectangle, so from the overview and from the far end of the street the
# village read as a green island -- the rim was a perfectly straight cut, and past it there was
# nothing but the procedural sky's own ground colour. This apron carries *land* past the rim. It is
# a background surface, not a walkable one: it builds no collider at all, and `verify_layout.gd`
# asserts that, so nothing here can be stood on, blocked by or walked into.
#
# Shape: five concentric rings, each the exact offset of the one inside it along that ring's
# outward normal, so the plate's sharp corners round off progressively -- 0.05 m at the seam,
# 70.05 m at the apron's own edge -- instead of staying the four hard corners of a rectangle.
# Height climbs 2.6 m over those 70 m and wanders by up to 0.6 m around the perimeter, which turns
# the learner's horizon into a soft green fold rather than a cut line. Colour is the plate's own
# `_ground_colour()` at the seam, fading toward the approved sky-haze colour outward; that baked
# fade is what gives the distance aerial perspective, which this project cannot afford as a
# screen-space fog pass on low-end Android (see the Stage 1 note in docs/PROTOTYPE_REPORT.md).

## Original line 124

Before: `const APRON_RING_HEIGHTS: PackedFloat32Array = [-0.02, 0.55, 1.30, 2.05, 2.60]`

# Ring height in metres, parallel to `APRON_RING_OFFSETS`. The seam ring sits 2 cm *below* the
# plate surface, so the two meshes can never fight over the same pixels; the rest rise gently,
# which is what hides the rim behind a fold of land instead of leaving it on the skyline.

## Original line 128

Before: `const APRON_RING_WOBBLE: PackedFloat32Array = [0.0, 0.22, 0.38, 0.52, 0.62]`

# How far each ring's height may wander around the perimeter, parallel again. Zero at the seam so
# the join stays flat and exact, growing outward so the outer silhouette is an irregular ridge
# rather than a machined oval.

## Original line 132

Before: `const APRON_HAZE_MIX: PackedFloat32Array = [0.0, 0.10, 0.20, 0.34, 0.50]`

# How far each ring's colour has moved toward `APRON_HAZE_COLOUR`. Zero at the seam keeps the
# plate's vertex colours continuous across it, so there is no colour step where the meshes meet.

## Original line 135

Before: `const APRON_HAZE_COLOUR: Color = Color(0.27, 0.30, 0.24)`

# The backdrop's haze colour, chosen in *albedo* space from a measured render rather than from the
# art's sRGB hex. The first attempt mixed the menu horizon `#C8EEFB` straight in and clipped to
# (166,255,255) against the plate's (85,216,111) -- a cyan glow, not haze. Measured on this build,
# one unit of albedo is worth roughly 400 levels of rendered colour, and a sunlit surface always
# renders brighter than the sky's own ground half (a dark 82,131,75 here). So distance is read from
# a small *desaturation* toward a cool olive -- 85,216,111 at the seam to about 90,187,120 at the
# apron's edge -- rather than from lightening toward the horizon, which only glows.

## Original line 143

Before: `const APRON_STATIONS: int = 96`

# Perimeter stations. The rim is 652 m, so this is one station every ~6.8 m: coarse enough to keep
# the whole apron at 768 triangles, fine enough that the rounding reads as a curve.

## Original line 148

Before: `const APRON_SEAM_RADIUS: float = 0.05`

# Radius of the seam's own corners. It only has to be large enough that every seam vertex has an
# unambiguous outward normal to offset along; the rounding that matters is added by the outer rings.

## Original line 151

Before: `const RIDGE_OFFSETS: PackedFloat32Array = [`

--- distant ridges -----------------------------------------------------------
# Stage 2: the hazy plain and the two ridge bands that close the horizon behind Stage 1's apron.
#
# The camera decides what is possible here, so the numbers come from it. The rig sits 5.75 m above
# the ground (`FollowCamera3D.offset.y` 4.6 + `LOOK_HEIGHT` 1.15) and pitches 27.6 degrees down
# through a 62 degree vertical field of view, which leaves about 3.4 degrees -- roughly 40 pixels --
# between the horizontal horizon and the top of the frame. A mountain would be cut off; a low ridge
# line fits. Both crests are therefore placed to land between about 0.7 and 2.6 degrees above the
# horizon from player level -- the far end of that range is a learner standing at the plate's own
# edge, 70 m closer to the rim than the village -- which is the whole window a learner can actually
# see, while still standing clear of the apron's silhouette from the overview camera 105 m up.
#
# That window is also why the ridges are *far*. A band 30 m past the apron's rim is 30 m past the
# meadow, and at this angle reads as a berm -- the first attempt at this stage did exactly that and
# looked like pool coping. Distant land only reads as distant when there is distance in front of it,
# so the mesh spends its first 170 m being plain: the meadow's tone handed out into haze, rising
# barely 1.5 m, until the ground starts to lift 260 m past the apron's rim, with the first crest
# 330 m past it and the second 490 m.
#
# One mesh, two crests -- not two meshes. The surface starts *inside* the apron's rim
# (`RIDGE_OFFSETS[0]` is below `APRON_RING_OFFSETS[-1]`) and its first two rings ride the apron's
# own edge height, so meadow and ridge share no boundary for a gap to open at: from any camera the
# two surfaces overlap and one hides the other's seam. Everything further out is the same
# continuous surface, so there is no joint anywhere between the meadow and the far crest for sky to
# show through -- which is also why this is one mesh rather than two bands with a valley between.
# Offsets, in the same frame as `APRON_RING_OFFSETS`: distance outward from the *plate's* rim along
# the seam normal. The apron's own rim is at 70, so ring 0 sits 4 m inside it and ring 1 six metres
# outside.

## Original line 182

Before: `const RIDGE_HEIGHTS: PackedFloat32Array = [`

# Height per ring in metres. The first two are *relative to the apron's outer edge at the same
# station*, so they inherit its 0.62 m wobble and the join cannot open; the rest are absolute.
# Ring 4 is the shallow dip before the first crest, which is what keeps that crest from reading as
# a wall growing straight out of the plain.

## Original line 189

Before: `const RIDGE_WOBBLE: PackedFloat32Array = [0.0, 0.0, 0.5, 0.7, 0.5, 6.0, 1.5, 8.0, 5.0]`

# Height wobble per ring, parallel again. Rings 0 and 1 already move with the apron, so they add
# none of their own. The crests get metres, not centimetres: at 400-700 m out, a metre of height is
# about a tenth of a pixel, so the first attempt's 1.6 m of wobble drew a horizon line dead
# parallel to the plate's rim -- the giveaway that the whole thing is a moulded ring. These
# amplitudes are what it takes for the silhouette to actually move: 6 m at the near crest reads as
# roughly 4 px of rise and fall, 8 m at the far crest as roughly 7 px.

## Original line 196

Before: `const RIDGE_COLOURS: Array[Color] = [`

# One intended *screen* tone per ring, for rings 2 and out. Rings 0 and 1 are not in this table: they
# carry the apron's own rim colour per station (see `_ridge_colour()`), so the hand-over tracks the
# meadow's local tone instead of stepping to one fixed green -- which is what the first attempt did,
# and it drew a hard line down the apron's east rim.
#
# The bands are lit by the same material recipe as the apron, so these are converted to albedos by
# `RIDGE_LIT_GAIN` at build time. Measured rather than derived, for the Stage 1 reason -- that pass
# calibrated `APRON_HAZE_COLOUR` down from the raw art hex after the hex came back as a cyan glow --
# so each value below was read off a capture and moved until the rendered pixel matched the intent.
#
# The sequence, outside in: meadow green, plain losing its saturation, the shallow dip, the near
# crest, the saddle, then the far crest in the menu art's mountain blues (`#7C9BB8` / `#5A7B9C`) and
# its back slope. Distance is expressed as a *lightening*, not a darkening: haze scatters light, so
# every ring further out is paler than the one in front of it.

## Original line 219

Before: `const RIDGE_LIT_GAIN: Color = Color(1.62, 2.10, 2.35)`

# The measured lit-path gain: a linear vertex colour on an up-facing surface of this material comes
# back at roughly this multiple once the sun, the sky ambient and the filmic curve are done with it.
# It exists only to turn `RIDGE_COLOURS` from screen tones into albedos.
#
# How it was arrived at, because the number is not a colour-space law and should not be read as one:
# the first fit came from the plate and the apron's rim in the Stage 1 captures -- the plate's
# (0.24, 0.43, 0.19) renders (86, 217, 112), the apron's rim (0.255, 0.365, 0.215) renders (90, 181,
# 121) -- which is right for the meadow but 10-20 % light out at the far rings, where the capture
# came back (176, 187, 199) against an intended (150, 176, 190). The values here are that fit raised
# until the far crest measured (149, 172, 186) in the overview, and the plain measured (86, 171, 119)
# a ring in. Per-channel, not uniform: the green channel is lifted far harder than the red, which is
# why the far ridge's blue-grey needs an albedo carrying more red than blue.

## Original line 232

Before: `const TREELINE_KEY: String = "tree_pine_1"`

--- distant treeline ---------------------------------------------------------
# Stage 3: the forest edge standing on Stage 2's hazy plain. None of it is playable scenery -- the
# nearest tree is 258 m past the plate's rim, far outside anything a learner can walk to -- and the
# batch builds no collider at all, so the treeline cannot be stood on or blocked by.
#
# **Why this distance.** The treeline has to read as *behind* the village and *in front of* the
# ridges, and Stage 2 measured the whole window it has to do that in: the camera leaves about 3.4
# degrees of sky above the horizon, roughly 40 px. The plain Stage 2 draws runs from the apron's rim
# (70 m off the plate) to the first crest (330 m), so a band planted in the middle of it -- the first
# attempt stood at 180-300 m -- sits in the open field in the overview, with 100 px of empty green
# between the trees and the ridge. The band belongs at the *far* end of that plain instead: 258-330
# m out puts the crowns on the swell immediately in front of the first crest, which is what makes the
# horizon read as three layers -- meadow, forest, ridge -- rather than as trees standing in a field.
#
# A tree 14-17 m tall standing 258 m out tops out about 2.9 degrees above the horizon from the
# nearest point a learner can stand on, which is the worst case and still inside the camera's strip.
# At 60-90 m out -- where a tree would be 30-40 px wide and achingly pretty -- the same tree would
# run past the top of the frame and be cut off by the screen edge, and it would hide the ridge
# silhouette Stage 2 was built to show. The scale range is set by that arithmetic, not by taste: it
# is the largest tree the frame allows at the near end of the band, and sizing with it is what turns
# 48 instances into something that reads as a line rather than as 48 lollipops.
#
# **Why the ring is inflated, not swept.** The trees are spread evenly round the plate's outline
# pushed out by their own distance, so a tree stands every ~47 m of that ring and no direction from
# the village is left without one. Which shape that outline is turns out to decide whether the
# horizon works at all. The first attempts swept the ring along the seam loop -- a rounded rectangle
# whose four straight edges are most of its length and whose corners are 16 m arcs. That is the right
# shape for the apron, where the surface is continuous, but as a treeline it is four straight lines of
# trees with a diagonal hole between each pair of them. The overview camera looks straight down one of
# those diagonals, and `treeline_probe.gd` measured a 42 degree stretch of horizon with no tree on it:
# the forest appeared only in the corners of the frame. Spacing the trees by angle instead did not
# help, because the corner of a rectangle subtends almost no angle at all -- the trees just piled
# onto the two edges either side of it. What works is walking the plate's *Minkowski sum* with a disc
# of the tree's own distance: four straight runs joined by 258-345 m quarter-circle corners. Those
# corners are most of the ring's length, so the diagonals fill in, and every point on the shape is
# exactly its distance from the plate, so the forest cannot creep toward the play area. Clumping the
# trees into copses was tried as well and rejected for the same reason as the seam sweep: it
# concentrates them on arcs whose projections overlap and leaves the arc the camera faces empty.
# Position, yaw and scale all come from one fixed seed, so the horizon is the same in every capture.

## Original line 272

Before: `const TREELINE_CROWN_SURFACE: int = 1`

# Which of the asset's surfaces the batch actually draws. `measure_treeline.gd` measured all four
# trees in the kit with bark on surface 0 and leaves on surface 1, so this is the crown. The trunk is
# dropped on purpose -- see the triangle figures below and `_treeline_mesh()`.

## Original line 276

Before: `const TREELINE_COUNT: int = 48`

# Instance budget. The *whole* `tree_pine_1` measured 3,947 triangles (3,177 bark + 770 leaves) and
# 7.317 m tall in `scripts/tools/measure_treeline.gd`, which put the Stage 3 batch at 189,456
# triangles. At 258-345 m a tree is 30-40 px tall, so the bark trunk was four fifths of the batch's
# cost for a 1-2 px brown foot. Stage 4A draws the 770-triangle crown alone: 36,960 for the batch,
# 152,496 fewer triangles for the same silhouette. `TREELINE_COUNT` is still the single number to
# lower if a device profile ever needs the headroom back.
#
# It is also the tree the camera prefers. At 250-345 m a tree is 30-40 px tall, so all that survives
# is its outline, and `tree_pine_1` is the squattest silhouette in the kit -- a 4.945 m crown on a 7.317
# m tree, foliage reaching well down the trunk -- while `tree_common_3` is a narrow 4.063 m crown on a
# 9.425 m trunk that reads as a lollipop on a stick at that size. The pine is 442 triangles dearer and
# looks like a forest; the cheaper tree looked like 48 saplings standing in a field.

## Original line 289

Before: `const TREELINE_OFFSET_MIN: float = 258.0`

# Distance out from the *plate's* rim -- the same frame as `APRON_RING_OFFSETS` and `RIDGE_OFFSETS`,
# which are also measured from the plate rather than from the apron's rim. 258 is the plain's far
# swell and 345 is the rise toward the first crest. The span is drawn per tree, so the belt is 87 m
# deep instead of being a single ring of trunks.

## Original line 295

Before: `const TREELINE_SLOT_JITTER: float = 0.45`

# How far a tree may wander from its slot, as a fraction of a slot. A slot is one forty-eighth of the
# ring, about 47 m of it, so 0.45 is 21 m either way: spacing comes out between 5 and 89 m rather
# than a fixed 47, which is what stops the horizon reading as a fence.

## Original line 299

Before: `const TREELINE_SCALE_MIN: float = 1.9`

# 1.9-2.3 on the 7.317 m asset is 13.9-16.8 m of tree: mature pines, and the largest the 3.4 degree
# frame budget allows at the near end of the band. The low end is where the height spread comes from;
# the high end is set by the camera, not by taste.

## Original line 304

Before: `const TREELINE_CROWN_WIDTH: float = 1.0`

# How much wider than tall a crown is drawn. 1.0 is the asset's own proportion, and Stage 4A tested
# the one alternative worth testing: 1.25, which is the only constant that changes how much horizon
# each instance covers without adding instances. The overview measured 18 of 48 trees on screen at
# roughly one every 70 px; at 1.25 the crowns read as squat cones and the frame changed by 0.14 %,
# so the separated line is a *density* limit, not a spacing or width one. Kept at the asset's own
# proportion for that reason, and because Stage 3 already found wider crowns read as flat blobs.

## Original line 311

Before: `const TREELINE_SINK: float = 0.30`

# The mesh's own base sits 0.235 m below its origin, so every instance is dropped a further 0.30 m.
# The trunk foot then ends about 6 cm under the plain. That is invisible at this distance and it is
# what guarantees no trunk floats: the surface under each tree is interpolated from the same ridge
# table the plain is drawn from, so what is being hidden is float noise rather than metres.

## Original line 318

Before: `const SITE_HOME: Vector3 = Vector3(9.0, 0.0, 4.0)`

--- journey ------------------------------------------------------------------
# The eight stops in the order the learner meets them, stepping down -z with the road on x = 0.
# Every builder lays its own geometry out *relative* to its centre, so this table is the whole
# layout: moving a location is an edit to one line here, and `LOCATION_MARKERS` below reads its
# anchors back from the same constants.
#
# Spacing is 20-22 m between stops, which is enough that the widest boundary features -- the Farm's
# 14 m tree ring, the Gymnasium's 12 m yard depth, the Cold Spring's 18 m tree ring -- do not
# reach a neighbour. Each site stands on the side of the road that leaves its widest collider
# clear of `ROAD_KEEP_CLEAR`, and every signpost stands in the gap between its own entrance and
# the road, so the learner always walks up to a post from the street.
#
# The Sari-Sari Store is the one site whose front wall faces -x rather than +z. It is therefore
# on the east side, where that front faces the street; everything else faces +z and is
# approached head-on by a learner walking -z.

## Original line 345

Before: `const SITE_SCATTER_CLEAR: Array[float] = [8.0, 0.0, 8.0, 11.0, 16.0, 13.0, 19.0, 16.0]`

# How far each site's own scenery reaches from its centre, parallel to `SITE_ORDER`. Now that
# the field scatter covers the whole street, `_setup_props()` rejects any candidate inside one
# of these so a random bush cannot stand in a doorway. The Road stop is a signpost only, so it
# clears nothing.

## Original line 356

Before: `const NATURE_TREE_TRUNKS: Dictionary = {`

--- solid nature -------------------------------------------------------------
# The Stylized Nature kit ships mesh-only scenes: instantiating one gives a Node3D with a single
# MeshInstance3D child, no StaticBody3D and no CollisionShape3D. The first scatter, the meadow
# detail pass and four boundary rings therefore placed trees and rocks the learner could walk
# straight through. These measurements are the shapes that stop that, and nothing else.
#
# Trees get a capsule around the trunk only, never the crown. The radius/height/offset below come
# from the assets' own vertex bands: below roughly y = 3 m the common trees are a 0.5 m-radius
# trunk, the pine is a slender 0.22 m trunk, and `tree_twisted_1` is the broad, leaning banyan-like
# tree whose base spans about x -1.37..1.24 and z -1.34..0.84 by y = 0.35 m. Its 1.25 m capsule,
# offset slightly toward +x/-z, covers 97% of the measured vertices between y 0.35 and 1.8 m; the
# three percent it leaves outside are the outermost buttress-root tips, not the walk-through core.
#
# Medium rocks use their measured Mesh AABB, scaled with the instance and rotated to its yaw. Pebbles
# and every soft plant are deliberately absent: decorative ground cover must never block the learner.

## Original line 378

Before: `const NATURE_ROAD_CLEARANCE: float = 0.05`

# A solid prop's measured footprint has to leave this much space between its nearest face and the
# painted edge of the 7 m road. One large roadside boulder needed 0.44 m of outward placement; every
# other tree and rock was already clear. Checked by `_nudge_solid_nature_clear_of_road()`.

## Original line 382

Before: `const STATIC_BATCH_ROOTS: Array[String] = [`

--- learner avatar ----------------------------------------------------------
# Kenney's characterMedium is the approved primary learner avatar: an ordinary kid in
# everyday clothes, which is the right read for a Grade 3 classroom. Its free tier ships
# three clips only (idle, run, jump), which is enough for exploration and is reported as a
# limitation in docs/PROTOTYPE_REPORT.md.
# Building kits are assembled from hundreds of small mesh nodes, and this village is drawn
# on a GL Compatibility phone target where draw calls, not triangles, are the scarce
# resource. These roots are safe to merge: their meshes are static, their colliders live on
# sibling bodies, and every authored node stays in the tree (hidden) for tests and tools.
#
# ColdSpring is deliberately absent. Most of its 91k triangles are the low-poly rock ring,
# and merging those rocks removes the per-rock frustum culling and generated LOD selection
# that keeps a distant pool cheap. Keeping its 96 separate draws costs less than drawing
# the whole ring whenever any part of it is on screen.

## Original line 406

Before: `const PLAYER_SCALE: float = 0.45`

# Kenney's FBX imports at roughly twice human scale: its skeleton joints span 3.698 units.
# 0.45 puts the avatar at about 1.66 m, which matches the 1.7 m collision capsule and reads
# as a child standing next to the KayKit adult-scale NPCs (2.28 m as imported).

## Original line 410

Before: `const PLAYER_SPAWN: Vector3 = Vector3(0.0, 1.0, 17.0)`

# The learner starts on the street just south of Home, facing -z, so Home and its signpost are
# ahead of them rather than behind. Far enough back that the first post is not already inside
# `INTERACT_RANGE`, which would open the prompt on the first frame.

## Original line 414

Before: `const NPC_KEYS: Array[String] = ["kaykit_ranger", "kaykit_mage"]`

--- NPCs --------------------------------------------------------------------
# KayKit's Ranger and Mage are approved as NPCs and supporting characters, never as the
# learner avatar. Both share the same 23-bone rig and its 25 free clips.

## Original line 422

Before: `const NPC_LINE_Z: float = -5.0`

# The two villagers idle on the east shoulder between Home and the Road, clear of the street
# itself: `NPC_LINE_START_X` is deliberately outside `ROAD_KEEP_CLEAR` so the learner walking the
# road past them has to step around nobody.

## Original line 428

Before: `const COTTAGE: Vector3 = SITE_HOME`

--- cottage -----------------------------------------------------------------
# Kit-bashed from the Medieval Village modular kit. Every offset below comes from
# measure_models.gd rather than from guesswork: a floor tile is 2.0 x 2.0 m centred on its
# origin, and a wall is 2.0 wide x 3.123 tall with its outer face 0.314 from its origin.

## Original line 435

Before: `const CORNER_BRICK_CENTRE_Y: float = 1.501`

# `Corner_Exterior_Brick`'s own bounds, measured: 0.531 x 3.016 x 0.576 m whose bounds centre sits
# 1.501 m above its base. `place_centred` puts a piece's *bounds centre* on the point it is given,
# so a corner pilaster placed at y = 1.501 stands on the ground and reaches y = 3.009 -- just under
# the 3.123 m wall head, instead of floating most of a metre up.

## Original line 443

Before: `const CAMERA_DEFAULT_OFFSET: Vector3 = Vector3(0.0, 4.6, 6.6)`

--- camera framing ----------------------------------------------------------
# The follow rig's default pose. `offset` is the arm from the anchor back to the camera
# (the rig looks at the anchor at `FollowCamera3D.LOOK_HEIGHT`), and `look` biases what it
# looks at without moving the camera. A marker may override either one when the default
# north-facing stance does not frame its destination -- the Sari-Sari Store's west-facing
# shopfront is the one that needs it.

## Original line 451

Before: `const CAMERA_CLEARANCE_RADIUS: float = 4.5`

# How far around the spot the follow camera sits while the learner stands on a marker a
# generated tree or plant may not be. The default arm is 6.6 m, so a boundary-ring tree
# planted on that spot has its crown around the lens; the School's 18 m ring did exactly
# that and filled the right third of its arrival frame.

## Original line 462

Before: `const SPRING_WATER_SHADER: Shader = preload("res://resources/water/spring_water.gdshader")`

# One blended draw over the pool's opaque bed. See `resources/water/spring_water.gdshader`: the
# ripples, depth ramp and sky tint are all procedural, so the effect needs no texture assets and
# stays inside GL Compatibility.

## Original line 467

Before: `const WINDOW_HOLE_BASE_Y: float = 1.13`

# The window opening in `Wall_Plaster_Window_Wide_Flat`, measured with the same opening probe as
# the door: local x covers most of the wall and local y 1.13..2.34. The wall is a solid surface
# with a brick-surround opening rather than a hole in it, so these are where the shutters, the
# sill and the box have to land.

## Original line 473

Before: `const DOOR_OPENING_HALF_WIDTH: float = 0.619`

# The door wall's opening, measured -- not read off the piece's name -- with
# `measure_models.gd`'s opening probe. `Wall_Plaster_Door_Flat` genuinely has a door-shaped
# hole in it: rays fired straight through the panel report solid edge to solid edge except for
# local x -0.619..0.619 from the floor up to local y 2.082. The only thing blocking the
# doorway was this file's own AABB collider, which filled the hole in.

## Original line 480

Before: `const GABLE_BASE_Y: float = 3.00`

# Gable infill, measured with `measure_models.gd`'s underside probe. The roof shell's
# underside above the door wall sits at nearly the wall head next to the eave (world y 3.16 at
# x +/-1.5) and climbs to y 5.37 on the centreline, crossing the wall head at x 1.478. Until
# now nothing filled that triangle, so the roof's underside showed straight through it. The
# infill sits on the straight line through the measured samples with 0.03-0.09 m of clearance
# everywhere, and its base is dropped to y 3.00 so it tucks behind the wall head rather than
# leaving a seam along the top of the wall.

## Original line 497

Before: `const STORE: Vector3 = SITE_STORE`

--- sari-sari store ----------------------------------------------------------
# Stage 1 of the environment expansion: one representative location built with the same
# measured workflow as the cottage, to prove the workflow repeats before it is used six more
# times. Chosen because it is the most recognisably Filipino civic building to a Grade 3
# learner and because it needs the workflow's *whole* range -- a rectangular footprint, a
# different roof piece with its own gable ends, a door, shop windows, a paved apron, a sign and
# its own activities.
#
# 2 tiles wide x 3 tiles deep = 4 m x 6 m, deliberately not square. The cottage is 4 x 4, so a
# square store would not have exercised the roof choice at all.

## Original line 509

Before: `const STORE_APRON_TILES: Vector2i = Vector2i(2, 3)`

# Front apron, paved, runs from x = STORE.x - 2*tiles.x - 2 to the shop front. A paved apron is
# what makes a small shop read as a place people stop, rather than a shed in a field.

## Original line 513

Before: `const STORE_ROOF_KEY: String = "roof_4x6"`

# The roof piece the store's footprint needs, from the measurement:
#   Roof_RoundTiles_4x4  = 5.513 x 5.561 m -> fits the cottage's 4 x 4 m walls (0.75 m eaves)
#   Roof_RoundTiles_4x6  = 5.513 x 7.572 m -> fits this 4 m x 6 m building (0.75 m / 0.79 m)
# and its underside profile measured at the wall plane is the same line to within 5 mm at every
# probed point (see measure_models.gd's underside probe), so the cottage's gable infill
# geometry applies here unchanged -- which is the reuse this stage is meant to prove.

## Original line 520

Before: `const STORE_ROOF_CENTRE_Y: float = 1.601`

# Measured Roof_RoundTiles_4x6 bounds centre: (0.000, 1.601, 0.000). Placing the piece by its
# bounds centre therefore lands its origin exactly on the wall head, as the cottage's does.

## Original line 523

Before: `const STORE_SIGN_WIDTH: float = 2.60`

# Width of the shop board, in metres, used for both the wall sign and the interaction
# signpost. Measured from the piece list: a 4 m wide building needs a board that does not
# swallow the door.

## Original line 527

Before: `const ROOF_6X8_SIZE: Vector3 = Vector3(8.250, 5.672, 9.683)`

--- church -------------------------------------------------------------------
# `Roof_RoundTiles_6x8`, measured with `scripts/tools/measure_roof_profile.gd`. That tool fires
# rays up and down at several z planes on purpose: a first version fired along the gable wall plane
# only and reported a *non-monotonic* underside (y falling to 0.446 at |x| = 2.625, then rising to
# 0.859 at |x| = 2.875), which is not a roof surface but the gable end's own rake boards. The shell
# is prismatic along the ridge -- identical to four decimals at the mid-ridge plane and at both
# gable planes -- and its underside is:
#
#   bounds   8.250 x 5.672 x 9.683 m, bounds centre (0.000, 2.054, 0.013)
#   underside, local y at local |x|:  0.125 -> +3.7416 ... 2.625 -> +0.4460 ... 3.625 -> -0.6158
#   top,      local y at the ridge:   +4.846
#
# The pitch is not constant: 1.40 m per metre beside the ridge and 1.05 beside the eave, changing
# at |x| = 2.625 m. That one kink is why the church's gable ends are filled from this profile
# rather than from the cottage's single triangle.

## Original line 544

Before: `const ROOF_6X8_RIDGE_TOP_Y: float = 4.846`

# Measured top of the ridge cap, local y. The shell is 0.5-0.6 m thick along its whole slope and
# 1.10 m thick at the ridge, so this -- not the underside -- is what anything on the roof has to
# clear, and it is why a cross seated at the gable's apex disappears: from 7.327 m up to 8.431 m
# the ridge is solid tiles.

## Original line 549

Before: `const ROOF_6X8_PROFILE: Array[Vector2] = [`

# Measured underside of `roof_6x8`, (local |x|, local y), ridge side first. It stops at 3.625 m
# because the samples past that are the eave board's own bottom edge, not the tile surface.

## Original line 558

Before: `const CHURCH_WIDTH: float = 8.0`

# The eave the cottage and the store both end up with: their roofs' half-extents exceed their 4 m
# and 6 m footprints by 0.757 m and 0.786 m. The church is 8 m across and the widest roof the kit
# ships is 8.250 m, so put on unscaled it would leave 0.125 m of eave -- less than half the wall's
# own 0.314 m thickness, which puts the roof edge *inside* the wall. Widening the 6x8 piece along
# its slope axis to 8.0 + 2 * 0.757 = 9.514 m restores that overhang. The scale is along one axis
# only, so the piece's height, and therefore where its underside meets the wall head, are
# unchanged; the roof's pitch flattens by the same 13% and is reported as a deliberate consequence.

## Original line 568

Before: `const CHURCH_CENTER: Vector3 = SITE_CHURCH`

# The Church's own ground, in metres: a 4 x 4 tile footprint, so every wall plane is 4 m from the
# centre. Hoisted out of `_setup_church()`'s locals so the keep-clear rule that keeps other
# locations' props out of the churchyard is derived from the same numbers as the building.
#
# It sits west of the street so that its churchyard fence clears the road. The yard is an
# 11.2 x 11.4 m rectangle, not a 6 m ring: a 6 m circle cuts through the 8 x 8 m roof's 6.73 m
# corners. Its east fence at x = -5.4 is 0.4 m outside `ROAD_KEEP_CLEAR`, so the churchyard and
# the street stay separate and the learner walks past the yard rather than through it. The
# 4.4 m south gate spans both the church door and the marker.

## Original line 587

Before: `const CHURCH_CROSS_SEAT: float = 0.15`

# How far the front cross's base is sunk into the roof's ridge cap, so it stands on the roof rather
# than floating above it the way the old 4.5 m wall-height constant left it (the cross used to hang
# 0.71 m clear of the ridge). Seated against the ridge and not at the gable's apex because the apex
# is *inside* the shell -- see ROOF_6X8_RIDGE_TOP_Y.

## Original line 592

Before: `const GYM_HALF_WIDTH: float = 8.0`

--- gymnasium and school roofs ------------------------------------------------
# Both buildings are roofed with the same `roof_6x8` piece, and both keep yaw 0: the piece's ridge
# is prismatic along its local z and its slope runs along local x. That was measured from the
# vertices rather than assumed from the 6x8 name -- every vertex above local y = 4.5 lies within
# |x| < 0.34 m and spans the full local z, and height correlates -0.995 with |x| but -0.07 with
# |z|. The Gymnasium is 16 m across and the School 8 m, and the piece is only 8.250 m across its
# slope, so each is widened along that one axis as the Church is.
#
# The last measured point of the tile surface is |x| = 3.625 m; past it the profile is the eave
# board's own bottom edge, not the roof. The Gymnasium is therefore scaled so its 8 m wall plane
# lands exactly on that sample, which needs no extrapolation and leaves the whole eave board
# outside the wall. That is a 2.2069x stretch and a 1.103 m eave -- the same proportion to the
# building as the Church's 0.757 m eave on an 8 m wall.

## Original line 608

Before: `const ROOF_BARGE_OVERHANG: float = 0.30`

# How far the shell runs past each gable wall. The piece's ridge is 9.683 m, which is 2.317 m
# short of the Gymnasium's 12 m depth and 3.683 m longer than the School's 6 m, so the ridge axis
# is scaled to each building's own depth plus this overhang instead of being left at the piece's
# length -- otherwise the Gymnasium has open gable ends 1.16 m short and the School a 1.84 m
# cantilever past each wall.

## Original line 623

Before: `const WALL_COURSE_TOP: float = 3.123`

# Measured top of one wall course: `wall_straight`, `wall_window`, `wall_door` and
# `wall_straight_base` all measure 3.123 m tall (the 3.125 m size includes the 2 mm foot). The
# Gymnasium and the School seat their roofs on a 5 m and 4 m head, so `_wall_head_band()` carries
# the wall up to that head instead of leaving the open storey that a 3.123 m course would leave
# under either gable.

## Original line 633

Before: `var _nature_collision: StaticBody3D = null`

# One static body carries every solid tree/rock shape. A single body with N shapes is cheaper than
# N bodies, and it matches the building bodies: the body sits at the world origin and its shapes
# hold world-space transforms. `_add_solid_nature_collider()` guards each instance with metadata,
# so a rebuild or a repeated pass cannot stack a second collider on the same tree.

## Original line 646

Before: `var _jump_button: Button`

# Touch jump. Same `Player3D` path as the keyboard's SPACE and the avatar's own gravity;
# this button only queues the grounded take-off, so touch does not get a second movement
# system.

## Original line 650

Before: `var _home_button: Button`

# The way out of the 3D world. Kept on the HUD rather than in a separate menu scene: the
# learner can leave from wherever they are standing, and the village has no unsaved state
# that a confirmation screen would protect.

## Original line 658

Before: `var _touch_pad: TouchDirectionPad`

# The hold-to-walk pad. The avatar keeps one movement path: this pad publishes a direction
# and `_process` hands it to `Player3D.external_direction`, which `Player3D._read_direction()`
# sums with the keyboard axes. So touch and keys drive the same `_physics_process`, and a
# release only has to clear the pad's own table to stop the learner.

## Original line 665

Before: `func _enter_tree() -> void:`

# The learner avatar's pack settings must be assigned before Player3D's own
# _ready() builds its model, and Godot readies children before their parent -- so setting
# them in _ready() silently built the wrong character. _enter_tree runs top-down, which is
# the one hook where the parent still gets to speak first.

## Original line 680

Before: `var tree: SceneTree = get_tree()`

Android Back must leave the village rather than close the application. The engine's
default is to quit on the go-back request, so it is disabled for as long as this world
is in the tree and restored in `_exit_tree()`. Scoping it here keeps every 2D screen's
existing Back behaviour unchanged.

## Original line 712

Before: `_disable_realtime_shadows(self)`

One pass after every kit, prop, player and NPC has been built. The Sun is already
shadowless; this also clears cast flags on meshes so a later dynamic light cannot start
a shadow pass over the player, buildings, trees, rocks or props.

## Original line 719

Before: `func _batch_static_geometry() -> void:`

# Replaces the draw calls of the large static building kits with one mesh per equivalent
# material. The authored MeshInstance3D nodes remain in the tree but hidden, so collisions,
# named-node lookups and the layout verification tools keep working unchanged.

## Original line 726

Before: `func _disable_realtime_shadows(node: Node) -> void:`

# Removes real-time 3D shadows from every production light and mesh in the village.
#
# The Sun is the only shadow-casting light and is already disabled in the scene and in
# `_setup_sun()`. This pass is the construction-time guarantee the task asks for: it walks
# the finished world and switches every `Light3D` shadow off and every `GeometryInstance3D`
# (MeshInstance3D, MultiMeshInstance3D, Label3D and kit pieces included) to
# `SHADOW_CASTING_SETTING_OFF`. That covers the player and NPC models, houses, roofs, trees,
# rocks and props even if a future light is added with shadows enabled.
#
# `CanvasLayer` subtrees are skipped deliberately: the HUD and activity screens are 2D and
# their StyleBox drop shadows are UI chrome, not 3D shadows, so they must stay untouched.

## Original line 746

Before: `func _exit_tree() -> void:`

# The village is a subtree, not the whole application: SceneRouter frees it on every scene
# change, and a child can also be backgrounded mid-step. Dropping the pad's holds on the way
# out is what stops a "still walking" direction from being carried into the next scene.

## Original line 769

Before: `_player.external_direction = Vector2.ZERO if _touch_pad == null else _touch_pad.direction()`

Touch and keyboard share one movement path: Player3D sums `external_direction` with the
keyboard axes in `_read_direction()`. Writing it every frame is also the reset -- a
released finger publishes ZERO on the next frame rather than waiting for a signal.

## Original line 773

Before: `if _camera_rig != null:`

Screen-up must stay camera-forward after an orbit. The player rotates its wish vector by
this yaw, so pad and keyboard both walk away from the lens without either control knowing
the camera exists.

## Original line 785

Before: `sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)`

Late-morning Philippine sun: high and slightly behind-screen, so the review figures
are lit from the front and faces stay readable. Energy is deliberately under 1.0 --
the sky-based ambient in the .tscn already supplies most of the fill, and the first
capture pass blew the grass and road out to near-white.

## Original line 792

Before: `sun.shadow_enabled = false`

Real-time shadows are deliberately off for low-end Android: the village keeps the sun's
diffuse light, ambient fill and all material colour, but never pays for a shadow-map pass.
The scene file says the same; setting it here as well means a later scene edit cannot
silently turn the pass back on.

## Original line 802

Before: `var shape_node: CollisionShape3D = _player.get_node_or_null("CollisionShape3D") as CollisionShape3D`

character_key / skin_key / model_scale were already assigned in _enter_tree().

The Kenney mesh's origin sits at the soles (mesh AABB local y = 0) while the CharacterBody
capsule is, by default, centred on the origin -- so the soles floated 0.85 m above the floor.
Move the capsule's centre up by its half-height: its bottom then coincides with the origin,
which is where the soles sit, so idle feet meet the terrain with no gap or sinking while
jumping/gravity still drive through the same capsule.

## Original line 818

Before: `_player.rotation.y = PI`

The model's own forward is +Z (the home arrival shots show its face at rotation 0), and
the journey runs down -Z. Facing the avatar that way from the first frame means the
default camera starts behind it rather than looking at its face, and the reset button has
a correct heading to return to before the learner has moved.

## Original line 831

Before: `_camera_rig.refresh_default_pose()`

`_setup_camera` runs after the child rig's own _ready(), so the authored arm has to be
re-read here before the first frame; otherwise the rig would keep the script's placeholder
default instead of the village's 4.6 / 6.6 stance.

## Original line 837

Before: `var ground: StaticBody3D = StaticBody3D.new()`

Subdivided, vertex-coloured ground. The earlier build was a flat plane with one albedo, which
read as a green rectangle to the horizon; the variation below is computed from position so
there is no texture asset to ship and no repeat pattern to break.

The plate is a rectangle rather than a square: the street is 216 m long and 90 m wide, so a
square big enough to cover the journey would have buried six times the area the village uses
and put a visible corner of nothing on two sides of every stop. `GROUND_Z_SOUTH`/`_NORTH`
bound the journey; `GROUND_HALF_X` keeps the old width.

## Original line 855

Before: `const CELL: float = 2.5`

Cell size is held near 2.5 m. That is finer than the colour noise sampled below it, and it
keeps the whole plate at roughly 6.8 k triangles -- fewer than the old square, which covered
a quarter of the area at 1 m cells.

## Original line 895

Before: `const BOUNDARY_INSET: float = 0.6`

--- world boundary ----------------------------------------------------------
# Invisible walls just inside the ground plate's rim.
#
# The plate is a 90 x 236 m collider. Past its edge there is nothing to stand on: the apron
# beyond the rim is background scenery and builds no collision on purpose (see the `APRON_*`
# block). That was survivable with keyboard input, where a learner had to hold a key for ten
# seconds to reach a rim. With hold-to-walk touch input the avatar keeps walking for as long
# as a finger is down, so walking off the world is one distracted thumb away.
#
# The walls are inset far enough that the lip of the plate stays visible under the learner's
# feet rather than the camera showing the void over an invisible edge. They have no mesh, cast
# no shadow and are never visible, so the approved art direction is untouched: only physics
# changes. `verify_layout.gd` still measures the plate itself as exactly 90 x 236 m, because
# nothing here is a mesh.

## Original line 958

Before: `var patches: float = _ground_noise(x * 0.032, z * 0.032)`

Broad meadow patches first, then a smaller clover-like drift, then a very restrained warm
fleck. Value noise is used instead of layered sine waves: the first pass's sine products drew
long diagonal bands from the overview camera, which read as light shafts rather than grass.

## Original line 980

Before: `var across: float = absf(x)`

A packed-earth verge outside the concrete shoulder. It starts beyond the shoulder and fades
into grass, so the curb has soil under it rather than a painted stripe. The two journey ends
get the same soft earth cap as before.

## Original line 995

Before: `func _ground_noise(x: float, z: float) -> float:`

# Deterministic 2D value noise for the ground's painted patches. A hash grid plus smooth
# interpolation gives irregular blobs at several scales without a texture, a shader or the
# directional banding a product of sine waves produced in the first ground pass.

## Original line 1017

Before: `func _setup_apron() -> void:`

# Stage 1 of the world-background treatment: one static, collision-free apron that carries the
# land past the plate rim. See the `APRON_*` block at the top of the file for the shape and why.
#
# It lives under a `Backdrop` node rather than under `Ground` on purpose: the plate is the surface
# gameplay was laid out and verified against, and it has to stay measurable as exactly 90 x 236 m.
# `verify_layout.gd` therefore exempts this one named subtree from the within-plate rule, and pays
# for that exemption with the checks the plate never needed: no collision anywhere in the subtree,
# the plate still exactly 90 x 236 m, and a reach plus triangle budget on the whole apron.

## Original line 1035

Before: `var material: StandardMaterial3D = StandardMaterial3D.new()`

The ground's own material recipe, repeated rather than shared so this pass does not edit the
accepted `_setup_ground()`: vertex colour as albedo, no specular, high roughness. Matching it
is what makes the seam a colour continuation rather than a material change.

## Original line 1044

Before: `func _apron_mesh() -> ArrayMesh:`

# The apron mesh: `APRON_RING_OFFSETS.size()` closed loops of the same station count, stitched into
# one band per pair of loops. One surface, one draw call, no collision.
#
# Normals are all `Vector3.UP`, exactly as the plate's are. The rings rise only 2.6 m over 70 m, so
# a true surface normal would differ from up by about 2 degrees -- not enough to see, but enough to
# draw a shading crease along every ring, which would read as a terrace. Flat up-normals also make
# the seam's shading identical on both sides of it.

## Original line 1068

Before: `for ring: int in rings - 1:`

Winding is the plate's own -- `inner, inner_next, outer` then `outer, inner_next, outer_next` --
so both surfaces face up under the same culling rule. Nothing else here depends on order.

## Original line 1084

Before: `func _apron_seam_loop(stations: int) -> Dictionary:`

# The apron's seam loop: the plate rectangle, held `APRON_SEAM_GAP` outside it, with
# `APRON_SEAM_RADIUS` corners so every station has an unambiguous outward normal to offset along.
# Returns `{"points", "normals"}`, both in the ground plane as (x, z), sampled at equal arc length.
#
# The loop runs the way the plate's own grid runs -- along +x across the south edge, then clockwise
# seen from above -- starting at the middle of the south edge. Each piece is
# `[length, start, end, normal at start, normal at end, is_arc]`; an arc's centre is its start minus
# its start normal times the radius, which is the only fact the sampler needs.

## Original line 1158

Before: `func _setup_ridges() -> void:`

# Stage 2 of the world-background treatment: the hazy plain and the two distant ridge bands. See the
# `RIDGE_*` block at the top of the file for the camera arithmetic behind every number in it.
#
# Same material recipe as the apron, deliberately. The first attempt made these bands unshaded to
# keep their tone predictable, and the price was a visible seam at the apron's rim: the meadow is lit
# and the band was not, so the two met as two materials rather than as one landscape. Sharing
# `_setup_apron()`'s recipe -- vertex colour as albedo, no specular, high roughness -- makes the
# hand-over a colour continuation in the same way Stage 1's seam is, and `RIDGE_LIT_GAIN` is what
# turns the intended screen tones back into albedos. Nothing out here is lit from a different
# angle: every normal is `Vector3.UP`, so the sun treats the whole ring the way it treats the plate.

## Original line 1184

Before: `func _ridge_mesh() -> ArrayMesh:`

# The ridge mesh: `RIDGE_OFFSETS.size()` closed loops, offset from the *same* seam loop the apron
# uses, so ridge ring `r` stands at the same station and on the same outward normal as the apron's
# ring `r`. That shared parameterisation is what lets `verify_layout.gd` measure the join between
# the two meshes station by station instead of trusting it.
#
# Up-normals again, for the apron's reason: a surface facing straight up is lit the same way at every
# station, so the bands cannot pick up a facet highlight that would read as a nearer hill. Their
# form has to come from the silhouette and the colour, which is where haze puts it anyway.

## Original line 1222

Before: `func _ridge_height(u: float, ring: int) -> float:`

# Ring heights. Rings 0 and 1 ride the apron's own outer edge -- same station, same wobble, a fixed
# drop then a fixed rise -- which is what guarantees the meadow's rim and the land behind it cannot
# separate. Rings 2 and out take `_ridge_wobble()` instead, which carries a ring-dependent phase so
# the crests do not rise and fall in unison and the horizon does not read as one strip.

## Original line 1232

Before: `func _ridge_wobble(u: float, ring: int) -> float:`

# The crests' own wobble, with more harmonics than the apron's. The apron's 3-and-5 cycle wobble is
# right for a rim 70 m out, where a whole cycle fits across the frame; at 400-700 m the same wobble
# spans most of the *world*, so the silhouette would sit dead flat across any one view. Seven and
# eleven cycles put a rise and fall every 100-150 m of arc, which is roughly one every 10 degrees
# from the village -- enough for the horizon to read as hills rather than as a painted band.
#
# Integer harmonics again, so u = 0 and u = 1 agree and the ring closes without a step.

## Original line 1243

Before: `func _ridge_colour(u: float, ring: int, flat: Vector2) -> Color:`

# Ring colours. Rings 0 and 1 are the apron's own outer-ring colour, per station -- the same
# `_ground_colour()` hazed to `APRON_HAZE_MIX[4]`, which is the mix the apron's ring 4 uses -- so the
# hidden overlap and the visible hand-over are the meadow's *local* tone rather than one fixed green.
# Rings 2 and out take `RIDGE_COLOURS`, converted from screen tone to albedo through
# `RIDGE_LIT_GAIN`, with a few percent of drift around the perimeter keyed off the same wobble that
# moves their heights. The drift is deliberately small: this is haze, and anything stronger reads as
# a pattern laid on the ground rather than as distance.

## Original line 1263

Before: `func _setup_treeline() -> void:`

# Stage 3 of the world-background treatment: the distant treeline. See the `TREELINE_*` block at the
# top of the file for where it stands and why it stands there.
#
# One `MultiMeshInstance3D` for the whole forest. The batch repeats the crown surface alone, so it is
# one draw call for 48 trees rather than 48 nodes with 96 surfaces; nothing is overridden, so the
# surface keeps the imported material it shipped with. The instance
# origin is placed on the plain itself, not at y = 0, because the plain rises 1.8-3.6 m past the
# apron's rim -- a treeline laid out on the flat plane would sink into it.

## Original line 1293

Before: `var offset: float = rng.randf_range(TREELINE_OFFSET_MIN, TREELINE_OFFSET_MAX)`

Depth is drawn per tree rather than per stand, so the belt is nearly 90 m deep: a learner
walking the road sees crowns at several distances instead of one silhouette at one radius.

## Original line 1318

Before: `batch.custom_aabb = union`

Both AABBs are set by hand: the instances never move, so neither the MultiMesh nor the node
should spend a frame working them out, and the verifier measures the same box the culler uses.

## Original line 1324

Before: `trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF`

Distant background casts nothing, for the apron's and ridge's reason: the sun does not need a
shadow pass for it, and the 60 m directional cutoff would draw a hard edge across the plain.

## Original line 1330

Before: `func treeline_instances() -> Array[Transform3D]:`

# The transforms the treeline batch was built from, for `verify_layout.gd`.
#
# A `MultiMesh` keeps its instance buffer inside the rendering server and the headless driver keeps
# none of it, so `get_instance_transform()` returns the identity matrix for every instance there.
# That leaves the Stage 3 layout unmeasurable by the one tool that is supposed to measure it, so the
# build hands the same table out here. The verifier pairs it with the batch's own `custom_aabb`,
# which *is* readable headlessly and is derived from these transforms, so the two have to agree.

## Original line 1357

Before: `func _inflated_outline(offset: float, along: float) -> Vector2:`

# A point on the plate's outline pushed out by `offset` metres, `along` metres round the resulting
# rounded rectangle.
#
# The shape is the plate's Minkowski sum with a disc: four straight runs where the plate's faces were,
# joined by quarter-circles of radius `offset` at the corners. Walking *that* shape is what lets the
# treeline cover the diagonals. A ring swept along the rectangular seam instead has a point at each
# corner and nothing between them, so from the road the four diagonals are bare -- `treeline_probe.gd`
# measured a 42 degree stretch of horizon with no tree in it, right where the overview camera looks --
# and every point on this shape is exactly `offset` from the plate, which is what keeps the forest
# clear of the play area instead of drifting toward it.

## Original line 1402

Before: `func _treeline_mesh() -> Mesh:`

# The one mesh the treeline batch repeats: the imported tree's crown surface, rebuilt. The temporary
# scene is freed immediately -- only the mesh resource is wanted, and holding 48 scenes to get one
# mesh would be the opposite of a batch.
#
# Stage 4A draws the crown alone rather than both surfaces. Measured, the pine is 3,947 triangles and
# 3,177 of them (80 %) are the bark trunk, which at 258-345 m resolves to a 1-2 px brown foot while
# the crown is the whole readable silhouette. If the asset ever stops having the expected crown
# surface the whole mesh is used instead, so a re-staged kit degrades to the Stage 3 look rather than
# to an empty horizon.

## Original line 1428

Before: `func _treeline_crown_mesh(mesh: Mesh) -> Mesh:`

# The crown surface of `mesh`, stretched back down into the whole tree's own bounding box.
#
# `surface_get_arrays()` hands back a copy, so the imported resource itself is never touched. The
# crown's bottom (measured at y 2.159 on the pine) is mapped onto the tree's own base (y -0.235) and
# its top onto the tree's own top (y 7.082). That leaves every instance's bounding box -- and with it
# the culling box, the plate clearance and the crown angle the verifier measures -- exactly where
# Stage 3 put it, and fills in only the bare trunk below the foliage. The Y-only stretch keeps the
# crown's width and so its silhouette proportion; normals are scaled back by the same factor so the
# lit result does not change. Returns null rather than a partial mesh if the asset does not have the
# expected surface.

## Original line 1474

Before: `func _ridge_surface_height(station: float, offset: float) -> float:`

# The plain's height at an arbitrary (station, distance-out) point, read from the same
# `RIDGE_OFFSETS`/`_ridge_height()` table `_ridge_mesh()` draws the plain from.
#
# The ridge mesh is a grid: one vertex per (ring, station), joined by straight edges in both
# directions. So the surface between four of those vertices is the bilinear blend of their heights,
# and `station` is deliberately a *float* -- a tree may stand between two stations, which is how the
# rounded corners of the ring get any trees at all. Ignoring the station blend instead would drop a
# trunk up to a metre off the plain at the corners, which is exactly the kind of gap this stage is
# meant not to have.

## Original line 1502

Before: `func _seam_projection(point: Vector2, points: PackedVector2Array) -> Dictionary:`

# Which (station, distance-out) pair a point in the plain corresponds to, by dropping it on the
# nearest point of the seam polyline. This is the inverse of the mapping `_ridge_mesh()` builds the
# plain with, which is why the treeline can stand anywhere in the ring -- corners included -- and
# still be placed on the drawn surface rather than on a plane through it.

## Original line 1522

Before: `var road: MeshInstance3D = get_node_or_null("Road") as MeshInstance3D`

The asphalt and its two pale shoulders are one vertex-coloured surface, so the edge between
them is a colour change on shared geometry rather than two overlapping planes. That removes
the old z-fighting risk and the seam that a separate shoulder strip would leave. The curb is
a low visual box outside the shoulder: it has no collider, so navigation and the existing
seven-metre walkable street are untouched.

**Edge tone (2026-11-27).** The curb box keeps its geometry, height and position, but it now
wears the shoulder's own concrete tone (`ROAD_CURB_COLOUR`, the middle of the shoulder's joint
range) instead of the darker grey it had. That grey top read as a second thin line beside the
pale shoulder, so the road edge looked doubled; with the shared tone the concrete edge is one
band from the asphalt out to the curb lip, and only the curb's shaded outer face meets the
meadow.

**Edge strip width (2026-11-27).** The pale concrete shoulder was 0.65 m wide and read as a wide
strip beside the asphalt. It is now `ROAD_EDGE_STRIP_WIDTH` = 0.20 m, matching the centre dashed
marking width, so both edge strips are thin and symmetrical. The gameplay clearance constant
`ROAD_SHOULDER_WIDTH` (0.65) is untouched: meadow grass, prop scatter, nature clearance, the
fallen-tree roadblock and the earth verge still key off it. Only the visible concrete mesh,
`RoadFloor` (now asphalt + 0.20 m strip, no invisible ledge) and the curb placement follow the
narrower strip, with the curb abutting the strip so no gap opens between them.

**Grounding (2026-11-27).** The road surface is a 3 cm slab above the meadow, so `RoadFloor`
is a real collider whose top is at `ROAD_SURFACE_Y` (0.030) and which spans the asphalt plus
both 0.65 m shoulders. The meadow plate (top y = 0) used to be the only floor, which planted
the learner's soles 3 cm inside the asphalt and 4 cm inside the paint, so a dash drew over the
bottom of the shoe. Grounding now matches the visible surface; the paint stays a 3 mm layer at
`ROAD_MARKING_Y` (0.033), clear of the asphalt but never above a planted sole.

## Original line 1564

Before: `func _road_surface_mesh() -> ArrayMesh:`

# The road surface: five asphalt columns with a soft grey drift, plus the two shoulder strips in
# concrete. Every strip is built separately in one SurfaceTool so the material change at x = 3.5 m
# is a hard edge, not a gradient across the roadway.

## Original line 1626

Before: `func _road_markings_mesh() -> ArrayMesh:`

# A single painted centre line, dashed at village scale: 2.8 m of paint every 7.8 m. The quads sit
# 1 cm above the asphalt, which is enough to avoid z-fighting without reading as a raised slab.

## Original line 1676

Before: `var candidate: Vector2 = Vector2(x, z)`

Keep the street, the learner's start, the NPC pair and every location's own ground clear.
The site radii come from the layout table, so a rule here follows a location when it
moves instead of pinning itself to a coordinate the layout has left behind.

## Original line 1708

Before: `func _setup_ground_details() -> void:`

# A second, smaller ground pass made of clustered nature-kit pieces. The first scatter is weighted
# toward full-size trees and bushes; this one is only grass, clover, flowers, ferns, pebbles and a
# few rocks, so the field gains colour and scale variety without a second forest. Everything is
# placed on the existing flat plate, so nothing floats or sinks. Soft ground cover stays
# collision-free; the medium rocks get a tight collider from `_add_solid_nature_collider()`.

## Original line 1810

Before: `func _in_farm_field_clearance(point: Vector2) -> bool:`

# The Farm's bed is offset west of its own 16 m scatter circle, so a detail candidate can clear
# `_in_site_clearing()` and still stand in the crop rows. This is the same rectangle `_setup_farm()`
# builds, with a little margin for leaves.

## Original line 1849

Before: `func _add_solid_nature_collider(instance: Node3D, key: String) -> void:`

# Adds the one collider a solid nature prop needs, and deliberately does nothing for soft ground
# cover. Keeping the decision in one place means the first scatter, the meadow pass and every site
# ring get the same treatment, and a future pass cannot accidentally make grass solid.
#
# The instance is expected to be parented already: the shape is built from its global transform so
# the result is correct under any parent, and the instance's own metadata records which shape owns
# it. That also makes a second call on the same instance a no-op.

## Original line 1863

Before: `_nudge_solid_nature_clear_of_road(instance)`

The placement rules keep a prop's *centre* off the street, but a large rock can still reach
across the kerb. Move that one instance rather than shrinking its collider, so the visible
stone and the shape that stops the learner stay together.

## Original line 1869

Before: `func _nudge_solid_nature_clear_of_road(instance: Node3D) -> void:`

# Moves a solid prop outward only when its measured footprint still enters the asphalt, and moves
# its collision shape by the same amount. The road runs along z, so the correction is a world-space
# x shift away from the centreline. A prop already clear is untouched, which keeps every existing
# tree, signpost, marker and entrance exactly where it was.

## Original line 1905

Before: `func _nature_collider_aabb(collider: CollisionShape3D) -> AABB:`

# World-space AABB of a nature collider. The batch uses capsules for trunks and boxes for rocks;
# the other primitives are handled so a later shape change cannot silently bypass the road check.

## Original line 2001

Before: `func _nature_body() -> StaticBody3D:`

# The one shared body for every solid nature shape. Layer 1 is the world layer: the player is a
# CharacterBody3D on layer 1 with mask 1, so these statics block the avatar through exactly the
# same physics query as the buildings, without adding a layer or mask any other system has to know.

## Original line 2015

Before: `func _setup_meadow_grass() -> void:`

# Builds the dense meadow layer. The kit's short-grass mesh is already the art-approved tuft:
# 155 triangles, one opaque surface and the shared `Grass.png` material. Repeating it through a
# single `MultiMesh` is the cheapest way to make the field read as grass at the follow camera's
# 6.6 m arm -- one node, one material, one draw call -- while keeping every instance collision-free
# and out of `_disable_realtime_shadows()`'s way. Placement is clustered, seeded and filtered by the
# same rules as the sparse `MeadowDetails` pass, so it stays off the street, the site clearings,
# the Farm beds, the markers, the spawn and the existing scenery.

## Original line 2095

Before: `func meadow_grass_instances() -> Array[Transform3D]:`

# The exact set of grass transforms, for `verify_layout.gd`. Like the treeline, a MultiMesh keeps
# its instance buffer in the rendering server and the headless driver keeps none of it, so the
# build hands out the table it used rather than leaving the placement unmeasurable.

## Original line 2120

Before: `func _meadow_grass_cluster_centre(rng: RandomNumberGenerator) -> Vector2:`

# Grass occupies the verge first, then the near meadow, because that is where the follow camera
# spends the journey. The two bands overlap rather than forming a painted stripe: 68% of clusters
# start on a shoulder at 5-12 m from the centreline, the rest anywhere in the open field.

## Original line 2168

Before: `func _setup_cottage() -> void:`

# Builds one cottage out of the modular kit and gives the walls real collision, so the
# learner cannot walk through them. Colliders are derived from each piece's measured AABB
# rather than hand-typed, which is why the numbers in this file stay trustworthy.

## Original line 2182

Before: `BuildingKit.window_unit(`

Walls, placed with their origin on the floor edge. Measured wall bounds are
2.0 x 3.123 x 0.406 with z running -0.314..+0.092, so yaw 0 puts the outer face
toward -z (north wall), PI toward +z (south), +PI/2 toward -x (west), -PI/2 east.

Both windowed walls go through `window_unit`: the kit's window wall ships the opening but
nothing around it (no shutters, sill or box), which is what makes a cottage read as a
lived-in house rather than a shed. The north window is real but faces away from the road, so
before this the approach showed a house with no window at all.

## Original line 2213

Before: `BuildingKit.gable_infill(`

Both gable ends. The roof is a shell, so above the wall head the learner was looking
straight through the end of the building at the roof's underside; the infill closes the
triangle, and the trim + the loft window make the face read as part of the house rather
than as a blank cream patch.

## Original line 2252

Before: `_place_centred(root, "prop_chimney", COTTAGE + Vector3(1.5, 3.4, 0.6), 0.0)`

Chimney buried at the base and rising through the east slope near the ridge, so only a modest
stack is seen: the old placement (1.15, 4.5, 0.35) sat perched on the roof's edge instead.

## Original line 2275

Before: `func _place_wall_or_floor(parent: Node3D, body: StaticBody3D, key: String, position: Vector3, yaw: float) -> Node3D:`

# Every placement rule lives in `BuildingKit` so the cottage, the store and the locations that
# follow are assembled by one set of measured rules rather than one per building. These wrappers
# keep the build code below readable.

## Original line 2286

Before: `func _wall_head_band(`

# A plaster band carrying a building's one-course walls up to the wall head its roof and gable are
# seated on.
#
# The kit's wall pieces are 3.123 m tall while the Gymnasium's head is 5 m and the School's 4 m, so
# without this band the space between the wall top and the gable base is an open storey -- 1.877 m
# on the Gymnasium and 0.877 m on the School -- that reads straight through to the interior
# trusses. The band reuses the wall piece's own measured footprint rather than a guessed thickness:
# its local z runs -0.314..+0.092, so the outer face is 0.314 m out from the wall plane and the
# constructive centre 0.111 m out. It is plaster in the wall's own material and carries no
# collider: it starts above the wall course, out of the learner's reach, and the course below
# already blocks the footprint.

## Original line 2315

Before: `var long_material: StandardMaterial3D = material`

A BoxMesh maps its texture 0..1 across each face, so an untuned box stretches one tile across
16 m and reads as a flat painted band beside the wall's own 2 m plaster. Tiling UV1 at the wall
piece's density (one texture per 2 m x 3.123 m piece) keeps the band the same finish.

## Original line 2334

Before: `func _setup_store() -> void:`

--- sari-sari store ----------------------------------------------------------
# Stage 1 of the environment expansion: the representative location that has to prove the
# building workflow repeats. Everything here is assembled by the same `BuildingKit` rules as the
# cottage, with one deliberate difference -- this building is 4 m x 6 m, not the cottage's 4 x 4,
# so it needs a different roof piece and exercises the wall loop on a non-square perimeter.
#
# It also adds three things the cottage never needed, and each is a workflow step the next
# location will reuse: a **paved apron** (`floor_brick`), a **shopfront with closed shutters**
# (`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.

## Original line 2360

Before: `var wall_x: Array = [-1.0, 1.0]`

Walls. Same placement rule as the cottage: the piece's origin sits on the floor edge, and
yaw 0 / PI / +PI/2 / -PI/2 face north / south / west / east. The front is the west wall,
because the road runs along x = 0 and the learner walks east to get here.

## Original line 2390

Before: `_place_centred(root, STORE_ROOF_KEY, STORE + Vector3(0.0, WALL_HEIGHT + STORE_ROOF_CENTRE_Y, 0.0), 0.0)`

Roof. `roof_4x6` is measured to fit a 4 m x 6 m footprint with the same eave overhang the
cottage's 4 x 4 roof has, and its underside profile is within 5 mm of the cottage's at every
probed point -- so the gable infill below is the cottage's geometry, unchanged.

## Original line 2403

Before: `_place_centred(root, "door_frame", Vector3(west_face + 0.10, 1.16, STORE.z), PI * 0.5)`

Shopfront. Door frame and leaf, both outside the wall, with the leaf swung open on the
hinge side exactly as the cottage's is -- the collider and the picture have to agree.

Both belong on the **west** wall, so the wall's own x is the horizontal coordinate and the
doorway's z is the position along it. `west_face` -- an x value -- used to be passed in the z
slot on both lines, which stood the frame and the leaf 64 m away in the Home's yard (z = 9.8 and
10.7) and left the shop's own doorway bare.

The leaf's yaw is the cottage's turned a quarter turn, measured rather than assumed:
`Door_1_Flat` is 1.118 m wide in **x** and 0.121 m thick in **z**, so `PI * 1.5` -- which swings
the cottage's leaf perpendicular to its +z wall -- leaves it parallel to this one, and 0 swings it
open. The leaf is offset half an opening along the wall and 0.55 m out, exactly as the cottage's
is, so it hangs off a jamb rather than across the threshold.

## Original line 2428

Before: `var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))`

The shop sign, mounted on the wall above the door. Different from the free-standing
interaction signpost on purpose: this one names the *building*, the other one marks the
place you can enter.

## Original line 2434

Before: `for cell_x: int in STORE_APRON_TILES.x:`

Paved apron. A different ground treatment in front of the shop -- a packed-dirt-and-stone
apron, which is what makes a small shop read as a place to stop rather than a shed in a
field. Flush with the grass, because a kerb tall enough to see is tall enough to stop a
CharacterBody3D that has no step-up logic.

## Original line 2443

Before: `var counter: Node3D = _build_produce_counter(`

Produce counter: an original in-engine piece, because the Medieval Village MegaKit ships no
shop furniture, and the store needs *something* to sell. The nature kit's mushrooms and
flowers read well as market produce at counter height, which is a free way to dress a prop.
Beside the doorway, not in front of it -- the walk-up has to stay clear.

## Original line 2466

Before: `var store_half_x: float = wide * 0.5 + 0.0 + 0.161`

Polish consistent with the cottage: a foundation course, the gable ends read timber rather
than flat cream, and the interior reads as lit from outside. Nothing here moves an existing
prop or changes the layout -- the shelves, door and apron are untouched.

The course's gap goes on the **west** band, because that is the wall the learner walks through:
`gap_centre` is measured along the band it is cut in, and the door sits at the band's middle
(the door cell is `offset_z == 0`), so it is 0 rather than the wall's own x offset. This call
used to pass `-wide * 0.5` with the default south band: the gap landed near the south-west
corner of a solid wall while the west band ran unbroken across the doorway.

## Original line 2502

Before: `var FARM_CENTER: Vector3 = SITE_FARM`

Farm footprint: 6x4 tiles = 12m x 8m, west of the street and stepped down the journey from
the Store. `FARM_CENTER` comes from the layout table so the whole farmstead, its crop field
and its boundary ring move together.

## Original line 2527

Before: `const BARN_DOOR_CELL_X: float = -1.0`

Barn walls (2x2 = 4m x 4m)

The barn's door tile, as a local x offset from `BARN_CENTER`. The south wall loop below and the
plinth gap further down both read it, so the doorway and the gap in its threshold course cannot
drift apart the way they had.

## Original line 2533

Before: `for i: int in 2:`

North wall (solid)

This loop used to drop a second `wall_straight_base` at z = +2 as well, the same two cells the
door and the window are placed in below, so the barn's front face was two walls deep: a
full-height plaster wall stood inside the doorway with its own full-box collider, and the
entrance the learner is meant to walk through was bricked up. The Church carried the identical
defect and is fixed the same way -- the duplicates are gone, and the plinth ring below already
gives all four sides their base course.

## Original line 2595

Before: `BuildingKit.plinth_ring(`

Barn door frame. The gap is centred on the *door cell*, not on the barn: the door tile sits at
local x = -1, so the old gap at 0 left half a plinth block standing across the western half of
the threshold. `DOOR_OPENING_HALF_WIDTH` plus a margin clears the whole 1.24 m opening, and the
two remaining stubs of south band sit either side of the doorway.

## Original line 2605

Before: `const FIELD_COLS: int = 9`

The crop field, defined once. The bed, the rows, the boundary fence and its sign, and the
boundary-tree filter below all read this rectangle, so four things that have to agree with the
field cannot drift out of step with it. It is deliberately offset west of the farm centre.
The first production capture from the marker put the bed and a row of plants under the follow
camera -- 6.6 m behind the anchor, looking north over the field -- and they filled the lower
40% of the frame. Nine metres west puts the camera's own spot and the walk in from the street
on grass, while the field still meets the yard's western half and its sign stays on the road
side. The bed itself is unchanged; only its x origin moved.

The bed is six tile rows deep and only the five southern ones are planted. The northern row is
a bare headland, which is what lets the bed run right up to the yard's own tiles: with the rows
bedded, a bed that started at the first row would leave a one-metre strip of grass between two
floors, which reads as a seam rather than as ground. Instead the learner steps off the yard onto
the field, and the headland keeps a clear walkable band in front of the crops -- the entrance
lane they cross to reach the barn door runs along the yard edge just north of it.

## Original line 2627

Before: `var rng: RandomNumberGenerator = RandomNumberGenerator.new()`

Crop rows (visual only, no collision) - using nature kit plants.

The first production capture showed these as a scatter of wildflowers standing straight on the
grass: a random offset on every plant, a random crop, a random rotation and a 0.7-1.2 scale
range, which reads as a meadow rather than as something planted. Three changes fix that. The
rows are bedded on `floor_wood_dark`, because the kit ships no tilled-soil floor and this is its
only dark earth-toned one, so the plants now stand on something that is not the grass. One crop
per row, the same crop the whole way along it, so a row reads as a row. And no positional
jitter, one rotation and a single scale, so the grid the field is planted on is visible instead
of implied.

The bed carries no collision: it is 2 cm of decorative floor laid over the world's own ground,
and the learner has to be able to walk across the field to reach the barn. Any plant that lands
in the street is dropped rather than shuffling the whole field.

## Original line 2669

Before: `for col: int in FIELD_COLS:`

The farm's south boundary, on the far edge of the crop field and facing the learner as they
come down the street. It used to sit at z = +8, which put it through the middle of the field's
own crop rows, then at +14.5, which ran it along the field's last row but only for 12 of the
field's 18 m. It is now laid out from the field's own rectangle, tile for tile, half a metre
south of the bed, so it bounds the rows rather than crossing them or stopping short.

## Original line 2684

Before: `for i: int in 4:`

Add some trees at the farm boundaries.

The ring is 14 m out from the Farm, so its eastern point lands at x = +1, in the middle of
the street the learner walks down, and its southern point lands at `cz + 14`, inside the crop
field's bed. The old rule here dropped a tree that landed on the Church instead; the Church is
now 42 m up the road, so the ring is filtered against the street and against the crop field,
which is what actually matters. The rotation and scale are drawn before the tests so the
surviving trees keep their drawn values.

## Original line 2764

Before: `var GYM_CENTER: Vector3 = SITE_GYMNASIUM`

Gymnasium footprint: 8x6 tiles = 16m x 12m, east of the street one stop past the Farm. The
site sits far enough east that its yard clears the road: the building occupies the west side
of the parcel, so a fence there would either straddle the street or be buried in the wall. The
yard is fenced on three sides instead -- south, east and north -- and the open west edge is the
learner's route in from the street. Its south gate spans the marker and the double doors.

## Original line 2781

Before: `for i: int in 8:`

Walls: 8x6 grid, perimeter walls
North wall (facing south, yaw=0)

This loop used to drop a second `wall_straight_base` at z = +6 as well -- the same eight
positions the south wall's door and window pieces are placed at below, the two centre ones being
the double doorway. The entrance was therefore two walls deep: a full-height plaster wall stood
inside each doorway with its own full-box collider, so both leaves of the double door were
bricked up, and the two coincident 0.406 m walls z-fought across the whole facade. It is the
identical defect the Church and the barn carried and are fixed the same way -- the duplicates
are gone, and the plinth ring below already gives all four sides their base course.

## Original line 2823

Before: `_wall_head_band(`

The walls are one 3.123 m course but the roof and gable are seated on the 5 m head, so the
wall is carried up to that head rather than left as the open storey that showed the trusses.

## Original line 2829

Before: `var gym_roof_origin_y: float = GYM_WALL_HEIGHT + ROOF_WALL_CLEARANCE - _roof_6x8_underside(`

Roof. This used to be two `roof_6x8` pieces both centred on x = 0 and offset along z (-1 and
+3), which covered only the middle 8.25 m of the 16 m width -- the whole east and west halves
were open to the sky -- and doubled the shell across the 5.7 m band z -1.84..+3.84 where the
two pieces overlapped. One piece, widened along its slope axis until the wall plane sits on the
last measured tile sample, covers the 16 x 12 m footprint exactly once; the ridge axis is
stretched to the building's depth plus a barge overhang so the gable ends close instead of
finishing 1.16 m short.

## Original line 2844

Before: `gym_roof.scale = Vector3(GYM_ROOF_SCALE_X, 1.0, GYM_ROOF_SCALE_Z)`

Scaled about the piece's own origin, which `place_centred` has already put on the
centreline; its measured bounds centre is x = 0, so the ridge stays there. The Church
applies its scale after placement for the same reason.

## Original line 2849

Before: `var gym_gable_edge: PackedVector2Array = _roof_6x8_gable_edge(`

Gable ends (north and south), filled from the roof's own measured underside out to the wall
plane -- so both the full 16 m width and the apex come from the shell that is actually there,
rather than from a 4 m half-width and an 8 m wall-height constant that the roof never reached.

## Original line 2873

Before: `var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))`

Add decorative elements - basketball hoops on the walls (visual only)
Add a sign on the road side, above the double doors. It is centred at 2.8 m rather than the 2.0 m
it was placed at, because its backing board is 1.2 m tall: at 2.0 m the board reached 0.682 m
down into the 2.082 m doorway and so sat across the top of both leaves it is meant to label.
2.6 m, the height the Church's smaller board uses, is not enough here -- a 1.2 m board centred
there still has its lower edge at 2.000 m, 0.082 m inside the opening, which is why the height
was measured rather than assumed. 2.8 m puts the bottom edge at 2.200 m, clear of the head.

## Original line 2884

Before: `for i: int in 12:`

Add some fencing around the gym grounds. The ring is 12 m out from the centre, so its
western point lands at x = +1 -- in the street -- and is dropped by the same corridor rule
the Farm's trees and the Cold Spring's rings use.

## Original line 2932

Before: `func _setup_cold_spring() -> void:`

# The Libuacan Cold Spring location: a natural spring pool with rocks, vegetation,
# and a small wooden shelter. The spring is a calm pool (not a waterfall) as per
# the project's design specification.
#
# Corrected after the arrival and pool captures were reviewed, from measured bounds
# (`measure_village_kit.gd`) rather than from a guess at what "small" means:
#
# * **The pool was buried.** `Rock_Medium_1` measures 3.2 x 2.3 x 3.0 m. The rim placed sixteen of
#   them at 0.8-1.3 scale on a 4.2 m radius, so each stone spanned 2.6-4.2 m and its inner face
#   reached within 2.1 m of the pool centre -- the site read as a heap of pale boulders with
#   slivers of blue between them, which is exactly what the capture showed. The rim is now 4.3 m
#   at 0.35-0.55 scale (a 1.1-1.8 m stone), the six inner boulders are three small ones, and the
#   eastern arc is left open where the walk runs so the water is visible from the path and road.
# * **The water was a raised, half-transparent disc.** A cylinder 0.3 m tall capped at 0.6 alpha,
#   so its own side stood as a 30 cm teal wall wherever the rocks did not cover it. It is now a
#   5 cm disc lying on the ground, opaque, in the cold-spring turquoise.
# * **The walk ran through the water.** A 2 m tile whose centre was 4 m from the pool centre
#   straddles the 4 m rim, and the rock ring sat on top of it. Moved 1.4 m east.
# * **The shelter was a roof on fence panels.** `prop_fence` is a 2.06 x 0.84 m fence, placed at
#   y = 1.5 so it floated a metre above the deck; the deck's four tiles were also centred 1 m off
#   the roof in both x and z. Timber posts (`corner_wood`, 3.00 m tall from its base) now carry the
#   roof, the deck is centred under it, and the roof is placed by its origin at the post tops so its
#   eaves rest on them instead of the posts running out through the tiles.
#
# The water was rebuilt a second time after before/after captures were compared: a single opaque
# material can only ever be one flat colour, so the pool now has an opaque painted **bed** plus one
# thin transparent **sheet** (`resources/water/spring_water.gdshader`) with animated ripples, a
# radial depth ramp, a fresnel sky tint and a foam edge, over a wet-to-dry sand collar and a
# scatter of fully submerged pebbles. The sheet is the only blended surface and the bed still
# blocks the grass, so the earlier opaque-water fix is preserved in substance. Measurements for each
# layer are in the block inside the function.

## Original line 2969

Before: `var CS_CENTER: Vector3 = SITE_COLD_SPRING`

Cold Spring footprint: a pool on the west side of the street, one stop past the Gymnasium.
The water is 4 m in radius, its rim stones stand on a 4.3 m ring and the outermost tree ring
reaches 18 m, so the site sits far enough west that none of it touches the road.

## Original line 2973

Before: `var pool_radius: float = 4.0`

Water radius, rim radius and the walk's line across the site, named because three separate
placements have to agree on them: the walk clears the water by 0.4 m and the rim is dropped
wherever a stone would reach the walk's west edge.

## Original line 2996

Before: `var pool: MeshInstance3D = MeshInstance3D.new()`

Spring pool, rebuilt as two layers after the water captures showed a flat, uniform cyan disc
with a dark teal side wall (the 5 cm cylinder's own edge):

  * `SpringPool` is now the **bed**. It keeps the measured 4 m `CylinderMesh`, the opaque
    `StandardMaterial3D` and the collider contract, but it sits 1.5 cm lower and carries a
    radial gradient -- deep teal at the centre, aqua through the middle, wet sand at the rim.
  * `SpringWater` is a new thin transparent sheet 4.6 cm above it, driven by
    `spring_water.gdshader`: three crossing ripples, a radial depth ramp, a fresnel sky tint,
    a soft foam line and the sun's own specular. It is the only alpha-blended surface here.

The opaque bed is what stops the grass showing through, so the old "water must not be
transparent" rule is still honoured in substance: the learner sees a painted bed, never the
ground under the pool. Radius, collider, walk, marker and shelter are untouched.

## Original line 3046

Before: `var shore: MeshInstance3D = MeshInstance3D.new()`

Wet-to-dry sand collar at the waterline. It starts under the sheet, runs out to the rim
stones and stops 0.1 m short of the walk's west edge, so the pool meets sand instead of
grass. Vertex-coloured like the ground: no texture asset, no extra draw.

## Original line 3060

Before: `var wet_stone_material: StandardMaterial3D = _flat_stone_material(Color(0.200, 0.255, 0.245))`

Underwater scatter: flat grey stones, every one of them below the sheet. This is what the
transparent water now shows. `rock_medium_2`'s measured 3.049 x 1.899 x 2.479 m compresses to
0.3-0.6 m across and 4-5 cm thick at these scales, and its 1.848 m top stays under the 6 cm
waterline. A flat, dark tint stops the compressed top face from reading as a pale disc.

## Original line 3082

Before: `for i: int in 18:`

A scatter of dry pebbles along the sand collar, so its outer edge does not read as a drawn
tan ring. The ones near the paved walk are dropped rather than allowed to overhang it.

## Original line 3119

Before: `pool_collider.position = CS_CENTER + Vector3(0.0, 0.05, 0.0)`

`ColdSpringBody` sits at the world origin; the pool mesh, shore, rocks and shelter are all
placed in absolute `CS_CENTER` space. This collider was the one local offset that assumed
the body itself had been moved to the site, so it stood as an invisible 10 cm step across
the road at z = 0. Put it in the same space as `SpringPool`.

## Original line 3126

Before: `for i: int in 16:`

Stones around the pool edge (using the nature kit's rocks). A stone that would stand in the
walk is dropped rather than moved inward, because the gap it leaves is what opens the water
to the learner coming down the path.

## Original line 3151

Before: `var POST_HEIGHT: float = 3.0`

`corner_wood` is 3.00 m tall with its origin on the ground, so the post's bounds centre is 1.5 m
up and the post spans 0.00-3.00 m. The roof's eave line lands on that height; see below.

## Original line 3169

Before: `_place_centred(root, "roof_tiles_4x4",`

Shelter roof. `roof_tiles_4x4` is 4.249 m tall and its underside reaches its lowest point, at the
eave line 2 m out from the ridge, just 0.05 m above its own origin (measured by
`measure_roof_profile.gd`). So the piece has to be placed by its **origin at the post tops**, not
by its centre at some guessed height: at centre y = 3.5 the eaves sat at 1.375 m and the 3 m
posts ran straight out through the tiles. The bounds centre is 1.609 m above the origin, which is
the offset added here.

## Original line 3182

Before: `for i: int in 10:`

Paved walk along the pool's street side. It runs down z rather than out from the road,
because the pool is beside the street instead of sitting on it -- the learner reaches the
spring by stepping off the road onto this walk. Its line is `CS_CENTER.x + 5.4`, which clears
the water's 4.0 m rim by 0.4 m and leaves 1.1 m to the shoulder's west edge; at the old
`+ 4.0` the 2 m tiles ran a metre into the water and the rock ring stood on top of them.

## Original line 3209

Before: `for reed_spot: Vector3 in [`

A few reeds right at the new sand collar, where the old bare grass gap between the water
(4 m) and the vegetation ring (5 m) used to be. All five sit on the west and south arcs, so
they never stand between the arrival camera (east) and the water, and none carries a collider.

## Original line 3243

The Cold Spring needs no sign of its own: the location marker in `LOCATION_MARKERS` already
stands 6.5 m east of the centre on the shoulder, carries this location's name and day at
3.60 x 0.78 m, and is the board the learner is told to walk up to. There used to be a second
3.2 m board beside it built here, with a 42 px `Label3D` on a 0.004 pixel size (text about
9 cm tall, unreadable from the road) and no posts under it, so the arrival shot showed two
boards with the same words, one of them floating. Removed rather than restyled.

## Original line 3266

Before: `func _place_scaled_scatter(`

# Places a scatter prop scaled down, with a collider that is scaled with it.
#
# `BuildingKit.place_centred()` measures the collider from the *unscaled* bounds, which is right
# for a piece placed at 1:1 and wrong for a scatter prop: the Cold Spring's rim stones are placed
# at 0.35-0.55 scale, so the piece's full 3.2 x 2.3 x 3.0 m collision box would stand as an
# invisible wall about 1.5 m outside every visible stone, and across the walk. Scaling the instance
# first and then asking for the same local box fixes that, because `local_box()` composes with the
# instance's transform as it is now and not as it was when the piece was placed.
#
# `bounds_cache` is per-site and required: `ModelLibrary.bounds_of()` instantiates the scene to
# measure it, and the rim asks for the same two keys seventeen times.

## Original line 3284

Before: `var offset: Vector3 = bounds.get_center().rotated(Vector3.UP, yaw) * scale`

Positioned by the *scaled* bounds centre. `place_centred()` offsets by the unscaled centre, so
scaling the instance afterwards drags it down by (1 - scale) x its own centre height: at 0.35
that is 0.56 m, which buried the whole rim stone the first time this was written.

## Original line 3296

Before: `func _flat_stone_material(colour: Color) -> StandardMaterial3D:`

# A flat, matte stone material for the submerged stones and the dry shore pebbles. The models' own
# textures read almost white in the village's sunlight, which made them look like paper cut-outs
# through the water; a desaturated tint keeps them reading as stones.

## Original line 3321

Before: `func _spring_surface_mesh(radius: float, segments: int, rings: int) -> ArrayMesh:`

# The cold spring's water sheet: a flat disc in the XZ plane, subdivided into concentric rings so
# `spring_water.gdshader` has vertices to displace. Built in the pool's own space (centre at the
# origin, +Y up) with the same winding as the ground mesh, so `cull_back` keeps the top face.
# `segments = 64` and `rings = 10` is about 1,200 triangles -- one blended draw, cheap for Android.

## Original line 3336

Before: `var wobble: float = 1.0 - (`

The outer third of the disc wanders a few percent inward, so the waterline is not a
drawn circle. The wobble only ever shrinks the radius, which keeps the sheet inside
the measured 4 m footprint (and clear of the walk) while still breaking the outline.

## Original line 3375

Before: `func _spring_shore_mesh(inner_radius: float, outer_radius: float, height: float) -> ArrayMesh:`

# The wet-to-dry sand collar at the waterline: a flat two-ring annulus with per-vertex colour, like
# the ground, so it needs no texture. The radii wobble by a few centimetres with the angle, which
# keeps the shoreline from reading as a drawn circle.

## Original line 3417

Before: `func _setup_road_location() -> void:`

# The road location: a natural fallen-log roadblock that blocks the path to the Church.
# The learner must complete the sentence sequencing activity to "clear" the obstacle.
#
# `_setup_road_location()` now builds ONE stylized fallen tree across the asphalt corridor
# ahead of the stop marker: a thick irregular trunk with procedural bark shading and bark
# ribs, ringed cut ends, tapered branches with green foliage, broken twigs and leaf litter.
# The tree fits the road (half-width 3.5 m) plus its shoulders (0.65 m) and nothing else --
# the Church yard and marker stay clear. It is now called from `_ready()`: the previous
# full-width standing wall was left uncalled because it would wall off the road at the
# second stop. The tree is a *gate*: `_sync_road_block()` hides it and disables its colliders
# while Road's step4 is incomplete, and re-shows them when step4 completes, so the learner
# reaches the Church only after finishing the activity.

## Original line 3508

Before: `func _build_shop_sign(`

# The store's name board, hung on the shop wall. Wooden plank with a carved-rim look, the same
# construction the interaction signpost uses -- there is no CC0 shop sign in any free pack, and
# the reference design language is explicit that signage is a wooden plank.

## Original line 3522

Before: `backing.rotation.y = yaw`

The backing turns with the face. It did not, so on the Store's west wall -- the only wall this
board is on -- the dark plank stood across its own tan face and out of the plaster both ways.

## Original line 3546

Before: `label.position = face.position + Vector3(0.0, 0.0, 0.065).rotated(Vector3.UP, yaw)`

The face's own translate above is in the rotated frame, and the label's offset has to be too:
unrotated, on the Store's west wall it put the text 0.065 m *beside* the board and 0.02 m inside
the face slab, where it cannot be read.

## Original line 3551

Before: `func _build_produce_counter(`

# The produce counter: a slab top on two legs, plus the ledge the crates stand on. Original
# in-engine geometry, and the one place in this build where the *design* rather than the kit
# decides what is in the world.

## Original line 3594

Before: `var half_x: float = float(CHURCH_TILES.x) * 0.5 * 2.0`

Church footprint: 4 x 4 tiles = 8 m x 8 m, so every wall plane is 4 m from the centre and
each wall loop runs four 2 m pieces. Larger than the cottage and the store, and the only
building here whose roof needs more than one kit piece's worth of span. The centre and the
tile count are file-scope constants because the layout table and the scatter guard are
derived from them.

## Original line 3618

Before: `for i: int in 4:`

South wall (facing north, yaw=PI) - front entrance with door

This loop used to sit inside the north wall's loop as a second `_place_wall_or_floor` call,
putting a `wall_straight_base` at z = +half_z -- the same four positions the door and window
pieces below are placed at. Every door opening therefore had a solid wall in it, with its own
full-box collider, so the entrance was bricked up and the two coincident 0.406 m walls
z-fought across the whole facade. The duplicates are gone; the plinth ring already gives all
four sides their base course.

## Original line 3647

Before: `for corner_x: float in [-half_x, half_x]:`

Corner pilasters. Placing them at the piece's measured bounds centre stands them on the ground;
at the old `WALL_HEIGHT * 0.5` they hovered 0.75 m up and poked out of the wall head into the
band the roof used to leave open.

## Original line 3655

Before: `var roof_origin_y: float = WALL_HEIGHT + ROOF_WALL_CLEARANCE - _roof_6x8_underside(`

Roof. `roof_6x8` is the only piece in the kit wider than a 6 m span, so it carries the 8 m
footprint widened along its slope axis by the measured factor that gives it the cottage's
0.757 m eave (see CHURCH_ROOF_SCALE_X). Widening moves the wall plane *inwards* on the piece's
own axis, so the height the shell needs is read at half_x / scale -- and it is ~0.44 m below
the piece's origin, not at it, which is why the old `CHURCH_WALL_HEIGHT + 2.0` floated the roof
a metre and a half clear of the walls.

## Original line 3687

Before: `var ridge_top_y: float = roof_origin_y + ROOF_6X8_RIDGE_TOP_Y`

Bell tower on the ridge at the north end, with the cross on top of it. Everything standing on
the roof is measured from the ridge cap's own top rather than from a wall-height constant, so
correcting the roof carries it along instead of leaving it hanging in the air.

## Original line 3700

Before: `var gable_cross: Node3D = _build_cross(`

Add some decorative elements
Cross on the front gable. Seated in the roof's ridge cap at the south end of the ridge: the
gable's own apex sits inside 1.1 m of tiles, so a cross placed there is simply buried.

## Original line 3723

Before: `var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))`

Church sign on the road side. Yaw 0, not PI: the sign board and its label are single-sided, and
at PI the learner walking up the road saw the board's back with the text mirrored. Raised to
2.60 m so it sits above the 2.082 m doorway instead of across it.

## Original line 3731

Before: `func _roof_6x8_underside(local_x: float) -> float:`

# `roof_6x8`'s shell underside at `local_x` on the piece's own slope axis, interpolated between the
# measured samples in `ROOF_6X8_PROFILE`. Below the first sample the ridge is flat.

## Original line 3751

Before: `func _roof_6x8_gable_edge(`

# A `roof_6x8` gable's whole upper boundary as (x, y) in the gable's own frame, y measured from the
# wall head: the roof's underside at every measured sample, mirrored about the ridge, out to the
# point where the shell actually comes down to the wall head. Stopping there rather than at the
# wall plane is what removes the wedge of daylight under the eave -- the shell crosses the wall head
# 0.02 m outside the wall, so the outline reaches it and no further.
#
# Shared by the Church, the Gymnasium and the School. `wall_height` is the building's own wall head
# and `scale_x` the factor its roof is widened by along the piece's slope axis, so the outline is
# the shell that is actually there rather than a triangle guessed from a wall-height constant.

## Original line 3788

Before: `func _build_cross(`

# A Latin cross, assembled from two boxes.
#
# The Medieval Village kit ships no cross piece -- `ModelLibrary.VILLAGE` has no such key, which
# is why the previous call into it pushed an error on every single load -- and stretching a
# length of corner trim reads as a post rather than a cross. So it is built here from the same
# shared `BuildingKit._box` block the plinth and the window box use.
#
# `base` is the foot of the upright and `height` its total length; the crossbar is `arm`
# half-span, placed at 68% of the height so the silhouette reads as a cross rather than a plus.

## Original line 3820

Before: `func _build_belfry(`

# The Church's belfry, standing on the ridge cap at the north end of the roof, with the cross on
# top of it.
#
# Replaces a `corner_brick` stretched to three times its own height. That was a 0.8 m pale post 9 m
# tall, reaching from below the roof down through the shell into the interior, and 1.2 m of it
# stood directly in front of the cross's upright -- so from the road only the crossbar read, and
# the tower read as a chimney rather than a bell tower.
#
# Every height here is measured from the ridge cap's own top (`ridge_top_y`), so the whole
# structure travels with the roof instead of with a wall-height constant, and it is assembled from
# `BuildingKit._box` and `BuildingKit.pyramid_cap`: a stone shaft bedded into the ridge, dark bell
# openings on all four faces, a cornice, a pyramid cap finished in the roof's own round tiles, and
# the cross clear above all of it.

## Original line 3848

Before: `var shaft_centre: Vector3 = centre + Vector3(0.0, ridge_top_y + 0.45, 0.0)`

Shaft: 0.80 m square and 1.60 m tall, bedded 0.35 m into the shell so it reads as rising out
of the ridge rather than resting on it. It is the only part of the belfry with collision.

## Original line 3939

Before: `var SCHOOL_CENTER: Vector3 = SITE_SCHOOL`

School footprint: 6x4 tiles = 12m x 8m, east of the street at the end of the journey. The
schoolyard is a closed rectangle east of the street, with its west fence just outside
`ROAD_KEEP_CLEAR`. The west gate is at the south-west corner, directly on the road approach
to the marker; the learner enters there instead of walking through a fence line.

## Original line 3968

Before: `for i: int in 4:`

Building walls (4x3 = 8m x 6m)
North wall (facing south, yaw=0) - windows

This loop used to drop a `wall_straight_base` at z = +3 as well -- the same four positions the
south wall's door and window pieces are placed at below, and the two middle ones are the double
doorway. The entrance was therefore two walls deep: a full-height plaster wall stood inside each
doorway carrying its own full-box collider, so both leaves of the double door were bricked up,
and the two coincident 0.406 m walls z-fought across the whole facade. It is the identical defect
the Church, the barn and the Gymnasium carried and is fixed the same way -- the duplicates are
gone, and the plinth ring below already gives all four sides their base course.

## Original line 4010

Before: `_wall_head_band(`

The walls are one 3.123 m course but the roof and gable are seated on the 4 m head, so carry
the wall up to that head instead of leaving the 0.877 m open band that showed the interior.

## Original line 4017

Before: `var school_roof_origin_y: float = SCHOOL_WALL_HEIGHT + ROOF_WALL_CLEARANCE - _roof_6x8_underside(`

Roof. The old offset added `roof_4x6`'s 1.601 m bounds centre to the 4 m wall head, not
`roof_6x8`'s 2.054 m, so the piece's origin landed 0.453 m *below* the wall head and its eaves
were buried 1.235 m inside the walls. Seating it from the measured underside at the wall plane
-- the Church's rule -- puts the shell 0.02 m above the wall head instead of at a guessed
constant. It is also widened to the same 0.757 m eave the rest of the village uses, because
unscaled the 8.25 m piece leaves only 0.125 m, less than the wall's own 0.314 m thickness, and
the ridge is shortened from the piece's 9.683 m to the 6 m depth plus a barge overhang instead
of cantilevering 1.84 m past each gable wall.

## Original line 4035

Before: `var school_gable_edge: PackedVector2Array = _roof_6x8_gable_edge(`

Gable ends (north and south), filled from the same measured outline the Gymnasium uses. The old
3 m half-width triangle covered only the middle 6 m of the 8 m wall and its 7 m apex stopped
well below the ridge, so both corners were open and there was a gap over the ridge.

## Original line 4059

Before: `_build_school_veranda(root, body, BUILDING_CENTER)`

Covered corridor across the front facade. The building itself stays on its verified 8 x 6 m
footprint -- the entrance check pins it to four south cells with the middle two as doorways --
so the school reads as a longer, broader institution through the veranda rather than through
extra wall tiles: a 12.4 m canopy carried 2.2 m past each side wall, four timber posts on a
12 m deck, and the name board above it. Nothing here stands in the doorway walk column.

## Original line 4076

Before: `for cell_z: int in 3:`

Entrance walkway: a 4 m paved path from the forecourt to the veranda and the doors. It is
laid 2 cm proud of the playground paving so the two surfaces never z-fight, and it carries
no collider: the ground is already flat, so the learner walks straight through.

## Original line 4085

Before: `_build_school_flagpole(root, body, SCHOOL_CENTER + Vector3(3.8, 0.0, 9.0))`

Flagpole in the front yard, east of the entrance axis and clear of both the doorway walk
column and the arrival camera's line. It used to stand on the roof as a stretched fence post.

## Original line 4089

Before: `for i: int in 16:`

Fencing around the school grounds. The 14 m ring crosses the street on its western side, and
those pieces are dropped: what is left is an opening onto the road where the learner walks in.
The ring's due-south piece also lands on the entrance walkway (x 11, z -126), so it goes too
and the two remaining southern pieces read as the gateposts of the schoolyard.

## Original line 4102

Before: `var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))`

School name board, mounted on the front fascia of the covered corridor: the position a
Philippine school corridor actually uses, and the only one the follow camera can read from the
marker without the canopy cutting the board in half. Its lower edge is at 2.97 m, still
0.89 m above the 2.082 m doorway head.

## Original line 4112

Before: `var rng: RandomNumberGenerator = RandomNumberGenerator.new()`

Add boundary trees. The 18 m ring reaches the street on the west side, so those trunks go.
The same ring also lands on the follow camera's own spot behind the School marker (x 11,
z -122, 2.9 m from where the rig sits): its crown filled the right third of the arrival
frame and sat over the ENTER/RUN buttons, so it is dropped by the corridor rule too.

## Original line 4135

Before: `var school_plants: Array[Dictionary] = [`

Deliberate planting instead of a random scatter: two low ferns at the ends of the veranda and
two flowering groups flanking the walkway, well clear of the doors, the posts and the
arrival camera's corridor. Every candidate still passes the road and camera filters.

## Original line 4159

Before: `func _build_school_veranda(parent: Node3D, body: StaticBody3D, centre: Vector3) -> void:`

# The covered corridor across the School's front facade.
#
# The verified building is 8 x 6 m, so this is where the institutional breadth comes from: a 12 m
# timber deck and a 12.4 m lean-to canopy carried 2.2 m past each side wall, on four square posts.
# The canopy is a plain tile slab rather than a second `roof_6x8`: a second gable would double the
# roof mass the learner reads as a house, while a lean-to is exactly the profile a Philippine
# school corridor uses. Heights are measured from the wall head (4 m) and the doorway head
# (2.082 m): the slab tops out at 3.95 m at the wall and 3.35 m at the fascia, high enough that the
# follow camera looks *under* it at the name board, which is seated at 2.58..3.52 m on the wall.
#
# None of it carries collision in the walk column: the deck tiles and the front curb are visual
# only, and the four posts stand 3.4 m in front of the wall, outside the 1.2 m doorway reach the
# entrance check probes.

## Original line 4196

Before: `BuildingKit._box(`

Front edge curb: 8 cm high and deliberately without a collider, so stepping onto the deck is
a visual transition rather than an obstacle the learner's capsule cannot climb. The plinth's
own 2.5 m doorway gap is untouched and remains the real threshold.

## Original line 4204

Before: `var post_offsets: Array[float] = [-5.2, -2.8, 2.8, 5.2]`

Four posts on the deck's front edge. The middle pair is 5.6 m apart, framing the double door
as the entrance bay while leaving the walk line through the middle completely open.

## Original line 4256

Before: `func _build_school_flagpole(parent: Node3D, body: StaticBody3D, base: Vector3) -> void:`

# The school flagpole, moved off the roof and into the front yard east of the entrance axis.
#
# The pole itself is a plain 5.2 m cylinder with a small stone footing; the flag is three flat
# pieces -- blue over red with a white hoist triangle -- built here because the kit ships no flag.
# It stands at x = centre.x + 3.8, z = centre.z + 9.0, which is 3.8 m east of the doors and 13 m
# from the follow camera's own ground position, so neither the walk line nor the arrival frame is
# obstructed. At 5.2 m the flag sits just above the wall head, inside the arrival frame instead of
# running off the top of it. The foot carries a small collider so the learner cannot stand inside it.

## Original line 4303

Before: `var blue: StandardMaterial3D = BuildingKit.flat_material(Color(0.14, 0.28, 0.62))`

Flag: hoist just clear of the pole, 1.25 m long and 0.72 m tall. Blue above, red below, and
a white triangle against the hoist. The cloth plane faces south, toward the learner's arrival.

## Original line 4335

Before: `func _build_school_sign(`

# The School's name board, mounted on the covered corridor's front fascia.
#
# The board is wider than the double door so it reads as the building's name plate. It hangs on the
# fascia at z = centre.z + 6.90, which is 3.7 m in front of the entrance wall: the entrance check
# therefore reports it as a board elsewhere on the site rather than a doorway-clearance case, which
# is correct for a fascia sign. Its own measured lower edge is 2.97 m, 0.89 m above the 2.082 m
# doorway head, and it is 1.9 m above the learner's head as they walk under it.

## Original line 4393

Before: `func _setup_npcs() -> void:`

# KayKit's Ranger and Mage stand in the village and idle. They are deliberately *not* the
# learner avatar, and they carry a small static blocker so the learner cannot walk through
# them: a CharacterBody3D that never calls move_and_slide pushes nothing.

## Original line 4435

Before: `func _setup_markers() -> void:`

# The world interaction points. One per location, built from the same original in-engine
# signpost -- and there was no alternative: none of the four free packs on disk ships a
# signpost. The Medieval Village MegaKit has 176 free pieces and none is a signpost; the
# Stylized Nature MegaKit has none either. So this is an original low-poly signpost in the
# approved design language -- an eight-sided tapered post with a chamfered cap, a framed plank
# in warm tan over a dark-brown backing, carried by two braces -- parameterised by the marker
# table so a location with a longer name gets a wider board rather than a clipped one.
#
# The repeating signpost is deliberate: it is the prototype's single "you can enter this place"
# cue, the same way the reference art repeats the wooden signpost across the adventure map.

## Original line 4467

Before: `if not _markers.is_empty():`

The shared "the learner is standing at something" nodes. `_update_interaction()` points
them at whichever marker is active, so there is exactly one prompt and one ring in play
no matter how many markers the village has.

## Original line 4474

Before: `func _marker_prompt_text() -> String:`

# The instruction painted under a marker's title. The HUD banner reads "PRESS E OR TAP ENTER", which
# is the right sentence for one line of HUD, but a 40 pt line floating under a sign has room for one
# instruction and half of that sentence is a lie on a phone. `OS.has_feature("mobile")` is the
# engine's own export test -- true inside an Android/iOS build, false in the editor and on a desktop
# build -- which is exactly the distinction that matters here: a phone has no E key. Only the wording
# changes; the `Input` bindings and `_update_interaction()` are untouched.

## Original line 4575

Before: `plate.position = anchor + Vector3(0.0, post_height + 0.12, 0.075)`

Deliberately NOT billboarded. A billboarded label turns to face the camera, which tilted
its quad back through the plank and clipped the last letters whenever the camera moved
off-axis. Painted flat on the board's front face, it reads as sign lettering from the
road and the building front, which are the only angles the learner approaches from.

## Original line 4598

Before: `func _on_overlay_closed() -> void:`

# The other half of the round trip. The learner is standing exactly where they were, because
# the village was never unloaded; all that is left is to give them the avatar back. Control is
# re-enabled here rather than inside the overlay so ownership of the avatar stays with the
# scene that owns it.

## Original line 4603

Before: `if _touch_pad != null:`

The pad was switched off when the overlay opened, and the release for whatever finger
was down went to the activity screen. Nothing is held now, and the pad only starts
accepting touches again once the world is back on top -- so the learner never returns to
an avatar that is already walking.

## Original line 4613

Before: `if _run_button != null:`

RUN and ENTER are still on screen behind the opaque overlay. Godot's own touch picking
keeps taps on the activity, so this is belt and braces: a stray release cannot reach a
control whose screen is not the one the learner is looking at.

## Original line 4632

Before: `_player.velocity = Vector3.ZERO`

The frozen frames left whatever velocity the learner had at the moment they opened the
activity. Handing that back would make them lurch on the first frame after the activity.

## Original line 4638

Before: `const BuildingKit = preload("res://scripts/gameplay/building/building_kit.gd")`

--- interaction ------------------------------------------------------------
# Every interaction point in the journey, and the location id each one opens.
#
# This is the whole list. A new location costs a row here plus its activity file -- the overlay,
# the router return-host hook and the progression gate are all the ones the shipped 2D flow
# uses, so there is no second navigation or progression system to keep in sync.
#
# **Every post stands between its own building's entrance and the street.** The learner walks
# -z, so a post is always south (+z) of the door it serves and always offset toward x = 0:
# east of the door axis for a location west of the street, west of it for a location east of
# the street. Every anchor below is written from the layout constants, so a post follows its
# location instead of pinning itself to a coordinate the layout has left behind.

## Original line 4673

Before: `"id": CHURCH_LOCATION_ID,`

Church: door axis is the south wall at z = CHURCH_CENTER.z + 4.0 and the learner
approaches from +z, so the post stands that 4.6 m out and 2.4 m east of the door axis.
East is toward the street, which the churchyard is west of.

## Original line 4685

Before: `"id": STORE_LOCATION_ID,`

Store: its entrance is its west wall rather than its south one, so the post stands in
front of that wall, on the paved apron the learner crosses to reach the door.

The default rig looks straight down the street, which leaves the west-facing
shopfront at the right edge of the arrival frame with most of the building outside
it. Biasing the look target 2.4 m east centres the facade while the camera stays on
the apron and the player remains in the left third. It is a look bias rather than a
camera orbit on purpose: orbiting west would put the produce counter between the lens
and the door.

## Original line 4704

Before: `"id": FARM_LOCATION_ID,`

Farm: the barn's door wall is its south face at z = SITE_FARM.z - 1.0 (BARN_CENTER sits
3 m north of the farm centre and the wall is 2 m deep from it) and its door tile sits at
x = -1, so the post follows that axis out and then steps 2.4 m east -- toward the street
the farm is west of.

## Original line 4728

Before: `"id": LIBCUACAN_COLD_SPRING_LOCATION_ID,`

Cold Spring has no door, and the rock ring around its pool fills the whole strip of grass
between the water and the road: the rocks reach 5.2 m from the pool centre, so a post at
5 m stood inside them, which is what the arrival capture showed. At 6.5 m it stands clear
of the rocks on the packed-earth shoulder, which is where a roadside signpost belongs
anyway. Clear of the shelter (SHELTER_CENTER = CS_CENTER + 8) and of the paved walk that
runs along x = CS_CENTER.x + 4.

## Original line 4743

Before: `"id": SCHOOL_LOCATION_ID,`

School: double door on the south wall at z = BUILDING_CENTER.z + 3.0. Held back past the
playground so the post and its ring do not land inside the swing posts' colliders, and
2.4 m west of the door axis -- toward the street.

## Original line 4757

Before: `func active_marker_id() -> String:`

# The marker the learner is standing at right now, or an empty dictionary when they are not
# at one. The village is the only owner of this; the overlay is told an id and nothing else.

## Original line 4776

Before: `func apply_camera_framing(location_id: String) -> void:`

# Applies a location's camera pose to the live rig. Public because the review capture
# tools stand the avatar on a marker and snap this same rig: without this they would shoot
# the default stance and disagree with what the learner sees. An unknown or empty id
# restores the default, which is also how leaving a marker behaves.

## Original line 4801

Before: `if str(closest.get("id", "")) != str(previous.get("id", "")):`

The framing belongs to the marker the learner is standing at, not to the whole walk.
Applying it on the change (rather than every frame) means the rig is only touched when
entering or leaving a ring, and leaving one restores the journey's default stance.

## Original line 4825

Before: `var jump_pressed: bool = Input.is_action_just_pressed("jump")`

SPACE is both `jump` and `interact`. A press that is a jump belongs to the avatar,
not to the signpost, so the learner can hop at a marker without being pulled into
the activity. E and ENTER still open it, which is what the on-screen prompts say.

## Original line 4840

Before: `_player.control_enabled = false`

Stop driving the avatar while the activity owns the screen, and stop simulating it.
Two flags rather than one: `control_enabled` is what stops the learner steering, and
`simulate_physics` is what stops gravity from finishing a jump that was already in the
air when they pressed E. The point of the round trip is that the village is exactly as
they left it, and "exactly" has to include the learner's own position.

## Original line 4853

Before: `if _marker_prompt != null:`

`_process` already stands the world's prompt down while the overlay is open, so this
only settles the frame it was opened on rather than letting it flash once behind an
opaque screen.

## Original line 4876

Before: `func _on_home_pressed() -> void:`

--- leaving the village -----------------------------------------------------
# HOME is a direct return, not a confirmation. The village keeps no unsaved progress and
# every activity records its own attempt, so there is nothing here for a confirmation to
# protect; a child who taps HOME should get where they meant to go.

## Original line 4884

Before: `func _return_to_hub() -> void:`

# The one path out of the 3D world. Stops the avatar before the deferred scene change, so a
# finger still on the pad or a key still held cannot carry a direction into the hub, and
# restores the controls if SceneRouter rejects the request.

## Original line 4920

Before: `func _on_back_requested() -> void:`

# One handler for the two ways a learner can ask to go back: the Android Back notification
# and the cancel action (Escape). With the activity overlay open the first request closes
# only the overlay, leaving the learner in the village where they were standing; the next
# request returns to the hub.

## Original line 4938

Before: `func _unhandled_input(event: InputEvent) -> void:`

# Escape on desktop and in the editor. `ui_cancel` is Escape by default; the activity
# overlay consumes it first while it is open, and `_on_back_requested()` guards the same
# case if the event reaches this far.

## Original line 4945

Before: `func _on_touch_direction_changed(direction: Vector2) -> void:`

# The pad publishes a direction the moment a finger lands or lifts. Applying it here as well
# as in `_process` means a press is already in `external_direction` when the next physics
# step runs, instead of costing a frame of latency on the device that can least afford one.

## Original line 4970

Before: `func _stop_touch_movement() -> void:`

# Drops every touch the pad believes is held and stands the action buttons down.
#
# The release that would end a hold is delivered to whatever is on top by the time the finger
# lifts -- the activity overlay, or nothing at all if the app is being backgrounded -- so the
# world cannot wait for it. RUN, JUMP and ENTER are disabled as well because they are still on
# screen behind the activity; the overlay's own GUI should take those taps, and this makes
# sure of it.

## Original line 5014

Before: `_title.offset_top = UIKit.px(HUD_TITLE_TOP)`

An explicit vertical band. Every label on this HUD is anchored to the top edge at full width,
so with the preset's default offsets the title, the legend and the prompt all collapse into
the same 1280 x 23 rect and their glyphs print over each other -- the white legend writing
through the white title is exactly the "SHIFTtRUNUsSPACEB" mess in the village screenshots.
`scripts/tools/verify_hud.gd` reports any two visible text controls that share screen area.

## Original line 5042

Before: `_hint.text = _movement_hint_text()`

The legend is chosen per device: a phone has no WASD, SHIFT or E key, so telling a
child to press them is worse than saying nothing. SPACE is a real jump binding again,
so the desktop line can name it; ENTER remains the only way in on a phone.

## Original line 5070

Before: `_run_button = Button.new()`

Touch has no SHIFT key, so RUN is a toggle rather than a hold: easier for a Grade 3
learner, and it drives the same sprint path the keyboard does.

The action buttons are inset from the corner rather than anchored on it. `PRESET_BOTTOM_RIGHT`
with the preset's zero offsets puts a control's *top-left* on the bottom-right corner and grows
it outward, so they were laid out entirely off the visible canvas (measured: 1280, 1280
in a 1280 x 720 canvas). Their rects are set by `_apply_hud_layout()`, which converts the
AGENTS.md section 6 touch floor into the canvas the world is actually drawing into -- the old
fixed 96 px was already below the rule on a 480p phone.

## Original line 5087

Before: `_jump_button = UIKit.button("JUMP", false, Vector2(96.0, 96.0), 20)`

Touch jump. `button_down` rather than `pressed`: the take-off has to happen on the tap,
not when the finger lifts, and `Player3D.request_jump()` makes it a one-shot so holding
the button cannot repeat it.

## Original line 5107

Before: `_home_button = UIKit.button("HOME", false, Vector2(96.0, 96.0), 20)`

The way out. Top-right and below the hint band, so it is out of reach of the movement
pad and the action row but still inside the thumb's travel on a phone. It returns
through SceneRouter, the same validated transition every other screen uses.

## Original line 5117

Before: `_reset_button = UIKit.button("RESET", false, Vector2(96.0, 96.0), 20)`

Camera reset. Sits beside HOME so it never covers the street or the action row, and is
labelled rather than iconic: a circular-arrow glyph is not guaranteed by either bundled
font, and a child who cannot read an icon cannot reset the view.

## Original line 5134

Before: `func _movement_hint_text() -> String:`

# The legend, chosen for the device the world is running on.
#
# `OS.has_feature("mobile")` is the engine's own export test -- true inside an Android build,
# false in the editor and on a desktop build -- which is the same distinction the signposts'
# "PRESS E" / "TAP ENTER" wording already uses. A phone has no WASD, SHIFT or E key, and a
# desktop tester can click-and-hold the pad, so both sentences are true on their device.

## Original line 5152

Before: `func _apply_hud_layout() -> void:`

# Lays out the touch controls for the canvas the world is drawing into.
#
# `UIKit.touch_size()` converts the 88 px floor in AGENTS.md section 6 into logical pixels for
# the current window height. Under `canvas_items` + `expand` the logical canvas is always 720
# tall, so a target authored at 88 px is only ~59 physical px on a 480p phone; the conversion
# is what keeps the rule's intent instead of its number. The pad and all three action
# buttons use the same measure, so the controls never disagree about what "big enough" means.
#
# Called once at startup and again on every `size_changed`, so a resize or an aspect change
# cannot leave the pad overlapping RUN/JUMP/ENTER or hanging off the canvas.

## Original line 5182

Before: `var action_right: float = -margin_x`

Action row, laid out right to left so each button is placed against the previous
button's real width rather than an assumed square. "JUMP" is wider than the 88 px
touch floor on some displays; laying out from a fixed 88 px slot made it grow to the
right and overlap ENTER by 18 px.

## Original line 5219

Before: `var top: float = UIKit.px(HUD_HINT_BOTTOM) + gap`

The corner row sits below the hint band: reserving a column above it would shorten every
long mobile hint string. Its top edge is the hint's own bottom plus the clearance the
action row uses.

## Original line 5229

Before: `home_width = maxf(target, _home_button.get_combined_minimum_size().x)`

"HOME" at the minimum font can be wider than the touch target. Take the button's
own minimum so the label is never clipped, and hang the extra width inwards; the
right edge stays on the safe inset rather than spilling into the outer 5%.

## Original line 5252

Before: `static func _road_clear(point: Vector3) -> bool:`

# True when `point` is clear of the street, which is the one strip nothing may be planted in.
# Boundary rings, crop rows and vegetation are generated on circles and grids that know nothing
# about the layout, so each of them filters through this rather than trusting its own geometry.

## Original line 5257

Before: `static func _in_site_clearing(point: Vector2) -> bool:`

# True when an xz scatter candidate lands on a location's own ground, using the per-site radii
# that run parallel to `SITE_ORDER`. `_setup_props()` rejects those candidates, so a random bush
# cannot stand in a doorway now that the field covers the whole street.

## Original line 5269

Before: `static func _in_arrival_camera_corridor(point: Vector3) -> bool:`

# True when a scenery point stands on the ground the follow camera occupies while the learner
# stands on a marker. Boundary rings and planting are generated from circles that know nothing
# about the camera: the School's 18 m ring planted a trunk 2.9 m from the lens behind its
# marker, and the crown filled the right third of the arrival frame. Tall generated scenery
# filters through this the same way it filters through `_road_clear`. The look bias does not
# move the camera, so only `camera_offset` matters here.

## Original line 5309

Before: `func _settle(seconds: float) -> void:`

# Drives the avatar through the states the review asked about and prints what was actually
# measured, so "movement and animation are synchronised" is a number rather than a claim.

## Original line 5313

Before: `func _probe_foot_slide(frames: int, plant: float) -> Dictionary:`

# Walks for `frames` physics frames and measures how far the foot that is on the ground moves
# beyond what the avatar's own motion accounts for.
#
# A foot in stance must be carried by the body -- translating with it, turning with it -- and do
# nothing else, because the clip is supposed to drive it backwards at exactly the speed the body
# carries it forwards. Whatever it does beyond that is a skate: the foot dragged over the ground.
#
# It is measured in six-frame windows rather than frame by frame. This pass runs at 60 Hz while the
# animation's pose updates arrive on the idle frame, so a one-frame difference is dominated by that
# jitter: the pack's own run clip measures zero skate across one frame and half the walking speed
# across the next, from sampling alone. Across a tenth of a second the jitter averages out and what
# is left is the foot's real travel. Read the result against the ground speed printed beside it: ~0
# is a planted foot, and the ground speed itself would be a foot moving along with the body.

## Original line 5327

Before: `var cycle: float = _player.cycle_seconds()`

The window is a fraction of the clip's own cycle rather than a fixed time. A tenth of a second
covers most of a run's stance and only a third of a walk's, so a fixed window would measure the
two clips by different standards and a slower cadence would look worse for being slower. An
eighth of the cycle is a comparable slice of each.

## 2026-10-24 -- fence placement correction

The fence audit found three systematic defects, not isolated props. Cottage panels were rotated
90 degrees, so each one stood north-south as an isolated spur through or beside the porch.
Church, Gymnasium and School panels were placed on circles with `yaw = angle + PI/2`, which
pointed every panel *at* the building instead of along the perimeter. The segment counts were
also far too low for those circles: the School's 16 panels covered 33 m of an 88 m ring, and the
Gymnasium's 12 covered 25 m of 75 m. Finally, every panel was built from an imported module
whose feet stand 2.8 cm below its origin and placed so the module's bounds centre was at
`y = 0.34`; that buried the feet about 8 cm, not the 5 cm the old note assumed.

The yards are now rectilinear runs built from whole stretched modules. A module is 2.064 m long,
so a run divides its span into the nearest whole number of panels and scales each one to the
exact centre-to-centre distance. Adjacent panel bounds therefore meet, a run turns a corner
without a second overlapping post, and the gate is a real hole in the collision body rather than
a visual gap between unrelated panels.

| Place | Layout | Gate |
|---|---|---|
| Cottage | one front line, x 4.8..13.2 at z 12.0 | 2.4 m on the porch axis, x 6.8..9.2 |
| Church | rectangle, half extents 5.6 x 5.7 around the church | 4.4 m in the south line, centred 1 m east of the door |
| Gymnasium | three-sided yard, west edge open to the street | 4.4 m in the south line over the marker and double doors |
| School | closed rectangle, x 5.4..23.0 by z -153.0..-124.5 | 3.3 m in the west line at the south-west corner |
| Store | two lines along the long sides of the apron | west approach left open |
| Farm | one run along the crop field's south edge | none; it is a field boundary, not an enclosure |

The Church's old 6 m radius was the one case where the obvious `radius = 6` was wrong even
after the rotation was fixed: the 8 x 8 m roof with its 0.757 m eave reaches 6.73 m at the
corners, so the roof cut through the ring. A 6 m Gymnasium fence was rejected for the same
reason -- the building itself occupies the west edge of its parcel -- which is why that yard is
three-sided. A larger Church circle was also rejected: it would have crossed the 8 m site
scatter clearing or the road long before it looked like a yard.

Panels now put the module's 0.391 m bounds centre at `y = 0.40`, leaving the feet about 2 cm
into the flat village plate. Store and Farm use the same constant, so all 107 panels share one
ground rule. `scripts/tests/test_3d_fence_layout.gd` guards the panel counts, grounding, axis
alignment and gate collision; it is deliberately paired with the windowed capture tool
`scripts/tools/capture_fence_audit.gd`, because a test cannot see a roof, porch or tree. The
reviewed frames are in `<project>-review/world_screens/fences_before/audit_clean/` and
`<project>-review/world_screens/fences_after/final/`.

`scripts/tools/verify_layout.gd` was also measuring the render-only `StaticBatches` nodes, whose
merged meshes sit at the world origin by construction, and reporting six false "mesh inside the
road" failures. It now exempts that subtree the same way it already exempts `Backdrop`,
`RidgeBands` and `Treeline`; the hidden authored meshes remain subject to every layout check.

