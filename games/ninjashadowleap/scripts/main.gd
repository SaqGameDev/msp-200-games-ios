extends "res://scripts/framework.gd"
# Ninja Shadow Leap — auto-run rooftops: tap to jump, wall-jump chimneys, air-dash gaps, shuriken lanterns.

var cam_x: float = 0.0 # world x at screen left
var py: float = 0.0 # player feet y (screen coords, roofs fixed heights)
var vy: float = 0.0
var grounded: bool = true
var coyote: float = 0.0
var wall_touch: int = 0 # -1 wall on left, +1 wall on right, 0 none
var dash_t: float = 0.0
var dash_cd: float = 0.0
var speed: float = 340.0
var hearts: int = 3
var scrolls_got: int = 0
var lanterns_hit: int = 0
var goal_m: int = 1000
var invuln: float = 0.0
var run_phase: float = 0.0
var roofs: Array = [] # {x,w,y}
var chimneys: Array = [] # {x,y,w,h} y = roof top it stands on
var scrolls: Array = [] # {x,y,got}
var lanterns: Array = [] # {x,y,hit}
var stars: Array = [] # shurikens {p,v,target} screen coords, target dict or {}
var gen_x: float = 0.0
var banner: String = ""
var banner_t: float = 0.0
var throw_cd: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Ninja Shadow Leap",
		"tagline": "Wall-jump the chimneys, dash the gaps, chase the moon!",
		"howto": "You auto-run across moonlit rooftops. Tap (or SPACE) to jump. When you slide against a chimney wall, tap again to WALL-JUMP off it. Tap the right side of the screen or the DASH button for an air dash that carries you over wide gaps.\n\nTap a glowing lantern — or press T — to throw a shuriken at it. Collect golden scrolls along the way.\n\nFalling into an alley costs a heart and drops you on the next roof. Reach the goal distance before your hearts run out. Every level runs faster and farther!",
		"seed": 7909, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 587.3, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#141033"), "bg_bottom": Color("#3d2b63"), "accent": Color("#ff4757"), "accent2": Color("#ffd60a"), "panel": Color("#170f33")},
		"over_demo": "The rooftops claimed another shadow. Wall-jump chimneys and save your dash for wide gaps!",
	}

func player_sx() -> float:
	return W * 0.28

func player_wx() -> float:
	return cam_x + player_sx()

func dist_m() -> int:
	return int(cam_x / 50.0)

func game_start() -> void:
	goal_m = 750 + level * 300
	speed = (320.0 + level * 22.0) * S
	cam_x = 0.0
	hearts = 3
	scrolls_got = 0
	lanterns_hit = 0
	vy = 0.0
	grounded = true
	coyote = 0.0
	wall_touch = 0
	dash_t = 0.0
	dash_cd = 0.0
	invuln = 0.0
	throw_cd = 0.0
	roofs.clear()
	chimneys.clear()
	scrolls.clear()
	lanterns.clear()
	stars.clear()
	# starting roof, long and safe
	roofs.append({"x": -200.0, "w": 900.0 * S, "y": H * 0.68})
	py = H * 0.68
	gen_x = 700.0 * S
	_generate_ahead()
	banner = "LEVEL " + str(level) + " — RUN " + str(goal_m) + "m!"
	banner_t = 2.2
	set_hint("Tap to jump — tap a lantern to throw a shuriken!")

func _generate_ahead() -> void:
	var horizon: float = cam_x + W + 1400.0 * S
	while gen_x < horizon:
		var gap: float = rng.randf_range(80.0, 150.0 + level * 8.0) * S
		gap = minf(gap, 205.0 * S)
		var roof_w: float = rng.randf_range(330.0, 640.0) * S
		var roof_y: float = rng.randf_range(H * 0.52, H * 0.74)
		var rx: float = gen_x + gap
		roofs.append({"x": rx, "w": roof_w, "y": roof_y})
		# chimney on many roofs (wall-jump playground)
		if rng.randf() < 0.72:
			var cw: float = rng.randf_range(64.0, 92.0) * S
			var ch: float = rng.randf_range(110.0, 190.0) * S
			var cx0: float = rx + rng.randf_range(90.0, maxf(100.0, roof_w - cw - 60.0 * S))
			chimneys.append({"x": cx0, "y": roof_y, "w": cw, "h": ch})
		# scroll arc over the gap or along the roof
		if rng.randf() < 0.8:
			var base_x: float = gen_x + gap * 0.5 if rng.randf() < 0.5 else rx + roof_w * 0.5
			var base_y: float = roof_y - rng.randf_range(90.0, 170.0) * S
			for i in 3:
				scrolls.append({"x": base_x + (i - 1) * 64.0 * S, "y": base_y - (26.0 * S if i == 1 else 0.0), "got": false})
		# lantern target floating above roof / gap
		if rng.randf() < 0.62:
			lanterns.append({"x": rx + rng.randf_range(60.0, roof_w - 60.0 * S),
				"y": roof_y - rng.randf_range(150.0, 240.0) * S, "hit": false})
		gen_x = rx + roof_w

func _roof_at(wx: float) -> Dictionary:
	for r in roofs:
		if wx >= float(r["x"]) and wx <= float(r["x"]) + float(r["w"]):
			return r
	return {}

func _jump() -> void:
	if grounded or coyote > 0.0:
		vy = -840.0 * S
		grounded = false
		coyote = 0.0
		play_sfx("bounce", 1.15)
		burst(Vector2(player_sx(), py), Color(1, 1, 1, 0.6), 8, 150.0)
	elif wall_touch != 0:
		vy = -880.0 * S
		dash_t = maxf(dash_t, 0.16) # kick away from the wall
		wall_touch = 0
		play_sfx("bounce", 1.45)
		floater(Vector2(player_sx(), py - 120.0 * S), "WALL JUMP!", col("accent2"))
		burst(Vector2(player_sx(), py - 60.0 * S), col("accent2"), 10, 200.0)

func _dash() -> void:
	if dash_cd > 0.0:
		return
	dash_cd = 1.15
	dash_t = 0.30
	if not grounded:
		vy = minf(vy, -60.0 * S) # air dash levels you out
	play_sfx("shoot", 1.3)
	burst(Vector2(player_sx() - 30.0 * S, py - 55.0 * S), col("accent"), 12, 220.0)

func _throw_at(lantern: Dictionary) -> void:
	if throw_cd > 0.0 or lantern.is_empty() or bool(lantern.get("hit", true)):
		return
	throw_cd = 0.35
	var from := Vector2(player_sx() + 26.0 * S, py - 78.0 * S)
	var to := Vector2(float(lantern["x"]) - cam_x, float(lantern["y"]))
	stars.append({"p": from, "v": (to - from).normalized() * 950.0 * S, "target": lantern})
	play_sfx("shoot", 1.6)

func _throw_nearest() -> void:
	var best_l: Dictionary = {}
	var best_d: float = 620.0 * S
	for l in lanterns:
		if bool(l["hit"]):
			continue
		var sx: float = float(l["x"]) - cam_x
		if sx < player_sx() - 40.0 * S:
			continue
		var d: float = Vector2(sx, float(l["y"])).distance_to(Vector2(player_sx(), py - 70.0 * S))
		if d < best_d:
			best_d = d
			best_l = l
	if not best_l.is_empty():
		_throw_at(best_l)
	else:
		set_hint("No lantern in range!")

func game_button(id: String) -> bool:
	if id == "jump":
		_jump()
		return true
	if id == "dash":
		_dash()
		return true
	if id == "throw":
		_throw_nearest()
		return true
	return false

func game_press(p: Vector2) -> void:
	# tap a lantern to throw at it
	for l in lanterns:
		if bool(l["hit"]):
			continue
		var lp := Vector2(float(l["x"]) - cam_x, float(l["y"]))
		if p.distance_to(lp) < 78.0 * S:
			_throw_at(l)
			return
	if p.x > W * 0.68:
		_dash()
	else:
		_jump()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_SPACE or k == KEY_W or k == KEY_UP:
		_jump()
	elif k == KEY_D or k == KEY_RIGHT or k == KEY_SHIFT:
		_dash()
	elif k == KEY_T or k == KEY_F:
		_throw_nearest()

func game_update(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	throw_cd = maxf(0.0, throw_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	coyote = maxf(0.0, coyote - delta)
	run_phase += delta * (11.0 if grounded else 4.0)
	# forward motion (dash = burst of speed)
	var cur_speed: float = speed
	if dash_t > 0.0:
		dash_t -= delta
		cur_speed = speed * 1.85
	cam_x += cur_speed * delta
	_generate_ahead()
	var wx: float = player_wx()
	# chimney collision: land on top, or slide on the side (wall-jump)
	wall_touch = 0
	var floor_y: float = 99999.0
	var roof: Dictionary = _roof_at(wx)
	if not roof.is_empty():
		floor_y = float(roof["y"])
	for ch in chimneys:
		var cx0: float = float(ch["x"])
		var cw: float = float(ch["w"])
		var top: float = float(ch["y"]) - float(ch["h"])
		if wx > cx0 - 26.0 * S and wx < cx0 + cw + 26.0 * S:
			if py <= top + 26.0 * S and vy >= -60.0 * S:
				floor_y = minf(floor_y, top)
			elif py > top + 26.0 * S and py - 105.0 * S < float(ch["y"]):
				# body against chimney side
				if wx < cx0 + cw * 0.5:
					wall_touch = 1
					cam_x = cx0 - 26.0 * S - player_sx() # stop at the wall, slide down
				else:
					wall_touch = -1
	# vertical physics
	if grounded:
		if floor_y > 9000.0 or py < floor_y - 4.0 * S:
			grounded = false
			coyote = 0.11
			vy = 0.0
		else:
			py = floor_y
	if not grounded:
		var grav: float = 1950.0 * S
		if wall_touch != 0 and vy > 0.0:
			vy = minf(vy + grav * delta, 210.0 * S) # wall slide
			if rng.randf() < delta * 14.0:
				burst(Vector2(player_sx() + wall_touch * 28.0 * S, py - 60.0 * S), Color(1, 0.85, 0.4, 0.8), 2, 90.0)
		else:
			vy += grav * delta
		py += vy * delta
		if vy >= 0.0 and floor_y < 9000.0 and py >= floor_y:
			py = floor_y
			vy = 0.0
			grounded = true
			play_sfx("pop", 0.8)
			burst(Vector2(player_sx(), py), Color(1, 1, 1, 0.5), 7, 130.0)
	# fell into an alley
	if py > H + 30.0 * S:
		hearts -= 1
		add_shake(13.0)
		play_sfx("explode", 0.9)
		if hearts <= 0:
			finish_game(false, "You ran " + str(dist_m()) + "m of " + str(goal_m) + "m with " + str(scrolls_got) + " scrolls and " + str(lanterns_hit) + " lanterns lit by shuriken.")
			return
		floater(Vector2(W * 0.5, H * 0.4), "HEART LOST! " + str(hearts) + " LEFT", Color("#ff8a8a"))
		# respawn on the next roof ahead
		var respawn: Dictionary = {}
		for r in roofs:
			if float(r["x"]) + float(r["w"]) > wx + 60.0 * S:
				respawn = r
				break
		if not respawn.is_empty():
			cam_x = float(respawn["x"]) + 70.0 * S - player_sx()
			py = float(respawn["y"]) - 160.0 * S
		else:
			py = H * 0.4
		vy = 0.0
		grounded = false
		invuln = 1.6
	# scrolls
	for sc in scrolls:
		if bool(sc["got"]):
			continue
		var sp := Vector2(float(sc["x"]) - cam_x, float(sc["y"]))
		if sp.distance_to(Vector2(player_sx(), py - 60.0 * S)) < 58.0 * S:
			sc["got"] = true
			scrolls_got += 1
			add_score(60)
			play_sfx("coin", 1.2)
			burst(sp, col("accent2"), 12, 220.0)
			floater(sp, "+60 SCROLL", col("accent2"))
	# shurikens fly to their lantern (homing slightly so taps feel fair)
	var dead_stars: Array = []
	for st in stars:
		var target: Dictionary = st["target"]
		if not target.is_empty() and not bool(target.get("hit", true)):
			var tp := Vector2(float(target["x"]) - cam_x, float(target["y"]))
			var want: Vector2 = (tp - Vector2(st["p"])).normalized() * 950.0 * S
			st["v"] = Vector2(st["v"]).lerp(want, 0.35)
			if Vector2(st["p"]).distance_to(tp) < 42.0 * S:
				target["hit"] = true
				lanterns_hit += 1
				add_score(110)
				play_sfx("match", 1.25)
				burst(tp, Color("#ffb703"), 24, 340.0)
				floater(tp, "LANTERN! +110", Color("#ffb703"))
				dead_stars.append(st)
				continue
		st["p"] = Vector2(st["p"]) + Vector2(st["v"]) * delta
		if Vector2(st["p"]).x > W + 80.0 * S or Vector2(st["p"]).y < -80.0 * S:
			dead_stars.append(st)
	for st in dead_stars:
		stars.erase(st)
	# prune behind
	roofs = roofs.filter(func(r): return float(r["x"]) + float(r["w"]) > cam_x - 300.0 * S)
	chimneys = chimneys.filter(func(c): return float(c["x"]) + float(c["w"]) > cam_x - 300.0 * S)
	scrolls = scrolls.filter(func(s): return float(s["x"]) > cam_x - 200.0 * S)
	lanterns = lanterns.filter(func(l): return float(l["x"]) > cam_x - 200.0 * S)
	# distance score trickle + win
	if dist_m() >= goal_m:
		add_score(hearts * 200 + scrolls_got * 15 + lanterns_hit * 20)
		finish_game(true, "Goal reached: " + str(goal_m) + "m across the rooftops with " + str(hearts) + " hearts, " + str(scrolls_got) + " scrolls and " + str(lanterns_hit) + " lanterns!")

func setup_demo() -> void:
	score = 1240
	hearts = 3
	scrolls_got = 7
	lanterns_hit = 4
	cam_x = 2600.0 * S
	roofs = [
		{"x": cam_x - 500.0 * S, "w": 980.0 * S, "y": H * 0.70},
		{"x": cam_x + 640.0 * S, "w": 560.0 * S, "y": H * 0.60},
		{"x": cam_x + 1360.0 * S, "w": 700.0 * S, "y": H * 0.68},
	]
	chimneys = [
		{"x": cam_x + 180.0 * S, "y": H * 0.70, "w": 78.0 * S, "h": 150.0 * S},
		{"x": cam_x + 900.0 * S, "y": H * 0.60, "w": 84.0 * S, "h": 175.0 * S},
	]
	scrolls = [
		{"x": cam_x + 520.0 * S, "y": H * 0.52, "got": false},
		{"x": cam_x + 584.0 * S, "y": H * 0.48, "got": false},
		{"x": cam_x + 648.0 * S, "y": H * 0.52, "got": false},
	]
	lanterns = [
		{"x": cam_x + 760.0 * S, "y": H * 0.34, "hit": false},
		{"x": cam_x + 1120.0 * S, "y": H * 0.40, "hit": false},
	]
	gen_x = cam_x + 2060.0 * S
	py = H * 0.50
	vy = -260.0 * S
	grounded = false
	dash_t = 0.18
	banner_t = 0.0
	stars = [{"p": Vector2(player_sx() + 190.0 * S, H * 0.42), "v": Vector2(760, -190) * S, "target": lanterns[0]}]

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#1d1440"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.58), r * 0.30, Color("#f4f1de"))
	draw_circle(c + Vector2(r * 0.42, -r * 0.66), r * 0.26, Color("#1d1440"))
	# rooftops
	_draw_roof(Rect2(c + Vector2(-r * 1.05, r * 0.42), Vector2(r * 1.25, r * 0.75)), 0.0)
	_draw_roof(Rect2(c + Vector2(r * 0.42, r * 0.58), Vector2(r * 0.85, r * 0.6)), 0.0)
	rr(Rect2(c + Vector2(-r * 0.72, -r * 0.05), Vector2(r * 0.30, r * 0.5)), Color("#5d4037"), r * 0.04)
	_draw_ninja(c + Vector2(-r * 0.05, r * 0.18), r * 0.52, true)
	_draw_lantern(c + Vector2(r * 0.78, -r * 0.18), r * 0.22, false)
	_draw_shuriken(c + Vector2(r * 0.42, -r * 0.34), r * 0.16)

func _draw_roof(rect: Rect2, seed_off: float) -> void:
	# building body
	rr(Rect2(rect.position + Vector2(6.0 * S, 26.0 * S), Vector2(rect.size.x - 12.0 * S, rect.size.y + 260.0 * S)), Color("#241a45"), 6.0 * S)
	# lit windows
	var wr := RandomNumberGenerator.new()
	wr.seed = int(rect.position.x + seed_off * 1000.0) + 7909
	for i in 8:
		var wp := rect.position + Vector2(wr.randf_range(24.0, maxf(30.0, rect.size.x - 54.0 * S)),
			wr.randf_range(70.0, 210.0) * S)
		if wp.y < bottom_y() - 120.0 * S:
			rr(Rect2(wp, Vector2(26, 34) * S), Color(1.0, 0.82, 0.4, wr.randf_range(0.35, 0.9)), 4.0 * S)
	# tiled roof slab with upturned eaves
	var top_y0: float = rect.position.y
	draw_colored_polygon(PackedVector2Array([
		Vector2(rect.position.x - 16.0 * S, top_y0 + 8.0 * S), Vector2(rect.position.x + 26.0 * S, top_y0 - 20.0 * S),
		Vector2(rect.position.x + rect.size.x - 26.0 * S, top_y0 - 20.0 * S), Vector2(rect.position.x + rect.size.x + 16.0 * S, top_y0 + 8.0 * S),
		Vector2(rect.position.x + rect.size.x, top_y0 + 30.0 * S), Vector2(rect.position.x, top_y0 + 30.0 * S)]), Color("#37474f"))
	rr(Rect2(rect.position + Vector2(0, -6.0 * S), Vector2(rect.size.x, 16.0 * S)), Color("#455a64"), 7.0 * S)
	var tx: float = rect.position.x + 22.0 * S
	while tx < rect.position.x + rect.size.x - 10.0 * S:
		draw_arc(Vector2(tx, top_y0 + 16.0 * S), 15.0 * S, 0, PI, 12, Color(0, 0, 0, 0.28), 4.0 * S)
		tx += 34.0 * S

func _draw_chimney(sx: float, roof_y: float, w: float, h: float) -> void:
	var rect := Rect2(sx, roof_y - h, w, h + 8.0 * S)
	rr(rect, Color("#6d4c41"), 6.0 * S, Color(0, 0, 0, 0.35), 2)
	var by: float = rect.position.y + 18.0 * S
	while by < roof_y - 8.0 * S:
		draw_line(Vector2(sx + 4.0 * S, by), Vector2(sx + w - 4.0 * S, by), Color(0, 0, 0, 0.25), 3.0 * S)
		by += 24.0 * S
	rr(Rect2(sx - 8.0 * S, roof_y - h - 16.0 * S, w + 16.0 * S, 22.0 * S), Color("#4e342e"), 6.0 * S)
	# smoke puffs
	for i in 3:
		var t: float = fmod(time * 0.5 + i * 0.33, 1.0)
		draw_circle(Vector2(sx + w / 2.0 + sin(time * 2.0 + i * 2.0) * 10.0 * S - t * 26.0 * S,
			roof_y - h - 34.0 * S - t * 66.0 * S), (12.0 + t * 20.0) * S, Color(1, 1, 1, 0.30 * (1.0 - t)))

func _draw_lantern(p: Vector2, r: float, hit: bool) -> void:
	if hit:
		return
	var sway: float = sin(time * 2.6 + p.x * 0.01) * r * 0.14
	var c: Vector2 = p + Vector2(sway, 0)
	draw_circle(c, r * 1.65, Color(1.0, 0.72, 0.25, 0.22 + 0.08 * sin(time * 5.0 + p.x)))
	draw_line(c + Vector2(0, -r * 1.5), c + Vector2(0, -r * 0.95), Color(1, 1, 1, 0.6), 3.0 * S)
	draw_circle(c, r, Color("#ff8a3d"))
	for fx in [-0.62, -0.3, 0.0, 0.3, 0.62]:
		var hh: float = r * sqrt(maxf(0.05, 1.0 - fx * fx))
		draw_line(c + Vector2(fx * r, -hh), c + Vector2(fx * r, hh), Color("#c85a12"), r * 0.09)
	rr(Rect2(c + Vector2(-r * 0.42, -r * 1.14), Vector2(r * 0.84, r * 0.24)), Color("#8d3b06"), r * 0.08)
	rr(Rect2(c + Vector2(-r * 0.42, r * 0.90), Vector2(r * 0.84, r * 0.24)), Color("#8d3b06"), r * 0.08)
	draw_circle(c, r * 0.34, Color("#ffe9a8"))
	text_center("灯", c, r * 0.85, Color("#8d3b06"), r * 1.6)

func _draw_scroll(p: Vector2, r: float) -> void:
	var bob: float = sin(time * 3.4 + p.x * 0.02) * 5.0 * S
	var c: Vector2 = p + Vector2(0, bob)
	draw_circle(c, r * 1.5, Color(1.0, 0.84, 0.0, 0.20))
	rr(Rect2(c + Vector2(-r * 0.55, -r * 0.95), Vector2(r * 1.1, r * 1.9)), Color("#f7ead1"), r * 0.28, Color("#b8860b"), 2)
	rr(Rect2(c + Vector2(-r * 0.72, -r * 1.08), Vector2(r * 1.44, r * 0.30)), Color("#8d5a2b"), r * 0.14)
	rr(Rect2(c + Vector2(-r * 0.72, r * 0.78), Vector2(r * 1.44, r * 0.30)), Color("#8d5a2b"), r * 0.14)
	draw_circle(c, r * 0.34, col("accent"))
	text_center("忍", c, r * 0.72, Color.WHITE, r * 1.4)

func _draw_shuriken(p: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a: float = time * 22.0 + i * PI / 4.0
		var rad: float = r if i % 2 == 0 else r * 0.42
		pts.append(p + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, Color("#cfd8dc"))
	draw_circle(p, r * 0.26, Color("#37474f"))

func _draw_ninja(feet: Vector2, s: float, airborne: bool) -> void:
	var blink: bool = invuln > 0.0 and int(time * 14.0) % 2 == 0
	var suit: Color = Color(0.16, 0.16, 0.30, 0.45) if blink else Color("#23233f")
	var hip: Vector2 = feet + Vector2(0, -s * 0.95)
	var chest: Vector2 = feet + Vector2(s * 0.16, -s * 1.70)
	var head: Vector2 = feet + Vector2(s * 0.24, -s * 2.18)
	# flowing scarf
	var scarf := PackedVector2Array()
	for i in 6:
		var t: float = float(i) / 5.0
		scarf.append(head + Vector2(-s * (0.25 + t * 1.25), s * (0.18 + sin(time * 9.0 - t * 5.0) * 0.16 + t * 0.35)))
	draw_polyline(scarf, col("accent"), s * 0.30)
	# legs: run cycle / tucked in air
	for sgn in [1.0, -1.0]:
		var foot: Vector2
		if airborne:
			foot = feet + Vector2(sgn * s * 0.38, -s * (0.30 if sgn > 0 else 0.62))
		else:
			var ph: float = run_phase + (0.0 if sgn > 0 else PI)
			foot = feet + Vector2(cos(ph) * s * 0.62, -maxf(0.0, sin(ph)) * s * 0.42)
		var knee: Vector2 = hip.lerp(foot, 0.55) + Vector2(s * 0.22, -s * 0.05)
		draw_line(hip, knee, suit, s * 0.36)
		draw_line(knee, foot, suit.lightened(0.12), s * 0.30)
		rr(Rect2(foot + Vector2(-s * 0.10, -s * 0.13), Vector2(s * 0.46, s * 0.15)), Color("#14142a"), s * 0.06)
	# torso + belt + strap
	draw_line(hip, chest, suit, s * 0.78)
	draw_line(hip + Vector2(-s * 0.3, s * 0.05), hip + Vector2(s * 0.34, -s * 0.12), col("accent"), s * 0.24)
	draw_line(chest + Vector2(-s * 0.28, -s * 0.3), hip + Vector2(s * 0.3, s * 0.05), Color("#8d5a2b"), s * 0.18)
	# katana on back
	draw_line(chest + Vector2(-s * 0.42, -s * 0.55), hip + Vector2(s * 0.28, s * 0.28), Color("#cfd8dc"), s * 0.11)
	draw_circle(chest + Vector2(-s * 0.42, -s * 0.55), s * 0.13, col("accent2"))
	# arms pumping / reaching
	for sgn in [1.0, -1.0]:
		var ph2: float = run_phase + (PI if sgn > 0 else 0.0)
		var hand: Vector2 = chest + Vector2(cos(ph2) * s * 0.55 + s * 0.18, s * 0.52 - maxf(0.0, sin(ph2)) * s * 0.2) if not airborne else chest + Vector2(sgn * s * 0.62, s * 0.28)
		var elbow: Vector2 = chest.lerp(hand, 0.55) + Vector2(0, s * 0.22)
		draw_line(chest, elbow, suit, s * 0.30)
		draw_line(elbow, hand, suit.lightened(0.12), s * 0.26)
		draw_circle(hand, s * 0.16, Color("#f2c49b"))
	# head: mask, eyes, headband tails
	draw_circle(head, s * 0.40, suit)
	rr(Rect2(head + Vector2(-s * 0.06, -s * 0.20), Vector2(s * 0.46, s * 0.30)), Color("#f2c49b"), s * 0.13)
	draw_circle(head + Vector2(s * 0.24, -s * 0.06), s * 0.075, Color("#14142a"))
	draw_line(head + Vector2(s * 0.10, -s * 0.22), head + Vector2(s * 0.38, -s * 0.14), Color("#14142a"), s * 0.09)
	rr(Rect2(head + Vector2(-s * 0.42, -s * 0.46), Vector2(s * 0.84, s * 0.24)), col("accent"), s * 0.10)
	draw_circle(head + Vector2(s * 0.05, -s * 0.34), s * 0.11, Color("#cfd8dc"))
	if dash_t > 0.0:
		for i in 4:
			var ly: float = feet.y - s * (0.5 + i * 0.5)
			draw_line(Vector2(feet.x - s * 1.7, ly), Vector2(feet.x - s * 0.7, ly), Color(1, 1, 1, 0.45), s * 0.10)

func game_draw() -> void:
	# moon + parallax pagoda silhouettes
	var moon := Vector2(W * 0.82, top_y() + 130.0 * S)
	draw_circle(moon, 74.0 * S, Color(0.96, 0.94, 0.86, 0.20))
	draw_circle(moon, 56.0 * S, Color("#f4f1de"))
	draw_circle(moon + Vector2(-18, 10) * S, 11.0 * S, Color(0, 0, 0, 0.10))
	draw_circle(moon + Vector2(20, -14) * S, 8.0 * S, Color(0, 0, 0, 0.10))
	for layer in 2:
		var par: float = 0.25 + layer * 0.3
		var base_y: float = H * (0.72 + layer * 0.08)
		var colr: Color = Color(0.13, 0.09, 0.28, 0.75) if layer == 0 else Color(0.09, 0.06, 0.20, 0.9)
		var off: float = fmod(cam_x * par, 420.0 * S)
		for i in 5:
			var bx: float = i * 420.0 * S - off - 120.0 * S
			rr(Rect2(bx, base_y - 190.0 * S, 190.0 * S, 240.0 * S), colr, 6.0 * S)
			for tier in 3:
				var tw: float = (250.0 - tier * 52.0) * S
				var ty: float = base_y - (190.0 + tier * 62.0) * S
				draw_colored_polygon(PackedVector2Array([Vector2(bx + 95.0 * S - tw / 2.0, ty), Vector2(bx + 95.0 * S, ty - 34.0 * S),
					Vector2(bx + 95.0 * S + tw / 2.0, ty), Vector2(bx + 95.0 * S + tw / 2.0 - 22.0 * S, ty + 18.0 * S),
					Vector2(bx + 95.0 * S - tw / 2.0 + 22.0 * S, ty + 18.0 * S)]), colr)
	# roofs, chimneys, pickups, targets
	for r in roofs:
		var sx: float = float(r["x"]) - cam_x
		if sx > W + 60.0 * S or sx + float(r["w"]) < -60.0 * S:
			continue
		_draw_roof(Rect2(sx, float(r["y"]), float(r["w"]), 120.0 * S), float(r["x"]) * 0.001)
	for ch in chimneys:
		var sx2: float = float(ch["x"]) - cam_x
		if sx2 > W + 80.0 * S or sx2 + float(ch["w"]) < -80.0 * S:
			continue
		_draw_chimney(sx2, float(ch["y"]), float(ch["w"]), float(ch["h"]))
		if wall_touch != 0 and absf(sx2 - player_sx()) < 90.0 * S:
			text_center("TAP: WALL JUMP!", Vector2(player_sx(), py - 190.0 * S), 26.0 * S, col("accent2"), 320.0 * S)
	for sc in scrolls:
		if not bool(sc["got"]):
			var sp := Vector2(float(sc["x"]) - cam_x, float(sc["y"]))
			if sp.x > -60.0 * S and sp.x < W + 60.0 * S:
				_draw_scroll(sp, 24.0 * S)
	for l in lanterns:
		if not bool(l["hit"]):
			var lp := Vector2(float(l["x"]) - cam_x, float(l["y"]))
			if lp.x > -80.0 * S and lp.x < W + 80.0 * S:
				_draw_lantern(lp, 30.0 * S, false)
	for st in stars:
		_draw_shuriken(Vector2(st["p"]), 19.0 * S)
	# ninja + shadow
	var roof_under: Dictionary = _roof_at(player_wx())
	if not roof_under.is_empty():
		draw_circle(Vector2(player_sx(), float(roof_under["y"]) + 8.0 * S), 40.0 * S, Color(0, 0, 0, 0.32))
	_draw_ninja(Vector2(player_sx(), py), 52.0 * S, not grounded)
	# HUD
	hud("SCORE  " + str(score), str(dist_m()) + "m / " + str(goal_m) + "m")
	var bw: float = W - 2.0 * margin()
	var prog := Rect2(margin(), top_y() + 68.0 * S, bw * 0.62, 26.0 * S)
	rr(prog, Color(0, 0, 0, 0.45), 13.0 * S)
	rr(Rect2(prog.position + Vector2(3, 3) * S, Vector2((prog.size.x - 6.0 * S) * clampf(float(dist_m()) / float(maxi(goal_m, 1)), 0.0, 1.0), prog.size.y - 6.0 * S)), col("accent"), 10.0 * S)
	text_center("DISTANCE", prog.get_center(), 19.0 * S, Color.WHITE, prog.size.x)
	# hearts + counts
	for i in 3:
		var hx: float = margin() + bw * 0.66 + i * 44.0 * S
		var hc: Color = Color("#ff4757") if i < hearts else Color(0, 0, 0, 0.4)
		draw_circle(Vector2(hx - 9.0 * S, top_y() + 76.0 * S), 11.0 * S, hc)
		draw_circle(Vector2(hx + 9.0 * S, top_y() + 76.0 * S), 11.0 * S, hc)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 19.0 * S, top_y() + 80.0 * S), Vector2(hx + 19.0 * S, top_y() + 80.0 * S),
			Vector2(hx, top_y() + 106.0 * S)]), hc)
	text_right("Scrolls " + str(scrolls_got) + "   Lanterns " + str(lanterns_hit), Vector2(W - margin(), top_y() + 122.0 * S), 24.0 * S, Color(1, 1, 1, 0.9))
	if banner_t > 0.0:
		text_center(banner, Vector2(W * 0.5, top_y() + 168.0 * S), 40.0 * S, Color.WHITE, W - 60.0 * S)
	# buttons above hint area
	var by: float = bottom_y() - 196.0 * S
	add_button("jump", Rect2(margin(), by, 270.0 * S, 84.0 * S), "▲ JUMP", col("accent"), Color.WHITE, 34.0)
	add_button("throw", Rect2(W * 0.5 - 135.0 * S, by, 270.0 * S, 84.0 * S), "✦ SHURIKEN", Color("#546e7a"), Color.WHITE, 30.0)
	var dash_label: String = "DASH ▶" if dash_cd <= 0.0 else "DASH " + str(int(ceil(dash_cd))) + "s"
	add_button("dash", Rect2(W - margin() - 270.0 * S, by, 270.0 * S, 84.0 * S), dash_label,
		col("accent2") if dash_cd <= 0.0 else Color(0.4, 0.4, 0.45, 0.9), Color("#3d2c07") if dash_cd <= 0.0 else Color.WHITE, 34.0)
