extends "res://scripts/framework.gd"
# Robot Factory Sorter — sort robots into matching colour+shape bins before the belt ends.

const TYPE_COLORS := [Color("#ef476f"), Color("#118ab2"), Color("#06d6a0"), Color("#ffd166")]
const TYPE_NAMES := ["RED", "BLUE", "GREEN", "YELLOW"]
const SHAPE_NAMES := ["CIRCLE", "SQUARE", "TRIANGLE", "STAR"]

var robots: Array = [] # {p,type,shape,selected,fly,fly_t,from,to,dead}
var bins: Array = [] # {type,shape}
var lives: int = 3
var combo: int = 0
var sorted: int = 0
var quota: int = 12
var spawn_timer: float = 0.0
var belt_offset: float = 0.0
var ended: bool = false
var bin_flash: Array = []
var selected_idx: int = -1

func config() -> Dictionary:
	return {
		"title": "Robot Factory Sorter",
		"tagline": "Sort every robot into its matching bin!",
		"howto": "Robots ride the conveyor. The glowing robot is next — tap the bin with its matching colour AND shape (keys 1-4 work too). Tap a robot to select it instead.\n\nCorrect sorts build your combo multiplier. A wrong bin or a robot reaching the end costs a life. Sort the quota to finish the level!",
		"seed": 2222, "sfx_base": 520.0,
		"music_notes": [392.0, 523.3, 659.3, 523.3, 587.3, 659.3],
		"palette": {"bg_top": Color("#1b2a4a"), "bg_bottom": Color("#2e4a7a"), "accent": Color("#06d6a0"), "accent2": Color("#ffd166"), "panel": Color("#22365c")},
	}

func belt_rect() -> Rect2:
	var w := 330.0 * S
	return Rect2(W / 2.0 - w / 2.0, top_y() + 150.0 * S, w, H - top_y() - 150.0 * S - 300.0 * S)

func bin_rect(i: int) -> Rect2:
	var n := bins.size()
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * float(n - 1)) / float(n)
	return Rect2(margin() + float(i) * (w + gap), bottom_y() - 238.0 * S, w, 196.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_robot(c + Vector2(-r * 0.38, -r * 0.1), r * 0.62, 0, 0, 0.0)
	_draw_robot(c + Vector2(r * 0.48, r * 0.28), r * 0.5, 1, 1, 1.0)
	_draw_robot(c + Vector2(r * 0.42, -r * 0.62), r * 0.42, 3, 3, 2.0)

func game_start() -> void:
	robots.clear()
	bins.clear()
	lives = 3
	combo = 0
	sorted = 0
	quota = 10 + level * 3
	spawn_timer = 0.4
	ended = false
	selected_idx = -1
	var n_bins := 3 if level == 1 else 4
	# Distinct colour+shape combos; later levels reuse colours with new shapes.
	var combos: Array = [[0, 0], [1, 1], [2, 2], [3, 3], [0, 1], [1, 0], [2, 3], [3, 2]]
	var start := (level - 1) % 4
	for i in n_bins:
		var c: Array = combos[(start + i) % combos.size()]
		bins.append({"type": int(c[0]), "shape": int(c[1])})
	bin_flash = []
	for i in n_bins:
		bin_flash.append(0.0)
	_spawn_robot()
	_spawn_robot()
	set_hint("Tap the bin matching the glowing robot!")

func _belt_speed() -> float:
	return (92.0 + level * 16.0 + sorted * 1.6) * S

func _spawn_interval() -> float:
	return maxf(1.15, 2.5 - level * 0.22 - sorted * 0.03)

func _spawn_robot() -> void:
	var br := belt_rect()
	for rob in robots:
		if not bool(rob["fly"]) and Vector2(rob["p"]).y < br.position.y + 120.0 * S:
			return
	var bin: Dictionary = bins[rng.randi_range(0, bins.size() - 1)]
	robots.append({
		"p": Vector2(W / 2.0 + rng.randf_range(-52.0, 52.0) * S, br.position.y + 54.0 * S),
		"type": int(bin["type"]), "shape": int(bin["shape"]),
		"fly": false, "fly_t": 0.0, "from": Vector2.ZERO, "to": Vector2.ZERO,
		"wob": rng.randf() * TAU, "ok": true,
	})

func _front_index() -> int:
	if selected_idx >= 0 and selected_idx < robots.size() and not bool(robots[selected_idx]["fly"]):
		return selected_idx
	var best := -1
	var best_y := -1.0
	for i in robots.size():
		if bool(robots[i]["fly"]):
			continue
		if Vector2(robots[i]["p"]).y > best_y:
			best_y = Vector2(robots[i]["p"]).y
			best = i
	return best

func _lose_life(pos: Vector2, msg: String) -> void:
	lives -= 1
	combo = 0
	play_sfx("hit", 0.8)
	add_shake(7.0)
	burst(pos, Color("#ef476f"), 18, 260.0)
	floater(pos + Vector2(0, -50.0 * S), msg, Color("#ff8fab"))
	if lives <= 0 and not ended:
		ended = true
		finish_game(false, "The factory line jammed up! You sorted " + str(sorted) + " of " + str(quota) + " robots.", "Line Jammed!")

func _sort_into(bin_idx: int) -> void:
	if ended or bin_idx < 0 or bin_idx >= bins.size():
		return
	var idx := _front_index()
	if idx < 0:
		return
	var rob: Dictionary = robots[idx]
	var bin: Dictionary = bins[bin_idx]
	bin_flash[bin_idx] = 0.35
	selected_idx = -1
	if int(rob["type"]) == int(bin["type"]) and int(rob["shape"]) == int(bin["shape"]):
		combo += 1
		sorted += 1
		var pts := 20 + mini(combo - 1, 8) * 5
		add_score(pts)
		play_sfx("match", 1.0 + mini(combo, 8) * 0.05)
		rob["fly"] = true
		rob["ok"] = true
		rob["fly_t"] = 0.0
		rob["from"] = rob["p"]
		rob["to"] = bin_rect(bin_idx).get_center() + Vector2(0, -18.0 * S)
		floater(Vector2(rob["p"]) + Vector2(0, -64.0 * S), "+" + str(pts) + ("  x" + str(combo) if combo >= 3 else ""), col("accent2"))
		if sorted >= quota and not ended:
			ended = true
			var bonus := lives * 60
			add_score(bonus)
			finish_game(true, "Quota sorted with " + str(lives) + " lives to spare! Bonus +" + str(bonus) + ".", "Shift Complete!")
	else:
		rob["fly"] = true
		rob["ok"] = false
		rob["fly_t"] = 0.0
		rob["from"] = rob["p"]
		rob["to"] = bin_rect(bin_idx).get_center()
		_lose_life(Vector2(rob["p"]), "WRONG BIN!")

func game_button(id: String) -> bool:
	if id.begins_with("bin_"):
		_sort_into(int(id.trim_prefix("bin_")))
		return true
	return false

func game_press(pos: Vector2) -> void:
	for i in robots.size():
		if bool(robots[i]["fly"]):
			continue
		if pos.distance_to(Vector2(robots[i]["p"])) < 62.0 * S:
			selected_idx = i
			play_sfx("pop", 1.2)
			set_hint("Now tap its matching bin")
			return

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_1: _sort_into(0)
		KEY_2: _sort_into(1)
		KEY_3: _sort_into(2)
		KEY_4: _sort_into(3)

func game_update(delta: float) -> void:
	belt_offset = fmod(belt_offset + _belt_speed() * delta, 64.0 * S)
	for i in bin_flash.size():
		bin_flash[i] = maxf(0.0, float(bin_flash[i]) - delta)
	spawn_timer -= delta
	if spawn_timer <= 0.0 and not ended:
		spawn_timer = _spawn_interval()
		_spawn_robot()
	var br := belt_rect()
	var end_y := br.end.y - 34.0 * S
	var to_remove: Array = []
	for i in robots.size():
		var rob: Dictionary = robots[i]
		if bool(rob["fly"]):
			rob["fly_t"] = float(rob["fly_t"]) + delta * 2.6
			var t := clampf(float(rob["fly_t"]), 0.0, 1.0)
			var arc := sin(t * PI) * 90.0 * S
			rob["p"] = Vector2(rob["from"]).lerp(Vector2(rob["to"]), t) + Vector2(0, -arc)
			if t >= 1.0:
				if bool(rob["ok"]):
					burst(Vector2(rob["p"]), TYPE_COLORS[int(rob["type"])], 12, 200.0)
					play_sfx("coin", 1.15)
				to_remove.append(i)
			continue
		rob["p"] = Vector2(rob["p"]) + Vector2(0, _belt_speed() * delta)
		rob["wob"] = float(rob["wob"]) + delta * 7.0
		if Vector2(rob["p"]).y > end_y and not ended:
			to_remove.append(i)
			if selected_idx == i:
				selected_idx = -1
			_lose_life(Vector2(rob["p"]), "MISSED!")
	to_remove.sort()
	to_remove.reverse()
	for i in to_remove:
		if i < robots.size():
			robots.remove_at(i)
			if selected_idx > i:
				selected_idx -= 1

func setup_demo() -> void:
	score = 340
	sorted = 7
	combo = 5
	lives = 3
	var br := belt_rect()
	robots.clear()
	var fracs := [0.10, 0.30, 0.50, 0.70]
	for i in fracs.size():
		var bin: Dictionary = bins[i % bins.size()]
		robots.append({
			"p": Vector2(W / 2.0 + (52.0 if i % 2 == 0 else -52.0) * S, br.position.y + br.size.y * float(fracs[i])),
			"type": int(bin["type"]), "shape": int(bin["shape"]),
			"fly": false, "fly_t": 0.0, "from": Vector2.ZERO, "to": Vector2.ZERO,
			"wob": float(i) * 1.7, "ok": true,
		})

func _draw_shape_icon(c: Vector2, r: float, shape: int, color: Color) -> void:
	match shape:
		0:
			draw_circle(c, r, color)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.55))
		1:
			rr(Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), color, r * 0.22, Color(0, 0, 0, 0.2), 2)
			rr(Rect2(c - Vector2(r * 0.7, r * 0.85), Vector2(r * 0.8, r * 0.5)), Color(1, 1, 1, 0.35), r * 0.18)
		2:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r * 1.05, r * 0.85), c + Vector2(-r * 1.05, r * 0.85)]), color)
		_:
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + float(i) * PI / 5.0
				var rad := r * 1.12 if i % 2 == 0 else r * 0.5
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, color)

func _draw_robot(c: Vector2, sc: float, type: int, shape: int, wob: float) -> void:
	var color: Color = TYPE_COLORS[type]
	var bob := sin(wob) * 3.0 * S
	var p := c + Vector2(0, bob)
	# shadow + wheels
	draw_circle(c + Vector2(0, 52.0 * sc), 40.0 * sc, Color(0, 0, 0, 0.18))
	for wx in [-26.0, 26.0]:
		draw_circle(p + Vector2(wx, 46) * sc, 13.0 * sc, Color("#2b2f36"))
		draw_circle(p + Vector2(wx, 46) * sc, 5.5 * sc, Color("#9aa7b8"))
	# legs + body
	rr(Rect2(p + Vector2(-34, 18) * sc, Vector2(16, 26) * sc), color.darkened(0.25), 6.0 * sc)
	rr(Rect2(p + Vector2(18, 18) * sc, Vector2(16, 26) * sc), color.darkened(0.25), 6.0 * sc)
	rr(Rect2(p + Vector2(-42, -24) * sc, Vector2(84, 52) * sc), color, 16.0 * sc, Color(0, 0, 0, 0.22), 2)
	rr(Rect2(p + Vector2(-42, -24) * sc, Vector2(84, 20) * sc), Color(1, 1, 1, 0.28), 14.0 * sc)
	# chest light + shape badge
	_draw_shape_icon(p + Vector2(0, 2) * sc, 17.0 * sc, shape, Color.WHITE)
	# arms waving
	var swing := sin(wob * 1.4) * 10.0 * sc
	draw_line(p + Vector2(-42, -12) * sc, p + Vector2(-62, 12) * sc + Vector2(0, swing), color.darkened(0.18), 13.0 * sc)
	draw_line(p + Vector2(42, -12) * sc, p + Vector2(62, 12) * sc - Vector2(0, swing), color.darkened(0.18), 13.0 * sc)
	draw_circle(p + Vector2(-64, 14) * sc + Vector2(0, swing), 10.0 * sc, Color("#dfe7f2"))
	draw_circle(p + Vector2(64, 14) * sc - Vector2(0, swing), 10.0 * sc, Color("#dfe7f2"))
	# head = the shape, with face
	var head := p + Vector2(0, -58) * sc
	draw_line(p + Vector2(0, -24) * sc, head + Vector2(0, 20) * sc, Color("#9aa7b8"), 10.0 * sc)
	_draw_shape_icon(head, 34.0 * sc, shape, color.lightened(0.12))
	# antenna
	draw_line(head + Vector2(0, -30) * sc, head + Vector2(0, -50) * sc, Color("#dfe7f2"), 4.0 * sc)
	draw_circle(head + Vector2(0, -55) * sc, 7.0 * sc, Color("#ffd166") if fmod(time + wob, 1.0) < 0.55 else Color("#8a6d00"))
	# eyes + mouth
	for ex in [-13.0, 13.0]:
		draw_circle(head + Vector2(ex, -4) * sc, 8.5 * sc, Color.WHITE)
		draw_circle(head + Vector2(ex, -3) * sc, 4.2 * sc, Color("#16202e"))
	draw_arc(head + Vector2(0, 8) * sc, 11.0 * sc, 0.15 * PI, 0.85 * PI, 14, Color("#16202e"), 3.5 * sc)

func game_draw() -> void:
	var br := belt_rect()
	# Factory decor: wall panels, pipes, hanging lamps, gears
	for i in 4:
		var gx := (70.0 + float(i) * 190.0) * S
		var gy := top_y() + 108.0 * S
		draw_arc(Vector2(gx, gy), 30.0 * S, 0, TAU, 24, Color(1, 1, 1, 0.14), 10.0 * S)
		for t in 6:
			var a := time * 0.7 * (1.0 if i % 2 == 0 else -1.0) + float(t) * TAU / 6.0
			draw_line(Vector2(gx, gy) + Vector2(cos(a), sin(a)) * 24.0 * S, Vector2(gx, gy) + Vector2(cos(a), sin(a)) * 38.0 * S, Color(1, 1, 1, 0.14), 8.0 * S)
	for sx in [margin() + 26.0 * S, W - margin() - 26.0 * S]:
		draw_line(Vector2(sx, top_y() + 70.0 * S), Vector2(sx, bottom_y() - 250.0 * S), Color("#3d5a8a"), 16.0 * S)
		for i in 6:
			var py := top_y() + (150.0 + float(i) * 130.0) * S
			if py < bottom_y() - 270.0 * S:
				rr(Rect2(sx - 15.0 * S, py, 30.0 * S, 14.0 * S), Color("#52719f"), 4.0 * S)
	# Conveyor
	rr(br.grow(14.0 * S), Color("#141e33"), 22.0 * S, Color(1, 1, 1, 0.2), 2)
	rr(br, Color("#2b3a55"), 16.0 * S)
	var y := br.position.y - 64.0 * S + belt_offset
	while y < br.end.y:
		if y > br.position.y + 6.0 * S:
			draw_line(Vector2(br.position.x + 14.0 * S, y), Vector2(br.end.x - 14.0 * S, y), Color(1, 1, 1, 0.13), 9.0 * S)
		y += 64.0 * S
	for sx in [br.position.x + 8.0 * S, br.end.x - 8.0 * S]:
		draw_line(Vector2(sx, br.position.y + 10.0 * S), Vector2(sx, br.end.y - 10.0 * S), Color("#ffd166"), 5.0 * S)
	# Danger line at belt end
	var dy := br.end.y - 34.0 * S
	for i in 8:
		var x0 := br.position.x + float(i) * br.size.x / 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(x0, dy + 12.0 * S), Vector2(x0 + br.size.x / 16.0, dy - 8.0 * S), Vector2(x0 + br.size.x / 8.0, dy + 12.0 * S)]), Color("#ef476f") if i % 2 == 0 else Color("#ffd166"))
	text_center("SORT BEFORE THE LINE!", Vector2(W / 2.0, dy + 34.0 * S), 23.0 * S, Color(1, 1, 1, 0.75), br.size.x + 120.0 * S)
	# Robots
	var front := _front_index()
	for i in robots.size():
		var rob: Dictionary = robots[i]
		var p: Vector2 = rob["p"]
		if i == front and not bool(rob["fly"]):
			var pulse := 1.0 + 0.07 * sin(time * 7.0)
			draw_arc(p + Vector2(0, -18.0 * S), 86.0 * S * pulse, 0, TAU, 36, Color("#ffd166"), 5.0 * S)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -138) * S, p + Vector2(14, -138) * S, p + Vector2(0, -112) * S]), Color("#ffd166"))
		_draw_robot(p, S, int(rob["type"]), int(rob["shape"]), float(rob["wob"]))
	# Bins as buttons with icon + labels drawn over
	for i in bins.size():
		var bin: Dictionary = bins[i]
		var rect := bin_rect(i)
		var color: Color = TYPE_COLORS[int(bin["type"])]
		var flash_c := color.lightened(0.45) if float(bin_flash[i]) > 0.0 else color.darkened(0.12)
		add_button("bin_" + str(i), rect, "", flash_c, Color.WHITE, 24.0)
		# bin opening
		rr(Rect2(rect.position + Vector2(14, 16) * S, Vector2(rect.size.x - 28.0 * S, 34.0 * S)), Color(0, 0, 0, 0.35), 12.0 * S)
		_draw_shape_icon(rect.get_center() + Vector2(0, -22.0 * S), 34.0 * S, int(bin["shape"]), Color.WHITE)
		text_center(TYPE_NAMES[int(bin["type"])], rect.get_center() + Vector2(0, 34.0 * S), 27.0 * S, Color.WHITE, rect.size.x)
		text_center(SHAPE_NAMES[int(bin["shape"])], rect.get_center() + Vector2(0, 66.0 * S), 24.0 * S, Color(1, 1, 1, 0.9), rect.size.x)
		chip(Rect2(rect.position + Vector2(8, 8) * S, Vector2(38.0 * S, 38.0 * S)), str(i + 1), 22.0)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var hy := top_y() + 72.0 * S
	chip(Rect2(margin(), hy, 216.0 * S, 52.0 * S), "SORTED  " + str(sorted) + "/" + str(quota), 25.0)
	chip(Rect2(W - margin() - 216.0 * S, hy, 216.0 * S, 52.0 * S), "COMBO  x" + str(maxi(combo, 1)), 25.0)
	for i in 3:
		var hx := W / 2.0 + (float(i) - 1.0) * 52.0 * S
		var hc := Color("#ef476f") if i < lives else Color(1, 1, 1, 0.22)
		draw_circle(Vector2(hx - 10.0 * S, hy + 20.0 * S), 12.0 * S, hc)
		draw_circle(Vector2(hx + 10.0 * S, hy + 20.0 * S), 12.0 * S, hc)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 21.0 * S, hy + 26.0 * S), Vector2(hx + 21.0 * S, hy + 26.0 * S), Vector2(hx, hy + 52.0 * S)]), hc)
