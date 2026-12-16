extends "res://scripts/framework.gd"
# Bridge Builder Lite — place beams on a budget, then send the truck across.

var cols: int = 5 # spans across the gap
var beams: Array = [] # {a, b, cost}
var budget: int = 110
var spent: int = 0
var selected_node: int = -1
var hover_pos := Vector2.ZERO
var erase_mode: bool = false
var mode: String = "build" # build / test / falling / done
var attempts: int = 3
var truck_x: float = 0.0
var truck_y: float = 0.0
var truck_vy: float = 0.0
var truck_rot: float = 0.0
var sag: float = 0.0
var stress_timer: float = 0.0
var stress_beam: int = -1
var end_timer: float = -1.0
var end_won: bool = false
var total_score: int = 0
var splash_done: bool = false

const ROWS := 4
const DECK_ROW := 2

func config() -> Dictionary:
	return {
		"title": "Bridge Builder Lite",
		"tagline": "Build it strong. Send the truck. Mind the budget!",
		"howto": "Tap two glowing nodes to place a beam between them. Longer beams cost more, and your budget is limited. Tap an existing beam's nodes again (or use ERASE) to remove it and get a refund.\n\nDeck beams alone are weak over wide gaps — triangles are strong! Add verticals and diagonals up to the towers, or braces below the deck, so the load spreads to the cliffs.\n\nTap TEST to send the truck across. Over-stressed beams glow red and snap. You get 3 test runs per level; wider gaps and tighter budgets await. Keys: T test, E erase, C clear.",
		"seed": 3505, "sfx_base": 349.2,
		"music_notes": [349.2, 440.0, 523.3, 698.5, 523.3, 440.0],
		"palette": {"bg_top": Color("#2e5a88"), "bg_bottom": Color("#7fb069"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#2f4a5e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# cliffs, truss bridge, truck
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.2, r * 1.05), c + Vector2(-r * 1.2, r * 0.1), c + Vector2(-r * 0.72, r * 0.1), c + Vector2(-r * 0.55, r * 1.05)]), Color("#6d8f5a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 1.2, r * 1.05), c + Vector2(r * 1.2, r * 0.1), c + Vector2(r * 0.72, r * 0.1), c + Vector2(r * 0.55, r * 1.05)]), Color("#6d8f5a"))
	draw_rect(Rect2(c + Vector2(-r * 0.62, r * 0.72), Vector2(r * 1.24, r * 0.34)), Color("#1e9be0"))
	var deck_y := c.y + r * 0.08
	var top_y2 := c.y - r * 0.62
	draw_line(Vector2(c.x - r * 0.85, deck_y), Vector2(c.x + r * 0.85, deck_y), Color("#8d5a2b"), r * 0.13)
	draw_line(Vector2(c.x - r * 0.55, top_y2), Vector2(c.x + r * 0.55, top_y2), Color("#8d5a2b"), r * 0.11)
	for i in 5:
		var x := c.x - r * 0.72 + float(i) * r * 0.36
		draw_line(Vector2(x, deck_y), Vector2(clampf(x, c.x - r * 0.55, c.x + r * 0.55), top_y2), Color("#a9743f"), r * 0.09)
		draw_circle(Vector2(x, deck_y), r * 0.07, col("accent2"))
	_draw_truck(Vector2(c.x, deck_y - r * 0.06), r * 0.62, 0.0)

func _gap_left() -> float:
	return W * 0.17

func _gap_right() -> float:
	return W * 0.83

func _deck_y() -> float:
	return H * 0.56

func _col_spacing() -> float:
	return (_gap_right() - _gap_left()) / float(cols)

func _node_pos(id: int) -> Vector2:
	var cx := id / ROWS
	var ry := id % ROWS
	return Vector2(_gap_left() + float(cx) * _col_spacing(), _deck_y() + float(ry - DECK_ROW) * 84.0 * S)

func _is_anchor(id: int) -> bool:
	var cx := id / ROWS
	return cx == 0 or cx == cols

func game_start() -> void:
	if level == 1:
		total_score = 0
	cols = mini(4 + level, 9)
	budget = cols * 20 + 10
	beams.clear()
	spent = 0
	selected_node = -1
	erase_mode = false
	mode = "build"
	attempts = 3
	sag = 0.0
	stress_timer = 0.0
	stress_beam = -1
	end_timer = -1.0
	splash_done = false
	score = total_score
	_reset_truck()
	set_hint("Tap two nodes to place a beam. Triangles are strong!")

func _reset_truck() -> void:
	truck_x = _gap_left() - 110.0 * S
	truck_y = _deck_y()
	truck_vy = 0.0
	truck_rot = 0.0
	sag = 0.0

func setup_demo() -> void:
	total_score = 860
	score = 860
	# handsome truss: deck + top chord + verticals + diagonals
	for cx in cols:
		_add_beam(cx * ROWS + DECK_ROW, (cx + 1) * ROWS + DECK_ROW, true)
		_add_beam(cx * ROWS + 1, (cx + 1) * ROWS + 1, true)
		_add_beam(cx * ROWS + DECK_ROW, (cx + 1) * ROWS + 1, true)
	for cx in range(0, cols + 1):
		_add_beam(cx * ROWS + DECK_ROW, cx * ROWS + 1, true)
	mode = "test"
	truck_x = lerpf(_gap_left(), _gap_right(), 0.38)
	truck_y = _deck_y()
	attempts = 3

func _beam_cost(a: int, b: int) -> int:
	var d := _node_pos(a).distance_to(_node_pos(b)) / maxf(1.0, _col_spacing())
	return maxi(4, int(round(d * 10.0)))

func _find_beam(a: int, b: int) -> int:
	for i in beams.size():
		var bm: Dictionary = beams[i]
		if (int(bm["a"]) == a and int(bm["b"]) == b) or (int(bm["a"]) == b and int(bm["b"]) == a):
			return i
	return -1

func _add_beam(a: int, b: int, free: bool = false) -> bool:
	if a == b or _find_beam(a, b) >= 0:
		return false
	var max_len := _col_spacing() * 2.75
	if _node_pos(a).distance_to(_node_pos(b)) > max_len:
		set_hint("That beam is too long — connect closer nodes.")
		play_sfx("hit", 0.7)
		return false
	var cost := _beam_cost(a, b)
	if not free and spent + cost > budget:
		set_hint("Over budget! That beam costs " + str(cost) + ".")
		play_sfx("hit", 0.7)
		add_shake(4.0)
		return false
	beams.append({"a": a, "b": b, "cost": cost})
	spent += cost
	if not free:
		play_sfx("pop", 1.0)
		burst(_node_pos(b), col("accent2"), 8, 160.0)
	return true

func _remove_beam(i: int) -> void:
	if i < 0 or i >= beams.size():
		return
	spent -= int(beams[i]["cost"])
	beams.remove_at(i)
	play_sfx("click", 0.8)

func _node_at(pos: Vector2) -> int:
	var best := -1
	var best_d := 40.0 * S
	for cx in range(0, cols + 1):
		for ry in ROWS:
			var id: int = cx * ROWS + ry
			var d := pos.distance_to(_node_pos(id))
			if d < best_d:
				best_d = d
				best = id
	return best

func _beam_at(pos: Vector2) -> int:
	var best := -1
	var best_d := 26.0 * S
	for i in beams.size():
		var a := _node_pos(int(beams[i]["a"]))
		var b := _node_pos(int(beams[i]["b"]))
		var ab := b - a
		var t := clampf((pos - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
		var d := pos.distance_to(a + ab * t)
		if d < best_d:
			best_d = d
			best = i
	return best

func _hops() -> Dictionary:
	# BFS distance from cliff anchors through beams
	var dist: Dictionary = {}
	var queue: Array = []
	for cx in [0, cols]:
		for ry in ROWS:
			var id: int = cx * ROWS + ry
			dist[id] = 0
			queue.append(id)
	while queue.size() > 0:
		var cur: int = int(queue.pop_front())
		for bm in beams:
			var other := -1
			if int(bm["a"]) == cur:
				other = int(bm["b"])
			elif int(bm["b"]) == cur:
				other = int(bm["a"])
			if other >= 0 and not dist.has(other):
				dist[other] = int(dist[cur]) + 1
				queue.append(other)
	return dist

func _beam_stress(i: int, hops: Dictionary) -> float:
	var bm: Dictionary = beams[i]
	var a := int(bm["a"])
	var b := int(bm["b"])
	var hop_avg := (float(hops.get(a, 6)) + float(hops.get(b, 6))) / 2.0
	var braces := 0
	for j in beams.size():
		if j == i:
			continue
		var ob: Dictionary = beams[j]
		var oa := int(ob["a"])
		var obb := int(ob["b"])
		var is_deck := oa % ROWS == DECK_ROW and obb % ROWS == DECK_ROW
		if not is_deck and (oa == a or obb == a or oa == b or obb == b):
			braces += 1
	var len_cells := _node_pos(a).distance_to(_node_pos(b)) / maxf(1.0, _col_spacing())
	var stress := (0.42 + 0.17 * hop_avg) * (float(cols) / 5.0) * (0.75 + 0.25 * len_cells)
	stress /= 1.0 + 0.42 * float(braces)
	return stress

func _support_beam(x: float) -> int:
	for i in beams.size():
		var bm: Dictionary = beams[i]
		var a := int(bm["a"])
		var b := int(bm["b"])
		if a % ROWS == DECK_ROW and b % ROWS == DECK_ROW:
			var xa := _node_pos(a).x
			var xb := _node_pos(b).x
			if x >= minf(xa, xb) - 2.0 and x <= maxf(xa, xb) + 2.0:
				return i
	return -1

func game_update(delta: float) -> void:
	if end_timer > 0.0:
		end_timer -= delta
		if end_timer <= 0.0:
			end_timer = -1.0
			if end_won:
				finish_game(true, "The truck crossed a " + str(cols) + "-span gap with " + str(budget - spent) + " budget to spare. Engineering triumph!", "Bridge Holds!")
			else:
				finish_game(false, "Three trucks took a swim in the river. Add triangles, spread the load to the cliffs, and rebuild!", "Bridge Down")
		return
	if mode == "test":
		truck_x += 118.0 * S * delta
		var on_bridge := truck_x > _gap_left() and truck_x < _gap_right()
		if on_bridge:
			var si := _support_beam(truck_x)
			if si < 0:
				_start_fall()
				return
			var stress := _beam_stress(si, _hops())
			sag = lerpf(sag, stress * 15.0 * S, delta * 6.0)
			truck_y = _deck_y() + sag
			if stress > 1.0:
				stress_beam = si
				stress_timer += delta
				if stress_timer > 0.4:
					burst(_node_pos(int(beams[si]["a"])).lerp(_node_pos(int(beams[si]["b"])), 0.5), Color("#ff8a3d"), 26, 340.0)
					play_sfx("explode", 1.2)
					add_shake(12.0)
					_remove_beam(si)
					stress_timer = 0.0
					stress_beam = -1
					_start_fall()
					return
			else:
				stress_timer = maxf(0.0, stress_timer - delta * 2.0)
				if stress > 0.72 and rng.randf() < delta * 2.0:
					play_sfx("hit", 0.55) # creak
		else:
			sag = lerpf(sag, 0.0, delta * 6.0)
			truck_y = _deck_y() + sag
		if truck_x >= _gap_right() + 120.0 * S:
			mode = "done"
			end_won = true
			end_timer = 0.9
			var gain := 400 + (budget - spent) * 3 + attempts * 100
			total_score += gain
			score = total_score
			play_sfx("coin", 1.2)
			burst(Vector2(truck_x, truck_y - 60.0 * S), col("accent2"), 28, 320.0)
			floater(Vector2(truck_x - 60.0 * S, truck_y - 120.0 * S), "+" + str(gain), col("accent2"))
	elif mode == "falling":
		truck_vy += 900.0 * S * delta
		truck_y += truck_vy * delta
		truck_x += 60.0 * S * delta
		truck_rot += delta * 1.4
		var river_y := H - 92.0 * S
		if truck_y > river_y and not splash_done:
			splash_done = true
			play_sfx("splash", 0.9)
			burst(Vector2(truck_x, river_y), Color("#38e1ff"), 34, 360.0)
			add_shake(8.0)
		if truck_y > river_y + 90.0 * S:
			attempts -= 1
			if attempts <= 0:
				mode = "done"
				end_won = false
				end_timer = 0.7
			else:
				mode = "build"
				splash_done = false
				_reset_truck()
				set_hint("Splash! " + str(attempts) + " test run" + ("s" if attempts > 1 else "") + " left — strengthen the red spots!")

func _start_fall() -> void:
	mode = "falling"
	truck_vy = 30.0 * S
	splash_done = false
	play_sfx("hit", 0.6)

func game_press(pos: Vector2) -> void:
	hover_pos = pos
	if mode != "build":
		return
	if erase_mode:
		var bi := _beam_at(pos)
		if bi >= 0:
			_remove_beam(bi)
			set_hint("Beam removed and refunded.")
		return
	var node := _node_at(pos)
	if node < 0:
		selected_node = -1
		return
	if selected_node < 0:
		selected_node = node
		play_sfx("click", 1.25)
	elif selected_node == node:
		selected_node = -1
	else:
		var existing := _find_beam(selected_node, node)
		if existing >= 0:
			_remove_beam(existing)
			set_hint("Beam removed and refunded.")
			selected_node = -1
		elif _add_beam(selected_node, node):
			selected_node = node # chain beams quickly
		else:
			selected_node = node

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	hover_pos = pos

func game_button(id: String) -> bool:
	if id == "test":
		if mode != "build":
			return true
		if beams.is_empty():
			set_hint("Place some beams first — the truck can't fly!")
			play_sfx("hit", 0.7)
			return true
		mode = "test"
		selected_node = -1
		erase_mode = false
		_reset_truck()
		play_sfx("bounce", 0.8)
		set_hint("Here comes the truck...")
		return true
	if id == "erase":
		erase_mode = not erase_mode
		selected_node = -1
		play_sfx("click")
		if erase_mode:
			set_hint("ERASE mode: tap a beam to remove it.")
		return true
	if id == "clear":
		if mode == "build":
			beams.clear()
			spent = 0
			selected_node = -1
			play_sfx("pop", 0.8)
			set_hint("All beams cleared and refunded.")
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_T:
			game_button("test")
		KEY_E:
			game_button("erase")
		KEY_C:
			game_button("clear")

func _draw_truck(c: Vector2, s: float, rot: float) -> void:
	# c is the wheel-contact centre; s ~ half length
	var fwd := Vector2(cos(rot), sin(rot))
	var up := Vector2(sin(rot), -cos(rot))
	var cargo_c := c + up * s * 0.62 - fwd * s * 0.34
	var cab_c := c + up * s * 0.5 + fwd * s * 0.58
	# cargo box
	var box := PackedVector2Array()
	for off in [Vector2(-0.62, -0.42), Vector2(0.62, -0.42), Vector2(0.62, 0.42), Vector2(-0.62, 0.42)]:
		box.append(cargo_c + fwd * off.x * s + up * off.y * s)
	draw_colored_polygon(box, Color("#e63946"))
	var stripe := PackedVector2Array()
	for off in [Vector2(-0.62, -0.1), Vector2(0.62, -0.1), Vector2(0.62, 0.12), Vector2(-0.62, 0.12)]:
		stripe.append(cargo_c + fwd * off.x * s + up * off.y * s)
	draw_colored_polygon(stripe, Color.WHITE)
	# cab
	var cab := PackedVector2Array()
	for off in [Vector2(-0.34, -0.34), Vector2(0.3, -0.34), Vector2(0.42, 0.05), Vector2(0.42, 0.4), Vector2(-0.34, 0.4)]:
		cab.append(cab_c + fwd * off.x * s + up * off.y * s)
	draw_colored_polygon(cab, Color("#ffb703"))
	var win := PackedVector2Array()
	for off in [Vector2(-0.2, -0.26), Vector2(0.22, -0.26), Vector2(0.32, 0.02), Vector2(-0.2, 0.02)]:
		win.append(cab_c + fwd * off.x * s + up * off.y * s)
	draw_colored_polygon(win, Color("#b8fff1"))
	# wheels
	for wx in [-0.62, 0.58]:
		var wc: Vector2 = c + fwd * wx * s + up * s * 0.2
		draw_circle(wc, s * 0.21, Color("#263238"))
		draw_circle(wc, s * 0.1, Color("#cfd8dc"))

func game_draw() -> void:
	# sun + clouds
	draw_circle(Vector2(W * 0.9, top_y() + 66.0 * S), 42.0 * S, Color("#ffd60a", 0.9))
	draw_circle(Vector2(W * 0.9, top_y() + 66.0 * S), 58.0 * S, Color("#ffd60a", 0.25))
	for i in 4:
		var cxp := fmod(float(i) * 340.0 * S + time * 12.0 * S, W + 240.0 * S) - 120.0 * S
		var cyp := top_y() + (52.0 + float(i % 2) * 44.0) * S
		draw_circle(Vector2(cxp, cyp), 30.0 * S, Color(1, 1, 1, 0.75))
		draw_circle(Vector2(cxp + 34.0 * S, cyp + 6.0 * S), 24.0 * S, Color(1, 1, 1, 0.75))
		draw_circle(Vector2(cxp - 34.0 * S, cyp + 8.0 * S), 22.0 * S, Color(1, 1, 1, 0.75))
	# river
	var river_y := H - 92.0 * S
	draw_rect(Rect2(0, river_y, W, H - river_y), Color("#1e9be0"))
	for i in 18:
		var wx := fmod(float(i) * 83.0 * S + time * 46.0 * S, W)
		draw_arc(Vector2(wx, river_y + 26.0 * S + float(i % 3) * 20.0 * S), 20.0 * S, PI * 0.1, PI * 0.9, 12, Color(1, 1, 1, 0.4), 3.0 * S)
	# cliffs
	var dy := _deck_y()
	for side in [-1.0, 1.0]:
		var edge := _gap_left() if side < 0.0 else _gap_right()
		var outer := 0.0 if side < 0.0 else W
		var cliff := PackedVector2Array([Vector2(outer, dy), Vector2(edge, dy),
			Vector2(edge - side * 46.0 * S, river_y + 10.0 * S), Vector2(outer, river_y + 10.0 * S)])
		draw_colored_polygon(cliff, Color("#8a6d4f"))
		draw_rect(Rect2(minf(outer, edge), dy - 16.0 * S, absf(edge - outer), 18.0 * S), Color("#57b874"))
		# road
		draw_rect(Rect2(minf(outer, edge), dy - 5.0 * S, absf(edge - outer), 7.0 * S), Color("#455a64"))
		# trees
		for ti in 2:
			var tx: float = outer + side * -(52.0 + float(ti) * 78.0) * S
			if side > 0.0:
				tx = W - (52.0 + float(ti) * 78.0) * S
			draw_rect(Rect2(tx - 5.0 * S, dy - 52.0 * S, 10.0 * S, 38.0 * S), Color("#6d4c2f"))
			draw_circle(Vector2(tx, dy - 72.0 * S), 28.0 * S, Color("#2e9e4f"))
			draw_circle(Vector2(tx - 16.0 * S, dy - 54.0 * S), 19.0 * S, Color("#3f9e5f"))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W / 2.0 - 330.0 * S, top_y() + 78.0 * S, 320.0 * S, 50.0 * S),
		"BUDGET  " + str(spent) + " / " + str(budget), 26.0)
	chip(Rect2(W / 2.0 + 10.0 * S, top_y() + 78.0 * S, 320.0 * S, 50.0 * S),
		"TEST RUNS  " + str(maxi(0, attempts)), 26.0)
	# beams
	var hops := _hops()
	for i in beams.size():
		var a := _node_pos(int(beams[i]["a"]))
		var b := _node_pos(int(beams[i]["b"]))
		var is_deck := int(beams[i]["a"]) % ROWS == DECK_ROW and int(beams[i]["b"]) % ROWS == DECK_ROW
		var beam_col := Color("#8d5a2b") if is_deck else Color("#a9743f")
		if mode == "test" and is_deck:
			var stress := _beam_stress(i, hops)
			if stress > 1.0:
				beam_col = Color("#ff2e2e") if int(time * 8.0) % 2 == 0 else Color("#ff8a3d")
			elif stress > 0.72:
				beam_col = Color("#ffb703")
			else:
				beam_col = Color("#2ee66b")
		var mid := a.lerp(b, 0.5)
		var draw_mid := mid
		if is_deck and mode == "test" and truck_x > minf(a.x, b.x) and truck_x < maxf(a.x, b.x):
			draw_mid = mid + Vector2(0, sag)
		draw_line(a, draw_mid, Color(0, 0, 0, 0.3), 17.0 * S)
		draw_line(draw_mid, b, Color(0, 0, 0, 0.3), 17.0 * S)
		draw_line(a, draw_mid, beam_col, 12.0 * S)
		draw_line(draw_mid, b, beam_col, 12.0 * S)
	# preview beam
	if mode == "build" and selected_node >= 0 and not erase_mode:
		var from := _node_pos(selected_node)
		draw_line(from, hover_pos, Color(1, 1, 1, 0.55), 6.0 * S)
		var near := _node_at(hover_pos)
		if near >= 0 and near != selected_node:
			text_center("cost " + str(_beam_cost(selected_node, near)), hover_pos + Vector2(0, -34.0 * S), 27.0 * S, Color.WHITE, 220.0 * S)
	# nodes
	if mode == "build":
		for cx in range(0, cols + 1):
			for ry in ROWS:
				var id: int = cx * ROWS + ry
				var p := _node_pos(id)
				var pulse := 1.0 + 0.14 * sin(time * 3.4 + float(id))
				if id == selected_node:
					draw_circle(p, 19.0 * S * pulse, Color(col("accent2"), 0.45))
					draw_circle(p, 12.0 * S, col("accent2"))
				elif _is_anchor(id):
					draw_circle(p, 11.0 * S, col("accent"))
					draw_circle(p, 5.0 * S, Color.WHITE)
				else:
					draw_circle(p, 10.0 * S, Color(1, 1, 1, 0.85))
					draw_circle(p, 5.0 * S, col("panel"))
	# truck
	_draw_truck(Vector2(truck_x, truck_y), 62.0 * S, truck_rot)
	# controls
	if mode == "build":
		var by := H - 92.0 * S - 98.0 * S
		add_button("test", Rect2(margin(), by, 270.0 * S, 86.0 * S), "TEST ▶", Color("#2e9e4f"), Color.WHITE, 38.0)
		add_button("erase", Rect2(margin() + 290.0 * S, by, 230.0 * S, 86.0 * S), "ERASE", col("accent") if erase_mode else Color(0, 0, 0, 0.35), Color.WHITE, 34.0)
		add_button("clear", Rect2(margin() + 540.0 * S, by, 230.0 * S, 86.0 * S), "CLEAR", Color(0, 0, 0, 0.35), Color.WHITE, 34.0)
		text_center("Orange nodes are cliff anchors — connect to them for strength!", Vector2(W - margin() - 300.0 * S, by + 43.0 * S), 25.0 * S, Color(1, 1, 1, 0.9), 600.0 * S)
	elif mode == "test":
		chip(Rect2(W / 2.0 - 170.0 * S, H - 92.0 * S - 84.0 * S, 340.0 * S, 56.0 * S), "TESTING...", 30.0)
