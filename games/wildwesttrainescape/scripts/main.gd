extends "res://scripts/framework.gd"
# Wild West Train Escape — sprint across moving train roofs, leap gaps, slide under signals.

var runner_y: float = 0.0
var vy: float = 0.0
var grounded: bool = true
var jumping_hold: bool = false
var hold_t: float = 0.0
var slide_t: float = 0.0
var hearts: int = 3
var dist_m: float = 0.0
var dist_goal: float = 1050.0
var scroll: float = 0.0
var invuln_t: float = 0.0
var run_phase: float = 0.0
var cars: Array = [] # {x,len,col,kind,seed}
var obstacles: Array = [] # {x,kind} kind: signal/tower/dynamite (screen x, on a car)
var gold: Array = [] # {p,taken}
var next_spawn_x: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Wild West Train Escape",
		"tagline": "Leap the gaps, slide the signals, grab the gold!",
		"howto": "You're sprinting across the roofs of a speeding train with the sheriff's gold! Tap and hold the right side of the screen (or SPACE) to jump — hold longer to leap higher over the gaps between cars.\n\nTap the left side (or ▼) to slide under signal gantries and water-tower spouts. Jump over dynamite crates, and grab every gold sack you can.\n\nYou have three hearts. The train speeds up and the gaps widen the further you run — reach the distance goal to escape!",
		"seed": 8313, "sfx_base": 392.0,
		"music_notes": [220.0, 261.6, 329.6, 392.0, 329.6, 293.7],
		"palette": {"bg_top": Color("#f4a259"), "bg_bottom": Color("#bc4b51"), "accent": Color("#2a6f4e"), "accent2": Color("#ffd60a"), "panel": Color("#33231a")},
		"over_demo": "The train rolled on without you. The gold sacks jingle mockingly into the sunset.",
	}

func runner_x() -> float:
	return W * 0.30

func roof_y() -> float:
	return H * 0.60

func speed() -> float:
	return (360.0 + level * 34.0 + minf(dist_m * 0.045, 130.0)) * S

func game_start() -> void:
	runner_y = roof_y()
	vy = 0.0
	grounded = true
	jumping_hold = false
	slide_t = 0.0
	hearts = 3
	dist_m = 0.0
	dist_goal = 800.0 + level * 260.0
	scroll = 0.0
	invuln_t = 0.0
	cars.clear()
	obstacles.clear()
	gold.clear()
	# starting car under the runner, then generate ahead
	cars.append({"x": -200.0 * S, "len": 900.0 * S, "col": Color("#2a6f4e"), "kind": "box", "seed": 1.0})
	next_spawn_x = 700.0 * S
	while next_spawn_x < W + 700.0 * S:
		_spawn_car()
	set_hint("Hold right side to jump — tap left to slide!")

func _spawn_car() -> void:
	var gap := rng.randf_range(95.0, 150.0 + level * 16.0) * S
	var len := rng.randf_range(430.0, 640.0) * S
	var cols := [Color("#2a6f4e"), Color("#a63d2a"), Color("#31597f"), Color("#7a5a26"), Color("#5d4a7a")]
	var kinds := ["box", "tank", "flat", "box", "cattle"]
	var idx := rng.randi_range(0, cols.size() - 1)
	var car_x := next_spawn_x + gap
	cars.append({"x": car_x, "len": len, "col": cols[idx], "kind": kinds[idx], "seed": rng.randf() * TAU})
	# gold arc over the gap
	if rng.randf() < 0.8:
		for i in 3:
			var gx := next_spawn_x + gap * (0.25 + i * 0.25)
			var gy := roof_y() - (95.0 + sin(float(i) / 2.0 * PI) * 65.0) * S
			gold.append({"p": Vector2(gx, gy), "taken": false})
	# obstacle on this car, clear of the landing zone
	var roll := rng.randf()
	if roll < 0.42:
		obstacles.append({"x": car_x + len * rng.randf_range(0.45, 0.72), "kind": "signal" if rng.randf() < 0.6 else "tower"})
	elif roll < 0.68:
		obstacles.append({"x": car_x + len * rng.randf_range(0.42, 0.7), "kind": "dynamite"})
	if rng.randf() < 0.55:
		for i in 3:
			gold.append({"p": Vector2(car_x + len * (0.22 + i * 0.13), roof_y() - 52.0 * S), "taken": false})
	next_spawn_x = car_x + len

func _over_car(x: float) -> bool:
	for c in cars:
		if x >= float(c["x"]) and x <= float(c["x"]) + float(c["len"]):
			return true
	return false

func _start_jump() -> void:
	if grounded and slide_t <= 0.0:
		grounded = false
		vy = -760.0 * S
		jumping_hold = true
		hold_t = 0.0
		play_sfx("bounce", 1.15)
		burst(Vector2(runner_x(), runner_y), Color(0.9, 0.8, 0.65, 0.8), 8, 150.0)

func _start_slide() -> void:
	if grounded:
		slide_t = 0.62
		play_sfx("splash", 1.5)
	elif vy < 0.0:
		vy = 900.0 * S # slam down into a slide
		slide_t = 0.62

func _hurt(msg: String, at: Vector2) -> void:
	if invuln_t > 0.0:
		return
	hearts -= 1
	invuln_t = 1.4
	add_shake(11.0)
	play_sfx("hit", 0.85)
	burst(at, Color("#ff8a5c"), 18, 300.0)
	floater(at + Vector2(0, -70.0 * S), msg, Color("#ff9a9a"))

func game_update(delta: float) -> void:
	var sp := speed()
	scroll += sp * delta
	dist_m += sp * delta / (42.0 * S)
	invuln_t = maxf(0.0, invuln_t - delta)
	slide_t = maxf(0.0, slide_t - delta)
	run_phase += delta * (10.0 + sp / (60.0 * S))
	# world moves left
	for c in cars:
		c["x"] = float(c["x"]) - sp * delta
	next_spawn_x -= sp * delta
	cars = cars.filter(func(c): return float(c["x"]) + float(c["len"]) > -80.0 * S)
	while next_spawn_x < W + 700.0 * S:
		_spawn_car()
	for o in obstacles:
		o["x"] = float(o["x"]) - sp * delta
	obstacles = obstacles.filter(func(o): return float(o["x"]) > -120.0 * S)
	for g in gold:
		var p: Vector2 = g["p"]
		p.x -= sp * delta
		g["p"] = p
	gold = gold.filter(func(g): return Vector2(g["p"]).x > -70.0 * S and not bool(g["taken"]))
	# runner physics
	if jumping_hold:
		hold_t += delta
		if hold_t > 0.30:
			jumping_hold = false
	if not grounded:
		var grav := 2100.0 * S
		if jumping_hold and vy < 0.0:
			grav = 780.0 * S # holding stretches the jump
		vy += grav * delta
		runner_y += vy * delta
		if vy >= 0.0 and runner_y >= roof_y() and _over_car(runner_x()):
			runner_y = roof_y()
			vy = 0.0
			grounded = true
			jumping_hold = false
			play_sfx("bounce", 0.7)
			burst(Vector2(runner_x(), runner_y), Color(0.9, 0.8, 0.65, 0.8), 10, 170.0)
	else:
		if not _over_car(runner_x()):
			grounded = false
			vy = 40.0 * S
			slide_t = 0.0
	# fell between cars
	if runner_y > H * 0.94:
		hearts -= 1
		play_sfx("splash", 0.9)
		add_shake(12.0)
		if hearts <= 0:
			finish_game(false, "You tumbled off the train after " + str(int(dist_m)) + " m. So close to the border!")
			return
		floater(Vector2(runner_x(), H * 0.55), "OUCH! -1 ♥", Color("#ff9a9a"))
		# scramble back onto the next car
		runner_y = roof_y() - 30.0 * S
		vy = -420.0 * S
		grounded = false
		invuln_t = 1.6
		# guarantee a car to land on
		cars.append({"x": runner_x() - 60.0 * S, "len": 760.0 * S, "col": Color("#31597f"), "kind": "box", "seed": 3.0})
	# obstacles
	var rheight := 52.0 * S if slide_t > 0.0 else 112.0 * S
	var dead_o: Array = []
	for o in obstacles:
		var ox := float(o["x"])
		if absf(ox - runner_x()) > 46.0 * S:
			continue
		var kind := str(o["kind"])
		if invuln_t > 1.4:
			continue
		if kind == "dynamite":
			if runner_y > roof_y() - 58.0 * S:
				dead_o.append(o)
				_hurt("BOOM! -1 ♥", Vector2(ox, roof_y() - 40.0 * S))
				play_sfx("explode", 1.1)
		else:
			# overhead bar: head must be below roof-72
			if runner_y - rheight < roof_y() - 72.0 * S and runner_y > roof_y() - 190.0 * S:
				dead_o.append(o)
				_hurt("CLANG! -1 ♥", Vector2(ox, roof_y() - 110.0 * S))
				slide_t = 0.5
	for o in dead_o:
		obstacles.erase(o)
	# gold
	var chest := Vector2(runner_x(), runner_y - (30.0 if slide_t > 0.0 else 62.0) * S)
	for g in gold:
		if not bool(g["taken"]) and Vector2(g["p"]).distance_to(chest) < 56.0 * S:
			g["taken"] = true
			add_score(70)
			play_sfx("coin", rng.randf_range(1.05, 1.3))
			burst(Vector2(g["p"]), col("accent2"), 12, 230.0)
			floater(Vector2(g["p"]), "+70", col("accent2"))
	if hearts <= 0:
		finish_game(false, "Battered and bruised after " + str(int(dist_m)) + " m, the escape ends at the water tower.")
		return
	if dist_m >= dist_goal:
		add_score(hearts * 250 + 300)
		finish_game(true, "You leapt clear at the canyon bridge with the gold — " + str(int(dist_m)) + " m of rooftop sprinting!")

func game_press(p: Vector2) -> void:
	if p.x > W * 0.5:
		_start_jump()
	else:
		_start_slide()

func game_drag(_p: Vector2, rel: Vector2) -> void:
	if rel.y > 22.0 * S:
		_start_slide()

func game_release(_p: Vector2) -> void:
	jumping_hold = false

func game_key(k: int, pressed: bool) -> void:
	if pressed and (k == KEY_SPACE or k == KEY_UP or k == KEY_W):
		_start_jump()
	elif not pressed and (k == KEY_SPACE or k == KEY_UP or k == KEY_W):
		jumping_hold = false
	elif pressed and (k == KEY_DOWN or k == KEY_S):
		_start_slide()

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	if id == "jump":
		_start_jump()
		jumping_hold = false
		return true
	if id == "slide":
		_start_slide()
		return true
	return false

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#f4a259"))
	draw_circle(c + Vector2(r * 0.58, -r * 0.55), r * 0.26, Color("#fff3b0"))
	var mesa := PackedVector2Array([c + Vector2(-r * 1.02, r * 0.05), c + Vector2(-r * 0.7, -r * 0.42), c + Vector2(-r * 0.25, -r * 0.42), c + Vector2(-r * 0.05, r * 0.05)])
	draw_colored_polygon(mesa, Color("#b85c3a"))
	# two cars with a gap, runner leaping
	_draw_car(c.x - r * 1.05, r * 0.92, c.y + r * 0.18, Color("#2a6f4e"), "box", 1.0, r / 150.0)
	_draw_car(c.x + r * 0.28, r * 0.85, c.y + r * 0.18, Color("#a63d2a"), "tank", 2.0, r / 150.0)
	_draw_runner(Vector2(c.x + r * 0.08, c.y - r * 0.28), r / 105.0, "jump")
	for i in 3:
		_draw_gold(c + Vector2(-r * 0.22 + i * r * 0.3, -r * (0.52 + sin(float(i) / 2.0 * PI) * 0.16)), r / 130.0)

func _draw_gold(p: Vector2, sc: float) -> void:
	var bob := sin(time * 3.2 + p.x * 0.03) * 3.0 * sc
	var o := p + Vector2(0, bob)
	var sack := PackedVector2Array()
	for i in 10:
		var a := i * TAU / 10.0
		sack.append(o + Vector2(cos(a) * 21.0, sin(a) * 24.0 + 6.0) * sc)
	draw_colored_polygon(sack, Color("#c9a24b"))
	draw_colored_polygon(PackedVector2Array([o + Vector2(-10, -16) * sc, o + Vector2(10, -16) * sc, o + Vector2(5, -30) * sc, o + Vector2(-5, -30) * sc]), Color("#a9823a"))
	rr(Rect2(o + Vector2(-11, -19) * sc, Vector2(22, 8) * sc), Color("#7a5a26"), 4.0 * sc)
	text_center("$", o + Vector2(0, 8) * sc, 30.0 * sc, Color("#6e4f16"), 44.0 * sc)

func _draw_car(x: float, len: float, top: float, colr: Color, kind: String, seedv: float, u: float = -1.0) -> void:
	if u < 0.0:
		u = S
	var body_h := 118.0 * u
	if kind == "tank":
		rr(Rect2(x + 14.0 * u, top + 16.0 * u, len - 28.0 * u, 84.0 * u), colr, 42.0 * u, Color(0, 0, 0, 0.35), 3)
		rr(Rect2(x + len * 0.42, top - 6.0 * u, len * 0.16, 30.0 * u), colr.darkened(0.2), 10.0 * u)
		draw_line(Vector2(x + 30.0 * u, top + 44.0 * u), Vector2(x + len - 30.0 * u, top + 44.0 * u), Color(1, 1, 1, 0.35), 6.0 * u)
	elif kind == "flat":
		rr(Rect2(x, top + 62.0 * u, len, 40.0 * u), colr.darkened(0.15), 8.0 * u, Color(0, 0, 0, 0.35), 3)
		var n := int(len / (120.0 * u))
		for i in n:
			var cx := x + 24.0 * u + i * 118.0 * u
			if (i + int(seedv * 10.0)) % 2 == 0:
				rr(Rect2(cx, top - 2.0 * u, 88.0 * u, 66.0 * u), Color("#a9743f"), 7.0 * u, Color("#5d3a1a"), 3)
				draw_line(Vector2(cx, top - 2.0 * u), Vector2(cx + 88.0 * u, top + 64.0 * u), Color("#5d3a1a"), 4.0 * u)
				draw_line(Vector2(cx + 88.0 * u, top - 2.0 * u), Vector2(cx, top + 64.0 * u), Color("#5d3a1a"), 4.0 * u)
			else:
				rr(Rect2(cx + 14.0 * u, top + 2.0 * u, 56.0 * u, 62.0 * u), Color("#7a4a26"), 14.0 * u, Color("#4a2c14"), 3)
				draw_line(Vector2(cx + 14.0 * u, top + 22.0 * u), Vector2(cx + 70.0 * u, top + 22.0 * u), Color("#4a2c14"), 5.0 * u)
				draw_line(Vector2(cx + 14.0 * u, top + 46.0 * u), Vector2(cx + 70.0 * u, top + 46.0 * u), Color("#4a2c14"), 5.0 * u)
	else:
		rr(Rect2(x, top, len, body_h), colr, 10.0 * u, Color(0, 0, 0, 0.35), 3)
		rr(Rect2(x, top, len, 16.0 * u), colr.darkened(0.28), 8.0 * u)
		# sliding door + slats / windows
		rr(Rect2(x + len * 0.40, top + 26.0 * u, len * 0.20, body_h - 34.0 * u), colr.darkened(0.18), 6.0 * u, Color(0, 0, 0, 0.4), 3)
		if kind == "cattle":
			for i in 4:
				draw_line(Vector2(x + 18.0 * u, top + (34.0 + i * 20.0) * u), Vector2(x + len * 0.36, top + (34.0 + i * 20.0) * u), Color(0, 0, 0, 0.45), 7.0 * u)
				draw_line(Vector2(x + len * 0.64, top + (34.0 + i * 20.0) * u), Vector2(x + len - 18.0 * u, top + (34.0 + i * 20.0) * u), Color(0, 0, 0, 0.45), 7.0 * u)
		else:
			text_center("★ MSP ★", Vector2(x + len * 0.20, top + 62.0 * u), 30.0 * u, Color(1, 1, 1, 0.75), len * 0.36)
			text_center("GOLD LINE", Vector2(x + len * 0.80, top + 62.0 * u), 26.0 * u, Color(1, 1, 1, 0.75), len * 0.36)
	# chassis + wheels
	rr(Rect2(x + 8.0 * u, top + body_h - 4.0 * u, len - 16.0 * u, 16.0 * u), Color("#263238"), 6.0 * u)
	for wx in [x + 62.0 * u, x + 118.0 * u, x + len - 118.0 * u, x + len - 62.0 * u]:
		var wc := Vector2(wx, top + body_h + 26.0 * u)
		draw_circle(wc, 27.0 * u, Color("#1b2228"))
		draw_circle(wc, 19.0 * u, Color("#455a64"))
		for i in 3:
			var a := scroll / (27.0 * u) + i * TAU / 3.0
			draw_line(wc, wc + Vector2(cos(a), sin(a)) * 17.0 * u, Color("#cfd8dc"), 5.0 * u)
		draw_circle(wc, 6.0 * u, Color("#cfd8dc"))

func _draw_runner(feet: Vector2, sc: float, pose: String) -> void:
	var u := sc
	draw_circle(feet + Vector2(0, 4.0 * u), 34.0 * u, Color(0, 0, 0, 0.16))
	var hip := feet + Vector2(0, -58.0 * u)
	var shoulder := feet + Vector2(8.0 * u, -102.0 * u)
	if pose == "slide":
		hip = feet + Vector2(-16.0 * u, -26.0 * u)
		shoulder = feet + Vector2(-44.0 * u, -52.0 * u)
		draw_line(hip, feet + Vector2(52.0 * u, -8.0 * u), Color("#3e4a5a"), 17.0 * u)
		draw_line(hip, feet + Vector2(38.0 * u, -2.0 * u), Color("#33404e"), 17.0 * u)
		rr(Rect2(feet + Vector2(44.0, -18.0) * u, Vector2(28.0, 13.0) * u), Color("#4a2c14"), 5.0 * u)
		draw_line(shoulder, shoulder + Vector2(-34.0 * u, 26.0 * u), Color("#e8dcc4"), 15.0 * u)
	elif pose == "jump":
		draw_line(hip, hip + Vector2(30.0 * u, 26.0 * u), Color("#3e4a5a"), 17.0 * u)
		draw_line(hip + Vector2(30.0 * u, 26.0 * u), hip + Vector2(16.0 * u, 54.0 * u), Color("#3e4a5a"), 15.0 * u)
		draw_line(hip, hip + Vector2(-28.0 * u, 30.0 * u), Color("#33404e"), 17.0 * u)
		draw_line(hip + Vector2(-28.0 * u, 30.0 * u), hip + Vector2(-44.0 * u, 52.0 * u), Color("#33404e"), 15.0 * u)
		draw_line(shoulder, shoulder + Vector2(38.0 * u, -26.0 * u), Color("#e8dcc4"), 15.0 * u)
		draw_line(shoulder, shoulder + Vector2(-34.0 * u, 8.0 * u), Color("#e8dcc4"), 15.0 * u)
	else:
		var sw := sin(run_phase) * 34.0 * u
		var sw2 := sin(run_phase + PI) * 34.0 * u
		draw_line(hip, hip + Vector2(sw, 34.0 * u), Color("#3e4a5a"), 17.0 * u)
		draw_line(hip + Vector2(sw, 34.0 * u), feet + Vector2(sw * 1.25, 0), Color("#3e4a5a"), 15.0 * u)
		draw_line(hip, hip + Vector2(sw2, 34.0 * u), Color("#33404e"), 17.0 * u)
		draw_line(hip + Vector2(sw2, 34.0 * u), feet + Vector2(sw2 * 1.25, 0), Color("#33404e"), 15.0 * u)
		draw_line(shoulder, shoulder + Vector2(sw2 * 0.8, 38.0 * u), Color("#e8dcc4"), 15.0 * u)
		draw_line(shoulder, shoulder + Vector2(sw * 0.8, 38.0 * u), Color("#e8dcc4"), 15.0 * u)
	# torso + vest + flowing scarf
	draw_line(hip, shoulder, Color("#e8dcc4"), 30.0 * u)
	draw_line(hip + Vector2(-4.0 * u, -6.0 * u), shoulder + Vector2(-4.0 * u, 2.0 * u), Color("#7a4a26"), 16.0 * u)
	var scarf := PackedVector2Array([shoulder + Vector2(-6.0 * u, -8.0 * u), shoulder + Vector2(-58.0 * u, -16.0 * u + sin(time * 9.0) * 7.0 * u), shoulder + Vector2(-52.0 * u, 4.0 * u + sin(time * 9.0 + 1.0) * 7.0 * u), shoulder + Vector2(-4.0 * u, 4.0 * u)])
	draw_colored_polygon(scarf, col("accent"))
	# gold sack on back
	_draw_gold(hip + Vector2(-26.0 * u, -34.0 * u), u * 0.85)
	# head + hat
	var head := shoulder + Vector2(6.0 * u, -26.0 * u)
	draw_circle(head, 19.0 * u, Color("#e8b08a"))
	draw_circle(head + Vector2(8.0 * u, -3.0 * u), 3.0 * u, Color("#1b1b1b"))
	rr(Rect2(head + Vector2(-30.0, -20.0) * u, Vector2(60.0, 10.0) * u), Color("#6e4520"), 5.0 * u)
	rr(Rect2(head + Vector2(-18.0, -42.0) * u, Vector2(36.0, 24.0) * u), Color("#7a4a26"), 8.0 * u)

func _draw_obstacle(o: Dictionary) -> void:
	var ox := float(o["x"])
	var kind := str(o["kind"])
	if kind == "dynamite":
		rr(Rect2(ox - 34.0 * S, roof_y() - 52.0 * S, 68.0 * S, 52.0 * S), Color("#a9743f"), 7.0 * S, Color("#5d3a1a"), 3)
		text_center("TNT", Vector2(ox, roof_y() - 26.0 * S), 26.0 * S, Color("#7a1f1f"), 66.0 * S)
		for i in 3:
			var dx := ox + (i - 1) * 17.0 * S
			rr(Rect2(dx - 7.0 * S, roof_y() - 92.0 * S, 14.0 * S, 42.0 * S), Color("#d63a2e"), 6.0 * S)
		var fuse := Vector2(ox, roof_y() - 96.0 * S)
		draw_line(fuse, fuse + Vector2(12.0 * S, -16.0 * S), Color("#333333"), 3.5 * S)
		draw_circle(fuse + Vector2(14.0 * S, -18.0 * S), (5.0 + 2.5 * sin(time * 16.0)) * S, Color("#ffd60a"))
	elif kind == "signal":
		draw_line(Vector2(ox + 52.0 * S, roof_y()), Vector2(ox + 52.0 * S, roof_y() - 196.0 * S), Color("#37474f"), 11.0 * S)
		draw_line(Vector2(ox - 58.0 * S, roof_y() - 188.0 * S), Vector2(ox + 58.0 * S, roof_y() - 188.0 * S), Color("#37474f"), 11.0 * S)
		rr(Rect2(ox - 58.0 * S, roof_y() - 150.0 * S, 116.0 * S, 62.0 * S), Color("#263238"), 12.0 * S, Color(1, 1, 1, 0.4), 3)
		for i in 3:
			var on := int(time * 2.2) % 3 == i
			var lc: Color = [Color("#ff4757"), Color("#ffb703"), Color("#2ee66b")][i]
			draw_circle(Vector2(ox + (i - 1) * 36.0 * S, roof_y() - 119.0 * S), 15.0 * S, lc if on else Color(lc, 0.28))
		draw_line(Vector2(ox, roof_y() - 188.0 * S), Vector2(ox, roof_y() - 150.0 * S), Color("#37474f"), 8.0 * S)
	else: # water tower spout
		draw_line(Vector2(ox + 66.0 * S, roof_y() + 130.0 * S), Vector2(ox + 40.0 * S, roof_y() - 210.0 * S), Color("#5d3a1a"), 12.0 * S)
		draw_line(Vector2(ox + 120.0 * S, roof_y() + 130.0 * S), Vector2(ox + 96.0 * S, roof_y() - 210.0 * S), Color("#5d3a1a"), 12.0 * S)
		rr(Rect2(ox - 6.0 * S, roof_y() - 292.0 * S, 150.0 * S, 92.0 * S), Color("#8a5a33"), 16.0 * S, Color("#5d3a1a"), 3)
		var cone := PackedVector2Array([Vector2(ox - 16.0 * S, roof_y() - 288.0 * S), Vector2(ox + 154.0 * S, roof_y() - 288.0 * S), Vector2(ox + 69.0 * S, roof_y() - 344.0 * S)])
		draw_colored_polygon(cone, Color("#6e4520"))
		# hanging spout the runner must slide under
		draw_line(Vector2(ox + 30.0 * S, roof_y() - 200.0 * S), Vector2(ox - 16.0 * S, roof_y() - 96.0 * S), Color("#455a64"), 17.0 * S)
		rr(Rect2(ox - 52.0 * S, roof_y() - 112.0 * S, 72.0 * S, 34.0 * S), Color("#546e7a"), 10.0 * S, Color("#263238"), 3)
		for i in 3:
			var dy := fmod(time * 160.0 * S + i * 26.0 * S, 78.0 * S)
			draw_circle(Vector2(ox - 40.0 * S, roof_y() - 74.0 * S + dy), 4.5 * S, Color(0.55, 0.85, 1.0, 0.8))

func setup_demo() -> void:
	score = 1240
	dist_m = 460.0
	hearts = 3
	invuln_t = 6.0
	runner_y = roof_y() - 118.0 * S
	vy = -180.0 * S
	grounded = false
	cars = [
		{"x": -260.0 * S, "len": 560.0 * S, "col": Color("#2a6f4e"), "kind": "box", "seed": 1.0},
		{"x": runner_x() + 130.0 * S, "len": 2600.0 * S, "col": Color("#a63d2a"), "kind": "cattle", "seed": 2.0},
	]
	next_spawn_x = runner_x() + 2730.0 * S
	obstacles = [{"x": W * 0.78, "kind": "signal"}]
	gold.clear()
	for i in 3:
		gold.append({"p": Vector2(runner_x() + (i - 1) * 92.0 * S, roof_y() - (150.0 + sin(float(i) / 2.0 * PI) * 55.0) * S), "taken": false})

func game_draw() -> void:
	# mesas + sun (slow parallax)
	draw_circle(Vector2(W * 0.86, H * 0.20), 54.0 * S, Color(1, 0.95, 0.7, 0.5))
	draw_circle(Vector2(W * 0.86, H * 0.20), 38.0 * S, Color("#fff3b0"))
	for layer in 2:
		var par := 0.18 + layer * 0.22
		var base_y := H * (0.56 + layer * 0.07)
		var seg := 460.0 * S
		var first := int(scroll * par / seg) - 1
		for i in range(first, first + int(W / seg) + 3):
			var r := RandomNumberGenerator.new()
			r.seed = i * 6151 + layer * 977
			var x := i * seg - scroll * par + r.randf_range(0.0, 80.0) * S
			var mw := r.randf_range(240.0, 360.0) * S
			var mh := r.randf_range(90.0, 150.0) * S * (1.0 - layer * 0.25)
			var mesa := PackedVector2Array([Vector2(x, base_y), Vector2(x + mw * 0.22, base_y - mh), Vector2(x + mw * 0.78, base_y - mh), Vector2(x + mw, base_y)])
			draw_colored_polygon(mesa, Color("#c96f4a") if layer == 0 else Color("#a85438"))
	# desert floor + track
	draw_rect(Rect2(0, roof_y() + 150.0 * S, W, H - roof_y() - 150.0 * S), Color("#d98e4a"))
	var rail_y := roof_y() + 168.0 * S
	for i in range(-1, int(W / (64.0 * S)) + 2):
		var sx := i * 64.0 * S - fmod(scroll, 64.0 * S)
		rr(Rect2(sx, rail_y + 8.0 * S, 40.0 * S, 12.0 * S), Color("#6e4520"), 4.0 * S)
	draw_rect(Rect2(0, rail_y, W, 7.0 * S), Color("#90a4ae"))
	draw_rect(Rect2(0, rail_y + 22.0 * S, W, 7.0 * S), Color("#78909c"))
	# telegraph poles whipping past
	var pole_seg := 420.0 * S
	var pfirst := int(scroll / pole_seg) - 1
	for i in range(pfirst, pfirst + int(W / pole_seg) + 3):
		var px := i * pole_seg - scroll
		draw_line(Vector2(px, rail_y + 30.0 * S), Vector2(px, rail_y - 190.0 * S), Color("#5d3a1a"), 9.0 * S)
		draw_line(Vector2(px - 42.0 * S, rail_y - 172.0 * S), Vector2(px + 42.0 * S, rail_y - 172.0 * S), Color("#5d3a1a"), 8.0 * S)
	for c in cars:
		_draw_car(float(c["x"]), float(c["len"]), roof_y(), Color(c["col"]), str(c["kind"]), float(c["seed"]))
	for o in obstacles:
		_draw_obstacle(o)
	for g in gold:
		if not bool(g["taken"]):
			_draw_gold(Vector2(g["p"]), S)
	var blink := invuln_t > 0.0 and invuln_t < 1.4 and int(time * 14.0) % 2 == 0
	if not blink:
		var pose := "run"
		if slide_t > 0.0 and grounded:
			pose = "slide"
		elif not grounded:
			pose = "jump"
		_draw_runner(Vector2(runner_x(), runner_y), S, pose)
	# HUD
	hud("SCORE  " + str(score), str(int(dist_m)) + " / " + str(int(dist_goal)) + " m")
	var hearts_str := ""
	for i in 3:
		hearts_str += "♥" if i < hearts else "♡"
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), hearts_str, 30.0)
	var prog := clampf(dist_m / maxf(dist_goal, 1.0), 0.0, 1.0)
	var pb := Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 22.0 * S)
	rr(pb, Color(0, 0, 0, 0.45), 11.0 * S)
	rr(Rect2(pb.position + Vector2(3, 3) * S, Vector2((pb.size.x - 6.0 * S) * prog, pb.size.y - 6.0 * S)), col("accent2"), 9.0 * S)
	add_button("slide", Rect2(margin(), bottom_y() - 92.0 * S, 210.0 * S, 80.0 * S), "▼ SLIDE", Color(0, 0, 0, 0.45), Color.WHITE, 32.0)
	add_button("jump", Rect2(W - margin() - 210.0 * S, bottom_y() - 92.0 * S, 210.0 * S, 80.0 * S), "▲ JUMP", col("accent"), Color.WHITE, 32.0)
