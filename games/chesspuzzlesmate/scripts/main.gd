extends "res://scripts/framework.gd"
# Chess Puzzles Mate — find the checkmate in one. Tap a white piece, then its target square.

# Board: board[y][x], y=0 is rank 8 (top). Uppercase = White, lowercase = Black, "" = empty.
var board: Array = []
var selected := Vector2i(-1, -1)
var cursor := Vector2i(4, 6)
var legal_targets: Array = []
var attempts: int = 3
var puzzle_idx: int = 0
var total_score: int = 0
var hints_used: int = 0
var hint_square := Vector2i(-1, -1)
var solved: bool = false
var elapsed: float = 0.0
var captured: Array = []

# Each puzzle: placement "K g1, R d1, k g8, p f7 ..." and one known mating move "d1d8".
const PUZZLES := [
	{"name": "Back Rank Rook", "pieces": "K g1,R d1,k g8,p f7,p g7,p h7", "sol": "d1d8"},
	{"name": "Queen in the Corner", "pieces": "K h6,Q g6,k h8", "sol": "g6g7"},
	{"name": "Mirror Queen", "pieces": "K a6,Q b6,k a8", "sol": "b6b7"},
	{"name": "Queen Climbs the File", "pieces": "K g6,Q h2,k h8", "sol": "h2h7"},
	{"name": "Queen Climbs Mirror", "pieces": "K b6,Q a2,k a8", "sol": "a2a7"},
	{"name": "Anastasia's Mate", "pieces": "K e1,N e7,R h1,P g6,k h8,p g7,p h7", "sol": "h1h7"},
	{"name": "Anastasia Mirror", "pieces": "K e1,N d7,R a1,P b6,k a8,p b7,p a7", "sol": "a1a7"},
	{"name": "Bishop's Battery", "pieces": "K g1,B c2,Q d3,k h8,p g7,p h7", "sol": "d3h7"},
	{"name": "Battery Mirror", "pieces": "K g1,B f2,Q e3,k a8,p b7,p a7", "sol": "e3a7"},
	{"name": "Pawn Promotes", "pieces": "K g6,P f7,k h8", "sol": "f7f8"},
	{"name": "Pawn Promotes Left", "pieces": "K b6,P c7,k a8", "sol": "c7c8"},
	{"name": "Rook and Bishop", "pieces": "K f7,R g1,B e4,k h8", "sol": "g1g8"},
	{"name": "Queen and Bishop", "pieces": "K e6,Q d5,B h6,k e8", "sol": "d5d7"},
	{"name": "Pawn Guards the Queen", "pieces": "K g1,Q h6,P f6,k h8,p g7,p h7", "sol": "h6g7"},
	{"name": "Two Rooks Ladder", "pieces": "K g1,R a1,R b2,k g8,p f7,p g7,p h7", "sol": "a1a8"},
	{"name": "Queen Takes the Pawn", "pieces": "K e1,Q d3,N g5,B h6,k g8,p f7,p h7", "sol": "d3h7"},
]

func config() -> Dictionary:
	return {
		"title": "Chess Puzzles Mate",
		"tagline": "White to move — find the checkmate in one!",
		"howto": "Every puzzle is White to move and mate in ONE move.\n\nTap a white piece to see where it can go, then tap the target square. A wrong move costs one of your 3 stars. The HINT button glows the piece that delivers mate (but costs points).\n\nPawns promote to a queen automatically. Keyboard: arrows move the cursor, Enter selects, H = hint.",
		"seed": 2601, "sfx_base": 392.0,
		"music_notes": [392.0, 440.0, 523.3, 587.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#2b1d3a"), "bg_bottom": Color("#4a2c50"), "accent": Color("#e8b34b"), "accent2": Color("#7fd4c1"), "panel": Color("#3a2748")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 4:
		for j in 4:
			var colr := Color("#f0d9b5") if (i + j) % 2 == 0 else Color("#b58863")
			draw_rect(Rect2(c + Vector2(-r + i * r * 0.5, -r + j * r * 0.5), Vector2(r * 0.5, r * 0.5)), colr)
	_draw_piece(c + Vector2(-r * 0.25, -r * 0.25), r * 0.42, "Q")
	_draw_piece(c + Vector2(r * 0.25, r * 0.25), r * 0.42, "k")

func _sq_name(x: int, y: int) -> String:
	return "abcdefgh".substr(x, 1) + str(8 - y)

func _parse_sq(s: String) -> Vector2i:
	return Vector2i("abcdefgh".find(s.substr(0, 1)), 8 - int(s.substr(1, 1)))

func _load_puzzle(idx: int) -> void:
	board.clear()
	for y in 8:
		var row: Array = []
		for x in 8:
			row.append("")
		board.append(row)
	var spec: String = str(PUZZLES[idx]["pieces"])
	for part in spec.split(","):
		var bits := part.strip_edges().split(" ")
		var p := _parse_sq(bits[1])
		board[p.y][p.x] = bits[0]
	selected = Vector2i(-1, -1)
	legal_targets.clear()
	hint_square = Vector2i(-1, -1)
	solved = false
	captured.clear()

func game_start() -> void:
	if level == 1:
		total_score = 0
	puzzle_idx = (level - 1) % PUZZLES.size()
	attempts = 3
	hints_used = 0
	elapsed = 0.0
	_load_puzzle(puzzle_idx)
	score = total_score
	set_hint("White to move: mate in 1! Tap a white piece")

func setup_demo() -> void:
	total_score = 450
	score = 450
	attempts = 3
	elapsed = 26.0
	# Select the mating piece so its targets glow in the screenshot.
	var sol: String = str(PUZZLES[puzzle_idx]["sol"])
	var from := _parse_sq(sol.substr(0, 2))
	_select(from)

# ---------- chess logic ----------
func _is_white(piece: String) -> bool:
	return piece != "" and piece == piece.to_upper()

func _inside(x: int, y: int) -> bool:
	return x >= 0 and x < 8 and y >= 0 and y < 8

func _moves_for(b: Array, x: int, y: int) -> Array:
	# Pseudo-legal moves (no castling / en passant; puzzles never need them).
	var piece: String = str(b[y][x])
	var out: Array = []
	if piece == "":
		return out
	var white := _is_white(piece)
	var kind := piece.to_upper()
	var dirs: Array = []
	var sliding := false
	match kind:
		"K":
			dirs = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]
		"N":
			dirs = [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]
		"R":
			dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]]
			sliding = true
		"B":
			dirs = [[1, 1], [1, -1], [-1, 1], [-1, -1]]
			sliding = true
		"Q":
			dirs = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]
			sliding = true
		"P":
			var fwd := -1 if white else 1
			var start_row := 6 if white else 1
			if _inside(x, y + fwd) and str(b[y + fwd][x]) == "":
				out.append(Vector2i(x, y + fwd))
				if y == start_row and str(b[y + fwd * 2][x]) == "":
					out.append(Vector2i(x, y + fwd * 2))
			for dx in [-1, 1]:
				var nx: int = x + int(dx)
				var ny := y + fwd
				if _inside(nx, ny):
					var t: String = str(b[ny][nx])
					if t != "" and _is_white(t) != white:
						out.append(Vector2i(nx, ny))
			return out
	for d in dirs:
		var nx := x
		var ny := y
		while true:
			nx += int(d[0])
			ny += int(d[1])
			if not _inside(nx, ny):
				break
			var t: String = str(b[ny][nx])
			if t == "":
				out.append(Vector2i(nx, ny))
			else:
				if _is_white(t) != white:
					out.append(Vector2i(nx, ny))
				break
			if not sliding:
				break
	return out

func _attacked(b: Array, x: int, y: int, by_white: bool) -> bool:
	for yy in 8:
		for xx in 8:
			var p: String = str(b[yy][xx])
			if p == "" or _is_white(p) != by_white:
				continue
			if p.to_upper() == "P":
				var fwd := -1 if by_white else 1
				if y == yy + fwd and abs(x - xx) == 1:
					return true
			elif Vector2i(x, y) in _moves_for(b, xx, yy):
				return true
	return false

func _king_pos(b: Array, white: bool) -> Vector2i:
	var target := "K" if white else "k"
	for y in 8:
		for x in 8:
			if str(b[y][x]) == target:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _apply(b: Array, from: Vector2i, to: Vector2i) -> Array:
	var nb: Array = []
	for y in 8:
		nb.append((b[y] as Array).duplicate())
	var piece: String = str(nb[from.y][from.x])
	nb[from.y][from.x] = ""
	if piece == "P" and to.y == 0:
		piece = "Q"
	elif piece == "p" and to.y == 7:
		piece = "q"
	nb[to.y][to.x] = piece
	return nb

func _is_mate_after(from: Vector2i, to: Vector2i) -> bool:
	var nb := _apply(board, from, to)
	var kp := _king_pos(nb, false)
	if kp.x < 0 or not _attacked(nb, kp.x, kp.y, true):
		return false
	# Black must have no move that escapes check.
	for y in 8:
		for x in 8:
			var p: String = str(nb[y][x])
			if p == "" or _is_white(p):
				continue
			for mv in _moves_for(nb, x, y):
				var dest: Vector2i = mv
				if str(nb[dest.y][dest.x]) == "K":
					continue
				var nb2 := _apply(nb, Vector2i(x, y), dest)
				var kp2 := _king_pos(nb2, false)
				if kp2.x >= 0 and not _attacked(nb2, kp2.x, kp2.y, true):
					return false
	return true

# ---------- interaction ----------
func board_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), H - top_y() - 430.0 * S)
	return Rect2(W / 2.0 - size / 2.0, top_y() + 196.0 * S, size, size)

func _square_at(pos: Vector2) -> Vector2i:
	var br := board_rect()
	if not br.has_point(pos):
		return Vector2i(-1, -1)
	var cell := br.size.x / 8.0
	return Vector2i(clampi(int((pos.x - br.position.x) / cell), 0, 7), clampi(int((pos.y - br.position.y) / cell), 0, 7))

func _select(sq: Vector2i) -> void:
	selected = sq
	cursor = sq
	legal_targets.clear()
	for mv in _moves_for(board, sq.x, sq.y):
		var dest: Vector2i = mv
		if str(board[dest.y][dest.x]) != "k":
			legal_targets.append(dest)
	play_sfx("click", 1.2)

func _try_move(to: Vector2i) -> void:
	var piece: String = str(board[selected.y][selected.x])
	if _is_mate_after(selected, to):
		var taken: String = str(board[to.y][to.x])
		if taken != "":
			captured.append(taken)
		board = _apply(board, selected, to)
		solved = true
		selected = Vector2i(-1, -1)
		legal_targets.clear()
		var gain := maxi(100, 500 - hints_used * 120 - (3 - attempts) * 80 - int(elapsed) * 2)
		total_score += gain
		score = total_score
		play_sfx("match", 1.2)
		var br := board_rect()
		var cell := br.size.x / 8.0
		burst(br.position + Vector2((to.x + 0.5) * cell, (to.y + 0.5) * cell), col("accent"), 26, 300.0)
		floater(br.position + Vector2((to.x + 0.5) * cell, to.y * cell), "CHECKMATE +" + str(gain), col("accent2"))
		finish_game(true, str(PUZZLES[puzzle_idx]["name"]) + " solved with " + piece + " to " + _sq_name(to.x, to.y) + ". Brilliant!", "Checkmate!")
	else:
		attempts -= 1
		add_shake(9.0)
		play_sfx("hit", 0.8)
		if attempts <= 0:
			finish_game(false, "Out of stars. The mate was " + _solution_text() + ". Study the board and try again!", "No Mate Found")
		else:
			set_hint("Not mate — " + str(attempts) + (" star left" if attempts == 1 else " stars left"))

func _solution_text() -> String:
	var sol: String = str(PUZZLES[puzzle_idx]["sol"])
	var from := _parse_sq(sol.substr(0, 2))
	# Piece letter from the original placement (board may be unchanged, wrong moves never apply).
	var piece: String = str(board[from.y][from.x])
	if piece == "":
		piece = "piece"
	return piece + " " + sol.substr(0, 2) + " to " + sol.substr(2, 2)

func game_press(pos: Vector2) -> void:
	if solved:
		return
	var sq := _square_at(pos)
	if sq.x < 0:
		return
	cursor = sq
	var piece: String = str(board[sq.y][sq.x])
	if selected.x >= 0 and sq in legal_targets:
		_try_move(sq)
	elif piece != "" and _is_white(piece):
		if sq == selected:
			selected = Vector2i(-1, -1)
			legal_targets.clear()
			play_sfx("click", 0.9)
		else:
			_select(sq)
	else:
		play_sfx("click", 0.7)

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or solved:
		return
	match keycode:
		KEY_LEFT:
			cursor.x = maxi(0, cursor.x - 1)
		KEY_RIGHT:
			cursor.x = mini(7, cursor.x + 1)
		KEY_UP:
			cursor.y = maxi(0, cursor.y - 1)
		KEY_DOWN:
			cursor.y = mini(7, cursor.y + 1)
		KEY_ENTER, KEY_SPACE:
			var br := board_rect()
			var cell := br.size.x / 8.0
			game_press(br.position + Vector2((cursor.x + 0.5) * cell, (cursor.y + 0.5) * cell))
		KEY_H:
			game_button("hint")

func game_button(id: String) -> bool:
	if id == "hint" and not solved:
		hints_used += 1
		var sol: String = str(PUZZLES[puzzle_idx]["sol"])
		hint_square = _parse_sq(sol.substr(0, 2))
		_select(hint_square)
		set_hint("Hint: the glowing " + str(board[hint_square.y][hint_square.x]) + " delivers mate")
		play_sfx("pop", 1.3)
		return true
	return false

func game_update(delta: float) -> void:
	if not solved:
		elapsed += delta

# ---------- drawing ----------
func _draw_piece(c: Vector2, r: float, piece: String) -> void:
	var white := _is_white(piece)
	var body := Color("#fdf6e3") if white else Color("#2b2430")
	var ink := Color("#3a2a1a") if white else Color("#f5e6c8")
	var edge := Color("#8a6d3b") if white else Color("#0f0c14")
	# pedestal + body silhouette per piece kind
	draw_circle(c + Vector2(0, r * 0.62), r * 0.62, Color(0, 0, 0, 0.22))
	var kind := piece.to_upper()
	match kind:
		"K", "Q":
			var spikes := 5 if kind == "Q" else 3
			for i in spikes:
				var fx := lerpf(-0.62, 0.62, float(i) / float(maxi(1, spikes - 1)))
				var tip_y := -0.95 if kind == "Q" else -0.8
				draw_colored_polygon(PackedVector2Array([c + Vector2(fx * r - r * 0.16, -r * 0.25), c + Vector2(fx * r + r * 0.16, -r * 0.25), c + Vector2(fx * r, tip_y * r)]), body)
				draw_circle(c + Vector2(fx * r, tip_y * r), r * 0.11, col("accent") if white else Color("#c9a44c"))
			if kind == "K":
				draw_line(c + Vector2(0, -r * 1.18), c + Vector2(0, -r * 0.86), ink, r * 0.13)
				draw_line(c + Vector2(-r * 0.15, -r * 1.04), c + Vector2(r * 0.15, -r * 1.04), ink, r * 0.13)
		"R":
			for i in 3:
				var fx := lerpf(-0.55, 0.55, float(i) / 2.0)
				draw_rect(Rect2(c + Vector2(fx * r - r * 0.17, -r * 0.92), Vector2(r * 0.34, r * 0.42)), body)
		"B":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.2), c + Vector2(0, -r * 1.05), c + Vector2(r * 0.5, -r * 0.2)]), body)
			draw_line(c + Vector2(-r * 0.18, -r * 0.72), c + Vector2(r * 0.2, -r * 0.34), ink, r * 0.11)
		"N":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.35), c + Vector2(-r * 0.3, -r * 0.75), c + Vector2(r * 0.05, -r * 1.0), c + Vector2(r * 0.62, -r * 0.35), c + Vector2(r * 0.35, r * 0.05), c + Vector2(r * 0.55, r * 0.35)]), body)
			draw_circle(c + Vector2(r * 0.08, -r * 0.62), r * 0.1, ink)
		"P":
			draw_circle(c + Vector2(0, -r * 0.52), r * 0.36, body)
			draw_arc(c + Vector2(0, -r * 0.52), r * 0.36, 0, TAU, 24, edge, r * 0.07)
	# torso + base
	var torso := PackedVector2Array([c + Vector2(-r * 0.42, -r * 0.28), c + Vector2(r * 0.42, -r * 0.28), c + Vector2(r * 0.58, r * 0.42), c + Vector2(-r * 0.58, r * 0.42)])
	draw_colored_polygon(torso, body)
	rr(Rect2(c + Vector2(-r * 0.66, r * 0.4), Vector2(r * 1.32, r * 0.3)), body, r * 0.12, edge, 2)
	draw_line(c + Vector2(-r * 0.42, -r * 0.28), c + Vector2(-r * 0.58, r * 0.42), edge, r * 0.06)
	draw_line(c + Vector2(r * 0.42, -r * 0.28), c + Vector2(r * 0.58, r * 0.42), edge, r * 0.06)
	text_center(kind, c + Vector2(0, r * 0.1), r * 0.78, ink, r * 1.4)

func game_draw() -> void:
	hud("SCORE  " + str(score), "PUZZLE  " + str(level))
	var y := top_y() + 84.0 * S
	chip(Rect2(margin(), y, 300.0 * S, 56.0 * S), str(PUZZLES[puzzle_idx]["name"]).to_upper(), 23.0)
	# stars = attempts
	for i in 3:
		var c := Vector2(W - margin() - 150.0 * S + i * 52.0 * S, y + 28.0 * S)
		var pts := PackedVector2Array()
		for k in 10:
			var a := -PI / 2.0 + k * PI / 5.0
			var rad := (24.0 if k % 2 == 0 else 10.5) * S
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(pts, col("accent") if i < attempts else Color(1, 1, 1, 0.22))
	text_center("White to move  •  Mate in 1  •  " + str(int(elapsed)) + "s", Vector2(W / 2.0, y + 92.0 * S), 29.0 * S, Color.WHITE, W - 60.0 * S)
	var br := board_rect()
	var cell := br.size.x / 8.0
	# wooden frame
	rr(br.grow(16.0 * S), Color("#5d3a1e"), 18.0 * S, Color("#8a5a2e"), 3)
	rr(br.grow(7.0 * S), Color("#7a4a24"), 12.0 * S)
	for yy in 8:
		for xx in 8:
			var rect := Rect2(br.position + Vector2(xx * cell, yy * cell), Vector2(cell, cell))
			var light := (xx + yy) % 2 == 0
			draw_rect(rect, Color("#f0d9b5") if light else Color("#b58863"))
			if Vector2i(xx, yy) == hint_square and not solved:
				var pulse := 0.35 + 0.25 * sin(time * 6.0)
				draw_rect(rect, Color(col("accent2"), pulse))
			if Vector2i(xx, yy) == selected:
				draw_rect(rect, Color(col("accent"), 0.55))
			if Vector2i(xx, yy) == cursor and selected.x < 0:
				draw_rect(rect, Color(1, 1, 1, 0.18))
			# coordinates on edges
			var coord_col := Color("#b58863") if light else Color("#f0d9b5")
			if xx == 0:
				text_left(str(8 - yy), rect.position + Vector2(5.0 * S, 15.0 * S), 21.0 * S, coord_col)
			if yy == 7:
				text_right("abcdefgh".substr(xx, 1), rect.end - Vector2(5.0 * S, 13.0 * S), 21.0 * S, coord_col)
	# legal target markers
	for mv in legal_targets:
		var dest: Vector2i = mv
		var c := br.position + Vector2((dest.x + 0.5) * cell, (dest.y + 0.5) * cell)
		if str(board[dest.y][dest.x]) != "":
			draw_arc(c, cell * 0.44, 0, TAU, 36, Color("#c0392b", 0.9), 6.0 * S)
		else:
			draw_circle(c, cell * 0.15, Color(0.15, 0.45, 0.25, 0.65))
	# pieces
	for yy in 8:
		for xx in 8:
			var piece: String = str(board[yy][xx])
			if piece != "":
				var c := br.position + Vector2((xx + 0.5) * cell, (yy + 0.52) * cell)
				_draw_piece(c, cell * 0.4, piece)
	# turn indicator + captured
	var by := br.end.y + 58.0 * S
	draw_circle(Vector2(margin() + 20.0 * S, by), 17.0 * S, Color("#fdf6e3"))
	draw_arc(Vector2(margin() + 20.0 * S, by), 17.0 * S, 0, TAU, 24, Color("#8a6d3b"), 3.0 * S)
	text_left("WHITE TO MOVE", Vector2(margin() + 50.0 * S, by), 27.0 * S, Color.WHITE)
	if captured.size() > 0:
		text_right("Captured: " + ", ".join(captured).to_upper(), Vector2(W - margin(), by), 25.0 * S, Color(1, 1, 1, 0.85))
	var bw := minf(360.0 * S, W - 2.0 * margin())
	add_button("hint", Rect2(W / 2.0 - bw / 2.0, by + 42.0 * S, bw, 78.0 * S), "HINT  (-120 pts)", col("accent"), Color("#2b1d3a"), 32.0)
