extends "res://scripts/framework.gd"
# Water Physics Sandbox — draw channels, guide the stream, fill the cup.

var particles_w: Array = [] # {p, v}
var strokes: Array = [] # Array of Array of Vector2
var current_stroke: Array = []
var drawing: bool = false
var ink_used: float = 0.0
var ink_max: float = 1500.0
var flowing: bool = false
var spawn_acc: float = 0.0
var spawned: int = 0
var water_budget: int = 1700
var fill_count: int = 0
var fill_target: int = 130
var stars: Array = [] # {p, got}
var obstacles: Array = [] # {rect} or {c, r}
var source_pos := Vector2.ZERO
var cup_center := Vector2.ZERO
var total_score: int = 0
var finished: bool = false
var end_timer: float = -1.0
var end_won: bool = false
var splash_acc: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Water Physics Sandbox",
		"tagline": "Draw channels. Guide the water. Fill the cup!",
		"howto": "Drag on the screen to draw channels, ramps and funnels with your ink. Then tap FLOW and watch real water particles pour from the tap.\n\nGuide the stream into the cup to fill it, and splash through the golden stars on the way for bonus points. You can keep drawing while the water runs!\n\nInk and water are limited, and rocks block the easy routes. CLEAR INK wipes your drawing and refunds the ink. Space toggles the flow, C clears ink.",
		"seed": 3404, "sfx_base": 392.0,
		"music_notes": [392.0, 523.3, 659.3, 784.0, 659.3, 523.3],
		"palette": {"bg_top": Color("#063a5e"), "bg_bottom": Color("#0a7ea4"), "accent": Color("#38e1ff"), "accent2": Color("#ffd60a"), "panel": Color("#0d4a6e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# tap pouring into a cup
	rr(Rect2(c + Vector2(-r * 0.95, -r * 1.0), Vector2(r * 0.75, r * 0.3)), Color("#90a4ae"), r * 0.1)
	rr(Rect2(c + Vector2(-r * 0.42, -r * 1.0), Vector2(r * 0.3, r * 0.55)), Color("#78909c"), r * 0.08)
	draw_circle(c + Vector2(-r * 0.58, -r * 1.05), r * 0.2, col("accent2"))
	for i in 5:
		draw_circle(c + Vector2(-r * 0.27 + sin(float(i) * 1.4) * r * 0.05, -r * 0.28 + float(i) * r * 0.22), r * 0.11, col("accent"))
	# channel swoosh
	var pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		pts.append(c + Vector2(lerpf(-r * 0.55, r * 0.62, t), r * 0.28 + sin(t * PI) * r * 0.3))
	draw_polyline(pts, Color("#ffd60a"), r * 0.14)
	# cup
	var cup := PackedVector2Array([c + Vector2(r * 0.28, r * 0.35), c + Vector2(r * 1.0, r * 0.35),
		c + Vector2(r * 0.9, r * 1.05), c + Vector2(r * 0.38, r * 1.05)])
	draw_colored_polygon(cup, Color(0.75, 0.95, 1.0, 0.45))
	var water := PackedVector2Array([c + Vector2(r * 0.36, r * 0.68), c + Vector2(r * 0.93, r * 0.68),
		c + Vector2(r * 0.9, r * 1.05), c + Vector2(r * 0.38, r * 1.05)])
	draw_colored_polygon(water, Color("#1e9be0"))
	draw_polyline(PackedVector2Array([cup[0], cup[1], cup[2], cup[3], cup[0]]), Color.WHITE, r * 0.06)

func _cup_rect() -> Rect2:
	var w := 168.0 * S
	var h := 150.0 * S
	return Rect2(cup_center.x - w / 2.0, cup_center.y - h / 2.0, w, h)

func game_start() -> void:
	if level == 1:
		total_score = 0
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 3404 + level * 977
	particles_w.clear()
	strokes.clear()
	current_stroke.clear()
	drawing = false
	ink_max = maxf(950.0, 1650.0 - float(level) * 90.0) * S
	ink_used = 0.0
	flowing = false
	spawned = 0
	spawn_acc = 0.0
	water_budget = 1750
	fill_count = 0
	fill_target = 120 + level * 10
	finished = false
	end_timer = -1.0
	score = total_score
	source_pos = Vector2(W * lrng.randf_range(0.10, 0.22), top_y() + 96.0 * S)
	cup_center = Vector2(W * lrng.randf_range(0.74, 0.88), H - 168.0 * S)
	stars.clear()
	for i in 3:
		var t := 0.3 + float(i) * 0.22
		var p := source_pos.lerp(cup_center, t) + Vector2(0, sin(t * PI) * -40.0 * S + lrng.randf_range(-50.0, 30.0) * S)
		p.y = clampf(p.y, top_y() + 150.0 * S, H - 260.0 * S)
		stars.append({"p": p, "got": false})
	obstacles.clear()
	var obs_count := mini(1 + level, 5)
	for i in obs_count:
		var ox := W * lrng.randf_range(0.3, 0.68)
		var oy := H * lrng.randf_range(0.38, 0.72)
		if lrng.randf() < 0.5:
			obstacles.append({"rect": Rect2(ox - 70.0 * S, oy - 20.0 * S, lrng.randf_range(120.0, 200.0) * S, 40.0 * S)})
		else:
			obstacles.append({"c": Vector2(ox, oy), "r": lrng.randf_range(42.0, 66.0) * S})
	set_hint("Draw a channel from the tap to the cup, then tap FLOW!")

func setup_demo() -> void:
	total_score = 780
	score = 780
	# a nice swooping channel
	var stroke: Array = []
	var start := source_pos + Vector2(0, 46.0 * S)
	var end := cup_center + Vector2(-30.0 * S, -150.0 * S)
	for i in 25:
		var t := float(i) / 24.0
		var p := start.lerp(end, t)
		p.y += sin(t * PI) * 90.0 * S
		stroke.append(p)
	strokes.append(stroke)
	ink_used = ink_max * 0.55
	fill_count = int(fill_target * 0.45)
	spawned = 620
	flowing = true
	if stars.size() > 0:
		stars[0]["got"] = true
	# water mid-flight along the channel and falling into the cup
	for i in 90:
		var t := rng.randf()
		var p := start.lerp(end, t)
		p.y += sin(t * PI) * 90.0 * S - rng.randf_range(4.0, 26.0) * S
		particles_w.append({"p": p, "v": Vector2(rng.randf_range(120.0, 260.0) * S, rng.randf_range(0.0, 80.0) * S)})
	for i in 26:
		var p := Vector2(cup_center.x + rng.randf_range(-50.0, 40.0) * S, cup_center.y - rng.randf_range(90.0, 210.0) * S)
		particles_w.append({"p": p, "v": Vector2(rng.randf_range(0.0, 60.0) * S, rng.randf_range(160.0, 320.0) * S)})

func _collide_segment(p: Vector2, v: Vector2, a: Vector2, b: Vector2, radius: float) -> Array:
	var ab := b - a
	var len2 := ab.length_squared()
	var t := 0.0
	if len2 > 0.001:
		t = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	var closest := a + ab * t
	var diff := p - closest
	var d := diff.length()
	if d < radius and d > 0.001:
		var n := diff / d
		p = closest + n * radius
		var vn := v.dot(n)
		if vn < 0.0:
			v -= n * vn * 1.25 # damped bounce
			v *= 0.92 # friction so water runs along channels
	return [p, v]

func game_update(delta: float) -> void:
	if end_timer > 0.0:
		end_timer -= delta
		if end_timer <= 0.0:
			end_timer = -1.0
			var stars_got := 0
			for st in stars:
				if bool(st["got"]):
					stars_got += 1
			if end_won:
				finish_game(true, "Cup filled with " + str(stars_got) + " of 3 stars and ink to spare. A true water engineer!", "Cup Full!")
			else:
				finish_game(false, "The tap ran dry with the cup " + str(int(100.0 * float(fill_count) / float(maxi(1, fill_target)))) + "% full. Draw smoother channels and waste fewer drops!", "Tap Ran Dry")
		return
	if finished:
		return
	# spawn
	if flowing and spawned < water_budget:
		spawn_acc += delta * 95.0
		while spawn_acc >= 1.0 and spawned < water_budget:
			spawn_acc -= 1.0
			spawned += 1
			var p := source_pos + Vector2(rng.randf_range(-7.0, 7.0) * S, 34.0 * S)
			particles_w.append({"p": p, "v": Vector2(rng.randf_range(-14.0, 14.0) * S, 60.0 * S)})
		if particles_w.size() > 520:
			particles_w = particles_w.slice(particles_w.size() - 520)
	var cup := _cup_rect()
	var ground_y := H - 64.0 * S
	var radius := 9.0 * S
	var kept: Array = []
	for part in particles_w:
		var p: Vector2 = part["p"]
		var v: Vector2 = part["v"]
		v.y += 980.0 * S * delta
		v = v.limit_length(760.0 * S)
		p += v * delta
		# drawn channels
		for stroke in strokes:
			for i in range(stroke.size() - 1):
				var res := _collide_segment(p, v, Vector2(stroke[i]), Vector2(stroke[i + 1]), radius + 5.0 * S)
				p = res[0]
				v = res[1]
		if current_stroke.size() > 1:
			for i in range(current_stroke.size() - 1):
				var res2 := _collide_segment(p, v, Vector2(current_stroke[i]), Vector2(current_stroke[i + 1]), radius + 5.0 * S)
				p = res2[0]
				v = res2[1]
		# obstacles
		for ob in obstacles:
			if ob.has("rect"):
				var rect: Rect2 = ob["rect"]
				var closest := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
				var diff := p - closest
				var d := diff.length()
				if d < radius:
					if d > 0.001:
						var n := diff / d
						p = closest + n * radius
						var vn := v.dot(n)
						if vn < 0.0:
							v -= n * vn * 1.2
							v *= 0.9
					else:
						p.y = rect.position.y - radius
						v.y = minf(v.y, 0.0)
			else:
				var res3 := _collide_segment(p, v, Vector2(ob["c"]), Vector2(ob["c"]), radius + float(ob["r"]))
				p = res3[0]
				v = res3[1]
		# cup walls (sides + bottom), open top
		var res_l := _collide_segment(p, v, Vector2(cup.position.x, cup.position.y), Vector2(cup.position.x + 14.0 * S, cup.end.y), radius)
		p = res_l[0]
		v = res_l[1]
		var res_r := _collide_segment(p, v, Vector2(cup.end.x, cup.position.y), Vector2(cup.end.x - 14.0 * S, cup.end.y), radius)
		p = res_r[0]
		v = res_r[1]
		# collected?
		if p.x > cup.position.x + 10.0 * S and p.x < cup.end.x - 10.0 * S and p.y > cup.position.y + 16.0 * S and p.y < cup.end.y:
			fill_count += 1
			total_score += 2
			score = total_score
			if fill_count % 30 == 0:
				play_sfx("splash", 1.1)
				burst(Vector2(cup_center.x, cup.position.y), col("accent"), 10, 180.0)
			if fill_count >= fill_target and not finished:
				_win()
			continue
		# stars
		for st in stars:
			if not bool(st["got"]) and p.distance_to(Vector2(st["p"])) < 40.0 * S:
				st["got"] = true
				total_score += 150
				score = total_score
				play_sfx("coin", 1.25)
				burst(Vector2(st["p"]), col("accent2"), 20, 280.0)
				floater(Vector2(st["p"]), "+150", col("accent2"))
		# walls / drain
		if p.x < radius:
			p.x = radius
			v.x = absf(v.x) * 0.4
		if p.x > W - radius:
			p.x = W - radius
			v.x = -absf(v.x) * 0.4
		if p.y > ground_y:
			splash_acc += 1.0
			continue
		part["p"] = p
		part["v"] = v
		kept.append(part)
	particles_w = kept
	if splash_acc >= 26.0:
		splash_acc = 0.0
		play_sfx("splash", 0.8)
	# lose check
	if not finished and spawned >= water_budget and particles_w.size() < 6:
		finished = true
		end_won = false
		end_timer = 0.8
		play_sfx("lose", 0.9)

func _win() -> void:
	finished = true
	end_won = true
	end_timer = 1.0
	var ink_bonus := int((ink_max - ink_used) / maxf(1.0, S)) / 4
	var water_bonus := (water_budget - spawned) / 8
	total_score += 400 + ink_bonus + water_bonus
	score = total_score
	play_sfx("splash", 1.3)
	burst(Vector2(cup_center.x, _cup_rect().position.y), col("accent"), 36, 380.0)
	set_hint("Cup full! Splashing success!")

func game_press(pos: Vector2) -> void:
	if finished or pos.y < top_y() + 70.0 * S:
		return
	if ink_used >= ink_max:
		set_hint("Out of ink! Tap CLEAR INK to redraw.")
		play_sfx("hit", 0.7)
		return
	drawing = true
	current_stroke = [pos]

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if not drawing or current_stroke.is_empty():
		return
	var last: Vector2 = current_stroke[current_stroke.size() - 1]
	var d := pos.distance_to(last)
	if d < 16.0 * S:
		return
	if ink_used + d > ink_max:
		set_hint("Out of ink! Tap CLEAR INK to redraw.")
		_end_stroke()
		return
	ink_used += d
	current_stroke.append(pos)

func game_release(_pos: Vector2) -> void:
	_end_stroke()

func _end_stroke() -> void:
	if drawing and current_stroke.size() > 1:
		strokes.append(current_stroke.duplicate())
		play_sfx("pop", 0.9)
	elif drawing and current_stroke.size() == 1:
		# a tap dot: tiny platform
		var p: Vector2 = current_stroke[0]
		strokes.append([p + Vector2(-24.0 * S, 0), p + Vector2(24.0 * S, 0)])
		ink_used += 48.0 * S
	current_stroke.clear()
	drawing = false

func game_button(id: String) -> bool:
	if id == "flow":
		if finished:
			return true
		flowing = not flowing
		play_sfx("splash" if flowing else "click", 1.1)
		if flowing and spawned >= water_budget:
			set_hint("The tap is dry — no water left!")
		return true
	if id == "clear_ink":
		strokes.clear()
		current_stroke.clear()
		drawing = false
		ink_used = 0.0
		play_sfx("pop", 0.8)
		set_hint("Ink cleared and refunded. Draw again!")
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_SPACE:
		game_button("flow")
	elif keycode == KEY_C:
		game_button("clear_ink")

func _draw_star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + float(i) * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, color)

func game_draw() -> void:
	# distant hills + ground
	draw_circle(Vector2(W * 0.18, H + 60.0 * S), 300.0 * S, Color(0, 0, 0, 0.14))
	draw_circle(Vector2(W * 0.82, H + 90.0 * S), 360.0 * S, Color(0, 0, 0, 0.12))
	draw_rect(Rect2(0, H - 64.0 * S, W, 64.0 * S), Color("#0d4a3a"))
	draw_rect(Rect2(0, H - 64.0 * S, W, 8.0 * S), Color("#2e9e6b"))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# meters
	var mx := W / 2.0 - 330.0 * S
	var my := top_y() + 78.0 * S
	chip(Rect2(mx, my, 320.0 * S, 50.0 * S), "INK  " + str(int(100.0 * (1.0 - ink_used / maxf(1.0, ink_max)))) + "%", 25.0)
	chip(Rect2(mx + 340.0 * S, my, 320.0 * S, 50.0 * S), "WATER  " + str(int(100.0 * float(water_budget - spawned) / float(water_budget))) + "%", 25.0)
	# obstacles (rocks)
	for ob in obstacles:
		if ob.has("rect"):
			var rect: Rect2 = ob["rect"]
			rr(rect, Color("#607d8b"), 18.0 * S, Color("#37474f"), 3)
			rr(Rect2(rect.position + Vector2(8, 5) * S, Vector2(rect.size.x - 16.0 * S, rect.size.y * 0.35)), Color(1, 1, 1, 0.18), 12.0 * S)
		else:
			var c: Vector2 = ob["c"]
			var r: float = ob["r"]
			draw_circle(c, r, Color("#607d8b"))
			draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.42, Color("#90a4ae"))
			draw_circle(c + Vector2(r * 0.35, r * 0.3), r * 0.25, Color("#455a64"))
	# stars
	for st in stars:
		var p: Vector2 = st["p"]
		if bool(st["got"]):
			_draw_star(p, 26.0 * S, Color(1, 1, 1, 0.22))
		else:
			var bob := sin(time * 2.6 + p.x * 0.01) * 6.0 * S
			draw_circle(p + Vector2(0, bob), 40.0 * S, Color(col("accent2"), 0.22))
			_draw_star(p + Vector2(0, bob), 30.0 * S, col("accent2"))
			_draw_star(p + Vector2(0, bob), 15.0 * S, Color("#fff3b0"))
	# drawn channels
	for stroke in strokes:
		_draw_stroke(stroke)
	if current_stroke.size() > 1:
		_draw_stroke(current_stroke)
	# faucet
	var sp := source_pos
	rr(Rect2(sp + Vector2(-86.0 * S, -34.0 * S), Vector2(104.0 * S, 34.0 * S)), Color("#90a4ae"), 10.0 * S, Color("#546e7a"), 2)
	rr(Rect2(sp + Vector2(-17.0 * S, -34.0 * S), Vector2(34.0 * S, 62.0 * S)), Color("#78909c"), 9.0 * S, Color("#546e7a"), 2)
	rr(Rect2(sp + Vector2(-22.0 * S, 20.0 * S), Vector2(44.0 * S, 14.0 * S)), Color("#546e7a"), 6.0 * S)
	var wheel_c := sp + Vector2(-52.0 * S, -52.0 * S)
	var wheel_a := time * (3.0 if flowing else 0.0)
	for i in 4:
		var a := wheel_a + float(i) * PI / 2.0
		draw_line(wheel_c, wheel_c + Vector2(cos(a), sin(a)) * 24.0 * S, col("accent2"), 7.0 * S)
	draw_circle(wheel_c, 10.0 * S, col("accent2"))
	if not flowing and not finished:
		draw_circle(sp + Vector2(0, 48.0 * S), 8.0 * S + sin(time * 4.0) * 2.0 * S, col("accent"))
	# water particles
	for part in particles_w:
		var p: Vector2 = part["p"]
		draw_circle(p, 8.5 * S, Color("#1e9be0", 0.92))
		draw_circle(p + Vector2(-2.5, -2.5) * S, 3.0 * S, Color(1, 1, 1, 0.65))
	# cup
	var cup := _cup_rect()
	var frac := clampf(float(fill_count) / float(maxi(1, fill_target)), 0.0, 1.0)
	var glass := PackedVector2Array([cup.position, Vector2(cup.end.x, cup.position.y),
		Vector2(cup.end.x - 14.0 * S, cup.end.y), Vector2(cup.position.x + 14.0 * S, cup.end.y)])
	draw_colored_polygon(glass, Color(0.8, 0.96, 1.0, 0.30))
	if frac > 0.01:
		var wy := lerpf(cup.end.y - 6.0 * S, cup.position.y + 12.0 * S, frac)
		var inset := lerpf(13.0, 3.0, frac) * S
		var wave := sin(time * 5.0) * 3.0 * S
		var water_poly := PackedVector2Array([Vector2(cup.position.x + inset, wy + wave),
			Vector2(cup_center.x, wy - wave), Vector2(cup.end.x - inset, wy + wave),
			Vector2(cup.end.x - 14.0 * S, cup.end.y - 4.0 * S), Vector2(cup.position.x + 14.0 * S, cup.end.y - 4.0 * S)])
		draw_colored_polygon(water_poly, Color("#1e9be0", 0.95))
	draw_polyline(PackedVector2Array([glass[0], glass[1], glass[2], glass[3], glass[0]]), Color.WHITE, 5.0 * S)
	chip(Rect2(cup_center.x - 86.0 * S, cup.position.y - 66.0 * S, 172.0 * S, 50.0 * S), "CUP  " + str(int(frac * 100.0)) + "%", 26.0)
	# controls
	var by := H - 64.0 * S - 96.0 * S
	add_button("flow", Rect2(margin(), by, 250.0 * S, 84.0 * S), "STOP FLOW" if flowing else "FLOW ▶", col("accent2") if flowing else Color("#1e9be0"), Color("#063a5e") if flowing else Color.WHITE, 34.0)
	add_button("clear_ink", Rect2(margin() + 270.0 * S, by, 250.0 * S, 84.0 * S), "CLEAR INK", Color(1, 1, 1, 0.2), Color.WHITE, 32.0)

func _draw_stroke(stroke: Array) -> void:
	if stroke.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in stroke:
		pts.append(Vector2(p))
	draw_polyline(pts, Color("#8d5a2b"), 15.0 * S)
	draw_polyline(pts, col("accent2"), 10.0 * S)
	draw_circle(pts[0], 6.0 * S, col("accent2"))
	draw_circle(pts[pts.size() - 1], 6.0 * S, col("accent2"))
