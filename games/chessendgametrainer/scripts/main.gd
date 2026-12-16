extends "res://scripts/framework.gd"
# Chess Endgame Trainer — play White in curated endgames vs a searching AI.
# Full move legality for the pieces present (no castling/en passant: these
# endgames never need them). Check, checkmate, stalemate, insufficient
# material and the 50-move rule are all detected.

var board: Array = [] # board[y][x], y=0 rank8; uppercase White
var selected := Vector2i(-1, -1)
var legal_targets: Array = [] # Vector2i destinations for selected
var white_turn: bool = true
var ai_timer: float = -1.0
var ended: bool = false
var move_no: int = 1
var halfmove_clock: int = 0
var total_ply: int = 0
var last_move: String = ""
var hint_from := Vector2i(-1, -1)
var hint_to := Vector2i(-1, -1)
var hints_used: int = 0
var captured_by_white: Array = []
var captured_by_black: Array = []
var pending_promo_from := Vector2i(-1, -1)
var pending_promo_to := Vector2i(-1, -1)
var status_text: String = ""

const POSITIONS := [
	{"name": "Queen Finish", "pieces": "K g2,Q d4,k e7", "par": 10, "tip": "Drive the king to the edge, then mate with king support."},
	{"name": "Rook Ladder", "pieces": "K e2,R a1,k e6", "par": 16, "tip": "Cut the king off rank by rank with your rook."},
	{"name": "Pawn Escort", "pieces": "K d6,P e5,k d8", "par": 12, "tip": "Your king leads, the pawn follows to promotion."},
	{"name": "Opposition", "pieces": "K e6,P e5,k e8", "par": 12, "tip": "King on the sixth rank in front of the pawn wins."},
	{"name": "Two Pawns", "pieces": "K e3,P d5,P f5,k e7", "par": 16, "tip": "Advance both pawns; one will break through."},
	{"name": "Queen vs Pawn", "pieces": "K h3,Q c3,k e6,p f2", "par": 14, "tip": "Stop the pawn first, then mate."},
	{"name": "Rook vs Pawn", "pieces": "K f2,R a1,k e6,p b3", "par": 18, "tip": "Win the pawn, then the rook mates."},
	{"name": "Race and Catch", "pieces": "K g3,P a6,k c8,p h3", "par": 14, "tip": "Catch the runner, then promote your own pawn."},
	{"name": "Rook Cut-Off", "pieces": "K f3,R d1,k h6", "par": 16, "tip": "The rook builds a wall the king cannot cross."},
	{"name": "Queen Corner", "pieces": "K f4,Q g5,k h7", "par": 10, "tip": "Careful: do not stalemate the cornered king!"},
	{"name": "Connected Pawns", "pieces": "K d4,P c5,P d5,k e7", "par": 16, "tip": "Side-by-side pawns protect each other."},
	{"name": "Outside Passed Pawn", "pieces": "K e4,P a5,k e6,p h5", "par": 18, "tip": "The far pawn decoys the king away."},
]
const VALUES := {"P": 100, "N": 320, "B": 330, "R": 500, "Q": 900, "K": 0}

func config() -> Dictionary:
	return {
		"title": "Chess Endgame Trainer",
		"tagline": "Convert the win: mate, promote, repeat!",
		"howto": "You play White in a real endgame position against the computer. Tap a piece to see its legal moves, tap a highlighted square to move. Pawns promote with a choice of piece.\n\nWin by checkmate — promoting a pawn usually leads there. Stalemate, bare kings and 50 moves without a pawn move or capture are draws, so keep making progress!\n\nHINT suggests a strong move (costs points). Positions get trickier and the AI searches deeper as you level up. (No castling or en passant — these endgames never need them.)",
		"seed": 14868, "sfx_base": 392.0,
		"music_notes": [329.6, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#17301f"), "bg_bottom": Color("#245236"), "accent": Color("#e8b34b"), "accent2": Color("#a7d7a0"), "panel": Color("#1d3a28")},
		"over_demo": "The endgame slipped away — study the technique and convert next time!",
	}

func _sq_name(x: int, y: int) -> String:
	return "abcdefgh".substr(x, 1) + str(8 - y)

func _parse_sq(s: String) -> Vector2i:
	return Vector2i("abcdefgh".find(s.substr(0, 1)), 8 - int(s.substr(1, 1)))

func _pos() -> Dictionary:
	return POSITIONS[(level - 1) % POSITIONS.size()]

func game_start() -> void:
	board.clear()
	for y in 8:
		var row: Array = []
		for x in 8:
			row.append("")
		board.append(row)
	for part in str(_pos()["pieces"]).split(","):
		var bits := part.strip_edges().split(" ")
		var p := _parse_sq(bits[1])
		board[p.y][p.x] = bits[0]
	selected = Vector2i(-1, -1)
	legal_targets.clear()
	white_turn = true
	ai_timer = -1.0
	ended = false
	move_no = 1
	halfmove_clock = 0
	total_ply = 0
	last_move = ""
	hint_from = Vector2i(-1, -1)
	hint_to = Vector2i(-1, -1)
	hints_used = 0
	captured_by_white.clear()
	captured_by_black.clear()
	pending_promo_from = Vector2i(-1, -1)
	status_text = str(_pos()["tip"])
	set_hint("White to move — " + str(_pos()["name"]))

# ---------- chess logic ----------
func _is_white(piece: String) -> bool:
	return piece != "" and piece == piece.to_upper()

func _inside(x: int, y: int) -> bool:
	return x >= 0 and x < 8 and y >= 0 and y < 8

func _pseudo_moves(b: Array, x: int, y: int) -> Array:
	# Moves as dictionaries {from, to, promo} (promo "" or "Q"/"R"/"B"/"N").
	var piece: String = str(b[y][x])
	var out: Array = []
	if piece == "":
		return out
	var white := _is_white(piece)
	var kind := piece.to_upper()
	var from := Vector2i(x, y)
	if kind == "P":
		var fwd := -1 if white else 1
		var start_row := 6 if white else 1
		var last_row := 0 if white else 7
		var steps: Array = []
		if _inside(x, y + fwd) and str(b[y + fwd][x]) == "":
			steps.append(Vector2i(x, y + fwd))
			if y == start_row and str(b[y + fwd * 2][x]) == "":
				steps.append(Vector2i(x, y + fwd * 2))
		for dx in [-1, 1]:
			var nx: int = x + int(dx)
			var ny := y + fwd
			if _inside(nx, ny):
				var t: String = str(b[ny][nx])
				if t != "" and _is_white(t) != white and t.to_upper() != "K":
					steps.append(Vector2i(nx, ny))
		for dest_v in steps:
			var dest: Vector2i = dest_v
			if dest.y == last_row:
				for promo in ["Q", "R", "B", "N"]:
					out.append({"from": from, "to": dest, "promo": promo})
			else:
				out.append({"from": from, "to": dest, "promo": ""})
		return out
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
				out.append({"from": from, "to": Vector2i(nx, ny), "promo": ""})
			else:
				if _is_white(t) != white and t.to_upper() != "K":
					out.append({"from": from, "to": Vector2i(nx, ny), "promo": ""})
				break
			if not sliding:
				break
	return out

func _attacked(b: Array, x: int, y: int, by_white: bool) -> bool:
	# pawn attacks
	var fwd := -1 if by_white else 1
	for dx in [-1, 1]:
		var px: int = x + int(dx)
		var py: int = y - fwd
		if _inside(px, py) and str(b[py][px]) == ("P" if by_white else "p"):
			return true
	for d in [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]:
		var nx: int = x + int(d[0])
		var ny: int = y + int(d[1])
		if _inside(nx, ny) and str(b[ny][nx]) == ("N" if by_white else "n"):
			return true
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]:
		var nx: int = x + int(d[0])
		var ny: int = y + int(d[1])
		if _inside(nx, ny) and str(b[ny][nx]) == ("K" if by_white else "k"):
			return true
	var rook_like := ["R", "Q"] if by_white else ["r", "q"]
	var bishop_like := ["B", "Q"] if by_white else ["b", "q"]
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var nx := x
		var ny := y
		while true:
			nx += int(d[0])
			ny += int(d[1])
			if not _inside(nx, ny):
				break
			var t: String = str(b[ny][nx])
			if t != "":
				if t in rook_like:
					return true
				break
	for d in [[1, 1], [1, -1], [-1, 1], [-1, -1]]:
		var nx := x
		var ny := y
		while true:
			nx += int(d[0])
			ny += int(d[1])
			if not _inside(nx, ny):
				break
			var t: String = str(b[ny][nx])
			if t != "":
				if t in bishop_like:
					return true
				break
	return false

func _king_pos(b: Array, white: bool) -> Vector2i:
	var target := "K" if white else "k"
	for y in 8:
		for x in 8:
			if str(b[y][x]) == target:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _apply(b: Array, mv: Dictionary) -> Array:
	var nb: Array = []
	for y in 8:
		nb.append((b[y] as Array).duplicate())
	var from: Vector2i = mv["from"]
	var to: Vector2i = mv["to"]
	var piece: String = str(nb[from.y][from.x])
	nb[from.y][from.x] = ""
	if str(mv["promo"]) != "":
		piece = str(mv["promo"]) if _is_white(piece) else str(mv["promo"]).to_lower()
	nb[to.y][to.x] = piece
	return nb

func _legal_moves(b: Array, white: bool) -> Array:
	var out: Array = []
	for y in 8:
		for x in 8:
			var p: String = str(b[y][x])
			if p == "" or _is_white(p) != white:
				continue
			for mv in _pseudo_moves(b, x, y):
				var nb := _apply(b, mv)
				var kp := _king_pos(nb, white)
				if kp.x >= 0 and not _attacked(nb, kp.x, kp.y, not white):
					out.append(mv)
	return out

func _in_check(b: Array, white: bool) -> bool:
	var kp := _king_pos(b, white)
	return kp.x >= 0 and _attacked(b, kp.x, kp.y, not white)

func _insufficient(b: Array) -> bool:
	var minors := 0
	for y in 8:
		for x in 8:
			var p: String = str(b[y][x]).to_upper()
			if p in ["P", "R", "Q"]:
				return false
			if p in ["B", "N"]:
				minors += 1
	return minors <= 1

func _evaluate(b: Array) -> float:
	# White perspective.
	var score_e := 0.0
	var wk := _king_pos(b, true)
	var bk := _king_pos(b, false)
	var white_heavy := false
	var black_heavy := false
	for y in 8:
		for x in 8:
			var p: String = str(b[y][x])
			if p == "":
				continue
			var kind := p.to_upper()
			var v := float(VALUES[kind])
			if kind == "P":
				v += (6 - y) * 14.0 if _is_white(p) else (y - 1) * 14.0
			if _is_white(p):
				score_e += v
				if kind in ["Q", "R"]:
					white_heavy = true
			else:
				score_e -= v
				if kind in ["Q", "R"]:
					black_heavy = true
	if wk.x >= 0 and bk.x >= 0:
		var dist := absi(wk.x - bk.x) + absi(wk.y - bk.y)
		if white_heavy and not black_heavy:
			var edge := mini(mini(bk.x, 7 - bk.x), mini(bk.y, 7 - bk.y))
			score_e += (3 - edge) * 30.0 + (14 - dist) * 7.0
		elif black_heavy and not white_heavy:
			var edge2 := mini(mini(wk.x, 7 - wk.x), mini(wk.y, 7 - wk.y))
			score_e -= (3 - edge2) * 30.0 + (14 - dist) * 7.0
	return score_e

func _search(b: Array, white: bool, depth: int, alpha: float, beta: float, ply: int) -> float:
	var moves := _legal_moves(b, white)
	if moves.is_empty():
		if _in_check(b, white):
			return -(100000.0 - ply * 10.0)
		return 0.0
	if _insufficient(b):
		return 0.0
	if depth <= 0:
		var ev := _evaluate(b)
		return ev if white else -ev
	# captures first for better pruning
	moves.sort_custom(func(a, c):
		var ta: String = str(b[(a["to"] as Vector2i).y][(a["to"] as Vector2i).x])
		var tc: String = str(b[(c["to"] as Vector2i).y][(c["to"] as Vector2i).x])
		return (int(VALUES.get(ta.to_upper(), 0)) if ta != "" else 0) > (int(VALUES.get(tc.to_upper(), 0)) if tc != "" else 0))
	var best := -1000000.0
	for mv in moves:
		var s := -_search(_apply(b, mv), not white, depth - 1, -beta, -alpha, ply + 1)
		best = maxf(best, s)
		alpha = maxf(alpha, s)
		if alpha >= beta:
			break
	return best

func _best_move(white: bool, depth: int) -> Dictionary:
	var moves := _legal_moves(board, white)
	var best_mv: Dictionary = {}
	var best_s := -1000000.0
	var alpha := -1000000.0
	for mv in moves:
		var s := -_search(_apply(board, mv), not white, depth - 1, -1000000.0, -alpha, 1)
		# tiny random tie-break so the AI varies its defence
		s += rng.randf_range(0.0, 4.0)
		if s > best_s:
			best_s = s
			best_mv = mv
		alpha = maxf(alpha, s)
	return best_mv

func _ai_depth() -> int:
	return 2 if level <= 2 else 3

# ---------- flow ----------
func _notation(mv: Dictionary, before: Array, after: Array, mover_white: bool) -> String:
	var from: Vector2i = mv["from"]
	var to: Vector2i = mv["to"]
	var piece: String = str(before[from.y][from.x]).to_upper()
	var taken: String = str(before[to.y][to.x])
	var text := ""
	if piece == "P":
		text = (_sq_name(from.x, from.y).substr(0, 1) + "x" if taken != "" else "") + _sq_name(to.x, to.y)
		if str(mv["promo"]) != "":
			text += "=" + str(mv["promo"])
	else:
		text = piece + ("x" if taken != "" else "") + _sq_name(to.x, to.y)
	if _legal_moves(after, not mover_white).is_empty() and _in_check(after, not mover_white):
		text += "#"
	elif _in_check(after, not mover_white):
		text += "+"
	return text

func _make_move(mv: Dictionary, mover_white: bool) -> void:
	var from: Vector2i = mv["from"]
	var to: Vector2i = mv["to"]
	var piece: String = str(board[from.y][from.x])
	var taken: String = str(board[to.y][to.x])
	var before := board
	board = _apply(board, mv)
	last_move = ("White " if mover_white else "Black ") + _notation(mv, before, board, mover_white)
	if taken != "":
		if mover_white:
			captured_by_white.append(taken.to_upper())
			add_score(15)
		else:
			captured_by_black.append(taken.to_upper())
	if piece.to_upper() == "P" or taken != "":
		halfmove_clock = 0
	else:
		halfmove_clock += 1
	total_ply += 1
	if str(mv["promo"]) != "" and mover_white:
		add_score(60)
		floater(_square_center(to) + Vector2(0, -34.0 * S), "Promoted!", col("accent2"))
	selected = Vector2i(-1, -1)
	legal_targets.clear()
	hint_from = Vector2i(-1, -1)
	hint_to = Vector2i(-1, -1)
	play_sfx("pop", 1.1 if mover_white else 0.85)
	if taken != "":
		burst(_square_center(to), col("accent"), 12, 180.0)
	_check_end(mover_white)

func _check_end(mover_white: bool) -> void:
	var next_white := not mover_white
	var moves := _legal_moves(board, next_white)
	if moves.is_empty():
		ended = true
		if _in_check(board, next_white):
			if mover_white:
				var par := int(_pos()["par"])
				var bonus := maxi(200, 900 - maxi(0, move_no - par) * 30) - hints_used * 60
				add_score(bonus)
				finish_game(true, "Checkmate in " + str(move_no) + " moves (par " + str(par) + ")! " + last_move + ". Bonus +" + str(bonus) + ".", "Checkmate!")
			else:
				finish_game(false, "Black checkmated you with " + last_move + ". Guard your king and try again!", "Checkmated")
		else:
			add_score(100)
			finish_game(false, "Stalemate — " + ("Black" if next_white == false else "White") + " has no legal move but is not in check. A draw. Leave the king a flight square!", "Stalemate Draw")
		return
	if _insufficient(board):
		ended = true
		add_score(100)
		finish_game(false, "Only bare kings (or one minor piece) remain — nobody can mate. A draw.", "Draw")
		return
	if halfmove_clock >= 100 or total_ply >= 160:
		ended = true
		add_score(100)
		finish_game(false, "Fifty moves without a pawn move or capture — the 50-move rule makes it a draw. Keep pushing!", "50-Move Draw")
		return
	if _in_check(board, next_white):
		status_text = ("Black is in check!" if mover_white else "Check! Your king is attacked.")
		play_sfx("match", 1.15)
	else:
		status_text = "White to move" if next_white else "Black is thinking..."
	white_turn = next_white
	if mover_white:
		ai_timer = 0.65
	else:
		move_no += 1

func game_update(delta: float) -> void:
	if ended:
		return
	if ai_timer > 0.0:
		ai_timer -= delta
		if ai_timer <= 0.0 and not white_turn:
			var mv := _best_move(false, _ai_depth())
			if not mv.is_empty():
				_make_move(mv, false)

func board_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), H - top_y() - 430.0 * S)
	return Rect2(W / 2.0 - size / 2.0, top_y() + 196.0 * S, size, size)

func _square_center(sq: Vector2i) -> Vector2:
	var br := board_rect()
	var cell := br.size.x / 8.0
	return br.position + Vector2((sq.x + 0.5) * cell, (sq.y + 0.5) * cell)

func _square_at(pos: Vector2) -> Vector2i:
	var br := board_rect()
	if not br.has_point(pos):
		return Vector2i(-1, -1)
	var cell := br.size.x / 8.0
	return Vector2i(clampi(int((pos.x - br.position.x) / cell), 0, 7), clampi(int((pos.y - br.position.y) / cell), 0, 7))

func _select(sq: Vector2i) -> void:
	selected = sq
	legal_targets.clear()
	for mv in _legal_moves(board, true):
		if (mv["from"] as Vector2i) == sq:
			var dest: Vector2i = mv["to"]
			if dest not in legal_targets:
				legal_targets.append(dest)
	play_sfx("click", 1.2)

func game_press(pos: Vector2) -> void:
	if ended or not white_turn or pending_promo_from.x >= 0:
		return
	var sq := _square_at(pos)
	if sq.x < 0:
		return
	var piece: String = str(board[sq.y][sq.x])
	if selected.x >= 0 and sq in legal_targets:
		# promotion? ask which piece
		var is_promo := str(board[selected.y][selected.x]) == "P" and sq.y == 0
		if is_promo:
			pending_promo_from = selected
			pending_promo_to = sq
			play_sfx("pop", 1.2)
		else:
			_make_move({"from": selected, "to": sq, "promo": ""}, true)
	elif piece != "" and _is_white(piece):
		if sq == selected:
			selected = Vector2i(-1, -1)
			legal_targets.clear()
		else:
			_select(sq)
	else:
		play_sfx("click", 0.7)

func game_button(id: String) -> bool:
	if id.begins_with("promo") and pending_promo_from.x >= 0:
		var mv := {"from": pending_promo_from, "to": pending_promo_to, "promo": id.substr(5)}
		pending_promo_from = Vector2i(-1, -1)
		pending_promo_to = Vector2i(-1, -1)
		_make_move(mv, true)
		return true
	if id == "hint" and not ended and white_turn:
		hints_used += 1
		var mv := _best_move(true, 3)
		if not mv.is_empty():
			hint_from = mv["from"]
			hint_to = mv["to"]
			_select(hint_from)
			set_hint("Hint: try " + _notation(mv, board, _apply(board, mv), true))
			play_sfx("pop", 1.3)
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and keycode == KEY_H:
		game_button("hint")

func setup_demo() -> void:
	score = 320
	move_no = 6
	last_move = "White Qd4-e5+" if str(_pos()["pieces"]).contains("Q") else "White moves up"
	status_text = "Black is in check!" if str(_pos()["pieces"]).contains("Q") else "White to move"
	# select the first white non-king piece so legal dots show
	for y in 8:
		for x in 8:
			var p: String = str(board[y][x])
			if p != "" and _is_white(p) and p != "K":
				_select(Vector2i(x, y))
				return

# ---------- drawing ----------
func _draw_piece(c: Vector2, r: float, piece: String) -> void:
	var white := _is_white(piece)
	var body := Color("#fdf6e3") if white else Color("#2b2430")
	var ink := Color("#3a2a1a") if white else Color("#f5e6c8")
	var edge := Color("#8a6d3b") if white else Color("#0f0c14")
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
	var torso := PackedVector2Array([c + Vector2(-r * 0.42, -r * 0.28), c + Vector2(r * 0.42, -r * 0.28), c + Vector2(r * 0.58, r * 0.42), c + Vector2(-r * 0.58, r * 0.42)])
	draw_colored_polygon(torso, body)
	rr(Rect2(c + Vector2(-r * 0.66, r * 0.4), Vector2(r * 1.32, r * 0.3)), body, r * 0.12, edge, 2)
	draw_line(c + Vector2(-r * 0.42, -r * 0.28), c + Vector2(-r * 0.58, r * 0.42), edge, r * 0.06)
	draw_line(c + Vector2(r * 0.42, -r * 0.28), c + Vector2(r * 0.58, r * 0.42), edge, r * 0.06)
	text_center(kind, c + Vector2(0, r * 0.1), r * 0.78, ink, r * 1.4)

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 4:
		for j in 4:
			var colr := Color("#f0d9b5") if (i + j) % 2 == 0 else Color("#769656")
			draw_rect(Rect2(c + Vector2(-r + i * r * 0.5, -r + j * r * 0.5), Vector2(r * 0.5, r * 0.5)), colr)
	_draw_piece(c + Vector2(-r * 0.5, r * 0.25), r * 0.44, "K")
	_draw_piece(c + Vector2(r * 0.05, -r * 0.2), r * 0.44, "Q")
	_draw_piece(c + Vector2(r * 0.62, -r * 0.68), r * 0.4, "k")
	draw_arc(c + Vector2(r * 0.62, -r * 0.68), r * 0.52, 0, TAU, 36, Color("#e63946"), r * 0.07)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 84.0 * S
	chip(Rect2(margin(), y, 320.0 * S, 56.0 * S), str(_pos()["name"]).to_upper(), 23.0)
	chip(Rect2(W - margin() - 210.0 * S, y, 210.0 * S, 56.0 * S), "MOVE  " + str(move_no) + " / PAR " + str(int(_pos()["par"])), 22.0)
	text_center(status_text, Vector2(W / 2.0, y + 92.0 * S), 29.0 * S, Color.WHITE, W - 60.0 * S)
	var br := board_rect()
	var cell := br.size.x / 8.0
	rr(br.grow(16.0 * S), Color("#4a3220"), 18.0 * S, Color("#8a5a2e"), 3)
	rr(br.grow(7.0 * S), Color("#654321"), 12.0 * S)
	var wk := _king_pos(board, true)
	var bk := _king_pos(board, false)
	for yy in 8:
		for xx in 8:
			var rect := Rect2(br.position + Vector2(xx * cell, yy * cell), Vector2(cell, cell))
			var light := (xx + yy) % 2 == 0
			draw_rect(rect, Color("#f0d9b5") if light else Color("#769656"))
			if Vector2i(xx, yy) == hint_from or Vector2i(xx, yy) == hint_to:
				draw_rect(rect, Color(col("accent2"), 0.4 + 0.2 * sin(time * 6.0)))
			if Vector2i(xx, yy) == selected:
				draw_rect(rect, Color(col("accent"), 0.55))
			if Vector2i(xx, yy) == bk and _in_check(board, false):
				draw_rect(rect, Color(0.9, 0.2, 0.2, 0.5))
			if Vector2i(xx, yy) == wk and _in_check(board, true):
				draw_rect(rect, Color(0.9, 0.2, 0.2, 0.5))
			var coord_col := Color("#769656") if light else Color("#f0d9b5")
			if xx == 0:
				text_left(str(8 - yy), rect.position + Vector2(5.0 * S, 15.0 * S), 21.0 * S, coord_col)
			if yy == 7:
				text_right("abcdefgh".substr(xx, 1), rect.end - Vector2(5.0 * S, 13.0 * S), 21.0 * S, coord_col)
	for dest_v in legal_targets:
		var dest: Vector2i = dest_v
		var c := _square_center(dest)
		if str(board[dest.y][dest.x]) != "":
			draw_arc(c, cell * 0.44, 0, TAU, 36, Color("#c0392b", 0.9), 6.0 * S)
		else:
			draw_circle(c, cell * 0.15, Color(0.1, 0.35, 0.15, 0.65))
	for yy in 8:
		for xx in 8:
			var piece: String = str(board[yy][xx])
			if piece != "":
				_draw_piece(br.position + Vector2((xx + 0.5) * cell, (yy + 0.52) * cell), cell * 0.4, piece)
	var by := br.end.y + 56.0 * S
	draw_circle(Vector2(margin() + 20.0 * S, by), 17.0 * S, Color("#fdf6e3") if white_turn else Color("#2b2430"))
	draw_arc(Vector2(margin() + 20.0 * S, by), 17.0 * S, 0, TAU, 24, Color("#8a6d3b"), 3.0 * S)
	text_left("WHITE TO MOVE" if white_turn else "BLACK TO MOVE", Vector2(margin() + 50.0 * S, by), 26.0 * S, Color.WHITE)
	if last_move != "":
		text_right(last_move, Vector2(W - margin(), by), 25.0 * S, Color(1, 1, 1, 0.88))
	var cap_text := ""
	if not captured_by_white.is_empty():
		cap_text += "You took: " + " ".join(captured_by_white)
	if not captured_by_black.is_empty():
		cap_text += ("   " if cap_text != "" else "") + "Lost: " + " ".join(captured_by_black)
	if cap_text != "":
		text_center(cap_text, Vector2(W / 2.0, by + 40.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), W - 60.0 * S)
	if pending_promo_from.x >= 0:
		var pw := minf(560.0 * S, W - 2.0 * margin())
		var prect := Rect2(W / 2.0 - pw / 2.0, by + 66.0 * S, pw, 132.0 * S)
		panel(prect)
		text_center("PROMOTE TO:", Vector2(W / 2.0, prect.position.y + 32.0 * S), 27.0 * S, Color.WHITE, pw)
		var bw2 := (pw - 60.0 * S) / 4.0
		for i in 4:
			var promo: String = ["Q", "R", "B", "N"][i]
			var label: String = {"Q": "QUEEN", "R": "ROOK", "B": "BISHOP", "N": "KNIGHT"}[promo]
			add_button("promo" + promo, Rect2(prect.position.x + 15.0 * S + i * (bw2 + 10.0 * S), prect.position.y + 58.0 * S, bw2, 60.0 * S), label, col("accent"), Color("#2a1e00"), 22.0)
	else:
		var bw := minf(360.0 * S, W - 2.0 * margin())
		add_button("hint", Rect2(W / 2.0 - bw / 2.0, by + 66.0 * S, bw, 78.0 * S), "HINT  (-60 pts)", col("accent"), Color("#2a1e00"), 30.0)
