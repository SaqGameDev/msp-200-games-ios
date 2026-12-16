extends "res://scripts/framework.gd"
# Hexa Block Puzzle — place hex pieces, complete lines in 3 directions.

const RADIUS := 4
const SHAPES := [
	[[0, 0]],
	[[0, 0], [1, 0]],
	[[0, 0], [0, 1]],
	[[0, 0], [1, -1]],
	[[0, 0], [1, 0], [2, 0]],
	[[0, 0], [0, 1], [0, 2]],
	[[0, 0], [1, -1], [2, -2]],
	[[0, 0], [1, 0], [0, 1]],
	[[0, 0], [1, 0], [1, -1]],
	[[0, 0], [0, 1], [1, 0]],
	[[0, 0], [1, 0], [2, 0], [3, 0]],
	[[0, 0], [0, 1], [0, 2], [0, 3]],
	[[0, 0], [1, 0], [0, 1], [1, 1]],
	[[0, 0], [1, 0], [2, 0], [1, 1]],
	[[0, 0], [1, 0], [2, -1], [2, 0]],
	[[0, 0], [1, 0], [-1, 1], [0, 1]],
]
const PIECE_COLORS := [Color("#ff2e63"), Color("#00c2ff"), Color("#2ee66b"), Color("#ffb703"),
	Color("#9b5de5"), Color("#ff8a3d"), Color("#00e5c7"), Color("#ff6b9d")]

var filled: Dictionary = {} # "q,r" -> color index
var tray: Array = [] # {shape: int, color: int, used: bool}
var selected: int = -1
var lines_done: int = 0
var lines_target: int = 5
var total_score: int = 0
var finished: bool = false
var end_timer: float = -1.0
var end_won: bool = false
var drag_pos := Vector2.ZERO
var dragging: bool = false
var drag_moved: bool = false
var clear_flash: Array = [] # {key, t}
var combo_msg: String = ""

func config() -> Dictionary:
	return {
		"title": "Hexa Block Puzzle",
		"tagline": "Fit the hex pieces. Clear lines three ways!",
		"howto": "Tap a piece in the tray, then tap a board cell to place it — or drag the piece straight onto the board. Pieces cannot overlap or hang off the edge.\n\nFill a complete line in any of the three directions (across, or either diagonal) to clear it. Clearing several lines at once earns big combo points.\n\nClear the target number of lines to finish the level. If none of your three pieces fits anywhere, the board wins! Later levels need more lines.",
		"seed": 3303, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 784.0, 1046.5, 784.0, 659.3],
		"palette": {"bg_top": Color("#2b1055"), "bg_bottom": Color("#5a189a"), "accent": Color("#00e5ff"), "accent2": Color("#ffcf3f"), "panel": Color("#341a5e")},
	}

func _hex_points(c: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := deg_to_rad(60.0 * i - 30.0)
		pts.append(c + Vector2(cos(a), sin(a)) * size)
	return pts

func _draw_hex(c: Vector2, size: float, color: Color, border: Color) -> void:
	draw_colored_polygon(_hex_points(c, size), color)
	var pts := _hex_points(c, size)
	pts.append(pts[0])
	draw_polyline(pts, border, maxf(2.0, size * 0.07))
	draw_circle(c + Vector2(-size * 0.28, -size * 0.34), size * 0.16, Color(1, 1, 1, 0.35))

func draw_emblem(c: Vector2, r: float) -> void:
	var size := r * 0.42
	var cells := [[0, 0, 0], [1, 0, 1], [0, 1, 2], [-1, 0, 3], [0, -1, 4], [1, -1, 5], [-1, 1, 6]]
	for cell in cells:
		var q := float(cell[0])
		var rr2 := float(cell[1])
		var p := c + Vector2(size * 1.732 * (q + rr2 * 0.5), size * 1.5 * rr2)
		_draw_hex(p, size * 0.94, PIECE_COLORS[int(cell[2])], Color(1, 1, 1, 0.85))

func game_start() -> void:
	if level == 1:
		total_score = 0
	filled.clear()
	lines_done = 0
	lines_target = 4 + level
	selected = -1
	finished = false
	end_timer = -1.0
	dragging = false
	clear_flash.clear()
	combo_msg = ""
	score = total_score
	_refill_tray()
	set_hint("Tap a piece, then tap the board to place it!")

func setup_demo() -> void:
	total_score = 1450
	score = 1450
	lines_done = 3
	var demo_cells := [[-3, 0, 1], [-2, 0, 1], [-1, 0, 3], [0, 0, 3], [2, 0, 0],
		[-2, 1, 2], [-1, 1, 2], [1, 1, 5], [2, 1, 5], [-3, 2, 4], [-1, 2, 6],
		[0, -1, 0], [1, -1, 7], [-1, -1, 4], [0, -2, 2], [2, -2, 1], [-2, 3, 7], [0, 3, 3], [1, -3, 5]]
	for cell in demo_cells:
		filled[_key(int(cell[0]), int(cell[1]))] = int(cell[2])
	tray = [
		{"shape": 7, "color": 0, "used": false},
		{"shape": 4, "color": 1, "used": false},
		{"shape": 12, "color": 3, "used": false},
	]
	selected = 0

func _key(q: int, r: int) -> String:
	return str(q) + "," + str(r)

func _in_board(q: int, r: int) -> bool:
	return absi(q) <= RADIUS and absi(r) <= RADIUS and absi(q + r) <= RADIUS

func _refill_tray() -> void:
	tray.clear()
	for i in 3:
		# bias toward smaller pieces early, bigger ones later
		var max_shape := mini(SHAPES.size(), 10 + level * 2)
		var shape_idx := rng.randi_range(0, max_shape - 1)
		if rng.randf() < 0.18:
			shape_idx = rng.randi_range(0, 6)
		tray.append({"shape": shape_idx, "color": rng.randi_range(0, PIECE_COLORS.size() - 1), "used": false})
	selected = -1

func _can_place(shape_idx: int, aq: int, ar: int) -> bool:
	for off in SHAPES[shape_idx]:
		var q := aq + int(off[0])
		var r := ar + int(off[1])
		if not _in_board(q, r) or filled.has(_key(q, r)):
			return false
	return true

func _any_fit(shape_idx: int) -> bool:
	for q in range(-RADIUS, RADIUS + 1):
		for r in range(-RADIUS, RADIUS + 1):
			if _in_board(q, r) and _can_place(shape_idx, q, r):
				return true
	return false

func _place(tray_idx: int, aq: int, ar: int) -> bool:
	if tray_idx < 0 or tray_idx >= tray.size() or bool(tray[tray_idx]["used"]):
		return false
	var shape_idx := int(tray[tray_idx]["shape"])
	if not _can_place(shape_idx, aq, ar):
		play_sfx("hit", 0.7)
		add_shake(4.0)
		set_hint("That piece doesn't fit there.")
		return false
	for off in SHAPES[shape_idx]:
		filled[_key(aq + int(off[0]), ar + int(off[1]))] = int(tray[tray_idx]["color"])
	tray[tray_idx]["used"] = true
	selected = -1
	var gain: int = SHAPES[shape_idx].size() * 10
	play_sfx("pop", 1.1)
	burst(_cell_pos(aq, ar), PIECE_COLORS[int(tray[tray_idx]["color"])], 12, 220.0)
	# find full lines on all 3 axes
	var to_clear: Dictionary = {}
	var lines_found := 0
	for axis in 3:
		for v in range(-RADIUS, RADIUS + 1):
			var line_cells: Array = []
			var full := true
			for q in range(-RADIUS, RADIUS + 1):
				for r in range(-RADIUS, RADIUS + 1):
					if not _in_board(q, r):
						continue
					var coord := q if axis == 0 else (r if axis == 1 else q + r)
					if coord == v:
						line_cells.append([q, r])
						if not filled.has(_key(q, r)):
							full = false
			if full and line_cells.size() >= 4:
				lines_found += 1
				for cell in line_cells:
					to_clear[_key(int(cell[0]), int(cell[1]))] = true
	if lines_found > 0:
		for k in to_clear.keys():
			filled.erase(k)
			clear_flash.append({"key": k, "t": 0.0})
		lines_done += lines_found
		var line_gain := to_clear.size() * 25 + (lines_found - 1) * 200
		gain += line_gain
		play_sfx("match", 1.0 + float(lines_found) * 0.15)
		combo_msg = str(lines_found) + " LINE" + ("S!" if lines_found > 1 else "!") + "  +" + str(line_gain)
		floater(Vector2(W / 2.0, _board_center().y - _hex_size() * 5.2), combo_msg, col("accent2"))
		burst(_board_center(), col("accent"), 26, 340.0)
	total_score += gain
	score = total_score
	if lines_done >= lines_target:
		finished = true
		end_won = true
		end_timer = 0.9
		var bonus := 300 + level * 100
		total_score += bonus
		score = total_score
		set_hint("Target reached — brilliant hex work!")
		return true
	# refill / game over checks
	var all_used := true
	for t in tray:
		if not bool(t["used"]):
			all_used = false
	if all_used:
		_refill_tray()
		play_sfx("coin", 1.2)
	var fits := false
	for t in tray:
		if not bool(t["used"]) and _any_fit(int(t["shape"])):
			fits = true
	if not fits:
		finished = true
		end_won = false
		end_timer = 1.1
		add_shake(8.0)
		play_sfx("hit", 0.6)
		set_hint("No piece fits anywhere!")
	return true

func game_update(delta: float) -> void:
	for f in clear_flash:
		f["t"] = float(f["t"]) + delta
	clear_flash = clear_flash.filter(func(f): return float(f["t"]) < 0.45)
	if end_timer > 0.0:
		end_timer -= delta
		if end_timer <= 0.0:
			end_timer = -1.0
			if end_won:
				finish_game(true, "You cleared " + str(lines_done) + " lines on the hex board. Three directions, one sharp brain!", "Hex Master!")
			else:
				finish_game(false, "The board filled up with " + str(lines_done) + " of " + str(lines_target) + " lines cleared. Keep the middle open and chase double lines!", "Board Full")

func _hex_size() -> float:
	# board width in hexes: (2*RADIUS+1) columns of sqrt(3)*size
	var avail_w := W - 2.0 * margin()
	var avail_h := H * 0.52
	return minf(avail_w / (1.732 * float(2 * RADIUS + 1)), avail_h / (1.5 * float(2 * RADIUS) + 2.0))

func _board_center() -> Vector2:
	return Vector2(W / 2.0, top_y() + 170.0 * S + _hex_size() * 6.6)

func _cell_pos(q: int, r: int) -> Vector2:
	var size := _hex_size()
	return _board_center() + Vector2(size * 1.732 * (float(q) + float(r) * 0.5), size * 1.5 * float(r))

func _cell_at(pos: Vector2) -> Vector2i:
	var best := Vector2i(99, 99)
	var best_d := _hex_size() * 1.05
	for q in range(-RADIUS, RADIUS + 1):
		for r in range(-RADIUS, RADIUS + 1):
			if not _in_board(q, r):
				continue
			var d := pos.distance_to(_cell_pos(q, r))
			if d < best_d:
				best_d = d
				best = Vector2i(q, r)
	return best

func _tray_rect(i: int) -> Rect2:
	var tw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	var ty := bottom_y() - 252.0 * S
	return Rect2(margin() + float(i) * (tw + 12.0 * S), ty, tw, 190.0 * S)

func _tray_at(pos: Vector2) -> int:
	for i in tray.size():
		if _tray_rect(i).has_point(pos):
			return i
	return -1

func game_press(pos: Vector2) -> void:
	if finished:
		return
	var ti := _tray_at(pos)
	if ti >= 0 and not bool(tray[ti]["used"]):
		selected = ti
		dragging = true
		drag_moved = false
		drag_pos = pos
		play_sfx("click", 1.2)
		return
	if selected >= 0:
		var cell := _cell_at(pos)
		if cell.x != 99:
			_place(selected, cell.x, cell.y)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging:
		drag_pos = pos
		if pos.y < _tray_rect(0).position.y - 10.0 * S:
			drag_moved = true

func game_release(pos: Vector2) -> void:
	if dragging and drag_moved and selected >= 0 and not finished:
		var cell := _cell_at(pos)
		if cell.x != 99:
			_place(selected, cell.x, cell.y)
	dragging = false
	drag_moved = false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or finished:
		return
	match keycode:
		KEY_1:
			selected = 0
		KEY_2:
			selected = 1
		KEY_3:
			selected = 2

func _draw_piece_at(shape_idx: int, color_idx: int, center: Vector2, size: float, alpha: float) -> void:
	# centre the shape on its centroid
	var cx := 0.0
	var cy := 0.0
	for off in SHAPES[shape_idx]:
		cx += size * 1.732 * (float(off[0]) + float(off[1]) * 0.5)
		cy += size * 1.5 * float(off[1])
	var n := float(SHAPES[shape_idx].size())
	var origin := center - Vector2(cx / n, cy / n)
	for off in SHAPES[shape_idx]:
		var p := origin + Vector2(size * 1.732 * (float(off[0]) + float(off[1]) * 0.5), size * 1.5 * float(off[1]))
		_draw_hex(p, size * 0.94, Color(PIECE_COLORS[color_idx], alpha), Color(1, 1, 1, 0.8 * alpha))

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	chip(Rect2(W / 2.0 - 190.0 * S, y - 27.0 * S, 380.0 * S, 54.0 * S), "LINES  " + str(mini(lines_done, lines_target)) + " / " + str(lines_target), 28.0)
	# progress pips
	for i in lines_target:
		var c := Vector2(W / 2.0 - float(lines_target - 1) * 20.0 * S + i * 40.0 * S, y + 56.0 * S)
		draw_circle(c, 11.0 * S, col("accent2") if i < lines_done else Color(1, 1, 1, 0.22))
	var size := _hex_size()
	# ghost preview for selected piece under drag / last touch
	var ghost_cell := Vector2i(99, 99)
	if selected >= 0 and dragging and drag_moved:
		ghost_cell = _cell_at(drag_pos)
	# board cells
	for q in range(-RADIUS, RADIUS + 1):
		for r in range(-RADIUS, RADIUS + 1):
			if not _in_board(q, r):
				continue
			var p := _cell_pos(q, r)
			var k := _key(q, r)
			if filled.has(k):
				_draw_hex(p, size * 0.94, PIECE_COLORS[int(filled[k])], Color(1, 1, 1, 0.55))
			else:
				_draw_hex(p, size * 0.94, Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.28))
	# clear flash rings
	for f in clear_flash:
		var parts := str(f["key"]).split(",")
		if parts.size() == 2:
			var p := _cell_pos(int(parts[0]), int(parts[1]))
			var t := float(f["t"]) / 0.45
			draw_arc(p, size * (0.5 + t * 0.8), 0, TAU, 24, Color(1, 1, 1, 1.0 - t), 4.0 * S)
	# ghost
	if ghost_cell.x != 99 and selected >= 0 and selected < tray.size():
		var shape_idx := int(tray[selected]["shape"])
		var ok := _can_place(shape_idx, ghost_cell.x, ghost_cell.y)
		for off in SHAPES[shape_idx]:
			var q := ghost_cell.x + int(off[0])
			var r := ghost_cell.y + int(off[1])
			if _in_board(q, r):
				_draw_hex(_cell_pos(q, r), size * 0.94, Color(0.2, 1, 0.5, 0.55) if ok else Color(1, 0.25, 0.25, 0.55), Color.WHITE)
	# tray
	text_center("YOUR PIECES — tap one, then tap the board", Vector2(W / 2.0, _tray_rect(0).position.y - 30.0 * S), 26.0 * S, Color(1, 1, 1, 0.8), W - 60.0 * S)
	for i in tray.size():
		var rect := _tray_rect(i)
		var is_sel := i == selected
		rr(rect, Color(col("panel"), 0.95), 22.0 * S, col("accent") if is_sel else Color(1, 1, 1, 0.25), 4 if is_sel else 2)
		if bool(tray[i]["used"]):
			text_center("USED", rect.get_center(), 30.0 * S, Color(1, 1, 1, 0.35), rect.size.x)
		elif not (dragging and drag_moved and is_sel):
			_draw_piece_at(int(tray[i]["shape"]), int(tray[i]["color"]), rect.get_center(), size * 0.62, 1.0)
	# dragged piece follows finger
	if dragging and drag_moved and selected >= 0 and selected < tray.size():
		_draw_piece_at(int(tray[selected]["shape"]), int(tray[selected]["color"]), drag_pos - Vector2(0, size * 1.2), size, 0.9)
