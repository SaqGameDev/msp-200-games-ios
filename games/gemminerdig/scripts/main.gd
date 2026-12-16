extends "res://scripts/framework.gd"
# Gem Miner Dig — swinging claw, weight-based reeling, dynamite for heavy rocks.

var items: Array = [] # {p:Vector2, r:float, kind:String, value:int, weight:float, seed:float}
var claw_state: String = "swing" # swing, extend, retract
var claw_len: float = 90.0
var claw_angle: float = 0.0
var swing_t: float = 0.0
var grabbed: Dictionary = {}
var earnings: int = 0
var target: int = 700
var time_left: float = 75.0
var dynamite: int = 3
var hauled: int = 0
var rocks_blasted: int = 0
var warn_tick: float = 0.0

const KIND_COLS := {
	"ruby": Color("#ff3355"), "emerald": Color("#12d67a"), "sapphire": Color("#3399ff"),
	"amethyst": Color("#b388ff"), "diamond": Color("#b3f2ff"), "gold": Color("#ffd60a"),
	"rock": Color("#8d8d99"), "tnt": Color("#ff7043"),
}

func config() -> Dictionary:
	return {
		"title": "Gem Miner Dig",
		"tagline": "Time the claw, haul the gems, dodge the heavy rocks!",
		"howto": "Your claw swings from the mine cart. Tap anywhere (or LAUNCH) to fire it down the shaft. It grabs the first treasure it touches and reels it back — big gems and boulders are heavy, so they reel in slowly and eat your clock.\n\nGems, gold and diamonds pay by size and type; plain rocks pay almost nothing. You carry 3 sticks of dynamite: tap BOOM while reeling to blast a grabbed rock away and snap the claw back fast. Grabbing a dynamite crate restocks one.\n\nHit the earnings target before time runs out. Deeper levels hide richer treasure — and heavier rocks.",
		"seed": 18282, "sfx_base": 392.0,
		"music_notes": [392.0, 466.2, 587.3, 466.2, 523.3, 392.0, 349.2, 392.0],
		"palette": {"bg_top": Color("#1a1033"), "bg_bottom": Color("#3b2154"), "accent": Color("#ffb703"), "accent2": Color("#4cc9f0"), "panel": Color("#170b2e")},
		"over_demo": "Time ran out down the shaft. Skip the boulders and aim for the sparkling deep gems!",
	}

func _pivot() -> Vector2:
	return Vector2(W / 2.0, top_y() + 196.0 * S)

func _field_rect() -> Rect2:
	return Rect2(margin(), top_y() + 300.0 * S, W - 2.0 * margin(), bottom_y() - top_y() - 470.0 * S)

func _make_item(pos: Vector2, kind: String, radius: float) -> Dictionary:
	var depth := clampf((pos.y - _field_rect().position.y) / maxf(1.0, _field_rect().size.y), 0.0, 1.0)
	var value := 0
	var weight := 1.0
	match kind:
		"rock":
			value = 5
			weight = 2.6 + radius / (26.0 * S) + float(level) * 0.15
		"gold":
			value = int((40.0 + depth * 70.0) * radius / (30.0 * S))
			weight = 1.5 + radius / (30.0 * S)
		"diamond":
			value = int((130.0 + depth * 90.0) * radius / (26.0 * S))
			weight = 0.8 + radius / (34.0 * S)
		"tnt":
			value = 0
			weight = 0.6
		_:
			var base: float = float({"ruby": 85.0, "emerald": 70.0, "sapphire": 65.0, "amethyst": 55.0}.get(kind, 60.0))
			value = int((float(base) + depth * 60.0) * radius / (28.0 * S))
			weight = 0.9 + radius / (32.0 * S)
	return {"p": pos, "r": radius, "kind": kind, "value": value, "weight": weight,
		"seed": rng.randf_range(0.0, TAU)}

func _scatter_field() -> void:
	items.clear()
	var f := _field_rect()
	var gem_kinds := ["ruby", "emerald", "sapphire", "amethyst"]
	var placed: Array = []
	var total := 17 + mini(5, level)
	for i in total:
		var kind := "rock"
		var roll := rng.randf()
		var rock_chance := clampf(0.30 + float(level - 1) * 0.035, 0.30, 0.52)
		if i == 0:
			kind = "diamond"
		elif i == 1:
			kind = "tnt"
		elif roll < rock_chance:
			kind = "rock"
		elif roll < rock_chance + 0.24:
			kind = "gold"
		elif roll < rock_chance + 0.30:
			kind = "diamond"
		else:
			kind = gem_kinds[rng.randi_range(0, gem_kinds.size() - 1)]
		var radius := rng.randf_range(24.0, 40.0) * S
		if kind == "rock":
			radius = rng.randf_range(30.0, 52.0) * S
		elif kind == "diamond":
			radius = rng.randf_range(22.0, 30.0) * S
		var pos := Vector2.ZERO
		for attempt in 40:
			pos = Vector2(rng.randf_range(f.position.x + radius + 8.0 * S, f.position.x + f.size.x - radius - 8.0 * S),
				rng.randf_range(f.position.y + radius + 10.0 * S, f.position.y + f.size.y - radius - 6.0 * S))
			# richer treasure sits deeper: bias gems down, rocks anywhere
			if kind != "rock" and kind != "tnt" and attempt < 24 and rng.randf() < 0.55:
				pos.y = lerpf(pos.y, f.position.y + f.size.y - radius - 10.0 * S, 0.55)
			var ok := true
			for q in placed:
				if pos.distance_to(Vector2(q)) < radius + 52.0 * S:
					ok = false
					break
			if ok:
				break
		placed.append(pos)
		items.append(_make_item(pos, kind, radius))

func game_start() -> void:
	target = 700 + (level - 1) * 350
	time_left = 75.0
	earnings = 0
	dynamite = 3
	hauled = 0
	rocks_blasted = 0
	claw_state = "swing"
	claw_len = 90.0 * S
	swing_t = rng.randf_range(0.0, TAU)
	grabbed = {}
	_scatter_field()
	set_hint("Tap to launch the claw at treasure!")

func _claw_tip() -> Vector2:
	var dir := Vector2(sin(claw_angle), cos(claw_angle))
	return _pivot() + dir * claw_len

func _launch() -> void:
	if claw_state != "swing":
		return
	claw_state = "extend"
	play_sfx("shoot", 0.75)

func _blast() -> void:
	if claw_state != "retract" or grabbed.is_empty() or dynamite <= 0:
		return
	dynamite -= 1
	rocks_blasted += 1
	var p: Vector2 = grabbed["p"]
	burst(p, Color("#ffb703"), 26, 380.0)
	burst(p, Color("#ff7043"), 16, 300.0)
	floater(p, "BOOM!", Color("#ffd60a"))
	play_sfx("explode")
	add_shake(9.0)
	items.erase(grabbed)
	grabbed = {}
	claw_len = maxf(claw_len, 90.0 * S)

func game_update(delta: float) -> void:
	time_left -= delta
	if time_left <= 10.0 and time_left > 0.0:
		warn_tick -= delta
		if warn_tick <= 0.0:
			warn_tick = 1.0
			play_sfx("hit", 1.6)
	if time_left <= 0.0:
		time_left = 0.0
		if earnings >= target:
			_win_level()
		else:
			finish_game(false, "The shift ended with $" + str(earnings) + " of $" + str(target) + ". Blast heavy rocks and chase the deep diamonds!")
		return
	match claw_state:
		"swing":
			swing_t += delta * (1.25 + float(level) * 0.05)
			claw_angle = sin(swing_t) * 1.08
			claw_len = lerpf(claw_len, 90.0 * S, 1.0 - exp(-8.0 * delta))
		"extend":
			claw_len += 780.0 * S * delta
			var tip := _claw_tip()
			var hit_item: Dictionary = {}
			for it in items:
				if tip.distance_to(Vector2(it["p"])) < float(it["r"]) + 14.0 * S:
					hit_item = it
					break
			if not hit_item.is_empty():
				grabbed = hit_item
				claw_state = "retract"
				play_sfx("hit", 0.9)
				burst(tip, Color.WHITE, 8, 160.0)
				if str(grabbed["kind"]) == "rock":
					set_hint("Heavy rock! Tap BOOM to blast it free")
			elif tip.x < margin() * 0.5 or tip.x > W - margin() * 0.5 or tip.y > _field_rect().position.y + _field_rect().size.y + 26.0 * S:
				claw_state = "retract"
				grabbed = {}
				play_sfx("bounce", 0.7)
		"retract":
			var speed := 640.0 * S
			if not grabbed.is_empty():
				speed = clampf(620.0 * S / float(grabbed["weight"]), 105.0 * S, 560.0 * S)
			claw_len -= speed * delta
			if not grabbed.is_empty():
				grabbed["p"] = _claw_tip() + Vector2(sin(claw_angle), cos(claw_angle)) * float(grabbed["r"]) * 0.55
			if claw_len <= 92.0 * S:
				claw_len = 90.0 * S
				claw_state = "swing"
				swing_t = asin(clampf(claw_angle / 1.08, -1.0, 1.0))
				if not grabbed.is_empty():
					_collect(grabbed)
					grabbed = {}

func _collect(it: Dictionary) -> void:
	items.erase(it)
	hauled += 1
	var kind := str(it["kind"])
	var p := _pivot() + Vector2(0, 30.0 * S)
	if kind == "tnt":
		dynamite = mini(5, dynamite + 1)
		floater(p, "+1 DYNAMITE", Color("#ffab91"))
		play_sfx("pop", 1.2)
	else:
		var v := int(it["value"])
		earnings += v
		add_score(v)
		floater(p, "+$" + str(v), col("accent2") if kind != "rock" else Color("#cfd8dc"))
		play_sfx("coin" if kind != "rock" else "hit", 1.0 if kind != "rock" else 0.8)
		burst(p, KIND_COLS.get(kind, Color.WHITE), 14, 240.0)
	if earnings >= target:
		_win_level()
		return
	# keep the shaft stocked
	if items.size() < 9:
		var f := _field_rect()
		var kinds := ["ruby", "emerald", "sapphire", "gold", "rock"]
		for i in 5:
			var kind2: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var pos := Vector2(rng.randf_range(f.position.x + 60.0 * S, f.position.x + f.size.x - 60.0 * S),
				rng.randf_range(f.position.y + f.size.y * 0.45, f.position.y + f.size.y - 50.0 * S))
			items.append(_make_item(pos, kind2, rng.randf_range(24.0, 38.0) * S))
		floater(Vector2(W / 2.0, f.position.y + 40.0 * S), "FRESH VEIN UNCOVERED!", col("accent"))

func _win_level() -> void:
	var bonus := int(time_left) * 5
	add_score(bonus)
	finish_game(true, "Target beaten with $" + str(earnings) + " hauled in " + str(hauled) + " grabs, plus a $" + str(bonus) + " time bonus. Deeper shafts pay more!", "Rich Vein!")

func game_press(_pos: Vector2) -> void:
	_launch()

func game_button(id: String) -> bool:
	match id:
		"launch":
			_launch()
			return true
		"boom":
			_blast()
			return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_SPACE or keycode == KEY_DOWN:
		_launch()
	elif keycode == KEY_B or keycode == KEY_X:
		_blast()

func _draw_item(it: Dictionary, alpha: float = 1.0) -> void:
	var p: Vector2 = it["p"]
	var r: float = float(it["r"])
	var kind := str(it["kind"])
	var base: Color = KIND_COLS.get(kind, Color.WHITE)
	var sd := float(it["seed"])
	draw_circle(p + Vector2(0, r * 0.55), r * 0.85, Color(0, 0, 0, 0.25 * alpha))
	if kind == "rock":
		var pts := PackedVector2Array()
		for i in 9:
			var a := float(i) / 9.0 * TAU + sd
			var rad := r * (0.95 if i % 2 == 0 else 0.76)
			pts.append(p + Vector2(cos(a), sin(a) * 0.88) * rad)
		draw_colored_polygon(pts, Color(base, alpha))
		draw_circle(p + Vector2(-r * 0.3, -r * 0.35), r * 0.2, Color(1, 1, 1, 0.3 * alpha))
		draw_line(p + Vector2(-r * 0.4, r * 0.2), p + Vector2(r * 0.1, -r * 0.1), Color(0, 0, 0, 0.3 * alpha), r * 0.09)
		draw_line(p + Vector2(r * 0.1, -r * 0.1), p + Vector2(r * 0.45, r * 0.3), Color(0, 0, 0, 0.3 * alpha), r * 0.09)
	elif kind == "gold":
		for off in [Vector2(-0.42, 0.22), Vector2(0.05, -0.28), Vector2(0.45, 0.25), Vector2(0.0, 0.3)]:
			draw_circle(p + off * r, r * 0.52, Color(base.darkened(0.12), alpha))
			draw_circle(p + off * r + Vector2(-r * 0.14, -r * 0.16), r * 0.18, Color(1, 1, 1, 0.65 * alpha))
	elif kind == "tnt":
		rr(Rect2(p + Vector2(-r * 0.75, -r * 0.55), Vector2(r * 1.5, r * 1.1)), Color("#c62828", alpha), r * 0.18)
		rr(Rect2(p + Vector2(-r * 0.75, -r * 0.16), Vector2(r * 1.5, r * 0.34)), Color("#f5f0e1", alpha), r * 0.08)
		text_center("TNT", p, r * 0.52, Color("#c62828", alpha), r * 1.5)
		draw_line(p + Vector2(0, -r * 0.55), p + Vector2(r * 0.3, -r * 0.95), Color("#8d6e63", alpha), r * 0.1)
		draw_circle(p + Vector2(r * 0.34, -r * 1.0), r * 0.14, Color(1, 0.8, 0.2, alpha))
	else:
		# faceted gem: crown + pavilion
		var top := PackedVector2Array([
			p + Vector2(-r * 0.85, -r * 0.25), p + Vector2(-r * 0.45, -r * 0.8),
			p + Vector2(r * 0.45, -r * 0.8), p + Vector2(r * 0.85, -r * 0.25)])
		var bot := PackedVector2Array([
			p + Vector2(-r * 0.85, -r * 0.25), p + Vector2(r * 0.85, -r * 0.25), p + Vector2(0, r * 0.95)])
		draw_colored_polygon(bot, Color(base.darkened(0.18), alpha))
		draw_colored_polygon(top, Color(base.lightened(0.22), alpha))
		draw_line(p + Vector2(-r * 0.45, -r * 0.8), p + Vector2(0, r * 0.95), Color(1, 1, 1, 0.4 * alpha), r * 0.07)
		draw_line(p + Vector2(r * 0.45, -r * 0.8), p + Vector2(0, r * 0.95), Color(0, 0, 0, 0.18 * alpha), r * 0.07)
		draw_line(p + Vector2(-r * 0.85, -r * 0.25), p + Vector2(r * 0.85, -r * 0.25), Color(1, 1, 1, 0.55 * alpha), r * 0.08)
		var tw := 0.5 + 0.5 * sin(time * 3.4 + sd * 3.0)
		if tw > 0.72:
			var sp := p + Vector2(r * 0.5, -r * 0.62)
			var sr := r * 0.34 * tw
			draw_line(sp + Vector2(-sr, 0), sp + Vector2(sr, 0), Color(1, 1, 1, 0.9 * alpha), 3.0 * S)
			draw_line(sp + Vector2(0, -sr), sp + Vector2(0, sr), Color(1, 1, 1, 0.9 * alpha), 3.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	var pivot := c + Vector2(0, -r * 0.95)
	var tip := c + Vector2(r * 0.34, r * 0.28)
	draw_line(pivot, tip, Color("#cfd8dc"), r * 0.06)
	draw_circle(pivot, r * 0.14, col("accent"))
	for sgn in [-1.0, 1.0]:
		draw_arc(tip + Vector2(sgn * r * 0.2, r * 0.1), r * 0.24, -0.4 if sgn > 0 else PI - 2.2,
			2.2 if sgn > 0 else PI + 0.4, 16, Color("#eceff1"), r * 0.09)
	_draw_item({"p": c + Vector2(r * 0.34, r * 0.62), "r": r * 0.42, "kind": "diamond", "seed": 1.0})
	_draw_item({"p": c + Vector2(-r * 0.62, r * 0.66), "r": r * 0.4, "kind": "ruby", "seed": 2.0})
	_draw_item({"p": c + Vector2(-r * 0.15, r * 0.82), "r": r * 0.34, "kind": "gold", "seed": 3.0})
	_draw_item({"p": c + Vector2(r * 0.86, r * 0.84), "r": r * 0.3, "kind": "rock", "seed": 4.0})

func setup_demo() -> void:
	score = 460
	earnings = 430
	target = 1050
	time_left = 52.0
	hauled = 6
	dynamite = 2
	# put a big ruby in the claw, mid-reel
	var ruby := _make_item(_pivot() + Vector2(220.0 * S, 490.0 * S), "ruby", 34.0 * S)
	items.append(ruby)
	grabbed = ruby
	claw_state = "retract"
	claw_angle = 0.42
	claw_len = 540.0 * S
	grabbed["p"] = _claw_tip() + Vector2(sin(claw_angle), cos(claw_angle)) * 20.0 * S

func game_draw() -> void:
	var f := _field_rect()
	var pivot := _pivot()
	# shaft walls + strata
	rr(Rect2(margin() * 0.4, top_y() + 250.0 * S, W - margin() * 0.8, f.size.y + 120.0 * S),
		Color("#2c1a3e"), 24.0 * S, Color("#5e35b1"), 3)
	var strata := [Color("#3a2450"), Color("#452a54"), Color("#51304f"), Color("#5d3648"), Color("#6b3d40")]
	for i in strata.size():
		var y := f.position.y + f.size.y * float(i) / float(strata.size())
		draw_rect(Rect2(margin() * 0.4 + 6.0 * S, y, W - margin() * 0.8 - 12.0 * S, f.size.y / float(strata.size()) + 2.0 * S), strata[i])
	# pebble speckle (stable)
	var sr := RandomNumberGenerator.new()
	sr.seed = 18282
	for i in 90:
		var p := Vector2(sr.randf_range(f.position.x, f.position.x + f.size.x),
			sr.randf_range(f.position.y, f.position.y + f.size.y))
		draw_circle(p, sr.randf_range(2.0, 5.0) * S, Color(1, 1, 1, 0.08))
	# timber supports
	for sx in [margin() * 0.4 + 16.0 * S, W - margin() * 0.4 - 16.0 * S]:
		draw_line(Vector2(sx, top_y() + 258.0 * S), Vector2(sx, f.position.y + f.size.y + 40.0 * S), Color("#6d4c41"), 16.0 * S)
	draw_line(Vector2(margin() * 0.4 + 10.0 * S, top_y() + 262.0 * S), Vector2(W - margin() * 0.4 - 10.0 * S, top_y() + 262.0 * S), Color("#795548"), 18.0 * S)
	# items (grabbed drawn with claw)
	for it in items:
		if it != grabbed:
			_draw_item(it)
	# mine cart + winch at top
	var cart_y := pivot.y - 58.0 * S
	rr(Rect2(pivot.x - 120.0 * S, cart_y, 240.0 * S, 74.0 * S), Color("#8d6e63"), 14.0 * S, Color("#5d4037"), 3)
	for i in 4:
		var x := pivot.x - 90.0 * S + float(i) * 60.0 * S
		draw_line(Vector2(x, cart_y + 6.0 * S), Vector2(x, cart_y + 68.0 * S), Color("#6d4c41"), 6.0 * S)
	_draw_item({"p": pivot + Vector2(-62.0 * S, -66.0 * S), "r": 24.0 * S, "kind": "gold", "seed": 1.0})
	_draw_item({"p": pivot + Vector2(58.0 * S, -68.0 * S), "r": 22.0 * S, "kind": "emerald", "seed": 2.0})
	for wx in [pivot.x - 78.0 * S, pivot.x + 78.0 * S]:
		draw_circle(Vector2(wx, cart_y + 86.0 * S), 24.0 * S, Color("#37474f"))
		draw_circle(Vector2(wx, cart_y + 86.0 * S), 10.0 * S, Color("#90a4ae"))
	# miner helmet peeking over cart
	var head := pivot + Vector2(0, -86.0 * S)
	draw_circle(head, 30.0 * S, Color("#ffcc99"))
	draw_arc(head + Vector2(0, -4.0 * S), 34.0 * S, PI, TAU, 24, col("accent"), 20.0 * S)
	draw_circle(head + Vector2(0, -34.0 * S), 11.0 * S, Color("#fff9c4"))
	draw_circle(head + Vector2(-11.0 * S, 2.0 * S), 4.0 * S, Color("#263238"))
	draw_circle(head + Vector2(11.0 * S, 2.0 * S), 4.0 * S, Color("#263238"))
	draw_arc(head + Vector2(0, 8.0 * S), 13.0 * S, 0.3, PI - 0.3, 16, Color("#263238"), 4.0 * S)
	# rope + claw
	var tip := _claw_tip()
	var dir := Vector2(sin(claw_angle), cos(claw_angle))
	var side := Vector2(dir.y, -dir.x)
	var steps := int(claw_len / (26.0 * S))
	for i in maxi(1, steps):
		var a := pivot + dir * (float(i) * 26.0 * S)
		var b := pivot + dir * minf(claw_len, float(i + 1) * 26.0 * S - 8.0 * S)
		draw_line(a, b, Color("#d7ccc8"), 5.0 * S)
	draw_circle(pivot, 17.0 * S, Color("#546e7a"))
	draw_circle(pivot, 8.0 * S, col("accent"))
	if not grabbed.is_empty():
		_draw_item(grabbed)
	var open_amt := 0.55 if claw_state == "extend" else (0.18 if not grabbed.is_empty() else 0.4)
	for sgn in [-1.0, 1.0]:
		var base: Vector2 = tip + side * sgn * 10.0 * S
		var mid: Vector2 = tip + side * sgn * (16.0 + open_amt * 34.0) * S + dir * 30.0 * S
		var end: Vector2 = tip + side * sgn * (4.0 + open_amt * 12.0) * S + dir * 62.0 * S
		draw_line(base, mid, Color("#eceff1"), 10.0 * S)
		draw_line(mid, end, Color("#b0bec5"), 8.0 * S)
	draw_circle(tip, 15.0 * S, Color("#78909c"))
	draw_circle(tip, 7.0 * S, col("accent"))
	# aim guide while swinging
	if claw_state == "swing":
		for i in range(3, 12):
			var p := pivot + dir * float(i) * 62.0 * S
			if p.y > f.position.y + f.size.y:
				break
			draw_circle(p, 5.0 * S, Color(1, 1, 1, 0.28))
	# buttons
	var by := bottom_y() - 118.0 * S
	var boom_col: Color = Color("#e64a19") if (claw_state == "retract" and not grabbed.is_empty() and dynamite > 0) else Color(1, 1, 1, 0.16)
	add_button("boom", Rect2(margin(), by, 250.0 * S, 104.0 * S), "BOOM x" + str(dynamite), boom_col, Color.WHITE, 34.0)
	add_button("launch", Rect2(margin() + 270.0 * S, by, W - 2.0 * margin() - 270.0 * S, 104.0 * S),
		"▼ LAUNCH", col("accent"), Color("#263238"), 40.0)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var tcol := Color("#ff8a80") if time_left <= 10.0 else Color.WHITE
	chip(Rect2(margin(), top_y() + 66.0 * S, 262.0 * S, 52.0 * S),
		"$" + str(earnings) + " / $" + str(target), 27.0)
	chip(Rect2(W - margin() - 190.0 * S, top_y() + 66.0 * S, 190.0 * S, 52.0 * S),
		"TIME " + str(int(ceil(time_left))), 27.0)
	var frac := clampf(float(earnings) / float(maxi(1, target)), 0.0, 1.0)
	rr(Rect2(margin(), top_y() + 128.0 * S, 262.0 * S, 16.0 * S), Color(0, 0, 0, 0.5), 8.0 * S)
	rr(Rect2(margin(), top_y() + 128.0 * S, 262.0 * S * frac, 16.0 * S), col("accent2"), 8.0 * S)
	if time_left <= 10.0:
		text_center("HURRY!", Vector2(W / 2.0, top_y() + 92.0 * S), 30.0 * S, tcol, 300.0 * S)
