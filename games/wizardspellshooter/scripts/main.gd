extends "res://scripts/framework.gd"
# Wizard Spell Shooter — draw rune gestures to cast spells at lane-advancing critters.

var enemies: Array = [] # {p, hp, maxhp, kind, lane, slow, wob, flash}
var projectiles: Array = [] # {p, v, target_idx...} fireballs home to a point
var bolts: Array = [] # lightning polylines {pts, t}
var trail: Array = [] # gesture points being drawn
var drawing: bool = false
var mana: float = 100.0
var hearts: int = 5
var shield: int = 0
var combo: int = 0
var combo_timer: float = 0.0
var wave: int = 0
var waves_total: int = 4
var to_spawn: int = 0
var spawn_timer: float = 0.0
var between_timer: float = 0.0
var boss_active: bool = false
var cast_flash: float = 0.0
var last_spell: String = ""

const LANES: int = 4

func config() -> Dictionary:
	return {
		"title": "Wizard Spell Shooter",
		"tagline": "Draw runes with your finger to blast the critter horde!",
		"howto": "Goblins, slimes and bats march down the lanes toward you. Draw a rune anywhere on screen to cast:\n\nSwipe UP = Fireball (20 mana)\nSwipe DOWN = Frost Nova, slows all (30)\nDraw a Z = Chain Lightning (35)\nDraw a CIRCLE = Ward shield + heal (40)\nTap a critter = Spark (5)\n\nMana refills over time. Chain quick knockouts for combo bonuses. Don't let critters reach you — a boss ogre appears every 3rd level!",
		"seed": 16686, "sfx_base": 520.0,
		"music_notes": [293.7, 349.2, 440.0, 587.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#1b1035"), "bg_bottom": Color("#3b1d5e"), "accent": Color("#9b5de5"), "accent2": Color("#ffd60a"), "panel": Color("#241447")},
		"over_demo": "The critters overran the tower steps. Sharpen those runes!",
	}

func lane_x(lane: int) -> float:
	return W * (0.16 + 0.227 * float(lane))

func field_top() -> float:
	return top_y() + 150.0 * S

func wizard_pos() -> Vector2:
	return Vector2(W * 0.5, H - 185.0 * S)

func game_start() -> void:
	enemies.clear()
	projectiles.clear()
	bolts.clear()
	trail.clear()
	drawing = false
	mana = 100.0
	hearts = 5
	shield = 0
	combo = 0
	combo_timer = 0.0
	wave = 0
	waves_total = 3 + level
	to_spawn = 0
	spawn_timer = 0.0
	between_timer = 1.2
	boss_active = false
	last_spell = ""
	set_hint("Draw runes: UP fire, DOWN frost, Z lightning, CIRCLE ward!")

func _start_wave() -> void:
	wave += 1
	boss_active = level % 3 == 0 and wave == waves_total
	if boss_active:
		to_spawn = 1
		set_hint("BOSS OGRE! Hit it with everything!")
		play_sfx("explode", 0.7)
	else:
		to_spawn = 5 + wave * 2 + level
		set_hint("Wave %d of %d" % [wave, waves_total])
	spawn_timer = 0.4

func _spawn_enemy() -> void:
	var kind := "goblin"
	var roll := rng.randf()
	if boss_active and to_spawn == 1:
		kind = "boss"
	elif roll < 0.3:
		kind = "slime"
	elif roll < 0.55:
		kind = "bat"
	var hp := 2
	var speed := 46.0
	match kind:
		"slime":
			hp = 4 + level / 2
			speed = 30.0
		"bat":
			hp = 1
			speed = 78.0
		"goblin":
			hp = 2 + (1 if level >= 4 else 0)
			speed = 52.0
		"boss":
			hp = 26 + level * 6
			speed = 20.0
	speed *= 1.0 + 0.07 * float(level - 1) + 0.04 * float(wave)
	var lane := rng.randi_range(0, LANES - 1)
	if kind == "boss":
		lane = 1
	enemies.append({
		"p": Vector2(lane_x(lane), field_top() - 30.0 * S),
		"hp": hp, "maxhp": hp, "kind": kind, "lane": lane,
		"speed": speed, "slow": 0.0, "wob": rng.randf_range(0.0, TAU), "flash": 0.0,
	})

func setup_demo() -> void:
	wave = 2
	to_spawn = 4
	mana = 72.0
	combo = 3
	combo_timer = 2.0
	var kinds := ["goblin", "slime", "bat", "goblin", "slime", "bat"]
	for i in kinds.size():
		var lane := i % LANES
		enemies.append({
			"p": Vector2(lane_x(lane), field_top() + (90.0 + 95.0 * float(i / LANES) + 40.0 * float(i % 2)) * S),
			"hp": 3, "maxhp": 4, "kind": kinds[i], "lane": lane,
			"speed": 50.0, "slow": 0.0, "wob": float(i) * 1.3, "flash": 0.0,
		})
	projectiles.append({"p": wizard_pos() + Vector2(60, -140) * S, "v": Vector2(90, -520) * S, "t": 0.0})
	# sample Z rune trail mid-screen
	var c := Vector2(W * 0.5, H * 0.52)
	trail = [c + Vector2(-120, -70) * S, c + Vector2(120, -70) * S, c + Vector2(-120, 80) * S, c + Vector2(120, 80) * S]
	drawing = true
	last_spell = "CHAIN LIGHTNING!"

# ---------- gesture recognition ----------
func _recognize(pts: Array) -> String:
	if pts.size() < 2:
		return "spark"
	var start: Vector2 = pts[0]
	var finish: Vector2 = pts[pts.size() - 1]
	var minp := start
	var maxp := start
	var path_len := 0.0
	for i in range(1, pts.size()):
		var p: Vector2 = pts[i]
		minp = Vector2(minf(minp.x, p.x), minf(minp.y, p.y))
		maxp = Vector2(maxf(maxp.x, p.x), maxf(maxp.y, p.y))
		path_len += p.distance_to(Vector2(pts[i - 1]))
	var bw := maxp.x - minp.x
	var bh := maxp.y - minp.y
	var disp := finish - start
	if path_len < 46.0 * S:
		return "spark"
	# Circle: closed-ish loop with big bbox both ways and long path.
	if bw > 85.0 * S and bh > 85.0 * S and start.distance_to(finish) < 0.45 * maxf(bw, bh) and path_len > 2.0 * maxf(bw, bh):
		return "ward"
	# Direction sequence from resampled segments.
	var dirs: Array = []
	var anchor := start
	for i in range(1, pts.size()):
		var p: Vector2 = pts[i]
		if anchor.distance_to(p) >= 42.0 * S:
			var d := (p - anchor).normalized()
			var code := 0 # 0=E 1=SE 2=S 3=SW 4=W 5=NW 6=N 7=NE
			var ang := atan2(d.y, d.x)
			code = int(round(ang / (PI / 4.0))) % 8
			if code < 0:
				code += 8
			if dirs.is_empty() or int(dirs[dirs.size() - 1]) != code:
				dirs.append(code)
			anchor = p
	# Z / zigzag: horizontal, diagonal-down-opposite, horizontal (either mirror),
	# or >=3 alternating horizontal direction reversals with downward drift.
	if dirs.size() >= 3:
		var a: int = dirs[0]
		var b: int = dirs[1]
		var c: int = dirs[2]
		if (a == 0 and b == 3 and c == 0) or (a == 4 and b == 1 and c == 4):
			return "lightning"
		if (a == 0 or a == 7 or a == 1) and (b == 3 or b == 2) and (c == 0 or c == 7 or c == 1):
			return "lightning"
		if (a == 4 or a == 5 or a == 3) and (b == 1 or b == 2) and (c == 4 or c == 5 or c == 3):
			return "lightning"
	var horiz_reversals := 0
	var last_h := 0
	for i in dirs.size():
		var code: int = dirs[i]
		var h := 0
		if code in [7, 0, 1]:
			h = 1
		elif code in [3, 4, 5]:
			h = -1
		if h != 0:
			if last_h != 0 and h != last_h:
				horiz_reversals += 1
			last_h = h
	if horiz_reversals >= 2 and bw > 90.0 * S:
		return "lightning"
	if disp.y < -62.0 * S and absf(disp.y) >= absf(disp.x) * 0.65:
		return "fire"
	if disp.y > 62.0 * S and absf(disp.y) >= absf(disp.x) * 0.65:
		return "frost"
	if absf(disp.x) > 80.0 * S:
		return "fire"
	return "spark"

func game_press(pos: Vector2) -> void:
	drawing = true
	trail = [pos]

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if not drawing:
		drawing = true
		trail = [pos]
		return
	if trail.is_empty() or pos.distance_to(Vector2(trail[trail.size() - 1])) > 10.0 * S:
		trail.append(pos)
		if trail.size() > 90:
			trail.pop_front()

func game_release(pos: Vector2) -> void:
	if drawing:
		trail.append(pos)
		_cast(_recognize(trail), pos)
	drawing = false
	trail.clear()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_UP, KEY_W:
			_cast("fire", wizard_pos())
		KEY_DOWN, KEY_S:
			_cast("frost", wizard_pos())
		KEY_Z, KEY_L:
			_cast("lightning", wizard_pos())
		KEY_C, KEY_O:
			_cast("ward", wizard_pos())

func _front_enemy() -> int:
	var best_i := -1
	var best_y := -1.0
	for i in enemies.size():
		var p: Vector2 = enemies[i]["p"]
		if p.y > best_y:
			best_y = p.y
			best_i = i
	return best_i

func _cast(spell: String, at: Vector2) -> void:
	var cost := 5.0
	match spell:
		"fire":
			cost = 20.0
		"frost":
			cost = 30.0
		"lightning":
			cost = 35.0
		"ward":
			cost = 40.0
	if mana < cost:
		set_hint("Not enough mana for that rune!")
		play_sfx("hit", 0.7)
		floater(wizard_pos() + Vector2(0, -110) * S, "LOW MANA", Color("#7fd4f7"))
		return
	if spell != "ward" and enemies.is_empty():
		set_hint("No critters to zap yet!")
		return
	mana -= cost
	cast_flash = 0.35
	match spell:
		"spark":
			last_spell = "SPARK!"
			play_sfx("shoot", 1.5)
			var idx := -1
			var bd := 150.0 * S
			for i in enemies.size():
				var d := at.distance_to(Vector2(enemies[i]["p"]))
				if d < bd:
					bd = d
					idx = i
			if idx < 0:
				idx = _front_enemy()
			if idx >= 0:
				_damage(idx, 1)
		"fire":
			last_spell = "FIREBALL!"
			play_sfx("shoot", 0.85)
			var idx := _front_enemy()
			var target: Vector2 = enemies[idx]["p"]
			var from := wizard_pos() + Vector2(46, -70) * S
			var dir := (target - from).normalized()
			projectiles.append({"p": from, "v": dir * 640.0 * S, "t": 0.0})
		"frost":
			last_spell = "FROST NOVA!"
			play_sfx("splash", 1.4)
			burst(wizard_pos() + Vector2(0, -60) * S, Color("#a8e6ff"), 26, 380.0)
			for i in range(enemies.size() - 1, -1, -1):
				enemies[i]["slow"] = 4.0
				_damage(i, 1)
		"lightning":
			last_spell = "CHAIN LIGHTNING!"
			play_sfx("explode", 1.7)
			var order: Array = []
			for i in enemies.size():
				order.append(i)
			order.sort_custom(func(a: int, b: int) -> bool:
				return Vector2(enemies[a]["p"]).y > Vector2(enemies[b]["p"]).y)
			var pts: Array = [wizard_pos() + Vector2(46, -80) * S]
			var hits: Array = []
			for j in mini(4, order.size()):
				hits.append(int(order[j]))
				pts.append(Vector2(enemies[int(order[j])]["p"]))
			bolts.append({"pts": pts, "t": 0.0})
			hits.sort()
			for j in range(hits.size() - 1, -1, -1):
				_damage(int(hits[j]), 3)
		"ward":
			last_spell = "WARD!"
			play_sfx("match", 1.2)
			if shield < 2:
				shield += 1
			elif hearts < 5:
				hearts += 1
				floater(wizard_pos() + Vector2(0, -130) * S, "+1 HEART", Color("#ff8fab"))
			burst(wizard_pos(), Color("#ffd60a"), 20, 260.0)

func _damage(idx: int, dmg: int) -> void:
	if idx < 0 or idx >= enemies.size():
		return
	var e: Dictionary = enemies[idx]
	e["hp"] = int(e["hp"]) - dmg
	e["flash"] = 0.15
	if int(e["hp"]) <= 0:
		var p: Vector2 = e["p"]
		var kind := str(e["kind"])
		enemies.remove_at(idx)
		combo += 1
		combo_timer = 3.0
		var base := 50
		match kind:
			"slime":
				base = 70
			"bat":
				base = 60
			"boss":
				base = 800
		var pts := base + maxi(0, combo - 1) * 15
		add_score(pts)
		floater(p, "+%d" % pts, Color("#ffd60a"))
		if combo >= 3:
			floater(p + Vector2(0, -44) * S, "COMBO x%d" % combo, Color("#ff9e00"))
		burst(p, Color("#c8a7ff") if kind != "boss" else Color("#ffd60a"), 30 if kind == "boss" else 16, 320.0)
		play_sfx("pop", 1.1)
		mana = minf(100.0, mana + 4.0)
	else:
		play_sfx("hit", 1.3)

func game_update(delta: float) -> void:
	mana = minf(100.0, mana + 10.0 * delta)
	cast_flash = maxf(0.0, cast_flash - delta)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
	# waves
	if to_spawn > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0 and enemies.size() < 14:
			_spawn_enemy()
			to_spawn -= 1
			spawn_timer = maxf(0.55, 1.5 - 0.09 * float(level) - 0.08 * float(wave))
	elif enemies.is_empty():
		if wave >= waves_total:
			add_score(hearts * 100)
			finish_game(true, "All %d waves repelled with %d hearts to spare!" % [waves_total, hearts], "Tower Saved!")
			return
		between_timer -= delta
		if between_timer <= 0.0:
			_start_wave()
			between_timer = 2.2
	# enemies advance
	var line_y := wizard_pos().y - 95.0 * S
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		e["wob"] = float(e["wob"]) + delta * 5.0
		e["flash"] = maxf(0.0, float(e["flash"]) - delta)
		e["slow"] = maxf(0.0, float(e["slow"]) - delta)
		var p: Vector2 = e["p"]
		var sp := float(e["speed"]) * S
		if float(e["slow"]) > 0.0:
			sp *= 0.35
		p.y += sp * delta
		if str(e["kind"]) == "bat":
			p.x = lane_x(int(e["lane"])) + sin(float(e["wob"])) * 34.0 * S
		e["p"] = p
		if p.y >= line_y:
			enemies.remove_at(i)
			if shield > 0:
				shield -= 1
				floater(wizard_pos() + Vector2(0, -130) * S, "WARD BLOCKED IT!", Color("#ffd60a"))
				play_sfx("bounce", 0.8)
				burst(p, Color("#ffd60a"), 18, 300.0)
			else:
				hearts -= 2 if str(e["kind"]) == "boss" else 1
				add_shake(9.0)
				combo = 0
				play_sfx("explode", 0.9)
				burst(p, Color("#ff6b6b"), 20, 320.0)
				floater(wizard_pos() + Vector2(0, -130) * S, "OUCH!", Color("#ff6b6b"))
				if hearts <= 0:
					finish_game(false, "The critters reached the wizard on wave %d." % wave)
					return
	# fireballs
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		pr["t"] = float(pr["t"]) + delta
		var p: Vector2 = pr["p"]
		# gentle homing to front enemy
		var idx := _front_enemy()
		var v: Vector2 = pr["v"]
		if idx >= 0:
			var want := (Vector2(enemies[idx]["p"]) - p).normalized() * 640.0 * S
			v = v.lerp(want, clampf(delta * 5.0, 0.0, 1.0))
			pr["v"] = v
		p += v * delta
		pr["p"] = p
		var hit := false
		for j in range(enemies.size() - 1, -1, -1):
			var ep: Vector2 = enemies[j]["p"]
			var rad := (64.0 if str(enemies[j]["kind"]) == "boss" else 40.0) * S
			if p.distance_to(ep) < rad:
				hit = true
				break
		if hit:
			projectiles.remove_at(i)
			burst(p, Color("#ff9e00"), 22, 340.0)
			play_sfx("explode", 1.25)
			add_shake(4.0)
			for j in range(enemies.size() - 1, -1, -1):
				if p.distance_to(Vector2(enemies[j]["p"])) < 105.0 * S:
					_damage(j, 3)
		elif float(pr["t"]) > 2.2 or p.y < -60.0:
			projectiles.remove_at(i)
	for i in range(bolts.size() - 1, -1, -1):
		bolts[i]["t"] = float(bolts[i]["t"]) + delta
		if float(bolts[i]["t"]) > 0.32:
			bolts.remove_at(i)

# ---------- drawing ----------
func _draw_critter(c: Vector2, r: float, kind: String, flash: float, slow: float, wob: float) -> void:
	var squash := 1.0 + 0.08 * sin(wob * 2.0)
	if kind == "slime":
		var body := Color("#2ee66b")
		if flash > 0.0:
			body = Color.WHITE
		var pts := PackedVector2Array()
		for i in 17:
			var a := PI * float(i) / 16.0
			pts.append(c + Vector2(cos(a) * r, -sin(a) * r * 0.95 * squash + r * 0.55))
		draw_colored_polygon(pts, body)
		draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.18, Color(1, 1, 1, 0.55))
		draw_circle(c + Vector2(-r * 0.3, r * 0.05), r * 0.11, Color("#12351f"))
		draw_circle(c + Vector2(r * 0.3, r * 0.05), r * 0.11, Color("#12351f"))
		draw_arc(c + Vector2(0, r * 0.18), r * 0.3, 0.15 * PI, 0.85 * PI, 12, Color("#12351f"), r * 0.08)
	elif kind == "bat":
		var flap := sin(wob * 3.2) * 0.45
		var wing := Color("#5a189a")
		if flash > 0.0:
			wing = Color.WHITE
		for sgn_i in [-1.0, 1.0]:
			var sgn: float = sgn_i
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(sgn * r * 0.3, 0),
				c + Vector2(sgn * r * 1.35, -r * (0.55 + flap)),
				c + Vector2(sgn * r * 0.95, r * 0.15),
				c + Vector2(sgn * r * 0.55, -r * 0.05),
			]), wing)
		draw_circle(c, r * 0.62, Color("#7b2cbf") if flash <= 0.0 else Color.WHITE)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.4, -r * 0.45), c + Vector2(-r * 0.55, -r * 0.95), c + Vector2(-r * 0.1, -r * 0.6)]), Color("#7b2cbf"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.4, -r * 0.45), c + Vector2(r * 0.55, -r * 0.95), c + Vector2(r * 0.1, -r * 0.6)]), Color("#7b2cbf"))
		draw_circle(c + Vector2(-r * 0.22, -r * 0.08), r * 0.13, Color("#ffd60a"))
		draw_circle(c + Vector2(r * 0.22, -r * 0.08), r * 0.13, Color("#ffd60a"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.14, r * 0.28), c + Vector2(-r * 0.02, r * 0.28), c + Vector2(-r * 0.08, r * 0.5)]), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.02, r * 0.28), c + Vector2(r * 0.14, r * 0.28), c + Vector2(r * 0.08, r * 0.5)]), Color.WHITE)
	else:
		# goblin / boss ogre
		var skin := Color("#57cc5e") if kind == "goblin" else Color("#8ac926")
		if flash > 0.0:
			skin = Color.WHITE
		var bob := sin(wob * 2.0) * r * 0.06
		var cc := c + Vector2(0, bob)
		# pointy ears
		for sgn_i in [-1.0, 1.0]:
			var sgn: float = sgn_i
			draw_colored_polygon(PackedVector2Array([
				cc + Vector2(sgn * r * 0.55, -r * 0.25),
				cc + Vector2(sgn * r * 1.25, -r * 0.62),
				cc + Vector2(sgn * r * 0.62, r * 0.12),
			]), skin.darkened(0.12))
		# tunic body
		draw_colored_polygon(PackedVector2Array([
			cc + Vector2(-r * 0.62, r * 1.0), cc + Vector2(-r * 0.45, r * 0.25),
			cc + Vector2(r * 0.45, r * 0.25), cc + Vector2(r * 0.62, r * 1.0),
		]), Color("#7f4f24") if kind == "goblin" else Color("#5e503f"))
		draw_circle(cc, r * 0.68, skin)
		if kind == "boss":
			draw_arc(cc + Vector2(0, -r * 0.42), r * 0.55, PI, TAU, 16, Color("#ffd60a"), r * 0.16)
			for k in 3:
				var sx := cc.x + (float(k) - 1.0) * r * 0.45
				draw_colored_polygon(PackedVector2Array([
					Vector2(sx - r * 0.13, cc.y - r * 0.82),
					Vector2(sx + r * 0.13, cc.y - r * 0.82),
					Vector2(sx, cc.y - r * 1.18),
				]), Color("#ffd60a"))
		draw_circle(cc + Vector2(-r * 0.26, -r * 0.08), r * 0.15, Color.WHITE)
		draw_circle(cc + Vector2(r * 0.26, -r * 0.08), r * 0.15, Color.WHITE)
		draw_circle(cc + Vector2(-r * 0.26, -r * 0.03), r * 0.075, Color("#1d3557"))
		draw_circle(cc + Vector2(r * 0.26, -r * 0.03), r * 0.075, Color("#1d3557"))
		draw_arc(cc + Vector2(0, r * 0.34), r * 0.3, 1.1 * PI, 1.9 * PI, 12, Color("#2d4a22"), r * 0.09)
		draw_circle(cc + Vector2(0, r * 0.14), r * 0.1, skin.darkened(0.18))
	if slow > 0.0:
		draw_arc(c, r * 1.12, 0, TAU, 28, Color("#a8e6ff", 0.85), 4.0 * S)
		text_center("❄", c + Vector2(r * 0.85, -r * 0.8), 30.0 * S, Color("#a8e6ff"), 60.0 * S)

func _draw_wizard(c: Vector2, r: float) -> void:
	# robe
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.72, r * 1.15), c + Vector2(-r * 0.42, -r * 0.1),
		c + Vector2(r * 0.42, -r * 0.1), c + Vector2(r * 0.72, r * 1.15),
	]), Color("#5a189a"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.2, r * 1.15), c + Vector2(0, -r * 0.05), c + Vector2(r * 0.2, r * 1.15),
	]), Color("#7b2cbf"))
	# beard + face
	draw_circle(c + Vector2(0, -r * 0.42), r * 0.44, Color("#ffd6b3"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.4, -r * 0.35), c + Vector2(r * 0.4, -r * 0.35), c + Vector2(0, r * 0.62),
	]), Color("#f1faee"))
	draw_circle(c + Vector2(-r * 0.16, -r * 0.5), r * 0.07, Color("#1d3557"))
	draw_circle(c + Vector2(r * 0.16, -r * 0.5), r * 0.07, Color("#1d3557"))
	# hat
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.42, -r * 0.72), c + Vector2(r * 0.42, -r * 0.72),
		c + Vector2(r * 0.18, -r * 1.85), c + Vector2(-r * 0.05, -r * 1.5),
	]), Color("#3c096c"))
	draw_circle(c + Vector2(r * 0.2, -r * 1.86), r * 0.13, Color("#ffd60a"))
	var brim := PackedVector2Array()
	for i in 21:
		var a := TAU * float(i) / 20.0
		brim.append(c + Vector2(cos(a) * r * 0.78, -r * 0.72 + sin(a) * r * 0.16))
	draw_colored_polygon(brim, Color("#5a189a"))
	text_center("★", c + Vector2(-r * 0.05, -r * 1.15), r * 0.42, Color("#ffd60a"), r)
	# staff with glowing orb
	var hand := c + Vector2(r * 0.62, r * 0.15)
	var orb := c + Vector2(r * 0.92, -r * 1.05)
	draw_line(c + Vector2(r * 0.78, r * 1.1), orb, Color("#7f4f24"), r * 0.11)
	draw_circle(hand, r * 0.16, Color("#ffd6b3"))
	var glow := 1.0 + cast_flash * 1.6 + 0.12 * sin(time * 5.0)
	draw_circle(orb, r * 0.34 * glow, Color(0.62, 0.36, 0.9, 0.35))
	draw_circle(orb, r * 0.22 * glow, Color("#c8a7ff"))
	draw_circle(orb + Vector2(-r * 0.07, -r * 0.07), r * 0.08, Color.WHITE)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_wizard(c + Vector2(-r * 0.12, r * 0.3), r * 0.62)
	_draw_critter(c + Vector2(r * 0.78, -r * 0.62), r * 0.3, "bat", 0.0, 0.0, 1.0)
	_draw_critter(c + Vector2(-r * 0.82, -r * 0.55), r * 0.3, "slime", 0.0, 0.0, 2.0)
	# Z rune sparkles
	var z := PackedVector2Array([c + Vector2(r * 0.35, -r * 0.95), c + Vector2(r * 0.85, -r * 0.95), c + Vector2(r * 0.35, -r * 0.45), c + Vector2(r * 0.85, -r * 0.45)])
	draw_polyline(z, Color("#ffd60a"), r * 0.09)

func game_draw() -> void:
	# lanes
	var top := field_top()
	var bot := wizard_pos().y - 60.0 * S
	for lane in LANES:
		var x := lane_x(lane)
		var lw := W * 0.2
		rr(Rect2(x - lw / 2.0, top - 40.0 * S, lw, bot - top + 40.0 * S), Color(1, 1, 1, 0.05 if lane % 2 == 0 else 0.09), 16.0 * S)
		for k in 6:
			var yy := top + fmod(float(k) * 150.0 * S + time * 26.0 * S, bot - top)
			draw_circle(Vector2(x, yy), 4.0 * S, Color(1, 1, 1, 0.14))
	# danger line
	draw_line(Vector2(margin(), bot + 34.0 * S), Vector2(W - margin(), bot + 34.0 * S), Color(1, 0.45, 0.45, 0.55 + 0.3 * sin(time * 4.0)), 4.0 * S)
	# enemies sorted by y
	var order: Array = []
	for i in enemies.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return Vector2(enemies[a]["p"]).y < Vector2(enemies[b]["p"]).y)
	for oi in order:
		var e: Dictionary = enemies[int(oi)]
		var p: Vector2 = e["p"]
		var kind := str(e["kind"])
		var r := 40.0 * S
		if kind == "boss":
			r = 74.0 * S
		elif kind == "bat":
			r = 34.0 * S
		# shadow
		draw_circle(p + Vector2(0, r * 0.95), r * 0.62, Color(0, 0, 0, 0.22))
		_draw_critter(p, r, kind, float(e["flash"]), float(e["slow"]), float(e["wob"]))
		# hp pips / bar
		if int(e["maxhp"]) > 1:
			var bw := r * 1.5
			rr(Rect2(p.x - bw / 2.0, p.y - r * 1.42, bw, 10.0 * S), Color(0, 0, 0, 0.45), 5.0 * S)
			rr(Rect2(p.x - bw / 2.0, p.y - r * 1.42, bw * clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0), 10.0 * S), Color("#ff6b6b"), 5.0 * S)
	# fireballs
	for pr in projectiles:
		var p: Vector2 = pr["p"]
		draw_circle(p, 30.0 * S, Color(1, 0.55, 0.1, 0.35))
		draw_circle(p, 19.0 * S, Color("#ff9e00"))
		draw_circle(p + Vector2(-5, -5) * S, 9.0 * S, Color("#ffe66d"))
	# lightning bolts (jagged)
	for b in bolts:
		var pts: Array = b["pts"]
		var jag := PackedVector2Array()
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var bb: Vector2 = pts[i + 1]
			jag.append(a)
			for k in range(1, 4):
				var mid := a.lerp(bb, float(k) / 4.0)
				mid += Vector2(rng.randf_range(-16.0, 16.0), rng.randf_range(-10.0, 10.0)) * S
				jag.append(mid)
		if pts.size() > 0:
			jag.append(Vector2(pts[pts.size() - 1]))
		if jag.size() >= 2:
			draw_polyline(jag, Color(1, 0.9, 0.3, 0.45), 11.0 * S)
			draw_polyline(jag, Color("#fff3b0"), 5.0 * S)
	# gesture trail
	if trail.size() >= 2:
		var tp := PackedVector2Array()
		for p in trail:
			tp.append(Vector2(p))
		draw_polyline(tp, Color(0.78, 0.65, 1.0, 0.4), 15.0 * S)
		draw_polyline(tp, Color("#e0c3fc"), 7.0 * S)
		draw_circle(tp[tp.size() - 1], 13.0 * S, Color("#ffd60a"))
	# wizard + ward ring
	var wp := wizard_pos()
	if shield > 0:
		draw_arc(wp + Vector2(0, -30) * S, 105.0 * S, 0, TAU, 40, Color(1, 0.84, 0.2, 0.65 + 0.25 * sin(time * 4.0)), 6.0 * S)
	_draw_wizard(wp, 72.0 * S)
	if last_spell != "" and cast_flash > 0.0:
		text_center(last_spell, Vector2(W * 0.5, top + 26.0 * S), 40.0 * S, Color("#ffd60a"), W - 80.0 * S)
	# HUD
	hud("SCORE %d" % score, "LV %d  WAVE %d/%d" % [level, maxi(wave, 1), waves_total])
	# rune guide strip under HUD
	var gy := top_y() + 68.0 * S
	var guides := [["↑", "FIRE 20", "#ff9e00"], ["↓", "FROST 30", "#a8e6ff"], ["Z", "BOLT 35", "#ffd60a"], ["○", "WARD 40", "#c8a7ff"]]
	var gw := (W - 2.0 * margin() - 24.0 * S) / 4.0
	for i in 4:
		var rect := Rect2(margin() + float(i) * (gw + 8.0 * S), gy, gw, 62.0 * S)
		var costs: Array = [20.0, 30.0, 35.0, 40.0]
		var afford: bool = mana >= float(costs[i])
		rr(rect, Color(0, 0, 0, 0.42 if afford else 0.62), 14.0 * S, Color(1, 1, 1, 0.3 if afford else 0.12), 1)
		text_center(str(guides[i][0]), Vector2(rect.get_center().x, rect.position.y + 24.0 * S), 32.0 * S, Color(str(guides[i][2])) if afford else Color(1, 1, 1, 0.35), gw)
		text_center(str(guides[i][1]), Vector2(rect.get_center().x, rect.position.y + 48.0 * S), 19.0 * S, Color.WHITE if afford else Color(1, 1, 1, 0.4), gw)
	# hearts + shield + combo (left), mana bar (bottom)
	var hearts_txt := ""
	for i in 5:
		hearts_txt += "♥" if i < hearts else "♡"
	text_left(hearts_txt, Vector2(margin(), H - 215.0 * S), 36.0 * S, Color("#ff8fab"))
	if shield > 0:
		text_left("WARD x%d" % shield, Vector2(margin(), H - 172.0 * S), 24.0 * S, Color("#ffd60a"))
	if combo >= 2:
		text_right("COMBO x%d" % combo, Vector2(W - margin(), H - 215.0 * S), 30.0 * S, Color("#ff9e00"))
	var mbar := Rect2(margin(), bottom_y() - 46.0 * S, W - 2.0 * margin(), 34.0 * S)
	rr(mbar, Color(0, 0, 0, 0.5), 17.0 * S, Color(1, 1, 1, 0.3), 1)
	rr(Rect2(mbar.position, Vector2(mbar.size.x * mana / 100.0, mbar.size.y)), Color("#4cc9f0"), 17.0 * S)
	text_center("MANA %d" % int(mana), mbar.get_center(), 23.0 * S, Color.WHITE, mbar.size.x)
