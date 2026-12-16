extends "res://scripts/framework.gd"
# Bee Hive Protector — tap wasps to dispatch bee squadrons from the hive; spend nectar to raise more bees.

var wasps: Array = [] # {p,v,hp,maxhp,golden,seed,dead,flash}
var squads: Array = [] # {p,target,state,seed} state 0=out 1=return
var tired: Array = [] # floats, seconds until a squadron is ready again
var ready_bees: int = 3
var total_bees: int = 3
var nectar: float = 30.0
var hive_hp: float = 100.0
var kills: int = 0
var needed: int = 16
var spawned: int = 0
var spawn_t: float = 0.0
var hive_flash: float = 0.0
var selected: Dictionary = {}
var select_t: float = 0.0
var banner: String = ""
var banner_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Bee Hive Protector",
		"tagline": "Tap the wasps — send your bee squadrons stinging!",
		"howto": "Wasps are diving on your hive! Tap a wasp (or tap near it) to dispatch a bee squadron from the hive. The bees intercept, sting, then fly home tired and need a short rest before they can launch again.\n\nStung wasps drop nectar, and flowers refill it slowly. Spend nectar with the RAISE BEES button to grow your squadron pool — you will need it when wasps arrive in bunches.\n\nGolden wasps are fast and tough but drop a nectar jackpot. If a wasp reaches the hive it chews the comb, so protect the hive's health and sting the full quota to win the level. SPACE sends bees at the lowest wasp, B raises bees.",
		"seed": 7606, "sfx_base": 523.0,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#7ec8e3"), "bg_bottom": Color("#d9f2c2"), "accent": Color("#f2a007"), "accent2": Color("#ffd60a"), "panel": Color("#3d2c07")},
		"over_demo": "The wasps overran the comb — but the queen believes in you. Tap earlier and raise more bees!",
	}

func hive_pos() -> Vector2:
	return Vector2(W * 0.5, bottom_y() - 318.0 * S)

func bee_cost() -> int:
	return 25 + (total_bees - 3) * 12

func game_start() -> void:
	needed = 12 + level * 4
	kills = 0
	spawned = 0
	hive_hp = 100.0
	nectar = 30.0
	total_bees = 3
	ready_bees = 3
	wasps.clear()
	squads.clear()
	tired.clear()
	selected = {}
	select_t = 0.0
	hive_flash = 0.0
	spawn_t = 0.8
	banner = "LEVEL " + str(level) + " — PROTECT THE HIVE!"
	banner_t = 2.2
	set_hint("Tap a wasp to send a bee squadron!")

func _spawn_wasp() -> void:
	var golden: bool = spawned >= 4 and rng.randf() < 0.10 + level * 0.012
	var hp: int = 1
	if rng.randf() < 0.30 + level * 0.04:
		hp = 2
	if level >= 3 and rng.randf() < 0.16:
		hp = 3
	if golden:
		hp = 2
	var start := Vector2(rng.randf_range(60.0, W - 60.0 * S), top_y() + 128.0 * S)
	# aim at a point around the hive so paths fan in
	var aim: Vector2 = hive_pos() + Vector2(rng.randf_range(-70.0, 70.0) * S, rng.randf_range(-40.0, 30.0) * S)
	var speed: float = (52.0 + level * 7.0 + rng.randf_range(0.0, 26.0)) * S
	if golden:
		speed *= 1.45
	var vel: Vector2 = (aim - start).normalized() * speed
	wasps.append({"p": start, "v": vel, "hp": hp, "maxhp": hp, "golden": golden,
		"seed": rng.randf() * TAU, "dead": false, "flash": 0.0, "wob": rng.randf_range(1.6, 2.6)})
	spawned += 1

func _dispatch(wasp: Dictionary) -> bool:
	if ready_bees <= 0:
		set_hint("All squadrons are tired — wait for them to rest!")
		play_sfx("hit", 0.7)
		return false
	ready_bees -= 1
	selected = wasp
	select_t = 0.7
	squads.append({"p": hive_pos() + Vector2(0, -70.0 * S), "target": wasp, "state": 0, "seed": rng.randf() * TAU})
	play_sfx("shoot", 1.35)
	burst(hive_pos() + Vector2(0, -70.0 * S), col("accent2"), 8, 160.0)
	return true

func _raise_bees() -> void:
	var cost: int = bee_cost()
	if nectar < float(cost):
		set_hint("Need " + str(cost) + " nectar to raise a new squadron!")
		play_sfx("hit", 0.7)
		return
	nectar -= float(cost)
	total_bees += 1
	ready_bees += 1
	play_sfx("coin", 1.1)
	floater(hive_pos() + Vector2(0, -150.0 * S), "NEW SQUADRON! (" + str(total_bees) + ")", col("accent"))
	burst(hive_pos() + Vector2(0, -90.0 * S), col("accent2"), 18, 240.0)

func game_button(id: String) -> bool:
	if id == "raise":
		_raise_bees()
		return true
	if id == "auto":
		_dispatch_lowest()
		return true
	return false

func _dispatch_lowest() -> void:
	var best_w: Dictionary = {}
	var best_y: float = -1.0
	for w in wasps:
		if not bool(w["dead"]) and Vector2(w["p"]).y > best_y:
			best_y = Vector2(w["p"]).y
			best_w = w
	if not best_w.is_empty():
		_dispatch(best_w)
	else:
		set_hint("No wasps in sight — enjoy the sunshine!")

func game_press(p: Vector2) -> void:
	# nearest wasp within a generous tap radius
	var best_w: Dictionary = {}
	var best_d: float = 170.0 * S
	for w in wasps:
		if bool(w["dead"]):
			continue
		var d: float = Vector2(w["p"]).distance_to(p)
		if d < best_d:
			best_d = d
			best_w = w
	if not best_w.is_empty():
		_dispatch(best_w)
	else:
		# tap empty sky: still send bees at the most dangerous wasp if tap is in upper field
		if p.y < hive_pos().y - 120.0 * S:
			_dispatch_lowest()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_SPACE or k == KEY_ENTER:
		_dispatch_lowest()
	elif k == KEY_B:
		_raise_bees()

func game_update(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	select_t = maxf(0.0, select_t - delta)
	hive_flash = maxf(0.0, hive_flash - delta * 2.2)
	nectar = minf(160.0, nectar + delta * 1.35) # flowers refill slowly
	# tired squadrons recover
	var still_tired: Array = []
	for t in tired:
		var nt: float = float(t) - delta
		if nt <= 0.0:
			ready_bees = mini(total_bees, ready_bees + 1)
			play_sfx("pop", 1.25)
			floater(hive_pos() + Vector2(rng.randf_range(-60.0, 60.0) * S, -130.0 * S), "READY!", Color("#2e7d32"))
		else:
			still_tired.append(nt)
	tired = still_tired
	# spawning until quota is reachable
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + wasps.size() < needed:
		spawn_t = maxf(0.85, 2.15 - level * 0.18) * rng.randf_range(0.75, 1.2)
		_spawn_wasp()
		if level >= 2 and rng.randf() < 0.22 + level * 0.03 and kills + wasps.size() < needed:
			_spawn_wasp() # bunches!
	# wasps dive with a wobble
	var dead_wasps: Array = []
	for w in wasps:
		if bool(w["dead"]):
			dead_wasps.append(w)
			continue
		w["flash"] = maxf(0.0, float(w["flash"]) - delta * 5.0)
		var vel: Vector2 = w["v"]
		var side := Vector2(-vel.y, vel.x).normalized()
		var wobble: Vector2 = side * sin(time * float(w["wob"]) * 3.0 + float(w["seed"])) * 34.0 * S
		w["p"] = Vector2(w["p"]) + (vel + wobble) * delta
		if Vector2(w["p"]).distance_to(hive_pos()) < 86.0 * S:
			w["dead"] = true
			dead_wasps.append(w)
			var dmg: float = 13.0 if bool(w["golden"]) else 9.0
			hive_hp -= dmg
			hive_flash = 1.0
			add_shake(11.0)
			play_sfx("explode", 0.9)
			burst(hive_pos(), Color("#ff7847"), 24, 330.0)
			floater(hive_pos() + Vector2(0, -120.0 * S), "HIVE CHEWED! -" + str(int(dmg)), Color("#c62828"))
	# squadrons intercept, sting, return tired
	var home: Vector2 = hive_pos() + Vector2(0, -70.0 * S)
	var done_squads: Array = []
	for sq in squads:
		var p: Vector2 = sq["p"]
		if int(sq["state"]) == 0:
			var target: Dictionary = sq["target"]
			if target.is_empty() or bool(target.get("dead", true)):
				sq["state"] = 1
			else:
				var tp: Vector2 = target["p"]
				var dirv: Vector2 = (tp - p)
				var dist: float = dirv.length()
				var step: float = 470.0 * S * delta
				if dist < 40.0 * S or dist <= step:
					sq["p"] = tp
					sq["state"] = 1
					_sting(target)
				else:
					sq["p"] = p + dirv.normalized() * step
		else:
			var dirv2: Vector2 = home - p
			var dist2: float = dirv2.length()
			var step2: float = 400.0 * S * delta
			if dist2 <= step2 + 6.0 * S:
				done_squads.append(sq)
				tired.append(2.6) # rest before next launch
			else:
				sq["p"] = p + dirv2.normalized() * step2
	for sq in done_squads:
		squads.erase(sq)
	for w in dead_wasps:
		wasps.erase(w)
	if hive_hp <= 0.0:
		hive_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The wasps chewed through the comb after " + str(kills) + " stings. Raise extra squadrons early next time!")
		return
	if kills >= needed:
		add_score(int(hive_hp) * 3 + int(nectar) + total_bees * 20)
		finish_game(true, "Quota stung! The hive stands at " + str(int(hive_hp)) + "% with " + str(total_bees) + " squadrons humming.")

func _sting(w: Dictionary) -> void:
	if bool(w["dead"]):
		return
	w["hp"] = int(w["hp"]) - 1
	w["flash"] = 1.0
	var p: Vector2 = w["p"]
	play_sfx("hit", 1.45)
	burst(p, col("accent2"), 12, 260.0)
	if int(w["hp"]) <= 0:
		w["dead"] = true
		kills += 1
		var golden: bool = bool(w["golden"])
		var pts: int = 220 if golden else 70
		var gain: float = 34.0 if golden else 9.0
		nectar = minf(160.0, nectar + gain)
		add_score(pts)
		play_sfx("coin", 1.3 if golden else 1.0)
		burst(p, Color("#ffd60a") if golden else Color("#ffb703"), 22, 340.0)
		floater(p, ("GOLDEN! +" if golden else "+") + str(pts), Color("#b8860b"))
		floater(p + Vector2(0, 38.0 * S), "+" + str(int(gain)) + " nectar", Color("#2e7d32"))
	else:
		# knocked back up a little
		w["p"] = p + Vector2(0, -46.0 * S)
		floater(p, "STUNG!", Color("#b8860b"))

func setup_demo() -> void:
	score = 940
	kills = 7
	spawned = 11
	hive_hp = 78.0
	nectar = 64.0
	total_bees = 4
	ready_bees = 1
	tired = [1.8]
	banner_t = 0.0
	wasps = [
		{"p": Vector2(W * 0.30, H * 0.30), "v": Vector2(30, 70) * S, "hp": 2, "maxhp": 2, "golden": false, "seed": 1.1, "dead": false, "flash": 0.0, "wob": 2.1},
		{"p": Vector2(W * 0.72, H * 0.24), "v": Vector2(-24, 84) * S, "hp": 2, "maxhp": 2, "golden": true, "seed": 3.2, "dead": false, "flash": 0.0, "wob": 2.4},
		{"p": Vector2(W * 0.55, H * 0.44), "v": Vector2(-8, 66) * S, "hp": 1, "maxhp": 1, "golden": false, "seed": 5.0, "dead": false, "flash": 0.0, "wob": 1.8},
		{"p": Vector2(W * 0.16, H * 0.52), "v": Vector2(42, 58) * S, "hp": 1, "maxhp": 1, "golden": false, "seed": 2.4, "dead": false, "flash": 0.0, "wob": 2.2},
	]
	squads = [
		{"p": Vector2(W * 0.44, H * 0.55), "target": wasps[2], "state": 0, "seed": 0.7},
		{"p": Vector2(W * 0.62, H * 0.62), "target": {}, "state": 1, "seed": 2.9},
	]
	selected = wasps[2]
	select_t = 0.7

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#bfe8f7"))
	# sun + flowers
	draw_circle(c + Vector2(r * 0.62, -r * 0.62), r * 0.24, Color("#ffd60a"))
	for o in [Vector2(-0.72, 0.72), Vector2(0.78, 0.66), Vector2(-0.35, 0.88)]:
		_draw_flower(c + o * r, r * 0.16, Color("#ff7bac"))
	_draw_hive(c + Vector2(0, r * 0.28), r * 0.62)
	_draw_bee(c + Vector2(-r * 0.58, -r * 0.42), r * 0.24, 0.5, false)
	_draw_bee(c + Vector2(r * 0.1, -r * 0.72), r * 0.20, -0.3, false)
	_draw_wasp(c + Vector2(r * 0.66, -r * 0.28), r * 0.26, true, 0.0)

func _draw_flower(p: Vector2, r: float, petal: Color) -> void:
	draw_line(p + Vector2(0, r * 0.4), p + Vector2(0, r * 1.5), Color("#2e7d32"), r * 0.22)
	for i in 6:
		var a: float = i * TAU / 6.0
		draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.48, petal)
	draw_circle(p, r * 0.42, Color("#ffd60a"))

func _draw_hive(c: Vector2, r: float) -> void:
	# branch
	draw_line(c + Vector2(-r * 1.7, -r * 1.25), c + Vector2(r * 1.7, -r * 1.05), Color("#6d4c2f"), r * 0.22)
	for o in [Vector2(-1.35, -1.3), Vector2(1.3, -1.18), Vector2(-0.9, -1.42)]:
		draw_circle(c + o * r, r * 0.34, Color("#43a047"))
	draw_line(c + Vector2(0, -r * 1.15), c + Vector2(0, -r * 0.82), Color("#6d4c2f"), r * 0.16)
	# layered skep body
	var layers: int = 6
	for i in layers:
		var t: float = float(i) / float(layers - 1)
		var wdt: float = r * (0.52 + 0.62 * sin(PI * (0.18 + 0.72 * t)))
		var y: float = c.y - r * 0.85 + t * r * 1.62
		var shade: Color = Color("#f2a007").lerp(Color("#c97b06"), t)
		if hive_flash > 0.0:
			shade = shade.lerp(Color("#ff5252"), hive_flash * 0.55)
		rr(Rect2(c.x - wdt, y - r * 0.17, wdt * 2.0, r * 0.34), shade, r * 0.16, Color(0, 0, 0, 0.25), 2)
		rr(Rect2(c.x - wdt * 0.92, y - r * 0.17, wdt * 0.8, r * 0.13), Color(1, 1, 1, 0.28), r * 0.06)
	# entrance + guard bees
	draw_circle(c + Vector2(0, r * 0.42), r * 0.30, Color("#4a2f05"))
	draw_arc(c + Vector2(0, r * 0.42), r * 0.30, 0, TAU, 28, Color("#8a5a12"), r * 0.07)
	for i in 3:
		var a: float = time * 2.2 + i * TAU / 3.0
		_draw_bee(c + Vector2(cos(a) * r * 0.85, r * 0.1 + sin(a) * r * 0.42), r * 0.13, cos(a) * 0.6, false)

func _draw_bee(p: Vector2, r: float, tilt: float, tired_look: bool) -> void:
	var flap: float = sin(time * 34.0 + p.x * 0.05) * 0.5
	# wings
	draw_circle(p + Vector2(-r * 0.35, -r * (0.75 + flap * 0.25)), r * 0.55, Color(1, 1, 1, 0.65))
	draw_circle(p + Vector2(r * 0.35, -r * (0.75 - flap * 0.25)), r * 0.55, Color(1, 1, 1, 0.65))
	# body with stripes (tilt via offset)
	var off := Vector2(sin(tilt), -absf(cos(tilt)) * 0.2) * r * 0.2
	draw_circle(p + off, r, Color("#ffd60a"))
	draw_arc(p + off, r * 0.98, 0, TAU, 24, Color(0, 0, 0, 0.25), r * 0.08)
	for fx in [-0.45, 0.05, 0.55]:
		var x: float = p.x + off.x + fx * r
		var hh: float = r * sqrt(maxf(0.05, 1.0 - fx * fx)) * 0.92
		draw_line(Vector2(x, p.y + off.y - hh), Vector2(x, p.y + off.y + hh), Color("#2b2b2b"), r * 0.34)
	# face + stinger
	draw_circle(p + off + Vector2(r * 0.55, -r * 0.25), r * 0.16, Color("#2b2b2b"))
	draw_circle(p + off + Vector2(r * 0.60, -r * 0.32), r * 0.06, Color.WHITE)
	var sting := PackedVector2Array([p + off + Vector2(-r * 0.95, -r * 0.22), p + off + Vector2(-r * 0.95, r * 0.22), p + off + Vector2(-r * 1.45, 0)])
	draw_colored_polygon(sting, Color("#2b2b2b"))
	if tired_look:
		text_center("z", p + Vector2(r * 0.9, -r * 1.1), r * 1.1, Color("#33691e"), r * 2.0)

func _draw_wasp(p: Vector2, r: float, golden: bool, flash: float) -> void:
	var flap: float = sin(time * 40.0 + p.y * 0.06) * 0.5
	draw_circle(p + Vector2(-r * 0.55, -r * (0.8 + flap * 0.3)), r * 0.62, Color(0.85, 0.95, 1.0, 0.6))
	draw_circle(p + Vector2(r * 0.55, -r * (0.8 - flap * 0.3)), r * 0.62, Color(0.85, 0.95, 1.0, 0.6))
	# long abdomen angled down toward hive
	var body: Color = Color("#ffcf3f") if golden else Color("#e8890c")
	if flash > 0.0:
		body = body.lerp(Color.WHITE, flash * 0.8)
	var abd := PackedVector2Array()
	for i in 14:
		var a: float = i * TAU / 14.0
		abd.append(p + Vector2(cos(a) * r * 0.78, sin(a) * r * 1.25 + r * 0.35))
	draw_colored_polygon(abd, body)
	for fy in [0.05, 0.55, 1.0]:
		var wdt: float = r * 0.78 * sqrt(maxf(0.05, 1.0 - pow((fy - 0.35) / 1.25, 2.0)))
		draw_line(p + Vector2(-wdt, r * fy), p + Vector2(wdt, r * fy), Color("#26221c"), r * 0.30)
	if golden:
		draw_arc(p + Vector2(0, r * 0.35), r * 1.05, 0, TAU, 32, Color(1.0, 0.84, 0.0, 0.55 + 0.3 * sin(time * 6.0)), r * 0.12)
	# head, angry eyes, antennae, stinger
	draw_circle(p + Vector2(0, -r * 0.95), r * 0.62, Color("#3a2c14") if not golden else Color("#8a5a00"))
	for sx in [-1.0, 1.0]:
		draw_line(p + Vector2(sx * r * 0.25, -r * 1.45), p + Vector2(sx * r * 0.7, -r * 1.95), Color("#26221c"), r * 0.12)
		draw_circle(p + Vector2(sx * r * 0.7, -r * 1.95), r * 0.14, Color("#26221c"))
		draw_circle(p + Vector2(sx * r * 0.28, -r * 1.0), r * 0.17, Color("#ff3b30"))
		draw_line(p + Vector2(sx * r * 0.08, -r * 1.28), p + Vector2(sx * r * 0.48, -r * 1.12), Color("#26221c"), r * 0.14)
	var sting := PackedVector2Array([p + Vector2(-r * 0.2, r * 1.5), p + Vector2(r * 0.2, r * 1.5), p + Vector2(0, r * 2.05)])
	draw_colored_polygon(sting, Color("#26221c"))

func game_draw() -> void:
	# meadow hills + flowers (seeded, stable)
	draw_circle(Vector2(W * 0.12, bottom_y() + 130.0 * S), 300.0 * S, Color("#8fd06a"))
	draw_circle(Vector2(W * 0.92, bottom_y() + 150.0 * S), 330.0 * S, Color("#79c25c"))
	var fr := RandomNumberGenerator.new()
	fr.seed = 7606
	var petal_cols: Array = [Color("#ff7bac"), Color("#ffffff"), Color("#b388ff"), Color("#ff9f43")]
	for i in 26:
		var fp := Vector2(fr.randf_range(24.0, W - 24.0 * S), fr.randf_range(H * 0.66, bottom_y() - 60.0 * S))
		_draw_flower(fp, fr.randf_range(9.0, 15.0) * S, petal_cols[i % 4])
	# dotted flight paths from wasps to hive
	for w in wasps:
		var p: Vector2 = w["p"]
		var hp2: Vector2 = hive_pos()
		for i in range(1, 6):
			var dp: Vector2 = p.lerp(hp2, float(i) / 6.0)
			draw_circle(dp, 4.0 * S, Color(0.75, 0.2, 0.15, 0.28))
	# hive + wasps + squadrons
	_draw_hive(hive_pos(), 92.0 * S)
	for w in wasps:
		var p2: Vector2 = w["p"]
		if select_t > 0.0 and w == selected:
			draw_arc(p2, 56.0 * S, time * 4.0, time * 4.0 + TAU * 0.8, 36, Color("#c62828"), 5.0 * S)
		_draw_wasp(p2, 30.0 * S, bool(w["golden"]), float(w["flash"]))
		if int(w["maxhp"]) > 1:
			for i in int(w["maxhp"]):
				var pip_c: Color = Color("#c62828") if i < int(w["hp"]) else Color(0, 0, 0, 0.25)
				draw_circle(p2 + Vector2((float(i) - float(int(w["maxhp"]) - 1) / 2.0) * 20.0, -72.0) * S, 7.0 * S, pip_c)
	for sq in squads:
		var sp: Vector2 = sq["p"]
		var returning: bool = int(sq["state"]) == 1
		for i in 3:
			var a: float = time * 5.0 + float(sq["seed"]) + i * TAU / 3.0
			_draw_bee(sp + Vector2(cos(a), sin(a)) * 26.0 * S, 17.0 * S, cos(a) * 0.5, returning)
	# HUD
	hud("SCORE  " + str(score), "STUNG " + str(kills) + "/" + str(needed))
	var bw: float = W - 2.0 * margin()
	var hb := Rect2(margin(), top_y() + 68.0 * S, bw * 0.58, 30.0 * S)
	rr(hb, Color(0, 0, 0, 0.42), 15.0 * S)
	var hc: Color = Color("#2ee66b") if hive_hp > 45.0 else (Color("#ffb703") if hive_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * clampf(hive_hp, 0.0, 100.0) / 100.0, hb.size.y - 6.0 * S)), hc, 12.0 * S)
	text_center("HIVE " + str(int(hive_hp)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	var nb := Rect2(margin() + bw * 0.60, top_y() + 68.0 * S, bw * 0.40, 30.0 * S)
	rr(nb, Color(0, 0, 0, 0.42), 15.0 * S)
	rr(Rect2(nb.position + Vector2(3, 3) * S, Vector2((nb.size.x - 6.0 * S) * clampf(nectar, 0.0, 160.0) / 160.0, nb.size.y - 6.0 * S)), Color("#ffb703"), 12.0 * S)
	text_center("NECTAR " + str(int(nectar)), nb.get_center(), 21.0 * S, Color.WHITE, nb.size.x)
	# squadron readiness pips
	var pip_y: float = top_y() + 122.0 * S
	text_left("SQUADRONS", Vector2(margin(), pip_y), 22.0 * S, Color("#33691e"))
	for i in total_bees:
		var px: float = margin() + 150.0 * S + i * 40.0 * S
		var ready: bool = i < ready_bees
		var busy: bool = i >= ready_bees and i < ready_bees + squads.size()
		draw_circle(Vector2(px, pip_y), 15.0 * S, Color("#ffd60a") if ready else (Color("#ffb703") if busy else Color(0, 0, 0, 0.28)))
		draw_line(Vector2(px - 4.0 * S, pip_y - 12.0 * S), Vector2(px - 4.0 * S, pip_y + 12.0 * S), Color("#2b2b2b"), 5.0 * S)
		draw_line(Vector2(px + 5.0 * S, pip_y - 12.0 * S), Vector2(px + 5.0 * S, pip_y + 12.0 * S), Color("#2b2b2b"), 5.0 * S)
	text_right("READY " + str(ready_bees) + "/" + str(total_bees), Vector2(W - margin(), pip_y), 22.0 * S, Color("#33691e"))
	if banner_t > 0.0:
		text_center(banner, Vector2(W * 0.5, top_y() + 176.0 * S), 34.0 * S, Color("#4a2f05"), W - 60.0 * S)
	# buttons above hint area
	var by: float = bottom_y() - 196.0 * S
	var cost: int = bee_cost()
	var raise_col: Color = col("accent") if nectar >= float(cost) else Color(0.45, 0.42, 0.38, 0.9)
	add_button("raise", Rect2(margin(), by, bw * 0.56, 76.0 * S), "RAISE BEES  (" + str(cost) + " nectar)", raise_col, Color.WHITE, 27.0)
	add_button("auto", Rect2(margin() + bw * 0.59, by, bw * 0.41, 76.0 * S), "SEND BEES!", Color("#2e7d32"), Color.WHITE, 28.0)
