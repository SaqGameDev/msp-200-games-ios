extends "res://scripts/framework.gd"
# Tangram Shape Puzzles — the real 7 tans, drag + tap-to-rotate, coverage-checked wins.
# Silhouettes are unions of the 7 pieces in a known arrangement, so every
# puzzle is guaranteed solvable; win = sampled coverage of the silhouette.

const SQ2 := 1.41421356
# Canonical piece polygons in tangram units (small triangle legs = 1).
const SHAPES := [
	[Vector2(0, 0), Vector2(2, 0), Vector2(0, 2)],                    # large triangle
	[Vector2(0, 0), Vector2(2, 0), Vector2(0, 2)],                    # large triangle
	[Vector2(0, 0), Vector2(SQ2, 0), Vector2(0, SQ2)],                # medium triangle
	[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)],                    # small triangle
	[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)],                    # small triangle
	[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)],     # square
	[Vector2(0, 0), Vector2(SQ2, 0), Vector2(SQ2 + 0.5, 0.7071), Vector2(0.5, 0.7071)], # parallelogram
]
const PIECE_NAMES := ["Large Triangle", "Large Triangle", "Medium Triangle", "Small Triangle",
	"Small Triangle", "Square", "Parallelogram"]
const PIECE_COLORS := ["#e63946", "#f4842c", "#ffd60a", "#2ee66b", "#00c2ff", "#8b5cff", "#ff5da2"]
# Solution arrangements: per piece [center_x, center_y, rotation_degrees] in units.
const FIGURES := [
	{"name": "Pagoda House", "sol": [[0, -0.47, 45], [0, -1.18, 45], [0.53, 0.47, 90], [1.05, -1.3, 0], [-1.1, 1.35, 45], [-0.5, 0.5, 0], [0, 1.35, 0]]},
	{"name": "Sailboat", "sol": [[-0.75, -1.0, 90], [0, 0.85, 225], [0.75, -0.75, 270], [0.05, -1.95, 0], [-1.45, 0.65, 135], [0.95, 0.0, 0], [0, 0.55, 0]]},
	{"name": "Cat", "sol": [[0, 0.15, 45], [0, 1.1, 225], [1.6, 0.9, 135], [-0.6, -2.05, 45], [0.6, -2.05, 45], [0, -1.25, 45], [0, 1.55, 0]]},
	{"name": "Fish", "sol": [[0.9, 0, 135], [-0.9, 0, 315], [0, -1.5, 45], [-2.2, -0.8, 45], [0, 1.5, 225], [1.3, 0, 45], [0, 1.0, 0]]},
	{"name": "Bird", "sol": [[-0.6, 0, 315], [0.55, -0.75, 45], [1.55, -0.55, 135], [2.25, -0.85, 135], [-1.55, 0.85, 225], [0.35, 0.55, 45], [0.1, 1.45, 0]]},
	{"name": "Rocket", "sol": [[-0.85, 0.35, 90], [0.85, 0.35, 0], [0, -1.45, 45], [-0.4, 1.8, 225], [0.4, 1.8, 225], [0, -0.55, 0], [0, 0.65, 90]]},
]

var pieces: Array = [] # {pos, rot (45-deg steps), flip}
var figure: int = 0
var selected: int = -1
var drag_idx: int = -1
var drag_off: Vector2 = Vector2.ZERO
var press_pos: Vector2 = Vector2.ZERO
var press_time: float = 0.0
var moved: float = 0.0
var elapsed: float = 0.0
var show_ghost: bool = false
var coverage: float = 0.0
var ended: bool = false

func config() -> Dictionary:
	return {
		"title": "Tangram Shape Puzzles",
		"tagline": "Seven ancient pieces, endless silhouettes.",
		"howto": "Drag the 7 tangram pieces to fill the dark silhouette exactly — no overlaps, nothing spilling outside.\n\nTap a piece to rotate it 45 degrees, or use ROTATE. The parallelogram can also be FLIPped over. HINT shows a ghost of one solution. Fill at least 92% of the shape to win!",
		"seed": 14464, "sfx_base": 480.0,
		"music_notes": [293.7, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#2a2140"), "bg_bottom": Color("#1a1430"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#372b57")},
		"over_demo": "The silhouette is complete — beautiful!",
	}

func unit_px() -> float:
	return 84.0 * S

func board_center() -> Vector2:
	return Vector2(W / 2.0, top_y() + 356.0 * S)

func _centroid(shape: Array) -> Vector2:
	var c := Vector2.ZERO
	for p in shape:
		c += Vector2(p)
	return c / float(shape.size())

func piece_poly(i: int, center: Vector2, rot_steps: int, flip: bool) -> PackedVector2Array:
	var shape: Array = SHAPES[i]
	var cen := _centroid(shape)
	var ang := deg_to_rad(float(rot_steps) * 45.0)
	var pts := PackedVector2Array()
	for p in shape:
		var v: Vector2 = Vector2(p) - cen
		if flip:
			v.x = -v.x
		pts.append(center + v.rotated(ang) * unit_px())
	return pts

func solution_polys() -> Array:
	var out: Array = []
	var sol: Array = FIGURES[figure]["sol"]
	for i in 7:
		var s: Array = sol[i]
		out.append(piece_poly(i, board_center() + Vector2(float(s[0]), float(s[1])) * unit_px(),
			int(round(float(s[2]) / 45.0)), false))
	return out

func game_start() -> void:
	ended = false
	elapsed = 0.0
	selected = -1
	drag_idx = -1
	coverage = 0.0
	figure = (level - 1) % FIGURES.size()
	show_ghost = level == 1
	_scatter()
	set_hint("Build the " + str(FIGURES[figure]["name"]) + "! Tap a piece to rotate it.")

func _scatter() -> void:
	pieces.clear()
	# Two tidy rows in the lower half, each piece at a random 45-degree step.
	var spots := [Vector2(0.20, 0.68), Vector2(0.50, 0.66), Vector2(0.80, 0.68),
		Vector2(0.16, 0.86), Vector2(0.40, 0.88), Vector2(0.63, 0.87), Vector2(0.86, 0.86)]
	for i in 7:
		pieces.append({"pos": Vector2(spots[i].x * W, spots[i].y * H),
			"rot": rng.randi() % 8, "flip": false})

func game_update(delta: float) -> void:
	if not ended:
		elapsed += delta

func _time_str() -> String:
	var t := int(elapsed)
	return str(t / 60) + ":" + "%02d" % (t % 60)

func game_button(id: String) -> bool:
	if state != State.PLAY or ended:
		return false
	match id:
		"rotate":
			if selected >= 0:
				pieces[selected]["rot"] = (int(pieces[selected]["rot"]) + 1) % 8
				play_sfx("pop")
				_check_win()
			else:
				set_hint("Tap a piece first, then rotate it.")
			return true
		"flip":
			if selected == 6:
				pieces[6]["flip"] = not bool(pieces[6]["flip"])
				play_sfx("bounce")
				_check_win()
			elif selected >= 0:
				set_hint("Only the parallelogram needs flipping!")
				play_sfx("hit", 0.85)
			else:
				set_hint("Select the pink parallelogram to flip it.")
			return true
		"ghost":
			show_ghost = not show_ghost
			play_sfx("pop")
			return true
		"reset":
			_scatter()
			selected = -1
			coverage = 0.0
			play_sfx("bounce")
			set_hint("Pieces gathered. Build the " + str(FIGURES[figure]["name"]) + "!")
			return true
	return false

func _piece_at(pos: Vector2) -> int:
	for i in range(6, -1, -1):
		var p: Dictionary = pieces[i]
		var poly := piece_poly(i, Vector2(p["pos"]), int(p["rot"]), bool(p["flip"]))
		if Geometry2D.is_point_in_polygon(pos, poly):
			return i
	# Forgiving grab radius around centres.
	var best := -1
	var best_d := 74.0 * S
	for i in 7:
		var d := pos.distance_to(Vector2(pieces[i]["pos"]))
		if d < best_d:
			best_d = d
			best = i
	return best

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var i := _piece_at(pos)
	if i >= 0:
		drag_idx = i
		selected = i
		drag_off = Vector2(pieces[i]["pos"]) - pos
		press_pos = pos
		press_time = time
		moved = 0.0
		play_sfx("pop", 0.9)

func game_drag(pos: Vector2, relative: Vector2) -> void:
	if drag_idx >= 0:
		moved += relative.length()
		pieces[drag_idx]["pos"] = pos + drag_off

func game_release(pos: Vector2) -> void:
	if drag_idx < 0 or ended:
		drag_idx = -1
		return
	var p: Dictionary = pieces[drag_idx]
	# A short, still tap rotates instead of dragging.
	if moved < 14.0 * S and time - press_time < 0.45:
		p["rot"] = (int(p["rot"]) + 1) % 8
		play_sfx("pop", 1.15)
		floater(Vector2(p["pos"]) + Vector2(0, -70.0 * S), "45°", Color.WHITE)
	else:
		var pp: Vector2 = p["pos"]
		pp.x = clampf(pp.x, 60.0 * S, W - 60.0 * S)
		pp.y = clampf(pp.y, top_y() + 80.0 * S, bottom_y() - 120.0 * S)
		p["pos"] = pp
		play_sfx("bounce", 0.85)
	drag_idx = -1
	_check_win()

func _check_win() -> void:
	# Sample a grid over the silhouette bounds: count points inside the
	# silhouette that a piece covers, and piece-covered points outside it.
	var sols := solution_polys()
	var mine: Array = []
	for i in 7:
		var p: Dictionary = pieces[i]
		mine.append(piece_poly(i, Vector2(p["pos"]), int(p["rot"]), bool(p["flip"])))
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for poly in sols:
		for v in poly:
			lo = lo.min(v)
			hi = hi.max(v)
	lo -= Vector2(30, 30) * S
	hi += Vector2(30, 30) * S
	var step := 13.0 * S
	var inside := 0
	var covered := 0
	var spill := 0
	var y := lo.y
	while y <= hi.y:
		var x := lo.x
		while x <= hi.x:
			var pt := Vector2(x, y)
			var in_sol := false
			for poly in sols:
				if Geometry2D.is_point_in_polygon(pt, poly):
					in_sol = true
					break
			var in_mine := false
			for poly in mine:
				if Geometry2D.is_point_in_polygon(pt, poly):
					in_mine = true
					break
			if in_sol:
				inside += 1
				if in_mine:
					covered += 1
			elif in_mine:
				spill += 1
			x += step
		y += step
	if inside == 0:
		return
	coverage = float(covered) / float(inside)
	var spill_frac := float(spill) / float(inside)
	if coverage >= 0.92 and spill_frac <= 0.09 and not ended:
		ended = true
		var bonus := maxi(0, 500 - int(elapsed) * 2)
		add_score(400 + bonus)
		for i in 7:
			burst(Vector2(pieces[i]["pos"]), Color(PIECE_COLORS[i]), 14, 240.0)
		finish_game(true, "You built the " + str(FIGURES[figure]["name"]) + " in " + _time_str() +
			" (" + str(int(coverage * 100.0)) + "% coverage)! Bonus +" + str(bonus) + ".")
	elif coverage >= 0.55:
		set_hint(str(int(coverage * 100.0)) + "% filled — nearly there!")

func setup_demo() -> void:
	elapsed = 96.0
	show_ghost = false
	# Place four pieces exactly into the silhouette, leave three in the tray.
	var sol: Array = FIGURES[figure]["sol"]
	for i in [0, 2, 5, 6]:
		var s: Array = sol[i]
		pieces[i]["pos"] = board_center() + Vector2(float(s[0]), float(s[1])) * unit_px()
		pieces[i]["rot"] = int(round(float(s[2]) / 45.0))
		pieces[i]["flip"] = false
	selected = 1
	coverage = 0.58
	score = 250

# ---------- drawing ----------
func game_draw() -> void:
	hud("SCORE  " + str(score), _time_str())
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 120.0 * S, 54.0 * S),
		str(int(coverage * 100.0)) + "%", 26.0)
	# Board card behind the silhouette.
	var bc := board_center()
	var card := Rect2(margin(), top_y() + 76.0 * S, W - 2.0 * margin(), 566.0 * S)
	rr(card, Color(1, 1, 1, 0.07), 24.0 * S, Color(1, 1, 1, 0.20), 1)
	text_center("Build the " + str(FIGURES[figure]["name"]), Vector2(W / 2.0, card.position.y + 34.0 * S),
		32.0 * S, col("accent2"), card.size.x - 40.0 * S)
	# Silhouette (union of the solution pieces).
	var sols := solution_polys()
	for poly in sols:
		draw_colored_polygon(poly, Color("#14102a"))
	for poly in sols:
		var loop := PackedVector2Array(poly)
		loop.append(poly[0])
		draw_polyline(loop, Color(1, 1, 1, 0.30), 2.0 * S)
	if show_ghost:
		for i in 7:
			draw_colored_polygon(sols[i], Color(Color(PIECE_COLORS[i]), 0.30))
			var loop := PackedVector2Array(sols[i])
			loop.append(sols[i][0])
			draw_polyline(loop, Color(Color(PIECE_COLORS[i]), 0.85), 2.5 * S)
	# Tray label + pieces (selected/dragged last so they sit on top).
	text_left("PIECES — drag to move, tap to rotate", Vector2(margin(), H * 0.575), 23.0 * S, Color(1, 1, 1, 0.6))
	var order: Array = []
	for i in 7:
		if i != selected and i != drag_idx:
			order.append(i)
	if selected >= 0 and selected != drag_idx:
		order.append(selected)
	if drag_idx >= 0:
		order.append(drag_idx)
	for i in order:
		_draw_piece(i)
	# Controls.
	var by := bottom_y() - 86.0 * S
	var bw := (W - 2.0 * margin() - 3.0 * 14.0 * S) / 4.0
	var labels := [["rotate", "ROTATE"], ["flip", "FLIP"], ["ghost", "HINT: ON" if show_ghost else "HINT"], ["reset", "RESET"]]
	for i in 4:
		var active: bool = (labels[i][0] == "ghost" and show_ghost)
		add_button(labels[i][0], Rect2(margin() + float(i) * (bw + 14.0 * S), by, bw, 72.0 * S),
			labels[i][1], col("accent") if active else Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
	if selected >= 0:
		chip(Rect2(W / 2.0 - 170.0 * S, by - 62.0 * S, 340.0 * S, 48.0 * S),
			PIECE_NAMES[selected], 24.0)

func _draw_piece(i: int) -> void:
	var p: Dictionary = pieces[i]
	var center: Vector2 = p["pos"]
	var poly := piece_poly(i, center, int(p["rot"]), bool(p["flip"]))
	var shadow := PackedVector2Array()
	for v in poly:
		shadow.append(v + Vector2(0, 6.0 * S))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	var c := Color(PIECE_COLORS[i])
	draw_colored_polygon(poly, c)
	# Glossy inner copy scaled toward the centroid.
	var inner := PackedVector2Array()
	for v in poly:
		inner.append(center + (v - center) * 0.82 + Vector2(0, -4.0 * S))
	draw_colored_polygon(inner, Color(1, 1, 1, 0.16))
	var loop := PackedVector2Array(poly)
	loop.append(poly[0])
	draw_polyline(loop, c.darkened(0.35), 3.0 * S)
	if i == selected:
		draw_polyline(loop, Color.WHITE, 4.5 * S)
	draw_circle(center, 5.0 * S, Color(1, 1, 1, 0.75))

func draw_emblem(center: Vector2, r: float) -> void:
	# The classic tangram square, pieces in place.
	draw_circle(center, r, Color("#372b57"))
	var u := r * 0.62
	var origin := center - Vector2(2.0, 2.0) * u * 0.7071
	# Draw the 7 tans tiling a square rotated 0 degrees (unit grid coords).
	var tiles := [
		[[0, 0], [4, 0], [2, 2]], [[0, 0], [2, 2], [0, 4]], [[4, 2], [4, 4], [2, 4]],
		[[2, 2], [3, 3], [3, 1]], [[1, 3], [2, 4], [0, 4]],
		[[2, 2], [3, 3], [2, 4], [1, 3]], [[4, 0], [4, 2], [3, 3], [3, 1]]]
	var sc := r * 0.44
	for i in 7:
		var pts := PackedVector2Array()
		for v in tiles[i]:
			pts.append(center + Vector2(float(v[0]) - 2.0, float(v[1]) - 2.0) * sc)
		draw_colored_polygon(pts, Color(PIECE_COLORS[i]))
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		draw_polyline(loop, Color(0, 0, 0, 0.35), 2.5)
