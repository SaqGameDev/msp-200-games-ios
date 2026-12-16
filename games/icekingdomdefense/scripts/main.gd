extends "res://scripts/framework.gd"
# Ice Kingdom Defense — frost spires slow the winding snow path while your
# Freeze Nova shatters frozen invaders before they reach the crystal.

var enemies: Array = [] # {dist,hp,maxhp,speed,kind,frozen,flash,walk}
var pads: Array = [] # {p,lvl,cd,flash}
var shards: Array = [] # {p,target,speed}
var novas: Array = [] # {p,t}
var mana: float = 90.0
var crystal_hp: float = 100.0
var kills: int = 0
var needed: int = 24
var spawn_t: float = 0.0
var mode: int = 0 # 0 build, 1 nova
var shatter_combo: int = 0
var combo_t: float = 0.0
var crystal_flash: float = 0.0

const BUILD_COST := 45
const UPGRADE_COSTS := [0, 40, 60]
const NOVA_COST := 35

func config() -> Dictionary:
	return {
		"title": "Ice Kingdom Defense",
		"tagline": "Freeze the horde. Shatter them. Save the crystal!",
		"howto": "Snow beasts wind down the S-shaped path toward your kingdom crystal. In BUILD mode, tap a glowing pad beside the path to raise a Frost Spire (45 mana); tap it again to upgrade. Spires slow everything nearby and hurl ice shards.\n\nSwitch to FREEZE NOVA mode (or press 2) and tap anywhere to flash-freeze a whole pack for 35 mana. Frozen beasts take double shard damage — and every frozen kill builds a shatter combo bonus!\n\nMana refills over time and from kills. Reach the defeat quota before the crystal's health hits zero.",
		"seed": 7303, "sfx_base": 587.0,
		"music_notes": [392.0, 493.9, 587.3, 783.99, 587.3, 493.9],
		"palette": {"bg_top": Color("#123a63"), "bg_bottom": Color("#bfe6f7"), "accent": Color("#29b6f6"), "accent2": Color("#ff8ac2"), "panel": Color("#14304f")},
		"over_demo": "The crystal still glows over a silent, sparkling snowfield. The kingdom endures!",
	}

func path_points() -> Array:
	var y0 := top_y()
	return [
		Vector2(-60.0 * S, y0 + 150.0 * S), Vector2(548.0 * S, y0 + 150.0 * S),
		Vector2(548.0 * S, y0 + 368.0 * S), Vector2(158.0 * S, y0 + 368.0 * S),
		Vector2(158.0 * S, y0 + 606.0 * S), Vector2(548.0 * S, y0 + 606.0 * S),
		Vector2(548.0 * S, y0 + 826.0 * S), Vector2(360.0 * S, y0 + 826.0 * S),
		Vector2(360.0 * S, y0 + 930.0 * S),
	]

func path_length() -> float:
	var pts := path_points()
	var total := 0.0
	for i in pts.size() - 1:
		total += Vector2(pts[i]).distance_to(Vector2(pts[i + 1]))
	return total

func pos_at(dist: float) -> Vector2:
	var pts := path_points()
	var d := clampf(dist, 0.0, path_length())
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg := a.distance_to(b)
		if d <= seg:
			return a.lerp(b, d / maxf(seg, 0.001))
		d -= seg
	return Vector2(pts[pts.size() - 1])

func crystal_pos() -> Vector2:
	return Vector2(360.0 * S, top_y() + 962.0 * S)

func _make_pads() -> void:
	pads.clear()
	var spots := [
		Vector2(300, 252), Vector2(632, 258), Vector2(84, 486), Vector2(352, 486),
		Vector2(632, 500), Vector2(84, 724), Vector2(352, 716), Vector2(632, 724),
		Vector2(196, 900), Vector2(524, 900),
	]
	for s in spots:
		pads.append({"p": Vector2(s.x * S, top_y() + (s.y - 24.0) * S), "lvl": 0, "cd": 0.0, "flash": 0.0})

func game_start() -> void:
	needed = 18 + level * 6
	kills = 0
	mana = 85.0 + level * 8.0
	crystal_hp = 100.0
	spawn_t = 0.9
	mode = 0
	shatter_combo = 0
	combo_t = 0.0
	crystal_flash = 0.0
	enemies.clear()
	shards.clear()
	novas.clear()
	_make_pads()
	set_hint("Tap a glowing pad to raise a Frost Spire (45 mana)")

func _spawn_enemy() -> void:
	var roll := rng.randf()
	var kind := "wolf"
	var hp := 30.0 + level * 8.0
	var speed := (52.0 + level * 4.0 + rng.randf_range(0.0, 10.0)) * S
	if roll > 0.84:
		kind = "yeti"
		hp = 150.0 + level * 38.0
		speed *= 0.5
	elif roll > 0.58:
		kind = "golem"
		hp = 78.0 + level * 19.0
		speed *= 0.72
	elif roll > 0.38:
		kind = "sprite"
		hp = 19.0 + level * 4.0
		speed *= 1.55
	enemies.append({"dist": 0.0, "hp": hp, "maxhp": hp, "speed": speed, "kind": kind,
		"frozen": 0.0, "flash": 0.0, "walk": rng.randf() * TAU})

func _slow_factor(pos: Vector2) -> float:
	var factor := 1.0
	for pad in pads:
		var lvl := int(pad["lvl"])
		if lvl > 0 and pos.distance_to(Vector2(pad["p"])) < (168.0 + lvl * 26.0) * S:
			factor = minf(factor, 0.62 - float(lvl) * 0.09)
	return factor

func _cast_nova(at: Vector2) -> void:
	if mana < float(NOVA_COST):
		play_sfx("hit", 0.6)
		floater(at, "NEED 35 MANA", Color("#ff8a8a"))
		return
	mana -= float(NOVA_COST)
	novas.append({"p": at, "t": 0.55})
	add_shake(5.0)
	play_sfx("splash", 1.7)
	burst(at, Color("#bfe9ff"), 34, 380.0)
	var frozen_count := 0
	for e in enemies:
		if pos_at(float(e["dist"])).distance_to(at) < 188.0 * S:
			e["frozen"] = maxf(float(e["frozen"]), 2.4)
			e["hp"] = float(e["hp"]) - 8.0
			frozen_count += 1
	if frozen_count >= 3:
		floater(at + Vector2(0, -70) * S, "FROZE " + str(frozen_count) + "!", col("accent"))
		add_score(frozen_count * 10)

func _tap_pad(p: Vector2) -> bool:
	for pad in pads:
		if p.distance_to(Vector2(pad["p"])) < 54.0 * S:
			var lvl := int(pad["lvl"])
			if lvl >= 3:
				floater(Vector2(pad["p"]) + Vector2(0, -74) * S, "MAX LEVEL", col("accent2"))
				play_sfx("click", 0.8)
				return true
			var cost := BUILD_COST if lvl == 0 else int(UPGRADE_COSTS[lvl])
			if mana < float(cost):
				play_sfx("hit", 0.6)
				floater(Vector2(pad["p"]) + Vector2(0, -74) * S, "NEED " + str(cost) + " MANA", Color("#ff8a8a"))
				return true
			mana -= float(cost)
			pad["lvl"] = lvl + 1
			pad["cd"] = 0.3
			pad["flash"] = 0.4
			play_sfx("match" if lvl == 0 else "coin", 1.25)
			burst(Vector2(pad["p"]) + Vector2(0, -50) * S, Color("#bfe9ff"), 20, 260.0)
			floater(Vector2(pad["p"]) + Vector2(0, -92) * S,
				"FROST SPIRE!" if lvl == 0 else "LEVEL " + str(lvl + 1) + "!", col("accent"))
			return true
	return false

func game_update(delta: float) -> void:
	crystal_flash = maxf(0.0, crystal_flash - delta * 2.0)
	mana = minf(220.0, mana + delta * 4.6)
	combo_t -= delta
	if combo_t <= 0.0:
		shatter_combo = 0
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + enemies.size() < needed:
		spawn_t = maxf(0.65, 2.0 - level * 0.17) * rng.randf_range(0.7, 1.25)
		_spawn_enemy()
		if level >= 3 and rng.randf() < 0.3:
			_spawn_enemy()
	var dead_novas: Array = []
	for n in novas:
		n["t"] = float(n["t"]) - delta
		if float(n["t"]) <= 0.0:
			dead_novas.append(n)
	for n in dead_novas:
		novas.erase(n)
	# spires shoot shards at the furthest-along enemy in range
	for pad in pads:
		pad["flash"] = maxf(0.0, float(pad["flash"]) - delta)
		var lvl := int(pad["lvl"])
		if lvl <= 0:
			continue
		pad["cd"] = float(pad["cd"]) - delta
		if float(pad["cd"]) > 0.0:
			continue
		var reach := (205.0 + lvl * 30.0) * S
		var target: Dictionary = {}
		var best_dist := -1.0
		for e in enemies:
			if Vector2(pad["p"]).distance_to(pos_at(float(e["dist"]))) < reach and float(e["dist"]) > best_dist:
				best_dist = float(e["dist"])
				target = e
		if not target.is_empty():
			pad["cd"] = maxf(0.6, 1.15 - float(lvl) * 0.16)
			pad["flash"] = 0.22
			shards.append({"p": Vector2(pad["p"]) + Vector2(0, -86) * S, "target": target,
				"speed": 560.0 * S, "dmg": 16.0 + float(lvl) * 11.0 + level * 2.0})
			play_sfx("shoot", rng.randf_range(1.6, 1.9))
		else:
			pad["cd"] = 0.15
	# shards home in
	var dead_shards: Array = []
	for sh in shards:
		var target: Dictionary = sh["target"]
		if not enemies.has(target):
			dead_shards.append(sh)
			continue
		var tp := pos_at(float(target["dist"])) + Vector2(0, -30) * S
		var p: Vector2 = sh["p"]
		var to := tp - p
		if to.length() < 30.0 * S:
			dead_shards.append(sh)
			var dmg := float(sh["dmg"])
			if float(target["frozen"]) > 0.0:
				dmg *= 2.0
				floater(tp + Vector2(0, -34) * S, "SHATTER x2!", Color("#bfe9ff"))
			target["hp"] = float(target["hp"]) - dmg
			target["flash"] = 0.14
			play_sfx("hit", 1.6)
			burst(tp, Color("#bfe9ff"), 9, 200.0)
		else:
			sh["p"] = p + to.normalized() * float(sh["speed"]) * delta
	for sh in dead_shards:
		shards.erase(sh)
	# enemies walk the path
	var total := path_length()
	var dead: Array = []
	for e in enemies:
		e["flash"] = maxf(0.0, float(e["flash"]) - delta)
		var pos := pos_at(float(e["dist"]))
		if float(e["frozen"]) > 0.0:
			e["frozen"] = float(e["frozen"]) - delta
		else:
			var step := float(e["speed"]) * _slow_factor(pos) * delta
			e["dist"] = float(e["dist"]) + step
			e["walk"] = float(e["walk"]) + delta * 8.0
		if float(e["hp"]) <= 0.0:
			dead.append(e)
			kills += 1
			var reward := 10.0
			var pts := 65
			if str(e["kind"]) == "yeti":
				reward = 26.0
				pts = 170
			elif str(e["kind"]) == "golem":
				reward = 16.0
				pts = 105
			elif str(e["kind"]) == "sprite":
				reward = 8.0
				pts = 55
			if float(e["frozen"]) > 0.0:
				shatter_combo += 1
				combo_t = 3.2
				pts += shatter_combo * 22
				reward += 4.0
				floater(pos + Vector2(0, -104) * S, "SHATTER COMBO x" + str(shatter_combo), col("accent2"))
				play_sfx("match", 1.2 + shatter_combo * 0.06)
			mana = minf(220.0, mana + reward)
			add_score(pts)
			play_sfx("coin", rng.randf_range(1.15, 1.4))
			burst(pos + Vector2(0, -30) * S, Color("#e1f5fe"), 18, 280.0)
			floater(pos + Vector2(0, -76) * S, "+" + str(pts), col("accent"))
		elif float(e["dist"]) >= total - 6.0 * S:
			dead.append(e)
			var dmg := 8.0
			if str(e["kind"]) == "yeti":
				dmg = 20.0
			elif str(e["kind"]) == "golem":
				dmg = 12.0
			crystal_hp -= dmg
			crystal_flash = 1.0
			shatter_combo = 0
			add_shake(11.0)
			play_sfx("explode", 0.85)
			burst(crystal_pos() + Vector2(0, -40) * S, Color("#ff8ac2"), 24, 340.0)
			floater(crystal_pos() + Vector2(0, -130) * S, "CRYSTAL -" + str(int(dmg)), Color("#ff8a8a"))
	for e in dead:
		enemies.erase(e)
	if crystal_hp <= 0.0:
		crystal_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The crystal shattered after " + str(kills) + " beasts were stopped. Winter will return — so can you!")
		return
	if kills >= needed:
		add_score(int(crystal_hp) * 5 + int(mana))
		finish_game(true, "The path is silent and the crystal glows at " + str(int(crystal_hp)) + "%. The Ice Kingdom endures!")

func game_press(p: Vector2) -> void:
	if p.y < top_y() + 78.0 * S or p.y > bottom_y() - 190.0 * S:
		return
	if mode == 1:
		_cast_nova(p)
	elif not _tap_pad(p):
		floater(p, "TAP A GLOWING PAD", Color(1, 1, 1, 0.8))

func game_button(id: String) -> bool:
	if id == "mode_build" or id == "mode_nova":
		if state == State.PLAY:
			mode = 0 if id == "mode_build" else 1
			play_sfx("click", 1.15 if mode == 0 else 1.5)
			set_hint("Tap a pad to build / upgrade a spire" if mode == 0 else "Tap anywhere to flash-freeze a pack (35 mana)")
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_1:
		mode = 0
	elif k == KEY_2:
		mode = 1
	elif k == KEY_SPACE:
		# nova on the densest cluster (furthest enemy)
		var best_e: Dictionary = {}
		var best_dist := -1.0
		for e in enemies:
			if float(e["dist"]) > best_dist:
				best_dist = float(e["dist"])
				best_e = e
		if not best_e.is_empty():
			_cast_nova(pos_at(float(best_e["dist"])))

func setup_demo() -> void:
	score = 1380
	kills = 12
	mana = 132.0
	crystal_hp = 88.0
	mode = 1
	shatter_combo = 3
	combo_t = 2.6
	_make_pads()
	var built := {0: 2, 2: 1, 3: 3, 5: 2, 6: 1, 8: 2}
	for idx in built.keys():
		pads[int(idx)]["lvl"] = int(built[idx])
		pads[int(idx)]["cd"] = 0.6
	var total := path_length()
	var spec := [
		[0.10, "wolf", 0.8, 0.0], [0.20, "sprite", 1.0, 0.0], [0.33, "golem", 0.66, 1.6],
		[0.42, "wolf", 0.5, 1.9], [0.55, "yeti", 0.82, 0.0], [0.68, "wolf", 0.9, 0.0],
		[0.80, "golem", 0.74, 1.2], [0.90, "sprite", 0.6, 0.0],
	]
	enemies.clear()
	for s in spec:
		var hp := 80.0 * float(s[2])
		enemies.append({"dist": total * float(s[0]), "hp": hp, "maxhp": 80.0,
			"speed": 54.0 * S, "kind": str(s[1]), "frozen": float(s[3]),
			"flash": 0.0, "walk": float(s[0]) * 40.0})
	novas = [{"p": pos_at(total * 0.38), "t": 0.4}]
	shards.clear()
	if enemies.size() > 4:
		shards.append({"p": Vector2(pads[3]["p"]) + Vector2(30, -120) * S, "target": enemies[4],
			"speed": 560.0 * S, "dmg": 30.0})
		shards.append({"p": Vector2(pads[5]["p"]) + Vector2(-20, -110) * S, "target": enemies[5],
			"speed": 560.0 * S, "dmg": 30.0})

func _draw_enemy(e: Dictionary) -> void:
	var p := pos_at(float(e["dist"]))
	var kind := str(e["kind"])
	var sc := 1.0
	if kind == "yeti":
		sc = 1.5
	elif kind == "sprite":
		sc = 0.8
	elif kind == "golem":
		sc = 1.22
	var frozen := float(e["frozen"]) > 0.0
	var bob := 0.0 if frozen else sin(float(e["walk"]) * 2.0) * 3.0 * S
	var base := p + Vector2(0, bob)
	draw_circle(p + Vector2(0, 10) * S, 24.0 * S * sc, Color(0.2, 0.4, 0.6, 0.25))
	for side in [-1.0, 1.0]:
		var swing: float = 0.0 if frozen else sin(float(e["walk"]) * 2.0 + (0.0 if side < 0.0 else PI)) * 12.0 * S
		draw_line(base + Vector2(side * 8.0, -18.0) * S * sc, base + Vector2(swing, 9.0) * S * sc,
			Color("#546e7a"), 9.0 * S * sc)
	var body := Color("#78909c")
	if kind == "yeti":
		body = Color("#eceff1")
	elif kind == "golem":
		body = Color("#90caf9")
	elif kind == "sprite":
		body = Color("#80deea")
	if float(e["flash"]) > 0.0:
		body = Color.WHITE
	rr(Rect2(base + Vector2(-20, -60) * S * sc, Vector2(40, 48) * S * sc), body, 15.0 * S * sc, Color(0.15, 0.3, 0.45, 0.5), 2)
	# arms / claws
	for side in [-1.0, 1.0]:
		var hand := base + Vector2(side * 30.0, -24.0) * S * sc
		draw_line(base + Vector2(side * 18.0, -48.0) * S * sc, hand, body.darkened(0.2), 10.0 * S * sc)
		for claw in 3:
			draw_line(hand, hand + Vector2(side * (8.0 + claw * 3.0), 8.0) * S * sc, Color.WHITE, 3.5 * S * sc)
	# head
	draw_circle(base + Vector2(0, -74) * S * sc, 16.0 * S * sc, body.lightened(0.12))
	if kind == "wolf":
		for side in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(side * 12, -84) * S * sc, base + Vector2(side * 18, -104) * S * sc,
				base + Vector2(side * 3, -88) * S * sc]), body.darkened(0.15))
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-6, -66) * S, base + Vector2(16, -60) * S, base + Vector2(-4, -54) * S]), body.darkened(0.25))
	elif kind == "yeti":
		for side in [-1.0, 1.0]:
			draw_arc(base + Vector2(side * 15, -82) * S * sc, 11.0 * S * sc, -0.6, 2.4, 14, Color("#b0bec5"), 6.0 * S * sc)
	elif kind == "sprite":
		for side in [-1.0, 1.0]:
			var flap := sin(time * 14.0 + float(e["walk"])) * 8.0 * S
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(side * 14, -52) * S, base + Vector2(side * 44, -78) * S + Vector2(0, flap),
				base + Vector2(side * 16, -34) * S]), Color(0.75, 0.95, 1.0, 0.75))
	draw_circle(base + Vector2(6, -76) * S * sc, 3.6 * S * sc, Color("#123a63"))
	draw_circle(base + Vector2(-6, -76) * S * sc, 3.6 * S * sc, Color("#123a63"))
	if frozen:
		# ice block shell
		rr(Rect2(base + Vector2(-30, -102) * S * sc, Vector2(60, 118) * S * sc),
			Color(0.65, 0.9, 1.0, 0.42), 14.0 * S * sc, Color(0.85, 0.97, 1.0, 0.9), 3)
		draw_line(base + Vector2(-22, -92) * S * sc, base + Vector2(4, -40) * S * sc, Color(1, 1, 1, 0.7), 3.0 * S)
		draw_line(base + Vector2(20, -96) * S * sc, base + Vector2(-2, -30) * S * sc, Color(1, 1, 1, 0.55), 3.0 * S)
	var frac := clampf(float(e["hp"]) / maxf(1.0, float(e["maxhp"])), 0.0, 1.0)
	var bw := 54.0 * S * sc
	rr(Rect2(p + Vector2(-bw / 2.0, -122.0 * S * sc), Vector2(bw, 9.0 * S)), Color(0, 0, 0, 0.4), 4.0 * S)
	rr(Rect2(p + Vector2(-bw / 2.0 + 1.5 * S, -122.0 * S * sc + 1.5 * S), Vector2((bw - 3.0 * S) * frac, 6.0 * S)),
		Color("#2ee66b") if frac > 0.4 else Color("#ff4757"), 3.0 * S)

func _draw_pad(pad: Dictionary) -> void:
	var p: Vector2 = pad["p"]
	var lvl := int(pad["lvl"])
	draw_circle(p + Vector2(0, 8) * S, 42.0 * S, Color(0.2, 0.4, 0.6, 0.22))
	var pts := PackedVector2Array()
	for i in 6:
		var a := i * TAU / 6.0 + 0.52
		pts.append(p + Vector2(cos(a), sin(a)) * 44.0 * S)
	draw_colored_polygon(pts, Color(0.75, 0.9, 0.98, 0.85))
	var pulse := 0.55 + 0.4 * sin(time * 3.4 + p.x * 0.01 + p.y * 0.01)
	draw_arc(p, 40.0 * S, 0, TAU, 40, Color(col("accent"), pulse if lvl == 0 else 0.75), 4.0 * S)
	if lvl == 0:
		text_center("+", p + Vector2(0, -4) * S, 44.0 * S, Color(col("accent"), pulse))
		text_center("45", p + Vector2(0, 30) * S, 21.0 * S, Color("#123a63", 0.8), 90.0 * S)
		return
	# slow aura
	draw_circle(p, (168.0 + lvl * 26.0) * S, Color(col("accent"), 0.07))
	draw_arc(p, (168.0 + lvl * 26.0) * S, 0, TAU, 56, Color(col("accent"), 0.22), 3.0 * S)
	# ice spire crystal cluster
	var h := (74.0 + lvl * 22.0) * S
	var w := (30.0 + lvl * 5.0) * S
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-w, 6.0 * S), p + Vector2(0, -h), p + Vector2(w, 6.0 * S)]), Color("#7fd4f7"))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -h), p + Vector2(w, 6.0 * S), p + Vector2(0, 6.0 * S)]), Color("#29b6f6"))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-w * 1.25, 8.0 * S), p + Vector2(-w * 0.85, -h * 0.52), p + Vector2(-w * 0.4, 8.0 * S)]), Color("#aee6ff"))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(w * 0.4, 8.0 * S), p + Vector2(w * 0.88, -h * 0.44), p + Vector2(w * 1.25, 8.0 * S)]), Color("#aee6ff"))
	var glow := 0.3 + float(pad["flash"]) * 2.2
	draw_circle(p + Vector2(0, -h + 12.0 * S), 20.0 * S, Color(0.7, 0.95, 1.0, clampf(glow, 0.0, 0.8)))
	draw_circle(p + Vector2(0, -h + 12.0 * S), 9.0 * S, Color.WHITE)
	for i in lvl:
		draw_circle(p + Vector2((i - (lvl - 1) / 2.0) * 18.0, 30.0) * S, 6.0 * S, col("accent2"))
	if lvl < 3:
		text_center(str(int(UPGRADE_COSTS[lvl])), p + Vector2(0, 54) * S, 20.0 * S, Color("#123a63", 0.75), 90.0 * S)

func _draw_crystal() -> void:
	var c := crystal_pos()
	# snow mound + ice palace base
	draw_circle(c + Vector2(0, 26) * S, 92.0 * S, Color(1, 1, 1, 0.85))
	rr(Rect2(c + Vector2(-78, -6) * S, Vector2(156, 44) * S), Color("#aee6ff"), 14.0 * S, Color("#29b6f6"), 3)
	for side in [-1.0, 1.0]:
		var tx: float = c.x + side * 96.0 * S
		rr(Rect2(tx - 20.0 * S, c.y - 66.0 * S, 40.0 * S, 104.0 * S), Color("#cdeffb"), 8.0 * S, Color("#29b6f6"), 2)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx - 26.0 * S, c.y - 62.0 * S), Vector2(tx, c.y - 116.0 * S),
			Vector2(tx + 26.0 * S, c.y - 62.0 * S)]), Color("#29b6f6"))
		rr(Rect2(tx - 8.0 * S, c.y - 40.0 * S, 16.0 * S, 24.0 * S), Color("#ffe27a"), 6.0 * S)
	# great crystal
	var pulse := 0.8 + 0.2 * sin(time * 2.6)
	draw_circle(c + Vector2(0, -66) * S, 76.0 * S * pulse, Color(col("accent2"), 0.18))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-36, -8) * S, c + Vector2(0, -152) * S, c + Vector2(36, -8) * S]), Color("#ff8ac2"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -152) * S, c + Vector2(36, -8) * S, c + Vector2(0, -8) * S]), Color("#e7549b"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-58, -4) * S, c + Vector2(-40, -84) * S, c + Vector2(-22, -4) * S]), Color("#ffb3d9"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(22, -4) * S, c + Vector2(42, -72) * S, c + Vector2(58, -4) * S]), Color("#ffb3d9"))
	draw_circle(c + Vector2(-8, -96) * S, 10.0 * S, Color(1, 1, 1, 0.85))
	if crystal_flash > 0.0:
		draw_circle(c + Vector2(0, -66) * S, 80.0 * S, Color(1, 0.3, 0.3, crystal_flash * 0.35))

func game_draw() -> void:
	# aurora ribbons
	for i in 3:
		var pts := PackedVector2Array()
		for k in 25:
			var x := k * W / 24.0
			var y := top_y() + (96.0 + i * 26.0) * S + sin(k * 0.55 + time * 0.9 + i * 1.7) * 16.0 * S
			pts.append(Vector2(x, y))
		var ac := Color(0.4, 1.0, 0.75, 0.16) if i != 1 else Color(0.75, 0.5, 1.0, 0.14)
		draw_polyline(pts, ac, 20.0 * S)
	# snow drifts + pines
	var r := RandomNumberGenerator.new()
	r.seed = 7303
	for i in 16:
		var p := Vector2(r.randf() * W, top_y() + 120.0 * S + r.randf() * 860.0 * S)
		draw_circle(p, r.randf_range(34.0, 74.0) * S, Color(1, 1, 1, 0.28))
	for i in 9:
		var tx: float = (46.0 + i * 82.0 + (i % 3) * 14.0) * S
		var ty := top_y() + (252.0 + (i % 4) * 208.0) * S
		draw_line(Vector2(tx, ty), Vector2(tx, ty - 26.0 * S), Color("#4a3525"), 8.0 * S)
		for tier in 3:
			var tw := (34.0 - tier * 8.0) * S
			var tyy := ty - 22.0 * S - tier * 26.0 * S
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx - tw, tyy), Vector2(tx, tyy - 44.0 * S), Vector2(tx + tw, tyy)]), Color("#1e6b52"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx - tw * 0.5, tyy - 22.0 * S), Vector2(tx, tyy - 44.0 * S),
				Vector2(tx + tw * 0.5, tyy - 22.0 * S)]), Color(1, 1, 1, 0.75))
	# winding icy path
	var pts := path_points()
	for i in pts.size() - 1:
		draw_line(Vector2(pts[i]), Vector2(pts[i + 1]), Color(0.55, 0.78, 0.92, 0.95), 74.0 * S)
	for i in pts.size() - 1:
		draw_line(Vector2(pts[i]), Vector2(pts[i + 1]), Color(0.88, 0.96, 1.0, 0.95), 58.0 * S)
	for p in pts:
		draw_circle(Vector2(p), 29.0 * S, Color(0.88, 0.96, 1.0, 0.95))
	var total := path_length()
	var d := 40.0 * S
	while d < total:
		draw_circle(pos_at(d), 5.0 * S, Color(0.45, 0.7, 0.9, 0.5))
		d += 64.0 * S
	# cave entrance
	var cave := Vector2(52.0 * S, top_y() + 150.0 * S)
	draw_circle(cave, 52.0 * S, Color("#5d7d99"))
	draw_circle(cave + Vector2(8, 6) * S, 38.0 * S, Color("#10263c"))
	draw_arc(cave, 52.0 * S, PI, TAU, 28, Color.WHITE, 10.0 * S)
	_draw_crystal()
	for pad in pads:
		_draw_pad(pad)
	for e in enemies:
		_draw_enemy(e)
	# shards
	for sh in shards:
		var p: Vector2 = sh["p"]
		draw_circle(p, 13.0 * S, Color(0.7, 0.95, 1.0, 0.4))
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -18) * S, p + Vector2(9, 8) * S, p + Vector2(-9, 8) * S]), Color("#e1f5fe"))
	# nova rings
	for n in novas:
		var f := 1.0 - float(n["t"]) / 0.55
		draw_arc(Vector2(n["p"]), 188.0 * S * f, 0, TAU, 56, Color(0.75, 0.95, 1.0, 0.9 * (1.0 - f)), 10.0 * S)
		draw_arc(Vector2(n["p"]), 130.0 * S * f, 0, TAU, 48, Color(1, 1, 1, 0.8 * (1.0 - f)), 6.0 * S)
		draw_circle(Vector2(n["p"]), 60.0 * S * f, Color(0.8, 0.95, 1.0, 0.25 * (1.0 - f)))
	# HUD
	hud("SCORE  " + str(score), "STOPPED " + str(kills) + "/" + str(needed))
	chip(Rect2(W - margin() - 232.0 * S, top_y(), 160.0 * S, 54.0 * S), "MANA " + str(int(mana)), 25.0)
	var hb := Rect2(margin(), top_y() + 66.0 * S, 330.0 * S, 28.0 * S)
	rr(hb, Color(0, 0, 0, 0.4), 14.0 * S)
	var hc := Color("#2ee66b") if crystal_hp > 45.0 else (Color("#ffb703") if crystal_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * crystal_hp / 100.0, hb.size.y - 6.0 * S)), hc, 11.0 * S)
	text_center("CRYSTAL " + str(int(crystal_hp)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	if shatter_combo >= 2:
		chip(Rect2(W - margin() - 232.0 * S, top_y() + 66.0 * S, 160.0 * S, 46.0 * S),
			"SHATTER x" + str(shatter_combo), 22.0)
	text_center("Level " + str(level), Vector2(W * 0.5, top_y() + 80.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), 200.0 * S)
	# mode buttons
	var bw := (W - 2.0 * margin() - 18.0 * S) / 2.0
	var by := bottom_y() - 176.0 * S
	add_button("mode_build", Rect2(margin(), by, bw, 72.0 * S), "❄ BUILD SPIRE",
		col("accent") if mode == 0 else Color(0.08, 0.2, 0.36, 0.85), Color.WHITE, 29.0)
	add_button("mode_nova", Rect2(margin() + bw + 18.0 * S, by, bw, 72.0 * S), "✦ FREEZE NOVA 35",
		Color("#7b5cff") if mode == 1 else Color(0.08, 0.2, 0.36, 0.85), Color.WHITE, 29.0)
	if mode == 0:
		rr(Rect2(margin(), by - 8.0 * S, bw, 6.0 * S), col("accent2"), 3.0 * S)
	else:
		rr(Rect2(margin() + bw + 18.0 * S, by - 8.0 * S, bw, 6.0 * S), col("accent2"), 3.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#16406e"))
	# aurora
	for i in 2:
		var pts := PackedVector2Array()
		for k in 17:
			var x := c.x - r + k * r * 2.0 / 16.0
			var y := c.y - r * (0.78 - i * 0.2) + sin(k * 0.7 + i * 1.9) * r * 0.09
			pts.append(Vector2(x, y))
		draw_polyline(pts, Color(0.4, 1.0, 0.75, 0.35) if i == 0 else Color(0.75, 0.5, 1.0, 0.3), r * 0.13)
	# snow ground + winding path
	draw_circle(c + Vector2(0, r * 0.95), r * 0.95, Color(0.92, 0.97, 1.0, 0.95))
	var path := PackedVector2Array([
		c + Vector2(-r * 0.85, -r * 0.28), c + Vector2(r * 0.4, -r * 0.28),
		c + Vector2(r * 0.4, r * 0.12), c + Vector2(-r * 0.45, r * 0.12),
		c + Vector2(-r * 0.45, r * 0.52), c + Vector2(r * 0.05, r * 0.72)])
	draw_polyline(path, Color(0.55, 0.78, 0.92), r * 0.17)
	draw_polyline(path, Color(0.88, 0.96, 1.0), r * 0.12)
	# frost spire left
	var sp := c + Vector2(-r * 0.62, r * 0.42)
	draw_colored_polygon(PackedVector2Array([
		sp + Vector2(-r * 0.2, r * 0.3), sp + Vector2(0, -r * 0.62), sp + Vector2(r * 0.2, r * 0.3)]), Color("#7fd4f7"))
	draw_colored_polygon(PackedVector2Array([
		sp + Vector2(0, -r * 0.62), sp + Vector2(r * 0.2, r * 0.3), sp + Vector2(0, r * 0.3)]), Color("#29b6f6"))
	draw_circle(sp + Vector2(0, -r * 0.5), r * 0.08, Color.WHITE)
	# great crystal right
	var cp := c + Vector2(r * 0.55, r * 0.78)
	draw_circle(cp + Vector2(0, -r * 0.42), r * 0.42, Color(col("accent2"), 0.22))
	draw_colored_polygon(PackedVector2Array([
		cp + Vector2(-r * 0.24, 0), cp + Vector2(0, -r * 0.95), cp + Vector2(r * 0.24, 0)]), Color("#ff8ac2"))
	draw_colored_polygon(PackedVector2Array([
		cp + Vector2(0, -r * 0.95), cp + Vector2(r * 0.24, 0), cp + Vector2(0, 0)]), Color("#e7549b"))
	draw_circle(cp + Vector2(-r * 0.05, -r * 0.6), r * 0.07, Color(1, 1, 1, 0.9))
	# frozen wolf on the path
	var wp := c + Vector2(r * 0.28, -r * 0.02)
	rr(Rect2(wp + Vector2(-r * 0.17, -r * 0.34), Vector2(r * 0.34, r * 0.4)), Color("#78909c"), r * 0.09)
	draw_circle(wp + Vector2(0, -r * 0.44), r * 0.14, Color("#90a4ae"))
	rr(Rect2(wp + Vector2(-r * 0.25, -r * 0.62), Vector2(r * 0.5, r * 0.72)),
		Color(0.65, 0.9, 1.0, 0.45), r * 0.08, Color(0.85, 0.97, 1.0, 0.95), 3)
	# snowflakes
	for o in [Vector2(-0.9, -0.75), Vector2(0.85, -0.6), Vector2(-0.25, -0.95)]:
		var fp: Vector2 = c + o * r
		for i in 3:
			var a := i * PI / 3.0
			draw_line(fp - Vector2(cos(a), sin(a)) * r * 0.09, fp + Vector2(cos(a), sin(a)) * r * 0.09, Color.WHITE, r * 0.035)
