extends "res://scripts/framework.gd"
# Balloon Archery Range — drag to aim, mind the wind, pop the fairground balloons.

var balloons: Array = [] # {p, r, color_idx, golden, vx, vy, phase, alive, respawn}
var arrows_left: int = 10
var pops: int = 0
var target_pops: int = 8
var wind: float = 0.0 # px/s^2 horizontal acceleration
var aiming: bool = false
var aim_angle: float = -0.45
var aim_power: float = 0.6
var arrow_active: bool = false
var arrow_pos := Vector2.ZERO
var arrow_vel := Vector2.ZERO
var arrow_trail: Array = []
var clouds: Array = []
var wheel_angle: float = 0.0
var shots_fired: int = 0
var end_timer: float = -1.0
var end_won: bool = false

func config() -> Dictionary:
	return {
		"title": "Balloon Archery Range",
		"tagline": "Aim true, ride the wind, pop every balloon!",
		"howto": "Drag anywhere to aim the bow — drag farther for more power — then release to loose your arrow. The dotted line previews the flight.\n\nWatch the wind flag: gusts push your arrow sideways and change after every shot. Golden balloons are worth 150!\n\nPop the target number of balloons before your arrows run out. Higher levels bring faster balloons and stronger wind. Arrow keys aim, Space shoots.",
		"seed": 2020, "sfx_base": 520.0,
		"music_notes": [392.0, 523.3, 659.3, 784.0, 659.3, 523.3],
		"palette": {"bg_top": Color("#3aa7e8"), "bg_bottom": Color("#bfeaff"), "accent": Color("#ff2e63"), "accent2": Color("#ffd60a"), "panel": Color("#1d5c8a")},
	}

func balloon_color(i: int) -> Color:
	return [Color("#ff2e63"), Color("#00b4d8"), Color("#2ee66b"), Color("#c77dff"), Color("#ff8a3d"), Color("#4361ee")][i % 6]

func bow_pos() -> Vector2:
	return Vector2(W * 0.13, H * 0.56)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_balloon(c + Vector2(r * 0.28, -r * 0.30), r * 0.52, Color("#ff2e63"), 0.0)
	_draw_balloon(c + Vector2(-r * 0.45, r * 0.05), r * 0.38, Color("#ffd60a"), 1.7)
	# Arrow streaking in
	var a := c + Vector2(-r * 0.95, r * 0.75)
	var b := c + Vector2(r * 0.05, -r * 0.05)
	draw_line(a, b, Color("#8d6e63"), r * 0.07)
	draw_colored_polygon(PackedVector2Array([b, b + Vector2(-r * 0.22, -r * 0.02), b + Vector2(-r * 0.05, r * 0.18)]), Color("#e9ecef"))
	draw_colored_polygon(PackedVector2Array([a, a + Vector2(r * 0.30, -r * 0.05), a + Vector2(r * 0.18, r * 0.22)]), Color("#ff8fab"))

func game_start() -> void:
	target_pops = 6 + level * 2
	arrows_left = target_pops + 5
	pops = 0
	shots_fired = 0
	aiming = false
	arrow_active = false
	arrow_trail.clear()
	end_timer = -1.0
	aim_angle = -0.45
	aim_power = 0.6
	balloons.clear()
	var count := 5 + mini(level, 4)
	for i in count:
		balloons.append(_make_balloon(true))
	clouds.clear()
	for i in 6:
		clouds.append({"p": Vector2(rng.randf() * W, rng.randf_range(0.12, 0.38) * H), "s": rng.randf_range(0.7, 1.5), "v": rng.randf_range(8.0, 22.0)})
	_roll_wind()
	set_hint("Drag to aim, release to shoot!")

func _roll_wind() -> void:
	var max_wind := 90.0 + level * 35.0
	wind = rng.randf_range(-max_wind, max_wind)
	if absf(wind) < 18.0:
		wind = 18.0 * (1.0 if wind >= 0.0 else -1.0)

func _make_balloon(anywhere: bool) -> Dictionary:
	var golden := rng.randf() < 0.12
	var r := rng.randf_range(30.0, 44.0) * S if golden else rng.randf_range(36.0, 58.0) * S
	var x := rng.randf_range(W * 0.42, W * 0.94)
	var y := rng.randf_range(H * 0.16, H * 0.78) if anywhere else H + r * 2.0
	var speed := (16.0 + level * 7.0) * (1.5 if golden else 1.0)
	return {
		"p": Vector2(x, y), "r": r, "color_idx": rng.randi_range(0, 5),
		"golden": golden, "vx": rng.randf_range(-1.0, 1.0) * speed * 0.7,
		"vy": -rng.randf_range(0.6, 1.3) * speed, "phase": rng.randf() * TAU,
		"alive": true, "respawn": 0.0,
	}

func game_press(pos: Vector2) -> void:
	if arrow_active or arrows_left <= 0 or end_timer >= 0.0:
		return
	aiming = true
	_update_aim(pos)

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if aiming:
		_update_aim(pos)

func _update_aim(pos: Vector2) -> void:
	var delta := pos - bow_pos()
	if delta.length() < 12.0 * S:
		return
	aim_angle = clampf(delta.angle(), -1.25, 0.55)
	aim_power = clampf(delta.length() / (430.0 * S), 0.12, 1.0)

func game_release(_pos: Vector2) -> void:
	if aiming:
		aiming = false
		_shoot()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_UP, KEY_W: aim_angle = clampf(aim_angle - 0.05, -1.25, 0.55)
		KEY_DOWN, KEY_S: aim_angle = clampf(aim_angle + 0.05, -1.25, 0.55)
		KEY_LEFT, KEY_A: aim_power = clampf(aim_power - 0.06, 0.12, 1.0)
		KEY_RIGHT, KEY_D: aim_power = clampf(aim_power + 0.06, 0.12, 1.0)
		KEY_SPACE, KEY_ENTER:
			if not arrow_active and arrows_left > 0 and end_timer < 0.0:
				_shoot()

func _shoot() -> void:
	if arrows_left <= 0:
		return
	arrows_left -= 1
	shots_fired += 1
	arrow_active = true
	arrow_pos = bow_pos() + Vector2(cos(aim_angle), sin(aim_angle)) * 46.0 * S
	var speed := lerpf(520.0, 1180.0, aim_power) * S
	arrow_vel = Vector2(cos(aim_angle), sin(aim_angle)) * speed
	arrow_trail.clear()
	play_sfx("shoot", 1.15)

func game_update(delta: float) -> void:
	wheel_angle += delta * 0.12
	for c in clouds:
		var p: Vector2 = c["p"]
		p.x += (float(c["v"]) + wind * 0.12) * delta
		if p.x > W + 160.0 * S:
			p.x = -160.0 * S
		elif p.x < -180.0 * S:
			p.x = W + 140.0 * S
		c["p"] = p
	for b in balloons:
		if not b["alive"]:
			b["respawn"] = float(b["respawn"]) - delta
			if float(b["respawn"]) <= 0.0 and end_timer < 0.0:
				var fresh := _make_balloon(false)
				for key in fresh.keys():
					b[key] = fresh[key]
			continue
		var p: Vector2 = b["p"]
		p.x += (float(b["vx"]) + sin(time * 1.6 + float(b["phase"])) * 22.0 * S + wind * 0.10) * delta
		p.y += float(b["vy"]) * S * delta
		if p.y < -float(b["r"]) * 2.2 or p.x < W * 0.30 or p.x > W + 90.0 * S:
			var fresh := _make_balloon(false)
			for key in fresh.keys():
				b[key] = fresh[key]
		else:
			b["p"] = p
	if arrow_active:
		arrow_vel.y += 880.0 * S * delta
		arrow_vel.x += wind * S * delta
		arrow_pos += arrow_vel * delta
		arrow_trail.append(arrow_pos)
		if arrow_trail.size() > 16:
			arrow_trail.pop_front()
		_check_arrow_hits()
		if arrow_active and (arrow_pos.x > W + 60.0 * S or arrow_pos.y > H * 0.92 or arrow_pos.x < -60.0 * S):
			arrow_active = false
			play_sfx("hit", 0.6)
			_after_shot()
	if end_timer >= 0.0:
		end_timer -= delta
		if end_timer < 0.0:
			if end_won:
				var bonus := arrows_left * 25
				add_score(bonus)
				finish_game(true, "Target smashed with " + str(arrows_left) + " arrows to spare! Arrow bonus +" + str(bonus) + ".")
			else:
				finish_game(false, "Out of arrows! You popped " + str(pops) + " of " + str(target_pops) + " balloons.")

func _check_arrow_hits() -> void:
	for b in balloons:
		if not b["alive"]:
			continue
		var p: Vector2 = b["p"]
		var r := float(b["r"])
		var d := Vector2((arrow_pos.x - p.x) / (r * 0.82), (arrow_pos.y - p.y) / r)
		if d.length() <= 1.0:
			b["alive"] = false
			b["respawn"] = rng.randf_range(0.7, 1.6)
			pops += 1
			var pts := 150 if b["golden"] else (80 if r < 44.0 * S else 50)
			add_score(pts)
			play_sfx("pop", 1.5 if b["golden"] else 1.2)
			if b["golden"]:
				play_sfx("coin", 1.3)
			burst(p, Color("#ffd60a") if b["golden"] else balloon_color(int(b["color_idx"])), 24, 320.0)
			floater(p + Vector2(0, -r), "+" + str(pts), Color("#ffd60a") if b["golden"] else Color.WHITE)
			arrow_active = false
			_after_shot()
			return

func _after_shot() -> void:
	if pops >= target_pops:
		end_won = true
		end_timer = 0.9
	elif arrows_left <= 0:
		end_won = false
		end_timer = 0.9
	else:
		_roll_wind()

func setup_demo() -> void:
	score = 640
	pops = maxi(1, target_pops - 3)
	arrows_left = 6
	wind = 85.0
	aiming = true
	aim_angle = -0.42
	aim_power = 0.72
	# Arrange a photogenic row of balloons.
	var spots := [Vector2(0.52, 0.34), Vector2(0.66, 0.54), Vector2(0.78, 0.36), Vector2(0.90, 0.52), Vector2(0.60, 0.72), Vector2(0.85, 0.72)]
	for i in mini(balloons.size(), spots.size()):
		balloons[i]["p"] = Vector2(spots[i].x * W, spots[i].y * H)
		balloons[i]["alive"] = true
	if balloons.size() > 2:
		balloons[2]["golden"] = true

func _draw_balloon(c: Vector2, r: float, color: Color, phase: float) -> void:
	var sway := sin(time * 2.0 + phase) * 0.05
	# String
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		pts.append(c + Vector2(sin(t * 5.0 + time * 3.0 + phase) * r * 0.14, r * 1.05 + t * r * 1.5))
	draw_polyline(pts, Color(0.2, 0.2, 0.3, 0.55), 2.5 * S)
	# Body (ellipse polygon, slight sway)
	var body := PackedVector2Array()
	for i in 28:
		var a := i * TAU / 28.0
		var p := Vector2(cos(a) * r * 0.82, sin(a) * r)
		p.x += sway * p.y
		body.append(c + p)
	draw_colored_polygon(body, color.darkened(0.18))
	var inner := PackedVector2Array()
	for i in 28:
		var a := i * TAU / 28.0
		var p := Vector2(cos(a) * r * 0.74, sin(a) * r * 0.92) + Vector2(-r * 0.05, -r * 0.06)
		p.x += sway * p.y
		inner.append(c + p)
	draw_colored_polygon(inner, color)
	draw_circle(c + Vector2(-r * 0.34, -r * 0.42), r * 0.20, Color(1, 1, 1, 0.55))
	draw_circle(c + Vector2(-r * 0.40, -r * 0.50), r * 0.09, Color(1, 1, 1, 0.85))
	# Knot
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.13, r * 0.96), c + Vector2(r * 0.13, r * 0.96), c + Vector2(0, r * 1.16)]), color.darkened(0.3))

func game_draw() -> void:
	_draw_fairground()
	# Balloons
	for b in balloons:
		if not b["alive"]:
			continue
		var p: Vector2 = b["p"]
		var r := float(b["r"])
		if b["golden"]:
			draw_circle(p, r * 1.35, Color(1.0, 0.84, 0.1, 0.25 + 0.10 * sin(time * 6.0)))
			_draw_balloon(p, r, Color("#ffd60a"), float(b["phase"]))
			text_center("★", p, r * 0.8, Color("#b8860b"), r * 1.6)
		else:
			_draw_balloon(p, r, balloon_color(int(b["color_idx"])), float(b["phase"]))
	# Trajectory preview
	if aiming and not arrow_active:
		var pos := bow_pos() + Vector2(cos(aim_angle), sin(aim_angle)) * 46.0 * S
		var vel := Vector2(cos(aim_angle), sin(aim_angle)) * lerpf(520.0, 1180.0, aim_power) * S
		for i in 26:
			var dt := 0.055
			vel.y += 880.0 * S * dt
			vel.x += wind * S * dt
			pos += vel * dt
			if pos.y > H * 0.92 or pos.x > W:
				break
			if i % 2 == 0:
				draw_circle(pos, (7.5 - float(i) * 0.16) * S, Color(0.10, 0.15, 0.35, 0.55 - float(i) * 0.015))
				draw_circle(pos, (5.0 - float(i) * 0.11) * S, Color(1, 1, 1, 0.92 - float(i) * 0.02))
	# Arrow in flight
	for i in arrow_trail.size():
		var a := float(i) / maxf(1.0, float(arrow_trail.size()))
		draw_circle(Vector2(arrow_trail[i]), 3.5 * S * a, Color(1, 1, 1, 0.4 * a))
	if arrow_active:
		_draw_arrow(arrow_pos, arrow_vel.angle())
	_draw_bow()
	hud("SCORE  " + str(score), "POPS  " + str(pops) + " / " + str(target_pops))
	# Arrows remaining (little arrow icons)
	var ax := W - margin() - 58.0 * S
	chip(Rect2(ax - 150.0 * S, top_y() + 68.0 * S, 208.0 * S, 50.0 * S), "ARROWS  " + str(arrows_left), 25.0)
	# Wind indicator
	var wc := Vector2(W / 2.0, top_y() + 96.0 * S)
	chip(Rect2(wc.x - 170.0 * S, wc.y - 26.0 * S, 340.0 * S, 52.0 * S), "", 25.0)
	var wdir := 1.0 if wind >= 0.0 else -1.0
	var strength := clampf(absf(wind) / 200.0, 0.15, 1.0)
	text_center("WIND", wc + Vector2(-96.0 * S, 0), 25.0 * S, Color.WHITE, 110.0 * S)
	for i in 3:
		var fx := wc.x - 28.0 * S + i * 44.0 * S
		var lit := strength * 3.0 > float(i)
		var seg_col := Color("#ffd60a") if lit else Color(1, 1, 1, 0.30)
		var tip := Vector2(fx + wdir * 15.0 * S, wc.y)
		draw_line(Vector2(fx - wdir * 13.0 * S, wc.y), tip, seg_col, 6.0 * S)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(wdir * 10.0 * S, 0), tip + Vector2(0, -9.0 * S), tip + Vector2(0, 9.0 * S)]), seg_col)
	chip(Rect2(margin(), top_y() + 68.0 * S, 150.0 * S, 50.0 * S), "LV " + str(level), 25.0)
	# Power meter while aiming
	if aiming:
		var meter := Rect2(bow_pos().x - 90.0 * S, bow_pos().y + 150.0 * S, 180.0 * S, 26.0 * S)
		rr(meter, Color(0, 0, 0, 0.4), 13.0 * S)
		rr(Rect2(meter.position + Vector2(3, 3) * S, Vector2((meter.size.x - 6.0 * S) * aim_power, meter.size.y - 6.0 * S)), col("accent").lerp(col("accent2"), aim_power), 10.0 * S)
		text_center("POWER", meter.get_center() + Vector2(0, -30.0 * S), 22.0 * S, Color.WHITE, 180.0 * S)

func _draw_arrow(pos: Vector2, ang: float) -> void:
	var dirv := Vector2(cos(ang), sin(ang))
	var side := Vector2(-dirv.y, dirv.x)
	var tail := pos - dirv * 78.0 * S
	draw_line(tail, pos, Color("#8d6e63"), 6.0 * S)
	draw_colored_polygon(PackedVector2Array([pos + dirv * 16.0 * S, pos + side * 8.0 * S, pos - side * 8.0 * S]), Color("#e9ecef"))
	draw_colored_polygon(PackedVector2Array([tail, tail + dirv * 20.0 * S + side * 13.0 * S, tail + dirv * 24.0 * S]), Color("#ff8fab"))
	draw_colored_polygon(PackedVector2Array([tail, tail + dirv * 20.0 * S - side * 13.0 * S, tail + dirv * 24.0 * S]), Color("#ff2e63"))

func _draw_bow() -> void:
	var bp := bow_pos()
	# Wooden stand
	draw_line(bp + Vector2(0, 30.0 * S), bp + Vector2(-34.0 * S, H * 0.92 - bp.y), Color("#7c4a21"), 13.0 * S)
	draw_line(bp + Vector2(0, 30.0 * S), bp + Vector2(34.0 * S, H * 0.92 - bp.y), Color("#96602c"), 13.0 * S)
	draw_circle(bp + Vector2(0, 34.0 * S), 15.0 * S, Color("#5d4037"))
	# Bow limbs (arc facing the aim direction)
	var pull := (10.0 + aim_power * 34.0) * S if aiming else 8.0 * S
	var fwd := Vector2(cos(aim_angle), sin(aim_angle))
	var side := Vector2(-fwd.y, fwd.x)
	var top_tip := bp + side * -118.0 * S + fwd * 26.0 * S
	var bot_tip := bp + side * 118.0 * S + fwd * 26.0 * S
	var limb := PackedVector2Array()
	for i in 21:
		var t := float(i) / 20.0
		var p := top_tip.lerp(bot_tip, t) + fwd * sin(t * PI) * 30.0 * S
		limb.append(p)
	draw_polyline(limb, Color("#7c4a21"), 13.0 * S)
	draw_polyline(limb, Color("#b08968"), 7.0 * S)
	var nock := bp - fwd * pull
	draw_line(top_tip, nock, Color(1, 1, 1, 0.9), 3.0 * S)
	draw_line(bot_tip, nock, Color(1, 1, 1, 0.9), 3.0 * S)
	draw_circle(bp + fwd * 30.0 * S, 11.0 * S, Color("#5d4037"))
	if not arrow_active and arrows_left > 0:
		_draw_arrow(bp + fwd * 52.0 * S, aim_angle)

func _draw_fairground() -> void:
	# Sun + clouds
	var sun := Vector2(W * 0.90, H * 0.14)
	draw_circle(sun, 74.0 * S, Color(1.0, 0.9, 0.4, 0.35))
	draw_circle(sun, 52.0 * S, Color("#ffd60a"))
	draw_circle(sun + Vector2(-14, -14) * S, 16.0 * S, Color(1, 1, 1, 0.5))
	for c in clouds:
		var p: Vector2 = c["p"]
		var s := float(c["s"]) * S
		for off in [Vector2(0, 0), Vector2(46, 8), Vector2(-48, 10), Vector2(8, -18)]:
			draw_circle(p + Vector2(off) * s, 34.0 * s, Color(1, 1, 1, 0.88))
	# Ferris wheel silhouette (right background)
	var hub := Vector2(W * 0.80, H * 0.52)
	var wr := H * 0.34
	draw_arc(hub, wr, 0, TAU, 48, Color(0.15, 0.25, 0.45, 0.35), 7.0 * S)
	for i in 8:
		var a := wheel_angle + i * TAU / 8.0
		var rim := hub + Vector2(cos(a), sin(a)) * wr
		draw_line(hub, rim, Color(0.15, 0.25, 0.45, 0.30), 4.0 * S)
		rr(Rect2(rim - Vector2(17, 12) * S, Vector2(34, 24) * S), Color(balloon_color(i), 0.55), 8.0 * S)
	draw_line(hub, hub + Vector2(-wr * 0.55, H * 0.40), Color(0.15, 0.25, 0.45, 0.35), 8.0 * S)
	draw_line(hub, hub + Vector2(wr * 0.55, H * 0.40), Color(0.15, 0.25, 0.45, 0.35), 8.0 * S)
	# Bunting across the top
	for strand in 2:
		var y0 := (26.0 + strand * 44.0) * S
		var prev := Vector2(-20.0, y0)
		for i in range(1, 25):
			var t := float(i) / 24.0
			var p := Vector2(lerpf(-20.0, W + 20.0, t), y0 + sin(t * PI * 3.0 + strand) * 16.0 * S + 22.0 * S * sin(t * PI))
			draw_line(prev, p, Color(0.2, 0.2, 0.35, 0.5), 2.5 * S)
			if i % 2 == 0:
				var mid := (prev + p) / 2.0
				draw_colored_polygon(PackedVector2Array([mid + Vector2(-13, 0) * S, mid + Vector2(13, 0) * S, mid + Vector2(0, 30) * S]), Color(balloon_color(i + strand * 3), 0.9))
			prev = p
	# Tents along the back
	for i in 4:
		var tx := W * (0.30 + i * 0.20)
		var base_y := H * 0.92
		var tw := 190.0 * S
		var th := 120.0 * S
		for stripe in 6:
			var x0 := tx - tw / 2.0 + stripe * tw / 6.0
			var peak := Vector2(tx, base_y - th)
			var quad := PackedVector2Array([Vector2(x0, base_y), Vector2(x0 + tw / 6.0, base_y), peak])
			draw_colored_polygon(quad, Color("#ff2e63", 0.75) if stripe % 2 == 0 else Color(1, 1, 1, 0.85))
		draw_line(Vector2(tx, base_y - th), Vector2(tx, base_y - th - 34.0 * S), Color("#5d4037"), 5.0 * S)
		var flutter := sin(time * 6.0 + i) * 6.0 * S
		var wdir := 1.0 if wind >= 0.0 else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(tx, base_y - th - 34.0 * S), Vector2(tx + wdir * 40.0 * S, base_y - th - 24.0 * S + flutter), Vector2(tx, base_y - th - 12.0 * S)]), Color("#ffd60a"))
	# Grass + fence
	draw_rect(Rect2(0, H * 0.92, W, H * 0.08), Color("#2e9e4f"))
	draw_rect(Rect2(0, H * 0.92, W, 8.0 * S), Color("#57cc6b"))
	for i in range(0, int(W / (64.0 * S)) + 1):
		var fx := i * 64.0 * S
		rr(Rect2(fx, H * 0.92 - 34.0 * S, 12.0 * S, 40.0 * S), Color("#b08968"), 4.0 * S)
	draw_rect(Rect2(0, H * 0.92 - 26.0 * S, W, 8.0 * S), Color("#96602c"))
