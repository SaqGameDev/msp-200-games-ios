extends "res://scripts/framework.gd"
# Taxi City Pickup — collect passengers, deliver fast and smooth, hit the shift target.

var taxi_pos := Vector2.ZERO
var taxi_ang: float = 0.0
var speed: float = 0.0
var steer_touch: float = 0.0
var throttle_touch: float = 0.0
var steer_key: float = 0.0
var throttle_key: float = 0.0
var traffic: Array = [] # {pos, ang, speed, color, lane_off}
var phase: int = 0 # 0 to pickup, 1 to destination
var target_pos := Vector2.ZERO
var patience: float = 30.0
var patience_max: float = 30.0
var trip_dist: float = 0.0
var smoothness: float = 100.0
var earnings: int = 0
var target_earn: int = 300
var shift_time: float = 150.0
var fares_done: int = 0
var hit_cd: float = 0.0
var honk_cd: float = 0.0
var passenger_name: String = "Mia"

const NAMES := ["Mia", "Leo", "Ava", "Sam", "Nia", "Omar", "Ivy", "Eli"]
const TRAFFIC_COLORS := [Color("#e63946"), Color("#2a9d8f"), Color("#9b5de5"), Color("#f4f1de"), Color("#4361ee")]

func config() -> Dictionary:
	return {
		"title": "Taxi City Pickup",
		"tagline": "Pick up, drop off, beat the shift target!",
		"howto": "Hold GAS to drive, REV to brake and reverse, and steer with the arrows.\n\nStop inside the glowing ring to pick up your passenger, then stop at their destination before patience runs out. Fast, smooth trips earn big tips — bumps and kerbs cost you. Earn the shift target before time runs out!",
		"seed": 6303, "sfx_base": 380.0,
		"music_notes": [329.6, 392.0, 440.0, 523.3, 440.0, 392.0],
		"palette": {"bg_top": Color("#14213d"), "bg_bottom": Color("#3a506b"), "accent": Color("#ffd60a"), "accent2": Color("#00e5ff"), "panel": Color("#1d2f4a")},
	}

func city() -> Rect2:
	return Rect2(36.0 * S, top_y() + 112.0 * S, W - 72.0 * S, bottom_y() - top_y() - 248.0 * S)

func v_roads() -> Array:
	var c := city()
	return [c.position.x + 70.0 * S, W * 0.36, W * 0.64, c.end.x - 70.0 * S]

func h_roads() -> Array:
	var c := city()
	return [c.position.y + 62.0 * S, c.get_center().y, c.end.y - 62.0 * S]

func blocks() -> Array:
	# Building blocks between the roads.
	var c := city()
	var vs := v_roads()
	var hs := h_roads()
	var out: Array = []
	var road_half := 52.0 * S
	for i in range(vs.size() - 1):
		for j in range(hs.size() - 1):
			var x0: float = float(vs[i]) + road_half
			var x1: float = float(vs[i + 1]) - road_half
			var y0: float = float(hs[j]) + road_half
			var y1: float = float(hs[j + 1]) - road_half
			if x1 - x0 > 60.0 * S and y1 - y0 > 40.0 * S:
				out.append(Rect2(x0, y0, x1 - x0, y1 - y0))
	return out

func _road_point(min_dist_from: Vector2, min_dist: float) -> Vector2:
	for tries in 24:
		var p: Vector2
		if rng.randf() < 0.5:
			var vs := v_roads()
			p = Vector2(float(vs[rng.randi_range(0, vs.size() - 1)]) + rng.randf_range(-26.0, 26.0) * S,
				rng.randf_range(city().position.y + 50.0 * S, city().end.y - 50.0 * S))
		else:
			var hs := h_roads()
			p = Vector2(rng.randf_range(city().position.x + 60.0 * S, city().end.x - 60.0 * S),
				float(hs[rng.randi_range(0, hs.size() - 1)]) + rng.randf_range(-26.0, 26.0) * S)
		if p.distance_to(min_dist_from) >= min_dist:
			return p
	return Vector2(W * 0.5, h_roads()[1])

func _new_passenger() -> void:
	phase = 0
	passenger_name = NAMES[rng.randi_range(0, NAMES.size() - 1)]
	target_pos = _road_point(taxi_pos, 320.0 * S)
	patience_max = clampf(34.0 - level * 2.0, 20.0, 34.0)
	patience = patience_max
	smoothness = 100.0
	set_hint("Pick up " + passenger_name + " — follow the arrow, stop in the ring")

func game_start() -> void:
	taxi_pos = Vector2(W * 0.36, h_roads()[1])
	taxi_ang = 0.0
	speed = 0.0
	steer_touch = 0.0
	throttle_touch = 0.0
	steer_key = 0.0
	throttle_key = 0.0
	earnings = 0
	fares_done = 0
	target_earn = 260 + level * 90
	shift_time = 150.0
	hit_cd = 0.0
	honk_cd = 0.0
	traffic.clear()
	var n := mini(3 + level, 8)
	for i in n:
		var horizontal := i % 2 == 0
		var dir_sign := 1.0 if i % 4 < 2 else -1.0
		var pos: Vector2
		var ang: float
		if horizontal:
			var hs := h_roads()
			pos = Vector2(rng.randf_range(city().position.x + 80.0 * S, city().end.x - 80.0 * S),
				float(hs[rng.randi_range(0, hs.size() - 1)]) - dir_sign * 26.0 * S)
			ang = 0.0 if dir_sign > 0.0 else PI
		else:
			var vs := v_roads()
			pos = Vector2(float(vs[rng.randi_range(0, vs.size() - 1)]) + dir_sign * 26.0 * S,
				rng.randf_range(city().position.y + 70.0 * S, city().end.y - 70.0 * S))
			ang = PI / 2.0 if dir_sign > 0.0 else -PI / 2.0
		traffic.append({"pos": pos, "ang": ang, "speed": rng.randf_range(95.0, 150.0) * S,
			"color": TRAFFIC_COLORS[i % TRAFFIC_COLORS.size()], "slow": 0.0})
	_new_passenger()

func _zone_rects() -> Dictionary:
	var y := bottom_y() - 118.0 * S
	return {"left": Rect2(margin(), y, 110.0 * S, 104.0 * S),
		"right": Rect2(margin() + 126.0 * S, y, 110.0 * S, 104.0 * S),
		"rev": Rect2(W - margin() - 272.0 * S, y, 128.0 * S, 104.0 * S),
		"gas": Rect2(W - margin() - 128.0 * S, y, 128.0 * S, 104.0 * S)}

func game_press(pos: Vector2) -> void:
	var z := _zone_rects()
	if Rect2(z["left"]).has_point(pos):
		steer_touch = -1.0
	elif Rect2(z["right"]).has_point(pos):
		steer_touch = 1.0
	elif Rect2(z["gas"]).has_point(pos):
		throttle_touch = 1.0
	elif Rect2(z["rev"]).has_point(pos):
		throttle_touch = -1.0

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	game_press(pos)

func game_release(_pos: Vector2) -> void:
	steer_touch = 0.0
	throttle_touch = 0.0

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_A]:
		steer_key = -1.0 if pressed else 0.0
	elif k in [KEY_RIGHT, KEY_D]:
		steer_key = 1.0 if pressed else 0.0
	elif k in [KEY_UP, KEY_W]:
		throttle_key = 1.0 if pressed else 0.0
	elif k in [KEY_DOWN, KEY_S, KEY_SPACE]:
		throttle_key = -1.0 if pressed else 0.0

func game_button(id: String) -> bool:
	if id == "honk" and honk_cd <= 0.0:
		honk_cd = 2.0
		play_sfx("bounce", 0.65)
		floater(taxi_pos + Vector2(0, -58.0 * S), "BEEP BEEP!", col("accent"))
		for car in traffic:
			if Vector2(car["pos"]).distance_to(taxi_pos) < 260.0 * S:
				car["slow"] = 1.6
		return true
	return false

func _bump(at: Vector2, label: String, smooth_loss: float) -> void:
	if hit_cd > 0.0:
		return
	hit_cd = 0.8
	smoothness = maxf(0.0, smoothness - smooth_loss)
	speed *= 0.3
	add_shake(8.0)
	play_sfx("hit")
	burst(at, Color("#ffb703"), 12, 210.0)
	floater(at + Vector2(0, -50.0 * S), label, Color("#ff6b6b"))

func _arrive() -> void:
	if phase == 0:
		phase = 1
		var dest := _road_point(target_pos, 430.0 * S)
		trip_dist = target_pos.distance_to(dest)
		target_pos = dest
		patience_max = clampf(trip_dist / (62.0 * S) + 16.0 - level * 1.5, 18.0, 46.0)
		patience = patience_max
		play_sfx("coin")
		floater(taxi_pos + Vector2(0, -62.0 * S), passenger_name + " aboard!", col("accent2"))
		set_hint("Deliver " + passenger_name + " — stop in the green ring!")
	else:
		var fare := 40 + int(trip_dist / (14.0 * S))
		var tip := int((patience / patience_max) * 45.0 + smoothness * 0.35)
		earnings += fare + tip
		fares_done += 1
		add_score(fare + tip)
		play_sfx("coin", 1.2)
		burst(taxi_pos, col("accent"), 20, 260.0)
		floater(taxi_pos + Vector2(0, -66.0 * S), "FARE $" + str(fare) + " + TIP $" + str(tip), col("accent"))
		if earnings >= target_earn:
			var bonus := int(shift_time) * 2
			add_score(bonus)
			finish_game(true, "Shift target smashed: $" + str(earnings) + " from " + str(fares_done) + " fares, plus $" + str(bonus) + " time bonus!", "Top Cabby!")
			return
		_new_passenger()

func game_update(delta: float) -> void:
	shift_time -= delta
	patience -= delta
	hit_cd = maxf(0.0, hit_cd - delta)
	honk_cd = maxf(0.0, honk_cd - delta)
	if shift_time <= 0.0:
		if earnings >= target_earn:
			finish_game(true, "Shift over with $" + str(earnings) + " earned!", "Top Cabby!")
		else:
			finish_game(false, "Shift over: $" + str(earnings) + " of the $" + str(target_earn) + " target from " + str(fares_done) + " fares.")
		return
	if patience <= 0.0:
		play_sfx("lose", 1.3)
		floater(target_pos + Vector2(0, -60.0 * S), passenger_name + " gave up!", Color("#ff6b6b"))
		earnings = maxi(0, earnings - 25)
		score = earnings
		_new_passenger()
		return
	var steer := clampf(steer_touch + steer_key, -1.0, 1.0)
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	var target_speed := 0.0
	if throttle > 0.0:
		target_speed = 360.0 * S
	elif throttle < 0.0:
		target_speed = -150.0 * S if speed < 30.0 * S else 0.0
	var accel := 420.0 * S if throttle != 0.0 else 300.0 * S
	speed = clampf(speed + clampf(target_speed - speed, -accel * delta, accel * delta), -170.0 * S, 380.0 * S)
	if absf(speed) > 4.0 * S:
		taxi_ang += steer * speed / (105.0 * S) * delta * 1.5
		if absf(steer) > 0.0 and absf(speed) > 300.0 * S:
			smoothness = maxf(0.0, smoothness - delta * 2.5)
	taxi_pos += Vector2(cos(taxi_ang), sin(taxi_ang)) * speed * delta
	# City bounds and building blocks push the cab back onto the street.
	var c := city().grow(-34.0 * S)
	if not c.has_point(taxi_pos):
		taxi_pos.x = clampf(taxi_pos.x, c.position.x, c.end.x)
		taxi_pos.y = clampf(taxi_pos.y, c.position.y, c.end.y)
		if absf(speed) > 90.0 * S:
			_bump(taxi_pos, "KERB!", 10.0)
		speed *= 0.4
	for block in blocks():
		var r := Rect2(block).grow(26.0 * S)
		if r.has_point(taxi_pos):
			var left_d := taxi_pos.x - r.position.x
			var right_d := r.end.x - taxi_pos.x
			var top_d := taxi_pos.y - r.position.y
			var bot_d := r.end.y - taxi_pos.y
			var m := minf(minf(left_d, right_d), minf(top_d, bot_d))
			if m == left_d:
				taxi_pos.x = r.position.x
			elif m == right_d:
				taxi_pos.x = r.end.x
			elif m == top_d:
				taxi_pos.y = r.position.y
			else:
				taxi_pos.y = r.end.y
			if absf(speed) > 80.0 * S:
				_bump(taxi_pos, "BUILDING!", 14.0)
			speed *= 0.35
	# Traffic loops around the grid.
	for car in traffic:
		car["slow"] = maxf(0.0, float(car["slow"]) - delta)
		var sp: float = float(car["speed"]) * (0.35 if float(car["slow"]) > 0.0 else 1.0)
		var p: Vector2 = Vector2(car["pos"]) + Vector2(cos(float(car["ang"])), sin(float(car["ang"]))) * sp * delta
		var cc := city()
		if p.x < cc.position.x - 50.0 * S:
			p.x = cc.end.x + 50.0 * S
		elif p.x > cc.end.x + 50.0 * S:
			p.x = cc.position.x - 50.0 * S
		if p.y < cc.position.y - 50.0 * S:
			p.y = cc.end.y + 50.0 * S
		elif p.y > cc.end.y + 50.0 * S:
			p.y = cc.position.y - 50.0 * S
		car["pos"] = p
		if p.distance_to(taxi_pos) < 58.0 * S and absf(speed) > 40.0 * S:
			_bump(p, "BUMP! Tip down", 16.0)
			car["slow"] = 1.2
	# Stopped inside the ring?
	if taxi_pos.distance_to(target_pos) < 58.0 * S and absf(speed) < 24.0 * S:
		_arrive()
	score = earnings

func setup_demo() -> void:
	earnings = 215
	score = 215
	fares_done = 3
	phase = 1
	passenger_name = "Mia"
	smoothness = 86.0
	shift_time = 96.0
	patience_max = 34.0
	patience = 24.0
	trip_dist = 720.0 * S
	taxi_pos = Vector2(W * 0.36, h_roads()[1])
	taxi_ang = 0.0
	speed = 180.0 * S
	target_pos = Vector2(W * 0.64, h_roads()[0])
	traffic = [
		{"pos": Vector2(W * 0.20, h_roads()[0] - 26.0 * S), "ang": 0.0, "speed": 120.0 * S, "color": TRAFFIC_COLORS[0], "slow": 0.0},
		{"pos": Vector2(W * 0.64 + 26.0 * S, h_roads()[2] - 60.0 * S), "ang": -PI / 2.0, "speed": 110.0 * S, "color": TRAFFIC_COLORS[2], "slow": 0.0},
		{"pos": Vector2(W * 0.82, h_roads()[1] + 26.0 * S), "ang": PI, "speed": 130.0 * S, "color": TRAFFIC_COLORS[1], "slow": 0.0},
	]

func _draw_car(pos: Vector2, ang: float, color: Color, taxi: bool) -> void:
	draw_set_transform(pos, ang, Vector2.ONE)
	rr(Rect2(-38.0 * S, -20.0 * S + 6.0 * S, 80.0 * S, 44.0 * S), Color(0, 0, 0, 0.32), 16.0 * S)
	for sx in [-26.0, 26.0]:
		for sy in [-25.0, 25.0]:
			rr(Rect2((sx - 11.0) * S, (sy - 7.0) * S, 22.0 * S, 14.0 * S), Color("#14181d"), 6.0 * S)
	rr(Rect2(-40.0 * S, -23.0 * S, 80.0 * S, 46.0 * S), color, 17.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(-16.0 * S, -18.0 * S, 36.0 * S, 36.0 * S), Color("#16324a"), 11.0 * S)
	rr(Rect2(8.0 * S, -18.0 * S, 12.0 * S, 36.0 * S), Color("#7fd4f7"), 6.0 * S)
	draw_circle(Vector2(38.0, -13.0) * S, 5.0 * S, Color("#fff7ae"))
	draw_circle(Vector2(38.0, 13.0) * S, 5.0 * S, Color("#fff7ae"))
	if taxi:
		for i in 6:
			var x := (-36.0 + i * 12.0) * S
			draw_rect(Rect2(x, -23.0 * S, 6.0 * S, 7.0 * S), Color("#14181d") if i % 2 == 0 else Color.WHITE)
			draw_rect(Rect2(x, 16.0 * S, 6.0 * S, 7.0 * S), Color.WHITE if i % 2 == 0 else Color("#14181d"))
		rr(Rect2(-13.0 * S, -11.0 * S, 26.0 * S, 22.0 * S), Color.WHITE, 6.0 * S, Color("#14181d"), 2)
		text_center("TAXI", Vector2.ZERO, 15.0 * S, Color("#14181d"), 40.0 * S)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func draw_emblem(c: Vector2, r: float) -> void:
	var save_s := S
	S = r / 68.0
	_draw_car(c + Vector2(0, r * 0.18), -PI / 2.0, Color("#ffd60a"), true)
	S = save_s
	draw_circle(c + Vector2(r * 0.52, -r * 0.62), r * 0.3, Color("#00e5ff"))
	text_center("★", c + Vector2(r * 0.52, -r * 0.62), r * 0.42, Color.WHITE, r * 0.7)

func game_draw() -> void:
	var c := city()
	# Streets first, then building blocks on top.
	rr(c.grow(12.0 * S), Color("#8a93a3"), 20.0 * S)
	rr(c, Color("#2f353f"), 16.0 * S)
	for x in v_roads():
		var y := c.position.y + 18.0 * S
		while y < c.end.y - 30.0 * S:
			rr(Rect2(float(x) - 4.0 * S, y, 8.0 * S, 34.0 * S), Color(1, 1, 1, 0.55), 4.0 * S)
			y += 62.0 * S
	for y in h_roads():
		var x := c.position.x + 18.0 * S
		while x < c.end.x - 30.0 * S:
			rr(Rect2(x, float(y) - 4.0 * S, 34.0 * S, 8.0 * S), Color(1, 1, 1, 0.55), 4.0 * S)
			x += 62.0 * S
	var roof_colors := [Color("#5a6b8c"), Color("#7a5c7e"), Color("#4e7a6b"), Color("#8c6a4e"), Color("#546e7a"), Color("#6b5a8c")]
	var bi := 0
	for block in blocks():
		var r := Rect2(block)
		rr(r, roof_colors[bi % roof_colors.size()], 12.0 * S, Color(0, 0, 0, 0.3), 2)
		var wx := r.position.x + 18.0 * S
		while wx < r.end.x - 24.0 * S:
			var wy := r.position.y + 14.0 * S
			while wy < r.end.y - 20.0 * S:
				rr(Rect2(wx, wy, 18.0 * S, 13.0 * S), Color("#ffe9a3", 0.85), 3.0 * S)
				wy += 30.0 * S
			wx += 38.0 * S
		bi += 1
	# Target ring + passenger / destination marker.
	var ring_color := col("accent2") if phase == 0 else Color("#2ee66b")
	var pulse := 58.0 * S + sin(time * 5.0) * 6.0 * S
	draw_circle(target_pos, pulse, Color(ring_color, 0.18))
	draw_arc(target_pos, pulse, 0, TAU, 44, ring_color, 6.0 * S)
	draw_arc(target_pos, pulse * 0.72, time * 2.4, time * 2.4 + TAU * 0.7, 36, Color(ring_color, 0.7), 4.0 * S)
	if phase == 0:
		var bob := sin(time * 6.0) * 4.0 * S
		draw_circle(target_pos + Vector2(0, -34.0 * S + bob), 13.0 * S, Color("#ffd9a0"))
		rr(Rect2(target_pos + Vector2(-11.0, -22.0) * S + Vector2(0, bob), Vector2(22, 30) * S), Color("#ff6b9d"), 9.0 * S)
		draw_line(target_pos + Vector2(10, -14) * S + Vector2(0, bob), target_pos + Vector2(26, -34) * S + Vector2(0, bob), Color("#ffd9a0"), 7.0 * S)
		text_center(passenger_name, target_pos + Vector2(0, -66.0 * S + bob), 24.0 * S, Color.WHITE, 160.0 * S)
	else:
		draw_line(target_pos, target_pos + Vector2(0, -62.0 * S), Color.WHITE, 5.0 * S)
		draw_colored_polygon(PackedVector2Array([target_pos + Vector2(0, -62.0 * S), target_pos + Vector2(42.0, -48.0) * S, target_pos + Vector2(0, -34.0 * S)]), Color("#2ee66b"))
		text_center("DROP OFF", target_pos + Vector2(0, -84.0 * S), 24.0 * S, Color.WHITE, 200.0 * S)
	for car in traffic:
		_draw_car(Vector2(car["pos"]), float(car["ang"]), Color(car["color"]), false)
	_draw_car(taxi_pos, taxi_ang, Color("#ffd60a"), true)
	# Direction arrow above the cab.
	var to_target := (target_pos - taxi_pos)
	if to_target.length() > 90.0 * S:
		var dir := to_target.normalized()
		var ap := taxi_pos + Vector2(0, -64.0 * S)
		var tip := ap + dir * 30.0 * S
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip, ap - dir * 16.0 * S + side * 13.0 * S, ap - dir * 16.0 * S - side * 13.0 * S]), ring_color)
	# Patience + smoothness bars (below HUD, clear of hint).
	var bar := Rect2(W / 2.0 - 210.0 * S, top_y() + 66.0 * S, 420.0 * S, 30.0 * S)
	rr(bar, Color(0, 0, 0, 0.45), 15.0 * S, Color(1, 1, 1, 0.35), 1)
	var pf := clampf(patience / maxf(1.0, patience_max), 0.0, 1.0)
	rr(Rect2(bar.position + Vector2(4, 4) * S, Vector2((bar.size.x - 8.0 * S) * pf, bar.size.y - 8.0 * S)),
		Color("#2ee66b") if pf > 0.35 else Color("#ff4757"), 11.0 * S)
	text_center(("PICKUP " if phase == 0 else "TRIP ") + passenger_name + "  patience " + str(maxi(0, int(ceil(patience)))) + "s",
		bar.get_center(), 22.0 * S, Color.WHITE, bar.size.x)
	# Held controls + honk.
	var z := _zone_rects()
	var steer := clampf(steer_touch + steer_key, -1.0, 1.0)
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	rr(Rect2(z["left"]), Color(0, 0, 0, 0.55 if steer < 0.0 else 0.35), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("◀", Rect2(z["left"]).get_center(), 50.0 * S, Color.WHITE, 110.0 * S)
	rr(Rect2(z["right"]), Color(0, 0, 0, 0.55 if steer > 0.0 else 0.35), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▶", Rect2(z["right"]).get_center(), 50.0 * S, Color.WHITE, 110.0 * S)
	rr(Rect2(z["rev"]), Color("#c1121f", 0.9 if throttle < 0.0 else 0.55), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▼ REV", Rect2(z["rev"]).get_center(), 32.0 * S, Color.WHITE, 128.0 * S)
	rr(Rect2(z["gas"]), Color("#2e9e4f", 0.9 if throttle > 0.0 else 0.55), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▲ GAS", Rect2(z["gas"]).get_center(), 32.0 * S, Color.WHITE, 128.0 * S)
	add_button("honk", Rect2(W / 2.0 - 80.0 * S, bottom_y() - 192.0 * S, 160.0 * S, 54.0 * S), "📯 HONK", Color(0, 0, 0, 0.4), Color.WHITE, 26.0)
	hud("💵 $" + str(earnings) + " / $" + str(target_earn), "⏱ " + str(maxi(0, int(ceil(shift_time)))) + "s")
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), "✦ " + str(int(smoothness)) + "%", 26.0)
