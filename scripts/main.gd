extends Node3D

var player_fighter: Fighter
var enemy_fighter: Fighter
var ai_controller: AIController
var status_label: Label

func _ready() -> void:
	_setup_arena()
	_setup_fighters()
	_setup_camera_and_light()
	_setup_ui()

func _setup_arena() -> void:
	var floor_body := StaticBody3D.new()
	var floor_mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(24.0, 1.0, 24.0)
	floor_mesh_inst.mesh = box
	floor_mesh_inst.position = Vector3(0.0, -0.5, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.2, 0.25)
	floor_mesh_inst.material_override = mat

	var col_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(24.0, 1.0, 24.0)
	col_shape.shape = shape
	col_shape.position = Vector3(0.0, -0.5, 0.0)

	floor_body.add_child(floor_mesh_inst)
	floor_body.add_child(col_shape)
	add_child(floor_body)

func _setup_fighters() -> void:
	player_fighter = Fighter.new()
	player_fighter.position = Vector3(-3.0, 0.5, 0.0)
	add_child(player_fighter)
	player_fighter.apply_character_stats("Yodha")

	enemy_fighter = Fighter.new()
	enemy_fighter.position = Vector3(3.0, 0.5, 0.0)
	add_child(enemy_fighter)
	enemy_fighter.apply_character_stats("Vajra")

	ai_controller = AIController.new()
	add_child(ai_controller)
	ai_controller.bind_fighters(enemy_fighter, player_fighter)

	player_fighter.defeated.connect(_on_fighter_defeated)
	enemy_fighter.defeated.connect(_on_fighter_defeated)

func _setup_camera_and_light() -> void:
	var light := DirectionalLight3D.new()
	light.position = Vector3(6.0, 10.0, 6.0)
	light.look_at(Vector3.ZERO, Vector3.UP)
	add_child(light)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 6.5, 11.0)
	cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	add_child(cam)

func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	status_label = Label.new()
	status_label.position = Vector3(24.0, 24.0, 0.0) as Vector2
	status_label.text = "Yodha Arena 3D - Ready"
	layer.add_child(status_label)
	add_child(layer)

func _physics_process(delta: float) -> void:
	if player_fighter and enemy_fighter and player_fighter.hp > 0.0 and enemy_fighter.hp > 0.0:
		var input_dir := Vector3.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			input_dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			input_dir.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			input_dir.z -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			input_dir.z += 1.0

		if input_dir != Vector3.ZERO:
			var target_pos := player_fighter.global_position + input_dir.normalized() * 2.0
			player_fighter.move_towards_target(target_pos, delta)
		else:
			player_fighter.velocity.x = move_toward(player_fighter.velocity.x, 0.0, player_fighter.move_speed)
			player_fighter.velocity.z = move_toward(player_fighter.velocity.z, 0.0, player_fighter.move_speed)

		if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J):
			player_fighter.try_attack(enemy_fighter)

		if status_label:
			status_label.text = "Yodha HP: %.0f | Vajra HP: %.0f" % [player_fighter.hp, enemy_fighter.hp]

func _on_fighter_defeated(who: Fighter) -> void:
	if status_label:
		if who == enemy_fighter:
			status_label.text = "VICTORY! Yodha wins!"
		else:
			status_label.text = "DEFEATED! Vajra wins!"
