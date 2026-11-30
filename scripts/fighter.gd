# fighter.gd - 3D fighter (2.5D side view) with procedural animation
extends CharacterBody3D

signal hp_changed(current: int, maximum: int)
signal died
signal sound_event(kind: String)

const GRAVITY: float = 30.0
const ARENA_HALF_WIDTH: float = 22.0
const ATTACK_RANGE: float = 2.4
const SKILL_RANGE: float = 3.2
const LOCKED_STATES: Array = ["attack", "skill", "hit", "dead"]

var cfg: Dictionary = {}
var max_hp: int = 1000
var hp: int = 1000
var facing: int = 1                 # 1 = right, -1 = left
var state: String = "idle"          # idle | walk | attack | skill | block | hit | dead
var state_t: float = 0.0
var blocking: bool = false
var skill_cd: float = 0.0
var combo: int = 0
var is_player: bool = false
var opponent: CharacterBody3D = null

# attack data
var current_attack: String = ""
var attack_dur: float = 0.3
var did_hit: bool = false
var atk_damage: int = 0

# body parts (built in code, animated procedurally)
var mesh_root: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var weapon_node: Node3D
var cape: Node3D


func setup(character_cfg: Dictionary, player_side: bool) -> void:
    cfg = character_cfg
    max_hp = int(cfg["hp"])
    hp = max_hp
    is_player = player_side
    facing = 1 if player_side else -1
    _build_collision()
    _build_mesh()
    mesh_root.rotation.y = float(facing) * PI / 2.0


# ---------------- BUILDING ----------------
func _build_collision() -> void:
    var cs := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.45
    capsule.height = 2.1
    cs.shape = capsule
    cs.position = Vector3(0.0, 1.1, 0.0)
    add_child(cs)


func _make_mat(color: Color, metallic: float = 0.0, roughness: float = 0.8) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.metallic = metallic
    m.roughness = roughness
    return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)
    return mi


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)
    return mi


func _add_capsule(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = maxf(height, radius * 2.0 + 0.01)
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)
    return mi


func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = mat
    parent.add_child(mi)
    return mi


func _build_mesh() -> void:
    mesh_root = Node3D.new()
    add_child(mesh_root)

    var col: Color = cfg.get("color", Color(0.8, 0.5, 0.3))
    var style: String = str(cfg.get("style", "sword"))
    var armor_mat := _make_mat(col.darkened(0.3), 0.7, 0.35)
    var skin_color := Color(0.75, 0.5, 0.25) if style == "monkey" else Color(0.8, 0.55, 0.35)
    var skin_mat := _make_mat(skin_color)
    var cloth_mat := _make_mat(col.darkened(0.5))
    var gold_mat := _make_mat(Color(0.85, 0.7, 0.3), 0.9, 0.3)
    var metal_mat := _make_mat(Color(0.78, 0.8, 0.85), 0.9, 0.25)

    # torso
    torso = Node3D.new()
    torso.position = Vector3(0.0, 1.55, 0.0)
    mesh_root.add_child(torso)
    _add_box(torso, Vector3(0.8, 0.75, 0.45), Vector3.ZERO, armor_mat)

    # head (child of torso so it follows lean/twist)
    head = Node3D.new()
    head.position = Vector3(0.0, 0.6, 0.0)
    torso.add_child(head)
    _add_sphere(head, 0.26, Vector3.ZERO, skin_mat)

    # golden circlet
    var circlet := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 0.24
    torus.outer_radius = 0.3
    circlet.mesh = torus
    circlet.position = Vector3(0.0, 0.08, 0.0)
    circlet.material_override = gold_mat
    head.add_child(circlet)

    # glowing eyes
    var eye_mat := StandardMaterial3D.new()
    eye_mat.albedo_color = Color(1.0, 0.85, 0.2)
    eye_mat.emission_enabled = true
    eye_mat.emission = Color(1.0, 0.85, 0.2)
    for s in [-1.0, 1.0]:
        _add_sphere(head, 0.045, Vector3(s * 0.1, 0.01, 0.22), eye_mat)

    # arms
    arm_l = _build_arm(-1.0, armor_mat, skin_mat)
    arm_r = _build_arm(1.0, armor_mat, skin_mat)

    # legs
    leg_l = _build_leg(-1.0, cloth_mat, skin_mat)
    leg_r = _build_leg(1.0, cloth_mat, skin_mat)

    # weapon in right hand
    _build_weapon(str(cfg.get("weapon", "sword")), metal_mat, gold_mat, armor_mat)

    # cape
    cape = Node3D.new()
    cape.position = Vector3(0.0, 1.9, -0.28)
    mesh_root.add_child(cape)
    _add_box(cape, Vector3(0.7, 1.1, 0.03), Vector3(0.0, -0.55, 0.0), cloth_mat)


func _build_arm(side: float, armor_mat: Material, skin_mat: Material) -> Node3D:
    var arm := Node3D.new()
    arm.position = Vector3(side * 0.55, 1.85, 0.0)
    mesh_root.add_child(arm)
    _add_capsule(arm, 0.11, 0.5, Vector3(0.0, -0.28, 0.0), armor_mat)
    _add_capsule(arm, 0.09, 0.45, Vector3(0.0, -0.72, 0.0), skin_mat)
    return arm


func _build_leg(side: float, cloth_mat: Material, skin_mat: Material) -> Node3D:
    var leg := Node3D.new()
    leg.position = Vector3(side * 0.2, 0.9, 0.0)
    mesh_root.add_child(leg)
    _add_capsule(leg, 0.13, 0.5, Vector3(0.0, -0.28, 0.0), cloth_mat)
    _add_capsule(leg, 0.1, 0.45, Vector3(0.0, -0.68, 0.0), skin_mat)
    return leg


func _build_weapon(kind: String, metal_mat: Material, gold_mat: Material, armor_mat: Material) -> void:
    weapon_node = Node3D.new()
    weapon_node.position = Vector3(0.0, -0.95, 0.1)
    arm_r.add_child(weapon_node)
    match kind:
        "staff":
            _add_cylinder(weapon_node, 0.04, 1.9, Vector3(0.0, 0.4, 0.0), gold_mat)
            _add_sphere(weapon_node, 0.08, Vector3(0.0, 1.35, 0.0), gold_mat)
            _add_sphere(weapon_node, 0.08, Vector3(0.0, -0.55, 0.0), gold_mat)
        "axe":
            _add_box(weapon_node, Vector3(0.08, 1.0, 0.08), Vector3(0.0, 0.4, 0.0), armor_mat)
            _add_box(weapon_node, Vector3(0.5, 0.35, 0.06), Vector3(0.25, 0.8, 0.0), metal_mat)
        "hammer":
            _add_box(weapon_node, Vector3(0.08, 1.1, 0.08), Vector3(0.0, 0.45, 0.0), armor_mat)
            _add_box(weapon_node, Vector3(0.5, 0.3, 0.3), Vector3(0.0, 1.0, 0.0), metal_mat)
        "spear":
            _add_cylinder(weapon_node, 0.03, 2.0, Vector3(0.0, 0.5, 0.0), armor_mat)
            _add_box(weapon_node, Vector3(0.1, 0.3, 0.03), Vector3(0.0, 1.65, 0.0), metal_mat)
        "dagger":
            _add_box(weapon_node, Vector3(0.05, 0.45, 0.02), Vector3(0.0, 0.25, 0.0), metal_mat)
        "claw":
            for i in range(3):
                _add_box(weapon_node, Vector3(0.03, 0.4, 0.03), Vector3(float(i - 1) * 0.08, 0.2, 0.0), metal_mat)
        "none":
            pass
        _:
            # sword / katana
            _add_box(weapon_node, Vector3(0.06, 1.1, 0.02), Vector3(0.0, 0.6, 0.0), metal_mat)
            _add_box(weapon_node, Vector3(0.3, 0.06, 0.06), Vector3(0.0, 0.05, 0.0), gold_mat)


# ---------------- COMBAT ----------------
func try_attack(kind: String) -> bool:
    if state in LOCKED_STATES:
        return false
    if kind == "skill" and skill_cd > 0.0:
        return false
    state = "skill" if kind == "skill" else "attack"
    state_t = 0.0
    did_hit = false
    blocking = false
    current_attack = kind
    match kind:
        "punch":
            attack_dur = 0.32
            atk_damage = 60
        "kick":
            attack_dur = 0.42
            atk_damage = 95
        "skill":
            attack_dur = 0.65
            atk_damage = 230
            skill_cd = 5.0
        _:
            attack_dur = 0.3
            atk_damage = 50
    atk_damage = int(float(atk_damage) * float(cfg.get("dmg", 1.0)))
    sound_event.emit("skill" if kind == "skill" else "swing")
    return true


func take_damage(amount: int, from_x: float, heavy: bool) -> void:
    if state == "dead":
        return
    var dmg: int = amount
    if blocking:
        dmg = int(float(amount) * 0.15)
        sound_event.emit("block")
    else:
        state = "hit"
        state_t = 0.0
        combo += 1
        sound_event.emit("hit")
    hp = maxi(0, hp - dmg)
    hp_changed.emit(hp, max_hp)
    var dir: float = signf(global_position.x - from_x)
    if dir == 0.0:
        dir = 1.0
    var force: float = 9.0 if heavy else 5.0
    if blocking:
        force *= 0.3
    velocity.x = dir * force
    if hp <= 0:
        state = "dead"
        blocking = false
        died.emit()


func halt() -> void:
    if state == "walk" or state == "block":
        state = "idle"
    blocking = false


func _deal_damage() -> void:
    if opponent == null or not is_instance_valid(opponent):
        return
    var dx: float = opponent.global_position.x - global_position.x
    var reach: float = SKILL_RANGE if current_attack == "skill" else ATTACK_RANGE
    if absf(dx) <= reach and int(signf(dx)) == facing:
        opponent.call("take_damage", atk_damage, global_position.x, current_attack == "skill")


# ---------------- CONTROL (called by main.gd / AI) ----------------
func move_input(dir: float, delta: float, speed_mult: float = 1.0) -> void:
    if state in LOCKED_STATES:
        return
    if state == "block":
        state = "idle"
    blocking = false
    if dir != 0.0:
        state = "walk"
        velocity.x = dir * float(cfg.get("spd", 7.0)) * speed_mult
    else:
        if state == "walk":
            state = "idle"
        velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)


func block(delta: float) -> void:
    if state in LOCKED_STATES:
        return
    state = "block"
    blocking = true
    velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)


# ---------------- PROCESS ----------------
func _physics_process(delta: float) -> void:
    if state == "dead":
        mesh_root.rotation.x = minf(PI / 2.0, mesh_root.rotation.x + delta * 3.0)
        velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
        _apply_gravity(delta)
        move_and_slide()
        _clamp_to_arena()
        return

    skill_cd = maxf(0.0, skill_cd - delta)
    state_t += delta
    _apply_gravity(delta)
    _update_facing(delta)

    match state:
        "attack", "skill":
            _process_attack(delta)
        "hit":
            velocity.x = move_toward(velocity.x, 0.0, 25.0 * delta)
            torso.rotation.x = lerpf(torso.rotation.x, -0.35, minf(1.0, delta * 20.0))
            if state_t > 0.28:
                state = "idle"
        "block":
            velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
            _animate_block(delta)
        "walk":
            _animate_walk(delta)
        _:
            velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
            _animate_idle(delta)

    move_and_slide()
    _clamp_to_arena()


func _apply_gravity(delta: float) -> void:
    if is_on_floor():
        velocity.y = 0.0
    else:
        velocity.y -= GRAVITY * delta


func _clamp_to_arena() -> void:
    var p := global_position
    p.x = clampf(p.x, -ARENA_HALF_WIDTH, ARENA_HALF_WIDTH)
    p.z = 0.0
    global_position = p


func _update_facing(delta: float) -> void:
    if not (state in LOCKED_STATES) and opponent != null and is_instance_valid(opponent):
        var dx: float = opponent.global_position.x - global_position.x
        if absf(dx) > 0.05:
            facing = 1 if dx > 0.0 else -1
    var target_y: float = float(facing) * PI / 2.0
    mesh_root.rotation.y = lerp_angle(mesh_root.rotation.y, target_y, minf(1.0, delta * 14.0))


# ---------------- ANIMATION ----------------
func _process_attack(delta: float) -> void:
    var k: float = clampf(state_t / attack_dur, 0.0, 1.0)
    var sw: float = sin(k * PI)
    match current_attack:
        "kick":
            leg_r.rotation.x = -1.5 * sw
            torso.rotation.x = -0.15 * sw
            arm_r.rotation.x = 0.3 * sw
        "skill":
            arm_r.rotation.x = -2.6 * sw
            arm_l.rotation.x = -1.8 * sw
            weapon_node.rotation.x = 1.2 * sw
            torso.rotation.y = 0.5 * sw * float(facing)
            if k < 0.4:
                velocity.x = float(facing) * 4.0
        _:
            arm_r.rotation.x = -2.4 * sw
            weapon_node.rotation.x = 1.0 * sw
            torso.rotation.y = 0.4 * sw * float(facing)
    if k >= 0.42 and not did_hit:
        did_hit = true
        _deal_damage()
    if k < 1.0 and current_attack != "skill":
        velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
    if k >= 1.0:
        state = "idle"


func _animate_walk(delta: float) -> void:
    var t: float = Time.get_ticks_msec() / 1000.0
    var w: float = sin(t * 12.0)
    var back: float = signf(velocity.x) * float(facing)   # +1 forward, -1 backward
    if back == 0.0:
        back = 1.0
    var k: float = minf(1.0, delta * 10.0)
    leg_l.rotation.x = w * 0.7 * back
    leg_r.rotation.x = -w * 0.7 * back
    arm_l.rotation.x = -w * 0.4 * back
    arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.0, k)
    arm_r.rotation.x = w * 0.3 * back - 0.2
    weapon_node.rotation.x = lerpf(weapon_node.rotation.x, 0.0, k)
    torso.rotation.x = lerpf(torso.rotation.x, 0.0, k)
    torso.rotation.y = lerpf(torso.rotation.y, 0.0, k)
    cape.rotation.x = 0.35 + sin(t * 3.0) * 0.1


func _animate_idle(delta: float) -> void:
    var t: float = Time.get_ticks_msec() / 1000.0
    var k: float = minf(1.0, delta * 8.0)
    var breathe: float = sin(t * 2.0) * 0.06
    leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, k)
    leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, k)
    arm_l.rotation.x = lerpf(arm_l.rotation.x, breathe, k)
    arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.0, k)
    arm_r.rotation.x = lerpf(arm_r.rotation.x, breathe - 0.15, k)
    weapon_node.rotation.x = lerpf(weapon_node.rotation.x, 0.0, k)
    torso.rotation.x = lerpf(torso.rotation.x, 0.0, k)
    torso.rotation.y = lerpf(torso.rotation.y, 0.0, k)
    torso.position.y = 1.55 + sin(t * 2.2) * 0.02
    cape.rotation.x = 0.15 + sin(t * 2.5) * 0.08


func _animate_block(delta: float) -> void:
    var k: float = minf(1.0, delta * 15.0)
    arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.3, k)
    arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.8, k)
    arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.1, k)
    torso.rotation.x = lerpf(torso.rotation.x, 0.1, k)
