extends "res://scripts/framework.gd"
# Flags of the World Quiz — 43 flags drawn procedurally in code (stripes,
# Nordic crosses, discs, crescents, stars, cantons...). Two modes alternate:
# name the flag shown, or pick the flag for the named country. Region
# progress, streaks, 3 lives, 12 rounds per level.

# [country, region, pattern, colour1, colour2, colour3, colour4]
const FLAGS := [
	["Germany", "Europe", "h3", "#000000", "#dd0000", "#ffcc00", ""],
	["Netherlands", "Europe", "h3", "#ae1c28", "#ffffff", "#21468b", ""],
	["France", "Europe", "v3", "#0055a4", "#ffffff", "#ef4135", ""],
	["Italy", "Europe", "v3", "#009246", "#ffffff", "#ce2b37", ""],
	["Spain", "Europe", "h121", "#aa151b", "#f1bf00", "#7a0f14", ""],
	["Sweden", "Europe", "nordic", "#006aa7", "#fecc00", "", ""],
	["Norway", "Europe", "nordic", "#ba0c2f", "#ffffff", "#00205b", ""],
	["Finland", "Europe", "nordic", "#ffffff", "#002f6c", "", ""],
	["Denmark", "Europe", "nordic", "#c8102e", "#ffffff", "", ""],
	["Iceland", "Europe", "nordic", "#02529c", "#ffffff", "#dc1e35", ""],
	["Switzerland", "Europe", "cross", "#da291c", "#ffffff", "", ""],
	["Greece", "Europe", "greece", "#0d5eaf", "#ffffff", "", ""],
	["Poland", "Europe", "h2", "#ffffff", "#dc143c", "", ""],
	["Ukraine", "Europe", "h2", "#005bbb", "#ffd500", "", ""],
	["Ireland", "Europe", "v3", "#169b62", "#ffffff", "#ff883e", ""],
	["Belgium", "Europe", "v3", "#000000", "#fdda24", "#ef3340", ""],
	["Portugal", "Europe", "portugal", "#046a38", "#da291c", "#ffe900", ""],
	["Japan", "Asia", "disc", "#ffffff", "#bc002d", "", ""],
	["India", "Asia", "india", "#ff9933", "#ffffff", "#138808", "#000080"],
	["China", "Asia", "china", "#de2910", "#ffde00", "", ""],
	["Turkey", "Asia", "crescent", "#e30a17", "#ffffff", "", ""],
	["Pakistan", "Asia", "pakistan", "#01411c", "#ffffff", "", ""],
	["South Korea", "Asia", "korea", "#ffffff", "#cd2e3a", "#0047a0", "#111111"],
	["Thailand", "Asia", "thailand", "#a51931", "#ffffff", "#2d2a4a", ""],
	["Vietnam", "Asia", "star", "#da251d", "#ffff00", "", ""],
	["Bangladesh", "Asia", "discoff", "#006a4e", "#f42a41", "", ""],
	["Indonesia", "Asia", "h2", "#e70011", "#ffffff", "", ""],
	["Philippines", "Asia", "philippines", "#0038a8", "#ce1126", "#ffffff", "#fcd116"],
	["United States", "Americas", "usa", "#b22234", "#ffffff", "#3c3b6e", ""],
	["Canada", "Americas", "canada", "#ff0000", "#ffffff", "", ""],
	["Mexico", "Americas", "mexico", "#006847", "#ffffff", "#ce1126", "#8a6d3b"],
	["Brazil", "Americas", "brazil", "#009c3b", "#ffdf00", "#002776", "#ffffff"],
	["Argentina", "Americas", "h3disc", "#74acdf", "#ffffff", "#74acdf", "#f6b40e"],
	["Cuba", "Americas", "cuba", "#002a8f", "#ffffff", "#cf142b", ""],
	["Jamaica", "Americas", "jamaica", "#009b3a", "#000000", "#fed100", ""],
	["Colombia", "Americas", "h211", "#fcd116", "#003893", "#ce1126", ""],
	["Peru", "Americas", "v3", "#d91023", "#ffffff", "#d91023", ""],
	["Egypt", "Africa+", "h3emblem", "#ce1126", "#ffffff", "#000000", "#c09300"],
	["South Africa", "Africa+", "southafrica", "#e03c31", "#001489", "#007749", "#000000"],
	["Australia", "Africa+", "australia", "#00247d", "#ffffff", "#c8102e", ""],
	["Niger", "Africa+", "h3disc", "#e05206", "#ffffff", "#0db02b", "#e05206"],
	["Nigeria", "Africa+", "v3", "#008751", "#ffffff", "#008751", ""],
	["Kenya", "Africa+", "kenya", "#000000", "#bb0000", "#006600", "#ffffff"],
]
const REGIONS := ["Europe", "Asia", "Americas", "Africa+"]
const ROUNDS := 12
const LETTERS := ["A", "B", "C", "D"]

var order: Array = []
var q_index: int = 0
var reverse_mode: bool = false
var options: Array = [] # flag indices
var correct_idx: int = 0
var picked: int = -1
var phase: String = "ask" # ask -> reveal
var reveal_timer: float = 0.0
var time_left: float = 15.0
var time_total: float = 15.0
var lives: int = 3
var streak: int = 0
var correct_count: int = 0
var region_correct: Dictionary = {}
var total_score: int = 0
var finished: bool = false

func config() -> Dictionary:
	return {
		"title": "Flags of the World Quiz",
		"tagline": "Stripes, crosses and crescents — can you name every flag?",
		"howto": "Two modes alternate: name the flag flying on the pole, then pick the correct flag for the named country from four flying options.\n\nFill in your Europe, Asia, Americas and Africa+ region progress as you go. A wrong answer costs one of 3 lives; finish all 12 rounds to clear the level.\n\nLater levels draw look-alike flags from the same region and shorten the timer. Keys 1-4 answer.",
		"seed": 12848, "sfx_base": 659.3,
		"music_notes": [659.3, 587.3, 523.3, 587.3, 659.3, 784.0],
		"palette": {"bg_top": Color("#14213d"), "bg_bottom": Color("#3a2a6e"), "accent": Color("#ff5964"), "accent2": Color("#ffd60a"), "panel": Color("#1f2a52")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# flagpole with a waving striped flag + a small second flag
	draw_rect(Rect2(c + Vector2(-r * 0.72, -r * 0.95), Vector2(r * 0.09, r * 1.95)), Color("#d8dee9"))
	draw_circle(c + Vector2(-r * 0.675, -r * 0.98), r * 0.11, col("accent2"))
	var fx := c.x - r * 0.63
	var fw := r * 1.5
	var fh := r * 0.95
	var cols := [Color("#e70011"), Color.WHITE, Color("#21468b")]
	for i in 3:
		var pts := PackedVector2Array()
		for k in 9:
			var t := float(k) / 8.0
			pts.append(Vector2(fx + fw * t, c.y - r * 0.9 + fh * i / 3.0 + sin(t * 5.0 + time * 2.0) * r * 0.05))
		for k in range(8, -1, -1):
			var t := float(k) / 8.0
			pts.append(Vector2(fx + fw * t, c.y - r * 0.9 + fh * (i + 1) / 3.0 + sin(t * 5.0 + time * 2.0) * r * 0.05))
		draw_colored_polygon(pts, cols[i])
	draw_circle(c + Vector2(r * 0.12, -r * 0.42), r * 0.17, Color("#ffd60a"))
	# small green-white flag lower right
	var sx := c.x + r * 0.18
	var sy := c.y + r * 0.32
	draw_rect(Rect2(sx, sy, r * 0.07, r * 0.72), Color("#d8dee9"))
	draw_rect(Rect2(sx + r * 0.07, sy, r * 0.3, r * 0.42), Color("#009246"))
	draw_rect(Rect2(sx + r * 0.37, sy, r * 0.3, r * 0.42), Color.WHITE)
	draw_rect(Rect2(sx + r * 0.67, sy, r * 0.3, r * 0.42), Color("#ce2b37"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	order.clear()
	for i in FLAGS.size():
		order.append(i)
	order.shuffle()
	q_index = 0
	lives = 3
	streak = 0
	correct_count = 0
	region_correct = {}
	finished = false
	_load_round()
	set_hint("Which country flies this flag?")

func setup_demo() -> void:
	total_score = 780
	score = 780
	q_index = 5
	streak = 3
	correct_count = 5
	lives = 3
	region_correct = {"Europe": 2, "Asia": 1, "Americas": 2}
	order = [0, 17, 28, 5, 23, 31, 9, 33, 19, 38, 12, 27] # current = Brazil
	reverse_mode = false
	_build_options(31)
	phase = "ask"
	picked = -1
	time_total = 15.0
	time_left = 11.0

func _current() -> int:
	return int(order[q_index % order.size()])

func _build_options(cur: int) -> void:
	var same: Array = []
	var other: Array = []
	for i in FLAGS.size():
		if i == cur:
			continue
		if str(FLAGS[i][1]) == str(FLAGS[cur][1]):
			same.append(i)
		else:
			other.append(i)
	same.shuffle()
	other.shuffle()
	options = [cur]
	# higher levels: all distractors from the same region (look-alikes)
	var want_same := 3 if level >= 2 else 2
	for i in mini(want_same, same.size()):
		options.append(int(same[i]))
	var oi := 0
	while options.size() < 4 and oi < other.size():
		options.append(int(other[oi]))
		oi += 1
	options.shuffle()
	correct_idx = options.find(cur)

func _load_round() -> void:
	reverse_mode = (q_index % 2 == 1)
	_build_options(_current())
	phase = "ask"
	picked = -1
	time_total = maxf(9.0, 16.0 - float(level))
	time_left = time_total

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
			_answer(-1)

func _answer(idx: int) -> void:
	if phase != "ask" or finished:
		return
	picked = idx
	phase = "reveal"
	reveal_timer = 1.8
	var cur := _current()
	if idx == correct_idx:
		streak += 1
		correct_count += 1
		var region := str(FLAGS[cur][1])
		region_correct[region] = int(region_correct.get(region, 0)) + 1
		var gain := 100 + int(time_left) * 6 + (streak - 1) * 20
		total_score += gain
		score = total_score
		play_sfx("match", 1.1 + float(streak) * 0.04)
		burst(Vector2(W / 2.0, H * 0.34), col("accent2"), 20, 300.0)
		floater(Vector2(W / 2.0, H * 0.27), "+" + str(gain), col("accent2"))
		set_hint("Correct — " + str(FLAGS[cur][0]) + " (" + str(FLAGS[cur][1]) + ")")
	else:
		streak = 0
		lives -= 1
		add_shake(7.0)
		play_sfx("hit", 0.85)
		set_hint("That was " + str(FLAGS[cur][0]) + " (" + str(FLAGS[cur][1]) + ")")

func _next_round() -> void:
	if lives <= 0:
		finished = true
		finish_game(false, "Out of lives on round " + str(q_index + 1) + " with " + str(correct_count) + " flags named. The flagpole stands ready for a rematch!", "Flags Furled")
		return
	q_index += 1
	if q_index >= ROUNDS:
		finished = true
		var bonus := lives * 120
		total_score += bonus
		score = total_score
		finish_game(true, str(correct_count) + " of " + str(ROUNDS) + " flags correct, +" + str(bonus) + " lives bonus. A true vexillologist!", "Flag Master!")
		return
	_load_round()
	set_hint("Pick the flag of " + str(FLAGS[_current()][0]) + "!" if reverse_mode else "Which country flies this flag?")

func _flag_grid_rect(i: int) -> Rect2:
	var gw := (W - 2.0 * margin() - 24.0 * S) / 2.0
	var gh := gw * 0.66
	var x := margin() + (i % 2) * (gw + 24.0 * S)
	var y := top_y() + 430.0 * S + (i / 2) * (gh + 64.0 * S)
	return Rect2(x, y, gw, gh)

func game_press(pos: Vector2) -> void:
	if finished or phase != "ask" or not reverse_mode:
		return
	for i in 4:
		if _flag_grid_rect(i).grow(10.0 * S).has_point(pos):
			_answer(i)
			return

func game_button(id: String) -> bool:
	if id.begins_with("ans"):
		_answer(int(id.substr(3)))
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_1:
			_answer(0)
		KEY_2:
			_answer(1)
		KEY_3:
			_answer(2)
		KEY_4:
			_answer(3)

func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
	draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)

func game_draw() -> void:
	# bunting across the top
	for i in 9:
		var x := W * float(i) / 8.0
		var sag := sin(float(i) / 8.0 * PI) * 34.0 * S
		var cols := [Color("#ff5964"), Color("#ffd60a"), Color("#2ee66b"), Color("#38e1ff")]
		draw_colored_polygon(PackedVector2Array([Vector2(x - 34.0 * S, sag), Vector2(x + 34.0 * S, sag), Vector2(x, sag + 52.0 * S)]), Color(cols[i % 4], 0.75))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 30.0 * S + i * 52.0 * S, y), 22.0 * S, Color("#ff5964") if i < lives else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(W / 2.0 - 105.0 * S, y - 26.0 * S, 210.0 * S, 52.0 * S), "STREAK x" + str(streak), 26.0)
	chip(Rect2(W - margin() - 232.0 * S, y - 26.0 * S, 232.0 * S, 52.0 * S), "ROUND " + str(mini(q_index + 1, ROUNDS)) + "/" + str(ROUNDS), 25.0)
	# region progress chips
	var ry := y + 52.0 * S
	var rw := (W - 2.0 * margin() - 36.0 * S) / 4.0
	for i in 4:
		var region: String = REGIONS[i]
		var n := int(region_correct.get(region, 0))
		var rect := Rect2(margin() + i * (rw + 12.0 * S), ry - 24.0 * S, rw, 48.0 * S)
		rr(rect, Color("#2ee66b", 0.35) if n > 0 else Color(0, 0, 0, 0.3), 24.0 * S, Color(1, 1, 1, 0.25), 1)
		text_center(region + "  " + str(n), rect.get_center(), 23.0 * S, Color.WHITE, rw)
	# timer bar
	var tbar := Rect2(margin(), ry + 42.0 * S, W - 2.0 * margin(), 16.0 * S)
	rr(tbar, Color(0, 0, 0, 0.4), 8.0 * S)
	var tf := clampf(time_left / time_total, 0.0, 1.0)
	var tc := Color("#2ee66b") if tf > 0.4 else (col("accent2") if tf > 0.2 else Color("#ff5964"))
	if phase == "ask":
		rr(Rect2(tbar.position, Vector2(tbar.size.x * tf, tbar.size.y)), tc, 8.0 * S)
	var cur := _current()
	if not reverse_mode:
		# big flag on a pole
		var pole_x := margin() + 56.0 * S
		var flag_y := top_y() + 300.0 * S
		draw_rect(Rect2(pole_x, flag_y - 26.0 * S, 10.0 * S, 430.0 * S), Color("#d8dee9"))
		draw_circle(Vector2(pole_x + 5.0 * S, flag_y - 36.0 * S), 14.0 * S, col("accent2"))
		var fr := Rect2(pole_x + 10.0 * S, flag_y, W - pole_x - margin() - 30.0 * S, 340.0 * S)
		rr(Rect2(fr.position + Vector2(6, 8) * S, fr.size), Color(0, 0, 0, 0.3), 10.0 * S)
		draw_flag(fr, FLAGS[cur])
		rr(fr, Color(0, 0, 0, 0), 10.0 * S, Color(1, 1, 1, 0.55), 3)
		var oy := fr.end.y + 42.0 * S
		var ow := W - 2.0 * margin()
		var oh := 96.0 * S
		var cols := [Color("#e8873a"), Color("#2a9d8f"), Color("#7b6fd0"), Color("#d65d8f")]
		for i in 4:
			var rect := Rect2(margin(), oy + i * (oh + 18.0 * S), ow, oh)
			var c: Color = cols[i]
			if phase == "reveal":
				if i == correct_idx:
					c = Color("#2ee66b")
				elif i == picked:
					c = Color("#ff5964")
				else:
					c = Color(cols[i], 0.4)
			add_button("ans" + str(i), rect, LETTERS[i] + "   " + str(FLAGS[int(options[i])][0]), c, Color.WHITE, 36.0)
	else:
		text_center("Which flag belongs to...", Vector2(W / 2.0, top_y() + 300.0 * S), 30.0 * S, Color(1, 1, 1, 0.85), W - 80.0 * S)
		var name_rect := Rect2(W / 2.0 - 260.0 * S, top_y() + 326.0 * S, 520.0 * S, 84.0 * S)
		rr(name_rect, Color(col("panel"), 0.97), 22.0 * S, col("accent2"), 3)
		text_center(str(FLAGS[cur][0]), name_rect.get_center(), 46.0 * S, Color.WHITE, name_rect.size.x - 24.0 * S)
		for i in 4:
			var rect := _flag_grid_rect(i)
			rr(Rect2(rect.position + Vector2(5, 7) * S, rect.size), Color(0, 0, 0, 0.3), 10.0 * S)
			draw_flag(rect, FLAGS[int(options[i])])
			var border := Color(1, 1, 1, 0.55)
			var bw2 := 3
			if phase == "reveal":
				if i == correct_idx:
					border = Color("#2ee66b")
					bw2 = 7
				elif i == picked:
					border = Color("#ff5964")
					bw2 = 7
			rr(rect, Color(0, 0, 0, 0), 10.0 * S, border, bw2)
			draw_circle(rect.position + Vector2(34.0, 34.0) * S, 25.0 * S, Color(0, 0, 0, 0.55))
			text_center(LETTERS[i], rect.position + Vector2(34.0, 34.0) * S, 30.0 * S, Color.WHITE, 56.0 * S)
			if phase == "reveal":
				text_center(str(FLAGS[int(options[i])][0]), Vector2(rect.get_center().x, rect.end.y + 32.0 * S), 28.0 * S, Color.WHITE, rect.size.x + 20.0 * S)

# ---------- procedural flag drawing ----------
func _star(c: Vector2, r: float, color: Color, rot: float = -PI / 2.0) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := rot + i * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, color)

func _crescent(c: Vector2, r: float, color: Color, bg: Color) -> void:
	draw_circle(c, r, color)
	draw_circle(c + Vector2(r * 0.38, 0), r * 0.82, bg)
	_star(c + Vector2(r * 1.25, 0), r * 0.42, color)

func draw_flag(r: Rect2, e: Array) -> void:
	var kind := str(e[2])
	var c1 := Color(str(e[3]))
	var c2 := Color(str(e[4]))
	var c3 := Color(str(e[5])) if str(e[5]) != "" else c2
	var c4 := Color(str(e[6])) if str(e[6]) != "" else c2
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	match kind:
		"h3", "h3disc", "h3emblem", "kenya":
			draw_rect(Rect2(x, y, w, h / 3.0), c1)
			draw_rect(Rect2(x, y + h / 3.0, w, h / 3.0), c2)
			draw_rect(Rect2(x, y + 2.0 * h / 3.0, w, h / 3.0), c3)
			if kind == "h3disc":
				draw_circle(r.get_center(), h * 0.16, c4)
			elif kind == "h3emblem":
				draw_circle(r.get_center(), h * 0.15, c4)
				draw_circle(r.get_center(), h * 0.08, Color("#8a6d1a"))
			elif kind == "kenya":
				# Maasai shield (simplified): red oval, white marks, crossed spears
				draw_line(r.get_center() + Vector2(-h * 0.2, -h * 0.34), r.get_center() + Vector2(h * 0.2, h * 0.34), c4, h * 0.035)
				draw_line(r.get_center() + Vector2(h * 0.2, -h * 0.34), r.get_center() + Vector2(-h * 0.2, h * 0.34), c4, h * 0.035)
				var pts := PackedVector2Array()
				for i in 20:
					var a := i * TAU / 20.0
					pts.append(r.get_center() + Vector2(cos(a) * h * 0.13, sin(a) * h * 0.3))
				draw_colored_polygon(pts, Color("#bb0000"))
				draw_circle(r.get_center(), h * 0.07, c4)
		"h2":
			draw_rect(Rect2(x, y, w, h / 2.0), c1)
			draw_rect(Rect2(x, y + h / 2.0, w, h / 2.0), c2)
		"h121":
			draw_rect(r, c1)
			draw_rect(Rect2(x, y + h * 0.25, w, h * 0.5), c2)
			draw_circle(Vector2(x + w * 0.35, y + h * 0.5), h * 0.13, c3)
			draw_circle(Vector2(x + w * 0.35, y + h * 0.5), h * 0.07, c2)
		"h211":
			draw_rect(Rect2(x, y, w, h * 0.5), c1)
			draw_rect(Rect2(x, y + h * 0.5, w, h * 0.25), c2)
			draw_rect(Rect2(x, y + h * 0.75, w, h * 0.25), c3)
		"v3", "mexico":
			draw_rect(Rect2(x, y, w / 3.0, h), c1)
			draw_rect(Rect2(x + w / 3.0, y, w / 3.0, h), c2)
			draw_rect(Rect2(x + 2.0 * w / 3.0, y, w / 3.0, h), c3)
			if kind == "mexico":
				draw_circle(r.get_center(), h * 0.17, Color("#2e7d32"))
				draw_circle(r.get_center() + Vector2(0, -h * 0.04), h * 0.1, c4)
				draw_circle(r.get_center() + Vector2(0, h * 0.09), h * 0.06, Color("#1565c0"))
		"canada":
			draw_rect(r, c2)
			draw_rect(Rect2(x, y, w * 0.25, h), c1)
			draw_rect(Rect2(x + w * 0.75, y, w * 0.25, h), c1)
			_star(r.get_center() + Vector2(0, -h * 0.06), h * 0.3, c1)
			draw_rect(Rect2(r.get_center().x - h * 0.03, r.get_center().y + h * 0.16, h * 0.06, h * 0.18), c1)
		"nordic":
			draw_rect(r, c1)
			var vx := x + w * 0.32
			if str(e[5]) != "":
				draw_rect(Rect2(vx - w * 0.09, y, w * 0.18, h), c2)
				draw_rect(Rect2(x, y + h * 0.5 - h * 0.13, w, h * 0.26), c2)
				draw_rect(Rect2(vx - w * 0.045, y, w * 0.09, h), c3)
				draw_rect(Rect2(x, y + h * 0.5 - h * 0.065, w, h * 0.13), c3)
			else:
				draw_rect(Rect2(vx - w * 0.06, y, w * 0.12, h), c2)
				draw_rect(Rect2(x, y + h * 0.5 - h * 0.09, w, h * 0.18), c2)
		"cross":
			draw_rect(r, c1)
			var arm := h * 0.2
			var len2 := h * 0.62
			draw_rect(Rect2(r.get_center().x - arm / 2.0, r.get_center().y - len2 / 2.0, arm, len2), c2)
			draw_rect(Rect2(r.get_center().x - len2 / 2.0, r.get_center().y - arm / 2.0, len2, arm), c2)
		"disc":
			draw_rect(r, c1)
			draw_circle(r.get_center(), h * 0.3, c2)
		"discoff":
			draw_rect(r, c1)
			draw_circle(Vector2(x + w * 0.45, y + h * 0.5), h * 0.32, c2)
		"india":
			draw_rect(Rect2(x, y, w, h / 3.0), c1)
			draw_rect(Rect2(x, y + h / 3.0, w, h / 3.0), c2)
			draw_rect(Rect2(x, y + 2.0 * h / 3.0, w, h / 3.0), c3)
			draw_arc(r.get_center(), h * 0.14, 0, TAU, 28, c4, h * 0.03)
			for i in 12:
				var a := i * TAU / 12.0
				draw_line(r.get_center(), r.get_center() + Vector2(cos(a), sin(a)) * h * 0.14, c4, h * 0.018)
			draw_circle(r.get_center(), h * 0.03, c4)
		"usa":
			for i in 7:
				draw_rect(Rect2(x, y + h * i / 7.0, w, h / 7.0), c1 if i % 2 == 0 else c2)
			draw_rect(Rect2(x, y, w * 0.42, h * 4.0 / 7.0), c3)
			for row in 5:
				for coln in 6:
					draw_circle(Vector2(x + w * 0.04 + coln * w * 0.068, y + h * 0.06 + row * h * 0.105), h * 0.022, c2)
		"greece":
			for i in 9:
				draw_rect(Rect2(x, y + h * i / 9.0, w, h / 9.0), c1 if i % 2 == 0 else c2)
			var cs := h * 5.0 / 9.0
			draw_rect(Rect2(x, y, cs, cs), c1)
			draw_rect(Rect2(x + cs * 0.4, y, cs * 0.2, cs), c2)
			draw_rect(Rect2(x, y + cs * 0.4, cs, cs * 0.2), c2)
		"cuba":
			for i in 5:
				draw_rect(Rect2(x, y + h * i / 5.0, w, h / 5.0), c1 if i % 2 == 0 else c2)
			draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x, y + h), Vector2(x + w * 0.42, y + h * 0.5)]), c3)
			_star(Vector2(x + w * 0.14, y + h * 0.5), h * 0.11, c2)
		"philippines":
			draw_rect(Rect2(x, y, w, h / 2.0), c1)
			draw_rect(Rect2(x, y + h / 2.0, w, h / 2.0), c2)
			draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x, y + h), Vector2(x + w * 0.42, y + h * 0.5)]), c3)
			var sc := Vector2(x + w * 0.15, y + h * 0.5)
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(sc + Vector2(cos(a), sin(a)) * h * 0.07, sc + Vector2(cos(a), sin(a)) * h * 0.15, c4, h * 0.03)
			draw_circle(sc, h * 0.07, c4)
		"brazil":
			draw_rect(r, c1)
			var ctr := r.get_center()
			draw_colored_polygon(PackedVector2Array([ctr + Vector2(0, -h * 0.4), ctr + Vector2(w * 0.4, 0), ctr + Vector2(0, h * 0.4), ctr + Vector2(-w * 0.4, 0)]), c2)
			draw_circle(ctr, h * 0.24, c3)
			draw_arc(ctr, h * 0.24, PI * 0.15, PI * 0.85, 20, c4, h * 0.05)
			for off in [Vector2(-0.08, 0.1), Vector2(0.05, 0.14), Vector2(0.1, -0.05), Vector2(-0.02, -0.12)]:
				draw_circle(ctr + Vector2(off.x * w, off.y * h), h * 0.02, c4)
		"china":
			draw_rect(r, c1)
			_star(Vector2(x + w * 0.16, y + h * 0.28), h * 0.17, c2)
			for off in [Vector2(0.32, 0.12), Vector2(0.37, 0.26), Vector2(0.37, 0.42), Vector2(0.32, 0.54)]:
				_star(Vector2(x + w * off.x, y + h * off.y), h * 0.06, c2)
		"star":
			draw_rect(r, c1)
			_star(r.get_center(), h * 0.32, c2)
		"crescent":
			draw_rect(r, c1)
			_crescent(Vector2(x + w * 0.42, y + h * 0.5), h * 0.3, c2, c1)
		"pakistan":
			draw_rect(r, c1)
			draw_rect(Rect2(x, y, w * 0.25, h), c2)
			_crescent(Vector2(x + w * 0.58, y + h * 0.5), h * 0.28, c2, c1)
		"korea":
			draw_rect(r, c1)
			var ctr2 := r.get_center()
			var rad := h * 0.27
			draw_circle(ctr2, rad, c3)
			var top := PackedVector2Array()
			for i in 17:
				var a := PI + i * PI / 16.0
				top.append(ctr2 + Vector2(cos(a), sin(a)) * rad)
			top.append(ctr2)
			draw_colored_polygon(top, c2)
			draw_circle(ctr2 + Vector2(-rad * 0.5, 0), rad * 0.5, c2)
			draw_circle(ctr2 + Vector2(rad * 0.5, 0), rad * 0.5, c3)
			for corner in [Vector2(0.14, 0.18), Vector2(0.86, 0.18), Vector2(0.14, 0.82), Vector2(0.86, 0.82)]:
				for b in 3:
					draw_rect(Rect2(x + w * corner.x - w * 0.045, y + h * corner.y + (b - 1) * h * 0.07 - h * 0.02, w * 0.09, h * 0.04), c4)
		"thailand":
			var parts := [1.0, 1.0, 2.0, 1.0, 1.0]
			var cols := [c1, c2, c3, c2, c1]
			var cy := y
			for i in 5:
				var ph: float = h * float(parts[i]) / 6.0
				draw_rect(Rect2(x, cy, w, ph), cols[i])
				cy += ph
		"jamaica":
			draw_rect(r, c3)
			var inset := h * 0.14
			draw_colored_polygon(PackedVector2Array([Vector2(x + inset, y), Vector2(x + w - inset, y), r.get_center() + Vector2(0, -inset * 0.4)]), c1)
			draw_colored_polygon(PackedVector2Array([Vector2(x + inset, y + h), Vector2(x + w - inset, y + h), r.get_center() + Vector2(0, inset * 0.4)]), c1)
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + inset * 0.6), Vector2(x, y + h - inset * 0.6), r.get_center() + Vector2(-inset, 0)]), c2)
			draw_colored_polygon(PackedVector2Array([Vector2(x + w, y + inset * 0.6), Vector2(x + w, y + h - inset * 0.6), r.get_center() + Vector2(inset, 0)]), c2)
		"portugal":
			draw_rect(Rect2(x, y, w * 0.4, h), c1)
			draw_rect(Rect2(x + w * 0.4, y, w * 0.6, h), c2)
			draw_circle(Vector2(x + w * 0.4, y + h * 0.5), h * 0.24, c3)
			draw_circle(Vector2(x + w * 0.4, y + h * 0.5), h * 0.13, c2)
			draw_circle(Vector2(x + w * 0.4, y + h * 0.5), h * 0.06, Color.WHITE)
		"southafrica":
			draw_rect(Rect2(x, y, w, h * 0.5), c1)
			draw_rect(Rect2(x, y + h * 0.5, w, h * 0.5), c2)
			# green Y with white fimbriation (simplified)
			var mid := y + h * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + h * 0.08), Vector2(x + w * 0.34, mid - h * 0.1), Vector2(x + w, mid - h * 0.1), Vector2(x + w, mid + h * 0.1), Vector2(x + w * 0.34, mid + h * 0.1), Vector2(x, y + h * 0.92), Vector2(x, y + h * 0.78), Vector2(x + w * 0.26, mid), Vector2(x, y + h * 0.22)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + h * 0.14), Vector2(x + w * 0.32, mid - h * 0.055), Vector2(x + w, mid - h * 0.055), Vector2(x + w, mid + h * 0.055), Vector2(x + w * 0.32, mid + h * 0.055), Vector2(x, y + h * 0.86), Vector2(x, y + h * 0.72), Vector2(x + w * 0.24, mid), Vector2(x, y + h * 0.28)]), c3)
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + h * 0.22), Vector2(x + w * 0.2, mid), Vector2(x, y + h * 0.78)]), Color("#ffb612"))
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + h * 0.28), Vector2(x + w * 0.16, mid), Vector2(x, y + h * 0.72)]), c4)
		"australia":
			draw_rect(r, c1)
			var cw := w * 0.5
			var ch := h * 0.5
			draw_rect(Rect2(x, y, cw, ch), Color("#012169"))
			draw_line(Vector2(x, y), Vector2(x + cw, y + ch), c2, h * 0.07)
			draw_line(Vector2(x + cw, y), Vector2(x, y + ch), c2, h * 0.07)
			draw_line(Vector2(x, y), Vector2(x + cw, y + ch), c3, h * 0.03)
			draw_line(Vector2(x + cw, y), Vector2(x, y + ch), c3, h * 0.03)
			draw_rect(Rect2(x + cw * 0.4, y, cw * 0.2, ch), c2)
			draw_rect(Rect2(x, y + ch * 0.35, cw, ch * 0.3), c2)
			draw_rect(Rect2(x + cw * 0.44, y, cw * 0.12, ch), c3)
			draw_rect(Rect2(x, y + ch * 0.4, cw, ch * 0.2), c3)
			_star(Vector2(x + w * 0.25, y + h * 0.75), h * 0.11, c2)
			for off in [Vector2(0.72, 0.18), Vector2(0.8, 0.38), Vector2(0.72, 0.58), Vector2(0.64, 0.4), Vector2(0.78, 0.78)]:
				_star(Vector2(x + w * off.x, y + h * off.y), h * 0.05, c2)
		_:
			draw_rect(r, c1)
