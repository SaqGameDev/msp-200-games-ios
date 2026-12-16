extends "res://scripts/framework.gd"
# Hair Salon Makeover — match each client's requested length, colour, style and accessory.

const LENGTHS := ["SHORT", "MEDIUM", "LONG"]
const STYLES := ["STRAIGHT", "CURLY", "BRAID", "BUN"]
const ACCESSORIES := ["NONE", "BOW", "FLOWER", "STAR CLIP"]
const COLOR_NAMES := ["BROWN", "BLACK", "BLONDE", "RED", "PINK", "TEAL"]
const HAIR_COLORS := [Color("#7a4a2b"), Color("#2b2320"), Color("#f2c14e"), Color("#c0392b"), Color("#ff6b9d"), Color("#14b8a6")]
const NAMES := ["Mia", "Zoe", "Ava", "Lily", "Ruby", "Nora", "Ivy", "Ella", "Maya", "Sofia", "Chloe", "Amara"]
const SKIN := [Color("#f6cfae"), Color("#e8b088"), Color("#c68642"), Color("#8d5524"), Color("#ffdbac"), Color("#a9714b")]
const TOP_COLORS := [Color("#ff6b9d"), Color("#4dabf7"), Color("#69db7c"), Color("#ffd43b"), Color("#b197fc"), Color("#ffa94d")]

var total_score: int = 0
var finished: bool = false
var clients_done: int = 0
var clients_needed: int = 3
var hearts: int = 3
var stars_total: int = 0
var active_count: int = 2
var client_name: String = "Mia"
var skin_idx: int = 0
var top_idx: int = 0
var want: Array = [0, 0, -1, -1] # length, colour, style, accessory (-1 = any)
var have: Array = [1, 0, 0, 0]
var patience: float = 45.0
var patience_max: float = 45.0
var celebrate: float = 0.0
var snip_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Hair Salon Makeover",
		"tagline": "Cut, colour and style every client to perfection!",
		"howto": "Read the client card, then tap the tool rows to change hair length, colour, style and accessory until they match the request exactly.\n\nPress DONE, CLIENT! when you think it matches. A perfect match earns stars and points — faster work earns more. A wrong guess costs patience, and if patience runs out the client leaves and you lose a heart.\n\nServe every client in the queue to clear the level. Later levels add more clients, more requested details and less patience. Keys 1-4 cycle the tool rows, Enter submits.",
		"seed": 4616, "sfx_base": 587.3,
		"music_notes": [587.3, 739.99, 880.0, 739.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#3b1d4e"), "bg_bottom": Color("#7a2e6d"), "accent": Color("#ff6b9d"), "accent2": Color("#ffd43b"), "panel": Color("#4e2560")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#ffe3ee"))
	_draw_hair(c + Vector2(0, -r * 0.12), r * 0.72, 2, 4, 1, 1)
	_ellipse(c + Vector2(0, -r * 0.05), r * 0.42, r * 0.5, Color("#f6cfae"))
	_draw_face(c + Vector2(0, -r * 0.05), r * 0.42, true)
	_draw_accessory(c + Vector2(r * 0.42, -r * 0.62), r * 0.3, 1)
	# scissors
	var sp := c + Vector2(r * 0.72, r * 0.62)
	draw_line(sp + Vector2(-r * 0.3, -r * 0.34), sp + Vector2(r * 0.18, r * 0.12), Color("#dfe6ee"), r * 0.09)
	draw_line(sp + Vector2(-r * 0.3, r * 0.1), sp + Vector2(r * 0.18, -r * 0.2), Color("#dfe6ee"), r * 0.09)
	draw_arc(sp + Vector2(r * 0.3, r * 0.22), r * 0.16, 0, TAU, 20, col("accent"), r * 0.07)
	draw_arc(sp + Vector2(r * 0.34, -r * 0.3), r * 0.16, 0, TAU, 20, col("accent"), r * 0.07)

func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 36:
		var a := float(i) * TAU / 36.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	finished = false
	clients_done = 0
	clients_needed = mini(3 + level - 1, 7)
	hearts = 3
	stars_total = 0
	active_count = clampi(1 + level, 2, 4)
	celebrate = 0.0
	_new_client()
	set_hint("Match the client card, then press DONE!")

func setup_demo() -> void:
	total_score = 720
	score = 720
	clients_done = 2
	clients_needed = 4
	active_count = 4
	hearts = 3
	stars_total = 6
	client_name = "Ruby"
	skin_idx = 1
	top_idx = 4
	want = [2, 4, 1, 1]
	have = [2, 4, 1, 2]
	patience_max = 40.0
	patience = 29.0
	celebrate = 0.0

func _new_client() -> void:
	client_name = NAMES[rng.randi_range(0, NAMES.size() - 1)]
	skin_idx = rng.randi_range(0, SKIN.size() - 1)
	top_idx = rng.randi_range(0, TOP_COLORS.size() - 1)
	var counts := [LENGTHS.size(), COLOR_NAMES.size(), STYLES.size(), ACCESSORIES.size()]
	want = [-1, -1, -1, -1]
	have = [0, 0, 0, 0]
	for i in 4:
		have[i] = rng.randi_range(0, int(counts[i]) - 1)
		if i < active_count:
			want[i] = rng.randi_range(0, int(counts[i]) - 1)
	# Never start already perfect: nudge one requested attribute away.
	if _matches() >= active_count:
		have[0] = (int(want[0]) + 1) % LENGTHS.size()
	patience_max = maxf(26.0, 48.0 - float(level) * 3.0)
	patience = patience_max

func _matches() -> int:
	var n := 0
	for i in 4:
		if int(want[i]) >= 0 and int(have[i]) == int(want[i]):
			n += 1
	return n

func game_update(delta: float) -> void:
	if finished:
		return
	if snip_t > 0.0:
		snip_t -= delta
	if celebrate > 0.0:
		celebrate -= delta
		if celebrate <= 0.0:
			_next_client()
		return
	patience -= delta
	if patience <= 0.0:
		hearts -= 1
		add_shake(10.0)
		play_sfx("lose", 0.85)
		if hearts <= 0:
			finished = true
			finish_game(false, "Too many clients walked out of the salon. Match the card quickly — the tools only take a tap each!", "Salon Closed")
		else:
			set_hint(client_name + " left unhappy! " + str(hearts) + " hearts left.")
			_new_client()

func _next_client() -> void:
	if clients_done >= clients_needed:
		finished = true
		var bonus := hearts * 100
		total_score += bonus
		score = total_score
		finish_game(true, "Every client left glowing with " + str(stars_total) + " stars earned (+" + str(bonus) + " heart bonus). The salon is fully booked!", "Five-Star Salon!")
	else:
		_new_client()
		set_hint("Next client: " + client_name + " wants a new look!")

func _submit() -> void:
	if finished or celebrate > 0.0:
		return
	var m := _matches()
	if m >= active_count:
		var frac := clampf(patience / patience_max, 0.0, 1.0)
		var stars := 3 if frac > 0.45 else (2 if frac > 0.2 else 1)
		stars_total += stars
		clients_done += 1
		var gain := 150 + stars * 50 + int(patience) * 4
		total_score += gain
		score = total_score
		celebrate = 1.4
		play_sfx("coin", 1.15)
		burst(Vector2(W / 2.0, H * 0.36), col("accent2"), 26, 320.0)
		burst(Vector2(W / 2.0, H * 0.36), col("accent"), 18, 240.0)
		floater(Vector2(W / 2.0, H * 0.3), "+" + str(gain), col("accent2"))
		set_hint(client_name + " loves it! " + str(stars) + " stars!")
	else:
		patience = maxf(1.0, patience - 5.0)
		add_shake(7.0)
		play_sfx("hit", 0.9)
		set_hint(str(m) + " of " + str(active_count) + " details match — check the card! (-5s)")

func _set_attr(row: int, idx: int) -> void:
	if finished or celebrate > 0.0:
		return
	if int(have[row]) == idx:
		return
	have[row] = idx
	snip_t = 0.35
	match row:
		0:
			play_sfx("shoot", 1.5)
		1:
			play_sfx("splash", 1.3)
		2:
			play_sfx("pop", 1.2)
		_:
			play_sfx("coin", 1.3)
	burst(Vector2(W / 2.0 + rng.randf_range(-90.0, 90.0) * S, H * 0.34), HAIR_COLORS[int(have[1])], 10, 170.0)

func game_button(id: String) -> bool:
	if id == "submit":
		_submit()
		return true
	if id.begins_with("attr_"):
		var parts := id.split("_")
		if parts.size() == 3:
			_set_attr(int(parts[1]), int(parts[2]))
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	var counts := [LENGTHS.size(), COLOR_NAMES.size(), STYLES.size(), ACCESSORIES.size()]
	match keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			var row := keycode - KEY_1
			_set_attr(row, (int(have[row]) + 1) % int(counts[row]))
		KEY_ENTER, KEY_SPACE:
			_submit()

# ---------- drawing ----------
func _draw_face(c: Vector2, r: float, happy: bool) -> void:
	var eye_y := c.y - r * 0.12
	for sx in [-1.0, 1.0]:
		var e := Vector2(c.x + sx * r * 0.38, eye_y)
		if happy:
			draw_arc(e, r * 0.16, PI * 1.08, PI * 1.92, 14, Color("#33231d"), maxf(3.0, r * 0.07))
		else:
			draw_circle(e, r * 0.1, Color("#33231d"))
			draw_circle(e + Vector2(r * 0.035, -r * 0.035), r * 0.035, Color.WHITE)
		draw_circle(Vector2(c.x + sx * r * 0.62, c.y + r * 0.28), r * 0.17, Color(1, 0.55, 0.65, 0.55))
	draw_arc(c + Vector2(0, r * 0.3), r * 0.3, PI * 0.15, PI * 0.85, 18, Color("#b23a5e"), maxf(3.0, r * 0.08))

func _draw_accessory(p: Vector2, r: float, kind: int) -> void:
	match kind:
		1: # bow
			for sx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p, p + Vector2(sx * r * 1.1, -r * 0.62), p + Vector2(sx * r * 1.1, r * 0.62)]), col("accent"))
			draw_circle(p, r * 0.34, col("accent2"))
		2: # flower
			for i in 6:
				var a := float(i) * TAU / 6.0
				draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.55, r * 0.42, Color("#ff8fab"))
			draw_circle(p, r * 0.36, col("accent2"))
		3: # star clip
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + float(i) * PI / 5.0
				var rad := r * (1.0 if i % 2 == 0 else 0.45)
				pts.append(p + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, col("accent2"))

func _draw_hair(c: Vector2, r: float, length: int, color_idx: int, style: int, accessory: int) -> void:
	# c = face centre, r = face radius. Back hair first.
	var hc: Color = HAIR_COLORS[color_idx]
	var drop: float = [0.55, 1.25, 2.05][length] * r
	if style == 3: # bun
		draw_circle(c + Vector2(0, -r * 1.18), r * 0.52, hc)
		draw_circle(c + Vector2(-r * 0.16, -r * 1.34), r * 0.18, hc.lightened(0.25))
		drop = minf(drop, r * 0.8)
	# back panel
	rr(Rect2(c + Vector2(-r * 1.12, -r * 1.02), Vector2(r * 2.24, drop + r * 1.02)), hc, r * 0.85)
	_ellipse(c + Vector2(0, -r * 0.72), r * 1.08, r * 0.72, hc)
	if style == 1: # curly puffs around the sides and top
		for i in 9:
			var a := PI * (0.95 + float(i) * 0.14)
			var p := c + Vector2(cos(a) * r * 1.02, sin(a) * r * 0.78 - r * 0.28)
			draw_circle(p, r * 0.34, hc.lightened(0.06 * float(i % 3)))
		for side in [-1.0, 1.0]:
			var rows := 2 + length * 2
			for i in rows:
				draw_circle(c + Vector2(side * r * 1.05, -r * 0.1 + float(i) * r * 0.44), r * 0.36, hc)
	elif style == 2: # braid down one side
		var segs := 3 + length * 2
		for i in segs:
			var p := c + Vector2(r * 1.02 + (r * 0.12 if i % 2 == 0 else -r * 0.05), r * 0.05 + float(i) * r * 0.4)
			_ellipse(p, r * 0.3, r * 0.24, hc.lightened(0.1) if i % 2 == 0 else hc.darkened(0.08))
		draw_circle(c + Vector2(r * 1.0, r * 0.1 + float(segs) * r * 0.4), r * 0.14, col("accent"))
	elif style == 0: # straight shine streaks
		for sx: float in [-0.72, -0.4, 0.4, 0.72]:
			draw_line(c + Vector2(sx * r, -r * 0.75), c + Vector2(sx * r, drop * 0.92), hc.lightened(0.22), maxf(3.0, r * 0.09))
	# fringe sweep
	_ellipse(c + Vector2(-r * 0.22, -r * 0.82), r * 0.82, r * 0.42, hc.lightened(0.08))
	if accessory > 0:
		_draw_accessory(c + Vector2(r * 0.78, -r * 0.92), r * 0.34, accessory)

func _request_text(row: int) -> String:
	if int(want[row]) < 0:
		return "ANY"
	match row:
		0:
			return LENGTHS[int(want[row])]
		1:
			return COLOR_NAMES[int(want[row])]
		2:
			return STYLES[int(want[row])]
		_:
			return ACCESSORIES[int(want[row])]

func game_draw() -> void:
	# Salon backdrop: wall panels, mirror bulbs, shelf bottles.
	for i in 6:
		var x := W * float(i) / 6.0
		draw_rect(Rect2(x, 0, W / 6.0, H), Color(1, 1, 1, 0.035) if i % 2 == 0 else Color(0, 0, 0, 0.05))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# hearts + queue
	for i in 3:
		var hp := Vector2(W - margin() - 150.0 * S + float(i) * 46.0 * S, top_y() + 27.0 * S)
		var hc := Color("#ff4757") if i < hearts else Color(1, 1, 1, 0.2)
		draw_circle(hp + Vector2(-9, -5) * S, 11.0 * S, hc)
		draw_circle(hp + Vector2(9, -5) * S, 11.0 * S, hc)
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-19, 0) * S, hp + Vector2(19, 0) * S, hp + Vector2(0, 24) * S]), hc)
	# Client request card
	var card := Rect2(margin(), top_y() + 78.0 * S, W - 2.0 * margin(), 158.0 * S)
	rr(card, Color(col("panel"), 0.97), 24.0 * S, col("accent"), 3)
	text_left(client_name.to_upper() + " WANTS:", card.position + Vector2(28, 40) * S, 32.0 * S, Color.WHITE)
	text_right("CLIENT " + str(mini(clients_done + 1, clients_needed)) + "/" + str(clients_needed), Vector2(card.end.x - 28.0 * S, card.position.y + 40.0 * S), 28.0 * S, col("accent2"))
	var labels := ["Length", "Colour", "Style", "Extra"]
	for i in 4:
		var x := card.position.x + 28.0 * S + float(i) * (card.size.x - 56.0 * S) / 4.0
		var ok: bool = int(want[i]) >= 0 and int(have[i]) == int(want[i])
		text_left(labels[i], Vector2(x, card.position.y + 86.0 * S), 24.0 * S, Color(1, 1, 1, 0.7))
		var val := _request_text(i)
		if i == 1 and int(want[i]) >= 0:
			draw_circle(Vector2(x + 14.0 * S, card.position.y + 124.0 * S), 14.0 * S, HAIR_COLORS[int(want[i])])
			text_left(val, Vector2(x + 36.0 * S, card.position.y + 124.0 * S), 25.0 * S, Color("#7bf1a8") if ok else Color.WHITE)
		else:
			text_left(val, Vector2(x, card.position.y + 124.0 * S), 25.0 * S, Color("#7bf1a8") if ok else Color.WHITE)
	# patience bar
	var pbar := Rect2(card.position + Vector2(28, 140) * S, Vector2(card.size.x - 56.0 * S, 12.0 * S))
	rr(pbar, Color(0, 0, 0, 0.4), 6.0 * S)
	var frac := clampf(patience / patience_max, 0.0, 1.0)
	var pcol := Color("#7bf1a8") if frac > 0.45 else (col("accent2") if frac > 0.22 else Color("#ff4757"))
	rr(Rect2(pbar.position, Vector2(pbar.size.x * frac, pbar.size.y)), pcol, 6.0 * S)
	# Mirror + client
	var scene_y := card.end.y + 14.0 * S
	var scene_h := H * 0.315
	var cx := W / 2.0
	var mirror := Rect2(cx - 215.0 * S, scene_y, 430.0 * S, scene_h)
	rr(mirror, Color("#ffe3ee"), 90.0 * S, col("accent2"), 5)
	rr(mirror.grow(-16.0 * S), Color("#bde8f5"), 78.0 * S)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var bp := mirror.get_center() + Vector2(cos(a) * mirror.size.x * 0.5, sin(a) * mirror.size.y * 0.5)
		var glow := 0.65 + 0.35 * sin(time * 4.0 + float(i) * 1.3)
		draw_circle(bp, 13.0 * S, Color(1, 0.85, 0.35, 0.35 * glow))
		draw_circle(bp, 8.0 * S, Color(1, 0.92, 0.55, glow))
	# shelf bottles either side
	for side in [-1.0, 1.0]:
		var sx: float = cx + float(side) * 300.0 * S
		rr(Rect2(sx - 62.0 * S, scene_y + scene_h * 0.62, 124.0 * S, 12.0 * S), Color("#5a3566"), 6.0 * S)
		for i in 3:
			var bx := sx - 40.0 * S + float(i) * 40.0 * S
			var bc: Color = [Color("#ff6b9d"), Color("#4dabf7"), Color("#ffd43b")][i]
			rr(Rect2(bx - 13.0 * S, scene_y + scene_h * 0.62 - 62.0 * S, 26.0 * S, 62.0 * S), bc, 8.0 * S)
			rr(Rect2(bx - 7.0 * S, scene_y + scene_h * 0.62 - 78.0 * S, 14.0 * S, 18.0 * S), Color.WHITE, 4.0 * S)
	# chair + cape + client
	var face_c := Vector2(cx, scene_y + scene_h * 0.42)
	var face_r := 92.0 * S
	rr(Rect2(cx - 150.0 * S, scene_y + scene_h - 58.0 * S, 300.0 * S, 58.0 * S), Color("#8e2a5c"), 24.0 * S)
	draw_colored_polygon(PackedVector2Array([face_c + Vector2(-118, 250) * S, face_c + Vector2(118, 250) * S, face_c + Vector2(62, 78) * S, face_c + Vector2(-62, 78) * S]), TOP_COLORS[top_idx])
	_draw_hair(face_c, face_r, int(have[0]), int(have[1]), int(have[2]), int(have[3]))
	_ellipse(face_c, face_r * 0.78, face_r * 0.92, SKIN[skin_idx])
	# fringe over forehead + side locks over cheeks
	_ellipse(face_c + Vector2(-face_r * 0.18, -face_r * 0.78), face_r * 0.72, face_r * 0.36, HAIR_COLORS[int(have[1])].lightened(0.08))
	_draw_face(face_c + Vector2(0, face_r * 0.08), face_r * 0.8, celebrate > 0.0)
	if int(have[3]) > 0:
		_draw_accessory(face_c + Vector2(face_r * 0.72, -face_r * 0.88), face_r * 0.3, int(have[3]))
	if snip_t > 0.0:
		text_center("SNIP!", face_c + Vector2(face_r * 1.3, -face_r * 0.4), 34.0 * S, Color.WHITE, 120.0 * S)
	if celebrate > 0.0:
		for i in 3:
			text_center("★", Vector2(cx - 70.0 * S + float(i) * 70.0 * S, scene_y + 44.0 * S + sin(time * 8.0 + float(i)) * 6.0 * S), 52.0 * S, col("accent2"), 80.0 * S)
	# Tool rows
	var rows := [LENGTHS, COLOR_NAMES, STYLES, ACCESSORIES]
	var row_names := ["CUT", "DYE", "STYLE", "EXTRA"]
	var ty := scene_y + scene_h + 16.0 * S
	var row_h := 76.0 * S
	for row in 4:
		var opts: Array = rows[row]
		var inactive: bool = row >= active_count
		text_left(row_names[row], Vector2(margin(), ty + row_h * 0.5), 25.0 * S, Color(1, 1, 1, 0.45) if inactive else Color.WHITE)
		var x0 := margin() + 104.0 * S
		var avail := W - margin() - x0
		var gap := 10.0 * S
		var bw := (avail - gap * float(opts.size() - 1)) / float(opts.size())
		for i in opts.size():
			var rect := Rect2(x0 + float(i) * (bw + gap), ty, bw, row_h)
			var selected: bool = int(have[row]) == i
			var base := col("accent") if selected else Color(col("panel"), 0.95)
			if inactive and not selected:
				base = Color(col("panel"), 0.55)
			add_button("attr_" + str(row) + "_" + str(i), rect, "" if row == 1 else str(opts[i]), base, Color.WHITE, 21.0 if opts.size() > 3 else 24.0)
			if selected:
				rr(rect.grow(4.0 * S), Color(0, 0, 0, 0), 22.0 * S, col("accent2"), 4)
			if row == 1:
				draw_circle(rect.get_center() + Vector2(0, -12) * S, 20.0 * S, HAIR_COLORS[i])
				draw_circle(rect.get_center() + Vector2(-7, -19) * S, 7.0 * S, Color(1, 1, 1, 0.55))
				text_center(str(opts[i]), rect.get_center() + Vector2(0, 24) * S, 19.0 * S, Color.WHITE, rect.size.x)
		ty += row_h + 10.0 * S
	var submit_rect := Rect2(margin() + 90.0 * S, ty + 2.0 * S, W - 2.0 * margin() - 180.0 * S, 78.0 * S)
	add_button("submit", submit_rect, "DONE, CLIENT!  ✓", Color("#2e9e4f") if _matches() >= active_count else col("accent"), Color.WHITE, 34.0)
