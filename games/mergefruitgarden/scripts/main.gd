extends "res://scripts/framework.gd"
# Merge Fruit Garden — drop fruit, same fruits merge into bigger fruit. Don't cross the line!

const FRUITS := [
	{"name": "Cherry", "r": 24.0, "color": Color("#e63946"), "dark": Color("#a41623")},
	{"name": "Strawberry", "r": 32.0, "color": Color("#ff4d6d"), "dark": Color("#c9184a")},
	{"name": "Grape", "r": 42.0, "color": Color("#7b2cbf"), "dark": Color("#5a189a")},
	{"name": "Lemon", "r": 52.0, "color": Color("#ffd60a"), "dark": Color("#e6a817")},
	{"name": "Orange", "r": 64.0, "color": Color("#ff8a3d"), "dark": Color("#e6512e")},
	{"name": "Apple", "r": 76.0, "color": Color("#ef233c"), "dark": Color("#b80f2a")},
	{"name": "Pear", "r": 88.0, "color": Color("#a7c957"), "dark": Color("#6a994e")},
	{"name": "Peach", "r": 100.0, "color": Color("#ffb3a7"), "dark": Color("#f28482")},
	{"name": "Pineapple", "r": 114.0, "color": Color("#f4b41a"), "dark": Color("#bc6c25")},
	{"name": "Melon", "r": 130.0, "color": Color("#95d5b2"), "dark": Color("#40916c")},
	{"name": "Watermelon", "r": 150.0, "color": Color("#2a9d4f"), "dark": Color("#14532d")},
]
const DROP_POOL := [0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 4]

var fruits: Array = [] # {p,v,tier,age,over}
var aim_x: float = 360.0
var current_tier: int = 1
var next_tier: int = 0
var drop_cool: float = 0.0
var score_target: int = 900
var drops: int = 0
var merges: int = 0
var best_tier: int = 0
var press_pos: Vector2 = Vector2.ZERO
var warn_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Merge Fruit Garden",
		"tagline": "Drop fruit, merge twins, grow a watermelon!",
		"howto": "Drag to aim the dropper, then release to drop the fruit into the garden crate. When two identical fruits touch, they merge into the next bigger fruit: cherries become strawberries, strawberries become grapes, all the way up to a giant watermelon!\n\nBig merges score big points. Reach the score target to win the level — but if the pile settles above the red line, the garden overflows and the game ends.\n\nPlan your drops: keep twins close, save corners for giants, and watch the next-fruit preview!",
		"seed": 9323, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 783.99, 880.0, 783.99, 659.3],
		"palette": {"bg_top": Color("#8ed6ff"), "bg_bottom": Color("#b8e986"), "accent": Color("#ff4757"), "accent2": Color("#ffd60a"), "panel": Color("#2e5c3a")},
		"over_demo": "The fruit pile spilled over the garden wall!",
	}

func _left() -> float:
	return margin() + 8.0 * S

func _right() -> float:
	return W - margin() - 8.0 * S

func _floor_y() -> float:
	return bottom_y() - 196.0 * S

func _line_y() -> float:
	return top_y() + 306.0 * S

func _drop_y() -> float:
	return top_y() + 222.0 * S

func _radius(tier: int) -> float:
	return float(FRUITS[tier]["r"]) * S

func _random_drop() -> int:
	# Higher levels drop slightly bigger fruit.
	var idx := rng.randi_range(0, DROP_POOL.size() - 1)
	var tier := int(DROP_POOL[idx])
	if level >= 3 and rng.randf() < 0.18:
		tier = mini(5, tier + 1)
	return tier

func game_start() -> void:
	fruits.clear()
	aim_x = W * 0.5
	current_tier = _random_drop()
	next_tier = _random_drop()
	drop_cool = 0.0
	score_target = 900 + (level - 1) * 650
	drops = 0
	merges = 0
	best_tier = 0
	warn_t = 0.0
	set_hint("Drag to aim, release to drop!")

func _drop() -> void:
	if drop_cool > 0.0 or state != State.PLAY:
		return
	var r := _radius(current_tier)
	var x := clampf(aim_x, _left() + r, _right() - r)
	fruits.append({"p": Vector2(x, _drop_y()), "v": Vector2(0, 60.0 * S),
		"tier": current_tier, "age": 0.0, "over": 0.0})
	drops += 1
	best_tier = maxi(best_tier, current_tier)
	current_tier = next_tier
	next_tier = _random_drop()
	drop_cool = 0.65
	play_sfx("pop", 0.85)

func game_press(pos: Vector2) -> void:
	press_pos = pos
	aim_x = pos.x

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	aim_x = pos.x

func game_release(pos: Vector2) -> void:
	aim_x = pos.x
	if press_pos.y > top_y() + 70.0 * S:
		_drop()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: aim_x -= 44.0 * S
		KEY_RIGHT, KEY_D: aim_x += 44.0 * S
		KEY_SPACE, KEY_DOWN, KEY_S: _drop()

func _merge_pair(i: int, j: int) -> void:
	var a: Dictionary = fruits[i]
	var b: Dictionary = fruits[j]
	var tier := int(a["tier"])
	var mid := (Vector2(a["p"]) + Vector2(b["p"])) * 0.5
	var vel := (Vector2(a["v"]) + Vector2(b["v"])) * 0.5 + Vector2(0, -90.0 * S)
	# remove higher index first
	fruits.remove_at(maxi(i, j))
	fruits.remove_at(mini(i, j))
	var new_tier := tier + 1
	var r := _radius(new_tier)
	mid.x = clampf(mid.x, _left() + r, _right() - r)
	mid.y = minf(mid.y, _floor_y() - r)
	fruits.append({"p": mid, "v": vel, "tier": new_tier, "age": 0.30, "over": 0.0})
	merges += 1
	best_tier = maxi(best_tier, new_tier)
	var pts := (new_tier + 1) * (new_tier + 1) * 8
	add_score(pts)
	play_sfx("match", 0.8 + new_tier * 0.09)
	burst(mid, FRUITS[new_tier]["color"], 16 + new_tier * 2, 280.0)
	floater(mid + Vector2(0, -r - 18.0 * S), str(FRUITS[new_tier]["name"]) + "! +" + str(pts),
		Color("#ffe27a") if new_tier >= 6 else Color.WHITE)
	if new_tier >= FRUITS.size() - 1:
		add_score(1500)
		finish_game(true, "A WATERMELON! The garden's crown jewel, after " + str(drops) + " drops and " + str(merges) + " merges.")
	elif score >= score_target:
		finish_game(true, "Score target smashed! Biggest fruit: " + str(FRUITS[best_tier]["name"]) + ", " + str(merges) + " merges in " + str(drops) + " drops.")

func game_update(delta: float) -> void:
	drop_cool = maxf(0.0, drop_cool - delta)
	aim_x = clampf(aim_x, _left() + 20.0 * S, _right() - 20.0 * S)
	var steps := 2
	var dt := delta / float(steps)
	for step in steps:
		for f in fruits:
			f["age"] = float(f["age"]) + dt
			var v := Vector2(f["v"])
			v.y += 1550.0 * S * dt
			v *= 1.0 - 0.10 * dt
			var p := Vector2(f["p"]) + v * dt
			var r := _radius(int(f["tier"]))
			if p.x < _left() + r:
				p.x = _left() + r
				v.x = absf(v.x) * 0.35
			elif p.x > _right() - r:
				p.x = _right() - r
				v.x = -absf(v.x) * 0.35
			if p.y > _floor_y() - r:
				p.y = _floor_y() - r
				if absf(v.y) > 130.0 * S:
					v.y = -v.y * 0.24
					play_sfx("bounce", 0.7 + r / (160.0 * S))
				else:
					v.y = 0.0
				v.x *= 1.0 - 6.0 * dt
			f["p"] = p
			f["v"] = v
		# pairwise collisions: push apart + soften approach velocity
		for i in fruits.size():
			for j in range(i + 1, fruits.size()):
				var a: Dictionary = fruits[i]
				var b: Dictionary = fruits[j]
				var pa := Vector2(a["p"])
				var pb := Vector2(b["p"])
				var ra := _radius(int(a["tier"]))
				var rb := _radius(int(b["tier"]))
				var diff := pb - pa
				var dist := diff.length()
				var min_dist := ra + rb
				if dist < min_dist and dist > 0.001:
					var n := diff / dist
					var overlap := min_dist - dist
					var wa := rb / (ra + rb)
					var wb := ra / (ra + rb)
					pa -= n * overlap * wa
					pb += n * overlap * wb
					var va := Vector2(a["v"])
					var vb := Vector2(b["v"])
					var rel := (vb - va).dot(n)
					if rel < 0.0:
						var impulse := -rel * 0.62
						va -= n * impulse * wa * 1.6
						vb += n * impulse * wb * 1.6
					# gentle rolling friction between fruits
					va *= 1.0 - 1.4 * dt
					vb *= 1.0 - 1.4 * dt
					a["p"] = pa
					b["p"] = pb
					a["v"] = va
					b["v"] = vb
	# one merge per frame so chains cascade visibly
	var merged := false
	for i in fruits.size():
		if merged:
			break
		for j in range(i + 1, fruits.size()):
			var a2: Dictionary = fruits[i]
			var b2: Dictionary = fruits[j]
			if int(a2["tier"]) == int(b2["tier"]) and int(a2["tier"]) < FRUITS.size() - 1 \
					and float(a2["age"]) > 0.18 and float(b2["age"]) > 0.18:
				var rr2 := _radius(int(a2["tier"])) * 2.0
				if Vector2(a2["p"]).distance_to(Vector2(b2["p"])) < rr2 * 0.99:
					_merge_pair(i, j)
					merged = true
					break
	if state != State.PLAY:
		return
	# overflow check: settled fruit poking above the line
	var danger := false
	for f in fruits:
		var r2 := _radius(int(f["tier"]))
		var above := Vector2(f["p"]).y - r2 < _line_y()
		if above and float(f["age"]) > 1.4 and absf(Vector2(f["v"]).y) < 300.0 * S:
			f["over"] = float(f["over"]) + delta
			danger = true
			if float(f["over"]) > 1.6:
				finish_game(false, "The pile crossed the line at " + str(score) + " points. Biggest fruit: " + str(FRUITS[best_tier]["name"]) + ", " + str(merges) + " merges.")
				return
		else:
			f["over"] = maxf(0.0, float(f["over"]) - delta * 2.0)
	warn_t = warn_t + delta if danger else 0.0
	if danger and int(warn_t * 2.0) != int((warn_t - delta) * 2.0):
		play_sfx("hit", 1.2)

func setup_demo() -> void:
	score = 640
	score_target = 900
	drops = 23
	merges = 14
	best_tier = 8
	current_tier = 2
	next_tier = 1
	aim_x = W * 0.46
	var fy := _floor_y()
	var demo := [
		[8, 0.24, 0.0], [6, 0.53, 0.0], [7, 0.80, 0.0],
		[5, 0.36, 196.0], [4, 0.63, 178.0], [3, 0.85, 196.0],
		[2, 0.50, 322.0], [1, 0.20, 252.0], [0, 0.70, 300.0],
		[4, 0.17, 338.0], [3, 0.84, 352.0], [1, 0.64, 438.0],
	]
	fruits.clear()
	for d in demo:
		var tier := int(d[0])
		var r := _radius(tier)
		fruits.append({"p": Vector2(W * float(d[1]), fy - r - float(d[2]) * S),
			"v": Vector2.ZERO, "tier": tier, "age": 3.0, "over": 0.0})

func _draw_fruit(c: Vector2, r: float, tier: int) -> void:
	var colr: Color = FRUITS[tier]["color"]
	var dark: Color = FRUITS[tier]["dark"]
	draw_circle(c, r, colr)
	draw_arc(c, r - 1.5 * S, 0, TAU, 40, dark, 3.0 * S)
	match tier:
		0: # cherry stem + leaf
			draw_arc(c + Vector2(r * 0.25, -r * 0.95), r * 0.55, PI * 0.9, PI * 1.9, 14, Color("#2e7d32"), 4.0 * S)
			draw_circle(c + Vector2(r * 0.62, -r * 1.05), r * 0.30, Color("#43a047"))
		1: # strawberry seeds + leafy top
			for o in [Vector2(-0.45, -0.1), Vector2(0.0, 0.15), Vector2(0.45, -0.1), Vector2(-0.25, 0.5), Vector2(0.28, 0.52), Vector2(0.0, -0.45)]:
				draw_circle(c + o * r, r * 0.075, Color("#ffe3ec"))
			for i in 5:
				var a := -PI / 2.0 + (float(i) - 2.0) * 0.5
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(cos(a), sin(a)) * r * 0.55,
					c + Vector2(cos(a), sin(a)) * r * 1.02,
					c + Vector2(cos(a + 0.35), sin(a + 0.35)) * r * 0.6]), Color("#2e9e5f"))
		2: # grape cluster bumps
			for o in [Vector2(-0.5, -0.35), Vector2(0.5, -0.35), Vector2(-0.55, 0.3), Vector2(0.55, 0.3), Vector2(0.0, 0.62)]:
				draw_circle(c + o * r, r * 0.42, colr.lightened(0.12))
				draw_arc(c + o * r, r * 0.42, 0, TAU, 24, dark, 2.5 * S)
			draw_circle(c + Vector2(r * 0.3, -r * 0.95), r * 0.32, Color("#43a047"))
		3, 4: # citrus pores + leaf
			for i in 10:
				var a := i * 2.39996
				var rad := r * (0.35 + 0.5 * fmod(float(i) * 0.37, 1.0))
				draw_circle(c + Vector2(cos(a), sin(a)) * rad, r * 0.05, dark)
			draw_circle(c + Vector2(r * 0.28, -r * 0.98), r * 0.30, Color("#43a047"))
			draw_line(c, c + Vector2(0, -r * 1.02), Color("#6d4c41"), 5.0 * S)
		5, 6, 7: # apple / pear / peach
			draw_line(c + Vector2(0, -r * 0.82), c + Vector2(r * 0.12, -r * 1.12), Color("#6d4c41"), 6.0 * S)
			var leaf := PackedVector2Array()
			for i in 9:
				var a := i * TAU / 8.0
				leaf.append(c + Vector2(r * 0.42 + cos(a + 0.6) * r * 0.34, -r * 1.02 + sin(a + 0.6) * r * 0.17))
			draw_colored_polygon(leaf, Color("#43a047"))
			if tier == 7:
				draw_arc(c + Vector2(r * 0.18, 0), r * 0.82, -1.25, 1.25, 22, dark, 4.0 * S)
			if tier == 6:
				draw_circle(c + Vector2(0, -r * 0.55), r * 0.52, colr)
		8: # pineapple crosshatch + crown
			for i in range(-3, 4):
				var off := float(i) * r * 0.30
				var half := sqrt(maxf(0.0, r * r - off * off)) * 0.92
				draw_line(c + Vector2(off - half * 0.45, -half), c + Vector2(off + half * 0.45, half), dark, 3.5 * S)
				draw_line(c + Vector2(off + half * 0.45, -half), c + Vector2(off - half * 0.45, half), dark, 3.5 * S)
			for i in 5:
				var a := -PI / 2.0 + (float(i) - 2.0) * 0.42
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(cos(a), sin(a)) * r * 0.72,
					c + Vector2(cos(a), sin(a)) * r * 1.28,
					c + Vector2(cos(a + 0.3), sin(a + 0.3)) * r * 0.74]), Color("#2e9e5f"))
		9, 10: # melon stripes
			for i in range(-2, 3):
				var off := float(i) * r * 0.38
				var half := sqrt(maxf(0.0, r * r - off * off)) * 0.94
				var pts := PackedVector2Array()
				for k in 13:
					var t := -1.0 + float(k) / 6.0
					pts.append(c + Vector2(off + sin(t * PI) * r * 0.10 * signf(float(i) + 0.01), t * half))
				draw_polyline(pts, dark, r * 0.09)
			draw_arc(c + Vector2(r * 0.15, -r * 1.0), r * 0.22, PI * 0.8, PI * 1.9, 12, Color("#2e7d32"), 5.0 * S)
	# glossy highlight + face
	draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.20, Color(1, 1, 1, 0.45))
	var eye_y := c.y - r * 0.08
	for ex in [-0.30, 0.30]:
		draw_circle(Vector2(c.x + ex * r, eye_y), r * 0.11, Color.WHITE)
		draw_circle(Vector2(c.x + ex * r, eye_y + r * 0.02), r * 0.06, Color("#263238"))
	draw_arc(c + Vector2(0, r * 0.10), r * 0.26, 0.35, PI - 0.35, 16, Color("#263238"), maxf(2.5 * S, r * 0.045))
	for ex2 in [-0.52, 0.52]:
		draw_circle(Vector2(c.x + ex2 * r, c.y + r * 0.18), r * 0.13, Color(1, 0.55, 0.65, 0.55))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#dff5d8"))
	rr(Rect2(c + Vector2(-r * 0.92, r * 0.55), Vector2(r * 1.84, r * 0.5)), Color("#a9743f"), r * 0.1)
	for i in 4:
		rr(Rect2(c + Vector2(-r * 0.92 + i * r * 0.48, r * 0.55), Vector2(r * 0.07, r * 0.5)), Color("#8a5a2b"), r * 0.03)
	_draw_fruit(c + Vector2(-r * 0.48, r * 0.18), r * 0.42, 4)
	_draw_fruit(c + Vector2(r * 0.42, r * 0.10), r * 0.50, 10)
	_draw_fruit(c + Vector2(-r * 0.05, -r * 0.55), r * 0.34, 0)
	_draw_fruit(c + Vector2(r * 0.72, -r * 0.62), r * 0.28, 1)
	text_center("+", c + Vector2(-r * 0.42, -r * 0.62), r * 0.4, Color("#2e5c3a"), r * 0.5)

func game_draw() -> void:
	# garden backdrop: hills, flowers, fence
	draw_circle(Vector2(W * 0.12, _floor_y() + 130.0 * S), 300.0 * S, Color(0.35, 0.72, 0.35, 0.55))
	draw_circle(Vector2(W * 0.92, _floor_y() + 150.0 * S), 320.0 * S, Color(0.30, 0.66, 0.32, 0.55))
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 777
	for i in 26:
		var fx := rng2.randf() * W
		var fy := _floor_y() + rng2.randf_range(30.0, 150.0) * S
		draw_circle(Vector2(fx, fy), 5.0 * S, [Color("#ff8ac2"), Color("#ffe27a"), Color.WHITE][i % 3])
	hud("SCORE  " + str(score), "TARGET " + str(score_target))
	# evolution strip
	var strip := Rect2(margin(), top_y() + 68.0 * S, W - 2.0 * margin(), 84.0 * S)
	rr(strip, Color(0, 0, 0, 0.28), 18.0 * S, Color(1, 1, 1, 0.3), 1)
	var n := FRUITS.size()
	for i in n:
		var fx := strip.position.x + strip.size.x * (float(i) + 0.5) / float(n)
		var fr := (13.0 + float(i) * 1.55) * S
		var reached := i <= best_tier
		draw_circle(Vector2(fx, strip.get_center().y), fr + 4.0 * S,
			Color("#ffe27a") if i == best_tier else Color(1, 1, 1, 0.18 if reached else 0.07))
		_draw_fruit(Vector2(fx, strip.get_center().y), fr, i)
		if i < n - 1:
			text_center("›", Vector2(fx + strip.size.x / float(n) * 0.5, strip.get_center().y), 22.0 * S, Color(1, 1, 1, 0.8), 24.0 * S)
	# next fruit preview
	var np := Vector2(W - margin() - 52.0 * S, _drop_y())
	rr(Rect2(np - Vector2(48, 52) * S, Vector2(96, 104) * S), Color(0, 0, 0, 0.28), 16.0 * S, Color(1, 1, 1, 0.3), 1)
	text_center("NEXT", np + Vector2(0, -34) * S, 20.0 * S, Color.WHITE, 90.0 * S)
	_draw_fruit(np + Vector2(0, 10) * S, minf(30.0 * S, _radius(next_tier)), next_tier)
	# crate walls + floor
	var wall_col := Color("#a9743f")
	rr(Rect2(_left() - 16.0 * S, _line_y() - 30.0 * S, 16.0 * S, _floor_y() - _line_y() + 46.0 * S), wall_col, 7.0 * S)
	rr(Rect2(_right(), _line_y() - 30.0 * S, 16.0 * S, _floor_y() - _line_y() + 46.0 * S), wall_col, 7.0 * S)
	rr(Rect2(_left() - 16.0 * S, _floor_y(), _right() - _left() + 32.0 * S, 30.0 * S), wall_col, 9.0 * S)
	for i in 9:
		var px := _left() + (_right() - _left()) * float(i) / 8.0
		rr(Rect2(px - 3.0 * S, _floor_y() + 4.0 * S, 6.0 * S, 22.0 * S), Color("#8a5a2b"), 3.0 * S)
	# glass sheen inside crate
	draw_rect(Rect2(_left(), _line_y(), _right() - _left(), _floor_y() - _line_y()), Color(1, 1, 1, 0.10))
	# danger line (dashed, flashes when in danger)
	var danger := warn_t > 0.0
	var line_col := Color("#ff2038") if (not danger or sin(time * 10.0) > 0.0) else Color(1, 0.4, 0.4, 0.4)
	var dash_x := _left()
	while dash_x < _right():
		draw_line(Vector2(dash_x, _line_y()), Vector2(minf(dash_x + 26.0 * S, _right()), _line_y()), line_col, 4.0 * S)
		dash_x += 42.0 * S
	if danger:
		text_center("⚠ TOO HIGH! ⚠", Vector2(W * 0.5, _line_y() - 26.0 * S), 30.0 * S, Color("#ff2038"), 400.0 * S)
	# dropper: guide line + current fruit + claw
	var cr := _radius(current_tier)
	var ax := clampf(aim_x, _left() + cr, _right() - cr)
	if drop_cool <= 0.0 and state == State.PLAY:
		var gy := _drop_y() + cr + 8.0 * S
		while gy < _floor_y() - 10.0 * S:
			draw_circle(Vector2(ax, gy), 4.0 * S, Color(1, 1, 1, 0.55))
			gy += 30.0 * S
	var claw_y := _drop_y() - cr - 26.0 * S
	draw_line(Vector2(ax, top_y() + 160.0 * S), Vector2(ax, claw_y), Color("#5a3a1a"), 5.0 * S)
	for side in [-1.0, 1.0]:
		draw_arc(Vector2(ax + side * cr * 0.55, claw_y + 12.0 * S), cr * 0.5,
			-PI * 0.4 if side < 0.0 else PI * 0.6, PI * 0.6 if side < 0.0 else PI * 1.4, 14, Color("#8d93a3"), 6.0 * S)
	if drop_cool <= 0.0:
		_draw_fruit(Vector2(ax, _drop_y() + sin(time * 3.0) * 4.0 * S), cr, current_tier)
		text_center(str(FRUITS[current_tier]["name"]), Vector2(ax, top_y() + 174.0 * S), 24.0 * S, Color("#2e5c3a"), 240.0 * S)
	# fruits in crate (big first so small ones stay visible)
	var order: Array = []
	for i in fruits.size():
		order.append(i)
	order.sort_custom(func(a, b): return int(fruits[a]["tier"]) > int(fruits[b]["tier"]))
	for i in order:
		var f: Dictionary = fruits[i]
		var p := Vector2(f["p"])
		var r := _radius(int(f["tier"]))
		if float(f["over"]) > 0.05:
			draw_arc(p, r + 6.0 * S + sin(time * 12.0) * 3.0 * S, 0, TAU, 36, Color("#ff2038"), 5.0 * S)
		_draw_fruit(p, r, int(f["tier"]))
	# score progress under crate
	var pb := Rect2(margin(), _floor_y() + 52.0 * S, W - 2.0 * margin(), 36.0 * S)
	rr(pb, Color(0, 0, 0, 0.32), 18.0 * S)
	rr(Rect2(pb.position + Vector2(3, 3) * S,
		Vector2((pb.size.x - 6.0 * S) * clampf(float(score) / maxf(1.0, float(score_target)), 0.0, 1.0), pb.size.y - 6.0 * S)),
		Color("#2ee66b"), 15.0 * S)
	text_center("🍉 " + str(score) + " / " + str(score_target) + "   •   merges " + str(merges),
		pb.get_center(), 24.0 * S, Color.WHITE, pb.size.x)
