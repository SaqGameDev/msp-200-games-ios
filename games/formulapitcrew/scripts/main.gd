extends "res://scripts/framework.gd"
# Formula Pit Crew — sequence pit stops: tires, fuel, wing, release vs the rival crew.

var phase: String = "arrive" # arrive / tasks / depart / between
var phase_t: float = 0.0
var car_x: float = 0.0
var stop_num: int = 1
var stops_total: int = 3
var race_pos: int = 8
var tasks: Array = [] # ordered task ids for this stop
var task_idx: int = 0
var wheel_order: Array = [] # permutation of 0..3
var wheel_idx: int = 0
var wheels_done: Array = [false, false, false, false]
var fuel_level: float = 0.0
var fuel_target_lo: float = 0.62
var fuel_target_hi: float = 0.82
var fuel_holding: bool = false
var fuel_done: bool = false
var wing_angle: int = 0
var wing_target: int = 3
var wing_done: bool = false
var weather: String = "dry"
var tire_choice_done: bool = false
var pit_time: float = 0.0
var rival_time: float = 9.0
var penalties: float = 0.0
var last_result: String = ""
var safe_t: float = 0.0
var crew_bob: float = 0.0
var gun_flash: float = 0.0
var gun_pos := Vector2.ZERO

const WHEEL_NAMES := ["FRONT-LEFT", "FRONT-RIGHT", "REAR-LEFT", "REAR-RIGHT"]

func config() -> Dictionary:
	return {
		"title": "Formula Pit Crew",
		"tagline": "Four tires, perfect fuel, lightning release!",
		"howto": "Your car dives into the pit box — work the highlighted task fast!\n\nTap the glowing wheel in order to swap all 4 tires. HOLD the fuel button and release inside the green zone — overfill costs time! Later levels add rain-tire choice and front-wing adjustment.\n\nFinish each stop quicker than the rival crew to gain race positions. End the race in the top 5 to win!",
		"seed": 6005, "sfx_base": 640.0,
		"music_notes": [440.0, 523.3, 659.3, 880.0, 659.3, 523.3],
		"palette": {"bg_top": Color("#0a1628"), "bg_bottom": Color("#14335c"), "accent": Color("#e10600"), "accent2": Color("#ffd60a"), "panel": Color("#10233f")},
	}

func car_cx() -> float:
	return W * 0.44

func car_cy() -> float:
	return H * 0.56

# Wheel centres (top-down car, nose to the right).
func wheel_pos(i: int) -> Vector2:
	var cx := car_x
	var cy := car_cy()
	var dx := 252.0 * S if i < 2 else -252.0 * S
	var dy := -128.0 * S if i % 2 == 0 else 128.0 * S
	return Vector2(cx + dx, cy + dy)

func draw_emblem(c: Vector2, r: float) -> void:
	# Top-down F1 car with a fresh tire and fuel hose.
	var save_x := car_x
	car_x = c.x
	_draw_car(c, r * 1.05)
	car_x = save_x
	draw_circle(c + Vector2(r * 0.95, -r * 0.85), r * 0.34, Color("#14181d"))
	draw_circle(c + Vector2(r * 0.95, -r * 0.85), r * 0.17, Color("#cfd8dc"))
	draw_arc(c + Vector2(r * 0.55, r * 0.75), r * 0.5, -1.2, 1.4, 24, col("accent2"), r * 0.09)

func _draw_car(c: Vector2, u: float) -> void:
	# Top-down formula car, nose right. u ~ half length.
	# Shadow.
	rr(Rect2(c + Vector2(-u * 1.02, -u * 0.40) + Vector2(8, 14) * S, Vector2(u * 2.04, u * 0.80)), Color(0, 0, 0, 0.35), u * 0.3)
	# Floor + sidepods.
	rr(Rect2(c + Vector2(-u * 0.88, -u * 0.34), Vector2(u * 1.55, u * 0.68)), Color("#1b1e24"), u * 0.22)
	rr(Rect2(c + Vector2(-u * 0.55, -u * 0.42), Vector2(u * 0.95, u * 0.84)), col("accent"), u * 0.30)
	rr(Rect2(c + Vector2(-u * 0.55, -u * 0.42), Vector2(u * 0.95, u * 0.30)), col("accent").lightened(0.25), u * 0.24)
	# Nose cone tapering to the front wing.
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(u * 0.30, -u * 0.20), c + Vector2(u * 1.02, -u * 0.07),
		c + Vector2(u * 1.02, u * 0.07), c + Vector2(u * 0.30, u * 0.20)]), col("accent"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(u * 0.30, -u * 0.20), c + Vector2(u * 1.02, -u * 0.07),
		c + Vector2(u * 1.02, 0), c + Vector2(u * 0.30, 0)]), col("accent").lightened(0.3))
	# Front wing (adjustable flap angle shown by offset).
	var flap := float(wing_angle) * u * 0.012
	rr(Rect2(c + Vector2(u * 0.92 + flap, -u * 0.58), Vector2(u * 0.20, u * 1.16)), Color("#14181d"), u * 0.06)
	rr(Rect2(c + Vector2(u * 0.92 + flap, -u * 0.58), Vector2(u * 0.20, u * 0.16)), col("accent2"), u * 0.05)
	rr(Rect2(c + Vector2(u * 0.92 + flap, u * 0.42), Vector2(u * 0.20, u * 0.16)), col("accent2"), u * 0.05)
	# Rear wing.
	rr(Rect2(c + Vector2(-u * 1.08, -u * 0.46), Vector2(u * 0.18, u * 0.92)), Color("#14181d"), u * 0.06)
	rr(Rect2(c + Vector2(-u * 1.08, -u * 0.46), Vector2(u * 0.18, u * 0.14)), Color.WHITE, u * 0.05)
	# Cockpit, halo, helmet, airbox.
	rr(Rect2(c + Vector2(-u * 0.38, -u * 0.24), Vector2(u * 0.72, u * 0.48)), Color("#10131a"), u * 0.20)
	draw_arc(c + Vector2(u * 0.02, 0), u * 0.30, -1.25, 1.25, 24, Color("#2b2f36"), u * 0.09)
	draw_circle(c + Vector2(-u * 0.08, 0), u * 0.20, col("accent2"))
	draw_arc(c + Vector2(-u * 0.08, 0), u * 0.20, -0.7, 0.7, 16, Color("#16324a"), u * 0.10)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-u * 0.30, -u * 0.13), c + Vector2(-u * 0.78, -u * 0.05),
		c + Vector2(-u * 0.78, u * 0.05), c + Vector2(-u * 0.30, u * 0.13)]), Color("#8f0400"))
	# Livery stripe + number.
	rr(Rect2(c + Vector2(-u * 0.85, -u * 0.055), Vector2(u * 1.7, u * 0.11)), Color.WHITE, u * 0.05)
	text_center("7", c + Vector2(u * 0.52, 0), u * 0.34, Color.WHITE, u * 0.5)

func _draw_wheel(p: Vector2, done: bool, active: bool) -> void:
	var r := 52.0 * S
	if active:
		var pulse := 0.6 + 0.4 * sin(time * 9.0)
		draw_arc(p, r + (14.0 + 8.0 * pulse) * S, 0, TAU, 40, Color(col("accent2"), 0.45 + 0.5 * pulse), 8.0 * S)
	draw_circle(p + Vector2(4, 7) * S, r, Color(0, 0, 0, 0.35))
	draw_circle(p, r, Color("#14181d"))
	draw_arc(p, r * 0.82, 0, TAU, 36, Color("#2b2f36"), 9.0 * S)
	# Tire compound ring: red slicks / blue wets.
	var ring := Color("#3d9be9") if weather == "rain" else col("accent")
	draw_arc(p, r * 0.66, 0, TAU, 36, ring, 10.0 * S)
	draw_circle(p, r * 0.42, Color("#454b54"))
	draw_circle(p, r * 0.20, col("accent2") if done else Color("#90a4ae"))
	for i in 5:
		var a := float(i) * TAU / 5.0 + 0.4
		draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.32, 5.5 * S, Color("#cfd8dc"))
	if done:
		text_center("✓", p, 44.0 * S, Color("#2ee66b"), 90.0 * S)

func _draw_crew(p: Vector2, color: Color, phase_off: float, kneel: bool) -> void:
	var bob := sin(time * 8.0 + phase_off) * (2.0 if kneel else 5.0) * S
	var hip := p + Vector2(0, (-34.0 if kneel else -52.0) * S + bob)
	draw_line(hip, p + Vector2(-14.0 * S, 0), Color("#22304a"), 13.0 * S)
	draw_line(hip, p + Vector2(16.0 * S, 0), Color("#2c3e5c"), 13.0 * S)
	var shoulder := hip + Vector2(0, -44.0 * S)
	draw_line(hip, shoulder, color, 30.0 * S)
	draw_line(shoulder, shoulder + Vector2(-30.0 * S, 26.0 * S + bob), color, 11.0 * S)
	draw_line(shoulder, shoulder + Vector2(32.0 * S, 20.0 * S - bob), color, 11.0 * S)
	draw_circle(shoulder + Vector2(0, -22.0 * S), 16.0 * S, Color("#f2c49b"))
	draw_arc(shoulder + Vector2(0, -24.0 * S), 17.0 * S, PI, TAU, 16, color, 13.0 * S)

func game_start() -> void:
	stop_num = 1
	race_pos = 8
	phase = "arrive"
	phase_t = 0.0
	car_x = -420.0 * S
	safe_t = 0.0
	last_result = ""
	_setup_stop()
	set_hint("Tap the glowing wheel when the car stops!")

func _setup_stop() -> void:
	weather = "rain" if (level >= 3 and stop_num >= 2) or (level >= 4 and stop_num == 1) else "dry"
	tasks = []
	if weather == "rain":
		tasks.append("tirechoice")
	tasks.append("wheels")
	tasks.append("fuel")
	if level >= 2:
		tasks.append("wing")
	tasks.append("release")
	task_idx = 0
	wheel_order = [0, 1, 2, 3]
	wheel_order.shuffle()
	wheel_idx = 0
	wheels_done = [false, false, false, false]
	fuel_level = rng.randf_range(0.08, 0.2)
	var zone_w := maxf(0.24 - float(level) * 0.02, 0.12)
	fuel_target_lo = rng.randf_range(0.55, 0.72)
	fuel_target_hi = fuel_target_lo + zone_w
	fuel_holding = false
	fuel_done = false
	wing_angle = rng.randi_range(-2, 2)
	wing_target = wing_angle + rng.randi_range(2, 4) * (1 if rng.randf() < 0.5 else -1)
	wing_target = clampi(wing_target, -6, 6)
	wing_done = false
	tire_choice_done = false
	pit_time = 0.0
	penalties = 0.0
	rival_time = maxf(11.5 - float(level) * 0.9 - float(stop_num) * 0.5, 5.5) + rng.randf_range(-0.6, 0.6)

func current_task() -> String:
	if task_idx < tasks.size():
		return str(tasks[task_idx])
	return "done"

func _next_task() -> void:
	task_idx += 1
	play_sfx("match", 1.1)

func _penalty(sec: float, msg: String) -> void:
	penalties += sec
	pit_time += sec
	add_shake(7.0)
	play_sfx("hit")
	floater(Vector2(car_cx(), car_cy() - 250.0 * S), msg + " +" + str(sec) + "s", Color("#ff4757"))

func _tap_wheel(i: int) -> void:
	if current_task() != "wheels":
		return
	if i == int(wheel_order[wheel_idx]):
		wheels_done[i] = true
		wheel_idx += 1
		gun_flash = 0.3
		gun_pos = wheel_pos(i)
		play_sfx("shoot", 1.5)
		burst(wheel_pos(i), col("accent2"), 12, 200.0)
		floater(wheel_pos(i) + Vector2(0, -84.0 * S), WHEEL_NAMES[i] + " ✓", Color("#2ee66b"))
		if wheel_idx >= 4:
			add_score(200)
			_next_task()
	else:
		_penalty(0.6, "Wrong wheel!")

func _release_car() -> void:
	if current_task() != "release":
		return
	phase = "depart"
	phase_t = 0.0
	play_sfx("win", 1.2)
	var diff := rival_time - pit_time
	if diff >= 0.0:
		var gain := 2 if diff > 2.2 else 1
		race_pos = maxi(race_pos - gain, 1)
		var pts := 400 + int(diff * 120.0)
		add_score(pts)
		last_result = "Stop " + str(stop_num) + ": " + _fmt(pit_time) + " vs rival " + _fmt(rival_time) + " — gained " + str(gain) + " place(s)! P" + str(race_pos)
	else:
		race_pos = mini(race_pos + 1, 12)
		add_score(120)
		last_result = "Stop " + str(stop_num) + ": " + _fmt(pit_time) + " vs rival " + _fmt(rival_time) + " — lost a place. P" + str(race_pos)
	floater(Vector2(car_cx(), car_cy() - 260.0 * S), last_result, col("accent2"))

func _fmt(t: float) -> String:
	return str(int(t)) + "." + str(int(fmod(t, 1.0) * 10.0)) + "s"

func game_button(id: String) -> bool:
	match id:
		"release":
			_release_car()
			return true
		"tire_slick":
			_choose_tire("dry")
			return true
		"tire_wet":
			_choose_tire("rain")
			return true
		"wing_minus":
			_adjust_wing(-1)
			return true
		"wing_plus":
			_adjust_wing(1)
			return true
		"fuel":
			# Hold handled in press/release; a plain tap nudges fuel.
			if current_task() == "fuel" and not fuel_done:
				fuel_level = minf(fuel_level + 0.05, 1.15)
				_check_fuel_over()
			return true
	return false

func _choose_tire(kind: String) -> void:
	if current_task() != "tirechoice":
		return
	if kind == weather:
		tire_choice_done = true
		add_score(150)
		floater(Vector2(car_cx(), car_cy() - 250.0 * S), "Right tires for the weather!", Color("#2ee66b"))
		_next_task()
	else:
		_penalty(1.2, "Wrong tires!")

func _adjust_wing(d: int) -> void:
	if current_task() != "wing":
		return
	wing_angle = clampi(wing_angle + d, -8, 8)
	play_sfx("click", 1.2)
	if wing_angle == wing_target:
		wing_done = true
		add_score(180)
		floater(Vector2(car_cx() + 300.0 * S, car_cy() - 170.0 * S), "Wing set! ✓", Color("#2ee66b"))
		_next_task()

func _check_fuel_over() -> void:
	if fuel_level > fuel_target_hi + 0.10 and not fuel_done:
		fuel_done = true
		fuel_holding = false
		_penalty(1.5, "Overfilled!")
		_next_task()

func _fuel_release() -> void:
	if current_task() != "fuel" or fuel_done:
		return
	if fuel_level >= fuel_target_lo and fuel_level <= fuel_target_hi:
		fuel_done = true
		var perfect := absf(fuel_level - (fuel_target_lo + fuel_target_hi) / 2.0) < 0.045
		add_score(300 if perfect else 200)
		floater(Vector2(car_cx(), car_cy() - 250.0 * S), "PERFECT FUEL! +300" if perfect else "Fuel in the zone ✓", Color("#2ee66b"))
		play_sfx("coin", 1.15)
		_next_task()
	elif fuel_level > fuel_target_hi:
		_check_fuel_over()
	else:
		floater(Vector2(car_cx(), car_cy() - 250.0 * S), "More fuel needed…", col("accent2"))
		play_sfx("click", 0.8)

func game_press(pos: Vector2) -> void:
	if phase != "tasks":
		return
	# Fuel hold zone (right panel).
	if current_task() == "fuel" and pos.x > W - 300.0 * S:
		fuel_holding = true
		return
	for i in 4:
		if pos.distance_to(wheel_pos(i)) < 78.0 * S:
			_tap_wheel(i)
			return

func game_drag(_pos: Vector2, _rel: Vector2) -> void:
	pass

func game_release(_pos: Vector2) -> void:
	if fuel_holding:
		fuel_holding = false
		_fuel_release()

func game_key(k: int, pressed: bool) -> void:
	if phase != "tasks":
		return
	if pressed and k in [KEY_1, KEY_2, KEY_3, KEY_4]:
		_tap_wheel(k - KEY_1)
	elif k in [KEY_SPACE, KEY_F]:
		if pressed and current_task() == "fuel":
			fuel_holding = true
		elif not pressed and fuel_holding:
			fuel_holding = false
			_fuel_release()
		elif pressed and current_task() == "release":
			_release_car()
	elif pressed and k in [KEY_LEFT, KEY_A]:
		_adjust_wing(-1)
	elif pressed and k in [KEY_RIGHT, KEY_D]:
		_adjust_wing(1)
	elif pressed and k == KEY_Q:
		_choose_tire("dry")
	elif pressed and k == KEY_E:
		_choose_tire("rain")

func game_update(delta: float) -> void:
	safe_t = maxf(0.0, safe_t - delta)
	gun_flash = maxf(0.0, gun_flash - delta)
	crew_bob += delta
	phase_t += delta
	match phase:
		"arrive":
			car_x = lerpf(car_x, car_cx(), 1.0 - exp(-2.6 * delta))
			if absf(car_x - car_cx()) < 6.0 * S:
				car_x = car_cx()
				phase = "tasks"
				phase_t = 0.0
				play_sfx("hit", 1.3)
				burst(Vector2(car_x, car_cy() + 130.0 * S), Color(1, 1, 1, 0.7), 14, 170.0)
				set_hint("GO GO GO — work the highlighted task!")
		"tasks":
			pit_time += delta
			if fuel_holding and current_task() == "fuel" and not fuel_done:
				fuel_level += delta * 0.34
				if rng.randf() < 0.4:
					burst(Vector2(car_x - 60.0 * S, car_cy() - 90.0 * S), col("accent2"), 2, 110.0)
				_check_fuel_over()
		"depart":
			car_x += 1500.0 * S * delta
			if phase_t > 0.85:
				if stop_num >= stops_total:
					if safe_t <= 0.0:
						if race_pos <= 5:
							add_score((6 - race_pos) * 250)
							finish_game(true, "You finished P" + str(race_pos) + "! The pit crew made the difference.", "Podium Push!")
						else:
							finish_game(false, "You finished P" + str(race_pos) + ". Faster stops gain places — watch the rival clock!")
				else:
					stop_num += 1
					_setup_stop()
					phase = "arrive"
					phase_t = 0.0
					car_x = -420.0 * S

func setup_demo() -> void:
	score = 860
	stop_num = 2
	race_pos = 6
	phase = "tasks"
	car_x = car_cx()
	weather = "dry"
	tasks = ["wheels", "fuel", "wing", "release"]
	task_idx = 0
	wheel_order = [2, 0, 3, 1]
	wheel_idx = 2
	wheels_done = [true, false, true, false]
	fuel_level = 0.34
	fuel_target_lo = 0.62
	fuel_target_hi = 0.84
	wing_angle = 1
	wing_target = 4
	pit_time = 3.4
	rival_time = 8.6
	safe_t = 9.0
	last_result = "Stop 1: 7.2s vs rival 9.1s — gained 1 place! P6"

func _task_banner() -> String:
	if phase == "arrive":
		return "CAR INCOMING…"
	if phase == "depart":
		return last_result
	match current_task():
		"tirechoice":
			return "RAIN! Choose WET tires"
		"wheels":
			return "Swap " + WHEEL_NAMES[int(wheel_order[wheel_idx])] + "  (" + str(wheel_idx + 1) + "/4)"
		"fuel":
			return "HOLD fuel — release in the green!"
		"wing":
			return "Wing: set " + str(wing_target) + "°  (now " + str(wing_angle) + "°)"
		"release":
			return "Tap the lollipop — RELEASE!"
	return ""

func game_draw() -> void:
	# Pit lane: asphalt, painted box, pit wall + garage.
	draw_rect(Rect2(0, H * 0.30, W, H * 0.70), Color("#2b2f36"))
	for i in 12:
		rr(Rect2(Vector2(float(i) * W / 12.0, H * 0.30), Vector2(W / 24.0, 16.0 * S)), Color.WHITE if i % 2 == 0 else col("accent"), 3.0 * S)
	draw_rect(Rect2(0, 0, W, H * 0.30), Color("#1a2c47"))
	for i in 5:
		var gx := W * (0.06 + float(i) * 0.19)
		rr(Rect2(Vector2(gx, H * 0.10), Vector2(W * 0.15, H * 0.20)), Color("#0f1e33"), 8.0 * S, Color(1, 1, 1, 0.18), 2)
		for j in 4:
			draw_line(Vector2(gx + 8.0 * S, H * 0.10 + float(j + 1) * H * 0.04), Vector2(gx + W * 0.15 - 8.0 * S, H * 0.10 + float(j + 1) * H * 0.04), Color(1, 1, 1, 0.14), 4.0 * S)
	if weather == "rain":
		for i in 60:
			var rx := fmod(float(i) * 137.0 + time * 620.0, W)
			var ry := fmod(float(i) * 211.0 + time * 900.0, H)
			draw_line(Vector2(rx, ry), Vector2(rx - 7.0 * S, ry + 26.0 * S), Color(0.65, 0.85, 1.0, 0.55), 3.0 * S)
		chip(Rect2(margin(), top_y() + 70.0 * S, 210.0 * S, 50.0 * S), "☂ RAIN", 28.0)
	# Painted pit box.
	var box := Rect2(car_cx() - 400.0 * S, car_cy() - 215.0 * S, 800.0 * S, 430.0 * S)
	draw_rect(box, Color(1, 1, 1, 0.05))
	draw_rect(box, col("accent2"), false, 6.0 * S)
	for i in 10:
		rr(Rect2(Vector2(box.position.x + float(i) * 80.0 * S, box.end.y - 14.0 * S), Vector2(40, 14) * S), Color.WHITE if i % 2 == 0 else col("accent"), 2.0 * S)
	# Spare tire stacks + fuel rig.
	for sx in [0.07, 0.80]:
		var base := Vector2(W * sx, car_cy() + 190.0 * S)
		for i in 3:
			draw_circle(base + Vector2(0, -float(i) * 34.0 * S), 40.0 * S, Color("#14181d"))
			draw_arc(base + Vector2(0, -float(i) * 34.0 * S), 26.0 * S, 0, TAU, 28, col("accent"), 7.0 * S)
			draw_circle(base + Vector2(0, -float(i) * 34.0 * S), 13.0 * S, Color("#454b54"))
	var rig := Vector2(W * 0.86, car_cy() - 190.0 * S)
	rr(Rect2(rig - Vector2(52, 78) * S, Vector2(104, 156) * S), Color("#37474f"), 14.0 * S, Color(1, 1, 1, 0.25), 2)
	rr(Rect2(rig - Vector2(52, 78) * S, Vector2(104, 40) * S), col("accent"), 12.0 * S)
	text_center("FUEL", rig + Vector2(0, -58.0 * S), 28.0 * S, Color.WHITE, 104.0 * S)
	if phase == "tasks" and current_task() == "fuel":
		var hose := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			var p := rig.lerp(Vector2(car_x - 60.0 * S, car_cy() - 90.0 * S), t)
			p.y += sin(t * PI) * 60.0 * S
			hose.append(p)
		draw_polyline(hose, Color("#14181d"), 13.0 * S)
		draw_polyline(hose, col("accent2"), 5.0 * S)
	# Crew around the box.
	var crew_cols := [col("accent"), Color("#ffb703"), Color("#2a9d8f"), Color("#4cc9f0")]
	for i in 4:
		var wp := wheel_pos(i)
		var outward := Vector2(signf(wp.x - car_x), signf(wp.y - car_cy()))
		_draw_crew(wp + outward * Vector2(78.0 * S, 66.0 * S), crew_cols[i], float(i) * 1.7, phase == "tasks" and current_task() == "wheels")
	_draw_crew(Vector2(car_x - 60.0 * S, car_cy() - 205.0 * S), Color("#9b5de5"), 2.2, false)
	# Car + wheels.
	_draw_car(Vector2(car_x, car_cy()), 330.0 * S)
	for i in 4:
		var active := phase == "tasks" and current_task() == "wheels" and i == int(wheel_order[wheel_idx])
		_draw_wheel(wheel_pos(i), bool(wheels_done[i]), active)
	if gun_flash > 0.0:
		for i in 6:
			var a := float(i) * TAU / 6.0 + time * 8.0
			draw_line(gun_pos, gun_pos + Vector2(cos(a), sin(a)) * 74.0 * S, Color(col("accent2"), gun_flash * 2.2), 6.0 * S)
	# Lollipop man at the nose.
	var lol := Vector2(car_x + 430.0 * S, car_cy())
	_draw_crew(lol + Vector2(0, 90.0 * S), Color.WHITE, 4.0, false)
	draw_line(lol + Vector2(0, 30.0 * S), lol + Vector2(0, -120.0 * S), Color("#cfd8dc"), 8.0 * S)
	var lol_col := Color("#2ee66b") if (phase == "tasks" and current_task() == "release") else col("accent")
	draw_circle(lol + Vector2(0, -152.0 * S), 46.0 * S, lol_col)
	draw_circle(lol + Vector2(0, -152.0 * S), 46.0 * S, Color(1, 1, 1, 0.12))
	text_center("GO!" if lol_col == Color("#2ee66b") else "STOP", lol + Vector2(0, -152.0 * S), 30.0 * S, Color.WHITE, 100.0 * S)
	# Task banner + clocks.
	hud("SCORE  " + str(score), "STOP " + str(stop_num) + "/" + str(stops_total) + "   P" + str(race_pos))
	chip(Rect2(W - margin() - 292.0 * S, top_y(), 216.0 * S, 54.0 * S), "RIVAL " + _fmt(rival_time), 26.0)
	var banner := Rect2(W / 2.0 - 330.0 * S, top_y() + 68.0 * S, 660.0 * S, 58.0 * S)
	rr(banner, Color(0, 0, 0, 0.55), 18.0 * S, Color(col("accent2"), 0.7), 2)
	text_center(_task_banner(), banner.get_center(), 31.0 * S, Color.WHITE, banner.size.x - 20.0 * S)
	if phase == "tasks":
		var tcol := Color("#2ee66b") if pit_time <= rival_time else Color("#ff4757")
		chip(Rect2(margin(), top_y() + 140.0 * S, 216.0 * S, 54.0 * S), "⏱ " + _fmt(pit_time), 30.0)
		draw_arc(Vector2(margin() + 108.0 * S, top_y() + 167.0 * S), 34.0 * S, -PI / 2.0, -PI / 2.0 + TAU * clampf(pit_time / rival_time, 0.0, 1.0), 32, tcol, 6.0 * S)
	# Task-specific controls.
	if phase == "tasks":
		match current_task():
			"tirechoice":
				add_button("tire_slick", Rect2(W / 2.0 - 330.0 * S, bottom_y() - 118.0 * S, 310.0 * S, 92.0 * S), "SLICK (dry)", col("accent"), Color.WHITE, 32.0)
				add_button("tire_wet", Rect2(W / 2.0 + 20.0 * S, bottom_y() - 118.0 * S, 310.0 * S, 92.0 * S), "WET (rain)", Color("#3d9be9"), Color.WHITE, 32.0)
			"fuel":
				_draw_fuel_gauge()
			"wing":
				add_button("wing_minus", Rect2(W - margin() - 300.0 * S, bottom_y() - 118.0 * S, 140.0 * S, 92.0 * S), "− 1°", Color("#37474f"), Color.WHITE, 38.0)
				add_button("wing_plus", Rect2(W - margin() - 144.0 * S, bottom_y() - 118.0 * S, 144.0 * S, 92.0 * S), "+ 1°", col("accent"), Color.WHITE, 38.0)
				chip(Rect2(W - margin() - 300.0 * S, bottom_y() - 196.0 * S, 300.0 * S, 58.0 * S), "WING " + str(wing_angle) + "° → " + str(wing_target) + "°", 30.0)
			"release":
				add_button("release", Rect2(W - margin() - 300.0 * S, bottom_y() - 128.0 * S, 300.0 * S, 102.0 * S), "RELEASE! ▶", Color("#2ee66b"), Color.WHITE, 38.0)
	if phase == "depart" and last_result != "":
		chip(Rect2(W / 2.0 - 380.0 * S, bottom_y() - 96.0 * S, 760.0 * S, 60.0 * S), last_result, 27.0)

func _draw_fuel_gauge() -> void:
	var rect := Rect2(W - margin() - 190.0 * S, H * 0.30, 120.0 * S, H * 0.44)
	rr(rect, Color(0, 0, 0, 0.55), 20.0 * S, Color(1, 1, 1, 0.35), 2)
	var inner := Rect2(rect.position + Vector2(14, 14) * S, rect.size - Vector2(28, 28) * S)
	# Target zone.
	var zone_y := inner.end.y - fuel_target_hi * inner.size.y
	var zone_h := (fuel_target_hi - fuel_target_lo) * inner.size.y
	rr(Rect2(Vector2(inner.position.x, zone_y), Vector2(inner.size.x, zone_h)), Color(0.18, 0.9, 0.4, 0.65), 10.0 * S)
	# Fuel fill.
	var fill_h := clampf(fuel_level, 0.0, 1.0) * inner.size.y
	var fcol := Color("#2ee66b") if fuel_level >= fuel_target_lo and fuel_level <= fuel_target_hi else col("accent2")
	if fuel_level > fuel_target_hi:
		fcol = Color("#ff4757")
	rr(Rect2(Vector2(inner.position.x, inner.end.y - fill_h), Vector2(inner.size.x, fill_h)), fcol, 10.0 * S)
	text_center("FUEL", Vector2(rect.get_center().x, rect.position.y - 30.0 * S), 30.0 * S, Color.WHITE, 180.0 * S)
	text_center(str(int(fuel_level * 100.0)) + "%", Vector2(rect.get_center().x, rect.end.y + 34.0 * S), 30.0 * S, Color.WHITE, 180.0 * S)
	var btn_col := Color("#2ee66b") if fuel_holding else col("accent")
	rr(Rect2(W - margin() - 230.0 * S, bottom_y() - 118.0 * S, 230.0 * S, 92.0 * S), btn_col, 20.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("HOLD FUEL", Vector2(W - margin() - 115.0 * S, bottom_y() - 72.0 * S), 32.0 * S, Color.WHITE, 230.0 * S)
