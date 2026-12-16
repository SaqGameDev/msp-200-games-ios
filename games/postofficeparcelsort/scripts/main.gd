extends "res://scripts/framework.gd"
# Post Office Parcel Sort — stamp by weight, then route to the right city chute. Gently with fragile!

const CITIES := [
	{"name": "Northport", "short": "NORTH", "color": Color("#4361ee"), "icon": "anchor"},
	{"name": "Sunvale", "short": "SUN", "color": Color("#ffb703"), "icon": "sun"},
	{"name": "Pinewood", "short": "PINE", "color": Color("#2a9d8f"), "icon": "pine"},
	{"name": "Redcliff", "short": "RED", "color": Color("#e63946"), "icon": "cliff"},
]
const STAMPS := [
	{"name": "LIGHT", "range": "under 1 kg", "color": Color("#2ee66b"), "price": "50c"},
	{"name": "MEDIUM", "range": "1 – 5 kg", "color": Color("#ffb703"), "price": "$1.20"},
	{"name": "HEAVY", "range": "over 5 kg", "color": Color("#e63946"), "price": "$3.00"},
]
const SENDERS := ["Aunt May", "B. Baker", "C. Chen", "D. Diaz", "E. Evans", "F. Ford", "G. Green", "H. Hill"]
const CONTENTS := ["books", "cookies", "a scarf", "toy blocks", "jam jars", "seed packets", "a teapot", "posters", "wool socks", "board game"]

var parcel: Dictionary = {} # {city, weight, fragile, sender, contents, stamped}
var queue: Array = []
var stage: int = 0 # 0 = stamp, 1 = route
var sorted_count: int = 0
var quota: int = 10
var strikes: int = 0
var streak: int = 0
var best_streak: int = 0
var timer: float = 110.0
var timer_total: float = 110.0
var chute_counts: Array = [0, 0, 0, 0]
var slide_t: float = 0.0 # parcel arrival animation 0..1
var dragging: bool = false
var drag_pos: Vector2 = Vector2.ZERO
var drag_start: Vector2 = Vector2.ZERO
var drag_start_time: float = 0.0
var drag_trail: Array = [] # {p, t}
var fly: Array = [] # {from, to, t, city, fragile}
var stamp_flash_t: float = 0.0
var wrong_t: float = 0.0
var wrong_chute: int = -1
var crack_t: float = 0.0
var elapsed: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Post Office Parcel Sort",
		"tagline": "Stamp it by weight, route it by city — gently!",
		"howto": "Parcels slide onto your counter showing a destination city and a weight.\n\nSTEP 1 — STAMP: tap the correct stamp for its weight class: LIGHT under 1 kg, MEDIUM 1–5 kg, HEAVY over 5 kg.\nSTEP 2 — ROUTE: drag the parcel into the matching city chute, or tap the chute.\n\nFRAGILE parcels (marked with a wine glass) must be handled gently — a fast flick will crack them! Wrong stamps, wrong chutes and cracks are strikes. Three strikes, or the clock running out before quota, ends the shift.",
		"seed": 9828, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#5b2a3a"), "bg_bottom": Color("#8a4a3a"), "accent": Color("#ffb703"), "accent2": Color("#38e1ff"), "panel": Color("#4a2432")},
		"over_demo": "Parcels piled up to the ceiling and the mail truck left without them.",
	}

func game_start() -> void:
	sorted_count = 0
	quota = 8 + level * 2
	strikes = 0
	streak = 0
	best_streak = 0
	timer_total = 85.0 + quota * 7.0 - level * 4.0
	timer = timer_total
	chute_counts = [0, 0, 0, 0]
	queue.clear()
	fly.clear()
	dragging = false
	wrong_t = 0.0
	crack_t = 0.0
	elapsed = 0.0
	for i in 4:
		queue.append(_make_parcel())
	_next_parcel()
	set_hint("Read the label: stamp by weight first!")

func _make_parcel() -> Dictionary:
	# weight classes roughly even; fragile more common at higher levels
	var cls := rng.randi_range(0, 2)
	var weight := 0.0
	match cls:
		0: weight = rng.randf_range(0.2, 0.95)
		1: weight = rng.randf_range(1.1, 4.9)
		2: weight = rng.randf_range(5.4, 12.0)
	return {
		"city": rng.randi_range(0, CITIES.size() - 1),
		"weight": snappedf(weight, 0.1),
		"fragile": rng.randf() < minf(0.45, 0.18 + level * 0.05),
		"sender": SENDERS[rng.randi_range(0, SENDERS.size() - 1)],
		"contents": CONTENTS[rng.randi_range(0, CONTENTS.size() - 1)],
		"stamped": -1,
	}

func _weight_class(w: float) -> int:
	if w < 1.0:
		return 0
	if w <= 5.0:
		return 1
	return 2

func _next_parcel() -> void:
	if queue.is_empty():
		queue.append(_make_parcel())
	parcel = queue[0]
	queue.remove_at(0)
	while queue.size() < 4:
		queue.append(_make_parcel())
	stage = 0
	slide_t = 0.0
	dragging = false

func _strike(reason: String, at: Vector2) -> void:
	strikes += 1
	streak = 0
	add_shake(8.0)
	play_sfx("hit", 1.05)
	floater(at, reason + "  " + str(strikes) + "/3", Color("#ff8a8a"))
	if strikes >= 3:
		finish_game(false, "Three sorting mistakes! You sorted " + str(sorted_count) + " of " + str(quota) + " parcels. Best streak x" + str(best_streak) + ".")

func _tap_stamp(idx: int) -> void:
	if parcel.is_empty():
		return
	if stage != 0:
		set_hint("Already stamped — route it to " + str(CITIES[int(parcel["city"])]["name"]) + "!")
		return
	var want := _weight_class(float(parcel["weight"]))
	if idx == want:
		parcel["stamped"] = idx
		stage = 1
		stamp_flash_t = 0.7
		add_score(40)
		play_sfx("bounce", 0.7)
		burst(_parcel_rect().get_center() + Vector2(70, -40) * S, Color(STAMPS[idx]["color"]), 12, 200.0)
		floater(_parcel_rect().get_center() + Vector2(0, -120) * S,
			"Stamped " + str(STAMPS[idx]["name"]) + " ✓  Now route it!", col("accent2"))
		set_hint("Drag it to the " + str(CITIES[int(parcel["city"])]["name"]) + " chute" +
			(" — gently, it's FRAGILE!" if bool(parcel["fragile"]) else "!"))
	else:
		wrong_t = 0.7
		_strike("✗ Wrong stamp! " + str(parcel["weight"]) + " kg is " + str(STAMPS[want]["name"]),
			_parcel_rect().get_center() + Vector2(0, -120) * S)
		# parcel is returned and a fresh one arrives
		if strikes < 3:
			_next_parcel()

func _route_to(city: int, flick_speed: float) -> void:
	if parcel.is_empty():
		return
	if stage != 1:
		set_hint("Stamp it first! Check the weight.")
		play_sfx("hit", 1.3)
		dragging = false
		return
	dragging = false
	var fragile := bool(parcel["fragile"])
	if fragile and flick_speed > 1500.0 * S:
		crack_t = 1.0
		play_sfx("explode", 1.6)
		burst(_parcel_rect().get_center(), Color("#e8d5b5"), 26, 320.0)
		_strike("💔 CRACK! Fragile parcel flicked too fast",
			_parcel_rect().get_center() + Vector2(0, -120) * S)
		if strikes < 3:
			_next_parcel()
		return
	if city != int(parcel["city"]):
		wrong_chute = city
		wrong_t = 0.8
		_strike("✗ Wrong city! It goes to " + str(CITIES[int(parcel["city"])]["name"]),
			_chute_rect(city).get_center() + Vector2(0, -70) * S)
		if strikes < 3:
			_next_parcel()
		return
	# success
	streak += 1
	best_streak = maxi(best_streak, streak)
	sorted_count += 1
	chute_counts[city] = int(chute_counts[city]) + 1
	var pts := 110 + mini(90, streak * 9) + (50 if fragile else 0)
	add_score(pts)
	play_sfx("match", 1.0 + mini(0.4, streak * 0.04))
	fly.append({"from": drag_pos if drag_pos != Vector2.ZERO else _parcel_rect().get_center(),
		"to": _chute_rect(city).get_center(), "t": 0.0, "city": city, "fragile": fragile})
	floater(_chute_rect(city).get_center() + Vector2(0, -80) * S,
		"+" + str(pts) + ("  gentle hands ✓" if fragile else ""), col("accent2"))
	drag_pos = Vector2.ZERO
	if sorted_count >= quota:
		finish_game(true, "Mail truck loaded! All " + str(quota) + " parcels sorted. Best streak x" + str(best_streak) + ".")
		return
	_next_parcel()
	set_hint("Sorted " + str(sorted_count) + "/" + str(quota) + " — next parcel!")

func game_button(id: String) -> bool:
	if id.begins_with("stamp_"):
		_tap_stamp(int(id.trim_prefix("stamp_")))
		return true
	if id.begins_with("chute_"):
		drag_pos = _parcel_rect().get_center()
		_route_to(int(id.trim_prefix("chute_")), 0.0)
		return true
	return false

func game_press(pos: Vector2) -> void:
	if parcel.is_empty():
		return
	if _parcel_rect().grow(24.0 * S).has_point(pos):
		if stage != 1:
			set_hint("Stamp it first! Check the weight.")
			play_sfx("click", 1.2)
			return
		dragging = true
		drag_pos = pos
		drag_start = pos
		drag_start_time = elapsed
		drag_trail = [{"p": pos, "t": elapsed}]

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging:
		drag_pos = pos
		drag_trail.append({"p": pos, "t": elapsed})
		while drag_trail.size() > 8:
			drag_trail.remove_at(0)

func game_release(pos: Vector2) -> void:
	if not dragging:
		return
	# flick speed from recent trail
	var speed := 0.0
	if drag_trail.size() >= 2:
		var first: Dictionary = drag_trail[0]
		var dt := maxf(0.03, elapsed - float(first["t"]))
		speed = pos.distance_to(Vector2(first["p"])) / dt
	for city in CITIES.size():
		if _chute_rect(city).grow(14.0 * S).has_point(pos):
			drag_pos = pos
			_route_to(city, speed)
			return
	# released in mid-air: a hard flick toward a chute still counts
	if speed > 900.0 * S:
		var dir := (pos - drag_start).normalized()
		var best_city := -1
		var best_dot := 0.55
		for city in CITIES.size():
			var to_chute := (_chute_rect(city).get_center() - drag_start).normalized()
			var d := dir.dot(to_chute)
			if d > best_dot:
				best_dot = d
				best_city = city
		if best_city >= 0:
			drag_pos = pos
			_route_to(best_city, speed)
			return
	dragging = false
	set_hint("Drag the parcel right into a chute.")

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if stage == 0 and k >= KEY_1 and k <= KEY_3:
		_tap_stamp(k - KEY_1)
	elif stage == 1 and k >= KEY_1 and k <= KEY_4:
		drag_pos = _parcel_rect().get_center()
		_route_to(k - KEY_1, 0.0)

func game_update(delta: float) -> void:
	elapsed += delta
	timer -= delta
	slide_t = minf(1.0, slide_t + delta * 2.2)
	stamp_flash_t = maxf(0.0, stamp_flash_t - delta)
	wrong_t = maxf(0.0, wrong_t - delta)
	crack_t = maxf(0.0, crack_t - delta)
	var dead: Array = []
	for f in fly:
		f["t"] = float(f["t"]) + delta * 2.4
		if float(f["t"]) >= 1.0:
			dead.append(f)
			burst(Vector2(f["to"]), Color(CITIES[int(f["city"])]["color"]), 14, 220.0)
			play_sfx("pop", 0.9)
	for f in dead:
		fly.erase(f)
	if timer <= 0.0:
		finish_game(false, "The mail truck left! You sorted " + str(sorted_count) + " of " + str(quota) + " parcels. Best streak x" + str(best_streak) + ".")

func setup_demo() -> void:
	score = 980
	sorted_count = 5
	quota = 10
	strikes = 1
	streak = 4
	best_streak = 6
	timer_total = 140.0
	timer = 88.0
	chute_counts = [2, 1, 2, 0]
	parcel = {"city": 2, "weight": 2.4, "fragile": true, "sender": "Aunt May", "contents": "a teapot", "stamped": 1}
	stage = 1
	slide_t = 1.0
	queue = [
		{"city": 0, "weight": 0.6, "fragile": false, "sender": "B. Baker", "contents": "cookies", "stamped": -1},
		{"city": 3, "weight": 7.8, "fragile": false, "sender": "C. Chen", "contents": "books", "stamped": -1},
		{"city": 1, "weight": 1.9, "fragile": true, "sender": "D. Diaz", "contents": "jam jars", "stamped": -1},
	]
	dragging = true
	drag_pos = Vector2(W * 0.5, H * 0.60)
	drag_start = _parcel_rect().get_center()
	stamp_flash_t = 0.4

# ---------- layout ----------
func _parcel_rect() -> Rect2:
	var slide := (1.0 - slide_t) * -W * 0.55
	return Rect2(W * 0.5 - 170.0 * S + slide, top_y() + 196.0 * S, 340.0 * S, 238.0 * S)

func _stamp_rect(idx: int) -> Rect2:
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * 2.0) / 3.0
	return Rect2(margin() + idx * (w + gap), top_y() + 478.0 * S, w, 118.0 * S)

func _chute_rect(city: int) -> Rect2:
	var gap := 12.0 * S
	var w := (W - 2.0 * margin() - gap * 3.0) / 4.0
	var y := bottom_y() - 252.0 * S
	return Rect2(margin() + city * (w + gap), y, w, 168.0 * S)

func _btn(id: String, rect: Rect2, color: Color) -> void:
	if state == State.PLAY:
		add_button(id, rect, "", color, Color.WHITE, 24.0)
	else:
		rr(rect, color, 16.0 * S, Color(1, 1, 1, 0.3), 1)

# ---------- drawing ----------
func _draw_city_icon(c: Vector2, s: float, icon: String, colr: Color) -> void:
	match icon:
		"anchor":
			draw_circle(c + Vector2(0, -s * 0.62), s * 0.24, Color(0, 0, 0, 0))
			draw_arc(c + Vector2(0, -s * 0.62), s * 0.24, 0, TAU, 18, colr, s * 0.14)
			draw_line(c + Vector2(0, -s * 0.4), c + Vector2(0, s * 0.72), colr, s * 0.16)
			draw_line(c + Vector2(-s * 0.5, -s * 0.12), c + Vector2(s * 0.5, -s * 0.12), colr, s * 0.14)
			draw_arc(c + Vector2(0, s * 0.1), s * 0.66, 0.35, PI - 0.35, 20, colr, s * 0.16)
			for sx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(sx * s * 0.66, s * 0.32), c + Vector2(sx * s * 0.92, s * 0.05),
					c + Vector2(sx * s * 0.4, s * 0.02)]), colr)
		"sun":
			draw_circle(c, s * 0.48, colr)
			draw_circle(c + Vector2(-s * 0.15, -s * 0.15), s * 0.16, Color(1, 1, 1, 0.7))
			for i in 8:
				var a := i * TAU / 8.0 + time * 0.25
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.62,
					c + Vector2(cos(a), sin(a)) * s * 0.92, colr, s * 0.14)
		"pine":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.95), c + Vector2(s * 0.55, -s * 0.25), c + Vector2(-s * 0.55, -s * 0.25)]), colr)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.45), c + Vector2(s * 0.72, s * 0.35), c + Vector2(-s * 0.72, s * 0.35)]), colr.darkened(0.15))
			rr(Rect2(c + Vector2(-s * 0.13, s * 0.35), Vector2(s * 0.26, s * 0.55)), Color("#6e4525"), s * 0.08)
		"cliff":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.85, s * 0.85), c + Vector2(-s * 0.45, -s * 0.7),
				c + Vector2(s * 0.15, -s * 0.85), c + Vector2(s * 0.85, s * 0.85)]), colr)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.45, -s * 0.7), c + Vector2(s * 0.15, -s * 0.85),
				c + Vector2(s * 0.05, -s * 0.2), c + Vector2(-s * 0.3, -s * 0.1)]), colr.lightened(0.3))
			for i in 3:
				draw_line(c + Vector2(-s * 0.5 + i * s * 0.34, s * 0.45),
					c + Vector2(-s * 0.28 + i * s * 0.34, s * 0.2), colr.darkened(0.25), s * 0.09)

func _draw_parcel(rect: Rect2, p: Dictionary, mini_mode: bool) -> void:
	var s := rect.size.x / 340.0
	# cardboard box
	rr(rect, Color("#c98d4b"), 16.0 * S, Color("#8a5a2b"), 3)
	rr(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.16)), Color("#b57a38"), 14.0 * S)
	# tape cross
	rr(Rect2(rect.get_center().x - 17.0 * S * s * 2.0, rect.position.y, 34.0 * S * s * 2.0, rect.size.y), Color(0.92, 0.85, 0.66, 0.85), 4.0 * S)
	rr(Rect2(rect.position.x, rect.get_center().y - 15.0 * S * s * 2.0, rect.size.x, 30.0 * S * s * 2.0), Color(0.92, 0.85, 0.66, 0.55), 4.0 * S)
	if mini_mode:
		var cc: Color = CITIES[int(p["city"])]["color"]
		draw_circle(rect.get_center(), rect.size.x * 0.2, Color.WHITE)
		_draw_city_icon(rect.get_center(), rect.size.x * 0.13, str(CITIES[int(p["city"])]["icon"]), cc)
		if bool(p["fragile"]):
			text_center("🍷", rect.position + Vector2(rect.size.x - 16.0 * S, 18.0 * S), 24.0 * S, Color.WHITE, 44.0 * S)
		return
	# shipping label
	var label := Rect2(rect.position + Vector2(22, 44) * S, Vector2(196, 132) * S)
	rr(label, Color("#fff7ea"), 10.0 * S, Color("#d8c9a8"), 2)
	text_left("TO:", label.position + Vector2(14, 26) * S, 21.0 * S, Color("#8a7a5c"))
	var city_col: Color = CITIES[int(p["city"])]["color"]
	text_left(str(CITIES[int(p["city"])]["name"]), label.position + Vector2(52, 27) * S, 30.0 * S, city_col.darkened(0.15))
	_draw_city_icon(label.position + Vector2(172, 26) * S, 17.0 * S, str(CITIES[int(p["city"])]["icon"]), city_col)
	text_left("From: " + str(p["sender"]), label.position + Vector2(14, 62) * S, 22.0 * S, Color("#5d4a33"))
	text_left(("Contents: " + str(p["contents"])).left(19), label.position + Vector2(14, 92) * S, 22.0 * S, Color("#5d4a33"))
	# barcode
	var bx := label.position.x + 14.0 * S
	var br := RandomNumberGenerator.new()
	br.seed = int(p["city"]) * 31 + int(float(p["weight"]) * 10.0)
	for i in 18:
		var bw := br.randf_range(2.0, 6.0) * S
		rr(Rect2(bx, label.position.y + 106.0 * S, bw, 20.0 * S), Color("#334155"), 1.0)
		bx += bw + 3.0 * S
	# weight badge
	var wb := Rect2(rect.position + Vector2(232, 44) * S, Vector2(88, 74) * S)
	rr(wb, Color("#334155"), 12.0 * S, Color.WHITE, 2)
	text_center(str(p["weight"]), wb.get_center() + Vector2(0, -12) * S, 34.0 * S, Color.WHITE, wb.size.x)
	text_center("kg", wb.get_center() + Vector2(0, 20) * S, 22.0 * S, col("accent"), wb.size.x)
	if bool(p["fragile"]):
		var fb := Rect2(rect.position + Vector2(232, 128) * S, Vector2(88, 52) * S)
		var pulse := 0.75 + 0.25 * sin(time * 5.0)
		rr(fb, Color(0.88, 0.12, 0.28, pulse), 10.0 * S, Color.WHITE, 2)
		text_center("FRAGILE", fb.get_center(), 20.0 * S, Color.WHITE, fb.size.x)
	# applied stamp
	if int(p["stamped"]) >= 0:
		var st: Dictionary = STAMPS[int(p["stamped"])]
		var sr := Rect2(rect.position + Vector2(238, 186) * S, Vector2(84, 44) * S)
		var grow := 1.0 + stamp_flash_t * 0.35
		sr = sr.grow((grow - 1.0) * 30.0 * S)
		rr(sr, Color(st["color"]), 6.0 * S, Color.WHITE, 3)
		text_center(str(st["name"]), sr.get_center() + Vector2(0, -8) * S, 19.0 * S, Color.WHITE, sr.size.x)
		text_center(str(st["price"]), sr.get_center() + Vector2(0, 13) * S, 17.0 * S, Color(1, 1, 1, 0.9), sr.size.x)
	if crack_t > 0.0:
		var c := rect.get_center()
		for i in 5:
			var a := i * TAU / 5.0 + 0.4
			draw_line(c, c + Vector2(cos(a), sin(a)) * 74.0 * S, Color("#5d3a17", crack_t), 4.0 * S)

func _draw_stamp_button(idx: int) -> void:
	var rect := _stamp_rect(idx)
	var st: Dictionary = STAMPS[idx]
	var active := stage == 0
	var bg: Color = st["color"] if active else Color(st["color"], 0.35)
	_btn("stamp_" + str(idx), rect, bg)
	# perforated stamp look
	var inner := rect.grow(-10.0 * S)
	rr(inner, Color(1, 1, 1, 0.92) if active else Color(1, 1, 1, 0.5), 8.0 * S)
	for i in 7:
		var px := rect.position.x + 12.0 * S + i * (rect.size.x - 24.0 * S) / 6.0
		draw_circle(Vector2(px, rect.position.y + 5.0 * S), 4.5 * S, col("bg_bottom"))
		draw_circle(Vector2(px, rect.position.y + rect.size.y - 5.0 * S), 4.5 * S, col("bg_bottom"))
	text_center(str(idx + 1), rect.position + Vector2(26, 28) * S, 24.0 * S, Color(st["color"]).darkened(0.2), 44.0 * S)
	# scale icon
	var ic := rect.get_center() + Vector2(0, -26) * S
	rr(Rect2(ic + Vector2(-30, 8) * S, Vector2(60, 30) * S), Color("#334155"), 8.0 * S)
	draw_arc(ic + Vector2(0, 10) * S, 24.0 * S, PI, TAU, 16, Color("#334155"), 6.0 * S)
	var needle_a := PI + float(idx) * PI / 2.0
	draw_line(ic + Vector2(0, 10) * S, ic + Vector2(cos(needle_a), sin(needle_a)) * 20.0 * S + Vector2(0, 10) * S, Color("#e63946"), 4.0 * S)
	text_center(str(st["name"]), rect.get_center() + Vector2(0, 18) * S, 29.0 * S, Color(st["color"]).darkened(0.25), rect.size.x)
	text_center(str(st["range"]), rect.get_center() + Vector2(0, 44) * S, 21.0 * S, Color("#5d4a33"), rect.size.x)

func draw_emblem(c: Vector2, r: float) -> void:
	# post office building
	rr(Rect2(c + Vector2(-r * 0.95, -r * 0.25), Vector2(r * 1.9, r * 1.25)), Color("#a34a3a"), r * 0.08, Color(1, 1, 1, 0.5), 2)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.08, -r * 0.25), c + Vector2(0, -r * 0.95), c + Vector2(r * 1.08, -r * 0.25)]), Color("#6e2f2f"))
	draw_circle(c + Vector2(0, -r * 0.48), r * 0.24, Color("#fff7ea"))
	_draw_city_icon(c + Vector2(0, -r * 0.48), r * 0.16, "sun", col("accent"))
	rr(Rect2(c + Vector2(-r * 0.72, -r * 0.12), Vector2(r * 1.44, r * 0.3)), col("accent"), r * 0.08)
	text_center("POST", c + Vector2(0, r * 0.03), r * 0.26, Color("#5d3a17"), r * 1.4)
	for i in 3:
		var wx := c.x + (float(i) - 1.0) * r * 0.58
		rr(Rect2(wx - r * 0.19, c.y + r * 0.34, r * 0.38, r * 0.42), Color("#ffe27a"), r * 0.05)
	rr(Rect2(c + Vector2(-r * 0.17, r * 0.55), Vector2(r * 0.34, r * 0.45)), Color("#5d3a17"), r * 0.06)
	# parcel + envelope in front
	var pr := Rect2(c + Vector2(-r * 1.02, r * 0.62), Vector2(r * 0.72, r * 0.52))
	rr(pr, Color("#c98d4b"), r * 0.06, Color("#8a5a2b"), 2)
	rr(Rect2(pr.get_center().x - r * 0.06, pr.position.y, r * 0.12, pr.size.y), Color(0.92, 0.85, 0.66, 0.9), r * 0.02)
	var er := Rect2(c + Vector2(r * 0.38, r * 0.68), Vector2(r * 0.78, r * 0.5))
	rr(er, Color("#fff7ea"), r * 0.05, Color("#d8c9a8"), 2)
	draw_colored_polygon(PackedVector2Array([er.position, er.position + Vector2(er.size.x, 0), er.get_center() + Vector2(0, -r * 0.04)]), Color("#f0e2c4"))
	rr(Rect2(er.position + Vector2(er.size.x - r * 0.2, r * 0.05), Vector2(r * 0.15, r * 0.18)), Color("#e63946"), r * 0.02)

func game_draw() -> void:
	hud("SCORE  " + str(score), "SORTED " + str(sorted_count) + "/" + str(quota))
	# strikes + timer + streak row
	for i in 3:
		var sc := Vector2(margin() + 22.0 * S + i * 44.0 * S, top_y() + 94.0 * S)
		draw_circle(sc, 16.0 * S, Color("#ff4757") if i < strikes else Color(1, 1, 1, 0.22))
		text_center("✗", sc, 23.0 * S, Color.WHITE, 38.0 * S)
	var tb := Rect2(margin() + 150.0 * S, top_y() + 78.0 * S, W - 2.0 * margin() - 150.0 * S, 34.0 * S)
	rr(tb, Color(0, 0, 0, 0.42), 17.0 * S)
	var frac := clampf(timer / maxf(timer_total, 1.0), 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		col("accent2") if frac > 0.3 else Color("#ff4757"), 14.0 * S)
	text_center("🚚 truck leaves in " + str(int(ceil(timer))) + "s", tb.get_center(), 22.0 * S, Color.WHITE, tb.size.x)
	if streak >= 3:
		chip(Rect2(W - margin() - 190.0 * S, top_y() + 172.0 * S, 190.0 * S, 42.0 * S), "STREAK x" + str(streak), 24.0)
	# step banner
	var step_txt := "STEP 1: Tap the stamp for this weight" if stage == 0 else "STEP 2: Drag to the " + str(CITIES[int(parcel["city"])]["name"]) + " chute"
	text_center(step_txt, Vector2(W * 0.5, top_y() + 148.0 * S), 28.0 * S, col("accent"), W - 60.0 * S)
	# counter
	var counter := Rect2(margin() - 8.0 * S, top_y() + 438.0 * S, W - 2.0 * margin() + 16.0 * S, 26.0 * S)
	rr(counter, Color("#6e4525"), 8.0 * S)
	rr(Rect2(counter.position, Vector2(counter.size.x, 9.0 * S)), Color("#a9743f"), 5.0 * S)
	# queue parcels peeking at left
	for i in range(mini(3, queue.size()) - 1, -1, -1):
		var qr := Rect2(margin() + float(i) * 52.0 * S, top_y() + 356.0 * S - float(i) * 14.0 * S, 118.0 * S, 84.0 * S)
		_draw_parcel(qr, queue[i], true)
	text_center("next →", Vector2(margin() + 60.0 * S, top_y() + 462.0 * S), 20.0 * S, Color(1, 1, 1, 0.75), 140.0 * S)
	# main parcel (or dragged copy)
	if not parcel.is_empty():
		var rect := _parcel_rect()
		if dragging:
			rect = Rect2(drag_pos - rect.size * 0.5, rect.size)
			# gentle-speed indicator for fragile
			if bool(parcel["fragile"]):
				var speed := 0.0
				if drag_trail.size() >= 2:
					var first: Dictionary = drag_trail[0]
					speed = drag_pos.distance_to(Vector2(first["p"])) / maxf(0.03, elapsed - float(first["t"]))
				var danger := clampf(speed / (1500.0 * S), 0.0, 1.0)
				draw_arc(drag_pos, 150.0 * S, 0, TAU, 40, Color(1, 0.3, 0.3, 0.25 + danger * 0.7), 5.0 * S)
				if danger > 0.55:
					text_center("GENTLE!", drag_pos + Vector2(0, -168) * S, 27.0 * S, Color("#ff8a8a"), 260.0 * S)
		_draw_parcel(rect, parcel, false)
	# flying parcels
	for f in fly:
		var t := float(f["t"])
		var pos := Vector2(f["from"]).lerp(Vector2(f["to"]), t)
		pos.y -= sin(t * PI) * 70.0 * S
		var sc2 := 1.0 - t * 0.55
		_draw_parcel(Rect2(pos - Vector2(110, 78) * S * sc2, Vector2(220, 156) * S * sc2),
			{"city": int(f["city"]), "fragile": bool(f["fragile"])}, true)
	# stamps
	text_center("— STAMPS (by weight) —", Vector2(W * 0.5, top_y() + 466.0 * S), 22.0 * S, Color(1, 1, 1, 0.8), W - 80.0 * S)
	for i in STAMPS.size():
		_draw_stamp_button(i)
	# chutes
	text_center("— CITY CHUTES —", Vector2(W * 0.5, bottom_y() - 270.0 * S), 22.0 * S, Color(1, 1, 1, 0.8), W - 80.0 * S)
	for city in CITIES.size():
		var rect := _chute_rect(city)
		var cc: Color = CITIES[city]["color"]
		var bg := Color("#3a2432")
		if city == wrong_chute and wrong_t > 0.0:
			bg = bg.lerp(Color("#ff4757"), wrong_t * 0.8)
		var is_dest := stage == 1 and not parcel.is_empty() and int(parcel["city"]) == city
		_btn("chute_" + str(city), rect, bg)
		if is_dest:
			rr(rect.grow(3.0 * S + sin(time * 5.0) * 2.0 * S), Color(0, 0, 0, 0), 18.0 * S, cc, 4)
		rr(Rect2(rect.position + Vector2(7, 7) * S, Vector2(rect.size.x - 14.0 * S, 64.0 * S)), cc, 12.0 * S)
		_draw_city_icon(rect.position + Vector2(rect.size.x * 0.5, 32.0 * S), 21.0 * S, str(CITIES[city]["icon"]), Color.WHITE)
		text_center(str(city + 1) + " " + str(CITIES[city]["short"]), rect.position + Vector2(rect.size.x * 0.5, 60.0 * S),
			21.0 * S, Color.WHITE, rect.size.x)
		# chute mouth
		var mouth := Rect2(rect.position + Vector2(16, 84) * S, Vector2(rect.size.x - 32.0 * S, 44.0 * S))
		rr(mouth, Color("#14100e"), 10.0 * S, Color(1, 1, 1, 0.35), 2)
		draw_line(mouth.position + Vector2(8, 10) * S, mouth.position + Vector2(mouth.size.x - 8.0 * S, 10.0 * S),
			Color(1, 1, 1, 0.22), 4.0 * S)
		text_center("▼ drop", mouth.get_center() + Vector2(0, 8) * S, 20.0 * S, Color(1, 1, 1, 0.55), mouth.size.x)
		text_center("sorted: " + str(chute_counts[city]), rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 22.0 * S),
			21.0 * S, Color(1, 1, 1, 0.85), rect.size.x)
