extends Control
## Credits and the educational provenance summary.
##
## This screen deliberately states which curriculum content came from the approved
## pre-proposal and which is still placeholder content awaiting teacher review, so a
## classroom reviewer can see the gaps from inside the game rather than only in the data.
##
## PRESENTATION. Three distinct cream cards instead of one text wall: About, Curriculum
## source, and Known content gaps. Each card opens with a section header carrying an icon
## badge, and every gap line is prefixed with a status chip.
##
## THE STATUS CHIPS USE THE ROADMAP'S OWN VOCABULARY (docs/WORD_QUEST_MASTER_ROADMAP.md
## section 6.5, "Registered content gaps"). That table documents FOUR gap states, not three:
##
##   Placeholder - needs teacher review      (Home, Store, Cold Spring, Gymnasium)
##   Unavailable - deliberately omitted      (the Grade 3 sight-word list)
##   Uncovered / out of scope                (Day 6 Question Workshop, Day 7 Story Comp.)
##   Mismatch documented; wording preserved  (Farm theme vs. the source wording)
##
## Collapsing "Unavailable" into "Uncovered" would merge two states the roadmap explicitly
## separates: the sight-word list was never supplied AND its omission was a deliberate
## design decision, whereas Day 6 and Day 7 are competencies with no assigned session. They
## are therefore kept apart here, using the roadmap's exact words rather than a new scheme.
##
## Nothing below is invented. Every sentence, the source name, the competency code and every
## gap line are carried over verbatim from the previous version of this screen.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"

const VERIFIED_SOURCE: String = "pre-proposal-mobile.wps - Pedagogical Innovation Content, Days 1-8"

## The verified curriculum source. Carries the star artwork, because verified content is
## exactly what the gold star means everywhere else in the game.
const STATUS_VERIFIED: String = "VERIFIED"
## Roadmap 6.5: "Placeholder - needs teacher review".
const STATUS_PLACEHOLDER: String = "PLACEHOLDER"
## Roadmap 6.5: "Unavailable - deliberately omitted".
const STATUS_UNAVAILABLE: String = "NOT SUPPLIED"
## Roadmap 6.5: "Uncovered / out of scope".
const STATUS_UNCOVERED: String = "NOT COVERED"
## Roadmap 6.5: "Mismatch documented; wording preserved".
const STATUS_MISMATCH: String = "WORDING KEPT"

## Badge colour and the ink that stays legible on it. The contrast ratios were chosen
## against the same luminance reasoning used for the activity footer's judgement colours:
## cream ink only on the two dark badges, dark ink on the three light ones.
##
## NOT COVERED used to be a wood brown (COLOR_WOOD_MEDIUM). That was a leftover of the
## retired wooden surfaces: the five states now read green / amber / grey / sky / terracotta,
## and the sky accent is one of the approved palette's own hues.
const BADGE_STYLE: Dictionary = {
	STATUS_VERIFIED: {"fill": UITheme.COLOR_GREEN_PRIMARY, "ink": UITheme.COLOR_TEXT_DARK},
	STATUS_PLACEHOLDER: {"fill": UITheme.COLOR_WARNING, "ink": UITheme.COLOR_TEXT_DARK},
	STATUS_UNAVAILABLE: {"fill": UITheme.COLOR_LOCKED, "ink": UITheme.COLOR_TEXT_LIGHT},
	STATUS_UNCOVERED: {"fill": UITheme.COLOR_SKY_DEEP, "ink": UITheme.COLOR_TEXT_DARK},
	STATUS_MISMATCH: {"fill": UITheme.COLOR_TERRA_COTTA, "ink": UITheme.COLOR_TEXT_DARK},
}

## Every gap line below is the wording of the previous screen, unchanged. Only the leading
## "- " bullet is replaced by a status chip.
const GAPS: Array = [
	{"status": STATUS_PLACEHOLDER, "text": "Home - four picture meanings are placeholders. Only 'dam' is verified."},
	{"status": STATUS_PLACEHOLDER, "text": "Sari-Sari Store - four shopping sentences are placeholders."},
	{"status": STATUS_PLACEHOLDER, "text": "Libuacan Cold Spring - five sentence seeds are placeholders."},
	{"status": STATUS_PLACEHOLDER, "text": "Gymnasium - the odd-one-out sets are placeholders; the source defines cluster sorting only."},
	{"status": STATUS_UNAVAILABLE, "text": "School - no Grade 3 sight-word list was ever supplied, so none is included."},
	{"status": STATUS_UNCOVERED, "text": "Day 6 Question Workshop (Who/What) - not covered by any session."},
	{"status": STATUS_UNCOVERED, "text": "Day 7 Story Comprehension (EN3CAT-I-2) - not covered; the story text was never supplied."},
	{"status": STATUS_MISMATCH, "text": "Farm sentences follow the source wording (Bill, forest, market) and are not farm-themed."},
]

const CLOSING_NOTES: Array = [
	"Placeholder content is marked in the data as content_source: placeholder with review_status: needs_teacher_review, and is never presented as teacher-verified.",
	"Artwork is placeholder scenery drawn in code; no production art assets are included yet.",
	"\"Coconut Palm\", \"Banana Plant\" and \"Bamboo Clump\" by vinish.dev (https://vinish.dev/free-3d-models/jungle), CC BY 4.0; used unmodified apart from in-game scaling. See docs/ASSET_INVENTORY.md section 12.",
	"\"Taro Plant\" and \"Pineapple\" by Polyfork (https://polyfork.dev), CC BY 4.0 for the mesh files (commercial use otherwise attribution-free); used unmodified apart from in-game scaling. See docs/ASSET_INVENTORY.md section 13.",
	"\"Beach Ball\" by the_normalgamer via Poly Pizza (https://poly.pizza/m/4IwPTeOmq6c), CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/); used unmodified apart from in-game scaling. See docs/ASSET_INVENTORY.md section 15.",
]


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.calm_backdrop())

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(14)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(14)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(8)))
	margin.add_child(column)

	column.add_child(UIKit.display_label("CREDITS", 38))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# SHOW_ALWAYS, not the AUTO default. Three cards are taller than one, and a bar that only
	# appears on hover gave no hint there was more to read. Matches the other scrolling screens.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	UIKit.style_scrollbar(scroll)
	column.add_child(scroll)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(UIKit.px(10)))
	scroll.add_child(stack)

	_build_about(stack)
	_build_source(stack)
	_build_gaps(stack)

	var back: Button = UIKit.button("BACK", true, Vector2(220, 80), 20)
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(TITLE_SCENE))
	column.add_child(back)


## 44 vertical, as on every other content card in the game.
##
## The figures below were measured against the painted contour the old parchment texture
## drew: a column-by-column scan of a real render put the inner contour at dx 23..27 and a
## row-by-row scan put it at dy 24..27, so content had to clear 28. 32 cleared it but left
## a one-pixel gap to the descenders' ink; 44 leaves about 12px of visible surface. 32
## horizontal cleared the same contour by only 4px, which is why Settings moved to 44 on
## both axes; Credits' text is centred or single-line, so 32 is left alone here rather than
## changed without measurement. The surface is a flat 2px contour now, so these margins are
## breathing room rather than a clearance requirement -- kept because they are what the
## screen's rhythm was measured at.
func _card() -> PanelContainer:
	var card: PanelContainer = UIKit.padded_card(32.0, 44.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


## Section header: an illustrated icon badge beside a bold title, with a rule beneath.
func _section_header(icon: Texture2D, title_text: String) -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", int(UIKit.px(6)))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10)))
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	wrap.add_child(row)

	var badge: TextureRect = ArtLibrary.sprite(icon, Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)

	var label: Label = UIKit.display_label(title_text, 24, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# EXPAND_FILL, not left to the HBox's default. An autowrapping Label reports a minimum
	# width of about 1px, so without this the row handed it only the custom minimum of 220 and
	# "Known content gaps for teacher review" wrapped onto three lines, the last of which was
	# cut by the card's own contour. A minimum is still needed so the header cannot be
	# squeezed narrower than a readable column, but it must not be the width it receives.
	label.custom_minimum_size = Vector2(UIKit.px(220.0), 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)

	var rule: ColorRect = ColorRect.new()
	rule.color = UITheme.COLOR_CARD_EDGE
	rule.custom_minimum_size = Vector2(0, UIKit.px(3))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


## A status chip: a small rounded plate in the status colour, with legible ink and the
## roadmap's own word on it. Text rather than an icon, because at 15px a pictogram of
## "out of scope" is ambiguous and the word is not.
func _badge(status: String) -> PanelContainer:
	var style: Dictionary = BADGE_STYLE.get(status, BADGE_STYLE[STATUS_PLACEHOLDER]) as Dictionary
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = style["fill"] as Color
	box.set_border_width_all(3)
	box.border_color = UITheme.COLOR_WOOD_DARKEST
	box.set_corner_radius_all(int(UIKit.px(11)))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var label: Label = UIKit.display_label(status, 14, style["ink"] as Color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(label)
	return chip


## One gap: a status chip and the wording beside it.
func _gap_row(status: String, text: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12)))
	row.add_child(_badge(status))

	var body: Label = UIKit.body_regular_label(text, 16, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# BOTH, deliberately. An autowrapping Label reports a minimum width of about 1px, so
	# without a minimum width AND SIZE_EXPAND_FILL the HBox squeezes it and it wraps one
	# character per line.
	body.custom_minimum_size = Vector2(UIKit.px(300.0), 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	return row


## A verified line. Uses the same VERIFIED chip as the gap rows use for their statuses, so
## "what is verified" is stated with the same vocabulary and the same component as "what is
## not". The gold star still marks the section; repeating it on every line said the same
## thing twice and cost horizontal room.
func _verified_row(text: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12)))
	row.add_child(_badge(STATUS_VERIFIED))
	var body: Label = UIKit.body_regular_label(text, 16, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(UIKit.px(300.0), 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	return row


## A centred foliage sprig, the project's recurring decorative flourish.
func _sprig() -> Control:
	var holder: CenterContainer = CenterContainer.new()
	var sprig: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE, Vector2(UIKit.px(96.0), UIKit.px(28.0)))
	holder.add_child(sprig)
	return holder


func _card_body(card: PanelContainer, separation: float) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", int(UIKit.px(separation)))
	card.add_child(box)
	return box


func _build_about(stack: VBoxContainer) -> void:
	var card: PanelContainer = _card()
	stack.add_child(card)
	var box: VBoxContainer = _card_body(card, 8.0)

	var title: Label = UIKit.display_label("WORD QUEST: SECRET SENTENCE MISSION", 26, UITheme.COLOR_TEXT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(title)

	var intro: Label = UIKit.body_regular_label(
		"An educational research prototype for Grade 3 English: vocabulary development and correct sentence construction.",
		18, true)
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(intro)

	box.add_child(_sprig())


func _build_source(stack: VBoxContainer) -> void:
	var card: PanelContainer = _card()
	stack.add_child(card)
	var box: VBoxContainer = _card_body(card, 8.0)

	box.add_child(_section_header(ArtLibrary.UI_STAR, "Curriculum source"))
	box.add_child(_verified_row("Verified content comes from: %s" % VERIFIED_SOURCE))
	box.add_child(_verified_row("Competency EN3VWK-I-1: identify high-frequency words accurately."))


func _build_gaps(stack: VBoxContainer) -> void:
	var card: PanelContainer = _card()
	stack.add_child(card)
	var box: VBoxContainer = _card_body(card, 8.0)

	box.add_child(_section_header(ArtLibrary.UI_STARBURST, "Known content gaps for teacher review"))

	for gap: Dictionary in GAPS:
		box.add_child(_gap_row(str(gap["status"]), str(gap["text"])))

	box.add_child(_sprig())

	for note_text: String in CLOSING_NOTES:
		var note: Label = UIKit.body_regular_label(note_text, 16, true)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
