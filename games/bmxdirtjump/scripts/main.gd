extends "res://scripts/framework.gd"
# BMX Dirt Jump — pump the downslopes, boost the lip, balance the landing.

var world_x: float = 0.0
var speed: float = 0.0
var bike_y: float = 0.0
var vy: float = 0.0
var grounded: bool = true
var lean: float = 0.0 # bike angle in air, radians
var lean_vel: float = 0.0
var holding: bool = false
var lean_input: float = 0.0
var crashes: int = 0
var distance_m: float = 0.0
var finish_m: float = 600.0
var trick_pts: int = 0
var air_tricks: int = 0
var trick_pose: String = ""
var trick_t: float = 0.0
var safe_t: float = 0.0
var crash_t: float = 0.0
var pump_glow: float = 0.0
var lip_boosted: bool = false
var gap_from: float = -1.0
var wheel_spin: float = 0.0
var press_pos := Vector2.ZERO

func config() -> Dictionary:
	return {
		"title": "BMX Dirt Jump",
		"tagline": "Pump, boost, fly — and land it smooth!",
		"howto": "HOLD on a downslope to pump and gain speed. Tap right at the lip to boost your jump.\n\nIn the air, tap tricks (TAILWHIP, NO-HANDER, BACKFLIP) and lean with the ◀ ▶ zones or A/D keys. Watch the balance meter: land lined up with the landing slope or you crash!\n\nClear the gaps between dirt mounds and reach the finish. Three crashes ends the run.",
		"seed": 5803, "sfx_base": 380.0,
		"music_notes": [261.6, 329.6, 392.0, 523.3, 440.0, 392.0],
		"palette": {"bg_top": Color("#f7b267"), "bg_bottom": Color("#f4845f"), "accent": Color("#2a9d8f"), "accent2": Color("#ffd60a"), "panel": Color("#7a3b2e")},
	}

func base_y() -> float:
	return bottom_y() - 92.0 * S

func cycle() -> float:
	return 980.0 * S

# Dirt track: launch mound, gap pit, landing mound, rhythm rollers.
func ground_y(wx: float) -> float:
	var ph := fmod(wx, cycle()) / cycle()
	var h := 0.0
	h += 150.0 * exp(-pow((ph - 0.20) / 0.085, 2.0)) # launch mound
	h += 132.0 * exp(-pow((ph - 0.66) / 0.11, 2.0)) # landing mound
	h += 46.0 * exp(-pow((ph - 0.90) / 0.06, 2.0)) # roller
	h += 40.0 * exp(-pow((ph - 0.02) / 0.06, 2.0))
	var pit := 0.0
	if ph > 0.30 and ph < 0.54:
		pit = 118.0 * sin(PI * (ph - 0.30) / 0.24)
	return base_y() - h * S + pit * S

func slope_at(wx: float) -> float:
	var d := 16.0 * S
	return atan2(ground_y(wx + d) - ground_y(wx - d), 2.0 * d)

func in_gap(wx: float) -> bool:
	var ph := fmod(wx, cycle()) / cycle()
	return ph > 0.33 and ph < 0.52

func bike_x() -> float:
	return W * 0.32

func draw_emblem(c: Vector2, r: float) -> void:
	# Dirt mound + gap + airborne BMX.
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.25, r * 0.95), c + Vector2(-r * 0.35, r * 0.1), c + Vector2(-r * 0.1, r * 0.95)]), Color("#8d5a2b"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.35, r * 0.95), c + Vector2(r * 0.75, r * 0.35), c + Vector2(r * 1.25, r * 0.95)]), Color("#a9743f"))
	for i in 5:
		draw_circle(c + Vector2(-r * 0.5 - i * r * 0.16, -r * 0.1 + i * r * 0.13), r * 0.05, Color(1, 1, 1, 0.75))
	_draw_bike(c + Vector2(r * 0.12, -r * 0.42), r * 0.72, -0.35, "whip")

func _draw_bike(c: Vector2, u: float, angle: float, pose: String) -> void:
	# c = centre between wheels; u ~ wheelbase half-length.
	draw_set_transform(c, angle, Vector2.ONE)
	var rear := Vector2(-u * 0.82, 0)
	var front := Vector2(u * 0.82, 0)
	if pose == "whip":
		front = Vector2(u * 0.55, -u * 0.55)
	# Wheels with spokes.
	for wp in [rear, front]:
		draw_arc(wp, u * 0.42, 0, TAU, 28, Color("#22252b"), u * 0.13)
		draw_arc(wp, u * 0.34, 0, TAU, 28, Color("#cfd8dc"), u * 0.035)
		for i in 4:
			var a := wheel_spin + float(i) * PI / 4.0
			draw_line(wp, wp + Vector2(cos(a), sin(a)) * u * 0.36, Color("#90a4ae"), u * 0.03)
		draw_circle(wp, u * 0.09, Color("#37474f"))
	# Frame.
	var seat := Vector2(-u * 0.28, -u * 0.78)
	var bars := Vector2(u * 0.62, -u * 0.92)
	var crank := Vector2(-u * 0.02, -u * 0.30)
	draw_line(rear, seat, col("accent"), u * 0.10)
	draw_line(seat, bars, col("accent"), u * 0.11)
	draw_line(bars, front, col("accent"), u * 0.09)
	draw_line(crank, seat, col("accent"), u * 0.09)
	draw_line(crank, bars, col("accent").lightened(0.15), u * 0.09)
	draw_line(rear, crank, col("accent").darkened(0.15), u * 0.08)
	rr(Rect2(seat + Vector2(-u * 0.24, -u * 0.10), Vector2(u * 0.48, u * 0.12)), Color("#22252b"), u * 0.05)
	draw_line(bars + Vector2(-u * 0.16, -u * 0.06), bars + Vector2(u * 0.20, -u * 0.16), Color("#22252b"), u * 0.09)
	draw_circle(crank, u * 0.13, Color("#ffd60a"))
	# Rider standing on pedals.
	var hip := Vector2(-u * 0.10, -u * 1.28)
	var shoulder := Vector2(u * 0.30, -u * 1.86)
	draw_line(hip, Vector2(-u * 0.30, -u * 0.72), Color("#22304a"), u * 0.22)
	draw_line(Vector2(-u * 0.30, -u * 0.72), crank + Vector2(-u * 0.16, u * 0.10), Color("#22304a"), u * 0.19)
	draw_line(hip, Vector2(u * 0.34, -u * 0.78), Color("#2c3e5c"), u * 0.22)
	draw_line(Vector2(u * 0.34, -u * 0.78), crank + Vector2(u * 0.20, -u * 0.06), Color("#2c3e5c"), u * 0.19)
	draw_line(hip, shoulder, Color("#e63946"), u * 0.44)
	draw_line(hip + Vector2(0, -u * 0.1), shoulder, Color("#ff8fa3"), u * 0.20)
	if pose == "nohander":
		draw_line(shoulder, shoulder + Vector2(-u * 0.75, -u * 0.35), Color("#e63946"), u * 0.16)
		draw_line(shoulder, shoulder + Vector2(u * 0.55, -u * 0.72), Color("#e63946"), u * 0.16)
		draw_circle(shoulder + Vector2(-u * 0.75, -u * 0.35), u * 0.11, Color("#f2c49b"))
		draw_circle(shoulder + Vector2(u * 0.55, -u * 0.72), u * 0.11, Color("#f2c49b"))
	else:
		draw_line(shoulder, bars + Vector2(-u * 0.05, -u * 0.08), Color("#e63946"), u * 0.16)
		draw_line(shoulder + Vector2(-u * 0.06, u * 0.06), bars + Vector2(-u * 0.16, -u * 0.02), Color("#c9184a"), u * 0.15)
		draw_circle(bars + Vector2(-u * 0.05, -u * 0.08), u * 0.11, Color("#f2c49b"))
	var head := shoulder + Vector2(u * 0.20, -u * 0.36)
	draw_circle(head, u * 0.28, Color("#f2c49b"))
	draw_arc(head, u * 0.31, PI * 0.85, PI * 2.15, 20, col("accent2"), u * 0.24)
	rr(Rect2(head + Vector2(u * 0.08, -u * 0.16), Vector2(u * 0.40, u * 0.10)), col("accent2"), u * 0.04)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	world_x = 0.0
	speed = (470.0 + float(level - 1) * 30.0) * S
	bike_y = ground_y(bike_x())
	vy = 0.0
	grounded = true
	lean = 0.0
	lean_vel = 0.0
	holding = false
	lean_input = 0.0
	crashes = 0
	distance_m = 0.0
	finish_m = 560.0 + float(level - 1) * 140.0
	trick_pts = 0
	air_tricks = 0
	safe_t = 0.0
	crash_t = 0.0
	gap_from = -1.0
	set_hint("HOLD on downslopes to pump — tap at the lip!")

func _press_action() -> void:
	holding = true
	if grounded and crash_t <= 0.0:
		var wx := world_x + bike_x()
		var ph := fmod(wx, cycle()) / cycle()
		# Lip zone just before the gap: tapping boosts the launch.
		if ph > 0.16 and ph < 0.30 and slope_at(wx) < -0.12:
			lip_boosted = true
			pump_glow = 0.5
			play_sfx("bounce", 1.35)
			floater(Vector2(bike_x(), bike_y - 210.0 * S), "LIP BOOST!", col("accent2"))

func _trick(kind: String) -> void:
	if grounded or crash_t > 0.0:
		return
	trick_pose = kind
	trick_t = 0.6
	air_tricks += 1
	var pts := 140
	if kind == "nohander":
		pts = 200
	elif kind == "backflip":
		pts = 340
		lean_vel -= TAU / 0.95
	trick_pts += pts
	play_sfx("pop", 1.0 + air_tricks * 0.1)
	floater(Vector2(bike_x(), bike_y - 250.0 * S), kind.to_upper() + " +" + str(pts), col("accent2"))
	burst(Vector2(bike_x(), bike_y - 60.0 * S), col("accent2"), 8, 150.0)

func game_button(id: String) -> bool:
	if id in ["whip", "nohander", "backflip"]:
		_trick(id)
		return true
	return false

func game_press(pos: Vector2) -> void:
	press_pos = pos
	if not grounded:
		if pos.x < W * 0.30:
			lean_input = -1.0
		elif pos.x > W * 0.72:
			lean_input = 1.0
		else:
			_trick("whip")
	else:
		_press_action()

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if not grounded:
		lean_input = clampf((pos.x - press_pos.x) / (120.0 * S), -1.0, 1.0)

func game_release(_pos: Vector2) -> void:
	holding = false
	lean_input = 0.0

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_A]:
		lean_input = -1.0 if pressed else 0.0
	elif k in [KEY_RIGHT, KEY_D]:
		lean_input = 1.0 if pressed else 0.0
	elif k in [KEY_SPACE, KEY_UP, KEY_W]:
		if pressed:
			_press_action()
		else:
			holding = false
	elif pressed and k in [KEY_1, KEY_J]:
		_trick("whip")
	elif pressed and k in [KEY_2, KEY_K]:
		_trick("nohander")
	elif pressed and k in [KEY_3, KEY_L, KEY_DOWN, KEY_S]:
		_trick("backflip")

func _crash(why: String) -> void:
	if safe_t > 0.0:
		grounded = true
		lean = slope_at(world_x + bike_x())
		return
	crashes += 1
	add_shake(14.0)
	play_sfx("explode", 0.9)
	burst(Vector2(bike_x(), bike_y - 30.0 * S), Color("#c98a4b"), 26, 300.0)
	if crashes >= 3:
		score = int(distance_m) + trick_pts
		finish_game(false, why + " Third crash at " + str(int(distance_m)) + " m with " + str(trick_pts) + " trick points.")
		return
	crash_t = 1.1
	safe_t = 2.4
	grounded = true
	lean = slope_at(world_x + bike_x())
	speed = maxf(speed * 0.45, 300.0 * S)
	floater(Vector2(bike_x(), bike_y - 240.0 * S), why + " Crash " + str(crashes) + "/3", Color("#ff4757"))

func game_update(delta: float) -> void:
	safe_t = maxf(0.0, safe_t - delta)
	pump_glow = maxf(0.0, pump_glow - delta)
	trick_t = maxf(0.0, trick_t - delta)
	if crash_t > 0.0:
		crash_t -= delta
		world_x += speed * 0.3 * delta
		bike_y = ground_y(world_x + bike_x())
	else:
		world_x += speed * delta
	distance_m = world_x / (46.0 * S)
	score = int(distance_m) + trick_pts
	if distance_m >= finish_m and safe_t <= 0.0:
		finish_game(true, "You cleared the dirt line over " + str(int(finish_m)) + " m with " + str(crashes) + " crash(es)!", "Dirt Line Cleared!")
		return
	wheel_spin += speed * delta / (34.0 * S)
	var wx := world_x + bike_x()
	if grounded:
		var slope := slope_at(wx)
		# Gravity along slope; pumping on downslopes adds speed.
		speed += sin(slope) * 1150.0 * S * delta
		if holding and slope > 0.10:
			speed += 620.0 * S * delta
			pump_glow = 0.25
			if rng.randf() < 0.5:
				burst(Vector2(bike_x() - 40.0 * S, bike_y), Color("#c98a4b"), 2, 140.0)
		speed = clampf(speed, 300.0 * S, 980.0 * S)
		var gy := ground_y(wx)
		# Launch when the lip falls away beneath the bike.
		var ahead_y := ground_y(wx + 46.0 * S)
		if slope < -0.30 and ahead_y > gy + 26.0 * S and speed > 430.0 * S:
			grounded = false
			vy = sin(slope) * speed * 1.15 - (300.0 * S if lip_boosted else 0.0)
			lean = slope
			lean_vel = 0.0
			air_tricks = 0
			gap_from = wx if in_gap(wx + 90.0 * S) else -1.0
			lip_boosted = false
			play_sfx("shoot", 0.85)
			burst(Vector2(bike_x(), bike_y), Color("#c98a4b"), 12, 190.0)
		else:
			bike_y = gy
			lean = slope
	else:
		vy += 1750.0 * S * delta
		bike_y += vy * delta
		lean_vel += lean_input * 7.5 * delta
		lean_vel *= 1.0 - 1.6 * delta
		lean += lean_vel * delta
		var gy2 := ground_y(wx)
		if vy > 0.0 and bike_y >= gy2:
			bike_y = gy2
			var target := slope_at(wx)
			var diff := absf(wrapf(lean - target, -PI, PI))
			var was_gap := gap_from > 0.0
			gap_from = -1.0
			if in_gap(wx):
				_crash("Came up short in the gap!")
			elif diff > 0.62:
				_crash("Landed off-balance!")
			else:
				grounded = true
				lean = target
				lean_vel = 0.0
				var bonus := 0
				if was_gap:
					bonus += 180
				if diff < 0.18:
					bonus += 90
				if bonus > 0:
					trick_pts += bonus
					floater(Vector2(bike_x(), bike_y - 250.0 * S), ("GAP CLEARED +" if was_gap else "SMOOTH +") + str(bonus), Color("#2ee66b"))
					play_sfx("coin", 1.1)
				else:
					play_sfx("splash", 1.4)
				burst(Vector2(bike_x(), bike_y), Color("#c98a4b"), 14, 210.0)
				speed = clampf(speed + 40.0 * S, 300.0 * S, 980.0 * S)

func setup_demo() -> void:
	world_x = 4200.0 * S
	speed = 760.0 * S
	distance_m = world_x / (46.0 * S)
	finish_m = 560.0
	trick_pts = 540
	score = int(distance_m) + trick_pts
	crashes = 1
	safe_t = 9.0
	grounded = false
	# Place the bike mid-flight over a gap: find a gap phase ahead.
	var wx := world_x + bike_x()
	var ph := fmod(wx, cycle()) / cycle()
	world_x += fmod(0.42 - ph + 1.0, 1.0) * cycle()
	distance_m = world_x / (46.0 * S)
	score = int(distance_m) + trick_pts
	bike_y = ground_y(world_x + bike_x()) - 250.0 * S
	vy = -180.0 * S
	lean = -0.32
	lean_vel = -0.4
	trick_pose = "nohander"
	trick_t = 0.55
	air_tricks = 2
	gap_from = world_x

func game_draw() -> void:
	# Low sun + layered mesas.
	draw_circle(Vector2(W * 0.84, H * 0.22), 58.0 * S, Color("#fff3b0"))
	draw_circle(Vector2(W * 0.84, H * 0.22), 84.0 * S, Color(1, 0.9, 0.6, 0.22))
	for layer in 2:
		var par := 0.18 + float(layer) * 0.22
		var base := base_y() + 6.0 * S
		var colr := Color("#c96f4a") if layer == 0 else Color("#a85438")
		var bw := 430.0 * S
		var off := fmod(world_x * par, bw)
		for i in int(W / bw) + 2:
			var x := float(i) * bw - off
			var idx := int(floorf(world_x * par / bw)) + i
			var hgt := (90.0 + fmod(absf(sin(float(idx) * 7.13)) * 130.0, 130.0)) * S
			draw_colored_polygon(PackedVector2Array([Vector2(x, base), Vector2(x + 60.0 * S, base - hgt), Vector2(x + bw - 90.0 * S, base - hgt), Vector2(x + bw, base)]), colr)
	# Cacti silhouettes scrolling slowly.
	for i in 6:
		var x := fmod(float(i) * 380.0 * S - world_x * 0.45, W + 300.0 * S) - 150.0 * S
		var y := base_y() + 4.0 * S
		draw_line(Vector2(x, y), Vector2(x, y - 74.0 * S), Color("#2a7d4f"), 17.0 * S)
		draw_line(Vector2(x, y - 46.0 * S), Vector2(x - 26.0 * S, y - 46.0 * S), Color("#2a7d4f"), 12.0 * S)
		draw_line(Vector2(x - 26.0 * S, y - 46.0 * S), Vector2(x - 26.0 * S, y - 70.0 * S), Color("#2a7d4f"), 12.0 * S)
		draw_line(Vector2(x, y - 58.0 * S), Vector2(x + 26.0 * S, y - 58.0 * S), Color("#2a7d4f"), 12.0 * S)
		draw_line(Vector2(x + 26.0 * S, y - 58.0 * S), Vector2(x + 26.0 * S, y - 84.0 * S), Color("#2a7d4f"), 12.0 * S)
	# Dirt track body.
	var top_pts := PackedVector2Array()
	var step := 18.0 * S
	var x := -step
	while x < W + step:
		top_pts.append(Vector2(x, ground_y(world_x + x)))
		x += step
	var body := PackedVector2Array(top_pts)
	body.append(Vector2(W + step, H))
	body.append(Vector2(-step, H))
	draw_colored_polygon(body, Color("#8d5a2b"))
	draw_polyline(top_pts, Color("#c98a4b"), 16.0 * S)
	draw_polyline(top_pts, Color("#e0aa6e"), 6.0 * S)
	# Track texture: stones + lip flags + gap warning stripes.
	var stone_off := fmod(world_x, 90.0 * S)
	for i in int(W / (90.0 * S)) + 2:
		var sx := float(i) * 90.0 * S - stone_off
		draw_circle(Vector2(sx, ground_y(world_x + sx) + 34.0 * S), 6.0 * S, Color("#6d4423"))
		draw_circle(Vector2(sx + 40.0 * S, ground_y(world_x + sx + 40.0 * S) + 58.0 * S), 8.0 * S, Color("#754c26"))
	var cyc_start := floorf(world_x / cycle()) * cycle()
	for k in 3:
		var lip_wx := cyc_start + float(k - 1) * cycle() + cycle() * 0.27
		var lx := lip_wx - world_x
		if lx > -80.0 * S and lx < W + 80.0 * S:
			var ly := ground_y(lip_wx)
			draw_line(Vector2(lx, ly), Vector2(lx, ly - 92.0 * S), Color.WHITE, 6.0 * S)
			draw_colored_polygon(PackedVector2Array([Vector2(lx, ly - 92.0 * S), Vector2(lx + 52.0 * S, ly - 76.0 * S), Vector2(lx, ly - 60.0 * S)]), col("accent"))
		var gap_wx := cyc_start + float(k - 1) * cycle() + cycle() * 0.42
		var gx := gap_wx - world_x
		if gx > -160.0 * S and gx < W + 160.0 * S:
			text_center("GAP!", Vector2(gx, ground_y(gap_wx) + 52.0 * S), 30.0 * S, Color(1, 1, 1, 0.85), 160.0 * S)
	# Finish banner.
	var finish_x := finish_m * 46.0 * S - world_x
	if finish_x > -200.0 * S and finish_x < W + 200.0 * S:
		for sx in [-90.0, 90.0]:
			draw_line(Vector2(finish_x + sx * S, ground_y(world_x + finish_x + sx * S)), Vector2(finish_x + sx * S, ground_y(world_x + finish_x) - 300.0 * S), Color("#22304a"), 10.0 * S)
		rr(Rect2(Vector2(finish_x - 110.0 * S, ground_y(world_x + finish_x) - 330.0 * S), Vector2(220, 62) * S), Color.WHITE, 10.0 * S)
		text_center("FINISH", Vector2(finish_x, ground_y(world_x + finish_x) - 352.0 * S), 34.0 * S, Color.WHITE, 240.0 * S)
	# Pump / lip prompts.
	if grounded and crash_t <= 0.0:
		var slope := slope_at(world_x + bike_x())
		if slope > 0.12:
			text_center("HOLD TO PUMP!", Vector2(bike_x(), bike_y - 270.0 * S), 32.0 * S, Color.WHITE, 340.0 * S)
		elif slope < -0.30:
			text_center("TAP AT THE LIP!", Vector2(bike_x(), bike_y - 270.0 * S), 32.0 * S, col("accent2"), 360.0 * S)
	if pump_glow > 0.0:
		draw_arc(Vector2(bike_x(), bike_y - 60.0 * S), 92.0 * S, 0, TAU, 36, Color(col("accent2"), pump_glow), 7.0 * S)
	# Bike shadow + bike.
	var gy := ground_y(world_x + bike_x())
	var sh_h := clampf((gy - bike_y) / (320.0 * S), 0.0, 1.0)
	draw_circle(Vector2(bike_x(), gy + 10.0 * S), (62.0 - 28.0 * sh_h) * S, Color(0, 0, 0, 0.28 - 0.15 * sh_h))
	if safe_t <= 0.0 or safe_t > 3.0 or fmod(time * 9.0, 1.0) < 0.65:
		var ang := lean
		if crash_t > 0.0:
			ang = lean + sin(crash_t * 8.0) * 0.45
		_draw_bike(Vector2(bike_x(), bike_y - 34.0 * S), 58.0 * S, ang, trick_pose if trick_t > 0.0 else "")
	# Balance meter while airborne.
	if not grounded:
		var mw := 380.0 * S
		var rect := Rect2(W / 2.0 - mw / 2.0, top_y() + 72.0 * S, mw, 40.0 * S)
		rr(rect, Color(0, 0, 0, 0.40), 20.0 * S, Color(1, 1, 1, 0.3), 1)
		var target := slope_at(world_x + bike_x() + 160.0 * S)
		var diff := wrapf(lean - target, -PI, PI)
		var zone_cx := rect.get_center().x
		rr(Rect2(Vector2(zone_cx - 52.0 * S, rect.position.y + 5.0 * S), Vector2(104, 30) * S), Color(0.18, 0.9, 0.4, 0.55), 15.0 * S)
		var nx := zone_cx + clampf(diff / 1.1, -1.0, 1.0) * (mw / 2.0 - 24.0 * S)
		var ncol := Color("#2ee66b") if absf(diff) < 0.35 else (col("accent2") if absf(diff) < 0.62 else Color("#ff4757"))
		draw_circle(Vector2(nx, rect.get_center().y), 15.0 * S, ncol)
		draw_circle(Vector2(nx, rect.get_center().y), 7.0 * S, Color.WHITE)
		text_center("BALANCE", Vector2(W / 2.0, rect.position.y - 18.0 * S), 22.0 * S, Color.WHITE, 200.0 * S)
	hud("SCORE  " + str(score), str(int(distance_m)) + " / " + str(int(finish_m)) + " m")
	var hearts := ""
	for i in 3:
		hearts += "●" if i < 3 - crashes else "○"
	chip(Rect2(W - margin() - 252.0 * S, top_y(), 176.0 * S, 54.0 * S), hearts + "  BIKES", 24.0)
	# Speed + progress bottom-left.
	chip(Rect2(margin(), bottom_y() - 58.0 * S, 210.0 * S, 52.0 * S), str(int(speed / S * 0.055)) + " km/h", 27.0)
	# Trick buttons right edge.
	var bx := W - margin() - 188.0 * S
	var labels := [["whip", "TAILWHIP"], ["nohander", "NO-HANDER"], ["backflip", "BACKFLIP"]]
	for i in 3:
		var c: Color = [col("accent"), Color("#e63946"), Color("#9b5de5")][i] if not grounded else Color(0.25, 0.2, 0.2, 0.72)
		add_button(str(labels[i][0]), Rect2(bx, H * 0.30 + float(i) * 92.0 * S, 188.0 * S, 76.0 * S), str(labels[i][1]), c, Color.WHITE, 26.0)
	# Lean zones bottom corners (visual; press handled in game_press).
	if not grounded:
		chip(Rect2(margin(), bottom_y() - 150.0 * S, 150.0 * S, 72.0 * S), "◀ LEAN", 28.0)
		chip(Rect2(W - margin() - 150.0 * S, bottom_y() - 150.0 * S, 150.0 * S, 72.0 * S), "LEAN ▶", 28.0)
