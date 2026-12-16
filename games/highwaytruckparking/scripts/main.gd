extends "res://scripts/framework.gd"
# Highway Truck Parking — reverse an articulated trailer into a tight bay.

var cab_pos := Vector2.ZERO
var cab_ang: float = PI
var trailer_ang: float = PI
var speed: float = 0.0
var steer_touch: float = 0.0
var throttle_touch: float = 0.0
var steer_key: float = 0.0
var throttle_key: float = 0.0
var cones: Array = [] # {pos, down}
var barriers: Array = [] # Rect2
var damage: float = 0.0
var elapsed: float = 0.0
var par_time: float = 75.0
var hold_timer: float = 0.0
var hit_cd: float = 0.0
var resets: int = 0
var warned: bool = false

func config() -> Dictionary:
	return {
		"title": "Highway Truck Parking",
		"tagline": "Reverse the trailer in. Mind the jackknife!",
		"howto": "Hold GAS or REV and steer with the arrows. The trailer swings the opposite way when you reverse — small corrections!\n\nPark the whole trailer inside the glowing bay and hold still. Cones and barriers add damage, and a sharp jackknife angle means you must pull forward to straighten up. Beat the par time for a bonus.",
		"seed": 6202, "sfx_base": 240.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 293.7, 246.9],
		"palette": {"bg_top": Color("#1d3557"), "bg_bottom": Color("#2a6f97"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#1c2f47")},
	}

func lot() -> Rect2:
	return Rect2(40.0 * S, top_y() + 76.0 * S, W - 80.0 * S, bottom_y() - top_y() - 216.0 * S)

func bay() -> Rect2:
	var l := lot()
	var bh := maxf(196.0 - level * 14.0, 118.0) * S
	return Rect2(l.end.x - 372.0 * S, l.get_center().y - bh / 2.0 + 30.0 * S, 340.0 * S, bh)

func trailer_len() -> float:
	return 218.0 * S

func hitch() -> Vector2:
	return cab_pos - Vector2(cos(cab_ang), sin(cab_ang)) * 58.0 * S

func trailer_rear() -> Vector2:
	return hitch() - Vector2(cos(trailer_ang), sin(trailer_ang)) * trailer_len()

func trailer_center() -> Vector2:
	return (hitch() + trailer_rear()) / 2.0

func _ang_diff(a: float, b: float) -> float:
	return wrapf(a - b + PI, 0.0, TAU) - PI

func _reset_rig() -> void:
	var b := bay()
	cab_pos = Vector2(W * 0.40, b.get_center().y - 215.0 * S)
	cab_ang = PI
	trailer_ang = PI
	speed = 0.0
	hold_timer = 0.0

func game_start() -> void:
	par_time = maxf(95.0 - level * 6.0, 55.0)
	elapsed = 0.0
	damage = 0.0
	resets = 0
	hit_cd = 0.0
	warned = false
	steer_touch = 0.0
	throttle_touch = 0.0
	steer_key = 0.0
	throttle_key = 0.0
	_reset_rig()
	var l := lot()
	var b := bay()
	cones.clear()
	var cone_spots := [
		Vector2(b.position.x - 46.0 * S, b.position.y - 30.0 * S),
		Vector2(b.position.x - 46.0 * S, b.end.y + 30.0 * S),
		Vector2(l.position.x + 150.0 * S, l.end.y - 90.0 * S),
		Vector2(W * 0.52, l.position.y + 86.0 * S),
		Vector2(W * 0.30, l.end.y - 120.0 * S),
		Vector2(b.position.x - 210.0 * S, b.end.y + 96.0 * S),
		Vector2(l.position.x + 120.0 * S, l.position.y + 100.0 * S),
		Vector2(W * 0.62, l.end.y - 70.0 * S),
	]
	var n := mini(3 + level, cone_spots.size())
	for i in n:
		cones.append({"pos": cone_spots[i], "down": false})
	barriers.clear()
	barriers.append(Rect2(l.position.x + 70.0 * S, l.get_center().y - 16.0 * S, 190.0 * S, 32.0 * S))
	if level >= 2:
		barriers.append(Rect2(W * 0.46, l.end.y - 150.0 * S, 210.0 * S, 32.0 * S))
	if level >= 3:
		barriers.append(Rect2(W * 0.46, l.position.y + 120.0 * S, 210.0 * S, 32.0 * S))
	set_hint("Hold REV and steer gently — trailer swings opposite!")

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
	elif k in [KEY_DOWN, KEY_S]:
		throttle_key = -1.0 if pressed else 0.0

func game_button(id: String) -> bool:
	if id == "reset_rig":
		resets += 1
		elapsed += 8.0
		_reset_rig()
		play_sfx("click")
		floater(cab_pos + Vector2(0, -70.0 * S), "RIG RESET +8s", col("accent2"))
		return true
	return false

func _damage(amount: float, at: Vector2, label: String) -> void:
	if hit_cd > 0.0:
		return
	hit_cd = 0.7
	damage += amount
	speed *= 0.25
	add_shake(9.0)
	play_sfx("hit")
	burst(at, Color("#ffb703"), 14, 230.0)
	floater(at + Vector2(0, -52.0 * S), label, Color("#ff6b6b"))
	if damage >= 100.0:
		finish_game(false, "The rig took too much damage (" + str(int(damage)) + "%). The depot is not pleased.", "Rig Wrecked")

func _park_quality() -> float:
	# 0..1: how much of the trailer is inside the bay, angle permitting.
	var b := bay()
	var h := hitch()
	var r := trailer_rear()
	var inside := 0
	var samples := 9
	for i in samples:
		var p := h.lerp(r, float(i) / float(samples - 1))
		if b.grow(-16.0 * S).has_point(p):
			inside += 1
	var frac := float(inside) / float(samples)
	var ang_err := absf(_ang_diff(trailer_ang, PI))
	if ang_err > 0.22:
		frac *= clampf(1.0 - (ang_err - 0.22) * 1.6, 0.0, 1.0)
	return frac

func game_update(delta: float) -> void:
	elapsed += delta
	hit_cd = maxf(0.0, hit_cd - delta)
	var steer := clampf(steer_touch + steer_key, -1.0, 1.0)
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	var jack := absf(_ang_diff(cab_ang, trailer_ang))
	var max_fwd := 215.0 * S
	var max_rev := -150.0 * S
	if jack > 1.25:
		max_rev = -40.0 * S # jackknifed: barely reverses until you pull forward
	var target := 0.0
	if throttle > 0.0:
		target = max_fwd
	elif throttle < 0.0:
		target = max_rev
	var accel := 260.0 * S if throttle != 0.0 else 340.0 * S
	speed = clampf(speed + clampf(target - speed, -accel * delta, accel * delta), max_rev - 60.0 * S, max_fwd)
	# Bicycle model for the cab; trailer follows the hitch (unstable in reverse).
	if absf(speed) > 2.0 * S:
		cab_ang += steer * speed / (118.0 * S) * delta * 1.35
		trailer_ang += speed / trailer_len() * sin(_ang_diff(cab_ang, trailer_ang)) * delta
	cab_pos += Vector2(cos(cab_ang), sin(cab_ang)) * speed * delta
	if jack > 0.95 and not warned:
		warned = true
		set_hint("⚠ Jackknife! Pull forward (GAS) to straighten up")
		play_sfx("hit", 1.4)
	elif jack < 0.6:
		warned = false
	# Lot walls.
	var l := lot().grow(-40.0 * S)
	for p in [cab_pos, trailer_rear(), trailer_center()]:
		if not l.has_point(p):
			cab_pos.x = clampf(cab_pos.x, l.position.x + 60.0 * S, l.end.x - 60.0 * S)
			cab_pos.y = clampf(cab_pos.y, l.position.y + 40.0 * S, l.end.y - 40.0 * S)
			if absf(speed) > 70.0 * S:
				_damage(9.0, p, "WALL! +9%")
			speed *= 0.3
			break
	# Cones and barriers vs cab + trailer sample points.
	var probes := [cab_pos + Vector2(cos(cab_ang), sin(cab_ang)) * 44.0 * S, cab_pos, hitch(), trailer_center(), trailer_rear()]
	for cone in cones:
		if cone["down"]:
			continue
		for p in probes:
			if p.distance_to(Vector2(cone["pos"])) < 42.0 * S:
				cone["down"] = true
				_damage(6.0, Vector2(cone["pos"]), "CONE! +6%")
				play_sfx("pop", 0.8)
				break
	for bar in barriers:
		for p in probes:
			if Rect2(bar).grow(26.0 * S).has_point(p):
				_damage(11.0, p, "BARRIER! +11%")
				cab_pos -= Vector2(cos(cab_ang), sin(cab_ang)) * 26.0 * S
				break
	if damage >= 100.0:
		return
	# Parked? Trailer fully in, aligned, nearly stopped — hold it.
	var quality := _park_quality()
	if quality > 0.97 and absf(speed) < 26.0 * S:
		hold_timer += delta
		if hold_timer >= 1.0:
			var time_bonus := maxi(0, int(par_time - elapsed)) * 6
			var clean_bonus := maxi(0, 100 - int(damage)) * 4
			var total := 400 + time_bonus + clean_bonus - resets * 40
			add_score(maxi(120, total))
			play_sfx("coin")
			finish_game(true, "Parked in " + str(int(elapsed)) + "s (par " + str(int(par_time)) + "s) with " + str(int(damage)) + "% damage. Time bonus +" + str(time_bonus) + ", clean bonus +" + str(clean_bonus) + ".", "Perfectly Parked!")
			return
	else:
		hold_timer = maxf(0.0, hold_timer - delta * 2.0)
	if elapsed > par_time + 120.0:
		finish_game(false, "The loading crew gave up waiting after " + str(int(elapsed)) + "s.", "Out of Time")
	score = maxi(0, 400 - int(damage) * 3 - resets * 40 + int(_park_quality() * 200.0))

func setup_demo() -> void:
	var b := bay()
	cab_pos = Vector2(b.position.x - 400.0 * S, b.get_center().y - 130.0 * S)
	cab_ang = PI - 0.42
	trailer_ang = PI - 0.18
	speed = -36.0 * S
	damage = 18.0
	elapsed = 41.0
	score = 386
	if cones.size() > 2:
		cones[2]["down"] = true

func _draw_rotated_box(center: Vector2, ang: float, size: Vector2, color: Color, radius: float) -> void:
	draw_set_transform(center, ang, Vector2.ONE)
	rr(Rect2(-size / 2.0 + Vector2(4, 7) * S, size), Color(0, 0, 0, 0.3), radius)
	rr(Rect2(-size / 2.0, size), color, radius, Color(0, 0, 0, 0.35), 2)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_rig() -> void:
	var h := hitch()
	var tc := trailer_center()
	var tdir := Vector2(cos(trailer_ang), sin(trailer_ang))
	var tside := Vector2(-tdir.y, tdir.x)
	# Trailer box with ribs, doors and wheels.
	_draw_rotated_box(tc, trailer_ang, Vector2(trailer_len(), 68.0 * S), Color("#e8edf2"), 10.0 * S)
	draw_set_transform(tc, trailer_ang, Vector2.ONE)
	for i in 6:
		var x := -trailer_len() / 2.0 + (i + 0.5) * trailer_len() / 6.0
		draw_line(Vector2(x, -30.0 * S), Vector2(x, 30.0 * S), Color(0, 0, 0, 0.14), 4.0 * S)
	rr(Rect2(-trailer_len() / 2.0, -34.0 * S, 16.0 * S, 68.0 * S), col("accent"), 6.0 * S)
	draw_set_transform(tc, trailer_ang + (PI if cos(trailer_ang) < 0.0 else 0.0), Vector2.ONE)
	text_center("MSP FREIGHT", Vector2(6.0 * S, 0), 30.0 * S, Color("#33506e"), trailer_len() * 0.8)
	draw_set_transform(tc, trailer_ang, Vector2.ONE)
	for sx in [-trailer_len() * 0.32, -trailer_len() * 0.18]:
		for sy in [-38.0, 38.0]:
			rr(Rect2(sx - 13.0 * S, sy * S - 8.0 * S, 26.0 * S, 16.0 * S), Color("#14181d"), 6.0 * S)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Hitch bar.
	draw_line(h, tc + tdir * trailer_len() * 0.5, Color("#39424e"), 9.0 * S)
	draw_circle(h, 9.0 * S, Color("#ffd60a"))
	# Cab.
	_draw_rotated_box(cab_pos, cab_ang, Vector2(122.0 * S, 66.0 * S), Color("#e63946"), 16.0 * S)
	draw_set_transform(cab_pos, cab_ang, Vector2.ONE)
	rr(Rect2(14.0 * S, -27.0 * S, 34.0 * S, 54.0 * S), Color("#16324a"), 10.0 * S)
	rr(Rect2(34.0 * S, -27.0 * S, 14.0 * S, 54.0 * S), Color("#7fd4f7"), 7.0 * S)
	rr(Rect2(-52.0 * S, -28.0 * S, 34.0 * S, 56.0 * S), Color("#c1121f"), 10.0 * S)
	for sx in [-38.0, 40.0]:
		for sy in [-36.0, 36.0]:
			rr(Rect2((sx - 13.0) * S, sy * S - 8.0 * S, 26.0 * S, 16.0 * S), Color("#14181d"), 6.0 * S)
	draw_circle(Vector2(60.0, -20.0) * S, 6.0 * S, Color("#fff7ae"))
	draw_circle(Vector2(60.0, 20.0) * S, 6.0 * S, Color("#fff7ae"))
	if speed < -8.0 * S:
		draw_circle(Vector2(-60.0, -20.0) * S, 6.0 * S, Color.WHITE)
		draw_circle(Vector2(-60.0, 20.0) * S, 6.0 * S, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Reverse guide: where the trailer rear is heading.
	if speed < -8.0 * S:
		var rear := trailer_rear()
		var guide := rear - tdir * 120.0 * S
		for i in 6:
			var p := rear.lerp(guide, float(i) / 6.0)
			draw_circle(p, 5.0 * S, Color(col("accent2"), 0.75 - i * 0.1))

func draw_emblem(c: Vector2, r: float) -> void:
	var save := [cab_pos, cab_ang, trailer_ang, speed, S]
	S = r / 152.0
	cab_pos = c + Vector2(-0.52 * r, 0.38 * r)
	cab_ang = PI - 0.62
	trailer_ang = PI - 0.62
	speed = 0.0
	_draw_rig()
	cab_pos = save[0]
	cab_ang = save[1]
	trailer_ang = save[2]
	speed = save[3]
	S = save[4]

func game_draw() -> void:
	var l := lot()
	var b := bay()
	# Depot yard: asphalt, painted stalls, warehouse wall behind the bay.
	draw_rect(Rect2(0, top_y() + 62.0 * S, W, H), Color("#274b63"))
	rr(l.grow(10.0 * S), Color("#f4f1de"), 22.0 * S)
	rr(l, Color("#3a4149"), 18.0 * S)
	for i in 7:
		var x := l.position.x + 90.0 * S + i * 150.0 * S
		draw_line(Vector2(x, l.position.y + 16.0 * S), Vector2(x, l.position.y + 92.0 * S), Color(1, 1, 1, 0.35), 5.0 * S)
		draw_line(Vector2(x, l.end.y - 92.0 * S), Vector2(x, l.end.y - 16.0 * S), Color(1, 1, 1, 0.35), 5.0 * S)
	rr(Rect2(b.end.x + 6.0 * S, b.position.y - 56.0 * S, 54.0 * S, b.size.y + 112.0 * S), Color("#5a6b7d"), 8.0 * S)
	for i in 5:
		var y := b.position.y - 34.0 * S + i * (b.size.y + 68.0 * S) / 4.0
		draw_line(Vector2(b.end.x + 12.0 * S, y), Vector2(b.end.x + 54.0 * S, y), Color(0, 0, 0, 0.25), 4.0 * S)
	# The bay: glowing target that fills as the trailer lines up.
	var quality := _park_quality()
	var glow := Color("#2ee66b") if quality > 0.97 else col("accent2")
	rr(b, Color(glow, 0.16 + 0.1 * sin(time * 4.0)), 10.0 * S)
	rr(Rect2(b.position, Vector2(b.size.x, 8.0 * S)), glow, 4.0 * S)
	rr(Rect2(b.position.x, b.end.y - 8.0 * S, b.size.x, 8.0 * S), glow, 4.0 * S)
	rr(Rect2(b.end.x - 8.0 * S, b.position.y, 8.0 * S, b.size.y), glow, 4.0 * S)
	for i in 4:
		var y := b.position.y + (i + 0.5) * b.size.y / 4.0
		draw_line(Vector2(b.position.x - 26.0 * S, y), Vector2(b.position.x - 4.0 * S, y), Color(glow, 0.8), 6.0 * S)
	text_center("BAY " + str(level), Vector2(b.get_center().x, b.position.y - 24.0 * S), 26.0 * S, Color.WHITE, 220.0 * S)
	# Barriers and cones.
	for bar in barriers:
		var r := Rect2(bar)
		rr(r, Color("#e8edf2"), 8.0 * S, Color(0, 0, 0, 0.3), 2)
		var x := r.position.x + 12.0 * S
		while x < r.end.x - 20.0 * S:
			draw_colored_polygon(PackedVector2Array([Vector2(x, r.end.y - 4.0 * S), Vector2(x + 22.0 * S, r.position.y + 4.0 * S),
				Vector2(x + 38.0 * S, r.position.y + 4.0 * S), Vector2(x + 16.0 * S, r.end.y - 4.0 * S)]), Color("#e63946"))
			x += 52.0 * S
	for cone in cones:
		var p: Vector2 = cone["pos"]
		if cone["down"]:
			draw_circle(p, 15.0 * S, Color("#8a4b2a"))
			draw_line(p - Vector2(16, 0) * S, p + Vector2(16, 6) * S, Color("#ff7b00"), 9.0 * S)
		else:
			draw_circle(p + Vector2(3, 5) * S, 16.0 * S, Color(0, 0, 0, 0.3))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -24) * S, p + Vector2(16, 14) * S, p + Vector2(-16, 14) * S]), Color("#ff7b00"))
			draw_line(p + Vector2(-9, 0) * S, p + Vector2(9, 0) * S, Color.WHITE, 7.0 * S)
	_draw_rig()
	# Jackknife warning + park meter (clear of HUD and hint).
	var jack := absf(_ang_diff(cab_ang, trailer_ang))
	if jack > 0.95:
		var wr := Rect2(W / 2.0 - 230.0 * S, top_y() + 70.0 * S, 460.0 * S, 54.0 * S)
		rr(wr, Color("#c1121f", 0.85 + 0.15 * sin(time * 8.0)), 16.0 * S)
		text_center("⚠ JACKKNIFE — PULL FORWARD", wr.get_center(), 27.0 * S, Color.WHITE, wr.size.x)
	var meter := Rect2(W / 2.0 - 190.0 * S, bottom_y() - 168.0 * S, 380.0 * S, 34.0 * S)
	rr(meter, Color(0, 0, 0, 0.45), 17.0 * S, Color(1, 1, 1, 0.35), 1)
	if quality > 0.02:
		rr(Rect2(meter.position + Vector2(4, 4) * S, Vector2((meter.size.x - 8.0 * S) * quality, meter.size.y - 8.0 * S)),
			Color("#2ee66b") if quality > 0.97 else col("accent2"), 13.0 * S)
	text_center("PARKED " + str(int(quality * 100.0)) + "%" + ("  HOLD…" if hold_timer > 0.0 else ""), meter.get_center(), 23.0 * S, Color.WHITE, meter.size.x)
	# Held controls + reset button.
	var z := _zone_rects()
	var steer := clampf(steer_touch + steer_key, -1.0, 1.0)
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	rr(Rect2(z["left"]), Color(0, 0, 0, 0.55 if steer < 0.0 else 0.35), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("◀", Rect2(z["left"]).get_center(), 50.0 * S, Color.WHITE, 110.0 * S)
	rr(Rect2(z["right"]), Color(0, 0, 0, 0.55 if steer > 0.0 else 0.35), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▶", Rect2(z["right"]).get_center(), 50.0 * S, Color.WHITE, 110.0 * S)
	rr(Rect2(z["rev"]), Color("#2a6f97", 0.9 if throttle < 0.0 else 0.55), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▼ REV", Rect2(z["rev"]).get_center(), 32.0 * S, Color.WHITE, 128.0 * S)
	rr(Rect2(z["gas"]), Color("#2e9e4f", 0.9 if throttle > 0.0 else 0.55), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▲ GAS", Rect2(z["gas"]).get_center(), 32.0 * S, Color.WHITE, 128.0 * S)
	add_button("reset_rig", Rect2(W / 2.0 - 105.0 * S, bottom_y() - 222.0 * S, 210.0 * S, 46.0 * S), "↻ RESET RIG", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	hud("⏱ " + str(int(elapsed)) + "s / par " + str(int(par_time)) + "s", "SCORE  " + str(score))
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), "🔧 " + str(int(damage)) + "%", 26.0)
