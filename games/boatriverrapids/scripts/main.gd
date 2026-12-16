extends "res://scripts/framework.gd"
# Boat River Rapids — steer a raft downstream, rocks damage hull, slalom gates.

var raft_x: float = 0.0
var raft_vx: float = 0.0
var target_x: float = -1.0
var dist: float = 0.0 # px travelled downstream
var speed: float = 0.0
var hull: float = 100.0
var invuln: float = 0.0
var paddle_boost: float = 0.0
var paddle_cd: float = 0.0
var gates_hit: int = 0
var rocks: Array = [] # {d, x, r, hit}
var gates: Array = [] # {d, x, done}
var next_rock_d: float = 0.0
var next_gate_d: float = 0.0
var gate_side: int = 1
var goal_m: int = 900
var key_dir: int = 0
var finished: bool = false
var splash_timer: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Boat River Rapids",
		"tagline": "Ride the white water — mind the rocks!",
		"howto": "Drag left and right to steer your raft. The current pushes you downstream and sideways, so keep correcting!\n\nThread the slalom gates — they alternate sides — for bonus points. Rocks and banks damage your hull. Tap PADDLE for a speed burst. Reach the finish arch with hull to spare!",
		"seed": 5404, "sfx_base": 300.0,
		"music_notes": [261.6, 329.6, 392.0, 329.6, 440.0, 392.0],
		"palette": {"bg_top": Color("#0a4d68"), "bg_bottom": Color("#088f8f"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#083b4c")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 3:
		var wy := c.y + (0.55 + i * 0.24) * r
		var pts := PackedVector2Array()
		for j in 13:
			var t := float(j) / 12.0
			pts.append(Vector2(c.x + lerpf(-1.0, 1.0, t) * r, wy + sin(t * TAU * 2.0 + i) * r * 0.06))
		draw_polyline(pts, Color(1, 1, 1, 0.65), r * 0.07, true)
	_draw_raft(c + Vector2(0, -r * 0.12), r * 0.62, 0.12)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-0.95, 0.45) * r, c + Vector2(-0.72, 0.08) * r, c + Vector2(-0.48, 0.45) * r]), Color("#78909c"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0.55, 0.5) * r, c + Vector2(0.8, 0.14) * r, c + Vector2(1.0, 0.5) * r]), Color("#90a4ae"))

func river_center(d: float) -> float:
	return W / 2.0 + sin(d * 0.0016 + float(level)) * W * 0.13 + sin(d * 0.0041) * W * 0.045

func river_half() -> float:
	return maxf(W * 0.30, W * (0.375 - float(level) * 0.012))

func goal_d() -> float:
	return float(goal_m) * 36.0 * S

func dist_m() -> int:
	return maxi(0, int(dist / (36.0 * S)))

func raft_y() -> float:
	return H * 0.72

func _screen_y(d: float) -> float:
	return raft_y() - (d - dist)

func game_start() -> void:
	goal_m = 700 + level * 220
	dist = 0.0
	speed = 330.0 * S
	hull = 100.0
	invuln = 0.0
	paddle_boost = 0.0
	paddle_cd = 0.0
	gates_hit = 0
	gate_side = 1
	finished = false
	key_dir = 0
	raft_x = river_center(0.0)
	target_x = raft_x
	raft_vx = 0.0
	rocks.clear()
	gates.clear()
	next_rock_d = 900.0 * S
	next_gate_d = 1500.0 * S
	_spawn_ahead()
	set_hint("Drag to steer — thread the orange gates!")

func _spawn_ahead() -> void:
	while next_rock_d < dist + H * 1.6 and next_rock_d < goal_d() - 500.0 * S:
		var c := river_center(next_rock_d)
		var off := rng.randf_range(-0.78, 0.78) * river_half()
		rocks.append({"d": next_rock_d, "x": c + off, "r": rng.randf_range(30.0, 52.0) * S, "hit": false, "seed": rng.randi()})
		next_rock_d += rng.randf_range(430.0, 720.0) * S / (1.0 + float(level) * 0.09)
	while next_gate_d < dist + H * 1.6 and next_gate_d < goal_d() - 400.0 * S:
		var c2 := river_center(next_gate_d)
		gates.append({"d": next_gate_d, "x": c2 + float(gate_side) * river_half() * 0.52, "done": false})
		gate_side = -gate_side
		next_gate_d += maxf(620.0, 880.0 - float(level) * 36.0) * S

func game_press(p: Vector2) -> void:
	target_x = clampf(p.x, 50.0 * S, W - 50.0 * S)

func game_drag(p: Vector2, _rel: Vector2) -> void:
	target_x = clampf(p.x, 50.0 * S, W - 50.0 * S)

func game_release(_p: Vector2) -> void:
	pass

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_A]:
		key_dir = -1 if pressed else (0 if key_dir < 0 else key_dir)
		target_x = -1.0
	elif k in [KEY_RIGHT, KEY_D]:
		key_dir = 1 if pressed else (0 if key_dir > 0 else key_dir)
		target_x = -1.0
	elif pressed and k in [KEY_SPACE, KEY_UP, KEY_W]:
		_paddle()

func game_button(id: String) -> bool:
	if id == "paddle":
		_paddle()
		return true
	return false

func _paddle() -> void:
	if paddle_cd <= 0.0 and not finished:
		paddle_boost = 1.1
		paddle_cd = 2.6
		play_sfx("splash", 1.25)
		burst(Vector2(raft_x, raft_y() + 54.0 * S), Color(1, 1, 1, 0.9), 14, 220.0)

func _damage(amount: float, at: Vector2, why: String) -> void:
	if invuln > 0.0 or finished:
		return
	hull -= amount
	invuln = 1.1
	add_shake(10.0)
	play_sfx("hit")
	play_sfx("splash", 0.8)
	floater(at + Vector2(0, -80) * S, why + " HULL " + str(maxi(0, int(hull))) + "%", Color("#ffb3a0"))
	burst(at, Color(1, 1, 1), 20, 280.0)
	if hull <= 0.0:
		finished = true
		finish_game(false, "Your raft broke up at " + str(dist_m()) + " m of " + str(goal_m) + " m after " + str(gates_hit) + " gates!")

func game_update(delta: float) -> void:
	if finished:
		return
	invuln = maxf(0.0, invuln - delta)
	paddle_cd = maxf(0.0, paddle_cd - delta)
	paddle_boost = maxf(0.0, paddle_boost - delta)
	var base_speed := (340.0 + float(level) * 34.0) * S
	speed = lerpf(speed, base_speed + (230.0 * S if paddle_boost > 0.0 else 0.0), 1.0 - exp(-2.2 * delta))
	dist += speed * delta
	_spawn_ahead()
	# steering: drag target or keys, plus sideways current
	var current_push := sin(dist * 0.0022 + time * 0.7) * (46.0 + float(level) * 7.0) * S
	if key_dir != 0:
		raft_vx += float(key_dir) * 1500.0 * S * delta
	elif target_x > 0.0:
		raft_vx += clampf((target_x - raft_x) * 6.0, -1500.0 * S, 1500.0 * S) * delta
	raft_vx += current_push * delta
	raft_vx = lerpf(raft_vx, 0.0, 1.0 - exp(-3.4 * delta))
	raft_vx = clampf(raft_vx, -560.0 * S, 560.0 * S)
	raft_x += raft_vx * delta
	# banks
	var c := river_center(dist)
	var half := river_half()
	if absf(raft_x - c) > half - 34.0 * S:
		raft_x = c + signf(raft_x - c) * (half - 34.0 * S)
		raft_vx *= -0.25
		_damage(7.0, Vector2(raft_x, raft_y()), "BANK SCRAPE!")
	# wake splashes
	splash_timer -= delta
	if splash_timer <= 0.0:
		splash_timer = 0.12
		burst(Vector2(raft_x + rng.randf_range(-36.0, 36.0) * S, raft_y() + 58.0 * S), Color(1, 1, 1, 0.7), 2, 90.0)
	# rocks
	for rk in rocks:
		var dy := float(rk["d"]) - dist
		if not rk["hit"] and absf(dy) < 52.0 * S and absf(float(rk["x"]) - raft_x) < float(rk["r"]) + 40.0 * S:
			rk["hit"] = true
			raft_vx += signf(raft_x - float(rk["x"])) * 300.0 * S
			speed *= 0.55
			_damage(22.0, Vector2(raft_x, raft_y()), "ROCK!")
	rocks = rocks.filter(func(rk): return float(rk["d"]) > dist - 240.0 * S)
	# slalom gates: pass between the poles
	for gt in gates:
		if not gt["done"] and float(gt["d"]) <= dist:
			gt["done"] = true
			if absf(raft_x - float(gt["x"])) < 92.0 * S:
				gates_hit += 1
				add_score(90)
				floater(Vector2(float(gt["x"]), raft_y() - 90.0 * S), "GATE +90", col("accent2"))
				play_sfx("match", 1.1)
				burst(Vector2(raft_x, raft_y() - 40.0 * S), col("accent2"), 12, 200.0)
			else:
				floater(Vector2(raft_x, raft_y() - 90.0 * S), "MISSED GATE", Color(1, 1, 1, 0.75))
				play_sfx("pop", 0.7)
	gates = gates.filter(func(gt): return float(gt["d"]) > dist - 240.0 * S)
	if dist >= goal_d():
		finished = true
		add_score(300 + int(hull) * 4 + gates_hit * 20)
		finish_game(true, "Finished with " + str(int(hull)) + "% hull and " + str(gates_hit) + " slalom gates threaded!", "Rapids Champion!")

func setup_demo() -> void:
	goal_m = 700 + level * 220
	dist = goal_d() * 0.42
	speed = 430.0 * S
	hull = 78.0
	gates_hit = 6
	score = 860
	raft_x = river_center(dist) - 40.0 * S
	target_x = raft_x
	rocks.clear()
	gates.clear()
	next_rock_d = dist + H * 1.8
	next_gate_d = dist + H * 1.8
	var r1 := river_center(dist + 430.0 * S)
	rocks.append({"d": dist + 430.0 * S, "x": r1 + river_half() * 0.45, "r": 46.0 * S, "hit": false, "seed": 41})
	rocks.append({"d": dist + 820.0 * S, "x": river_center(dist + 820.0 * S) - river_half() * 0.5, "r": 38.0 * S, "hit": false, "seed": 97})
	gates.append({"d": dist + 640.0 * S, "x": river_center(dist + 640.0 * S) - river_half() * 0.52, "done": false})

func _draw_raft(c: Vector2, sc: float, tilt: float) -> void:
	draw_set_transform(c, tilt, Vector2.ONE)
	draw_circle(Vector2(0, sc * 0.16), sc * 0.95, Color(0, 0, 0, 0.22))
	# inflatable tubes
	rr(Rect2(Vector2(-sc * 0.78, -sc * 0.92), Vector2(sc * 1.56, sc * 1.84)), Color("#ff8a3d"), sc * 0.5, Color(0, 0, 0, 0.3), 2)
	rr(Rect2(Vector2(-sc * 0.52, -sc * 0.66), Vector2(sc * 1.04, sc * 1.32)), Color("#ffb703"), sc * 0.36)
	rr(Rect2(Vector2(-sc * 0.36, -sc * 0.5), Vector2(sc * 0.72, sc * 1.0)), Color("#8d5a2b"), sc * 0.24)
	for i in 4:
		draw_line(Vector2(-sc * 0.36, -sc * 0.5 + i * sc * 0.33), Vector2(sc * 0.36, -sc * 0.5 + i * sc * 0.33), Color("#6d4220"), sc * 0.045)
	# crew with paddles
	for side in [-1.0, 1.0]:
		var crew := Vector2(side * sc * 0.3, -sc * 0.08)
		draw_circle(crew, sc * 0.21, Color("#1565c0") if side < 0.0 else Color("#e63946"))
		draw_circle(crew + Vector2(0, -sc * 0.2), sc * 0.15, Color("#f2c49b"))
		draw_arc(crew + Vector2(0, -sc * 0.22), sc * 0.15, PI, TAU, 12, Color("#ffd60a"), sc * 0.11)
		var dip := sin(time * 6.0 + side * 2.0) * sc * 0.14
		draw_line(crew + Vector2(side * sc * 0.14, 0), Vector2(side * sc * 0.95, sc * 0.34 + dip), Color("#8d5a2b"), sc * 0.07)
		draw_circle(Vector2(side * sc * 0.98, sc * 0.38 + dip), sc * 0.13, Color("#cfd8dc"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_draw() -> void:
	# banks + river strips
	draw_rect(Rect2(0, 0, W, H), Color("#2e6b3a"))
	var strip := 34.0 * S
	var y := -strip
	while y < H + strip:
		var d := dist + (raft_y() - y)
		var c := river_center(d)
		var half := river_half()
		# sandy edge then water
		draw_rect(Rect2(c - half - 20.0 * S, y, (half + 20.0 * S) * 2.0, strip + 2.0), Color("#c9a86a"))
		var shade := 0.5 + 0.5 * sin(d * 0.01)
		draw_rect(Rect2(c - half, y, half * 2.0, strip + 2.0), Color("#0e7fb8").lerp(Color("#12a5c4"), shade * 0.45))
		y += strip
	# foam streaks + bank trees
	var seg := int(floor((dist - H * 0.4) / (260.0 * S)))
	for i in 12:
		var idx := seg + i
		var r := RandomNumberGenerator.new()
		r.seed = idx * 31337 + 5
		var d := float(idx) * 260.0 * S + r.randf_range(0.0, 200.0) * S
		var sy := _screen_y(d)
		if sy < -90.0 * S or sy > H + 90.0 * S:
			continue
		var c := river_center(d)
		var fx := c + r.randf_range(-0.8, 0.8) * river_half()
		draw_arc(Vector2(fx, sy), r.randf_range(16.0, 30.0) * S, 0.15 * PI, 0.85 * PI, 14, Color(1, 1, 1, 0.55), 4.0 * S)
		for side in [-1.0, 1.0]:
			var tx: float = c + side * (river_half() + r.randf_range(52.0, 110.0) * S)
			if tx < 24.0 * S or tx > W - 24.0 * S:
				continue
			draw_circle(Vector2(tx, sy + 8.0 * S), 30.0 * S, Color(0, 0, 0, 0.18))
			draw_circle(Vector2(tx, sy), r.randf_range(28.0, 40.0) * S, Color("#1e6b3a"))
			draw_circle(Vector2(tx - 10.0 * S, sy - 12.0 * S), 18.0 * S, Color("#2e8b4f"))
	# gates: pole pair with flags + guide line
	for gt in gates:
		var gy := _screen_y(float(gt["d"]))
		if gy < -120.0 * S or gy > H + 120.0 * S:
			continue
		var gx := float(gt["x"])
		var done: bool = gt["done"]
		draw_line(Vector2(gx - 92.0 * S, gy), Vector2(gx + 92.0 * S, gy), Color(1, 0.55, 0.15, 0.35 if done else 0.8), 5.0 * S)
		for side in [-1.0, 1.0]:
			var px: float = gx + side * 92.0 * S
			draw_circle(Vector2(px, gy + 26.0 * S), 17.0 * S, Color(1, 1, 1, 0.5))
			draw_line(Vector2(px, gy + 24.0 * S), Vector2(px, gy - 74.0 * S), Color("#37474f"), 8.0 * S)
			draw_colored_polygon(PackedVector2Array([Vector2(px, gy - 74.0 * S), Vector2(px - side * 44.0 * S, gy - 58.0 * S), Vector2(px, gy - 42.0 * S)]), Color(0.6, 0.6, 0.6) if done else col("accent"))
		if not done:
			text_center("▼", Vector2(gx, gy - 104.0 * S + sin(time * 5.0) * 6.0 * S), 30.0 * S, col("accent2"), 70.0 * S)
	# rocks
	for rk in rocks:
		var ry := _screen_y(float(rk["d"]))
		if ry < -110.0 * S or ry > H + 110.0 * S:
			continue
		var rp := Vector2(float(rk["x"]), ry)
		var rr2 := float(rk["r"])
		draw_arc(rp + Vector2(0, rr2 * 0.55), rr2 * 1.25, 0.1 * PI, 0.9 * PI, 18, Color(1, 1, 1, 0.7), 5.0 * S)
		var r := RandomNumberGenerator.new()
		r.seed = int(rk["seed"])
		var pts := PackedVector2Array()
		for j in 8:
			var a := TAU * float(j) / 8.0
			var rad := rr2 * r.randf_range(0.78, 1.05)
			pts.append(rp + Vector2(cos(a) * rad, sin(a) * rad * 0.82))
		draw_colored_polygon(pts, Color("#607d8b"))
		draw_circle(rp + Vector2(-rr2 * 0.3, -rr2 * 0.34), rr2 * 0.3, Color("#90a4ae"))
		draw_circle(rp + Vector2(rr2 * 0.24, -rr2 * 0.1), rr2 * 0.18, Color("#cfd8dc"))
	# finish arch
	var fy := _screen_y(goal_d())
	if fy > -220.0 * S and fy < H + 120.0 * S:
		var c := river_center(goal_d())
		for side in [-1.0, 1.0]:
			var px: float = c + side * river_half() * 0.92
			draw_line(Vector2(px, fy + 30.0 * S), Vector2(px, fy - 150.0 * S), Color("#37474f"), 10.0 * S)
		rr(Rect2(c - 110.0 * S, fy - 196.0 * S, 220.0 * S, 48.0 * S), col("accent"), 14.0 * S, Color.WHITE, 2)
		text_center("FINISH", Vector2(c, fy - 172.0 * S), 32.0 * S, Color.WHITE, 216.0 * S)
		draw_line(Vector2(c - river_half(), fy), Vector2(c + river_half(), fy), Color.WHITE, 6.0 * S)
	# raft (blink while invulnerable)
	if invuln <= 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		_draw_raft(Vector2(raft_x, raft_y()), 62.0 * S, clampf(raft_vx / (900.0 * S), -0.4, 0.4))
	if paddle_boost > 0.0:
		text_center("PADDLE POWER!", Vector2(raft_x, raft_y() - 118.0 * S), 27.0 * S, col("accent2"), 320.0 * S)
	# HUD
	hud("SCORE  " + str(score), str(dist_m()) + " / " + str(goal_m) + " m")
	var hb := Rect2(margin(), top_y() + 66.0 * S, 232.0 * S, 24.0 * S)
	rr(hb, Color(0, 0, 0, 0.4), 12.0 * S, Color(1, 1, 1, 0.4), 1)
	var hc := Color("#2ee66b") if hull > 35.0 else Color("#ff4757")
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2(maxf(0.0, (hb.size.x - 6.0 * S) * hull / 100.0), hb.size.y - 6.0 * S)), hc, 9.0 * S)
	text_center("HULL " + str(maxi(0, int(hull))) + "%", hb.get_center(), 19.0 * S, Color.WHITE, hb.size.x)
	chip(Rect2(W - margin() - 190.0 * S, top_y() + 66.0 * S, 190.0 * S, 44.0 * S), "GATES " + str(gates_hit), 23.0)
	# progress rail on right edge
	var rail := Rect2(W - 26.0 * S, H * 0.24, 12.0 * S, H * 0.48)
	rr(rail, Color(0, 0, 0, 0.35), 6.0 * S)
	var prog := clampf(dist / goal_d(), 0.0, 1.0)
	rr(Rect2(rail.position.x, rail.position.y + rail.size.y * (1.0 - prog), rail.size.x, rail.size.y * prog), col("accent2"), 6.0 * S)
	# paddle button above hint bar
	var label := "PADDLE!" if paddle_cd <= 0.0 else "PADDLE " + str(int(ceil(paddle_cd)))
	add_button("paddle", Rect2(W - margin() - 196.0 * S, bottom_y() - 214.0 * S, 196.0 * S, 88.0 * S), label, Color(0.95, 0.45, 0.1, 0.92) if paddle_cd <= 0.0 else Color(0.4, 0.4, 0.45, 0.85), Color.WHITE, 29.0)
	text_center("◀ drag to steer ▶", Vector2(W * 0.32, bottom_y() - 150.0 * S), 25.0 * S, Color(1, 1, 1, 0.75), 340.0 * S)
