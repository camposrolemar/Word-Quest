class_name CharacterProfiles
extends RefCounted
## Playable character roster and the 3D appearance each choice maps to.
##
## This is the single source of truth for the two options the learner can choose:
## `boy` and `girl`. Both use the same Kenney `characterMedium` mesh, skeleton and
## animation set. The CC0 skin texture changes, and the Girl adds a separate low-poly
## hair mesh attached to the Head bone (`girl_long`). No Boy geometry is altered, and
## the shared Player3D controller, collision capsule, camera and input path stay
## identical for both choices.
##
## Both skins are the School Uniform V2 derivatives (`kenney_school_boy_v2`,
## `kenney_school_girl_v2`), approved after the isolated preview in
## `build/_inspect/school_uniform_v2/`. They are painted over the original Kenney
## atlases, which stay in the repository unchanged; the earlier `kenney_skater_*`
## keys remain in `ModelLibrary.SKINS` for anyone who wants to switch the look back.
##
## Ranger and Mage are deliberately absent. They remain in `ModelLibrary` because the
## production village still uses them as NPCs, but they are not playable characters and
## can never be selected by this roster.
##
## Legacy saves may contain identifiers from older builds. `normalize_id()` resolves
## them without touching the stored profile: known aliases map to the closest current
## character, and anything unknown falls back to the default boy. This keeps an old save
## loadable while preserving all unrelated progression data.

const DEFAULT_ID: String = "boy"

## `model` is a ModelLibrary.CHARACTERS key; `skin` is a ModelLibrary.SKINS key and
## `hair` names the Girl-only 3D layer (empty means no added geometry). The scale is
## the measured correction for Kenney's roughly twice-human import scale.
const ROSTER: Array = [
	{
		"id": "boy",
		"name": "Boy",
		"model": "kenney_medium",
		"skin": "kenney_school_boy_v2",
		"hair": "",
		"scale": 0.45,
		"backpack_color": Color(0.12, 0.36, 0.72),
		"backpack_accent": Color(0.09, 0.26, 0.56),
		"sombrero": false,
		"baseball_cap": true,
		"cap_crown": Color(0.22, 0.42, 0.76),
		"cap_panel": Color(0.78, 0.18, 0.18),
		"cap_brim": Color(0.18, 0.36, 0.70),
		"cap_emblem": Color(0.95, 0.78, 0.15),
	},
	{
		"id": "girl",
		"name": "Girl",
		"model": "kenney_medium",
		"skin": "kenney_school_girl_v2",
		"hair": "girl_long",
		"scale": 0.45,
		"backpack_color": Color(0.92, 0.24, 0.48),
		"backpack_accent": Color(0.74, 0.15, 0.36),
		"sombrero": true,
		"sombrero_band": Color(0.949, 0.439, 0.541),
		"wear_skirt": true,
	},
]

## Older build identifiers. The four 2D avatar names came from the retired Settings
## roster; `girl_1` appears in the version-1 save fixture. Ranger and Mage saves came
## from earlier review builds and must not make either NPC playable again.
const LEGACY_ALIASES: Dictionary = {
	"ana": "girl",
	"daisy": "girl",
	"girl_1": "girl",
	"bino": "boy",
	"carlo": "boy",
	"ranger": "boy",
	"mage": "boy",
	"kaykit_ranger": "boy",
	"kaykit_mage": "boy",
}


## True only for the two current selectable ids.
static func is_playable(character_id: String) -> bool:
	var clean: String = character_id.strip_edges().to_lower()
	for entry: Dictionary in ROSTER:
		if str(entry["id"]) == clean:
			return true
	return false


## A current playable id. Known legacy ids keep their closest gender where one is clear;
## anything else (including Ranger/Mage) falls back to the existing male character.
static func normalize_id(character_id: String) -> String:
	var clean: String = character_id.strip_edges().to_lower()
	if is_playable(clean):
		return clean
	if LEGACY_ALIASES.has(clean):
		return str(LEGACY_ALIASES[clean])
	return DEFAULT_ID


## The full roster entry for an id, after legacy resolution. A duplicate is returned so a
## caller can adjust presentation data without mutating the roster.
static func entry(character_id: String) -> Dictionary:
	var resolved: String = normalize_id(character_id)
	for candidate: Dictionary in ROSTER:
		if str(candidate["id"]) == resolved:
			return candidate.duplicate(true)
	return (ROSTER[0] as Dictionary).duplicate(true)


## The fields Player3D needs for a choice.
static func appearance(character_id: String) -> Dictionary:
	var profile: Dictionary = entry(character_id)
	return {
		"id": str(profile["id"]),
		"model": str(profile["model"]),
		"skin": str(profile["skin"]),
		"hair": str(profile["hair"]),
		"scale": float(profile["scale"]),
		"backpack_color": profile.get("backpack_color", Color(0.12, 0.36, 0.72)),
		"backpack_accent": profile.get("backpack_accent", Color(0.09, 0.26, 0.56)),
		"wear_skirt": bool(profile.get("wear_skirt", false)),
		"sombrero": bool(profile.get("sombrero", false)),
		"sombrero_band": profile.get("sombrero_band", Color(0.949, 0.439, 0.541)),
		"baseball_cap": bool(profile.get("baseball_cap", false)),
		"cap_crown": profile.get("cap_crown", Color(0.22, 0.42, 0.76)),
		"cap_panel": profile.get("cap_panel", Color(0.78, 0.18, 0.18)),
		"cap_brim": profile.get("cap_brim", Color(0.18, 0.36, 0.70)),
		"cap_emblem": profile.get("cap_emblem", Color(0.95, 0.78, 0.15)),
	}


static func display_name(character_id: String) -> String:
	return str(entry(character_id)["name"])
