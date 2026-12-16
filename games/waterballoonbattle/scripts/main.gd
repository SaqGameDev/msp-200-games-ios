extends "res://scripts/framework.gd"
# Water Balloon Battle — lead moving targets, fill the soak meter, limited balloons.

var targets: Array = [] # {x, y, dir, speed, type, r, hide}
var balls: Array = [] # {p, v, golden, col}
var aiming: bool = false
var aim_pos := Vector2.ZERO
var cooldown: float = 0.0
var balloons_left: int = 13
var tosses: int = 0
var soak: float = 0.0
var soak_goal: float = 95.0
var splashes: Array = [] # {p, t, col}

const GRAV: float = 980.0
const BALLOON_COLS: Array = ["#ff5d8f", "#4db6e2", "#69f0ae", "#b388ff", "#ff8a65"]

func config() -> Dictionary:
	return {
		"title": "Water Balloon Battle",
		"tagline": "Lead the target, splash the bullseye, fill the soak meter!",
		"howto": "Drag to aim your toss — the dotted arc shows the flight — and release to lob a water balloon. Bullseye boards, rubber ducks and garden gnomes slide back and forth, so lead your target!\n\nCentre splashes soak far more than edge splashes, and every fifth balloon is golden for double soak. Fill the soak meter before your bucket empties!",
		"seed": 19595, "sfx_base": 494.0,
		"music_notes": [493.9, 587.3, 739.99, 587.3, 659.3, 739.99, 880.0, 739.99],
		"palette": {"bg_top": Color("#2fa8d8"), "bg_bottom": Color("#d8f7e3"), "accent": Color("#ff5d8f"), "accent2": Color("#ffd60a"), "panel": Color("#1d6f8e")},
		"over_demo": "Bucket empty on level 2! Lead the fast ducks and save goldens for bullseyes.",
	}

func _field_top() -> float:
	return top_y() + 128.0 * S

func _launcher() -> Vector2:
	return Vector2(W * 0.5, bottom_y() - 178.0 * S)

func _ground_y() -> float:
	return bottom_y() - 96.0 * S

func _golden_next() -> bool:
	return (tosses + 1) % 5 == 0

func game_start() -> void:
	balls.clear()
	splashes.clear()
	aiming = false
	cooldown = 0.0
	tosses = 0
	soak = 0.0
	soak_goal = minf(80.0 + float(level) * 15.0, 140.0)
	balloons_left = maxi(10, 14 - level / 2)
	targets.clear()
	var rows: Array = [0.30, 0.46, 0.62]
	var types: Array = [0, 1, 2] # bullseye, duck, gnome
	for row in 3:
		for k in 2:
			var dir: float = 1.0 if (row + k) % 2 == 0 else -1.0
			targets.append({
				"x": W * (0.24 + 0.52 * float(k)) + rng.randf_range(-30.0, 30.0) * S,
				"y": H * float(rows[row]),
				"dir": dir,
				"speed": (105.0 + float(level) * 22.0 + float(row) * 26.0 + float(k) * 18.0) * S,
				"type": int(types[(row + k) % 3]),
				"r": (54.0 if int(types[(row + k) % 3]) == 0 else 46.0) * S,
				"hide": 0.0,
			})
	set_hint("Drag to aim, release to toss • Lead the targets!")

func _flight_vel(to: Vector2) -> Vector2:
	var from: Vector2 = _launcher()
	var dist: float = from.distance_to(to)
	var t: float = clampf(dist / (680.0 * S), 0.55, 1.2)
	return Vector2((to.x - from.x) / t, (to.y - from.y - 0.5 * GRAV * S * t * t) / t)

func game_press(pos: Vector2) -> void:
	if cooldown <= 0.0 and balloons_left > 0 and pos.y < _launcher().y + 30.0 * S:
		aiming = true
		aim_pos = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if aiming:
		aim_pos = pos

func game_release(pos: Vector2) -> void:
	if not aiming:
		return
	aiming = false
	aim_pos = pos
	if balloons_left <= 0 or cooldown > 0.0:
		return
	var golden: bool = _golden_next()
	balls.append({
		"p": _launcher(), "v": _flight_vel(aim_pos), "golden": golden,
		"col": Color("#ffd60a") if golden else Color(BALLOON_COLS[tosses % BALLOON_COLS.size()]),
	})
	balloons_left -= 1
	tosses += 1
	cooldown = 0.55
	play_sfx("shoot", 1.3 if golden else 1.05)
	if golden:
		floater(_launcher() + Vector2(0, -90.0 * S), "GOLDEN BALLOON!", Color("#ffd60a"))

func _splash(p: Vector2, colr: Color) -> void:
	splashes.append({"p": p, "t": 0.0, "col": colr})
	burst(p, Color(0.45, 0.8, 1.0, 0.95), 24, 320.0)
	play_sfx("splash")

func game_update(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	for tg in targets:
		tg["hide"] = maxf(0.0, float(tg["hide"]) - delta)
		var x: float = float(tg["x"]) + float(tg["dir"]) * float(tg["speed"]) * delta
		var r: float = float(tg["r"])
		if x < r + 14.0 * S:
			x = r + 14.0 * S
			tg["dir"] = 1.0
		elif x > W - r - 14.0 * S:
			x = W - r - 14.0 * S
			tg["dir"] = -1.0
		tg["x"] = x
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var v: Vector2 = Vector2(b["v"]) + Vector2(0, GRAV * S) * delta
		var p: Vector2 = Vector2(b["p"]) + v * delta
		b["v"] = v
		b["p"] = p
		var done: bool = false
		for tg in targets:
			if float(tg["hide"]) > 0.0:
				continue
			var tp := Vector2(float(tg["x"]), float(tg["y"]))
			var dist: float = p.distance_to(tp)
			if dist < float(tg["r"]) + 14.0 * S:
				var frac: float = dist / float(tg["r"])
				var gain: float = 18.0 if frac < 0.38 else (12.0 if frac < 0.72 else 7.0)
				if bool(b["golden"]):
					gain *= 2.0
				soak += gain
				add_score(int(gain) * 10)
				tg["hide"] = 1.25
				_splash(p, Color(b["col"]))
				var label: String = "BULLSEYE SOAK +" if frac < 0.38 else ("SOAK +" if frac < 0.72 else "EDGE SOAK +")
				floater(tp + Vector2(0, -float(tg["r"]) - 26.0 * S), label + str(int(gain)), Color("#bfe9f7"))
				done = true
				if soak >= soak_goal:
					var bonus: int = balloons_left * 40
					add_score(bonus)
					finish_game(true, "Soak meter full on level " + str(level) + "! +" + str(bonus) + " for balloons to spare. Targets speed up...", "Totally Soaked!")
					return
				break
		if not done and p.y > _ground_y():
			_splash(Vector2(p.x, _ground_y()), Color(b["col"]))
			floater(Vector2(p.x, _ground_y() - 44.0 * S), "MISS", Color(1, 1, 1, 0.85))
			done = true
		if done or p.x < -70.0 * S or p.x > W + 70.0 * S:
			balls.remove_at(i)
	for sp in splashes:
		sp["t"] = float(sp["t"]) + delta
	splashes = splashes.filter(func(sp): return float(sp["t"]) < 0.75)
	if balloons_left <= 0 and balls.is_empty() and soak < soak_goal:
		finish_game(false, "Bucket empty at " + str(int(soak)) + " of " + str(int(soak_goal)) + " soak. Centre splashes soak the most!")

func setup_demo() -> void:
	level = 2
	game_start()
	score = 720
	soak = soak_goal * 0.58
	balloons_left = 8
	tosses = 4
	aiming = true
	aim_pos = Vector2(W * 0.7, H * 0.44)
	balls.append({"p": Vector2(W * 0.38, H * 0.68), "v": Vector2(210.0, -330.0) * S,
		"golden": false, "col": Color("#4db6e2")})
	splashes.append({"p": Vector2(W * 0.24, H * 0.46), "t": 0.18, "col": Color("#ff5d8f")})
	if targets.size() > 2:
		targets[2]["hide"] = 0.9

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#8fe0f2"))
	draw_circle(c + Vector2(0, r * 1.0), r * 0.68, Color("#8fce6a"))
	_draw_target(c + Vector2(r * 0.44, r * 0.18), r * 0.46, 0, 1.0)
	_draw_balloon(c + Vector2(-r * 0.42, -r * 0.44), r * 0.34, Color("#ff5d8f"))
	_draw_target(c + Vector2(-r * 0.58, r * 0.52), r * 0.34, 1, 1.0)
	for i in 8:
		var a: float = float(i) * TAU / 8.0 + 0.3
		var sp: Vector2 = c + Vector2(r * 0.3, -r * 0.14) + Vector2(cos(a), sin(a)) * r * 0.3
		draw_circle(sp, r * 0.055, Color("#4db6e2"))

func _draw_balloon(p: Vector2, r: float, colr: Color) -> void:
	var pts := PackedVector2Array()
	for i in 21:
		var a: float = float(i) / 20.0 * TAU
		pts.append(p + Vector2(cos(a) * r * 0.82, sin(a) * r))
	draw_colored_polygon(pts, colr)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-r * 0.24, r * 0.92), p + Vector2(r * 0.24, r * 0.92), p + Vector2(0, r * 1.3)]), colr.darkened(0.15))
	draw_circle(p + Vector2(-r * 0.3, -r * 0.36), r * 0.24, Color(1, 1, 1, 0.75))

func _draw_target(p: Vector2, r: float, type: int, dir: float) -> void:
	if type == 0:
		# bullseye board on a stand
		draw_line(p + Vector2(-r * 0.4, r * 0.7), p + Vector2(-r * 0.62, r * 1.45), Color("#8a5a2b"), r * 0.16)
		draw_line(p + Vector2(r * 0.4, r * 0.7), p + Vector2(r * 0.62, r * 1.45), Color("#8a5a2b"), r * 0.16)
		var rings: Array = [[1.0, "#ffffff"], [0.78, "#ff5d8f"], [0.56, "#ffffff"], [0.36, "#ff5d8f"], [0.18, "#ffd60a"]]
		for ring in rings:
			draw_circle(p, r * float(ring[0]), Color(ring[1]))
		draw_arc(p, r, 0, TAU, 36, Color("#d8e6ee"), r * 0.06)
	elif type == 1:
		# rubber duck
		var bob: float = sin(time * 3.0 + p.x * 0.04) * r * 0.06
		var q: Vector2 = p + Vector2(0, bob)
		draw_circle(q + Vector2(0, r * 0.34), r * 0.78, Color(0.45, 0.8, 1.0, 0.35))
		var body := PackedVector2Array()
		for i in 21:
			var a: float = float(i) / 20.0 * TAU
			body.append(q + Vector2(cos(a) * r * 0.92, r * 0.22 + sin(a) * r * 0.58))
		draw_colored_polygon(body, Color("#ffd60a"))
		draw_colored_polygon(PackedVector2Array([
			q + Vector2(-dir * r * 0.78, r * 0.05), q + Vector2(-dir * r * 1.18, -r * 0.42),
			q + Vector2(-dir * r * 0.34, -r * 0.3)]), Color("#ffd60a"))
		draw_circle(q + Vector2(dir * r * 0.52, -r * 0.42), r * 0.52, Color("#ffd60a"))
		draw_circle(q + Vector2(dir * r * 1.02, -r * 0.34), r * 0.24, Color("#fb8c00"))
		draw_circle(q + Vector2(dir * r * 0.66, -r * 0.56), r * 0.11, Color("#263238"))
		draw_circle(q + Vector2(-dir * r * 0.08, r * 0.22), r * 0.4, Color("#f2c94c"))
	else:
		# garden gnome: tall hat, beard, nose
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-r * 0.72, r * 1.05), p + Vector2(r * 0.72, r * 1.05),
			p + Vector2(r * 0.5, r * 0.1), p + Vector2(-r * 0.5, r * 0.1)]), Color("#43a047"))
		var beard := PackedVector2Array()
		for i in 15:
			var a: float = float(i) / 14.0 * PI
			beard.append(p + Vector2(cos(a) * r * 0.62, -r * 0.05 + sin(a) * r * 0.95))
		draw_colored_polygon(beard, Color("#eceff1"))
		draw_circle(p + Vector2(0, -r * 0.18), r * 0.34, Color("#ffd9a0"))
		draw_circle(p + Vector2(0, -r * 0.02), r * 0.2, Color("#ffb59d"))
		draw_circle(p + Vector2(-r * 0.24, -r * 0.34), r * 0.09, Color("#263238"))
		draw_circle(p + Vector2(r * 0.24, -r * 0.34), r * 0.09, Color("#263238"))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(-r * 0.66, -r * 0.42), p + Vector2(r * 0.66, -r * 0.42),
			p + Vector2(dir * r * 0.2, -r * 1.5)]), Color("#e53935"))
		draw_circle(p + Vector2(dir * r * 0.2, -r * 1.5), r * 0.16, Color.WHITE)

func game_draw() -> void:
	var gy: float = _ground_y()
	# fence + grass
	for i in 9:
		var fx: float = float(i) / 8.0 * W
		rr(Rect2(fx - 26.0 * S, gy - 128.0 * S, 52.0 * S, 132.0 * S), Color("#d9b878"), 10.0 * S)
	draw_rect(Rect2(0, gy - 92.0 * S, W, 20.0 * S), Color("#c9a86a"))
	draw_rect(Rect2(0, gy, W, H - gy), Color("#8fce6a"))
	draw_circle(Vector2(W * 0.12, gy + 120.0 * S), W * 0.4, Color("#7cb85c"))
	# row rails + direction chevrons
	for tg in targets:
		pass
	var row_ys: Array = [H * 0.30, H * 0.46, H * 0.62]
	for ry in row_ys:
		draw_line(Vector2(18.0 * S, float(ry) + 66.0 * S), Vector2(W - 18.0 * S, float(ry) + 66.0 * S),
			Color(1, 1, 1, 0.4), 5.0 * S)
	# targets (hidden ones show a fading splash ring)
	for tg in targets:
		var tp := Vector2(float(tg["x"]), float(tg["y"]))
		if float(tg["hide"]) > 0.0:
			var a: float = clampf(float(tg["hide"]) / 1.25, 0.0, 1.0)
			draw_arc(tp, float(tg["r"]) * (1.15 - a * 0.3), 0, TAU, 32, Color(0.45, 0.8, 1.0, a * 0.8), 5.0 * S)
		else:
			_draw_target(tp, float(tg["r"]), int(tg["type"]), float(tg["dir"]))
	# aim arc + reticle
	if aiming:
		var v: Vector2 = _flight_vel(aim_pos)
		var p: Vector2 = _launcher()
		var vv: Vector2 = v
		for i in 22:
			var dt: float = 0.055
			vv += Vector2(0, GRAV * S) * dt
			p += vv * dt
			if p.y > gy:
				break
			draw_circle(p, 6.5 * S, Color(1, 1, 1, 0.9 - float(i) * 0.03))
		draw_arc(aim_pos, 30.0 * S, 0, TAU, 28, Color.WHITE, 4.0 * S)
		draw_arc(aim_pos, 8.0 * S, 0, TAU, 16, Color("#ff5d8f"), 4.0 * S)
		for k in 4:
			var a: float = float(k) * PI / 2.0
			draw_line(aim_pos + Vector2(cos(a), sin(a)) * 36.0 * S,
				aim_pos + Vector2(cos(a), sin(a)) * 50.0 * S, Color.WHITE, 4.0 * S)
	# flying balloons (squash with speed)
	for b in balls:
		var bp: Vector2 = b["p"]
		draw_circle(Vector2(bp.x, gy - 4.0 * S), 20.0 * S, Color(0.2, 0.45, 0.35, 0.25))
		_draw_balloon(bp, 27.0 * S, Color(b["col"]))
		if bool(b["golden"]):
			draw_arc(bp, 38.0 * S, 0, TAU, 28, Color(1, 0.84, 0.2, 0.8), 4.0 * S)
	# splash starbursts
	for sp in splashes:
		var sp_p: Vector2 = sp["p"]
		var a2: float = 1.0 - float(sp["t"]) / 0.75
		for k in 9:
			var ang: float = float(k) * TAU / 9.0 + 0.3
			var tip: Vector2 = sp_p + Vector2(cos(ang), sin(ang)) * 62.0 * S * (1.0 - a2 * 0.35)
			draw_line(sp_p, tip, Color(0.45, 0.8, 1.0, a2), 6.0 * S)
			draw_circle(tip, 7.0 * S * a2, Color(0.6, 0.88, 1.0, a2))
		draw_circle(sp_p, 20.0 * S * a2, Color(0.75, 0.93, 1.0, a2 * 0.9))
	# launcher: bucket of balloons + next balloon
	var lp: Vector2 = _launcher()
	if balloons_left > 0 and cooldown <= 0.0 and not aiming:
		_draw_balloon(lp + Vector2(0, -34.0 * S + sin(time * 3.0) * 5.0 * S), 27.0 * S,
			Color("#ffd60a") if _golden_next() else Color(BALLOON_COLS[tosses % BALLOON_COLS.size()]))
		if _golden_next():
			text_center("GOLDEN NEXT!", lp + Vector2(0, -104.0) * S, 24.0 * S, Color("#b8860b"), 300.0 * S)
	for k in 3:
		_draw_balloon(lp + Vector2((float(k) - 1.0) * 44.0, 34.0) * S, 21.0 * S,
			Color(BALLOON_COLS[(tosses + k) % BALLOON_COLS.size()]))
	draw_colored_polygon(PackedVector2Array([
		lp + Vector2(-86.0, 44.0) * S, lp + Vector2(86.0, 44.0) * S,
		lp + Vector2(70.0, 118.0) * S, lp + Vector2(-70.0, 118.0) * S]), Color("#ff7043"))
	rr(Rect2(lp + Vector2(-92.0, 32.0) * S, Vector2(184.0, 26.0) * S), Color("#e64a19"), 12.0 * S)
	hud("SCORE  " + str(score))
	# soak meter bar (left) + balloons chip (right)
	var bar := Rect2(margin(), top_y() + 66.0 * S, 380.0 * S, 50.0 * S)
	rr(bar, Color(0, 0, 0, 0.42), 25.0 * S, Color(1, 1, 1, 0.35), 2)
	var frac: float = clampf(soak / soak_goal, 0.0, 1.0)
	if frac > 0.01:
		rr(Rect2(bar.position + Vector2(5.0, 5.0) * S, Vector2((bar.size.x - 10.0 * S) * frac, bar.size.y - 10.0 * S)),
			Color("#4db6e2"), 20.0 * S)
	text_center("SOAK " + str(int(soak)) + "/" + str(int(soak_goal)) + "  LV " + str(level), bar.get_center(), 24.0 * S, Color.WHITE, bar.size.x)
	chip(Rect2(W - margin() - 180.0 * S, top_y() + 66.0 * S, 180.0 * S, 50.0 * S),
		"🎈 x " + str(balloons_left), 26.0)
