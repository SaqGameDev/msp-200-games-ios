extends "res://scripts/framework.gd"
# Jungle Temple Runner — pseudo-3D three-lane dash ahead of a rolling boulder.

var lane: int = 0 # -1, 0, 1
var lane_f: float = 0.0
var jump_h: float = 0.0
var jump_v: float = 0.0
var sliding: float = 0.0
var dist_m: float = 0.0
var dist_goal: float = 900.0
var scroll_z: float = 0.0
var spawn_t: float = 0.0
var boulder_gap: float = 100.0 # 100 = far behind, 0 = caught
var invuln_t: float = 0.0
var run_phase: float = 0.0
var obstacles: Array = [] # {lane,z,kind} barrier/vine/spikes/block
var gems: Array = [] # {lane,z,high,taken}
var swipe_acc := Vector2.ZERO

func config() -> Dictionary:
	return {
		"title": "Jungle Temple Runner",
		"tagline": "Grab the idol and outrun the boulder!",
		"howto": "You grabbed the golden idol — now run! Tap the left or right side of the screen (or ◀ ▶) to switch lanes. Tap the middle (or swipe up / SPACE) to jump stone barriers and spike traps. Swipe down (or ▼) to slide under hanging vines.\n\nStone blocks fill a whole lane — switch lanes to dodge them. Every stumble lets the rolling boulder gain on you; run clean and you'll pull away again.\n\nCollect idol gems and reach the temple exit before the boulder catches you!",
		"seed": 8414, "sfx_base": 349.0,
		"music_notes": [220.0, 261.6, 329.6, 440.0, 329.6, 261.6],
		"palette": {"bg_top": Color("#0b3d2e"), "bg_bottom": Color("#14532d"), "accent": Color("#f59e0b"), "accent2": Color("#34d399"), "panel": Color("#07271c")},
		"over_demo": "The boulder rumbled to a stop... right where you were standing. Ouch.",
	}

func horizon_y() -> float:
	return H * 0.30

func player_y() -> float:
	return H * 0.86

func z_speed() -> float:
	return 0.32 + level * 0.028 + minf(dist_m * 0.00006, 0.14)

# Project lane (-1..1 float) and depth z (1 far .. 0 at player) to screen.
func proj(lane_v: float, z: float) -> Vector2:
	var t := clampf(1.0 - z, 0.0, 1.12)
	var y := horizon_y() + (player_y() + 40.0 * S - horizon_y()) * pow(t, 2.1)
	var x := W * 0.5 + lane_v * W * 0.30 * (0.14 + 0.86 * t)
	return Vector2(x, y)

func proj_scale(z: float) -> float:
	var t := clampf(1.0 - z, 0.0, 1.12)
	return (0.22 + 0.98 * pow(t, 1.6)) * S

func game_start() -> void:
	lane = 0
	lane_f = 0.0
	jump_h = 0.0
	jump_v = 0.0
	sliding = 0.0
	dist_m = 0.0
	dist_goal = 750.0 + level * 240.0
	scroll_z = 0.0
	spawn_t = 1.1
	boulder_gap = 100.0
	invuln_t = 0.0
	obstacles.clear()
	gems.clear()
	swipe_acc = Vector2.ZERO
	set_hint("Tap sides to switch lanes — middle to jump!")

func _spawn_row() -> void:
	var roll := rng.randf()
	if roll < 0.30:
		# gem trail in one lane
		var gl := rng.randi_range(-1, 1)
		var high := rng.randf() < 0.35
		for i in 4:
			gems.append({"lane": gl, "z": 1.0 + i * 0.09, "high": high, "taken": false})
		return
	var kind := "barrier"
	var r2 := rng.randf()
	if r2 < 0.30:
		kind = "barrier"
	elif r2 < 0.55:
		kind = "vine"
	elif r2 < 0.78:
		kind = "spikes"
	else:
		kind = "block"
	var lanes := [-1, 0, 1]
	lanes.shuffle()
	var count := 1
	if level >= 2 and rng.randf() < 0.30 + level * 0.05:
		count = 2 # never block all three lanes
	for i in count:
		var k := kind
		if i == 1 and rng.randf() < 0.5:
			k = ["barrier", "vine", "spikes"][rng.randi_range(0, 2)]
		obstacles.append({"lane": lanes[i], "z": 1.0, "kind": k})
	if rng.randf() < 0.45:
		gems.append({"lane": lanes[count], "z": 1.0, "high": false, "taken": false})

func _switch_lane(dir: int) -> void:
	var nl := clampi(lane + dir, -1, 1)
	if nl != lane:
		lane = nl
		play_sfx("pop", 1.2)

func _jump() -> void:
	if jump_h <= 0.0 and sliding <= 0.0:
		jump_v = 980.0 * S
		jump_h = 1.0
		play_sfx("bounce", 1.2)

func _slide() -> void:
	if jump_h > 0.0:
		jump_v = -1500.0 * S
	sliding = 0.62
	play_sfx("splash", 1.6)

func _stumble(msg: String) -> void:
	if invuln_t > 0.0:
		return
	invuln_t = 1.3
	boulder_gap -= 36.0
	add_shake(12.0)
	play_sfx("hit", 0.8)
	var p := Vector2(proj(lane_f, 0.0).x, player_y() - 90.0 * S)
	burst(p, Color("#ffb703"), 18, 300.0)
	floater(p + Vector2(0, -60.0 * S), msg, Color("#ff9a9a"))

func game_update(delta: float) -> void:
	var zs := z_speed()
	scroll_z += zs * delta
	dist_m += zs * delta * 150.0
	invuln_t = maxf(0.0, invuln_t - delta)
	sliding = maxf(0.0, sliding - delta)
	run_phase += delta * 13.0
	boulder_gap = minf(100.0, boulder_gap + delta * 2.6)
	lane_f = lerpf(lane_f, float(lane), clampf(delta * 11.0, 0.0, 1.0))
	if jump_h > 0.0 or jump_v > 0.0:
		jump_v -= 2600.0 * S * delta
		jump_h = maxf(0.0, jump_h + jump_v * delta)
		if jump_h <= 0.0:
			jump_v = 0.0
			burst(Vector2(proj(lane_f, 0.0).x, player_y()), Color(0.85, 0.8, 0.65, 0.8), 8, 150.0)
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.78, 1.30 - level * 0.07) / (zs / 0.35) * rng.randf_range(0.85, 1.2)
		_spawn_row()
	var dead: Array = []
	for o in obstacles:
		var prev_z := float(o["z"])
		o["z"] = prev_z - zs * delta
		if prev_z > 0.02 and float(o["z"]) <= 0.02:
			if int(o["lane"]) == lane:
				var kind := str(o["kind"])
				var hit := false
				if kind == "barrier" or kind == "spikes":
					hit = jump_h < 46.0 * S
				elif kind == "vine":
					hit = sliding <= 0.0 and jump_h < 30.0 * S
				elif kind == "block":
					hit = jump_h < 150.0 * S
				if hit:
					_stumble("STUMBLE! Boulder closer!")
				else:
					add_score(30)
					floater(Vector2(proj(lane_f, 0.0).x, player_y() - 170.0 * S), "CLOSE! +30", col("accent2"))
		if float(o["z"]) < -0.14:
			dead.append(o)
	for o in dead:
		obstacles.erase(o)
	var dead_g: Array = []
	for g in gems:
		var prev_z := float(g["z"])
		g["z"] = prev_z - zs * delta
		if prev_z > 0.02 and float(g["z"]) <= 0.02 and int(g["lane"]) == lane and not bool(g["taken"]):
			var can := jump_h > 55.0 * S if bool(g["high"]) else jump_h < 130.0 * S
			if can:
				g["taken"] = true
				add_score(60)
				play_sfx("coin", rng.randf_range(1.1, 1.35))
				var p := Vector2(proj(lane_f, 0.0).x, player_y() - 110.0 * S - jump_h * 0.6)
				burst(p, col("accent2"), 12, 230.0)
				floater(p, "+60", col("accent2"))
		if float(g["z"]) < -0.14:
			dead_g.append(g)
	for g in dead_g:
		gems.erase(g)
	if boulder_gap <= 0.0:
		add_shake(18.0)
		play_sfx("explode", 0.7)
		finish_game(false, "Caught by the boulder after " + str(int(dist_m)) + " m! The idol rolls on without you.")
		return
	if dist_m >= dist_goal:
		add_score(int(boulder_gap) * 3 + 300)
		finish_game(true, "You burst into the sunlight, idol in hand, after " + str(int(dist_m)) + " m. The boulder seals the temple behind you!")

func game_press(p: Vector2) -> void:
	swipe_acc = Vector2.ZERO
	if p.x < W * 0.34:
		_switch_lane(-1)
	elif p.x > W * 0.66:
		_switch_lane(1)
	else:
		_jump()

func game_drag(_p: Vector2, rel: Vector2) -> void:
	swipe_acc += rel
	if swipe_acc.x > 56.0 * S:
		_switch_lane(1)
		swipe_acc = Vector2.ZERO
	elif swipe_acc.x < -56.0 * S:
		_switch_lane(-1)
		swipe_acc = Vector2.ZERO
	elif swipe_acc.y < -56.0 * S:
		_jump()
		swipe_acc = Vector2.ZERO
	elif swipe_acc.y > 56.0 * S:
		_slide()
		swipe_acc = Vector2.ZERO

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_LEFT or k == KEY_A:
		_switch_lane(-1)
	elif k == KEY_RIGHT or k == KEY_D:
		_switch_lane(1)
	elif k == KEY_SPACE or k == KEY_UP or k == KEY_W:
		_jump()
	elif k == KEY_DOWN or k == KEY_S:
		_slide()

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	if id == "lane_l":
		_switch_lane(-1)
		return true
	if id == "lane_r":
		_switch_lane(1)
		return true
	return false

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0e4d33"))
	# corridor trapezoid + glowing exit
	var floor_pts := PackedVector2Array([c + Vector2(-r * 0.30, -r * 0.34), c + Vector2(r * 0.30, -r * 0.34), c + Vector2(r * 0.98, r * 0.95), c + Vector2(-r * 0.98, r * 0.95)])
	draw_colored_polygon(floor_pts, Color("#8a7a5c"))
	rr(Rect2(c + Vector2(-r * 0.30, -r * 0.78), Vector2(r * 0.60, r * 0.48)), Color("#ffe9a8"), r * 0.06)
	for i in 3:
		var lx := c.x + (i - 1) * r * 0.44
		draw_line(Vector2(c.x + (i - 1) * r * 0.14, c.y - r * 0.32), Vector2(lx, c.y + r * 0.92), Color(1, 1, 1, 0.55), r * 0.035)
	# boulder + runner + idol gem
	_draw_boulder(c + Vector2(-r * 0.52, r * 0.52), r * 0.42)
	_draw_explorer(Vector2(c.x + r * 0.30, c.y + r * 0.78), r / 120.0, "run")
	_draw_gem(c + Vector2(r * 0.62, -r * 0.30), r / 130.0)

func _draw_gem(p: Vector2, sc: float) -> void:
	var bob := sin(time * 3.4 + p.x * 0.02) * 4.0 * sc
	var o := p + Vector2(0, bob)
	draw_circle(o, 30.0 * sc, Color(col("accent2"), 0.30))
	var g := PackedVector2Array([o + Vector2(0, -28) * sc, o + Vector2(20, -7) * sc, o + Vector2(0, 28) * sc, o + Vector2(-20, -7) * sc])
	draw_colored_polygon(g, col("accent2"))
	draw_line(o + Vector2(-20, -7) * sc, o + Vector2(20, -7) * sc, Color.WHITE, 3.5 * sc)
	draw_circle(o + Vector2(-6, -15) * sc, 4.5 * sc, Color.WHITE)
	# little idol face
	draw_circle(o + Vector2(-6, 6) * sc, 3.0 * sc, Color("#065f46"))
	draw_circle(o + Vector2(6, 6) * sc, 3.0 * sc, Color("#065f46"))

func _draw_boulder(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(0, r * 0.82), r * 0.92, Color(0, 0, 0, 0.25))
	draw_circle(c, r, Color("#7d7468"))
	draw_circle(c + Vector2(-r * 0.28, -r * 0.30), r * 0.62, Color("#948a7c"))
	for i in 5:
		var a := scroll_z * 9.0 + i * TAU / 5.0
		var p := c + Vector2(cos(a), sin(a)) * r * 0.58
		draw_circle(p, r * 0.17, Color(0, 0, 0, 0.22))
	draw_arc(c, r * 0.86, scroll_z * 9.0, scroll_z * 9.0 + 2.2, 24, Color(0, 0, 0, 0.30), r * 0.07)
	# carved angry face
	draw_circle(c + Vector2(-r * 0.30, -r * 0.12), r * 0.10, Color("#3d362e"))
	draw_circle(c + Vector2(r * 0.30, -r * 0.12), r * 0.10, Color("#3d362e"))
	draw_arc(c + Vector2(0, r * 0.42), r * 0.34, PI * 1.15, PI * 1.85, 18, Color("#3d362e"), r * 0.08)

func _draw_explorer(feet: Vector2, sc: float, pose: String) -> void:
	var u := sc
	var hip := feet + Vector2(0, -62.0 * u)
	var shoulder := feet + Vector2(0, -112.0 * u)
	if pose == "slide":
		hip = feet + Vector2(10.0 * u, -30.0 * u)
		shoulder = feet + Vector2(-6.0 * u, -66.0 * u)
		draw_line(hip, feet + Vector2(56.0 * u, -10.0 * u), Color("#6e5a3a"), 18.0 * u)
		draw_line(hip, feet + Vector2(42.0 * u, -2.0 * u), Color("#5d4c30"), 18.0 * u)
		draw_line(shoulder, shoulder + Vector2(-40.0 * u, 22.0 * u), Color("#c96f4a"), 16.0 * u)
		draw_line(shoulder, shoulder + Vector2(38.0 * u, 26.0 * u), Color("#c96f4a"), 16.0 * u)
	elif pose == "jump":
		draw_line(hip, hip + Vector2(-26.0 * u, 34.0 * u), Color("#6e5a3a"), 18.0 * u)
		draw_line(hip + Vector2(-26.0 * u, 34.0 * u), hip + Vector2(-12.0 * u, 60.0 * u), Color("#6e5a3a"), 16.0 * u)
		draw_line(hip, hip + Vector2(28.0 * u, 30.0 * u), Color("#5d4c30"), 18.0 * u)
		draw_line(hip + Vector2(28.0 * u, 30.0 * u), hip + Vector2(44.0 * u, 54.0 * u), Color("#5d4c30"), 16.0 * u)
		draw_line(shoulder, shoulder + Vector2(-46.0 * u, -30.0 * u), Color("#c96f4a"), 16.0 * u)
		draw_line(shoulder, shoulder + Vector2(46.0 * u, -34.0 * u), Color("#c96f4a"), 16.0 * u)
	else:
		var sw := sin(run_phase) * 30.0 * u
		var sw2 := sin(run_phase + PI) * 30.0 * u
		draw_line(hip, hip + Vector2(sw * 0.5, 36.0 * u), Color("#6e5a3a"), 18.0 * u)
		draw_line(hip + Vector2(sw * 0.5, 36.0 * u), feet + Vector2(sw * 0.4, -4.0 * u), Color("#6e5a3a"), 16.0 * u)
		draw_line(hip, hip + Vector2(sw2 * 0.5, 36.0 * u), Color("#5d4c30"), 18.0 * u)
		draw_line(hip + Vector2(sw2 * 0.5, 36.0 * u), feet + Vector2(sw2 * 0.4, -4.0 * u), Color("#5d4c30"), 16.0 * u)
		draw_line(shoulder, shoulder + Vector2(sw2 * 0.7, 40.0 * u), Color("#c96f4a"), 16.0 * u)
		draw_line(shoulder, shoulder + Vector2(sw * 0.7, 40.0 * u), Color("#c96f4a"), 16.0 * u)
	# torso (back view) + backpack with idol peeking out
	draw_line(hip, shoulder, Color("#c96f4a"), 34.0 * u)
	rr(Rect2(shoulder + Vector2(-26.0, -6.0) * u, Vector2(52.0, 58.0) * u), Color("#2e7d4f"), 14.0 * u, Color("#1b4d30"), 3)
	rr(Rect2(shoulder + Vector2(-26.0, 16.0) * u, Vector2(52.0, 14.0) * u), Color("#f59e0b"), 6.0 * u)
	_draw_gem(shoulder + Vector2(0, -16.0 * u), u * 0.55)
	# head + pith helmet (back)
	var head := shoulder + Vector2(0, -34.0 * u)
	draw_circle(head, 20.0 * u, Color("#8a5a3a"))
	rr(Rect2(head + Vector2(-34.0, -16.0) * u, Vector2(68.0, 11.0) * u), Color("#d9c08a"), 5.0 * u)
	var dome := PackedVector2Array()
	for i in 13:
		var a := PI + i * PI / 12.0
		dome.append(head + Vector2(cos(a) * 24.0, sin(a) * 22.0 - 12.0) * u)
	draw_colored_polygon(dome, Color("#e8d29a"))

func _draw_obstacle(o: Dictionary) -> void:
	var z := float(o["z"])
	if z > 1.05:
		return
	var base := proj(float(int(o["lane"])), z)
	var sc := proj_scale(z)
	var kind := str(o["kind"])
	var w := 150.0 * sc
	if kind == "barrier":
		rr(Rect2(base + Vector2(-w * 0.5, -78.0 * sc), Vector2(w, 78.0 * sc)), Color("#8a7a5c"), 10.0 * sc, Color("#5d5040"), 3)
		for i in 3:
			draw_line(base + Vector2(-w * 0.5 + i * w / 3.0, -78.0 * sc), base + Vector2(-w * 0.5 + i * w / 3.0, 0), Color("#5d5040"), 4.0 * sc)
		draw_line(base + Vector2(-w * 0.5, -40.0 * sc), base + Vector2(w * 0.5, -40.0 * sc), Color("#5d5040"), 4.0 * sc)
		text_center("▲ JUMP", base + Vector2(0, -98.0 * sc), 30.0 * sc, Color.WHITE, w * 1.4)
	elif kind == "spikes":
		rr(Rect2(base + Vector2(-w * 0.55, -16.0 * sc), Vector2(w * 1.1, 16.0 * sc)), Color("#5d5040"), 6.0 * sc)
		for i in 5:
			var sx := base.x - w * 0.44 + i * w * 0.22
			var spike := PackedVector2Array([Vector2(sx - 15.0 * sc, base.y - 12.0 * sc), Vector2(sx + 15.0 * sc, base.y - 12.0 * sc), Vector2(sx, base.y - 86.0 * sc)])
			draw_colored_polygon(spike, Color("#cfd8dc"))
			draw_line(Vector2(sx, base.y - 86.0 * sc), Vector2(sx + 8.0 * sc, base.y - 14.0 * sc), Color("#90a4ae"), 4.0 * sc)
	elif kind == "vine":
		for i in 6:
			var vx := base.x - w * 0.55 + i * w * 0.22
			var sway := sin(time * 2.4 + i * 1.3 + z * 8.0) * 10.0 * sc
			var pts := PackedVector2Array()
			for j in 6:
				var t := float(j) / 5.0
				pts.append(Vector2(vx + sway * t, base.y - 300.0 * sc + t * 196.0 * sc))
			draw_polyline(pts, Color("#2e7d4f"), 11.0 * sc)
			draw_circle(pts[5], 15.0 * sc, Color("#35a05f"))
			draw_circle(pts[3] + Vector2(14.0 * sc, 0), 12.0 * sc, Color("#27855f"))
		rr(Rect2(base + Vector2(-w * 0.62, -316.0 * sc), Vector2(w * 1.24, 26.0 * sc)), Color("#5d3a1a"), 12.0 * sc)
		text_center("▼ SLIDE", base + Vector2(0, -120.0 * sc), 30.0 * sc, Color.WHITE, w * 1.4)
	else: # block — carved stone idol head filling the lane
		rr(Rect2(base + Vector2(-w * 0.52, -212.0 * sc), Vector2(w * 1.04, 212.0 * sc)), Color("#7d7468"), 16.0 * sc, Color("#544c42"), 4)
		rr(Rect2(base + Vector2(-w * 0.52, -212.0 * sc), Vector2(w * 1.04, 34.0 * sc)), Color("#2e7d4f"), 14.0 * sc)
		for side in [-1.0, 1.0]:
			draw_circle(base + Vector2(side * w * 0.24, -138.0 * sc), 17.0 * sc, Color("#3d362e"))
			draw_circle(base + Vector2(side * w * 0.24, -138.0 * sc), 8.0 * sc, col("accent"))
			draw_line(base + Vector2(side * w * 0.40, -172.0 * sc), base + Vector2(side * w * 0.10, -160.0 * sc), Color("#544c42"), 9.0 * sc)
		rr(Rect2(base + Vector2(-w * 0.26, -82.0 * sc), Vector2(w * 0.52, 40.0 * sc)), Color("#3d362e"), 10.0 * sc)
		for i in 4:
			rr(Rect2(base + Vector2(-w * 0.22 + i * w * 0.12, -82.0 * sc), Vector2(w * 0.08, 20.0 * sc)), Color("#e8e0cc"), 4.0 * sc)

func setup_demo() -> void:
	score = 980
	dist_m = 390.0
	lane = -1
	lane_f = -0.85
	jump_h = 86.0 * S
	jump_v = 320.0 * S
	boulder_gap = 46.0
	invuln_t = 6.0
	obstacles = [
		{"lane": 0, "z": 0.42, "kind": "barrier"},
		{"lane": 1, "z": 0.62, "kind": "block"},
		{"lane": -1, "z": 0.78, "kind": "vine"},
	]
	gems.clear()
	for i in 4:
		gems.append({"lane": -1, "z": 0.30 + i * 0.09, "high": true, "taken": false})

func game_draw() -> void:
	var hz := horizon_y()
	# glowing exit + jungle canopy silhouette
	draw_circle(Vector2(W * 0.5, hz - 30.0 * S), 150.0 * S, Color(1.0, 0.92, 0.6, 0.35))
	rr(Rect2(W * 0.5 - 92.0 * S, hz - 168.0 * S, 184.0 * S, 176.0 * S), Color("#ffe9a8"), 18.0 * S)
	rr(Rect2(W * 0.5 - 118.0 * S, hz - 196.0 * S, 236.0 * S, 40.0 * S), Color("#5d5040"), 10.0 * S)
	for i in 9:
		var r := RandomNumberGenerator.new()
		r.seed = i * 27183
		var lx := r.randf() * W
		draw_circle(Vector2(lx, top_y() + 66.0 * S + r.randf() * 90.0 * S), r.randf_range(44.0, 84.0) * S, Color("#0e4d33"))
	# corridor walls
	var wall_l := PackedVector2Array([Vector2(0, hz - 60.0 * S), proj(-1.85, 1.0), proj(-1.85, -0.05), Vector2(0, H)])
	draw_colored_polygon(wall_l, Color("#4a4238"))
	var wall_r := PackedVector2Array([Vector2(W, hz - 60.0 * S), proj(1.85, 1.0), proj(1.85, -0.05), Vector2(W, H)])
	draw_colored_polygon(wall_r, Color("#423a30"))
	# floor
	var floor_pts := PackedVector2Array([proj(-1.85, 1.0), proj(1.85, 1.0), proj(1.85, -0.05), proj(-1.85, -0.05)])
	draw_colored_polygon(floor_pts, Color("#8a7a5c"))
	# scrolling tile rows + lane lines
	for i in 12:
		var z := 1.0 - fmod(float(i) / 12.0 + scroll_z, 1.0)
		var a := proj(-1.85, z)
		var b := proj(1.85, z)
		draw_line(a, b, Color(0, 0, 0, 0.20), 3.0 * S + (1.0 - z) * 5.0 * S)
	for lv in [-1.5, -0.5, 0.5, 1.5]:
		draw_line(proj(lv, 1.0), proj(lv, -0.05), Color(1, 1, 1, 0.35), 4.0 * S)
	# pillars + torches rushing past on both walls
	for i in 6:
		var z := 1.0 - fmod(float(i) / 6.0 + scroll_z * 0.999, 1.0)
		var sc := proj_scale(z)
		for side in [-1.0, 1.0]:
			var base := proj(side * 1.85, z)
			rr(Rect2(base + Vector2(-34.0 * sc, -330.0 * sc), Vector2(68.0 * sc, 330.0 * sc)), Color("#6b5f4c"), 10.0 * sc, Color(0, 0, 0, 0.35), 2)
			rr(Rect2(base + Vector2(-42.0 * sc, -356.0 * sc), Vector2(84.0 * sc, 30.0 * sc)), Color("#544c42"), 8.0 * sc)
			var flame := base + Vector2(-side * 52.0 * sc, -240.0 * sc)
			draw_circle(flame, 30.0 * sc, Color(1.0, 0.6, 0.15, 0.35))
			draw_circle(flame + Vector2(0, -8.0 * sc + sin(time * 11.0 + i) * 4.0 * sc), 15.0 * sc, Color("#ffb703"))
			draw_circle(flame + Vector2(0, -4.0 * sc), 8.0 * sc, Color("#fff3b0"))
	# entities far-to-near
	var sorted_obs := obstacles.duplicate()
	sorted_obs.sort_custom(func(a, b): return float(a["z"]) > float(b["z"]))
	for g in gems:
		if not bool(g["taken"]) and float(g["z"]) <= 1.05:
			var gp := proj(float(int(g["lane"])), float(g["z"]))
			var gy := gp.y - (150.0 if bool(g["high"]) else 64.0) * proj_scale(float(g["z"]))
			_draw_gem(Vector2(gp.x, gy), proj_scale(float(g["z"])))
	for o in sorted_obs:
		_draw_obstacle(o)
	# boulder behind player: bigger + higher as it gains
	var closeness := 1.0 - boulder_gap / 100.0
	var br := (120.0 + closeness * 190.0) * S
	var bc := Vector2(W * 0.5, H + br * (0.62 - closeness * 0.55))
	_draw_boulder(bc, br)
	if boulder_gap < 38.0:
		text_center("⚠ BOULDER!", Vector2(W * 0.5, H * 0.70), 40.0 * S, Color("#ff6b6b"), W - 80.0 * S)
	# player
	var px := proj(lane_f, 0.0).x
	draw_circle(Vector2(px, player_y() + 8.0 * S), 52.0 * S * (1.0 - jump_h / (420.0 * S)), Color(0, 0, 0, 0.28))
	var blink := invuln_t > 0.0 and invuln_t < 1.4 and int(time * 14.0) % 2 == 0
	if not blink:
		var pose := "run"
		if sliding > 0.0 and jump_h <= 0.0:
			pose = "slide"
		elif jump_h > 0.0:
			pose = "jump"
		_draw_explorer(Vector2(px, player_y() - jump_h), 1.35 * S, pose)
	# HUD
	hud("SCORE  " + str(score), str(int(dist_m)) + " / " + str(int(dist_goal)) + " m")
	var prog := clampf(dist_m / maxf(dist_goal, 1.0), 0.0, 1.0)
	var pb := Rect2(margin(), top_y() + 66.0 * S, W - 2.0 * margin(), 22.0 * S)
	rr(pb, Color(0, 0, 0, 0.45), 11.0 * S)
	rr(Rect2(pb.position + Vector2(3, 3) * S, Vector2((pb.size.x - 6.0 * S) * prog, pb.size.y - 6.0 * S)), col("accent"), 9.0 * S)
	add_button("lane_l", Rect2(margin() * 0.5, H * 0.60, 84.0 * S, 118.0 * S), "◀", Color(0, 0, 0, 0.42), Color.WHITE, 44.0)
	add_button("lane_r", Rect2(W - margin() * 0.5 - 84.0 * S, H * 0.60, 84.0 * S, 118.0 * S), "▶", Color(0, 0, 0, 0.42), Color.WHITE, 44.0)
