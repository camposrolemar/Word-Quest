class_name SariSariStorefront
extends RefCounted
## Procedural storefront dressing for the production Sari-Sari Store.
##
## The Store's walls, doorway, roof, plinth, fence and marker are built and validated elsewhere.
## This builder only adds the *tindahan* layer: a corrugated awning over the west-facing serving
## window, a customer counter, hanging sachet rows, candy jars, bottled drinks, beverage crates,
## household-goods shelves and a small handwritten price board. Every piece is visual only -- no
## collision, no interaction, no progression. The central doorway lane is deliberately left clear.
##
## Everything is low-poly primitives with flat materials, matching the village's existing kit.

const DARK_WOOD: Color = Color(0.30, 0.18, 0.09)
const TAN_WOOD: Color = Color(0.60, 0.41, 0.22)
const PALE_WOOD: Color = Color(0.76, 0.58, 0.36)
const TIN: Color = Color(0.62, 0.66, 0.60)
const TIN_RIDGE: Color = Color(0.49, 0.54, 0.49)
const SACHET_COLOURS: Array[Color] = [
	Color(0.88, 0.24, 0.20), Color(0.96, 0.73, 0.18), Color(0.20, 0.48, 0.82),
	Color(0.30, 0.70, 0.34), Color(0.94, 0.52, 0.72), Color(0.96, 0.91, 0.78),
]
const GOODS_COLOURS: Array[Color] = [
	Color(0.92, 0.35, 0.24), Color(0.27, 0.58, 0.84), Color(0.94, 0.78, 0.26),
	Color(0.45, 0.74, 0.40), Color(0.86, 0.55, 0.85),
]
const PACK_WHITE: Color = Color(0.94, 0.92, 0.84)
const CAN_METAL: Color = Color(0.72, 0.75, 0.72)
const RICE_SACK: Color = Color(0.90, 0.86, 0.68)
const EGG_SHELL: Color = Color(0.93, 0.86, 0.68)


## `store` is the site centre and `wide`/`deep` the Store's existing footprint. The facade
## faces west, toward the road, so all front fixtures live at decreasing x from the west wall.
static func build(parent: Node3D, body: StaticBody3D, store: Vector3, wide: float, deep: float) -> Node3D:
	var front: Node3D = Node3D.new()
	front.name = "Storefront"
	parent.add_child(front)
	var face_x: float = store.x - wide * 0.5 - 0.45
	var south_z: float = store.z + deep * 0.5 - 1.0
	var north_z: float = store.z - deep * 0.5 + 1.0
	_build_awning(front, face_x, store.z, deep)
	_build_counter(front, body, face_x - 0.35, south_z)
	_build_hanging_sachets(front, face_x - 0.15, south_z)
	_build_window_goods(front, face_x + 0.95, south_z)
	_build_candy_jars(front, face_x - 0.35, south_z)
	_build_counter_extras(front, face_x - 0.35, south_z)
	# The basket, bottle crate and loose bottles sit on one low wooden stand in the south
	# display row beside the produce counter. The doorway and the marker-to-door path stay
	# completely clear, and the stand carries its own matching collider.
	_build_merchandise_stand(front, body, face_x - 3.75, store.z + 3.1)
	_build_goods_shelf(front, body, face_x - 0.20, north_z)
	_build_rice_sacks(front, face_x - 1.75, north_z - 0.9)
	_build_stool(front, body, face_x - 1.55, store.z + 0.9)
	_build_price_board(front, face_x - 0.05, south_z)
	return front


## Corrugated tin extension over the whole frontage. Two posts carry it; the centre doorway
## lane between them stays open for the learner walking to the marker and the entrance.
static func _build_awning(parent: Node3D, face_x: float, centre_z: float, deep: float) -> void:
	var roof: Node3D = Node3D.new()
	roof.name = "SariSariAwning"
	parent.add_child(roof)
	var slope: float = 0.16
	var outer_x: float = face_x - 2.1
	var centre_x: float = (face_x + outer_x) * 0.5
	var span_z: float = deep - 0.4
	var panels: int = 6
	for index: int in panels:
		var panel: MeshInstance3D = _box(
			roof, "AwningTin%02d" % index,
			Vector3(centre_x, 2.82, centre_z - span_z * 0.5 + (float(index) + 0.5) * span_z / float(panels)),
			Vector3(face_x - outer_x + 0.10, 0.055, span_z / float(panels) - 0.01),
			TIN if index % 2 == 0 else TIN_RIDGE
		)
		panel.rotation.z = slope
	for ridge: int in 9:
		var strip: MeshInstance3D = _box(
			roof, "AwningRidge%02d" % ridge,
			Vector3(centre_x, 2.90, centre_z - span_z * 0.5 + float(ridge) * span_z / 8.0),
			Vector3(face_x - outer_x + 0.10, 0.045, 0.035), TIN_RIDGE
		)
		strip.rotation.z = slope
	for side: float in [-1.0, 1.0]:
		var post_z: float = centre_z + side * (deep * 0.5 - 0.35)
		_box(roof, "AwningPost%s" % ("South" if side > 0.0 else "North"),
			Vector3(outer_x + 0.10, 1.27, post_z), Vector3(0.14, 2.54, 0.14), DARK_WOOD)
		# A short knee brace reads as hand-built rather than a floating roof.
		var brace: MeshInstance3D = _box(roof, "AwningBrace%s" % ("South" if side > 0.0 else "North"),
			Vector3(outer_x + 0.50, 2.30, post_z), Vector3(0.90, 0.10, 0.10), TAN_WOOD)
		brace.rotation.z = -0.42


## The customer counter sits at the open serving window on the south cell. Its top carries
## jars; goods are stacked on the low shelf beneath it. The door cell three metres north is clear.
static func _build_counter(parent: Node3D, body: StaticBody3D, x: float, z: float) -> void:
	var counter: Node3D = Node3D.new()
	counter.name = "ServingCounter"
	counter.position = Vector3(x, 0.0, z)
	parent.add_child(counter)
	# One box over the counter's actual footprint: top, front and end panels. Small jars and
	# goods on top are decorative and deliberately non-colliding.
	add_box_collider(body, "ServingCounterCollider",
		Vector3(x, 0.54, z), Vector3(1.05, 1.08, 2.30))
	_box(counter, "CounterTop", Vector3(0.0, 1.02, 0.0), Vector3(1.05, 0.12, 2.30), PALE_WOOD)
	_box(counter, "CounterFront", Vector3(-0.42, 0.55, 0.0), Vector3(0.12, 0.90, 2.20), TAN_WOOD)
	_box(counter, "CounterShelf", Vector3(0.0, 0.22, 0.0), Vector3(0.90, 0.08, 2.10), DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		_box(counter, "CounterEnd%s" % ("South" if side > 0.0 else "North"),
			Vector3(0.0, 0.52, side * 1.08), Vector3(0.95, 0.92, 0.12), DARK_WOOD)
	# Small goods stacked behind the counter, visible through the open window.
	for index: int in 4:
		_box(counter, "CounterGoods%02d" % index,
			Vector3(0.22, 0.42 + float(index % 2) * 0.30, -0.75 + float(index) * 0.50),
			Vector3(0.34, 0.26, 0.36), GOODS_COLOURS[index % GOODS_COLOURS.size()])


## Three organised rows of hanging sachets on a rod under the awning: shampoo, detergent,
## coffee and powdered-juice packets. A pale header band on each packet reads as printed
## packaging at gameplay distance; small toothpaste tubes hang at the north end.
static func _build_hanging_sachets(parent: Node3D, x: float, z: float) -> void:
	var rack: Node3D = Node3D.new()
	rack.name = "SachetRack"
	parent.add_child(rack)
	_box(rack, "SachetRod", Vector3(x, 2.22, z), Vector3(0.05, 0.05, 2.30), DARK_WOOD)
	for row: int in 3:
		var count: int = 6 if row < 2 else 5
		var packet_height: float = 0.30 - 0.035 * float(row)
		var packet_width: float = 0.19 - 0.015 * float(row)
		for index: int in count:
			var wobble: float = 0.018 * sin(float(index) * 1.9 + float(row) * 2.3)
			var packet_z: float = z - 0.92 + float(index) * (1.84 / float(count - 1)) + wobble
			var packet_y: float = 1.92 - float(row) * 0.35 - 0.02 * cos(float(index) * 1.4)
			var colour: Color = SACHET_COLOURS[(index + row * 2) % SACHET_COLOURS.size()]
			var packet: MeshInstance3D = _box(
				rack, "Sachet_%d_%d" % [row, index],
				Vector3(x - 0.03, packet_y, packet_z),
				Vector3(0.025, packet_height, packet_width), colour
			)
			packet.rotation.x = 0.05 * sin(float(index) * 1.7 + float(row))
			_box(rack, "SachetHeader_%d_%d" % [row, index],
				Vector3(x - 0.052, packet_y + packet_height * 0.34, packet_z),
				Vector3(0.012, packet_height * 0.20, packet_width * 0.85), PACK_WHITE)
	# Two toothpaste tubes at the north end: a narrow tube and a small pale cap.
	for tube: int in 2:
		var tube_z: float = z + 1.02 + float(tube) * 0.22
		_box(rack, "ToothpasteTube%02d" % tube,
			Vector3(x - 0.02, 1.72, tube_z), Vector3(0.07, 0.42, 0.13),
			GOODS_COLOURS[(tube + 1) % GOODS_COLOURS.size()])
		_box(rack, "ToothpasteCap%02d" % tube,
			Vector3(x - 0.02, 1.50, tube_z), Vector3(0.08, 0.07, 0.14), PACK_WHITE)
	# Two little hanging price tags on the rack face; they read as handwritten sari-sari labels.
	for tag: int in 2:
		_box(rack, "PriceTag%02d" % tag,
			Vector3(x - 0.055, 2.05, z - 0.60 + float(tag) * 1.20),
			Vector3(0.012, 0.20, 0.26), PACK_WHITE)
		var label: Label3D = Label3D.new()
		label.name = "PriceTagLabel%02d" % tag
		label.text = "5" if tag == 0 else "10"
		label.font_size = 22
		label.pixel_size = 0.0022
		label.outline_size = 4
		label.modulate = Color(0.16, 0.09, 0.04)
		label.rotation.y = -PI * 0.5
		label.position = Vector3(x - 0.07, 2.05, z - 0.60 + float(tag) * 1.20)
		rack.add_child(label)


## A shelf just inside the open serving window. Without it the window reads as an empty
## room; these small boxes and bottles make the shop look stocked from the customer's side.
static func _build_window_goods(parent: Node3D, x: float, z: float) -> void:
	var interior: Node3D = Node3D.new()
	interior.name = "WindowGoods"
	interior.position = Vector3(x, 0.0, z)
	parent.add_child(interior)
	for tier: int in 2:
		_box(interior, "WindowShelf%02d" % tier,
			Vector3(0.0, 0.95 + float(tier) * 0.70, 0.0),
			Vector3(0.45, 0.07, 1.60), TAN_WOOD)
		for index: int in 5:
			var item_z: float = -0.64 + float(index) * 0.32
			var item_y: float = 1.14 + float(tier) * 0.70
			if index % 2 == 0:
				_cylinder(interior, "WindowCan_%d_%d" % [tier, index],
					Vector3(0.0, item_y - 0.04, item_z), 0.11, 0.22, CAN_METAL)
			else:
				_box(interior, "WindowBiscuit_%d_%d" % [tier, index],
					Vector3(0.0, item_y - 0.05, item_z),
					Vector3(0.24, 0.19, 0.28),
					GOODS_COLOURS[(index + tier * 3) % GOODS_COLOURS.size()])


## Three glass-style jars with bright contents and lids, sitting on the counter top.
static func _build_candy_jars(parent: Node3D, x: float, z: float) -> void:
	for index: int in 3:
		var jar: Node3D = Node3D.new()
		jar.name = "CandyJar%02d" % index
		jar.position = Vector3(x - 0.10, 1.10, z - 0.88 + float(index) * 0.32)
		parent.add_child(jar)
		_cylinder(
			jar, "JarGlass", Vector3.ZERO, 0.16, 0.30,
			GOODS_COLOURS[(index + 2) % GOODS_COLOURS.size()].lightened(0.20)
		)
		_cylinder(jar, "JarLid", Vector3(0.0, 0.17, 0.0), 0.17, 0.045, TAN_WOOD)


## A cash box, a small weighing scale and an egg tray on the customer side of the counter.
## They occupy the north half so the candy jars stay readable on the south half.
static func _build_counter_extras(parent: Node3D, x: float, z: float) -> void:
	var cash: Node3D = Node3D.new()
	cash.name = "CashBox"
	cash.position = Vector3(x - 0.10, 1.09, z + 0.42)
	parent.add_child(cash)
	_box(cash, "CashBody", Vector3.ZERO, Vector3(0.42, 0.20, 0.46), DARK_WOOD)
	_box(cash, "CashLid", Vector3(0.0, 0.12, -0.04), Vector3(0.44, 0.05, 0.34), TAN_WOOD)
	_box(cash, "CashSlot", Vector3(0.0, 0.16, 0.04), Vector3(0.20, 0.02, 0.06), PACK_WHITE)

	var scale: Node3D = Node3D.new()
	scale.name = "WeighingScale"
	scale.position = Vector3(x - 0.10, 1.09, z + 0.86)
	parent.add_child(scale)
	_box(scale, "ScaleBase", Vector3.ZERO, Vector3(0.30, 0.10, 0.30), TAN_WOOD)
	_cylinder(scale, "ScalePost", Vector3(0.0, 0.14, 0.0), 0.05, 0.18, CAN_METAL)
	_cylinder(scale, "ScaleTray", Vector3(0.0, 0.25, 0.0), 0.17, 0.04, PACK_WHITE)

	var eggs: Node3D = Node3D.new()
	eggs.name = "EggTray"
	eggs.position = Vector3(x - 0.28, 1.09, z - 0.42)
	parent.add_child(eggs)
	_box(eggs, "TrayBase", Vector3.ZERO, Vector3(0.34, 0.05, 0.44), TAN_WOOD)
	for index: int in 6:
		_box(eggs, "Egg%02d" % index,
			Vector3(-0.08 + 0.08 * float(index % 2), 0.055, -0.14 + 0.14 * float(index / 2)),
			Vector3(0.07, 0.08, 0.10), EGG_SHELL)


## One low wooden stand beside the serving counter carries the existing bottle crate,
## the plastic basket and the loose drinks. Everything sits ON the top board instead of on
## the ground, so the frontage reads as a deliberate merchandise display.
static func _build_merchandise_stand(parent: Node3D, body: StaticBody3D, x: float, z: float) -> void:
	var stand: Node3D = Node3D.new()
	stand.name = "MerchandiseStand"
	stand.position = Vector3(x, 0.0, z)
	parent.add_child(stand)
	var top_size: Vector3 = Vector3(1.80, 0.08, 1.60)
	_box(stand, "StandTop", Vector3(0.0, 0.62, 0.0), top_size, TAN_WOOD)
	for sx: float in [-0.70, 0.70]:
		for sz: float in [-0.60, 0.60]:
			_box(stand, "StandLeg", Vector3(sx, 0.29, sz), Vector3(0.10, 0.58, 0.10), DARK_WOOD)
	# One box exactly as wide as the top board and as tall as the legs. The player now meets
	# the visible table rather than walking through it; the box stops at the table top and
	# never reaches the doorway three metres north.
	add_box_collider(body, "MerchandiseStandCollider",
		Vector3(x, 0.33, z), Vector3(top_size.x, 0.66, top_size.z))

	# The reusable drink crate, lifted onto the stand with its bottles showing above the rim.
	var crate: Node3D = Node3D.new()
	crate.name = "DrinkCrate"
	crate.position = Vector3(-0.35, 0.66, 0.0)
	stand.add_child(crate)
	_box(crate, "CrateBase", Vector3(0.0, 0.13, 0.0), Vector3(0.90, 0.07, 1.00), DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		_box(crate, "CrateRimX%s" % ("South" if side > 0.0 else "North"),
			Vector3(0.0, 0.24, side * 0.48), Vector3(0.90, 0.22, 0.06), TAN_WOOD)
		_box(crate, "CrateRimZ%s" % ("East" if side > 0.0 else "West"),
			Vector3(side * 0.42, 0.24, 0.0), Vector3(0.06, 0.22, 1.00), TAN_WOOD)
	for index: int in 6:
		_cylinder(crate, "CrateBottle%02d" % index,
			Vector3(-0.27 + 0.27 * float(index % 3), 0.31, -0.30 + 0.30 * float(index / 3)),
			0.065, 0.20, SACHET_COLOURS[(index + 3) % SACHET_COLOURS.size()])

	# The plastic basket sits on the same top board at the east end of the crate.
	var basket: Node3D = Node3D.new()
	basket.name = "PlasticBasket"
	basket.position = Vector3(0.55, 0.66, 0.0)
	stand.add_child(basket)
	_box(basket, "BasketBase", Vector3(0.0, 0.06, 0.0), Vector3(0.46, 0.08, 0.46), GOODS_COLOURS[2])
	for side: float in [-1.0, 1.0]:
		_box(basket, "BasketRimX%s" % ("South" if side > 0.0 else "North"),
			Vector3(0.0, 0.16, side * 0.21), Vector3(0.46, 0.18, 0.05), GOODS_COLOURS[1])
		_box(basket, "BasketRimZ%s" % ("East" if side > 0.0 else "West"),
			Vector3(side * 0.21, 0.16, 0.0), Vector3(0.05, 0.18, 0.46), GOODS_COLOURS[1])

	# Six bottled drinks in two rows on the front edge of the top board, clear of the crate.
	for index: int in 6:
		var bottle: Node3D = Node3D.new()
		bottle.name = "Bottle%02d" % index
		bottle.position = Vector3(
			-0.60 + 0.30 * float(index % 3), 0.66, -0.72 + 0.14 * float(index / 3)
		)
		stand.add_child(bottle)
		_cylinder(bottle, "BottleBody", Vector3.ZERO, 0.07, 0.34,
			SACHET_COLOURS[index % SACHET_COLOURS.size()])
		_cylinder(bottle, "BottleCap", Vector3(0.0, 0.19, 0.0), 0.045, 0.05, PALE_WOOD)


## Two-tier shelf of household essentials: soap, toothpaste and detergent sachets.
static func _build_goods_shelf(parent: Node3D, body: StaticBody3D, x: float, z: float) -> void:
	var shelf: Node3D = Node3D.new()
	shelf.name = "EssentialsShelf"
	shelf.position = Vector3(x, 0.0, z)
	parent.add_child(shelf)
	# The rack's two posts and boards span this footprint; the cans, cups and soap on them
	# stay decorative rather than getting one collider each.
	add_box_collider(body, "EssentialsShelfCollider",
		Vector3(x, 0.72, z), Vector3(0.70, 1.44, 1.45))
	for tier: int in 2:
		_box(shelf, "ShelfBoard%02d" % tier,
			Vector3(0.0, 0.62 + float(tier) * 0.72, 0.0),
			Vector3(0.70, 0.07, 1.45), TAN_WOOD)
		var base_y: float = 0.66 + float(tier) * 0.72
		for index: int in 5:
			var item_z: float = -0.58 + float(index) * 0.29
			var colour: Color = GOODS_COLOURS[(index + tier * 2) % GOODS_COLOURS.size()]
			if tier == 0:
				if index % 3 == 0:
					_box(shelf, "BiscuitPack_%02d" % index,
						Vector3(-0.04, base_y + 0.08, item_z),
						Vector3(0.20, 0.16, 0.26), colour)
				elif index % 3 == 1:
					_cylinder(shelf, "NoodleCup_%02d" % index,
						Vector3(-0.04, base_y + 0.11, item_z), 0.10, 0.22, PACK_WHITE)
				else:
					_cylinder(shelf, "SardineCan_%02d" % index,
						Vector3(-0.04, base_y + 0.09, item_z), 0.09, 0.18, CAN_METAL)
			else:
				if index % 2 == 0:
					_box(shelf, "CornedBeefTin_%02d" % index,
						Vector3(-0.04, base_y + 0.08, item_z),
						Vector3(0.22, 0.16, 0.26), CAN_METAL)
				else:
					_box(shelf, "SoapBar_%02d" % index,
						Vector3(-0.04, base_y + 0.07, item_z),
						Vector3(0.18, 0.14, 0.22), colour)
	for side: float in [-1.0, 1.0]:
		_box(shelf, "ShelfPost%s" % ("South" if side > 0.0 else "North"),
			Vector3(0.0, 0.72, side * 0.68), Vector3(0.62, 1.44, 0.09), DARK_WOOD)


## Two rice sacks at the quiet north end of the apron. The basket and bottle crate now live
## on the merchandise stand, so this corner keeps only the sacks and does not crowd the shop.
static func _build_rice_sacks(parent: Node3D, x: float, z: float) -> void:
	var corner: Node3D = Node3D.new()
	corner.name = "RiceSacks"
	corner.position = Vector3(x, 0.0, z)
	parent.add_child(corner)
	for index: int in 2:
		var sack: Node3D = Node3D.new()
		sack.name = "RiceSack%02d" % index
		sack.position = Vector3(0.10, 0.0, -0.60 - float(index) * 0.50)
		corner.add_child(sack)
		_box(sack, "SackBody", Vector3(0.0, 0.28, 0.0), Vector3(0.44, 0.56, 0.34), RICE_SACK)
		_box(sack, "SackTie", Vector3(0.0, 0.60, 0.0), Vector3(0.18, 0.10, 0.16), PALE_WOOD)


## A low wooden stool outside the counter: a lived-in neighbourhood detail without clutter.
static func _build_stool(parent: Node3D, body: StaticBody3D, x: float, z: float) -> void:
	var stool: Node3D = Node3D.new()
	stool.name = "StoreStool"
	stool.position = Vector3(x, 0.0, z)
	parent.add_child(stool)
	add_box_collider(body, "StoreStoolCollider",
		Vector3(x, 0.25, z), Vector3(0.52, 0.50, 0.52))
	_box(stool, "StoolSeat", Vector3(0.0, 0.46, 0.0), Vector3(0.52, 0.09, 0.52), PALE_WOOD)
	for sx: float in [-0.18, 0.18]:
		for sz: float in [-0.18, 0.18]:
			_box(stool, "StoolLeg", Vector3(sx, 0.22, sz), Vector3(0.08, 0.44, 0.08), DARK_WOOD)


## Small handwritten-style price board beside the serving window. Generic words, no brands.
static func _build_price_board(parent: Node3D, x: float, z: float) -> void:
	var board: MeshInstance3D = _box(parent, "PriceBoard",
		Vector3(x, 1.48, z + 1.32), Vector3(0.07, 0.58, 0.98), DARK_WOOD)
	board.rotation.y = -PI * 0.5
	var face: MeshInstance3D = _box(parent, "PriceBoardFace",
		Vector3(x - 0.05, 1.48, z + 1.32), Vector3(0.03, 0.50, 0.90), PALE_WOOD)
	face.rotation.y = -PI * 0.5
	var label: Label3D = Label3D.new()
	label.name = "PriceBoardLabel"
	label.text = "SNAX 5\nDRINK 10"
	label.font_size = 30
	label.pixel_size = 0.0028
	label.outline_size = 4
	label.modulate = Color(0.12, 0.08, 0.03)
	label.outline_modulate = Color(0.92, 0.84, 0.64)
	label.rotation.y = -PI * 0.5
	label.position = Vector3(x - 0.10, 1.48, z + 1.32)
	parent.add_child(label)


## One named box collider on the store's existing StaticBody3D. All store fixtures are built
## directly under Store, whose transform is identity, so world and body-local coordinates agree.
static func add_box_collider(
	body: StaticBody3D, node_name: String, centre: Vector3, size: Vector3
) -> void:
	if body == null:
		return
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = node_name
	collider.shape = box
	collider.position = centre
	body.add_child(collider)


static func _box(parent: Node3D, node_name: String, centre: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = centre
	parent.add_child(instance)
	return instance


static func _cylinder(
	parent: Node3D, node_name: String, centre: Vector3, radius: float, height: float, colour: Color
) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = centre
	parent.add_child(instance)
	return instance
