extends CharacterBody3D
class_name Fighter

signal hp_changed(current_hp: float, max_hp: float)
signal defeated(fighter_node: Fighter)

@export var fighter_name: String = "Yodha"
@export var max_hp: float = 120.0
@export var move_speed: float = 6.5
@export var attack_power: float = 18.0
@export var attack_range: float = 2.4

var hp: float = 120.0
var attack_cooldown: float = 0.0
var hit_flash_timer: float = 0.0
var body_mesh: MeshInstance3D

func _ready() -> void:
	hp = max_hp
	_build_procedural_mesh()
	emit_signal("hp_changed", hp, max_hp)

func _build_procedural_mesh() -> void:
	body_mesh = MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.55
	capsule.height = 1.8
	body_mesh.mesh = capsule
	body_mesh.position = Vector3(0.0, 0.9, 0.0)

	var mat := StandardMaterial3D.new()
	var roster := Characters.get_roster()
	if roster.has(fighter_name):
		mat.albedo_color = roster[fighter_name]["color"]
	else:
		mat.albedo_color = Color(0.8, 0.8, 0.8)
	body_mesh.material_override = mat
	add_child(body_mesh)

func apply_character_stats(char_name: String) -> void:
	fighter_name = char_name
	var roster := Characters.get_roster()
	if roster.has(char_name):
		var data: Dictionary = roster[char_name]
		max_hp = float(data["max_hp"])
		move_speed = float(data["speed"])
		attack_power = float(data["attack_power"])
		hp = max_hp
		if body_mesh and body_mesh.material_override is StandardMaterial3D:
			(body_mesh.material_override as StandardMaterial3D).albedo_color = data["color"]
		emit_signal("hp_changed", hp, max_hp)

func _physics_process(delta: float) -> void:
	if attack_cooldown > 0.0:
		attack_cooldown = maxf(0.0, attack_cooldown - delta)

	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
		if hit_flash_timer == 0.0:
			apply_character_stats(fighter_name)

	if not is_on_floor():
		velocity.y -= 18.0 * delta

	move_and_slide()

func move_towards_target(target_pos: Vector3, _delta: float) -> void:
	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length() > 0.25:
		dir = dir.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		look_at(Vector3(global_position.x + dir.x, global_position.y, global_position.z + dir.z), Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)

func try_attack(target: Fighter) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if attack_cooldown > 0.0:
		return false
	var dist := global_position.distance_to(target.global_position)
	if dist <= attack_range:
		attack_cooldown = 0.65
		target.take_damage(attack_power)
		return true
	return false

func take_damage(amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	hit_flash_timer = 0.12
	if body_mesh and body_mesh.material_override is StandardMaterial3D:
		(body_mesh.material_override as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0)
	emit_signal("hp_changed", hp, max_hp)
	if hp <= 0.0:
		emit_signal("defeated", self)
