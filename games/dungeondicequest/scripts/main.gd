extends "res://scripts/framework.gd"
# Dungeon Dice Quest — roll, march the winding path, dice-battle monsters and the boss.

var tiles: Array = [] # {type, cleared} type: start/normal/monster/potion/treasure/trap/boss
var hero_idx: int = 0
var hero_hp: int = 14
var hero_max: int = 14
var potions: int = 1
var phase: String = "idle" # idle/rolling/moving/battle/battle_roll
var die_face: int = 3
var foe_die: int = 0
var roll_t: float = 0.0
var steps_left: int = 0
var step_t: float = 0.0
var message: String = ""
var monster_hp: int = 0
var monster_max: int = 0
var monster_str: int = 0
var monster_name: String = ""
var is_boss: bool = false
var ended: bool = false
var hero_hop: float = 0.0
var shake_foe: float = 0.0

const MONSTER_NAMES := ["Goblin", "Skeleton", "Slime", "Orc", "Dark Bat", "Cave Troll"]

func config() -> Dictionary:
	return {
		"title": "Dungeon Dice Quest",
		"tagline": "Roll the die, brave the dungeon, beat the boss!",
		"howto": "Tap ROLL (or press Space) and march along the winding path. Treasure gives gold, potions heal, traps sting.\n\nMonster tiles start a dice battle: tap ROLL to attack — your roll is your damage, then the monster rolls back. Use potions with the button or H key. Defeat the boss at the end to win!",
		"seed": 2525, "sfx_base": 360.0,
		"music_notes": [220.0, 261.6, 311.1, 261.6, 196.0, 220.0],
		"palette": {"bg_top": Color("#171126"), "bg_bottom": Color("#2e1f47"), "accent": Color("#e8871e"), "accent2": Color("#ffd60a"), "panel": Color("#2a1e45")},
	}

func path_cols() -> int:
	return 5

func board_rect() -> Rect2:
	var top := top_y() + 196.0 * S
	var h := bottom_y() - 330.0 * S - top
	return Rect2(margin(), top, W - 2.0 * margin(), h)

func tile_pos(i: int) -> Vector2:
	var br := board_rect()
	var cols := path_cols()
	var rows := int(ceil(float(tiles.size()) / float(cols)))
	var row := i / cols
	var col_in_row := i % cols
	var col := col_in_row if row % 2 == 0 else cols - 1 - col_in_row
	var cw := br.size.x / float(cols)
	var ch := br.size.y / float(maxi(rows, 1))
	# Bottom row is the start, path winds upward.
	return br.position + Vector2((float(col) + 0.5) * cw, br.size.y - (float(row) + 0.5) * ch)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_die(c + Vector2(-r * 0.42, r * 0.18), r * 0.62, 5, 0.0)
	_draw_hero(c + Vector2(r * 0.48, -r * 0.28), r / 95.0, 0.0)
	_draw_monster(c + Vector2(r * 0.52, r * 0.52), r / 110.0, true, 0.0)

func game_start() -> void:
	var count := 22 + mini(level, 6) * 2
	tiles.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 9000 + level * 613
	for i in count:
		var type := "normal"
		if i == 0:
			type = "start"
		elif i == count - 1:
			type = "boss"
		elif i == 2:
			type = "treasure"
		elif i == 4:
			type = "monster"
		else:
			var roll := r.randf()
			if roll < 0.30:
				type = "monster"
			elif roll < 0.44:
				type = "treasure"
			elif roll < 0.56:
				type = "potion"
			elif roll < 0.68:
				type = "trap"
		tiles.append({"type": type, "cleared": i == 0})
	hero_idx = 0
	hero_max = 14 + mini(level, 5)
	hero_hp = hero_max
	potions = 1
	phase = "idle"
	die_face = 3
	foe_die = 0
	steps_left = 0
	ended = false
	is_boss = false
	message = "The dungeon awaits, brave hero..."
	set_hint("Tap ROLL to march!")

func _roll_die() -> int:
	return rng.randi_range(1, 6)

func _start_roll() -> void:
	if ended or phase != "idle":
		return
	phase = "rolling"
	roll_t = 0.62
	play_sfx("bounce", 0.9)

func _start_battle_attack() -> void:
	if ended or phase != "battle":
		return
	phase = "battle_roll"
	roll_t = 0.62
	foe_die = 0
	play_sfx("shoot", 0.9)

func _use_potion() -> void:
	if ended or potions <= 0 or hero_hp >= hero_max:
		if potions <= 0:
			set_hint("No potions left!")
		return
	if phase == "rolling" or phase == "moving" or phase == "battle_roll":
		return
	potions -= 1
	var heal := mini(6, hero_max - hero_hp)
	hero_hp += heal
	play_sfx("match", 1.2)
	burst(tile_pos(hero_idx), Color("#7bf1a8"), 16, 200.0)
	floater(tile_pos(hero_idx) + Vector2(0, -60.0 * S), "+" + str(heal) + " HP", Color("#7bf1a8"))
	message = "You quaff a potion and recover " + str(heal) + " HP."

func game_button(id: String) -> bool:
	if id == "roll":
		if phase == "battle":
			_start_battle_attack()
		else:
			_start_roll()
		return true
	if id == "potion":
		_use_potion()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_SPACE or k == KEY_ENTER:
		if phase == "battle":
			_start_battle_attack()
		else:
			_start_roll()
	elif k == KEY_H or k == KEY_P:
		_use_potion()

func _begin_battle(boss: bool) -> void:
	is_boss = boss
	phase = "battle"
	foe_die = 0
	if boss:
		monster_name = "Dungeon Lord"
		monster_max = 16 + level * 4
		monster_str = 2 + mini(level, 4)
	else:
		monster_name = MONSTER_NAMES[rng.randi_range(0, MONSTER_NAMES.size() - 1)]
		monster_max = 6 + level * 2 + rng.randi_range(0, 4)
		monster_str = 1 + mini(level / 2, 3)
	monster_hp = monster_max
	message = monster_name + " blocks the way! Roll to attack!"
	play_sfx("hit", 0.7)
	add_shake(4.0)

func _resolve_tile() -> void:
	var tile: Dictionary = tiles[hero_idx]
	var type := str(tile["type"])
	if bool(tile["cleared"]) and type != "boss":
		phase = "idle"
		message = "The path is quiet here."
		return
	tile["cleared"] = true
	var p := tile_pos(hero_idx)
	match type:
		"normal":
			add_score(5)
			message = "You march onward. +5"
			phase = "idle"
		"start":
			phase = "idle"
		"treasure":
			var gold := rng.randi_range(40, 80) + level * 5
			add_score(gold)
			play_sfx("coin", 1.15)
			burst(p, col("accent2"), 20, 260.0)
			floater(p + Vector2(0, -54.0 * S), "+" + str(gold) + " gold", col("accent2"))
			message = "Treasure! +" + str(gold) + " gold."
			phase = "idle"
		"potion":
			potions += 1
			play_sfx("pop", 1.3)
			burst(p, Color("#ff8fab"), 14, 200.0)
			message = "Found a healing potion! (" + str(potions) + " carried)"
			phase = "idle"
		"trap":
			var dmg := rng.randi_range(1, 3) + mini(level / 2, 2)
			hero_hp -= dmg
			play_sfx("hit", 0.8)
			add_shake(6.0)
			burst(p, Color("#c0c8d4"), 14, 240.0)
			floater(p + Vector2(0, -54.0 * S), "-" + str(dmg) + " HP", Color("#ff8fab"))
			message = "Spike trap! You take " + str(dmg) + " damage."
			phase = "idle"
			_check_death()
		"monster":
			_begin_battle(false)
		"boss":
			_begin_battle(true)

func _check_death() -> bool:
	if hero_hp <= 0 and not ended:
		hero_hp = 0
		ended = true
		finish_game(false, "You fell on tile " + str(hero_idx + 1) + " of " + str(tiles.size()) + ". The dungeon keeps its gold... this time.", "Hero Fallen")
		return true
	return false

func _resolve_battle_roll() -> void:
	var dmg := die_face + (2 if die_face == 6 else 0)
	monster_hp -= dmg
	shake_foe = 0.35
	play_sfx("hit", 1.1)
	floater(Vector2(W * 0.72, board_rect().end.y + 60.0 * S), "-" + str(dmg), Color("#ffd166"))
	if die_face == 6:
		message = "Critical roll! You deal " + str(dmg) + " damage!"
	else:
		message = "You deal " + str(dmg) + " damage."
	if monster_hp <= 0:
		monster_hp = 0
		var reward := (300 + level * 60) if is_boss else (50 + level * 10)
		add_score(reward)
		play_sfx("coin", 1.3)
		burst(tile_pos(hero_idx), col("accent2"), 26, 320.0)
		if is_boss:
			ended = true
			var bonus := hero_hp * 15 + potions * 25
			add_score(bonus)
			finish_game(true, "The Dungeon Lord is defeated! Reward " + str(reward) + " + survival bonus " + str(bonus) + ".", "Dungeon Conquered!")
		else:
			message = monster_name + " defeated! +" + str(reward) + " gold."
			if rng.randf() < 0.3:
				potions += 1
				message += " It dropped a potion!"
			phase = "idle"
		return
	# Monster strikes back.
	foe_die = _roll_die()
	var foe_dmg := maxi(0, foe_die + monster_str - 3)
	hero_hp -= foe_dmg
	if foe_dmg > 0:
		play_sfx("explode", 1.4)
		add_shake(5.0)
		message += " " + monster_name + " rolls " + str(foe_die) + " and hits for " + str(foe_dmg) + "."
	else:
		play_sfx("bounce", 1.2)
		message += " " + monster_name + " rolls " + str(foe_die) + " — you dodge!"
	phase = "battle"
	_check_death()

func game_update(delta: float) -> void:
	hero_hop = maxf(0.0, hero_hop - delta * 3.0)
	shake_foe = maxf(0.0, shake_foe - delta)
	if ended:
		return
	match phase:
		"rolling", "battle_roll":
			roll_t -= delta
			if int(roll_t * 14.0) != int((roll_t + delta) * 14.0):
				die_face = _roll_die()
				play_sfx("click", rng.randf_range(0.9, 1.3))
			if roll_t <= 0.0:
				die_face = _roll_die()
				if phase == "battle_roll":
					_resolve_battle_roll()
				else:
					steps_left = die_face
					step_t = 0.0
					phase = "moving"
					message = "Rolled " + str(die_face) + "! Marching..."
					play_sfx("pop", 1.1)
		"moving":
			step_t -= delta
			if step_t <= 0.0:
				step_t = 0.30
				if steps_left > 0 and hero_idx < tiles.size() - 1:
					hero_idx += 1
					steps_left -= 1
					hero_hop = 1.0
					play_sfx("bounce", 1.25)
					if hero_idx >= tiles.size() - 1:
						steps_left = 0
				if steps_left <= 0:
					_resolve_tile()

func setup_demo() -> void:
	score = 420
	hero_idx = mini(11, tiles.size() - 3)
	hero_hp = hero_max - 4
	potions = 2
	die_face = 5
	phase = "idle"
	message = "A treasure glitters just ahead..."
	for i in hero_idx:
		tiles[i]["cleared"] = true

func _draw_die(c: Vector2, r: float, face: int, tilt: float) -> void:
	# r = half size
	var rect := Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	rr(rect.grow(4.0 * S), Color(0, 0, 0, 0.3), r * 0.34)
	rr(rect, Color("#f5f0e6"), r * 0.3, Color(0, 0, 0, 0.25), 2)
	rr(Rect2(rect.position + Vector2(r * 0.14, r * 0.12), Vector2(r * 1.1, r * 0.55)), Color(1, 1, 1, 0.65), r * 0.24)
	var o := r * 0.48
	var pips: Array = []
	match face:
		1: pips = [Vector2(0, 0)]
		2: pips = [Vector2(-o, -o), Vector2(o, o)]
		3: pips = [Vector2(-o, -o), Vector2(0, 0), Vector2(o, o)]
		4: pips = [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o)]
		5: pips = [Vector2(-o, -o), Vector2(o, -o), Vector2(0, 0), Vector2(-o, o), Vector2(o, o)]
		_: pips = [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, 0), Vector2(o, 0), Vector2(-o, o), Vector2(o, o)]
	for pip in pips:
		var pp: Vector2 = pip
		draw_circle(c + pp, r * 0.17, Color("#c0392b") if face == 1 else Color("#2b2135"))

func _draw_hero(c: Vector2, sc: float, hop: float) -> void:
	var p := c + Vector2(0, -sin(hop * PI) * 16.0 * sc)
	draw_circle(c + Vector2(0, 40.0 * sc), 30.0 * sc, Color(0, 0, 0, 0.3))
	# cape
	draw_colored_polygon(PackedVector2Array([p + Vector2(-24, -34) * sc, p + Vector2(-38, 38) * sc, p + Vector2(-6, 38) * sc]), Color("#c0392b"))
	# body armour
	rr(Rect2(p + Vector2(-24, -30) * sc, Vector2(48, 58) * sc), Color("#8fa3b8"), 14.0 * sc, Color(0, 0, 0, 0.3), 2)
	rr(Rect2(p + Vector2(-24, -30) * sc, Vector2(48, 20) * sc), Color("#c3d2e2"), 12.0 * sc)
	draw_circle(p + Vector2(0, 2) * sc, 9.0 * sc, col("accent2"))
	# shield
	draw_colored_polygon(PackedVector2Array([p + Vector2(20, -18) * sc, p + Vector2(48, -12) * sc, p + Vector2(44, 22) * sc, p + Vector2(30, 36) * sc, p + Vector2(18, 20) * sc]), Color("#2e6fb8"))
	draw_circle(p + Vector2(32, 4) * sc, 8.0 * sc, col("accent2"))
	# sword
	draw_line(p + Vector2(-26, -8) * sc, p + Vector2(-52, -44) * sc, Color("#e8eef5"), 7.0 * sc)
	draw_line(p + Vector2(-34, -24) * sc, p + Vector2(-22, -34) * sc, Color("#c9a227"), 6.0 * sc)
	# helmet + face
	draw_circle(p + Vector2(0, -52) * sc, 25.0 * sc, Color("#aebfd2"))
	rr(Rect2(p + Vector2(-25, -62) * sc, Vector2(50, 22) * sc), Color("#8fa3b8"), 10.0 * sc)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -78) * sc, p + Vector2(22, -92) * sc, p + Vector2(8, -66) * sc]), Color("#e63946"))
	for ex in [-9.0, 9.0]:
		draw_circle(p + Vector2(ex, -48) * sc, 4.5 * sc, Color("#16202e"))
	draw_arc(p + Vector2(0, -40) * sc, 8.0 * sc, 0.15 * PI, 0.85 * PI, 12, Color("#16202e"), 3.0 * sc)

func _draw_monster(c: Vector2, sc: float, boss: bool, shake_amt: float) -> void:
	var p := c + Vector2(sin(time * 40.0) * shake_amt * 10.0 * sc, sin(time * 2.4) * 4.0 * sc)
	var body := Color("#7a3b8f") if boss else Color("#3f9e63")
	draw_circle(c + Vector2(0, 44.0 * sc), 36.0 * sc, Color(0, 0, 0, 0.3))
	# horns
	for sgn in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([p + Vector2(sgn * 26, -44) * sc, p + Vector2(sgn * 52, -78) * sc, p + Vector2(sgn * 44, -30) * sc]), Color("#e8dcc0"))
	# body blob
	draw_circle(p, 46.0 * sc, body)
	draw_circle(p + Vector2(0, 26) * sc, 38.0 * sc, body.darkened(0.08))
	draw_circle(p + Vector2(0, 20) * sc, 24.0 * sc, body.lightened(0.25))
	# arms + claws
	for sgn in [-1.0, 1.0]:
		draw_line(p + Vector2(sgn * 40, 2) * sc, p + Vector2(sgn * 66, 26) * sc, body.darkened(0.15), 16.0 * sc)
		for claw in 3:
			draw_line(p + Vector2(sgn * 66, 26) * sc, p + Vector2(sgn * (76 + claw * 4), 38 + claw * 5) * sc, Color("#e8dcc0"), 4.0 * sc)
	# eyes (boss gets three, angry)
	var eye_offs: Array = [-18.0, 0.0, 18.0] if boss else [-17.0, 17.0]
	for ex in eye_offs:
		var e: float = ex
		var ey := -34.0 if (boss and e == 0.0) else -20.0
		draw_circle(p + Vector2(e, ey) * sc, 11.0 * sc, Color.WHITE)
		draw_circle(p + Vector2(e, ey + 2.0) * sc, 5.5 * sc, Color("#c0392b"))
		draw_line(p + Vector2(e - 11, ey - 16) * sc, p + Vector2(e + 9, ey - 8) * sc, Color("#16202e"), 5.0 * sc)
	# fanged mouth
	draw_arc(p + Vector2(0, 8) * sc, 22.0 * sc, 0.1 * PI, 0.9 * PI, 18, Color("#16202e"), 6.0 * sc)
	for fx in [-14.0, 0.0, 14.0]:
		draw_colored_polygon(PackedVector2Array([p + Vector2(fx - 5, 24) * sc, p + Vector2(fx + 5, 24) * sc, p + Vector2(fx, 38) * sc]), Color.WHITE)
	if boss:
		# crown
		draw_colored_polygon(PackedVector2Array([p + Vector2(-26, -52) * sc, p + Vector2(-26, -76) * sc, p + Vector2(-12, -60) * sc, p + Vector2(0, -80) * sc, p + Vector2(12, -60) * sc, p + Vector2(26, -76) * sc, p + Vector2(26, -52) * sc]), Color("#ffd60a"))

func _draw_tile_icon(c: Vector2, type: String, cleared: bool) -> void:
	var dim := 0.45 if cleared else 1.0
	match type:
		"start":
			text_center("START", c, 20.0 * S, Color(1, 1, 1, 0.8), 90.0 * S)
		"normal":
			draw_circle(c, 7.0 * S, Color(1, 1, 1, 0.35 * dim))
		"monster":
			draw_circle(c, 21.0 * S, Color(Color("#3f9e63"), dim))
			for ex in [-8.0, 8.0]:
				draw_circle(c + Vector2(ex, -4) * S, 5.0 * S, Color(1, 1, 1, dim))
				draw_circle(c + Vector2(ex, -3) * S, 2.6 * S, Color(Color("#c0392b"), dim))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(sgn * 14, -14) * S, c + Vector2(sgn * 26, -28) * S, c + Vector2(sgn * 22, -8) * S]), Color(Color("#e8dcc0"), dim))
			draw_arc(c + Vector2(0, 5) * S, 10.0 * S, 0.1 * PI, 0.9 * PI, 12, Color(0, 0, 0, 0.6 * dim), 3.5 * S)
		"treasure":
			rr(Rect2(c + Vector2(-24, -8) * S, Vector2(48, 28) * S), Color(Color("#7a4c2a"), dim), 6.0 * S)
			rr(Rect2(c + Vector2(-24, -20) * S, Vector2(48, 16) * S), Color(Color("#96663a"), dim), 7.0 * S)
			draw_circle(c + Vector2(0, -2) * S, 7.0 * S, Color(Color("#ffd60a"), dim))
			if not cleared:
				draw_arc(c, 32.0 * S * (1.0 + 0.06 * sin(time * 5.0)), 0, TAU, 24, Color(1, 0.84, 0.1, 0.5), 3.0 * S)
		"potion":
			draw_circle(c + Vector2(0, 8) * S, 17.0 * S, Color(Color("#ff5a7a"), dim))
			rr(Rect2(c + Vector2(-6, -22) * S, Vector2(12, 18) * S), Color(Color("#cfe8f5"), dim), 4.0 * S)
			rr(Rect2(c + Vector2(-8, -27) * S, Vector2(16, 8) * S), Color(Color("#c98a4b"), dim), 3.0 * S)
			draw_circle(c + Vector2(-6, 2) * S, 4.5 * S, Color(1, 1, 1, 0.7 * dim))
		"trap":
			for k in 3:
				var bx := c.x + (float(k) - 1.0) * 17.0 * S
				draw_colored_polygon(PackedVector2Array([Vector2(bx - 8.0 * S, c.y + 18.0 * S), Vector2(bx + 8.0 * S, c.y + 18.0 * S), Vector2(bx, c.y - 20.0 * S)]), Color(Color("#c0c8d4"), dim))
		"boss":
			draw_circle(c, 27.0 * S, Color(Color("#7a3b8f"), dim))
			for ex in [-11.0, 0.0, 11.0]:
				var ey := -14.0 if ex == 0.0 else -5.0
				draw_circle(c + Vector2(ex, ey) * S, 6.0 * S, Color(1, 1, 1, dim))
				draw_circle(c + Vector2(ex, ey + 1.0) * S, 3.0 * S, Color(Color("#c0392b"), dim))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -24) * S, c + Vector2(-16, -40) * S, c + Vector2(-7, -29) * S, c + Vector2(0, -43) * S, c + Vector2(7, -29) * S, c + Vector2(16, -40) * S, c + Vector2(16, -24) * S]), Color(Color("#ffd60a"), dim))
			if not cleared:
				draw_arc(c, 40.0 * S * (1.0 + 0.05 * sin(time * 4.0)), 0, TAU, 28, Color(0.85, 0.3, 1.0, 0.55), 3.5 * S)

func _draw_torch(p: Vector2, seed_off: float) -> void:
	draw_line(p, p + Vector2(0, 44) * S, Color("#6b4226"), 9.0 * S)
	rr(Rect2(p + Vector2(-11, -8) * S, Vector2(22, 16) * S), Color("#3d434c"), 5.0 * S)
	var flick := sin(time * 11.0 + seed_off) * 4.0 * S
	draw_circle(p + Vector2(flick * 0.4, -26) * S, 30.0 * S, Color(1, 0.62, 0.2, 0.16))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-13, -8) * S, p + Vector2(13, -8) * S, p + Vector2(flick, -46) * S]), Color("#ff8a3d"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -8) * S, p + Vector2(7, -8) * S, p + Vector2(flick * 0.7, -32) * S]), Color("#ffd60a"))

func game_draw() -> void:
	var br := board_rect()
	# Dungeon brick wall decor
	var r := RandomNumberGenerator.new()
	r.seed = 606
	for row in 14:
		for col_i in 6:
			var bx := float(col_i) * W / 6.0 + (W / 12.0 if row % 2 == 0 else 0.0)
			var by := float(row) * H / 14.0
			rr(Rect2(bx - W / 12.0 + 4.0 * S, by + 4.0 * S, W / 6.0 - 8.0 * S, H / 14.0 - 8.0 * S), Color(1, 1, 1, 0.045), 8.0 * S)
	_draw_torch(Vector2(margin() + 8.0 * S, top_y() + 210.0 * S), 0.0)
	_draw_torch(Vector2(W - margin() - 8.0 * S, top_y() + 210.0 * S), 2.4)
	_draw_torch(Vector2(margin() + 8.0 * S, br.end.y - 70.0 * S), 4.1)
	_draw_torch(Vector2(W - margin() - 8.0 * S, br.end.y - 70.0 * S), 1.2)
	# Board panel + path
	rr(br.grow(16.0 * S), Color(0, 0, 0, 0.32), 24.0 * S, Color(1, 1, 1, 0.16), 2)
	for i in range(tiles.size() - 1):
		draw_line(tile_pos(i), tile_pos(i + 1), Color(0.85, 0.72, 0.45, 0.4), 13.0 * S)
	var cols := path_cols()
	var rows := int(ceil(float(tiles.size()) / float(cols)))
	var tile_r := minf(br.size.x / float(cols), br.size.y / float(maxi(rows, 1))) * 0.44
	for i in tiles.size():
		var tile: Dictionary = tiles[i]
		var p := tile_pos(i)
		var type := str(tile["type"])
		var base := Color("#4a3a66")
		if type == "boss":
			base = Color("#5c2a72")
		elif type == "treasure":
			base = Color("#6b5522")
		elif bool(tile["cleared"]):
			base = Color("#382c50")
		draw_circle(p + Vector2(0, 5.0 * S), tile_r, Color(0, 0, 0, 0.3))
		draw_circle(p, tile_r, base)
		draw_arc(p, tile_r, 0, TAU, 30, Color(1, 1, 1, 0.28), 2.5 * S)
		draw_arc(p, tile_r * 0.78, 0, TAU, 26, Color(0, 0, 0, 0.18), 2.0 * S)
		_draw_tile_icon(p, type, bool(tile["cleared"]))
		if i == hero_idx:
			draw_arc(p, tile_r * 1.14 * (1.0 + 0.05 * sin(time * 6.0)), 0, TAU, 30, col("accent2"), 4.0 * S)
	# Hero token
	_draw_hero(tile_pos(hero_idx) + Vector2(0, -18.0 * S), S * 0.72, hero_hop)
	# Message / battle panel + die area (above the buttons)
	var btn_y := bottom_y() - 104.0 * S
	if phase == "battle" or phase == "battle_roll":
		var panel_rect := Rect2(margin(), br.end.y + 26.0 * S, W - 2.0 * margin(), btn_y - br.end.y - 40.0 * S)
		rr(panel_rect, Color(Color("#3a2456"), 0.96), 20.0 * S, Color("#e8871e"), 2)
		_draw_monster(Vector2(W * 0.78, panel_rect.get_center().y), S * 0.92, is_boss, shake_foe)
		text_left(monster_name.to_upper(), panel_rect.position + Vector2(24, 34) * S, 30.0 * S, Color.WHITE)
		var hp_bar := Rect2(panel_rect.position + Vector2(24, 54) * S, Vector2(310.0 * S, 22.0 * S))
		rr(hp_bar, Color(0, 0, 0, 0.45), 11.0 * S)
		rr(Rect2(hp_bar.position, Vector2(hp_bar.size.x * clampf(float(monster_hp) / float(maxi(monster_max, 1)), 0.0, 1.0), hp_bar.size.y)), Color("#e63946"), 11.0 * S)
		text_left("HP " + str(monster_hp) + "/" + str(monster_max), hp_bar.position + Vector2(330.0 * S, 11.0 * S), 25.0 * S, Color(1, 1, 1, 0.9))
		_draw_die(Vector2(W * 0.20, panel_rect.position.y + 128.0 * S), 38.0 * S, die_face, 0.0)
		text_center("you", Vector2(W * 0.20, panel_rect.position.y + 178.0 * S), 21.0 * S, Color(1, 1, 1, 0.75), 90.0 * S)
		if foe_die > 0:
			_draw_die(Vector2(W * 0.40, panel_rect.position.y + 128.0 * S), 30.0 * S, foe_die, 0.0)
			text_center("foe", Vector2(W * 0.40, panel_rect.position.y + 170.0 * S), 21.0 * S, Color(1, 1, 1, 0.75), 90.0 * S)
		draw_wrapped(message, W * 0.30, panel_rect.end.y - 30.0 * S, 24.0 * S, Color(1, 1, 1, 0.92), W * 0.52, 1.12)
	else:
		var msg_rect := Rect2(margin(), br.end.y + 26.0 * S, W - 2.0 * margin(), 74.0 * S)
		rr(msg_rect, Color(0, 0, 0, 0.42), 18.0 * S, Color(1, 1, 1, 0.2), 1)
		draw_wrapped(message, W / 2.0, msg_rect.get_center().y - 16.0 * S, 27.0 * S, Color.WHITE, msg_rect.size.x - 36.0 * S, 1.15)
		_draw_die(Vector2(W * 0.50, (msg_rect.end.y + btn_y) / 2.0), 44.0 * S, die_face, 0.0)
	# Buttons row
	var roll_label := "ATTACK!" if (phase == "battle" or phase == "battle_roll") else "ROLL"
	var can_roll: bool = phase == "idle" or phase == "battle"
	add_button("roll", Rect2(W * 0.36, btn_y, W - margin() - W * 0.36, 88.0 * S), roll_label, col("accent") if can_roll else Color(0.4, 0.38, 0.45), Color.WHITE, 38.0)
	add_button("potion", Rect2(margin(), btn_y, W * 0.30, 88.0 * S), "POTION x" + str(potions), Color("#c0396b") if potions > 0 else Color(0.4, 0.38, 0.45), Color.WHITE, 28.0)
	# HUD
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var hy := top_y() + 72.0 * S
	# Hero HP bar
	var hp_rect := Rect2(margin(), hy, 300.0 * S, 52.0 * S)
	rr(hp_rect, Color(0, 0, 0, 0.4), 16.0 * S, Color(1, 1, 1, 0.25), 1)
	var fill := clampf(float(hero_hp) / float(maxi(hero_max, 1)), 0.0, 1.0)
	rr(Rect2(hp_rect.position + Vector2(6, 6) * S, Vector2((hp_rect.size.x - 12.0 * S) * fill, hp_rect.size.y - 12.0 * S)), Color("#2ee66b") if fill > 0.35 else Color("#e63946"), 12.0 * S)
	text_center("HP  " + str(hero_hp) + "/" + str(hero_max), hp_rect.get_center(), 26.0 * S, Color.WHITE, hp_rect.size.x)
	chip(Rect2(W - margin() - 252.0 * S, hy, 252.0 * S, 52.0 * S), "TILE  " + str(hero_idx + 1) + "/" + str(tiles.size()), 25.0)
