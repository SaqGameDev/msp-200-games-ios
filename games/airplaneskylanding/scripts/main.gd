extends "res://scripts/framework.gd"
# Airplane Sky Landing — manage throttle, pitch, flaps and glide slope to touch down gently.

var dist: float = 3200.0 # metres to runway threshold (negative = past it)
var alt: float = 950.0 # feet
var speed: float = 118.0 # knots
var vspeed: float = -420.0 # feet per minute
var throttle: float = 0.45
var pitch: float = 0.0 # -1 nose down .. 1 nose up (smoothed)
var flaps: bool = false
var wind: float = 0.0 # headwind knots, gusts push it around
var gust_t: float = 0.0
var phase: int = 0 # 0 approach, 1 rollout, 2 done
var go_arounds: int = 2
var touchdown_vs: float = 0.0
var touchdown_zone: float = 0.0
var held: Dictionary = {}
var keys_held: Dictionary = {}
var stall_warn: float = 0.0
var rain_seed: int = 7

func config() -> Dictionary:
	return {
		"title": "Airplane Sky Landing",
		"tagline": "Ride the glide slope and grease the landing!",
		"howto": "Hold the pitch pads (or arrow keys) to climb and descend. Tap THR + / THR − (or W / S) for throttle and FLAPS (F) to fly slower.\n\nKeep the glide-slope dots centred and your speed above the stall. Touch down gently in the marked zone past the threshold.\n\nToo high, too fast or unstable? Press GO AROUND (G) — you get two. Landing short, overrunning or slamming down ends the flight!",
		"seed": 6702, "sfx_base": 330.0,
		"music_notes": [261.6, 329.6, 392.0, 440.0, 392.0, 329.6],
		"palette": {"bg_top": Color("#274b73"), "bg_bottom": Color("#a8d8f0"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#1d3a57")},
	}

func runway_len() -> float:
	return maxf(1500.0, 2300.0 - level * 110.0)

func stall_speed() -> float:
	return 52.0 if flaps else 62.0

func ideal_alt() -> float:
	return maxf(dist, 0.0) * 0.30 # ~3 degree glide path in ft per metre, eased for fun

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#bfe3f7"))
	_draw_plane(c + Vector2(-r * 0.05, -r * 0.30), r * 0.72, -0.10, true)
	# runway strip
	var ry := c.y + r * 0.72
	draw_colored_polygon(PackedVector2Array([Vector2(c.x - r * 1.05, ry + r * 0.3), Vector2(c.x - r * 0.45, ry), Vector2(c.x + r * 1.05, ry), Vector2(c.x + r * 1.05, ry + r * 0.3)]), Color("#37474f"))
	for i in 4:
		rr(Rect2(c.x - r * 0.3 + i * r * 0.38, ry + r * 0.11, r * 0.2, r * 0.07), Color.WHITE, r * 0.02)
	for i in 3:
		draw_circle(Vector2(c.x - r * 0.85 + i * r * 0.22, c.y + r * 0.38 - i * r * 0.16), r * 0.07, col("accent2"))

func _draw_plane(c: Vector2, s: float, ang: float, gear: bool) -> void:
	draw_set_transform(c, ang, Vector2.ONE)
	# tail fin + rear wing
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 1.15, -s * 0.05), Vector2(-s * 1.45, -s * 0.62), Vector2(-s * 1.05, -s * 0.62), Vector2(-s * 0.85, -s * 0.1)]), Color("#e6512e"))
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 1.25, s * 0.05), Vector2(-s * 1.55, s * 0.34), Vector2(-s * 1.05, s * 0.3), Vector2(-s * 0.9, s * 0.05)]), Color("#c23c1d"))
	# fuselage
	rr(Rect2(Vector2(-s * 1.25, -s * 0.30), Vector2(s * 2.5, s * 0.58)), Color("#f4f7fa"), s * 0.29, Color(0, 0, 0, 0.25), 2)
	draw_colored_polygon(PackedVector2Array([Vector2(s * 1.05, -s * 0.30), Vector2(s * 1.55, -s * 0.02), Vector2(s * 1.05, s * 0.28)]), Color("#e8eef2"))
	rr(Rect2(Vector2(-s * 1.25, s * 0.08), Vector2(s * 2.45, s * 0.13)), Color("#ff8a3d"), s * 0.06)
	# cockpit + windows
	rr(Rect2(Vector2(s * 0.92, -s * 0.26), Vector2(s * 0.42, s * 0.24)), Color("#16324a"), s * 0.10)
	for i in 7:
		draw_circle(Vector2(-s * 0.85 + i * s * 0.26, -s * 0.10), s * 0.065, Color("#7fd4f7"))
	# main wing + flap
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.05, s * 0.12), Vector2(s * 0.42, s * 0.12), Vector2(s * 0.05, s * 0.88), Vector2(-s * 0.42, s * 0.88)]), Color("#d7e3ec"))
	if flaps:
		draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.42, s * 0.88), Vector2(s * 0.05, s * 0.88), Vector2(-s * 0.05, s * 1.08), Vector2(-s * 0.52, s * 1.08)]), Color("#ff8a3d"))
	# engine
	rr(Rect2(Vector2(s * 0.28, s * 0.42), Vector2(s * 0.52, s * 0.30)), Color("#90a4ae"), s * 0.14)
	draw_circle(Vector2(s * 0.80, s * 0.57), s * 0.13, Color("#263238"))
	# gear
	if gear:
		for gx in [-0.55, 0.75]:
			draw_line(Vector2(s * gx, s * 0.26), Vector2(s * gx, s * 0.62), Color("#37474f"), s * 0.08)
			draw_circle(Vector2(s * gx, s * 0.70), s * 0.13, Color("#14181d"))
			draw_circle(Vector2(s * gx, s * 0.70), s * 0.06, Color("#cfd8dc"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	dist = 3000.0 + level * 180.0
	alt = dist * 0.30 + 60.0
	speed = 122.0
	vspeed = -430.0
	throttle = 0.42
	pitch = 0.0
	flaps = false
	phase = 0
	go_arounds = 2
	held.clear()
	keys_held.clear()
	gust_t = 1.5
	wind = 6.0 + level * 1.5
	set_hint("Follow the glide slope — FLAPS below 95 kt!")

func _pitch_input() -> float:
	var d := 0.0
	if held.get("up", false) or keys_held.get(KEY_UP, false):
		d += 1.0
	if held.get("down", false) or keys_held.get(KEY_DOWN, false):
		d -= 1.0
	return d

func game_button(id: String) -> bool:
	if phase != 0:
		return false
	match id:
		"thr_up":
			throttle = clampf(throttle + 0.12, 0.0, 1.0)
			play_sfx("click", 1.2)
			return true
		"thr_dn":
			throttle = clampf(throttle - 0.12, 0.0, 1.0)
			play_sfx("click", 0.9)
			return true
		"flaps":
			flaps = not flaps
			play_sfx("pop")
			floater(Vector2(W * 0.5, H * 0.30), "FLAPS " + ("DOWN" if flaps else "UP"), col("accent2"))
			return true
		"goaround":
			if go_arounds <= 0:
				play_sfx("hit")
				set_hint("No go-arounds left — land it!")
				return true
			go_arounds -= 1
			add_score(-60)
			dist = 2600.0 + level * 150.0
			alt = dist * 0.30 + 240.0
			speed = maxf(speed, 118.0)
			throttle = 0.85
			flaps = false
			play_sfx("shoot", 0.7)
			floater(Vector2(W * 0.5, H * 0.30), "GO AROUND!", col("accent2"))
			set_hint("Climbing away — set up the approach again")
			return true
	return false

func _touchdown() -> void:
	touchdown_vs = vspeed
	touchdown_zone = -dist
	if dist > 25.0:
		add_shake(15.0)
		play_sfx("explode")
		finish_game(false, "You landed " + str(int(dist)) + " m short of the runway!")
		phase = 2
		return
	if touchdown_zone > runway_len() - 120.0:
		add_shake(13.0)
		play_sfx("explode")
		finish_game(false, "You floated too long and overran the runway!")
		phase = 2
		return
	if vspeed < -780.0:
		add_shake(16.0)
		play_sfx("explode")
		burst(Vector2(W * 0.34, H * 0.80), Color("#ffb703"), 30, 380.0)
		finish_game(false, "Slammed down at " + str(int(-vspeed)) + " ft/min — gear collapsed!")
		phase = 2
		return
	phase = 1
	alt = 0.0
	play_sfx("splash", 0.8)
	add_shake(5.0)
	burst(Vector2(W * 0.34, H * 0.84), Color(1, 1, 1, 0.9), 16, 220.0)
	var gentle := clampf(1.0 - absf(vspeed) / 780.0, 0.0, 1.0)
	var zone_pts := 400
	if touchdown_zone >= 120.0 and touchdown_zone <= 480.0:
		zone_pts = 500
	elif touchdown_zone > 900.0:
		zone_pts = 220
	add_score(zone_pts + int(gentle * 500.0))
	floater(Vector2(W * 0.42, H * 0.58), "TOUCHDOWN!", col("accent2"))
	set_hint("Braking… roll to a stop")

func game_update(delta: float) -> void:
	# gusts / crosswind turbulence grows with level
	gust_t -= delta
	if gust_t <= 0.0:
		gust_t = rng.randf_range(1.6, 3.4)
		wind = clampf(6.0 + level * 1.5 + rng.randf_range(-1.0, 1.0) * (3.0 + level * 2.2), -6.0, 34.0)
	if phase == 1:
		speed = maxf(0.0, speed - delta * (16.0 + speed * 0.22))
		dist -= speed * 0.514 * delta
		vspeed = 0.0
		pitch = lerpf(pitch, 0.0, delta * 3.0)
		if -dist > runway_len():
			add_shake(12.0)
			play_sfx("explode")
			finish_game(false, "Ran out of runway while braking!")
			phase = 2
		elif speed <= 4.0:
			var grade := "a silky greaser" if touchdown_vs > -220.0 else ("a firm arrival" if touchdown_vs > -480.0 else "a heavy thump")
			add_score(150 + go_arounds * 60)
			finish_game(true, "Stopped safely after " + grade + " (" + str(int(-touchdown_vs)) + " ft/min, zone " + str(int(touchdown_zone)) + " m).")
			phase = 2
		return
	if phase != 0:
		return
	var pin := _pitch_input()
	pitch = lerpf(pitch, pin, 1.0 - exp(-5.0 * delta))
	# airspeed: thrust vs drag (flaps + nose-up bleed speed)
	var accel := throttle * 26.0 - 9.0 - (7.0 if flaps else 0.0) - pitch * 13.0 - maxf(speed - 95.0, 0.0) * 0.16
	speed = clampf(speed + accel * delta, 34.0, 185.0)
	var stalled := speed < stall_speed()
	if stalled:
		stall_warn += delta
		if stall_warn > 0.55:
			stall_warn = 0.0
			play_sfx("hit", 1.5)
			add_shake(3.0)
	else:
		stall_warn = 0.0
	# vertical speed from pitch, energy and stall sink
	var target_vs := pitch * 950.0 + (speed - 88.0) * 9.0 - 330.0
	if flaps:
		target_vs += 130.0
	if stalled:
		target_vs = -1450.0
		pitch = lerpf(pitch, -0.7, delta * 2.0)
	target_vs += sin(time * 2.3) * (14.0 + level * 9.0) # turbulence
	vspeed = lerpf(vspeed, target_vs, 1.0 - exp(-1.9 * delta))
	alt += vspeed / 60.0 * delta
	var ground_speed := maxf(speed - wind, 20.0)
	dist -= ground_speed * 0.514 * delta
	if alt <= 0.0:
		alt = 0.0
		_touchdown()

func _zone_rects() -> Dictionary:
	var by := bottom_y() - 118.0 * S
	return {
		"down": Rect2(margin(), by, 96.0 * S, 104.0 * S),
		"up": Rect2(margin() + 106.0 * S, by, 96.0 * S, 104.0 * S),
	}

func game_press(p: Vector2) -> void:
	for id in _zone_rects():
		if Rect2(_zone_rects()[id]).has_point(p):
			held[id] = true

func game_drag(p: Vector2, _rel: Vector2) -> void:
	for id in _zone_rects():
		held[id] = Rect2(_zone_rects()[id]).has_point(p)
	# throttle slider drag on the right rail
	var rail := Rect2(W - margin() - 74.0 * S, H * 0.30, 74.0 * S, H * 0.34)
	if rail.has_point(p) and phase == 0:
		throttle = clampf(1.0 - (p.y - rail.position.y) / rail.size.y, 0.0, 1.0)

func game_release(_p: Vector2) -> void:
	held.clear()

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if not pressed:
		return
	if k == KEY_W:
		game_button("thr_up")
	elif k == KEY_S:
		game_button("thr_dn")
	elif k == KEY_F:
		game_button("flaps")
	elif k == KEY_G:
		game_button("goaround")

func setup_demo() -> void:
	score = 260
	dist = 1150.0
	alt = ideal_alt() + 18.0
	speed = 79.0
	vspeed = -455.0
	throttle = 0.34
	flaps = true
	pitch = 0.12
	wind = 11.0

func plane_screen_y() -> float:
	# nonlinear altitude so ground stays in view on final
	return H * 0.84 - clampf(sqrt(maxf(alt, 0.0)) * 17.0, 0.0, H * 0.52) * S

func game_draw() -> void:
	var ground_y := H * 0.84
	var plane_x := W * 0.34
	var py := plane_screen_y() if phase == 0 else ground_y - 46.0 * S
	# distant hills + fields scrolling with distance
	for layer in 2:
		var base := ground_y - (54.0 - layer * 30.0) * S
		var colr := Color("#5d8a68") if layer == 0 else Color("#6fae5e")
		var pts := PackedVector2Array()
		pts.append(Vector2(0, ground_y + 4))
		for i in 25:
			var wx := dist * (0.10 + layer * 0.12) + i * 130.0
			pts.append(Vector2(i * W / 24.0, base - (sin(wx * 0.011 + layer * 2.0) * 0.5 + 0.5) * (46.0 - layer * 18.0) * S))
		pts.append(Vector2(W, ground_y + 4))
		draw_colored_polygon(pts, colr)
	draw_rect(Rect2(0, ground_y, W, H - ground_y), Color("#4c8a4a"))
	# runway: threshold screen x from distance (compressed scale)
	var scale_px := 0.30 * S # px per metre near the field
	var thr_x := plane_x + dist * scale_px
	var rwy_end_x := thr_x + runway_len() * scale_px
	if rwy_end_x > -80.0 and thr_x < W + 80.0:
		var rx0 := maxf(thr_x, -80.0)
		var rx1 := minf(rwy_end_x, W + 80.0)
		draw_rect(Rect2(rx0, ground_y, rx1 - rx0, 52.0 * S), Color("#37474f"))
		# threshold piano keys + touchdown zone
		for i in 5:
			draw_rect(Rect2(thr_x + 10.0 * S, ground_y + (5 + i * 10) * S, 52.0 * S, 6.0 * S), Color.WHITE)
		var zone_x0 := thr_x + 120.0 * scale_px
		var zone_x1 := thr_x + 480.0 * scale_px
		draw_rect(Rect2(zone_x0, ground_y + 2.0 * S, zone_x1 - zone_x0, 48.0 * S), Color(0.2, 0.95, 0.45, 0.30))
		text_center("TOUCHDOWN ZONE", Vector2((zone_x0 + zone_x1) / 2.0, ground_y - 20.0 * S), 22.0 * S, Color.WHITE, 300.0 * S)
		var dash_x := thr_x + 90.0 * S
		while dash_x < rx1 - 40.0 * S:
			if dash_x > rx0:
				draw_rect(Rect2(dash_x, ground_y + 23.0 * S, 44.0 * S, 6.0 * S), Color(1, 1, 1, 0.85))
			dash_x += 96.0 * S
		# PAPI lights beside threshold
		var err := alt - ideal_alt()
		var reds := 2
		if err > 130.0:
			reds = 0
		elif err > 45.0:
			reds = 1
		elif err < -130.0:
			reds = 4
		elif err < -45.0:
			reds = 3
		for i in 4:
			var lp := Vector2(thr_x - 26.0 * S, ground_y - 8.0 * S - i * 4.0 * S)
			draw_circle(lp + Vector2(i * 20.0 * S, 0), 8.0 * S, Color("#ff3b30") if i < reds else Color.WHITE)
		# windsock
		var sock := Vector2(thr_x - 90.0 * S, ground_y)
		draw_line(sock, sock + Vector2(0, -64) * S, Color.WHITE, 4.0 * S)
		var flap := sin(time * 6.0) * 6.0 * S
		draw_colored_polygon(PackedVector2Array([sock + Vector2(0, -64) * S, sock + Vector2(52, -56) * S + Vector2(0, flap), sock + Vector2(0, -46) * S]), Color("#ff8a3d"))
	# approach lights leading to threshold
	for i in range(1, 7):
		var lx := thr_x - i * 150.0 * scale_px * 2.2
		if lx > 0.0 and lx < W:
			draw_circle(Vector2(lx, ground_y + 8.0 * S), 6.0 * S, Color("#fff7ae", 0.55 + 0.4 * sin(time * 4.0 - i)))
	# clouds
	for i in 6:
		var cx := fmod(i * W * 0.23 - dist * 0.35 * S + time * 8.0, W + 300.0 * S) - 150.0 * S
		var cy := H * (0.16 + 0.09 * float(i % 3))
		for o in [Vector2(-56, 10), Vector2(0, -14), Vector2(58, 10)]:
			draw_circle(Vector2(cx, cy) + o * S, 36.0 * S, Color(1, 1, 1, 0.8))
	# weather: rain streaks from level 3, fog band from level 5
	if level >= 3 and phase == 0:
		var rrng := RandomNumberGenerator.new()
		rrng.seed = rain_seed + int(time * 9.0)
		for i in 70:
			var rp := Vector2(rrng.randf() * W, rrng.randf() * H * 0.85)
			draw_line(rp, rp + Vector2(-9, 30) * S, Color(0.75, 0.88, 1.0, 0.4), 2.5 * S)
	if level >= 5:
		draw_rect(Rect2(0, ground_y - 130.0 * S, W, 130.0 * S), Color(0.92, 0.96, 1.0, 0.20))
	# glide-slope dots (right of plane)
	if phase == 0:
		var err := clampf((alt - ideal_alt()) / 70.0, -2.4, 2.4)
		var gx := W * 0.60
		var gy := H * 0.34
		rr(Rect2(gx - 26.0 * S, gy - 92.0 * S, 52.0 * S, 184.0 * S), Color(0, 0, 0, 0.35), 16.0 * S)
		for i in range(-2, 3):
			draw_arc(Vector2(gx, gy + i * 36.0 * S), 10.0 * S, 0, TAU, 20, Color(1, 1, 1, 0.65), 3.0 * S)
		draw_circle(Vector2(gx, gy - err * 36.0 * S), 13.0 * S, Color("#2ee66b") if absf(err) < 0.7 else col("accent2"))
		text_center("GLIDE", Vector2(gx, gy + 118.0 * S), 22.0 * S, Color.WHITE, 120.0 * S)
	# plane + shadow
	var shadow_a := clampf(0.4 - alt / 2600.0, 0.05, 0.4)
	draw_circle(Vector2(plane_x, ground_y + 26.0 * S), 74.0 * S, Color(0, 0, 0, shadow_a * 0.55))
	_draw_plane(Vector2(plane_x, py), 74.0 * S, -pitch * 0.20 + clampf(vspeed / 5200.0, -0.16, 0.16), alt < 420.0 or phase == 1)
	if speed < stall_speed() and phase == 0:
		text_center("STALL — NOSE DOWN, ADD POWER!", Vector2(W * 0.5, H * 0.24), 34.0 * S, Color("#ff6b6b"), 700.0 * S)
	# HUD
	hud("SCORE  " + str(score), "RWY " + str(maxi(int(dist), 0)) + " m")
	chip(Rect2(W - margin() - 268.0 * S, top_y(), 190.0 * S, 54.0 * S), "WIND " + str(int(wind)) + " kt", 25.0)
	var gauges := "SPD " + str(int(speed)) + " kt    ALT " + str(maxi(int(alt), 0)) + " ft    V/S " + str(int(vspeed))
	chip(Rect2(W * 0.5 - 290.0 * S, top_y() + 66.0 * S, 580.0 * S, 50.0 * S), gauges, 26.0)
	# throttle rail (draggable) + buttons
	var rail := Rect2(W - margin() - 74.0 * S, H * 0.30, 74.0 * S, H * 0.34)
	rr(rail, Color(0, 0, 0, 0.38), 18.0 * S, Color(1, 1, 1, 0.4), 2)
	var fill_h := rail.size.y * throttle
	rr(Rect2(rail.position + Vector2(7, rail.size.y - fill_h + 4) * S, Vector2(rail.size.x - 14.0 * S, maxf(fill_h - 8.0 * S, 6.0 * S))), col("accent"), 12.0 * S)
	text_center("THR", Vector2(rail.get_center().x, rail.position.y - 24.0 * S), 24.0 * S, Color.WHITE, 100.0 * S)
	text_center(str(int(throttle * 100.0)) + "%", Vector2(rail.get_center().x, rail.end.y + 26.0 * S), 24.0 * S, Color.WHITE, 110.0 * S)
	var by := bottom_y() - 118.0 * S
	add_button("thr_dn", Rect2(W - margin() - 286.0 * S, by, 88.0 * S, 104.0 * S), "THR -", Color(0, 0, 0, 0.42), Color.WHITE, 25.0)
	add_button("thr_up", Rect2(W - margin() - 190.0 * S, by, 88.0 * S, 104.0 * S), "THR +", col("accent"), Color.WHITE, 25.0)
	add_button("flaps", Rect2(W - margin() - 94.0 * S, by, 94.0 * S, 104.0 * S), "FLAP " + ("DN" if flaps else "UP"), Color("#2a9d8f") if flaps else Color(0, 0, 0, 0.42), Color.WHITE, 23.0)
	add_button("goaround", Rect2(margin(), top_y() + 70.0 * S, 232.0 * S, 62.0 * S), "GO AROUND (" + str(go_arounds) + ")", Color("#e63946") if go_arounds > 0 else Color(0, 0, 0, 0.35), Color.WHITE, 25.0)
	# pitch pads
	var zones := _zone_rects()
	var labels := {"down": "NOSE -", "up": "NOSE +"}
	for id in zones:
		var r: Rect2 = zones[id]
		var on: bool = held.get(id, false)
		rr(r, Color(col("accent2"), 0.95) if on else Color(0, 0, 0, 0.38), 24.0 * S, Color(1, 1, 1, 0.5), 2)
		text_center(str(labels[id]), r.get_center(), 27.0 * S, Color("#263238") if on else Color.WHITE, r.size.x)
