extends "res://scripts/framework.gd"
# Submarine Deep Dive — sonar reveals a dark cave; manage oxygen, dodge mines, grab treasure.

var world_x: float = 0.0
var sub_y: float = 0.0
var vy: float = 0.0
var oxygen: float = 100.0
var hull: int = 3
var treasures: Array = [] # {x,y,taken}
var mines: Array = [] # {x,y,phase}
var jellies: Array = [] # {x,y,phase}
var pockets: Array = [] # {x,y}
var got: int = 0
var reveal: float = 0.0 # sonar reveal timer
var sonar_cd: float = 0.0
var ping_r: float = -1.0
var invuln: float = 0.0
var held: Dictionary = {}
var keys_held: Dictionary = {}
var bubbles: Array = []
var cave_seed: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Submarine Deep Dive",
		"tagline": "Ping the dark. Grab the gold. Mind your air!",
		"howto": "Hold RISE / DIVE (or arrow keys) to steer through the cave. Your headlamp only lights a little way.\n\nTap SONAR (or SPACE) to ping — the cave walls, treasure and mines glow briefly. Collect treasure chests, refill oxygen in glowing air pockets and reach the exit arch.\n\nMines and jellyfish damage your hull. Run out of air or hull and the dive is over!",
		"seed": 6803, "sfx_base": 196.0,
		"music_notes": [146.8, 174.6, 220.0, 261.6, 220.0, 174.6],
		"palette": {"bg_top": Color("#04182e"), "bg_bottom": Color("#0a3a5c"), "accent": Color("#ffd60a"), "accent2": Color("#38e1ff"), "panel": Color("#082a44")},
	}

func cave_len() -> float:
	return (5200.0 + level * 650.0) * S

func cave_center(wx: float) -> float:
	return H * 0.54 + sin(wx * 0.0011 / S + cave_seed) * H * 0.13 + sin(wx * 0.00043 / S + cave_seed * 2.0) * H * 0.07

func cave_half(wx: float) -> float:
	var base := H * (0.315 - minf(level, 7) * 0.013)
	return base + sin(wx * 0.0019 / S + cave_seed * 3.0) * H * 0.035

func sub_screen_x() -> float:
	return W * 0.30

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0a3a5c"))
	for i in 3:
		draw_arc(c, r * (0.55 + i * 0.24), -0.7, 0.9, 28, Color(col("accent2"), 0.75 - i * 0.2), r * 0.05)
	_draw_sub(c + Vector2(-r * 0.08, r * 0.05), r * 0.62)
	for i in 5:
		var bp := c + Vector2(r * (0.35 + 0.13 * i), -r * (0.35 + 0.14 * (i % 3)))
		draw_arc(bp, r * 0.07, 0, TAU, 16, Color(1, 1, 1, 0.8), r * 0.03)
	_draw_chest(c + Vector2(r * 0.52, r * 0.78), r * 0.34)

func _draw_sub(c: Vector2, s: float) -> void:
	# propeller
	var pa := sin(time * 26.0) * s * 0.30
	draw_line(c + Vector2(-s * 1.18, -pa), c + Vector2(-s * 1.18, pa), Color("#cfd8dc"), s * 0.09)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.82, 0), c + Vector2(-s * 1.16, -s * 0.34), c + Vector2(-s * 1.16, s * 0.34)]), Color("#e6a817"))
	# hull
	rr(Rect2(c + Vector2(-s * 1.05, -s * 0.42), Vector2(s * 2.1, s * 0.84)), Color("#ffd60a"), s * 0.42, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(c + Vector2(-s * 1.05, s * 0.14), Vector2(s * 2.1, s * 0.16)), Color("#e6512e"), s * 0.08)
	# conning tower + periscope
	rr(Rect2(c + Vector2(-s * 0.28, -s * 0.78), Vector2(s * 0.62, s * 0.42)), Color("#f2c418"), s * 0.16)
	draw_line(c + Vector2(s * 0.08, -s * 0.78), c + Vector2(s * 0.08, -s * 1.02), Color("#90a4ae"), s * 0.09)
	draw_line(c + Vector2(s * 0.08, -s * 1.02), c + Vector2(s * 0.34, -s * 1.02), Color("#90a4ae"), s * 0.09)
	# portholes
	for i in 4:
		var pp := c + Vector2(-s * 0.62 + i * s * 0.42, -s * 0.08)
		draw_circle(pp, s * 0.14, Color("#8a6d00"))
		draw_circle(pp, s * 0.105, Color("#aee6ff"))
		draw_circle(pp + Vector2(-s * 0.035, -s * 0.04), s * 0.04, Color.WHITE)
	# fins
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.1, s * 0.38), c + Vector2(s * 0.34, s * 0.38), c + Vector2(s * 0.1, s * 0.72)]), Color("#e6a817"))

func _draw_chest(c: Vector2, s: float) -> void:
	rr(Rect2(c + Vector2(-s, -s * 0.55), Vector2(s * 2.0, s * 1.1)), Color("#8d5a2b"), s * 0.16, Color("#5d3a17"), 2)
	rr(Rect2(c + Vector2(-s, -s * 0.95), Vector2(s * 2.0, s * 0.55)), Color("#a9743f"), s * 0.24)
	rr(Rect2(c + Vector2(-s * 0.14, -s * 0.95), Vector2(s * 0.28, s * 1.5)), Color("#ffd60a"), s * 0.06)
	draw_circle(c + Vector2(0, -s * 0.1), s * 0.20, Color("#ffe27a"))
	for o in [Vector2(-0.7, -1.15), Vector2(0.1, -1.3), Vector2(0.75, -1.1)]:
		draw_circle(c + o * s, s * 0.17, Color("#ffd60a"))

func game_start() -> void:
	world_x = 0.0
	cave_seed = rng.randf() * 20.0
	sub_y = cave_center(0.0)
	vy = 0.0
	oxygen = 100.0
	hull = 3
	got = 0
	reveal = 2.2
	sonar_cd = 0.0
	ping_r = -1.0
	invuln = 0.0
	held.clear()
	keys_held.clear()
	bubbles.clear()
	treasures.clear()
	mines.clear()
	jellies.clear()
	pockets.clear()
	var length := cave_len()
	var n_treasure := 5 + level
	for i in n_treasure:
		var tx := length * (0.10 + 0.85 * float(i) / float(maxi(n_treasure - 1, 1))) + rng.randf_range(-160.0, 160.0) * S
		treasures.append({"x": tx, "y": cave_center(tx) + rng.randf_range(-0.55, 0.55) * cave_half(tx), "taken": false})
	var n_mines := 4 + level * 2
	for i in n_mines:
		var mx := length * rng.randf_range(0.14, 0.94)
		mines.append({"x": mx, "y": cave_center(mx) + rng.randf_range(-0.6, 0.6) * cave_half(mx), "phase": rng.randf() * TAU})
	var n_jelly := 2 + level
	for i in n_jelly:
		var jx := length * rng.randf_range(0.18, 0.92)
		jellies.append({"x": jx, "y": cave_center(jx), "phase": rng.randf() * TAU})
	for i in 4:
		var px := length * (0.22 + 0.21 * i)
		pockets.append({"x": px, "y": cave_center(px) - cave_half(px) + 56.0 * S})
	set_hint("Tap SONAR to see the cave!")

func _ping() -> void:
	if sonar_cd > 0.0:
		return
	sonar_cd = 2.6
	reveal = 2.6
	ping_r = 10.0 * S
	play_sfx("pop", 0.55)

func game_button(id: String) -> bool:
	if id == "sonar":
		_ping()
		return true
	return false

func _hurt(msg: String, at: Vector2) -> void:
	if invuln > 0.0:
		return
	hull -= 1
	invuln = 1.6
	add_shake(11.0)
	play_sfx("explode", 1.15)
	burst(at, Color("#ff8a3d"), 24, 340.0)
	floater(at + Vector2(0, -70) * S, msg, Color("#ff8a8a"))
	if hull <= 0:
		finish_game(false, "The hull gave way in the dark. Treasure found: " + str(got) + ".")

func game_update(delta: float) -> void:
	var speed := (158.0 + level * 13.0) * S
	world_x += speed * delta
	var dir := 0.0
	if held.get("rise", false) or keys_held.get(KEY_UP, false) or keys_held.get(KEY_W, false):
		dir -= 1.0
	if held.get("dive", false) or keys_held.get(KEY_DOWN, false) or keys_held.get(KEY_S, false):
		dir += 1.0
	vy += (dir * 780.0 * S + 46.0 * S) * delta # slight negative buoyancy
	vy *= exp(-2.1 * delta)
	vy = clampf(vy, -330.0 * S, 330.0 * S)
	sub_y += vy * delta
	# cave walls at the sub
	var cx := world_x + sub_screen_x()
	var center := cave_center(cx)
	var half := cave_half(cx)
	var clearance := half - 44.0 * S
	if sub_y < center - clearance:
		sub_y = center - clearance
		vy = maxf(vy, 60.0 * S)
		_hurt("SCRAPED THE CEILING!", Vector2(sub_screen_x(), sub_y - 40.0 * S))
	elif sub_y > center + clearance:
		sub_y = center + clearance
		vy = minf(vy, -60.0 * S)
		_hurt("SCRAPED THE FLOOR!", Vector2(sub_screen_x(), sub_y + 40.0 * S))
	oxygen -= delta * (1.55 + level * 0.16)
	reveal = maxf(0.0, reveal - delta)
	sonar_cd = maxf(0.0, sonar_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	if ping_r >= 0.0:
		ping_r += delta * 620.0 * S
		if ping_r > W * 0.85:
			ping_r = -1.0
	# bubbles from the sub
	if rng.randf() < delta * 7.0:
		bubbles.append({"p": Vector2(sub_screen_x() - 60.0 * S, sub_y - 20.0 * S), "r": rng.randf_range(3.0, 8.0) * S})
	for b in bubbles:
		b["p"] = Vector2(b["p"]) + Vector2(-speed * 0.55, -72.0 * S) * delta
	bubbles = bubbles.filter(func(b): return Vector2(b["p"]).x > -30.0 and Vector2(b["p"]).y > top_y())
	var sp := Vector2(sub_screen_x(), sub_y)
	for t in treasures:
		if not bool(t["taken"]):
			var tp := Vector2(float(t["x"]) - world_x, float(t["y"]))
			if tp.distance_to(sp) < 74.0 * S:
				t["taken"] = true
				got += 1
				add_score(180)
				play_sfx("coin")
				burst(tp, col("accent"), 18, 240.0)
				floater(tp + Vector2(0, -56) * S, "TREASURE +180", col("accent"))
	for m in mines:
		var mp := Vector2(float(m["x"]) - world_x, float(m["y"]) + sin(time * 1.4 + float(m["phase"])) * 10.0 * S)
		if mp.distance_to(sp) < 66.0 * S:
			m["x"] = -99999.0
			_hurt("MINE!", mp)
	for j in jellies:
		var jy := cave_center(float(j["x"])) + sin(time * 0.9 + float(j["phase"])) * cave_half(float(j["x"])) * 0.55
		j["y"] = jy
		var jp := Vector2(float(j["x"]) - world_x, jy)
		if jp.distance_to(sp) < 62.0 * S:
			_hurt("STUNG!", jp)
			vy = -260.0 * S
	for pk in pockets:
		var pp := Vector2(float(pk["x"]) - world_x, float(pk["y"]))
		if pp.distance_to(sp) < 92.0 * S and oxygen < 99.0:
			oxygen = minf(100.0, oxygen + delta * 46.0)
			if rng.randf() < delta * 10.0:
				play_sfx("splash", 1.6)
				burst(sp + Vector2(0, -34) * S, col("accent2"), 4, 130.0)
	if oxygen <= 0.0:
		oxygen = 0.0
		play_sfx("splash")
		finish_game(false, "Out of air in the deep. Treasure found: " + str(got) + ".")
		return
	if world_x + sub_screen_x() >= cave_len():
		add_score(got * 40 + int(oxygen) * 4 + hull * 120)
		finish_game(true, "You reached the exit with " + str(got) + " treasure chests!")

func _zone_rects() -> Dictionary:
	var by := bottom_y() - 238.0 * S
	return {
		"rise": Rect2(margin(), by, 118.0 * S, 104.0 * S),
		"dive": Rect2(margin() + 132.0 * S, by, 118.0 * S, 104.0 * S),
	}

func game_press(p: Vector2) -> void:
	for id in _zone_rects():
		if Rect2(_zone_rects()[id]).has_point(p):
			held[id] = true

func game_drag(p: Vector2, _rel: Vector2) -> void:
	for id in _zone_rects():
		held[id] = Rect2(_zone_rects()[id]).has_point(p)

func game_release(_p: Vector2) -> void:
	held.clear()

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if pressed and k == KEY_SPACE:
		_ping()

func setup_demo() -> void:
	score = 540
	got = 3
	oxygen = 72.0
	hull = 3
	world_x = cave_len() * 0.38
	sub_y = cave_center(world_x + sub_screen_x()) - 30.0 * S
	reveal = 2.4
	ping_r = 300.0 * S
	# stage nearby entities in view
	var base := world_x
	treasures = [
		{"x": base + W * 0.62, "y": cave_center(base + W * 0.62) + 60.0 * S, "taken": false},
		{"x": base + W * 0.92, "y": cave_center(base + W * 0.92) - 70.0 * S, "taken": false},
	]
	mines = [{"x": base + W * 0.78, "y": cave_center(base + W * 0.78) - 110.0 * S, "phase": 1.0}]
	jellies = [{"x": base + W * 0.55, "y": cave_center(base + W * 0.55) + 130.0 * S, "phase": 2.0}]
	pockets = [{"x": base + W * 0.48, "y": cave_center(base + W * 0.48) - cave_half(base + W * 0.48) + 56.0 * S}]

func _visible_alpha(screen_p: Vector2) -> float:
	var d := screen_p.distance_to(Vector2(sub_screen_x(), sub_y))
	var lamp := clampf(1.15 - d / (340.0 * S), 0.0, 1.0)
	var sonar := clampf(reveal / 1.4, 0.0, 1.0) * clampf(1.2 - d / (W * 0.8), 0.0, 1.0)
	return maxf(lamp, sonar)

func game_draw() -> void:
	var sp := Vector2(sub_screen_x(), sub_y)
	# cave rock: top and bottom polygons, alpha by lamp/sonar per segment
	var step := 46.0 * S
	var x := -step
	while x < W + step:
		var wx := world_x + x
		var center := cave_center(wx)
		var half := cave_half(wx)
		var a := _visible_alpha(Vector2(x, center))
		var rock := Color(0.16, 0.23, 0.30, 0.25 + 0.75 * a)
		var rock2 := Color(0.10, 0.16, 0.22, 0.25 + 0.75 * a)
		draw_rect(Rect2(x, 0, step + 2.0, center - half), rock)
		draw_rect(Rect2(x, center + half, step + 2.0, H - center - half), rock2)
		# glowing rim where revealed
		if a > 0.08:
			draw_line(Vector2(x, center - half), Vector2(x + step, cave_center(wx + step) - cave_half(wx + step)), Color(col("accent2"), a * 0.8), 4.0 * S)
			draw_line(Vector2(x, center + half), Vector2(x + step, cave_center(wx + step) + cave_half(wx + step)), Color(col("accent2"), a * 0.8), 4.0 * S)
		# stalactites / seaweed silhouettes
		var hsh := int(wx / (130.0 * S))
		if hsh % 3 == 0 and a > 0.15:
			var sx := x + step * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(sx - 16.0 * S, center - half), Vector2(sx + 16.0 * S, center - half), Vector2(sx, center - half + 54.0 * S)]), Color(0.13, 0.20, 0.27, a))
			for w_i in 3:
				var sway := sin(time * 1.6 + wx * 0.01 + w_i) * 10.0 * S
				draw_line(Vector2(sx + (w_i - 1) * 14.0 * S, center + half), Vector2(sx + (w_i - 1) * 14.0 * S + sway, center + half - 52.0 * S), Color(0.15, 0.55, 0.35, a), 5.0 * S)
		x += step
	# exit arch
	var exit_x := cave_len() - world_x
	if exit_x > -160.0 and exit_x < W + 160.0:
		var ec := cave_center(cave_len())
		var eh := cave_half(cave_len())
		var a := maxf(_visible_alpha(Vector2(exit_x, ec)), 0.35)
		draw_arc(Vector2(exit_x, ec), eh * 0.92, -PI / 2.0, PI / 2.0, 40, Color(col("accent"), a), 12.0 * S)
		text_center("EXIT", Vector2(exit_x + 30.0 * S, ec - eh - 26.0 * S), 30.0 * S, Color(1, 1, 1, a), 160.0 * S)
		for i in 5:
			draw_circle(Vector2(exit_x + cos(-PI / 2.0 + i * PI / 4.0) * eh * 0.92, ec + sin(-PI / 2.0 + i * PI / 4.0) * eh * 0.92), 9.0 * S, Color(col("accent2"), a))
	# air pockets
	for pk in pockets:
		var pp := Vector2(float(pk["x"]) - world_x, float(pk["y"]))
		var a := _visible_alpha(pp)
		if a > 0.05 and pp.x > -140.0 and pp.x < W + 140.0:
			draw_circle(pp, 74.0 * S, Color(col("accent2"), 0.16 * a + 0.05))
			draw_arc(pp, 66.0 * S, 0, TAU, 36, Color(col("accent2"), a), 4.0 * S)
			text_center("AIR", pp + Vector2(0, -6) * S, 28.0 * S, Color(1, 1, 1, a), 120.0 * S)
			for i in 6:
				var bp := pp + Vector2(sin(time * 2.0 + i * 2.4) * 38.0, fmod(time * 34.0 + i * 22.0, 90.0) - 45.0) * S
				draw_arc(bp, 7.0 * S, 0, TAU, 14, Color(1, 1, 1, a * 0.8), 2.5 * S)
	# treasure
	for t in treasures:
		if bool(t["taken"]):
			continue
		var tp := Vector2(float(t["x"]) - world_x, float(t["y"]) + sin(time * 2.0 + float(t["x"]) * 0.01) * 6.0 * S)
		var a := _visible_alpha(tp)
		if a > 0.05 and tp.x > -120.0 and tp.x < W + 120.0:
			draw_circle(tp, 52.0 * S, Color(col("accent"), 0.22 * a))
			_draw_chest(tp, 34.0 * S)
	# mines
	for m in mines:
		var mp := Vector2(float(m["x"]) - world_x, float(m["y"]) + sin(time * 1.4 + float(m["phase"])) * 10.0 * S)
		var a := _visible_alpha(mp)
		if a > 0.05 and mp.x > -120.0 and mp.x < W + 120.0:
			draw_line(mp + Vector2(0, -26) * S, Vector2(mp.x, cave_center(float(m["x"])) - cave_half(float(m["x"]))), Color(0.6, 0.65, 0.7, a * 0.7), 3.0 * S)
			for i in 8:
				var ang := i * TAU / 8.0
				draw_line(mp, mp + Vector2(cos(ang), sin(ang)) * 34.0 * S, Color(Color("#263238"), a), 6.0 * S)
				draw_circle(mp + Vector2(cos(ang), sin(ang)) * 36.0 * S, 6.0 * S, Color(Color("#263238"), a))
			draw_circle(mp, 27.0 * S, Color(Color("#37474f"), a))
			var blink := 0.5 + 0.5 * sin(time * 5.0 + float(m["phase"]))
			draw_circle(mp, 9.0 * S, Color(1.0, 0.2, 0.2, a * blink))
	# jellyfish
	for j in jellies:
		var jp := Vector2(float(j["x"]) - world_x, float(j["y"]))
		var a := _visible_alpha(jp)
		if a > 0.05 and jp.x > -120.0 and jp.x < W + 120.0:
			var pulse := 1.0 + 0.12 * sin(time * 4.0 + float(j["phase"]))
			draw_arc(jp, 34.0 * S * pulse, PI, TAU, 24, Color(1.0, 0.55, 0.85, a), 16.0 * S)
			draw_circle(jp + Vector2(0, -8) * S, 16.0 * S, Color(1.0, 0.75, 0.95, a))
			for i in 5:
				var tx := jp.x + (i - 2) * 15.0 * S
				var sway := sin(time * 3.4 + i * 1.3 + float(j["phase"])) * 9.0 * S
				draw_line(Vector2(tx, jp.y + 4.0 * S), Vector2(tx + sway, jp.y + 56.0 * S), Color(1.0, 0.55, 0.85, a * 0.85), 4.5 * S)
	# headlamp cone + sonar ping
	draw_colored_polygon(PackedVector2Array([sp + Vector2(70, 0) * S, sp + Vector2(430, -150) * S, sp + Vector2(430, 150) * S]), Color(1.0, 0.95, 0.6, 0.10))
	if ping_r > 0.0:
		var pa := clampf(1.0 - ping_r / (W * 0.85), 0.0, 1.0)
		draw_arc(sp, ping_r, 0, TAU, 56, Color(col("accent2"), pa * 0.8), 5.0 * S)
		draw_arc(sp, ping_r * 0.72, 0, TAU, 48, Color(col("accent2"), pa * 0.45), 4.0 * S)
	for b in bubbles:
		draw_arc(Vector2(b["p"]), float(b["r"]), 0, TAU, 14, Color(1, 1, 1, 0.55), 2.0 * S)
	# sub (blink while invulnerable)
	if invuln <= 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		_draw_sub(sp, 56.0 * S)
	# darkness vignette away from lamp when sonar faded
	if reveal < 0.4:
		draw_rect(Rect2(W * 0.72, 0, W * 0.28, H), Color(0.01, 0.04, 0.09, 0.35))
	# HUD
	hud("SCORE  " + str(score), "GOLD " + str(got) + "  HULL " + str(maxi(hull, 0)) + "/3")
	var ob := Rect2(W * 0.5 - 150.0 * S, top_y() + 66.0 * S, 300.0 * S, 26.0 * S)
	rr(ob, Color(0, 0, 0, 0.45), 13.0 * S)
	var oc := col("accent2") if oxygen > 32.0 else Color("#ff4757")
	rr(Rect2(ob.position + Vector2(3, 3) * S, Vector2((ob.size.x - 6.0 * S) * oxygen / 100.0, ob.size.y - 6.0 * S)), oc, 10.0 * S)
	text_center("OXYGEN " + str(int(oxygen)) + "%", ob.get_center(), 21.0 * S, Color.WHITE, ob.size.x)
	# progress to exit
	var prog := clampf((world_x + sub_screen_x()) / cave_len(), 0.0, 1.0)
	var pb := Rect2(W * 0.5 - 150.0 * S, top_y() + 100.0 * S, 300.0 * S, 12.0 * S)
	rr(pb, Color(0, 0, 0, 0.4), 6.0 * S)
	rr(Rect2(pb.position, Vector2(pb.size.x * prog, pb.size.y)), col("accent"), 6.0 * S)
	if oxygen < 26.0:
		text_center("LOW OXYGEN — FIND AN AIR POCKET!", Vector2(W * 0.5, top_y() + 146.0 * S), 27.0 * S, Color("#ff8a8a"), 620.0 * S)
	# controls
	var zones := _zone_rects()
	var labels := {"rise": "RISE ▲", "dive": "DIVE ▼"}
	for id in zones:
		var r: Rect2 = zones[id]
		var on: bool = held.get(id, false)
		rr(r, Color(col("accent2"), 0.95) if on else Color(0, 0, 0, 0.42), 24.0 * S, Color(1, 1, 1, 0.5), 2)
		text_center(str(labels[id]), r.get_center(), 27.0 * S, Color("#06263a") if on else Color.WHITE, r.size.x)
	var by := bottom_y() - 238.0 * S
	var sonar_label := "SONAR" if sonar_cd <= 0.0 else "SONAR " + str(ceilf(sonar_cd))
	add_button("sonar", Rect2(W - margin() - 196.0 * S, by, 196.0 * S, 104.0 * S), "◉ " + sonar_label, col("accent") if sonar_cd <= 0.0 else Color(0, 0, 0, 0.42), Color("#263238") if sonar_cd <= 0.0 else Color.WHITE, 29.0)
