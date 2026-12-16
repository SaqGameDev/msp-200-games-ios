extends "res://scripts/framework.gd"
# Backgammon Dice Board — full backgammon vs an AI.
# Points 0..23 (point 1..24); positive counts = White (player, moves 24 -> 1,
# home 1-6), negative = Black (moves 1 -> 24, home 19-24).
# Legal turns are generated as maximal dice sequences, which enforces bar-entry
# priority, blocked points, hitting blots, doubles, bearing-off rules and the
# "use both dice / higher die" rule exactly.

var points: Array = []
var wbar: int = 0
var bbar: int = 0
var woff: int = 0
var boff: int = 0
var phase: String = "roll" # roll | rolling | move | ai_wait | ai_rolling | ai_anim | over
var dice_faces: Array = [3, 5]
var dice_remaining: Array = []
var selected_from: int = -2 # -2 none, -1 bar, else point index
var ended: bool = false
var timer: float = -1.0
var ai_moves_queue: Array = []
var status_text: String = ""
var snapshot: Dictionary = {}
var snapshot_dice: Array = []
var moves_made_this_turn: int = 0

func config() -> Dictionary:
	return {
		"title": "Backgammon Dice Board",
		"tagline": "Roll, hit blots, race home, bear off!",
		"howto": "You are White, moving from point 24 down to point 1, then bearing off from your home board (points 1-6). Tap ROLL, tap one of your checkers, then tap a highlighted destination. UNDO takes back this turn's moves.\n\nRules in full: a point with 2+ enemy checkers is blocked; landing on a single enemy checker hits it to the bar; checkers on the bar must re-enter before anything else moves; doubles give four moves; you must use both dice if you can (or the higher die if only one fits). Bearing off needs all 15 home — exact roll, or higher only when no checker sits on a higher point.\n\nFirst to bear off all 15 wins. A gammon (loser bore off none) scores double, a backgammon triple!",
		"seed": 15070, "sfx_base": 523.0,
		"music_notes": [392.0, 466.2, 587.3, 698.5, 587.3, 466.2],
		"palette": {"bg_top": Color("#2e1a0e"), "bg_bottom": Color("#4a2c14"), "accent": Color("#ffb703"), "accent2": Color("#2ec4b6"), "panel": Color("#3a2210")},
		"over_demo": "Black bore off first — roll again and race them home!",
	}

func game_start() -> void:
	points.clear()
	for i in 24:
		points.append(0)
	points[23] = 2
	points[12] = 5
	points[7] = 3
	points[5] = 5
	points[0] = -2
	points[11] = -5
	points[16] = -3
	points[18] = -5
	wbar = 0
	bbar = 0
	woff = 0
	boff = 0
	phase = "roll"
	dice_faces = [3, 5]
	dice_remaining.clear()
	selected_from = -2
	ended = false
	timer = -1.0
	ai_moves_queue.clear()
	moves_made_this_turn = 0
	status_text = "Your roll — tap ROLL"
	set_hint("White moves right-to-left along the bottom")

# ---------- state helpers ----------
func _state() -> Dictionary:
	return {"pts": points.duplicate(), "wbar": wbar, "bbar": bbar, "woff": woff, "boff": boff}

func _load_state(st: Dictionary) -> void:
	points = (st["pts"] as Array).duplicate()
	wbar = int(st["wbar"])
	bbar = int(st["bbar"])
	woff = int(st["woff"])
	boff = int(st["boff"])

func _pips(white: bool) -> int:
	var total := 0
	for i in 24:
		var v: int = int(points[i])
		if white and v > 0:
			total += v * (i + 1)
		elif not white and v < 0:
			total += -v * (24 - i)
	total += (wbar if white else bbar) * 25
	return total

func _all_home(st: Dictionary, white: bool) -> bool:
	if white:
		if int(st["wbar"]) > 0:
			return false
		for i in range(6, 24):
			if int(st["pts"][i]) > 0:
				return false
	else:
		if int(st["bbar"]) > 0:
			return false
		for i in range(0, 18):
			if int(st["pts"][i]) < 0:
				return false
	return true

func _single_moves(st: Dictionary, white: bool, die: int) -> Array:
	# Moves {from, to, die}; from -1 = bar; to -1 = white off, 24 = black off.
	var out: Array = []
	var pts: Array = st["pts"]
	var bar: int = int(st["wbar"]) if white else int(st["bbar"])
	var froms: Array = []
	if bar > 0:
		froms = [-1]
	else:
		for i in 24:
			var v: int = int(pts[i])
			if (white and v > 0) or (not white and v < 0):
				froms.append(i)
	var can_bear := _all_home(st, white)
	for from_v in froms:
		var from: int = int(from_v)
		var dest := -99
		if from == -1:
			dest = 24 - die if white else die - 1
		elif white:
			dest = from - die
		else:
			dest = from + die
		if white and dest < 0:
			if not can_bear:
				continue
			if dest < -1:
				# overshoot: only if no white checker on a higher home point
				var higher := false
				for i in range(from + 1, 6):
					if int(pts[i]) > 0:
						higher = true
				if higher:
					continue
			out.append({"from": from, "to": -1, "die": die})
			continue
		if not white and dest > 23:
			if not can_bear:
				continue
			if dest > 24:
				var higher2 := false
				for i in range(18, from):
					if int(pts[i]) < 0:
						higher2 = true
				if higher2:
					continue
			out.append({"from": from, "to": 24, "die": die})
			continue
		var target: int = int(pts[dest])
		if white and target <= -2:
			continue
		if not white and target >= 2:
			continue
		out.append({"from": from, "to": dest, "die": die})
	return out

func _apply_single(st: Dictionary, white: bool, mv: Dictionary) -> Dictionary:
	var ns := {"pts": (st["pts"] as Array).duplicate(), "wbar": int(st["wbar"]), "bbar": int(st["bbar"]),
		"woff": int(st["woff"]), "boff": int(st["boff"])}
	var from: int = int(mv["from"])
	var to: int = int(mv["to"])
	if from == -1:
		if white:
			ns["wbar"] = int(ns["wbar"]) - 1
		else:
			ns["bbar"] = int(ns["bbar"]) - 1
	else:
		ns["pts"][from] = int(ns["pts"][from]) + (-1 if white else 1)
	if to == -1:
		ns["woff"] = int(ns["woff"]) + 1
	elif to == 24:
		ns["boff"] = int(ns["boff"]) + 1
	else:
		var target: int = int(ns["pts"][to])
		if white and target == -1:
			ns["pts"][to] = 0
			ns["bbar"] = int(ns["bbar"]) + 1
		elif not white and target == 1:
			ns["pts"][to] = 0
			ns["wbar"] = int(ns["wbar"]) + 1
		ns["pts"][to] = int(ns["pts"][to]) + (1 if white else -1)
	return ns

func _sequences(st: Dictionary, white: bool, dice: Array) -> Array:
	# All maximal legal sequences, filtered by the use-both / higher-die rule.
	var results: Array = []
	_seq_dfs(st, white, dice, [], results)
	if results.is_empty():
		return results
	var max_len := 0
	for r in results:
		max_len = maxi(max_len, (r["moves"] as Array).size())
	var filtered: Array = []
	for r in results:
		if (r["moves"] as Array).size() == max_len:
			filtered.append(r)
	if max_len == 1 and dice.size() == 2 and int(dice[0]) != int(dice[1]):
		var higher := maxi(int(dice[0]), int(dice[1]))
		var hi: Array = []
		for r in filtered:
			if int(r["moves"][0]["die"]) == higher:
				hi.append(r)
		if not hi.is_empty():
			filtered = hi
	return filtered

func _seq_dfs(st: Dictionary, white: bool, dice: Array, moves: Array, results: Array) -> void:
	if dice.is_empty():
		results.append({"moves": moves.duplicate(), "state": st})
		return
	var tried: Dictionary = {}
	var any := false
	for die_v in dice:
		var die: int = int(die_v)
		if tried.has(die):
			continue
		tried[die] = true
		for mv in _single_moves(st, white, die):
			any = true
			var rest := dice.duplicate()
			rest.erase(die)
			var nmoves := moves.duplicate()
			nmoves.append(mv)
			_seq_dfs(_apply_single(st, white, mv), white, rest, nmoves, results)
	if not any:
		results.append({"moves": moves.duplicate(), "state": st})

func _allowed_first_moves() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for seq in _sequences(_state(), true, dice_remaining):
		if (seq["moves"] as Array).is_empty():
			continue
		var mv: Dictionary = seq["moves"][0]
		var key := str(int(mv["from"])) + ">" + str(int(mv["to"])) + ":" + str(int(mv["die"]))
		if not seen.has(key):
			seen[key] = true
			out.append(mv)
	return out

func _evaluate(st: Dictionary) -> float:
	# White perspective.
	var pts: Array = st["pts"]
	var wp := 0
	var bp := 0
	var s := 0.0
	for i in 24:
		var v: int = int(pts[i])
		if v > 0:
			wp += v * (i + 1)
			if v >= 2:
				s += 6.0 + (4.0 if i < 6 else 0.0)
			elif v == 1:
				s -= 6.0
		elif v < 0:
			bp += -v * (24 - i)
			if v <= -2:
				s -= 6.0 + (4.0 if i >= 18 else 0.0)
			elif v == -1:
				s += 6.0
	wp += int(st["wbar"]) * 25
	bp += int(st["bbar"]) * 25
	s += float(bp - wp) * 1.0
	s += float(int(st["woff"]) - int(st["boff"])) * 18.0
	s += float(int(st["bbar"]) - int(st["wbar"])) * 22.0
	# primes: consecutive made points
	for white in [true, false]:
		var run := 0
		for i in 24:
			var v: int = int(pts[i])
			var made := v >= 2 if white else v <= -2
			run = run + 1 if made else 0
			if run >= 3:
				s += 7.0 if white else -7.0
	return s

# ---------- flow ----------
func _roll_dice() -> Array:
	var d1 := rng.randi_range(1, 6)
	var d2 := rng.randi_range(1, 6)
	dice_faces = [d1, d2]
	if d1 == d2:
		return [d1, d1, d1, d1]
	return [d1, d2]

func game_button(id: String) -> bool:
	if ended:
		return false
	if id == "roll" and phase == "roll":
		phase = "rolling"
		timer = 0.6
		play_sfx("pop", 1.2)
		return true
	if id == "undo" and phase == "move" and moves_made_this_turn > 0:
		_load_state(snapshot)
		dice_remaining = snapshot_dice.duplicate()
		moves_made_this_turn = 0
		selected_from = -2
		status_text = "Turn restarted — tap a checker"
		play_sfx("click", 0.9)
		return true
	return false

func game_update(delta: float) -> void:
	if ended or timer < 0.0:
		return
	timer -= delta
	if timer > 0.0:
		return
	match phase:
		"rolling":
			dice_remaining = _roll_dice()
			snapshot = _state()
			snapshot_dice = dice_remaining.duplicate()
			moves_made_this_turn = 0
			selected_from = -2
			play_sfx("match", 1.1)
			if _allowed_first_moves().is_empty():
				status_text = "No legal move with " + str(dice_faces[0]) + "-" + str(dice_faces[1]) + "!"
				phase = "ai_wait"
				timer = 1.1
			else:
				phase = "move"
				status_text = "You rolled " + str(dice_faces[0]) + "-" + str(dice_faces[1]) + (" (doubles!)" if dice_faces[0] == dice_faces[1] else "")
				if wbar > 0:
					status_text += " — enter from the bar"
				timer = -1.0
		"ai_wait":
			phase = "ai_rolling"
			timer = 0.6
			status_text = "Black rolls..."
		"ai_rolling":
			var dice := _roll_dice()
			play_sfx("pop", 0.9)
			var seqs := _sequences(_state(), false, dice)
			var best: Dictionary = {}
			var best_s := -1000000.0
			var noise := clampf(26.0 - level * 5.0, 0.0, 21.0)
			for seq in seqs:
				var s := -_evaluate(seq["state"]) + rng.randf_range(0.0, noise)
				if s > best_s:
					best_s = s
					best = seq
			ai_moves_queue = (best["moves"] as Array).duplicate() if not best.is_empty() else []
			status_text = "Black rolled " + str(dice_faces[0]) + "-" + str(dice_faces[1])
			if ai_moves_queue.is_empty():
				status_text += " — no legal move!"
				phase = "roll"
				timer = -1.0
				set_hint("Black is blocked — your roll!")
			else:
				phase = "ai_anim"
				timer = 0.55
		"ai_anim":
			var mv: Dictionary = ai_moves_queue.pop_front()
			var before_wbar := wbar
			_load_state(_apply_single(_state(), false, mv))
			play_sfx("pop", 0.85)
			if wbar > before_wbar:
				status_text = "Black hits your blot!"
				play_sfx("hit", 0.9)
				add_shake(4.0)
			if _check_win():
				return
			if ai_moves_queue.is_empty():
				phase = "roll"
				timer = -1.0
				status_text = "Your roll — tap ROLL"
			else:
				timer = 0.55

func _check_win() -> bool:
	if woff >= 15:
		ended = true
		phase = "over"
		var mult := 1
		var kind := "Single game"
		if boff == 0:
			mult = 2
			kind = "Gammon"
			if bbar > 0 or _black_in_white_home():
				mult = 3
				kind = "Backgammon"
		var bonus := 500 * mult
		add_score(bonus)
		finish_game(true, kind + "! All 15 borne off" + (" and Black bore off none" if mult > 1 else "") + ". Bonus +" + str(bonus) + "!", "You Win!")
		return true
	if boff >= 15:
		ended = true
		phase = "over"
		var kind2 := "Black bore off all 15"
		if woff == 0:
			kind2 += " — a gammon, you bore off none"
		finish_game(false, kind2 + ". Hit more blots and build a prime next game!", "Black Wins")
		return true
	return false

func _black_in_white_home() -> bool:
	for i in 6:
		if int(points[i]) < 0:
			return true
	return false

func _player_move(mv: Dictionary) -> void:
	var before_bbar := bbar
	var before_woff := woff
	_load_state(_apply_single(_state(), true, mv))
	dice_remaining.erase(int(mv["die"]))
	moves_made_this_turn += 1
	selected_from = -2
	play_sfx("pop", 1.1)
	if bbar > before_bbar:
		add_score(20)
		status_text = "Hit! Black checker to the bar (+20)"
		burst(_point_center(int(mv["to"]), 0), col("accent"), 14, 200.0)
		play_sfx("hit", 1.0)
	elif woff > before_woff:
		add_score(15)
		status_text = "Borne off! " + str(woff) + "/15 (+15)"
		play_sfx("coin", 1.1)
	if _check_win():
		return
	if dice_remaining.is_empty() or _allowed_first_moves().is_empty():
		if not dice_remaining.is_empty():
			status_text = "No move left for the remaining die"
		phase = "ai_wait"
		timer = 0.9
	else:
		status_text = "Dice left: " + ", ".join(dice_remaining.map(func(d): return str(d)))

# ---------- geometry / input ----------
func board_rect() -> Rect2:
	var bw := W - 2.0 * margin() - 272.0 * S
	var bh := H - top_y() - 108.0 * S
	return Rect2(margin(), top_y() + 76.0 * S, bw, bh)

func _col_w() -> float:
	return (board_rect().size.x - 56.0 * S) / 12.0

func _col_x(col: int) -> float:
	var br := board_rect()
	return br.position.x + col * _col_w() + (56.0 * S if col >= 6 else 0.0)

func _point_col_top(idx: int) -> Array:
	# returns [col, is_top]
	if idx >= 12:
		return [idx - 12, true]
	return [11 - idx, false]

func _point_center(idx: int, stack: int) -> Vector2:
	var br := board_rect()
	var ct := _point_col_top(idx)
	var col: int = int(ct[0])
	var top: bool = bool(ct[1])
	var cw := _col_w()
	var r := cw * 0.42
	var x := _col_x(col) + cw / 2.0
	var y := br.position.y + (stack + 0.5) * r * 2.0 * 0.92 if top else br.end.y - (stack + 0.5) * r * 2.0 * 0.92
	return Vector2(x, y)

func _bar_center(white: bool, stack: int) -> Vector2:
	var br := board_rect()
	var x := br.position.x + 6.0 * _col_w() + 28.0 * S
	var r := _col_w() * 0.42
	var y := br.get_center().y + (stack + 0.5) * r * 1.8 if white else br.get_center().y - (stack + 0.5) * r * 1.8
	return Vector2(x, y)

func _off_rect() -> Rect2:
	var br := board_rect()
	return Rect2(br.end.x + 22.0 * S, br.end.y - 150.0 * S, 228.0 * S, 86.0 * S)

func game_press(pos: Vector2) -> void:
	if ended or phase != "move":
		return
	var allowed := _allowed_first_moves()
	# destination: bear-off tray
	if selected_from != -2 and _off_rect().has_point(pos):
		for mv in allowed:
			if int(mv["from"]) == selected_from and int(mv["to"]) == -1:
				_player_move(mv)
				return
	var br := board_rect()
	if not br.has_point(pos):
		return
	var cw := _col_w()
	var rel_x := pos.x - br.position.x
	var bar_x := 6.0 * cw
	var tapped := -99 # -1 bar, else point index
	if rel_x >= bar_x and rel_x < bar_x + 56.0 * S:
		tapped = -1
	else:
		var adj := rel_x - (56.0 * S if rel_x >= bar_x + 56.0 * S else 0.0)
		var col := clampi(int(adj / cw), 0, 11)
		var top := pos.y < br.get_center().y
		tapped = col + 12 if top else 11 - col
	# destination?
	if selected_from != -2 and tapped >= 0:
		for mv in allowed:
			if int(mv["from"]) == selected_from and int(mv["to"]) == tapped:
				_player_move(mv)
				return
	# select a checker that has a legal move
	var selectable := false
	for mv in allowed:
		if int(mv["from"]) == tapped:
			selectable = true
	if selectable:
		selected_from = tapped
		play_sfx("click", 1.2)
	else:
		if wbar > 0 and tapped != -1:
			set_hint("Bar first: re-enter before moving others")
		play_sfx("click", 0.7)

func setup_demo() -> void:
	score = 260
	points.clear()
	for i in 24:
		points.append(0)
	points[5] = 3
	points[4] = 2
	points[3] = 2
	points[7] = 2
	points[12] = 2
	points[18] = -3
	points[19] = -2
	points[16] = -2
	points[11] = -3
	points[0] = -2
	points[23] = -1
	wbar = 1
	bbar = 0
	woff = 3
	boff = 2
	dice_faces = [4, 2]
	dice_remaining = [4, 2]
	snapshot = _state()
	snapshot_dice = dice_remaining.duplicate()
	moves_made_this_turn = 0
	phase = "move"
	selected_from = -1
	status_text = "You rolled 4-2 — enter from the bar"
	timer = -1.0

# ---------- drawing ----------
func _draw_checker(c: Vector2, r: float, white: bool, glow: bool = false) -> void:
	if glow:
		draw_circle(c, r * 1.25, Color(col("accent2"), 0.4 + 0.2 * sin(time * 6.0)))
	draw_circle(c + Vector2(0, r * 0.14), r, Color(0, 0, 0, 0.3))
	var base := Color("#f5e6c8") if white else Color("#33302e")
	var rim := Color("#c9a44c") if white else Color("#17150f")
	draw_circle(c, r, base)
	draw_arc(c, r * 0.96, 0, TAU, 36, rim, r * 0.1)
	draw_arc(c, r * 0.66, 0, TAU, 36, Color(rim, 0.7), r * 0.07)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.34), r * 0.19, Color(1, 1, 1, 0.5 if white else 0.22))

func _draw_die(c: Vector2, size: float, value: int, dim: bool) -> void:
	var rect := Rect2(c - Vector2(size, size) / 2.0, Vector2(size, size))
	rr(rect, Color(0.55, 0.55, 0.55) if dim else Color("#fdf6e3"), size * 0.18, Color(0, 0, 0, 0.35), 2)
	var pip_col := Color(0.25, 0.2, 0.15, 0.6) if dim else Color("#2a1a0e")
	var offs := {
		1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
		4: [[-1, -1], [1, -1], [-1, 1], [1, 1]],
		5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]],
		6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]],
	}
	for o in offs[value]:
		draw_circle(c + Vector2(int(o[0]), int(o[1])) * size * 0.27, size * 0.1, pip_col)

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c - Vector2(r * 1.15, r * 0.95), Vector2(r * 2.3, r * 1.9)), Color("#5c331e"), r * 0.1, Color("#8a5a2e"), 3)
	for i in 6:
		var x := c.x - r * 1.05 + i * r * 0.35
		var tri_col := Color("#e8c39a") if i % 2 == 0 else Color("#8a4a2b")
		draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - r * 0.85), Vector2(x + r * 0.3, c.y - r * 0.85), Vector2(x + r * 0.15, c.y - r * 0.05)]), tri_col)
		draw_colored_polygon(PackedVector2Array([Vector2(x, c.y + r * 0.85), Vector2(x + r * 0.3, c.y + r * 0.85), Vector2(x + r * 0.15, c.y + r * 0.05)]), tri_col)
	_draw_checker(c + Vector2(-r * 0.9, -r * 0.62), r * 0.24, true)
	_draw_checker(c + Vector2(-r * 0.9, -r * 0.14), r * 0.24, true)
	_draw_checker(c + Vector2(r * 0.55, r * 0.62), r * 0.24, false)
	_draw_checker(c + Vector2(r * 0.55, r * 0.14), r * 0.24, false)
	_draw_die(c + Vector2(-r * 0.28, r * 0.38), r * 0.62, 5, false)
	_draw_die(c + Vector2(r * 0.42, -r * 0.42), r * 0.62, 3, false)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 70.0 * S, 300.0 * S, 52.0 * S), "PIPS  YOU " + str(_pips(true)) + "  •  BLACK " + str(_pips(false)), 23.0)
	text_left(status_text, Vector2(margin() + 330.0 * S, top_y() + 96.0 * S), 27.0 * S, Color.WHITE)
	var br := board_rect()
	var cw := _col_w()
	rr(br.grow(12.0 * S), Color("#3a2210"), 16.0 * S, Color("#8a5a2e"), 3)
	rr(br, Color("#6b4226"), 8.0 * S)
	# home board shading (white home bottom-right, black home top-right)
	rr(Rect2(_col_x(6), br.get_center().y, cw * 6.0, br.size.y / 2.0), Color(1, 0.85, 0.4, 0.10), 4.0)
	rr(Rect2(_col_x(6), br.position.y, cw * 6.0, br.size.y / 2.0), Color(0.2, 0.8, 0.9, 0.08), 4.0)
	# triangles + point numbers
	var tri_h := br.size.y * 0.42
	for idx in 24:
		var ct := _point_col_top(idx)
		var col: int = int(ct[0])
		var top: bool = bool(ct[1])
		var x := _col_x(col)
		var tri_col := Color("#e8c39a") if (col + (0 if top else 1)) % 2 == 0 else Color("#8a4a2b")
		if top:
			draw_colored_polygon(PackedVector2Array([Vector2(x + 2, br.position.y), Vector2(x + cw - 2, br.position.y), Vector2(x + cw / 2.0, br.position.y + tri_h)]), tri_col)
			text_center(str(idx + 1), Vector2(x + cw / 2.0, br.position.y - 14.0 * S), 19.0 * S, Color(1, 1, 1, 0.75), cw)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(x + 2, br.end.y), Vector2(x + cw - 2, br.end.y), Vector2(x + cw / 2.0, br.end.y - tri_h)]), tri_col)
			text_center(str(idx + 1), Vector2(x + cw / 2.0, br.end.y + 16.0 * S), 19.0 * S, Color(1, 1, 1, 0.75), cw)
	# bar
	var bar_rect := Rect2(br.position.x + 6.0 * cw, br.position.y, 56.0 * S, br.size.y)
	rr(bar_rect, Color("#4a2c14"), 6.0 * S, Color("#8a5a2e"), 2)
	text_center("BAR", Vector2(bar_rect.get_center().x, br.get_center().y), 20.0 * S, Color(1, 1, 1, 0.8), 56.0 * S)
	# legal destinations for the selected checker
	var dests: Array = []
	if phase == "move" and selected_from != -2:
		for mv in _allowed_first_moves():
			if int(mv["from"]) == selected_from:
				dests.append(int(mv["to"]))
	for dest in dests:
		if int(dest) == -1:
			rr(_off_rect(), Color(col("accent2"), 0.35 + 0.15 * sin(time * 6.0)), 14.0 * S, col("accent2"), 3)
		else:
			var stack := absi(int(points[int(dest)]))
			var c := _point_center(int(dest), mini(stack, 4))
			draw_arc(c, cw * 0.46, 0, TAU, 36, col("accent2"), 5.0 * S)
			draw_circle(c, cw * 0.14, Color(col("accent2"), 0.85))
	# checkers
	var r := cw * 0.42
	for idx in 24:
		var v: int = int(points[idx])
		if v == 0:
			continue
		var count := absi(v)
		var shown := mini(count, 5)
		for k in shown:
			_draw_checker(_point_center(idx, k), r, v > 0, selected_from == idx and k == shown - 1)
		if count > 5:
			var c := _point_center(idx, 4)
			draw_circle(c, r * 0.55, col("accent"))
			text_center(str(count), c, r * 0.85, Color("#2a1a0e"), r * 1.4)
	for k in mini(wbar, 4):
		_draw_checker(_bar_center(true, k), r, true, selected_from == -1 and k == mini(wbar, 4) - 1)
	for k in mini(bbar, 4):
		_draw_checker(_bar_center(false, k), r, false)
	if wbar > 4:
		text_center(str(wbar), _bar_center(true, 3), r, Color("#2a1a0e"), r * 2.0)
	if bbar > 4:
		text_center(str(bbar), _bar_center(false, 3), r, Color.WHITE, r * 2.0)
	# right panel: dice, buttons, off trays
	var px := br.end.x + 22.0 * S
	var pw := 228.0 * S
	var py := br.position.y
	text_center("DICE", Vector2(px + pw / 2.0, py + 16.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), pw)
	var rolling := phase in ["rolling", "ai_rolling"]
	var face1: int = int(dice_faces[0])
	var face2: int = int(dice_faces[1])
	if rolling:
		face1 = 1 + int(time * 14.0) % 6
		face2 = 1 + int(time * 11.0 + 2.0) % 6
	_draw_die(Vector2(px + pw * 0.28, py + 78.0 * S), 84.0 * S, face1, phase == "move" and not dice_remaining.has(face1))
	_draw_die(Vector2(px + pw * 0.72, py + 78.0 * S), 84.0 * S, face2, phase == "move" and dice_remaining.count(face2) < (2 if face1 == face2 else 1))
	if phase == "move" and dice_remaining.size() > 2:
		text_center("Doubles: " + str(dice_remaining.size()) + " moves left", Vector2(px + pw / 2.0, py + 140.0 * S), 23.0 * S, col("accent2"), pw)
	if phase == "roll":
		add_button("roll", Rect2(px, py + 160.0 * S, pw, 84.0 * S), "ROLL DICE", col("accent"), Color("#2a1a0e"), 38.0)
	elif phase == "move":
		add_button("undo", Rect2(px, py + 160.0 * S, pw, 72.0 * S), "UNDO TURN", Color(1, 1, 1, 0.2) if moves_made_this_turn > 0 else Color(0, 0, 0, 0.3), Color.WHITE, 28.0)
	# off trays
	var black_off := Rect2(px, br.end.y - 252.0 * S, pw, 86.0 * S)
	rr(black_off, Color(0, 0, 0, 0.3), 14.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("BLACK OFF  " + str(boff) + "/15", Vector2(px + pw / 2.0, black_off.position.y + 24.0 * S), 23.0 * S, Color.WHITE, pw)
	for k in mini(boff, 10):
		_draw_checker(Vector2(px + 26.0 * S + k * 20.0 * S, black_off.position.y + 58.0 * S), 15.0 * S, false)
	var white_off := _off_rect()
	if not (phase == "move" and -1 in dests):
		rr(white_off, Color(0, 0, 0, 0.3), 14.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("YOUR OFF  " + str(woff) + "/15", Vector2(px + pw / 2.0, white_off.position.y + 24.0 * S), 23.0 * S, Color.WHITE, pw)
	for k in mini(woff, 10):
		_draw_checker(Vector2(px + 26.0 * S + k * 20.0 * S, white_off.position.y + 58.0 * S), 15.0 * S, true)
	text_center("Home: points 1-6 →", Vector2(px + pw / 2.0, br.end.y + 16.0 * S), 21.0 * S, Color(1, 1, 1, 0.7), pw)
