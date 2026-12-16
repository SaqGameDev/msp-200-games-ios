extends "res://scripts/framework.gd"
# Ant Colony Defense — flip routing arrows at tunnel junctions to send soldier
# ants where the invaders are, and haul food home to hatch reinforcements.

var ants: Array = [] # {from,to,d,speed,hp,maxhp,carry,bite,walk}
var invaders: Array = [] # {from,to,d,speed,hp,maxhp,kind,walk,flash,blocked}
var crumbs: Array = [] # {p,amount}
var arrows: Dictionary = {}
var food: int = 46
var queen_hp: float = 100.0
var kills: int = 0
var needed: int = 22
var spawn_t: float = 0.0
var crumb_t: float = 0.0
var queen_flash: float = 0.0
var hatch_flash: float = 0.0

const HATCH_COST := 12
const MAX_ANTS := 14

func config() -> Dictionary:
	return {
		"title": "Ant Colony Defense",
		"tagline": "Flip the tunnel arrows. Command the colony!",
		"howto": "Beetles and spiders are invading your underground nest through two surface holes, hunting the queen at the bottom. Your soldier ants march out from the queen chamber on their own — you command them with the routing arrows.\n\nTap any junction to flip its arrow: ants arriving there will follow the new direction. Send them to intercept invaders before they reach the queen! Ants bite automatically when they meet an enemy.\n\nDropped invaders and scattered crumbs are food. Ants that pick up food carry it home on their own. Spend 12 food with the HATCH button (or SPACE) for another soldier. Reach the defeat quota before queen health hits zero!",
		"seed": 7505, "sfx_base": 440.0,
		"music_notes": [261.6, 329.6, 392.0, 329.6, 440.0, 392.0],
		"palette": {"bg_top": Color("#4a2c14"), "bg_bottom": Color("#2a180a"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#33200f")},
		"over_demo": "The queen rests safe in her chamber while the colony feasts on crumbs.",
	}

func node_pos(id: String) -> Vector2:
	var y0 := top_y()
	match id:
		"E1": return Vector2(112.0 * S, y0 + 148.0 * S)
		"E2": return Vector2(608.0 * S, y0 + 148.0 * S)
		"J1": return Vector2(112.0 * S, y0 + 392.0 * S)
		"J2": return Vector2(360.0 * S, y0 + 326.0 * S)
		"J3": return Vector2(608.0 * S, y0 + 392.0 * S)
		"J4": return Vector2(202.0 * S, y0 + 640.0 * S)
		"J5": return Vector2(518.0 * S, y0 + 640.0 * S)
		"J6": return Vector2(360.0 * S, y0 + 826.0 * S)
		_: return Vector2(360.0 * S, y0 + 1006.0 * S)

func neighbors(id: String) -> Array:
	match id:
		"E1": return ["J1"]
		"E2": return ["J3"]
		"J1": return ["E1", "J2", "J4"]
		"J2": return ["J1", "J3", "J4", "J5"]
		"J3": return ["E2", "J2", "J5"]
		"J4": return ["J1", "J2", "J6"]
		"J5": return ["J3", "J2", "J6"]
		"J6": return ["J4", "J5", "Q"]
		_: return ["J6"]

func queen_dist(id: String) -> int:
	match id:
		"Q": return 0
		"J6": return 1
		"J4", "J5": return 2
		"J1", "J2", "J3": return 3
		_: return 4

func edges() -> Array:
	return [["E1", "J1"], ["E2", "J3"], ["J1", "J2"], ["J2", "J3"], ["J1", "J4"],
		["J3", "J5"], ["J2", "J4"], ["J2", "J5"], ["J4", "J6"], ["J5", "J6"], ["J6", "Q"]]

func ent_pos(e: Dictionary) -> Vector2:
	var a := node_pos(str(e["from"]))
	var b := node_pos(str(e["to"]))
	var seg := a.distance_to(b)
	return a.lerp(b, clampf(float(e["d"]) / maxf(seg, 0.001), 0.0, 1.0))

func ent_dir(e: Dictionary) -> Vector2:
	var d := node_pos(str(e["to"])) - node_pos(str(e["from"]))
	return d.normalized() if d.length() > 0.01 else Vector2.RIGHT

func game_start() -> void:
	needed = 16 + level * 6
	kills = 0
	food = 42 + level * 6
	queen_hp = 100.0
	spawn_t = 1.2
	crumb_t = 2.0
	queen_flash = 0.0
	hatch_flash = 0.0
	arrows = {"J1": "E1", "J2": "J1", "J3": "E2", "J4": "J1", "J5": "J3", "J6": "J4"}
	ants.clear()
	invaders.clear()
	crumbs.clear()
	for i in 4:
		_hatch(true)
	# stagger the starting soldiers up the tunnels
	var starts := [["J6", "J4", 0.4], ["J4", "J1", 0.5], ["J6", "J5", 0.3], ["J5", "J3", 0.55]]
	for i in mini(ants.size(), starts.size()):
		ants[i]["from"] = starts[i][0]
		ants[i]["to"] = starts[i][1]
		var seg := node_pos(str(starts[i][0])).distance_to(node_pos(str(starts[i][1])))
		ants[i]["d"] = seg * float(starts[i][2])
	_drop_crumb(node_pos("J2") + Vector2(30, 20) * S, 10)
	_drop_crumb(node_pos("J4") + Vector2(-26, 30) * S, 10)
	set_hint("Tap a junction to flip where your ants march!")

func _hatch(free: bool = false) -> void:
	if ants.size() >= MAX_ANTS:
		if not free:
			floater(node_pos("Q") + Vector2(0, -120) * S, "COLONY FULL!", col("accent2"))
		return
	if not free:
		if food < HATCH_COST:
			play_sfx("hit", 0.6)
			floater(node_pos("Q") + Vector2(0, -120) * S, "NEED 12 FOOD", Color("#ff8a8a"))
			return
		food -= HATCH_COST
		play_sfx("pop", 1.3)
		hatch_flash = 0.5
		burst(node_pos("Q") + Vector2(0, -40) * S, col("accent2"), 14, 200.0)
		floater(node_pos("Q") + Vector2(0, -124) * S, "SOLDIER HATCHED!", col("accent2"))
	var hp := 34.0 + level * 4.0
	ants.append({"from": "Q", "to": "J6", "d": 0.0, "speed": (118.0 + rng.randf_range(0.0, 18.0)) * S,
		"hp": hp, "maxhp": hp, "carry": 0, "bite": 0.0, "walk": rng.randf() * TAU})

func _drop_crumb(at: Vector2, amount: int) -> void:
	crumbs.append({"p": at, "amount": amount})

func _spawn_invader() -> void:
	var roll := rng.randf()
	var kind := "beetle"
	var hp := 46.0 + level * 11.0
	var speed := (46.0 + level * 3.5 + rng.randf_range(0.0, 8.0)) * S
	if roll > 0.84:
		kind = "spider"
		hp = 62.0 + level * 14.0
		speed *= 1.35
	elif roll > 0.6:
		kind = "armored"
		hp = 110.0 + level * 26.0
		speed *= 0.62
	var entry := "E1" if rng.randf() < 0.5 else "E2"
	invaders.append({"from": entry, "to": str(neighbors(entry)[0]), "d": 0.0, "speed": speed,
		"hp": hp, "maxhp": hp, "kind": kind, "walk": rng.randf() * TAU, "flash": 0.0, "blocked": false})

func _ant_next(ant: Dictionary, at: String) -> String:
	if at == "Q":
		return "J6"
	if at == "E1" or at == "E2":
		return str(neighbors(at)[0])
	if int(ant["carry"]) > 0:
		var best := ""
		var best_d := 99
		for nb in neighbors(at):
			if queen_dist(str(nb)) < best_d:
				best_d = queen_dist(str(nb))
				best = str(nb)
		return best
	return str(arrows.get(at, "J6"))

func _invader_next(at: String) -> String:
	var options: Array = []
	var best_d := 99
	for nb in neighbors(at):
		var dd := queen_dist(str(nb))
		if dd < best_d:
			best_d = dd
			options = [str(nb)]
		elif dd == best_d:
			options.append(str(nb))
	return str(options[rng.randi_range(0, options.size() - 1)])

func _advance(e: Dictionary, delta: float) -> bool:
	# returns true when the entity arrives at its target node
	var seg := node_pos(str(e["from"])).distance_to(node_pos(str(e["to"])))
	e["d"] = float(e["d"]) + float(e["speed"]) * delta
	e["walk"] = float(e["walk"]) + delta * 11.0
	if float(e["d"]) >= seg:
		e["from"] = e["to"]
		e["d"] = 0.0
		return true
	return false

func game_update(delta: float) -> void:
	queen_flash = maxf(0.0, queen_flash - delta * 2.0)
	hatch_flash = maxf(0.0, hatch_flash - delta * 2.0)
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + invaders.size() < needed:
		spawn_t = maxf(1.1, 3.1 - level * 0.26) * rng.randf_range(0.75, 1.25)
		_spawn_invader()
		if level >= 3 and rng.randf() < 0.28:
			_spawn_invader()
	crumb_t -= delta
	if crumb_t <= 0.0:
		crumb_t = rng.randf_range(4.5, 7.0)
		if crumbs.size() < 6:
			var spots := ["J1", "J2", "J3", "J4", "J5", "J6"]
			var spot: String = spots[rng.randi_range(0, spots.size() - 1)]
			_drop_crumb(node_pos(spot) + Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(-24.0, 34.0)) * S, 10)
	# who is fighting whom
	for inv in invaders:
		inv["blocked"] = false
		inv["flash"] = maxf(0.0, float(inv["flash"]) - delta)
	var fighting_ants: Array = []
	for ant in ants:
		var ap := ent_pos(ant)
		var foe: Dictionary = {}
		var foe_dist := 56.0 * S
		for inv in invaders:
			var d := ap.distance_to(ent_pos(inv))
			if d < foe_dist:
				foe_dist = d
				foe = inv
		if not foe.is_empty():
			fighting_ants.append(ant)
			foe["blocked"] = true
			ant["bite"] = float(ant["bite"]) - delta
			if float(ant["bite"]) <= 0.0:
				ant["bite"] = 0.42
				var dmg := 11.0 + level * 1.4
				if str(foe["kind"]) == "armored":
					dmg *= 0.55
				foe["hp"] = float(foe["hp"]) - dmg
				foe["flash"] = 0.14
				play_sfx("hit", rng.randf_range(1.3, 1.6))
				burst(ent_pos(foe) + Vector2(0, -18) * S, col("accent"), 6, 170.0)
			# the invader bites back
			var bite_dps := 7.0 + level * 1.1
			if str(foe["kind"]) == "spider":
				bite_dps *= 1.5
			elif str(foe["kind"]) == "armored":
				bite_dps *= 0.7
			ant["hp"] = float(ant["hp"]) - bite_dps * delta
		elif int(ant["carry"]) <= 0:
			# pick up a crumb we walk over
			var taken: Array = []
			for crumb in crumbs:
				if ap.distance_to(Vector2(crumb["p"])) < 40.0 * S:
					ant["carry"] = int(crumb["amount"])
					taken.append(crumb)
					play_sfx("pop", 1.5)
					floater(ap + Vector2(0, -52) * S, "FOOD! Heading home", col("accent2"))
					break
			for crumb in taken:
				crumbs.erase(crumb)
	# move ants
	var dead_ants: Array = []
	for ant in ants:
		if float(ant["hp"]) <= 0.0:
			dead_ants.append(ant)
			burst(ent_pos(ant), Color("#a9714b"), 12, 200.0)
			floater(ent_pos(ant) + Vector2(0, -48) * S, "Soldier down!", Color("#ff8a8a"))
			play_sfx("lose", 1.7)
			continue
		if fighting_ants.has(ant):
			continue
		if _advance(ant, delta):
			var at := str(ant["from"])
			if at == "Q" and int(ant["carry"]) > 0:
				food += int(ant["carry"])
				add_score(30)
				play_sfx("coin", 1.3)
				floater(node_pos("Q") + Vector2(0, -118) * S, "+" + str(int(ant["carry"])) + " FOOD", col("accent2"))
				ant["carry"] = 0
				ant["hp"] = minf(float(ant["maxhp"]), float(ant["hp"]) + 14.0)
			ant["to"] = _ant_next(ant, at)
	for ant in dead_ants:
		ants.erase(ant)
	# move invaders
	var dead_inv: Array = []
	for inv in invaders:
		if float(inv["hp"]) <= 0.0:
			dead_inv.append(inv)
			kills += 1
			var pts := 75
			var drop := 12
			if str(inv["kind"]) == "armored":
				pts = 130
				drop = 18
			elif str(inv["kind"]) == "spider":
				pts = 105
				drop = 14
			add_score(pts)
			_drop_crumb(ent_pos(inv), drop)
			play_sfx("explode", rng.randf_range(1.2, 1.45))
			burst(ent_pos(inv), Color("#7cb342"), 16, 250.0)
			floater(ent_pos(inv) + Vector2(0, -62) * S, "+" + str(pts) + "  food dropped!", col("accent2"))
			continue
		if bool(inv["blocked"]):
			continue
		if _advance(inv, delta):
			var at := str(inv["from"])
			if at == "Q":
				dead_inv.append(inv)
				var dmg := 10.0
				if str(inv["kind"]) == "armored":
					dmg = 18.0
				elif str(inv["kind"]) == "spider":
					dmg = 13.0
				queen_hp -= dmg
				queen_flash = 1.0
				add_shake(12.0)
				play_sfx("explode", 0.8)
				burst(node_pos("Q") + Vector2(0, -40) * S, Color("#ff7847"), 26, 340.0)
				floater(node_pos("Q") + Vector2(0, -140) * S, "QUEEN -" + str(int(dmg)) + "!", Color("#ff8a8a"))
			else:
				inv["to"] = _invader_next(at)
	for inv in dead_inv:
		invaders.erase(inv)
	if queen_hp <= 0.0:
		queen_hp = 0.0
		add_shake(18.0)
		finish_game(false, "The queen's chamber fell after " + str(kills) + " invaders were stopped. The colony will rebuild!")
		return
	if kills >= needed:
		add_score(int(queen_hp) * 5 + food * 2 + ants.size() * 20)
		finish_game(true, "Tunnels clear! The queen is safe at " + str(int(queen_hp)) + "% with " + str(ants.size()) + " soldiers standing guard.")

func game_press(p: Vector2) -> void:
	for jid in ["J1", "J2", "J3", "J4", "J5", "J6"]:
		if p.distance_to(node_pos(jid)) < 62.0 * S:
			var options: Array = []
			for nb in neighbors(jid):
				if str(nb) != "Q":
					options.append(str(nb))
			var cur := options.find(str(arrows.get(jid, options[0])))
			arrows[jid] = options[(cur + 1) % options.size()]
			play_sfx("click", 1.35)
			burst(node_pos(jid), col("accent2"), 10, 180.0)
			floater(node_pos(jid) + Vector2(0, -66) * S, "Ants → " + _node_name(str(arrows[jid])), col("accent2"))
			return

func _node_name(id: String) -> String:
	match id:
		"E1": return "west hole"
		"E2": return "east hole"
		"J1": return "west tunnel"
		"J2": return "crossroads"
		"J3": return "east tunnel"
		"J4": return "lower west"
		"J5": return "lower east"
		"J6": return "queen guard"
		_: return "queen"

func game_button(id: String) -> bool:
	if id == "hatch":
		if state == State.PLAY:
			_hatch()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if pressed and k == KEY_SPACE:
		_hatch()

func setup_demo() -> void:
	score = 1240
	kills = 11
	food = 58
	queen_hp = 90.0
	arrows = {"J1": "E1", "J2": "J3", "J3": "E2", "J4": "J2", "J5": "J3", "J6": "J5"}
	ants.clear()
	var ant_spec := [
		["J1", "E1", 0.45, 0], ["J2", "J3", 0.5, 0], ["J3", "E2", 0.35, 0],
		["J4", "J2", 0.6, 0], ["J5", "J6", 0.45, 12], ["J6", "J5", 0.3, 0],
		["J1", "J2", 0.25, 10],
	]
	for s in ant_spec:
		var seg := node_pos(str(s[0])).distance_to(node_pos(str(s[1])))
		ants.append({"from": str(s[0]), "to": str(s[1]), "d": seg * float(s[2]),
			"speed": 122.0 * S, "hp": 38.0, "maxhp": 38.0, "carry": int(s[3]),
			"bite": 0.2, "walk": float(s[2]) * 20.0})
	invaders.clear()
	var inv_spec := [
		["E1", "J1", 0.55, "beetle", 0.8], ["E2", "J3", 0.4, "spider", 1.0],
		["J2", "J5", 0.45, "armored", 0.7], ["J4", "J6", 0.3, "beetle", 0.55],
	]
	for s in inv_spec:
		var seg := node_pos(str(s[0])).distance_to(node_pos(str(s[1])))
		var hp := 90.0 * float(s[4])
		invaders.append({"from": str(s[0]), "to": str(s[1]), "d": seg * float(s[2]),
			"speed": 48.0 * S, "hp": hp, "maxhp": 90.0, "kind": str(s[3]),
			"walk": float(s[2]) * 16.0, "flash": 0.0, "blocked": false})
	crumbs.clear()
	_drop_crumb(node_pos("J2") + Vector2(-40, 26) * S, 10)
	_drop_crumb(node_pos("J5") + Vector2(38, -20) * S, 12)
	_drop_crumb(node_pos("J6") + Vector2(-52, 16) * S, 10)

func _draw_ant(p: Vector2, dirv: Vector2, sc: float, carrying: bool, walk: float) -> void:
	var side := Vector2(-dirv.y, dirv.x)
	# legs
	for i in 3:
		for sgn in [-1.0, 1.0]:
			var hip := p + dirv * (6.0 - i * 9.0) * S * sc
			var foot: Vector2 = hip + side * sgn * 24.0 * S * sc + dirv * sin(walk * 2.0 + i * 2.1 + (0.0 if sgn > 0.0 else PI)) * 9.0 * S * sc
			draw_line(hip, foot, Color("#3b2410"), 4.5 * S * sc)
	# abdomen, thorax, head
	draw_circle(p - dirv * 22.0 * S * sc, 17.0 * S * sc, Color("#8a4b1f"))
	draw_circle(p - dirv * 27.0 * S * sc, 11.0 * S * sc, Color("#a85f27"))
	for i in 3:
		draw_arc(p - dirv * 22.0 * S * sc, (7.0 + i * 5.0) * S * sc, 0, TAU, 24, Color(0, 0, 0, 0.18), 2.5 * S * sc)
	draw_circle(p, 11.0 * S * sc, Color("#6d3a15"))
	var head := p + dirv * 20.0 * S * sc
	draw_circle(head, 13.0 * S * sc, Color("#8a4b1f"))
	# mandibles + antennae + eye
	for sgn in [-1.0, 1.0]:
		draw_line(head + dirv * 10.0 * S * sc + side * sgn * 6.0 * S * sc,
			head + dirv * 24.0 * S * sc + side * sgn * 13.0 * S * sc, Color("#3b2410"), 4.0 * S * sc)
		var ant_tip: Vector2 = head + dirv * 16.0 * S * sc + side * sgn * 20.0 * S * sc
		draw_line(head + side * sgn * 6.0 * S * sc, ant_tip, Color("#3b2410"), 3.5 * S * sc)
		draw_circle(ant_tip, 3.5 * S * sc, Color("#3b2410"))
	draw_circle(head + side * 6.0 * S * sc + dirv * 4.0 * S * sc, 3.6 * S * sc, Color("#1a0f06"))
	if carrying:
		var crumb_p := head + dirv * 30.0 * S * sc
		draw_circle(crumb_p, 13.0 * S * sc, Color("#e8c877"))
		draw_circle(crumb_p + Vector2(-5, -5) * S * sc, 7.0 * S * sc, Color("#f5dfa0"))
		draw_circle(crumb_p + Vector2(4, 3) * S * sc, 3.0 * S * sc, Color("#b98a3e"))

func _draw_invader(inv: Dictionary) -> void:
	var p := ent_pos(inv)
	var dirv := ent_dir(inv)
	var side := Vector2(-dirv.y, dirv.x)
	var kind := str(inv["kind"])
	var sc := 1.35 if kind == "armored" else (1.15 if kind == "spider" else 1.1)
	# legs
	var leg_count := 4 if kind == "spider" else 3
	for i in leg_count:
		for sgn in [-1.0, 1.0]:
			var hip := p + dirv * (14.0 - i * 11.0) * S * sc
			var knee: Vector2 = hip + side * sgn * 30.0 * S * sc - Vector2(0, 12) * S * sc
			var foot: Vector2 = knee + side * sgn * 14.0 * S * sc + Vector2(0, 26) * S * sc
			draw_line(hip, knee, Color("#263238"), 5.0 * S * sc)
			draw_line(knee, foot, Color("#263238"), 4.0 * S * sc)
	var body := Color("#37474f")
	if kind == "spider":
		body = Color("#4a235a")
	elif kind == "armored":
		body = Color("#546e7a")
	if float(inv["flash"]) > 0.0:
		body = Color.WHITE
	if kind == "spider":
		draw_circle(p - dirv * 20.0 * S * sc, 24.0 * S * sc, body)
		draw_circle(p - dirv * 20.0 * S * sc, 13.0 * S * sc, Color("#7d3c98"))
		draw_circle(p + dirv * 12.0 * S * sc, 15.0 * S * sc, body.darkened(0.15))
		for o in [Vector2(8, -6), Vector2(12, 2), Vector2(6, 8)]:
			draw_circle(p + dirv * 12.0 * S * sc + side * o.y * S + dirv * o.x * S * 0.4, 3.4 * S, Color("#ff4757"))
	else:
		# beetle shell with wing split + spots
		draw_circle(p - dirv * 6.0 * S * sc, 27.0 * S * sc, body)
		draw_circle(p - dirv * 12.0 * S * sc + side * -10.0 * S * sc, 12.0 * S * sc, body.lightened(0.18))
		draw_line(p - dirv * 32.0 * S * sc, p + dirv * 16.0 * S * sc, Color(0, 0, 0, 0.4), 4.0 * S * sc)
		for o in [Vector2(-16, -13), Vector2(-4, 14), Vector2(6, -15)]:
			draw_circle(p + dirv * o.x * S * sc + side * o.y * S * sc, 5.5 * S * sc, Color("#e63946"))
		draw_circle(p + dirv * 24.0 * S * sc, 14.0 * S * sc, body.darkened(0.2))
		# horn
		draw_line(p + dirv * 34.0 * S * sc, p + dirv * 52.0 * S * sc - Vector2(0, 14) * S * sc, Color("#263238"), 6.0 * S * sc)
		draw_circle(p + dirv * 28.0 * S * sc + side * 6.0 * S * sc, 3.6 * S, Color("#ff4757"))
		if kind == "armored":
			draw_arc(p - dirv * 6.0 * S * sc, 30.0 * S * sc, 0, TAU, 36, Color("#90a4ae"), 7.0 * S * sc)
			draw_arc(p - dirv * 6.0 * S * sc, 20.0 * S * sc, 0, TAU, 32, Color("#b0bec5"), 5.0 * S * sc)
	var frac := clampf(float(inv["hp"]) / maxf(1.0, float(inv["maxhp"])), 0.0, 1.0)
	var bw := 56.0 * S * sc
	rr(Rect2(p + Vector2(-bw / 2.0, -62.0 * S * sc), Vector2(bw, 9.0 * S)), Color(0, 0, 0, 0.5), 4.0 * S)
	rr(Rect2(p + Vector2(-bw / 2.0 + 1.5 * S, -62.0 * S * sc + 1.5 * S), Vector2((bw - 3.0 * S) * frac, 6.0 * S)),
		Color("#2ee66b") if frac > 0.4 else Color("#ff4757"), 3.0 * S)

func _draw_queen() -> void:
	var c := node_pos("Q")
	# chamber
	draw_circle(c + Vector2(0, -6) * S, 104.0 * S, Color(0.24, 0.14, 0.07, 0.95))
	draw_arc(c + Vector2(0, -6) * S, 104.0 * S, 0, TAU, 56, Color(0.55, 0.36, 0.18, 0.9), 8.0 * S)
	# eggs
	for i in 7:
		var a := i * 0.9
		var ep := c + Vector2(cos(a) * 74.0, 34.0 + sin(a) * 26.0) * S
		draw_circle(ep, 13.0 * S, Color("#fff3e0"))
		draw_circle(ep + Vector2(-4, -4) * S, 6.0 * S, Color.WHITE)
	if hatch_flash > 0.0:
		draw_circle(c + Vector2(0, -30) * S, 70.0 * S, Color(col("accent2"), hatch_flash * 0.4))
	# the queen herself, facing up the tunnel
	_draw_ant(c + Vector2(0, 6) * S, Vector2.UP, 2.05, false, time * 2.0)
	# crown
	var crown := c + Vector2(0, -52) * S
	draw_colored_polygon(PackedVector2Array([
		crown + Vector2(-22, 8) * S, crown + Vector2(-22, -14) * S, crown + Vector2(-8, 0) * S,
		crown + Vector2(0, -20) * S, crown + Vector2(8, 0) * S, crown + Vector2(22, -14) * S,
		crown + Vector2(22, 8) * S]), col("accent2"))
	draw_circle(crown + Vector2(0, -4) * S, 5.0 * S, Color("#e63946"))
	text_center("QUEEN", c + Vector2(0, 92) * S, 24.0 * S, Color(1, 1, 1, 0.85), 160.0 * S)
	if queen_flash > 0.0:
		draw_circle(c + Vector2(0, -6) * S, 104.0 * S, Color(1, 0.3, 0.2, queen_flash * 0.35))

func game_draw() -> void:
	# soil strata + pebbles
	for i in 7:
		var y := top_y() + (110.0 + i * 150.0) * S
		rr(Rect2(-8.0 * S, y, W + 16.0 * S, 74.0 * S), Color(1, 1, 1, 0.03 if i % 2 == 0 else 0.0), 20.0 * S)
	var r := RandomNumberGenerator.new()
	r.seed = 7505
	for i in 70:
		var p := Vector2(r.randf() * W, top_y() + 110.0 * S + r.randf() * 980.0 * S)
		draw_circle(p, r.randf_range(3.0, 8.0) * S, Color(0, 0, 0, 0.18))
	# surface grass strip
	rr(Rect2(-8.0 * S, top_y() + 78.0 * S, W + 16.0 * S, 62.0 * S), Color("#3e8e4f"), 14.0 * S)
	for i in 26:
		var gx := (14.0 + i * 28.0) * S
		var sway := sin(time * 2.4 + i * 1.3) * 5.0 * S
		draw_line(Vector2(gx, top_y() + 86.0 * S), Vector2(gx + sway, top_y() + 56.0 * S), Color("#57b368"), 5.0 * S)
	for i in 5:
		var fx := (80.0 + i * 150.0) * S
		draw_circle(Vector2(fx, top_y() + 96.0 * S), 8.0 * S, [Color("#ff8ac2"), Color("#ffd60a"), Color.WHITE][i % 3])
		draw_circle(Vector2(fx, top_y() + 96.0 * S), 3.5 * S, Color("#e67e22"))
	# tunnels
	for e in edges():
		var a := node_pos(str(e[0]))
		var b := node_pos(str(e[1]))
		draw_line(a, b, Color(0.35, 0.22, 0.11, 0.95), 62.0 * S)
	for e in edges():
		var a := node_pos(str(e[0]))
		var b := node_pos(str(e[1]))
		draw_line(a, b, Color(0.16, 0.09, 0.045, 0.98), 46.0 * S)
	# entrance holes
	for eid in ["E1", "E2"]:
		var p := node_pos(eid)
		draw_circle(p, 40.0 * S, Color(0.16, 0.09, 0.045))
		draw_arc(p, 40.0 * S, PI, TAU, 28, Color("#6d4c2f"), 9.0 * S)
		text_center("⚠", p + Vector2(0, -58) * S, 30.0 * S, Color("#ff8a8a"))
	_draw_queen()
	# junction chambers + routing arrows
	for jid in ["J1", "J2", "J3", "J4", "J5", "J6"]:
		var p := node_pos(jid)
		draw_circle(p, 44.0 * S, Color(0.2, 0.12, 0.06, 0.95))
		var pulse := 0.5 + 0.35 * sin(time * 3.2 + p.x * 0.01 + p.y * 0.01)
		draw_arc(p, 44.0 * S, 0, TAU, 40, Color(col("accent2"), pulse), 4.5 * S)
		var target := node_pos(str(arrows.get(jid, "J6")))
		var dirv := (target - p).normalized()
		var side := Vector2(-dirv.y, dirv.x)
		var tail := p - dirv * 16.0 * S
		var tip := p + dirv * 34.0 * S
		draw_line(tail, tip, col("accent2"), 11.0 * S)
		draw_colored_polygon(PackedVector2Array([
			tip + dirv * 18.0 * S, tip + side * 15.0 * S, tip - side * 15.0 * S]), col("accent2"))
		draw_circle(p, 7.0 * S, Color("#5d3a17"))
	# crumbs
	for crumb in crumbs:
		var p: Vector2 = crumb["p"]
		draw_circle(p + Vector2(0, 6) * S, 15.0 * S, Color(0, 0, 0, 0.25))
		draw_circle(p, 14.0 * S, Color("#e8c877"))
		draw_circle(p + Vector2(-5, -5) * S, 8.0 * S, Color("#f5dfa0"))
		draw_circle(p + Vector2(5, 4) * S, 3.5 * S, Color("#b98a3e"))
	# creatures
	for inv in invaders:
		_draw_invader(inv)
	for ant in ants:
		var p := ent_pos(ant)
		_draw_ant(p, ent_dir(ant), 1.0, int(ant["carry"]) > 0, float(ant["walk"]))
		if float(ant["hp"]) < float(ant["maxhp"]) * 0.55:
			var frac := clampf(float(ant["hp"]) / maxf(1.0, float(ant["maxhp"])), 0.0, 1.0)
			rr(Rect2(p + Vector2(-24, -52) * S, Vector2(48.0 * S, 8.0 * S)), Color(0, 0, 0, 0.5), 4.0 * S)
			rr(Rect2(p + Vector2(-22.5, -50.5) * S, Vector2(45.0 * S * frac, 5.0 * S)), Color("#ffb703"), 2.5 * S)
	# HUD
	hud("SCORE  " + str(score), "STOPPED " + str(kills) + "/" + str(needed))
	chip(Rect2(W - margin() - 252.0 * S, top_y(), 180.0 * S, 54.0 * S), "FOOD  " + str(food), 25.0)
	var hb := Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 28.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 14.0 * S)
	var hc := Color("#2ee66b") if queen_hp > 45.0 else (Color("#ffb703") if queen_hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * queen_hp / 100.0, hb.size.y - 6.0 * S)), hc, 11.0 * S)
	text_center("QUEEN " + str(int(queen_hp)) + "%", hb.get_center(), 21.0 * S, Color.WHITE, hb.size.x)
	chip(Rect2(W - margin() - 252.0 * S, top_y() + 66.0 * S, 180.0 * S, 46.0 * S),
		"ANTS  " + str(ants.size()) + "/" + str(MAX_ANTS), 23.0)
	text_center("Level " + str(level), Vector2(W * 0.5, top_y() + 80.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), 200.0 * S)
	# hatch button
	var bw := W - 2.0 * margin()
	var by := bottom_y() - 176.0 * S
	add_button("hatch", Rect2(margin(), by, bw, 72.0 * S),
		"🐜  HATCH SOLDIER  •  12 FOOD",
		col("accent") if food >= HATCH_COST and ants.size() < MAX_ANTS else Color(0.2, 0.13, 0.07, 0.85),
		Color.WHITE, 31.0)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#3a2210"))
	# soil + grass cap
	draw_circle(c + Vector2(0, r * 0.35), r * 0.92, Color(0.32, 0.2, 0.1, 0.95))
	rr(Rect2(c.x - r * 1.02, c.y - r * 1.02, r * 2.04, r * 0.42), Color("#3e8e4f"), r * 0.1)
	for i in 7:
		var gx := c.x - r * 0.85 + i * r * 0.28
		draw_line(Vector2(gx, c.y - r * 0.95), Vector2(gx + r * 0.06, c.y - r * 1.18), Color("#57b368"), r * 0.045)
	# tunnel network
	var j1 := c + Vector2(-r * 0.55, -r * 0.28)
	var j2 := c + Vector2(r * 0.05, -r * 0.42)
	var j3 := c + Vector2(r * 0.58, -r * 0.24)
	var j4 := c + Vector2(-r * 0.3, r * 0.3)
	var queen := c + Vector2(r * 0.12, r * 0.72)
	for pair in [[c + Vector2(-r * 0.72, -r * 0.72), j1], [c + Vector2(r * 0.78, -r * 0.72), j3],
			[j1, j2], [j2, j3], [j1, j4], [j2, j4], [j3, queen], [j4, queen]]:
		draw_line(pair[0], pair[1], Color(0.16, 0.09, 0.045), r * 0.17)
	for p in [j1, j2, j3, j4]:
		draw_circle(p, r * 0.15, Color(0.2, 0.12, 0.06))
		draw_arc(p, r * 0.15, 0, TAU, 28, Color(col("accent2"), 0.8), r * 0.035)
	# routing arrow at crossroads
	var dirv := (j3 - j2).normalized()
	var side := Vector2(-dirv.y, dirv.x)
	draw_line(j2 - dirv * r * 0.06, j2 + dirv * r * 0.14, col("accent2"), r * 0.06)
	draw_colored_polygon(PackedVector2Array([
		j2 + dirv * r * 0.24, j2 + dirv * r * 0.12 + side * r * 0.08,
		j2 + dirv * r * 0.12 - side * r * 0.08]), col("accent2"))
	# entrance holes
	for o in [Vector2(-0.72, -0.72), Vector2(0.78, -0.72)]:
		draw_circle(c + o * r, r * 0.14, Color(0.12, 0.07, 0.03))
	# soldier ant mid-tunnel carrying a crumb
	_draw_ant(c + Vector2(-r * 0.44, r * 0.02), Vector2(0.7, 0.7).normalized(), r / 95.0, true, 1.0)
	# beetle invader
	var bp := c + Vector2(r * 0.62, -r * 0.5)
	draw_circle(bp, r * 0.19, Color("#37474f"))
	draw_line(bp + Vector2(-r * 0.16, -r * 0.1), bp + Vector2(r * 0.14, r * 0.12), Color(0, 0, 0, 0.4), r * 0.035)
	for o in [Vector2(-0.08, -0.09), Vector2(0.05, 0.08)]:
		draw_circle(bp + o * r, r * 0.045, Color("#e63946"))
	# queen + eggs
	draw_circle(queen, r * 0.34, Color(0.24, 0.14, 0.07))
	draw_arc(queen, r * 0.34, 0, TAU, 36, Color(0.55, 0.36, 0.18), r * 0.04)
	_draw_ant(queen + Vector2(0, r * 0.04), Vector2.UP, r / 62.0, false, 0.0)
	var crown := queen + Vector2(0, -r * 0.3)
	draw_colored_polygon(PackedVector2Array([
		crown + Vector2(-r * 0.13, r * 0.05), crown + Vector2(-r * 0.13, -r * 0.09),
		crown + Vector2(-r * 0.04, 0), crown + Vector2(0, -r * 0.13),
		crown + Vector2(r * 0.04, 0), crown + Vector2(r * 0.13, -r * 0.09),
		crown + Vector2(r * 0.13, r * 0.05)]), col("accent2"))
	for o in [Vector2(-0.26, 0.2), Vector2(0.28, 0.16)]:
		draw_circle(queen + o * r, r * 0.07, Color("#fff3e0"))
