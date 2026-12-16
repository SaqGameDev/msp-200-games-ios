extends "res://scripts/framework.gd"
# Mahjong Tile Match — mahjong solitaire. A tile is free only when nothing sits
# on top of it and its left OR right side is open. Layouts are built by
# reverse removal, so every deal is guaranteed solvable.
# Tile = {"x": col, "y": row, "z": layer, "t": type 0..33, "gone": bool}
# Types: 0-8 dots 1-9, 9-17 bamboo 1-9, 18-26 characters 1-9,
#        27-30 winds N/E/S/W, 31-33 dragons red/green/white.

var tiles: Array = []
var cols: int = 8
var rows: int = 5
var selected: int = -1
var hint_pair: Array = []
var hints_left: int = 3
var shuffles_left: int = 2
var pairs_done: int = 0
var pairs_total: int = 24
var elapsed: float = 0.0
var status_text: String = ""
var ended: bool = false
var streak: int = 0

func config() -> Dictionary:
	return {
		"title": "Mahjong Tile Match",
		"tagline": "Free the pairs, clear the turtle, beat the clock!",
		"howto": "Tap two identical FREE tiles to remove the pair. A tile is free only when nothing is stacked on top of it AND its left or right side is open — blocked tiles are dimmed, free tiles glow softly.\n\nDots, bamboo and characters run 1 to 9; winds and dragons match their own kind. Every layout is built to be solvable, so there is always a way through.\n\nHINT highlights a matching pair and SHUFFLE re-deals the remaining tiles into a fresh solvable layout — both are limited, so spend them wisely. Clear every tile to win; higher levels stack bigger layouts. Faster clears earn bigger time bonuses!",
		"seed": 15272, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 783.99, 880.0, 783.99, 659.3],
		"palette": {"bg_top": Color("#3b1d4f"), "bg_bottom": Color("#5b2a6e"), "accent": Color("#ffd166"), "accent2": Color("#06d6a0"), "panel": Color("#47245e")},
		"over_demo": "No free pairs remain — spend a shuffle earlier next time!",
	}

func _layout_params() -> Array:
	# [cols, rows, total tiles] per level, capped at the last entry.
	var table: Array = [[8, 5, 48], [9, 6, 60], [10, 6, 72], [10, 7, 84], [10, 8, 96]]
	return table[mini(level - 1, table.size() - 1)]

func draw_emblem(c: Vector2, r: float) -> void:
	var specs: Array = [[-0.52, 0.12, 4], [0.0, -0.22, 31], [0.52, 0.12, 13]]
	for sp in specs:
		var ctr: Vector2 = c + Vector2(float(sp[0]) * r, float(sp[1]) * r)
		var rect := Rect2(ctr - Vector2(r * 0.34, r * 0.46), Vector2(r * 0.68, r * 0.92))
		rr(rect.grow(r * 0.05), Color("#8a6d3b"), r * 0.1)
		rr(rect, Color("#f7f0dc"), r * 0.09, Color(0, 0, 0, 0.3), 2)
		_draw_face(rect, int(sp[2]))

func game_start() -> void:
	var params: Array = _layout_params()
	cols = int(params[0])
	rows = int(params[1])
	var total: int = int(params[2])
	pairs_total = total / 2
	pairs_done = 0
	selected = -1
	hint_pair.clear()
	hints_left = 3
	shuffles_left = 2
	elapsed = 0.0
	ended = false
	streak = 0
	tiles = _build_layout(total)
	status_text = "Level " + str(level) + " — clear all " + str(pairs_total) + " pairs!"
	set_hint("Free tiles glow — tap two matching free tiles")

func _positions(total: int) -> Array:
	var pos: Array = []
	for y in rows:
		for x in cols:
			pos.append(Vector3i(x, y, 0))
	# Upper layers: centred rectangles, inset more each layer.
	var layer: int = 1
	while pos.size() < total and layer <= 3:
		var inset_x: int = layer + 1
		var inset_y: int = layer
		var added: Array = []
		for y in range(inset_y, rows - inset_y):
			for x in range(inset_x, cols - inset_x):
				added.append(Vector3i(x, y, layer))
		if added.is_empty():
			break
		# Trim symmetrically from the ends so the layer stays centred.
		while pos.size() + added.size() > total and added.size() >= 2:
			added.pop_front()
			if pos.size() + added.size() > total and added.size() >= 1:
				added.pop_back()
		pos.append_array(added)
		layer += 1
	while pos.size() > total:
		pos.pop_back()
	return pos

func _free_in(positions: Array, alive: Array, idx: int) -> bool:
	var p: Vector3i = positions[idx]
	var left_blocked: bool = false
	var right_blocked: bool = false
	for j in positions.size():
		if j == idx or not bool(alive[j]):
			continue
		var q: Vector3i = positions[j]
		if q.z > p.z and q.x == p.x and q.y == p.y:
			return false
		if q.z == p.z and q.y == p.y:
			if q.x == p.x - 1:
				left_blocked = true
			elif q.x == p.x + 1:
				right_blocked = true
	return not left_blocked or not right_blocked

func _assign_types(positions: Array) -> Array:
	# Reverse-removal construction: repeatedly remove two free tiles and give
	# them the same face. Replaying those removals solves the board.
	var pair_count: int = positions.size() / 2
	var faces: Array = []
	var deck: Array = []
	for t in 34:
		deck.append(t)
		deck.append(t)
	deck.shuffle()
	for i in pair_count:
		faces.append(int(deck[i]))
	for attempt in 300:
		var alive: Array = []
		var types: Array = []
		for i in positions.size():
			alive.append(true)
			types.append(-1)
		var remaining: int = positions.size()
		var face_i: int = 0
		var ok: bool = true
		while remaining > 0:
			var free_list: Array = []
			for i in positions.size():
				if bool(alive[i]) and _free_in(positions, alive, i):
					free_list.append(i)
			if free_list.size() < 2:
				ok = false
				break
			# Bias toward the top layers so stacks come down cleanly.
			free_list.sort_custom(func(a: int, b: int) -> bool: return positions[a].z > positions[b].z)
			var pool: int = maxi(2, free_list.size() / 2)
			var i1: int = int(free_list[rng.randi_range(0, pool - 1)])
			var i2: int = i1
			var guard: int = 0
			while i2 == i1 and guard < 40:
				i2 = int(free_list[rng.randi_range(0, free_list.size() - 1)])
				guard += 1
			if i2 == i1:
				ok = false
				break
			types[i1] = faces[face_i]
			types[i2] = faces[face_i]
			face_i += 1
			alive[i1] = false
			alive[i2] = false
			remaining -= 2
		if ok:
			return types
	# Extremely defensive fallback: pair neighbours in order.
	var fallback: Array = []
	for i in positions.size():
		fallback.append(faces[i / 2])
	return fallback

func _build_layout(total: int) -> Array:
	var positions: Array = _positions(total)
	var types: Array = _assign_types(positions)
	var out: Array = []
	for i in positions.size():
		var p: Vector3i = positions[i]
		out.append({"x": p.x, "y": p.y, "z": p.z, "t": int(types[i]), "gone": false})
	return out

func setup_demo() -> void:
	score = 340
	elapsed = 96.0
	pairs_done = 0
	# Remove several guaranteed pairs so the stack looks mid-game.
	for k in 9:
		var pair: Array = _find_pair()
		if pair.is_empty():
			break
		tiles[int(pair[0])]["gone"] = true
		tiles[int(pair[1])]["gone"] = true
		pairs_done += 1
	var pair2: Array = _find_pair()
	if not pair2.is_empty():
		selected = int(pair2[0])
		hint_pair = pair2.duplicate()
	status_text = "Level " + str(level) + " — " + str(pairs_total - pairs_done) + " pairs to go!"

func _is_free(idx: int) -> bool:
	var t: Dictionary = tiles[idx]
	if bool(t["gone"]):
		return false
	var left_blocked: bool = false
	var right_blocked: bool = false
	for j in tiles.size():
		if j == idx:
			continue
		var o: Dictionary = tiles[j]
		if bool(o["gone"]):
			continue
		if int(o["z"]) > int(t["z"]) and int(o["x"]) == int(t["x"]) and int(o["y"]) == int(t["y"]):
			return false
		if int(o["z"]) == int(t["z"]) and int(o["y"]) == int(t["y"]):
			if int(o["x"]) == int(t["x"]) - 1:
				left_blocked = true
			elif int(o["x"]) == int(t["x"]) + 1:
				right_blocked = true
	return not left_blocked or not right_blocked

func _find_pair() -> Array:
	var free_by_type: Dictionary = {}
	for i in tiles.size():
		if _is_free(i):
			var t: int = int(tiles[i]["t"])
			if free_by_type.has(t):
				return [int(free_by_type[t]), i]
			free_by_type[t] = i
	return []

func _remaining() -> int:
	var n: int = 0
	for t in tiles:
		if not bool(t["gone"]):
			n += 1
	return n

func game_update(delta: float) -> void:
	if not ended:
		elapsed += delta

func _tile_w() -> float:
	return minf(84.0 * S, (W - 2.0 * margin()) / float(cols))

func _tile_h() -> float:
	return _tile_w() * 1.3

func _board_origin() -> Vector2:
	var bw: float = _tile_w() * float(cols)
	var bh: float = _tile_h() * 0.94 * float(rows)
	return Vector2((W - bw) / 2.0, 205.0 * S + maxf(0.0, (800.0 * S - bh) / 2.0))

func _tile_rect(idx: int) -> Rect2:
	var t: Dictionary = tiles[idx]
	var origin: Vector2 = _board_origin()
	var z: int = int(t["z"])
	var pos := Vector2(
		origin.x + float(int(t["x"])) * _tile_w() - float(z) * 7.0 * S,
		origin.y + float(int(t["y"])) * _tile_h() * 0.94 - float(z) * 9.0 * S)
	return Rect2(pos, Vector2(_tile_w() - 3.0 * S, _tile_h() - 3.0 * S))

func game_press(pos: Vector2) -> void:
	if ended:
		return
	# Topmost tile first: highest layer, then lowest row.
	var order: Array = []
	for i in tiles.size():
		if not bool(tiles[i]["gone"]):
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if int(tiles[a]["z"]) != int(tiles[b]["z"]):
			return int(tiles[a]["z"]) > int(tiles[b]["z"])
		return int(tiles[a]["y"]) > int(tiles[b]["y"]))
	for oi in order:
		var idx: int = int(oi)
		if _tile_rect(idx).has_point(pos):
			_tap_tile(idx)
			return

func _tap_tile(idx: int) -> void:
	if not _is_free(idx):
		play_sfx("hit", 0.8)
		status_text = "That tile is blocked — it needs a free side and nothing on top."
		add_shake(2.0)
		return
	if selected == idx:
		selected = -1
		play_sfx("click", 0.9)
		return
	if selected >= 0 and int(tiles[selected]["t"]) == int(tiles[idx]["t"]):
		tiles[selected]["gone"] = true
		tiles[idx]["gone"] = true
		pairs_done += 1
		streak += 1
		var gain: int = 20 + mini(30, streak * 2)
		add_score(gain)
		play_sfx("match", 1.0 + 0.03 * float(mini(streak, 8)))
		var ctr: Vector2 = (_tile_rect(selected).get_center() + _tile_rect(idx).get_center()) / 2.0
		burst(ctr, col("accent2"), 18, 300.0)
		floater(ctr, "+" + str(gain), col("accent"))
		selected = -1
		hint_pair.clear()
		_after_removal()
		return
	selected = idx
	play_sfx("click")
	status_text = _type_name(int(tiles[idx]["t"])) + " selected — find its twin."

func _after_removal() -> void:
	if _remaining() == 0:
		ended = true
		var time_bonus: int = maxi(0, 600 - int(elapsed) * 2) + level * 100
		add_score(time_bonus)
		finish_game(true, "Board cleared in " + _time_str() + "! Time bonus +" + str(time_bonus) + ".", "Layout Cleared!")
		return
	if _find_pair().is_empty():
		if shuffles_left > 0:
			status_text = "No free pairs! Tap SHUFFLE to re-deal the rest."
			set_hint("No moves — use a shuffle")
			play_sfx("lose", 1.4)
		else:
			ended = true
			finish_game(false, "No free pairs remain and no shuffles are left. " + str(pairs_done) + " of " + str(pairs_total) + " pairs cleared.")
	else:
		status_text = str(pairs_total - pairs_done) + " pairs to go — keep freeing the stack!"

func game_button(id: String) -> bool:
	if id == "hint" and not ended:
		if hints_left <= 0:
			status_text = "No hints left!"
			play_sfx("hit", 0.8)
			return true
		var pair: Array = _find_pair()
		if pair.is_empty():
			status_text = "No free pair exists — shuffle time."
			return true
		hints_left -= 1
		hint_pair = pair
		selected = int(pair[0])
		play_sfx("pop")
		status_text = "Hint: the glowing " + _type_name(int(tiles[int(pair[0])]["t"])) + " pair matches."
		return true
	if id == "shuffle" and not ended:
		if shuffles_left <= 0:
			status_text = "No shuffles left!"
			play_sfx("hit", 0.8)
			return true
		shuffles_left -= 1
		_reshuffle()
		play_sfx("splash")
		status_text = "Re-dealt into a fresh solvable layout."
		return true
	return false

func _reshuffle() -> void:
	var positions: Array = []
	var slots: Array = []
	for i in tiles.size():
		if not bool(tiles[i]["gone"]):
			var t: Dictionary = tiles[i]
			positions.append(Vector3i(int(t["x"]), int(t["y"]), int(t["z"])))
			slots.append(i)
	var types: Array = _assign_types(positions)
	for k in slots.size():
		tiles[int(slots[k])]["t"] = int(types[k])
	selected = -1
	hint_pair.clear()
	streak = 0

func _type_name(t: int) -> String:
	if t < 9:
		return str(t + 1) + " of Dots"
	if t < 18:
		return str(t - 8) + " of Bamboo"
	if t < 27:
		return str(t - 17) + " of Characters"
	if t < 31:
		return ["North Wind", "East Wind", "South Wind", "West Wind"][t - 27]
	return ["Red Dragon", "Green Dragon", "White Dragon"][t - 31]

func _time_str() -> String:
	var secs: int = int(elapsed)
	return str(secs / 60) + ":" + "%02d" % (secs % 60)

func _draw_face(rect: Rect2, t: int) -> void:
	var ctr: Vector2 = rect.get_center()
	var u: float = rect.size.x
	if t < 27:
		var suit: int = t / 9
		var n: int = t % 9 + 1
		var colors: Array = [Color("#2456a6"), Color("#1e8a4c"), Color("#c0392b")]
		var c: Color = colors[suit]
		text_left(str(n), rect.position + Vector2(5.0 * S, 13.0 * S), u * 0.3, c)
		# Pip pattern in a 3x3 grid (first n cells, centre-out order).
		var order: Array = [4, 0, 8, 2, 6, 1, 7, 3, 5]
		for k in n:
			var cell: int = int(order[k])
			var px: float = ctr.x + float(cell % 3 - 1) * u * 0.24
			var py: float = ctr.y + float(cell / 3 - 1) * u * 0.3 + u * 0.08
			if suit == 0:
				draw_circle(Vector2(px, py), u * 0.1, c)
				draw_circle(Vector2(px, py), u * 0.045, Color.WHITE)
			elif suit == 1:
				rr(Rect2(px - u * 0.05, py - u * 0.13, u * 0.1, u * 0.26), c, u * 0.04)
				draw_line(Vector2(px - u * 0.05, py), Vector2(px + u * 0.05, py), Color.WHITE, 2.0)
			else:
				var pts := PackedVector2Array([Vector2(px, py - u * 0.12), Vector2(px + u * 0.1, py), Vector2(px, py + u * 0.12), Vector2(px - u * 0.1, py)])
				draw_colored_polygon(pts, c)
	elif t < 31:
		var letters: Array = ["N", "E", "S", "W"]
		draw_circle(ctr, u * 0.34, Color("#2456a6"))
		text_center(str(letters[t - 27]), ctr, u * 0.52, Color.WHITE, u)
	else:
		var dcolors: Array = [Color("#c0392b"), Color("#1e8a4c"), Color("#2456a6")]
		var dc: Color = dcolors[t - 31]
		var pts2 := PackedVector2Array()
		for k in 8:
			var ang: float = TAU * float(k) / 8.0
			var rad: float = u * (0.36 if k % 2 == 0 else 0.2)
			pts2.append(ctr + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts2, dc)
		draw_circle(ctr, u * 0.13, Color("#f7f0dc"))
		text_center("D", ctr, u * 0.3, dc, u)

func game_draw() -> void:
	hud("PAIRS " + str(pairs_done) + "/" + str(pairs_total), "TIME " + _time_str())
	text_center(status_text, Vector2(W / 2.0, top_y() + 104.0 * S), 28.0 * S, Color.WHITE, W - 2.0 * margin())
	# Felt mat under the stack
	var origin: Vector2 = _board_origin()
	var mat := Rect2(origin - Vector2(26.0, 30.0) * S, Vector2(_tile_w() * float(cols) + 52.0 * S, _tile_h() * 0.94 * float(rows) + 58.0 * S))
	rr(mat, Color(0, 0, 0, 0.25), 26.0 * S, Color(1, 1, 1, 0.18), 1)
	# Draw low layers first, then top rows last within a layer.
	var order: Array = []
	for i in tiles.size():
		if not bool(tiles[i]["gone"]):
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if int(tiles[a]["z"]) != int(tiles[b]["z"]):
			return int(tiles[a]["z"]) < int(tiles[b]["z"])
		if int(tiles[a]["y"]) != int(tiles[b]["y"]):
			return int(tiles[a]["y"]) < int(tiles[b]["y"])
		return int(tiles[a]["x"]) < int(tiles[b]["x"]))
	for oi in order:
		var idx: int = int(oi)
		var rect: Rect2 = _tile_rect(idx)
		var free: bool = _is_free(idx)
		var z: int = int(tiles[idx]["z"])
		# Tile body with a bamboo-toned side edge for depth.
		rr(rect.grow(2.0 * S), Color("#8a6d3b"), 10.0 * S)
		var face: Color = Color("#f7f0dc") if free else Color("#cbbfa3")
		if idx == selected:
			rr(rect.grow(6.0 * S), Color(col("accent"), 0.75), 13.0 * S)
		elif hint_pair.has(idx):
			var pulse: float = 0.45 + 0.3 * sin(time * 6.0)
			rr(rect.grow(6.0 * S), Color(col("accent2"), pulse), 13.0 * S)
		elif free:
			rr(rect.grow(3.0 * S), Color(1, 1, 1, 0.22), 11.0 * S)
		rr(rect, face, 9.0 * S, Color(0, 0, 0, 0.3), 1)
		if z > 0:
			rr(Rect2(rect.position, Vector2(rect.size.x, 7.0 * S)), Color(1, 1, 1, 0.5), 4.0 * S)
		_draw_face(rect, int(tiles[idx]["t"]))
		if not free:
			rr(rect, Color(0.25, 0.18, 0.35, 0.28), 9.0 * S)
	# Buttons
	var by: float = H - 196.0 * S
	var bw: float = (W - 2.0 * margin() - 20.0 * S) / 2.0
	add_button("hint", Rect2(margin(), by, bw, 84.0 * S), "HINT ×" + str(hints_left), col("accent"), Color("#263238"), 32.0)
	add_button("shuffle", Rect2(margin() + bw + 20.0 * S, by, bw, 84.0 * S), "SHUFFLE ×" + str(shuffles_left), col("accent2"), Color("#123524"), 32.0)
	text_center("Score " + str(score) + "  •  Level " + str(level) + "  •  " + str(_remaining()) + " tiles left", Vector2(W / 2.0, H - 64.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), W - 2.0 * margin())
