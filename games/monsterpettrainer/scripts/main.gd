extends "res://scripts/framework.gd"
# Monster Pet Trainer — original pets, type triangle, catching, evolution,
# and 4 rival trainers. All species invented for this game.

var mode: String = "choose" # choose / home / battle
var team: Array = [] # {species, lvl, xp, hp, maxhp, energy, happy}
var active_idx: int = 0
var coins: int = 80
var berries: int = 3
var orbs: int = 3
var rival_idx: int = 0 # next rival to beat, 0..4
var enemy: Dictionary = {} # pet dict + {wild, rival_name}
var battle_msg: String = ""
var home_msg: String = ""
var guarding: bool = false
var focus_charge: bool = false
var lunge_t: float = 0.0
var enemy_flash: float = 0.0
var hero_flash: float = 0.0
var catch_anim: float = 0.0

# species: name, type, body color, accent color, shape
const SPECIES: Array = [
	{"names": ["Pyrox", "Pyrolynx", "Pyrovereign"], "type": "ember", "color": Color("#ff8a3d"), "accent": Color("#ffd166"), "shape": "fox"},
	{"names": ["Sproutle", "Bloomhorn", "Verdantitan"], "type": "leaf", "color": Color("#66bb6a"), "accent": Color("#aed581"), "shape": "sprout"},
	{"names": ["Driplet", "Tidefin", "Abyssalune"], "type": "splash", "color": Color("#4db6e2"), "accent": Color("#b3e5fc"), "shape": "fin"},
	{"names": ["Embercub", "Cinderpaw", "Magmane"], "type": "ember", "color": Color("#e57373"), "accent": Color("#ffcc80"), "shape": "cub"},
	{"names": ["Mossimp", "Thornimp", "Eldergrove"], "type": "leaf", "color": Color("#43a047"), "accent": Color("#dce775"), "shape": "imp"},
	{"names": ["Bubblit", "Coralisk", "Tsunamole"], "type": "splash", "color": Color("#7e8ce0"), "accent": Color("#f4a9c0"), "shape": "blob"},
]
const TYPE_COLORS: Dictionary = {"ember": Color("#ff7043"), "leaf": Color("#66bb6a"), "splash": Color("#42a5f5")}
const TYPE_MOVES: Dictionary = {"ember": "Ember Burst", "leaf": "Leaf Lash", "splash": "Splash Jet"}
const RIVALS: Array = [
	{"name": "Rival Fern", "color": Color("#66bb6a"), "team": [[4, 3]]},
	{"name": "Rival Splash", "color": Color("#42a5f5"), "team": [[5, 5], [2, 5]]},
	{"name": "Rival Blaze", "color": Color("#ff7043"), "team": [[3, 7], [0, 7]]},
	{"name": "Champion Nova", "color": Color("#ab47bc"), "team": [[1, 9], [2, 9], [0, 10]]},
]

func config() -> Dictionary:
	return {
		"title": "Monster Pet Trainer",
		"tagline": "Raise, evolve and battle your own original pets!",
		"howto": "Choose a starter pet, then Feed, Play and Train it at home to raise its level. At levels 5 and 9 it evolves into a bigger, stronger form!\n\nBattle wild pets to level up — weaken one, then throw an Orb to catch it for your team. Ember beats Leaf, Leaf beats Splash, Splash beats Ember.\n\nDefeat all 4 rival trainers to become champion!",
		"seed": 17575, "sfx_base": 466.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#3a2a6b"), "bg_bottom": Color("#6b3a7d"), "accent": Color("#ffb300"), "accent2": Color("#69f0ae"), "panel": Color("#2e2154")},
		"over_demo": "Champion Nova's team was too strong. Evolve first!",
	}

func _stage_of(lvl: int) -> int:
	if lvl >= 9:
		return 2
	if lvl >= 5:
		return 1
	return 0

func _pet_name(p: Dictionary) -> String:
	var sp: Dictionary = SPECIES[int(p["species"])]
	return str(sp["names"][_stage_of(int(p["lvl"]))])

func _pet_type(p: Dictionary) -> String:
	return str(SPECIES[int(p["species"])]["type"])

func _max_hp_for(lvl: int) -> int:
	return 26 + lvl * 6

func _make_pet(species: int, lvl: int) -> Dictionary:
	return {"species": species, "lvl": lvl, "xp": 0, "hp": _max_hp_for(lvl),
		"maxhp": _max_hp_for(lvl), "energy": 5, "happy": 3}

func _active() -> Dictionary:
	return team[active_idx]

func game_start() -> void:
	mode = "choose"
	team = []
	active_idx = 0
	coins = 80
	berries = 3
	orbs = 3
	rival_idx = 0
	enemy = {}
	home_msg = "Choose your very first pet!"
	set_hint("Tap a starter pet to begin your journey")

func _choose_starter(species: int) -> void:
	team = [_make_pet(species, 3)]
	active_idx = 0
	mode = "home"
	home_msg = _pet_name(_active()) + " joined you! Train, then battle wild pets."
	play_sfx("match", 1.2)
	burst(Vector2(W / 2.0, H * 0.42), col("accent"), 26, 300.0)
	set_hint("TRAIN to level up • WILD BATTLE to catch friends")

func _gain_xp(p: Dictionary, n: int) -> void:
	p["xp"] = int(p["xp"]) + n
	var need: int = 20 + int(p["lvl"]) * 8
	while int(p["xp"]) >= need:
		p["xp"] = int(p["xp"]) - need
		var old_stage: int = _stage_of(int(p["lvl"]))
		p["lvl"] = int(p["lvl"]) + 1
		p["maxhp"] = _max_hp_for(int(p["lvl"]))
		p["hp"] = mini(int(p["maxhp"]), int(p["hp"]) + 12)
		need = 20 + int(p["lvl"]) * 8
		if _stage_of(int(p["lvl"])) > old_stage:
			floater(Vector2(W / 2.0, H * 0.3), "EVOLVED into " + _pet_name(p) + "!", col("accent"))
			burst(Vector2(W / 2.0, H * 0.42), col("accent"), 40, 380.0)
			play_sfx("win", 1.15)
			home_msg = "Wow! Your pet evolved into " + _pet_name(p) + "!"
			add_score(150)
		else:
			floater(Vector2(W / 2.0, H * 0.32), _pet_name(p) + " Lv " + str(int(p["lvl"])) + "!", col("accent2"))
			play_sfx("match", 1.2)

func _type_mult(atk_type: String, def_type: String) -> float:
	if atk_type == def_type:
		return 1.0
	if (atk_type == "ember" and def_type == "leaf") or (atk_type == "leaf" and def_type == "splash") or (atk_type == "splash" and def_type == "ember"):
		return 1.6
	return 0.65

func _start_wild() -> void:
	var species: int = rng.randi_range(0, SPECIES.size() - 1)
	var lvl: int = maxi(2, int(_active()["lvl"]) + rng.randi_range(-1, 2))
	enemy = _make_pet(species, lvl)
	enemy["wild"] = true
	enemy["rival_name"] = ""
	enemy["rival_team"] = []
	mode = "battle"
	guarding = false
	focus_charge = false
	battle_msg = "A wild " + _pet_name(enemy) + " (Lv " + str(lvl) + ") appeared!"
	play_sfx("shoot", 0.9)

func _start_rival() -> void:
	if rival_idx >= RIVALS.size():
		return
	var rival: Dictionary = RIVALS[rival_idx]
	var rteam: Array = []
	for entry in rival["team"]:
		rteam.append(_make_pet(int(entry[0]), int(entry[1])))
	enemy = rteam[0]
	enemy["wild"] = false
	enemy["rival_name"] = str(rival["name"])
	enemy["rival_team"] = rteam.slice(1)
	mode = "battle"
	guarding = false
	focus_charge = false
	battle_msg = str(rival["name"]) + " sent out " + _pet_name(enemy) + "!"
	play_sfx("shoot", 0.7)
	add_shake(3.0)

func _damage(attacker: Dictionary, defender: Dictionary, move_kind: String) -> int:
	var base: float = 6.0 + float(int(attacker["lvl"])) * 1.7
	if move_kind == "type":
		base *= 1.25
		base *= _type_mult(_pet_type(attacker), _pet_type(defender))
	elif move_kind == "jab":
		base *= 0.85
	return maxi(1, int(round(base * rng.randf_range(0.85, 1.15))))

func _battle_move(move: String) -> void:
	if enemy.is_empty():
		return
	var me: Dictionary = _active()
	guarding = false
	if move == "orb":
		if not bool(enemy["wild"]):
			set_hint("You cannot catch a rival's pet!")
			play_sfx("bounce", 0.8)
			return
		if orbs <= 0:
			set_hint("No orbs! Buy more at home (30 coins)")
			play_sfx("bounce", 0.8)
			return
		orbs -= 1
		catch_anim = 0.8
		var frac: float = float(int(enemy["hp"])) / float(int(enemy["maxhp"]))
		var chance: float = clampf(0.85 - frac * 0.65, 0.15, 0.8)
		play_sfx("pop", 1.3)
		if rng.randf() < chance:
			burst(Vector2(W * 0.72, H * 0.36), col("accent"), 30, 320.0)
			play_sfx("match", 1.3)
			if team.size() < 4:
				var caught: Dictionary = _make_pet(int(enemy["species"]), int(enemy["lvl"]))
				caught["hp"] = maxi(1, int(enemy["hp"]))
				team.append(caught)
				home_msg = "Caught " + _pet_name(caught) + "! It joined your team."
				add_score(120)
			else:
				coins += 60
				home_msg = "Team full, so " + _pet_name(enemy) + " was released for 60 coins."
			enemy = {}
			mode = "home"
			_gain_xp(me, 8)
			return
		battle_msg = "Oh no — it broke free of the orb!"
		_enemy_turn()
		return
	if move == "flee":
		if not bool(enemy["wild"]):
			set_hint("No fleeing a rival battle!")
			play_sfx("bounce", 0.8)
			return
		enemy = {}
		mode = "home"
		home_msg = "You scampered away safely."
		play_sfx("pop", 0.8)
		return
	if move == "focus":
		focus_charge = true
		guarding = true
		var heal: int = mini(int(me["maxhp"]) - int(me["hp"]), 5 + int(me["lvl"]))
		me["hp"] = int(me["hp"]) + heal
		battle_msg = _pet_name(me) + " focuses (+heal " + str(heal) + "). Next hit is boosted!"
		floater(Vector2(W * 0.28, H * 0.42), "+" + str(heal), Color("#69f0ae"))
		play_sfx("splash", 1.1)
	else:
		var dmg: int = _damage(me, enemy, move)
		if focus_charge:
			dmg = int(float(dmg) * 1.6)
			focus_charge = false
			battle_msg = "Focused strike! "
		else:
			battle_msg = ""
		var mult: float = _type_mult(_pet_type(me), _pet_type(enemy)) if move == "type" else 1.0
		enemy["hp"] = int(enemy["hp"]) - dmg
		enemy_flash = 0.35
		lunge_t = 0.35
		floater(Vector2(W * 0.72, H * 0.3), "-" + str(dmg), Color("#ffd166"))
		burst(Vector2(W * 0.72, H * 0.38), Color(TYPE_COLORS[_pet_type(me)]), 16, 260.0)
		play_sfx("hit")
		var move_name: String = str(TYPE_MOVES[_pet_type(me)]) if move == "type" else "Quick Jab"
		battle_msg += move_name + " hits for " + str(dmg) + "!"
		if mult > 1.0:
			battle_msg += " Super effective!"
		elif mult < 1.0:
			battle_msg += " Not very effective..."
		if int(enemy["hp"]) <= 0:
			_enemy_fainted()
			return
	_enemy_turn()

func _enemy_turn() -> void:
	if enemy.is_empty():
		return
	var me: Dictionary = _active()
	var use_type: bool = rng.randf() < 0.6
	var dmg: int = _damage(enemy, me, "type" if use_type else "jab")
	if guarding:
		dmg = maxi(1, dmg / 2)
	me["hp"] = int(me["hp"]) - dmg
	hero_flash = 0.35
	floater(Vector2(W * 0.28, H * 0.42), "-" + str(dmg), Color("#ff6b6b"))
	burst(Vector2(W * 0.28, H * 0.5), Color("#ff6b6b"), 10, 200.0)
	play_sfx("hit", 0.7)
	add_shake(3.0)
	battle_msg += " " + _pet_name(enemy) + " hits back for " + str(dmg) + "."
	if int(me["hp"]) <= 0:
		me["hp"] = 0
		# switch to next healthy pet
		var next_idx: int = -1
		for i in team.size():
			if int(team[i]["hp"]) > 0:
				next_idx = i
				break
		if next_idx >= 0:
			active_idx = next_idx
			battle_msg = _pet_name(me) + " fainted! Go, " + _pet_name(_active()) + "!"
			play_sfx("pop", 1.1)
		else:
			if bool(enemy["wild"]):
				enemy = {}
				mode = "home"
				for p in team:
					p["hp"] = maxi(1, int(p["maxhp"]) / 3)
					p["energy"] = 3
				home_msg = "Your team fainted... a kind ranger patched them up."
				play_sfx("lose", 0.9)
			else:
				finish_game(false, str(enemy["rival_name"]) + " won this time. Train, catch friends, and use type advantages!")

func _enemy_fainted() -> void:
	var me: Dictionary = _active()
	burst(Vector2(W * 0.72, H * 0.38), col("accent2"), 28, 340.0)
	play_sfx("explode", 1.2)
	var xp_gain: int = 14 + int(enemy["lvl"]) * 4
	if bool(enemy["wild"]):
		var loot: int = rng.randi_range(12, 30)
		coins += loot
		if rng.randf() < 0.4:
			berries += 1
		home_msg = "Wild " + _pet_name(enemy) + " fainted! +" + str(loot) + " coins."
		add_score(60)
		enemy = {}
		mode = "home"
		_gain_xp(me, xp_gain)
		return
	# rival pet down — maybe another follows
	var rest: Array = enemy["rival_team"]
	var rname: String = str(enemy["rival_name"])
	_gain_xp(me, xp_gain)
	if not rest.is_empty():
		enemy = rest[0]
		enemy["wild"] = false
		enemy["rival_name"] = rname
		enemy["rival_team"] = rest.slice(1)
		battle_msg = rname + " sends out " + _pet_name(enemy) + "!"
		play_sfx("pop", 1.0)
		return
	enemy = {}
	mode = "home"
	rival_idx += 1
	var prize: int = 90 + rival_idx * 60
	coins += prize
	orbs += 1
	berries += 2
	add_score(250)
	home_msg = "You beat " + rname + "! +" + str(prize) + " coins, +1 orb, +2 berries."
	play_sfx("win", 1.1)
	if rival_idx >= RIVALS.size():
		add_score(1000)
		finish_game(true, "All 4 rivals defeated! Your team of " + str(team.size()) + " pets are regional champions.", "Pet Champion!")

func game_update(delta: float) -> void:
	lunge_t = maxf(0.0, lunge_t - delta)
	enemy_flash = maxf(0.0, enemy_flash - delta)
	hero_flash = maxf(0.0, hero_flash - delta)
	catch_anim = maxf(0.0, catch_anim - delta)

func game_press(pos: Vector2) -> void:
	if mode == "choose":
		for i in 3:
			var rect: Rect2 = _starter_rect(i)
			if rect.has_point(pos):
				_choose_starter(i)
				return
	elif mode == "home":
		for i in team.size():
			if _team_rect(i).has_point(pos) and int(team[i]["hp"]) > 0:
				active_idx = i
				home_msg = _pet_name(_active()) + " is now your active pet."
				play_sfx("pop", 1.1)
				return

func _starter_rect(i: int) -> Rect2:
	var w: float = W - 2.0 * margin()
	var cw: float = (w - 2.0 * 16.0 * S) / 3.0
	return Rect2(margin() + float(i) * (cw + 16.0 * S), H * 0.3, cw, 340.0 * S)

func _team_rect(i: int) -> Rect2:
	var w: float = W - 2.0 * margin()
	var cw: float = (w - 3.0 * 12.0 * S) / 4.0
	return Rect2(margin() + float(i) * (cw + 12.0 * S), top_y() + 128.0 * S, cw, 128.0 * S)

func game_button(id: String) -> bool:
	if mode == "battle" and id.begins_with("move_"):
		_battle_move(id.trim_prefix("move_"))
		return true
	if mode != "home":
		return false
	var me: Dictionary = _active()
	match id:
		"feed":
			if berries <= 0:
				set_hint("No berries! Win battles or buy (15 coins)")
				play_sfx("bounce", 0.8)
			else:
				berries -= 1
				me["hp"] = mini(int(me["maxhp"]), int(me["hp"]) + 16)
				me["happy"] = mini(5, int(me["happy"]) + 1)
				home_msg = _pet_name(me) + " munches happily. +16 HP, +♥"
				floater(Vector2(W / 2.0, H * 0.4), "♥", Color("#ff8fab"))
				play_sfx("pop", 1.3)
			return true
		"play":
			me["happy"] = mini(5, int(me["happy"]) + 1)
			me["energy"] = mini(5, int(me["energy"]) + 1)
			_gain_xp(me, 4)
			home_msg = "Playtime! " + _pet_name(me) + " is bouncy and bright-eyed."
			burst(Vector2(W / 2.0, H * 0.44), Color("#ff8fab"), 14, 220.0)
			play_sfx("bounce", 1.3)
			return true
		"train":
			if int(me["energy"]) <= 0:
				set_hint("Too tired to train — REST first")
				play_sfx("bounce", 0.8)
			else:
				me["energy"] = int(me["energy"]) - 1
				var xp_gain: int = 10 + int(me["happy"]) * 2
				home_msg = "Training session done! +" + str(xp_gain) + " XP."
				burst(Vector2(W / 2.0, H * 0.44), col("accent"), 18, 260.0)
				play_sfx("shoot", 1.1)
				add_score(10)
				_gain_xp(me, xp_gain)
			return true
		"rest":
			me["energy"] = 5
			me["hp"] = mini(int(me["maxhp"]), int(me["hp"]) + 10)
			home_msg = "A cosy nap. Energy full, +10 HP."
			play_sfx("splash", 0.9)
			return true
		"heal_all":
			if coins >= 40:
				coins -= 40
				for p in team:
					p["hp"] = int(p["maxhp"])
					p["energy"] = 5
				home_msg = "Pet centre visit: whole team restored!"
				play_sfx("match")
			else:
				set_hint("Team heal costs 40 coins")
				play_sfx("bounce", 0.8)
			return true
		"buy_orb":
			if coins >= 30:
				coins -= 30
				orbs += 1
				home_msg = "Bought a capture orb. Orbs: " + str(orbs)
				play_sfx("coin")
			else:
				set_hint("An orb costs 30 coins")
				play_sfx("bounce", 0.8)
			return true
		"buy_berry":
			if coins >= 15:
				coins -= 15
				berries += 1
				home_msg = "Bought a berry. Berries: " + str(berries)
				play_sfx("coin")
			else:
				set_hint("A berry costs 15 coins")
				play_sfx("bounce", 0.8)
			return true
		"wild":
			if int(me["hp"]) <= 0:
				set_hint("Active pet fainted — heal or tap a teammate")
				play_sfx("bounce", 0.8)
			else:
				_start_wild()
			return true
		"rival":
			if int(me["hp"]) <= 0:
				set_hint("Active pet fainted — heal or tap a teammate")
				play_sfx("bounce", 0.8)
			else:
				_start_rival()
			return true
	return false

func setup_demo() -> void:
	score = 980
	team = [_make_pet(0, 6), _make_pet(2, 5), _make_pet(4, 4)]
	team[0]["hp"] = int(float(int(team[0]["maxhp"])) * 0.78)
	team[0]["happy"] = 5
	active_idx = 0
	coins = 214
	berries = 4
	orbs = 3
	rival_idx = 1
	_start_rival()
	enemy["hp"] = int(float(int(enemy["maxhp"])) * 0.55)
	battle_msg = "Pyrolynx vs Bubblit — Splash beats Ember, careful!"

func draw_emblem(c: Vector2, r: float) -> void:
	# three starter pets around a capture orb
	var demo := _make_pet(0, 6)
	_draw_pet(demo, c + Vector2(-r * 0.52, r * 0.28), r * 0.52, 1.0, false)
	demo = _make_pet(1, 3)
	_draw_pet(demo, c + Vector2(r * 0.58, r * 0.42), r * 0.44, -1.0, false)
	demo = _make_pet(2, 3)
	_draw_pet(demo, c + Vector2(r * 0.12, -r * 0.52), r * 0.44, 1.0, false)
	# orb
	var op: Vector2 = c + Vector2(-r * 0.68, -r * 0.68)
	draw_circle(op, r * 0.3, Color("#eceff1"))
	draw_arc(op, r * 0.3, PI, TAU, 24, Color("#7b1fa2"), r * 0.3)
	draw_line(op + Vector2(-r * 0.3, 0), op + Vector2(r * 0.3, 0), Color("#37474f"), r * 0.07)
	draw_circle(op, r * 0.1, Color.WHITE)
	draw_arc(op, r * 0.1, 0, TAU, 20, Color("#37474f"), r * 0.04)

func _draw_pet(p: Dictionary, center: Vector2, r: float, facing: float, flash: bool) -> void:
	var sp: Dictionary = SPECIES[int(p["species"])]
	var stage: int = _stage_of(int(p["lvl"]))
	var body: Color = Color(sp["color"]) if not flash else Color("#ffcdd2")
	var accent_c: Color = sp["accent"]
	var bob: float = sin(time * 4.2 + center.x * 0.02) * r * 0.05
	var c: Vector2 = center + Vector2(0, bob)
	var grow: float = 1.0 + float(stage) * 0.14
	r *= grow
	draw_circle(center + Vector2(0, r * 0.92), r * 0.78, Color(0, 0, 0, 0.25))
	var shape: String = str(sp["shape"])
	# tail by type
	var ptype: String = str(sp["type"])
	var tail_base: Vector2 = c + Vector2(-facing * r * 0.78, r * 0.35)
	if ptype == "ember":
		var flick: float = 1.0 + 0.18 * sin(time * 9.0 + center.y)
		draw_circle(tail_base + Vector2(-facing * r * 0.3, -r * 0.28), r * 0.34 * flick, Color("#ff7043"))
		draw_circle(tail_base + Vector2(-facing * r * 0.3, -r * 0.34), r * 0.2 * flick, Color("#ffd60a"))
	elif ptype == "leaf":
		draw_colored_polygon(PackedVector2Array([tail_base, tail_base + Vector2(-facing * r * 0.72, -r * 0.55), tail_base + Vector2(-facing * r * 0.15, -r * 0.62)]), Color("#43a047"))
		draw_line(tail_base, tail_base + Vector2(-facing * r * 0.45, -r * 0.5), Color("#2e7d32"), r * 0.07)
	else:
		draw_colored_polygon(PackedVector2Array([tail_base, tail_base + Vector2(-facing * r * 0.75, -r * 0.5), tail_base + Vector2(-facing * r * 0.6, r * 0.28)]), Color("#42a5f5"))
		draw_circle(tail_base + Vector2(-facing * r * 0.55, -r * 0.55), r * 0.13, Color(0.7, 0.9, 1.0, 0.8))
	# body + belly
	draw_circle(c + Vector2(0, r * 0.22), r * 0.82, body)
	draw_circle(c + Vector2(facing * r * 0.12, r * 0.45), r * 0.48, Color(1, 1, 1, 0.55))
	# feet
	for sgn in [-1.0, 1.0]:
		draw_circle(c + Vector2(sgn * r * 0.45, r * 0.92), r * 0.24, body.darkened(0.15))
	# head
	var hc: Vector2 = c + Vector2(facing * r * 0.18, -r * 0.62)
	draw_circle(hc, r * 0.62, body)
	# ears / horns / fins / sprout by shape
	match shape:
		"fox", "cub":
			for sgn in [-1.0, 1.0]:
				var ear_h: float = r * (1.05 if shape == "fox" else 0.72)
				draw_colored_polygon(PackedVector2Array([hc + Vector2(sgn * r * 0.42, -r * 0.42), hc + Vector2(sgn * r * 0.62, -ear_h), hc + Vector2(sgn * r * 0.05, -r * 0.62)]), body.darkened(0.1))
				draw_colored_polygon(PackedVector2Array([hc + Vector2(sgn * r * 0.4, -r * 0.5), hc + Vector2(sgn * r * 0.52, -ear_h * 0.82), hc + Vector2(sgn * r * 0.18, -r * 0.6)]), accent_c)
			if shape == "cub" and stage >= 1:
				draw_arc(hc + Vector2(0, -r * 0.35), r * 0.72, PI + 0.4, TAU - 0.4, 20, Color("#ff7043"), r * 0.3)
		"sprout", "imp":
			draw_line(hc + Vector2(0, -r * 0.55), hc + Vector2(0, -r * 0.95), Color("#2e7d32"), r * 0.12)
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([hc + Vector2(0, -r * 0.9), hc + Vector2(sgn * r * 0.62, -r * 1.22), hc + Vector2(sgn * r * 0.18, -r * 0.72)]), Color("#66bb6a"))
			if shape == "imp":
				for sgn in [-1.0, 1.0]:
					draw_colored_polygon(PackedVector2Array([hc + Vector2(sgn * r * 0.55, -r * 0.3), hc + Vector2(sgn * r * 0.95, -r * 0.62), hc + Vector2(sgn * r * 0.6, r * 0.02)]), body.darkened(0.12))
			if stage >= 2:
				for sgn in [-1.0, 1.0]:
					draw_line(hc + Vector2(sgn * r * 0.4, -r * 0.5), hc + Vector2(sgn * r * 0.85, -r * 1.05), Color("#8a5a2b"), r * 0.13)
					draw_line(hc + Vector2(sgn * r * 0.68, -r * 0.85), hc + Vector2(sgn * r * 1.0, -r * 0.95), Color("#8a5a2b"), r * 0.09)
		"fin", "blob":
			draw_colored_polygon(PackedVector2Array([hc + Vector2(-r * 0.15, -r * 0.55), hc + Vector2(r * 0.35, -r * 1.15), hc + Vector2(r * 0.42, -r * 0.4)]), Color("#42a5f5"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([hc + Vector2(sgn * r * 0.55, -r * 0.15), hc + Vector2(sgn * r * 0.98, -r * 0.45), hc + Vector2(sgn * r * 0.62, r * 0.22)]), Color(0.45, 0.75, 1.0, 0.85))
			if shape == "blob":
				draw_circle(hc + Vector2(r * 0.3, -r * 0.72), r * 0.16, Color(0.8, 0.95, 1.0, 0.8))
				draw_circle(hc + Vector2(-r * 0.42, -r * 0.6), r * 0.11, Color(0.8, 0.95, 1.0, 0.8))
	if stage >= 1:
		# evolution crest gem
		var gp: Vector2 = hc + Vector2(0, -r * 0.52)
		draw_colored_polygon(PackedVector2Array([gp + Vector2(0, -r * 0.2), gp + Vector2(r * 0.15, 0), gp + Vector2(0, r * 0.2), gp + Vector2(-r * 0.15, 0)]), accent_c)
	# face
	for sgn in [-1.0, 1.0]:
		var ep: Vector2 = hc + Vector2(sgn * r * 0.26, -r * 0.05)
		draw_circle(ep, r * 0.15, Color.WHITE)
		draw_circle(ep + Vector2(facing * r * 0.04, 0), r * 0.085, Color("#263238"))
		draw_circle(ep + Vector2(facing * r * 0.07, -r * 0.04), r * 0.035, Color.WHITE)
		draw_circle(hc + Vector2(sgn * r * 0.46, r * 0.22), r * 0.13, Color(1, 0.55, 0.65, 0.6))
	draw_arc(hc + Vector2(0, r * 0.16), r * 0.2, 0.3, PI - 0.3, 14, Color("#5d4037"), r * 0.07)
	draw_circle(hc + Vector2(facing * r * 0.05, r * 0.1), r * 0.07, body.darkened(0.35))

func _draw_hp_bar(center: Vector2, w: float, label: String, cur: int, mx: int, color: Color) -> void:
	text_center(label, center + Vector2(0, -24.0 * S), 26.0 * S, Color.WHITE, w + 120.0 * S)
	rr(Rect2(center + Vector2(-w / 2.0, -4.0 * S), Vector2(w, 20.0 * S)), Color(0, 0, 0, 0.55), 10.0 * S)
	var frac: float = clampf(float(cur) / float(maxi(mx, 1)), 0.0, 1.0)
	if frac > 0.0:
		rr(Rect2(center + Vector2(-w / 2.0, -4.0 * S), Vector2(w * frac, 20.0 * S)), color, 10.0 * S)

func game_draw() -> void:
	hud("SCORE  " + str(score), "RIVALS  " + str(rival_idx) + "/4")
	chip(Rect2(margin(), top_y() + 66.0 * S, 470.0 * S, 48.0 * S),
		"Coins " + str(coins) + "   Berries " + str(berries) + "   Orbs " + str(orbs) + "   Team " + str(team.size()) + "/4", 23.0)
	match mode:
		"choose":
			_draw_choose()
		"home":
			_draw_home()
		"battle":
			_draw_battle()

func _draw_choose() -> void:
	text_center("CHOOSE YOUR STARTER!", Vector2(W / 2.0, top_y() + 190.0 * S), 44.0 * S, Color.WHITE, W - 2.0 * margin())
	text_center("Ember beats Leaf • Leaf beats Splash • Splash beats Ember",
		Vector2(W / 2.0, top_y() + 238.0 * S), 25.0 * S, Color(1, 1, 1, 0.85), W - 2.0 * margin())
	for i in 3:
		var rect: Rect2 = _starter_rect(i)
		var pet: Dictionary = _make_pet(i, 3)
		var sp: Dictionary = SPECIES[i]
		rr(rect, Color(col("panel"), 0.95), 24.0 * S, Color(TYPE_COLORS[str(sp["type"])]), 4)
		_draw_pet(pet, rect.get_center() + Vector2(0, -52.0 * S), 74.0 * S, 1.0, false)
		text_center(_pet_name(pet), rect.get_center() + Vector2(0, 92.0 * S), 31.0 * S, Color.WHITE, rect.size.x - 10.0 * S)
		chip(Rect2(rect.get_center() + Vector2(-62.0 * S, 116.0 * S), Vector2(124.0 * S, 40.0 * S)),
			str(sp["type"]).to_upper(), 22.0)
	text_center(home_msg, Vector2(W / 2.0, H * 0.3 + 400.0 * S), 28.0 * S, Color.WHITE, W - 2.0 * margin())
	text_center("You can catch the others in the wild later!", Vector2(W / 2.0, H * 0.3 + 444.0 * S), 25.0 * S, Color(1, 1, 1, 0.8), W - 2.0 * margin())

func _draw_home() -> void:
	# team row
	for i in team.size():
		var rect: Rect2 = _team_rect(i)
		var p: Dictionary = team[i]
		var sel: bool = i == active_idx
		rr(rect, Color(col("panel"), 0.95), 18.0 * S, col("accent") if sel else Color(1, 1, 1, 0.3), 4 if sel else 2)
		_draw_pet(p, rect.get_center() + Vector2(0, -22.0 * S), 38.0 * S, 1.0, int(p["hp"]) <= 0)
		text_center(_pet_name(p) + " Lv" + str(int(p["lvl"])), rect.get_center() + Vector2(0, 44.0 * S), 21.0 * S, Color.WHITE, rect.size.x - 6.0 * S)
	if team.size() < 4:
		var rect2: Rect2 = _team_rect(team.size())
		rr(rect2, Color(0, 0, 0, 0.25), 18.0 * S, Color(1, 1, 1, 0.25), 2)
		text_center("empty\nslot", rect2.get_center(), 23.0 * S, Color(1, 1, 1, 0.6), rect2.size.x)
	# active pet big
	var me: Dictionary = _active()
	var stage: int = _stage_of(int(me["lvl"]))
	_draw_pet(me, Vector2(W / 2.0, H * 0.47), 118.0 * S, 1.0, false)
	text_center(_pet_name(me) + "  •  Lv " + str(int(me["lvl"])) + "  •  " + _pet_type(me).to_upper() + ("" if stage == 0 else "  •  EVOLVED x" + str(stage)),
		Vector2(W / 2.0, H * 0.47 + 168.0 * S), 30.0 * S, Color.WHITE, W - 2.0 * margin())
	_draw_hp_bar(Vector2(W / 2.0, H * 0.47 + 206.0 * S), 340.0 * S,
		"HP " + str(int(me["hp"])) + "/" + str(int(me["maxhp"])) + "   Energy " + str(int(me["energy"])) + "/5   " + "♥".repeat(int(me["happy"])),
		int(me["hp"]), int(me["maxhp"]), Color("#69f0ae"))
	var xp_need: int = 20 + int(me["lvl"]) * 8
	text_center("XP " + str(int(me["xp"])) + "/" + str(xp_need) + ("" if stage >= 2 else "   •   evolves at Lv " + ("5" if stage == 0 else "9")),
		Vector2(W / 2.0, H * 0.47 + 244.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), W - 2.0 * margin())
	text_center(home_msg, Vector2(W / 2.0, bottom_y() - 308.0 * S), 26.0 * S, Color.WHITE, W - 2.0 * margin())
	# care buttons
	var by: float = bottom_y() - 282.0 * S
	var bw: float = (W - 2.0 * margin() - 3.0 * 12.0 * S) / 4.0
	var care: Array = [["feed", "FEED", Color("#c2185b")], ["play", "PLAY", Color("#7b1fa2")],
		["train", "TRAIN", Color("#e65100")], ["rest", "REST", Color("#0277bd")]]
	for i in 4:
		add_button(str(care[i][0]), Rect2(margin() + float(i) * (bw + 12.0 * S), by, bw, 78.0 * S),
			str(care[i][1]), Color(care[i][2]), Color.WHITE, 29.0)
	var by2: float = bottom_y() - 192.0 * S
	var shop: Array = [["buy_berry", "BERRY 15c", Color(1, 1, 1, 0.2)], ["buy_orb", "ORB 30c", Color(1, 1, 1, 0.2)],
		["heal_all", "HEAL TEAM 40c", Color(1, 1, 1, 0.2)]]
	var bw2: float = (W - 2.0 * margin() - 2.0 * 12.0 * S) / 3.0
	for i in 3:
		add_button(str(shop[i][0]), Rect2(margin() + float(i) * (bw2 + 12.0 * S), by2, bw2, 68.0 * S),
			str(shop[i][1]), Color(shop[i][2]), Color.WHITE, 25.0)
	var by3: float = bottom_y() - 108.0 * S
	add_button("wild", Rect2(margin(), by3, bw2 * 1.5, 92.0 * S), "WILD BATTLE", Color("#2e9e5b"), Color.WHITE, 31.0)
	var rival_label: String = "ALL RIVALS BEATEN!" if rival_idx >= RIVALS.size() else "RIVAL: " + str(RIVALS[rival_idx]["name"]).replace("Rival ", "").replace("Champion ", "★ ").to_upper()
	add_button("rival", Rect2(W - margin() - bw2 * 1.5, by3, bw2 * 1.5, 92.0 * S), rival_label, Color("#c62828"), Color.WHITE, 29.0)

func _draw_battle() -> void:
	# arena
	var ground_y: float = H * 0.62
	draw_circle(Vector2(W * 0.72, ground_y - 40.0 * S), 190.0 * S, Color(1, 1, 1, 0.07))
	draw_circle(Vector2(W * 0.28, ground_y + 30.0 * S), 170.0 * S, Color(1, 1, 1, 0.07))
	var me: Dictionary = _active()
	var my_pos := Vector2(W * 0.28, H * 0.52)
	if lunge_t > 0.0:
		my_pos.x += sin(lunge_t / 0.35 * PI) * 80.0 * S
	_draw_pet(me, my_pos, 104.0 * S, 1.0, hero_flash > 0.0)
	var foe_pos := Vector2(W * 0.72, H * 0.4)
	if catch_anim > 0.0:
		# orb flying / wobbling
		var t: float = 1.0 - catch_anim / 0.8
		var op: Vector2 = my_pos.lerp(foe_pos, t) + Vector2(0, -sin(t * PI) * 120.0 * S)
		draw_circle(op, 30.0 * S, Color("#eceff1"))
		draw_arc(op, 30.0 * S, PI, TAU, 24, Color("#7b1fa2"), 30.0 * S)
		draw_line(op + Vector2(-30, 0) * S, op + Vector2(30, 0) * S, Color("#37474f"), 6.0 * S)
		draw_circle(op, 10.0 * S, Color.WHITE)
	_draw_pet(enemy, foe_pos, 96.0 * S, -1.0, enemy_flash > 0.0)
	_draw_hp_bar(Vector2(W * 0.72, H * 0.4 - 178.0 * S), 300.0 * S,
		_pet_name(enemy) + " Lv" + str(int(enemy["lvl"])) + " " + _pet_type(enemy).to_upper() + "  " + str(maxi(int(enemy["hp"]), 0)) + "/" + str(int(enemy["maxhp"])),
		int(enemy["hp"]), int(enemy["maxhp"]), Color("#ef5350"))
	_draw_hp_bar(Vector2(W * 0.28, H * 0.52 + 152.0 * S), 300.0 * S,
		_pet_name(me) + " Lv" + str(int(me["lvl"])) + " " + _pet_type(me).to_upper() + "  " + str(maxi(int(me["hp"]), 0)) + "/" + str(int(me["maxhp"])),
		int(me["hp"]), int(me["maxhp"]), Color("#69f0ae"))
	if not bool(enemy.get("wild", true)):
		chip(Rect2(W / 2.0 - 170.0 * S, top_y() + 128.0 * S, 340.0 * S, 48.0 * S), str(enemy["rival_name"]).to_upper(), 25.0)
	else:
		chip(Rect2(W / 2.0 - 150.0 * S, top_y() + 128.0 * S, 300.0 * S, 48.0 * S), "WILD PET — CATCHABLE!", 23.0)
	# type hint
	var mult: float = _type_mult(_pet_type(me), _pet_type(enemy))
	var hint: String = "Type matchup: even"
	if mult > 1.0:
		hint = "Type matchup: type move is SUPER effective!"
	elif mult < 1.0:
		hint = "Type matchup: type move weak — use Quick Jab"
	text_center(hint, Vector2(W / 2.0, bottom_y() - 308.0 * S), 25.0 * S, Color(1, 1, 1, 0.9), W - 2.0 * margin())
	draw_wrapped(battle_msg, W / 2.0, bottom_y() - 268.0 * S, 27.0 * S, Color.WHITE, W - 2.0 * margin() - 20.0 * S, 1.2)
	# move buttons 2x2
	var bw: float = (W - 2.0 * margin() - 14.0 * S) / 2.0
	var by: float = bottom_y() - 196.0 * S
	add_button("move_type", Rect2(margin(), by, bw, 86.0 * S), str(TYPE_MOVES[_pet_type(me)]).to_upper(),
		Color(TYPE_COLORS[_pet_type(me)]), Color.WHITE, 30.0)
	add_button("move_jab", Rect2(margin() + bw + 14.0 * S, by, bw, 86.0 * S), "QUICK JAB", Color("#5d6b80"), Color.WHITE, 30.0)
	var by2: float = bottom_y() - 96.0 * S
	add_button("move_focus", Rect2(margin(), by2, bw, 86.0 * S), "FOCUS + HEAL", Color("#7b1fa2"), Color.WHITE, 30.0)
	if bool(enemy.get("wild", true)):
		add_button("move_orb", Rect2(margin() + bw + 14.0 * S, by2, bw * 0.62, 86.0 * S), "ORB x" + str(orbs), Color("#c62828"), Color.WHITE, 30.0)
		add_button("move_flee", Rect2(margin() + bw + 14.0 * S + bw * 0.62 + 10.0 * S, by2, bw * 0.38 - 10.0 * S, 86.0 * S), "FLEE", Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	else:
		add_button("move_orb", Rect2(margin() + bw + 14.0 * S, by2, bw, 86.0 * S), "RIVAL BATTLE!", Color(1, 1, 1, 0.2), Color.WHITE, 29.0)
