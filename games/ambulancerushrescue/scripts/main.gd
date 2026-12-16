extends "res://scripts/framework.gd"
# Ambulance Rush Rescue — siren through traffic, collect the patient, race to hospital.

var amb_x: float = 0.0
var target_x: float = 0.0
var speed: float = 0.0
var dragging: bool = false
var steer_key: float = 0.0
var throttle_touch: float = 0.0
var throttle_key: float = 0.0
var siren: bool = true
var phase: int = 0 # 0 to patient, 1 loading, 2 to hospital
var dist_left: float = 3000.0
var dist_total: float = 3000.0
var load_timer: float = 0.0
var stability: float = 100.0
var damage: float = 0.0
var traffic: Array = [] # {x, y, speed, color, pull}
var cones: Array = [] # {x, y}
var spawn_timer: float = 0.0
var cone_timer: float = 0.0
var road_offset: float = 0.0
var hit_cd: float = 0.0
var elapsed: float = 0.0
var near_misses: int = 0

const TRAFFIC_COLORS := [Color("#4361ee"), Color("#2a9d8f"), Color("#9b5de5"), Color("#f4f1de"), Color("#ff8a3d")]

func config() -> Dictionary:
	return {
		"title": "Ambulance Rush Rescue",
		"tagline": "Sirens on! Every second saves a life.",
		"howto": "Drag to steer between traffic. Hold GAS to speed up, BRAKE to slow down.\n\nWith the siren on, cars ahead slowly pull aside — give them room! Reach the patient, then race to the hospital while keeping the patient stable: harsh hits drop stability fast. Arrive with time to spare for a bonus.",
		"seed": 6404, "sfx_base": 520.0,
		"music_notes": [440.0, 523.3, 659.3, 783.99, 659.3, 523.3],
		"palette": {"bg_top": Color("#0f3057"), "bg_bottom": Color("#127a8a"), "accent": Color("#ff4757"), "accent2": Color("#38e1ff"), "panel": Color("#173a5e")},
	}

func road() -> Rect2:
	var w := minf(W * 0.78, 560.0 * S)
	return Rect2(W / 2.0 - w / 2.0, 0, w, H)

func amb_y() -> float:
	return bottom_y() - 300.0 * S

func lane_x(i: int) -> float:
	var r := road()
	return r.position.x + r.size.x * (float(i) + 0.5) / 3.0

func _leg_distance() -> float:
	return (3400.0 + level * 700.0) * S

func game_start() -> void:
	amb_x = lane_x(1)
	target_x = amb_x
	speed = 380.0 * S
	dragging = false
	steer_key = 0.0
	throttle_touch = 0.0
	throttle_key = 0.0
	siren = true
	phase = 0
	dist_total = _leg_distance()
	dist_left = dist_total
	load_timer = 0.0
	stability = 100.0
	damage = 0.0
	traffic.clear()
	cones.clear()
	spawn_timer = 0.8
	cone_timer = 3.0
	road_offset = 0.0
	hit_cd = 0.0
	elapsed = 0.0
	near_misses = 0
	set_hint("Drag to steer — siren makes cars pull aside!")

func _pedal_rects() -> Dictionary:
	# Side pedals above the hint bar so labels never overlap it.
	var y := bottom_y() - 262.0 * S
	return {"gas": Rect2(margin() * 0.5, y, 96.0 * S, 120.0 * S),
		"brake": Rect2(W - margin() * 0.5 - 96.0 * S, y, 96.0 * S, 120.0 * S)}

func game_press(pos: Vector2) -> void:
	var p := _pedal_rects()
	if Rect2(p["gas"]).has_point(pos):
		throttle_touch = 1.0
	elif Rect2(p["brake"]).has_point(pos):
		throttle_touch = -1.0
	else:
		dragging = true
		target_x = pos.x

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var p := _pedal_rects()
	if Rect2(p["gas"]).has_point(pos):
		throttle_touch = 1.0
	elif Rect2(p["brake"]).has_point(pos):
		throttle_touch = -1.0
	elif dragging:
		target_x = pos.x

func game_release(_pos: Vector2) -> void:
	dragging = false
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
	elif k == KEY_SPACE and pressed:
		_toggle_siren()

func _toggle_siren() -> void:
	siren = not siren
	play_sfx("click")
	floater(Vector2(amb_x, amb_y() - 120.0 * S), "SIREN " + ("ON" if siren else "OFF"), col("accent2"))

func game_button(id: String) -> bool:
	if id == "siren":
		_toggle_siren()
		return true
	return false

func _hit(at: Vector2, label: String, harsh: float) -> void:
	if hit_cd > 0.0:
		return
	hit_cd = 0.9
	damage += harsh
	speed *= 0.45
	add_shake(11.0)
	play_sfx("explode", 1.15)
	burst(at, Color("#ffb703"), 18, 300.0)
	if phase == 2:
		stability = maxf(0.0, stability - harsh * 1.15)
		floater(at + Vector2(0, -70.0 * S), label + " Stability -" + str(int(harsh * 1.15)), Color("#ff6b6b"))
	else:
		floater(at + Vector2(0, -70.0 * S), label, Color("#ff6b6b"))

func game_update(delta: float) -> void:
	elapsed += delta
	hit_cd = maxf(0.0, hit_cd - delta)
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	if phase == 1:
		# Loading the patient: world eases to a stop.
		speed = lerpf(speed, 0.0, 1.0 - exp(-2.4 * delta))
		load_timer -= delta
		if load_timer <= 0.0:
			phase = 2
			dist_total = _leg_distance()
			dist_left = dist_total
			stability = 100.0
			play_sfx("match")
			set_hint("Patient aboard! Reach the hospital — drive smooth!")
			floater(Vector2(amb_x, amb_y() - 130.0 * S), "TO HOSPITAL!", col("accent2"))
	else:
		var cruise := (520.0 + level * 26.0) * S
		var target_speed := cruise
		if throttle > 0.0:
			target_speed = cruise * 1.38
		elif throttle < 0.0:
			target_speed = cruise * 0.42
		speed = lerpf(speed, target_speed, 1.0 - exp(-1.5 * delta))
		dist_left -= speed * delta
		if dist_left <= 0.0:
			if phase == 0:
				phase = 1
				load_timer = 2.2
				add_score(300)
				play_sfx("coin")
				floater(Vector2(amb_x, amb_y() - 130.0 * S), "PATIENT REACHED +300", col("accent2"))
				traffic.clear()
				cones.clear()
			else:
				var time_bonus := maxi(0, int(150.0 - elapsed)) * 4
				var care_bonus := int(stability) * 5
				add_score(500 + time_bonus + care_bonus)
				finish_game(true, "Delivered safely! Stability " + str(int(stability)) + "% (care bonus +" + str(care_bonus) + "), time bonus +" + str(time_bonus) + ", " + str(near_misses) + " near misses.", "Life Saved!")
				return
	if phase == 2:
		stability = maxf(0.0, stability - delta * (1.15 + level * 0.22))
		if stability <= 0.0:
			finish_game(false, "The patient's stability crashed before you reached the hospital. Gentler driving next run!", "Too Rough")
			return
	if damage >= 100.0:
		finish_game(false, "The ambulance is too damaged to continue (" + str(int(damage)) + "%).")
		return
	# Steering: drag target or keyboard.
	var r := road()
	if steer_key != 0.0:
		target_x = amb_x + steer_key * 420.0 * S
	target_x = clampf(target_x, r.position.x + 44.0 * S, r.end.x - 44.0 * S)
	amb_x = lerpf(amb_x, target_x, 1.0 - exp(-9.0 * delta))
	road_offset = fmod(road_offset + speed * delta, 130.0 * S)
	# Traffic spawning (not while loading).
	if phase != 1:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = rng.randf_range(0.85, 1.5) * clampf(560.0 * S / maxf(speed, 1.0), 0.6, 1.2) * clampf(1.0 - level * 0.05, 0.62, 1.0)
			var lane := rng.randi_range(0, 2)
			var clear := true
			for car in traffic:
				if float(car["y"]) < 90.0 * S and absf(float(car["x"]) - lane_x(lane)) < 90.0 * S:
					clear = false
			if clear:
				traffic.append({"x": lane_x(lane), "y": -170.0 * S, "speed": rng.randf_range(210.0, 330.0) * S,
					"color": TRAFFIC_COLORS[rng.randi_range(0, TRAFFIC_COLORS.size() - 1)], "pull": 0.0, "passed": false})
		cone_timer -= delta
		if cone_timer <= 0.0:
			cone_timer = rng.randf_range(3.2, 5.5)
			var lane := rng.randi_range(0, 2)
			for i in 3:
				cones.append({"x": lane_x(lane) + (i - 1) * 52.0 * S, "y": -80.0 * S - absf(i - 1) * 40.0 * S, "hit": false})
	for car in traffic:
		var cy: float = float(car["y"]) + (speed - float(car["speed"])) * delta
		car["y"] = cy
		# Siren: cars ahead of us slowly pull toward the nearest kerb.
		var ahead := amb_y() - cy
		if siren and ahead > 40.0 * S and ahead < 460.0 * S and absf(float(car["x"]) - amb_x) < 130.0 * S:
			var kerb := r.position.x + 42.0 * S if float(car["x"]) < W / 2.0 else r.end.x - 42.0 * S
			car["x"] = lerpf(float(car["x"]), kerb, 1.0 - exp(-0.85 * delta))
			car["pull"] = 1.0
		if not car["passed"] and cy > amb_y() + 110.0 * S:
			car["passed"] = true
			if absf(float(car["x"]) - amb_x) < 118.0 * S:
				near_misses += 1
				add_score(25)
				floater(Vector2(amb_x, amb_y() - 120.0 * S), "NEAR MISS +25", col("accent2"))
				play_sfx("splash", 1.5)
		if hit_cd <= 0.0 and absf(cy - amb_y()) < 128.0 * S and absf(float(car["x"]) - amb_x) < 76.0 * S:
			_hit(Vector2(float(car["x"]), cy), "CRASH!", 16.0)
			car["y"] = cy - 200.0 * S
			car["x"] = clampf(float(car["x"]) + (90.0 * S if float(car["x"]) >= amb_x else -90.0 * S), r.position.x + 42.0 * S, r.end.x - 42.0 * S)
	traffic = traffic.filter(func(car): return float(car["y"]) < H + 220.0 * S)
	for cone in cones:
		cone["y"] = float(cone["y"]) + speed * delta
		if not cone["hit"] and absf(float(cone["y"]) - amb_y()) < 84.0 * S and absf(float(cone["x"]) - amb_x) < 52.0 * S:
			cone["hit"] = true
			_hit(Vector2(float(cone["x"]), float(cone["y"])), "CONES!", 7.0)
	cones = cones.filter(func(cone): return float(cone["y"]) < H + 120.0 * S)
	add_score(0) # score changes via bonuses; keep framework score authoritative

func setup_demo() -> void:
	phase = 2
	score = 640
	near_misses = 4
	stability = 72.0
	damage = 22.0
	elapsed = 58.0
	dist_total = _leg_distance()
	dist_left = dist_total * 0.66
	speed = 620.0 * S
	amb_x = lane_x(1)
	target_x = amb_x
	traffic = [
		{"x": road().position.x + 46.0 * S, "y": H * 0.34, "speed": 260.0 * S, "color": TRAFFIC_COLORS[0], "pull": 1.0, "passed": false},
		{"x": road().end.x - 46.0 * S, "y": H * 0.46, "speed": 280.0 * S, "color": TRAFFIC_COLORS[1], "pull": 1.0, "passed": false},
		{"x": lane_x(0), "y": H * 0.14, "speed": 240.0 * S, "color": TRAFFIC_COLORS[3], "pull": 0.0, "passed": false},
	]
	cones = [{"x": lane_x(2), "y": H * 0.24, "hit": false}, {"x": lane_x(2) + 52.0 * S, "y": H * 0.24 - 40.0 * S, "hit": false}]

func _draw_vehicle(c: Vector2, w: float, color: Color, ambulance: bool) -> void:
	var h := w * (2.05 if ambulance else 1.85)
	rr(Rect2(c + Vector2(-w / 2.0 + 5.0 * S, -h / 2.0 + 10.0 * S), Vector2(w, h)), Color(0, 0, 0, 0.35), w * 0.26)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			rr(Rect2(c + Vector2(sx * w * 0.5 - w * 0.09, sy * h * 0.34 - h * 0.11), Vector2(w * 0.18, h * 0.22)), Color("#14181d"), w * 0.07)
	rr(Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h)), color, w * 0.24, Color(0, 0, 0, 0.35), 2)
	if ambulance:
		rr(Rect2(c + Vector2(-w * 0.5, -h * 0.08), Vector2(w, h * 0.16)), Color("#ff4757"), w * 0.05)
		rr(Rect2(c + Vector2(-w * 0.36, -h * 0.47), Vector2(w * 0.72, h * 0.24)), Color("#16324a"), w * 0.14)
		rr(Rect2(c + Vector2(-w * 0.36, -h * 0.47), Vector2(w * 0.72, h * 0.11)), Color("#7fd4f7"), w * 0.09)
		# Red cross on the box.
		var cc := c + Vector2(0, h * 0.27)
		rr(Rect2(cc - Vector2(w * 0.11, w * 0.32), Vector2(w * 0.22, w * 0.64)), Color("#ff4757"), w * 0.05)
		rr(Rect2(cc - Vector2(w * 0.32, w * 0.11), Vector2(w * 0.64, w * 0.22)), Color("#ff4757"), w * 0.05)
		# Flashing light bar.
		var flash := fmod(time * 2.6, 1.0) < 0.5
		if siren:
			draw_circle(c + Vector2(-w * 0.3, -h * 0.2), w * 0.34, Color(1, 0.2, 0.25, 0.3 if flash else 0.06))
			draw_circle(c + Vector2(w * 0.3, -h * 0.2), w * 0.34, Color(0.2, 0.45, 1, 0.06 if flash else 0.3))
		rr(Rect2(c + Vector2(-w * 0.42, -h * 0.24), Vector2(w * 0.4, h * 0.075)), Color("#ff2e4d") if flash or not siren else Color("#7a1622"), w * 0.04)
		rr(Rect2(c + Vector2(w * 0.02, -h * 0.24), Vector2(w * 0.4, h * 0.075)), Color("#2e7bff") if not flash or not siren else Color("#163a7a"), w * 0.04)
	else:
		rr(Rect2(c + Vector2(-w * 0.34, -h * 0.16), Vector2(w * 0.68, h * 0.4)), Color("#16324a"), w * 0.16)
		rr(Rect2(c + Vector2(-w * 0.34, -h * 0.16), Vector2(w * 0.68, h * 0.14)), Color("#7fd4f7"), w * 0.1)
	draw_circle(c + Vector2(-w * 0.3, -h * 0.46), w * 0.09, Color("#fff7ae"))
	draw_circle(c + Vector2(w * 0.3, -h * 0.46), w * 0.09, Color("#fff7ae"))
	draw_circle(c + Vector2(-w * 0.3, h * 0.46), w * 0.08, Color("#ff3b30"))
	draw_circle(c + Vector2(w * 0.3, h * 0.46), w * 0.08, Color("#ff3b30"))

func draw_emblem(c: Vector2, r: float) -> void:
	var save_s := S
	S = r / 96.0
	_draw_vehicle(c, r * 0.92, Color.WHITE, true)
	S = save_s

func game_draw() -> void:
	var r := road()
	# City sides: pavements, buildings, trees scrolling past.
	draw_rect(Rect2(0, 0, r.position.x, H), Color("#5d7a68"))
	draw_rect(Rect2(r.end.x, 0, W - r.end.x, H), Color("#5d7a68"))
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 6404
	for i in 8:
		var y := fmod(i * 210.0 * S + road_offset * 2.2, H + 210.0 * S) - 105.0 * S
		var bh := rng2.randf_range(90.0, 150.0) * S
		rr(Rect2(8.0 * S, y, r.position.x - 22.0 * S, bh), Color("#6b7f9e") if i % 2 == 0 else Color("#7a6b8c"), 10.0 * S)
		rr(Rect2(r.end.x + 14.0 * S, y + 70.0 * S, W - r.end.x - 22.0 * S, bh), Color("#7a6b8c") if i % 2 == 0 else Color("#6b7f9e"), 10.0 * S)
		draw_circle(Vector2(r.position.x - 16.0 * S, y + bh + 36.0 * S), 22.0 * S, Color("#2e7d4f"))
		draw_circle(Vector2(r.end.x + 16.0 * S, y + 30.0 * S), 20.0 * S, Color("#2e7d4f"))
	draw_rect(r, Color("#2f353f"))
	draw_rect(Rect2(r.position.x, 0, 9.0 * S, H), Color("#f4f1de"))
	draw_rect(Rect2(r.end.x - 9.0 * S, 0, 9.0 * S, H), Color("#f4f1de"))
	for l in [1, 2]:
		var x := r.position.x + r.size.x * float(l) / 3.0
		var y := -130.0 * S + road_offset
		while y < H + 60.0 * S:
			rr(Rect2(x - 5.0 * S, y, 10.0 * S, 66.0 * S), Color(1, 1, 1, 0.7), 5.0 * S)
			y += 130.0 * S
	# Destination scenery near the end of a leg.
	if phase != 1 and dist_left < 1500.0 * S:
		var dy := amb_y() - dist_left * 0.42
		if dy > top_y() + 120.0 * S:
			if phase == 0:
				rr(Rect2(r.end.x + 8.0 * S, dy - 40.0 * S, W - r.end.x - 16.0 * S, 110.0 * S), Color("#f4f1de"), 10.0 * S)
				text_center("✚", Vector2((r.end.x + W) / 2.0, dy), 52.0 * S, Color("#ff4757"), 90.0 * S)
				text_center("PATIENT", Vector2((r.end.x + W) / 2.0, dy + 52.0 * S), 20.0 * S, Color("#333a44"), 110.0 * S)
				draw_circle(Vector2(r.end.x - 30.0 * S, dy + 30.0 * S), 14.0 * S, Color("#ffd9a0"))
				rr(Rect2(r.end.x - 62.0 * S, dy + 42.0 * S, 64.0 * S, 18.0 * S), Color("#ff8a3d"), 8.0 * S)
			else:
				rr(Rect2(6.0 * S, dy - 60.0 * S, r.position.x - 12.0 * S, 150.0 * S), Color("#eef4fb"), 10.0 * S)
				rr(Rect2(6.0 * S, dy - 60.0 * S, r.position.x - 12.0 * S, 34.0 * S), Color("#ff4757"), 10.0 * S)
				text_center("H", Vector2(r.position.x / 2.0, dy - 42.0 * S), 30.0 * S, Color.WHITE, 80.0 * S)
				text_center("✚", Vector2(r.position.x / 2.0, dy + 26.0 * S), 56.0 * S, Color("#ff4757"), 90.0 * S)
	for cone in cones:
		var p := Vector2(float(cone["x"]), float(cone["y"]))
		if cone["hit"]:
			draw_circle(p, 14.0 * S, Color("#8a4b2a"))
		else:
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -22) * S, p + Vector2(15, 13) * S, p + Vector2(-15, 13) * S]), Color("#ff7b00"))
			draw_line(p + Vector2(-8, 0) * S, p + Vector2(8, 0) * S, Color.WHITE, 6.0 * S)
	for car in traffic:
		_draw_vehicle(Vector2(float(car["x"]), float(car["y"])), 92.0 * S, Color(car["color"]), false)
		if float(car["pull"]) > 0.0 and siren:
			text_center("!", Vector2(float(car["x"]), float(car["y"]) - 104.0 * S), 34.0 * S, col("accent2"), 60.0 * S)
	_draw_vehicle(Vector2(amb_x, amb_y()), 104.0 * S, Color.WHITE, true)
	if phase == 1:
		var pulse := 1.0 + 0.08 * sin(time * 6.0)
		rr(Rect2(W / 2.0 - 190.0 * S * pulse, amb_y() - 250.0 * S, 380.0 * S * pulse, 66.0 * S), Color(0, 0, 0, 0.55), 20.0 * S)
		text_center("🚑 LOADING PATIENT…", Vector2(W / 2.0, amb_y() - 217.0 * S), 30.0 * S, Color.WHITE, 380.0 * S)
	# Progress + stability bars under the HUD.
	var bar := Rect2(margin(), top_y() + 66.0 * S, W - 2.0 * margin(), 32.0 * S)
	rr(bar, Color(0, 0, 0, 0.45), 16.0 * S, Color(1, 1, 1, 0.35), 1)
	var prog := clampf(1.0 - dist_left / maxf(1.0, dist_total), 0.0, 1.0)
	rr(Rect2(bar.position + Vector2(4, 4) * S, Vector2((bar.size.x - 8.0 * S) * prog, bar.size.y - 8.0 * S)),
		col("accent") if phase == 0 else Color("#2ee66b"), 12.0 * S)
	text_center(("TO PATIENT  " if phase == 0 else ("LOADING…" if phase == 1 else "TO HOSPITAL  ")) + str(maxi(0, int(dist_left / (18.0 * S)))) + " m",
		bar.get_center(), 23.0 * S, Color.WHITE, bar.size.x)
	if phase == 2:
		var sbar := Rect2(margin(), top_y() + 106.0 * S, W - 2.0 * margin(), 30.0 * S)
		rr(sbar, Color(0, 0, 0, 0.45), 15.0 * S, Color(1, 1, 1, 0.35), 1)
		rr(Rect2(sbar.position + Vector2(4, 4) * S, Vector2((sbar.size.x - 8.0 * S) * stability / 100.0, sbar.size.y - 8.0 * S)),
			Color("#2ee66b") if stability > 40.0 else Color("#ff4757"), 11.0 * S)
		text_center("♥ PATIENT STABILITY " + str(int(stability)) + "%", sbar.get_center(), 22.0 * S, Color.WHITE, sbar.size.x)
	# Pedals + siren button (all clear of the hint bar).
	var p := _pedal_rects()
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	rr(Rect2(p["gas"]), Color("#2e9e4f", 0.9 if throttle > 0.0 else 0.55), 20.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▲", Rect2(p["gas"]).get_center() + Vector2(0, -22.0 * S), 34.0 * S, Color.WHITE, 96.0 * S)
	text_center("GAS", Rect2(p["gas"]).get_center() + Vector2(0, 22.0 * S), 30.0 * S, Color.WHITE, 96.0 * S)
	rr(Rect2(p["brake"]), Color("#c1121f", 0.9 if throttle < 0.0 else 0.55), 20.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▼", Rect2(p["brake"]).get_center() + Vector2(0, -22.0 * S), 34.0 * S, Color.WHITE, 96.0 * S)
	text_center("BRAKE", Rect2(p["brake"]).get_center() + Vector2(0, 22.0 * S), 28.0 * S, Color.WHITE, 96.0 * S)
	add_button("siren", Rect2(W / 2.0 - 105.0 * S, bottom_y() - 196.0 * S, 210.0 * S, 58.0 * S),
		"🚨 SIREN " + ("ON" if siren else "OFF"), col("accent") if siren else Color(0, 0, 0, 0.4), Color.WHITE, 27.0)
	hud("SCORE  " + str(score), str(int(speed / S * 0.18)) + " km/h")
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), "🔧 " + str(int(damage)) + "%", 26.0)
