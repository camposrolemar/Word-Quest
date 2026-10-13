extends Control
## Credits and the educational provenance summary.
##
## This screen deliberately states which curriculum content came from the approved
## pre-proposal and which is still placeholder content awaiting teacher review, so a
## classroom reviewer can see the gaps from inside the game.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"

const VERIFIED_SOURCE: String = "pre-proposal-mobile.wps - Pedagogical Innovation Content, Days 1-8"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.24, 0.42, 0.30)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.35)))

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(UIKit.title_label("CREDITS", 52))
	column.add_child(UIKit.hsep())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	var card: PanelContainer = UIKit.panel(true)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)

	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	card.add_child(body)

	body.add_child(UIKit.body_label("WORD QUEST: SECRET SENTENCE MISSION", 30, true))
	body.add_child(UIKit.body_label("An educational research prototype for Grade 3 English: vocabulary development and correct sentence construction.", 22, true))
	body.add_child(UIKit.hsep())

	body.add_child(UIKit.body_label("Curriculum source", 26, true))
	body.add_child(UIKit.body_label("Verified content comes from: %s" % VERIFIED_SOURCE, 20, true))
	body.add_child(UIKit.body_label("Competency EN3VWK-I-1: identify high-frequency words accurately.", 20, true))
	body.add_child(UIKit.hsep())

	body.add_child(UIKit.body_label("Known content gaps for teacher review", 26, true))
	for line: String in [
		"Home - four picture meanings are placeholders. Only 'dam' is verified.",
		"Sari-Sari Store - four shopping sentences are placeholders.",
		"Libuacan Cold Spring - about six sentence seeds are placeholders.",
		"School - no Grade 3 sight-word list was ever supplied, so none is included.",
		"Day 6 Question Workshop (Who/What) - not covered by any session.",
		"Day 7 Story Comprehension (EN3CAT-I-2) - not covered; the story text was never supplied.",
		"Farm sentences follow the source wording (Bill, forest, market) and are not farm-themed.",
	]:
		body.add_child(UIKit.body_label("- %s" % line, 19, true))
	body.add_child(UIKit.hsep())

	body.add_child(UIKit.body_label("Placeholder content is marked in the data as content_source: placeholder with review_status: needs_teacher_review, and is never presented as teacher-verified.", 20, true))
	body.add_child(UIKit.body_label("Artwork is placeholder scenery drawn in code; no production art assets are included yet.", 20, true))

	var back: Button = UIKit.button("BACK", true, Vector2(240, 88))
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(TITLE_SCENE))
	column.add_child(back)
