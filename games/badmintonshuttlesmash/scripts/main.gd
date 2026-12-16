extends "res://scripts/framework.gd"
# Badminton Shuttle Smash — side view, drag shuttle physics, smash/drop/clear vs AI.

var my_pts: int = 0
var ai_pts: int = 0
var rally: int = 0
var best_rally: int = 0
var phase: String = "serve" # serve, rally, point
var phase_t: float = 0.0
var server: int = 0
var last_hitter: int = -1
var shuttle: Vector2 = Vector2.ZERO
var shuttle_vel: Vector2 = Vector2.ZERO
var trail: Array = []
var player_x: float = 0.0
var player_target: float = 0.0
var player_jump_y: float = 0.0
var player_vy: float = 0.0
var ai_x: float = 0.0
var ai_jump_y: float = 0.0
var ai_vy: float = 0.0
var ai_error: float = 0.0
var ai_cooldown: float = 0.0
var swing_t: float = 0.0
var ai_swing_t: float = 0.0
var shot_name: String = ""
var shot_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var keys_held: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Badminton Shuttle Smash",
		"tagline": "Smash it, drop it, clear it — first to 11!",
		"howto": "Drag (or A/D) to move on your side of the court, and tap JUMP (or W) to leap for high shuttles. When the shuttle is close, choose your shot:\n\nSMASH — a fast downward rocket, best from a jump. DROP — a soft shot that tumbles just over the net. CLEAR — a high, deep shot to the back line. Buttons or keys 1 / 2 / 3.\n\nThe shuttle slows down in the air, so smashes lose pace and drops float. Land it on the opponent's floor to score; hit the net or land it out and you lose the point. First to 11, lead by 2 (capped at 15). The AI moves and reacts faster every level!",
		"seed": 11232, "sfx_base": 740.0,
		"music_notes": [440.0, 554.4, 659.3, 554.4, 493.9, 659.3],
		"palette": {"bg_top": Color("#12355c"), "bg_bottom": Color("#0d2745"), "accent": Color("#ff8a3d"), "accent2": Color("#7fe7dc"), "panel": Color("#102a47")},
		"over_demo": "The AI took the match — rematch with sneakier drops!",
	}

func floor_y() -> float:
	return H * 0.86

func net_x() -> float:
	return W * 0.5

func net_top() -> float:
	return floor_y() - 215.0 * S

func game_start() -> void:
	my_pts = 0
	ai_pts = 0
	rally = 0
	best_rally = 0
	server = 0
	player_x = W * 0.28
	player_target = player_x
	ai_x = W * 0.72
	player_jump_y = 0.0
	ai_jump_y = 0.0
	_start_serve()
	set_hint("Move with drag — SMASH, DROP or CLEAR!")

func _start_serve() -> void:
	phase = "serve"
	phase_t = 0.8
	rally = 0
	last_hitter = -1
	shuttle_vel = Vector2.ZERO
	trail.clear()
	if server == 0:
		shuttle = Vector2(player_x + 55.0 * S, floor_y() - 150.0 * S)
	else:
		shuttle = Vector2(ai_x - 55.0 * S, floor_y() - 150.0 * S)

func _launch_serve() -> void:
	phase = "rally"
	last_hitter = server
	var dir := 1.0 if server == 0 else -1.0
	shuttle_vel = Vector2(dir * (520.0 + level * 18.0) * S, -430.0 * S)
	play_sfx("pop", 1.15)

func _point(winner: int, text: String) -> void:
	if phase == "point":
		return
	phase = "point"
	phase_t = 1.1
	best_rally = maxi(best_rally, rally)
	msg = text
	msg_t = 1.1
	if winner == 0:
		my_pts += 1
		add_score(110 + rally * 12)
		play_sfx("coin")
		burst(shuttle, col("accent2"), 20, 300.0)
	else:
		ai_pts += 1
		play_sfx("hit", 0.8)
		add_shake(5.0)
	server = winner

func _match_over() -> bool:
	var hi := maxi(my_pts, ai_pts)
	return (hi >= 11 and absi(my_pts - ai_pts) >= 2) or hi >= 15

func _finish() -> void:
	if my_pts > ai_pts:
		add_score(500)
		finish_game(true, "Match won " + str(my_pts) + "-" + str(ai_pts) + "! Longest rally: " + str(best_rally) + " shots. Level " + str(level + 1) + " AI reads your drops faster.")
	else:
		finish_game(false, "Match lost " + str(my_pts) + "-" + str(ai_pts) + ". Longest rally: " + str(best_rally) + " shots. Mix smashes with soft drops to move the AI!")

func _racket_pos(is_player: bool) -> Vector2:
	if is_player:
		return Vector2(player_x + 58.0 * S, floor_y() - 175.0 * S + player_jump_y)
	return Vector2(ai_x - 58.0 * S, floor_y() - 175.0 * S + ai_jump_y)

func _player_shot(kind: String) -> void:
	if phase != "rally":
		return
	swing_t = 0.32
	var rp := _racket_pos(true)
	if shuttle.distance_to(rp) > 185.0 * S or shuttle.x > net_x() + 30.0 * S:
		floater(rp + Vector2(40, -70) * S, "TOO FAR", Color.WHITE)
		play_sfx("shoot", 1.5)
		return
	rally += 1
	last_hitter = 0
	add_score(15)
	shot_name = kind.to_upper() + "!"
	shot_t = 0.8
	var high_bonus := clampf((floor_y() - 260.0 * S - shuttle.y) / (220.0 * S), 0.0, 1.0)
	match kind:
		"smash":
			shuttle_vel = Vector2((880.0 + high_bonus * 320.0) * S, (120.0 + high_bonus * 330.0) * S)
			add_score(25)
			add_shake(4.0)
			play_sfx("shoot", 0.9)
		"drop":
			var tx := net_x() + rng.randf_range(70.0, 150.0) * S
			shuttle_vel = Vector2(clampf((tx - shuttle.x) * 1.55, 260.0 * S, 620.0 * S), -265.0 * S)
			play_sfx("pop", 1.35)
		_: # clear
			shuttle_vel = Vector2((640.0 + level * 8.0) * S, -640.0 * S)
			play_sfx("pop", 0.95)
	burst(shuttle, col("accent"), 9, 210.0)
	var err_max := maxf(16.0, 95.0 - level * 9.0) * S
	if kind == "smash":
		err_max *= 1.7
	ai_error = rng.randf_range(-err_max, err_max)

func _ai_shot() -> void:
	rally += 1
	last_hitter = 1
	ai_swing_t = 0.32
	ai_cooldown = 0.55
	var roll := rng.randf()
	var kind := "clear"
	if shuttle.y < net_top() - 40.0 * S and roll < 0.34 + level * 0.03:
		kind = "smash"
	elif shuttle.x < net_x() + W * 0.20 and roll < 0.62:
		kind = "drop"
	shot_name = "AI " + kind.to_upper()
	shot_t = 0.7
	match kind:
		"smash":
			shuttle_vel = Vector2(-(840.0 + level * 55.0) * S, 300.0 * S)
			play_sfx("shoot", 0.8)
		"drop":
			shuttle_vel = Vector2(-rng.randf_range(330.0, 470.0) * S, -250.0 * S)
			play_sfx("pop", 1.2)
		_:
			shuttle_vel = Vector2(-(620.0 + level * 38.0) * S, -620.0 * S)
			play_sfx("pop", 0.85)
	burst(shuttle, col("accent2"), 9, 210.0)

func _jump() -> void:
	if player_jump_y >= -2.0 * S:
		player_vy = -760.0 * S
		play_sfx("bounce", 1.1)

func game_update(delta: float) -> void:
	swing_t = maxf(0.0, swing_t - delta)
	ai_swing_t = maxf(0.0, ai_swing_t - delta)
	shot_t = maxf(0.0, shot_t - delta)
	msg_t = maxf(0.0, msg_t - delta)
	ai_cooldown = maxf(0.0, ai_cooldown - delta)
	if keys_held.get(KEY_A, false) or keys_held.get(KEY_LEFT, false):
		player_target -= 620.0 * S * delta
	if keys_held.get(KEY_D, false) or keys_held.get(KEY_RIGHT, false):
		player_target += 620.0 * S * delta
	player_x = lerpf(player_x, clampf(player_target, W * 0.07, net_x() - 55.0 * S), clampf(delta * 16.0, 0.0, 1.0))
	# jumps
	player_vy += 1900.0 * S * delta
	player_jump_y = minf(0.0, player_jump_y + player_vy * delta)
	if player_jump_y >= 0.0:
		player_vy = 0.0
	ai_vy += 1900.0 * S * delta
	ai_jump_y = minf(0.0, ai_jump_y + ai_vy * delta)
	if ai_jump_y >= 0.0:
		ai_vy = 0.0
	_update_ai(delta)
	if phase == "serve":
		phase_t -= delta
		var anchor := Vector2(player_x + 55.0 * S, floor_y() - 150.0 * S) if server == 0 else Vector2(ai_x - 55.0 * S, floor_y() - 150.0 * S)
		shuttle = anchor + Vector2(0, -absf(sin((0.8 - phase_t) * 6.0)) * 34.0 * S)
		if phase_t <= 0.0:
			_launch_serve()
		return
	if phase == "point":
		phase_t -= delta
		if phase_t <= 0.0:
			if _match_over():
				_finish()
			else:
				_start_serve()
		return
	# shuttle physics: gravity + strong air drag (the signature of badminton)
	shuttle_vel.y += 880.0 * S * delta
	var drag := exp(-1.15 * delta)
	shuttle_vel *= drag
	shuttle += shuttle_vel * delta
	trail.push_front(shuttle)
	if trail.size() > 13:
		trail.pop_back()
	# net collision
	if absf(shuttle.x - net_x()) < 12.0 * S and shuttle.y > net_top() and shuttle.y < floor_y():
		shuttle.x = net_x() + (12.0 * S if shuttle_vel.x < 0.0 else -12.0 * S)
		shuttle_vel.x = -shuttle_vel.x * 0.18
		shuttle_vel.y = maxf(shuttle_vel.y, 60.0 * S)
		play_sfx("bounce", 0.6)
		_point(1 - last_hitter, "Into the net!" if last_hitter == 0 else "AI nets it!")
		return
	# AI contact
	if shuttle_vel.x > 0.0 and shuttle.x > net_x() and ai_cooldown <= 0.0:
		if shuttle.distance_to(_racket_pos(false)) < (150.0 + level * 4.0) * S:
			_ai_shot()
			return
	# floor / out
	if shuttle.y >= floor_y() - 8.0 * S:
		shuttle.y = floor_y() - 8.0 * S
		var in_court := shuttle.x >= W * 0.055 and shuttle.x <= W * 0.945
		if not in_court:
			_point(1 - last_hitter, "Out! Too long" if last_hitter == 0 else "AI hits it out!")
		elif shuttle.x < net_x():
			_point(1, "Lands on your floor")
		else:
			_point(0, "Point! It drops in")
	elif shuttle.x < -30.0 * S or shuttle.x > W + 30.0 * S:
		_point(1 - last_hitter, "Out the back!" if last_hitter == 0 else "AI clears it out!")

func _update_ai(delta: float) -> void:
	var target := W * 0.72
	if phase == "rally" and shuttle_vel.x > 0.0:
		# predict landing with drag, roughly
		var t := clampf((floor_y() - shuttle.y) / maxf(shuttle_vel.y + 320.0 * S, 120.0 * S), 0.1, 1.6)
		target = shuttle.x + shuttle_vel.x * t * 0.72 + ai_error
		if shuttle.y < net_top() - 60.0 * S and absf(ai_x - shuttle.x) < 130.0 * S and ai_jump_y >= -2.0 * S and rng.randf() < delta * 2.2:
			ai_vy = -720.0 * S
	var speed := minf((380.0 + level * 55.0) * S, 820.0 * S)
	ai_x += clampf(clampf(target, net_x() + 55.0 * S, W * 0.93) - ai_x, -speed * delta, speed * delta)

func game_press(pos: Vector2) -> void:
	player_target = minf(pos.x, net_x() - 55.0 * S)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	player_target = minf(pos.x, net_x() - 55.0 * S)

func game_button(id: String) -> bool:
	match id:
		"smash", "drop", "clear":
			_player_shot(id)
			return true
		"jump":
			_jump()
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if not pressed:
		return
	match k:
		KEY_W, KEY_UP, KEY_SPACE:
			_jump()
		KEY_1, KEY_J:
			_player_shot("smash")
		KEY_2, KEY_K:
			_player_shot("drop")
		KEY_3, KEY_L:
			_player_shot("clear")

func setup_demo() -> void:
	score = 990
	my_pts = 6
	ai_pts = 5
	rally = 8
	best_rally = 11
	phase = "rally"
	last_hitter = 0
	player_x = W * 0.30
	player_target = player_x
	player_jump_y = -95.0 * S
	ai_x = W * 0.70
	shuttle = Vector2(W * 0.44, net_top() - 150.0 * S)
	shuttle_vel = Vector2(560.0 * S, 40.0 * S)
	ai_cooldown = 2.0
	shot_name = "SMASH!"
	shot_t = 1.2
	trail.clear()
	for i in 10:
		trail.append(shuttle + Vector2(-float(i) * 30.0, -float(i) * 12.0) * S)

func _draw_athlete(x: float, jump_y: float, shirt: Color, flip: float, swing: float) -> void:
	var base := floor_y() + jump_y
	var hip := Vector2(x, base - 105.0 * S)
	draw_circle(Vector2(x, floor_y() + 8.0 * S), 42.0 * S, Color(0, 0, 0, 0.25))
	# legs in a lunge
	draw_line(hip, Vector2(x + flip * 44.0 * S, base - 46.0 * S), Color("#f2c49b"), 16.0 * S)
	draw_line(Vector2(x + flip * 44.0 * S, base - 46.0 * S), Vector2(x + flip * 52.0 * S, base - 4.0 * S), Color("#f2c49b"), 14.0 * S)
	draw_line(hip, Vector2(x - flip * 40.0 * S, base - 40.0 * S), Color("#f2c49b"), 16.0 * S)
	draw_line(Vector2(x - flip * 40.0 * S, base - 40.0 * S), Vector2(x - flip * 58.0 * S, base - 4.0 * S), Color("#f2c49b"), 14.0 * S)
	draw_circle(Vector2(x + flip * 56.0 * S, base - 4.0 * S), 11.0 * S, Color.WHITE)
	draw_circle(Vector2(x - flip * 62.0 * S, base - 4.0 * S), 11.0 * S, Color.WHITE)
	rr(Rect2(x - 27.0 * S, base - 128.0 * S, 54.0 * S, 34.0 * S), Color("#263238"), 10.0 * S)
	rr(Rect2(x - 30.0 * S, base - 198.0 * S, 60.0 * S, 78.0 * S), shirt, 18.0 * S)
	rr(Rect2(x - 30.0 * S, base - 150.0 * S, 60.0 * S, 13.0 * S), Color.WHITE, 5.0 * S)
	draw_circle(Vector2(x, base - 228.0 * S), 24.0 * S, Color("#f2c49b"))
	draw_arc(Vector2(x, base - 234.0 * S), 24.0 * S, PI, TAU, 18, Color("#22262e"), 13.0 * S)
	# racket arm
	var ang := -1.15 if flip > 0.0 else PI + 1.15
	if swing > 0.0:
		ang += flip * (0.32 - swing) / 0.32 * 1.5
	var shoulder := Vector2(x + flip * 22.0 * S, base - 182.0 * S)
	var hand := shoulder + Vector2(cos(ang), sin(ang)) * 58.0 * S
	draw_line(shoulder, hand, Color("#f2c49b"), 15.0 * S)
	draw_line(Vector2(x - flip * 22.0 * S, base - 182.0 * S), Vector2(x - flip * 52.0 * S, base - 128.0 * S), Color("#f2c49b"), 14.0 * S)
	var rc := hand + Vector2(cos(ang), sin(ang)) * 52.0 * S
	draw_line(hand, rc, Color("#37474f"), 8.0 * S)
	draw_arc(rc, 40.0 * S, 0, TAU, 36, col("accent") if flip > 0.0 else col("accent2"), 7.0 * S)
	for i in 5:
		var off := (float(i) - 2.0) * 15.0 * S
		draw_line(rc + Vector2(off, -36.0 * S), rc + Vector2(off, 36.0 * S), Color(1, 1, 1, 0.6), 2.0 * S)
		draw_line(rc + Vector2(-36.0 * S, off), rc + Vector2(36.0 * S, off), Color(1, 1, 1, 0.6), 2.0 * S)

func _draw_shuttle(p: Vector2, vel: Vector2) -> void:
	var dir := vel.normalized() if vel.length() > 20.0 else Vector2(1, 0.3).normalized()
	var side := Vector2(-dir.y, dir.x)
	# feather skirt trailing behind the cork
	for i in 5:
		var spread := (float(i) - 2.0) * 0.30
		var tip := p - dir * 34.0 * S + side * spread * 30.0 * S
		draw_line(p - dir * 6.0 * S, tip, Color.WHITE, 5.0 * S)
		draw_circle(tip, 5.0 * S, Color(1, 1, 1, 0.9))
	draw_circle(p, 12.0 * S, Color("#f5f0e6"))
	draw_arc(p, 12.0 * S, 0, TAU, 20, col("accent"), 4.0 * S)
	draw_circle(p + dir * 4.0 * S - Vector2(0, 3) * S, 4.5 * S, Color.WHITE)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#12355c"))
	rr(Rect2(c + Vector2(-r * 1.0, r * 0.62), Vector2(r * 2.0, r * 0.22)), Color("#2e9e6b"), r * 0.06)
	draw_line(c + Vector2(-r * 0.95, r * 0.62), c + Vector2(r * 0.95, r * 0.62), Color.WHITE, r * 0.05)
	for i in 7:
		var nx := c.x + (float(i) - 3.0) * r * 0.07
		draw_line(Vector2(nx, c.y + r * 0.02), Vector2(nx, c.y + r * 0.62), Color(1, 1, 1, 0.6), r * 0.025)
	rr(Rect2(c + Vector2(-r * 0.24, -r * 0.04), Vector2(r * 0.48, r * 0.09)), Color.WHITE, r * 0.04)
	var rc := c + Vector2(-r * 0.55, -r * 0.30)
	draw_line(rc + Vector2(-r * 0.22, r * 0.36), rc + Vector2(-r * 0.44, r * 0.72), Color("#37474f"), r * 0.09)
	draw_arc(rc, r * 0.46, 0, TAU, 36, col("accent"), r * 0.09)
	for i in 5:
		var off := (float(i) - 2.0) * r * 0.17
		draw_line(rc + Vector2(off, -r * 0.42), rc + Vector2(off, r * 0.42), Color(1, 1, 1, 0.65), r * 0.03)
		draw_line(rc + Vector2(-r * 0.42, off), rc + Vector2(r * 0.42, off), Color(1, 1, 1, 0.65), r * 0.03)
	var sp := c + Vector2(r * 0.58, -r * 0.52)
	for i in 5:
		var spread := (float(i) - 2.0) * 0.32
		var tip := sp + Vector2(r * 0.42, spread * r * 0.55)
		draw_line(sp, tip, Color.WHITE, r * 0.07)
		draw_circle(tip, r * 0.06, Color.WHITE)
	draw_circle(sp, r * 0.17, Color("#f5f0e6"))
	draw_arc(sp, r * 0.17, 0, TAU, 22, col("accent"), r * 0.06)
	for i in 3:
		draw_line(c + Vector2(r * (0.02 + float(i) * 0.14), -r * (0.28 + float(i) * 0.12)), c + Vector2(r * (0.16 + float(i) * 0.14), -r * (0.28 + float(i) * 0.12)), Color(col("accent2"), 0.8), r * 0.05)

func game_draw() -> void:
	# hall: crowd tiers + banners
	for row in 2:
		var y := top_y() + (78.0 + row * 36.0) * S
		rr(Rect2(margin() * 0.5, y, W - margin(), 32.0 * S), Color(0, 0, 0, 0.22), 12.0 * S)
		var cr := RandomNumberGenerator.new()
		cr.seed = 400 + row
		for i in 60:
			var px := margin() * 0.7 + cr.randf() * (W - margin() * 1.4)
			draw_circle(Vector2(px, y + 16.0 * S + sin(time * 3.0 + float(i)) * 2.0 * S), 7.0 * S, Color([Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color("#b8f0d8")][i % 4], 0.5))
	# court floor
	rr(Rect2(0, floor_y(), W, H - floor_y()), Color("#2e9e6b"), 0)
	for i in 8:
		draw_rect(Rect2(W * float(i) / 8.0, floor_y(), W / 16.0, H - floor_y()), Color(1, 1, 1, 0.05))
	draw_line(Vector2(W * 0.055, floor_y()), Vector2(W * 0.945, floor_y()), Color.WHITE, 6.0 * S)
	for lx in [0.055, 0.20, 0.80, 0.945]:
		draw_line(Vector2(W * lx, floor_y()), Vector2(W * lx - 26.0 * S, H), Color(1, 1, 1, 0.75), 5.0 * S)
	text_center("YOU", Vector2(W * 0.26, floor_y() + 42.0 * S), 26.0 * S, Color(1, 1, 1, 0.85), 160.0 * S)
	text_center("AI", Vector2(W * 0.74, floor_y() + 42.0 * S), 26.0 * S, Color(1, 1, 1, 0.85), 160.0 * S)
	# net
	for i in 9:
		var ny := net_top() + float(i) * 24.0 * S
		draw_line(Vector2(net_x() - 26.0 * S, ny), Vector2(net_x() + 26.0 * S, ny), Color(1, 1, 1, 0.4), 2.5 * S)
	for i in 5:
		var nx := net_x() + (float(i) - 2.0) * 12.0 * S
		draw_line(Vector2(nx, net_top()), Vector2(nx, floor_y()), Color(1, 1, 1, 0.5), 2.5 * S)
	rr(Rect2(net_x() - 30.0 * S, net_top() - 8.0 * S, 60.0 * S, 13.0 * S), Color.WHITE, 5.0 * S)
	draw_line(Vector2(net_x() - 28.0 * S, net_top()), Vector2(net_x() - 28.0 * S, floor_y() + 10.0 * S), Color("#22262e"), 7.0 * S)
	draw_line(Vector2(net_x() + 28.0 * S, net_top()), Vector2(net_x() + 28.0 * S, floor_y() + 10.0 * S), Color("#22262e"), 7.0 * S)
	# trail + shuttle shadow + shuttle
	for i in trail.size():
		draw_circle(trail[i], (8.0 - float(i) * 0.5) * S, Color(Color.WHITE, 0.30 - float(i) * 0.02))
	draw_circle(Vector2(shuttle.x, floor_y() + 6.0 * S), 16.0 * S, Color(0, 0, 0, clampf(0.35 - (floor_y() - shuttle.y) / (1600.0 * S), 0.06, 0.35)))
	_draw_athlete(ai_x, ai_jump_y, Color("#7b2d8b"), -1.0, ai_swing_t)
	_draw_athlete(player_x, player_jump_y, col("accent"), 1.0, swing_t)
	_draw_shuttle(shuttle, shuttle_vel)
	# scoreboard
	var sb := Rect2(W * 0.5 - 250.0 * S, top_y() + 58.0 * S, 500.0 * S, 80.0 * S)
	rr(sb, Color("#0d2745"), 18.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("YOU  " + str(my_pts) + "  -  " + str(ai_pts) + "  AI  LV" + str(level), sb.get_center(), 40.0 * S, Color.WHITE, sb.size.x - 16.0 * S)
	if rally >= 4 and phase == "rally":
		chip(Rect2(W * 0.5 - 105.0 * S, sb.position.y + 90.0 * S, 210.0 * S, 42.0 * S), "RALLY x" + str(rally), 23.0)
	if shot_t > 0.0:
		text_center(shot_name, Vector2(W * 0.5, H * 0.34), 44.0 * S, col("accent2"), 460.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.44), 42.0 * S, col("accent2"), W - 160.0 * S)
	if phase == "serve":
		text_center("Your serve" if server == 0 else "AI serving...", Vector2(W * 0.5, H * 0.40), 32.0 * S, Color(1, 1, 1, 0.9), 420.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "FIRST TO 11")
		var bw := 168.0 * S
		var by := bottom_y() - 82.0 * S
		add_button("jump", Rect2(margin(), by, bw, 72.0 * S), "JUMP", Color(1, 1, 1, 0.22), Color.WHITE, 32.0)
		add_button("smash", Rect2(W - margin() - bw * 3.0 - 24.0 * S, by, bw, 72.0 * S), "SMASH", Color("#e63946"), Color.WHITE, 32.0)
		add_button("drop", Rect2(W - margin() - bw * 2.0 - 12.0 * S, by, bw, 72.0 * S), "DROP", col("accent2"), Color("#0d2b33"), 32.0)
		add_button("clear", Rect2(W - margin() - bw, by, bw, 72.0 * S), "CLEAR", col("accent"), Color.WHITE, 32.0)
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
