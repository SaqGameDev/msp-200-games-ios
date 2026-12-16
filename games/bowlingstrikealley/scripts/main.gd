extends "res://scripts/framework.gd"
# Bowling Strike Alley — swipe to bowl, hook it late, real 5-frame scoring.

var frame_num: int = 1
var ball_num: int = 1
var rolls: Array = []
var frames_data: Array = [[]]
var goal_score: int = 70
var strikes: int = 0
var spares: int = 0
var phase: String = "aim" # aim, rolling, settle
var phase_t: float = 0.0
var pins: Array = [] # {u,v,hu,hv,standing,falling,vu,vv,lean,alpha}
var pins_down_this_ball: int = 0
var standing_before: int = 10
var bu: float = 0.0 # ball lateral -1..1
var bv: float = 0.0 # ball progress down lane 0..1.1
var bvu: float = 0.0
var bvv: float = 0.0
var spin: float = 0.0 # hook, -1..1
var gutter: bool = false
var press_pos: Vector2 = Vector2.ZERO
var drag_pos: Vector2 = Vector2.ZERO
var dragging: bool = false
var aim_angle: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var lane_flash: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Bowling Strike Alley",
		"tagline": "Hook it into the pocket — strike!",
		"howto": "Swipe up the lane to bowl: where you start sets your line, the swipe angle sets direction, and a longer swipe throws harder. While the ball rolls, swipe sideways to add late hook that curves it into the pocket.\n\nPins knock each other down in chain reactions — hit the pocket beside the head pin for strikes. Drift too wide and it's a gutter ball!\n\nReal bowling scoring over a quick 5-frame game, with bonus balls in the final frame for strikes and spares. Beat the goal score to win; the goal climbs every level.",
		"seed": 10939, "sfx_base": 261.6,
		"music_notes": [261.6, 329.6, 392.0, 523.3, 392.0, 329.6],
		"palette": {"bg_top": Color("#241245"), "bg_bottom": Color("#12082e"), "accent": Color("#b04df0"), "accent2": Color("#ffd60a"), "panel": Color("#2a1650")},
		"over_demo": "The pins stood tall this time — hook it later!",
	}

func foul_y() -> float:
	return bottom_y() - 190.0 * S

func deck_y() -> float:
	return top_y() + 360.0 * S

func lane_point(u: float, v: float) -> Vector2:
	var t := clampf(v, 0.0, 1.12)
	var e := 1.0 - pow(1.0 - clampf(t / 1.12, 0.0, 1.0), 1.45)
	var y := lerpf(foul_y(), deck_y() - 90.0 * S, e)
	var half := lerpf(258.0, 118.0, e) * S
	return Vector2(W * 0.5 + u * half, y)

func lane_scale(v: float) -> float:
	var e := 1.0 - pow(1.0 - clampf(v / 1.12, 0.0, 1.0), 1.45)
	return lerpf(1.0, 0.40, e)

func game_start() -> void:
	frame_num = 1
	ball_num = 1
	rolls.clear()
	frames_data = [[]]
	goal_score = 55 + level * 15
	strikes = 0
	spares = 0
	_reset_rack()
	_reset_ball()
	set_hint("Swipe up to bowl — sideways swipe adds hook!")

func _reset_rack() -> void:
	pins.clear()
	var layout := [
		[0.0, 0.940],
		[-0.13, 0.972], [0.13, 0.972],
		[-0.26, 1.004], [0.0, 1.004], [0.26, 1.004],
		[-0.39, 1.036], [-0.13, 1.036], [0.13, 1.036], [0.39, 1.036],
	]
	for p in layout:
		pins.append({"u": float(p[0]), "v": float(p[1]), "hu": float(p[0]), "hv": float(p[1]),
			"standing": true, "falling": false, "vu": 0.0, "vv": 0.0, "lean": 0.0, "alpha": 1.0})
	standing_before = 10

func _reset_ball() -> void:
	phase = "aim"
	phase_t = 0.0
	bu = 0.0
	bv = 0.0
	bvu = 0.0
	bvv = 0.0
	spin = 0.0
	gutter = false
	dragging = false
	pins_down_this_ball = 0
	standing_before = _standing_count()

func _standing_count() -> int:
	var n := 0
	for p in pins:
		if bool(p["standing"]):
			n += 1
	return n

func game_press(pos: Vector2) -> void:
	if phase == "aim":
		dragging = true
		press_pos = pos
		drag_pos = pos
		var half := 258.0 * S
		bu = clampf((pos.x - W * 0.5) / half, -0.75, 0.75)

func game_drag(pos: Vector2, relative: Vector2) -> void:
	if phase == "aim" and dragging:
		drag_pos = pos
	elif phase == "rolling":
		spin = clampf(spin + relative.x * 0.0045, -1.0, 1.0)

func game_release(_pos: Vector2) -> void:
	if phase != "aim" or not dragging:
		dragging = false
		return
	dragging = false
	var swipe := drag_pos - press_pos
	if swipe.y > -80.0 * S:
		set_hint("Swipe upward to bowl!")
		return
	var angle := clampf(swipe.x / maxf(-swipe.y, 1.0), -0.55, 0.55)
	var power := clampf(swipe.length() / (640.0 * S), 0.45, 1.2)
	_bowl(angle, power)

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if phase == "aim":
		if k == KEY_LEFT or k == KEY_A:
			bu = clampf(bu - 0.09, -0.75, 0.75)
		elif k == KEY_RIGHT or k == KEY_D:
			bu = clampf(bu + 0.09, -0.75, 0.75)
		elif k == KEY_SPACE or k == KEY_ENTER or k == KEY_UP:
			_bowl(aim_angle, 0.9)
	elif phase == "rolling":
		if k == KEY_LEFT or k == KEY_A:
			spin = clampf(spin - 0.35, -1.0, 1.0)
		elif k == KEY_RIGHT or k == KEY_D:
			spin = clampf(spin + 0.35, -1.0, 1.0)

func _bowl(angle: float, power: float) -> void:
	phase = "rolling"
	phase_t = 0.0
	bv = 0.0
	bvu = angle * 0.62
	bvv = 0.62 + power * 0.42
	spin = angle * 0.35
	gutter = false
	standing_before = _standing_count()
	play_sfx("shoot", 0.55)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	lane_flash = maxf(0.0, lane_flash - delta)
	_update_pins(delta)
	if phase == "rolling":
		phase_t += delta
		if bv > 0.42 and not gutter:
			bvu += spin * 0.34 * delta # late hook bites on the backend
		bu += bvu * delta
		bv += bvv * delta
		if not gutter and absf(bu) > 0.96 and bv < 0.90:
			gutter = true
			bu = signf(bu) * 1.10
			bvu = 0.0
			msg = "Gutter ball!"
			msg_t = 1.2
			play_sfx("hit", 0.6)
		if gutter:
			bu = signf(bu) * 1.10
		if not gutter and bv > 0.86:
			_ball_hits_pins()
		if bv >= 1.10 or phase_t > 2.4:
			phase = "settle"
			phase_t = 0.0
	elif phase == "settle":
		phase_t += delta
		if phase_t > 1.45:
			_finish_ball()

func _dist_uv(au: float, av: float, bu2: float, bv2: float) -> float:
	var du := (au - bu2) * 2.2
	var dv := (av - bv2) * 7.0
	return sqrt(du * du + dv * dv)

func _ball_hits_pins() -> void:
	for p in pins:
		if not bool(p["standing"]):
			continue
		var pu := float(p["u"])
		var pv := float(p["v"])
		if _dist_uv(bu, bv, pu, pv) < 0.27:
			var dir_u := pu - bu
			var dir_v := maxf(pv - bv, 0.004)
			var mag := sqrt(dir_u * dir_u + dir_v * dir_v * 9.0) + 0.001
			_knock_pin(p, dir_u / mag * 1.5, dir_v / mag * 0.55)
			bvu += (bu - pu) * 0.85
			bvv *= 0.93
			play_sfx("explode", 1.6)
			add_shake(3.0)
			var sp := lane_point(pu, pv)
			burst(sp, Color.WHITE, 8, 220.0)

func _knock_pin(p: Dictionary, vu: float, vv: float) -> void:
	p["standing"] = false
	p["falling"] = true
	p["vu"] = vu
	p["vv"] = vv
	p["lean"] = clampf(vu * 1.4, -1.2, 1.2)

func _update_pins(delta: float) -> void:
	for p in pins:
		if not bool(p["falling"]):
			continue
		p["u"] = float(p["u"]) + float(p["vu"]) * delta
		p["v"] = float(p["v"]) + float(p["vv"]) * delta
		p["vu"] = float(p["vu"]) * (1.0 - 2.4 * delta)
		p["vv"] = float(p["vv"]) * (1.0 - 2.4 * delta)
		p["alpha"] = maxf(0.0, float(p["alpha"]) - delta * 0.55)
		# chain reaction into standing pins
		var speed := absf(float(p["vu"])) + absf(float(p["vv"])) * 2.0
		if speed > 0.22:
			for q in pins:
				if bool(q["standing"]) and _dist_uv(float(p["u"]), float(p["v"]), float(q["u"]), float(q["v"])) < 0.21:
					var du := float(q["u"]) - float(p["u"])
					var dv := maxf(float(q["v"]) - float(p["v"]), 0.003)
					var mag := sqrt(du * du + dv * dv * 9.0) + 0.001
					_knock_pin(q, du / mag * speed * 0.85, dv / mag * speed * 0.34)
					play_sfx("hit", 1.5)

func _finish_ball() -> void:
	var downed := standing_before - _standing_count()
	pins_down_this_ball = downed
	rolls.append(downed)
	frames_data[frames_data.size() - 1].append(downed)
	add_score(downed * 10)
	var first_roll := int(frames_data[frames_data.size() - 1][0])
	if downed == 10 and ball_num == 1:
		strikes += 1
		add_score(60)
		msg = "STRIKE! +160"
		lane_flash = 0.7
		play_sfx("coin", 1.2)
		burst(lane_point(0.0, 1.0), col("accent2"), 34, 380.0)
	elif ball_num == 2 and first_roll + downed == 10 and first_roll < 10:
		spares += 1
		add_score(35)
		msg = "SPARE! +" + str(downed * 10 + 35)
		play_sfx("match", 1.1)
	elif downed == 0:
		msg = "Gutter…" if gutter else "Clean miss!"
		play_sfx("lose", 1.4)
	else:
		msg = str(downed) + " pin" + ("s" if downed != 1 else "") + " down"
		play_sfx("pop")
	msg_t = 1.4
	_advance(downed, first_roll)

func _advance(downed: int, first_roll: int) -> void:
	if frame_num < 5:
		if ball_num == 1 and downed < 10:
			ball_num = 2
			_clear_fallen()
			_reset_ball()
			set_hint("Ball 2 — pick up the spare!")
		else:
			frame_num += 1
			ball_num = 1
			frames_data.append([])
			_reset_rack()
			_reset_ball()
			set_hint("Frame " + str(frame_num) + " of 5 — goal " + str(goal_score))
		return
	# final frame with bonus balls
	var fr: Array = frames_data[frames_data.size() - 1]
	if ball_num == 1:
		ball_num = 2
		if downed == 10:
			_reset_rack()
		else:
			_clear_fallen()
		_reset_ball()
		set_hint("Final frame, ball 2!")
	elif ball_num == 2:
		var second := int(fr[1])
		if first_roll == 10:
			ball_num = 3
			if second == 10:
				_reset_rack()
			else:
				_clear_fallen()
			_reset_ball()
			set_hint("Bonus ball — make it count!")
		elif first_roll + second == 10:
			ball_num = 3
			_reset_rack()
			_reset_ball()
			set_hint("Spare bonus ball!")
		else:
			_finish_game_total()
	else:
		_finish_game_total()

func _clear_fallen() -> void:
	for p in pins:
		if not bool(p["standing"]):
			p["alpha"] = 0.0
			p["falling"] = false

func bowling_total() -> int:
	var total := 0
	var idx := 0
	for f in 4:
		if idx >= rolls.size():
			return total
		var r0 := int(rolls[idx])
		if r0 == 10:
			total += 10 + _roll_at(idx + 1) + _roll_at(idx + 2)
			idx += 1
		elif idx + 1 < rolls.size() and r0 + int(rolls[idx + 1]) == 10:
			total += 10 + _roll_at(idx + 2)
			idx += 2
		elif idx + 1 < rolls.size():
			total += r0 + int(rolls[idx + 1])
			idx += 2
		else:
			total += r0
			idx += 1
	while idx < rolls.size():
		total += int(rolls[idx])
		idx += 1
	return total

func _roll_at(i: int) -> int:
	return int(rolls[i]) if i < rolls.size() else 0

func _finish_game_total() -> void:
	var total := bowling_total()
	if total >= goal_score:
		add_score(400)
		finish_game(true, "Final score " + str(total) + " — goal " + str(goal_score) + " beaten! " + str(strikes) + " strikes, " + str(spares) + " spares. Goal rises at level " + str(level + 1) + ".")
	else:
		finish_game(false, "Final score " + str(total) + " — short of the " + str(goal_score) + " goal. " + str(strikes) + " strikes, " + str(spares) + " spares. Hook it into the pocket!")

func setup_demo() -> void:
	score = 320
	frame_num = 2
	ball_num = 1
	rolls = [10]
	frames_data = [[10], []]
	goal_score = 70
	strikes = 1
	_reset_rack()
	phase = "rolling"
	bu = 0.22
	bv = 0.52
	bvu = -0.10
	bvv = 0.92
	spin = -0.55
	gutter = false
	standing_before = 10

func _draw_pin(c: Vector2, s: float, lean: float, alpha: float) -> void:
	if alpha <= 0.02:
		return
	var top := c + Vector2(lean * 30.0, -86.0) * s
	var body := Color(1, 1, 1, alpha)
	var shade := Color(0.82, 0.88, 0.94, alpha)
	draw_circle(c + Vector2(0, 4) * s, 24.0 * s, Color(0, 0, 0, 0.25 * alpha))
	# belly + neck + head as stacked shapes leaning together
	var pts := PackedVector2Array()
	var prof := [[0.0, -88.0], [13.0, -80.0], [15.0, -64.0], [10.0, -50.0], [17.0, -34.0], [24.0, -14.0], [22.0, 2.0], [-22.0, 2.0], [-24.0, -14.0], [-17.0, -34.0], [-10.0, -50.0], [-15.0, -64.0], [-13.0, -80.0]]
	for pr in prof:
		var t := clampf(-float(pr[1]) / 88.0, 0.0, 1.0)
		pts.append(c + Vector2(float(pr[0]) + lean * 30.0 * t, float(pr[1])) * s)
	draw_colored_polygon(pts, body)
	var pts2 := PackedVector2Array()
	for pr in prof:
		var t := clampf(-float(pr[1]) / 88.0, 0.0, 1.0)
		pts2.append(c + Vector2(float(pr[0]) * 0.45 + 6.0 + lean * 30.0 * t, float(pr[1])) * s)
	draw_colored_polygon(pts2, shade)
	# red neck stripes
	for sy in [-58.0, -47.0]:
		var t := clampf(-sy / 88.0, 0.0, 1.0)
		var ctr := c + Vector2(lean * 30.0 * t, sy) * s
		rr(Rect2(ctr + Vector2(-12, -4) * s, Vector2(24, 8) * s), Color(0.9, 0.16, 0.22, alpha), 4.0 * s)
	draw_circle(top + Vector2(-5, 8) * s, 5.0 * s, Color(1, 1, 1, 0.9 * alpha))

func _draw_ball(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(0, r * 0.55), r * 0.9, Color(0, 0, 0, 0.30))
	draw_circle(c, r, Color("#5b2a9e"))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.34), r * 0.58, Color("#8b4dff"))
	var swirl := bv * 9.0
	draw_arc(c, r * 0.72, swirl, swirl + 2.4, 24, Color("#c9a6ff"), r * 0.13)
	draw_arc(c, r * 0.45, swirl + 2.8, swirl + 5.0, 20, Color("#ff8ac2"), r * 0.11)
	for o in [Vector2(0.18, -0.30), Vector2(0.44, -0.08), Vector2(0.12, 0.02)]:
		var hp: Vector2 = c + Vector2(o).rotated(swirl * 0.4) * r
		draw_circle(hp, r * 0.13, Color("#241245"))
		draw_arc(hp, r * 0.13, 0, TAU, 14, Color(1, 1, 1, 0.35), r * 0.035)
	draw_circle(c + Vector2(-r * 0.42, -r * 0.48), r * 0.15, Color(1, 1, 1, 0.85))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#241245"))
	# lane trapezoid
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.34, -r * 0.72), c + Vector2(r * 0.34, -r * 0.72),
		c + Vector2(r * 0.98, r * 0.95), c + Vector2(-r * 0.98, r * 0.95)]), Color("#d9a05b"))
	for i in 5:
		var fx := -0.8 + float(i) * 0.4
		draw_line(c + Vector2(fx * r * 0.36, -r * 0.72), c + Vector2(fx * r, r * 0.95), Color(0, 0, 0, 0.16), r * 0.03)
	draw_line(c + Vector2(-r * 0.34, -r * 0.72), c + Vector2(-r * 0.98, r * 0.95), Color("#39424e"), r * 0.09)
	draw_line(c + Vector2(r * 0.34, -r * 0.72), c + Vector2(r * 0.98, r * 0.95), Color("#39424e"), r * 0.09)
	# pins at the deck
	_draw_pin(c + Vector2(-r * 0.30, -r * 0.38), r * 0.0075, -0.5, 1.0)
	_draw_pin(c + Vector2(r * 0.30, -r * 0.38), r * 0.0075, 0.5, 1.0)
	_draw_pin(c + Vector2(0, -r * 0.30), r * 0.0085, 0.0, 1.0)
	# hook trail + ball
	for i in 5:
		var t := float(i) / 5.0
		var bp := c + Vector2(lerpf(-r * 0.55, r * 0.18, t) + sin(t * PI) * r * 0.3, lerpf(r * 0.85, -r * 0.05, t))
		draw_circle(bp, r * (0.04 + t * 0.025), Color(col("accent2"), 0.45 + t * 0.4))
	bv = 0.4
	_draw_ball(c + Vector2(r * 0.30, r * 0.52), r * 0.40)

func _roll_label(fr: Array, i: int) -> String:
	if i >= fr.size():
		return "·"
	var v := int(fr[i])
	if v == 10:
		return "X"
	if i > 0 and int(fr[0]) < 10 and int(fr[0]) + v == 10 and i == 1:
		return "/"
	if v == 0:
		return "–"
	return str(v)

func game_draw() -> void:
	# masking unit + neon sign
	var mask := Rect2(margin(), top_y() + 66.0 * S, W - 2.0 * margin(), 74.0 * S)
	rr(mask, Color(0.08, 0.04, 0.20, 0.9), 18.0 * S, Color(col("accent"), 0.8), 2)
	text_center("★ STRIKE ALLEY ★", mask.get_center() + Vector2(0, -14) * S, 36.0 * S, col("accent2"), mask.size.x)
	text_center("GOAL " + str(goal_score) + "   •   NOW " + str(bowling_total()), mask.get_center() + Vector2(0, 22) * S, 24.0 * S, Color(1, 1, 1, 0.9), mask.size.x)
	# scorecard
	var card_y := top_y() + 152.0 * S
	var card_w := (W - 2.0 * margin()) / 5.0
	for f in 5:
		var rect := Rect2(margin() + float(f) * card_w, card_y, card_w - 6.0 * S, 86.0 * S)
		var active := f == frame_num - 1
		rr(rect, Color(1, 1, 1, 0.16) if active else Color(0, 0, 0, 0.35), 12.0 * S,
			col("accent2") if active else Color(1, 1, 1, 0.25), 2 if active else 1)
		text_center("F" + str(f + 1), rect.get_center() + Vector2(0, -28) * S, 21.0 * S, Color(1, 1, 1, 0.75), rect.size.x)
		var fr: Array = frames_data[f] if f < frames_data.size() else []
		var slots := 3 if f == 4 else 2
		var label := ""
		for i in slots:
			label += _roll_label(fr, i) + (" " if i < slots - 1 else "")
		text_center(label, rect.get_center() + Vector2(0, 12) * S, 34.0 * S, Color.WHITE, rect.size.x)
	# lane: gutters, boards, deck
	var tl := lane_point(-1.16, 1.10)
	var tr := lane_point(1.16, 1.10)
	var bl := lane_point(-1.16, 0.0)
	var br := lane_point(1.16, 0.0)
	draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), Color("#2b333d"))
	var ltl := lane_point(-1.0, 1.10)
	var ltr := lane_point(1.0, 1.10)
	var lbl := lane_point(-1.0, 0.0)
	var lbr := lane_point(1.0, 0.0)
	draw_colored_polygon(PackedVector2Array([ltl, ltr, lbr, lbl]), Color("#d9a05b"))
	if lane_flash > 0.0:
		draw_colored_polygon(PackedVector2Array([ltl, ltr, lbr, lbl]), Color(col("accent2"), lane_flash * 0.35))
	for i in 11:
		var u := -1.0 + float(i) * 0.2
		draw_line(lane_point(u, 1.10), lane_point(u, 0.0), Color(0, 0, 0, 0.13), 3.0 * S)
	# pin deck + back cushion
	draw_colored_polygon(PackedVector2Array([lane_point(-1.0, 1.10), lane_point(1.0, 1.10), lane_point(1.0, 0.90), lane_point(-1.0, 0.90)]), Color("#c98d4a"))
	rr(Rect2(lane_point(-1.05, 1.12).x, deck_y() - 150.0 * S, lane_point(1.05, 1.12).x - lane_point(-1.05, 1.12).x, 62.0 * S), Color("#1a1033"), 12.0 * S)
	# arrows + dots
	for u in [-0.6, -0.3, 0.0, 0.3, 0.6]:
		var ap := lane_point(u, 0.34)
		var sc := lane_scale(0.34)
		draw_colored_polygon(PackedVector2Array([ap + Vector2(-13, 26) * S * sc, ap + Vector2(13, 26) * S * sc, ap + Vector2(0, -30) * S * sc]), Color("#8a5a2b"))
	for u in [-0.45, -0.15, 0.15, 0.45]:
		draw_circle(lane_point(u, 0.16), 7.0 * S, Color("#8a5a2b"))
	draw_line(lane_point(-1.0, 0.0), lane_point(1.0, 0.0), Color("#e63946"), 6.0 * S)
	# aim guide
	if phase == "aim" and dragging:
		var swipe := drag_pos - press_pos
		var angle := clampf(swipe.x / maxf(-swipe.y, 1.0), -0.55, 0.55)
		for i in 10:
			var v := float(i) / 10.0 * 0.95
			var u := bu + angle * 0.62 * v / 0.9
			draw_circle(lane_point(u, v), (7.0 - float(i) * 0.4) * S, Color(col("accent2"), 0.8 - float(i) * 0.06))
	# pins back-to-front
	var order := pins.duplicate()
	order.sort_custom(func(a, b): return float(a["v"]) > float(b["v"]))
	for p in order:
		var pp := lane_point(float(p["u"]), float(p["v"]))
		_draw_pin(pp, lane_scale(float(p["v"])) * S, float(p["lean"]), float(p["alpha"]))
	# ball
	if phase != "settle" or bv < 1.08:
		var bp := lane_point(bu, bv)
		_draw_ball(bp + Vector2(0, -30.0 * lane_scale(bv)) * S, 44.0 * S * lane_scale(bv))
	# hook meter
	if phase == "rolling":
		var mb := Rect2(W * 0.5 - 150.0 * S, bottom_y() - 132.0 * S, 300.0 * S, 30.0 * S)
		rr(mb, Color(0, 0, 0, 0.5), 15.0 * S)
		var fill_w := absf(spin) * (mb.size.x / 2.0 - 6.0 * S)
		var fx := mb.get_center().x if spin >= 0.0 else mb.get_center().x - fill_w
		rr(Rect2(fx, mb.position.y + 4.0 * S, fill_w, mb.size.y - 8.0 * S), col("accent2"), 11.0 * S)
		text_center("HOOK ◀ ▶ swipe", mb.get_center() + Vector2(0, -30) * S, 23.0 * S, Color(1, 1, 1, 0.9), 340.0 * S)
	if phase == "aim":
		text_center("▲ swipe up to bowl ▲", Vector2(W * 0.5, bottom_y() - 92.0 * S), 27.0 * S, Color(1, 1, 1, 0.9), 460.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.46), 56.0 * S, col("accent2"), W - 70.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "FRAME " + str(frame_num) + " • BALL " + str(ball_num))
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
