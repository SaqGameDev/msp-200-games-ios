extends "res://scripts/framework.gd"
# Robot Factory Defense — build EMP turrets on pads beside three conveyor belts
# and chain-lightning the rogue robots before they reach the reactor core.

var robots: Array = [] # {p,belt,hp,maxhp,speed,kind,walk,flash,stun}
var pads: Array = [] # {p,lvl,cd,flash}
var arcs: Array = [] # {pts,t}
var energy: int = 90
var core_hp: float = 100.0
var kills: int = 0
var needed: int = 26
var spawn_t: float = 0.0
var energy_t: float = 0.0
var overcharge_cd: float = 0.0
var core_flash: float = 0.0
var belt_scroll: float = 0.0

const BUILD_COST := 40
const UPGRADE_COSTS := [0, 35, 55]
const OVERCHARGE_COST := 30

func config() -> Dictionary:
	return {
		"title": "Robot Factory Defense",
		"tagline": "EMP turrets and chain lightning vs rogue robots!",
		"howto": "Rogue robots ride three conveyor belts toward the reactor core on the right. Tap a glowing build pad to construct an EMP turret for 40 energy, and tap a turret again to upgrade it (up to level 3).\n\nTurrets zap the nearest robot and the lightning chains to nearby robots — clustered bots fry together! Fast scouts, armored bruisers and splitters that burst into two minis all want your core.\n\nKills and the factory grid supply energy. Spend 30 on OVERCHARGE to make every turret fire at once. Reach the scrap quota before core health hits zero!",
		"seed": 7202, "sfx_base": 520.0,
		"music_notes": [220.0, 220.0, 329.6, 261.6, 392.0, 329.6],
		"palette": {"bg_top": Color("#101826"), "bg_bottom": Color("#1d2f45"), "accent": Color("#00c2ff"), "accent2": Color("#ffd60a"), "panel": Color("#14202f")},
		"over_demo": "The belts ran clean and the core hummed on, safe behind a wall of lightning.",
	}

func belt_y(belt: int) -> float:
	return top_y() + (128.0 + float(belt) * 132.0) * S

func core_x() -> float:
	return W - 150.0 * S

func _make_pads() -> void:
	pads.clear()
	var rows := [66.0, 194.0, 326.0, 458.0]
	for row in 4:
		for col_i in 5:
			var x := 196.0 + col_i * 196.0 + (44.0 if row % 2 == 1 else 0.0)
			pads.append({"p": Vector2(x * S, top_y() + rows[row] * S), "lvl": 0, "cd": 0.0, "flash": 0.0})

func game_start() -> void:
	needed = 20 + level * 6
	kills = 0
	energy = 80 + level * 10
	core_hp = 100.0
	spawn_t = 0.9
	energy_t = 0.0
	overcharge_cd = 0.0
	core_flash = 0.0
	robots.clear()
	arcs.clear()
	_make_pads()
	set_hint("Tap a glowing pad to build an EMP turret (40 energy)")

func _spawn_robot(kind_override: String = "", at: Vector2 = Vector2.ZERO, belt_override: int = -1) -> void:
	var roll := rng.randf()
	var kind := kind_override
	if kind == "":
		kind = "walker"
		if roll > 0.85:
			kind = "splitter"
		elif roll > 0.62:
			kind = "armored"
		elif roll > 0.4:
			kind = "scout"
	var hp := 34.0 + level * 9.0
	var speed := (40.0 + level * 3.5 + rng.randf_range(0.0, 8.0)) * S
	if kind == "scout":
		hp = 20.0 + level * 5.0
		speed *= 1.8
	elif kind == "armored":
		hp = 105.0 + level * 26.0
		speed *= 0.62
	elif kind == "splitter":
		hp = 52.0 + level * 12.0
		speed *= 0.9
	elif kind == "mini":
		hp = 13.0 + level * 3.0
		speed *= 1.45
	var belt := belt_override if belt_override >= 0 else rng.randi_range(0, 2)
	var pos := at
	if pos == Vector2.ZERO:
		pos = Vector2(-46.0 * S, belt_y(belt))
	robots.append({"p": pos, "belt": belt, "hp": hp, "maxhp": hp, "speed": speed,
		"kind": kind, "walk": rng.randf() * TAU, "flash": 0.0, "stun": 0.0})

func _turret_range(lvl: int) -> float:
	return (196.0 + float(lvl - 1) * 34.0) * S

func _turret_damage(lvl: int) -> float:
	return 17.0 + float(lvl - 1) * 13.0 + level * 1.6

func _zap(pad: Dictionary, boosted: bool) -> bool:
	var lvl := int(pad["lvl"])
	if lvl <= 0:
		return false
	var origin: Vector2 = pad["p"] + Vector2(0, -30) * S
	var reach := _turret_range(lvl) * (1.35 if boosted else 1.0)
	var target: Dictionary = {}
	var best_dist := reach
	for r in robots:
		var d := origin.distance_to(Vector2(r["p"]) + Vector2(0, -26) * S)
		if d < best_dist:
			best_dist = d
			target = r
	if target.is_empty():
		return false
	var dmg := _turret_damage(lvl) * (1.6 if boosted else 1.0)
	var chain_max := 1 + lvl + (2 if boosted else 0)
	var hit_list: Array = [target]
	var pts := PackedVector2Array()
	pts.append(origin)
	var cur: Dictionary = target
	var cur_pos: Vector2 = Vector2(cur["p"]) + Vector2(0, -26) * S
	pts.append(cur_pos)
	cur["hp"] = float(cur["hp"]) - dmg
	cur["flash"] = 0.16
	cur["stun"] = maxf(float(cur["stun"]), 0.32)
	for step in chain_max:
		var nxt: Dictionary = {}
		var nd := 150.0 * S
		for r in robots:
			if hit_list.has(r):
				continue
			var d := cur_pos.distance_to(Vector2(r["p"]) + Vector2(0, -26) * S)
			if d < nd:
				nd = d
				nxt = r
		if nxt.is_empty():
			break
		hit_list.append(nxt)
		cur_pos = Vector2(nxt["p"]) + Vector2(0, -26) * S
		pts.append(cur_pos)
		nxt["hp"] = float(nxt["hp"]) - dmg * pow(0.72, float(step + 1))
		nxt["flash"] = 0.16
		nxt["stun"] = maxf(float(nxt["stun"]), 0.32)
	arcs.append({"pts": pts, "t": 0.22})
	pad["flash"] = 0.2
	play_sfx("shoot", rng.randf_range(1.5, 1.9))
	burst(Vector2(target["p"]) + Vector2(0, -26) * S, col("accent"), 8, 200.0)
	return true

func _overcharge() -> void:
	if overcharge_cd > 0.0:
		floater(Vector2(W * 0.5, bottom_y() - 210.0 * S), "OVERCHARGE RECHARGING…", Color(1, 1, 1, 0.85))
		return
	if energy < OVERCHARGE_COST:
		play_sfx("hit", 0.6)
		floater(Vector2(W * 0.5, bottom_y() - 210.0 * S), "NEED 30 ENERGY", Color("#ff8a8a"))
		return
	var any_turret := false
	for pad in pads:
		if int(pad["lvl"]) > 0:
			any_turret = true
	if not any_turret:
		floater(Vector2(W * 0.5, bottom_y() - 210.0 * S), "BUILD A TURRET FIRST!", Color("#ff8a8a"))
		return
	energy -= OVERCHARGE_COST
	overcharge_cd = 12.0
	add_shake(6.0)
	play_sfx("explode", 1.6)
	for pad in pads:
		if int(pad["lvl"]) > 0:
			_zap(pad, true)
			pad["cd"] = 0.0
	floater(Vector2(W * 0.5, top_y() + 110.0 * S), "⚡ OVERCHARGE ⚡", col("accent2"))

func game_update(delta: float) -> void:
	core_flash = maxf(0.0, core_flash - delta * 2.0)
	overcharge_cd = maxf(0.0, overcharge_cd - delta)
	belt_scroll += delta * 46.0 * S
	energy_t += delta
	if energy_t >= 2.0:
		energy_t = 0.0
		energy += 4
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + robots.size() < needed:
		spawn_t = maxf(0.6, 1.95 - level * 0.16) * rng.randf_range(0.7, 1.25)
		_spawn_robot()
		if level >= 3 and rng.randf() < 0.32:
			_spawn_robot()
	# lightning arcs fade
	var dead_arcs: Array = []
	for a in arcs:
		a["t"] = float(a["t"]) - delta
		if float(a["t"]) <= 0.0:
			dead_arcs.append(a)
	for a in dead_arcs:
		arcs.erase(a)
	# turrets fire
	for pad in pads:
		pad["flash"] = maxf(0.0, float(pad["flash"]) - delta)
		if int(pad["lvl"]) > 0:
			pad["cd"] = float(pad["cd"]) - delta
			if float(pad["cd"]) <= 0.0:
				if _zap(pad, false):
					pad["cd"] = maxf(0.55, 1.05 - float(int(pad["lvl"])) * 0.13)
				else:
					pad["cd"] = 0.14
	# robots ride the belts
	var dead: Array = []
	var splitters: Array = []
	for r in robots:
		r["flash"] = maxf(0.0, float(r["flash"]) - delta)
		var p: Vector2 = r["p"]
		if float(r["stun"]) > 0.0:
			r["stun"] = float(r["stun"]) - delta
		else:
			p.x += float(r["speed"]) * delta
			r["walk"] = float(r["walk"]) + delta * 7.0
		r["p"] = p
		if float(r["hp"]) <= 0.0:
			dead.append(r)
			kills += 1
			var reward := 11
			var pts := 65
			if str(r["kind"]) == "armored":
				reward = 20
				pts = 115
			elif str(r["kind"]) == "splitter":
				reward = 14
				pts = 85
				splitters.append(r)
			elif str(r["kind"]) == "mini":
				reward = 5
				pts = 35
			elif str(r["kind"]) == "scout":
				reward = 9
				pts = 60
			energy += reward
			add_score(pts)
			play_sfx("explode", rng.randf_range(1.25, 1.55))
			burst(p + Vector2(0, -26) * S, col("accent2"), 15, 260.0)
			burst(p + Vector2(0, -26) * S, Color("#90a4ae"), 8, 180.0)
			floater(p + Vector2(0, -72) * S, "+" + str(pts) + "  +" + str(reward) + "⚡", col("accent2"))
		elif p.x >= core_x() - 26.0 * S:
			dead.append(r)
			var dmg := 8.0
			if str(r["kind"]) == "armored":
				dmg = 16.0
			elif str(r["kind"]) == "mini":
				dmg = 4.0
			core_hp -= dmg
			core_flash = 1.0
			add_shake(11.0)
			play_sfx("explode", 0.75)
			burst(Vector2(core_x(), p.y - 30.0 * S), Color("#ff7847"), 24, 340.0)
			floater(Vector2(core_x() - 80.0 * S, p.y - 76.0 * S), "CORE -" + str(int(dmg)), Color("#ff8a8a"))
	for r in dead:
		robots.erase(r)
	for r in splitters:
		for side in [-1.0, 1.0]:
			_spawn_robot("mini", Vector2(r["p"]) + Vector2(side * 30.0 * S, side * 8.0 * S), int(r["belt"]))
		floater(Vector2(r["p"]) + Vector2(0, -96) * S, "SPLIT!", col("accent"))
	if core_hp <= 0.0:
		core_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The core went dark after " + str(kills) + " robots were scrapped. Reboot and rebuild!")
		return
	if kills >= needed:
		add_score(int(core_hp) * 5 + energy * 2)
		finish_game(true, "Belts clear! The core held at " + str(int(core_hp)) + "% with " + str(energy) + " energy in reserve.")

func _tap_pad(p: Vector2) -> void:
	for pad in pads:
		if p.distance_to(Vector2(pad["p"])) < 52.0 * S:
			var lvl := int(pad["lvl"])
			if lvl >= 3:
				floater(Vector2(pad["p"]) + Vector2(0, -70) * S, "MAX LEVEL", col("accent2"))
				play_sfx("click", 0.8)
				return
			var cost := BUILD_COST if lvl == 0 else int(UPGRADE_COSTS[lvl])
			if energy < cost:
				play_sfx("hit", 0.6)
				floater(Vector2(pad["p"]) + Vector2(0, -70) * S, "NEED " + str(cost) + "⚡", Color("#ff8a8a"))
				return
			energy -= cost
			pad["lvl"] = lvl + 1
			pad["cd"] = 0.25
			pad["flash"] = 0.35
			play_sfx("match" if lvl == 0 else "coin", 1.1)
			burst(Vector2(pad["p"]) + Vector2(0, -26) * S, col("accent"), 18, 240.0)
			floater(Vector2(pad["p"]) + Vector2(0, -78) * S,
				"TURRET ONLINE!" if lvl == 0 else "LEVEL " + str(lvl + 1) + "!", col("accent"))
			return

func game_press(p: Vector2) -> void:
	_tap_pad(p)

func game_button(id: String) -> bool:
	if id == "overcharge":
		if state == State.PLAY:
			_overcharge()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if pressed and (k == KEY_SPACE or k == KEY_O):
		_overcharge()

func setup_demo() -> void:
	score = 1560
	kills = 14
	energy = 118
	core_hp = 86.0
	overcharge_cd = 0.0
	_make_pads()
	var built := {1: 2, 3: 1, 6: 3, 8: 2, 11: 1, 13: 2, 16: 1, 18: 2}
	for idx in built.keys():
		pads[int(idx)]["lvl"] = int(built[idx])
		pads[int(idx)]["cd"] = 0.5
	var spec := [
		[300.0, 0, "walker", 0.8], [560.0, 0, "scout", 1.0], [820.0, 0, "armored", 0.62],
		[220.0, 1, "splitter", 0.9], [640.0, 1, "walker", 0.45], [920.0, 1, "scout", 0.75],
		[420.0, 2, "armored", 0.85], [740.0, 2, "walker", 0.7],
	]
	robots.clear()
	for s in spec:
		var hp := 70.0 * float(s[3])
		robots.append({"p": Vector2(float(s[0]) * S, belt_y(int(s[1]))), "belt": int(s[1]),
			"hp": hp, "maxhp": 70.0, "speed": 42.0 * S, "kind": str(s[2]),
			"walk": float(s[0]) * 0.04, "flash": 0.0, "stun": 0.0})
	arcs.clear()
	arcs.append({"pts": PackedVector2Array([
		Vector2(pads[6]["p"]) + Vector2(0, -30) * S,
		Vector2(640.0 * S, belt_y(1) - 26.0 * S),
		Vector2(740.0 * S, belt_y(2) - 26.0 * S)]), "t": 0.2})
	arcs.append({"pts": PackedVector2Array([
		Vector2(pads[3]["p"]) + Vector2(0, -30) * S,
		Vector2(820.0 * S, belt_y(0) - 26.0 * S),
		Vector2(920.0 * S, belt_y(1) - 26.0 * S)]), "t": 0.18})

func _draw_robot(r: Dictionary) -> void:
	var p: Vector2 = r["p"]
	var kind := str(r["kind"])
	var sc := 1.0
	if kind == "armored":
		sc = 1.3
	elif kind == "mini":
		sc = 0.66
	elif kind == "scout":
		sc = 0.88
	var step := sin(float(r["walk"])) * 6.0 * S
	draw_circle(p + Vector2(0, 10) * S, 24.0 * S * sc, Color(0, 0, 0, 0.3))
	# treads / legs
	for side in [-1.0, 1.0]:
		rr(Rect2(p + Vector2(side * 16.0 - 9.0, -12.0) * S * sc + Vector2(step * side, 0), Vector2(18, 20) * S * sc),
			Color("#263238"), 7.0 * S * sc)
		draw_circle(p + Vector2(side * 16.0, -2.0) * S * sc + Vector2(step * side, 0), 5.0 * S * sc, Color("#78909c"))
	var body := Color("#607d8b")
	if kind == "scout":
		body = Color("#ffb703")
	elif kind == "armored":
		body = Color("#455a64")
	elif kind == "splitter":
		body = Color("#9b5de5")
	elif kind == "mini":
		body = Color("#c77dff")
	if float(r["flash"]) > 0.0:
		body = Color.WHITE
	rr(Rect2(p + Vector2(-24, -56) * S * sc, Vector2(48, 48) * S * sc), body, 11.0 * S * sc, Color(0, 0, 0, 0.4), 2)
	rr(Rect2(p + Vector2(-24, -30) * S * sc, Vector2(48, 9) * S * sc), Color(0, 0, 0, 0.25), 3.0 * S)
	# arms with claws
	for side in [-1.0, 1.0]:
		var shoulder := p + Vector2(side * 24.0, -46.0) * S * sc
		var hand := shoulder + Vector2(side * 16.0, 20.0 + step * side) * S * sc
		draw_line(shoulder, hand, Color("#37474f"), 8.0 * S * sc)
		draw_circle(hand, 7.0 * S * sc, Color("#90a4ae"))
	# head + eye + antenna
	rr(Rect2(p + Vector2(-17, -84) * S * sc, Vector2(34, 30) * S * sc), body.darkened(0.18), 9.0 * S * sc, Color(0, 0, 0, 0.4), 2)
	var eye_col := Color("#ff4757") if float(r["stun"]) <= 0.0 else col("accent")
	draw_circle(p + Vector2(7, -69) * S * sc, 7.0 * S * sc, eye_col)
	draw_circle(p + Vector2(9, -71) * S * sc, 2.6 * S * sc, Color.WHITE)
	draw_line(p + Vector2(-8, -84) * S * sc, p + Vector2(-14, -102) * S * sc, Color("#90a4ae"), 4.0 * S * sc)
	draw_circle(p + Vector2(-14, -104) * S * sc, 5.0 * S * sc, col("accent2"))
	if kind == "armored":
		rr(Rect2(p + Vector2(-28, -60) * S * sc, Vector2(12, 54) * S * sc), Color("#78909c"), 5.0 * S, Color("#37474f"), 2)
		rr(Rect2(p + Vector2(16, -60) * S * sc, Vector2(12, 54) * S * sc), Color("#78909c"), 5.0 * S, Color("#37474f"), 2)
	if kind == "splitter":
		draw_line(p + Vector2(0, -84) * S, p + Vector2(0, -8) * S, Color(1, 1, 1, 0.55), 4.0 * S)
	# hp bar
	var frac := clampf(float(r["hp"]) / maxf(1.0, float(r["maxhp"])), 0.0, 1.0)
	var bw := 54.0 * S * sc
	rr(Rect2(p + Vector2(-bw / 2.0, -122.0 * S * sc), Vector2(bw, 9.0 * S)), Color(0, 0, 0, 0.5), 4.0 * S)
	rr(Rect2(p + Vector2(-bw / 2.0 + 1.5 * S, -122.0 * S * sc + 1.5 * S), Vector2((bw - 3.0 * S) * frac, 6.0 * S)),
		Color("#2ee66b") if frac > 0.4 else Color("#ff4757"), 3.0 * S)

func _draw_pad(pad: Dictionary) -> void:
	var p: Vector2 = pad["p"]
	var lvl := int(pad["lvl"])
	# hex-ish pad plate
	var pts := PackedVector2Array()
	for i in 6:
		var a := i * TAU / 6.0 + 0.52
		pts.append(p + Vector2(cos(a), sin(a)) * 44.0 * S)
	draw_colored_polygon(pts, Color(0.1, 0.16, 0.24, 0.9))
	var edge := col("accent") if lvl == 0 else Color("#546e7a")
	var pulse := 0.55 + 0.4 * sin(time * 3.4 + p.x * 0.01)
	draw_arc(p, 40.0 * S, 0, TAU, 40, Color(edge, pulse if lvl == 0 else 0.8), 4.0 * S)
	if lvl == 0:
		text_center("+", p + Vector2(0, -4) * S, 44.0 * S, Color(col("accent"), pulse))
		text_center("40⚡", p + Vector2(0, 30) * S, 21.0 * S, Color(1, 1, 1, 0.75), 90.0 * S)
		return
	# range hint for level 3
	if lvl >= 3:
		draw_arc(p, _turret_range(lvl), 0, TAU, 56, Color(col("accent"), 0.10), 3.0 * S)
	# turret: base, coil stack, orb
	rr(Rect2(p + Vector2(-26, -8) * S, Vector2(52, 22) * S), Color("#37474f"), 8.0 * S, Color(0, 0, 0, 0.4), 2)
	for i in lvl:
		var y := -16.0 - i * 17.0
		rr(Rect2(p + Vector2(-19 + i * 3, y - 12) * S, Vector2(38 - i * 6, 13) * S),
			Color("#546e7a"), 6.0 * S, Color(0, 0, 0, 0.35), 1)
		draw_arc(p + Vector2(0, y - 5) * S, (21.0 - i * 3.0) * S, 0, PI, 20, col("accent"), 4.0 * S)
	var orb := p + Vector2(0, -30.0 - lvl * 17.0) * S
	var glow := 0.35 + float(pad["flash"]) * 2.4
	draw_circle(orb, 24.0 * S, Color(col("accent"), clampf(glow, 0.0, 0.85)))
	draw_circle(orb, 14.0 * S, col("accent"))
	draw_circle(orb + Vector2(-4, -4) * S, 5.5 * S, Color.WHITE)
	for i in lvl:
		draw_circle(p + Vector2((i - (lvl - 1) / 2.0) * 18.0, 30.0) * S, 6.0 * S, col("accent2"))
	if lvl < 3:
		text_center(str(int(UPGRADE_COSTS[lvl])) + "⚡", p + Vector2(0, 52) * S, 20.0 * S, Color(1, 1, 1, 0.7), 90.0 * S)

func _draw_core() -> void:
	var cx := core_x() + 62.0 * S
	var top := top_y() + 84.0 * S
	var bot := belt_y(2) + 62.0 * S
	rr(Rect2(core_x(), top, W - core_x() + 8.0 * S, bot - top), Color("#24344a"), 10.0 * S, Color("#3d5878"), 3)
	# reactor column
	var mid := Vector2(cx, (top + bot) / 2.0)
	var pulse := 0.75 + 0.25 * sin(time * 3.0)
	draw_circle(mid, 74.0 * S, Color(col("accent"), 0.16 * pulse))
	draw_circle(mid, 56.0 * S, Color("#10263c"))
	draw_arc(mid, 56.0 * S, 0, TAU, 48, col("accent"), 6.0 * S)
	draw_arc(mid, 42.0 * S, time * 1.4, time * 1.4 + 4.4, 40, col("accent2"), 7.0 * S)
	draw_circle(mid, 26.0 * S * pulse, col("accent"))
	draw_circle(mid, 13.0 * S, Color.WHITE)
	for i in 6:
		var a := i * TAU / 6.0 + time * 0.5
		draw_circle(mid + Vector2(cos(a), sin(a)) * 66.0 * S, 6.0 * S, col("accent2"))
	# pipes + warning stripes
	for belt in 3:
		var y := belt_y(belt)
		rr(Rect2(core_x() - 6.0 * S, y - 34.0 * S, 20.0 * S, 68.0 * S), Color("#37474f"), 5.0 * S)
		for i in 3:
			draw_line(Vector2(core_x() - 4.0 * S, y - 26.0 * S + i * 24.0 * S),
				Vector2(core_x() + 12.0 * S, y - 12.0 * S + i * 24.0 * S), col("accent2"), 6.0 * S)
	text_center("CORE", Vector2(cx, top + 30.0 * S), 28.0 * S, Color.WHITE, 150.0 * S)
	if core_flash > 0.0:
		rr(Rect2(core_x(), top, W - core_x(), bot - top), Color(1, 0.3, 0.2, core_flash * 0.35), 10.0 * S)

func game_draw() -> void:
	# factory floor plates
	for i in 8:
		for j in 4:
			var rect := Rect2((i * 164.0 + 8.0) * S, top_y() + (76.0 + j * 132.0) * S, 152.0 * S, 120.0 * S)
			rr(rect, Color(1, 1, 1, 0.035 if (i + j) % 2 == 0 else 0.015), 10.0 * S)
	# conveyor belts
	for belt in 3:
		var y := belt_y(belt)
		rr(Rect2(-8.0 * S, y - 30.0 * S, core_x() + 14.0 * S, 60.0 * S), Color("#1a2635"), 14.0 * S, Color("#33475e"), 2)
		rr(Rect2(-8.0 * S, y - 30.0 * S, core_x() + 14.0 * S, 10.0 * S), Color("#546e7a"), 5.0 * S)
		rr(Rect2(-8.0 * S, y + 20.0 * S, core_x() + 14.0 * S, 10.0 * S), Color("#546e7a"), 5.0 * S)
		var off := fmod(belt_scroll, 72.0 * S)
		for i in 17:
			var x := i * 72.0 * S + off - 40.0 * S
			if x < core_x():
				draw_colored_polygon(PackedVector2Array([
					Vector2(x, y - 14.0 * S), Vector2(x + 22.0 * S, y),
					Vector2(x, y + 14.0 * S), Vector2(x + 9.0 * S, y)]), Color(col("accent"), 0.35))
		for i in 9:
			var rx := 60.0 * S + i * 128.0 * S
			draw_circle(Vector2(rx, y + 25.0 * S), 6.0 * S, Color("#90a4ae"))
	# entry gates
	for belt in 3:
		var y := belt_y(belt)
		rr(Rect2(-6.0 * S, y - 86.0 * S, 54.0 * S, 116.0 * S), Color("#24344a"), 8.0 * S, Color("#3d5878"), 2)
		draw_circle(Vector2(21.0 * S, y - 66.0 * S), 8.0 * S, Color("#ff4757") if sin(time * 5.0 + belt) > 0.0 else Color("#7a1f2b"))
	_draw_core()
	for pad in pads:
		_draw_pad(pad)
	for r in robots:
		_draw_robot(r)
	# chain lightning (jagged)
	for a in arcs:
		var pts: PackedVector2Array = a["pts"]
		var alpha := clampf(float(a["t"]) / 0.22, 0.0, 1.0)
		for i in pts.size() - 1:
			var seg := PackedVector2Array()
			var steps := 6
			for k in steps + 1:
				var f := float(k) / float(steps)
				var jitter := Vector2.ZERO
				if k > 0 and k < steps:
					jitter = Vector2(sin(time * 90.0 + k * 7.0 + i * 13.0), cos(time * 83.0 + k * 5.0)) * 13.0 * S
				seg.append(pts[i].lerp(pts[i + 1], f) + jitter)
			draw_polyline(seg, Color(col("accent"), 0.45 * alpha), 9.0 * S)
			draw_polyline(seg, Color(1, 1, 1, 0.95 * alpha), 3.5 * S)
	# HUD
	hud("SCORE  " + str(score), "SCRAPPED " + str(kills) + "/" + str(needed))
	chip(Rect2(W - margin() - 288.0 * S, top_y(), 216.0 * S, 54.0 * S), "ENERGY  " + str(energy) + "⚡", 25.0)
	var hb := Rect2(margin(), top_y() + 66.0 * S, 430.0 * S, 28.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 14.0 * S)
	var hc := Color("#2ee66b") if core_hp > 45.0 else (Color("#ffb703") if core_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * core_hp / 100.0, hb.size.y - 6.0 * S)), hc, 11.0 * S)
	text_center("CORE " + str(int(core_hp)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	text_center("Level " + str(level) + "  •  tap pads to build / upgrade turrets",
		Vector2(W * 0.5, top_y() + 80.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 620.0 * S)
	# overcharge button (bottom-right, clear of the hint pill)
	var brect := Rect2(W - margin() - 330.0 * S, bottom_y() - 168.0 * S, 330.0 * S, 72.0 * S)
	var ready := overcharge_cd <= 0.0 and energy >= OVERCHARGE_COST
	add_button("overcharge", brect, "⚡ OVERCHARGE  •  30⚡",
		col("accent") if ready else Color(0.12, 0.18, 0.28, 0.75), Color.WHITE, 29.0)
	if overcharge_cd > 0.0:
		rr(Rect2(brect.position + Vector2(8, 56) * S, Vector2((brect.size.x - 16.0 * S) * overcharge_cd / 12.0, 9.0 * S)), col("accent2"), 4.0 * S)
	text_left("Chain lightning jumps between clustered robots!", Vector2(margin(), bottom_y() - 132.0 * S), 25.0 * S, Color(1, 1, 1, 0.78))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#16233a"))
	# conveyor belt
	rr(Rect2(c.x - r * 1.05, c.y + r * 0.52, r * 2.1, r * 0.3), Color("#1a2635"), r * 0.1, Color("#546e7a"), 3)
	for i in 5:
		var x := c.x - r * 0.85 + i * r * 0.42
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, c.y + r * 0.58), Vector2(x + r * 0.16, c.y + r * 0.67),
			Vector2(x, c.y + r * 0.76), Vector2(x + r * 0.06, c.y + r * 0.67)]), Color(col("accent"), 0.6))
	# EMP turret left
	var tp := c + Vector2(-r * 0.58, r * 0.52)
	rr(Rect2(tp + Vector2(-r * 0.24, -r * 0.1), Vector2(r * 0.48, r * 0.16)), Color("#37474f"), r * 0.05)
	for i in 3:
		rr(Rect2(tp + Vector2(-r * 0.18 + i * r * 0.03, -r * 0.26 - i * r * 0.17), Vector2(r * 0.36 - i * r * 0.06, r * 0.13)),
			Color("#546e7a"), r * 0.05)
	var orb := tp + Vector2(0, -r * 0.78)
	draw_circle(orb, r * 0.3, Color(col("accent"), 0.3))
	draw_circle(orb, r * 0.19, col("accent"))
	draw_circle(orb + Vector2(-r * 0.05, -r * 0.05), r * 0.07, Color.WHITE)
	# robot right
	var rp := c + Vector2(r * 0.52, r * 0.52)
	rr(Rect2(rp + Vector2(-r * 0.26, -r * 0.58), Vector2(r * 0.52, r * 0.52)), Color("#607d8b"), r * 0.1, Color(0, 0, 0, 0.4), 3)
	rr(Rect2(rp + Vector2(-r * 0.19, -r * 0.92), Vector2(r * 0.38, r * 0.34)), Color("#4d6572"), r * 0.09, Color(0, 0, 0, 0.4), 3)
	draw_circle(rp + Vector2(r * 0.07, -r * 0.75), r * 0.08, Color("#ff4757"))
	draw_circle(rp + Vector2(r * 0.09, -r * 0.77), r * 0.03, Color.WHITE)
	draw_line(rp + Vector2(-r * 0.1, -r * 0.92), rp + Vector2(-r * 0.17, -r * 1.12), Color("#90a4ae"), r * 0.045)
	draw_circle(rp + Vector2(-r * 0.17, -r * 1.14), r * 0.055, col("accent2"))
	for side in [-1.0, 1.0]:
		rr(Rect2(rp + Vector2(side * r * 0.18 - r * 0.1, -r * 0.12), Vector2(r * 0.2, r * 0.2)), Color("#263238"), r * 0.07)
	# lightning bolt between them
	var bolt := PackedVector2Array([
		orb + Vector2(r * 0.16, -r * 0.05), c + Vector2(-r * 0.05, -r * 0.42),
		c + Vector2(r * 0.08, -r * 0.3), rp + Vector2(-r * 0.2, -r * 0.66)])
	draw_polyline(bolt, Color(col("accent"), 0.5), r * 0.13)
	draw_polyline(bolt, Color.WHITE, r * 0.05)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(r * 0.02, -r * 1.05), c + Vector2(r * 0.3, -r * 0.62),
		c + Vector2(r * 0.1, -r * 0.62), c + Vector2(r * 0.26, -r * 0.3),
		c + Vector2(-r * 0.12, -r * 0.72), c + Vector2(r * 0.08, -r * 0.72)]), col("accent2"))
