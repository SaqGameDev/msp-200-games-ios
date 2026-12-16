extends "res://scripts/framework.gd"
# Cooking Burger Rush — build each ticket's exact stack before patience runs out.

# name, short label, colour
const INGREDIENTS := [
	["Bottom Bun", "BOT BUN", Color("#e8a558")],
	["Beef Patty", "PATTY", Color("#7a4a2b")],
	["Cheese", "CHEESE", Color("#ffb703")],
	["Lettuce", "LETTUCE", Color("#57cc5e")],
	["Tomato", "TOMATO", Color("#e63946")],
	["Onion", "ONION", Color("#e9d8ff")],
	["Bacon", "BACON", Color("#c75146")],
	["Fried Egg", "EGG", Color("#fff3d6")],
	["Top Bun", "TOP BUN", Color("#f0b269")],
]
const NAMES := ["Mia", "Leo", "Ava", "Sam", "Zoe", "Max", "Ivy", "Ben", "Lily", "Omar", "Nora", "Eli"]
const SKINS := [Color("#f2c79b"), Color("#c98a5e"), Color("#8a5a3b"), Color("#ffe0bd")]
const HAIRS := [Color("#3b2a1e"), Color("#8a5a33"), Color("#e8c97a"), Color("#20242b"), Color("#c75146")]
const SHIRTS := [Color("#4dabf7"), Color("#ff8fab"), Color("#57cc5e"), Color("#ffd60a"), Color("#9b5de5"), Color("#ff8a3d")]

var orders: Array = [] # {stack, patience, patience_max, name, skin, hair, shirt}
var selected: int = 0
var current: Array = []
var served: int = 0
var quota: int = 6
var strikes: int = 0
var streak: int = 0
var max_filling: int = 4 # highest unlocked filling index
var ended: bool = false
var total_score: int = 0
var serve_anim: float = 0.0
var rng_local := RandomNumberGenerator.new()

func config() -> Dictionary:
	return {
		"title": "Cooking Burger Rush",
		"tagline": "Stack every order exactly — the lunch rush is on!",
		"howto": "Tap a customer ticket to choose whose burger you are making, then tap ingredients to stack them in the exact order shown on the ticket, from bottom bun to top bun.\n\nMade a mistake? UNDO removes the top layer, TRASH starts the burger over. Tap SERVE when the stack matches the ticket perfectly.\n\nFast, correct orders earn tips and build your streak. If a customer's patience bar empties they leave — three walk-outs and the rush beats you. Later levels bring taller stacks, new ingredients and shorter patience.",
		"seed": 3808, "sfx_base": 587.3,
		"music_notes": [523.3, 659.3, 784.0, 659.3, 880.0, 784.0],
		"palette": {"bg_top": Color("#7a2e1d"), "bg_bottom": Color("#f2a541"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#5c2115")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#fff1d6"))
	var stack := [0, 1, 2, 3, 4, 8]
	for i in stack.size():
		_draw_layer(Vector2(c.x, c.y + r * 0.62 - float(i) * r * 0.24), r * 1.45, int(stack[i]), r / 95.0)
	draw_circle(c + Vector2(-r * 0.72, -r * 0.72), r * 0.16, col("accent"))
	text_center("!", c + Vector2(-r * 0.72, -r * 0.72), r * 0.3, Color.WHITE, r * 0.4)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	ended = false
	served = 0
	strikes = 0
	streak = 0
	selected = 0
	current.clear()
	quota = 5 + mini(level, 7)
	max_filling = mini(4 + maxi(0, level - 1), 7)
	rng_local.seed = 3808 + level * 104729 + int(time * 10.0)
	orders.clear()
	for i in 3:
		orders.append(_make_order())
	set_hint("Pick a ticket, then stack ingredients in order!")

func _make_order() -> Dictionary:
	var fillings := 2 + mini(level, 5) + rng_local.randi_range(0, 1)
	var stack: Array = [0]
	var last := -1
	for i in fillings:
		var ing := rng_local.randi_range(1, max_filling)
		if ing == last:
			ing = 1 + (ing % max_filling)
		last = ing
		stack.append(ing)
	stack.append(8)
	var patience := clampf(58.0 - float(level - 1) * 3.5, 32.0, 58.0) * rng_local.randf_range(0.9, 1.15)
	return {
		"stack": stack, "patience": patience, "patience_max": patience,
		"name": NAMES[rng_local.randi_range(0, NAMES.size() - 1)],
		"skin": rng_local.randi_range(0, SKINS.size() - 1),
		"hair": rng_local.randi_range(0, HAIRS.size() - 1),
		"shirt": rng_local.randi_range(0, SHIRTS.size() - 1),
	}

func _add_ingredient(ing: int) -> void:
	if ended or ing > max_filling and ing != 8:
		if ing > max_filling and ing != 8:
			play_sfx("hit", 0.8)
			set_hint(str(INGREDIENTS[ing][0]) + " unlocks on a later level!")
		return
	if current.size() >= 10:
		set_hint("That burger is tall enough — SERVE or TRASH it!")
		play_sfx("hit", 0.8)
		return
	current.append(ing)
	play_sfx("pop", 0.9 + float(current.size()) * 0.06)
	burst(Vector2(W / 2.0, _plate_y() - float(current.size()) * 34.0 * S), Color(INGREDIENTS[ing][2]), 8, 140.0)
	# gentle feedback: is the stack still a prefix of the ticket?
	var want: Array = orders[selected]["stack"]
	var ok := current.size() <= want.size()
	if ok:
		for i in current.size():
			if int(current[i]) != int(want[i]):
				ok = false
	if not ok:
		play_sfx("hit", 0.9)
		set_hint("That doesn't match the ticket — UNDO or TRASH")

func _serve() -> void:
	if ended:
		return
	var order: Dictionary = orders[selected]
	var want: Array = order["stack"]
	if current.size() == 0:
		set_hint("Stack some ingredients first!")
		play_sfx("click", 0.8)
		return
	if current != want:
		play_sfx("hit", 0.75)
		add_shake(5.0)
		streak = 0
		order["patience"] = maxf(1.0, float(order["patience"]) - 6.0)
		set_hint(str(order["name"]) + " shakes their head — not my order!")
		return
	var frac := clampf(float(order["patience"]) / float(order["patience_max"]), 0.0, 1.0)
	streak += 1
	var gain := 100 + int(frac * 60.0) + (streak - 1) * 20
	total_score += gain
	score = total_score
	served += 1
	serve_anim = 1.0
	play_sfx("coin", 1.15)
	play_sfx("match", 1.0)
	burst(Vector2(W / 2.0, _plate_y() - 130.0 * S), col("accent2"), 24, 300.0)
	floater(Vector2(W / 2.0, _plate_y() - 210.0 * S), "+" + str(gain) + "  TIP!", col("accent2"))
	current.clear()
	orders[selected] = _make_order()
	set_hint("Served " + str(served) + "/" + str(quota) + (("  Streak x" + str(streak) + "!") if streak >= 2 else ""))
	_check_end()

func _check_end() -> void:
	if ended:
		return
	if served >= quota:
		ended = true
		var bonus := (3 - strikes) * 100
		total_score += bonus
		score = total_score
		finish_game(true, str(served) + " perfect burgers served! Happy-customer bonus +" + str(bonus) + ". The lunch rush is beaten!", "Rush Complete!")
	elif strikes >= 3:
		ended = true
		finish_game(false, "Three customers walked out hungry after " + str(served) + " served. Watch the patience bars and serve the reddest ticket first!", "Kitchen Overwhelmed")

func game_button(id: String) -> bool:
	if id.begins_with("ing"):
		_add_ingredient(int(id.substr(3)))
		return true
	if id.begins_with("cust"):
		var idx := int(id.substr(4))
		if idx >= 0 and idx < orders.size() and idx != selected:
			selected = idx
			play_sfx("click", 1.2)
			set_hint("Making " + str(orders[selected]["name"]) + "'s burger")
		return true
	match id:
		"serve":
			_serve()
			return true
		"undo":
			if current.size() > 0:
				current.pop_back()
				play_sfx("pop", 0.7)
			return true
		"trash":
			if current.size() > 0:
				current.clear()
				streak = 0
				play_sfx("splash", 0.9)
				set_hint("Burger binned — start the stack again")
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_1 and k <= KEY_9:
		_add_ingredient(k - KEY_1)
	elif k == KEY_ENTER or k == KEY_SPACE:
		_serve()
	elif k == KEY_BACKSPACE:
		game_button("undo")
	elif k == KEY_T:
		game_button("trash")
	elif k == KEY_Q:
		game_button("cust0")
	elif k == KEY_W:
		game_button("cust1")
	elif k == KEY_E:
		game_button("cust2")

func game_update(delta: float) -> void:
	if ended:
		return
	serve_anim = maxf(0.0, serve_anim - delta * 2.2)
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
			if i == selected:
				current.clear()
			_check_end()
			if ended:
				return

func setup_demo() -> void:
	total_score = 640
	score = 640
	served = 3
	streak = 3
	for o in orders:
		o["patience"] = float(o["patience_max"]) * 0.8
	# Partially build the selected ticket correctly.
	var want: Array = orders[selected]["stack"]
	current.clear()
	for i in mini(4, want.size() - 1):
		current.append(int(want[i]))

func _plate_y() -> float:
	return H * 0.545

# ---------- drawing ----------
func _draw_layer(c: Vector2, w: float, ing: int, sc: float) -> void:
	var colr: Color = INGREDIENTS[ing][2]
	var h := 30.0 * S * sc
	match ing:
		0: # bottom bun
			rr(Rect2(c - Vector2(w / 2.0, h * 0.5), Vector2(w, h)), colr, 14.0 * S * sc)
			rr(Rect2(c - Vector2(w / 2.0, h * 0.5), Vector2(w, h * 0.4)), Color(1, 1, 1, 0.25), 12.0 * S * sc)
		8: # top bun dome with sesame
			var pts := PackedVector2Array()
			for i in 13:
				var a := PI + PI * float(i) / 12.0
				pts.append(c + Vector2(cos(a) * w / 2.0, sin(a) * h * 1.5 + h * 0.5))
			pts.append(c + Vector2(w / 2.0, h * 0.5))
			pts.append(c + Vector2(-w / 2.0, h * 0.5))
			draw_colored_polygon(pts, colr)
			var sr := RandomNumberGenerator.new()
			sr.seed = 5
			for i in 7:
				var sx := c.x + sr.randf_range(-0.36, 0.36) * w
				var sy := c.y - sr.randf_range(0.1, 0.75) * h
				draw_circle(Vector2(sx, sy), 4.5 * S * sc, Color("#fff3d6"))
		1: # patty
			rr(Rect2(c - Vector2(w * 0.52, h * 0.42), Vector2(w * 1.04, h * 0.84)), colr, 13.0 * S * sc)
			for i in 5:
				draw_circle(c + Vector2((float(i) - 2.0) * w * 0.18, 0), 4.0 * S * sc, Color(0, 0, 0, 0.22))
		2: # cheese with drips
			var pts := PackedVector2Array([c + Vector2(-w * 0.54, -h * 0.3), c + Vector2(w * 0.54, -h * 0.3), c + Vector2(w * 0.54, h * 0.18)])
			for i in 5:
				var fx := 0.54 - float(i) * 0.27
				pts.append(c + Vector2(w * (fx - 0.13), h * (0.62 if i % 2 == 0 else 0.3)))
				pts.append(c + Vector2(w * (fx - 0.27), h * 0.18))
			draw_colored_polygon(pts, colr)
		3: # lettuce frill
			for i in 7:
				var fx := -0.45 + float(i) * 0.15
				draw_circle(c + Vector2(w * fx, sin(float(i) * 2.2) * h * 0.18), h * 0.42, colr)
			rr(Rect2(c - Vector2(w * 0.5, h * 0.22), Vector2(w, h * 0.44)), Color("#3da845"), 10.0 * S * sc)
		4: # tomato slices
			for i in 3:
				var tc := c + Vector2((float(i) - 1.0) * w * 0.3, 0)
				draw_circle(tc, h * 0.52, colr)
				draw_circle(tc, h * 0.36, Color("#ff7b6b"))
				draw_circle(tc, h * 0.13, Color("#ffd9d2"))
		5: # onion rings
			for i in 3:
				var tc := c + Vector2((float(i) - 1.0) * w * 0.3, 0)
				draw_arc(tc, h * 0.46, 0, TAU, 20, colr, 6.0 * S * sc)
				draw_arc(tc, h * 0.26, 0, TAU, 16, Color("#c9a7eb"), 4.0 * S * sc)
		6: # bacon strips
			for s in [-1.0, 1.0]:
				var pts := PackedVector2Array()
				for i in 9:
					var fx := -0.5 + float(i) * 0.125
					pts.append(c + Vector2(w * fx, s * h * 0.24 + sin(float(i) * 1.9) * h * 0.13))
				draw_polyline(pts, colr, 11.0 * S * sc)
				var pts2 := PackedVector2Array()
				for i in 9:
					var fx := -0.5 + float(i) * 0.125
					pts2.append(c + Vector2(w * fx, s * h * 0.24 + sin(float(i) * 1.9) * h * 0.13))
				draw_polyline(pts2, Color("#ffb3a0"), 4.0 * S * sc)
		7: # fried egg
			for o in [Vector2(-0.28, 0.05), Vector2(0.0, -0.08), Vector2(0.28, 0.05), Vector2(0.12, 0.14), Vector2(-0.14, 0.14)]:
				draw_circle(c + Vector2(o.x * w, o.y * h * 2.0), h * 0.5, colr)
			draw_circle(c + Vector2(0, -h * 0.05), h * 0.42, Color("#ffb703"))
			draw_circle(c + Vector2(-h * 0.14, -h * 0.2), h * 0.13, Color(1, 1, 1, 0.7))

func _draw_face(c: Vector2, r: float, o: Dictionary) -> void:
	var frac := clampf(float(o["patience"]) / float(o["patience_max"]), 0.0, 1.0)
	# shirt + head + hair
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
	# diner backdrop: awning stripes, menu board, counter
	for i in 8:
		var x := W * float(i) / 8.0
		draw_rect(Rect2(x, 0, W / 8.0 + 2.0, 118.0 * S), Color("#e63946", 0.5) if i % 2 == 0 else Color(1, 1, 1, 0.35))
		draw_circle(Vector2(x + W / 16.0, 118.0 * S), W / 16.0, Color("#e63946", 0.5) if i % 2 == 0 else Color(1, 1, 1, 0.35))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 318.0 * S, top_y() + 72.0 * S, 318.0 * S, 50.0 * S), "SERVED " + str(served) + "/" + str(quota) + "   LEFT " + str(strikes) + "/3", 24.0)
	if streak >= 2:
		chip(Rect2(margin(), top_y() + 72.0 * S, 210.0 * S, 50.0 * S), "STREAK x" + str(streak), 25.0)
	# customer tickets
	var card_y := top_y() + 140.0 * S
	var card_w := (W - 2.0 * margin() - 28.0 * S) / 3.0
	var card_h := 248.0 * S
	for i in orders.size():
		var o: Dictionary = orders[i]
		var rect := Rect2(margin() + float(i) * (card_w + 14.0 * S), card_y, card_w, card_h)
		var is_sel := i == selected
		rr(rect, Color("#fff8ec") if is_sel else Color("#f3e3cb"), 20.0 * S, col("accent") if is_sel else Color(0, 0, 0, 0.18), 4 if is_sel else 2)
		_draw_face(rect.position + Vector2(52.0 * S, 58.0 * S), 34.0 * S, o)
		text_left(str(o["name"]), rect.position + Vector2(96.0 * S, 44.0 * S), 27.0 * S, Color("#5c2115"))
		var stack: Array = o["stack"]
		text_left(str(stack.size()) + " layers", rect.position + Vector2(96.0 * S, 78.0 * S), 22.0 * S, Color("#8a6a4a"))
		# mini stack, bottom layer lowest
		var base_y := rect.position.y + 148.0 * S
		var lh := minf(15.0 * S, 58.0 * S / float(maxi(stack.size(), 1)))
		for li in stack.size():
			var ing := int(stack[li])
			var ly := base_y - float(li) * lh
			var lw := card_w * 0.62
			var lcol: Color = INGREDIENTS[ing][2]
			if ing == 8:
				var dome := PackedVector2Array()
				for di in 9:
					var da := PI + PI * float(di) / 8.0
					dome.append(Vector2(rect.get_center().x + cos(da) * lw / 2.0, ly + sin(da) * lh * 1.6))
				dome.append(Vector2(rect.get_center().x + lw / 2.0, ly))
				dome.append(Vector2(rect.get_center().x - lw / 2.0, ly))
				draw_colored_polygon(dome, lcol)
			else:
				rr(Rect2(rect.get_center().x - lw / 2.0, ly - lh * 0.5, lw, lh * 0.92), lcol, lh * 0.45)
			# tick when this layer already matches the current build
			if is_sel and li < current.size() and int(current[li]) == ing:
				text_left("✓", Vector2(rect.get_center().x + lw / 2.0 + 6.0 * S, ly), 22.0 * S, Color("#2e9e4f"))
		# patience bar
		var frac := clampf(float(o["patience"]) / float(o["patience_max"]), 0.0, 1.0)
		var bar := Rect2(rect.position.x + 14.0 * S, rect.end.y - 40.0 * S, card_w - 28.0 * S, 15.0 * S)
		rr(bar, Color(0, 0, 0, 0.15), 7.0 * S)
		var pcol := Color("#2ee66b") if frac > 0.45 else (Color("#ffb703") if frac > 0.22 else Color("#e63946"))
		rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), pcol, 7.0 * S)
		add_button("cust" + str(i), Rect2(rect.position.x + 14.0 * S, rect.end.y - 88.0 * S, card_w - 28.0 * S, 42.0 * S), "MAKING" if is_sel else "MAKE", col("accent") if is_sel else Color("#8a6a4a"), Color.WHITE, 23.0)
	# counter + plate + current burger
	var counter_y := _plate_y() + 34.0 * S
	draw_rect(Rect2(0, counter_y, W, H - counter_y), Color("#8a4a2b", 0.92))
	draw_rect(Rect2(0, counter_y, W, 14.0 * S), Color("#c98a4b"))
	text_center("YOUR BURGER for " + str(orders[selected]["name"]).to_upper(), Vector2(W / 2.0, card_y + card_h + 34.0 * S), 28.0 * S, Color.WHITE, W - 80.0 * S)
	var plate_c := Vector2(W / 2.0, _plate_y() + 16.0 * S)
	rr(Rect2(plate_c + Vector2(-132, 2) * S, Vector2(264, 34) * S), Color(0, 0, 0, 0.18), 17.0 * S)
	rr(Rect2(plate_c + Vector2(-132, -6) * S, Vector2(264, 34) * S), Color("#ffffff"), 17.0 * S)
	rr(Rect2(plate_c + Vector2(-104, 0) * S, Vector2(208, 20) * S), Color("#e8eef4"), 10.0 * S)
	if current.size() == 0:
		text_center("Tap BOT BUN to start!", Vector2(W / 2.0, _plate_y() - 56.0 * S), 29.0 * S, Color(1, 1, 1, 0.85), W - 100.0 * S)
	var bounce := serve_anim * 10.0 * S
	var spacing := minf(36.0 * S, 235.0 * S / float(maxi(current.size(), 1)))
	for li in current.size():
		var ly := _plate_y() - 16.0 * S - float(li) * spacing - bounce
		_draw_layer(Vector2(W / 2.0, ly), 216.0 * S, int(current[li]), 1.0)
	# ingredient grid
	var grid_y := counter_y + 30.0 * S
	var bw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	var bh := 76.0 * S
	for ing in 9:
		var gx := margin() + float(ing % 3) * (bw + 12.0 * S)
		var gy := grid_y + float(ing / 3) * (bh + 12.0 * S)
		var locked := ing > max_filling and ing != 8
		if locked:
			rr(Rect2(gx, gy, bw, bh), Color(0, 0, 0, 0.35), 18.0 * S)
			text_center("LOCKED", Vector2(gx + bw / 2.0, gy + bh / 2.0), 25.0 * S, Color(1, 1, 1, 0.55), bw)
		else:
			var bcol: Color = INGREDIENTS[ing][2]
			var tcol := Color("#3b2415") if ing in [2, 3, 5, 7, 0, 8] else Color.WHITE
			add_button("ing" + str(ing), Rect2(gx, gy, bw, bh), "", bcol, tcol, 27.0)
			_draw_layer(Vector2(gx + 40.0 * S, gy + bh / 2.0), 58.0 * S, ing, 0.7)
			text_center(str(INGREDIENTS[ing][1]), Vector2(gx + bw / 2.0 + 34.0 * S, gy + bh / 2.0), 26.0 * S, tcol, bw - 70.0 * S)
	# actions
	var act_y := grid_y + 3.0 * (bh + 12.0 * S) + 6.0 * S
	var aw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("undo", Rect2(margin(), act_y, aw, 84.0 * S), "UNDO", Color(0, 0, 0, 0.45), Color.WHITE, 30.0)
	add_button("trash", Rect2(margin() + aw + 12.0 * S, act_y, aw, 84.0 * S), "TRASH", Color("#6e757f"), Color.WHITE, 30.0)
	add_button("serve", Rect2(margin() + 2.0 * (aw + 12.0 * S), act_y, aw, 84.0 * S), "SERVE!", col("accent"), Color.WHITE, 34.0)
