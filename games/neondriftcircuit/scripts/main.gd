extends "res://scripts/framework.gd"
# Neon Drift Circuit — top-down drift physics, ordered gates, laps vs clock.

var car_pos := Vector2.ZERO
var vel := Vector2.ZERO
var heading: float = 0.0
var lap: int = 1
var laps_target: int = 3
var next_gate: int = 1
var clock: float = 90.0
var elapsed: float = 0.0
var drift_bank: float = 0.0
var drift_total: int = 0
var off_track: bool = false
var smoke_timer: float = 0.0
var touch_steer: int = 0
var key_steer: int = 0
var key_brake: bool = false
var finished: bool = false
var skid: Array = [] # {p, t}

const GATES := 8
const POINTS := 72

func config() -> Dictionary:
	return {
		"title": "Neon Drift Circuit",
		"tagline": "Slide the neon corners and beat the clock!",
		"howto": "Hold the left or right side of the screen to steer. Your car accelerates on its own — hold BRAKE to tighten a turn.\n\nSteer hard at speed to drift: sideways slides earn drift points. Pass through the glowing checkpoint gates in order to complete laps before the clock runs out. Grass slows you down, so stay on the neon asphalt!",
		"seed": 5202, "sfx_base": 340.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 293.7, 246.9],
		"palette": {"bg_top": Color("#0b0620"), "bg_bottom": Color("#1d0b3d"), "accent": Color("#ff2e88"), "accent2": Color("#00e5ff"), "panel": Color("#1a1033")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * float(i) / 32.0
		pts.append(c + Vector2(cos(a) * r * 0.92, sin(a) * r * 0.66))
	draw_polyline(pts, col("accent2"), r * 0.3, true)
	draw_polyline(pts, Color("#141428"), r * 0.2, true)
	_draw_car(c + Vector2(r * 0.55, -r * 0.52), r * 0.34, 0.5)

func track_half() -> float:
	return maxf(58.0, 82.0 - float(level) * 4.0) * S

func center_point(i: int) -> Vector2:
	var a := TAU * float(posmod(i, POINTS)) / float(POINTS)
	var wob := 1.0 + 0.10 * sin(a * 3.0 + float(level) * 0.7) + 0.05 * sin(a * 5.0)
	var rx := W * 0.385 * wob
	var ry := H * 0.335 * (2.0 - wob) * 0.96
	return Vector2(W / 2.0 + cos(a) * rx, H * 0.52 + sin(a) * ry)

func gate_point(g: int) -> Vector2:
	return center_point(g * POINTS / GATES)

func gate_tangent(g: int) -> Vector2:
	var i := g * POINTS / GATES
	return (center_point(i + 2) - center_point(i - 2)).normalized()

func dist_to_track(p: Vector2) -> float:
	var best := 1e9
	for i in POINTS:
		var a := center_point(i)
		var b := center_point(i + 1)
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

func brake_held() -> bool:
	return key_brake or press_id == "brake"

func game_start() -> void:
	laps_target = 2 + mini(2, level - 1)
	clock = float(laps_target) * maxf(24.0, 36.0 - float(level) * 2.0)
	elapsed = 0.0
	lap = 1
	next_gate = 1
	drift_bank = 0.0
	drift_total = 0
	finished = false
	touch_steer = 0
	key_steer = 0
	key_brake = false
	skid.clear()
	car_pos = gate_point(0)
	var tan0 := gate_tangent(0)
	heading = tan0.angle()
	vel = tan0 * 260.0 * S
	set_hint("Hold left / right side to steer — chase the glowing gate!")

func game_press(p: Vector2) -> void:
	if p.y < top_y() + 80.0 * S:
		return
	touch_steer = -1 if p.x < W / 2.0 else 1

func game_drag(p: Vector2, _rel: Vector2) -> void:
	touch_steer = -1 if p.x < W / 2.0 else 1

func game_release(_p: Vector2) -> void:
	touch_steer = 0

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_A]:
		key_steer = -1 if pressed else (0 if key_steer < 0 else key_steer)
	elif k in [KEY_RIGHT, KEY_D]:
		key_steer = 1 if pressed else (0 if key_steer > 0 else key_steer)
	elif k in [KEY_DOWN, KEY_S, KEY_SPACE]:
		key_brake = pressed

func game_button(id: String) -> bool:
	return id == "brake"

func game_update(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	clock -= delta
	if clock <= 0.0:
		finished = true
		finish_game(false, "Time up on lap " + str(lap) + " of " + str(laps_target) + " with " + str(drift_total) + " drift points!")
		return
	var steer := touch_steer if touch_steer != 0 else key_steer
	var speed := vel.length()
	var forward := Vector2(cos(heading), sin(heading))
	var fwd_speed := vel.dot(forward)
	# steering scales with speed, sharper when braking
	var turn := (2.35 if brake_held() else 1.85) * clampf(speed / (420.0 * S), 0.25, 1.15)
	heading += float(steer) * turn * delta * (1.0 if fwd_speed >= 0.0 else -1.0)
	forward = Vector2(cos(heading), sin(heading))
	var right := Vector2(-forward.y, forward.x)
	var vf := vel.dot(forward)
	var vr := vel.dot(right)
	off_track = dist_to_track(car_pos) > track_half()
	# engine / brake / drag
	if brake_held():
		vf -= 620.0 * S * delta
	else:
		vf += 540.0 * S * delta
	var max_speed := (330.0 if off_track else 640.0 + float(level) * 22.0) * S
	vf -= vf * (0.55 if off_track else 0.22) * delta
	vf = clampf(vf, -120.0 * S, max_speed)
	# grip: lateral velocity bleeds off; hard steering + brake = drift
	var grip := 3.2 if (steer != 0 and brake_held()) else (5.2 if steer != 0 else 8.0)
	vr = lerpf(vr, 0.0, 1.0 - exp(-grip * delta))
	vel = forward * vf + right * vr
	car_pos += vel * delta
	car_pos.x = clampf(car_pos.x, 36.0 * S, W - 36.0 * S)
	car_pos.y = clampf(car_pos.y, top_y() + 66.0 * S, bottom_y() - 30.0 * S)
	# drift scoring: slip between heading and velocity
	var slip := 0.0
	if speed > 300.0 * S:
		slip = absf(angle_difference(heading, vel.angle()))
	if slip > 0.32 and not off_track:
		drift_bank += slip * speed / S * delta * 0.55
		smoke_timer -= delta
		if smoke_timer <= 0.0:
			smoke_timer = 0.05
			skid.append({"p": car_pos - forward * 26.0 * S, "t": 0.0})
			if skid.size() > 90:
				skid.pop_front()
			burst(car_pos - forward * 30.0 * S, Color(1, 1, 1, 0.65), 2, 70.0)
		if drift_bank >= 60.0:
			var pts := int(drift_bank)
			drift_bank = 0.0
			drift_total += pts
			add_score(pts)
			floater(car_pos + Vector2(0, -64) * S, "DRIFT +" + str(pts), col("accent2"))
			play_sfx("splash", 1.6)
	else:
		if drift_bank >= 25.0:
			var pts2 := int(drift_bank)
			drift_total += pts2
			add_score(pts2)
			floater(car_pos + Vector2(0, -64) * S, "DRIFT +" + str(pts2), col("accent2"))
		drift_bank = 0.0
	for sk in skid:
		sk["t"] = float(sk["t"]) + delta
	skid = skid.filter(func(sk): return float(sk["t"]) < 2.4)
	if off_track and speed > 260.0 * S:
		add_shake(1.6)
	# checkpoint gates in order
	if car_pos.distance_to(gate_point(next_gate)) < track_half() * 1.25:
		var g := next_gate
		next_gate = (next_gate + 1) % GATES
		add_score(50)
		clock += 2.0
		play_sfx("coin", 1.1)
		burst(gate_point(g), col("accent"), 14, 220.0)
		if g == 0:
			if lap >= laps_target:
				finished = true
				var bonus := int(clock) * 15
				add_score(300 + bonus)
				finish_game(true, str(laps_target) + " laps in " + str(int(elapsed)) + "s, " + str(drift_total) + " drift points, time bonus +" + str(bonus) + "!", "Drift Champion!")
				return
			lap += 1
			floater(car_pos + Vector2(0, -80) * S, "LAP " + str(lap) + "!", col("accent2"))
			play_sfx("match")
		else:
			floater(gate_point(g) + Vector2(0, -70) * S, "GATE +50  +2s", Color.WHITE)

func setup_demo() -> void:
	laps_target = 3
	lap = 2
	next_gate = 4
	clock = 47.0
	elapsed = 31.0
	drift_total = 260
	score = 910
	var i := POINTS * 3 / 8 + 4
	car_pos = center_point(i)
	var tan1 := (center_point(i + 2) - center_point(i - 2)).normalized()
	heading = tan1.angle() + 0.42 # mid-drift pose
	vel = tan1 * 560.0 * S
	skid.clear()
	for j in 14:
		skid.append({"p": center_point(i - j) + Vector2(10, 14) * S, "t": float(j) * 0.12})

func _draw_car(c: Vector2, sc: float, rot: float) -> void:
	draw_set_transform(c, rot, Vector2.ONE)
	draw_circle(Vector2(4, 6) * S, sc * 0.95, Color(0, 0, 0, 0.35))
	for wx in [-0.55, 0.55]:
		for wy in [-0.52, 0.52]:
			rr(Rect2(Vector2(wx, wy) * sc - Vector2(sc * 0.2, sc * 0.13), Vector2(sc * 0.4, sc * 0.26)), Color("#0c0c14"), sc * 0.08)
	rr(Rect2(Vector2(-sc, -sc * 0.52), Vector2(sc * 2.0, sc * 1.04)), Color("#ff2e88"), sc * 0.34, Color(1, 1, 1, 0.5), 2)
	rr(Rect2(Vector2(-sc * 0.42, -sc * 0.4), Vector2(sc * 0.78, sc * 0.8)), Color("#141428"), sc * 0.26)
	rr(Rect2(Vector2(sc * 0.18, -sc * 0.4), Vector2(sc * 0.2, sc * 0.8)), Color("#7fd4f7"), sc * 0.1)
	rr(Rect2(Vector2(-sc * 1.02, -sc * 0.1), Vector2(sc * 2.04, sc * 0.2)), Color.WHITE, sc * 0.08)
	rr(Rect2(Vector2(-sc * 1.08, -sc * 0.62), Vector2(sc * 0.22, sc * 1.24)), Color("#00e5ff"), sc * 0.08)
	draw_circle(Vector2(sc * 0.88, -sc * 0.34), sc * 0.13, Color("#fff7ae"))
	draw_circle(Vector2(sc * 0.88, sc * 0.34), sc * 0.13, Color("#fff7ae"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_draw() -> void:
	# neon grid floor
	var grid := 64.0 * S
	var gx := grid
	while gx < W:
		draw_line(Vector2(gx, 0), Vector2(gx, H), Color(0.35, 0.2, 0.8, 0.16), 2.0)
		gx += grid
	var gy := grid
	while gy < H:
		draw_line(Vector2(0, gy), Vector2(W, gy), Color(0.35, 0.2, 0.8, 0.16), 2.0)
		gy += grid
	# infield glow disc
	draw_circle(Vector2(W / 2.0, H * 0.52), H * 0.2, Color(col("accent"), 0.08))
	text_center("NEON DRIFT", Vector2(W / 2.0, H * 0.5), 34.0 * S, Color(1, 1, 1, 0.2), 420.0 * S)
	text_center("CIRCUIT", Vector2(W / 2.0, H * 0.5 + 40.0 * S), 34.0 * S, Color(1, 1, 1, 0.2), 420.0 * S)
	# track: glow edge, asphalt, centre dashes
	var pts := PackedVector2Array()
	for i in POINTS + 1:
		pts.append(center_point(i))
	draw_polyline(pts, Color(col("accent2"), 0.55), track_half() * 2.0 + 18.0 * S, true)
	draw_polyline(pts, Color("#191930"), track_half() * 2.0, true)
	draw_polyline(pts, Color(col("accent"), 0.8), 5.0 * S, true)
	for i in range(0, POINTS, 2):
		draw_line(center_point(i), center_point(i + 1), Color(1, 1, 1, 0.35), 4.0 * S)
	# skid marks
	for sk in skid:
		var a := 0.5 * (1.0 - float(sk["t"]) / 2.4)
		draw_circle(Vector2(sk["p"]), 9.0 * S, Color(0, 0, 0, a))
	# start line
	var s0 := gate_point(0)
	var st := gate_tangent(0)
	var sn := Vector2(-st.y, st.x)
	for j in 6:
		var off := lerpf(-track_half(), track_half(), float(j) / 6.0)
		var cell := s0 + sn * off
		rr(Rect2(cell - Vector2(9, 9) * S, Vector2(18, 18) * S), Color.WHITE if j % 2 == 0 else Color("#141428"), 3.0 * S)
	# gates
	for g in GATES:
		var gp := gate_point(g)
		var gt := gate_tangent(g)
		var gn := Vector2(-gt.y, gt.x)
		var is_next := g == next_gate
		var gc := col("accent") if is_next else Color(0.45, 0.5, 0.7, 0.55)
		for side in [-1.0, 1.0]:
			var pp: Vector2 = gp + gn * side * track_half()
			if is_next:
				draw_circle(pp, (20.0 + 5.0 * sin(time * 6.0)) * S, Color(gc, 0.35))
			draw_circle(pp, 13.0 * S, gc)
			draw_circle(pp, 6.0 * S, Color.WHITE)
		if is_next:
			draw_line(gp - gn * track_half(), gp + gn * track_half(), Color(gc, 0.75), 5.0 * S)
			var bob := sin(time * 5.0) * 8.0 * S
			var ap := gp + Vector2(0, -64.0 * S + bob)
			draw_colored_polygon(PackedVector2Array([ap + Vector2(-18, -16) * S, ap + Vector2(18, -16) * S, ap + Vector2(0, 14) * S]), col("accent2"))
			text_center(str(g), gp, 26.0 * S, Color.WHITE, 60.0 * S)
	# car with underglow + exhaust
	draw_circle(car_pos, 52.0 * S, Color(col("accent2"), 0.22))
	var fwd := Vector2(cos(heading), sin(heading))
	for side in [-1.0, 1.0]:
		var ep: Vector2 = car_pos - fwd * 44.0 * S + Vector2(-fwd.y, fwd.x) * side * 14.0 * S
		var fl: float = (22.0 + 10.0 * sin(time * 32.0 + side)) * S
		draw_colored_polygon(PackedVector2Array([ep + Vector2(-fwd.y, fwd.x) * 7.0 * S, ep - Vector2(-fwd.y, fwd.x) * 7.0 * S, ep - fwd * fl]), Color(0.2, 0.85, 1, 0.85))
	_draw_car(car_pos, 40.0 * S, heading)
	if off_track:
		text_center("OFF TRACK!", Vector2(W / 2.0, top_y() + 96.0 * S), 30.0 * S, Color("#ffb3a0"), 360.0 * S)
	# HUD
	hud("SCORE  " + str(score), "LAP " + str(lap) + "/" + str(laps_target))
	var tc := Color("#ff4757") if clock < 10.0 else Color.WHITE
	chip(Rect2(W - margin() - 216.0 * S, top_y(), 138.0 * S, 54.0 * S), "⏱ " + str(maxi(0, int(ceil(clock)))) + "s", 27.0)
	if clock < 10.0:
		text_center("HURRY!", Vector2(W - margin() - 147.0 * S, top_y() + 84.0 * S), 24.0 * S, tc, 160.0 * S)
	chip(Rect2(margin(), top_y() + 66.0 * S, 210.0 * S, 44.0 * S), "DRIFT " + str(drift_total), 23.0)
	chip(Rect2(W / 2.0 - 105.0 * S, top_y() + 66.0 * S, 210.0 * S, 44.0 * S), "GATE " + str(next_gate) + " / " + str(GATES - 1), 23.0)
	# steer zone hints + brake button
	var steer := touch_steer if touch_steer != 0 else key_steer
	text_center("◀", Vector2(margin() + 52.0 * S, bottom_y() - 52.0 * S), 58.0 * S, Color(1, 1, 1, 0.85 if steer < 0 else 0.35), 110.0 * S)
	text_center("STEER", Vector2(margin() + 52.0 * S, bottom_y() - 104.0 * S), 20.0 * S, Color(1, 1, 1, 0.5), 110.0 * S)
	text_center("▶", Vector2(W - margin() - 52.0 * S, bottom_y() - 52.0 * S), 58.0 * S, Color(1, 1, 1, 0.85 if steer > 0 else 0.35), 110.0 * S)
	text_center("STEER", Vector2(W - margin() - 52.0 * S, bottom_y() - 104.0 * S), 20.0 * S, Color(1, 1, 1, 0.5), 110.0 * S)
	add_button("brake", Rect2(W / 2.0 - 92.0 * S, bottom_y() - 96.0 * S, 184.0 * S, 82.0 * S), "BRAKE", Color(0.75, 0.16, 0.35, 0.88), Color.WHITE, 30.0)
