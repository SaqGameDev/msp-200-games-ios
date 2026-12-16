extends "res://scripts/framework.gd"
# Kite Festival Sky — drag-steer a kite through rings on gusty winds, dodge birds.

var kite := Vector2.ZERO
var kite_vel := Vector2.ZERO
var target := Vector2.ZERO
var steering: bool = false
var hearts: int = 3
var invuln: float = 0.0
var rings: Array = [] # {p, r, done, passed}
var birds: Array = [] # {p, vx, ph}
var clouds: Array = [] # {p, s}
var ring_timer: float = 0.0
var bird_timer: float = 0.0
var rings_got: int = 0
var rings_goal: int = 10
var combo: int = 0
var wind: float = 0.0
var wind_next: float = 0.0
var wind_timer: float = 0.0
var scroll: float = 0.0
var tail_t: float = 0.0

func config() -> Dictionary:
    return {
        "title": "Kite Festival Sky",
        "tagline": "Thread the golden rings. Mind the gusts and the birds!",
        "howto": "Drag anywhere and your kite swoops after your finger. Fly through the golden rings streaming down the sky: dead-centre passes are PERFECT and build your combo.\n\nWatch the wind arrow: it flashes the next gust before it blows, and gusts shove your kite sideways. Dodge the flapping birds or lose a heart. Thread the ring quota to win the festival!",
        "seed": 19696, "sfx_base": 659.3,
        "music_notes": [659.3, 784.0, 880.0, 784.0, 1046.5, 880.0, 784.0, 659.3],
        "palette": {"bg_top": Color("#2f80ed"), "bg_bottom": Color("#a8e6ff"), "accent": Color("#ff5964"), "accent2": Color("#ffd166"), "panel": Color("#1d5a99")},
        "over_demo": "The birds won that round! Watch the flashing wind arrow.",
    }

func _ring_radius() -> float:
    return maxf(58.0, 86.0 - float(level) * 6.0) * S

func _scroll_speed() -> float:
    return (215.0 + float(level) * 38.0) * S

func game_start() -> void:
    hearts = 3
    invuln = 0.0
    rings.clear()
    birds.clear()
    clouds.clear()
    rings_got = 0
    rings_goal = 8 + level * 2
    combo = 0
    ring_timer = 0.7
    bird_timer = 2.6
    wind = 0.0
    wind_next = _roll_wind()
    wind_timer = 4.5
    kite = Vector2(W * 0.5, H * 0.58)
    target = kite
    kite_vel = Vector2.ZERO
    steering = false
    for i in 7:
        clouds.append({"p": Vector2(rng.randf() * W, rng.randf() * H * 0.8), "s": rng.randf_range(0.6, 1.25)})
    set_hint("Drag to steer • Thread rings dead-centre for PERFECT!")

func _roll_wind() -> float:
    if rng.randf() < 0.28:
        return 0.0
    var strength: float = (190.0 + float(level) * 75.0) * S
    return strength * rng.randf_range(0.55, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)

func game_press(pos: Vector2) -> void:
    steering = true
    target = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
    steering = true
    target = pos

func game_release(_pos: Vector2) -> void:
    steering = false

func game_key(keycode: int, pressed: bool) -> void:
    if pressed:
        steering = true
        match keycode:
            KEY_LEFT, KEY_A: target.x -= 130.0 * S
            KEY_RIGHT, KEY_D: target.x += 130.0 * S
            KEY_UP, KEY_W: target.y -= 130.0 * S
            KEY_DOWN, KEY_S: target.y += 130.0 * S

func _spawn_ring() -> void:
    var r: float = _ring_radius()
    var x: float = rng.randf_range(margin() + r, W - margin() - r)
    rings.append({"p": Vector2(x, top_y() - r), "r": r, "done": false, "passed": false})

func _spawn_bird() -> void:
    var from_left: bool = rng.randf() < 0.5
    var speed: float = rng.randf_range(150.0, 215.0) * S * (1.0 + float(level) * 0.09)
    birds.append({
        "p": Vector2(-50.0 * S if from_left else W + 50.0 * S, rng.randf_range(H * 0.22, H * 0.72)),
        "vx": speed if from_left else -speed,
        "ph": rng.randf_range(0.0, TAU)})

func _hurt() -> void:
    if invuln > 0.0:
        return
    hearts -= 1
    combo = 0
    invuln = 1.8
    add_shake(9.0)
    play_sfx("hit", 1.2)
    burst(kite, Color("#ff8fab"), 18, 240.0)
    if hearts <= 0:
        finish_game(false, "A bird tangled your string! You threaded " + str(rings_got) + " of " + str(rings_goal) + " rings.")
    else:
        floater(kite + Vector2(0, -70.0 * S), "SQUAWK! ♥ " + str(hearts), Color.WHITE)

func game_update(delta: float) -> void:
    invuln = maxf(0.0, invuln - delta)
    tail_t += delta
    scroll += _scroll_speed() * delta
    # wind gust cycle with forecast
    wind_timer -= delta
    if wind_timer <= 0.0:
        wind = wind_next
        wind_next = _roll_wind()
        wind_timer = rng.randf_range(4.0, 6.0)
        if absf(wind) > 60.0 * S:
            play_sfx("splash", 0.55)
    # keyboard steering nudges target
    var kx: float = 0.0
    var ky: float = 0.0
    if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): kx -= 1.0
    if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): kx += 1.0
    if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): ky -= 1.0
    if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): ky += 1.0
    if kx != 0.0 or ky != 0.0:
        steering = true
        target += Vector2(kx, ky) * 520.0 * S * delta
    target.x = clampf(target.x, 56.0 * S, W - 56.0 * S)
    target.y = clampf(target.y, top_y() + 150.0 * S, bottom_y() - 150.0 * S)
    # kite springs after the finger, wind shoves it sideways
    var accel: Vector2 = (target - kite) * 9.0 - kite_vel * 3.4
    accel.x += wind * 2.1
    kite_vel += accel * delta
    kite_vel = kite_vel.limit_length(760.0 * S)
    kite += kite_vel * delta
    kite.x = clampf(kite.x, 44.0 * S, W - 44.0 * S)
    kite.y = clampf(kite.y, top_y() + 140.0 * S, bottom_y() - 140.0 * S)
    # spawns
    ring_timer -= delta
    if ring_timer <= 0.0:
        _spawn_ring()
        ring_timer = clampf(2.15 - float(level) * 0.14, 1.25, 2.15)
    bird_timer -= delta
    if bird_timer <= 0.0:
        _spawn_bird()
        bird_timer = clampf(rng.randf_range(2.6, 4.2) - float(level) * 0.28, 1.5, 4.2)
    # rings stream down; judge when centre crosses the kite
    for ring in rings:
        var prev_y: float = Vector2(ring["p"]).y
        ring["p"] = Vector2(ring["p"]) + Vector2(0, _scroll_speed() * delta)
        var rp: Vector2 = ring["p"]
        if not bool(ring["passed"]) and prev_y < kite.y and rp.y >= kite.y:
            ring["passed"] = true
            var dx: float = absf(kite.x - rp.x)
            var rr2: float = float(ring["r"])
            if dx < rr2 * 0.92:
                ring["done"] = true
                rings_got += 1
                combo += 1
                var perfect: bool = dx < rr2 * 0.34
                var pts: int = (60 if perfect else 30) + mini(combo, 8) * 5
                add_score(pts)
                play_sfx("match" if perfect else "coin", 1.0 + mini(combo, 8) * 0.05)
                burst(rp, col("accent2"), 20 if perfect else 12, 260.0)
                floater(rp + Vector2(0, -rr2 - 18.0 * S), ("PERFECT +" if perfect else "RING +") + str(pts), col("accent2"))
                if rings_got >= rings_goal:
                    var bonus: int = 150 + hearts * 60
                    add_score(bonus)
                    if level >= 5:
                        finish_game(true, "Five festivals threaded! The whole sky is yours, champion kite flyer.", "Festival Champion!")
                    else:
                        finish_game(true, "Quota threaded! +" + str(bonus) + " bonus. Faster sky and cheekier gusts next festival...", "Festival Won!")
                    return
            else:
                if combo >= 3:
                    floater(rp + Vector2(0, -float(ring["r"]) - 14.0 * S), "MISS", Color(1, 1, 1, 0.85))
                combo = 0
                play_sfx("pop", 0.7)
    rings = rings.filter(func(ring): return Vector2(ring["p"]).y < H + 140.0 * S)
    # birds
    for bird in birds:
        var bp: Vector2 = bird["p"]
        bp.x += float(bird["vx"]) * delta
        bp.y += sin(time * 3.1 + float(bird["ph"])) * 46.0 * S * delta + _scroll_speed() * 0.22 * delta
        bird["p"] = bp
        if kite.distance_to(bp) < 52.0 * S:
            _hurt()
            if state != State.PLAY:
                return
    birds = birds.filter(func(bird): return Vector2(bird["p"]).x > -90.0 * S and Vector2(bird["p"]).x < W + 90.0 * S and Vector2(bird["p"]).y < H + 80.0 * S)
    for cloud in clouds:
        var cp: Vector2 = cloud["p"]
        cp.y += _scroll_speed() * 0.42 * delta
        cp.x += wind * 0.16 * delta
        if cp.y > H + 70.0 * S:
            cp = Vector2(rng.randf() * W, -70.0 * S)
        cloud["p"] = cp

func setup_demo() -> void:
    level = 2
    game_start()
    score = 420
    hearts = 5
    invuln = 8.0
    rings_got = 5
    combo = 4
    kite = Vector2(W * 0.46, H * 0.52)
    target = kite + Vector2(90.0 * S, -40.0 * S)
    kite_vel = Vector2(160.0 * S, -60.0 * S)
    wind = 240.0 * S
    wind_next = -280.0 * S
    wind_timer = 1.1
    rings.clear()
    rings.append({"p": Vector2(W * 0.5, H * 0.3), "r": _ring_radius(), "done": false, "passed": false})
    rings.append({"p": Vector2(W * 0.3, H * 0.08), "r": _ring_radius(), "done": false, "passed": false})
    rings.append({"p": Vector2(W * 0.68, H * 0.72), "r": _ring_radius(), "done": true, "passed": true})
    birds.clear()
    birds.append({"p": Vector2(W * 0.78, H * 0.4), "vx": -190.0 * S, "ph": 1.2})
    birds.append({"p": Vector2(W * 0.16, H * 0.66), "vx": 170.0 * S, "ph": 3.4})

func _draw_cloud_shape(c: Vector2, w: float, alpha: float) -> void:
    var colr := Color(1, 1, 1, alpha)
    draw_circle(c + Vector2(-w * 0.32, w * 0.06), w * 0.3, colr)
    draw_circle(c + Vector2(0, -w * 0.14), w * 0.4, colr)
    draw_circle(c + Vector2(w * 0.34, w * 0.05), w * 0.31, colr)
    rr(Rect2(c + Vector2(-w * 0.58, -w * 0.02), Vector2(w * 1.16, w * 0.34)), colr, w * 0.17)

func _draw_kite(p: Vector2, r: float, tilt: float) -> void:
    var top: Vector2 = p + Vector2(0, -r * 1.05).rotated(tilt)
    var right: Vector2 = p + Vector2(r * 0.82, r * 0.05).rotated(tilt)
    var bottom: Vector2 = p + Vector2(0, r * 1.2).rotated(tilt)
    var left: Vector2 = p + Vector2(-r * 0.82, r * 0.05).rotated(tilt)
    draw_colored_polygon(PackedVector2Array([top, right, p]), Color("#ff5964"))
    draw_colored_polygon(PackedVector2Array([top, left, p]), Color("#ffd166"))
    draw_colored_polygon(PackedVector2Array([bottom, right, p]), Color("#2ec4b6"))
    draw_colored_polygon(PackedVector2Array([bottom, left, p]), Color("#ff8fab"))
    draw_line(top, bottom, Color(1, 1, 1, 0.85), r * 0.07)
    draw_line(left, right, Color(1, 1, 1, 0.85), r * 0.07)
    draw_circle(p, r * 0.17, Color.WHITE)
    draw_circle(p, r * 0.09, Color("#ff5964"))
    # fluttering bow tail
    var prev: Vector2 = bottom
    var bow_cols: Array = [Color("#ff5964"), Color("#ffd166"), Color("#2ec4b6"), Color("#ff8fab")]
    for i in 6:
        var t: float = float(i + 1) / 6.0
        var seg: Vector2 = bottom + Vector2(sin(tail_t * 5.0 - t * 4.2) * r * 0.5 * t - kite_vel.x * 0.06 * t, t * r * 1.7)
        draw_line(prev, seg, Color(1, 1, 1, 0.9), r * 0.06)
        if i % 2 == 0:
            var bc: Color = bow_cols[(i / 2) % 4]
            draw_colored_polygon(PackedVector2Array([seg, seg + Vector2(-r * 0.3, -r * 0.16), seg + Vector2(-r * 0.3, r * 0.16)]), bc)
            draw_colored_polygon(PackedVector2Array([seg, seg + Vector2(r * 0.3, -r * 0.16), seg + Vector2(r * 0.3, r * 0.16)]), bc)
        prev = seg

func _draw_bird(p: Vector2, vx: float, ph: float) -> void:
    var dir: float = signf(vx) if vx != 0.0 else 1.0
    var flap: float = sin(time * 11.0 + ph) * 20.0 * S
    draw_colored_polygon(PackedVector2Array([
        p + Vector2(-dir * 6.0, -4.0) * S,
        p + Vector2(-dir * 44.0, -30.0) * S + Vector2(0, -flap),
        p + Vector2(dir * 16.0, -2.0) * S]), Color("#546e7a"))
    draw_circle(p, 21.0 * S, Color("#37474f"))
    draw_circle(p + Vector2(dir * 14.0, -8.0) * S, 13.0 * S, Color("#455a64"))
    draw_colored_polygon(PackedVector2Array([
        p + Vector2(dir * 24.0, -10.0) * S, p + Vector2(dir * 42.0, -4.0) * S,
        p + Vector2(dir * 24.0, 1.0) * S]), Color("#ffb300"))
    draw_circle(p + Vector2(dir * 17.0, -11.0) * S, 4.2 * S, Color.WHITE)
    draw_circle(p + Vector2(dir * 18.0, -11.0) * S, 2.2 * S, Color("#10222e"))
    draw_colored_polygon(PackedVector2Array([
        p + Vector2(-dir * 18.0, -2.0) * S, p + Vector2(-dir * 44.0, -12.0) * S,
        p + Vector2(-dir * 40.0, 8.0) * S]), Color("#263238"))

func draw_emblem(c: Vector2, r: float) -> void:
    draw_arc(c + Vector2(r * 0.42, -r * 0.3), r * 0.42, 0, TAU, 40, col("accent2"), r * 0.13)
    _draw_cloud_shape(c + Vector2(-r * 0.62, r * 0.62), r * 0.55, 0.85)
    _draw_kite(c + Vector2(-r * 0.22, -r * 0.34), r * 0.52, 0.18)
    _draw_bird(c + Vector2(r * 0.72, r * 0.42), -1.0, 0.0)

func game_draw() -> void:
    # sun + clouds
    draw_circle(Vector2(W - 104.0 * S, 150.0 * S), 46.0 * S, Color(1, 0.9, 0.5, 0.95))
    draw_circle(Vector2(W - 104.0 * S, 150.0 * S), 70.0 * S, Color(1, 0.9, 0.5, 0.22))
    for cloud in clouds:
        _draw_cloud_shape(Vector2(cloud["p"]), 86.0 * S * float(cloud["s"]), 0.6)
    # wind streaks
    if absf(wind) > 40.0 * S:
        var dir: float = signf(wind)
        for i in 12:
            var sx: float = fmod(float(i) * 173.0 * S + time * absf(wind) * 1.7 * dir, W + 240.0 * S) - 120.0 * S
            var sy: float = 170.0 * S + fmod(float(i) * 113.0 * S, H - 380.0 * S)
            var ln: float = (42.0 + absf(wind) * 0.13) * S
            draw_line(Vector2(sx, sy), Vector2(sx + dir * ln, sy), Color(1, 1, 1, 0.5), 4.0 * S)
    # rings
    for ring in rings:
        var rp: Vector2 = ring["p"]
        var rr2: float = float(ring["r"])
        var done: bool = bool(ring["done"])
        var passed: bool = bool(ring["passed"])
        var ring_col: Color = Color("#69f0ae") if done else (Color(1, 1, 1, 0.35) if passed else col("accent2"))
        draw_arc(rp, rr2, 0, TAU, 48, Color(ring_col, 0.28), rr2 * 0.3)
        draw_arc(rp, rr2, 0, TAU, 48, ring_col, rr2 * 0.16)
        draw_arc(rp, rr2 * 0.34, 0, TAU, 32, Color(1, 1, 1, 0.5 if not passed else 0.15), 3.0 * S)
        if not passed:
            for i in 4:
                var a: float = time * 1.8 + float(i) * PI / 2.0
                draw_circle(rp + Vector2(cos(a), sin(a)) * rr2, 7.0 * S, Color.WHITE)
    # birds
    for bird in birds:
        _draw_bird(Vector2(bird["p"]), float(bird["vx"]), float(bird["ph"]))
    # string from spool to kite (sagging curve)
    var spool := Vector2(W * 0.5, bottom_y() - 44.0 * S)
    var prev: Vector2 = spool
    for i in 18:
        var t: float = float(i + 1) / 18.0
        var pt: Vector2 = spool.lerp(kite, t) + Vector2(sin(t * PI) * wind * 0.14, sin(t * PI) * 26.0 * S)
        draw_line(prev, pt, Color(1, 1, 1, 0.75), 2.6 * S)
        prev = pt
    # kite
    if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
        var tilt: float = clampf(kite_vel.x / 900.0, -0.45, 0.45)
        _draw_kite(kite, 52.0 * S, tilt)
    # festival ground: hill, crowd, bunting, spool
    var gy: float = bottom_y() - 6.0 * S
    draw_circle(Vector2(W * 0.22, gy + 130.0 * S), 240.0 * S, Color("#57a85c"))
    draw_circle(Vector2(W * 0.82, gy + 150.0 * S), 260.0 * S, Color("#4e9a54"))
    var flag_cols: Array = [Color("#ff5964"), Color("#ffd166"), Color("#2ec4b6"), Color("#ff8fab")]
    for side in [-1.0, 1.0]:
        var anchor := Vector2(W * 0.5 + side * W * 0.48, gy - 128.0 * S)
        var prev2: Vector2 = anchor
        for i in 10:
            var t2: float = float(i + 1) / 10.0
            var pt2: Vector2 = anchor.lerp(spool + Vector2(0, -86.0 * S), t2) + Vector2(0, sin(t2 * PI) * 34.0 * S)
            draw_line(prev2, pt2, Color(1, 1, 1, 0.8), 2.6 * S)
            if i < 9:
                var fc: Color = flag_cols[i % 4]
                draw_colored_polygon(PackedVector2Array([pt2 + Vector2(-11, 0) * S, pt2 + Vector2(11, 0) * S, pt2 + Vector2(0, 24) * S]), fc)
            prev2 = pt2
    var skins: Array = [Color("#f2c49b"), Color("#c68642"), Color("#8d5524")]
    for i in 9:
        var hx0: float = margin() + 26.0 * S + float(i) * (W - 2.0 * margin() - 52.0 * S) / 8.0
        var hy0: float = gy - 16.0 * S - float(i % 3) * 7.0 * S
        draw_circle(Vector2(hx0, hy0), 15.0 * S, skins[i % 3])
        draw_arc(Vector2(hx0, hy0 - 3.0 * S), 15.0 * S, PI, TAU, 16, flag_cols[i % 4], 9.0 * S)
    draw_circle(spool, 21.0 * S, Color("#8a5a2b"))
    draw_circle(spool, 12.0 * S, col("accent"))
    # HUD
    hud("SCORE  " + str(score), "FESTIVAL  " + str(level))
    var hearts_txt: String = ""
    for i in maxi(hearts, 0):
        hearts_txt += "♥ "
    chip(Rect2(margin(), top_y() + 66.0 * S, 316.0 * S, 48.0 * S),
        hearts_txt + " RINGS " + str(rings_got) + "/" + str(rings_goal) + ("  x" + str(combo) if combo >= 2 else ""), 23.0)
    _draw_wind_chip()

func _draw_wind_chip() -> void:
    var forecasting: bool = wind_timer < 1.6
    var shown: float = wind_next if forecasting else wind
    var rect := Rect2(W - margin() - 252.0 * S, top_y() + 66.0 * S, 252.0 * S, 48.0 * S)
    chip(rect, "", 23.0)
    var cy: float = rect.get_center().y
    text_left("NEXT" if forecasting else "WIND", Vector2(rect.position.x + 16.0 * S, cy), 21.0 * S, Color(1, 1, 1, 0.92))
    if absf(shown) < 40.0 * S:
        text_center("CALM", Vector2(rect.position.x + 168.0 * S, cy), 23.0 * S, Color("#bfeaff"), 150.0 * S)
    else:
        var dir: float = signf(shown)
        var colr: Color = Color("#ff8c42") if forecasting and fmod(time * 6.0, 1.0) < 0.6 else Color.WHITE
        var ax: float = rect.position.x + 118.0 * S
        var ln: float = (58.0 if absf(shown) > 300.0 * S else 40.0) * S
        draw_line(Vector2(ax, cy), Vector2(ax + dir * ln, cy), colr, 7.0 * S)
        draw_colored_polygon(PackedVector2Array([
            Vector2(ax + dir * (ln + 18.0 * S), cy),
            Vector2(ax + dir * ln, cy - 12.0 * S),
            Vector2(ax + dir * ln, cy + 12.0 * S)]), colr)
