extends "res://scripts/framework.gd"
# Supermarket Shelf Stacker — drag each product from the cart onto its matching shelf!

const CATEGORIES := [
	{"name": "Fruit & Veg", "color": Color("#2a9d8f"), "sign": "FRUIT"}, {"name": "Bakery", "color": Color("#e09f3e"), "sign": "BAKERY"},
	{"name": "Dairy", "color": Color("#4a7fff"), "sign": "DAIRY"}, {"name": "Drinks", "color": Color("#e63946"), "sign": "DRINKS"},
	{"name": "Frozen", "color": Color("#38b6c9"), "sign": "FROZEN"}, {"name": "Pantry", "color": Color("#9b5de5"), "sign": "PANTRY"},
]
const PRODUCTS := [
	[{"name": "Apple", "shape": "apple", "color": Color("#e63946")},
	 {"name": "Banana", "shape": "banana", "color": Color("#ffd60a")}, {"name": "Carrot", "shape": "carrot", "color": Color("#ff7b1c")},
	 {"name": "Broccoli", "shape": "broccoli", "color": Color("#2ee66b")}],
	[{"name": "Bread", "shape": "bread", "color": Color("#e0a458")},
	 {"name": "Croissant", "shape": "croissant", "color": Color("#d98e32")}, {"name": "Donut", "shape": "donut", "color": Color("#f15bb5")},
	 {"name": "Bagel", "shape": "bagel", "color": Color("#c98d4b")}],
	[{"name": "Milk", "shape": "milk", "color": Color("#e8f4ff")},
	 {"name": "Cheese", "shape": "cheese", "color": Color("#ffd60a")}, {"name": "Yogurt", "shape": "yogurt", "color": Color("#ff8ac2")},
	 {"name": "Butter", "color": Color("#ffe27a"), "shape": "butter"}],
	[{"name": "Juice", "shape": "juice", "color": Color("#ff9f2e")},
	 {"name": "Soda", "shape": "soda", "color": Color("#e63946")}, {"name": "Water", "shape": "water", "color": Color("#38e1ff")},
	 {"name": "Coffee", "shape": "coffee", "color": Color("#8a5a2b")}],
	[{"name": "Ice Cream", "shape": "icecream", "color": Color("#ff8ac2")},
	 {"name": "Peas", "shape": "peas", "color": Color("#2ee66b")}, {"name": "Pizza", "shape": "pizza", "color": Color("#ffb703")},
	 {"name": "Popsicle", "shape": "popsicle", "color": Color("#38e1ff")}],
	[{"name": "Pasta", "shape": "pasta", "color": Color("#f4d35e")},
	 {"name": "Soup Can", "shape": "can", "color": Color("#e63946")}, {"name": "Cereal", "shape": "cereal", "color": Color("#ff7b1c")},
	 {"name": "Honey", "shape": "honey", "color": Color("#ffb703")}],
]
const CUSTOMERS := ["Mrs. Patel", "Mr. Garcia", "Chef Rosa", "Grandpa Joe", "Ms. Kim", "The Twins", "Nurse Ana", "Coach Dan"]

var cat_count: int = 4
var queue: Array = [] # {cat, prod}
var order: Array = [] # {cat, need, got}
var orders_done: int = 0
var orders_quota: int = 3
var customer: String = "Mrs. Patel"
var strikes: int = 0
var streak: int = 0
var best_streak: int = 0
var timer: float = 120.0
var timer_total: float = 120.0
var shelf_stock: Array = [] # per cat: array of prod indices placed (for display)
var dragging: bool = false
var drag_pos: Vector2 = Vector2.ZERO
var drag_from: Vector2 = Vector2.ZERO
var fly: Array = [] # {cat, prod, from, to, t}
var wrong_cat: int = -1
var wrong_t: float = 0.0
var celebrate_t: float = 0.0
var placed_total: int = 0

func config() -> Dictionary:
	return {
		"title": "Supermarket Shelf Stacker",
		"tagline": "Drag every product onto its matching shelf!",
		"howto": "Products arrive in the shopping cart at the bottom. DRAG each one onto the shelf it belongs on — apples to Fruit, bread to Bakery, milk to Dairy and so on. You can also tap a shelf to place the front product.\n\nEach customer order lists what they need. Shelving an item they asked for ticks it off; finish the whole list to complete the order. A wrong shelf is a strike — three strikes and the manager sends you home!\n\nFast correct streaks build combo bonuses. Later levels add Frozen and Pantry aisles, bigger orders and a tighter clock.",
		"seed": 9727, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 587.3, 523.3, 587.3, 783.99],
		"palette": {"bg_top": Color("#0f4c5c"), "bg_bottom": Color("#177e70"), "accent": Color("#ffb703"), "accent2": Color("#2ee66b"), "panel": Color("#0d3d4a")},
		"over_demo": "The shelves were a jumble and the customers went elsewhere.",
	}

func game_start() -> void:
	cat_count = mini(6, 3 + level)
	orders_done = 0
	orders_quota = 2 + mini(3, level)
	strikes = 0
	streak = 0
	best_streak = 0
	placed_total = 0
	timer_total = 105.0 + orders_quota * 25.0 - level * 5.0
	timer = timer_total
	shelf_stock.clear()
	for i in CATEGORIES.size():
		shelf_stock.append([])
	queue.clear()
	fly.clear()
	dragging = false
	wrong_cat = -1
	wrong_t = 0.0
	celebrate_t = 0.0
	_new_order()
	for i in 5:
		_refill_queue()
	set_hint("Drag the front product onto its shelf!")

func _new_order() -> void:
	order.clear()
	customer = CUSTOMERS[rng.randi_range(0, CUSTOMERS.size() - 1)]
	var kinds := mini(cat_count, 2 + level)
	var cats: Array = []
	while cats.size() < kinds:
		var c := rng.randi_range(0, cat_count - 1)
		if not cats.has(c):
			cats.append(c)
	for c in cats:
		order.append({"cat": c, "need": rng.randi_range(2, 3 + mini(2, level)), "got": 0})

func _order_remaining() -> int:
	var n := 0
	for o in order:
		n += maxi(0, int(o["need"]) - int(o["got"]))
	return n

func _refill_queue() -> void:
	# Bias the cart toward what the customer still needs, with decoys mixed in.
	while queue.size() < 5:
		var cat: int
		if rng.randf() < 0.72 and _order_remaining() > 0:
			var wanted: Array = []
			for o in order:
				if int(o["got"]) < int(o["need"]):
					wanted.append(int(o["cat"]))
			cat = int(wanted[rng.randi_range(0, wanted.size() - 1)])
		else:
			cat = rng.randi_range(0, cat_count - 1)
		queue.append({"cat": cat, "prod": rng.randi_range(0, 3)})

func _place_on_shelf(cat: int) -> void:
	if queue.is_empty() or cat < 0 or cat >= cat_count:
		return
	var item: Dictionary = queue[0]
	var item_cat := int(item["cat"])
	var from := drag_pos if dragging else _cart_rect().get_center()
	dragging = false
	if cat == item_cat:
		queue.remove_at(0)
		streak += 1
		best_streak = maxi(best_streak, streak)
		placed_total += 1
		var pts := 80 + mini(120, streak * 10)
		var in_order := false
		for o in order:
			if int(o["cat"]) == cat and int(o["got"]) < int(o["need"]):
				o["got"] = int(o["got"]) + 1
				in_order = true
				pts += 60
				break
		add_score(pts)
		play_sfx("pop", 1.0 + mini(0.6, streak * 0.05))
		var stock: Array = shelf_stock[cat]
		stock.append(int(item["prod"]))
		if stock.size() > 8:
			stock.remove_at(0)
		fly.append({"cat": cat, "prod": int(item["prod"]), "from": from,
			"to": _shelf_rect(cat).get_center() + Vector2(0, 26) * S, "t": 0.0})
		floater(_shelf_rect(cat).get_center() + Vector2(0, -52) * S,
			("+" + str(pts) + ("  ✓ order" if in_order else "")) + (("  COMBO x" + str(streak)) if streak >= 4 else ""),
			col("accent2") if in_order else Color.WHITE)
		if _order_remaining() <= 0:
			orders_done += 1
			celebrate_t = 1.4
			var bonus := 300 + int(timer) * 2
			add_score(bonus)
			play_sfx("match", 1.15)
			burst(Vector2(W * 0.5, top_y() + 180.0 * S), col("accent"), 36, 360.0)
			floater(Vector2(W * 0.5, top_y() + 150.0 * S), customer + " is delighted! +" + str(bonus), col("accent"))
			if orders_done >= orders_quota:
				finish_game(true, "All " + str(orders_quota) + " customer orders filled! Best combo x" + str(best_streak) + ", " + str(placed_total) + " products shelved.")
				return
			_new_order()
			set_hint("Order " + str(orders_done + 1) + " of " + str(orders_quota) + ": " + customer + " is waiting!")
		_refill_queue()
	else:
		strikes += 1
		streak = 0
		wrong_cat = cat
		wrong_t = 0.8
		add_shake(8.0)
		play_sfx("hit", 1.1)
		var pname := str(PRODUCTS[item_cat][int(item["prod"])]["name"])
		floater(_shelf_rect(cat).get_center() + Vector2(0, -52) * S,
			"✗ " + pname + " goes to " + str(CATEGORIES[item_cat]["name"]) + "!", Color("#ff8a8a"))
		if strikes >= 3:
			finish_game(false, "Three mis-shelved products! You filled " + str(orders_done) + " orders and shelved " + str(placed_total) + " items.")

func game_button(id: String) -> bool:
	if id.begins_with("shelf_"):
		_place_on_shelf(int(id.trim_prefix("shelf_")))
		return true
	return false

func game_press(pos: Vector2) -> void:
	if queue.is_empty():
		return
	if _cart_rect().grow(26.0 * S).has_point(pos):
		dragging = true
		drag_pos = pos
		drag_from = pos
		play_sfx("click", 1.2)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging:
		drag_pos = pos
func game_release(pos: Vector2) -> void:
	if not dragging:
		return
	for cat in cat_count:
		if _shelf_rect(cat).grow(10.0 * S).has_point(pos):
			drag_pos = pos
			_place_on_shelf(cat)
			return
	dragging = false
	if pos.distance_to(drag_from) > 30.0 * S:
		set_hint("Drop it right onto a shelf!")
func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_1 and k <= KEY_6:
		_place_on_shelf(k - KEY_1)
func game_update(delta: float) -> void:
	timer -= delta
	wrong_t = maxf(0.0, wrong_t - delta)
	celebrate_t = maxf(0.0, celebrate_t - delta)
	var dead: Array = []
	for f in fly:
		f["t"] = float(f["t"]) + delta * 2.6
		if float(f["t"]) >= 1.0:
			dead.append(f)
			burst(Vector2(f["to"]), Color(CATEGORIES[int(f["cat"])]["color"]), 8, 170.0)
	for f in dead:
		fly.erase(f)
	if timer <= 0.0:
		finish_game(false, "Closing time! You filled " + str(orders_done) + " of " + str(orders_quota) + " orders and shelved " + str(placed_total) + " products.")
func setup_demo() -> void:
	score = 1240
	cat_count = 5
	orders_done = 1
	orders_quota = 3
	strikes = 1
	streak = 5
	best_streak = 7
	placed_total = 14
	timer_total = 150.0
	timer = 96.0
	customer = "Chef Rosa"
	order = [{"cat": 0, "need": 3, "got": 2}, {"cat": 2, "need": 3, "got": 1}, {"cat": 4, "need": 2, "got": 0}]
	queue = [{"cat": 0, "prod": 0}, {"cat": 2, "prod": 1}, {"cat": 4, "prod": 0}, {"cat": 1, "prod": 0}, {"cat": 0, "prod": 2}]
	shelf_stock = [[0, 1, 2], [0, 2], [0, 3, 1], [1], [], []]
	dragging = true
	drag_pos = Vector2(W * 0.30, H * 0.62)
	drag_from = _cart_rect().get_center()
	celebrate_t = 0.4
# ---------- layout ----------
func _shelf_area() -> Rect2:
	var y := top_y() + 196.0 * S
	return Rect2(margin(), y, W - 2.0 * margin(), bottom_y() - 330.0 * S - y)
func _shelf_rect(cat: int) -> Rect2:
	var area := _shelf_area()
	var rows := int(ceil(float(cat_count) / 2.0))
	var gap := 14.0 * S
	var w := (area.size.x - gap) / 2.0
	var h := (area.size.y - gap * float(rows - 1)) / float(rows)
	var col_i := cat % 2
	var row_i := cat / 2
	return Rect2(area.position.x + col_i * (w + gap), area.position.y + row_i * (h + gap), w, h)
func _cart_rect() -> Rect2:
	return Rect2(W * 0.5 - 105.0 * S, bottom_y() - 238.0 * S, 210.0 * S, 150.0 * S)
func _btn(id: String, rect: Rect2, color: Color) -> void:
	if state == State.PLAY:
		add_button(id, rect, "", color, Color.WHITE, 24.0)
	else:
		rr(rect, color, 16.0 * S, Color(1, 1, 1, 0.3), 1)
# ---------- drawing ----------
func _draw_product(c: Vector2, s: float, cat: int, prod: int) -> void:
	var p: Dictionary = PRODUCTS[cat][prod]
	var colr: Color = p["color"]
	match str(p["shape"]):
		"apple":
			draw_circle(c + Vector2(0, s * 0.18), s * 0.78, colr)
			draw_circle(c + Vector2(-s * 0.3, -s * 0.12), s * 0.22, Color(1, 1, 1, 0.55))
			draw_line(c + Vector2(0, -s * 0.5), c + Vector2(s * 0.14, -s * 0.92), Color("#6e4525"), s * 0.13)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.1, -s * 0.8), c + Vector2(s * 0.72, -s * 1.0), c + Vector2(s * 0.5, -s * 0.48)]), Color("#2a9d8f"))
		"banana":
			draw_arc(c + Vector2(0, -s * 0.35), s * 0.85, 0.25, PI - 0.25, 22, colr, s * 0.42)
			draw_arc(c + Vector2(0, -s * 0.35), s * 0.85, 0.5, PI - 0.5, 18, Color("#e6b800"), s * 0.14)
			draw_line(c + Vector2(s * 0.8, -s * 0.12), c + Vector2(s * 0.95, -s * 0.42), Color("#6e4525"), s * 0.14)
		"carrot":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.42, -s * 0.3), c + Vector2(s * 0.42, -s * 0.3), c + Vector2(0, s * 1.0)]), colr)
			for i in 3:
				draw_line(c + Vector2(-s * 0.3 + i * s * 0.08, -s * 0.02 + i * s * 0.3),
					c + Vector2(s * 0.05, -s * 0.02 + i * s * 0.3), Color("#c95a10"), s * 0.09)
			for a in [-0.5, 0.0, 0.5]:
				draw_line(c + Vector2(0, -s * 0.3), c + Vector2(sin(a) * s * 0.7, -s * 0.3 - cos(a) * s * 0.65), Color("#2a9d8f"), s * 0.16)
		"broccoli":
			rr(Rect2(c + Vector2(-s * 0.2, s * 0.25), Vector2(s * 0.4, s * 0.7)), Color("#b7e4a8"), s * 0.14)
			for o in [Vector2(-0.5, -0.15), Vector2(0.5, -0.15), Vector2(0, -0.5), Vector2(-0.28, 0.12), Vector2(0.28, 0.12)]:
				draw_circle(c + o * s, s * 0.42, Color("#1e9e57"))
			for o in [Vector2(-0.3, -0.42), Vector2(0.34, -0.3), Vector2(0.02, -0.05)]:
				draw_circle(c + o * s, s * 0.13, Color("#57cc7a"))
		"bread":
			rr(Rect2(c + Vector2(-s * 0.9, -s * 0.42), Vector2(s * 1.8, s * 1.05)), colr, s * 0.42)
			rr(Rect2(c + Vector2(-s * 0.9, s * 0.28), Vector2(s * 1.8, s * 0.35)), colr.darkened(0.18), s * 0.16)
			for i in 3:
				draw_line(c + Vector2(-s * 0.48 + i * s * 0.48, -s * 0.3), c + Vector2(-s * 0.3 + i * s * 0.48, -s * 0.02), Color("#fff0d6"), s * 0.11)
		"croissant":
			draw_arc(c + Vector2(0, s * 0.3), s * 0.78, PI + 0.5, TAU - 0.5, 20, colr, s * 0.52)
			for a in [PI + 0.9, PI * 1.5, TAU - 0.9]:
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.55 + Vector2(0, s * 0.3),
					c + Vector2(cos(a), sin(a)) * s * 1.0 + Vector2(0, s * 0.3), Color("#a8641c"), s * 0.1)
		"donut":
			draw_circle(c, s * 0.88, Color("#e0a458"))
			draw_circle(c, s * 0.72, colr)
			draw_circle(c, s * 0.3, Color("#fff7ea"))
			var spr := RandomNumberGenerator.new()
			spr.seed = 42
			for i in 12:
				var a := spr.randf() * TAU
				var rp := c + Vector2(cos(a), sin(a)) * s * spr.randf_range(0.42, 0.64)
				draw_line(rp, rp + Vector2(cos(a + 1.2), sin(a + 1.2)) * s * 0.16,
					[Color("#38e1ff"), Color("#ffd60a"), Color.WHITE][i % 3], s * 0.09)
		"bagel":
			draw_circle(c, s * 0.86, colr)
			draw_circle(c, s * 0.66, colr.lightened(0.16))
			draw_circle(c, s * 0.3, Color("#8a5a2b"))
			for i in 8:
				var a := i * TAU / 8.0
				draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.55, s * 0.06, Color("#fff0d6"))
		"milk":
			rr(Rect2(c + Vector2(-s * 0.5, -s * 0.35), Vector2(s * 1.0, s * 1.3)), colr, s * 0.1)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.35), c + Vector2(0, -s * 0.85), c + Vector2(s * 0.5, -s * 0.35)]), Color("#4a7fff"))
			rr(Rect2(c + Vector2(-s * 0.5, s * 0.08), Vector2(s * 1.0, s * 0.55)), Color("#4a7fff"), s * 0.06)
			draw_circle(c + Vector2(0, s * 0.35), s * 0.19, Color.WHITE)
			text_center("M", c + Vector2(0, s * 0.35), s * 0.34, Color("#4a7fff"), s * 0.6)
		"cheese":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.95, s * 0.55), c + Vector2(s * 0.95, s * 0.55), c + Vector2(s * 0.95, -s * 0.55)]), colr)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.95, s * 0.55), c + Vector2(s * 0.95, s * 0.55), c + Vector2(s * 0.95, s * 0.28), c + Vector2(-s * 0.55, s * 0.28)]), colr.darkened(0.14))
			for o in [Vector2(0.55, 0.05), Vector2(0.15, 0.38), Vector2(0.75, 0.38)]:
				draw_circle(c + o * s, s * 0.13, Color("#e6a817"))
		"yogurt":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.62, -s * 0.55), c + Vector2(s * 0.62, -s * 0.55), c + Vector2(s * 0.46, s * 0.85), c + Vector2(-s * 0.46, s * 0.85)]), Color.WHITE)
			rr(Rect2(c + Vector2(-s * 0.68, -s * 0.78), Vector2(s * 1.36, s * 0.3)), colr, s * 0.12)
			draw_circle(c + Vector2(0, s * 0.18), s * 0.34, colr)
			draw_circle(c + Vector2(-s * 0.12, s * 0.05), s * 0.11, Color(1, 1, 1, 0.8))
		"butter":
			rr(Rect2(c + Vector2(-s * 0.95, s * 0.32), Vector2(s * 1.9, s * 0.3)), Color("#c9d4dd"), s * 0.12)
			rr(Rect2(c + Vector2(-s * 0.78, -s * 0.38), Vector2(s * 1.56, s * 0.72)), colr, s * 0.16)
			rr(Rect2(c + Vector2(-s * 0.78, -s * 0.38), Vector2(s * 1.56, s * 0.26)), colr.lightened(0.3), s * 0.12)
		"juice":
			rr(Rect2(c + Vector2(-s * 0.5, -s * 0.55), Vector2(s * 1.0, s * 1.5)), colr, s * 0.1)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.55), c + Vector2(s * 0.5, -s * 0.55), c + Vector2(0, -s * 0.92)]), colr.darkened(0.12))
			draw_circle(c + Vector2(0, s * 0.22), s * 0.36, Color("#ff7b1c"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.1), c + Vector2(s * 0.4, -s * 0.3), c + Vector2(s * 0.22, s * 0.02)]), Color("#2a9d8f"))
		"soda":
			rr(Rect2(c + Vector2(-s * 0.48, -s * 0.85), Vector2(s * 0.96, s * 1.75)), colr, s * 0.18)
			rr(Rect2(c + Vector2(-s * 0.48, -s * 0.85), Vector2(s * 0.96, s * 0.24)), Color("#c9d4dd"), s * 0.1)
			draw_arc(c + Vector2(0, s * 0.12), s * 0.4, 0.4, PI - 0.4, 14, Color.WHITE, s * 0.16)
			for o in [Vector2(-0.22, 0.5), Vector2(0.18, 0.62), Vector2(0.0, 0.36)]:
				draw_circle(c + o * s, s * 0.08, Color(1, 1, 1, 0.8))
		"water":
			rr(Rect2(c + Vector2(-s * 0.42, -s * 0.45), Vector2(s * 0.84, s * 1.4)), Color(0.62, 0.9, 1.0, 0.75), s * 0.2)
			rr(Rect2(c + Vector2(-s * 0.2, -s * 0.92), Vector2(s * 0.4, s * 0.34)), Color("#38b6c9"), s * 0.08)
			rr(Rect2(c + Vector2(-s * 0.42, s * 0.02), Vector2(s * 0.84, s * 0.5)), Color("#38b6c9"), s * 0.06)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, s * 0.08), c + Vector2(s * 0.16, s * 0.32), c + Vector2(-s * 0.16, s * 0.32)]), Color.WHITE)
			draw_circle(c + Vector2(0, s * 0.34), s * 0.15, Color.WHITE)
		"coffee":
			rr(Rect2(c + Vector2(-s * 0.58, -s * 0.75), Vector2(s * 1.16, s * 1.65)), colr, s * 0.14)
			rr(Rect2(c + Vector2(-s * 0.58, -s * 0.75), Vector2(s * 1.16, s * 0.3)), colr.darkened(0.25), s * 0.12)
			draw_circle(c + Vector2(0, s * 0.22), s * 0.36, Color("#e8d5b5"))
			draw_arc(c + Vector2(0, s * 0.22), s * 0.22, -1.1, 1.1, 12, Color("#6e4525"), s * 0.09)
		"icecream":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.52, s * 0.05), c + Vector2(s * 0.52, s * 0.05), c + Vector2(0, s * 1.0)]), Color("#e0a458"))
			for i in 3:
				draw_line(c + Vector2(-s * 0.4 + i * s * 0.14, s * 0.2 + i * s * 0.2),
					c + Vector2(s * 0.4 - i * s * 0.14, s * 0.2 + i * s * 0.2), Color("#b97a1e"), s * 0.07)
			draw_circle(c + Vector2(0, -s * 0.35), s * 0.62, colr)
			draw_circle(c + Vector2(-s * 0.22, -s * 0.55), s * 0.18, Color(1, 1, 1, 0.7))
			draw_circle(c + Vector2(s * 0.18, -s * 0.95), s * 0.16, Color("#e63946"))
		"peas":
			rr(Rect2(c + Vector2(-s * 0.62, -s * 0.85), Vector2(s * 1.24, s * 1.75)), Color("#bfe6f7"), s * 0.16, Color(1, 1, 1, 0.7), 2)
			rr(Rect2(c + Vector2(-s * 0.62, -s * 0.85), Vector2(s * 1.24, s * 0.34)), Color("#2a9d8f"), s * 0.14)
			var pr := RandomNumberGenerator.new()
			pr.seed = 7
			for i in 14:
				draw_circle(c + Vector2(pr.randf_range(-0.42, 0.42), pr.randf_range(-0.3, 0.68)) * s, s * 0.15, colr)
		"pizza":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.85, -s * 0.55), c + Vector2(s * 0.85, -s * 0.55), c + Vector2(0, s * 0.95)]), colr)
			draw_arc(c + Vector2(0, -s * 1.35), s * 0.95, PI * 0.32, PI * 0.68, 16, Color("#e0a458"), s * 0.3)
			for o in [Vector2(-0.4, -0.25), Vector2(0.38, -0.28), Vector2(0.0, 0.22)]:
				draw_circle(c + o * s, s * 0.17, Color("#c1123b"))
		"popsicle":
			rr(Rect2(c + Vector2(-s * 0.45, -s * 0.95), Vector2(s * 0.9, s * 1.45)), colr, s * 0.42)
			rr(Rect2(c + Vector2(-s * 0.45, -s * 0.95), Vector2(s * 0.9, s * 0.55)), Color("#f15bb5"), s * 0.4)
			rr(Rect2(c + Vector2(-s * 0.13, s * 0.42), Vector2(s * 0.26, s * 0.6)), Color("#e8d5b5"), s * 0.1)
		"pasta":
			rr(Rect2(c + Vector2(-s * 0.55, -s * 0.9), Vector2(s * 1.1, s * 1.85)), Color(0.85, 0.94, 1.0, 0.55), s * 0.12, Color(1, 1, 1, 0.7), 2)
			for i in 6:
				var lx := c.x + (float(i) - 2.5) * s * 0.17
				draw_line(Vector2(lx, c.y - s * 0.72), Vector2(lx + sin(float(i) * 2.0) * s * 0.06, c.y + s * 0.78), colr, s * 0.11)
			rr(Rect2(c + Vector2(-s * 0.55, -s * 0.18), Vector2(s * 1.1, s * 0.42)), Color("#c1123b"), s * 0.06)
		"can":
			rr(Rect2(c + Vector2(-s * 0.52, -s * 0.8), Vector2(s * 1.04, s * 1.65)), colr, s * 0.14)
			rr(Rect2(c + Vector2(-s * 0.52, -s * 0.8), Vector2(s * 1.04, s * 0.22)), Color("#c9d4dd"), s * 0.1)
			rr(Rect2(c + Vector2(-s * 0.52, -s * 0.28), Vector2(s * 1.04, s * 0.72)), Color("#fff3d6"), s * 0.05)
			draw_circle(c + Vector2(0, s * 0.08), s * 0.24, Color("#ff7b1c"))
		"cereal":
			rr(Rect2(c + Vector2(-s * 0.68, -s * 0.9), Vector2(s * 1.36, s * 1.85)), colr, s * 0.1)
			draw_circle(c + Vector2(0, s * 0.28), s * 0.48, Color.WHITE)
			draw_circle(c + Vector2(0, s * 0.28), s * 0.38, Color("#f4d35e"))
			for o in [Vector2(-0.18, 0.16), Vector2(0.16, 0.3), Vector2(-0.05, 0.44)]:
				draw_arc(c + o * s, s * 0.1, 0, TAU, 12, Color("#e0a458"), s * 0.07)
			rr(Rect2(c + Vector2(-s * 0.5, -s * 0.72), Vector2(s * 1.0, s * 0.3)), Color("#c1123b"), s * 0.1)
		"honey":
			rr(Rect2(c + Vector2(-s * 0.55, -s * 0.5), Vector2(s * 1.1, s * 1.35)), colr, s * 0.24)
			rr(Rect2(c + Vector2(-s * 0.42, -s * 0.82), Vector2(s * 0.84, s * 0.36)), Color("#8a5a2b"), s * 0.12)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.05), c + Vector2(s * 0.24, s * 0.32), c + Vector2(-s * 0.24, s * 0.32)]), Color("#fff3d6"))
			draw_circle(c + Vector2(0, s * 0.36), s * 0.23, Color("#fff3d6"))
			rr(Rect2(c + Vector2(-s * 0.34, -s * 0.42), Vector2(s * 0.2, s * 0.9)), Color(1, 1, 1, 0.45), s * 0.09)
func draw_emblem(c: Vector2, r: float) -> void:
	# store awning + shelves
	for i in 6:
		var ax := c.x - r * 1.05 + i * r * 0.35
		var acol := Color("#e63946") if i % 2 == 0 else Color.WHITE
		draw_colored_polygon(PackedVector2Array([Vector2(ax, c.y - r * 0.95), Vector2(ax + r * 0.35, c.y - r * 0.95),
			Vector2(ax + r * 0.3, c.y - r * 0.55), Vector2(ax + r * 0.05, c.y - r * 0.55)]), acol)
		draw_circle(Vector2(ax + r * 0.175, c.y - r * 0.55), r * 0.09, acol)
	rr(Rect2(c + Vector2(-r * 0.95, -r * 0.42), Vector2(r * 1.9, r * 1.42)), Color("#fff7ea"), r * 0.08, Color(1, 1, 1, 0.6), 2)
	for row in 2:
		var sy := c.y + r * (0.12 + row * 0.52)
		rr(Rect2(c.x - r * 0.88, sy, r * 1.76, r * 0.09), Color("#8a5a2b"), r * 0.04)
		for i in 4:
			_draw_product(Vector2(c.x + (float(i) - 1.5) * r * 0.44, sy - r * 0.22), r * 0.19, (row * 2 + i) % 4, i % 4)
	# cart
	var cart := c + Vector2(r * 0.55, r * 0.86)
	draw_colored_polygon(PackedVector2Array([cart + Vector2(-r * 0.42, -r * 0.3), cart + Vector2(r * 0.42, -r * 0.3),
		cart + Vector2(r * 0.32, r * 0.18), cart + Vector2(-r * 0.32, r * 0.18)]), Color("#aebfd0"))
	for i in 4:
		draw_line(cart + Vector2(-r * 0.36 + i * r * 0.24, -r * 0.28), cart + Vector2(-r * 0.28 + i * r * 0.19, r * 0.16), Color("#7d8fa3"), r * 0.035)
	for wx in [-0.26, 0.26]:
		draw_circle(cart + Vector2(wx * r, r * 0.3), r * 0.09, Color("#334155"))
	_draw_product(cart + Vector2(-r * 0.14, -r * 0.44), r * 0.2, 0, 0)
	_draw_product(cart + Vector2(r * 0.2, -r * 0.42), r * 0.2, 1, 0)
func game_draw() -> void:
	hud("SCORE  " + str(score), "ORDERS " + str(orders_done) + "/" + str(orders_quota))
	# order ticket
	var ticket := Rect2(margin(), top_y() + 66.0 * S, W - 2.0 * margin(), 118.0 * S)
	rr(ticket, Color("#fff7ea"), 16.0 * S, Color("#e0cfa8"), 2)
	for i in 12:
		draw_circle(ticket.position + Vector2(24.0 * S + i * (ticket.size.x - 48.0 * S) / 11.0, 0), 7.0 * S, col("bg_top"))
	text_left("🧾 " + customer + "'s order", ticket.position + Vector2(20, 30) * S, 27.0 * S, Color("#5d3a17"))
	# strikes + timer on ticket right
	for i in 3:
		var sc := ticket.position + Vector2(ticket.size.x - 34.0 * S - i * 40.0 * S, 30.0 * S)
		draw_circle(sc, 15.0 * S, Color("#ff4757") if i < strikes else Color(0, 0, 0, 0.14))
		text_center("✗", sc, 22.0 * S, Color.WHITE, 36.0 * S)
	var ox := ticket.position.x + 20.0 * S
	for o in order:
		var cat := int(o["cat"])
		var done := int(o["got"]) >= int(o["need"])
		var chip_w := 168.0 * S
		rr(Rect2(ox, ticket.position.y + 52.0 * S, chip_w, 52.0 * S),
			Color("#b8f0d8") if done else Color(CATEGORIES[cat]["color"], 0.22), 14.0 * S,
			Color(CATEGORIES[cat]["color"]), 2)
		_draw_product(Vector2(ox + 30.0 * S, ticket.position.y + 78.0 * S), 17.0 * S, cat, 0)
		text_left(str(CATEGORIES[cat]["name"]).split(" ")[0] + "  " + str(o["got"]) + "/" + str(o["need"]) + (" ✓" if done else ""),
			Vector2(ox + 56.0 * S, ticket.position.y + 78.0 * S), 23.0 * S, Color("#334155"))
		ox += chip_w + 12.0 * S
	# timer bar
	var tb := Rect2(margin(), top_y() + 190.0 * S - 2.0 * S, W - 2.0 * margin(), 0.0)
	var frac := clampf(timer / maxf(timer_total, 1.0), 0.0, 1.0)
	chip(Rect2(W - margin() - 150.0 * S, ticket.position.y + 52.0 * S, 150.0 * S, 52.0 * S),
		"⏱ " + str(int(ceil(timer))) + "s", 26.0)
	# shelves
	for cat in cat_count:
		var rect := _shelf_rect(cat)
		var cat_col: Color = CATEGORIES[cat]["color"]
		var bg := Color("#fff7ea")
		if cat == wrong_cat and wrong_t > 0.0:
			bg = bg.lerp(Color("#ff8a8a"), wrong_t)
		var is_target := dragging and not queue.is_empty() and int(queue[0]["cat"]) == cat
		_btn("shelf_" + str(cat), rect, bg)
		if is_target:
			rr(rect.grow(3.0 * S), Color(0, 0, 0, 0), 18.0 * S, Color("#2ee66b"), 4)
		# sign
		rr(Rect2(rect.position + Vector2(8, 8) * S, Vector2(rect.size.x - 16.0 * S, 42.0 * S)), cat_col, 12.0 * S)
		text_center(str(cat + 1) + "  " + str(CATEGORIES[cat]["sign"]), rect.position + Vector2(rect.size.x * 0.5, 29.0 * S),
			26.0 * S, Color.WHITE, rect.size.x - 20.0 * S)
		# shelf planks + stock
		var stock: Array = shelf_stock[cat]
		for row in 2:
			var sy := rect.position.y + rect.size.y - 16.0 * S - float(1 - row) * (rect.size.y * 0.34)
			rr(Rect2(rect.position.x + 10.0 * S, sy, rect.size.x - 20.0 * S, 9.0 * S), Color("#b08968"), 4.0 * S)
			for i in 4:
				var idx := row * 4 + i
				var px := rect.position.x + rect.size.x * (0.16 + i * 0.225)
				if idx < stock.size():
					_draw_product(Vector2(px, sy - 26.0 * S), 21.0 * S, cat, int(stock[idx]))
				else:
					draw_arc(Vector2(px, sy - 26.0 * S), 19.0 * S, 0, TAU, 20, Color(0, 0, 0, 0.13), 3.0 * S)
		# example hint icons row under sign
		for i in 4:
			_draw_product(rect.position + Vector2(rect.size.x * (0.16 + i * 0.225), 76.0 * S), 15.0 * S, cat, i)
	# flying products
	for f in fly:
		var t := float(f["t"])
		var pos := Vector2(f["from"]).lerp(Vector2(f["to"]), t)
		pos.y -= sin(t * PI) * 90.0 * S
		_draw_product(pos, 30.0 * S * (1.0 - t * 0.35), int(f["cat"]), int(f["prod"]))
	# cart with queue
	var cart := _cart_rect()
	text_center("🛒 CART — drag the front product!", Vector2(W * 0.5, cart.position.y - 22.0 * S),
		25.0 * S, Color.WHITE, W - 60.0 * S)
	if streak >= 3:
		chip(Rect2(margin(), cart.position.y + 8.0 * S, 190.0 * S, 48.0 * S), "COMBO x" + str(streak), 25.0)
	chip(Rect2(W - margin() - 190.0 * S, cart.position.y + 8.0 * S, 190.0 * S, 48.0 * S),
		"SHELVED " + str(placed_total), 25.0)
	# queue previews behind cart
	for i in range(mini(4, queue.size() - 1), 0, -1):
		var q: Dictionary = queue[i]
		var px := cart.get_center().x + float(i) * 86.0 * S
		var py := cart.position.y + 34.0 * S - float(i) * 6.0 * S
		draw_circle(Vector2(px, py), 36.0 * S, Color(1, 1, 1, 0.88))
		_draw_product(Vector2(px, py), 24.0 * S, int(q["cat"]), int(q["prod"]))
	# cart body
	draw_colored_polygon(PackedVector2Array([
		cart.position + Vector2(6, 52) * S, cart.position + Vector2(cart.size.x - 6.0 * S, 52.0 * S),
		cart.position + Vector2(cart.size.x - 34.0 * S, cart.size.y - 34.0 * S),
		cart.position + Vector2(34, cart.size.y - 34.0 * S)]), Color("#aebfd0"))
	for i in 6:
		var gx := cart.position.x + 26.0 * S + i * (cart.size.x - 52.0 * S) / 5.0
		draw_line(Vector2(gx, cart.position.y + 56.0 * S),
			Vector2(cart.get_center().x + (gx - cart.get_center().x) * 0.78, cart.position.y + cart.size.y - 38.0 * S),
			Color("#7d8fa3"), 4.0 * S)
	for i in 3:
		var gy := cart.position.y + 78.0 * S + i * 26.0 * S
		draw_line(Vector2(cart.position.x + 18.0 * S + i * 8.0 * S, gy),
			Vector2(cart.position.x + cart.size.x - 18.0 * S - i * 8.0 * S, gy), Color("#7d8fa3"), 4.0 * S)
	rr(Rect2(cart.position + Vector2(0, 44) * S, Vector2(cart.size.x, 14.0 * S)), Color("#e63946"), 7.0 * S)
	draw_line(cart.position + Vector2(-38, 30) * S, cart.position + Vector2(4, 50) * S, Color("#7d8fa3"), 8.0 * S)
	rr(Rect2(cart.position + Vector2(-58, 20) * S, Vector2(34, 16) * S), Color("#334155"), 8.0 * S)
	for wx in [0.28, 0.72]:
		var wc := Vector2(cart.position.x + cart.size.x * wx, cart.position.y + cart.size.y - 16.0 * S)
		draw_circle(wc, 17.0 * S, Color("#334155"))
		draw_circle(wc, 7.0 * S, Color("#aebfd0"))
	# front product (in cart or being dragged)
	if not queue.is_empty():
		var front: Dictionary = queue[0]
		var fp := drag_pos if dragging else cart.get_center() + Vector2(0, -6.0 * S + sin(time * 3.0) * 4.0 * S)
		draw_circle(fp, 52.0 * S, Color.WHITE)
		draw_arc(fp, 52.0 * S, 0, TAU, 32, Color(CATEGORIES[int(front["cat"])]["color"]), 5.0 * S)
		_draw_product(fp + Vector2(0, -6) * S, 34.0 * S, int(front["cat"]), int(front["prod"]))
		text_center(str(PRODUCTS[int(front["cat"])][int(front["prod"])]["name"]),
			fp + Vector2(0, 68) * S, 26.0 * S, Color.WHITE, 240.0 * S)
	if celebrate_t > 0.0:
		for i in 5:
			var a := time * 2.0 + i * TAU / 5.0
			draw_circle(Vector2(W * 0.5 + cos(a) * 130.0 * S, top_y() + 150.0 * S + sin(a) * 34.0 * S),
				9.0 * S, Color(col("accent"), celebrate_t))
