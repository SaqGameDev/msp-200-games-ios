extends "res://scripts/framework.gd"
# Dungeon Crawler Mini — turn-based grid roguelike: fog of war, bump combat,
# potions, a key, a locked door and stairs on each of 5 floors, boss on floor 5.

const COLS: int = 10
const ROWS: int = 12

var floor_num: int = 1
var grid: Array = [] # Array of Array of int: 0 wall, 1 floor
var explored: Array = [] # Array of Array of bool
var hero: Vector2i = Vector2i(1, 1)
var hp: int = 30
var max_hp: int = 30
var gold: int = 0
var xp: int = 0
var hero_lvl: int = 1
var potions: int = 1
var keys: int = 0
var monsters: Array = [] # {p:Vector2i, hp, maxhp, kind, atk, boss}
var items: Array = [] # {p:Vector2i, kind} kind: potion/key/gold
var door: Vector2i = Vector2i(-1, -1)
var door_open: bool = false
var stairs: Vector2i = Vector2i(-1, -1)
var boss_alive: bool = false
var flash_t: float = 0.0
var hero_flash: float = 0.0
var msg: String = ""

func config() -> Dictionary:
	return {
		"title": "Dungeon Crawler Mini",
		"tagline": "Five torch-lit floors. One very grumpy boss.",
		"howto": "Tap a tile next to your hero (or use the arrow buttons) to step. Monsters only move when you do — every step is a turn, so plan like a chess player!\n\nWalk into a monster to bonk it. Grab the golden key to open the locked door, then take the stairs down. Potions heal you.\n\nDescend 5 floors and defeat the boss on the last one. Fog hides what your torch cannot reach.",
		"seed": 17171, "sfx_base": 330.0,
		"music_notes": [220.0, 261.6, 311.1, 261.6, 196.0, 220.0],
		"palette": {"bg_top": Color("#171126"), "bg_bottom": Color("#2a1a3e"), "accent": Color("#ffb300"), "accent2": Color("#69f0ae"), "panel": Color("#241738")},
		"over_demo": "The dungeon kept your hero on floor 3. Grab potions early!",
	}

func _tile() -> float:
	var avail_w: float = W - 2.0 * margin()
	var avail_h: float = bottom_y() - top_y() - 330.0 * S
	return minf(avail_w / float(COLS), avail_h / float(ROWS))

func _board_origin() -> Vector2:
	var t: float = _tile()
	return Vector2(W / 2.0 - t * float(COLS) / 2.0, top_y() + 128.0 * S)

func _cell_center(p: Vector2i) -> Vector2:
	var t: float = _tile()
	return _board_origin() + Vector2((float(p.x) + 0.5) * t, (float(p.y) + 0.5) * t)

func game_start() -> void:
	floor_num = 1
	hp = 30
	max_hp = 30
	gold = 0
	xp = 0
	hero_lvl = 1
	potions = 1
	keys = 0
	msg = "Find the key, open the door, descend!"
	_gen_floor()
	set_hint("Tap a neighbouring tile to move — monsters move too!")

func _in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < COLS and p.y < ROWS

func _is_floor(p: Vector2i) -> bool:
	return _in_bounds(p) and int(grid[p.y][p.x]) == 1

func _reachable(from_p: Vector2i, blocked: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	var queue: Array = [from_p]
	seen[from_p] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if _is_floor(n) and n != blocked and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen

func _gen_floor() -> void:
	grid.clear()
	explored.clear()
	for y in ROWS:
		var row: Array = []
		var erow: Array = []
		for x in COLS:
			row.append(0)
			erow.append(false)
		grid.append(row)
		explored.append(erow)
	monsters.clear()
	items.clear()
	door_open = false
	# carve rooms
	var centers: Array = []
	var tries: int = 0
	while centers.size() < 6 and tries < 80:
		tries += 1
		var rw: int = rng.randi_range(2, 4)
		var rh: int = rng.randi_range(2, 3)
		var rx: int = rng.randi_range(1, COLS - 1 - rw)
		var ry: int = rng.randi_range(1, ROWS - 1 - rh)
		var c := Vector2i(rx + rw / 2, ry + rh / 2)
		var too_close: bool = false
		for oc in centers:
			if Vector2i(oc).distance_to(c) < 3.2:
				too_close = true
		if too_close:
			continue
		for yy in range(ry, ry + rh):
			for xx in range(rx, rx + rw):
				grid[yy][xx] = 1
		centers.append(c)
	# connect rooms with L corridors
	for i in range(1, centers.size()):
		var a: Vector2i = centers[i - 1]
		var b: Vector2i = centers[i]
		var p: Vector2i = a
		while p.x != b.x:
			grid[p.y][p.x] = 1
			p.x += signi(b.x - p.x)
		while p.y != b.y:
			grid[p.y][p.x] = 1
			p.y += signi(b.y - p.y)
		grid[p.y][p.x] = 1
	hero = centers[0]
	# stairs in the farthest room centre
	stairs = centers[centers.size() - 1]
	var best_d: float = -1.0
	for c in centers:
		var d: float = Vector2i(c).distance_to(hero)
		if d > best_d:
			best_d = d
			stairs = c
	# locked door: a floor tile whose blocking cuts stairs off from hero,
	# while a decent chunk of the floor (and the key) stays reachable.
	door = Vector2i(-1, -1)
	var candidates: Array = []
	for y in ROWS:
		for x in COLS:
			var p := Vector2i(x, y)
			if _is_floor(p) and p != hero and p != stairs:
				candidates.append(p)
	candidates.shuffle()
	for p in candidates:
		var reach: Dictionary = _reachable(hero, p)
		if not reach.has(stairs) and reach.size() >= 14:
			door = p
			break
	if door.x < 0:
		door = stairs # fallback: the stairwell itself is locked
	var key_side: Dictionary = _reachable(hero, door)
	var free_cells: Array = []
	var key_cells: Array = []
	for y in ROWS:
		for x in COLS:
			var p := Vector2i(x, y)
			if _is_floor(p) and p != hero and p != stairs and p != door:
				free_cells.append(p)
				if key_side.has(p) and p.distance_to(hero) > 2.5:
					key_cells.append(p)
	free_cells.shuffle()
	key_cells.shuffle()
	var used: Dictionary = {}
	if not key_cells.is_empty():
		items.append({"p": key_cells[0], "kind": "key"})
		used[key_cells[0]] = true
	var n_potions: int = 2
	var n_gold: int = 3 + floor_num
	for p in free_cells:
		if used.has(p):
			continue
		if n_potions > 0:
			items.append({"p": p, "kind": "potion"})
			used[p] = true
			n_potions -= 1
		elif n_gold > 0:
			items.append({"p": p, "kind": "gold"})
			used[p] = true
			n_gold -= 1
		else:
			break
	# monsters scale with floor
	var kinds: Array = ["slime", "bat", "skeleton", "orc"]
	var n_mon: int = 3 + floor_num
	var placed: int = 0
	for p in free_cells:
		if placed >= n_mon:
			break
		if used.has(p) or p.distance_to(hero) < 3.5:
			continue
		var kind: String = str(kinds[mini(floor_num - 1 + rng.randi_range(0, 1), 3)])
		var mhp: int = 6 + floor_num * 3 + rng.randi_range(0, 4)
		monsters.append({"p": p, "hp": mhp, "maxhp": mhp, "kind": kind,
			"atk": 2 + floor_num, "boss": false})
		used[p] = true
		placed += 1
	boss_alive = false
	if floor_num >= 5:
		# boss guards the stairs room
		var bp: Vector2i = stairs
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _is_floor(stairs + d) and stairs + d != door:
				bp = stairs + d
				break
		monsters.append({"p": bp, "hp": 70, "maxhp": 70, "kind": "boss", "atk": 8, "boss": true})
		boss_alive = true
		msg = "The boss guards the way out. Bonk it!"
	_update_fog()

func signi(v: int) -> int:
	return 1 if v > 0 else (-1 if v < 0 else 0)

func _update_fog() -> void:
	for y in ROWS:
		for x in COLS:
			if Vector2(x, y).distance_to(Vector2(hero)) <= 2.6:
				explored[y][x] = true

func _visible(p: Vector2i) -> bool:
	return Vector2(p).distance_to(Vector2(hero)) <= 2.6

func _monster_at(p: Vector2i) -> Dictionary:
	for m in monsters:
		if Vector2i(m["p"]) == p:
			return m
	return {}

func _try_move(d: Vector2i) -> void:
	var target: Vector2i = hero + d
	if not _is_floor(target):
		play_sfx("bounce", 0.7)
		return
	if target == door and not door_open:
		if keys > 0:
			keys -= 1
			door_open = true
			msg = "Key used — door open!"
			play_sfx("match")
			burst(_cell_center(door), col("accent"), 16, 200.0)
			floater(_cell_center(door), "UNLOCKED!", col("accent2"))
			add_score(50)
		else:
			msg = "Locked! You need the golden key."
			set_hint("Locked door — find the golden key first")
			play_sfx("hit", 0.8)
			add_shake(3.0)
			return
	var m: Dictionary = _monster_at(target)
	if not m.is_empty():
		_attack_monster(m)
	else:
		hero = target
		play_sfx("pop", 0.6)
		_pickup()
		if target == stairs and floor_num < 5:
			_descend()
			return
	_update_fog()
	_monsters_turn()
	_update_fog()

func _attack_monster(m: Dictionary) -> void:
	var dmg: int = 3 + hero_lvl * 2 + rng.randi_range(0, 3)
	m["hp"] = int(m["hp"]) - dmg
	var pos: Vector2 = _cell_center(Vector2i(m["p"]))
	floater(pos, "-" + str(dmg), Color("#ffd166"))
	burst(pos, Color("#ffb300"), 10, 220.0)
	play_sfx("hit")
	add_shake(2.5)
	if int(m["hp"]) <= 0:
		var was_boss: bool = bool(m["boss"])
		monsters.erase(m)
		burst(pos, col("accent2"), 24, 320.0)
		play_sfx("explode", 1.2)
		if was_boss:
			boss_alive = false
			add_score(1000 + gold * 5)
			finish_game(true, "Boss bonked! You escaped with " + str(gold) + " gold at hero level " + str(hero_lvl) + ".", "Dungeon Cleared!")
			return
		var gain_gold: int = rng.randi_range(3, 8) + floor_num * 2
		gold += gain_gold
		add_score(40 + floor_num * 10)
		floater(pos, "+" + str(gain_gold) + " gold", col("accent"))
		_gain_xp(6 + floor_num * 3)
	else:
		msg = "Bonked the " + str(m["kind"]) + "! It has " + str(int(m["hp"])) + " HP left."

func _gain_xp(n: int) -> void:
	xp += n
	var need: int = hero_lvl * 24
	if xp >= need:
		xp -= need
		hero_lvl += 1
		max_hp += 6
		hp = mini(max_hp, hp + 14)
		floater(_cell_center(hero), "LEVEL " + str(hero_lvl) + "!", col("accent2"))
		burst(_cell_center(hero), col("accent2"), 26, 300.0)
		play_sfx("win", 1.2)
		msg = "Level up! Stronger bonks, more HP."

func _pickup() -> void:
	for it in items.duplicate():
		if Vector2i(it["p"]) == hero:
			var kind: String = str(it["kind"])
			items.erase(it)
			var pos: Vector2 = _cell_center(hero)
			if kind == "key":
				keys += 1
				msg = "Got the golden key!"
				floater(pos, "KEY!", col("accent"))
				play_sfx("coin", 1.2)
			elif kind == "potion":
				potions += 1
				msg = "Picked up a potion."
				floater(pos, "+POTION", Color("#ff8fab"))
				play_sfx("pop", 1.3)
			else:
				var g: int = rng.randi_range(8, 18) + floor_num * 4
				gold += g
				add_score(g * 2)
				floater(pos, "+" + str(g) + " gold", col("accent"))
				play_sfx("coin")
			burst(pos, col("accent"), 12, 200.0)

func _descend() -> void:
	floor_num += 1
	add_score(150)
	hp = mini(max_hp, hp + 6)
	play_sfx("splash", 0.8)
	msg = "Floor " + str(floor_num) + " — darker and grumpier..."
	_gen_floor()
	floater(Vector2(W / 2.0, top_y() + 180.0 * S), "FLOOR " + str(floor_num), col("accent"))
	set_hint("Floor " + str(floor_num) + " of 5 — find the key again!")

func _monsters_turn() -> void:
	for m in monsters.duplicate():
		if hp <= 0:
			return
		var mp: Vector2i = m["p"]
		var dist: int = absi(mp.x - hero.x) + absi(mp.y - hero.y)
		if dist == 1:
			var dmg: int = maxi(1, int(m["atk"]) + rng.randi_range(-1, 2) - hero_lvl / 2)
			hp -= dmg
			hero_flash = 0.35
			floater(_cell_center(hero), "-" + str(dmg), Color("#ff6b6b"))
			burst(_cell_center(hero), Color("#ff6b6b"), 8, 180.0)
			play_sfx("hit", 0.7)
			add_shake(4.0)
			if hp <= 0:
				hp = 0
				finish_game(false, "Bonked out on floor " + str(floor_num) + " with " + str(gold) + " gold. Potions are your friends!")
				return
		elif dist <= 6:
			# greedy step toward hero (bats sometimes flutter sideways)
			var options: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = mp + d
				if _is_floor(n) and n != hero and _monster_at(n).is_empty():
					if n == door and not door_open:
						continue
					var nd: int = absi(n.x - hero.x) + absi(n.y - hero.y)
					options.append([nd, n])
			options.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
			if not options.is_empty() and int(options[0][0]) < dist:
				m["p"] = options[0][1]
			elif str(m["kind"]) == "bat" and not options.is_empty():
				m["p"] = options[rng.randi_range(0, options.size() - 1)][1]

func game_update(delta: float) -> void:
	flash_t += delta
	hero_flash = maxf(0.0, hero_flash - delta)

func game_press(pos: Vector2) -> void:
	var t: float = _tile()
	var o: Vector2 = _board_origin()
	var cell := Vector2i(int(floor((pos.x - o.x) / t)), int(floor((pos.y - o.y) / t)))
	if _in_bounds(cell):
		var d: Vector2i = cell - hero
		if absi(d.x) + absi(d.y) == 1:
			_try_move(d)
		elif cell == hero:
			_use_potion()

func game_button(id: String) -> bool:
	match id:
		"up": _try_move(Vector2i(0, -1)); return true
		"down": _try_move(Vector2i(0, 1)); return true
		"left": _try_move(Vector2i(-1, 0)); return true
		"right": _try_move(Vector2i(1, 0)); return true
		"potion": _use_potion(); return true
	return false

func _use_potion() -> void:
	if potions <= 0:
		set_hint("No potions left — search the floor!")
		play_sfx("bounce", 0.7)
		return
	if hp >= max_hp:
		set_hint("HP is already full")
		return
	potions -= 1
	var heal: int = mini(max_hp - hp, 14 + hero_lvl * 2)
	hp += heal
	floater(_cell_center(hero), "+" + str(heal) + " HP", Color("#69f0ae"))
	burst(_cell_center(hero), Color("#69f0ae"), 16, 200.0)
	play_sfx("splash", 1.3)
	msg = "Potion glugged. Feeling brave again."
	_monsters_turn()

func setup_demo() -> void:
	score = 640
	floor_num = 3
	hero_lvl = 3
	max_hp = 42
	hp = 31
	gold = 128
	potions = 2
	keys = 1
	xp = 30
	_gen_floor()
	# park the hero near the middle, reveal the explored map, and put
	# monsters + loot in torchlight for a rich screenshot
	var centre := Vector2(float(COLS) / 2.0, float(ROWS) / 2.0)
	var best_p: Vector2i = hero
	var best_d: float = 999.0
	for y in ROWS:
		for x in COLS:
			var cand := Vector2i(x, y)
			if _is_floor(cand) and cand != door and cand != stairs and Vector2(cand).distance_to(centre) < best_d:
				best_d = Vector2(cand).distance_to(centre)
				best_p = cand
	hero = best_p
	for y in ROWS:
		for x in COLS:
			explored[y][x] = true
	var spots: Array = []
	for y in ROWS:
		for x in COLS:
			var p := Vector2i(x, y)
			if _is_floor(p) and p != hero and p.distance_to(hero) >= 1.4 and p.distance_to(hero) <= 2.6 and p != door and p != stairs:
				spots.append(p)
	spots.shuffle()
	for i in mini(monsters.size(), spots.size()):
		monsters[i]["p"] = spots[i]
	var loot_spots: Array = spots.slice(mini(monsters.size(), spots.size()))
	for i in mini(items.size(), loot_spots.size()):
		items[i]["p"] = loot_spots[i]
	msg = "Skeleton ahead! Bonk it or slip past?"

func draw_emblem(c: Vector2, r: float) -> void:
	# stone arch doorway with torch glow and stairs
	rr(Rect2(c + Vector2(-r * 0.78, -r * 0.95), Vector2(r * 1.56, r * 1.9)), Color("#3a2d55"), r * 0.2, Color("#171126"), 4)
	rr(Rect2(c + Vector2(-r * 0.52, -r * 0.68), Vector2(r * 1.04, r * 1.62)), Color("#120c20"), r * 0.42)
	for i in 4:
		var sy: float = c.y + r * (0.18 + float(i) * 0.19)
		rr(Rect2(Vector2(c.x - r * (0.42 - float(i) * 0.05), sy), Vector2(r * (0.84 - float(i) * 0.1), r * 0.13)), Color("#5d4a85"), r * 0.04)
	# hero silhouette with sword
	draw_circle(c + Vector2(0, -r * 0.34), r * 0.24, Color("#ffd9a0"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, r * 0.22), c + Vector2(r * 0.3, r * 0.22), c + Vector2(r * 0.16, -r * 0.16), c + Vector2(-r * 0.16, -r * 0.16)]), Color("#2e7d6b"))
	draw_line(c + Vector2(r * 0.24, -r * 0.05), c + Vector2(r * 0.62, -r * 0.5), Color("#cfd8dc"), r * 0.09)
	draw_line(c + Vector2(r * 0.16, r * 0.03), c + Vector2(r * 0.32, -r * 0.13), Color("#ffb300"), r * 0.08)
	# torches
	for sgn in [-1.0, 1.0]:
		var tp: Vector2 = c + Vector2(sgn * r * 0.66, -r * 0.55)
		draw_line(tp + Vector2(0, r * 0.3), tp, Color("#8a5a2b"), r * 0.09)
		draw_circle(tp + Vector2(0, -r * 0.1), r * 0.16, Color("#ff8a3d"))
		draw_circle(tp + Vector2(0, -r * 0.13), r * 0.09, Color("#ffd60a"))
	# key badge
	draw_arc(c + Vector2(-r * 0.62, r * 0.72), r * 0.15, 0, TAU, 24, col("accent"), r * 0.07)
	draw_line(c + Vector2(-r * 0.5, r * 0.82), c + Vector2(-r * 0.24, r * 0.98), col("accent"), r * 0.07)
	draw_line(c + Vector2(-r * 0.32, r * 0.9), c + Vector2(-r * 0.24, r * 0.8), col("accent"), r * 0.06)

func _draw_monster(m: Dictionary, pos: Vector2, t: float) -> void:
	var kind: String = str(m["kind"])
	var r: float = t * (0.42 if bool(m["boss"]) else 0.34)
	var bob: float = sin(time * 4.0 + pos.x * 0.05) * t * 0.03
	var p: Vector2 = pos + Vector2(0, bob)
	draw_circle(pos + Vector2(0, t * 0.34), r * 0.8, Color(0, 0, 0, 0.3))
	match kind:
		"slime":
			draw_circle(p + Vector2(0, r * 0.15), r, Color("#57cc6a"))
			draw_circle(p + Vector2(-r * 0.3, -r * 0.35), r * 0.35, Color("#8fe388"))
		"bat":
			var flap: float = sin(time * 10.0 + pos.y) * r * 0.35
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p, p + Vector2(sgn * r * 1.5, -r * 0.5 - flap), p + Vector2(sgn * r * 1.15, r * 0.45)]), Color("#5e4b9e"))
			draw_circle(p, r * 0.8, Color("#7a63c7"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p + Vector2(sgn * r * 0.45, -r * 0.6), p + Vector2(sgn * r * 0.75, -r * 1.15), p + Vector2(sgn * r * 0.1, -r * 0.8)]), Color("#5e4b9e"))
		"skeleton":
			draw_circle(p + Vector2(0, -r * 0.35), r * 0.72, Color("#ece5d3"))
			rr(Rect2(p + Vector2(-r * 0.55, r * 0.25), Vector2(r * 1.1, r * 0.75)), Color("#d8cfb8"), r * 0.2)
			for i in 3:
				draw_line(p + Vector2(-r * 0.5, r * (0.42 + float(i) * 0.22)), p + Vector2(r * 0.5, r * (0.42 + float(i) * 0.22)), Color("#8d8271"), r * 0.09)
		"orc":
			draw_circle(p, r, Color("#4e9e4e"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p + Vector2(sgn * r * 0.5, r * 0.55), p + Vector2(sgn * r * 0.72, r * 0.05), p + Vector2(sgn * r * 0.25, r * 0.6)]), Color.WHITE)
			draw_arc(p + Vector2(0, r * 0.25), r * 0.5, 0.25, PI - 0.25, 16, Color("#2c5e2c"), r * 0.12)
		"boss":
			draw_circle(p, r, Color("#a8324a"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p + Vector2(sgn * r * 0.65, -r * 0.6), p + Vector2(sgn * r * 1.25, -r * 1.3), p + Vector2(sgn * r * 0.2, -r * 0.95)]), Color("#ffd166"))
				draw_colored_polygon(PackedVector2Array([p + Vector2(sgn * r * 0.45, r * 0.6), p + Vector2(sgn * r * 0.68, r * 0.05), p + Vector2(sgn * r * 0.18, r * 0.65)]), Color.WHITE)
			draw_arc(p + Vector2(0, -r * 0.55), r * 0.55, PI + 0.3, TAU - 0.3, 16, Color("#ffd166"), r * 0.14)
	# eyes
	var eye_c: Color = Color("#ff5252") if kind in ["skeleton", "boss"] else Color("#1c1c28")
	for sgn in [-1.0, 1.0]:
		draw_circle(p + Vector2(sgn * r * 0.34, -r * 0.12), r * 0.15, Color.WHITE)
		draw_circle(p + Vector2(sgn * r * 0.34, -r * 0.12), r * 0.08, eye_c)
	# hp bar
	var frac: float = clampf(float(int(m["hp"])) / float(int(m["maxhp"])), 0.0, 1.0)
	rr(Rect2(pos + Vector2(-t * 0.36, -t * 0.52), Vector2(t * 0.72, t * 0.11)), Color(0, 0, 0, 0.6), t * 0.05)
	rr(Rect2(pos + Vector2(-t * 0.36, -t * 0.52), Vector2(t * 0.72 * frac, t * 0.11)), Color("#ef5350"), t * 0.05)

func _draw_hero(pos: Vector2, t: float) -> void:
	var bob: float = sin(time * 5.0) * t * 0.025
	var p: Vector2 = pos + Vector2(0, bob)
	var r: float = t * 0.34
	draw_circle(pos + Vector2(0, t * 0.36), r * 0.85, Color(0, 0, 0, 0.3))
	# cloak
	draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.95, r * 1.05), p + Vector2(r * 0.95, r * 1.05), p + Vector2(r * 0.55, -r * 0.35), p + Vector2(-r * 0.55, -r * 0.35)]), Color("#2e7d6b"))
	# head + hood
	draw_circle(p + Vector2(0, -r * 0.55), r * 0.68, Color("#256657"))
	draw_circle(p + Vector2(0, -r * 0.48), r * 0.52, Color("#ffd9a0") if hero_flash <= 0.0 else Color("#ff8a80"))
	for sgn in [-1.0, 1.0]:
		draw_circle(p + Vector2(sgn * r * 0.2, -r * 0.52), r * 0.09, Color("#263238"))
	draw_arc(p + Vector2(0, -r * 0.34), r * 0.22, 0.3, PI - 0.3, 12, Color("#8a5a2b"), r * 0.08)
	# sword + shield
	draw_line(p + Vector2(r * 0.7, r * 0.25), p + Vector2(r * 1.35, -r * 0.55), Color("#cfd8dc"), r * 0.16)
	draw_line(p + Vector2(r * 0.55, r * 0.42), p + Vector2(r * 0.85, r * 0.08), col("accent"), r * 0.13)
	draw_circle(p + Vector2(-r * 0.85, r * 0.3), r * 0.48, Color("#8a5a2b"))
	draw_circle(p + Vector2(-r * 0.85, r * 0.3), r * 0.34, col("accent"))
	# torch glow ring
	draw_arc(pos, t * 0.48 + sin(time * 6.0) * 2.0 * S, 0, TAU, 40, Color(1, 0.72, 0.25, 0.55), 3.0 * S)

func game_draw() -> void:
	var t: float = _tile()
	var o: Vector2 = _board_origin()
	# board backdrop
	rr(Rect2(o - Vector2(10, 10) * S, Vector2(t * COLS + 20.0 * S, t * ROWS + 20.0 * S)), Color("#120c20"), 18.0 * S, Color("#5d4a85"), 3)
	for y in ROWS:
		for x in COLS:
			var p := Vector2i(x, y)
			var rect := Rect2(o + Vector2(float(x) * t, float(y) * t), Vector2(t, t))
			if not bool(explored[y][x]):
				draw_rect(rect, Color("#0b0716"))
				continue
			var vis: bool = _visible(p)
			if _is_floor(p):
				var base: Color = Color("#4a3a68") if (x + y) % 2 == 0 else Color("#43335e")
				if not vis:
					base = base.darkened(0.45)
				draw_rect(rect, base)
				draw_rect(rect, Color(1, 1, 1, 0.05), false, 1.5)
			else:
				var wall_c: Color = Color("#6b558f") if vis else Color("#3d2f57")
				draw_rect(rect, wall_c)
				draw_line(rect.position + Vector2(2, t * 0.5), rect.position + Vector2(t - 2, t * 0.5), Color(0, 0, 0, 0.28), 2.5 * S)
				draw_line(rect.position + Vector2(t * 0.5, 2), rect.position + Vector2(t * 0.5, t * 0.5), Color(0, 0, 0, 0.28), 2.5 * S)
				draw_line(rect.position + Vector2(t * 0.25, t * 0.5), rect.position + Vector2(t * 0.25, t - 2), Color(0, 0, 0, 0.28), 2.5 * S)
	# stairs
	if bool(explored[stairs.y][stairs.x]):
		var sp: Vector2 = _cell_center(stairs)
		for i in 3:
			rr(Rect2(sp + Vector2(-t * (0.36 - float(i) * 0.07), -t * 0.3 + float(i) * t * 0.22), Vector2(t * (0.72 - float(i) * 0.14), t * 0.17)), Color("#9be7c4") if floor_num < 5 else Color("#5d4a85"), t * 0.05)
		if floor_num < 5:
			text_center("▼", sp + Vector2(0, -t * 0.52), t * 0.4, col("accent2"), t)
	# door
	if door.x >= 0 and not door_open and bool(explored[door.y][door.x]):
		var dp: Vector2 = _cell_center(door)
		rr(Rect2(dp + Vector2(-t * 0.38, -t * 0.46), Vector2(t * 0.76, t * 0.92)), Color("#8a5a2b"), t * 0.14, Color("#5d3a17"), 3)
		for i in 3:
			draw_line(dp + Vector2(-t * 0.38, -t * 0.15 + float(i) * t * 0.3), dp + Vector2(t * 0.38, -t * 0.15 + float(i) * t * 0.3), Color("#5d3a17"), 3.0 * S)
		draw_circle(dp, t * 0.13, col("accent"))
		draw_circle(dp, t * 0.06, Color("#5d3a17"))
	# items
	for it in items:
		var ip: Vector2i = it["p"]
		if not _visible(ip):
			continue
		var pos: Vector2 = _cell_center(ip)
		var kind: String = str(it["kind"])
		var bob: float = sin(time * 4.0 + pos.x * 0.07) * t * 0.05
		pos.y += bob
		if kind == "key":
			draw_arc(pos + Vector2(-t * 0.14, -t * 0.1), t * 0.15, 0, TAU, 20, col("accent"), t * 0.08)
			draw_line(pos + Vector2(-t * 0.04, 0), pos + Vector2(t * 0.3, t * 0.3), col("accent"), t * 0.08)
			draw_line(pos + Vector2(t * 0.18, t * 0.18), pos + Vector2(t * 0.3, t * 0.06), col("accent"), t * 0.07)
		elif kind == "potion":
			draw_circle(pos + Vector2(0, t * 0.12), t * 0.24, Color("#ff5d8f"))
			draw_circle(pos + Vector2(-t * 0.08, t * 0.02), t * 0.09, Color(1, 1, 1, 0.75))
			rr(Rect2(pos + Vector2(-t * 0.09, -t * 0.34), Vector2(t * 0.18, t * 0.24)), Color("#cfd8dc"), t * 0.05)
			rr(Rect2(pos + Vector2(-t * 0.11, -t * 0.44), Vector2(t * 0.22, t * 0.13)), Color("#8a5a2b"), t * 0.04)
		else:
			for i in 3:
				draw_circle(pos + Vector2((float(i) - 1.0) * t * 0.18, t * 0.1 - float(i % 2) * t * 0.14), t * 0.15, col("accent"))
				draw_arc(pos + Vector2((float(i) - 1.0) * t * 0.18, t * 0.1 - float(i % 2) * t * 0.14), t * 0.15, 0, TAU, 20, Color("#b8860b"), 2.5 * S)
	for m in monsters:
		if _visible(Vector2i(m["p"])):
			_draw_monster(m, _cell_center(Vector2i(m["p"])), t)
	_draw_hero(_cell_center(hero), t)
	# HUD
	hud("SCORE  " + str(score), "FLOOR  " + str(floor_num) + "/5")
	chip(Rect2(margin(), top_y() + 66.0 * S, 372.0 * S, 50.0 * S),
		"HP " + str(hp) + "/" + str(max_hp) + "  Lv " + str(hero_lvl) + "  Gold " + str(gold) + "  Key " + str(keys), 23.0)
	var frac: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	rr(Rect2(margin() + 14.0 * S, top_y() + 108.0 * S, 344.0 * S, 12.0 * S), Color(0, 0, 0, 0.5), 6.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 108.0 * S, 344.0 * S * frac, 12.0 * S), Color("#69f0ae") if frac > 0.3 else Color("#ef5350"), 6.0 * S)
	# message line above controls
	var board_bottom: float = o.y + t * ROWS + 16.0 * S
	text_center(msg, Vector2(W / 2.0, board_bottom + 22.0 * S), 26.0 * S, Color(1, 1, 1, 0.92), W - 2.0 * margin())
	# d-pad + potion
	var cy: float = bottom_y() - 96.0 * S
	var cx: float = W / 2.0 - 90.0 * S
	var bs: float = 78.0 * S
	add_button("up", Rect2(cx - bs / 2.0, cy - bs - 8.0 * S, bs, bs), "▲", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
	add_button("down", Rect2(cx - bs / 2.0, cy + 8.0 * S, bs, bs), "▼", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
	add_button("left", Rect2(cx - bs - 8.0 * S - bs / 2.0, cy - bs / 2.0, bs, bs), "◀", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
	add_button("right", Rect2(cx + 8.0 * S + bs / 2.0 - bs / 2.0 + bs / 2.0, cy - bs / 2.0, bs, bs), "▶", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
	add_button("potion", Rect2(W - margin() - 196.0 * S, cy - 44.0 * S, 196.0 * S, 88.0 * S),
		"POTION x" + str(potions), Color("#c2185b"), Color.WHITE, 27.0)
