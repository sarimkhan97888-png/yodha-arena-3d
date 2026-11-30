# main.gd — Game flow: splash → menu → fight → results, 100 levels
extends Node3D

const FighterScene = preload("res://scripts/fighter.gd")
const Characters = preload("res://scripts/characters.gd")
const AICtrl = preload("res://scripts/ai_controller.gd")

var level: int = 1
var unlocked_level: int = 1
var selected_char: int = 0
var mode: String = "splash"   # splash|menu|select|fight|over
var p1: Fighter
var p2: Fighter
var ai: AIController
var timer: float = 60.0
var round_end: bool = false

# audio
var sfx_hit: AudioStream
var sfx_block: AudioStream
var sfx_skill: AudioStream
var sfx_win: AudioStream
var sfx_lose: AudioStream

# UI refs (built in code for Termux simplicity)
var ui: CanvasLayer
var hp1_bar: ProgressBar
var hp2_bar: ProgressBar
var timer_label: Label
var level_label: Label
var center_msg: Label

func _ready():
	_load_sfx()
	_build_ui()
	_build_arena()
	_show_splash()

# ---------------- AUDIO ----------------
func _load_sfx():
	# generate procedural sounds (no external files needed!)
	sfx_hit = _make_noise(0.12, 800, 0.4)
	sfx_block = _make_tone(0.08, 500, 0.25)
	sfx_skill = _make_sweep(0.35, 200, 1200, 0.35)
	sfx_win = _make_tone(0.4, 660, 0.3)
	sfx_lose = _make_tone(0.5, 150, 0.3)

func _make_tone(dur: float, freq: float, vol: float) -> AudioStreamWAV:
	var wav = AudioStreamWAV.new()
	var sr = 22050
	var frames = int(sr * dur)
	var data = PackedByteArray()
	for i in frames:
		var t = float(i) / sr
		var s = sin(TAU * freq * t) * exp(-t * 8) * vol
		data.append(int(127 + s * 127))
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sr
	return wav

func _make_noise(dur: float, cutoff: float, vol: float) -> AudioStreamWAV:
	var wav = AudioStreamWAV.new()
	var sr = 22050
	var frames = int(sr * dur)
	var data = PackedByteArray()
	var last: float = 0
	for i in frames:
		var t = float(i) / sr
		var n = randf() * 2 - 1
		last = lerp(last, n, cutoff / sr * 3)
		var s = last * exp(-t * 10) * vol
		data.append(int(127 + s * 127))
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sr
	return wav

func _make_sweep(dur: float, f0: float, f1: float, vol: float) -> AudioStreamWAV:
	var wav = AudioStreamWAV.new()
	var sr = 22050
	var frames = int(sr * dur)
	var data = PackedByteArray()
	var phase: float = 0
	for i in frames:
		var t = float(i) / sr
		var f = lerpf(f0, f1, t / dur)
		phase += TAU * f / sr
		var s = sin(phase) * exp(-t * 4) * vol
		data.append(int(127 + s * 127))
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sr
	return wav

func play_sfx(stream: AudioStream):
	var p = AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

# ---------------- UI ----------------
func _build_ui():
	ui = CanvasLayer.new()
	add_child(ui)
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(root)

	# HP bars
	hp1_bar = ProgressBar.new()
	hp1_bar.position = Vector2(30, 20)
	hp1_bar.size = Vector2(400, 28)
	hp1_bar.max_value = 1000
	hp1_bar.show_percentage = false
	root.add_child(hp1_bar)

	hp2_bar = ProgressBar.new()
	hp2_bar.position = Vector2(650, 20)
	hp2_bar.size = Vector2(400, 28)
	hp2_bar.max_value = 1000
	hp2_bar.show_percentage = false
	root.add_child(hp2_bar)

	timer_label = Label.new()
	timer_label.position = Vector2(512, 15)
	timer_label.add_theme_font_size_override("font_size", 36)
	root.add_child(timer_label)

	level_label = Label.new()
	level_label.position = Vector2(512, 55)
	level_label.add_theme_font_size_override("font_size", 18)
	root.add_child(level_label)

	center_msg = Label.new()
	center_msg.position = Vector2(300, 280)
	center_msg.add_theme_font_size_override("font_size", 64)
	center_msg.modulate = Color(1, 0.85, 0.2)
	root.add_child(center_msg)

func _show_splash():
	mode = "splash"
	center_msg.text = "⚔️ YODHA ARENA"
	level_label.text = ""
	timer_label.text = ""
	# simple zoom animation
	var cam = get_viewport().get_camera_3d()
	if cam:
		cam.position = Vector3(0, 30, 40)
	await get_tree().create_timer(2.0).timeout
	_show_menu()

func _show_menu():
	mode = "menu"
	center_msg.text = "Press ENTER to Fight!\n1: Solo  2: VS Friend"
	level_label.text = "Unlocked: Level " + str(unlocked_level)

# ---------------- ARENA ----------------
func _build_arena():
	var floor = MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	floor.mesh.size = Vector2(50, 30)
	floor.rotation_degrees.x = -90
	var fmat = StandardMaterial3D.new()
	fmat.albedo_color = Color(0.25, 0.22, 0.2)
	floor.material_override = fmat
	add_child(floor)

	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	light.shadow_enabled = true
	add_child(light)

	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.06, 0.1)
	e.ambient_light_color = Color(0.3, 0.3, 0.4)
	e.ambient_light_energy = 0.5
	env.environment = e
	add_child(env)

	# torches
	for x in [-20, 20]:
		var t = OmniLight3D.new()
		t.position = Vector3(x, 5, -8)
		t.light_color = Color(1, 0.5, 0.15)
		t.omni_range = 15
		add_child(t)

# ---------------- GAME FLOW ----------------
func start_solo():
	selected_char = 0   # Wukong free at level 1
	_start_fight()

func _start_fight():
	mode = "fight"
	round_end = false
	timer = 60.0
	center_msg.text = ""

	if p1: p1.queue_free()
	if p2: p2.queue_free()

	var pcfg = Characters.get_character(selected_char)
	var ecfg = Characters.enemy_for_level(level)

	p1 = FighterScene.new()
	p1.setup(pcfg, true)
	p1.position = Vector3(-6, 0, 0)
	add_child(p1)

	p2 = FighterScene.new()
	p2.setup(ecfg, false)
	p2.position = Vector3(6, 0, 0)
	add_child(p2)

	ai = AICtrl.new()
	ai.setup(ecfg.get("ai_level", 1))
	add_child(ai)

	hp1_bar.max_value = p1.max_hp
	hp2_bar.max_value = p2.max_hp
	hp1_bar.value = p1.hp
	hp2_bar.value = p2.hp
	level_label.text = "LEVEL " + str(level) + " / 100  —  " + ecfg["name"]

	p1.hp_changed.connect(func(c, m): hp1_bar.value = c)
	p2.hp_changed.connect(func(c, m): hp2_bar.value = c)
	p1.died.connect(func(): _end_round(p2))
	p2.died.connect(func(): _end_round(p1))

func _end_round(winner: Fighter):
	if round_end: return
	round_end = true
	mode = "over"
	var player_won = winner == p1
	if player_won:
		play_sfx(sfx_win)
		center_msg.text = "🏆 JEET GAYE!"
		unlocked_level = maxi(unlocked_level, level + 1)
		# unlock check
		for cid in Characters.get_unlocked(level + 1):
			if cid == selected_char + 1:
				center_msg.text = "🏆 NAYA CHARACTER UNLOCK: " + Characters.get_character(cid)["name"]
	else:
		play_sfx(sfx_lose)
		center_msg.text = "💀 HAR GAYE..."
	await get_tree().create_timer(2.5).timeout
	level = unlocked_level if player_won else level
	_show_menu()

# ---------------- INPUT ----------------
func _input(event):
	if event is InputEventKey and event.pressed:
		match mode:
			"menu":
				if event.keycode == KEY_ENTER:
					start_solo()
				elif event.keycode == KEY_2:
					pass  # vs mode placeholder
			"over":
				if event.keycode == KEY_ENTER:
					_start_fight()

func _physics_process(delta):
	if mode != "fight" or round_end:
		return
	timer -= delta
	timer_label.text = str(ceili(timer))
	if timer <= 0:
		_end_round(p1 if p1.hp >= p2.hp else p2)
		return

	# P1 input
	var dir = Input.get_axis("move_left", "move_right")
	if Input.is_action_just_pressed("attack_punch"):
		if p1.try_attack("punch"): play_sfx(sfx_hit)
	elif Input.is_action_just_pressed("attack_kick"):
		if p1.try_attack("kick"): play_sfx(sfx_hit)
	elif Input.is_action_just_pressed("attack_skill"):
		if p1.try_attack("skill"): play_sfx(sfx_skill)
	elif Input.is_action_pressed("block"):
		p1.block()
	else:
		p1.move_input(dir, delta)

	# P2 AI
	var ai_in = ai.get_input(p2, p1, delta)
	if ai_in.get("attack", "") != "":
		if p2.try_attack(ai_in["attack"]):
			play_sfx(sfx_hit if ai_in["attack"] != "skill" else sfx_skill)
	elif ai_in.get("block", false):
		p2.block()
	else:
		p2.move_input(ai_in.get("move", 0), delta)

	# camera follow midpoint
	var cam = get_viewport().get_camera_3d()
	if cam:
		var mid = (p1.global_position.x + p2.global_position.x) / 2
		var dist = clampf(abs(p1.global_position.x - p2.global_position.x) * 0.8 + 6, 8, 18)
		cam.global_position = cam.global_position.lerp(Vector3(mid, 3, dist), delta * 5)
		cam.look_at(Vector3(mid, 1.5, 0))
