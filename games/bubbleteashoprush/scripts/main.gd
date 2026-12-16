extends "res://scripts/framework.gd"
# Bubble Tea Shop Rush — match tea, topping and sweetness before patience pops.

const TEAS := [
    {"name": "Milk Tea", "short": "Milk", "color": Color("#e8b07d")},
    {"name": "Matcha", "short": "Matcha", "color": Color("#8fce6a")},
    {"name": "Taro", "short": "Taro", "color": Color("#c39bd3")},
    {"name": "Berry", "short": "Berry", "color": Color("#ff8fab")},
]
const TOPPINGS := [
    {"name": "Pearls", "color": Color("#3a2a3f")},
    {"name": "Jelly", "color": Color("#ffd166")},
    {"name": "Pudding", "color": Color("#f4a259")},
    {"name": "Aloe", "color": Color("#8ce8c3")},
]
const SWEETS := ["Less Sweet", "Normal", "Extra Sweet"]
const NAMES := ["Ava", "Ben", "Cleo", "Dan", "Ema", "Finn", "Gia", "Hugo", "Ines", "Jay", "Kiki", "Leo"]
const SKINS := [Color("#f2c49b"), Color("#e0a878"), Color("#c68642"), Color("#8d5524"), Color("#ffdbac")]
const HAIRS := [Color("#2b2b33"), Color("#6d4c41"), Color("#e6a817"), Color("#c0392b"), Color("#7b2cbf"), Color("#16a085")]
const SHIRTS := [Color("#e63946"), Color("#29b6f6"), Color("#43a047"), Color("#ff8a3d"), Color("#9b5de5"), Color("#f15bb5")]

var customers: Array = [] # 3 slots: {} or {tea,topping,sweet,patience,max,name,skin,hair,shirt,mood}
var spawn_timers: Array = [0.0, 0.0, 0.0]
var selected: int = 0
var mix_tea: int = -1
var mix_topping: int = -1
var mix_sweet: int = -1
var served: int = 0
var quota: int = 8
var hearts: int = 3
var wrong_flash: float = 0.0

func config() -> Dictionary:
    return {
        "title": "Bubble Tea Shop Rush",
        "tagline": "Match the tea, topping and sweetness before patience pops!",
        "howto": "Tap a customer to select them, then tap a TEA, a TOPPING and a SWEETNESS to build their cup. Hit SERVE when your cup matches their order card exactly.\n\nFast serves earn patience tips. Wrong serves cost patience, and customers who wait too long storm out and cost a heart. Serve the shift quota to win!",
        "seed": 19999, "sfx_base": 659.3,
        "music_notes": [659.3, 784.0, 880.0, 784.0, 659.3, 587.3, 659.3, 784.0],
        "palette": {"bg_top": Color("#0f5e5c"), "bg_bottom": Color("#7fc8a9"), "accent": Color("#ffb703"), "accent2": Color("#ff8fab"), "panel": Color("#0a4240")},
        "over_demo": "Three customers stormed out! Serve the reddest patience bar first.",
    }

func _customer_rect(idx: int) -> Rect2:
    var gap: float = 14.0 * S
    var w: float = (W - 2.0 * margin() - gap * 2.0) / 3.0
    return Rect2(margin() + float(idx) * (w + gap), top_y() + 128.0 * S, w, 252.0 * S)

func _cup_rect() -> Rect2:
    return Rect2(margin(), top_y() + 398.0 * S, 296.0 * S, 216.0 * S)

func _check_rect() -> Rect2:
    var x: float = margin() + 312.0 * S
    return Rect2(x, top_y() + 398.0 * S, W - margin() - x, 216.0 * S)

func _row_rect(row: int, idx: int, count: int) -> Rect2:
    var gap: float = 12.0 * S
    var w: float = (W - 2.0 * margin() - gap * float(count - 1)) / float(count)
    return Rect2(margin() + float(idx) * (w + gap), top_y() + (656.0 + float(row) * 108.0) * S, w, 88.0 * S)

func _serve_rect() -> Rect2:
    return Rect2(margin(), top_y() + 974.0 * S, W - 2.0 * margin() - 176.0 * S, 88.0 * S)

func _clear_rect() -> Rect2:
    return Rect2(W - margin() - 160.0 * S, top_y() + 974.0 * S, 160.0 * S, 88.0 * S)

func _make_customer() -> Dictionary:
    var tea_pool: int = 4 if level >= 2 else 3
    var top_pool: int = 4 if level >= 2 else 3
    var patience: float = clampf(54.0 - float(level) * 4.0 - float(served) * 0.7, 27.0, 54.0) + rng.randf_range(-3.0, 3.0)
    return {
        "tea": rng.randi_range(0, tea_pool - 1),
        "topping": rng.randi_range(0, top_pool - 1),
        "sweet": rng.randi_range(0, 2),
        "patience": patience, "max": patience,
        "name": NAMES[rng.randi_range(0, NAMES.size() - 1)],
        "skin": rng.randi_range(0, SKINS.size() - 1),
        "hair": rng.randi_range(0, HAIRS.size() - 1),
        "shirt": rng.randi_range(0, SHIRTS.size() - 1),
        "mood": 0.0}

func game_start() -> void:
    customers = [_make_customer(), _make_customer(), _make_customer()]
    spawn_timers = [0.0, 0.0, 0.0]
    selected = 0
    mix_tea = -1
    mix_topping = -1
    mix_sweet = -1
    served = 0
    quota = 6 + level * 2
    hearts = 3
    wrong_flash = 0.0
    set_hint("Tap a customer, build their exact cup, then SERVE!")

func _clear_mix() -> void:
    mix_tea = -1
    mix_topping = -1
    mix_sweet = -1

func _select_next() -> void:
    for i in 3:
        if not Dictionary(customers[i]).is_empty():
            selected = i
            return

func _serve() -> void:
    if selected < 0 or selected >= 3 or Dictionary(customers[selected]).is_empty():
        floater(Vector2(W / 2.0, H * 0.44), "Pick a customer first!", Color.WHITE)
        play_sfx("pop", 0.8)
        return
    if mix_tea < 0 or mix_topping < 0 or mix_sweet < 0:
        floater(Vector2(W / 2.0, H * 0.44), "Cup isn't finished yet!", Color.WHITE)
        play_sfx("pop", 0.8)
        return
    var cust: Dictionary = customers[selected]
    if mix_tea == int(cust["tea"]) and mix_topping == int(cust["topping"]) and mix_sweet == int(cust["sweet"]):
        var frac: float = clampf(float(cust["patience"]) / float(cust["max"]), 0.0, 1.0)
        var pts: int = 45 + int(frac * 35.0)
        add_score(pts)
        served += 1
        play_sfx("coin", 1.1)
        var rect: Rect2 = _customer_rect(selected)
        burst(rect.get_center(), col("accent2"), 20, 260.0)
        floater(rect.get_center() + Vector2(0, -70.0 * S), "♥ +" + str(pts), col("accent"))
        customers[selected] = {}
        spawn_timers[selected] = rng.randf_range(1.2, 2.4)
        _clear_mix()
        _select_next()
        if served >= quota:
            var bonus: int = 150 + hearts * 60
            add_score(bonus)
            if level >= 5:
                finish_game(true, "Five rushes survived! Your little tea shop is the talk of the town.", "Tea Shop Legend!")
            else:
                finish_game(true, "Quota served! +" + str(bonus) + " bonus. The next rush is faster...", "Shift Complete!")
    else:
        cust["patience"] = float(cust["patience"]) - 7.0
        cust["mood"] = -1.0
        wrong_flash = 0.45
        add_shake(6.0)
        play_sfx("hit", 1.0)
        floater(_customer_rect(selected).get_center() + Vector2(0, -70.0 * S), "Not quite! -patience", Color("#ff8fa3"))

func game_button(id: String) -> bool:
    if id.begins_with("tea_"):
        mix_tea = int(id.trim_prefix("tea_"))
        play_sfx("pop", 1.1)
        return true
    if id.begins_with("top_"):
        mix_topping = int(id.trim_prefix("top_"))
        play_sfx("pop", 1.25)
        return true
    if id.begins_with("sweet_"):
        mix_sweet = int(id.trim_prefix("sweet_"))
        play_sfx("pop", 1.4)
        return true
    if id == "serve":
        _serve()
        return true
    if id == "clear":
        _clear_mix()
        play_sfx("click", 0.8)
        return true
    return false

func game_press(pos: Vector2) -> void:
    for i in 3:
        if _customer_rect(i).has_point(pos) and not Dictionary(customers[i]).is_empty():
            if selected != i:
                selected = i
                play_sfx("click", 1.2)
            return

func game_update(delta: float) -> void:
    wrong_flash = maxf(0.0, wrong_flash - delta)
    for i in 3:
        if Dictionary(customers[i]).is_empty():
            spawn_timers[i] = float(spawn_timers[i]) - delta
            if float(spawn_timers[i]) <= 0.0:
                customers[i] = _make_customer()
                burst(_customer_rect(i).get_center(), Color(1, 1, 1, 0.7), 8, 130.0)
            continue
        var cust: Dictionary = customers[i]
        cust["patience"] = float(cust["patience"]) - delta
        cust["mood"] = move_toward(float(cust["mood"]), 0.0, delta * 0.8)
        if float(cust["patience"]) <= 0.0:
            hearts -= 1
            play_sfx("lose", 1.2)
            add_shake(8.0)
            floater(_customer_rect(i).get_center() + Vector2(0, -70.0 * S), "Stormed out! ♥ " + str(maxi(hearts, 0)), Color("#ff8fa3"))
            customers[i] = {}
            spawn_timers[i] = rng.randf_range(1.6, 2.8)
            if selected == i:
                _clear_mix()
                _select_next()
            if hearts <= 0:
                finish_game(false, "Three customers stormed out thirsty! You served " + str(served) + " of " + str(quota) + ".")
                return

func setup_demo() -> void:
    level = 2
    game_start()
    score = 520
    hearts = 5
    served = 5
    selected = 0
    var cust: Dictionary = customers[0]
    mix_tea = int(cust["tea"])
    mix_topping = int(cust["topping"])
    mix_sweet = -1
    for i in 3:
        var c: Dictionary = customers[i]
        c["patience"] = float(c["max"]) * [0.82, 0.55, 0.68][i]

func _draw_cup(c: Vector2, w: float, h: float, tea_idx: int, topping_idx: int, straw_col: Color) -> void:
    var top_y2: float = c.y - h * 0.5
    var bot_y: float = c.y + h * 0.5
    # straw
    draw_line(c + Vector2(w * 0.3, -h * 0.78), c + Vector2(w * 0.08, -h * 0.28), straw_col, w * 0.17)
    draw_line(c + Vector2(w * 0.3, -h * 0.78), c + Vector2(w * 0.08, -h * 0.28), Color(1, 1, 1, 0.45), w * 0.06)
    var tea_col: Color = Color(1, 1, 1, 0.28) if tea_idx < 0 else TEAS[tea_idx]["color"]
    draw_colored_polygon(PackedVector2Array([
        Vector2(c.x - w * 0.5, top_y2), Vector2(c.x + w * 0.5, top_y2),
        Vector2(c.x + w * 0.38, bot_y), Vector2(c.x - w * 0.38, bot_y)]), tea_col)
    if tea_idx >= 0:
        draw_colored_polygon(PackedVector2Array([
            Vector2(c.x - w * 0.5, top_y2), Vector2(c.x + w * 0.5, top_y2),
            Vector2(c.x + w * 0.47, top_y2 + h * 0.2), Vector2(c.x - w * 0.47, top_y2 + h * 0.2)]), Color(1, 0.97, 0.92, 0.9))
        # ice cubes
        for off in [Vector2(-0.22, 0.08), Vector2(0.16, 0.2)]:
            rr(Rect2(c + off * Vector2(w, h) - Vector2(w * 0.1, w * 0.1), Vector2(w * 0.2, w * 0.2)), Color(1, 1, 1, 0.55), w * 0.05)
    draw_colored_polygon(PackedVector2Array([
        Vector2(c.x - w * 0.5, top_y2), Vector2(c.x - w * 0.22, top_y2),
        Vector2(c.x - w * 0.14, bot_y), Vector2(c.x - w * 0.38, bot_y)]), Color(1, 1, 1, 0.3))
    # topping pieces at the bottom
    if topping_idx >= 0:
        var top_col: Color = TOPPINGS[topping_idx]["color"]
        var spots: Array = [Vector2(-0.24, 0.36), Vector2(-0.04, 0.42), Vector2(0.17, 0.36), Vector2(-0.13, 0.22), Vector2(0.07, 0.24)]
        for spot in spots:
            var sp: Vector2 = c + Vector2(spot) * Vector2(w, h)
            if topping_idx == 0:
                draw_circle(sp, w * 0.11, top_col)
                draw_circle(sp + Vector2(-w * 0.035, -w * 0.04), w * 0.035, Color(1, 1, 1, 0.6))
            else:
                rr(Rect2(sp - Vector2(w * 0.09, w * 0.09), Vector2(w * 0.18, w * 0.18)), top_col, w * 0.05)
    # lid
    rr(Rect2(c.x - w * 0.56, top_y2 - h * 0.09, w * 1.12, h * 0.11), Color(1, 1, 1, 0.95), h * 0.05, Color(0.85, 0.79, 0.72), 2)

func _draw_customer(idx: int) -> void:
    var rect: Rect2 = _customer_rect(idx)
    var cust: Dictionary = customers[idx]
    if cust.is_empty():
        rr(rect, Color(0, 0, 0, 0.22), 22.0 * S, Color(1, 1, 1, 0.3), 2)
        text_center("…", rect.get_center(), 44.0 * S, Color(1, 1, 1, 0.7), rect.size.x)
        return
    var is_sel: bool = idx == selected
    var flash: bool = is_sel and wrong_flash > 0.0 and fmod(time * 10.0, 1.0) < 0.6
    rr(rect, Color("#fff6ea") if not flash else Color("#ffd9de"), 22.0 * S,
        col("accent") if is_sel else Color(1, 1, 1, 0.35), 5 if is_sel else 2)
    var cx: float = rect.get_center().x
    # person
    var head := Vector2(cx - rect.size.x * 0.24, rect.position.y + 58.0 * S)
    draw_circle(head + Vector2(0, 52) * S, 34.0 * S, SHIRTS[int(cust["shirt"])])
    draw_circle(head, 30.0 * S, SKINS[int(cust["skin"])])
    draw_arc(head + Vector2(0, -6) * S, 30.0 * S, PI * 0.95, PI * 2.05, 22, HAIRS[int(cust["hair"])], 17.0 * S)
    var frac: float = clampf(float(cust["patience"]) / float(cust["max"]), 0.0, 1.0)
    var mood: float = float(cust["mood"])
    for sgn in [-1.0, 1.0]:
        draw_circle(head + Vector2(sgn * 11, 2) * S, 3.6 * S, Color("#263238"))
    if frac < 0.3 or mood < -0.2:
        draw_arc(head + Vector2(0, 22) * S, 11.0 * S, PI * 1.15, PI * 1.85, 14, Color("#8a5a2b"), 3.5 * S)
        draw_line(head + Vector2(-17, -12) * S, head + Vector2(-5, -6) * S, Color("#5d4037"), 4.0 * S)
        draw_line(head + Vector2(17, -12) * S, head + Vector2(5, -6) * S, Color("#5d4037"), 4.0 * S)
    else:
        draw_arc(head + Vector2(0, 8) * S, 12.0 * S, PI * 0.15, PI * 0.85, 14, Color("#8a5a2b"), 3.5 * S)
    text_center(str(cust["name"]), Vector2(cx - rect.size.x * 0.24, rect.position.y + 142.0 * S), 24.0 * S, Color("#5d4037"), rect.size.x * 0.52)
    # order mini cup + lines
    _draw_cup(Vector2(cx + rect.size.x * 0.27, rect.position.y + 74.0 * S), 52.0 * S, 78.0 * S,
        int(cust["tea"]), int(cust["topping"]), col("accent2"))
    var lines: Array = [
        str(TEAS[int(cust["tea"])]["short"]),
        str(TOPPINGS[int(cust["topping"])]["name"]),
        str(SWEETS[int(cust["sweet"])]).replace(" Sweet", "")]
    for i in 3:
        text_center(lines[i], Vector2(cx, rect.position.y + (166.0 + float(i) * 24.0) * S), 22.0 * S, Color("#37474f"), rect.size.x - 12.0 * S)
    # patience bar
    var bar := Rect2(rect.position.x + 14.0 * S, rect.position.y + rect.size.y - 24.0 * S, rect.size.x - 28.0 * S, 16.0 * S)
    rr(bar, Color(0, 0, 0, 0.18), 8.0 * S)
    if frac > 0.01:
        var bar_col: Color = Color("#57cc6a") if frac > 0.5 else (Color("#ffb703") if frac > 0.28 else Color("#ff5252"))
        rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), bar_col, 8.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
    _draw_cup(c + Vector2(-r * 0.52, r * 0.34), r * 0.62, r * 0.95, 1, 0, col("accent2"))
    _draw_cup(c + Vector2(r * 0.52, r * 0.34), r * 0.62, r * 0.95, 2, 0, col("accent"))
    _draw_cup(c + Vector2(0, r * 0.18), r * 0.92, r * 1.35, 0, 0, Color("#ff5d8f"))

func game_draw() -> void:
    # shop awning stripes behind customers
    for i in 9:
        var ax: float = float(i) * W / 9.0
        draw_colored_polygon(PackedVector2Array([
            Vector2(ax, top_y() + 118.0 * S), Vector2(ax + W / 9.0, top_y() + 118.0 * S),
            Vector2(ax + W / 9.0 - 8.0 * S, top_y() + 152.0 * S), Vector2(ax + 8.0 * S, top_y() + 152.0 * S)]),
            col("accent2") if i % 2 == 0 else Color(1, 1, 1, 0.92))
    hud("SCORE  " + str(score), "SHIFT  " + str(level))
    var hearts_txt: String = ""
    for i in maxi(hearts, 0):
        hearts_txt += "♥ "
    chip(Rect2(margin(), top_y() + 66.0 * S, 400.0 * S, 48.0 * S),
        hearts_txt + " SERVED " + str(served) + "/" + str(quota), 23.0)
    for i in 3:
        _draw_customer(i)
    # cup preview panel
    var cup_rect: Rect2 = _cup_rect()
    panel(cup_rect)
    text_center("YOUR CUP", Vector2(cup_rect.get_center().x, cup_rect.position.y + 30.0 * S), 24.0 * S, Color(1, 1, 1, 0.9), cup_rect.size.x)
    _draw_cup(cup_rect.get_center() + Vector2(0, 34.0 * S), 118.0 * S, 150.0 * S, mix_tea, mix_topping, Color("#ff5d8f"))
    # checklist panel
    var check: Rect2 = _check_rect()
    panel(check)
    var cust: Dictionary = customers[selected] if selected >= 0 and selected < 3 else {}
    if cust.is_empty():
        text_center("Waiting for\nthe next customer…", check.get_center(), 27.0 * S, Color(1, 1, 1, 0.9), check.size.x - 24.0 * S)
    else:
        text_left(str(cust["name"]) + " wants:", Vector2(check.position.x + 24.0 * S, check.position.y + 38.0 * S), 27.0 * S, col("accent"))
        var wants: Array = [str(TEAS[int(cust["tea"])]["name"]), str(TOPPINGS[int(cust["topping"])]["name"]), str(SWEETS[int(cust["sweet"])])]
        var mine: Array = [mix_tea, mix_topping, mix_sweet]
        var target_idx: Array = [int(cust["tea"]), int(cust["topping"]), int(cust["sweet"])]
        for i in 3:
            var yy: float = check.position.y + (86.0 + float(i) * 44.0) * S
            var mark: String = "○"
            var mark_col: Color = Color(1, 1, 1, 0.55)
            if int(mine[i]) >= 0:
                if int(mine[i]) == int(target_idx[i]):
                    mark = "✓"
                    mark_col = Color("#69f0ae")
                else:
                    mark = "✗"
                    mark_col = Color("#ff8fa3")
            text_left(mark, Vector2(check.position.x + 24.0 * S, yy), 30.0 * S, mark_col)
            text_left(wants[i], Vector2(check.position.x + 66.0 * S, yy), 27.0 * S, Color.WHITE)
    # ingredient rows
    var row_labels: Array = ["TEA", "TOPPING", "SWEET"]
    for row in 3:
        text_left(row_labels[row], Vector2(margin() + 4.0 * S, top_y() + (640.0 + float(row) * 108.0) * S), 20.0 * S, Color(1, 1, 1, 0.85))
    for i in 4:
        var rect: Rect2 = _row_rect(0, i, 4)
        add_button("tea_" + str(i), rect, str(TEAS[i]["short"]), TEAS[i]["color"], Color("#37474f"), 25.0)
        if mix_tea == i:
            draw_rect(rect.grow(3.0 * S), Color.WHITE, false, 5.0 * S)
    for i in 4:
        var rect2: Rect2 = _row_rect(1, i, 4)
        add_button("top_" + str(i), rect2, str(TOPPINGS[i]["name"]), TOPPINGS[i]["color"],
            Color.WHITE if i == 0 else Color("#37474f"), 25.0)
        if mix_topping == i:
            draw_rect(rect2.grow(3.0 * S), Color.WHITE, false, 5.0 * S)
    for i in 3:
        var rect3: Rect2 = _row_rect(2, i, 3)
        add_button("sweet_" + str(i), rect3, str(SWEETS[i]).replace(" Sweet", " ✦"), Color("#7a4a8c"), Color.WHITE, 25.0)
        if mix_sweet == i:
            draw_rect(rect3.grow(3.0 * S), Color.WHITE, false, 5.0 * S)
    var ready: bool = mix_tea >= 0 and mix_topping >= 0 and mix_sweet >= 0
    add_button("serve", _serve_rect(), "🧋 SERVE" + ("  ✓" if ready else ""), Color("#57cc6a") if ready else Color(1, 1, 1, 0.25), Color.WHITE, 34.0)
    add_button("clear", _clear_rect(), "CLEAR", Color(1, 1, 1, 0.22), Color.WHITE, 28.0)
