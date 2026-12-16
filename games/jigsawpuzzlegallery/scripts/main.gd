extends "res://scripts/framework.gd"
# Jigsaw Puzzle Gallery — procedurally painted pictures cut into drag-and-snap pieces.

const THEMES := ["Sunset Valley", "Ginger Cat", "Rocket Voyage", "Coral Reef", "Flower Garden"]
const IMG := 448

var n: int = 3
var theme: int = 0
var tex: Texture2D = null
var pieces: Array = [] # {cell, pos (center), locked, tray}
var drag_idx: int = -1
var drag_off: Vector2 = Vector2.ZERO
var elapsed: float = 0.0
var moves: int = 0
var placed: int = 0
var show_preview: bool = false
var ended: bool = false

func config() -> Dictionary:
	return {
		"title": "Jigsaw Puzzle Gallery",
		"tagline": "Drag the pieces home and reveal the picture.",
		"howto": "Drag pieces from the tray onto the board. A piece dropped near its true home snaps in with a sparkle.\n\nTap PREVIEW any time to peek at the finished picture. Puzzles grow from 3x3 to 5x5 as you climb the gallery — finish fast and in few moves for the best score!",
		"seed": 14363, "sfx_base": 520.0,
		"music_notes": [261.6, 329.6, 392.0, 523.3, 659.3, 523.3],
		"palette": {"bg_top": Color("#243b6b"), "bg_bottom": Color("#16264a"), "accent": Color("#ff7a59"), "accent2": Color("#ffd166"), "panel": Color("#2c4a85")},
		"over_demo": "The gallery picture is complete!",
	}

func board_rect() -> Rect2:
	var side := minf(W - 2.0 * margin(), 620.0 * S)
	return Rect2(W / 2.0 - side / 2.0, top_y() + 84.0 * S, side, side)

func tray_rect() -> Rect2:
	var br := board_rect()
	var y := br.position.y + br.size.y + 74.0 * S
	return Rect2(margin(), y, W - 2.0 * margin(), bottom_y() - y - 8.0 * S)

func cell_px() -> float:
	return board_rect().size.x / float(n)

func tray_piece_px() -> float:
	var tr := tray_rect()
	return minf(cell_px() * 0.92, minf(tr.size.x / float(n), tr.size.y / float(n)) * 0.94)

func cell_center(cell: int) -> Vector2:
	var br := board_rect()
	var cs := cell_px()
	return br.position + Vector2((float(cell % n) + 0.5) * cs, (float(cell / n) + 0.5) * cs)

func game_start() -> void:
	ended = false
	elapsed = 0.0
	moves = 0
	placed = 0
	drag_idx = -1
	show_preview = false
	n = clampi(3 + int((level - 1) / 2), 3, 5)
	theme = (level - 1) % THEMES.size()
	tex = _paint_picture(theme)
	_scatter()
	set_hint(THEMES[theme] + " — " + str(n) + "x" + str(n) + " pieces. Drag them home!")

func _scatter() -> void:
	pieces.clear()
	var tr := tray_rect()
	var slots: Array = []
	for gy in n:
		for gx in n:
			slots.append(tr.position + Vector2((float(gx) + 0.5) * tr.size.x / float(n),
				(float(gy) + 0.5) * tr.size.y / float(n)))
	slots.shuffle()
	for cell in n * n:
		pieces.append({"cell": cell, "pos": slots[cell], "locked": false})

func game_update(delta: float) -> void:
	if not ended:
		elapsed += delta

func game_button(id: String) -> bool:
	if id == "preview" and state == State.PLAY:
		show_preview = not show_preview
		play_sfx("pop")
		return true
	if id == "shuffle" and state == State.PLAY and not ended:
		# Re-scatter only the loose pieces back into the tray.
		var tr := tray_rect()
		var slots: Array = []
		for gy in n:
			for gx in n:
				slots.append(tr.position + Vector2((float(gx) + 0.5) * tr.size.x / float(n),
					(float(gy) + 0.5) * tr.size.y / float(n)))
		slots.shuffle()
		var k := 0
		for p in pieces:
			if not bool(p["locked"]):
				p["pos"] = slots[k]
				k += 1
		play_sfx("bounce")
		set_hint("Loose pieces gathered back to the tray.")
		return true
	return false

func _piece_at(pos: Vector2) -> int:
	# Topmost loose piece first (later pieces draw on top).
	for i in range(pieces.size() - 1, -1, -1):
		var p: Dictionary = pieces[i]
		if bool(p["locked"]):
			continue
		var half := (cell_px() if i == drag_idx else tray_piece_px()) / 2.0
		if Rect2(Vector2(p["pos"]) - Vector2(half, half), Vector2(half, half) * 2.0).grow(8.0 * S).has_point(pos):
			return i
	return -1

func game_press(pos: Vector2) -> void:
	if ended or show_preview:
		return
	var i := _piece_at(pos)
	if i >= 0:
		drag_idx = i
		drag_off = Vector2(pieces[i]["pos"]) - pos
		# Bring to front.
		var p: Dictionary = pieces[i]
		pieces.remove_at(i)
		pieces.append(p)
		drag_idx = pieces.size() - 1
		play_sfx("pop", 0.9)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if drag_idx >= 0:
		pieces[drag_idx]["pos"] = pos + drag_off

func game_release(_pos: Vector2) -> void:
	if drag_idx < 0 or ended:
		drag_idx = -1
		return
	var p: Dictionary = pieces[drag_idx]
	moves += 1
	var home := cell_center(int(p["cell"]))
	if Vector2(p["pos"]).distance_to(home) < cell_px() * 0.48:
		p["pos"] = home
		p["locked"] = true
		placed += 1
		add_score(100)
		burst(home, col("accent2"), 16, 220.0)
		play_sfx("match", 1.0 + 0.04 * float(placed))
		if placed >= n * n:
			ended = true
			var bonus := maxi(0, 600 - int(elapsed) * 2 - moves * 5)
			add_score(bonus)
			finish_game(true, THEMES[theme] + " complete in " + _time_str() + " with " + str(moves) + " moves! Bonus +" + str(bonus) + ".")
	else:
		# Keep it where dropped, clamped on screen; tray pieces stay small.
		var pp: Vector2 = p["pos"]
		pp.x = clampf(pp.x, margin() + 30.0 * S, W - margin() - 30.0 * S)
		pp.y = clampf(pp.y, top_y() + 70.0 * S, bottom_y() - 40.0 * S)
		p["pos"] = pp
		play_sfx("bounce", 0.8)
	drag_idx = -1

func _time_str() -> String:
	var t := int(elapsed)
	return str(t / 60) + ":" + "%02d" % (t % 60)

func setup_demo() -> void:
	elapsed = 74.0
	moves = 11
	# Lock a pleasing chunk of the picture, leave the rest in the tray.
	var want := maxi(3, int(float(n * n) * 0.45))
	var done := 0
	for p in pieces:
		if done >= want:
			break
		p["pos"] = cell_center(int(p["cell"]))
		p["locked"] = true
		done += 1
	placed = done
	score = done * 100

# ---------- drawing ----------
func game_draw() -> void:
	hud("SCORE  " + str(score), "PIECES  " + str(placed) + "/" + str(n * n))
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 120.0 * S, 54.0 * S), _time_str(), 26.0)
	var br := board_rect()
	rr(br.grow(10.0 * S), Color("#f4f1de"), 16.0 * S)
	# Ghost of the finished picture + grid.
	if tex != null:
		draw_texture_rect(tex, br, false, Color(1, 1, 1, 0.20))
	var cs := cell_px()
	for i in n + 1:
		draw_line(br.position + Vector2(float(i) * cs, 0), br.position + Vector2(float(i) * cs, br.size.y), Color(1, 1, 1, 0.35), 2.0 * S)
		draw_line(br.position + Vector2(0, float(i) * cs), br.position + Vector2(br.size.x, float(i) * cs), Color(1, 1, 1, 0.35), 2.0 * S)
	# Locked pieces first, then loose ones (dragged piece is last = on top).
	for p in pieces:
		if bool(p["locked"]):
			_draw_piece(p, cs, true)
	var tr := tray_rect()
	rr(tr, Color(0, 0, 0, 0.30), 18.0 * S, Color(1, 1, 1, 0.20), 1)
	text_left("TRAY", tr.position + Vector2(16.0 * S, 24.0 * S), 22.0 * S, Color(1, 1, 1, 0.55))
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		if bool(p["locked"]):
			continue
		_draw_piece(p, cs if i == drag_idx else tray_piece_px(), false)
	# Buttons between board and tray.
	var by := br.position.y + br.size.y + 18.0 * S
	add_button("preview", Rect2(margin(), by, 230.0 * S, 56.0 * S),
		"PREVIEW: ON" if show_preview else "PREVIEW", col("accent") if show_preview else Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
	chip(Rect2(W / 2.0 - 92.0 * S, by + 2.0 * S, 184.0 * S, 52.0 * S), "MOVES  " + str(moves), 25.0)
	add_button("shuffle", Rect2(W - margin() - 230.0 * S, by, 230.0 * S, 56.0 * S), "GATHER", Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
	if show_preview and tex != null:
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
		var side := minf(W - 2.0 * margin(), H * 0.62)
		var pr := Rect2(W / 2.0 - side / 2.0, H / 2.0 - side / 2.0 - 30.0 * S, side, side)
		rr(pr.grow(12.0 * S), Color("#f4f1de"), 18.0 * S)
		draw_texture_rect(tex, pr, false)
		text_center(THEMES[theme], Vector2(W / 2.0, pr.position.y + pr.size.y + 52.0 * S), 36.0 * S, Color.WHITE, W - 80.0 * S)
		add_button("preview", Rect2(W / 2.0 - 150.0 * S, pr.position.y + pr.size.y + 84.0 * S, 300.0 * S, 68.0 * S), "BACK TO PUZZLE", col("accent"), Color.WHITE, 29.0)

func _draw_piece(p: Dictionary, size: float, locked: bool) -> void:
	var center: Vector2 = p["pos"]
	var rect := Rect2(center - Vector2(size, size) / 2.0, Vector2(size, size))
	var cell := int(p["cell"])
	var src := Rect2(float(cell % n) * IMG / float(n), float(cell / n) * IMG / float(n),
		float(IMG) / float(n), float(IMG) / float(n))
	if not locked:
		rr(Rect2(rect.position + Vector2(-3.0 * S, 2.0 * S), rect.size + Vector2(6.0 * S, 6.0 * S)), Color(0, 0, 0, 0.35), 10.0 * S)
	if tex != null:
		draw_texture_rect_region(tex, rect, src)
	# Bevel + jigsaw tab bumps on two edges for the puzzle feel.
	rr(rect, Color(0, 0, 0, 0), 6.0 * S, Color(1, 1, 1, 0.75 if not locked else 0.35), 2)
	draw_arc(center + Vector2(size * 0.5, 0), size * 0.13, -PI * 0.5, PI * 0.5, 20, Color(1, 1, 1, 0.5), 2.5 * S)
	draw_arc(center + Vector2(0, size * 0.5), size * 0.13, 0.0, PI, 20, Color(1, 1, 1, 0.5), 2.5 * S)
	if not locked:
		rr(Rect2(rect.position, Vector2(size, size * 0.30)), Color(1, 1, 1, 0.10), 6.0 * S)

# ---------- procedural picture painting (rasterised once per level) ----------
func _paint_picture(t: int) -> Texture2D:
	var img := Image.create(IMG, IMG, false, Image.FORMAT_RGBA8)
	match t:
		0: _paint_valley(img)
		1: _paint_cat(img)
		2: _paint_rocket(img)
		3: _paint_reef(img)
		_: _paint_garden(img)
	return ImageTexture.create_from_image(img)

func _grad(img: Image, top: Color, bottom: Color, y1: int = IMG) -> void:
	for y in y1:
		img.fill_rect(Rect2i(0, y, IMG, 1), top.lerp(bottom, float(y) / float(maxi(1, y1 - 1))))

func _disc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	var x0 := maxi(0, int(cx - r))
	var x1 := mini(IMG - 1, int(cx + r))
	var y0 := maxi(0, int(cy - r))
	var y1 := mini(IMG - 1, int(cy + r))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if Vector2(x - cx, y - cy).length() <= r:
				img.set_pixel(x, y, c)

func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var x0 := maxi(0, int(cx - rx))
	var x1 := mini(IMG - 1, int(cx + rx))
	var y0 := maxi(0, int(cy - ry))
	var y1 := mini(IMG - 1, int(cy + ry))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, c)

func _poly(img: Image, pts: Array, c: Color) -> void:
	var pv := PackedVector2Array()
	var minx := IMG
	var maxx := 0
	var miny := IMG
	var maxy := 0
	for p in pts:
		var v: Vector2 = p
		pv.append(v)
		minx = mini(minx, int(v.x))
		maxx = maxi(maxx, int(v.x))
		miny = mini(miny, int(v.y))
		maxy = maxi(maxy, int(v.y))
	for y in range(maxi(0, miny), mini(IMG - 1, maxy) + 1):
		for x in range(maxi(0, minx), mini(IMG - 1, maxx) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), pv):
				img.set_pixel(x, y, c)

func _line(img: Image, a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var steps := int(a.distance_to(b)) + 1
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(steps))
		_disc(img, p.x, p.y, w, c)

func _paint_valley(img: Image) -> void:
	_grad(img, Color("#3a4a8c"), Color("#f2a65a"), 300)
	_disc(img, 330, 150, 52, Color("#ffd97a"))
	_disc(img, 330, 150, 40, Color("#ffe9a8"))
	for off in [Vector2(90, 80), Vector2(200, 55), Vector2(390, 70)]:
		_ellipse(img, off.x, off.y, 58, 20, Color(1, 1, 1, 0.85))
		_ellipse(img, off.x + 30, off.y - 14, 40, 18, Color(1, 1, 1, 0.85))
	_poly(img, [Vector2(0, 300), Vector2(120, 170), Vector2(250, 300)], Color("#5a4a7a"))
	_poly(img, [Vector2(170, 300), Vector2(320, 140), Vector2(448, 300)], Color("#463a66"))
	_poly(img, [Vector2(282, 185), Vector2(320, 140), Vector2(358, 185), Vector2(335, 172), Vector2(320, 188), Vector2(304, 172)], Color("#ffffff"))
	img.fill_rect(Rect2i(0, 300, IMG, IMG - 300), Color("#4e7a4a"))
	_ellipse(img, 224, 392, 210, 52, Color("#7fb8d9"))
	_ellipse(img, 224, 384, 180, 40, Color("#a8d4ec"))
	_disc(img, 300, 378, 20, Color("#ffd97a"))
	var local := RandomNumberGenerator.new()
	local.seed = 5150
	for i in 26:
		var x := local.randf_range(14, 434)
		var y := local.randf_range(306, 352)
		_line(img, Vector2(x, y + 26), Vector2(x, y), 4, Color("#3a2c22"))
		_poly(img, [Vector2(x - 17, y + 8), Vector2(x, y - 34), Vector2(x + 17, y + 8)], Color("#2e5d3a"))
	for i in 60:
		_disc(img, local.randf_range(8, 440), local.randf_range(356, 440), 3.5,
			Color(["#ffffff", "#ffd60a", "#ff9ecb"][i % 3]))

func _paint_cat(img: Image) -> void:
	_grad(img, Color("#f6d9b8"), Color("#e8a87c"))
	_ellipse(img, 224, 430, 230, 60, Color("#c97b4a"))
	# Ears, head, muzzle.
	_poly(img, [Vector2(96, 150), Vector2(120, 40), Vector2(196, 108)], Color("#e88a3c"))
	_poly(img, [Vector2(352, 150), Vector2(328, 40), Vector2(252, 108)], Color("#e88a3c"))
	_poly(img, [Vector2(118, 132), Vector2(130, 72), Vector2(172, 112)], Color("#f6b8c1"))
	_poly(img, [Vector2(330, 132), Vector2(318, 72), Vector2(276, 112)], Color("#f6b8c1"))
	_disc(img, 224, 225, 138, Color("#f09a4a"))
	_ellipse(img, 224, 300, 88, 62, Color("#fbe3c2"))
	# Stripes.
	for i in 5:
		var x := 164.0 + float(i) * 30.0
		_line(img, Vector2(x, 100), Vector2(x + (float(i) - 2.0) * 6.0, 142), 7, Color("#c96a28"))
	for side in [-1.0, 1.0]:
		_line(img, Vector2(224 + side * 128, 225), Vector2(224 + side * 92, 238), 7, Color("#c96a28"))
		_line(img, Vector2(224 + side * 124, 262), Vector2(224 + side * 90, 262), 7, Color("#c96a28"))
	# Eyes, nose, mouth, whiskers.
	for side in [-1.0, 1.0]:
		_ellipse(img, 224 + side * 56, 208, 21, 27, Color("#2e7a4e"))
		_ellipse(img, 224 + side * 56, 208, 8, 21, Color("#1c1c22"))
		_disc(img, 224 + side * 49, 196, 6, Color("#ffffff"))
	_poly(img, [Vector2(206, 278), Vector2(242, 278), Vector2(224, 298)], Color("#e56b8c"))
	_line(img, Vector2(224, 298), Vector2(224, 312), 4, Color("#8a4a3a"))
	_line(img, Vector2(224, 312), Vector2(200, 326), 4, Color("#8a4a3a"))
	_line(img, Vector2(224, 312), Vector2(248, 326), 4, Color("#8a4a3a"))
	for side in [-1.0, 1.0]:
		for i in 3:
			_line(img, Vector2(224 + side * 62, 282 + float(i) * 14),
				Vector2(224 + side * 168, 262 + float(i) * 26), 3, Color(1, 1, 1, 0.9))
	# Body + paws + tail curl.
	_ellipse(img, 224, 420, 130, 62, Color("#f09a4a"))
	_ellipse(img, 150, 428, 42, 24, Color("#fbe3c2"))
	_ellipse(img, 298, 428, 42, 24, Color("#fbe3c2"))
	for i in 16:
		var t := float(i) / 15.0
		var a := lerpf(0.4, 2.4, t)
		_disc(img, 372 + cos(a) * 46, 392 + sin(a) * 46, 17, Color("#e88a3c") if i % 3 else Color("#c96a28"))

func _paint_rocket(img: Image) -> void:
	_grad(img, Color("#101736"), Color("#2c3a7a"))
	var local := RandomNumberGenerator.new()
	local.seed = 3141
	for i in 130:
		_disc(img, local.randf_range(4, 444), local.randf_range(4, 444), local.randf_range(1.2, 3.2), Color(1, 1, 1, 0.9))
	_disc(img, 74, 78, 34, Color("#f4ead2"))
	_disc(img, 62, 68, 30, Color("#101736"))
	_disc(img, 386, 356, 56, Color("#c65d7b"))
	_ellipse(img, 386, 356, 96, 20, Color("#e8c87a"))
	_disc(img, 386, 356, 56, Color("#d9778f"))
	_ellipse(img, 368, 338, 30, 14, Color("#e8a0b4"))
	# Rocket body, nose, fins, window, flame.
	_poly(img, [Vector2(178, 300), Vector2(178, 150), Vector2(224, 62), Vector2(270, 150), Vector2(270, 300)], Color("#eef2f6"))
	_poly(img, [Vector2(196, 112), Vector2(224, 62), Vector2(252, 112)], Color("#e63946"))
	img.fill_rect(Rect2i(178, 262, 92, 16), Color("#e63946"))
	_poly(img, [Vector2(178, 232), Vector2(118, 330), Vector2(178, 330)], Color("#e63946"))
	_poly(img, [Vector2(270, 232), Vector2(330, 330), Vector2(270, 330)], Color("#e63946"))
	_disc(img, 224, 186, 34, Color("#8fd0f2"))
	_disc(img, 224, 186, 34, Color(0, 0, 0, 0))
	for i in 24:
		var a := float(i) * TAU / 24.0
		_disc(img, 224 + cos(a) * 36, 186 + sin(a) * 36, 5, Color("#c9a227"))
	_ellipse(img, 212, 172, 13, 9, Color(1, 1, 1, 0.85))
	_poly(img, [Vector2(192, 330), Vector2(224, 436), Vector2(256, 330)], Color("#f4842c"))
	_poly(img, [Vector2(206, 330), Vector2(224, 398), Vector2(242, 330)], Color("#ffd60a"))
	for i in 22:
		_disc(img, local.randf_range(168, 282), local.randf_range(336, 440), local.randf_range(3, 8),
			Color(["#ffd60a", "#f4842c", "#ffffff"][i % 3], 0.8))

func _paint_reef(img: Image) -> void:
	_grad(img, Color("#7fd4e8"), Color("#14618c"))
	for i in 6:
		_poly(img, [Vector2(30 + i * 74, 0), Vector2(66 + i * 74, 0), Vector2(30 + i * 74, 300), Vector2(-8 + i * 74, 300)],
			Color(1, 1, 1, 0.10))
	img.fill_rect(Rect2i(0, 392, IMG, IMG - 392), Color("#e8d9ae"))
	# Corals + seaweed.
	var local := RandomNumberGenerator.new()
	local.seed = 2718
	for base_x in [52.0, 150.0, 330.0, 408.0]:
		for i in 6:
			var a := -PI / 2.0 + (float(i) - 2.5) * 0.34
			var tip := Vector2(base_x, 404) + Vector2(cos(a), sin(a)) * local.randf_range(56, 96)
			_line(img, Vector2(base_x, 404), tip, 9, Color("#e56b8c"))
			_disc(img, tip.x, tip.y, 11, Color("#ff9ecb"))
	for base_x in [104.0, 262.0, 372.0]:
		for i in 18:
			var t := float(i) / 17.0
			_disc(img, base_x + sin(t * 6.0) * 13, lerpf(404, 268, t), 9, Color("#2e9e6b"))
	_disc(img, 224, 404, 34, Color("#f4842c"))
	for i in 5:
		var a := -PI / 2.0 + float(i) * TAU / 5.0
		_line(img, Vector2(224, 404), Vector2(224, 404) + Vector2(cos(a), sin(a)) * 44, 13, Color("#f4842c"))
	# Big fish + small fish + bubbles.
	_ellipse(img, 218, 196, 118, 66, Color("#ffb703"))
	_poly(img, [Vector2(316, 196), Vector2(392, 128), Vector2(392, 264)], Color("#fb8500"))
	_poly(img, [Vector2(196, 142), Vector2(248, 96), Vector2(276, 148)], Color("#fb8500"))
	img.fill_rect(Rect2i(238, 138, 20, 118), Color("#ffffff"))
	img.fill_rect(Rect2i(282, 150, 16, 94), Color("#ffffff"))
	_disc(img, 152, 182, 15, Color("#ffffff"))
	_disc(img, 152, 182, 8, Color("#1c1c22"))
	_line(img, Vector2(104, 214), Vector2(132, 226), 5, Color("#b85c00"))
	_ellipse(img, 96, 96, 44, 26, Color("#4cc9f0"))
	_poly(img, [Vector2(58, 96), Vector2(22, 68), Vector2(22, 124)], Color("#4361ee"))
	_disc(img, 116, 90, 7, Color("#1c1c22"))
	for i in 26:
		var x := local.randf_range(16, 432)
		var y := local.randf_range(16, 360)
		for j in 10:
			var a := float(j) * TAU / 10.0
			_disc(img, x + cos(a) * 7, y + sin(a) * 7, 2.2, Color(1, 1, 1, 0.65))

func _paint_garden(img: Image) -> void:
	_grad(img, Color("#a8dcf0"), Color("#e6f7e0"), 250)
	_disc(img, 70, 66, 36, Color("#ffd60a"))
	for i in 8:
		var a := float(i) * TAU / 8.0
		_line(img, Vector2(70, 66) + Vector2(cos(a), sin(a)) * 44, Vector2(70, 66) + Vector2(cos(a), sin(a)) * 60, 6, Color("#ffd60a"))
	_ellipse(img, 330, 74, 66, 24, Color("#ffffff"))
	_ellipse(img, 366, 58, 44, 22, Color("#ffffff"))
	_poly(img, [Vector2(0, 268), Vector2(150, 196), Vector2(320, 268), Vector2(448, 216), Vector2(448, 448), Vector2(0, 448)], Color("#79b657"))
	img.fill_rect(Rect2i(0, 330, IMG, IMG - 330), Color("#8fce6a"))
	# Tree.
	img.fill_rect(Rect2i(356, 196, 26, 130), Color("#6e4a2f"))
	for off in [Vector2(369, 150), Vector2(318, 186), Vector2(420, 186), Vector2(369, 196)]:
		_disc(img, off.x, off.y, 52, Color("#3f8a4e"))
	for off in [Vector2(340, 150), Vector2(398, 132), Vector2(372, 196), Vector2(318, 196), Vector2(424, 180)]:
		_disc(img, off.x, off.y, 11, Color("#e63946"))
	# Fence.
	for i in 7:
		var x := 18 + i * 44
		img.fill_rect(Rect2i(x, 252, 16, 74), Color("#f4f1de"))
		_poly(img, [Vector2(x, 252), Vector2(x + 8, 236), Vector2(x + 16, 252)], Color("#f4f1de"))
	img.fill_rect(Rect2i(8, 272, 300, 12), Color("#e8e0cc"))
	img.fill_rect(Rect2i(8, 302, 300, 12), Color("#e8e0cc"))
	# Flower beds.
	var local := RandomNumberGenerator.new()
	local.seed = 1618
	var petal_cols := ["#e56b8c", "#ffd60a", "#9b5de5", "#ff8a3d", "#ffffff", "#4cc9f0"]
	for i in 34:
		var x := local.randf_range(24, 424)
		var y := local.randf_range(348, 430)
		_line(img, Vector2(x, y + 26), Vector2(x, y), 4, Color("#2e7a4e"))
		var c: Color = Color(petal_cols[i % petal_cols.size()])
		for j in 6:
			var a := float(j) * TAU / 6.0
			_disc(img, x + cos(a) * 11, y + sin(a) * 11, 9, c)
		_disc(img, x, y, 8, Color("#ffb703"))
	# Butterflies.
	for bp in [Vector2(120, 140), Vector2(250, 104)]:
		for side in [-1.0, 1.0]:
			_ellipse(img, bp.x + side * 20, bp.y - 8, 20, 14, Color("#9b5de5"))
			_ellipse(img, bp.x + side * 16, bp.y + 12, 15, 11, Color("#c77dff"))
		_ellipse(img, bp.x, bp.y, 6, 20, Color("#33334a"))

func draw_emblem(center: Vector2, r: float) -> void:
	# Four jigsaw pieces, one lifted away.
	draw_circle(center, r, Color("#2c4a85"))
	var s := r * 0.78
	var cols := [Color("#ff7a59"), Color("#ffd166"), Color("#4cc9f0"), Color("#8fce6a")]
	var offs := [Vector2(-0.42, -0.42), Vector2(0.42, -0.42), Vector2(-0.42, 0.42), Vector2(0.66, 0.62)]
	for i in 4:
		var c: Vector2 = center + Vector2(offs[i]) * r
		rr(Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), cols[i], r * 0.10, Color(1, 1, 1, 0.8), 2)
		draw_circle(c + Vector2(s * 0.5, 0), s * 0.17, cols[i])
		draw_arc(c + Vector2(s * 0.5, 0), s * 0.17, -PI * 0.5, PI * 0.5, 20, Color(1, 1, 1, 0.8), 2.5)
		draw_circle(c + Vector2(0, s * 0.5), s * 0.17, cols[i])
		draw_arc(c + Vector2(0, s * 0.5), s * 0.17, 0.0, PI, 20, Color(1, 1, 1, 0.8), 2.5)
	draw_circle(center + Vector2(-r * 0.42, -r * 0.50), r * 0.13, Color("#ffd60a"))
