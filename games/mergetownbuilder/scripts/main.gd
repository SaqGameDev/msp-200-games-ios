extends "res://scripts/framework.gd"
# Merge Town Builder — drag two identical buildings together to upgrade the town.

const TIERS := [
	{"name": "Tent", "pop": 2, "income": 2, "wall": Color("#f2d492"), "roof": Color("#e67e22")},
	{"name": "Cottage", "pop": 6, "income": 5, "wall": Color("#fff3d6"), "roof": Color("#c0392b")},
	{"name": "House", "pop": 15, "income": 12, "wall": Color("#ffe0b2"), "roof": Color("#8e44ad")},
	{"name": "Villa", "pop": 38, "income": 28, "wall": Color("#d5f5e3"), "roof": Color("#16a085")},
	{"name": "Mansion", "pop": 95, "income": 65, "wall": Color("#fdebd0"), "roof": Color("#2e5c8a")},
	{"name": "Tower", "pop": 240, "income": 150, "wall": Color("#d6eaf8"), "roof": Color("#34495e")},
	{"name": "Sky Tower", "pop": 600, "income": 360, "wall": Color("#e8daef"), "roof": Color("#6c3483")},
	{"name": "Castle", "pop": 1500, "income": 900, "wall": Color("#f9e79f"), "roof": Color("#b7950b")},
]
const COLS := 4
const ROWS := 5

var grid: Array = [] # tier or -1
var unlocked: int = 12
var coins: int = 150
var buys: int = 0
var cottage_buys: int = 0
var plot_buys: int = 0
var pop_target: int = 60
var tier_target: int = 3
var timer: float = 180.0
var timer_total: float = 180.0
var income_t: float = 0.0
var merges: int = 0
var best_tier: int = 1
var drag_cell: int = -1
var drag_pos: Vector2 = Vector2.ZERO
var press_pos: Vector2 = Vector2.ZERO
var pop_cell: int = -1
var pop_t: float = 0.0
var coin_flash_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Merge Town Builder",
		"tagline": "Merge buildings, grow a tiny town into a city!",
		"howto": "Drag two identical buildings together to merge them into the next tier: Tent, Cottage, House, Villa, Mansion, Tower and beyond.\n\nBuildings pay coins every few seconds — bigger buildings pay much more. Spend coins on new tents (and cottages from level 2) and unlock extra plots when the grid fills up. Drag a building to the sell bin if you need space or quick coins.\n\nReach the population target before the day timer runs out. Each level asks for a bigger, richer town!",
		"seed": 9222, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#4a90d9"), "bg_bottom": Color("#7ec850"), "accent": Color("#ff7043"), "accent2": Color("#ffd60a"), "panel": Color("#2e4a67")},
		"over_demo": "The sun set on a town that was almost there.",
	}

func _grid_rect() -> Rect2:
	var w := W - 2.0 * margin()
	var cell := w / float(COLS)
	return Rect2(margin(), top_y() + 238.0 * S, w, cell * float(ROWS))

func _cell_rect(idx: int) -> Rect2:
	var g := _grid_rect()
	var cell := g.size.x / float(COLS)
	return Rect2(g.position + Vector2(float(idx % COLS), float(idx / COLS)) * cell, Vector2(cell, cell))

func _cell_at(pos: Vector2) -> int:
	var g := _grid_rect()
	if not g.has_point(pos):
		return -1
	var cell := g.size.x / float(COLS)
	var cx := int((pos.x - g.position.x) / cell)
	var cy := int((pos.y - g.position.y) / cell)
	if cx < 0 or cx >= COLS or cy < 0 or cy >= ROWS:
		return -1
	return cy * COLS + cx

func _sell_rect() -> Rect2:
	return Rect2(W - margin() - 132.0 * S, top_y() + 140.0 * S, 132.0 * S, 80.0 * S)

func _population() -> int:
	var total := 0
	for v in grid:
		if int(v) >= 0:
			total += int(TIERS[int(v)]["pop"])
	return total

func _income() -> int:
	var total := 0
	for v in grid:
		if int(v) >= 0:
			total += int(TIERS[int(v)]["income"])
	return total

func _tent_cost() -> int:
	return int(15.0 * pow(1.13, float(buys)))

func _cottage_cost() -> int:
	return int(85.0 * pow(1.16, float(cottage_buys)))

func _plot_cost() -> int:
	return int(60.0 * pow(1.55, float(plot_buys)))

func game_start() -> void:
	grid.clear()
	for i in COLS * ROWS:
		grid.append(-1)
	unlocked = mini(COLS * ROWS, 11 + level)
	coins = 140 + level * 30
	buys = 0
	cottage_buys = 0
	plot_buys = 0
	pop_target = 45 + level * 45
	tier_target = mini(6, 2 + level)
	timer_total = 170.0 + level * 15.0
	timer = timer_total
	income_t = 0.0
	merges = 0
	best_tier = 1
	drag_cell = -1
	grid[0] = 0
	grid[1] = 0
	grid[2] = 1
	grid[5] = 0
	set_hint("Drag two tents together to merge!")

func _empty_unlocked() -> int:
	var empties: Array = []
	for i in unlocked:
		if int(grid[i]) < 0:
			empties.append(i)
	if empties.is_empty():
		return -1
	return int(empties[rng.randi_range(0, empties.size() - 1)])

func _buy(tier: int) -> void:
	var cost := _tent_cost() if tier == 0 else _cottage_cost()
	if coins < cost:
		set_hint("Need " + str(cost) + " coins — buildings pay out soon!")
		play_sfx("hit", 0.8)
		return
	var cell := _empty_unlocked()
	if cell < 0:
		set_hint("No free plots! Merge, sell, or unlock a plot.")
		play_sfx("hit", 0.8)
		return
	coins -= cost
	if tier == 0:
		buys += 1
	else:
		cottage_buys += 1
	grid[cell] = tier
	pop_cell = cell
	pop_t = 0.4
	play_sfx("coin", 1.0)
	burst(_cell_rect(cell).get_center(), Color("#ffd60a"), 12, 200.0)
	floater(_cell_rect(cell).get_center() + Vector2(0, -64) * S, str(TIERS[tier]["name"]) + " built!", Color.WHITE)

func _buy_plot() -> void:
	if unlocked >= COLS * ROWS:
		set_hint("Every plot is already unlocked!")
		return
	var cost := _plot_cost()
	if coins < cost:
		set_hint("A new plot costs " + str(cost) + " coins.")
		play_sfx("hit", 0.8)
		return
	coins -= cost
	plot_buys += 1
	unlocked += 1
	play_sfx("match", 1.1)
	burst(_cell_rect(unlocked - 1).get_center(), Color("#7ec850"), 18, 240.0)
	floater(_cell_rect(unlocked - 1).get_center() + Vector2(0, -64) * S, "New plot!", Color("#b8f0a8"))

func _check_win() -> void:
	if state == State.PLAY and _population() >= pop_target:
		var bonus := int(timer) * 3
		add_score(bonus)
		finish_game(true, "Population " + str(_population()) + " reached with " + str(int(timer)) + "s to spare! Best building: " + str(TIERS[best_tier]["name"]) + ", " + str(merges) + " merges.")

func _merge(from_cell: int, to_cell: int) -> void:
	var tier := int(grid[to_cell])
	if tier >= TIERS.size() - 1:
		set_hint("A Castle can't merge any higher!")
		return
	grid[from_cell] = -1
	grid[to_cell] = tier + 1
	merges += 1
	best_tier = maxi(best_tier, tier + 1)
	pop_cell = to_cell
	pop_t = 0.5
	var c := _cell_rect(to_cell).get_center()
	var pts := 60 + (tier + 1) * (tier + 1) * 35
	var coin_bonus := int(TIERS[tier + 1]["pop"]) / 2
	coins += coin_bonus
	add_score(pts)
	play_sfx("match", 0.9 + tier * 0.14)
	burst(c, TIERS[tier + 1]["roof"], 26, 330.0)
	floater(c + Vector2(0, -78) * S, str(TIERS[tier + 1]["name"]) + "! +" + str(pts), Color("#ffe27a"))
	if tier + 1 == tier_target:
		set_hint("Quest tier reached: " + str(TIERS[tier_target]["name"]) + "! Now grow population.")
	_check_win()

func game_press(pos: Vector2) -> void:
	press_pos = pos
	var cell := _cell_at(pos)
	if cell >= 0 and cell < unlocked and int(grid[cell]) >= 0:
		drag_cell = cell
		drag_pos = pos
		play_sfx("click", 1.15)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if drag_cell >= 0:
		drag_pos = pos

func game_release(pos: Vector2) -> void:
	if drag_cell < 0:
		return
	var from_cell := drag_cell
	drag_cell = -1
	if pos.distance_to(press_pos) <= 24.0 * S:
		var tier := int(grid[from_cell])
		set_hint(str(TIERS[tier]["name"]) + ": pop " + str(TIERS[tier]["pop"]) + ", +" + str(TIERS[tier]["income"]) + " coins/tick")
		play_sfx("click")
		return
	if _sell_rect().has_point(pos):
		var tier2 := int(grid[from_cell])
		var value := 8 + int(TIERS[tier2]["pop"])
		grid[from_cell] = -1
		coins += value
		play_sfx("coin", 0.9)
		floater(_sell_rect().get_center() + Vector2(0, -56) * S, "Sold +" + str(value), Color("#ffd60a"))
		return
	var to_cell := _cell_at(pos)
	if to_cell < 0 or to_cell == from_cell or to_cell >= unlocked:
		return
	if int(grid[to_cell]) < 0:
		grid[to_cell] = grid[from_cell]
		grid[from_cell] = -1
		play_sfx("pop", 0.8)
	elif int(grid[to_cell]) == int(grid[from_cell]):
		_merge(from_cell, to_cell)
	else:
		var tmp := int(grid[to_cell])
		grid[to_cell] = grid[from_cell]
		grid[from_cell] = tmp
		play_sfx("pop", 0.7)
		set_hint("Only identical buildings merge.")

func game_button(id: String) -> bool:
	match id:
		"buy_tent":
			_buy(0)
			return true
		"buy_cottage":
			if level >= 2:
				_buy(1)
			else:
				set_hint("Cottages unlock at level 2.")
				play_sfx("hit", 0.8)
			return true
		"buy_plot":
			_buy_plot()
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_1: _buy(0)
		KEY_2: _buy(1) if level >= 2 else set_hint("Cottages unlock at level 2.")
		KEY_3: _buy_plot()

func game_update(delta: float) -> void:
	pop_t = maxf(0.0, pop_t - delta)
	coin_flash_t = maxf(0.0, coin_flash_t - delta)
	timer -= delta
	income_t += delta
	if income_t >= 2.0:
		income_t = 0.0
		var pay := _income()
		if pay > 0:
			coins += pay
			coin_flash_t = 0.6
			play_sfx("coin", 1.35)
	if timer <= 0.0:
		timer = 0.0
		if _population() >= pop_target:
			_check_win()
		else:
			finish_game(false, "Day over at population " + str(_population()) + " of " + str(pop_target) + ". Best building: " + str(TIERS[best_tier]["name"]) + ", " + str(merges) + " merges.")

func setup_demo() -> void:
	score = 1850
	coins = 264
	buys = 7
	unlocked = 15
	pop_target = 150
	tier_target = 3
	timer_total = 185.0
	timer = 121.0
	merges = 9
	best_tier = 3
	grid = [3, 2, 1, 0, 2, 1, 0, 1, 0, 2, -1, 0, 1, -1, 0, -1, -1, -1, -1, -1]
	pop_cell = 0
	pop_t = 0.35

func _draw_building(c: Vector2, w: float, tier: int) -> void:
	var wall: Color = TIERS[tier]["wall"]
	var roof: Color = TIERS[tier]["roof"]
	var u := w / 100.0
	# ground shadow
	draw_circle(c + Vector2(0, 44) * u, 42.0 * u, Color(0, 0, 0, 0.18))
	match tier:
		0: # tent
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-46, 44) * u, c + Vector2(0, -42) * u, c + Vector2(46, 44) * u]), wall)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-46, 44) * u, c + Vector2(0, -42) * u, c + Vector2(0, 44) * u]), wall.darkened(0.12))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-15, 44) * u, c + Vector2(0, 2) * u, c + Vector2(15, 44) * u]), Color("#5a3a1a"))
			draw_line(c + Vector2(0, -42) * u, c + Vector2(0, -62) * u, Color("#8a5a2b"), 4.0 * u)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -62) * u, c + Vector2(24, -54) * u, c + Vector2(0, -46) * u]), roof)
		1, 2, 3, 4: # houses growing grander
			var hw := 34.0 + tier * 5.0
			var hh := 40.0 + tier * 9.0
			rr(Rect2(c + Vector2(-hw, 44.0 - hh) * u, Vector2(hw * 2.0, hh) * u), wall, 5.0 * u, Color(0, 0, 0, 0.15), 1)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-hw - 10.0, 44.0 - hh) * u, c + Vector2(0, 44.0 - hh - 34.0 - tier * 4.0) * u,
				c + Vector2(hw + 10.0, 44.0 - hh) * u]), roof)
			# chimney + smoke
			rr(Rect2(c + Vector2(hw * 0.45, 44.0 - hh - 34.0) * u, Vector2(13, 26) * u), Color("#9e6b4f"), 3.0 * u)
			draw_circle(c + Vector2(hw * 0.45 + 7.0, 44.0 - hh - 44.0 - sin(time * 2.0 + c.x * 0.05) * 3.0) * u, 8.0 * u, Color(1, 1, 1, 0.75))
			# door + windows
			rr(Rect2(c + Vector2(-10, 44.0 - 34.0) * u, Vector2(20, 34) * u), Color("#7a4a24"), 8.0 * u)
			draw_circle(c + Vector2(5, 44.0 - 17.0) * u, 3.0 * u, Color("#ffd60a"))
			var rows_w := 1 + tier / 2
			for wy in rows_w:
				for wx in [-hw + 9.0, hw - 25.0]:
					var lit := sin(time * 1.7 + c.x * 0.1 + wy * 2.0 + wx) > -0.4
					rr(Rect2(c + Vector2(wx, 44.0 - hh + 10.0 + wy * 30.0) * u, Vector2(16, 18) * u),
						Color("#ffe27a") if lit else Color("#aee6ff"), 3.0 * u, Color(0, 0, 0, 0.2), 1)
			if tier >= 3:
				for px in [-hw - 4.0, hw - 6.0]:
					rr(Rect2(c + Vector2(px, 44.0 - hh) * u, Vector2(10, hh) * u), Color.WHITE, 3.0 * u)
				draw_circle(c + Vector2(0, 44.0 - hh - 16.0) * u, 10.0 * u, Color("#ffe27a"))
		5, 6: # towers
			var tw := 30.0 + (tier - 5) * 7.0
			var th := 118.0 + (tier - 5) * 26.0
			rr(Rect2(c + Vector2(-tw, 44.0 - th) * u, Vector2(tw * 2.0, th) * u), wall, 6.0 * u, Color(0, 0, 0, 0.18), 1)
			rr(Rect2(c + Vector2(-tw, 44.0 - th) * u, Vector2(tw * 0.55, th) * u), Color(1, 1, 1, 0.35), 6.0 * u)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-tw - 6.0, 44.0 - th) * u, c + Vector2(0, 44.0 - th - 30.0) * u,
				c + Vector2(tw + 6.0, 44.0 - th) * u]), roof)
			for wy in 4 + (tier - 5):
				for wx in [-tw + 8.0, -7.0, tw - 22.0]:
					var lit2 := sin(time * 2.1 + wy * 1.7 + wx * 0.3 + c.y * 0.05) > -0.2
					rr(Rect2(c + Vector2(wx, 44.0 - th + 12.0 + wy * 26.0) * u, Vector2(14, 16) * u),
						Color("#ffe27a") if lit2 else Color("#7fb8d9"), 3.0 * u)
			rr(Rect2(c + Vector2(-11, 44.0 - 30.0) * u, Vector2(22, 30) * u), Color("#34495e"), 9.0 * u)
			draw_line(c + Vector2(0, 44.0 - th - 30.0) * u, c + Vector2(0, 44.0 - th - 48.0) * u, Color("#5a3a1a"), 4.0 * u)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, 44.0 - th - 48.0) * u, c + Vector2(22, 44.0 - th - 41.0) * u,
				c + Vector2(0, 44.0 - th - 34.0) * u]), Color("#ff4757"))
		7: # castle
			for tx in [-44.0, 22.0]:
				rr(Rect2(c + Vector2(tx, -64) * u, Vector2(22, 108) * u), wall.darkened(0.08), 4.0 * u)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(tx - 5.0, -64) * u, c + Vector2(tx + 11.0, -96) * u, c + Vector2(tx + 27.0, -64) * u]), Color("#c0392b"))
			rr(Rect2(c + Vector2(-34, -34) * u, Vector2(68, 78) * u), wall, 5.0 * u, Color(0, 0, 0, 0.15), 1)
			for bx in 4:
				rr(Rect2(c + Vector2(-34.0 + bx * 18.0, -48) * u, Vector2(12, 16) * u), wall, 3.0 * u)
			draw_arc(c + Vector2(0, 44) * u, 17.0 * u, PI, TAU, 18, Color("#5a3a1a"), 17.0 * u)
			rr(Rect2(c + Vector2(-17, 26) * u, Vector2(34, 18) * u), Color("#5a3a1a"), 2.0 * u)
			for wx in [-24.0, 12.0]:
				rr(Rect2(c + Vector2(wx, -22) * u, Vector2(12, 18) * u), Color("#ffe27a"), 5.0 * u)
			draw_line(c + Vector2(0, -48) * u, c + Vector2(0, -78) * u, Color("#5a3a1a"), 4.0 * u)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -78) * u, c + Vector2(28, -69) * u, c + Vector2(0, -60) * u]), Color("#ffd60a"))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#8ed6ff"))
	draw_circle(c + Vector2(r * 0.62, -r * 0.66), r * 0.24, Color("#ffd60a"))
	for o in [Vector2(-0.62, -0.68), Vector2(0.05, -0.82)]:
		draw_circle(c + o * r, r * 0.20, Color.WHITE)
		draw_circle(c + o * r + Vector2(r * 0.2, r * 0.05), r * 0.15, Color.WHITE)
	rr(Rect2(c + Vector2(-r * 1.02, r * 0.62), Vector2(r * 2.04, r * 0.42)), Color("#7ec850"), r * 0.12)
	_draw_building(c + Vector2(-r * 0.55, r * 0.32), r * 0.85, 0)
	_draw_building(c + Vector2(r * 0.48, r * 0.30), r * 1.0, 2)
	text_center("+", c + Vector2(-r * 0.02, r * 0.05), r * 0.42, Color.WHITE, r * 0.6)
	_draw_building(c + Vector2(0, -r * 0.38), r * 0.72, 5)

func game_draw() -> void:
	# sun + clouds backdrop
	draw_circle(Vector2(W - 92.0 * S, top_y() + 96.0 * S), 40.0 * S, Color("#ffd60a"))
	draw_circle(Vector2(W - 92.0 * S, top_y() + 96.0 * S), 52.0 * S, Color(1, 0.84, 0.1, 0.25))
	for i in 3:
		var cxp := fmod(time * (9.0 + i * 4.0) + i * 260.0 * S, W + 220.0 * S) - 110.0 * S
		var cyp := top_y() + (86.0 + i * 44.0) * S
		draw_circle(Vector2(cxp, cyp), 26.0 * S, Color(1, 1, 1, 0.85))
		draw_circle(Vector2(cxp + 30.0 * S, cyp + 6.0 * S), 20.0 * S, Color(1, 1, 1, 0.85))
	hud("SCORE  " + str(score), "👥 " + str(_population()) + "/" + str(pop_target))
	# coins + income + timer row
	chip(Rect2(margin(), top_y() + 68.0 * S, 250.0 * S, 54.0 * S), "🪙 " + str(coins) + "  (+" + str(_income()) + ")", 25.0)
	if coin_flash_t > 0.0:
		rr(Rect2(margin(), top_y() + 68.0 * S, 250.0 * S, 54.0 * S), Color(1, 0.85, 0.2, 0.35 * coin_flash_t), 27.0 * S)
	var tb := Rect2(margin(), top_y() + 140.0 * S, W - 2.0 * margin() - 148.0 * S, 34.0 * S)
	rr(tb, Color(0, 0, 0, 0.35), 17.0 * S)
	var frac := clampf(timer / maxf(1.0, timer_total), 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		Color("#ffd60a") if frac > 0.25 else Color("#ff4757"), 14.0 * S)
	text_center("☀ DAY  " + str(int(ceil(timer))) + "s", tb.get_center(), 23.0 * S, Color.WHITE, tb.size.x)
	# quest line
	var quest := "Quest: pop " + str(pop_target) + "  •  build a " + str(TIERS[tier_target]["name"])
	if best_tier >= tier_target:
		quest += " ✓"
	text_left(quest, Vector2(margin() + 4.0 * S, top_y() + 202.0 * S), 25.0 * S, Color.WHITE)
	# population progress
	var pb := Rect2(margin(), top_y() + 218.0 * S, W - 2.0 * margin() - 148.0 * S, 14.0 * S)
	rr(pb, Color(0, 0, 0, 0.35), 7.0 * S)
	rr(Rect2(pb.position, Vector2(pb.size.x * clampf(float(_population()) / maxf(1.0, float(pop_target)), 0.0, 1.0), pb.size.y)),
		Color("#2ee66b"), 7.0 * S)
	# sell bin
	var sell := _sell_rect()
	rr(sell, Color(0, 0, 0, 0.35), 16.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("💰", sell.get_center() + Vector2(0, -14) * S, 38.0 * S, Color.WHITE, sell.size.x)
	text_center("SELL", sell.get_center() + Vector2(0, 26) * S, 21.0 * S, Color.WHITE, sell.size.x)
	# town grid
	var g := _grid_rect()
	rr(Rect2(g.position - Vector2(10, 10) * S, g.size + Vector2(20, 20) * S), Color("#5da244"), 22.0 * S, Color(1, 1, 1, 0.35), 2)
	for i in COLS * ROWS:
		var rect := _cell_rect(i)
		var inset := rect.grow(-5.0 * S)
		if i >= unlocked:
			rr(inset, Color(0.35, 0.30, 0.22, 0.85), 16.0 * S, Color(1, 1, 1, 0.2), 1)
			text_center("🔒", rect.get_center(), 34.0 * S, Color(1, 1, 1, 0.75), rect.size.x)
			continue
		var checker := (i % COLS + i / COLS) % 2 == 0
		rr(inset, Color("#8fd66a") if checker else Color("#7ec850"), 16.0 * S, Color(1, 1, 1, 0.22), 1)
		# little path stones / flowers
		draw_circle(inset.position + Vector2(18, inset.size.y - 16) * S, 4.0 * S, Color("#ff8ac2"))
		draw_circle(inset.position + Vector2(inset.size.x - 20.0 * S, 16.0 * S), 4.0 * S, Color("#ffe27a"))
		var tier := int(grid[i])
		if tier >= 0 and i != drag_cell:
			var scale := 1.0
			if i == pop_cell and pop_t > 0.0:
				scale = 1.0 + 0.3 * (pop_t / 0.5)
			_draw_building(rect.get_center() + Vector2(0, 6) * S, rect.size.x * 0.92 * scale, tier)
			chip(Rect2(rect.position + Vector2(6, 6) * S, Vector2(64, 30) * S), "👥" + str(TIERS[tier]["pop"]), 18.0)
	if drag_cell >= 0:
		var target := _cell_at(drag_pos)
		if target >= 0 and target != drag_cell and target < unlocked:
			var can := int(grid[target]) == int(grid[drag_cell]) and int(grid[target]) < TIERS.size() - 1
			rr(_cell_rect(target).grow(-3.0 * S), Color(0.2, 1.0, 0.6, 0.32) if can else Color(1, 1, 1, 0.20), 16.0 * S,
				Color("#2ee66b") if can else Color.WHITE, 3)
			if can:
				text_center("→ " + str(TIERS[int(grid[target]) + 1]["name"]) + "!",
					_cell_rect(target).get_center() + Vector2(0, -_cell_rect(target).size.y * 0.64), 27.0 * S, Color("#ffe27a"), 260.0 * S)
		_draw_building(drag_pos + Vector2(0, 10) * S, _cell_rect(0).size.x * 0.98, int(grid[drag_cell]))
	# shop buttons
	var by := g.position.y + g.size.y + 28.0 * S
	var gap := 14.0 * S
	var bw := (W - 2.0 * margin() - gap * 2.0) / 3.0
	var shops := [
		{"id": "buy_tent", "label": "⛺ Tent\n🪙" + str(_tent_cost()), "col": col("accent"), "ok": coins >= _tent_cost()},
		{"id": "buy_cottage", "label": ("🏠 Cottage\n🪙" + str(_cottage_cost())) if level >= 2 else "🏠 Cottage\nLv2 🔒",
			"col": Color("#16a085"), "ok": level >= 2 and coins >= _cottage_cost()},
		{"id": "buy_plot", "label": ("🌱 Plot\n🪙" + str(_plot_cost())) if unlocked < COLS * ROWS else "🌱 Plot\nMAX",
			"col": Color("#2e7d32"), "ok": unlocked < COLS * ROWS and coins >= _plot_cost()},
	]
	for i in shops.size():
		var rect2 := Rect2(margin() + float(i) * (bw + gap), by, bw, 104.0 * S)
		var shop: Dictionary = shops[i]
		var c: Color = shop["col"] if bool(shop["ok"]) else Color(0.45, 0.45, 0.5, 0.85)
		if state == State.PLAY:
			add_button(str(shop["id"]), rect2, "", c, Color.WHITE, 24.0)
		else:
			rr(rect2, c, 20.0 * S, Color(1, 1, 1, 0.35), 2)
		var lines := str(shop["label"]).split("\n")
		text_center(lines[0], rect2.get_center() + Vector2(0, -22) * S, 27.0 * S, Color.WHITE, rect2.size.x - 8.0 * S)
		text_center(lines[1], rect2.get_center() + Vector2(0, 22) * S, 25.0 * S, Color("#ffe27a"), rect2.size.x - 8.0 * S)
