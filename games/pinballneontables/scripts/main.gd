extends "res://scripts/framework.gd"
# Pinball Neon Tables — plunger launch, twin flippers, bumper missions, multiball!

var balls: Array = [] # {p:Vector2, v:Vector2, trail:Array} table-pixel coords
var balls_left: int = 3
var waiting_launch: bool = true
var charging: bool = false
var charge: float = 0.0
var charge_dir: float = 1.0
var left_held: bool = false
var right_held: bool = false
var left_angle: float = 30.0 # degrees, tip-down positive for left flipper
var right_angle: float = 150.0 # mirrored
var bumper_flash: Array = [0.0, 0.0, 0.0]
var sling_flash: Array = [0.0, 0.0]
var target_cool: Array = []
var mission: Array = [] # target indices in order
var mission_idx: int = 0
var multiball_done: bool = false
var multiball_at: int = 5000
var drain_flash: float = 0.0
var lane_lit: Array = [false, false, false]

func config() -> Dictionary:
	return {
		"title": "Pinball Neon Tables",
		"tagline": "Launch, flip and light up the neon table!",
		"howto": "Hold anywhere to charge the plunger, then release to launch the ball up the right lane. A full-power launch loops right around the top!\n\nTap the left or right half of the screen to flip that flipper (or use Z and / keys). Keep the ball alive, bounce it off the glowing bumpers for points, and hit the numbered targets in mission order — the next target pulses.\n\nFinish the mission to win the table. Reach the multiball score for a second ball. You have three balls per table; don't let them drain!",
		"seed": 10434, "sfx_base": 784.0,
		"music_notes": [784.0, 659.3, 587.3, 659.3, 880.0, 784.0],
		"palette": {"bg_top": Color("#12082e"), "bg_bottom": Color("#2a0a4a"), "accent": Color("#ff2e88"), "accent2": Color("#00e5ff"), "panel": Color("#1d0f3d")},
		"over_demo": "The last ball drained between the flippers.",
	}

func table_rect() -> Rect2:
	var y0 := top_y() + 148.0 * S
	var y1 := bottom_y() - 96.0 * S
	return Rect2(margin(), y0, W - 2.0 * margin(), y1 - y0)

func tp(nx: float, ny: float) -> Vector2:
	var t := table_rect()
	return Vector2(nx * t.size.x, ny * t.size.y)

func ball_radius() -> float:
	return 14.0 * S

func _segments() -> Array:
	# [a, b, radius] in table-pixel coords
	var segs: Array = []
	var arc_pts: Array = []
	for i in 13:
		var a := PI + float(i) / 12.0 * PI # left -> top -> right
		arc_pts.append(tp(0.50 + cos(a) * 0.47, 0.155 + sin(a) * 0.135))
	for i in arc_pts.size() - 1:
		segs.append([arc_pts[i], arc_pts[i + 1], 5.0 * S])
	segs.append([tp(0.03, 0.155), tp(0.03, 0.76), 5.0 * S]) # left wall
	segs.append([tp(0.97, 0.155), tp(0.97, 0.965), 5.0 * S]) # right wall
	segs.append([tp(0.875, 0.34), tp(0.875, 0.965), 5.0 * S]) # launch divider
	segs.append([tp(0.03, 0.76), tp(0.235, 0.895), 6.0 * S]) # left inlane guide
	segs.append([tp(0.875, 0.76), tp(0.665, 0.895), 6.0 * S]) # right inlane guide
	segs.append([tp(0.10, 0.60), tp(0.10, 0.72), 4.0 * S]) # left post
	segs.append([tp(0.80, 0.60), tp(0.80, 0.72), 4.0 * S]) # right post
	return segs

func _bumpers() -> Array:
	return [tp(0.28, 0.30), tp(0.58, 0.235), tp(0.43, 0.44)]

func _slings() -> Array:
	return [tp(0.17, 0.70), tp(0.73, 0.70)]

func _targets() -> Array:
	return [tp(0.10, 0.42), tp(0.80, 0.42), tp(0.16, 0.20), tp(0.74, 0.20), tp(0.45, 0.60)]

func _flippers() -> Array:
	# [pivot, tip, side] side -1 left, +1 right
	var llen := 86.0 * S
	var lp := tp(0.285, 0.905)
	var rp := tp(0.615, 0.905)
	var lt := lp + Vector2(cos(deg_to_rad(left_angle)), sin(deg_to_rad(left_angle))) * llen
	var rt := rp + Vector2(cos(deg_to_rad(right_angle)), sin(deg_to_rad(right_angle))) * llen
	return [[lp, lt, -1.0], [rp, rt, 1.0]]

func game_start() -> void:
	balls_left = 3
	multiball_done = false
	multiball_at = 4000 + level * 1000
	mission.clear()
	var mlen := mini(3 + level, 7)
	var start := (level - 1) % 5
	for i in mlen:
		mission.append((start + i * 2) % 5)
	mission_idx = 0
	target_cool = [0.0, 0.0, 0.0, 0.0, 0.0]
	lane_lit = [false, false, false]
	bumper_flash = [0.0, 0.0, 0.0]
	sling_flash = [0.0, 0.0]
	left_held = false
	right_held = false
	left_angle = 30.0
	right_angle = 150.0
	charge = 0.0
	charging = false
	drain_flash = 0.0
	_spawn_waiting_ball()
	set_hint("Hold to charge the plunger, release to launch!")

func _spawn_waiting_ball() -> void:
	balls = [{"p": tp(0.922, 0.925), "v": Vector2.ZERO, "trail": []}]
	waiting_launch = true
	charge = 0.0
	charging = false

func _launch(power: float) -> void:
	if balls.is_empty():
		return
	waiting_launch = false
	charging = false
	balls[0]["v"] = Vector2(0, -(1180.0 + 720.0 * power) * S)
	play_sfx("shoot", 0.9 + power * 0.4)
	set_hint("Tap left / right half to flip!")

func game_press(pos: Vector2) -> void:
	if waiting_launch:
		charging = true
		charge = 0.0
		charge_dir = 1.0
	elif pos.x < W * 0.5:
		left_held = true
	else:
		right_held = true

func game_release(pos: Vector2) -> void:
	if waiting_launch and charging:
		_launch(charge)
	elif pos.x < W * 0.5:
		left_held = false
	else:
		right_held = false

func game_key(k: int, pressed: bool) -> void:
	match k:
		KEY_Z, KEY_LEFT:
			left_held = pressed
		KEY_SLASH, KEY_RIGHT:
			right_held = pressed
		KEY_SPACE, KEY_DOWN:
			if waiting_launch:
				if pressed and not charging:
					charging = true
					charge = 0.0
					charge_dir = 1.0
				elif not pressed and charging:
					_launch(charge)

func game_update(delta: float) -> void:
	var d := minf(delta, 0.04)
	for i in 3:
		bumper_flash[i] = maxf(0.0, float(bumper_flash[i]) - d * 3.0)
	for i in 2:
		sling_flash[i] = maxf(0.0, float(sling_flash[i]) - d * 3.0)
	for i in target_cool.size():
		target_cool[i] = maxf(0.0, float(target_cool[i]) - d)
	drain_flash = maxf(0.0, drain_flash - d * 2.0)
	# flipper motion
	var flip_speed := 1150.0 * d
	left_angle = move_toward(left_angle, -32.0 if left_held else 30.0, flip_speed)
	right_angle = move_toward(right_angle, 212.0 if right_held else 150.0, flip_speed)
	if waiting_launch:
		if charging:
			charge += charge_dir * d * 1.5
			if charge >= 1.0:
				charge = 1.0
				charge_dir = -1.0
			elif charge <= 0.0:
				charge = 0.0
				charge_dir = 1.0
		if not balls.is_empty():
			balls[0]["p"] = tp(0.922, 0.925)
		return
	var gravity := (1120.0 + level * 30.0) * S
	var steps := 4
	var sd := d / float(steps)
	for s in steps:
		for ball in balls:
			var v: Vector2 = ball["v"]
			v.y += gravity * sd
			if v.length() > 1650.0 * S:
				v = v.normalized() * 1650.0 * S
			ball["v"] = v
			ball["p"] = Vector2(ball["p"]) + v * sd
			_collide(ball)
	# trails + drains + lane sensors
	var t := table_rect()
	var survivors: Array = []
	for ball in balls:
		var p: Vector2 = ball["p"]
		var trail: Array = ball["trail"]
		trail.append(p)
		if trail.size() > 12:
			trail.remove_at(0)
		ball["trail"] = trail
		# rollover lanes near the top
		for i in 3:
			var lane_p := tp(0.25 + i * 0.20, 0.115)
			if p.distance_to(lane_p) < 34.0 * S and not bool(lane_lit[i]):
				lane_lit[i] = true
				add_score(150)
				play_sfx("coin", 1.1 + i * 0.12)
				floater(t.position + lane_p + Vector2(0, -34.0 * S), "+150", col("accent2"))
				if lane_lit[0] and lane_lit[1] and lane_lit[2]:
					add_score(750)
					lane_lit = [false, false, false]
					floater(t.position + tp(0.45, 0.16), "LANES +750!", col("accent2"))
					play_sfx("match", 1.2)
		# ball fell back into the launch lane and settled: relaunch
		if balls.size() == 1 and p.x > tp(0.885, 0).x and p.y > tp(0, 0.88).y and Vector2(ball["v"]).length() < 260.0 * S:
			_spawn_waiting_ball()
			set_hint("Too soft! Hold longer for a full launch.")
			return
		if p.y > t.size.y + 30.0 * S or p.x < -60.0 * S or p.x > t.size.x + 60.0 * S:
			_on_drain(ball)
			if state != State.PLAY:
				return
		else:
			survivors.append(ball)
	balls = survivors
	if balls.is_empty() and state == State.PLAY and not waiting_launch:
		balls_left -= 1
		if balls_left > 0:
			_spawn_waiting_ball()
			set_hint(str(balls_left) + " ball(s) left — launch again!")
		else:
			finish_game(false, "All three balls drained with the mission at " + str(mission_idx) + "/" + str(mission.size()) + " targets. Nudge those flippers earlier!")
	# multiball threshold
	if not multiball_done and score >= multiball_at and not balls.is_empty():
		multiball_done = true
		balls.append({"p": tp(0.922, 0.80), "v": Vector2(0, -1500.0 * S), "trail": []})
		floater(t.position + tp(0.45, 0.35), "MULTIBALL!", col("accent"))
		play_sfx("match", 1.35)
		burst(t.position + tp(0.45, 0.30), col("accent"), 30, 380.0)

func _on_drain(_ball: Dictionary) -> void:
	drain_flash = 1.0
	play_sfx("lose", 1.35)
	add_shake(6.0)
	if balls.size() > 1:
		floater(table_rect().position + tp(0.45, 0.88), "Ball drained!", Color("#ff8a8a"))

func _collide(ball: Dictionary) -> void:
	var p: Vector2 = ball["p"]
	var v: Vector2 = ball["v"]
	var r := ball_radius()
	# walls
	for seg in _segments():
		var res := _bounce_segment(p, v, Vector2(seg[0]), Vector2(seg[1]), r + float(seg[2]), 0.52)
		p = res[0]
		v = res[1]
	# flippers (with kick while flipping up)
	var flips := _flippers()
	for i in 2:
		var pivot: Vector2 = flips[i][0]
		var tip: Vector2 = flips[i][1]
		var side: float = float(flips[i][2])
		var held := left_held if i == 0 else right_held
		var closest := Geometry2D.get_closest_point_to_segment(p, pivot, tip)
		var diff := p - closest
		var dist := diff.length()
		if dist < r + 11.0 * S and dist > 0.001:
			var normal := diff / dist
			p = closest + normal * (r + 11.0 * S)
			var vn := v.dot(normal)
			if vn < 0.0:
				v -= normal * vn * 1.35
			if held and normal.y < 0.25:
				var frac := clampf(pivot.distance_to(closest) / maxf(pivot.distance_to(tip), 1.0), 0.0, 1.0)
				v.y = minf(v.y, -(620.0 + frac * 520.0) * S)
				v.x += -side * (140.0 + frac * 300.0) * S
				play_sfx("bounce", 1.25)
	# bumpers
	var bumps := _bumpers()
	for i in bumps.size():
		var c: Vector2 = bumps[i]
		var br := 40.0 * S
		var diff2 := p - c
		if diff2.length() < r + br and diff2.length() > 0.001:
			var normal2 := diff2.normalized()
			p = c + normal2 * (r + br)
			v = normal2 * maxf(v.length() * 0.9, 640.0 * S)
			if float(bumper_flash[i]) <= 0.0:
				bumper_flash[i] = 1.0
				add_score(100)
				play_sfx("pop", 1.15 + i * 0.12)
				burst(table_rect().position + c, col("accent2"), 12, 260.0)
				floater(table_rect().position + c + Vector2(0, -52.0 * S), "+100", col("accent2"))
	# slingshots
	var slings := _slings()
	for i in slings.size():
		var c2: Vector2 = slings[i]
		var diff3 := p - c2
		if diff3.length() < r + 27.0 * S and diff3.length() > 0.001:
			var normal3 := diff3.normalized()
			p = c2 + normal3 * (r + 27.0 * S)
			v = normal3 * maxf(v.length() * 0.85, 560.0 * S)
			if float(sling_flash[i]) <= 0.0:
				sling_flash[i] = 1.0
				add_score(50)
				play_sfx("bounce", 1.4)
	# targets
	var targets := _targets()
	for i in targets.size():
		if p.distance_to(Vector2(targets[i])) < r + 21.0 * S and float(target_cool[i]) <= 0.0:
			target_cool[i] = 0.8
			_hit_target(i, Vector2(targets[i]))
			var away := (p - Vector2(targets[i])).normalized()
			if away == Vector2.ZERO:
				away = Vector2(0, -1)
			v = away * maxf(v.length() * 0.8, 480.0 * S)
			p = Vector2(targets[i]) + away * (r + 22.0 * S)
	ball["p"] = p
	ball["v"] = v

func _bounce_segment(p: Vector2, v: Vector2, a: Vector2, b: Vector2, min_dist: float, restitution: float) -> Array:
	var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
	var diff := p - closest
	var dist := diff.length()
	if dist < min_dist and dist > 0.001:
		var normal := diff / dist
		p = closest + normal * min_dist
		var vn := v.dot(normal)
		if vn < 0.0:
			v -= normal * vn * (1.0 + restitution)
	return [p, v]

func _hit_target(i: int, pos: Vector2) -> void:
	var screen_p := table_rect().position + pos
	if mission_idx < mission.size() and int(mission[mission_idx]) == i:
		mission_idx += 1
		add_score(400)
		play_sfx("match", 1.0 + mission_idx * 0.1)
		burst(screen_p, col("accent"), 22, 340.0)
		floater(screen_p + Vector2(0, -46.0 * S), "TARGET " + str(mission_idx) + "/" + str(mission.size()) + " +400", col("accent"))
		if mission_idx >= mission.size():
			var bonus := 600 + balls_left * 250
			add_score(bonus)
			finish_game(true, "Mission complete — every target lit in order! Bonus +" + str(bonus) + " with " + str(balls_left) + " ball(s) to spare.")
	else:
		add_score(75)
		play_sfx("hit", 1.1)
		floater(screen_p + Vector2(0, -46.0 * S), "+75", Color(1, 1, 1, 0.85))

func setup_demo() -> void:
	score = 2850
	balls_left = 3
	mission_idx = 2
	waiting_launch = false
	balls = [{"p": tp(0.45, 0.55), "v": Vector2(250.0, -240.0) * S, "trail": [tp(0.40, 0.58), tp(0.43, 0.565)]}]
	bumper_flash = [0.7, 0.0, 0.3]
	lane_lit = [true, false, true]
	left_held = true
	left_angle = -18.0

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL " + str(level))
	chip(Rect2(margin(), top_y() + 70.0 * S, 300.0 * S, 52.0 * S), "BALLS  " + "●".repeat(maxi(balls_left, 0)), 26.0)
	chip(Rect2(W - margin() - 330.0 * S, top_y() + 70.0 * S, 330.0 * S, 52.0 * S),
		"MISSION  " + str(mission_idx) + "/" + str(mission.size()), 26.0)
	var t := table_rect()
	# cabinet + playfield
	rr(t.grow(12.0 * S), Color("#0a0518"), 34.0 * S, col("accent"), 3)
	rr(t, Color("#1a0b38"), 28.0 * S)
	# neon grid dots
	for gy in 9:
		for gx in 6:
			draw_circle(t.position + tp(0.10 + gx * 0.16, 0.10 + gy * 0.105), 2.5 * S, Color(0.0, 0.9, 1.0, 0.16))
	# centre emblem art
	draw_arc(t.position + tp(0.45, 0.52), 92.0 * S, 0, TAU, 40, Color(col("accent"), 0.35), 4.0 * S)
	draw_arc(t.position + tp(0.45, 0.52), 66.0 * S, time * 0.7, time * 0.7 + PI * 1.4, 32, Color(col("accent2"), 0.45), 4.0 * S)
	text_center("NEON", t.position + tp(0.45, 0.50), 40.0 * S, Color(col("accent"), 0.55), 220.0 * S)
	text_center("PINBALL", t.position + tp(0.45, 0.545), 30.0 * S, Color(col("accent2"), 0.55), 220.0 * S)
	# rollover lanes
	for i in 3:
		var lp := t.position + tp(0.25 + i * 0.20, 0.115)
		var lit := bool(lane_lit[i])
		draw_circle(lp, 17.0 * S, Color("#ffd60a") if lit else Color(1, 1, 1, 0.14))
		draw_arc(lp, 17.0 * S, 0, TAU, 24, Color("#ffd60a") if lit else Color(1, 1, 1, 0.4), 2.5 * S)
		text_center("ABC"[i], lp, 22.0 * S, Color("#4a3421") if lit else Color(1, 1, 1, 0.6), 40.0 * S)
	# walls
	for seg in _segments():
		draw_line(t.position + Vector2(seg[0]), t.position + Vector2(seg[1]), Color(col("accent2"), 0.30), (float(seg[2]) * 2.0 + 7.0 * S))
		draw_line(t.position + Vector2(seg[0]), t.position + Vector2(seg[1]), col("accent2"), float(seg[2]) * 2.0)
	# launch lane shading + plunger
	rr(Rect2(t.position + tp(0.885, 0.34), Vector2(t.size.x * 0.075, t.size.y * 0.625)), Color(1, 0.18, 0.53, 0.10), 12.0 * S)
	var plunger_y := tp(0, 0.925).y + 22.0 * S + charge * 26.0 * S
	draw_line(t.position + Vector2(tp(0.922, 0).x, plunger_y), t.position + Vector2(tp(0.922, 0).x, t.size.y - 6.0 * S), Color("#c9d4e8"), 6.0 * S)
	for i in 4:
		var sy := plunger_y + 10.0 * S + i * 11.0 * S
		draw_line(t.position + Vector2(tp(0.922, 0).x - 13.0 * S, sy), t.position + Vector2(tp(0.922, 0).x + 13.0 * S, sy + 6.0 * S), Color("#8d93a3"), 4.0 * S)
	# charge meter
	if waiting_launch:
		var meter := Rect2(t.position + tp(0.895, 0.55), Vector2(38.0 * S, t.size.y * 0.30))
		rr(meter, Color(0, 0, 0, 0.5), 12.0 * S, Color(1, 1, 1, 0.35), 1)
		var fh := meter.size.y * charge
		rr(Rect2(meter.position + Vector2(4.0 * S, meter.size.y - fh + 4.0 * S), Vector2(meter.size.x - 8.0 * S, maxf(fh - 8.0 * S, 0.0))),
			Color("#2ee66b") if charge < 0.75 else Color("#ff4757"), 9.0 * S)
		text_center("POWER", meter.get_center() + Vector2(0, -meter.size.y * 0.5 - 22.0 * S), 20.0 * S, Color.WHITE, 110.0 * S)
	# targets (numbered in mission order)
	var targets := _targets()
	for i in targets.size():
		var c := t.position + Vector2(targets[i])
		var order := -1
		for j in range(mission_idx, mission.size()):
			if int(mission[j]) == i:
				order = j - mission_idx + 1
				break
		var is_next := mission_idx < mission.size() and int(mission[mission_idx]) == i
		var pulse := 1.0 + (0.16 * sin(time * 6.0) if is_next else 0.0)
		var tc := col("accent") if is_next else Color("#5e4a8a")
		var diamond := PackedVector2Array([
			c + Vector2(0, -26) * S * pulse, c + Vector2(21, 0) * S * pulse,
			c + Vector2(0, 26) * S * pulse, c + Vector2(-21, 0) * S * pulse])
		draw_colored_polygon(diamond, tc)
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.WHITE, 2.5 * S)
		if order > 0:
			text_center(str(order), c, 26.0 * S, Color.WHITE, 50.0 * S)
		else:
			text_center("✓", c, 24.0 * S, Color(1, 1, 1, 0.8), 50.0 * S)
	# slingshots
	var slings := _slings()
	for i in slings.size():
		var c2 := t.position + Vector2(slings[i])
		var flash := float(sling_flash[i])
		draw_circle(c2, 27.0 * S, Color("#ffd60a") if flash > 0.0 else Color("#8a6d1e"))
		draw_arc(c2, 27.0 * S, 0, TAU, 26, Color.WHITE, 3.0 * S)
		text_center("▲", c2, 24.0 * S, Color("#4a3421"), 50.0 * S)
	# bumpers
	var bumps := _bumpers()
	var bumper_cols := [Color("#ff2e88"), Color("#00e5ff"), Color("#ffd60a")]
	for i in bumps.size():
		var c3 := t.position + Vector2(bumps[i])
		var flash2 := float(bumper_flash[i])
		draw_circle(c3, 46.0 * S + flash2 * 12.0 * S, Color(bumper_cols[i], 0.25 + flash2 * 0.4))
		draw_circle(c3, 40.0 * S, bumper_cols[i].lightened(flash2 * 0.5))
		draw_circle(c3, 28.0 * S, Color("#1a0b38"))
		draw_circle(c3, 15.0 * S, Color.WHITE if flash2 > 0.3 else bumper_cols[i])
		draw_arc(c3, 40.0 * S, 0, TAU, 32, Color.WHITE, 3.5 * S)
		text_center("100", c3 + Vector2(0, 56.0 * S), 20.0 * S, Color(1, 1, 1, 0.7), 80.0 * S)
	# flippers
	var flips := _flippers()
	for i in 2:
		var pivot := t.position + Vector2(flips[i][0])
		var tip := t.position + Vector2(flips[i][1])
		draw_line(pivot, tip, Color(0, 0, 0, 0.4), 27.0 * S)
		draw_line(pivot, tip, Color("#ffd60a"), 22.0 * S)
		draw_line(pivot, tip, Color("#ffe27a"), 10.0 * S)
		draw_circle(pivot, 14.0 * S, Color("#e6a817"))
		draw_circle(pivot, 6.0 * S, Color.WHITE)
		draw_circle(tip, 11.0 * S, Color("#ffd60a"))
	# drain glow
	if drain_flash > 0.0:
		rr(Rect2(t.position + tp(0.30, 0.94), Vector2(t.size.x * 0.30, t.size.y * 0.055)), Color(1, 0.2, 0.3, drain_flash * 0.5), 14.0 * S)
	# balls
	for ball in balls:
		var trail: Array = ball["trail"]
		for i in trail.size():
			draw_circle(t.position + Vector2(trail[i]), ball_radius() * 0.75 * float(i + 1) / float(trail.size()),
				Color(0.0, 0.9, 1.0, 0.10 + 0.16 * float(i) / float(maxi(trail.size(), 1))))
		var bp := t.position + Vector2(ball["p"])
		draw_circle(bp + Vector2(3, 4) * S, ball_radius(), Color(0, 0, 0, 0.4))
		draw_circle(bp, ball_radius(), Color("#e8eef2"))
		draw_arc(bp, ball_radius() * 0.68, time * 4.0, time * 4.0 + PI * 1.2, 16, Color("#8d93a3"), 3.5 * S)
		draw_circle(bp + Vector2(-5, -6) * S, 5.0 * S, Color.WHITE)
	# flipper zone hints
	if not waiting_launch:
		text_center("◀ FLIP", Vector2(W * 0.22, bottom_y() - 44.0 * S), 27.0 * S, Color(1, 1, 1, 0.65 if not left_held else 1.0), 200.0 * S)
		text_center("FLIP ▶", Vector2(W * 0.78, bottom_y() - 44.0 * S), 27.0 * S, Color(1, 1, 1, 0.65 if not right_held else 1.0), 200.0 * S)
	else:
		text_center("HOLD anywhere to charge — release to launch!", Vector2(W * 0.5, bottom_y() - 44.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#1a0b38"))
	rr(Rect2(c + Vector2(-0.82, -1.0) * r, Vector2(1.64, 2.0) * r), Color("#24104d"), r * 0.22, col("accent2"), 3)
	var bumps := [Vector2(-0.38, -0.55), Vector2(0.30, -0.72), Vector2(-0.02, -0.18)]
	var bcols := [Color("#ff2e88"), Color("#00e5ff"), Color("#ffd60a")]
	for i in 3:
		var bc: Vector2 = c + Vector2(bumps[i]) * r
		draw_circle(bc, r * 0.30, Color(bcols[i], 0.35))
		draw_circle(bc, r * 0.24, bcols[i])
		draw_circle(bc, r * 0.13, Color("#1a0b38"))
		draw_circle(bc, r * 0.07, Color.WHITE)
	# ball with trail
	for i in 4:
		draw_circle(c + Vector2(0.52 - i * 0.13, 0.18 + i * 0.10) * r, r * (0.13 - i * 0.022), Color(0.0, 0.9, 1.0, 0.75 - i * 0.16))
	draw_circle(c + Vector2(0.55, 0.14) * r, r * 0.15, Color("#e8eef2"))
	draw_circle(c + Vector2(0.50, 0.08) * r, r * 0.05, Color.WHITE)
	# flippers
	draw_line(c + Vector2(-0.55, 0.72) * r, c + Vector2(-0.08, 0.52) * r, Color("#ffd60a"), r * 0.13)
	draw_line(c + Vector2(0.55, 0.72) * r, c + Vector2(0.08, 0.52) * r, Color("#ffd60a"), r * 0.13)
	draw_circle(c + Vector2(-0.55, 0.72) * r, r * 0.09, Color("#e6a817"))
	draw_circle(c + Vector2(0.55, 0.72) * r, r * 0.09, Color("#e6a817"))
	# target diamond
	var dc := c + Vector2(-0.58, 0.05) * r
	draw_colored_polygon(PackedVector2Array([
		dc + Vector2(0, -0.20) * r, dc + Vector2(0.16, 0) * r, dc + Vector2(0, 0.20) * r, dc + Vector2(-0.16, 0) * r]), col("accent"))
	text_center("1", dc, r * 0.24, Color.WHITE, r * 0.4)
