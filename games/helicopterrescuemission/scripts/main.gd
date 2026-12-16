extends "res://scripts/framework.gd"
# Helicopter Rescue Mission — thrust/tilt flight, winch pickups, pendulum carries.

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var tilt: float = 0.0
var facing: float = 1.0
var fuel: float = 100.0
var rescued: int = 0
var needed: int = 3
var carrying: bool = false
var winch: float = 0.0 # 0 retracted .. 1 fully lowered
var swing: float = 0.0
var swing_vel: float = 0.0
var wind: float = 0.0
var gust_t: float = 0.0
var rotor: float = 0.0
var survivors: Array = [] # {p:Vector2, taken:bool, boat:bool}
var buildings: Array = [] # {x,w,top,c}
var boats: Array = [] # {x,phase}
var held: Dictionary = {}
var keys_held: Dictionary = {}
var landed: bool = false
var splash_t: float = 0.0

const BLD_COLS := [Color("#5b7a99"), Color("#7a6a8f"), Color("#4f7d7a"), Color("#8f6a5b"), Color("#5f6f9e")]

func config() -> Dictionary:
	return {
		"title": "Helicopter Rescue Mission",
		"tagline": "Winch survivors to safety before the fuel runs dry!",
		"howto": "Hold THRUST to climb and tilt with the arrow pads (or WASD / arrow keys).\n\nHover over a survivor and hold WINCH to lower the hook and pick them up. They swing below you — fly gently to the hospital pad and lower them onto the red cross.\n\nWatch your fuel and the wind gusts. Hard landings and ditching in the sea end the mission!",
		"seed": 6601, "sfx_base": 240.0,
		"music_notes": [220.0, 261.6, 329.6, 392.0, 329.6, 261.6],
		"palette": {"bg_top": Color("#1b4f72"), "bg_bottom": Color("#7fc8e8"), "accent": Color("#ff7847"), "accent2": Color("#ffd60a"), "panel": Color("#173a52")},
	}

func water_y() -> float:
	return H * 0.88

func pad_rect() -> Rect2:
	return Rect2(W * 0.035, H * 0.60, W * 0.13, 14.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#bfe6f7"))
	_draw_heli(c + Vector2(-r * 0.08, -r * 0.28), r * 0.62, 0.12, 1.0)
	draw_line(c + Vector2(-r * 0.02, r * 0.02), c + Vector2(r * 0.22, r * 0.62), Color("#263238"), r * 0.045)
	_draw_person(c + Vector2(r * 0.24, r * 0.78), r * 0.30, Color("#ff4757"))
	rr(Rect2(c + Vector2(-r * 0.85, r * 0.86), Vector2(r * 1.7, r * 0.16)), Color.WHITE, r * 0.05)
	rr(Rect2(c + Vector2(-r * 0.09, r * 0.80), Vector2(r * 0.18, r * 0.28)), Color("#e63946"), r * 0.03)
	rr(Rect2(c + Vector2(-r * 0.17, r * 0.88), Vector2(r * 0.34, r * 0.12)), Color("#e63946"), r * 0.03)

func _draw_person(c: Vector2, s: float, shirt: Color) -> void:
	var wave := sin(time * 7.0 + c.x * 0.05) * 0.5
	draw_circle(c + Vector2(0, -s * 0.72), s * 0.30, Color("#f2c49b"))
	rr(Rect2(c + Vector2(-s * 0.30, -s * 0.45), Vector2(s * 0.60, s * 0.72)), shirt, s * 0.22)
	draw_line(c + Vector2(-s * 0.28, -s * 0.3), c + Vector2(-s * 0.72, -s * 0.85 + wave * s * 0.2), shirt, s * 0.20)
	draw_line(c + Vector2(s * 0.28, -s * 0.3), c + Vector2(s * 0.72, -s * 0.85 - wave * s * 0.2), shirt, s * 0.20)
	draw_line(c + Vector2(-s * 0.16, s * 0.26), c + Vector2(-s * 0.22, s * 0.85), Color("#263238"), s * 0.22)
	draw_line(c + Vector2(s * 0.16, s * 0.26), c + Vector2(s * 0.22, s * 0.85), Color("#263238"), s * 0.22)

func _draw_heli(c: Vector2, s: float, ang: float, face: float) -> void:
	draw_set_transform(c, ang, Vector2(face, 1.0))
	# tail + fin + tail rotor
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.5, -s * 0.1), Vector2(-s * 1.55, -s * 0.34), Vector2(-s * 1.55, -s * 0.05), Vector2(-s * 0.5, s * 0.22)]), Color("#e6512e"))
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 1.62, -s * 0.62), Vector2(-s * 1.38, -s * 0.62), Vector2(-s * 1.42, s * 0.05), Vector2(-s * 1.62, s * 0.05)]), Color("#c23c1d"))
	var tr := sin(rotor * 3.0) * s * 0.34
	draw_line(Vector2(-s * 1.52, -s * 0.28 - tr), Vector2(-s * 1.52, -s * 0.28 + tr), Color(1, 1, 1, 0.8), s * 0.07)
	# body
	rr(Rect2(Vector2(-s * 0.78, -s * 0.48), Vector2(s * 1.62, s * 0.92)), Color("#ff7847"), s * 0.42, Color(0, 0, 0, 0.3), 2)
	rr(Rect2(Vector2(-s * 0.78, s * 0.10), Vector2(s * 1.62, s * 0.20)), Color.WHITE, s * 0.09)
	# cockpit glass
	rr(Rect2(Vector2(s * 0.18, -s * 0.40), Vector2(s * 0.58, s * 0.56)), Color("#aee6ff"), s * 0.24)
	rr(Rect2(Vector2(-s * 0.42, -s * 0.34), Vector2(s * 0.42, s * 0.44)), Color("#7fd4f7"), s * 0.18)
	draw_circle(Vector2(s * 0.46, -s * 0.10), s * 0.13, Color("#f2c49b"))
	# rescue cross
	rr(Rect2(Vector2(-s * 0.30, s * 0.02), Vector2(s * 0.14, s * 0.36)), Color("#e63946"), s * 0.03)
	rr(Rect2(Vector2(-s * 0.41, s * 0.13), Vector2(s * 0.36, s * 0.14)), Color("#e63946"), s * 0.03)
	# skids
	for sx in [-0.45, 0.45]:
		draw_line(Vector2(s * sx, s * 0.42), Vector2(s * sx, s * 0.68), Color("#263238"), s * 0.09)
	draw_line(Vector2(-s * 0.72, s * 0.70), Vector2(s * 0.78, s * 0.70), Color("#263238"), s * 0.10)
	# main rotor
	draw_line(Vector2(0, -s * 0.48), Vector2(0, -s * 0.66), Color("#263238"), s * 0.12)
	var rw := s * 1.45 * (0.55 + 0.45 * absf(cos(rotor)))
	draw_line(Vector2(-rw, -s * 0.68), Vector2(rw, -s * 0.68), Color(0.1, 0.12, 0.16, 0.85), s * 0.07)
	draw_circle(Vector2(0, -s * 0.68), s * 0.10, Color("#263238"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	needed = mini(2 + level, 7)
	rescued = 0
	carrying = false
	winch = 0.0
	swing = 0.0
	swing_vel = 0.0
	fuel = 100.0
	pos = Vector2(W * 0.10, H * 0.42)
	vel = Vector2.ZERO
	tilt = 0.0
	facing = 1.0
	landed = false
	held.clear()
	keys_held.clear()
	gust_t = 2.0
	wind = 0.0
	buildings.clear()
	boats.clear()
	survivors.clear()
	# coastal skyline (hospital tower is separate, far left)
	var bx := W * 0.20
	var i := 0
	while bx < W * 0.72:
		var bw := rng.randf_range(0.07, 0.11) * W
		var top := H * rng.randf_range(0.52, 0.74)
		buildings.append({"x": bx, "w": bw, "top": top, "c": BLD_COLS[i % BLD_COLS.size()]})
		bx += bw + W * 0.018
		i += 1
	for b in range(3):
		boats.append({"x": W * (0.78 + 0.09 * b), "phase": rng.randf() * TAU})
	# place survivors: rooftops first, then boats
	var spots: Array = []
	for b in buildings:
		spots.append(Vector2(float(b["x"]) + float(b["w"]) * 0.5, float(b["top"])))
	for bt in boats:
		spots.append(Vector2(float(bt["x"]), water_y() - 26.0 * S))
	spots.shuffle()
	for n in needed:
		var p: Vector2 = spots[n % spots.size()]
		survivors.append({"p": p, "taken": false, "boat": p.y > H * 0.8})
	set_hint("Hold THRUST to climb — rescue " + str(needed) + " people!")

func _input_dir() -> float:
	var d := 0.0
	if held.get("left", false) or keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
		d -= 1.0
	if held.get("right", false) or keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
		d += 1.0
	return d

func _thrusting() -> bool:
	return held.get("thrust", false) or keys_held.get(KEY_UP, false) or keys_held.get(KEY_W, false)

func _winching() -> bool:
	return held.get("winch", false) or keys_held.get(KEY_SPACE, false) or keys_held.get(KEY_S, false) or keys_held.get(KEY_DOWN, false)

func hook_pos() -> Vector2:
	var length := lerpf(46.0, 215.0, winch) * S
	return pos + Vector2(sin(swing) * length, cos(swing) * length)

func _crash(msg: String) -> void:
	add_shake(16.0)
	play_sfx("explode")
	burst(pos, Color("#ffb703"), 34, 400.0)
	burst(pos, Color("#ff7847"), 22, 300.0)
	finish_game(false, msg + " Rescued " + str(rescued) + " of " + str(needed) + ".")

func game_update(delta: float) -> void:
	rotor += delta * 28.0
	# wind gusts strengthen with level
	gust_t -= delta
	if gust_t <= 0.0:
		gust_t = rng.randf_range(2.2, 4.5)
		wind = rng.randf_range(-1.0, 1.0) * (26.0 + level * 13.0) * S
		if absf(wind) > 55.0 * S:
			floater(Vector2(W * 0.5, top_y() + 96.0 * S), "WIND GUST " + ("→→" if wind > 0.0 else "←←"), col("accent2"))
	var dir := _input_dir()
	var target_tilt := dir * 0.42
	tilt = lerpf(tilt, target_tilt, 1.0 - exp(-6.0 * delta))
	if dir != 0.0:
		facing = dir
	var thrust := _thrusting() and fuel > 0.0
	var accel := Vector2(sin(tilt) * 620.0 * S + wind, 330.0 * S)
	if thrust:
		accel.y -= 640.0 * S
		fuel -= delta * (2.1 + level * 0.22)
	else:
		fuel -= delta * 0.85
	fuel = maxf(fuel, 0.0)
	# pendulum swing reacts to horizontal acceleration
	swing_vel += (-9.0 * sin(swing) - accel.x / (190.0 * S)) * delta
	swing_vel *= exp(-0.55 * delta)
	swing = clampf(swing + swing_vel * delta, -1.05, 1.05)
	vel += accel * delta
	vel.x *= exp(-0.65 * delta)
	vel.y *= exp(-0.35 * delta)
	vel = vel.limit_length(560.0 * S)
	pos += vel * delta
	landed = false
	# ceiling / walls
	pos.x = clampf(pos.x, 70.0 * S, W - 70.0 * S)
	if pos.y < top_y() + 118.0 * S:
		pos.y = top_y() + 118.0 * S
		vel.y = maxf(vel.y, 0.0)
	# surfaces: hospital pad, rooftops, water
	var skid := pos.y + 52.0 * S
	var surfaces: Array = [{"x0": pad_rect().position.x, "x1": pad_rect().end.x, "y": pad_rect().position.y, "pad": true}]
	for b in buildings:
		surfaces.append({"x0": float(b["x"]), "x1": float(b["x"]) + float(b["w"]), "y": float(b["top"]), "pad": false})
	for sf in surfaces:
		if pos.x > float(sf["x0"]) - 26.0 * S and pos.x < float(sf["x1"]) + 26.0 * S and skid >= float(sf["y"]) and pos.y < float(sf["y"]):
			if vel.y > 215.0 * S or absf(tilt) > 0.5:
				_crash_roof()
				return
			pos.y = float(sf["y"]) - 52.0 * S
			vel.y = minf(vel.y, 0.0)
			vel.x *= exp(-6.0 * delta)
			landed = true
			if bool(sf["pad"]):
				fuel = minf(100.0, fuel + delta * 14.0)
	if skid >= water_y() + 6.0 * S:
		play_sfx("splash")
		burst(pos + Vector2(0, 40.0 * S), Color("#bfe6f7"), 30, 320.0)
		_crash_water()
		return
	if fuel <= 0.0 and landed:
		finish_game(false, "Out of fuel on the pad with survivors still waiting!")
		return
	# winch
	var want := 1.0 if _winching() else 0.0
	winch = move_toward(winch, want, delta * 0.85)
	var hook := hook_pos()
	if not carrying and winch > 0.35:
		for sv in survivors:
			if not bool(sv["taken"]) and hook.distance_to(Vector2(sv["p"]) + Vector2(0, -26.0 * S)) < 52.0 * S:
				sv["taken"] = true
				carrying = true
				play_sfx("pop", 1.2)
				floater(hook, "GOT THEM!", col("accent2"))
				break
	if carrying:
		var pad := pad_rect()
		if hook.x > pad.position.x - 8.0 * S and hook.x < pad.end.x + 8.0 * S and hook.y > pad.position.y - 56.0 * S and hook.y < pad.position.y + 30.0 * S:
			carrying = false
			rescued += 1
			var pts := 200 + int(fuel)
			add_score(pts)
			play_sfx("coin")
			burst(Vector2(hook.x, pad.position.y - 30.0 * S), col("accent2"), 20, 260.0)
			floater(Vector2(hook.x, pad.position.y - 90.0 * S), "RESCUED +" + str(pts), col("accent2"))
			if rescued >= needed:
				add_score(int(fuel) * 3)
				finish_game(true, "All " + str(needed) + " survivors safe at the hospital!")
				return
			set_hint(str(needed - rescued) + " more to rescue!")
		elif hook.y > water_y() - 8.0 * S:
			play_sfx("splash")
			floater(hook, "CAREFUL — TOO LOW!", Color("#ff8a8a"))
			swing_vel += 0.8 * delta

func _crash_roof() -> void:
	_crash("Hard landing on a rooftop!")

func _crash_water() -> void:
	_crash("You ditched in the sea!")

func _zone_rects() -> Dictionary:
	var by := bottom_y() - 118.0 * S
	return {
		"left": Rect2(margin(), by, 96.0 * S, 104.0 * S),
		"right": Rect2(margin() + 106.0 * S, by, 96.0 * S, 104.0 * S),
		"winch": Rect2(W - margin() - 202.0 * S, by, 96.0 * S, 104.0 * S),
		"thrust": Rect2(W - margin() - 96.0 * S, by, 96.0 * S, 104.0 * S),
	}

func game_press(p: Vector2) -> void:
	for id in _zone_rects():
		if Rect2(_zone_rects()[id]).has_point(p):
			held[id] = true
			play_sfx("click", 1.3)

func game_drag(p: Vector2, _rel: Vector2) -> void:
	for id in _zone_rects():
		held[id] = Rect2(_zone_rects()[id]).has_point(p)

func game_release(_p: Vector2) -> void:
	held.clear()

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed

func setup_demo() -> void:
	score = 430
	rescued = 1
	fuel = 68.0
	pos = Vector2(W * 0.46, H * 0.30)
	vel = Vector2(60.0 * S, -130.0 * S)
	tilt = 0.22
	facing = 1.0
	carrying = true
	winch = 0.85
	swing = 0.38
	wind = 40.0 * S
	if survivors.size() > 0:
		survivors[0]["taken"] = true

func game_draw() -> void:
	# sun + clouds
	draw_circle(Vector2(W * 0.90, H * 0.16), 44.0 * S, Color("#fff3b0"))
	draw_circle(Vector2(W * 0.90, H * 0.16), 60.0 * S, Color(1, 0.95, 0.6, 0.25))
	for i in 5:
		var cx := fmod(i * W * 0.27 + time * (12.0 + wind * 0.12), W + 260.0 * S) - 130.0 * S
		var cy := H * (0.14 + 0.07 * float(i % 3))
		for o in [Vector2(-52, 8), Vector2(0, -12), Vector2(54, 8)]:
			draw_circle(Vector2(cx, cy) + o * S, 34.0 * S, Color(1, 1, 1, 0.85))
	# sea
	draw_rect(Rect2(0, water_y(), W, H - water_y()), Color("#146b9e"))
	for i in 26:
		var wx := fmod(i * 97.0 * S + time * 46.0 * S, W + 80.0 * S) - 40.0 * S
		var wy := water_y() + (14.0 + float(i % 3) * 20.0) * S
		draw_arc(Vector2(wx, wy), 22.0 * S, PI * 1.08, PI * 1.92, 14, Color(1, 1, 1, 0.55), 3.5 * S)
	# hospital tower + pad
	var pad := pad_rect()
	rr(Rect2(pad.position.x, pad.end.y, pad.size.x, water_y() - pad.end.y), Color("#e8eef2"), 6.0 * S)
	for r in 4:
		for cix in 3:
			rr(Rect2(pad.position + Vector2((14 + cix * 44) * S, (26 + r * 44) * S), Vector2(28, 24) * S), Color("#9fd4ef"), 4.0 * S)
	rr(pad, Color("#37474f"), 5.0 * S)
	rr(Rect2(pad.get_center() + Vector2(-7, -26) * S, Vector2(14, 40) * S), Color("#e63946"), 3.0 * S)
	rr(Rect2(pad.get_center() + Vector2(-20, -13) * S, Vector2(40, 14) * S), Color("#e63946"), 3.0 * S)
	draw_arc(pad.get_center() + Vector2(0, 2) * S, 40.0 * S, 0, TAU, 36, Color(1, 1, 1, 0.7), 4.0 * S)
	text_center("HOSPITAL", Vector2(pad.get_center().x, pad.position.y - 58.0 * S), 25.0 * S, Color.WHITE, 220.0 * S)
	# buildings
	for b in buildings:
		var bx: float = b["x"]
		var bw: float = b["w"]
		var top: float = b["top"]
		rr(Rect2(bx, top, bw, water_y() - top), Color(b["c"]), 5.0 * S)
		rr(Rect2(bx - 4.0 * S, top - 8.0 * S, bw + 8.0 * S, 12.0 * S), Color(b["c"]).darkened(0.25), 4.0 * S)
		var rows := int((water_y() - top) / (42.0 * S))
		for r in rows:
			for cix in 3:
				var lit := (r * 3 + cix + int(bx)) % 4 != 0
				rr(Rect2(bx + (12 + cix * 34) * S, top + (20 + r * 42) * S, 20.0 * S, 24.0 * S), Color("#ffe9a3") if lit else Color("#39566e"), 3.0 * S)
	# boats
	for bt in boats:
		var bob := sin(time * 1.8 + float(bt["phase"])) * 5.0 * S
		var bp := Vector2(float(bt["x"]), water_y() + bob)
		draw_colored_polygon(PackedVector2Array([bp + Vector2(-58, -18) * S, bp + Vector2(58, -18) * S, bp + Vector2(38, 14) * S, bp + Vector2(-38, 14) * S]), Color("#e63946"))
		rr(Rect2(bp + Vector2(-24, -46) * S, Vector2(48, 28) * S), Color.WHITE, 5.0 * S)
		rr(Rect2(bp + Vector2(-16, -40) * S, Vector2(32, 14) * S), Color("#7fd4f7"), 3.0 * S)
	# survivors waiting
	for sv in survivors:
		if not bool(sv["taken"]):
			var sp: Vector2 = sv["p"]
			if bool(sv["boat"]):
				sp.y = water_y() - 26.0 * S + sin(time * 1.8) * 5.0 * S
			draw_circle(sp + Vector2(0, -34) * S, 30.0 * S, Color(1, 0.85, 0.2, 0.25 + 0.12 * sin(time * 5.0)))
			_draw_person(sp + Vector2(0, -30) * S, 34.0 * S, Color("#ffd60a"))
			text_center("HELP!", sp + Vector2(0, -92) * S, 24.0 * S, Color.WHITE, 140.0 * S)
	# winch + carried survivor
	var hook := hook_pos()
	if winch > 0.03 or carrying:
		draw_line(pos + Vector2(0, 34) * S, hook, Color("#263238"), 3.5 * S)
		draw_arc(hook, 11.0 * S, PI * 0.15, PI * 1.35, 14, Color("#263238"), 5.0 * S)
		if carrying:
			_draw_person(hook + Vector2(0, 34) * S, 36.0 * S, Color("#ff4757"))
	# rotor wash
	if not landed and pos.y > H * 0.5:
		for i in 6:
			var a := time * 6.0 + i * TAU / 6.0
			draw_circle(pos + Vector2(cos(a) * 90.0, 62.0 + sin(a) * 10.0) * S, 12.0 * S, Color(1, 1, 1, 0.16))
	_draw_heli(pos, 62.0 * S, tilt, facing)
	# HUD
	hud("SCORE  " + str(score), "RESCUED " + str(rescued) + "/" + str(needed))
	var fb := Rect2(W * 0.5 - 150.0 * S, top_y() + 66.0 * S, 300.0 * S, 26.0 * S)
	rr(fb, Color(0, 0, 0, 0.4), 13.0 * S)
	var fc := Color("#2ee66b") if fuel > 35.0 else (Color("#ffb703") if fuel > 16.0 else Color("#ff4757"))
	rr(Rect2(fb.position + Vector2(3, 3) * S, Vector2((fb.size.x - 6.0 * S) * fuel / 100.0, fb.size.y - 6.0 * S)), fc, 10.0 * S)
	text_center("FUEL " + str(int(fuel)) + "%", fb.get_center(), 21.0 * S, Color.WHITE, fb.size.x)
	var wind_txt := "WIND " + ("→ " if wind > 12.0 * S else ("← " if wind < -12.0 * S else "· ")) + str(int(absf(wind) / S * 0.4)) + " kt"
	chip(Rect2(W - margin() - 268.0 * S, top_y(), 190.0 * S, 54.0 * S), wind_txt, 24.0)
	if fuel < 22.0:
		text_center("LOW FUEL — REFUEL ON THE PAD!", Vector2(W * 0.5, top_y() + 128.0 * S), 27.0 * S, Color("#ff8a8a"), 560.0 * S)
	# held-touch pads
	var zones := _zone_rects()
	var labels := {"left": "◀", "right": "▶", "winch": "WINCH", "thrust": "THRUST ▲"}
	for id in zones:
		var r: Rect2 = zones[id]
		var on: bool = held.get(id, false)
		rr(r, Color(col("accent"), 0.92) if on else Color(0, 0, 0, 0.38), 24.0 * S, Color(1, 1, 1, 0.5), 2)
		text_center(str(labels[id]), r.get_center(), (40.0 if id in ["left", "right"] else 25.0) * S, Color.WHITE, r.size.x)
