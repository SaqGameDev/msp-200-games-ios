extends "res://scripts/framework.gd"
# Home Decor Designer — furnish a room to the client's brief, inside budget, before time runs out.

const STYLES := ["COZY", "MODERN", "CLASSIC", "NATURE"]
const STYLE_COLORS := [Color("#ff8a5c"), Color("#4dabf7"), Color("#c9a227"), Color("#51cf66")]
# name, cost, style index
const ITEMS := [
	{"name": "Sofa", "cost": 300, "style": 0},
	{"name": "Armchair", "cost": 180, "style": 0},
	{"name": "Lamp", "cost": 80, "style": 0},
	{"name": "Table", "cost": 150, "style": 1},
	{"name": "TV Stand", "cost": 350, "style": 1},
	{"name": "Rug", "cost": 120, "style": 2},
	{"name": "Bookshelf", "cost": 220, "style": 2},
	{"name": "Plant", "cost": 60, "style": 3},
]
const CLIENTS := ["the Patels", "Mrs. Rose", "the Garcias", "Mr. Chen", "the Smiths", "Aunt May", "the Okafors", "Dr. Lee"]

var total_score: int = 0
var finished: bool = false
var cols: int = 6
var rows: int = 4
var grid: Array = [] # item index or -1 per cell
var selected: int = 0
var budget: int = 1000
var spent: int = 0
var wants: Array = [] # item indices the client demands
var want_style: int = 0
var want_style_count: int = 3
var client_name: String = "the Patels"
var time_left: float = 150.0
var time_max: float = 150.0
var wall_idx: int = 0
const WALLS := [Color("#f3e2c7"), Color("#dbeafe"), Color("#e7f5e9"), Color("#fde2e4")]

func config() -> Dictionary:
	return {
		"title": "Home Decor Designer",
		"tagline": "Furnish the room, match the brief, mind the budget!",
		"howto": "Your client wants specific furniture plus a favourite style, and gives you a budget and a deadline. Tap a piece in the catalogue, then tap a floor tile to place it. Tap a placed piece to remove it for a full refund.\n\nYou cannot spend more than the budget, so plan before you place that TV stand! Press SHOW CLIENT when the brief is met — leftover budget and spare time become bonus points.\n\nSubmitting early costs 10 seconds. Bigger rooms, tighter budgets and pickier clients arrive on later levels. Keys 1-8 choose furniture, Enter shows the client, C clears the room.",
		"seed": 4818, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 784.0, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#3a2e4f"), "bg_bottom": Color("#8a5a44"), "accent": Color("#ffb703"), "accent2": Color("#7bf1d3"), "panel": Color("#4a3a5a")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 1.02, -r * 0.82), Vector2(r * 2.04, r * 1.64)), Color("#f3e2c7"), r * 0.16, col("accent"), int(r * 0.07))
	draw_rect(Rect2(c + Vector2(-r * 1.02, r * 0.34), Vector2(r * 2.04, r * 0.48)), Color("#b07a4a"))
	_draw_item(c + Vector2(-r * 0.38, r * 0.42), r * 0.62, 0)
	_draw_item(c + Vector2(r * 0.52, r * 0.36), r * 0.5, 2)
	_draw_item(c + Vector2(r * 0.86, r * 0.48), r * 0.42, 7)
	rr(Rect2(c + Vector2(-r * 0.78, -r * 0.62), Vector2(r * 0.62, r * 0.72)), Color("#bde8f5"), r * 0.06, Color.WHITE, int(r * 0.05))
	draw_line(c + Vector2(-r * 0.47, -r * 0.62), c + Vector2(-r * 0.47, r * 0.1), Color.WHITE, r * 0.05)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	finished = false
	cols = mini(6 + level - 1, 8)
	rows = 4
	grid.clear()
	for i in cols * rows:
		grid.append(-1)
	selected = 0
	spent = 0
	client_name = CLIENTS[rng.randi_range(0, CLIENTS.size() - 1)]
	wall_idx = rng.randi_range(0, WALLS.size() - 1)
	_make_brief()
	time_max = maxf(95.0, 155.0 - float(level) * 8.0)
	time_left = time_max
	set_hint("Tap furniture, then tap a floor tile to place it")

func setup_demo() -> void:
	total_score = 860
	score = 860
	cols = 7
	rows = 4
	grid.clear()
	for i in cols * rows:
		grid.append(-1)
	var placed := {8: 6, 9: 0, 10: 0, 12: 2, 15: 7, 17: 5, 18: 3, 20: 1, 24: 7, 26: 4}
	for k in placed.keys():
		if int(k) < grid.size():
			grid[int(k)] = int(placed[k])
	wants = [0, 2, 6]
	want_style = 0
	want_style_count = 2
	budget = 1250
	spent = 300 + 300 + 80 + 220 + 60 + 120 + 150 + 180 + 60 + 350
	# Keep the demo honest-looking but comfortably inside budget.
	budget = spent + 240
	selected = 7
	client_name = "Mrs. Rose"
	wall_idx = 0
	time_max = 140.0
	time_left = 96.0

func _make_brief() -> void:
	want_style = rng.randi_range(0, 2) # nature has one piece, never the main style
	var style_items: Array = []
	var other_items: Array = []
	for i in ITEMS.size():
		if int(ITEMS[i]["style"]) == want_style:
			style_items.append(i)
		else:
			other_items.append(i)
	style_items.shuffle()
	other_items.shuffle()
	wants = [int(style_items[0]), int(other_items[0]), int(other_items[1])]
	want_style_count = 2
	# Budget always covers the brief + one more style piece + shrinking slack.
	var need := 0
	for w in wants:
		need += int(ITEMS[int(w)]["cost"])
	var cheapest_style := 99999
	for i in style_items:
		if not wants.has(i):
			cheapest_style = mini(cheapest_style, int(ITEMS[int(i)]["cost"]))
	if cheapest_style > 9000:
		cheapest_style = 80
	var slack := maxi(60, 300 - level * 35)
	budget = need + cheapest_style + slack

func _style_placed() -> int:
	var n := 0
	for cell in grid:
		if int(cell) >= 0 and int(ITEMS[int(cell)]["style"]) == want_style:
			n += 1
	return n

func _want_placed(item: int) -> bool:
	for cell in grid:
		if int(cell) == item:
			return true
	return false

func _brief_met() -> bool:
	for w in wants:
		if not _want_placed(int(w)):
			return false
	return _style_placed() >= want_style_count

func _placed_count() -> int:
	var n := 0
	for cell in grid:
		if int(cell) >= 0:
			n += 1
	return n

func game_update(delta: float) -> void:
	if finished:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		finished = true
		finish_game(false, "The deadline passed with the room unfinished. Place the client's must-haves first, then add style pieces with what is left.", "Deadline Missed")

func _submit() -> void:
	if finished:
		return
	if _brief_met():
		finished = true
		var leftover := budget - spent
		var gain := 400 + leftover / 2 + int(time_left) * 2 + _placed_count() * 25
		total_score += gain
		score = total_score
		burst(Vector2(W * 0.36, H * 0.42), col("accent"), 30, 340.0)
		burst(Vector2(W * 0.36, H * 0.42), col("accent2"), 22, 260.0)
		floater(Vector2(W * 0.36, H * 0.3), "+" + str(gain), col("accent"))
		finish_game(true, client_name + " love the " + STYLES[want_style].to_lower() + " room! You kept $" + str(leftover) + " of the budget and finished with " + str(int(time_left)) + "s to spare.", "Dream Room!")
	else:
		time_left = maxf(1.0, time_left - 10.0)
		add_shake(7.0)
		play_sfx("hit", 0.9)
		var missing: Array = []
		for w in wants:
			if not _want_placed(int(w)):
				missing.append(str(ITEMS[int(w)]["name"]))
		if missing.size() > 0:
			set_hint("Still missing: " + ", ".join(missing) + "  (-10s)")
		else:
			set_hint("Needs " + str(want_style_count - _style_placed()) + " more " + STYLES[want_style] + " piece(s)  (-10s)")

func _room_rect() -> Rect2:
	return Rect2(margin(), top_y() + 96.0 * S, W * 0.655, H - top_y() - 216.0 * S)

func _cell_rect(i: int) -> Rect2:
	var room := _room_rect()
	var cw := room.size.x / float(cols)
	var ch := room.size.y / float(rows)
	return Rect2(room.position + Vector2(float(i % cols) * cw, float(floori(float(i) / float(cols))) * ch), Vector2(cw, ch))

func game_press(pos: Vector2) -> void:
	if finished:
		return
	for i in grid.size():
		if _cell_rect(i).has_point(pos):
			var cell := int(grid[i])
			if cell >= 0:
				spent -= int(ITEMS[cell]["cost"])
				grid[i] = -1
				play_sfx("pop", 0.8)
				floater(_cell_rect(i).get_center(), "+$" + str(int(ITEMS[cell]["cost"])), col("accent2"))
			else:
				var cost := int(ITEMS[selected]["cost"])
				if spent + cost > budget:
					play_sfx("hit", 0.85)
					add_shake(5.0)
					set_hint("Over budget! A " + str(ITEMS[selected]["name"]) + " costs $" + str(cost) + ", only $" + str(budget - spent) + " left.")
					return
				grid[i] = selected
				spent += cost
				play_sfx("bounce", 1.05)
				burst(_cell_rect(i).get_center(), STYLE_COLORS[int(ITEMS[selected]["style"])], 12, 190.0)
				if _brief_met():
					set_hint("Brief complete! Press SHOW CLIENT ★")
			return

func game_button(id: String) -> bool:
	if id.begins_with("item_"):
		selected = clampi(int(id.trim_prefix("item_")), 0, ITEMS.size() - 1)
		play_sfx("click", 1.12)
		return true
	if id == "submit":
		_submit()
		return true
	if id == "clear":
		for i in grid.size():
			grid[i] = -1
		spent = 0
		play_sfx("pop", 0.75)
		set_hint("Room cleared — full refund.")
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode >= KEY_1 and keycode <= KEY_8:
		game_button("item_" + str(keycode - KEY_1))
	elif keycode == KEY_ENTER or keycode == KEY_SPACE:
		_submit()
	elif keycode == KEY_C:
		game_button("clear")

# ---------- drawing ----------
func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := float(i) * TAU / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw_item(c: Vector2, sc: float, item: int) -> void:
	# c = floor centre of the piece, sc ~ half cell size.
	_ellipse(c + Vector2(0, sc * 0.52), sc * 0.78, sc * 0.18, Color(0, 0, 0, 0.22))
	match item:
		0: # sofa
			rr(Rect2(c + Vector2(-sc * 0.95, -sc * 0.75), Vector2(sc * 1.9, sc * 0.85)), Color("#e07a5f"), sc * 0.22)
			rr(Rect2(c + Vector2(-sc * 0.95, -sc * 0.15), Vector2(sc * 1.9, sc * 0.62)), Color("#f0956f"), sc * 0.2)
			for sx in [-1.0, 1.0]:
				rr(Rect2(c + Vector2(sx * sc * 0.95 - sc * 0.2, -sc * 0.45), Vector2(sc * 0.4, sc * 0.95)), Color("#d96f52"), sc * 0.18)
			draw_line(c + Vector2(0, -sc * 0.7), c + Vector2(0, sc * 0.4), Color(0, 0, 0, 0.16), sc * 0.07)
			rr(Rect2(c + Vector2(-sc * 0.55, -sc * 0.42), Vector2(sc * 0.42, sc * 0.42)), Color("#ffd43b"), sc * 0.1)
			rr(Rect2(c + Vector2(sc * 0.14, -sc * 0.42), Vector2(sc * 0.42, sc * 0.42)), Color("#7bf1d3"), sc * 0.1)
		1: # armchair
			rr(Rect2(c + Vector2(-sc * 0.62, -sc * 0.8), Vector2(sc * 1.24, sc * 0.9)), Color("#6a8eae"), sc * 0.24)
			rr(Rect2(c + Vector2(-sc * 0.62, -sc * 0.12), Vector2(sc * 1.24, sc * 0.6)), Color("#82a9c9"), sc * 0.2)
			for sx in [-1.0, 1.0]:
				rr(Rect2(c + Vector2(sx * sc * 0.62 - sc * 0.17, -sc * 0.4), Vector2(sc * 0.34, sc * 0.9)), Color("#5d7f9e"), sc * 0.16)
			rr(Rect2(c + Vector2(-sc * 0.24, -sc * 0.45), Vector2(sc * 0.48, sc * 0.48)), Color("#ffe3ee"), sc * 0.1)
		2: # lamp
			draw_line(c + Vector2(0, sc * 0.5), c + Vector2(0, -sc * 0.35), Color("#5a4a3a"), sc * 0.1)
			_ellipse(c + Vector2(0, sc * 0.52), sc * 0.34, sc * 0.1, Color("#5a4a3a"))
			draw_circle(c + Vector2(0, -sc * 0.55), sc * 0.52, Color(1, 0.85, 0.4, 0.3))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.42, -sc * 0.28), c + Vector2(sc * 0.42, -sc * 0.28), c + Vector2(sc * 0.26, -sc * 0.85), c + Vector2(-sc * 0.26, -sc * 0.85)]), Color("#ffd98a"))
		3: # table
			_ellipse(c + Vector2(0, -sc * 0.32), sc * 0.85, sc * 0.3, Color("#a9744f"))
			_ellipse(c + Vector2(0, -sc * 0.42), sc * 0.85, sc * 0.3, Color("#c08a5e"))
			for sx in [-0.55, 0.55]:
				draw_line(c + Vector2(sx * sc, -sc * 0.2), c + Vector2(sx * sc * 1.15, sc * 0.5), Color("#8a5a3a"), sc * 0.11)
			draw_circle(c + Vector2(0, -sc * 0.52), sc * 0.16, Color("#ff8fab"))
			draw_circle(c + Vector2(sc * 0.3, -sc * 0.44), sc * 0.11, Color.WHITE)
		4: # TV stand
			rr(Rect2(c + Vector2(-sc * 0.9, sc * 0.05), Vector2(sc * 1.8, sc * 0.45)), Color("#6b4f35"), sc * 0.08)
			rr(Rect2(c + Vector2(-sc * 0.78, -sc * 0.95), Vector2(sc * 1.56, sc * 0.98)), Color("#222831"), sc * 0.07)
			rr(Rect2(c + Vector2(-sc * 0.68, -sc * 0.86), Vector2(sc * 1.36, sc * 0.8)), Color("#3d7ea6"), sc * 0.05)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.68, -sc * 0.06), c + Vector2(-sc * 0.1, -sc * 0.86), c + Vector2(sc * 0.3, -sc * 0.86), c + Vector2(-sc * 0.28, -sc * 0.06)]), Color(1, 1, 1, 0.22))
			draw_circle(c + Vector2(sc * 0.42, -sc * 0.46), sc * 0.17, Color("#ffd43b"))
		5: # rug
			_ellipse(c + Vector2(0, sc * 0.3), sc * 0.98, sc * 0.42, Color("#9b5de5"))
			_ellipse(c + Vector2(0, sc * 0.3), sc * 0.74, sc * 0.3, Color("#c39bf0"))
			_ellipse(c + Vector2(0, sc * 0.3), sc * 0.46, sc * 0.18, Color("#ff8fab"))
		6: # bookshelf
			rr(Rect2(c + Vector2(-sc * 0.66, -sc * 1.05), Vector2(sc * 1.32, sc * 1.6)), Color("#8a5a3a"), sc * 0.06)
			var book_cols := [Color("#e63946"), Color("#ffb703"), Color("#2a9d8f"), Color("#4361ee"), Color("#ff8fab"), Color("#69db7c")]
			for shelf in 3:
				var sy := c.y - sc * 0.92 + float(shelf) * sc * 0.52
				rr(Rect2(Vector2(c.x - sc * 0.56, sy), Vector2(sc * 1.12, sc * 0.44)), Color("#6e4529"), sc * 0.03)
				for b in 5:
					var bx := c.x - sc * 0.5 + float(b) * sc * 0.21
					rr(Rect2(Vector2(bx, sy + sc * 0.06), Vector2(sc * 0.16, sc * 0.36)), book_cols[(shelf * 5 + b) % 6], sc * 0.02)
		_: # plant
			draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.34, sc * 0.05), c + Vector2(sc * 0.34, sc * 0.05), c + Vector2(sc * 0.26, sc * 0.55), c + Vector2(-sc * 0.26, sc * 0.55)]), Color("#c96f4a"))
			rr(Rect2(c + Vector2(-sc * 0.38, -sc * 0.04), Vector2(sc * 0.76, sc * 0.14)), Color("#b25a38"), sc * 0.05)
			for i in 6:
				var a := -PI / 2.0 + (float(i) - 2.5) * 0.42
				var tip := c + Vector2(cos(a) * sc * 0.72, -sc * 0.05 + sin(a) * sc * 0.78)
				draw_line(c + Vector2(0, -sc * 0.02), tip, Color("#2e9e4f"), sc * 0.09)
				_ellipse(tip, sc * 0.2, sc * 0.12, Color("#37b75c") if i % 2 == 0 else Color("#2e9e4f"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 430.0 * S, top_y(), 340.0 * S, 54.0 * S), "⏱ " + str(int(ceil(time_left))) + "s   BUDGET $" + str(budget - spent) + " left", 25.0)
	var room := _room_rect()
	# Room shell: wall, floor boards, window, skirting.
	rr(room.grow(8.0 * S), Color(0, 0, 0, 0.25), 18.0 * S)
	draw_rect(Rect2(room.position, Vector2(room.size.x, room.size.y * 0.46)), WALLS[wall_idx])
	draw_rect(Rect2(room.position + Vector2(0, room.size.y * 0.46), Vector2(room.size.x, room.size.y * 0.54)), Color("#c99a68"))
	for i in 7:
		var fy := room.position.y + room.size.y * (0.46 + float(i) * 0.085)
		draw_line(Vector2(room.position.x, fy), Vector2(room.end.x, fy), Color(0, 0, 0, 0.12), 3.0 * S)
	draw_rect(Rect2(room.position + Vector2(0, room.size.y * 0.44), Vector2(room.size.x, room.size.y * 0.025)), Color.WHITE)
	# window with curtains + picture
	var win := Rect2(room.position + Vector2(room.size.x * 0.06, room.size.y * 0.06), Vector2(room.size.x * 0.2, room.size.y * 0.3))
	rr(win, Color("#bde8f5"), 10.0 * S, Color.WHITE, 5)
	draw_line(Vector2(win.get_center().x, win.position.y), Vector2(win.get_center().x, win.end.y), Color.WHITE, 4.0 * S)
	draw_circle(win.position + Vector2(win.size.x * 0.72, win.size.y * 0.3), 20.0 * S, Color("#ffd43b"))
	draw_circle(win.position + Vector2(win.size.x * 0.3, win.size.y * 0.62), 22.0 * S, Color(1, 1, 1, 0.9))
	for sx in [0.0, 1.0]:
		rr(Rect2(win.position + Vector2(sx * (win.size.x - 26.0 * S), -8.0 * S), Vector2(26.0 * S, win.size.y + 26.0 * S)), Color("#e07a5f"), 10.0 * S)
	var pic := Rect2(room.position + Vector2(room.size.x * 0.78, room.size.y * 0.07), Vector2(room.size.x * 0.15, room.size.y * 0.24))
	rr(pic, Color("#fff8ec"), 6.0 * S, Color("#8a5a3a"), 5)
	draw_circle(pic.get_center() + Vector2(0, -14) * S, 20.0 * S, Color("#ff8fab"))
	draw_colored_polygon(PackedVector2Array([pic.position + Vector2(8, pic.size.y - 8) * S, pic.get_center() + Vector2(0, 8) * S, pic.end - Vector2(8, 8) * S]), Color("#69db7c"))
	# grid + furniture (back rows first)
	for i in grid.size():
		var rect := _cell_rect(i)
		rr(rect.grow(-3.0 * S), Color(1, 1, 1, 0.10), 12.0 * S, Color(1, 1, 1, 0.28), 1)
	for i in grid.size():
		if int(grid[i]) >= 0:
			var rect := _cell_rect(i)
			_draw_item(rect.get_center() + Vector2(0, rect.size.y * 0.16), minf(rect.size.x, rect.size.y) * 0.52, int(grid[i]))
	# Bottom bar: submit / clear / status
	var by := room.end.y + 18.0 * S
	add_button("submit", Rect2(margin(), by, 330.0 * S, 72.0 * S), "SHOW CLIENT  ★", Color("#2e9e4f") if _brief_met() else col("accent"), Color.WHITE, 31.0)
	add_button("clear", Rect2(margin() + 348.0 * S, by, 190.0 * S, 72.0 * S), "CLEAR", Color(col("panel"), 0.95), Color.WHITE, 29.0)
	chip(Rect2(margin() + 556.0 * S, by + 8.0 * S, 300.0 * S, 56.0 * S), "Placed: " + str(_placed_count()) + " pieces", 26.0)
	# Right panel: brief + catalogue
	var px := margin() + W * 0.655 + 26.0 * S
	var pw := W - margin() - px
	var brief := Rect2(px, top_y() + 96.0 * S, pw, 214.0 * S)
	rr(brief, Color(col("panel"), 0.97), 22.0 * S, col("accent"), 3)
	text_left("BRIEF — " + client_name, brief.position + Vector2(24, 38) * S, 28.0 * S, Color.WHITE)
	var ly := brief.position.y + 82.0 * S
	for w in wants:
		var ok := _want_placed(int(w))
		draw_circle(Vector2(brief.position.x + 34.0 * S, ly), 13.0 * S, Color("#7bf1a8") if ok else Color(1, 1, 1, 0.25))
		text_center("✓" if ok else "•", Vector2(brief.position.x + 34.0 * S, ly), 24.0 * S, Color("#14532d") if ok else Color.WHITE, 40.0 * S)
		text_left(str(ITEMS[int(w)]["name"]) + "  $" + str(int(ITEMS[int(w)]["cost"])), Vector2(brief.position.x + 60.0 * S, ly), 27.0 * S, Color("#7bf1a8") if ok else Color.WHITE)
		ly += 38.0 * S
	var style_ok := _style_placed() >= want_style_count
	draw_circle(Vector2(brief.position.x + 34.0 * S, ly), 13.0 * S, STYLE_COLORS[want_style])
	text_left(STYLES[want_style] + " style: " + str(mini(_style_placed(), want_style_count)) + "/" + str(want_style_count), Vector2(brief.position.x + 60.0 * S, ly), 27.0 * S, Color("#7bf1a8") if style_ok else Color.WHITE)
	# catalogue grid 2 x 4
	var cy := brief.end.y + 16.0 * S
	var cell_w := (pw - 14.0 * S) / 2.0
	var cell_h := (bottom_y() - 16.0 * S - cy - 3.0 * 12.0 * S) / 4.0
	for i in ITEMS.size():
		var rect := Rect2(px + float(i % 2) * (cell_w + 14.0 * S), cy + float(i / 2) * (cell_h + 12.0 * S), cell_w, cell_h)
		var afford: bool = spent + int(ITEMS[i]["cost"]) <= budget
		var base := col("accent") if i == selected else Color(col("panel"), 0.96)
		if not afford and i != selected:
			base = Color(col("panel"), 0.55)
		add_button("item_" + str(i), rect, "", base, Color.WHITE, 24.0)
		if i == selected:
			rr(rect.grow(4.0 * S), Color(0, 0, 0, 0), 22.0 * S, Color.WHITE, 4)
		_draw_item(rect.get_center() + Vector2(-rect.size.x * 0.26, rect.size.y * 0.08), cell_h * 0.42, i)
		var tx := rect.position.x + rect.size.x * 0.44
		text_left(str(ITEMS[i]["name"]), Vector2(tx, rect.get_center().y - 28.0 * S), 21.0 * S if str(ITEMS[i]["name"]).length() > 7 else 24.0 * S, Color.WHITE)
		text_left("$" + str(int(ITEMS[i]["cost"])), Vector2(tx, rect.get_center().y - 2.0 * S), 22.0 * S, Color(1, 1, 1, 0.92))
		draw_circle(Vector2(tx + 9.0 * S, rect.get_center().y + 23.0 * S), 7.5 * S, STYLE_COLORS[int(ITEMS[i]["style"])])
		text_left(STYLES[int(ITEMS[i]["style"])], Vector2(tx + 23.0 * S, rect.get_center().y + 23.0 * S), 17.0 * S, Color(1, 1, 1, 0.85))
