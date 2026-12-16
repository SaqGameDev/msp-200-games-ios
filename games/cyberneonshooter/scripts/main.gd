extends "res://scripts/framework.gd"
# Cyber Neon Shooter — vertical bullet-hell-lite: drag to weave, auto-fire, boss cores.

var ship := Vector2.ZERO
var dragging: bool = false
var lives: int = 3
var invuln: float = 0.0
var bullets: Array = [] # player {p, v}
var ebullets: Array = [] # enemy {p, v, grazed}
var enemies: Array = [] # {p, hp, maxhp, kind, t, shoot_t, phase}
var powerups: Array = [] # {p, kind}
var fire_timer: float = 0.0
var spawn_timer: float = 0.0
var kills: int = 0
var kills_needed: int = 16
var boss_spawned: bool = false
var spread_timer: float = 0.0
var laser_timer: float = 0.0
var shield: bool = false
var scroll: float = 0.0
var keys_held: Dictionary = {}
var graze_count: int = 0

const MAX_EBULLETS: int = 110

func config() -> Dictionary:
	return {
		"title": "Cyber Neon Shooter",
		"tagline": "Weave through neon bullet patterns and crack the boss core!",
		"howto": "Drag anywhere to fly — your ship follows your finger and fires automatically. Weave between the glowing enemy bullets; near-misses earn GRAZE bonuses!\n\nGrab power-ups: S = spread shot, L = piercing laser, O = shield ring. Clear the drone quota to summon the boss core — it cycles spiral, ring and aimed-spread patterns as it takes damage.\n\nYou have 3 lives. Good luck, pilot!",
		"seed": 16989, "sfx_base": 660.0,
		"music_notes": [220.0, 220.0, 261.6, 220.0, 329.6, 392.0],
		"palette": {"bg_top": Color("#0d0221"), "bg_bottom": Color("#261447"), "accent": Color("#ff2e97"), "accent2": Color("#00f5d4"), "panel": Color("#1b0f38")},
		"over_demo": "Your ship scattered into neon sparks. The grid remembers you!",
	}

func game_start() -> void:
	ship = Vector2(W * 0.5, H - 240.0 * S)
	dragging = false
	lives = 3
	invuln = 1.0
	bullets.clear()
	ebullets.clear()
	enemies.clear()
	powerups.clear()
	fire_timer = 0.0
	spawn_timer = 0.6
	kills = 0
	kills_needed = 14 + level * 3
	boss_spawned = false
	spread_timer = 0.0
	laser_timer = 0.0
	shield = false
	graze_count = 0
	keys_held.clear()
	set_hint("Drag to fly and dodge — cannons fire themselves!")

func setup_demo() -> void:
	kills = kills_needed
	boss_spawned = true
	spread_timer = 6.0
	shield = true
	enemies.append({"p": Vector2(W * 0.5, 250.0 * S), "hp": 60, "maxhp": 90, "kind": "boss", "t": 1.2, "shoot_t": 0.8, "phase": 1})
	enemies.append({"p": Vector2(W * 0.2, 430.0 * S), "hp": 3, "maxhp": 3, "kind": "drone", "t": 0.5, "shoot_t": 1.0, "phase": 0})
	enemies.append({"p": Vector2(W * 0.8, 470.0 * S), "hp": 4, "maxhp": 5, "kind": "weaver", "t": 0.9, "shoot_t": 1.2, "phase": 0})
	# spiral of enemy bullets mid-screen
	for i in 26:
		var a := float(i) * 0.42
		var rad := (40.0 + float(i) * 9.0) * S
		ebullets.append({
			"p": Vector2(W * 0.5, 250.0 * S) + Vector2(cos(a), sin(a)) * rad,
			"v": Vector2(cos(a), sin(a)) * 120.0 * S, "grazed": false,
		})
	for i in 5:
		bullets.append({"p": ship + Vector2((float(i) - 2.0) * 26.0 * S, -120.0 * S - float(i % 2) * 60.0 * S), "v": Vector2((float(i) - 2.0) * 60.0, -760.0) * S})
	powerups.append({"p": Vector2(W * 0.3, H * 0.62), "kind": "laser"})

func game_press(_pos: Vector2) -> void:
	dragging = true

func game_drag(_pos: Vector2, relative: Vector2) -> void:
	dragging = true
	ship += relative * 1.18
	_clamp_ship()

func game_release(_pos: Vector2) -> void:
	dragging = false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed

func _clamp_ship() -> void:
	ship.x = clampf(ship.x, 44.0 * S, W - 44.0 * S)
	ship.y = clampf(ship.y, H * 0.32, H - 110.0 * S)

func _spawn_enemy() -> void:
	var kind := "drone"
	var roll := rng.randf()
	if roll < 0.32:
		kind = "weaver"
	elif roll < 0.48 and level >= 2:
		kind = "tank"
	var hp := 3
	if kind == "weaver":
		hp = 4
	elif kind == "tank":
		hp = 12 + level * 2
	enemies.append({
		"p": Vector2(rng.randf_range(70.0, W / S - 70.0) * S, -50.0 * S),
		"hp": hp, "maxhp": hp, "kind": kind, "t": rng.randf_range(0.0, TAU),
		"shoot_t": rng.randf_range(0.9, 1.8), "phase": 0,
	})

func _spawn_boss() -> void:
	boss_spawned = true
	var hp := 70 + level * 28
	enemies.append({"p": Vector2(W * 0.5, -90.0 * S), "hp": hp, "maxhp": hp, "kind": "boss", "t": 0.0, "shoot_t": 1.6, "phase": 0})
	set_hint("BOSS CORE! Watch its patterns!")
	play_sfx("explode", 0.65)
	add_shake(6.0)

func _e_bullet(p: Vector2, v: Vector2) -> void:
	if ebullets.size() >= MAX_EBULLETS:
		return
	ebullets.append({"p": p, "v": v, "grazed": false})

func _enemy_shoot(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	var kind := str(e["kind"])
	var speed := (215.0 + 12.0 * float(level)) * S
	if kind == "drone":
		var dir := (ship - p).normalized()
		_e_bullet(p + dir * 30.0 * S, dir * speed)
	elif kind == "weaver":
		for k in 3:
			var a := PI / 2.0 + (float(k) - 1.0) * 0.32
			_e_bullet(p + Vector2(0, 28) * S, Vector2(cos(a), sin(a)) * speed * 0.92)
	elif kind == "tank":
		var dir2 := (ship - p).normalized()
		for k in 5:
			var a2 := dir2.angle() + (float(k) - 2.0) * 0.17
			_e_bullet(p + Vector2(0, 36) * S, Vector2(cos(a2), sin(a2)) * speed * 0.85)
	elif kind == "boss":
		var frac := float(e["hp"]) / float(e["maxhp"])
		var phase := 0
		if frac < 0.38:
			phase = 2
		elif frac < 0.72:
			phase = 1
		e["phase"] = phase
		var t := float(e["t"])
		if phase == 0:
			# twin spirals
			for k in 2:
				var a3 := t * 2.6 + float(k) * PI
				_e_bullet(p, Vector2(cos(a3), sin(a3)) * speed * 0.78)
		elif phase == 1:
			# ring bursts with a gap
			var gap := rng.randf_range(0.0, TAU)
			var n := 16 + level
			for k in n:
				var a4 := TAU * float(k) / float(n)
				if absf(wrapf(a4 - gap, -PI, PI)) < 0.42:
					continue
				_e_bullet(p, Vector2(cos(a4), sin(a4)) * speed * 0.72)
		else:
			# aimed spreads + side spirals
			var dir3 := (ship - p).normalized()
			for k in 5:
				var a5 := dir3.angle() + (float(k) - 2.0) * 0.14
				_e_bullet(p, Vector2(cos(a5), sin(a5)) * speed * 1.05)
			var a6 := t * 3.4
			_e_bullet(p + Vector2(-70, 0) * S, Vector2(cos(a6), sin(a6)) * speed * 0.7)
			_e_bullet(p + Vector2(70, 0) * S, Vector2(cos(-a6), sin(-a6)) * speed * 0.7)

func _damage_enemy(idx: int, dmg: int) -> void:
	if idx < 0 or idx >= enemies.size():
		return
	var e: Dictionary = enemies[idx]
	e["hp"] = int(e["hp"]) - dmg
	if int(e["hp"]) > 0:
		return
	var p: Vector2 = e["p"]
	var kind := str(e["kind"])
	enemies.remove_at(idx)
	var pts := 100
	match kind:
		"weaver":
			pts = 150
		"tank":
			pts = 300
		"boss":
			pts = 2000
	add_score(pts)
	floater(p, "+%d" % pts, Color("#00f5d4"))
	burst(p, Color("#ff2e97"), 30 if kind == "boss" else 16, 340.0)
	play_sfx("explode", 1.2 if kind != "boss" else 0.7)
	if kind == "boss":
		add_shake(12.0)
		add_score(lives * 250)
		finish_game(true, "Boss core cracked with %d lives and %d grazes!" % [lives, graze_count], "Grid Cleared!")
		return
	kills += 1
	# power-up drops
	var drop_chance := 0.16 if kind != "tank" else 0.65
	if rng.randf() < drop_chance:
		var kinds := ["spread", "laser", "shield"]
		if lives < 3 and rng.randf() < 0.18:
			kinds = ["life"]
		powerups.append({"p": p, "kind": kinds[rng.randi_range(0, kinds.size() - 1)]})

func _hit_player() -> void:
	if invuln > 0.0:
		return
	if shield:
		shield = false
		invuln = 1.6
		floater(ship + Vector2(0, -70) * S, "SHIELD DOWN!", Color("#00f5d4"))
		burst(ship, Color("#00f5d4"), 22, 320.0)
		play_sfx("bounce", 0.8)
		return
	lives -= 1
	invuln = 2.2
	add_shake(11.0)
	burst(ship, Color("#ff2e97"), 30, 380.0)
	play_sfx("explode", 0.9)
	spread_timer = 0.0
	laser_timer = 0.0
	# clear nearby enemy bullets for a fair respawn
	for i in range(ebullets.size() - 1, -1, -1):
		if Vector2(ebullets[i]["p"]).distance_to(ship) < 190.0 * S:
			ebullets.remove_at(i)
	if lives <= 0:
		finish_game(false, "Shot down after %d kills and %d grazes." % [kills, graze_count])
	else:
		floater(ship + Vector2(0, -70) * S, "%d LIVES LEFT" % lives, Color("#ff6b6b"))

func game_update(delta: float) -> void:
	scroll += delta * 190.0 * S
	invuln = maxf(0.0, invuln - delta)
	spread_timer = maxf(0.0, spread_timer - delta)
	laser_timer = maxf(0.0, laser_timer - delta)
	# keyboard flight
	var kv := Vector2.ZERO
	if bool(keys_held.get(KEY_LEFT, false)) or bool(keys_held.get(KEY_A, false)):
		kv.x -= 1.0
	if bool(keys_held.get(KEY_RIGHT, false)) or bool(keys_held.get(KEY_D, false)):
		kv.x += 1.0
	if bool(keys_held.get(KEY_UP, false)) or bool(keys_held.get(KEY_W, false)):
		kv.y -= 1.0
	if bool(keys_held.get(KEY_DOWN, false)) or bool(keys_held.get(KEY_S, false)):
		kv.y += 1.0
	if kv != Vector2.ZERO:
		ship += kv.normalized() * 460.0 * S * delta
		_clamp_ship()
	# spawning
	if not boss_spawned:
		spawn_timer -= delta
		if spawn_timer <= 0.0 and enemies.size() < 7:
			_spawn_enemy()
			spawn_timer = clampf(1.15 - 0.07 * float(level), 0.55, 1.15)
		if kills >= kills_needed and enemies.is_empty():
			_spawn_boss()
	# auto-fire
	fire_timer -= delta
	if fire_timer <= 0.0:
		fire_timer = 0.16
		play_sfx("shoot", 1.7)
		if spread_timer > 0.0:
			for k in 5:
				var a := -PI / 2.0 + (float(k) - 2.0) * 0.13
				bullets.append({"p": ship + Vector2(0, -34) * S, "v": Vector2(cos(a), sin(a)) * 820.0 * S})
		else:
			bullets.append({"p": ship + Vector2(-13, -30) * S, "v": Vector2(0, -840) * S})
			bullets.append({"p": ship + Vector2(13, -30) * S, "v": Vector2(0, -840) * S})
		if bullets.size() > 70:
			bullets = bullets.slice(bullets.size() - 70)
	# laser damage ticks
	if laser_timer > 0.0:
		for i in range(enemies.size() - 1, -1, -1):
			var ep: Vector2 = enemies[i]["p"]
			if absf(ep.x - ship.x) < 46.0 * S and ep.y < ship.y:
				if rng.randf() < delta * 9.0:
					_damage_enemy(i, 1)
					burst(ep, Color("#00f5d4"), 4, 200.0)
	# enemies move + shoot
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		e["t"] = float(e["t"]) + delta
		var p: Vector2 = e["p"]
		var kind := str(e["kind"])
		if kind == "boss":
			var target_y := 240.0 * S
			p.y = lerpf(p.y, target_y, clampf(delta * 1.4, 0.0, 1.0))
			p.x = W * 0.5 + sin(float(e["t"]) * 0.55) * W * 0.24
		elif kind == "weaver":
			p.y += (105.0 + 8.0 * float(level)) * S * delta
			p.x += sin(float(e["t"]) * 3.1) * 190.0 * S * delta
		elif kind == "tank":
			p.y += 52.0 * S * delta
		else:
			p.y += (128.0 + 9.0 * float(level)) * S * delta
			p.x += sin(float(e["t"]) * 1.8) * 46.0 * S * delta
		p.x = clampf(p.x, 46.0 * S, W - 46.0 * S)
		e["p"] = p
		e["shoot_t"] = float(e["shoot_t"]) - delta
		if float(e["shoot_t"]) <= 0.0 and p.y > 30.0 * S:
			_enemy_shoot(e)
			if kind == "boss":
				var frac := float(e["hp"]) / float(e["maxhp"])
				e["shoot_t"] = 0.16 if frac >= 0.72 else (1.25 if frac >= 0.38 else 0.62)
			elif kind == "tank":
				e["shoot_t"] = clampf(2.3 - 0.1 * float(level), 1.5, 2.3)
			elif kind == "weaver":
				e["shoot_t"] = clampf(2.0 - 0.09 * float(level), 1.3, 2.0)
			else:
				e["shoot_t"] = clampf(1.9 - 0.08 * float(level), 1.25, 1.9) * rng.randf_range(0.85, 1.2)
		if p.y > H + 70.0 * S and kind != "boss":
			enemies.remove_at(i)
			continue
		# ram
		var rad := 88.0 * S if kind == "boss" else 40.0 * S
		if p.distance_to(ship) < rad * 0.72 + 20.0 * S:
			_hit_player()
			if kind != "boss":
				_damage_enemy(i, 99)
	# player bullets
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		var p: Vector2 = b["p"]
		p += Vector2(b["v"]) * delta
		b["p"] = p
		var dead := p.y < -40.0 or p.x < -40.0 or p.x > W + 40.0
		if not dead:
			for j in range(enemies.size() - 1, -1, -1):
				var ep: Vector2 = enemies[j]["p"]
				var rad := 92.0 * S if str(enemies[j]["kind"]) == "boss" else 42.0 * S
				if p.distance_to(ep) < rad * 0.8:
					_damage_enemy(j, 1)
					dead = true
					break
		if dead:
			bullets.remove_at(i)
	# enemy bullets + graze
	for i in range(ebullets.size() - 1, -1, -1):
		var b: Dictionary = ebullets[i]
		var p: Vector2 = b["p"]
		p += Vector2(b["v"]) * delta
		b["p"] = p
		if p.y > H + 40.0 or p.y < -60.0 or p.x < -60.0 or p.x > W + 60.0:
			ebullets.remove_at(i)
			continue
		var d := p.distance_to(ship)
		if d < 21.0 * S:
			ebullets.remove_at(i)
			_hit_player()
		elif d < 58.0 * S and not bool(b["grazed"]) and invuln <= 0.0:
			b["grazed"] = true
			graze_count += 1
			add_score(15)
			if graze_count % 5 == 0:
				floater(ship + Vector2(0, -64) * S, "GRAZE x%d +15" % graze_count, Color("#00f5d4"))
	# power-ups
	for i in range(powerups.size() - 1, -1, -1):
		var pu: Dictionary = powerups[i]
		var p: Vector2 = pu["p"]
		p.y += 165.0 * S * delta
		p.x += sin(time * 3.0 + float(i)) * 30.0 * S * delta
		pu["p"] = p
		if p.distance_to(ship) < 56.0 * S:
			var kind := str(pu["kind"])
			powerups.remove_at(i)
			play_sfx("coin", 1.25)
			match kind:
				"spread":
					spread_timer = 12.0
					floater(ship + Vector2(0, -70) * S, "SPREAD SHOT!", Color("#ffd60a"))
				"laser":
					laser_timer = 9.0
					floater(ship + Vector2(0, -70) * S, "LASER!", Color("#00f5d4"))
				"shield":
					shield = true
					floater(ship + Vector2(0, -70) * S, "SHIELD UP!", Color("#4cc9f0"))
				"life":
					lives = mini(5, lives + 1)
					floater(ship + Vector2(0, -70) * S, "+1 LIFE!", Color("#ff8fab"))
			add_score(50)
		elif p.y > H + 50.0 * S:
			powerups.remove_at(i)

# ---------- drawing ----------
func _draw_ship(c: Vector2, r: float) -> void:
	if invuln > 0.0 and int(time * 14.0) % 2 == 0 and state == State.PLAY:
		return # blink
	# engine glow
	var fl := r * (0.5 + 0.16 * sin(time * 26.0))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.22, r * 0.72), c + Vector2(r * 0.22, r * 0.72), c + Vector2(0, r * 0.72 + fl)]), Color(0, 0.96, 0.83, 0.85))
	# wings
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, r * 0.1), c + Vector2(-r * 1.15, r * 0.85), c + Vector2(-r * 0.32, r * 0.78)]), Color("#ff2e97"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, r * 0.1), c + Vector2(r * 1.15, r * 0.85), c + Vector2(r * 0.32, r * 0.78)]), Color("#ff2e97"))
	# hull
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r * 1.25), c + Vector2(r * 0.44, r * 0.3),
		c + Vector2(r * 0.3, r * 0.85), c + Vector2(-r * 0.3, r * 0.85), c + Vector2(-r * 0.44, r * 0.3),
	]), Color("#e8f4ff"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.25), c + Vector2(r * 0.2, r * 0.15), c + Vector2(-r * 0.2, r * 0.15)]), Color("#00b4d8"))
	draw_circle(c + Vector2(0, -r * 0.22), r * 0.24, Color("#00f5d4"))
	draw_circle(c + Vector2(-r * 0.08, -r * 0.3), r * 0.09, Color.WHITE)
	# hitbox core dot (bullet-hell fairness)
	draw_circle(c, r * 0.13, Color.WHITE)
	draw_arc(c, r * 0.2, 0, TAU, 18, Color("#ff2e97"), r * 0.06)
	if shield:
		draw_arc(c, r * 1.45, 0, TAU, 36, Color(0.3, 0.79, 0.94, 0.75 + 0.2 * sin(time * 5.0)), r * 0.09)

func _draw_enemy(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	var kind := str(e["kind"])
	var t := float(e["t"])
	if kind == "boss":
		var r := 92.0 * S
		# rotating outer ring segments
		for k in 8:
			var a := t * 0.9 + float(k) * TAU / 8.0
			var seg_c := p + Vector2(cos(a), sin(a)) * r * 1.08
			draw_circle(seg_c, r * 0.2, Color("#ff2e97"))
			draw_circle(seg_c, r * 0.11, Color("#ffd60a"))
		draw_circle(p, r, Color("#3a0ca3"))
		draw_arc(p, r, 0, TAU, 44, Color("#ff2e97"), 6.0 * S)
		draw_arc(p, r * 0.72, -t * 1.4, -t * 1.4 + PI * 1.5, 32, Color("#00f5d4"), 7.0 * S)
		var pulse := 1.0 + 0.1 * sin(time * 6.0)
		draw_circle(p, r * 0.44 * pulse, Color("#ff2e97"))
		draw_circle(p, r * 0.3 * pulse, Color("#ff8fab"))
		draw_circle(p + Vector2(-r * 0.1, -r * 0.1), r * 0.12, Color.WHITE)
		# hp bar
		var bw := 300.0 * S
		rr(Rect2(p.x - bw / 2.0, p.y - r - 44.0 * S, bw, 18.0 * S), Color(0, 0, 0, 0.55), 9.0 * S, Color("#ff2e97"), 2)
		rr(Rect2(p.x - bw / 2.0 + 3.0 * S, p.y - r - 41.0 * S, (bw - 6.0 * S) * clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0), 12.0 * S), Color("#ff2e97"), 6.0 * S)
		text_center("BOSS CORE", Vector2(p.x, p.y - r - 58.0 * S), 24.0 * S, Color("#ff8fab"), bw)
		return
	var r := 40.0 * S
	if kind == "tank":
		r = 54.0 * S
	var body := Color("#7209b7")
	if kind == "weaver":
		body = Color("#f72585")
	elif kind == "tank":
		body = Color("#4361ee")
	# fins
	for sgn_i in [-1.0, 1.0]:
		var sgn: float = sgn_i
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(sgn * r * 0.3, -r * 0.2),
			p + Vector2(sgn * r * 1.15, -r * 0.85),
			p + Vector2(sgn * r * 0.55, r * 0.25),
		]), body.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, r * 1.15), p + Vector2(r * 0.62, -r * 0.3),
		p + Vector2(r * 0.4, -r * 0.85), p + Vector2(-r * 0.4, -r * 0.85), p + Vector2(-r * 0.62, -r * 0.3),
	]), body)
	draw_arc(p, r * 0.62, 0, TAU, 28, Color("#00f5d4", 0.8), 4.0 * S)
	draw_circle(p + Vector2(0, r * 0.12), r * 0.3, Color("#ffd60a"))
	draw_circle(p + Vector2(0, r * 0.12), r * 0.17, Color("#ff2e97"))
	draw_circle(p + Vector2(-r * 0.06, r * 0.05), r * 0.06, Color.WHITE)
	if kind == "tank" and int(e["hp"]) < int(e["maxhp"]):
		var bw2 := r * 1.7
		rr(Rect2(p.x - bw2 / 2.0, p.y - r * 1.25, bw2, 9.0 * S), Color(0, 0, 0, 0.5), 4.0 * S)
		rr(Rect2(p.x - bw2 / 2.0, p.y - r * 1.25, bw2 * clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0), 9.0 * S), Color("#4cc9f0"), 4.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_ship(c + Vector2(0, r * 0.42), r * 0.58)
	# boss core + bullet ring
	var bc := c + Vector2(0, -r * 0.72)
	draw_circle(bc, r * 0.34, Color("#3a0ca3"))
	draw_arc(bc, r * 0.34, 0, TAU, 28, Color("#ff2e97"), r * 0.06)
	draw_circle(bc, r * 0.17, Color("#ff2e97"))
	for k in 10:
		var a := float(k) * TAU / 10.0 + 0.4
		draw_circle(bc + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.07, Color("#ffd60a"))

func game_draw() -> void:
	# neon grid floor scrolling
	var grid_col := Color(0.45, 0.2, 0.9, 0.28)
	for i in 9:
		var x := W * float(i) / 8.0
		draw_line(Vector2(x, 0), Vector2(x, H), grid_col, 2.0 * S)
	var spacing := 92.0 * S
	var off := fmod(scroll, spacing)
	for i in int(H / spacing) + 2:
		var y := float(i) * spacing + off - spacing
		draw_line(Vector2(0, y), Vector2(W, y), grid_col, 2.0 * S)
	# laser beam under ship
	if laser_timer > 0.0:
		var wob := sin(time * 40.0) * 3.0 * S
		draw_rect(Rect2(ship.x - 20.0 * S + wob, 0, 40.0 * S, ship.y - 30.0 * S), Color(0, 0.96, 0.83, 0.28))
		draw_rect(Rect2(ship.x - 8.0 * S + wob, 0, 16.0 * S, ship.y - 30.0 * S), Color(0.75, 1, 0.97, 0.9))
	# power-ups
	for pu in powerups:
		var p: Vector2 = pu["p"]
		var kind := str(pu["kind"])
		var c := Color("#ffd60a")
		var label := "S"
		match kind:
			"laser":
				c = Color("#00f5d4")
				label = "L"
			"shield":
				c = Color("#4cc9f0")
				label = "O"
			"life":
				c = Color("#ff8fab")
				label = "♥"
		draw_circle(p, 34.0 * S, Color(c, 0.3))
		draw_circle(p, 26.0 * S, Color("#1b0f38"))
		draw_arc(p, 26.0 * S, 0, TAU, 28, c, 5.0 * S)
		text_center(label, p, 32.0 * S, c, 60.0 * S)
	# enemies
	for e in enemies:
		_draw_enemy(e)
	# player bullets
	for b in bullets:
		var p: Vector2 = b["p"]
		draw_circle(p, 11.0 * S, Color(0, 0.96, 0.83, 0.35))
		rr(Rect2(p + Vector2(-5, -16) * S, Vector2(10, 30) * S), Color("#a7fff3"), 5.0 * S)
	# enemy bullets (bright core, magenta shell)
	for b in ebullets:
		var p: Vector2 = b["p"]
		draw_circle(p, 15.0 * S, Color(1, 0.18, 0.59, 0.32))
		draw_circle(p, 10.5 * S, Color("#ff2e97"))
		draw_circle(p, 5.0 * S, Color.WHITE)
	# ship
	_draw_ship(ship, 46.0 * S)
	# HUD
	hud("SCORE %d" % score, "LEVEL %d" % level)
	var hearts_txt := ""
	for i in 5:
		if i < maxi(lives, 3):
			hearts_txt += "♥" if i < lives else "♡"
	text_left(hearts_txt, Vector2(margin(), top_y() + 92.0 * S), 34.0 * S, Color("#ff8fab"))
	var prog := "BOSS!" if boss_spawned else "DRONES %d/%d" % [kills, kills_needed]
	text_right(prog, Vector2(W - margin() - 70.0 * S, top_y() + 92.0 * S), 26.0 * S, Color("#00f5d4"))
	# active power-up timers
	var ty := top_y() + 132.0 * S
	if spread_timer > 0.0:
		chip(Rect2(margin(), ty, 190.0 * S, 42.0 * S), "SPREAD %ds" % int(ceil(spread_timer)), 22.0)
		ty += 50.0 * S
	if laser_timer > 0.0:
		chip(Rect2(margin(), ty, 170.0 * S, 42.0 * S), "LASER %ds" % int(ceil(laser_timer)), 22.0)
		ty += 50.0 * S
	if shield:
		chip(Rect2(margin(), ty, 170.0 * S, 42.0 * S), "SHIELD ON", 22.0)
	if graze_count > 0:
		text_right("GRAZE x%d" % graze_count, Vector2(W - margin(), bottom_y() - 20.0 * S), 24.0 * S, Color(1, 1, 1, 0.75))
