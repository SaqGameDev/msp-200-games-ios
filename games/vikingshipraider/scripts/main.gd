extends "res://scripts/framework.gd"
# Viking Ship Raider — steer a longship down a fjord, haul loot, shield arrow volleys.

var ship_y: float = 0.0
var ship_vy: float = 0.0
var target_y: float = -1.0
var hull: float = 100.0
var loot: int = 0
var loot_goal: int = 8
var dist_m: float = 0.0
var dist_goal: float = 900.0
var scroll: float = 0.0
var shield_t: float = 0.0
var shield_cd: float = 0.0
var invuln_t: float = 0.0
var spawn_t: float = 0.0
var tower_t: float = 0.0
var entities: Array = [] # {p,r,kind,seed} kind: rock/islet/chest/gem/boat
var arrows: Array = [] # {p,v}
var towers: Array = [] # {x,side,phase,t} phase 0 approach 1 telegraph 2 fired
var keys_held: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Viking Ship Raider",
		"tagline": "Row the fjord, grab the loot, shield the arrows!",
		"howto": "Drag up and down (or use the ▲ ▼ keys) to steer your longship through the fjord. Sail over loot chests and gems to haul them aboard, and ram the little rival boats for bonus points.\n\nWatch the shore towers: when one flashes and aims, an arrow volley is coming! Tap the SHIELD button (or SPACE) to raise your shield and block the arrows. Rocks and unblocked arrows damage your hull.\n\nFill the loot quota and sail the full distance before your hull gives out. The current runs faster on every level!",
		"seed": 8111, "sfx_base": 330.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 293.7, 246.9],
		"palette": {"bg_top": Color("#123a5c"), "bg_bottom": Color("#0a6e7e"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#0d2b3e")},
		"over_demo": "The longship limped home with its loot. The fjord keeps the rest — this time.",
	}

func ship_x() -> float:
	return W * 0.27

func water_top() -> float:
	return top_y() + 96.0 * S

func water_bot() -> float:
	return bottom_y() - 74.0 * S

func speed() -> float:
	return (255.0 + level * 28.0) * S

func game_start() -> void:
	ship_y = (water_top() + water_bot()) * 0.5
	ship_vy = 0.0
	target_y = -1.0
	hull = 100.0
	loot = 0
	loot_goal = 6 + level * 2
	dist_m = 0.0
	dist_goal = 700.0 + level * 220.0
	scroll = 0.0
	shield_t = 0.0
	shield_cd = 0.0
	invuln_t = 0.0
	spawn_t = 0.5
	tower_t = 3.2
	entities.clear()
	arrows.clear()
	towers.clear()
	keys_held.clear()
	set_hint("Drag to steer — grab loot, dodge rocks!")

func _spawn_entity() -> void:
	var roll := rng.randf()
	var kind := "rock"
	if roll < 0.30:
		kind = "chest"
	elif roll < 0.44:
		kind = "gem"
	elif roll < 0.56:
		kind = "boat"
	elif roll < 0.68:
		kind = "islet"
	var r := 34.0 * S
	if kind == "chest":
		r = 30.0 * S
	elif kind == "gem":
		r = 22.0 * S
	elif kind == "boat":
		r = 42.0 * S
	elif kind == "islet":
		r = rng.randf_range(52.0, 72.0) * S
	else:
		r = rng.randf_range(30.0, 48.0) * S
	var y := rng.randf_range(water_top() + r * 0.7, water_bot() - r * 0.7)
	entities.append({"p": Vector2(W + 90.0 * S, y), "r": r, "kind": kind, "seed": rng.randf() * TAU})

func _raise_shield() -> void:
	if shield_cd <= 0.0 and shield_t <= 0.0:
		shield_t = 1.15
		shield_cd = 3.4
		play_sfx("bounce", 0.75)
		floater(Vector2(ship_x(), ship_y - 92.0 * S), "SHIELD UP!", col("accent2"))

func _damage(amount: float, at: Vector2, msg: String) -> void:
	if invuln_t > 0.0:
		return
	hull -= amount
	invuln_t = 0.9
	add_shake(11.0)
	play_sfx("hit", 0.8)
	burst(at, Color("#ff8a5c"), 18, 300.0)
	floater(at + Vector2(0, -46.0 * S), msg, Color("#ff9a9a"))

func game_update(delta: float) -> void:
	var sp := speed()
	scroll += sp * delta
	dist_m += sp * delta / (46.0 * S)
	shield_t = maxf(0.0, shield_t - delta)
	shield_cd = maxf(0.0, shield_cd - delta)
	invuln_t = maxf(0.0, invuln_t - delta)
	# steering: keys give velocity, drag gives a target lane
	var kv := 0.0
	if keys_held.get(KEY_UP, false) or keys_held.get(KEY_W, false):
		kv -= 1.0
	if keys_held.get(KEY_DOWN, false) or keys_held.get(KEY_S, false):
		kv += 1.0
	if kv != 0.0:
		target_y = -1.0
		ship_vy = lerpf(ship_vy, kv * 430.0 * S, clampf(delta * 7.0, 0.0, 1.0))
	elif target_y >= 0.0:
		ship_vy = clampf((target_y - ship_y) * 6.5, -520.0 * S, 520.0 * S)
	else:
		ship_vy = lerpf(ship_vy, 0.0, clampf(delta * 4.0, 0.0, 1.0))
	ship_y = clampf(ship_y + ship_vy * delta, water_top() + 34.0 * S, water_bot() - 34.0 * S)
	if int(time * 9.0) % 3 == 0:
		burst(Vector2(ship_x() - 96.0 * S, ship_y + 26.0 * S), Color(1, 1, 1, 0.7), 1, 60.0)
	# spawning
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.62, 1.25 - level * 0.08) * rng.randf_range(0.8, 1.25)
		_spawn_entity()
	tower_t -= delta
	if tower_t <= 0.0:
		tower_t = maxf(3.4, 6.2 - level * 0.45) * rng.randf_range(0.85, 1.2)
		towers.append({"x": W + 70.0 * S, "side": 1 if rng.randf() < 0.5 else -1, "phase": 0, "t": 0.0})
	# entities drift past and collide
	var ship_p := Vector2(ship_x(), ship_y)
	var dead: Array = []
	for e in entities:
		var p: Vector2 = e["p"]
		p.x -= sp * delta
		if str(e["kind"]) == "boat":
			p.y += sin(time * 2.2 + float(e["seed"])) * 16.0 * S * delta
		e["p"] = p
		if p.x < -120.0 * S:
			dead.append(e)
			continue
		var d := p.distance_to(ship_p)
		var kind := str(e["kind"])
		if kind == "chest" or kind == "gem":
			if d < float(e["r"]) + 52.0 * S:
				dead.append(e)
				loot += 1
				var pts := 120 if kind == "chest" else 80
				add_score(pts)
				play_sfx("coin", 1.1 if kind == "chest" else 1.35)
				burst(p, col("accent2"), 16, 260.0)
				floater(p, "+" + str(pts) + "  LOOT " + str(loot) + "/" + str(loot_goal), col("accent2"))
		elif kind == "boat":
			if d < float(e["r"]) + 46.0 * S:
				dead.append(e)
				add_score(90)
				play_sfx("explode", 1.35)
				add_shake(5.0)
				burst(p, Color("#c98a4b"), 22, 330.0)
				floater(p, "RAMMED! +90", Color.WHITE)
		else:
			if d < float(e["r"]) * 0.82 + 40.0 * S:
				_damage(17.0, p, "HULL -17")
				ship_y = clampf(ship_y + (60.0 * S if ship_y < p.y else -60.0 * S), water_top() + 34.0 * S, water_bot() - 34.0 * S)
	for e in dead:
		entities.erase(e)
	# towers: approach, telegraph, volley
	var dead_t: Array = []
	for t in towers:
		t["x"] = float(t["x"]) - sp * delta
		var phase := int(t["phase"])
		if phase == 0 and float(t["x"]) < W * 0.86:
			t["phase"] = 1
			t["t"] = 0.85
			play_sfx("pop", 0.7)
		elif phase == 1:
			t["t"] = float(t["t"]) - delta
			if float(t["t"]) <= 0.0:
				t["phase"] = 2
				var from := Vector2(float(t["x"]), water_top() - 40.0 * S if int(t["side"]) < 0 else water_bot() + 40.0 * S)
				for i in 3:
					var aim := ship_p + Vector2(rng.randf_range(-30.0, 30.0), (i - 1) * 54.0 * S + ship_vy * 0.35)
					var v := (aim - from).normalized() * (560.0 + level * 26.0) * S
					arrows.append({"p": from, "v": v})
				play_sfx("shoot", 1.3)
		if float(t["x"]) < -90.0 * S:
			dead_t.append(t)
	for t in dead_t:
		towers.erase(t)
	# arrows
	var dead_a: Array = []
	for a in arrows:
		var p: Vector2 = a["p"]
		p += Vector2(a["v"]) * delta
		a["p"] = p
		if p.x < -60.0 * S or p.y < -60.0 * S or p.y > H + 60.0 * S:
			dead_a.append(a)
		elif p.distance_to(ship_p) < 58.0 * S:
			dead_a.append(a)
			if shield_t > 0.0:
				add_score(25)
				play_sfx("bounce", 1.4)
				burst(p, col("accent2"), 10, 220.0)
				floater(p, "BLOCKED +25", col("accent2"))
			else:
				_damage(11.0, p, "ARROW! -11")
	for a in dead_a:
		arrows.erase(a)
	if hull <= 0.0:
		hull = 0.0
		add_shake(18.0)
		play_sfx("splash", 0.8)
		finish_game(false, "The longship broke up after " + str(int(dist_m)) + " m with " + str(loot) + " loot aboard. The skalds will sing anyway.")
		return
	if loot >= loot_goal and dist_m >= dist_goal:
		add_score(int(hull) * 5 + 300)
		finish_game(true, "Home with " + str(loot) + " chests of loot and " + str(int(hull)) + "% hull to spare. A raid worthy of song!")

func game_press(p: Vector2) -> void:
	target_y = clampf(p.y, water_top() + 34.0 * S, water_bot() - 34.0 * S)

func game_drag(p: Vector2, _rel: Vector2) -> void:
	target_y = clampf(p.y, water_top() + 34.0 * S, water_bot() - 34.0 * S)

func game_release(_p: Vector2) -> void:
	pass

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if pressed and k == KEY_SPACE:
		_raise_shield()

func game_button(id: String) -> bool:
	if id == "shield" and state == State.PLAY:
		_raise_shield()
		return true
	return false

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0d3a52"))
	for i in 4:
		var wy := c.y + r * (0.42 + i * 0.17)
		draw_arc(Vector2(c.x - r * 0.55, wy), r * 0.30, PI * 1.05, PI * 1.95, 20, Color(0.55, 0.9, 1.0, 0.8), r * 0.055)
		draw_arc(Vector2(c.x + r * 0.25, wy), r * 0.34, PI * 1.05, PI * 1.95, 20, Color(0.55, 0.9, 1.0, 0.8), r * 0.055)
	_draw_ship(c + Vector2(0, r * 0.30), r / 95.0, 0.0, false)
	draw_circle(c + Vector2(r * 0.72, -r * 0.72), r * 0.17, col("accent2"))
	draw_circle(c + Vector2(r * 0.72, -r * 0.72), r * 0.11, Color("#fff3b0"))

func _draw_ship(c: Vector2, sc: float, tilt: float, shield_on: bool) -> void:
	# sc: scale where 1.0 ≈ 190px long ship; tilt in radians (visual only via y offsets)
	var bob := sin(time * 2.4) * 3.0 * sc
	var o := c + Vector2(0, bob)
	var up := Vector2(sin(tilt), -cos(tilt))
	var fwd := Vector2(cos(tilt), sin(tilt))
	# wake
	for i in 3:
		draw_arc(o - fwd * (86.0 + i * 26.0) * sc + Vector2(0, 30.0 * sc), (30.0 + i * 16.0) * sc, PI * 0.9, PI * 1.65, 18, Color(1, 1, 1, 0.35 - i * 0.09), 4.0 * sc)
	# oars rowing
	for i in 4:
		var ox := (-52.0 + i * 30.0) * sc
		var swing := sin(time * 3.4 + i * 0.5) * 14.0 * sc
		draw_line(o + fwd * ox + Vector2(0, 14.0 * sc), o + fwd * (ox - 16.0 * sc) + Vector2(swing * 0.4, 52.0 * sc), Color("#8a5a33"), 6.0 * sc)
	# hull
	var hull_pts := PackedVector2Array()
	var prof := [[-96, -6], [-88, 16], [-52, 32], [0, 38], [56, 32], [92, 12], [102, -16], [84, -2], [40, 6], [-40, 6], [-82, -2]]
	for q in prof:
		hull_pts.append(o + fwd * float(q[0]) * sc + up * -float(q[1]) * sc)
	draw_colored_polygon(hull_pts, Color("#7a4a26"))
	var stripe := PackedVector2Array()
	for q in [[-88, 10], [-52, 26], [0, 31], [56, 26], [92, 8], [56, 16], [0, 20], [-52, 16]]:
		stripe.append(o + fwd * float(q[0]) * sc + up * -float(q[1]) * sc)
	draw_colored_polygon(stripe, Color("#96602f"))
	# dragon prow + tail curl
	var prow := o + fwd * 100.0 * sc + up * 14.0 * sc
	draw_arc(prow + up * 16.0 * sc, 20.0 * sc, -0.4, PI * 1.25, 20, Color("#8a5a33"), 9.0 * sc)
	draw_circle(prow + fwd * 12.0 * sc + up * 34.0 * sc, 11.0 * sc, Color("#96602f"))
	draw_circle(prow + fwd * 16.0 * sc + up * 37.0 * sc, 3.2 * sc, Color("#1b1b1b"))
	draw_line(prow + fwd * 20.0 * sc + up * 30.0 * sc, prow + fwd * 34.0 * sc + up * 26.0 * sc, Color("#96602f"), 7.0 * sc)
	draw_arc(o - fwd * 96.0 * sc + up * 20.0 * sc, 15.0 * sc, PI * 0.6, PI * 2.0, 18, Color("#8a5a33"), 8.0 * sc)
	# mast + striped sail
	var mast_top := o + up * 118.0 * sc
	draw_line(o + up * 4.0 * sc, mast_top, Color("#5d3a1a"), 7.0 * sc)
	var billow := (16.0 + sin(time * 2.0) * 4.0) * sc
	for i in 5:
		var x0 := -46.0 + i * 18.4
		var colr := col("accent") if i % 2 == 0 else Color("#f4ead8")
		var sail := PackedVector2Array([
			o + fwd * x0 * sc + up * 112.0 * sc,
			o + fwd * (x0 + 18.4) * sc + up * 112.0 * sc,
			o + fwd * (x0 + 15.0) * sc + up * 40.0 * sc + fwd * billow * 0.35,
			o + fwd * (x0 + 3.0) * sc + up * 40.0 * sc + fwd * billow * 0.35])
		draw_colored_polygon(sail, colr)
	draw_line(o - fwd * 50.0 * sc + up * 114.0 * sc, o + fwd * 50.0 * sc + up * 114.0 * sc, Color("#5d3a1a"), 6.0 * sc)
	# pennant
	var flag := PackedVector2Array([mast_top, mast_top + fwd * 34.0 * sc + up * 4.0 * sc, mast_top + up * 13.0 * sc])
	draw_colored_polygon(flag, col("accent2"))
	# round shields along the rail
	for i in 5:
		var sp := o + fwd * (-56.0 + i * 28.0) * sc + up * 2.0 * sc
		draw_circle(sp, 13.0 * sc, Color("#c98a4b"))
		draw_circle(sp, 13.0 * sc, Color(0, 0, 0, 0))
		draw_arc(sp, 13.0 * sc, 0, TAU, 24, Color("#5d3a1a"), 3.5 * sc)
		draw_circle(sp, 5.0 * sc, col("accent") if i % 2 == 0 else Color("#f4ead8"))
	if shield_on:
		draw_arc(o + up * 30.0 * sc, 108.0 * sc, -PI * 0.62, PI * 0.42, 40, Color(col("accent2"), 0.85), 7.0 * sc)
		draw_arc(o + up * 30.0 * sc, 96.0 * sc, -PI * 0.58, PI * 0.38, 40, Color(1, 1, 1, 0.5), 3.0 * sc)

func _draw_rock(p: Vector2, r: float, seedv: float, islet: bool) -> void:
	draw_circle(p + Vector2(0, r * 0.35), r * 1.08, Color(1, 1, 1, 0.30))
	var pts := PackedVector2Array()
	for i in 9:
		var a := seedv + i * TAU / 9.0
		var rad := r * (0.80 + 0.26 * absf(sin(seedv * 3.0 + i * 2.6)))
		pts.append(p + Vector2(cos(a), sin(a) * 0.78) * rad)
	draw_colored_polygon(pts, Color("#6b7a80"))
	var inner := PackedVector2Array()
	for i in 9:
		var a := seedv + 0.35 + i * TAU / 9.0
		inner.append(p + Vector2(cos(a), sin(a) * 0.78) * r * 0.58)
	draw_colored_polygon(inner, Color("#87969d"))
	if islet:
		for i in 3:
			var tp := p + Vector2((i - 1) * r * 0.42, -r * 0.28)
			draw_line(tp, tp + Vector2(0, -r * 0.34), Color("#5d3a1a"), 5.0 * S)
			var pine := PackedVector2Array([tp + Vector2(-r * 0.24, -r * 0.26), tp + Vector2(r * 0.24, -r * 0.26), tp + Vector2(0, -r * 0.78)])
			draw_colored_polygon(pine, Color("#1e6e4e"))

func _draw_loot(p: Vector2, kind: String) -> void:
	var bob := sin(time * 3.0 + p.x * 0.02) * 4.0 * S
	var o := p + Vector2(0, bob)
	draw_circle(o + Vector2(0, 16.0 * S), 30.0 * S, Color(1, 1, 1, 0.28))
	if kind == "gem":
		var g := PackedVector2Array([o + Vector2(0, -26) * S, o + Vector2(19, -6) * S, o + Vector2(0, 26) * S, o + Vector2(-19, -6) * S])
		draw_colored_polygon(g, Color("#3ee6c4"))
		draw_line(o + Vector2(-19, -6) * S, o + Vector2(19, -6) * S, Color.WHITE, 3.0 * S)
		draw_circle(o + Vector2(-6, -14) * S, 4.0 * S, Color.WHITE)
	else:
		rr(Rect2(o + Vector2(-30, -8) * S, Vector2(60, 36) * S), Color("#8a5a33"), 8.0 * S, Color("#5d3a1a"), 3)
		rr(Rect2(o + Vector2(-30, -26) * S, Vector2(60, 22) * S), Color("#a9743f"), 10.0 * S, Color("#5d3a1a"), 3)
		rr(Rect2(o + Vector2(-6, -26) * S, Vector2(12, 54) * S), col("accent2"), 4.0 * S)
		draw_circle(o + Vector2(0, 2) * S, 8.0 * S, Color("#ffe27a"))
		for i in 3:
			draw_circle(o + Vector2(-20 + i * 20, -30 - (i % 2) * 6) * S, 6.0 * S, col("accent2"))

func _draw_boat(p: Vector2, seedv: float) -> void:
	var o := p + Vector2(0, sin(time * 2.6 + seedv) * 4.0 * S)
	var pts := PackedVector2Array([o + Vector2(-52, -4) * S, o + Vector2(-40, 20) * S, o + Vector2(38, 20) * S, o + Vector2(54, -8) * S, o + Vector2(30, 2) * S, o + Vector2(-30, 2) * S])
	draw_colored_polygon(pts, Color("#5d6e7a"))
	draw_line(o + Vector2(0, 0), o + Vector2(0, -58) * S, Color("#5d3a1a"), 5.0 * S)
	var sail := PackedVector2Array([o + Vector2(2, -56) * S, o + Vector2(2, -8) * S, o + Vector2(-34, -8) * S])
	draw_colored_polygon(sail, Color("#cfd8dc"))

func _draw_shore(top: bool) -> void:
	var y0 := 0.0 if top else water_bot() + 26.0 * S
	var hgt := water_top() - 26.0 * S if top else H - y0
	draw_rect(Rect2(0, y0, W, hgt), Color("#2e5d4b"))
	var edge_y := y0 + hgt if top else y0
	draw_rect(Rect2(0, edge_y - (6.0 * S if top else 0.0), W, 6.0 * S), Color("#e8d8a8"))
	# scrolling pines + cliff shading (seeded by segment)
	var seg := 150.0 * S
	var first := int(scroll / seg) - 1
	for i in range(first, first + int(W / seg) + 3):
		var r := RandomNumberGenerator.new()
		r.seed = i * 7919 + (13 if top else 977)
		var x := i * seg - scroll + r.randf_range(10.0, 90.0) * S
		var py := y0 + r.randf_range(0.25, 0.8) * hgt
		var s := r.randf_range(0.8, 1.25)
		draw_line(Vector2(x, py), Vector2(x, py - 16.0 * S * s), Color("#5d3a1a"), 5.0 * S)
		for j in 3:
			var wdt := (26.0 - j * 6.0) * S * s
			var base_y := py - (12.0 + j * 15.0) * S * s
			var pine := PackedVector2Array([Vector2(x - wdt, base_y), Vector2(x + wdt, base_y), Vector2(x, base_y - 26.0 * S * s)])
			draw_colored_polygon(pine, Color("#1e6e4e") if j % 2 == 0 else Color("#27855f"))

func setup_demo() -> void:
	score = 940
	loot = 5
	dist_m = 430.0
	hull = 78.0
	ship_y = H * 0.52
	target_y = ship_y
	shield_t = 2.5
	shield_cd = 2.4
	invuln_t = 6.0
	entities = [
		{"p": Vector2(W * 0.52, H * 0.34), "r": 42.0 * S, "kind": "rock", "seed": 1.3},
		{"p": Vector2(W * 0.66, H * 0.62), "r": 30.0 * S, "kind": "chest", "seed": 2.1},
		{"p": Vector2(W * 0.80, H * 0.40), "r": 22.0 * S, "kind": "gem", "seed": 3.0},
		{"p": Vector2(W * 0.90, H * 0.72), "r": 62.0 * S, "kind": "islet", "seed": 4.2},
		{"p": Vector2(W * 0.58, H * 0.78), "r": 42.0 * S, "kind": "boat", "seed": 5.0},
	]
	towers = [{"x": W * 0.74, "side": -1, "phase": 1, "t": 0.55}]
	arrows = [
		{"p": Vector2(W * 0.47, H * 0.30), "v": Vector2(-420, 300) * S},
		{"p": Vector2(W * 0.52, H * 0.26), "v": Vector2(-420, 330) * S},
	]

func game_draw() -> void:
	# water waves
	for i in 26:
		var r := RandomNumberGenerator.new()
		r.seed = i * 104729
		var wx := fmod(r.randf() * W - scroll * 0.85, W + 120.0 * S) - 60.0 * S
		var wy := water_top() + r.randf() * (water_bot() - water_top())
		draw_arc(Vector2(wx, wy), r.randf_range(16.0, 30.0) * S, PI * 1.08, PI * 1.92, 14, Color(1, 1, 1, 0.20), 3.5 * S)
	_draw_shore(true)
	_draw_shore(false)
	# towers + telegraphs
	for t in towers:
		var tx := float(t["x"])
		var top_side := int(t["side"]) < 0
		var base_y := water_top() - 18.0 * S if top_side else water_bot() + 18.0 * S
		var diry := -1.0 if top_side else 1.0
		rr(Rect2(tx - 30.0 * S, base_y + diry * 66.0 * S if diry < 0.0 else base_y, 60.0 * S, 66.0 * S), Color("#7a6a58"), 8.0 * S, Color("#54473a"), 3)
		var roof := PackedVector2Array([Vector2(tx - 40.0 * S, base_y + diry * 62.0 * S), Vector2(tx + 40.0 * S, base_y + diry * 62.0 * S), Vector2(tx, base_y + diry * 104.0 * S)])
		draw_colored_polygon(roof, Color("#8a3b2e"))
		draw_circle(Vector2(tx, base_y + diry * 34.0 * S), 11.0 * S, Color("#2b2b2b"))
		if int(t["phase"]) == 1:
			var from := Vector2(tx, base_y)
			var blink := 0.45 + 0.4 * sin(time * 14.0)
			draw_line(from, Vector2(ship_x(), ship_y), Color(1.0, 0.3, 0.25, blink), 3.5 * S)
			draw_circle(Vector2(tx, base_y + diry * 122.0 * S), 17.0 * S, Color("#e63946"))
			text_center("!", Vector2(tx, base_y + diry * 122.0 * S), 30.0 * S, Color.WHITE, 40.0 * S)
	for e in entities:
		var p: Vector2 = e["p"]
		var kind := str(e["kind"])
		if kind == "rock" or kind == "islet":
			_draw_rock(p, float(e["r"]), float(e["seed"]), kind == "islet")
		elif kind == "boat":
			_draw_boat(p, float(e["seed"]))
		else:
			_draw_loot(p, kind)
	for a in arrows:
		var p: Vector2 = a["p"]
		var v: Vector2 = a["v"]
		var dirv := v.normalized()
		var side := Vector2(-dirv.y, dirv.x)
		draw_line(p - dirv * 34.0 * S, p, Color("#e8d8a8"), 4.5 * S)
		var head := PackedVector2Array([p + dirv * 10.0 * S, p + side * 6.0 * S, p - side * 6.0 * S])
		draw_colored_polygon(head, Color("#cfd8dc"))
		draw_line(p - dirv * 34.0 * S, p - dirv * 44.0 * S + side * 8.0 * S, col("accent"), 4.0 * S)
		draw_line(p - dirv * 34.0 * S, p - dirv * 44.0 * S - side * 8.0 * S, col("accent"), 4.0 * S)
	var blink_ship := invuln_t > 0.0 and invuln_t < 0.95 and int(time * 14.0) % 2 == 0
	if not blink_ship:
		_draw_ship(Vector2(ship_x(), ship_y), S, clampf(ship_vy / (900.0 * S), -0.16, 0.16), shield_t > 0.0)
	# HUD
	hud("SCORE  " + str(score), "LOOT " + str(loot) + "/" + str(loot_goal))
	chip(Rect2(W * 0.5 + 118.0 * S, top_y(), 196.0 * S, 54.0 * S), str(int(dist_m)) + " / " + str(int(dist_goal)) + " m", 25.0)
	var hb := Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 28.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 14.0 * S)
	var hc := Color("#2ee66b") if hull > 45.0 else (Color("#ffb703") if hull > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * clampf(hull, 0.0, 100.0) / 100.0, hb.size.y - 6.0 * S)), hc, 11.0 * S)
	text_center("HULL " + str(int(hull)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	# shield button bottom-right with cooldown sweep label
	var ready := shield_cd <= 0.0
	var bcol := col("accent") if ready else Color(0.35, 0.35, 0.4, 0.85)
	var blabel := "SHIELD!" if ready else "SHIELD " + str(int(ceil(shield_cd)))
	if shield_t > 0.0:
		blabel = "SHIELD UP!"
	add_button("shield", Rect2(W - margin() - 230.0 * S, bottom_y() - 92.0 * S, 230.0 * S, 80.0 * S), blabel, bcol, Color.WHITE, 31.0)
