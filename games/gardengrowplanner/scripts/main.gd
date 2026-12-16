extends "res://scripts/framework.gd"
# Garden Grow Planner — plan sunny/shady beds, fill harvest orders, fend off weeds and pests.

# name, seed cost, grow seconds, sell value, light need: 1 sun, 0 any, -1 shade
const PLANTS := [
	{"name": "Tomato", "cost": 8, "grow": 24.0, "value": 26, "light": 1, "color": Color("#e63946")},
	{"name": "Carrot", "cost": 6, "grow": 18.0, "value": 18, "light": 0, "color": Color("#f07d1a")},
	{"name": "Sunflower", "cost": 10, "grow": 30.0, "value": 36, "light": 1, "color": Color("#ffd43b")},
	{"name": "Berry", "cost": 9, "grow": 26.0, "value": 32, "light": -1, "color": Color("#9b5de5")},
	{"name": "Herb", "cost": 5, "grow": 15.0, "value": 15, "light": -1, "color": Color("#37b75c")},
]

var total_score: int = 0
var finished: bool = false
var cols: int = 4
var rows: int = 5
var beds: Array = [] # {plant:-1, growth, water 0..1, weed, pest, prune, pruned}
var coins: int = 60
var selected: int = 0
var orders: Array = [] # {plant, need, got}
var time_left: float = 200.0
var time_max: float = 200.0
var event_t: float = 16.0
var harvested: int = 0

func config() -> Dictionary:
	return {
		"title": "Garden Grow Planner",
		"tagline": "Plan the beds, fill the orders, beat the weeds!",
		"howto": "Neighbours place harvest orders at the top. Pick a seed, tap an empty bed to plant, tap the plant to water it, and tap again when it sparkles to harvest.\n\nPlanning matters: the top beds are sunny and the bottom beds are shady. Sun-lovers (tomato, sunflower) grow fast up top, shade-lovers (berry, herb) thrive below, and carrots grow anywhere. A thirsty plant stops growing, so keep the soil dark and damp.\n\nWeeds block empty beds, pests stall plants, and bushy plants ask for a prune — tap to fix each. Fill every order before the season timer ends. Bigger gardens and bigger orders arrive each level. Keys 1-5 choose seeds.",
		"seed": 4919, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#14532d"), "bg_bottom": Color("#65a30d"), "accent": Color("#facc15"), "accent2": Color("#fb7185"), "panel": Color("#365314")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#fef9c3"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.55), r * 0.3, Color("#ffd43b"))
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.3), Vector2(r * 1.9, r * 0.62)), Color("#7a4c2a"), r * 0.14)
	_draw_plant(c + Vector2(-r * 0.5, r * 0.55), r * 0.55, 2, 1.0)
	_draw_plant(c + Vector2(r * 0.08, r * 0.6), r * 0.5, 0, 1.0)
	_draw_plant(c + Vector2(r * 0.62, r * 0.62), r * 0.46, 3, 1.0)
	# watering can
	var wp := c + Vector2(-r * 0.78, -r * 0.28)
	rr(Rect2(wp + Vector2(-r * 0.24, -r * 0.18), Vector2(r * 0.48, r * 0.4)), Color("#4dabf7"), r * 0.08)
	draw_line(wp + Vector2(r * 0.2, -r * 0.05), wp + Vector2(r * 0.52, -r * 0.3), Color("#4dabf7"), r * 0.11)
	for i in 3:
		draw_circle(wp + Vector2(r * (0.58 + float(i) * 0.1), -r * 0.18 + float(i) * r * 0.16), r * 0.05, Color("#74c0fc"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	finished = false
	cols = 4 if level == 1 else 5
	rows = 5 if level < 3 else 6
	beds.clear()
	for i in cols * rows:
		beds.append(_empty_bed())
	coins = 55 + level * 5
	selected = 0
	harvested = 0
	_make_orders()
	time_max = 190.0 + float(level) * 15.0
	time_left = time_max
	event_t = 18.0
	# Two starter plants so watering is obvious.
	beds[1] = {"plant": 0, "growth": 0.35, "water": 0.25, "weed": false, "pest": false, "prune": false, "pruned": false}
	var shade_i := (rows - 1) * cols + 1
	beds[shade_i] = {"plant": 4, "growth": 0.5, "water": 0.8, "weed": false, "pest": false, "prune": false, "pruned": false}
	set_hint("Sunny beds up top, shady beds below — plan your planting!")

func setup_demo() -> void:
	total_score = 640
	score = 640
	cols = 5
	rows = 5
	beds.clear()
	for i in cols * rows:
		beds.append(_empty_bed())
	var demo := [
		[2, 1.0, 0.8], [0, 0.72, 0.6], [0, 0.4, 0.15], [1, 0.85, 0.7], [-1, 0.0, 0.0],
		[1, 0.55, 0.5], [2, 0.62, 0.75], [-1, 0.0, 0.0], [0, 1.0, 0.65], [1, 0.3, 0.2],
		[4, 0.8, 0.7], [3, 0.45, 0.6], [1, 1.0, 0.8], [4, 0.35, 0.45], [-1, 0.0, 0.0],
		[3, 0.9, 0.7], [4, 1.0, 0.6], [3, 0.6, 0.25], [-1, 0.0, 0.0], [4, 0.5, 0.8],
		[3, 0.25, 0.55], [-1, 0.0, 0.0], [4, 0.68, 0.7], [3, 1.0, 0.75], [1, 0.48, 0.6],
	]
	for i in mini(demo.size(), beds.size()):
		beds[i] = {"plant": int(demo[i][0]), "growth": float(demo[i][1]), "water": float(demo[i][2]), "weed": false, "pest": false, "prune": false, "pruned": true}
	beds[7]["weed"] = true
	beds[11]["pest"] = true
	beds[16]["prune"] = true
	beds[16]["pruned"] = false
	orders = [{"plant": 0, "need": 3, "got": 2}, {"plant": 3, "need": 3, "got": 1}, {"plant": 2, "need": 2, "got": 1}]
	coins = 84
	selected = 2
	harvested = 7
	time_max = 220.0
	time_left = 143.0
	event_t = 30.0

func _empty_bed() -> Dictionary:
	return {"plant": -1, "growth": 0.0, "water": 0.0, "weed": false, "pest": false, "prune": false, "pruned": false}

func _make_orders() -> void:
	orders.clear()
	var pool: Array = [0, 1, 2, 3, 4]
	pool.shuffle()
	var base := 2 + level
	for i in 3:
		orders.append({"plant": int(pool[i]), "need": base + (1 if i == 0 else 0), "got": 0})

func _row_light(row: int) -> int:
	# 1 sunny (top), 0 mixed (middle), -1 shady (bottom)
	if row < 2:
		return 1
	if row >= rows - 2:
		return -1
	return 0

func _light_mult(plant: int, row: int) -> float:
	var need := int(PLANTS[plant]["light"])
	var light := _row_light(row)
	if need == 0 or light == 0:
		return 1.0
	return 1.45 if need == light else 0.5

func game_update(delta: float) -> void:
	if finished:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		finished = true
		finish_game(false, "The season ended with orders unfilled. Plant for the light — sun-lovers up top, shade-lovers below — and harvest the moment plants sparkle.", "Season Over")
		return
	for i in beds.size():
		var b: Dictionary = beds[i]
		if int(b["plant"]) < 0:
			continue
		b["water"] = maxf(0.0, float(b["water"]) - delta / 26.0)
		if float(b["growth"]) >= 1.0 or bool(b["pest"]) or bool(b["prune"]):
			continue
		if float(b["water"]) <= 0.02:
			continue
		var row := floori(float(i) / float(cols))
		var rate := _light_mult(int(b["plant"]), row) / float(PLANTS[int(b["plant"])]["grow"])
		var was := float(b["growth"])
		b["growth"] = minf(1.0, was + delta * rate)
		if was < 0.55 and float(b["growth"]) >= 0.55 and not bool(b["pruned"]) and rng.randf() < 0.55:
			b["prune"] = true
			set_hint("A " + str(PLANTS[int(b["plant"])]["name"]).to_lower() + " needs pruning — tap the scissors!")
		if was < 1.0 and float(b["growth"]) >= 1.0:
			play_sfx("pop", 1.45)
	# Weeds and pests arrive over time.
	event_t -= delta
	if event_t <= 0.0:
		event_t = maxf(9.0, 20.0 - float(level) * 1.6) * rng.randf_range(0.8, 1.25)
		_spawn_event()
	# Soft-lock guard.
	if coins < 5:
		var any_plant := false
		for b in beds:
			if int(b["plant"]) >= 0:
				any_plant = true
		if not any_plant and not finished:
			finished = true
			finish_game(false, "Out of coins with empty beds. Keep a few coins back for seeds, and sell spare harvests.", "Empty Purse")

func _spawn_event() -> void:
	var empties: Array = []
	var planted: Array = []
	for i in beds.size():
		if int(beds[i]["plant"]) < 0 and not bool(beds[i]["weed"]):
			empties.append(i)
		elif int(beds[i]["plant"]) >= 0 and float(beds[i]["growth"]) < 1.0 and not bool(beds[i]["pest"]):
			planted.append(i)
	if planted.size() > 0 and (empties.is_empty() or rng.randf() < 0.45):
		var i := int(planted[rng.randi_range(0, planted.size() - 1)])
		beds[i]["pest"] = true
		play_sfx("hit", 0.7)
		set_hint("Pests! Tap the bug to shoo it away.")
	elif empties.size() > 0:
		var i := int(empties[rng.randi_range(0, empties.size() - 1)])
		beds[i]["weed"] = true
		play_sfx("pop", 0.65)
		set_hint("A weed sprouted — tap it to pull it out.")

func _grid_rect() -> Rect2:
	var top := top_y() + 262.0 * S
	return Rect2(margin() + 44.0 * S, top, W - 2.0 * margin() - 44.0 * S, H * 0.47)

func _bed_rect(i: int) -> Rect2:
	var gr := _grid_rect()
	var cw := gr.size.x / float(cols)
	var ch := gr.size.y / float(rows)
	return Rect2(gr.position + Vector2(float(i % cols) * cw, float(floori(float(i) / float(cols))) * ch), Vector2(cw, ch)).grow(-5.0 * S)

func game_press(pos: Vector2) -> void:
	if finished:
		return
	for i in beds.size():
		if _bed_rect(i).has_point(pos):
			_tap_bed(i)
			return

func _tap_bed(i: int) -> void:
	var b: Dictionary = beds[i]
	var c := _bed_rect(i).get_center()
	if bool(b["weed"]):
		b["weed"] = false
		play_sfx("pop", 0.9)
		burst(c, Color("#69db7c"), 10, 160.0)
		floater(c + Vector2(0, -30) * S, "Weeded!", Color("#b2f2bb"))
		return
	if int(b["plant"]) < 0:
		var cost := int(PLANTS[selected]["cost"])
		if coins < cost:
			play_sfx("hit", 0.9)
			set_hint("Not enough coins for " + str(PLANTS[selected]["name"]).to_lower() + " seeds.")
			return
		coins -= cost
		beds[i] = {"plant": selected, "growth": 0.02, "water": 0.35, "weed": false, "pest": false, "prune": false, "pruned": false}
		play_sfx("pop", 0.95)
		burst(c, Color("#8a5a33"), 9, 140.0)
		var row := floori(float(i) / float(cols))
		var mult := _light_mult(selected, row)
		if mult > 1.2:
			set_hint(str(PLANTS[selected]["name"]) + " loves this spot! Fast growth.")
		elif mult < 0.8:
			set_hint(str(PLANTS[selected]["name"]) + " struggles in this light...")
		return
	if bool(b["pest"]):
		b["pest"] = false
		play_sfx("bounce", 1.3)
		burst(c, Color("#b197fc"), 12, 200.0)
		floater(c + Vector2(0, -30) * S, "Shoo!", Color("#d0bfff"))
		return
	if bool(b["prune"]):
		b["prune"] = false
		b["pruned"] = true
		b["growth"] = minf(1.0, float(b["growth"]) + 0.08)
		play_sfx("shoot", 1.4)
		burst(c, Color("#69db7c"), 12, 190.0)
		floater(c + Vector2(0, -30) * S, "Pruned!", Color("#b2f2bb"))
		return
	if float(b["growth"]) >= 1.0:
		_harvest(i)
		return
	# otherwise water
	b["water"] = 1.0
	play_sfx("splash", 1.25)
	for k in 8:
		burst(c + Vector2(rng.randf_range(-36.0, 36.0) * S, -34.0 * S), Color("#4db8e8"), 2, 80.0)

func _harvest(i: int) -> void:
	var plant := int(beds[i]["plant"])
	var value := int(PLANTS[plant]["value"])
	var c := _bed_rect(i).get_center()
	var filled := false
	for o in orders:
		if int(o["plant"]) == plant and int(o["got"]) < int(o["need"]):
			o["got"] = int(o["got"]) + 1
			filled = true
			break
	coins += value
	harvested += 1
	var gain := value + (30 if filled else 0)
	total_score += gain
	score = total_score
	beds[i] = _empty_bed()
	play_sfx("coin", 1.15)
	burst(c, PLANTS[plant]["color"], 18, 240.0)
	floater(c + Vector2(0, -42) * S, "+" + str(gain) + (" ORDER!" if filled else ""), col("accent"))
	if _orders_done() and not finished:
		finished = true
		var bonus := int(time_left) + coins
		total_score += bonus
		score = total_score
		finish_game(true, "Every order filled with " + str(int(time_left)) + "s of season to spare (+" + str(bonus) + " bonus). The village eats well tonight!", "Bountiful Garden!")

func _orders_done() -> bool:
	for o in orders:
		if int(o["got"]) < int(o["need"]):
			return false
	return true

func game_button(id: String) -> bool:
	if id.begins_with("seed_"):
		selected = clampi(int(id.trim_prefix("seed_")), 0, PLANTS.size() - 1)
		play_sfx("click", 1.12)
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode >= KEY_1 and keycode <= KEY_5:
		game_button("seed_" + str(keycode - KEY_1))

# ---------- drawing ----------
func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := float(i) * TAU / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw_plant(c: Vector2, sc: float, plant: int, growth: float) -> void:
	var g := clampf(growth, 0.0, 1.0)
	if g < 0.2:
		draw_line(c, c + Vector2(0, -sc * 0.4), Color("#2e9e4f"), maxf(3.0, sc * 0.09))
		_ellipse(c + Vector2(-sc * 0.2, -sc * 0.48), sc * 0.2, sc * 0.12, Color("#37b75c"))
		_ellipse(c + Vector2(sc * 0.2, -sc * 0.56), sc * 0.2, sc * 0.12, Color("#2e9e4f"))
		return
	match plant:
		0: # tomato bush
			for o in [Vector2(-0.42, -0.35), Vector2(0.42, -0.35), Vector2(0, -0.72), Vector2(-0.2, -0.08), Vector2(0.24, -0.1)]:
				draw_circle(c + o * sc * (0.55 + 0.45 * g), sc * 0.34 * g + 3.0, Color("#2e9e4f"))
			if g > 0.55:
				for o in [Vector2(-0.45, -0.3), Vector2(0.1, -0.62), Vector2(0.48, -0.18)]:
					draw_circle(c + o * sc, sc * 0.17 * g + 2.0, Color("#e63946"))
					draw_circle(c + o * sc + Vector2(-sc * 0.05, -sc * 0.05), sc * 0.05, Color(1, 1, 1, 0.7))
		1: # carrot tops
			for k in 5:
				var a := -PI / 2.0 + (float(k) - 2.0) * 0.38
				var tip := c + Vector2(cos(a), sin(a)) * sc * (0.4 + 0.55 * g)
				draw_line(c, tip, Color("#2e9e4f"), maxf(3.0, sc * 0.09))
				draw_circle(tip, sc * 0.12, Color("#37b75c"))
			if g > 0.5:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.3 * g, sc * 0.02), c + Vector2(sc * 0.3 * g, sc * 0.02), c + Vector2(0, sc * 0.55 * g)]), Color("#f07d1a"))
		2: # sunflower
			var sway := sin(time * 1.8 + c.x * 0.02) * sc * 0.05 * g
			var head := c + Vector2(sway, -sc * (0.45 + 0.52 * g))
			draw_line(c, head, Color("#2e7d46"), maxf(4.0, sc * 0.11))
			_ellipse(c + Vector2(-sc * 0.32, -sc * 0.45 * g), sc * 0.3 * g + 2.0, sc * 0.14, Color("#37b75c"))
			_ellipse(c + Vector2(sc * 0.32, -sc * 0.7 * g), sc * 0.3 * g + 2.0, sc * 0.14, Color("#2e9e4f"))
			if g > 0.45:
				for i in 10:
					var a := float(i) * TAU / 10.0
					_ellipse(head + Vector2(cos(a), sin(a)) * sc * 0.34 * g, sc * 0.17 * g + 2.0, sc * 0.1 * g + 1.0, Color("#ffd43b"))
				draw_circle(head, sc * 0.26 * g + 2.0, Color("#7a4c2a"))
		3: # berry bush
			for o in [Vector2(-0.4, -0.3), Vector2(0.4, -0.3), Vector2(0, -0.62), Vector2(0, -0.05)]:
				draw_circle(c + o * sc * (0.55 + 0.45 * g), sc * 0.36 * g + 3.0, Color("#2f7d4f"))
			if g > 0.5:
				for o in [Vector2(-0.42, -0.42), Vector2(0.05, -0.7), Vector2(0.45, -0.3), Vector2(-0.1, -0.15), Vector2(0.3, -0.55)]:
					draw_circle(c + o * sc, sc * 0.11 * g + 2.0, Color("#9b5de5"))
					draw_circle(c + o * sc + Vector2(-sc * 0.03, -sc * 0.03), sc * 0.035, Color(1, 1, 1, 0.8))
		_: # herb tuft
			for k in 7:
				var a := -PI / 2.0 + (float(k) - 3.0) * 0.3
				var tip := c + Vector2(cos(a), sin(a)) * sc * (0.35 + 0.6 * g)
				draw_line(c, tip, Color("#37b75c") if k % 2 == 0 else Color("#2e9e4f"), maxf(3.0, sc * 0.1))
				_ellipse(tip, sc * 0.13, sc * 0.08, Color("#69db7c"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# coins + season timer
	var hy := top_y() + 74.0 * S
	chip(Rect2(margin(), hy, 220.0 * S, 52.0 * S), "● COINS  " + str(coins), 26.0)
	chip(Rect2(W - margin() - 250.0 * S, hy, 250.0 * S, 52.0 * S), "SEASON  " + str(int(ceil(time_left))) + "s", 26.0)
	var tbar := Rect2(margin(), hy + 62.0 * S, W - 2.0 * margin(), 12.0 * S)
	rr(tbar, Color(0, 0, 0, 0.35), 6.0 * S)
	rr(Rect2(tbar.position, Vector2(tbar.size.x * clampf(time_left / time_max, 0.0, 1.0), tbar.size.y)), col("accent"), 6.0 * S)
	# Orders card
	var card := Rect2(margin(), hy + 88.0 * S, W - 2.0 * margin(), 92.0 * S)
	rr(card, Color(col("panel"), 0.97), 22.0 * S, col("accent"), 3)
	text_left("ORDERS", card.position + Vector2(24, 46) * S, 28.0 * S, Color.WHITE)
	var ox := card.position.x + 170.0 * S
	var ow := (card.size.x - 190.0 * S) / 3.0
	for i in orders.size():
		var o: Dictionary = orders[i]
		var done: bool = int(o["got"]) >= int(o["need"])
		var c := Vector2(ox + float(i) * ow + 34.0 * S, card.get_center().y + 14.0 * S)
		_draw_plant(c, 30.0 * S, int(o["plant"]), 1.0)
		text_left(str(PLANTS[int(o["plant"])]["name"]), Vector2(c.x + 40.0 * S, card.get_center().y - 18.0 * S), 23.0 * S, Color("#b2f2bb") if done else Color.WHITE)
		text_left(str(mini(int(o["got"]), int(o["need"]))) + "/" + str(int(o["need"])) + (" ✓" if done else ""), Vector2(c.x + 42.0 * S, card.get_center().y + 20.0 * S), 26.0 * S, col("accent") if not done else Color("#b2f2bb"))
	# Light zone labels + fence
	var gr := _grid_rect()
	rr(gr.grow(12.0 * S), Color("#5d8a45"), 20.0 * S, Color(0, 0, 0, 0.22), 2)
	for row in rows:
		var rect := _bed_rect(row * cols)
		var light := _row_light(row)
		var icon := "☀" if light == 1 else ("☁" if light == -1 else "◐")
		text_center(icon, Vector2(margin() + 20.0 * S, rect.get_center().y), 32.0 * S, Color("#ffd43b") if light == 1 else Color(1, 1, 1, 0.75), 48.0 * S)
	# Beds
	for i in beds.size():
		var rect := _bed_rect(i)
		var b: Dictionary = beds[i]
		var wet: bool = int(b["plant"]) >= 0 and float(b["water"]) > 0.25
		var soil := Color("#5d3a1e") if wet else Color("#8a5f36")
		rr(rect, soil, 16.0 * S, Color(0, 0, 0, 0.28), 2)
		for r in 3:
			var ry := rect.position.y + rect.size.y * (0.3 + float(r) * 0.22)
			draw_line(Vector2(rect.position.x + 12.0 * S, ry), Vector2(rect.end.x - 12.0 * S, ry), soil.darkened(0.22), 5.0 * S)
		var c := rect.get_center() + Vector2(0, rect.size.y * 0.18)
		var sc := minf(rect.size.x, rect.size.y) * 0.46
		if bool(b["weed"]):
			for k in 6:
				var a := -PI / 2.0 + (float(k) - 2.5) * 0.45
				var tip := c + Vector2(cos(a), sin(a)) * sc * 0.75
				draw_line(c, tip, Color("#7a8a3a"), 6.0 * S)
				draw_circle(tip, sc * 0.14, Color("#95a84b"))
			text_center("WEED", rect.get_center() + Vector2(0, rect.size.y * 0.36), 22.0 * S, Color("#e9f5c9"), rect.size.x)
		elif int(b["plant"]) >= 0:
			_draw_plant(c, sc, int(b["plant"]), float(b["growth"]))
			if float(b["growth"]) >= 1.0:
				var pulse := 1.0 + 0.08 * sin(time * 6.0 + float(i))
				draw_arc(rect.get_center(), rect.size.x * 0.44 * pulse, 0, TAU, 28, col("accent"), 4.5 * S)
				var cp := rect.position + Vector2(rect.size.x - 24.0 * S, 26.0 * S)
				draw_circle(cp, 15.0 * S, col("accent"))
				text_center("$", cp, 24.0 * S, Color("#7a5c00"), 40.0 * S)
			else:
				var bar := Rect2(rect.position + Vector2(12, rect.size.y - 20) * S, Vector2(rect.size.x - 24.0 * S, 9.0 * S))
				rr(bar, Color(0, 0, 0, 0.35), 4.0 * S)
				rr(Rect2(bar.position, Vector2(bar.size.x * float(b["growth"]), bar.size.y)), Color("#7bf1a8"), 4.0 * S)
				if float(b["water"]) <= 0.25 and not bool(b["pest"]) and not bool(b["prune"]):
					var dp := rect.position + Vector2(rect.size.x - 24.0 * S, 28.0 * S + sin(time * 5.0 + float(i)) * 4.0 * S)
					draw_circle(dp, 11.0 * S, Color("#4db8e8"))
					draw_colored_polygon(PackedVector2Array([dp + Vector2(-9, -4) * S, dp + Vector2(9, -4) * S, dp + Vector2(0, -24) * S]), Color("#4db8e8"))
			if bool(b["pest"]):
				var pp := rect.position + Vector2(rect.size.x - 28.0 * S, 32.0 * S + sin(time * 9.0 + float(i) * 2.0) * 5.0 * S)
				_ellipse(pp, 17.0 * S, 13.0 * S, Color("#845ef7"))
				draw_circle(pp + Vector2(14, -6) * S, 9.0 * S, Color("#7048e8"))
				for leg in 3:
					draw_line(pp + Vector2(-8.0 + float(leg) * 8.0, 10) * S, pp + Vector2(-14.0 + float(leg) * 10.0, 22) * S, Color("#5f3dc4"), 4.0 * S)
				draw_circle(pp + Vector2(16, -8) * S, 3.5 * S, Color.WHITE)
			if bool(b["prune"]):
				var spp := rect.position + Vector2(30.0 * S, 32.0 * S + sin(time * 5.0) * 4.0 * S)
				draw_circle(spp, 20.0 * S, Color(1, 1, 1, 0.92))
				draw_line(spp + Vector2(-11, -12) * S, spp + Vector2(9, 6) * S, Color("#5a4a3a"), 4.0 * S)
				draw_line(spp + Vector2(-11, 8) * S, spp + Vector2(9, -10) * S, Color("#5a4a3a"), 4.0 * S)
				draw_arc(spp + Vector2(12, 10) * S, 6.0 * S, 0, TAU, 12, col("accent2"), 3.5 * S)
				draw_arc(spp + Vector2(13, -13) * S, 6.0 * S, 0, TAU, 12, col("accent2"), 3.5 * S)
	# Seed cards
	var sy := gr.end.y + 26.0 * S
	var gap := 12.0 * S
	var sw := (W - 2.0 * margin() - gap * 4.0) / 5.0
	for i in PLANTS.size():
		var rect := Rect2(margin() + float(i) * (sw + gap), sy, sw, 168.0 * S)
		var afford: bool = coins >= int(PLANTS[i]["cost"])
		var base := Color("#e8871e") if i == selected else Color(col("panel"), 0.96)
		if not afford and i != selected:
			base = base.darkened(0.3)
		add_button("seed_" + str(i), rect, "", base, Color.WHITE, 24.0)
		if i == selected:
			rr(rect.grow(4.0 * S), Color(0, 0, 0, 0), 22.0 * S, col("accent"), 5)
		_draw_plant(rect.get_center() + Vector2(0, 16) * S, 42.0 * S, i, 1.0)
		text_center(str(PLANTS[i]["name"]), rect.get_center() + Vector2(0, 52) * S, 23.0 * S, Color.WHITE, rect.size.x)
		var light_txt := "SUN" if int(PLANTS[i]["light"]) == 1 else ("SHADE" if int(PLANTS[i]["light"]) == -1 else "ANY")
		text_center(light_txt + "  $" + str(int(PLANTS[i]["cost"])), rect.get_center() + Vector2(0, 76) * S, 19.0 * S, Color(1, 1, 1, 0.92), rect.size.x)
	# status line
	var status_y := sy + 188.0 * S
	chip(Rect2(W / 2.0 - 280.0 * S, status_y, 560.0 * S, 54.0 * S), "Harvested " + str(harvested) + "  •  tap to water / fix / harvest", 23.0)
