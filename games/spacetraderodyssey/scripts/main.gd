extends "res://scripts/framework.gd"
# Space Trader Odyssey — buy low, sell high across 6 planets in 30 days.

var credits: int = 1000
var goal: int = 6000
var day: int = 1
var max_day: int = 30
var planet_idx: int = 0
var fuel: int = 40
var fuel_cap: int = 40
var hold_cap: int = 20
var cargo: Array = [0, 0, 0, 0, 0]
var prices: Array = [] # prices[planet][good]
var prev_prices: Array = [] # yesterday at current planet for trend arrows
var qty_mode: int = 1 # 1, 5, 99=max
var event: Dictionary = {} # {kind, title, text, amount}
var msg: String = ""
var ship_t: float = 0.0
var upgrades_bought: int = 0

const GOODS: Array = [
	{"name": "Ore", "base": 40, "color": Color("#b0bec5")},
	{"name": "Food", "base": 25, "color": Color("#8bc34a")},
	{"name": "Tech", "base": 140, "color": Color("#4cc9f0")},
	{"name": "Meds", "base": 90, "color": Color("#ff8fab")},
	{"name": "Gems", "base": 260, "color": Color("#c77dff")},
]
# factor[planet][good]: <1 cheap source, >1 hungry buyer
const PLANETS: Array = [
	{"name": "Terra Prime", "fx": 0.1, "fy": 0.58, "color": Color("#4db6e2"), "ring": false,
		"factors": [1.1, 0.7, 1.2, 1.0, 1.3], "blurb": "Farm world: cheap Food"},
	{"name": "Forge IX", "fx": 0.34, "fy": 0.16, "color": Color("#ff8a65"), "ring": false,
		"factors": [0.55, 1.35, 0.8, 1.25, 1.1], "blurb": "Mining: cheap Ore"},
	{"name": "Verdant", "fx": 0.28, "fy": 0.86, "color": Color("#66bb6a"), "ring": false,
		"factors": [1.25, 0.5, 1.45, 0.65, 1.0], "blurb": "Garden: cheap Food+Meds"},
	{"name": "Circuit", "fx": 0.6, "fy": 0.48, "color": Color("#ffd166"), "ring": true,
		"factors": [1.3, 1.5, 0.5, 1.2, 1.45], "blurb": "Tech hub: cheap Tech"},
	{"name": "Halo Ring", "fx": 0.82, "fy": 0.82, "color": Color("#f4a9c0"), "ring": true,
		"factors": [1.15, 1.3, 1.35, 1.6, 0.6], "blurb": "Gem mines: cheap Gems"},
	{"name": "Farpoint", "fx": 0.92, "fy": 0.14, "color": Color("#b39ddb"), "ring": false,
		"factors": [1.5, 1.7, 1.6, 1.5, 1.8], "blurb": "Frontier: pays top prices"},
]

func config() -> Dictionary:
	return {
		"title": "Space Trader Odyssey",
		"tagline": "Buy low, fly far, sell high. Mind the pirates.",
		"howto": "Tap a planet to fly there (fuel costs grow with distance, and each flight takes a day). Buy cargo where it is cheap, sell where it is dear — each planet card hints at its specialty.\n\nGreen/red arrows show yesterday's price move. Pirates, salvage and price spikes can ambush any trip.\n\nReach the credit goal before day 30. Bigger holds and fuel tanks cost credits but pay for themselves.",
		"seed": 17373, "sfx_base": 523.0,
		"music_notes": [329.6, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#0b1026"), "bg_bottom": Color("#1b2a52"), "accent": Color("#ffd166"), "accent2": Color("#4cc9f0"), "panel": Color("#16213f")},
		"over_demo": "Day 30 arrived at 4,120 credits. Farpoint pays best!",
	}

func _planet_pos(i: int) -> Vector2:
	var p: Dictionary = PLANETS[i]
	# map occupies left ~46% of the screen
	return Vector2(margin() + float(p["fx"]) * W * 0.44, top_y() + 130.0 * S + float(p["fy"]) * (H - top_y() - 360.0 * S))

func _fuel_cost(i: int) -> int:
	var d: float = _planet_pos(i).distance_to(_planet_pos(planet_idx)) / S
	return maxi(3, int(round(d / 26.0)))

func _cargo_used() -> int:
	var n: int = 0
	for c in cargo:
		n += int(c)
	return n

func _price(good: int) -> int:
	return int(prices[planet_idx][good])

func game_start() -> void:
	goal = 5000 + level * 1000
	credits = 1000
	day = 1
	max_day = 30
	planet_idx = 0
	fuel = 40
	fuel_cap = 40
	hold_cap = 20
	cargo = [0, 0, 0, 0, 0]
	qty_mode = 1
	event = {}
	upgrades_bought = 0
	prices.clear()
	for pi in PLANETS.size():
		var row: Array = []
		for gi in GOODS.size():
			row.append(_roll_price(pi, gi, 1.0))
		prices.append(row)
	prev_prices = prices[0].duplicate()
	msg = "Food is cheap here. Farpoint pays a fortune for it!"
	set_hint("Buy cargo, tap a planet to fly, sell for profit")

func _roll_price(pi: int, gi: int, jitter: float) -> int:
	var base: float = float(GOODS[gi]["base"])
	var factor: float = float(PLANETS[pi]["factors"][gi])
	var v: float = base * factor * rng.randf_range(0.82, 1.22) * jitter
	return maxi(3, int(round(v)))

func _advance_day() -> void:
	day += 1
	prev_prices = prices[planet_idx].duplicate()
	for pi in PLANETS.size():
		for gi in GOODS.size():
			# random walk back toward the planet's natural price
			var cur: float = float(prices[pi][gi])
			var natural: float = float(GOODS[gi]["base"]) * float(PLANETS[pi]["factors"][gi])
			var nxt: float = cur + (natural - cur) * 0.35 + natural * rng.randf_range(-0.16, 0.16)
			prices[pi][gi] = maxi(3, int(round(nxt)))
	if day > max_day:
		if credits >= goal:
			_win()
		else:
			finish_game(false, "Day 30! You banked " + str(credits) + " of " + str(goal) + " credits. Longer routes to Farpoint pay best.")

func _win() -> void:
	add_score(credits / 5 + (max_day - day) * 40)
	finish_game(true, "Goal smashed on day " + str(day) + " with " + str(credits) + " credits. The galaxy's finest trader!", "Trade Tycoon!")

func _check_end() -> void:
	if credits >= goal:
		_win()
	elif credits < 15 and _cargo_used() == 0 and fuel < 3:
		finish_game(false, "Stranded and broke on day " + str(day) + ". Keep a fuel reserve, captain!")

func _buy(gi: int) -> void:
	var price: int = _price(gi)
	var want: int = qty_mode
	if want >= 99:
		want = mini(hold_cap - _cargo_used(), credits / maxi(price, 1))
	var n: int = mini(want, mini(hold_cap - _cargo_used(), credits / maxi(price, 1)))
	if n <= 0:
		if _cargo_used() >= hold_cap:
			set_hint("Cargo hold full — sell something or upgrade")
		else:
			set_hint("Not enough credits for " + str(GOODS[gi]["name"]))
		play_sfx("bounce", 0.8)
		return
	credits -= n * price
	cargo[gi] = int(cargo[gi]) + n
	msg = "Bought " + str(n) + " " + str(GOODS[gi]["name"]) + " for " + str(n * price) + "c."
	play_sfx("coin", 0.9)
	burst(_planet_pos(planet_idx), Color(GOODS[gi]["color"]), 10, 160.0)

func _sell(gi: int) -> void:
	var have: int = int(cargo[gi])
	if have <= 0:
		set_hint("No " + str(GOODS[gi]["name"]) + " in the hold")
		play_sfx("bounce", 0.8)
		return
	var price: int = _price(gi)
	var n: int = have if qty_mode >= 99 else mini(qty_mode, have)
	credits += n * price
	cargo[gi] = have - n
	add_score(n * 2)
	msg = "Sold " + str(n) + " " + str(GOODS[gi]["name"]) + " for " + str(n * price) + "c. Cha-ching!"
	play_sfx("coin", 1.25)
	floater(Vector2(W * 0.72, top_y() + 150.0 * S), "+" + str(n * price) + "c", col("accent"))
	_check_end()

func _travel(i: int) -> void:
	if i == planet_idx or not event.is_empty():
		return
	var cost: int = _fuel_cost(i)
	if fuel < cost:
		set_hint("Need " + str(cost) + " fuel — buy fuel first (bottom bar)")
		play_sfx("hit", 0.8)
		add_shake(3.0)
		return
	fuel -= cost
	planet_idx = i
	ship_t = 0.0
	play_sfx("shoot", 0.8)
	burst(_planet_pos(i), col("accent2"), 16, 220.0)
	msg = "Docked at " + str(PLANETS[i]["name"]) + ". " + str(PLANETS[i]["blurb"]) + "."
	_advance_day()
	if day > max_day:
		return
	_roll_event()

func _roll_event() -> void:
	var roll: float = rng.randf()
	if roll < 0.22:
		var demand: int = mini(credits, rng.randi_range(120, 320))
		event = {"kind": "pirates", "title": "PIRATES!",
			"text": "A scruffy pirate ship blocks the dock. They demand " + str(demand) + " credits to leave your cargo alone.",
			"amount": demand}
		play_sfx("explode", 0.8)
		add_shake(5.0)
	elif roll < 0.38:
		var gi: int = rng.randi_range(0, GOODS.size() - 1)
		var n: int = mini(rng.randi_range(2, 5), hold_cap - _cargo_used())
		if n > 0:
			cargo[gi] = int(cargo[gi]) + n
			event = {"kind": "salvage", "title": "SALVAGE FOUND",
				"text": "A drifting cargo pod! You scoop up " + str(n) + " " + str(GOODS[gi]["name"]) + " for free.",
				"amount": 0}
		else:
			credits += 90
			event = {"kind": "salvage", "title": "SALVAGE FOUND",
				"text": "Hold is full, so you sell the salvage pod for 90 credits.",
				"amount": 0}
		play_sfx("match")
	elif roll < 0.54:
		var gi2: int = rng.randi_range(0, GOODS.size() - 1)
		prices[planet_idx][gi2] = int(float(_price(gi2)) * rng.randf_range(1.7, 2.3))
		event = {"kind": "spike", "title": "PRICE SPIKE!",
			"text": str(PLANETS[planet_idx]["name"]) + " is desperate for " + str(GOODS[gi2]["name"]) + " today. Prices have rocketed — sell now!",
			"amount": 0}
		play_sfx("coin", 1.4)
	_check_end()

func _event_choice(choice: String) -> void:
	var kind: String = str(event.get("kind", ""))
	if kind == "pirates":
		if choice == "pay":
			credits -= int(event["amount"])
			msg = "Paid the pirates. They wave cheerfully and leave."
			play_sfx("coin", 0.7)
		elif choice == "flee":
			var burn: int = mini(fuel, rng.randi_range(4, 9))
			fuel -= burn
			if rng.randf() < 0.65:
				msg = "You outran them, burning " + str(burn) + " extra fuel!"
				play_sfx("shoot", 1.2)
			else:
				var lost: int = mini(credits, int(event["amount"]) / 2)
				credits -= lost
				msg = "They caught you and grabbed " + str(lost) + " credits."
				play_sfx("explode", 0.9)
				add_shake(6.0)
		elif choice == "fight":
			if rng.randf() < 0.55:
				var loot: int = rng.randi_range(100, 260)
				credits += loot
				add_score(60)
				msg = "Your turrets win! Salvaged " + str(loot) + " credits from the wreck."
				play_sfx("explode", 1.2)
				burst(_planet_pos(planet_idx), col("accent"), 26, 320.0)
			else:
				var dmg_cost: int = mini(credits, rng.randi_range(150, 350))
				credits -= dmg_cost
				msg = "Ouch. Repairs cost " + str(dmg_cost) + " credits."
				play_sfx("explode", 0.8)
				add_shake(8.0)
	event = {}
	_check_end()

func game_update(delta: float) -> void:
	ship_t += delta

func game_press(pos: Vector2) -> void:
	if not event.is_empty():
		return
	for i in PLANETS.size():
		if pos.distance_to(_planet_pos(i)) < 62.0 * S:
			_travel(i)
			return

func game_button(id: String) -> bool:
	if id.begins_with("buy_"):
		_buy(int(id.trim_prefix("buy_")))
		return true
	if id.begins_with("sell_"):
		_sell(int(id.trim_prefix("sell_")))
		return true
	match id:
		"qty":
			qty_mode = 5 if qty_mode == 1 else (99 if qty_mode == 5 else 1)
			play_sfx("click")
			return true
		"fuel":
			var need: int = fuel_cap - fuel
			var n: int = mini(need, credits / 4)
			if n <= 0:
				set_hint("Tank full" if need <= 0 else "Fuel costs 4c per unit")
				play_sfx("bounce", 0.8)
			else:
				fuel += n
				credits -= n * 4
				msg = "Refuelled +" + str(n) + " for " + str(n * 4) + "c."
				play_sfx("splash", 1.1)
			return true
		"hold_up":
			var cost: int = 350 + upgrades_bought * 250
			if credits >= cost:
				credits -= cost
				hold_cap += 10
				upgrades_bought += 1
				msg = "Hold upgraded to " + str(hold_cap) + " units!"
				play_sfx("match")
			else:
				set_hint("Hold upgrade costs " + str(cost) + "c")
				play_sfx("bounce", 0.8)
			return true
		"tank_up":
			var cost2: int = 300 + upgrades_bought * 250
			if credits >= cost2:
				credits -= cost2
				fuel_cap += 20
				fuel += 20
				upgrades_bought += 1
				msg = "Tank upgraded to " + str(fuel_cap) + " fuel!"
				play_sfx("match")
			else:
				set_hint("Tank upgrade costs " + str(cost2) + "c")
				play_sfx("bounce", 0.8)
			return true
		"wait":
			msg = "You wait a day for better prices..."
			_advance_day()
			if day <= max_day:
				_roll_event()
			return true
		"ev_pay": _event_choice("pay"); return true
		"ev_flee": _event_choice("flee"); return true
		"ev_fight": _event_choice("fight"); return true
		"ev_ok": _event_choice("ok"); return true
	return false

func setup_demo() -> void:
	score = 1450
	credits = 3480
	day = 13
	planet_idx = 5
	fuel = 27
	hold_cap = 30
	cargo = [4, 9, 3, 2, 1]
	qty_mode = 5
	for gi in GOODS.size():
		prev_prices[gi] = maxi(3, int(float(_price(gi)) * [0.9, 0.78, 1.12, 0.95, 0.85][gi]))
	msg = "Farpoint is hungry — sell that Food and Tech!"

func draw_emblem(c: Vector2, r: float) -> void:
	# ringed planet, cargo ship and coin trail
	draw_circle(c + Vector2(-r * 0.25, r * 0.15), r * 0.72, Color("#4db6e2"))
	draw_circle(c + Vector2(-r * 0.45, -r * 0.05), r * 0.4, Color("#7fd4ff"))
	draw_circle(c + Vector2(-r * 0.05, r * 0.42), r * 0.28, Color("#66bb6a"))
	draw_arc(c + Vector2(-r * 0.25, r * 0.15), r * 1.02, 0.25, PI - 0.25, 32, col("accent"), r * 0.1)
	draw_arc(c + Vector2(-r * 0.25, r * 0.15), r * 1.02, PI + 0.25, TAU - 0.25, 32, Color(col("accent"), 0.45), r * 0.1)
	# ship
	var sp: Vector2 = c + Vector2(r * 0.62, -r * 0.62)
	draw_colored_polygon(PackedVector2Array([sp + Vector2(r * 0.42, 0), sp + Vector2(-r * 0.3, -r * 0.26), sp + Vector2(-r * 0.18, 0), sp + Vector2(-r * 0.3, r * 0.26)]), Color("#eceff1"))
	draw_circle(sp + Vector2(r * 0.08, 0), r * 0.13, col("accent2"))
	draw_colored_polygon(PackedVector2Array([sp + Vector2(-r * 0.28, -r * 0.1), sp + Vector2(-r * 0.62, -r * 0.42), sp + Vector2(-r * 0.45, -r * 0.02)]), Color("#ff8a65"))
	draw_circle(sp + Vector2(-r * 0.48, 0), r * 0.12, Color("#ffb300"))
	for i in 3:
		var cp: Vector2 = c + Vector2(r * (0.15 + float(i) * 0.34), r * (0.78 - float(i) * 0.1))
		draw_circle(cp, r * 0.17, col("accent"))
		text_center("c", cp, r * 0.26, Color("#7a5a00"), r * 0.4)

func _draw_planet(i: int) -> void:
	var p: Vector2 = _planet_pos(i)
	var pl: Dictionary = PLANETS[i]
	var r: float = 40.0 * S
	var here: bool = i == planet_idx
	if here:
		draw_arc(p, r * 1.45 + sin(time * 4.0) * 4.0 * S, 0, TAU, 40, col("accent"), 4.0 * S)
	draw_circle(p, r, Color(pl["color"]))
	draw_circle(p + Vector2(-r * 0.32, -r * 0.3), r * 0.55, Color(1, 1, 1, 0.28))
	draw_circle(p + Vector2(r * 0.3, r * 0.35), r * 0.34, Color(0, 0, 0, 0.16))
	draw_circle(p + Vector2(-r * 0.1, r * 0.45), r * 0.2, Color(0, 0, 0, 0.13))
	if bool(pl["ring"]):
		draw_arc(p, r * 1.5, 0.2, PI - 0.2, 30, Color(col("accent"), 0.9), 6.0 * S)
		draw_arc(p, r * 1.5, PI + 0.2, TAU - 0.2, 30, Color(col("accent"), 0.35), 6.0 * S)
	text_center(str(pl["name"]), p + Vector2(0, r + 22.0 * S), 22.0 * S, Color.WHITE, 200.0 * S)
	if not here:
		var cost: int = _fuel_cost(i)
		var afford: bool = fuel >= cost
		chip(Rect2(p + Vector2(-52.0 * S, r + 40.0 * S), Vector2(104.0 * S, 36.0 * S)),
			"fuel " + str(cost), 20.0)
		if not afford:
			draw_arc(p, r * 1.12, 0, TAU, 32, Color(1, 0.35, 0.35, 0.6), 3.0 * S)
	else:
		# little ship orbiting
		var a: float = time * 0.9
		var sp: Vector2 = p + Vector2(cos(a), sin(a) * 0.45) * r * 1.65
		draw_colored_polygon(PackedVector2Array([sp + Vector2(20, 0) * S, sp + Vector2(-14, -11) * S, sp + Vector2(-8, 0) * S, sp + Vector2(-14, 11) * S]), Color("#eceff1"))
		draw_circle(sp + Vector2(2, 0) * S, 6.0 * S, col("accent2"))
		draw_circle(sp + Vector2(-17, 0) * S, 6.0 * S, Color("#ffb300"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "DAY  " + str(mini(day, max_day)) + "/" + str(max_day))
	chip(Rect2(margin(), top_y() + 66.0 * S, 560.0 * S, 48.0 * S),
		"Credits " + str(credits) + " / " + str(goal) + "   Fuel " + str(fuel) + "/" + str(fuel_cap) + "   Hold " + str(_cargo_used()) + "/" + str(hold_cap), 23.0)
	# goal progress bar
	var frac: float = clampf(float(credits) / float(goal), 0.0, 1.0)
	rr(Rect2(margin() + 14.0 * S, top_y() + 108.0 * S, 532.0 * S, 12.0 * S), Color(0, 0, 0, 0.5), 6.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 108.0 * S, 532.0 * S * frac, 12.0 * S), col("accent"), 6.0 * S)
	# routes
	for i in PLANETS.size():
		if i != planet_idx:
			var a: Vector2 = _planet_pos(planet_idx)
			var b: Vector2 = _planet_pos(i)
			for s in 12:
				draw_circle(a.lerp(b, float(s) / 12.0), 3.5 * S, Color(1, 1, 1, 0.22))
	for i in PLANETS.size():
		_draw_planet(i)
	# market panel (right side)
	var mx: float = W * 0.5
	var mw: float = W - mx - margin()
	var my: float = top_y() + 66.0 * S
	var panel_rect := Rect2(mx, my, mw, H - my - 150.0 * S)
	rr(panel_rect, Color(col("panel"), 0.95), 22.0 * S, Color(1, 1, 1, 0.3), 2)
	text_left(str(PLANETS[planet_idx]["name"]).to_upper() + " MARKET", panel_rect.position + Vector2(24.0 * S, 38.0 * S), 30.0 * S, col("accent"))
	text_right(str(PLANETS[planet_idx]["blurb"]), panel_rect.position + Vector2(mw - 24.0 * S, 38.0 * S), 22.0 * S, Color(1, 1, 1, 0.75))
	var row_h: float = (panel_rect.size.y - 76.0 * S) / 5.0
	for gi in GOODS.size():
		var ry: float = panel_rect.position.y + 62.0 * S + float(gi) * row_h
		if gi % 2 == 0:
			rr(Rect2(panel_rect.position.x + 12.0 * S, ry + 4.0 * S, mw - 24.0 * S, row_h - 8.0 * S), Color(1, 1, 1, 0.06), 14.0 * S)
		var gc: Color = GOODS[gi]["color"]
		draw_circle(Vector2(panel_rect.position.x + 46.0 * S, ry + row_h / 2.0), 17.0 * S, gc)
		draw_circle(Vector2(panel_rect.position.x + 40.0 * S, ry + row_h / 2.0 - 6.0 * S), 6.0 * S, Color(1, 1, 1, 0.6))
		text_left(str(GOODS[gi]["name"]), Vector2(panel_rect.position.x + 76.0 * S, ry + row_h / 2.0 - 14.0 * S), 28.0 * S, Color.WHITE)
		var price: int = _price(gi)
		var prev: int = int(prev_prices[gi]) if gi < prev_prices.size() else price
		var trend: String = "—"
		var trend_c: Color = Color(1, 1, 1, 0.6)
		if price > prev:
			trend = "▲" + str(int(round(100.0 * float(price - prev) / float(maxi(prev, 1))))) + "%"
			trend_c = Color("#69f0ae")
		elif price < prev:
			trend = "▼" + str(int(round(100.0 * float(prev - price) / float(maxi(prev, 1))))) + "%"
			trend_c = Color("#ff8a80")
		text_left(str(price) + "c  " + trend, Vector2(panel_rect.position.x + 76.0 * S, ry + row_h / 2.0 + 20.0 * S), 24.0 * S, trend_c)
		text_center("have " + str(int(cargo[gi])), Vector2(panel_rect.position.x + mw * 0.52, ry + row_h / 2.0), 25.0 * S, Color(1, 1, 1, 0.9), 130.0 * S)
		var bw: float = 118.0 * S
		add_button("buy_" + str(gi), Rect2(panel_rect.position.x + mw - 2.0 * bw - 34.0 * S, ry + row_h / 2.0 - 32.0 * S, bw, 64.0 * S),
			"BUY", Color("#2e9e5b"), Color.WHITE, 27.0)
		add_button("sell_" + str(gi), Rect2(panel_rect.position.x + mw - bw - 22.0 * S, ry + row_h / 2.0 - 32.0 * S, bw, 64.0 * S),
			"SELL", Color("#c62828"), Color.WHITE, 27.0)
	# bottom bar: qty, fuel, upgrades, wait
	var by: float = bottom_y() - 92.0 * S
	var qty_label: String = "QTY x" + ("MAX" if qty_mode >= 99 else str(qty_mode))
	var labels: Array = [
		["qty", qty_label, Color(1, 1, 1, 0.2)],
		["fuel", "BUY FUEL 4c", Color("#0277bd")],
		["hold_up", "HOLD+10 " + str(350 + upgrades_bought * 250) + "c", Color(1, 1, 1, 0.2)],
		["tank_up", "TANK+20 " + str(300 + upgrades_bought * 250) + "c", Color(1, 1, 1, 0.2)],
		["wait", "WAIT A DAY", Color(1, 1, 1, 0.2)],
	]
	var bw2: float = (W - 2.0 * margin() - 4.0 * 14.0 * S) / 5.0
	for i in labels.size():
		add_button(str(labels[i][0]), Rect2(margin() + float(i) * (bw2 + 14.0 * S), by, bw2, 72.0 * S),
			str(labels[i][1]), Color(labels[i][2]), Color.WHITE, 25.0)
	rr(Rect2(W / 2.0 - 380.0 * S, bottom_y() - 140.0 * S, 760.0 * S, 44.0 * S), Color(0, 0, 0, 0.45), 22.0 * S)
	text_center(msg, Vector2(W / 2.0, bottom_y() - 118.0 * S), 25.0 * S, Color.WHITE, 740.0 * S)
	if not event.is_empty():
		_draw_event()

func _draw_event() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
	var w: float = minf(620.0 * S, W - 2.0 * margin())
	var rect := Rect2(W / 2.0 - w / 2.0, H / 2.0 - 190.0 * S, w, 380.0 * S)
	rr(rect, Color(col("panel"), 0.98), 26.0 * S, col("accent"), 3)
	text_center(str(event["title"]), Vector2(W / 2.0, rect.position.y + 62.0 * S), 44.0 * S, col("accent"), w - 40.0 * S)
	draw_wrapped(str(event["text"]), W / 2.0, rect.position.y + 128.0 * S, 29.0 * S, Color.WHITE, w - 80.0 * S, 1.25)
	var by: float = rect.position.y + rect.size.y - 104.0 * S
	if str(event["kind"]) == "pirates":
		var bw: float = (w - 72.0 * S - 2.0 * 14.0 * S) / 3.0
		add_button("ev_pay", Rect2(rect.position.x + 36.0 * S, by, bw, 76.0 * S), "PAY " + str(int(event["amount"])) + "c", Color("#c62828"), Color.WHITE, 27.0)
		add_button("ev_flee", Rect2(rect.position.x + 36.0 * S + bw + 14.0 * S, by, bw, 76.0 * S), "FLEE", Color("#0277bd"), Color.WHITE, 29.0)
		add_button("ev_fight", Rect2(rect.position.x + 36.0 * S + 2.0 * (bw + 14.0 * S), by, bw, 76.0 * S), "FIGHT!", Color("#6a1b9a"), Color.WHITE, 29.0)
	else:
		add_button("ev_ok", Rect2(W / 2.0 - 150.0 * S, by, 300.0 * S, 76.0 * S), "NICE!", col("accent"), Color("#263238"), 32.0)
