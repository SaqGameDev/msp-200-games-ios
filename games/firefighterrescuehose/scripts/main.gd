extends "res://scripts/framework.gd"
# Firefighter Rescue Hose — aim the arc, douse window fires, rescue residents. Nobody gets hurt.

const COLS := 4
const ROWS := 3

var windows: Array = [] # {fire:0..1, resident:bool, rescue_t, wet}
var aim: Vector2 = Vector2.ZERO # target point
var spraying: bool = false
var water: Array = [] # {p,v}
var tank: float = 100.0
var doused: int = 0
var quota: int = 8
var ignited: int = 0
var ignite_t: float = 0.0
var rescued: int = 0
var strikes: int = 0
var total_score: int = 0
var finished: bool = false
var spray_sfx_t: float = 0.0
var key_aim: Vector2 = Vector2.ZERO

func config() -> Dictionary:
	return {
		"title": "Firefighter Rescue Hose",
		"tagline": "Aim the hose, douse the flames, save the day!",
		"howto": "Press and hold to spray. Drag while holding to aim the water arc — it curves with gravity, so aim above distant windows. Keep the stream on a fire until it is fully out.\n\nFires grow and can spread to neighbouring windows. Residents wait at their windows: keep flames away from them and they will be rescued by ladder for bonus points. If flames reach a resident they slide safely down the escape chute, but you earn a strike — three strikes and the crew is stood down.\n\nWatch the water tank: it drains while spraying and refills when you let go. Douse the quota of fires to clear the level. Arrow keys aim, Space sprays.",
		"seed": 4414, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#31255e"), "bg_bottom": Color("#b23a48"), "accent": Color("#ff8a3d"), "accent2": Color("#4cc9f0"), "panel": Color("#3a2a5e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#ffe8d6"))
	_draw_flame(c + Vector2(r * 0.34, r * 0.30), r * 0.62, 1.0)
	# helmet
	draw_arc(c + Vector2(-r * 0.30, -r * 0.18), r * 0.52, PI, TAU, 28, Color("#e63946"), r * 0.34)
	rr(Rect2(c + Vector2(-r * 0.95, -r * 0.26), Vector2(r * 1.3, r * 0.20)), Color("#c1121f"), r * 0.09)
	draw_circle(c + Vector2(-r * 0.30, -r * 0.52), r * 0.17, col("accent2"))
	# water arc
	for i in 9:
		var t := float(i) / 8.0
		var p := c + Vector2(lerpf(-r * 0.75, r * 0.30, t), lerpf(r * 0.75, r * 0.05, t) - sin(t * PI) * r * 0.55)
		draw_circle(p, r * 0.075, Color("#4cc9f0"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	windows.clear()
	for i in COLS * ROWS:
		windows.append({"fire": 0.0, "resident": false, "rescue_t": 0.0, "wet": 0.0, "shirt": Color.from_hsv(rng.randf(), 0.55, 0.9)})
	# two residents, away from each other
	windows[1]["resident"] = true
	windows[10]["resident"] = true
	water.clear()
	spraying = false
	tank = 100.0
	doused = 0
	quota = 6 + level * 2
	ignited = 0
	rescued = 0
	strikes = 0
	finished = false
	ignite_t = 0.6
	aim = Vector2(W * 0.62, H * 0.38)
	key_aim = aim
	_ignite()
	_ignite()
	set_hint("Press and hold to spray — drag to aim the arc!")

func setup_demo() -> void:
	total_score = 690
	score = 690
	doused = 3
	rescued = 1
	windows[0]["fire"] = 0.75
	windows[5]["fire"] = 0.55
	windows[6]["fire"] = 0.9
	windows[9]["fire"] = 0.4
	windows[2]["resident"] = true
	windows[7]["resident"] = true
	aim = _window_rect(6).get_center()
	key_aim = aim
	spraying = true
	tank = 72.0
	# pre-fill a visible water arc
	var nozzle := _nozzle()
	var vel := _spray_velocity()
	for i in 26:
		var t := float(i) * 0.045
		water.append({"p": nozzle + vel * t + Vector2(0, 620.0 * S) * 0.5 * t * t, "v": vel + Vector2(0, 620.0 * S) * t})
	hint_timer = 0.0

func _building_rect() -> Rect2:
	return Rect2(W * 0.40, 138.0 * S, W * 0.545, H - 252.0 * S)

func _window_rect(i: int) -> Rect2:
	var b := _building_rect()
	var cw := b.size.x / COLS
	var ch := b.size.y / ROWS
	var col_i := i % COLS
	var row_i := i / COLS
	return Rect2(b.position + Vector2(col_i * cw + cw * 0.16, row_i * ch + ch * 0.14), Vector2(cw * 0.68, ch * 0.68))

func _nozzle() -> Vector2:
	return Vector2(W * 0.17, H - 168.0 * S)

func _spray_velocity() -> Vector2:
	var d := aim - _nozzle()
	var power := clampf(d.length() * 1.55, 420.0 * S, 1250.0 * S)
	return d.normalized() * power + Vector2(0, -140.0 * S)

func _ignite() -> void:
	if ignited >= quota:
		return
	var free: Array = []
	for i in windows.size():
		if float(windows[i]["fire"]) <= 0.0 and not bool(windows[i]["resident"]):
			free.append(i)
	if free.is_empty():
		return
	var idx: int = free[rng.randi_range(0, free.size() - 1)]
	windows[idx]["fire"] = 0.45
	ignited += 1
	play_sfx("explode", 1.6)
	burst(_window_rect(idx).get_center(), col("accent"), 10, 180.0)

func game_update(delta: float) -> void:
	if finished:
		return
	# keyboard aim drift
	if key_aim != aim:
		aim = aim.lerp(key_aim, clampf(delta * 10.0, 0.0, 1.0))
	# spraying
	if spraying and tank > 0.0:
		tank = maxf(0.0, tank - 26.0 * delta)
		var nozzle := _nozzle()
		var vel := _spray_velocity()
		for i in 3:
			var jitter := Vector2(rng.randf_range(-26, 26), rng.randf_range(-26, 26)) * S
			water.append({"p": nozzle, "v": vel + jitter})
		spray_sfx_t -= delta
		if spray_sfx_t <= 0.0:
			spray_sfx_t = 0.28
			play_sfx("splash", rng.randf_range(0.9, 1.15))
	else:
		tank = minf(100.0, tank + 30.0 * delta)
	# water physics + hits
	var keep: Array = []
	for drop in water:
		var v: Vector2 = Vector2(drop["v"]) + Vector2(0, 620.0 * S) * delta
		var p: Vector2 = Vector2(drop["p"]) + v * delta
		drop["v"] = v
		drop["p"] = p
		var hit := false
		for i in windows.size():
			if _window_rect(i).grow(6.0 * S).has_point(p):
				hit = true
				windows[i]["wet"] = 1.0
				if float(windows[i]["fire"]) > 0.0:
					windows[i]["fire"] = maxf(0.0, float(windows[i]["fire"]) - 0.055)
					if float(windows[i]["fire"]) <= 0.0:
						_fire_out(i)
				break
		if not hit and p.y < H - 60.0 * S and p.x > -40.0 * S and p.x < W + 40.0 * S:
			keep.append(drop)
	water = keep
	if water.size() > 320:
		water = water.slice(water.size() - 320)
	# fire growth, spread, residents
	var growth := 0.016 + float(level) * 0.004
	for i in windows.size():
		var w: Dictionary = windows[i]
		if float(w["wet"]) > 0.0:
			w["wet"] = maxf(0.0, float(w["wet"]) - delta * 0.25)
		if float(w["fire"]) > 0.0:
			w["fire"] = minf(1.0, float(w["fire"]) + growth * delta)
			if float(w["fire"]) >= 1.0 and rng.randf() < delta * (0.10 + float(level) * 0.02):
				_spread(i)
		if bool(w["resident"]):
			if float(w["fire"]) > 0.0:
				_resident_escapes(i)
			elif not _fire_near(i):
				w["rescue_t"] = float(w["rescue_t"]) + delta
				if float(w["rescue_t"]) > 5.0:
					_rescue(i)
			else:
				w["rescue_t"] = 0.0
	# new ignitions until quota reached
	ignite_t -= delta
	if ignite_t <= 0.0:
		ignite_t = maxf(2.6, 5.4 - float(level) * 0.4)
		if ignited < quota:
			_ignite()
	# win check
	if not finished and doused >= quota:
		finished = true
		var bonus := (3 - strikes) * 120 + rescued * 40
		total_score += bonus
		score = total_score
		finish_game(true, "All fires out and " + str(rescued) + " residents rescued (+" + str(bonus) + " bonus). The street cheers the crew!", "Fire Out!")

func _fire_near(i: int) -> bool:
	var cx := i % COLS
	var cy := i / COLS
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx := cx + dx
			var ny := cy + dy
			if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS:
				if float(windows[ny * COLS + nx]["fire"]) > 0.05:
					return true
	return false

func _spread(i: int) -> void:
	var cx := i % COLS
	var cy := i / COLS
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	dirs.shuffle()
	for d in dirs:
		var nx: int = cx + d.x
		var ny: int = cy + d.y
		if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS:
			var j: int = ny * COLS + nx
			if float(windows[j]["fire"]) <= 0.0:
				windows[j]["fire"] = 0.35
				windows[i]["fire"] = 0.72
				play_sfx("explode", 1.8)
				set_hint("The fire spread! Douse big flames first.")
				return

func _fire_out(i: int) -> void:
	doused += 1
	var gain := 90
	total_score += gain
	score = total_score
	play_sfx("match", 1.2)
	burst(_window_rect(i).get_center(), col("accent2"), 16, 240.0)
	floater(_window_rect(i).get_center() + Vector2(0, -50.0 * S), "+" + str(gain), col("accent2"))

func _rescue(i: int) -> void:
	windows[i]["resident"] = false
	windows[i]["rescue_t"] = 0.0
	rescued += 1
	var gain := 130
	total_score += gain
	score = total_score
	play_sfx("coin", 1.2)
	burst(_window_rect(i).get_center(), Color("#2ee66b"), 18, 260.0)
	floater(_window_rect(i).get_center() + Vector2(0, -56.0 * S), "RESCUED +" + str(gain), Color("#2ee66b"))
	# a new resident may appear elsewhere later
	var free: Array = []
	for j in windows.size():
		if not bool(windows[j]["resident"]) and float(windows[j]["fire"]) <= 0.0:
			free.append(j)
	if not free.is_empty() and rng.randf() < 0.8:
		windows[int(free[rng.randi_range(0, free.size() - 1)])]["resident"] = true

func _resident_escapes(i: int) -> void:
	windows[i]["resident"] = false
	windows[i]["rescue_t"] = 0.0
	strikes += 1
	play_sfx("hit", 0.85)
	add_shake(7.0)
	floater(_window_rect(i).get_center() + Vector2(0, -56.0 * S), "SAFE — but a strike!", Color("#ff8fab"))
	set_hint("Flames reached a resident — they slid to safety. Strikes: " + str(strikes) + "/3")
	if strikes >= 3 and not finished:
		finished = true
		finish_game(false, "Everyone is safe, but the crew is stood down to regroup. Doused " + str(doused) + " of " + str(quota) + " fires.", "Crew Stood Down")

func game_press(pos: Vector2) -> void:
	aim = pos
	key_aim = pos
	spraying = true

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	aim = pos
	key_aim = pos

func game_release(_pos: Vector2) -> void:
	spraying = false

func game_key(keycode: int, pressed: bool) -> void:
	var step := 64.0 * S
	match keycode:
		KEY_LEFT:
			if pressed: key_aim.x -= step
		KEY_RIGHT:
			if pressed: key_aim.x += step
		KEY_UP:
			if pressed: key_aim.y -= step
		KEY_DOWN:
			if pressed: key_aim.y += step
		KEY_SPACE:
			spraying = pressed
	key_aim.x = clampf(key_aim.x, 60.0 * S, W - 30.0 * S)
	key_aim.y = clampf(key_aim.y, 120.0 * S, H - 120.0 * S)

# ---------- drawing ----------
func _draw_flame(c: Vector2, r: float, intensity: float) -> void:
	var flick := 1.0 + 0.14 * sin(time * 11.0 + c.x * 0.05)
	var h := r * (0.55 + intensity * 0.75) * flick
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.55), c + Vector2(-r * 0.28, -h * 0.35), c + Vector2(0, -h), c + Vector2(r * 0.30, -h * 0.30), c + Vector2(r * 0.55, r * 0.55)]), Color("#e63946"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.36, r * 0.55), c + Vector2(-r * 0.14, -h * 0.28), c + Vector2(r * 0.06, -h * 0.66), c + Vector2(r * 0.36, r * 0.55)]), Color("#ff8a3d"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.18, r * 0.55), c + Vector2(0, -h * 0.30), c + Vector2(r * 0.18, r * 0.55)]), Color("#ffd60a"))

func _draw_resident(c: Vector2, r: float, shirt: Color) -> void:
	var wave := sin(time * 6.0 + c.x) * r * 0.35
	draw_line(c + Vector2(r * 0.34, r * 0.10), c + Vector2(r * 0.72, -r * 0.42 + wave), Color("#f2c29b"), r * 0.20)
	rr(Rect2(c + Vector2(-r * 0.42, r * 0.05), Vector2(r * 0.84, r * 0.85)), shirt, r * 0.24)
	draw_circle(c + Vector2(0, -r * 0.34), r * 0.40, Color("#f2c29b"))
	draw_arc(c + Vector2(0, -r * 0.44), r * 0.40, PI, TAU, 16, Color("#5a3a2a"), r * 0.20)
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.15, -r * 0.34), r * 0.055, Color("#2b2b33"))
	draw_arc(c + Vector2(0, -r * 0.20), r * 0.14, PI * 0.15, PI * 0.85, 10, Color("#8a4b3a"), r * 0.05)

func game_draw() -> void:
	# street + skyline silhouettes
	for i in 6:
		var bx := W * float(i) / 6.0
		var bh := (120.0 + float(i % 3) * 46.0) * S
		draw_rect(Rect2(bx, H - 112.0 * S - bh, W / 6.0 - 14.0 * S, bh), Color(0, 0, 0, 0.16))
	draw_rect(Rect2(0, H - 112.0 * S, W, 112.0 * S), Color("#3d3550"))
	draw_rect(Rect2(0, H - 112.0 * S, W, 12.0 * S), Color("#57506e"))
	for i in 10:
		draw_rect(Rect2(30.0 * S + i * 128.0 * S, H - 52.0 * S, 64.0 * S, 8.0 * S), Color(1, 1, 1, 0.35))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	chip(Rect2(margin(), y - 27.0 * S, 300.0 * S, 54.0 * S), "DOUSED " + str(doused) + "/" + str(quota), 26.0)
	chip(Rect2(W / 2.0 - 150.0 * S, y - 27.0 * S, 300.0 * S, 54.0 * S), "RESCUED " + str(rescued), 26.0)
	for i in 3:
		var c := Vector2(W - margin() - 150.0 * S + i * 52.0 * S, y)
		draw_circle(c, 20.0 * S, Color("#ff4757") if i < 3 - strikes else Color(1, 1, 1, 0.22))
		text_center("!", c, 28.0 * S, Color.WHITE, 40.0 * S)
	# building
	var b := _building_rect()
	rr(b, Color("#8d6e63"), 14.0 * S, Color("#6d4c41"), 4)
	rr(Rect2(b.position + Vector2(-14, -26) * S, Vector2(b.size.x + 28.0 * S, 30.0 * S)), Color("#5d4037"), 10.0 * S)
	for row_i in ROWS:
		draw_rect(Rect2(b.position.x, b.position.y + b.size.y * float(row_i) / ROWS, b.size.x, 5.0 * S), Color(0, 0, 0, 0.15))
	for i in windows.size():
		var wr := _window_rect(i)
		var w: Dictionary = windows[i]
		var glow := Color("#ffd98a") if float(w["fire"]) <= 0.0 else Color("#5a2a22")
		rr(wr, glow, 10.0 * S, Color("#4e342e"), 4)
		draw_line(wr.get_center() + Vector2(0, -wr.size.y / 2.0), wr.get_center() + Vector2(0, wr.size.y / 2.0), Color("#4e342e"), 4.0 * S)
		if bool(w["resident"]):
			_draw_resident(wr.get_center() + Vector2(0, 8.0 * S), wr.size.y * 0.40, w["shirt"])
			if float(w["rescue_t"]) > 0.2:
				var frac := clampf(float(w["rescue_t"]) / 5.0, 0.0, 1.0)
				draw_arc(wr.get_center(), wr.size.y * 0.52, -PI / 2.0, -PI / 2.0 + TAU * frac, 28, Color("#2ee66b"), 5.0 * S)
		if float(w["fire"]) > 0.0:
			_draw_flame(wr.get_center() + Vector2(0, wr.size.y * 0.18), wr.size.y * 0.52, float(w["fire"]))
			# intensity pips
			for k in 3:
				draw_circle(wr.position + Vector2(16.0 + k * 20.0, -12.0) * S, 7.0 * S, Color("#ff4757") if float(w["fire"]) > float(k) / 3.0 else Color(1, 1, 1, 0.3))
		elif float(w["wet"]) > 0.05:
			for k in 4:
				draw_circle(wr.position + Vector2(wr.size.x * (0.2 + 0.2 * k), wr.size.y * 0.82), 5.0 * S, Color(0.5, 0.85, 1.0, float(w["wet"])))
	# ladder truck
	var base := Vector2(W * 0.155, H - 112.0 * S)
	rr(Rect2(base + Vector2(-150, -86) * S, Vector2(300, 72) * S), Color("#e63946"), 16.0 * S, Color("#9d1c28"), 3)
	rr(Rect2(base + Vector2(58, -138) * S, Vector2(96, 62) * S), Color("#e63946"), 14.0 * S, Color("#9d1c28"), 3)
	rr(Rect2(base + Vector2(72, -128) * S, Vector2(66, 38) * S), Color("#bdeaff"), 8.0 * S)
	rr(Rect2(base + Vector2(-138, -72) * S, Vector2(170, 20) * S), Color("#f4f7fa"), 8.0 * S)
	text_center("FIRE 7", base + Vector2(-52, -34) * S, 30.0 * S, Color.WHITE, 200.0 * S)
	for wx in [-96.0, 92.0]:
		draw_circle(base + Vector2(wx, -8) * S, 30.0 * S, Color("#23232b"))
		draw_circle(base + Vector2(wx, -8) * S, 14.0 * S, Color("#cfd8dc"))
	# ladder toward building
	var lad_a := base + Vector2(-30, -96) * S
	var lad_b := Vector2(b.position.x - 26.0 * S, b.position.y + b.size.y * 0.42)
	for off in [-11.0, 11.0]:
		var perp: Vector2 = (lad_b - lad_a).normalized().rotated(PI / 2.0) * float(off) * S
		draw_line(lad_a + perp, lad_b + perp, Color("#e8eef2"), 5.0 * S)
	for i in 9:
		var c := lad_a.lerp(lad_b, float(i) / 8.0)
		var perp2 := (lad_b - lad_a).normalized().rotated(PI / 2.0) * 11.0 * S
		draw_line(c - perp2, c + perp2, Color("#e8eef2"), 4.0 * S)
	# firefighter + hose
	var ff := base + Vector2(28, -150) * S
	rr(Rect2(ff + Vector2(-17, -6) * S, Vector2(34, 52) * S), Color("#f4c542"), 10.0 * S)
	draw_circle(ff + Vector2(0, -24) * S, 17.0 * S, Color("#f2c29b"))
	draw_arc(ff + Vector2(0, -28) * S, 19.0 * S, PI, TAU, 16, Color("#e63946"), 13.0 * S)
	draw_line(ff + Vector2(10, 6) * S, _nozzle(), Color("#f4c542"), 11.0 * S)
	draw_line(base + Vector2(-120, -30) * S, _nozzle(), Color("#3a3a44"), 9.0 * S)
	# aim preview (dotted arc) when not spraying
	if not spraying:
		var vel := _spray_velocity()
		var p := _nozzle()
		for i in 22:
			var t := float(i) * 0.055
			p = _nozzle() + vel * t + Vector2(0, 620.0 * S) * 0.5 * t * t
			if i % 2 == 0:
				draw_circle(p, 5.0 * S, Color(0.55, 0.88, 1.0, 0.65))
	draw_arc(aim, 26.0 * S, 0, TAU, 28, col("accent2"), 4.0 * S)
	draw_circle(aim, 5.0 * S, col("accent2"))
	# water drops
	for drop in water:
		draw_circle(Vector2(drop["p"]), 6.5 * S, Color(0.55, 0.88, 1.0, 0.9))
	# tank gauge
	var tank_rect := Rect2(margin(), H - 196.0 * S, 250.0 * S, 30.0 * S)
	rr(tank_rect, Color(0, 0, 0, 0.45), 15.0 * S, Color(1, 1, 1, 0.4), 2)
	rr(Rect2(tank_rect.position, Vector2(tank_rect.size.x * tank / 100.0, tank_rect.size.y)), col("accent2") if tank > 25.0 else Color("#ff4757"), 15.0 * S)
	text_center("WATER", tank_rect.get_center() + Vector2(0, -30.0 * S), 23.0 * S, Color.WHITE, 200.0 * S)
