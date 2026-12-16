extends "res://scripts/framework.gd"
# Monster Truck Crush — throttle, tilt, crush car rows, backflip for bonus.

var world_x: float = 0.0
var speed: float = 0.0
var truck_y: float = 0.0
var vy: float = 0.0
var grounded: bool = true
var angle: float = 0.0
var ang_vel: float = 0.0
var air_rot: float = 0.0
var throttle: bool = false
var brake: bool = false
var tilt: float = 0.0
var fuel: float = 75.0
var crushed: int = 0
var target_crush: int = 18
var cars: Array = [] # {x, color, squash, counted}
var cans: Array = [] # {x, taken}
var spawn_x: float = 0.0
var safe_t: float = 0.0
var roof_t: float = 0.0
var susp: float = 0.0
var wheel_spin: float = 0.0
var flips: int = 0

const CAR_COLORS := [Color("#e63946"), Color("#ffb703"), Color("#2a9d8f"), Color("#9b5de5"), Color("#f4f1de"), Color("#ff7b00"), Color("#4cc9f0")]

func config() -> Dictionary:
	return {
		"title": "Monster Truck Crush",
		"tagline": "Big wheels. Bigger air. Flatten everything!",
		"howto": "Hold GAS (right side or D) to throttle, BRAKE (left side or A) to slow down.\n\nIn the air the same sides tilt the truck — land a full backflip for a huge bonus, but never land on the roof!\n\nCrush the target number of cars before the fuel runs out. Grab red fuel cans for extra time.",
		"seed": 5904, "sfx_base": 220.0,
		"music_notes": [130.8, 164.8, 196.0, 261.6, 196.0, 164.8],
		"palette": {"bg_top": Color("#160a2e"), "bg_bottom": Color("#4a145a"), "accent": Color("#ffcf3f"), "accent2": Color("#ff5a3c"), "panel": Color("#2a1245")},
	}

func base_y() -> float:
	return bottom_y() - 84.0 * S

# Arena dirt: rollers + big launch ramps every cycle.
func ground_y(wx: float) -> float:
	var cyc := 1500.0 * S
	var ph := fmod(wx, cyc) / cyc
	var h := 0.0
	h += 120.0 * exp(-pow((ph - 0.30) / 0.07, 2.0))
	h += 78.0 * exp(-pow((ph - 0.62) / 0.09, 2.0))
	h += 52.0 * exp(-pow((ph - 0.88) / 0.07, 2.0))
	h += 44.0 * exp(-pow((ph - 0.06) / 0.07, 2.0))
	return base_y() - h * S

func slope_at(wx: float) -> float:
	var d := 18.0 * S
	return atan2(ground_y(wx + d) - ground_y(wx - d), 2.0 * d)

func truck_x() -> float:
	return W * 0.34

func draw_emblem(c: Vector2, r: float) -> void:
	# Truck mid-crush over a flattened car.
	_draw_car(c + Vector2(0, r * 0.78), r * 1.5, Color("#e63946"), 0.85)
	_draw_truck(c + Vector2(0, -r * 0.18), r * 0.95, -0.10, 0.2)
	for i in 6:
		var a := -0.4 - float(i) * 0.35
		draw_line(c + Vector2(-r * 0.7, r * 0.55), c + Vector2(-r * 0.7 + cos(a) * r * 0.5, r * 0.55 + sin(a) * r * 0.5), col("accent"), r * 0.05)

func _draw_car(c: Vector2, w: float, color: Color, squash: float) -> void:
	# Side-view car; squash 0 = intact, 1 = pancake. c = ground centre.
	var h := w * 0.30 * (1.0 - squash * 0.72)
	var body_y := c.y - h
	rr(Rect2(Vector2(c.x - w / 2.0 + 4.0 * S, c.y - 8.0 * S), Vector2(w, 12.0 * S)), Color(0, 0, 0, 0.30), 6.0 * S)
	# Cabin.
	var cab_h := h * 0.95 * (1.0 - squash * 0.8)
	rr(Rect2(Vector2(c.x - w * 0.30, body_y - cab_h + h * 0.35), Vector2(w * 0.58, cab_h)), color.darkened(0.08), w * 0.09)
	rr(Rect2(Vector2(c.x - w * 0.24, body_y - cab_h + h * 0.45), Vector2(w * 0.46, cab_h * 0.62)), Color("#16324a"), w * 0.06)
	rr(Rect2(Vector2(c.x - w * 0.24, body_y - cab_h + h * 0.45), Vector2(w * 0.46, cab_h * 0.3)), Color("#7fd4f7"), w * 0.05)
	# Body.
	rr(Rect2(Vector2(c.x - w / 2.0, body_y), Vector2(w, h)), color, w * 0.10, Color(0, 0, 0, 0.3), 2)
	rr(Rect2(Vector2(c.x - w / 2.0, body_y), Vector2(w, h * 0.34)), color.lightened(0.22), w * 0.08)
	draw_circle(Vector2(c.x + w * 0.44, body_y + h * 0.42), w * 0.045, Color("#fff7ae"))
	draw_circle(Vector2(c.x - w * 0.44, body_y + h * 0.42), w * 0.04, Color("#ff3b30"))
	if squash > 0.4:
		for i in 3:
			var cx0 := c.x - w * 0.3 + float(i) * w * 0.3
			draw_line(Vector2(cx0, body_y + 2.0 * S), Vector2(cx0 + w * 0.12, body_y + h * 0.8), Color(0, 0, 0, 0.45), 3.5 * S)
	# Wheels splay as it crushes.
	for sx in [-0.32, 0.32]:
		var wp := Vector2(c.x + sx * w * (1.0 + squash * 0.25), c.y - w * 0.085 * (1.0 - squash * 0.6))
		draw_circle(wp, w * 0.095 * (1.0 - squash * 0.35), Color("#14181d"))
		draw_circle(wp, w * 0.045, Color("#cfd8dc"))

func _draw_truck(c: Vector2, u: float, ang: float, bounce: float) -> void:
	# c = centre between axles at wheel-contact height; u ~ half wheelbase.
	draw_set_transform(c, ang, Vector2.ONE)
	var wr := u * 0.52
	var rear := Vector2(-u * 0.95, -wr)
	var front := Vector2(u * 0.95, -wr)
	var body_lift := u * (0.92 + bounce * 0.16)
	# Suspension struts.
	for wp in [rear, front]:
		draw_line(wp, Vector2(wp.x * 0.72, -body_lift), Color("#ffb703"), u * 0.10)
		draw_line(wp, Vector2(wp.x * 0.35, -body_lift - u * 0.1), Color("#90a4ae"), u * 0.06)
	# Chassis.
	rr(Rect2(Vector2(-u * 0.85, -body_lift - u * 0.16), Vector2(u * 1.7, u * 0.20)), Color("#37474f"), u * 0.07)
	# Pickup body with flame paint.
	var by := -body_lift - u * 0.95
	rr(Rect2(Vector2(-u * 1.45, by), Vector2(u * 2.9, u * 0.82)), Color("#7b2d8b"), u * 0.16, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(Vector2(-u * 1.45, by), Vector2(u * 2.9, u * 0.30)), Color("#9b5de5"), u * 0.13)
	for i in 4:
		var fx := -u * 1.25 + float(i) * u * 0.62
		draw_colored_polygon(PackedVector2Array([Vector2(fx, by + u * 0.80), Vector2(fx + u * 0.30, by + u * 0.34), Vector2(fx + u * 0.52, by + u * 0.80)]), col("accent2"))
		draw_colored_polygon(PackedVector2Array([Vector2(fx + u * 0.12, by + u * 0.80), Vector2(fx + u * 0.30, by + u * 0.52), Vector2(fx + u * 0.44, by + u * 0.80)]), col("accent"))
	# Cab + windshield + roof lights.
	rr(Rect2(Vector2(-u * 0.55, by - u * 0.72), Vector2(u * 1.25, u * 0.78)), Color("#7b2d8b"), u * 0.18, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(Vector2(u * 0.05, by - u * 0.62), Vector2(u * 0.55, u * 0.52)), Color("#16324a"), u * 0.10)
	rr(Rect2(Vector2(u * 0.05, by - u * 0.62), Vector2(u * 0.55, u * 0.22)), Color("#7fd4f7"), u * 0.08)
	rr(Rect2(Vector2(-u * 0.45, by - u * 0.62), Vector2(u * 0.40, u * 0.52)), Color("#16324a"), u * 0.10)
	for i in 4:
		draw_circle(Vector2(-u * 0.42 + float(i) * u * 0.34, by - u * 0.80), u * 0.09, Color("#fff7ae"))
	# Exhaust stacks + headlight.
	draw_line(Vector2(-u * 1.30, by + u * 0.2), Vector2(-u * 1.30, by - u * 0.55), Color("#cfd8dc"), u * 0.11)
	draw_circle(Vector2(u * 1.42, by + u * 0.34), u * 0.11, Color("#fff7ae"))
	# Giant wheels with tread + hub.
	for wp in [rear, front]:
		draw_circle(wp + Vector2(4, 6) * S, wr, Color(0, 0, 0, 0.30))
		draw_circle(wp, wr, Color("#1b1e24"))
		for i in 10:
			var a := wheel_spin + float(i) * TAU / 10.0
			draw_line(wp + Vector2(cos(a), sin(a)) * wr * 0.78, wp + Vector2(cos(a), sin(a)) * wr * 1.0, Color("#33383f"), u * 0.13)
		draw_circle(wp, wr * 0.55, Color("#454b54"))
		draw_circle(wp, wr * 0.30, col("accent"))
		for i in 5:
			var a2 := wheel_spin * 1.0 + float(i) * TAU / 5.0
			draw_circle(wp + Vector2(cos(a2), sin(a2)) * wr * 0.42, u * 0.055, Color("#cfd8dc"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	world_x = 0.0
	speed = 0.0
	truck_y = ground_y(truck_x())
	vy = 0.0
	grounded = true
	angle = 0.0
	ang_vel = 0.0
	air_rot = 0.0
	throttle = false
	brake = false
	tilt = 0.0
	fuel = 62.0 + float(level) * 8.0
	crushed = 0
	target_crush = 14 + level * 5
	cars.clear()
	cans.clear()
	spawn_x = 800.0 * S
	safe_t = 0.0
	roof_t = 0.0
	susp = 0.0
	flips = 0
	set_hint("Hold the right side for GAS — crush those cars!")

func _spawn_ahead() -> void:
	while spawn_x < world_x + W * 1.7:
		var n := rng.randi_range(3, 5)
		for i in n:
			cars.append({"x": spawn_x + float(i) * 128.0 * S, "color": CAR_COLORS[rng.randi_range(0, CAR_COLORS.size() - 1)], "squash": 0.0, "counted": false})
		spawn_x += float(n) * 128.0 * S + rng.randf_range(560.0, 900.0) * S
		if rng.randf() < 0.55:
			cans.append({"x": spawn_x - rng.randf_range(200.0, 420.0) * S, "taken": false})

func game_press(pos: Vector2) -> void:
	if pos.x > W * 0.55:
		throttle = true
		tilt = 1.0
	else:
		brake = true
		tilt = -1.0

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	throttle = pos.x > W * 0.55
	brake = not throttle
	tilt = 1.0 if throttle else -1.0

func game_release(_pos: Vector2) -> void:
	throttle = false
	brake = false
	tilt = 0.0

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_RIGHT, KEY_D, KEY_UP, KEY_W]:
		throttle = pressed
		tilt = 1.0 if pressed else 0.0
	elif k in [KEY_LEFT, KEY_A, KEY_DOWN, KEY_S]:
		brake = pressed
		tilt = -1.0 if pressed else 0.0

func _roof_crash() -> void:
	if safe_t > 0.0:
		angle = slope_at(world_x + truck_x())
		grounded = true
		return
	roof_t = 1.3
	safe_t = 2.6
	fuel = maxf(fuel - 6.0, 0.0)
	add_shake(16.0)
	play_sfx("explode")
	burst(Vector2(truck_x(), truck_y - 90.0 * S), Color("#ffb703"), 28, 320.0)
	floater(Vector2(truck_x(), truck_y - 280.0 * S), "ON THE ROOF! -6s fuel", Color("#ff4757"))

func game_update(delta: float) -> void:
	safe_t = maxf(0.0, safe_t - delta)
	fuel -= delta
	if fuel <= 0.0:
		fuel = 0.0
		if crushed >= target_crush:
			finish_game(true, "You flattened " + str(crushed) + " cars with " + str(flips) + " backflip(s)!", "Crush Champion!")
		else:
			finish_game(false, "Out of fuel with " + str(crushed) + " of " + str(target_crush) + " cars crushed. Hit ramps faster!")
		return
	if crushed >= target_crush and safe_t <= 0.0:
		add_score(int(fuel) * 15)
		finish_game(true, "Target smashed with " + str(int(fuel)) + "s of fuel to spare — time bonus added!", "Crush Champion!")
		return
	_spawn_ahead()
	cars = cars.filter(func(c): return float(c["x"]) > world_x - 400.0 * S)
	cans = cans.filter(func(c): return float(c["x"]) > world_x - 300.0 * S and not bool(c["taken"]))
	if roof_t > 0.0:
		roof_t -= delta
		speed = move_toward(speed, 0.0, 500.0 * S * delta)
		world_x += speed * delta
		truck_y = ground_y(world_x + truck_x())
		angle = lerpf(angle, slope_at(world_x + truck_x()), 1.0 - exp(-3.0 * delta))
		return
	var wx := world_x + truck_x()
	if grounded:
		var slope := slope_at(wx)
		if throttle:
			speed += 640.0 * S * delta
		if brake:
			speed -= 820.0 * S * delta
		speed += sin(slope) * 900.0 * S * delta
		speed *= 1.0 - 0.25 * delta
		speed = clampf(speed, -260.0 * S, 1020.0 * S)
		world_x = maxf(world_x + speed * delta, 0.0)
		wx = world_x + truck_x()
		var gy := ground_y(wx)
		var ahead_y := ground_y(wx + 70.0 * S)
		if slope < -0.34 and ahead_y > gy + 34.0 * S and speed > 520.0 * S:
			grounded = false
			vy = sin(slope) * speed * 1.25
			ang_vel = -0.55
			air_rot = 0.0
			play_sfx("shoot", 0.6)
			burst(Vector2(truck_x(), truck_y), Color("#c98a4b"), 14, 200.0)
		else:
			truck_y = gy
			angle = lerpf(angle, slope, 1.0 - exp(-10.0 * delta))
			susp = lerpf(susp, clampf(absf(sin(slope)) * 1.4, 0.0, 1.0), 1.0 - exp(-6.0 * delta))
	else:
		world_x = maxf(world_x + speed * delta, 0.0)
		wx = world_x + truck_x()
		vy += 1650.0 * S * delta
		truck_y += vy * delta
		ang_vel += tilt * 3.4 * delta
		ang_vel *= 1.0 - 0.55 * delta
		angle += ang_vel * delta
		air_rot += ang_vel * delta
		var gy2 := ground_y(wx)
		if vy > 0.0 and truck_y >= gy2:
			truck_y = gy2
			var diff := absf(wrapf(angle - slope_at(wx), -PI, PI))
			if diff > 2.2:
				_roof_crash()
			else:
				grounded = true
				susp = 1.0
				add_shake(6.0)
				play_sfx("hit", 0.8)
				burst(Vector2(truck_x(), truck_y), Color("#c98a4b"), 18, 240.0)
				if air_rot < -TAU * 0.92:
					flips += 1
					add_score(600)
					floater(Vector2(truck_x(), truck_y - 300.0 * S), "BACKFLIP +600!", col("accent"))
					play_sfx("win", 1.25)
					burst(Vector2(truck_x(), truck_y - 120.0 * S), col("accent"), 26, 320.0)
				angle = slope_at(wx)
				ang_vel = 0.0
	wheel_spin += speed * delta / (52.0 * S)
	susp = maxf(0.0, susp - delta * 2.6)
	# Crush cars under the wheels.
	for c in cars:
		var cx := float(c["x"])
		if absf(cx - wx) < 150.0 * S and truck_y > ground_y(cx) - 120.0 * S:
			if float(c["squash"]) < 1.0:
				c["squash"] = minf(1.0, float(c["squash"]) + delta * 5.0)
			if not bool(c["counted"]) and float(c["squash"]) > 0.45:
				c["counted"] = true
				crushed += 1
				add_score(150)
				susp = 1.0
				add_shake(5.0)
				play_sfx("explode", 1.5)
				floater(Vector2(cx - world_x, ground_y(cx) - 170.0 * S), "CRUSH +150", col("accent"))
				burst(Vector2(cx - world_x, ground_y(cx) - 50.0 * S), Color(c["color"]), 16, 260.0)
				if not grounded:
					vy = minf(vy, -260.0 * S) # suspension bounce off the wreck
	# Fuel cans.
	for c in cans:
		var cx2 := float(c["x"])
		if absf(cx2 - wx) < 95.0 * S and truck_y > ground_y(cx2) - 230.0 * S:
			c["taken"] = true
			fuel += 9.0
			add_score(50)
			floater(Vector2(cx2 - world_x, ground_y(cx2) - 210.0 * S), "+9s FUEL", Color("#2ee66b"))
			play_sfx("coin", 0.9)
			burst(Vector2(cx2 - world_x, ground_y(cx2) - 80.0 * S), Color("#ff4757"), 14, 200.0)

func setup_demo() -> void:
	world_x = 3600.0 * S
	speed = 780.0 * S
	fuel = 44.0
	target_crush = 19
	crushed = 11
	score = 2450
	safe_t = 9.0
	grounded = false
	# Mid-backflip above a fresh row of cars.
	var wx := world_x + truck_x()
	truck_y = ground_y(wx) - 190.0 * S
	vy = -240.0 * S
	angle = -0.35
	ang_vel = -1.2
	air_rot = -0.6
	flips = 1
	cars.clear()
	for i in 5:
		cars.append({"x": wx - 180.0 * S + float(i) * 128.0 * S, "color": CAR_COLORS[i % CAR_COLORS.size()], "squash": 0.9 if i < 2 else 0.0, "counted": i < 2})
	cans = [{"x": wx + 620.0 * S, "taken": false}]
	spawn_x = wx + 1100.0 * S

func game_draw() -> void:
	# Arena stands with crowd + floodlights + banners.
	var stand_y := base_y() - 300.0 * S
	draw_rect(Rect2(0, stand_y - 150.0 * S, W, 190.0 * S), Color("#241040"))
	var crowd_off := fmod(world_x * 0.12, 34.0 * S)
	for row in 4:
		for i in int(W / (34.0 * S)) + 2:
			var x := float(i) * 34.0 * S - crowd_off
			var y := stand_y - 118.0 * S + float(row) * 40.0 * S + sin(time * 5.0 + float(i * 3 + row * 7)) * 3.0 * S
			draw_circle(Vector2(x, y), 9.0 * S, [Color("#f2c49b"), Color("#e63946"), Color("#ffb703"), Color("#2a9d8f"), Color("#9b5de5")][(i + row * 2) % 5])
	draw_rect(Rect2(0, stand_y + 34.0 * S, W, 12.0 * S), col("accent"))
	var banner_off := fmod(world_x * 0.3, 460.0 * S)
	for i in 4:
		var x := float(i) * 460.0 * S - banner_off
		rr(Rect2(Vector2(x, stand_y + 52.0 * S), Vector2(380, 54) * S), [Color("#e63946"), Color("#2a9d8f"), Color("#ff7b00")][i % 3], 10.0 * S)
		text_center(["CRUSH!", "BIG AIR!", "MONSTER MAYHEM"][i % 3], Vector2(x + 190.0 * S, stand_y + 79.0 * S), 34.0 * S, Color.WHITE, 380.0 * S)
	for fx in [0.05, 0.95]:
		var base := Vector2(W * fx, stand_y - 130.0 * S)
		draw_line(base, base + Vector2(0, -120.0 * S), Color("#37474f"), 9.0 * S)
		rr(Rect2(base + Vector2(-52, -164) * S, Vector2(104, 48) * S), Color("#22304a"), 9.0 * S)
		for i in 4:
			draw_circle(base + Vector2(-36 + i * 24, -140) * S, 10.0 * S, Color("#fff7ae"))
		draw_circle(base + Vector2(0, -140.0 * S), 110.0 * S, Color(1, 0.97, 0.8, 0.10))
	# Dirt track.
	var top_pts := PackedVector2Array()
	var step := 18.0 * S
	var x := -step
	while x < W + step:
		top_pts.append(Vector2(x, ground_y(world_x + x)))
		x += step
	var body := PackedVector2Array(top_pts)
	body.append(Vector2(W + step, H))
	body.append(Vector2(-step, H))
	draw_colored_polygon(body, Color("#6d4423"))
	draw_polyline(top_pts, Color("#a9743f"), 18.0 * S)
	draw_polyline(top_pts, Color("#c98a4b"), 7.0 * S)
	var stone_off := fmod(world_x, 110.0 * S)
	for i in int(W / (110.0 * S)) + 2:
		var sx := float(i) * 110.0 * S - stone_off
		draw_circle(Vector2(sx, ground_y(world_x + sx) + 40.0 * S), 7.0 * S, Color("#54331a"))
	# Ramp edge stripes.
	var cyc := 1500.0 * S
	var cyc_start := floorf(world_x / cyc) * cyc
	for k in 3:
		var ramp_wx := cyc_start + float(k - 1) * cyc + cyc * 0.30
		var rx := ramp_wx - world_x
		if rx > -120.0 * S and rx < W + 120.0 * S:
			for i in 4:
				var px := rx - 66.0 * S + float(i) * 34.0 * S
				rr(Rect2(Vector2(px, ground_y(world_x + px) - 8.0 * S), Vector2(20, 14) * S), col("accent") if i % 2 == 0 else Color("#14181d"), 3.0 * S)
	# Cars + fuel cans.
	for c in cars:
		var cx := float(c["x"]) - world_x
		if cx < -180.0 * S or cx > W + 180.0 * S:
			continue
		_draw_car(Vector2(cx, ground_y(float(c["x"])) + 6.0 * S), 150.0 * S, Color(c["color"]), float(c["squash"]))
	for c in cans:
		var cx2 := float(c["x"]) - world_x
		if cx2 < -80.0 * S or cx2 > W + 80.0 * S:
			continue
		var cy := ground_y(float(c["x"])) - 64.0 * S + sin(time * 4.0 + cx2 * 0.01) * 7.0 * S
		draw_circle(Vector2(cx2, cy), 44.0 * S, Color(1, 0.3, 0.3, 0.22))
		rr(Rect2(Vector2(cx2 - 24.0 * S, cy - 32.0 * S), Vector2(48, 64) * S), Color("#e63946"), 9.0 * S, Color.WHITE, 2)
		rr(Rect2(Vector2(cx2 + 8.0 * S, cy - 46.0 * S), Vector2(18, 16) * S), Color("#b71c1c"), 4.0 * S)
		text_center("F", Vector2(cx2, cy), 36.0 * S, Color.WHITE, 60.0 * S)
	# Truck shadow + truck.
	var gy := ground_y(world_x + truck_x())
	var sh_h := clampf((gy - truck_y) / (340.0 * S), 0.0, 1.0)
	draw_circle(Vector2(truck_x(), gy + 12.0 * S), (130.0 - 55.0 * sh_h) * S, Color(0, 0, 0, 0.32 - 0.17 * sh_h))
	if throttle and grounded:
		for i in 3:
			burst(Vector2(truck_x() - 150.0 * S, truck_y - 130.0 * S), Color(0.8, 0.8, 0.85, 0.6), 1, 90.0)
	_draw_truck(Vector2(truck_x(), truck_y), 96.0 * S, angle, susp)
	if not grounded:
		var pct := clampf(-air_rot / TAU, 0.0, 1.0)
		chip(Rect2(W / 2.0 - 160.0 * S, top_y() + 72.0 * S, 320.0 * S, 52.0 * S), "BACKFLIP " + str(int(pct * 100.0)) + "%", 28.0)
	hud("SCORE  " + str(score), "CRUSHED " + str(crushed) + "/" + str(target_crush))
	chip(Rect2(W - margin() - 222.0 * S, top_y(), 146.0 * S, 54.0 * S), str(int(ceil(fuel))) + "s FUEL", 26.0)
	# Fuel gauge.
	var fb := Rect2(margin(), bottom_y() - 132.0 * S, 250.0 * S, 28.0 * S)
	rr(fb, Color(0, 0, 0, 0.40), 14.0 * S)
	var frac := clampf(fuel / 80.0, 0.0, 1.0)
	rr(Rect2(fb.position + Vector2(4, 4) * S, Vector2((fb.size.x - 8.0 * S) * frac, fb.size.y - 8.0 * S)), Color("#ff4757") if fuel < 12.0 else col("accent"), 10.0 * S)
	text_left("FUEL", fb.position + Vector2(4.0 * S, -18.0 * S), 22.0 * S, Color.WHITE)
	# Pedal zones.
	var brake_rect := Rect2(margin(), bottom_y() - 96.0 * S, 190.0 * S, 84.0 * S)
	rr(brake_rect, Color("#e63946") if brake else Color(0.45, 0.12, 0.16, 0.85), 18.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("◀ BRAKE", brake_rect.get_center(), 30.0 * S, Color.WHITE, brake_rect.size.x)
	var gas_rect := Rect2(W - margin() - 210.0 * S, bottom_y() - 96.0 * S, 210.0 * S, 84.0 * S)
	rr(gas_rect, Color("#2ee66b") if throttle else Color(0.10, 0.45, 0.22, 0.85), 18.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("GAS ▶", gas_rect.get_center(), 34.0 * S, Color.WHITE, gas_rect.size.x)
	if not grounded:
		text_center("hold a side to tilt!", Vector2(W / 2.0, bottom_y() - 52.0 * S), 26.0 * S, Color(1, 1, 1, 0.85), 420.0 * S)
