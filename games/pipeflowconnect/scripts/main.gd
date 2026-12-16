extends "res://scripts/framework.gd"
# Pipe Flow Connect — rotate pipes to carry water from the pump to garden taps.
# Layouts come from a spanning tree, so a solution always exists.

var cols: int = 5
var rows: int = 5
var tiles: Array = [] # rows x cols of {type, rot, sol}
var flowing: Dictionary = {} # "x,y" -> true
var targets: Array = [] # Array[Vector2i] on the right edge
var source := Vector2i(0, 2)
var moves: int = 0
var cursor := Vector2i(2, 2)
var rot_anim: Dictionary = {}
var win_timer: float = -1.0
var flow_score_given: int = 0

func config() -> Dictionary:
	return {
		"title": "Pipe Flow Connect",
		"tagline": "Twist the pipes and water the whole garden!",
		"howto": "Tap a pipe tile to rotate it. Water flows from the pump on the left through every connected pipe.\n\nConnect the flow to every garden tap on the right to win. Glowing blue pipes are carrying water.\n\nArrow keys move the cursor and Space rotates. Bigger gardens and more taps arrive each level — solve in fewer moves for a bigger bonus!",
		"seed": 1818, "sfx_base": 500.0,
		"music_notes": [329.6, 392.0, 493.9, 659.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#0d3b2e"), "bg_bottom": Color("#1e7a4f"), "accent": Color("#00b4d8"), "accent2": Color("#ffd60a"), "panel": Color("#14532d")},
	}

# Directions: 0=N 1=E 2=S 3=W
func dir_vec(d: int) -> Vector2i:
	return [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][d]

func base_openings(type: String) -> Array:
	match type:
		"straight": return [0, 2]
		"elbow": return [0, 1]
		"tee": return [0, 1, 2]
		_: return [0, 1, 2, 3]

func openings(tile: Dictionary) -> Array:
	var out: Array = []
	for d in base_openings(str(tile["type"])):
		out.append((int(d) + int(tile["rot"])) % 4)
	return out

func draw_emblem(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-r * 0.95, r * 0.55), c + Vector2(0, r * 0.55), c + Vector2(0, -r * 0.55), c + Vector2(r * 0.95, -r * 0.55)])
	draw_polyline(pts, Color("#8d99ae"), r * 0.42)
	draw_polyline(pts, Color("#00b4d8"), r * 0.24)
	draw_circle(c + Vector2(0, r * 0.55), r * 0.24, Color("#00b4d8"))
	_draw_drop(c + Vector2(r * 0.72, -r * 0.05), r * 0.30)

func _draw_drop(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0 * TAU
		var p := Vector2(sin(t), -cos(t))
		p.y *= 1.25
		if p.y < 0.0:
			p.x *= 1.0 + p.y * 0.55
		pts.append(c + p * r)
	draw_colored_polygon(pts, Color("#4cc9f0"))
	draw_circle(c + Vector2(-r * 0.3, r * 0.25), r * 0.22, Color(1, 1, 1, 0.65))

func game_start() -> void:
	cols = mini(4 + level, 8)
	rows = cols
	moves = 0
	win_timer = -1.0
	rot_anim.clear()
	flow_score_given = 0
	_generate()
	cursor = Vector2i(cols / 2, rows / 2)
	_recompute_flow()
	set_hint("Tap pipes to rotate them!")

func _generate() -> void:
	source = Vector2i(0, rows / 2)
	# Targets: distinct rows on the right edge.
	var n_targets := mini(1 + level, 4)
	var row_pool: Array = []
	for y in rows:
		row_pool.append(y)
	row_pool.shuffle()
	targets.clear()
	for i in mini(n_targets, rows):
		targets.append(Vector2i(cols - 1, int(row_pool[i])))
	# Randomized DFS spanning tree from the source.
	var required: Dictionary = {}
	for y in rows:
		for x in cols:
			required[str(x) + "," + str(y)] = []
	var visited: Dictionary = {str(source.x) + "," + str(source.y): true}
	var stack: Array = [source]
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var options: Array = []
		for d in 4:
			var n: Vector2i = cur + dir_vec(d)
			if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows and not visited.has(str(n.x) + "," + str(n.y)):
				options.append(d)
		if options.is_empty():
			stack.pop_back()
			continue
		var d: int = int(options[rng.randi_range(0, options.size() - 1)])
		var nxt: Vector2i = cur + dir_vec(d)
		visited[str(nxt.x) + "," + str(nxt.y)] = true
		(required[str(cur.x) + "," + str(cur.y)] as Array).append(d)
		(required[str(nxt.x) + "," + str(nxt.y)] as Array).append((d + 2) % 4)
		stack.append(nxt)
	# The pump feeds in from the west; taps drain out to the east.
	(required[str(source.x) + "," + str(source.y)] as Array).append(3)
	for t in targets:
		(required[str(t.x) + "," + str(t.y)] as Array).append(1)
	# Choose a pipe type + solution rotation covering the required openings.
	tiles.clear()
	for y in rows:
		var row: Array = []
		for x in cols:
			var req: Array = required[str(x) + "," + str(y)]
			var tile := _tile_for(req)
			row.append(tile)
		tiles.append(row)
	# Scramble rotations; make sure the puzzle is not already solved.
	for attempt in 24:
		for y in rows:
			for x in cols:
				var tile: Dictionary = tiles[y][x]
				if str(tile["type"]) == "cross":
					tile["rot"] = 0
				else:
					var r := rng.randi_range(0, 3)
					if r == int(tile["sol"]) and rng.randf() < 0.8:
						r = (r + rng.randi_range(1, 3)) % 4
					tile["rot"] = r
		_recompute_flow()
		if not _all_targets_flowing():
			break

func _tile_for(req: Array) -> Dictionary:
	var uniq: Array = []
	for d in req:
		if not uniq.has(int(d)):
			uniq.append(int(d))
	if uniq.size() >= 4:
		return {"type": "cross", "rot": 0, "sol": 0}
	if uniq.size() == 3:
		for rot in 4:
			var opens: Array = []
			for d in base_openings("tee"):
				opens.append((int(d) + rot) % 4)
			if _covers(opens, uniq):
				return {"type": "tee", "rot": rot, "sol": rot}
	if uniq.size() == 2:
		var kind := "straight" if (int(uniq[0]) + 2) % 4 == int(uniq[1]) else "elbow"
		for rot in 4:
			var opens: Array = []
			for d in base_openings(kind):
				opens.append((int(d) + rot) % 4)
			if _covers(opens, uniq):
				return {"type": kind, "rot": rot, "sol": rot}
	# Single required opening: straight pipe through it (one spare mouth).
	var d0 := int(uniq[0]) if not uniq.is_empty() else 0
	var sol := d0 % 2
	return {"type": "straight", "rot": sol, "sol": sol}

func _covers(opens: Array, req: Array) -> bool:
	for d in req:
		if not opens.has(int(d)):
			return false
	return true

func _recompute_flow() -> void:
	flowing.clear()
	if not openings(tiles[source.y][source.x]).has(3):
		return
	var queue: Array = [source]
	flowing[str(source.x) + "," + str(source.y)] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in openings(tiles[cur.y][cur.x]):
			var n: Vector2i = cur + dir_vec(int(d))
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows:
				continue
			if flowing.has(str(n.x) + "," + str(n.y)):
				continue
			if openings(tiles[n.y][n.x]).has((int(d) + 2) % 4):
				flowing[str(n.x) + "," + str(n.y)] = true
				queue.append(n)

func _target_flowing(t: Vector2i) -> bool:
	return flowing.has(str(t.x) + "," + str(t.y)) and openings(tiles[t.y][t.x]).has(1)

func _all_targets_flowing() -> bool:
	for t in targets:
		if not _target_flowing(t):
			return false
	return true

func _targets_done() -> int:
	var n := 0
	for t in targets:
		if _target_flowing(t):
			n += 1
	return n

func grid_rect() -> Rect2:
	var avail_w := W - 2.0 * margin() - 196.0 * S
	var area_top := top_y() + 150.0 * S
	var avail_h := bottom_y() - 130.0 * S - area_top
	var cell := minf(avail_w / float(cols), avail_h / float(rows))
	var w := cell * cols
	var h := cell * rows
	return Rect2(W / 2.0 - w / 2.0 + 14.0 * S, area_top + maxf(0.0, (avail_h - h) / 2.0), w, h)

func cell_center(cell: Vector2i) -> Vector2:
	var gr := grid_rect()
	var cs := gr.size.x / cols
	return gr.position + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func _rotate_tile(cell: Vector2i) -> void:
	if win_timer >= 0.0:
		return
	var tile: Dictionary = tiles[cell.y][cell.x]
	tile["rot"] = (int(tile["rot"]) + 1) % 4
	rot_anim[str(cell.x) + "," + str(cell.y)] = -PI / 2.0
	moves += 1
	cursor = cell
	var before := flowing.size()
	_recompute_flow()
	var gained := flowing.size() - before
	if gained > 0:
		play_sfx("splash", 1.0 + minf(0.5, gained * 0.05))
		var pts := gained * 10
		add_score(pts)
		flow_score_given += pts
		floater(cell_center(cell) + Vector2(0, -40.0 * S), "+" + str(pts), Color("#4cc9f0"))
	else:
		play_sfx("click", 1.15)
	if _all_targets_flowing():
		win_timer = 1.0
		play_sfx("coin", 1.2)
		for t in targets:
			burst(cell_center(t) + Vector2(grid_rect().size.x / cols * 0.7, 0), Color("#4cc9f0"), 22, 280.0)

func game_press(pos: Vector2) -> void:
	var gr := grid_rect()
	if not gr.has_point(pos):
		return
	var cs := gr.size.x / cols
	var cell := Vector2i(int((pos.x - gr.position.x) / cs), int((pos.y - gr.position.y) / cs))
	if cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows:
		_rotate_tile(cell)

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: cursor.x = maxi(0, cursor.x - 1)
		KEY_RIGHT, KEY_D: cursor.x = mini(cols - 1, cursor.x + 1)
		KEY_UP, KEY_W: cursor.y = maxi(0, cursor.y - 1)
		KEY_DOWN, KEY_S: cursor.y = mini(rows - 1, cursor.y + 1)
		KEY_SPACE, KEY_ENTER: _rotate_tile(cursor)

func game_update(delta: float) -> void:
	for key in rot_anim.keys():
		var v := float(rot_anim[key])
		v = move_toward(v, 0.0, delta * 9.0)
		if absf(v) < 0.01:
			rot_anim.erase(key)
		else:
			rot_anim[key] = v
	if win_timer >= 0.0:
		win_timer -= delta
		if win_timer < 0.0:
			var bonus := maxi(0, 500 - moves * 8) + level * 100
			add_score(bonus)
			finish_game(true, "Every tap is flowing in " + str(moves) + " moves! Efficiency bonus +" + str(bonus) + ".")

func setup_demo() -> void:
	score = 460
	moves = 14
	# Solve the left half so water visibly flows in the screenshot.
	for y in rows:
		for x in cols:
			if x < cols / 2:
				var tile: Dictionary = tiles[y][x]
				tile["rot"] = int(tile["sol"])
	_recompute_flow()
	cursor = Vector2i(cols / 2, rows / 2)

func game_draw() -> void:
	var gr := grid_rect()
	var cs := gr.size.x / cols
	# Soil bed frame
	rr(gr.grow(16.0 * S), Color("#4e342e"), 24.0 * S, Color(0, 0, 0, 0.3), 2)
	# Pump house on the left
	var src_c := cell_center(source)
	var pump := Rect2(gr.position.x - 96.0 * S, src_c.y - 62.0 * S, 84.0 * S, 124.0 * S)
	rr(pump, Color("#b08968"), 14.0 * S, Color(0, 0, 0, 0.3), 2)
	var roof := PackedVector2Array([pump.position + Vector2(-8, 6) * S, pump.position + Vector2(pump.size.x / 2.0, -34.0 * S), pump.position + Vector2(pump.size.x + 8.0 * S, 6.0 * S)])
	draw_colored_polygon(roof, Color("#9d0208"))
	draw_circle(pump.get_center() + Vector2(0, -18.0 * S), 24.0 * S, Color("#4361ee"))
	draw_arc(pump.get_center() + Vector2(0, -18.0 * S), 24.0 * S, 0, TAU, 28, Color("#caf0f8"), 5.0 * S)
	for i in 3:
		var a := time * 2.2 + i * TAU / 3.0
		draw_line(pump.get_center() + Vector2(0, -18.0 * S), pump.get_center() + Vector2(cos(a), sin(a)) * 21.0 * S, Color("#caf0f8"), 5.0 * S)
	_draw_drop(pump.get_center() + Vector2(0, 34.0 * S), 15.0 * S)
	# Feed pipe from pump into the source tile
	draw_line(Vector2(pump.position.x + pump.size.x, src_c.y), Vector2(gr.position.x + cs * 0.5, src_c.y), Color("#6c757d"), cs * 0.34)
	draw_line(Vector2(pump.position.x + pump.size.x, src_c.y), Vector2(gr.position.x + cs * 0.5, src_c.y), Color("#00b4d8") if flowing.has(str(source.x) + "," + str(source.y)) else Color("#adb5bd"), cs * 0.20)
	# Tiles
	for y in rows:
		for x in cols:
			var cell := Vector2i(x, y)
			var rect := Rect2(gr.position + Vector2(x * cs, y * cs), Vector2(cs, cs))
			draw_rect(rect, Color("#2d6a4f") if (x + y) % 2 == 0 else Color("#28604a"))
			# grass tufts
			var r := RandomNumberGenerator.new()
			r.seed = 700 + x * 31 + y * 57
			for g in 3:
				var gp := rect.position + Vector2(r.randf() * cs, cs * (0.72 + r.randf() * 0.24))
				draw_line(gp, gp + Vector2(-4, -11) * S, Color("#40916c"), 3.0 * S)
				draw_line(gp, gp + Vector2(4, -13) * S, Color("#52b788"), 3.0 * S)
			_draw_pipe(cell, rect)
	# Cursor
	var crect := Rect2(gr.position + Vector2(cursor.x * cs, cursor.y * cs), Vector2(cs, cs)).grow(-4.0 * S)
	rr(crect, Color(1, 1, 1, 0.0), 12.0 * S, Color(col("accent2"), 0.75 + 0.25 * sin(time * 5.0)), 3)
	# Garden taps + flower pots on the right
	for t in targets:
		var tc := cell_center(t)
		var done := _target_flowing(t)
		var tap_x := gr.position.x + gr.size.x + 34.0 * S
		draw_line(Vector2(gr.position.x + gr.size.x - cs * 0.4, tc.y), Vector2(tap_x, tc.y), Color("#6c757d"), cs * 0.30)
		draw_line(Vector2(gr.position.x + gr.size.x - cs * 0.4, tc.y), Vector2(tap_x, tc.y), Color("#00b4d8") if done else Color("#adb5bd"), cs * 0.17)
		# faucet
		rr(Rect2(tap_x - 8.0 * S, tc.y - 26.0 * S, 16.0 * S, 40.0 * S), Color("#e63946"), 6.0 * S)
		draw_line(Vector2(tap_x - 20.0 * S, tc.y - 30.0 * S), Vector2(tap_x + 20.0 * S, tc.y - 30.0 * S), Color("#e63946"), 9.0 * S)
		draw_circle(Vector2(tap_x, tc.y - 30.0 * S), 8.0 * S, Color("#ffb703"))
		# pot + flower
		var pot := PackedVector2Array([Vector2(tap_x - 26.0 * S, tc.y + 34.0 * S), Vector2(tap_x + 26.0 * S, tc.y + 34.0 * S), Vector2(tap_x + 18.0 * S, tc.y + 66.0 * S), Vector2(tap_x - 18.0 * S, tc.y + 66.0 * S)])
		draw_colored_polygon(pot, Color("#bc6c25"))
		draw_line(Vector2(tap_x, tc.y + 34.0 * S), Vector2(tap_x, tc.y + 12.0 * S), Color("#2d6a4f"), 5.0 * S)
		for p in 5:
			var a := p * TAU / 5.0 + 0.4
			draw_circle(Vector2(tap_x, tc.y + 6.0 * S) + Vector2(cos(a), sin(a)) * 11.0 * S, 9.0 * S, Color("#ff8fab") if done else Color("#adb5bd"))
		draw_circle(Vector2(tap_x, tc.y + 6.0 * S), 7.0 * S, Color("#ffd60a"))
		if done:
			var drip_y := tc.y + 16.0 * S + fmod(time * 130.0 * S + t.y * 40.0, 26.0 * S)
			_draw_drop(Vector2(tap_x, drip_y), 7.0 * S)
			text_center("★", Vector2(tap_x, tc.y - 58.0 * S), 30.0 * S, col("accent2"), 60.0 * S)
	hud("SCORE  " + str(score), "MOVES  " + str(moves))
	chip(Rect2(W / 2.0 - 150.0 * S, top_y() + 68.0 * S, 300.0 * S, 52.0 * S), "TAPS  " + str(_targets_done()) + " / " + str(targets.size()) + "    LV " + str(level), 25.0)
	var by := bottom_y() - 104.0 * S
	add_button("restart", Rect2(W / 2.0 - 170.0 * S, by, 340.0 * S, 88.0 * S), "RESTART GARDEN", Color(1, 1, 1, 0.18), Color.WHITE, 30.0)

func _draw_pipe(cell: Vector2i, rect: Rect2) -> void:
	var tile: Dictionary = tiles[cell.y][cell.x]
	var center := rect.get_center()
	var cs := rect.size.x
	var is_flowing := flowing.has(str(cell.x) + "," + str(cell.y))
	var anim := float(rot_anim.get(str(cell.x) + "," + str(cell.y), 0.0))
	var base_rot := int(tile["rot"]) * PI / 2.0 + anim
	for d in base_openings(str(tile["type"])):
		var ang := -PI / 2.0 + int(d) * PI / 2.0 + base_rot
		var dirv := Vector2(cos(ang), sin(ang))
		var edge := center + dirv * cs * 0.52
		draw_line(center, edge, Color("#495057"), cs * 0.40)
		draw_line(center, edge, Color("#8d99ae"), cs * 0.30)
		draw_line(center - Vector2(-dirv.y, dirv.x) * cs * 0.07, edge - Vector2(-dirv.y, dirv.x) * cs * 0.07, Color(1, 1, 1, 0.35), cs * 0.07)
		if is_flowing:
			draw_line(center, edge, Color("#0077b6"), cs * 0.20)
			# animated water dashes flowing outward
			for k in 2:
				var t := fmod(time * 1.4 + float(k) * 0.5 + float(cell.x + cell.y) * 0.13, 1.0)
				var p := center + dirv * cs * 0.5 * t
				draw_circle(p, cs * 0.075, Color("#90e0ef"))
	draw_circle(center, cs * 0.21, Color("#495057"))
	draw_circle(center, cs * 0.165, Color("#00b4d8") if is_flowing else Color("#8d99ae"))
	draw_circle(center + Vector2(-cs * 0.05, -cs * 0.05), cs * 0.05, Color(1, 1, 1, 0.55))
