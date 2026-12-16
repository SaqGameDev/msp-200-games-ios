extends "res://scripts/framework.gd"
# Hidden Objects Manor — search richly drawn manor rooms for the listed treasures.

const KIND_NAMES := ["Brass Key", "Candle", "Teapot", "Old Book", "Pocket Watch", "Ruby Gem",
	"Top Hat", "Umbrella", "Apple", "Lantern", "Butterfly", "Teacup", "Vase", "Mushroom",
	"Star Wand", "Scissors", "Feather", "Crown"]
const KIND_COLORS := ["#e8b93c", "#f4e3c1", "#4fa3a5", "#8e3b46", "#c9a227", "#d7263d",
	"#3b3f58", "#5b7fb8", "#d64541", "#f2a541", "#9b5de5", "#e8e3d9", "#52796f", "#c65d3b",
	"#ffd60a", "#b8c0cc", "#e9e4da", "#f4c542"]
const ROOMS := ["The Library", "The Kitchen", "The Garden Room", "The Study"]

var objects: Array = [] # {kind, pos, r, target, found, hue}
var time_left: float = 90.0
var found_count: int = 0
var target_count: int = 6
var hint_cd: float = 0.0
var hint_pos: Vector2 = Vector2.ZERO
var hint_t: float = 0.0
var wrong_pos: Vector2 = Vector2.ZERO
var wrong_t: float = 0.0
var ended: bool = false

func config() -> Dictionary:
	return {
		"title": "Hidden Objects Manor",
		"tagline": "Every room hides a treasure. Find them all!",
		"howto": "Tap each object named in the list at the bottom of the screen. Found objects sparkle and are ticked off.\n\nWrong taps cost 5 seconds. The HINT button rings one hidden object, but it needs time to recharge. Clear the list before the clock runs out — later rooms hide more objects among more clutter!",
		"seed": 14161, "sfx_base": 560.0,
		"music_notes": [293.7, 349.2, 440.0, 523.3, 440.0, 349.2],
		"palette": {"bg_top": Color("#2b1d3a"), "bg_bottom": Color("#17102a"), "accent": Color("#c98a3d"), "accent2": Color("#ffd97a"), "panel": Color("#33234d")},
		"over_demo": "The manor keeps its secrets... this time.",
	}

func scene_rect() -> Rect2:
	return Rect2(margin(), top_y() + 72.0 * S, W - 2.0 * margin(), H - top_y() - 196.0 * S)

func game_start() -> void:
	ended = false
	found_count = 0
	hint_cd = 0.0
	hint_t = 0.0
	wrong_t = 0.0
	target_count = mini(5 + level, 10)
	time_left = 75.0 + float(target_count) * 9.0
	_build_room()
	set_hint(ROOMS[(level - 1) % ROOMS.size()] + " — find " + str(target_count) + " objects!")

func _build_room() -> void:
	objects.clear()
	var sr := scene_rect()
	var local := RandomNumberGenerator.new()
	local.seed = 14161 + level * 977
	# Slot grid inside the scene so objects never pile on top of each other.
	var cols := 9
	var rows := 5
	var slots: Array = []
	for gy in rows:
		for gx in cols:
			slots.append(Vector2(sr.position.x + (float(gx) + 0.5) * sr.size.x / float(cols),
				sr.position.y + (float(gy) + 0.5) * sr.size.y / float(rows)))
	slots.shuffle()
	var decoys := mini(16 + level * 3, slots.size() - target_count)
	var kinds: Array = []
	for i in KIND_NAMES.size():
		kinds.append(i)
	kinds.shuffle()
	var total := target_count + decoys
	for i in total:
		var kind: int = int(kinds[i % kinds.size()])
		var jitter := Vector2(local.randf_range(-0.26, 0.26), local.randf_range(-0.26, 0.26))
		var cell := Vector2(sr.size.x / float(cols), sr.size.y / float(rows))
		objects.append({
			"kind": kind, "pos": Vector2(slots[i]) + jitter * cell,
			"r": local.randf_range(25.0, 33.0) * S,
			"target": i < target_count, "found": false,
			"hue": local.randf_range(-0.08, 0.08)})
	# Draw decoys first, targets last-but-blended; shuffle draw order a little.
	objects.shuffle()

func game_update(delta: float) -> void:
	if ended:
		return
	time_left -= delta
	hint_cd = maxf(0.0, hint_cd - delta)
	hint_t = maxf(0.0, hint_t - delta)
	wrong_t = maxf(0.0, wrong_t - delta)
	if time_left <= 0.0:
		time_left = 0.0
		ended = true
		finish_game(false, "Time's up in " + ROOMS[(level - 1) % ROOMS.size()] + ". You found " + str(found_count) + " of " + str(target_count) + " objects.")

func game_button(id: String) -> bool:
	if id == "hint" and state == State.PLAY and not ended:
		if hint_cd > 0.0:
			set_hint("Hint recharging... " + str(int(ceil(hint_cd))) + "s")
			play_sfx("hit", 0.8)
			return true
		var left: Array = objects.filter(func(o): return bool(o["target"]) and not bool(o["found"]))
		if left.is_empty():
			return true
		var pick: Dictionary = left[rng.randi() % left.size()]
		hint_pos = Vector2(pick["pos"])
		hint_t = 2.6
		hint_cd = 14.0
		add_score(-40)
		set_hint("Something glimmers over there...")
		play_sfx("coin", 1.2)
		return true
	return false

func game_press(pos: Vector2) -> void:
	if ended:
		return
	# Nearest object within reach wins the tap.
	var best_o: Dictionary = {}
	var best_d := 1e9
	for o in objects:
		if bool(o["found"]):
			continue
		var d := pos.distance_to(Vector2(o["pos"]))
		if d < float(o["r"]) * 1.45 and d < best_d:
			best_d = d
			best_o = o
	if best_o.is_empty():
		if scene_rect().has_point(pos):
			_wrong(pos)
		return
	if bool(best_o["target"]):
		best_o["found"] = true
		found_count += 1
		add_score(150)
		burst(Vector2(best_o["pos"]), col("accent2"), 20, 240.0)
		floater(Vector2(best_o["pos"]) + Vector2(0, -34.0 * S), "+150", col("accent2"))
		play_sfx("match", 1.0 + 0.05 * float(found_count))
		if found_count >= target_count:
			ended = true
			var bonus := int(time_left) * 10
			add_score(bonus)
			finish_game(true, ROOMS[(level - 1) % ROOMS.size()] + " cleared with " + str(int(time_left)) + "s to spare! Time bonus +" + str(bonus) + ".")
	else:
		_wrong(pos)

func _wrong(pos: Vector2) -> void:
	time_left = maxf(0.0, time_left - 5.0)
	add_score(-25)
	wrong_pos = pos
	wrong_t = 0.7
	add_shake(4.0)
	floater(pos + Vector2(0, -26.0 * S), "-5s", Color("#ff8a8a"))
	play_sfx("hit", 0.75)

func setup_demo() -> void:
	time_left = 68.0
	var marked := 0
	for o in objects:
		if bool(o["target"]) and marked < 2:
			o["found"] = true
			marked += 1
	found_count = marked
	score = 300
	# Ring a still-hidden target so the screenshot shows the hint in action.
	for o in objects:
		if bool(o["target"]) and not bool(o["found"]):
			hint_pos = Vector2(o["pos"])
			hint_t = 2.6
			break
	hint_cd = 9.0

# ---------- drawing ----------
func game_draw() -> void:
	hud("SCORE  " + str(score), "FOUND  " + str(found_count) + "/" + str(target_count))
	# Timer chip under the pause button side.
	var tcol := Color("#ff8a8a") if time_left < 15.0 else Color.WHITE
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 120.0 * S, 54.0 * S), "TIME  " + str(int(ceil(time_left))), 26.0)
	if time_left < 15.0:
		text_center(str(int(ceil(time_left))), Vector2(W - margin() - 104.0 * S, top_y() + 27.0 * S), 26.0 * S, tcol, 60.0 * S)
	_draw_room()
	for o in objects:
		_draw_object(o)
	if hint_t > 0.0:
		var pulse := 1.0 + 0.16 * sin(time * 7.0)
		draw_arc(hint_pos, 52.0 * S * pulse, 0.0, TAU, 48, Color(col("accent2"), clampf(hint_t, 0.0, 1.0)), 4.0 * S)
		draw_arc(hint_pos, 40.0 * S * pulse, 0.0, TAU, 48, Color(1, 1, 1, 0.7 * clampf(hint_t, 0.0, 1.0)), 2.5 * S)
	if wrong_t > 0.0:
		var a := clampf(wrong_t / 0.7, 0.0, 1.0)
		var r := 20.0 * S
		draw_line(wrong_pos + Vector2(-r, -r), wrong_pos + Vector2(r, r), Color(1, 0.35, 0.35, a), 5.0 * S)
		draw_line(wrong_pos + Vector2(r, -r), wrong_pos + Vector2(-r, r), Color(1, 0.35, 0.35, a), 5.0 * S)
	_draw_find_list()

func _draw_find_list() -> void:
	var y := H - 108.0 * S
	var list_w := W - 2.0 * margin() - 196.0 * S
	rr(Rect2(margin(), y, list_w, 88.0 * S), Color(0, 0, 0, 0.42), 18.0 * S, Color(1, 1, 1, 0.22), 1)
	text_left("FIND:", Vector2(margin() + 18.0 * S, y + 44.0 * S), 25.0 * S, col("accent2"))
	var targets: Array = objects.filter(func(o): return bool(o["target"]))
	var per_row := 5
	var x0 := margin() + 108.0 * S
	var cw := (list_w - 124.0 * S) / float(per_row)
	for i in targets.size():
		var o: Dictionary = targets[i]
		var cx := x0 + float(i % per_row) * cw
		var cy := y + (26.0 if i < per_row else 62.0) * S
		var found := bool(o["found"])
		var c := Color("#8fe388") if found else Color.WHITE
		if found:
			draw_line(Vector2(cx, cy), Vector2(cx + 7.0 * S, cy + 8.0 * S), c, 3.5 * S)
			draw_line(Vector2(cx + 7.0 * S, cy + 8.0 * S), Vector2(cx + 17.0 * S, cy - 9.0 * S), c, 3.5 * S)
		else:
			draw_arc(Vector2(cx + 8.0 * S, cy), 8.0 * S, 0.0, TAU, 24, Color(1, 1, 1, 0.55), 2.5 * S)
		text_left(KIND_NAMES[int(o["kind"])], Vector2(cx + 24.0 * S, cy), 23.0 * S, c)
	var hb := Rect2(W - margin() - 176.0 * S, y + 8.0 * S, 176.0 * S, 72.0 * S)
	var label := "HINT" if hint_cd <= 0.0 else "HINT " + str(int(ceil(hint_cd)))
	add_button("hint", hb, label, col("accent") if hint_cd <= 0.0 else Color(1, 1, 1, 0.16), Color.WHITE, 30.0)

func _room_palette() -> Array:
	match (level - 1) % ROOMS.size():
		1: return [Color("#4a3428"), Color("#6b4a33"), Color("#8a5a3b"), Color("#d9a05b")]
		2: return [Color("#24443a"), Color("#2f5d4c"), Color("#7a5a3b"), Color("#a8d08d")]
		3: return [Color("#2e3a5c"), Color("#3c4c78"), Color("#5a4632"), Color("#e8c87a")]
		_: return [Color("#4a2c3d"), Color("#5f3a4e"), Color("#6e4a2f"), Color("#e0b36a")]

func _draw_room() -> void:
	var sr := scene_rect()
	var pal := _room_palette()
	# Wall with vertical stripes, wainscot and plank floor.
	for i in 24:
		var c: Color = pal[0] if i % 2 == 0 else pal[1]
		draw_rect(Rect2(sr.position.x + sr.size.x * float(i) / 24.0, sr.position.y, sr.size.x / 24.0 + 1.0, sr.size.y * 0.78), c)
	draw_rect(Rect2(sr.position.x, sr.position.y + sr.size.y * 0.78, sr.size.x, sr.size.y * 0.22), Color("#4c3524"))
	for i in 9:
		var fy := sr.position.y + sr.size.y * (0.80 + 0.022 * float(i))
		draw_line(Vector2(sr.position.x, fy), Vector2(sr.position.x + sr.size.x, fy), Color(0, 0, 0, 0.25), 2.0 * S)
	draw_rect(Rect2(sr.position.x, sr.position.y + sr.size.y * 0.74, sr.size.x, sr.size.y * 0.045), pal[2])
	# Rug.
	var rug := Rect2(sr.position.x + sr.size.x * 0.30, sr.position.y + sr.size.y * 0.84, sr.size.x * 0.42, sr.size.y * 0.13)
	rr(rug, Color("#7a3049"), 14.0 * S, Color("#c98a3d"), 3)
	rr(rug.grow(-10.0 * S), Color("#8e3b57"), 10.0 * S, Color(1, 1, 1, 0.25), 2)
	_draw_window(sr, pal)
	_draw_shelf(sr, pal)
	_draw_fireplace(sr, pal)
	_draw_sofa(sr, pal)
	_draw_paintings(sr, pal)
	_draw_lamp(sr, pal)
	# Room name plaque.
	chip(Rect2(sr.position.x + 14.0 * S, sr.position.y + 12.0 * S, 252.0 * S, 44.0 * S), ROOMS[(level - 1) % ROOMS.size()], 24.0)
	rr(sr, Color(0, 0, 0, 0), 10.0 * S, Color(1, 1, 1, 0.30), 2)

func _draw_window(sr: Rect2, pal: Array) -> void:
	var w := Rect2(sr.position.x + sr.size.x * 0.40, sr.position.y + sr.size.y * 0.06, sr.size.x * 0.17, sr.size.y * 0.52)
	rr(w.grow(8.0 * S), pal[2], 8.0 * S)
	rr(w, Color("#1d2b52"), 6.0 * S)
	var local := RandomNumberGenerator.new()
	local.seed = 777
	for i in 26:
		var p := w.position + Vector2(local.randf() * w.size.x, local.randf() * w.size.y)
		draw_circle(p, local.randf_range(1.2, 2.6) * S, Color(1, 1, 1, 0.8))
	draw_circle(w.position + Vector2(w.size.x * 0.72, w.size.y * 0.24), 24.0 * S, Color("#f4ead2"))
	draw_circle(w.position + Vector2(w.size.x * 0.72 - 11.0 * S, w.size.y * 0.24 - 6.0 * S), 20.0 * S, Color("#1d2b52"))
	draw_line(w.position + Vector2(w.size.x / 2.0, 0), w.position + Vector2(w.size.x / 2.0, w.size.y), pal[2], 6.0 * S)
	draw_line(w.position + Vector2(0, w.size.y / 2.0), w.position + Vector2(w.size.x, w.size.y / 2.0), pal[2], 6.0 * S)
	# Curtains.
	for side in [-1.0, 1.0]:
		var cx := w.position.x + (0.0 if side < 0.0 else w.size.x)
		var pts := PackedVector2Array([Vector2(cx, w.position.y - 6.0 * S),
			Vector2(cx + side * 34.0 * S, w.position.y - 6.0 * S),
			Vector2(cx + side * 20.0 * S, w.position.y + w.size.y * 0.55),
			Vector2(cx + side * 30.0 * S, w.position.y + w.size.y + 8.0 * S),
			Vector2(cx, w.position.y + w.size.y + 8.0 * S)])
		draw_colored_polygon(pts, Color("#7a3049"))

func _draw_shelf(sr: Rect2, pal: Array) -> void:
	var sh := Rect2(sr.position.x + sr.size.x * 0.025, sr.position.y + sr.size.y * 0.10, sr.size.x * 0.20, sr.size.y * 0.66)
	rr(sh, pal[2], 6.0 * S, Color(0, 0, 0, 0.35), 2)
	var local := RandomNumberGenerator.new()
	local.seed = 4242 + level
	var book_cols := ["#8e3b46", "#2e6f73", "#c98a3d", "#4a5d9e", "#6b8e4e", "#9b5de5", "#d9d2c4"]
	for row in 4:
		var sy := sh.position.y + sh.size.y * (0.06 + 0.24 * float(row))
		var bx := sh.position.x + 12.0 * S
		while bx < sh.position.x + sh.size.x - 26.0 * S:
			var bw := local.randf_range(13.0, 22.0) * S
			var bh := sh.size.y * local.randf_range(0.15, 0.19)
			rr(Rect2(bx, sy + sh.size.y * 0.19 - bh, bw, bh), Color(book_cols[local.randi() % book_cols.size()]), 2.0 * S)
			bx += bw + 3.0 * S
		draw_rect(Rect2(sh.position.x + 6.0 * S, sy + sh.size.y * 0.19, sh.size.x - 12.0 * S, 7.0 * S), Color(0, 0, 0, 0.30))

func _draw_fireplace(sr: Rect2, pal: Array) -> void:
	var fp := Rect2(sr.position.x + sr.size.x * 0.80, sr.position.y + sr.size.y * 0.34, sr.size.x * 0.175, sr.size.y * 0.44)
	rr(fp, Color("#6e4a4a"), 6.0 * S, Color(0, 0, 0, 0.3), 2)
	for row in 5:
		for col_i in 4:
			var bx := fp.position.x + fp.size.x * (0.04 + 0.24 * float(col_i)) + (fp.size.x * 0.10 if row % 2 == 1 else 0.0)
			rr(Rect2(bx, fp.position.y + fp.size.y * (0.05 + 0.19 * float(row)), fp.size.x * 0.20, fp.size.y * 0.14), Color("#7d5555"), 3.0 * S)
	rr(Rect2(fp.position.x - 10.0 * S, fp.position.y - 14.0 * S, fp.size.x + 20.0 * S, 18.0 * S), pal[2], 5.0 * S)
	var mouth := Rect2(fp.position.x + fp.size.x * 0.20, fp.position.y + fp.size.y * 0.34, fp.size.x * 0.60, fp.size.y * 0.62)
	rr(mouth, Color("#241418"), 40.0 * S)
	var flick := 1.0 + 0.10 * sin(time * 9.0) + 0.05 * sin(time * 23.0)
	for i in 3:
		var fx := mouth.position.x + mouth.size.x * (0.30 + 0.20 * float(i))
		var fh := mouth.size.y * (0.52 - 0.10 * absf(float(i) - 1.0)) * flick
		var pts := PackedVector2Array([Vector2(fx - 16.0 * S, mouth.position.y + mouth.size.y * 0.92),
			Vector2(fx, mouth.position.y + mouth.size.y * 0.92 - fh),
			Vector2(fx + 16.0 * S, mouth.position.y + mouth.size.y * 0.92)])
		draw_colored_polygon(pts, Color("#f27d2e", 0.92))
		draw_colored_polygon(PackedVector2Array([pts[0] * 0.4 + pts[1] * 0.6 + Vector2(0, 12.0 * S),
			pts[1] + Vector2(0, 16.0 * S), pts[2] * 0.4 + pts[1] * 0.6 + Vector2(0, 12.0 * S)]), Color("#ffd60a", 0.95))
	draw_circle(fp.get_center() + Vector2(0, fp.size.y * 0.10), fp.size.x * 0.55, Color(1.0, 0.62, 0.25, 0.10))

func _draw_sofa(sr: Rect2, pal: Array) -> void:
	var sf := Rect2(sr.position.x + sr.size.x * 0.30, sr.position.y + sr.size.y * 0.60, sr.size.x * 0.34, sr.size.y * 0.20)
	rr(Rect2(sf.position.x, sf.position.y - sf.size.y * 0.34, sf.size.x, sf.size.y * 0.62), Color("#5b4a7a"), 26.0 * S)
	rr(sf, Color("#6b5890"), 22.0 * S)
	for i in 3:
		rr(Rect2(sf.position.x + sf.size.x * (0.05 + 0.32 * float(i)), sf.position.y + sf.size.y * 0.10, sf.size.x * 0.28, sf.size.y * 0.72), Color("#7a66a3"), 16.0 * S, Color(0, 0, 0, 0.18), 1)
	for side in [0.0, 1.0]:
		rr(Rect2(sf.position.x + side * (sf.size.x - 44.0 * S), sf.position.y - sf.size.y * 0.30, 44.0 * S, sf.size.y * 1.05), Color("#52406e"), 18.0 * S)
	rr(Rect2(sf.position.x + sf.size.x * 0.10, sf.position.y - sf.size.y * 0.18, 52.0 * S, 44.0 * S), pal[3], 12.0 * S)
	rr(Rect2(sf.position.x + sf.size.x * 0.76, sf.position.y - sf.size.y * 0.18, 52.0 * S, 44.0 * S), Color("#c65d7b"), 12.0 * S)

func _draw_paintings(sr: Rect2, pal: Array) -> void:
	var spots := [Vector2(0.63, 0.08), Vector2(0.72, 0.30), Vector2(0.255, 0.14)]
	for i in spots.size():
		var p: Vector2 = sr.position + Vector2(spots[i].x * sr.size.x, spots[i].y * sr.size.y)
		var sz := Vector2(sr.size.x * 0.075, sr.size.y * (0.20 if i != 1 else 0.16))
		rr(Rect2(p, sz), Color("#c98a3d"), 4.0 * S)
		rr(Rect2(p + Vector2(7, 7) * S, sz - Vector2(14, 14) * S), [Color("#87b5d6"), Color("#d6a087"), Color("#9ec49a")][i], 3.0 * S)
		var inner := Rect2(p + Vector2(7, 7) * S, sz - Vector2(14, 14) * S)
		draw_circle(inner.position + Vector2(inner.size.x * 0.72, inner.size.y * 0.30), 11.0 * S, Color("#fff3c4"))
		draw_colored_polygon(PackedVector2Array([inner.position + Vector2(0, inner.size.y),
			inner.position + Vector2(inner.size.x * 0.45, inner.size.y * 0.42),
			inner.position + Vector2(inner.size.x * 0.75, inner.size.y)]), Color(0.25, 0.38, 0.30, 0.85))
		draw_colored_polygon(PackedVector2Array([inner.position + Vector2(inner.size.x * 0.40, inner.size.y),
			inner.position + Vector2(inner.size.x * 0.78, inner.size.y * 0.52),
			inner.position + Vector2(inner.size.x, inner.size.y)]), Color(0.18, 0.30, 0.24, 0.9))

func _draw_lamp(sr: Rect2, pal: Array) -> void:
	var base := sr.position + Vector2(sr.size.x * 0.685, sr.size.y * 0.78)
	draw_circle(base + Vector2(0, -sr.size.y * 0.30), 86.0 * S, Color(1.0, 0.85, 0.5, 0.13))
	draw_line(base, base + Vector2(0, -sr.size.y * 0.34), Color("#3a2c22"), 7.0 * S)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-42.0 * S, -sr.size.y * 0.24),
		base + Vector2(-24.0 * S, -sr.size.y * 0.40), base + Vector2(24.0 * S, -sr.size.y * 0.40),
		base + Vector2(42.0 * S, -sr.size.y * 0.24)]), Color("#f2c572"))
	draw_line(base + Vector2(-30.0 * S, 0), base + Vector2(30.0 * S, 0), Color("#3a2c22"), 8.0 * S)
	# Potted plant beside the sofa.
	var pot := sr.position + Vector2(sr.size.x * 0.255, sr.size.y * 0.70)
	for i in 7:
		var a := -PI / 2.0 + (float(i) - 3.0) * 0.34
		var tip := pot + Vector2(cos(a), sin(a)) * 74.0 * S
		draw_line(pot + Vector2(0, -8.0 * S), tip, Color("#3f7a4e"), 6.0 * S)
		draw_circle(tip, 13.0 * S, Color("#57a05e"))
	draw_colored_polygon(PackedVector2Array([pot + Vector2(-30.0 * S, 0), pot + Vector2(30.0 * S, 0),
		pot + Vector2(21.0 * S, 52.0 * S), pot + Vector2(-21.0 * S, 52.0 * S)]), Color("#b85c38"))

func _draw_object(o: Dictionary) -> void:
	var p: Vector2 = o["pos"]
	var r: float = o["r"]
	var c := Color(KIND_COLORS[int(o["kind"])])
	c = c.lerp(Color(0.45, 0.38, 0.34), 0.22) # blend into the room a little
	if bool(o["found"]):
		draw_arc(p, r * 1.18, 0.0, TAU, 40, Color("#8fe388"), 4.0 * S)
		c.a = 0.55
	draw_circle(p + Vector2(3.0 * S, r * 0.82), r * 0.62, Color(0, 0, 0, 0.20))
	match int(o["kind"]):
		0: # brass key
			draw_arc(p + Vector2(-r * 0.45, -r * 0.30), r * 0.34, 0.0, TAU, 28, c, 6.0 * S)
			draw_line(p + Vector2(-r * 0.22, -r * 0.08), p + Vector2(r * 0.75, r * 0.70), c, 7.0 * S)
			draw_line(p + Vector2(r * 0.42, r * 0.38), p + Vector2(r * 0.72, r * 0.20), c, 6.0 * S)
			draw_line(p + Vector2(r * 0.66, r * 0.60), p + Vector2(r * 0.95, r * 0.42), c, 6.0 * S)
		1: # candle
			rr(Rect2(p + Vector2(-r * 0.30, -r * 0.25), Vector2(r * 0.60, r * 1.05)), c, 5.0 * S)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.17, -r * 0.34),
				p + Vector2(0, -r * 0.95), p + Vector2(r * 0.17, -r * 0.34)]), Color("#ffb703"))
			draw_circle(p + Vector2(0, -r * 0.55), r * 0.55, Color(1.0, 0.75, 0.3, 0.16))
		2: # teapot
			draw_circle(p + Vector2(0, r * 0.18), r * 0.62, c)
			draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.45, -r * 0.05),
				p + Vector2(r * 1.0, -r * 0.55), p + Vector2(r * 0.62, r * 0.30)]), c)
			draw_arc(p + Vector2(-r * 0.68, r * 0.10), r * 0.34, PI * 0.5, PI * 1.5, 24, c, 6.0 * S)
			draw_circle(p + Vector2(0, -r * 0.48), r * 0.16, c.darkened(0.25))
		3: # old book
			rr(Rect2(p + Vector2(-r * 0.55, -r * 0.75), Vector2(r * 1.10, r * 1.50)), c, 4.0 * S, Color(0, 0, 0, 0.3), 1)
			rr(Rect2(p + Vector2(-r * 0.38, -r * 0.58), Vector2(r * 0.76, r * 1.16)), Color(1, 1, 1, 0.20), 3.0 * S)
			draw_line(p + Vector2(-r * 0.55, 0), p + Vector2(r * 0.55, 0), Color("#e8c87a"), 4.0 * S)
		4: # pocket watch
			draw_arc(p + Vector2(0, -r * 0.78), r * 0.22, 0.0, TAU, 24, c, 5.0 * S)
			draw_circle(p + Vector2(0, r * 0.12), r * 0.66, c)
			draw_circle(p + Vector2(0, r * 0.12), r * 0.52, Color("#f6efdd"))
			draw_line(p + Vector2(0, r * 0.12), p + Vector2(0, -r * 0.28), Color("#333"), 4.0 * S)
			draw_line(p + Vector2(0, r * 0.12), p + Vector2(r * 0.34, r * 0.26), Color("#333"), 4.0 * S)
		5: # ruby gem
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.65, -r * 0.30),
				p + Vector2(-r * 0.30, -r * 0.70), p + Vector2(r * 0.30, -r * 0.70),
				p + Vector2(r * 0.65, -r * 0.30), p + Vector2(0, r * 0.80)]), c)
			draw_line(p + Vector2(-r * 0.65, -r * 0.30), p + Vector2(r * 0.65, -r * 0.30), Color(1, 1, 1, 0.65), 3.0 * S)
			draw_line(p + Vector2(-r * 0.30, -r * 0.70), p + Vector2(0, r * 0.80), Color(1, 1, 1, 0.4), 3.0 * S)
		6: # top hat
			rr(Rect2(p + Vector2(-r * 0.48, -r * 0.85), Vector2(r * 0.96, r * 1.15)), c, 5.0 * S)
			rr(Rect2(p + Vector2(-r * 0.48, r * 0.02), Vector2(r * 0.96, r * 0.28)), Color("#c0392b"), 3.0 * S)
			rr(Rect2(p + Vector2(-r * 0.88, r * 0.30), Vector2(r * 1.76, r * 0.22)), c.darkened(0.15), 8.0 * S)
		7: # umbrella
			draw_arc(p + Vector2(0, r * 0.05), r * 0.85, PI, TAU, 32, c, r * 0.62)
			draw_line(p + Vector2(0, -r * 0.80), p + Vector2(0, r * 0.75), Color("#5a4632"), 5.0 * S)
			draw_arc(p + Vector2(r * 0.20, r * 0.75), r * 0.20, 0.0, PI, 20, Color("#5a4632"), 5.0 * S)
		8: # apple
			draw_circle(p + Vector2(-r * 0.28, r * 0.18), r * 0.50, c)
			draw_circle(p + Vector2(r * 0.28, r * 0.18), r * 0.50, c)
			draw_line(p + Vector2(0, -r * 0.20), p + Vector2(r * 0.10, -r * 0.62), Color("#5a4632"), 5.0 * S)
			draw_circle(p + Vector2(r * 0.38, -r * 0.55), r * 0.26, Color("#57a05e"))
			draw_circle(p + Vector2(-r * 0.34, -r * 0.05), r * 0.16, Color(1, 1, 1, 0.45))
		9: # lantern
			rr(Rect2(p + Vector2(-r * 0.42, -r * 0.45), Vector2(r * 0.84, r * 1.15)), Color("#3b3f58"), 6.0 * S)
			rr(Rect2(p + Vector2(-r * 0.30, -r * 0.32), Vector2(r * 0.60, r * 0.88)), Color("#ffd97a"), 5.0 * S)
			draw_arc(p + Vector2(0, -r * 0.45), r * 0.30, PI, TAU, 24, Color("#3b3f58"), 5.0 * S)
			draw_circle(p, r * 0.75, Color(1.0, 0.82, 0.4, 0.14))
		10: # butterfly
			for side in [-1.0, 1.0]:
				draw_circle(p + Vector2(side * r * 0.45, -r * 0.28), r * 0.42, c)
				draw_circle(p + Vector2(side * r * 0.40, r * 0.35), r * 0.34, c.lightened(0.25))
				draw_circle(p + Vector2(side * r * 0.45, -r * 0.28), r * 0.15, Color(1, 1, 1, 0.7))
			rr(Rect2(p + Vector2(-r * 0.11, -r * 0.55), Vector2(r * 0.22, r * 1.15)), Color("#33334a"), 8.0 * S)
		11: # teacup
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.62, -r * 0.35),
				p + Vector2(r * 0.62, -r * 0.35), p + Vector2(r * 0.42, r * 0.42),
				p + Vector2(-r * 0.42, r * 0.42)]), c)
			draw_arc(p + Vector2(r * 0.72, 0), r * 0.28, -PI * 0.5, PI * 0.5, 24, c.darkened(0.2), 5.0 * S)
			rr(Rect2(p + Vector2(-r * 0.72, r * 0.55), Vector2(r * 1.44, r * 0.16)), c.darkened(0.12), 6.0 * S)
			draw_line(p + Vector2(-r * 0.25, -r * 0.62), p + Vector2(-r * 0.10, -r * 0.90), Color(1, 1, 1, 0.65), 4.0 * S)
			draw_line(p + Vector2(r * 0.22, -r * 0.62), p + Vector2(r * 0.36, -r * 0.90), Color(1, 1, 1, 0.65), 4.0 * S)
		12: # vase with flowers
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.28, -r * 0.10),
				p + Vector2(r * 0.28, -r * 0.10), p + Vector2(r * 0.52, r * 0.45),
				p + Vector2(r * 0.34, r * 0.85), p + Vector2(-r * 0.34, r * 0.85),
				p + Vector2(-r * 0.52, r * 0.45)]), c)
			for i in 3:
				var fp := p + Vector2((float(i) - 1.0) * r * 0.42, -r * (0.55 + 0.16 * (1.0 - absf(float(i) - 1.0))))
				draw_line(p + Vector2(0, -r * 0.05), fp, Color("#3f7a4e"), 4.0 * S)
				draw_circle(fp, r * 0.24, [Color("#e56b8c"), Color("#f2c572"), Color("#c65d7b")][i])
		13: # mushroom
			rr(Rect2(p + Vector2(-r * 0.26, -r * 0.05), Vector2(r * 0.52, r * 0.80)), Color("#f0e6d2"), 8.0 * S)
			draw_arc(p + Vector2(0, r * 0.02), r * 0.78, PI, TAU, 32, c, r * 0.66)
			for off in [Vector2(-0.42, -0.38), Vector2(0.05, -0.58), Vector2(0.45, -0.30)]:
				draw_circle(p + off * r, r * 0.13, Color(1, 1, 1, 0.85))
		14: # star wand
			draw_line(p + Vector2(-r * 0.55, r * 0.85), p + Vector2(r * 0.28, -r * 0.28), Color("#8a5a3b"), 6.0 * S)
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + float(i) * PI / 5.0
				var rad := r * (0.52 if i % 2 == 0 else 0.24)
				pts.append(p + Vector2(r * 0.38, -r * 0.42) + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, c)
		15: # scissors
			draw_line(p + Vector2(-r * 0.55, -r * 0.80), p + Vector2(r * 0.42, r * 0.42), c, 6.0 * S)
			draw_line(p + Vector2(r * 0.55, -r * 0.80), p + Vector2(-r * 0.42, r * 0.42), c.darkened(0.15), 6.0 * S)
			draw_arc(p + Vector2(-r * 0.52, r * 0.68), r * 0.24, 0.0, TAU, 24, Color("#c0392b"), 6.0 * S)
			draw_arc(p + Vector2(r * 0.52, r * 0.68), r * 0.24, 0.0, TAU, 24, Color("#c0392b"), 6.0 * S)
			draw_circle(p, r * 0.11, Color("#555"))
		16: # feather
			var pts := PackedVector2Array()
			for i in 13:
				var t := float(i) / 12.0
				pts.append(p + Vector2(lerpf(-r * 0.55, r * 0.55, t) - sin(t * PI) * r * 0.42, lerpf(r * 0.80, -r * 0.85, t)))
			for i in range(12, -1, -1):
				var t := float(i) / 12.0
				pts.append(p + Vector2(lerpf(-r * 0.55, r * 0.55, t) + sin(t * PI) * r * 0.30, lerpf(r * 0.80, -r * 0.85, t)))
			draw_colored_polygon(pts, c)
			draw_line(p + Vector2(-r * 0.55, r * 0.80), p + Vector2(r * 0.55, -r * 0.85), Color("#b8ab90"), 4.0 * S)
		_: # crown
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.80, r * 0.55),
				p + Vector2(-r * 0.80, -r * 0.35), p + Vector2(-r * 0.40, r * 0.05),
				p + Vector2(0, -r * 0.70), p + Vector2(r * 0.40, r * 0.05),
				p + Vector2(r * 0.80, -r * 0.35), p + Vector2(r * 0.80, r * 0.55)]), c)
			for i in 3:
				draw_circle(p + Vector2((float(i) - 1.0) * r * 0.42, r * 0.30), r * 0.13,
					[Color("#d7263d"), Color("#2e9e6b"), Color("#3b6fd4")][i])

func draw_emblem(center: Vector2, r: float) -> void:
	# Manor house with a magnifying glass.
	draw_circle(center, r, Color("#33234d"))
	var hw := r * 1.15
	var base := center.y + r * 0.62
	rr(Rect2(center.x - hw / 2.0, center.y - r * 0.18, hw, r * 0.80), Color("#5f3a4e"), r * 0.06)
	draw_colored_polygon(PackedVector2Array([Vector2(center.x - hw * 0.60, center.y - r * 0.16),
		Vector2(center.x, center.y - r * 0.78), Vector2(center.x + hw * 0.60, center.y - r * 0.16)]), Color("#3b2440"))
	rr(Rect2(center.x + hw * 0.28, center.y - r * 0.72, r * 0.20, r * 0.42), Color("#4a2c3d"), r * 0.04)
	for i in 3:
		for j in 2:
			var wp := Vector2(center.x + (float(i) - 1.0) * hw * 0.30, center.y + r * (0.02 + 0.34 * float(j)))
			rr(Rect2(wp - Vector2(r * 0.11, r * 0.13), Vector2(r * 0.22, r * 0.26)), Color("#ffd97a"), r * 0.03)
	rr(Rect2(center.x - r * 0.14, base - r * 0.42, r * 0.28, r * 0.42), Color("#3b2440"), r * 0.10)
	var gp := center + Vector2(r * 0.52, r * 0.42)
	draw_line(gp + Vector2(r * 0.30, r * 0.30), gp + Vector2(r * 0.62, r * 0.62), Color("#8a5a3b"), r * 0.16)
	draw_circle(gp, r * 0.40, Color(0.75, 0.90, 1.0, 0.35))
	draw_arc(gp, r * 0.40, 0.0, TAU, 48, Color("#e8b93c"), r * 0.09)
	draw_arc(gp, r * 0.28, PI * 1.05, PI * 1.55, 24, Color(1, 1, 1, 0.85), r * 0.06)
