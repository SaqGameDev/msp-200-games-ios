extends "res://scripts/framework.gd"
# Table Tennis Smash — side-view rally vs an AI paddle. First to 11, win by 2.

var my_pts: int = 0
var ai_pts: int = 0
var rally: int = 0
var best_rally: int = 0
var phase: String = "serve" # serve, rally, point
var phase_t: float = 0.0
var server: int = 0 # 0 = player, 1 = AI
var last_hitter: int = -1
var bounces_mine: int = 0
var bounces_ai: int = 0
var ball_pos: Vector2 = Vector2.ZERO
var ball_vel: Vector2 = Vector2.ZERO
var ball_spin: float = 0.0 # + topspin dives, - backspin floats
var trail: Array = []
var paddle_y: float = 0.0
var paddle_vel: float = 0.0
var paddle_target: float = 0.0
var ai_y: float = 0.0
var ai_error: float = 0.0
var ai_flash: float = 0.0
var my_flash: float = 0.0
var point_msg: String = ""
var point_msg_t: float = 0.0
var smash_armed: bool = false

func config() -> Dictionary:
	return {
		"title": "Table Tennis Smash",
		"tagline": "Spin it, chop it, smash it — first to 11!",
		"howto": "Drag up and down to move your paddle on the left. Where the ball meets your paddle sets the return angle, and how fast you are moving adds spin: swipe down through the ball for diving topspin, swipe up for floating backspin.\n\nCatch a high ball with a fast swipe to SMASH it past the AI. The ball must bounce once on the far side of the table — twice means the point is yours, but hitting it into the net or off the end loses the point.\n\nFirst to 11 points wins, and you must lead by 2 (capped at 15). Serves swap every two points. The AI gets faster and reads your spin better every level!",
		"seed": 10636, "sfx_base": 880.0,
		"music_notes": [523.3, 659.3, 783.99, 659.3, 587.3, 783.99],
		"palette": {"bg_top": Color("#123a63"), "bg_bottom": Color("#0b2440"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#10294a")},
		"over_demo": "The AI took the match — rematch and spin it harder!",
	}

func table_y() -> float:
	return H * 0.74

func table_left() -> float:
	return W * 0.10

func table_right() -> float:
	return W * 0.90

func net_top() -> float:
	return table_y() - 92.0 * S

func paddle_x() -> float:
	return W * 0.115

func ai_x() -> float:
	return W * 0.885

func game_start() -> void:
	my_pts = 0
	ai_pts = 0
	rally = 0
	best_rally = 0
	server = 0
	paddle_y = table_y() - 150.0 * S
	paddle_target = paddle_y
	ai_y = paddle_y
	trail.clear()
	_start_serve()
	set_hint("Drag to move your paddle — swipe for spin!")

func _start_serve() -> void:
	phase = "serve"
	phase_t = 0.85
	rally = 0
	last_hitter = -1
	bounces_mine = 0
	bounces_ai = 0
	ball_spin = 0.0
	ball_vel = Vector2.ZERO
	trail.clear()
	if server == 0:
		ball_pos = Vector2(paddle_x() + 60.0 * S, paddle_y - 30.0 * S)
	else:
		ball_pos = Vector2(ai_x() - 60.0 * S, ai_y - 30.0 * S)

func _launch_serve() -> void:
	phase = "rally"
	last_hitter = server
	var dir := 1.0 if server == 0 else -1.0
	var speed := (560.0 + level * 22.0) * S
	ball_vel = Vector2(dir * speed, -300.0 * S)
	ball_spin = dir * 60.0
	play_sfx("pop", 1.2)

func _point_to(winner: int, why: String) -> void:
	if phase == "point":
		return
	phase = "point"
	phase_t = 1.15
	best_rally = maxi(best_rally, rally)
	if winner == 0:
		my_pts += 1
		add_score(100 + rally * 10)
		point_msg = why + "  +" + str(100 + rally * 10)
		play_sfx("coin")
		burst(ball_pos, col("accent2"), 20, 300.0)
	else:
		ai_pts += 1
		point_msg = why
		play_sfx("hit", 0.8)
		add_shake(5.0)
	point_msg_t = 1.15
	var total := my_pts + ai_pts
	server = (total / 2) % 2

func _match_over() -> bool:
	var hi := maxi(my_pts, ai_pts)
	var lead := absi(my_pts - ai_pts)
	return (hi >= 11 and lead >= 2) or hi >= 15

func _finish_match() -> void:
	if my_pts > ai_pts:
		add_score(500)
		finish_game(true, "Match won " + str(my_pts) + "–" + str(ai_pts) + "! Longest rally: " + str(best_rally) + " shots. The AI is sharpening its paddle for level " + str(level + 1) + ".")
	else:
		finish_game(false, "Match lost " + str(my_pts) + "–" + str(ai_pts) + ". Longest rally: " + str(best_rally) + " shots. Spin and smashes will turn it around!")

func game_update(delta: float) -> void:
	ai_flash = maxf(0.0, ai_flash - delta)
	my_flash = maxf(0.0, my_flash - delta)
	point_msg_t = maxf(0.0, point_msg_t - delta)
	# player paddle follows drag target, tracking velocity for spin
	var old_y := paddle_y
	paddle_y = lerpf(paddle_y, clampf(paddle_target, top_y() + 110.0 * S, table_y() + 30.0 * S), clampf(delta * 22.0, 0.0, 1.0))
	paddle_vel = (paddle_y - old_y) / maxf(delta, 0.001)
	_update_ai(delta)
	if phase == "serve":
		phase_t -= delta
		var anchor := Vector2(paddle_x() + 60.0 * S, paddle_y - 30.0 * S) if server == 0 else Vector2(ai_x() - 60.0 * S, ai_y - 30.0 * S)
		ball_pos = anchor + Vector2(0, -absf(sin((0.85 - phase_t) * 7.0)) * 46.0 * S)
		if phase_t <= 0.0:
			_launch_serve()
		return
	if phase == "point":
		phase_t -= delta
		ball_vel.y += 950.0 * S * delta
		ball_pos += ball_vel * delta
		if ball_pos.y > table_y() - 12.0 * S and ball_pos.x > table_left() and ball_pos.x < table_right():
			ball_pos.y = table_y() - 12.0 * S
			ball_vel.y = -absf(ball_vel.y) * 0.55
			ball_vel.x *= 0.8
		if phase_t <= 0.0:
			if _match_over():
				_finish_match()
			else:
				_start_serve()
		return
	# rally physics: gravity + spin curve
	ball_vel.y += (950.0 * S + ball_spin) * delta
	ball_pos += ball_vel * delta
	trail.push_front(ball_pos)
	if trail.size() > 14:
		trail.pop_back()
	smash_armed = ball_vel.x < 0.0 and ball_pos.y < net_top() - 30.0 * S and ball_pos.x < W * 0.45
	_check_net()
	if phase != "rally":
		return
	_check_table_bounce()
	if phase != "rally":
		return
	_check_paddles()
	if phase != "rally":
		return
	# ball leaves the arena
	if ball_pos.x < W * 0.015 or ball_pos.x > W * 0.985 or ball_pos.y > H - 26.0 * S:
		if last_hitter == 0:
			_point_to(0 if bounces_ai >= 1 else 1, "Winner!" if bounces_ai >= 1 else "Off the end!")
		elif last_hitter == 1:
			_point_to(1 if bounces_mine >= 1 else 0, "AI winner" if bounces_mine >= 1 else "AI hit it long!")
		else:
			_start_serve()

func _check_net() -> void:
	var cx := W * 0.5
	if absf(ball_pos.x - cx) < 13.0 * S and ball_pos.y > net_top() and ball_pos.y < table_y():
		ball_pos.x = cx + (13.0 * S if ball_vel.x < 0.0 else -13.0 * S)
		ball_vel.x = -ball_vel.x * 0.22
		ball_vel.y = minf(ball_vel.y, 60.0 * S)
		play_sfx("bounce", 0.6)
		_point_to(1 - last_hitter, "Into the net!" if last_hitter == 0 else "AI nets it!")

func _check_table_bounce() -> void:
	if ball_vel.y <= 0.0:
		return
	if ball_pos.y < table_y() - 12.0 * S:
		return
	if ball_pos.x < table_left() or ball_pos.x > table_right():
		return
	ball_pos.y = table_y() - 12.0 * S
	ball_vel.y = -ball_vel.y * 0.84
	ball_vel.x *= 1.0 + clampf(ball_spin, -400.0, 400.0) * 0.00012
	play_sfx("bounce", 1.35)
	burst(ball_pos + Vector2(0, 8) * S, Color(1, 1, 1, 0.8), 5, 120.0)
	var on_mine := ball_pos.x < W * 0.5
	if on_mine:
		bounces_mine += 1
	else:
		bounces_ai += 1
	if last_hitter == 0:
		if on_mine:
			_point_to(1, "Bounced on your side!")
		elif bounces_ai >= 2:
			_point_to(0, "Double bounce — point!")
	elif last_hitter == 1:
		if not on_mine:
			_point_to(0, "AI bounced it home!")
		elif bounces_mine >= 2:
			_point_to(1, "Too slow — double bounce!")

func _check_paddles() -> void:
	# player paddle
	if ball_vel.x < 0.0 and ball_pos.x <= paddle_x() + 26.0 * S and ball_pos.x > paddle_x() - 60.0 * S:
		var off := ball_pos.y - paddle_y
		if absf(off) <= 76.0 * S:
			_player_return(off)
			return
	# AI paddle
	if ball_vel.x > 0.0 and ball_pos.x >= ai_x() - 26.0 * S and ball_pos.x < ai_x() + 60.0 * S:
		var off2 := ball_pos.y - ai_y
		if absf(off2) <= 76.0 * S:
			_ai_return(off2)

func _player_return(off: float) -> void:
	rally += 1
	last_hitter = 0
	bounces_mine = 0
	bounces_ai = 0
	my_flash = 0.18
	var frac := clampf(off / (76.0 * S), -1.0, 1.0)
	var swipe := clampf(paddle_vel, -1500.0 * S, 1500.0 * S)
	var is_smash := ball_pos.y < net_top() - 26.0 * S and absf(swipe) > 520.0 * S
	var speed := (640.0 + level * 18.0 + rally * 14.0) * S + absf(swipe) * 0.22
	if is_smash:
		speed *= 1.55
		add_score(40)
		floater(ball_pos + Vector2(90, -70) * S, "SMASH! +40", col("accent2"))
		add_shake(6.0)
		play_sfx("shoot", 1.1)
	else:
		play_sfx("pop", 1.0 + rally * 0.03)
	ball_pos.x = paddle_x() + 28.0 * S
	ball_vel.x = minf(speed, 1500.0 * S)
	var lift := -330.0 * S + frac * 300.0 * S + swipe * 0.16
	if ball_pos.y > net_top():
		lift = minf(lift, -240.0 * S) # must clear the net from low
	if is_smash:
		lift = clampf(lift, -60.0 * S, 320.0 * S)
	ball_vel.y = clampf(lift, -640.0 * S, 420.0 * S)
	ball_spin = clampf(swipe * 0.55, -520.0, 520.0)
	add_score(15)
	burst(ball_pos, col("accent"), 8, 200.0)
	# AI commits to a read with error — big spin fools it more
	var err_max := maxf(12.0, 78.0 - level * 8.0) * S + absf(ball_spin) * 0.10 * S
	ai_error = rng.randf_range(-err_max, err_max)

func _ai_return(off: float) -> void:
	rally += 1
	last_hitter = 1
	bounces_mine = 0
	bounces_ai = 0
	ai_flash = 0.18
	var frac := clampf(off / (76.0 * S), -1.0, 1.0)
	var speed := (600.0 + level * 42.0 + rally * 16.0) * S
	var aim_err := rng.randf_range(-1.0, 1.0) * maxf(0.04, 0.30 - level * 0.03)
	ball_pos.x = ai_x() - 28.0 * S
	ball_vel.x = -minf(speed, 1420.0 * S)
	var lift := -330.0 * S + frac * 280.0 * S + aim_err * 420.0 * S
	if ball_pos.y > net_top() and aim_err > -0.12:
		lift = minf(lift, -235.0 * S)
	ball_vel.y = clampf(lift, -640.0 * S, 460.0 * S)
	ball_spin = rng.randf_range(-260.0, 260.0) - level * 12.0
	play_sfx("pop", 0.85)
	burst(ball_pos, Color("#38b6ff"), 8, 200.0)

func _update_ai(delta: float) -> void:
	var target := table_y() - 150.0 * S
	if phase == "rally" and ball_vel.x > 0.0:
		var t := clampf((ai_x() - ball_pos.x) / maxf(ball_vel.x, 60.0), 0.0, 1.4)
		var pred := ball_pos.y + ball_vel.y * t + 0.5 * (950.0 * S + ball_spin) * t * t
		# crude bounce compensation: a dipping ball comes back up off the table
		if pred > table_y() - 40.0 * S:
			pred = table_y() - 40.0 * S - (pred - (table_y() - 40.0 * S)) * 0.45
		target = pred + ai_error
	elif phase == "serve" and server == 1:
		target = table_y() - 150.0 * S + sin(time * 2.4) * 26.0 * S
	var ai_speed := minf((360.0 + level * 62.0) * S, 860.0 * S)
	var diff := clampf(target, top_y() + 110.0 * S, table_y() + 30.0 * S) - ai_y
	ai_y += clampf(diff, -ai_speed * delta, ai_speed * delta)

func game_press(pos: Vector2) -> void:
	paddle_target = pos.y

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	paddle_target = pos.y

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_UP or k == KEY_W:
		paddle_target -= 90.0 * S
	elif k == KEY_DOWN or k == KEY_S:
		paddle_target += 90.0 * S

func setup_demo() -> void:
	score = 1240
	my_pts = 7
	ai_pts = 5
	rally = 9
	best_rally = 12
	server = 1
	phase = "rally"
	last_hitter = 1
	bounces_mine = 1
	bounces_ai = 0
	paddle_y = table_y() - 190.0 * S
	paddle_target = paddle_y
	ai_y = table_y() - 130.0 * S
	ball_pos = Vector2(W * 0.34, net_top() - 120.0 * S)
	ball_vel = Vector2(-560.0 * S, 60.0 * S)
	ball_spin = 240.0
	trail.clear()
	for i in 10:
		trail.append(ball_pos + Vector2(float(i) * 26.0, -float(i) * 7.0) * S)

func _draw_paddle(c: Vector2, face: Color, flip: float, flash: float) -> void:
	# handle
	draw_line(c + Vector2(-flip * 8.0, 34.0) * S, c + Vector2(-flip * 34.0, 92.0) * S, Color("#8a5a2b"), 20.0 * S)
	draw_line(c + Vector2(-flip * 8.0, 34.0) * S, c + Vector2(-flip * 34.0, 92.0) * S, Color("#a9743f"), 12.0 * S)
	# blade
	var pts := PackedVector2Array()
	for i in 25:
		var a := float(i) * TAU / 24.0
		pts.append(c + Vector2(cos(a) * 40.0, sin(a) * 62.0) * S)
	draw_colored_polygon(pts, Color("#d9a05b"))
	var pts2 := PackedVector2Array()
	for i in 25:
		var a := float(i) * TAU / 24.0
		pts2.append(c + Vector2(flip * 5.0 + cos(a) * 35.0, sin(a) * 56.0) * S)
	draw_colored_polygon(pts2, face.lightened(flash * 1.6))
	draw_arc(c + Vector2(flip * 5.0, 0) * S, 30.0 * S, -1.1, 1.1, 16, Color(1, 1, 1, 0.35), 5.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0e3a5c"))
	# table + net
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.42), Vector2(r * 1.9, r * 0.16)), Color("#1d6fb8"), r * 0.05)
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.42), Vector2(r * 1.9, r * 0.05)), Color.WHITE, r * 0.02)
	for lx in [-0.78, 0.78]:
		draw_line(c + Vector2(lx * r, r * 0.58), c + Vector2(lx * r * 1.08, r * 0.95), Color("#8d93a3"), r * 0.07)
	for i in 5:
		var nx := c.x + (float(i) - 2.0) * r * 0.07
		draw_line(Vector2(nx, c.y + r * 0.08), Vector2(nx, c.y + r * 0.42), Color(1, 1, 1, 0.75), r * 0.025)
	draw_line(c + Vector2(-r * 0.16, r * 0.08), c + Vector2(r * 0.16, r * 0.08), Color.WHITE, r * 0.05)
	# big paddle left, small right
	var pc := c + Vector2(-r * 0.52, -r * 0.28)
	draw_line(pc + Vector2(-r * 0.1, r * 0.3), pc + Vector2(-r * 0.34, r * 0.72), Color("#8a5a2b"), r * 0.16)
	draw_circle(pc, r * 0.46, Color("#d9a05b"))
	draw_circle(pc + Vector2(r * 0.05, 0), r * 0.40, col("accent"))
	draw_arc(pc + Vector2(r * 0.05, 0), r * 0.27, -1.1, 1.1, 18, Color(1, 1, 1, 0.4), r * 0.05)
	var ac := c + Vector2(r * 0.68, -r * 0.05)
	draw_line(ac + Vector2(r * 0.08, r * 0.22), ac + Vector2(r * 0.28, r * 0.56), Color("#8a5a2b"), r * 0.12)
	draw_circle(ac, r * 0.34, Color("#d9a05b"))
	draw_circle(ac + Vector2(-r * 0.04, 0), r * 0.29, Color("#22262e"))
	# ball with spin swoosh
	for i in 4:
		var bp := c + Vector2(r * (0.02 + float(i) * 0.13), -r * (0.72 - float(i) * 0.10))
		draw_circle(bp, r * (0.05 + float(i) * 0.02), Color(1, 1, 1, 0.35 + float(i) * 0.15))
	draw_circle(c + Vector2(r * 0.52, -r * 0.34), r * 0.15, Color.WHITE)
	draw_circle(c + Vector2(r * 0.47, -r * 0.39), r * 0.05, Color("#cfe3f2"))

func game_draw() -> void:
	# arena crowd tiers
	for row in 3:
		var y := top_y() + (86.0 + row * 34.0) * S
		rr(Rect2(margin() * 0.5, y, W - margin(), 30.0 * S), Color(0, 0, 0, 0.22), 12.0 * S)
		var cr := RandomNumberGenerator.new()
		cr.seed = 700 + row
		for i in 46:
			var px := margin() * 0.7 + cr.randf() * (W - margin() * 1.4)
			var cols := [Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color("#b8f0d8"), Color("#ffb36b")]
			draw_circle(Vector2(px, y + 15.0 * S + sin(time * 3.0 + float(i) * 1.3) * 2.5 * S), 7.0 * S, Color(cols[i % 5], 0.55))
	# floor
	rr(Rect2(0, table_y() + 118.0 * S, W, H - table_y() - 118.0 * S), Color("#7a4a26"), 0)
	for i in 9:
		draw_line(Vector2(W * float(i) / 8.0, table_y() + 118.0 * S), Vector2(W * float(i) / 8.0 - 60.0 * S, H), Color(0, 0, 0, 0.18), 4.0 * S)
	# table legs + apron + top
	for lx in [0.16, 0.84]:
		rr(Rect2(W * lx - 12.0 * S, table_y() + 26.0 * S, 24.0 * S, 96.0 * S), Color("#39424e"), 6.0 * S)
		rr(Rect2(W * lx - 52.0 * S, table_y() + 112.0 * S, 104.0 * S, 14.0 * S), Color("#2b333d"), 6.0 * S)
	rr(Rect2(table_left(), table_y(), table_right() - table_left(), 30.0 * S), Color("#14507f"), 8.0 * S)
	rr(Rect2(table_left() - 14.0 * S, table_y() - 12.0 * S, table_right() - table_left() + 28.0 * S, 16.0 * S), Color("#1d6fb8"), 6.0 * S)
	rr(Rect2(table_left() - 14.0 * S, table_y() - 12.0 * S, table_right() - table_left() + 28.0 * S, 5.0 * S), Color.WHITE, 2.0 * S)
	draw_line(Vector2(W * 0.5, table_y() - 12.0 * S), Vector2(W * 0.5, table_y() + 4.0 * S), Color(1, 1, 1, 0.7), 4.0 * S)
	# net
	var cx := W * 0.5
	for i in 7:
		var nx := cx + (float(i) - 3.0) * 9.0 * S
		draw_line(Vector2(nx, net_top()), Vector2(nx, table_y() - 10.0 * S), Color(1, 1, 1, 0.55), 2.5 * S)
	for i in 5:
		var ny := net_top() + float(i) * 20.0 * S
		draw_line(Vector2(cx - 30.0 * S, ny), Vector2(cx + 30.0 * S, ny), Color(1, 1, 1, 0.45), 2.5 * S)
	rr(Rect2(cx - 34.0 * S, net_top() - 7.0 * S, 68.0 * S, 12.0 * S), Color.WHITE, 5.0 * S)
	draw_line(Vector2(cx - 32.0 * S, net_top()), Vector2(cx - 32.0 * S, table_y() + 16.0 * S), Color("#22262e"), 6.0 * S)
	draw_line(Vector2(cx + 32.0 * S, net_top()), Vector2(cx + 32.0 * S, table_y() + 16.0 * S), Color("#22262e"), 6.0 * S)
	# ball shadow + trail
	var sh_y := table_y() - 8.0 * S
	if ball_pos.x > table_left() and ball_pos.x < table_right() and ball_pos.y < sh_y:
		var sh_a := clampf(1.0 - (sh_y - ball_pos.y) / (420.0 * S), 0.08, 0.4)
		draw_circle(Vector2(ball_pos.x, sh_y), 15.0 * S, Color(0, 0, 0, sh_a))
	for i in trail.size():
		var tp: Vector2 = trail[i]
		var tc := col("accent2") if ball_spin > 160.0 else (Color("#7fd4f7") if ball_spin < -160.0 else Color.WHITE)
		draw_circle(tp, (11.0 - float(i) * 0.7) * S, Color(tc, 0.34 - float(i) * 0.022))
	# paddles + ball
	_draw_paddle(Vector2(ai_x(), ai_y), Color("#22262e"), -1.0, ai_flash)
	_draw_paddle(Vector2(paddle_x(), paddle_y), col("accent"), 1.0, my_flash)
	if smash_armed and phase == "rally":
		text_center("SMASH IT!", Vector2(paddle_x() + 130.0 * S, paddle_y - 110.0 * S), 34.0 * S, col("accent2"), 280.0 * S)
	draw_circle(ball_pos, 13.0 * S, Color.WHITE)
	draw_circle(ball_pos + Vector2(-4, -4) * S, 5.0 * S, Color("#e8f2f8"))
	draw_arc(ball_pos, 13.0 * S, time * 6.0, time * 6.0 + 2.2, 12, Color("#ffb36b"), 3.0 * S)
	# scoreboard
	var sb := Rect2(W * 0.5 - 250.0 * S, top_y() + 66.0 * S, 500.0 * S, 96.0 * S)
	rr(sb, Color("#0d2138"), 20.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("YOU", Vector2(W * 0.5 - 150.0 * S, sb.position.y + 30.0 * S), 25.0 * S, col("accent2"), 160.0 * S)
	text_center("AI  LV" + str(level), Vector2(W * 0.5 + 150.0 * S, sb.position.y + 30.0 * S), 25.0 * S, Color("#7fd4f7"), 180.0 * S)
	text_center(str(my_pts), Vector2(W * 0.5 - 150.0 * S, sb.position.y + 72.0 * S), 52.0 * S, Color.WHITE, 160.0 * S)
	text_center("–", Vector2(W * 0.5, sb.position.y + 66.0 * S), 44.0 * S, Color(1, 1, 1, 0.7), 60.0 * S)
	text_center(str(ai_pts), Vector2(W * 0.5 + 150.0 * S, sb.position.y + 72.0 * S), 52.0 * S, Color.WHITE, 160.0 * S)
	var serve_x := W * 0.5 - 150.0 * S if server == 0 else W * 0.5 + 150.0 * S
	draw_circle(Vector2(serve_x, sb.position.y + 88.0 * S), 6.0 * S, col("accent2"))
	if rally >= 4 and phase == "rally":
		chip(Rect2(W * 0.5 - 110.0 * S, sb.position.y + 108.0 * S, 220.0 * S, 44.0 * S), "RALLY x" + str(rally), 24.0)
	if point_msg_t > 0.0:
		text_center(point_msg, Vector2(W * 0.5, H * 0.40), 46.0 * S, col("accent2"), W - 120.0 * S)
	if phase == "serve":
		var who := "Your serve" if server == 0 else "AI serving…"
		text_center(who, Vector2(W * 0.5, H * 0.40), 34.0 * S, Color(1, 1, 1, 0.9), 420.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "FIRST TO 11")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
