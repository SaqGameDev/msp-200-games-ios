extends "res://scripts/framework.gd"
# Archery Target Master — sway/breathing aim, wind, hold-to-draw power, ring scoring.

const ARROWS_PER_END := 3
const ENDS := 2

var arrow_num: int = 0 # arrows shot
var total_arrows: int = 6
var target_score: int = 42
var points: int = 0
var hits: Array = [] # {pos: Vector2 (offset from centre, in target radii), pts: int, x: bool}
var aim: Vector2 = Vector2.ZERO # offset from centre, in target radii
var drawing: bool = false
var draw_power: float = 0.0
var wind: float = 0.0 # -1..1, pushes arrow sideways
var phase: String = "aim" # aim, fly, pause
var phase_t: float = 0.0
var fly_from: Vector2 = Vector2.ZERO
var fly_to: Vector2 = Vector2.ZERO
var last_pts: int = -1
var msg: String = ""
var msg_t: float = 0.0
var breath_t: float = 0.0
var finished: bool = false

func config() -> Dictionary:
	return {
		"title": "Archery Target Master",
		"tagline": "Breathe, hold, loose — chase the gold!",
		"howto": "Press and hold anywhere to draw the bow, drag while holding to aim, and release to loose the arrow. Arrow keys aim and holding Space draws on a keyboard.\n\nYour aim point sways with your breathing, and the longer you hold at full draw the more it wanders — so loose in the calm moment. Draw power matters too: under-drawn arrows drop low, over-held shots shake.\n\nCheck the wind flag before every shot: wind pushes the arrow sideways, stronger every level. Rings score 10 down to 1, and the tiny X-ring in the very centre is worth 11.\n\nTwo ends of three arrows. Reach the tournament target score to win!",
		"seed": 11939, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 587.3, 783.99, 659.3],
		"palette": {"bg_top": Color("#2a6f4e"), "bg_bottom": Color("#173f2c"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#123524")},
		"over_demo": "Just outside the gold — steady that breathing and shoot again!",
	}

func target_center() -> Vector2:
	return Vector2(W * 0.5, H * 0.40)

func target_r() -> float:
	return minf(W * 0.40, H * 0.27)

func game_start() -> void:
	total_arrows = ARROWS_PER_END * ENDS
	arrow_num = 0
	points = 0
	hits.clear()
	aim = Vector2.ZERO
	drawing = false
	draw_power = 0.0
	phase = "aim"
	phase_t = 0.0
	last_pts = -1
	msg = ""
	msg_t = 0.0
	breath_t = 0.0
	finished = false
	target_score = mini(38 + level * 4, 58)
	_roll_wind()
	set_hint("Hold to draw, drag to aim, release to loose!")

func _roll_wind() -> void:
	var strength := minf(0.25 + float(level) * 0.13, 1.0)
	wind = rng.randf_range(-strength, strength)

func sway() -> Vector2:
	# Breathing sway, steadier mid-draw, shaky when over-held.
	var amp := 0.055 + float(level) * 0.006
	if drawing:
		if draw_power > 0.55 and draw_power < 0.9:
			amp *= 0.55
		elif draw_power >= 0.9:
			amp *= 1.5
	return Vector2(sin(breath_t * 1.35) * amp, sin(breath_t * 2.05 + 1.2) * amp * 0.8)

func ring_points(off: Vector2) -> int:
	var d := off.length()
	if d <= 0.055:
		return 11 # X-ring
	if d > 1.0:
		return 0
	return clampi(11 - int(ceil(d * 10.0)), 1, 10)

func game_press(pos: Vector2) -> void:
	if phase != "aim" or finished:
		return
	drawing = true
	draw_power = 0.0
	_update_aim(pos)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if drawing and phase == "aim":
		_update_aim(pos)

func _update_aim(pos: Vector2) -> void:
	var off := (pos - target_center()) / target_r()
	aim = off.limit_length(1.25)

func game_release(_pos: Vector2) -> void:
	if drawing and phase == "aim":
		_loose()

func game_key(k: int, pressed: bool) -> void:
	if phase != "aim" or finished:
		return
	var step := 0.045
	if pressed:
		match k:
			KEY_LEFT, KEY_A: aim.x = clampf(aim.x - step, -1.25, 1.25)
			KEY_RIGHT, KEY_D: aim.x = clampf(aim.x + step, -1.25, 1.25)
			KEY_UP, KEY_W: aim.y = clampf(aim.y - step, -1.25, 1.25)
			KEY_DOWN, KEY_S: aim.y = clampf(aim.y + step, -1.25, 1.25)
			KEY_SPACE, KEY_ENTER:
				if not drawing:
					drawing = true
					draw_power = 0.0
	elif k == KEY_SPACE or k == KEY_ENTER:
		if drawing:
			_loose()

func _loose() -> void:
	drawing = false
	if draw_power < 0.18:
		set_hint("Draw further — hold longer before releasing!")
		draw_power = 0.0
		play_sfx("hit", 0.8)
		return
	var hit := aim + sway()
	hit.x += wind * 0.16
	# Under-drawn arrows drop; a touch of random spread grows when over-held.
	hit.y += (0.85 - draw_power) * 0.38 if draw_power < 0.85 else 0.0
	var spread := 0.012 + (0.05 if draw_power > 0.96 else 0.0)
	hit += Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
	fly_from = Vector2(W * 0.5, H * 0.90)
	fly_to = target_center() + hit * target_r()
	phase = "fly"
	phase_t = 0.0
	play_sfx("shoot", 0.9 + draw_power * 0.4)
	# Stash pending hit in hits via a marker entry resolved on landing.
	hits.append({"pos": hit, "pts": -1, "x": false})

func game_update(delta: float) -> void:
	breath_t += delta
	msg_t = maxf(0.0, msg_t - delta)
	if finished:
		return
	if drawing and phase == "aim":
		draw_power = minf(1.0, draw_power + delta / 1.15)
	if phase == "fly":
		phase_t += delta
		if phase_t >= 0.38:
			_land()
	elif phase == "pause":
		phase_t += delta
		if phase_t >= 1.05:
			if arrow_num >= total_arrows:
				_finish()
			else:
				phase = "aim"
				aim = Vector2.ZERO
				draw_power = 0.0
				_roll_wind()
				if arrow_num == ARROWS_PER_END:
					msg = "End 2 — fresh target face!"
					msg_t = 1.2
					hits.clear()
				set_hint("Arrow " + str(arrow_num + 1) + " of " + str(total_arrows) + " — check the wind!")

func _land() -> void:
	var entry: Dictionary = hits[hits.size() - 1]
	var off: Vector2 = entry["pos"]
	var pts := ring_points(off)
	entry["pts"] = pts
	entry["x"] = pts == 11
	last_pts = pts
	arrow_num += 1
	points += pts
	add_score(pts * 22 + (60 if pts == 11 else 0))
	phase = "pause"
	phase_t = 0.0
	var land_pos := target_center() + off * target_r()
	if pts == 11:
		msg = "X-RING! 11 points!"
		play_sfx("coin", 1.3)
		burst(land_pos, col("accent2"), 30, 340.0)
		add_shake(3.0)
	elif pts >= 9:
		msg = "Gold! " + str(pts) + " points"
		play_sfx("coin", 1.1)
		burst(land_pos, col("accent2"), 20, 280.0)
	elif pts >= 7:
		msg = "Red ring — " + str(pts) + " points"
		play_sfx("pop", 1.1)
	elif pts >= 1:
		msg = str(pts) + " point" + ("s" if pts > 1 else "") + " — adjust for wind and sway"
		play_sfx("hit", 1.0)
	else:
		msg = "Missed the face!"
		play_sfx("lose", 1.25)
		add_shake(5.0)
	msg_t = 1.1
	floater(land_pos + Vector2(0, -56.0 * S), "+" + str(pts), col("accent2") if pts >= 9 else Color.WHITE)
	# Early finish if target is mathematically out of reach / already safe at end.
	if arrow_num >= total_arrows:
		pass

func _finish() -> void:
	finished = true
	add_score(points * 6)
	if points >= target_score:
		finish_game(true, "Tournament total " + str(points) + " / 66, beating the " + str(target_score) + " target. Wind and sway grow at level " + str(level + 1) + "!")
	else:
		finish_game(false, "Tournament total " + str(points) + " / 66, short of the " + str(target_score) + " target. Aim off for the wind and loose while the sway is calm.")

func setup_demo() -> void:
	score = 720
	arrow_num = 5
	points = 44
	target_score = 42
	phase = "aim"
	drawing = true
	draw_power = 0.42
	aim = Vector2(0.10, -0.06)
	wind = 0.45
	breath_t = 1.4
	hits = [
		{"pos": Vector2(0.16, 0.10), "pts": 9, "x": false},
		{"pos": Vector2(0.04, 0.03), "pts": 11, "x": true},
	]

func _ring_color(ring: int) -> Color:
	# ring 10 (centre) .. 1 (edge)
	if ring >= 9:
		return Color("#ffd60a")
	if ring >= 7:
		return Color("#e63946")
	if ring >= 5:
		return Color("#38b6ff")
	if ring >= 3:
		return Color("#22293a")
	return Color("#f4f1e6")

func _draw_target(c: Vector2, r: float) -> void:
	# Stand + shadow.
	draw_circle(c + Vector2(10.0 * S, r * 1.06), r * 0.72, Color(0, 0, 0, 0.22))
	draw_line(c + Vector2(-r * 0.42, r * 0.55), c + Vector2(-r * 0.72, r * 1.28), Color("#6a4a26"), 13.0 * S)
	draw_line(c + Vector2(r * 0.42, r * 0.55), c + Vector2(r * 0.72, r * 1.28), Color("#6a4a26"), 13.0 * S)
	draw_line(c + Vector2(0, r * 0.7), c + Vector2(0, r * 1.28), Color("#54381c"), 11.0 * S)
	# Boss + rings outside-in.
	draw_circle(c, r * 1.045, Color("#c9a86a"))
	for ring in range(1, 11):
		var rr2 := r * float(11 - ring) / 10.0
		draw_circle(c, rr2, _ring_color(ring))
		draw_arc(c, rr2, 0, TAU, 48, Color(0, 0, 0, 0.28), 2.0 * S)
	# X-ring + centre cross.
	draw_arc(c, r * 0.055, 0, TAU, 24, Color("#8a6d00"), 3.0 * S)
	draw_line(c + Vector2(-r * 0.035, 0), c + Vector2(r * 0.035, 0), Color("#8a6d00"), 2.5 * S)
	draw_line(c + Vector2(0, -r * 0.035), c + Vector2(0, r * 0.035), Color("#8a6d00"), 2.5 * S)
	# Ring numbers at the top of each band.
	for ring in [10, 8, 6, 4, 2]:
		var rr2 := r * (float(11 - ring) / 10.0 - 0.05)
		var tc := Color("#5a4a00") if ring >= 9 else (Color.WHITE if ring >= 3 else Color("#333a45"))
		text_center(str(ring), c + Vector2(0, -rr2), 19.0 * S, tc, 40.0 * S)

func _draw_arrow_stuck(c: Vector2, r: float, off: Vector2) -> void:
	var tip := c + off * r
	var tail := tip + Vector2(r * 0.30, r * 0.34)
	draw_line(tail, tip, Color("#8a5a2b"), 6.0 * S)
	draw_circle(tip, 5.0 * S, Color(0, 0, 0, 0.35))
	for side in [-1.0, 1.0]:
		var f1 := tail + Vector2(side * r * 0.07, -r * 0.02)
		var f2 := tail - Vector2(r * 0.05, r * 0.06) + Vector2(side * r * 0.09, 0)
		draw_colored_polygon(PackedVector2Array([tail, f1, f2]), col("accent"))

func _draw_bow() -> void:
	var c := Vector2(W * 0.5, H * 0.885)
	var bow_r := 150.0 * S
	var pull := draw_power * 54.0 * S if drawing else 0.0
	# Limbs as an arc opening upward toward the target.
	var pts := PackedVector2Array()
	for i in 25:
		var a := lerpf(PI * 1.18, PI * 1.82, float(i) / 24.0)
		pts.append(c + Vector2(cos(a) * bow_r * 1.35, sin(a) * bow_r) + Vector2(0, bow_r * 0.55))
	for i in pts.size() - 1:
		draw_line(pts[i], pts[i + 1], Color("#6a4a26"), 13.0 * S)
		draw_line(pts[i] + Vector2(0, -3.0 * S), pts[i + 1] + Vector2(0, -3.0 * S), Color("#a9743f"), 5.0 * S)
	var top_tip := pts[0]
	var bot_tip := pts[pts.size() - 1]
	var nock := c + Vector2(0, -bow_r * 0.42 + pull)
	draw_line(top_tip, nock, Color(1, 1, 1, 0.85), 3.0 * S)
	draw_line(bot_tip, nock, Color(1, 1, 1, 0.85), 3.0 * S)
	# Nocked arrow pointing up-screen.
	if phase == "aim":
		var tip := nock + Vector2(0, -bow_r * 0.62)
		draw_line(nock, tip, Color("#c9a86a"), 6.0 * S)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -18.0 * S), tip + Vector2(-8.0 * S, 4.0 * S), tip + Vector2(8.0 * S, 4.0 * S)]), Color("#8d93a3"))
		for side in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([nock, nock + Vector2(side * 20.0 * S, -6.0 * S), nock + Vector2(side * 6.0 * S, 18.0 * S)]), col("accent"))
	# Grip hand.
	draw_circle(c + Vector2(0, -bow_r * 0.42), 15.0 * S, Color("#d99a63"))

func draw_emblem(c: Vector2, r: float) -> void:
	var save_hits := hits
	hits = []
	_draw_target(c + Vector2(r * 0.18, -r * 0.05), r * 0.78)
	_draw_arrow_stuck(c + Vector2(r * 0.18, -r * 0.05), r * 0.78, Vector2(0.05, 0.02))
	_draw_arrow_stuck(c + Vector2(r * 0.18, -r * 0.05), r * 0.78, Vector2(-0.30, 0.22))
	hits = save_hits
	# Bow at left.
	var bc := c + Vector2(-r * 0.72, r * 0.05)
	var pts := PackedVector2Array()
	for i in 21:
		var a := lerpf(-PI * 0.42, PI * 0.42, float(i) / 20.0)
		pts.append(bc + Vector2(cos(a) * r * 0.34, sin(a) * r * 0.88))
	for i in pts.size() - 1:
		draw_line(pts[i], pts[i + 1], Color("#6a4a26"), r * 0.07)
	draw_line(pts[0], bc + Vector2(-r * 0.10, 0), Color.WHITE, r * 0.025)
	draw_line(pts[pts.size() - 1], bc + Vector2(-r * 0.10, 0), Color.WHITE, r * 0.025)
	draw_line(bc + Vector2(-r * 0.10, 0), c + Vector2(r * 0.10, -r * 0.02), Color("#c9a86a"), r * 0.04)

func game_draw() -> void:
	# Range: grass, distance markers, trees.
	rr(Rect2(0, H * 0.62, W, H * 0.38), Color(0.10, 0.34, 0.20, 0.65), 0)
	for i in 6:
		var tx := W * (0.06 + float(i) * 0.18)
		var ty := H * 0.16 + float(i % 2) * 26.0 * S
		draw_circle(Vector2(tx, ty), 40.0 * S, Color("#1d5c3a"))
		draw_circle(Vector2(tx - 14.0 * S, ty - 12.0 * S), 27.0 * S, Color("#2e7d4f"))
		rr(Rect2(tx - 5.0 * S, ty + 30.0 * S, 10.0 * S, 42.0 * S), Color("#54381c"), 4.0 * S)
	for i in 4:
		var ly := H * (0.66 + float(i) * 0.085)
		draw_line(Vector2(margin(), ly), Vector2(W - margin(), ly), Color(1, 1, 1, 0.20), 3.0 * S)
	var c := target_center()
	var r := target_r()
	_draw_target(c, r)
	for h in hits:
		if int(h["pts"]) >= 0:
			_draw_arrow_stuck(c, r, Vector2(h["pos"]))
	# Flying arrow.
	if phase == "fly":
		var t := clampf(phase_t / 0.38, 0.0, 1.0)
		var p := fly_from.lerp(fly_to, t) + Vector2(0, -sin(t * PI) * 60.0 * S)
		var sc := lerpf(1.25, 0.55, t) * S
		draw_line(p + Vector2(26.0 * sc, 34.0 * sc), p, Color("#c9a86a"), 6.0 * sc)
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(12.0 * sc, 10.0 * sc), p + Vector2(-2.0 * sc, 16.0 * sc)]), Color("#8d93a3"))
		for side in [-1.0, 1.0]:
			var tail := p + Vector2(26.0 * sc, 34.0 * sc)
			draw_colored_polygon(PackedVector2Array([tail, tail + Vector2(side * 18.0 * sc, -4.0 * sc), tail + Vector2(side * 4.0 * sc, 16.0 * sc)]), col("accent"))
	# Aim reticle with sway.
	if phase == "aim" and state == State.PLAY:
		var ap := c + (aim + sway()) * r
		var colr := Color("#2ee66b") if drawing and draw_power > 0.55 and draw_power < 0.92 else Color.WHITE
		draw_arc(ap, 30.0 * S, 0, TAU, 32, colr, 4.0 * S)
		draw_arc(ap, 7.0 * S, 0, TAU, 16, colr, 3.0 * S)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(ap + d * 36.0 * S, ap + d * 50.0 * S, colr, 4.0 * S)
	_draw_bow()
	# Wind flag + indicator.
	var flag_base := Vector2(W - margin() - 70.0 * S, H * 0.175)
	rr(Rect2(flag_base - Vector2(74, 44) * S, Vector2(148, 88) * S), Color(0, 0, 0, 0.42), 16.0 * S, Color(1, 1, 1, 0.3), 1)
	text_center("WIND", flag_base + Vector2(0, -26.0 * S), 20.0 * S, Color(1, 1, 1, 0.85), 130.0 * S)
	draw_line(flag_base + Vector2(0, -12.0 * S), flag_base + Vector2(0, 34.0 * S), Color("#c9d2da"), 5.0 * S)
	var flen := (14.0 + absf(wind) * 46.0) * S
	var fdir := 1.0 if wind >= 0.0 else -1.0
	var wave := sin(time * 6.0) * 5.0 * S * absf(wind)
	draw_colored_polygon(PackedVector2Array([
		flag_base + Vector2(0, -12.0 * S),
		flag_base + Vector2(fdir * flen, -4.0 * S + wave),
		flag_base + Vector2(0, 6.0 * S)]), col("accent"))
	text_center(("CALM" if absf(wind) < 0.08 else ("→ " if wind > 0.0 else "← ") + str(int(absf(wind) * 10.0))),
		flag_base + Vector2(0, 52.0 * S), 20.0 * S, Color.WHITE, 130.0 * S)
	# Score card.
	chip(Rect2(margin(), top_y() + 66.0 * S, 330.0 * S, 50.0 * S),
		"POINTS " + str(points) + " / TARGET " + str(target_score), 23.0)
	chip(Rect2(margin(), top_y() + 124.0 * S, 330.0 * S, 50.0 * S),
		"END " + str(mini(arrow_num / ARROWS_PER_END + 1, ENDS)) + "  ARROW " + str(mini(arrow_num + 1, total_arrows)) + "/" + str(total_arrows), 23.0)
	# Arrow pips for this end.
	for i in ARROWS_PER_END:
		var idx := (arrow_num / ARROWS_PER_END) * ARROWS_PER_END + i
		var pip := Vector2(W * 0.5 - 52.0 * S + float(i) * 52.0 * S, H * 0.705)
		draw_circle(pip, 21.0 * S, Color(0, 0, 0, 0.45))
		draw_arc(pip, 21.0 * S, 0, TAU, 24, Color(1, 1, 1, 0.5), 2.5 * S)
		var local := i
		if local < hits.size() and int(hits[local]["pts"]) >= 0:
			text_center(str(int(hits[local]["pts"])), pip, 24.0 * S, col("accent2"), 44.0 * S)
		elif idx == arrow_num:
			draw_circle(pip, 7.0 * S, col("accent2"))
	# Draw power meter.
	var pm := Rect2(W * 0.5 - 190.0 * S, H * 0.745, 380.0 * S, 34.0 * S)
	rr(pm, Color(0, 0, 0, 0.48), 17.0 * S, Color(1, 1, 1, 0.35), 1)
	rr(Rect2(pm.position.x + pm.size.x * 0.55, pm.position.y + 3.0 * S, pm.size.x * 0.37, pm.size.y - 6.0 * S), Color(0.18, 0.9, 0.42, 0.55), 12.0 * S)
	if draw_power > 0.02:
		rr(Rect2(pm.position + Vector2(3, 3) * S, Vector2((pm.size.x - 6.0 * S) * draw_power, pm.size.y - 6.0 * S)),
			Color("#2ee66b") if draw_power < 0.92 else Color("#ff4757"), 13.0 * S)
	text_center("DRAW POWER", pm.get_center() + Vector2(0, -32.0 * S), 21.0 * S, Color(1, 1, 1, 0.9), 300.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.665), 36.0 * S, col("accent2"), W - 120.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "LV " + str(level) + "  ARCHERY")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
