extends "res://scripts/framework.gd"
# Number Merge Tiles — swipe to slide the whole board; equal tiles merge and double.

const TILE_COLORS := {
	2: Color("#f2e3c6"), 4: Color("#f7d9a8"), 8: Color("#ffb26b"), 16: Color("#ff8a3d"),
	32: Color("#ff6b4a"), 64: Color("#f2433a"), 128: Color("#ffd60a"), 256: Color("#f2c114"),
	512: Color("#2ee66b"), 1024: Color("#12c9a7"), 2048: Color("#38b6ff"), 4096: Color("#9b5de5"),
	8192: Color("#f15bb5"),
}

var grid: Array = [] # 16 ints, row-major
var target: int = 512
var moves: int = 0
var merges: int = 0
var best_tile: int = 0
var undo_left: int = 3
var history: Array = [] # {grid, score, moves, merges}
var anim: Array = [] # {val, from:Vector2, to:Vector2, merged:bool}
var anim_t: float = 0.0
var anim_dur: float = 0.17
var pending_grid: Array = []
var pending_gain: int = 0
var pop_cells: Dictionary = {} # idx -> t remaining
var press_pos: Vector2 = Vector2.ZERO
var pressing: bool = false
var swiped: bool = false
var won_pending: bool = false

func config() -> Dictionary:
	return {
		"title": "Number Merge Tiles",
		"tagline": "Slide, merge, double — chase the target tile!",
		"howto": "Swipe (or use the arrow keys / buttons) to slide every tile on the 4x4 board in that direction. When two tiles with the same number collide they merge into one tile worth double, and you score the merged value.\n\nAfter every slide a new 2 or 4 tile appears. Reach the target tile shown at the top to win the level — 512 on level 1, higher after that.\n\nIf the board fills up with no merges left, the run ends. You have a few UNDO moves per level, so spend them wisely!",
		"seed": 10131, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 783.99, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#1b2340"), "bg_bottom": Color("#33205c"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#232a4d")},
		"over_demo": "The board locked up with no merges left.",
	}

func board_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), H * 0.56)
	return Rect2(W * 0.5 - size * 0.5, top_y() + 196.0 * S, size, size)

func cell_rect(idx: int) -> Rect2:
	var b := board_rect()
	var gap := 12.0 * S
	var cell := (b.size.x - gap * 5.0) / 4.0
	var cx := idx % 4
	var cy := idx / 4
	return Rect2(b.position + Vector2(gap + cx * (cell + gap), gap + cy * (cell + gap)), Vector2(cell, cell))

func game_start() -> void:
	target = 512
	for i in mini(level - 1, 3):
		target *= 2
	grid.clear()
	for i in 16:
		grid.append(0)
	moves = 0
	merges = 0
	best_tile = 0
	undo_left = 3
	history.clear()
	anim.clear()
	anim_t = 0.0
	pop_cells.clear()
	pressing = false
	won_pending = false
	_spawn_tile()
	_spawn_tile()
	set_hint("Swipe to slide — merge equal numbers!")

func _empty_cells() -> Array:
	var out: Array = []
	for i in 16:
		if int(grid[i]) == 0:
			out.append(i)
	return out

func _spawn_tile() -> void:
	var empty := _empty_cells()
	if empty.is_empty():
		return
	var idx: int = int(empty[rng.randi_range(0, empty.size() - 1)])
	grid[idx] = 4 if rng.randf() < 0.12 else 2
	pop_cells[idx] = 0.28
	best_tile = maxi(best_tile, int(grid[idx]))

func _line_cells(dir: Vector2i, line: int) -> Array:
	# Cell indices of one row/column, ordered from the leading edge.
	var cells: Array = []
	for k in 4:
		var x := 0
		var y := 0
		if dir.x != 0:
			y = line
			x = k if dir.x < 0 else 3 - k
		else:
			x = line
			y = k if dir.y < 0 else 3 - k
		cells.append(y * 4 + x)
	return cells

func try_move(dir: Vector2i) -> void:
	if not anim.is_empty() or state != State.PLAY:
		return
	var new_grid: Array = []
	for i in 16:
		new_grid.append(0)
	var new_anim: Array = []
	var gain := 0
	var merge_count := 0
	for line in 4:
		var cells := _line_cells(dir, line)
		var entries: Array = [] # {val, idx} in leading order
		for idx in cells:
			if int(grid[int(idx)]) != 0:
				entries.append({"val": int(grid[int(idx)]), "idx": int(idx)})
		var dest := 0
		var i := 0
		while i < entries.size():
			var dest_idx: int = int(cells[dest])
			var e: Dictionary = entries[i]
			if i + 1 < entries.size() and int(entries[i + 1]["val"]) == int(e["val"]):
				var merged_val := int(e["val"]) * 2
				new_grid[dest_idx] = merged_val
				gain += merged_val
				merge_count += 1
				new_anim.append({"val": int(e["val"]), "from": _cell_xy(int(e["idx"])), "to": _cell_xy(dest_idx), "merged": true})
				new_anim.append({"val": int(e["val"]), "from": _cell_xy(int(entries[i + 1]["idx"])), "to": _cell_xy(dest_idx), "merged": true})
				i += 2
			else:
				new_grid[dest_idx] = int(e["val"])
				new_anim.append({"val": int(e["val"]), "from": _cell_xy(int(e["idx"])), "to": _cell_xy(dest_idx), "merged": false})
				i += 1
			dest += 1
	var changed := false
	for i in 16:
		if int(new_grid[i]) != int(grid[i]):
			changed = true
	if not changed:
		play_sfx("hit", 0.8)
		add_shake(4.0)
		set_hint("Nothing can slide that way!")
		return
	history.append({"grid": grid.duplicate(), "score": score, "moves": moves, "merges": merges})
	if history.size() > 12:
		history.remove_at(0)
	pending_grid = new_grid
	pending_gain = gain
	merges += merge_count
	moves += 1
	anim = new_anim
	anim_t = 0.0
	if merge_count > 0:
		play_sfx("match", 1.0 + mini(merge_count, 4) * 0.08)
	else:
		play_sfx("bounce", 0.9)

func _cell_xy(idx: int) -> Vector2:
	return Vector2(idx % 4, idx / 4)

func _commit_move() -> void:
	grid = pending_grid.duplicate()
	anim.clear()
	if pending_gain > 0:
		add_score(pending_gain)
		floater(board_rect().get_center() + Vector2(0, -board_rect().size.y * 0.62), "+" + str(pending_gain), col("accent2"))
	for i in 16:
		best_tile = maxi(best_tile, int(grid[i]))
		if int(grid[i]) >= target:
			won_pending = true
	_spawn_tile()
	if won_pending:
		var bonus := 400 + undo_left * 100 + maxi(0, 300 - moves * 2)
		add_score(bonus)
		burst(board_rect().get_center(), col("accent2"), 40, 420.0)
		finish_game(true, "You built the " + str(target) + " tile in " + str(moves) + " moves with " + str(merges) + " merges! Bonus +" + str(bonus) + ".")
		return
	if _is_locked():
		finish_game(false, "The board locked at a best tile of " + str(best_tile) + " after " + str(moves) + " moves. Target was " + str(target) + ".")

func _is_locked() -> bool:
	for i in 16:
		if int(grid[i]) == 0:
			return false
	for y in 4:
		for x in 4:
			var v := int(grid[y * 4 + x])
			if x < 3 and int(grid[y * 4 + x + 1]) == v:
				return false
			if y < 3 and int(grid[(y + 1) * 4 + x]) == v:
				return false
	return true

func do_undo() -> void:
	if undo_left <= 0:
		set_hint("No undos left this level!")
		play_sfx("hit", 0.8)
		return
	if history.is_empty() or not anim.is_empty():
		set_hint("Nothing to undo yet.")
		return
	var snap: Dictionary = history[history.size() - 1]
	history.remove_at(history.size() - 1)
	grid = (snap["grid"] as Array).duplicate()
	score = int(snap["score"])
	moves = int(snap["moves"])
	merges = int(snap["merges"])
	undo_left -= 1
	pop_cells.clear()
	best_tile = 0
	for i in 16:
		best_tile = maxi(best_tile, int(grid[i]))
	play_sfx("pop", 0.8)
	set_hint("Undone! " + str(undo_left) + " undos left.")

func game_update(delta: float) -> void:
	var d := minf(delta, 0.05)
	if not anim.is_empty():
		anim_t += d
		if anim_t >= anim_dur:
			_commit_move()
	var done: Array = []
	for idx in pop_cells.keys():
		pop_cells[idx] = float(pop_cells[idx]) - d
		if float(pop_cells[idx]) <= 0.0:
			done.append(idx)
	for idx in done:
		pop_cells.erase(idx)

func game_press(pos: Vector2) -> void:
	press_pos = pos
	pressing = true
	swiped = false

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if not pressing or swiped:
		return
	var delta := pos - press_pos
	if delta.length() > 46.0 * S:
		swiped = true
		_swipe(delta)

func game_release(pos: Vector2) -> void:
	if pressing and not swiped:
		var delta := pos - press_pos
		if delta.length() > 46.0 * S:
			_swipe(delta)
	pressing = false

func _swipe(delta: Vector2) -> void:
	if absf(delta.x) > absf(delta.y):
		try_move(Vector2i(1 if delta.x > 0.0 else -1, 0))
	else:
		try_move(Vector2i(0, 1 if delta.y > 0.0 else -1))

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A:
			try_move(Vector2i(-1, 0))
		KEY_RIGHT, KEY_D:
			try_move(Vector2i(1, 0))
		KEY_UP, KEY_W:
			try_move(Vector2i(0, -1))
		KEY_DOWN, KEY_S:
			try_move(Vector2i(0, 1))
		KEY_U:
			do_undo()

func game_button(id: String) -> bool:
	match id:
		"undo":
			do_undo()
			return true
		"dir_left":
			try_move(Vector2i(-1, 0))
			return true
		"dir_right":
			try_move(Vector2i(1, 0))
			return true
		"dir_up":
			try_move(Vector2i(0, -1))
			return true
		"dir_down":
			try_move(Vector2i(0, 1))
			return true
	return false

func setup_demo() -> void:
	score = 1240
	target = 512
	moves = 38
	merges = 21
	undo_left = 2
	grid = [2, 4, 8, 16, 4, 0, 32, 64, 8, 128, 0, 4, 2, 16, 256, 2]
	best_tile = 256
	history.clear()
	anim.clear()
	pop_cells = {5: 0.2}

func _tile_color(v: int) -> Color:
	if TILE_COLORS.has(v):
		return TILE_COLORS[v]
	return Color("#ff2e88")

func _draw_tile(rect: Rect2, v: int, scale_pop: float = 1.0) -> void:
	var r := rect.grow(-rect.size.x * (1.0 - scale_pop) * 0.5)
	var c := _tile_color(v)
	rr(r, c, 16.0 * S, Color(1, 1, 1, 0.45), 2)
	rr(Rect2(r.position + Vector2(6, 5) * S, Vector2(r.size.x - 12.0 * S, r.size.y * 0.40)), Color(1, 1, 1, 0.28), 13.0 * S)
	var fs := 52.0 * S
	if v >= 1000:
		fs = 40.0 * S
	elif v >= 100:
		fs = 46.0 * S
	var tc := Color("#4a3421") if v <= 4 else Color.WHITE
	text_center(str(v), r.get_center() + Vector2(0, 2.0 * S), fs, tc, r.size.x)
	# little merge pips showing the tile's power
	var power := 0
	var t := v
	while t > 1:
		t /= 2
		power += 1
	for i in mini(power, 8):
		var px := r.get_center().x + (float(i) - float(mini(power, 8) - 1) * 0.5) * 13.0 * S
		draw_circle(Vector2(px, r.position.y + r.size.y - 13.0 * S), 3.5 * S, Color(tc, 0.55))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#232a4d"))
	var vals := [2, 4, 8, 16]
	for i in 4:
		var cell := Rect2(c + Vector2(-0.78 + (i % 2) * 0.82, -0.78 + (i / 2) * 0.82) * r, Vector2(0.74, 0.74) * r)
		rr(cell, _tile_color(vals[i]), r * 0.14, Color(1, 1, 1, 0.5), 2)
		text_center(str(vals[i]), cell.get_center(), r * 0.42, Color("#4a3421") if vals[i] <= 4 else Color.WHITE, cell.size.x)
	# slide arrow across the middle
	var ay := c.y + r * 0.02
	draw_line(c + Vector2(-r * 0.55, ay), c + Vector2(r * 0.42, ay), Color.WHITE, r * 0.09)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(r * 0.42, ay - r * 0.16), c + Vector2(r * 0.72, ay), c + Vector2(r * 0.42, ay + r * 0.16)]), Color.WHITE)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL " + str(level))
	# target banner
	var banner := Rect2(margin(), top_y() + 72.0 * S, W - 2.0 * margin(), 104.0 * S)
	rr(banner, Color(0, 0, 0, 0.30), 22.0 * S, Color(1, 1, 1, 0.22), 1)
	var mini_tile := Rect2(banner.position + Vector2(20, 14) * S, Vector2(76, 76) * S)
	_draw_tile(mini_tile, target)
	text_left("TARGET TILE", banner.position + Vector2(118, 34) * S, 25.0 * S, Color(1, 1, 1, 0.75))
	text_left("Reach " + str(target) + " to win!", banner.position + Vector2(118, 72) * S, 34.0 * S, Color.WHITE)
	text_right("Best tile " + str(best_tile), banner.position + Vector2(banner.size.x - 22.0 * S, 34.0 * S), 25.0 * S, col("accent2"))
	text_right(str(moves) + " moves", banner.position + Vector2(banner.size.x - 22.0 * S, 72.0 * S), 25.0 * S, Color(1, 1, 1, 0.75))
	# board
	var b := board_rect()
	rr(b.grow(6.0 * S), Color("#171d38"), 26.0 * S, Color(1, 1, 1, 0.20), 2)
	rr(b, Color("#2c3358"), 22.0 * S)
	for i in 16:
		rr(cell_rect(i), Color(1, 1, 1, 0.10), 16.0 * S)
	if anim.is_empty():
		for i in 16:
			var v := int(grid[i])
			if v != 0:
				var pop := 1.0
				if pop_cells.has(i):
					pop = 0.55 + 0.45 * (1.0 - float(pop_cells[i]) / 0.28)
				_draw_tile(cell_rect(i), v, pop)
	else:
		var t := clampf(anim_t / anim_dur, 0.0, 1.0)
		var ease := 1.0 - pow(1.0 - t, 3.0)
		for a in anim:
			var from_xy: Vector2 = a["from"]
			var to_xy: Vector2 = a["to"]
			var xy := from_xy.lerp(to_xy, ease)
			var base := cell_rect(0)
			var gap := 12.0 * S
			var cell := base.size.x
			var pos := b.position + Vector2(gap + xy.x * (cell + gap), gap + xy.y * (cell + gap))
			var grow := 1.0 + (0.14 * sin(t * PI) if bool(a["merged"]) and t > 0.75 else 0.0)
			_draw_tile(Rect2(pos, Vector2(cell, cell)), int(a["val"]), grow)
	# controls row: undo + arrows
	var cy := b.position.y + b.size.y + 34.0 * S
	if state == State.PLAY:
		var undo_col := col("accent") if undo_left > 0 else Color(1, 1, 1, 0.16)
		add_button("undo", Rect2(margin(), cy, 196.0 * S, 76.0 * S), "↩ UNDO ×" + str(undo_left), undo_col, Color.WHITE, 28.0)
		var dirs := [["dir_left", "◀"], ["dir_up", "▲"], ["dir_down", "▼"], ["dir_right", "▶"]]
		var bw := 92.0 * S
		var x0 := W - margin() - bw * 4.0 - 36.0 * S
		for i in 4:
			add_button(str(dirs[i][0]), Rect2(x0 + i * (bw + 12.0 * S), cy, bw, 76.0 * S), str(dirs[i][1]), Color(1, 1, 1, 0.18), Color.WHITE, 32.0)
	text_center("Swipe anywhere, or tap an arrow", Vector2(W * 0.5, cy + 122.0 * S), 25.0 * S, Color(1, 1, 1, 0.70), W - 60.0 * S)
	# merge legend strip
	var ly := cy + 158.0 * S
	var legend := [2, 8, 32, 128, 512]
	for i in legend.size():
		var lx := W * 0.5 + (float(i) - 2.0) * 104.0 * S
		_draw_tile(Rect2(Vector2(lx - 34.0 * S, ly), Vector2(68, 68) * S), legend[i])
		if i < legend.size() - 1:
			text_center("›", Vector2(lx + 52.0 * S, ly + 34.0 * S), 34.0 * S, Color(1, 1, 1, 0.6), 40.0 * S)
