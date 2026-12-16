extends "res://scripts/framework.gd"
# Checkers Board King — full English draughts vs a minimax AI.
# Forced captures, multi-jumps must continue, men move/capture forward,
# short kings move/capture one square on any diagonal, kinging on the far rank.
# No legal move loses. Board values: 1/2 = white man/king, -1/-2 = black.

var board: Array = [] # 64 ints, index y*8+x, y=0 top (black home)
var selected := Vector2i(-1, -1)
var legal_dests: Array = [] # destinations for selected (stepwise)
var must_continue := Vector2i(-1, -1) # piece locked into a multi-jump
var white_turn: bool = true
var ended: bool = false
var ai_queue: Array = [] # board snapshots to animate
var ai_timer: float = -1.0
var ai_stage: int = 0 # 0 idle, 1 waiting to compute, 2 animating
var ai_captured: bool = false
var move_no: int = 1
var king_only_moves: int = 0
var total_ply: int = 0
var status_text: String = ""
var last_capture_at := Vector2i(-1, -1)

func config() -> Dictionary:
	return {
		"title": "Checkers Board King",
		"tagline": "Forced jumps, multi-jumps, crowned kings!",
		"howto": "You are the light pieces at the bottom, moving up. Tap a piece, then a highlighted square.\n\nCaptures are FORCED: if you can jump, you must — and a multi-jump must continue with the same piece while jumps remain. Men move and capture diagonally forward; reach the far rank to be crowned. Kings move and capture one square on any diagonal.\n\nWin by capturing all enemy pieces or leaving them with no move. After a long king-only endgame you may offer a draw. The AI searches deeper each level.",
		"seed": 14969, "sfx_base": 440.0,
		"music_notes": [349.2, 440.0, 523.3, 659.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#3a1f14"), "bg_bottom": Color("#5c331e"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#46281a")},
		"over_demo": "The board king keeps the crown this time — jump back in!",
	}

func game_start() -> void:
	board.clear()
	for i in 64:
		board.append(0)
	for y in 8:
		for x in 8:
			if (x + y) % 2 == 1:
				if y < 3:
					board[y * 8 + x] = -1
				elif y > 4:
					board[y * 8 + x] = 1
	selected = Vector2i(-1, -1)
	legal_dests.clear()
	must_continue = Vector2i(-1, -1)
	white_turn = true
	ended = false
	ai_queue.clear()
	ai_timer = -1.0
	ai_stage = 0
	move_no = 1
	king_only_moves = 0
	total_ply = 0
	last_capture_at = Vector2i(-1, -1)
	status_text = "Your move — light pieces move up"
	set_hint("Tap a light piece to see its moves")

# ---------- rules ----------
func _inside(x: int, y: int) -> bool:
	return x >= 0 and x < 8 and y >= 0 and y < 8

func _dirs(piece: int) -> Array:
	if absi(piece) == 2:
		return [[1, 1], [1, -1], [-1, 1], [-1, -1]]
	var fwd := -1 if piece > 0 else 1
	return [[1, fwd], [-1, fwd]]

func _captures_from(b: Array, x: int, y: int) -> Array:
	# [{to:Vector2i, over:Vector2i}]
	var piece: int = int(b[y * 8 + x])
	var out: Array = []
	if piece == 0:
		return out
	for d in _dirs(piece):
		var mx: int = x + int(d[0])
		var my: int = y + int(d[1])
		var tx: int = x + int(d[0]) * 2
		var ty: int = y + int(d[1]) * 2
		if _inside(tx, ty):
			var mid: int = int(b[my * 8 + mx])
			if mid != 0 and signi(mid) != signi(piece) and int(b[ty * 8 + tx]) == 0:
				out.append({"to": Vector2i(tx, ty), "over": Vector2i(mx, my)})
	return out

func _steps_from(b: Array, x: int, y: int) -> Array:
	var piece: int = int(b[y * 8 + x])
	var out: Array = []
	if piece == 0:
		return out
	for d in _dirs(piece):
		var tx: int = x + int(d[0])
		var ty: int = y + int(d[1])
		if _inside(tx, ty) and int(b[ty * 8 + tx]) == 0:
			out.append(Vector2i(tx, ty))
	return out

func _any_capture(b: Array, white: bool) -> bool:
	for i in 64:
		var p: int = int(b[i])
		if p != 0 and (p > 0) == white and not _captures_from(b, i % 8, i / 8).is_empty():
			return true
	return false

func _apply_step(b: Array, from: Vector2i, to: Vector2i) -> Array:
	# One step or one jump; returns new board (kinging applied).
	var nb := b.duplicate()
	var piece: int = int(nb[from.y * 8 + from.x])
	nb[from.y * 8 + from.x] = 0
	if absi(to.x - from.x) == 2:
		var over := Vector2i((from.x + to.x) / 2, (from.y + to.y) / 2)
		nb[over.y * 8 + over.x] = 0
	if piece == 1 and to.y == 0:
		piece = 2
	elif piece == -1 and to.y == 7:
		piece = -2
	nb[to.y * 8 + to.x] = piece
	return nb

func _full_moves(b: Array, white: bool) -> Array:
	# Complete legal moves: {path:[Vector2i...], board:result, captures:int}
	# Capture sequences are extended while jumps remain (multi-jump rule).
	var out: Array = []
	var captures_exist := _any_capture(b, white)
	for i in 64:
		var p: int = int(b[i])
		if p == 0 or (p > 0) != white:
			continue
		var from := Vector2i(i % 8, i / 8)
		if captures_exist:
			_extend_captures(b, from, [from], 0, out)
		else:
			for dest_v in _steps_from(b, from.x, from.y):
				var dest: Vector2i = dest_v
				out.append({"path": [from, dest], "board": _apply_step(b, from, dest), "captures": 0})
	return out

func _extend_captures(b: Array, pos: Vector2i, path: Array, caps: int, out: Array) -> void:
	var caps_here := _captures_from(b, pos.x, pos.y)
	if caps_here.is_empty():
		if caps > 0:
			out.append({"path": path.duplicate(), "board": b, "captures": caps})
		return
	var was_man := absi(int(b[pos.y * 8 + pos.x])) == 1
	for cap in caps_here:
		var dest: Vector2i = cap["to"]
		var nb := _apply_step(b, pos, dest)
		var crowned := was_man and absi(int(nb[dest.y * 8 + dest.x])) == 2
		var npath := path.duplicate()
		npath.append(dest)
		if crowned:
			# Kinging ends the turn in English draughts.
			out.append({"path": npath, "board": nb, "captures": caps + 1})
		else:
			_extend_captures(nb, dest, npath, caps + 1, out)

func _count(b: Array, white: bool) -> int:
	var n := 0
	for p in b:
		if int(p) != 0 and (int(p) > 0) == white:
			n += 1
	return n

func _evaluate(b: Array) -> float:
	# White perspective.
	var s := 0.0
	for i in 64:
		var p: int = int(b[i])
		if p == 0:
			continue
		var x := i % 8
		var y := i / 8
		var v := 100.0 if absi(p) == 1 else 178.0
		if absi(p) == 1:
			v += (7 - y) * 4.0 if p > 0 else y * 4.0 # advancement
			if (p > 0 and y == 7) or (p < 0 and y == 0):
				v += 6.0 # back-rank guard
		if x >= 2 and x <= 5 and y >= 2 and y <= 5:
			v += 5.0 # centre
		s += v if p > 0 else -v
	return s

func _search(b: Array, white: bool, depth: int, alpha: float, beta: float) -> float:
	var moves := _full_moves(b, white)
	if moves.is_empty():
		return -100000.0 - depth * 10.0
	if depth <= 0:
		# capture extension: keep searching while a capture is on
		if _any_capture(b, white) and depth > -4:
			pass
		else:
			var ev := _evaluate(b)
			return ev if white else -ev
	moves.sort_custom(func(a, c): return int(a["captures"]) > int(c["captures"]))
	var best := -1000000.0
	for mv in moves:
		var s := -_search(mv["board"], not white, depth - 1, -beta, -alpha)
		best = maxf(best, s)
		alpha = maxf(alpha, s)
		if alpha >= beta:
			break
	return best

func _ai_depth() -> int:
	return clampi(3 + level, 4, 6)

func _ai_move() -> void:
	var moves := _full_moves(board, false)
	if moves.is_empty():
		return
	var depth := _ai_depth()
	var best_mv: Dictionary = moves[0]
	var best_s := -1000000.0
	var alpha := -1000000.0
	moves.sort_custom(func(a, c): return int(a["captures"]) > int(c["captures"]))
	for mv in moves:
		var s := -_search(mv["board"], true, depth - 1, -1000000.0, -alpha)
		s += rng.randf_range(0.0, 3.0)
		if s > best_s:
			best_s = s
			best_mv = mv
		alpha = maxf(alpha, s)
	# animate the AI move step by step
	var path: Array = best_mv["path"]
	var cur := board
	ai_queue.clear()
	for i in range(1, path.size()):
		cur = _apply_step(cur, path[i - 1], path[i])
		ai_queue.append(cur)
	ai_captured = int(best_mv["captures"]) > 0
	ai_stage = 2
	ai_timer = 0.45
	status_text = "Black jumps!" if int(best_mv["captures"]) > 0 else "Black moves"

# ---------- flow ----------
func _after_turn(mover_white: bool, captured: bool, moved_king_only: bool) -> void:
	total_ply += 1
	if captured or not moved_king_only:
		king_only_moves = 0
	else:
		king_only_moves += 1
	var next_white := not mover_white
	if _count(board, next_white) == 0 or _full_moves(board, next_white).is_empty():
		ended = true
		if mover_white:
			var bonus := 400 + _count(board, true) * 40
			add_score(bonus)
			finish_game(true, "Black has no move left. You kept " + str(_count(board, true)) + " piece(s). Bonus +" + str(bonus) + "!", "Board King!")
		else:
			finish_game(false, "You have no legal move left — in draughts that loses. Protect your pieces and jump back in!", "No Moves Left")
		return
	if total_ply >= 240:
		ended = true
		add_score(100)
		finish_game(false, "A marathon game reaches the move cap — honours even. A draw.", "Draw")
		return
	white_turn = next_white
	if mover_white:
		status_text = "Black is thinking..."
		ai_timer = 0.6
		ai_stage = 1
		ai_queue.clear()
	else:
		move_no += 1
		status_text = "You must jump!" if _any_capture(board, true) else "Your move"

func game_update(delta: float) -> void:
	if ended or ai_timer < 0.0:
		return
	ai_timer -= delta
	if ai_timer > 0.0:
		return
	if ai_stage == 1:
		_ai_move()
		return
	if not ai_queue.is_empty():
		var before_white := _count(board, true)
		board = ai_queue.pop_front()
		play_sfx("pop", 0.85)
		if _count(board, true) < before_white:
			play_sfx("hit", 0.9)
			add_shake(3.0)
		ai_timer = 0.45 if not ai_queue.is_empty() else 0.25
		return
	# AI animation finished
	ai_stage = 0
	ai_timer = -1.0
	_after_turn(false, ai_captured, _only_kings(board))

func _only_kings(b: Array) -> bool:
	for p in b:
		if absi(int(p)) == 1:
			return false
	return true

func board_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), H - top_y() - 400.0 * S)
	return Rect2(W / 2.0 - size / 2.0, top_y() + 180.0 * S, size, size)

func _cell_center(sq: Vector2i) -> Vector2:
	var br := board_rect()
	var cell := br.size.x / 8.0
	return br.position + Vector2((sq.x + 0.5) * cell, (sq.y + 0.5) * cell)

func _refresh_dests() -> void:
	legal_dests.clear()
	if selected.x < 0:
		return
	if must_continue.x >= 0 or _any_capture(board, true):
		for cap in _captures_from(board, selected.x, selected.y):
			legal_dests.append(cap["to"])
	else:
		legal_dests = _steps_from(board, selected.x, selected.y)

func game_press(pos: Vector2) -> void:
	if ended or not white_turn or ai_timer >= 0.0:
		return
	var br := board_rect()
	if not br.has_point(pos):
		return
	var cell := br.size.x / 8.0
	var sq := Vector2i(clampi(int((pos.x - br.position.x) / cell), 0, 7), clampi(int((pos.y - br.position.y) / cell), 0, 7))
	var piece: int = int(board[sq.y * 8 + sq.x])
	if selected.x >= 0 and sq in legal_dests:
		_player_step(sq)
		return
	if piece > 0:
		if must_continue.x >= 0 and sq != must_continue:
			set_hint("Multi-jump: keep jumping with the same piece!")
			play_sfx("hit", 0.8)
			return
		if _any_capture(board, true) and _captures_from(board, sq.x, sq.y).is_empty():
			set_hint("A jump is available — captures are forced!")
			play_sfx("hit", 0.8)
			return
		selected = sq
		_refresh_dests()
		play_sfx("click", 1.2)
	else:
		play_sfx("click", 0.7)

func _player_step(dest: Vector2i) -> void:
	var from := selected
	var piece: int = int(board[from.y * 8 + from.x])
	var was_man := absi(piece) == 1
	var is_capture := absi(dest.x - from.x) == 2
	board = _apply_step(board, from, dest)
	play_sfx("pop", 1.1)
	if is_capture:
		add_score(30)
		last_capture_at = dest
		burst(_cell_center(dest), col("accent2"), 12, 190.0)
		floater(_cell_center(dest) + Vector2(0, -34.0 * S), "Jump +30", col("accent2"))
	var crowned := was_man and absi(int(board[dest.y * 8 + dest.x])) == 2
	if crowned:
		add_score(50)
		floater(_cell_center(dest) + Vector2(0, -34.0 * S), "Crowned +50", col("accent2"))
		play_sfx("coin", 1.1)
	# multi-jump continuation (not after crowning)
	if is_capture and not crowned and not _captures_from(board, dest.x, dest.y).is_empty():
		must_continue = dest
		selected = dest
		_refresh_dests()
		status_text = "Jump again — multi-jump!"
		set_hint("Keep jumping with the same piece!")
		return
	must_continue = Vector2i(-1, -1)
	selected = Vector2i(-1, -1)
	legal_dests.clear()
	_after_turn(true, is_capture, _only_kings(board))

func game_button(id: String) -> bool:
	if id == "draw" and not ended and white_turn:
		if king_only_moves >= 30 or total_ply >= 120:
			ended = true
			add_score(100)
			finish_game(false, "Draw agreed after a long king endgame. Honours even!", "Draw Agreed")
		else:
			set_hint("Draw offers open in a long king-only endgame")
			play_sfx("hit", 0.85)
		return true
	return false

func setup_demo() -> void:
	score = 240
	move_no = 14
	# a lively mid-game: white to move with a double jump on offer
	board.clear()
	for i in 64:
		board.append(0)
	var whites := [[1, 6, 1], [3, 6, 1], [5, 6, 1], [2, 5, 1], [6, 5, 1], [4, 7, 2], [0, 5, 1], [7, 6, 1]]
	var blacks := [[2, 1, -1], [4, 1, -1], [6, 1, -1], [3, 2, -1], [5, 2, -2], [1, 2, -1], [7, 2, -1]]
	for p in whites:
		board[int(p[1]) * 8 + int(p[0])] = int(p[2])
	for p in blacks:
		board[int(p[1]) * 8 + int(p[0])] = int(p[2])
	# black man in jump range of the white man on (2,5): place at (3,4), landing (4,3) free
	board[4 * 8 + 3] = -1
	selected = Vector2i(2, 5)
	_refresh_dests()
	status_text = "You must jump!"
	white_turn = true

# ---------- drawing ----------
func _draw_checker(c: Vector2, r: float, piece: int, glow: bool) -> void:
	var white := piece > 0
	if glow:
		draw_circle(c, r * 1.22, Color(col("accent2"), 0.35 + 0.2 * sin(time * 6.0)))
	draw_circle(c + Vector2(0, r * 0.14), r, Color(0, 0, 0, 0.3))
	var base := Color("#f5e6c8") if white else Color("#33302e")
	var rim := Color("#c9a44c") if white else Color("#17150f")
	draw_circle(c, r, base)
	draw_arc(c, r * 0.97, 0, TAU, 40, rim, r * 0.09)
	draw_arc(c, r * 0.72, 0, TAU, 40, rim, r * 0.06)
	draw_arc(c, r * 0.5, 0, TAU, 36, Color(rim, 0.55), r * 0.05)
	draw_circle(c + Vector2(-r * 0.32, -r * 0.36), r * 0.2, Color(1, 1, 1, 0.5 if white else 0.22))
	if absi(piece) == 2:
		# crown
		var crown_col := Color("#b8860b") if white else Color("#ffd60a")
		var pts := PackedVector2Array()
		for i in 5:
			var fx := lerpf(-0.52, 0.52, float(i) / 4.0)
			var fy := -0.42 if i % 2 == 0 else -0.08
			pts.append(c + Vector2(fx * r, fy * r))
		pts.append(c + Vector2(r * 0.52, r * 0.3))
		pts.append(c + Vector2(-r * 0.52, r * 0.3))
		draw_colored_polygon(pts, crown_col)
		draw_circle(c + Vector2(0, r * 0.12), r * 0.11, col("accent"))

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 4:
		for j in 4:
			var colr := Color("#f0d9b5") if (i + j) % 2 == 0 else Color("#8a5a3b")
			draw_rect(Rect2(c + Vector2(-r + i * r * 0.5, -r + j * r * 0.5), Vector2(r * 0.5, r * 0.5)), colr)
	_draw_checker(c + Vector2(-r * 0.5, r * 0.5), r * 0.42, 2, true)
	_draw_checker(c + Vector2(r * 0.5, -r * 0.5), r * 0.42, -1, false)
	_draw_checker(c + Vector2(r * 0.5, r * 0.5), r * 0.42, 1, false)
	# jump arc arrow
	draw_arc(c + Vector2(0, r * 0.5), r * 0.5, PI, TAU, 28, col("accent2"), r * 0.08)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 84.0 * S
	chip(Rect2(margin(), y, 250.0 * S, 56.0 * S), "YOU  " + str(_count(board, true)) + " PIECES", 24.0)
	chip(Rect2(W - margin() - 250.0 * S, y, 250.0 * S, 56.0 * S), "BLACK  " + str(_count(board, false)) + " PIECES", 24.0)
	text_center(status_text, Vector2(W / 2.0, y + 92.0 * S), 30.0 * S, Color.WHITE, W - 60.0 * S)
	var br := board_rect()
	var cell := br.size.x / 8.0
	rr(br.grow(16.0 * S), Color("#4a2c14"), 18.0 * S, Color("#8a5a2e"), 3)
	rr(br.grow(7.0 * S), Color("#65401e"), 12.0 * S)
	var capture_pieces: Dictionary = {}
	if white_turn and not ended:
		for i in 64:
			if int(board[i]) > 0 and not _captures_from(board, i % 8, i / 8).is_empty():
				capture_pieces[i] = true
	for yy in 8:
		for xx in 8:
			var rect := Rect2(br.position + Vector2(xx * cell, yy * cell), Vector2(cell, cell))
			var dark := (xx + yy) % 2 == 1
			draw_rect(rect, Color("#8a5a3b") if dark else Color("#f0d9b5"))
			if Vector2i(xx, yy) == selected:
				draw_rect(rect, Color(col("accent2"), 0.45))
			if Vector2i(xx, yy) == must_continue:
				draw_rect(rect, Color(col("accent"), 0.4 + 0.18 * sin(time * 6.0)))
	for dest_v in legal_dests:
		var dest: Vector2i = dest_v
		var c := _cell_center(dest)
		draw_circle(c, cell * 0.17, Color(0.15, 0.55, 0.25, 0.8))
		draw_arc(c, cell * 0.3, 0, TAU, 30, Color(0.15, 0.55, 0.25, 0.55), 4.0 * S)
	for yy in 8:
		for xx in 8:
			var piece: int = int(board[yy * 8 + xx])
			if piece != 0:
				_draw_checker(_cell_center(Vector2i(xx, yy)), cell * 0.42, piece, capture_pieces.has(yy * 8 + xx))
	var by := br.end.y + 58.0 * S
	draw_circle(Vector2(margin() + 20.0 * S, by), 17.0 * S, Color("#f5e6c8") if white_turn else Color("#33302e"))
	draw_arc(Vector2(margin() + 20.0 * S, by), 17.0 * S, 0, TAU, 24, Color("#c9a44c"), 3.0 * S)
	text_left("YOUR MOVE" if white_turn else "BLACK MOVES", Vector2(margin() + 50.0 * S, by), 27.0 * S, Color.WHITE)
	text_right("Move " + str(move_no) + "  •  AI depth " + str(_ai_depth()), Vector2(W - margin(), by), 25.0 * S, Color(1, 1, 1, 0.88))
	if capture_pieces.size() > 0 and white_turn:
		text_center("Glowing pieces must jump!", Vector2(W / 2.0, by + 42.0 * S), 26.0 * S, col("accent2"), W - 60.0 * S)
	var bw := minf(360.0 * S, W - 2.0 * margin())
	var draw_ready := king_only_moves >= 30 or total_ply >= 120
	add_button("draw", Rect2(W / 2.0 - bw / 2.0, by + 70.0 * S, bw, 72.0 * S),
		"OFFER DRAW" if draw_ready else "DRAW (king endgame)", col("accent") if draw_ready else Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
