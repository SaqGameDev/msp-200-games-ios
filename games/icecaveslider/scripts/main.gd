extends "res://scripts/framework.gd"
# Ice Cave Slider — slide a penguin across a frozen cave, gather every fish, dive home.

const COLS := 7
const ROWS := 9
const LAYOUTS := [
	["#######", "#P..F.#", "#..#..#", "#.S..F#", "#..#..#", "#F..C.#", "#...E.#", "#...S.#", "#######"],
	["#######", "#P.#F.#", "#..#..#", "#F.S..#", "#.##.C#", "#....F#", "#.C#..#", "#..S.E#", "#######"],
	["#######", "#..F.P#", "#.##..#", "#F..S.#", "#..#C.#", "#.S..F#", "#..##.#", "#E..F.#", "#######"],
	["#######", "#P..#.#", "#..#FS#", "#.CS..#", "#F.##.#", "#S...F#", "#.##..#", "#..S.E#", "#######"],
	["#######", "#F..#P#", "#.#...#", "#..S#F#", "#.C...#", "#..##.#", "#F..S.#", "#.E...#", "#######"],
	["#######", "#P#..F#", "#..C#.#", "#.#...#", "#F.S#C#", "#.....#", "#C..F.#", "#S.#.E#", "#######"],
]
const PARS := [10, 11, 10, 10, 9, 15]

var grid: Array = []
var peng: Vector2i = Vector2i(1, 1)
var peng_px: Vector2 = Vector2.ZERO
var slide_path: Array = []
var sliding: bool = false
var slide_t: float = 0.0
var fish_left: int = 0
var fish_total: int = 0
var moves: int = 0
var par: int = 10
var broken: Dictionary = {}
var eaten: Dictionary = {}
var history: Array = []
var won_pending: bool = false
var facing: float = 1.0
var press_pos: Vector2 = Vector2.ZERO
var press_active: bool = false
var trail: Array = []

func config() -> Dictionary:
	return {
		"title": "Ice Cave Slider",
		"tagline": "Slide the penguin, snag every fish, dive home!",
		"howto": "Swipe (or tap an arrow key) and the penguin slides across the ice until a rock, wall or snowdrift stops it. Plan the bounce — there is no steering mid-slide!\n\nSlide over every fish, then slide through the glowing exit hole to finish. Cracked ice shatters behind you and becomes a hole you cannot cross.\n\nBeat the move limit shown at the top. UNDO takes back your last slide, RESET restarts the cave.",
		"seed": 8616, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 783.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#0b2a4a"), "bg_bottom": Color("#155e8a"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#0a2038")},
		"over_demo": "The penguin ran out of slides in the ice cave.",
	}

func cell() -> float:
	return minf((W - 2.0 * margin()) / COLS, 88.0 * S)

func origin() -> Vector2:
	var c := cell()
	return Vector2(W * 0.5 - c * COLS * 0.5, top_y() + 138.0 * S)

func cell_center(g: Vector2i) -> Vector2:
	var c := cell()
	return origin() + Vector2((float(g.x) + 0.5) * c, (float(g.y) + 0.5) * c)

func key_of(g: Vector2i) -> String:
	return str(g.x) + "," + str(g.y)

func tile_at(g: Vector2i) -> String:
	if g.x < 0 or g.y < 0 or g.x >= COLS or g.y >= ROWS:
		return "#"
	return str(grid[g.y])[g.x]

func game_start() -> void:
	var idx := (level - 1) % LAYOUTS.size()
	grid = LAYOUTS[idx]
	var tighten := mini(2, (level - 1) / LAYOUTS.size())
	par = int(PARS[idx]) - tighten
	moves = 0
	broken.clear()
	eaten.clear()
	history.clear()
	slide_path.clear()
	sliding = false
	won_pending = false
	trail.clear()
	fish_total = 0
	for y in ROWS:
		for x in COLS:
			var ch := str(grid[y])[x]
			if ch == "P":
				peng = Vector2i(x, y)
			elif ch == "F":
				fish_total += 1
	fish_left = fish_total
	peng_px = cell_center(peng)
	facing = 1.0
	set_hint("Swipe to slide — collect every fish!")

func _snapshot() -> Dictionary:
	return {"peng": peng, "broken": broken.duplicate(), "eaten": eaten.duplicate(),
		"fish_left": fish_left, "moves": moves, "score": score}

func try_slide(dir: Vector2i) -> void:
	if sliding or won_pending:
		return
	# Simulate the whole slide first so animation and rules agree.
	var pos := peng
	var path: Array = []
	var new_broken := broken.duplicate()
	var new_eaten := eaten.duplicate()
	var left := fish_left
	var win := false
	while true:
		var nxt := pos + dir
		var ch := tile_at(nxt)
		if ch == "#" or new_broken.has(key_of(nxt)):
			break
		if tile_at(pos) == "C":
			new_broken[key_of(pos)] = true
		pos = nxt
		path.append(pos)
		if ch == "F" and not new_eaten.has(key_of(pos)):
			new_eaten[key_of(pos)] = true
			left -= 1
		if ch == "E" and left <= 0:
			win = true
			break
		if ch == "S":
			break
	if path.is_empty():
		play_sfx("hit", 0.8)
		add_shake(3.0)
		floater(peng_px + Vector2(0, -56) * S, "Blocked!", Color(1, 1, 1, 0.9))
		return
	history.append(_snapshot())
	broken = new_broken
	eaten = new_eaten
	fish_left = left
	moves += 1
	if dir.x != 0:
		facing = float(dir.x)
	slide_path = path
	slide_t = 0.0
	sliding = true
	won_pending = win
	play_sfx("splash", 1.5)

func _finish_slide() -> void:
	sliding = false
	peng = slide_path[slide_path.size() - 1]
	peng_px = cell_center(peng)
	slide_path.clear()
	# Fish points for anything newly eaten is awarded here for a clean pop.
	var gained := 0
	for k in eaten.keys():
		gained += 1
	var target := gained * 120
	if target > score:
		add_score(target - score)
		play_sfx("coin")
		burst(peng_px, col("accent2"), 14, 240.0)
		floater(peng_px + Vector2(0, -58) * S, "Fish! " + str(gained) + "/" + str(fish_total), col("accent2"))
	if won_pending:
		var bonus := maxi(0, (par - moves) * 60) + 200
		add_score(bonus)
		burst(peng_px, col("accent"), 30, 340.0)
		play_sfx("splash", 0.9)
		finish_game(true, "Every fish gathered and home in " + str(moves) + " slides (limit " + str(par) + "). Splash bonus +" + str(bonus) + "!")
		return
	if fish_left <= 0:
		set_hint("All fish! Slide through the exit hole!")
	if moves >= par:
		finish_game(false, "Out of slides with " + str(fish_left) + " fish still frozen in the cave. UNDO and plan the bounces!")

func game_update(delta: float) -> void:
	if sliding and not slide_path.is_empty():
		slide_t += delta * 7.5
		var idx := int(slide_t)
		if idx >= slide_path.size():
			_finish_slide()
		else:
			var from: Vector2 = cell_center(peng) if idx == 0 else cell_center(slide_path[idx - 1])
			var to: Vector2 = cell_center(slide_path[idx])
			peng_px = from.lerp(to, slide_t - float(idx))
			if rng.randf() < 0.55:
				trail.append({"p": peng_px + Vector2(rng.randf_range(-14, 14), 26) * S, "t": 0.0})
	var dead: Array = []
	for tr in trail:
		tr["t"] = float(tr["t"]) + delta
		if float(tr["t"]) > 0.7:
			dead.append(tr)
	for tr in dead:
		trail.erase(tr)

func game_press(p: Vector2) -> void:
	press_pos = p
	press_active = true

func game_release(p: Vector2) -> void:
	if not press_active:
		return
	press_active = false
	var d := p - press_pos
	if d.length() < 34.0 * S:
		return
	if absf(d.x) > absf(d.y):
		try_slide(Vector2i(1 if d.x > 0.0 else -1, 0))
	else:
		try_slide(Vector2i(0, 1 if d.y > 0.0 else -1))

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: try_slide(Vector2i(-1, 0))
		KEY_RIGHT, KEY_D: try_slide(Vector2i(1, 0))
		KEY_UP, KEY_W: try_slide(Vector2i(0, -1))
		KEY_DOWN, KEY_S: try_slide(Vector2i(0, 1))
		KEY_U, KEY_Z: _undo()

func _undo() -> void:
	if sliding or history.is_empty():
		return
	var s: Dictionary = history.pop_back()
	peng = s["peng"]
	broken = s["broken"]
	eaten = s["eaten"]
	fish_left = int(s["fish_left"])
	moves = int(s["moves"])
	score = int(s["score"])
	peng_px = cell_center(peng)
	play_sfx("pop", 0.8)
	set_hint("Slide undone. Try another bounce!")

func game_button(id: String) -> bool:
	if id == "undo":
		_undo()
		return true
	if id == "reset":
		if not sliding:
			game_start()
			score = 0
			play_sfx("click")
		return true
	return false

func setup_demo() -> void:
	score = 240
	moves = 3
	# Mid-cave: one fish eaten, penguin slid right, cracked ice broken behind.
	var first_fish := Vector2i(-1, -1)
	for y in ROWS:
		for x in COLS:
			if str(grid[y])[x] == "F" and first_fish.x < 0:
				first_fish = Vector2i(x, y)
	if first_fish.x >= 0:
		eaten[key_of(first_fish)] = true
		fish_left = maxi(0, fish_total - 1)
		peng = first_fish
		peng_px = cell_center(peng)
	history.append(_snapshot())

func _draw_fish(c: Vector2, s: float, flip: float) -> void:
	var body := PackedVector2Array()
	for i in 13:
		var a := i * TAU / 12.0
		body.append(c + Vector2(cos(a) * s, sin(a) * s * 0.52))
	draw_colored_polygon(body, Color("#ff9f2e"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.85 * flip, 0), c + Vector2(-s * 1.45 * flip, -s * 0.55), c + Vector2(-s * 1.45 * flip, s * 0.55)]), Color("#e6512e"))
	draw_arc(c + Vector2(s * 0.25 * flip, 0), s * 0.42, -1.1, 1.1, 12, Color("#c23c1d"), s * 0.10)
	draw_circle(c + Vector2(s * 0.55 * flip, -s * 0.14), s * 0.13, Color.WHITE)
	draw_circle(c + Vector2(s * 0.58 * flip, -s * 0.14), s * 0.07, Color("#16324a"))
	draw_circle(c + Vector2(-s * 0.1, -s * 0.05), s * 0.16, Color(1, 1, 1, 0.35))

func _draw_penguin(c: Vector2, s: float) -> void:
	var bob := sin(time * 5.0) * s * 0.05 if not sliding else 0.0
	var p := c + Vector2(0, bob)
	# shadow + feet
	draw_circle(c + Vector2(0, s * 0.92), s * 0.62, Color(0.05, 0.2, 0.35, 0.30))
	for fx in [-0.34, 0.34]:
		rr(Rect2(p + Vector2(fx * s - s * 0.24, s * 0.78), Vector2(s * 0.48, s * 0.20)), Color("#ff8a3d"), s * 0.10)
	# flippers
	for fx in [-1.0, 1.0]:
		var flap := sin(time * 7.0) * 0.25 if sliding else sin(time * 2.4) * 0.10
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(fx * s * 0.62, -s * 0.15),
			p + Vector2(fx * s * 1.05, s * (0.35 + flap)),
			p + Vector2(fx * s * 0.55, s * 0.42)]), Color("#22384f"))
	# body + belly
	draw_circle(p + Vector2(0, s * 0.12), s * 0.78, Color("#2b435c"))
	draw_circle(p + Vector2(0, -s * 0.52), s * 0.55, Color("#2b435c"))
	draw_circle(p + Vector2(0, s * 0.30), s * 0.52, Color("#f4fbff"))
	# scarf
	rr(Rect2(p + Vector2(-s * 0.52, -s * 0.28), Vector2(s * 1.04, s * 0.26)), Color("#e63946"), s * 0.12)
	rr(Rect2(p + Vector2(s * 0.28 * facing, -s * 0.10), Vector2(s * 0.24, s * 0.52)), Color("#c22a38"), s * 0.09)
	# face
	for ex in [-0.20, 0.20]:
		draw_circle(p + Vector2(ex * s + facing * s * 0.06, -s * 0.62), s * 0.11, Color.WHITE)
		draw_circle(p + Vector2(ex * s + facing * s * 0.10, -s * 0.62), s * 0.06, Color("#10222f"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.14, -s * 0.46), p + Vector2(s * 0.14, -s * 0.46), p + Vector2(facing * s * 0.05, -s * 0.28)]), Color("#ff8a3d"))
	draw_circle(p + Vector2(-s * 0.36, -s * 0.42), s * 0.10, Color(1, 0.55, 0.55, 0.55))
	draw_circle(p + Vector2(s * 0.36, -s * 0.42), s * 0.10, Color(1, 0.55, 0.55, 0.55))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0d3a5c"))
	# cave arch + icicles
	draw_arc(c + Vector2(0, r * 0.25), r * 0.92, PI, TAU, 40, Color("#7fd4f7"), r * 0.16)
	for i in 5:
		var ix := c.x + (float(i) - 2.0) * r * 0.38
		var iy := c.y - r * (0.78 - absf(float(i) - 2.0) * 0.13)
		draw_colored_polygon(PackedVector2Array([Vector2(ix - r * 0.10, iy), Vector2(ix + r * 0.10, iy), Vector2(ix, iy + r * 0.42)]), Color("#c9f1ff"))
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.52), Vector2(r * 1.9, r * 0.42)), Color("#bfe9ff"), r * 0.16)
	_draw_fish(c + Vector2(r * 0.55, r * 0.30), r * 0.24, -1.0)
	_draw_penguin(c + Vector2(-r * 0.22, r * 0.18), r * 0.42)
	draw_circle(c + Vector2(r * 0.72, r * 0.74), r * 0.20, Color("#0a5e8a"))
	draw_arc(c + Vector2(r * 0.72, r * 0.74), r * 0.20, 0, TAU, 24, col("accent2"), r * 0.05)

func game_draw() -> void:
	# cave backdrop stalactites
	var r := RandomNumberGenerator.new()
	r.seed = 8616
	for i in 9:
		var ix := (float(i) + 0.5) * W / 9.0
		var len_ := r.randf_range(50.0, 120.0) * S
		draw_colored_polygon(PackedVector2Array([Vector2(ix - 26 * S, 0), Vector2(ix + 26 * S, 0), Vector2(ix, len_)]), Color(0.55, 0.85, 1.0, 0.20))
	hud("SCORE  " + str(score), "FISH " + str(fish_total - fish_left) + "/" + str(fish_total))
	var info := Rect2(margin(), top_y() + 68.0 * S, W - 2.0 * margin(), 52.0 * S)
	rr(info, Color(0, 0, 0, 0.32), 16.0 * S, Color(1, 1, 1, 0.22), 1)
	var left_moves := maxi(0, par - moves)
	var mc: Color = Color("#ff8a8a") if left_moves <= 2 else Color.WHITE
	text_center("Slides left  " + str(left_moves) + " / " + str(par) + "      Level " + str(level), info.get_center(), 27.0 * S, mc, info.size.x)
	# board
	var c := cell()
	var o := origin()
	rr(Rect2(o - Vector2(10, 10) * S, Vector2(c * COLS, c * ROWS) + Vector2(20, 20) * S), Color(0.04, 0.16, 0.28, 0.85), 22.0 * S, Color(0.6, 0.9, 1.0, 0.5), 2)
	for y in ROWS:
		for x in COLS:
			var g := Vector2i(x, y)
			var rect := Rect2(o + Vector2(x * c, y * c), Vector2(c, c))
			var ch := tile_at(g)
			var checker := (x + y) % 2 == 0
			if ch == "#":
				rr(rect.grow(-2.0 * S), Color("#33506b"), 10.0 * S)
				rr(Rect2(rect.position + Vector2(6, 5) * S, Vector2(c - 12.0 * S, c * 0.38)), Color("#4a6d8c"), 8.0 * S)
				draw_colored_polygon(PackedVector2Array([rect.position + Vector2(c * 0.2, c * 0.85), rect.position + Vector2(c * 0.5, c * 0.35), rect.position + Vector2(c * 0.82, c * 0.85)]), Color("#5d84a5"))
				draw_circle(rect.position + Vector2(c * 0.5, c * 0.30), c * 0.13, Color(1, 1, 1, 0.85))
			elif broken.has(key_of(g)):
				rr(rect.grow(-2.0 * S), Color("#06263f"), 10.0 * S)
				draw_arc(rect.get_center(), c * 0.30, 0, TAU, 24, Color(0.5, 0.85, 1.0, 0.7), 3.0 * S)
				draw_circle(rect.get_center(), c * 0.16, Color("#0a4d75"))
			else:
				rr(rect.grow(-2.0 * S), Color("#c9f1ff") if checker else Color("#aee2fa"), 10.0 * S)
				draw_line(rect.position + Vector2(c * 0.18, c * 0.78), rect.position + Vector2(c * 0.55, c * 0.30), Color(1, 1, 1, 0.45), 3.0 * S)
				if ch == "S":
					for o2 in [Vector2(-0.20, 0.10), Vector2(0.16, 0.14), Vector2(0, -0.08)]:
						draw_circle(rect.get_center() + o2 * c, c * 0.24, Color.WHITE)
					text_center("SNOW", rect.get_center() + Vector2(0, c * 0.34), 17.0 * S, Color("#5d84a5"), c)
				elif ch == "C":
					var ctr := rect.get_center()
					for a in [0.4, 1.6, 2.9, 4.2, 5.5]:
						draw_line(ctr, ctr + Vector2(cos(a), sin(a)) * c * 0.36, Color("#4a90b8"), 3.5 * S)
						draw_line(ctr + Vector2(cos(a), sin(a)) * c * 0.22, ctr + Vector2(cos(a + 0.7), sin(a + 0.7)) * c * 0.34, Color("#4a90b8"), 2.5 * S)
				elif ch == "E":
					var ctr2 := rect.get_center()
					var open_ := fish_left <= 0
					draw_circle(ctr2, c * 0.36, Color("#0a5e8a") if open_ else Color("#7fa8bd"))
					draw_arc(ctr2, c * 0.36, 0, TAU, 28, col("accent2") if open_ else Color(1, 1, 1, 0.6), 5.0 * S)
					draw_arc(ctr2, c * 0.22, time * 1.5, time * 1.5 + 4.2, 20, Color(1, 1, 1, 0.75), 3.5 * S)
					text_center("EXIT" if open_ else "LOCKED", ctr2 + Vector2(0, c * 0.44), 16.0 * S, Color("#155e8a"), c)
				elif ch == "F" and not eaten.has(key_of(g)):
					var bob := sin(time * 3.2 + float(x * 2 + y)) * 4.0 * S
					draw_circle(rect.get_center() + Vector2(0, bob), c * 0.34, Color(1.0, 0.84, 0.25, 0.28))
					_draw_fish(rect.get_center() + Vector2(0, bob), c * 0.27, 1.0 if (x + y) % 2 == 0 else -1.0)
	for tr in trail:
		var a := 1.0 - float(tr["t"]) / 0.7
		draw_circle(Vector2(tr["p"]), 7.0 * S * a + 2.0, Color(1, 1, 1, 0.55 * a))
	_draw_penguin(peng_px, c * 0.36)
	# controls
	var by := bottom_y() - 196.0 * S
	var bw := (W - 2.0 * margin() - 18.0 * S) * 0.5
	add_button("undo", Rect2(margin(), by, bw, 76.0 * S), "↩  UNDO", col("accent") if not history.is_empty() else Color(1, 1, 1, 0.20), Color.WHITE, 32.0)
	add_button("reset", Rect2(margin() + bw + 18.0 * S, by, bw, 76.0 * S), "↻  RESET", Color(1, 1, 1, 0.22), Color.WHITE, 32.0)
	text_center("Swipe or use arrow keys to slide", Vector2(W * 0.5, by - 22.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), W - 60.0 * S)
