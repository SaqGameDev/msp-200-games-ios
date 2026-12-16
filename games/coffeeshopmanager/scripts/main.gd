extends "res://scripts/framework.gd"
# Coffee Shop Manager — work the espresso machine, beat the patience bars.

const STEPS := [
	{"name": "Grind", "icon": "🫘", "color": Color("#6d4c41")},
	{"name": "Brew", "icon": "☕", "color": Color("#3e2723")},
	{"name": "Steam", "icon": "💨", "color": Color("#90a4ae")},
	{"name": "Pour", "icon": "🥛", "color": Color("#f5f0e6")},
	{"name": "Syrup", "icon": "🍯", "color": Color("#e6a817")},
	{"name": "Foam", "icon": "🫧", "color": Color("#fff8e1")},
]
const DRINKS := [
	{"name": "Espresso", "steps": [0, 1], "price": 30, "unlock": 1, "color": Color("#4e342e")},
	{"name": "Latte", "steps": [0, 1, 2, 3], "price": 45, "unlock": 1, "color": Color("#b08968")},
	{"name": "Cappuccino", "steps": [0, 1, 2, 5], "price": 48, "unlock": 1, "color": Color("#c8a165")},
	{"name": "Mocha", "steps": [0, 1, 4, 2, 3], "price": 62, "unlock": 2, "color": Color("#5d4037")},
	{"name": "Caramel Mac", "steps": [0, 4, 1, 2, 3], "price": 68, "unlock": 3, "color": Color("#d98a4a")},
	{"name": "Vanilla Cloud", "steps": [0, 1, 3, 5, 4], "price": 76, "unlock": 4, "color": Color("#e8d5b5")},
]
const NAMES := ["Ava", "Ben", "Cleo", "Dan", "Ema", "Finn", "Gia", "Hugo", "Ines", "Jay"]
const SKINS := [Color("#f2c49b"), Color("#e0a878"), Color("#c68642"), Color("#8d5524"), Color("#ffdbac")]
const HAIRS := [Color("#2b2b33"), Color("#6d4c41"), Color("#e6a817"), Color("#c0392b"), Color("#7b2cbf"), Color("#16a085")]
const SHIRTS := [Color("#e63946"), Color("#29b6f6"), Color("#43a047"), Color("#ff8a3d"), Color("#9b5de5"), Color("#f15bb5")]
const STEP_TIME := 1.15
const SWEET_LO := 0.68
const SWEET_HI := 0.90

var customers: Array = [] # 3 slots: {} empty or {drink,patience,max,name,skin,hair,shirt,arrive}
var spawn_timers: Array = [0.0, 0.0, 0.0]
var selected: int = 0
var step_idx: int = 0
var step_active: bool = false
var step_t: float = 0.0
var perfects: int = 0
var mistakes: int = 0
var coins: int = 0
var served: int = 0
var quota: int = 6
var hearts: int = 3
var tips_earned: int = 0
var wrong_flash: int = -1
var wrong_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Coffee Shop Manager",
		"tagline": "Grind, brew, steam, pour — serve before they leave!",
		"howto": "Customers queue with drink orders and shrinking patience bars. Tap a customer to select them, then tap the machine stations in the exact recipe order shown on their order card.\n\nEach step starts a timing bar: tap the station again to stop the needle in the green sweet zone for a PERFECT step and bigger tips. Stop too early or let it overrun and quality drops. Wrong stations cost patience!\n\nTap SERVE when the drink is finished. Fast, perfect drinks earn the best tips. Serve the quota to win the shift — lose three customers and the cafe closes. New drinks unlock and patience shrinks as levels rise!",
		"seed": 9525, "sfx_base": 493.9,
		"music_notes": [493.9, 587.3, 659.3, 587.3, 493.9, 440.0],
		"palette": {"bg_top": Color("#2b1a12"), "bg_bottom": Color("#5a3a24"), "accent": Color("#d98a4a"), "accent2": Color("#7fd4c1"), "panel": Color("#3a2418")},
		"over_demo": "Too many customers walked out thirsty.",
	}

func _customer_rect(idx: int) -> Rect2:
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * 2.0) / 3.0
	return Rect2(margin() + float(idx) * (w + gap), top_y() + 128.0 * S, w, 206.0 * S)

func _station_rect(idx: int) -> Rect2:
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * 2.0) / 3.0
	return Rect2(margin() + float(idx % 3) * (w + gap),
		top_y() + 756.0 * S + float(idx / 3) * 106.0 * S, w, 92.0 * S)

func _serve_rect() -> Rect2:
	return Rect2(margin(), top_y() + 982.0 * S, W - 2.0 * margin(), 86.0 * S)

func _unlocked_drinks() -> Array:
	var pool: Array = []
	for i in DRINKS.size():
		if int(DRINKS[i]["unlock"]) <= level:
			pool.append(i)
	return pool

func _make_customer() -> Dictionary:
	var pool := _unlocked_drinks()
	var drink := int(pool[rng.randi_range(0, pool.size() - 1)])
	var patience := maxf(24.0, 46.0 - float(level) * 3.0 - float(served) * 0.6) + rng.randf_range(-3.0, 3.0)
	return {"drink": drink, "patience": patience, "max": patience,
		"name": NAMES[rng.randi_range(0, NAMES.size() - 1)],
		"skin": rng.randi_range(0, SKINS.size() - 1),
		"hair": rng.randi_range(0, HAIRS.size() - 1),
		"shirt": rng.randi_range(0, SHIRTS.size() - 1), "arrive": 0.0}

func _selected_customer() -> Dictionary:
	if selected >= 0 and selected < customers.size():
		return customers[selected]
	return {}

func _reset_making() -> void:
	step_idx = 0
	step_active = false
	step_t = 0.0
	perfects = 0
	mistakes = 0

func _select_next() -> void:
	for i in customers.size():
		if not customers[i].is_empty():
			selected = i
			return
	selected = 0

func game_start() -> void:
	customers = [{}, {}, {}]
	spawn_timers = [0.0, 0.8, 1.6]
	coins = 0
	served = 0
	quota = 5 + level
	hearts = 3
	tips_earned = 0
	selected = 0
	_reset_making()
	# first customer arrives immediately
	customers[0] = _make_customer()
	set_hint("Tap the glowing station to start the drink!")

func _needed_step() -> int:
	var cust := _selected_customer()
	if cust.is_empty():
		return -1
	var steps: Array = DRINKS[int(cust["drink"])]["steps"]
	if step_idx >= steps.size():
		return -1
	return int(steps[step_idx])

func _drink_ready() -> bool:
	var cust := _selected_customer()
	if cust.is_empty():
		return false
	var steps: Array = DRINKS[int(cust["drink"])]["steps"]
	return step_idx >= steps.size()

func _complete_step(quality: String) -> void:
	var cust := _selected_customer()
	step_active = false
	step_t = 0.0
	step_idx += 1
	var cup_pos := Vector2(W * 0.5, top_y() + 560.0 * S)
	match quality:
		"perfect":
			perfects += 1
			add_score(25)
			play_sfx("match", 1.25)
			burst(cup_pos, Color("#ffe27a"), 14, 220.0)
			floater(cup_pos + Vector2(0, -110) * S, "PERFECT! +25", Color("#ffe27a"))
		"overdone":
			mistakes += 1
			play_sfx("splash", 0.8)
			floater(cup_pos + Vector2(0, -110) * S, "Overdone…", Color("#ff8a8a"))
		_:
			add_score(10)
			play_sfx("pop", 1.05)
			floater(cup_pos + Vector2(0, -110) * S, "OK +10", Color.WHITE)
	if _drink_ready():
		set_hint("Drink ready — tap SERVE!")
		play_sfx("coin", 1.2)
	elif not cust.is_empty():
		set_hint("Next: " + str(STEPS[_needed_step()]["name"]))

func _tap_station(idx: int) -> void:
	var cust := _selected_customer()
	if cust.is_empty():
		set_hint("No customer selected — wait for the queue!")
		play_sfx("click", 0.8)
		return
	if _drink_ready():
		set_hint("Drink is ready — tap SERVE!")
		return
	if step_active:
		# stopping the timing needle
		if idx != _needed_step():
			set_hint("Tap the active station to stop the needle!")
			return
		if step_t >= SWEET_LO and step_t <= SWEET_HI:
			_complete_step("perfect")
		else:
			_complete_step("ok")
		return
	if idx == _needed_step():
		step_active = true
		step_t = 0.0
		play_sfx("shoot", 0.7)
		match idx:
			0: play_sfx("hit", 1.4)
			1, 2: play_sfx("splash", 1.1)
			3, 4, 5: play_sfx("pop", 0.9)
	else:
		mistakes += 1
		wrong_flash = idx
		wrong_t = 0.6
		cust["patience"] = maxf(0.5, float(cust["patience"]) - 3.0)
		add_shake(6.0)
		play_sfx("explode", 1.6)
		set_hint("Wrong station! " + str(cust["name"]) + " needs " + str(STEPS[_needed_step()]["name"]) + " next.")

func _serve() -> void:
	var cust := _selected_customer()
	if cust.is_empty():
		return
	if not _drink_ready():
		set_hint("Finish the recipe steps first!")
		play_sfx("click", 0.8)
		return
	var drink: Dictionary = DRINKS[int(cust["drink"])]
	var price := int(drink["price"])
	var patience_frac := clampf(float(cust["patience"]) / maxf(1.0, float(cust["max"])), 0.0, 1.0)
	var tip := int(round(patience_frac * 22.0)) + perfects * 8 - mistakes * 4
	tip = maxi(0, tip)
	var pay := price + tip
	coins += pay
	tips_earned += tip
	served += 1
	add_score(pay * 2)
	var rect := _customer_rect(selected)
	play_sfx("coin", 1.15)
	burst(rect.get_center(), col("accent2"), 26, 300.0)
	floater(rect.get_center() + Vector2(0, -120) * S,
		str(cust["name"]) + " +" + str(pay) + " 🪙" + (" (tip " + str(tip) + ")" if tip > 0 else ""),
		Color("#ffe27a"))
	customers[selected] = {}
	spawn_timers[selected] = rng.randf_range(1.0, 2.2)
	_reset_making()
	_select_next()
	if served >= quota:
		finish_game(true, "Shift complete! " + str(served) + " drinks served, " + str(coins) + " coins rung up, " + str(tips_earned) + " in tips.")
	else:
		set_hint("Served " + str(served) + "/" + str(quota) + " — next order!")

func _customer_leaves(idx: int) -> void:
	var cust: Dictionary = customers[idx]
	hearts -= 1
	var rect := _customer_rect(idx)
	play_sfx("lose", 1.25)
	add_shake(8.0)
	burst(rect.get_center(), Color("#ff4757"), 16, 220.0)
	floater(rect.get_center() + Vector2(0, -120) * S, str(cust["name"]) + " left! -1 ♥", Color("#ff8a8a"))
	customers[idx] = {}
	spawn_timers[idx] = rng.randf_range(1.4, 2.6)
	if idx == selected:
		_reset_making()
		_select_next()
	if hearts <= 0:
		finish_game(false, "Three customers walked out after " + str(served) + " drinks served and " + str(coins) + " coins earned.")

func game_press(pos: Vector2) -> void:
	for i in customers.size():
		if _customer_rect(i).has_point(pos) and not customers[i].is_empty():
			if i != selected:
				selected = i
				_reset_making()
				play_sfx("click", 1.1)
				var cust: Dictionary = customers[i]
				set_hint(str(cust["name"]) + " wants a " + str(DRINKS[int(cust["drink"])]["name"]))
			return

func game_button(id: String) -> bool:
	if id.begins_with("station_"):
		_tap_station(int(id.trim_prefix("station_")))
		return true
	if id == "serve":
		_serve()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
	for i in keys.size():
		if k == keys[i]:
			_tap_station(i)
			return
	if k == KEY_SPACE or k == KEY_ENTER:
		_serve()

func game_update(delta: float) -> void:
	wrong_t = maxf(0.0, wrong_t - delta)
	# step timing needle
	if step_active:
		step_t += delta / STEP_TIME
		if step_t >= 1.0:
			_complete_step("overdone")
	# customers: arrivals + patience
	for i in customers.size():
		if customers[i].is_empty():
			spawn_timers[i] = float(spawn_timers[i]) - delta
			if float(spawn_timers[i]) <= 0.0 and state == State.PLAY:
				customers[i] = _make_customer()
				play_sfx("pop", 1.2)
				if _selected_customer().is_empty():
					selected = i
					_reset_making()
		else:
			var cust: Dictionary = customers[i]
			cust["arrive"] = minf(1.0, float(cust["arrive"]) + delta * 2.2)
			cust["patience"] = float(cust["patience"]) - delta
			if float(cust["patience"]) <= 0.0:
				_customer_leaves(i)
				if state != State.PLAY:
					return

func setup_demo() -> void:
	score = 860
	coins = 214
	tips_earned = 46
	served = 3
	quota = 6
	hearts = 3
	customers = [
		{"drink": 1, "patience": 30.0, "max": 40.0, "name": "Ava", "skin": 0, "hair": 3, "shirt": 0, "arrive": 1.0},
		{"drink": 2, "patience": 21.0, "max": 40.0, "name": "Ben", "skin": 2, "hair": 0, "shirt": 1, "arrive": 1.0},
		{"drink": 0, "patience": 36.0, "max": 40.0, "name": "Cleo", "skin": 3, "hair": 4, "shirt": 4, "arrive": 1.0},
	]
	spawn_timers = [9.0, 9.0, 9.0]
	selected = 0
	step_idx = 2
	step_active = true
	step_t = 0.52
	perfects = 1
	mistakes = 0

func _draw_cup(c: Vector2, s: float, drink_idx: int, fill_frac: float) -> void:
	var drink: Dictionary = DRINKS[drink_idx]
	var colr: Color = drink["color"]
	# saucer + cup body
	draw_circle(c + Vector2(0, s * 0.78), s * 0.95, Color("#e8eef2"))
	draw_circle(c + Vector2(0, s * 0.74), s * 0.78, Color("#c9d6df"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.78, -s * 0.55), c + Vector2(s * 0.78, -s * 0.55),
		c + Vector2(s * 0.55, s * 0.72), c + Vector2(-s * 0.55, s * 0.72)]), Color.WHITE)
	draw_arc(c + Vector2(s * 0.82, s * 0.05), s * 0.34, -PI * 0.55, PI * 0.55, 18, Color.WHITE, s * 0.14)
	# drink layers by fill
	if fill_frac > 0.02:
		var top_y2 := -s * 0.55 + (1.0 - fill_frac) * s * 1.05
		var half_top := lerpf(s * 0.55, s * 0.78, (top_y2 + s * 0.55) / (s * 1.27))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-half_top, top_y2), c + Vector2(half_top, top_y2),
			c + Vector2(s * 0.55, s * 0.72), c + Vector2(-s * 0.55, s * 0.72)]), colr)
		draw_circle(c + Vector2(0, top_y2), half_top * 0.92, colr.lightened(0.22))
		rr(Rect2(c + Vector2(-half_top * 0.92, top_y2 - s * 0.10), Vector2(half_top * 1.84, s * 0.20)),
			colr.lightened(0.22), s * 0.09)
		if fill_frac > 0.85:
			# latte-art heart
			draw_circle(c + Vector2(-s * 0.14, top_y2 - s * 0.02), s * 0.15, Color("#fff8e1"))
			draw_circle(c + Vector2(s * 0.14, top_y2 - s * 0.02), s * 0.15, Color("#fff8e1"))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.26, top_y2), c + Vector2(s * 0.26, top_y2), c + Vector2(0, top_y2 + s * 0.34)]),
				Color("#fff8e1"))
	# steam curls
	for dx in [-0.3, 0.05, 0.38]:
		var sway := sin(time * 3.0 + dx * 8.0) * s * 0.08
		draw_arc(c + Vector2(dx * s + sway, -s * 0.92), s * 0.17, PI * 0.9, PI * 2.1, 14,
			Color(1, 1, 1, 0.65), s * 0.07)

func _draw_person(c: Vector2, s: float, cust: Dictionary, mood: float) -> void:
	var skin: Color = SKINS[int(cust["skin"])]
	var hair: Color = HAIRS[int(cust["hair"])]
	var shirt: Color = SHIRTS[int(cust["shirt"])]
	# body
	rr(Rect2(c + Vector2(-s * 0.62, s * 0.42), Vector2(s * 1.24, s * 0.95)), shirt, s * 0.3)
	rr(Rect2(c + Vector2(-s * 0.62, s * 0.42), Vector2(s * 1.24, s * 0.24)), shirt.lightened(0.25), s * 0.12)
	# head + hair
	draw_circle(c, s * 0.55, skin)
	draw_arc(c + Vector2(0, -s * 0.10), s * 0.55, PI * 0.95, PI * 2.05, 22, hair, s * 0.34)
	draw_circle(c + Vector2(-s * 0.52, -s * 0.18), s * 0.20, hair)
	draw_circle(c + Vector2(s * 0.52, -s * 0.18), s * 0.20, hair)
	for ex in [-0.20, 0.20]:
		draw_circle(c + Vector2(ex * s, -s * 0.02), s * 0.075, Color("#263238"))
	for ex2 in [-0.34, 0.34]:
		draw_circle(c + Vector2(ex2 * s, s * 0.20), s * 0.12, Color(1, 0.6, 0.65, 0.6))
	if mood > 0.45:
		draw_arc(c + Vector2(0, s * 0.14), s * 0.24, 0.35, PI - 0.35, 14, Color("#8a5a2b"), s * 0.07)
	elif mood > 0.2:
		draw_line(c + Vector2(-s * 0.16, s * 0.32), c + Vector2(s * 0.16, s * 0.32), Color("#8a5a2b"), s * 0.07)
	else:
		draw_arc(c + Vector2(0, s * 0.52), s * 0.22, PI + 0.4, TAU - 0.4, 14, Color("#8a5a2b"), s * 0.07)
		for ex3 in [-0.20, 0.20]:
			draw_line(c + Vector2(ex3 * s - s * 0.13, -s * 0.24), c + Vector2(ex3 * s + s * 0.13, -s * 0.16),
				Color("#263238"), s * 0.06)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#3a2418"))
	# machine silhouette
	rr(Rect2(c + Vector2(-r * 0.82, -r * 0.85), Vector2(r * 1.64, r * 0.85)), Color("#8d93a3"), r * 0.12)
	rr(Rect2(c + Vector2(-r * 0.82, -r * 0.85), Vector2(r * 1.64, r * 0.3)), Color("#b8bfc9"), r * 0.12)
	for i in 3:
		draw_circle(c + Vector2(-r * 0.5 + i * r * 0.5, -r * 0.62), r * 0.11,
			[Color("#ff4757"), Color("#ffd60a"), Color("#2ee66b")][i])
	rr(Rect2(c + Vector2(-r * 0.22, -r * 0.28), Vector2(r * 0.44, r * 0.3)), Color("#5a6068"), r * 0.06)
	draw_line(c + Vector2(0, r * 0.02), c + Vector2(0, r * 0.3), Color("#b08968"), r * 0.07)
	_draw_cup(c + Vector2(0, r * 0.55), r * 0.52, 1, 1.0)
	for o in [Vector2(-0.78, 0.55), Vector2(0.78, 0.5)]:
		draw_circle(c + o * r, r * 0.16, Color("#6d4c41"))
		draw_arc(c + o * r, r * 0.16, -1.2, 1.2, 12, Color("#3e2723"), r * 0.05)

func game_draw() -> void:
	hud("SCORE  " + str(score), "SERVED " + str(served) + "/" + str(quota))
	chip(Rect2(margin() + 176.0 * S, top_y() + 68.0 * S, 200.0 * S, 50.0 * S), "🪙 " + str(coins), 25.0)
	var hearts_str := ""
	for i in 3:
		hearts_str += "♥" if i < hearts else "♡"
	text_right(hearts_str, Vector2(W - margin() - 70.0 * S, top_y() + 94.0 * S), 36.0 * S, Color("#ff6b9d"))
	for i in customers.size():
		var rect := _customer_rect(i)
		var cust: Dictionary = customers[i]
		if cust.is_empty():
			rr(rect, Color(0, 0, 0, 0.25), 20.0 * S, Color(1, 1, 1, 0.18), 1)
			text_center("…", rect.get_center(), 44.0 * S, Color(1, 1, 1, 0.5), rect.size.x)
			continue
		var is_sel := i == selected
		var slide := (1.0 - float(cust["arrive"])) * 60.0 * S
		var r2 := Rect2(rect.position + Vector2(0, slide), rect.size)
		rr(r2, Color("#fff3e0") if is_sel else Color(1, 1, 1, 0.82), 20.0 * S,
			col("accent2") if is_sel else Color(1, 1, 1, 0.3), 4 if is_sel else 1)
		var frac := clampf(float(cust["patience"]) / maxf(1.0, float(cust["max"])), 0.0, 1.0)
		_draw_person(r2.get_center() + Vector2(0, 6) * S, 52.0 * S, cust, frac)
		text_center(str(cust["name"]), r2.position + Vector2(r2.size.x * 0.5, 26.0 * S), 25.0 * S, Color("#3a2418"), r2.size.x)
		# order bubble
		var bubble := Rect2(r2.position + Vector2(r2.size.x - 92.0 * S, 40.0 * S), Vector2(84, 76) * S)
		rr(bubble, Color.WHITE, 14.0 * S, Color(0, 0, 0, 0.15), 1)
		_draw_cup(bubble.get_center() + Vector2(0, 4) * S, 30.0 * S, int(cust["drink"]), 1.0)
		text_center(str(DRINKS[int(cust["drink"])]["name"]),
			r2.position + Vector2(r2.size.x * 0.5, r2.size.y - 52.0 * S), 23.0 * S, Color("#5a3a24"), r2.size.x - 10.0 * S)
		# patience bar
		var pb := Rect2(r2.position + Vector2(12, r2.size.y - 34.0 * S), Vector2(r2.size.x - 24.0 * S, 16.0 * S))
		rr(pb, Color(0, 0, 0, 0.25), 8.0 * S)
		var pcol := Color("#2ee66b") if frac > 0.5 else (Color("#ffd60a") if frac > 0.25 else Color("#ff4757"))
		if frac <= 0.25 and sin(time * 10.0) > 0.0:
			pcol = Color("#ff8a8a")
		rr(Rect2(pb.position, Vector2(pb.size.x * frac, pb.size.y)), pcol, 8.0 * S)
		if is_sel:
			text_center("▼ making", r2.position + Vector2(r2.size.x * 0.5, -16.0 * S), 21.0 * S, col("accent2"), r2.size.x)
	var strip := Rect2(margin(), top_y() + 346.0 * S, W - 2.0 * margin(), 94.0 * S)
	rr(strip, Color(0, 0, 0, 0.38), 18.0 * S, Color(1, 1, 1, 0.25), 1)
	var cust2 := _selected_customer()
	if cust2.is_empty():
		text_center("Waiting for customers…", strip.get_center(), 27.0 * S, Color(1, 1, 1, 0.85), strip.size.x)
	else:
		var drink: Dictionary = DRINKS[int(cust2["drink"])]
		text_left(str(cust2["name"]) + "'s " + str(drink["name"]) + "  🪙" + str(drink["price"]),
			strip.position + Vector2(20, 28) * S, 25.0 * S, Color("#ffe9c9"))
		var steps: Array = drink["steps"]
		var slot := minf(86.0 * S, (strip.size.x - 40.0 * S) / maxf(1.0, float(steps.size())))
		var start_x := strip.get_center().x - slot * float(steps.size()) * 0.5
		for i in steps.size():
			var ctr := Vector2(start_x + slot * (float(i) + 0.5), strip.position.y + 62.0 * S)
			var st: Dictionary = STEPS[int(steps[i])]
			var done := i < step_idx
			var current := i == step_idx
			draw_circle(ctr, 24.0 * S, Color("#b8f0d8") if done else (Color("#ffe27a") if current else Color(1, 1, 1, 0.25)))
			if current and not _drink_ready():
				draw_arc(ctr, 24.0 * S + sin(time * 5.0) * 3.0 * S, 0, TAU, 26, col("accent2"), 3.5 * S)
			text_center(str(st["icon"]), ctr, 26.0 * S, Color.WHITE, 52.0 * S)
			if done:
				text_center("✓", ctr + Vector2(18, -18) * S, 24.0 * S, Color("#157347"), 36.0 * S)
			if i < steps.size() - 1:
				text_center("›", ctr + Vector2(slot * 0.5, 0), 26.0 * S, Color(1, 1, 1, 0.8), 26.0 * S)
	var machine := Rect2(W * 0.5 - 190.0 * S, top_y() + 452.0 * S, 380.0 * S, 150.0 * S)
	rr(machine, Color("#8d93a3"), 20.0 * S, Color(1, 1, 1, 0.4), 2)
	rr(Rect2(machine.position, Vector2(machine.size.x, 44.0 * S)), Color("#b8bfc9"), 20.0 * S)
	for i in 4:
		draw_circle(machine.position + Vector2(52.0 + i * 92.0, 22.0) * S, 11.0 * S,
			[Color("#ff4757"), Color("#ffd60a"), Color("#2ee66b"), Color("#38e1ff")][i])
	rr(Rect2(machine.get_center() + Vector2(-46, -6) * S, Vector2(92, 52) * S), Color("#5a6068"), 10.0 * S)
	rr(Rect2(machine.position + Vector2(24, 62) * S, Vector2(86, 66) * S), Color(0, 0, 0, 0.25), 10.0 * S)
	rr(Rect2(machine.position + Vector2(machine.size.x - 110.0 * S, 62.0 * S), Vector2(86, 66) * S), Color(0, 0, 0, 0.25), 10.0 * S)
	text_center("🫘", machine.position + Vector2(67, 95) * S, 36.0 * S, Color.WHITE, 80.0 * S)
	text_center("🥛", machine.position + Vector2(machine.size.x - 67.0 * S, 95.0 * S), 36.0 * S, Color.WHITE, 80.0 * S)
	rr(Rect2(margin(), top_y() + 640.0 * S, W - 2.0 * margin(), 26.0 * S), Color("#6d4c41"), 10.0 * S)
	var cup_c := Vector2(W * 0.5, top_y() + 596.0 * S)
	if step_active:
		var stream_col: Color = STEPS[_needed_step()]["color"]
		draw_line(Vector2(W * 0.5, machine.position.y + machine.size.y - 6.0 * S),
			cup_c + Vector2(0, -34) * S, stream_col, 7.0 * S)
		for i in 4:
			var sy := fmod(time * 260.0 + i * 22.0, 60.0) * S
			draw_circle(Vector2(W * 0.5 + sin(time * 20.0 + i) * 3.0 * S, cup_c.y - 40.0 * S + sy), 4.0 * S, stream_col)
	if not cust2.is_empty():
		var steps2: Array = DRINKS[int(cust2["drink"])]["steps"]
		var fill := float(step_idx) / maxf(1.0, float(steps2.size()))
		if step_active:
			fill += step_t / maxf(1.0, float(steps2.size()))
		_draw_cup(cup_c, 62.0 * S, int(cust2["drink"]), clampf(fill, 0.0, 1.0))
	else:
		_draw_cup(cup_c, 62.0 * S, 1, 0.0)
	if perfects > 0:
		chip(Rect2(W - margin() - 196.0 * S, top_y() + 560.0 * S, 196.0 * S, 46.0 * S),
			"★ PERFECT x" + str(perfects), 23.0)
	var tbar := Rect2(margin(), top_y() + 688.0 * S, W - 2.0 * margin(), 40.0 * S)
	rr(tbar, Color(0, 0, 0, 0.45), 20.0 * S, Color(1, 1, 1, 0.3), 1)
	var zone := Rect2(tbar.position.x + tbar.size.x * SWEET_LO, tbar.position.y + 4.0 * S,
		tbar.size.x * (SWEET_HI - SWEET_LO), tbar.size.y - 8.0 * S)
	rr(zone, Color("#2ee66b"), 14.0 * S)
	text_center("PERFECT", zone.get_center(), 19.0 * S, Color("#0d3d24"), zone.size.x + 30.0 * S)
	if step_active:
		rr(Rect2(tbar.position + Vector2(4, 4) * S,
			Vector2((tbar.size.x - 8.0 * S) * clampf(step_t, 0.0, 1.0), tbar.size.y - 8.0 * S)),
			Color(1, 0.85, 0.3, 0.55), 15.0 * S)
		var nx := tbar.position.x + tbar.size.x * clampf(step_t, 0.0, 1.0)
		draw_line(Vector2(nx, tbar.position.y - 6.0 * S), Vector2(nx, tbar.position.y + tbar.size.y + 6.0 * S),
			Color.WHITE, 5.0 * S)
		text_center("Tap " + str(STEPS[_needed_step()]["name"]) + " again in the green!",
			Vector2(W * 0.5, tbar.position.y - 20.0 * S), 24.0 * S, Color("#ffe27a"), W - 60.0 * S)
	else:
		text_left("Timing bar", tbar.position + Vector2(18, 20) * S, 21.0 * S, Color(1, 1, 1, 0.75))
	var needed := _needed_step()
	for i in STEPS.size():
		var rect := _station_rect(i)
		var st2: Dictionary = STEPS[i]
		var c: Color = st2["color"]
		if i == wrong_flash and wrong_t > 0.0:
			c = Color("#ff2038")
		elif i == needed and not step_active:
			c = c.lightened(0.25 + 0.2 * sin(time * 6.0))
		elif i == needed and step_active:
			c = Color("#2ee66b")
		if state == State.PLAY:
			add_button("station_" + str(i), rect, "", c, Color.WHITE, 24.0)
		else:
			rr(rect, c, 20.0 * S, Color(1, 1, 1, 0.35), 2)
		if i == needed and not _drink_ready():
			rr(rect.grow(3.0 * S), Color(1, 0.9, 0.3, 0.20), 22.0 * S, Color("#ffe27a"), 3)
		text_center(str(st2["icon"]), rect.get_center() + Vector2(0, -20) * S, 38.0 * S, Color.WHITE, rect.size.x)
		text_center(str(st2["name"]), rect.get_center() + Vector2(0, 24) * S, 25.0 * S,
			Color("#263238") if i in [3, 5] or (i == needed and step_active) else Color.WHITE, rect.size.x)
	var srect := _serve_rect()
	var ready2 := _drink_ready()
	var scol := Color("#2ee66b") if ready2 else Color(0.42, 0.38, 0.40, 0.9)
	if state == State.PLAY:
		add_button("serve", srect, "☕ SERVE" + ("  ✓" if ready2 else ""), scol,
			Color("#0d3d24") if ready2 else Color.WHITE, 36.0)
	else:
		rr(srect, scol, 20.0 * S, Color(1, 1, 1, 0.35), 2)
		text_center("☕ SERVE", srect.get_center(), 36.0 * S, Color.WHITE, srect.size.x)
