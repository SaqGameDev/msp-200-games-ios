extends "res://scripts/framework.gd"
# Melon Slice Master — swipe-slice flying fruit, combos, chili bombs, timer.

var fruits: Array = [] # {p,v,kind,r,rot,vr,sliced}
var halves: Array = []
var blade: Array = [] # {p,t}
var spawn_timer: float = 0.0
var time_left: float = 60.0
var lives: int = 3
var combo_count: int = 0
var combo_timer: float = 0.0
var slicing: bool = false
var last_blade := Vector2.ZERO

const KINDS := {
	"melon": {"skin": Color("#1e9e4a"), "flesh": Color("#ff4d6d"), "r": 62.0, "pts": 10},
	"orange": {"skin": Color("#ff8a00"), "flesh": Color("#ffb347"), "r": 48.0, "pts": 10},
	"apple": {"skin": Color("#e63946"), "flesh": Color("#fff3d6"), "r": 46.0, "pts": 10},
	"kiwi": {"skin": Color("#7a5c2e"), "flesh": Color("#8ee63d"), "r": 42.0, "pts": 15},
	"lemon": {"skin": Color("#ffd60a"), "flesh": Color("#fff7ae"), "r": 44.0, "pts": 15},
	"chili": {"skin": Color("#c1121f"), "flesh": Color("#ff5a3c"), "r": 40.0, "pts": 0},
}

func config() -> Dictionary:
	return {
		"title": "Melon Slice Master",
		"tagline": "Slice the fruit storm — just dodge the chilis!",
		"howto": "Swipe your finger through flying fruit to slice it.\n\nSlice several in one swipe for combo bonuses. Never slice a red chili bomb, and don't let fruit fall — 3 misses end the run. Beat the 60-second clock!",
		"seed": 303, "sfx_base": 700.0,
		"music_notes": [329.6, 392.0, 493.9, 659.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#2b1055"), "bg_bottom": Color("#7597de"), "accent": Color("#ff4d6d"), "accent2": Color("#ffd60a"), "panel": Color("#341a63")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_fruit(c + Vector2(-r * 0.12, r * 0.05), r * 0.78, "melon", -0.4)
	draw_line(c + Vector2(-r * 0.95, r * 0.85), c + Vector2(r * 0.95, -r * 0.9), Color.WHITE, r * 0.09)
	draw_line(c + Vector2(-r * 0.95, r * 0.85), c + Vector2(r * 0.95, -r * 0.9), Color(0.7, 0.95, 1, 0.5), r * 0.2)

func _draw_fruit(c: Vector2, r: float, kind: String, rot: float) -> void:
	var d: Dictionary = KINDS[kind]
	draw_set_transform(c, rot, Vector2.ONE)
	if kind == "chili":
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			var ang := lerpf(-0.4, 2.4, t)
			var rad := r * (0.25 + 0.75 * sin(t * PI))
			pts.append(Vector2(cos(ang), sin(ang)) * rad + Vector2(0, t * r * 0.6))
		draw_polyline(pts, Color(d["skin"]), r * 0.42)
		draw_circle(Vector2(r * 0.55, -r * 0.72), r * 0.22, Color("#2e9e4f"))
		# warning spark
		draw_circle(Vector2(-r * 0.1, -r * 0.95), r * 0.13, Color("#ffd60a"))
	elif kind == "melon":
		draw_circle(Vector2.ZERO, r, Color(d["skin"]))
		for i in 3:
			draw_arc(Vector2.ZERO, r * (0.82 - i * 0.27), -1.25, 1.25, 24, Color("#146c33"), r * 0.09)
			draw_arc(Vector2.ZERO, r * (0.82 - i * 0.27), PI - 1.25, PI + 1.25, 24, Color("#146c33"), r * 0.09)
		draw_circle(Vector2(-r * 0.34, -r * 0.4), r * 0.2, Color(1, 1, 1, 0.35))
	else:
		draw_circle(Vector2.ZERO, r, Color(d["skin"]))
		draw_circle(Vector2(-r * 0.34, -r * 0.38), r * 0.22, Color(1, 1, 1, 0.4))
		# leaf + stem
		draw_line(Vector2(0, -r * 0.92), Vector2(r * 0.14, -r * 1.18), Color("#6b4226"), r * 0.1)
		var leaf := PackedVector2Array([Vector2(r * 0.12, -r * 1.14), Vector2(r * 0.62, -r * 1.3), Vector2(r * 0.5, -r * 0.88)])
		draw_colored_polygon(leaf, Color("#2e9e4f"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	fruits.clear()
	halves.clear()
	blade.clear()
	time_left = 60.0
	lives = 3
	spawn_timer = 0.4
	combo_count = 0
	set_hint("Swipe to slice!  Avoid red chilis")

func _spawn() -> void:
	var speed_up := 1.0 + (60.0 - time_left) / 90.0
	var count := rng.randi_range(1, 3 if time_left < 35.0 else 2)
	for i in count:
		var kind: String = ["melon", "orange", "apple", "kiwi", "lemon"][rng.randi_range(0, 4)]
		if rng.randf() < 0.16:
			kind = "chili"
		var x := rng.randf_range(W * 0.16, W * 0.84)
		fruits.append({
			"p": Vector2(x, H + 80.0 * S),
			"v": Vector2(rng.randf_range(-190.0, 190.0) * S + (W / 2.0 - x) * 0.35, -rng.randf_range(1180.0, 1420.0) * S * speed_up),
			"kind": kind, "r": float(KINDS[kind]["r"]) * S,
			"rot": rng.randf_range(0.0, TAU), "vr": rng.randf_range(-2.4, 2.4), "sliced": false,
		})

func game_press(pos: Vector2) -> void:
	slicing = true
	last_blade = pos
	blade.append({"p": pos, "t": 0.0})

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if not slicing:
		slicing = true
		last_blade = pos
	blade.append({"p": pos, "t": 0.0})
	if blade.size() > 22:
		blade.pop_front()
	_slice_segment(last_blade, pos)
	last_blade = pos

func game_release(_pos: Vector2) -> void:
	slicing = false
	_end_combo()

func _slice_segment(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 14.0 * S:
		return
	for f in fruits:
		if f["sliced"]:
			continue
		var p: Vector2 = f["p"]
		# distance point-to-segment
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
		if p.distance_to(a + ab * t) < float(f["r"]) * 0.95:
			_slice_fruit(f, (b - a).normalized())

func _slice_fruit(f: Dictionary, dir: Vector2) -> void:
	f["sliced"] = true
	var kind: String = f["kind"]
	var p: Vector2 = f["p"]
	if kind == "chili":
		lives -= 1
		combo_count = 0
		add_shake(14.0)
		play_sfx("explode")
		burst(p, Color("#ff5a3c"), 26, 380.0)
		floater(p, "CHILI! -1 LIFE", Color("#ff8a7a"))
		if lives <= 0:
			finish_game(false, "Too many chili bombs! The fruit storm wins.")
		return
	combo_count += 1
	combo_timer = 0.45
	var pts := int(KINDS[kind]["pts"])
	add_score(pts)
	play_sfx("splash", rng.randf_range(0.95, 1.2))
	burst(p, Color(KINDS[kind]["flesh"]), 16, 300.0)
	floater(p, "+" + str(pts), Color(KINDS[kind]["flesh"]))
	var perp := Vector2(-dir.y, dir.x)
	for side in [-1.0, 1.0]:
		halves.append({"p": p, "v": Vector2(f["v"]) * 0.55 + perp * side * 190.0 * S, "kind": kind, "r": float(f["r"]), "rot": float(f["rot"]), "vr": side * 5.0, "side": side})

func _end_combo() -> void:
	if combo_count >= 3:
		var bonus := (combo_count - 2) * 15
		add_score(bonus)
		floater(Vector2(W / 2.0, H * 0.34), "COMBO x" + str(combo_count) + "  +" + str(bonus), col("accent2"))
		play_sfx("coin", 1.2)
	combo_count = 0

func game_update(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		finish_game(true, "Time! You sliced your way to " + str(score) + " points.", "Fruit Storm Cleared!")
		return
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn()
		spawn_timer = rng.randf_range(0.75, 1.25) * clampf(time_left / 60.0 + 0.45, 0.55, 1.1)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0 and not slicing:
			_end_combo()
	for f in fruits:
		f["v"] = Vector2(f["v"]) + Vector2(0, 1250.0 * S) * delta
		f["p"] = Vector2(f["p"]) + Vector2(f["v"]) * delta
		f["rot"] = float(f["rot"]) + float(f["vr"]) * delta
		if not f["sliced"] and Vector2(f["p"]).y > H + 90.0 * S and Vector2(f["v"]).y > 0.0 and f["kind"] != "chili":
			f["sliced"] = true # consumed as a miss
			lives -= 1
			play_sfx("lose", 1.4)
			floater(Vector2(Vector2(f["p"]).x, H - 130.0 * S), "MISS!", Color("#ff8a7a"))
			if lives <= 0:
				finish_game(false, "Three fruits hit the floor. Sharpen that blade and retry!")
				return
	fruits = fruits.filter(func(f): return Vector2(f["p"]).y < H + 160.0 * S and not (f["sliced"] and Vector2(f["v"]).y > 0.0))
	for h in halves:
		h["v"] = Vector2(h["v"]) + Vector2(0, 1250.0 * S) * delta
		h["p"] = Vector2(h["p"]) + Vector2(h["v"]) * delta
		h["rot"] = float(h["rot"]) + float(h["vr"]) * delta
	halves = halves.filter(func(h): return Vector2(h["p"]).y < H + 160.0 * S)
	for b in blade:
		b["t"] = float(b["t"]) + delta
	blade = blade.filter(func(b): return float(b["t"]) < 0.16)

func setup_demo() -> void:
	score = 420
	time_left = 38.0
	lives = 3
	var kinds := ["melon", "orange", "kiwi", "apple", "lemon", "chili"]
	var poss := [Vector2(0.30, 0.34), Vector2(0.62, 0.26), Vector2(0.78, 0.48), Vector2(0.22, 0.58), Vector2(0.52, 0.62), Vector2(0.84, 0.66)]
	for i in kinds.size():
		fruits.append({"p": Vector2(W * poss[i].x, H * poss[i].y), "v": Vector2(60, -300) * S, "kind": kinds[i], "r": float(KINDS[kinds[i]]["r"]) * S, "rot": float(i) * 0.7, "vr": 1.0, "sliced": false})
	halves.append({"p": Vector2(W * 0.44, H * 0.44), "v": Vector2(-120, -80) * S, "kind": "melon", "r": 62.0 * S, "rot": 0.6, "vr": 3.0, "side": -1.0})
	halves.append({"p": Vector2(W * 0.56, H * 0.46), "v": Vector2(120, -60) * S, "kind": "melon", "r": 62.0 * S, "rot": 0.9, "vr": -3.0, "side": 1.0})
	for i in 9:
		var t := float(i) / 8.0
		blade.append({"p": Vector2(lerpf(W * 0.16, W * 0.82, t), lerpf(H * 0.68, H * 0.30, t)), "t": -0.55 + float(8 - i) * 0.012})

func game_draw() -> void:
	# dojo backdrop: bamboo silhouettes + sun disc
	draw_circle(Vector2(W * 0.5, H * 0.30), 150.0 * S, Color(1, 0.75, 0.5, 0.13))
	draw_circle(Vector2(W * 0.5, H * 0.30), 108.0 * S, Color(1, 0.8, 0.55, 0.15))
	for i in 6:
		var x := W * (0.06 + 0.17 * i)
		draw_rect(Rect2(x, H * 0.55, 14.0 * S, H * 0.45), Color(0.1, 0.35, 0.22, 0.32))
	for h in halves:
		var d: Dictionary = KINDS[h["kind"]]
		var p: Vector2 = h["p"]
		var r: float = h["r"]
		draw_set_transform(p, float(h["rot"]), Vector2.ONE)
		draw_circle(Vector2.ZERO, r * 0.92, Color(d["skin"]))
		draw_circle(Vector2(r * 0.16 * float(h["side"]), 0), r * 0.74, Color(d["flesh"]))
		draw_circle(Vector2(r * 0.16 * float(h["side"]) - r * 0.2, -r * 0.24), r * 0.16, Color(1, 1, 1, 0.5))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for f in fruits:
		if f["sliced"]:
			continue
		_draw_fruit(Vector2(f["p"]), float(f["r"]), str(f["kind"]), float(f["rot"]))
	# blade trail
	if blade.size() > 1:
		var pts := PackedVector2Array()
		for b in blade:
			pts.append(Vector2(b["p"]))
		draw_polyline(pts, Color(0.65, 0.95, 1, 0.45), 13.0 * S)
		draw_polyline(pts, Color.WHITE, 5.0 * S)
	hud("SCORE  " + str(score), "TIME  " + str(int(ceil(time_left))))
	for i in lives:
		_draw_fruit(Vector2(margin() + 26.0 * S + i * 52.0 * S, top_y() + 96.0 * S), 19.0 * S, "melon", 0.0)
	# time bar
	var frac := clampf(time_left / 60.0, 0.0, 1.0)
	rr(Rect2(margin(), bottom_y() - 26.0 * S, W - 2.0 * margin(), 14.0 * S), Color(0, 0, 0, 0.35), 7.0 * S)
	rr(Rect2(margin(), bottom_y() - 26.0 * S, (W - 2.0 * margin()) * frac, 14.0 * S), col("accent2") if frac > 0.25 else Color("#ff3b30"), 7.0 * S)
