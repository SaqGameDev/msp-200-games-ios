extends "res://scripts/framework.gd"
# Tiny Kingdom Builder — grid building, seasonal economy, raider defence waves.

const COLS: int = 8
const ROWS: int = 5
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_ICONS := ["🌸", "☀", "🍂", "❄"]
const BUILDINGS := [
    {"id": "house", "name": "House", "icon": "🏠", "gold": 30, "wood": 10, "desc": "+4 pop, tax"},
    {"id": "farm", "name": "Farm", "icon": "🌾", "gold": 20, "wood": 0, "desc": "+food"},
    {"id": "lumber", "name": "Lumber", "icon": "🪓", "gold": 20, "wood": 0, "desc": "+wood"},
    {"id": "tower", "name": "Tower", "icon": "🗼", "gold": 40, "wood": 20, "desc": "+6 defence"},
    {"id": "wall", "name": "Wall", "icon": "🧱", "gold": 15, "wood": 15, "desc": "+4 defence"},
]

var grid: Array = [] # ROWS x COLS of {} or {type, lvl}; castle at fixed cell
var tool: int = 0
var gold: int = 120
var wood: int = 60
var food: int = 45
var pop: int = 4
var castle_hp: int = 100
var year: int = 1
var season: int = 0 # 0..3
var phase: String = "build" # build | raid
var raiders: Array = [] # {p, speed, ph}
var raid_t: float = 0.0
var raid_strength: int = 0
var message: String = ""
var message_t: float = 0.0
var selected_cell := Vector2i(-1, -1)

const CASTLE_CELL := Vector2i(3, 2)

func config() -> Dictionary:
    return {
        "title": "Tiny Kingdom Builder",
        "tagline": "Build through the seasons. Hold the castle through winter!",
        "howto": "Tap a building card, then tap a grass plot to build. Tap a building again to upgrade it. Houses grow population and tax, farms grow food, lumber camps cut wood, towers and walls defend.\n\nTap END SEASON to collect yields and feed your people — winter halves the harvest! Raiders attack after Autumn and Winter, stronger every year. Survive 3 years without the castle falling!",
        "seed": 20000, "sfx_base": 440.0,
        "music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 659.3, 784.0, 659.3],
        "palette": {"bg_top": Color("#2e5e3a"), "bg_bottom": Color("#8fce6a"), "accent": Color("#f4b942"), "accent2": Color("#7fd4ff"), "panel": Color("#1e4028")},
        "over_demo": "The castle fell in year 2! More towers before Autumn.",
    }

func _cell_size() -> float:
    return 92.0 * S

func _grid_origin() -> Vector2:
    return Vector2(margin(), top_y() + 128.0 * S)

func _cell_rect(cx: int, cy: int) -> Rect2:
    var cs: float = _cell_size()
    return Rect2(_grid_origin() + Vector2(float(cx), float(cy)) * cs, Vector2(cs, cs))

func _panel_x() -> float:
    return _grid_origin().x + float(COLS) * _cell_size() + 22.0 * S

func _tool_rect(idx: int) -> Rect2:
    var x: float = _panel_x()
    return Rect2(x, top_y() + (128.0 + float(idx) * 82.0) * S, W - margin() - x, 72.0 * S)

func _end_rect() -> Rect2:
    var x: float = _panel_x()
    return Rect2(x, top_y() + 546.0 * S, W - margin() - x, 84.0 * S)

func _count(type_id: String) -> int:
    var n: int = 0
    for row in grid:
        for cell in row:
            if not Dictionary(cell).is_empty() and str(cell["type"]) == type_id:
                n += int(cell["lvl"])
    return n

func _pop_cap() -> int:
    return 4 + _count("house") * 4

func _defence() -> int:
    return _count("tower") * 6 + _count("wall") * 4 + 4

func _next_raid_strength() -> int:
    # raid after Autumn (season 2) and Winter (season 3), scaling with year
    var base: int = 10 + (year - 1) * 16
    return base + (8 if season >= 3 else 0)

func game_start() -> void:
    grid.clear()
    for y in ROWS:
        var row: Array = []
        for x in COLS:
            row.append({})
        grid.append(row)
    grid[CASTLE_CELL.y][CASTLE_CELL.x] = {"type": "castle", "lvl": 1}
    tool = 0
    gold = 130
    wood = 65
    food = 48
    pop = 4
    castle_hp = 100
    year = 1
    season = 0
    phase = "build"
    raiders.clear()
    raid_t = 0.0
    message = "Build your kingdom, then END SEASON!"
    message_t = 5.0
    selected_cell = Vector2i(-1, -1)
    set_hint("Pick a building, tap a plot • Raiders come after Autumn!")

func _say(t: String) -> void:
    message = t
    message_t = 4.5

func game_button(id: String) -> bool:
    if id.begins_with("tool_"):
        tool = int(id.trim_prefix("tool_"))
        play_sfx("click", 1.15)
        return true
    if id == "end_season":
        if phase == "build":
            _end_season()
        return true
    return false

func game_press(pos: Vector2) -> void:
    if phase != "build":
        return
    var origin: Vector2 = _grid_origin()
    var cs: float = _cell_size()
    var cx: int = int(floor((pos.x - origin.x) / cs))
    var cy: int = int(floor((pos.y - origin.y) / cs))
    if cx < 0 or cx >= COLS or cy < 0 or cy >= ROWS:
        return
    selected_cell = Vector2i(cx, cy)
    var cell: Dictionary = grid[cy][cx]
    var rect: Rect2 = _cell_rect(cx, cy)
    if cell.is_empty():
        var b: Dictionary = BUILDINGS[tool]
        var cost_g: int = int(b["gold"])
        var cost_w: int = int(b["wood"])
        if gold < cost_g or wood < cost_w:
            _say("Not enough " + ("gold" if gold < cost_g else "wood") + " for a " + str(b["name"]) + "!")
            play_sfx("hit", 0.8)
            return
        gold -= cost_g
        wood -= cost_w
        grid[cy][cx] = {"type": str(b["id"]), "lvl": 1}
        add_score(20)
        play_sfx("match", 0.9)
        burst(rect.get_center(), col("accent"), 14, 200.0)
        floater(rect.get_center() + Vector2(0, -40.0 * S), str(b["icon"]) + " " + str(b["name"]), Color.WHITE)
    elif str(cell["type"]) == "castle":
        _say("Your castle: " + str(castle_hp) + " HP. Defend it!")
        play_sfx("click")
    else:
        var lvl: int = int(cell["lvl"])
        if lvl >= 3:
            _say("Already max level!")
            play_sfx("pop", 0.8)
            return
        var cost: int = 25 * lvl
        if gold < cost:
            _say("Upgrade needs " + str(cost) + " gold!")
            play_sfx("hit", 0.8)
            return
        gold -= cost
        cell["lvl"] = lvl + 1
        add_score(15)
        play_sfx("coin", 1.0)
        burst(rect.get_center(), col("accent2"), 16, 220.0)
        floater(rect.get_center() + Vector2(0, -40.0 * S), "⬆ Lv" + str(lvl + 1), col("accent2"))

func _end_season() -> void:
    # yields
    var farm_yield: int = _count("farm") * (6 if season == 3 else 13)
    var wood_yield: int = _count("lumber") * 11 + 4
    var tax: int = mini(pop, _pop_cap()) * 2 + _count("house") * 3
    food += farm_yield
    wood += wood_yield
    gold += tax
    # feeding + growth
    var eaten: int = pop
    food -= eaten
    var notes: Array = []
    if food < 0:
        var starved: int = mini(pop - 1, int(ceil(float(-food) / 4.0)))
        pop = maxi(1, pop - starved)
        food = 0
        notes.append("Hunger! -" + str(starved) + " pop")
        play_sfx("hit", 0.9)
    elif food >= 8 and pop < _pop_cap():
        pop += 1
        notes.append("+1 pop")
    add_score(30)
    play_sfx("coin", 0.95)
    var summary: String = SEASONS[season] + " Y" + str(year) + ": +" + str(tax) + "g +" + str(wood_yield) + "w +" + str(farm_yield) + "f, ate " + str(eaten) + "f"
    if notes.size() > 0:
        summary += " • " + str(notes[0])
    if season == 2 or season == 3:
        _start_raid(summary)
    else:
        _say(summary)
        _advance_season()

func _start_raid(summary: String) -> void:
    phase = "raid"
    raid_strength = _next_raid_strength()
    raid_t = 0.0
    raiders.clear()
    var n: int = clampi(3 + raid_strength / 6, 3, 9)
    for i in n:
        raiders.append({
            "p": Vector2(W + 40.0 * S + float(i) * 64.0 * S, _grid_origin().y + (float(i % ROWS) + 0.5) * _cell_size()),
            "speed": rng.randf_range(120.0, 165.0) * S,
            "ph": rng.randf_range(0.0, TAU)})
    _say(summary + " — RAIDERS! (str " + str(raid_strength) + " vs def " + str(_defence()) + ")")
    play_sfx("explode", 0.7)

func _resolve_raid() -> void:
    var def: int = _defence()
    if def >= raid_strength:
        var loot: int = 25 + raid_strength
        gold += loot
        add_score(80 + raid_strength * 2)
        play_sfx("win", 1.1)
        _say("Raiders repelled! Looted +" + str(loot) + " gold.")
        burst(_cell_rect(CASTLE_CELL.x, CASTLE_CELL.y).get_center(), col("accent"), 30, 320.0)
    else:
        var dmg: int = (raid_strength - def) * 3
        castle_hp -= dmg
        var stolen: int = mini(gold, 20 + raid_strength)
        gold -= stolen
        pop = maxi(1, pop - 1)
        add_shake(12.0)
        play_sfx("explode", 1.0)
        _say("Raiders broke through! Castle -" + str(dmg) + " HP, -" + str(stolen) + " gold.")
        burst(_cell_rect(CASTLE_CELL.x, CASTLE_CELL.y).get_center(), Color("#ff8a3d"), 30, 320.0)
    raiders.clear()
    phase = "build"
    if castle_hp <= 0:
        castle_hp = 0
        finish_game(false, "The castle fell in " + SEASONS[season] + " of year " + str(year) + " with " + str(pop) + " souls inside.")
        return
    _advance_season()

func _advance_season() -> void:
    season += 1
    if season > 3:
        season = 0
        year += 1
        if year > 3:
            var bonus: int = 200 + castle_hp * 2 + pop * 15
            add_score(bonus)
            finish_game(true, "Three years survived! Population " + str(pop) + ", castle at " + str(castle_hp) + " HP. +" + str(bonus) + " bonus.", "Kingdom Endures!")
            return
        _say("Year " + str(year) + " begins. Raiders will be stronger!")
        play_sfx("match", 1.0)

func game_update(delta: float) -> void:
    message_t = maxf(0.0, message_t - delta)
    if phase != "raid":
        return
    raid_t += delta
    var castle_c: Vector2 = _cell_rect(CASTLE_CELL.x, CASTLE_CELL.y).get_center()
    for raider in raiders:
        var rp: Vector2 = raider["p"]
        var dir: Vector2 = (castle_c - rp).normalized()
        rp += dir * float(raider["speed"]) * delta
        raider["p"] = rp
        if rng.randf() < delta * 3.0:
            burst(rp + Vector2(0, -18.0 * S), Color(0.85, 0.8, 0.75, 0.7), 1, 60.0)
    # towers loose arrows at the nearest raider
    if fmod(raid_t, 0.45) < delta:
        for row in grid:
            for cell in row:
                if not Dictionary(cell).is_empty() and str(cell["type"]) == "tower" and raiders.size() > 0:
                    var target: Vector2 = raiders[rng.randi_range(0, raiders.size() - 1)]["p"]
                    burst(target, Color("#ffd166"), 5, 150.0)
        play_sfx("shoot", 1.3)
    if raid_t >= 3.6:
        _resolve_raid()

func setup_demo() -> void:
    level = 1
    game_start()
    score = 640
    year = 2
    season = 2
    gold = 96
    wood = 44
    food = 61
    pop = 11
    castle_hp = 82
    var placed: Array = [
        [1, 1, "house", 2], [2, 1, "farm", 1], [4, 1, "tower", 2], [5, 1, "house", 1],
        [1, 3, "farm", 2], [2, 3, "lumber", 1], [4, 3, "wall", 1], [5, 3, "tower", 1],
        [3, 0, "house", 1], [3, 4, "farm", 1], [6, 2, "wall", 2], [0, 2, "lumber", 1]]
    for p in placed:
        grid[int(p[1])][int(p[0])] = {"type": str(p[2]), "lvl": int(p[3])}
    # mid-raid, defence comfortably wins so the demo resolves safely
    phase = "raid"
    raid_strength = _next_raid_strength()
    raid_t = 1.1
    raiders.clear()
    for i in 6:
        raiders.append({
            "p": Vector2(W - 180.0 * S - float(i % 3) * 90.0 * S, _grid_origin().y + (float(i % ROWS) + 0.5) * _cell_size()),
            "speed": 135.0 * S, "ph": float(i)})
    _say("Autumn Y2 — RAIDERS! (str " + str(raid_strength) + " vs def " + str(_defence()) + ")")
    message_t = 8.0

func _draw_building(rect: Rect2, type_id: String, lvl: int) -> void:
    var c: Vector2 = rect.get_center()
    var u: float = rect.size.x
    match type_id:
        "castle":
            rr(Rect2(c + Vector2(-u * 0.34, -u * 0.18), Vector2(u * 0.68, u * 0.56)), Color("#e8e2d4"), u * 0.06, Color("#b8ac94"), 2)
            for i in 4:
                rr(Rect2(c + Vector2(-u * 0.34 + float(i) * u * 0.19, -u * 0.34), Vector2(u * 0.12, u * 0.18)), Color("#e8e2d4"), u * 0.03)
            for sgn in [-1.0, 1.0]:
                var tx: float = c.x + sgn * u * 0.44
                rr(Rect2(tx - u * 0.13, c.y - u * 0.28, u * 0.26, u * 0.66), Color("#ddd4c0"), u * 0.05)
                draw_colored_polygon(PackedVector2Array([
                    Vector2(tx - u * 0.19, c.y - u * 0.26), Vector2(tx + u * 0.19, c.y - u * 0.26),
                    Vector2(tx, c.y - u * 0.58)]), Color("#b03a3a"))
            draw_line(c + Vector2(0, -u * 0.32), c + Vector2(0, -u * 0.72), Color("#5d4037"), u * 0.045)
            var wave: float = sin(time * 4.0) * u * 0.05
            draw_colored_polygon(PackedVector2Array([
                c + Vector2(0, -u * 0.72), c + Vector2(u * 0.34, -u * 0.62 + wave), c + Vector2(0, -u * 0.5)]), col("accent"))
            draw_circle(c + Vector2(0, u * 0.2), u * 0.14, Color("#5d4037"))
            rr(Rect2(c + Vector2(-u * 0.14, u * 0.18), Vector2(u * 0.28, u * 0.2)), Color("#5d4037"), u * 0.04)
            draw_circle(c + Vector2(0, -u * 0.05), u * 0.09, Color("#ffd166"))
        "house":
            rr(Rect2(c + Vector2(-u * 0.3, -u * 0.05), Vector2(u * 0.6, u * 0.42)), Color("#f2e2c4"), u * 0.05)
            draw_colored_polygon(PackedVector2Array([
                c + Vector2(-u * 0.38, -u * 0.02), c + Vector2(u * 0.38, -u * 0.02), c + Vector2(0, -u * 0.42)]), Color("#e67e22"))
            rr(Rect2(c + Vector2(-u * 0.09, u * 0.12), Vector2(u * 0.18, u * 0.25)), Color("#8a5a2b"), u * 0.04)
            rr(Rect2(c + Vector2(-u * 0.26, u * 0.06), Vector2(u * 0.13, u * 0.13)), Color("#7fd4ff"), u * 0.03)
            rr(Rect2(c + Vector2(u * 0.13, u * 0.06), Vector2(u * 0.13, u * 0.13)), Color("#7fd4ff"), u * 0.03)
            if fmod(time * 0.7 + c.x * 0.01, 1.0) < 0.5:
                draw_circle(c + Vector2(u * 0.24, -u * 0.42), u * 0.07, Color(1, 1, 1, 0.55))
        "farm":
            rr(Rect2(c + Vector2(-u * 0.42, -u * 0.3), Vector2(u * 0.84, u * 0.68)), Color("#8a6d3b"), u * 0.08)
            for i in 3:
                var yy: float = c.y - u * 0.14 + float(i) * u * 0.2
                draw_line(Vector2(c.x - u * 0.38, yy), Vector2(c.x + u * 0.38, yy), Color("#f2c94c"), u * 0.07)
            for i in 4:
                var gx: float = c.x - u * 0.3 + float(i) * u * 0.2
                draw_line(Vector2(gx, c.y + u * 0.2), Vector2(gx, c.y - u * 0.16), Color("#d9a441"), u * 0.05)
                draw_circle(Vector2(gx, c.y - u * 0.22), u * 0.075, Color("#f2c94c"))
        "lumber":
            for i in 3:
                var tx2: float = c.x - u * 0.28 + float(i) * u * 0.28
                draw_line(Vector2(tx2, c.y + u * 0.36), Vector2(tx2, c.y + u * 0.12), Color("#6d4c2f"), u * 0.09)
                draw_colored_polygon(PackedVector2Array([
                    Vector2(tx2 - u * 0.17, c.y + u * 0.16), Vector2(tx2 + u * 0.17, c.y + u * 0.16),
                    Vector2(tx2, c.y - u * 0.24)]), Color("#2e7d46"))
                draw_colored_polygon(PackedVector2Array([
                    Vector2(tx2 - u * 0.13, c.y - u * 0.06), Vector2(tx2 + u * 0.13, c.y - u * 0.06),
                    Vector2(tx2, c.y - u * 0.42)]), Color("#388e5f"))
            draw_circle(c + Vector2(u * 0.3, u * 0.34), u * 0.11, Color("#c9a86a"))
            draw_arc(c + Vector2(u * 0.3, u * 0.34), u * 0.11, 0, TAU, 18, Color("#8a5a2b"), u * 0.04)
        "tower":
            rr(Rect2(c + Vector2(-u * 0.2, -u * 0.34), Vector2(u * 0.4, u * 0.72)), Color("#b8c4ce"), u * 0.06, Color("#8d9db5"), 2)
            for i in 3:
                rr(Rect2(c + Vector2(-u * 0.24 + float(i) * u * 0.19, -u * 0.48), Vector2(u * 0.13, u * 0.16)), Color("#b8c4ce"), u * 0.03)
            rr(Rect2(c + Vector2(-u * 0.07, -u * 0.18), Vector2(u * 0.14, u * 0.2)), Color("#37474f"), u * 0.05)
            draw_line(c + Vector2(u * 0.16, -u * 0.44), c + Vector2(u * 0.16, -u * 0.68), Color("#5d4037"), u * 0.04)
            draw_colored_polygon(PackedVector2Array([
                c + Vector2(u * 0.16, -u * 0.68), c + Vector2(u * 0.42, -u * 0.6), c + Vector2(u * 0.16, -u * 0.5)]), col("accent2"))
            draw_circle(c + Vector2(0, u * 0.22), u * 0.1, Color("#5d4037"))
        "wall":
            rr(Rect2(c + Vector2(-u * 0.44, -u * 0.2), Vector2(u * 0.88, u * 0.52)), Color("#9aa7b4"), u * 0.05, Color("#74828f"), 2)
            for i in 4:
                rr(Rect2(c + Vector2(-u * 0.44 + float(i) * u * 0.24, -u * 0.36), Vector2(u * 0.15, u * 0.18)), Color("#9aa7b4"), u * 0.03)
            for row_i in 2:
                var yy2: float = c.y - u * 0.02 + float(row_i) * u * 0.2
                draw_line(Vector2(c.x - u * 0.44, yy2), Vector2(c.x + u * 0.44, yy2), Color("#74828f"), u * 0.04)
            for i in 3:
                var xx: float = c.x - u * 0.22 + float(i) * u * 0.22
                draw_line(Vector2(xx, c.y - u * 0.2), Vector2(xx, c.y + u * 0.32), Color(0.45, 0.51, 0.56, 0.7), u * 0.035)
    if lvl > 1 and type_id != "castle":
        for i in lvl:
            draw_circle(rect.position + Vector2(u * (0.16 + float(i) * 0.16), u * 0.88), u * 0.055, col("accent"))

func _draw_raider(p: Vector2, ph: float) -> void:
    var bob: float = absf(sin(time * 9.0 + ph)) * 7.0 * S
    var c: Vector2 = p + Vector2(0, -bob)
    draw_line(c + Vector2(-6, 14) * S, c + Vector2(-14, 34) * S, Color("#4a3728"), 9.0 * S)
    draw_line(c + Vector2(6, 14) * S, c + Vector2(14, 34) * S, Color("#4a3728"), 9.0 * S)
    rr(Rect2(c + Vector2(-15, -16) * S, Vector2(30, 34) * S), Color("#6d4c2f"), 8.0 * S)
    draw_circle(c + Vector2(0, -30) * S, 15.0 * S, Color("#e0a878"))
    draw_arc(c + Vector2(0, -34) * S, 16.0 * S, PI, TAU, 18, Color("#78909c"), 11.0 * S)
    for sgn in [-1.0, 1.0]:
        draw_colored_polygon(PackedVector2Array([
            c + Vector2(sgn * 14, -40) * S, c + Vector2(sgn * 26, -54) * S, c + Vector2(sgn * 20, -32) * S]), Color("#eceff1"))
    draw_line(c + Vector2(-16, -8) * S, c + Vector2(-34, -30) * S, Color("#cfd8dc"), 6.0 * S)
    draw_circle(c + Vector2(20, 2) * S, 15.0 * S, Color("#8a5a2b"))
    draw_circle(c + Vector2(20, 2) * S, 8.0 * S, Color("#b03a3a"))

func draw_emblem(c: Vector2, r: float) -> void:
    _draw_building(Rect2(c + Vector2(-r * 1.02, r * 0.28), Vector2(r * 0.72, r * 0.72)), "house", 1)
    _draw_building(Rect2(c + Vector2(r * 0.34, r * 0.28), Vector2(r * 0.72, r * 0.72)), "farm", 1)
    _draw_building(Rect2(c + Vector2(-r * 0.52, -r * 0.86), Vector2(r * 1.04, r * 1.04)), "castle", 1)

func game_draw() -> void:
    # season tint
    var tints: Array = [Color(1, 0.75, 0.85, 0.1), Color(1, 0.9, 0.5, 0.1), Color(1, 0.6, 0.3, 0.14), Color(0.75, 0.88, 1.0, 0.2)]
    draw_rect(Rect2(0, 0, W, H), tints[season])
    if season == 3:
        for i in 40:
            var sx: float = fmod(float(i) * 173.0 * S + time * 40.0 * S, W)
            var sy: float = fmod(float(i) * 211.0 * S + time * 90.0 * S, H)
            draw_circle(Vector2(sx, sy), 3.5 * S, Color(1, 1, 1, 0.8))
    hud("SCORE  " + str(score), SEASON_ICONS[season] + " " + SEASONS[season] + "  Y" + str(year) + "/3")
    chip(Rect2(margin(), top_y() + 66.0 * S, 760.0 * S, 48.0 * S),
        "🪙" + str(gold) + "  🪵" + str(wood) + "  🍞" + str(food) + "  👥" + str(pop) + "/" + str(_pop_cap()) + "  🛡" + str(_defence()) + "  🏰" + str(castle_hp), 24.0)
    # grid plots
    for cy in ROWS:
        for cx in COLS:
            var rect: Rect2 = _cell_rect(cx, cy)
            var checker: bool = (cx + cy) % 2 == 0
            rr(rect.grow(-3.0 * S), Color("#7cb85c") if checker else Color("#6fae52"), 14.0 * S,
                Color(1, 1, 1, 0.35), 1)
            var cell: Dictionary = grid[cy][cx]
            if cell.is_empty():
                draw_circle(rect.get_center(), 5.0 * S, Color(1, 1, 1, 0.35))
            else:
                _draw_building(rect, str(cell["type"]), int(cell["lvl"]))
            if selected_cell == Vector2i(cx, cy) and phase == "build":
                draw_rect(rect.grow(-2.0 * S), col("accent"), false, 4.0 * S)
    # raiders + arrow tracers
    if phase == "raid":
        var castle_c: Vector2 = _cell_rect(CASTLE_CELL.x, CASTLE_CELL.y).get_center()
        for raider in raiders:
            var rp: Vector2 = raider["p"]
            if rp.x < W + 60.0 * S:
                draw_line(rp + Vector2(30, -60) * S, rp + Vector2(-6, -24) * S, Color(1, 0.85, 0.4, 0.65), 3.5 * S)
                _draw_raider(rp, float(raider["ph"]))
        rr(Rect2(castle_c.x - 130.0 * S, _grid_origin().y + 6.0 * S, 260.0 * S, 48.0 * S), Color(0, 0, 0, 0.55), 24.0 * S)
        text_center("⚔ RAID! ⚔", Vector2(castle_c.x, _grid_origin().y + 30.0 * S), 30.0 * S, Color("#ffb26b"), 260.0 * S)
    # build panel
    var px: float = _panel_x()
    text_left("BUILD", Vector2(px + 6.0 * S, top_y() + 104.0 * S), 22.0 * S, Color(1, 1, 1, 0.92))
    for i in BUILDINGS.size():
        var b: Dictionary = BUILDINGS[i]
        var rect2: Rect2 = _tool_rect(i)
        var afford: bool = gold >= int(b["gold"]) and wood >= int(b["wood"])
        var btn_col: Color = col("accent") if i == tool else (Color(0, 0, 0, 0.34) if afford else Color(0, 0, 0, 0.18))
        add_button("tool_" + str(i), rect2, "", btn_col, Color.WHITE, 24.0)
        var tc: Color = Color(0.2, 0.14, 0.02) if i == tool else (Color.WHITE if afford else Color(1, 1, 1, 0.5))
        text_left(str(b["icon"]) + " " + str(b["name"]), Vector2(rect2.position.x + 18.0 * S, rect2.position.y + 27.0 * S), 26.0 * S, tc)
        text_left(str(b["desc"]) + "  •  " + str(int(b["gold"])) + "g" + ((" " + str(int(b["wood"])) + "w") if int(b["wood"]) > 0 else ""),
            Vector2(rect2.position.x + 18.0 * S, rect2.position.y + 55.0 * S), 21.0 * S, Color(tc, 0.85))
        if i == tool:
            draw_rect(rect2.grow(3.0 * S), Color.WHITE, false, 4.0 * S)
    var end_label: String = "⚔ RAIDING…" if phase == "raid" else ("END " + SEASONS[season].to_upper() + " ▶")
    add_button("end_season", _end_rect(), end_label, Color("#57cc6a") if phase == "build" else Color(1, 1, 1, 0.25), Color.WHITE, 30.0)
    # message strip under grid
    if message_t > 0.0 and message != "":
        var mw: float = float(COLS) * _cell_size()
        var mrect := Rect2(margin(), _grid_origin().y + float(ROWS) * _cell_size() + 14.0 * S, mw, 46.0 * S)
        rr(mrect, Color(0, 0, 0, 0.45), 16.0 * S)
        text_center(message, mrect.get_center(), 23.0 * S, Color.WHITE, mw - 24.0 * S)
