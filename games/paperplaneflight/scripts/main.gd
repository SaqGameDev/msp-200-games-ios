extends "res://scripts/framework.gd"
# Paper Plane Flight — drag-flick launches, glide physics, thermals and loops.

var phase: String = "aim" # aim | fly
var plane := Vector2.ZERO
var vel := Vector2.ZERO
var cam_x: float = 0.0
var throws_left: int = 3
var total_dist: float = 0.0
var goal_dist: float = 420.0
var best_throw: float = 0.0
var drag_start := Vector2.ZERO
var drag_now := Vector2.ZERO
var dragging: bool = false
var holding: bool = false
var thermals: Array = [] # {x, w, top}
var loops: Array = [] # {p, r, got}
var stars: Array = [] # {p, got}
var trail: Array = []
var flight_t: float = 0.0
var headwind: float = 0.0
var landed_msg_t: float = 0.0
var last_throw: float = 0.0

const PX_PER_M: float = 9.0
const LAUNCH_X: float = 150.0

func config() -> Dictionary:
    return {
        "title": "Paper Plane Flight",
        "tagline": "Flick it, loop it, ride the thermals for distance!",
        "howto": "Drag and flick to launch: pull in the direction you want to throw, further for more power, then release. In flight, HOLD to pitch up and trade speed for height — dive to gain speed back.\n\nRide the shimmering thermal columns for free lift, thread golden loops for a boost, and grab stars. Three throws to beat the distance goal!",
        "seed": 19898, "sfx_base": 587.3,
        "music_notes": [587.3, 659.3, 784.0, 659.3, 880.0, 784.0, 659.3, 587.3],
        "palette": {"bg_top": Color("#4aa3df"), "bg_bottom": Color("#d6f0ff"), "accent": Color("#ff8c42"), "accent2": Color("#2ec4b6"), "panel": Color("#2b6ea3")},
        "over_demo": "Short of the goal! Flick harder and hunt the thermals.",
    }

func _ground_y() -> float:
    return H - 86.0 * S

func _launch_pos() -> Vector2:
    return Vector2(LAUNCH_X * S, _ground_y() - 150.0 * S)

func _build_course() -> void:
    thermals.clear()
    loops.clear()
    stars.clear()
    var r := RandomNumberGenerator.new()
    r.seed = 19898 + level * 777
    var x: float = 700.0
    while x < 5200.0:
        thermals.append({"x": x * S, "w": r.randf_range(95.0, 130.0) * S, "top": r.randf_range(120.0, 210.0) * S})
        x += r.randf_range(620.0, 900.0)
    x = 560.0
    while x < 5200.0:
        loops.append({"p": Vector2(x * S, r.randf_range(150.0, 330.0) * S), "r": 62.0 * S, "got": false})
        x += r.randf_range(700.0, 1050.0)
    x = 420.0
    while x < 5200.0:
        var sy: float = r.randf_range(140.0, 380.0) * S
        for i in 3:
            stars.append({"p": Vector2((x + float(i) * 74.0) * S, sy - sin(float(i) / 2.0 * PI) * 34.0 * S), "got": false})
        x += r.randf_range(560.0, 860.0)

func game_start() -> void:
    phase = "aim"
    throws_left = 3
    total_dist = 0.0
    best_throw = 0.0
    last_throw = 0.0
    goal_dist = 340.0 + float(level) * 130.0
    headwind = float(maxi(level - 1, 0)) * 26.0 * S
    _build_course()
    plane = _launch_pos()
    vel = Vector2.ZERO
    cam_x = 0.0
    dragging = false
    holding = false
    trail.clear()
    flight_t = 0.0
    landed_msg_t = 0.0
    set_hint("Drag & flick to launch • HOLD in flight to pitch up!")

func _reset_for_throw() -> void:
    phase = "aim"
    plane = _launch_pos()
    vel = Vector2.ZERO
    cam_x = 0.0
    dragging = false
    holding = false
    trail.clear()
    flight_t = 0.0
    for loop in loops:
        loop["got"] = false
    for star in stars:
        star["got"] = false

func _launch_velocity() -> Vector2:
    var drag: Vector2 = drag_now - drag_start
    var v: Vector2 = drag * 3.4
    v.x = clampf(v.x, 180.0 * S, 980.0 * S)
    v.y = clampf(v.y, -760.0 * S, 320.0 * S)
    return v

func game_press(pos: Vector2) -> void:
    if phase == "aim":
        dragging = true
        drag_start = pos
        drag_now = pos
    else:
        holding = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
    if phase == "aim" and dragging:
        drag_now = pos

func game_release(_pos: Vector2) -> void:
    if phase == "aim" and dragging:
        dragging = false
        var drag: Vector2 = drag_now - drag_start
        if drag.length() < 46.0 * S or drag.x < 20.0 * S:
            floater(plane + Vector2(120.0 * S, -80.0 * S), "Flick rightwards, harder!", Color.WHITE)
            play_sfx("pop", 0.8)
            return
        vel = _launch_velocity()
        phase = "fly"
        throws_left -= 1
        flight_t = 0.0
        play_sfx("shoot", 0.8)
        burst(plane, Color(1, 1, 1, 0.85), 12, 170.0)
    else:
        holding = false

func game_key(keycode: int, pressed: bool) -> void:
    if phase == "fly" and (keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W):
        holding = pressed
    elif phase == "aim" and pressed and keycode == KEY_SPACE:
        drag_start = plane
        drag_now = plane + Vector2(240.0 * S, -150.0 * S)
        dragging = true
        game_release(drag_now)

func _land() -> void:
    var dist_m: float = maxf(0.0, (plane.x - LAUNCH_X * S) / (PX_PER_M * S))
    last_throw = dist_m
    total_dist += dist_m
    best_throw = maxf(best_throw, dist_m)
    add_score(int(dist_m))
    play_sfx("splash", 0.9)
    burst(plane, Color("#a8dd8f"), 16, 200.0)
    floater(plane + Vector2(0, -70.0 * S), str(int(dist_m)) + "m  +" + str(int(dist_m)), Color.WHITE)
    if total_dist >= goal_dist:
        var bonus: int = 150 + throws_left * 80
        add_score(bonus)
        if level >= 5:
            finish_game(true, "Five goals smashed, best throw " + str(int(best_throw)) + "m. Paper plane legend!", "Distance Champion!")
        else:
            finish_game(true, "Goal beaten with " + str(int(total_dist)) + "m! +" + str(bonus) + " bonus. Further next time...", "Goal Beaten!")
        return
    if throws_left <= 0:
        finish_game(false, "You flew " + str(int(total_dist)) + "m of " + str(int(goal_dist)) + "m. Hunt thermals and loops for free distance!")
        return
    landed_msg_t = 1.6
    phase = "landed"

func game_update(delta: float) -> void:
    if phase == "landed":
        landed_msg_t -= delta
        if landed_msg_t <= 0.0:
            _reset_for_throw()
            set_hint(str(throws_left) + " throw(s) left • " + str(int(goal_dist - total_dist)) + "m to go!")
        return
    if phase != "fly":
        plane = _launch_pos() + Vector2(0, sin(time * 2.2) * 5.0 * S)
        return
    flight_t += delta
    var pitch_up: bool = holding or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP)
    var speed: float = vel.length()
    # glide model: gravity, lift from speed, drag; pitch trades speed/height
    vel.y += 520.0 * S * delta
    var lift: float = clampf(speed * 0.62, 0.0, 560.0 * S)
    vel.y -= lift * delta * (1.18 if pitch_up else 0.92)
    if pitch_up:
        vel.x -= 210.0 * S * delta
        vel.y -= 150.0 * S * delta
    var drag_k: float = 0.16 + (0.1 if pitch_up else 0.0)
    vel *= maxf(0.0, 1.0 - drag_k * delta)
    vel.x -= headwind * delta
    # thermals: rising air columns
    for th in thermals:
        var tx: float = float(th["x"])
        if absf(plane.x - tx) < float(th["w"]) * 0.5 and plane.y > float(th["top"]) and plane.y < _ground_y():
            vel.y -= 880.0 * S * delta
            vel.x += 60.0 * S * delta
            if rng.randf() < delta * 16.0:
                burst(plane + Vector2(rng.randf_range(-30.0, 30.0) * S, 26.0 * S), Color(0.55, 0.95, 0.9, 0.8), 1, 80.0)
    plane += vel * delta
    plane.y = maxf(plane.y, 92.0 * S)
    trail.append(plane)
    if trail.size() > 46:
        trail.pop_front()
    # loops: thread for boost
    for loop in loops:
        if not bool(loop["got"]) and plane.distance_to(Vector2(loop["p"])) < float(loop["r"]) * 0.92:
            loop["got"] = true
            add_score(50)
            vel.x += 260.0 * S
            vel.y -= 190.0 * S
            play_sfx("match", 1.15)
            burst(Vector2(loop["p"]), Color("#ffb703"), 22, 300.0)
            floater(Vector2(loop["p"]) + Vector2(0, -84.0 * S), "LOOP BOOST +50", col("accent"))
    for star in stars:
        if not bool(star["got"]) and plane.distance_to(Vector2(star["p"])) < 46.0 * S:
            star["got"] = true
            add_score(25)
            play_sfx("coin", 1.2)
            burst(Vector2(star["p"]), Color("#ffd60a"), 10, 160.0)
    cam_x = maxf(0.0, lerpf(cam_x, plane.x - W * 0.34, 1.0 - exp(-5.0 * delta)))
    if plane.y >= _ground_y() - 8.0 * S and vel.y > 0.0:
        plane.y = _ground_y() - 8.0 * S
        _land()
    elif vel.x < 30.0 * S and plane.y > _ground_y() - 60.0 * S:
        _land()

func setup_demo() -> void:
    level = 2
    game_start()
    score = 460
    phase = "fly"
    throws_left = 1
    total_dist = 310.0
    best_throw = 168.0
    plane = Vector2(1150.0 * S, 250.0 * S)
    vel = Vector2(560.0 * S, -90.0 * S)
    holding = true
    cam_x = maxf(0.0, plane.x - W * 0.34)
    for i in 18:
        trail.append(plane - Vector2(float(18 - i) * 26.0 * S, sin(float(i) * 0.5) * 14.0 * S))

func _draw_plane(p: Vector2, r: float, angle: float) -> void:
    var nose: Vector2 = p + Vector2(r * 1.25, 0).rotated(angle)
    var tail_top: Vector2 = p + Vector2(-r * 0.95, -r * 0.62).rotated(angle)
    var tail_bot: Vector2 = p + Vector2(-r * 0.62, r * 0.55).rotated(angle)
    var fold: Vector2 = p + Vector2(-r * 0.18, -r * 0.05).rotated(angle)
    draw_colored_polygon(PackedVector2Array([nose, tail_top, fold]), Color.WHITE)
    draw_colored_polygon(PackedVector2Array([nose, fold, tail_bot]), Color("#dbe9f5"))
    draw_colored_polygon(PackedVector2Array([fold, tail_bot, p + Vector2(-r * 0.95, r * 0.12).rotated(angle)]), Color("#b9d2e8"))
    draw_line(nose, fold, Color("#8fb6d9"), r * 0.06)
    draw_line(tail_top, fold, Color("#8fb6d9"), r * 0.05)
    draw_circle(p + Vector2(r * 0.42, -r * 0.16).rotated(angle), r * 0.09, col("accent"))

func _draw_cloud_shape(c: Vector2, w: float, alpha: float) -> void:
    var colr := Color(1, 1, 1, alpha)
    draw_circle(c + Vector2(-w * 0.32, w * 0.06), w * 0.3, colr)
    draw_circle(c + Vector2(0, -w * 0.14), w * 0.4, colr)
    draw_circle(c + Vector2(w * 0.34, w * 0.05), w * 0.31, colr)
    rr(Rect2(c + Vector2(-w * 0.58, -w * 0.02), Vector2(w * 1.16, w * 0.34)), colr, w * 0.17)

func draw_emblem(c: Vector2, r: float) -> void:
    draw_arc(c + Vector2(r * 0.44, -r * 0.34), r * 0.4, 0, TAU, 40, Color("#ffb703"), r * 0.12)
    _draw_cloud_shape(c + Vector2(-r * 0.6, r * 0.68), r * 0.58, 0.85)
    _draw_plane(c + Vector2(-r * 0.16, -r * 0.3), r * 0.62, -0.22)
    for i in 3:
        var yy: float = c.y + r * (0.18 + float(i) * 0.24)
        draw_line(Vector2(c.x - r * 1.02, yy), Vector2(c.x - r * 0.62, yy - r * 0.05), col("accent"), r * 0.08)

func game_draw() -> void:
    var off := Vector2(-cam_x, 0)
    var gy: float = _ground_y()
    draw_circle(Vector2(120.0 * S, 104.0 * S), 42.0 * S, Color(1, 0.9, 0.5, 0.95))
    draw_circle(Vector2(120.0 * S, 104.0 * S), 64.0 * S, Color(1, 0.9, 0.5, 0.2))
    var pr := RandomNumberGenerator.new()
    pr.seed = 4242
    for i in 8:
        var cx2: float = fmod(float(i) * 430.0 * S - cam_x * 0.35, W + 460.0 * S) - 230.0 * S
        _draw_cloud_shape(Vector2(cx2, (110.0 + pr.randf() * 150.0) * S), 96.0 * S, 0.6)
    # distant hills (parallax)
    for i in 6:
        var hx0: float = fmod(float(i) * 520.0 * S - cam_x * 0.5, W + 640.0 * S) - 320.0 * S
        draw_circle(Vector2(hx0, gy + 190.0 * S), 300.0 * S, Color(0.45, 0.75, 0.5, 0.55))
    # thermals
    for th in thermals:
        var tx: float = float(th["x"]) + off.x
        if tx < -180.0 * S or tx > W + 180.0 * S:
            continue
        var tw: float = float(th["w"])
        var top: float = float(th["top"])
        rr(Rect2(tx - tw * 0.5, top, tw, gy - top), Color(0.18, 0.78, 0.71, 0.13), tw * 0.4)
        for i in 5:
            var yy: float = gy - fmod(time * 130.0 * S + float(i) * 92.0 * S, gy - top)
            var ww: float = tw * (0.34 - 0.03 * float(i % 3))
            draw_arc(Vector2(tx, yy), ww, 0.15 * PI, 0.95 * PI, 24, Color(0.18, 0.78, 0.71, 0.75), 5.0 * S)
        text_center("THERMAL", Vector2(tx, top - 18.0 * S), 20.0 * S, Color(0.05, 0.45, 0.42, 0.9), 200.0 * S)
    # loops
    for loop in loops:
        var lp: Vector2 = Vector2(loop["p"]) + off
        if lp.x < -120.0 * S or lp.x > W + 120.0 * S:
            continue
        var got: bool = bool(loop["got"])
        var lc: Color = Color(0.42, 0.9, 0.68) if got else Color("#ffb703")
        draw_arc(lp, float(loop["r"]), 0, TAU, 48, Color(lc, 0.3), 22.0 * S)
        draw_arc(lp, float(loop["r"]), 0, TAU, 48, lc, 11.0 * S)
        if not got:
            for i in 3:
                var a: float = time * 2.2 + float(i) * TAU / 3.0
                draw_circle(lp + Vector2(cos(a), sin(a)) * float(loop["r"]), 6.5 * S, Color.WHITE)
    # stars
    for star in stars:
        if bool(star["got"]):
            continue
        var sp: Vector2 = Vector2(star["p"]) + off
        if sp.x < -60.0 * S or sp.x > W + 60.0 * S:
            continue
        var pts := PackedVector2Array()
        for i in 10:
            var a2: float = -PI / 2.0 + float(i) * PI / 5.0
            var rad: float = (17.0 if i % 2 == 0 else 8.0) * S
            pts.append(sp + Vector2(cos(a2), sin(a2)) * rad)
        draw_colored_polygon(pts, Color("#ffd60a"))
    # ground + distance flags every 50m
    draw_rect(Rect2(0, gy, W, H - gy), Color("#57a85c"))
    draw_rect(Rect2(0, gy, W, 14.0 * S), Color("#6fbf6a"))
    var first_flag: int = int(cam_x / (50.0 * PX_PER_M * S))
    for f in range(first_flag, first_flag + 8):
        var fx: float = LAUNCH_X * S + float(f) * 50.0 * PX_PER_M * S + off.x
        if fx < -60.0 * S or fx > W + 60.0 * S:
            continue
        draw_line(Vector2(fx, gy), Vector2(fx, gy - 64.0 * S), Color("#5d4037"), 5.0 * S)
        draw_colored_polygon(PackedVector2Array([
            Vector2(fx, gy - 64.0 * S), Vector2(fx + 42.0 * S, gy - 52.0 * S), Vector2(fx, gy - 40.0 * S)]),
            col("accent") if f % 2 == 0 else col("accent2"))
        text_center(str(f * 50) + "m", Vector2(fx + 8.0 * S, gy + 34.0 * S), 20.0 * S, Color.WHITE, 110.0 * S)
    # launch hill + kid silhouette
    var launch_screen: Vector2 = _launch_pos() + off
    if launch_screen.x > -220.0 * S:
        draw_circle(Vector2(launch_screen.x - 30.0 * S, gy + 120.0 * S), 170.0 * S, Color("#4e9a54"))
        var kid: Vector2 = Vector2(launch_screen.x - 44.0 * S, gy - 58.0 * S)
        draw_circle(kid + Vector2(0, -52) * S, 17.0 * S, Color("#f2c49b"))
        draw_arc(kid + Vector2(0, -58) * S, 17.0 * S, PI, TAU, 16, col("accent"), 10.0 * S)
        draw_line(kid + Vector2(0, -36) * S, kid + Vector2(0, 8) * S, Color("#2ec4b6"), 20.0 * S)
        var arm_end: Vector2 = kid + Vector2(40, -58) * S if phase == "aim" else kid + Vector2(36, -86) * S
        draw_line(kid + Vector2(6, -28) * S, arm_end, Color("#2ec4b6"), 11.0 * S)
        draw_line(kid + Vector2(-4, 8) * S, kid + Vector2(-14, 44) * S, Color("#3d5a80"), 12.0 * S)
        draw_line(kid + Vector2(4, 8) * S, kid + Vector2(16, 44) * S, Color("#3d5a80"), 12.0 * S)
    # trail ribbon
    for i in trail.size():
        var tp: Vector2 = Vector2(trail[i]) + off
        var a3: float = float(i) / maxf(1.0, float(trail.size()))
        draw_circle(tp, (2.0 + a3 * 5.0) * S, Color(1, 1, 1, a3 * 0.55))
    # aim preview
    if phase == "aim" and dragging:
        var v: Vector2 = _launch_velocity()
        var sim_p: Vector2 = plane
        var sim_v: Vector2 = v
        for i in 22:
            var dt: float = 0.09
            sim_v.y += 520.0 * S * dt
            sim_v.y -= clampf(sim_v.length() * 0.62, 0.0, 560.0 * S) * 0.92 * dt
            sim_v *= maxf(0.0, 1.0 - 0.16 * dt)
            sim_p += sim_v * dt
            if sim_p.y > gy:
                break
            if i % 2 == 0:
                draw_circle(sim_p + off, 6.0 * S, Color(1, 1, 1, 0.85 - float(i) * 0.03))
        var power: float = clampf((drag_now - drag_start).length() / (330.0 * S), 0.0, 1.0)
        draw_line(plane + off, plane + off + v.normalized() * (70.0 + power * 90.0) * S, col("accent"), 8.0 * S)
        text_center("POWER " + str(int(power * 100.0)) + "%", plane + off + Vector2(90.0 * S, -96.0 * S), 26.0 * S, Color.WHITE, 240.0 * S)
    # plane
    var angle: float = -0.12
    if phase == "fly" and vel.length() > 30.0 * S:
        angle = clampf(vel.angle(), -0.85, 0.85)
    elif phase == "aim" and dragging:
        angle = clampf(_launch_velocity().angle(), -0.85, 0.85)
    _draw_plane(plane + off, 44.0 * S, angle)
    if phase == "fly":
        var cur_m: float = maxf(0.0, (plane.x - LAUNCH_X * S) / (PX_PER_M * S))
        chip(Rect2(W / 2.0 - 110.0 * S, top_y() + 66.0 * S, 220.0 * S, 48.0 * S), str(int(cur_m)) + "m", 26.0)
    # HUD
    hud("SCORE  " + str(score), "LEVEL  " + str(level))
    chip(Rect2(margin(), top_y() + 66.0 * S, 430.0 * S, 48.0 * S),
        "✈ x" + str(throws_left + (1 if phase == "fly" else 0)) + "   TOTAL " + str(int(total_dist)) + "/" + str(int(goal_dist)) + "m", 23.0)
    if phase == "aim" and not dragging:
        text_center("◀ DRAG & FLICK TO LAUNCH ▶", Vector2(W / 2.0, H * 0.3), 34.0 * S, Color(1, 1, 1, 0.92), W - 80.0 * S)
