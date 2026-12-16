extends "res://scripts/framework.gd"
# Samurai Blade Trials — arrows & targets fly in with a direction glyph; swipe that way to slice them.

var targets: Array = [] # {p,v,dir,kind,golden,seed,flash}
var hearts: int = 3
var sliced: int = 0
var needed: int = 24
var spawned: int = 0
var spawn_t: float = 0.0
var combo: int = 0
var best_combo: int = 0
var perfects: int = 0
var press_pos: Vector2 = Vector2.ZERO
var pressing: bool = false
var slash_dir: int = -1
var slash_t: float = 0.0
var hurt_flash: float = 0.0
var banner: String = ""
var banner_t: float = 0.0

# 8 directions: 0=right 1=down-right 2=down 3=down-left 4=left 5=up-left 6=up 7=up-right
const DIR_NAMES: Array = ["RIGHT", "DOWN-RIGHT", "DOWN", "DOWN-LEFT", "LEFT", "UP-LEFT", "UP", "UP-RIGHT"]

func config() -> Dictionary:
	return {
		"title": "Samurai Blade Trials",
		"tagline": "Read the glyph. Swipe the blade. Slice true!",
		"howto": "Arrows and training targets fly at you from every side, each marked with a direction arrow. Swipe in exactly that direction before it reaches you to slice it in two. Arrow keys plus Q E Z C diagonals work too.\n\nSlice inside the golden ring for a PERFECT cut and bonus points. A wrong-direction swipe while a target is close, or letting one hit you, costs a heart. Golden targets are worth triple.\n\nChain slices to build your combo multiplier. Targets come faster and thicker every level — slice the full quota to pass the trial!",
		"seed": 8010, "sfx_base": 349.2,
		"music_notes": [349.2, 440.0, 523.3, 698.5, 523.3, 440.0],
		"palette": {"bg_top": Color("#1a2e4a"), "bg_bottom": Color("#5c2e3e"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#14213a")},
		"over_demo": "The trial ends — but a true blade rises again. Watch the glyph, swipe clean!",
	}

func center() -> Vector2:
	return Vector2(W * 0.5, H * 0.52)

func ring_r() -> float:
	return 205.0 * S

func dir_vec(d: int) -> Vector2:
	var a: float = float(d) * PI / 4.0
	return Vector2(cos(a), sin(a))

func game_start() -> void:
	needed = 18 + level * 6
	sliced = 0
	spawned = 0
	hearts = 3
	combo = 0
	best_combo = 0
	perfects = 0
	targets.clear()
	pressing = false
	slash_dir = -1
	slash_t = 0.0
	hurt_flash = 0.0
	spawn_t = 0.9
	banner = "LEVEL " + str(level) + " — SLICE " + str(needed) + "!"
	banner_t = 2.2
	set_hint("Swipe in the direction of the arrow glyph!")

func _spawn_target() -> void:
	var golden: bool = spawned >= 5 and rng.randf() < 0.09
	var kind: int = rng.randi_range(0, 2) # 0 arrow 1 bamboo 2 lantern
	if golden:
		kind = 2
	# spawn on a ring around the samurai, fly at the center
	var a: float = rng.randf() * TAU
	var start: Vector2 = center() + Vector2(cos(a), sin(a)) * 640.0 * S
	start.x = clampf(start.x, 46.0 * S, W - 46.0 * S)
	start.y = clampf(start.y, top_y() + 150.0 * S, bottom_y() - 230.0 * S)
	var speed: float = (150.0 + level * 22.0 + rng.randf_range(0.0, 45.0)) * S
	if kind == 0:
		speed *= 1.22 # arrows are quick
	if golden:
		speed *= 1.12
	var vel: Vector2 = (center() - start).normalized() * speed
	# glyph direction: any of 8 (diagonals unlock from level 1, weighted in later)
	var d: int
	if level <= 1 and rng.randf() < 0.62:
		d = [0, 2, 4, 6][rng.randi_range(0, 3)]
	else:
		d = rng.randi_range(0, 7)
	targets.append({"p": start, "v": vel, "dir": d, "kind": kind, "golden": golden,
		"seed": rng.randf() * TAU, "flash": 0.0})
	spawned += 1
	play_sfx("shoot", 0.65)

func _classify(vec: Vector2) -> int:
	var a: float = vec.angle() # -PI..PI, 0 = right, PI/2 = down
	var idx: int = int(round(a / (PI / 4.0))) % 8
	if idx < 0:
		idx += 8
	return idx

func _swipe(d: int) -> void:
	slash_dir = d
	slash_t = 0.30
	play_sfx("shoot", 1.5)
	# nearest target matching the swipe direction
	var best_t: Dictionary = {}
	var best_dist: float = 99999.0
	var closest: Dictionary = {}
	var closest_dist: float = 99999.0
	for t in targets:
		var dist: float = Vector2(t["p"]).distance_to(center())
		if dist < closest_dist:
			closest_dist = dist
			closest = t
		if int(t["dir"]) == d and dist < best_dist:
			best_dist = dist
			best_t = t
	if not best_t.is_empty():
		_slice(best_t, best_dist)
	elif not closest.is_empty() and closest_dist < ring_r() + 85.0 * S:
		# wrong direction with a target in striking range: it gets through
		combo = 0
		hearts -= 1
		hurt_flash = 1.0
		add_shake(12.0)
		play_sfx("explode", 1.0)
		burst(center(), Color("#ff7847"), 24, 340.0)
		floater(center() + Vector2(0, -170.0 * S), "WRONG WAY! Needed " + str(DIR_NAMES[int(closest["dir"])]), Color("#ff8a8a"))
		targets.erase(closest)
		_check_hearts()
	else:
		floater(center() + dir_vec(d) * 150.0 * S, str(DIR_NAMES[d]), Color(1, 1, 1, 0.75))

func _slice(t: Dictionary, dist: float) -> void:
	targets.erase(t)
	sliced += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	var p: Vector2 = t["p"]
	var perfect: bool = absf(dist - ring_r()) < 62.0 * S
	var base_pts: int = 60
	if int(t["kind"]) == 0:
		base_pts = 80
	if bool(t["golden"]):
		base_pts = 220
	var pts: int = base_pts + combo * 6
	if perfect:
		perfects += 1
		pts += 70
	add_score(pts)
	play_sfx("match", 1.35 if perfect else 1.05)
	# two halves fly apart along the slash
	var side := Vector2(-dir_vec(slash_dir).y, dir_vec(slash_dir).x)
	burst(p + side * 26.0 * S, Color("#ffd60a") if bool(t["golden"]) else Color("#f4f7fa"), 14, 300.0)
	burst(p - side * 26.0 * S, col("accent"), 12, 260.0)
	floater(p, ("PERFECT! +" if perfect else "+") + str(pts) + ("  x" + str(combo) if combo >= 3 else ""),
		col("accent2") if perfect else Color.WHITE)
	if sliced >= needed:
		add_score(hearts * 150 + best_combo * 20 + perfects * 25)
		finish_game(true, "Trial passed! " + str(sliced) + " sliced, best combo x" + str(best_combo) + ", " + str(perfects) + " perfect cuts.")

func _check_hearts() -> void:
	if hearts <= 0:
		hearts = 0
		add_shake(18.0)
		finish_game(false, "You sliced " + str(sliced) + " of " + str(needed) + " with a best combo of x" + str(best_combo) + ". The dojo awaits your return.")

func game_press(p: Vector2) -> void:
	press_pos = p
	pressing = true

func game_drag(p: Vector2, _rel: Vector2) -> void:
	if pressing and p.distance_to(press_pos) > 64.0 * S:
		_swipe(_classify(p - press_pos))
		pressing = false

func game_release(p: Vector2) -> void:
	if pressing and p.distance_to(press_pos) > 42.0 * S:
		_swipe(_classify(p - press_pos))
	pressing = false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_RIGHT, KEY_D:
			_swipe(0)
		KEY_DOWN, KEY_S:
			_swipe(2)
		KEY_LEFT, KEY_A:
			_swipe(4)
		KEY_UP, KEY_W:
			_swipe(6)
		KEY_E:
			_swipe(7)
		KEY_Q:
			_swipe(5)
		KEY_Z:
			_swipe(3)
		KEY_C:
			_swipe(1)

func game_update(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	slash_t = maxf(0.0, slash_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 2.0)
	spawn_t -= delta
	if spawn_t <= 0.0 and sliced + targets.size() < needed:
		spawn_t = maxf(0.62, 1.55 - level * 0.16) * rng.randf_range(0.75, 1.2)
		_spawn_target()
		if level >= 3 and rng.randf() < 0.20 and sliced + targets.size() < needed:
			_spawn_target() # doubles!
	var arrived: Array = []
	for t in targets:
		t["flash"] = maxf(0.0, float(t["flash"]) - delta * 4.0)
		t["p"] = Vector2(t["p"]) + Vector2(t["v"]) * delta
		if Vector2(t["p"]).distance_to(center()) < 74.0 * S:
			arrived.append(t)
	for t in arrived:
		targets.erase(t)
		combo = 0
		hearts -= 1
		hurt_flash = 1.0
		add_shake(13.0)
		play_sfx("explode", 0.9)
		burst(center(), Color("#ff7847"), 26, 360.0)
		floater(center() + Vector2(0, -170.0 * S), "IT HIT YOU! " + str(maxi(hearts, 0)) + " hearts left", Color("#ff8a8a"))
		_check_hearts()
		if hearts <= 0:
			return

func setup_demo() -> void:
	score = 1480
	sliced = 11
	spawned = 15
	hearts = 3
	combo = 6
	best_combo = 6
	perfects = 3
	banner_t = 0.0
	slash_dir = 7
	slash_t = 0.28
	targets = [
		{"p": center() + Vector2(-250, -300) * S, "v": Vector2(95, 115) * S, "dir": 7, "kind": 0, "golden": false, "seed": 1.0, "flash": 0.0},
		{"p": center() + Vector2(290, -210) * S, "v": Vector2(-120, 88) * S, "dir": 4, "kind": 1, "golden": false, "seed": 2.6, "flash": 0.0},
		{"p": center() + Vector2(-300, 190) * S, "v": Vector2(128, -80) * S, "dir": 1, "kind": 2, "golden": true, "seed": 4.1, "flash": 0.0},
		{"p": center() + Vector2(210, 300) * S, "v": Vector2(-82, -118) * S, "dir": 6, "kind": 1, "golden": false, "seed": 5.5, "flash": 0.0},
	]

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#22365c"))
	# torii gate
	for sx in [-0.72, 0.72]:
		rr(Rect2(c + Vector2(sx * r - r * 0.09, -r * 0.55), Vector2(r * 0.18, r * 1.35)), Color("#c62828"), r * 0.05)
	rr(Rect2(c + Vector2(-r * 1.0, -r * 0.88), Vector2(r * 2.0, r * 0.20)), Color("#e63946"), r * 0.07)
	rr(Rect2(c + Vector2(-r * 0.85, -r * 0.42), Vector2(r * 1.7, r * 0.15)), Color("#c62828"), r * 0.05)
	_draw_samurai(c + Vector2(0, r * 0.78), r * 0.55, 7, 0.3)
	_draw_arrow_target(c + Vector2(-r * 0.78, -r * 0.18), r * 0.24, 0, 2.2)
	_draw_bamboo_target(c + Vector2(r * 0.80, -r * 0.05), r * 0.24, 4)
	_draw_glyph(c + Vector2(-r * 0.55, r * 0.55), r * 0.20, 7, Color("#ffd60a"))

func _draw_glyph(p: Vector2, r: float, d: int, color: Color) -> void:
	# bold direction arrow drawn from lines (font-independent)
	draw_circle(p, r * 1.28, Color(0, 0, 0, 0.55))
	draw_arc(p, r * 1.28, 0, TAU, 36, color, r * 0.14)
	var v: Vector2 = dir_vec(d)
	var side := Vector2(-v.y, v.x)
	var tip: Vector2 = p + v * r * 0.92
	var tail: Vector2 = p - v * r * 0.78
	draw_line(tail, tip, color, r * 0.34)
	draw_colored_polygon(PackedVector2Array([tip + v * r * 0.22, tip - v * r * 0.42 + side * r * 0.48,
		tip - v * r * 0.42 - side * r * 0.48]), color)

func _draw_arrow_target(p: Vector2, r: float, d: int, seedv: float) -> void:
	# flying arrow pointing at the samurai, glyph badge beside it
	var to_c: Vector2 = (center() - p).normalized()
	var side := Vector2(-to_c.y, to_c.x)
	var tip: Vector2 = p + to_c * r * 1.5
	var tail: Vector2 = p - to_c * r * 1.5
	draw_line(tail, tip, Color("#a9743f"), r * 0.20)
	draw_colored_polygon(PackedVector2Array([tip + to_c * r * 0.55, tip + side * r * 0.34, tip - side * r * 0.34]), Color("#cfd8dc"))
	for sgn in [1.0, -1.0]:
		draw_colored_polygon(PackedVector2Array([tail, tail - to_c * r * 0.75 + side * sgn * r * 0.62,
			tail + to_c * r * 0.55 + side * sgn * r * 0.18]), col("accent"))
	_draw_glyph(p + side * r * 1.55 + Vector2(0, -r * 0.4), r * 0.78, d, col("accent2"))

func _draw_bamboo_target(p: Vector2, r: float, d: int) -> void:
	# bundle of bamboo stalks tied with rope
	for i in 3:
		var off: Vector2 = Vector2((i - 1) * r * 0.52, (i % 2) * r * 0.16)
		rr(Rect2(p + off + Vector2(-r * 0.24, -r * 1.15), Vector2(r * 0.48, r * 2.3)), Color("#43a047"), r * 0.20, Color("#2e7d32"), 2)
		for j in 3:
			draw_line(p + off + Vector2(-r * 0.24, -r * 0.55 + j * r * 0.6), p + off + Vector2(r * 0.24, -r * 0.55 + j * r * 0.6), Color("#2e7d32"), r * 0.10)
		draw_circle(p + off + Vector2(0, -r * 1.15), r * 0.20, Color("#a5d6a7"))
	rr(Rect2(p + Vector2(-r * 0.95, -r * 0.22), Vector2(r * 1.9, r * 0.44)), Color("#8d5a2b"), r * 0.16)
	_draw_glyph(p + Vector2(0, -r * 1.95), r * 0.80, d, col("accent2"))

func _draw_lantern_target(p: Vector2, r: float, d: int, golden: bool) -> void:
	var body: Color = Color("#ffd60a") if golden else Color("#ff8a3d")
	draw_circle(p, r * 1.6, Color(body, 0.25 + 0.1 * sin(time * 6.0 + p.x)))
	draw_circle(p, r, body)
	for fx in [-0.6, -0.3, 0.0, 0.3, 0.6]:
		var hh: float = r * sqrt(maxf(0.05, 1.0 - fx * fx))
		draw_line(p + Vector2(fx * r, -hh), p + Vector2(fx * r, hh), body.darkened(0.3), r * 0.09)
	rr(Rect2(p + Vector2(-r * 0.42, -r * 1.16), Vector2(r * 0.84, r * 0.26)), Color("#6d4c2f"), r * 0.08)
	rr(Rect2(p + Vector2(-r * 0.42, r * 0.90), Vector2(r * 0.84, r * 0.26)), Color("#6d4c2f"), r * 0.08)
	if golden:
		draw_arc(p, r * 1.22, time * 3.0, time * 3.0 + TAU * 0.75, 36, Color(1.0, 0.84, 0.0, 0.85), r * 0.12)
		text_center("★", p, r * 1.05, Color("#8a5a00"), r * 1.8)
	_draw_glyph(p + Vector2(0, -r * 2.0), r * 0.80, d, col("accent2"))

func _draw_samurai(feet: Vector2, s: float, slash: int, slash_amt: float) -> void:
	var hip: Vector2 = feet + Vector2(0, -s * 1.0)
	var chest: Vector2 = feet + Vector2(0, -s * 1.78)
	var head: Vector2 = feet + Vector2(0, -s * 2.30)
	var robe: Color = Color("#283593").lerp(Color("#ff5252"), hurt_flash * 0.55)
	# shadow + hakama (wide trousers)
	draw_circle(feet + Vector2(0, s * 0.06), s * 1.05, Color(0, 0, 0, 0.32))
	for sgn in [1.0, -1.0]:
		var foot: Vector2 = feet + Vector2(sgn * s * 0.62, 0)
		draw_colored_polygon(PackedVector2Array([hip + Vector2(sgn * s * 0.14, 0), hip + Vector2(sgn * s * 0.62, s * 0.18),
			foot + Vector2(sgn * s * 0.30, 0), foot + Vector2(-sgn * s * 0.24, 0)]), Color("#37474f"))
		rr(Rect2(foot + Vector2(-s * 0.20, -s * 0.13), Vector2(s * 0.52, s * 0.15)), Color("#263238"), s * 0.06)
	# torso robe with crossed collar + belt + crest
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-s * 0.52, s * 0.12), hip + Vector2(s * 0.52, s * 0.12),
		chest + Vector2(s * 0.58, -s * 0.38), chest + Vector2(-s * 0.58, -s * 0.38)]), robe)
	draw_colored_polygon(PackedVector2Array([chest + Vector2(-s * 0.30, -s * 0.40), chest + Vector2(s * 0.30, -s * 0.40),
		chest + Vector2(0, s * 0.28)]), Color("#f4f7fa"))
	draw_line(chest + Vector2(-s * 0.30, -s * 0.40), chest + Vector2(s * 0.18, s * 0.30), robe.darkened(0.25), s * 0.16)
	rr(Rect2(hip + Vector2(-s * 0.54, -s * 0.16), Vector2(s * 1.08, s * 0.30)), Color("#c62828"), s * 0.08)
	draw_circle(chest + Vector2(-s * 0.36, -s * 0.12), s * 0.13, Color("#ffd60a"))
	# scabbard at hip
	draw_line(hip + Vector2(-s * 0.3, 0), hip + Vector2(-s * 1.05, s * 0.42), Color("#263238"), s * 0.20)
	# arms + katana: idle guard, or sweeping slash arc in swipe direction
	var shoulder_r: Vector2 = chest + Vector2(s * 0.5, -s * 0.28)
	var shoulder_l: Vector2 = chest + Vector2(-s * 0.5, -s * 0.28)
	var hand: Vector2
	var tip: Vector2
	if slash >= 0 and slash_amt > 0.0:
		var v: Vector2 = dir_vec(slash)
		var sweep: float = (0.30 - slash_amt) / 0.30 # 0..1 through the swing
		var a: float = v.angle() - 0.85 + sweep * 1.7
		hand = chest + Vector2(cos(a), sin(a)) * s * 0.95
		tip = chest + Vector2(cos(a), sin(a)) * s * 2.45
		draw_arc(chest, s * 1.95, v.angle() - 0.9, v.angle() + 0.9, 36, Color(1, 1, 1, 0.55 * slash_amt / 0.30), s * 0.34)
		draw_arc(chest, s * 2.35, v.angle() - 0.75, v.angle() + 0.75, 36, Color(col("accent2"), 0.5 * slash_amt / 0.30), s * 0.16)
	else:
		var bob: float = sin(time * 2.4) * s * 0.05
		hand = chest + Vector2(s * 0.72, s * 0.30 + bob)
		tip = hand + Vector2(s * 1.15, -s * 1.05)
	draw_line(shoulder_r, hand, robe, s * 0.36)
	draw_line(shoulder_l, hand.lerp(chest, 0.35) + Vector2(0, s * 0.3), robe.darkened(0.12), s * 0.34)
	draw_circle(hand, s * 0.18, Color("#f2c49b"))
	draw_line(hand, tip, Color("#eceff1"), s * 0.14)
	draw_line(hand, hand.lerp(tip, 0.85), Color("#b0bec5"), s * 0.06)
	var gd: Vector2 = (tip - hand).normalized()
	var gs := Vector2(-gd.y, gd.x)
	draw_line(hand - gs * s * 0.24, hand + gs * s * 0.24, Color("#ffd60a"), s * 0.11)
	# head: topknot, stern face, headband
	draw_circle(head, s * 0.42, Color("#f2c49b"))
	draw_arc(head, s * 0.42, PI * 1.02, PI * 1.98, 24, Color("#263238"), s * 0.34)
	draw_line(head + Vector2(0, -s * 0.42), head + Vector2(s * 0.16, -s * 0.78), Color("#263238"), s * 0.20)
	draw_circle(head + Vector2(s * 0.18, -s * 0.80), s * 0.13, Color("#263238"))
	rr(Rect2(head + Vector2(-s * 0.44, -s * 0.34), Vector2(s * 0.88, s * 0.22)), col("accent"), s * 0.09)
	draw_circle(head + Vector2(0, -s * 0.23), s * 0.10, Color.WHITE)
	for sx in [-1.0, 1.0]:
		draw_circle(head + Vector2(sx * s * 0.17, s * 0.02), s * 0.065, Color("#263238"))
		draw_line(head + Vector2(sx * s * 0.05, -s * 0.10), head + Vector2(sx * s * 0.30, -s * 0.04), Color("#263238"), s * 0.08)
	draw_line(head + Vector2(-s * 0.14, s * 0.28), head + Vector2(s * 0.14, s * 0.28), Color("#8d5a2b"), s * 0.08)

func game_draw() -> void:
	var c: Vector2 = center()
	# dojo garden: bamboo grove sides, torii behind, stone ground
	for side_x in [36.0, 86.0, W - 86.0 * S, W - 36.0 * S]:
		var bx: float = side_x * S if side_x < 200.0 else side_x
		var by: float = top_y() + 120.0 * S
		while by < bottom_y() - 160.0 * S:
			rr(Rect2(bx - 13.0 * S, by, 26.0 * S, 92.0 * S), Color("#2e7d32"), 10.0 * S)
			draw_line(Vector2(bx - 13.0 * S, by + 90.0 * S), Vector2(bx + 13.0 * S, by + 90.0 * S), Color("#1b5e20"), 5.0 * S)
			by += 96.0 * S
		for i in 4:
			var ly: float = top_y() + (170.0 + i * 190.0) * S
			draw_colored_polygon(PackedVector2Array([Vector2(bx, ly), Vector2(bx + (44.0 if bx < W / 2.0 else -44.0) * S, ly - 22.0 * S),
				Vector2(bx + (12.0 if bx < W / 2.0 else -12.0) * S, ly + 14.0 * S)]), Color("#43a047"))
	# torii silhouette
	for sx in [-1.0, 1.0]:
		rr(Rect2(c + Vector2(sx * 250.0 * S - 17.0 * S, -330.0 * S), Vector2(34, 470) * S), Color(0.55, 0.12, 0.14, 0.75), 8.0 * S)
	rr(Rect2(c + Vector2(-330, -392) * S, Vector2(660, 42) * S), Color(0.65, 0.14, 0.16, 0.85), 14.0 * S)
	rr(Rect2(c + Vector2(-285, -298) * S, Vector2(570, 30) * S), Color(0.55, 0.12, 0.14, 0.8), 10.0 * S)
	# falling petals
	var pr := RandomNumberGenerator.new()
	pr.seed = 8010
	for i in 22:
		var px0: float = fmod(pr.randf() * W + time * (24.0 + i * 3.0) * S, W)
		var py0: float = top_y() + 130.0 * S + fmod(pr.randf() * H * 0.7 + time * (36.0 + i * 2.0) * S, H * 0.72)
		draw_circle(Vector2(px0, py0), 6.0 * S, Color(1.0, 0.72, 0.82, 0.55))
	# stone circle + perfect ring
	draw_circle(c + Vector2(0, 150.0 * S), 235.0 * S, Color(0, 0, 0, 0.22))
	draw_arc(c + Vector2(0, 150.0 * S), 235.0 * S, 0, TAU, 56, Color(1, 1, 1, 0.18), 5.0 * S)
	draw_arc(c, ring_r(), 0, TAU, 64, Color(1.0, 0.84, 0.0, 0.55 + 0.25 * sin(time * 4.0)), 6.0 * S)
	draw_arc(c, ring_r() - 62.0 * S, 0, TAU, 56, Color(1, 1, 1, 0.16), 3.0 * S)
	draw_arc(c, ring_r() + 62.0 * S, 0, TAU, 56, Color(1, 1, 1, 0.16), 3.0 * S)
	text_center("PERFECT RING", c + Vector2(0, -ring_r() - 26.0 * S), 21.0 * S, Color(1.0, 0.84, 0.0, 0.85), 260.0 * S)
	if hurt_flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.2, 0.15, hurt_flash * 0.16))
	# targets (warning pulse when close)
	for t in targets:
		var p: Vector2 = t["p"]
		var dist: float = p.distance_to(c)
		if dist < ring_r() + 90.0 * S:
			draw_arc(p, 58.0 * S + sin(time * 12.0) * 6.0 * S, 0, TAU, 36, Color(1.0, 0.3, 0.25, 0.75), 5.0 * S)
		match int(t["kind"]):
			0:
				_draw_arrow_target(p, 34.0 * S, int(t["dir"]), float(t["seed"]))
			1:
				_draw_bamboo_target(p, 36.0 * S, int(t["dir"]))
			_:
				_draw_lantern_target(p, 38.0 * S, int(t["dir"]), bool(t["golden"]))
	# samurai
	_draw_samurai(c + Vector2(0, 150.0 * S), 78.0 * S, slash_dir, slash_t)
	# HUD
	hud("SCORE  " + str(score), "SLICED " + str(sliced) + "/" + str(needed))
	for i in 3:
		var hx: float = margin() + 26.0 * S + i * 48.0 * S
		var hc: Color = Color("#ff4757") if i < hearts else Color(0, 0, 0, 0.4)
		draw_circle(Vector2(hx - 10.0 * S, top_y() + 84.0 * S), 12.0 * S, hc)
		draw_circle(Vector2(hx + 10.0 * S, top_y() + 84.0 * S), 12.0 * S, hc)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 21.0 * S, top_y() + 88.0 * S), Vector2(hx + 21.0 * S, top_y() + 88.0 * S),
			Vector2(hx, top_y() + 116.0 * S)]), hc)
	if combo >= 2:
		chip(Rect2(W - margin() - 210.0 * S, top_y() + 68.0 * S, 210.0 * S, 50.0 * S), "COMBO x" + str(combo), 25.0)
	text_right("Perfects " + str(perfects), Vector2(W - margin(), top_y() + 140.0 * S), 24.0 * S, Color(1, 1, 1, 0.9))
	if banner_t > 0.0:
		text_center(banner, Vector2(W * 0.5, top_y() + 168.0 * S), 36.0 * S, Color.WHITE, W - 60.0 * S)
	# 8-direction compass reminder above hint area
	var comp: Vector2 = Vector2(W * 0.5, bottom_y() - 168.0 * S)
	for d in 8:
		var gp: Vector2 = comp + dir_vec(d) * 58.0 * S
		var hot: bool = slash_t > 0.0 and d == slash_dir
		_draw_glyph(gp, 21.0 * S, d, col("accent2") if hot else Color(1, 1, 1, 0.55))
	text_center("SWIPE", comp, 20.0 * S, Color(1, 1, 1, 0.8), 110.0 * S)
