extends "res://scripts/framework.gd"
# Pizza Oven Chef — toggle toppings to match a ticket, bake in the perfect zone, serve hot.

# name, short label, colour
const TOPPINGS := [
	["Pepperoni", "PEPPERONI", Color("#c0392b")],
	["Mushroom", "MUSHROOM", Color("#d9c7a7")],
	["Bell Pepper", "PEPPER", Color("#2e9e4f")],
	["Red Onion", "ONION", Color("#9b5de5")],
	["Olives", "OLIVES", Color("#3b3b4f")],
	["Basil", "BASIL", Color("#57cc5e")],
	["Sausage", "SAUSAGE", Color("#8a5a33")],
	["Pineapple", "PINEAPPLE", Color("#ffd60a")],
]
const NAMES := ["Mia", "Leo", "Ava", "Sam", "Zoe", "Max", "Ivy", "Ben", "Lily", "Omar", "Nora", "Eli"]
const SKINS := [Color("#f2c79b"), Color("#c98a5e"), Color("#8a5a3b"), Color("#ffe0bd")]
const HAIRS := [Color("#3b2a1e"), Color("#8a5a33"), Color("#e8c97a"), Color("#20242b"), Color("#c75146")]
const SHIRTS := [Color("#4dabf7"), Color("#ff8fab"), Color("#57cc5e"), Color("#ffd60a"), Color("#9b5de5"), Color("#ff8a3d")]

var orders: Array = [] # {want:Array[int], patience, patience_max, name, skin, hair, shirt}
var chosen: Array = [] # bool per topping on current pizza
var phase: String = "top" # top, baking, baked
var bake: float = 0.0 # 0..115, perfect 68..86, burnt > 98
var bake_speed: float = 16.0
var served: int = 0
var quota: int = 5
var strikes: int = 0
var streak: int = 0
var max_topping: int = 4
var ended: bool = false
var total_score: int = 0
var rng_local := RandomNumberGenerator.new()

func config() -> Dictionary:
	return {
		"title": "Pizza Oven Chef",
		"tagline": "Top it right, bake it perfect, serve it hot!",
		"howto": "Read the customer tickets, then tap toppings to add or remove them until your pizza matches one ticket exactly — no missing toppings, no extras.\n\nTap BAKE to slide it into the oven. The bake meter climbs: pull it out in the green PERFECT zone for the best tips. Too soon is doughy, too late is burnt (bin it and start again).\n\nTap SERVE to hand the pizza to the matching customer. Patience bars keep draining while you bake, so work fast. Three walk-outs ends the shift; later levels add toppings, bigger orders and a hotter, faster oven.",
		"seed": 3909, "sfx_base": 659.3,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 659.3],
		"palette": {"bg_top": Color("#5c1a1a"), "bg_bottom": Color("#c7512f"), "accent": Color("#ffb703"), "accent2": Color("#7bc950"), "panel": Color("#431212")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#7a2e1d"))
	_draw_pizza(c, r * 0.88, [true, true, true, false, true, true, false, false], 0.78)
	# oven flames below
	for i in 5:
		var fx := c.x + (float(i) - 2.0) * r * 0.34
		draw_colored_polygon(PackedVector2Array([Vector2(fx - r * 0.13, c.y + r * 1.02), Vector2(fx + r * 0.13, c.y + r * 1.02), Vector2(fx, c.y + r * 0.72)]), Color("#ff8a3d"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	ended = false
	served = 0
	strikes = 0
	streak = 0
	phase = "top"
	bake = 0.0
	quota = 4 + mini(level, 6)
	max_topping = mini(4 + maxi(0, level - 1), 7)
	bake_speed = 15.0 + float(mini(level, 8)) * 1.6
	rng_local.seed = 3909 + level * 15485863 + int(time * 10.0)
	chosen = [false, false, false, false, false, false, false, false]
	orders.clear()
	for i in 3:
		orders.append(_make_order())
	set_hint("Match a ticket's toppings, then BAKE!")

func _make_order() -> Dictionary:
	var count := mini(2 + int(level / 2) + rng_local.randi_range(0, 1), max_topping + 1)
	var pool: Array = []
	for i in max_topping + 1:
		pool.append(i)
	pool.shuffle()
	var want: Array = pool.slice(0, count)
	want.sort()
	var patience := clampf(66.0 - float(level - 1) * 4.0, 38.0, 66.0) * rng_local.randf_range(0.9, 1.15)
	return {
		"want": want, "patience": patience, "patience_max": patience,
		"name": NAMES[rng_local.randi_range(0, NAMES.size() - 1)],
		"skin": rng_local.randi_range(0, SKINS.size() - 1),
		"hair": rng_local.randi_range(0, HAIRS.size() - 1),
		"shirt": rng_local.randi_range(0, SHIRTS.size() - 1),
	}

func _chosen_list() -> Array:
	var out: Array = []
	for i in chosen.size():
		if bool(chosen[i]):
			out.append(i)
	return out

func _quality() -> String:
	if bake < 50.0:
		return "doughy"
	if bake < 68.0:
		return "light"
	if bake <= 86.0:
		return "perfect"
	if bake <= 98.0:
		return "crispy"
	return "burnt"

func _toggle_topping(t: int) -> void:
	if ended or phase != "top":
		return
	if t > max_topping:
		play_sfx("hit", 0.8)
		set_hint(str(TOPPINGS[t][0]) + " unlocks on a later level!")
		return
	chosen[t] = not bool(chosen[t])
	play_sfx("pop", 1.25 if bool(chosen[t]) else 0.8)
	if bool(chosen[t]):
		burst(_pizza_center(), Color(TOPPINGS[t][2]), 10, 170.0)

func _start_bake() -> void:
	if ended or phase != "top":
		return
	if _chosen_list().size() == 0:
		set_hint("Add at least one topping first!")
		play_sfx("click", 0.8)
		return
	phase = "baking"
	bake = 0.0
	play_sfx("shoot", 0.9)
	set_hint("Pull it out in the green PERFECT zone!")

func _take_out() -> void:
	if phase != "baking":
		return
	phase = "baked"
	var q := _quality()
	match q:
		"perfect":
			play_sfx("match", 1.2)
			burst(_pizza_center(), col("accent"), 22, 260.0)
			set_hint("PERFECT bake! Now SERVE it hot!")
		"burnt":
			play_sfx("explode", 1.4)
			add_shake(5.0)
			set_hint("Burnt! TRASH it and start a fresh pizza")
		"doughy":
			play_sfx("hit", 0.8)
			set_hint("Doughy... serve it anyway or trash it")
		_:
			play_sfx("pop", 1.0)
			set_hint(q.capitalize() + " bake — SERVE it!")

func _serve() -> void:
	if ended or phase != "baked":
		return
	if _quality() == "burnt":
		play_sfx("hit", 0.7)
		set_hint("Nobody wants a burnt pizza — TRASH it!")
		return
	var mine := _chosen_list()
	var match_idx := -1
	for i in orders.size():
		if orders[i]["want"] == mine:
			match_idx = i
			break
	if match_idx < 0:
		play_sfx("hit", 0.75)
		add_shake(5.0)
		streak = 0
		set_hint("No ticket matches those toppings!")
		return
	var order: Dictionary = orders[match_idx]
	var frac := clampf(float(order["patience"]) / float(order["patience_max"]), 0.0, 1.0)
	var q := _quality()
	var q_bonus := 80 if q == "perfect" else (40 if q == "crispy" or q == "light" else 0)
	streak += 1
	var gain := 100 + q_bonus + int(frac * 50.0) + (streak - 1) * 20
	total_score += gain
	score = total_score
	served += 1
	play_sfx("coin", 1.15)
	burst(_pizza_center(), col("accent2"), 24, 300.0)
	floater(_pizza_center() + Vector2(0, -170.0 * S), "+" + str(gain) + " " + q.to_upper() + "!", col("accent"))
	orders[match_idx] = _make_order()
	_reset_pizza()
	set_hint("Served " + str(served) + "/" + str(quota) + (("  Streak x" + str(streak) + "!") if streak >= 2 else ""))
	_check_end()

func _reset_pizza() -> void:
	chosen = [false, false, false, false, false, false, false, false]
	phase = "top"
	bake = 0.0

func _check_end() -> void:
	if ended:
		return
	if served >= quota:
		ended = true
		var bonus := (3 - strikes) * 100
		total_score += bonus
		score = total_score
		finish_game(true, str(served) + " pizzas served hot! Happy-customer bonus +" + str(bonus) + ". The oven glows with pride.", "Shift Complete!")
	elif strikes >= 3:
		ended = true
		finish_game(false, "Three customers left hungry after " + str(served) + " served. Match the reddest ticket and pull pizzas in the green zone!", "Oven Overwhelmed")

func game_button(id: String) -> bool:
	if id.begins_with("top"):
		_toggle_topping(int(id.substr(3)))
		return true
	match id:
		"bake":
			_start_bake()
			return true
		"takeout":
			_take_out()
			return true
		"serve":
			_serve()
			return true
		"trash":
			if phase != "baking":
				_reset_pizza()
				streak = 0
				play_sfx("splash", 0.9)
				set_hint("Fresh dough ready — top it again")
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_1 and k <= KEY_8:
		_toggle_topping(k - KEY_1)
	elif k == KEY_SPACE or k == KEY_ENTER:
		if phase == "top":
			_start_bake()
		elif phase == "baking":
			_take_out()
		else:
			_serve()
	elif k == KEY_T:
		game_button("trash")

func game_update(delta: float) -> void:
	if ended:
		return
	if phase == "baking":
		bake += bake_speed * delta
		if bake >= 115.0:
			bake = 115.0
			_take_out()
	for i in orders.size():
		var o: Dictionary = orders[i]
		o["patience"] = float(o["patience"]) - delta
		if float(o["patience"]) <= 0.0:
			strikes += 1
			streak = 0
			play_sfx("lose", 1.3)
			add_shake(6.0)
			set_hint(str(o["name"]) + " left hungry! (" + str(strikes) + "/3)")
			orders[i] = _make_order()
			_check_end()
			if ended:
				return

func setup_demo() -> void:
	total_score = 720
	score = 720
	served = 2
	streak = 2
	for o in orders:
		o["patience"] = float(o["patience_max"]) * 0.82
	# Match the first ticket exactly, mid-bake in the perfect approach.
	var want: Array = orders[0]["want"]
	chosen = [false, false, false, false, false, false, false, false]
	for t in want:
		chosen[int(t)] = true
	phase = "baking"
	bake = 62.0

func _pizza_center() -> Vector2:
	return Vector2(W / 2.0, H * 0.475)

# ---------- drawing ----------
func _draw_topping_piece(c: Vector2, t: int, sc: float) -> void:
	var colr: Color = TOPPINGS[t][2]
	match t:
		0: # pepperoni
			draw_circle(c, 21.0 * S * sc, colr)
			draw_circle(c, 16.0 * S * sc, Color("#d94f3d"))
			for o in [Vector2(-6, -4), Vector2(7, 3), Vector2(-2, 8)]:
				draw_circle(c + o * S * sc, 3.5 * S * sc, Color("#8f2a1e"))
		1: # mushroom
			draw_arc(c + Vector2(0, 2) * S * sc, 17.0 * S * sc, PI, TAU, 14, colr, 13.0 * S * sc)
			rr(Rect2(c + Vector2(-6, 0) * S * sc, Vector2(12, 15) * S * sc), Color("#efe3cc"), 4.0 * S * sc)
		2: # pepper strip
			draw_arc(c, 15.0 * S * sc, 0.3, PI * 1.35, 12, colr, 8.0 * S * sc)
		3: # onion ring
			draw_arc(c, 15.0 * S * sc, 0, TAU, 18, colr, 5.0 * S * sc)
			draw_arc(c, 8.0 * S * sc, 0, TAU, 14, Color("#c9a7eb"), 4.0 * S * sc)
		4: # olive
			draw_circle(c, 11.0 * S * sc, colr)
			draw_circle(c, 5.0 * S * sc, Color("#7a7a8f"))
		5: # basil leaf
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -19) * S * sc, c + Vector2(13, 0) * S * sc, c + Vector2(0, 19) * S * sc, c + Vector2(-13, 0) * S * sc]), colr)
			draw_line(c + Vector2(0, -16) * S * sc, c + Vector2(0, 16) * S * sc, Color("#2e7d4f"), 3.0 * S * sc)
		6: # sausage crumble
			for o in [Vector2(-8, 2), Vector2(6, -6), Vector2(8, 8), Vector2(-4, -10)]:
				draw_circle(c + o * S * sc, 9.0 * S * sc, colr)
			draw_circle(c + Vector2(-3, -3) * S * sc, 3.5 * S * sc, Color(1, 1, 1, 0.35))
		7: # pineapple chunk
			rr(Rect2(c - Vector2(14, 11) * S * sc, Vector2(28, 22) * S * sc), colr, 6.0 * S * sc)
			draw_line(c + Vector2(-10, -7) * S * sc, c + Vector2(10, 7) * S * sc, Color("#e0a800"), 3.0 * S * sc)

func _draw_pizza(c: Vector2, r: float, tops: Array, bake_frac: float) -> void:
	# bake_frac 0 raw .. 1 perfect .. >1.15 burnt tint
	var crust := Color("#f2d5a0").lerp(Color("#c97b3d"), clampf(bake_frac, 0.0, 1.0))
	var cheese := Color("#ffe9a8").lerp(Color("#ffb703"), clampf(bake_frac, 0.0, 1.0))
	if bake_frac > 1.15:
		crust = crust.lerp(Color("#4a3428"), clampf((bake_frac - 1.15) * 2.2, 0.0, 0.85))
		cheese = cheese.lerp(Color("#6e4a2f"), clampf((bake_frac - 1.15) * 2.2, 0.0, 0.85))
	draw_circle(c + Vector2(0, r * 0.05), r * 1.02, Color(0, 0, 0, 0.22))
	draw_circle(c, r, crust)
	draw_circle(c, r * 0.86, Color("#d94f3d")) # sauce ring
	draw_circle(c, r * 0.80, cheese)
	# cheese bubbles / browning spots
	var br := RandomNumberGenerator.new()
	br.seed = 31
	for i in 14:
		var a := br.randf() * TAU
		var d := br.randf_range(0.1, 0.68) * r
		var spot := Color(1, 1, 1, 0.20) if bake_frac < 0.5 else Color("#d98a2b", 0.45)
		draw_circle(c + Vector2(cos(a), sin(a)) * d, r * br.randf_range(0.04, 0.08), spot)
	# slice lines
	for i in 4:
		var a := float(i) * PI / 4.0 + 0.4
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.12, c + Vector2(cos(a), sin(a)) * r * 0.8, Color(0, 0, 0, 0.10), 3.0 * S)
	# topping pieces at seeded spots per topping
	for t in tops.size():
		if not bool(tops[t]):
			continue
		var tr := RandomNumberGenerator.new()
		tr.seed = 900 + t * 137
		var pieces := 6 if t != 4 else 8
		for i in pieces:
			var a := tr.randf() * TAU
			var d := tr.randf_range(0.14, 0.64) * r
			_draw_topping_piece(c + Vector2(cos(a), sin(a)) * d, t, r / (152.0 * S))

func _draw_face(c: Vector2, r: float, o: Dictionary) -> void:
	var frac := clampf(float(o["patience"]) / float(o["patience_max"]), 0.0, 1.0)
	rr(Rect2(c + Vector2(-r * 0.85, r * 0.62), Vector2(r * 1.7, r * 0.8)), SHIRTS[int(o["shirt"])], r * 0.3)
	draw_circle(c, r, SKINS[int(o["skin"])])
	draw_arc(c + Vector2(0, -r * 0.12), r * 0.98, PI * 1.02, PI * 1.98, 20, HAIRS[int(o["hair"])], r * 0.42)
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.36, -r * 0.05), r * 0.11, Color("#26221f"))
		draw_circle(c + Vector2(sx * r * 0.62, r * 0.28), r * 0.16, Color(1, 0.55, 0.5, 0.45))
	if frac > 0.45:
		draw_arc(c + Vector2(0, r * 0.22), r * 0.38, PI * 0.15, PI * 0.85, 14, Color("#8a4a3b"), r * 0.09)
	elif frac > 0.22:
		draw_line(c + Vector2(-r * 0.3, r * 0.48), c + Vector2(r * 0.3, r * 0.48), Color("#8a4a3b"), r * 0.09)
	else:
		draw_arc(c + Vector2(0, r * 0.78), r * 0.36, PI * 1.18, PI * 1.82, 14, Color("#8a4a3b"), r * 0.09)
		text_center("!", c + Vector2(r * 1.05, -r * 0.75), r * 0.9, Color("#e63946"), r)

func game_draw() -> void:
	# pizzeria backdrop: brick hints + hanging lamps
	var br := RandomNumberGenerator.new()
	br.seed = 12
	for row in 7:
		for i in 6:
			var bx := float(i) * W / 6.0 + (W / 12.0 if row % 2 == 1 else 0.0)
			rr(Rect2(bx + 4.0 * S, 128.0 * S + float(row) * 44.0 * S, W / 6.0 - 8.0 * S, 36.0 * S), Color(1, 1, 1, 0.05), 6.0 * S)
	for lx in [0.2, 0.5, 0.8]:
		var lamp := Vector2(W * lx, 128.0 * S)
		draw_line(lamp + Vector2(0, -128) * S, lamp, Color(0, 0, 0, 0.4), 4.0 * S)
		draw_colored_polygon(PackedVector2Array([lamp + Vector2(-30, 26) * S, lamp + Vector2(30, 26) * S, lamp + Vector2(12, -8) * S, lamp + Vector2(-12, -8) * S]), Color("#2e7d4f"))
		draw_circle(lamp + Vector2(0, 30) * S, 11.0 * S, Color("#ffe9a8"))
		draw_circle(lamp + Vector2(0, 34) * S, 30.0 * S, Color(1, 0.9, 0.55, 0.16))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 318.0 * S, top_y() + 72.0 * S, 318.0 * S, 50.0 * S), "SERVED " + str(served) + "/" + str(quota) + "   LEFT " + str(strikes) + "/3", 24.0)
	if streak >= 2:
		chip(Rect2(margin(), top_y() + 72.0 * S, 210.0 * S, 50.0 * S), "STREAK x" + str(streak), 25.0)
	# tickets
	var card_y := top_y() + 140.0 * S
	var card_w := (W - 2.0 * margin() - 28.0 * S) / 3.0
	var card_h := 216.0 * S
	var mine := _chosen_list()
	for i in orders.size():
		var o: Dictionary = orders[i]
		var rect := Rect2(margin() + float(i) * (card_w + 14.0 * S), card_y, card_w, card_h)
		var is_match: bool = o["want"] == mine and mine.size() > 0
		rr(rect, Color("#fff8ec"), 20.0 * S, col("accent2") if is_match else Color(0, 0, 0, 0.18), 4 if is_match else 2)
		_draw_face(rect.position + Vector2(50.0 * S, 54.0 * S), 32.0 * S, o)
		text_left(str(o["name"]), rect.position + Vector2(92.0 * S, 42.0 * S), 27.0 * S, Color("#431212"))
		if is_match:
			text_left("MATCH!", rect.position + Vector2(92.0 * S, 74.0 * S), 23.0 * S, Color("#2e9e4f"))
		# wanted topping icons in a row/grid
		var want: Array = o["want"]
		for wi in want.size():
			var t := int(want[wi])
			var ix := rect.position.x + 34.0 * S + float(wi % 4) * 46.0 * S
			var iy := rect.position.y + 122.0 * S + float(wi / 4) * 46.0 * S
			var have := bool(chosen[t])
			draw_circle(Vector2(ix, iy), 21.0 * S, Color("#e8f7e0") if have else Color(0, 0, 0, 0.07))
			_draw_topping_piece(Vector2(ix, iy), t, 0.72)
			if have:
				text_left("✓", Vector2(ix + 13.0 * S, iy - 14.0 * S), 22.0 * S, Color("#2e9e4f"))
		var frac := clampf(float(o["patience"]) / float(o["patience_max"]), 0.0, 1.0)
		var bar := Rect2(rect.position.x + 14.0 * S, rect.end.y - 34.0 * S, card_w - 28.0 * S, 15.0 * S)
		rr(bar, Color(0, 0, 0, 0.15), 7.0 * S)
		var pcol := Color("#2ee66b") if frac > 0.45 else (Color("#ffb703") if frac > 0.22 else Color("#e63946"))
		rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), pcol, 7.0 * S)
	# oven arch behind pizza when baking/baked
	var pc := _pizza_center()
	var pr := 178.0 * S
	if phase != "top":
		var oven := Rect2(pc - Vector2(pr * 1.28, pr * 1.22), Vector2(pr * 2.56, pr * 2.44))
		rr(oven, Color("#6e3b2a"), 60.0 * S, Color("#4a281c"), 4)
		rr(oven.grow(-22.0 * S), Color("#2b140d"), 48.0 * S)
		for i in 7:
			var fx := pc.x + (float(i) - 3.0) * pr * 0.3
			var fh := (34.0 + sin(time * 9.0 + float(i) * 1.7) * 12.0) * S
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 16.0 * S, oven.end.y - 26.0 * S), Vector2(fx + 16.0 * S, oven.end.y - 26.0 * S), Vector2(fx, oven.end.y - 26.0 * S - fh)]), Color("#ff8a3d", 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 8.0 * S, oven.end.y - 26.0 * S), Vector2(fx + 8.0 * S, oven.end.y - 26.0 * S), Vector2(fx, oven.end.y - 26.0 * S - fh * 0.6)]), Color("#ffd60a", 0.95))
	else:
		# wooden board
		draw_circle(pc + Vector2(0, 10.0 * S), pr * 1.1, Color(0, 0, 0, 0.2))
		draw_circle(pc, pr * 1.1, Color("#b57f47"))
		draw_circle(pc, pr * 1.02, Color("#c98a4b"))
	var bake_frac := bake / 77.0
	_draw_pizza(pc, pr, chosen, bake_frac)
	if phase == "baked":
		chip(Rect2(W / 2.0 - 150.0 * S, pc.y - pr - 42.0 * S, 300.0 * S, 52.0 * S), _quality().to_upper() + " BAKE", 27.0)
	# bake meter
	var meter_y := pc.y + pr + 34.0 * S
	if phase != "top":
		var meter := Rect2(W / 2.0 - 260.0 * S, meter_y, 520.0 * S, 34.0 * S)
		rr(meter, Color(0, 0, 0, 0.45), 17.0 * S)
		# zones: doughy grey, light yellow, perfect green, crispy orange, burnt red
		var zones := [[0.0, 50.0, Color("#b9c4cc")], [50.0, 68.0, Color("#ffd60a")], [68.0, 86.0, Color("#2ee66b")], [86.0, 98.0, Color("#ff8a3d")], [98.0, 115.0, Color("#e63946")]]
		for z in zones:
			var zx := meter.position.x + meter.size.x * float(z[0]) / 115.0
			var zw := meter.size.x * (float(z[1]) - float(z[0])) / 115.0
			rr(Rect2(zx + 2.0 * S, meter.position.y + 4.0 * S, zw - 4.0 * S, meter.size.y - 8.0 * S), Color(z[2], 0.55), 12.0 * S)
		var needle_x := meter.position.x + meter.size.x * clampf(bake, 0.0, 115.0) / 115.0
		draw_line(Vector2(needle_x, meter.position.y - 10.0 * S), Vector2(needle_x, meter.end.y + 10.0 * S), Color.WHITE, 6.0 * S)
		draw_circle(Vector2(needle_x, meter.position.y - 14.0 * S), 9.0 * S, Color.WHITE)
		text_center("PERFECT", Vector2(meter.position.x + meter.size.x * 77.0 / 115.0, meter.end.y + 26.0 * S), 23.0 * S, Color("#2ee66b"), 200.0 * S)
	else:
		text_center("Tap toppings to match a ticket", Vector2(W / 2.0, meter_y + 16.0 * S), 28.0 * S, Color.WHITE, W - 80.0 * S)
	# topping buttons 4x2
	var grid_y := meter_y + 68.0 * S
	var bw := (W - 2.0 * margin() - 36.0 * S) / 4.0
	var bh := 84.0 * S
	for t in 8:
		var gx := margin() + float(t % 4) * (bw + 12.0 * S)
		var gy := grid_y + float(t / 4) * (bh + 12.0 * S)
		var locked := t > max_topping
		if locked:
			rr(Rect2(gx, gy, bw, bh), Color(0, 0, 0, 0.35), 18.0 * S)
			text_center("LOCKED", Vector2(gx + bw / 2.0, gy + bh / 2.0), 22.0 * S, Color(1, 1, 1, 0.55), bw)
		else:
			var on := bool(chosen[t])
			var bcol := Color("#fff3d6") if on else Color(0, 0, 0, 0.38)
			add_button("top" + str(t), Rect2(gx, gy, bw, bh), "", bcol, Color.WHITE, 20.0)
			_draw_topping_piece(Vector2(gx + bw / 2.0, gy + 30.0 * S), t, 0.95)
			text_center(str(TOPPINGS[t][1]), Vector2(gx + bw / 2.0, gy + bh - 17.0 * S), 19.0 * S, Color("#431212") if on else Color.WHITE, bw)
			if on:
				text_left("✓", Vector2(gx + bw - 26.0 * S, gy + 20.0 * S), 26.0 * S, Color("#2e9e4f"))
	# actions
	var act_y := grid_y + 2.0 * (bh + 12.0 * S) + 8.0 * S
	var aw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("trash", Rect2(margin(), act_y, aw, 84.0 * S), "TRASH", Color("#6e757f"), Color.WHITE, 30.0)
	if phase == "top":
		add_button("bake", Rect2(margin() + aw + 12.0 * S, act_y, 2.0 * aw + 12.0 * S, 84.0 * S), "BAKE IT!", col("accent"), Color("#431212"), 38.0)
	elif phase == "baking":
		add_button("takeout", Rect2(margin() + aw + 12.0 * S, act_y, 2.0 * aw + 12.0 * S, 84.0 * S), "TAKE OUT!", col("accent2"), Color.WHITE, 38.0)
	else:
		add_button("serve", Rect2(margin() + aw + 12.0 * S, act_y, 2.0 * aw + 12.0 * S, 84.0 * S), "SERVE HOT!", col("accent"), Color("#431212"), 38.0)
