extends "res://scripts/framework.gd"
# Geometry Shape Sorter — sort shapes by real properties: sides, right
# angles, curves and symmetry. The rule changes every round!

var shape: Dictionary = {}
var rule: Dictionary = {}
var round_idx: int = 0
var rounds_total: int = 3
var shape_idx: int = 0
var shapes_per_round: int = 6
var rule_order: Array = []
var lives: int = 3
var streak: int = 0
var correct_count: int = 0
var total_shapes: int = 0
var picked: int = -1
var reveal_timer: float = 0.0
var time_left: float = 12.0
var time_total: float = 12.0
var rot: float = 0.0
var rot_target: float = 0.0
var feedback: String = ""
var feedback_good: bool = true
var total_score: int = 0
var finished: bool = false
var round_banner: float = 0.0

const SHAPE_COLS := [Color("#ef476f"), Color("#ffd166"), Color("#06d6a0"), Color("#118ab2"), Color("#9b5de5"), Color("#f15bb5"), Color("#00bbf9")]

func config() -> Dictionary:
	return {
		"title": "Geometry Shape Sorter",
		"tagline": "Sides? Right angles? Symmetry? Sort every shape!",
		"howto": "A shape appears and a sorting rule is announced, like HAS RIGHT ANGLES or 3 / 4 / 5+ SIDES. Tap the correct bin before the timer bar empties.\n\nTap ROTATE (or drag sideways) to spin the shape and inspect it from every angle — its true properties never change. The rule changes each round: sides, right angles, curves, symmetry and even-or-odd sides.\n\nWrong bins and timeouts cost one of your 3 hearts. Clear every round to win; higher levels sort faster with trickier shapes.",
		"seed": 13454, "sfx_base": 440.0,
		"music_notes": [440.0, 554.37, 659.25, 880.0, 659.25, 554.37],
		"palette": {"bg_top": Color("#0f3057"), "bg_bottom": Color("#14666b"), "accent": Color("#ffd166"), "accent2": Color("#06d6a0"), "panel": Color("#173f63")},
		"over_demo": "The shapes got mixed up — check sides, angles and symmetry, then sort again!",
	}

func _regular(n: int, r: float = 0.95) -> Array:
	var pts: Array = []
	for i in n:
		var a := -PI / 2.0 + TAU * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts

func _star() -> Array:
	var pts: Array = []
	for i in 10:
		var a := -PI / 2.0 + TAU * float(i) / 10.0
		var r := 0.98 if i % 2 == 0 else 0.45
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts

func _ellipse_pts() -> Array:
	var pts: Array = []
	for i in 40:
		var a := TAU * float(i) / 40.0
		pts.append(Vector2(cos(a) * 1.0, sin(a) * 0.66))
	return pts

func _shape_def(type: String) -> Dictionary:
	match type:
		"circle":
			return {"type": type, "name": "Circle", "verts": _regular(40, 0.92), "curved": true}
		"ellipse":
			return {"type": type, "name": "Oval", "verts": _ellipse_pts(), "curved": true}
		"semicircle":
			return {"type": type, "name": "Semicircle", "verts": [], "curved": true}
		"equilateral":
			return {"type": type, "name": "Equilateral triangle", "verts": _regular(3), "curved": false}
		"right_tri":
			return {"type": type, "name": "Right triangle", "verts": [Vector2(-0.8, -0.75), Vector2(0.85, 0.75), Vector2(-0.8, 0.75)], "curved": false}
		"isosceles":
			return {"type": type, "name": "Isosceles triangle", "verts": [Vector2(0, -0.95), Vector2(0.72, 0.78), Vector2(-0.72, 0.78)], "curved": false}
		"scalene":
			return {"type": type, "name": "Scalene triangle", "verts": [Vector2(-0.88, 0.72), Vector2(0.92, 0.5), Vector2(-0.12, -0.92)], "curved": false}
		"square":
			return {"type": type, "name": "Square", "verts": [Vector2(-0.78, -0.78), Vector2(0.78, -0.78), Vector2(0.78, 0.78), Vector2(-0.78, 0.78)], "curved": false}
		"rectangle":
			return {"type": type, "name": "Rectangle", "verts": [Vector2(-1.0, -0.6), Vector2(1.0, -0.6), Vector2(1.0, 0.6), Vector2(-1.0, 0.6)], "curved": false}
		"rhombus":
			return {"type": type, "name": "Rhombus", "verts": [Vector2(0, -1.0), Vector2(0.6, 0), Vector2(0, 1.0), Vector2(-0.6, 0)], "curved": false}
		"parallelogram":
			return {"type": type, "name": "Parallelogram", "verts": [Vector2(-0.55, -0.62), Vector2(0.95, -0.62), Vector2(0.55, 0.62), Vector2(-0.95, 0.62)], "curved": false}
		"trapezoid":
			return {"type": type, "name": "Trapezoid", "verts": [Vector2(-0.5, -0.62), Vector2(0.5, -0.62), Vector2(0.98, 0.66), Vector2(-0.98, 0.66)], "curved": false}
		"kite":
			return {"type": type, "name": "Kite", "verts": [Vector2(0, -1.0), Vector2(0.64, -0.08), Vector2(0, 0.96), Vector2(-0.64, -0.08)], "curved": false}
		"pentagon":
			return {"type": type, "name": "Pentagon", "verts": _regular(5), "curved": false}
		"hexagon":
			return {"type": type, "name": "Hexagon", "verts": _regular(6), "curved": false}
		"octagon":
			return {"type": type, "name": "Octagon", "verts": _regular(8), "curved": false}
		"star":
			return {"type": type, "name": "Star", "verts": _star(), "curved": false}
		"lshape":
			return {"type": type, "name": "L shape", "verts": [Vector2(-0.82, -0.9), Vector2(0.02, -0.9), Vector2(0.02, 0.08), Vector2(0.86, 0.08), Vector2(0.86, 0.9), Vector2(-0.82, 0.9)], "curved": false}
	return {"type": "square", "name": "Square", "verts": _regular(4), "curved": false}

# ---- real geometry properties, computed from the vertices ----
func _props(sh: Dictionary) -> Dictionary:
	var verts: Array = sh["verts"]
	var curved := bool(sh["curved"])
	var sides := 0 if curved else verts.size()
	var has_right := false
	if not curved and verts.size() >= 3:
		for i in verts.size():
			var v: Vector2 = verts[i]
			var p: Vector2 = verts[(i - 1 + verts.size()) % verts.size()]
			var n: Vector2 = verts[(i + 1) % verts.size()]
			var d := (p - v).normalized().dot((n - v).normalized())
			if absf(d) < 0.03:
				has_right = true
	var symmetric := false
	if curved:
		symmetric = true
	else:
		for axis_i in 8:
			var axis := Vector2(cos(PI * float(axis_i) / 8.0), sin(PI * float(axis_i) / 8.0))
			var ok := true
			for v in verts:
				var vv: Vector2 = v
				var refl := axis * (2.0 * vv.dot(axis)) - vv
				var found := false
				for u in verts:
					if refl.distance_to(Vector2(u)) < 0.04:
						found = true
						break
				if not found:
					ok = false
					break
			if ok:
				symmetric = true
				break
	return {"sides": sides, "curved": curved, "right": has_right, "sym": symmetric}

func _rules() -> Array:
	var all_rules: Array = [
		{"id": "sides", "title": "COUNT THE SIDES!", "bins": ["3 SIDES", "4 SIDES", "5+ SIDES"],
			"pool": ["equilateral", "right_tri", "isosceles", "scalene", "square", "rectangle", "rhombus", "parallelogram", "trapezoid", "kite", "pentagon", "hexagon", "octagon", "star", "lshape"]},
		{"id": "right", "title": "HAS RIGHT ANGLES?", "bins": ["RIGHT ANGLES", "NO RIGHT ANGLES"],
			"pool": ["square", "rectangle", "right_tri", "lshape", "equilateral", "pentagon", "hexagon", "trapezoid", "parallelogram", "rhombus", "kite", "circle", "octagon"]},
		{"id": "curved", "title": "CURVED OR STRAIGHT?", "bins": ["HAS A CURVE", "ALL STRAIGHT"],
			"pool": ["circle", "ellipse", "semicircle", "square", "pentagon", "equilateral", "hexagon", "rhombus", "star", "trapezoid"]},
		{"id": "symmetry", "title": "HAS SYMMETRY?", "bins": ["SYMMETRIC", "NOT SYMMETRIC"],
			"pool": ["scalene", "parallelogram", "lshape", "square", "isosceles", "kite", "rectangle", "trapezoid", "pentagon", "circle", "rhombus"]},
		{"id": "evenodd", "title": "EVEN, ODD OR CURVED?", "bins": ["EVEN SIDES", "ODD SIDES", "CURVED"],
			"pool": ["square", "pentagon", "hexagon", "equilateral", "octagon", "circle", "ellipse", "star", "kite", "isosceles", "lshape", "semicircle"]},
	]
	var avail: Array = [all_rules[0], all_rules[1], all_rules[2]]
	if level >= 2:
		avail.append(all_rules[3])
	if level >= 3:
		avail.append(all_rules[4])
	return avail

func _correct_bin() -> int:
	var p := _props(shape)
	match str(rule["id"]):
		"sides":
			return 0 if int(p["sides"]) <= 3 else (1 if int(p["sides"]) == 4 else 2)
		"right":
			return 0 if bool(p["right"]) else 1
		"curved":
			return 0 if bool(p["curved"]) else 1
		"symmetry":
			return 0 if bool(p["sym"]) else 1
		"evenodd":
			if bool(p["curved"]):
				return 2
			return 0 if int(p["sides"]) % 2 == 0 else 1
	return 0

func _explain() -> String:
	var p := _props(shape)
	var nm := str(shape["name"])
	match str(rule["id"]):
		"sides":
			return nm + " has " + str(int(p["sides"])) + " sides."
		"right":
			return nm + (" has right angles." if bool(p["right"]) else " has no right angles.")
		"curved":
			return nm + (" has a curved edge." if bool(p["curved"]) else " is all straight sides.")
		"symmetry":
			return nm + (" is symmetric." if bool(p["sym"]) else " is not symmetric.")
		"evenodd":
			if bool(p["curved"]):
				return nm + " is curved, with no straight sides."
			return nm + " has " + str(int(p["sides"])) + " sides — " + ("even." if int(p["sides"]) % 2 == 0 else "odd.")
	return nm

func draw_emblem(c: Vector2, r: float) -> void:
	var defs := [_shape_def("pentagon"), _shape_def("circle"), _shape_def("square"), _shape_def("star")]
	var offs := [Vector2(-0.52, -0.45), Vector2(0.55, -0.5), Vector2(-0.55, 0.52), Vector2(0.52, 0.5)]
	for i in 4:
		_draw_shape(defs[i], c + offs[i] * r, r * 0.44, float(i) * 0.35, SHAPE_COLS[i])
	rr(Rect2(c.x - r * 0.62, c.y + r * 0.86, r * 1.24, r * 0.4), Color("#173f63"), r * 0.14, col("accent"), 3)
	text_center("SORT!", Vector2(c.x, c.y + r * 1.06), r * 0.32, Color.WHITE, r * 1.2)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	lives = 3
	streak = 0
	correct_count = 0
	total_shapes = 0
	finished = false
	rounds_total = mini(2 + level, 4)
	shapes_per_round = 6
	rule_order = _rules()
	rule_order.shuffle()
	round_idx = 0
	_start_round()
	set_hint("Read the rule, then tap the right bin!")

func _start_round() -> void:
	rule = rule_order[round_idx % rule_order.size()]
	shape_idx = 0
	round_banner = 1.5
	_new_shape()

func setup_demo() -> void:
	total_score = 920
	score = 920
	lives = 3
	streak = 3
	correct_count = 8
	rounds_total = 3
	round_idx = 1
	shape_idx = 3
	shapes_per_round = 6
	rule = {"id": "right", "title": "HAS RIGHT ANGLES?", "bins": ["RIGHT ANGLES", "NO RIGHT ANGLES"], "pool": ["square"]}
	shape = _shape_def("square")
	shape["color"] = SHAPE_COLS[3]
	rot = 0.42
	rot_target = 0.42
	time_total = 11.0
	time_left = 7.5
	picked = -1
	feedback = ""
	round_banner = 0.0

func _new_shape() -> void:
	var pool: Array = rule["pool"]
	var type := str(pool[rng.randi_range(0, pool.size() - 1)])
	shape = _shape_def(type)
	shape["color"] = SHAPE_COLS[rng.randi_range(0, SHAPE_COLS.size() - 1)]
	rot = rng.randf_range(-0.5, 0.5)
	rot_target = rot
	picked = -1
	time_total = maxf(6.5, 14.0 - float(level) * 1.5)
	time_left = time_total

func _choose(idx: int) -> void:
	if picked >= 0 or finished or round_banner > 0.0:
		return
	picked = idx
	reveal_timer = 1.15
	total_shapes += 1
	if idx == _correct_bin():
		correct_count += 1
		streak += 1
		var gain := 100 + int(time_left / time_total * 50.0) + (streak - 1) * 15
		add_score(gain)
		total_score = score
		feedback = "Correct! " + _explain() if _explain().length() < 34 else _explain()
		feedback_good = true
		play_sfx("match", 1.05 + float(streak) * 0.04)
		burst(shape_center(), Color(shape["color"]), 18, 300.0)
		floater(shape_center() + Vector2(0, -190.0 * S), "+" + str(gain), col("accent"))
	else:
		streak = 0
		lives -= 1
		feedback = _explain()
		feedback_good = false
		add_shake(8.0)
		play_sfx("hit", 0.8)

func _advance() -> void:
	if lives <= 0:
		finished = true
		finish_game(false, "Out of hearts after sorting " + str(correct_count) + " shapes correctly. Spin each shape and count its sides and angles carefully!", "Sorting Stopped")
		return
	shape_idx += 1
	if shape_idx >= shapes_per_round:
		round_idx += 1
		if round_idx >= rounds_total:
			finished = true
			var bonus := lives * 150
			add_score(bonus)
			total_score = score
			finish_game(true, "You sorted " + str(correct_count) + " of " + str(total_shapes) + " shapes correctly with " + str(lives) + " hearts left (+" + str(bonus) + " bonus). Geometry genius!", "Master Sorter!")
			return
		add_score(150)
		total_score = score
		play_sfx("coin")
		_start_round()
	else:
		_new_shape()

func game_update(delta: float) -> void:
	rot = lerpf(rot, rot_target, minf(1.0, delta * 9.0))
	if finished:
		return
	if round_banner > 0.0:
		round_banner -= delta
		return
	if picked >= 0:
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_advance()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		picked = -2
		reveal_timer = 1.15
		total_shapes += 1
		streak = 0
		lives -= 1
		feedback = "Time's up! " + _explain() if _explain().length() < 30 else _explain()
		feedback_good = false
		add_shake(8.0)
		play_sfx("hit", 0.7)

func game_button(id: String) -> bool:
	if id.begins_with("bin"):
		_choose(int(id.substr(3)))
		return true
	if id == "rotate":
		rot_target += PI / 4.0
		play_sfx("click", 1.25)
		return true
	return false

func game_drag(_pos: Vector2, relative: Vector2) -> void:
	rot_target += relative.x * 0.008
	rot = rot_target

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_1:
			_choose(0)
		KEY_2:
			_choose(1)
		KEY_3:
			_choose(2)
		KEY_R:
			rot_target += PI / 4.0

func shape_center() -> Vector2:
	return Vector2(W / 2.0, top_y() + 462.0 * S)

func _draw_shape(sh: Dictionary, c: Vector2, r: float, angle: float, color: Color) -> void:
	var pts := PackedVector2Array()
	if str(sh["type"]) == "semicircle":
		for i in 25:
			var a := PI + PI * float(i) / 24.0
			pts.append(c + Vector2(cos(a), sin(a)).rotated(angle) * r)
		pts.append(c + Vector2(r * 0.92, r * 0.35).rotated(angle))
		pts.append(c + Vector2(-r * 0.92, r * 0.35).rotated(angle))
	else:
		for v in sh["verts"]:
			pts.append(c + Vector2(v).rotated(angle) * r)
	if pts.size() >= 3:
		draw_colored_polygon(pts, color)
		var outline := PackedVector2Array(pts)
		outline.append(pts[0])
		draw_polyline(outline, color.darkened(0.35), maxf(3.0, r * 0.035))
		if not bool(sh["curved"]):
			for p in pts:
				draw_circle(p, maxf(3.5, r * 0.032), Color.WHITE)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.34).rotated(angle), r * 0.13, Color(1, 1, 1, 0.35))

func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
	draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# rule banner
	var ry := top_y() + 72.0 * S
	var banner := Rect2(margin(), ry, W - 2.0 * margin(), 92.0 * S)
	rr(banner, Color(col("panel"), 0.97), 22.0 * S, col("accent"), 3)
	text_center("ROUND " + str(round_idx + 1) + " / " + str(rounds_total) + "  —  SORT BY:", Vector2(W / 2.0, ry + 28.0 * S), 25.0 * S, Color(1, 1, 1, 0.8), banner.size.x - 30.0 * S)
	text_center(str(rule.get("title", "")), Vector2(W / 2.0, ry + 68.0 * S), 42.0 * S, col("accent"), banner.size.x - 30.0 * S)
	# hearts + progress
	var hy := ry + 122.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 30.0 * S + float(i) * 50.0 * S, hy), 21.0 * S, Color("#ff4757") if i < lives else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(W / 2.0 - 110.0 * S, hy - 25.0 * S, 220.0 * S, 50.0 * S), "STREAK x" + str(streak), 26.0)
	chip(Rect2(W - margin() - 250.0 * S, hy - 25.0 * S, 250.0 * S, 50.0 * S), "SHAPE " + str(mini(shape_idx + 1, shapes_per_round)) + " / " + str(shapes_per_round), 26.0)
	# graph-paper card
	var card := Rect2(margin(), hy + 42.0 * S, W - 2.0 * margin(), 452.0 * S)
	rr(card, Color("#f4f8fb"), 24.0 * S, Color(1, 1, 1, 0.4), 2)
	var grid := 46.0 * S
	var gx := card.position.x + grid
	while gx < card.end.x - 10.0 * S:
		draw_line(Vector2(gx, card.position.y + 12.0 * S), Vector2(gx, card.end.y - 12.0 * S), Color("#bcd6e8", 0.65), 2.0 * S)
		gx += grid
	var gy := card.position.y + grid
	while gy < card.end.y - 10.0 * S:
		draw_line(Vector2(card.position.x + 12.0 * S, gy), Vector2(card.end.x - 12.0 * S, gy), Color("#bcd6e8", 0.65), 2.0 * S)
		gy += grid
	if not shape.is_empty():
		var bob := sin(time * 2.2) * 6.0 * S
		_draw_shape(shape, shape_center() + Vector2(0, bob), 162.0 * S, rot, Color(shape.get("color", SHAPE_COLS[0])))
		if picked >= 0 or picked == -2:
			var good := picked == _correct_bin()
			text_center("✓" if good else "✗", shape_center() + Vector2(190.0 * S, -170.0 * S), 64.0 * S, Color("#27ae60") if good else Color("#ff4757"), 120.0 * S)
	# timer bar
	var frac := clampf(time_left / time_total, 0.0, 1.0)
	var tbar := Rect2(margin(), card.end.y + 18.0 * S, W - 2.0 * margin(), 20.0 * S)
	rr(tbar, Color(0, 0, 0, 0.4), 10.0 * S)
	if picked == -1 and frac > 0.01:
		rr(Rect2(tbar.position, Vector2(tbar.size.x * frac, tbar.size.y)), Color("#2ee66b") if frac > 0.4 else (col("accent") if frac > 0.2 else Color("#ff4757")), 10.0 * S)
	# rotate + hint row
	var by := tbar.end.y + 20.0 * S
	add_button("rotate", Rect2(margin(), by, 300.0 * S, 70.0 * S), "ROTATE 45°", Color("#118ab2"), Color.WHITE, 30.0)
	chip(Rect2(margin() + 320.0 * S, by + 8.0 * S, W - 2.0 * margin() - 320.0 * S, 54.0 * S), "or drag to spin it", 25.0)
	# feedback
	if feedback != "" and picked != -1:
		text_center(feedback, Vector2(W / 2.0, by + 108.0 * S), 25.0 * S, Color("#2ee66b") if feedback_good else Color("#ffb3b3"), W - 60.0 * S)
	# bins
	var bins: Array = rule.get("bins", [])
	var bin_y := by + 140.0 * S
	var gap := 18.0 * S
	if bins.size() > 0:
		var bw := (W - 2.0 * margin() - gap * float(bins.size() - 1)) / float(bins.size())
		var bin_cols := [Color("#ef476f"), Color("#118ab2"), Color("#06d6a0")]
		for i in bins.size():
			var c: Color = bin_cols[i % 3]
			if picked != -1:
				if i == _correct_bin():
					c = Color("#2ee66b")
				elif i == picked:
					c = Color("#ff4757")
				else:
					c = Color(c, 0.45)
			var fs := 34.0 if bins.size() == 2 else 29.0
			add_button("bin" + str(i), Rect2(margin() + float(i) * (bw + gap), bin_y, bw, 132.0 * S), str(bins[i]), c, Color.WHITE, fs)
	if round_banner > 0.0:
		var ba := clampf(round_banner / 0.5, 0.0, 1.0)
		rr(Rect2(W / 2.0 - 280.0 * S, shape_center().y - 56.0 * S, 560.0 * S, 112.0 * S), Color(0, 0, 0, 0.62 * ba), 22.0 * S)
		text_center("NEW RULE!", Vector2(W / 2.0, shape_center().y - 18.0 * S), 34.0 * S, Color(1, 1, 1, 0.85 * ba), 540.0 * S)
		text_center(str(rule.get("title", "")), Vector2(W / 2.0, shape_center().y + 30.0 * S), 40.0 * S, Color(col("accent"), ba), 540.0 * S)
