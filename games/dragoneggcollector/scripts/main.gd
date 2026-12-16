extends "res://scripts/framework.gd"
# Dragon Egg Collector — a young dragon glides the cliffs, gathers eggs, melts ice, dodges knights.

var dy: float = 330.0
var vy: float = 0.0
var holding: bool = false
var key_holding: bool = false
var eggs: int = 0
var quota: int = 7
var hearts: int = 3
var invuln: float = 0.0
var time_left: float = 80.0
var time_total: float = 80.0
var ents: Array = [] # {p,kind,phase,state,t,has_egg}
var arrows: Array = [] # {p,v}
var flames: Array = [] # {p,v,t}
var spawn_t: float = 0.0
var fire_cd: float = 0.0
var wing_phase: float = 0.0
var scroll: float = 0.0
var melted: int = 0
var scared: int = 0

func config() -> Dictionary:
	return {
		"title": "Dragon Egg Collector",
		"tagline": "Gather the eggs, melt the ice, dodge the knights!",
		"howto": "Hold anywhere (or SPACE) to flap and climb; release to dive. Glide close to a nest to collect its speckled egg.\n\nTap FIRE (or F) to breathe a flame puff: it melts floating ice blocks — some hide eggs inside — and scares tower knights into ducking.\n\nKnights telegraph with a dashed aim line before loosing an arrow, so dive or climb out of the way. Collect the egg quota before time runs out; you have three hearts.",
		"seed": 8919, "sfx_base": 349.2,
		"music_notes": [349.2, 440.0, 523.3, 659.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#2a1a5e"), "bg_bottom": Color("#b84a6e"), "accent": Color("#ff7b1c"), "accent2": Color("#ffd60a"), "panel": Color("#2a1440")},
		"over_demo": "The little dragon fluttered back to the cave.",
	}

func dragon_pos() -> Vector2:
	return Vector2(W * 0.26, dy)

func game_start() -> void:
	dy = H * 0.44
	vy = 0.0
	holding = false
	key_holding = false
	eggs = 0
	quota = 6 + level
	hearts = 3
	invuln = 0.0
	time_total = 78.0 + level * 4.0
	time_left = time_total
	ents.clear()
	arrows.clear()
	flames.clear()
	spawn_t = 0.7
	fire_cd = 0.0
	scroll = 0.0
	melted = 0
	scared = 0
	set_hint("Hold to climb — collect eggs from nests!")

func _spawn() -> void:
	var roll := rng.randf()
	var top_lim := top_y() + 170.0 * S
	if roll < 0.46:
		# cliff nest: egg sits on a rock spire rising from below
		var egg_y := rng.randf_range(H * 0.48, H * 0.72)
		ents.append({"p": Vector2(W + 130.0 * S, egg_y), "kind": "nest", "phase": rng.randf() * TAU, "state": 0, "t": 0.0})
	elif roll < 0.72:
		ents.append({"p": Vector2(W + 110.0 * S, rng.randf_range(top_lim, H * 0.66)),
			"kind": "ice", "phase": rng.randf() * TAU, "state": 0, "t": 0.0, "has_egg": rng.randf() < 0.55})
	elif roll < 0.90:
		ents.append({"p": Vector2(W + 130.0 * S, H - 96.0 * S), "kind": "tower",
			"phase": rng.randf() * TAU, "state": 0, "t": rng.randf_range(0.4, 1.2)})
	else:
		# bonus floating egg
		ents.append({"p": Vector2(W + 100.0 * S, rng.randf_range(top_lim, H * 0.6)),
			"kind": "egg", "phase": rng.randf() * TAU, "state": 0, "t": 0.0})

func _hurt(at: Vector2, what: String) -> void:
	if invuln > 0.0:
		return
	hearts -= 1
	invuln = 1.6
	vy = -320.0 * S
	add_shake(12.0)
	play_sfx("hit", 0.8)
	burst(at, Color("#ffb703"), 20, 320.0)
	floater(at + Vector2(0, -66) * S, what + " -1 ♥", Color("#ff8a8a"))

func _collect_egg(at: Vector2) -> void:
	eggs += 1
	add_score(180)
	play_sfx("coin", 1.05)
	burst(at, col("accent2"), 20, 300.0)
	floater(at + Vector2(0, -58) * S, "Egg " + str(eggs) + "/" + str(quota) + "  +180", col("accent2"))

func _fire() -> void:
	if fire_cd > 0.0:
		return
	fire_cd = 0.55
	var mouth := dragon_pos() + Vector2(58, -6) * S
	flames.append({"p": mouth, "v": Vector2(560.0 * S, vy * 0.35), "t": 0.0})
	play_sfx("shoot", 0.65)
	burst(mouth, col("accent"), 8, 180.0)

func game_update(delta: float) -> void:
	time_left -= delta
	var flap := holding or key_holding
	wing_phase += delta * (15.0 if flap else 6.0)
	vy += (-1480.0 if flap else 1080.0) * S * delta
	vy = clampf(vy, -420.0 * S, 540.0 * S)
	dy += vy * delta
	var min_y := top_y() + 132.0 * S
	var max_y := H - 128.0 * S
	if dy < min_y:
		dy = min_y
		vy = maxf(vy, 0.0)
	if dy > max_y:
		dy = max_y
		vy = minf(vy, 0.0)
	invuln = maxf(0.0, invuln - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	var speed := (248.0 + level * 15.0) * S
	scroll += speed * delta
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(1.15, 1.9 - level * 0.09) * rng.randf_range(0.85, 1.2)
		_spawn()
	var dp := dragon_pos()
	# flames
	var flame_dead: Array = []
	for f in flames:
		f["t"] = float(f["t"]) + delta
		f["p"] = Vector2(f["p"]) + Vector2(f["v"]) * delta
		if float(f["t"]) > 0.85 or Vector2(f["p"]).x > W + 60.0 * S:
			flame_dead.append(f)
			continue
		for e in ents:
			var kind := str(e["kind"])
			var ep: Vector2 = e["p"]
			var hit_r := 62.0 * S if kind == "ice" else 78.0 * S
			var target := ep if kind == "ice" else Vector2(ep.x, ep.y - 168.0 * S)
			if (kind == "ice" or kind == "tower") and Vector2(f["p"]).distance_to(target) < hit_r:
				flame_dead.append(f)
				if kind == "ice":
					melted += 1
					add_score(90)
					play_sfx("splash", 0.8)
					burst(ep, Color("#aee6ff"), 26, 320.0)
					floater(ep + Vector2(0, -60) * S, "Melted! +90", Color("#aee6ff"))
					e["kind"] = "egg" if bool(e.get("has_egg", false)) else "gone"
					if str(e["kind"]) == "egg":
						floater(ep + Vector2(0, -96) * S, "An egg inside!", col("accent2"))
				else:
					scared += 1
					add_score(110)
					e["state"] = 3
					e["t"] = 4.0
					play_sfx("explode", 1.3)
					burst(target, col("accent"), 22, 300.0)
					floater(target + Vector2(0, -70) * S, "Knight scared! +110", col("accent2"))
				break
	for f in flame_dead:
		flames.erase(f)
	# entities
	var dead: Array = []
	for e in ents:
		var p: Vector2 = e["p"]
		p.x -= speed * delta
		e["p"] = p
		var kind := str(e["kind"])
		if p.x < -220.0 * S or kind == "gone":
			dead.append(e)
			continue
		if kind == "nest":
			if p.distance_to(dp) < 74.0 * S:
				_collect_egg(p)
				e["kind"] = "nest_empty"
			elif absf(dp.x - p.x) < 66.0 * S and dp.y > p.y + 34.0 * S:
				_hurt(dp, "Cliff!")
		elif kind == "egg":
			p.y += sin(time * 3.0 + float(e["phase"])) * 26.0 * S * delta
			e["p"] = p
			if p.distance_to(dp) < 72.0 * S:
				_collect_egg(p)
				dead.append(e)
		elif kind == "ice":
			if p.distance_to(dp) < 76.0 * S:
				_hurt(p, "Ice block!")
				e["kind"] = "gone"
		elif kind == "tower":
			e["t"] = float(e["t"]) - delta
			var knight := Vector2(p.x, p.y - 168.0 * S)
			var st := int(e["state"])
			if st == 0 and p.x < W * 0.92 and p.x > dp.x + 60.0 * S and float(e["t"]) <= 0.0:
				e["state"] = 1
				e["t"] = 0.95
				play_sfx("click", 1.4)
			elif st == 1 and float(e["t"]) <= 0.0:
				e["state"] = 2
				e["t"] = maxf(2.0, 3.1 - level * 0.14)
				var aim := (dp + Vector2(0, vy * 0.32) - knight).normalized()
				arrows.append({"p": knight + aim * 34.0 * S, "v": aim * (500.0 + level * 22.0) * S})
				play_sfx("shoot", 1.35)
			elif st == 2 and float(e["t"]) <= 0.0:
				e["state"] = 0
				e["t"] = 0.3
			elif st == 3 and float(e["t"]) <= 0.0:
				e["state"] = 0
				e["t"] = 0.8
	for e in dead:
		ents.erase(e)
	# arrows
	var arrow_dead: Array = []
	for a in arrows:
		var v: Vector2 = a["v"]
		v.y += 210.0 * S * delta
		a["v"] = v
		a["p"] = Vector2(a["p"]) + v * delta
		var ap: Vector2 = a["p"]
		if ap.x < -60.0 * S or ap.y > H + 40.0 * S or ap.y < -60.0 * S:
			arrow_dead.append(a)
		elif ap.distance_to(dp) < 50.0 * S:
			arrow_dead.append(a)
			_hurt(ap, "Arrow!")
	for a in arrow_dead:
		arrows.erase(a)
	if hearts <= 0:
		finish_game(false, "The little dragon retreated with " + str(eggs) + " eggs. Melted " + str(melted) + " ice blocks, scared " + str(scared) + " knights.")
		return
	if eggs >= quota:
		var bonus := int(time_left) * 10 + hearts * 100
		add_score(bonus)
		finish_game(true, "All " + str(quota) + " eggs safe in the cave! " + str(melted) + " ice melted, " + str(scared) + " knights scared. Bonus +" + str(bonus) + ".")
		return
	if time_left <= 0.0:
		time_left = 0.0
		finish_game(false, "Dusk fell with " + str(eggs) + " of " + str(quota) + " eggs collected.")

func game_press(_p: Vector2) -> void:
	holding = true

func game_release(_p: Vector2) -> void:
	holding = false

func game_key(k: int, pressed: bool) -> void:
	if k == KEY_SPACE or k == KEY_UP or k == KEY_W:
		key_holding = pressed
	if pressed and (k == KEY_F or k == KEY_X):
		_fire()

func game_button(id: String) -> bool:
	if id == "fire":
		_fire()
		return true
	return false

func setup_demo() -> void:
	score = 1090
	eggs = 4
	time_left = 47.0
	dy = H * 0.34
	vy = -240.0 * S
	holding = false
	ents = [
		{"p": Vector2(W * 0.66, H * 0.60), "kind": "nest", "phase": 0.4, "state": 0, "t": 0.0},
		{"p": Vector2(W * 0.58, H * 0.29), "kind": "ice", "phase": 1.2, "state": 0, "t": 0.0, "has_egg": true},
		{"p": Vector2(W * 0.90, H - 96.0 * S), "kind": "tower", "phase": 2.0, "state": 1, "t": 0.7},
		{"p": Vector2(W * 0.80, H * 0.28), "kind": "egg", "phase": 0.8, "state": 0, "t": 0.0},
	]
	flames.clear()
	fire_cd = 0.0
	arrows = [{"p": Vector2(W * 0.70, H * 0.52), "v": Vector2(-430.0 * S, -120.0 * S)}]

func _draw_egg(c: Vector2, s: float, seedv: float) -> void:
	draw_circle(c, s * 1.3, Color(1.0, 0.85, 0.3, 0.20))
	var pts := PackedVector2Array()
	for i in 17:
		var a := i * TAU / 16.0
		var wob := 1.0 - 0.22 * maxf(0.0, -sin(a))
		pts.append(c + Vector2(cos(a) * s * 0.78 * wob, sin(a) * s))
	draw_colored_polygon(pts, Color("#fff3d6"))
	var r := RandomNumberGenerator.new()
	r.seed = int(seedv * 1000.0) + 77
	for i in 7:
		var sp := c + Vector2(r.randf_range(-0.45, 0.45), r.randf_range(-0.6, 0.65)) * s
		draw_circle(sp, s * r.randf_range(0.10, 0.19), Color("#2ec4b6") if i % 2 == 0 else Color("#ff8a3d"))
	draw_circle(c + Vector2(-s * 0.28, -s * 0.42), s * 0.16, Color(1, 1, 1, 0.85))

func _draw_heart(c: Vector2, s: float, filled: bool) -> void:
	var colr := Color("#ff4757") if filled else Color(1, 1, 1, 0.28)
	draw_circle(c + Vector2(-s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_circle(c + Vector2(s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.74, -s * 0.02), c + Vector2(s * 0.74, -s * 0.02), c + Vector2(0, s * 0.85)]), colr)

func _draw_dragon(c: Vector2, s: float) -> void:
	var tilt := clampf(vy / (540.0 * S), -0.45, 0.6) * 0.5
	var dirv := Vector2(cos(tilt), sin(tilt))
	var side := Vector2(-dirv.y, dirv.x)
	var blink := invuln > 0.0 and int(time * 10.0) % 2 == 0
	var body_col := Color(0.25, 0.75, 0.55, 0.45) if blink else Color("#2fae72")
	var wing_col := Color(1.0, 0.55, 0.25, 0.45) if blink else Color("#ff8a3d")
	var flap := sin(wing_phase) * 0.8
	# tail with spade tip
	var tail_base := c - dirv * s * 0.85
	var tail_mid := tail_base - dirv * s * 0.8 + side * s * (0.35 + sin(time * 5.0) * 0.12)
	draw_line(tail_base, tail_mid, body_col, s * 0.34)
	draw_line(tail_mid, tail_mid - dirv * s * 0.55 + side * s * 0.18, body_col, s * 0.20)
	var tip := tail_mid - dirv * s * 0.62 + side * s * 0.20
	draw_colored_polygon(PackedVector2Array([tip - side * s * 0.30, tip - dirv * s * 0.42, tip + side * s * 0.30]), wing_col)
	# far wing
	var fw := c - side * s * 0.30
	draw_colored_polygon(PackedVector2Array([
		fw + dirv * s * 0.25,
		fw - dirv * s * 0.55 - side * s * (1.25 + flap * 0.5),
		fw - dirv * s * 1.15 - side * s * (0.55 + flap * 0.3),
		fw - dirv * s * 0.55 + side * s * 0.12]), wing_col.darkened(0.22))
	# body + belly scales
	draw_circle(c, s * 0.82, body_col)
	draw_circle(c + dirv * s * 0.20 + side * s * 0.24, s * 0.54, Color("#ffe9b8"))
	for i in 4:
		draw_arc(c + dirv * s * (0.02 + i * 0.17) + side * s * 0.30, s * 0.21, 0.2, 2.7, 10, Color("#e0b96a"), s * 0.055)
	# back spikes
	for i in 4:
		var bp := c - dirv * s * (0.15 + i * 0.30) - side * s * (0.68 - i * 0.10)
		draw_colored_polygon(PackedVector2Array([
			bp - dirv * s * 0.14, bp - side * s * 0.34, bp + dirv * s * 0.14]), Color("#ffd60a"))
	# near wing (bat-like, scalloped)
	var nw := c - side * s * 0.18
	var wtip := nw - dirv * s * 0.35 - side * s * (1.55 + flap * 0.55)
	draw_colored_polygon(PackedVector2Array([
		nw + dirv * s * 0.42, wtip,
		nw - dirv * s * 1.05 - side * s * (0.72 + flap * 0.32),
		nw - dirv * s * 0.85 - side * s * 0.28,
		nw - dirv * s * 0.45 + side * s * 0.14]), wing_col)
	draw_line(nw, wtip, wing_col.darkened(0.28), s * 0.09)
	draw_line(nw, nw - dirv * s * 1.05 - side * s * (0.72 + flap * 0.32), wing_col.darkened(0.28), s * 0.07)
	# legs
	for fx in [-0.35, 0.42]:
		var hip: Vector2 = c + dirv * s * fx + side * s * 0.66
		draw_line(hip, hip + side * s * 0.42 + dirv * s * 0.18, body_col, s * 0.26)
		for claw in 3:
			draw_line(hip + side * s * 0.42 + dirv * s * 0.18,
				hip + side * s * 0.56 + dirv * s * (0.06 + claw * 0.14), Color("#fff3d6"), s * 0.06)
	# neck + head
	var head := c + dirv * s * 1.02 - side * s * 0.34
	draw_line(c + dirv * s * 0.55 - side * s * 0.2, head, body_col, s * 0.52)
	draw_circle(head, s * 0.50, body_col)
	# snout
	draw_colored_polygon(PackedVector2Array([
		head + dirv * s * 0.28 - side * s * 0.30,
		head + dirv * s * 0.92 - side * s * 0.10,
		head + dirv * s * 0.88 + side * s * 0.22,
		head + dirv * s * 0.24 + side * s * 0.30]), body_col)
	draw_circle(head + dirv * s * 0.78 - side * s * 0.12, s * 0.07, Color("#14532d"))
	if fire_cd <= 0.0:
		var smoke := head + dirv * s * 0.98 - side * s * 0.16
		draw_circle(smoke + Vector2(sin(time * 6.0) * 3.0, -6.0) * S, s * 0.10, Color(1, 1, 1, 0.55))
	# horns + ear fin
	for fx in [-0.28, 0.16]:
		var hb: Vector2 = head + side * s * fx - side * s * 0.30
		draw_colored_polygon(PackedVector2Array([
			hb - dirv * s * 0.12, hb - dirv * s * 0.42 - side * s * 0.42, hb + dirv * s * 0.16]), Color("#fff3d6"))
	draw_colored_polygon(PackedVector2Array([
		head - dirv * s * 0.30 - side * s * 0.1,
		head - dirv * s * 0.78 - side * s * 0.42,
		head - dirv * s * 0.42 + side * s * 0.28]), wing_col)
	# eye + tooth + cheek
	var eye := head + dirv * s * 0.22 - side * s * 0.16
	draw_circle(eye, s * 0.17, Color.WHITE)
	draw_circle(eye + dirv * s * 0.05, s * 0.10, Color("#14532d"))
	draw_circle(eye + dirv * s * 0.08 - side * s * 0.04, s * 0.04, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([
		head + dirv * s * 0.62 + side * s * 0.20,
		head + dirv * s * 0.76 + side * s * 0.20,
		head + dirv * s * 0.69 + side * s * 0.40]), Color.WHITE)
	draw_circle(head + dirv * s * 0.05 + side * s * 0.26, s * 0.12, Color(1, 0.6, 0.5, 0.6))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#3a2060"))
	draw_circle(c + Vector2(-r * 0.62, -r * 0.58), r * 0.26, Color("#ffb36b"))
	# cliff + nest + egg
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(r * 0.28, r * 0.95), c + Vector2(r * 0.42, r * 0.30),
		c + Vector2(r * 0.88, r * 0.30), c + Vector2(r * 0.98, r * 0.95)]), Color("#5e4a6e"))
	rr(Rect2(c + Vector2(r * 0.36, r * 0.24), Vector2(r * 0.58, r * 0.16)), Color("#8a6844"), r * 0.07)
	_draw_egg(c + Vector2(r * 0.65, r * 0.02), r * 0.30, 1.7)
	# ice block
	rr(Rect2(c + Vector2(r * 0.48, -r * 0.78), Vector2(r * 0.52, r * 0.52)), Color("#aee6ff"), r * 0.10, Color.WHITE, 3)
	_draw_egg(c + Vector2(r * 0.74, -r * 0.52), r * 0.17, 3.1)
	vy = -150.0
	_draw_dragon(c + Vector2(-r * 0.28, r * 0.12), r * 0.46)
	# flame puff
	for i in 3:
		draw_circle(c + Vector2(r * (0.18 + i * 0.17), -r * (0.30 + i * 0.05)), r * (0.15 - i * 0.03),
			Color("#ff7b1c") if i % 2 == 0 else Color("#ffd60a"))

func game_draw() -> void:
	# sunset + distant peaks / castles
	draw_circle(Vector2(W * 0.78, H * 0.34), 120.0 * S, Color(1.0, 0.65, 0.4, 0.20))
	draw_circle(Vector2(W * 0.78, H * 0.34), 72.0 * S, Color("#ffb36b"))
	for layer in 2:
		var base_y := H - (54.0 + layer * 40.0) * S
		var off := fmod(scroll * (0.16 + layer * 0.20), 420.0 * S)
		var colr := Color("#4a2a63") if layer == 0 else Color("#33204d")
		for i in 6:
			var bx := fmod(float(i) * 420.0 * S - off + 420.0 * S, W + 420.0 * S) - 160.0 * S
			var bh := (150.0 + layer * 50.0 + float((i * 53) % 70)) * S
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 210.0 * S, base_y), Vector2(bx, base_y - bh), Vector2(bx + 210.0 * S, base_y)]), colr)
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 34.0 * S, base_y - bh + 44.0 * S), Vector2(bx, base_y - bh),
				Vector2(bx + 34.0 * S, base_y - bh + 44.0 * S)]), Color(1, 1, 1, 0.75))
	hud("SCORE  " + str(score), "EGGS " + str(eggs) + "/" + str(quota))
	for i in 3:
		_draw_heart(Vector2(W - margin() - 150.0 * S + i * 42.0 * S, top_y() + 27.0 * S), 17.0 * S, i < hearts)
	var tb := Rect2(margin(), top_y() + 68.0 * S, W - 2.0 * margin(), 26.0 * S)
	rr(tb, Color(0, 0, 0, 0.42), 13.0 * S)
	var frac := clampf(time_left / maxf(time_total, 1.0), 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		Color("#2ee66b") if frac > 0.3 else Color("#ff4757"), 10.0 * S)
	text_center("DUSK IN " + str(int(ceil(time_left))) + "s", tb.get_center(), 20.0 * S, Color.WHITE, tb.size.x)
	# entities
	for e in ents:
		var p: Vector2 = e["p"]
		var kind := str(e["kind"])
		if kind == "nest" or kind == "nest_empty":
			# rock spire
			draw_colored_polygon(PackedVector2Array([
				Vector2(p.x - 92.0 * S, H + 10), Vector2(p.x - 58.0 * S, p.y + 42.0 * S),
				Vector2(p.x + 58.0 * S, p.y + 42.0 * S), Vector2(p.x + 96.0 * S, H + 10)]), Color("#5e4a6e"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(p.x - 58.0 * S, p.y + 42.0 * S), Vector2(p.x - 10.0 * S, p.y + 42.0 * S),
				Vector2(p.x - 30.0 * S, H + 10), Vector2(p.x - 92.0 * S, H + 10)]), Color("#75608a"))
			var cr := RandomNumberGenerator.new()
			cr.seed = int(absf(p.x))
			for i in 4:
				var cy := p.y + (90.0 + i * 70.0) * S
				if cy < H - 30.0 * S:
					draw_line(Vector2(p.x + cr.randf_range(-40.0, 10.0) * S, cy),
						Vector2(p.x + cr.randf_range(0.0, 44.0) * S, cy + 34.0 * S), Color(0, 0, 0, 0.28), 4.0 * S)
			# nest twigs
			rr(Rect2(p + Vector2(-62, 16) * S, Vector2(124, 34) * S), Color("#8a6844"), 16.0 * S)
			for i in 7:
				var a := -0.4 + i * 0.28
				draw_line(p + Vector2(cos(a) * 30.0, 22.0) * S,
					p + Vector2(cos(a) * 66.0, 6.0 + sin(a * 3.0) * 8.0) * S, Color("#6e5133"), 6.0 * S)
			if kind == "nest":
				var bob := sin(time * 2.6 + float(e["phase"])) * 3.0 * S
				_draw_egg(p + Vector2(0, -12.0 * S + bob), 34.0 * S, float(e["phase"]))
		elif kind == "egg":
			_draw_egg(p, 32.0 * S, float(e["phase"]))
		elif kind == "ice":
			var rect := Rect2(p - Vector2(52, 52) * S, Vector2(104, 104) * S)
			rr(rect, Color(0.68, 0.90, 1.0, 0.88), 16.0 * S, Color.WHITE, 3)
			rr(Rect2(rect.position + Vector2(8, 7) * S, Vector2(52, 34) * S), Color(1, 1, 1, 0.55), 12.0 * S)
			if bool(e.get("has_egg", false)):
				_draw_egg(p, 27.0 * S, float(e["phase"]))
			for a in [0.6, 2.2, 3.8, 5.4]:
				draw_line(p + Vector2(cos(a), sin(a)) * 30.0 * S, p + Vector2(cos(a), sin(a)) * 48.0 * S, Color(1, 1, 1, 0.8), 3.5 * S)
			text_center("MELT!", p + Vector2(0, 72.0 * S), 21.0 * S, Color("#dff5ff"), 120.0 * S)
		elif kind == "tower":
			var base := p
			rr(Rect2(base + Vector2(-58, -150) * S, Vector2(116, 170) * S), Color("#7a7f8c"), 10.0 * S, Color(0, 0, 0, 0.35), 2)
			for row in 4:
				for col_i in 3:
					rr(Rect2(base + Vector2(-50 + col_i * 36 + (row % 2) * 14, -138 + row * 38) * S, Vector2(30, 16) * S),
						Color("#8d93a3"), 4.0 * S)
			for i in 4:
				rr(Rect2(base + Vector2(-58 + i * 32, -176) * S, Vector2(22, 32) * S), Color("#6a6f7c"), 5.0 * S)
			rr(Rect2(base + Vector2(-16, -104) * S, Vector2(32, 48) * S), Color("#2a2438"), 14.0 * S)
			draw_circle(base + Vector2(0, -128) * S, 9.0 * S, Color("#ffd60a"))
			# banner
			draw_line(base + Vector2(44, -176) * S, base + Vector2(44, -236) * S, Color("#4a3220"), 6.0 * S)
			var wave := sin(time * 5.0 + float(e["phase"])) * 6.0 * S
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(44, -236) * S, base + Vector2(96, -224) * S + Vector2(0, wave),
				base + Vector2(44, -206) * S]), Color("#7b2ff7"))
			# knight
			var st := int(e["state"])
			var kp := base + Vector2(-8, -176) * S
			if st == 3:
				kp.y += 26.0 * S
			rr(Rect2(kp + Vector2(-17, -34) * S, Vector2(34, 40) * S), Color("#b8c4d4"), 10.0 * S)
			rr(Rect2(kp + Vector2(-17, -16) * S, Vector2(34, 10) * S), Color("#7b2ff7"), 5.0 * S)
			draw_circle(kp + Vector2(0, -48) * S, 19.0 * S, Color("#d7e3ec"))
			rr(Rect2(kp + Vector2(-15, -52) * S, Vector2(30, 9) * S), Color("#2a2438"), 4.0 * S)
			draw_colored_polygon(PackedVector2Array([
				kp + Vector2(0, -66) * S, kp + Vector2(26, -82) * S, kp + Vector2(8, -58) * S]), Color("#e63946"))
			# bow
			var aim_dir := (dragon_pos() - (kp + Vector2(0, -30) * S)).normalized()
			var bow_c := kp + Vector2(-26, -26) * S
			draw_arc(bow_c, 30.0 * S, aim_dir.angle() - 1.15, aim_dir.angle() + 1.15, 18, Color("#8a5a2b"), 6.0 * S)
			if st == 1:
				# telegraph dashed aim line
				var from := kp + Vector2(0, -30) * S
				var to := dragon_pos() + Vector2(0, vy * 0.32)
				for i in 12:
					if i % 2 == 0:
						var a1 := from.lerp(to, float(i) / 12.0)
						var a2 := from.lerp(to, float(i + 1) / 12.0)
						draw_line(a1, a2, Color(1.0, 0.3, 0.3, 0.55 + 0.35 * sin(time * 12.0)), 4.0 * S)
				text_center("!", kp + Vector2(0, -104) * S, 40.0 * S, Color("#ff4757"), 50.0 * S)
			elif st == 3:
				text_center("💨", kp + Vector2(30, -70) * S, 30.0 * S, Color.WHITE, 60.0 * S)
	# arrows
	for a in arrows:
		var ap: Vector2 = a["p"]
		var av: Vector2 = a["v"]
		var dirv := av.normalized()
		var side := Vector2(-dirv.y, dirv.x)
		draw_line(ap - dirv * 34.0 * S, ap + dirv * 16.0 * S, Color("#c9a06a"), 5.0 * S)
		draw_colored_polygon(PackedVector2Array([
			ap + dirv * 30.0 * S, ap + dirv * 12.0 * S + side * 8.0 * S,
			ap + dirv * 12.0 * S - side * 8.0 * S]), Color("#e8eef2"))
		draw_colored_polygon(PackedVector2Array([
			ap - dirv * 34.0 * S, ap - dirv * 18.0 * S + side * 11.0 * S,
			ap - dirv * 14.0 * S]), Color("#e63946"))
		draw_colored_polygon(PackedVector2Array([
			ap - dirv * 34.0 * S, ap - dirv * 18.0 * S - side * 11.0 * S,
			ap - dirv * 14.0 * S]), Color("#e63946"))
	# flames
	for f in flames:
		var fp: Vector2 = f["p"]
		var ft := float(f["t"]) / 0.85
		for i in 4:
			var back := fp - Vector2(float(i) * 24.0, sin(time * 16.0 + i * 2.0) * 7.0) * S
			var rad := (30.0 - i * 5.0) * S * (1.0 - ft * 0.45)
			draw_circle(back, rad, Color(1.0, 0.48, 0.12, 0.85 - i * 0.16))
			draw_circle(back, rad * 0.55, Color(1.0, 0.85, 0.25, 0.9 - i * 0.16))
	_draw_dragon(dragon_pos(), 54.0 * S)
	var fire_label := "🔥 FIRE" if fire_cd <= 0.0 else "🔥 …"
	add_button("fire", Rect2(W - margin() - 230.0 * S, bottom_y() - 176.0 * S, 230.0 * S, 76.0 * S),
		fire_label, col("accent") if fire_cd <= 0.0 else Color(1, 1, 1, 0.22), Color.WHITE, 34.0)
	text_center("Hold anywhere to climb", Vector2(margin() + 160.0 * S, bottom_y() - 138.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 340.0 * S)
