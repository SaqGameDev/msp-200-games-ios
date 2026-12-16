extends "res://scripts/framework.gd"
# Ice Cream Scoop Shop — pick the flavour, time the drop, keep the cone balanced.

# name, initial, colour, dark shade
const FLAVORS := [
	["Strawberry", "S", Color("#ff8fab"), Color("#e55d84")],
	["Vanilla", "V", Color("#fff3d6"), Color("#e8d5a8")],
	["Chocolate", "C", Color("#8a5a33"), Color("#6e4525")],
	["Mint", "M", Color("#7fe0b2"), Color("#45b87e")],
	["Blueberry", "B", Color("#7a8ff7"), Color("#5568d8")],
	["Mango", "G", Color("#ffb703"), Color("#e08f00")],
]
const NAMES := ["Mia", "Leo", "Ava", "Sam", "Zoe", "Max", "Ivy", "Ben", "Lily", "Omar", "Nora", "Eli"]
const SKINS := [Color("#f2c79b"), Color("#c98a5e"), Color("#8a5a3b"), Color("#ffe0bd")]
const HAIRS := [Color("#3b2a1e"), Color("#8a5a33"), Color("#e8c97a"), Color("#20242b"), Color("#c75146")]
const SHIRTS := [Color("#4dabf7"), Color("#ff8fab"), Color("#57cc5e"), Color("#ffd60a"), Color("#9b5de5"), Color("#ff8a3d")]

var order: Array = [] # flavours bottom -> top
var next_order: Array = []
var customer: Dictionary = {}
var stack: Array = [] # flavours landed
var offsets: Array = [] # landing offset per scoop
var lean: float = 0.0
var selected_flavor: int = 0
var max_flavor: int = 3
var trolley_x: float = 0.5 # fraction of W
var trolley_dir: float = 1.0
var falling: bool = false
var fall_pos := Vector2.ZERO
var fall_vel: float = 0.0
var fall_flavor: int = 0
var splats: Array = [] # {p, flavor, t}
var served: int = 0
var quota: int = 5
var strikes: int = 0
var streak: int = 0
var wobble: float = 0.0
var msg_timer: float = 0.0
var msg_text: String = ""
var ended: bool = false
var total_score: int = 0
var rng_local := RandomNumberGenerator.new()

func config() -> Dictionary:
	return {
		"title": "Ice Cream Scoop Shop",
		"tagline": "Stack the scoops, mind the wobble!",
		"howto": "Each customer wants an exact tower of flavours, shown bottom-to-top on their ticket. Tap a flavour to load the scoop trolley, then tap DROP (or tap the screen) when the moving trolley is over the cone.\n\nOff-centre drops make the tower lean — lean too far and it topples! A scoop that misses splats on the counter and costs patience. UNDO lifts the top scoop off, TRASH starts the cone again.\n\nComplete the exact tower to serve it: centred, balanced towers earn the biggest tips. Three walk-outs ends the day. Later levels bring taller towers, new flavours and a faster trolley.",
		"seed": 4010, "sfx_base": 783.99,
		"music_notes": [659.3, 784.0, 880.0, 784.0, 1046.5, 880.0],
		"palette": {"bg_top": Color("#ffd6e8"), "bg_bottom": Color("#8fd8f2"), "accent": Color("#ff5d8f"), "accent2": Color("#ffd60a"), "panel": Color("#6b2d5b")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#fff0f6"))
	_draw_cone(Vector2(c.x, c.y + r * 0.28), r * 0.52)
	_draw_scoop(Vector2(c.x, c.y + r * 0.18), r * 0.42, 2)
	_draw_scoop(Vector2(c.x - r * 0.08, c.y - r * 0.34), r * 0.40, 0)
	_draw_scoop(Vector2(c.x + r * 0.06, c.y - r * 0.82), r * 0.36, 3)
	draw_circle(c + Vector2(r * 0.06, c.y - r * 1.14), r * 0.13, Color("#e63946"))
	draw_line(c + Vector2(r * 0.06, c.y - r * 1.24), c + Vector2(r * 0.2, c.y - r * 1.38), Color("#6e4525"), r * 0.04)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	ended = false
	served = 0
	strikes = 0
	streak = 0
	quota = 4 + mini(level, 6)
	max_flavor = mini(3 + maxi(0, level - 1), 5)
	rng_local.seed = 4010 + level * 99991 + int(time * 10.0)
	order = _make_order()
	next_order = _make_order()
	customer = _make_customer()
	_reset_cone()
	selected_flavor = 0
	trolley_x = 0.5
	trolley_dir = 1.0
	falling = false
	splats.clear()
	set_hint("Tap a flavour, then DROP over the cone!")

func _make_order() -> Array:
	var count := mini(3 + int((level - 1) / 2) + rng_local.randi_range(0, 1), 6)
	var out: Array = []
	var last := -1
	for i in count:
		var f := rng_local.randi_range(0, max_flavor)
		if f == last:
			f = (f + 1) % (max_flavor + 1)
		last = f
		out.append(f)
	return out

func _make_customer() -> Dictionary:
	var patience := clampf(62.0 - float(level - 1) * 4.0, 36.0, 62.0)
	return {
		"name": NAMES[rng_local.randi_range(0, NAMES.size() - 1)],
		"skin": rng_local.randi_range(0, SKINS.size() - 1),
		"hair": rng_local.randi_range(0, HAIRS.size() - 1),
		"shirt": rng_local.randi_range(0, SHIRTS.size() - 1),
		"patience": patience, "patience_max": patience,
	}

func _reset_cone() -> void:
	stack.clear()
	offsets.clear()
	lean = 0.0
	wobble = 0.0

func _cone_x() -> float:
	return W / 2.0

func _rim_y() -> float:
	return H * 0.575

func _scoop_r() -> float:
	return (56.0 if order.size() <= 4 else 48.0) * S

func _stack_top_y() -> float:
	# centre y where the next scoop should land
	return _rim_y() - 38.0 * S - float(stack.size()) * _scoop_r() * 1.32

func _top_x() -> float:
	return _cone_x() + lean * S

func _drop() -> void:
	if ended or falling or msg_timer > 0.0:
		return
	falling = true
	fall_flavor = selected_flavor
	fall_pos = Vector2(trolley_x * W, _trolley_y() + 62.0 * S)
	fall_vel = 60.0 * S
	play_sfx("pop", 0.85)

func _trolley_y() -> float:
	return H * 0.235

func _land_scoop() -> void:
	falling = false
	var dx := (fall_pos.x - _top_x()) / S
	if absf(dx) > 104.0:
		# splat on the counter
		splats.append({"p": Vector2(fall_pos.x, H * 0.705), "flavor": fall_flavor, "t": 0.0})
		play_sfx("splash", 1.1)
		add_shake(4.0)
		streak = 0
		customer["patience"] = maxf(1.0, float(customer["patience"]) - 7.0)
		set_hint("Splat! Drop when the trolley is over the cone")
		return
	stack.append(fall_flavor)
	offsets.append(dx)
	lean = clampf(lean + dx * 0.42, -130.0, 130.0)
	wobble = 1.0
	play_sfx("bounce", 1.1)
	burst(Vector2(_top_x(), _stack_top_y() + _scoop_r()), Color(FLAVORS[fall_flavor][2]), 10, 150.0)
	var idx := stack.size() - 1
	if idx < order.size() and int(stack[idx]) != int(order[idx]):
		play_sfx("hit", 0.9)
		set_hint("Wrong flavour there — UNDO lifts it off")
	elif absf(dx) < 16.0:
		var gain := 15
		total_score += gain
		score = total_score
		floater(Vector2(_top_x(), _stack_top_y() - 30.0 * S), "CENTRED +" + str(gain), col("accent"))
		play_sfx("match", 1.3)
	if absf(lean) > 96.0:
		play_sfx("explode", 1.5)
		add_shake(8.0)
		streak = 0
		customer["patience"] = maxf(1.0, float(customer["patience"]) - 9.0)
		_show_message("The tower toppled!")
		_reset_cone()
		return
	if stack.size() >= order.size():
		_evaluate_cone()

func _evaluate_cone() -> void:
	if stack == order:
		var frac := clampf(float(customer["patience"]) / float(customer["patience_max"]), 0.0, 1.0)
		var balance_bonus := int(clampf(1.0 - absf(lean) / 96.0, 0.0, 1.0) * 60.0)
		streak += 1
		var gain := 100 + int(frac * 50.0) + balance_bonus + (streak - 1) * 20
		total_score += gain
		score = total_score
		served += 1
		play_sfx("coin", 1.2)
		burst(Vector2(_cone_x(), _rim_y() - 160.0 * S), col("accent"), 24, 300.0)
		burst(Vector2(_cone_x(), _rim_y() - 220.0 * S), col("accent2"), 16, 240.0)
		floater(Vector2(_cone_x(), _rim_y() - 280.0 * S), "+" + str(gain), col("accent"))
		_show_message(str(customer["name"]) + " loves it! " + str(served) + "/" + str(quota))
		order = next_order
		next_order = _make_order()
		customer = _make_customer()
		_reset_cone()
		_check_end()
	else:
		play_sfx("hit", 0.75)
		add_shake(5.0)
		streak = 0
		customer["patience"] = maxf(1.0, float(customer["patience"]) - 8.0)
		_show_message("Not my tower! Start again...")
		_reset_cone()

func _show_message(t: String) -> void:
	msg_text = t
	msg_timer = 1.5

func _check_end() -> void:
	if ended:
		return
	if served >= quota:
		ended = true
		var bonus := (3 - strikes) * 100
		total_score += bonus
		score = total_score
		finish_game(true, str(served) + " perfect towers served! Happy-customer bonus +" + str(bonus) + ". Sweet work, scoop master!", "Shop Day Complete!")
	elif strikes >= 3:
		ended = true
		finish_game(false, "Three customers left without ice cream after " + str(served) + " served. Drop near the centre to keep towers balanced!", "Melted Down")

func game_button(id: String) -> bool:
	if id.begins_with("flav"):
		var f := int(id.substr(4))
		if f > max_flavor:
			play_sfx("hit", 0.8)
			set_hint(str(FLAVORS[f][0]) + " unlocks on a later level!")
		else:
			selected_flavor = f
			play_sfx("click", 1.25)
		return true
	match id:
		"drop":
			_drop()
			return true
		"undo":
			if stack.size() > 0 and not falling:
				stack.pop_back()
				var off := float(offsets.pop_back())
				lean = clampf(lean - off * 0.42, -130.0, 130.0)
				play_sfx("pop", 0.7)
			return true
		"trash":
			if stack.size() > 0 and not falling:
				_reset_cone()
				streak = 0
				play_sfx("splash", 0.9)
				set_hint("Fresh cone ready")
			return true
	return false

func game_press(_pos: Vector2) -> void:
	_drop()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_1 and k <= KEY_6:
		game_button("flav" + str(k - KEY_1))
	elif k == KEY_SPACE or k == KEY_ENTER:
		_drop()
	elif k == KEY_BACKSPACE:
		game_button("undo")
	elif k == KEY_T:
		game_button("trash")

func game_update(delta: float) -> void:
	if ended:
		return
	# trolley ping-pong, faster per level
	var speed := (0.34 + float(mini(level, 8)) * 0.045)
	trolley_x += trolley_dir * speed * delta
	if trolley_x > 0.86:
		trolley_x = 0.86
		trolley_dir = -1.0
	elif trolley_x < 0.14:
		trolley_x = 0.14
		trolley_dir = 1.0
	wobble = maxf(0.0, wobble - delta * 1.8)
	for sp in splats:
		sp["t"] = float(sp["t"]) + delta
	splats = splats.filter(func(sp): return float(sp["t"]) < 2.4)
	if msg_timer > 0.0:
		msg_timer -= delta
	if falling:
		fall_vel += 1500.0 * S * delta
		fall_pos.y += fall_vel * delta
		if fall_pos.y >= _stack_top_y():
			fall_pos.y = _stack_top_y()
			_land_scoop()
	customer["patience"] = float(customer["patience"]) - delta
	if float(customer["patience"]) <= 0.0:
		strikes += 1
		streak = 0
		play_sfx("lose", 1.3)
		add_shake(6.0)
		_show_message(str(customer["name"]) + " left! (" + str(strikes) + "/3)")
		order = next_order
		next_order = _make_order()
		customer = _make_customer()
		_reset_cone()
		_check_end()

func setup_demo() -> void:
	total_score = 580
	score = 580
	served = 2
	streak = 2
	customer["patience"] = float(customer["patience_max"]) * 0.8
	# Three correct scoops landed with a slight lean; next flavour loaded.
	_reset_cone()
	for i in mini(3, order.size() - 1):
		stack.append(int(order[i]))
		offsets.append(10.0)
	lean = 14.0
	wobble = 0.5
	if stack.size() < order.size():
		selected_flavor = int(order[stack.size()])
	trolley_x = 0.20
	falling = false

# ---------- drawing ----------
func _draw_scoop(c: Vector2, r: float, flavor: int) -> void:
	var colr: Color = FLAVORS[flavor][2]
	var dark: Color = FLAVORS[flavor][3]
	draw_circle(c, r, colr)
	# drips along the bottom edge
	for i in 5:
		var fx := -0.72 + float(i) * 0.36
		var drip := r * (0.16 + 0.1 * sin(float(i) * 2.4 + float(flavor)))
		draw_circle(c + Vector2(fx * r, r * 0.78), r * 0.24, colr)
		rr(Rect2(c + Vector2(fx * r - r * 0.1, r * 0.78), Vector2(r * 0.2, drip)), colr, r * 0.1)
	draw_arc(c, r * 0.97, PI * 0.08, PI * 0.92, 22, dark, r * 0.07)
	draw_circle(c + Vector2(-r * 0.34, -r * 0.38), r * 0.2, Color(1, 1, 1, 0.55))
	# sprinkles
	var sr := RandomNumberGenerator.new()
	sr.seed = 400 + flavor * 61
	var sprinkle_cols := [Color("#ff5d8f"), Color("#4dabf7"), Color("#ffd60a"), Color("#57cc5e"), Color("#ffffff")]
	for i in 9:
		var a := sr.randf() * TAU
		var d := sr.randf_range(0.15, 0.72) * r
		var p := c + Vector2(cos(a), sin(a) * 0.8) * d
		draw_line(p, p + Vector2(cos(a * 3.0), sin(a * 3.0)) * r * 0.16, sprinkle_cols[i % sprinkle_cols.size()], r * 0.07)

func _draw_cone(rim_c: Vector2, half_w: float) -> void:
	var tip := rim_c + Vector2(0, half_w * 2.5)
	draw_colored_polygon(PackedVector2Array([rim_c + Vector2(-half_w, 0), rim_c + Vector2(half_w, 0), tip]), Color("#e0a458"))
	# waffle cross-hatch (clipped roughly by shrinking lines)
	for i in 4:
		var t := float(i) / 4.0
		var y := rim_c.y + half_w * 2.5 * t
		var wdt := half_w * (1.0 - t)
		draw_line(Vector2(rim_c.x - wdt, y), Vector2(rim_c.x + wdt * 0.4, y + half_w * 0.5), Color("#b57f47", 0.7), 4.0 * S)
		draw_line(Vector2(rim_c.x + wdt, y), Vector2(rim_c.x - wdt * 0.4, y + half_w * 0.5), Color("#b57f47", 0.7), 4.0 * S)
	rr(Rect2(rim_c + Vector2(-half_w * 1.06, -half_w * 0.22), Vector2(half_w * 2.12, half_w * 0.4)), Color("#c98a4b"), half_w * 0.18)
	rr(Rect2(rim_c + Vector2(-half_w * 1.06, -half_w * 0.22), Vector2(half_w * 2.12, half_w * 0.16)), Color(1, 1, 1, 0.25), half_w * 0.08)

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
	# shop backdrop: awning, bunting, counter
	for i in 8:
		var x := W * float(i) / 8.0
		draw_rect(Rect2(x, 0, W / 8.0 + 2.0, 104.0 * S), Color("#ff5d8f", 0.45) if i % 2 == 0 else Color(1, 1, 1, 0.4))
		draw_circle(Vector2(x + W / 16.0, 104.0 * S), W / 16.0, Color("#ff5d8f", 0.45) if i % 2 == 0 else Color(1, 1, 1, 0.4))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 318.0 * S, top_y() + 72.0 * S, 318.0 * S, 50.0 * S), "SERVED " + str(served) + "/" + str(quota) + "   LEFT " + str(strikes) + "/3", 24.0)
	if streak >= 2:
		chip(Rect2(margin(), top_y() + 72.0 * S, 210.0 * S, 50.0 * S), "STREAK x" + str(streak), 25.0)
	# customer ticket card
	var card := Rect2(margin(), top_y() + 140.0 * S, W - 2.0 * margin(), 128.0 * S)
	rr(card, Color("#fff8ec", 0.97), 22.0 * S, col("accent"), 3)
	_draw_face(card.position + Vector2(58.0 * S, 56.0 * S), 36.0 * S, customer)
	text_left(str(customer["name"]) + " wants (bottom to top):", card.position + Vector2(112.0 * S, 34.0 * S), 26.0 * S, Color("#6b2d5b"))
	# order chips
	var chip_r := 27.0 * S
	for i in order.size():
		var f := int(order[i])
		var cc := card.position + Vector2(140.0 * S + float(i) * 66.0 * S, 88.0 * S)
		var done := i < stack.size() and int(stack[i]) == f
		var wrong := i < stack.size() and int(stack[i]) != f
		draw_circle(cc, chip_r + 4.0 * S, Color("#2ee66b") if done else (Color("#e63946") if wrong else Color(0, 0, 0, 0.12)))
		draw_circle(cc, chip_r, Color(FLAVORS[f][2]))
		text_center(str(FLAVORS[f][1]), cc, 30.0 * S, Color("#5b3a29"), 60.0 * S)
		if i < order.size() - 1:
			text_center("›", cc + Vector2(33.0 * S, 0), 30.0 * S, Color("#8a6a7a"), 30.0 * S)
	# patience bar + next preview
	var frac := clampf(float(customer["patience"]) / float(customer["patience_max"]), 0.0, 1.0)
	var bar := Rect2(card.position.x + 112.0 * S, card.end.y - 20.0 * S, 300.0 * S, 12.0 * S)
	rr(bar, Color(0, 0, 0, 0.14), 6.0 * S)
	var pcol := Color("#2ee66b") if frac > 0.45 else (Color("#ffb703") if frac > 0.22 else Color("#e63946"))
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), pcol, 6.0 * S)
	text_right("next: " + str(next_order.size()) + " scoops", Vector2(card.end.x - 18.0 * S, card.position.y + 34.0 * S), 22.0 * S, Color("#8a6a7a"))
	# trolley track + trolley + loaded scoop
	var ty := _trolley_y()
	draw_line(Vector2(margin(), ty), Vector2(W - margin(), ty), Color("#6b2d5b", 0.55), 8.0 * S)
	for i in 9:
		var tx := margin() + float(i) * (W - 2.0 * margin()) / 8.0
		draw_circle(Vector2(tx, ty), 6.0 * S, Color("#6b2d5b", 0.55))
	# drop guide
	if not falling:
		var gx := trolley_x * W
		var gy := ty + 118.0 * S
		while gy < _stack_top_y() - 10.0 * S:
			draw_circle(Vector2(gx, gy), 4.5 * S, Color(1, 1, 1, 0.55))
			gy += 30.0 * S
	var tc := Vector2(trolley_x * W, ty)
	rr(Rect2(tc + Vector2(-52, -26) * S, Vector2(104, 44) * S), col("accent"), 14.0 * S)
	for wx in [-34.0, 34.0]:
		draw_circle(tc + Vector2(wx, -30) * S, 13.0 * S, Color("#6b2d5b"))
		draw_circle(tc + Vector2(wx, -30) * S, 5.0 * S, Color.WHITE)
	draw_line(tc + Vector2(-30, 18) * S, tc + Vector2(-16, 52) * S, Color("#6b2d5b"), 7.0 * S)
	draw_line(tc + Vector2(30, 18) * S, tc + Vector2(16, 52) * S, Color("#6b2d5b"), 7.0 * S)
	if not falling:
		_draw_scoop(tc + Vector2(0, 62) * S, _scoop_r() * 0.92, selected_flavor)
	# counter + splats
	var counter_y := H * 0.705
	draw_rect(Rect2(0, counter_y, W, H - counter_y), Color("#fff0f6", 0.94))
	draw_rect(Rect2(0, counter_y, W, 14.0 * S), Color("#ffb3cd"))
	for sp in splats:
		var a := clampf(1.0 - float(sp["t"]) / 2.4, 0.0, 1.0)
		var p: Vector2 = sp["p"]
		draw_circle(p + Vector2(0, 6) * S, 34.0 * S, Color(Color(FLAVORS[int(sp["flavor"])][2]), a))
		draw_circle(p + Vector2(-30, 12) * S, 16.0 * S, Color(Color(FLAVORS[int(sp["flavor"])][2]), a))
		draw_circle(p + Vector2(32, 12) * S, 13.0 * S, Color(Color(FLAVORS[int(sp["flavor"])][2]), a))
	# cone stand + cone + stack (with wobble sway)
	var sway := sin(time * 9.0) * wobble * 7.0 * S
	rr(Rect2(_cone_x() - 74.0 * S, counter_y - 16.0 * S, 148.0 * S, 18.0 * S), Color("#6b2d5b"), 8.0 * S)
	_draw_cone(Vector2(_cone_x(), _rim_y()), 62.0 * S)
	var r := _scoop_r()
	for i in stack.size():
		var f := int(stack[i])
		var cx := _cone_x() + lean * S * float(i + 1) / float(maxi(stack.size(), 1)) + sway * float(i + 1) / 3.0
		var cy := _rim_y() - 38.0 * S - float(i) * r * 1.32
		_draw_scoop(Vector2(cx, cy), r, f)
		if i == stack.size() - 1:
			# cherry on top when tower complete
			if stack.size() >= order.size():
				draw_circle(Vector2(cx, cy - r * 1.05), 14.0 * S, Color("#e63946"))
				draw_line(Vector2(cx, cy - r * 1.16), Vector2(cx + 12.0 * S, cy - r * 1.34), Color("#6e4525"), 4.0 * S)
	if falling:
		_draw_scoop(fall_pos, r * 0.96, fall_flavor)
	# balance meter
	var bmeter := Rect2(W / 2.0 - 170.0 * S, counter_y + 18.0 * S, 340.0 * S, 18.0 * S)
	rr(bmeter, Color(0, 0, 0, 0.18), 10.0 * S)
	rr(Rect2(bmeter.get_center().x - 42.0 * S, bmeter.position.y + 3.0 * S, 84.0 * S, bmeter.size.y - 6.0 * S), Color("#2ee66b", 0.6), 8.0 * S)
	var needle := bmeter.get_center().x + clampf(lean, -110.0, 110.0) / 110.0 * (bmeter.size.x / 2.0 - 10.0 * S)
	draw_circle(Vector2(needle, bmeter.get_center().y), 12.0 * S, Color("#e63946") if absf(lean) > 70.0 else Color("#6b2d5b"))
	text_left("BALANCE", Vector2(bmeter.position.x - 118.0 * S, bmeter.get_center().y), 21.0 * S, Color("#6b2d5b"))
	# message banner
	if msg_timer > 0.0:
		var mrect := Rect2(W / 2.0 - 300.0 * S, H * 0.40, 600.0 * S, 80.0 * S)
		rr(mrect, Color(0, 0, 0, 0.55), 22.0 * S, Color(1, 1, 1, 0.3), 2)
		text_center(msg_text, mrect.get_center(), 33.0 * S, Color.WHITE, 560.0 * S)
	# flavour buttons 3x2
	var grid_y := counter_y + 46.0 * S
	var bw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	var bh := 58.0 * S
	for f in 6:
		var gx := margin() + float(f % 3) * (bw + 12.0 * S)
		var gy := grid_y + float(f / 3) * (bh + 12.0 * S)
		if f > max_flavor:
			rr(Rect2(gx, gy, bw, bh), Color(0, 0, 0, 0.25), 18.0 * S)
			text_center("LOCKED", Vector2(gx + bw / 2.0, gy + bh / 2.0), 24.0 * S, Color(1, 1, 1, 0.7), bw)
		else:
			var bcol: Color = FLAVORS[f][2]
			if f == selected_flavor:
				rr(Rect2(gx - 5.0 * S, gy - 5.0 * S, bw + 10.0 * S, bh + 10.0 * S), col("accent"), 22.0 * S)
			add_button("flav" + str(f), Rect2(gx, gy, bw, bh), "", bcol, Color("#5b3a29"), 25.0)
			_draw_scoop(Vector2(gx + 32.0 * S, gy + bh / 2.0), 22.0 * S, f)
			text_center(str(FLAVORS[f][0]).to_upper(), Vector2(gx + bw / 2.0 + 24.0 * S, gy + bh / 2.0), 21.0 * S, Color("#5b3a29"), bw - 52.0 * S)
	# actions
	var act_y := grid_y + 2.0 * (bh + 12.0 * S) + 8.0 * S
	var aw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("undo", Rect2(margin(), act_y, aw, 76.0 * S), "UNDO", Color(0, 0, 0, 0.45), Color.WHITE, 30.0)
	add_button("drop", Rect2(margin() + aw + 12.0 * S, act_y, aw, 76.0 * S), "DROP!", col("accent"), Color.WHITE, 36.0)
	add_button("trash", Rect2(margin() + 2.0 * (aw + 12.0 * S), act_y, aw, 76.0 * S), "TRASH", Color("#6e757f"), Color.WHITE, 30.0)
