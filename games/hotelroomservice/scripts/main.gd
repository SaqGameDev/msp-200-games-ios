extends "res://scripts/framework.gd"
# Hotel Room Service — load the tray in the lobby, ride the elevator, deliver to the right room!

const ITEMS := [
	{"name": "Towel", "color": Color("#38e1ff"), "shape": "towel"},
	{"name": "Breakfast", "color": Color("#ffb703"), "shape": "tray"},
	{"name": "Pillow", "color": Color("#f15bb5"), "shape": "pillow"},
	{"name": "Coffee", "color": Color("#b08968"), "shape": "coffee"},
	{"name": "Flowers", "color": Color("#ff5d8f"), "shape": "flowers"},
	{"name": "Ice Bucket", "color": Color("#7fd4f7"), "shape": "ice"},
]
const GUEST_COLORS := [Color("#ffd6a5"), Color("#c8a07a"), Color("#8d5a3b"), Color("#f2c49b"), Color("#6e4525")]
const SHIRT_COLORS := [Color("#e63946"), Color("#4361ee"), Color("#2a9d8f"), Color("#f4a261"), Color("#9b5de5"), Color("#00b4d8")]

var floors: int = 5
var requests: Array = [] # {floor, room, item, patience, patience_max, guest}
var tray: Array = [] # item indices, max 3
var elevator_floor: float = 0.0
var elevator_target: int = 0
var delivered: int = 0
var quota: int = 8
var strikes: int = 0
var spawn_t: float = 1.0
var bell_t: float = 0.0
var happy_t: float = 0.0
var happy_room: Vector2 = Vector2.ZERO
var wrong_t: float = 0.0
var elapsed: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Hotel Room Service",
		"tagline": "Ride the elevator. Deliver before patience runs out!",
		"howto": "Guests pop up in rooms asking for towels, breakfast, pillows and more. Their patience bar drains while they wait!\n\n1. In the LOBBY (ground floor), tap the item buttons at the bottom to load up to 3 items onto your tray.\n2. Tap a floor number on the right to ride the elevator there.\n3. Tap the guest's room door to deliver the matching item.\n\nDeliver the quota of orders to win the shift. If 3 guests give up waiting, the shift is over. Higher levels add more floors, busier guests and shorter patience!",
		"seed": 9626, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 783.99, 659.3, 587.3, 659.3],
		"palette": {"bg_top": Color("#1b2a52"), "bg_bottom": Color("#3a2a5e"), "accent": Color("#ffb703"), "accent2": Color("#38e1ff"), "panel": Color("#232c52")},
		"over_demo": "The lobby bell rang and rang... the guests checked out grumbling.",
	}

func game_start() -> void:
	floors = mini(8, 4 + level)
	requests.clear()
	tray.clear()
	elevator_floor = 0.0
	elevator_target = 0
	delivered = 0
	quota = 6 + level * 2
	strikes = 0
	spawn_t = 0.6
	bell_t = 0.0
	happy_t = 0.0
	wrong_t = 0.0
	elapsed = 0.0
	_spawn_request()
	_spawn_request()
	set_hint("Load items in the lobby, then ride up!")

func _max_guests() -> int:
	return mini(6, 2 + level)

func _spawn_request() -> void:
	if requests.size() >= _max_guests():
		return
	for attempt in 24:
		var f := rng.randi_range(1, floors - 1)
		var rm := rng.randi_range(0, 2)
		var taken := false
		for q in requests:
			if int(q["floor"]) == f and int(q["room"]) == rm:
				taken = true
		if taken:
			continue
		var patience := maxf(26.0, 52.0 - level * 4.0) * rng.randf_range(0.85, 1.15)
		requests.append({
			"floor": f, "room": rm, "item": rng.randi_range(0, ITEMS.size() - 1),
			"patience": patience, "patience_max": patience,
			"guest": rng.randi_range(0, GUEST_COLORS.size() - 1),
			"shirt": rng.randi_range(0, SHIRT_COLORS.size() - 1),
		})
		bell_t = 0.8
		play_sfx("coin", 1.6)
		return

func _at_lobby() -> bool:
	return elevator_target == 0 and absf(elevator_floor) < 0.05

func _load_item(idx: int) -> void:
	if not _at_lobby():
		set_hint("Return to the lobby (floor L) to load items!")
		play_sfx("hit", 1.2)
		return
	if tray.size() >= 3:
		set_hint("Tray is full! Deliver something first.")
		play_sfx("hit", 1.2)
		return
	tray.append(idx)
	play_sfx("pop", 1.0 + tray.size() * 0.12)
	floater(Vector2(W * 0.5, bottom_y() - 210.0 * S), str(ITEMS[idx]["name"]) + " on tray", col("accent2"))

func _ride_to(f: int) -> void:
	if f == elevator_target:
		return
	elevator_target = clampi(f, 0, floors - 1)
	play_sfx("bounce", 0.8)
	set_hint("Going " + ("up" if elevator_target > elevator_floor else "down") + " to " + _floor_label(elevator_target) + "...")

func _floor_label(f: int) -> String:
	return "Lobby" if f == 0 else "Floor " + str(f)

func _tap_room(f: int, rm: int) -> void:
	if int(round(elevator_floor)) != f or absf(elevator_floor - float(f)) > 0.08:
		_ride_to(f)
		return
	for i in requests.size():
		var q: Dictionary = requests[i]
		if int(q["floor"]) == f and int(q["room"]) == rm:
			var want := int(q["item"])
			if tray.has(want):
				tray.erase(want)
				var frac := float(q["patience"]) / maxf(1.0, float(q["patience_max"]))
				var pts := 120 + int(frac * 130.0)
				add_score(pts)
				delivered += 1
				happy_t = 1.1
				happy_room = _room_rect(f, rm).get_center()
				play_sfx("match", 1.1)
				burst(happy_room, col("accent"), 22, 300.0)
				floater(happy_room + Vector2(0, -56) * S, "+" + str(pts) + "  Thank you!", col("accent2"))
				requests.remove_at(i)
				if delivered >= quota:
					finish_game(true, "Shift complete! " + str(delivered) + " happy guests served with " + str(3 - strikes) + " patience to spare. Five stars!")
				else:
					set_hint("Delivered " + str(delivered) + "/" + str(quota) + " — keep going!")
			else:
				wrong_t = 0.6
				play_sfx("hit", 1.1)
				floater(_room_rect(f, rm).get_center() + Vector2(0, -56) * S,
					"Need: " + str(ITEMS[want]["name"]), Color("#ff8a8a"))
				set_hint("That guest wants a " + str(ITEMS[want]["name"]) + " — fetch it from the lobby!")
			return
	play_sfx("click", 0.9)
	floater(_room_rect(f, rm).get_center(), "No order here", Color(1, 1, 1, 0.8))

func game_button(id: String) -> bool:
	if id.begins_with("floor_"):
		_ride_to(int(id.trim_prefix("floor_")))
		return true
	if id.begins_with("room_"):
		var parts := id.trim_prefix("room_").split("_")
		_tap_room(int(parts[0]), int(parts[1]))
		return true
	if id.begins_with("item_"):
		_load_item(int(id.trim_prefix("item_")))
		return true
	if id == "tray_clear":
		if _at_lobby() and not tray.is_empty():
			tray.clear()
			play_sfx("pop", 0.7)
			set_hint("Tray cleared.")
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_0 and k <= KEY_9:
		_ride_to(k - KEY_0)
	elif k == KEY_UP:
		_ride_to(elevator_target + 1)
	elif k == KEY_DOWN:
		_ride_to(elevator_target - 1)
	elif k == KEY_L:
		_ride_to(0)

func game_update(delta: float) -> void:
	elapsed += delta
	bell_t = maxf(0.0, bell_t - delta)
	happy_t = maxf(0.0, happy_t - delta)
	wrong_t = maxf(0.0, wrong_t - delta)
	# elevator movement
	var speed := 1.35 + level * 0.08
	if absf(elevator_floor - float(elevator_target)) > 0.01:
		var dir := signf(float(elevator_target) - elevator_floor)
		elevator_floor += dir * speed * delta
		if (dir > 0.0 and elevator_floor > float(elevator_target)) or (dir < 0.0 and elevator_floor < float(elevator_target)):
			elevator_floor = float(elevator_target)
			play_sfx("coin", 1.9)
			floater(Vector2(W * 0.5, top_y() + 108.0 * S), "Ding! " + _floor_label(elevator_target), col("accent"))
	# guest patience
	var expired: Array = []
	for q in requests:
		q["patience"] = float(q["patience"]) - delta
		if float(q["patience"]) <= 0.0:
			expired.append(q)
	for q in expired:
		requests.erase(q)
		strikes += 1
		add_shake(8.0)
		play_sfx("lose", 1.25)
		var c := _room_rect(int(q["floor"]), int(q["room"])).get_center()
		floater(c + Vector2(0, -56) * S, "Guest gave up! " + str(strikes) + "/3", Color("#ff8a8a"))
		burst(c, Color("#ff4757"), 16, 240.0)
		if strikes >= 3:
			finish_game(false, "Three guests gave up waiting after " + str(delivered) + " deliveries. The manager is not pleased!")
			return
	# new guests arrive
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(3.2, 7.5 - level * 0.7) * rng.randf_range(0.8, 1.25)
		if delivered + requests.size() < quota:
			_spawn_request()

func setup_demo() -> void:
	score = 740
	floors = 6
	delivered = 3
	quota = 8
	strikes = 1
	elevator_floor = 2.0
	elevator_target = 2
	tray = [0, 1]
	requests = [
		{"floor": 2, "room": 1, "item": 0, "patience": 30.0, "patience_max": 44.0, "guest": 1, "shirt": 0},
		{"floor": 4, "room": 0, "item": 3, "patience": 18.0, "patience_max": 44.0, "guest": 3, "shirt": 2},
		{"floor": 5, "room": 2, "item": 1, "patience": 38.0, "patience_max": 44.0, "guest": 0, "shirt": 4},
		{"floor": 3, "room": 2, "item": 4, "patience": 25.0, "patience_max": 44.0, "guest": 4, "shirt": 1},
	]
	happy_t = 0.5
	happy_room = _room_rect(2, 0).get_center()

# ---------- layout ----------
func _building_rect() -> Rect2:
	var x := margin()
	var y := top_y() + 76.0 * S
	var w := W - 2.0 * margin() - 96.0 * S
	var h := bottom_y() - 250.0 * S - y
	return Rect2(x, y, w, h)

func _floor_rect(f: int) -> Rect2:
	var b := _building_rect()
	var fh := b.size.y / float(floors)
	# floor 0 (lobby) at the bottom
	return Rect2(b.position.x, b.position.y + b.size.y - fh * float(f + 1), b.size.x, fh)

func _room_rect(f: int, rm: int) -> Rect2:
	var fr := _floor_rect(f)
	var shaft_w := 92.0 * S
	var rooms_x := fr.position.x + shaft_w + 8.0 * S
	var rooms_w := fr.size.x - shaft_w - 16.0 * S
	var rw := rooms_w / 3.0
	return Rect2(rooms_x + rm * rw + 4.0 * S, fr.position.y + 6.0 * S, rw - 8.0 * S, fr.size.y - 12.0 * S)

func _btn(id: String, rect: Rect2, color: Color) -> void:
	if state == State.PLAY:
		add_button(id, rect, "", color, Color.WHITE, 24.0)
	else:
		rr(rect, color, 16.0 * S, Color(1, 1, 1, 0.3), 1)

# ---------- drawing ----------
func _draw_item(c: Vector2, s: float, idx: int) -> void:
	var it: Dictionary = ITEMS[idx]
	var colr: Color = it["color"]
	match str(it["shape"]):
		"towel":
			rr(Rect2(c + Vector2(-s * 0.85, -s * 0.55), Vector2(s * 1.7, s * 1.1)), colr, s * 0.22)
			rr(Rect2(c + Vector2(-s * 0.85, -s * 0.55), Vector2(s * 1.7, s * 0.34)), colr.lightened(0.35), s * 0.16)
			for i in 3:
				draw_line(c + Vector2(-s * 0.6 + i * s * 0.6, s * 0.12), c + Vector2(-s * 0.6 + i * s * 0.6, s * 0.42), Color(1, 1, 1, 0.75), s * 0.10)
		"tray":
			draw_arc(c + Vector2(0, -s * 0.05), s * 0.72, PI, TAU, 20, Color("#e8eef2"), s * 0.30)
			draw_circle(c + Vector2(0, -s * 0.78), s * 0.13, colr)
			rr(Rect2(c + Vector2(-s * 0.95, s * 0.28), Vector2(s * 1.9, s * 0.20)), Color("#c9d4dd"), s * 0.09)
			draw_circle(c + Vector2(-s * 0.34, -s * 0.32), s * 0.11, Color(1, 1, 1, 0.85))
		"pillow":
			rr(Rect2(c + Vector2(-s * 0.95, -s * 0.6), Vector2(s * 1.9, s * 1.2)), colr, s * 0.42)
			rr(Rect2(c + Vector2(-s * 0.68, -s * 0.36), Vector2(s * 1.36, s * 0.72)), colr.lightened(0.3), s * 0.3)
			draw_circle(c, s * 0.12, colr.darkened(0.18))
		"coffee":
			rr(Rect2(c + Vector2(-s * 0.55, -s * 0.62), Vector2(s * 1.05, s * 1.3)), Color.WHITE, s * 0.16)
			rr(Rect2(c + Vector2(-s * 0.55, -s * 0.18), Vector2(s * 1.05, s * 0.5)), colr, s * 0.08)
			rr(Rect2(c + Vector2(-s * 0.62, -s * 0.82), Vector2(s * 1.19, s * 0.26)), Color("#6e4525"), s * 0.1)
			for i in 2:
				var sx := c.x + (float(i) - 0.5) * s * 0.5
				draw_arc(Vector2(sx, c.y - s * 1.02), s * 0.16, PI * 0.9, PI * 2.1, 10, Color(1, 1, 1, 0.7), s * 0.09)
		"flowers":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.42, s * 0.95), c + Vector2(s * 0.42, s * 0.95), c + Vector2(s * 0.26, s * 0.1), c + Vector2(-s * 0.26, s * 0.1)]), Color("#38b6c9"))
			for o in [Vector2(-0.5, -0.35), Vector2(0.0, -0.62), Vector2(0.5, -0.35), Vector2(-0.25, -0.05), Vector2(0.28, -0.02)]:
				var fc: Vector2 = c + o * s
				for i in 5:
					var a := i * TAU / 5.0
					draw_circle(fc + Vector2(cos(a), sin(a)) * s * 0.17, s * 0.15, colr)
				draw_circle(fc, s * 0.12, Color("#ffd60a"))
			draw_line(c + Vector2(0, s * 0.1), c + Vector2(0, -s * 0.3), Color("#2a9d8f"), s * 0.1)
		"ice":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.72, -s * 0.5), c + Vector2(s * 0.72, -s * 0.5), c + Vector2(s * 0.52, s * 0.8), c + Vector2(-s * 0.52, s * 0.8)]), Color("#aebfd0"))
			draw_arc(c + Vector2(0, -s * 0.5), s * 0.72, PI, TAU, 18, Color("#e8eef2"), s * 0.09)
			for o in [Vector2(-0.36, -0.62), Vector2(0.05, -0.78), Vector2(0.42, -0.6)]:
				rr(Rect2(c + o * s - Vector2(s * 0.19, s * 0.19), Vector2(s * 0.38, s * 0.38)), colr.lightened(0.25), s * 0.08)
			draw_circle(c + Vector2(0, s * 0.18), s * 0.2, colr)

func _draw_guest(c: Vector2, s: float, guest: int, shirt: int, mood: float) -> void:
	# body
	rr(Rect2(c + Vector2(-s * 0.62, s * 0.28), Vector2(s * 1.24, s * 0.95)), SHIRT_COLORS[shirt], s * 0.34)
	rr(Rect2(c + Vector2(-s * 0.2, s * 0.28), Vector2(s * 0.4, s * 0.5)), Color(1, 1, 1, 0.35), s * 0.16)
	# head + hair
	draw_circle(c, s * 0.56, GUEST_COLORS[guest])
	draw_arc(c + Vector2(0, -s * 0.08), s * 0.56, PI * 1.02, PI * 1.98, 18, Color("#3a2a1c"), s * 0.3)
	for ex in [-0.2, 0.2]:
		draw_circle(c + Vector2(ex * s, s * 0.02), s * 0.075, Color("#241a30"))
	if mood > 0.45:
		draw_arc(c + Vector2(0, s * 0.16), s * 0.24, 0.25, PI - 0.25, 12, Color("#8a5a2b"), s * 0.08)
	elif mood > 0.2:
		draw_line(c + Vector2(-s * 0.2, s * 0.34), c + Vector2(s * 0.2, s * 0.34), Color("#8a5a2b"), s * 0.08)
	else:
		draw_arc(c + Vector2(0, s * 0.52), s * 0.22, PI + 0.3, TAU - 0.3, 12, Color("#c0392b"), s * 0.09)
		for ex in [-0.2, 0.2]:
			draw_line(c + Vector2(ex * s - s * 0.14, -s * 0.2), c + Vector2(ex * s + s * 0.14, -s * 0.1), Color("#241a30"), s * 0.07)

func _draw_bellhop(c: Vector2, s: float) -> void:
	rr(Rect2(c + Vector2(-s * 0.55, s * 0.3), Vector2(s * 1.1, s * 0.95)), Color("#c1123b"), s * 0.3)
	for i in 3:
		draw_circle(c + Vector2(0, s * (0.52 + i * 0.26)), s * 0.07, Color("#ffd60a"))
	draw_circle(c, s * 0.5, Color("#f2c49b"))
	rr(Rect2(c + Vector2(-s * 0.42, -s * 0.78), Vector2(s * 0.84, s * 0.4)), Color("#c1123b"), s * 0.14)
	rr(Rect2(c + Vector2(-s * 0.42, -s * 0.48), Vector2(s * 0.84, s * 0.14)), Color("#ffd60a"), s * 0.06)
	for ex in [-0.17, 0.17]:
		draw_circle(c + Vector2(ex * s, -s * 0.02), s * 0.07, Color("#241a30"))
	draw_arc(c + Vector2(0, s * 0.12), s * 0.2, 0.3, PI - 0.3, 10, Color("#8a5a2b"), s * 0.07)
	# arm holding tray
	draw_line(c + Vector2(s * 0.5, s * 0.55), c + Vector2(s * 0.95, s * 0.3), Color("#c1123b"), s * 0.2)
	rr(Rect2(c + Vector2(s * 0.55, s * 0.16), Vector2(s * 0.95, s * 0.12)), Color("#c9d4dd"), s * 0.05)

func draw_emblem(c: Vector2, r: float) -> void:
	# hotel tower
	rr(Rect2(c + Vector2(-r * 0.78, -r * 0.72), Vector2(r * 1.56, r * 1.78)), Color("#2c3e6e"), r * 0.12, Color(1, 1, 1, 0.5), 2)
	rr(Rect2(c + Vector2(-r * 0.92, -r * 0.98), Vector2(r * 1.84, r * 0.34)), col("accent"), r * 0.12)
	text_center("HOTEL", c + Vector2(0, -r * 0.81), r * 0.3, Color("#5d3a17"), r * 1.7)
	for f in 3:
		for rm in 3:
			var wc := c + Vector2((float(rm) - 1.0) * r * 0.48, -r * 0.34 + f * r * 0.42)
			rr(Rect2(wc - Vector2(r * 0.17, r * 0.14), Vector2(r * 0.34, r * 0.28)),
				Color("#ffe27a") if (f + rm) % 2 == 0 else Color("#9fd8f0"), r * 0.05)
	rr(Rect2(c + Vector2(-r * 0.2, r * 0.62), Vector2(r * 0.4, r * 0.44)), Color("#7a4a21"), r * 0.08)
	draw_circle(c + Vector2(r * 0.11, r * 0.85), r * 0.045, Color("#ffd60a"))
	_draw_bellhop(c + Vector2(-r * 0.72, r * 0.62), r * 0.34)
	_draw_item(c + Vector2(r * 0.72, r * 0.5), r * 0.3, 1)
	if bell_t > 0.0:
		draw_arc(c + Vector2(r * 0.72, -r * 0.5), r * 0.2, -0.8, 0.8, 10, col("accent2"), r * 0.06)

func game_draw() -> void:
	hud("SCORE  " + str(score), "SERVED " + str(delivered) + "/" + str(quota))
	var b := _building_rect()
	# roof sign
	rr(Rect2(b.position + Vector2(-6, -34) * S, Vector2(b.size.x + 12.0 * S, 36.0 * S)), col("accent"), 12.0 * S)
	text_center("★ GRAND HOTEL ★", Vector2(b.get_center().x, b.position.y - 16.0 * S), 26.0 * S, Color("#5d3a17"), b.size.x)
	rr(b.grow(5.0 * S), Color("#232c52"), 14.0 * S, Color(1, 1, 1, 0.35), 2)
	# strikes
	for i in 3:
		var sc := Vector2(W - margin() - 36.0 * S, top_y() + 92.0 * S + i * 40.0 * S)
		draw_circle(sc, 15.0 * S, Color("#ff4757") if i < strikes else Color(1, 1, 1, 0.22))
		text_center("✗", sc, 22.0 * S, Color.WHITE, 36.0 * S)
	for f in floors:
		var fr := _floor_rect(f)
		var is_current := int(round(elevator_floor)) == f
		rr(fr, Color("#3d4a80") if f % 2 == 0 else Color("#35426f"), 6.0 * S)
		if is_current:
			rr(fr, Color(1.0, 0.72, 0.05, 0.16), 6.0 * S, col("accent"), 2)
		# elevator shaft
		var shaft := Rect2(fr.position.x + 6.0 * S, fr.position.y + 4.0 * S, 80.0 * S, fr.size.y - 8.0 * S)
		rr(shaft, Color("#141c38"), 8.0 * S, Color(1, 1, 1, 0.25), 1)
		draw_line(shaft.get_center() + Vector2(0, -fr.size.y * 0.5), shaft.get_center() + Vector2(0, fr.size.y * 0.5),
			Color(1, 1, 1, 0.18), 3.0 * S)
		if f == 0:
			# lobby: desk, plant, bell
			var lr := Rect2(fr.position.x + 100.0 * S, fr.position.y + 6.0 * S, fr.size.x - 108.0 * S, fr.size.y - 12.0 * S)
			rr(lr, Color("#5e3a63"), 10.0 * S)
			text_center("LOBBY — tap items below to load tray", Vector2(lr.get_center().x, lr.position.y + 24.0 * S),
				23.0 * S, Color("#ffe9b8"), lr.size.x - 16.0 * S)
			var desk := Rect2(lr.position.x + 26.0 * S, lr.position.y + lr.size.y - 52.0 * S, lr.size.x * 0.52, 44.0 * S)
			rr(desk, Color("#8a5a2b"), 8.0 * S)
			rr(Rect2(desk.position, Vector2(desk.size.x, 12.0 * S)), Color("#c98d4b"), 6.0 * S)
			_draw_guest(desk.get_center() + Vector2(-desk.size.x * 0.28, -34.0 * S), 24.0 * S, 2, 5, 0.9)
			# service bell
			var bell := desk.get_center() + Vector2(desk.size.x * 0.3, -16.0 * S)
			draw_arc(bell, 17.0 * S, PI, TAU, 14, Color("#ffd60a"), 12.0 * S)
			draw_circle(bell + Vector2(0, -20.0 * S), 5.0 * S, Color("#fff3b0"))
			if bell_t > 0.0:
				for i in 3:
					draw_arc(bell, (24.0 + i * 11.0 + sin(time * 14.0) * 3.0) * S, -2.4, -0.7, 12, col("accent2"), 3.0 * S)
			# plant
			var px := lr.position.x + lr.size.x - 44.0 * S
			var py := lr.position.y + lr.size.y - 14.0 * S
			draw_colored_polygon(PackedVector2Array([Vector2(px - 20, py) * Vector2(1, 1) + Vector2(0, 0),
				Vector2(px + 20.0 * S, py), Vector2(px + 13.0 * S, py - 34.0 * S), Vector2(px - 13.0 * S, py - 34.0 * S)]), Color("#c1663e"))
			for i in 5:
				var a := -PI / 2.0 + (float(i) - 2.0) * 0.42
				draw_line(Vector2(px, py - 30.0 * S), Vector2(px + cos(a) * 42.0 * S, py - 30.0 * S + sin(a) * 42.0 * S), Color("#2a9d8f"), 7.0 * S)
		else:
			for rm in 3:
				var rect := _room_rect(f, rm)
				var req: Dictionary = {}
				for q in requests:
					if int(q["floor"]) == f and int(q["room"]) == rm:
						req = q
				var bg := Color("#ffe9b8") if not req.is_empty() else Color("#2c3a66")
				if wrong_t > 0.0 and not req.is_empty() and is_current:
					bg = bg.lerp(Color("#ff8a8a"), wrong_t * 0.7)
				_btn("room_" + str(f) + "_" + str(rm), rect, bg)
				# door frame + number
				rr(Rect2(rect.position + Vector2(7, 7) * S, rect.size - Vector2(14, 14) * S),
					Color(0, 0, 0, 0.10) if not req.is_empty() else Color(1, 1, 1, 0.07), 8.0 * S)
				text_center(str(f) + "0" + str(rm + 1), Vector2(rect.get_center().x, rect.position.y + 18.0 * S),
					20.0 * S, Color("#8a5a2b") if not req.is_empty() else Color(1, 1, 1, 0.5), rect.size.x)
				if req.is_empty():
					# quiet room: bed silhouette
					var bc := rect.get_center() + Vector2(0, 14) * S
					rr(Rect2(bc + Vector2(-38, -4) * S, Vector2(76, 22) * S), Color(1, 1, 1, 0.16), 7.0 * S)
					rr(Rect2(bc + Vector2(-38, -16) * S, Vector2(26, 18) * S), Color(1, 1, 1, 0.28), 6.0 * S)
					text_center("z z", bc + Vector2(16, -26) * S, 20.0 * S, Color(1, 1, 1, 0.45), 60.0 * S)
				else:
					var frac := clampf(float(req["patience"]) / maxf(1.0, float(req["patience_max"])), 0.0, 1.0)
					_draw_guest(rect.get_center() + Vector2(-rect.size.x * 0.24, 8.0 * S),
						minf(30.0 * S, rect.size.y * 0.30), int(req["guest"]), int(req["shirt"]), frac)
					# speech bubble with wanted item
					var bub := rect.get_center() + Vector2(rect.size.x * 0.22, -6.0 * S)
					var bob := sin(time * 4.0 + float(f * 3 + rm)) * 3.0 * S
					draw_circle(bub + Vector2(0, bob), 30.0 * S, Color.WHITE)
					draw_colored_polygon(PackedVector2Array([bub + Vector2(-24, 16) * S + Vector2(0, bob),
						bub + Vector2(-8, 26) * S + Vector2(0, bob), bub + Vector2(-34, 30) * S + Vector2(0, bob)]), Color.WHITE)
					_draw_item(bub + Vector2(0, bob), 19.0 * S, int(req["item"]))
					if tray.has(int(req["item"])):
						draw_arc(bub + Vector2(0, bob), 33.0 * S, 0, TAU, 24, Color("#2ee66b"), 4.0 * S)
					# patience bar
					var pb := Rect2(rect.position.x + 9.0 * S, rect.position.y + rect.size.y - 17.0 * S, rect.size.x - 18.0 * S, 10.0 * S)
					rr(pb, Color(0, 0, 0, 0.35), 5.0 * S)
					rr(Rect2(pb.position, Vector2(pb.size.x * frac, pb.size.y)),
						Color("#2ee66b") if frac > 0.45 else (Color("#ffb703") if frac > 0.22 else Color("#ff4757")), 5.0 * S)
		# floor button column
		var fb := Rect2(b.position.x + b.size.x + 14.0 * S, fr.position.y + 4.0 * S, 66.0 * S, fr.size.y - 8.0 * S)
		var fb_col := col("accent") if f == elevator_target else Color(1, 1, 1, 0.16)
		_btn("floor_" + str(f), fb, fb_col)
		text_center("L" if f == 0 else str(f), fb.get_center() + Vector2(0, -8) * S, 32.0 * S,
			Color("#5d3a17") if f == elevator_target else Color.WHITE, fb.size.x)
		if f > 0:
			var waiting := 0
			for q in requests:
				if int(q["floor"]) == f:
					waiting += 1
			if waiting > 0:
				draw_circle(fb.position + Vector2(fb.size.x - 4.0 * S, 4.0 * S), 13.0 * S, Color("#ff4757"))
				text_center(str(waiting), fb.position + Vector2(fb.size.x - 4.0 * S, 4.0 * S), 20.0 * S, Color.WHITE, 30.0 * S)
	# elevator car (drawn over shaft at fractional floor)
	var fr0 := _floor_rect(0)
	var fh := fr0.size.y
	var car_y := fr0.position.y + 4.0 * S - elevator_floor * fh
	var car := Rect2(b.position.x + 9.0 * S, car_y, 74.0 * S, fh - 8.0 * S)
	rr(car, Color("#c1123b"), 10.0 * S, Color("#ffd60a"), 3)
	rr(Rect2(car.position + Vector2(6, 6) * S, Vector2(car.size.x - 12.0 * S, 22.0 * S)), Color("#7a0c28"), 6.0 * S)
	var arrow := "▲" if elevator_target > elevator_floor + 0.05 else ("▼" if elevator_target < elevator_floor - 0.05 else "●")
	text_center(arrow + " " + ("L" if elevator_target == 0 else str(elevator_target)),
		Vector2(car.get_center().x, car.position.y + 17.0 * S), 20.0 * S, Color("#ffd60a"), car.size.x)
	_draw_bellhop(Vector2(car.get_center().x - 8.0 * S, car.position.y + car.size.y * 0.58), minf(26.0 * S, fh * 0.24))
	for i in tray.size():
		_draw_item(car.position + Vector2(52.0 * S, car.size.y * 0.42 + float(i) * 20.0 * S), 11.0 * S, int(tray[i]))
	if happy_t > 0.0:
		for i in 4:
			var hp := happy_room + Vector2((float(i) - 1.5) * 26.0 * S, -44.0 * S - (1.1 - happy_t) * 40.0 * S)
			draw_circle(hp + Vector2(-6, 0) * S, 7.0 * S, Color(1, 0.35, 0.5, happy_t))
			draw_circle(hp + Vector2(6, 0) * S, 7.0 * S, Color(1, 0.35, 0.5, happy_t))
			draw_colored_polygon(PackedVector2Array([hp + Vector2(-12, 2) * S, hp + Vector2(12, 2) * S, hp + Vector2(0, 18) * S]),
				Color(1, 0.35, 0.5, happy_t))
	# tray + item load row
	var tray_y := bottom_y() - 232.0 * S
	rr(Rect2(margin(), tray_y, W - 2.0 * margin(), 58.0 * S), Color(0, 0, 0, 0.35), 16.0 * S, Color(1, 1, 1, 0.25), 1)
	text_left("TRAY", Vector2(margin() + 18.0 * S, tray_y + 29.0 * S), 25.0 * S, Color.WHITE)
	for i in 3:
		var slot := Rect2(margin() + 104.0 * S + i * 72.0 * S, tray_y + 7.0 * S, 64.0 * S, 44.0 * S)
		rr(slot, Color(1, 1, 1, 0.14), 12.0 * S, Color(1, 1, 1, 0.3), 1)
		if i < tray.size():
			_draw_item(slot.get_center(), 17.0 * S, int(tray[i]))
	if state == State.PLAY:
		add_button("tray_clear", Rect2(W - margin() - 128.0 * S, tray_y + 7.0 * S, 112.0 * S, 44.0 * S),
			"CLEAR", Color(1, 1, 1, 0.18), Color.WHITE, 22.0)
	var items_y := tray_y + 70.0 * S
	var iw := (W - 2.0 * margin() - 5.0 * 10.0 * S) / 6.0
	for i in ITEMS.size():
		var rect := Rect2(margin() + i * (iw + 10.0 * S), items_y, iw, 104.0 * S)
		var needed := 0
		for q in requests:
			if int(q["item"]) == i:
				needed += 1
		var bg := Color(ITEMS[i]["color"], 0.85) if _at_lobby() else Color(ITEMS[i]["color"], 0.35)
		_btn("item_" + str(i), rect, bg)
		_draw_item(rect.get_center() + Vector2(0, -16) * S, 24.0 * S, i)
		text_center(str(ITEMS[i]["name"]), rect.get_center() + Vector2(0, 34) * S, 19.0 * S, Color.WHITE, rect.size.x + 14.0 * S)
		if needed > 0:
			draw_circle(rect.position + Vector2(rect.size.x - 2.0 * S, 2.0 * S), 15.0 * S, Color("#ff4757"))
			text_center(str(needed), rect.position + Vector2(rect.size.x - 2.0 * S, 2.0 * S), 21.0 * S, Color.WHITE, 34.0 * S)
