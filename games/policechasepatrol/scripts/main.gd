extends "res://scripts/framework.gd"
# Police Chase Patrol — stay on the speeder's tail, fill the bust meter, dodge civilians.

var cop_x: float = 0.0
var target_x: float = 0.0
var cop_speed: float = 0.0
var dragging: bool = false
var steer_key: float = 0.0
var throttle_touch: float = 0.0
var throttle_key: float = 0.0
var siren: bool = true
var speeder_x: float = 0.0
var speeder_y: float = 0.0
var speeder_speed: float = 0.0
var speeder_target_x: float = 0.0
var weave_timer: float = 0.0
var burst_timer: float = 0.0
var bust: float = 0.0
var damage: float = 0.0
var civilians: Array = [] # {x, y, speed, color, passed}
var hazards: Array = [] # {x, y, kind} kind 0 spikes, 1 roadblock
var spawn_timer: float = 0.0
var hazard_timer: float = 0.0
var road_offset: float = 0.0
var hit_cd: float = 0.0
var bump_cd: float = 0.0
var elapsed: float = 0.0
var bumps: int = 0

const CIV_COLORS := [Color("#2a9d8f"), Color("#f4f1de"), Color("#ff8a3d"), Color("#9b5de5"), Color("#4361ee")]

func config() -> Dictionary:
	return {
		"title": "Police Chase Patrol",
		"tagline": "Stay on his tail. Fill the bust meter!",
		"howto": "Drag to steer. Hold GAS to close the gap, BRAKE to back off.\n\nStay close behind the red speeder to fill the BUST meter, and tap him gently to slow him down — a hard ram damages your car. Hitting civilian cars knocks the meter back, and spike strips shred your tyres. Bust him before he escapes off the top!",
		"seed": 6505, "sfx_base": 460.0,
		"music_notes": [293.7, 293.7, 349.2, 440.0, 349.2, 293.7],
		"palette": {"bg_top": Color("#101c3a"), "bg_bottom": Color("#274b8f"), "accent": Color("#2e7bff"), "accent2": Color("#ff4757"), "panel": Color("#16294d")},
	}

func road() -> Rect2:
	var w := minf(W * 0.78, 560.0 * S)
	return Rect2(W / 2.0 - w / 2.0, 0, w, H)

func cop_y() -> float:
	return bottom_y() - 300.0 * S

func lane_x(i: int) -> float:
	var r := road()
	return r.position.x + r.size.x * (float(i) + 0.5) / 3.0

func game_start() -> void:
	cop_x = lane_x(1)
	target_x = cop_x
	cop_speed = 540.0 * S
	dragging = false
	steer_key = 0.0
	throttle_touch = 0.0
	throttle_key = 0.0
	siren = true
	speeder_x = lane_x(1)
	speeder_target_x = speeder_x
	speeder_y = cop_y() - 330.0 * S
	speeder_speed = (500.0 + level * 22.0) * S
	weave_timer = 1.2
	burst_timer = 4.0
	bust = 0.0
	damage = 0.0
	civilians.clear()
	hazards.clear()
	spawn_timer = 1.4
	hazard_timer = 5.0
	road_offset = 0.0
	hit_cd = 0.0
	bump_cd = 0.0
	elapsed = 0.0
	bumps = 0
	set_hint("Drag to steer — stay close to fill the BUST meter!")

func _pedal_rects() -> Dictionary:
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
	floater(Vector2(cop_x, cop_y() - 120.0 * S), "LIGHTS " + ("ON" if siren else "OFF"), col("accent"))

func game_button(id: String) -> bool:
	if id == "siren":
		_toggle_siren()
		return true
	return false

func _penalty(at: Vector2, label: String, bust_loss: float, dmg: float) -> void:
	if hit_cd > 0.0:
		return
	hit_cd = 0.9
	bust = maxf(0.0, bust - bust_loss)
	damage += dmg
	cop_speed *= 0.5
	add_shake(11.0)
	play_sfx("explode", 1.15)
	burst(at, Color("#ffb703"), 18, 300.0)
	floater(at + Vector2(0, -72.0 * S), label, Color("#ff6b6b"))

func game_update(delta: float) -> void:
	elapsed += delta
	hit_cd = maxf(0.0, hit_cd - delta)
	bump_cd = maxf(0.0, bump_cd - delta)
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	var tyre_factor := clampf(1.0 - damage / 260.0, 0.55, 1.0)
	var cruise := (560.0 + level * 18.0) * S * tyre_factor
	var target_speed := cruise
	if throttle > 0.0:
		target_speed = cruise * 1.34
	elif throttle < 0.0:
		target_speed = cruise * 0.45
	cop_speed = lerpf(cop_speed, target_speed, 1.0 - exp(-1.6 * delta))
	var r := road()
	if steer_key != 0.0:
		target_x = cop_x + steer_key * 440.0 * S
	target_x = clampf(target_x, r.position.x + 46.0 * S, r.end.x - 46.0 * S)
	cop_x = lerpf(cop_x, target_x, 1.0 - exp(-9.0 * delta))
	road_offset = fmod(road_offset + cop_speed * delta, 130.0 * S)
	# Speeder: weaves between lanes, bursts away when the meter climbs.
	weave_timer -= delta
	if weave_timer <= 0.0:
		weave_timer = rng.randf_range(0.9, 1.7) * clampf(1.0 - level * 0.06, 0.6, 1.0)
		speeder_target_x = lane_x(rng.randi_range(0, 2)) + rng.randf_range(-30.0, 30.0) * S
	speeder_x = lerpf(speeder_x, speeder_target_x, 1.0 - exp(-(1.7 + level * 0.16) * delta))
	burst_timer -= delta
	var speeder_cruise := (505.0 + level * 24.0 + bust * 0.55) * S
	if siren:
		speeder_cruise *= 1.03
	if burst_timer <= 0.0:
		burst_timer = rng.randf_range(3.5, 6.0)
		speeder_speed += 130.0 * S
		floater(Vector2(speeder_x, speeder_y - 110.0 * S), "HE'S FLOORING IT!", col("accent2"))
		play_sfx("shoot", 0.8)
	speeder_speed = lerpf(speeder_speed, speeder_cruise, 1.0 - exp(-0.9 * delta))
	speeder_y += (cop_speed - speeder_speed) * delta
	# Bust meter: proximity fills it, distance drains it.
	var gap := cop_y() - speeder_y
	var lateral := absf(speeder_x - cop_x)
	if gap > 0.0 and gap < 430.0 * S and lateral < 190.0 * S:
		var closeness := 1.0 - gap / (430.0 * S)
		var rate := (5.0 + closeness * 13.0) * (1.25 if siren else 0.8) * clampf(1.0 - level * 0.04, 0.7, 1.0)
		bust = minf(100.0, bust + rate * delta)
		if rng.randf() < delta * 3.0:
			add_score(2)
	else:
		bust = maxf(0.0, bust - 3.2 * delta)
	if bust >= 100.0:
		var bonus := maxi(0, int(120.0 - elapsed)) * 5 + maxi(0, 100 - int(damage)) * 3
		add_score(600 + bonus)
		burst(Vector2(speeder_x, speeder_y), col("accent"), 30, 340.0)
		finish_game(true, "Speeder pulled over in " + str(int(elapsed)) + "s after " + str(bumps) + " nudges. Bonus +" + str(bonus) + ".", "Busted!")
		return
	if speeder_y < top_y() + 40.0 * S:
		finish_game(false, "He slipped away into traffic with the bust meter at " + str(int(bust)) + "%. Stay closer next time!", "He Escaped")
		return
	if damage >= 100.0:
		finish_game(false, "Your patrol car is wrecked (" + str(int(damage)) + "% damage). The speeder waves goodbye.")
		return
	# Gentle bump vs hard ram.
	if bump_cd <= 0.0 and absf(speeder_y - cop_y()) < 150.0 * S and lateral < 82.0 * S:
		bump_cd = 1.1
		var closing := cop_speed - speeder_speed
		if closing > 240.0 * S:
			_penalty(Vector2(speeder_x, speeder_y), "HARD RAM! Bust -12", 12.0, 14.0)
		else:
			bumps += 1
			speeder_speed = maxf(speeder_speed - 190.0 * S, 300.0 * S)
			bust = minf(100.0, bust + 9.0)
			add_score(60)
			play_sfx("hit", 1.25)
			add_shake(6.0)
			burst(Vector2(speeder_x, speeder_y + 80.0 * S), Color("#ffd60a"), 14, 230.0)
			floater(Vector2(speeder_x, speeder_y - 104.0 * S), "NUDGE! Bust +9", col("accent"))
		speeder_y = cop_y() - 168.0 * S
		cop_speed *= 0.82
	# Civilians and hazards scroll relative to the patrol car.
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = rng.randf_range(1.0, 1.8) * clampf(1.0 - level * 0.05, 0.62, 1.0)
		var lane := rng.randi_range(0, 2)
		civilians.append({"x": lane_x(lane), "y": -180.0 * S, "speed": rng.randf_range(300.0, 420.0) * S,
			"color": CIV_COLORS[rng.randi_range(0, CIV_COLORS.size() - 1)], "passed": false})
	hazard_timer -= delta
	if hazard_timer <= 0.0:
		hazard_timer = rng.randf_range(4.2, 6.5) * clampf(1.0 - level * 0.05, 0.65, 1.0)
		var kind := rng.randi_range(0, 1)
		var lane := rng.randi_range(0, 2)
		hazards.append({"x": lane_x(lane), "y": -120.0 * S, "kind": kind, "hit": false})
		if kind == 0:
			floater(Vector2(lane_x(lane), top_y() + 190.0 * S), "SPIKE STRIP AHEAD!", col("accent2"))
	for car in civilians:
		car["y"] = float(car["y"]) + (cop_speed - float(car["speed"])) * delta
		if not car["passed"] and float(car["y"]) > cop_y() + 110.0 * S:
			car["passed"] = true
			add_score(10)
		if hit_cd <= 0.0 and absf(float(car["y"]) - cop_y()) < 128.0 * S and absf(float(car["x"]) - cop_x) < 78.0 * S:
			_penalty(Vector2(float(car["x"]), float(car["y"])), "CIVILIAN HIT! Bust -18", 18.0, 10.0)
			car["y"] = float(car["y"]) - 220.0 * S
	civilians = civilians.filter(func(car): return float(car["y"]) < H + 220.0 * S)
	for hz in hazards:
		hz["y"] = float(hz["y"]) + cop_speed * delta
		var hw := 92.0 * S if int(hz["kind"]) == 0 else 104.0 * S
		if not hz["hit"] and absf(float(hz["y"]) - cop_y()) < 76.0 * S and absf(float(hz["x"]) - cop_x) < hw:
			hz["hit"] = true
			if int(hz["kind"]) == 0:
				_penalty(Vector2(float(hz["x"]), float(hz["y"])), "SPIKES! Tyres shredded", 8.0, 18.0)
			else:
				_penalty(Vector2(float(hz["x"]), float(hz["y"])), "ROADBLOCK! Bust -14", 14.0, 15.0)
	hazards = hazards.filter(func(hz): return float(hz["y"]) < H + 160.0 * S)

func setup_demo() -> void:
	score = 520
	bust = 42.0
	damage = 16.0
	bumps = 2
	elapsed = 44.0
	cop_speed = 640.0 * S
	speeder_speed = 610.0 * S
	cop_x = lane_x(1)
	target_x = cop_x
	speeder_x = lane_x(1) + 56.0 * S
	speeder_target_x = lane_x(2)
	speeder_y = cop_y() - 360.0 * S
	civilians = [
		{"x": lane_x(0), "y": H * 0.60, "speed": 360.0 * S, "color": CIV_COLORS[0], "passed": false},
		{"x": lane_x(2), "y": H * 0.08, "speed": 390.0 * S, "color": CIV_COLORS[2], "passed": false},
	]
	hazards = [{"x": lane_x(0), "y": H * 0.16, "kind": 0, "hit": false}]

func _draw_vehicle(c: Vector2, w: float, color: Color, kind: int) -> void:
	# kind: 0 civilian, 1 police, 2 speeder
	var h := w * 1.9
	rr(Rect2(c + Vector2(-w / 2.0 + 5.0 * S, -h / 2.0 + 10.0 * S), Vector2(w, h)), Color(0, 0, 0, 0.35), w * 0.27)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			rr(Rect2(c + Vector2(sx * w * 0.5 - w * 0.09, sy * h * 0.34 - h * 0.11), Vector2(w * 0.18, h * 0.22)), Color("#14181d"), w * 0.07)
	rr(Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h)), color, w * 0.26, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(c + Vector2(-w * 0.34, -h * 0.17), Vector2(w * 0.68, h * 0.4)), Color("#16324a"), w * 0.16)
	rr(Rect2(c + Vector2(-w * 0.34, -h * 0.17), Vector2(w * 0.68, h * 0.14)), Color("#7fd4f7"), w * 0.1)
	if kind == 1:
		rr(Rect2(c + Vector2(-w * 0.5, -h * 0.02), Vector2(w, h * 0.3)), Color("#16294d"), w * 0.08)
		text_center("POLICE", c + Vector2(0, h * 0.13), w * 0.3, Color.WHITE, w * 1.1)
		var flash := fmod(time * 2.8, 1.0) < 0.5
		if siren:
			draw_circle(c + Vector2(-w * 0.3, -h * 0.24), w * 0.36, Color(1, 0.2, 0.25, 0.3 if flash else 0.06))
			draw_circle(c + Vector2(w * 0.3, -h * 0.24), w * 0.36, Color(0.2, 0.45, 1, 0.06 if flash else 0.3))
		rr(Rect2(c + Vector2(-w * 0.42, -h * 0.27), Vector2(w * 0.4, h * 0.075)), Color("#ff2e4d") if flash or not siren else Color("#7a1622"), w * 0.04)
		rr(Rect2(c + Vector2(w * 0.02, -h * 0.27), Vector2(w * 0.4, h * 0.075)), Color("#2e7bff") if not flash or not siren else Color("#163a7a"), w * 0.04)
	elif kind == 2:
		rr(Rect2(c + Vector2(-w * 0.13, -h / 2.0), Vector2(w * 0.26, h)), Color("#14181d"), w * 0.08)
		rr(Rect2(c + Vector2(-w * 0.54, h * 0.38), Vector2(w * 1.08, h * 0.1)), Color("#14181d"), w * 0.05)
		var fl := (24.0 + 12.0 * sin(time * 32.0)) * S
		for sx in [-0.22, 0.22]:
			var fp := c + Vector2(sx * w, h * 0.52)
			draw_colored_polygon(PackedVector2Array([fp + Vector2(-8, 0) * S, fp + Vector2(8, 0) * S, fp + Vector2(0, fl)]), Color(1, 0.55, 0.15, 0.85))
	draw_circle(c + Vector2(-w * 0.3, -h * 0.46), w * 0.09, Color("#fff7ae"))
	draw_circle(c + Vector2(w * 0.3, -h * 0.46), w * 0.09, Color("#fff7ae"))
	draw_circle(c + Vector2(-w * 0.3, h * 0.46), w * 0.08, Color("#ff3b30"))
	draw_circle(c + Vector2(w * 0.3, h * 0.46), w * 0.08, Color("#ff3b30"))

func draw_emblem(c: Vector2, r: float) -> void:
	var save_s := S
	S = r / 96.0
	_draw_vehicle(c, r * 0.94, Color.WHITE, 1)
	S = save_s

func game_draw() -> void:
	var r := road()
	# Night-city sides with lit windows and streetlights.
	draw_rect(Rect2(0, 0, r.position.x, H), Color("#1c2a44"))
	draw_rect(Rect2(r.end.x, 0, W - r.end.x, H), Color("#1c2a44"))
	for i in 7:
		var y := fmod(i * 230.0 * S + road_offset * 2.2, H + 230.0 * S) - 115.0 * S
		rr(Rect2(8.0 * S, y, r.position.x - 24.0 * S, 150.0 * S), Color("#2c3e5e"), 10.0 * S)
		rr(Rect2(r.end.x + 16.0 * S, y + 90.0 * S, W - r.end.x - 24.0 * S, 150.0 * S), Color("#33466a"), 10.0 * S)
		for wx in [0.3, 0.65]:
			for wy in [0.25, 0.55, 0.8]:
				rr(Rect2(8.0 * S + (r.position.x - 24.0 * S) * wx, y + 150.0 * S * wy, 16.0 * S, 12.0 * S), Color("#ffe9a3", 0.9), 3.0 * S)
				rr(Rect2(r.end.x + 16.0 * S + (W - r.end.x - 24.0 * S) * wx, y + 90.0 * S + 150.0 * S * wy, 16.0 * S, 12.0 * S), Color("#ffe9a3", 0.9), 3.0 * S)
		draw_circle(Vector2(r.position.x - 14.0 * S, y + 190.0 * S), 26.0 * S, Color(1, 0.85, 0.4, 0.16))
		draw_circle(Vector2(r.position.x - 14.0 * S, y + 190.0 * S), 7.0 * S, Color("#ffe9a3"))
		draw_circle(Vector2(r.end.x + 14.0 * S, y + 60.0 * S), 26.0 * S, Color(1, 0.85, 0.4, 0.16))
		draw_circle(Vector2(r.end.x + 14.0 * S, y + 60.0 * S), 7.0 * S, Color("#ffe9a3"))
	draw_rect(r, Color("#262c36"))
	draw_rect(Rect2(r.position.x, 0, 9.0 * S, H), Color("#ffd60a"))
	draw_rect(Rect2(r.end.x - 9.0 * S, 0, 9.0 * S, H), Color("#ffd60a"))
	for l in [1, 2]:
		var x := r.position.x + r.size.x * float(l) / 3.0
		var y := -130.0 * S + road_offset
		while y < H + 60.0 * S:
			rr(Rect2(x - 5.0 * S, y, 10.0 * S, 66.0 * S), Color(1, 1, 1, 0.65), 5.0 * S)
			y += 130.0 * S
	# Hazards: spike strips and striped roadblocks.
	for hz in hazards:
		var p := Vector2(float(hz["x"]), float(hz["y"]))
		if int(hz["kind"]) == 0:
			rr(Rect2(p - Vector2(92, 13) * S, Vector2(184, 26) * S), Color("#39424e"), 8.0 * S)
			for i in 9:
				var x := p.x - 80.0 * S + i * 20.0 * S
				draw_colored_polygon(PackedVector2Array([Vector2(x - 7.0 * S, p.y + 10.0 * S), Vector2(x + 7.0 * S, p.y + 10.0 * S), Vector2(x, p.y - 16.0 * S)]), Color("#cfd8dc"))
			text_center("⚠", p + Vector2(0, -34.0 * S), 30.0 * S, col("accent2"), 60.0 * S)
		else:
			var bar := Rect2(p - Vector2(104, 20) * S, Vector2(208, 40) * S)
			rr(bar, Color("#e8edf2"), 9.0 * S, Color(0, 0, 0, 0.3), 2)
			var x := bar.position.x + 10.0 * S
			while x < bar.end.x - 24.0 * S:
				draw_colored_polygon(PackedVector2Array([Vector2(x, bar.end.y - 4.0 * S), Vector2(x + 24.0 * S, bar.position.y + 4.0 * S),
					Vector2(x + 42.0 * S, bar.position.y + 4.0 * S), Vector2(x + 18.0 * S, bar.end.y - 4.0 * S)]), Color("#e63946"))
				x += 56.0 * S
			var blink := fmod(time * 2.0, 1.0) < 0.55
			draw_circle(p + Vector2(-70, -30) * S, 9.0 * S, Color("#ff2e4d") if blink else Color("#7a1622"))
			draw_circle(p + Vector2(70, -30) * S, 9.0 * S, Color("#7a1622") if blink else Color("#ff2e4d"))
	for car in civilians:
		_draw_vehicle(Vector2(float(car["x"]), float(car["y"])), 94.0 * S, Color(car["color"]), 0)
	# Speeder with a target reticle that tightens as the meter fills.
	_draw_vehicle(Vector2(speeder_x, speeder_y), 98.0 * S, Color("#e63946"), 2)
	var ret := lerpf(118.0, 76.0, bust / 100.0) * S
	draw_arc(Vector2(speeder_x, speeder_y), ret, time * 1.8, time * 1.8 + TAU * 0.75, 40, Color(col("accent2"), 0.85), 5.0 * S)
	text_center("SUSPECT", Vector2(speeder_x, speeder_y - 118.0 * S), 24.0 * S, Color.WHITE, 180.0 * S)
	_draw_vehicle(Vector2(cop_x, cop_y()), 102.0 * S, Color.WHITE, 1)
	# Bust meter + escape warning under the HUD.
	var bar := Rect2(margin(), top_y() + 66.0 * S, W - 2.0 * margin(), 40.0 * S)
	rr(bar, Color(0, 0, 0, 0.5), 20.0 * S, Color(1, 1, 1, 0.4), 1)
	if bust > 0.5:
		rr(Rect2(bar.position + Vector2(4, 4) * S, Vector2((bar.size.x - 8.0 * S) * bust / 100.0, bar.size.y - 8.0 * S)),
			Color("#2e7bff").lerp(Color("#ff2e4d"), bust / 100.0), 16.0 * S)
	text_center("🚔 BUST METER  " + str(int(bust)) + "%", bar.get_center(), 27.0 * S, Color.WHITE, bar.size.x)
	if speeder_y < top_y() + 260.0 * S:
		text_center("⚠ HE'S GETTING AWAY!", Vector2(W / 2.0, top_y() + 138.0 * S), 30.0 * S,
			Color("#ff6b6b", 0.65 + 0.35 * sin(time * 8.0)), W - 60.0 * S)
	var p := _pedal_rects()
	var throttle := clampf(throttle_touch + throttle_key, -1.0, 1.0)
	rr(Rect2(p["gas"]), Color("#2e9e4f", 0.9 if throttle > 0.0 else 0.55), 20.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▲", Rect2(p["gas"]).get_center() + Vector2(0, -22.0 * S), 34.0 * S, Color.WHITE, 96.0 * S)
	text_center("GAS", Rect2(p["gas"]).get_center() + Vector2(0, 22.0 * S), 30.0 * S, Color.WHITE, 96.0 * S)
	rr(Rect2(p["brake"]), Color("#c1121f", 0.9 if throttle < 0.0 else 0.55), 20.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▼", Rect2(p["brake"]).get_center() + Vector2(0, -22.0 * S), 34.0 * S, Color.WHITE, 96.0 * S)
	text_center("BRAKE", Rect2(p["brake"]).get_center() + Vector2(0, 22.0 * S), 28.0 * S, Color.WHITE, 96.0 * S)
	add_button("siren", Rect2(W / 2.0 - 105.0 * S, bottom_y() - 196.0 * S, 210.0 * S, 58.0 * S),
		"🚨 LIGHTS " + ("ON" if siren else "OFF"), col("accent") if siren else Color(0, 0, 0, 0.4), Color.WHITE, 27.0)
	hud("SCORE  " + str(score), str(int(cop_speed / S * 0.18)) + " km/h")
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), "🔧 " + str(int(damage)) + "%", 26.0)
