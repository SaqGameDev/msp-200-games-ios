extends "res://scripts/framework.gd"
# Knight Arena Duel — one-on-one duels: time STRIKE / BLOCK / DODGE against telegraphed attacks and feints.

var px: float = 0.0 # player x
var ex: float = 0.0 # enemy x
var p_hp: float = 100.0
var e_hp: float = 100.0
var p_stam: float = 100.0
var e_stam: float = 100.0
var p_state: String = "idle" # idle strike block dodge hurt parry
var p_t: float = 0.0
var p_block_start: float = -9.0
var e_state: String = "approach" # approach telegraph feint strike block dodge hurt staggered retreat
var e_t: float = 0.0
var e_feint: bool = false
var e_hit_done: bool = false
var p_hit_done: bool = false
var p_wins: int = 0
var e_wins: int = 0
var round_no: int = 1
var round_banner: String = ""
var banner_t: float = 0.0
var round_pause: float = 0.0
var parries: int = 0
var hits_landed: int = 0
var opp_name: String = "Sir Bramble"

const OPPONENTS: Array = ["Sir Bramble", "Dame Ironrose", "Sir Cinder", "The Gilded Boar", "Dame Nightfall", "Sir Tempest", "The Hollow King"]

func config() -> Dictionary:
	return {
		"title": "Knight Arena Duel",
		"tagline": "Read the feint. Parry the blade. Take the crown!",
		"howto": "One-on-one arena duels, best of three rounds. Use the big STRIKE, BLOCK and DODGE buttons (keys J / K / L work too).\n\nYour rival telegraphs every attack — sword raised, flashing marker — before striking. BLOCK to soak the blow, or start your block at the last instant to PARRY and leave them staggered for a free hit. DODGE slips you backward out of range.\n\nBeware feints: skilled rivals fake the telegraph, then strike for real. Every action costs stamina, and an empty stamina bar leaves you gasping. Win two rounds to take the duel; each level brings a faster, trickier opponent.",
		"seed": 7808, "sfx_base": 293.7,
		"music_notes": [293.7, 349.2, 440.0, 587.3, 440.0, 349.2],
		"palette": {"bg_top": Color("#2b1a4d"), "bg_bottom": Color("#7a2e4d"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#1d1033")},
		"over_demo": "Your rival takes the duel. Watch the sword, parry late, and strike the stagger!",
	}

func ground_y() -> float:
	return bottom_y() - 238.0 * S

func reach() -> float:
	return 215.0 * S

func game_start() -> void:
	opp_name = str(OPPONENTS[mini(level - 1, OPPONENTS.size() - 1)])
	p_wins = 0
	e_wins = 0
	round_no = 1
	parries = 0
	hits_landed = 0
	_reset_round()
	banner_t = 2.0
	round_banner = "LEVEL " + str(level) + " vs " + opp_name.to_upper()
	set_hint("STRIKE when close — BLOCK the flashing telegraph!")

func _reset_round() -> void:
	px = W * 0.34
	ex = W * 0.66
	p_hp = 100.0
	e_hp = 100.0 + float(level - 1) * 8.0
	p_stam = 100.0
	e_stam = 100.0
	p_state = "idle"
	p_t = 0.0
	e_state = "approach"
	e_t = rng.randf_range(0.7, 1.2)
	e_feint = false
	e_hit_done = false
	p_hit_done = false
	round_pause = 1.0
	if round_no > 1 or p_wins + e_wins > 0:
		round_banner = "ROUND " + str(round_no) + " — FIGHT!"
		banner_t = 1.6

func _e_max_hp() -> float:
	return 100.0 + float(level - 1) * 8.0

func game_button(id: String) -> bool:
	if id == "strike":
		_player_strike()
		return true
	if id == "block":
		_player_block()
		return true
	if id == "dodge":
		_player_dodge()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k == KEY_J or k == KEY_SPACE or k == KEY_A:
		_player_strike()
	elif k == KEY_K or k == KEY_S:
		_player_block()
	elif k == KEY_L or k == KEY_D:
		_player_dodge()

func game_press(p: Vector2) -> void:
	# tapping the enemy strikes, tapping yourself blocks (buttons are primary)
	if p.distance_to(Vector2(ex, ground_y() - 110.0 * S)) < 130.0 * S:
		_player_strike()
	elif p.distance_to(Vector2(px, ground_y() - 110.0 * S)) < 130.0 * S:
		_player_block()

func _busy() -> bool:
	return round_pause > 0.0 or p_state in ["strike", "dodge", "hurt"]

func _player_strike() -> void:
	if _busy() or p_state == "block":
		return
	if p_stam < 22.0:
		set_hint("Out of stamina — breathe a moment!")
		play_sfx("hit", 0.65)
		return
	p_stam -= 22.0
	p_state = "strike"
	p_t = 0.42
	p_hit_done = false
	play_sfx("shoot", 0.8)

func _player_block() -> void:
	if _busy():
		return
	if p_stam < 8.0:
		set_hint("Too winded to raise your shield!")
		return
	p_stam -= 8.0
	p_state = "block"
	p_t = 0.62
	p_block_start = time
	play_sfx("click", 0.8)

func _player_dodge() -> void:
	if _busy():
		return
	if p_stam < 16.0:
		set_hint("No stamina left to dodge!")
		return
	p_stam -= 16.0
	p_state = "dodge"
	p_t = 0.45
	play_sfx("bounce", 1.2)
	burst(Vector2(px, ground_y() - 6.0 * S), Color(1, 1, 1, 0.7), 10, 170.0)

func _telegraph_time() -> float:
	return maxf(0.42, 0.95 - level * 0.09)

func game_update(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	if round_pause > 0.0:
		round_pause -= delta
		return
	# stamina regen (slower while blocking)
	p_stam = minf(100.0, p_stam + delta * (10.0 if p_state == "block" else 20.0))
	e_stam = minf(100.0, e_stam + delta * 17.0)
	var dist: float = ex - px
	# ---- player state machine ----
	p_t -= delta
	match p_state:
		"strike":
			px += 150.0 * S * delta # lunge in
			if not p_hit_done and p_t < 0.30:
				p_hit_done = true
				_resolve_player_hit()
			if p_t <= 0.0:
				p_state = "idle"
		"dodge":
			px -= 330.0 * S * delta
			if p_t <= 0.0:
				p_state = "idle"
		"block", "hurt":
			if p_t <= 0.0:
				p_state = "idle"
		"idle":
			# drift toward striking range on your own
			if dist > reach() * 1.02:
				px += 95.0 * S * delta
	px = clampf(px, margin() + 70.0 * S, W - margin() - 240.0 * S)
	# ---- enemy AI ----
	e_t -= delta
	match e_state:
		"approach":
			if dist > reach() * 0.98:
				ex -= (105.0 + level * 9.0) * S * delta
			elif e_t <= 0.0:
				_begin_telegraph()
		"telegraph":
			if e_t <= 0.0:
				if e_feint:
					# fake! hop back / raise shield, then strike for real shortly after
					e_state = "feint"
					e_t = 0.34
					floater(Vector2(ex, ground_y() - 300.0 * S), "FEINT!", Color("#ff8a8a"))
					play_sfx("pop", 0.8)
				else:
					_begin_enemy_strike()
		"feint":
			ex += 130.0 * S * delta
			if e_t <= 0.0:
				e_feint = false
				_begin_enemy_strike()
		"strike":
			ex -= 170.0 * S * delta
			if not e_hit_done and e_t < 0.26:
				e_hit_done = true
				_resolve_enemy_hit()
			if e_t <= 0.0:
				e_state = "retreat"
				e_t = rng.randf_range(0.45, 0.95) * maxf(0.55, 1.0 - level * 0.07)
		"block", "dodge", "hurt", "staggered":
			if e_state == "dodge":
				ex += 320.0 * S * delta
			if e_t <= 0.0:
				e_state = "approach"
				e_t = rng.randf_range(0.25, 0.7)
		"retreat":
			ex += 120.0 * S * delta
			if e_t <= 0.0:
				e_state = "approach"
				e_t = rng.randf_range(0.1, 0.5)
	ex = clampf(ex, px + 120.0 * S, W - margin() - 70.0 * S)
	# round end checks
	if e_hp <= 0.0 and p_hp > 0.0:
		_end_round(true)
	elif p_hp <= 0.0:
		_end_round(false)

func _begin_telegraph() -> void:
	e_state = "telegraph"
	e_t = _telegraph_time() * rng.randf_range(0.9, 1.12)
	var feint_chance: float = clampf(0.08 + level * 0.07, 0.0, 0.55)
	e_feint = rng.randf() < feint_chance
	play_sfx("click", 1.5)

func _begin_enemy_strike() -> void:
	e_state = "strike"
	e_t = 0.40
	e_hit_done = false
	e_stam = maxf(0.0, e_stam - 20.0)
	play_sfx("shoot", 0.7)

func _resolve_player_hit() -> void:
	var dist: float = ex - px
	var mid := Vector2((px + ex) / 2.0, ground_y() - 150.0 * S)
	if dist > reach() + 55.0 * S:
		floater(mid, "WHIFF!", Color(1, 1, 1, 0.85))
		return
	# enemy defence reaction
	if e_state == "staggered":
		_deal_enemy_damage(20.0, mid, "PUNISH! ")
		return
	var block_chance: float = clampf(0.16 + level * 0.05, 0.0, 0.5)
	if e_state in ["approach", "retreat"] and rng.randf() < block_chance and e_stam > 15.0:
		e_state = "block"
		e_t = 0.5
		e_stam -= 14.0
		play_sfx("hit", 0.6)
		burst(mid, Color("#ffe27a"), 12, 240.0)
		floater(mid, "BLOCKED!", Color("#ffe27a"))
		_deal_enemy_damage(3.0, mid, "")
		return
	if e_state in ["approach", "retreat"] and rng.randf() < 0.10 + level * 0.02:
		e_state = "dodge"
		e_t = 0.42
		floater(mid, "DODGED!", Color(1, 1, 1, 0.9))
		play_sfx("bounce", 1.1)
		return
	_deal_enemy_damage(13.0 + rng.randf_range(0.0, 5.0), mid, "")

func _deal_enemy_damage(dmg: float, at: Vector2, prefix: String) -> void:
	e_hp -= dmg
	hits_landed += 1
	var pts: int = int(dmg) * 6
	add_score(pts)
	play_sfx("hit", 1.15)
	burst(at, Color("#ffd60a"), 16, 300.0)
	floater(at, prefix + "-" + str(int(dmg)) + "  +" + str(pts), col("accent2"))
	if e_state not in ["staggered", "telegraph", "strike"]:
		e_state = "hurt"
		e_t = 0.34
	add_shake(4.0)

func _resolve_enemy_hit() -> void:
	var dist: float = ex - px
	var mid := Vector2((px + ex) / 2.0, ground_y() - 150.0 * S)
	if p_state == "dodge" or dist > reach() + 60.0 * S:
		floater(mid, "MISSED YOU!", Color("#8ecbff"))
		add_score(25)
		return
	var dmg: float = 11.0 + level * 1.6 + rng.randf_range(0.0, 4.0)
	if p_state == "block":
		var since_block: float = time - p_block_start
		if since_block <= 0.30:
			# PARRY! enemy staggered, free punish window
			parries += 1
			e_state = "staggered"
			e_t = 1.35
			p_state = "idle"
			p_stam = minf(100.0, p_stam + 26.0)
			add_score(90)
			play_sfx("match", 1.3)
			burst(mid, Color.WHITE, 26, 380.0)
			floater(mid + Vector2(0, -50.0 * S), "PARRY! STRIKE NOW! +90", Color.WHITE)
			add_shake(6.0)
			return
		dmg *= 0.22
		p_stam = maxf(0.0, p_stam - 12.0)
		play_sfx("hit", 0.55)
		burst(mid, Color("#8ecbff"), 14, 260.0)
		floater(mid, "BLOCKED -" + str(int(dmg)), Color("#8ecbff"))
	else:
		play_sfx("explode", 1.15)
		burst(Vector2(px + 30.0 * S, ground_y() - 150.0 * S), Color("#ff7847"), 20, 320.0)
		floater(mid, "HIT! -" + str(int(dmg)), Color("#ff8a8a"))
		add_shake(9.0)
	p_hp -= dmg
	if p_state != "block":
		p_state = "hurt"
		p_t = 0.38

func _end_round(player_won: bool) -> void:
	if player_won:
		p_wins += 1
		add_score(300)
		play_sfx("win", 1.15)
		burst(Vector2(ex, ground_y() - 160.0 * S), col("accent2"), 34, 420.0)
	else:
		e_wins += 1
		play_sfx("lose", 1.1)
		add_shake(14.0)
	if p_wins >= 2:
		add_score(int(maxf(p_hp, 0.0)) * 3 + parries * 40)
		finish_game(true, "You defeated " + opp_name + " " + str(p_wins) + "-" + str(e_wins) + " with " + str(parries) + " parries and " + str(hits_landed) + " hits landed!")
		return
	if e_wins >= 2:
		finish_game(false, opp_name + " takes the duel " + str(e_wins) + "-" + str(p_wins) + ". Parry at the last instant to stagger them!")
		return
	round_no += 1
	round_banner = ("ROUND TO YOU! " if player_won else "ROUND TO " + opp_name.to_upper() + "! ") + str(p_wins) + " - " + str(e_wins)
	banner_t = 2.0
	_reset_round()
	round_pause = 1.5

func setup_demo() -> void:
	score = 860
	p_wins = 1
	e_wins = 0
	round_no = 2
	parries = 2
	hits_landed = 6
	px = W * 0.40
	ex = W * 0.60
	p_hp = 72.0
	e_hp = 58.0
	p_stam = 64.0
	e_stam = 78.0
	p_state = "block"
	p_t = 0.5
	p_block_start = time
	e_state = "telegraph"
	e_t = 0.8
	e_feint = false
	round_pause = 0.0
	banner_t = 0.0

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#3a2058"))
	# crossed swords behind
	for sgn in [1.0, -1.0]:
		var tip: Vector2 = c + Vector2(sgn * r * 0.78, -r * 0.82)
		var hilt: Vector2 = c + Vector2(-sgn * r * 0.55, r * 0.55)
		draw_line(hilt, tip, Color("#cfd8dc"), r * 0.09)
		draw_line(hilt + Vector2(-sgn * r * 0.16, -r * 0.05), hilt + Vector2(sgn * r * 0.05, r * 0.18), Color("#ffd60a"), r * 0.08)
	_draw_knight(c + Vector2(-r * 0.42, r * 0.72), r * 0.52, 1.0, Color("#2a7fff"), Color("#ffd60a"), "block", 0.0)
	_draw_knight(c + Vector2(r * 0.42, r * 0.72), r * 0.52, -1.0, Color("#e63946"), Color("#2b2b2b"), "telegraph", 0.0)

func _draw_knight(feet: Vector2, s: float, facing: float, armor: Color, plume: Color, pose: String, flash: float) -> void:
	# s ~ half height unit; feet at ground
	var hip: Vector2 = feet + Vector2(0, -s * 1.05)
	var chest: Vector2 = feet + Vector2(facing * s * 0.08, -s * 1.85)
	var head: Vector2 = feet + Vector2(facing * s * 0.10, -s * 2.42)
	if pose == "dodge":
		chest += Vector2(-facing * s * 0.35, s * 0.18)
		head += Vector2(-facing * s * 0.45, s * 0.22)
	if pose == "hurt" or pose == "staggered":
		chest += Vector2(-facing * s * 0.22, s * 0.06)
		head += Vector2(-facing * s * 0.30, s * 0.10)
	# shadow
	draw_circle(feet + Vector2(0, s * 0.05), s * 0.85, Color(0, 0, 0, 0.30))
	# cape
	var cape := PackedVector2Array([chest + Vector2(-facing * s * 0.3, -s * 0.25), chest + Vector2(-facing * s * 0.95, s * 0.75),
		feet + Vector2(-facing * s * 0.75, 0), hip + Vector2(-facing * s * 0.3, 0)])
	draw_colored_polygon(cape, plume.darkened(0.15))
	# legs (armored, stance)
	var step: float = sin(time * 6.0 + feet.x * 0.02) * s * 0.10 if pose == "approach" else 0.0
	for sgn in [1.0, -1.0]:
		var foot: Vector2 = feet + Vector2(facing * sgn * s * 0.42 + step * sgn, 0)
		var knee: Vector2 = hip.lerp(foot, 0.55) + Vector2(facing * s * 0.12, 0)
		draw_line(hip, knee, Color("#90a4ae"), s * 0.34)
		draw_line(knee, foot, Color("#78909c"), s * 0.30)
		rr(Rect2(foot + Vector2(-s * 0.16, -s * 0.14), Vector2(s * 0.52, s * 0.16)), Color("#546e7a"), s * 0.06)
	# torso breastplate
	var torso := PackedVector2Array([hip + Vector2(-s * 0.42, s * 0.1), hip + Vector2(s * 0.42, s * 0.1),
		chest + Vector2(s * 0.5, -s * 0.35), chest + Vector2(-s * 0.5, -s * 0.35)])
	var plate: Color = armor.lerp(Color.WHITE, flash * 0.6)
	draw_colored_polygon(torso, plate)
	draw_colored_polygon(PackedVector2Array([chest + Vector2(-s * 0.5, -s * 0.35), chest + Vector2(0, -s * 0.35),
		hip + Vector2(0, s * 0.1), hip + Vector2(-s * 0.42, s * 0.1)]), plate.lightened(0.22))
	# belt + emblem
	rr(Rect2(hip + Vector2(-s * 0.44, -s * 0.08), Vector2(s * 0.88, s * 0.20)), Color("#5d3a17"), s * 0.06)
	draw_circle(chest + Vector2(0, -s * 0.05), s * 0.20, Color("#ffd60a"))
	draw_circle(chest + Vector2(0, -s * 0.05), s * 0.11, armor)
	# shield arm (front)
	var shield_c: Vector2 = chest + Vector2(facing * s * 0.62, s * 0.28)
	if pose == "block":
		shield_c = chest + Vector2(facing * s * 0.78, s * 0.05)
	draw_line(chest + Vector2(facing * s * 0.3, -s * 0.2), shield_c, Color("#90a4ae"), s * 0.28)
	var shield := PackedVector2Array([shield_c + Vector2(-s * 0.42, -s * 0.62), shield_c + Vector2(s * 0.42, -s * 0.62),
		shield_c + Vector2(s * 0.42, s * 0.25), shield_c + Vector2(0, s * 0.78), shield_c + Vector2(-s * 0.42, s * 0.25)])
	draw_colored_polygon(shield, armor.darkened(0.12))
	draw_polyline(PackedVector2Array([shield[0], shield[1], shield[2], shield[3], shield[4], shield[0]]), Color("#ffd60a"), s * 0.09)
	draw_line(shield_c + Vector2(0, -s * 0.55), shield_c + Vector2(0, s * 0.6), Color("#ffd60a"), s * 0.13)
	draw_line(shield_c + Vector2(-s * 0.34, -s * 0.18), shield_c + Vector2(s * 0.34, -s * 0.18), Color("#ffd60a"), s * 0.13)
	# sword arm by pose
	var shoulder: Vector2 = chest + Vector2(-facing * s * 0.25, -s * 0.28)
	var hand: Vector2
	var tip: Vector2
	match pose:
		"telegraph":
			hand = shoulder + Vector2(-facing * s * 0.55, -s * 0.85)
			tip = hand + Vector2(-facing * s * 0.55, -s * 1.25)
		"strike":
			hand = shoulder + Vector2(facing * s * 0.95, -s * 0.15)
			tip = hand + Vector2(facing * s * 1.55, s * 0.22)
		"staggered", "hurt":
			hand = shoulder + Vector2(-facing * s * 0.5, s * 0.55)
			tip = hand + Vector2(-facing * s * 0.9, s * 0.85)
		"block":
			hand = shoulder + Vector2(facing * s * 0.35, s * 0.35)
			tip = hand + Vector2(facing * s * 0.75, -s * 0.95)
		_:
			hand = shoulder + Vector2(facing * s * 0.55, s * 0.30)
			tip = hand + Vector2(facing * s * 1.05, -s * 0.55)
	draw_line(shoulder, hand, Color("#90a4ae"), s * 0.28)
	draw_circle(hand, s * 0.17, Color("#546e7a"))
	draw_line(hand, tip, Color("#eceff1"), s * 0.13)
	draw_line(hand, hand.lerp(tip, 0.82), Color("#b0bec5"), s * 0.06)
	var guard_dir: Vector2 = (tip - hand).normalized()
	var guard_side := Vector2(-guard_dir.y, guard_dir.x)
	draw_line(hand - guard_side * s * 0.26, hand + guard_side * s * 0.26, Color("#ffd60a"), s * 0.11)
	if pose == "strike":
		draw_arc(chest + Vector2(facing * s * 0.4, -s * 0.2), s * 1.9, -0.9 if facing > 0 else PI - 0.5,
			0.45 if facing > 0 else PI + 0.9, 24, Color(1, 1, 1, 0.5), s * 0.16)
	# helmet + plume + visor
	draw_circle(head, s * 0.42, Color("#cfd8dc"))
	draw_arc(head, s * 0.42, PI, TAU, 24, Color("#eceff1"), s * 0.30)
	rr(Rect2(head + Vector2(facing * s * 0.02 - s * 0.30, -s * 0.10), Vector2(s * 0.60, s * 0.17)), Color("#263238"), s * 0.07)
	for i in 3:
		draw_line(head + Vector2(facing * s * (0.18 - i * 0.16), s * 0.16), head + Vector2(facing * s * (0.18 - i * 0.16), s * 0.34), Color("#78909c"), s * 0.07)
	var plume_pts := PackedVector2Array()
	for i in 7:
		var t: float = float(i) / 6.0
		plume_pts.append(head + Vector2(-facing * s * (0.1 + t * 0.95), -s * (0.42 + sin(t * PI) * 0.38 - t * 0.25)))
	draw_polyline(plume_pts, plume, s * 0.30)
	if pose == "staggered":
		for i in 3:
			var a: float = time * 5.0 + i * TAU / 3.0
			var sp: Vector2 = head + Vector2(cos(a) * s * 0.62, -s * 0.62 + sin(a) * s * 0.18)
			text_center("★", sp, s * 0.5, Color("#ffd60a"), s)

func _bar(rect: Rect2, frac: float, color: Color, label: String) -> void:
	rr(rect, Color(0, 0, 0, 0.5), rect.size.y / 2.0)
	rr(Rect2(rect.position + Vector2(3, 3) * S, Vector2(maxf(0.0, (rect.size.x - 6.0 * S) * clampf(frac, 0.0, 1.0)), rect.size.y - 6.0 * S)), color, rect.size.y / 2.0 - 3.0 * S)
	text_center(label, rect.get_center(), 20.0 * S, Color.WHITE, rect.size.x)

func game_draw() -> void:
	var gy: float = ground_y()
	# castle backdrop + banners + crowd
	rr(Rect2(-20, gy - 330.0 * S, W + 40.0 * S, 330.0 * S), Color(0.10, 0.06, 0.20, 0.55), 0)
	for i in 7:
		var tx: float = W * (0.06 + i * 0.147)
		rr(Rect2(tx - 42.0 * S, gy - 400.0 * S, 84.0 * S, 150.0 * S), Color("#3d2b5c"), 8.0 * S)
		for j in 3:
			rr(Rect2(tx - 42.0 * S + j * 30.0 * S, gy - 424.0 * S, 20.0 * S, 30.0 * S), Color("#3d2b5c"), 4.0 * S)
		draw_circle(Vector2(tx, gy - 340.0 * S), 9.0 * S, Color("#ffe27a"))
		var ban_col: Color = Color("#2a7fff") if i % 2 == 0 else Color("#e63946")
		var sway: float = sin(time * 2.4 + i * 1.4) * 5.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(tx - 24.0 * S, gy - 392.0 * S), Vector2(tx + 24.0 * S, gy - 392.0 * S),
			Vector2(tx + 24.0 * S + sway, gy - 300.0 * S), Vector2(tx + sway, gy - 272.0 * S), Vector2(tx - 24.0 * S + sway, gy - 300.0 * S)]), ban_col)
		draw_circle(Vector2(tx + sway * 0.6, gy - 345.0 * S), 11.0 * S, Color("#ffd60a"))
	var cr := RandomNumberGenerator.new()
	cr.seed = 7808
	for i in 90:
		var cp := Vector2(cr.randf() * W, gy - cr.randf_range(238.0, 292.0) * S + sin(time * 5.0 + i * 2.1) * 3.0 * S)
		draw_circle(cp, 8.0 * S, Color(1, 1, 1, 0.28))
		draw_circle(cp + Vector2(0, 12.0 * S), 10.0 * S, Color(0, 0, 0, 0.30))
	# arena floor
	rr(Rect2(-20, gy, W + 40.0 * S, bottom_y() - gy + 30.0 * S), Color("#8d6e4c"), 0)
	rr(Rect2(-20, gy, W + 40.0 * S, 16.0 * S), Color("#a9825a"), 0)
	draw_arc(Vector2(W * 0.5, gy + 66.0 * S), 300.0 * S, 0, TAU, 64, Color(1, 1, 1, 0.22), 5.0 * S)
	for i in 12:
		draw_line(Vector2(i * W / 11.0, gy + 22.0 * S), Vector2(i * W / 11.0 - 30.0 * S, bottom_y()), Color(0, 0, 0, 0.14), 4.0 * S)
	# torches
	for tx2 in [W * 0.07, W * 0.93]:
		draw_line(Vector2(tx2, gy), Vector2(tx2, gy - 130.0 * S), Color("#5d3a17"), 10.0 * S)
		var fl: float = 1.0 + sin(time * 11.0 + tx2) * 0.18
		draw_circle(Vector2(tx2, gy - 148.0 * S), 26.0 * S * fl, Color(1.0, 0.55, 0.15, 0.85))
		draw_circle(Vector2(tx2, gy - 152.0 * S), 14.0 * S * fl, Color("#ffd60a"))
	# telegraph marker
	if e_state == "telegraph":
		var mp := Vector2(ex, gy - 300.0 * S)
		var pulse: float = 1.0 + sin(time * 16.0) * 0.16
		draw_circle(mp, 30.0 * S * pulse, Color("#e63946"))
		draw_arc(mp, 40.0 * S * pulse, 0, TAU, 32, Color(1, 1, 1, 0.8), 5.0 * S)
		text_center("!", mp, 44.0 * S, Color.WHITE, 70.0 * S)
		# timing ring closing in: block when it meets the marker for a parry
		var frac: float = clampf(e_t / maxf(_telegraph_time(), 0.01), 0.0, 1.0)
		draw_arc(mp, (34.0 + frac * 58.0) * S, 0, TAU, 40, Color("#ffd60a"), 5.0 * S)
	# knights
	_draw_knight(Vector2(px, gy), 92.0 * S, 1.0, Color("#2a7fff"), Color("#ffd60a"), p_state, 0.4 if p_state == "hurt" else 0.0)
	_draw_knight(Vector2(ex, gy), 92.0 * S, -1.0, Color("#e63946"), Color("#2b2b2b"), e_state, 0.4 if e_state == "hurt" else 0.0)
	text_center("YOU", Vector2(px, gy + 34.0 * S), 23.0 * S, Color("#8ecbff"), 160.0 * S)
	text_center(opp_name.to_upper(), Vector2(ex, gy + 34.0 * S), 23.0 * S, Color("#ff8a8a"), 320.0 * S)
	# HUD
	hud("SCORE  " + str(score), "ROUND " + str(round_no))
	var bw: float = (W - 2.0 * margin()) * 0.44
	_bar(Rect2(margin(), top_y() + 68.0 * S, bw, 30.0 * S), p_hp / 100.0, Color("#2ee66b") if p_hp > 35.0 else Color("#ff4757"), "YOU  " + str(int(maxf(p_hp, 0.0))))
	_bar(Rect2(W - margin() - bw, top_y() + 68.0 * S, bw, 30.0 * S), e_hp / _e_max_hp(), Color("#ff7847"), opp_name.to_upper() + "  " + str(int(maxf(e_hp, 0.0))))
	_bar(Rect2(margin(), top_y() + 104.0 * S, bw, 20.0 * S), p_stam / 100.0, Color("#ffd60a"), "STAMINA")
	_bar(Rect2(W - margin() - bw, top_y() + 104.0 * S, bw, 20.0 * S), e_stam / 100.0, Color("#b388ff"), "STAMINA")
	# round pips center
	for i in 2:
		draw_circle(Vector2(W * 0.5 - 58.0 * S + i * 34.0 * S, top_y() + 83.0 * S), 13.0 * S,
			Color("#2a7fff") if i < p_wins else Color(0, 0, 0, 0.4))
		draw_circle(Vector2(W * 0.5 + 24.0 * S + i * 34.0 * S, top_y() + 83.0 * S), 13.0 * S,
			Color("#e63946") if i < e_wins else Color(0, 0, 0, 0.4))
	text_center("vs", Vector2(W * 0.5, top_y() + 83.0 * S), 24.0 * S, Color.WHITE, 60.0 * S)
	if parries > 0:
		chip(Rect2(W * 0.5 - 105.0 * S, top_y() + 104.0 * S, 210.0 * S, 40.0 * S), "PARRIES " + str(parries), 22.0)
	if banner_t > 0.0:
		text_center(round_banner, Vector2(W * 0.5, top_y() + 178.0 * S), 42.0 * S, Color.WHITE, W - 60.0 * S)
	# big touch buttons above hint area
	var by: float = bottom_y() - 196.0 * S
	var btn_w: float = (W - 2.0 * margin() - 36.0 * S) / 3.0
	var dodge_col: Color = Color("#546e7a") if p_stam >= 16.0 else Color(0.35, 0.35, 0.38, 0.9)
	var block_col: Color = Color("#2a7fff") if p_stam >= 8.0 else Color(0.35, 0.35, 0.38, 0.9)
	var strike_col: Color = col("accent") if p_stam >= 22.0 else Color(0.35, 0.35, 0.38, 0.9)
	add_button("dodge", Rect2(margin(), by, btn_w, 84.0 * S), "◀ DODGE", dodge_col, Color.WHITE, 34.0)
	add_button("block", Rect2(margin() + btn_w + 18.0 * S, by, btn_w, 84.0 * S), "BLOCK", block_col, Color.WHITE, 34.0)
	add_button("strike", Rect2(margin() + (btn_w + 18.0 * S) * 2.0, by, btn_w, 84.0 * S), "STRIKE", strike_col, Color.WHITE, 34.0)
