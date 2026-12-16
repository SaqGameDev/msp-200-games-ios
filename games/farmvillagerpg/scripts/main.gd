extends "res://scripts/framework.gd"
# Farm Village RPG — plant/water/harvest, villager fetch quests, seasons,
# friendship hearts, and a village-festival goal across 14 days.

var coins: int = 60
var day: int = 1
var max_day: int = 14
var day_t: float = 0.0
var day_len: float = 55.0
var plots: Array = [] # {crop:int (-1 empty), stage:0 seed dry/1 growing/2 ready, t:float}
var inventory: Array = [0, 0, 0, 0]
var selected_crop: int = 0
var hearts: int = 0
var quests_done: int = 0
var quest: Dictionary = {} # {villager, crop, need, reward}
var coin_goal: int = 450
var quest_goal: int = 5
var earned_total: int = 0
var msg: String = ""
var odd_job_cd: float = 0.0

const CROPS: Array = [
	{"name": "Wheat", "seed": 6, "sell": 16, "grow": 14.0, "color": Color("#f2c94c"), "leaf": Color("#7cb342")},
	{"name": "Carrot", "seed": 10, "sell": 28, "grow": 22.0, "color": Color("#ff8a3d"), "leaf": Color("#43a047")},
	{"name": "Berry", "seed": 16, "sell": 46, "grow": 34.0, "color": Color("#e91e63"), "leaf": Color("#2e7d32")},
	{"name": "Pumpkin", "seed": 24, "sell": 78, "grow": 48.0, "color": Color("#fb8c00"), "leaf": Color("#558b2f")},
]
const VILLAGERS: Array = [
	{"name": "Mabel", "color": Color("#f4a9c0"), "hair": Color("#6d4c2f"), "job": "baker"},
	{"name": "Old Tomas", "color": Color("#ffcc9e"), "hair": Color("#eceff1"), "job": "elder"},
	{"name": "Pip", "color": Color("#c68e5e"), "hair": Color("#263238"), "job": "kid"},
	{"name": "Rosa", "color": Color("#e8b08a"), "hair": Color("#b03a3a"), "job": "florist"},
]
const SEASONS: Array = ["Spring", "Summer", "Autumn", "Winter"]
# season price/growth multipliers per crop index-ish (global per season)
const SEASON_PRICE: Array = [1.0, 0.9, 1.3, 1.6]
const SEASON_GROW: Array = [1.15, 1.3, 0.9, 0.55]

func config() -> Dictionary:
	return {
		"title": "Farm Village RPG",
		"tagline": "Grow crops, win hearts, save the village festival!",
		"howto": "Pick a seed at the bottom, tap an empty plot to plant, tap again to water, then tap when it sparkles to harvest.\n\nVillagers ask for crops — deliver them to earn coins and friendship hearts. Sell spare crops at the market; prices rise in Autumn and Winter while growth slows.\n\nReach the festival goal (coins earned + quests done) within 14 days!",
		"seed": 17474, "sfx_base": 440.0,
		"music_notes": [392.0, 440.0, 523.3, 440.0, 392.0, 329.6],
		"palette": {"bg_top": Color("#7ec8e3"), "bg_bottom": Color("#a8dd8f"), "accent": Color("#fb8c00"), "accent2": Color("#43a047"), "panel": Color("#3e5c3a")},
		"over_demo": "Festival day came too soon. Pumpkins pay best in Autumn!",
	}

func _season() -> int:
	return ((day - 1) / 3) % 4

func _sell_price(ci: int) -> int:
	return maxi(1, int(round(float(CROPS[ci]["sell"]) * float(SEASON_PRICE[_season()]))))

func _grid_rect() -> Rect2:
	var w: float = W - 2.0 * margin()
	var top: float = top_y() + 252.0 * S
	var h: float = bottom_y() - top - 268.0 * S
	var side: float = minf(w, h)
	return Rect2(W / 2.0 - side / 2.0, top, side, side)

func _plot_rect(i: int) -> Rect2:
	var g: Rect2 = _grid_rect()
	var cell: float = g.size.x / 4.0
	var px: float = g.position.x + float(i % 4) * cell
	var py: float = g.position.y + float(i / 4) * cell
	return Rect2(px + 7.0 * S, py + 7.0 * S, cell - 14.0 * S, cell - 14.0 * S)

func game_start() -> void:
	coins = 60
	day = 1
	day_t = 0.0
	day_len = 55.0
	inventory = [0, 0, 0, 0]
	selected_crop = 0
	hearts = 0
	quests_done = 0
	earned_total = 0
	coin_goal = 350 + level * 100
	quest_goal = 5
	odd_job_cd = 0.0
	plots.clear()
	for i in 16:
		plots.append({"crop": -1, "stage": 0, "t": 0.0})
	_new_quest()
	msg = "Spring day 1! Plant some wheat to get started."
	set_hint("Tap a plot to plant, tap again to water it")

func _new_quest() -> void:
	var vi: int = rng.randi_range(0, VILLAGERS.size() - 1)
	var ci: int = rng.randi_range(0, mini(1 + quests_done / 2, 3))
	var need: int = rng.randi_range(2, 4)
	quest = {"villager": vi, "crop": ci, "need": need,
		"reward": int(round(float(_sell_price(ci) * need) * 1.7)) + 15}

func _check_win() -> bool:
	if earned_total >= coin_goal and quests_done >= quest_goal:
		add_score(500 + hearts * 30)
		finish_game(true, "Festival saved! " + str(earned_total) + " coins earned, " + str(quests_done) + " quests, " + str(hearts) + " hearts on day " + str(day) + ".", "Festival Hero!")
		return true
	return false

func game_update(delta: float) -> void:
	odd_job_cd = maxf(0.0, odd_job_cd - delta)
	var grow_mult: float = float(SEASON_GROW[_season()])
	for p in plots:
		if int(p["crop"]) >= 0 and int(p["stage"]) == 1:
			p["t"] = float(p["t"]) + delta * grow_mult
			if float(p["t"]) >= float(CROPS[int(p["crop"])]["grow"]):
				p["stage"] = 2
				play_sfx("pop", 1.4)
	day_t += delta
	if day_t >= day_len:
		day_t = 0.0
		day += 1
		if day > max_day:
			if not _check_win():
				finish_game(false, "Festival day! You earned " + str(earned_total) + "/" + str(coin_goal) + " coins and did " + str(quests_done) + "/" + str(quest_goal) + " quests.")
			return
		var sname: String = str(SEASONS[_season()])
		msg = "Day " + str(day) + " — " + sname + "! Prices x" + str(float(SEASON_PRICE[_season()])) + ", growth x" + str(float(SEASON_GROW[_season()])) + "."
		floater(Vector2(W / 2.0, top_y() + 220.0 * S), "DAY " + str(day) + " • " + sname.to_upper(), col("accent"))
		play_sfx("match", 0.9)
		# overnight: dry seeds stay, ready crops wait patiently

func _tap_plot(i: int) -> void:
	var p: Dictionary = plots[i]
	var rect: Rect2 = _plot_rect(i)
	var center: Vector2 = rect.get_center()
	if int(p["crop"]) < 0:
		var ci: int = selected_crop
		var cost: int = int(CROPS[ci]["seed"])
		if coins < cost:
			set_hint("Need " + str(cost) + " coins for " + str(CROPS[ci]["name"]) + " seed")
			play_sfx("bounce", 0.8)
			return
		coins -= cost
		p["crop"] = ci
		p["stage"] = 0
		p["t"] = 0.0
		msg = str(CROPS[ci]["name"]) + " planted. Tap it to water!"
		play_sfx("pop", 0.9)
		burst(center, Color("#8a5a2b"), 8, 140.0)
	elif int(p["stage"]) == 0:
		p["stage"] = 1
		msg = "Watered! Now it grows on its own."
		play_sfx("splash", 1.2)
		burst(center, Color("#4db6e2"), 14, 180.0)
	elif int(p["stage"]) == 1:
		var frac: float = float(p["t"]) / float(CROPS[int(p["crop"])]["grow"])
		msg = str(CROPS[int(p["crop"])]["name"]) + " is " + str(int(frac * 100.0)) + "% grown..."
		play_sfx("bounce", 1.1)
	else:
		var ci2: int = int(p["crop"])
		var yield_n: int = rng.randi_range(1, 2) + (1 if rng.randf() < 0.25 else 0)
		inventory[ci2] = int(inventory[ci2]) + yield_n
		add_score(15)
		floater(center, "+" + str(yield_n) + " " + str(CROPS[ci2]["name"]), Color(CROPS[ci2]["color"]))
		burst(center, Color(CROPS[ci2]["leaf"]), 16, 220.0)
		play_sfx("coin", 1.1)
		msg = "Harvested " + str(yield_n) + " " + str(CROPS[ci2]["name"]) + "! Deliver or sell it."
		p["crop"] = -1
		p["stage"] = 0
		p["t"] = 0.0

func game_press(pos: Vector2) -> void:
	for i in 16:
		if _plot_rect(i).has_point(pos):
			_tap_plot(i)
			return

func game_button(id: String) -> bool:
	if id.begins_with("seed_"):
		selected_crop = int(id.trim_prefix("seed_"))
		play_sfx("click", 1.1)
		msg = str(CROPS[selected_crop]["name"]) + " seed selected (" + str(int(CROPS[selected_crop]["seed"])) + "c, sells ~" + str(_sell_price(selected_crop)) + "c)."
		return true
	match id:
		"sell":
			var total: int = 0
			for ci in 4:
				total += int(inventory[ci]) * _sell_price(ci)
				inventory[ci] = 0
			if total <= 0:
				set_hint("Nothing to sell — harvest something first")
				play_sfx("bounce", 0.8)
			else:
				coins += total
				earned_total += total
				add_score(total / 2)
				msg = "Market day! Sold everything for " + str(total) + " coins."
				floater(Vector2(W / 2.0, top_y() + 240.0 * S), "+" + str(total) + " COINS", col("accent"))
				play_sfx("coin", 1.3)
				burst(Vector2(W / 2.0, top_y() + 260.0 * S), col("accent"), 20, 260.0)
				_check_win()
			return true
		"deliver":
			var ci2: int = int(quest["crop"])
			var need: int = int(quest["need"])
			if int(inventory[ci2]) < need:
				set_hint("Need " + str(need) + " " + str(CROPS[ci2]["name"]) + " — you have " + str(int(inventory[ci2])))
				play_sfx("bounce", 0.8)
				return true
			inventory[ci2] = int(inventory[ci2]) - need
			var reward: int = int(quest["reward"])
			coins += reward
			earned_total += reward
			quests_done += 1
			hearts += 1
			add_score(80)
			var vname: String = str(VILLAGERS[int(quest["villager"])]["name"])
			msg = vname + " is delighted! +" + str(reward) + " coins, +1 heart."
			floater(Vector2(W / 2.0, top_y() + 240.0 * S), "♥ +" + str(reward) + " COINS", Color("#ff5d8f"))
			burst(Vector2(W / 2.0, top_y() + 260.0 * S), Color("#ff8fab"), 22, 280.0)
			play_sfx("match", 1.2)
			_new_quest()
			_check_win()
			return true
		"oddjob":
			if odd_job_cd > 0.0:
				set_hint("Odd jobs refresh in " + str(int(ceil(odd_job_cd))) + "s")
				play_sfx("bounce", 0.8)
			else:
				odd_job_cd = 25.0
				coins += 14
				msg = "You helped mend a fence. +14 coins."
				play_sfx("coin", 0.9)
			return true
	return false

func setup_demo() -> void:
	score = 890
	day = 6
	day_t = 20.0
	coins = 212
	earned_total = 318
	quests_done = 3
	hearts = 3
	inventory = [5, 3, 1, 0]
	selected_crop = 2
	quest = {"villager": 0, "crop": 1, "need": 3, "reward": 118}
	var demo_plots: Array = [
		[0, 2], [1, 2], [2, 1], [3, 1],
		[1, 1], [0, 2], [3, 2], [2, 1],
		[2, 0], [3, 1], [1, 2], [0, 1],
		[-1, 0], [0, 1], [1, 0], [3, 1],
	]
	for i in 16:
		var ci: int = int(demo_plots[i][0])
		var st: int = int(demo_plots[i][1])
		plots[i]["crop"] = ci
		plots[i]["stage"] = st
		plots[i]["t"] = float(CROPS[ci]["grow"]) * 0.55 if ci >= 0 and st == 1 else 0.0
	msg = "Mabel needs 3 Carrots — you have them! Tap DELIVER."

func draw_emblem(c: Vector2, r: float) -> void:
	# cottage, sun, pumpkin patch and heart
	draw_circle(c + Vector2(r * 0.68, -r * 0.68), r * 0.3, Color("#ffd60a"))
	for i in 8:
		var a: float = float(i) / 8.0 * TAU
		draw_line(c + Vector2(r * 0.68, -r * 0.68) + Vector2(cos(a), sin(a)) * r * 0.38,
			c + Vector2(r * 0.68, -r * 0.68) + Vector2(cos(a), sin(a)) * r * 0.52, Color("#ffb300"), r * 0.07)
	rr(Rect2(c + Vector2(-r * 0.85, -r * 0.15), Vector2(r * 1.15, r * 0.85)), Color("#f2e2c4"), r * 0.06)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.0, -r * 0.12), c + Vector2(r * 0.45, -r * 0.12), c + Vector2(-r * 0.28, -r * 0.78)]), Color("#b03a3a"))
	rr(Rect2(c + Vector2(-r * 0.45, r * 0.18), Vector2(r * 0.34, r * 0.52)), Color("#8a5a2b"), r * 0.05)
	rr(Rect2(c + Vector2(-r * 0.78, r * 0.08), Vector2(r * 0.26, r * 0.26)), Color("#7fd4ff"), r * 0.04)
	# soil rows + pumpkin + wheat
	rr(Rect2(c + Vector2(-r * 1.0, r * 0.72), Vector2(r * 2.0, r * 0.34)), Color("#6d4c2f"), r * 0.1)
	draw_circle(c + Vector2(r * 0.55, r * 0.62), r * 0.34, Color("#fb8c00"))
	draw_arc(c + Vector2(r * 0.55, r * 0.62), r * 0.22, -1.2, 1.2, 14, Color("#e65100"), r * 0.05)
	draw_arc(c + Vector2(r * 0.55, r * 0.62), r * 0.22, PI - 1.2, PI + 1.2, 14, Color("#e65100"), r * 0.05)
	draw_line(c + Vector2(r * 0.55, r * 0.3), c + Vector2(r * 0.62, r * 0.16), Color("#558b2f"), r * 0.09)
	for i in 3:
		var wx: float = c.x + r * (0.02 + float(i) * 0.14)
		draw_line(Vector2(wx, c.y + r * 0.78), Vector2(wx, c.y + r * 0.3), Color("#d9a441"), r * 0.06)
		draw_circle(Vector2(wx, c.y + r * 0.26), r * 0.1, Color("#f2c94c"))
	# heart
	var hp2: Vector2 = c + Vector2(-r * 0.72, -r * 0.62)
	draw_circle(hp2 + Vector2(-r * 0.11, 0), r * 0.14, Color("#ff5d8f"))
	draw_circle(hp2 + Vector2(r * 0.11, 0), r * 0.14, Color("#ff5d8f"))
	draw_colored_polygon(PackedVector2Array([hp2 + Vector2(-r * 0.24, r * 0.05), hp2 + Vector2(r * 0.24, r * 0.05), hp2 + Vector2(0, r * 0.34)]), Color("#ff5d8f"))

func _draw_crop(ci: int, center: Vector2, size: float, stage: int, frac: float) -> void:
	var leaf: Color = CROPS[ci]["leaf"]
	var fruit: Color = CROPS[ci]["color"]
	if stage == 0:
		# dry seeds
		for i in 3:
			draw_circle(center + Vector2((float(i) - 1.0) * size * 0.24, size * 0.18), size * 0.07, Color("#e8dcc0"))
		text_center("WATER?", center + Vector2(0, -size * 0.22), size * 0.3, Color(1, 1, 1, 0.9), size * 1.6)
		return
	var h: float = size * (0.35 + frac * 0.5)
	# stems + leaves
	for i in 3:
		var ox: float = (float(i) - 1.0) * size * 0.26
		draw_line(center + Vector2(ox, size * 0.34), center + Vector2(ox * 1.25, size * 0.34 - h), leaf, size * 0.07)
		draw_circle(center + Vector2(ox * 1.25 - size * 0.1, size * 0.3 - h * 0.72), size * 0.13, leaf)
		draw_circle(center + Vector2(ox * 1.25 + size * 0.1, size * 0.3 - h * 0.55), size * 0.11, leaf.lightened(0.15))
	if stage == 2 or frac > 0.75:
		var fr: float = size * (0.2 if ci != 3 else 0.3)
		var fy: float = center.y + size * 0.18 if ci == 3 else center.y - h * 0.55
		for i in (1 if ci == 3 else 3):
			var ox2: float = (float(i) - 1.0) * size * 0.27 if ci != 3 else 0.0
			draw_circle(Vector2(center.x + ox2, fy), fr, fruit)
			draw_circle(Vector2(center.x + ox2 - fr * 0.35, fy - fr * 0.35), fr * 0.32, Color(1, 1, 1, 0.45))
			if ci == 3:
				draw_arc(Vector2(center.x + ox2, fy), fr * 0.65, -1.2, 1.2, 12, fruit.darkened(0.25), size * 0.04)
				draw_arc(Vector2(center.x + ox2, fy), fr * 0.65, PI - 1.2, PI + 1.2, 12, fruit.darkened(0.25), size * 0.04)
	if stage == 2:
		var tw: float = 0.6 + 0.4 * sin(time * 6.0 + center.x * 0.05)
		text_center("✦", center + Vector2(size * 0.34, -size * 0.38), size * 0.4 * tw, Color("#fff59d"), size * 0.6)

func _draw_villager(vi: int, center: Vector2, r: float) -> void:
	var v: Dictionary = VILLAGERS[vi]
	draw_circle(center + Vector2(0, r * 0.95), r * 0.62, Color(0, 0, 0, 0.18))
	rr(Rect2(center + Vector2(-r * 0.52, r * 0.28), Vector2(r * 1.04, r * 0.72)), Color(v["hair"]).lightened(0.25), r * 0.24)
	draw_circle(center, r * 0.62, Color(v["color"]))
	draw_arc(center + Vector2(0, -r * 0.12), r * 0.62, PI + 0.25, TAU - 0.25, 20, Color(v["hair"]), r * 0.42)
	for sgn in [-1.0, 1.0]:
		draw_circle(center + Vector2(sgn * r * 0.24, -r * 0.02), r * 0.09, Color("#263238"))
		draw_circle(center + Vector2(sgn * r * 0.42, r * 0.22), r * 0.13, Color(1, 0.55, 0.65, 0.55))
	draw_arc(center + Vector2(0, r * 0.14), r * 0.26, 0.3, PI - 0.3, 14, Color("#8a5a2b"), r * 0.08)
	# heart badge
	var hp2: Vector2 = center + Vector2(r * 0.62, -r * 0.55)
	draw_circle(hp2 + Vector2(-r * 0.1, 0), r * 0.13, Color("#ff5d8f"))
	draw_circle(hp2 + Vector2(r * 0.1, 0), r * 0.13, Color("#ff5d8f"))
	draw_colored_polygon(PackedVector2Array([hp2 + Vector2(-r * 0.22, r * 0.04), hp2 + Vector2(r * 0.22, r * 0.04), hp2 + Vector2(0, r * 0.32)]), Color("#ff5d8f"))

func game_draw() -> void:
	# sky sun + clouds + hills behind farm
	draw_circle(Vector2(W - 92.0 * S, top_y() + 150.0 * S), 40.0 * S, Color("#ffd60a"))
	for i in 3:
		var cx2: float = W * (0.16 + float(i) * 0.3) + sin(time * 0.25 + float(i) * 2.0) * 14.0 * S
		var cy2: float = top_y() + (140.0 + float(i % 2) * 36.0) * S
		for off in [Vector2(-34, 6), Vector2(0, -8), Vector2(36, 6)]:
			draw_circle(Vector2(cx2, cy2) + off * S, 26.0 * S, Color(1, 1, 1, 0.75))
	hud("SCORE  " + str(score), "DAY  " + str(mini(day, max_day)) + "/" + str(max_day))
	chip(Rect2(margin(), top_y() + 66.0 * S, 470.0 * S, 48.0 * S),
		"Coins " + str(coins) + "  ♥ " + str(hearts) + "  " + str(SEASONS[_season()]) + "  Goal " + str(earned_total) + "/" + str(coin_goal) + "c " + str(quests_done) + "/" + str(quest_goal) + "q", 22.0)
	# day progress
	rr(Rect2(margin() + 14.0 * S, top_y() + 108.0 * S, 442.0 * S, 10.0 * S), Color(0, 0, 0, 0.35), 5.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 108.0 * S, 442.0 * S * clampf(day_t / day_len, 0.0, 1.0), 10.0 * S), col("accent"), 5.0 * S)
	# quest panel
	var qp := Rect2(margin(), top_y() + 128.0 * S, W - 2.0 * margin(), 112.0 * S)
	rr(qp, Color(col("panel"), 0.94), 20.0 * S, Color(1, 1, 1, 0.35), 2)
	_draw_villager(int(quest["villager"]), qp.position + Vector2(62.0 * S, 52.0 * S), 40.0 * S)
	var v: Dictionary = VILLAGERS[int(quest["villager"])]
	var ci: int = int(quest["crop"])
	text_left(str(v["name"]) + " the " + str(v["job"]) + " needs:", qp.position + Vector2(122.0 * S, 36.0 * S), 26.0 * S, Color.WHITE)
	text_left(str(int(quest["need"])) + "x " + str(CROPS[ci]["name"]) + "  (have " + str(int(inventory[ci])) + ")  →  " + str(int(quest["reward"])) + " coins + ♥",
		qp.position + Vector2(122.0 * S, 76.0 * S), 26.0 * S, col("accent"))
	# farm grid
	var g: Rect2 = _grid_rect()
	rr(g.grow(10.0 * S), Color("#5d8a4a"), 20.0 * S, Color("#3e5c3a"), 3)
	for i in 16:
		var rect: Rect2 = _plot_rect(i)
		var p: Dictionary = plots[i]
		var wet: bool = int(p["stage"]) >= 1 and int(p["crop"]) >= 0
		rr(rect, Color("#5d4037") if wet else Color("#8a6844"), 14.0 * S, Color("#4e342e"), 2)
		for row in 3:
			var ry: float = rect.position.y + rect.size.y * (0.28 + float(row) * 0.24)
			draw_line(Vector2(rect.position.x + 10.0 * S, ry), Vector2(rect.position.x + rect.size.x - 10.0 * S, ry), Color(0, 0, 0, 0.18), 4.0 * S)
		if int(p["crop"]) >= 0:
			var frac: float = 1.0
			if int(p["stage"]) == 1:
				frac = clampf(float(p["t"]) / float(CROPS[int(p["crop"])]["grow"]), 0.0, 1.0)
			elif int(p["stage"]) == 0:
				frac = 0.0
			_draw_crop(int(p["crop"]), rect.get_center(), rect.size.x * 0.62, int(p["stage"]), frac)
			if int(p["stage"]) == 1:
				rr(Rect2(rect.position + Vector2(10.0 * S, rect.size.y - 20.0 * S), Vector2(rect.size.x - 20.0 * S, 9.0 * S)), Color(0, 0, 0, 0.4), 4.0 * S)
				rr(Rect2(rect.position + Vector2(10.0 * S, rect.size.y - 20.0 * S), Vector2((rect.size.x - 20.0 * S) * frac, 9.0 * S)), Color("#aed581"), 4.0 * S)
	# inventory line
	var inv_y: float = g.position.y + g.size.y + 34.0 * S
	var inv_text: String = "Basket:  "
	for ci2 in 4:
		inv_text += str(CROPS[ci2]["name"]) + " x" + str(int(inventory[ci2])) + "   "
	text_center(inv_text, Vector2(W / 2.0, inv_y), 26.0 * S, Color("#263238"), W - 2.0 * margin())
	text_center(msg, Vector2(W / 2.0, inv_y + 38.0 * S), 25.0 * S, Color("#37474f"), W - 2.0 * margin())
	# seed buttons
	var by: float = bottom_y() - 196.0 * S
	var bw: float = (W - 2.0 * margin() - 3.0 * 12.0 * S) / 4.0
	for ci3 in 4:
		var sel: bool = ci3 == selected_crop
		add_button("seed_" + str(ci3), Rect2(margin() + float(ci3) * (bw + 12.0 * S), by, bw, 84.0 * S),
			str(CROPS[ci3]["name"]),
			Color(CROPS[ci3]["leaf"]) if sel else Color(1, 1, 1, 0.55),
			Color.WHITE if sel else Color("#263238"), 27.0)
		text_center(str(int(CROPS[ci3]["seed"])) + "c seed → " + str(_sell_price(ci3)) + "c", Vector2(margin() + float(ci3) * (bw + 12.0 * S) + bw / 2.0, by + 62.0 * S), 21.0 * S, Color.WHITE if sel else Color("#37474f"), bw)
	# action buttons
	var ay: float = bottom_y() - 96.0 * S
	var aw: float = (W - 2.0 * margin() - 2.0 * 12.0 * S) / 3.0
	add_button("deliver", Rect2(margin(), ay, aw, 82.0 * S), "DELIVER ♥", Color("#c2185b"), Color.WHITE, 28.0)
	add_button("sell", Rect2(margin() + aw + 12.0 * S, ay, aw, 82.0 * S), "SELL ALL", Color("#2e9e5b"), Color.WHITE, 28.0)
	add_button("oddjob", Rect2(margin() + 2.0 * (aw + 12.0 * S), ay, aw, 82.0 * S), "ODD JOB +14", Color(1, 1, 1, 0.55), Color("#263238"), 26.0)
