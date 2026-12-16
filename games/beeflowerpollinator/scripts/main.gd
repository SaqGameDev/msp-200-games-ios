extends "res://scripts/framework.gd"
# Bee Flower Pollinator — steer-to-flower pollination chains, wasps, rain clouds.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var target := Vector2.ZERO
var has_target: bool = false
var flowers: Array = [] # {p, petal, bloom}
var wasps: Array = [] # {p, ph}
var rains: Array = [] # {p, dir, speed}
var source_idx: int = 0
var carrying: bool = false
var hearts: int = 3
var invuln: float = 0.0
var quota: int = 8
var done_count: int = 0
var timer: float = 70.0
var combo: int = 0
var combo_t: float = 0.0
var wet_t: float = 0.0
var wing_t: float = 0.0
var trail: Array = []

const PETALS: Array = ["#ff6b9d", "#b388ff", "#ff8a65", "#4db6e2", "#ffd166", "#f48fb1", "#81c784"]

func config() -> Dictionary:
	return {
		"title": "Bee Flower Pollinator",
		"tagline": "Carry the pollen, chain the blooms, dodge the wasps!",
		"howto": "Drag anywhere and your bee steers after your finger. Touch the glowing pollen flower to load up, then deliver to any other bloom to pollinate it.\n\nChain deliveries quickly to build a combo multiplier. Grumpy wasps home in on you, and drifting rain clouds slow your wings and wash your pollen away. Pollinate the quota before the sun timer runs out!",
		"seed": 19191, "sfx_base": 587.0,
		"music_notes": [587.3, 659.3, 784.0, 659.3, 880.0, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#4aa8dd"), "bg_bottom": Color("#cdeeb0"), "accent": Color("#ffb300"), "accent2": Color("#ff6b9d"), "panel": Color("#2e6b4f")},
		"over_demo": "The wasps got you on meadow 2! Keep moving and use the flowers as cover.",
	}

func _field_top() -> float:
	return top_y() + 128.0 * S

func game_start() -> void:
	hearts = 3
	invuln = 0.0
	carrying = false
	done_count = 0
	combo = 0
	combo_t = 0.0
	wet_t = 0.0
	quota = mini(6 + level * 2, 18)
	timer = maxf(48.0, 74.0 - float(level) * 3.0)
	player = Vector2(W * 0.5, H * 0.52)
	vel = Vector2.ZERO
	target = player
	has_target = false
	trail.clear()
	flowers.clear()
	var spots: Array = [
		Vector2(0.18, 0.30), Vector2(0.82, 0.28), Vector2(0.5, 0.38),
		Vector2(0.16, 0.58), Vector2(0.84, 0.56), Vector2(0.34, 0.76), Vector2(0.68, 0.78),
	]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		flowers.append({
			"p": Vector2(sp.x * W + rng.randf_range(-26.0, 26.0) * S, sp.y * H + rng.randf_range(-20.0, 20.0) * S),
			"petal": Color(PETALS[i % PETALS.size()]), "bloom": 0.0,
		})
	source_idx = rng.randi_range(0, flowers.size() - 1)
	wasps.clear()
	var n_wasp: int = mini(1 + level, 5)
	for i in n_wasp:
		wasps.append({"p": Vector2(W * (0.12 + 0.76 * float(i) / maxf(1.0, float(n_wasp - 1))), _field_top() + 40.0 * S), "ph": rng.randf_range(0.0, TAU)})
	rains.clear()
	var n_rain: int = mini(1 + level / 2, 3)
	for i in n_rain:
		rains.append({
			"p": Vector2(W * (0.25 + 0.3 * float(i)), _field_top() + rng.randf_range(10.0, 90.0) * S),
			"dir": 1.0 if i % 2 == 0 else -1.0, "speed": (46.0 + float(level) * 7.0) * S,
		})
	set_hint("Drag to steer • Grab pollen from the glowing flower!")

func game_press(pos: Vector2) -> void:
	target = pos
	has_target = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	target = pos
	has_target = true

func game_release(_pos: Vector2) -> void:
	has_target = false

func _new_source(exclude: int) -> void:
	var pick: int = rng.randi_range(0, flowers.size() - 1)
	while pick == exclude:
		pick = rng.randi_range(0, flowers.size() - 1)
	source_idx = pick

func _sting() -> void:
	hearts -= 1
	invuln = 2.0
	combo = 0
	add_shake(9.0)
	play_sfx("hit")
	burst(player, Color("#ff7043"), 18, 260.0)
	if hearts <= 0:
		finish_game(false, "Stung out of the meadow! You pollinated " + str(done_count) + " of " + str(quota) + " flowers.")
	else:
		floater(player + Vector2(0, -58.0 * S), "STUNG! ♥ " + str(hearts), Color("#ff5252"))
		vel = (player - Vector2(W * 0.5, H * 0.5)).normalized() * 420.0 * S

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	wing_t += delta * 34.0
	combo_t = maxf(0.0, combo_t - delta)
	if combo_t <= 0.0:
		combo = 0
	timer -= delta
	if timer <= 0.0:
		timer = 0.0
		finish_game(false, "The sun set with " + str(done_count) + " of " + str(quota) + " flowers pollinated. Chain faster!")
		return
	# steering: chase finger target, or arrow keys; gentle hover otherwise
	var steer := Vector2.ZERO
	if has_target:
		var to_t: Vector2 = target - player
		if to_t.length() > 14.0 * S:
			steer = to_t.normalized()
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		steer.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		steer.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		steer.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		steer.y += 1.0
	# rain slows wings and washes pollen
	var in_rain: bool = false
	for rc in rains:
		var cp: Vector2 = rc["p"]
		cp.x += float(rc["dir"]) * float(rc["speed"]) * delta
		if cp.x > W + 130.0 * S:
			cp.x = -130.0 * S
		elif cp.x < -130.0 * S:
			cp.x = W + 130.0 * S
		rc["p"] = cp
		if absf(player.x - cp.x) < 105.0 * S and player.y > cp.y and player.y < cp.y + 300.0 * S:
			in_rain = true
	var max_speed: float = (300.0 if in_rain else 540.0) * S
	if steer != Vector2.ZERO:
		vel = vel.move_toward(steer.normalized() * max_speed, 2600.0 * S * delta)
	else:
		vel = vel.move_toward(Vector2(0, sin(time * 3.2) * 26.0 * S), 900.0 * S * delta)
	if in_rain:
		vel.y += 190.0 * S * delta
		wet_t += delta
		if carrying and wet_t > 0.65:
			carrying = false
			combo = 0
			wet_t = 0.0
			play_sfx("splash")
			floater(player + Vector2(0, -56.0 * S), "POLLEN WASHED AWAY!", Color("#4db6e2"))
	else:
		wet_t = maxf(0.0, wet_t - delta * 2.0)
	player += vel * delta
	player.x = clampf(player.x, 44.0 * S, W - 44.0 * S)
	player.y = clampf(player.y, _field_top() + 30.0 * S, bottom_y() - 60.0 * S)
	# golden trail while carrying
	if carrying and rng.randf() < delta * 22.0:
		trail.append({"p": player + Vector2(rng.randf_range(-16.0, 16.0), rng.randf_range(-10.0, 18.0)) * S, "t": 0.0})
	for tr in trail:
		tr["t"] = float(tr["t"]) + delta
	trail = trail.filter(func(tr): return float(tr["t"]) < 0.9)
	# flower interactions
	for i in flowers.size():
		var fl: Dictionary = flowers[i]
		fl["bloom"] = maxf(0.0, float(fl["bloom"]) - delta * 0.7)
		if player.distance_to(Vector2(fl["p"])) > 66.0 * S:
			continue
		if not carrying and i == source_idx:
			carrying = true
			wet_t = 0.0
			play_sfx("pop", 1.15)
			burst(Vector2(fl["p"]), Color("#ffd60a"), 16, 210.0)
			floater(player + Vector2(0, -56.0 * S), "POLLEN! Find a bloom →", Color("#ffb300"))
		elif carrying and i != source_idx:
			carrying = false
			done_count += 1
			combo = mini(combo + 1, 6) if combo_t > 0.0 else 1
			combo_t = 6.0
			var pts: int = 50 * combo
			add_score(pts)
			fl["bloom"] = 1.0
			play_sfx("coin", 0.9 + float(combo) * 0.09)
			burst(Vector2(fl["p"]), Color(fl["petal"]), 22, 280.0)
			floater(Vector2(fl["p"]) + Vector2(0, -64.0 * S), "POLLINATED +" + str(pts) + ("  x" + str(combo) if combo > 1 else ""), Color.WHITE)
			if done_count >= quota:
				var bonus: int = hearts * 50 + int(timer) * 2
				add_score(bonus)
				finish_game(true, "Meadow " + str(level) + " in full bloom! +" + str(bonus) + " bonus for hearts and daylight to spare.", "Meadow Blooming!")
				return
			_new_source(i)
	# wasps home in with a wobble
	for wp in wasps:
		var wp_p: Vector2 = wp["p"]
		var dir: Vector2 = (player - wp_p).normalized()
		var wob := Vector2(-dir.y, dir.x) * sin(time * 5.0 + float(wp["ph"])) * 90.0 * S
		wp_p += (dir * (118.0 + float(level) * 16.0) * S + wob) * delta
		wp_p.x = clampf(wp_p.x, 40.0 * S, W - 40.0 * S)
		wp_p.y = clampf(wp_p.y, _field_top() + 24.0 * S, bottom_y() - 50.0 * S)
		wp["p"] = wp_p
		if invuln <= 0.0 and player.distance_to(wp_p) < 52.0 * S:
			_sting()
			return

func setup_demo() -> void:
	level = 2
	game_start()
	score = 650
	done_count = 5
	combo = 3
	combo_t = 5.0
	timer = 47.0
	invuln = 8.0
	carrying = true
	player = Vector2(W * 0.46, H * 0.5)
	target = Vector2(W * 0.8, H * 0.36)
	has_target = true
	vel = Vector2(300.0, -140.0) * S
	flowers[3]["bloom"] = 0.9
	flowers[4]["bloom"] = 0.6
	if wasps.size() > 0:
		wasps[0]["p"] = Vector2(W * 0.2, H * 0.36)
	if rains.size() > 0:
		rains[0]["p"] = Vector2(W * 0.78, _field_top() + 30.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#8ed8f8"))
	draw_circle(c + Vector2(-r * 0.62, r * 0.78), r * 0.55, Color("#8fce6a"))
	draw_circle(c + Vector2(r * 0.62, r * 0.82), r * 0.5, Color("#a8dd8f"))
	_draw_flower(c + Vector2(-r * 0.58, r * 0.42), r * 0.34, Color("#ff6b9d"), 0.0, true)
	_draw_flower(c + Vector2(r * 0.6, r * 0.48), r * 0.3, Color("#b388ff"), 0.8, false)
	for i in 7:
		var t: float = float(i) / 6.0
		draw_circle(c + Vector2(lerpf(-0.5, 0.5, t) * r, (0.28 - sin(t * PI) * 0.34) * r), r * 0.045, Color("#ffb300"))
	_draw_bee(c + Vector2(0, -r * 0.34), r * 0.46, 1.0, true)

func _draw_flower(p: Vector2, r: float, petal: Color, bloom: float, glowing: bool) -> void:
	if glowing:
		var pulse: float = 1.0 + 0.12 * sin(time * 5.0)
		draw_circle(p, r * 1.75 * pulse, Color(1, 0.84, 0.2, 0.22))
		draw_arc(p, r * 1.55 * pulse, 0, TAU, 36, Color(1, 0.84, 0.2, 0.85), 4.0 * S)
	for i in 6:
		var a: float = float(i) * TAU / 6.0 + 0.4 + bloom * 0.35
		var pp: Vector2 = p + Vector2(cos(a), sin(a)) * r * (0.72 + bloom * 0.22)
		draw_circle(pp, r * 0.52, petal.lightened(bloom * 0.25))
	draw_circle(p, r * 0.5, Color("#ffd60a"))
	for i in 5:
		var a2: float = float(i) * 1.7 + time * 0.6
		draw_circle(p + Vector2(cos(a2), sin(a2)) * r * 0.27, r * 0.1, Color("#fb8c00"))
	if bloom > 0.05:
		draw_arc(p, r * (1.25 + (1.0 - bloom) * 0.9), 0, TAU, 32, Color(1, 1, 1, bloom * 0.7), 4.0 * S)

func _draw_bee(p: Vector2, r: float, face: float, with_pollen: bool) -> void:
	var flap: float = 0.55 + 0.45 * absf(sin(wing_t))
	draw_circle(p + Vector2(-r * 0.28 * face, -r * 0.52), r * 0.42 * flap + r * 0.14, Color(1, 1, 1, 0.65))
	draw_circle(p + Vector2(r * 0.3 * face, -r * 0.58), r * 0.46 * flap + r * 0.14, Color(1, 1, 1, 0.8))
	# body
	var body := PackedVector2Array()
	for i in 25:
		var a: float = float(i) / 24.0 * TAU
		body.append(p + Vector2(cos(a) * r * 1.05, sin(a) * r * 0.78))
	draw_colored_polygon(body, Color("#ffb300"))
	# stripes (clipped look via short thick lines inside body)
	for off in [-0.42, -0.02]:
		var sx: float = p.x + off * r * face
		var half_h: float = r * 0.72 * sqrt(maxf(0.05, 1.0 - off * off))
		draw_line(Vector2(sx, p.y - half_h), Vector2(sx, p.y + half_h), Color("#37474f"), r * 0.3)
	# stinger + face
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-r * 1.02 * face, -r * 0.16), p + Vector2(-r * 1.02 * face, r * 0.2),
		p + Vector2(-r * 1.34 * face, r * 0.02)]), Color("#37474f"))
	draw_circle(p + Vector2(r * 0.62 * face, -r * 0.22), r * 0.17, Color("#263238"))
	draw_circle(p + Vector2(r * 0.68 * face, -r * 0.28), r * 0.06, Color.WHITE)
	draw_arc(p + Vector2(r * 0.55 * face, r * 0.08), r * 0.24, 0.3, 2.2, 14, Color("#7a4a00"), r * 0.09)
	draw_circle(p + Vector2(r * 0.34 * face, r * 0.22), r * 0.15, Color(1, 0.55, 0.65, 0.65))
	# legs + pollen basket
	for lx in [-0.45, -0.05, 0.38]:
		draw_line(p + Vector2(lx * r * face, r * 0.66), p + Vector2((lx - 0.14) * r * face, r * 1.02), Color("#37474f"), r * 0.11)
	if with_pollen:
		draw_circle(p + Vector2(0.02 * r, r * 0.86), r * 0.34, Color("#fb8c00"))
		draw_circle(p + Vector2(-0.08 * r, r * 0.76), r * 0.13, Color("#ffd60a"))

func _draw_wasp(p: Vector2, r: float, ph: float) -> void:
	var face: float = 1.0 if player.x >= p.x else -1.0
	var flap: float = 0.5 + 0.5 * absf(sin(wing_t * 1.3 + ph))
	draw_circle(p + Vector2(0, -r * 0.55), r * 0.42 * flap + r * 0.12, Color(1, 1, 1, 0.55))
	var body := PackedVector2Array()
	for i in 21:
		var a: float = float(i) / 20.0 * TAU
		body.append(p + Vector2(cos(a) * r * 1.1, sin(a) * r * 0.68))
	draw_colored_polygon(body, Color("#ff7043"))
	draw_line(p + Vector2(-r * 0.18 * face, -r * 0.6), p + Vector2(-r * 0.18 * face, r * 0.6), Color("#37474f"), r * 0.26)
	draw_line(p + Vector2(r * 0.3 * face, -r * 0.55), p + Vector2(r * 0.3 * face, r * 0.55), Color("#37474f"), r * 0.22)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-r * 1.05 * face, -r * 0.12), p + Vector2(-r * 1.05 * face, r * 0.16),
		p + Vector2(-r * 1.5 * face, r * 0.02)]), Color("#37474f"))
	# angry brow + eye
	draw_line(p + Vector2(r * 0.42 * face, -r * 0.42), p + Vector2(r * 0.82 * face, -r * 0.14), Color("#263238"), r * 0.13)
	draw_circle(p + Vector2(r * 0.66 * face, -r * 0.08), r * 0.15, Color("#263238"))

func game_draw() -> void:
	# sun + meadow hills
	draw_circle(Vector2(W * 0.88, _field_top() - 6.0 * S), 44.0 * S, Color(1, 0.85, 0.25, 0.35))
	draw_circle(Vector2(W * 0.88, _field_top() - 6.0 * S), 32.0 * S, Color("#ffd60a"))
	draw_circle(Vector2(W * 0.08, H + 60.0 * S), W * 0.62, Color("#8fce6a"))
	draw_circle(Vector2(W * 0.95, H + 90.0 * S), W * 0.58, Color("#a8dd8f"))
	# grass tufts
	var gr := RandomNumberGenerator.new()
	gr.seed = 777
	for i in 36:
		var gx: float = gr.randf() * W
		var gy: float = H - gr.randf_range(8.0, 120.0) * S
		var sway: float = sin(time * 1.8 + gx * 0.03) * 5.0 * S
		draw_line(Vector2(gx, gy), Vector2(gx + sway, gy - 26.0 * S), Color("#5da24a"), 4.0 * S)
	# stems then flowers
	for i in flowers.size():
		var fl: Dictionary = flowers[i]
		var fp: Vector2 = fl["p"]
		draw_line(Vector2(fp.x, H - 18.0 * S), fp + Vector2(0, 26.0 * S), Color("#43a047"), 7.0 * S)
		draw_circle(Vector2(fp.x + 22.0 * S, lerpf(fp.y, H, 0.45)), 17.0 * S, Color("#66bb6a"))
	for i in flowers.size():
		var fl2: Dictionary = flowers[i]
		var is_source: bool = i == source_idx and not carrying
		var is_target: bool = carrying and i != source_idx
		if is_target:
			draw_arc(Vector2(fl2["p"]), 58.0 * S + sin(time * 4.0) * 5.0 * S, 0, TAU, 32, Color(1, 1, 1, 0.55), 3.5 * S)
		_draw_flower(Vector2(fl2["p"]), 40.0 * S, Color(fl2["petal"]), float(fl2["bloom"]), is_source)
		if is_source:
			text_center("POLLEN", Vector2(fl2["p"]) + Vector2(0, -84.0 * S), 23.0 * S, Color("#7a4a00"), 180.0 * S)
	# pollen trail
	for tr in trail:
		var a: float = 1.0 - float(tr["t"]) / 0.9
		draw_circle(Vector2(tr["p"]), 6.0 * S * a + 1.5, Color(1, 0.72, 0.1, a * 0.85))
	# rain clouds + streaks
	for rc in rains:
		var cp: Vector2 = rc["p"]
		for k in 16:
			var rx: float = cp.x - 96.0 * S + float(k) * 13.0 * S
			var ry: float = cp.y + 34.0 * S + fmod(time * 520.0 * S + float(k) * 47.0 * S, 260.0 * S)
			draw_line(Vector2(rx, ry), Vector2(rx - 7.0 * S, ry + 30.0 * S), Color(0.45, 0.75, 1.0, 0.65), 4.0 * S)
		draw_circle(cp + Vector2(-58, 6) * S, 44.0 * S, Color("#7d93a8"))
		draw_circle(cp + Vector2(0, -14) * S, 56.0 * S, Color("#93a9bd"))
		draw_circle(cp + Vector2(58, 6) * S, 44.0 * S, Color("#7d93a8"))
		rr(Rect2(cp + Vector2(-96, -2) * S, Vector2(192, 40) * S), Color("#869db1"), 20.0 * S)
	# wasps + bee
	for wp in wasps:
		_draw_wasp(Vector2(wp["p"]), 30.0 * S, float(wp["ph"]))
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_bee(player, 38.0 * S, 1.0 if vel.x >= -20.0 else -1.0, carrying)
	if carrying:
		rr(Rect2(W * 0.5 - 190.0 * S, top_y() + 188.0 * S, 380.0 * S, 48.0 * S), Color(0, 0, 0, 0.45), 24.0 * S)
		text_center("DELIVER TO A BLOOM!", Vector2(W * 0.5, top_y() + 212.0 * S), 25.0 * S, Color.WHITE, 380.0 * S)
	hud("SCORE  " + str(score))
	var hearts_str: String = ""
	for i in maxi(hearts, 0):
		hearts_str += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 330.0 * S, 50.0 * S),
		hearts_str + " BLOOMS " + str(done_count) + "/" + str(quota) + "  LV " + str(level), 23.0)
	chip(Rect2(W - margin() - 168.0 * S, top_y() + 66.0 * S, 168.0 * S, 50.0 * S),
		"☀ " + str(int(ceil(timer))) + "s", 25.0)
	if combo > 1:
		chip(Rect2(W * 0.5 - 96.0 * S, top_y() + 128.0 * S, 192.0 * S, 46.0 * S), "COMBO x" + str(combo), 24.0)
