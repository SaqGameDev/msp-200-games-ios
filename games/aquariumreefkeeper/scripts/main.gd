extends "res://scripts/framework.gd"
# Aquarium Reef Keeper — feed the fish, scrub the algae, decorate the reef, hit the care goals.

const DECOR := [
	{"name": "Coral", "cost": 40},
	{"name": "Sea Plant", "cost": 30},
	{"name": "Castle", "cost": 80},
	{"name": "Shell", "cost": 25},
	{"name": "Rock Arch", "cost": 60},
	{"name": "Treasure", "cost": 100},
]
const FISH_COLORS := [Color("#ff922b"), Color("#4dabf7"), Color("#ff6b9d"), Color("#ffd43b"), Color("#69db7c"), Color("#b197fc"), Color("#ff6b6b"), Color("#3bc9db"), Color("#ffa94d")]

var total_score: int = 0
var finished: bool = false
var fish: Array = [] # {p:Vector2 (tank fractions), v:Vector2, hunger, species, size, phase}
var pellets: Array = [] # {p, v}
var algae: Array = [] # {p (tank fractions), r}
var coins_bubbles: Array = [] # {p, t}
var decor_owned: Array = [false, false, false, false, false, false]
var coins: int = 60
var fed_count: int = 0
var cleaned_count: int = 0
var fed_goal: int = 8
var clean_goal: int = 5
var decor_goal: int = 2
var time_left: float = 170.0
var time_max: float = 170.0
var algae_t: float = 7.0
var coin_t: float = 11.0
var feed_cooldown: float = 0.0
var sad_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Aquarium Reef Keeper",
		"tagline": "Feed, clean and decorate a living reef!",
		"howto": "Tap the water to drop food — hungry fish will swim over and gobble it up. Green algae spots grow on the glass: tap them to scrub the tank clean. Happy fish sometimes release coin bubbles; tap those to collect coins.\n\nSpend coins on reef decorations in the shop. Decorations and a clean tank keep fish happy, while empty bellies make them miserable.\n\nComplete all three care goals — feedings, cleanings and decorations — before the day ends. If average happiness stays at rock bottom too long, the reef gives up. Later levels add fish, hungrier bellies and faster algae. F drops food, C scrubs algae, keys 1-6 buy decorations.",
		"seed": 5020, "sfx_base": 493.9,
		"music_notes": [493.9, 587.3, 739.99, 587.3, 659.3, 493.9],
		"palette": {"bg_top": Color("#042f4a"), "bg_bottom": Color("#0a6e8c"), "accent": Color("#ff8fab"), "accent2": Color("#ffd60a"), "panel": Color("#0b4a66")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 1.05, -r * 0.85), Vector2(r * 2.1, r * 1.7)), Color("#a5e8f5"), r * 0.18, Color.WHITE, int(r * 0.06))
	draw_rect(Rect2(c + Vector2(-r * 1.05, r * 0.55), Vector2(r * 2.1, r * 0.3)), Color("#f2d492"))
	_draw_decor(c + Vector2(-r * 0.62, r * 0.62), r * 0.42, 0)
	_draw_decor(c + Vector2(r * 0.68, r * 0.62), r * 0.4, 1)
	_draw_fish(c + Vector2(-r * 0.15, -r * 0.25), r * 0.52, 0, 1.0, 0.9)
	_draw_fish(c + Vector2(r * 0.45, r * 0.18), r * 0.38, 1, -1.0, 0.8)
	for i in 4:
		draw_arc(c + Vector2(-r * 0.7 + float(i) * r * 0.42, -r * 0.58 - float(i % 2) * r * 0.16), r * 0.09, 0, TAU, 14, Color(1, 1, 1, 0.85), r * 0.035)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	finished = false
	fish.clear()
	var count := mini(5 + level - 1, 9)
	for i in count:
		fish.append({
			"p": Vector2(rng.randf_range(0.12, 0.88), rng.randf_range(0.2, 0.68)),
			"v": Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.015, 0.015)),
			"hunger": rng.randf_range(0.35, 0.7),
			"species": i % FISH_COLORS.size(),
			"size": rng.randf_range(0.8, 1.25),
			"phase": rng.randf_range(0.0, TAU),
		})
	pellets.clear()
	algae.clear()
	coins_bubbles.clear()
	decor_owned = [false, false, false, false, false, false]
	coins = 55 + level * 10
	fed_count = 0
	cleaned_count = 0
	fed_goal = 7 + level * 2
	clean_goal = 4 + level
	decor_goal = mini(1 + level, 4)
	time_max = 165.0 + float(level) * 10.0
	time_left = time_max
	algae_t = 6.0
	coin_t = 10.0
	feed_cooldown = 0.0
	sad_t = 0.0
	_spawn_algae()
	_spawn_algae()
	set_hint("Tap the water to feed your fish!")

func setup_demo() -> void:
	total_score = 780
	score = 780
	coins = 96
	fed_count = 6
	cleaned_count = 3
	fed_goal = 9
	clean_goal = 5
	decor_goal = 2
	decor_owned = [true, true, false, true, false, false]
	time_max = 180.0
	time_left = 121.0
	algae_t = 20.0
	coin_t = 20.0
	var demo_p := [Vector2(0.24, 0.34), Vector2(0.48, 0.24), Vector2(0.68, 0.42), Vector2(0.36, 0.58), Vector2(0.8, 0.26), Vector2(0.58, 0.64)]
	for i in mini(demo_p.size(), fish.size()):
		fish[i]["p"] = demo_p[i]
		fish[i]["hunger"] = [0.82, 0.64, 0.45, 0.9, 0.55, 0.72][i]
	pellets = [
		{"p": Vector2(0.44, 0.3), "v": 0.03},
		{"p": Vector2(0.5, 0.36), "v": 0.03},
		{"p": Vector2(0.56, 0.28), "v": 0.03},
	]
	algae = [{"p": Vector2(0.12, 0.2), "r": 0.045}, {"p": Vector2(0.9, 0.55), "r": 0.038}]
	coins_bubbles = [{"p": Vector2(0.74, 0.3), "t": 0.0}]

func _decor_count() -> int:
	var n := 0
	for d in decor_owned:
		if bool(d):
			n += 1
	return n

func _cleanliness() -> float:
	return clampf(1.0 - float(algae.size()) * 0.14, 0.0, 1.0)

func _avg_hunger() -> float:
	if fish.is_empty():
		return 1.0
	var s := 0.0
	for f in fish:
		s += float(f["hunger"])
	return s / float(fish.size())

func _happiness() -> float:
	var decor_bonus := minf(0.3, float(_decor_count()) * 0.07)
	return clampf(_avg_hunger() * 0.55 + _cleanliness() * 0.3 + decor_bonus, 0.0, 1.0)

func _goals_done() -> bool:
	return fed_count >= fed_goal and cleaned_count >= clean_goal and _decor_count() >= decor_goal

func _spawn_algae() -> void:
	if algae.size() >= 8:
		return
	algae.append({"p": Vector2(rng.randf_range(0.06, 0.94), rng.randf_range(0.1, 0.8)), "r": rng.randf_range(0.032, 0.052)})

func game_update(delta: float) -> void:
	if finished:
		return
	time_left -= delta
	feed_cooldown = maxf(0.0, feed_cooldown - delta)
	if time_left <= 0.0:
		time_left = 0.0
		finished = true
		finish_game(false, "The day ended with care goals unfinished. Feed little and often, scrub algae early, and spend coin bubbles on decorations.", "Day Over")
		return
	# Pellets sink.
	for p in pellets:
		p["p"] = Vector2(p["p"]) + Vector2(0, float(p["v"]) * delta)
	pellets = pellets.filter(func(p): return Vector2(p["p"]).y < 0.92)
	# Fish swim, get hungry, chase food.
	var hunger_rate := (0.011 + float(level) * 0.0016)
	for f in fish:
		f["hunger"] = clampf(float(f["hunger"]) - hunger_rate * delta, 0.0, 1.0)
		var pos: Vector2 = f["p"]
		var vel: Vector2 = f["v"]
		var target := Vector2(-1, -1)
		var best_d := 10.0
		for p in pellets:
			var d := pos.distance_to(Vector2(p["p"]))
			if d < best_d:
				best_d = d
				target = Vector2(p["p"])
		if target.x >= 0.0 and float(f["hunger"]) < 0.97:
			vel = vel.lerp((target - pos).normalized() * 0.16, delta * 2.2)
			if best_d < 0.035:
				pellets.erase(_nearest_pellet(pos))
				f["hunger"] = clampf(float(f["hunger"]) + 0.34, 0.0, 1.0)
				fed_count += 1
				coins += 2
				total_score += 15
				score = total_score
				play_sfx("pop", 1.25)
				var sp := _tank_to_screen(pos)
				burst(sp, Color(1, 1, 1, 0.9), 7, 110.0)
				floater(sp + Vector2(0, -34) * S, "Yum!", Color("#ffe3ee"))
				_check_win()
				if finished:
					return
		else:
			# gentle wander with wall steering
			vel += Vector2(sin(time * 0.7 + float(f["phase"])), cos(time * 0.9 + float(f["phase"])) * 0.35) * delta * 0.02
			if pos.x < 0.1:
				vel.x += delta * 0.12
			if pos.x > 0.9:
				vel.x -= delta * 0.12
			if pos.y < 0.14:
				vel.y += delta * 0.05
			if pos.y > 0.78:
				vel.y -= delta * 0.05
			var speed := clampf(vel.length(), 0.02, 0.075)
			if vel.length() > 0.001:
				vel = vel.normalized() * speed
		pos += vel * delta
		pos.x = clampf(pos.x, 0.05, 0.95)
		pos.y = clampf(pos.y, 0.08, 0.85)
		f["p"] = pos
		f["v"] = vel
	# Algae grows.
	algae_t -= delta
	if algae_t <= 0.0:
		algae_t = maxf(5.0, 11.0 - float(level) * 0.8) * rng.randf_range(0.8, 1.3)
		_spawn_algae()
	# Happy fish release coin bubbles.
	coin_t -= delta
	if coin_t <= 0.0:
		coin_t = rng.randf_range(9.0, 15.0)
		if _happiness() > 0.45 and fish.size() > 0:
			var f: Dictionary = fish[rng.randi_range(0, fish.size() - 1)]
			coins_bubbles.append({"p": Vector2(f["p"]), "t": 0.0})
	for cb in coins_bubbles:
		cb["t"] = float(cb["t"]) + delta
		cb["p"] = Vector2(cb["p"]) + Vector2(sin(time * 3.0 + float(cb["t"]) * 4.0) * 0.008, -0.045) * delta
	coins_bubbles = coins_bubbles.filter(func(cb): return Vector2(cb["p"]).y > 0.05 and float(cb["t"]) < 14.0)
	# Misery check.
	if _happiness() < 0.16:
		sad_t += delta
		if sad_t > 18.0:
			finished = true
			finish_game(false, "The fish stayed miserable too long — empty bellies and dirty glass. Feed them, scrub the algae, add decorations!", "Unhappy Reef")
	else:
		sad_t = maxf(0.0, sad_t - delta * 2.0)

func _nearest_pellet(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 10.0
	for p in pellets:
		var d := pos.distance_to(Vector2(p["p"]))
		if d < best_d:
			best_d = d
			best = p
	return best

func _check_win() -> void:
	if finished or not _goals_done():
		return
	finished = true
	var bonus := int(time_left) + coins + int(_happiness() * 200.0)
	total_score += bonus
	score = total_score
	burst(Vector2(W * 0.36, H * 0.4), col("accent"), 30, 340.0)
	burst(Vector2(W * 0.36, H * 0.4), col("accent2"), 24, 270.0)
	finish_game(true, "All care goals complete! The reef glows at " + str(int(_happiness() * 100.0)) + "% happiness (+" + str(bonus) + " bonus). What a keeper!", "Thriving Reef!")

func _tank_rect() -> Rect2:
	return Rect2(margin(), top_y() + 96.0 * S, W * 0.655, H - top_y() - 124.0 * S)

func _tank_to_screen(p: Vector2) -> Vector2:
	var t := _tank_rect()
	return t.position + Vector2(p.x * t.size.x, p.y * t.size.y)

func _drop_food(at: Vector2) -> void:
	if feed_cooldown > 0.0 or finished:
		return
	feed_cooldown = 0.7
	for i in 3:
		pellets.append({"p": Vector2(clampf(at.x + rng.randf_range(-0.035, 0.035), 0.04, 0.96), clampf(at.y + rng.randf_range(-0.01, 0.03), 0.05, 0.85)), "v": rng.randf_range(0.025, 0.04)})
	play_sfx("splash", 1.2)
	burst(_tank_to_screen(at), Color(1, 1, 1, 0.85), 8, 120.0)

func _clean_algae(idx: int) -> void:
	if idx < 0 or idx >= algae.size():
		return
	var sp := _tank_to_screen(Vector2(algae[idx]["p"]))
	algae.remove_at(idx)
	cleaned_count += 1
	coins += 6
	total_score += 25
	score = total_score
	play_sfx("splash", 1.45)
	burst(sp, Color("#b2f2bb"), 14, 180.0)
	floater(sp + Vector2(0, -30) * S, "Clean! +$6", Color("#b2f2bb"))
	_check_win()

func game_press(pos: Vector2) -> void:
	if finished:
		return
	var tank := _tank_rect()
	if not tank.has_point(pos):
		return
	var frac := Vector2((pos.x - tank.position.x) / tank.size.x, (pos.y - tank.position.y) / tank.size.y)
	# coin bubble first
	for i in coins_bubbles.size():
		if _tank_to_screen(Vector2(coins_bubbles[i]["p"])).distance_to(pos) < 52.0 * S:
			coins_bubbles.remove_at(i)
			coins += 15
			total_score += 20
			score = total_score
			play_sfx("coin", 1.2)
			burst(pos, col("accent2"), 16, 220.0)
			floater(pos + Vector2(0, -36) * S, "+$15", col("accent2"))
			return
	# then algae
	for i in algae.size():
		var ar := float(algae[i]["r"]) * tank.size.x
		if _tank_to_screen(Vector2(algae[i]["p"])).distance_to(pos) < maxf(ar, 46.0 * S):
			_clean_algae(i)
			return
	_drop_food(frac)

func _buy_decor(idx: int) -> void:
	if finished or idx < 0 or idx >= DECOR.size():
		return
	if bool(decor_owned[idx]):
		play_sfx("click")
		set_hint(str(DECOR[idx]["name"]) + " is already in the reef.")
		return
	var cost := int(DECOR[idx]["cost"])
	if coins < cost:
		play_sfx("hit", 0.9)
		set_hint("Need $" + str(cost) + " for " + str(DECOR[idx]["name"]) + " — collect coin bubbles!")
		return
	coins -= cost
	decor_owned[idx] = true
	total_score += 40
	score = total_score
	play_sfx("coin", 1.05)
	var slot := _decor_slot(idx)
	burst(slot, col("accent"), 20, 240.0)
	floater(slot + Vector2(0, -70) * S, str(DECOR[idx]["name"]) + " placed!", Color("#ffe3ee"))
	_check_win()

func _decor_slot(idx: int) -> Vector2:
	var tank := _tank_rect()
	var fx := 0.1 + float(idx) * 0.16
	return Vector2(tank.position.x + tank.size.x * fx, tank.end.y - 34.0 * S)

func game_button(id: String) -> bool:
	if id.begins_with("decor_"):
		_buy_decor(int(id.trim_prefix("decor_")))
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_F:
		_drop_food(Vector2(0.5, 0.14))
	elif keycode == KEY_C:
		if algae.size() > 0:
			_clean_algae(0)
	elif keycode >= KEY_1 and keycode <= KEY_6:
		_buy_decor(keycode - KEY_1)

# ---------- drawing ----------
func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := float(i) * TAU / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw_fish(c: Vector2, sc: float, species: int, dir: float, hunger: float) -> void:
	var base: Color = FISH_COLORS[species % FISH_COLORS.size()]
	if hunger < 0.25:
		base = base.lerp(Color(0.65, 0.68, 0.72), 0.55)
	var wag := sin(time * 7.0 + c.x * 0.03 + c.y * 0.02) * sc * 0.16
	# tail
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-dir * sc * 0.72, 0),
		c + Vector2(-dir * sc * 1.3, -sc * 0.52 + wag),
		c + Vector2(-dir * sc * 1.18, wag * 0.4),
		c + Vector2(-dir * sc * 1.3, sc * 0.52 + wag),
	]), base.darkened(0.18))
	# body
	_ellipse(c, sc * 0.95, sc * 0.58, base)
	_ellipse(c + Vector2(dir * sc * 0.18, sc * 0.18), sc * 0.62, sc * 0.34, base.lightened(0.22))
	# stripes
	for k in 2:
		var sx := c.x - dir * sc * (0.05 + float(k) * 0.38)
		draw_line(Vector2(sx, c.y - sc * 0.36), Vector2(sx - dir * sc * 0.08, c.y + sc * 0.36), base.darkened(0.28), sc * 0.15)
	# dorsal + side fin
	draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.35, -sc * 0.48), c + Vector2(sc * 0.25, -sc * 0.5), c + Vector2(-sc * 0.05, -sc * 0.88)]), base.darkened(0.12))
	_ellipse(c + Vector2(-dir * sc * 0.05, sc * 0.22), sc * 0.3, sc * 0.16, base.darkened(0.2))
	# eye + mouth
	var eye := c + Vector2(dir * sc * 0.58, -sc * 0.14)
	draw_circle(eye, sc * 0.15, Color.WHITE)
	draw_circle(eye + Vector2(dir * sc * 0.04, 0), sc * 0.085, Color("#1c2733"))
	if hunger < 0.3:
		text_center("!", c + Vector2(0, -sc * 1.05 + sin(time * 5.0 + c.x) * 3.0 * S), sc * 0.62, col("accent2"), sc)
	elif hunger > 0.85:
		text_center("♥", c + Vector2(0, -sc * 1.0 + sin(time * 3.0 + c.x) * 3.0 * S), sc * 0.5, Color("#ff8fab"), sc)

func _draw_decor(base: Vector2, sc: float, idx: int) -> void:
	match idx:
		0: # coral
			for k in 5:
				var bx := base.x + (float(k) - 2.0) * sc * 0.34
				var top := base + Vector2((float(k) - 2.0) * sc * 0.22, -sc * (0.85 + 0.28 * sin(float(k) * 1.7)))
				draw_line(Vector2(bx, base.y), top, Color("#ff7b9c"), sc * 0.22)
				draw_circle(top, sc * 0.17, Color("#ffa8c0"))
				draw_line(top, top + Vector2(sc * 0.3, -sc * 0.3), Color("#ff7b9c"), sc * 0.14)
		1: # sea plant
			for k in 5:
				var bx := base.x + (float(k) - 2.0) * sc * 0.3
				var sway := sin(time * 1.6 + float(k) * 1.2 + base.x * 0.01) * sc * 0.16
				var mid := Vector2(bx + sway * 0.5, base.y - sc * 0.7)
				var top := Vector2(bx + sway, base.y - sc * 1.45)
				draw_line(Vector2(bx, base.y), mid, Color("#2e9e6b"), sc * 0.16)
				draw_line(mid, top, Color("#37b75c"), sc * 0.13)
				_ellipse(top, sc * 0.16, sc * 0.09, Color("#69db7c"))
		2: # castle
			rr(Rect2(base + Vector2(-sc * 0.72, -sc * 0.95), Vector2(sc * 1.44, sc * 0.95)), Color("#c9b8a3"), sc * 0.08)
			for sx in [-0.72, 0.72]:
				rr(Rect2(base + Vector2(sx * sc - sc * 0.24, -sc * 1.5), Vector2(sc * 0.48, sc * 1.5)), Color("#b8a48c"), sc * 0.07)
				draw_colored_polygon(PackedVector2Array([base + Vector2(sx * sc - sc * 0.32, -sc * 1.48), base + Vector2(sx * sc + sc * 0.32, -sc * 1.48), base + Vector2(sx * sc, -sc * 1.95)]), Color("#e63946"))
			rr(Rect2(base + Vector2(-sc * 0.24, -sc * 0.62), Vector2(sc * 0.48, sc * 0.62)), Color("#5a4632"), sc * 0.2)
			rr(Rect2(base + Vector2(-sc * 0.15, -sc * 0.85), Vector2(sc * 0.3, sc * 0.3)), Color("#ffe9a8"), sc * 0.06)
		3: # shell
			for k in 5:
				var a := PI * (1.08 + float(k) * 0.21)
				var tip := base + Vector2(cos(a) * sc * 0.85, sin(a) * sc * 0.85 - sc * 0.05)
				draw_line(base, tip, Color("#ffb3c7"), sc * 0.3)
			_ellipse(base + Vector2(0, -sc * 0.12), sc * 0.55, sc * 0.42, Color("#ffd6e3"))
			draw_circle(base + Vector2(0, -sc * 0.3), sc * 0.17, Color.WHITE)
		4: # rock arch
			for o in [Vector2(-0.62, -0.25), Vector2(-0.55, -0.75), Vector2(0, -1.02), Vector2(0.55, -0.75), Vector2(0.62, -0.25)]:
				draw_circle(base + o * sc, sc * 0.42, Color("#8d99ae"))
				draw_circle(base + o * sc + Vector2(-sc * 0.12, -sc * 0.14), sc * 0.2, Color("#aab6c8"))
			draw_circle(base + Vector2(0, -sc * 1.28), sc * 0.14, Color("#ff8fab"))
		_: # treasure chest
			rr(Rect2(base + Vector2(-sc * 0.68, -sc * 0.62), Vector2(sc * 1.36, sc * 0.62)), Color("#8a5a3a"), sc * 0.08)
			draw_arc(base + Vector2(0, -sc * 0.6), sc * 0.68, PI, TAU, 20, Color("#a9744f"), sc * 0.42)
			for k in 4:
				draw_circle(base + Vector2((float(k) - 1.5) * sc * 0.34, -sc * 0.78), sc * 0.16, col("accent2"))
			rr(Rect2(base + Vector2(-sc * 0.13, -sc * 0.72), Vector2(sc * 0.26, sc * 0.36)), col("accent2"), sc * 0.05)
			text_center("✦", base + Vector2(sc * 0.5, -sc * 1.15 + sin(time * 4.0) * 3.0 * S), sc * 0.5, col("accent2"), sc)

func _meter(rect: Rect2, label: String, frac: float, color: Color) -> void:
	text_left(label, Vector2(rect.position.x, rect.get_center().y), 23.0 * S, Color.WHITE)
	var bar := Rect2(rect.position + Vector2(132.0 * S, -11.0 * S), Vector2(rect.size.x - 132.0 * S, 22.0 * S))
	rr(bar, Color(0, 0, 0, 0.4), 11.0 * S)
	rr(Rect2(bar.position, Vector2(bar.size.x * clampf(frac, 0.0, 1.0), bar.size.y)), color, 11.0 * S)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 430.0 * S, top_y(), 340.0 * S, 54.0 * S), "● $" + str(coins) + "   ⏱ " + str(int(ceil(time_left))) + "s", 26.0)
	var tank := _tank_rect()
	# Tank glass + water + light rays
	rr(tank.grow(10.0 * S), Color("#123a52"), 24.0 * S, Color(1, 1, 1, 0.35), 3)
	for i in 16:
		var c := Color("#2a9dc4").lerp(Color("#0b5e84"), float(i) / 15.0)
		draw_rect(Rect2(tank.position + Vector2(0, tank.size.y * float(i) / 16.0), Vector2(tank.size.x, tank.size.y / 16.0 + 2.0)), c)
	for i in 4:
		var rx := tank.position.x + tank.size.x * (0.14 + float(i) * 0.24) + sin(time * 0.5 + float(i)) * 14.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(rx, tank.position.y), Vector2(rx + 54.0 * S, tank.position.y), Vector2(rx + 130.0 * S, tank.end.y), Vector2(rx + 30.0 * S, tank.end.y)]), Color(1, 1, 1, 0.055))
	# surface shimmer
	for i in 12:
		var sx := tank.position.x + tank.size.x * float(i) / 11.0
		draw_arc(Vector2(sx, tank.position.y + 10.0 * S + sin(time * 2.4 + float(i) * 1.4) * 3.0 * S), 26.0 * S, PI * 1.1, PI * 1.9, 12, Color(1, 1, 1, 0.35), 3.0 * S)
	# sand + pebbles + background plants
	draw_rect(Rect2(tank.position + Vector2(0, tank.size.y - 52.0 * S), Vector2(tank.size.x, 52.0 * S)), Color("#f2d492"))
	var pr := RandomNumberGenerator.new()
	pr.seed = 5020
	for i in 26:
		var pp := tank.position + Vector2(pr.randf() * tank.size.x, tank.size.y - pr.randf_range(6.0, 44.0) * S)
		_ellipse(pp, pr.randf_range(7.0, 15.0) * S, 5.0 * S, Color("#e3c07e") if i % 2 == 0 else Color("#cbb27a"))
	for i in 5:
		_draw_decor(Vector2(tank.position.x + tank.size.x * (0.04 + float(i) * 0.24), tank.end.y - 28.0 * S), 26.0 * S, 1)
	# owned decorations
	for i in DECOR.size():
		if bool(decor_owned[i]):
			_draw_decor(_decor_slot(i), 52.0 * S, i)
	# algae on glass
	for a in algae:
		var ap := _tank_to_screen(Vector2(a["p"]))
		var ar := float(a["r"]) * tank.size.x
		for k in 5:
			var o := Vector2(cos(float(k) * 2.4), sin(float(k) * 2.4)) * ar * 0.42
			draw_circle(ap + o, ar * 0.55, Color(0.35, 0.75, 0.35, 0.55))
		draw_circle(ap, ar * 0.5, Color(0.45, 0.85, 0.4, 0.6))
	# pellets
	for p in pellets:
		draw_circle(_tank_to_screen(Vector2(p["p"])), 7.0 * S, Color("#a9744f"))
		draw_circle(_tank_to_screen(Vector2(p["p"])) + Vector2(-2, -2) * S, 2.5 * S, Color("#d9a05b"))
	# fish
	for f in fish:
		var sp := _tank_to_screen(Vector2(f["p"]))
		var dir := 1.0 if Vector2(f["v"]).x >= 0.0 else -1.0
		_draw_fish(sp, 40.0 * S * float(f["size"]), int(f["species"]), dir, float(f["hunger"]))
	# ambient bubbles
	var br := RandomNumberGenerator.new()
	br.seed = 777
	for i in 22:
		var bx := tank.position.x + br.randf() * tank.size.x
		var by := tank.end.y - fmod(br.randf() * tank.size.y + time * (26.0 + br.randf() * 30.0) * S, tank.size.y)
		draw_arc(Vector2(bx, by), br.randf_range(3.0, 8.0) * S, 0, TAU, 12, Color(1, 1, 1, 0.4), 2.0 * S)
	# coin bubbles
	for cb in coins_bubbles:
		var cp := _tank_to_screen(Vector2(cb["p"]))
		draw_circle(cp, 30.0 * S, Color(1, 1, 1, 0.22))
		draw_arc(cp, 30.0 * S, 0, TAU, 24, Color(1, 1, 1, 0.75), 3.0 * S)
		draw_circle(cp, 19.0 * S, col("accent2"))
		text_center("$", cp, 28.0 * S, Color("#8a6d00"), 44.0 * S)
	# glass shine
	draw_colored_polygon(PackedVector2Array([tank.position + Vector2(tank.size.x * 0.06, 0), tank.position + Vector2(tank.size.x * 0.2, 0), tank.position + Vector2(tank.size.x * 0.05, tank.size.y), tank.position + Vector2(0, tank.size.y)]), Color(1, 1, 1, 0.07))
	# Right panel: goals, meters, shop
	var px := margin() + W * 0.655 + 26.0 * S
	var pw := W - margin() - px
	var goals := Rect2(px, top_y() + 96.0 * S, pw, 188.0 * S)
	rr(goals, Color(col("panel"), 0.97), 22.0 * S, col("accent"), 3)
	text_left("CARE GOALS", goals.position + Vector2(24, 38) * S, 29.0 * S, Color.WHITE)
	var goal_lines := [
		["Feed fish", fed_count, fed_goal],
		["Clean algae", cleaned_count, clean_goal],
		["Decorations", _decor_count(), decor_goal],
	]
	var ly := goals.position.y + 84.0 * S
	for g in goal_lines:
		var ok: bool = int(g[1]) >= int(g[2])
		draw_circle(Vector2(goals.position.x + 34.0 * S, ly), 13.0 * S, Color("#7bf1a8") if ok else Color(1, 1, 1, 0.25))
		text_center("✓" if ok else "•", Vector2(goals.position.x + 34.0 * S, ly), 24.0 * S, Color("#14532d") if ok else Color.WHITE, 40.0 * S)
		text_left(str(g[0]), Vector2(goals.position.x + 60.0 * S, ly), 27.0 * S, Color("#b2f2bb") if ok else Color.WHITE)
		text_right(str(mini(int(g[1]), int(g[2]))) + "/" + str(int(g[2])), Vector2(goals.end.x - 24.0 * S, ly), 28.0 * S, col("accent2"))
		ly += 40.0 * S
	var my := goals.end.y + 18.0 * S
	_meter(Rect2(px + 6.0 * S, my, pw - 12.0 * S, 40.0 * S), "HAPPY", _happiness(), Color("#ff8fab"))
	_meter(Rect2(px + 6.0 * S, my + 44.0 * S, pw - 12.0 * S, 40.0 * S), "CLEAN", _cleanliness(), Color("#69db7c"))
	_meter(Rect2(px + 6.0 * S, my + 88.0 * S, pw - 12.0 * S, 40.0 * S), "FED", _avg_hunger(), Color("#ffb703"))
	if sad_t > 2.0:
		text_center("⚠ Fish are miserable! Feed & clean!", Vector2(px + pw / 2.0, my + 140.0 * S), 24.0 * S, Color("#ff8787"), pw)
	# shop grid 2 x 3
	var sy := my + 150.0 * S
	text_left("REEF SHOP", Vector2(px + 6.0 * S, sy), 27.0 * S, Color.WHITE)
	sy += 22.0 * S
	var cell_w := (pw - 14.0 * S) / 2.0
	var cell_h := (bottom_y() - 14.0 * S - sy - 2.0 * 12.0 * S) / 3.0
	for i in DECOR.size():
		var rect := Rect2(px + float(i % 2) * (cell_w + 14.0 * S), sy + float(i / 2) * (cell_h + 12.0 * S), cell_w, cell_h)
		var owned: bool = bool(decor_owned[i])
		var afford: bool = coins >= int(DECOR[i]["cost"])
		var base := Color("#147d64") if owned else (Color(col("panel"), 0.96) if afford else Color(col("panel"), 0.55))
		add_button("decor_" + str(i), rect, "", base, Color.WHITE, 24.0)
		_draw_decor(Vector2(rect.position.x + rect.size.x * 0.27, rect.end.y - 12.0 * S), cell_h * 0.34, i)
		var tx := rect.position.x + rect.size.x * 0.46
		text_left(str(DECOR[i]["name"]), Vector2(tx, rect.get_center().y - 18.0 * S), 19.0 * S if str(DECOR[i]["name"]).length() > 7 else 22.0 * S, Color.WHITE)
		text_left("OWNED ✓" if owned else "$" + str(int(DECOR[i]["cost"])), Vector2(tx, rect.get_center().y + 18.0 * S), 21.0 * S, Color("#b2f2bb") if owned else col("accent2"))
