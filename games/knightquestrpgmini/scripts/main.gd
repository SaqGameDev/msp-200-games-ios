extends "res://scripts/framework.gd"
# Knight Quest RPG Mini — overworld nodes, quest board, telegraphed turn battles.

var mode: String = "map" # map / battle
var node_idx: int = 0
var hp: int = 40
var max_hp: int = 40
var gold: int = 30
var xp: int = 0
var knight_lvl: int = 1
var potions: int = 2
var special: int = 0 # 0..3 charge
var shielding: bool = false
var quests_done: int = 0
var quest: Dictionary = {} # {kind, target, need, have, title, reward_gold, reward_xp}
var quest_stage: int = 0 # 0 offered at board, 1 active, 2 return to village
var enemy: Dictionary = {} # {name, kind, hp, maxhp, atk, tele, boss, quest_battle}
var battle_msg: String = ""
var map_msg: String = ""
var travel_t: float = 0.0
var knight_pos: Vector2 = Vector2.ZERO
var lunge_t: float = 0.0
var enemy_flash: float = 0.0
var hero_flash: float = 0.0

const NODES: Array = [
	{"name": "Village", "kind": "village", "fx": 0.14, "fy": 0.62},
	{"name": "Forest", "kind": "forest", "fx": 0.34, "fy": 0.34},
	{"name": "Lake", "kind": "lake", "fx": 0.52, "fy": 0.68},
	{"name": "Cave", "kind": "cave", "fx": 0.66, "fy": 0.3},
	{"name": "Ruins", "kind": "ruins", "fx": 0.82, "fy": 0.62},
	{"name": "Castle", "kind": "castle", "fx": 0.9, "fy": 0.26},
]
const QUEST_POOL: Array = [
	{"kind": "fetch", "target": 1, "need": 1, "title": "Gather moonherbs in the Forest", "item": "moonherbs"},
	{"kind": "slay", "target": 1, "need": 2, "title": "Chase 2 wolves from the Forest", "item": ""},
	{"kind": "deliver", "target": 2, "need": 1, "title": "Deliver a letter to the Lake fisher", "item": "letter"},
	{"kind": "slay", "target": 3, "need": 1, "title": "Bonk the Cave troll", "item": ""},
	{"kind": "fetch", "target": 4, "need": 1, "title": "Find a sun gem in the Ruins", "item": "sun gem"},
	{"kind": "deliver", "target": 4, "need": 1, "title": "Carry supplies to the Ruins camp", "item": "supplies"},
	{"kind": "slay", "target": 4, "need": 2, "title": "Scatter 2 ruin bandits", "item": ""},
	{"kind": "fetch", "target": 2, "need": 1, "title": "Pick silver lilies at the Lake", "item": "silver lilies"},
]

func config() -> Dictionary:
	return {
		"title": "Knight Quest RPG Mini",
		"tagline": "Quests, telegraphed battles, one dragon-sized finale.",
		"howto": "Tap a place on the map to travel there. Take quests from the board in the Village: fetch, deliver and slay jobs earn gold and XP.\n\nIn battle, watch the enemy's telegraph: a red ! means a heavy hit is coming, so raise your Shield. Attack builds your Special charge; potions heal.\n\nFinish 3 quests to unlock the Castle, then defeat the boss inside!",
		"seed": 17272, "sfx_base": 392.0,
		"music_notes": [261.6, 329.6, 392.0, 329.6, 293.7, 261.6],
		"palette": {"bg_top": Color("#1d3a5f"), "bg_bottom": Color("#2e6b4f"), "accent": Color("#f4b942"), "accent2": Color("#7fd4ff"), "panel": Color("#1c2f47")},
		"over_demo": "The cave troll bonked our knight. Shield the heavy hits!",
	}

func _node_pos(i: int) -> Vector2:
	var n: Dictionary = NODES[i]
	return Vector2(float(n["fx"]) * W, top_y() + 90.0 * S + float(n["fy"]) * (H - top_y() - 210.0 * S))

func game_start() -> void:
	mode = "map"
	node_idx = 0
	hp = 40
	max_hp = 40
	gold = 30
	xp = 0
	knight_lvl = 1
	potions = 2
	special = 0
	shielding = false
	quests_done = 0
	quest_stage = 0
	enemy = {}
	knight_pos = _node_pos(0)
	_offer_quest()
	map_msg = "Welcome, knight! Take a quest from the board."
	set_hint("Tap ACCEPT QUEST, then tap a place to travel")

func _offer_quest() -> void:
	var q: Dictionary = QUEST_POOL[(quests_done * 3 + rng.randi_range(0, 2)) % QUEST_POOL.size()].duplicate()
	q["have"] = 0
	q["reward_gold"] = 40 + quests_done * 25 + rng.randi_range(0, 20)
	q["reward_xp"] = 18 + quests_done * 8
	quest = q
	quest_stage = 0

func _travel(i: int) -> void:
	if i == node_idx:
		map_msg = "You are already at the " + str(NODES[i]["name"]) + "."
		return
	if i == 5 and quests_done < 3:
		map_msg = "Castle gate shut! Finish " + str(3 - quests_done) + " more quest(s) first."
		set_hint("The Castle opens after 3 quests")
		play_sfx("hit", 0.8)
		add_shake(3.0)
		return
	node_idx = i
	knight_pos = _node_pos(i)
	play_sfx("pop", 0.9)
	burst(knight_pos, col("accent"), 10, 160.0)
	var kind: String = str(NODES[i]["kind"])
	if i == 5:
		_start_battle("boss", true, false)
		return
	# quest arrival
	if quest_stage == 1 and int(quest["target"]) == i:
		var qk: String = str(quest["kind"])
		if qk == "fetch" or qk == "deliver":
			quest_stage = 2
			map_msg = "Done! Return to the Village to claim your reward."
			play_sfx("match")
			floater(knight_pos + Vector2(0, -70.0 * S), "QUEST DONE!", col("accent"))
			return
		elif qk == "slay":
			_start_battle(_enemy_kind_for(kind), false, true)
			return
	if kind in ["forest", "cave", "ruins"] and rng.randf() < 0.45:
		_start_battle(_enemy_kind_for(kind), false, false)
		return
	map_msg = "Arrived at the " + str(NODES[i]["name"]) + "."
	if i == 0 and quest_stage == 2:
		map_msg = "The village elder beams. Claim your reward!"
	if i == 2:
		hp = mini(max_hp, hp + 4)
		map_msg = "Lake breeze restores 4 HP. Lovely."

func _enemy_kind_for(place: String) -> String:
	match place:
		"forest": return "wolf"
		"cave": return "troll"
		"ruins": return "bandit"
	return "wolf"

func _start_battle(kind: String, boss: bool, quest_battle: bool) -> void:
	mode = "battle"
	shielding = false
	var scale: int = quests_done + knight_lvl
	var stats: Dictionary = {
		"wolf": ["Wild Wolf", 26, 6], "bandit": ["Ruin Bandit", 34, 8],
		"troll": ["Cave Troll", 52, 10], "boss": ["Ember Dragon", 120, 13],
	}
	var st: Array = stats[kind]
	var ehp: int = int(st[1]) + scale * 4
	enemy = {"name": str(st[0]), "kind": kind, "hp": ehp, "maxhp": ehp,
		"atk": int(st[2]) + scale, "tele": "normal", "boss": boss,
		"quest_battle": quest_battle, "turn": 0}
	battle_msg = "A " + str(st[0]) + " appears! Watch its telegraph."
	play_sfx("shoot", 0.7)
	add_shake(3.0)

func _next_telegraph() -> void:
	var turn: int = int(enemy["turn"])
	var pattern: Array = ["normal", "heavy", "normal", "guard", "heavy", "normal"]
	enemy["tele"] = str(pattern[turn % pattern.size()])

func _battle_action(action: String) -> void:
	if enemy.is_empty():
		return
	shielding = false
	var dealt: int = 0
	if action == "attack":
		dealt = 7 + knight_lvl * 3 + rng.randi_range(0, 4)
		special = mini(3, special + 1)
		lunge_t = 0.3
		play_sfx("shoot", 1.1)
	elif action == "special":
		if special < 3:
			set_hint("Special needs a full charge (attack to build it)")
			play_sfx("bounce", 0.8)
			return
		special = 0
		dealt = 18 + knight_lvl * 6 + rng.randi_range(0, 6)
		lunge_t = 0.45
		play_sfx("explode", 1.1)
		add_shake(6.0)
	elif action == "shield":
		shielding = true
		special = mini(3, special + 1)
		battle_msg = "Shield raised! Incoming damage halved."
		play_sfx("bounce", 1.2)
	elif action == "potion":
		if potions <= 0:
			set_hint("No potions! Quests and victories restock you")
			play_sfx("bounce", 0.8)
			return
		if hp >= max_hp:
			set_hint("HP already full")
			return
		potions -= 1
		var heal: int = mini(max_hp - hp, 18 + knight_lvl * 3)
		hp += heal
		floater(Vector2(W * 0.3, H * 0.45), "+" + str(heal) + " HP", Color("#69f0ae"))
		burst(Vector2(W * 0.3, H * 0.5), Color("#69f0ae"), 16, 200.0)
		play_sfx("splash", 1.3)
		battle_msg = "Potion glugged. +" + str(heal) + " HP."
	if dealt > 0:
		if str(enemy["tele"]) == "guard":
			dealt = maxi(1, dealt / 2)
			battle_msg = "It guarded! Only " + str(dealt) + " damage got through."
		else:
			battle_msg = "You hit the " + str(enemy["name"]) + " for " + str(dealt) + "!"
		enemy["hp"] = int(enemy["hp"]) - dealt
		enemy_flash = 0.35
		floater(Vector2(W * 0.72, H * 0.34), "-" + str(dealt), Color("#ffd166"))
		burst(Vector2(W * 0.72, H * 0.42), col("accent"), 14, 240.0)
		play_sfx("hit")
	if int(enemy["hp"]) <= 0:
		_battle_won()
		return
	_enemy_turn()

func _enemy_turn() -> void:
	var tele: String = str(enemy["tele"])
	enemy["turn"] = int(enemy["turn"]) + 1
	if tele == "guard":
		battle_msg += " It catches its breath behind a guard."
		play_sfx("bounce", 0.9)
	else:
		var dmg: int = int(enemy["atk"]) + rng.randi_range(0, 3)
		if tele == "heavy":
			dmg = int(float(dmg) * 1.7)
		if shielding:
			dmg = maxi(1, dmg / 2)
			battle_msg += " Shield blocks! Only " + str(dmg) + " damage."
		else:
			battle_msg += " It hits you for " + str(dmg) + "!"
		hp -= dmg
		hero_flash = 0.35
		special = mini(3, special + 1)
		floater(Vector2(W * 0.3, H * 0.4), "-" + str(dmg), Color("#ff6b6b"))
		burst(Vector2(W * 0.3, H * 0.5), Color("#ff6b6b"), 10, 200.0)
		play_sfx("hit", 0.7)
		add_shake(5.0 if tele == "heavy" else 3.0)
		if hp <= 0:
			hp = 0
			finish_game(false, "Bonked by the " + str(enemy["name"]) + " after " + str(quests_done) + " quests. Shield when you see the red !")
			return
	_next_telegraph()

func _battle_won() -> void:
	var was_boss: bool = bool(enemy["boss"])
	var was_quest: bool = bool(enemy["quest_battle"])
	var g: int = rng.randi_range(15, 30) + quests_done * 8
	gold += g
	add_score(80 + quests_done * 30)
	burst(Vector2(W * 0.72, H * 0.42), col("accent2"), 28, 340.0)
	play_sfx("explode", 1.2)
	_gain_xp(12 + quests_done * 4)
	if rng.randf() < 0.4:
		potions += 1
		floater(Vector2(W * 0.72, H * 0.3), "+POTION", Color("#ff8fab"))
	enemy = {}
	mode = "map"
	if was_boss:
		add_score(1000 + gold)
		finish_game(true, "The Ember Dragon is bonked and the realm is safe! " + str(quests_done) + " quests, level " + str(knight_lvl) + ", " + str(gold) + " gold.", "Realm Saved!")
		return
	if was_quest and quest_stage == 1:
		quest["have"] = int(quest["have"]) + 1
		if int(quest["have"]) >= int(quest["need"]):
			quest_stage = 2
			map_msg = "Quest complete! Return to the Village for your reward."
			play_sfx("match")
		else:
			map_msg = "One down! " + str(int(quest["need"]) - int(quest["have"])) + " to go — tap this place again."
			# stay so player can re-trigger by tapping node
			node_idx = -1
	else:
		map_msg = "Victory! +" + str(g) + " gold. Where to next, knight?"

func _gain_xp(n: int) -> void:
	xp += n
	var need: int = knight_lvl * 30
	if xp >= need:
		xp -= need
		knight_lvl += 1
		max_hp += 8
		hp = mini(max_hp, hp + 16)
		floater(Vector2(W * 0.3, H * 0.35), "LEVEL " + str(knight_lvl) + "!", col("accent2"))
		play_sfx("win", 1.2)

func game_update(delta: float) -> void:
	travel_t += delta
	lunge_t = maxf(0.0, lunge_t - delta)
	enemy_flash = maxf(0.0, enemy_flash - delta)
	hero_flash = maxf(0.0, hero_flash - delta)

func game_press(pos: Vector2) -> void:
	if mode != "map":
		return
	for i in NODES.size():
		if pos.distance_to(_node_pos(i)) < 78.0 * S:
			_travel(i)
			return

func game_button(id: String) -> bool:
	match id:
		"accept":
			if quest_stage == 0:
				quest_stage = 1
				map_msg = "Quest accepted: " + str(quest["title"]) + "."
				set_hint("Travel to the " + str(NODES[int(quest["target"])]["name"]))
				play_sfx("match")
			return true
		"claim":
			if quest_stage == 2 and node_idx == 0:
				gold += int(quest["reward_gold"])
				add_score(150)
				quests_done += 1
				potions += 1
				hp = mini(max_hp, hp + 10)
				_gain_xp(int(quest["reward_xp"]))
				floater(_node_pos(0) + Vector2(0, -80.0 * S), "+" + str(int(quest["reward_gold"])) + " GOLD", col("accent"))
				burst(_node_pos(0), col("accent"), 22, 280.0)
				play_sfx("coin", 1.1)
				if quests_done >= 3:
					map_msg = "The Castle gate creaks open! Face the Ember Dragon!"
					set_hint("Tap the Castle for the final battle!")
				else:
					map_msg = "Reward claimed! A new quest is on the board."
				_offer_quest()
			return true
		"rest":
			if node_idx == 0 and gold >= 15 and hp < max_hp:
				gold -= 15
				hp = max_hp
				map_msg = "A warm inn bed. HP fully restored."
				play_sfx("splash", 1.1)
			elif hp >= max_hp:
				set_hint("HP already full")
			else:
				set_hint("Resting costs 15 gold at the Village inn")
			return true
		"attack", "shield", "potion", "special":
			if mode == "battle":
				_battle_action(id)
			return true
	return false

func setup_demo() -> void:
	score = 720
	knight_lvl = 3
	max_hp = 56
	hp = 38
	gold = 164
	potions = 2
	special = 3
	quests_done = 2
	quest = {"kind": "slay", "target": 3, "need": 1, "have": 0,
		"title": "Bonk the Cave troll", "item": "", "reward_gold": 90, "reward_xp": 34}
	quest_stage = 1
	node_idx = 3
	knight_pos = _node_pos(3)
	_start_battle("troll", false, true)
	enemy["hp"] = int(float(int(enemy["maxhp"])) * 0.62)
	enemy["tele"] = "heavy"
	battle_msg = "The troll winds up a HEAVY smash — shield or strike?"

func draw_emblem(c: Vector2, r: float) -> void:
	# shield with cross, sword behind, plume helmet on top
	draw_line(c + Vector2(r * 0.55, r * 0.85), c + Vector2(r * 0.95, -r * 0.85), Color("#cfd8dc"), r * 0.13)
	draw_line(c + Vector2(r * 0.42, r * 0.62), c + Vector2(r * 0.78, r * 0.78), col("accent"), r * 0.11)
	var shield := PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.55), c + Vector2(r * 0.62, -r * 0.55),
		c + Vector2(r * 0.62, r * 0.25), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.62, r * 0.25)])
	draw_colored_polygon(shield, Color("#b03a3a"))
	var inner := PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.42), c + Vector2(r * 0.48, -r * 0.42),
		c + Vector2(r * 0.48, r * 0.2), c + Vector2(0, r * 0.78), c + Vector2(-r * 0.48, r * 0.2)])
	draw_colored_polygon(inner, Color("#f4f1e6"))
	rr(Rect2(c + Vector2(-r * 0.13, -r * 0.42), Vector2(r * 0.26, r * 1.05)), Color("#b03a3a"), r * 0.05)
	rr(Rect2(c + Vector2(-r * 0.48, -r * 0.16), Vector2(r * 0.96, r * 0.26)), Color("#b03a3a"), r * 0.05)
	# helmet + plume
	draw_arc(c + Vector2(0, -r * 0.62), r * 0.42, PI, TAU, 24, Color("#90a4ae"), r * 0.3)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, -r * 1.02), c + Vector2(r * 0.55, -r * 1.18), c + Vector2(r * 0.18, -r * 0.78)]), col("accent"))

func _draw_knight(p: Vector2, r: float, facing: float) -> void:
	var bob: float = sin(time * 4.0) * r * 0.04
	var c: Vector2 = p + Vector2(0, bob)
	draw_circle(p + Vector2(0, r * 1.05), r * 0.75, Color(0, 0, 0, 0.25))
	# cape
	draw_colored_polygon(PackedVector2Array([c + Vector2(-facing * r * 0.5, -r * 0.5), c + Vector2(-facing * r * 1.05, r * 1.0), c + Vector2(-facing * r * 0.15, r * 1.0)]), Color("#b03a3a"))
	# body armour
	rr(Rect2(c + Vector2(-r * 0.55, -r * 0.35), Vector2(r * 1.1, r * 1.25)), Color("#90a4ae"), r * 0.3)
	rr(Rect2(c + Vector2(-r * 0.55, r * 0.25), Vector2(r * 1.1, r * 0.22)), col("accent"), r * 0.08)
	# helmet
	draw_circle(c + Vector2(0, -r * 0.72), r * 0.52, Color("#b0bec5") if hero_flash <= 0.0 else Color("#ff8a80"))
	rr(Rect2(c + Vector2(-r * 0.4, -r * 0.82), Vector2(r * 0.8, r * 0.2)), Color("#37474f"), r * 0.08)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.08, -r * 1.2), c + Vector2(facing * r * 0.65, -r * 1.38), c + Vector2(facing * r * 0.2, -r * 0.95)]), Color("#e53935"))
	# sword arm
	var swing: float = -0.5 - lunge_t * 2.2
	var hand: Vector2 = c + Vector2(facing * r * 0.62, r * 0.1)
	draw_line(hand, hand + Vector2(facing * cos(swing), sin(swing)) * r * 1.25, Color("#eceff1"), r * 0.15)
	draw_line(hand + Vector2(facing * -r * 0.12, r * 0.18), hand + Vector2(facing * r * 0.12, -r * 0.18), col("accent"), r * 0.12)
	# shield
	var sp: Vector2 = c + Vector2(-facing * r * 0.72, r * 0.25)
	var shield := PackedVector2Array([sp + Vector2(-r * 0.42, -r * 0.5), sp + Vector2(r * 0.42, -r * 0.5),
		sp + Vector2(r * 0.42, r * 0.25), sp + Vector2(0, r * 0.72), sp + Vector2(-r * 0.42, r * 0.25)])
	draw_colored_polygon(shield, Color("#b03a3a") if not shielding else col("accent"))
	rr(Rect2(sp + Vector2(-r * 0.09, -r * 0.5), Vector2(r * 0.18, r * 1.05)), Color("#f4f1e6"), r * 0.04)
	if shielding:
		draw_arc(c, r * 1.45, 0, TAU, 36, Color(0.5, 0.83, 1.0, 0.7), 4.0 * S)

func _draw_enemy(p: Vector2, r: float) -> void:
	var kind: String = str(enemy.get("kind", "wolf"))
	var bob: float = sin(time * 3.4 + 1.0) * r * 0.05
	var c: Vector2 = p + Vector2(0, bob)
	var flash: bool = enemy_flash > 0.0
	draw_circle(p + Vector2(0, r * 1.05), r * 0.85, Color(0, 0, 0, 0.25))
	match kind:
		"wolf":
			draw_circle(c + Vector2(r * 0.25, r * 0.25), r * 0.85, Color("#78909c") if not flash else Color("#ffcdd2"))
			draw_circle(c + Vector2(-r * 0.55, -r * 0.25), r * 0.55, Color("#90a4ae") if not flash else Color("#ffcdd2"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55 + sgn * r * 0.3, -r * 0.7), c + Vector2(-r * 0.55 + sgn * r * 0.45, -r * 1.15), c + Vector2(-r * 0.55 + sgn * r * 0.05, -r * 0.8)]), Color("#607d8b"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.05, -r * 0.1), c + Vector2(-r * 0.45, -r * 0.35), c + Vector2(-r * 0.45, r * 0.15)]), Color("#b0bec5"))
			draw_circle(c + Vector2(-r * 1.02, -r * 0.1), r * 0.11, Color("#263238"))
			draw_line(c + Vector2(r * 0.95, r * 0.1), c + Vector2(r * 1.45, -r * 0.45), Color("#607d8b"), r * 0.24)
		"bandit":
			rr(Rect2(c + Vector2(-r * 0.55, -r * 0.3), Vector2(r * 1.1, r * 1.3)), Color("#5d4037") if not flash else Color("#ffcdd2"), r * 0.3)
			draw_circle(c + Vector2(0, -r * 0.68), r * 0.5, Color("#ffcc9e") if not flash else Color("#ffcdd2"))
			rr(Rect2(c + Vector2(-r * 0.52, -r * 0.85), Vector2(r * 1.04, r * 0.34)), Color("#37474f"), r * 0.12)
			draw_line(c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 1.3, -r * 0.5), Color("#eceff1"), r * 0.13)
		"troll":
			draw_circle(c + Vector2(0, r * 0.15), r * 1.0, Color("#5e8c5a") if not flash else Color("#ffcdd2"))
			draw_circle(c + Vector2(0, -r * 0.75), r * 0.58, Color("#6fa568") if not flash else Color("#ffcdd2"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(sgn * r * 0.5, -r * 0.75), c + Vector2(sgn * r * 0.95, -r * 1.05), c + Vector2(sgn * r * 0.55, -r * 0.35)]), Color("#5e8c5a"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(sgn * r * 0.3, -r * 0.35), c + Vector2(sgn * r * 0.45, -r * 0.75), c + Vector2(sgn * r * 0.12, -r * 0.32)]), Color.WHITE)
			var raise: float = -r * 0.9 if str(enemy.get("tele", "")) == "heavy" else -r * 0.2
			draw_line(c + Vector2(-r * 0.85, r * 0.2), c + Vector2(-r * 1.35, raise), Color("#8a5a2b"), r * 0.3)
			draw_circle(c + Vector2(-r * 1.4, raise - r * 0.15), r * 0.34, Color("#6d4c2f"))
		"boss":
			for sgn in [-1.0, 1.0]:
				var flap: float = sin(time * 5.0) * r * 0.25
				draw_colored_polygon(PackedVector2Array([c + Vector2(sgn * r * 0.4, -r * 0.4), c + Vector2(sgn * r * 1.9, -r * 1.2 - flap), c + Vector2(sgn * r * 1.55, r * 0.3)]), Color("#8e2f3c"))
			draw_circle(c + Vector2(r * 0.2, r * 0.2), r * 0.95, Color("#c0392b") if not flash else Color("#ffcdd2"))
			draw_circle(c + Vector2(-r * 0.65, -r * 0.55), r * 0.55, Color("#d64545") if not flash else Color("#ffcdd2"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.25, -r * 0.35), c + Vector2(-r * 0.55, -r * 0.75), c + Vector2(-r * 0.5, -r * 0.2)]), Color("#e57373"))
			for sgn in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.65 + sgn * r * 0.28, -r * 1.0), c + Vector2(-r * 0.65 + sgn * r * 0.5, -r * 1.5), c + Vector2(-r * 0.65 + sgn * r * 0.02, -r * 1.05)]), Color("#ffd166"))
			var flame: float = 0.7 + 0.3 * sin(time * 9.0)
			draw_circle(c + Vector2(-r * 1.45, -r * 0.35), r * 0.22 * flame, Color("#ff8a3d"))
			draw_circle(c + Vector2(-r * 1.45, -r * 0.35), r * 0.12 * flame, Color("#ffd60a"))
	# eyes (grumpy)
	for sgn in [-1.0, 1.0]:
		var ep: Vector2 = c + Vector2(sgn * r * 0.26, -r * 0.55) if kind != "wolf" else c + Vector2(-r * 0.55 + sgn * r * 0.24, -r * 0.32)
		draw_circle(ep, r * 0.13, Color.WHITE)
		draw_circle(ep + Vector2(-r * 0.04, 0), r * 0.07, Color("#b71c1c"))
		draw_line(ep + Vector2(-r * 0.16, -r * 0.2), ep + Vector2(r * 0.16, -r * 0.1), Color("#263238"), r * 0.08)

func _draw_node(i: int) -> void:
	var p: Vector2 = _node_pos(i)
	var kind: String = str(NODES[i]["kind"])
	var r: float = 52.0 * S
	var is_target: bool = quest_stage == 1 and int(quest.get("target", -1)) == i
	var is_here: bool = node_idx == i
	if is_target:
		draw_arc(p, r * 1.35 + sin(time * 5.0) * 5.0 * S, 0, TAU, 40, col("accent"), 5.0 * S)
		text_center("★", p + Vector2(0, -r * 1.65), 40.0 * S, col("accent"), 80.0 * S)
	draw_circle(p + Vector2(0, r * 0.75), r * 0.9, Color(0, 0, 0, 0.2))
	match kind:
		"village":
			for off in [-0.55, 0.45]:
				var hp2: Vector2 = p + Vector2(off * r, r * 0.15)
				rr(Rect2(hp2 + Vector2(-r * 0.42, -r * 0.1), Vector2(r * 0.84, r * 0.62)), Color("#f2e2c4"), r * 0.06)
				draw_colored_polygon(PackedVector2Array([hp2 + Vector2(-r * 0.55, -r * 0.08), hp2 + Vector2(r * 0.55, -r * 0.08), hp2 + Vector2(0, -r * 0.62)]), Color("#b03a3a"))
				rr(Rect2(hp2 + Vector2(-r * 0.13, r * 0.14), Vector2(r * 0.26, r * 0.38)), Color("#8a5a2b"), r * 0.04)
		"forest":
			for off in [Vector2(-0.6, 0.25), Vector2(0.1, -0.15), Vector2(0.65, 0.3)]:
				var tp: Vector2 = p + off * r
				draw_line(tp + Vector2(0, r * 0.55), tp, Color("#6d4c2f"), r * 0.16)
				draw_colored_polygon(PackedVector2Array([tp + Vector2(-r * 0.42, r * 0.15), tp + Vector2(r * 0.42, r * 0.15), tp + Vector2(0, -r * 0.75)]), Color("#2e7d4f"))
				draw_colored_polygon(PackedVector2Array([tp + Vector2(-r * 0.32, -r * 0.2), tp + Vector2(r * 0.32, -r * 0.2), tp + Vector2(0, -r * 0.95)]), Color("#388e5f"))
		"lake":
			draw_circle(p, r * 0.95, Color("#4db6e2"))
			draw_circle(p + Vector2(-r * 0.25, -r * 0.2), r * 0.55, Color("#7fd4ff"))
			for i2 in 3:
				draw_arc(p + Vector2((float(i2) - 1.0) * r * 0.42, r * 0.25), r * 0.2, 0.2, PI - 0.2, 14, Color.WHITE, 3.0 * S)
			draw_line(p + Vector2(r * 0.55, r * 0.45), p + Vector2(r * 0.62, -r * 0.35), Color("#2e7d4f"), r * 0.09)
			draw_circle(p + Vector2(r * 0.62, -r * 0.45), r * 0.13, Color("#8a5a2b"))
		"cave":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.05, r * 0.65), p + Vector2(-r * 0.4, -r * 0.85), p + Vector2(r * 0.45, -r * 0.7), p + Vector2(r * 1.05, r * 0.65)]), Color("#6b7a8d"))
			draw_circle(p + Vector2(0, r * 0.28), r * 0.48, Color("#141a24"))
			rr(Rect2(p + Vector2(-r * 0.48, r * 0.28), Vector2(r * 0.96, r * 0.38)), Color("#141a24"), r * 0.05)
			draw_circle(p + Vector2(-r * 0.18, r * 0.18), r * 0.07, Color("#ff5252"))
			draw_circle(p + Vector2(r * 0.18, r * 0.18), r * 0.07, Color("#ff5252"))
		"ruins":
			for off in [-0.62, 0.0, 0.62]:
				var cp: Vector2 = p + Vector2(off * r, 0)
				var ch: float = r * (1.15 if off == 0.0 else 0.8)
				rr(Rect2(cp + Vector2(-r * 0.17, r * 0.6 - ch), Vector2(r * 0.34, ch)), Color("#d8cfb8"), r * 0.05)
				rr(Rect2(cp + Vector2(-r * 0.24, r * 0.6 - ch - r * 0.14), Vector2(r * 0.48, r * 0.16)), Color("#bfb49a"), r * 0.04)
			rr(Rect2(p + Vector2(-r * 0.85, r * 0.6), Vector2(r * 1.7, r * 0.2)), Color("#bfb49a"), r * 0.05)
		"castle":
			var locked: bool = quests_done < 3
			var wall: Color = Color("#8d9db5") if not locked else Color("#5d6b80")
			rr(Rect2(p + Vector2(-r * 0.75, -r * 0.35), Vector2(r * 1.5, r * 1.05)), wall, r * 0.08)
			for off in [-0.75, 0.45]:
				rr(Rect2(p + Vector2(off * r, -r * 0.95), Vector2(r * 0.42, r * 1.65)), wall.darkened(0.08), r * 0.06)
				draw_colored_polygon(PackedVector2Array([p + Vector2(off * r - r * 0.06, -r * 0.95), p + Vector2(off * r + r * 0.48, -r * 0.95), p + Vector2(off * r + r * 0.21, -r * 1.45)]), Color("#b03a3a"))
			rr(Rect2(p + Vector2(-r * 0.24, r * 0.05), Vector2(r * 0.48, r * 0.65)), Color("#37474f"), r * 0.2)
			if locked:
				draw_circle(p + Vector2(0, r * 0.32), r * 0.17, col("accent"))
				rr(Rect2(p + Vector2(-r * 0.05, r * 0.32), Vector2(r * 0.1, r * 0.18)), Color("#37474f"), r * 0.03)
			else:
				draw_line(p + Vector2(0, -r * 0.95), p + Vector2(0, -r * 1.5), Color("#37474f"), r * 0.07)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.5), p + Vector2(r * 0.55, -r * 1.36), p + Vector2(0, -r * 1.2)]), col("accent"))
	var label: String = str(NODES[i]["name"])
	chip(Rect2(p + Vector2(-62.0 * S, r * 0.82), Vector2(124.0 * S, 40.0 * S)), label, 22.0)
	if is_here:
		_draw_knight(p + Vector2(0, -r * 1.25), 30.0 * S, 1.0)

func game_draw() -> void:
	hud("SCORE  " + str(score), "QUESTS  " + str(quests_done) + "/3")
	chip(Rect2(margin(), top_y() + 66.0 * S, 430.0 * S, 48.0 * S),
		"HP " + str(hp) + "/" + str(max_hp) + "  Lv " + str(knight_lvl) + "  Gold " + str(gold) + "  Potions " + str(potions), 23.0)
	if mode == "map":
		_draw_map()
	else:
		_draw_battle()

func _draw_map() -> void:
	# rolling hills
	for i in 4:
		var hx2: float = W * (0.12 + float(i) * 0.27)
		draw_circle(Vector2(hx2, H * 1.02), W * 0.22, Color(0.16, 0.42, 0.28, 0.55))
	draw_circle(Vector2(W * 0.93, top_y() + 120.0 * S), 42.0 * S, Color("#ffd60a"))
	draw_circle(Vector2(W * 0.93, top_y() + 120.0 * S), 58.0 * S, Color(1, 0.85, 0.3, 0.25))
	# paths
	var route: Array = [0, 1, 3, 5]
	var route2: Array = [0, 2, 4, 5]
	for rt in [route, route2]:
		for i in range(rt.size() - 1):
			var a: Vector2 = _node_pos(int(rt[i]))
			var b: Vector2 = _node_pos(int(rt[i + 1]))
			var steps: int = 14
			for s in steps:
				var pp: Vector2 = a.lerp(b, float(s) / float(steps))
				draw_circle(pp, 5.0 * S, Color(1, 0.92, 0.75, 0.5))
	for i in NODES.size():
		_draw_node(i)
	# quest board panel bottom-left
	var panel_rect := Rect2(margin(), bottom_y() - 168.0 * S, 560.0 * S, 154.0 * S)
	rr(panel_rect, Color(col("panel"), 0.94), 20.0 * S, Color(1, 1, 1, 0.3), 2)
	var qtitle: String = "QUEST BOARD"
	if quest_stage == 1:
		qtitle = "ACTIVE QUEST"
	elif quest_stage == 2:
		qtitle = "QUEST COMPLETE!"
	text_left(qtitle, panel_rect.position + Vector2(22.0 * S, 34.0 * S), 24.0 * S, col("accent"))
	var qtext: String = str(quest.get("title", ""))
	if quest_stage == 1 and str(quest.get("kind", "")) == "slay":
		qtext += "  (" + str(int(quest["have"])) + "/" + str(int(quest["need"])) + ")"
	draw_wrapped(qtext, panel_rect.position.x + 280.0 * S, panel_rect.position.y + 74.0 * S, 26.0 * S, Color.WHITE, 510.0 * S, 1.15)
	text_left("Reward: " + str(int(quest.get("reward_gold", 0))) + " gold + potion", panel_rect.position + Vector2(22.0 * S, 128.0 * S), 23.0 * S, Color(1, 1, 1, 0.8))
	# action buttons bottom-right
	var bx: float = W - margin() - 300.0 * S
	var by: float = bottom_y() - 168.0 * S
	if quest_stage == 0:
		add_button("accept", Rect2(bx, by, 300.0 * S, 72.0 * S), "ACCEPT QUEST", col("accent"), Color("#263238"), 29.0)
	elif quest_stage == 2 and node_idx == 0:
		add_button("claim", Rect2(bx, by, 300.0 * S, 72.0 * S), "CLAIM REWARD", Color("#2e9e5b"), Color.WHITE, 29.0)
	else:
		add_button("accept", Rect2(bx, by, 300.0 * S, 72.0 * S), "QUEST ACTIVE" if quest_stage == 1 else "RETURN TO VILLAGE", Color(1, 1, 1, 0.18), Color.WHITE, 26.0)
	add_button("rest", Rect2(bx, by + 86.0 * S, 300.0 * S, 68.0 * S), "REST AT INN (15g)", Color(1, 1, 1, 0.2), Color.WHITE, 26.0)
	text_center(map_msg, Vector2(W / 2.0, bottom_y() - 192.0 * S), 27.0 * S, Color.WHITE, W - 2.0 * margin())

func _draw_battle() -> void:
	# arena backdrop per place
	var ground_y: float = H * 0.68
	draw_rect(Rect2(0, ground_y, W, H - ground_y), Color(0.13, 0.3, 0.2, 0.65))
	draw_line(Vector2(0, ground_y), Vector2(W, ground_y), Color(1, 1, 1, 0.25), 3.0 * S)
	for i in 7:
		var tx: float = W * (0.06 + float(i) * 0.15)
		draw_colored_polygon(PackedVector2Array([Vector2(tx - 34.0 * S, ground_y), Vector2(tx + 34.0 * S, ground_y), Vector2(tx, ground_y - 120.0 * S)]), Color(0.1, 0.32, 0.22, 0.7))
	var knight_p := Vector2(W * 0.3, H * 0.52)
	if lunge_t > 0.0:
		knight_p.x += sin(lunge_t / 0.45 * PI) * 90.0 * S
	_draw_knight(knight_p, 92.0 * S, 1.0)
	var enemy_p := Vector2(W * 0.72, H * 0.5)
	var er: float = 105.0 * S if bool(enemy.get("boss", false)) else 88.0 * S
	_draw_enemy(enemy_p, er)
	# name + hp bars
	_draw_bar(Vector2(W * 0.3, H * 0.52 - 185.0 * S), 300.0 * S, "Knight Lv " + str(knight_lvl), hp, max_hp, Color("#69f0ae"))
	_draw_bar(Vector2(W * 0.72, H * 0.5 - 188.0 * S), 330.0 * S, str(enemy.get("name", "")), int(enemy.get("hp", 0)), int(enemy.get("maxhp", 1)), Color("#ef5350"))
	# telegraph bubble
	var tele: String = str(enemy.get("tele", "normal"))
	var bubble := Rect2(W * 0.72 - 150.0 * S, H * 0.5 - 318.0 * S, 300.0 * S, 56.0 * S)
	var tele_text: String = "Next: normal hit"
	var tele_c: Color = Color(0, 0, 0, 0.45)
	if tele == "heavy":
		tele_text = "! HEAVY HIT NEXT !"
		tele_c = Color("#c62828")
	elif tele == "guard":
		tele_text = "Next: guarding (half dmg)"
		tele_c = Color("#455a9e")
	rr(bubble, tele_c, 16.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center(tele_text, bubble.get_center(), 25.0 * S, Color.WHITE, bubble.size.x)
	# special charge pips
	text_left("SPECIAL", Vector2(margin() + 6.0 * S, bottom_y() - 196.0 * S), 23.0 * S, Color(1, 1, 1, 0.85))
	for i in 3:
		draw_circle(Vector2(margin() + 130.0 * S + float(i) * 40.0 * S, bottom_y() - 196.0 * S), 15.0 * S,
			col("accent") if i < special else Color(1, 1, 1, 0.2))
	text_center(battle_msg, Vector2(W * 0.62, bottom_y() - 196.0 * S), 27.0 * S, Color.WHITE, W * 0.62)
	# action buttons
	var bw: float = (W - 2.0 * margin() - 3.0 * 18.0 * S) / 4.0
	var by: float = bottom_y() - 150.0 * S
	add_button("attack", Rect2(margin(), by, bw, 104.0 * S), "ATTACK", Color("#c62828"), Color.WHITE, 32.0)
	add_button("shield", Rect2(margin() + (bw + 18.0 * S), by, bw, 104.0 * S), "SHIELD", Color("#455a9e"), Color.WHITE, 32.0)
	add_button("potion", Rect2(margin() + 2.0 * (bw + 18.0 * S), by, bw, 104.0 * S), "POTION x" + str(potions), Color("#c2185b"), Color.WHITE, 32.0)
	var spec_c: Color = col("accent") if special >= 3 else Color(1, 1, 1, 0.2)
	add_button("special", Rect2(margin() + 3.0 * (bw + 18.0 * S), by, bw, 104.0 * S), "★ SPECIAL", spec_c, Color("#263238") if special >= 3 else Color.WHITE, 32.0)
	text_center("Shield halves the next hit and builds Special charge", Vector2(W / 2.0, bottom_y() - 18.0 * S), 23.0 * S, Color(1, 1, 1, 0.7), W - 80.0 * S)

func _draw_bar(center: Vector2, w: float, label: String, cur: int, mx: int, color: Color) -> void:
	text_center(label + "   " + str(maxi(cur, 0)) + "/" + str(mx), center + Vector2(0, -26.0 * S), 27.0 * S, Color.WHITE, w + 80.0 * S)
	rr(Rect2(center + Vector2(-w / 2.0, -6.0 * S), Vector2(w, 22.0 * S)), Color(0, 0, 0, 0.55), 11.0 * S)
	var frac: float = clampf(float(cur) / float(maxi(mx, 1)), 0.0, 1.0)
	if frac > 0.0:
		rr(Rect2(center + Vector2(-w / 2.0, -6.0 * S), Vector2(w * frac, 22.0 * S)), color, 11.0 * S)
