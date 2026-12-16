extends "res://scripts/framework.gd"
# City Traffic Control — flip the lights, keep four streams of traffic flowing safely.

const CAR_COLORS := [Color("#ef476f"), Color("#118ab2"), Color("#ffd166"), Color("#06d6a0"), Color("#9b5de5"), Color("#ff8a3d"), Color("#e8eef5"), Color("#2ec4b6")]

var cars: Array = [] # {p,dir,speed,cruise,color,kind,passed,entered}
var phase: int = 0 # 0 NS green, 1 NS yellow, 2 EW green, 3 EW yellow
var phase_t: float = 0.0
var spawn_t: float = 0.0
var lives: int = 3
var through: int = 0
var quota: int = 18
var ended: bool = false
var crash_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "City Traffic Control",
		"tagline": "Flip the lights. Keep the city moving. No crashes!",
		"howto": "Tap SWITCH LIGHTS (or press Space, or tap a traffic light) to change which direction has green. Cars stop at red lights and queue behind each other.\n\nGuide the quota of cars through the junction. If two cars collide you lose a life — watch for queues blocking the middle!",
		"seed": 2424, "sfx_base": 440.0,
		"music_notes": [329.6, 392.0, 440.0, 392.0, 523.3, 440.0],
		"palette": {"bg_top": Color("#2b3a55"), "bg_bottom": Color("#43597d"), "accent": Color("#06d6a0"), "accent2": Color("#ffd166"), "panel": Color("#24344f")},
	}

func centre() -> Vector2:
	return Vector2(W * 0.5, H * 0.52)

func road_half() -> float:
	return 118.0 * S

func lane_off() -> float:
	return 56.0 * S

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#5b7fa6"))
	draw_rect(Rect2(c + Vector2(-r, -r * 0.34), Vector2(r * 2.0, r * 0.68)), Color("#333a45"))
	draw_rect(Rect2(c + Vector2(-r * 0.34, -r), Vector2(r * 0.68, r * 2.0)), Color("#333a45"))
	_draw_car(c + Vector2(-r * 0.55, r * 0.18), Vector2(1, 0), CAR_COLORS[0], 0, r / 110.0)
	_draw_car(c + Vector2(r * 0.18, -r * 0.55), Vector2(0, 1), CAR_COLORS[2], 1, r / 110.0)
	_draw_light(c + Vector2(r * 0.62, r * 0.58), true, r / 110.0)

func game_start() -> void:
	cars.clear()
	phase = 0
	phase_t = 0.0
	spawn_t = 0.3
	lives = 3
	through = 0
	quota = 14 + level * 5
	ended = false
	crash_t = 0.0
	_spawn_car(0)
	_spawn_car(2)
	set_hint("Tap SWITCH to change the lights")

func _ns_green() -> bool:
	return phase == 0

func _ew_green() -> bool:
	return phase == 2

func switch_lights() -> void:
	if ended or phase == 1 or phase == 3:
		return
	phase = 1 if phase == 0 else 3
	phase_t = 0.0
	play_sfx("click", 1.2)

func game_button(id: String) -> bool:
	if id == "switch":
		switch_lights()
		return true
	return false

func game_press(pos: Vector2) -> void:
	# Tapping anywhere near a corner light also switches.
	var c := centre()
	var rh := road_half()
	for corner in [c + Vector2(-rh - 44.0 * S, -rh - 44.0 * S), c + Vector2(rh + 44.0 * S, -rh - 44.0 * S), c + Vector2(-rh - 44.0 * S, rh + 44.0 * S), c + Vector2(rh + 44.0 * S, rh + 44.0 * S)]:
		if pos.distance_to(corner) < 78.0 * S:
			switch_lights()
			return

func game_key(k: int, pressed: bool) -> void:
	if pressed and (k == KEY_SPACE or k == KEY_ENTER or k == KEY_T):
		switch_lights()

func _spawn_car(from_dir: int) -> void:
	# from_dir: 0 north heading south, 1 south heading north, 2 west heading east, 3 east heading west
	var c := centre()
	var lo := lane_off()
	var p := Vector2.ZERO
	var dir := Vector2.ZERO
	match from_dir:
		0:
			p = Vector2(c.x - lo, -70.0 * S)
			dir = Vector2(0, 1)
		1:
			p = Vector2(c.x + lo, H + 70.0 * S)
			dir = Vector2(0, -1)
		2:
			p = Vector2(-80.0 * S, c.y + lo)
			dir = Vector2(1, 0)
		_:
			p = Vector2(W + 80.0 * S, c.y - lo)
			dir = Vector2(-1, 0)
	for car in cars:
		if Vector2(car["dir"]) == dir and Vector2(car["p"]).distance_to(p) < 150.0 * S:
			return
	cars.append({
		"p": p, "dir": dir, "speed": 0.0,
		"cruise": (168.0 + level * 13.0) * S * rng.randf_range(0.88, 1.14),
		"color": CAR_COLORS[rng.randi_range(0, CAR_COLORS.size() - 1)],
		"kind": rng.randi_range(0, 2), "counted": false,
	})

func _stop_distance(car: Dictionary) -> float:
	# Distance along dir to the stop line; INF-ish if green or already entered.
	var c := centre()
	var rh := road_half()
	var p: Vector2 = car["p"]
	var dir: Vector2 = car["dir"]
	var vertical: bool = dir.y != 0.0
	var green: bool = _ns_green() if vertical else _ew_green()
	var yellow: bool = (phase == 1) if vertical else (phase == 3)
	if green:
		return 99999.0
	# Position relative to junction centre along travel direction.
	var along: float = (p - c).dot(dir)
	var stop_along := -rh - 52.0 * S
	if along > stop_along + 6.0 * S:
		return 99999.0 # already committed / inside
	if yellow and stop_along - along < 130.0 * S:
		return 99999.0 # too close to stop safely, proceed
	return stop_along - along

func game_update(delta: float) -> void:
	if crash_t > 0.0:
		crash_t -= delta
	# Light phases
	if phase == 1 or phase == 3:
		phase_t += delta
		if phase_t >= 0.85:
			phase = 2 if phase == 1 else 0
			phase_t = 0.0
			play_sfx("pop", 1.1)
	# Spawning
	spawn_t -= delta
	if spawn_t <= 0.0 and not ended:
		spawn_t = maxf(0.85, 2.15 - level * 0.18 - through * 0.012) * rng.randf_range(0.75, 1.25)
		_spawn_car(rng.randi_range(0, 3))
	# Movement with queueing
	for i in cars.size():
		var car: Dictionary = cars[i]
		var p: Vector2 = car["p"]
		var dir: Vector2 = car["dir"]
		var target: float = float(car["cruise"])
		var obstacle := _stop_distance(car)
		# Car ahead in same lane
		for j in cars.size():
			if j == i:
				continue
			var other: Dictionary = cars[j]
			if Vector2(other["dir"]) != dir:
				continue
			var rel: Vector2 = Vector2(other["p"]) - p
			var ahead: float = rel.dot(dir)
			var side: float = absf(rel.dot(Vector2(-dir.y, dir.x)))
			if ahead > 0.0 and side < 30.0 * S:
				obstacle = minf(obstacle, ahead - 104.0 * S)
		if obstacle < 170.0 * S:
			target = minf(target, maxf(0.0, obstacle) * 1.9)
		var speed: float = float(car["speed"])
		if speed < target:
			speed = minf(target, speed + 260.0 * S * delta)
		else:
			speed = maxf(target, speed - 520.0 * S * delta)
		car["speed"] = speed
		car["p"] = p + dir * speed * delta
	# Count + remove exited cars
	var c := centre()
	var keep: Array = []
	for car in cars:
		var p: Vector2 = car["p"]
		var along: float = (p - c).dot(Vector2(car["dir"]))
		if not bool(car["counted"]) and along > road_half() + 60.0 * S:
			car["counted"] = true
			through += 1
			add_score(15)
			play_sfx("coin", 1.25)
			floater(p, "+15", col("accent2"))
			if through >= quota and not ended:
				ended = true
				var bonus := lives * 80
				add_score(bonus)
				finish_game(true, "Quota through with " + str(lives) + " lives left! Bonus +" + str(bonus) + ".", "Traffic Flowing!")
		if p.x > -150.0 * S and p.x < W + 150.0 * S and p.y > -150.0 * S and p.y < H + 150.0 * S:
			keep.append(car)
	cars = keep
	# Collisions (only matter inside/near the junction box)
	if crash_t <= 0.0 and not ended:
		for i in cars.size():
			for j in range(i + 1, cars.size()):
				var a: Dictionary = cars[i]
				var b: Dictionary = cars[j]
				if Vector2(a["dir"]) == Vector2(b["dir"]) or Vector2(a["dir"]) == -Vector2(b["dir"]):
					continue
				var pa: Vector2 = a["p"]
				var pb: Vector2 = b["p"]
				if absf(pa.x - c.x) > road_half() + 40.0 * S or absf(pb.x - c.x) > road_half() + 40.0 * S:
					continue
				if absf(pa.y - c.y) > road_half() + 40.0 * S or absf(pb.y - c.y) > road_half() + 40.0 * S:
					continue
				if pa.distance_to(pb) < 62.0 * S:
					_crash(i, j)
					return

func _crash(i: int, j: int) -> void:
	var mid: Vector2 = (Vector2(cars[i]["p"]) + Vector2(cars[j]["p"])) / 2.0
	lives -= 1
	crash_t = 1.4
	play_sfx("explode", 1.0)
	add_shake(11.0)
	burst(mid, Color("#ff8a3d"), 26, 340.0)
	burst(mid, Color("#ffd166"), 16, 260.0)
	floater(mid + Vector2(0, -60.0 * S), "CRASH!", Color("#ff8fab"))
	var idx := [i, j]
	idx.sort()
	idx.reverse()
	for k in idx:
		cars.remove_at(k)
	if lives <= 0 and not ended:
		ended = true
		finish_game(false, "Three crashes shut the junction down. You guided " + str(through) + " of " + str(quota) + " cars through.", "Gridlock!")

func setup_demo() -> void:
	score = 270
	through = 11
	lives = 3
	phase = 2
	var c := centre()
	var lo := lane_off()
	cars.clear()
	var demo := [
		[Vector2(c.x - lo, c.y - 300.0 * S), Vector2(0, 1), 0, 0],
		[Vector2(c.x - lo, c.y - 430.0 * S), Vector2(0, 1), 3, 1],
		[Vector2(c.x + lo, c.y + 320.0 * S), Vector2(0, -1), 1, 2],
		[Vector2(c.x - 330.0 * S, c.y + lo), Vector2(1, 0), 2, 0],
		[Vector2(c.x - 60.0 * S, c.y + lo), Vector2(1, 0), 4, 1],
		[Vector2(c.x + 300.0 * S, c.y - lo), Vector2(-1, 0), 5, 2],
		[Vector2(c.x + 470.0 * S, c.y - lo), Vector2(-1, 0), 6, 0],
	]
	for d in demo:
		cars.append({"p": d[0], "dir": d[1], "speed": 150.0 * S, "cruise": 190.0 * S, "color": CAR_COLORS[int(d[2])], "kind": int(d[3]), "counted": false})

func _draw_car(p: Vector2, dir: Vector2, color: Color, kind: int, sc: float) -> void:
	var ang := dir.angle()
	var length := (92.0 if kind != 2 else 108.0) * sc
	var width := 48.0 * sc
	var fwd := dir
	var side := Vector2(-dir.y, dir.x)
	# shadow
	draw_circle(p + Vector2(4, 7) * sc, length * 0.42, Color(0, 0, 0, 0.2))
	# body as rotated rect via polygon
	var pts := PackedVector2Array()
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		pts.append(p + (fwd * c.x * length + side * c.y * width))
	draw_colored_polygon(pts, color)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), color.darkened(0.3), 3.0 * sc)
	# cabin / windows
	var cab := PackedVector2Array()
	var cab_len := length * (0.46 if kind == 0 else 0.58)
	var cab_off := -length * 0.04 if kind != 2 else -length * 0.16
	for c in [Vector2(-0.5, -0.42), Vector2(0.5, -0.42), Vector2(0.5, 0.42), Vector2(-0.5, 0.42)]:
		cab.append(p + fwd * (cab_off + c.x * cab_len) + side * c.y * width)
	draw_colored_polygon(cab, Color("#bfe6f5"))
	draw_polyline(PackedVector2Array([cab[0], cab[1], cab[2], cab[3], cab[0]]), color.darkened(0.25), 3.0 * sc)
	if kind == 2: # pickup bed
		var bed := PackedVector2Array()
		for c in [Vector2(0.08, -0.42), Vector2(0.48, -0.42), Vector2(0.48, 0.42), Vector2(0.08, 0.42)]:
			bed.append(p + fwd * c.x * length + side * c.y * width)
		draw_colored_polygon(bed, color.darkened(0.18))
	# stripe + lights
	draw_line(p - fwd * length * 0.48, p + fwd * length * 0.48, Color(1, 1, 1, 0.35), 6.0 * sc)
	for sgn in [-1.0, 1.0]:
		draw_circle(p + fwd * length * 0.5 + side * sgn * width * 0.32, 6.0 * sc, Color("#fff3b0"))
		draw_circle(p - fwd * length * 0.5 + side * sgn * width * 0.32, 5.5 * sc, Color("#e63946"))
	# wheels
	for fx in [-0.32, 0.32]:
		for sgn in [-1.0, 1.0]:
			draw_circle(p + fwd * fx * length + side * sgn * width * 0.5, 9.0 * sc, Color("#1c2027"))
			draw_circle(p + fwd * fx * length + side * sgn * width * 0.5, 3.5 * sc, Color("#9aa7b8"))

func _draw_light(p: Vector2, green: bool, sc: float) -> void:
	var yellow := false
	# caller decides colour via green flag; yellow handled in main draw
	rr(Rect2(p - Vector2(17, 46) * sc, Vector2(34, 92) * sc), Color("#20242b"), 12.0 * sc, Color(1, 1, 1, 0.35), 2)
	draw_circle(p + Vector2(0, -28) * sc, 11.0 * sc, Color("#e63946") if not green else Color(0.45, 0.16, 0.18))
	draw_circle(p, 11.0 * sc, Color("#ffd166") if yellow else Color(0.45, 0.38, 0.16))
	draw_circle(p + Vector2(0, 28) * sc, 11.0 * sc, Color("#2ee66b") if green else Color(0.14, 0.4, 0.24))

func _draw_light_state(p: Vector2, state_col: int) -> void:
	# state_col: 0 red, 1 yellow, 2 green
	rr(Rect2(p - Vector2(18, 50) * S, Vector2(36, 100) * S), Color("#20242b"), 12.0 * S, Color(1, 1, 1, 0.4), 2)
	draw_circle(p + Vector2(0, -31) * S, 12.0 * S, Color("#e63946") if state_col == 0 else Color(0.45, 0.16, 0.18))
	draw_circle(p, 12.0 * S, Color("#ffd166") if state_col == 1 else Color(0.45, 0.38, 0.16))
	draw_circle(p + Vector2(0, 31) * S, 12.0 * S, Color("#2ee66b") if state_col == 2 else Color(0.14, 0.4, 0.24))
	if state_col == 2:
		draw_arc(p + Vector2(0, 31) * S, 19.0 * S, 0, TAU, 22, Color(0.18, 0.9, 0.42, 0.55), 3.0 * S)

func _draw_buildings() -> void:
	var c := centre()
	var rh := road_half()
	var r := RandomNumberGenerator.new()
	r.seed = 314
	var quads := [
		Rect2(0, 0, c.x - rh - 26.0 * S, c.y - rh - 26.0 * S),
		Rect2(c.x + rh + 26.0 * S, 0, W - c.x - rh - 26.0 * S, c.y - rh - 26.0 * S),
		Rect2(0, c.y + rh + 26.0 * S, c.x - rh - 26.0 * S, H - c.y - rh - 26.0 * S),
		Rect2(c.x + rh + 26.0 * S, c.y + rh + 26.0 * S, W - c.x - rh - 26.0 * S, H - c.y - rh - 26.0 * S),
	]
	var wall_cols := [Color("#8a6fa8"), Color("#5b8a9e"), Color("#b87a5a"), Color("#6a9e7a"), Color("#7a7fb8")]
	for q in quads:
		# pavement + grass
		draw_rect(q, Color("#7fae6d"))
		var cols := maxi(1, int(q.size.x / (150.0 * S)))
		var rows := maxi(1, int(q.size.y / (130.0 * S)))
		for ix in cols:
			for iy in rows:
				var bw: float = q.size.x / float(cols)
				var bh: float = q.size.y / float(rows)
				var rect := Rect2(q.position + Vector2(float(ix) * bw, float(iy) * bh), Vector2(bw, bh)).grow(-16.0 * S)
				if rect.size.x < 40.0 * S or rect.size.y < 40.0 * S:
					continue
				var wc: Color = wall_cols[r.randi_range(0, wall_cols.size() - 1)]
				rr(rect, wc, 10.0 * S, Color(0, 0, 0, 0.25), 2)
				rr(Rect2(rect.position, Vector2(rect.size.x, 16.0 * S)), wc.darkened(0.3), 8.0 * S)
				var win_cols := maxi(2, int(rect.size.x / (42.0 * S)))
				var win_rows := maxi(1, int((rect.size.y - 24.0 * S) / (40.0 * S)))
				for wx in win_cols:
					for wy in win_rows:
						var wp := rect.position + Vector2(16.0 * S + float(wx) * 42.0 * S, 30.0 * S + float(wy) * 40.0 * S)
						if wp.x + 24.0 * S < rect.end.x and wp.y + 26.0 * S < rect.end.y:
							var lit: bool = r.randf() < 0.4
							rr(Rect2(wp, Vector2(24, 26) * S), Color("#ffe9a8") if lit else Color("#cfe8f5"), 4.0 * S)
		# trees in quadrant corners
		for t in 3:
			var tp: Vector2 = q.position + Vector2(r.randf() * q.size.x, r.randf() * q.size.y)
			draw_circle(tp + Vector2(3, 5) * S, 24.0 * S, Color(0, 0, 0, 0.15))
			draw_circle(tp, 25.0 * S, Color("#2e7d46"))
			draw_circle(tp + Vector2(-9, -9) * S, 16.0 * S, Color("#37b75c"))

func game_draw() -> void:
	var c := centre()
	var rh := road_half()
	_draw_buildings()
	# Roads
	draw_rect(Rect2(c.x - rh - 14.0 * S, 0, (rh + 14.0 * S) * 2.0, H), Color("#a8b2bd"))
	draw_rect(Rect2(0, c.y - rh - 14.0 * S, W, (rh + 14.0 * S) * 2.0), Color("#a8b2bd"))
	draw_rect(Rect2(c.x - rh, 0, rh * 2.0, H), Color("#333a45"))
	draw_rect(Rect2(0, c.y - rh, W, rh * 2.0), Color("#333a45"))
	# Centre dashes (skip junction)
	var y := 14.0 * S
	while y < H - 30.0 * S:
		if absf(y - c.y) > rh + 26.0 * S:
			rr(Rect2(c.x - 4.0 * S, y, 8.0 * S, 34.0 * S), Color("#ffd166"), 4.0 * S)
		y += 58.0 * S
	var x := 14.0 * S
	while x < W - 30.0 * S:
		if absf(x - c.x) > rh + 26.0 * S:
			rr(Rect2(x, c.y - 4.0 * S, 34.0 * S, 8.0 * S), Color("#ffd166"), 4.0 * S)
		x += 58.0 * S
	# Crosswalks + stop lines
	for sgn in [-1.0, 1.0]:
		for i in 6:
			var off := -rh + 18.0 * S + float(i) * (rh * 2.0 - 36.0 * S) / 5.0
			rr(Rect2(c.x + off - 13.0 * S, c.y + sgn * (rh + 8.0 * S) - 10.0 * S, 26.0 * S, 20.0 * S), Color(1, 1, 1, 0.85), 3.0 * S)
			rr(Rect2(c.x + sgn * (rh + 8.0 * S) - 10.0 * S, c.y + off - 13.0 * S, 20.0 * S, 26.0 * S), Color(1, 1, 1, 0.85), 3.0 * S)
	# Direction arrows on approaches
	_draw_arrow(Vector2(c.x - lane_off(), c.y - rh - 110.0 * S), Vector2(0, 1))
	_draw_arrow(Vector2(c.x + lane_off(), c.y + rh + 110.0 * S), Vector2(0, -1))
	_draw_arrow(Vector2(c.x - rh - 120.0 * S, c.y + lane_off()), Vector2(1, 0))
	_draw_arrow(Vector2(c.x + rh + 120.0 * S, c.y - lane_off()), Vector2(-1, 0))
	# Cars
	for car in cars:
		_draw_car(Vector2(car["p"]), Vector2(car["dir"]), Color(car["color"]), int(car["kind"]), S)
	# Traffic lights at corners: NS pair + EW pair
	var ns_state := 2 if phase == 0 else (1 if phase == 1 else 0)
	var ew_state := 2 if phase == 2 else (1 if phase == 3 else 0)
	_draw_light_state(c + Vector2(-rh - 44.0 * S, -rh - 44.0 * S), ns_state)
	_draw_light_state(c + Vector2(rh + 44.0 * S, rh + 44.0 * S), ns_state)
	_draw_light_state(c + Vector2(rh + 44.0 * S, -rh - 44.0 * S), ew_state)
	_draw_light_state(c + Vector2(-rh - 44.0 * S, rh + 44.0 * S), ew_state)
	chip(Rect2(c + Vector2(-rh - 88.0 * S, -rh - 132.0 * S), Vector2(88.0 * S, 40.0 * S)), "N-S", 23.0)
	chip(Rect2(c + Vector2(rh + 0.0 * S, -rh - 132.0 * S), Vector2(88.0 * S, 40.0 * S)), "E-W", 23.0)
	# HUD + switch button
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 330.0 * S, top_y(), 252.0 * S, 54.0 * S), "THROUGH  " + str(through) + "/" + str(quota), 25.0)
	for i in 3:
		var hx := margin() + 36.0 * S + float(i) * 52.0 * S
		var hy := top_y() + 84.0 * S
		var hc := Color("#ef476f") if i < lives else Color(1, 1, 1, 0.25)
		draw_circle(Vector2(hx - 10.0 * S, hy), 12.0 * S, hc)
		draw_circle(Vector2(hx + 10.0 * S, hy), 12.0 * S, hc)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 21.0 * S, hy + 6.0 * S), Vector2(hx + 21.0 * S, hy + 6.0 * S), Vector2(hx, hy + 32.0 * S)]), hc)
	var flow_text := "N-S FLOWING" if phase == 0 else ("E-W FLOWING" if phase == 2 else "CHANGING...")
	chip(Rect2(W / 2.0 - 130.0 * S, bottom_y() - 150.0 * S, 260.0 * S, 48.0 * S), flow_text, 25.0)
	add_button("switch", Rect2(W / 2.0 - 190.0 * S, bottom_y() - 92.0 * S, 380.0 * S, 80.0 * S), "SWITCH LIGHTS", col("accent") if phase == 0 or phase == 2 else Color(0.4, 0.45, 0.5), Color.WHITE, 34.0)

func _draw_arrow(p: Vector2, dir: Vector2) -> void:
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([
		p + dir * 34.0 * S,
		p - dir * 6.0 * S + side * 20.0 * S,
		p - dir * 6.0 * S + side * 8.0 * S,
		p - dir * 34.0 * S + side * 8.0 * S,
		p - dir * 34.0 * S - side * 8.0 * S,
		p - dir * 6.0 * S - side * 8.0 * S,
		p - dir * 6.0 * S - side * 20.0 * S,
	])
	draw_colored_polygon(pts, Color(1, 1, 1, 0.5))
