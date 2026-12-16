extends "res://scripts/framework.gd"
# Volcano Island Defense — time three charging lava vents and buy rock-thrower
# towers to stop boat raiders crossing the beach toward your village.

var invaders: Array = [] # {p,lane,hp,maxhp,speed,kind,burn,walk,flash}
var vents: Array = [] # {lane,charge,overheat,erupt}
var towers: Array = [] # {p,lvl,cd,flash}
var rocks: Array = [] # {from,to,t,dur,target,dmg}
var boats: Array = [] # {lane,t}
var shells: int = 80
var village_hp: float = 100.0
var kills: int = 0
var needed: int = 24
var spawn_t: float = 0.0
var shell_t: float = 0.0
var village_flash: float = 0.0

const TOWER_COST := 40
const UPGRADE_COSTS := [0, 35, 55]

func config() -> Dictionary:
	return {
		"title": "Volcano Island Defense",
		"tagline": "Time the lava vents. Sink the raid. Save the village!",
		"howto": "Raider boats land on the beach and charge down three lanes toward your village. Each lane has a lava vent that slowly charges — tap a vent (or press 1, 2, 3) to erupt a column of lava over its lane.\n\nTiming is everything: erupt near full charge for a devastating blast. Erupt too early and the vent overheats, smoking uselessly while it cools. Enemies caught in lava keep burning.\n\nTap a wooden platform to build a rock-thrower tower for 40 shells; tap again to upgrade. Kills earn shells. Reach the defeat quota before village health hits zero!",
		"seed": 7404, "sfx_base": 262.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 293.7, 246.9],
		"palette": {"bg_top": Color("#3a1c5c"), "bg_bottom": Color("#ff9a5c"), "accent": Color("#ff5722"), "accent2": Color("#ffd60a"), "panel": Color("#33182e")},
		"over_demo": "The village drums beat on under a calm volcano, and the beach is quiet again.",
	}

func lane_y(lane: int) -> float:
	return top_y() + (150.0 + float(lane) * 138.0) * S

func vent_x() -> float:
	return 640.0 * S

func village_x() -> float:
	return W - 188.0 * S

func _make_towers() -> void:
	towers.clear()
	var spots := [
		Vector2(452, 219), Vector2(830, 219), Vector2(452, 357),
		Vector2(830, 357), Vector2(452, 495), Vector2(830, 495),
	]
	for s in spots:
		towers.append({"p": Vector2(s.x * S, top_y() + (s.y - 24.0) * S), "lvl": 0, "cd": 0.0, "flash": 0.0})

func game_start() -> void:
	needed = 18 + level * 6
	kills = 0
	shells = 70 + level * 10
	village_hp = 100.0
	spawn_t = 1.0
	shell_t = 0.0
	village_flash = 0.0
	invaders.clear()
	rocks.clear()
	boats.clear()
	vents.clear()
	for lane in 3:
		vents.append({"lane": lane, "charge": 55.0 + lane * 15.0, "overheat": 0.0, "erupt": 0.0})
	_make_towers()
	set_hint("Tap a glowing vent to erupt — full charge hits hardest!")

func _spawn_invader() -> void:
	var roll := rng.randf()
	var kind := "raider"
	var hp := 34.0 + level * 9.0
	var speed := (42.0 + level * 3.5 + rng.randf_range(0.0, 9.0)) * S
	if roll > 0.85:
		kind = "brute"
		hp = 145.0 + level * 36.0
		speed *= 0.52
	elif roll > 0.62:
		kind = "shield"
		hp = 76.0 + level * 18.0
		speed *= 0.76
	elif roll > 0.4:
		kind = "runner"
		hp = 21.0 + level * 5.0
		speed *= 1.62
	var lane := rng.randi_range(0, 2)
	boats.append({"lane": lane, "t": 0.0})
	invaders.append({"p": Vector2(196.0 * S, lane_y(lane)), "lane": lane, "hp": hp, "maxhp": hp,
		"speed": speed, "kind": kind, "burn": 0.0, "walk": rng.randf() * TAU, "flash": 0.0})

func _erupt(lane: int) -> void:
	var vent: Dictionary = vents[lane]
	var at := Vector2(vent_x(), lane_y(lane))
	if float(vent["overheat"]) > 0.0:
		play_sfx("hit", 0.55)
		floater(at + Vector2(0, -96) * S, "OVERHEATED!", Color("#ff8a8a"))
		return
	if float(vent["erupt"]) > 0.0:
		return
	var charge := float(vent["charge"])
	var full := charge >= 92.0
	var weak := charge < 55.0
	vent["erupt"] = 0.85
	vent["charge"] = 0.0
	if weak:
		vent["overheat"] = 6.5
		floater(at + Vector2(0, -110) * S, "TOO EARLY — OVERHEAT!", Color("#ffb703"))
	else:
		floater(at + Vector2(0, -110) * S, "FULL ERUPTION!" if full else "ERUPTION!", col("accent2"))
	add_shake(10.0 if full else 6.0)
	play_sfx("explode", 0.9 if full else 1.1)
	burst(at + Vector2(0, -40) * S, Color("#ff5722"), 36 if full else 22, 420.0)
	burst(at + Vector2(0, -70) * S, col("accent2"), 18, 340.0)
	var half_w := (196.0 if full else (150.0 if not weak else 96.0)) * S
	var dmg := (120.0 if full else (78.0 if not weak else 34.0)) + level * 8.0
	for e in invaders:
		if int(e["lane"]) == lane and absf(Vector2(e["p"]).x - vent_x()) < half_w:
			e["hp"] = float(e["hp"]) - dmg
			e["burn"] = 3.2
			e["flash"] = 0.16

func _tap_tower(p: Vector2) -> bool:
	for tw in towers:
		if p.distance_to(Vector2(tw["p"])) < 54.0 * S:
			var lvl := int(tw["lvl"])
			if lvl >= 3:
				floater(Vector2(tw["p"]) + Vector2(0, -84) * S, "MAX LEVEL", col("accent2"))
				play_sfx("click", 0.8)
				return true
			var cost := TOWER_COST if lvl == 0 else int(UPGRADE_COSTS[lvl])
			if shells < cost:
				play_sfx("hit", 0.6)
				floater(Vector2(tw["p"]) + Vector2(0, -84) * S, "NEED " + str(cost) + " SHELLS", Color("#ff8a8a"))
				return true
			shells -= cost
			tw["lvl"] = lvl + 1
			tw["cd"] = 0.3
			tw["flash"] = 0.4
			play_sfx("match" if lvl == 0 else "coin", 0.95)
			burst(Vector2(tw["p"]) + Vector2(0, -50) * S, Color("#a1887f"), 16, 220.0)
			floater(Vector2(tw["p"]) + Vector2(0, -98) * S,
				"ROCK-THROWER!" if lvl == 0 else "LEVEL " + str(lvl + 1) + "!", col("accent2"))
			return true
	return false

func game_update(delta: float) -> void:
	village_flash = maxf(0.0, village_flash - delta * 2.0)
	shell_t += delta
	if shell_t >= 2.6:
		shell_t = 0.0
		shells += 3
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + invaders.size() < needed:
		spawn_t = maxf(0.65, 2.0 - level * 0.17) * rng.randf_range(0.7, 1.25)
		_spawn_invader()
		if level >= 3 and rng.randf() < 0.3:
			_spawn_invader()
	var dead_boats: Array = []
	for b in boats:
		b["t"] = float(b["t"]) + delta
		if float(b["t"]) > 2.6:
			dead_boats.append(b)
	for b in dead_boats:
		boats.erase(b)
	# vents charge
	for vent in vents:
		vent["erupt"] = maxf(0.0, float(vent["erupt"]) - delta)
		if float(vent["overheat"]) > 0.0:
			vent["overheat"] = float(vent["overheat"]) - delta
			if rng.randf() < delta * 8.0:
				burst(Vector2(vent_x() + rng.randf_range(-20.0, 20.0) * S, lane_y(int(vent["lane"])) - 44.0 * S),
					Color(0.45, 0.45, 0.5, 0.8), 2, 70.0)
		else:
			vent["charge"] = minf(100.0, float(vent["charge"]) + delta * (100.0 / maxf(5.2, 8.2 - level * 0.35)))
	# towers throw rocks
	for tw in towers:
		tw["flash"] = maxf(0.0, float(tw["flash"]) - delta)
		var lvl := int(tw["lvl"])
		if lvl <= 0:
			continue
		tw["cd"] = float(tw["cd"]) - delta
		if float(tw["cd"]) > 0.0:
			continue
		var reach := (252.0 + lvl * 30.0) * S
		var target: Dictionary = {}
		var best_x := -1.0
		for e in invaders:
			if Vector2(tw["p"]).distance_to(Vector2(e["p"])) < reach and Vector2(e["p"]).x > best_x:
				best_x = Vector2(e["p"]).x
				target = e
		if not target.is_empty():
			tw["cd"] = maxf(0.75, 1.45 - float(lvl) * 0.2)
			tw["flash"] = 0.25
			var lead := Vector2(target["p"]) + Vector2(float(target["speed"]) * 0.55, -26.0 * S)
			rocks.append({"from": Vector2(tw["p"]) + Vector2(0, -78) * S, "to": lead,
				"t": 0.0, "dur": 0.55, "dmg": 24.0 + float(lvl) * 15.0 + level * 2.5})
			play_sfx("bounce", rng.randf_range(0.85, 1.05))
		else:
			tw["cd"] = 0.16
	var dead_rocks: Array = []
	for rk in rocks:
		rk["t"] = float(rk["t"]) + delta
		if float(rk["t"]) >= float(rk["dur"]):
			dead_rocks.append(rk)
			var at: Vector2 = rk["to"]
			burst(at, Color("#a1887f"), 12, 220.0)
			play_sfx("hit", 0.9)
			for e in invaders:
				if Vector2(e["p"]).distance_to(at + Vector2(0, 26) * S) < 74.0 * S:
					e["hp"] = float(e["hp"]) - float(rk["dmg"])
					e["flash"] = 0.14
	for rk in dead_rocks:
		rocks.erase(rk)
	# invaders advance
	var dead: Array = []
	for e in invaders:
		e["flash"] = maxf(0.0, float(e["flash"]) - delta)
		var p: Vector2 = e["p"]
		if float(e["burn"]) > 0.0:
			e["burn"] = float(e["burn"]) - delta
			e["hp"] = float(e["hp"]) - 15.0 * delta
			if rng.randf() < delta * 7.0:
				burst(p + Vector2(0, -30) * S, Color("#ff8a3d"), 2, 90.0)
		p.x += float(e["speed"]) * delta
		e["walk"] = float(e["walk"]) + delta * float(e["speed"]) / (15.0 * S)
		e["p"] = p
		if float(e["hp"]) <= 0.0:
			dead.append(e)
			kills += 1
			var reward := 12
			var pts := 65
			if str(e["kind"]) == "brute":
				reward = 32
				pts = 175
			elif str(e["kind"]) == "shield":
				reward = 18
				pts = 100
			elif str(e["kind"]) == "runner":
				reward = 10
				pts = 70
			shells += reward
			add_score(pts)
			play_sfx("coin", rng.randf_range(0.95, 1.2))
			burst(p + Vector2(0, -28) * S, col("accent2"), 15, 250.0)
			floater(p + Vector2(0, -74) * S, "+" + str(pts) + "  +" + str(reward) + "🐚", col("accent2"))
		elif p.x >= village_x() - 10.0 * S:
			dead.append(e)
			var dmg := 8.0
			if str(e["kind"]) == "brute":
				dmg = 20.0
			elif str(e["kind"]) == "shield":
				dmg = 11.0
			village_hp -= dmg
			village_flash = 1.0
			add_shake(11.0)
			play_sfx("explode", 0.8)
			burst(Vector2(village_x(), p.y - 30.0 * S), Color("#ff7847"), 24, 340.0)
			floater(Vector2(village_x() - 76.0 * S, p.y - 76.0 * S), "VILLAGE -" + str(int(dmg)), Color("#ff8a8a"))
	for e in dead:
		invaders.erase(e)
	if village_hp <= 0.0:
		village_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The village fell after " + str(kills) + " raiders were stopped. The volcano remembers — try again!")
		return
	if kills >= needed:
		add_score(int(village_hp) * 5 + shells * 2)
		finish_game(true, "The raid broke on lava and stone with the village at " + str(int(village_hp)) + "%. The drums celebrate!")

func game_press(p: Vector2) -> void:
	for vent in vents:
		var at := Vector2(vent_x(), lane_y(int(vent["lane"])))
		if p.distance_to(at) < 84.0 * S:
			_erupt(int(vent["lane"]))
			return
	_tap_tower(p)

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_1:
		_erupt(0)
	elif k == KEY_2:
		_erupt(1)
	elif k == KEY_3:
		_erupt(2)

func setup_demo() -> void:
	score = 1490
	kills = 13
	shells = 104
	village_hp = 86.0
	vents.clear()
	vents.append({"lane": 0, "charge": 100.0, "overheat": 0.0, "erupt": 0.0})
	vents.append({"lane": 1, "charge": 0.0, "overheat": 0.0, "erupt": 0.62})
	vents.append({"lane": 2, "charge": 64.0, "overheat": 0.0, "erupt": 0.0})
	_make_towers()
	var built := {0: 2, 1: 1, 3: 2, 4: 1, 5: 3}
	for idx in built.keys():
		towers[int(idx)]["lvl"] = int(built[idx])
		towers[int(idx)]["cd"] = 0.7
	var spec := [
		[340.0, 0, "raider", 0.85], [700.0, 0, "shield", 0.7], [300.0, 1, "runner", 1.0],
		[580.0, 1, "raider", 0.45], [780.0, 1, "brute", 0.8], [420.0, 2, "shield", 0.9],
		[880.0, 2, "raider", 0.6],
	]
	invaders.clear()
	for s in spec:
		var hp := 90.0 * float(s[3])
		invaders.append({"p": Vector2(float(s[0]) * S, lane_y(int(s[1]))), "lane": int(s[1]),
			"hp": hp, "maxhp": 90.0, "speed": 44.0 * S, "kind": str(s[2]),
			"burn": 2.4 if int(s[1]) == 1 else 0.0, "walk": float(s[0]) * 0.05, "flash": 0.0})
	boats = [{"lane": 0, "t": 0.6}, {"lane": 2, "t": 1.3}]
	rocks.clear()
	rocks.append({"from": Vector2(towers[0]["p"]) + Vector2(0, -78) * S,
		"to": Vector2(700.0 * S, lane_y(0) - 26.0 * S), "t": 0.3, "dur": 0.55, "dmg": 40.0})
	rocks.append({"from": Vector2(towers[5]["p"]) + Vector2(0, -78) * S,
		"to": Vector2(880.0 * S, lane_y(2) - 26.0 * S), "t": 0.18, "dur": 0.55, "dmg": 55.0})

func _draw_invader(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	var kind := str(e["kind"])
	var sc := 1.0
	if kind == "brute":
		sc = 1.5
	elif kind == "runner":
		sc = 0.88
	var bob := sin(float(e["walk"]) * 2.0) * 3.0 * S
	var base := p + Vector2(0, bob)
	draw_circle(p + Vector2(0, 9) * S, 22.0 * S * sc, Color(0, 0, 0, 0.22))
	for side in [-1.0, 1.0]:
		var swing := sin(float(e["walk"]) * 2.0 + (0.0 if side < 0.0 else PI)) * 13.0 * S
		draw_line(base + Vector2(side * 7.0, -16.0) * S * sc, base + Vector2(swing, 8.0) * S * sc,
			Color("#5d4037"), 8.0 * S * sc)
	var body := Color("#c62828")
	if kind == "shield":
		body = Color("#6a1b9a")
	elif kind == "runner":
		body = Color("#00838f")
	elif kind == "brute":
		body = Color("#4e342e")
	if float(e["flash"]) > 0.0:
		body = Color.WHITE
	rr(Rect2(base + Vector2(-17, -58) * S * sc, Vector2(34, 46) * S * sc), body, 12.0 * S * sc, Color(0, 0, 0, 0.35), 2)
	# grass skirt / belt + spear arm
	for i in 5:
		var sx := -14.0 + i * 7.0
		draw_line(base + Vector2(sx, -18) * S * sc, base + Vector2(sx + 3.0, -2) * S * sc, Color("#7cb342"), 5.0 * S * sc)
	draw_line(base + Vector2(14, -48) * S * sc, base + Vector2(28, -34) * S * sc, Color("#a9714b"), 8.0 * S * sc)
	draw_line(base + Vector2(28, -66) * S * sc, base + Vector2(28, -8) * S * sc, Color("#8a5a33"), 5.0 * S * sc)
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(28, -86) * S * sc, base + Vector2(21, -64) * S * sc,
		base + Vector2(35, -64) * S * sc]), Color("#cfd8dc"))
	draw_circle(base + Vector2(0, -72) * S * sc, 15.0 * S * sc, Color("#a9714b"))
	# feather headdress
	for i in 5:
		var a := -PI / 2.0 + (i - 2) * 0.42
		var tip := base + Vector2(cos(a), sin(a)) * 34.0 * S * sc + Vector2(0, -66) * S * sc
		draw_line(base + Vector2(0, -80) * S * sc, tip,
			[Color("#e63946"), Color("#ffd60a"), Color("#2a9d8f")][i % 3], 6.0 * S * sc)
	draw_circle(base + Vector2(6, -72) * S * sc, 3.0 * S * sc, Color("#263238"))
	if kind == "shield":
		rr(Rect2(base + Vector2(16, -68) * S, Vector2(20, 60) * S), Color("#8a5a33"), 9.0 * S, Color("#5d3a17"), 3)
		draw_circle(base + Vector2(26, -38) * S, 7.0 * S, col("accent2"))
	var frac := clampf(float(e["hp"]) / maxf(1.0, float(e["maxhp"])), 0.0, 1.0)
	var bw := 52.0 * S * sc
	rr(Rect2(p + Vector2(-bw / 2.0, -122.0 * S * sc), Vector2(bw, 9.0 * S)), Color(0, 0, 0, 0.45), 4.0 * S)
	rr(Rect2(p + Vector2(-bw / 2.0 + 1.5 * S, -122.0 * S * sc + 1.5 * S), Vector2((bw - 3.0 * S) * frac, 6.0 * S)),
		Color("#2ee66b") if frac > 0.4 else Color("#ff4757"), 3.0 * S)

func _draw_vent(vent: Dictionary) -> void:
	var lane := int(vent["lane"])
	var c := Vector2(vent_x(), lane_y(lane))
	var charge := float(vent["charge"])
	var overheated := float(vent["overheat"]) > 0.0
	# cracked basalt mound
	draw_circle(c + Vector2(0, 16) * S, 62.0 * S, Color(0, 0, 0, 0.2))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-64, 26) * S, c + Vector2(-30, -34) * S, c + Vector2(30, -34) * S,
		c + Vector2(64, 26) * S]), Color("#4e342e"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -34) * S, c + Vector2(30, -34) * S, c + Vector2(64, 26) * S,
		c + Vector2(0, 26) * S]), Color("#3e2723"))
	# lava pool grows with charge
	var pool_r := (13.0 + charge * 0.17) * S
	var lava := Color("#ff5722") if not overheated else Color("#6d4c41")
	draw_circle(c + Vector2(0, -32) * S, pool_r + 8.0 * S, Color(lava, 0.35 + charge / 220.0))
	draw_circle(c + Vector2(0, -32) * S, pool_r, lava)
	draw_circle(c + Vector2(-5, -36) * S, pool_r * 0.45, col("accent2") if not overheated else Color("#8d6e63"))
	# lava cracks
	for i in 4:
		var a := 0.5 + i * 0.62
		var crack_col := Color(1.0, 0.45, 0.12, 0.25 + charge / 140.0) if not overheated else Color(0.4, 0.35, 0.33, 0.7)
		draw_line(c + Vector2(0, -26) * S, c + Vector2(cos(a) * 52.0, 8.0 + sin(a) * 16.0) * S, crack_col, 4.0 * S)
	# charge ring
	var ring_col := col("accent2") if charge >= 92.0 else (Color("#ff8a3d") if charge >= 55.0 else Color(1, 1, 1, 0.65))
	if overheated:
		ring_col = Color("#9e9e9e")
	draw_arc(c + Vector2(0, -8) * S, 74.0 * S, -PI / 2.0, -PI / 2.0 + TAU * (charge / 100.0 if not overheated else float(vent["overheat"]) / 6.5),
		48, ring_col, 8.0 * S)
	if charge >= 92.0 and not overheated:
		var pulse := 0.6 + 0.4 * sin(time * 7.0)
		draw_arc(c + Vector2(0, -8) * S, 86.0 * S, 0, TAU, 48, Color(col("accent2"), pulse), 5.0 * S)
		text_center("TAP!", c + Vector2(0, -104) * S, 30.0 * S, col("accent2"), 140.0 * S)
	elif overheated:
		text_center("COOLING…", c + Vector2(0, -104) * S, 24.0 * S, Color(1, 1, 1, 0.85), 180.0 * S)
	else:
		text_center(str(int(charge)) + "%", c + Vector2(0, -104) * S, 25.0 * S, Color.WHITE, 120.0 * S)
	# eruption column
	if float(vent["erupt"]) > 0.0:
		var f := float(vent["erupt"]) / 0.85
		var h := 250.0 * S * sin(clampf(f, 0.0, 1.0) * PI)
		for i in 7:
			var fx := c.x + (i - 3) * 26.0 * S
			var fh := h * (1.0 - absf(float(i - 3)) * 0.13)
			draw_colored_polygon(PackedVector2Array([
				Vector2(fx - 24.0 * S, c.y + 18.0 * S), Vector2(fx, c.y + 18.0 * S - fh),
				Vector2(fx + 24.0 * S, c.y + 18.0 * S)]), Color(1.0, 0.42, 0.1, 0.85 * f + 0.15))
			draw_circle(Vector2(fx, c.y - fh * 0.55), 13.0 * S, Color(1.0, 0.72, 0.2, 0.9 * f + 0.1))
		draw_circle(c + Vector2(0, -h - 6.0 * S), 30.0 * S, Color(1.0, 0.85, 0.3, 0.9 * f))

func _draw_tower(tw: Dictionary) -> void:
	var p: Vector2 = tw["p"]
	var lvl := int(tw["lvl"])
	# wooden platform
	for side in [-1.0, 1.0]:
		draw_line(p + Vector2(side * 30, 34) * S, p + Vector2(side * 16, -18) * S, Color("#6d4c2f"), 10.0 * S)
	rr(Rect2(p + Vector2(-42, -26) * S, Vector2(84, 16) * S), Color("#8a5a33"), 6.0 * S, Color("#5d3a17"), 2)
	for i in 4:
		draw_line(p + Vector2(-30.0 + i * 20.0, -26) * S, p + Vector2(-30.0 + i * 20.0, -10) * S, Color(0, 0, 0, 0.25), 3.0 * S)
	if lvl == 0:
		var pulse := 0.55 + 0.4 * sin(time * 3.4 + p.x * 0.01)
		draw_arc(p + Vector2(0, -8) * S, 40.0 * S, 0, TAU, 40, Color(col("accent2"), pulse), 4.0 * S)
		text_center("+", p + Vector2(0, -12) * S, 42.0 * S, Color(col("accent2"), pulse))
		text_center("40🐚", p + Vector2(0, 56) * S, 21.0 * S, Color.WHITE, 110.0 * S)
		return
	# thrower frame + arm + rock
	var lift := float(tw["flash"]) * 3.0
	draw_line(p + Vector2(-24, -26) * S, p + Vector2(0, -62) * S, Color("#6d4c2f"), 9.0 * S)
	draw_line(p + Vector2(24, -26) * S, p + Vector2(0, -62) * S, Color("#6d4c2f"), 9.0 * S)
	var arm_a := -2.25 + lift * 0.55
	var tip := p + Vector2(0, -62) * S + Vector2(cos(arm_a), sin(arm_a)) * 52.0 * S
	draw_line(p + Vector2(0, -62) * S, tip, Color("#8a5a33"), 9.0 * S)
	draw_circle(tip, 15.0 * S + lvl * 2.0 * S, Color("#78909c"))
	draw_circle(tip + Vector2(-5, -5) * S, 6.0 * S, Color("#a7bcc7"))
	# little operator + thatch shade
	draw_circle(p + Vector2(26, -44) * S, 11.0 * S, Color("#a9714b"))
	rr(Rect2(p + Vector2(16, -34) * S, Vector2(20, 24) * S), Color("#2a9d8f"), 7.0 * S)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-46, -96) * S, p + Vector2(0, -126) * S, p + Vector2(46, -96) * S]), Color("#c9a227"))
	draw_line(p + Vector2(0, -96) * S, p + Vector2(0, -62) * S, Color("#6d4c2f"), 6.0 * S)
	for i in lvl:
		draw_circle(p + Vector2((i - (lvl - 1) / 2.0) * 18.0, 52.0) * S, 6.0 * S, col("accent2"))
	if lvl < 3:
		text_center(str(int(UPGRADE_COSTS[lvl])) + "🐚", p + Vector2(0, 76) * S, 20.0 * S, Color(1, 1, 1, 0.85), 110.0 * S)

func _draw_village() -> void:
	var vx := village_x()
	var top := top_y() + 92.0 * S
	var bot := lane_y(2) + 66.0 * S
	rr(Rect2(vx, top, W - vx + 8.0 * S, bot - top), Color(0.16, 0.4, 0.24, 0.9), 10.0 * S)
	for lane in 3:
		var hy := lane_y(lane)
		var hx := vx + 92.0 * S
		# hut
		rr(Rect2(hx - 52.0 * S, hy - 44.0 * S, 104.0 * S, 84.0 * S), Color("#a9714b"), 8.0 * S, Color("#6d4c2f"), 3)
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx - 66.0 * S, hy - 40.0 * S), Vector2(hx, hy - 108.0 * S),
			Vector2(hx + 66.0 * S, hy - 40.0 * S)]), Color("#c9a227"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx, hy - 108.0 * S), Vector2(hx + 66.0 * S, hy - 40.0 * S),
			Vector2(hx, hy - 40.0 * S)]), Color("#a8841c"))
		rr(Rect2(hx - 17.0 * S, hy - 16.0 * S, 34.0 * S, 56.0 * S), Color("#4a2c14"), 12.0 * S)
		draw_circle(Vector2(hx - 34.0 * S, hy - 22.0 * S), 9.0 * S, Color("#ffe27a"))
		draw_circle(Vector2(hx + 34.0 * S, hy - 22.0 * S), 9.0 * S, Color("#ffe27a"))
		# tiki torches
		for side in [-1.0, 1.0]:
			var tx: float = vx + 22.0 * S if side < 0.0 else vx + 162.0 * S
			draw_line(Vector2(tx, hy + 36.0 * S), Vector2(tx, hy - 26.0 * S), Color("#6d4c2f"), 7.0 * S)
			var fh := (26.0 + 7.0 * sin(time * 9.0 + lane * 2.0 + side)) * S
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx - 10.0 * S, hy - 26.0 * S), Vector2(tx, hy - 26.0 * S - fh),
				Vector2(tx + 10.0 * S, hy - 26.0 * S)]), Color("#ff8a3d"))
			draw_circle(Vector2(tx, hy - 34.0 * S), 6.0 * S, col("accent2"))
	if village_flash > 0.0:
		rr(Rect2(vx, top, W - vx, bot - top), Color(1, 0.3, 0.2, village_flash * 0.32), 10.0 * S)

func game_draw() -> void:
	# volcano backdrop
	var peak := Vector2(640.0 * S, top_y() + 92.0 * S)
	draw_colored_polygon(PackedVector2Array([
		Vector2(330.0 * S, top_y() + 250.0 * S), peak + Vector2(-52, 0) * S,
		peak + Vector2(52, 0) * S, Vector2(950.0 * S, top_y() + 250.0 * S)]), Color(0.3, 0.18, 0.3, 0.55))
	draw_circle(peak, 34.0 * S, Color(1.0, 0.45, 0.12, 0.75 + 0.25 * sin(time * 2.4)))
	draw_circle(peak + Vector2(0, -46) * S, 24.0 * S, Color(0.5, 0.45, 0.55, 0.5))
	draw_circle(peak + Vector2(30, -84) * S, 32.0 * S, Color(0.5, 0.45, 0.55, 0.4))
	draw_circle(peak + Vector2(74, -118) * S, 40.0 * S, Color(0.5, 0.45, 0.55, 0.3))
	# sea + beach + lanes
	rr(Rect2(-8.0 * S, top_y() + 84.0 * S, 238.0 * S, 500.0 * S), Color(0.08, 0.45, 0.65, 0.92), 18.0 * S)
	for i in 12:
		var wy := top_y() + (118.0 + i * 40.0) * S
		var wx := (36.0 + (i % 3) * 62.0) * S + sin(time * 2.2 + i * 1.4) * 10.0 * S
		draw_arc(Vector2(wx, wy), 26.0 * S, 0.15 * PI, 0.85 * PI, 20, Color(1, 1, 1, 0.55), 4.0 * S)
	rr(Rect2(196.0 * S, top_y() + 84.0 * S, village_x() - 196.0 * S, 500.0 * S), Color(0.93, 0.8, 0.55, 0.9), 18.0 * S)
	for lane in 3:
		var y := lane_y(lane)
		rr(Rect2(196.0 * S, y - 40.0 * S, village_x() - 190.0 * S, 80.0 * S),
			Color(0.88, 0.72, 0.45, 0.75) if lane % 2 == 0 else Color(0.84, 0.67, 0.42, 0.7), 18.0 * S)
	# palms
	for i in 6:
		var tx: float = (286.0 + i * 158.0) * S
		var ty := top_y() + (116.0 if i % 2 == 0 else 548.0) * S
		draw_arc(Vector2(tx, ty), 44.0 * S, -1.9, -1.2, 14, Color("#6d4c2f"), 9.0 * S)
		var crown := Vector2(tx + 18.0 * S, ty - 42.0 * S)
		for k in 6:
			var a := -0.4 - k * 0.5
			draw_line(crown, crown + Vector2(cos(a), sin(a)) * 52.0 * S + Vector2(0, 18) * S, Color("#2e9e5b"), 7.0 * S)
		draw_circle(crown + Vector2(-7, 8) * S, 8.0 * S, Color("#6d4c2f"))
		draw_circle(crown + Vector2(8, 10) * S, 8.0 * S, Color("#6d4c2f"))
	# boats
	for b in boats:
		var lane := int(b["lane"])
		var bx := (96.0 + minf(float(b["t"]), 1.4) * 62.0) * S
		var by := lane_y(lane) + 26.0 * S + sin(time * 3.0 + lane * 2.0) * 4.0 * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 66.0 * S, by - 16.0 * S), Vector2(bx + 72.0 * S, by - 16.0 * S),
			Vector2(bx + 44.0 * S, by + 20.0 * S), Vector2(bx - 42.0 * S, by + 20.0 * S)]), Color("#6d4c2f"))
		draw_line(Vector2(bx, by - 16.0 * S), Vector2(bx, by - 86.0 * S), Color("#4a3525"), 6.0 * S)
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, by - 86.0 * S), Vector2(bx + 46.0 * S, by - 30.0 * S),
			Vector2(bx, by - 30.0 * S)]), Color("#e63946"))
		draw_circle(Vector2(bx - 26.0 * S, by - 30.0 * S), 11.0 * S, Color("#a9714b"))
	_draw_village()
	for vent in vents:
		_draw_vent(vent)
	for tw in towers:
		_draw_tower(tw)
	for e in invaders:
		_draw_invader(e)
	# thrown rocks
	for rk in rocks:
		var t := clampf(float(rk["t"]) / float(rk["dur"]), 0.0, 1.0)
		var pos: Vector2 = Vector2(rk["from"]).lerp(Vector2(rk["to"]), t) + Vector2(0, -sin(t * PI) * 80.0 * S)
		draw_circle(Vector2(rk["to"]) + Vector2(0, 26) * S, 20.0 * S * (0.4 + t * 0.6), Color(0, 0, 0, 0.18))
		draw_circle(pos, 17.0 * S, Color("#78909c"))
		draw_circle(pos + Vector2(-6, -6) * S, 7.0 * S, Color("#a7bcc7"))
	# HUD
	hud("SCORE  " + str(score), "STOPPED " + str(kills) + "/" + str(needed))
	chip(Rect2(W - margin() - 288.0 * S, top_y(), 216.0 * S, 54.0 * S), "SHELLS  " + str(shells) + "🐚", 25.0)
	var hb := Rect2(margin(), top_y() + 66.0 * S, 430.0 * S, 28.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 14.0 * S)
	var hc := Color("#2ee66b") if village_hp > 45.0 else (Color("#ffb703") if village_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * village_hp / 100.0, hb.size.y - 6.0 * S)), hc, 11.0 * S)
	text_center("VILLAGE " + str(int(village_hp)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	text_center("Level " + str(level) + "  •  tap vents to erupt, platforms to build",
		Vector2(W * 0.5, top_y() + 80.0 * S), 24.0 * S, Color(1, 1, 1, 0.88), 640.0 * S)
	text_center("Erupt at 55%+ charge — earlier overheats the vent!",
		Vector2(W * 0.5, bottom_y() - 132.0 * S), 26.0 * S, Color(1, 1, 1, 0.85), 760.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#4a2050"))
	# sea + island
	draw_circle(c + Vector2(0, r * 0.92), r * 0.98, Color(0.08, 0.45, 0.65, 0.95))
	draw_circle(c + Vector2(0, r * 0.78), r * 0.82, Color(0.93, 0.8, 0.55, 0.95))
	for o in [Vector2(-0.8, 0.72), Vector2(0.72, 0.85)]:
		draw_arc(c + o * r, r * 0.16, 0.15 * PI, 0.85 * PI, 18, Color(1, 1, 1, 0.7), r * 0.04)
	# volcano cone
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.72, r * 0.62), c + Vector2(-r * 0.2, -r * 0.52),
		c + Vector2(r * 0.2, -r * 0.52), c + Vector2(r * 0.72, r * 0.62)]), Color("#5d4037"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r * 0.52), c + Vector2(r * 0.2, -r * 0.52),
		c + Vector2(r * 0.72, r * 0.62), c + Vector2(0, r * 0.62)]), Color("#4e342e"))
	# lava flows
	for o in [-0.34, 0.0, 0.36]:
		var pts := PackedVector2Array()
		for k in 6:
			var f := float(k) / 5.0
			pts.append(c + Vector2(o * r * (0.4 + f) + sin(k * 2.1 + o * 9.0) * r * 0.04, -r * 0.48 + f * r * 1.02))
		draw_polyline(pts, Color("#ff5722"), r * 0.07)
		draw_polyline(pts, col("accent2"), r * 0.03)
	# eruption plume
	draw_circle(c + Vector2(0, -r * 0.56), r * 0.24, Color("#ff5722"))
	draw_circle(c + Vector2(-r * 0.06, -r * 0.62), r * 0.13, col("accent2"))
	for o in [Vector2(-0.3, -0.88), Vector2(0.08, -1.0), Vector2(0.36, -0.8)]:
		draw_circle(c + o * r, r * 0.1, Color(1.0, 0.55, 0.15))
		draw_circle(c + o * r, r * 0.05, col("accent2"))
	draw_circle(c + Vector2(-r * 0.52, -r * 0.72), r * 0.17, Color(0.55, 0.5, 0.6, 0.65))
	draw_circle(c + Vector2(r * 0.58, -r * 0.6), r * 0.14, Color(0.55, 0.5, 0.6, 0.55))
	# palms + hut
	for side in [-1.0, 1.0]:
		var base := c + Vector2(side * r * 0.78, r * 0.66)
		draw_line(base, base + Vector2(-side * r * 0.08, -r * 0.42), Color("#6d4c2f"), r * 0.06)
		var crown := base + Vector2(-side * r * 0.08, -r * 0.44)
		for k in 5:
			var a := -0.3 - k * 0.55
			draw_line(crown, crown + Vector2(cos(a), sin(a)) * r * 0.34 + Vector2(0, r * 0.1), Color("#2e9e5b"), r * 0.05)
	var hut := c + Vector2(r * 0.52, r * 0.72)
	rr(Rect2(hut + Vector2(-r * 0.16, -r * 0.12), Vector2(r * 0.32, r * 0.26)), Color("#a9714b"), r * 0.04)
	draw_colored_polygon(PackedVector2Array([
		hut + Vector2(-r * 0.22, -r * 0.1), hut + Vector2(0, -r * 0.36),
		hut + Vector2(r * 0.22, -r * 0.1)]), Color("#c9a227"))
	rr(Rect2(hut + Vector2(-r * 0.05, -r * 0.02), Vector2(r * 0.1, r * 0.16)), Color("#4a2c14"), r * 0.04)
