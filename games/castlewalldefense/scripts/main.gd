extends "res://scripts/framework.gd"
# Castle Wall Defense — command archers, boiling oil and catapults from the wall
# to stop four lanes of raiders before they batter down the gate.

var enemies: Array = [] # {p,lane,hp,maxhp,speed,kind,burn,walk,flash}
var shots: Array = [] # {from,to,t,dur,kind}
var burns: Array = [] # {lane,x,t}
var gold: int = 80
var gate_hp: float = 100.0
var kills: int = 0
var needed: int = 24
var spawned: int = 0
var spawn_t: float = 0.0
var weapon: int = 0 # 0 archer, 1 oil, 2 catapult
var cooldowns: Array = [0.0, 0.0, 0.0]
var gold_t: float = 0.0
var gate_flash: float = 0.0
var catapult_arm: float = 0.0

const COSTS := [10, 25, 40]
const CDS := [1.1, 5.0, 8.0]
const NAMES := ["ARCHERS", "BOILING OIL", "CATAPULT"]

func config() -> Dictionary:
	return {
		"title": "Castle Wall Defense",
		"tagline": "Archers, boiling oil and catapults — hold the gate!",
		"howto": "Raiders march in four lanes toward your castle gate on the right. Pick a weapon with the buttons at the bottom (or keys 1, 2, 3), then tap a lane or spot on the field to fire.\n\nARCHERS (10 gold) loose a fast volley at the tapped spot. BOILING OIL (25 gold) splashes a whole lane segment and keeps burning. The CATAPULT (40 gold) lobs a huge boulder with splash damage.\n\nEvery raider you drop earns gold. Reach the defeat quota before the gate's health hits zero — shield-bearers shrug off arrows, so save oil and boulders for them!",
		"seed": 7101, "sfx_base": 330.0,
		"music_notes": [196.0, 261.6, 329.6, 392.0, 329.6, 261.6],
		"palette": {"bg_top": Color("#2b4a7a"), "bg_bottom": Color("#7fb069"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#1d2b45")},
		"over_demo": "The gate held through wave after wave of raiders. The banners still fly!",
	}

func lane_y(lane: int) -> float:
	return (168.0 + float(lane) * 92.0) * S + top_y()

func gate_x() -> float:
	return W - 196.0 * S

func game_start() -> void:
	needed = 18 + level * 6
	kills = 0
	spawned = 0
	gold = 70 + level * 10
	gate_hp = 100.0
	weapon = 0
	cooldowns = [0.0, 0.0, 0.0]
	spawn_t = 0.8
	gold_t = 0.0
	gate_flash = 0.0
	catapult_arm = 0.0
	enemies.clear()
	shots.clear()
	burns.clear()
	set_hint("Pick a weapon below, then tap a lane to fire!")

func _spawn_enemy() -> void:
	var roll := rng.randf()
	var kind := "raider"
	var hp := 26.0 + level * 7.0
	var speed := (34.0 + level * 3.0 + rng.randf_range(0.0, 10.0)) * S
	if roll > 0.86:
		kind = "ogre"
		hp = 130.0 + level * 34.0
		speed *= 0.52
	elif roll > 0.64:
		kind = "shield"
		hp = 62.0 + level * 15.0
		speed *= 0.78
	elif roll > 0.44:
		kind = "runner"
		hp = 17.0 + level * 4.0
		speed *= 1.65
	var lane := rng.randi_range(0, 3)
	enemies.append({
		"p": Vector2(-50.0 * S - rng.randf_range(0.0, 90.0) * S, lane_y(lane)),
		"lane": lane, "hp": hp, "maxhp": hp, "speed": speed, "kind": kind,
		"burn": 0.0, "walk": rng.randf() * TAU, "flash": 0.0,
	})
	spawned += 1

func _damage(e: Dictionary, dmg: float, src: String) -> void:
	var d := dmg
	if str(e["kind"]) == "shield" and src == "archer":
		d *= 0.35
	e["hp"] = float(e["hp"]) - d
	e["flash"] = 0.14

func _fire(target: Vector2) -> void:
	var w := weapon
	if float(cooldowns[w]) > 0.0:
		play_sfx("hit", 0.7)
		floater(target, "RELOADING…", Color(1, 1, 1, 0.85))
		return
	if gold < int(COSTS[w]):
		play_sfx("hit", 0.6)
		floater(target, "NEED " + str(int(COSTS[w])) + " GOLD", Color("#ff8a8a"))
		return
	gold -= int(COSTS[w])
	cooldowns[w] = float(CDS[w])
	var lane := clampi(int(round((target.y - top_y()) / S - 168.0) / 92.0), 0, 3)
	var aim := Vector2(clampf(target.x, 60.0 * S, gate_x() - 30.0 * S), lane_y(lane))
	if w == 0:
		for i in 7:
			var off := Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-26.0, 26.0)) * S
			shots.append({"from": Vector2(gate_x() + 60.0 * S, lane_y(i % 4) - 52.0 * S),
				"to": aim + off, "t": -float(i) * 0.05, "dur": 0.55, "kind": "arrow"})
		play_sfx("shoot", 1.35)
	elif w == 1:
		shots.append({"from": Vector2(gate_x() + 40.0 * S, aim.y - 90.0 * S),
			"to": aim, "t": 0.0, "dur": 0.5, "kind": "oil"})
		play_sfx("splash", 0.9)
	else:
		shots.append({"from": Vector2(gate_x() + 120.0 * S, top_y() + 96.0 * S),
			"to": aim, "t": 0.0, "dur": 0.85, "kind": "boulder"})
		catapult_arm = 1.0
		play_sfx("bounce", 0.6)

func _impact(sh: Dictionary) -> void:
	var at: Vector2 = sh["to"]
	var kind := str(sh["kind"])
	if kind == "arrow":
		burst(at, Color("#d9c9a3"), 4, 120.0)
		for e in enemies:
			if Vector2(e["p"]).distance_to(at) < 78.0 * S:
				_damage(e, 15.0 + level * 2.0, "archer")
	elif kind == "oil":
		var lane := clampi(int(round((at.y - top_y()) / S - 168.0) / 92.0), 0, 3)
		burns.append({"lane": lane, "x": at.x, "t": 4.5})
		burst(at, Color("#ff8a3d"), 26, 300.0)
		play_sfx("splash", 1.2)
		for e in enemies:
			if int(e["lane"]) == lane and absf(Vector2(e["p"]).x - at.x) < 150.0 * S:
				_damage(e, 34.0 + level * 5.0, "oil")
				e["burn"] = 3.0
	else:
		burst(at, Color("#a1887f"), 34, 380.0)
		burst(at, Color("#ffb703"), 16, 300.0)
		add_shake(9.0)
		play_sfx("explode", 1.0)
		for e in enemies:
			var dist := Vector2(e["p"]).distance_to(at)
			if dist < 150.0 * S:
				_damage(e, (95.0 + level * 12.0) * (1.0 - dist / (190.0 * S)), "catapult")

func game_update(delta: float) -> void:
	gate_flash = maxf(0.0, gate_flash - delta * 2.0)
	catapult_arm = maxf(0.0, catapult_arm - delta * 1.6)
	for i in 3:
		cooldowns[i] = maxf(0.0, float(cooldowns[i]) - delta)
	gold_t += delta
	if gold_t >= 2.4:
		gold_t = 0.0
		gold += 3
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + enemies.size() < needed:
		spawn_t = maxf(0.65, 2.0 - level * 0.17) * rng.randf_range(0.7, 1.25)
		_spawn_enemy()
		if level >= 3 and rng.randf() < 0.3:
			_spawn_enemy()
	# projectiles
	var done_shots: Array = []
	for sh in shots:
		sh["t"] = float(sh["t"]) + delta
		if float(sh["t"]) >= float(sh["dur"]):
			done_shots.append(sh)
			_impact(sh)
	for sh in done_shots:
		shots.erase(sh)
	# burning ground
	var dead_burns: Array = []
	for b in burns:
		b["t"] = float(b["t"]) - delta
		if float(b["t"]) <= 0.0:
			dead_burns.append(b)
		elif rng.randf() < delta * 14.0:
			burst(Vector2(float(b["x"]) + rng.randf_range(-140.0, 140.0) * S, lane_y(int(b["lane"])) + rng.randf_range(-16.0, 16.0) * S), Color("#ff8a3d"), 2, 90.0)
	for b in dead_burns:
		burns.erase(b)
	# enemies march
	var dead: Array = []
	for e in enemies:
		e["flash"] = maxf(0.0, float(e["flash"]) - delta)
		var p: Vector2 = e["p"]
		var burning := float(e["burn"]) > 0.0
		for b in burns:
			if int(b["lane"]) == int(e["lane"]) and absf(p.x - float(b["x"])) < 150.0 * S:
				burning = true
		if burning:
			e["burn"] = maxf(0.0, float(e["burn"]) - delta)
			_damage(e, 13.0 * delta, "oil")
			if rng.randf() < delta * 6.0:
				burst(p + Vector2(0, -26) * S, Color("#ff8a3d"), 2, 80.0)
		p.x += float(e["speed"]) * delta
		e["walk"] = float(e["walk"]) + delta * float(e["speed"]) / (16.0 * S)
		e["p"] = p
		if float(e["hp"]) <= 0.0:
			dead.append(e)
			kills += 1
			var reward := 12
			var pts := 60
			if str(e["kind"]) == "ogre":
				reward = 34
				pts = 180
			elif str(e["kind"]) == "shield":
				reward = 18
				pts = 95
			elif str(e["kind"]) == "runner":
				reward = 10
				pts = 70
			gold += reward
			add_score(pts)
			play_sfx("coin", rng.randf_range(1.0, 1.25))
			burst(p + Vector2(0, -24) * S, col("accent2"), 16, 260.0)
			floater(p + Vector2(0, -58) * S, "+" + str(pts) + "  +" + str(reward) + "g", col("accent2"))
		elif p.x >= gate_x() - 14.0 * S:
			dead.append(e)
			var dmg := 7.0
			if str(e["kind"]) == "ogre":
				dmg = 20.0
			elif str(e["kind"]) == "shield":
				dmg = 10.0
			gate_hp -= dmg
			gate_flash = 1.0
			add_shake(11.0)
			play_sfx("explode", 0.8)
			burst(Vector2(gate_x(), p.y - 30.0 * S), Color("#ff7847"), 24, 340.0)
			floater(Vector2(gate_x() - 70.0 * S, p.y - 70.0 * S), "GATE -" + str(int(dmg)), Color("#ff8a8a"))
	for e in dead:
		enemies.erase(e)
	if gate_hp <= 0.0:
		gate_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The gate splintered after " + str(kills) + " raiders were turned back. The banners will rise again!")
		return
	if kills >= needed:
		add_score(int(gate_hp) * 5 + gold * 2)
		finish_game(true, "The assault broke against your wall with the gate at " + str(int(gate_hp)) + "% and " + str(gold) + " gold to spare!")

func game_press(p: Vector2) -> void:
	if p.y > top_y() + 78.0 * S and p.y < bottom_y() - 176.0 * S:
		_fire(p)

func game_button(id: String) -> bool:
	if id.begins_with("weapon"):
		if state == State.PLAY:
			weapon = int(id.trim_prefix("weapon"))
			play_sfx("click", 1.1 + weapon * 0.12)
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_1:
		weapon = 0
	elif k == KEY_2:
		weapon = 1
	elif k == KEY_3:
		weapon = 2

func setup_demo() -> void:
	score = 1420
	kills = 13
	gold = 96
	gate_hp = 84.0
	weapon = 2
	cooldowns = [0.0, 2.2, 0.0]
	var spec := [
		[300.0, 0, "raider", 0.8], [520.0, 0, "shield", 0.65], [180.0, 1, "runner", 1.0],
		[660.0, 1, "raider", 0.5], [420.0, 2, "ogre", 0.78], [760.0, 2, "raider", 0.9],
		[260.0, 3, "shield", 0.85], [580.0, 3, "runner", 0.7],
	]
	enemies.clear()
	for s in spec:
		var hp := 60.0 * float(s[3])
		enemies.append({"p": Vector2(float(s[0]) * S, lane_y(int(s[1]))), "lane": int(s[1]),
			"hp": hp, "maxhp": 60.0, "speed": 38.0 * S, "kind": str(s[2]),
			"burn": 2.0 if int(s[1]) == 1 else 0.0, "walk": float(s[0]) * 0.05, "flash": 0.0})
	burns = [{"lane": 1, "x": 640.0 * S, "t": 3.4}]
	shots.clear()
	for i in 5:
		shots.append({"from": Vector2(gate_x() + 60.0 * S, lane_y(i % 4) - 52.0 * S),
			"to": Vector2((430.0 + i * 36.0) * S, lane_y(2) + (i - 2) * 12.0 * S),
			"t": 0.14 + i * 0.07, "dur": 0.55, "kind": "arrow"})
	shots.append({"from": Vector2(gate_x() + 120.0 * S, top_y() + 96.0 * S),
		"to": Vector2(420.0 * S, lane_y(2)), "t": 0.42, "dur": 0.85, "kind": "boulder"})
	catapult_arm = 0.7

func _draw_enemy(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	var kind := str(e["kind"])
	var sc := 1.0
	if kind == "ogre":
		sc = 1.55
	elif kind == "runner":
		sc = 0.88
	var bob := sin(float(e["walk"]) * 2.0) * 3.0 * S
	var base := p + Vector2(0, bob)
	# shadow + legs
	draw_circle(p + Vector2(0, 8) * S, 22.0 * S * sc, Color(0, 0, 0, 0.22))
	for side in [-1.0, 1.0]:
		var swing := sin(float(e["walk"]) * 2.0 + (0.0 if side < 0.0 else PI)) * 13.0 * S
		draw_line(base + Vector2(side * 7.0, -16.0) * S * sc, base + Vector2(swing, 8.0) * S * sc, Color("#4a3525"), 8.0 * S * sc)
	var body_col := Color("#8a3324")
	if kind == "shield":
		body_col = Color("#5d6d7e")
	elif kind == "runner":
		body_col = Color("#2e7d5b")
	elif kind == "ogre":
		body_col = Color("#6a7f3a")
	if float(e["flash"]) > 0.0:
		body_col = Color.WHITE
	rr(Rect2(base + Vector2(-17, -58) * S * sc, Vector2(34, 46) * S * sc), body_col, 12.0 * S * sc, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(base + Vector2(-17, -34) * S * sc, Vector2(34, 8) * S * sc), Color("#3b2a1c"), 3.0 * S)
	# arms + weapon
	draw_line(base + Vector2(14, -48) * S * sc, base + Vector2(30, -30) * S * sc, Color("#e8b88a"), 8.0 * S * sc)
	draw_line(base + Vector2(30, -30) * S * sc, base + Vector2(44, -58) * S * sc, Color("#cfd8dc"), 5.0 * S * sc)
	# head + helmet / horns
	draw_circle(base + Vector2(0, -72) * S * sc, 15.0 * S * sc, Color("#e8b88a"))
	if kind == "ogre":
		for side in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(side * 12, -80) * S * sc, base + Vector2(side * 26, -98) * S * sc,
				base + Vector2(side * 16, -66) * S * sc]), Color("#e8dcc0"))
		draw_circle(base + Vector2(6, -72) * S * sc, 3.5 * S * sc, Color("#263238"))
	else:
		draw_arc(base + Vector2(0, -74) * S * sc, 16.0 * S * sc, PI, TAU, 20, Color("#90a4ae"), 9.0 * S * sc)
		draw_line(base + Vector2(0, -92) * S * sc, base + Vector2(0, -80) * S * sc, col("accent"), 6.0 * S * sc)
		draw_circle(base + Vector2(6, -72) * S * sc, 3.0 * S * sc, Color("#263238"))
	if kind == "shield":
		rr(Rect2(base + Vector2(16, -66) * S, Vector2(20, 58) * S), Color("#78909c"), 8.0 * S, Color("#455a64"), 3)
		draw_circle(base + Vector2(26, -37) * S, 7.0 * S, col("accent2"))
	# hp bar
	var frac := clampf(float(e["hp"]) / maxf(1.0, float(e["maxhp"])), 0.0, 1.0)
	var bw := 52.0 * S * sc
	rr(Rect2(p + Vector2(-bw / 2.0, -108.0 * S * sc), Vector2(bw, 9.0 * S)), Color(0, 0, 0, 0.45), 4.0 * S)
	rr(Rect2(p + Vector2(-bw / 2.0 + 1.5 * S, -108.0 * S * sc + 1.5 * S), Vector2((bw - 3.0 * S) * frac, 6.0 * S)),
		Color("#2ee66b") if frac > 0.4 else Color("#ff4757"), 3.0 * S)

func _draw_castle() -> void:
	var gx := gate_x()
	var top := top_y() + 84.0 * S
	var bot := lane_y(3) + 56.0 * S
	# wall body with stone courses
	rr(Rect2(gx, top, W - gx + 10.0 * S, bot - top), Color("#8d99ae"), 6.0 * S, Color("#5c6a7d"), 3)
	for row in 7:
		var y := top + 34.0 * S + row * 62.0 * S
		draw_line(Vector2(gx + 6.0 * S, y), Vector2(W, y), Color(0, 0, 0, 0.14), 3.0 * S)
		for col_i in 3:
			var x := gx + 34.0 * S + col_i * 62.0 * S + (30.0 * S if row % 2 == 0 else 0.0)
			draw_line(Vector2(x, y - 30.0 * S), Vector2(x, y), Color(0, 0, 0, 0.12), 3.0 * S)
	# battlements + archers
	for i in 4:
		var bx := gx - 4.0 * S + i * 52.0 * S
		rr(Rect2(bx, top - 30.0 * S, 36.0 * S, 34.0 * S), Color("#7d8aa0"), 5.0 * S, Color("#5c6a7d"), 2)
	for lane in 4:
		var ap: Vector2 = Vector2(gx + 58.0 * S, lane_y(lane) - 52.0 * S)
		draw_circle(ap + Vector2(0, -16) * S, 11.0 * S, Color("#e8b88a"))
		rr(Rect2(ap + Vector2(-11, -6) * S, Vector2(22, 26) * S), Color("#2a5d8f"), 7.0 * S)
		draw_arc(ap + Vector2(-14, 2) * S, 20.0 * S, -1.25, 1.25, 18, Color("#6d4c2f"), 4.5 * S)
		draw_line(ap + Vector2(-21, -16) * S, ap + Vector2(-21, 20) * S, Color(1, 1, 1, 0.8), 2.0 * S)
	# gate doors
	var gy := lane_y(1) + 46.0 * S
	rr(Rect2(gx + 8.0 * S, gy, 118.0 * S, 190.0 * S), Color("#5d3a17"), 10.0 * S, Color("#3b2410"), 4)
	for i in 4:
		draw_line(Vector2(gx + (32.0 + i * 28.0) * S, gy + 8.0 * S), Vector2(gx + (32.0 + i * 28.0) * S, gy + 182.0 * S), Color(0, 0, 0, 0.3), 4.0 * S)
	for i in 3:
		rr(Rect2(gx + 12.0 * S, gy + (26.0 + i * 62.0) * S, 110.0 * S, 14.0 * S), Color("#37474f"), 4.0 * S)
	draw_circle(Vector2(gx + 52.0 * S, gy + 98.0 * S), 9.0 * S, Color("#cfd8dc"))
	draw_circle(Vector2(gx + 82.0 * S, gy + 98.0 * S), 9.0 * S, Color("#cfd8dc"))
	if gate_flash > 0.0:
		rr(Rect2(gx + 8.0 * S, gy, 118.0 * S, 190.0 * S), Color(1, 0.3, 0.2, gate_flash * 0.4), 10.0 * S)
	# banner + catapult on the tower
	var bp := Vector2(gx + 150.0 * S, top - 64.0 * S)
	draw_line(bp, bp + Vector2(0, 92) * S, Color("#4a3525"), 6.0 * S)
	var wave := sin(time * 4.0) * 6.0 * S
	draw_colored_polygon(PackedVector2Array([bp, bp + Vector2(-58, 12 + wave / S) * S, bp + Vector2(0, 34) * S]), col("accent"))
	draw_circle(bp + Vector2(-20, 15) * S, 8.0 * S, col("accent2"))
	var cp := Vector2(gate_x() + 120.0 * S, top_y() + 96.0 * S)
	rr(Rect2(cp + Vector2(-34, 8) * S, Vector2(68, 18) * S), Color("#6d4c2f"), 6.0 * S)
	for side in [-1.0, 1.0]:
		draw_circle(cp + Vector2(side * 24, 30) * S, 13.0 * S, Color("#4a3525"))
		draw_circle(cp + Vector2(side * 24, 30) * S, 5.0 * S, Color("#a1887f"))
	var arm_a := lerpf(-0.5, -2.25, catapult_arm)
	draw_line(cp, cp + Vector2(cos(arm_a), sin(arm_a)) * 62.0 * S, Color("#8a5a33"), 10.0 * S)
	draw_circle(cp + Vector2(cos(arm_a), sin(arm_a)) * 62.0 * S, 13.0 * S, Color("#78909c"))

func game_draw() -> void:
	# distant hills + trees
	for i in 5:
		var hx := (90.0 + i * 250.0) * S
		draw_circle(Vector2(hx, top_y() + 128.0 * S), 120.0 * S, Color(0.25, 0.45, 0.35, 0.35))
	for i in 7:
		var tx: float = (60.0 + i * 150.0) * S
		var ty := top_y() + 112.0 * S + (i % 2) * 18.0 * S
		draw_line(Vector2(tx, ty), Vector2(tx, ty - 34.0 * S), Color("#4a3525"), 8.0 * S)
		draw_circle(Vector2(tx, ty - 52.0 * S), 30.0 * S, Color("#2e7d4f"))
		draw_circle(Vector2(tx - 18.0 * S, ty - 38.0 * S), 20.0 * S, Color("#35965f"))
	# lanes
	for lane in 4:
		var y := lane_y(lane)
		rr(Rect2(-10.0 * S, y - 34.0 * S, gate_x() + 16.0 * S, 68.0 * S),
			Color(0.85, 0.72, 0.5, 0.55) if lane % 2 == 0 else Color(0.8, 0.66, 0.45, 0.5), 16.0 * S)
		for i in 12:
			var dx := fmod(i * 96.0 * S + time * 0.0, gate_x())
			draw_circle(Vector2(dx + 30.0 * S, y + 22.0 * S), 4.0 * S, Color(0, 0, 0, 0.10))
	# burning oil zones
	for b in burns:
		var y := lane_y(int(b["lane"]))
		var a := clampf(float(b["t"]) / 1.2, 0.0, 1.0)
		rr(Rect2(float(b["x"]) - 150.0 * S, y - 30.0 * S, 300.0 * S, 60.0 * S), Color(1.0, 0.45, 0.12, 0.5 * a), 24.0 * S)
		for i in 9:
			var fx := float(b["x"]) + (-130.0 + i * 32.0) * S
			var fh := (26.0 + 14.0 * sin(time * 11.0 + i * 1.9)) * S
			draw_colored_polygon(PackedVector2Array([
				Vector2(fx - 13.0 * S, y + 16.0 * S), Vector2(fx, y + 16.0 * S - fh),
				Vector2(fx + 13.0 * S, y + 16.0 * S)]), Color(1.0, 0.6, 0.15, 0.85 * a))
			draw_circle(Vector2(fx, y + 6.0 * S), 7.0 * S, Color(1.0, 0.85, 0.3, 0.9 * a))
	_draw_castle()
	for e in enemies:
		_draw_enemy(e)
	# projectiles with arcs
	for sh in shots:
		var t := clampf(float(sh["t"]) / float(sh["dur"]), 0.0, 1.0)
		if float(sh["t"]) < 0.0:
			continue
		var from_p: Vector2 = sh["from"]
		var to_p: Vector2 = sh["to"]
		var pos := from_p.lerp(to_p, t) + Vector2(0, -sin(t * PI) * 90.0 * S)
		var kind := str(sh["kind"])
		if kind == "arrow":
			var dirv := (to_p - from_p).normalized()
			draw_line(pos - dirv * 26.0 * S, pos + dirv * 10.0 * S, Color("#e8dcc0"), 4.0 * S)
			draw_circle(pos + dirv * 12.0 * S, 4.5 * S, Color("#cfd8dc"))
		elif kind == "oil":
			draw_circle(pos, 17.0 * S, Color("#37474f"))
			draw_circle(pos + Vector2(0, -8) * S, 12.0 * S, Color("#ff8a3d"))
		else:
			draw_circle(pos + Vector2(5, 6) * S, 24.0 * S, Color(0, 0, 0, 0.2))
			draw_circle(pos, 24.0 * S, Color("#78909c"))
			draw_circle(pos + Vector2(-8, -8) * S, 9.0 * S, Color("#a7bcc7"))
			draw_arc(to_p, 60.0 * S * (0.5 + t * 0.5), 0, TAU, 36, Color(1, 0.4, 0.3, 0.55), 4.0 * S)
	# HUD + gate bar + gold
	hud("SCORE  " + str(score), "DEFEATED " + str(kills) + "/" + str(needed))
	chip(Rect2(W - margin() - 268.0 * S, top_y(), 196.0 * S, 54.0 * S), "GOLD  " + str(gold), 26.0)
	var hb := Rect2(margin(), top_y() + 66.0 * S, 430.0 * S, 28.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 14.0 * S)
	var hc := Color("#2ee66b") if gate_hp > 45.0 else (Color("#ffb703") if gate_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * gate_hp / 100.0, hb.size.y - 6.0 * S)), hc, 11.0 * S)
	text_center("GATE " + str(int(gate_hp)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	text_center("Level " + str(level) + "  •  tap a lane to fire the selected weapon",
		Vector2(W * 0.5, top_y() + 80.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 620.0 * S)
	# weapon buttons
	var bw := 368.0 * S
	var bx := W / 2.0 - (bw * 3.0 + 36.0 * S) / 2.0
	var by := bottom_y() - 168.0 * S
	for i in 3:
		var rect := Rect2(bx + i * (bw + 18.0 * S), by, bw, 72.0 * S)
		var ready := float(cooldowns[i]) <= 0.0 and gold >= int(COSTS[i])
		var c := col("accent") if i == weapon else Color(0.12, 0.16, 0.26, 0.88)
		if not ready and i != weapon:
			c = Color(0.12, 0.16, 0.26, 0.55)
		add_button("weapon" + str(i), rect, NAMES[i] + "  •  " + str(int(COSTS[i])) + "g", c, Color.WHITE, 30.0)
		if float(cooldowns[i]) > 0.0:
			var frac := float(cooldowns[i]) / float(CDS[i])
			rr(Rect2(rect.position + Vector2(8, 56) * S, Vector2((rect.size.x - 16.0 * S) * frac, 9.0 * S)), col("accent2"), 4.0 * S)
		if i == weapon:
			rr(Rect2(rect.position + Vector2(0, -8) * S, Vector2(rect.size.x, 6.0 * S)), col("accent2"), 3.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#24365c"))
	draw_circle(c + Vector2(-r * 0.62, r * 0.55), r * 0.5, Color(0.3, 0.55, 0.35, 0.8))
	draw_circle(c + Vector2(r * 0.66, r * 0.6), r * 0.44, Color(0.3, 0.55, 0.35, 0.8))
	# twin towers + wall
	for side in [-1.0, 1.0]:
		var tx: float = c.x + side * r * 0.52
		rr(Rect2(tx - r * 0.2, c.y - r * 0.52, r * 0.4, r * 1.24), Color("#8d99ae"), r * 0.06, Color("#5c6a7d"), 3)
		for i in 3:
			rr(Rect2(tx - r * 0.2 + i * r * 0.14, c.y - r * 0.68, r * 0.1, r * 0.18), Color("#7d8aa0"), r * 0.03)
		rr(Rect2(tx - r * 0.07, c.y - r * 0.3, r * 0.14, r * 0.24), Color("#263238"), r * 0.06)
	rr(Rect2(c.x - r * 0.52, c.y - r * 0.3, r * 1.04, r * 1.02), Color("#9fb0c3"), r * 0.05, Color("#5c6a7d"), 3)
	for i in 5:
		rr(Rect2(c.x - r * 0.5 + i * r * 0.21, c.y - r * 0.46, r * 0.14, r * 0.18), Color("#7d8aa0"), r * 0.03)
	# arched gate
	rr(Rect2(c.x - r * 0.2, c.y + r * 0.06, r * 0.4, r * 0.66), Color("#5d3a17"), r * 0.16, Color("#3b2410"), 3)
	draw_line(c + Vector2(0, r * 0.1), c + Vector2(0, r * 0.7), Color(0, 0, 0, 0.35), r * 0.04)
	draw_circle(c + Vector2(-r * 0.07, r * 0.4), r * 0.045, Color("#cfd8dc"))
	draw_circle(c + Vector2(r * 0.07, r * 0.4), r * 0.045, Color("#cfd8dc"))
	# banner + arrows
	draw_line(c + Vector2(0, -r * 0.46), c + Vector2(0, -r * 0.92), Color("#4a3525"), r * 0.05)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.92), c + Vector2(r * 0.44, -r * 0.8), c + Vector2(0, -r * 0.66)]), col("accent"))
	draw_circle(c + Vector2(r * 0.15, -r * 0.79), r * 0.06, col("accent2"))
	for o in [Vector2(-0.86, -0.5), Vector2(-0.72, -0.18)]:
		var ap: Vector2 = c + o * r
		draw_line(ap, ap + Vector2(r * 0.3, r * 0.16), Color("#e8dcc0"), r * 0.045)
		draw_colored_polygon(PackedVector2Array([ap + Vector2(r * 0.3, r * 0.16), ap + Vector2(r * 0.18, r * 0.12), ap + Vector2(r * 0.24, r * 0.26)]), Color("#cfd8dc"))
	draw_circle(c + Vector2(r * 0.84, r * 0.34), r * 0.17, Color("#ff8a3d"))
	draw_circle(c + Vector2(r * 0.84, r * 0.28), r * 0.1, col("accent2"))
