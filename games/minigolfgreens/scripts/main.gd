extends "res://scripts/framework.gd"
# Mini Golf Greens — drag back, release, sink it in as few strokes as you can.

var ball: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var tee: Vector2 = Vector2.ZERO
var hole_pos: Vector2 = Vector2.ZERO
var last_shot: Vector2 = Vector2.ZERO
var strokes: int = 0
var par: int = 3
var aiming: bool = false
var drag_pos: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT
var aim_power: float = 0.45
var trees: Array = [] # {p, r}
var rocks: Array = [] # {p, r}
var walls: Array = [] # Rect2
var sands: Array = [] # {p, rx, ry}
var waters: Array = [] # {p, rx, ry}
var sunk: bool = false
var total_strokes: int = 0
var flag_wave: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Mini Golf Greens",
		"tagline": "Drag, aim, putt — chase that hole in one!",
		"howto": "Drag back from the ball to aim — the arrow shows direction and power. Release to putt.\n\nSand slows your ball, water costs a penalty stroke, and trees, rocks and walls bounce it around. Sink the ball in as few strokes as you can to beat par on every hole!",
		"seed": 1303, "sfx_base": 500.0,
		"music_notes": [392.0, 440.0, 523.3, 587.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#1a6b3c"), "bg_bottom": Color("#2e9e57"), "accent": Color("#ffd60a"), "accent2": Color("#ff8a3d"), "panel": Color("#14532d")},
	}

func course() -> Rect2:
	return Rect2(margin() + 10.0 * S, top_y() + 92.0 * S, W - 2.0 * margin() - 20.0 * S, H - top_y() - 150.0 * S)

func ball_r() -> float:
	return 15.0 * S

func hole_r() -> float:
	return 21.0 * S

func game_start() -> void:
	strokes = 0
	sunk = false
	vel = Vector2.ZERO
	aiming = false
	aim_power = 0.45
	_build_hole(level)
	ball = tee
	last_shot = tee
	aim_dir = (hole_pos - tee).normalized()
	set_hint("Drag back from the ball, release to putt!")

func _build_hole(lvl: int) -> void:
	var c := course()
	var r := RandomNumberGenerator.new()
	r.seed = 1303 + lvl * 7919
	par = 2 + (lvl % 3) # 3,4,2,3,4...
	if lvl % 5 == 0:
		par = 5
	tee = c.position + Vector2(c.size.x * 0.1, c.size.y * r.randf_range(0.3, 0.7))
	hole_pos = c.position + Vector2(c.size.x * r.randf_range(0.8, 0.9), c.size.y * r.randf_range(0.22, 0.78))
	trees.clear()
	rocks.clear()
	walls.clear()
	sands.clear()
	waters.clear()
	var n_trees := mini(2 + lvl, 6)
	for i in n_trees:
		var p := _free_point(r, c, 150.0 * S)
		trees.append({"p": p, "r": r.randf_range(30.0, 46.0) * S})
	for i in mini(1 + lvl / 2, 4):
		var p := _free_point(r, c, 140.0 * S)
		rocks.append({"p": p, "r": r.randf_range(22.0, 34.0) * S})
	for i in mini(1 + lvl / 3, 3):
		var p := _free_point(r, c, 170.0 * S)
		var vertical := r.randf() < 0.6
		var size := Vector2(24.0, r.randf_range(110.0, 190.0)) * S if vertical else Vector2(r.randf_range(110.0, 190.0), 24.0) * S
		walls.append(Rect2(p - size / 2.0, size))
	for i in mini(1 + lvl / 2, 3):
		var p := _free_point(r, c, 130.0 * S)
		sands.append({"p": p, "rx": r.randf_range(70.0, 120.0) * S, "ry": r.randf_range(42.0, 70.0) * S})
	if lvl >= 2:
		for i in mini(lvl / 2, 2):
			var p := _free_point(r, c, 190.0 * S)
			waters.append({"p": p, "rx": r.randf_range(80.0, 125.0) * S, "ry": r.randf_range(46.0, 72.0) * S})

func _free_point(r: RandomNumberGenerator, c: Rect2, clearance: float) -> Vector2:
	for attempt in 40:
		var p := c.position + Vector2(r.randf_range(0.24, 0.76) * c.size.x, r.randf_range(0.14, 0.86) * c.size.y)
		if p.distance_to(tee) > clearance and p.distance_to(hole_pos) > clearance:
			return p
	return c.get_center() + Vector2(r.randf_range(-80.0, 80.0), r.randf_range(-60.0, 60.0)) * S

func _in_ellipse(p: Vector2, e: Dictionary) -> bool:
	var d := p - Vector2(e["p"])
	var q := (d.x * d.x) / (float(e["rx"]) * float(e["rx"])) + (d.y * d.y) / (float(e["ry"]) * float(e["ry"]))
	return q <= 1.0

func _ball_moving() -> bool:
	return vel.length() > 4.0 * S

func game_press(pos: Vector2) -> void:
	if sunk or _ball_moving():
		return
	aiming = true
	drag_pos = pos
	_update_aim(pos)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if aiming:
		drag_pos = pos
		_update_aim(pos)

func _update_aim(pos: Vector2) -> void:
	var pull := ball - pos
	if pull.length() > 12.0 * S:
		aim_dir = pull.normalized()
	aim_power = clampf(pull.length() / (330.0 * S), 0.0, 1.0)

func game_release(_pos: Vector2) -> void:
	if aiming and not sunk and not _ball_moving():
		if aim_power > 0.06:
			_putt()
	aiming = false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or sunk or _ball_moving():
		return
	match keycode:
		KEY_LEFT, KEY_A:
			aim_dir = aim_dir.rotated(-0.07)
			aiming = true
		KEY_RIGHT, KEY_D:
			aim_dir = aim_dir.rotated(0.07)
			aiming = true
		KEY_UP, KEY_W:
			aim_power = clampf(aim_power + 0.05, 0.05, 1.0)
			aiming = true
		KEY_DOWN, KEY_S:
			aim_power = clampf(aim_power - 0.05, 0.05, 1.0)
			aiming = true
		KEY_SPACE, KEY_ENTER:
			_putt()
			aiming = false

func _putt() -> void:
	last_shot = ball
	strokes += 1
	total_strokes += 1
	vel = aim_dir * (140.0 + aim_power * 980.0) * S
	play_sfx("hit", 1.4)
	burst(ball, Color(1, 1, 1, 0.8), 5, 90.0)

func game_update(delta: float) -> void:
	flag_wave += delta * 5.0
	if sunk or not _ball_moving():
		return
	var steps := 3
	for i in steps:
		_step_ball(delta / steps)
		if sunk:
			return

func _step_ball(delta: float) -> void:
	var c := course()
	ball += vel * delta
	# friction (sand bites hard)
	var decel := 300.0 * S
	for s in sands:
		if _in_ellipse(ball, s):
			decel = 950.0 * S
			if rng.randf() < 0.3:
				burst(ball, Color("#e8d29a"), 2, 60.0)
	var sp := vel.length()
	sp = maxf(0.0, sp - decel * delta)
	if sp < 9.0 * S:
		sp = 0.0
	vel = vel.normalized() * sp if sp > 0.0 else Vector2.ZERO
	# course bounds
	if ball.x < c.position.x + ball_r():
		ball.x = c.position.x + ball_r()
		vel.x = absf(vel.x) * 0.78
		play_sfx("bounce", 0.9)
	elif ball.x > c.end.x - ball_r():
		ball.x = c.end.x - ball_r()
		vel.x = -absf(vel.x) * 0.78
		play_sfx("bounce", 0.9)
	if ball.y < c.position.y + ball_r():
		ball.y = c.position.y + ball_r()
		vel.y = absf(vel.y) * 0.78
		play_sfx("bounce", 0.9)
	elif ball.y > c.end.y - ball_r():
		ball.y = c.end.y - ball_r()
		vel.y = -absf(vel.y) * 0.78
		play_sfx("bounce", 0.9)
	# round obstacles
	for o in trees + rocks:
		var p := Vector2(o["p"])
		var rr2 := float(o["r"]) * 0.72 + ball_r()
		var d := ball.distance_to(p)
		if d < rr2 and d > 0.01:
			var n := (ball - p) / d
			ball = p + n * rr2
			vel = vel.bounce(n) * 0.72
			play_sfx("bounce", 0.7)
	# walls
	for w in walls:
		var rect: Rect2 = w
		var grown := rect.grow(ball_r() * 0.8)
		if grown.has_point(ball):
			var left_d := ball.x - grown.position.x
			var right_d := grown.end.x - ball.x
			var top_d := ball.y - grown.position.y
			var bot_d := grown.end.y - ball.y
			var m := minf(minf(left_d, right_d), minf(top_d, bot_d))
			if m == left_d:
				ball.x = grown.position.x
				vel.x = -absf(vel.x) * 0.78
			elif m == right_d:
				ball.x = grown.end.x
				vel.x = absf(vel.x) * 0.78
			elif m == top_d:
				ball.y = grown.position.y
				vel.y = -absf(vel.y) * 0.78
			else:
				ball.y = grown.end.y
				vel.y = absf(vel.y) * 0.78
			play_sfx("bounce", 0.85)
	# water hazard
	for w in waters:
		if _in_ellipse(ball, w):
			play_sfx("splash")
			burst(ball, Color("#4cc9f0"), 20, 240.0)
			strokes += 1
			total_strokes += 1
			floater(ball, "SPLASH! +1 penalty", Color("#bde0fe"))
			ball = last_shot
			vel = Vector2.ZERO
			add_shake(4.0)
			_check_stroke_limit()
			return
	# hole capture
	var hd := ball.distance_to(hole_pos)
	if hd < hole_r():
		if vel.length() < 430.0 * S:
			_sink()
		else:
			vel *= 0.86 # lip-out drag
	if vel == Vector2.ZERO:
		aim_dir = (hole_pos - ball).normalized()
		_check_stroke_limit()

func _check_stroke_limit() -> void:
	if not sunk and strokes >= par + 7:
		sunk = true
		finish_game(false, "Out of strokes on hole " + str(level) + " (par " + str(par) + "). The green wins this round!", "Hole Lost")

func _sink() -> void:
	sunk = true
	ball = hole_pos
	vel = Vector2.ZERO
	play_sfx("coin", 1.2)
	burst(hole_pos, col("accent"), 24, 300.0)
	var diff := par - strokes
	var pts := maxi(100, 500 + diff * 200)
	if strokes == 1:
		pts += 500
	add_score(pts)
	var label := "Par"
	if strokes == 1:
		label = "HOLE IN ONE!"
	elif diff == 2:
		label = "Eagle!"
	elif diff == 1:
		label = "Birdie!"
	elif diff == -1:
		label = "Bogey"
	elif diff < -1:
		label = str(-diff) + " over par"
	finish_game(true, label + " Hole " + str(level) + " sunk in " + str(strokes) + " (par " + str(par) + "). +" + str(pts) + " points!", label)

func setup_demo() -> void:
	score = 700
	strokes = 2
	total_strokes = 5
	var c := course()
	ball = c.position + Vector2(c.size.x * 0.42, c.size.y * 0.55)
	last_shot = ball
	aim_dir = (hole_pos - ball).normalized()
	aim_power = 0.62
	aiming = true

# ---------- drawing ----------
func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.95, Color("#57cc6a"))
	draw_arc(c, r * 0.95, 0, TAU, 36, Color("#2e7d46"), r * 0.08)
	draw_circle(c + Vector2(r * 0.34, r * 0.3), r * 0.2, Color("#123d24"))
	draw_line(c + Vector2(r * 0.34, r * 0.3), c + Vector2(r * 0.34, -r * 0.72), Color.WHITE, r * 0.07)
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.34, -r * 0.72), c + Vector2(r * 0.92, -r * 0.52), c + Vector2(r * 0.34, -r * 0.3)]), Color("#ff5a5a"))
	draw_circle(c + Vector2(-r * 0.5, r * 0.45), r * 0.17, Color.WHITE)
	draw_arc(c + Vector2(-r * 0.5, r * 0.45), r * 0.17, 0, TAU, 20, Color(0, 0, 0, 0.25), 2.0)

func _draw_ellipse(p: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 36:
		var a := i * TAU / 36.0
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func game_draw() -> void:
	var c := course()
	# fringe + mowing stripes
	rr(c.grow(16.0 * S), Color("#1e7a45"), 42.0 * S, Color(1, 1, 1, 0.35), 3)
	var stripes := 9
	for i in stripes:
		var x := c.position.x + c.size.x * i / stripes
		var colr := Color("#3fae5f") if i % 2 == 0 else Color("#359c54")
		var rect := Rect2(x, c.position.y, c.size.x / stripes + 1.0, c.size.y)
		if i == 0:
			rr(rect, colr, 30.0 * S)
			draw_rect(Rect2(x + 30.0 * S, c.position.y, rect.size.x - 30.0 * S, c.size.y), colr)
		elif i == stripes - 1:
			rr(rect, colr, 30.0 * S)
			draw_rect(Rect2(x, c.position.y, rect.size.x - 30.0 * S, c.size.y), colr)
		else:
			draw_rect(rect, colr)
	# speckles
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	for i in 90:
		draw_circle(c.position + Vector2(r.randf() * c.size.x, r.randf() * c.size.y), 2.4 * S, Color(1, 1, 1, 0.12))
	# sand + water
	for s in sands:
		_draw_ellipse(Vector2(s["p"]) + Vector2(0, 5) * S, float(s["rx"]), float(s["ry"]), Color(0, 0, 0, 0.15))
		_draw_ellipse(Vector2(s["p"]), float(s["rx"]), float(s["ry"]), Color("#ecd9a0"))
		_draw_ellipse(Vector2(s["p"]), float(s["rx"]) * 0.78, float(s["ry"]) * 0.72, Color("#f4e6ba"))
	for w in waters:
		_draw_ellipse(Vector2(w["p"]) + Vector2(0, 5) * S, float(w["rx"]), float(w["ry"]), Color(0, 0, 0, 0.18))
		_draw_ellipse(Vector2(w["p"]), float(w["rx"]), float(w["ry"]), Color("#1d8fc9"))
		_draw_ellipse(Vector2(w["p"]), float(w["rx"]) * 0.8, float(w["ry"]) * 0.74, Color("#35a9dd"))
		for i in 3:
			var wp := Vector2(w["p"]) + Vector2(sin(time * 1.8 + i * 2.1) * float(w["rx"]) * 0.4, (i - 1) * float(w["ry"]) * 0.4)
			draw_arc(wp, 20.0 * S, 0.15 * PI, 0.85 * PI, 16, Color(1, 1, 1, 0.55), 3.0 * S)
	# walls (wooden planks)
	for w in walls:
		var rect: Rect2 = w
		rr(rect, Color("#9a6a42"), 9.0 * S, Color("#6f4a2b"), 3)
		rr(Rect2(rect.position + Vector2(4, 4) * S, rect.size - Vector2(8, 8) * S), Color("#b38155"), 7.0 * S)
	# rocks
	for o in rocks:
		var p := Vector2(o["p"])
		var rad := float(o["r"])
		draw_circle(p + Vector2(0, rad * 0.22), rad, Color(0, 0, 0, 0.18))
		var pts := PackedVector2Array()
		for i in 8:
			var a := i * TAU / 8.0
			pts.append(p + Vector2(cos(a), sin(a)) * rad * (0.85 + 0.15 * sin(i * 2.7)))
		draw_colored_polygon(pts, Color("#9aa3ad"))
		draw_circle(p + Vector2(-rad * 0.3, -rad * 0.3), rad * 0.34, Color("#c3ccd4"))
	# tee markers
	draw_circle(tee + Vector2(0, -34) * S, 9.0 * S, Color("#4cc9f0"))
	draw_circle(tee + Vector2(0, 34) * S, 9.0 * S, Color("#4cc9f0"))
	# hole + flag
	draw_circle(hole_pos + Vector2(0, 3) * S, hole_r() + 5.0 * S, Color("#2e7d46"))
	draw_circle(hole_pos, hole_r(), Color("#0d2b18"))
	draw_arc(hole_pos, hole_r(), 0, TAU, 28, Color(1, 1, 1, 0.7), 3.0 * S)
	var pole_top := hole_pos + Vector2(0, -104) * S
	draw_line(hole_pos, pole_top, Color.WHITE, 5.0 * S)
	var wave := sin(flag_wave) * 7.0 * S
	draw_colored_polygon(PackedVector2Array([pole_top, pole_top + Vector2(62.0 * S, 17.0 * S + wave), pole_top + Vector2(0, 36.0 * S)]), Color("#ff5a5a"))
	text_center(str(level), pole_top + Vector2(17, 18) * S, 22.0 * S, Color.WHITE, 40.0 * S)
	# aim arrow + power
	if aiming and not _ball_moving() and not sunk:
		var length := (70.0 + aim_power * 300.0) * S
		var tip := ball + aim_dir * length
		var pcol := Color("#2ee66b").lerp(Color("#ff5a5a"), aim_power)
		var perp := Vector2(aim_dir.y, -aim_dir.x)
		for i in 7:
			var t := float(i) / 6.0
			draw_circle(ball + aim_dir * (ball_r() + 18.0 * S + t * (length - 30.0 * S)), (7.0 - t * 2.5) * S, Color(pcol, 0.9 - t * 0.35))
		draw_colored_polygon(PackedVector2Array([tip + aim_dir * 22.0 * S, tip + perp * 15.0 * S, tip - perp * 15.0 * S]), pcol)
		# power bar
		var bar := Rect2(W / 2.0 - 190.0 * S, H - 52.0 * S, 380.0 * S, 24.0 * S)
		rr(bar, Color(0, 0, 0, 0.4), 12.0 * S, Color(1, 1, 1, 0.4), 2)
		rr(Rect2(bar.position, Vector2(bar.size.x * aim_power, bar.size.y)), pcol, 12.0 * S)
		text_center("POWER", bar.get_center(), 19.0 * S, Color.WHITE, bar.size.x)
	# ball
	if not sunk:
		draw_circle(ball + Vector2(3, 5) * S, ball_r(), Color(0, 0, 0, 0.25))
		draw_circle(ball, ball_r(), Color.WHITE)
		draw_circle(ball + Vector2(-4, -5) * S, ball_r() * 0.4, Color(1, 1, 1, 0.9))
		for i in 4:
			var a := i * 1.7 + ball.x * 0.01
			draw_circle(ball + Vector2(cos(a), sin(a)) * ball_r() * 0.55, 2.6 * S, Color(0, 0, 0, 0.18))
	# trees on top (canopy overhang)
	for o in trees:
		var p := Vector2(o["p"])
		var rad := float(o["r"])
		draw_circle(p + Vector2(6, 10) * S, rad, Color(0, 0, 0, 0.2))
		draw_circle(p, rad * 0.3, Color("#6f4a2b"))
		draw_circle(p + Vector2(-rad * 0.42, rad * 0.18), rad * 0.62, Color("#1e7a45"))
		draw_circle(p + Vector2(rad * 0.42, rad * 0.18), rad * 0.62, Color("#238a4f"))
		draw_circle(p + Vector2(0, -rad * 0.34), rad * 0.72, Color("#2e9e57"))
		draw_circle(p + Vector2(-rad * 0.24, -rad * 0.52), rad * 0.3, Color("#57cc6a"))
		for i in 3:
			draw_circle(p + Vector2(sin(i * 2.4) * rad * 0.55, cos(i * 1.9) * rad * 0.45), 5.0 * S, Color("#ff5a7a"))
	hud("SCORE  " + str(score), "HOLE  " + str(level))
	chip(Rect2(margin(), top_y() + 70.0 * S, 250.0 * S, 52.0 * S), "STROKES  " + str(strokes) + " / PAR " + str(par), 24.0)
	var diff := strokes - par
	var diff_txt := "EVEN PAR" if diff == 0 else (str(-diff) + " UNDER" if diff < 0 else str(diff) + " OVER")
	chip(Rect2(W - margin() - 308.0 * S, top_y() + 70.0 * S, 250.0 * S, 52.0 * S), diff_txt, 24.0)
