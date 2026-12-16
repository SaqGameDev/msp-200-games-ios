extends "res://scripts/framework.gd"
# Boxing Ring Champion — cartoon bout: jab/cross/hook, block, dodge, telegraphs, rounds.

var my_hp: float = 100.0
var ai_hp: float = 100.0
var my_stam: float = 100.0
var ai_stam: float = 100.0
var round_no: int = 1
var round_t: float = 40.0
var phase: String = "fight" # fight, break, done
var phase_t: float = 0.0
var player_x: float = 0.0
var player_target: float = 0.0
var ai_x: float = 0.0
var my_punch: String = ""
var my_punch_t: float = 0.0
var my_cooldown: float = 0.0
var block_t: float = 0.0
var dodge_t: float = 0.0
var my_flash: float = 0.0
var ai_state: String = "idle" # idle, telegraph, punch, stunned, block
var ai_t: float = 1.2
var ai_punch_kind: String = "jab"
var ai_flash: float = 0.0
var ai_blocking: bool = false
var hits_landed: int = 0
var msg: String = ""
var msg_t: float = 0.0
var keys_held: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Boxing Ring Champion",
		"tagline": "Jab, cross, hook — win the belt by KO or points!",
		"howto": "Cartoon boxing, no gore — just big gloves and bigger hearts. Tap JAB for a fast poke, CROSS for solid damage, and HOOK for a slow haymaker. Punches cost stamina, so do not mash: an empty stamina bar leaves you open.\n\nWatch the opponent: when a glove pulls back and flashes, a punch is coming! Tap BLOCK to soak it up or DODGE to slip it, then counter while they recover. Hitting them mid-telegraph interrupts the punch for bonus points.\n\nDrag or A/D to step in and out — punches only land in range. Win by KO, or lead on health after 3 rounds. Each level the opponent hits harder and telegraphs for less time!",
		"seed": 11333, "sfx_base": 330.0,
		"music_notes": [220.0, 261.6, 329.6, 261.6, 196.0, 293.7],
		"palette": {"bg_top": Color("#2b1020"), "bg_bottom": Color("#4a1428"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#331324")},
		"over_demo": "Outpointed this time — guard up and take the rematch!",
	}

func floor_y() -> float:
	return H * 0.80

func game_start() -> void:
	my_hp = 100.0
	ai_hp = 100.0
	my_stam = 100.0
	ai_stam = 100.0
	round_no = 1
	round_t = 40.0
	phase = "fight"
	hits_landed = 0
	player_x = W * 0.36
	player_target = player_x
	ai_x = W * 0.64
	ai_state = "idle"
	ai_t = 1.4
	msg = "ROUND 1 — FIGHT!"
	msg_t = 1.4
	set_hint("Watch for the flashing glove — BLOCK or DODGE!")

func _in_range() -> bool:
	return ai_x - player_x < 330.0 * S

func _player_punch(kind: String) -> void:
	if phase != "fight" or my_cooldown > 0.0:
		return
	var cost := 10.0
	var dmg := 4.0
	var cd := 0.38
	match kind:
		"cross":
			cost = 16.0
			dmg = 7.0
			cd = 0.55
		"hook":
			cost = 26.0
			dmg = 12.0
			cd = 0.85
	if my_stam < cost:
		floater(Vector2(player_x, floor_y() - 330.0 * S), "OUT OF BREATH", Color.WHITE)
		play_sfx("hit", 0.6)
		return
	my_stam -= cost
	my_punch = kind
	my_punch_t = 0.30
	my_cooldown = cd
	block_t = 0.0
	play_sfx("shoot", 1.25)
	if not _in_range():
		floater(Vector2(player_x + 90.0 * S, floor_y() - 300.0 * S), "TOO FAR", Color.WHITE)
		return
	var interrupted := ai_state == "telegraph"
	if ai_blocking or ai_state == "block":
		dmg *= 0.25
		floater(Vector2(ai_x, floor_y() - 350.0 * S), "BLOCKED", Color("#7fd4f7"))
		play_sfx("bounce", 0.7)
	else:
		floater(Vector2(ai_x, floor_y() - 350.0 * S), kind.to_upper() + " +" + str(int(dmg * 12.0)), col("accent2"))
		play_sfx("hit", 1.0)
	ai_hp = maxf(0.0, ai_hp - dmg)
	ai_flash = 0.22
	hits_landed += 1
	add_score(int(dmg * 12.0))
	burst(Vector2(ai_x - 40.0 * S, floor_y() - 285.0 * S), col("accent2"), 12, 260.0)
	add_shake(3.0 + dmg * 0.35)
	if interrupted:
		add_score(60)
		floater(Vector2(ai_x, floor_y() - 410.0 * S), "INTERRUPTED +60", col("accent2"))
		ai_state = "stunned"
		ai_t = 1.1
		play_sfx("match")
	if ai_hp <= 0.0:
		_end_bout(true, "KNOCKOUT in round " + str(round_no) + "! " + str(hits_landed) + " punches landed. The belt is yours — level " + str(level + 1) + " brings a tougher challenger.")

func _ai_land_punch() -> void:
	var dmg := 5.0 + level * 1.1
	if ai_punch_kind == "hook":
		dmg = 10.0 + level * 1.6
	elif ai_punch_kind == "cross":
		dmg = 7.5 + level * 1.3
	if dodge_t > 0.0:
		add_score(40)
		floater(Vector2(player_x, floor_y() - 380.0 * S), "SLIPPED IT +40", col("accent2"))
		play_sfx("pop", 1.3)
		ai_state = "stunned"
		ai_t = 0.8
		return
	if block_t > 0.0:
		dmg *= 0.22
		my_stam = maxf(0.0, my_stam - 8.0)
		floater(Vector2(player_x, floor_y() - 380.0 * S), "BLOCKED", Color("#7fd4f7"))
		play_sfx("bounce", 0.65)
	else:
		floater(Vector2(player_x, floor_y() - 380.0 * S), "OUCH -" + str(int(dmg)), Color("#ff8a8a"))
		play_sfx("hit", 0.75)
		add_shake(7.0)
	my_hp = maxf(0.0, my_hp - dmg)
	my_flash = 0.22
	burst(Vector2(player_x + 40.0 * S, floor_y() - 285.0 * S), col("accent"), 12, 260.0)
	if my_hp <= 0.0:
		_end_bout(false, "Knocked out in round " + str(round_no) + ". Block or dodge when the glove flashes, then counter!")

func _end_bout(won: bool, text: String) -> void:
	if phase == "done":
		return
	phase = "done"
	if won:
		add_score(600)
	finish_game(won, text, "CHAMPION!" if won else "KNOCKED OUT")

func _next_round() -> void:
	round_no += 1
	if round_no > 3:
		if my_hp > ai_hp:
			_end_bout(true, "Won on points after 3 rounds (" + str(int(my_hp)) + " vs " + str(int(ai_hp)) + " health)! " + str(hits_landed) + " punches landed.")
		elif ai_hp > my_hp:
			_end_bout(false, "Lost on points after 3 rounds (" + str(int(my_hp)) + " vs " + str(int(ai_hp)) + " health). Land more clean punches next time!")
		else:
			_end_bout(false, "A dead-even draw after 3 rounds — the judges keep the belt. One more clean hook would have done it!")
		return
	round_t = 40.0
	phase = "fight"
	my_stam = minf(100.0, my_stam + 45.0)
	ai_stam = minf(100.0, ai_stam + 45.0)
	my_hp = minf(100.0, my_hp + 6.0)
	ai_hp = minf(100.0, ai_hp + 6.0)
	ai_state = "idle"
	ai_t = 1.2
	msg = "ROUND " + str(round_no) + " — FIGHT!"
	msg_t = 1.4
	play_sfx("match")

func game_update(delta: float) -> void:
	my_punch_t = maxf(0.0, my_punch_t - delta)
	my_cooldown = maxf(0.0, my_cooldown - delta)
	block_t = maxf(0.0, block_t - delta)
	dodge_t = maxf(0.0, dodge_t - delta)
	my_flash = maxf(0.0, my_flash - delta)
	ai_flash = maxf(0.0, ai_flash - delta)
	msg_t = maxf(0.0, msg_t - delta)
	if phase == "done":
		return
	if keys_held.get(KEY_A, false) or keys_held.get(KEY_LEFT, false):
		player_target -= 430.0 * S * delta
	if keys_held.get(KEY_D, false) or keys_held.get(KEY_RIGHT, false):
		player_target += 430.0 * S * delta
	player_x = lerpf(player_x, clampf(player_target, W * 0.16, W * 0.52), clampf(delta * 12.0, 0.0, 1.0))
	# opponent drifts to keep a fighting distance
	var ai_goal := clampf(player_x + 265.0 * S + sin(time * 1.3) * 34.0 * S, W * 0.48, W * 0.84)
	ai_x = lerpf(ai_x, ai_goal, clampf(delta * (1.6 + level * 0.25), 0.0, 1.0))
	my_stam = minf(100.0, my_stam + delta * (9.0 if block_t <= 0.0 else 4.0))
	ai_stam = minf(100.0, ai_stam + delta * 8.0)
	if phase == "break":
		phase_t -= delta
		if phase_t <= 0.0:
			_next_round()
		return
	round_t -= delta
	if round_t <= 0.0:
		phase = "break"
		phase_t = 2.2
		msg = "END OF ROUND " + str(round_no)
		msg_t = 2.2
		play_sfx("coin")
		return
	# AI brain
	ai_t -= delta
	ai_blocking = ai_state == "block"
	if ai_t <= 0.0:
		match ai_state:
			"idle":
				var roll := rng.randf()
				if roll < 0.62 and ai_stam > 22.0:
					ai_state = "telegraph"
					ai_punch_kind = ["jab", "cross", "hook"][rng.randi_range(0, 2)]
					ai_t = clampf(0.85 - level * 0.07, 0.42, 0.85) * (1.25 if ai_punch_kind == "hook" else 1.0)
					play_sfx("pop", 0.7)
				elif roll < 0.82:
					ai_state = "block"
					ai_t = rng.randf_range(0.6, 1.1)
				else:
					ai_t = rng.randf_range(0.35, 0.8) / (1.0 + level * 0.12)
			"telegraph":
				ai_state = "punch"
				ai_t = 0.32
				ai_stam = maxf(0.0, ai_stam - 16.0)
				play_sfx("shoot", 1.0)
				if ai_x - player_x < 360.0 * S:
					_ai_land_punch()
				else:
					floater(Vector2(ai_x - 90.0 * S, floor_y() - 330.0 * S), "WHIFF", Color.WHITE)
			"punch", "block", "stunned":
				ai_state = "idle"
				ai_t = rng.randf_range(0.45, 1.05) / (1.0 + level * 0.14)

func game_press(pos: Vector2) -> void:
	player_target = pos.x

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	player_target = pos.x

func game_button(id: String) -> bool:
	if phase != "fight":
		return id in ["jab", "cross", "hook", "block", "dodge"]
	match id:
		"jab", "cross", "hook":
			_player_punch(id)
			return true
		"block":
			block_t = 0.85
			play_sfx("click")
			return true
		"dodge":
			if dodge_t <= 0.0 and my_stam >= 8.0:
				dodge_t = 0.55
				my_stam -= 8.0
				player_target -= 95.0 * S
				play_sfx("pop", 1.2)
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if not pressed:
		return
	match k:
		KEY_1, KEY_J:
			game_button("jab")
		KEY_2, KEY_K:
			game_button("cross")
		KEY_3, KEY_L:
			game_button("hook")
		KEY_S, KEY_DOWN:
			game_button("block")
		KEY_SPACE, KEY_W, KEY_UP:
			game_button("dodge")

func setup_demo() -> void:
	score = 1240
	my_hp = 72.0
	ai_hp = 58.0
	my_stam = 64.0
	ai_stam = 70.0
	round_no = 2
	round_t = 27.0
	phase = "fight"
	hits_landed = 14
	player_x = W * 0.38
	player_target = player_x
	ai_x = W * 0.63
	ai_state = "telegraph"
	ai_punch_kind = "hook"
	ai_t = 0.9
	my_punch = "cross"
	my_punch_t = 0.2
	msg = ""
	msg_t = 0.0

func _draw_boxer(x: float, flip: float, shorts: Color, glove: Color, punch: String, punch_t: float, blocking: bool, flash: float, telegraph: bool) -> void:
	var base := floor_y()
	var bob := sin(time * 4.2 + (0.0 if flip > 0.0 else 1.7)) * 6.0 * S
	var hip := Vector2(x, base - 118.0 * S + bob)
	draw_circle(Vector2(x, base + 10.0 * S), 52.0 * S, Color(0, 0, 0, 0.28))
	# legs + boots
	draw_line(hip, Vector2(x + flip * 38.0 * S, base - 52.0 * S), Color("#f2c49b"), 19.0 * S)
	draw_line(Vector2(x + flip * 38.0 * S, base - 52.0 * S), Vector2(x + flip * 46.0 * S, base - 6.0 * S), Color("#f2c49b"), 17.0 * S)
	draw_line(hip, Vector2(x - flip * 42.0 * S, base - 48.0 * S), Color("#f2c49b"), 19.0 * S)
	draw_line(Vector2(x - flip * 42.0 * S, base - 48.0 * S), Vector2(x - flip * 58.0 * S, base - 6.0 * S), Color("#f2c49b"), 17.0 * S)
	rr(Rect2(x + flip * 46.0 * S - 20.0 * S, base - 20.0 * S, 44.0 * S, 18.0 * S), Color.WHITE, 7.0 * S)
	rr(Rect2(x - flip * 58.0 * S - 20.0 * S, base - 20.0 * S, 44.0 * S, 18.0 * S), Color.WHITE, 7.0 * S)
	# shorts + torso
	rr(Rect2(x - 36.0 * S, base - 152.0 * S + bob, 72.0 * S, 52.0 * S), shorts, 14.0 * S)
	rr(Rect2(x - 36.0 * S, base - 152.0 * S + bob, 72.0 * S, 14.0 * S), Color.WHITE, 6.0 * S)
	var torso := Color("#f2c49b").lightened(flash * 1.8)
	rr(Rect2(x - 34.0 * S, base - 238.0 * S + bob, 68.0 * S, 92.0 * S), torso, 24.0 * S)
	draw_arc(Vector2(x + flip * 8.0 * S, base - 196.0 * S + bob), 20.0 * S, 0.2, PI - 0.2, 14, Color(0, 0, 0, 0.18), 5.0 * S)
	# head with headgear
	var head := Vector2(x + flip * 6.0 * S, base - 272.0 * S + bob)
	draw_circle(head, 31.0 * S, torso)
	draw_arc(head, 32.0 * S, PI * 0.95, PI * 2.05, 20, glove, 15.0 * S)
	draw_circle(head + Vector2(flip * 12.0 * S, -2.0 * S), 4.5 * S, Color("#263238"))
	draw_arc(head + Vector2(flip * 10.0 * S, 12.0 * S), 10.0 * S, 0.3, PI - 0.6, 10, Color("#8a5a3a"), 4.0 * S)
	# gloves: guard / block / punch / telegraph pull-back
	var shoulder := Vector2(x + flip * 24.0 * S, base - 222.0 * S + bob)
	var guard := Vector2(x + flip * 62.0 * S, base - 248.0 * S + bob)
	var rear := Vector2(x + flip * 38.0 * S, base - 214.0 * S + bob)
	if blocking:
		guard = head + Vector2(flip * 30.0 * S, 6.0 * S)
		rear = head + Vector2(flip * 24.0 * S, 34.0 * S)
	if telegraph:
		rear = Vector2(x - flip * 58.0 * S, base - 262.0 * S + bob)
		if int(time * 10.0) % 2 == 0:
			draw_arc(rear, 40.0 * S, 0, TAU, 28, col("accent2"), 6.0 * S)
		text_center("!", rear + Vector2(0, -62.0 * S), 52.0 * S, col("accent2"), 70.0 * S)
	if punch_t > 0.0 and punch != "":
		var ext := sin((0.30 - punch_t) / 0.30 * PI)
		var reach := 150.0 * S if punch == "jab" else (175.0 * S if punch == "cross" else 160.0 * S)
		var lift := -18.0 * S if punch == "hook" else 0.0
		guard = Vector2(x + flip * (62.0 * S + reach * ext), base - 252.0 * S + bob + lift * ext)
		for i in 3:
			draw_line(guard - Vector2(flip * (34.0 + i * 18.0) * S, (float(i) - 1.0) * 16.0 * S), guard - Vector2(flip * (58.0 + i * 18.0) * S, (float(i) - 1.0) * 16.0 * S), Color(1, 1, 1, 0.55), 5.0 * S)
	draw_line(shoulder, rear, torso, 17.0 * S)
	draw_circle(rear, 27.0 * S, glove.darkened(0.15))
	draw_circle(rear + Vector2(-flip * 8.0 * S, -9.0 * S), 10.0 * S, Color(1, 1, 1, 0.35))
	draw_line(shoulder, guard, torso, 18.0 * S)
	draw_circle(guard, 30.0 * S, glove.lightened(flash))
	draw_circle(guard + Vector2(-flip * 9.0 * S, -10.0 * S), 11.0 * S, Color(1, 1, 1, 0.4))
	rr(Rect2(guard.x - 16.0 * S, guard.y + 20.0 * S, 32.0 * S, 12.0 * S), Color.WHITE, 5.0 * S)

func _bar(rect: Rect2, frac: float, fill: Color, label: String) -> void:
	rr(rect, Color(0, 0, 0, 0.45), rect.size.y / 2.0, Color(1, 1, 1, 0.4), 2)
	var inner := Rect2(rect.position + Vector2(3, 3) * S, Vector2(maxf(0.0, (rect.size.x - 6.0 * S) * clampf(frac, 0.0, 1.0)), rect.size.y - 6.0 * S))
	if inner.size.x > 4.0:
		rr(inner, fill, inner.size.y / 2.0)
	text_center(label, rect.get_center(), 22.0 * S, Color.WHITE, rect.size.x)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#4a1428"))
	rr(Rect2(c + Vector2(-r * 1.0, r * 0.58), Vector2(r * 2.0, r * 0.34)), Color("#d9dee6"), r * 0.06)
	for i in 3:
		var ry := c.y + r * (-0.52 + float(i) * 0.34)
		draw_line(c + Vector2(-r * 1.0, ry), c + Vector2(r * 1.0, ry), col("accent") if i % 2 == 0 else Color.WHITE, r * 0.07)
	for px in [-1.0, 1.0]:
		rr(Rect2(c + Vector2(px * r - r * 0.09, -r * 0.72), Vector2(r * 0.18, r * 1.3)), Color("#263238"), r * 0.05)
		rr(Rect2(c + Vector2(px * r - r * 0.13, -r * 0.78), Vector2(r * 0.26, r * 0.3)), col("accent2"), r * 0.06)
	# two gloves meeting in the middle
	for side in [-1.0, 1.0]:
		var g := c + Vector2(side * r * 0.34, -r * 0.08)
		draw_line(g + Vector2(side * r * 0.5, r * 0.42), g + Vector2(side * r * 0.16, r * 0.16), Color("#f2c49b"), r * 0.2)
		draw_circle(g, r * 0.40, col("accent") if side < 0.0 else Color("#1d6fb8"))
		draw_circle(g + Vector2(-side * r * 0.13, -r * 0.14), r * 0.15, Color(1, 1, 1, 0.4))
		rr(Rect2(g + Vector2(-r * 0.2, r * 0.3), Vector2(r * 0.4, r * 0.16)), Color.WHITE, r * 0.06)
	for i in 8:
		var a := float(i) * TAU / 8.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.16 + Vector2(0, -r * 0.08), c + Vector2(cos(a), sin(a)) * r * 0.30 + Vector2(0, -r * 0.08), col("accent2"), r * 0.06)
	# championship belt
	rr(Rect2(c + Vector2(-r * 0.62, r * 0.72), Vector2(r * 1.24, r * 0.24)), Color("#5a3a1a"), r * 0.08)
	draw_circle(c + Vector2(0, r * 0.84), r * 0.20, col("accent2"))
	draw_circle(c + Vector2(0, r * 0.84), r * 0.12, Color("#e6a817"))

func game_draw() -> void:
	# arena crowd + spotlight
	var cr := RandomNumberGenerator.new()
	cr.seed = 11333
	for i in 90:
		var px := cr.randf() * W
		var py := top_y() + 70.0 * S + cr.randf() * H * 0.16
		draw_circle(Vector2(px, py), 7.0 * S, Color([Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color("#b8f0d8")][i % 4], 0.45))
	var spot := PackedVector2Array([Vector2(W * 0.42, 0), Vector2(W * 0.58, 0), Vector2(W * 0.86, floor_y()), Vector2(W * 0.14, floor_y())])
	draw_colored_polygon(spot, Color(1, 0.95, 0.8, 0.10))
	# ring platform, apron, ropes, posts
	rr(Rect2(W * 0.06, floor_y(), W * 0.88, 34.0 * S), Color("#d9dee6"), 8.0 * S)
	rr(Rect2(W * 0.06, floor_y() + 34.0 * S, W * 0.88, 52.0 * S), Color("#8e1f2f"), 8.0 * S)
	text_center("CHAMPIONSHIP NIGHT", Vector2(W * 0.5, floor_y() + 60.0 * S), 30.0 * S, Color.WHITE, 560.0 * S)
	draw_arc(Vector2(W * 0.5, floor_y() + 16.0 * S), 120.0 * S, 0, PI, 28, Color(0.55, 0.62, 0.72, 0.8), 5.0 * S)
	for i in 3:
		var ry := floor_y() - (120.0 + float(i) * 78.0) * S
		draw_line(Vector2(W * 0.07, ry), Vector2(W * 0.93, ry), col("accent") if i % 2 == 0 else Color.WHITE, 8.0 * S)
	for px in [0.07, 0.93]:
		rr(Rect2(W * px - 13.0 * S, floor_y() - 300.0 * S, 26.0 * S, 306.0 * S), Color("#263238"), 9.0 * S)
		rr(Rect2(W * px - 20.0 * S, floor_y() - 322.0 * S, 40.0 * S, 52.0 * S), col("accent2"), 10.0 * S)
	# boxers (opponent behind, player in front)
	_draw_boxer(ai_x, -1.0, Color("#1d6fb8"), Color("#1d6fb8"), ai_punch_kind if ai_state == "punch" else "", ai_t if ai_state == "punch" else 0.0, ai_blocking, ai_flash, ai_state == "telegraph")
	_draw_boxer(player_x - (46.0 * S if dodge_t > 0.0 else 0.0), 1.0, col("accent"), col("accent"), my_punch, my_punch_t, block_t > 0.0, my_flash, false)
	text_center("YOU", Vector2(player_x, floor_y() + 104.0 * S), 24.0 * S, Color.WHITE, 140.0 * S)
	# health + stamina bars
	var bw := W * 0.34
	_bar(Rect2(margin(), top_y() + 62.0 * S, bw, 34.0 * S), my_hp / 100.0, Color("#2ee66b") if my_hp > 30.0 else col("accent"), "YOU  " + str(int(my_hp)))
	_bar(Rect2(margin(), top_y() + 102.0 * S, bw * 0.8, 22.0 * S), my_stam / 100.0, col("accent2"), "STAMINA")
	_bar(Rect2(W - margin() - bw, top_y() + 62.0 * S, bw, 34.0 * S), ai_hp / 100.0, Color("#ff8a3d") if ai_hp > 30.0 else col("accent"), "OPP LV" + str(level) + "  " + str(int(ai_hp)))
	_bar(Rect2(W - margin() - bw * 0.8, top_y() + 102.0 * S, bw * 0.8, 22.0 * S), ai_stam / 100.0, Color("#7fd4f7"), "STAMINA")
	# round clock
	var clock := Rect2(W * 0.5 - 105.0 * S, top_y() + 58.0 * S, 210.0 * S, 76.0 * S)
	rr(clock, Color("#1c0a14"), 16.0 * S, Color(1, 1, 1, 0.35), 2)
	text_center("ROUND " + str(mini(round_no, 3)) + " / 3", Vector2(W * 0.5, clock.position.y + 26.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), 200.0 * S)
	text_center(str(maxi(0, int(ceil(round_t)))), Vector2(W * 0.5, clock.position.y + 58.0 * S), 38.0 * S, col("accent2"), 200.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.30), 52.0 * S, col("accent2"), W - 160.0 * S)
	if ai_state == "telegraph" and phase == "fight":
		text_center("INCOMING " + ai_punch_kind.to_upper() + "!", Vector2(W * 0.5, H * 0.375), 34.0 * S, Color("#ff8a8a"), 520.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "")
		var btn_w := 150.0 * S
		var by := bottom_y() - 80.0 * S
		add_button("block", Rect2(margin(), by, btn_w, 70.0 * S), "BLOCK", Color("#1d6fb8"), Color.WHITE, 30.0)
		add_button("dodge", Rect2(margin() + btn_w + 12.0 * S, by, btn_w, 70.0 * S), "DODGE", Color("#7b2d8b"), Color.WHITE, 30.0)
		add_button("jab", Rect2(W - margin() - btn_w * 3.0 - 24.0 * S, by, btn_w, 70.0 * S), "JAB", col("accent"), Color.WHITE, 32.0)
		add_button("cross", Rect2(W - margin() - btn_w * 2.0 - 12.0 * S, by, btn_w, 70.0 * S), "CROSS", Color("#ff8a3d"), Color.WHITE, 30.0)
		add_button("hook", Rect2(W - margin() - btn_w, by, btn_w, 70.0 * S), "HOOK", col("accent2"), Color("#4a2c00"), 32.0)
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
