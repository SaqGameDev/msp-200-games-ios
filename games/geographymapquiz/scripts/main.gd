extends "res://scripts/framework.gd"
# Geography Map Quiz (landscape) — tap where the named country is on a
# stylised world map drawn from simplified continent polygons. Capital
# questions are mixed in. Scoring is distance-based: the closer your tap
# to the country's true spot, the more points. 10 rounds, 3 lives, timer.

# [country, capital, x, y] — x/y normalised map position (approx. true spot)
const PLACES := [
	["Canada", "Ottawa", 0.175, 0.20], ["United States", "Washington, D.C.", 0.195, 0.325],
	["Mexico", "Mexico City", 0.160, 0.445], ["Brazil", "Brasilia", 0.325, 0.645],
	["Argentina", "Buenos Aires", 0.285, 0.815], ["Peru", "Lima", 0.255, 0.655],
	["Chile", "Santiago", 0.262, 0.825], ["Iceland", "Reykjavik", 0.420, 0.150],
	["United Kingdom", "London", 0.455, 0.215], ["France", "Paris", 0.475, 0.270],
	["Spain", "Madrid", 0.455, 0.315], ["Germany", "Berlin", 0.500, 0.255],
	["Italy", "Rome", 0.515, 0.315], ["Sweden", "Stockholm", 0.505, 0.170],
	["Poland", "Warsaw", 0.525, 0.245], ["Egypt", "Cairo", 0.555, 0.385],
	["Nigeria", "Abuja", 0.485, 0.520], ["Kenya", "Nairobi", 0.580, 0.580],
	["South Africa", "Pretoria", 0.545, 0.770], ["Russia", "Moscow", 0.690, 0.170],
	["Turkey", "Ankara", 0.565, 0.325], ["Saudi Arabia", "Riyadh", 0.600, 0.405],
	["Iran", "Tehran", 0.625, 0.360], ["India", "New Delhi", 0.680, 0.440],
	["China", "Beijing", 0.760, 0.340], ["Japan", "Tokyo", 0.865, 0.320],
	["Thailand", "Bangkok", 0.745, 0.480], ["Indonesia", "Jakarta", 0.790, 0.605],
	["Australia", "Canberra", 0.845, 0.760], ["New Zealand", "Wellington", 0.930, 0.885],
]

# Simplified continent outlines in the same normalised space.
const LAND := [
	# North America
	[Vector2(0.03, 0.30), Vector2(0.07, 0.17), Vector2(0.15, 0.10), Vector2(0.23, 0.11), Vector2(0.285, 0.17), Vector2(0.275, 0.25), Vector2(0.245, 0.29), Vector2(0.255, 0.35), Vector2(0.22, 0.39), Vector2(0.20, 0.45), Vector2(0.17, 0.485), Vector2(0.135, 0.42), Vector2(0.09, 0.38), Vector2(0.05, 0.35)],
	# Greenland
	[Vector2(0.30, 0.13), Vector2(0.345, 0.095), Vector2(0.365, 0.145), Vector2(0.325, 0.195), Vector2(0.30, 0.17)],
	# South America
	[Vector2(0.235, 0.52), Vector2(0.295, 0.50), Vector2(0.355, 0.555), Vector2(0.37, 0.645), Vector2(0.335, 0.74), Vector2(0.305, 0.86), Vector2(0.275, 0.905), Vector2(0.25, 0.78), Vector2(0.228, 0.635)],
	# Europe (mainland)
	[Vector2(0.435, 0.30), Vector2(0.44, 0.23), Vector2(0.465, 0.17), Vector2(0.495, 0.115), Vector2(0.535, 0.135), Vector2(0.55, 0.20), Vector2(0.53, 0.26), Vector2(0.545, 0.305), Vector2(0.515, 0.345), Vector2(0.495, 0.30), Vector2(0.475, 0.345), Vector2(0.45, 0.335)],
	# Britain + Ireland
	[Vector2(0.445, 0.245), Vector2(0.455, 0.185), Vector2(0.468, 0.175), Vector2(0.466, 0.24), Vector2(0.455, 0.26)],
	[Vector2(0.428, 0.225), Vector2(0.44, 0.21), Vector2(0.442, 0.24), Vector2(0.43, 0.245)],
	# Iceland
	[Vector2(0.408, 0.16), Vector2(0.422, 0.135), Vector2(0.435, 0.15), Vector2(0.425, 0.17), Vector2(0.41, 0.17)],
	# Africa
	[Vector2(0.44, 0.405), Vector2(0.50, 0.365), Vector2(0.565, 0.37), Vector2(0.61, 0.43), Vector2(0.60, 0.52), Vector2(0.575, 0.64), Vector2(0.55, 0.78), Vector2(0.515, 0.845), Vector2(0.485, 0.74), Vector2(0.45, 0.60), Vector2(0.43, 0.485)],
	# Madagascar
	[Vector2(0.60, 0.68), Vector2(0.615, 0.70), Vector2(0.605, 0.79), Vector2(0.592, 0.76)],
	# Asia (mainland mass)
	[Vector2(0.55, 0.24), Vector2(0.615, 0.13), Vector2(0.735, 0.085), Vector2(0.855, 0.115), Vector2(0.90, 0.20), Vector2(0.865, 0.275), Vector2(0.885, 0.335), Vector2(0.835, 0.365), Vector2(0.80, 0.44), Vector2(0.755, 0.435), Vector2(0.715, 0.40), Vector2(0.645, 0.40), Vector2(0.595, 0.425), Vector2(0.56, 0.345), Vector2(0.545, 0.285)],
	# India triangle
	[Vector2(0.645, 0.40), Vector2(0.715, 0.40), Vector2(0.68, 0.535)],
	# South-east Asia
	[Vector2(0.735, 0.44), Vector2(0.775, 0.455), Vector2(0.76, 0.575), Vector2(0.732, 0.52)],
	# Arabia
	[Vector2(0.575, 0.36), Vector2(0.625, 0.375), Vector2(0.62, 0.46), Vector2(0.58, 0.445)],
	# Japan (island chain)
	[Vector2(0.85, 0.36), Vector2(0.862, 0.31), Vector2(0.878, 0.27), Vector2(0.888, 0.285), Vector2(0.872, 0.345), Vector2(0.858, 0.375)],
	# Indonesia islands
	[Vector2(0.745, 0.585), Vector2(0.775, 0.575), Vector2(0.785, 0.60), Vector2(0.755, 0.615)],
	[Vector2(0.795, 0.565), Vector2(0.83, 0.565), Vector2(0.835, 0.595), Vector2(0.80, 0.60)],
	[Vector2(0.845, 0.585), Vector2(0.885, 0.585), Vector2(0.885, 0.61), Vector2(0.85, 0.61)],
	# Australia
	[Vector2(0.79, 0.705), Vector2(0.855, 0.66), Vector2(0.91, 0.70), Vector2(0.90, 0.80), Vector2(0.84, 0.845), Vector2(0.79, 0.80)],
	# New Zealand
	[Vector2(0.918, 0.845), Vector2(0.932, 0.835), Vector2(0.93, 0.875), Vector2(0.918, 0.88)],
	[Vector2(0.928, 0.885), Vector2(0.942, 0.88), Vector2(0.94, 0.92), Vector2(0.93, 0.915)],
]

const ROUNDS := 10
var order: Array = []
var q_index: int = 0
var ask_capital: bool = false
var phase: String = "ask" # ask -> reveal
var tap_pos := Vector2(-1, -1) # normalised
var tap_dist: float = 0.0 # pixels at S=1
var tap_gain: int = 0
var reveal_timer: float = 0.0
var time_left: float = 20.0
var time_total: float = 20.0
var lives: int = 3
var streak: int = 0
var hits: int = 0
var total_score: int = 0
var finished: bool = false

func config() -> Dictionary:
	return {
		"title": "Geography Map Quiz",
		"tagline": "Tap the country on the world map — closer tap, bigger points!",
		"howto": "Read the prompt, then tap where that country sits on the world map. Some rounds name the capital city instead — tap the country it belongs to.\n\nScoring is by distance: a spot-on tap earns the most, a near miss earns less, and a wild guess costs one of your 3 lives. Answer all 10 rounds to clear the level.\n\nLater levels shrink the scoring rings and the timer.",
		"seed": 12747, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#0b3d66"), "bg_bottom": Color("#117a8b"), "accent": Color("#ffb703"), "accent2": Color("#2ee66b"), "panel": Color("#0e4a6e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# globe with a map pin
	draw_circle(c, r * 0.92, Color("#1d7fb8"))
	draw_circle(c, r * 0.92, Color(0, 0, 0, 0))
	for lat in [-0.45, 0.0, 0.45]:
		var half := sqrt(maxf(0.0, 1.0 - lat * lat)) * r * 0.92
		draw_line(c + Vector2(-half, lat * r * 0.92), c + Vector2(half, lat * r * 0.92), Color(1, 1, 1, 0.35), r * 0.045)
	for lon in [-0.55, 0.0, 0.55]:
		var pts := PackedVector2Array()
		for i in 17:
			var a := -PI / 2.0 + i * PI / 16.0
			pts.append(c + Vector2(cos(a) * lon * r * 0.92, sin(a) * r * 0.92))
		draw_polyline(pts, Color(1, 1, 1, 0.35), r * 0.045)
	# blobby continents
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.3, Color("#3fae5a"))
	draw_circle(c + Vector2(-r * 0.25, r * 0.28), r * 0.22, Color("#3fae5a"))
	draw_circle(c + Vector2(r * 0.35, -r * 0.18), r * 0.34, Color("#57b96a"))
	draw_circle(c + Vector2(r * 0.3, r * 0.42), r * 0.2, Color("#e0c06a"))
	# pin
	var pin := c + Vector2(r * 0.28, -r * 0.72)
	draw_colored_polygon(PackedVector2Array([pin + Vector2(-r * 0.2, r * 0.1), pin + Vector2(r * 0.2, r * 0.1), pin + Vector2(0, r * 0.52)]), Color("#ff5964"))
	draw_circle(pin, r * 0.27, Color("#ff5964"))
	draw_circle(pin, r * 0.13, Color.WHITE)

func _map_rect() -> Rect2:
	var top := top_y() + 128.0 * S
	return Rect2(margin(), top, W - 2.0 * margin(), bottom_y() - top - 6.0 * S)

func _to_px(n: Vector2) -> Vector2:
	var r := _map_rect()
	return r.position + Vector2(n.x * r.size.x, n.y * r.size.y)

func _target() -> Array:
	return PLACES[int(order[q_index % order.size()])]

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	order.clear()
	for i in PLACES.size():
		order.append(i)
	order.shuffle()
	q_index = 0
	lives = 3
	streak = 0
	hits = 0
	finished = false
	_load_round()
	set_hint("Tap the map where the country belongs!")

func setup_demo() -> void:
	total_score = 720
	score = 720
	q_index = 4
	streak = 3
	hits = 4
	lives = 3
	order = [9, 23, 3, 17, 9, 0, 24, 18, 28, 11] # current = France
	ask_capital = true
	phase = "reveal"
	var t := _target()
	tap_pos = Vector2(float(t[2]) + 0.012, float(t[3]) + 0.02)
	tap_dist = 26.0
	tap_gain = 185
	reveal_timer = 2.2
	time_total = 20.0
	time_left = 13.0

func _load_round() -> void:
	phase = "ask"
	tap_pos = Vector2(-1, -1)
	ask_capital = (q_index % 3 == 2) # every third round asks by capital
	time_total = maxf(11.0, 21.0 - float(level))
	time_left = time_total

func _ring_scale() -> float:
	return maxf(0.62, 1.0 - 0.08 * float(level - 1))

func game_update(delta: float) -> void:
	if finished:
		return
	if phase == "reveal":
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_next_round()
	elif phase == "ask":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_answer(Vector2(-1, -1))

func game_press(pos: Vector2) -> void:
	if finished or phase != "ask":
		return
	var r := _map_rect()
	if not r.has_point(pos):
		return
	_answer(Vector2((pos.x - r.position.x) / r.size.x, (pos.y - r.position.y) / r.size.y))

func _answer(npos: Vector2) -> void:
	if phase != "ask" or finished:
		return
	phase = "reveal"
	reveal_timer = 2.0
	tap_pos = npos
	var t := _target()
	var tp := _to_px(Vector2(float(t[2]), float(t[3])))
	if npos.x < 0.0:
		tap_dist = 9999.0
	else:
		tap_dist = _to_px(npos).distance_to(tp) / S
	var rs := _ring_scale()
	if tap_dist <= 55.0 * rs:
		tap_gain = 200
	elif tap_dist <= 115.0 * rs:
		tap_gain = 150
	elif tap_dist <= 190.0 * rs:
		tap_gain = 100
	elif tap_dist <= 275.0 * rs:
		tap_gain = 50
	else:
		tap_gain = 0
	if tap_gain > 0:
		streak += 1
		hits += 1
		tap_gain += int(time_left) * 3 + (streak - 1) * 15
		total_score += tap_gain
		score = total_score
		play_sfx("match", 1.05 + float(streak) * 0.04)
		burst(tp, col("accent"), 18, 280.0)
		floater(tp + Vector2(0, -46.0 * S), "+" + str(tap_gain), col("accent"))
		if tap_dist <= 55.0 * rs:
			set_hint("Spot on! " + str(t[0]) + " — capital " + str(t[1]))
		else:
			set_hint("Close! That pin is " + str(t[0]) + " (" + str(t[1]) + ")")
	else:
		streak = 0
		lives -= 1
		add_shake(7.0)
		play_sfx("hit", 0.85)
		if npos.x < 0.0:
			set_hint("Time's up! " + str(t[0]) + " is at the pin.")
		else:
			set_hint("Too far — " + str(t[0]) + " (" + str(t[1]) + ") is at the pin.")

func _next_round() -> void:
	if lives <= 0:
		finished = true
		finish_game(false, "The expedition ran out of lives on round " + str(q_index + 1) + " with " + str(hits) + " countries found. The atlas awaits a rematch!", "Lost at Sea")
		return
	q_index += 1
	if q_index >= ROUNDS:
		finished = true
		var bonus := lives * 120
		total_score += bonus
		score = total_score
		finish_game(true, str(hits) + " of " + str(ROUNDS) + " countries pinpointed, +" + str(bonus) + " lives bonus. A true cartographer!", "World Explorer!")
		return
	_load_round()

func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
	draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)

func _draw_pin(p: Vector2, color: Color, scale_r: float = 1.0) -> void:
	var bob := sin(time * 4.0) * 4.0 * S
	var c := p + Vector2(0, -34.0 * S * scale_r + bob)
	draw_circle(p, 7.0 * S, Color(0, 0, 0, 0.35))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-15.0, 8.0) * S * scale_r, c + Vector2(15.0, 8.0) * S * scale_r, p + Vector2(0, bob * 0.4)]), color)
	draw_circle(c, 19.0 * S * scale_r, color)
	draw_circle(c, 19.0 * S * scale_r, Color(0, 0, 0, 0))
	draw_arc(c, 19.0 * S * scale_r, 0, TAU, 28, Color.WHITE, 3.0 * S)
	draw_circle(c, 8.0 * S * scale_r, Color.WHITE)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# prompt banner + lives/streak/round/timer
	var by := top_y() + 86.0 * S
	var t := _target()
	var prompt := ""
	if ask_capital:
		prompt = "Tap the country whose capital is " + str(t[1])
	else:
		prompt = "Tap:  " + str(t[0])
	var bw := minf(720.0 * S, W - 560.0 * S)
	rr(Rect2(W / 2.0 - bw / 2.0, by - 30.0 * S, bw, 60.0 * S), Color(col("panel"), 0.95), 18.0 * S, col("accent"), 2)
	text_center(prompt, Vector2(W / 2.0, by), 34.0 * S, Color.WHITE, bw - 24.0 * S)
	for i in 3:
		_draw_heart(Vector2(margin() + 28.0 * S + i * 50.0 * S, by), 21.0 * S, Color("#ff5964") if i < lives else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(margin() + 168.0 * S, by - 25.0 * S, 190.0 * S, 50.0 * S), "STREAK x" + str(streak), 25.0)
	chip(Rect2(W - margin() - 330.0 * S, by - 25.0 * S, 200.0 * S, 50.0 * S), "ROUND " + str(mini(q_index + 1, ROUNDS)) + "/" + str(ROUNDS), 25.0)
	# timer pill
	var tf := clampf(time_left / time_total, 0.0, 1.0)
	var tc := Color("#2ee66b") if tf > 0.4 else (col("accent") if tf > 0.2 else Color("#ff5964"))
	var tbar := Rect2(W - margin() - 118.0 * S, by - 25.0 * S, 118.0 * S, 50.0 * S)
	rr(tbar, Color(0, 0, 0, 0.4), 25.0 * S)
	if phase == "ask":
		rr(Rect2(tbar.position, Vector2(tbar.size.x * tf, tbar.size.y)), tc, 25.0 * S)
	text_center(str(int(ceil(time_left))) + "s", tbar.get_center(), 27.0 * S, Color.WHITE, tbar.size.x)
	_draw_map()
	# progress dots over the ocean, bottom-left of map
	var mr := _map_rect()
	for i in ROUNDS:
		var c := Vector2(mr.position.x + 26.0 * S + i * 30.0 * S, mr.end.y - 24.0 * S)
		var cc := col("accent") if i < q_index else (Color.WHITE if i == q_index else Color(1, 1, 1, 0.3))
		draw_circle(c, 9.0 * S if i == q_index else 7.0 * S, cc)

func _draw_map() -> void:
	var r := _map_rect()
	rr(r, Color("#155e8a"), 22.0 * S, Color(1, 1, 1, 0.35), 2)
	# graticule
	for i in range(1, 12):
		var x := r.position.x + r.size.x * float(i) / 12.0
		draw_line(Vector2(x, r.position.y + 8.0 * S), Vector2(x, r.end.y - 8.0 * S), Color(1, 1, 1, 0.10), 2.0 * S)
	for i in range(1, 6):
		var y := r.position.y + r.size.y * float(i) / 6.0
		draw_line(Vector2(r.position.x + 8.0 * S, y), Vector2(r.end.x - 8.0 * S, y), Color(1, 1, 1, 0.10), 2.0 * S)
	# equator + ocean labels
	var eq := r.position.y + r.size.y * 0.545
	draw_line(Vector2(r.position.x + 8.0 * S, eq), Vector2(r.end.x - 8.0 * S, eq), Color(1, 1, 1, 0.22), 2.0 * S)
	text_center("PACIFIC OCEAN", _to_px(Vector2(0.065, 0.62)), 22.0 * S, Color(1, 1, 1, 0.4), 300.0 * S)
	text_center("ATLANTIC OCEAN", _to_px(Vector2(0.375, 0.60)), 22.0 * S, Color(1, 1, 1, 0.4), 300.0 * S)
	text_center("INDIAN OCEAN", _to_px(Vector2(0.665, 0.68)), 22.0 * S, Color(1, 1, 1, 0.4), 300.0 * S)
	# land masses
	var land_cols := [Color("#4caf6d"), Color("#e8f2f2"), Color("#57b96a"), Color("#6ab86a"), Color("#6ab86a"), Color("#6ab86a"), Color("#cfe8d8"), Color("#e0c06a"), Color("#d9b45c"), Color("#7ab86a"), Color("#8fbf6a"), Color("#7ab86a"), Color("#e0c06a"), Color("#6ab86a"), Color("#57b96a"), Color("#57b96a"), Color("#57b96a"), Color("#d9a45c"), Color("#6ab86a"), Color("#6ab86a")]
	for li in LAND.size():
		var pts := PackedVector2Array()
		for p in LAND[li]:
			pts.append(_to_px(Vector2(p)))
		draw_colored_polygon(pts, land_cols[li % land_cols.size()])
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color("#1d5c38", 0.8), 2.5 * S)
	# faint hint dots on level 1 only (every country spot, unlabelled)
	if level <= 1 and phase == "ask":
		for p in PLACES:
			draw_circle(_to_px(Vector2(float(p[2]), float(p[3]))), 4.0 * S, Color(1, 1, 1, 0.45))
	# compass rose
	var comp := Vector2(r.end.x - 58.0 * S, r.position.y + 58.0 * S)
	draw_circle(comp, 34.0 * S, Color(0, 0, 0, 0.25))
	for i in 4:
		var a := i * PI / 2.0 - PI / 2.0
		draw_colored_polygon(PackedVector2Array([comp + Vector2(cos(a), sin(a)) * 30.0 * S, comp + Vector2(cos(a + 2.6), sin(a + 2.6)) * 10.0 * S, comp + Vector2(cos(a - 2.6), sin(a - 2.6)) * 10.0 * S]), col("accent") if i == 0 else Color(1, 1, 1, 0.75))
	text_center("N", comp + Vector2(0, -44.0 * S), 24.0 * S, Color.WHITE, 50.0 * S)
	# reveal: rings, your tap, true pin, label
	if phase == "reveal":
		var t := _target()
		var tp := _to_px(Vector2(float(t[2]), float(t[3])))
		var rs := _ring_scale()
		for ring in [275.0, 190.0, 115.0, 55.0]:
			draw_arc(tp, ring * rs * S, 0, TAU, 48, Color(1, 1, 1, 0.28), 2.0 * S)
		if tap_pos.x >= 0.0:
			var yp := _to_px(tap_pos)
			draw_line(yp, tp, Color.WHITE, 3.0 * S)
			draw_circle(yp, 13.0 * S, Color("#38e1ff"))
			draw_arc(yp, 13.0 * S, 0, TAU, 24, Color.WHITE, 3.0 * S)
			text_center("YOU", yp + Vector2(0, 34.0 * S), 22.0 * S, Color.WHITE, 90.0 * S)
		_draw_pin(tp, Color("#ff5964") if tap_gain == 0 else Color("#2ee66b"))
		var label := str(t[0]) + "  •  " + str(t[1])
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(27.0 * S)).x + 44.0 * S
		var lx := clampf(tp.x - lw / 2.0, r.position.x + 10.0 * S, r.end.x - lw - 10.0 * S)
		var ly := tp.y - 118.0 * S
		if ly < r.position.y + 12.0 * S:
			ly = tp.y + 52.0 * S
		rr(Rect2(lx, ly, lw, 50.0 * S), Color(0, 0, 0, 0.62), 16.0 * S, Color(1, 1, 1, 0.4), 2)
		text_center(label, Vector2(lx + lw / 2.0, ly + 25.0 * S), 27.0 * S, Color.WHITE, lw)
