extends "res://scripts/framework.gd"
# Hero Tower Climb RPG — roguelite door-choice tower: pick a door, fight with
# intent-reading choices, loot gear, climb 12 floors and topple the boss.

var floor_no: int = 1
var phase: String = "doors" # doors, battle, shop, event
var hp: int = 60
var max_hp: int = 60
var atk: int = 9
var def: int = 2
var gold: int = 20
var potions: int = 2
var weapon: String = "Wooden Sword"
var armor: String = "Cloth Tunic"
var doors: Array = [] # {kind, risk}
var enemy: Dictionary = {}
var intent: String = "attack" # attack, heavy, guard
var blocking: bool = false
var log_line: String = ""
var shop_items: Array = []
var event_text: String = ""
var anim_t: float = 0.0
var hero_lunge: float = 0.0
var foe_flash: float = 0.0
var door_rects: Array = []

const MONSTERS: Array = [
	["Slime Pup", "#7ed957", 22, 6], ["Cave Bat", "#9b7ed9", 18, 7],
	["Moss Goblin", "#58b368", 28, 8], ["Bone Squire", "#e8e3d3", 32, 9],
	["Ember Imp", "#ff8a5c", 30, 11], ["Stone Golem", "#9aa5b1", 48, 10],
	["Frost Wisp", "#7fd4ff", 36, 13], ["Thorn Knight", "#4e9a51", 52, 14],
	["Shadow Cat", "#5b5bd6", 44, 16], ["Magma Brute", "#e4572e", 66, 16],
	["Void Herald", "#8e44ad", 72, 18],
]
const WEAPONS: Array = [["Iron Sword", 4], ["Knight Blade", 7], ["Storm Saber", 11], ["Dragon Fang", 16]]
const ARMORS: Array = [["Leather Vest", 2], ["Chain Mail", 4], ["Plate Armor", 7], ["Aegis Shell", 11]]

func config() -> Dictionary:
	return {
		"title": "Hero Tower Climb RPG",
		"tagline": "Pick a door. Read the foe. Climb to the boss!",
		"howto": "Every floor offers 3 doors — monster, treasure, rest, trap or shop — each with a risk hint. Choose wisely: there is no going back down!\n\nIn battle, watch the enemy intent icon. ATTACK to deal damage, BLOCK to halve a heavy blow (and gain a counter bonus), or drink a POTION to heal.\n\nLoot better weapons and armor, spend gold in shops, and defeat the Tower Warden on floor 12. If your HP hits zero, the run ends — permadeath!",
		"seed": 17676, "sfx_base": 392.0,
		"music_notes": [392.0, 493.9, 587.3, 493.9, 440.0, 392.0, 329.6, 392.0],
		"palette": {"bg_top": Color("#1d2a52"), "bg_bottom": Color("#3b2a63"), "accent": Color("#ffb703"), "accent2": Color("#06d6a0"), "panel": Color("#232946")},
		"over_demo": "The tower claimed another hero on floor 8. Block the heavy blows!",
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# stone tower with battlements, lit window and a hero sword
	rr(Rect2(c + Vector2(-r * 0.52, -r * 0.55), Vector2(r * 1.04, r * 1.5)), Color("#8d99ae"), r * 0.08)
	for i in 4:
		rr(Rect2(c + Vector2(-r * 0.56 + float(i) * r * 0.3, -r * 0.82), Vector2(r * 0.2, r * 0.32)), Color("#8d99ae"), r * 0.04)
	for row in 3:
		for i in 3:
			rr(Rect2(c + Vector2(-r * 0.42 + float(i) * r * 0.32, -r * 0.3 + float(row) * r * 0.42), Vector2(r * 0.2, r * 0.12)), Color("#6c7a89"), r * 0.03)
	rr(Rect2(c + Vector2(-r * 0.16, -r * 0.42), Vector2(r * 0.32, r * 0.44)), Color("#ffd60a"), r * 0.14)
	rr(Rect2(c + Vector2(-r * 0.2, r * 0.42), Vector2(r * 0.4, r * 0.53)), Color("#5b3a29"), r * 0.16)
	draw_circle(c + Vector2(r * 0.1, r * 0.68), r * 0.05, Color("#ffd60a"))
	# sword leaning across
	var tip: Vector2 = c + Vector2(r * 0.78, -r * 0.95)
	var base: Vector2 = c + Vector2(r * 0.3, r * 0.35)
	draw_line(base, tip, Color("#e8f4ff"), r * 0.11)
	draw_line(base + Vector2(-r * 0.16, -r * 0.1), base + Vector2(r * 0.16, r * 0.1), Color("#ffb703"), r * 0.09)
	draw_circle(base + Vector2(r * 0.08, r * 0.22), r * 0.09, Color("#e4572e"))
	# flag
	draw_line(c + Vector2(0, -r * 0.82), c + Vector2(0, -r * 1.08), Color("#5b3a29"), r * 0.05)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.08), c + Vector2(r * 0.42, -r * 0.98), c + Vector2(0, -r * 0.86)]), Color("#e4572e"))

func game_start() -> void:
	floor_no = 1
	hp = 60
	max_hp = 60
	atk = 9
	def = 2
	gold = 20
	potions = 2
	weapon = "Wooden Sword"
	armor = "Cloth Tunic"
	log_line = "The tower doors creak open..."
	_make_doors()
	set_hint("Pick a door — hints show the risk!")

func _scale() -> float:
	return 1.0 + float(level - 1) * 0.18

func _make_doors() -> void:
	phase = "doors"
	doors.clear()
	if floor_no >= 12:
		doors.append({"kind": "boss", "risk": "FINAL BOSS"})
		doors.append({"kind": "rest", "risk": "Safe: heal"})
		doors.append({"kind": "shop", "risk": "Spend gold"})
		return
	var kinds: Array = ["monster", "treasure", "rest", "trap", "shop", "monster"]
	kinds.shuffle()
	var risks: Dictionary = {"monster": "Fight for loot", "treasure": "Free loot?", "rest": "Safe: heal",
		"trap": "Risky shortcut", "shop": "Spend gold"}
	var used: Array = []
	for k in kinds:
		if doors.size() >= 3:
			break
		if str(k) in used and doors.size() < 2:
			continue
		used.append(str(k))
		doors.append({"kind": str(k), "risk": str(risks[str(k)])})
	while doors.size() < 3:
		doors.append({"kind": "monster", "risk": "Fight for loot"})

func _next_floor() -> void:
	floor_no += 1
	add_score(40)
	if floor_no > 12:
		finish_game(true, "The Tower Warden falls and dawn breaks over the kingdom. Run score banked!", "Tower Conquered!")
		return
	log_line = "You climb to floor " + str(floor_no) + "."
	_make_doors()

func _start_battle(boss: bool) -> void:
	phase = "battle"
	blocking = false
	if boss:
		var bhp: int = int(150.0 * _scale())
		enemy = {"name": "Tower Warden", "color": "#e4572e", "hp": bhp, "maxhp": bhp,
			"atk": int(19.0 * _scale()), "boss": true}
	else:
		var idx: int = clampi(floor_no - 1 + rng.randi_range(-1, 1), 0, MONSTERS.size() - 1)
		var m: Array = MONSTERS[idx]
		var ehp: int = int((float(m[2]) + float(floor_no) * 3.0) * _scale())
		enemy = {"name": str(m[0]), "color": str(m[1]), "hp": ehp, "maxhp": ehp,
			"atk": int((float(m[3]) + float(floor_no) * 0.7) * _scale()), "boss": false}
	_roll_intent()
	log_line = "A " + str(enemy["name"]) + " blocks the stairs!"
	play_sfx("hit", 0.8)

func _roll_intent() -> void:
	var roll: float = rng.randf()
	intent = "heavy" if roll < 0.3 else ("guard" if roll < 0.45 else "attack")

func _open_door(kind: String) -> void:
	play_sfx("click")
	match kind:
		"monster":
			_start_battle(false)
		"boss":
			_start_battle(true)
		"treasure":
			phase = "event"
			if rng.randf() < 0.25:
				var dmg: int = maxi(2, 8 - def)
				hp -= dmg
				event_text = "A mimic chest! It bites for " + str(dmg) + " damage before you pry it open."
				play_sfx("hit")
				add_shake(5.0)
			else:
				event_text = "A glittering chest, unguarded. Lucky!"
			_grant_loot()
			if hp <= 0:
				_die()
		"rest":
			phase = "event"
			var heal: int = int(float(max_hp) * 0.45)
			hp = mini(max_hp, hp + heal)
			event_text = "A quiet alcove with a warm fire. You recover " + str(heal) + " HP."
			play_sfx("match")
			burst(Vector2(W / 2.0, H * 0.42), col("accent2"), 18, 220.0)
		"trap":
			phase = "event"
			if rng.randf() < 0.5:
				var dmg2: int = maxi(3, 6 + floor_no - def)
				hp -= dmg2
				event_text = "Dart trap! You take " + str(dmg2) + " damage, but find a shortcut cache."
				play_sfx("hit")
				add_shake(6.0)
			else:
				event_text = "You spot the tripwire and slip past, looting the trap cache."
				play_sfx("pop")
			gold += 14 + floor_no * 2
			add_score(30)
			if hp <= 0:
				_die()
		"shop":
			phase = "shop"
			shop_items = [
				{"label": "Potion  15g", "kind": "potion", "cost": 15},
				{"label": "Heal 40  20g", "kind": "heal", "cost": 20},
				{"label": "Sharpen +3 ATK  30g", "kind": "atk", "cost": 30},
			]
			log_line = "A wandering merchant grins."

func _grant_loot() -> void:
	var g: int = rng.randi_range(12, 22) + floor_no * 3
	gold += g
	add_score(50)
	var roll: float = rng.randf()
	if roll < 0.34:
		var wi: int = clampi(int(floor_no / 3), 0, WEAPONS.size() - 1)
		var w: Array = WEAPONS[wi]
		if int(w[1]) + 9 > atk:
			atk = 9 + int(w[1])
			weapon = str(w[0])
			event_text += "\nNew weapon: " + weapon + " (ATK " + str(atk) + ")!"
	elif roll < 0.62:
		var ai: int = clampi(int(floor_no / 3), 0, ARMORS.size() - 1)
		var a: Array = ARMORS[ai]
		if int(a[1]) + 2 > def:
			def = 2 + int(a[1])
			armor = str(a[0])
			event_text += "\nNew armor: " + armor + " (DEF " + str(def) + ")!"
	elif roll < 0.82:
		potions += 1
		event_text += "\nFound a potion!"
	event_text += "\n+" + str(g) + " gold."
	play_sfx("coin")

func _die() -> void:
	hp = 0
	add_score(floor_no * 25)
	finish_game(false, "You fell on floor " + str(floor_no) + " with " + weapon + " in hand. The tower keeps its secrets... this time.", "Run Ended")

func _enemy_turn() -> void:
	if int(enemy["hp"]) <= 0:
		return
	if intent == "guard":
		var heal: int = int(float(enemy["maxhp"]) * 0.08)
		enemy["hp"] = mini(int(enemy["maxhp"]), int(enemy["hp"]) + heal)
		log_line = str(enemy["name"]) + " guards and recovers " + str(heal) + " HP."
		play_sfx("bounce", 0.7)
	else:
		var raw: int = int(enemy["atk"]) + rng.randi_range(-2, 2)
		if intent == "heavy":
			raw = int(float(raw) * 1.7)
		var dmg: int = maxi(1, raw - def)
		if blocking:
			dmg = maxi(1, dmg / 3)
		hp -= dmg
		log_line = str(enemy["name"]) + (" lands a HEAVY blow for " if intent == "heavy" else " hits for ") + str(dmg) + (" (blocked!)" if blocking else ".")
		play_sfx("hit", 0.85)
		add_shake(6.0 if intent == "heavy" and not blocking else 3.0)
		burst(Vector2(W * 0.3, H * 0.46), Color("#ff8a80"), 10, 200.0)
	blocking = false
	if hp <= 0:
		_die()
		return
	_roll_intent()

func _battle_action(action: String) -> void:
	if phase != "battle":
		return
	if action == "potion":
		if potions <= 0:
			set_hint("No potions left!")
			play_sfx("lose", 1.4)
			return
		potions -= 1
		var heal: int = int(float(max_hp) * 0.5)
		hp = mini(max_hp, hp + heal)
		log_line = "You drink a potion: +" + str(heal) + " HP."
		play_sfx("splash")
		burst(Vector2(W * 0.3, H * 0.46), col("accent2"), 14, 180.0)
	elif action == "block":
		blocking = true
		log_line = "You raise your shield..."
		play_sfx("bounce")
	else:
		var dmg: int = atk + rng.randi_range(-2, 3)
		if intent == "guard":
			dmg = maxi(1, dmg / 2)
		enemy["hp"] = int(enemy["hp"]) - dmg
		hero_lunge = 1.0
		foe_flash = 1.0
		log_line = "You strike for " + str(dmg) + " damage!"
		play_sfx("shoot", 0.9)
		burst(Vector2(W * 0.7, H * 0.42), col("accent"), 12, 240.0)
		if int(enemy["hp"]) <= 0:
			_win_battle()
			return
	_enemy_turn()

func _win_battle() -> void:
	var boss: bool = bool(enemy["boss"])
	add_score(300 if boss else 80 + floor_no * 10)
	burst(Vector2(W * 0.7, H * 0.42), col("accent"), 30, 340.0)
	play_sfx("explode", 1.1)
	if boss:
		add_score(hp * 5 + gold)
		finish_game(true, "The Tower Warden crumbles! You claim the Crown of Dawn with " + str(hp) + " HP to spare.", "Tower Conquered!")
		return
	phase = "event"
	event_text = "Victory over the " + str(enemy["name"]) + "!"
	_grant_loot()

func game_press(pos: Vector2) -> void:
	if phase == "doors":
		for i in door_rects.size():
			if Rect2(door_rects[i]).has_point(pos) and i < doors.size():
				_open_door(str(doors[i]["kind"]))
				return

func game_button(id: String) -> bool:
	match id:
		"atk_btn":
			_battle_action("attack")
			return true
		"block_btn":
			_battle_action("block")
			return true
		"potion_btn":
			_battle_action("potion")
			return true
		"continue":
			play_sfx("click")
			_next_floor()
			return true
		"leave_shop":
			play_sfx("click")
			_next_floor()
			return true
	if id.begins_with("buy_"):
		var i2: int = int(id.trim_prefix("buy_"))
		if i2 >= 0 and i2 < shop_items.size():
			var item: Dictionary = shop_items[i2]
			var cost: int = int(item["cost"])
			if gold < cost:
				set_hint("Not enough gold!")
				play_sfx("lose", 1.4)
			else:
				gold -= cost
				match str(item["kind"]):
					"potion":
						potions += 1
					"heal":
						hp = mini(max_hp, hp + 40)
					"atk":
						atk += 3
				log_line = "Bought: " + str(item["label"])
				play_sfx("coin")
				shop_items.remove_at(i2)
		return true
	return false

func game_update(delta: float) -> void:
	anim_t += delta
	hero_lunge = maxf(0.0, hero_lunge - delta * 3.0)
	foe_flash = maxf(0.0, foe_flash - delta * 3.0)

func setup_demo() -> void:
	score = 640
	floor_no = 6
	hp = 41
	max_hp = 60
	atk = 16
	def = 6
	gold = 87
	potions = 2
	weapon = "Knight Blade"
	armor = "Chain Mail"
	_start_battle(false)
	enemy["name"] = "Thorn Knight"
	enemy["color"] = "#4e9a51"
	enemy["hp"] = 34
	enemy["maxhp"] = 64
	intent = "heavy"
	log_line = "Thorn Knight winds up a HEAVY blow — block it!"

# ---------- drawing ----------
func _draw_hero(c: Vector2, r: float) -> void:
	var bob: float = sin(anim_t * 3.0) * r * 0.05
	c += Vector2(hero_lunge * r * 0.5, bob)
	draw_circle(c + Vector2(0, r * 0.95), r * 0.55, Color(0, 0, 0, 0.25))
	# cloak + body
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.9), c + Vector2(0, -r * 0.35), c + Vector2(r * 0.55, r * 0.9)]), Color("#3a6ea5"))
	rr(Rect2(c + Vector2(-r * 0.34, -r * 0.1), Vector2(r * 0.68, r * 0.85)), Color("#c0c8d4"), r * 0.16)
	draw_circle(c + Vector2(0, -r * 0.42), r * 0.34, Color("#f2c79b"))
	# helmet plume
	draw_arc(c + Vector2(0, -r * 0.42), r * 0.36, PI, TAU, 20, Color("#8d99ae"), r * 0.18)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.08, -r * 0.78), c + Vector2(r * 0.34, -r * 0.95), c + Vector2(r * 0.1, -r * 0.62)]), Color("#e4572e"))
	draw_circle(c + Vector2(-r * 0.12, -r * 0.4), r * 0.05, Color("#263238"))
	draw_circle(c + Vector2(r * 0.12, -r * 0.4), r * 0.05, Color("#263238"))
	# shield + sword
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.05), c + Vector2(-r * 0.4, -r * 0.05), c + Vector2(-r * 0.42, r * 0.55), c + Vector2(-r * 0.62, r * 0.8), c + Vector2(-r * 0.83, r * 0.55)]), Color("#ffb703"))
	draw_line(c + Vector2(r * 0.42, r * 0.25), c + Vector2(r * 1.05, -r * 0.55), Color("#e8f4ff"), r * 0.1)
	draw_line(c + Vector2(r * 0.32, r * 0.1), c + Vector2(r * 0.55, r * 0.38), Color("#8a5a2b"), r * 0.09)

func _draw_foe(c: Vector2, r: float, body: Color, boss: bool) -> void:
	var bob: float = sin(anim_t * 2.4 + 1.0) * r * 0.06
	c += Vector2(0, bob)
	if foe_flash > 0.4:
		body = body.lightened(0.5)
	draw_circle(c + Vector2(0, r * 0.95), r * 0.6, Color(0, 0, 0, 0.25))
	draw_circle(c + Vector2(0, r * 0.25), r * 0.72, body)
	draw_circle(c + Vector2(0, -r * 0.35), r * 0.5, body.lightened(0.12))
	# horns / ears
	for sgn in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(sgn * r * 0.38, -r * 0.68), c + Vector2(sgn * r * 0.72, -r * 1.05),
			c + Vector2(sgn * r * 0.62, -r * 0.45)]), Color("#f4ead5"))
	# angry eyes + fangs
	for sgn in [-1.0, 1.0]:
		draw_circle(c + Vector2(sgn * r * 0.2, -r * 0.38), r * 0.11, Color.WHITE)
		draw_circle(c + Vector2(sgn * r * 0.2, -r * 0.36), r * 0.055, Color("#263238"))
		draw_line(c + Vector2(sgn * r * 0.34, -r * 0.58), c + Vector2(sgn * r * 0.08, -r * 0.48), Color("#263238"), r * 0.07)
	draw_arc(c + Vector2(0, r * 0.02), r * 0.24, 0.15 * PI, 0.85 * PI, 16, Color("#263238"), r * 0.06)
	for i in 3:
		var fx: float = c.x + (float(i) - 1.0) * r * 0.16
		draw_colored_polygon(PackedVector2Array([Vector2(fx - r * 0.05, c.y + r * 0.14), Vector2(fx + r * 0.05, c.y + r * 0.14), Vector2(fx, c.y + r * 0.3)]), Color.WHITE)
	# claws
	for sgn in [-1.0, 1.0]:
		draw_circle(c + Vector2(sgn * r * 0.78, r * 0.45), r * 0.2, body.darkened(0.15))
	if boss:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-r * 0.42, -r * 0.78), c + Vector2(-r * 0.42, -r * 1.08), c + Vector2(-r * 0.14, -r * 0.88),
			c + Vector2(0, -r * 1.14), c + Vector2(r * 0.14, -r * 0.88), c + Vector2(r * 0.42, -r * 1.08),
			c + Vector2(r * 0.42, -r * 0.78)]), Color("#ffd60a"))

func _bar(rect: Rect2, frac: float, color: Color, label: String) -> void:
	rr(rect, Color(0, 0, 0, 0.5), rect.size.y / 2.0)
	rr(Rect2(rect.position, Vector2(maxf(rect.size.y, rect.size.x * clampf(frac, 0.0, 1.0)), rect.size.y)), color, rect.size.y / 2.0)
	text_center(label, rect.get_center(), 23.0 * S, Color.WHITE, rect.size.x)

func _door_icon(kind: String, c: Vector2, r: float) -> void:
	match kind:
		"monster", "boss":
			_draw_foe(c, r * 0.62, Color("#e4572e") if kind == "boss" else Color("#9b7ed9"), kind == "boss")
		"treasure":
			rr(Rect2(c + Vector2(-r * 0.7, -r * 0.1), Vector2(r * 1.4, r * 0.75)), Color("#8a5a2b"), r * 0.12)
			draw_arc(c + Vector2(0, -r * 0.08), r * 0.7, PI, TAU, 24, Color("#a9743f"), r * 0.34)
			rr(Rect2(c + Vector2(-r * 0.14, -r * 0.32), Vector2(r * 0.28, r * 0.55)), Color("#ffd60a"), r * 0.06)
			draw_circle(c + Vector2(0, r * 0.05), r * 0.09, Color("#8a5a2b"))
		"rest":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(r * 0.45, r * 0.35), c + Vector2(-r * 0.45, r * 0.35)]), Color("#ff8a3c"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.4), c + Vector2(r * 0.26, r * 0.35), c + Vector2(-r * 0.26, r * 0.35)]), Color("#ffd60a"))
			draw_line(c + Vector2(-r * 0.55, r * 0.6), c + Vector2(r * 0.55, r * 0.42), Color("#8a5a2b"), r * 0.16)
			draw_line(c + Vector2(-r * 0.55, r * 0.42), c + Vector2(r * 0.55, r * 0.6), Color("#6e4520"), r * 0.16)
		"trap":
			for i in 4:
				var x: float = c.x + (float(i) - 1.5) * r * 0.36
				draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.15, c.y + r * 0.6), Vector2(x + r * 0.15, c.y + r * 0.6), Vector2(x, c.y - r * 0.55)]), Color("#c0c8d4"))
			text_center("!", c + Vector2(0, -r * 0.78), r * 0.62, Color("#ff5252"), r)
		"shop":
			draw_circle(c + Vector2(0, 0), r * 0.62, Color("#ffd60a"))
			draw_arc(c, r * 0.46, 0, TAU, 28, Color("#e0a800"), r * 0.07)
			text_center("G", c, r * 0.72, Color("#8a5a2b"), r)

func game_draw() -> void:
	hud("SCORE  " + str(score), "FLOOR  " + str(mini(floor_no, 12)) + "/12")
	# hero status strip
	var sy: float = top_y() + 70.0 * S
	_bar(Rect2(margin(), sy, W - 2.0 * margin(), 40.0 * S), float(hp) / float(maxi(1, max_hp)),
		Color("#06d6a0") if hp > max_hp / 3 else Color("#ef5350"),
		"HP " + str(hp) + "/" + str(max_hp) + "   ATK " + str(atk) + "  DEF " + str(def) + "  GOLD " + str(gold) + "  POTIONS " + str(potions))
	text_center(weapon + "  •  " + armor, Vector2(W / 2.0, sy + 66.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), W - 60.0 * S)
	# tower progress pips
	for i in 12:
		var px: float = W / 2.0 + (float(i) - 5.5) * 40.0 * S
		var done: bool = i + 1 < floor_no
		var cur: bool = i + 1 == floor_no
		draw_circle(Vector2(px, sy + 102.0 * S), (13.0 if cur else 9.0) * S,
			col("accent") if cur else (col("accent2") if done else Color(1, 1, 1, 0.3)))
		if i == 11:
			text_center("★", Vector2(px, sy + 102.0 * S), 20.0 * S, Color("#7a2e0e"), 30.0 * S)
	var content_y: float = sy + 140.0 * S
	door_rects.clear()
	if phase == "doors":
		text_center("Choose a door, hero", Vector2(W / 2.0, content_y + 26.0 * S), 38.0 * S, Color.WHITE, W - 60.0 * S)
		var dw: float = (W - 2.0 * margin() - 36.0 * S) / 3.0
		var dh: float = 430.0 * S
		var names: Dictionary = {"monster": "MONSTER", "treasure": "TREASURE", "rest": "REST",
			"trap": "TRAP?", "shop": "SHOP", "boss": "BOSS"}
		for i in doors.size():
			var d: Dictionary = doors[i]
			var rect := Rect2(margin() + float(i) * (dw + 18.0 * S), content_y + 70.0 * S, dw, dh)
			var glow: float = 0.5 + 0.5 * sin(anim_t * 2.6 + float(i) * 2.1)
			rr(rect.grow(5.0 * S), Color(col("accent"), 0.12 + glow * 0.14), 26.0 * S)
			rr(rect, Color("#4a3428"), 22.0 * S, Color("#8a5a2b"), 4)
			rr(Rect2(rect.position + Vector2(14, 14) * S, rect.size - Vector2(28, 28) * S), Color("#5d4232"), 16.0 * S)
			for p in 3:
				var px2: float = rect.position.x + rect.size.x * (0.28 + 0.22 * float(p))
				draw_line(Vector2(px2, rect.position.y + 20.0 * S), Vector2(px2, rect.position.y + rect.size.y - 20.0 * S), Color(0, 0, 0, 0.25), 4.0 * S)
			_door_icon(str(d["kind"]), rect.get_center() + Vector2(0, -56.0 * S), 62.0 * S)
			draw_circle(rect.position + Vector2(rect.size.x - 34.0 * S, rect.size.y / 2.0 + 60.0 * S), 11.0 * S, Color("#ffd60a"))
			text_center(str(names[str(d["kind"])]), rect.get_center() + Vector2(0, 108.0 * S), 30.0 * S, Color.WHITE, dw - 12.0 * S)
			text_center(str(d["risk"]), rect.get_center() + Vector2(0, 148.0 * S), 23.0 * S, col("accent2"), dw - 12.0 * S)
			door_rects.append(rect)
		draw_wrapped(log_line, W / 2.0, content_y + 70.0 * S + dh + 52.0 * S, 27.0 * S, Color(1, 1, 1, 0.9), W - 3.0 * margin())
	elif phase == "battle":
		var boss: bool = bool(enemy.get("boss", false))
		_draw_hero(Vector2(W * 0.27, content_y + 240.0 * S), 92.0 * S)
		_draw_foe(Vector2(W * 0.73, content_y + 230.0 * S), (118.0 if boss else 100.0) * S, Color(str(enemy["color"])), boss)
		text_center(str(enemy["name"]), Vector2(W * 0.73, content_y + 66.0 * S), 34.0 * S, Color.WHITE, W * 0.44)
		_bar(Rect2(W * 0.73 - 130.0 * S, content_y + 92.0 * S, 260.0 * S, 34.0 * S),
			float(enemy["hp"]) / float(maxi(1, int(enemy["maxhp"]))), Color("#ef5350"),
			str(maxi(0, int(enemy["hp"]))) + " HP")
		# intent bubble
		var ib := Rect2(W * 0.73 - 150.0 * S, content_y + 372.0 * S, 300.0 * S, 54.0 * S)
		var intent_text: String = "INTENT: ATTACK" if intent == "attack" else ("INTENT: HEAVY! BLOCK!" if intent == "heavy" else "INTENT: GUARDING")
		rr(ib, Color("#e4572e") if intent == "heavy" else Color(0, 0, 0, 0.45), 27.0 * S, Color(1, 1, 1, 0.4), 2)
		text_center(intent_text, ib.get_center(), 25.0 * S, Color.WHITE, ib.size.x)
		draw_wrapped(log_line, W / 2.0, content_y + 478.0 * S, 27.0 * S, Color(1, 1, 1, 0.92), W - 3.0 * margin())
		var by: float = bottom_y() - 118.0 * S
		var bw: float = (W - 2.0 * margin() - 36.0 * S) / 3.0
		add_button("atk_btn", Rect2(margin(), by, bw, 104.0 * S), "⚔ ATTACK", Color("#e4572e"), Color.WHITE, 29.0)
		add_button("block_btn", Rect2(margin() + bw + 18.0 * S, by, bw, 104.0 * S), "🛡 BLOCK", Color("#3a6ea5"), Color.WHITE, 29.0)
		add_button("potion_btn", Rect2(margin() + 2.0 * (bw + 18.0 * S), by, bw, 104.0 * S),
			"🧪 POTION x" + str(potions), Color("#06d6a0") if potions > 0 else Color(0.4, 0.4, 0.45), Color.WHITE, 27.0)
	elif phase == "shop":
		_draw_foe(Vector2(W / 2.0, content_y + 150.0 * S), 84.0 * S, Color("#f4b942"), false)
		text_center("Wandering Merchant", Vector2(W / 2.0, content_y + 292.0 * S), 36.0 * S, Color.WHITE, W - 60.0 * S)
		text_center("Gold: " + str(gold), Vector2(W / 2.0, content_y + 336.0 * S), 28.0 * S, col("accent"), W - 60.0 * S)
		var by2: float = content_y + 380.0 * S
		for i in shop_items.size():
			var item: Dictionary = shop_items[i]
			add_button("buy_" + str(i), Rect2(margin() + 30.0 * S, by2, W - 2.0 * margin() - 60.0 * S, 84.0 * S),
				str(item["label"]), col("accent") if gold >= int(item["cost"]) else Color(0.4, 0.4, 0.45), Color("#3a2a00"), 31.0)
			by2 += 102.0 * S
		add_button("leave_shop", Rect2(margin() + 30.0 * S, bottom_y() - 104.0 * S, W - 2.0 * margin() - 60.0 * S, 92.0 * S),
			"CLIMB ON  ▶", Color("#06d6a0"), Color.WHITE, 33.0)
	else: # event
		_draw_hero(Vector2(W / 2.0, content_y + 190.0 * S), 100.0 * S)
		var pr := Rect2(margin() + 16.0 * S, content_y + 330.0 * S, W - 2.0 * margin() - 32.0 * S, 250.0 * S)
		panel(pr)
		draw_wrapped(event_text, W / 2.0, pr.position.y + 56.0 * S, 30.0 * S, Color.WHITE, pr.size.x - 64.0 * S, 1.3)
		add_button("continue", Rect2(margin() + 30.0 * S, bottom_y() - 104.0 * S, W - 2.0 * margin() - 60.0 * S, 92.0 * S),
			"CLIMB TO FLOOR " + str(mini(floor_no + 1, 12)) + "  ▶", col("accent"), Color("#3a2a00"), 32.0)
