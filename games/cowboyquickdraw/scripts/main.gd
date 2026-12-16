extends "res://scripts/framework.gd"
# Cowboy Quick Draw — reaction duels at high noon alternating with bottle-range rounds.

var phase: String = "intro" # intro/wait/draw/bottles/result
var phase_t: float = 0.0
var round_num: int = 1
var wins: int = 0
var wins_needed: int = 5
var hearts: int = 3
var wait_total: float = 2.0
var draw_t: float = 0.0
var opp_ms: int = 520
var last_ms: int = -1
var last_msg: String = ""
var last_won: bool = false
var muzzle_t: float = 0.0
var opp_muzzle_t: float = 0.0
var bottles: Array = [] # {slot,t,life,golden,hit}
var bottle_hits: int = 0
var bottle_goal: int = 7
var bottle_time: float = 20.0
var bottle_spawn_t: float = 0.0
var shots: Array = [] # {p,t} bullet impact puffs
var best_ms: int = 9999

func config() -> Dictionary:
	return {
		"title": "Cowboy Quick Draw",
		"tagline": "Wait for DRAW! — then be the fastest hand in town!",
		"howto": "High noon. Your rival stares you down — do NOT tap early, that's a foul and costs a heart! The instant DRAW! flashes, tap anywhere (or press SPACE) as fast as you can. Your reaction time is shown in milliseconds.\n\nBetween duels, head to the bottle range: tap bottles to shoot them before they drop off the fence. Golden bottles are worth big points.\n\nWin enough rounds to take the town. You have three hearts, and every rival draws faster than the last!",
		"seed": 8212, "sfx_base": 440.0,
		"music_notes": [261.6, 329.6, 392.0, 329.6, 293.7, 261.6],
		"palette": {"bg_top": Color("#f2c063"), "bg_bottom": Color("#e07b39"), "accent": Color("#b03a2e"), "accent2": Color("#ffe27a"), "panel": Color("#3d2412")},
		"over_demo": "The fastest hand in town... was the other fella. Dust yourself off and try again.",
	}

func is_duel_round() -> bool:
	return round_num % 2 == 1

func game_start() -> void:
	round_num = 1
	wins = 0
	wins_needed = 4 + level
	hearts = 3
	best_ms = 9999
	last_ms = -1
	_start_round()
	set_hint("Wait for DRAW! — don't tap early!")

func _start_round() -> void:
	phase = "intro"
	phase_t = 1.25
	muzzle_t = 0.0
	opp_muzzle_t = 0.0
	bottles.clear()
	shots.clear()
	bottle_hits = 0
	bottle_goal = 6 + level
	bottle_time = 22.0
	bottle_spawn_t = 0.3

func _begin_duel_wait() -> void:
	phase = "wait"
	wait_total = rng.randf_range(1.3, 3.4)
	phase_t = wait_total
	opp_ms = int(maxf(235.0, 600.0 - level * 42.0 - round_num * 16.0) * rng.randf_range(0.9, 1.12))
	last_ms = -1

func _resolve_duel(player_won: bool, msg: String) -> void:
	last_won = player_won
	last_msg = msg
	phase = "result"
	phase_t = 1.9
	if player_won:
		wins += 1
		var pts := maxi(120, 760 - last_ms)
		add_score(pts)
		play_sfx("coin", 1.15)
		burst(Vector2(W * 0.5, H * 0.36), col("accent2"), 20, 300.0)
		floater(Vector2(W * 0.5, H * 0.30), "+" + str(pts), col("accent2"))
	else:
		hearts -= 1
		opp_muzzle_t = 0.35
		play_sfx("shoot", 0.8)
		add_shake(9.0)

func _resolve_bottles(player_won: bool, msg: String) -> void:
	last_won = player_won
	last_msg = msg
	phase = "result"
	phase_t = 1.9
	if player_won:
		wins += 1
		add_score(250)
		play_sfx("match", 1.1)
		floater(Vector2(W * 0.5, H * 0.30), "RANGE CLEARED +250", col("accent2"))
	else:
		hearts -= 1
		play_sfx("lose", 0.9)
		add_shake(7.0)

func _after_result() -> void:
	if hearts <= 0:
		finish_game(false, "Out of hearts in round " + str(round_num) + " with " + str(wins) + " rounds won." + (" Fastest draw: " + str(best_ms) + " ms." if best_ms < 9999 else ""))
		return
	if wins >= wins_needed:
		add_score(hearts * 200)
		finish_game(true, "Fastest hand in town! " + str(wins) + " rounds won" + (" and a best draw of " + str(best_ms) + " ms." if best_ms < 9999 else "."))
		return
	round_num += 1
	_start_round()

func game_update(delta: float) -> void:
	muzzle_t = maxf(0.0, muzzle_t - delta)
	opp_muzzle_t = maxf(0.0, opp_muzzle_t - delta)
	var dead_s: Array = []
	for s in shots:
		s["t"] = float(s["t"]) + delta
		if float(s["t"]) > 0.45:
			dead_s.append(s)
	for s in dead_s:
		shots.erase(s)
	match phase:
		"intro":
			phase_t -= delta
			if phase_t <= 0.0:
				if is_duel_round():
					_begin_duel_wait()
				else:
					phase = "bottles"
					set_hint("Shoot the bottles before they drop!")
		"wait":
			phase_t -= delta
			if phase_t <= 0.0:
				phase = "draw"
				draw_t = 0.0
				play_sfx("pop", 1.6)
		"draw":
			draw_t += delta
			if draw_t * 1000.0 >= float(opp_ms):
				last_ms = -1
				_resolve_duel(false, "Too slow! Rival drew in " + str(opp_ms) + " ms.")
		"bottles":
			bottle_time -= delta
			bottle_spawn_t -= delta
			if bottle_spawn_t <= 0.0:
				bottle_spawn_t = maxf(0.55, 1.05 - level * 0.07) * rng.randf_range(0.75, 1.2)
				var used: Array = []
				for b in bottles:
					used.append(int(b["slot"]))
				var free: Array = []
				for i in 5:
					if not used.has(i):
						free.append(i)
				if free.size() > 0:
					var slot := int(free[rng.randi_range(0, free.size() - 1)])
					bottles.append({"slot": slot, "t": 0.0, "life": maxf(0.95, 1.7 - level * 0.11) * rng.randf_range(0.9, 1.15), "golden": rng.randf() < 0.12, "hit": false})
			var dead_b: Array = []
			for b in bottles:
				b["t"] = float(b["t"]) + delta
				if float(b["t"]) > float(b["life"]):
					dead_b.append(b)
					if not bool(b["hit"]):
						burst(_bottle_pos(int(b["slot"]), 1.0), Color(0.8, 0.7, 0.55, 0.8), 6, 120.0)
			for b in dead_b:
				bottles.erase(b)
			if bottle_hits >= bottle_goal:
				_resolve_bottles(true, "You smashed " + str(bottle_hits) + " bottles. The fence never stood a chance!")
			elif bottle_time <= 0.0:
				_resolve_bottles(false, "Time! Only " + str(bottle_hits) + " of " + str(bottle_goal) + " bottles smashed.")
		"result":
			phase_t -= delta
			if phase_t <= 0.0:
				_after_result()

func _bottle_pos(slot: int, pop: float) -> Vector2:
	var fx := W * 0.5 + (slot - 2) * 118.0 * S
	var fy := H * 0.52 - pop * 64.0 * S
	return Vector2(fx, fy)

func _player_shoot_at(p: Vector2) -> void:
	muzzle_t = 0.3
	play_sfx("shoot", rng.randf_range(1.0, 1.15))
	shots.append({"p": p, "t": 0.0})
	if phase == "bottles":
		var best_b: Dictionary = {}
		var best_d := 99999.0
		for b in bottles:
			if bool(b["hit"]):
				continue
			var pop := clampf(float(b["t"]) / 0.22, 0.0, 1.0)
			var d := p.distance_to(_bottle_pos(int(b["slot"]), pop) + Vector2(0, -34.0 * S))
			if d < best_d:
				best_d = d
				best_b = b
		if best_d < 74.0 * S and not best_b.is_empty():
			best_b["hit"] = true
			best_b["t"] = float(best_b["life"]) # drop shattered remains next tick
			var golden := bool(best_b["golden"])
			bottle_hits += 1
			var pts := 220 if golden else 60
			add_score(pts)
			play_sfx("explode", 1.7)
			burst(p, Color("#ffd60a") if golden else Color("#7fd4a8"), 18, 300.0)
			floater(p + Vector2(0, -40.0 * S), ("GOLDEN! +" if golden else "+") + str(pts), col("accent2"))

func game_press(p: Vector2) -> void:
	match phase:
		"wait":
			last_ms = -1
			_resolve_duel(false, "FOUL! You drew before the signal. Patience, partner.")
			play_sfx("hit", 0.9)
		"draw":
			last_ms = int(draw_t * 1000.0)
			best_ms = mini(best_ms, last_ms)
			muzzle_t = 0.35
			play_sfx("shoot", 1.05)
			if last_ms < opp_ms:
				_resolve_duel(true, "You drew in " + str(last_ms) + " ms — rival needed " + str(opp_ms) + " ms!")
			else:
				_resolve_duel(false, "So close! " + str(last_ms) + " ms vs rival's " + str(opp_ms) + " ms.")
		"bottles":
			_player_shoot_at(p)

func game_key(k: int, pressed: bool) -> void:
	if pressed and k == KEY_SPACE:
		game_press(Vector2(W * 0.5, H * 0.45))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#f7c873"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.62), r * 0.30, Color("#fff3b0"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.62), r * 0.22, Color("#ffd60a"))
	var mesa := PackedVector2Array([c + Vector2(-r * 1.02, r * 0.30), c + Vector2(-r * 0.72, -r * 0.18), c + Vector2(-r * 0.30, -r * 0.18), c + Vector2(-r * 0.12, r * 0.30)])
	draw_colored_polygon(mesa, Color("#c96f4a"))
	draw_rect(Rect2(c + Vector2(-r * 1.02, r * 0.30), Vector2(r * 2.04, r * 0.72)), Color("#e0a458"))
	_draw_cowboy(c + Vector2(-r * 0.38, r * 0.80), r * 0.0058, true, 0.0, Color("#7a4a26"))
	_draw_cowboy(c + Vector2(r * 0.42, r * 0.80), r * 0.0058, false, 1.0, Color("#37474f"))
	rr(Rect2(c + Vector2(-r * 0.42, -r * 1.02), Vector2(r * 0.84, r * 0.34)), col("accent"), r * 0.10)
	text_center("DRAW!", c + Vector2(0, -r * 0.85), r * 0.27, Color.WHITE, r * 0.84)

func _draw_cowboy(feet: Vector2, sc: float, flip: bool, gun_up: float, vest: Color) -> void:
	# sc: 1.0 ≈ 240px tall figure. gun_up 0 holstered .. 1 aimed.
	var s := sc * 10.0  # s*0.1 == sc, coords below are px at sc=1
	var dirx := -1.0 if flip else 1.0
	draw_circle(feet + Vector2(0, 4.0 * s * 0.1), 52.0 * s * 0.1, Color(0, 0, 0, 0.18))
	# legs + boots
	for side in [-1.0, 1.0]:
		var hip := feet + Vector2(side * 16.0 * s * 0.1, -96.0 * s * 0.1)
		var boot := feet + Vector2(side * 24.0 * s * 0.1, 0)
		draw_line(hip, boot + Vector2(0, -10.0 * s * 0.1), Color("#3e4a5a"), 21.0 * s * 0.1)
		rr(Rect2(boot + Vector2(-13.0 * s * 0.1, -13.0 * s * 0.1), Vector2(34.0, 14.0) * s * 0.1), Color("#4a2c14"), 5.0 * s * 0.1)
	# torso: shirt, vest, belt, star badge
	var torso := Rect2(feet + Vector2(-34.0, -168.0) * s * 0.1, Vector2(68.0, 80.0) * s * 0.1)
	rr(torso, Color("#e8dcc4"), 16.0 * s * 0.1)
	rr(Rect2(torso.position, Vector2(24.0, 80.0) * s * 0.1), vest, 12.0 * s * 0.1)
	rr(Rect2(torso.position + Vector2(44.0, 0) * s * 0.1, Vector2(24.0, 80.0) * s * 0.1), vest, 12.0 * s * 0.1)
	rr(Rect2(feet + Vector2(-34.0, -98.0) * s * 0.1, Vector2(68.0, 15.0) * s * 0.1), Color("#4a2c14"), 5.0 * s * 0.1)
	draw_circle(feet + Vector2(0, -90.0 * s * 0.1), 8.0 * s * 0.1, col("accent2"))
	# idle arm
	var shoulder_l := feet + Vector2(-dirx * 36.0, -156.0) * s * 0.1
	draw_line(shoulder_l, shoulder_l + Vector2(-dirx * 14.0, 52.0) * s * 0.1, Color("#e8dcc4"), 19.0 * s * 0.1)
	draw_circle(shoulder_l + Vector2(-dirx * 14.0, 56.0) * s * 0.1, 10.0 * s * 0.1, Color("#e8b08a"))
	# gun arm: rotates from holster (down) to aimed (forward)
	var shoulder := feet + Vector2(dirx * 36.0, -156.0) * s * 0.1
	var ang := lerpf(PI * 0.52, 0.0, gun_up) * dirx
	if dirx < 0.0:
		ang = PI - lerpf(PI * 0.52, 0.0, gun_up) * -1.0
		ang = PI + lerpf(-PI * 0.52, 0.0, gun_up)
	var hand := shoulder + Vector2(cos(ang), sin(ang)) * 58.0 * s * 0.1
	draw_line(shoulder, hand, Color("#e8dcc4"), 19.0 * s * 0.1)
	draw_circle(hand, 10.0 * s * 0.1, Color("#e8b08a"))
	var gun_dir := Vector2(cos(ang), sin(ang))
	draw_line(hand, hand + gun_dir * 34.0 * s * 0.1, Color("#263238"), 10.0 * s * 0.1)
	draw_circle(hand + gun_dir * 34.0 * s * 0.1, 5.0 * s * 0.1, Color("#11181d"))
	# head, bandana, hat
	var head := feet + Vector2(0, -192.0 * s * 0.1)
	draw_circle(head, 27.0 * s * 0.1, Color("#e8b08a"))
	rr(Rect2(head + Vector2(-27.0, 6.0) * s * 0.1, Vector2(54.0, 18.0) * s * 0.1), col("accent"), 8.0 * s * 0.1)
	for side in [-1.0, 1.0]:
		draw_circle(head + Vector2(side * 10.0, -6.0) * s * 0.1, 3.6 * s * 0.1, Color("#1b1b1b"))
		draw_line(head + Vector2(side * 16.0, -15.0) * s * 0.1, head + Vector2(side * 5.0, -12.0) * s * 0.1, Color("#1b1b1b"), 4.0 * s * 0.1)
	rr(Rect2(head + Vector2(-46.0, -30.0) * s * 0.1, Vector2(92.0, 13.0) * s * 0.1), Color("#6e4520"), 6.0 * s * 0.1)
	rr(Rect2(head + Vector2(-27.0, -58.0) * s * 0.1, Vector2(54.0, 32.0) * s * 0.1), Color("#7a4a26"), 10.0 * s * 0.1)
	rr(Rect2(head + Vector2(-27.0, -34.0) * s * 0.1, Vector2(54.0, 9.0) * s * 0.1), Color("#4a2c14"), 4.0 * s * 0.1)

func _draw_town() -> void:
	# sun + mesas
	draw_circle(Vector2(W * 0.82, H * 0.16), 62.0 * S, Color(1, 0.95, 0.7, 0.55))
	draw_circle(Vector2(W * 0.82, H * 0.16), 44.0 * S, Color("#fff3b0"))
	var mesa := PackedVector2Array([Vector2(0, H * 0.42), Vector2(W * 0.10, H * 0.30), Vector2(W * 0.34, H * 0.30), Vector2(W * 0.44, H * 0.42)])
	draw_colored_polygon(mesa, Color("#c96f4a"))
	var mesa2 := PackedVector2Array([Vector2(W * 0.58, H * 0.42), Vector2(W * 0.72, H * 0.33), Vector2(W * 0.94, H * 0.33), Vector2(W, H * 0.42)])
	draw_colored_polygon(mesa2, Color("#b85c3a"))
	# dusty street
	draw_rect(Rect2(0, H * 0.42, W, H * 0.58), Color("#e0a458"))
	for i in 22:
		var r := RandomNumberGenerator.new()
		r.seed = i * 31337
		draw_circle(Vector2(r.randf() * W, H * 0.45 + r.randf() * H * 0.52), r.randf_range(4.0, 12.0) * S, Color(0.72, 0.48, 0.26, 0.5))
	# saloon + bank fronts
	_draw_building(Rect2(margin() * 0.4, H * 0.30, 168.0 * S, H * 0.24), "SALOON", Color("#8a5a33"))
	_draw_building(Rect2(W - margin() * 0.4 - 168.0 * S, H * 0.30, 168.0 * S, H * 0.24), "BANK", Color("#7a6a58"))
	# cacti + tumbleweed
	for cx in [W * 0.10, W * 0.90]:
		var base := Vector2(cx, H * 0.66)
		rr(Rect2(base + Vector2(-13, -110) * S, Vector2(26, 110) * S), Color("#2e7d4f"), 13.0 * S)
		rr(Rect2(base + Vector2(-42, -84) * S, Vector2(18, 52) * S), Color("#2e7d4f"), 9.0 * S)
		rr(Rect2(base + Vector2(24, -96) * S, Vector2(18, 58) * S), Color("#2e7d4f"), 9.0 * S)
	var twx := fmod(time * 90.0 * S, W + 160.0 * S) - 80.0 * S
	draw_arc(Vector2(twx, H * 0.80 + sin(time * 6.0) * 8.0 * S), 26.0 * S, time * 3.0, time * 3.0 + TAU * 0.85, 24, Color("#b08954"), 4.0 * S)
	draw_arc(Vector2(twx, H * 0.80 + sin(time * 6.0) * 8.0 * S), 16.0 * S, -time * 4.0, -time * 4.0 + TAU * 0.8, 20, Color("#96703f"), 3.5 * S)

func _draw_building(rect: Rect2, label: String, wall: Color) -> void:
	rr(rect, wall, 8.0 * S, Color(0, 0, 0, 0.35), 3)
	rr(Rect2(rect.position + Vector2(-8, -34) * S, Vector2(rect.size.x + 16.0 * S, 40.0 * S)), wall.darkened(0.18), 6.0 * S, Color(0, 0, 0, 0.35), 3)
	text_center(label, rect.position + Vector2(rect.size.x * 0.5, -14.0 * S), 27.0 * S, Color("#ffe9c4"), rect.size.x)
	rr(Rect2(rect.position + Vector2(rect.size.x * 0.36, rect.size.y * 0.38), Vector2(rect.size.x * 0.28, rect.size.y * 0.62)), Color("#3d2412"), 6.0 * S)
	for i in 2:
		rr(Rect2(rect.position + Vector2(rect.size.x * (0.10 + i * 0.62), rect.size.y * 0.30), Vector2(rect.size.x * 0.24, rect.size.y * 0.30)), Color("#ffe9a8"), 5.0 * S, Color("#3d2412"), 3)
	# porch posts + roof
	draw_rect(Rect2(rect.position + Vector2(-12, rect.size.y * 0.20), Vector2(rect.size.x + 24.0 * S, 12.0 * S)), Color("#5d3a1a"))

func _draw_bottle(p: Vector2, golden: bool, shattered: bool) -> void:
	var body := Color("#ffd60a") if golden else Color("#2e9e6b")
	if shattered:
		for i in 5:
			var shard := PackedVector2Array([p + Vector2((i - 2) * 13, 6) * S, p + Vector2((i - 2) * 13 + 8, 6) * S, p + Vector2((i - 2) * 13 + 4, -12 - (i % 3) * 7) * S])
			draw_colored_polygon(shard, Color(body, 0.75))
		return
	rr(Rect2(p + Vector2(-17, -58) * S, Vector2(34, 58) * S), body, 10.0 * S, Color(0, 0, 0, 0.3), 2)
	rr(Rect2(p + Vector2(-8, -86) * S, Vector2(16, 32) * S), body, 6.0 * S, Color(0, 0, 0, 0.3), 2)
	rr(Rect2(p + Vector2(-10, -94) * S, Vector2(20, 10) * S), Color("#c98a4b"), 4.0 * S)
	rr(Rect2(p + Vector2(-17, -40) * S, Vector2(34, 24) * S), Color("#f4ead8"), 4.0 * S)
	draw_line(p + Vector2(-9, -78) * S, p + Vector2(-9, -14) * S, Color(1, 1, 1, 0.65), 5.0 * S)
	if golden:
		text_center("★", p + Vector2(0, -27) * S, 24.0 * S, Color("#b8860b"), 40.0 * S)

func setup_demo() -> void:
	score = 860
	round_num = 3
	wins = 2
	hearts = 3
	phase = "draw"
	draw_t = 0.14
	opp_ms = 1500
	best_ms = 312
	muzzle_t = 0.0
	bottles.clear()

func game_draw() -> void:
	_draw_town()
	var duel := is_duel_round() or phase == "draw" or phase == "wait"
	if phase == "bottles" or (phase == "intro" and not is_duel_round()) or (phase == "result" and not is_duel_round()):
		duel = false
	if duel:
		var gun_up := 0.0
		if phase == "draw":
			gun_up = clampf(draw_t * 1000.0 / float(maxi(opp_ms, 1)), 0.0, 1.0)
		elif phase == "result" and not last_won:
			gun_up = 1.0
		# rival centre stage, player big in foreground (back three-quarter)
		_draw_cowboy(Vector2(W * 0.5, H * 0.60), 1.55 * S, true, gun_up, Color("#37474f"))
		if opp_muzzle_t > 0.0:
			var mp := Vector2(W * 0.5 - 128.0 * S, H * 0.60 - 248.0 * S)
			draw_circle(mp, 30.0 * S, Color(1.0, 0.8, 0.25, 0.9))
			draw_circle(mp, 16.0 * S, Color.WHITE)
		_draw_cowboy(Vector2(W * 0.30, H * 0.94), 2.05 * S, false, 1.0 if (phase == "result" and last_won) or muzzle_t > 0.0 else 0.12, Color("#7a4a26"))
		if muzzle_t > 0.0:
			var mp2 := Vector2(W * 0.30 + 196.0 * S, H * 0.94 - 322.0 * S)
			draw_circle(mp2, 34.0 * S, Color(1.0, 0.8, 0.25, 0.9))
			draw_circle(mp2, 18.0 * S, Color.WHITE)
	else:
		# fence with bottles
		var fence_y := H * 0.52
		for i in 7:
			var fx := W * 0.5 + (i - 3) * 118.0 * S
			rr(Rect2(fx - 11.0 * S, fence_y - 66.0 * S, 22.0 * S, 190.0 * S), Color("#8a5a33"), 7.0 * S, Color("#5d3a1a"), 2)
		for ry in [-38.0, 34.0]:
			rr(Rect2(W * 0.06, fence_y + ry * S, W * 0.88, 20.0 * S), Color("#a9743f"), 8.0 * S, Color("#5d3a1a"), 2)
		for b in bottles:
			var pop := clampf(float(b["t"]) / 0.22, 0.0, 1.0)
			if float(b["t"]) > float(b["life"]) - 0.25:
				pop = clampf((float(b["life"]) - float(b["t"])) / 0.25, 0.0, 1.0)
			_draw_bottle(_bottle_pos(int(b["slot"]), pop), bool(b["golden"]), bool(b["hit"]))
		_draw_cowboy(Vector2(W * 0.30, H * 0.94), 2.05 * S, false, 0.85, Color("#7a4a26"))
		if muzzle_t > 0.0:
			var mp3 := Vector2(W * 0.30 + 196.0 * S, H * 0.94 - 322.0 * S)
			draw_circle(mp3, 34.0 * S, Color(1.0, 0.8, 0.25, 0.9))
			draw_circle(mp3, 18.0 * S, Color.WHITE)
	for s in shots:
		var sp: Vector2 = s["p"]
		draw_circle(sp, (10.0 + float(s["t"]) * 60.0) * S, Color(0.9, 0.8, 0.6, 0.5 - float(s["t"])))
	# HUD
	hud("SCORE  " + str(score), "WINS " + str(wins) + "/" + str(wins_needed))
	var hearts_str := ""
	for i in 3:
		hearts_str += "♥" if i < hearts else "♡"
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), hearts_str, 30.0)
	# phase banners
	var by := top_y() + 128.0 * S
	match phase:
		"intro":
			var label := "ROUND " + str(round_num) + (" — DUEL!" if is_duel_round() else " — BOTTLE RANGE!")
			rr(Rect2(W * 0.5 - 300.0 * S, by - 46.0 * S, 600.0 * S, 92.0 * S), Color(0, 0, 0, 0.45), 24.0 * S)
			text_center(label, Vector2(W * 0.5, by), 44.0 * S, Color.WHITE, 580.0 * S)
		"wait":
			var pulse := 0.75 + 0.25 * sin(time * 5.0)
			text_center("WAIT FOR IT…", Vector2(W * 0.5, by), 52.0 * S, Color(1, 1, 1, pulse), W - 60.0 * S)
			text_center("don't tap yet…", Vector2(W * 0.5, by + 52.0 * S), 30.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)
		"draw":
			var grow := 1.0 + clampf(0.35 - draw_t, 0.0, 0.35) * 1.4
			rr(Rect2(W * 0.5 - 230.0 * S * grow, by - 58.0 * S, 460.0 * S * grow, 116.0 * S), col("accent"), 28.0 * S, Color.WHITE, 4)
			text_center("DRAW!", Vector2(W * 0.5, by), 76.0 * S * grow, Color.WHITE, 440.0 * S)
			text_center(str(int(draw_t * 1000.0)) + " ms", Vector2(W * 0.5, by + 92.0 * S), 38.0 * S, Color.WHITE, 300.0 * S)
		"bottles":
			chip(Rect2(W * 0.5 - 190.0 * S, by - 30.0 * S, 380.0 * S, 60.0 * S), "BOTTLES " + str(bottle_hits) + "/" + str(bottle_goal) + "   TIME " + str(int(ceil(bottle_time))), 30.0)
		"result":
			rr(Rect2(W * 0.5 - 320.0 * S, by - 70.0 * S, 640.0 * S, 150.0 * S), Color(0, 0, 0, 0.55), 26.0 * S, Color(1, 1, 1, 0.35), 2)
			text_center("YOU WIN THE ROUND!" if last_won else "ROUND LOST", Vector2(W * 0.5, by - 26.0 * S), 42.0 * S, col("accent2") if last_won else Color("#ff9a9a"), 620.0 * S)
			draw_wrapped(last_msg, W * 0.5, by + 24.0 * S, 28.0 * S, Color.WHITE, 580.0 * S, 1.2)
	if best_ms < 9999 and phase != "result":
		text_center("Best draw: " + str(best_ms) + " ms", Vector2(W * 0.5, bottom_y() - 128.0 * S), 27.0 * S, Color(1, 1, 1, 0.9), W - 60.0 * S)
