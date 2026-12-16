extends "res://scripts/framework.gd"
# Alchemist Lab Merge — drag elements onto each other to discover compounds.
# Pair-recipe discovery merge: Fire+Water=Steam, Steam+Air=Cloud, and so on.

const ITEMS := [
	{"name": "Fire", "color": Color("#ff5722"), "tier": 0},
	{"name": "Water", "color": Color("#29b6f6"), "tier": 0},
	{"name": "Earth", "color": Color("#a9743f"), "tier": 0},
	{"name": "Air", "color": Color("#bfefff"), "tier": 0},
	{"name": "Steam", "color": Color("#cfd8dc"), "tier": 1},
	{"name": "Lava", "color": Color("#ff3d00"), "tier": 1},
	{"name": "Smoke", "color": Color("#78909c"), "tier": 1},
	{"name": "Mud", "color": Color("#6d4c41"), "tier": 1},
	{"name": "Rain", "color": Color("#42a5f5"), "tier": 1},
	{"name": "Dust", "color": Color("#d7b98a"), "tier": 1},
	{"name": "Cloud", "color": Color("#eceff1"), "tier": 2},
	{"name": "Stone", "color": Color("#90a4ae"), "tier": 2},
	{"name": "Brick", "color": Color("#c65d3d"), "tier": 2},
	{"name": "Plant", "color": Color("#43a047"), "tier": 2},
	{"name": "Sand", "color": Color("#f2d492"), "tier": 2},
	{"name": "Glass", "color": Color("#aee6ff"), "tier": 3},
	{"name": "Metal", "color": Color("#b0bec5"), "tier": 3},
	{"name": "Storm", "color": Color("#5e35b1"), "tier": 3},
]
# key "low_high" item ids -> result id
const RECIPES := {
	"0_1": 4, "0_2": 5, "0_3": 6, "1_2": 7, "1_3": 8, "2_3": 9,
	"3_4": 10, "1_5": 11, "0_7": 12, "2_8": 13, "3_11": 14,
	"0_14": 15, "0_11": 16, "0_10": 17,
}
const COLS := 4
const ROWS := 4
const CUSTOMERS := ["Pip", "Mara", "Old Fen", "Zoe", "Bram", "Ivy", "Nox", "Sana"]

var bench: Array = [] # COLS*ROWS item ids, -1 empty
var discovered: Array = [] # bool per item
var energy: int = 30
var energy_max: int = 30
var order_item: int = 4
var next_order_item: int = 5
var customer: String = "Pip"
var orders_done: int = 0
var orders_quota: int = 3
var discoveries_made: int = 0
var drag_cell: int = -1
var drag_pos: Vector2 = Vector2.ZERO
var press_cell: int = -1
var press_pos: Vector2 = Vector2.ZERO
var pop_t: float = 0.0
var pop_cell: int = -1
var fizzle_cell: int = -1
var fizzle_t: float = 0.0
var book_open: bool = false

func config() -> Dictionary:
	return {
		"title": "Alchemist Lab Merge",
		"tagline": "Combine elements, discover compounds, fill orders!",
		"howto": "Drag an element token onto another token on the lab bench. The right pair transmutes into something new: Fire + Water makes Steam, Steam + Air makes a Cloud, and many more discoveries wait in the recipe book.\n\nTap the four element jars to spawn fresh Fire, Water, Earth and Air. Spawning and merging cost energy. Customers order specific compounds — tap a matching token on the bench to deliver it.\n\nDrag unwanted tokens into the discard bin to free bench space. Fill the order quota before your energy runs out. Higher levels order rarer compounds!",
		"seed": 9121, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 783.99, 659.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#1a1033"), "bg_bottom": Color("#3b1d5a"), "accent": Color("#ff8a3d"), "accent2": Color("#00e5c7"), "panel": Color("#241245")},
		"over_demo": "The lab went dark with orders still unfilled.",
	}

func _bench_rect() -> Rect2:
	var w := W - 2.0 * margin()
	var cell := w / float(COLS)
	return Rect2(margin(), top_y() + 300.0 * S, w, cell * float(ROWS))

func _cell_rect(idx: int) -> Rect2:
	var b := _bench_rect()
	var cell := b.size.x / float(COLS)
	return Rect2(b.position + Vector2(float(idx % COLS), float(idx / COLS)) * cell, Vector2(cell, cell))

func _cell_at(pos: Vector2) -> int:
	var b := _bench_rect()
	if not b.has_point(pos):
		return -1
	var cell := b.size.x / float(COLS)
	var cx := int((pos.x - b.position.x) / cell)
	var cy := int((pos.y - b.position.y) / cell)
	if cx < 0 or cx >= COLS or cy < 0 or cy >= ROWS:
		return -1
	return cy * COLS + cx

func _bin_rect() -> Rect2:
	return Rect2(W - margin() - 118.0 * S, top_y() + 202.0 * S, 118.0 * S, 58.0 * S)

func _recipe_result(a: int, b: int) -> int:
	var key := str(mini(a, b)) + "_" + str(maxi(a, b))
	return int(RECIPES.get(key, -1))

func _random_order() -> int:
	# Level 1: tier-1 compounds. Later levels reach into tier 2 and 3.
	var pool: Array = [4, 5, 6, 7, 8, 9]
	if level >= 2:
		pool += [10, 11, 12, 13, 14]
	if level >= 4:
		pool += [15, 16, 17, 15, 16]
	return int(pool[rng.randi_range(0, pool.size() - 1)])

func game_start() -> void:
	bench.clear()
	for i in COLS * ROWS:
		bench.append(-1)
	discovered.clear()
	for i in ITEMS.size():
		discovered.append(i < 4)
	orders_done = 0
	orders_quota = 2 + level
	energy_max = 16 + orders_quota * 7
	energy = energy_max
	discoveries_made = 0
	drag_cell = -1
	press_cell = -1
	book_open = false
	# starter tokens scattered on the bench
	var starters := [0, 1, 2, 3, 0, 1]
	var spots := [0, 1, 2, 3, 5, 6]
	for i in starters.size():
		bench[spots[i]] = starters[i]
	order_item = _random_order()
	next_order_item = _random_order()
	customer = CUSTOMERS[rng.randi_range(0, CUSTOMERS.size() - 1)]
	set_hint("Drag Fire onto Water — see what happens!")

func _empty_cell() -> int:
	var empties: Array = []
	for i in bench.size():
		if int(bench[i]) < 0:
			empties.append(i)
	if empties.is_empty():
		return -1
	return int(empties[rng.randi_range(0, empties.size() - 1)])

func _spend_energy() -> bool:
	if energy <= 0:
		set_hint("Out of energy! Deliver a finished compound.")
		play_sfx("hit", 0.8)
		return false
	energy -= 1
	return true

func _check_stranded() -> void:
	if state != State.PLAY or energy > 0:
		return
	for v in bench:
		if int(v) == order_item:
			return # can still deliver for free
	finish_game(false, "Out of energy with " + str(orders_done) + " of " + str(orders_quota) + " orders filled and " + str(discoveries_made) + " discoveries made.")

func _spawn_element(item: int) -> void:
	var cell := _empty_cell()
	if cell < 0:
		set_hint("Bench is full! Merge or discard something.")
		play_sfx("hit", 0.8)
		return
	if not _spend_energy():
		return
	bench[cell] = item
	pop_cell = cell
	pop_t = 0.35
	play_sfx("pop", 0.9 + item * 0.12)
	burst(_cell_rect(cell).get_center(), ITEMS[item]["color"], 8, 160.0)
	_check_stranded()

func _deliver(cell: int) -> void:
	var item := int(bench[cell])
	if item != order_item:
		set_hint(str(ITEMS[item]["name"]) + " — " + customer + " wants " + str(ITEMS[order_item]["name"]) + ".")
		play_sfx("click", 0.9)
		return
	bench[cell] = -1
	orders_done += 1
	var tier := int(ITEMS[item]["tier"])
	var pts := 150 + tier * 120 + energy * 2
	add_score(pts)
	play_sfx("coin", 1.1)
	var c := _cell_rect(cell).get_center()
	burst(c, col("accent2"), 26, 300.0)
	floater(c + Vector2(0, -70) * S, "Delivered! +" + str(pts), col("accent2"))
	if orders_done >= orders_quota:
		finish_game(true, "All " + str(orders_quota) + " orders filled! " + str(discoveries_made) + " new compounds discovered, " + str(energy) + " energy to spare.")
		return
	order_item = next_order_item
	next_order_item = _random_order()
	customer = CUSTOMERS[rng.randi_range(0, CUSTOMERS.size() - 1)]
	energy = mini(energy_max, energy + 4) # happy customer tops up the lab
	set_hint(customer + " orders: " + str(ITEMS[order_item]["name"]) + "  (+4 energy)")

func _try_merge(from_cell: int, to_cell: int) -> void:
	var a := int(bench[from_cell])
	var b := int(bench[to_cell])
	var result := _recipe_result(a, b)
	if result < 0:
		# no reaction: swap places, free
		bench[from_cell] = b
		bench[to_cell] = a
		fizzle_cell = to_cell
		fizzle_t = 0.5
		play_sfx("splash", 1.3)
		set_hint(str(ITEMS[a]["name"]) + " + " + str(ITEMS[b]["name"]) + " — no reaction.")
		return
	if not _spend_energy():
		return
	bench[from_cell] = -1
	bench[to_cell] = result
	pop_cell = to_cell
	pop_t = 0.45
	var c := _cell_rect(to_cell).get_center()
	var tier := int(ITEMS[result]["tier"])
	var pts := 40 + tier * 45
	add_score(pts)
	play_sfx("match", 0.95 + tier * 0.18)
	burst(c, ITEMS[result]["color"], 24, 320.0)
	if not bool(discovered[result]):
		discovered[result] = true
		discoveries_made += 1
		add_score(120)
		floater(c + Vector2(0, -84) * S, "NEW: " + str(ITEMS[result]["name"]) + "! +120", Color("#ffe27a"))
		set_hint("Discovered " + str(ITEMS[result]["name"]) + ": " + str(ITEMS[a]["name"]) + " + " + str(ITEMS[b]["name"]))
	else:
		floater(c + Vector2(0, -74) * S, str(ITEMS[result]["name"]) + " +" + str(pts), Color.WHITE)
	_check_stranded()

func game_press(pos: Vector2) -> void:
	press_pos = pos
	press_cell = _cell_at(pos)
	if press_cell >= 0 and int(bench[press_cell]) >= 0:
		drag_cell = press_cell
		drag_pos = pos
		play_sfx("click", 1.2)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if drag_cell >= 0:
		drag_pos = pos

func game_release(pos: Vector2) -> void:
	if drag_cell < 0:
		press_cell = -1
		return
	var from_cell := drag_cell
	drag_cell = -1
	var moved := pos.distance_to(press_pos) > 26.0 * S
	if not moved:
		_deliver(from_cell) # simple tap: deliver or inspect
		press_cell = -1
		return
	if _bin_rect().has_point(pos):
		var item := int(bench[from_cell])
		bench[from_cell] = -1
		play_sfx("splash", 0.9)
		burst(_bin_rect().get_center(), Color(0.7, 0.7, 0.75), 12, 200.0)
		floater(_bin_rect().get_center() + Vector2(0, -56) * S, "Discarded " + str(ITEMS[item]["name"]), Color(1, 1, 1, 0.8))
		press_cell = -1
		return
	var to_cell := _cell_at(pos)
	if to_cell < 0 or to_cell == from_cell:
		press_cell = -1
		return
	if int(bench[to_cell]) < 0:
		bench[to_cell] = bench[from_cell]
		bench[from_cell] = -1
		play_sfx("pop", 0.8)
	else:
		_try_merge(from_cell, to_cell)
	press_cell = -1

func game_button(id: String) -> bool:
	if id.begins_with("spawn_"):
		_spawn_element(int(id.trim_prefix("spawn_")))
		return true
	if id == "book":
		book_open = not book_open
		play_sfx("click")
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_1: _spawn_element(0)
		KEY_2: _spawn_element(1)
		KEY_3: _spawn_element(2)
		KEY_4: _spawn_element(3)
		KEY_B: book_open = not book_open

func game_update(delta: float) -> void:
	pop_t = maxf(0.0, pop_t - delta)
	fizzle_t = maxf(0.0, fizzle_t - delta)

func setup_demo() -> void:
	score = 1240
	orders_done = 1
	orders_quota = 3
	energy_max = 37
	energy = 24
	discoveries_made = 5
	for i in [4, 5, 7, 10, 11]:
		discovered[i] = true
	bench = [0, 1, 4, -1, 2, 5, 3, 7, 1, -1, 10, 0, 11, 3, -1, 2]
	order_item = 10
	next_order_item = 12
	customer = "Mara"
	pop_cell = 10
	pop_t = 0.3

func _draw_item(c: Vector2, r: float, item: int) -> void:
	var colr: Color = ITEMS[item]["color"]
	# glass flask token
	draw_circle(c, r, Color(colr, 0.28))
	draw_arc(c, r, 0, TAU, 36, Color(1, 1, 1, 0.75), 3.0 * S)
	draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.20, Color(1, 1, 1, 0.55))
	var s := r * 0.62
	match item:
		0, 5: # flame / lava
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s), c + Vector2(s * 0.62, s * 0.25), c + Vector2(s * 0.34, s * 0.85),
				c + Vector2(-s * 0.34, s * 0.85), c + Vector2(-s * 0.62, s * 0.25)]), colr)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s * 0.25), c + Vector2(s * 0.32, s * 0.4), c + Vector2(0, s * 0.8),
				c + Vector2(-s * 0.32, s * 0.4)]), Color("#ffd60a"))
		1, 8: # drop / rain
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s), c + Vector2(s * 0.66, s * 0.35), c + Vector2(s * 0.4, s * 0.85),
				c + Vector2(-s * 0.4, s * 0.85), c + Vector2(-s * 0.66, s * 0.35)]), colr)
			draw_circle(c + Vector2(-s * 0.2, s * 0.3), s * 0.16, Color(1, 1, 1, 0.8))
			if item == 8:
				for dx in [-0.55, 0.0, 0.55]:
					draw_line(c + Vector2(dx * s, -s * 0.95), c + Vector2(dx * s - s * 0.18, -s * 0.55), Color("#bfefff"), 4.0 * S)
		2, 11: # mountain / stone
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.95, s * 0.8), c + Vector2(-s * 0.25, -s * 0.55),
				c + Vector2(s * 0.15, -s * 0.1), c + Vector2(s * 0.5, -s * 0.8), c + Vector2(s * 0.95, s * 0.8)]), colr)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.28, -s * 0.48), c + Vector2(s * 0.5, -s * 0.8), c + Vector2(s * 0.72, -s * 0.48),
				c + Vector2(s * 0.5, -s * 0.32)]), Color.WHITE)
		3, 6: # swirl / smoke
			for i in 3:
				var yy := c.y + (float(i) - 1.0) * s * 0.52
				draw_arc(Vector2(c.x, yy), s * (0.72 - i * 0.16), PI * 0.9, PI * 2.15, 20, colr, 6.0 * S)
			draw_circle(c + Vector2(s * 0.55, -s * 0.55), s * 0.16, colr)
		4, 10: # steam / cloud
			for o in [Vector2(-0.45, 0.25), Vector2(0.0, -0.15), Vector2(0.45, 0.25), Vector2(0.0, 0.35)]:
				draw_circle(c + o * s, s * 0.48, colr)
			rr(Rect2(c + Vector2(-s * 0.75, s * 0.18), Vector2(s * 1.5, s * 0.5)), colr, s * 0.24)
			if item == 4:
				for dx in [-0.4, 0.35]:
					draw_arc(c + Vector2(dx * s, -s * 0.85), s * 0.22, PI, TAU * 1.4, 14, Color(1, 1, 1, 0.8), 4.0 * S)
		7: # mud puddle
			draw_circle(c + Vector2(0, s * 0.3), s * 0.72, colr)
			rr(Rect2(c + Vector2(-s * 0.85, s * 0.3), Vector2(s * 1.7, s * 0.5)), colr, s * 0.24)
			for o in [Vector2(-0.35, 0.35), Vector2(0.3, 0.55), Vector2(0.05, 0.15)]:
				draw_circle(c + o * s, s * 0.15, colr.lightened(0.35))
		9, 14: # dust / sand pile
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.95, s * 0.8), c + Vector2(0, -s * 0.55), c + Vector2(s * 0.95, s * 0.8)]), colr)
			for o in [Vector2(-0.4, 0.45), Vector2(0.25, 0.2), Vector2(0.45, 0.6), Vector2(-0.1, 0.65)]:
				draw_circle(c + o * s, s * 0.09, colr.darkened(0.25))
		12: # brick
			for row in 3:
				for bcol in 2:
					var off := s * 0.42 if row % 2 == 1 else 0.0
					rr(Rect2(c + Vector2(-s * 0.85 + bcol * s * 0.88 + off * 0.5, -s * 0.62 + row * s * 0.44),
						Vector2(s * 0.8, s * 0.36)), colr, 4.0 * S, Color(1, 1, 1, 0.5), 1)
		13: # plant sprout
			draw_line(c + Vector2(0, s * 0.85), c + Vector2(0, -s * 0.2), Color("#2e7d32"), 6.0 * S)
			for side in [-1.0, 1.0]:
				var pts := PackedVector2Array()
				for i in 9:
					var a := i * TAU / 8.0
					pts.append(c + Vector2(side * s * 0.42 + cos(a + side * 0.7) * s * 0.5, -s * 0.42 + sin(a + side * 0.7) * s * 0.26))
				draw_colored_polygon(pts, colr)
			rr(Rect2(c + Vector2(-s * 0.55, s * 0.62), Vector2(s * 1.1, s * 0.34)), Color("#8a5a2b"), 5.0 * S)
		15: # glass pane
			rr(Rect2(c - Vector2(s * 0.7, s * 0.85), Vector2(s * 1.4, s * 1.7)), Color(colr, 0.55), 6.0 * S, Color.WHITE, 3)
			draw_line(c + Vector2(-s * 0.45, s * 0.6), c + Vector2(s * 0.2, -s * 0.6), Color(1, 1, 1, 0.85), 7.0 * S)
			draw_line(c + Vector2(s * 0.05, s * 0.65), c + Vector2(s * 0.55, -s * 0.3), Color(1, 1, 1, 0.6), 5.0 * S)
		16: # metal ingot
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.55, -s * 0.45), c + Vector2(s * 0.55, -s * 0.45),
				c + Vector2(s * 0.9, s * 0.55), c + Vector2(-s * 0.9, s * 0.55)]), colr)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.55, -s * 0.45), c + Vector2(s * 0.55, -s * 0.45),
				c + Vector2(s * 0.35, -s * 0.05), c + Vector2(-s * 0.35, -s * 0.05)]), Color(1, 1, 1, 0.65))
			draw_circle(c + Vector2(s * 0.45, -s * 0.68), s * 0.13, Color("#ffe27a"))
		17: # storm cloud + bolt
			for o in [Vector2(-0.45, -0.3), Vector2(0.05, -0.55), Vector2(0.5, -0.3)]:
				draw_circle(c + o * s, s * 0.46, colr)
			rr(Rect2(c + Vector2(-s * 0.8, -s * 0.42), Vector2(s * 1.6, s * 0.48)), colr, s * 0.22)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.18, -s * 0.05), c + Vector2(-s * 0.28, s * 0.55), c + Vector2(s * 0.02, s * 0.55),
				c + Vector2(-s * 0.18, s * 0.95), c + Vector2(s * 0.42, s * 0.32), c + Vector2(s * 0.12, s * 0.32)]), Color("#ffd60a"))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#241245"))
	for o in [Vector2(-0.88, -0.72), Vector2(0.85, -0.85), Vector2(0.92, 0.55)]:
		draw_circle(c + o * r, r * 0.055, Color("#ffe27a"))
	# bench shelf
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.72), Vector2(r * 1.9, r * 0.16)), Color("#8a5a2b"), r * 0.07)
	_draw_item(c + Vector2(-r * 0.52, r * 0.28), r * 0.40, 0)
	_draw_item(c + Vector2(r * 0.52, r * 0.28), r * 0.40, 1)
	text_center("+", c + Vector2(0, r * 0.28), r * 0.5, Color.WHITE, r * 0.6)
	_draw_item(c + Vector2(0, -r * 0.52), r * 0.46, 4)
	draw_line(c + Vector2(-r * 0.3, -r * 0.05), c + Vector2(-r * 0.12, -r * 0.22), col("accent2"), r * 0.05)
	draw_line(c + Vector2(r * 0.3, -r * 0.05), c + Vector2(r * 0.12, -r * 0.22), col("accent2"), r * 0.05)

func _draw_order_card() -> void:
	var rect := Rect2(margin(), top_y() + 68.0 * S, W - 2.0 * margin() - 132.0 * S, 128.0 * S)
	rr(rect, Color("#f7ead0"), 18.0 * S, Color("#c9a86a"), 3)
	# customer face
	var fc := rect.position + Vector2(52, 58) * S
	draw_circle(fc, 34.0 * S, Color("#f2c49b"))
	draw_arc(fc + Vector2(0, -8) * S, 34.0 * S, PI, TAU, 20, Color("#5a3a8a"), 13.0 * S)
	for ex in [-12.0, 12.0]:
		draw_circle(fc + Vector2(ex, 0) * S, 4.5 * S, Color("#241a30"))
	draw_arc(fc + Vector2(0, 8) * S, 14.0 * S, 0.3, PI - 0.3, 12, Color("#8a5a2b"), 4.0 * S)
	text_left(customer + " orders:", rect.position + Vector2(100, 34) * S, 25.0 * S, Color("#5d3a17"))
	_draw_item(rect.position + Vector2(132, 84) * S, 34.0 * S, order_item)
	text_left(str(ITEMS[order_item]["name"]), rect.position + Vector2(178, 84) * S, 36.0 * S, Color("#3d1a63"))
	var have := 0
	for v in bench:
		if int(v) == order_item:
			have += 1
	if have > 0:
		text_left("✓ on bench — tap it!", rect.position + Vector2(178, 114) * S, 22.0 * S, Color("#157347"))
	text_left("next: " + str(ITEMS[next_order_item]["name"]), rect.position + Vector2(rect.size.x - 150.0 * S, 34) * S, 21.0 * S, Color("#8a6d3b"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "ORDERS " + str(orders_done) + "/" + str(orders_quota))
	_draw_order_card()
	# discard bin
	var bin_r := _bin_rect()
	rr(bin_r, Color(0, 0, 0, 0.35), 16.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("🗑", bin_r.get_center() + Vector2(0, -12) * S, 34.0 * S, Color.WHITE, bin_r.size.x)
	text_center("DISCARD", bin_r.get_center() + Vector2(0, 18) * S, 19.0 * S, Color(1, 1, 1, 0.85), bin_r.size.x)
	# energy bar + discovery count
	var eb := Rect2(margin(), top_y() + 212.0 * S, W - 2.0 * margin() - 132.0 * S, 34.0 * S)
	rr(eb, Color(0, 0, 0, 0.42), 17.0 * S)
	var frac := clampf(float(energy) / maxf(1.0, float(energy_max)), 0.0, 1.0)
	rr(Rect2(eb.position + Vector2(3, 3) * S, Vector2((eb.size.x - 6.0 * S) * frac, eb.size.y - 6.0 * S)),
		col("accent2") if frac > 0.25 else Color("#ff4757"), 14.0 * S)
	text_center("⚡ ENERGY " + str(energy) + "/" + str(energy_max), eb.get_center(), 23.0 * S, Color.WHITE, eb.size.x)
	var found := 0
	for d in discovered:
		if bool(d):
			found += 1
	text_left("📖 Discovered " + str(found) + "/" + str(ITEMS.size()), Vector2(margin() + 4.0 * S, top_y() + 272.0 * S), 24.0 * S, Color(1, 1, 1, 0.9))
	if state == State.PLAY:
		add_button("book", Rect2(W - margin() - 170.0 * S, top_y() + 252.0 * S, 170.0 * S, 42.0 * S),
			"RECIPE BOOK" if not book_open else "CLOSE BOOK", Color(1, 1, 1, 0.18), Color.WHITE, 21.0)
	# lab bench
	var b := _bench_rect()
	rr(Rect2(b.position - Vector2(10, 10) * S, b.size + Vector2(20, 20) * S), Color("#4a2c14"), 22.0 * S, Color("#8a5a2b"), 3)
	for i in COLS * ROWS:
		var rect := _cell_rect(i)
		var inset := rect.grow(-6.0 * S)
		var checker := (i % COLS + i / COLS) % 2 == 0
		rr(inset, Color(1, 1, 1, 0.10 if checker else 0.05), 18.0 * S, Color(1, 1, 1, 0.16), 1)
		if i == fizzle_cell and fizzle_t > 0.0:
			rr(inset, Color(1, 0.3, 0.3, 0.35 * fizzle_t), 18.0 * S)
		var item := int(bench[i])
		if item >= 0 and i != drag_cell:
			var scale := 1.0
			if i == pop_cell and pop_t > 0.0:
				scale = 1.0 + 0.35 * (pop_t / 0.45)
			var bob := sin(time * 2.4 + float(i) * 1.3) * 3.0 * S
			var ctr := rect.get_center() + Vector2(0, bob - 8.0 * S)
			if item == order_item:
				draw_arc(ctr, rect.size.x * 0.40 + sin(time * 5.0) * 3.0 * S, 0, TAU, 32, Color("#ffe27a"), 4.0 * S)
			_draw_item(ctr, rect.size.x * 0.34 * scale, item)
			text_center(str(ITEMS[item]["name"]), rect.get_center() + Vector2(0, rect.size.y * 0.38), 21.0 * S, Color.WHITE, rect.size.x)
	# dragging token on top + drop highlight
	if drag_cell >= 0:
		var target := _cell_at(drag_pos)
		if target >= 0 and target != drag_cell:
			var can := int(bench[target]) >= 0 and _recipe_result(int(bench[drag_cell]), int(bench[target])) >= 0
			rr(_cell_rect(target).grow(-4.0 * S), Color(0.2, 1.0, 0.6, 0.30) if can else Color(1, 1, 1, 0.18), 18.0 * S,
				Color("#2ee66b") if can else Color(1, 1, 1, 0.5), 3)
			if can:
				var res := _recipe_result(int(bench[drag_cell]), int(bench[target]))
				text_center("= " + str(ITEMS[res]["name"]) + "?", _cell_rect(target).get_center() + Vector2(0, -_cell_rect(target).size.y * 0.62),
					26.0 * S, Color("#ffe27a"), 240.0 * S)
		_draw_item(drag_pos, _cell_rect(0).size.x * 0.36, int(bench[drag_cell]))
	# spawn jars
	var jar_y := b.position.y + b.size.y + 26.0 * S
	text_center("Tap a jar to spawn an element  (−1 ⚡)", Vector2(W * 0.5, jar_y), 24.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)
	var gap := 14.0 * S
	var jw := (W - 2.0 * margin() - gap * 3.0) / 4.0
	for i in 4:
		var rect := Rect2(margin() + float(i) * (jw + gap), jar_y + 22.0 * S, jw, 118.0 * S)
		if state == State.PLAY:
			add_button("spawn_" + str(i), rect, "", Color(ITEMS[i]["color"], 0.35), Color.WHITE, 22.0)
		else:
			rr(rect, Color(ITEMS[i]["color"], 0.35), 20.0 * S, Color(1, 1, 1, 0.35), 2)
		_draw_item(rect.get_center() + Vector2(0, -16) * S, 36.0 * S, i)
		text_center(str(ITEMS[i]["name"]), rect.get_center() + Vector2(0, 40) * S, 24.0 * S, Color.WHITE, rect.size.x)
	# recipe book overlay panel
	if book_open:
		var rect2 := Rect2(margin(), top_y() + 120.0 * S, W - 2.0 * margin(), 760.0 * S)
		panel(rect2)
		text_center("📖 RECIPE BOOK", Vector2(W * 0.5, rect2.position.y + 44.0 * S), 36.0 * S, Color.WHITE, rect2.size.x)
		var keys := RECIPES.keys()
		keys.sort()
		var y := rect2.position.y + 96.0 * S
		for key in keys:
			var parts := str(key).split("_")
			var a := int(parts[0])
			var bb := int(parts[1])
			var res := int(RECIPES[key])
			var known := bool(discovered[res])
			_draw_item(Vector2(rect2.position.x + 70.0 * S, y), 26.0 * S, a)
			text_center("+", Vector2(rect2.position.x + 122.0 * S, y), 30.0 * S, Color.WHITE, 40.0 * S)
			_draw_item(Vector2(rect2.position.x + 172.0 * S, y), 26.0 * S, bb)
			text_center("=", Vector2(rect2.position.x + 224.0 * S, y), 30.0 * S, Color.WHITE, 40.0 * S)
			if known:
				_draw_item(Vector2(rect2.position.x + 276.0 * S, y), 26.0 * S, res)
				text_left(str(ITEMS[res]["name"]), Vector2(rect2.position.x + 316.0 * S, y), 27.0 * S, Color("#ffe27a"))
			else:
				draw_circle(Vector2(rect2.position.x + 276.0 * S, y), 26.0 * S, Color(1, 1, 1, 0.15))
				text_center("?", Vector2(rect2.position.x + 276.0 * S, y), 30.0 * S, Color(1, 1, 1, 0.7), 52.0 * S)
				text_left("Undiscovered", Vector2(rect2.position.x + 316.0 * S, y), 27.0 * S, Color(1, 1, 1, 0.55))
			y += 47.0 * S
