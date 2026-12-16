extends "res://scripts/framework.gd"
# Lighthouse Storm Guard — drag to rotate twin beams: guide fog-bound ships home, repel sea creatures.

var beam_a: float = -0.6
var target_a: float = -0.6
var gust: float = 0.0
var gust_t: float = 5.0
var gust_warn: float = 0.0
var gust_dir: float = 1.0
var ships: Array = [] # {p,prog,danger,speed,seed,sail}
var creatures: Array = [] # {p,repel,hp,seed}
var guided: int = 0
var repelled: int = 0
var needed: int = 6
var spawned_ships: int = 0
var ship_t: float = 0.0
var creature_t: float = 0.0
var lh_hp: float = 100.0
var horn_cd: float = 0.0
var horn_ring: float = 0.0
var lh_flash: float = 0.0
var banner: String = ""
var banner_t: float = 0.0
var keys_held: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Lighthouse Storm Guard",
		"tagline": "Swing the beam — guide ships home, repel the deep!",
		"howto": "A storm has swallowed the coast in fog. Drag anywhere (or use ◀ ▶) to rotate the lighthouse's twin light beams.\n\nShips sail blind toward the harbor dock. Keep a beam on a ship to reveal it and fill its guide ring — lit ships steer true, but in darkness they drift toward the rocks. Fill the ring and they dock safely.\n\nSea creatures crawl for the lighthouse: hold a beam on one to fill its repel ring and drive it back into the deep. Storm gusts will shove your beam, so correct for the wind. The foghorn button buys breathing room. Guide the full quota before the lighthouse falls!",
		"seed": 7707, "sfx_base": 329.6,
		"music_notes": [329.6, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#0d1b33"), "bg_bottom": Color("#14506e"), "accent": Color("#ffd60a"), "accent2": Color("#ff7847"), "panel": Color("#0a1626")},
		"over_demo": "The light went dark in the storm. Keep the beam moving and watch for gusts!",
	}

func lamp_pos() -> Vector2:
	return Vector2(W * 0.30, H * 0.60)

func harbor_pos() -> Vector2:
	return Vector2(W * 0.84, bottom_y() - 238.0 * S)

func game_start() -> void:
	needed = 5 + level
	guided = 0
	repelled = 0
	spawned_ships = 0
	lh_hp = 100.0
	beam_a = -0.6
	target_a = beam_a
	gust = 0.0
	gust_t = rng.randf_range(4.5, 7.0)
	gust_warn = 0.0
	ships.clear()
	creatures.clear()
	keys_held.clear()
	ship_t = 0.6
	creature_t = 3.2
	horn_cd = 0.0
	horn_ring = 0.0
	lh_flash = 0.0
	banner = "LEVEL " + str(level) + " — GUIDE " + str(needed) + " SHIPS HOME!"
	banner_t = 2.4
	set_hint("Drag to swing the beam onto a ship!")

func _spawn_ship() -> void:
	var from_left: bool = rng.randf() < 0.55
	var start := Vector2(rng.randf_range(50.0, 150.0) * S if from_left else rng.randf_range(W - 170.0 * S, W - 50.0 * S),
		top_y() + rng.randf_range(150.0, 330.0) * S)
	ships.append({"p": start, "prog": 0.0, "danger": 0.0,
		"speed": (30.0 + level * 3.5 + rng.randf_range(0.0, 12.0)) * S,
		"seed": rng.randf() * TAU, "sail": rng.randi_range(0, 3), "lit": false})
	spawned_ships += 1
	play_sfx("splash", 0.8)

func _spawn_creature() -> void:
	var side: float = 1.0 if rng.randf() < 0.7 else -1.0
	var start := Vector2(lamp_pos().x + side * rng.randf_range(300.0, 430.0) * S,
		rng.randf_range(H * 0.38, H * 0.72))
	start.x = clampf(start.x, 46.0 * S, W - 46.0 * S)
	creatures.append({"p": start, "repel": 0.0, "seed": rng.randf() * TAU, "lit": false,
		"speed": (26.0 + level * 4.0 + rng.randf_range(0.0, 10.0)) * S})
	play_sfx("splash", 0.6)

func _in_beam(p: Vector2) -> bool:
	var d: Vector2 = p - lamp_pos()
	if d.length() < 60.0 * S:
		return true
	var a: float = d.angle()
	var diff1: float = absf(wrapf(a - beam_a, -PI, PI))
	var diff2: float = absf(wrapf(a - (beam_a + PI), -PI, PI))
	return minf(diff1, diff2) < 0.30

func _foghorn() -> void:
	if horn_cd > 0.0:
		set_hint("Foghorn is recharging…")
		play_sfx("hit", 0.7)
		return
	horn_cd = 9.0
	horn_ring = 1.0
	play_sfx("bounce", 0.45)
	add_shake(5.0)
	for c in creatures:
		var away: Vector2 = (Vector2(c["p"]) - lamp_pos()).normalized()
		c["p"] = Vector2(c["p"]) + away * 130.0 * S
		c["repel"] = minf(1.0, float(c["repel"]) + 0.35)
	for s in ships:
		s["danger"] = maxf(0.0, float(s["danger"]) - 0.4)
	floater(lamp_pos() + Vector2(0, -110.0 * S), "FOGHORN!", col("accent"))

func game_button(id: String) -> bool:
	if id == "horn":
		_foghorn()
		return true
	return false

func game_press(p: Vector2) -> void:
	target_a = (p - lamp_pos()).angle()

func game_drag(p: Vector2, _rel: Vector2) -> void:
	target_a = (p - lamp_pos()).angle()

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if pressed and k == KEY_SPACE:
		_foghorn()

func game_update(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	lh_flash = maxf(0.0, lh_flash - delta * 2.2)
	horn_cd = maxf(0.0, horn_cd - delta)
	horn_ring = maxf(0.0, horn_ring - delta * 0.8)
	# beam rotation: keys nudge target, gusts shove the actual beam
	var rot: float = 0.0
	if keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
		rot -= 1.0
	if keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
		rot += 1.0
	target_a += rot * 1.9 * delta
	gust_t -= delta
	if gust_t <= 1.1 and gust_t > 0.0 and gust_warn <= 0.0:
		gust_warn = 1.1
		gust_dir = 1.0 if rng.randf() < 0.5 else -1.0
		set_hint("Storm gust incoming — hold the beam steady!")
		play_sfx("splash", 1.2)
	gust_warn = maxf(0.0, gust_warn - delta)
	if gust_t <= 0.0:
		gust = gust_dir * rng.randf_range(0.55, 0.95) * (1.0 + level * 0.08)
		gust_t = rng.randf_range(5.0, 8.5) - minf(2.0, level * 0.25)
	gust = move_toward(gust, 0.0, delta * 0.55)
	var diff: float = wrapf(target_a - beam_a, -PI, PI)
	beam_a += clampf(diff, -2.6 * delta, 2.6 * delta) + gust * delta
	# spawning
	ship_t -= delta
	if ship_t <= 0.0 and guided + ships.size() < needed:
		ship_t = maxf(2.6, 5.2 - level * 0.35) * rng.randf_range(0.8, 1.2)
		_spawn_ship()
	creature_t -= delta
	if creature_t <= 0.0:
		creature_t = maxf(3.4, 7.5 - level * 0.55) * rng.randf_range(0.8, 1.25)
		_spawn_creature()
	# ships: lit = steer true + fill ring; dark = drift + danger
	var harbor: Vector2 = harbor_pos()
	var done_ships: Array = []
	for s in ships:
		var p: Vector2 = s["p"]
		var lit: bool = _in_beam(p)
		s["lit"] = lit
		var to_harbor: Vector2 = (harbor - p).normalized()
		if lit:
			s["prog"] = minf(1.0, float(s["prog"]) + delta * 0.30)
			s["danger"] = maxf(0.0, float(s["danger"]) - delta * 0.5)
			p += to_harbor * float(s["speed"]) * 1.25 * delta
			if rng.randf() < delta * 2.0:
				burst(p + Vector2(0, 18.0 * S), Color(0.8, 0.95, 1.0, 0.8), 3, 90.0)
		else:
			s["danger"] = float(s["danger"]) + delta * 0.11
			var drift := Vector2(-to_harbor.y, to_harbor.x) * sin(float(s["seed"])) * 26.0 * S
			p += (to_harbor * float(s["speed"]) * 0.45 + drift) * delta
		p.x = clampf(p.x, 40.0 * S, W - 40.0 * S)
		p.y = clampf(p.y, top_y() + 130.0 * S, bottom_y() - 210.0 * S)
		s["p"] = p
		if float(s["prog"]) >= 1.0 and p.distance_to(harbor) < 150.0 * S:
			done_ships.append(s)
			guided += 1
			add_score(180)
			play_sfx("coin", 1.05)
			burst(harbor, col("accent"), 22, 300.0)
			floater(harbor + Vector2(0, -80.0 * S), "SHIP HOME! +180", col("accent"))
		elif p.distance_to(harbor) < 56.0 * S and float(s["prog"]) >= 0.65:
			done_ships.append(s)
			guided += 1
			add_score(120)
			play_sfx("coin", 0.95)
			floater(harbor + Vector2(0, -80.0 * S), "DOCKED! +120", col("accent"))
		elif float(s["danger"]) >= 1.0:
			done_ships.append(s)
			lh_hp -= 12.0
			lh_flash = 1.0
			add_shake(10.0)
			play_sfx("explode", 0.85)
			burst(p, Color("#ff7847"), 26, 340.0)
			floater(p, "SHIP ON THE ROCKS!", Color("#ff8a8a"))
			# a replacement ship will be spawned so the quota stays reachable
	for s in done_ships:
		ships.erase(s)
	# creatures crawl for the lighthouse; beam repels
	var done_creatures: Array = []
	var base: Vector2 = lamp_pos() + Vector2(0, 120.0 * S)
	for c in creatures:
		var p2: Vector2 = c["p"]
		var lit2: bool = _in_beam(p2)
		c["lit"] = lit2
		if lit2:
			c["repel"] = float(c["repel"]) + delta * 0.42
			p2 += (p2 - base).normalized() * 66.0 * S * delta
			if rng.randf() < delta * 6.0:
				burst(p2, Color("#b388ff"), 4, 140.0)
		else:
			c["repel"] = maxf(0.0, float(c["repel"]) - delta * 0.10)
			var wob := Vector2(sin(time * 2.0 + float(c["seed"])), cos(time * 1.7 + float(c["seed"]))) * 14.0 * S
			p2 += ((base - p2).normalized() * float(c["speed"]) + wob) * delta
		c["p"] = p2
		if float(c["repel"]) >= 1.0:
			done_creatures.append(c)
			repelled += 1
			add_score(110)
			play_sfx("match", 1.1)
			burst(p2, Color("#b388ff"), 24, 320.0)
			floater(p2, "REPELLED! +110", Color("#d1b3ff"))
		elif p2.distance_to(base) < 78.0 * S:
			done_creatures.append(c)
			lh_hp -= 15.0
			lh_flash = 1.0
			add_shake(13.0)
			play_sfx("explode", 0.8)
			burst(base, Color("#b388ff"), 30, 380.0)
			floater(base + Vector2(0, -90.0 * S), "CREATURE ATTACK! -15", Color("#ff8a8a"))
	for c in done_creatures:
		creatures.erase(c)
	if lh_hp <= 0.0:
		lh_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The lighthouse fell after guiding " + str(guided) + " ships and repelling " + str(repelled) + " creatures.")
		return
	if guided >= needed:
		add_score(int(lh_hp) * 4 + repelled * 30)
		finish_game(true, "Every ship is home safe! Lighthouse at " + str(int(lh_hp)) + "%, " + str(repelled) + " creatures repelled.")

func setup_demo() -> void:
	score = 720
	guided = 3
	repelled = 2
	lh_hp = 84.0
	beam_a = -0.85
	target_a = beam_a
	gust = 0.0
	gust_warn = 0.0
	banner_t = 0.0
	ships = [
		{"p": Vector2(W * 0.62, H * 0.30), "prog": 0.62, "danger": 0.1, "speed": 38.0 * S, "seed": 1.3, "sail": 0, "lit": true},
		{"p": Vector2(W * 0.16, H * 0.34), "prog": 0.25, "danger": 0.45, "speed": 36.0 * S, "seed": 3.9, "sail": 2, "lit": false},
		{"p": Vector2(W * 0.78, H * 0.52), "prog": 0.85, "danger": 0.0, "speed": 40.0 * S, "seed": 5.2, "sail": 1, "lit": false},
	]
	creatures = [
		{"p": Vector2(W * 0.68, H * 0.66), "repel": 0.55, "seed": 2.2, "lit": false, "speed": 32.0 * S},
		{"p": Vector2(W * 0.08, H * 0.58), "repel": 0.2, "seed": 4.4, "lit": false, "speed": 30.0 * S},
	]

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#10263f"))
	# beams
	for sgn in [1.0, -1.0]:
		var dirv: Vector2 = Vector2(cos(-0.5), sin(-0.5)) * float(sgn)
		var side := Vector2(-dirv.y, dirv.x)
		var lamp: Vector2 = c + Vector2(0, -r * 0.42)
		var pts := PackedVector2Array([lamp, lamp + dirv * r * 1.05 + side * r * 0.30, lamp + dirv * r * 1.05 - side * r * 0.30])
		draw_colored_polygon(pts, Color(1.0, 0.9, 0.45, 0.45))
	_draw_lighthouse(c + Vector2(0, r * 0.78), r * 0.62)
	_draw_ship(c + Vector2(r * 0.66, r * 0.52), r * 0.30, 0, true)
	_draw_creature(c + Vector2(-r * 0.68, r * 0.60), r * 0.30, 1.0, false)
	# waves
	for i in 3:
		var y: float = c.y + r * (0.78 + i * 0.14)
		for j in 5:
			draw_arc(Vector2(c.x - r * 0.9 + j * r * 0.45, y), r * 0.16, PI, TAU, 14, Color(0.55, 0.85, 1.0, 0.7), r * 0.045)

func _draw_lighthouse(base: Vector2, s: float) -> void:
	# rocky island
	var rock := PackedVector2Array([base + Vector2(-s * 1.25, s * 0.25), base + Vector2(-s * 0.7, -s * 0.18),
		base + Vector2(s * 0.55, -s * 0.22), base + Vector2(s * 1.2, s * 0.25)])
	draw_colored_polygon(rock, Color("#37474f"))
	draw_line(rock[1], rock[2], Color("#546e7a"), s * 0.09)
	# striped tower (tapered)
	var top: Vector2 = base + Vector2(0, -s * 2.05)
	var stripes: int = 5
	for i in stripes:
		var t0: float = float(i) / float(stripes)
		var t1: float = float(i + 1) / float(stripes)
		var w0: float = lerpf(s * 0.52, s * 0.34, t0)
		var w1: float = lerpf(s * 0.52, s * 0.34, t1)
		var y0: float = lerpf(base.y, top.y, t0)
		var y1: float = lerpf(base.y, top.y, t1)
		var colr: Color = Color("#e63946") if i % 2 == 0 else Color("#f4f7fa")
		if lh_flash > 0.0:
			colr = colr.lerp(Color("#ff5252"), lh_flash * 0.5)
		draw_colored_polygon(PackedVector2Array([Vector2(base.x - w0, y0), Vector2(base.x + w0, y0),
			Vector2(base.x + w1, y1), Vector2(base.x - w1, y1)]), colr)
	# door + windows
	rr(Rect2(base + Vector2(-s * 0.16, -s * 0.52), Vector2(s * 0.32, s * 0.52)), Color("#263238"), s * 0.14)
	for wy in [0.95, 1.45]:
		draw_circle(base + Vector2(0, -s * wy), s * 0.11, Color("#ffe27a"))
	# gallery + lamp room + roof
	rr(Rect2(top + Vector2(-s * 0.48, -s * 0.10), Vector2(s * 0.96, s * 0.16)), Color("#263238"), s * 0.05)
	rr(Rect2(top + Vector2(-s * 0.32, -s * 0.62), Vector2(s * 0.64, s * 0.54)), Color("#ffe27a"), s * 0.08, Color("#263238"), 3)
	draw_circle(top + Vector2(0, -s * 0.35), s * 0.20, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([top + Vector2(-s * 0.44, -s * 0.62), top + Vector2(s * 0.44, -s * 0.62),
		top + Vector2(0, -s * 1.02)]), Color("#c62828"))

func _draw_ship(p: Vector2, s: float, sail_idx: int, lit: bool) -> void:
	var a: float = 1.0 if lit else 0.45
	var bob: float = sin(time * 2.2 + p.x * 0.02) * s * 0.08
	var c: Vector2 = p + Vector2(0, bob)
	# hull
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 1.15, s * 0.25), c + Vector2(s * 1.25, s * 0.25),
		c + Vector2(s * 0.85, s * 0.78), c + Vector2(-s * 0.75, s * 0.78)]), Color(Color("#8d5a2b"), a))
	rr(Rect2(c + Vector2(-s * 1.15, s * 0.10), Vector2(s * 2.4, s * 0.20)), Color(Color("#a9743f"), a), s * 0.08)
	# mast + sails
	draw_line(c + Vector2(0, s * 0.2), c + Vector2(0, -s * 1.7), Color(Color("#5d3a17"), a), s * 0.11)
	var sail_cols: Array = [Color("#f4f7fa"), Color("#ff8a8a"), Color("#8ecbff"), Color("#ffe27a")]
	var sc: Color = sail_cols[sail_idx % 4]
	draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.08, -s * 1.62), c + Vector2(s * 0.08, -s * 0.25),
		c + Vector2(s * 1.0, -s * 0.25)]), Color(sc, a))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.08, -s * 1.35), c + Vector2(-s * 0.08, -s * 0.25),
		c + Vector2(-s * 0.78, -s * 0.25)]), Color(sc.darkened(0.18), a))
	# flag + lantern + wake
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.7), c + Vector2(s * 0.55, -s * 1.55), c + Vector2(0, -s * 1.4)]),
		Color(Color("#e63946"), a))
	draw_circle(c + Vector2(s * 1.05, -s * 0.05), s * 0.14, Color(1.0, 0.9, 0.45, a))
	for i in 3:
		draw_arc(c + Vector2(-s * (1.3 + i * 0.35), s * 0.72), s * 0.22, PI * 0.9, PI * 1.7, 12, Color(0.8, 0.95, 1.0, 0.5 * a), s * 0.07)

func _draw_creature(p: Vector2, s: float, seedv: float, lit: bool) -> void:
	var a: float = 1.0 if lit else 0.72
	# tentacles
	for i in 5:
		var fx: float = -0.8 + i * 0.4
		var sway: float = sin(time * 3.0 + seedv + i * 1.3) * s * 0.22
		var pts := PackedVector2Array()
		for j in 5:
			var t: float = float(j) / 4.0
			pts.append(p + Vector2(fx * s + sway * t, s * 0.35 + t * s * 0.95))
		draw_polyline(pts, Color(Color("#6a4c93"), a), s * 0.20)
		draw_circle(pts[4], s * 0.13, Color(Color("#8e6cc8"), a))
	# head dome
	draw_circle(p, s * 0.92, Color(Color("#7b5ea7"), a))
	draw_arc(p, s * 0.92, PI, TAU, 28, Color(Color("#9575c9"), a), s * 0.30)
	for o in [Vector2(-0.45, -0.55), Vector2(0.1, -0.72), Vector2(0.52, -0.4)]:
		draw_circle(p + o * s, s * 0.13, Color(1, 1, 1, 0.35 * a))
	# eyes (angry in dark, squinting in light)
	for sx in [-1.0, 1.0]:
		var eye: Vector2 = p + Vector2(sx * s * 0.36, -s * 0.12)
		draw_circle(eye, s * 0.22, Color(1, 1, 1, a))
		draw_circle(eye + Vector2(sx * s * 0.05, s * 0.04), s * 0.11, Color(Color("#1a1a2e"), a))
		if lit:
			draw_line(eye + Vector2(-s * 0.24, -s * 0.1), eye + Vector2(s * 0.24, s * 0.12), Color(Color("#4a3570"), a), s * 0.12)
		else:
			draw_line(eye + Vector2(-sx * s * 0.24, -s * 0.28), eye + Vector2(sx * s * 0.2, -s * 0.08), Color(Color("#4a3570"), a), s * 0.12)
	# mouth with teeth
	draw_arc(p + Vector2(0, s * 0.30), s * 0.38, 0.15 * PI, 0.85 * PI, 20, Color(Color("#33244d"), a), s * 0.14)
	for i in 4:
		var tx: float = p.x - s * 0.27 + i * s * 0.18
		draw_colored_polygon(PackedVector2Array([Vector2(tx, p.y + s * 0.52), Vector2(tx + s * 0.13, p.y + s * 0.52),
			Vector2(tx + s * 0.065, p.y + s * 0.74)]), Color(1, 1, 1, a))

func _ring(p: Vector2, r: float, frac: float, color: Color) -> void:
	draw_arc(p, r, 0, TAU, 40, Color(0, 0, 0, 0.4), 9.0 * S)
	if frac > 0.01:
		draw_arc(p, r, -PI / 2.0, -PI / 2.0 + TAU * clampf(frac, 0.0, 1.0), 40, color, 9.0 * S)

func game_draw() -> void:
	var lamp: Vector2 = lamp_pos()
	# sea waves
	var wr := RandomNumberGenerator.new()
	wr.seed = 7707
	for i in 34:
		var wp := Vector2(wr.randf() * W, top_y() + 150.0 * S + wr.randf() * (H - top_y() - 330.0 * S))
		var ph: float = sin(time * 1.8 + float(i) * 1.9) * 6.0 * S
		draw_arc(wp + Vector2(ph, 0), 26.0 * S, PI * 1.05, PI * 1.95, 16, Color(0.65, 0.88, 1.0, 0.30), 4.0 * S)
	# rocks near harbor
	for o in [Vector2(0.70, 0.80), Vector2(0.95, 0.70), Vector2(0.58, 0.88)]:
		var rp := Vector2(W * o.x, H * o.y)
		draw_colored_polygon(PackedVector2Array([rp + Vector2(-44, 16) * S, rp + Vector2(-16, -26) * S,
			rp + Vector2(20, -18) * S, rp + Vector2(46, 16) * S]), Color("#2e3d47"))
		draw_line(rp + Vector2(-16, -26) * S, rp + Vector2(20, -18) * S, Color("#546e7a"), 5.0 * S)
	# twin beams (under entities, over sea)
	for sgn in [1.0, -1.0]:
		var dirv: Vector2 = Vector2(cos(beam_a), sin(beam_a)) * float(sgn)
		var side := Vector2(-dirv.y, dirv.x)
		var reach: float = 860.0 * S
		var spread: float = tan(0.30) * reach
		var pts := PackedVector2Array([lamp, lamp + dirv * reach + side * spread, lamp + dirv * reach - side * spread])
		draw_colored_polygon(pts, Color(1.0, 0.90, 0.45, 0.20))
		var pts2 := PackedVector2Array([lamp, lamp + dirv * reach + side * spread * 0.45, lamp + dirv * reach - side * spread * 0.45])
		draw_colored_polygon(pts2, Color(1.0, 0.95, 0.65, 0.20))
	if horn_ring > 0.0:
		draw_arc(lamp, (1.0 - horn_ring) * 420.0 * S + 40.0 * S, 0, TAU, 56, Color(1.0, 0.9, 0.45, horn_ring * 0.7), 7.0 * S)
	# harbor dock
	var harbor: Vector2 = harbor_pos()
	rr(Rect2(harbor + Vector2(-86, 26) * S, Vector2(172, 26) * S), Color("#6d4c2f"), 8.0 * S)
	for i in 4:
		draw_line(harbor + Vector2(-70 + i * 46, 52) * S, harbor + Vector2(-70 + i * 46, 92) * S, Color("#4e342e"), 10.0 * S)
	for i in 3:
		var lp: Vector2 = harbor + Vector2(-64 + i * 64, -6) * S
		draw_line(lp + Vector2(0, 32) * S, lp, Color("#263238"), 6.0 * S)
		draw_circle(lp, 11.0 * S, Color("#ffe27a"))
		draw_circle(lp, 20.0 * S, Color(1.0, 0.9, 0.45, 0.25))
	text_center("HARBOR", harbor + Vector2(0, 78.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), 200.0 * S)
	draw_arc(harbor, 92.0 * S, 0, TAU, 44, Color(1.0, 0.9, 0.45, 0.35 + 0.2 * sin(time * 3.0)), 4.0 * S)
	# lighthouse (lamp at lamp_pos: base is 2.4*s below lamp approx)
	_draw_lighthouse(lamp + Vector2(0, 168.0 * S), 70.0 * S)
	draw_circle(lamp, 26.0 * S, Color(1.0, 0.95, 0.65, 0.55))
	# fog banks
	var fr := RandomNumberGenerator.new()
	fr.seed = 4242
	for i in 12:
		var fx: float = fmod(fr.randf() * W + time * (10.0 + i * 2.0) * S, W + 260.0 * S) - 130.0 * S
		var fy: float = top_y() + 170.0 * S + fr.randf() * (H * 0.55)
		draw_circle(Vector2(fx, fy), fr.randf_range(60.0, 110.0) * S, Color(0.85, 0.92, 1.0, 0.10))
	# ships + guide/danger rings
	for s in ships:
		var p: Vector2 = s["p"]
		_draw_ship(p, 42.0 * S, int(s["sail"]), bool(s["lit"]))
		_ring(p, 62.0 * S, float(s["prog"]), Color("#2ee66b"))
		if float(s["danger"]) > 0.25:
			_ring(p, 76.0 * S, float(s["danger"]), Color("#ff4757"))
		text_center("GUIDE" if bool(s["lit"]) else "IN FOG!", p + Vector2(0, -92.0 * S), 21.0 * S,
			Color("#2ee66b") if bool(s["lit"]) else Color("#ff8a8a"), 180.0 * S)
	for c in creatures:
		var p2: Vector2 = c["p"]
		_draw_creature(p2, 46.0 * S, float(c["seed"]), bool(c["lit"]))
		_ring(p2, 66.0 * S, float(c["repel"]), Color("#b388ff"))
		if bool(c["lit"]):
			text_center("REPELLING!", p2 + Vector2(0, -96.0 * S), 21.0 * S, Color("#d1b3ff"), 200.0 * S)
	# HUD
	hud("SCORE  " + str(score), "HOME " + str(guided) + "/" + str(needed))
	var bw: float = W - 2.0 * margin()
	var hb := Rect2(margin(), top_y() + 68.0 * S, bw, 30.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 15.0 * S)
	var hc: Color = Color("#2ee66b") if lh_hp > 45.0 else (Color("#ffb703") if lh_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * clampf(lh_hp, 0.0, 100.0) / 100.0, hb.size.y - 6.0 * S)), hc, 12.0 * S)
	text_center("LIGHTHOUSE " + str(int(lh_hp)) + "%   •   REPELLED " + str(repelled), hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	if gust_warn > 0.0:
		var arrow: String = "GUST >>>" if gust_dir > 0.0 else "<<< GUST"
		chip(Rect2(W * 0.5 - 110.0 * S, top_y() + 110.0 * S, 220.0 * S, 48.0 * S), arrow, 25.0)
	if banner_t > 0.0:
		text_center(banner, Vector2(W * 0.5, top_y() + 176.0 * S), 31.0 * S, Color.WHITE, W - 50.0 * S)
	var horn_label: String = "FOGHORN" if horn_cd <= 0.0 else "HORN " + str(int(ceil(horn_cd))) + "s"
	add_button("horn", Rect2(margin(), bottom_y() - 196.0 * S, 250.0 * S, 76.0 * S), horn_label,
		col("accent2") if horn_cd <= 0.0 else Color(0.4, 0.42, 0.48, 0.9), Color.WHITE, 29.0)
	text_right("Drag to rotate beam", Vector2(W - margin(), bottom_y() - 104.0 * S), 25.0 * S, Color(1, 1, 1, 0.8))
