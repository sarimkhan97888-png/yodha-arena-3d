# fighter.gd — 3D fighter with procedural animation
class_name Fighter
extends CharacterBody3D

signal hp_changed(current, maximum)
signal died

const GRAVITY = 30.0
const JUMP_VEL = 12.0

var cfg: Dictionary = {}
var max_hp: int = 1000
var hp: int = 1000
var facing: int = 1            # 1 = right, -1 = left
var state: String = "idle"     # idle|walk|attack|skill|block|hit|dead
var state_t: float = 0.0
var blocking: bool = false
var skill_cd: float = 0.0
var combo: int = 0
var is_player: bool = false

# nodes
var mesh_root: Node3D
var anim_parts: Dictionary = {}
var hitbox: Area3D
var sfx: AudioStreamPlayer3D

# attack data
var current_attack: String = ""
var attack_dur: float = 0.0
var did_hit: bool = false
var atk_damage: int = 0

func setup(character_cfg: Dictionary, player_side: bool):
	cfg = character_cfg
	max_hp = cfg["hp"]
	hp = max_hp
	is_player = player_side
	facing = 1 if player_side else -1
	_build_mesh()
	_build_hitbox()

# ---------------- MESH BUILDING (Wukong-style warrior) ----------------
func _build_mesh():
	mesh_root = Node3D.new()
	add_child(mesh_root)
	var col: Color = cfg.get("color", Color(0.8, 0.5, 0.3))
	var armor_mat = StandardMaterial3D.new()
	armor_mat.albedo_color = col.darkened(0.3)
	armor_mat.metallic = 0.7
	armor_mat.roughness = 0.35
	var skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.8, 0.55, 0.35) if cfg["style"] != "monkey" else Color(0.75, 0.5, 0.25)
	var cloth_mat = StandardMaterial3D.new()
	cloth_mat.albedo_color = col.darkened(0.5)
	var gold_mat = StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.85, 0.7, 0.3)
	gold_mat.metallic = 0.9

	# torso
	var torso = MeshInstance3D.new()
	torso.mesh = BoxMesh.new()
	torso.mesh.size = Vector3(0.8, 0.75, 0.45)
	torso.position = Vector3(0, 1.55, 0)
	torso.material_override = armor_mat
	mesh_root.add_child(torso)
	anim_parts["torso"] = torso

	# head (monkey-style for Wukong)
	var head = MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	head.mesh.radius = 0.26
	head.mesh.height = 0.5
	head.position = Vector3(0, 2.15, 0)
	head.material_override = skin_mat
	mesh_root.add_child(head)
	anim_parts["head"] = head

	# golden circlet (Wukong signature)
	var circlet = MeshInstance3D.new()
	circlet.mesh = TorusMesh.new()
	circlet.mesh.major_radius = 0.27
	circlet.mesh.minor_radius = 0.04
	circlet.position = Vector3(0, 2.22, 0)
	circlet.rotation_degrees.x = 90
	circlet.material_override = gold_mat
	mesh_root.add_child(circlet)

	# eyes (glow)
	for s in [-1, 1]:
		var eye = MeshInstance3D.new()
		eye.mesh = SphereMesh.new()
		eye.mesh.radius = 0.045
		eye.position = Vector3(s * 0.1, 2.16, 0.22)
		var em = StandardMaterial3D.new()
		em.emission_enabled = true
		em.emission = Color(1, 0.85, 0.2)
		eye.material_override = em
		mesh_root.add_child(eye)

	# arms
	for side in ["L", "R"]:
		var s = -1 if side == "L" else 1
		var arm = Node3D.new()
		arm.position = Vector3(s * 0.55, 1.85, 0)
		mesh_root.add_child(arm)
		var upper = MeshInstance3D.new()
		upper.mesh = CapsuleMesh.new()
		upper.mesh.radius = 0.11
		upper.mesh.height = 0.5
		upper.position = Vector3(0, -0.28, 0)
		upper.material_override = armor_mat
		arm.add_child(upper)
		var fore = MeshInstance3D.new()
		fore.mesh = CapsuleMesh.new()
		fore.mesh.radius = 0.09
		fore.mesh.height = 0.45
		fore.position = Vector3(0, -0.72, 0)
		fore.material_override = skin_mat
		arm.add_child(fore)
		anim_parts["arm" + side] = arm

	# legs
	for side in ["L", "R"]:
		var s = -1 if side == "L" else 1
		var leg = Node3D.new()
		leg.position = Vector3(s * 0.2, 0.9, 0)
		mesh_root.add_child(leg)
		var thigh = MeshInstance3D.new()
		thigh.mesh = CapsuleMesh.new()
		thigh.mesh.radius = 0.13
		thigh.mesh.height = 0.5
		thigh.position = Vector3(0, -0.28, 0)
		thigh.material_override = cloth_mat
		leg.add_child(thigh)
		var shin = MeshInstance3D.new()
		shin.mesh = CapsuleMesh.new()
		shin.mesh.radius = 0.1
		shin.mesh.height = 0.45
		shin.position = Vector3(0, -0.72, 0)
		shin.material_override = skin_mat
		leg.add_child(shin)
		anim_parts["leg" + side] = leg

	# weapon (staff for Wukong, sword default)
	var weapon = Node3D.new()
	weapon.position = Vector3(0, -0.95, 0.1)
	anim_parts["armR"].add_child(weapon)
	anim_parts["weapon"] = weapon
	var wmesh = MeshInstance3D.new()
	match cfg.get("weapon", "sword"):
		"staff":
			wmesh.mesh = CylinderMesh.new()
			wmesh.mesh.top_radius = 0.04
			wmesh.mesh.bottom_radius = 0.04
			wmesh.mesh.height = 1.9
			wmesh.position = Vector3(0, 0.4, 0)
			var tip1 = MeshInstance3D.new()
			tip1.mesh = SphereMesh.new()
			tip1.mesh.radius = 0.08
			tip1.position = Vector3(0, 1.35, 0)
			tip1.material_override = gold_mat
			weapon.add_child(tip1)
			var tip2 = tip1.duplicate()
			tip2.position.y = -0.55
			weapon.add_child(tip2)
		"axe":
			wmesh.mesh = BoxMesh.new()
			wmesh.mesh.size = Vector3(0.08, 1.0, 0.08)
			var blade = MeshInstance3D.new()
			blade.mesh = BoxMesh.new()
			blade.mesh.size = Vector3(0.5, 0.35, 0.06)
			blade.position = Vector3(0.25, 0.4, 0)
			blade.material_override = armor_mat
			weapon.add_child(blade)
		_:
			wmesh.mesh = BoxMesh.new()
			wmesh.mesh.size = Vector3(0.06, 1.1, 0.02)
			wmesh.position = Vector3(0, 0.5, 0)
	wmesh.material_override = gold_mat if cfg.get("weapon") == "staff" else StandardMaterial3D.new()
	weapon.add_child(wmesh)

	# cape
	var cape = MeshInstance3D.new()
	cape.mesh = PlaneMesh.new()
	cape.mesh.size = Vector2(0.7, 1.1)
	cape.position = Vector3(0, 1.5, -0.28)
	cape.rotation_degrees.x = 10
	cape.material_override = cloth_mat
	mesh_root.add_child(cape)
	anim_parts["cape"] = cape

func _build_hitbox():
	hitbox = Area3D.new()
	var cs = CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	cs.shape.radius = 0.5
	cs.shape.height = 2.1
	cs.position = Vector3(0, 1.1, 0)
	hitbox.add_child(cs)
	add_child(hitbox)

# ---------------- COMBAT ----------------
func try_attack(kind: String) -> bool:
	if state in ["attack", "skill", "hit", "dead"]:
		return false
	if kind == "skill" and skill_cd > 0:
		return false
	state = "skill" if kind == "skill" else "attack"
	state_t = 0.0
	did_hit = false
	current_attack = kind
	match kind:
		"punch": attack_dur = 0.32; atk_damage = 60
		"kick":  attack_dur = 0.42; atk_damage = 95
		"skill": attack_dur = 0.65; atk_damage = 230; skill_cd = 5.0
	atk_damage = int(atk_damage * cfg.get("dmg", 1.0))
	return true

func take_damage(amount: int, attacker: Fighter):
	if state == "dead":
		return
	var final = amount
	if blocking:
		final = int(amount * 0.15)
		_sfx("block")
	else:
		state = "hit"
		state_t = 0.0
		_sfx("hit")
		combo += 1
	hp = max(0, hp - final)
	emit_signal("hp_changed", hp, max_hp)
	# knockback
	var dir = sign(global_position.x - attacker.global_position.x)
	velocity.x = dir * (9.0 if current_attack == "skill" else 5.0)
	if hp <= 0:
		state = "dead"
		emit_signal("died")

func _sfx(kind: String):
	# placeholder — wire real sounds in main scene
	pass

# ---------------- PROCESS ----------------
func _physics_process(delta):
	if state == "dead":
		mesh_root.rotation.x = min(PI/2, mesh_root.rotation.x + delta * 3)
		move_and_slide()
		return

	skill_cd = max(0.0, skill_cd - delta)
	state_t += delta

	# gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	match state:
		"attack", "skill":
			var k = clampf(state_t / attack_dur, 0.0, 1.0)
			var sw = sin(k * PI)
			anim_parts["armR"].rotation.x = -2.4 * sw
			anim_parts["weapon"].rotation.x = 1.0 * sw
			anim_parts["torso"].rotation.y = 0.4 * sw * facing
			if not did_hit and k > 0.42:
				did_hit = true
				_deal_damage()
			if k >= 1.0:
				state = "idle"
				anim_parts["armR"].rotation.x = 0
				anim_parts["weapon"].rotation.x = 0
				anim_parts["torso"].rotation.y = 0
		"hit":
			if state_t > 0.28:
				state = "idle"
		"block":
			anim_parts["armL"].rotation.x = -1.3
			anim_parts["armL"].rotation.z = 0.8
		_:
			anim_parts["armL"].rotation.x = lerp(anim_parts["armL"].rotation.x, 0.0, delta * 10)
			anim_parts["armL"].rotation.z = lerp(anim_parts["armL"].rotation.z, 0.0, delta * 10)

	move_and_slide()

func _deal_damage():
	# find opponent via hitbox overlap
	for body in hitbox.get_overlapping_bodies():
		if body is Fighter and body != self:
			var dist = abs(body.global_position.x - global_position.x)
			if dist < 2.4 and sign(body.global_position.x - global_position.x) == facing:
				body.take_damage(atk_damage, self)

func move_input(dir: float, dt: float, speed_mult: float = 1.0):
	if state in ["attack", "skill", "hit", "dead"]:
		return
	blocking = false
	if dir != 0:
		state = "walk"
		facing = 1 if dir > 0 else -1
		velocity.x = dir * cfg.get("spd", 7.0) * speed_mult
		_animate_walk(dt)
	else:
		if state == "walk":
			state = "idle"
		velocity.x = move_toward(velocity.x, 0, 40 * dt)
		_animate_idle(dt)

func block():
	if state in ["attack", "skill", "hit", "dead"]:
		return
	state = "block"
	blocking = true
	velocity.x = move_toward(velocity.x, 0, 40 * get_physics_process_delta_time())

func _animate_walk(dt: float):
	var t = Time.get_ticks_msec() / 1000.0
	var w = sin(t * 12)
	anim_parts["legL"].rotation.x = w * 0.7
	anim_parts["legR"].rotation.x = -w * 0.7
	anim_parts["armL"].rotation.x = -w * 0.4
	if state != "attack":
		anim_parts["armR"].rotation.x = w * 0.3 - 0.2
	anim_parts["cape"].rotation.x = 0.35 + sin(t * 3) * 0.1

func _animate_idle(dt: float):
	var t = Time.get_ticks_msec() / 1000.0
	anim_parts["legL"].rotation.x = lerp(anim_parts["legL"].rotation.x, 0.0, dt * 8)
	anim_parts["legR"].rotation.x = lerp(anim_parts["legR"].rotation.x, 0.0, dt * 8)
	anim_parts["armL"].rotation.x = sin(t * 2) * 0.06
	anim_parts["armR"].rotation.x = sin(t * 2) * 0.06 - 0.15
	anim_parts["cape"].rotation.x = 0.15 + sin(t * 2.5) * 0.08
	anim_parts["torso"].position.y = 1.55 + sin(t * 2.2) * 0.02
