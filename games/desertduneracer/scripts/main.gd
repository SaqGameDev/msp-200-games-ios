extends "res://scripts/framework.gd"
# Desert Dune Racer — buggy over procedural dunes, flips, fuel, distance goal.

var pos := Vector2.ZERO # world px, y is offset from dune baseline
var vel := Vector2.ZERO
var angle: float = 0.0
var ang_vel: float = 0.0
var grounded: bool = true
var air_time: float = 0.0
var air_rot: float = 0.0
var flips: int = 0
var fuel: float = 100.0
var goal_m: int = 800
var cans: Array = [] # {x, taken}
var cam_y: float = 0.0
var dust_timer: float = 0.0
var touch_gas: bool = false
var touch_brake: bool = false
var key_gas: bool = false
var key_brake: bool = false
var finished: bool = false

func config() -> Dictionary:
	return {
		"title": "Desert Dune Racer",
		"tagline": "Launch off the dunes, flip for glory, don't run dry!",
		"howto": "Hold the right side (or GAS) to throttle, left side (or BRAKE) to brake.\n\nIn the air, GAS spins you into a backflip and BRAKE into a frontflip — full flips score big! Land on your wheels, grab fuel cans, and reach the finish arch before the tank runs dry. Land on your roof and it's over!",
		"seed": 5101, "sfx_base": 280.0,
		"music_notes": [220.0, 261.6, 329.6, 392.0, 329.6, 261.6],
		"palette": {"bg_top": Color("#2e6fb7"), "bg_bottom": Color("#f7c873"), "accent": Color("#ff7b1c"), "accent2": Color("#ffd60a"), "panel": Color("#7a4a21")},
	}

func _scaled(pts: Array, sc: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in pts:
		out.append(Vector2(v) * sc)
	return out

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(r * 0.55, -r * 0.62), r * 0.3, Color("#ffd60a"))
	var dune := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		dune.append(c + Vector2(lerpf(-1.05, 1.05, t) * r, (0.62 - sin(t * PI) * 0.34) * r))
	dune.append(c + Vector2(1.05, 1.05) * r)
	dune.append(c + Vector2(-1.05, 1.05) * r)
	draw_colored_polygon(dune, Color("#e8a54b"))
	_draw_buggy(c + Vector2(0, r * 0.02), r * 0.62, -0.18)

func amp() -> float:
	return (74.0 + minf(38.0, float(level) * 5.0)) * S

func ground_y(x: float) -> float:
	var a := amp()
	var k := 0.0042 + minf(0.0016, float(level) * 0.00018)
	return -sin(x * k) * a - sin(x * k * 2.37 + 1.7) * a * 0.42 - sin(x * k * 0.53 + 0.6) * a * 0.55

func slope_at(x: float) -> float:
	return (ground_y(x + 14.0 * S) - ground_y(x - 14.0 * S)) / (28.0 * S)

func goal_x() -> float:
	return float(goal_m) * 40.0 * S

func dist_m() -> int:
	return maxi(0, int(pos.x / (40.0 * S)))

func gas_held() -> bool:
	return touch_gas or key_gas or press_id == "gas"

func brake_held() -> bool:
	return touch_brake or key_brake or press_id == "brake"

func game_start() -> void:
	goal_m = 650 + level * 180
	pos = Vector2(0, ground_y(0) - 30.0 * S)
	vel = Vector2(240.0 * S, 0)
	angle = atan(slope_at(0))
	ang_vel = 0.0
	grounded = true
	air_time = 0.0
	air_rot = 0.0
	flips = 0
	fuel = 100.0
	cam_y = pos.y * 0.35
	finished = false
	touch_gas = false
	touch_brake = false
	key_gas = false
	key_brake = false
	cans.clear()
	var cx := 5200.0 * S
	while cx < goal_x() - 2000.0 * S:
		cans.append({"x": cx, "taken": false})
		cx += rng.randf_range(6200.0, 8600.0) * S / (1.0 + float(level) * 0.05)
	set_hint("Hold right side to throttle — flip in the air!")

func game_press(p: Vector2) -> void:
	if p.y < top_y() + 80.0 * S:
		return
	if p.x > W * 0.55:
		touch_gas = true
	elif p.x < W * 0.45:
		touch_brake = true

func game_drag(p: Vector2, _rel: Vector2) -> void:
	touch_gas = p.x > W * 0.55
	touch_brake = p.x < W * 0.45

func game_release(_p: Vector2) -> void:
	touch_gas = false
	touch_brake = false

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_RIGHT, KEY_D, KEY_UP, KEY_W, KEY_SPACE]:
		key_gas = pressed
	elif k in [KEY_LEFT, KEY_A, KEY_DOWN, KEY_S]:
		key_brake = pressed

func game_button(id: String) -> bool:
	return id in ["gas", "brake"]

func game_update(delta: float) -> void:
	if finished:
		return
	var gas := gas_held() and fuel > 0.0
	var brake := brake_held()
	fuel = maxf(0.0, fuel - delta * (1.55 + float(level) * 0.16 + (1.5 if gas else 0.0)))
	if grounded:
		var sl := slope_at(pos.x)
		var tangent := Vector2(1.0, sl).normalized()
		var speed := vel.dot(tangent)
		if gas:
			speed += 620.0 * S * delta
		if brake:
			speed -= 760.0 * S * delta
		speed -= 900.0 * S * tangent.y * delta # gravity along slope
		speed -= speed * 0.16 * delta # rolling drag
		speed = clampf(speed, -160.0 * S, (880.0 + float(level) * 26.0) * S)
		vel = tangent * speed
		pos += vel * delta
		var gy := ground_y(pos.x) - 30.0 * S
		if pos.y < gy - 7.0 * S and speed > 320.0 * S:
			grounded = false # launched off a crest
			air_time = 0.0
			air_rot = 0.0
			play_sfx("bounce", 0.9)
		else:
			pos.y = gy
			angle = lerpf(angle, atan(slope_at(pos.x)), 1.0 - exp(-16.0 * delta))
			ang_vel = 0.0
		dust_timer -= delta
		if gas and dust_timer <= 0.0 and speed > 200.0 * S:
			dust_timer = 0.09
			burst(_screen(pos) + Vector2(-52, 26) * S, Color(0.95, 0.8, 0.55, 0.8), 3, 110.0)
	else:
		air_time += delta
		vel.y += 1250.0 * S * delta
		vel.x -= vel.x * 0.05 * delta
		if gas:
			ang_vel -= 5.6 * delta # backflip
		elif brake:
			ang_vel += 5.6 * delta # frontflip
		else:
			ang_vel = lerpf(ang_vel, 0.0, 1.0 - exp(-1.6 * delta))
			angle = angle + angle_difference(angle, atan2(vel.y, maxf(vel.x, 60.0 * S))) * 0.55 * delta
		ang_vel = clampf(ang_vel, -4.6, 4.6)
		angle += ang_vel * delta
		air_rot += ang_vel * delta
		if absf(air_rot) >= TAU:
			air_rot -= signf(air_rot) * TAU
			flips += 1
			add_score(150)
			floater(_screen(pos) + Vector2(0, -90) * S, "FLIP! +150", col("accent2"))
			play_sfx("match", 1.15)
			burst(_screen(pos), col("accent2"), 16, 240.0)
		pos += vel * delta
		var gy2 := ground_y(pos.x) - 30.0 * S
		if pos.y >= gy2 and vel.y > -60.0 * S:
			var diff := absf(angle_difference(angle, atan(slope_at(pos.x))))
			if diff > 1.95:
				finished = true
				add_shake(16.0)
				play_sfx("explode")
				burst(_screen(pos), Color("#ff7b1c"), 30, 360.0)
				finish_game(false, "Roof landing at " + str(dist_m()) + " m after " + str(flips) + " flip(s)!")
				return
			grounded = true
			pos.y = gy2
			var tangent2 := Vector2(1.0, slope_at(pos.x)).normalized()
			var sp := maxf(vel.dot(tangent2), 120.0 * S)
			if air_time > 0.85 and diff < 0.42:
				add_score(60)
				sp += 90.0 * S
				floater(_screen(pos) + Vector2(0, -84) * S, "CLEAN LANDING +60", Color.WHITE)
				play_sfx("pop", 1.2)
			elif diff >= 0.95:
				sp *= 0.55
				add_shake(7.0)
				play_sfx("hit")
				floater(_screen(pos) + Vector2(0, -84) * S, "ROUGH!", Color("#ffb3a0"))
			else:
				play_sfx("bounce")
			vel = tangent2 * sp
			angle = atan(slope_at(pos.x))
			ang_vel = 0.0
			burst(_screen(pos) + Vector2(0, 30) * S, Color(0.95, 0.8, 0.55), 12, 180.0)
	pos.x = maxf(pos.x, -200.0 * S)
	cam_y = lerpf(cam_y, clampf(pos.y * 0.4, -95.0 * S, 95.0 * S), 1.0 - exp(-3.0 * delta))
	# fuel cans
	for cn in cans:
		if not cn["taken"] and absf(float(cn["x"]) - pos.x) < 72.0 * S and absf(ground_y(float(cn["x"])) - 64.0 * S - pos.y) < 105.0 * S:
			cn["taken"] = true
			fuel = minf(100.0, fuel + 30.0)
			add_score(40)
			floater(_screen(pos) + Vector2(0, -96) * S, "FUEL +30", col("accent2"))
			play_sfx("coin")
			burst(_screen(Vector2(float(cn["x"]), ground_y(float(cn["x"])) - 64.0 * S)), col("accent2"), 12, 200.0)
	add_score(0) # score kept via flips/cans; distance added on finish
	if pos.x >= goal_x():
		finished = true
		add_score(300 + int(fuel) * 4 + flips * 25)
		finish_game(true, "Finished " + str(goal_m) + " m with " + str(int(fuel)) + "% fuel and " + str(flips) + " flip(s)!", "Dune Champion!")
	elif fuel <= 0.0 and grounded and absf(vel.x) < 42.0 * S:
		finished = true
		finish_game(false, "Out of fuel at " + str(dist_m()) + " m of " + str(goal_m) + " m. Grab every can!")

func _screen(wp: Vector2) -> Vector2:
	return Vector2(W * 0.34 + (wp.x - pos.x), H * 0.70 + wp.y - cam_y)

func setup_demo() -> void:
	goal_m = 650 + level * 180
	pos = Vector2(goal_x() * 0.46, 0)
	pos.y = ground_y(pos.x) - 30.0 * S
	vel = Vector2(660.0 * S, 0)
	angle = atan(slope_at(pos.x))
	grounded = true
	fuel = 64.0
	flips = 2
	score = 840
	cam_y = clampf(pos.y * 0.4, -95.0 * S, 95.0 * S)
	cans.clear()
	for i in 3:
		cans.append({"x": pos.x + (520.0 + i * 1500.0) * S, "taken": false})

func _draw_buggy(c: Vector2, sc: float, rot: float) -> void:
	draw_set_transform(c, rot, Vector2.ONE)
	# wheels with spokes
	for wx in [-0.62, 0.62]:
		var wp := Vector2(wx, 0.42) * sc
		draw_circle(wp, sc * 0.34, Color("#22252a"))
		draw_circle(wp, sc * 0.19, Color("#cfd8dc"))
		for i in 3:
			var a := time * 6.0 + float(i) * TAU / 3.0
			draw_line(wp, wp + Vector2(cos(a), sin(a)) * sc * 0.17, Color("#607d8b"), sc * 0.06)
	# chassis + body
	draw_colored_polygon(_scaled([Vector2(-0.95, 0.28), Vector2(-0.72, -0.12), Vector2(0.25, -0.2), Vector2(0.98, 0.05), Vector2(0.9, 0.3), Vector2(-0.8, 0.36)], sc), Color("#ff7b1c"))
	draw_colored_polygon(_scaled([Vector2(-0.72, -0.12), Vector2(0.25, -0.2), Vector2(0.55, 0.02), Vector2(-0.5, 0.06)], sc), Color("#ffa04d"))
	# roll cage + driver
	draw_line(Vector2(-0.45, -0.14) * sc, Vector2(-0.28, -0.72) * sc, Color("#263238"), sc * 0.09)
	draw_line(Vector2(-0.28, -0.72) * sc, Vector2(0.34, -0.66) * sc, Color("#263238"), sc * 0.09)
	draw_line(Vector2(0.34, -0.66) * sc, Vector2(0.42, -0.16) * sc, Color("#263238"), sc * 0.09)
	draw_circle(Vector2(0.02, -0.48) * sc, sc * 0.21, Color("#ffd60a")) # helmet
	draw_arc(Vector2(0.05, -0.48) * sc, sc * 0.15, -0.9, 0.9, 12, Color("#16324a"), sc * 0.1)
	draw_line(Vector2(-0.02, -0.3) * sc, Vector2(0.34, -0.2) * sc, Color("#1565c0"), sc * 0.13)
	# exhaust + flag
	draw_line(Vector2(-0.95, 0.1) * sc, Vector2(-1.12, -0.05) * sc, Color("#90a4ae"), sc * 0.08)
	draw_line(Vector2(-0.8, -0.1) * sc, Vector2(-0.8, -0.85) * sc, Color("#263238"), sc * 0.05)
	draw_colored_polygon(_scaled([Vector2(-0.8, -0.85), Vector2(-0.38, -0.72), Vector2(-0.8, -0.58)], sc), Color("#e63946"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_draw() -> void:
	# sun + clouds
	draw_circle(Vector2(W * 0.84, H * 0.16), 52.0 * S, Color(1, 0.9, 0.45, 0.35))
	draw_circle(Vector2(W * 0.84, H * 0.16), 38.0 * S, Color("#ffe27a"))
	for i in 4:
		var cx := fmod(i * 430.0 * S - pos.x * 0.12 + time * 8.0 * S, W + 260.0 * S) - 130.0 * S
		var cy := (86.0 + i * 34.0) * S + top_y()
		draw_circle(Vector2(cx, cy), 30.0 * S, Color(1, 1, 1, 0.75))
		draw_circle(Vector2(cx + 36.0 * S, cy + 6.0 * S), 24.0 * S, Color(1, 1, 1, 0.75))
	# far dune layers (parallax)
	for layer in 2:
		var pts := PackedVector2Array()
		var par := 0.25 + layer * 0.22
		var base := H * (0.58 + layer * 0.09)
		for i in 33:
			var sx := W * float(i) / 32.0
			var wx := pos.x * par + sx
			pts.append(Vector2(sx, base + sin(wx * 0.003 + layer * 2.1) * 44.0 * S + sin(wx * 0.0077) * 16.0 * S))
		pts.append(Vector2(W, H))
		pts.append(Vector2(0, H))
		draw_colored_polygon(pts, Color("#eec27f") if layer == 0 else Color("#e3a857"))
	# main terrain
	var pts2 := PackedVector2Array()
	var step := 26.0 * S
	var sx := -step
	while sx <= W + step:
		var wx := pos.x + (sx - W * 0.34)
		pts2.append(Vector2(sx, H * 0.70 + ground_y(wx) - cam_y))
		sx += step
	var surf := pts2.duplicate()
	pts2.append(Vector2(W + step, H + 40.0 * S))
	pts2.append(Vector2(-step, H + 40.0 * S))
	draw_colored_polygon(pts2, Color("#d98e3b"))
	draw_polyline(surf, Color("#f4c06a"), 7.0 * S, true)
	# speckles, cacti, rocks (deterministic per segment)
	var seg := int(floor((pos.x - W * 0.34) / (340.0 * S)))
	for i in 9:
		var idx := seg + i
		var r := RandomNumberGenerator.new()
		r.seed = idx * 7919 + int(cfg.get("seed", 1))
		var wx := float(idx) * 340.0 * S + r.randf_range(30.0, 300.0) * S
		var sp := _screen(Vector2(wx, ground_y(wx)))
		if r.randf() < 0.42:
			# cactus
			var hgt := r.randf_range(46.0, 74.0) * S
			draw_line(sp, sp + Vector2(0, -hgt), Color("#2e7d4f"), 13.0 * S)
			draw_line(sp + Vector2(0, -hgt * 0.55), sp + Vector2(-20, -hgt * 0.55) * S, Color("#2e7d4f"), 9.0 * S)
			draw_line(sp + Vector2(-20.0 * S, -hgt * 0.55), sp + Vector2(-20.0 * S, -hgt * 0.85), Color("#2e7d4f"), 9.0 * S)
			draw_circle(sp + Vector2(0, -hgt), 7.0 * S, Color("#ff6b9d"))
		else:
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-24, 0) * S, sp + Vector2(-8, -20) * S, sp + Vector2(16, -14) * S, sp + Vector2(26, 0) * S]), Color("#9c6b4a"))
	# fuel cans
	for cn in cans:
		if cn["taken"]:
			continue
		var wx2 := float(cn["x"])
		var sp2 := _screen(Vector2(wx2, ground_y(wx2) - 64.0 * S + sin(time * 3.0 + wx2 * 0.01) * 6.0 * S))
		if sp2.x < -80.0 * S or sp2.x > W + 80.0 * S:
			continue
		draw_circle(sp2, 40.0 * S, Color(1, 0.85, 0.25, 0.28))
		rr(Rect2(sp2 - Vector2(20, 26) * S, Vector2(40, 52) * S), Color("#e63946"), 8.0 * S, Color.WHITE, 2)
		rr(Rect2(sp2 + Vector2(-20, -26) * S, Vector2(40, 13) * S), Color("#b71c1c"), 6.0 * S)
		text_center("F", sp2 + Vector2(0, 4) * S, 30.0 * S, Color.WHITE, 44.0 * S)
	# finish arch
	var fp := _screen(Vector2(goal_x(), ground_y(goal_x())))
	if fp.x > -160.0 * S and fp.x < W + 160.0 * S:
		for side in [-1.0, 1.0]:
			var px: float = fp.x + side * 66.0 * S
			draw_line(Vector2(px, fp.y), Vector2(px, fp.y - 190.0 * S), Color("#263238"), 10.0 * S)
			for j in 4:
				rr(Rect2(px - 15.0 * S, fp.y - 190.0 * S + j * 22.0 * S, 15.0 * S, 22.0 * S), Color.WHITE if j % 2 == 0 else Color("#263238"), 2.0 * S)
				rr(Rect2(px, fp.y - 190.0 * S + j * 22.0 * S, 15.0 * S, 22.0 * S), Color("#263238") if j % 2 == 0 else Color.WHITE, 2.0 * S)
		rr(Rect2(fp.x - 76.0 * S, fp.y - 226.0 * S, 152.0 * S, 40.0 * S), col("accent"), 12.0 * S, Color.WHITE, 2)
		text_center("FINISH", fp + Vector2(0, -206) * S, 27.0 * S, Color.WHITE, 150.0 * S)
	# buggy + shadow
	var bp := _screen(pos)
	var gy_s := H * 0.70 + ground_y(pos.x) - cam_y
	draw_circle(Vector2(bp.x, gy_s + 6.0 * S), 58.0 * S, Color(0, 0, 0, 0.18))
	if gas_held() and fuel > 0.0:
		var fl := (30.0 + 16.0 * sin(time * 36.0)) * S
		draw_colored_polygon(PackedVector2Array([bp + Vector2(-62, 2) * S, bp + Vector2(-62, 20) * S, bp + Vector2(-62 - fl, 11) * S]), Color(1, 0.55, 0.15, 0.9))
	_draw_buggy(bp, 62.0 * S, angle)
	# HUD
	hud("SCORE  " + str(score), str(dist_m()) + " / " + str(goal_m) + " m")
	# fuel bar + progress under HUD
	var fb := Rect2(margin(), top_y() + 66.0 * S, 232.0 * S, 24.0 * S)
	rr(fb, Color(0, 0, 0, 0.4), 12.0 * S, Color(1, 1, 1, 0.4), 1)
	var fc := Color("#2ee66b") if fuel > 30.0 else Color("#ff4757")
	rr(Rect2(fb.position + Vector2(3, 3) * S, Vector2(maxf(0.0, (fb.size.x - 6.0 * S) * fuel / 100.0), fb.size.y - 6.0 * S)), fc, 9.0 * S)
	text_center("FUEL " + str(int(fuel)) + "%", fb.get_center(), 19.0 * S, Color.WHITE, fb.size.x)
	var pb := Rect2(W / 2.0 - 150.0 * S, top_y() + 66.0 * S, 300.0 * S, 16.0 * S)
	rr(pb, Color(0, 0, 0, 0.35), 8.0 * S)
	rr(Rect2(pb.position, Vector2(pb.size.x * clampf(float(dist_m()) / float(goal_m), 0.0, 1.0), pb.size.y)), col("accent2"), 8.0 * S)
	if flips > 0:
		chip(Rect2(W - margin() - 196.0 * S, top_y() + 66.0 * S, 128.0 * S, 44.0 * S), "FLIPS " + str(flips), 23.0)
	# pedals
	add_button("brake", Rect2(margin(), bottom_y() - 108.0 * S, 178.0 * S, 96.0 * S), "◀ BRAKE", Color(0.75, 0.16, 0.2, 0.88), Color.WHITE, 29.0)
	add_button("gas", Rect2(W - margin() - 178.0 * S, bottom_y() - 108.0 * S, 178.0 * S, 96.0 * S), "GAS ▶", Color(0.1, 0.62, 0.3, 0.9), Color.WHITE, 32.0)
