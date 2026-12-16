extends "res://scripts/framework.gd"
# Moto Stunt Hills — throttle + lean, backflips, landing judgement, coins.

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var angle: float = 0.0
var ang_vel: float = 0.0
var grounded: bool = true
var air_time: float = 0.0
var air_rot: float = 0.0
var flips: int = 0
var coins_got: int = 0
var coins: Array = [] # {x, y, taken}
var goal_m: int = 700
var elapsed: float = 0.0
var par_time: float = 55.0
var cam_y: float = 0.0
var stuck_timer: float = 0.0
var touch_lean: int = 0
var key_lean: int = 0
var touch_gas: bool = false
var key_gas: bool = false
var finished: bool = false
var last_landing: String = ""

func config() -> Dictionary:
	return {
		"title": "Moto Stunt Hills",
		"tagline": "Lean back, flip big, land it clean!",
		"howto": "Hold GAS to ride. Hold LEAN ◀ / ▶ to tilt the bike — on the ground it shifts your weight, in the air it rotates you.\n\nLaunch off hill crests and lean back for backflips. Landings are judged: CLEAN earns a boost, ROUGH slows you, and landing upside-down crashes. Grab coin arcs and reach the finish flags!",
		"seed": 5303, "sfx_base": 320.0,
		"music_notes": [246.9, 293.7, 369.9, 493.9, 369.9, 293.7],
		"palette": {"bg_top": Color("#3a7bd5"), "bg_bottom": Color("#a8e063"), "accent": Color("#ff5722"), "accent2": Color("#ffd60a"), "panel": Color("#1d4e2e")},
	}

func _scaled(pts: Array, sc: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in pts:
		out.append(Vector2(v) * sc)
	return out

func draw_emblem(c: Vector2, r: float) -> void:
	var hill := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		hill.append(c + Vector2(lerpf(-1.05, 1.05, t) * r, (0.74 - sin(t * PI) * 0.42) * r))
	hill.append(c + Vector2(1.05, 1.05) * r)
	hill.append(c + Vector2(-1.05, 1.05) * r)
	draw_colored_polygon(hill, Color("#3f9e4d"))
	draw_arc(c, r * 0.86, PI * 1.05, PI * 1.95, 28, Color(1, 1, 1, 0.55), r * 0.07)
	_draw_bike(c + Vector2(0, -r * 0.18), r * 0.6, -0.55)
	draw_circle(c + Vector2(r * 0.72, -r * 0.78), r * 0.16, col("accent2"))
	draw_circle(c + Vector2(r * 0.72, -r * 0.78), r * 0.1, Color("#ffe27a"))

func ground_y(x: float) -> float:
	var a := (92.0 + minf(36.0, float(level) * 5.0)) * S
	var k := 0.0036 + minf(0.0012, float(level) * 0.00015)
	return -sin(x * k) * a - sin(x * k * 2.9 + 2.2) * a * 0.38 - sin(x * k * 0.47 + 1.1) * a * 0.5

func slope_at(x: float) -> float:
	return (ground_y(x + 14.0 * S) - ground_y(x - 14.0 * S)) / (28.0 * S)

func goal_x() -> float:
	return float(goal_m) * 40.0 * S

func dist_m() -> int:
	return maxi(0, int(pos.x / (40.0 * S)))

func gas_held() -> bool:
	return touch_gas or key_gas or press_id == "gas"

func lean_held() -> int:
	if press_id == "lean_back":
		return -1
	if press_id == "lean_fwd":
		return 1
	return touch_lean if touch_lean != 0 else key_lean

func game_start() -> void:
	goal_m = 550 + level * 170
	par_time = 42.0 + float(goal_m) * 0.045
	elapsed = 0.0
	pos = Vector2(0, ground_y(0) - 34.0 * S)
	vel = Vector2(230.0 * S, 0)
	angle = atan(slope_at(0))
	ang_vel = 0.0
	grounded = true
	air_time = 0.0
	air_rot = 0.0
	flips = 0
	coins_got = 0
	stuck_timer = 0.0
	finished = false
	last_landing = ""
	touch_lean = 0
	key_lean = 0
	touch_gas = false
	key_gas = false
	cam_y = clampf(pos.y * 0.4, -100.0 * S, 100.0 * S)
	coins.clear()
	var cx := 3600.0 * S
	while cx < goal_x() - 1600.0 * S:
		# coin arc over a crest
		for i in 5:
			var t := float(i) / 4.0
			var wx := cx + (t - 0.5) * 520.0 * S
			coins.append({"x": wx, "y": ground_y(wx) - (120.0 + sin(t * PI) * 130.0) * S, "taken": false})
		cx += rng.randf_range(5200.0, 7600.0) * S
	set_hint("Hold GAS — lean back in the air to backflip!")

func game_press(p: Vector2) -> void:
	if p.y < top_y() + 80.0 * S:
		return
	if p.x > W * 0.62:
		touch_gas = true
	elif p.x < W * 0.24:
		touch_lean = -1
	elif p.x < W * 0.48:
		touch_lean = 1

func game_drag(p: Vector2, _rel: Vector2) -> void:
	game_press(p)

func game_release(_p: Vector2) -> void:
	touch_gas = false
	touch_lean = 0

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_RIGHT, KEY_D, KEY_UP, KEY_W, KEY_SPACE]:
		key_gas = pressed
	elif k in [KEY_LEFT, KEY_A]:
		key_lean = -1 if pressed else (0 if key_lean < 0 else key_lean)
	elif k == KEY_E:
		key_lean = 1 if pressed else (0 if key_lean > 0 else key_lean)
	elif k == KEY_Q:
		key_lean = -1 if pressed else (0 if key_lean < 0 else key_lean)

func game_button(id: String) -> bool:
	return id in ["gas", "lean_back", "lean_fwd"]

func game_update(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	var gas := gas_held()
	var lean := lean_held()
	if grounded:
		var tangent := Vector2(1.0, slope_at(pos.x)).normalized()
		var speed := vel.dot(tangent)
		if gas:
			speed += 660.0 * S * delta
		speed -= 940.0 * S * tangent.y * delta
		speed -= speed * 0.14 * delta
		# leaning forward on a climb helps, leaning back wheelies for launch
		speed += float(lean) * 60.0 * S * delta
		speed = clampf(speed, -140.0 * S, (860.0 + float(level) * 24.0) * S)
		vel = tangent * speed
		pos += vel * delta
		var gy := ground_y(pos.x) - 34.0 * S
		if pos.y < gy - 7.0 * S and speed > 300.0 * S:
			grounded = false
			air_time = 0.0
			air_rot = 0.0
			if lean < 0:
				ang_vel = -1.6
			play_sfx("bounce", 1.05)
		else:
			pos.y = gy
			var target := atan(slope_at(pos.x)) + float(lean) * 0.22
			angle = lerpf(angle, target, 1.0 - exp(-14.0 * delta))
			ang_vel = 0.0
		if absf(speed) < 36.0 * S and elapsed > 3.0:
			stuck_timer += delta
			if stuck_timer > 4.0:
				finished = true
				finish_game(false, "Stalled on the hill at " + str(dist_m()) + " m. Keep the throttle pinned!")
				return
		else:
			stuck_timer = 0.0
	else:
		air_time += delta
		vel.y += 1280.0 * S * delta
		if gas:
			vel.x += 90.0 * S * delta
		if lean != 0:
			ang_vel += float(lean) * 6.4 * delta
		else:
			ang_vel = lerpf(ang_vel, 0.0, 1.0 - exp(-1.4 * delta))
			angle += angle_difference(angle, atan2(vel.y, maxf(vel.x, 70.0 * S))) * 0.5 * delta
		ang_vel = clampf(ang_vel, -5.0, 5.0)
		angle += ang_vel * delta
		air_rot += ang_vel * delta
		if absf(air_rot) >= TAU:
			var back := air_rot < 0.0
			air_rot -= signf(air_rot) * TAU
			flips += 1
			add_score(200)
			floater(_screen(pos) + Vector2(0, -100) * S, ("BACKFLIP! +200" if back else "FRONTFLIP! +200"), col("accent2"))
			play_sfx("match", 1.2)
			burst(_screen(pos), col("accent2"), 18, 260.0)
		pos += vel * delta
		var gy2 := ground_y(pos.x) - 34.0 * S
		if pos.y >= gy2 and vel.y > -50.0 * S:
			var diff := absf(angle_difference(angle, atan(slope_at(pos.x))))
			if diff > 1.75:
				finished = true
				add_shake(16.0)
				play_sfx("explode")
				burst(_screen(pos), Color("#ff5722"), 30, 360.0)
				finish_game(false, "Crashed at " + str(dist_m()) + " m — land wheels-down, not helmet-down!")
				return
			grounded = true
			pos.y = gy2
			var tangent2 := Vector2(1.0, slope_at(pos.x)).normalized()
			var sp := maxf(vel.dot(tangent2), 130.0 * S)
			if diff < 0.34:
				last_landing = "CLEAN"
				var pts := 80 if air_time > 0.7 else 30
				add_score(pts)
				sp += 110.0 * S
				floater(_screen(pos) + Vector2(0, -92) * S, "CLEAN LANDING +" + str(pts), Color("#7dff8a"))
				play_sfx("pop", 1.25)
			elif diff < 0.85:
				last_landing = "OK"
				add_score(15)
				floater(_screen(pos) + Vector2(0, -92) * S, "LANDED +15", Color.WHITE)
				play_sfx("bounce")
			else:
				last_landing = "ROUGH"
				sp *= 0.45
				add_shake(8.0)
				floater(_screen(pos) + Vector2(0, -92) * S, "ROUGH LANDING!", Color("#ffb3a0"))
				play_sfx("hit")
			vel = tangent2 * sp
			angle = atan(slope_at(pos.x))
			ang_vel = 0.0
			burst(_screen(pos) + Vector2(0, 34) * S, Color(0.55, 0.42, 0.3), 12, 190.0)
	pos.x = maxf(pos.x, -200.0 * S)
	cam_y = lerpf(cam_y, clampf(pos.y * 0.42, -105.0 * S, 105.0 * S), 1.0 - exp(-3.0 * delta))
	for cn in coins:
		if not cn["taken"] and Vector2(float(cn["x"]), float(cn["y"])).distance_to(pos) < 78.0 * S:
			cn["taken"] = true
			coins_got += 1
			add_score(25)
			play_sfx("coin", 1.0 + float(coins_got % 5) * 0.06)
			burst(_screen(Vector2(float(cn["x"]), float(cn["y"]))), col("accent2"), 8, 160.0)
	if pos.x >= goal_x():
		finished = true
		var time_bonus := maxi(0, int(par_time - elapsed)) * 12
		add_score(300 + time_bonus)
		finish_game(true, "Finished in " + str(int(elapsed)) + "s with " + str(flips) + " flip(s) and " + str(coins_got) + " coins. Time bonus +" + str(time_bonus) + "!", "Stunt Champion!")

func _screen(wp: Vector2) -> Vector2:
	return Vector2(W * 0.34 + (wp.x - pos.x), H * 0.68 + wp.y - cam_y)

func setup_demo() -> void:
	goal_m = 550 + level * 170
	pos = Vector2(goal_x() * 0.44, 0)
	pos.y = ground_y(pos.x) - 34.0 * S
	vel = Vector2(620.0 * S, 0)
	angle = atan(slope_at(pos.x)) - 0.12
	grounded = true
	flips = 2
	coins_got = 11
	elapsed = 24.0
	last_landing = "CLEAN"
	score = 980
	cam_y = clampf(pos.y * 0.42, -105.0 * S, 105.0 * S)
	coins.clear()
	for i in 5:
		var t := float(i) / 4.0
		var wx := pos.x + 420.0 * S + (t - 0.5) * 520.0 * S
		coins.append({"x": wx, "y": ground_y(wx) - (120.0 + sin(t * PI) * 130.0) * S, "taken": false})

func _draw_bike(c: Vector2, sc: float, rot: float) -> void:
	draw_set_transform(c, rot, Vector2.ONE)
	# wheels
	for wx in [-0.72, 0.72]:
		var wp := Vector2(wx, 0.48) * sc
		draw_circle(wp, sc * 0.34, Color("#1c1f24"))
		draw_circle(wp, sc * 0.2, Color("#eceff1"))
		for i in 3:
			var a := time * 7.0 + float(i) * TAU / 3.0
			draw_line(wp, wp + Vector2(cos(a), sin(a)) * sc * 0.19, Color("#78909c"), sc * 0.055)
	# frame, tank, seat, fork
	draw_line(Vector2(-0.72, 0.48) * sc, Vector2(-0.18, -0.05) * sc, Color("#37474f"), sc * 0.11)
	draw_line(Vector2(-0.18, -0.05) * sc, Vector2(0.42, -0.28) * sc, Color("#ff5722"), sc * 0.16)
	draw_line(Vector2(0.42, -0.28) * sc, Vector2(0.72, 0.48) * sc, Color("#37474f"), sc * 0.1)
	draw_line(Vector2(-0.62, -0.28) * sc, Vector2(-0.05, -0.18) * sc, Color("#263238"), sc * 0.13)
	draw_colored_polygon(_scaled([Vector2(0.05, -0.32), Vector2(0.48, -0.34), Vector2(0.4, -0.08), Vector2(0.02, -0.08)], sc), Color("#ff8a50"))
	draw_line(Vector2(0.42, -0.28) * sc, Vector2(0.56, -0.52) * sc, Color("#263238"), sc * 0.08)
	# rider: legs, torso, arms, helmet
	draw_line(Vector2(-0.28, -0.52) * sc, Vector2(-0.05, -0.08) * sc, Color("#1565c0"), sc * 0.15)
	draw_line(Vector2(-0.05, -0.08) * sc, Vector2(0.08, 0.3) * sc, Color("#1565c0"), sc * 0.13)
	draw_line(Vector2(-0.3, -0.55) * sc, Vector2(0.02, -0.95) * sc, Color("#e63946"), sc * 0.19)
	draw_line(Vector2(0.0, -0.9) * sc, Vector2(0.54, -0.52) * sc, Color("#e63946"), sc * 0.12)
	draw_circle(Vector2(0.14, -1.08) * sc, sc * 0.24, Color("#ffd60a"))
	draw_arc(Vector2(0.18, -1.08) * sc, sc * 0.17, -0.85, 0.85, 12, Color("#16324a"), sc * 0.11)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_draw() -> void:
	# sun + clouds
	draw_circle(Vector2(W * 0.86, H * 0.15), 40.0 * S, Color("#fff3b0"))
	for i in 4:
		var cx := fmod(i * 460.0 * S - pos.x * 0.1 + time * 10.0 * S, W + 280.0 * S) - 140.0 * S
		var cy := (80.0 + i * 30.0) * S + top_y()
		draw_circle(Vector2(cx, cy), 28.0 * S, Color(1, 1, 1, 0.8))
		draw_circle(Vector2(cx + 34.0 * S, cy + 5.0 * S), 22.0 * S, Color(1, 1, 1, 0.8))
	# mountain layers
	for layer in 2:
		var pts := PackedVector2Array()
		var par := 0.18 + layer * 0.2
		var base := H * (0.56 + layer * 0.1)
		for i in 25:
			var sx := W * float(i) / 24.0
			var wx := pos.x * par + sx
			pts.append(Vector2(sx, base - absf(sin(wx * 0.0022 + layer * 1.7)) * (120.0 - layer * 36.0) * S))
		pts.append(Vector2(W, H))
		pts.append(Vector2(0, H))
		draw_colored_polygon(pts, Color("#7fb2d9") if layer == 0 else Color("#5d9e6e"))
	# main hill terrain: grass over dirt
	var step := 24.0 * S
	var surf := PackedVector2Array()
	var sx := -step
	while sx <= W + step:
		var wx := pos.x + (sx - W * 0.34)
		surf.append(Vector2(sx, H * 0.68 + ground_y(wx) - cam_y))
		sx += step
	var dirt := surf.duplicate()
	dirt.append(Vector2(W + step, H + 40.0 * S))
	dirt.append(Vector2(-step, H + 40.0 * S))
	draw_colored_polygon(dirt, Color("#7a5230"))
	var grass := PackedVector2Array()
	for p in surf:
		grass.append(p)
	for i in range(surf.size() - 1, -1, -1):
		grass.append(surf[i] + Vector2(0, 34.0 * S))
	draw_colored_polygon(grass, Color("#43a047"))
	draw_polyline(surf, Color("#66bb4a"), 8.0 * S, true)
	# pines + rocks
	var seg := int(floor((pos.x - W * 0.34) / (380.0 * S)))
	for i in 9:
		var idx := seg + i
		var r := RandomNumberGenerator.new()
		r.seed = idx * 104729 + 17
		var wx := float(idx) * 380.0 * S + r.randf_range(40.0, 330.0) * S
		var sp := _screen(Vector2(wx, ground_y(wx)))
		if r.randf() < 0.55:
			var th := r.randf_range(74.0, 112.0) * S
			draw_line(sp, sp + Vector2(0, -th * 0.3), Color("#5d4037"), 10.0 * S)
			for j in 3:
				var ww := (46.0 - j * 11.0) * S
				var yy := sp.y - th * (0.28 + j * 0.24)
				draw_colored_polygon(PackedVector2Array([Vector2(sp.x - ww, yy), Vector2(sp.x + ww, yy), Vector2(sp.x, yy - th * 0.34)]), Color("#1e6b3a"))
		else:
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-26, 0) * S, sp + Vector2(-6, -24) * S, sp + Vector2(20, -16) * S, sp + Vector2(28, 0) * S]), Color("#90a4ae"))
	# coins
	for cn in coins:
		if cn["taken"]:
			continue
		var cp := _screen(Vector2(float(cn["x"]), float(cn["y"])))
		if cp.x < -60.0 * S or cp.x > W + 60.0 * S:
			continue
		var squish := maxf(0.3, absf(sin(time * 5.0 + float(cn["x"]) * 0.01)))
		draw_circle(cp, 26.0 * S, Color(1, 0.85, 0.25, 0.3))
		draw_set_transform(cp, 0, Vector2(squish, 1.0))
		draw_circle(Vector2.ZERO, 20.0 * S, col("accent2"))
		draw_circle(Vector2.ZERO, 13.0 * S, Color("#ffe27a"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# finish flags
	var fp := _screen(Vector2(goal_x(), ground_y(goal_x())))
	if fp.x > -140.0 * S and fp.x < W + 140.0 * S:
		for side in [-1.0, 1.0]:
			var px: float = fp.x + side * 58.0 * S
			draw_line(Vector2(px, fp.y), Vector2(px, fp.y - 200.0 * S), Color("#37474f"), 9.0 * S)
			draw_colored_polygon(PackedVector2Array([Vector2(px, fp.y - 200.0 * S), Vector2(px - side * 54.0 * S, fp.y - 178.0 * S), Vector2(px, fp.y - 154.0 * S)]), col("accent"))
		rr(Rect2(fp.x - 72.0 * S, fp.y - 244.0 * S, 144.0 * S, 40.0 * S), Color("#263238"), 12.0 * S, Color.WHITE, 2)
		text_center("FINISH", fp + Vector2(0, -224) * S, 27.0 * S, Color.WHITE, 142.0 * S)
	# bike + shadow
	var bp := _screen(pos)
	var gy_s := H * 0.68 + ground_y(pos.x) - cam_y
	draw_circle(Vector2(bp.x, gy_s + 8.0 * S), 52.0 * S, Color(0, 0, 0, 0.18))
	_draw_bike(bp, 58.0 * S, angle)
	if not grounded:
		text_center("AIR " + str(snappedf(air_time, 0.1)) + "s", bp + Vector2(0, -118) * S, 24.0 * S, Color(1, 1, 1, 0.9), 200.0 * S)
	# HUD
	hud("SCORE  " + str(score), str(dist_m()) + " / " + str(goal_m) + " m")
	chip(Rect2(W - margin() - 216.0 * S, top_y(), 138.0 * S, 54.0 * S), "● " + str(coins_got), 27.0)
	var pb := Rect2(W / 2.0 - 150.0 * S, top_y() + 66.0 * S, 300.0 * S, 16.0 * S)
	rr(pb, Color(0, 0, 0, 0.35), 8.0 * S)
	rr(Rect2(pb.position, Vector2(pb.size.x * clampf(float(dist_m()) / float(goal_m), 0.0, 1.0), pb.size.y)), col("accent2"), 8.0 * S)
	chip(Rect2(margin(), top_y() + 66.0 * S, 190.0 * S, 44.0 * S), "FLIPS " + str(flips) + ("  " + last_landing if last_landing != "" else ""), 22.0)
	chip(Rect2(W - margin() - 190.0 * S, top_y() + 66.0 * S, 190.0 * S, 44.0 * S), "TIME " + str(int(elapsed)) + "s", 23.0)
	# controls: lean pair left, gas right
	add_button("lean_back", Rect2(margin(), bottom_y() - 108.0 * S, 158.0 * S, 96.0 * S), "◀ LEAN", Color(0.08, 0.35, 0.65, 0.88), Color.WHITE, 27.0)
	add_button("lean_fwd", Rect2(margin() + 174.0 * S, bottom_y() - 108.0 * S, 158.0 * S, 96.0 * S), "LEAN ▶", Color(0.08, 0.35, 0.65, 0.88), Color.WHITE, 27.0)
	add_button("gas", Rect2(W - margin() - 178.0 * S, bottom_y() - 108.0 * S, 178.0 * S, 96.0 * S), "GAS ▶▶", Color(0.1, 0.62, 0.3, 0.9), Color.WHITE, 31.0)
