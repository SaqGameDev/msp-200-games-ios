extends "res://scripts/framework.gd"
# Diamond Cave Digger — dig tiles, heat numbers, support beams vs crack meter.

const COLS := 8
const ROWS := 10
# tile kinds
const T_DIRT := 0
const T_DIAMOND := 1
const T_ROCK := 2
const T_BEAM_PICKUP := 3
const T_EXIT := 4

var kind: Array = [] # ROWS x COLS
var dug: Array = []
var beamed: Array = []
var rock_hits: Array = []
var cave: int = 1
var diamonds_total: int = 5
var diamonds_found: int = 0
var beams_left: int = 4
var crack: float = 0.0
var mode: String = "dig" # dig, beam
var exit_pos := Vector2i(7, 9)
var exit_dug: bool = false
var digs: int = 0
var creak_t: float = 0.0
var last_dig := Vector2i(-1, -1)
var last_dig_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Diamond Cave Digger",
		"tagline": "Dig smart, prop the roof, escape with every diamond!",
		"howto": "Tap dirt tiles to dig. A dug tile shows how many diamonds touch it (all 8 neighbours) — hot numbers mean treasure is close. Diamonds sparkle when uncovered; grey rock takes two digs; buried beam crates restock your supports.\n\nEvery dig stresses the cave. The crack meter climbs fastest when lots of dug ground has no support: switch to BEAM mode and tap a dug tile to prop it and everything around it. If the crack meter fills, the cave comes down!\n\nCollect every diamond, dig out the exit ladder, then tap it to escape. Six caves deep — each one richer and shakier.",
		"seed": 18484, "sfx_base": 330.0,
		"music_notes": [330.0, 392.0, 494.0, 392.0, 440.0, 330.0, 294.0, 330.0],
		"palette": {"bg_top": Color("#120e24"), "bg_bottom": Color("#2a1e4a"), "accent": Color("#4cc9f0"), "accent2": Color("#b3f2ff"), "panel": Color("#0d0a1e")},
		"over_demo": "The cave roof gave way! Prop wide dug areas with beams before digging deeper.",
	}

func _cell() -> float:
	return 78.0 * S

func _grid_rect() -> Rect2:
	var c := _cell()
	return Rect2((W - c * COLS) / 2.0, top_y() + 150.0 * S, c * COLS, c * ROWS)

func _cell_center(col: int, row: int) -> Vector2:
	var g := _grid_rect()
	var c := _cell()
	return g.position + Vector2((float(col) + 0.5) * c, (float(row) + 0.5) * c)

func _neighbors(p: Vector2i) -> Array:
	var out: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var q := Vector2i(p.x + dx, p.y + dy)
			if q.x >= 0 and q.x < COLS and q.y >= 0 and q.y < ROWS:
				out.append(q)
	return out

func _heat(p: Vector2i) -> int:
	var n := 0
	for q in _neighbors(p):
		if int(kind[q.y][q.x]) == T_DIAMOND and not bool(dug[q.y][q.x]):
			n += 1
	return n

func _supported(p: Vector2i) -> bool:
	if bool(beamed[p.y][p.x]):
		return true
	for q in _neighbors(p):
		if bool(beamed[q.y][q.x]):
			return true
	return false

func _unsupported_dug() -> int:
	var n := 0
	for r in ROWS:
		for c in COLS:
			if bool(dug[r][c]) and not _supported(Vector2i(c, r)):
				n += 1
	return n

func game_start() -> void:
	cave = level
	kind.clear()
	dug.clear()
	beamed.clear()
	rock_hits.clear()
	for r in ROWS:
		var krow: Array = []
		var drow: Array = []
		var brow: Array = []
		var hrow: Array = []
		for c in COLS:
			krow.append(T_DIRT)
			drow.append(false)
			brow.append(false)
			hrow.append(0)
		kind.append(krow)
		dug.append(drow)
		beamed.append(brow)
		rock_hits.append(hrow)
	diamonds_total = mini(5 + cave, 11)
	diamonds_found = 0
	beams_left = 4 + (1 if cave <= 2 else 0)
	crack = 0.0
	mode = "dig"
	digs = 0
	exit_dug = false
	last_dig = Vector2i(-1, -1)
	# exit ladder at a bottom corner
	exit_pos = Vector2i(COLS - 1 if cave % 2 == 1 else 0, ROWS - 1)
	kind[exit_pos.y][exit_pos.x] = T_EXIT
	# entrance: top row middle pre-dug and propped
	for c in [3, 4]:
		dug[0][c] = true
	beamed[0][3] = true
	# scatter diamonds, rocks, beam crates away from entrance/exit
	var spots: Array = []
	for r in ROWS:
		for c in COLS:
			var p := Vector2i(c, r)
			if r == 0 and (c == 3 or c == 4):
				continue
			if p == exit_pos:
				continue
			spots.append(p)
	spots.shuffle()
	var idx := 0
	for i in diamonds_total:
		var p: Vector2i = spots[idx]
		idx += 1
		kind[p.y][p.x] = T_DIAMOND
	var rocks := mini(6 + cave * 2, 20)
	for i in rocks:
		var p: Vector2i = spots[idx]
		idx += 1
		kind[p.y][p.x] = T_ROCK
	for i in 3:
		var p: Vector2i = spots[idx]
		idx += 1
		kind[p.y][p.x] = T_BEAM_PICKUP
	set_hint("Tap tiles to dig • Numbers = diamonds nearby")

func game_update(delta: float) -> void:
	last_dig_t = maxf(0.0, last_dig_t - delta)
	# slow stress creep when wide unsupported areas stand open
	var unsup := _unsupported_dug()
	if unsup > 10:
		crack += delta * float(unsup - 10) * 0.16
		creak_t -= delta
		if creak_t <= 0.0:
			creak_t = 2.2
			play_sfx("hit", 0.55)
			floater(Vector2(W / 2.0, _grid_rect().position.y - 24.0 * S), "The roof creaks...", Color("#ffcc80"))
	if crack >= 100.0:
		crack = 100.0
		add_shake(14.0)
		play_sfx("explode", 0.7)
		finish_game(false, "CAVE-IN in cave " + str(cave) + "! You had " + str(diamonds_found) + " of " + str(diamonds_total) + " diamonds. Prop dug areas with beams sooner.")

func _add_crack(amount: float) -> void:
	crack = clampf(crack + amount, 0.0, 100.0)
	if crack > 72.0:
		add_shake(3.0)

func _dig(p: Vector2i) -> void:
	if bool(dug[p.y][p.x]):
		if p == exit_pos:
			_try_escape()
		return
	var k := int(kind[p.y][p.x])
	if k == T_ROCK and int(rock_hits[p.y][p.x]) == 0:
		rock_hits[p.y][p.x] = 1
		digs += 1
		last_dig = p
		last_dig_t = 0.3
		burst(_cell_center(p.x, p.y), Color("#b0bec5"), 10, 200.0)
		play_sfx("hit", 0.8)
		add_shake(2.5)
		_add_crack(1.6 + maxf(0.0, float(_unsupported_dug()) - 8.0) * 0.35)
		set_hint("Solid rock — one more dig cracks it")
		return
	dug[p.y][p.x] = true
	digs += 1
	last_dig = p
	last_dig_t = 0.3
	var center := _cell_center(p.x, p.y)
	burst(center, Color("#8d6e63"), 12, 220.0)
	play_sfx("hit", 1.05)
	_add_crack(1.1 + maxf(0.0, float(_unsupported_dug()) - 8.0) * 0.4)
	match k:
		T_DIAMOND:
			diamonds_found += 1
			add_score(150)
			burst(center, col("accent2"), 22, 300.0)
			floater(center, "DIAMOND! " + str(diamonds_found) + "/" + str(diamonds_total), col("accent2"))
			play_sfx("coin", 1.25)
			if diamonds_found >= diamonds_total:
				set_hint("All diamonds! Dig out the ladder and tap it")
				floater(Vector2(W / 2.0, _grid_rect().position.y - 24.0 * S), "ALL DIAMONDS FOUND!", col("accent2"))
		T_BEAM_PICKUP:
			beams_left += 2
			add_score(30)
			floater(center, "+2 BEAMS", Color("#ffcc80"))
			play_sfx("pop", 1.1)
		T_EXIT:
			exit_dug = true
			floater(center, "EXIT LADDER!", Color("#a5d6a7"))
			play_sfx("match")
			if diamonds_found >= diamonds_total:
				set_hint("Tap the ladder to escape!")
			else:
				set_hint("Ladder found — still need " + str(diamonds_total - diamonds_found) + " diamonds")
		T_ROCK:
			add_score(15)
			floater(center, "Rock cleared", Color("#cfd8dc"))
		_:
			add_score(5)

func _try_escape() -> void:
	if diamonds_found < diamonds_total:
		set_hint("Need " + str(diamonds_total - diamonds_found) + " more diamonds before escaping!")
		play_sfx("hit", 1.3)
		return
	var bonus := maxi(0, int(100.0 - crack)) * 3 + beams_left * 25
	add_score(bonus)
	if cave >= 6:
		finish_game(true, "You escaped the sixth cave with every diamond — " + str(diamonds_total) + " in this cave alone, plus a " + str(bonus) + " point steady-roof bonus. Legend of the deep!", "Diamond Legend!")
	else:
		finish_game(true, "Escaped cave " + str(cave) + " with all " + str(diamonds_total) + " diamonds and a " + str(bonus) + " point bonus. Cave " + str(cave + 1) + " is richer — and shakier.", "Cave Cleared!")

func _place_beam(p: Vector2i) -> void:
	if beams_left <= 0:
		set_hint("No beams left — dig for beam crates!")
		play_sfx("hit", 1.3)
		return
	if not bool(dug[p.y][p.x]):
		set_hint("Beams go on dug tiles")
		return
	if bool(beamed[p.y][p.x]):
		set_hint("Already propped here")
		return
	beamed[p.y][p.x] = true
	beams_left -= 1
	crack = maxf(0.0, crack - 13.0)
	burst(_cell_center(p.x, p.y), Color("#ffcc80"), 10, 170.0)
	floater(_cell_center(p.x, p.y), "PROPPED!", Color("#ffcc80"))
	play_sfx("bounce", 0.8)
	add_score(10)

func game_press(pos: Vector2) -> void:
	var g := _grid_rect()
	if not g.has_point(pos):
		return
	var c := _cell()
	var col_i := clampi(int((pos.x - g.position.x) / c), 0, COLS - 1)
	var row_i := clampi(int((pos.y - g.position.y) / c), 0, ROWS - 1)
	var p := Vector2i(col_i, row_i)
	if mode == "beam":
		_place_beam(p)
	else:
		_dig(p)

func game_button(id: String) -> bool:
	match id:
		"mode_dig":
			mode = "dig"
			play_sfx("click")
			return true
		"mode_beam":
			mode = "beam"
			play_sfx("click")
			set_hint("Tap a dug tile to prop it + neighbours")
			return true
	return false

func _draw_diamond(center: Vector2, r: float) -> void:
	var top := PackedVector2Array([
		center + Vector2(-r * 0.9, -r * 0.3), center + Vector2(-r * 0.45, -r * 0.85),
		center + Vector2(r * 0.45, -r * 0.85), center + Vector2(r * 0.9, -r * 0.3)])
	var bot := PackedVector2Array([
		center + Vector2(-r * 0.9, -r * 0.3), center + Vector2(r * 0.9, -r * 0.3),
		center + Vector2(0, r * 1.0)])
	draw_colored_polygon(bot, Color("#29b6f6"))
	draw_colored_polygon(top, Color("#b3f2ff"))
	draw_line(center + Vector2(-r * 0.45, -r * 0.85), center + Vector2(0, r * 1.0), Color(1, 1, 1, 0.55), r * 0.09)
	draw_line(center + Vector2(r * 0.45, -r * 0.85), center + Vector2(0, r * 1.0), Color(0, 0.3, 0.5, 0.35), r * 0.09)
	var tw := 0.6 + 0.4 * sin(time * 5.0 + center.x * 0.04)
	var sp := center + Vector2(r * 0.55, -r * 0.7)
	var sr := r * 0.4 * tw
	draw_line(sp + Vector2(-sr, 0), sp + Vector2(sr, 0), Color.WHITE, 3.0 * S)
	draw_line(sp + Vector2(0, -sr), sp + Vector2(0, sr), Color.WHITE, 3.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 0.95, -r * 0.95), Vector2(r * 1.9, r * 1.9)), Color("#3e2723"), r * 0.14, Color("#6d4c41"), 4)
	var cell := r * 0.58
	for row_i in 3:
		for col_i in 3:
			var p := c + Vector2((float(col_i) - 1.0) * cell, (float(row_i) - 1.0) * cell)
			var dug_tile := row_i == 0 or (row_i == 1 and col_i == 1)
			rr(Rect2(p - Vector2(cell, cell) * 0.46, Vector2(cell, cell) * 0.92),
				Color("#1a1226") if dug_tile else Color("#5d4037"), r * 0.07)
			if not dug_tile:
				draw_circle(p + Vector2(-cell * 0.18, cell * 0.1), r * 0.045, Color(1, 1, 1, 0.25))
	_draw_diamond(c + Vector2(0, 0), r * 0.3)
	text_center("2", c + Vector2(-cell, -cell), r * 0.4, Color("#ffd60a"), cell)
	text_center("1", c + Vector2(cell, -cell), r * 0.4, Color("#4cc9f0"), cell)
	# beam prop
	draw_line(c + Vector2(-cell * 1.35, cell * 1.35), c + Vector2(-cell * 1.35, cell * 0.6), Color("#a1887f"), r * 0.1)
	draw_line(c + Vector2(-cell * 1.6, cell * 0.62), c + Vector2(-cell * 1.1, cell * 0.62), Color("#a1887f"), r * 0.1)

func setup_demo() -> void:
	score = 480
	crack = 38.0
	beams_left = 3
	# dig a believable pocket and reveal two diamonds
	var pocket := [Vector2i(3, 1), Vector2i(4, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
		Vector2i(5, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4),
		Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(3, 5), Vector2i(6, 3), Vector2i(6, 4)]
	for p in pocket:
		dug[p.y][p.x] = true
		if int(kind[p.y][p.x]) == T_DIAMOND:
			kind[p.y][p.x] = T_DIRT
	kind[3][4] = T_DIAMOND
	dug[3][4] = true
	kind[4][2] = T_DIAMOND
	dug[4][2] = true
	diamonds_found = 2
	beamed[2][4] = true
	beamed[4][4] = true
	mode = "dig"
	digs = 18

func game_draw() -> void:
	var g := _grid_rect()
	var c := _cell()
	rr(g.grow(14.0 * S), Color("#241436"), 22.0 * S, Color("#7e57c2"), 3)
	var heat_cols: Array = [Color(1, 1, 1, 0.4), Color("#4cc9f0"), Color("#2ee66b"), Color("#ffd60a"),
		Color("#ff9f1c"), Color("#ff4d6d"), Color("#ff1744"), Color("#ff1744"), Color("#ff1744")]
	for r in ROWS:
		for col_i in COLS:
			var p := Vector2i(col_i, r)
			var rect := Rect2(g.position + Vector2(float(col_i) * c, float(r) * c) + Vector2(3, 3) * S,
				Vector2(c, c) - Vector2(6, 6) * S)
			var center := rect.get_center()
			var k := int(kind[r][col_i])
			if not bool(dug[r][col_i]):
				var depth_t := float(r) / float(ROWS - 1)
				var dirt := Color("#6d4c41").lerp(Color("#3e2723"), depth_t)
				if k == T_ROCK:
					dirt = Color("#61616e").lerp(Color("#42424e"), depth_t)
				rr(rect, dirt, 10.0 * S)
				var sr := RandomNumberGenerator.new()
				sr.seed = 9000 + r * 31 + col_i * 7
				for i in 4:
					var sp := rect.position + Vector2(sr.randf_range(0.15, 0.85), sr.randf_range(0.15, 0.85)) * rect.size
					draw_circle(sp, sr.randf_range(2.5, 5.0) * S, Color(1, 1, 1, 0.16))
				if k == T_ROCK:
					var pts := PackedVector2Array()
					for i in 7:
						var a := float(i) / 7.0 * TAU + 0.4
						pts.append(center + Vector2(cos(a), sin(a) * 0.85) * c * 0.3)
					draw_colored_polygon(pts, Color("#8d8d99"))
					draw_circle(center + Vector2(-c * 0.1, -c * 0.12), c * 0.08, Color(1, 1, 1, 0.4))
					if int(rock_hits[r][col_i]) > 0:
						draw_line(center + Vector2(-c * 0.24, -c * 0.2), center + Vector2(c * 0.05, c * 0.02), Color("#263238"), 4.0 * S)
						draw_line(center + Vector2(c * 0.05, c * 0.02), center + Vector2(c * 0.26, c * 0.24), Color("#263238"), 4.0 * S)
				if p == last_dig and last_dig_t > 0.0:
					rr(rect, Color(1, 1, 1, 0.25 * last_dig_t / 0.3), 10.0 * S)
			else:
				rr(rect, Color("#150f26"), 10.0 * S, Color(1, 1, 1, 0.1), 1)
				if k == T_DIAMOND:
					_draw_diamond(center, c * 0.3)
				elif k == T_BEAM_PICKUP:
					rr(Rect2(center + Vector2(-c * 0.3, -c * 0.24), Vector2(c * 0.6, c * 0.48)), Color("#8d6e63"), 6.0 * S)
					draw_line(center + Vector2(-c * 0.3, 0), center + Vector2(c * 0.3, 0), Color("#5d4037"), 5.0 * S)
					draw_line(center + Vector2(0, -c * 0.24), center + Vector2(0, c * 0.24), Color("#5d4037"), 5.0 * S)
				elif k == T_EXIT:
					var glow := 0.5 + 0.3 * sin(time * 3.5)
					draw_circle(center, c * 0.42, Color(0.65, 0.95, 0.65, 0.22 * glow + 0.1))
					for sgn in [-1.0, 1.0]:
						draw_line(center + Vector2(sgn * c * 0.2, -c * 0.38), center + Vector2(sgn * c * 0.2, c * 0.38),
							Color("#a1887f"), 8.0 * S)
					for i in 4:
						var y := center.y + (float(i) - 1.5) * c * 0.2
						draw_line(Vector2(center.x - c * 0.2, y), Vector2(center.x + c * 0.2, y), Color("#d7ccc8"), 6.0 * S)
					text_center("EXIT", center + Vector2(0, -c * 0.52), 19.0 * S, Color("#a5d6a7"), c * 1.4)
				else:
					var heat := _heat(p)
					if heat > 0:
						text_center(str(heat), center, 38.0 * S, heat_cols[mini(heat, 8)], c)
					else:
						draw_circle(center, 4.0 * S, Color(1, 1, 1, 0.22))
			if bool(beamed[r][col_i]):
				var wood := Color("#b08968")
				draw_line(rect.position + Vector2(10, 8) * S, rect.position + Vector2(rect.size.x - 10.0 * S, 8.0 * S), wood, 11.0 * S)
				draw_line(center + Vector2(0, 6.0 * S), center + Vector2(0, rect.size.y / 2.0 - 6.0 * S), wood.darkened(0.15), 12.0 * S)
				draw_circle(center + Vector2(0, 8.0 * S), 7.0 * S, Color("#6d4c41"))
	# crack veins creeping in from the top as meter rises
	if crack > 30.0:
		var cr := RandomNumberGenerator.new()
		cr.seed = 555
		var veins := int((crack - 30.0) / 12.0) + 1
		for i in veins:
			var p := Vector2(g.position.x + cr.randf() * g.size.x, g.position.y - 8.0 * S)
			for seg in 5:
				var q := p + Vector2(cr.randf_range(-34.0, 34.0) * S, cr.randf_range(26.0, 52.0) * S)
				draw_line(p, q, Color(0, 0, 0, 0.65), 4.0 * S)
				p = q
	# mode buttons
	var by := g.position.y + g.size.y + 32.0 * S
	var bw := (W - 2.0 * margin() - 18.0 * S) / 2.0
	add_button("mode_dig", Rect2(margin(), by, bw, 100.0 * S), "DIG",
		col("accent") if mode == "dig" else Color(1, 1, 1, 0.18), Color.WHITE, 38.0)
	add_button("mode_beam", Rect2(margin() + bw + 18.0 * S, by, bw, 100.0 * S),
		"BEAM x" + str(beams_left), Color("#b08968") if mode == "beam" else Color(1, 1, 1, 0.18), Color.WHITE, 38.0)
	hud("SCORE  " + str(score), "CAVE  " + str(cave) + "/6")
	chip(Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 52.0 * S),
		"DIAMONDS  " + str(diamonds_found) + "/" + str(diamonds_total), 26.0)
	# crack meter
	var mx := margin() + 340.0 * S
	var mw := W - mx - margin()
	text_left("CRACK", Vector2(mx, top_y() + 92.0 * S), 24.0 * S, Color.WHITE)
	rr(Rect2(mx + 96.0 * S, top_y() + 78.0 * S, mw - 96.0 * S, 26.0 * S), Color(0, 0, 0, 0.55), 13.0 * S)
	var crack_col := Color("#ef5350") if crack > 70.0 else (Color("#ffb74d") if crack > 42.0 else Color("#81c784"))
	rr(Rect2(mx + 96.0 * S, top_y() + 78.0 * S, (mw - 96.0 * S) * crack / 100.0, 26.0 * S), crack_col, 13.0 * S)
	if crack > 70.0:
		text_center("ROOF FAILING — PROP IT!", Vector2(W / 2.0, top_y() + 132.0 * S), 26.0 * S,
			Color("#ff8a80", 0.7 + 0.3 * sin(time * 7.0)), W - 80.0 * S)
