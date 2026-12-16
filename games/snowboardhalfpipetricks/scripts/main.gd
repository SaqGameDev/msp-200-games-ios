extends "res://scripts/framework.gd"
# Snowboard Halfpipe Tricks — pump the pipe, launch at the lip, chain air tricks.

var phase: String = "pipe" # pipe / air / bail
var rider_x: float = 0.0
var rider_y: float = 0.0
var vx: float = 0.0
var vy: float = 0.0
var dir: float = 1.0
var energy: float = 1.0
var board_angle: float = 0.0
var spin_vel: float = 0.0
var trick_pose: String = ""
var trick_t: float = 0.0
var combo: int = 0
var combo_count: int = 0
var air_time: float = 0.0
var time_left: float = 60.0
var target: int = 1800
var pump_flash: float = 0.0
var pump_cool: float = 0.0
var bail_t: float = 0.0
var safe_t: float = 0.0
var wind: float = 0.0
var best_air: float = 0.0
var snow: Array = []

func config() -> Dictionary:
	return {
		"title": "Snowboard Halfpipe Tricks",
		"tagline": "Pump the pipe, fly off the lip, stomp the landing!",
		"howto": "Tap (or SPACE) right as you reach the lip to launch higher.\n\nIn the air tap GRAB, SPIN and FLIP (keys 1, 2, 3) to chain a combo. Land with your board lined up with the slope to bank the points — land sideways and you bail!\n\nBeat the target score before the 60-second run ends.",
		"seed": 5601, "sfx_base": 520.0,
		"music_notes": [392.0, 493.9, 587.3, 783.99, 587.3, 493.9],
		"palette": {"bg_top": Color("#0b2a5b"), "bg_bottom": Color("#3d8bc2"), "accent": Color("#ff5a3c"), "accent2": Color("#ffd60a"), "panel": Color("#123a63")},
	}

func pipe_cx() -> float:
	return W * 0.46

func pipe_half() -> float:
	return minf(W * 0.40, 520.0 * S) - float(level - 1) * 8.0 * S

func pipe_bottom() -> float:
	return bottom_y() - 96.0 * S

func pipe_depth() -> float:
	return H * 0.46

func pipe_y(x: float) -> float:
	var n := clampf((x - pipe_cx()) / pipe_half(), -1.15, 1.15)
	return pipe_bottom() - pipe_depth() * pow(absf(n), 2.4)

func slope_angle(x: float) -> float:
	var d := 14.0 * S
	return atan2(pipe_y(x + d) - pipe_y(x - d), 2.0 * d)

func draw_emblem(c: Vector2, r: float) -> void:
	# U-shaped pipe with a rider launching off the right lip.
	var pts := PackedVector2Array()
	for i in 25:
		var n := -1.0 + 2.0 * float(i) / 24.0
		pts.append(c + Vector2(n * r * 1.05, r * 0.72 - r * 0.95 * pow(absf(n), 2.4)))
	draw_polyline(pts, Color(1, 1, 1, 0.95), r * 0.30)
	draw_polyline(pts, Color("#bfe6ff"), r * 0.16)
	_draw_rider(c + Vector2(r * 0.72, -r * 0.78), r * 0.52, -0.5, "grab")
	for i in 6:
		draw_circle(c + Vector2(-r * 1.0 + i * r * 0.4, -r * 1.05 + fmod(i * 37.0, 30.0) / 30.0 * r * 0.3), r * 0.05, Color.WHITE)

func _draw_rider(c: Vector2, sc: float, angle: float, pose: String) -> void:
	# sc ~ rider height unit. Board along local X, body above it.
	draw_set_transform(c, angle, Vector2.ONE)
	var u := sc
	# board with upturned tips + stripe
	rr(Rect2(Vector2(-u * 0.85, -u * 0.07), Vector2(u * 1.7, u * 0.14)), col("accent"), u * 0.07)
	rr(Rect2(Vector2(-u * 0.85, -u * 0.07), Vector2(u * 1.7, u * 0.05)), col("accent2"), u * 0.03)
	draw_colored_polygon(PackedVector2Array([Vector2(u * 0.82, -u * 0.07), Vector2(u * 1.02, -u * 0.24), Vector2(u * 0.86, u * 0.05)]), col("accent"))
	draw_colored_polygon(PackedVector2Array([Vector2(-u * 0.82, -u * 0.07), Vector2(-u * 1.02, -u * 0.24), Vector2(-u * 0.86, u * 0.05)]), col("accent"))
	# legs (bent), boots on board
	var hip := Vector2(0, -u * 0.78)
	draw_line(hip, Vector2(-u * 0.34, -u * 0.42), Color("#22304a"), u * 0.20)
	draw_line(Vector2(-u * 0.34, -u * 0.42), Vector2(-u * 0.40, -u * 0.10), Color("#22304a"), u * 0.18)
	draw_line(hip, Vector2(u * 0.36, -u * 0.44), Color("#2c3e5c"), u * 0.20)
	draw_line(Vector2(u * 0.36, -u * 0.44), Vector2(u * 0.42, -u * 0.10), Color("#2c3e5c"), u * 0.18)
	rr(Rect2(Vector2(-u * 0.56, -u * 0.20), Vector2(u * 0.34, u * 0.15)), Color("#14181d"), u * 0.06)
	rr(Rect2(Vector2(u * 0.26, -u * 0.20), Vector2(u * 0.34, u * 0.15)), Color("#14181d"), u * 0.06)
	# torso jacket
	var shoulder := Vector2(u * 0.06, -u * 1.38)
	draw_line(hip, shoulder, Color("#ff8a3d"), u * 0.42)
	draw_line(hip + Vector2(0, -u * 0.1), shoulder, Color("#ffb703"), u * 0.20)
	# arms by pose
	var hand_l := Vector2(-u * 0.62, -u * 1.05)
	var hand_r := Vector2(u * 0.72, -u * 1.55)
	if pose == "grab":
		hand_r = Vector2(u * 0.55, -u * 0.16)
		hand_l = Vector2(-u * 0.75, -u * 1.5)
	elif pose == "spin":
		hand_l = Vector2(-u * 0.85, -u * 1.45)
		hand_r = Vector2(u * 0.9, -u * 1.3)
	elif pose == "flip":
		hand_l = Vector2(-u * 0.45, -u * 0.55)
		hand_r = Vector2(u * 0.45, -u * 0.55)
	draw_line(shoulder, hand_l, Color("#ff8a3d"), u * 0.16)
	draw_line(shoulder, hand_r, Color("#ff8a3d"), u * 0.16)
	draw_circle(hand_l, u * 0.11, Color("#22304a"))
	draw_circle(hand_r, u * 0.11, Color("#22304a"))
	# head + helmet + goggles
	var head := shoulder + Vector2(u * 0.10, -u * 0.34)
	draw_circle(head, u * 0.27, Color("#f2c49b"))
	draw_arc(head, u * 0.29, PI * 0.95, PI * 2.05, 20, col("accent"), u * 0.20)
	rr(Rect2(head + Vector2(-u * 0.05, -u * 0.13), Vector2(u * 0.36, u * 0.17)), Color("#16324a"), u * 0.07)
	rr(Rect2(head + Vector2(u * 0.0, -u * 0.11), Vector2(u * 0.28, u * 0.07)), Color("#7fd4f7"), u * 0.03)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	phase = "pipe"
	dir = 1.0
	energy = 1.0
	rider_x = pipe_cx() - pipe_half() * 0.55
	rider_y = pipe_y(rider_x)
	vx = 420.0 * S
	vy = 0.0
	board_angle = slope_angle(rider_x)
	combo = 0
	combo_count = 0
	time_left = 60.0
	target = 1500 + (level - 1) * 700
	pump_flash = 0.0
	pump_cool = 0.0
	safe_t = 0.0
	best_air = 0.0
	wind = 0.0
	snow.clear()
	for i in 70:
		snow.append(Vector2(rng.randf() * W, rng.randf() * H))
	set_hint("Tap at the lip to launch — then chain tricks!")

func _pump() -> void:
	if phase != "pipe" or pump_cool > 0.0:
		return
	var n := (rider_x - pipe_cx()) / pipe_half()
	var outward := signf(n) == signf(vx) and absf(vx) > 60.0 * S
	if outward and absf(n) > 0.72:
		var quality := 1.0 - absf(absf(n) - 0.92) / 0.28
		energy = clampf(energy + 0.22 + 0.30 * maxf(quality, 0.0), 0.7, 2.1)
		pump_flash = 0.45
		pump_cool = 0.55
		play_sfx("bounce", 0.9 + quality * 0.5)
		floater(Vector2(rider_x, rider_y - 120.0 * S), "PERFECT PUMP!" if quality > 0.75 else "PUMP!", col("accent2"))
		burst(Vector2(rider_x, rider_y), Color.WHITE, 10, 170.0)
	elif outward and absf(n) > 0.35:
		energy = clampf(energy + 0.08, 0.7, 2.1)
		pump_cool = 0.55
		play_sfx("pop", 0.8)
	else:
		pump_cool = 0.35
		play_sfx("click", 0.7)

func _trick(kind: String) -> void:
	if phase != "air":
		return
	trick_pose = kind
	trick_t = 0.55
	combo_count += 1
	var pts := 0
	if kind == "grab":
		pts = 120
		spin_vel *= 0.35
	elif kind == "spin":
		pts = 220
		spin_vel += TAU / 0.85
	else:
		pts = 320
		spin_vel += TAU / 0.7
	combo += pts
	play_sfx("pop", 1.0 + combo_count * 0.12)
	floater(Vector2(rider_x, rider_y - 130.0 * S), kind.to_upper() + " +" + str(pts), col("accent2"))
	burst(Vector2(rider_x, rider_y - 40.0 * S), col("accent2"), 8, 150.0)

func game_button(id: String) -> bool:
	if id in ["grab", "spin", "flip"]:
		_trick(id)
		return true
	if id == "pump":
		_pump()
		return true
	return false

func game_press(pos: Vector2) -> void:
	if phase == "pipe":
		_pump()
	elif phase == "air":
		# Tap zones mirror the trick buttons: left=grab, mid=spin, right=flip.
		if pos.x < W * 0.36:
			_trick("grab")
		elif pos.x < W * 0.68:
			_trick("spin")
		else:
			_trick("flip")

func game_drag(_pos: Vector2, _rel: Vector2) -> void:
	pass

func game_release(_pos: Vector2) -> void:
	pass

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k in [KEY_SPACE, KEY_UP, KEY_W]:
		if phase == "pipe":
			_pump()
		else:
			_trick("spin")
	elif k in [KEY_1, KEY_J, KEY_LEFT, KEY_A]:
		_trick("grab")
	elif k in [KEY_2, KEY_K]:
		_trick("spin")
	elif k in [KEY_3, KEY_L, KEY_RIGHT, KEY_D]:
		_trick("flip")

func _launch() -> void:
	phase = "air"
	dir = signf(rider_x - pipe_cx())
	var lip_x := pipe_cx() + dir * pipe_half()
	rider_x = lip_x
	rider_y = pipe_y(lip_x)
	vy = -(620.0 + 430.0 * energy) * S
	vx = dir * 120.0 * S
	air_time = 0.0
	combo = 0
	combo_count = 0
	spin_vel = 0.0
	board_angle = slope_angle(lip_x)
	trick_pose = ""
	wind = rng.randf_range(-1.0, 1.0) * float(maxi(level - 2, 0)) * 0.35
	play_sfx("shoot", 0.7)
	burst(Vector2(rider_x, rider_y), Color.WHITE, 16, 220.0)
	if pump_flash > 0.0:
		floater(Vector2(rider_x - dir * 90.0 * S, rider_y - 60.0 * S), "BIG AIR!", col("accent"))

func _land() -> void:
	var sa := slope_angle(rider_x)
	var diff := absf(wrapf(board_angle - sa, -PI, PI))
	phase = "pipe"
	dir = -signf(rider_x - pipe_cx())
	if diff > 0.85 and safe_t <= 0.0:
		phase = "bail"
		bail_t = 1.1
		energy = 0.75
		add_shake(12.0)
		play_sfx("explode", 0.9)
		burst(Vector2(rider_x, rider_y), Color.WHITE, 26, 300.0)
		floater(Vector2(rider_x, rider_y - 140.0 * S), "BAIL! Combo lost", Color("#ff4757"))
		combo = 0
		combo_count = 0
		time_left = maxf(time_left - 3.0, 0.0)
		vx = dir * 260.0 * S
		return
	var height_bonus := int(best_air * 1.2)
	var banked := int(float(combo + height_bonus) * (1.0 + 0.25 * float(maxi(combo_count - 1, 0))))
	if banked > 0:
		add_score(banked)
		floater(Vector2(rider_x, rider_y - 150.0 * S), "STOMPED +" + str(banked), Color("#2ee66b"))
		play_sfx("coin", 1.1)
		burst(Vector2(rider_x, rider_y), col("accent2"), 18, 240.0)
	else:
		play_sfx("splash", 1.3)
	combo = 0
	combo_count = 0
	energy = clampf(energy * 0.96 + 0.05, 0.7, 2.1)
	vx = dir * (380.0 + 260.0 * energy) * S
	board_angle = sa

func game_update(delta: float) -> void:
	time_left -= delta
	pump_flash = maxf(0.0, pump_flash - delta)
	pump_cool = maxf(0.0, pump_cool - delta)
	trick_t = maxf(0.0, trick_t - delta)
	safe_t = maxf(0.0, safe_t - delta)
	for i in snow.size():
		var p: Vector2 = snow[i]
		p += Vector2(sin(time * 2.0 + i) * 24.0 * S, 95.0 * S) * delta
		if p.y > H:
			p = Vector2(rng.randf() * W, -6.0)
		snow[i] = p
	if time_left <= 0.0:
		time_left = 0.0
		if score >= target:
			finish_game(true, "You smashed the " + str(target) + " target with huge air and clean landings!", "Pipe Champion!")
		else:
			finish_game(false, "Time! You scored " + str(score) + " of " + str(target) + ". Pump later at the lip for bigger air.")
		return
	if phase == "pipe":
		# Pendulum across the pipe; gravity pulls back to the flat bottom.
		var n := (rider_x - pipe_cx()) / pipe_half()
		vx += -n * 1500.0 * S * energy * delta
		vx *= 1.0 - 0.06 * delta
		rider_x += vx * delta
		rider_y = pipe_y(rider_x)
		board_angle = slope_angle(rider_x)
		if absf(n) >= 0.985 and signf(vx) == signf(n):
			_launch()
	elif phase == "air":
		air_time += delta
		vy += 1450.0 * S * delta
		# Drift out over the deck, then arc back onto the same wall.
		vx += (-dir * 260.0 * S + wind * 90.0 * S) * delta
		rider_x += vx * delta
		rider_y += vy * delta
		board_angle += spin_vel * delta
		spin_vel = move_toward(spin_vel, 0.0, delta * 2.2)
		if trick_t <= 0.0:
			# Rider spots the landing and levels the board when not tricking.
			var sa := slope_angle(clampf(rider_x, pipe_cx() - pipe_half(), pipe_cx() + pipe_half()))
			var diff := wrapf(board_angle - sa, -PI, PI)
			board_angle -= clampf(diff, -2.6 * delta, 2.6 * delta)
		best_air = maxf(best_air, (pipe_y(clampf(rider_x, pipe_cx() - pipe_half(), pipe_cx() + pipe_half())) - rider_y) / S)
		var land_x := clampf(rider_x, pipe_cx() - pipe_half() * 0.99, pipe_cx() + pipe_half() * 0.99)
		if vy > 0.0 and rider_y >= pipe_y(land_x) - 4.0 * S:
			rider_x = land_x
			rider_y = pipe_y(land_x)
			_land()
	elif phase == "bail":
		bail_t -= delta
		rider_x += vx * delta
		vx *= 1.0 - 2.4 * delta
		rider_x = clampf(rider_x, pipe_cx() - pipe_half() * 0.9, pipe_cx() + pipe_half() * 0.9)
		rider_y = pipe_y(rider_x)
		board_angle = lerpf(board_angle, slope_angle(rider_x), 1.0 - exp(-5.0 * delta))
		if bail_t <= 0.0:
			phase = "pipe"
			vx = dir * 420.0 * S

func setup_demo() -> void:
	score = 1240
	time_left = 37.0
	target = 1500
	phase = "air"
	dir = 1.0
	energy = 1.55
	rider_x = pipe_cx() + pipe_half() * 0.86
	rider_y = pipe_y(rider_x) - 265.0 * S
	vx = -40.0 * S
	vy = -260.0 * S
	board_angle = -0.7
	spin_vel = 3.4
	trick_pose = "grab"
	trick_t = 0.5
	combo = 460
	combo_count = 2
	best_air = 240.0
	safe_t = 9.0
	snow.clear()
	for i in 70:
		snow.append(Vector2(rng.randf() * W, rng.randf() * H))

func game_draw() -> void:
	# Night mountains + moon behind the pipe.
	draw_circle(Vector2(W * 0.88, H * 0.16), 44.0 * S, Color("#fff3b0"))
	draw_circle(Vector2(W * 0.88, H * 0.16), 58.0 * S, Color(1, 0.95, 0.7, 0.18))
	var mts := PackedVector2Array()
	for i in 13:
		var x := W * float(i) / 12.0
		mts.append(Vector2(x, H * (0.52 - 0.30 * absf(sin(i * 2.3)))))
	mts.append(Vector2(W, H))
	mts.append(Vector2(0, H))
	draw_colored_polygon(mts, Color("#173d66"))
	for i in 13:
		var x := W * float(i) / 12.0
		var y := H * (0.52 - 0.30 * absf(sin(i * 2.3)))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 34.0 * S, y + 42.0 * S), Vector2(x, y), Vector2(x + 34.0 * S, y + 42.0 * S)]), Color(1, 1, 1, 0.85))
	# Floodlight towers.
	for fx in [0.06, 0.94]:
		var base := Vector2(W * fx, pipe_bottom() + 30.0 * S)
		draw_line(base, base + Vector2(0, -H * 0.52), Color("#22304a"), 9.0 * S)
		rr(Rect2(base + Vector2(-42, -H * 0.52 / S - 34) * S, Vector2(84, 40) * S), Color("#22304a"), 8.0 * S)
		for i in 3:
			draw_circle(base + Vector2(-26 + i * 26, -H * 0.52 / S - 14) * S, 10.0 * S, Color("#fff7ae"))
		draw_circle(base + Vector2(0, -H * 0.52 - 14.0 * S), 90.0 * S, Color(1, 0.97, 0.8, 0.10))
	# Pipe body: layered U with icy walls, coping and sponsor banners.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 41:
		var n := -1.12 + 2.24 * float(i) / 40.0
		var x := pipe_cx() + n * pipe_half()
		outer.append(Vector2(x, pipe_y(clampf(x, pipe_cx() - pipe_half(), pipe_cx() + pipe_half())) + 92.0 * S))
		inner.append(Vector2(x, pipe_y(clampf(x, pipe_cx() - pipe_half(), pipe_cx() + pipe_half()))))
	var body := PackedVector2Array(inner)
	for i in range(outer.size() - 1, -1, -1):
		body.append(outer[i])
	draw_colored_polygon(body, Color("#d9efff"))
	draw_polyline(inner, Color.WHITE, 14.0 * S)
	draw_polyline(inner, Color("#9fd4f7"), 5.0 * S)
	for i in 9:
		var n := -0.9 + float(i) * 0.225
		var x := pipe_cx() + n * pipe_half()
		draw_line(Vector2(x, pipe_y(x) + 16.0 * S), Vector2(x + n * 26.0 * S, pipe_y(x) + 84.0 * S), Color(0.55, 0.78, 0.95, 0.5), 5.0 * S)
	for side in [-1.0, 1.0]:
		var lip := Vector2(pipe_cx() + side * pipe_half(), pipe_y(pipe_cx() + side * pipe_half()))
		draw_circle(lip, 13.0 * S, col("accent"))
		draw_circle(lip, 7.0 * S, Color.WHITE)
		var banner := Rect2(lip + Vector2(-34.0 * S if side < 0.0 else -42.0 * S, 26.0 * S), Vector2(76, 118) * S)
		rr(banner, col("accent") if side < 0.0 else col("accent2"), 8.0 * S)
		text_center("AIR" if side < 0.0 else "PRO", banner.get_center(), 30.0 * S, Color.WHITE, banner.size.x)
	# Crowd silhouettes along the decks.
	for i in 26:
		var side := -1.0 if i < 13 else 1.0
		var x := pipe_cx() + side * (pipe_half() + 46.0 * S + float(i % 13) * 17.0 * S)
		if x < 16.0 * S or x > W - 16.0 * S:
			continue
		var y := pipe_y(pipe_cx() + side * pipe_half()) + 6.0 * S + sin(time * 6.0 + i * 1.7) * 3.0 * S
		draw_circle(Vector2(x, y - 16.0 * S), 8.0 * S, Color("#f2c49b"))
		rr(Rect2(Vector2(x - 8.0 * S, y - 9.0 * S), Vector2(16, 22) * S), [Color("#e63946"), Color("#ffb703"), Color("#2a9d8f"), Color("#9b5de5")][i % 4], 6.0 * S)
	# Pump timing glow near the lip the rider approaches.
	if phase == "pipe":
		var n := (rider_x - pipe_cx()) / pipe_half()
		if signf(vx) == signf(n) and absf(n) > 0.55:
			var lip := Vector2(pipe_cx() + signf(n) * pipe_half(), pipe_y(pipe_cx() + signf(n) * pipe_half()))
			var pulse := 0.55 + 0.45 * sin(time * 14.0)
			draw_arc(lip, (44.0 + 14.0 * pulse) * S, 0, TAU, 36, Color(col("accent2"), 0.35 + 0.55 * pulse), 7.0 * S)
			text_center("TAP!", lip + Vector2(-signf(n) * 10.0 * S, -86.0 * S), 34.0 * S, col("accent2"), 160.0 * S)
	# Rider shadow on the wall + rider.
	var shadow_y := pipe_y(clampf(rider_x, pipe_cx() - pipe_half(), pipe_cx() + pipe_half()))
	var hgt := clampf((shadow_y - rider_y) / (320.0 * S), 0.0, 1.0)
	draw_circle(Vector2(rider_x, shadow_y + 8.0 * S), (46.0 - 22.0 * hgt) * S, Color(0.1, 0.3, 0.5, 0.30 - 0.18 * hgt))
	var pose := trick_pose if trick_t > 0.0 else ""
	if phase == "bail":
		pose = "flip"
	_draw_rider(Vector2(rider_x, rider_y - 6.0 * S), 62.0 * S, board_angle, pose)
	if phase == "air" and combo > 0:
		chip(Rect2(W / 2.0 - 170.0 * S, top_y() + 70.0 * S, 340.0 * S, 54.0 * S), "COMBO x" + str(combo_count) + "  +" + str(combo), 28.0)
	for p in snow:
		draw_circle(p, 3.2 * S, Color(1, 1, 1, 0.8))
	hud("SCORE  " + str(score), str(int(ceil(time_left))) + "s")
	chip(Rect2(W - margin() - 252.0 * S, top_y(), 176.0 * S, 54.0 * S), "TARGET " + str(target), 25.0)
	# Energy meter bottom-left.
	var eb := Rect2(margin(), bottom_y() - 44.0 * S, 230.0 * S, 30.0 * S)
	rr(eb, Color(0, 0, 0, 0.35), 15.0 * S)
	rr(Rect2(eb.position + Vector2(4, 4) * S, Vector2((eb.size.x - 8.0 * S) * clampf((energy - 0.7) / 1.4, 0.0, 1.0), eb.size.y - 8.0 * S)), col("accent2"), 11.0 * S)
	text_left("AIR POWER", eb.position + Vector2(6.0 * S, -20.0 * S), 22.0 * S, Color.WHITE)
	# Trick buttons stacked on the right edge.
	var bx := W - margin() - 168.0 * S
	var labels := [["grab", "GRAB 120"], ["spin", "SPIN 220"], ["flip", "FLIP 320"]]
	for i in 3:
		var by := H * 0.34 + float(i) * 92.0 * S
		var c: Color = col("accent") if phase == "air" else Color(0.2, 0.25, 0.35, 0.75)
		if i == 1:
			c = Color("#2a9d8f") if phase == "air" else c
		elif i == 2:
			c = Color("#9b5de5") if phase == "air" else c
		add_button(str(labels[i][0]), Rect2(bx, by, 168.0 * S, 76.0 * S), str(labels[i][1]), c, Color.WHITE, 27.0)
	if phase == "pipe":
		add_button("pump", Rect2(margin(), bottom_y() - 150.0 * S, 190.0 * S, 76.0 * S), "PUMP!", col("accent"), Color.WHITE, 32.0)
