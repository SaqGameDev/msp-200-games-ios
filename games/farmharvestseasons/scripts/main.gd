extends "res://scripts/framework.gd"
# Farm Harvest Seasons — plant, water and harvest through a four-season year.

const COLS := 4
const ROWS := 5
const SEASONS := ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const SEASON_MULT := [1.35, 1.1, 0.9, 0.45]
# crop: name, cost, grow seconds, value
const CROPS := [
	{"name": "WHEAT", "cost": 5, "grow": 7.0, "value": 15},
	{"name": "CARROT", "cost": 9, "grow": 12.0, "value": 28},
	{"name": "PUMPKIN", "cost": 18, "grow": 20.0, "value": 58},
]

var plots: Array = [] # {crop:-1 empty, growth 0..1, watered}
var coins: int = 35
var selected_seed: int = 0
var season: int = 0
var season_t: float = 0.0
var season_len: float = 30.0
var goal: int = 200
var harvested: int = 0
var ended: bool = false
var rain_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Farm Harvest Seasons",
		"tagline": "Plant, water, harvest — through all four seasons!",
		"howto": "Pick a seed below, tap an empty plot to plant, tap again to water it, and tap once more when it sparkles to harvest for coins.\n\nSpring grows crops fast, winter barely at all. Reach the coin goal before the year ends! Wheat is quick, pumpkins pay big.",
		"seed": 2323, "sfx_base": 480.0,
		"music_notes": [349.2, 440.0, 523.3, 440.0, 392.0, 440.0],
		"palette": {"bg_top": Color("#7ec8e3"), "bg_bottom": Color("#cdeeb0"), "accent": Color("#e8871e"), "accent2": Color("#ffd60a"), "panel": Color("#4a6b35")},
	}

func grid_rect() -> Rect2:
	var w := W - 2.0 * margin()
	var top := top_y() + 238.0 * S
	var h := bottom_y() - 196.0 * S - top
	return Rect2(margin(), top, w, h)

func plot_rect(i: int) -> Rect2:
	var gr := grid_rect()
	var cw := gr.size.x / COLS
	var ch := gr.size.y / ROWS
	return Rect2(gr.position + Vector2(float(i % COLS) * cw, float(i / COLS) * ch), Vector2(cw, ch)).grow(-6.0 * S)

func seed_rect(i: int) -> Rect2:
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * 2.0) / 3.0
	return Rect2(margin() + float(i) * (w + gap), bottom_y() - 178.0 * S, w, 150.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#aee3f5"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.55), r * 0.3, Color("#ffd60a"))
	draw_rect(Rect2(c + Vector2(-r, r * 0.25), Vector2(r * 2.0, r * 0.75)), Color("#7a4c2a"))
	_draw_barn(c + Vector2(-r * 0.42, r * 0.28), r * 0.85)
	_draw_crop(c + Vector2(r * 0.38, r * 0.62), r * 0.55, 2, 1.0)
	_draw_crop(c + Vector2(r * 0.78, r * 0.66), r * 0.5, 0, 1.0)

func _draw_barn(base: Vector2, sc: float) -> void:
	# base = bottom centre, sc ~ half width
	rr(Rect2(base + Vector2(-sc * 0.8, -sc * 1.05), Vector2(sc * 1.6, sc * 1.05)), Color("#c0392b"), 6.0 * S)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-sc * 0.95, -sc * 1.02), base + Vector2(0, -sc * 1.55), base + Vector2(sc * 0.95, -sc * 1.02)]), Color("#7a2d20"))
	rr(Rect2(base + Vector2(-sc * 0.34, -sc * 0.72), Vector2(sc * 0.68, sc * 0.72)), Color("#8a3b2a"), 4.0 * S, Color.WHITE, 3)
	draw_line(base + Vector2(-sc * 0.34, -sc * 0.72), base + Vector2(sc * 0.34, 0), Color.WHITE, 4.0 * S)
	draw_line(base + Vector2(sc * 0.34, -sc * 0.72), base + Vector2(-sc * 0.34, 0), Color.WHITE, 4.0 * S)
	rr(Rect2(base + Vector2(-sc * 0.2, -sc * 1.28), Vector2(sc * 0.4, sc * 0.34)), Color("#ffe9a8"), 3.0 * S, Color.WHITE, 3)

func game_start() -> void:
	plots.clear()
	for i in COLS * ROWS:
		plots.append({"crop": -1, "growth": 0.0, "watered": false})
	coins = 34 + level * 4
	selected_seed = 0
	season = 0
	season_t = 0.0
	season_len = maxf(22.0, 32.0 - level * 1.5)
	goal = 160 + level * 70
	harvested = 0
	ended = false
	# A couple of starter wheat so the loop is obvious.
	plots[5] = {"crop": 0, "growth": 0.55, "watered": true}
	plots[6] = {"crop": 1, "growth": 0.15, "watered": false}
	set_hint("Tap a plot to plant, tap again to water")

func _plant(i: int) -> void:
	var crop: Dictionary = CROPS[selected_seed]
	if coins < int(crop["cost"]):
		play_sfx("hit", 0.9)
		set_hint("Not enough coins for " + str(crop["name"]).to_lower())
		return
	coins -= int(crop["cost"])
	plots[i] = {"crop": selected_seed, "growth": 0.0, "watered": false}
	play_sfx("pop", 0.9)
	burst(plot_rect(i).get_center(), Color("#8a5a33"), 8, 140.0)
	set_hint("Tap it again to water")

func _water(i: int) -> void:
	plots[i]["watered"] = true
	play_sfx("splash", 1.2)
	var c := plot_rect(i).get_center()
	for k in 10:
		burst(c + Vector2(rng.randf_range(-40.0, 40.0) * S, -30.0 * S), Color("#4db8e8"), 2, 90.0)

func _harvest(i: int) -> void:
	var crop_idx := int(plots[i]["crop"])
	var crop: Dictionary = CROPS[crop_idx]
	var value := int(crop["value"])
	# Seasonal bonus: autumn harvests pay 25% extra.
	if season == 2:
		value = int(round(float(value) * 1.25))
	coins += value
	add_score(value)
	harvested += 1
	plots[i] = {"crop": -1, "growth": 0.0, "watered": false}
	play_sfx("coin", 1.1)
	var c := plot_rect(i).get_center()
	burst(c, col("accent2"), 16, 230.0)
	floater(c + Vector2(0, -40.0 * S), "+" + str(value), col("accent2"))
	if score >= goal and not ended:
		ended = true
		finish_game(true, "Goal reached in " + SEASONS[season].to_lower() + " with " + str(harvested) + " harvests! The farm thrives.", "Bumper Harvest!")

func game_press(pos: Vector2) -> void:
	if ended:
		return
	for i in plots.size():
		if plot_rect(i).has_point(pos):
			var p: Dictionary = plots[i]
			if int(p["crop"]) < 0:
				_plant(i)
			elif not bool(p["watered"]):
				_water(i)
			elif float(p["growth"]) >= 1.0:
				_harvest(i)
			else:
				play_sfx("click")
				set_hint(str(CROPS[int(p["crop"])]["name"]) + " growing... " + str(int(float(p["growth"]) * 100.0)) + "%")
			return

func game_button(id: String) -> bool:
	if id.begins_with("seed_"):
		selected_seed = int(id.trim_prefix("seed_"))
		play_sfx("click", 1.15)
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_1: selected_seed = 0
		KEY_2: selected_seed = 1
		KEY_3: selected_seed = 2

func game_update(delta: float) -> void:
	if ended:
		return
	season_t += delta
	rain_t += delta
	if season_t >= season_len:
		season_t = 0.0
		season += 1
		if season > 3:
			ended = true
			finish_game(false, "The year ended at " + str(score) + " of " + str(goal) + " coins. Plant pumpkins early and harvest in autumn for the bonus!", "Year Over")
			return
		play_sfx("match", 0.9)
		set_hint(SEASONS[season] + " is here!")
		if season == 0:
			# Spring rain waters everything free.
			for p in plots:
				if int(p["crop"]) >= 0:
					p["watered"] = true
	var mult: float = SEASON_MULT[season]
	for p in plots:
		if int(p["crop"]) >= 0 and bool(p["watered"]) and float(p["growth"]) < 1.0:
			var was := float(p["growth"])
			p["growth"] = minf(1.0, was + delta * mult / float(CROPS[int(p["crop"])]["grow"]))
			if was < 1.0 and float(p["growth"]) >= 1.0:
				play_sfx("pop", 1.4)
	# Soft-lock guard: broke with nothing growing.
	if coins < 5:
		var any_crop := false
		for p in plots:
			if int(p["crop"]) >= 0:
				any_crop = true
		if not any_crop and not ended:
			ended = true
			finish_game(false, "Out of coins with empty fields at " + str(score) + " of " + str(goal) + ". Keep a little seed money back!", "Empty Pockets")

func setup_demo() -> void:
	score = 185
	coins = 64
	season = 1
	season_t = season_len * 0.45
	harvested = 9
	selected_seed = 2
	var demo := [
		[0, 1.0], [1, 0.7], [2, 0.45], [-1, 0.0],
		[1, 1.0], [0, 0.35], [2, 0.8], [0, 0.9],
		[2, 1.0], [-1, 0.0], [1, 0.25], [0, 0.6],
		[0, 0.15], [2, 0.3], [1, 0.95], [-1, 0.0],
		[1, 0.5], [0, 1.0], [-1, 0.0], [2, 0.65],
	]
	for i in mini(demo.size(), plots.size()):
		plots[i] = {"crop": int(demo[i][0]), "growth": float(demo[i][1]), "watered": true}

func _draw_crop(c: Vector2, sc: float, crop: int, growth: float) -> void:
	# c = soil centre, sc ~ plot half-size
	if growth < 0.18:
		for o in [Vector2(-0.4, 0.1), Vector2(0.05, -0.12), Vector2(0.45, 0.12)]:
			draw_circle(c + o * sc, sc * 0.1, Color("#e8d8a8"))
		var sprout := c + Vector2(0, -sc * 0.1)
		draw_line(sprout, sprout + Vector2(0, -sc * 0.34), Color("#2e9e4f"), 5.0 * S)
		draw_circle(sprout + Vector2(-sc * 0.16, -sc * 0.38), sc * 0.15, Color("#37b75c"))
		draw_circle(sprout + Vector2(sc * 0.16, -sc * 0.44), sc * 0.15, Color("#2e9e4f"))
		return
	var g := clampf(growth, 0.0, 1.0)
	match crop:
		0: # wheat
			var colr := Color("#57b368").lerp(Color("#e8b93b"), g)
			for k in 5:
				var bx := c.x + (float(k) - 2.0) * sc * 0.3
				var sway := sin(time * 2.2 + float(k) * 1.3 + c.x * 0.01) * sc * 0.05 * g
				var top := Vector2(bx + sway, c.y - sc * (0.35 + 0.75 * g))
				draw_line(Vector2(bx, c.y + sc * 0.3), top, colr.darkened(0.12), 5.0 * S)
				if g > 0.45:
					for t in 3:
						var gp := top + Vector2((1.0 if t % 2 == 0 else -1.0) * sc * 0.1, float(t) * sc * 0.16)
						draw_circle(gp, sc * 0.11 * g + 2.0, colr.lightened(0.15))
		1: # carrot
			for k in 4:
				var a := -PI / 2.0 + (float(k) - 1.5) * 0.42
				var leaf_end := c + Vector2(cos(a), sin(a)) * sc * (0.35 + 0.55 * g)
				draw_line(c, leaf_end, Color("#2e9e4f"), 6.0 * S)
				draw_circle(leaf_end, sc * 0.13, Color("#37b75c"))
			if g > 0.5:
				var shoulder := sc * 0.34 * g
				draw_colored_polygon(PackedVector2Array([c + Vector2(-shoulder, sc * 0.05), c + Vector2(shoulder, sc * 0.05), c + Vector2(0, sc * 0.62)]), Color("#f07d1a"))
				draw_line(c + Vector2(-shoulder * 0.7, sc * 0.24), c + Vector2(shoulder * 0.5, sc * 0.24), Color("#c75e0e"), 4.0 * S)
		_: # pumpkin
			for k in 3:
				var a := -PI / 2.0 + (float(k) - 1.0) * 0.7
				draw_line(c, c + Vector2(cos(a), sin(a)) * sc * 0.55 * g, Color("#2e7d46"), 6.0 * S)
				draw_circle(c + Vector2(cos(a), sin(a)) * sc * 0.62 * g, sc * 0.18, Color("#37b75c"))
			if g > 0.35:
				var pr := sc * 0.62 * g
				var pc := c + Vector2(0, sc * 0.18)
				draw_circle(pc, pr * 0.82, Color("#e8871e"))
				draw_circle(pc + Vector2(-pr * 0.42, 0), pr * 0.62, Color("#f0962a"))
				draw_circle(pc + Vector2(pr * 0.42, 0), pr * 0.62, Color("#d97a14"))
				draw_arc(pc, pr * 0.5, -PI / 2.0, PI / 2.0, 16, Color("#c75e0e"), 3.5 * S)
				draw_arc(pc, pr * 0.5, PI / 2.0, PI * 1.5, 16, Color("#c75e0e"), 3.5 * S)
				rr(Rect2(pc + Vector2(-sc * 0.07, -pr * 1.05), Vector2(sc * 0.14, sc * 0.3)), Color("#2e7d46"), 4.0 * S)

func _season_sky() -> void:
	# Seasonal tint over the upper scene + sun/moon + weather.
	var tints := [Color(0.55, 0.9, 0.6, 0.10), Color(1.0, 0.85, 0.4, 0.12), Color(0.95, 0.55, 0.25, 0.16), Color(0.75, 0.85, 1.0, 0.22)]
	draw_rect(Rect2(0, 0, W, H), tints[season])
	var sun_pos := Vector2(W * 0.90, top_y() + 168.0 * S)
	if season == 3:
		draw_circle(sun_pos, 34.0 * S, Color(0.92, 0.96, 1.0, 0.9))
		draw_circle(sun_pos + Vector2(14, -8) * S, 28.0 * S, Color("#9fc3dd"))
	else:
		draw_circle(sun_pos, 52.0 * S, Color(1, 0.88, 0.35, 0.3))
		draw_circle(sun_pos, 36.0 * S, Color("#ffd60a"))
		for i in 8:
			var a := time * 0.25 + float(i) * TAU / 8.0
			draw_line(sun_pos + Vector2(cos(a), sin(a)) * 46.0 * S, sun_pos + Vector2(cos(a), sin(a)) * 58.0 * S, Color(1, 0.84, 0.1, 0.7), 5.0 * S)
	# Hills + barn + tree + fence behind the grid
	var hill_y := top_y() + 238.0 * S
	draw_circle(Vector2(W * 0.16, hill_y + 60.0 * S), 190.0 * S, Color("#8fd07a") if season != 3 else Color("#e8f2f8"))
	draw_circle(Vector2(W * 0.88, hill_y + 80.0 * S), 210.0 * S, Color("#7cc466") if season != 3 else Color("#dcebf5"))
	_draw_barn(Vector2(W * 0.115, hill_y + 16.0 * S), 54.0 * S)
	var tree := Vector2(W * 0.62, hill_y + 14.0 * S)
	draw_line(tree, tree + Vector2(0, -64) * S, Color("#7a4c2a"), 13.0 * S)
	var leaf: Color = [Color("#ffb7d5"), Color("#2e9e4f"), Color("#e8871e"), Color("#cfe3ee")][season]
	for o in [Vector2(0, -96), Vector2(-36, -72), Vector2(36, -72), Vector2(0, -64)]:
		draw_circle(tree + o * S, 34.0 * S, leaf)
	# Weather particles
	var r := RandomNumberGenerator.new()
	r.seed = 777
	if season == 0: # spring petals / rain
		for i in 26:
			var px: float = fmod(r.randf() * W + rain_t * 26.0 * S, W)
			var py: float = fmod(r.randf() * H + rain_t * 130.0 * S, H)
			draw_circle(Vector2(px, py), 4.0 * S, Color(1, 0.75, 0.85, 0.75))
	elif season == 2: # falling leaves
		for i in 24:
			var px: float = fmod(r.randf() * W + sin(rain_t * 2.0 + float(i)) * 30.0 * S, W)
			var py: float = fmod(r.randf() * H + rain_t * 62.0 * S, H)
			draw_circle(Vector2(px, py), 5.5 * S, [Color("#e8871e"), Color("#c0392b"), Color("#e8b93b")][i % 3])
	elif season == 3: # snow
		for i in 40:
			var px: float = fmod(r.randf() * W + sin(rain_t * 1.6 + float(i) * 2.1) * 22.0 * S, W)
			var py: float = fmod(r.randf() * H + rain_t * 78.0 * S, H)
			draw_circle(Vector2(px, py), 4.5 * S, Color(1, 1, 1, 0.9))

func game_draw() -> void:
	_season_sky()
	# Soil grid
	var gr := grid_rect()
	rr(gr.grow(10.0 * S), Color("#5d8a45") if season != 3 else Color("#b9d2e2"), 20.0 * S, Color(0, 0, 0, 0.2), 2)
	for i in plots.size():
		var rect := plot_rect(i)
		var p: Dictionary = plots[i]
		var wet: bool = bool(p["watered"]) and int(p["crop"]) >= 0
		var soil := Color("#6b4226") if wet else Color("#96663a")
		if season == 3 and int(p["crop"]) < 0:
			soil = Color("#8a6a4a").lerp(Color.WHITE, 0.45)
		rr(rect, soil, 16.0 * S, Color(0, 0, 0, 0.25), 2)
		for row in 3:
			var ry := rect.position.y + rect.size.y * (0.28 + float(row) * 0.24)
			draw_line(Vector2(rect.position.x + 14.0 * S, ry), Vector2(rect.end.x - 14.0 * S, ry), soil.darkened(0.22), 6.0 * S)
		if int(p["crop"]) >= 0:
			var c := rect.get_center() + Vector2(0, rect.size.y * 0.14)
			_draw_crop(c, minf(rect.size.x, rect.size.y) * 0.42, int(p["crop"]), float(p["growth"]))
			if not wet:
				# thirsty droplet prompt
				var dp := rect.position + Vector2(rect.size.x - 24.0 * S, 26.0 * S + sin(time * 5.0 + float(i)) * 4.0 * S)
				draw_circle(dp, 11.0 * S, Color("#4db8e8"))
				draw_colored_polygon(PackedVector2Array([dp + Vector2(-9, -4) * S, dp + Vector2(9, -4) * S, dp + Vector2(0, -24) * S]), Color("#4db8e8"))
				draw_circle(dp + Vector2(-3, -2) * S, 3.5 * S, Color(1, 1, 1, 0.8))
			elif float(p["growth"]) >= 1.0:
				var pulse := 1.0 + 0.1 * sin(time * 6.0 + float(i))
				draw_arc(rect.get_center(), rect.size.x * 0.46 * pulse, 0, TAU, 30, Color("#ffd60a"), 4.5 * S)
				var cp := rect.position + Vector2(rect.size.x - 26.0 * S, 28.0 * S)
				draw_circle(cp, 15.0 * S, Color("#ffd60a"))
				text_center("$", cp, 24.0 * S, Color("#8a6d00"), 40.0 * S)
			else:
				# growth bar
				var bar := Rect2(rect.position + Vector2(14, rect.size.y - 22) * S, Vector2(rect.size.x - 28.0 * S, 10.0 * S))
				rr(bar, Color(0, 0, 0, 0.3), 5.0 * S)
				rr(Rect2(bar.position, Vector2(bar.size.x * float(p["growth"]), bar.size.y)), Color("#7bf1a8"), 5.0 * S)
	# Seed buttons
	for i in CROPS.size():
		var crop: Dictionary = CROPS[i]
		var rect := seed_rect(i)
		var afford: bool = coins >= int(crop["cost"])
		var base_col := Color("#e8871e") if i == selected_seed else Color("#4a6b35")
		if not afford:
			base_col = base_col.darkened(0.35)
		add_button("seed_" + str(i), rect, "", base_col, Color.WHITE, 24.0)
		if i == selected_seed:
			rr(rect.grow(5.0 * S), Color(0, 0, 0, 0), 22.0 * S, Color("#ffd60a"), 5)
		_draw_crop(rect.get_center() + Vector2(0, -6.0 * S), 44.0 * S, i, 1.0)
		text_center(str(crop["name"]), rect.get_center() + Vector2(0, 38.0 * S), 25.0 * S, Color.WHITE, rect.size.x)
		text_center("cost " + str(crop["cost"]) + "  sells " + str(crop["value"]), rect.get_center() + Vector2(0, 63.0 * S), 21.0 * S, Color(1, 1, 1, 0.9), rect.size.x)
	# HUD
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var hy := top_y() + 72.0 * S
	chip(Rect2(margin(), hy, 252.0 * S, 52.0 * S), "COINS  " + str(coins), 26.0)
	chip(Rect2(W - margin() - 252.0 * S, hy, 252.0 * S, 52.0 * S), "GOAL  " + str(score) + "/" + str(goal), 25.0)
	# Season banner + progress
	var banner := Rect2(W / 2.0 - 190.0 * S, hy + 64.0 * S, 380.0 * S, 58.0 * S)
	var season_cols := [Color("#37b75c"), Color("#e8b93b"), Color("#e8871e"), Color("#7fb3d5")]
	rr(banner, season_cols[season], 18.0 * S, Color(1, 1, 1, 0.6), 2)
	text_center(SEASONS[season] + "   " + str(season + 1) + "/4", banner.get_center() + Vector2(0, -8.0 * S), 29.0 * S, Color.WHITE, banner.size.x)
	var pbar := Rect2(banner.position + Vector2(18, 40) * S, Vector2(banner.size.x - 36.0 * S, 10.0 * S))
	rr(pbar, Color(0, 0, 0, 0.3), 5.0 * S)
	rr(Rect2(pbar.position, Vector2(pbar.size.x * clampf(season_t / season_len, 0.0, 1.0), pbar.size.y)), Color.WHITE, 5.0 * S)
