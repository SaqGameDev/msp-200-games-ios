extends "res://scripts/framework.gd"
# Volcano Escape Climb — auto-bounce up crater platforms ahead of rising lava.

var px: float = 0.0
var pwy: float = 0.0 # player world height (up positive)
var vy: float = 0.0
var vx: float = 0.0
var cam_wy: float = 0.0
var max_wy: float = 0.0
var lava_wy: float = -320.0
var lava_speed: float = 40.0
var elapsed: float = 0.0
var goal_m: float = 290.0
var hold_dir: int = 0
var drag_target_x: float = -1.0
var squash_t: float = 0.0
var platforms: Array = [] # {x,wy,w,kind,phase,crumble,gone}
var gems: Array = [] # {x,wy,taken}
var next_wy: float = 0.0
var last_plat_x: float = 0.0
var keys_held: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Volcano Escape Climb",
		"tagline": "Bounce up the crater — the lava is rising!",
		"howto": "The volcano is erupting and you bounce automatically — your job is steering! Hold the left or right side of the screen (or ◀ ▶ keys), or drag, to move. You wrap around the crater walls.\n\nLand on basalt platforms to bounce higher. Cracked platforms crumble after one bounce, rune platforms drift side to side, and glowing spring pads launch you skyward. Grab obsidian gems on the way up.\n\nThe lava rises faster the longer you climb. Reach the summit height before it catches you!",
		"seed": 8515, "sfx_base": 311.0,
		"music_notes": [196.0, 233.1, 293.7, 392.0, 293.7, 233.1],
		"palette": {"bg_top": Color("#2b0a12"), "bg_bottom": Color("#7f1d1d"), "accent": Color("#ff6b1a"), "accent2": Color("#ffd60a"), "panel": Color("#2a0e0e")},
		"over_demo": "The lava claimed another climber. The crater keeps its obsidian... for now.",
	}

func screen_y(wy: float) -> float:
	return H * 0.60 - (wy - cam_wy) * S

func height_m() -> float:
	return max_wy / 28.0

func game_start() -> void:
	px = W * 0.5
	pwy = 30.0
	vy = 900.0
	vx = 0.0
	cam_wy = 0.0
	max_wy = 0.0
	lava_wy = -340.0
	lava_speed = 34.0 + level * 6.0
	elapsed = 0.0
	goal_m = 220.0 + level * 75.0
	hold_dir = 0
	drag_target_x = -1.0
	squash_t = 0.0
	_gem_score = 0
	platforms.clear()
	gems.clear()
	keys_held.clear()
	platforms.append({"x": W * 0.5, "wy": 0.0, "w": 300.0, "kind": "normal", "phase": 0.0, "crumble": -1.0, "gone": false})
	last_plat_x = W * 0.5
	next_wy = 128.0
	while next_wy < 1500.0:
		_spawn_platform()
	set_hint("Hold left / right to steer your bounces!")

func _spawn_platform() -> void:
	var gap := rng.randf_range(104.0, 132.0 + level * 5.0)
	next_wy += gap
	var x := clampf(last_plat_x + rng.randf_range(-290.0, 290.0) * S, 96.0 * S, W - 96.0 * S)
	var roll := rng.randf()
	var kind := "normal"
	if roll < 0.10:
		kind = "spring"
	elif roll < 0.10 + minf(0.16 + level * 0.02, 0.30):
		kind = "crumble"
	elif roll < 0.42 + minf(level * 0.02, 0.16):
		kind = "moving"
	var w := rng.randf_range(128.0, 172.0) - level * 3.0
	w = maxf(w, 104.0)
	platforms.append({"x": x, "wy": next_wy, "w": w, "kind": kind, "phase": rng.randf() * TAU, "crumble": -1.0, "gone": false})
	if rng.randf() < 0.30:
		gems.append({"x": x, "wy": next_wy + 74.0, "taken": false})
	last_plat_x = x

func _plat_x(p: Dictionary) -> float:
	if str(p["kind"]) == "moving":
		return float(p["x"]) + sin(elapsed * 1.7 + float(p["phase"])) * 92.0 * S
	return float(p["x"])

func game_update(delta: float) -> void:
	elapsed += delta
	squash_t = maxf(0.0, squash_t - delta)
	# steering
	var dir := hold_dir
	if keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
		dir = -1
	elif keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
		dir = 1
	if drag_target_x >= 0.0:
		vx = clampf((drag_target_x - px) * 7.0, -560.0 * S, 560.0 * S)
	elif dir != 0:
		vx = lerpf(vx, dir * 500.0 * S, clampf(delta * 9.0, 0.0, 1.0))
	else:
		vx = lerpf(vx, 0.0, clampf(delta * 5.0, 0.0, 1.0))
	px += vx * delta
	if px < -34.0 * S:
		px = W + 34.0 * S
	elif px > W + 34.0 * S:
		px = -34.0 * S
	# vertical physics (world units, up positive)
	var prev_wy := pwy
	vy -= 2350.0 * delta
	pwy += vy * delta
	if vy < 0.0:
		for p in platforms:
			if bool(p["gone"]):
				continue
			var pwy_plat := float(p["wy"])
			if prev_wy >= pwy_plat and pwy <= pwy_plat + 6.0:
				var cx := _plat_x(p)
				if absf(px - cx) < float(p["w"]) * 0.5 * S + 22.0 * S:
					pwy = pwy_plat
					var kind := str(p["kind"])
					vy = 1680.0 if kind == "spring" else 1210.0
					squash_t = 0.18
					play_sfx("bounce", 1.45 if kind == "spring" else rng.randf_range(0.95, 1.1))
					burst(Vector2(px, screen_y(pwy)), Color("#ffb703") if kind == "spring" else Color(0.9, 0.75, 0.6, 0.8), 10, 190.0)
					if kind == "spring":
						floater(Vector2(px, screen_y(pwy) - 70.0 * S), "SPRING!", col("accent2"))
					if kind == "crumble" and float(p["crumble"]) < 0.0:
						p["crumble"] = 0.55
					break
	# crumbling platforms fall away
	for p in platforms:
		if float(p["crumble"]) >= 0.0 and not bool(p["gone"]):
			p["crumble"] = float(p["crumble"]) - delta
			if float(p["crumble"]) < 0.0:
				p["gone"] = true
				burst(Vector2(_plat_x(p), screen_y(float(p["wy"]))), Color("#8a6a55"), 14, 220.0)
				play_sfx("hit", 0.7)
	# camera only climbs
	if pwy > cam_wy + 60.0:
		cam_wy = pwy - 60.0
	max_wy = maxf(max_wy, pwy)
	while next_wy < cam_wy + 1500.0:
		_spawn_platform()
	platforms = platforms.filter(func(p): return float(p["wy"]) > lava_wy - 160.0)
	gems = gems.filter(func(g): return float(g["wy"]) > lava_wy - 120.0 and not bool(g["taken"]))
	# gems
	for g in gems:
		if absf(float(g["wy"]) - (pwy + 52.0)) < 58.0 and absf(float(g["x"]) - px) < 58.0 * S:
			g["taken"] = true
			_gem_score += 80
			play_sfx("coin", 1.25)
			burst(Vector2(float(g["x"]), screen_y(float(g["wy"]))), Color("#b388ff"), 14, 250.0)
			floater(Vector2(float(g["x"]), screen_y(float(g["wy"])) - 30.0 * S), "+80", Color("#d1b3ff"))
	# lava accelerates and never falls too far behind
	lava_speed += delta * (1.1 + level * 0.16)
	lava_wy += lava_speed * delta
	lava_wy = maxf(lava_wy, cam_wy - 560.0)
	if int(elapsed * 8.0) % 4 == 0:
		burst(Vector2(rng.randf() * W, screen_y(lava_wy)), Color("#ff8a3d"), 1, 90.0)
	score = maxi(score, int(height_m()) * 4 + _gem_score)
	if pwy < lava_wy + 16.0:
		add_shake(16.0)
		play_sfx("splash", 0.7)
		finish_game(false, "The lava caught you at " + str(int(height_m())) + " m of " + str(int(goal_m)) + " m. The summit smoke mocks you.")
		return
	if height_m() >= goal_m:
		add_score(400)
		finish_game(true, "Summit! You burst out of the crater at " + str(int(height_m())) + " m as the eruption roars below!")

var _gem_score: int = 0

func game_press(p: Vector2) -> void:
	hold_dir = -1 if p.x < W * 0.5 else 1
	drag_target_x = -1.0

func game_drag(p: Vector2, _rel: Vector2) -> void:
	drag_target_x = p.x
	hold_dir = 0

func game_release(_p: Vector2) -> void:
	hold_dir = 0
	drag_target_x = -1.0

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	if id == "move_l":
		vx = -520.0 * S
		return true
	if id == "move_r":
		vx = 520.0 * S
		return true
	return false

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#3a1016"))
	# crater cone
	var cone := PackedVector2Array([c + Vector2(-r * 0.98, r * 0.95), c + Vector2(-r * 0.38, -r * 0.30), c + Vector2(r * 0.38, -r * 0.30), c + Vector2(r * 0.98, r * 0.95)])
	draw_colored_polygon(cone, Color("#5a3a34"))
	var crater := PackedVector2Array([c + Vector2(-r * 0.38, -r * 0.30), c + Vector2(r * 0.38, -r * 0.30), c + Vector2(r * 0.24, -r * 0.08), c + Vector2(-r * 0.24, -r * 0.08)])
	draw_colored_polygon(crater, Color("#ff6b1a"))
	# lava drips + smoke
	for i in 3:
		var dx := c.x + (i - 1) * r * 0.34
		draw_line(Vector2(dx, c.y - r * 0.10), Vector2(dx + (i - 1) * r * 0.16, c.y + r * 0.62), Color("#ff8a3d"), r * 0.07)
	for i in 4:
		draw_circle(c + Vector2(sin(i * 1.7) * r * 0.22, -r * (0.52 + i * 0.17)), r * (0.15 + i * 0.035), Color(0.75, 0.72, 0.72, 0.75))
	# platforms + climber bouncing out
	_draw_platform(c.x - r * 0.52, c.y + r * 0.42, r * 0.62, "normal", 0.0)
	_draw_platform(c.x + r * 0.48, c.y + r * 0.05, r * 0.58, "spring", 0.0)
	_draw_climber(Vector2(c.x + r * 0.10, c.y - r * 0.62), r / 115.0, 1.0)

func _draw_platform(cx: float, sy: float, w: float, kind: String, crumble: float) -> void:
	var shake_x := 0.0
	if crumble >= 0.0:
		shake_x = sin(time * 46.0) * 3.0 * S
	var o := Vector2(cx + shake_x, sy)
	var body := Color("#4a3a3a")
	if kind == "crumble":
		body = Color("#7a5c48")
	elif kind == "moving":
		body = Color("#3d4a5a")
	# basalt slab with jagged underside
	var pts := PackedVector2Array([
		o + Vector2(-w * 0.5, 0), o + Vector2(w * 0.5, 0),
		o + Vector2(w * 0.40, 24.0 * S), o + Vector2(w * 0.14, 38.0 * S),
		o + Vector2(-w * 0.10, 26.0 * S), o + Vector2(-w * 0.38, 36.0 * S)])
	draw_colored_polygon(pts, body)
	rr(Rect2(o + Vector2(-w * 0.5, -13.0 * S), Vector2(w, 17.0 * S)), body.lightened(0.22), 8.0 * S, Color(0, 0, 0, 0.4), 2)
	# glowing lava cracks
	for i in 3:
		var cx0 := o.x - w * 0.32 + i * w * 0.30
		draw_line(Vector2(cx0, o.y + 8.0 * S), Vector2(cx0 + 14.0 * S, o.y + 22.0 * S), Color("#ff8a3d"), 3.5 * S)
	if kind == "spring":
		rr(Rect2(o + Vector2(-w * 0.30, -30.0 * S), Vector2(w * 0.60, 19.0 * S)), col("accent"), 9.0 * S, Color("#fff3b0"), 3)
		text_center("▲▲", o + Vector2(0, -20.0 * S), 24.0 * S, Color.WHITE, w * 0.6)
	elif kind == "crumble":
		for i in 4:
			var cx0 := o.x - w * 0.38 + i * w * 0.24
			draw_line(Vector2(cx0, o.y - 12.0 * S), Vector2(cx0 + 16.0 * S, o.y + 16.0 * S), Color(0, 0, 0, 0.55), 3.5 * S)
	elif kind == "moving":
		text_center("◀ ◆ ▶", o + Vector2(0, -24.0 * S), 24.0 * S, col("accent2"), w)
		draw_circle(o + Vector2(0, 16.0 * S), 8.0 * S, col("accent2"))

func _draw_climber(feet: Vector2, sc: float, stretch: float) -> void:
	var u := sc
	var hip := feet + Vector2(0, -52.0 * u * stretch)
	var shoulder := feet + Vector2(0, -96.0 * u * stretch)
	# legs tucked / trailing by stretch
	draw_line(hip, hip + Vector2(-24.0 * u, 30.0 * u), Color("#37474f"), 17.0 * u)
	draw_line(hip + Vector2(-24.0 * u, 30.0 * u), feet + Vector2(-30.0 * u, 0), Color("#37474f"), 15.0 * u)
	draw_line(hip, hip + Vector2(26.0 * u, 26.0 * u), Color("#2c3a42"), 17.0 * u)
	draw_line(hip + Vector2(26.0 * u, 26.0 * u), feet + Vector2(34.0 * u, -4.0 * u), Color("#2c3a42"), 15.0 * u)
	rr(Rect2(feet + Vector2(-44.0, -12.0) * u, Vector2(28.0, 13.0) * u), Color("#263238"), 5.0 * u)
	rr(Rect2(feet + Vector2(22.0, -16.0) * u, Vector2(28.0, 13.0) * u), Color("#263238"), 5.0 * u)
	# arms up when rising
	var arm_y := -44.0 * u if vy > 0.0 else 26.0 * u
	draw_line(shoulder, shoulder + Vector2(-42.0 * u, arm_y), Color("#e6512e"), 16.0 * u)
	draw_line(shoulder, shoulder + Vector2(42.0 * u, arm_y), Color("#e6512e"), 16.0 * u)
	draw_circle(shoulder + Vector2(-42.0 * u, arm_y), 10.0 * u, Color("#e8b08a"))
	draw_circle(shoulder + Vector2(42.0 * u, arm_y), 10.0 * u, Color("#e8b08a"))
	# heat suit torso + backpack tank
	draw_line(hip, shoulder, Color("#e6512e"), 36.0 * u)
	rr(Rect2(shoulder + Vector2(-15.0, 2.0) * u, Vector2(30.0, 44.0) * u), Color("#90a4ae"), 12.0 * u, Color("#546e7a"), 3)
	draw_line(shoulder + Vector2(-18.0 * u, 18.0 * u), shoulder + Vector2(18.0 * u, 18.0 * u), col("accent2"), 7.0 * u)
	# helmet with visor
	var head := shoulder + Vector2(0, -32.0 * u * stretch)
	draw_circle(head, 27.0 * u, Color("#ffb703"))
	rr(Rect2(head + Vector2(-20.0, -13.0) * u, Vector2(40.0, 24.0) * u), Color("#263238"), 11.0 * u)
	draw_circle(head + Vector2(-8.0 * u, -5.0 * u), 4.0 * u, Color.WHITE)
	draw_circle(head + Vector2(9.0 * u, -5.0 * u), 4.0 * u, Color.WHITE)
	draw_arc(head + Vector2(0, 4.0 * u), 9.0 * u, PI * 0.15, PI * 0.85, 12, Color.WHITE, 3.5 * u)
	rr(Rect2(head + Vector2(-27.0, -34.0) * u, Vector2(54.0, 12.0) * u), Color("#e6512e"), 6.0 * u)

func _draw_gem(p: Vector2) -> void:
	var bob := sin(time * 3.4 + p.x * 0.03) * 4.0 * S
	var o := p + Vector2(0, bob)
	draw_circle(o, 30.0 * S, Color(0.7, 0.53, 1.0, 0.32))
	var g := PackedVector2Array([o + Vector2(0, -27) * S, o + Vector2(19, -7) * S, o + Vector2(0, 27) * S, o + Vector2(-19, -7) * S])
	draw_colored_polygon(g, Color("#5e35b1"))
	draw_line(o + Vector2(-19, -7) * S, o + Vector2(19, -7) * S, Color("#b388ff"), 4.0 * S)
	draw_circle(o + Vector2(-6, -14) * S, 4.5 * S, Color.WHITE)

func setup_demo() -> void:
	score = 760
	_gem_score = 240
	px = W * 0.46
	pwy = 420.0
	vy = 760.0
	cam_wy = 330.0
	max_wy = 430.0
	lava_wy = 20.0
	platforms = [
		{"x": W * 0.46, "wy": 330.0, "w": 300.0, "kind": "normal", "phase": 0.0, "crumble": -1.0, "gone": false},
		{"x": W * 0.30, "wy": 560.0, "w": 150.0, "kind": "crumble", "phase": 1.0, "crumble": -1.0, "gone": false},
		{"x": W * 0.68, "wy": 690.0, "w": 150.0, "kind": "moving", "phase": 2.0, "crumble": -1.0, "gone": false},
		{"x": W * 0.42, "wy": 830.0, "w": 150.0, "kind": "spring", "phase": 3.0, "crumble": -1.0, "gone": false},
		{"x": W * 0.74, "wy": 980.0, "w": 140.0, "kind": "normal", "phase": 4.0, "crumble": -1.0, "gone": false},
	]
	next_wy = 980.0
	last_plat_x = W * 0.74
	gems = [
		{"x": W * 0.46, "wy": 620.0, "taken": false},
		{"x": W * 0.68, "wy": 790.0, "taken": false},
	]

func game_draw() -> void:
	# crater walls with scrolling strata
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var edge_x := 0.0 if side < 0.0 else W
		pts.append(Vector2(edge_x, 0))
		for i in 13:
			var wy := cam_wy + 760.0 - i * 130.0
			var jag := 52.0 + 30.0 * absf(sin(wy * 0.011 + side * 2.0))
			pts.append(Vector2(jag * S if side < 0.0 else W - jag * S, screen_y(wy)))
		pts.append(Vector2(edge_x, H))
		draw_colored_polygon(pts, Color("#3a2426"))
		for i in 9:
			var wy2 := cam_wy - 420.0 + i * 150.0 + fmod(cam_wy, 150.0)
			var sy := screen_y(wy2)
			if sy > -40.0 and sy < H + 40.0:
				var x0 := 0.0 if side < 0.0 else W - 74.0 * S
				draw_line(Vector2(x0, sy), Vector2(x0 + 74.0 * S, sy - 18.0 * S), Color(1.0, 0.55, 0.2, 0.35), 5.0 * S)
	# drifting embers
	for i in 24:
		var r := RandomNumberGenerator.new()
		r.seed = i * 8191
		var ex := fmod(r.randf() * W + sin(time + i) * 30.0 * S, W)
		var ey := fmod(r.randf() * H - time * (46.0 + i * 3.0) * S, H + 40.0 * S)
		if ey < 0.0:
			ey += H + 40.0 * S
		draw_circle(Vector2(ex, ey), r.randf_range(2.5, 5.0) * S, Color(1.0, 0.62, 0.2, 0.75))
	# platforms + gems
	for p in platforms:
		if bool(p["gone"]):
			continue
		var sy := screen_y(float(p["wy"]))
		if sy < -90.0 * S or sy > H + 90.0 * S:
			continue
		_draw_platform(_plat_x(p), sy, float(p["w"]) * S, str(p["kind"]), float(p["crumble"]))
	for g in gems:
		if not bool(g["taken"]):
			var sy := screen_y(float(g["wy"]))
			if sy > -70.0 * S and sy < H + 70.0 * S:
				_draw_gem(Vector2(float(g["x"]), sy))
	# climber (squash on bounce, stretch while rising)
	var stretch := 1.0
	if squash_t > 0.0:
		stretch = 0.82
	elif vy > 500.0:
		stretch = 1.10
	_draw_climber(Vector2(px, screen_y(pwy)), 1.05 * S, stretch)
	# lava surface
	var lava_y := screen_y(lava_wy)
	if lava_y < H + 60.0 * S:
		var surf := PackedVector2Array()
		for i in 25:
			var lx := W * i / 24.0
			surf.append(Vector2(lx, lava_y + sin(time * 3.2 + i * 0.9) * 9.0 * S))
		surf.append(Vector2(W, H + 40.0 * S))
		surf.append(Vector2(0, H + 40.0 * S))
		draw_colored_polygon(surf, Color("#e6512e"))
		var surf2 := PackedVector2Array()
		for i in 25:
			var lx := W * i / 24.0
			surf2.append(Vector2(lx, lava_y + 16.0 * S + sin(time * 2.4 + i * 1.2) * 8.0 * S))
		surf2.append(Vector2(W, H + 40.0 * S))
		surf2.append(Vector2(0, H + 40.0 * S))
		draw_colored_polygon(surf2, Color("#ff8a3d"))
		for i in 8:
			var bx := fmod(i * 173.0 * S + time * 26.0 * S, W)
			var brad := (9.0 + 6.0 * sin(time * 2.6 + i * 1.8)) * S
			draw_circle(Vector2(bx, lava_y + 30.0 * S + (i % 3) * 22.0 * S), brad, Color("#ffd60a"))
		text_center("LAVA RISING!", Vector2(W * 0.5, lava_y + 58.0 * S), 30.0 * S, Color.WHITE, W - 80.0 * S)
	# HUD
	hud("SCORE  " + str(score), str(int(height_m())) + " / " + str(int(goal_m)) + " m")
	var prog := clampf(height_m() / maxf(goal_m, 1.0), 0.0, 1.0)
	var pb := Rect2(margin(), top_y() + 66.0 * S, W - 2.0 * margin(), 22.0 * S)
	rr(pb, Color(0, 0, 0, 0.45), 11.0 * S)
	rr(Rect2(pb.position + Vector2(3, 3) * S, Vector2((pb.size.x - 6.0 * S) * prog, pb.size.y - 6.0 * S)), col("accent"), 9.0 * S)
	text_center("SUMMIT", pb.get_center(), 18.0 * S, Color.WHITE, pb.size.x)
	add_button("move_l", Rect2(margin() * 0.5, bottom_y() - 196.0 * S, 104.0 * S, 88.0 * S), "◀", Color(0, 0, 0, 0.45), Color.WHITE, 46.0)
	add_button("move_r", Rect2(W - margin() * 0.5 - 104.0 * S, bottom_y() - 196.0 * S, 104.0 * S, 88.0 * S), "▶", Color(0, 0, 0, 0.45), Color.WHITE, 46.0)
