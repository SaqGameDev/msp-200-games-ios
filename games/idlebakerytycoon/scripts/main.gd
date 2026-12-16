extends "res://scripts/framework.gd"
# Idle Bakery Tycoon — ovens bake on their own, tap to sell, upgrade everything.

const GOODS := [
	{"name": "Croissant", "value": 14, "bake": 4.0, "color": Color("#e6a817")},
	{"name": "Muffin", "value": 19, "bake": 5.0, "color": Color("#9b5de5")},
	{"name": "Baguette", "value": 26, "bake": 6.5, "color": Color("#d99a4e")},
	{"name": "Cake", "value": 40, "bake": 9.0, "color": Color("#ff6b9d")},
	{"name": "Donut", "value": 55, "bake": 11.0, "color": Color("#f15bb5")},
	{"name": "Berry Pie", "value": 78, "bake": 14.0, "color": Color("#7b2cbf")},
]
const OVEN_COSTS := [0, 0, 160, 340, 640, 1100]
const COLS := 2
const ROWS := 3

var ovens: Array = [] # {owned, prog, good, ready, ready_t}
var coins: int = 60
var earned: int = 0
var goal: int = 850
var timer: float = 180.0
var timer_total: float = 180.0
var speed_lvl: int = 0
var price_lvl: int = 0
var helper_lvl: int = 0
var sold: int = 0
var coin_flash_t: float = 0.0
var helper_bob: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Idle Bakery Tycoon",
		"tagline": "Bake, sell, upgrade — build a bakery empire!",
		"howto": "Your ovens bake all by themselves. When a treat is ready it pops up golden — tap the oven to sell it for coins, and the next bake starts right away.\n\nSpend coins on more ovens, faster baking, higher prices, and a helper who collects finished treats for you. Fancier goods unlock as levels rise and sell for much more.\n\nReach the coin goal before the bakery day ends. It's a cozy session tycoon: no ads, no real money, just warm bread and smart upgrades!",
		"seed": 9424, "sfx_base": 659.3,
		"music_notes": [659.3, 783.99, 880.0, 783.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#5a2e1a"), "bg_bottom": Color("#8a4a2b"), "accent": Color("#ffb347"), "accent2": Color("#ff6b9d"), "panel": Color("#4a2415")},
		"over_demo": "Closing time came before the goal was reached.",
	}

func _oven_rect(idx: int) -> Rect2:
	var gap := 16.0 * S
	var w := (W - 2.0 * margin() - gap) / float(COLS)
	var h := 158.0 * S
	var x := margin() + float(idx % COLS) * (w + gap)
	var y := top_y() + 252.0 * S + float(idx / COLS) * (h + 14.0 * S)
	return Rect2(x, y, w, h)

func _speed_mult() -> float:
	return 1.0 + 0.22 * float(speed_lvl)

func _price_mult() -> float:
	return 1.0 + 0.30 * float(price_lvl)

func _goods_available() -> int:
	return mini(GOODS.size(), 3 + level)

func _random_good() -> int:
	# Fancier goods are rarer.
	var n := _goods_available()
	var roll := rng.randf()
	var idx := int(pow(roll, 1.35) * float(n))
	return clampi(idx, 0, n - 1)

func _owned_count() -> int:
	var n := 0
	for o in ovens:
		if bool(o["owned"]):
			n += 1
	return n

func _next_oven_cost() -> int:
	var n := _owned_count()
	return int(OVEN_COSTS[n]) if n < OVEN_COSTS.size() else -1

func _speed_cost() -> int:
	return int(80.0 * pow(1.7, float(speed_lvl)))

func _price_cost() -> int:
	return int(100.0 * pow(1.8, float(price_lvl)))

func _helper_cost() -> int:
	return int(130.0 * pow(1.85, float(helper_lvl)))

func game_start() -> void:
	ovens.clear()
	for i in COLS * ROWS:
		ovens.append({"owned": i < 2, "prog": rng.randf_range(0.1, 0.5),
			"good": _random_good(), "ready": false, "ready_t": 0.0})
	coins = 50 + level * 20
	earned = 0
	goal = 850 + (level - 1) * 600
	timer_total = 170.0 + level * 12.0
	timer = timer_total
	speed_lvl = 0
	price_lvl = 0
	helper_lvl = 0
	sold = 0
	set_hint("Tap a golden oven to sell its treat!")

func _collect(idx: int, by_helper: bool) -> void:
	var o: Dictionary = ovens[idx]
	if not bool(o["owned"]) or not bool(o["ready"]):
		return
	var good: Dictionary = GOODS[int(o["good"])]
	var value := int(round(float(int(good["value"])) * _price_mult()))
	coins += value
	earned += value
	sold += 1
	add_score(value / 2 + 10)
	coin_flash_t = 0.6
	var c := _oven_rect(idx).get_center()
	play_sfx("coin", 1.0 + float(int(o["good"])) * 0.08)
	burst(c + Vector2(0, -40) * S, Color("#ffd60a"), 16, 240.0)
	floater(c + Vector2(0, -86) * S, "+" + str(value) + " 🪙" + (" (helper)" if by_helper else ""), Color("#ffe27a"))
	o["ready"] = false
	o["ready_t"] = 0.0
	o["prog"] = 0.0
	o["good"] = _random_good()
	if earned >= goal and state == State.PLAY:
		var bonus := int(timer) * 4
		add_score(bonus)
		finish_game(true, "Goal smashed: " + str(earned) + " coins earned, " + str(sold) + " treats sold, " + str(_owned_count()) + " ovens humming!")

func _buy(kind: String) -> void:
	var cost := 0
	match kind:
		"oven": cost = _next_oven_cost()
		"speed": cost = _speed_cost()
		"price": cost = _price_cost()
		"helper": cost = _helper_cost()
	if cost < 0:
		set_hint("All six ovens are already yours!")
		return
	if coins < cost:
		set_hint("Need " + str(cost) + " coins for that upgrade.")
		play_sfx("hit", 0.8)
		return
	coins -= cost
	play_sfx("match", 1.1)
	match kind:
		"oven":
			for i in ovens.size():
				if not bool(ovens[i]["owned"]):
					ovens[i]["owned"] = true
					ovens[i]["prog"] = 0.0
					ovens[i]["good"] = _random_good()
					burst(_oven_rect(i).get_center(), col("accent"), 24, 300.0)
					floater(_oven_rect(i).get_center() + Vector2(0, -80) * S, "New oven!", Color("#ffe27a"))
					break
		"speed":
			speed_lvl += 1
			set_hint("Ovens bake faster! Speed Lv" + str(speed_lvl))
		"price":
			price_lvl += 1
			set_hint("Prices up! Price Lv" + str(price_lvl))
		"helper":
			helper_lvl += 1
			set_hint("Helper Lv" + str(helper_lvl) + " auto-collects treats!")

func game_press(pos: Vector2) -> void:
	for i in ovens.size():
		if _oven_rect(i).has_point(pos):
			var o: Dictionary = ovens[i]
			if bool(o["owned"]) and bool(o["ready"]):
				_collect(i, false)
			elif bool(o["owned"]):
				var good: Dictionary = GOODS[int(o["good"])]
				set_hint(str(good["name"]) + " baking… " + str(int(float(o["prog"]) * 100.0)) + "%")
				play_sfx("click")
			else:
				set_hint("That oven costs " + str(OVEN_COSTS[i]) + " coins — use Buy Oven.")
				play_sfx("click", 0.8)
			return

func game_button(id: String) -> bool:
	if id.begins_with("up_"):
		_buy(id.trim_prefix("up_"))
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_1: _buy("oven")
		KEY_2: _buy("speed")
		KEY_3: _buy("price")
		KEY_4: _buy("helper")
		KEY_SPACE:
			for i in ovens.size():
				if bool(ovens[i]["ready"]):
					_collect(i, false)
					break

func game_update(delta: float) -> void:
	coin_flash_t = maxf(0.0, coin_flash_t - delta)
	helper_bob += delta
	timer -= delta
	for i in ovens.size():
		var o: Dictionary = ovens[i]
		if not bool(o["owned"]):
			continue
		if bool(o["ready"]):
			o["ready_t"] = float(o["ready_t"]) + delta
			if helper_lvl > 0:
				var delay := maxf(0.35, 2.3 - 0.5 * float(helper_lvl))
				if float(o["ready_t"]) >= delay:
					_collect(i, true)
					if state != State.PLAY:
						return
		else:
			var bake := float(GOODS[int(o["good"])]["bake"]) / _speed_mult()
			o["prog"] = float(o["prog"]) + delta / bake
			if float(o["prog"]) >= 1.0:
				o["prog"] = 1.0
				o["ready"] = true
				o["ready_t"] = 0.0
				play_sfx("pop", 1.3)
				burst(_oven_rect(i).get_center() + Vector2(0, -52) * S, Color("#ffe27a"), 10, 170.0)
	if timer <= 0.0:
		timer = 0.0
		if earned >= goal:
			finish_game(true, "Goal reached right at closing time: " + str(earned) + " coins, " + str(sold) + " treats sold!")
		else:
			finish_game(false, "Closing time at " + str(earned) + " of " + str(goal) + " coins. " + str(sold) + " treats sold — upgrade earlier next day!")

func setup_demo() -> void:
	score = 720
	coins = 342
	earned = 520
	goal = 850
	timer_total = 182.0
	timer = 98.0
	speed_lvl = 1
	price_lvl = 1
	helper_lvl = 1
	sold = 21
	ovens = [
		{"owned": true, "prog": 1.0, "good": 3, "ready": true, "ready_t": 0.4},
		{"owned": true, "prog": 0.72, "good": 1, "ready": false, "ready_t": 0.0},
		{"owned": true, "prog": 0.38, "good": 2, "ready": false, "ready_t": 0.0},
		{"owned": true, "prog": 0.88, "good": 0, "ready": false, "ready_t": 0.0},
		{"owned": false, "prog": 0.0, "good": 0, "ready": false, "ready_t": 0.0},
		{"owned": false, "prog": 0.0, "good": 0, "ready": false, "ready_t": 0.0},
	]

func _draw_good(c: Vector2, s: float, idx: int) -> void:
	var colr: Color = GOODS[idx]["color"]
	match idx:
		0: # croissant crescent
			draw_arc(c, s * 0.72, PI * 0.75, PI * 2.25, 26, colr, s * 0.52)
			draw_arc(c, s * 0.72, PI * 0.85, PI * 2.15, 26, colr.darkened(0.22), s * 0.16)
			for a in [2.6, 3.6, 4.6]:
				draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.72, s * 0.20, colr.lightened(0.18))
		1: # muffin
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.55, -s * 0.1), c + Vector2(s * 0.55, -s * 0.1),
				c + Vector2(s * 0.42, s * 0.85), c + Vector2(-s * 0.42, s * 0.85)]), Color("#f2d492"))
			for i in 4:
				draw_line(c + Vector2(-s * 0.4 + i * s * 0.27, -s * 0.05), c + Vector2(-s * 0.3 + i * s * 0.2, s * 0.8),
					Color("#d9b878"), s * 0.07)
			draw_circle(c + Vector2(0, -s * 0.32), s * 0.62, colr)
			draw_circle(c + Vector2(-s * 0.42, -s * 0.12), s * 0.4, colr)
			draw_circle(c + Vector2(s * 0.42, -s * 0.12), s * 0.4, colr)
			for o in [Vector2(-0.3, -0.45), Vector2(0.15, -0.6), Vector2(0.4, -0.2), Vector2(-0.05, -0.15)]:
				draw_circle(c + o * s, s * 0.11, Color("#3d1a63"))
			draw_circle(c + Vector2(0, -s * 0.95), s * 0.18, Color("#e63946"))
		2: # baguette
			var pts := PackedVector2Array()
			for i in 17:
				var a := i * TAU / 16.0
				pts.append(c + Vector2(cos(a) * s * 1.05, sin(a) * s * 0.42).rotated(-0.5))
			draw_colored_polygon(pts, colr)
			for i in 4:
				var t := -0.6 + float(i) * 0.4
				var p := c + Vector2(t * s, -t * s * 0.55)
				draw_line(p + Vector2(-s * 0.14, -s * 0.2), p + Vector2(s * 0.14, s * 0.2), Color("#fff3d6"), s * 0.13)
		3: # cake slice / whole cake
			rr(Rect2(c + Vector2(-s * 0.85, -s * 0.15), Vector2(s * 1.7, s * 0.85)), Color("#fff3d6"), s * 0.12)
			rr(Rect2(c + Vector2(-s * 0.85, -s * 0.55), Vector2(s * 1.7, s * 0.55)), colr, s * 0.16)
			for i in 5:
				draw_circle(c + Vector2(-s * 0.68 + i * s * 0.34, -s * 0.02), s * 0.17, colr)
			for o in [Vector2(-0.5, -0.72), Vector2(0.0, -0.85), Vector2(0.5, -0.72)]:
				draw_circle(c + o * s, s * 0.17, Color("#e63946"))
				draw_circle(c + o * s + Vector2(-s * 0.06, -s * 0.06), s * 0.06, Color.WHITE)
			rr(Rect2(c + Vector2(-s * 0.95, s * 0.7), Vector2(s * 1.9, s * 0.16)), Color("#c9d6df"), s * 0.08)
		4: # donut
			draw_circle(c, s * 0.88, Color("#e8b06a"))
			draw_circle(c, s * 0.78, colr)
			for o in [Vector2(-0.5, -0.35), Vector2(0.45, -0.5), Vector2(0.6, 0.3), Vector2(-0.55, 0.4), Vector2(0.0, 0.68), Vector2(-0.15, -0.68)]:
				draw_circle(c + o * s, s * 0.16, colr)
			draw_circle(c, s * 0.34, Color("#8a4a2b"))
			draw_circle(c, s * 0.28, Color("#5a2e1a"))
			var sprinkle_cols := [Color("#ffd60a"), Color("#00e5c7"), Color.WHITE, Color("#38e1ff")]
			for i in 12:
				var a := i * 2.39996
				var p := c + Vector2(cos(a), sin(a)) * s * 0.58
				draw_line(p, p + Vector2(cos(a + 1.2), sin(a + 1.2)) * s * 0.18, sprinkle_cols[i % 4], s * 0.08)
		5: # berry pie
			draw_circle(c, s * 0.92, Color("#d99a4e"))
			draw_circle(c, s * 0.78, colr)
			for i in 4:
				var off := -s * 0.54 + i * s * 0.36
				draw_line(c + Vector2(off, -s * 0.62), c + Vector2(off, s * 0.62), Color("#f2d492"), s * 0.15)
				draw_line(c + Vector2(-s * 0.62, off), c + Vector2(s * 0.62, off), Color("#f2d492"), s * 0.15)
			for o in [Vector2(-0.35, -0.35), Vector2(0.35, 0.0), Vector2(0.0, 0.4), Vector2(-0.1, -0.05)]:
				draw_circle(c + o * s, s * 0.14, Color("#4a1a7a"))
				draw_circle(c + o * s + Vector2(-s * 0.05, -s * 0.05), s * 0.05, Color("#c9b8ff"))

func _draw_oven(idx: int) -> void:
	var rect := _oven_rect(idx)
	var o: Dictionary = ovens[idx]
	var owned := bool(o["owned"])
	var body := Color("#7a4a3a") if owned else Color(0.30, 0.24, 0.22, 0.9)
	rr(rect, body, 20.0 * S, Color(1, 1, 1, 0.35) if owned else Color(1, 1, 1, 0.15), 2)
	if not owned:
		rr(Rect2(rect.position + Vector2(26, 34) * S, Vector2(rect.size.x - 52.0 * S, 74.0 * S)),
			Color(0, 0, 0, 0.45), 14.0 * S)
		text_center("🔒", rect.get_center() + Vector2(0, -22) * S, 40.0 * S, Color(1, 1, 1, 0.8), rect.size.x)
		text_center("Oven " + str(idx + 1) + " — 🪙" + str(OVEN_COSTS[idx]),
			rect.get_center() + Vector2(0, 44) * S, 25.0 * S, Color(1, 1, 1, 0.85), rect.size.x)
		return
	var ready := bool(o["ready"])
	var good_idx := int(o["good"])
	# stovetop burners + knobs
	for i in 3:
		var bp := rect.position + Vector2(44.0 + i * (rect.size.x - 88.0 * S) / 2.0, 24.0 * S)
		draw_circle(bp, 15.0 * S, Color("#2b2b33"))
		draw_circle(bp, 8.0 * S, Color("#ff7043") if ready or sin(time * 6.0 + i) > 0.2 else Color("#555560"))
	# oven window with glow + baking good
	var win := Rect2(rect.position + Vector2(24, 48) * S, Vector2(rect.size.x - 48.0 * S, 72.0 * S))
	var glow := 0.55 + 0.45 * float(o["prog"])
	rr(win, Color(1.0, 0.55, 0.15, 0.35 + 0.4 * glow), 14.0 * S, Color("#2b2b33"), 3)
	# flames inside
	for i in 5:
		var fx := win.position.x + win.size.x * (0.14 + 0.18 * float(i))
		var fh := (14.0 + 10.0 * sin(time * 9.0 + float(i) * 1.8 + idx)) * S * glow
		draw_colored_polygon(PackedVector2Array([
			Vector2(fx - 9.0 * S, win.position.y + win.size.y - 4.0 * S),
			Vector2(fx, win.position.y + win.size.y - 4.0 * S - fh),
			Vector2(fx + 9.0 * S, win.position.y + win.size.y - 4.0 * S)]),
			Color("#ff8a3d") if i % 2 == 0 else Color("#ffd60a"))
	var grow := 0.55 + 0.45 * float(o["prog"])
	_draw_good(win.get_center() + Vector2(0, 4) * S, 30.0 * S * grow, good_idx)
	rr(Rect2(win.position + Vector2(8, 6) * S, Vector2(win.size.x * 0.4, 14.0 * S)), Color(1, 1, 1, 0.30), 7.0 * S)
	# label + progress / ready prompt
	if ready:
		var bounce := sin(time * 7.0 + idx * 2.0) * 5.0 * S
		_draw_good(rect.position + Vector2(rect.size.x - 48.0 * S, 30.0 * S + bounce), 30.0 * S, good_idx)
		var value := int(round(float(int(GOODS[good_idx]["value"])) * _price_mult()))
		chip(Rect2(rect.position + Vector2(rect.size.x * 0.5 - 104.0 * S, rect.size.y - 42.0 * S), Vector2(208, 36) * S),
			"✨ TAP! +" + str(value) + " 🪙", 23.0)
	else:
		text_center(str(GOODS[good_idx]["name"]) + " baking…",
			rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 40.0 * S), 23.0 * S, Color.WHITE, rect.size.x)
		var pb := Rect2(rect.position + Vector2(22, rect.size.y - 24.0 * S), Vector2(rect.size.x - 44.0 * S, 13.0 * S))
		rr(pb, Color(0, 0, 0, 0.45), 6.0 * S)
		rr(Rect2(pb.position, Vector2(pb.size.x * clampf(float(o["prog"]), 0.0, 1.0), pb.size.y)),
			Color("#ffb347"), 6.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#fff0dd"))
	# awning
	for i in 6:
		var x := c.x - r * 0.95 + float(i) * r * 0.32
		rr(Rect2(x, c.y - r * 0.98, r * 0.32, r * 0.34),
			Color("#e63946") if i % 2 == 0 else Color.WHITE, r * 0.06)
	rr(Rect2(c + Vector2(-r * 0.78, -r * 0.55), Vector2(r * 1.56, r * 1.35)), Color("#7a4a3a"), r * 0.1)
	rr(Rect2(c + Vector2(-r * 0.62, -r * 0.38), Vector2(r * 1.24, r * 0.78)), Color(1, 0.55, 0.15, 0.75), r * 0.08, Color("#2b2b33"), 3)
	_draw_good(c + Vector2(-r * 0.3, r * 0.02), r * 0.34, 3)
	_draw_good(c + Vector2(r * 0.38, r * 0.05), r * 0.30, 0)
	for i in 3:
		draw_circle(c + Vector2(-r * 0.45 + i * r * 0.45, r * 0.62), r * 0.09, Color("#ffd60a"))
	_draw_good(c + Vector2(r * 0.68, -r * 0.72), r * 0.30, 4)

func game_draw() -> void:
	# shop awning backdrop
	for i in 12:
		var x := float(i) * W / 12.0
		rr(Rect2(x, top_y() + 58.0 * S, W / 12.0, 30.0 * S),
			Color(0.9, 0.22, 0.27, 0.85) if i % 2 == 0 else Color(1, 1, 1, 0.85), 8.0 * S)
	hud("SCORE  " + str(score), "SOLD " + str(sold))
	# coins + timer
	chip(Rect2(margin(), top_y() + 100.0 * S, 240.0 * S, 54.0 * S), "🪙 " + str(coins), 27.0)
	if coin_flash_t > 0.0:
		rr(Rect2(margin(), top_y() + 100.0 * S, 240.0 * S, 54.0 * S), Color(1, 0.85, 0.2, 0.35 * coin_flash_t), 27.0 * S)
	var tb := Rect2(margin() + 256.0 * S, top_y() + 110.0 * S, W - 2.0 * margin() - 256.0 * S, 34.0 * S)
	rr(tb, Color(0, 0, 0, 0.4), 17.0 * S)
	var frac := clampf(timer / maxf(1.0, timer_total), 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		Color("#ffd60a") if frac > 0.25 else Color("#ff4757"), 14.0 * S)
	text_center("☀ " + str(int(ceil(timer))) + "s", tb.get_center(), 23.0 * S, Color.WHITE, tb.size.x)
	# goal progress
	var gb := Rect2(margin(), top_y() + 168.0 * S, W - 2.0 * margin(), 44.0 * S)
	rr(gb, Color(0, 0, 0, 0.4), 22.0 * S)
	rr(Rect2(gb.position + Vector2(3, 3) * S,
		Vector2((gb.size.x - 6.0 * S) * clampf(float(earned) / maxf(1.0, float(goal)), 0.0, 1.0), gb.size.y - 6.0 * S)),
		Color("#2ee66b"), 19.0 * S)
	text_center("🎯 Earned " + str(earned) + " / " + str(goal) + " coins", gb.get_center(), 26.0 * S, Color.WHITE, gb.size.x)
	# helper character peeking beside goal bar
	if helper_lvl > 0:
		var hp := Vector2(W - margin() - 30.0 * S, top_y() + 232.0 * S + sin(helper_bob * 5.0) * 4.0 * S)
		draw_circle(hp, 22.0 * S, Color("#f2c49b"))
		rr(Rect2(hp + Vector2(-20, -38) * S, Vector2(40, 20) * S), Color.WHITE, 9.0 * S)
		draw_circle(hp + Vector2(0, -40) * S, 15.0 * S, Color.WHITE)
		for ex in [-8.0, 8.0]:
			draw_circle(hp + Vector2(ex, -2) * S, 3.5 * S, Color("#263238"))
		draw_arc(hp + Vector2(0, 4) * S, 9.0 * S, 0.3, PI - 0.3, 10, Color("#8a5a2b"), 3.0 * S)
		text_center("Lv" + str(helper_lvl), hp + Vector2(0, 34) * S, 19.0 * S, Color.WHITE, 70.0 * S)
	text_left("Ovens " + str(_owned_count()) + "/6  •  Speed Lv" + str(speed_lvl) + "  •  Price Lv" + str(price_lvl),
		Vector2(margin() + 4.0 * S, top_y() + 234.0 * S), 24.0 * S, Color(1, 1, 1, 0.92))
	for i in ovens.size():
		_draw_oven(i)
	# upgrade shop 2x2
	var next_cost := _next_oven_cost()
	var shops := [
		{"id": "up_oven", "label": "🔥 Buy Oven", "sub": ("🪙" + str(next_cost)) if next_cost >= 0 else "MAX",
			"col": Color("#e6512e"), "ok": next_cost >= 0 and coins >= next_cost},
		{"id": "up_speed", "label": "⚡ Faster Lv" + str(speed_lvl + 1), "sub": "🪙" + str(_speed_cost()),
			"col": Color("#7b2cbf"), "ok": coins >= _speed_cost()},
		{"id": "up_price", "label": "🏷 Prices Lv" + str(price_lvl + 1), "sub": "🪙" + str(_price_cost()),
			"col": Color("#16a085"), "ok": coins >= _price_cost()},
		{"id": "up_helper", "label": ("🧑‍🍳 Helper Lv" + str(helper_lvl + 1)) if helper_lvl > 0 else "🧑‍🍳 Hire Helper",
			"sub": "🪙" + str(_helper_cost()), "col": Color("#c9184a"), "ok": coins >= _helper_cost()},
	]
	var gap := 14.0 * S
	var bw := (W - 2.0 * margin() - gap) / 2.0
	var by := top_y() + 252.0 * S + 3.0 * (158.0 + 14.0) * S + 8.0 * S
	for i in shops.size():
		var rect := Rect2(margin() + float(i % 2) * (bw + gap), by + float(i / 2) * 100.0 * S, bw, 88.0 * S)
		var shop: Dictionary = shops[i]
		var c: Color = shop["col"] if bool(shop["ok"]) else Color(0.42, 0.38, 0.40, 0.9)
		if state == State.PLAY:
			add_button(str(shop["id"]), rect, "", c, Color.WHITE, 24.0)
		else:
			rr(rect, c, 20.0 * S, Color(1, 1, 1, 0.35), 2)
		text_center(str(shop["label"]), rect.get_center() + Vector2(0, -18) * S, 26.0 * S, Color.WHITE, rect.size.x - 8.0 * S)
		text_center(str(shop["sub"]), rect.get_center() + Vector2(0, 20) * S, 24.0 * S, Color("#ffe27a"), rect.size.x - 8.0 * S)
