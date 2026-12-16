extends "res://scripts/framework.gd"
# Math Tower Defense — monsters march down 3 lanes toward your castle.
# Pick a tower, solve the sum, and the tower fires. Wrong answers jam it!

var monsters: Array = [] # {id,lane,y,hp,maxhp,speed,wob}
var shots: Array = [] # {p,target_id}
var next_id: int = 1
var castle_hp: int = 10
var castle_max: int = 10
var wave: int = 1
var waves_total: int = 3
var to_spawn: int = 0
var spawn_timer: float = 0.0
var intermission: float = 0.0
var selected: int = 1
var jam: Array = [0.0, 0.0, 0.0]
var charge: Array = [0, 0, 0]
var question_text: String = ""
var answers: Array = []
var correct_idx: int = 0
var correct_value: int = 0
var picked: int = -1
var reveal_timer: float = 0.0
var kills: int = 0
var total_score: int = 0
var finished: bool = false
var banner: String = ""
var banner_timer: float = 0.0

const LANE_COLS := [Color("#ff6b6b"), Color("#ffd60a"), Color("#4ecdc4")]
const MON_COLS := [Color("#9b5de5"), Color("#00bbf9"), Color("#f15bb5"), Color("#00f5d4"), Color("#fee440")]

func config() -> Dictionary:
	return {
		"title": "Math Tower Defense",
		"tagline": "Solve sums to fire the towers. Protect the castle!",
		"howto": "Monsters march down three lanes toward your castle. Tap a tower (or its TOWER button) to aim it, then tap the correct answer to the sum — the tower fires at the front monster in its lane.\n\nA wrong answer jams that tower for a few seconds, so choose carefully! Every 3 correct answers charge a tower's POWER SHOT, which blasts for triple damage.\n\nSurvive every wave to win. If monsters smash through the castle wall, you lose castle hearts. Higher levels add multiplication and division, faster monsters and tougher armour.",
		"seed": 13151, "sfx_base": 392.0,
		"music_notes": [392.0, 493.9, 587.3, 783.99, 587.3, 493.9],
		"palette": {"bg_top": Color("#1d3557"), "bg_bottom": Color("#2a6f4e"), "accent": Color("#ffd60a"), "accent2": Color("#ff6b6b"), "panel": Color("#22355c")},
		"over_demo": "The monsters broke through the castle wall — sharpen those sums and defend again!",
	}

func lane_x(lane: int) -> float:
	return W * (0.5 + (float(lane) - 1.0) * 0.305)

func field_top() -> float:
	return top_y() + 128.0 * S

func wall_y() -> float:
	return top_y() + 572.0 * S

func draw_emblem(c: Vector2, r: float) -> void:
	# castle wall with three towers and a monster peeking over the top
	for i in 3:
		var tx := c.x + (float(i) - 1.0) * r * 0.62
		rr(Rect2(tx - r * 0.24, c.y - r * 0.55, r * 0.48, r * 1.25), Color("#8d99ae"), r * 0.08, Color("#5a6a82"), 3)
		for b in 3:
			rr(Rect2(tx - r * 0.24 + float(b) * r * 0.17, c.y - r * 0.72, r * 0.13, r * 0.2), Color("#8d99ae"), r * 0.03)
		draw_colored_polygon(PackedVector2Array([Vector2(tx, c.y - r * 1.05), Vector2(tx + r * 0.34, c.y - r * 0.92), Vector2(tx, c.y - r * 0.8)]), LANE_COLS[i])
		draw_line(Vector2(tx, c.y - r * 1.05), Vector2(tx, c.y - r * 0.7), Color.WHITE, r * 0.045)
		draw_circle(Vector2(tx, c.y - r * 0.18), r * 0.11, Color("#22355c"))
	rr(Rect2(c.x - r * 0.95, c.y + r * 0.42, r * 1.9, r * 0.34), Color("#6c7a90"), r * 0.06)
	text_center("7x8", Vector2(c.x, c.y + r * 0.59), r * 0.34, Color.WHITE, r * 1.2)
	_draw_monster(Vector2(c.x - r * 0.62, c.y - r * 0.95), r * 0.3, MON_COLS[0], 2, 2, 0.0)
	_draw_monster(Vector2(c.x + r * 0.66, c.y - r * 0.88), r * 0.26, MON_COLS[2], 1, 1, 2.0)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	monsters.clear()
	shots.clear()
	castle_max = 10
	castle_hp = castle_max
	wave = 1
	waves_total = mini(2 + level, 7)
	kills = 0
	selected = 1
	jam = [0.0, 0.0, 0.0]
	charge = [0, 0, 0]
	finished = false
	picked = -1
	_start_wave()
	_make_question()
	set_hint("Tap a tower, then solve the sum to fire!")

func _start_wave() -> void:
	to_spawn = 3 + wave * 2 + level
	spawn_timer = 0.6
	intermission = 0.0
	banner = "WAVE " + str(wave) + " / " + str(waves_total)
	banner_timer = 1.6

func setup_demo() -> void:
	total_score = 1250
	score = 1250
	castle_hp = 8
	wave = 2
	waves_total = 4
	kills = 9
	selected = 1
	jam = [0.0, 0.0, 2.0]
	charge = [1, 2, 0]
	to_spawn = 4
	monsters = [
		{"id": 1, "lane": 0, "y": field_top() + 150.0 * S, "hp": 2, "maxhp": 2, "speed": 30.0, "wob": 0.5},
		{"id": 2, "lane": 1, "y": field_top() + 265.0 * S, "hp": 1, "maxhp": 2, "speed": 34.0, "wob": 2.1},
		{"id": 3, "lane": 2, "y": field_top() + 95.0 * S, "hp": 3, "maxhp": 3, "speed": 26.0, "wob": 4.0},
		{"id": 4, "lane": 1, "y": field_top() + 60.0 * S, "hp": 1, "maxhp": 1, "speed": 38.0, "wob": 1.2},
	]
	next_id = 10
	shots = [{"p": Vector2(lane_x(1), wall_y() - 120.0 * S), "target_id": 2}]
	question_text = "7 x 8 = ?"
	correct_value = 56
	answers = [48, 56, 63]
	correct_idx = 1
	picked = -1
	banner = ""
	banner_timer = 0.0

func _spawn_monster() -> void:
	var lane := rng.randi_range(0, 2)
	var hp := 1
	var roll := rng.randf()
	if wave >= 2 and roll < 0.35:
		hp = 2
	if wave >= 3 and roll < 0.16:
		hp = 3
	var speed := (24.0 + float(level) * 4.0 + float(wave) * 4.0) * rng.randf_range(0.85, 1.2)
	monsters.append({"id": next_id, "lane": lane, "y": field_top() + 36.0 * S, "hp": hp, "maxhp": hp, "speed": speed, "wob": rng.randf() * TAU})
	next_id += 1

func _make_question() -> void:
	var ops: Array = ["+", "-"]
	if level >= 2:
		ops.append("x")
	if level >= 3:
		ops.append("÷")
	var op: String = ops[rng.randi_range(0, ops.size() - 1)]
	var a := 0
	var b := 0
	match op:
		"+":
			a = rng.randi_range(4, 18 + level * 12)
			b = rng.randi_range(3, 16 + level * 10)
			correct_value = a + b
		"-":
			a = rng.randi_range(12, 30 + level * 14)
			b = rng.randi_range(3, a - 2)
			correct_value = a - b
		"x":
			a = rng.randi_range(3, 6 + level)
			b = rng.randi_range(3, 9)
			correct_value = a * b
		"÷":
			b = rng.randi_range(3, 6 + level)
			correct_value = rng.randi_range(3, 9)
			a = b * correct_value
	question_text = str(a) + " " + op + " " + str(b) + " = ?"
	var wrongs: Array = []
	var cands := [correct_value + 1, correct_value - 1, correct_value + 2, correct_value - 2, correct_value + 10, correct_value - 10, correct_value + a, correct_value + rng.randi_range(3, 8)]
	cands.shuffle()
	for cand in cands:
		var v := int(cand)
		if v != correct_value and v >= 0 and not wrongs.has(v):
			wrongs.append(v)
		if wrongs.size() >= 2:
			break
	var extra := 3
	while wrongs.size() < 2:
		if not wrongs.has(correct_value + extra):
			wrongs.append(correct_value + extra)
		extra += 1
	answers = [correct_value, wrongs[0], wrongs[1]]
	answers.shuffle()
	correct_idx = answers.find(correct_value)
	picked = -1

func _front_monster(lane: int) -> Dictionary:
	var best_m: Dictionary = {}
	for m in monsters:
		if int(m["lane"]) == lane and (best_m.is_empty() or float(m["y"]) > float(best_m["y"])):
			best_m = m
	if best_m.is_empty():
		for m in monsters:
			if best_m.is_empty() or float(m["y"]) > float(best_m["y"]):
				best_m = m
	return best_m

func _answer(idx: int) -> void:
	if picked >= 0 or finished:
		return
	picked = idx
	reveal_timer = 0.5
	if idx == correct_idx:
		add_score(20)
		total_score = score
		charge[selected] = int(charge[selected]) + 1
		var target := _front_monster(selected)
		if not target.is_empty():
			var power := int(charge[selected]) >= 3
			if power:
				charge[selected] = 0
			shots.append({"p": Vector2(lane_x(selected), wall_y() - 58.0 * S), "target_id": int(target["id"]), "dmg": 3 if power else 1})
			play_sfx("shoot", 0.8 if power else 1.15)
			if power:
				floater(Vector2(lane_x(selected), wall_y() - 120.0 * S), "POWER SHOT!", col("accent"))
		else:
			play_sfx("pop")
			set_hint("No monsters in range — tower charged!")
	else:
		jam[selected] = 3.0
		charge[selected] = 0
		add_shake(6.0)
		play_sfx("hit", 0.75)
		set_hint("Wrong — it was " + str(correct_value) + ". Tower " + str(selected + 1) + " jammed!")

func _damage_monster(m: Dictionary, dmg: int) -> void:
	m["hp"] = int(m["hp"]) - dmg
	var pos := Vector2(lane_x(int(m["lane"])), float(m["y"]))
	if int(m["hp"]) <= 0:
		var gain := 50 + int(m["maxhp"]) * 25
		add_score(gain)
		total_score = score
		kills += 1
		burst(pos, MON_COLS[int(m["id"]) % MON_COLS.size()], 18, 300.0)
		floater(pos + Vector2(0, -40.0 * S), "+" + str(gain), col("accent"))
		play_sfx("pop", 1.2)
		monsters.erase(m)
	else:
		burst(pos, Color.WHITE, 6, 180.0)
		play_sfx("hit", 1.3)

func game_update(delta: float) -> void:
	if banner_timer > 0.0:
		banner_timer -= delta
	for i in 3:
		if float(jam[i]) > 0.0:
			jam[i] = maxf(0.0, float(jam[i]) - delta)
	if finished:
		return
	if picked >= 0:
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_make_question()
	if intermission > 0.0:
		intermission -= delta
		if intermission <= 0.0:
			wave += 1
			_start_wave()
	elif to_spawn > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			_spawn_monster()
			to_spawn -= 1
			spawn_timer = maxf(0.85, 2.1 - float(level) * 0.18 - float(wave) * 0.16)
	# monsters advance
	var breached: Array = []
	for m in monsters:
		m["y"] = float(m["y"]) + float(m["speed"]) * delta * S
		m["wob"] = float(m["wob"]) + delta * 5.0
		if float(m["y"]) >= wall_y() - 26.0 * S:
			breached.append(m)
	for m in breached:
		monsters.erase(m)
		var dmg := 2 if int(m["maxhp"]) >= 3 else 1
		castle_hp -= dmg
		add_shake(11.0)
		play_sfx("explode", 0.9)
		burst(Vector2(lane_x(int(m["lane"])), wall_y()), Color("#ff6b6b"), 22, 320.0)
		floater(Vector2(lane_x(int(m["lane"])), wall_y() - 70.0 * S), "-" + str(dmg) + " CASTLE!", Color("#ff6b6b"))
		if castle_hp <= 0:
			castle_hp = 0
			finished = true
			finish_game(false, "The monsters smashed through on wave " + str(wave) + " after " + str(kills) + " tower victories. Solve faster and keep every tower firing!", "Castle Fallen")
			return
	# shots home in
	var dead_shots: Array = []
	for sh in shots:
		var target: Dictionary = {}
		for m in monsters:
			if int(m["id"]) == int(sh["target_id"]):
				target = m
				break
		if target.is_empty():
			dead_shots.append(sh)
			continue
		var tp := Vector2(lane_x(int(target["lane"])), float(target["y"]))
		var p: Vector2 = sh["p"]
		var step := 620.0 * S * delta
		if p.distance_to(tp) <= step + 14.0 * S:
			dead_shots.append(sh)
			_damage_monster(target, int(sh.get("dmg", 1)))
		else:
			sh["p"] = p + (tp - p).normalized() * step
	for sh in dead_shots:
		shots.erase(sh)
	# wave cleared?
	if to_spawn == 0 and monsters.is_empty() and intermission <= 0.0 and not finished:
		if wave >= waves_total:
			finished = true
			var bonus := castle_hp * 50
			add_score(bonus)
			total_score = score
			finish_game(true, "All " + str(waves_total) + " waves repelled with " + str(castle_hp) + " castle hearts left (+" + str(bonus) + " bonus) and " + str(kills) + " monsters zapped. Brilliant defending!", "Castle Saved!")
		else:
			add_score(150)
			total_score = score
			intermission = 1.8
			banner = "WAVE CLEAR!  +150"
			banner_timer = 1.8
			play_sfx("match")

func game_button(id: String) -> bool:
	if id.begins_with("ans"):
		_answer(int(id.substr(3)))
		return true
	if id.begins_with("tower"):
		var t := int(id.substr(5))
		if float(jam[t]) > 0.0:
			set_hint("Tower " + str(t + 1) + " is jammed — pick another!")
			play_sfx("hit", 0.8)
		else:
			selected = t
			play_sfx("click", 1.2)
		return true
	return false

func game_press(pos: Vector2) -> void:
	for i in 3:
		if pos.distance_to(Vector2(lane_x(i), wall_y() - 30.0 * S)) < 78.0 * S:
			game_button("tower" + str(i))
			return

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_1:
			_answer(0)
		KEY_2:
			_answer(1)
		KEY_3:
			_answer(2)
		KEY_LEFT:
			game_button("tower" + str(maxi(0, selected - 1)))
		KEY_RIGHT:
			game_button("tower" + str(mini(2, selected + 1)))

func _draw_monster(c: Vector2, r: float, color: Color, hp: int, maxhp: int, wob: float) -> void:
	var squash := 1.0 + sin(wob) * 0.06
	# horns
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.62), c + Vector2(-r * 0.95, -r * 1.15), c + Vector2(-r * 0.25, -r * 0.85)]), Color("#ffe8c2"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.62, -r * 0.62), c + Vector2(r * 0.95, -r * 1.15), c + Vector2(r * 0.25, -r * 0.85)]), Color("#ffe8c2"))
	# body
	draw_circle(c + Vector2(0, r * 0.08), r * squash, color)
	draw_circle(c + Vector2(0, r * 0.34), r * 0.62, Color(color, 0.55).lightened(0.35))
	# feet
	draw_circle(c + Vector2(-r * 0.45, r * 0.95), r * 0.3, color.darkened(0.25))
	draw_circle(c + Vector2(r * 0.45, r * 0.95), r * 0.3, color.darkened(0.25))
	# eyes
	for sgn in [-1.0, 1.0]:
		var e := c + Vector2(sgn * r * 0.36, -r * 0.28)
		draw_circle(e, r * 0.27, Color.WHITE)
		draw_circle(e + Vector2(0, r * 0.1), r * 0.13, Color("#1d3557"))
		draw_circle(e + Vector2(r * 0.05, r * 0.02), r * 0.05, Color.WHITE)
	# toothy mouth
	draw_arc(c + Vector2(0, r * 0.18), r * 0.42, 0.25, PI - 0.25, 16, Color("#1d3557"), r * 0.09)
	for i in 3:
		var tx := c.x + (float(i) - 1.0) * r * 0.3
		draw_colored_polygon(PackedVector2Array([Vector2(tx - r * 0.09, c.y + r * 0.44), Vector2(tx + r * 0.09, c.y + r * 0.44), Vector2(tx, c.y + r * 0.68)]), Color.WHITE)
	# armour pips
	if maxhp > 1:
		for i in maxhp:
			var pip := c + Vector2((float(i) - float(maxhp - 1) / 2.0) * r * 0.42, -r * 1.32)
			draw_circle(pip, r * 0.16, Color("#ffd60a") if i < hp else Color(0, 0, 0, 0.35))

func _draw_tower(i: int) -> void:
	var cx := lane_x(i)
	var base := wall_y()
	var jammed := float(jam[i]) > 0.0
	if i == selected and not jammed:
		draw_circle(Vector2(cx, base - 34.0 * S), 74.0 * S, Color(LANE_COLS[i], 0.22 + 0.08 * sin(time * 5.0)))
		draw_arc(Vector2(cx, base - 34.0 * S), 74.0 * S, 0, TAU, 40, LANE_COLS[i], 4.0 * S)
	var stone := Color("#8d99ae") if not jammed else Color("#6e7684")
	rr(Rect2(cx - 44.0 * S, base - 92.0 * S, 88.0 * S, 96.0 * S), stone, 10.0 * S, Color("#54637a"), 3)
	for b in 3:
		rr(Rect2(cx - 44.0 * S + float(b) * 31.0 * S, base - 108.0 * S, 24.0 * S, 20.0 * S), stone, 4.0 * S)
	# cannon aimed up the lane
	draw_line(Vector2(cx, base - 84.0 * S), Vector2(cx, base - 132.0 * S), Color("#37474f"), 17.0 * S)
	draw_circle(Vector2(cx, base - 132.0 * S), 12.0 * S, Color("#263238"))
	# flag + window
	draw_line(Vector2(cx + 30.0 * S, base - 108.0 * S), Vector2(cx + 30.0 * S, base - 148.0 * S), Color.WHITE, 4.0 * S)
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 30.0 * S, base - 148.0 * S), Vector2(cx + 62.0 * S, base - 138.0 * S), Vector2(cx + 30.0 * S, base - 128.0 * S)]), LANE_COLS[i])
	rr(Rect2(cx - 13.0 * S, base - 58.0 * S, 26.0 * S, 34.0 * S), Color("#22355c"), 8.0 * S)
	# charge pips
	for p in 3:
		draw_circle(Vector2(cx + (float(p) - 1.0) * 24.0 * S, base + 22.0 * S), 8.0 * S, col("accent") if p < int(charge[i]) else Color(1, 1, 1, 0.3))
	if jammed:
		text_center("JAMMED", Vector2(cx, base - 168.0 * S), 26.0 * S, Color("#ff6b6b"), 170.0 * S)
		draw_line(Vector2(cx - 26.0 * S, base - 110.0 * S), Vector2(cx + 26.0 * S, base - 58.0 * S), Color("#ff6b6b"), 8.0 * S)
		draw_line(Vector2(cx + 26.0 * S, base - 110.0 * S), Vector2(cx - 26.0 * S, base - 58.0 * S), Color("#ff6b6b"), 8.0 * S)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 78.0 * S
	# castle hearts + wave chip
	chip(Rect2(margin(), y - 26.0 * S, 300.0 * S, 52.0 * S), "CASTLE  " + str(castle_hp) + " / " + str(castle_max), 26.0)
	var hbar := Rect2(margin() + 14.0 * S, y + 30.0 * S, 272.0 * S, 14.0 * S)
	rr(hbar, Color(0, 0, 0, 0.4), 7.0 * S)
	rr(Rect2(hbar.position, Vector2(hbar.size.x * clampf(float(castle_hp) / float(castle_max), 0.0, 1.0), hbar.size.y)), Color("#ff6b6b"), 7.0 * S)
	chip(Rect2(W - margin() - 270.0 * S, y - 26.0 * S, 270.0 * S, 52.0 * S), "WAVE " + str(wave) + "/" + str(waves_total) + "  LEFT " + str(to_spawn + monsters.size()), 25.0)
	# battlefield
	var ft := field_top()
	var field := Rect2(margin(), ft, W - 2.0 * margin(), wall_y() - ft + 44.0 * S)
	rr(field, Color("#2f7d4f"), 22.0 * S, Color(1, 1, 1, 0.25), 2)
	for lane in 3:
		var lx := lane_x(lane)
		rr(Rect2(lx - 72.0 * S, ft + 10.0 * S, 144.0 * S, wall_y() - ft - 16.0 * S), Color("#c9a86a"), 16.0 * S)
		rr(Rect2(lx - 72.0 * S, ft + 10.0 * S, 144.0 * S, 30.0 * S), Color(LANE_COLS[lane], 0.85), 14.0 * S)
		for d in 6:
			draw_circle(Vector2(lx, ft + (70.0 + float(d) * 72.0) * S), 6.0 * S, Color(0, 0, 0, 0.16))
	# castle wall
	rr(Rect2(margin(), wall_y() - 6.0 * S, W - 2.0 * margin(), 50.0 * S), Color("#6c7a90"), 10.0 * S)
	for i in 11:
		rr(Rect2(margin() + 12.0 * S + float(i) * 60.0 * S, wall_y() - 22.0 * S, 34.0 * S, 20.0 * S), Color("#7d8ca3"), 4.0 * S)
	# target marker on selected lane's front monster
	var target := _front_monster(selected)
	for m in monsters:
		var pos := Vector2(lane_x(int(m["lane"])), float(m["y"]))
		_draw_monster(pos, 40.0 * S, MON_COLS[int(m["id"]) % MON_COLS.size()], int(m["hp"]), int(m["maxhp"]), float(m["wob"]))
		if not target.is_empty() and int(m["id"]) == int(target["id"]) and float(jam[selected]) <= 0.0:
			draw_arc(pos, 56.0 * S + sin(time * 6.0) * 4.0 * S, 0, TAU, 36, col("accent"), 4.0 * S)
	for i in 3:
		_draw_tower(i)
	for sh in shots:
		var p: Vector2 = sh["p"]
		draw_circle(p, 13.0 * S, Color("#263238"))
		draw_circle(p + Vector2(-4, -4) * S, 5.0 * S, Color(1, 1, 1, 0.7))
	if banner_timer > 0.0 and banner != "":
		var ba := clampf(banner_timer / 0.5, 0.0, 1.0)
		rr(Rect2(W / 2.0 - 250.0 * S, ft + 150.0 * S, 500.0 * S, 76.0 * S), Color(0, 0, 0, 0.55 * ba), 20.0 * S)
		text_center(banner, Vector2(W / 2.0, ft + 188.0 * S), 42.0 * S, Color(1, 1, 1, ba), 480.0 * S)
	# question panel
	var qy := wall_y() + 76.0 * S
	var qpanel := Rect2(margin(), qy, W - 2.0 * margin(), 118.0 * S)
	rr(qpanel, Color(col("panel"), 0.97), 24.0 * S, LANE_COLS[selected], 3)
	text_center("TOWER " + str(selected + 1) + " — SOLVE TO FIRE!", Vector2(W / 2.0, qy + 30.0 * S), 25.0 * S, Color(1, 1, 1, 0.8), qpanel.size.x - 30.0 * S)
	text_center(question_text, Vector2(W / 2.0, qy + 82.0 * S), 58.0 * S, Color.WHITE, qpanel.size.x - 30.0 * S)
	# answers
	var ay := qy + 136.0 * S
	var gap := 18.0 * S
	var bw := (W - 2.0 * margin() - 2.0 * gap) / 3.0
	for i in 3:
		var btn_col: Color = [Color("#e74c3c"), Color("#3498db"), Color("#27ae60")][i]
		if picked >= 0:
			if i == correct_idx:
				btn_col = Color("#2ee66b")
			elif i == picked:
				btn_col = Color("#ff4757")
			else:
				btn_col = Color(btn_col, 0.45)
		var label := str(int(answers[i])) if i < answers.size() else "?"
		add_button("ans" + str(i), Rect2(margin() + float(i) * (bw + gap), ay, bw, 104.0 * S), label, btn_col, Color.WHITE, 50.0)
	# tower select row
	var ty := ay + 124.0 * S
	for i in 3:
		var jammed := float(jam[i]) > 0.0
		var label2 := ("JAM " + str(int(ceil(float(jam[i])))) + "s") if jammed else "TOWER " + str(i + 1)
		var c: Color = LANE_COLS[i] if i == selected and not jammed else (Color(0.35, 0.35, 0.4) if jammed else Color(1, 1, 1, 0.2))
		add_button("tower" + str(i), Rect2(margin() + float(i) * (bw + gap), ty, bw, 68.0 * S), label2, c, Color.WHITE, 27.0)
	text_center("3 correct in a tower = POWER SHOT (triple damage)", Vector2(W / 2.0, ty + 100.0 * S), 25.0 * S, Color(1, 1, 1, 0.75), W - 60.0 * S)
