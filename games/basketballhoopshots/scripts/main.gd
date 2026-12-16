extends "res://scripts/framework.gd"
# Basketball Hoop Shots — flick the ball through a moving hoop against the clock.

var baskets: int = 0
var quota: int = 8
var shots: int = 0
var streak: int = 0
var best_streak: int = 0
var swishes: int = 0
var clock: float = 60.0
var phase: String = "aim" # aim, fly, settle
var phase_t: float = 0.0
var ball_pos: Vector2 = Vector2.ZERO
var ball_vel: Vector2 = Vector2.ZERO
var ball_rot: float = 0.0
var touched_rim: bool = false
var touched_board: bool = false
var scored_this_shot: bool = false
var prev_ball_y: float = 0.0
var net_t: float = 0.0
var press_pos: Vector2 = Vector2.ZERO
var drag_pos: Vector2 = Vector2.ZERO
var aiming: bool = false
var aim_angle: float = -1.15 # keyboard aim fallback
var aim_power: float = 0.72
var msg: String = ""
var msg_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Basketball Hoop Shots",
		"tagline": "Flick it, swish it, beat the buzzer!",
		"howto": "Flick upward on the ball to shoot — a longer, faster flick throws harder, and the dotted arc previews your shot. Lead the moving hoop: it slides side to side, faster and wider every level.\n\nDrop the ball clean through without touching rim or board for a SWISH bonus. Consecutive baskets build a streak multiplier, but a miss resets it. Rim bounces can still drop in!\n\nSink the quota of baskets before the 60-second clock runs out to win the round.",
		"seed": 10737, "sfx_base": 392.0,
		"music_notes": [392.0, 493.9, 587.3, 493.9, 440.0, 587.3],
		"palette": {"bg_top": Color("#1c2f5e"), "bg_bottom": Color("#0e1a38"), "accent": Color("#ff7b1c"), "accent2": Color("#ffd60a"), "panel": Color("#16264c")},
		"over_demo": "The buzzer beat you this time — run it back!",
	}

func hoop_y() -> float:
	return top_y() + 330.0 * S

func hoop_x() -> float:
	var amp := minf(90.0 + level * 26.0, 230.0) * S
	var speed := 0.55 + level * 0.16
	return W * 0.5 + sin(time * speed * TAU * 0.28) * amp

func rim_half() -> float:
	return 52.0 * S

func ball_home() -> Vector2:
	return Vector2(W * 0.5, bottom_y() - 300.0 * S)

func ball_r() -> float:
	return 44.0 * S

func game_start() -> void:
	baskets = 0
	quota = 7 + level
	shots = 0
	streak = 0
	best_streak = 0
	swishes = 0
	clock = 60.0
	aiming = false
	_reset_ball()
	set_hint("Flick up to shoot — lead the moving hoop!")

func _reset_ball() -> void:
	phase = "aim"
	phase_t = 0.0
	ball_pos = ball_home()
	ball_vel = Vector2.ZERO
	touched_rim = false
	touched_board = false
	scored_this_shot = false

func _shoot(vel: Vector2) -> void:
	if phase != "aim":
		return
	phase = "fly"
	phase_t = 0.0
	shots += 1
	ball_vel = vel
	prev_ball_y = ball_pos.y
	play_sfx("shoot", 0.8)
	burst(ball_pos, Color(1, 1, 1, 0.7), 6, 140.0)

func _flick_velocity() -> Vector2:
	var swipe := drag_pos - press_pos
	var vel := swipe * 4.6
	vel.y = minf(vel.y, -420.0 * S)
	if vel.length() > 1980.0 * S:
		vel = vel.normalized() * 1980.0 * S
	return vel

func game_press(pos: Vector2) -> void:
	if phase != "aim":
		return
	press_pos = pos
	drag_pos = pos
	aiming = true

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if aiming:
		drag_pos = pos

func game_release(_pos: Vector2) -> void:
	if not aiming or phase != "aim":
		aiming = false
		return
	aiming = false
	var swipe := drag_pos - press_pos
	if swipe.y > -60.0 * S or swipe.length() < 70.0 * S:
		set_hint("Flick upward, longer for more power!")
		return
	_shoot(_flick_velocity())

func game_key(k: int, pressed: bool) -> void:
	if not pressed or phase != "aim":
		return
	if k == KEY_LEFT or k == KEY_A:
		aim_angle -= 0.07
	elif k == KEY_RIGHT or k == KEY_D:
		aim_angle += 0.07
	elif k == KEY_UP or k == KEY_W:
		aim_power = clampf(aim_power + 0.05, 0.3, 1.0)
	elif k == KEY_DOWN or k == KEY_S:
		aim_power = clampf(aim_power - 0.05, 0.3, 1.0)
	elif k == KEY_SPACE or k == KEY_ENTER:
		_shoot(Vector2(cos(aim_angle), sin(aim_angle)) * (900.0 + aim_power * 950.0) * S)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	net_t = maxf(0.0, net_t - delta)
	if phase == "aim":
		ball_pos = ball_home() + Vector2(0, sin(time * 2.6) * 7.0 * S)
		ball_rot += delta * 0.6
	clock -= delta
	if clock <= 0.0:
		clock = 0.0
		if baskets >= quota:
			_win_round()
		else:
			finish_game(false, "Time! You sank " + str(baskets) + " of " + str(quota) + " baskets with a best streak of x" + str(best_streak) + ". Lead the hoop a little more!")
		return
	if phase == "fly" or phase == "settle":
		phase_t += delta
		prev_ball_y = ball_pos.y
		ball_vel.y += 1550.0 * S * delta
		ball_pos += ball_vel * delta
		ball_rot += ball_vel.x * delta / maxf(ball_r(), 1.0)
		_collide(delta)
		var floor_y := bottom_y() - 150.0 * S
		if ball_pos.y > floor_y - ball_r():
			ball_pos.y = floor_y - ball_r()
			if absf(ball_vel.y) > 240.0 * S:
				ball_vel.y = -ball_vel.y * 0.58
				ball_vel.x *= 0.82
				play_sfx("bounce", 0.7)
				burst(ball_pos + Vector2(0, ball_r() * 0.8), Color(1, 1, 1, 0.5), 5, 110.0)
			else:
				ball_vel.y = 0.0
				ball_vel.x = lerpf(ball_vel.x, 0.0, delta * 6.0)
		if ball_pos.x < ball_r():
			ball_pos.x = ball_r()
			ball_vel.x = absf(ball_vel.x) * 0.7
		elif ball_pos.x > W - ball_r():
			ball_pos.x = W - ball_r()
			ball_vel.x = -absf(ball_vel.x) * 0.7
		var done := phase_t > 2.6 or (phase_t > 0.9 and ball_pos.y >= floor_y - ball_r() - 2.0 and ball_vel.length() < 260.0 * S)
		if done:
			if not scored_this_shot:
				if streak >= 2:
					msg = "Streak lost!"
					msg_t = 1.0
				streak = 0
			_reset_ball()

func _collide(_delta: float) -> void:
	var hx := hoop_x()
	var hy := hoop_y()
	# backboard (above and behind rim)
	var board := Rect2(hx - 96.0 * S, hy - 168.0 * S, 192.0 * S, 128.0 * S)
	if board.grow(ball_r() * 0.8).has_point(ball_pos) and not scored_this_shot:
		if ball_vel.y < 0.0 and ball_pos.y > board.position.y + board.size.y - 20.0 * S:
			ball_pos.y = board.position.y + board.size.y + ball_r() * 0.8
			ball_vel.y = absf(ball_vel.y) * 0.45
			touched_board = true
			play_sfx("hit", 0.9)
		elif ball_vel.x != 0.0 and ball_pos.y < board.position.y + board.size.y:
			var side := 1.0 if ball_pos.x > hx else -1.0
			if absf(ball_pos.x - hx) > 60.0 * S:
				ball_pos.x = hx + side * (96.0 * S + ball_r() * 0.8)
				ball_vel.x = side * absf(ball_vel.x) * 0.5
				touched_board = true
				play_sfx("hit", 0.9)
	# rim ends as small circles
	for side in [-1.0, 1.0]:
		var rim_pt := Vector2(hx + side * rim_half(), hy)
		var d := ball_pos.distance_to(rim_pt)
		var min_d := ball_r() + 9.0 * S
		if d < min_d and d > 0.01:
			var n := (ball_pos - rim_pt) / d
			ball_pos = rim_pt + n * min_d
			var vn := ball_vel.dot(n)
			if vn < 0.0:
				ball_vel = (ball_vel - n * vn * 1.62) * 0.82
				touched_rim = true
				play_sfx("bounce", 1.7)
				burst(rim_pt, col("accent2"), 6, 160.0)
	# scoring: crossing rim plane downward inside the ring
	if not scored_this_shot and ball_vel.y > 0.0 and prev_ball_y < hy and ball_pos.y >= hy:
		if absf(ball_pos.x - hx) < rim_half() - 14.0 * S:
			_score_basket(hx, hy)

func _score_basket(hx: float, hy: float) -> void:
	scored_this_shot = true
	baskets += 1
	streak += 1
	best_streak = maxi(best_streak, streak)
	net_t = 0.55
	var swish := not touched_rim and not touched_board
	if swish:
		swishes += 1
	var mult := 1.0 + float(mini(streak - 1, 6)) * 0.5
	var pts := int((100.0 + (60.0 if swish else 0.0)) * mult)
	add_score(pts)
	ball_vel.x *= 0.25
	ball_vel.y = maxf(ball_vel.y, 420.0 * S)
	ball_pos.x = lerpf(ball_pos.x, hx, 0.6)
	msg = ("SWISH! +" if swish else "Bucket! +") + str(pts)
	if streak >= 3:
		msg += "  x" + str(streak) + " streak"
	msg_t = 1.25
	play_sfx("coin", 1.0 + streak * 0.06)
	burst(Vector2(hx, hy + 30.0 * S), col("accent2"), 26, 340.0)
	floater(Vector2(hx, hy - 60.0 * S), "+" + str(pts), col("accent2"))
	if baskets >= quota:
		_win_round()

func _win_round() -> void:
	if state != State.PLAY:
		return
	var time_bonus := int(clock) * 10
	add_score(400 + time_bonus)
	finish_game(true, "Quota smashed: " + str(baskets) + " baskets, " + str(swishes) + " swishes, best streak x" + str(best_streak) + ", " + str(int(clock)) + "s to spare (+" + str(time_bonus) + ")!")

func setup_demo() -> void:
	score = 1350
	baskets = 5
	quota = 8
	shots = 7
	streak = 3
	best_streak = 3
	swishes = 2
	clock = 34.0
	phase = "fly"
	phase_t = 0.55
	ball_pos = Vector2(W * 0.40, hoop_y() - 210.0 * S)
	ball_vel = Vector2(150.0 * S, -160.0 * S)
	ball_rot = 1.2
	net_t = 0.3
	msg = "SWISH! +240"
	msg_t = 1.0

func _draw_ball(c: Vector2, r: float, rot: float) -> void:
	draw_circle(c + Vector2(0, r * 0.12), r, Color(0, 0, 0, 0.25))
	draw_circle(c, r, Color("#f2762e"))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.32), r * 0.55, Color("#ff9a4d"))
	var seam := Color("#7a3410")
	draw_arc(c, r * 0.98, 0, TAU, 36, seam, r * 0.06)
	for k in 2:
		var a := rot + float(k) * PI * 0.5
		var dir := Vector2(cos(a), sin(a))
		draw_line(c - dir * r * 0.98, c + dir * r * 0.98, seam, r * 0.055)
	for sgn in [-1.0, 1.0]:
		var a2: float = rot + float(sgn) * 0.9
		var off := Vector2(cos(a2), sin(a2)) * r * 0.52
		draw_arc(c + off, r * 0.62, a2 + 1.9, a2 + 4.4, 20, seam, r * 0.05)
	draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.16, Color(1, 1, 1, 0.75))

func _draw_hoop() -> void:
	var hx := hoop_x()
	var hy := hoop_y()
	# support arm from top
	draw_line(Vector2(hx, top_y() + 60.0 * S), Vector2(hx, hy - 168.0 * S), Color("#39424e"), 20.0 * S)
	draw_line(Vector2(hx, top_y() + 60.0 * S), Vector2(hx, hy - 168.0 * S), Color("#556270"), 10.0 * S)
	# backboard
	var board := Rect2(hx - 96.0 * S, hy - 168.0 * S, 192.0 * S, 128.0 * S)
	rr(board, Color(0.92, 0.96, 1.0, 0.92), 14.0 * S, col("accent"), 5)
	rr(Rect2(hx - 52.0 * S, hy - 108.0 * S, 104.0 * S, 76.0 * S), Color(0, 0, 0, 0), 6.0 * S, col("accent"), 5)
	rr(Rect2(board.position + Vector2(10, 8) * S, Vector2(70, 26) * S), Color(1, 1, 1, 0.55), 10.0 * S)
	# net (sways after a basket)
	var sway := sin(time * 16.0) * 14.0 * S * net_t
	var net_bot := hy + 104.0 * S
	for i in 7:
		var fx := -1.0 + float(i) / 3.0
		var top_pt := Vector2(hx + fx * rim_half(), hy + 4.0 * S)
		var bot_pt := Vector2(hx + fx * rim_half() * 0.55 + sway, net_bot)
		draw_line(top_pt, bot_pt, Color(1, 1, 1, 0.85), 3.5 * S)
		var cross_pt := Vector2(hx - fx * rim_half() * 0.8, hy + 52.0 * S)
		draw_line(top_pt, cross_pt + Vector2(sway * 0.5, 0), Color(1, 1, 1, 0.5), 2.5 * S)
	draw_arc(Vector2(hx + sway, net_bot), rim_half() * 0.55, 0.15, PI - 0.15, 20, Color(1, 1, 1, 0.8), 3.5 * S)
	# rim
	rr(Rect2(hx - rim_half() - 10.0 * S, hy - 8.0 * S, (rim_half() + 10.0 * S) * 2.0, 15.0 * S), Color("#e63946"), 7.0 * S)
	draw_circle(Vector2(hx - rim_half(), hy), 9.0 * S, Color("#c22a38"))
	draw_circle(Vector2(hx + rim_half(), hy), 9.0 * S, Color("#c22a38"))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#16264c"))
	for o in [Vector2(-0.85, -0.8), Vector2(0.85, -0.7), Vector2(-0.95, 0.1)]:
		draw_circle(c + o * r, r * 0.05, Color("#ffe27a"))
	# backboard + rim + net
	rr(Rect2(c + Vector2(-r * 0.52, -r * 0.92), Vector2(r * 1.04, r * 0.72)), Color(0.92, 0.96, 1.0, 0.95), r * 0.08, col("accent"), int(r * 0.05))
	rr(Rect2(c + Vector2(-r * 0.28, -r * 0.58), Vector2(r * 0.56, r * 0.40)), Color(0, 0, 0, 0), r * 0.04, col("accent"), int(r * 0.045))
	for i in 5:
		var fx := -1.0 + float(i) / 2.0
		draw_line(c + Vector2(fx * r * 0.34, -r * 0.14), c + Vector2(fx * r * 0.19, r * 0.34), Color.WHITE, r * 0.035)
		draw_line(c + Vector2(fx * r * 0.34, -r * 0.14), c + Vector2(-fx * r * 0.27, r * 0.10), Color(1, 1, 1, 0.55), r * 0.028)
	rr(Rect2(c + Vector2(-r * 0.42, -r * 0.22), Vector2(r * 0.84, r * 0.11)), Color("#e63946"), r * 0.05)
	# ball dropping in + motion arcs
	for i in 3:
		draw_arc(c + Vector2(-r * 0.55, r * 0.42), r * (0.30 + float(i) * 0.16), -2.4, -0.7, 18, Color(col("accent2"), 0.75 - float(i) * 0.2), r * 0.045)
	_draw_ball(c + Vector2(r * 0.06, r * 0.52), r * 0.44, 0.7)

func game_draw() -> void:
	# crowd band
	var crowd := Rect2(0, top_y() + 62.0 * S, W, 120.0 * S)
	rr(crowd, Color(0, 0, 0, 0.28), 0)
	var cr := RandomNumberGenerator.new()
	cr.seed = 4242
	for i in 90:
		var px := cr.randf() * W
		var py := crowd.position.y + 14.0 * S + cr.randf() * 92.0 * S
		var cols := [Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color("#b8f0d8"), Color("#ffb36b"), Color("#e8eef2")]
		draw_circle(Vector2(px, py + sin(time * 3.4 + float(i) * 1.1) * 3.0 * S), 8.0 * S, Color(cols[i % 6], 0.6))
	# court floor with perspective lines
	var floor_y := bottom_y() - 150.0 * S
	rr(Rect2(0, floor_y, W, H - floor_y), Color("#b8773a"), 0)
	for i in 7:
		draw_line(Vector2(W * float(i) / 6.0, floor_y), Vector2(W * 0.5 + (W * float(i) / 6.0 - W * 0.5) * 1.5, H), Color(0, 0, 0, 0.16), 4.0 * S)
	draw_line(Vector2(0, floor_y), Vector2(W, floor_y), Color.WHITE, 5.0 * S)
	draw_arc(Vector2(W * 0.5, floor_y + 130.0 * S), 150.0 * S, PI, TAU, 36, Color(1, 1, 1, 0.75), 5.0 * S)
	draw_circle(Vector2(W * 0.5, floor_y + 130.0 * S), 9.0 * S, Color(1, 1, 1, 0.8))
	# hoop travel guide
	var amp := minf(90.0 + level * 26.0, 230.0) * S
	draw_line(Vector2(W * 0.5 - amp, top_y() + 196.0 * S), Vector2(W * 0.5 + amp, top_y() + 196.0 * S), Color(1, 1, 1, 0.22), 4.0 * S)
	_draw_hoop()
	# aim preview dots
	if aiming and phase == "aim":
		var vel := _flick_velocity()
		var p := ball_pos
		var v := vel
		for i in 16:
			var dt := 0.055
			v.y += 1550.0 * S * dt
			p += v * dt
			if i % 2 == 0:
				draw_circle(p, (8.0 - float(i) * 0.32) * S, Color(col("accent2"), 0.85 - float(i) * 0.04))
	# hands hint under ball while aiming phase
	if phase == "aim":
		var bob := sin(time * 3.0) * 8.0 * S
		text_center("▲ flick ▲", ball_pos + Vector2(0, ball_r() + 44.0 * S + bob), 27.0 * S, Color(1, 1, 1, 0.85), 300.0 * S)
	_draw_ball(ball_pos, ball_r(), ball_rot)
	# quota pips + streak
	var pip_y := top_y() + 222.0 * S
	var pip_w := minf(38.0 * S, (W - 2.0 * margin()) / maxf(float(quota), 1.0))
	var pip_x := W * 0.5 - pip_w * float(quota) * 0.5
	for i in quota:
		var ctr := Vector2(pip_x + pip_w * (float(i) + 0.5), pip_y)
		if i < baskets:
			draw_circle(ctr, 13.0 * S, Color("#f2762e"))
			draw_arc(ctr, 13.0 * S, 0, TAU, 20, Color("#7a3410"), 2.5 * S)
			draw_line(ctr + Vector2(-13, 0) * S, ctr + Vector2(13, 0) * S, Color("#7a3410"), 2.5 * S)
		else:
			draw_arc(ctr, 13.0 * S, 0, TAU, 20, Color(1, 1, 1, 0.45), 3.0 * S)
	if streak >= 2:
		chip(Rect2(W - margin() - 196.0 * S, top_y() + 66.0 * S, 196.0 * S, 50.0 * S), "STREAK x" + str(streak), 25.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.52), 52.0 * S, col("accent2"), W - 80.0 * S)
	# clock bar
	var tb := Rect2(margin(), bottom_y() - 118.0 * S, W - 2.0 * margin(), 34.0 * S)
	rr(tb, Color(0, 0, 0, 0.45), 17.0 * S)
	var frac := clampf(clock / 60.0, 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		Color("#2ee66b") if frac > 0.25 else Color("#ff4757"), 14.0 * S)
	text_center(str(int(ceil(clock))) + "s   •   " + str(baskets) + "/" + str(quota) + " baskets", tb.get_center(), 24.0 * S, Color.WHITE, tb.size.x)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "LV " + str(level) + "  HOOPS")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
