extends "res://scripts/framework.gd"
# Penguin Fish Feast — drag the bucket penguin, catch the falling fish, dodge the snow.

var px: float = 360.0
var target_x: float = 360.0
var items: Array = [] # {p,v,kind,rot,spin}
var hearts: int = 3
var caught: int = 0
var quota: int = 18
var time_left: float = 55.0
var spawn_t: float = 0.0
var combo: int = 0
var best_combo: int = 0
var stun: float = 0.0
var invuln: float = 0.0
var magnet_t: float = 0.0
var magnet_charges: int = 2
var keys_held: Dictionary = {}
var dragging: bool = false
var splash_rings: Array = []

func config() -> Dictionary:
	return {
		"title": "Penguin Fish Feast",
		"tagline": "Catch the fish, dodge the snowballs!",
		"howto": "Drag left and right (or use ◀ ▶) to shuffle the penguin and its bucket along the ice.\n\nFish rain from the holes above — catch them in the bucket to fill your feast quota before time runs out. Golden fish count double. Consecutive catches build a combo bonus, but a missed fish breaks it.\n\nSnowballs and ice chunks cost a heart and stun you, so let those splat! Tap MAGNET to pull fish toward your bucket for a few seconds.",
		"seed": 8717, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 783.99, 880.0, 783.99, 659.3],
		"palette": {"bg_top": Color("#123a63"), "bg_bottom": Color("#2e7fb8"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#0d2c4a")},
		"over_demo": "The feast bucket came up short this time.",
	}

func ice_y() -> float:
	return bottom_y() - 238.0 * S

func bucket_pos() -> Vector2:
	return Vector2(px, ice_y() - 178.0 * S)

func game_start() -> void:
	px = W * 0.5
	target_x = px
	items.clear()
	splash_rings.clear()
	hearts = 3
	caught = 0
	quota = 16 + level * 3
	time_left = 52.0 + level * 2.0
	spawn_t = 0.5
	combo = 0
	best_combo = 0
	stun = 0.0
	invuln = 0.0
	magnet_t = 0.0
	magnet_charges = 2
	dragging = false
	keys_held.clear()
	set_hint("Drag to catch fish in the bucket!")

func _spawn() -> void:
	var roll := rng.randf()
	var kind := "fish"
	var hazard_chance := minf(0.34, 0.20 + level * 0.02)
	if roll < hazard_chance:
		kind = "snow" if rng.randf() < 0.62 else "ice"
	elif roll < hazard_chance + 0.10:
		kind = "gold"
	var speed := (250.0 + level * 26.0 + rng.randf_range(0.0, 90.0)) * S
	if kind == "ice":
		speed *= 1.35
	if kind == "gold":
		speed *= 1.15
	items.append({
		"p": Vector2(rng.randf_range(margin() + 40.0 * S, W - margin() - 40.0 * S), top_y() + 150.0 * S),
		"v": Vector2(rng.randf_range(-26.0, 26.0) * S, speed),
		"kind": kind, "rot": rng.randf() * TAU, "spin": rng.randf_range(-2.4, 2.4),
	})

func game_update(delta: float) -> void:
	time_left -= delta
	stun = maxf(0.0, stun - delta)
	invuln = maxf(0.0, invuln - delta)
	magnet_t = maxf(0.0, magnet_t - delta)
	var move := 0.0
	if keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
		move -= 1.0
	if keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
		move += 1.0
	if move != 0.0 and stun <= 0.0:
		target_x += move * 620.0 * S * delta
	target_x = clampf(target_x, margin() + 62.0 * S, W - margin() - 62.0 * S)
	var follow := 3.2 if stun > 0.0 else 14.0
	px = lerpf(px, target_x, clampf(delta * follow, 0.0, 1.0))
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.34, 0.92 - level * 0.06) * rng.randf_range(0.75, 1.2)
		_spawn()
	var bp := bucket_pos()
	var dead: Array = []
	for it in items:
		var p: Vector2 = it["p"]
		var v: Vector2 = it["v"]
		v.y += 130.0 * S * delta
		if magnet_t > 0.0 and str(it["kind"]) in ["fish", "gold"]:
			v.x += clampf(bp.x - p.x, -1.0, 1.0) * 520.0 * S * delta
			v.x = clampf(v.x, -340.0 * S, 340.0 * S)
		p += v * delta
		it["p"] = p
		it["v"] = v
		it["rot"] = float(it["rot"]) + float(it["spin"]) * delta
		var kind := str(it["kind"])
		# bucket catch zone
		if absf(p.x - bp.x) < 74.0 * S and p.y > bp.y - 34.0 * S and p.y < bp.y + 30.0 * S and v.y > 0.0:
			dead.append(it)
			if kind == "fish" or kind == "gold":
				var gain := 2 if kind == "gold" else 1
				caught += gain
				combo += 1
				best_combo = maxi(best_combo, combo)
				var pts := (150 if kind == "gold" else 70) + combo * 10
				add_score(pts)
				play_sfx("coin" if kind == "gold" else "pop", 1.0 + minf(combo, 10) * 0.04)
				burst(bp + Vector2(0, -20) * S, col("accent2") if kind == "gold" else Color("#7fd4f7"), 14, 240.0)
				floater(bp + Vector2(0, -86) * S, "+" + str(pts) + ("  COMBO x" + str(combo) if combo >= 3 else ""), col("accent2"))
			elif invuln <= 0.0:
				hearts -= 1
				combo = 0
				stun = 1.1
				invuln = 1.6
				add_shake(11.0)
				play_sfx("hit", 0.8)
				burst(bp, Color.WHITE, 22, 320.0)
				floater(bp + Vector2(0, -86) * S, "OUCH! -1 ♥", Color("#ff8a8a"))
			continue
		if p.y > ice_y() + 6.0 * S:
			dead.append(it)
			splash_rings.append({"p": Vector2(p.x, ice_y() + 8.0 * S), "t": 0.0, "kind": kind})
			if kind == "fish" or kind == "gold":
				if combo >= 3:
					floater(Vector2(p.x, ice_y() - 40.0 * S), "Combo lost!", Color(1, 1, 1, 0.9))
				combo = 0
				play_sfx("splash", 1.2)
			else:
				burst(Vector2(p.x, ice_y()), Color.WHITE, 10, 200.0)
				play_sfx("pop", 0.7)
	for it in dead:
		items.erase(it)
	var ring_dead: Array = []
	for rg in splash_rings:
		rg["t"] = float(rg["t"]) + delta
		if float(rg["t"]) > 0.55:
			ring_dead.append(rg)
	for rg in ring_dead:
		splash_rings.erase(rg)
	if hearts <= 0:
		finish_game(false, "Bonked by the snow after catching " + str(caught) + " fish. Best combo x" + str(best_combo) + ".")
		return
	if caught >= quota:
		var bonus := int(time_left) * 12 + hearts * 80
		add_score(bonus)
		finish_game(true, "Feast quota filled with " + str(caught) + " fish and " + str(int(time_left)) + "s to spare. Bonus +" + str(bonus) + "!")
		return
	if time_left <= 0.0:
		time_left = 0.0
		finish_game(false, "Time up with " + str(caught) + " of " + str(quota) + " fish in the bucket.")

func game_press(p: Vector2) -> void:
	dragging = true
	if stun <= 0.0:
		target_x = p.x

func game_drag(p: Vector2, _rel: Vector2) -> void:
	if stun <= 0.0:
		target_x = p.x

func game_release(_p: Vector2) -> void:
	dragging = false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if pressed and (k == KEY_SPACE or k == KEY_M):
		_use_magnet()

func _use_magnet() -> void:
	if magnet_charges > 0 and magnet_t <= 0.0:
		magnet_charges -= 1
		magnet_t = 3.5
		play_sfx("match", 1.2)
		floater(bucket_pos() + Vector2(0, -120) * S, "FISH MAGNET!", col("accent"))
		burst(bucket_pos(), col("accent"), 18, 260.0)

func game_button(id: String) -> bool:
	if id == "magnet":
		_use_magnet()
		return true
	return false

func setup_demo() -> void:
	score = 860
	caught = 11
	combo = 4
	best_combo = 4
	time_left = 34.0
	px = W * 0.44
	target_x = px
	magnet_t = 2.2
	items = [
		{"p": Vector2(W * 0.44, ice_y() - 330.0 * S), "v": Vector2(0, 300.0 * S), "kind": "fish", "rot": 0.4, "spin": 1.2},
		{"p": Vector2(W * 0.68, ice_y() - 520.0 * S), "v": Vector2(-30.0 * S, 330.0 * S), "kind": "gold", "rot": -0.5, "spin": -1.6},
		{"p": Vector2(W * 0.20, ice_y() - 430.0 * S), "v": Vector2(10.0 * S, 300.0 * S), "kind": "snow", "rot": 0.0, "spin": 0.6},
		{"p": Vector2(W * 0.84, ice_y() - 640.0 * S), "v": Vector2(0, 380.0 * S), "kind": "ice", "rot": 0.8, "spin": 2.0},
		{"p": Vector2(W * 0.30, ice_y() - 700.0 * S), "v": Vector2(20.0 * S, 280.0 * S), "kind": "fish", "rot": 1.1, "spin": -1.0},
	]

func _draw_fish(c: Vector2, s: float, gold: bool, rot: float) -> void:
	var dirv := Vector2(cos(rot), sin(rot))
	var side := Vector2(-dirv.y, dirv.x)
	var body_col := Color("#ffd60a") if gold else Color("#ff9f2e")
	var fin_col := Color("#e6a817") if gold else Color("#e6512e")
	var pts := PackedVector2Array()
	for i in 13:
		var a := i * TAU / 12.0
		pts.append(c + dirv * cos(a) * s + side * sin(a) * s * 0.52)
	draw_colored_polygon(pts, body_col)
	draw_colored_polygon(PackedVector2Array([c - dirv * s * 0.85, c - dirv * s * 1.5 + side * s * 0.58, c - dirv * s * 1.5 - side * s * 0.58]), fin_col)
	draw_colored_polygon(PackedVector2Array([c - side * s * 0.3, c + dirv * s * 0.15 - side * s * 0.85, c + dirv * s * 0.4 - side * s * 0.3]), fin_col)
	draw_circle(c + dirv * s * 0.55 - side * s * 0.14, s * 0.14, Color.WHITE)
	draw_circle(c + dirv * s * 0.58 - side * s * 0.14, s * 0.07, Color("#16324a"))
	if gold:
		for o in [Vector2(-0.3, -0.7), Vector2(0.5, 0.6), Vector2(0.9, -0.4)]:
			draw_circle(c + o * s, s * 0.10, Color(1, 1, 1, 0.9))

func _draw_penguin_bucket() -> void:
	var ground := ice_y()
	var lean := clampf((target_x - px) / (160.0 * S), -1.0, 1.0) * 0.16
	var wob := sin(time * 10.0) * 0.05 if absf(target_x - px) > 8.0 * S else sin(time * 2.4) * 0.03
	var c := Vector2(px, ground - 62.0 * S)
	if invuln > 0.0 and int(time * 10.0) % 2 == 0:
		c.x += 3.0 * S
	draw_circle(Vector2(px, ground + 8.0 * S), 66.0 * S, Color(0.05, 0.25, 0.45, 0.30))
	for fx in [-0.36, 0.36]:
		rr(Rect2(c + Vector2(fx * 84.0 * S - 22.0 * S, 52.0 * S), Vector2(44, 18) * S), Color("#ff8a3d"), 9.0 * S)
	# flippers holding bucket up
	for fx in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(fx * 46.0 * S, -6.0 * S),
			c + Vector2(fx * 82.0 * S, -104.0 * S + sin(time * 6.0 + fx) * 4.0 * S),
			c + Vector2(fx * 40.0 * S, 26.0 * S)]), Color("#22384f"))
	draw_circle(c + Vector2(lean * 30.0 * S, 8.0 * S), 58.0 * S, Color("#2b435c"))
	draw_circle(c + Vector2(lean * 40.0 * S, -52.0 * S), 40.0 * S, Color("#2b435c"))
	draw_circle(c + Vector2(lean * 30.0 * S, 22.0 * S), 38.0 * S, Color("#f4fbff"))
	rr(Rect2(c + Vector2(-40.0 * S + lean * 36.0 * S, -26.0 * S), Vector2(80, 20) * S), Color("#2ec4b6"), 10.0 * S)
	var head := c + Vector2(lean * 40.0 * S, -52.0 * S)
	if stun > 0.0:
		for ex in [-14.0, 14.0]:
			text_center("×", head + Vector2(ex * S, -8.0 * S), 30.0 * S, Color.WHITE, 40.0 * S)
		for i in 3:
			var a := time * 4.0 + i * TAU / 3.0
			draw_circle(head + Vector2(cos(a) * 44.0 * S, -46.0 * S + sin(a) * 10.0 * S), 6.0 * S, col("accent2"))
	else:
		for ex in [-14.0, 14.0]:
			draw_circle(head + Vector2(ex * S, -8.0 * S), 8.0 * S, Color.WHITE)
			draw_circle(head + Vector2(ex * S, -13.0 * S), 4.5 * S, Color("#10222f"))
	draw_colored_polygon(PackedVector2Array([head + Vector2(-11, 4) * S, head + Vector2(11, 4) * S, head + Vector2(0, 18) * S]), Color("#ff8a3d"))
	# bucket
	var bp := bucket_pos() + Vector2(lean * 24.0 * S, wob * 30.0 * S)
	draw_colored_polygon(PackedVector2Array([
		bp + Vector2(-72, -26) * S, bp + Vector2(72, -26) * S,
		bp + Vector2(54, 44) * S, bp + Vector2(-54, 44) * S]), Color("#e6512e"))
	draw_colored_polygon(PackedVector2Array([
		bp + Vector2(-72, -26) * S, bp + Vector2(-18, -26) * S,
		bp + Vector2(-26, 44) * S, bp + Vector2(-54, 44) * S]), Color("#ff7b3d"))
	rr(Rect2(bp + Vector2(-78, -40) * S, Vector2(156, 24) * S), Color("#c23c1d"), 12.0 * S)
	draw_circle(bp + Vector2(0, -28) * S, 30.0 * S, Color(0.1, 0.35, 0.55, 0.55))
	# fish tails poking out as quota fills
	var tails := mini(4, caught / 4)
	for i in tails:
		_draw_fish(bp + Vector2((float(i) - 1.5) * 30.0 * S, -44.0 * S), 17.0 * S, i == 3, -1.2 + float(i) * 0.5)
	text_center(str(caught), bp + Vector2(0, 14.0 * S), 34.0 * S, Color.WHITE, 100.0 * S)
	if magnet_t > 0.0:
		draw_arc(bp + Vector2(0, -30) * S, (96.0 + sin(time * 6.0) * 8.0) * S, PI * 1.05, PI * 1.95, 32, Color(col("accent"), 0.8), 6.0 * S)
		draw_arc(bp + Vector2(0, -30) * S, (122.0 + sin(time * 6.0 + 1.0) * 8.0) * S, PI * 1.12, PI * 1.88, 32, Color(col("accent2"), 0.55), 5.0 * S)

func _draw_heart(c: Vector2, s: float, filled: bool) -> void:
	var colr := Color("#ff4757") if filled else Color(1, 1, 1, 0.28)
	draw_circle(c + Vector2(-s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_circle(c + Vector2(s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.74, -s * 0.02), c + Vector2(s * 0.74, -s * 0.02), c + Vector2(0, s * 0.85)]), colr)
	if filled:
		draw_circle(c + Vector2(-s * 0.38, -s * 0.30), s * 0.14, Color(1, 1, 1, 0.75))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#17507e"))
	for i in 3:
		var hx := c.x + (float(i) - 1.0) * r * 0.62
		draw_circle(Vector2(hx, c.y - r * 0.82), r * 0.20, Color("#0a2c4a"))
		draw_arc(Vector2(hx, c.y - r * 0.82), r * 0.20, 0, TAU, 24, Color("#bfe9ff"), r * 0.045)
	_draw_fish(c + Vector2(-r * 0.58, -r * 0.38), r * 0.26, false, 1.9)
	_draw_fish(c + Vector2(r * 0.55, -r * 0.30), r * 0.24, true, 1.2)
	draw_circle(c + Vector2(r * 0.05, -r * 0.52), r * 0.17, Color.WHITE)
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.72), Vector2(r * 1.9, r * 0.34)), Color("#dff5ff"), r * 0.14)
	# mini penguin + bucket
	draw_circle(c + Vector2(0, r * 0.42), r * 0.40, Color("#2b435c"))
	draw_circle(c + Vector2(0, r * 0.52), r * 0.26, Color("#f4fbff"))
	draw_circle(c + Vector2(0, r * 0.02), r * 0.28, Color("#2b435c"))
	for ex in [-0.10, 0.10]:
		draw_circle(c + Vector2(ex * r, -r * 0.04), r * 0.055, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.08, r * 0.08), c + Vector2(r * 0.08, r * 0.08), c + Vector2(0, r * 0.20)]), Color("#ff8a3d"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.34), c + Vector2(r * 0.48, -r * 0.34), c + Vector2(r * 0.36, r * 0.02), c + Vector2(-r * 0.36, r * 0.02)]), Color("#e6512e"))
	rr(Rect2(c + Vector2(-r * 0.52, -r * 0.44), Vector2(r * 1.04, r * 0.15)), Color("#c23c1d"), r * 0.07)

func game_draw() -> void:
	# aurora ribbons + distant bergs
	for band in 3:
		var pts := PackedVector2Array()
		for i in 25:
			var fx := float(i) / 24.0
			pts.append(Vector2(fx * W, top_y() + (120.0 + band * 34.0) * S + sin(fx * 5.0 + time * 0.7 + band) * 22.0 * S))
		draw_polyline(pts, Color(0.35, 1.0, 0.75, 0.16 - band * 0.04), (16.0 - band * 4.0) * S)
	var berg := RandomNumberGenerator.new()
	berg.seed = 8717
	for i in 6:
		var bx := berg.randf() * W
		var bw2 := berg.randf_range(90.0, 190.0) * S
		var bh := berg.randf_range(60.0, 140.0) * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - bw2, ice_y() + 4.0 * S), Vector2(bx - bw2 * 0.3, ice_y() - bh),
			Vector2(bx + bw2 * 0.35, ice_y() - bh * 0.7), Vector2(bx + bw2, ice_y() + 4.0 * S)]),
			Color(0.75, 0.92, 1.0, 0.35))
	hud("SCORE  " + str(score), "FISH " + str(caught) + "/" + str(quota))
	# hearts + timer bar
	for i in 3:
		_draw_heart(Vector2(W - margin() - 150.0 * S + i * 40.0 * S, top_y() + 96.0 * S), 17.0 * S, i < hearts)
	var tb := Rect2(margin(), top_y() + 72.0 * S, W - 2.0 * margin() - 170.0 * S, 30.0 * S)
	rr(tb, Color(0, 0, 0, 0.42), 15.0 * S)
	var total := 52.0 + level * 2.0
	var frac := clampf(time_left / total, 0.0, 1.0)
	var tc: Color = Color("#2ee66b") if frac > 0.35 else Color("#ff4757")
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)), tc, 12.0 * S)
	text_center("TIME " + str(int(ceil(time_left))) + "s", tb.get_center(), 22.0 * S, Color.WHITE, tb.size.x)
	if combo >= 2:
		chip(Rect2(margin(), top_y() + 192.0 * S, 190.0 * S, 46.0 * S), "COMBO x" + str(combo), 24.0)
	# falling holes row
	for i in 5:
		var hx := margin() + 60.0 * S + i * (W - 2.0 * margin() - 120.0 * S) / 4.0
		draw_circle(Vector2(hx, top_y() + 150.0 * S), 30.0 * S, Color("#0a2c4a"))
		draw_arc(Vector2(hx, top_y() + 150.0 * S), 30.0 * S, 0, TAU, 28, Color("#bfe9ff"), 4.0 * S)
	# items
	for it in items:
		var p: Vector2 = it["p"]
		var kind := str(it["kind"])
		# landing shadow telegraph
		var shadow_a := clampf(1.0 - (ice_y() - p.y) / (700.0 * S), 0.08, 0.4)
		draw_circle(Vector2(p.x, ice_y() + 10.0 * S), 30.0 * S, Color(0.05, 0.25, 0.45, shadow_a))
		if kind == "fish" or kind == "gold":
			_draw_fish(p, 30.0 * S, kind == "gold", float(it["rot"]))
		elif kind == "snow":
			draw_circle(p, 30.0 * S, Color.WHITE)
			draw_circle(p + Vector2(-10, -10) * S, 12.0 * S, Color("#e8f6ff"))
			draw_circle(p + Vector2(12, 8) * S, 9.0 * S, Color("#cfeaff"))
			text_center("!", p, 30.0 * S, Color("#5d84a5"), 40.0 * S)
		else:
			var pts := PackedVector2Array()
			for i in 6:
				var a := float(it["rot"]) + i * TAU / 6.0
				pts.append(p + Vector2(cos(a), sin(a)) * 34.0 * S)
			draw_colored_polygon(pts, Color("#aee6ff"))
			var inner := PackedVector2Array()
			for i in 6:
				var a2 := float(it["rot"]) + 0.5 + i * TAU / 6.0
				inner.append(p + Vector2(cos(a2), sin(a2)) * 19.0 * S)
			draw_colored_polygon(inner, Color("#e3f7ff"))
			text_center("!", p, 30.0 * S, Color("#2e7fb8"), 40.0 * S)
	# ice floor
	rr(Rect2(-10.0 * S, ice_y(), W + 20.0 * S, bottom_y() - ice_y() + 30.0 * S), Color("#dff5ff"), 18.0 * S)
	rr(Rect2(-10.0 * S, ice_y(), W + 20.0 * S, 26.0 * S), Color.WHITE, 12.0 * S)
	var crack := RandomNumberGenerator.new()
	crack.seed = 99
	for i in 8:
		var cx0 := crack.randf() * W
		draw_line(Vector2(cx0, ice_y() + crack.randf_range(40.0, 90.0) * S),
			Vector2(cx0 + crack.randf_range(-70.0, 70.0) * S, ice_y() + crack.randf_range(100.0, 150.0) * S),
			Color(0.55, 0.8, 0.95, 0.6), 3.0 * S)
	for rg in splash_rings:
		var t := float(rg["t"]) / 0.55
		draw_arc(Vector2(rg["p"]), (14.0 + t * 52.0) * S, 0, PI, 24, Color(0.4, 0.75, 1.0, 0.7 * (1.0 - t)), 4.0 * S)
	_draw_penguin_bucket()
	var bw3 := 250.0 * S
	add_button("magnet", Rect2(W - margin() - bw3, bottom_y() - 184.0 * S, bw3, 72.0 * S),
		"MAGNET x" + str(magnet_charges), col("accent") if magnet_charges > 0 and magnet_t <= 0.0 else Color(1, 1, 1, 0.22), Color.WHITE, 28.0)
	text_center("Drag to move", Vector2(margin() + 90.0 * S, bottom_y() - 148.0 * S), 24.0 * S, Color("#2e6b94"), 220.0 * S)
