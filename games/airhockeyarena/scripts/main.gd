extends "res://scripts/framework.gd"
# Air Hockey Arena — drag your mallet, smash the puck past the AI, first to 7!

const WIN_GOALS := 7

var puck: Vector2 = Vector2.ZERO # table-pixel coords
var puck_vel: Vector2 = Vector2.ZERO
var player: Vector2 = Vector2.ZERO
var player_target: Vector2 = Vector2.ZERO
var player_vel: Vector2 = Vector2.ZERO
var ai: Vector2 = Vector2.ZERO
var ai_vel: Vector2 = Vector2.ZERO
var ai_target: Vector2 = Vector2.ZERO
var ai_react_t: float = 0.0
var ai_error: float = 0.0
var my_goals: int = 0
var ai_goals: int = 0
var phase: String = "countdown" # countdown / play / celebrate
var phase_t: float = 0.0
var last_scorer: String = ""
var dragging: bool = false
var keys_held: Dictionary = {}
var puck_trail: Array = []
var goal_flash: float = 0.0
var saves: int = 0

func config() -> Dictionary:
	return {
		"title": "Air Hockey Arena",
		"tagline": "First to seven goals takes the arena!",
		"howto": "Drag your red mallet around your half of the table to block and smash the puck. The faster you swing, the harder the shot — angle your hits to bounce the puck off the side walls past the AI goalie.\n\nScore in the goal at the top; defend the goal at the bottom. First to 7 goals wins the match.\n\nThe AI gets faster and sharper every level, so mix up your shots: bank shots, fakes and sudden smashes all work!",
		"seed": 10535, "sfx_base": 659.3,
		"music_notes": [659.3, 783.99, 880.0, 783.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#0a2a52"), "bg_bottom": Color("#0e5a8a"), "accent": Color("#ff4757"), "accent2": Color("#7fd4f7"), "panel": Color("#0d3560")},
		"over_demo": "The AI reached seven goals first.",
	}

func table_rect() -> Rect2:
	var y0 := top_y() + 142.0 * S
	var y1 := bottom_y() - 64.0 * S
	return Rect2(margin(), y0, W - 2.0 * margin(), y1 - y0)

func tp(nx: float, ny: float) -> Vector2:
	var t := table_rect()
	return Vector2(nx * t.size.x, ny * t.size.y)

func puck_r() -> float:
	return 17.0 * S

func mallet_r() -> float:
	return 38.0 * S

func goal_half() -> float:
	return table_rect().size.x * 0.17

func game_start() -> void:
	my_goals = 0
	ai_goals = 0
	saves = 0
	dragging = false
	keys_held.clear()
	goal_flash = 0.0
	_faceoff(true)
	set_hint("Drag your mallet — first to " + str(WIN_GOALS) + " goals!")

func _faceoff(first: bool = false) -> void:
	puck = tp(0.5, 0.5)
	puck_vel = Vector2.ZERO
	puck_trail.clear()
	player = tp(0.5, 0.82)
	player_target = player
	player_vel = Vector2.ZERO
	ai = tp(0.5, 0.18)
	ai_target = ai
	ai_vel = Vector2.ZERO
	phase = "countdown"
	phase_t = 1.6 if first else 1.25

func game_press(pos: Vector2) -> void:
	dragging = true
	_set_player_target(pos)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	dragging = true
	_set_player_target(pos)

func game_release(_pos: Vector2) -> void:
	dragging = false

func _set_player_target(screen_pos: Vector2) -> void:
	var t := table_rect()
	var p := screen_pos - t.position
	# mallet stays in the player's half
	player_target = Vector2(
		clampf(p.x, mallet_r(), t.size.x - mallet_r()),
		clampf(p.y, t.size.y * 0.52, t.size.y - mallet_r()))

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S]:
		keys_held[k] = pressed

func _key_dir() -> Vector2:
	var v := Vector2.ZERO
	if bool(keys_held.get(KEY_LEFT, false)) or bool(keys_held.get(KEY_A, false)):
		v.x -= 1.0
	if bool(keys_held.get(KEY_RIGHT, false)) or bool(keys_held.get(KEY_D, false)):
		v.x += 1.0
	if bool(keys_held.get(KEY_UP, false)) or bool(keys_held.get(KEY_W, false)):
		v.y -= 1.0
	if bool(keys_held.get(KEY_DOWN, false)) or bool(keys_held.get(KEY_S, false)):
		v.y += 1.0
	return v

func game_update(delta: float) -> void:
	var d := minf(delta, 0.04)
	goal_flash = maxf(0.0, goal_flash - d * 1.6)
	# player mallet follows the drag with velocity tracking for shot power
	var kd := _key_dir()
	if kd != Vector2.ZERO:
		var t := table_rect()
		player_target += kd * 620.0 * S * d
		player_target = Vector2(
			clampf(player_target.x, mallet_r(), t.size.x - mallet_r()),
			clampf(player_target.y, t.size.y * 0.52, t.size.y - mallet_r()))
	var prev_player := player
	player = player.lerp(player_target, clampf(d * 22.0, 0.0, 1.0))
	if d > 0.0:
		player_vel = (player - prev_player) / d
		if player_vel.length() > 1500.0 * S:
			player_vel = player_vel.normalized() * 1500.0 * S
	_update_ai(d)
	if phase == "countdown":
		phase_t -= d
		if phase_t <= 0.0:
			phase = "play"
			# gentle serve toward whoever conceded (or random-ish at start)
			var dir_y := 1.0 if last_scorer == "ai" else -1.0
			if last_scorer == "":
				dir_y = 1.0
			puck_vel = Vector2(rng.randf_range(-90.0, 90.0) * S, dir_y * 300.0 * S)
			play_sfx("bounce", 1.1)
		return
	if phase == "celebrate":
		phase_t -= d
		puck += puck_vel * d
		puck_vel *= exp(-2.2 * d)
		if phase_t <= 0.0:
			if my_goals >= WIN_GOALS:
				var bonus := 500 + (WIN_GOALS - ai_goals) * 120 + saves * 15
				add_score(bonus)
				finish_game(true, "You win " + str(my_goals) + "-" + str(ai_goals) + "! " + str(saves) + " saves along the way. Bonus +" + str(bonus) + ".")
			elif ai_goals >= WIN_GOALS:
				finish_game(false, "The AI takes it " + str(ai_goals) + "-" + str(my_goals) + ". Bank shots off the side walls beat a fast goalie!")
			else:
				_faceoff()
		return
	# play phase: puck physics in substeps
	var steps := 3
	var sd := d / float(steps)
	for s in steps:
		puck += puck_vel * sd
		puck_vel *= exp(-0.16 * sd)
		if puck_vel.length() > 1450.0 * S:
			puck_vel = puck_vel.normalized() * 1450.0 * S
		_collide_mallet(player, player_vel, true)
		_collide_mallet(ai, ai_vel, false)
		if _collide_walls():
			return # goal scored
	puck_trail.append(puck)
	if puck_trail.size() > 14:
		puck_trail.remove_at(0)

func _update_ai(d: float) -> void:
	var t := table_rect()
	ai_react_t -= d
	if ai_react_t <= 0.0:
		ai_react_t = maxf(0.05, 0.30 - level * 0.035)
		ai_error = rng.randf_range(-1.0, 1.0) * maxf(6.0, 52.0 - level * 7.0) * S
		if phase == "play" and puck.y < t.size.y * 0.58:
			# track / attack: aim slightly behind the puck to strike it down-table
			var lead := puck + puck_vel * (0.10 + level * 0.012)
			ai_target = Vector2(lead.x + ai_error, minf(lead.y - mallet_r() * 0.55, t.size.y * 0.46))
			if puck_vel.y < -60.0 * S and puck.y < t.size.y * 0.34:
				# defensive: guard the goal mouth
				ai_target = Vector2(t.size.x * 0.5 + (lead.x - t.size.x * 0.5) * 0.72 + ai_error * 0.5, t.size.y * 0.13)
		else:
			ai_target = Vector2(t.size.x * 0.5 + sin(time * 1.7) * t.size.x * 0.10, t.size.y * 0.17)
	ai_target = Vector2(
		clampf(ai_target.x, mallet_r(), t.size.x - mallet_r()),
		clampf(ai_target.y, mallet_r(), t.size.y * 0.48))
	var max_speed := minf(300.0 + level * 62.0, 760.0) * S
	var prev := ai
	var to_target := ai_target - ai
	if to_target.length() > 1.0:
		ai += to_target.normalized() * minf(to_target.length(), max_speed * d)
	if d > 0.0:
		ai_vel = (ai - prev) / d

func _collide_mallet(mallet: Vector2, mvel: Vector2, is_player: bool) -> void:
	var diff := puck - mallet
	var min_dist := puck_r() + mallet_r()
	if diff.length() < min_dist and diff.length() > 0.001:
		var normal := diff.normalized()
		puck = mallet + normal * min_dist
		var rel := puck_vel - mvel
		var vn := rel.dot(normal)
		if vn < 0.0:
			puck_vel = rel - normal * vn * 1.92 + mvel
			# minimum lively speed after a solid hit
			if puck_vel.length() < 330.0 * S:
				puck_vel = normal * 330.0 * S + mvel * 0.35
			play_sfx("hit", 1.15 if is_player else 0.9)
			burst(table_rect().position + puck, Color.WHITE, 7, 180.0)
			if is_player and puck_vel.y < -420.0 * S:
				floater(table_rect().position + puck + Vector2(0, -46.0 * S), "SMASH!", col("accent"))
			if is_player and puck.y > table_rect().size.y * 0.86:
				saves += 1
				add_score(25)

func _collide_walls() -> bool:
	var t := table_rect()
	var r := puck_r()
	var in_goal_x := absf(puck.x - t.size.x * 0.5) < goal_half()
	# side walls
	if puck.x < r:
		puck.x = r
		puck_vel.x = absf(puck_vel.x) * 0.94
		play_sfx("bounce", 0.95)
	elif puck.x > t.size.x - r:
		puck.x = t.size.x - r
		puck_vel.x = -absf(puck_vel.x) * 0.94
		play_sfx("bounce", 0.95)
	# top end: goal or bounce
	if puck.y < r:
		if in_goal_x and puck.y < -r * 0.4:
			_on_goal(true)
			return true
		if not in_goal_x:
			puck.y = r
			puck_vel.y = absf(puck_vel.y) * 0.94
			play_sfx("bounce", 0.95)
		else:
			# inside the goal mouth: keep it centred-ish, no escape sideways
			puck.x = clampf(puck.x, t.size.x * 0.5 - goal_half() + r * 0.4, t.size.x * 0.5 + goal_half() - r * 0.4)
	# bottom end
	if puck.y > t.size.y - r:
		if in_goal_x and puck.y > t.size.y + r * 0.4:
			_on_goal(false)
			return true
		if not in_goal_x:
			puck.y = t.size.y - r
			puck_vel.y = -absf(puck_vel.y) * 0.94
			play_sfx("bounce", 0.95)
		else:
			puck.x = clampf(puck.x, t.size.x * 0.5 - goal_half() + r * 0.4, t.size.x * 0.5 + goal_half() - r * 0.4)
	# goal post bumps
	for post in [Vector2(t.size.x * 0.5 - goal_half(), 0), Vector2(t.size.x * 0.5 + goal_half(), 0),
			Vector2(t.size.x * 0.5 - goal_half(), t.size.y), Vector2(t.size.x * 0.5 + goal_half(), t.size.y)]:
		var diff: Vector2 = puck - Vector2(post)
		if diff.length() < r + 7.0 * S and diff.length() > 0.001:
			var normal: Vector2 = diff.normalized()
			puck = post + normal * (r + 7.0 * S)
			var vn := puck_vel.dot(normal)
			if vn < 0.0:
				puck_vel -= normal * vn * 1.9
				play_sfx("bounce", 1.35)
	return false

func _on_goal(player_scored: bool) -> void:
	phase = "celebrate"
	phase_t = 1.7
	goal_flash = 1.0
	last_scorer = "player" if player_scored else "ai"
	puck_vel *= 0.35
	if player_scored:
		my_goals += 1
		add_score(300)
		play_sfx("match", 1.25)
		add_shake(5.0)
		burst(table_rect().position + tp(0.5, 0.06), col("accent"), 34, 380.0)
		floater(table_rect().position + tp(0.5, 0.16), "GOAL! +300", col("accent"))
	else:
		ai_goals += 1
		play_sfx("lose", 1.3)
		add_shake(7.0)
		burst(table_rect().position + tp(0.5, 0.94), col("accent2"), 26, 320.0)
		floater(table_rect().position + tp(0.5, 0.84), "AI GOAL", col("accent2"))

func setup_demo() -> void:
	score = 975
	my_goals = 3
	ai_goals = 2
	saves = 4
	phase = "play"
	puck = tp(0.62, 0.42)
	puck_vel = Vector2(-330.0, -520.0) * S
	puck_trail = [tp(0.70, 0.52), tp(0.67, 0.48), tp(0.64, 0.45)]
	player = tp(0.44, 0.80)
	player_target = player
	ai = tp(0.58, 0.20)
	ai_target = ai

func _draw_mallet(c: Vector2, main_col: Color, label: String) -> void:
	var r := mallet_r()
	draw_circle(c + Vector2(4, 6) * S, r, Color(0, 0, 0, 0.28))
	draw_circle(c, r, main_col)
	draw_arc(c, r, 0, TAU, 36, Color.WHITE, 3.5 * S)
	draw_circle(c, r * 0.72, main_col.lightened(0.18))
	draw_circle(c, r * 0.46, main_col.darkened(0.12))
	draw_arc(c, r * 0.46, 0, TAU, 28, Color(1, 1, 1, 0.65), 3.0 * S)
	draw_circle(c + Vector2(-r * 0.16, -r * 0.20), r * 0.20, Color(1, 1, 1, 0.55))
	text_center(label, c + Vector2(0, r + 24.0 * S), 22.0 * S, Color(1, 1, 1, 0.85), 140.0 * S)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL " + str(level))
	# match scoreboard
	var sb := Rect2(W * 0.5 - 230.0 * S, top_y() + 68.0 * S, 460.0 * S, 62.0 * S)
	rr(sb, Color(0, 0, 0, 0.38), 20.0 * S, Color(1, 1, 1, 0.25), 1)
	text_center("YOU", sb.position + Vector2(78, 31) * S, 25.0 * S, col("accent"), 130.0 * S)
	text_center(str(my_goals) + "  —  " + str(ai_goals), sb.get_center(), 42.0 * S, Color.WHITE, 220.0 * S)
	text_center("AI", sb.position + Vector2(sb.size.x - 78.0 * S, 31.0 * S), 25.0 * S, col("accent2"), 130.0 * S)
	var t := table_rect()
	# arena surround + ice
	rr(t.grow(14.0 * S), Color("#07203e"), 36.0 * S, col("accent2"), 3)
	rr(t, Color("#dff2fb"), 28.0 * S)
	# ice sheen bands
	for i in 5:
		var yy := t.position.y + t.size.y * (0.12 + i * 0.19)
		rr(Rect2(t.position.x + 16.0 * S, yy, t.size.x - 32.0 * S, 26.0 * S), Color(1, 1, 1, 0.35), 13.0 * S)
	# centre line + circle
	draw_line(t.position + tp(0.02, 0.5), t.position + tp(0.98, 0.5), Color("#e63946"), 6.0 * S)
	draw_arc(t.position + tp(0.5, 0.5), 86.0 * S, 0, TAU, 44, Color("#1a6fd4"), 6.0 * S)
	draw_circle(t.position + tp(0.5, 0.5), 9.0 * S, Color("#1a6fd4"))
	# face-off dots
	for fx in [0.22, 0.78]:
		for fy in [0.26, 0.74]:
			draw_arc(t.position + tp(fx, fy), 34.0 * S, 0, TAU, 30, Color(0.10, 0.44, 0.83, 0.55), 4.0 * S)
			draw_circle(t.position + tp(fx, fy), 6.0 * S, Color("#e63946"))
	# goal creases + goals
	var gh := goal_half()
	for top_goal in [true, false]:
		var gy := t.position.y if top_goal else t.position.y + t.size.y
		var inward := 1.0 if top_goal else -1.0
		var crease := Rect2(Vector2(t.position.x + t.size.x * 0.5 - gh, gy if top_goal else gy - 74.0 * S), Vector2(gh * 2.0, 74.0 * S))
		rr(crease, Color(0.10, 0.44, 0.83, 0.18), 16.0 * S)
		var goal_rect := Rect2(Vector2(t.position.x + t.size.x * 0.5 - gh, gy - (16.0 * S if top_goal else -2.0 * S)), Vector2(gh * 2.0, 18.0 * S))
		var flash := goal_flash if ((top_goal and last_scorer == "player") or (not top_goal and last_scorer == "ai")) else 0.0
		rr(goal_rect, Color("#ffd60a") if flash > 0.25 else Color("#123c52"), 8.0 * S, Color("#e63946"), 3)
		for i in 6:
			var nx := goal_rect.position.x + goal_rect.size.x * float(i) / 5.0
			draw_line(Vector2(nx, goal_rect.position.y), Vector2(nx, goal_rect.position.y + goal_rect.size.y), Color(1, 1, 1, 0.55), 2.0 * S)
		for px in [-gh, gh]:
			draw_circle(Vector2(t.position.x + t.size.x * 0.5 + px, gy), 8.0 * S, Color("#e63946"))
			draw_arc(Vector2(t.position.x + t.size.x * 0.5 + px, gy), 8.0 * S, 0, TAU, 18, Color.WHITE, 2.0 * S)
		text_center("GOAL", Vector2(t.position.x + t.size.x * 0.5, gy + inward * 96.0 * S), 22.0 * S, Color(0.07, 0.23, 0.40, 0.55), 140.0 * S)
	# puck trail + puck
	for i in puck_trail.size():
		draw_circle(t.position + Vector2(puck_trail[i]), puck_r() * 0.8 * float(i + 1) / float(puck_trail.size()),
			Color(0.9, 0.2, 0.3, 0.08 + 0.15 * float(i) / float(maxi(puck_trail.size(), 1))))
	var pp := t.position + puck
	draw_circle(pp + Vector2(3, 5) * S, puck_r(), Color(0, 0, 0, 0.28))
	draw_circle(pp, puck_r(), Color("#e63946"))
	draw_arc(pp, puck_r(), 0, TAU, 30, Color.WHITE, 3.0 * S)
	draw_circle(pp, puck_r() * 0.55, Color("#c22a38"))
	draw_circle(pp + Vector2(-5, -6) * S, 5.0 * S, Color(1, 1, 1, 0.9))
	# mallets
	_draw_mallet(t.position + ai, Color("#1a6fd4"), "AI")
	_draw_mallet(t.position + player, col("accent"), "YOU")
	# phase banners
	if phase == "countdown":
		var n := int(ceil(phase_t / 0.55))
		var label := str(clampi(n, 1, 3)) if phase_t > 0.18 else "GO!"
		draw_circle(t.position + tp(0.5, 0.5), 74.0 * S, Color(0, 0, 0, 0.45))
		draw_arc(t.position + tp(0.5, 0.5), 74.0 * S, 0, TAU, 40, col("accent2"), 4.0 * S)
		text_center(label, t.position + tp(0.5, 0.5), 62.0 * S, Color.WHITE, 200.0 * S)
	elif phase == "celebrate":
		var msg := "GOAL!" if last_scorer == "player" else "AI SCORES"
		var mc := col("accent") if last_scorer == "player" else col("accent2")
		var scale_p := 1.0 + 0.08 * sin(time * 14.0)
		text_center(msg, t.position + tp(0.5, 0.5), 76.0 * S * scale_p, mc, t.size.x)
		text_center(str(my_goals) + " — " + str(ai_goals), t.position + tp(0.5, 0.5) + Vector2(0, 64.0 * S), 40.0 * S, Color("#123c52"), 240.0 * S)
	text_center("Drag your mallet • first to " + str(WIN_GOALS), Vector2(W * 0.5, bottom_y() - 26.0 * S), 25.0 * S, Color(1, 1, 1, 0.80), W - 60.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0d3560"))
	var table := Rect2(c + Vector2(-0.72, -1.0) * r, Vector2(1.44, 2.0) * r)
	rr(table, Color("#dff2fb"), r * 0.20, col("accent2"), 3)
	draw_line(c + Vector2(-0.72, 0) * r, c + Vector2(0.72, 0) * r, Color("#e63946"), r * 0.045)
	draw_arc(c, r * 0.34, 0, TAU, 36, Color("#1a6fd4"), r * 0.045)
	rr(Rect2(c + Vector2(-0.30, -1.06) * r, Vector2(0.60, 0.13) * r), Color("#123c52"), r * 0.05, Color("#e63946"), 2)
	rr(Rect2(c + Vector2(-0.30, 0.93) * r, Vector2(0.60, 0.13) * r), Color("#123c52"), r * 0.05, Color("#e63946"), 2)
	# puck streaking up with trail
	for i in 4:
		draw_circle(c + Vector2(0.18 - i * 0.07, -0.28 + i * 0.16) * r, r * (0.13 - i * 0.02), Color(0.9, 0.2, 0.3, 0.8 - i * 0.17))
	draw_circle(c + Vector2(0.20, -0.34) * r, r * 0.145, Color("#e63946"))
	draw_arc(c + Vector2(0.20, -0.34) * r, r * 0.145, 0, TAU, 24, Color.WHITE, r * 0.03)
	draw_circle(c + Vector2(0.15, -0.40) * r, r * 0.045, Color.WHITE)
	# mallets
	for spec in [[Vector2(-0.28, -0.68), Color("#1a6fd4")], [Vector2(-0.05, 0.66), col("accent")]]:
		var mc: Vector2 = c + Vector2(spec[0]) * r
		draw_circle(mc, r * 0.27, Color(spec[1]))
		draw_arc(mc, r * 0.27, 0, TAU, 30, Color.WHITE, r * 0.035)
		draw_circle(mc, r * 0.15, Color(spec[1]).darkened(0.15))
		draw_circle(mc + Vector2(-r * 0.05, -r * 0.07), r * 0.06, Color(1, 1, 1, 0.6))
