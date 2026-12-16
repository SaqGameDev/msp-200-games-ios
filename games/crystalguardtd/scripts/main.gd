extends "res://scripts/framework.gd"
# Crystal Guard TD — place towers along a winding path, survive 8 waves.

var gold: int = 160
var lives: int = 12
var wave: int = 0
var wave_active: bool = false
var spawn_left: int = 0
var spawn_timer: float = 0.0
var towers: Array = [] # {cell:Vector2i, kind, cool, angle}
var enemies: Array = [] # {dist, hp, maxhp, speed, kind, slow}
var shots: Array = [] # {p, target(dict), kind, speed}
var selected: String = "arrow"
var path_pts: Array = []
var path_cells: Dictionary = {}
var cols: int = 13
var rows: int = 6

const TOWERS := {
	"arrow": {"cost": 50, "range": 185.0, "dmg": 16.0, "rate": 0.45, "color": Color("#ffb703"), "label": "ARROW 50"},
	"frost": {"cost": 70, "range": 165.0, "dmg": 7.0, "rate": 0.7, "color": Color("#48cae4"), "label": "FROST 70"},
	"cannon": {"cost": 110, "range": 205.0, "dmg": 46.0, "rate": 1.5, "color": Color("#ef476f"), "label": "CANNON 110"},
}

func config() -> Dictionary:
	return {
		"title": "Crystal Guard TD",
		"tagline": "Build towers. Stop the horde. Save the crystal!",
		"howto": "Tap a tower card, then tap a grass tile to build.\n\nArrow = fast shots. Frost = slows enemies. Cannon = splash damage. Press START WAVE when ready. Survive 8 waves — don't let enemies reach the crystal!",
		"seed": 404, "sfx_base": 380.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 293.7, 246.9],
		"palette": {"bg_top": Color("#123524"), "bg_bottom": Color("#1e5c3a"), "accent": Color("#ffb703"), "accent2": Color("#7bf1d3"), "panel": Color("#173d2a")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_crystal(c, r * 0.95)
	rr(Rect2(c + Vector2(-r * 1.05, r * 0.55), Vector2(r * 0.5, r * 0.5)), Color("#8d6e63"), r * 0.08)
	rr(Rect2(c + Vector2(r * 0.55, r * 0.55), Vector2(r * 0.5, r * 0.5)), Color("#8d6e63"), r * 0.08)

func _draw_crystal(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.15, Color(0.48, 0.95, 0.83, 0.22))
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.55, -r * 0.2), c + Vector2(r * 0.34, r * 0.85), c + Vector2(-r * 0.34, r * 0.85), c + Vector2(-r * 0.55, -r * 0.2)])
	draw_colored_polygon(pts, Color("#43e8c8"))
	var inner := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.28, r * 0.1), c + Vector2(0, r * 0.85), c + Vector2(-r * 0.28, r * 0.1)])
	draw_colored_polygon(inner, Color("#b8fff1"))
	draw_circle(c + Vector2(-r * 0.14, -r * 0.42), r * 0.12, Color.WHITE)

func board_rect() -> Rect2:
	return Rect2(margin() * 0.7, top_y() + 70.0 * S, W - margin() * 1.4, H - top_y() - 70.0 * S - 118.0 * S)

func cell_size() -> float:
	var br := board_rect()
	return minf(br.size.x / cols, br.size.y / rows)

func cell_center(cell: Vector2i) -> Vector2:
	var br := board_rect()
	var cs := cell_size()
	var origin := br.position + (br.size - Vector2(cs * cols, cs * rows)) / 2.0
	return origin + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func _build_path() -> void:
	# winding path in cell coords
	var cells: Array = []
	var route := [Vector2i(0, 1), Vector2i(3, 1), Vector2i(3, 4), Vector2i(6, 4), Vector2i(6, 1), Vector2i(9, 1), Vector2i(9, 4), Vector2i(12, 4)]
	for i in route.size() - 1:
		var a: Vector2i = route[i]
		var b: Vector2i = route[i + 1]
		var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var cur := a
		while cur != b:
			if not cells.has(cur):
				cells.append(cur)
			cur += step
	cells.append(route[route.size() - 1])
	path_cells.clear()
	for c in cells:
		path_cells[c] = true
	path_pts.clear()
	path_pts.append(cell_center(Vector2i(-1, 1)))
	for c in route:
		path_pts.append(cell_center(c))
	path_pts.append(cell_center(Vector2i(13, 4)))

func signi(v: int) -> int:
	return 1 if v > 0 else (-1 if v < 0 else 0)

func game_start() -> void:
	gold = 170
	lives = 12
	wave = 0
	wave_active = false
	towers.clear()
	enemies.clear()
	shots.clear()
	selected = "arrow"
	_build_path()
	set_hint("Tap a tile to build  •  Then START WAVE")

func _path_length() -> float:
	var total := 0.0
	for i in path_pts.size() - 1:
		total += Vector2(path_pts[i]).distance_to(Vector2(path_pts[i + 1]))
	return total

func _pos_at(dist: float) -> Vector2:
	var d := dist
	for i in path_pts.size() - 1:
		var a: Vector2 = path_pts[i]
		var b: Vector2 = path_pts[i + 1]
		var seg := a.distance_to(b)
		if d <= seg:
			return a.lerp(b, d / maxf(1.0, seg))
		d -= seg
	return path_pts[path_pts.size() - 1]

func game_button(id: String) -> bool:
	if id.begins_with("tower_"):
		selected = id.trim_prefix("tower_")
		play_sfx("click")
		return true
	if id == "start_wave" and not wave_active:
		wave += 1
		wave_active = true
		spawn_left = 6 + wave * 3 + (level - 1) * 4
		spawn_timer = 0.2
		play_sfx("pop")
		set_hint("Wave " + str(wave) + " incoming!")
		return true
	return false

func game_press(pos: Vector2) -> void:
	var cs := cell_size()
	var best_cell := Vector2i(-1, -1)
	var best_d := 1e9
	for x in cols:
		for y in rows:
			var d := pos.distance_to(cell_center(Vector2i(x, y)))
			if d < best_d:
				best_d = d
				best_cell = Vector2i(x, y)
	if best_d > cs * 0.62 or path_cells.has(best_cell):
		return
	for t in towers:
		if t["cell"] == best_cell:
			# upgrade existing tower
			var cost := 40
			if gold >= cost and int(t.get("lvl", 1)) < 3:
				gold -= cost
				t["lvl"] = int(t.get("lvl", 1)) + 1
				play_sfx("coin")
				floater(cell_center(best_cell), "UPGRADED!", col("accent2"))
			return
	var cost: int = TOWERS[selected]["cost"]
	if gold < cost:
		play_sfx("hit", 0.8)
		floater(pos, "Need " + str(cost) + " gold", Color("#ffb3a7"))
		return
	gold -= cost
	towers.append({"cell": best_cell, "kind": selected, "cool": 0.0, "angle": -PI / 2.0, "lvl": 1})
	play_sfx("pop")
	burst(cell_center(best_cell), Color(TOWERS[selected]["color"]), 10, 150.0)

func _spawn_enemy() -> void:
	var kind := "runner"
	var roll := rng.randf()
	if wave >= 3 and roll < 0.22:
		kind = "tank"
	elif wave >= 2 and roll < 0.45:
		kind = "fast"
	var hp := (34.0 + wave * 17.0) * (1.0 + (level - 1) * 0.55)
	var speed := (52.0 + wave * 3.5) * S
	if kind == "tank":
		hp *= 3.4
		speed *= 0.55
	elif kind == "fast":
		hp *= 0.62
		speed *= 1.65
	enemies.append({"dist": 0.0, "hp": hp, "maxhp": hp, "speed": speed, "kind": kind, "slow": 0.0, "wob": rng.randf_range(0.0, TAU)})

func game_update(delta: float) -> void:
	if wave_active and spawn_left > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			_spawn_enemy()
			spawn_left -= 1
			spawn_timer = maxf(0.42, 1.05 - wave * 0.06)
	var total_len := _path_length()
	for e in enemies:
		var slow_factor := 0.45 if float(e["slow"]) > 0.0 else 1.0
		e["slow"] = maxf(0.0, float(e["slow"]) - delta)
		e["dist"] = float(e["dist"]) + float(e["speed"]) * slow_factor * delta
		if float(e["dist"]) >= total_len and float(e["hp"]) > 0.0:
			e["hp"] = 0.0
			e["leaked"] = true
			lives -= 2 if e["kind"] == "tank" else 1
			add_shake(8.0)
			play_sfx("explode", 0.9)
			burst(_pos_at(total_len), Color("#ef476f"), 16, 240.0)
			if lives <= 0:
				finish_game(false, "The crystal shattered on wave " + str(wave) + ". Rebuild and try again!")
				return
	# towers fire at furthest enemy in range
	for t in towers:
		t["cool"] = float(t["cool"]) - delta
		var center := cell_center(t["cell"])
		var spec: Dictionary = TOWERS[t["kind"]]
		var target: Dictionary = {}
		var best_dist := -1.0
		for e in enemies:
			if float(e["hp"]) <= 0.0:
				continue
			if center.distance_to(_pos_at(float(e["dist"]))) <= float(spec["range"]) * S and float(e["dist"]) > best_dist:
				best_dist = float(e["dist"])
				target = e
		if not target.is_empty():
			t["angle"] = ( _pos_at(float(target["dist"])) - center).angle()
			if float(t["cool"]) <= 0.0:
				t["cool"] = float(spec["rate"])
				shots.append({"p": center + Vector2(0, -18.0 * S), "target": target, "kind": t["kind"], "lvl": int(t.get("lvl", 1))})
				play_sfx("shoot", 1.3 if t["kind"] == "arrow" else 0.8)
	for sh in shots:
		var target: Dictionary = sh["target"]
		if target.is_empty() or float(target.get("hp", 0.0)) <= 0.0:
			sh["dead"] = true
			continue
		var tp := _pos_at(float(target["dist"]))
		var p: Vector2 = sh["p"]
		var dir := (tp - p)
		var step := 620.0 * S * delta
		if dir.length() <= step + 8.0 * S:
			sh["dead"] = true
			_hit_enemy(target, sh)
		else:
			sh["p"] = p + dir.normalized() * step
	shots = shots.filter(func(sh): return not sh.get("dead", false))
	enemies = enemies.filter(func(e): return float(e["hp"]) > 0.0)
	if wave_active and spawn_left <= 0 and enemies.is_empty():
		wave_active = false
		var bonus := 30 + wave * 6
		gold += bonus
		add_score(50 + wave * 25)
		play_sfx("win", 1.3)
		floater(Vector2(W / 2.0, H * 0.3), "WAVE CLEAR! +" + str(bonus) + " gold", col("accent2"))
		if wave >= 8:
			add_score(lives * 40)
			finish_game(true, "All 8 waves repelled and the crystal still shines!", "Crystal Saved!")

func _hit_enemy(e: Dictionary, sh: Dictionary) -> void:
	var spec: Dictionary = TOWERS[sh["kind"]]
	var dmg := float(spec["dmg"]) * (1.0 + 0.55 * (int(sh["lvl"]) - 1))
	var victims := [e]
	if sh["kind"] == "cannon":
		var center := _pos_at(float(e["dist"]))
		for other in enemies:
			if other != e and float(other["hp"]) > 0.0 and center.distance_to(_pos_at(float(other["dist"]))) < 78.0 * S:
				victims.append(other)
		burst(center, Color("#ef476f"), 18, 260.0)
		play_sfx("explode", 1.25)
	for v in victims:
		v["hp"] = float(v["hp"]) - dmg
		if sh["kind"] == "frost":
			v["slow"] = 1.6
		if float(v["hp"]) <= 0.0 and not v.get("counted", false):
			v["counted"] = true
			var reward := 16 if v["kind"] == "tank" else (8 if v["kind"] == "fast" else 10)
			gold += reward
			add_score(reward)
			burst(_pos_at(float(v["dist"])), Color("#a7c957"), 12, 200.0)
			play_sfx("pop", 0.85)

func setup_demo() -> void:
	gold = 95
	lives = 10
	wave = 4
	wave_active = true
	score = 640
	var placed := [[Vector2i(2, 2), "arrow"], [Vector2i(4, 3), "frost"], [Vector2i(5, 2), "cannon"], [Vector2i(8, 3), "arrow"], [Vector2i(10, 3), "cannon"], [Vector2i(7, 0), "frost"]]
	for p in placed:
		towers.append({"cell": p[0], "kind": p[1], "cool": 0.2, "angle": -0.7, "lvl": 2})
	var total := _path_length()
	for i in 7:
		var kind: String = ["runner", "fast", "runner", "tank", "runner", "fast", "runner"][i]
		enemies.append({"dist": total * (0.14 + 0.09 * i), "hp": 60.0, "maxhp": 90.0, "speed": 60.0 * S, "kind": kind, "slow": 0.0, "wob": float(i)})
	shots.append({"p": cell_center(Vector2i(5, 2)) + Vector2(50, -40) * S, "target": enemies[2], "kind": "cannon", "lvl": 2})

func game_draw() -> void:
	_build_path()
	var cs := cell_size()
	# grass board
	for x in cols:
		for y in rows:
			var c := cell_center(Vector2i(x, y))
			var rect := Rect2(c - Vector2(cs, cs) / 2.0, Vector2(cs, cs))
			var base := Color("#2d6a4f") if (x + y) % 2 == 0 else Color("#2a6249")
			if path_cells.has(Vector2i(x, y)):
				base = Color("#c9a876")
			draw_rect(rect.grow(-1.5), base)
			if path_cells.has(Vector2i(x, y)):
				draw_circle(c + Vector2(sin(float(x * 7 + y * 13)) * cs * 0.22, cos(float(x * 5 + y)) * cs * 0.22), cs * 0.07, Color(0, 0, 0, 0.14))
	# trees decor on some empty cells
	for cell in [Vector2i(0, 4), Vector2i(2, 0), Vector2i(11, 0), Vector2i(12, 2), Vector2i(0, 0)]:
		var c := cell_center(cell)
		draw_circle(c + Vector2(0, -cs * 0.12), cs * 0.3, Color("#1b4332"))
		draw_circle(c + Vector2(-cs * 0.16, cs * 0.05), cs * 0.22, Color("#245c40"))
	# crystal at path end
	_draw_crystal(cell_center(Vector2i(12, 4)) + Vector2(cs * 0.1, -cs * 0.18), cs * 0.42)
	# towers
	for t in towers:
		var c := cell_center(t["cell"])
		var spec: Dictionary = TOWERS[t["kind"]]
		rr(Rect2(c + Vector2(-cs * 0.36, -cs * 0.05), Vector2(cs * 0.72, cs * 0.48)), Color("#8d6e63"), cs * 0.1, Color(0, 0, 0, 0.3), 2)
		rr(Rect2(c + Vector2(-cs * 0.42, -cs * 0.22), Vector2(cs * 0.84, cs * 0.22)), Color("#a1887f"), cs * 0.08)
		var top := c + Vector2(0, -cs * 0.34)
		draw_circle(top, cs * 0.27, Color(spec["color"]))
		draw_circle(top, cs * 0.27, Color(1, 1, 1, 0.0))
		var dir := Vector2(cos(float(t["angle"])), sin(float(t["angle"])))
		draw_line(top, top + dir * cs * 0.5, Color("#33302e"), cs * 0.11)
		draw_circle(top + Vector2(-cs * 0.09, -cs * 0.1), cs * 0.08, Color(1, 1, 1, 0.65))
		for i in int(t.get("lvl", 1)):
			draw_circle(c + Vector2(-cs * 0.2 + i * cs * 0.2, cs * 0.34), cs * 0.055, Color("#ffd60a"))
	# enemies: little slime invaders
	for e in enemies:
		var p := _pos_at(float(e["dist"])) + Vector2(0, sin(time * 7.0 + float(e["wob"])) * 3.0 * S)
		var r := cs * (0.36 if e["kind"] == "tank" else 0.27)
		var body := Color("#7f4f24") if e["kind"] == "tank" else (Color("#e07a1f") if e["kind"] == "fast" else Color("#6a994e"))
		if float(e["slow"]) > 0.0:
			body = body.lerp(Color("#90e0ef"), 0.55)
		draw_circle(p + Vector2(0, r * 0.55), r * 0.85, Color(0, 0, 0, 0.25))
		draw_circle(p, r, body)
		draw_circle(p + Vector2(-r * 0.32, -r * 0.1), r * 0.16, Color.WHITE)
		draw_circle(p + Vector2(r * 0.32, -r * 0.1), r * 0.16, Color.WHITE)
		draw_circle(p + Vector2(-r * 0.32, -r * 0.1), r * 0.08, Color("#1a1a1a"))
		draw_circle(p + Vector2(r * 0.32, -r * 0.1), r * 0.08, Color("#1a1a1a"))
		# hp bar
		var frac := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
		rr(Rect2(p + Vector2(-r, -r * 1.45), Vector2(r * 2.0, 7.0 * S)), Color(0, 0, 0, 0.45), 3.0 * S)
		rr(Rect2(p + Vector2(-r, -r * 1.45), Vector2(r * 2.0 * frac, 7.0 * S)), Color("#7bf1d3"), 3.0 * S)
	for sh in shots:
		var c: Color = TOWERS[sh["kind"]]["color"]
		draw_circle(Vector2(sh["p"]), 11.0 * S, Color(c, 0.35))
		draw_circle(Vector2(sh["p"]), 6.5 * S, c)
	hud("GOLD  " + str(gold), "WAVE  " + str(maxi(wave, 1)) + " / 8")
	chip(Rect2(W - margin() - 210.0 * S, top_y(), 132.0 * S, 54.0 * S), "♥ " + str(lives), 27.0)
	# build bar
	var bar_y := bottom_y() - 96.0 * S
	var kinds := ["arrow", "frost", "cannon"]
	var bw := 218.0 * S
	for i in kinds.size():
		var kind: String = kinds[i]
		var rect := Rect2(margin() + i * (bw + 16.0 * S), bar_y, bw, 82.0 * S)
		var afford := gold >= int(TOWERS[kind]["cost"])
		var c: Color = TOWERS[kind]["color"] if afford else Color(0.45, 0.45, 0.45)
		if selected == kind:
			rr(rect.grow(5.0 * S), Color(1, 1, 1, 0.75), 22.0 * S)
		add_button("tower_" + kind, rect, str(TOWERS[kind]["label"]), c, Color.WHITE, 29.0)
	var sw_rect := Rect2(W - margin() - 300.0 * S, bar_y, 300.0 * S, 82.0 * S)
	if wave_active:
		chip(sw_rect, "WAVE " + str(wave) + " FIGHTING…", 27.0)
	else:
		add_button("start_wave", sw_rect, "START WAVE " + str(wave + 1) + " ▶", Color("#e63946"), Color.WHITE, 31.0)
