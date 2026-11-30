# main.gd - Game flow: splash -> menu -> fight -> result, 100 levels
extends Node3D

const FighterScript = preload("res://scripts/fighter.gd")
const Characters = preload("res://scripts/characters.gd")
const AIScript = preload("res://scripts/ai_controller.gd")

const MAX_LEVEL: int = 100
const ROUND_TIME: float = 60.0
const MENU_CAM_POS: Vector3 = Vector3(0.0, 4.0, 14.0)

var level: int = 1
var selected_char: int = 0
var mode: String = "splash"   # splash | menu | fight | over
var p1: FighterScript = null
var p2: FighterScript = null
var ai: AIScript = null
var timer: float = ROUND_TIME
var round_end: bool = false

# audio
var sfx_hit: AudioStream
var sfx_block: AudioStream
var sfx_skill: AudioStream
var sfx_swing: AudioStream
var sfx_win: AudioStream
var sfx_lose: AudioStream

# UI
var ui: CanvasLayer
var ui_root: Control
var hp1_bar: ProgressBar
var hp2_bar: ProgressBar
var timer_label: Label
var level_label: Label
var center_msg: Label
var char_label: Label
var prev_button: Button
var next_button: Button
var fight_button: Button
var touch_root: Node2D

@onready var cam: Camera3D = $Camera3D


func _ready() -> void:
    _load_sfx()
    _build_ui()
    _build_arena()
    cam.global_position = Vector3(0.0, 20.0, 35.0)
    _show_splash()


# ---------------- AUDIO (procedural, no files needed) ----------------
func _load_sfx() -> void:
    sfx_hit = _make_noise(0.12, 800.0, 0.5)
    sfx_block = _make_tone(0.08, 500.0, 0.35)
    sfx_skill = _make_sweep(0.35, 200.0, 1200.0, 0.4)
    sfx_swing = _make_noise(0.08, 3000.0, 0.2)
    sfx_win = _make_tone(0.4, 660.0, 0.4)
    sfx_lose = _make_tone(0.5, 150.0, 0.4)


func _wav_from_samples(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
    var data := PackedByteArray()
    data.resize(samples.size() * 2)
    for i in range(samples.size()):
        var v: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
        data.encode_s16(i * 2, v)
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = rate
    wav.stereo = false
    wav.data = data
    return wav


func _make_tone(dur: float, freq: float, vol: float) -> AudioStreamWAV:
    var rate: int = 22050
    var frames: int = int(float(rate) * dur)
    var samples := PackedFloat32Array()
    samples.resize(frames)
    for i in range(frames):
        var t: float = float(i) / float(rate)
        samples[i] = sin(TAU * freq * t) * exp(-t * 8.0) * vol
    return _wav_from_samples(samples, rate)


func _make_noise(dur: float, cutoff: float, vol: float) -> AudioStreamWAV:
    var rate: int = 22050
    var frames: int = int(float(rate) * dur)
    var samples := PackedFloat32Array()
    samples.resize(frames)
    var last: float = 0.0
    for i in range(frames):
        var t: float = float(i) / float(rate)
        var n: float = randf() * 2.0 - 1.0
        last = lerpf(last, n, clampf(cutoff / float(rate) * 3.0, 0.0, 1.0))
        samples[i] = last * exp(-t * 10.0) * vol
    return _wav_from_samples(samples, rate)


func _make_sweep(dur: float, f0: float, f1: float, vol: float) -> AudioStreamWAV:
    var rate: int = 22050
    var frames: int = int(float(rate) * dur)
    var samples := PackedFloat32Array()
    samples.resize(frames)
    var phase: float = 0.0
    for i in range(frames):
        var t: float = float(i) / float(rate)
        var f: float = lerpf(f0, f1, t / dur)
        phase += TAU * f / float(rate)
        samples[i] = sin(phase) * exp(-t * 4.0) * vol
    return _wav_from_samples(samples, rate)


func play_sfx(stream: AudioStream) -> void:
    var p := AudioStreamPlayer.new()
    p.stream = stream
    add_child(p)
    p.finished.connect(p.queue_free)
    p.play()


func _on_fighter_sound(kind: String) -> void:
    match kind:
        "hit":
            play_sfx(sfx_hit)
        "block":
            play_sfx(sfx_block)
        "skill":
            play_sfx(sfx_skill)
        "swing":
            play_sfx(sfx_swing)


# ---------------- UI ----------------
func _make_label(text: String, rect: Rect2, font_size: int) -> Label:
    var l := Label.new()
    l.text = text
    l.position = rect.position
    l.size = rect.size
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", font_size)
    ui_root.add_child(l)
    return l


func _make_button(text: String, rect: Rect2, font_size: int) -> Button:
    var b := Button.new()
    b.text = text
    b.position = rect.position
    b.size = rect.size
    b.add_theme_font_size_override("font_size", font_size)
    ui_root.add_child(b)
    return b


func _build_ui() -> void:
    ui = CanvasLayer.new()
    add_child(ui)
    ui_root = Control.new()
    ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
    ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(ui_root)

    hp1_bar = ProgressBar.new()
    hp1_bar.position = Vector2(30.0, 20.0)
    hp1_bar.size = Vector2(420.0, 28.0)
    hp1_bar.max_value = 1000.0
    hp1_bar.value = 1000.0
    hp1_bar.show_percentage = false
    ui_root.add_child(hp1_bar)

    hp2_bar = ProgressBar.new()
    hp2_bar.position = Vector2(630.0, 20.0)
    hp2_bar.size = Vector2(420.0, 28.0)
    hp2_bar.max_value = 1000.0
    hp2_bar.value = 1000.0
    hp2_bar.show_percentage = false
    hp2_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
    ui_root.add_child(hp2_bar)

    timer_label = _make_label("", Rect2(490.0, 10.0, 100.0, 50.0), 36)
    level_label = _make_label("", Rect2(240.0, 58.0, 600.0, 30.0), 20)

    center_msg = _make_label("", Rect2(40.0, 150.0, 1000.0, 200.0), 54)
    center_msg.modulate = Color(1.0, 0.85, 0.2)
    center_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    char_label = _make_label("", Rect2(340.0, 345.0, 400.0, 40.0), 24)
    prev_button = _make_button("<", Rect2(230.0, 395.0, 120.0, 64.0), 32)
    fight_button = _make_button("FIGHT", Rect2(420.0, 395.0, 240.0, 64.0), 32)
    next_button = _make_button(">", Rect2(730.0, 395.0, 120.0, 64.0), 32)
    prev_button.pressed.connect(_cycle_character.bind(-1))
    next_button.pressed.connect(_cycle_character.bind(1))
    fight_button.pressed.connect(_on_fight_pressed)

    _build_touch_controls()


func _build_touch_controls() -> void:
    touch_root = Node2D.new()
    ui.add_child(touch_root)
    _add_touch_button("<", "move_left", Rect2(20.0, 470.0, 120.0, 110.0))
    _add_touch_button(">", "move_right", Rect2(160.0, 470.0, 120.0, 110.0))
    _add_touch_button("BLOCK", "block", Rect2(600.0, 490.0, 110.0, 90.0))
    _add_touch_button("PUNCH", "attack_punch", Rect2(725.0, 490.0, 110.0, 90.0))
    _add_touch_button("KICK", "attack_kick", Rect2(850.0, 490.0, 110.0, 90.0))
    _add_touch_button("SKILL", "attack_skill", Rect2(975.0, 490.0, 90.0, 90.0))
    touch_root.visible = false


func _add_touch_button(text: String, action: String, rect: Rect2) -> void:
    var btn := TouchScreenButton.new()
    btn.position = rect.position
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    btn.shape = shape
    btn.shape_centered = false
    btn.shape_visible = false
    btn.action = action
    touch_root.add_child(btn)

    var bg := ColorRect.new()
    bg.size = rect.size
    bg.color = Color(1.0, 1.0, 1.0, 0.18)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    btn.add_child(bg)

    var lbl := Label.new()
    lbl.text = text
    lbl.size = rect.size
    lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    lbl.add_theme_font_size_override("font_size", 22)
    lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    btn.add_child(lbl)

    btn.pressed.connect(func() -> void: bg.color = Color(1.0, 1.0, 1.0, 0.4))
    btn.released.connect(func() -> void: bg.color = Color(1.0, 1.0, 1.0, 0.18))


func _set_menu_controls_visible(show_it: bool) -> void:
    char_label.visible = show_it
    prev_button.visible = show_it
    next_button.visible = show_it
    fight_button.visible = show_it


func _refresh_char_label() -> void:
    var c: Dictionary = Characters.get_character(selected_char)
    char_label.text = "Character: " + str(c["name"])


func _cycle_character(step: int) -> void:
    if mode != "menu":
        return
    var avail: Array = Characters.get_unlocked(level)
    if avail.is_empty():
        return
    var idx: int = avail.find(selected_char)
    if idx < 0:
        idx = 0
    idx = posmod(idx + step, avail.size())
    selected_char = int(avail[idx])
    _refresh_char_label()


func _on_fight_pressed() -> void:
    if mode == "menu":
        _start_fight()


# ---------------- SCREENS ----------------
func _show_splash() -> void:
    mode = "splash"
    center_msg.text = "YODHA ARENA 3D"
    level_label.text = ""
    timer_label.text = ""
    touch_root.visible = false
    _set_menu_controls_visible(false)
    await get_tree().create_timer(2.0).timeout
    if is_inside_tree():
        _show_menu("")


func _show_menu(message: String) -> void:
    mode = "menu"
    touch_root.visible = false
    timer_label.text = ""
    var avail: Array = Characters.get_unlocked(level)
    if not avail.has(selected_char):
        selected_char = 0
    if message == "":
        center_msg.text = "Press ENTER or tap FIGHT"
    else:
        center_msg.text = message
    level_label.text = "LEVEL " + str(level) + " / " + str(MAX_LEVEL)
    _refresh_char_label()
    _set_menu_controls_visible(true)


# ---------------- ARENA ----------------
func _build_arena() -> void:
    # floor (visual + collision)
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(50.0, 30.0)
    floor_mesh.mesh = plane
    var fmat := StandardMaterial3D.new()
    fmat.albedo_color = Color(0.25, 0.22, 0.2)
    floor_mesh.material_override = fmat
    add_child(floor_mesh)

    var body := StaticBody3D.new()
    var cs := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(60.0, 1.0, 40.0)
    cs.shape = box
    cs.position = Vector3(0.0, -0.5, 0.0)
    body.add_child(cs)
    add_child(body)

    # back wall and pillars
    var wall_mat := StandardMaterial3D.new()
    wall_mat.albedo_color = Color(0.18, 0.16, 0.2)
    var wall := MeshInstance3D.new()
    var wall_mesh := BoxMesh.new()
    wall_mesh.size = Vector3(50.0, 12.0, 0.5)
    wall.mesh = wall_mesh
    wall.position = Vector3(0.0, 6.0, -10.0)
    wall.material_override = wall_mat
    add_child(wall)
    for x in [-20.0, -10.0, 0.0, 10.0, 20.0]:
        var pillar := MeshInstance3D.new()
        var pillar_mesh := BoxMesh.new()
        pillar_mesh.size = Vector3(1.2, 10.0, 1.2)
        pillar.mesh = pillar_mesh
        pillar.position = Vector3(x, 5.0, -9.0)
        pillar.material_override = wall_mat
        add_child(pillar)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
    light.shadow_enabled = true
    add_child(light)

    var env_node := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_COLOR
    e.background_color = Color(0.05, 0.06, 0.1)
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color(0.4, 0.4, 0.5)
    e.ambient_light_energy = 0.6
    env_node.environment = e
    add_child(env_node)

    # torches
    for x in [-20.0, 20.0]:
        var t := OmniLight3D.new()
        t.position = Vector3(x, 5.0, -6.0)
        t.light_color = Color(1.0, 0.5, 0.15)
        t.omni_range = 18.0
        add_child(t)


# ---------------- GAME FLOW ----------------
func _start_fight() -> void:
    mode = "fight"
    round_end = false
    timer = ROUND_TIME
    center_msg.text = ""
    _set_menu_controls_visible(false)
    touch_root.visible = true

    if is_instance_valid(p1):
        p1.queue_free()
    if is_instance_valid(p2):
        p2.queue_free()
    if is_instance_valid(ai):
        ai.queue_free()

    var pcfg: Dictionary = Characters.get_character(selected_char)
    var ecfg: Dictionary = Characters.enemy_for_level(level)

    p1 = FighterScript.new()
    p1.setup(pcfg, true)
    p1.position = Vector3(-6.0, 0.0, 0.0)
    add_child(p1)

    p2 = FighterScript.new()
    p2.setup(ecfg, false)
    p2.position = Vector3(6.0, 0.0, 0.0)
    add_child(p2)

    p1.opponent = p2
    p2.opponent = p1

    ai = AIScript.new()
    ai.setup(int(ecfg.get("ai_level", 1)))
    add_child(ai)

    hp1_bar.max_value = float(p1.max_hp)
    hp2_bar.max_value = float(p2.max_hp)
    hp1_bar.value = float(p1.hp)
    hp2_bar.value = float(p2.hp)
    level_label.text = "LEVEL " + str(level) + " / " + str(MAX_LEVEL) + "  -  " + str(ecfg["name"])

    p1.hp_changed.connect(func(current: int, _maximum: int) -> void: hp1_bar.value = float(current))
    p2.hp_changed.connect(func(current: int, _maximum: int) -> void: hp2_bar.value = float(current))
    p1.died.connect(func() -> void: _end_round(p2))
    p2.died.connect(func() -> void: _end_round(p1))
    p1.sound_event.connect(_on_fighter_sound)
    p2.sound_event.connect(_on_fighter_sound)


func _end_round(winner: FighterScript) -> void:
    if round_end:
        return
    round_end = true
    mode = "over"
    touch_root.visible = false
    Input.action_release("move_left")
    Input.action_release("move_right")
    Input.action_release("block")
    p1.halt()
    p2.halt()

    var player_won: bool = winner == p1
    var message: String = ""
    if player_won:
        play_sfx(sfx_win)
        var old_level: int = level
        if level < MAX_LEVEL:
            level += 1
            message = "JEET GAYE!  Next: Level " + str(level)
            var unlocked_names := PackedStringArray()
            for c in Characters.CHARACTERS:
                var u: int = int(c["unlock"])
                if u > old_level and u <= level:
                    unlocked_names.append(str(c["name"]))
            if not unlocked_names.is_empty():
                message = "NAYA CHARACTER UNLOCK:\n" + ", ".join(unlocked_names)
        else:
            message = "CHAMPION! Tum Yodha Arena ke raja ho!"
    else:
        play_sfx(sfx_lose)
        message = "HAR GAYE... Dobara koshish karo"
    center_msg.text = message

    await get_tree().create_timer(2.8).timeout
    if is_inside_tree():
        _show_menu(message)


# ---------------- INPUT ----------------
func _input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return
    var key_event: InputEventKey = event
    if not key_event.pressed or key_event.echo:
        return
    if mode != "menu":
        return
    match key_event.keycode:
        KEY_ENTER, KEY_KP_ENTER:
            _start_fight()
        KEY_LEFT:
            _cycle_character(-1)
        KEY_RIGHT:
            _cycle_character(1)


func _physics_process(delta: float) -> void:
    if mode != "fight" or round_end:
        return
    if not is_instance_valid(p1) or not is_instance_valid(p2):
        return

    timer -= delta
    timer_label.text = str(maxi(0, ceili(timer)))
    if timer <= 0.0:
        var p1_ratio: float = float(p1.hp) / float(p1.max_hp)
        var p2_ratio: float = float(p2.hp) / float(p2.max_hp)
        _end_round(p1 if p1_ratio > p2_ratio else p2)
        return

    # Player 1 input (keyboard or on-screen touch buttons)
    var dir: float = Input.get_axis("move_left", "move_right")
    if Input.is_action_just_pressed("attack_punch"):
        p1.try_attack("punch")
    elif Input.is_action_just_pressed("attack_kick"):
        p1.try_attack("kick")
    elif Input.is_action_just_pressed("attack_skill"):
        p1.try_attack("skill")
    elif Input.is_action_pressed("block"):
        p1.block(delta)
    else:
        p1.move_input(dir, delta)

    # Player 2 (AI)
    if p2.state != "dead":
        var ai_in: Dictionary = ai.get_input(p2, p1, delta)
        var atk: String = str(ai_in.get("attack", ""))
        if atk != "":
            p2.try_attack(atk)
        elif bool(ai_in.get("block", false)):
            p2.block(delta)
        else:
            var speed_mult: float = 1.8 if bool(ai_in.get("dash", false)) else 1.0
            p2.move_input(float(ai_in.get("move", 0.0)), delta, speed_mult)


func _process(delta: float) -> void:
    var target_pos: Vector3 = MENU_CAM_POS
    var focus: Vector3 = Vector3(0.0, 1.5, 0.0)
    if (mode == "fight" or mode == "over") and is_instance_valid(p1) and is_instance_valid(p2):
        var mid: float = (p1.global_position.x + p2.global_position.x) / 2.0
        var spread: float = absf(p1.global_position.x - p2.global_position.x)
        var cam_z: float = clampf(spread * 0.8 + 6.0, 8.0, 18.0)
        target_pos = Vector3(mid, 3.0, cam_z)
        focus = Vector3(mid, 1.5, 0.0)
    cam.global_position = cam.global_position.lerp(target_pos, clampf(delta * 4.0, 0.0, 1.0))
    cam.look_at(focus)
