extends "res://scripts/framework.gd"
# Fraction Pizza Math — slice the pizza and top exactly the fraction ordered.
# Equivalent fractions count: 2/4 is a perfect 1/2!

var slices: int = 4
var topped_pep: Array = []
var topped_mush: Array = []
var mode: String = "pep"
var order_num: int = 1
var order_den: int = 2
var order2_num: int = 0
var order2_den: int = 1
var two_toppings: bool = false
var customer: String = "Mia"
var customer_col: Color = Color("#ff8fab")
var patience: float = 45.0
var patience_total: float = 45.0
var served: int = 0
var orders_total: int = 6
var lives: int = 3
var streak: int = 0
var total_score: int = 0
var finished: bool = false
var feedback: String = ""
var feedback_timer: float = 0.0
var feedback_good: bool = true

const NAMES := ["Mia", "Leo", "Ava", "Sam", "Ivy", "Max", "Zoe", "Ben", "Lily", "Omar"]
const FACE_COLS := [Color("#ff8fab"), Color("#ffd166"), Color("#8ecae6"), Color("#95d5b2"), Color("#cdb4db"), Color("#ffb703")]

func config() -> Dictionary:
	return {
		"title": "Fraction Pizza Math",
		"tagline": "Slice it, top it, serve the exact fraction!",
		"howto": "Each customer orders a fraction of pepperoni, like 3/8. First tap how many equal SLICES to cut the pizza into, then tap slices to add pepperoni until the topped part matches the order.\n\nEquivalent fractions are accepted — topping 2 of 4 slices is a perfect 1/2, and earns a bonus! Press SERVE when it looks right.\n\nWatch the patience bar: if it empties, the customer leaves and you lose a heart. Later levels bring bigger denominators and two-topping orders with mushrooms.",
		"seed": 13353, "sfx_base": 659.25,
		"music_notes": [659.25, 783.99, 880.0, 1046.5, 880.0, 783.99],
		"palette": {"bg_top": Color("#7f1d1d"), "bg_bottom": Color("#b45309"), "accent": Color("#f59e0b"), "accent2": Color("#ef4444"), "panel": Color("#5b21b6")},
		"over_demo": "Too many customers left hungry — slice smarter next shift!",
	}

func pizza_center() -> Vector2:
	return Vector2(W / 2.0, top_y() + 462.0 * S)

func pizza_r() -> float:
	return 208.0 * S

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_pizza(c, r * 0.92, 8, [true, true, true, false, false, false, false, false], [false, false, false, false, false, false, false, false])
	rr(Rect2(c.x - r * 0.52, c.y + r * 0.72, r * 1.04, r * 0.44), Color("#5b21b6"), r * 0.16, Color.WHITE, 3)
	text_center("3/8", Vector2(c.x, c.y + r * 0.94), r * 0.36, Color.WHITE, r * 1.0)

func _denominators() -> Array:
	if level == 1:
		return [2, 3, 4]
	if level == 2:
		return [2, 3, 4, 6, 8]
	return [2, 3, 4, 6, 8, 12]

func _slice_options() -> Array:
	return [2, 3, 4, 6, 8, 12]

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	served = 0
	lives = 3
	streak = 0
	finished = false
	orders_total = mini(5 + level, 10)
	_new_customer()
	set_hint("Cut slices, tap to top, then SERVE!")

func setup_demo() -> void:
	total_score = 740
	score = 740
	served = 3
	orders_total = 7
	lives = 3
	streak = 2
	customer = "Mia"
	customer_col = FACE_COLS[0]
	order_num = 3
	order_den = 8
	two_toppings = false
	order2_num = 0
	slices = 8
	topped_pep = [true, true, true, false, false, false, false, false]
	topped_mush = [false, false, false, false, false, false, false, false]
	mode = "pep"
	patience_total = 40.0
	patience = 27.0
	feedback = ""
	feedback_timer = 0.0

func _reset_toppings() -> void:
	topped_pep.clear()
	topped_mush.clear()
	for i in slices:
		topped_pep.append(false)
		topped_mush.append(false)

func _new_customer() -> void:
	customer = NAMES[rng.randi_range(0, NAMES.size() - 1)]
	customer_col = FACE_COLS[rng.randi_range(0, FACE_COLS.size() - 1)]
	var dens := _denominators()
	order_den = int(dens[rng.randi_range(0, dens.size() - 1)])
	order_num = rng.randi_range(1, order_den - 1)
	two_toppings = level >= 3 and rng.randf() < 0.45
	if two_toppings:
		order2_den = int(dens[rng.randi_range(0, dens.size() - 1)])
		order2_num = rng.randi_range(1, order2_den - 1)
	else:
		order2_num = 0
		order2_den = 1
	slices = 4
	mode = "pep"
	_reset_toppings()
	patience_total = maxf(26.0, 52.0 - float(level) * 5.0)
	patience = patience_total
	feedback = ""
	feedback_timer = 0.0

func _count(arr: Array) -> int:
	var n := 0
	for v in arr:
		if bool(v):
			n += 1
	return n

func _matches(count: int, num: int, den: int) -> bool:
	return count * den == num * slices

func _serve() -> void:
	if finished:
		return
	var pep_ok := _matches(_count(topped_pep), order_num, order_den)
	var mush_ok := (not two_toppings) or _matches(_count(topped_mush), order2_num, order2_den)
	if pep_ok and mush_ok:
		served += 1
		streak += 1
		var equiv := slices != order_den or (two_toppings and slices != order2_den)
		var gain := 120 + int(patience / patience_total * 120.0) + (streak - 1) * 25 + (75 if equiv else 0)
		add_score(gain)
		total_score = score
		play_sfx("coin", 1.1)
		burst(pizza_center(), col("accent"), 24, 320.0)
		floater(pizza_center() + Vector2(0, -pizza_r() - 30.0 * S), "+" + str(gain), col("accent"))
		feedback = "Perfect equivalent fraction! Bonus!" if equiv else "Perfect fraction, " + customer + "!"
		feedback_good = true
		feedback_timer = 1.6
		if served + (3 - lives) >= orders_total:
			_finish_shift()
		else:
			_next_after_feedback()
	else:
		streak = 0
		patience = maxf(1.0, patience - patience_total * 0.22)
		add_shake(7.0)
		play_sfx("hit", 0.8)
		if two_toppings:
			feedback = "You made " + str(_count(topped_pep)) + "/" + str(slices) + " & " + str(_count(topped_mush)) + "/" + str(slices) + " — order " + str(order_num) + "/" + str(order_den) + " & " + str(order2_num) + "/" + str(order2_den) + "!"
		else:
			feedback = "You made " + str(_count(topped_pep)) + "/" + str(slices) + " — order is " + str(order_num) + "/" + str(order_den) + ". Try again!"
		feedback_good = false
		feedback_timer = 2.2

var pending_next: float = 0.0

func _next_after_feedback() -> void:
	pending_next = 1.1

func _finish_shift() -> void:
	if finished:
		return
	finished = true
	if lives > 0 and served >= orders_total - 2:
		var bonus := lives * 150
		add_score(bonus)
		total_score = score
		finish_game(true, "You served " + str(served) + " happy customers with " + str(lives) + " hearts to spare (+" + str(bonus) + " bonus). Fraction chef supreme!", "Shift Complete!")
	else:
		finish_game(false, "Only " + str(served) + " customers got their pizza. Remember: equivalent fractions count, so 2/4 makes a perfect 1/2!", "Shift Over")

func _order_text() -> String:
	var t := str(order_num) + "/" + str(order_den) + " pepperoni"
	if two_toppings:
		t = str(order_num) + "/" + str(order_den) + " pep + " + str(order2_num) + "/" + str(order2_den) + " mush"
	return t

func game_update(delta: float) -> void:
	if feedback_timer > 0.0:
		feedback_timer -= delta
	if finished:
		return
	if pending_next > 0.0:
		pending_next -= delta
		if pending_next <= 0.0:
			_new_customer()
		return
	patience -= delta
	if patience <= 0.0:
		lives -= 1
		streak = 0
		add_shake(9.0)
		play_sfx("lose", 1.2)
		feedback = customer + " left hungry! " + str(lives) + " hearts left."
		feedback_good = false
		feedback_timer = 2.0
		if lives <= 0:
			finished = true
			finish_game(false, "Three customers left hungry after " + str(served) + " perfect pizzas. Top faster and watch that patience bar!", "Shift Over")
		elif served + (3 - lives) >= orders_total:
			_finish_shift()
		else:
			pending_next = 1.2
			patience = patience_total

func game_button(id: String) -> bool:
	if finished or pending_next > 0.0:
		return id.begins_with("slice") or id in ["serve", "clear", "mode_pep", "mode_mush"]
	if id.begins_with("slice"):
		var n := int(id.substr(5))
		if n != slices:
			slices = n
			_reset_toppings()
			play_sfx("click", 1.3)
		return true
	match id:
		"serve":
			_serve()
			return true
		"clear":
			_reset_toppings()
			play_sfx("pop", 0.8)
			return true
		"mode_pep":
			mode = "pep"
			play_sfx("click")
			return true
		"mode_mush":
			if two_toppings:
				mode = "mush"
				play_sfx("click")
			else:
				set_hint("Mushroom orders arrive at level 3!")
			return true
	return false

func game_press(pos: Vector2) -> void:
	if finished or pending_next > 0.0:
		return
	var c := pizza_center()
	var d := pos - c
	if d.length() > pizza_r() or d.length() < 26.0 * S:
		return
	var ang := atan2(d.y, d.x) + PI / 2.0
	while ang < 0.0:
		ang += TAU
	var idx := int(ang / TAU * float(slices)) % slices
	if mode == "pep":
		topped_pep[idx] = not bool(topped_pep[idx])
	else:
		topped_mush[idx] = not bool(topped_mush[idx])
	play_sfx("pop", 1.25)
	burst(c + d.normalized() * pizza_r() * 0.62, col("accent2") if mode == "pep" else Color("#e7cba9"), 6, 150.0)

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and (keycode == KEY_SPACE or keycode == KEY_ENTER):
		_serve()

func _wedge(c: Vector2, r: float, a0: float, a1: float, color: Color) -> void:
	var pts := PackedVector2Array([c])
	var steps := 14
	for i in steps + 1:
		var a := lerpf(a0, a1, float(i) / float(steps))
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, color)

func _draw_pizza(c: Vector2, r: float, n_slices: int, pep: Array, mush: Array) -> void:
	# board + crust + cheese
	draw_circle(c + Vector2(0, r * 0.05), r * 1.1, Color("#8a5a2b"))
	draw_circle(c, r * 1.08, Color("#a9713a"))
	draw_circle(c, r, Color("#e8a94e"))
	draw_circle(c, r * 0.88, Color("#f7c948"))
	var step := TAU / float(maxi(n_slices, 1))
	for i in n_slices:
		var a0 := -PI / 2.0 + float(i) * step
		var a1 := a0 + step
		var mid := (a0 + a1) / 2.0
		if i < pep.size() and bool(pep[i]):
			_wedge(c, r * 0.88, a0, a1, Color("#f29f3c"))
		if i < mush.size() and bool(mush[i]):
			_wedge(c, r * 0.7, a0 + step * 0.14, a1 - step * 0.14, Color("#e7cba9", 0.55))
		# cheese bubbles
		var bp := c + Vector2(cos(mid + 0.3), sin(mid + 0.3)) * r * 0.55
		draw_circle(bp, r * 0.07, Color("#fbd97a", 0.8))
		if i < pep.size() and bool(pep[i]):
			for k in 3:
				var rr2 := r * (0.34 + float(k) * 0.24)
				var aa := mid + (float(k) - 1.0) * step * 0.2
				var pp := c + Vector2(cos(aa), sin(aa)) * rr2
				draw_circle(pp, r * 0.115, Color("#b91c1c"))
				draw_circle(pp, r * 0.09, Color("#dc2626"))
				draw_circle(pp + Vector2(-r * 0.03, -r * 0.03), r * 0.028, Color(1, 1, 1, 0.55))
		if i < mush.size() and bool(mush[i]):
			for k in 2:
				var rr3 := r * (0.42 + float(k) * 0.3)
				var aa2 := mid + (float(k) - 0.5) * step * 0.34
				var mp := c + Vector2(cos(aa2), sin(aa2)) * rr3
				draw_arc(mp, r * 0.1, PI, TAU, 12, Color("#a9805a"), r * 0.075)
				draw_rect(Rect2(mp.x - r * 0.032, mp.y, r * 0.064, r * 0.09), Color("#e7cba9"))
	# slice cut lines
	for i in n_slices:
		var a := -PI / 2.0 + float(i) * step
		draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.97, Color("#b45309", 0.75), maxf(2.5, r * 0.018))
	draw_circle(c, r * 0.045, Color("#b45309"))

func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
	draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# order card
	var oy := top_y() + 72.0 * S
	var card := Rect2(margin(), oy, W - 2.0 * margin(), 138.0 * S)
	rr(card, Color(col("panel"), 0.97), 24.0 * S, col("accent"), 3)
	# customer face
	var fc := Vector2(margin() + 66.0 * S, oy + 62.0 * S)
	draw_circle(fc, 44.0 * S, customer_col)
	draw_circle(fc + Vector2(-15, -8) * S, 6.0 * S, Color("#3b2f2f"))
	draw_circle(fc + Vector2(15, -8) * S, 6.0 * S, Color("#3b2f2f"))
	if patience / patience_total > 0.35:
		draw_arc(fc + Vector2(0, 6.0 * S), 18.0 * S, 0.3, PI - 0.3, 14, Color("#3b2f2f"), 4.0 * S)
	else:
		draw_arc(fc + Vector2(0, 26.0 * S), 16.0 * S, PI + 0.4, TAU - 0.4, 14, Color("#3b2f2f"), 4.0 * S)
	draw_arc(fc + Vector2(0, -16.0 * S), 40.0 * S, PI + 0.5, TAU - 0.5, 16, Color("#5a3a1a"), 13.0 * S)
	text_center(customer + " wants:", Vector2(margin() + 250.0 * S, oy + 36.0 * S), 28.0 * S, Color(1, 1, 1, 0.85), 320.0 * S)
	text_center(_order_text(), Vector2(margin() + 250.0 * S, oy + 82.0 * S), 40.0 * S if not two_toppings else 33.0 * S, Color.WHITE, 370.0 * S)
	# mini fraction pizza for the pepperoni order
	var mc := Vector2(W - margin() - 62.0 * S, oy + 62.0 * S)
	draw_circle(mc, 46.0 * S, Color("#e8a94e"))
	draw_circle(mc, 39.0 * S, Color("#f7c948"))
	_wedge(mc, 39.0 * S, -PI / 2.0, -PI / 2.0 + TAU * float(order_num) / float(order_den), Color("#dc2626"))
	for i in order_den:
		var a := -PI / 2.0 + TAU * float(i) / float(order_den)
		draw_line(mc, mc + Vector2(cos(a), sin(a)) * 44.0 * S, Color("#b45309"), 2.5 * S)
	# patience bar
	var frac := clampf(patience / patience_total, 0.0, 1.0)
	var pbar := Rect2(margin() + 18.0 * S, oy + 112.0 * S, W - 2.0 * margin() - 36.0 * S, 16.0 * S)
	rr(pbar, Color(0, 0, 0, 0.4), 8.0 * S)
	rr(Rect2(pbar.position, Vector2(pbar.size.x * frac, pbar.size.y)), Color("#2ee66b") if frac > 0.4 else (col("accent") if frac > 0.2 else Color("#ff4757")), 8.0 * S)
	# hearts + served progress
	var hy := oy + 162.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 30.0 * S + float(i) * 50.0 * S, hy), 21.0 * S, Color("#ff4757") if i < lives else Color(1, 1, 1, 0.2))
	chip(Rect2(W - margin() - 280.0 * S, hy - 25.0 * S, 280.0 * S, 50.0 * S), "SERVED " + str(served) + " / " + str(orders_total), 26.0)
	if streak >= 2:
		chip(Rect2(W / 2.0 - 110.0 * S, hy - 25.0 * S, 220.0 * S, 50.0 * S), "STREAK x" + str(streak), 26.0)
	# pizza
	_draw_pizza(pizza_center(), pizza_r(), slices, topped_pep, topped_mush)
	# current fraction readout
	var ry := pizza_center().y + pizza_r() + 44.0 * S
	var mine := "Your pizza: " + str(_count(topped_pep)) + "/" + str(slices) + " pepperoni"
	if two_toppings:
		mine += "  •  " + str(_count(topped_mush)) + "/" + str(slices) + " mushroom"
	chip(Rect2(W / 2.0 - 290.0 * S, ry - 26.0 * S, 580.0 * S, 52.0 * S), mine, 27.0)
	# slice count buttons
	var sy := ry + 42.0 * S
	text_left("SLICES:", Vector2(margin(), sy + 30.0 * S), 26.0 * S, Color.WHITE)
	var opts := _slice_options()
	var bw := 82.0 * S
	var gap := 10.0 * S
	var sx := margin() + 118.0 * S
	for i in opts.size():
		var n := int(opts[i])
		var c: Color = col("accent") if n == slices else Color(1, 1, 1, 0.2)
		add_button("slice" + str(n), Rect2(sx + float(i) * (bw + gap), sy, bw, 60.0 * S), str(n), c, Color.WHITE, 32.0)
	# topping mode + clear
	var my2 := sy + 76.0 * S
	var bw2 := (W - 2.0 * margin() - 2.0 * gap) / 3.0
	add_button("mode_pep", Rect2(margin(), my2, bw2, 64.0 * S), "PEPPERONI", Color("#dc2626") if mode == "pep" else Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("mode_mush", Rect2(margin() + bw2 + gap, my2, bw2, 64.0 * S), "MUSHROOM", Color("#a9805a") if mode == "mush" else Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("clear", Rect2(margin() + 2.0 * (bw2 + gap), my2, bw2, 64.0 * S), "CLEAR", Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	# serve
	var vy := my2 + 80.0 * S
	add_button("serve", Rect2(margin(), vy, W - 2.0 * margin(), 88.0 * S), "SERVE PIZZA!", Color("#27ae60"), Color.WHITE, 40.0)
	if feedback_timer > 0.0 and feedback != "":
		var fa := clampf(feedback_timer / 0.5, 0.0, 1.0)
		rr(Rect2(margin(), vy + 100.0 * S, W - 2.0 * margin(), 58.0 * S), Color(0, 0, 0, 0.6 * fa), 16.0 * S)
		text_center(feedback, Vector2(W / 2.0, vy + 129.0 * S), 26.0 * S, Color(Color("#2ee66b") if feedback_good else Color("#ffb3b3"), fa), W - 2.0 * margin() - 24.0 * S)
