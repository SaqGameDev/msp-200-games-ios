extends "res://scripts/framework.gd"
# Skate Park Trick Run — auto-rolling skater: ollie, flip, grind rails, dodge hazards.

var world_x: float = 0.0
var speed: float = 0.0
var skater_y: float = 0.0
var vy: float = 0.0
var grounded: bool = true
var grinding: bool = false
var grind_rail: Dictionary = {}
var board_angle: float = 0.0
var flip_vel: float = 0.0
var flipping: bool = false
var holding: bool = false
var hold_t: float = 0.0
var bails: int = 0
var distance_m: float = 0.0
var finish_m: float = 700.0
var trick_pts: int = 0
var obstacles: Array = [] # {x, kind, w, h, hit, phase}
var rails: Array = [] # {x, len, h}
var spawn_x: float = 0.0
var safe_t: float = 0.0
var bail_t: float = 0.0
var press_pos := Vector2.ZERO
var grind_pts: float = 0.0
var best_combo: int = 0

const CONE_COL := Color("#ff7b00")

func config() -> Dictionary:
	return {
		"title": "Skate Park Trick Run",
		"tagline": "Ollie the cones, grind the rails, style it out!",
		"howto": "Tap and hold to ollie — hold longer to jump higher (SPACE works too).\n\nSwipe DOWN in the air (or press S / FLIP) to kickflip for bonus points. Land on a rail to grind it for points, and jump off before it ends.\n\nDodge cones and pedestrians. Three bails ends the run — reach the finish banner to win!",
		"seed": 5702, "sfx_base": 460.0,
		"music_notes": [329.6, 392.0, 493.9, 659.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#2b1055"), "bg_bottom": Color("#7b2d8b"), "accent": Color("#00e5c7"), "accent2": Color("#ffd60a"), "panel": Color("#341a5e")},
	}

func ground_y() -> float:
	return bottom_y() - 104.0 * S

func skater_x() -> float:
	return W * 0.30

func draw_emblem(c: Vector2, r: float) -> void:
	# Rail with a skater grinding it, sparks flying.
	draw_line(c + Vector2(-r * 1.15, r * 0.55), c + Vector2(r * 1.15, r * 0.55), Color("#cfd8dc"), r * 0.13)
	for sx in [-0.85, 0.85]:
		draw_line(c + Vector2(sx * r, r * 0.55), c + Vector2(sx * r, r * 1.05), Color("#90a4ae"), r * 0.11)
	for i in 7:
		var a := rng.randf_range(-0.4, 0.9)
		draw_line(c + Vector2(r * 0.25, r * 0.5), c + Vector2(r * 0.25 - cos(a) * r * 0.55, r * 0.5 + sin(a) * r * 0.4), col("accent2"), r * 0.05)
	_draw_skater(c + Vector2(0, r * 0.42), r * 0.62, -0.12, true)

func _draw_skater(feet: Vector2, u: float, angle: float, grind_pose: bool = false) -> void:
	draw_set_transform(feet, angle, Vector2.ONE)
	# Board + wheels.
	rr(Rect2(Vector2(-u * 0.78, -u * 0.10), Vector2(u * 1.56, u * 0.13)), col("accent"), u * 0.06)
	rr(Rect2(Vector2(-u * 0.78, -u * 0.10), Vector2(u * 1.56, u * 0.05)), Color.WHITE, u * 0.03)
	draw_colored_polygon(PackedVector2Array([Vector2(u * 0.76, -u * 0.10), Vector2(u * 0.98, -u * 0.30), Vector2(u * 0.80, u * 0.02)]), col("accent"))
	draw_colored_polygon(PackedVector2Array([Vector2(-u * 0.76, -u * 0.10), Vector2(-u * 0.98, -u * 0.30), Vector2(-u * 0.80, u * 0.02)]), col("accent"))
	for sx in [-0.5, 0.5]:
		draw_circle(Vector2(sx * u, u * 0.08), u * 0.10, Color("#f4f1de"))
		draw_circle(Vector2(sx * u, u * 0.08), u * 0.045, Color("#37474f"))
	# Legs: crouched, feet apart on the board.
	var hip := Vector2(-u * 0.05, -u * 0.95)
	draw_line(hip, Vector2(-u * 0.42, -u * 0.55), Color("#22304a"), u * 0.24)
	draw_line(Vector2(-u * 0.42, -u * 0.55), Vector2(-u * 0.48, -u * 0.16), Color("#22304a"), u * 0.21)
	draw_line(hip, Vector2(u * 0.38, -u * 0.58), Color("#2c3e5c"), u * 0.24)
	draw_line(Vector2(u * 0.38, -u * 0.58), Vector2(u * 0.50, -u * 0.16), Color("#2c3e5c"), u * 0.21)
	rr(Rect2(Vector2(-u * 0.66, -u * 0.24), Vector2(u * 0.38, u * 0.15)), Color.WHITE, u * 0.06)
	rr(Rect2(Vector2(u * 0.34, -u * 0.24), Vector2(u * 0.38, u * 0.15)), Color.WHITE, u * 0.06)
	# Torso leaning forward, arms out for balance.
	var shoulder := Vector2(u * 0.22, -u * 1.62)
	draw_line(hip, shoulder, Color("#e63946"), u * 0.46)
	draw_line(hip + Vector2(0, -u * 0.12), shoulder, Color("#ff6b81"), u * 0.22)
	var hand_l := Vector2(-u * 0.72, -u * 1.35) if grind_pose else Vector2(-u * 0.55, -u * 1.75)
	var hand_r := Vector2(u * 0.95, -u * 1.85) if grind_pose else Vector2(u * 0.85, -u * 1.45)
	draw_line(shoulder, hand_l, Color("#e63946"), u * 0.17)
	draw_line(shoulder, hand_r, Color("#e63946"), u * 0.17)
	draw_circle(hand_l, u * 0.11, Color("#f2c49b"))
	draw_circle(hand_r, u * 0.11, Color("#f2c49b"))
	# Head + backwards cap.
	var head := shoulder + Vector2(u * 0.16, -u * 0.36)
	draw_circle(head, u * 0.28, Color("#f2c49b"))
	draw_arc(head, u * 0.30, PI * 0.9, PI * 2.1, 20, col("accent2"), u * 0.22)
	rr(Rect2(head + Vector2(-u * 0.62, -u * 0.24), Vector2(u * 0.42, u * 0.11)), col("accent2"), u * 0.05)
	draw_circle(head + Vector2(u * 0.14, -u * 0.02), u * 0.045, Color("#22304a"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	world_x = 0.0
	speed = (430.0 + float(level - 1) * 45.0) * S
	skater_y = ground_y()
	vy = 0.0
	grounded = true
	grinding = false
	board_angle = 0.0
	flipping = false
	holding = false
	bails = 0
	distance_m = 0.0
	finish_m = 650.0 + float(level - 1) * 150.0
	trick_pts = 0
	obstacles.clear()
	rails.clear()
	spawn_x = 900.0 * S
	safe_t = 0.0
	bail_t = 0.0
	grind_pts = 0.0
	set_hint("Tap + hold to ollie — land on rails to grind!")

func _spawn_ahead() -> void:
	while spawn_x < world_x + W * 1.6:
		var roll := rng.randf()
		if roll < 0.30:
			var len := rng.randf_range(340.0, 560.0) * S
			rails.append({"x": spawn_x, "len": len, "h": rng.randf_range(86.0, 128.0) * S})
			spawn_x += len + rng.randf_range(420.0, 640.0) * S
		elif roll < 0.62:
			var n := rng.randi_range(1, 2 + mini(level, 2))
			for i in n:
				obstacles.append({"x": spawn_x + float(i) * 64.0 * S, "kind": "cone", "hit": false, "phase": rng.randf() * TAU})
			spawn_x += float(n) * 64.0 * S + rng.randf_range(460.0, 700.0) * S
		else:
			obstacles.append({"x": spawn_x, "kind": "person", "hit": false, "phase": rng.randf() * TAU})
			spawn_x += rng.randf_range(520.0, 760.0) * S

func _ollie() -> void:
	if bail_t > 0.0:
		return
	if grounded or grinding:
		grounded = false
		if grinding:
			_bank_grind()
			grinding = false
		vy = -760.0 * S
		holding = true
		hold_t = 0.0
		board_angle = -0.28
		play_sfx("bounce", 1.15)
		burst(Vector2(skater_x(), skater_y), Color(1, 1, 1, 0.8), 7, 130.0)

func _flip() -> void:
	if grounded or grinding or flipping or bail_t > 0.0:
		return
	flipping = true
	flip_vel = TAU / 0.62
	play_sfx("pop", 1.3)
	floater(Vector2(skater_x(), skater_y - 190.0 * S), "KICKFLIP +150", col("accent2"))

func _bank_grind() -> void:
	if grind_pts >= 40.0:
		var pts := int(grind_pts)
		trick_pts += pts
		best_combo = maxi(best_combo, pts)
		floater(Vector2(skater_x(), skater_y - 200.0 * S), "GRIND +" + str(pts), col("accent"))
		play_sfx("coin", 1.05)
	grind_pts = 0.0

func _bail(why: String) -> void:
	if safe_t > 0.0:
		return
	bails += 1
	grind_pts = 0.0
	grinding = false
	flipping = false
	board_angle = 0.0
	add_shake(13.0)
	play_sfx("explode", 0.95)
	burst(Vector2(skater_x(), skater_y - 40.0 * S), Color("#ff4757"), 20, 260.0)
	if bails >= 3:
		score = int(distance_m) + trick_pts
		finish_game(false, why + " That was bail number 3 at " + str(int(distance_m)) + " m. Best grind: " + str(best_combo) + ".")
		return
	bail_t = 1.0
	safe_t = 2.2
	skater_y = ground_y()
	vy = 0.0
	grounded = true
	floater(Vector2(skater_x(), skater_y - 210.0 * S), why + " Bail " + str(bails) + "/3", Color("#ff4757"))

func game_button(id: String) -> bool:
	if id == "flip":
		_flip()
		return true
	if id == "ollie":
		_ollie()
		return true
	return false

func game_press(pos: Vector2) -> void:
	press_pos = pos
	_ollie()

func game_drag(pos: Vector2, rel: Vector2) -> void:
	if rel.y > 26.0 * S or pos.y - press_pos.y > 70.0 * S:
		_flip()
		press_pos = pos

func game_release(_pos: Vector2) -> void:
	holding = false

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_SPACE, KEY_UP, KEY_W]:
		if pressed:
			_ollie()
		else:
			holding = false
	elif pressed and k in [KEY_DOWN, KEY_S, KEY_F]:
		_flip()

func game_update(delta: float) -> void:
	safe_t = maxf(0.0, safe_t - delta)
	speed = minf(speed + 7.0 * S * delta, (820.0 + float(level) * 40.0) * S)
	if bail_t > 0.0:
		bail_t -= delta
		world_x += speed * 0.25 * delta
	else:
		world_x += speed * delta
	distance_m = world_x / (46.0 * S)
	score = int(distance_m) + trick_pts
	if distance_m >= finish_m and safe_t <= 0.0:
		finish_game(true, "You rolled " + str(int(finish_m)) + " m with " + str(bails) + " bail(s) and " + str(trick_pts) + " trick points!", "Finish Banner!")
		return
	_spawn_ahead()
	# Pedestrians stroll toward the skater.
	for o in obstacles:
		if str(o["kind"]) == "person" and not bool(o["hit"]):
			o["x"] = float(o["x"]) - 55.0 * S * delta
	obstacles = obstacles.filter(func(o): return float(o["x"]) > world_x - 300.0 * S)
	rails = rails.filter(func(r): return float(r["x"]) + float(r["len"]) > world_x - 300.0 * S)
	var feet_x := world_x + skater_x()
	if grinding:
		skater_y = ground_y() - float(grind_rail["h"])
		grind_pts += delta * 190.0
		if rng.randf() < 0.75:
			burst(Vector2(skater_x() - 26.0 * S, skater_y + 6.0 * S), col("accent2"), 2, 190.0)
		if feet_x > float(grind_rail["x"]) + float(grind_rail["len"]):
			grinding = false
			_bank_grind()
			grounded = false
			vy = 60.0 * S
	elif not grounded:
		if holding and vy < 0.0 and hold_t < 0.34:
			vy -= 1500.0 * S * delta # hold to float higher
		hold_t += delta
		vy += 2100.0 * S * delta
		skater_y += vy * delta
		if flipping:
			board_angle += flip_vel * delta
			if board_angle >= TAU:
				board_angle = 0.0
				flipping = false
				trick_pts += 150
				play_sfx("match", 1.2)
		else:
			board_angle = lerpf(board_angle, clampf(vy / (2600.0 * S), -0.3, 0.35), 1.0 - exp(-8.0 * delta))
		# Rail landing check.
		if vy > 0.0:
			for r in rails:
				var rail_top := ground_y() - float(r["h"])
				if feet_x > float(r["x"]) + 14.0 * S and feet_x < float(r["x"]) + float(r["len"]) - 10.0 * S and skater_y >= rail_top - 16.0 * S and skater_y <= rail_top + 42.0 * S:
					grinding = true
					grind_rail = r
					skater_y = rail_top
					vy = 0.0
					board_angle = 0.0
					if flipping:
						flipping = false
						trick_pts += 150
					play_sfx("shoot", 1.4)
					floater(Vector2(skater_x(), skater_y - 200.0 * S), "GRINDING!", col("accent"))
					break
		if not grinding and skater_y >= ground_y():
			skater_y = ground_y()
			grounded = true
			vy = 0.0
			if flipping:
				flipping = false
				board_angle = 0.0
				_bail("Landed mid-flip!")
			else:
				board_angle = 0.0
				play_sfx("splash", 1.5)
				burst(Vector2(skater_x(), skater_y), Color(1, 1, 1, 0.7), 6, 120.0)
	else:
		skater_y = ground_y()
	# Hazard collisions: only when feet are low enough to clip them.
	if bail_t <= 0.0 and not grinding:
		for o in obstacles:
			if bool(o["hit"]):
				continue
			var ox := float(o["x"])
			var kind := str(o["kind"])
			var half_w := (30.0 if kind == "cone" else 34.0) * S
			var top := ground_y() - (64.0 if kind == "cone" else 128.0) * S
			if absf(ox - feet_x) < half_w + 26.0 * S and skater_y > top + 14.0 * S:
				o["hit"] = true
				_bail("Clipped a cone!" if kind == "cone" else "Nearly flattened a skater fan!")
				break

func setup_demo() -> void:
	world_x = 5200.0 * S
	speed = 640.0 * S
	distance_m = world_x / (46.0 * S)
	finish_m = 650.0
	trick_pts = 620
	score = int(distance_m) + trick_pts
	bails = 1
	safe_t = 9.0
	grounded = false
	grinding = true
	grind_pts = 210.0
	var rail := {"x": world_x + skater_x() - 260.0 * S, "len": 620.0 * S, "h": 112.0 * S}
	grind_rail = rail
	rails = [rail, {"x": world_x + W * 0.95, "len": 420.0 * S, "h": 96.0 * S}]
	skater_y = ground_y() - 112.0 * S
	obstacles = [
		{"x": world_x + W * 0.72, "kind": "cone", "hit": false, "phase": 1.0},
		{"x": world_x + W * 0.72 + 64.0 * S, "kind": "cone", "hit": false, "phase": 2.0},
		{"x": world_x + W * 1.25, "kind": "person", "hit": false, "phase": 0.5},
	]
	spawn_x = world_x + W * 1.7

func _sx(wx: float) -> float:
	return wx - world_x

func game_draw() -> void:
	# Sunset skyline, two parallax layers.
	draw_circle(Vector2(W * 0.80, H * 0.24), 62.0 * S, Color("#ffd60a"))
	draw_circle(Vector2(W * 0.80, H * 0.24), 86.0 * S, Color(1, 0.85, 0.3, 0.20))
	for layer in 2:
		var par := 0.25 + float(layer) * 0.3
		var base := ground_y() - float(1 - layer) * 26.0 * S
		var colr := Color("#3d1d6e") if layer == 0 else Color("#2a1450")
		var bw := 150.0 * S
		var off := fmod(world_x * par, bw)
		for i in int(W / bw) + 2:
			var x := float(i) * bw - off
			var idx := int(floor(world_x * par / bw)) + i
			var hgt := (120.0 + fmod(absf(sin(float(idx) * 12.9898)) * 190.0, 190.0)) * S
			rr(Rect2(Vector2(x + 6.0 * S, base - hgt), Vector2(bw - 12.0 * S, hgt)), colr, 6.0 * S)
			for wy in 4:
				for wx in 3:
					if fmod(float(idx * 7 + wy * 3 + wx), 3.0) < 1.6:
						rr(Rect2(Vector2(x + 24.0 * S + wx * 38.0 * S, base - hgt + 22.0 * S + wy * 44.0 * S), Vector2(18, 24) * S), Color(1, 0.85, 0.4, 0.75), 3.0 * S)
	# Park ground: concrete with painted lines and ramps in the distance.
	draw_rect(Rect2(0, ground_y(), W, H - ground_y()), Color("#4a4e69"))
	draw_rect(Rect2(0, ground_y(), W, 10.0 * S), Color("#9a8c98"))
	var dash_off := fmod(world_x, 130.0 * S)
	for i in int(W / (130.0 * S)) + 2:
		rr(Rect2(Vector2(float(i) * 130.0 * S - dash_off, ground_y() + 44.0 * S), Vector2(72, 9) * S), Color(1, 1, 1, 0.35), 4.0 * S)
	for i in 3:
		var rx := fmod(float(i) * 620.0 * S - world_x * 0.55, W + 500.0 * S) - 250.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(rx, ground_y()), Vector2(rx + 190.0 * S, ground_y()), Vector2(rx + 190.0 * S, ground_y() - 96.0 * S)]), Color("#5d6185"))
		draw_line(Vector2(rx, ground_y()), Vector2(rx + 190.0 * S, ground_y() - 96.0 * S), col("accent"), 6.0 * S)
	# Finish banner.
	var finish_x := _sx(finish_m * 46.0 * S)
	if finish_x > -200.0 * S and finish_x < W + 200.0 * S:
		for sx in [-90.0, 90.0]:
			draw_line(Vector2(finish_x + sx * S, ground_y()), Vector2(finish_x + sx * S, ground_y() - 300.0 * S), Color("#22304a"), 10.0 * S)
		rr(Rect2(Vector2(finish_x - 110.0 * S, ground_y() - 330.0 * S), Vector2(220, 62) * S), Color.WHITE, 10.0 * S)
		for i in 8:
			rr(Rect2(Vector2(finish_x - 110.0 * S + i * 27.5 * S, ground_y() - 330.0 * S + (0.0 if i % 2 == 0 else 31.0 * S)), Vector2(27.5, 31) * S), Color("#14181d"), 2.0 * S)
		text_center("FINISH", Vector2(finish_x, ground_y() - 352.0 * S), 34.0 * S, col("accent2"), 240.0 * S)
	# Rails.
	for r in rails:
		var x0 := _sx(float(r["x"]))
		var x1 := x0 + float(r["len"])
		var top := ground_y() - float(r["h"])
		if x1 < -60.0 * S or x0 > W + 60.0 * S:
			continue
		draw_line(Vector2(x0, top + 8.0 * S), Vector2(x1, top + 8.0 * S), Color(0, 0, 0, 0.25), 13.0 * S)
		draw_line(Vector2(x0, top), Vector2(x1, top), Color("#cfd8dc"), 11.0 * S)
		draw_line(Vector2(x0, top - 3.0 * S), Vector2(x1, top - 3.0 * S), Color.WHITE, 4.0 * S)
		for t in [0.06, 0.5, 0.94]:
			var lx := lerpf(x0, x1, t)
			draw_line(Vector2(lx, top), Vector2(lx, ground_y()), Color("#90a4ae"), 9.0 * S)
			rr(Rect2(Vector2(lx - 24.0 * S, ground_y() - 8.0 * S), Vector2(48, 10) * S), Color("#78909c"), 4.0 * S)
	# Obstacles.
	for o in obstacles:
		var x := _sx(float(o["x"]))
		if x < -90.0 * S or x > W + 90.0 * S:
			continue
		if str(o["kind"]) == "cone":
			var tip := 0.5 if bool(o["hit"]) else 0.0
			draw_set_transform(Vector2(x, ground_y()), tip, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(-30, 0) * S, Vector2(30, 0) * S, Vector2(9, -64) * S, Vector2(-9, -64) * S]), CONE_COL)
			rr(Rect2(Vector2(-19, -40) * S, Vector2(38, 14) * S), Color.WHITE, 3.0 * S)
			rr(Rect2(Vector2(-38, -6) * S, Vector2(76, 9) * S), Color("#e65100"), 3.0 * S)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		else:
			var bob := sin(time * 7.0 + float(o["phase"])) * 4.0 * S
			var feet := Vector2(x, ground_y() + bob * 0.3)
			var swing := sin(time * 7.0 + float(o["phase"])) * 22.0 * S
			draw_line(feet + Vector2(0, -66.0 * S), feet + Vector2(swing, 0), Color("#37474f"), 15.0 * S)
			draw_line(feet + Vector2(0, -66.0 * S), feet + Vector2(-swing, 0), Color("#455a64"), 15.0 * S)
			draw_line(feet + Vector2(0, -66.0 * S), feet + Vector2(-4.0 * S, -118.0 * S), Color("#2a9d8f"), 30.0 * S)
			draw_line(feet + Vector2(-4.0 * S, -112.0 * S), feet + Vector2(-34.0 * S, -78.0 * S + bob), Color("#2a9d8f"), 12.0 * S)
			draw_line(feet + Vector2(-4.0 * S, -112.0 * S), feet + Vector2(28.0 * S, -82.0 * S - bob), Color("#2a9d8f"), 12.0 * S)
			draw_circle(feet + Vector2(-6.0 * S, -140.0 * S), 19.0 * S, Color("#f2c49b"))
			draw_arc(feet + Vector2(-6.0 * S, -142.0 * S), 20.0 * S, PI, TAU, 16, Color("#5d4037"), 12.0 * S)
			rr(Rect2(feet + Vector2(16.0 * S, -104.0 * S), Vector2(30, 40) * S), col("accent2"), 6.0 * S)
	# Skater shadow + skater (blink while safe after a bail).
	var sh_h := clampf((ground_y() - skater_y) / (300.0 * S), 0.0, 1.0)
	draw_circle(Vector2(skater_x(), ground_y() + 12.0 * S), (52.0 - 24.0 * sh_h) * S, Color(0, 0, 0, 0.30 - 0.16 * sh_h))
	if safe_t <= 0.0 or safe_t > 3.0 or fmod(time * 9.0, 1.0) < 0.65:
		var ang := board_angle
		if bail_t > 0.0:
			ang = sin(bail_t * 9.0) * 0.5
		_draw_skater(Vector2(skater_x(), skater_y), 58.0 * S, ang, grinding)
	if grinding:
		chip(Rect2(W / 2.0 - 150.0 * S, top_y() + 70.0 * S, 300.0 * S, 52.0 * S), "GRIND +" + str(int(grind_pts)), 28.0)
	hud("SCORE  " + str(score), str(int(distance_m)) + " / " + str(int(finish_m)) + " m")
	var hearts := ""
	for i in 3:
		hearts += "●" if i < 3 - bails else "○"
	chip(Rect2(W - margin() - 238.0 * S, top_y(), 162.0 * S, 54.0 * S), hearts + "  BAILS", 24.0)
	# Progress bar.
	var pb := Rect2(margin(), bottom_y() - 34.0 * S, W * 0.42, 20.0 * S)
	rr(pb, Color(0, 0, 0, 0.35), 10.0 * S)
	rr(Rect2(pb.position + Vector2(3, 3) * S, Vector2((pb.size.x - 6.0 * S) * clampf(distance_m / finish_m, 0.0, 1.0), pb.size.y - 6.0 * S)), col("accent"), 8.0 * S)
	add_button("ollie", Rect2(W - margin() - 196.0 * S, bottom_y() - 104.0 * S, 196.0 * S, 88.0 * S), "OLLIE", col("accent"), Color.WHITE, 34.0)
	add_button("flip", Rect2(W - margin() - 196.0 * S, bottom_y() - 212.0 * S, 196.0 * S, 88.0 * S), "FLIP +150", Color("#9b5de5"), Color.WHITE, 30.0)
