extends "res://scripts/framework.gd"
# Gravity Flip Runner — tap to flip gravity between floor and ceiling tracks.

var hero_y: float = 0.0
var vy: float = 0.0
var grav: int = 1 # 1 = floor, -1 = ceiling
var grounded: bool = true
var flip_rot: float = 0.0
var dist: float = 0.0
var coins: int = 0
var speed: float = 430.0
var objects: Array = [] # {x, side, kind, w, taken} kind: spike/coin/block
var spawn_x: float = 0.0
var run_phase: float = 0.0
var trail: Array = [] # Vector2 positions
var dead: bool = false
var milestone: int = 0

func config() -> Dictionary:
	return {
		"title": "Gravity Flip Runner",
		"tagline": "Flip gravity. Dodge spikes. Chase coins!",
		"howto": "Tap anywhere (or press Space) to flip gravity and run on the ceiling. Tap again to flip back to the floor.\n\nDodge the spikes on both tracks, grab coins, and survive as the speed keeps rising. One crash ends the run!",
		"seed": 1202, "sfx_base": 440.0,
		"music_notes": [330.0, 392.0, 494.0, 659.3, 494.0, 392.0],
		"palette": {"bg_top": Color("#0d0d2b"), "bg_bottom": Color("#2b1055"), "accent": Color("#00e5ff"), "accent2": Color("#ffcf3f"), "panel": Color("#1a1a40")},
	}

func floor_y() -> float:
	return H - 104.0 * S

func ceil_y() -> float:
	return 104.0 * S

func hero_x() -> float:
	return W * 0.22

func hero_r() -> float:
	return 30.0 * S

func game_start() -> void:
	grav = 1
	vy = 0.0
	grounded = true
	hero_y = floor_y() - hero_r()
	flip_rot = 0.0
	dist = 0.0
	coins = 0
	speed = 430.0 * S + (level - 1) * 40.0 * S
	objects.clear()
	spawn_x = W + 260.0 * S
	run_phase = 0.0
	trail.clear()
	dead = false
	milestone = 0
	set_hint("Tap to flip gravity!")

func _flip() -> void:
	if dead:
		return
	grav = -grav
	grounded = false
	vy = grav * 240.0 * S
	play_sfx("bounce", 1.35)
	burst(Vector2(hero_x(), hero_y), col("accent"), 8, 160.0)

func game_press(_pos: Vector2) -> void:
	_flip()

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and keycode in [KEY_SPACE, KEY_UP, KEY_W, KEY_DOWN, KEY_S, KEY_ENTER]:
		_flip()

func _spawn_pattern(x: float) -> float:
	# returns width consumed; guarantees a survivable gap on one track
	var roll := rng.randf()
	var side := 1 if rng.randf() < 0.5 else -1
	if roll < 0.42:
		var n := rng.randi_range(1, 3)
		objects.append({"x": x, "side": side, "kind": "spike", "w": n * 52.0 * S, "taken": false})
		# coins reward the safe track
		for i in 4:
			objects.append({"x": x + i * 58.0 * S, "side": -side, "kind": "coin", "w": 0.0, "taken": false})
		return maxf(n * 52.0 * S, 4.0 * 58.0 * S)
	elif roll < 0.62:
		objects.append({"x": x, "side": side, "kind": "block", "w": 64.0 * S, "taken": false})
		for i in 3:
			objects.append({"x": x - 40.0 * S + i * 58.0 * S, "side": 0, "kind": "coin", "w": 0.0, "taken": false})
		return 150.0 * S
	elif roll < 0.82:
		# staggered spikes: flip, then flip back
		objects.append({"x": x, "side": side, "kind": "spike", "w": 52.0 * S, "taken": false})
		objects.append({"x": x + 330.0 * S, "side": -side, "kind": "spike", "w": 52.0 * S, "taken": false})
		for i in 3:
			objects.append({"x": x + 130.0 * S + i * 58.0 * S, "side": 0, "kind": "coin", "w": 0.0, "taken": false})
		return 430.0 * S
	else:
		for i in 6:
			objects.append({"x": x + i * 58.0 * S, "side": side, "kind": "coin", "w": 0.0, "taken": false})
		return 6.0 * 58.0 * S

func game_update(delta: float) -> void:
	if dead:
		return
	speed = minf(speed + delta * 7.5 * S, 980.0 * S)
	dist += speed * delta
	run_phase += delta * speed * 0.045
	# physics
	if not grounded:
		vy += grav * 2900.0 * S * delta
		hero_y += vy * delta
		if grav == 1 and hero_y >= floor_y() - hero_r():
			hero_y = floor_y() - hero_r()
			_land()
		elif grav == -1 and hero_y <= ceil_y() + hero_r():
			hero_y = ceil_y() + hero_r()
			_land()
	var target_rot := 0.0 if grav == 1 else PI
	flip_rot = lerpf(flip_rot, target_rot, clampf(delta * 11.0, 0.0, 1.0))
	trail.push_front(Vector2(hero_x(), hero_y))
	if trail.size() > 16:
		trail.pop_back()
	# world scroll + spawn
	spawn_x -= speed * delta
	for o in objects:
		o["x"] = float(o["x"]) - speed * delta
	objects = objects.filter(func(o): return float(o["x"]) > -220.0 * S)
	while spawn_x < W + 500.0 * S:
		var gap := rng.randf_range(300.0, 520.0) * S * clampf(520.0 * S / speed, 0.75, 1.15)
		spawn_x += _spawn_pattern(spawn_x) + gap
	# collisions
	var hx := hero_x()
	for o in objects:
		var ox := float(o["x"])
		var side := int(o["side"])
		match str(o["kind"]):
			"coin":
				if not o["taken"]:
					var cy := _coin_y(side)
					if Vector2(ox, cy).distance_to(Vector2(hx, hero_y)) < hero_r() + 24.0 * S:
						o["taken"] = true
						coins += 1
						play_sfx("coin", 1.0 + (coins % 5) * 0.06)
						burst(Vector2(ox, cy), col("accent2"), 7, 140.0)
						floater(Vector2(hx, hero_y - 56.0 * S), "+25", col("accent2"))
			"spike":
				var w := float(o["w"])
				var tip_y := floor_y() - 58.0 * S if side == 1 else ceil_y() + 58.0 * S
				var base_y := floor_y() if side == 1 else ceil_y()
				if hx + hero_r() * 0.62 > ox + 8.0 * S and hx - hero_r() * 0.62 < ox + w - 8.0 * S:
					var danger := hero_y + hero_r() * 0.8 > tip_y + 14.0 * S if side == 1 else hero_y - hero_r() * 0.8 < tip_y - 14.0 * S
					if danger and absf(hero_y - base_y) < 120.0 * S:
						_crash()
						return
			"block":
				var bh := 92.0 * S
				var top := floor_y() - bh if side == 1 else ceil_y()
				var rect := Rect2(ox, top, float(o["w"]), bh).grow(-7.0 * S)
				if rect.has_point(Vector2(hx + hero_r() * 0.55, hero_y)) or rect.has_point(Vector2(hx, hero_y + hero_r() * 0.7 * grav)):
					_crash()
					return
	score = int(dist / (14.0 * S)) + coins * 25
	var m := int(dist / (6000.0 * S))
	if m > milestone:
		milestone = m
		floater(Vector2(W / 2.0, H * 0.4), str(m * 500) + "m!", col("accent"))
		play_sfx("match", 1.2)

func _coin_y(side: int) -> float:
	if side == 1:
		return floor_y() - 52.0 * S
	if side == -1:
		return ceil_y() + 52.0 * S
	return H / 2.0 + sin(time * 3.0) * 8.0 * S

func _land() -> void:
	grounded = true
	vy = 0.0
	play_sfx("pop", 0.8)
	burst(Vector2(hero_x(), hero_y + hero_r() * grav), Color(1, 1, 1, 0.7), 6, 110.0)

func _crash() -> void:
	dead = true
	add_shake(12.0)
	burst(Vector2(hero_x(), hero_y), Color("#ff5a5a"), 26, 340.0)
	play_sfx("explode")
	finish_game(false, "You ran " + str(int(dist / (12.0 * S))) + "m and grabbed " + str(coins) + " coins. Flip earlier next time!", "Gravity Wins")

func setup_demo() -> void:
	dist = 5200.0 * S
	coins = 9
	speed = 640.0 * S
	score = int(dist / (14.0 * S)) + coins * 25
	grav = -1
	grounded = false
	hero_y = H * 0.38
	flip_rot = PI * 0.8
	objects.clear()
	objects.append({"x": W * 0.52, "side": 1, "kind": "spike", "w": 156.0 * S, "taken": false})
	objects.append({"x": W * 0.86, "side": -1, "kind": "spike", "w": 104.0 * S, "taken": false})
	for i in 5:
		objects.append({"x": W * 0.38 + i * 62.0 * S, "side": -1, "kind": "coin", "w": 0.0, "taken": false})
	spawn_x = W + 600.0 * S
	for i in 12:
		trail.append(Vector2(hero_x() - i * 16.0 * S, hero_y + i * 13.0 * S))

# ---------- drawing ----------
func draw_emblem(c: Vector2, r: float) -> void:
	draw_line(c + Vector2(-r, r * 0.78), c + Vector2(r, r * 0.78), col("accent"), r * 0.12)
	draw_line(c + Vector2(-r, -r * 0.78), c + Vector2(r, -r * 0.78), Color("#ff5a8a"), r * 0.12)
	_draw_hero(c + Vector2(-r * 0.25, r * 0.28), r * 0.42, 0.0)
	_draw_hero(c + Vector2(r * 0.45, -r * 0.3), r * 0.42, PI)
	draw_arc(c + Vector2(r * 0.1, 0), r * 0.55, -0.4, 2.2, 24, col("accent2"), r * 0.09)

func _draw_hero(p: Vector2, r: float, rot: float) -> void:
	# draw in local space rotated by rot (0 upright, PI upside down)
	var up := Vector2(sin(rot), -cos(rot))
	var fwd := Vector2(cos(rot), sin(rot))
	var leg_swing := sin(run_phase) * 0.75 if grounded else 0.45
	# scarf
	var scarf := PackedVector2Array()
	for i in 5:
		var t := float(i) / 4.0
		scarf.append(p - fwd * r * (0.5 + t * 1.15) + up * r * (0.62 + sin(time * 9.0 - t * 4.0) * 0.16))
	draw_polyline(scarf, Color("#ff5a8a"), r * 0.34)
	# legs
	for s in [-1.0, 1.0]:
		var hip := p - up * r * 0.28
		var foot := hip + fwd * sin(run_phase + (0.0 if s > 0.0 else PI)) * r * 0.85 - up * r * (0.95 - absf(cos(run_phase)) * 0.25)
		if not grounded:
			foot = hip + fwd * s * r * 0.55 - up * r * 0.8
		draw_line(hip, (hip + foot) / 2.0 + fwd * r * 0.22, Color("#2b3a67"), r * 0.3)
		draw_line((hip + foot) / 2.0 + fwd * r * 0.22, foot, Color("#2b3a67"), r * 0.26)
		draw_circle(foot, r * 0.2, Color("#ffcf3f"))
	# body suit
	draw_circle(p + up * r * 0.18, r * 0.78, Color("#00b4d8"))
	draw_circle(p + up * r * 0.34 - fwd * r * 0.18, r * 0.55, Color("#48cae4"))
	# arm
	var hand := p + fwd * r * (0.75 + leg_swing * 0.3) + up * r * 0.05
	draw_line(p + up * r * 0.35, hand, Color("#0096c7"), r * 0.28)
	draw_circle(hand, r * 0.2, Color("#ffd9b3"))
	# head + helmet
	var head := p + up * r * 1.08
	draw_circle(head, r * 0.58, Color("#ffd9b3"))
	draw_arc(head, r * 0.62, rot - PI * 0.95, rot - PI * 0.05, 20, Color("#ffcf3f"), r * 0.34)
	draw_circle(head + fwd * r * 0.3 + up * r * 0.1, r * 0.1, Color("#123"))
	draw_arc(head + fwd * r * 0.22 - up * r * 0.16, r * 0.2, rot + 0.3, rot + 2.2, 12, Color("#123"), r * 0.07)

func _draw_bg_city() -> void:
	# moon + glow
	var moon := Vector2(W * 0.82, H * 0.3)
	draw_circle(moon, 92.0 * S, Color(1, 0.95, 0.8, 0.12))
	draw_circle(moon, 56.0 * S, Color("#fdf3d8"))
	draw_circle(moon + Vector2(-18, -10) * S, 11.0 * S, Color("#e8dcbb"))
	draw_circle(moon + Vector2(16, 18) * S, 8.0 * S, Color("#e8dcbb"))
	# two parallax skyline layers (top and bottom, mirrored city)
	for layer in 2:
		var par := 0.18 if layer == 0 else 0.42
		var base_col := Color("#191940") if layer == 0 else Color("#23235c")
		var bw := 150.0 * S
		var off := fmod(dist * par, bw)
		var idx0 := int(dist * par / bw)
		for i in range(-1, int(W / bw) + 2):
			var r := RandomNumberGenerator.new()
			r.seed = 9000 + (idx0 + i) * 37 + layer * 500
			var bh := r.randf_range(90.0, 210.0) * S * (0.8 if layer == 0 else 1.0)
			var x := i * bw - off
			# bottom buildings rise from floor track, top ones hang from ceiling
			draw_rect(Rect2(x, floor_y() - bh, bw - 14.0 * S, bh), base_col)
			draw_rect(Rect2(x, ceil_y(), bw - 14.0 * S, bh * 0.8), base_col.darkened(0.12))
			for wy in 4:
				for wx in 3:
					if r.randf() < 0.45:
						var lit := Color(1, 0.85, 0.45, 0.85) if r.randf() < 0.7 else Color(0.5, 0.9, 1, 0.8)
						draw_rect(Rect2(x + 16.0 * S + wx * 40.0 * S, floor_y() - bh + 16.0 * S + wy * 42.0 * S, 18.0 * S, 24.0 * S), lit)
					if r.randf() < 0.35:
						draw_rect(Rect2(x + 16.0 * S + wx * 40.0 * S, ceil_y() + 14.0 * S + wy * 40.0 * S, 18.0 * S, 24.0 * S), Color(1, 0.85, 0.45, 0.6))

func _draw_track(y: float, side: int, color: Color) -> void:
	var top := y if side == 1 else 0.0
	var h := H - y if side == 1 else y
	draw_rect(Rect2(0, top, W, h), Color("#14143a"))
	# scrolling dashes
	var dash := 92.0 * S
	var off := fmod(dist, dash)
	var x := -off
	while x < W:
		draw_rect(Rect2(x, y - 5.0 * S if side == 1 else y - 3.0 * S, 52.0 * S, 8.0 * S), Color(color, 0.55))
		x += dash
	draw_rect(Rect2(0, y - 3.0 * S if side == 1 else y - 3.0 * S, W, 6.0 * S), color)
	draw_rect(Rect2(0, y + 16.0 * S if side == 1 else y - 22.0 * S, W, 4.0 * S), Color(color, 0.35))

func game_draw() -> void:
	_draw_bg_city()
	_draw_track(floor_y(), 1, col("accent"))
	_draw_track(ceil_y(), -1, Color("#ff5a8a"))
	# objects
	for o in objects:
		var ox := float(o["x"])
		var side := int(o["side"])
		match str(o["kind"]):
			"coin":
				if not o["taken"]:
					var cy := _coin_y(side)
					var squash := absf(sin(time * 4.5 + ox * 0.02))
					draw_circle(Vector2(ox, cy), 21.0 * S, Color(1, 0.8, 0.2, 0.25))
					draw_set_transform(Vector2(ox, cy), 0, Vector2(maxf(0.25, squash), 1))
					draw_circle(Vector2.ZERO, 17.0 * S, Color("#ffcf3f"))
					draw_arc(Vector2.ZERO, 17.0 * S, 0, TAU, 24, Color("#e09f00"), 3.5 * S)
					text_center("★", Vector2.ZERO, 22.0 * S, Color("#b97e00"), 40.0 * S)
					draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			"spike":
				var w := float(o["w"])
				var n := maxi(1, int(w / (52.0 * S)))
				for i in n:
					var sx := ox + i * 52.0 * S
					var base_y := floor_y() if side == 1 else ceil_y()
					var tip_y := floor_y() - 62.0 * S if side == 1 else ceil_y() + 62.0 * S
					draw_colored_polygon(PackedVector2Array([Vector2(sx, base_y), Vector2(sx + 52.0 * S, base_y), Vector2(sx + 26.0 * S, tip_y)]), Color("#e8ecf7"))
					draw_colored_polygon(PackedVector2Array([Vector2(sx + 26.0 * S, base_y), Vector2(sx + 52.0 * S, base_y), Vector2(sx + 26.0 * S, tip_y)]), Color("#aab4cc"))
					draw_circle(Vector2(sx + 26.0 * S, tip_y), 4.0 * S, Color("#ff5a5a"))
			"block":
				var bh := 92.0 * S
				var top := floor_y() - bh if side == 1 else ceil_y()
				var rect := Rect2(ox, top, float(o["w"]), bh)
				rr(rect, Color("#5b4a8a"), 10.0 * S, Color("#ff5a8a"), 3)
				draw_line(rect.position + Vector2(8, 8) * S, rect.end - Vector2(8, 8) * S, Color(1, 1, 1, 0.35), 5.0 * S)
				draw_line(Vector2(rect.end.x - 8.0 * S, rect.position.y + 8.0 * S), Vector2(rect.position.x + 8.0 * S, rect.end.y - 8.0 * S), Color(1, 1, 1, 0.35), 5.0 * S)
	# flip trail
	for i in trail.size():
		var t := 1.0 - float(i) / maxf(1.0, float(trail.size()))
		draw_circle(Vector2(trail[i]), hero_r() * 0.72 * t, Color(col("accent"), 0.16 * t))
	if not dead:
		_draw_hero(Vector2(hero_x(), hero_y), hero_r(), flip_rot)
	# gravity indicator arrow
	var ax := W - margin() - 130.0 * S
	var ay := H / 2.0
	chip(Rect2(ax - 66.0 * S, ay - 30.0 * S, 132.0 * S, 60.0 * S), "GRAV " + ("DOWN" if grav == 1 else "UP"), 24.0)
	hud("SCORE  " + str(score), str(int(dist / (12.0 * S))) + "m")
	chip(Rect2(margin(), top_y() + 70.0 * S, 200.0 * S, 52.0 * S), "COINS  " + str(coins), 25.0)
	chip(Rect2(W - margin() - 258.0 * S, top_y() + 70.0 * S, 200.0 * S, 52.0 * S), "SPEED  x" + str(snappedf(speed / (430.0 * S), 0.1)), 25.0)
