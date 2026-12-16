extends "res://scripts/framework.gd"
# Tennis Rally Court — drag along the baseline, time your swing, hit the target zone.

var my_pts: int = 0
var ai_pts: int = 0
var rally: int = 0
var best_rally: int = 0
var phase: String = "incoming" # incoming, bounce, outgoing, point
var phase_t: float = 0.0
var ball_from: Vector2 = Vector2.ZERO
var ball_to: Vector2 = Vector2.ZERO
var ball_pos: Vector2 = Vector2.ZERO
var ball_dur: float = 1.0
var ball_h: float = 0.0
var player_x: float = 0.0
var player_target: float = 0.0
var opp_x: float = 0.0
var swing_t: float = 0.0
var opp_swing_t: float = 0.0
var cooldown: float = 0.0
var target_rect: Rect2 = Rect2()
var last_quality: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var press_time: float = 0.0
var press_pos: Vector2 = Vector2.ZERO
var trail: Array = []

func config() -> Dictionary:
	return {
		"title": "Tennis Rally Court",
		"tagline": "Run the baseline, time the swing, paint the target!",
		"howto": "Drag left and right to move along your baseline at the bottom. The glowing ring on the far court is your target zone.\n\nTap SWING (or tap the court, or press SPACE) just as the ball reaches you. Perfect timing sends the ball into the target for bonus points and often beats the opponent. Swing too early, too late, or from too far away and the ball can sail out for a fault.\n\nLet the ball bounce twice and you lose the point. First to 7 points wins, leading by 2 (capped at 10). Every level the opponent places the ball faster and wider!",
		"seed": 11131, "sfx_base": 660.0,
		"music_notes": [392.0, 523.3, 659.3, 523.3, 440.0, 587.3],
		"palette": {"bg_top": Color("#0d3b2e"), "bg_bottom": Color("#14532d"), "accent": Color("#8fd14f"), "accent2": Color("#ffd60a"), "panel": Color("#0a2e24")},
		"over_demo": "The opponent took the set — rematch and paint those targets!",
	}

func court_rect() -> Rect2:
	return Rect2(W * 0.10, H * 0.17, W * 0.80, H * 0.62)

func player_y() -> float:
	return H * 0.845

func opp_y() -> float:
	return H * 0.145

func game_start() -> void:
	my_pts = 0
	ai_pts = 0
	rally = 0
	best_rally = 0
	player_x = W * 0.5
	player_target = player_x
	opp_x = W * 0.5
	msg = ""
	_new_target()
	_serve_incoming()
	set_hint("Drag to move — tap SWING as the ball arrives!")

func _new_target() -> void:
	var c := court_rect()
	var tw := W * clampf(0.30 - level * 0.015, 0.18, 0.30)
	var th := H * 0.11
	var tx := rng.randf_range(c.position.x + 14.0 * S, c.position.x + c.size.x - tw - 14.0 * S)
	var ty := rng.randf_range(c.position.y + 16.0 * S, c.position.y + c.size.y * 0.34)
	target_rect = Rect2(tx, ty, tw, th)

func _serve_incoming() -> void:
	phase = "incoming"
	rally = 0
	phase_t = 0.0
	var c := court_rect()
	var spread := clampf(0.30 + level * 0.035, 0.30, 0.46)
	var lx := W * 0.5 + rng.randf_range(-spread, spread) * W
	lx = clampf(lx, c.position.x + 30.0 * S, c.position.x + c.size.x - 30.0 * S)
	ball_from = Vector2(opp_x, opp_y() + 46.0 * S)
	ball_to = Vector2(lx, player_y() - 54.0 * S)
	ball_dur = clampf(1.35 - level * 0.07, 0.72, 1.35)
	ball_pos = ball_from
	trail.clear()

func _ball_at(t: float) -> Vector2:
	var p := ball_from.lerp(ball_to, t)
	ball_h = sin(t * PI) * 90.0 * S
	return p

func _point(winner: int, text: String) -> void:
	if phase == "point":
		return
	phase = "point"
	phase_t = 1.15
	best_rally = maxi(best_rally, rally)
	msg = text
	msg_t = 1.15
	if winner == 0:
		my_pts += 1
		add_score(120 + rally * 15)
		play_sfx("coin")
		burst(ball_pos, col("accent2"), 22, 320.0)
	else:
		ai_pts += 1
		play_sfx("hit", 0.8)
		add_shake(5.0)

func _match_over() -> bool:
	var hi := maxi(my_pts, ai_pts)
	return (hi >= 7 and absi(my_pts - ai_pts) >= 2) or hi >= 10

func _finish() -> void:
	if my_pts > ai_pts:
		add_score(500)
		finish_game(true, "Set won " + str(my_pts) + "-" + str(ai_pts) + "! Longest rally: " + str(best_rally) + " shots. Level " + str(level + 1) + " serves faster and wider.")
	else:
		finish_game(false, "Set lost " + str(my_pts) + "-" + str(ai_pts) + ". Longest rally: " + str(best_rally) + " shots. Watch the target ring and swing on time!")

func game_update(delta: float) -> void:
	swing_t = maxf(0.0, swing_t - delta)
	opp_swing_t = maxf(0.0, opp_swing_t - delta)
	cooldown = maxf(0.0, cooldown - delta)
	msg_t = maxf(0.0, msg_t - delta)
	player_x = lerpf(player_x, clampf(player_target, W * 0.08, W * 0.92), clampf(delta * 14.0, 0.0, 1.0))
	# opponent shuffles toward the target zone / ball
	var opp_goal := target_rect.get_center().x if phase == "outgoing" else W * 0.5 + sin(time * 1.7) * W * 0.08
	var opp_speed := (260.0 + level * 45.0) * S
	opp_x += clampf(opp_goal - opp_x, -opp_speed * delta, opp_speed * delta)
	if phase == "point":
		phase_t -= delta
		ball_h = maxf(0.0, ball_h - delta * 160.0 * S)
		if phase_t <= 0.0:
			if _match_over():
				_finish()
			else:
				_new_target()
				_serve_incoming()
		return
	phase_t += delta
	var t := clampf(phase_t / ball_dur, 0.0, 1.0)
	ball_pos = _ball_at(t)
	trail.push_front(ball_pos - Vector2(0, ball_h))
	if trail.size() > 12:
		trail.pop_back()
	if phase == "incoming" and t >= 1.0:
		phase = "bounce"
		phase_t = 0.0
		ball_dur = clampf(0.78 - level * 0.03, 0.48, 0.78)
		play_sfx("bounce", 1.2)
		burst(ball_pos, Color(1, 1, 1, 0.8), 6, 130.0)
	elif phase == "bounce":
		ball_h = sin(t * PI) * 46.0 * S
		if t >= 1.0:
			_point(1, "Second bounce — point lost")
	elif phase == "outgoing" and t >= 1.0:
		_land_outgoing()

func _land_outgoing() -> void:
	var c := court_rect()
	var in_court := ball_to.x >= c.position.x and ball_to.x <= c.position.x + c.size.x and ball_to.y >= c.position.y and ball_to.y <= H * 0.48
	if not in_court:
		_point(1, "Out! Fault")
		return
	play_sfx("bounce", 1.25)
	var in_target := target_rect.has_point(ball_to)
	if in_target:
		add_score(80)
		floater(ball_to + Vector2(0, -50) * S, "TARGET +80", col("accent2"))
		burst(ball_to, col("accent2"), 18, 280.0)
		play_sfx("match")
	# opponent return chance: target + quality + distance beat them
	var dist := absf(opp_x - ball_to.x) / W
	var chance := 0.82 + level * 0.03 - dist * 0.9 - last_quality * 0.35
	if in_target:
		chance -= 0.38
	if rng.randf() < clampf(chance, 0.05, 0.95):
		opp_swing_t = 0.35
		play_sfx("pop", 0.85)
		rally += 1
		_new_target()
		# return ball toward player, wider/faster with level and rally
		var spread := clampf(0.30 + level * 0.035 + rally * 0.012, 0.30, 0.47)
		var lx := clampf(W * 0.5 + rng.randf_range(-spread, spread) * W, c.position.x + 30.0 * S, c.position.x + c.size.x - 30.0 * S)
		phase = "incoming"
		phase_t = 0.0
		ball_from = Vector2(opp_x, opp_y() + 46.0 * S)
		ball_to = Vector2(lx, player_y() - 54.0 * S)
		ball_dur = clampf(1.30 - level * 0.07 - rally * 0.025, 0.66, 1.30)
		trail.clear()
	else:
		_point(0, "Winner! Target painted" if in_target else "Winner past the opponent!")

func _swing() -> void:
	if cooldown > 0.0 or phase == "point" or phase == "outgoing":
		return
	swing_t = 0.35
	cooldown = 0.42
	play_sfx("shoot", 1.3)
	var reach := 150.0 * S
	var dx := absf(player_x - ball_pos.x)
	var timing := 0.0
	if phase == "incoming":
		var t := phase_t / ball_dur
		if t < 0.72:
			floater(Vector2(player_x, player_y() - 130.0 * S), "TOO EARLY", Color.WHITE)
			return
		timing = 1.0 - absf(t - 0.96) / 0.28
	elif phase == "bounce":
		var t2 := phase_t / ball_dur
		timing = 1.0 - absf(t2 - 0.35) / 0.75
	if dx > reach:
		floater(Vector2(player_x, player_y() - 130.0 * S), "OUT OF REACH", Color.WHITE)
		return
	var pos_quality := 1.0 - dx / reach
	last_quality = clampf(timing * 0.65 + pos_quality * 0.35, 0.0, 1.0)
	rally += 1
	add_score(20)
	if last_quality > 0.82:
		floater(ball_pos + Vector2(0, -80) * S, "PERFECT TIMING", col("accent2"))
		play_sfx("pop", 1.4)
	else:
		play_sfx("pop", 1.0)
	var err := (1.0 - last_quality) * W * 0.34
	var aim := target_rect.get_center() + Vector2(rng.randf_range(-err, err), rng.randf_range(-err, err) * 0.55)
	phase = "outgoing"
	phase_t = 0.0
	ball_from = ball_pos
	ball_to = aim
	ball_dur = clampf(0.95 - last_quality * 0.25, 0.62, 0.95)
	trail.clear()
	burst(ball_pos, col("accent"), 10, 220.0)

func game_press(pos: Vector2) -> void:
	press_time = time
	press_pos = pos
	player_target = pos.x

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	player_target = pos.x

func game_release(pos: Vector2) -> void:
	# a quick tap (little movement) is a swing; a drag just moves
	if time - press_time < 0.28 and pos.distance_to(press_pos) < 42.0 * S and pos.y < H * 0.90:
		_swing()

func game_button(id: String) -> bool:
	if id == "swing":
		_swing()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_LEFT or k == KEY_A:
		player_target -= 110.0 * S
	elif k == KEY_RIGHT or k == KEY_D:
		player_target += 110.0 * S
	elif k == KEY_SPACE or k == KEY_ENTER:
		_swing()

func setup_demo() -> void:
	score = 860
	my_pts = 4
	ai_pts = 3
	rally = 6
	best_rally = 9
	player_x = W * 0.38
	player_target = player_x
	opp_x = W * 0.62
	var c := court_rect()
	target_rect = Rect2(W * 0.58, c.position.y + 30.0 * S, W * 0.26, H * 0.11)
	phase = "incoming"
	phase_t = 0.55
	ball_dur = 1.25
	ball_from = Vector2(opp_x, opp_y() + 46.0 * S)
	ball_to = Vector2(W * 0.40, player_y() - 54.0 * S)
	ball_pos = _ball_at(0.44)
	trail.clear()
	for i in 9:
		trail.append(ball_pos + Vector2(float(i) * 16.0, -float(i) * 22.0) * S)

func _draw_player(c: Vector2, shirt: Color, flip: float, swing: float) -> void:
	# shadow, legs, body, head, racket
	draw_circle(c + Vector2(0, 58) * S, 34.0 * S, Color(0, 0, 0, 0.25))
	draw_line(c + Vector2(-8, 18) * S, c + Vector2(-24, 56) * S, Color("#f2c49b"), 15.0 * S)
	draw_line(c + Vector2(8, 18) * S, c + Vector2(26, 56) * S, Color("#f2c49b"), 15.0 * S)
	draw_circle(c + Vector2(-26, 58) * S, 10.0 * S, Color.WHITE)
	draw_circle(c + Vector2(28, 58) * S, 10.0 * S, Color.WHITE)
	rr(Rect2(c + Vector2(-24, -34) * S, Vector2(48, 58) * S), shirt, 16.0 * S)
	rr(Rect2(c + Vector2(-24, 8) * S, Vector2(48, 14) * S), Color.WHITE, 6.0 * S)
	draw_circle(c + Vector2(0, -54) * S, 21.0 * S, Color("#f2c49b"))
	draw_arc(c + Vector2(0, -58) * S, 21.0 * S, PI, TAU, 18, Color("#3a2a1a"), 12.0 * S)
	rr(Rect2(c + Vector2(-22, -66) * S, Vector2(44, 11) * S), col("accent2"), 5.0 * S)
	var arm_ang := -0.7 * flip + (swing / 0.35) * 1.5 * flip if swing > 0.0 else -0.7 * flip
	var hand := c + Vector2(cos(arm_ang), sin(arm_ang)) * 52.0 * S + Vector2(0, -18) * S
	draw_line(c + Vector2(flip * 18, -22) * S, hand, Color("#f2c49b"), 14.0 * S)
	var rc := hand + Vector2(cos(arm_ang), sin(arm_ang)) * 44.0 * S
	draw_line(hand, rc, Color("#5a3a1a"), 9.0 * S)
	var pts := PackedVector2Array()
	for i in 25:
		var a := float(i) * TAU / 24.0
		pts.append(rc + Vector2(cos(a) * 30.0, sin(a) * 40.0) * S)
	draw_colored_polygon(pts, Color(1, 1, 1, 0.20))
	for i in 5:
		var off := (float(i) - 2.0) * 12.0 * S
		draw_line(rc + Vector2(off, -36.0 * S), rc + Vector2(off, 36.0 * S), Color(1, 1, 1, 0.65), 2.0 * S)
		draw_line(rc + Vector2(-27.0 * S, off * 1.2), rc + Vector2(27.0 * S, off * 1.2), Color(1, 1, 1, 0.65), 2.0 * S)
	draw_arc(rc, 34.0 * S, 0, TAU, 36, Color("#263238"), 6.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#14532d"))
	rr(Rect2(c + Vector2(-r * 0.72, -r * 0.88), Vector2(r * 1.44, r * 1.76)), Color("#2e7d5b"), r * 0.08, Color.WHITE, 3)
	draw_line(c + Vector2(-r * 0.72, 0), c + Vector2(r * 0.72, 0), Color.WHITE, r * 0.06)
	draw_line(c + Vector2(0, -r * 0.45), c + Vector2(0, r * 0.45), Color.WHITE, r * 0.04)
	draw_arc(c + Vector2(r * 0.34, -r * 0.58), r * 0.26, 0, TAU, 28, col("accent2"), r * 0.07)
	var rc := c + Vector2(-r * 0.42, r * 0.30)
	draw_line(rc + Vector2(r * 0.18, r * 0.34), rc + Vector2(r * 0.42, r * 0.78), Color("#5a3a1a"), r * 0.11)
	draw_arc(rc, r * 0.42, 0, TAU, 36, Color("#263238"), r * 0.09)
	for i in 5:
		var off := (float(i) - 2.0) * r * 0.16
		draw_line(rc + Vector2(off, -r * 0.38), rc + Vector2(off, r * 0.38), Color(1, 1, 1, 0.7), r * 0.03)
		draw_line(rc + Vector2(-r * 0.38, off), rc + Vector2(r * 0.38, off), Color(1, 1, 1, 0.7), r * 0.03)
	draw_circle(c + Vector2(r * 0.52, r * 0.52), r * 0.20, Color("#c8f169"))
	draw_arc(c + Vector2(r * 0.52, r * 0.52), r * 0.20, -1.2, 1.2, 16, Color.WHITE, r * 0.05)
	draw_arc(c + Vector2(r * 0.52, r * 0.52), r * 0.20, PI - 1.2, PI + 1.2, 16, Color.WHITE, r * 0.05)

func game_draw() -> void:
	var c := court_rect()
	# surroundings + crowd dots
	rr(Rect2(0, H * 0.115, W, H * 0.79), Color("#1b6b4a"), 0)
	var cr := RandomNumberGenerator.new()
	cr.seed = 11131
	for i in 70:
		var px := cr.randf() * W
		var py := H * 0.125 + cr.randf() * H * 0.03
		draw_circle(Vector2(px, py), 5.0 * S, Color([Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color.WHITE][i % 4], 0.6))
	# court surface with mowing stripes
	for i in 6:
		var sx := c.position.x + c.size.x * float(i) / 6.0
		draw_rect(Rect2(sx, c.position.y, c.size.x / 6.0, c.size.y), Color("#2e8b62") if i % 2 == 0 else Color("#277a54"))
	# lines
	var lc := Color.WHITE
	draw_rect(Rect2(c.position, Vector2(c.size.x, 5.0 * S)), lc)
	draw_rect(Rect2(c.position + Vector2(0, c.size.y - 5.0 * S), Vector2(c.size.x, 5.0 * S)), lc)
	draw_rect(Rect2(c.position, Vector2(5.0 * S, c.size.y)), lc)
	draw_rect(Rect2(c.position + Vector2(c.size.x - 5.0 * S, 0), Vector2(5.0 * S, c.size.y)), lc)
	var svc1 := c.position.y + c.size.y * 0.28
	var svc2 := c.position.y + c.size.y * 0.72
	draw_line(Vector2(c.position.x, svc1), Vector2(c.position.x + c.size.x, svc1), lc, 4.0 * S)
	draw_line(Vector2(c.position.x, svc2), Vector2(c.position.x + c.size.x, svc2), lc, 4.0 * S)
	draw_line(Vector2(W * 0.5, svc1), Vector2(W * 0.5, svc2), lc, 4.0 * S)
	# target zone
	var pulse := 0.75 + 0.25 * sin(time * 5.0)
	rr(target_rect, Color(col("accent2"), 0.30 * pulse), 18.0 * S, Color(col("accent2"), pulse), 4)
	draw_arc(target_rect.get_center(), 26.0 * S * pulse, 0, TAU, 28, col("accent2"), 5.0 * S)
	draw_circle(target_rect.get_center(), 7.0 * S, col("accent2"))
	text_center("TARGET", target_rect.get_center() + Vector2(0, -target_rect.size.y * 0.5 + 24.0 * S), 24.0 * S, col("accent2"), 200.0 * S)
	# landing marker for incoming ball
	if phase == "incoming" or phase == "bounce":
		draw_arc(ball_to, 30.0 * S, 0, TAU, 28, Color(1, 1, 1, 0.85), 4.0 * S)
		draw_circle(ball_to, 6.0 * S, Color.WHITE)
	# net
	var net_y := c.position.y + c.size.y * 0.5
	rr(Rect2(c.position.x - 22.0 * S, net_y - 13.0 * S, c.size.x + 44.0 * S, 26.0 * S), Color(0.08, 0.12, 0.16, 0.88), 6.0 * S)
	for i in 17:
		var nx := c.position.x + c.size.x * float(i) / 16.0
		draw_line(Vector2(nx, net_y - 11.0 * S), Vector2(nx, net_y + 11.0 * S), Color(1, 1, 1, 0.45), 2.0 * S)
	rr(Rect2(c.position.x - 22.0 * S, net_y - 16.0 * S, c.size.x + 44.0 * S, 7.0 * S), Color.WHITE, 3.0 * S)
	# trail + ball shadow + ball
	for i in trail.size():
		draw_circle(trail[i], (10.0 - float(i) * 0.7) * S, Color(Color("#c8f169"), 0.32 - float(i) * 0.024))
	draw_circle(ball_pos + Vector2(ball_h * 0.25, 10) * S, 14.0 * S, Color(0, 0, 0, 0.30))
	var bp := ball_pos - Vector2(0, ball_h)
	var br := (13.0 + ball_h / S * 0.045) * S
	draw_circle(bp, br, Color("#c8f169"))
	draw_arc(bp, br, -1.2, 1.2, 14, Color.WHITE, 3.5 * S)
	draw_arc(bp, br, PI - 1.2, PI + 1.2, 14, Color.WHITE, 3.5 * S)
	# players
	_draw_player(Vector2(opp_x, opp_y()), Color("#e63946"), -1.0, opp_swing_t)
	_draw_player(Vector2(player_x, player_y()), Color("#1d6fb8"), 1.0, swing_t)
	text_center("YOU", Vector2(player_x, player_y() + 88.0 * S), 24.0 * S, Color.WHITE, 140.0 * S)
	# scoreboard
	var sb := Rect2(W * 0.5 - 210.0 * S, top_y() + 58.0 * S, 420.0 * S, 74.0 * S)
	rr(sb, Color("#0a2e24"), 18.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("YOU  " + str(my_pts) + "  -  " + str(ai_pts) + "  OPP  LV" + str(level), sb.get_center(), 36.0 * S, Color.WHITE, sb.size.x - 16.0 * S)
	if rally >= 3 and phase != "point":
		chip(Rect2(W * 0.5 - 105.0 * S, sb.position.y + 84.0 * S, 210.0 * S, 42.0 * S), "RALLY x" + str(rally), 23.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.60), 42.0 * S, col("accent2"), W - 100.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "FIRST TO 7")
		add_button("swing", Rect2(W - margin() - 158.0 * S, H * 0.665, 158.0 * S, 88.0 * S), "SWING", col("accent"), Color("#12300f"), 34.0)
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
