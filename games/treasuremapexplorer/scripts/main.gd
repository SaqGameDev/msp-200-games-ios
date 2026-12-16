extends "res://scripts/framework.gd"
# Treasure Map Explorer — compass clues + metal detector digging on 5 islands.

var island: int = 1
var cols: int = 6
var rows: int = 5
var treasure := Vector2i.ZERO
var crabs: Array = [] # Vector2i
var gems: Array = [] # Vector2i
var dug: Dictionary = {} # "x,y" -> kind string
var shovels: int = 12
var detector: String = "Detector ready"
var detector_heat: float = 0.0 # 0 cold .. 1 burning
var last_dig := Vector2i(-1, -1)
var clue_lines: Array = []
var landmarks: Array = [] # {cell, name, kind}
var message: String = ""
var anim_t: float = 0.0
var found: bool = false

const ISLANDS: Array = [
	[6, 5, 13, 3], [7, 5, 14, 4], [7, 6, 15, 5], [8, 6, 16, 6], [9, 6, 17, 7],
] # cols, rows, shovels, crabs
const ISLAND_NAMES: Array = ["Palm Cove", "Gull Rock Isle", "Shipwreck Bay", "Crab King Atoll", "Skull Lagoon"]

func config() -> Dictionary:
	return {
		"title": "Treasure Map Explorer",
		"tagline": "Follow the compass clues. Dig where it beeps!",
		"howto": "Each island hides one treasure chest. The map clues tell you the direction and steps from landmarks like the palm tree and the wreck.\n\nTap a sand square to dig — shovels are limited! Your metal detector reports HOT or COLD after every dig, and buried gems give bonus points.\n\nBeware crab holes: they snap and cost an extra shovel. Find the chest on all 5 islands to win; run out of shovels and the tide wins.",
		"seed": 17777, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 784.0, 659.3, 587.3, 523.3, 440.0, 523.3],
		"palette": {"bg_top": Color("#0b6e8c"), "bg_bottom": Color("#083b5c"), "accent": Color("#ffd60a"), "accent2": Color("#ff8a5c"), "panel": Color("#0a4a63")},
		"over_demo": "Out of shovels on Crab King Atoll! Trust the detector beeps.",
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# parchment map with dashed route, X mark, palm and chest
	rr(Rect2(c + Vector2(-r * 1.05, -r * 0.85), Vector2(r * 2.1, r * 1.7)), Color("#f2dfae"), r * 0.1, Color("#c9a86a"), 3)
	var route: Array = [Vector2(-0.8, 0.55), Vector2(-0.45, 0.1), Vector2(-0.05, 0.35), Vector2(0.3, -0.15), Vector2(0.62, -0.42)]
	for i in route.size() - 1:
		var a: Vector2 = c + Vector2(route[i]) * r
		var b: Vector2 = c + Vector2(route[i + 1]) * r
		for t in 4:
			var p: Vector2 = a.lerp(b, float(t) / 4.0)
			draw_circle(p, r * 0.035, Color("#8a5a2b"))
	var x: Vector2 = c + Vector2(0.62, -0.42) * r
	draw_line(x + Vector2(-r * 0.16, -r * 0.16), x + Vector2(r * 0.16, r * 0.16), Color("#e63946"), r * 0.09)
	draw_line(x + Vector2(-r * 0.16, r * 0.16), x + Vector2(r * 0.16, -r * 0.16), Color("#e63946"), r * 0.09)
	# palm
	var palm: Vector2 = c + Vector2(-0.78, -0.35) * r
	draw_arc(palm + Vector2(r * 0.1, r * 0.45), r * 0.5, PI * 0.95, PI * 1.55, 14, Color("#8a5a2b"), r * 0.09)
	for i in 5:
		var a2: float = PI * (0.95 + float(i) * 0.28)
		draw_line(palm, palm + Vector2(cos(a2), sin(a2)) * r * 0.42, Color("#2e9e4f"), r * 0.08)
	# chest bottom right
	var ch: Vector2 = c + Vector2(0.55, 0.48) * r
	rr(Rect2(ch + Vector2(-r * 0.34, -r * 0.02), Vector2(r * 0.68, r * 0.36)), Color("#8a5a2b"), r * 0.06)
	draw_arc(ch + Vector2(0, -r * 0.02), r * 0.34, PI, TAU, 20, Color("#a9743f"), r * 0.17)
	rr(Rect2(ch + Vector2(-r * 0.07, -r * 0.2), Vector2(r * 0.14, r * 0.3)), Color("#ffd60a"), r * 0.03)
	# compass rose top-left of map
	var cp: Vector2 = c + Vector2(-0.15, -0.55) * r
	draw_circle(cp, r * 0.17, Color(1, 1, 1, 0.55))
	draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -r * 0.16), cp + Vector2(r * 0.05, 0), cp + Vector2(-r * 0.05, 0)]), Color("#e63946"))
	draw_colored_polygon(PackedVector2Array([cp + Vector2(0, r * 0.16), cp + Vector2(r * 0.05, 0), cp + Vector2(-r * 0.05, 0)]), Color("#8a5a2b"))

func game_start() -> void:
	island = 1
	_setup_island()
	set_hint("Read the clues, then tap sand to dig!")

func _key(cell: Vector2i) -> String:
	return str(cell.x) + "," + str(cell.y)

func _setup_island() -> void:
	var spec: Array = ISLANDS[clampi(island - 1, 0, 4)]
	cols = int(spec[0])
	rows = int(spec[1])
	shovels = int(spec[2]) - (level - 1)
	crabs.clear()
	gems.clear()
	dug.clear()
	found = false
	last_dig = Vector2i(-1, -1)
	detector = "Detector ready"
	detector_heat = 0.0
	treasure = Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1))
	var taken: Dictionary = {_key(treasure): true}
	landmarks = [
		{"cell": Vector2i(0, 0), "name": "Palm Tree", "kind": "palm"},
		{"cell": Vector2i(cols - 1, 0), "name": "Old Wreck", "kind": "wreck"},
		{"cell": Vector2i(0, rows - 1), "name": "Tall Rock", "kind": "rock"},
		{"cell": Vector2i(cols - 1, rows - 1), "name": "Anchor", "kind": "anchor"},
	]
	for lm in landmarks:
		taken[_key(Vector2i(lm["cell"]))] = true
	if taken.has(_key(treasure)):
		treasure = Vector2i(clampi(treasure.x, 1, cols - 2), clampi(treasure.y, 1, rows - 2))
		taken[_key(treasure)] = true
	for i in int(spec[3]):
		var cell := Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1))
		if not taken.has(_key(cell)):
			taken[_key(cell)] = true
			crabs.append(cell)
	for i in 3:
		var cell2 := Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1))
		if not taken.has(_key(cell2)):
			taken[_key(cell2)] = true
			gems.append(cell2)
	clue_lines.clear()
	for lm in landmarks:
		clue_lines.append(_clue_for(lm))
	message = ISLAND_NAMES[island - 1] + " — find the chest!"

func _clue_for(lm: Dictionary) -> String:
	var cell: Vector2i = lm["cell"]
	var dx: int = treasure.x - cell.x
	var dy: int = treasure.y - cell.y
	var ew: String = "east" if dx > 0 else "west"
	var ns: String = "south" if dy > 0 else "north"
	var parts: Array = []
	if dx != 0:
		parts.append(str(absi(dx)) + " " + ew)
	if dy != 0:
		parts.append(str(absi(dy)) + " " + ns)
	if parts.is_empty():
		parts.append("right here")
	return str(lm["name"]) + ": " + " + ".join(parts)

func _grid_rect() -> Rect2:
	var top: float = top_y() + 124.0 * S
	var avail_w: float = W - 430.0 * S
	var avail_h: float = bottom_y() - top - 10.0 * S
	var cell: float = minf(avail_w / float(cols), avail_h / float(rows))
	return Rect2(margin() + 6.0 * S, top, cell * cols, cell * rows)

func _cell_center(cell: Vector2i) -> Vector2:
	var gr: Rect2 = _grid_rect()
	var cw: float = gr.size.x / float(cols)
	var ch: float = gr.size.y / float(rows)
	return gr.position + Vector2((float(cell.x) + 0.5) * cw, (float(cell.y) + 0.5) * ch)

func game_press(pos: Vector2) -> void:
	if found:
		return
	var gr: Rect2 = _grid_rect()
	if not gr.has_point(pos):
		return
	var cw: float = gr.size.x / float(cols)
	var ch: float = gr.size.y / float(rows)
	var cell := Vector2i(int((pos.x - gr.position.x) / cw), int((pos.y - gr.position.y) / ch))
	cell.x = clampi(cell.x, 0, cols - 1)
	cell.y = clampi(cell.y, 0, rows - 1)
	_dig(cell)

func _dig(cell: Vector2i) -> void:
	if dug.has(_key(cell)):
		set_hint("Already dug there!")
		return
	for lm in landmarks:
		if Vector2i(lm["cell"]) == cell:
			set_hint("That's the " + str(lm["name"]) + " — dig elsewhere!")
			play_sfx("bounce", 0.7)
			return
	shovels -= 1
	last_dig = cell
	var center: Vector2 = _cell_center(cell)
	if cell == treasure:
		dug[_key(cell)] = "chest"
		found = true
		var bonus: int = 300 + shovels * 25 + island * 50
		add_score(bonus)
		burst(center, col("accent"), 36, 360.0)
		burst(center, Color("#06d6a0"), 20, 260.0)
		play_sfx("coin")
		floater(center, "TREASURE! +" + str(bonus), col("accent"))
		if island >= 5:
			finish_game(true, "All 5 island chests found! You are the legend of Skull Lagoon.", "Treasure Legend!")
		else:
			message = "Chest found! Sailing to the next island..."
			island += 1
			_setup_island()
			floater(Vector2(W * 0.38, H * 0.4), ISLAND_NAMES[island - 1] + "!", col("accent"))
		return
	if cell in crabs:
		dug[_key(cell)] = "crab"
		shovels -= 1
		message = "Crab hole! Snap! That cost an extra shovel."
		play_sfx("hit")
		add_shake(5.0)
		burst(center, Color("#ff8a5c"), 14, 220.0)
	elif cell in gems:
		dug[_key(cell)] = "gem"
		add_score(120)
		message = "A buried gem! +120"
		play_sfx("coin", 1.2)
		burst(center, Color("#4cc9f0"), 16, 240.0)
		floater(center, "+120 GEM", Color("#4cc9f0"))
	else:
		dug[_key(cell)] = "sand"
		message = "Just sand and shells..."
		play_sfx("splash", 0.8)
		burst(center, Color("#e8d5a3"), 8, 150.0)
	# detector reading
	var dist: int = absi(cell.x - treasure.x) + absi(cell.y - treasure.y)
	detector_heat = clampf(1.0 - float(dist) / 9.0, 0.0, 1.0)
	if dist <= 1:
		detector = "BEEP BEEP! Burning hot!"
	elif dist <= 3:
		detector = "Beep... warm, getting closer"
	elif dist <= 5:
		detector = "Faint beep — cool"
	else:
		detector = "Silence — ice cold"
	play_sfx("pop", 0.7 + detector_heat * 1.1)
	if shovels <= 0:
		finish_game(false, "Out of shovels on " + ISLAND_NAMES[island - 1] + ". The chest was " + str(dist) + " squares from your last dig.", "Tide Wins")

func game_update(delta: float) -> void:
	anim_t += delta

func setup_demo() -> void:
	score = 980
	island = 3
	_setup_island()
	# pre-dig a believable trail toward the treasure
	var tries: int = 0
	var dug_count: int = 0
	while dug_count < 6 and tries < 60:
		tries += 1
		var cell := Vector2i(clampi(treasure.x + rng.randi_range(-3, 3), 0, cols - 1),
			clampi(treasure.y + rng.randi_range(-2, 2), 0, rows - 1))
		if cell == treasure or dug.has(_key(cell)):
			continue
		var is_lm: bool = false
		for lm in landmarks:
			if Vector2i(lm["cell"]) == cell:
				is_lm = true
		if is_lm:
			continue
		dug[_key(cell)] = "crab" if cell in crabs else ("gem" if cell in gems else "sand")
		last_dig = cell
		dug_count += 1
	shovels = 9
	detector = "Beep... warm, getting closer"
	detector_heat = 0.66
	message = "Shipwreck Bay — the detector is warming up!"

# ---------- drawing ----------
func _draw_landmark(kind: String, c: Vector2, r: float) -> void:
	match kind:
		"palm":
			draw_arc(c + Vector2(r * 0.15, r * 0.75), r * 0.85, PI * 0.9, PI * 1.6, 14, Color("#8a5a2b"), r * 0.14)
			var top: Vector2 = c + Vector2(-r * 0.12, -r * 0.42)
			for i in 5:
				var a: float = PI * (0.85 + float(i) * 0.32)
				draw_line(top, top + Vector2(cos(a), sin(a)) * r * 0.72, Color("#2e9e4f"), r * 0.13)
			draw_circle(top + Vector2(r * 0.12, r * 0.16), r * 0.13, Color("#6e4520"))
		"wreck":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.8, r * 0.25), c + Vector2(r * 0.8, r * 0.25),
				c + Vector2(r * 0.5, r * 0.72), c + Vector2(-r * 0.45, r * 0.72)]), Color("#7a4a26"))
			draw_line(c + Vector2(-r * 0.1, r * 0.25), c + Vector2(-r * 0.25, -r * 0.85), Color("#5d3a1e"), r * 0.12)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.25, -r * 0.85), c + Vector2(r * 0.45, -r * 0.3), c + Vector2(-r * 0.18, -r * 0.25)]),
				Color(1, 1, 1, 0.85))
		"rock":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.7, r * 0.7), c + Vector2(-r * 0.35, -r * 0.55), c + Vector2(r * 0.25, -r * 0.8),
				c + Vector2(r * 0.7, r * 0.1), c + Vector2(r * 0.55, r * 0.7)]), Color("#8d99ae"))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.35, -r * 0.55), c + Vector2(r * 0.25, -r * 0.8), c + Vector2(r * 0.1, r * 0.2)]),
				Color("#aebacd"))
		"anchor":
			draw_arc(c + Vector2(0, -r * 0.55), r * 0.2, 0, TAU, 20, Color("#546e7a"), r * 0.11)
			draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.6), Color("#546e7a"), r * 0.13)
			draw_line(c + Vector2(-r * 0.45, -r * 0.12), c + Vector2(r * 0.45, -r * 0.12), Color("#546e7a"), r * 0.11)
			draw_arc(c + Vector2(0, r * 0.05), r * 0.58, 0.15 * PI, 0.85 * PI, 20, Color("#546e7a"), r * 0.12)

func _draw_crab(c: Vector2, r: float) -> void:
	var wig: float = sin(anim_t * 6.0 + c.x * 0.05) * r * 0.08
	for sgn in [-1.0, 1.0]:
		for i in 3:
			var a: float = (0.25 + float(i) * 0.3) * PI
			draw_line(c + Vector2(sgn * r * 0.4, r * 0.15),
				c + Vector2(sgn * (r * 0.4 + cos(a) * r * 0.5), r * 0.15 + sin(a) * r * 0.45), Color("#d94f30"), r * 0.09)
		draw_circle(c + Vector2(sgn * r * 0.68, -r * 0.42 + wig * sgn), r * 0.3, Color("#e4572e"))
		draw_circle(c + Vector2(sgn * r * 0.78, -r * 0.55 + wig * sgn), r * 0.16, Color("#f2dfae"))
	draw_circle(c, r * 0.52, Color("#e4572e"))
	draw_circle(c + Vector2(0, -r * 0.08), r * 0.4, Color("#ff7a4d"))
	for sgn in [-1.0, 1.0]:
		draw_line(c + Vector2(sgn * r * 0.16, -r * 0.35), c + Vector2(sgn * r * 0.2, -r * 0.62), Color("#d94f30"), r * 0.07)
		draw_circle(c + Vector2(sgn * r * 0.2, -r * 0.66), r * 0.11, Color.WHITE)
		draw_circle(c + Vector2(sgn * r * 0.2, -r * 0.66), r * 0.055, Color("#263238"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "ISLAND  " + str(island) + "/5")
	var gr: Rect2 = _grid_rect()
	var cw: float = gr.size.x / float(cols)
	var ch: float = gr.size.y / float(rows)
	# sea frame + island sand
	rr(gr.grow(16.0 * S), Color("#12a5c4"), 30.0 * S)
	for i in 14:
		var wx: float = gr.position.x - 8.0 * S + fmod(float(i) * 97.0 + anim_t * 26.0, gr.size.x + 16.0 * S)
		draw_arc(Vector2(wx, gr.position.y - 12.0 * S), 12.0 * S, 0, PI, 10, Color(1, 1, 1, 0.5), 3.0 * S)
	rr(gr.grow(6.0 * S), Color("#f2dfae"), 22.0 * S)
	for y in rows:
		for x in cols:
			var cell := Vector2i(x, y)
			var rect := Rect2(gr.position + Vector2(float(x) * cw, float(y) * ch), Vector2(cw, ch)).grow(-3.0 * S)
			var kind: String = str(dug.get(_key(cell), ""))
			var base: Color = Color("#eed9a4") if (x + y) % 2 == 0 else Color("#e6cd8f")
			if kind != "":
				base = Color("#c9a86a")
			rr(rect, base, 12.0 * S)
			var c: Vector2 = rect.get_center()
			var r: float = minf(cw, ch) * 0.36
			if kind == "sand":
				draw_circle(c, r * 0.72, Color("#a97f45"))
				draw_circle(c + Vector2(-r * 0.2, -r * 0.15), r * 0.5, Color("#8a6535"))
			elif kind == "crab":
				draw_circle(c + Vector2(0, r * 0.35), r * 0.8, Color("#a97f45"))
				_draw_crab(c + Vector2(0, -r * 0.1), r * 0.95)
			elif kind == "gem":
				draw_circle(c + Vector2(0, r * 0.4), r * 0.75, Color("#a97f45"))
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -r * 0.75), c + Vector2(r * 0.5, -r * 0.1), c + Vector2(0, r * 0.55),
					c + Vector2(-r * 0.5, -r * 0.1)]), Color("#4cc9f0"))
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -r * 0.75), c + Vector2(r * 0.24, -r * 0.1), c + Vector2(0, r * 0.55)]),
					Color("#bdeaff"))
			elif kind == "chest":
				rr(Rect2(c + Vector2(-r * 0.75, -r * 0.05), Vector2(r * 1.5, r * 0.8)), Color("#8a5a2b"), r * 0.14)
				draw_arc(c + Vector2(0, -r * 0.05), r * 0.75, PI, TAU, 22, Color("#a9743f"), r * 0.36)
				rr(Rect2(c + Vector2(-r * 0.15, -r * 0.42), Vector2(r * 0.3, r * 0.62)), Color("#ffd60a"), r * 0.07)
			elif kind == "":
				# subtle sand speckles, stable per cell
				var seedv: float = float((x * 31 + y * 57) % 10) / 10.0
				draw_circle(c + Vector2((seedv - 0.5) * cw * 0.5, (0.5 - seedv) * ch * 0.4), 3.5 * S, Color(0.72, 0.58, 0.35, 0.6))
				draw_circle(c + Vector2((0.5 - seedv) * cw * 0.4, seedv * ch * 0.3), 2.5 * S, Color(0.72, 0.58, 0.35, 0.5))
			if cell == last_dig and kind != "":
				draw_arc(c, r * 1.18, 0, TAU, 30, Color(1, 1, 1, 0.75), 3.5 * S)
	for lm in landmarks:
		var cell2: Vector2i = lm["cell"]
		_draw_landmark(str(lm["kind"]), _cell_center(cell2), minf(cw, ch) * 0.4)
	# side panel: clues + detector + shovels
	var px: float = gr.position.x + gr.size.x + 34.0 * S
	var pw: float = W - px - margin()
	var pr := Rect2(px, top_y() + 78.0 * S, pw, bottom_y() - top_y() - 88.0 * S)
	panel(pr)
	var y: float = pr.position.y + 40.0 * S
	text_center(ISLAND_NAMES[island - 1], Vector2(px + pw / 2.0, y), 31.0 * S, col("accent"), pw - 24.0 * S)
	y += 44.0 * S
	text_center("— MAP CLUES —", Vector2(px + pw / 2.0, y), 23.0 * S, Color(1, 1, 1, 0.75), pw - 24.0 * S)
	y += 38.0 * S
	for line in clue_lines:
		text_center(str(line), Vector2(px + pw / 2.0, y), 25.0 * S, Color.WHITE, pw - 20.0 * S)
		y += 36.0 * S
	y += 10.0 * S
	# compass rose
	var cp := Vector2(px + pw / 2.0, y + 44.0 * S)
	draw_circle(cp, 46.0 * S, Color(1, 1, 1, 0.14))
	draw_arc(cp, 46.0 * S, 0, TAU, 36, Color(1, 1, 1, 0.5), 3.0 * S)
	draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -42) * S, cp + Vector2(11, 0) * S, cp + Vector2(-11, 0) * S]), Color("#e63946"))
	draw_colored_polygon(PackedVector2Array([cp + Vector2(0, 42) * S, cp + Vector2(11, 0) * S, cp + Vector2(-11, 0) * S]), Color("#f2dfae"))
	text_center("N", cp + Vector2(0, -60.0 * S), 24.0 * S, Color.WHITE, 40.0 * S)
	y += 116.0 * S
	# detector meter
	text_center("METAL DETECTOR", Vector2(px + pw / 2.0, y), 23.0 * S, Color(1, 1, 1, 0.75), pw - 24.0 * S)
	y += 26.0 * S
	var meter := Rect2(px + 26.0 * S, y, pw - 52.0 * S, 26.0 * S)
	rr(meter, Color(0, 0, 0, 0.45), 13.0 * S)
	if detector_heat > 0.02:
		var heat_col: Color = Color("#4cc9f0").lerp(Color("#e63946"), detector_heat)
		rr(Rect2(meter.position, Vector2(maxf(26.0 * S, meter.size.x * detector_heat), meter.size.y)), heat_col, 13.0 * S)
	y += 52.0 * S
	draw_wrapped(detector, px + pw / 2.0, y, 24.0 * S, Color.WHITE, pw - 36.0 * S, 1.15)
	y = pr.position.y + pr.size.y - 96.0 * S
	chip(Rect2(px + 26.0 * S, y, pw - 52.0 * S, 52.0 * S), "⛏ SHOVELS  " + str(maxi(0, shovels)), 27.0)
	draw_wrapped(message, gr.position.x + gr.size.x / 2.0, top_y() + 88.0 * S, 27.0 * S, Color.WHITE, gr.size.x)
