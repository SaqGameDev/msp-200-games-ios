extends "res://scripts/framework.gd"
# Darts Championship 501 — real sectors/doubles/trebles/bull, bust rule, double-out vs AI.

const SECTORS := [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
# Radius bands as fraction of board radius (double ring outer = 1.0).
const R_BULL_IN := 0.075
const R_BULL_OUT := 0.17
const R_TREBLE_IN := 0.50
const R_TREBLE_OUT := 0.60
const R_DOUBLE_IN := 0.90
const R_DOUBLE_OUT := 1.0

var remaining: int = 501
var ai_remaining: int = 501
var visit_start: int = 501
var darts_this_visit: int = 0
var visit_score: int = 0
var visit_no: int = 1
var max_visits: int = 14
var aim: Vector2 = Vector2(0, -0.55) # offset in board radii
var wobble_t: float = 0.0
var phase: String = "aim" # aim, fly, pause, ai
var phase_t: float = 0.0
var fly_to: Vector2 = Vector2.ZERO
var stuck: Array = [] # {pos, label}
var msg: String = ""
var msg_t: float = 0.0
var finished: bool = false
var last_label: String = ""

func config() -> Dictionary:
	return {
		"title": "Darts Championship 501",
		"tagline": "Count down from 501. Finish on a double!",
		"howto": "Drag to move your aim, then tap THROW (or Space). Your hand wobbles constantly, and the wobble grows every level — throw when the reticle drifts over your target.\n\nReal dartboard scoring: the thin outer ring doubles, the middle ring trebles, outer bull is 25 and the bullseye is 50. Three darts per visit, counting down from 501.\n\nYou must finish exactly on zero with a double (the bull counts). Score too many, leave 1, or reach zero without a double and you bust — the whole visit is wiped out. The checkout hint shows a finishing route when one exists.\n\nYour rival throws after every visit. Check out first to win the leg!",
		"seed": 12040, "sfx_base": 466.2,
		"music_notes": [466.2, 554.4, 698.5, 554.4, 622.3, 698.5],
		"palette": {"bg_top": Color("#241332"), "bg_bottom": Color("#4a1f3d"), "accent": Color("#e63946"), "accent2": Color("#2ee66b"), "panel": Color("#2b1836")},
		"over_demo": "Bust at the finish — check the checkout hint and go again!",
	}

func board_center() -> Vector2:
	return Vector2(W * 0.5, H * 0.415)

func board_r() -> float:
	return minf(W * 0.415, H * 0.285)

func game_start() -> void:
	remaining = 501
	ai_remaining = 501
	visit_start = 501
	darts_this_visit = 0
	visit_score = 0
	visit_no = 1
	max_visits = maxi(10, 15 - level)
	aim = Vector2(0, -0.55)
	wobble_t = 0.0
	phase = "aim"
	phase_t = 0.0
	stuck.clear()
	msg = ""
	msg_t = 0.0
	finished = false
	last_label = ""
	set_hint("Drag to aim at treble 20, tap THROW!")

func wobble() -> Vector2:
	var amp := 0.045 + float(level) * 0.008
	if remaining <= 170:
		amp *= 1.25 # checkout nerves
	return Vector2(sin(wobble_t * 1.9) * amp + sin(wobble_t * 3.7) * amp * 0.4,
		cos(wobble_t * 1.55) * amp + sin(wobble_t * 2.9) * amp * 0.4)

func dart_value(off: Vector2) -> Dictionary:
	# Returns {pts, label, is_double}
	var d := off.length()
	if d <= R_BULL_IN:
		return {"pts": 50, "label": "BULLSEYE 50", "is_double": true}
	if d <= R_BULL_OUT:
		return {"pts": 25, "label": "Outer bull 25", "is_double": false}
	if d > R_DOUBLE_OUT:
		return {"pts": 0, "label": "Miss!", "is_double": false}
	# Angle: sector 20 at top, clockwise.
	var ang := atan2(off.x, -off.y) # 0 at top, + clockwise
	if ang < 0.0:
		ang += TAU
	var idx := int(floor((ang + PI / 20.0) / (TAU / 20.0))) % 20
	var base: int = SECTORS[idx]
	if d >= R_DOUBLE_IN:
		return {"pts": base * 2, "label": "Double " + str(base), "is_double": true}
	if d >= R_TREBLE_IN and d <= R_TREBLE_OUT:
		return {"pts": base * 3, "label": "Treble " + str(base), "is_double": false}
	return {"pts": base, "label": str(base), "is_double": false}

func checkout_hint(rem: int, darts_left: int) -> String:
	if rem > 170 or rem < 2:
		return ""
	# Brute-force a finishing route ending on a double/bull.
	var singles: Array = []
	for n in range(1, 21):
		singles.append([n, str(n)])
		singles.append([n * 3, "T" + str(n)])
	singles.append([25, "25"])
	var doubles: Array = []
	for n in range(1, 21):
		doubles.append([n * 2, "D" + str(n)])
	doubles.append([50, "Bull"])
	for d in doubles:
		if int(d[0]) == rem:
			return "Checkout: " + str(d[1])
	if darts_left >= 2:
		for s in singles:
			for d in doubles:
				if int(s[0]) + int(d[0]) == rem:
					return "Checkout: " + str(s[1]) + " → " + str(d[1])
	if darts_left >= 3:
		# Prefer treble-led routes.
		for s1 in singles:
			if int(s1[0]) < 40:
				continue
			for s2 in singles:
				for d in doubles:
					if int(s1[0]) + int(s2[0]) + int(d[0]) == rem:
						return "Checkout: " + str(s1[1]) + " → " + str(s2[1]) + " → " + str(d[1])
		for s1 in singles:
			for s2 in singles:
				for d in doubles:
					if int(s1[0]) + int(s2[0]) + int(d[0]) == rem:
						return "Checkout: " + str(s1[1]) + " → " + str(s2[1]) + " → " + str(d[1])
	return "No checkout this visit — set up a finish!"

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if phase == "aim" and not finished:
		aim = ((pos - board_center()) / board_r()).limit_length(1.15)

func game_press(pos: Vector2) -> void:
	# Pressing the board re-aims; THROW button / Space throws.
	if phase == "aim" and not finished:
		aim = ((pos - board_center()) / board_r()).limit_length(1.15)

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	if id == "throw":
		_throw()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed or phase != "aim" or finished:
		return
	var step := 0.04
	match k:
		KEY_LEFT, KEY_A: aim.x = clampf(aim.x - step, -1.15, 1.15)
		KEY_RIGHT, KEY_D: aim.x = clampf(aim.x + step, -1.15, 1.15)
		KEY_UP, KEY_W: aim.y = clampf(aim.y - step, -1.15, 1.15)
		KEY_DOWN, KEY_S: aim.y = clampf(aim.y + step, -1.15, 1.15)
		KEY_SPACE, KEY_ENTER: _throw()

func _throw() -> void:
	if phase != "aim" or finished:
		return
	var hit := aim + wobble()
	hit += Vector2(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.012, 0.012))
	fly_to = hit
	phase = "fly"
	phase_t = 0.0
	play_sfx("shoot", 1.35)

func game_update(delta: float) -> void:
	wobble_t += delta
	msg_t = maxf(0.0, msg_t - delta)
	if finished:
		return
	phase_t += delta
	if phase == "fly" and phase_t >= 0.32:
		_land()
	elif phase == "pause" and phase_t >= 0.85:
		if darts_this_visit >= 3:
			_end_visit()
		else:
			phase = "aim"
	elif phase == "ai" and phase_t >= 1.15:
		_ai_visit()

func _land() -> void:
	var v := dart_value(fly_to)
	var pts := int(v["pts"])
	last_label = str(v["label"])
	stuck.append({"pos": fly_to, "label": last_label})
	darts_this_visit += 1
	var new_rem := remaining - pts
	play_sfx("hit", 1.25)
	var land_pos := board_center() + fly_to * board_r()
	if pts >= 40:
		burst(land_pos, col("accent2"), 22, 300.0)
		play_sfx("coin", 1.15)
	# Bust / checkout checks.
	if new_rem < 0 or new_rem == 1 or (new_rem == 0 and not bool(v["is_double"])):
		remaining = visit_start
		msg = last_label + " — BUST! Visit wiped out."
		msg_t = 1.6
		play_sfx("lose", 1.2)
		add_shake(6.0)
		darts_this_visit = 3
		phase = "pause"
		phase_t = 0.0
		return
	remaining = new_rem
	visit_score += pts
	add_score(pts * 2 + (50 if pts >= 50 else 0))
	floater(land_pos + Vector2(0, -54.0 * S), last_label, col("accent2") if pts >= 25 else Color.WHITE)
	msg = last_label + "  •  " + str(remaining) + " left"
	msg_t = 1.1
	if remaining == 0:
		finished = true
		add_score(600 + maxi(0, (max_visits - visit_no) * 60))
		finish_game(true, "Checked out on " + last_label + " in visit " + str(visit_no) + " — leg won against the rival on " + str(ai_remaining) + "! Wobble grows at level " + str(level + 1) + ".")
		return
	phase = "pause"
	phase_t = 0.0

func _end_visit() -> void:
	if visit_score >= 100:
		add_score(120)
		msg = "Ton-plus visit: " + str(visit_score) + "! Rival to throw..."
	elif visit_score >= 60:
		msg = "Visit of " + str(visit_score) + ". Rival to throw..."
	else:
		msg = "Visit of " + str(visit_score) + ". Rival to throw..."
	msg_t = 1.2
	play_sfx("pop", 0.95)
	phase = "ai"
	phase_t = 0.0

func _ai_visit() -> void:
	# Rival: three simulated darts, better with level, can check out when low.
	var ai_pts := 0
	var checked_out := false
	for i in 3:
		if ai_remaining <= 50 and ai_remaining % 2 == 0:
			if rng.randf() < 0.30 + float(level) * 0.05:
				ai_pts += ai_remaining
				ai_remaining = 0
				checked_out = true
				break
		if ai_remaining == 50 and rng.randf() < 0.22:
			ai_pts += 50
			ai_remaining = 0
			checked_out = true
			break
		var dart := int(clampf(rng.randfn(19.0 + float(level) * 2.2, 11.0), 1.0, 60.0))
		if ai_remaining - dart < 2:
			dart = maxi(1, ai_remaining - 32) # leave a finish
		ai_remaining -= dart
		ai_pts += dart
	if checked_out or ai_remaining == 0:
		finished = true
		finish_game(false, "Your rival checked out first with you on " + str(remaining) + ". Score heavier early — treble 20 is your friend — and take your checkout chances.")
		return
	msg = "Rival scores " + str(ai_pts) + " — " + str(ai_remaining) + " left. Your throw!"
	msg_t = 1.5
	play_sfx("bounce", 0.9)
	visit_no += 1
	if visit_no > max_visits:
		finished = true
		if remaining < ai_remaining:
			add_score(300)
			finish_game(true, "Visits up: you lead " + str(remaining) + " to " + str(ai_remaining) + " remaining, so the leg is yours on countback!")
		else:
			finish_game(false, "Visits up: rival leads " + str(ai_remaining) + " to " + str(remaining) + " remaining. Heavier scoring visits win legs!")
		return
	visit_start = remaining
	darts_this_visit = 0
	visit_score = 0
	stuck.clear()
	phase = "aim"
	phase_t = 0.0
	var hint := checkout_hint(remaining, 3)
	set_hint(hint if hint != "" else "Visit " + str(visit_no) + " — " + str(remaining) + " to go.")

func setup_demo() -> void:
	score = 860
	remaining = 81
	ai_remaining = 96
	visit_start = 141
	darts_this_visit = 1
	visit_score = 60
	visit_no = 6
	max_visits = 14
	phase = "aim"
	aim = Vector2(0.02, -0.55)
	wobble_t = 0.8
	stuck = [{"pos": Vector2(0.03, -0.54), "label": "Treble 20"}]
	msg = ""
	msg_t = 0.0

func _sector_polygon(c: Vector2, r: float, idx: int, r_in: float, r_out: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a0 := -PI / 2.0 + (float(idx) - 0.5) * TAU / 20.0
	var a1 := -PI / 2.0 + (float(idx) + 0.5) * TAU / 20.0
	for i in 5:
		var a := lerpf(a0, a1, float(i) / 4.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r * r_out)
	for i in range(4, -1, -1):
		var a := lerpf(a0, a1, float(i) / 4.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r * r_in)
	return pts

func _draw_board(c: Vector2, r: float) -> void:
	# Cabinet + surround.
	draw_circle(c + Vector2(10.0 * S, 14.0 * S), r * 1.24, Color(0, 0, 0, 0.30))
	draw_circle(c, r * 1.22, Color("#3a2418"))
	draw_circle(c, r * 1.17, Color("#54381c"))
	draw_circle(c, r * 1.10, Color("#16181f"))
	for idx in 20:
		var dark := idx % 2 == 0
		var single := Color("#16181f") if dark else Color("#e8dcc0")
		var ring_col := Color("#c1272d") if dark else Color("#1d8a4c")
		# Single areas (inner + outer), treble, double.
		draw_colored_polygon(_sector_polygon(c, r, idx, R_BULL_OUT, R_TREBLE_IN), single)
		draw_colored_polygon(_sector_polygon(c, r, idx, R_TREBLE_OUT, R_DOUBLE_IN), single)
		draw_colored_polygon(_sector_polygon(c, r, idx, R_TREBLE_IN, R_TREBLE_OUT), ring_col)
		draw_colored_polygon(_sector_polygon(c, r, idx, R_DOUBLE_IN, R_DOUBLE_OUT), ring_col)
		# Wire dividers.
		var a := -PI / 2.0 + (float(idx) + 0.5) * TAU / 20.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * R_BULL_OUT,
			c + Vector2(cos(a), sin(a)) * r * R_DOUBLE_OUT, Color(0.75, 0.78, 0.82, 0.65), 2.0 * S)
	for band in [R_BULL_OUT, R_TREBLE_IN, R_TREBLE_OUT, R_DOUBLE_IN, R_DOUBLE_OUT]:
		draw_arc(c, r * band, 0, TAU, 64, Color(0.78, 0.81, 0.85, 0.8), 2.5 * S)
	# Bull.
	draw_circle(c, r * R_BULL_OUT, Color("#1d8a4c"))
	draw_circle(c, r * R_BULL_IN, Color("#c1272d"))
	draw_arc(c, r * R_BULL_IN, 0, TAU, 28, Color(1, 1, 1, 0.7), 2.5 * S)
	draw_circle(c + Vector2(-r * 0.025, -r * 0.03), r * 0.02, Color(1, 1, 1, 0.8))
	# Numbers on the surround.
	for idx in 20:
		var a := -PI / 2.0 + float(idx) * TAU / 20.0
		var np := c + Vector2(cos(a), sin(a)) * r * 1.135
		text_center(str(SECTORS[idx]), np, 24.0 * S, Color.WHITE, 52.0 * S)

func _draw_dart(tip: Vector2, sc: float) -> void:
	var tail := tip + Vector2(52.0 * sc, 66.0 * sc)
	draw_line(tail, tip, Color("#c9d2da"), 6.0 * sc)
	draw_line(tail.lerp(tip, 0.35), tail.lerp(tip, 0.62), Color("#8d93a3"), 10.0 * sc)
	draw_circle(tip, 4.5 * sc, Color(0, 0, 0, 0.4))
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			tail,
			tail + Vector2(side * 30.0 * sc, -8.0 * sc),
			tail + Vector2(side * 8.0 * sc, 26.0 * sc)]),
			col("accent") if side < 0.0 else col("accent2"))

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_board(c + Vector2(r * 0.10, 0), r * 0.82)
	_draw_dart(c + Vector2(r * 0.10, -r * 0.45), r / 120.0)
	_draw_dart(c + Vector2(r * 0.02, r * 0.06), r / 135.0)

func game_draw() -> void:
	# Pub wall panels + spotlight.
	for i in 5:
		rr(Rect2(W * float(i) / 5.0 + 6.0 * S, 0, W / 5.0 - 12.0 * S, H), Color(1, 1, 1, 0.035), 0)
	var c := board_center()
	var r := board_r()
	draw_circle(c, r * 1.45, Color(1, 0.9, 0.6, 0.10))
	_draw_board(c, r)
	for d in stuck:
		_draw_dart(c + Vector2(d["pos"]) * r, S)
	# Flying dart.
	if phase == "fly":
		var t := clampf(phase_t / 0.32, 0.0, 1.0)
		var from := Vector2(W * 0.5, H * 0.92)
		var to := c + fly_to * r
		var p := from.lerp(to, t)
		_draw_dart(p, lerpf(1.5, 1.0, t) * S)
	# Aim reticle with wobble.
	if phase == "aim" and state == State.PLAY:
		var ap := c + (aim + wobble()) * r
		draw_arc(ap, 27.0 * S, 0, TAU, 30, col("accent2"), 4.0 * S)
		draw_circle(ap, 4.5 * S, col("accent2"))
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(ap + d * 33.0 * S, ap + d * 46.0 * S, col("accent2"), 4.0 * S)
	# Remaining scores.
	var card_y := top_y() + 66.0 * S
	rr(Rect2(margin(), card_y, 300.0 * S, 86.0 * S), Color(0, 0, 0, 0.45), 18.0 * S, Color(1, 1, 1, 0.3), 1)
	text_center("YOU", Vector2(margin() + 150.0 * S, card_y + 24.0 * S), 22.0 * S, Color(1, 1, 1, 0.8), 280.0 * S)
	text_center(str(remaining), Vector2(margin() + 150.0 * S, card_y + 60.0 * S), 46.0 * S, col("accent2"), 280.0 * S)
	rr(Rect2(W - margin() - 300.0 * S, card_y, 300.0 * S, 86.0 * S), Color(0, 0, 0, 0.45), 18.0 * S, Color(1, 1, 1, 0.3), 1)
	text_center("RIVAL", Vector2(W - margin() - 150.0 * S, card_y + 24.0 * S), 22.0 * S, Color(1, 1, 1, 0.8), 280.0 * S)
	text_center(str(ai_remaining), Vector2(W - margin() - 150.0 * S, card_y + 60.0 * S), 46.0 * S, Color("#ff8ac2"), 280.0 * S)
	# Checkout hint / visit info.
	var hint := checkout_hint(remaining, 3 - darts_this_visit)
	var info_y := H * 0.735
	if hint != "":
		chip(Rect2(W * 0.5 - 250.0 * S, info_y, 500.0 * S, 52.0 * S), hint, 26.0)
	else:
		chip(Rect2(W * 0.5 - 250.0 * S, info_y, 500.0 * S, 52.0 * S),
			"VISIT " + str(visit_no) + "/" + str(max_visits) + "  •  THIS VISIT " + str(visit_score), 25.0)
	# Dart pips.
	for i in 3:
		var pip := Vector2(W * 0.5 - 56.0 * S + float(i) * 56.0 * S, info_y + 88.0 * S)
		draw_circle(pip, 22.0 * S, Color(0, 0, 0, 0.45))
		draw_arc(pip, 22.0 * S, 0, TAU, 24, Color(1, 1, 1, 0.5), 2.5 * S)
		if i < darts_this_visit:
			draw_line(pip + Vector2(8, 10) * S, pip + Vector2(-6, -8) * S, Color("#c9d2da"), 4.0 * S)
			draw_colored_polygon(PackedVector2Array([pip + Vector2(8, 10) * S, pip + Vector2(18, 4) * S, pip + Vector2(12, 16) * S]), col("accent"))
		elif phase == "aim":
			draw_circle(pip, 7.0 * S, col("accent2"))
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.858), 33.0 * S, col("accent2"), W - 100.0 * S)
	if state == State.PLAY:
		add_button("throw", Rect2(W * 0.5 - 190.0 * S, bottom_y() - 104.0 * S, 380.0 * S, 92.0 * S),
			"THROW DART", col("accent") if phase == "aim" else Color(0, 0, 0, 0.45), Color.WHITE, 36.0)
		hud("SCORE  " + str(score), "LV " + str(level) + "  501")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
