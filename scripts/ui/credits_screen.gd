extends Control
## Credits and the educational provenance summary.
##
## This screen deliberately states which curriculum content came from the approved
## pre-proposal and which is still placeholder content awaiting teacher review, so a
## classroom reviewer can see the gaps from inside the game rather than only in the data.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"

const VERIFIED_SOURCE: String = "pre-proposal-mobile.wps - Pedagogical Innovation Content, Days 1-8"


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.sky_backdrop())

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

	column.add_child(UIKit.title_label("CREDITS", 38))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	# padded_card, not card(): card()'s 14px vertical padding sits inside the border line the
	# parchment art draws about 28.5px in, so the title ran straight onto the contour. This
	# card lives inside a scroller, so the extra height is simply scrollable.
	var card: PanelContainer = UIKit.padded_card(32.0, 24.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)

	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(UIKit.px(5)))
	card.add_child(body)

	body.add_child(UIKit.title_label("WORD QUEST: SECRET SENTENCE MISSION", 26, UITheme.COLOR_TEXT_DARK))
	body.add_child(UIKit.body_label("An educational research prototype for Grade 3 English: vocabulary development and correct sentence construction.", 18, true))
	body.add_child(UIKit.hsep())

	body.add_child(UIKit.title_label("Curriculum source", 20, UITheme.COLOR_TEXT_DARK))
	body.add_child(UIKit.body_label("Verified content comes from: %s" % VERIFIED_SOURCE, 16, true))
	body.add_child(UIKit.body_label("Competency EN3VWK-I-1: identify high-frequency words accurately.", 16, true))
	body.add_child(UIKit.hsep())

	body.add_child(UIKit.title_label("Known content gaps for teacher review", 20, UITheme.COLOR_TEXT_DARK))
	for line: String in [
		"Home - four picture meanings are placeholders. Only 'dam' is verified.",
		"Sari-Sari Store - four shopping sentences are placeholders.",
		"Libuacan Cold Spring - five sentence seeds are placeholders.",
		"Gymnasium - the odd-one-out sets are placeholders; the source defines cluster sorting only.",
		"School - no Grade 3 sight-word list was ever supplied, so none is included.",
		"Day 6 Question Workshop (Who/What) - not covered by any session.",
		"Day 7 Story Comprehension (EN3CAT-I-2) - not covered; the story text was never supplied.",
		"Farm sentences follow the source wording (Bill, forest, market) and are not farm-themed.",
	]:
		var bullet: Label = UIKit.body_label("- %s" % line, 15, true)
		bullet.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		bullet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(bullet)

	body.add_child(UIKit.hsep())
	var note: Label = UIKit.body_label("Placeholder content is marked in the data as content_source: placeholder with review_status: needs_teacher_review, and is never presented as teacher-verified.", 16, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	var art: Label = UIKit.body_label("Artwork is placeholder scenery drawn in code; no production art assets are included yet.", 16, true)
	art.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	art.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(art)

	var back: Button = UIKit.button("BACK", true, Vector2(220, 80), 20)
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(TITLE_SCENE))
	column.add_child(back)
