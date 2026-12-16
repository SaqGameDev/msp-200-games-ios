extends "res://scripts/framework.gd"
# Hot Air Balloon Journey — hold burner to climb, release to sink, dodge storms.

var balloon := Vector2.ZERO
var vel := Vector2.ZERO
var target_x: float = 0.0
var burner: bool = false
var hearts: int = 3
var invuln: float = 0.0
var fuel: float = 100.0
var distance: float = 0.0
var goal_dist: float = 1000.0
var stars: Array = [] # {p, got, ph}
var storms: Array = [] # {p, r, ph}
var orbs: Array = [] # {p, got} fuel orbs
var clouds: Array = [] # {p, s}
var star_timer: float = 0.0
var storm_timer: float = 0.0
var orb_timer: float = 0.0
var drift: float = 0.0
var drift_timer: float = 0.0
var stars_got: int = 0
var flame_t: float = 0.0

func config() -> Dictionary:
    return {
        "title": "Hot Air Balloon Journey",
        "tagline": "Hold the burner, ride the dawn, dodge the storms!",
        "howto": "HOLD anywhere to fire the burner and climb. RELEASE to sink. Drag sideways to steer.\n\nThe burner drinks fuel, so feather the flame and scoop up glowing fuel orbs. Gather stars, and keep clear of the dark storm clouds — they crackle! Cover the journey distance to land at the festival field.",
        "seed": 19797, "sfx_base": 523.3,
        "music_notes": [523.3, 659.3, 784.0, 659.3, 587.3, 659.3, 523.3, 440.0],
        "palette": {"bg_top": Color("#5b7fd4"), "bg_bottom": Color("#ffb37a"), "accent": Color("#e63946"), "accent2": Color("#ffd166"), "panel": Color("#34406e")},
        "over_demo": "The storm clouds got you! Feather the burner, don't hold it flat out.",
    }

func _cruise_speed() -> float:
    return 46.0 + float(level) * 7.0 # metres per second

func game_start() -> void:
    hearts = 3
    invuln = 0.0
    fuel = 100.0
    distance = 0.0
    goal_dist = 850.0 + float(level) * 250.0
    stars.clear()
    storms.clear()
    orbs.clear()
    clouds.clear()
    stars_got = 0
    star_timer = 0.8
    storm_timer = 2.4
    orb_timer = 4.0
    drift = 0.0
    drift_timer = 5.0
    balloon = Vector2(W * 0.5, H * 0.46)
    target_x = balloon.x
    vel = Vector2.ZERO
    burner = false
    for i in 8:
        clouds.append({"p": Vector2(rng.randf() * W, rng.randf() * H * 0.85), "s": rng.randf_range(0.55, 1.2)})
    set_hint("HOLD to climb • RELEASE to sink • Drag to steer!")

func game_press(pos: Vector2) -> void:
    burner = true
    target_x = pos.x

func game_drag(pos: Vector2, _rel: Vector2) -> void:
    burner = true
    target_x = pos.x

func game_release(_pos: Vector2) -> void:
    burner = false

func game_key(keycode: int, pressed: bool) -> void:
    if keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W:
        burner = pressed

func _spawn_star() -> void:
    stars.append({"p": Vector2(rng.randf_range(margin() + 40.0 * S, W - margin() - 40.0 * S), top_y() - 40.0 * S),
        "got": false, "ph": rng.randf_range(0.0, TAU)})

func _spawn_storm() -> void:
    storms.append({"p": Vector2(rng.randf_range(margin() + 80.0 * S, W - margin() - 80.0 * S), top_y() - 90.0 * S),
        "r": rng.randf_range(58.0, 78.0) * S, "ph": rng.randf_range(0.0, TAU)})

func _spawn_orb() -> void:
    orbs.append({"p": Vector2(rng.randf_range(margin() + 50.0 * S, W - margin() - 50.0 * S), top_y() - 50.0 * S), "got": false})

func _hurt(why: String) -> void:
    if invuln > 0.0:
        return
    hearts -= 1
    invuln = 2.0
    add_shake(10.0)
    play_sfx("explode", 1.3)
    burst(balloon, Color("#ffd166"), 22, 280.0)
    if hearts <= 0:
        finish_game(false, why + " You covered " + str(int(distance)) + "m of " + str(int(goal_dist)) + "m.")
    else:
        floater(balloon + Vector2(0, -110.0 * S), "OUCH! ♥ " + str(hearts), Color.WHITE)
        vel.y = -190.0 * S

func game_update(delta: float) -> void:
    invuln = maxf(0.0, invuln - delta)
    flame_t += delta
    var burning: bool = (burner or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP)) and fuel > 0.0
    if burning:
        fuel = maxf(0.0, fuel - delta * 11.0)
        if rng.randf() < delta * 22.0:
            burst(balloon + Vector2(rng.randf_range(-14.0, 14.0) * S, 78.0 * S), Color(1, 0.62, 0.25, 0.85), 1, 90.0)
    else:
        fuel = minf(100.0, fuel + delta * 2.2)
    if fuel <= 0.0 and burner and fmod(time, 1.0) < delta:
        play_sfx("click", 1.7)
        floater(balloon + Vector2(0, -110.0 * S), "NO FUEL!", Color("#ffd166"))
    # sideways drift gusts
    drift_timer -= delta
    if drift_timer <= 0.0:
        drift = rng.randf_range(-1.0, 1.0) * (40.0 + float(level) * 22.0) * S
        if rng.randf() < 0.3:
            drift = 0.0
        drift_timer = rng.randf_range(4.5, 7.0)
    # steering
    var kx: float = 0.0
    if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): kx -= 1.0
    if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): kx += 1.0
    if kx != 0.0:
        target_x = clampf(target_x + kx * 520.0 * S * delta, 70.0 * S, W - 70.0 * S)
    var target_vy: float = -265.0 * S if burning else 205.0 * S
    vel.y = move_toward(vel.y, target_vy, 620.0 * S * delta)
    vel.x = move_toward(vel.x, clampf((target_x - balloon.x) * 3.2, -330.0 * S, 330.0 * S) + drift, 900.0 * S * delta)
    balloon += vel * delta
    balloon.x = clampf(balloon.x, 72.0 * S, W - 72.0 * S)
    var ceil_y: float = top_y() + 210.0 * S
    var floor_y: float = bottom_y() - 190.0 * S
    if balloon.y < ceil_y:
        balloon.y = ceil_y
        vel.y = maxf(vel.y, 0.0)
    if balloon.y > floor_y:
        balloon.y = floor_y
        if vel.y > 150.0 * S:
            _hurt("You bumped down into the fields!")
            if state != State.PLAY:
                return
        vel.y = minf(vel.y, 0.0)
    # journey progress
    distance += _cruise_speed() * delta
    if distance >= goal_dist:
        var bonus: int = 200 + hearts * 60 + int(fuel)
        add_score(bonus)
        if level >= 5:
            finish_game(true, "Five dawn journeys complete with " + str(stars_got) + " stars aboard. The skies are yours!", "Sky Voyager!")
        else:
            finish_game(true, "You landed at the festival field! +" + str(bonus) + " bonus. A longer, stormier route next...", "Journey Complete!")
        return
    var fall: float = (185.0 + float(level) * 26.0) * S
    star_timer -= delta
    if star_timer <= 0.0:
        _spawn_star()
        star_timer = rng.randf_range(1.1, 1.9)
    storm_timer -= delta
    if storm_timer <= 0.0:
        _spawn_storm()
        storm_timer = clampf(rng.randf_range(2.8, 4.0) - float(level) * 0.32, 1.6, 4.0)
    orb_timer -= delta
    if orb_timer <= 0.0:
        _spawn_orb()
        orb_timer = rng.randf_range(5.0, 7.5)
    for star in stars:
        star["p"] = Vector2(star["p"]) + Vector2(drift * 0.35, fall) * delta
        if not bool(star["got"]) and balloon.distance_to(Vector2(star["p"])) < 78.0 * S:
            star["got"] = true
            stars_got += 1
            add_score(30)
            play_sfx("coin", 1.1)
            burst(Vector2(star["p"]), col("accent2"), 12, 180.0)
            floater(Vector2(star["p"]) + Vector2(0, -30.0 * S), "★ +30", col("accent2"))
    stars = stars.filter(func(star): return not bool(star["got"]) and Vector2(star["p"]).y < H + 60.0 * S)
    for orb in orbs:
        orb["p"] = Vector2(orb["p"]) + Vector2(drift * 0.35, fall * 0.92) * delta
        if not bool(orb["got"]) and balloon.distance_to(Vector2(orb["p"])) < 82.0 * S:
            orb["got"] = true
            fuel = minf(100.0, fuel + 42.0)
            add_score(15)
            play_sfx("match", 0.9)
            burst(Vector2(orb["p"]), Color("#ff9e57"), 16, 220.0)
            floater(Vector2(orb["p"]) + Vector2(0, -34.0 * S), "FUEL +42", Color("#ffb37a"))
    orbs = orbs.filter(func(orb): return not bool(orb["got"]) and Vector2(orb["p"]).y < H + 60.0 * S)
    for storm in storms:
        storm["p"] = Vector2(storm["p"]) + Vector2(drift * 0.5, fall * 0.88) * delta
        if balloon.distance_to(Vector2(storm["p"])) < float(storm["r"]) + 52.0 * S:
            _hurt("Lightning zapped the envelope!")
            if state != State.PLAY:
                return
            storm["p"] = Vector2(storm["p"]) + Vector2(0, -160.0 * S)
    storms = storms.filter(func(storm): return Vector2(storm["p"]).y < H + 130.0 * S)
    for cloud in clouds:
        var cp: Vector2 = cloud["p"]
        cp.y += fall * 0.4 * delta
        cp.x += drift * 0.25 * delta
        if cp.y > H + 70.0 * S:
            cp = Vector2(rng.randf() * W, -70.0 * S)
        cloud["p"] = cp

func setup_demo() -> void:
    level = 2
    game_start()
    score = 380
    hearts = 5
    invuln = 8.0
    fuel = 74.0
    distance = 520.0
    stars_got = 7
    balloon = Vector2(W * 0.44, H * 0.44)
    target_x = W * 0.56
    vel = Vector2(70.0 * S, -150.0 * S)
    burner = true
    drift = 60.0 * S
    stars.clear()
    stars.append({"p": Vector2(W * 0.62, H * 0.3), "got": false, "ph": 0.5})
    stars.append({"p": Vector2(W * 0.3, H * 0.62), "got": false, "ph": 2.1})
    stars.append({"p": Vector2(W * 0.74, H * 0.58), "got": false, "ph": 4.0})
    storms.clear()
    storms.append({"p": Vector2(W * 0.8, H * 0.24), "r": 68.0 * S, "ph": 1.0})
    storms.append({"p": Vector2(W * 0.16, H * 0.34), "r": 60.0 * S, "ph": 3.0})
    orbs.clear()
    orbs.append({"p": Vector2(W * 0.52, H * 0.68), "got": false})

func _draw_cloud_shape(c: Vector2, w: float, alpha: float, tint: Color) -> void:
    var colr := Color(tint, alpha)
    draw_circle(c + Vector2(-w * 0.32, w * 0.06), w * 0.3, colr)
    draw_circle(c + Vector2(0, -w * 0.14), w * 0.4, colr)
    draw_circle(c + Vector2(w * 0.34, w * 0.05), w * 0.31, colr)
    rr(Rect2(c + Vector2(-w * 0.58, -w * 0.02), Vector2(w * 1.16, w * 0.34)), colr, w * 0.17)

func _draw_star(p: Vector2, r: float, ph: float) -> void:
    var bob: float = sin(time * 3.0 + ph) * r * 0.16
    var c: Vector2 = p + Vector2(0, bob)
    draw_circle(c, r * 1.5, Color(1, 0.85, 0.35, 0.22))
    var pts := PackedVector2Array()
    for i in 10:
        var a: float = -PI / 2.0 + float(i) * PI / 5.0 + sin(time * 2.0 + ph) * 0.14
        var rad: float = r if i % 2 == 0 else r * 0.46
        pts.append(c + Vector2(cos(a), sin(a)) * rad)
    draw_colored_polygon(pts, Color("#ffd60a"))

func _draw_storm(p: Vector2, r: float, ph: float) -> void:
    _draw_cloud_shape(p, r * 1.7, 0.96, Color("#45506b"))
    _draw_cloud_shape(p + Vector2(-r * 0.2, -r * 0.28), r * 1.25, 0.96, Color("#55637f"))
    var flash: bool = fmod(time * 1.4 + ph, 1.0) < 0.16
    var bolt_col: Color = Color("#ffd60a") if flash else Color(1, 0.84, 0.2, 0.55)
    var bx: float = p.x + sin(ph) * r * 0.3
    draw_colored_polygon(PackedVector2Array([
        Vector2(bx + r * 0.12, p.y + r * 0.32), Vector2(bx - r * 0.2, p.y + r * 0.86),
        Vector2(bx + r * 0.02, p.y + r * 0.86), Vector2(bx - r * 0.24, p.y + r * 1.42),
        Vector2(bx + r * 0.34, p.y + r * 0.72), Vector2(bx + r * 0.1, p.y + r * 0.72)]), bolt_col)
    for i in 5:
        var rx: float = p.x - r * 0.7 + float(i) * r * 0.35
        var ry: float = p.y + r * 0.55 + fmod(time * 260.0 * S + float(i) * 31.0 * S, r * 0.9)
        draw_line(Vector2(rx, ry), Vector2(rx - 6.0 * S, ry + 20.0 * S), Color(0.75, 0.88, 1.0, 0.6), 3.5 * S)

func _draw_balloon(p: Vector2, r: float, burning: bool) -> void:
    var sway: float = clampf(vel.x / 1400.0, -0.16, 0.16)
    var env_c: Vector2 = p + Vector2(sway * r, 0)
    # envelope with vertical stripes (chord-clipped by ellipse rows)
    draw_circle(env_c, r, col("accent"))
    var stripe_cols: Array = [Color("#ffd166"), Color("#f7f3e8"), Color("#2ec4b6"), Color("#f7f3e8"), Color("#ffd166")]
    var fracs: Array = [-0.66, -0.34, 0.0, 0.34, 0.66]
    for i in fracs.size():
        var frac: float = float(fracs[i])
        var half: float = r * sqrt(maxf(0.0, 1.0 - frac * frac))
        draw_line(env_c + Vector2(frac * r, -half * 0.96), env_c + Vector2(frac * r * 0.5, r * 0.94), stripe_cols[i], r * 0.27)
    draw_arc(env_c, r, 0, TAU, 48, Color("#b02334"), r * 0.06)
    draw_circle(env_c + Vector2(-r * 0.38, -r * 0.42), r * 0.24, Color(1, 1, 1, 0.32))
    # mouth + ropes
    var mouth_y: float = env_c.y + r * 0.92
    draw_colored_polygon(PackedVector2Array([
        Vector2(env_c.x - r * 0.3, mouth_y), Vector2(env_c.x + r * 0.3, mouth_y),
        Vector2(p.x + r * 0.2, mouth_y + r * 0.3), Vector2(p.x - r * 0.2, mouth_y + r * 0.3)]), Color("#7a4a21"))
    var basket_top: float = mouth_y + r * 0.78
    for sgn in [-1.0, 1.0]:
        draw_line(Vector2(env_c.x + sgn * r * 0.26, mouth_y + r * 0.1),
            Vector2(p.x + sgn * r * 0.42, basket_top), Color("#5d4037"), r * 0.055)
    # burner flame
    if burning:
        var flick: float = 1.0 + 0.22 * sin(flame_t * 31.0)
        draw_colored_polygon(PackedVector2Array([
            Vector2(p.x - r * 0.17, basket_top), Vector2(p.x + r * 0.17, basket_top),
            Vector2(p.x, mouth_y + r * 0.16 - r * 0.2 * flick)]), Color("#ff8a3d"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(p.x - r * 0.09, basket_top), Vector2(p.x + r * 0.09, basket_top),
            Vector2(p.x, mouth_y + r * 0.34 - r * 0.14 * flick)]), Color("#ffd60a"))
    # pilot
    draw_circle(Vector2(p.x, basket_top - r * 0.1), r * 0.21, Color("#f2c49b"))
    draw_arc(Vector2(p.x, basket_top - r * 0.16), r * 0.22, PI, TAU, 18, col("accent"), r * 0.13)
    draw_circle(Vector2(p.x - r * 0.07, basket_top - r * 0.1), r * 0.035, Color("#263238"))
    draw_circle(Vector2(p.x + r * 0.07, basket_top - r * 0.1), r * 0.035, Color("#263238"))
    # basket
    var basket := Rect2(p.x - r * 0.46, basket_top, r * 0.92, r * 0.66)
    rr(basket, Color("#a06a33"), r * 0.1, Color("#7a4a21"), 3)
    for i in 3:
        var yy: float = basket_top + r * (0.18 + float(i) * 0.18)
        draw_line(Vector2(basket.position.x, yy), Vector2(basket.position.x + basket.size.x, yy), Color("#7a4a21"), r * 0.045)
    for i in 4:
        var xx: float = basket.position.x + basket.size.x * (0.2 + float(i) * 0.2)
        draw_line(Vector2(xx, basket_top), Vector2(xx, basket_top + basket.size.y), Color(0.48, 0.29, 0.13, 0.6), r * 0.04)
    # sandbags
    for sgn in [-1.0, 1.0]:
        draw_circle(Vector2(p.x + sgn * r * 0.52, basket_top + r * 0.3), r * 0.15, Color("#c9a86a"))

func draw_emblem(c: Vector2, r: float) -> void:
    _draw_cloud_shape(c + Vector2(-r * 0.66, r * 0.66), r * 0.6, 0.8, Color.WHITE)
    _draw_star(c + Vector2(r * 0.74, -r * 0.62), r * 0.2, 0.0)
    _draw_star(c + Vector2(-r * 0.78, -r * 0.4), r * 0.15, 2.0)
    _draw_balloon(c + Vector2(0, -r * 0.42), r * 0.58, true)

func game_draw() -> void:
    # dawn sun low + clouds
    draw_circle(Vector2(W * 0.82, H * 0.78), 64.0 * S, Color(1, 0.88, 0.45, 0.9))
    draw_circle(Vector2(W * 0.82, H * 0.78), 96.0 * S, Color(1, 0.88, 0.45, 0.2))
    for cloud in clouds:
        _draw_cloud_shape(Vector2(cloud["p"]), 92.0 * S * float(cloud["s"]), 0.5, Color.WHITE)
    for star in stars:
        _draw_star(Vector2(star["p"]), 24.0 * S, float(star["ph"]))
    for orb in orbs:
        var op: Vector2 = orb["p"]
        var pulse: float = 1.0 + 0.14 * sin(time * 4.2)
        draw_circle(op, 34.0 * S * pulse, Color(1, 0.62, 0.3, 0.3))
        draw_circle(op, 21.0 * S * pulse, Color("#ff9e57"))
        draw_colored_polygon(PackedVector2Array([
            op + Vector2(0, -26) * S, op + Vector2(13, 6) * S, op + Vector2(0, 18) * S, op + Vector2(-13, 6) * S]), Color("#ffd60a"))
    for storm in storms:
        _draw_storm(Vector2(storm["p"]), float(storm["r"]), float(storm["ph"]))
    # rolling fields at the bottom
    var gy: float = bottom_y() + 10.0 * S
    draw_circle(Vector2(W * 0.18, gy + 150.0 * S), 270.0 * S, Color("#5da361"))
    draw_circle(Vector2(W * 0.85, gy + 170.0 * S), 300.0 * S, Color("#4e8a52"))
    for i in 6:
        var tx: float = margin() + 40.0 * S + float(i) * (W - 2.0 * margin() - 80.0 * S) / 5.0
        var ty: float = gy - 34.0 * S - float(i % 2) * 16.0 * S
        draw_line(Vector2(tx, ty + 30.0 * S), Vector2(tx, ty), Color("#6d4c2f"), 7.0 * S)
        draw_circle(Vector2(tx, ty - 16.0 * S), 24.0 * S, Color("#2e7d46"))
    # balloon
    var burning_now: bool = (burner or Input.is_key_pressed(KEY_SPACE)) and fuel > 0.0 and state == State.PLAY
    if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
        _draw_balloon(balloon, 74.0 * S, burning_now)
    # HUD
    hud("SCORE  " + str(score), "JOURNEY  " + str(level))
    var hearts_txt: String = ""
    for i in maxi(hearts, 0):
        hearts_txt += "♥ "
    chip(Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 48.0 * S),
        hearts_txt + " ★" + str(stars_got), 23.0)
    # fuel bar (right of hearts chip)
    var fw: float = W - margin() - 252.0 * S - (margin() + 316.0 * S)
    var fx: float = margin() + 316.0 * S
    var fy: float = top_y() + 66.0 * S
    rr(Rect2(fx, fy, fw + 252.0 * S - 16.0 * S, 48.0 * S), Color(0, 0, 0, 0.32), 24.0 * S, Color(1, 1, 1, 0.25), 1)
    text_left("FUEL", Vector2(fx + 18.0 * S, fy + 24.0 * S), 21.0 * S, Color.WHITE)
    var bar_x: float = fx + 86.0 * S
    var bar_w: float = fw + 252.0 * S - 16.0 * S - 104.0 * S
    rr(Rect2(bar_x, fy + 13.0 * S, bar_w, 22.0 * S), Color(0, 0, 0, 0.5), 11.0 * S)
    var frac: float = clampf(fuel / 100.0, 0.0, 1.0)
    if frac > 0.01:
        var fuel_col: Color = Color("#ff9e57") if frac > 0.28 else Color("#ff5252")
        rr(Rect2(bar_x, fy + 13.0 * S, bar_w * frac, 22.0 * S), fuel_col, 11.0 * S)
    # journey progress bar above the fields
    var pw: float = W - 2.0 * margin()
    var py: float = bottom_y() - 52.0 * S
    rr(Rect2(margin(), py, pw, 34.0 * S), Color(0, 0, 0, 0.35), 17.0 * S, Color(1, 1, 1, 0.25), 1)
    var pfrac: float = clampf(distance / goal_dist, 0.0, 1.0)
    if pfrac > 0.01:
        rr(Rect2(margin() + 4.0 * S, py + 4.0 * S, (pw - 8.0 * S) * pfrac, 26.0 * S), col("accent2"), 13.0 * S)
    text_center(str(int(distance)) + "m / " + str(int(goal_dist)) + "m  🏁", Vector2(W / 2.0, py + 19.0 * S), 22.0 * S, Color(0, 0, 0, 0.8), pw)
    text_center(str(int(distance)) + "m / " + str(int(goal_dist)) + "m  🏁", Vector2(W / 2.0, py + 17.0 * S), 22.0 * S, Color.WHITE, pw)
