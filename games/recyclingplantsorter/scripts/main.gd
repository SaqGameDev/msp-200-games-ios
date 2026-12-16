extends "res://scripts/framework.gd"
# Recycling Plant Sorter — grab items off the speeding conveyor and bin them correctly!
const BINS := [
	{"name": "Plastic", "color": Color("#ffb703"), "icon": "bottle"}, {"name": "Glass", "color": Color("#2a9d8f"), "icon": "jar"},
	{"name": "Paper", "color": Color("#4a7fff"), "icon": "paper"}, {"name": "Metal", "color": Color("#8d93a3"), "icon": "can"},
	{"name": "Organic", "color": Color("#57a639"), "icon": "apple"}, {"name": "E-Waste", "color": Color("#e63946"), "icon": "battery"},
]
const ITEMS := [
	[{"name": "Bottle", "shape": "bottle", "color": Color("#38e1ff")},
	 {"name": "Tub", "shape": "tub", "color": Color("#ffb703")}, {"name": "Bag", "shape": "bag", "color": Color("#f15bb5")}, {"name": "Toy Brick", "shape": "brick", "color": Color("#e63946")}],
	[{"name": "Jam Jar", "shape": "jar", "color": Color("#a7e8d8")},
	 {"name": "Wine Bottle", "shape": "wine", "color": Color("#1e7a4f")}, {"name": "Light Bulb", "shape": "bulb", "color": Color("#ffe27a")}, {"name": "Mirror Shard", "shape": "shard", "color": Color("#c9f1ff")}],
	[{"name": "Newspaper", "shape": "news", "color": Color("#e8eef2")},
	 {"name": "Cardboard", "shape": "box", "color": Color("#c98d4b")}, {"name": "Envelope", "shape": "envelope", "color": Color("#fff3d6")}, {"name": "Magazine", "shape": "magazine", "color": Color("#9b5de5")}],
	[{"name": "Tin Can", "shape": "can", "color": Color("#c9d4dd")},
	 {"name": "Foil Tray", "shape": "foil", "color": Color("#aebfd0")}, {"name": "Spoon", "shape": "spoon", "color": Color("#e8eef2")}, {"name": "Bottle Cap", "shape": "cap", "color": Color("#e63946")}],
	[{"name": "Apple Core", "shape": "core", "color": Color("#e63946")},
	 {"name": "Banana Peel", "shape": "peel", "color": Color("#ffd60a")}, {"name": "Eggshell", "shape": "egg", "color": Color("#fff7ea")}, {"name": "Leaves", "shape": "leaves", "color": Color("#57a639")}],
	[{"name": "Battery", "shape": "battery", "color": Color("#e63946")},
	 {"name": "Old Phone", "shape": "phone", "color": Color("#334155")}, {"name": "Cable", "shape": "cable", "color": Color("#ffb703")}, {"name": "Circuit Board", "shape": "circuit", "color": Color("#1e9e57")}],
]
const FACTS := [
	"Plastic bottles can become fleece jackets!", "Glass can be recycled forever without losing quality.", "Recycling paper saves trees and lots of water.", "Aluminium cans can be back on shelves in 60 days!",
	"Food scraps become rich compost for gardens.", "Batteries must never go in normal bins — they can start fires!",
]
var bin_count: int = 5
var belt: Array = [] # {bin, prod, x, wob}
var sorted_count: int = 0
var quota: int = 18
var strikes: int = 0
var streak: int = 0
var best_streak: int = 0
var belt_speed: float = 95.0
var spawn_t: float = 0.5
var selected: int = -1 # index into belt
var dragging: bool = false
var drag_pos: Vector2 = Vector2.ZERO
var fly: Array = [] # {bin, prod, from, to, t}
var wrong_bin: int = -1
var wrong_t: float = 0.0
var bin_counts: Array = [0, 0, 0, 0, 0, 0]
var belt_offset: float = 0.0
var fact_text: String = ""
var fact_t: float = 0.0
var elapsed: float = 0.0
func config() -> Dictionary:
	return {
		"title": "Recycling Plant Sorter",
		"tagline": "Sort the conveyor before it reaches the end!",
		"howto": "Items ride the conveyor belt toward the incinerator at the end. Grab each one and drop it in the right bin: Plastic, Glass, Paper, Metal or Organic. Drag an item into a bin, or tap an item then tap its bin.\n\nWrong bin = contamination strike. Items that fall off the end are strikes too. Three strikes ends your shift.\n\nThe belt speeds up as you sort! From level 3, hazardous E-WASTE (batteries, phones, cables) joins the belt and needs its own red bin. Correct sorts teach you a recycling fact.",
		"seed": 9929, "sfx_base": 659.3,
		"music_notes": [659.3, 783.99, 659.3, 587.3, 659.3, 523.3],
		"palette": {"bg_top": Color("#0d3b2e"), "bg_bottom": Color("#14532d"), "accent": Color("#2ee66b"), "accent2": Color("#ffd60a"), "panel": Color("#0d3327")},
		"over_demo": "The conveyor jammed with mixed-up rubbish.",
	}
func game_start() -> void:
	bin_count = 6 if level >= 3 else 5
	belt.clear()
	fly.clear()
	sorted_count = 0
	quota = 14 + level * 4
	strikes = 0
	streak = 0
	best_streak = 0
	belt_speed = 82.0 + level * 14.0
	spawn_t = 0.4
	selected = -1
	dragging = false
	wrong_bin = -1
	wrong_t = 0.0
	bin_counts = [0, 0, 0, 0, 0, 0]
	fact_text = "Sort " + str(quota) + " items to finish the shift!"
	fact_t = 4.0
	elapsed = 0.0
	for i in 3:
		_spawn_item(120.0 + i * 190.0)
	set_hint("Drag items off the belt into the right bin!")
func _spawn_item(at_x: float = -70.0) -> void:
	belt.append({
		"bin": rng.randi_range(0, bin_count - 1),
		"prod": rng.randi_range(0, 3),
		"x": at_x,
		"wob": rng.randf() * TAU,
	})
func _belt_y() -> float:
	return top_y() + 330.0 * S
func _item_pos(it: Dictionary) -> Vector2:
	return Vector2(float(it["x"]), _belt_y() - 46.0 * S + sin(elapsed * 6.0 + float(it["wob"])) * 3.0 * S)
func _bin_rect(b: int) -> Rect2:
	var gap := 10.0 * S
	var w := (W - 2.0 * margin() - gap * float(bin_count - 1)) / float(bin_count)
	var y := bottom_y() - 286.0 * S
	return Rect2(margin() + b * (w + gap), y, w, 196.0 * S)
func _strike(reason: String, at: Vector2) -> void:
	strikes += 1
	streak = 0
	add_shake(8.0)
	play_sfx("hit", 1.05)
	floater(at, reason + "  " + str(strikes) + "/3", Color("#ff8a8a"))
	if strikes >= 3:
		finish_game(false, "Three contamination strikes! You sorted " + str(sorted_count) + " of " + str(quota) + " items. Best streak x" + str(best_streak) + ".")
func _sort_into(b: int) -> void:
	var idx := selected
	if idx < 0 or idx >= belt.size():
		set_hint("Tap or drag an item first!")
		return
	var it: Dictionary = belt[idx]
	var from := drag_pos if dragging else _item_pos(it)
	dragging = false
	selected = -1
	belt.remove_at(idx)
	if b == int(it["bin"]):
		streak += 1
		best_streak = maxi(best_streak, streak)
		sorted_count += 1
		bin_counts[b] = int(bin_counts[b]) + 1
		var pts := 90 + mini(110, streak * 10) + (60 if b == 5 else 0)
		add_score(pts)
		play_sfx("match", 1.0 + mini(0.5, streak * 0.05))
		fly.append({"bin": b, "prod": int(it["prod"]), "from": from, "to": _bin_rect(b).get_center() + Vector2(0, -30) * S, "t": 0.0})
		fact_text = "♻ " + FACTS[b]
		fact_t = 3.6
		floater(_bin_rect(b).get_center() + Vector2(0, -118) * S, "+" + str(pts) + " " + str(BINS[b]["name"]) + " ✓", col("accent"))
		belt_speed = minf(320.0, belt_speed + 3.5)
		if sorted_count >= quota:
			finish_game(true, "Shift complete — " + str(sorted_count) + " items recycled and the plant is sparkling! Best streak x" + str(best_streak) + ".")
	else:
		wrong_bin = b
		wrong_t = 0.8
		var pname := str(ITEMS[int(it["bin"])][int(it["prod"])]["name"])
		_strike("✗ Contamination! " + pname + " is " + str(BINS[int(it["bin"])]["name"]),
			_bin_rect(b).get_center() + Vector2(0, -118) * S)
func game_button(id: String) -> bool:
	if id.begins_with("bin_"):
		_sort_into(int(id.trim_prefix("bin_")))
		return true
	return false
func game_press(pos: Vector2) -> void:
	# nearest belt item within reach
	var best := -1
	var best_d := 78.0 * S
	for i in belt.size():
		var d := pos.distance_to(_item_pos(belt[i]))
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		selected = best
		dragging = true
		drag_pos = pos
		play_sfx("click", 1.25)
	elif selected >= 0:
		selected = -1
func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging:
		drag_pos = pos
func game_release(pos: Vector2) -> void:
	if not dragging:
		return
	for b in bin_count:
		if _bin_rect(b).grow(12.0 * S).has_point(pos):
			drag_pos = pos
			_sort_into(b)
			return
	# dropped back: keep it selected for tap-a-bin play if it was a tap
	dragging = false
	if selected >= 0 and selected < belt.size():
		var it: Dictionary = belt[selected]
		set_hint(str(ITEMS[int(it["bin"])][int(it["prod"])]["name"]) + " selected — now tap its bin!")
func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_1 and k <= KEY_6 and selected >= 0:
		dragging = false
		_sort_into(k - KEY_1)
	elif k == KEY_TAB or k == KEY_SPACE:
		if not belt.is_empty():
			selected = (selected + 1) % belt.size()
func game_update(delta: float) -> void:
	elapsed += delta
	wrong_t = maxf(0.0, wrong_t - delta)
	fact_t = maxf(0.0, fact_t - delta)
	belt_offset = fmod(belt_offset + belt_speed * S * delta, 64.0 * S)
	# move belt items (the dragged/selected one rides along until sorted)
	var fallen: Array = []
	for i in belt.size():
		var it: Dictionary = belt[i]
		if dragging and i == selected:
			continue
		it["x"] = float(it["x"]) + belt_speed * S * delta
		if float(it["x"]) > W + 60.0 * S:
			fallen.append(it)
	for it in fallen:
		var idx := belt.find(it)
		belt.erase(it)
		if selected == idx:
			selected = -1
			dragging = false
		elif selected > idx:
			selected -= 1
		var pname := str(ITEMS[int(it["bin"])][int(it["prod"])]["name"])
		play_sfx("explode", 1.4)
		burst(Vector2(W - 40.0 * S, _belt_y() - 30.0 * S), Color("#ff7b1c"), 18, 260.0)
		_strike("🔥 " + pname + " fell in the incinerator!",
			Vector2(W * 0.62, _belt_y() - 120.0 * S))
		if strikes >= 3:
			return
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = clampf(150.0 / belt_speed, 0.55, 1.9) * rng.randf_range(0.85, 1.2)
		if belt.size() < 7 and sorted_count + belt.size() < quota + 3:
			_spawn_item()
	var dead: Array = []
	for f in fly:
		f["t"] = float(f["t"]) + delta * 2.8
		if float(f["t"]) >= 1.0:
			dead.append(f)
			burst(Vector2(f["to"]), Color(BINS[int(f["bin"])]["color"]), 10, 190.0)
			play_sfx("pop", 0.95)
	for f in dead:
		fly.erase(f)
func setup_demo() -> void:
	score = 1150
	bin_count = 6
	sorted_count = 11
	quota = 22
	strikes = 1
	streak = 6
	best_streak = 8
	belt_speed = 150.0
	bin_counts = [3, 2, 3, 1, 2, 0]
	belt = [
		{"bin": 0, "prod": 0, "x": 130.0, "wob": 0.4},
		{"bin": 2, "prod": 1, "x": 300.0, "wob": 1.7},
		{"bin": 5, "prod": 0, "x": 470.0, "wob": 3.1},
		{"bin": 4, "prod": 1, "x": 615.0, "wob": 5.0},
	]
	selected = 2
	dragging = true
	drag_pos = Vector2(W * 0.66, H * 0.52)
	fact_text = "♻ " + FACTS[0]
	fact_t = 3.0
func _btn(id: String, rect: Rect2, color: Color) -> void:
	if state == State.PLAY:
		add_button(id, rect, "", color, Color.WHITE, 24.0)
	else:
		rr(rect, color, 16.0 * S, Color(1, 1, 1, 0.3), 1)
# ---------- drawing ----------
func _draw_recycle_symbol(c: Vector2, s: float, colr: Color) -> void:
	for i in 3:
		var a0 := -PI / 2.0 + i * TAU / 3.0
		draw_arc(c, s, a0, a0 + TAU / 3.0 - 0.55, 14, colr, s * 0.34)
		var tip := c + Vector2(cos(a0 + TAU / 3.0 - 0.55), sin(a0 + TAU / 3.0 - 0.55)) * s
		var tang := Vector2(-sin(a0 + TAU / 3.0 - 0.55), cos(a0 + TAU / 3.0 - 0.55))
		draw_colored_polygon(PackedVector2Array([
			tip + tang * s * 0.42,
			tip + Vector2(cos(a0 + TAU / 3.0 - 0.55), sin(a0 + TAU / 3.0 - 0.55)) * s * 0.34,
			tip - Vector2(cos(a0 + TAU / 3.0 - 0.55), sin(a0 + TAU / 3.0 - 0.55)) * s * 0.34]), colr)
func _draw_item(c: Vector2, s: float, bin_i: int, prod: int) -> void:
	var p: Dictionary = ITEMS[bin_i][prod]
	var colr: Color = p["color"]
	match str(p["shape"]):
		"bottle":
			rr(Rect2(c + Vector2(-s * 0.42, -s * 0.3), Vector2(s * 0.84, s * 1.25)), Color(colr, 0.75), s * 0.24)
			rr(Rect2(c + Vector2(-s * 0.18, -s * 0.85), Vector2(s * 0.36, s * 0.6)), Color(colr, 0.75), s * 0.1)
			rr(Rect2(c + Vector2(-s * 0.22, -s * 1.02), Vector2(s * 0.44, s * 0.22)), Color("#e63946"), s * 0.07)
			rr(Rect2(c + Vector2(-s * 0.42, s * 0.12), Vector2(s * 0.84, s * 0.42)), Color.WHITE, s * 0.05)
			_draw_recycle_symbol(c + Vector2(0, s * 0.33), s * 0.15, Color("#2a9d8f"))
		"tub":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.45), c + Vector2(s * 0.8, -s * 0.45),
				c + Vector2(s * 0.62, s * 0.75), c + Vector2(-s * 0.62, s * 0.75)]), colr)
			rr(Rect2(c + Vector2(-s * 0.88, -s * 0.68), Vector2(s * 1.76, s * 0.3)), colr.darkened(0.15), s * 0.12)
			draw_circle(c + Vector2(0, s * 0.18), s * 0.3, Color.WHITE)
			text_center("YUM", c + Vector2(0, s * 0.18), s * 0.3, colr.darkened(0.3), s * 1.1)
		"bag":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.55, -s * 0.25), c + Vector2(-s * 0.3, -s * 0.85), c + Vector2(-s * 0.05, -s * 0.45),
				c + Vector2(s * 0.2, -s * 0.9), c + Vector2(s * 0.5, -s * 0.3), c + Vector2(s * 0.72, s * 0.8),
				c + Vector2(-s * 0.72, s * 0.8)]), Color(colr, 0.8))
			_draw_recycle_symbol(c + Vector2(0, s * 0.25), s * 0.26, Color.WHITE)
		"brick":
			rr(Rect2(c + Vector2(-s * 0.9, -s * 0.35), Vector2(s * 1.8, s * 0.95)), colr, s * 0.1)
			for i in 4:
				var bx := c.x + (float(i) - 1.5) * s * 0.44
				rr(Rect2(bx - s * 0.16, c.y - s * 0.68, s * 0.32, s * 0.36), colr.lightened(0.15), s * 0.07)
			rr(Rect2(c + Vector2(-s * 0.9, s * 0.32), Vector2(s * 1.8, s * 0.28)), colr.darkened(0.2), s * 0.08)
		"jar":
			rr(Rect2(c + Vector2(-s * 0.58, -s * 0.55), Vector2(s * 1.16, s * 1.45)), Color(colr, 0.55), s * 0.2, Color(1, 1, 1, 0.8), 2)
			rr(Rect2(c + Vector2(-s * 0.62, -s * 0.85), Vector2(s * 1.24, s * 0.34)), Color("#e63946"), s * 0.1)
			rr(Rect2(c + Vector2(-s * 0.4, s * 0.05), Vector2(s * 0.8, s * 0.55)), Color("#fff3d6"), s * 0.08)
			draw_circle(c + Vector2(0, s * 0.32), s * 0.17, Color("#e63946"))
			rr(Rect2(c + Vector2(-s * 0.46, -s * 0.42), Vector2(s * 0.18, s * 1.1)), Color(1, 1, 1, 0.55), s * 0.08)
		"wine":
			rr(Rect2(c + Vector2(-s * 0.45, -s * 0.05), Vector2(s * 0.9, s * 1.0)), colr, s * 0.2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.45, s * 0.1), c + Vector2(-s * 0.16, -s * 0.75),
				c + Vector2(s * 0.16, -s * 0.75), c + Vector2(s * 0.45, s * 0.1)]), colr)
			rr(Rect2(c + Vector2(-s * 0.18, -s * 1.0), Vector2(s * 0.36, s * 0.3)), Color("#c9a86a"), s * 0.06)
			rr(Rect2(c + Vector2(-s * 0.32, s * 0.3), Vector2(s * 0.64, s * 0.45)), Color("#fff3d6"), s * 0.06)
		"bulb":
			draw_circle(c + Vector2(0, -s * 0.25), s * 0.68, Color(colr, 0.9))
			draw_circle(c + Vector2(-s * 0.24, -s * 0.48), s * 0.2, Color(1, 1, 1, 0.85))
			draw_line(c + Vector2(-s * 0.2, s * 0.3), c + Vector2(0, -s * 0.25), Color("#e6a817"), s * 0.09)
			draw_line(c + Vector2(s * 0.2, s * 0.3), c + Vector2(0, -s * 0.25), Color("#e6a817"), s * 0.09)
			for i in 3:
				rr(Rect2(c + Vector2(-s * 0.3, s * (0.38 + i * 0.2)), Vector2(s * 0.6, s * 0.14)), Color("#8d93a3"), s * 0.05)
		"shard":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.7, s * 0.8), c + Vector2(-s * 0.2, -s * 0.9), c + Vector2(s * 0.35, -s * 0.35),
				c + Vector2(s * 0.8, s * 0.55), c + Vector2(s * 0.1, s * 0.85)]), Color(colr, 0.8))
			draw_line(c + Vector2(-s * 0.2, -s * 0.9), c + Vector2(s * 0.1, s * 0.85), Color(1, 1, 1, 0.8), s * 0.08)
			draw_line(c + Vector2(-s * 0.55, s * 0.2), c + Vector2(s * 0.5, -s * 0.1), Color(1, 1, 1, 0.55), s * 0.07)
		"news":
			rr(Rect2(c + Vector2(-s * 0.78, -s * 0.85), Vector2(s * 1.56, s * 1.7)), colr, s * 0.06, Color("#b8c4ce"), 2)
			rr(Rect2(c + Vector2(-s * 0.62, -s * 0.7), Vector2(s * 1.24, s * 0.3)), Color("#334155"), s * 0.05)
			text_center("NEWS", c + Vector2(0, -s * 0.55), s * 0.3, Color.WHITE, s * 1.3)
			for i in 4:
				rr(Rect2(c + Vector2(-s * 0.62, -s * 0.22 + i * s * 0.26), Vector2(s * (1.24 - (i % 2) * 0.3), s * 0.13)), Color("#aebfd0"), s * 0.05)
		"box":
			rr(Rect2(c + Vector2(-s * 0.85, -s * 0.55), Vector2(s * 1.7, s * 1.35)), colr, s * 0.08, Color("#8a5a2b"), 2)
			draw_line(c + Vector2(-s * 0.85, -s * 0.18), c + Vector2(s * 0.85, -s * 0.18), Color("#8a5a2b"), s * 0.08)
			rr(Rect2(c + Vector2(-s * 0.14, -s * 0.55), Vector2(s * 0.28, s * 1.35)), Color(0.92, 0.85, 0.66, 0.8), s * 0.03)
			_draw_recycle_symbol(c + Vector2(s * 0.48, s * 0.42), s * 0.2, Color("#8a5a2b"))
		"envelope":
			rr(Rect2(c + Vector2(-s * 0.92, -s * 0.6), Vector2(s * 1.84, s * 1.2)), colr, s * 0.07, Color("#d8c9a8"), 2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.92, -s * 0.6), c + Vector2(s * 0.92, -s * 0.6), c + Vector2(0, s * 0.22)]), Color("#f0e2c4"))
			rr(Rect2(c + Vector2(s * 0.55, -s * 0.48), Vector2(s * 0.28, s * 0.34)), Color("#e63946"), s * 0.04)
		"magazine":
			rr(Rect2(c + Vector2(-s * 0.7, -s * 0.9), Vector2(s * 1.4, s * 1.8)), colr, s * 0.07)
			rr(Rect2(c + Vector2(-s * 0.7, -s * 0.9), Vector2(s * 0.22, s * 1.8)), colr.darkened(0.25), s * 0.05)
			draw_circle(c + Vector2(s * 0.1, -s * 0.1), s * 0.42, Color("#ffd60a"))
			text_center("★", c + Vector2(s * 0.1, -s * 0.1), s * 0.55, Color("#e63946"), s)
			rr(Rect2(c + Vector2(-s * 0.35, s * 0.48), Vector2(s * 0.9, s * 0.18)), Color.WHITE, s * 0.07)
		"can":
			rr(Rect2(c + Vector2(-s * 0.52, -s * 0.8), Vector2(s * 1.04, s * 1.65)), colr, s * 0.16)
			rr(Rect2(c + Vector2(-s * 0.52, -s * 0.8), Vector2(s * 1.04, s * 0.22)), Color("#8d93a3"), s * 0.1)
			for i in 3:
				draw_line(c + Vector2(-s * 0.52, -s * 0.25 + i * s * 0.42), c + Vector2(s * 0.52, -s * 0.25 + i * s * 0.42), Color("#aebfd0"), s * 0.09)
			rr(Rect2(c + Vector2(-s * 0.34, -s * 0.65), Vector2(s * 0.18, s * 1.35)), Color(1, 1, 1, 0.6), s * 0.08)
		"foil":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.95, -s * 0.35), c + Vector2(s * 0.95, -s * 0.35),
				c + Vector2(s * 0.7, s * 0.65), c + Vector2(-s * 0.7, s * 0.65)]), colr)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.72, -s * 0.28), c + Vector2(s * 0.72, -s * 0.28),
				c + Vector2(s * 0.52, s * 0.45), c + Vector2(-s * 0.52, s * 0.45)]), colr.darkened(0.18))
			for i in 4:
				draw_line(c + Vector2(-s * 0.6 + i * s * 0.4, -s * 0.2), c + Vector2(-s * 0.45 + i * s * 0.32, s * 0.4), Color(1, 1, 1, 0.65), s * 0.07)
		"spoon":
			draw_line(c + Vector2(s * 0.35, s * 0.15), c + Vector2(s * 0.75, s * 0.95), colr, s * 0.2)
			var pts := PackedVector2Array()
			for i in 17:
				var a := i * TAU / 16.0
				pts.append(c + Vector2(-s * 0.15, -s * 0.4) + Vector2(cos(a) * s * 0.5, sin(a) * s * 0.68))
			draw_colored_polygon(pts, colr)
			draw_circle(c + Vector2(-s * 0.3, -s * 0.62), s * 0.16, Color(1, 1, 1, 0.9))
		"cap":
			draw_circle(c, s * 0.78, colr)
			for i in 12:
				var a := i * TAU / 12.0
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.68, c + Vector2(cos(a), sin(a)) * s * 0.86, colr.darkened(0.2), s * 0.11)
			draw_circle(c, s * 0.52, colr.lightened(0.18))
			text_center("★", c, s * 0.62, Color.WHITE, s * 1.2)
		"core":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.55, -s * 0.55), c + Vector2(s * 0.55, -s * 0.55), c + Vector2(s * 0.3, -s * 0.05),
				c + Vector2(s * 0.55, s * 0.6), c + Vector2(-s * 0.55, s * 0.6), c + Vector2(-s * 0.3, -s * 0.05)]), Color("#fff3d6"))
			rr(Rect2(c + Vector2(-s * 0.58, -s * 0.82), Vector2(s * 1.16, s * 0.34)), colr, s * 0.16)
			rr(Rect2(c + Vector2(-s * 0.58, s * 0.52), Vector2(s * 1.16, s * 0.34)), colr, s * 0.16)
			draw_line(c + Vector2(0, -s * 0.82), c + Vector2(s * 0.2, -s * 1.12), Color("#6e4525"), s * 0.12)
			for o in [Vector2(-0.14, 0.02), Vector2(0.14, 0.02)]:
				draw_circle(c + o * s, s * 0.09, Color("#6e4525"))
		"peel":
			for i in 4:
				var a := -0.9 + i * 0.6
				draw_arc(c + Vector2(0, -s * 0.55), s * 0.95, PI / 2.0 + a - 0.5, PI / 2.0 + a + 0.12, 12, colr, s * 0.34)
			rr(Rect2(c + Vector2(-s * 0.14, -s * 1.0), Vector2(s * 0.28, s * 0.42)), Color("#8a6d1e"), s * 0.08)
		"egg":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.62, s * 0.75), c + Vector2(-s * 0.66, -s * 0.25), c + Vector2(-s * 0.3, -s * 0.05),
				c + Vector2(-s * 0.05, -s * 0.42), c + Vector2(s * 0.22, -s * 0.08), c + Vector2(s * 0.5, -s * 0.38),
				c + Vector2(s * 0.66, -s * 0.1), c + Vector2(s * 0.62, s * 0.75)]), colr)
			draw_arc(c + Vector2(0, s * 0.1), s * 0.62, 0.15, PI - 0.15, 18, Color("#e0cfa8"), s * 0.1)
		"leaves":
			for i in 5:
				var a := -1.1 + i * 0.55
				var tip := c + Vector2(sin(a) * s * 0.95, -cos(a) * s * 0.85)
				draw_line(c + Vector2(0, s * 0.75), tip, Color("#3d7a28"), s * 0.09)
				var pts2 := PackedVector2Array()
				for j in 13:
					var t := j * TAU / 12.0
					pts2.append(tip + Vector2(cos(t + a) * s * 0.42, sin(t + a) * s * 0.22))
				draw_colored_polygon(pts2, colr if i % 2 == 0 else Color("#7ac74f"))
		"battery":
			rr(Rect2(c + Vector2(-s * 0.42, -s * 0.72), Vector2(s * 0.84, s * 1.55)), Color("#334155"), s * 0.14)
			rr(Rect2(c + Vector2(-s * 0.42, -s * 0.72), Vector2(s * 0.84, s * 0.55)), colr, s * 0.12)
			rr(Rect2(c + Vector2(-s * 0.18, -s * 0.95), Vector2(s * 0.36, s * 0.26)), Color("#8d93a3"), s * 0.06)
			text_center("⚡", c + Vector2(0, s * 0.32), s * 0.72, Color("#ffd60a"), s * 1.1)
		"phone":
			rr(Rect2(c + Vector2(-s * 0.48, -s * 0.92), Vector2(s * 0.96, s * 1.85)), colr, s * 0.18)
			rr(Rect2(c + Vector2(-s * 0.36, -s * 0.72), Vector2(s * 0.72, s * 1.32)), Color("#38b6c9"), s * 0.08)
			draw_line(c + Vector2(-s * 0.3, -s * 0.6), c + Vector2(s * 0.25, s * 0.45), Color(1, 1, 1, 0.75), s * 0.09)
			draw_line(c + Vector2(s * 0.28, -s * 0.55), c + Vector2(-s * 0.1, s * 0.5), Color(1, 1, 1, 0.5), s * 0.07)
			draw_circle(c + Vector2(0, s * 0.76), s * 0.1, Color("#8d93a3"))
		"cable":
			draw_arc(c, s * 0.68, 0.4, TAU - 0.4, 28, colr, s * 0.22)
			draw_arc(c, s * 0.4, 1.2, TAU + 0.6, 22, colr.darkened(0.18), s * 0.2)
			rr(Rect2(c + Vector2(s * 0.45, -s * 0.95), Vector2(s * 0.34, s * 0.5)), Color("#334155"), s * 0.08)
			for px in [0.55, 0.72]:
				draw_line(c + Vector2(px * s, -s * 0.95), c + Vector2(px * s, -s * 1.18), Color("#c9d4dd"), s * 0.08)
		"circuit":
			rr(Rect2(c + Vector2(-s * 0.92, -s * 0.62), Vector2(s * 1.84, s * 1.24)), colr, s * 0.08)
			for i in 4:
				draw_line(c + Vector2(-s * 0.75, -s * 0.4 + i * s * 0.27), c + Vector2(s * 0.1, -s * 0.4 + i * s * 0.27), Color("#ffd60a"), s * 0.07)
				draw_circle(c + Vector2(s * 0.18, -s * 0.4 + i * s * 0.27), s * 0.08, Color("#ffd60a"))
			rr(Rect2(c + Vector2(s * 0.38, -s * 0.38), Vector2(s * 0.44, s * 0.76)), Color("#1a1a2e"), s * 0.05)
			for i in 4:
				draw_line(c + Vector2(s * 0.38, -s * 0.28 + i * s * 0.2), c + Vector2(s * 0.28, -s * 0.28 + i * s * 0.2), Color("#c9d4dd"), s * 0.06)
func draw_emblem(c: Vector2, r: float) -> void:
	# factory + conveyor + bins
	rr(Rect2(c + Vector2(-r * 1.05, -r * 0.55), Vector2(r * 1.15, r * 0.95)), Color("#2c5f4a"), r * 0.07)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.12, -r * 0.55), c + Vector2(-r * 0.48, -r * 1.05), c + Vector2(r * 0.16, -r * 0.55)]), Color("#1d4232"))
	rr(Rect2(c + Vector2(r * 0.28, -r * 1.0), Vector2(r * 0.3, r * 0.85)), Color("#8d93a3"), r * 0.05)
	for i in 3:
		draw_circle(c + Vector2(r * (0.43 + i * 0.14), -r * (1.12 + i * 0.13)), r * (0.13 + i * 0.045), Color(1, 1, 1, 0.75))
	_draw_recycle_symbol(c + Vector2(-r * 0.48, -r * 0.08), r * 0.3, Color("#2ee66b"))
	for i in 3:
		rr(Rect2(c + Vector2(-r * 0.92 + i * r * 0.34, r * 0.08), Vector2(r * 0.26, r * 0.26)), Color("#ffe27a"), r * 0.04)
	# conveyor
	rr(Rect2(c + Vector2(-r * 1.15, r * 0.48), Vector2(r * 2.3, r * 0.2)), Color("#334155"), r * 0.09)
	for i in 6:
		draw_circle(c + Vector2(-r * 0.95 + i * r * 0.38, r * 0.58), r * 0.075, Color("#aebfd0"))
	_draw_item(c + Vector2(-r * 0.72, r * 0.18), r * 0.26, 0, 0)
	_draw_item(c + Vector2(-r * 0.05, r * 0.18), r * 0.26, 2, 1)
	_draw_item(c + Vector2(r * 0.62, r * 0.18), r * 0.26, 5, 0)
	for i in 3:
		var bx := c.x + (float(i) - 1.0) * r * 0.72
		var bc: Color = BINS[i * 2]["color"]
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - r * 0.3, c.y + r * 0.78), Vector2(bx + r * 0.3, c.y + r * 0.78),
			Vector2(bx + r * 0.24, c.y + r * 1.18), Vector2(bx - r * 0.24, c.y + r * 1.18)]), bc)
		_draw_recycle_symbol(Vector2(bx, c.y + r * 0.98), r * 0.13, Color.WHITE)
func game_draw() -> void:
	hud("SCORE  " + str(score), "SORTED " + str(sorted_count) + "/" + str(quota))
	# strikes + speed + streak
	for i in 3:
		var sc := Vector2(margin() + 22.0 * S + i * 44.0 * S, top_y() + 94.0 * S)
		draw_circle(sc, 16.0 * S, Color("#ff4757") if i < strikes else Color(1, 1, 1, 0.22))
		text_center("✗", sc, 23.0 * S, Color.WHITE, 38.0 * S)
	chip(Rect2(margin() + 150.0 * S, top_y() + 72.0 * S, 250.0 * S, 46.0 * S),
		"BELT " + str(int(belt_speed)) + " km/h", 25.0)
	if streak >= 3:
		chip(Rect2(W - margin() - 210.0 * S, top_y() + 72.0 * S, 210.0 * S, 46.0 * S), "STREAK x" + str(streak), 25.0)
	# fact banner
	if fact_t > 0.0 and fact_text != "":
		var fb := Rect2(margin(), top_y() + 128.0 * S, W - 2.0 * margin(), 56.0 * S)
		rr(fb, Color(0, 0, 0, 0.45 * clampf(fact_t, 0.0, 1.0)), 16.0 * S, Color(col("accent"), 0.6), 2)
		text_center(fact_text, fb.get_center(), 24.0 * S, Color(1, 1, 1, clampf(fact_t, 0.0, 1.0)), fb.size.x - 24.0 * S)
	# chute where items enter + incinerator at end
	var by := _belt_y()
	var chute := Rect2(-10.0 * S, by - 215.0 * S, 130.0 * S, 150.0 * S)
	rr(chute, Color("#2c5f4a"), 14.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("IN", chute.get_center() + Vector2(6, -34) * S, 26.0 * S, Color.WHITE, 110.0 * S)
	_draw_recycle_symbol(chute.get_center() + Vector2(6, 16) * S, 26.0 * S, col("accent"))
	var inc := Rect2(W - 118.0 * S, by - 215.0 * S, 128.0 * S, 150.0 * S)
	rr(inc, Color("#5e2430"), 14.0 * S, Color("#ff7b1c"), 2)
	text_center("🔥", inc.get_center() + Vector2(0, -30) * S, 40.0 * S, Color.WHITE, 110.0 * S)
	text_center("BURNER", inc.get_center() + Vector2(0, 16) * S, 21.0 * S, Color("#ffb3a0"), 118.0 * S)
	for i in 4:
		var fx := inc.position.x + 22.0 * S + i * 28.0 * S
		var fh := (26.0 + 12.0 * sin(time * 10.0 + i * 1.9)) * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(fx - 11.0 * S, inc.position.y + inc.size.y - 8.0 * S),
			Vector2(fx, inc.position.y + inc.size.y - 8.0 * S - fh),
			Vector2(fx + 11.0 * S, inc.position.y + inc.size.y - 8.0 * S)]),
			Color("#ff7b1c") if i % 2 == 0 else Color("#ffd60a"))
	# conveyor belt
	var belt_rect := Rect2(-10.0 * S, by - 34.0 * S, W + 20.0 * S, 62.0 * S)
	rr(belt_rect, Color("#232a35"), 10.0 * S)
	rr(Rect2(belt_rect.position, Vector2(belt_rect.size.x, 14.0 * S)), Color("#3a4656"), 7.0 * S)
	var stripe_x := -belt_offset
	while stripe_x < W:
		draw_line(Vector2(stripe_x, by + 22.0 * S), Vector2(stripe_x + 30.0 * S, by - 28.0 * S), Color(1, 1, 1, 0.13), 9.0 * S)
		stripe_x += 64.0 * S
	for i in 9:
		var rx := 36.0 * S + i * (W - 72.0 * S) / 8.0
		draw_circle(Vector2(rx, by + 14.0 * S), 13.0 * S, Color("#4a586c"))
		draw_circle(Vector2(rx, by + 14.0 * S), 5.0 * S, Color("#aebfd0"))
	# legs
	for lx in [0.14, 0.5, 0.86]:
		rr(Rect2(W * lx - 12.0 * S, by + 28.0 * S, 24.0 * S, 74.0 * S), Color("#2c3644"), 6.0 * S)
	# belt items
	for i in belt.size():
		var it: Dictionary = belt[i]
		if dragging and i == selected:
			continue
		var pos := _item_pos(it)
		draw_circle(pos + Vector2(0, 40) * S, 34.0 * S, Color(0, 0, 0, 0.3))
		if i == selected:
			draw_arc(pos, 56.0 * S + sin(time * 6.0) * 4.0 * S, 0, TAU, 32, col("accent2"), 5.0 * S)
		_draw_item(pos, 38.0 * S, int(it["bin"]), int(it["prod"]))
		if i == selected:
			text_center(str(ITEMS[int(it["bin"])][int(it["prod"])]["name"]), pos + Vector2(0, -74) * S,
				26.0 * S, Color.WHITE, 260.0 * S)
	# bins
	text_center("— DROP INTO THE RIGHT BIN —", Vector2(W * 0.5, bottom_y() - 310.0 * S),
		23.0 * S, Color(1, 1, 1, 0.85), W - 80.0 * S)
	for b in bin_count:
		var rect := _bin_rect(b)
		var bc: Color = BINS[b]["color"]
		var bg := Color(0, 0, 0, 0.32)
		if b == wrong_bin and wrong_t > 0.0:
			bg = bg.lerp(Color("#ff4757"), wrong_t * 0.85)
		var is_target := selected >= 0 and selected < belt.size() and int(belt[selected]["bin"]) == b
		_btn("bin_" + str(b), rect, bg)
		if dragging and is_target:
			rr(rect.grow(3.0 * S + sin(time * 6.0) * 2.0 * S), Color(0, 0, 0, 0), 18.0 * S, Color("#2ee66b"), 4)
		# bin body (trapezoid)
		var body := PackedVector2Array([
			rect.position + Vector2(8, 58) * S, rect.position + Vector2(rect.size.x - 8.0 * S, 58.0 * S),
			rect.position + Vector2(rect.size.x - 20.0 * S, rect.size.y - 10.0 * S),
			rect.position + Vector2(20, rect.size.y - 10.0 * S)])
		draw_colored_polygon(body, bc)
		draw_colored_polygon(PackedVector2Array([
			rect.position + Vector2(8, 58) * S, rect.position + Vector2(rect.size.x * 0.42, 58.0 * S),
			rect.position + Vector2(rect.size.x * 0.42, rect.size.y - 10.0 * S),
			rect.position + Vector2(20, rect.size.y - 10.0 * S)]), bc.lightened(0.16))
		rr(Rect2(rect.position + Vector2(2, 44) * S, Vector2(rect.size.x - 4.0 * S, 22.0 * S)), bc.darkened(0.22), 9.0 * S)
		# contents level
		var fill := clampf(float(bin_counts[b]) / 8.0, 0.0, 1.0)
		if fill > 0.0:
			var fh2 := (rect.size.y - 84.0 * S) * fill
			rr(Rect2(rect.position.x + 22.0 * S, rect.position.y + rect.size.y - 14.0 * S - fh2,
				rect.size.x - 44.0 * S, fh2), Color(1, 1, 1, 0.28), 8.0 * S)
		_draw_recycle_symbol(rect.get_center() + Vector2(0, 34) * S, 25.0 * S, Color.WHITE)
		_draw_item(rect.position + Vector2(rect.size.x * 0.5, 24.0 * S), 19.0 * S, b, 0)
		text_center(str(b + 1) + " " + str(BINS[b]["name"]), rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 24.0 * S),
			23.0 * S if bin_count <= 5 else 20.0 * S, Color.WHITE, rect.size.x + 16.0 * S)
		if b == 5:
			text_center("⚠ HAZARD", rect.position + Vector2(rect.size.x * 0.5, 84.0 * S), 18.0 * S, Color.WHITE, rect.size.x + 10.0 * S)
	for f in fly:
		var t := float(f["t"])
		var pos := Vector2(f["from"]).lerp(Vector2(f["to"]), t)
		pos.y -= sin(t * PI) * 80.0 * S
		_draw_item(pos, 34.0 * S * (1.0 - t * 0.4), int(f["bin"]), int(f["prod"]))
	if dragging and selected >= 0 and selected < belt.size():
		var it2: Dictionary = belt[selected]
		draw_circle(drag_pos, 54.0 * S, Color(1, 1, 1, 0.92))
		draw_arc(drag_pos, 54.0 * S, 0, TAU, 32, Color(BINS[int(it2["bin"])]["color"]), 5.0 * S)
		_draw_item(drag_pos, 38.0 * S, int(it2["bin"]), int(it2["prod"]))
		text_center(str(ITEMS[int(it2["bin"])][int(it2["prod"])]["name"]), drag_pos + Vector2(0, -76) * S,
			27.0 * S, Color.WHITE, 280.0 * S)
