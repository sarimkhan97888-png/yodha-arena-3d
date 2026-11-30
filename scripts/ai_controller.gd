extends Node
class_name AIController

@export var self_fighter_path: NodePath
@export var target_fighter_path: NodePath

var self_fighter: Fighter
var target_fighter: Fighter

func _ready() -> void:
	if self_fighter_path != NodePath():
		self_fighter = get_node_or_null(self_fighter_path) as Fighter
	if target_fighter_path != NodePath():
		target_fighter = get_node_or_null(target_fighter_path) as Fighter

func bind_fighters(me: Fighter, enemy: Fighter) -> void:
	self_fighter = me
	target_fighter = enemy

func _physics_process(delta: float) -> void:
	if self_fighter == null or target_fighter == null:
		return
	if self_fighter.hp <= 0.0 or target_fighter.hp <= 0.0:
		return

	var dist := self_fighter.global_position.distance_to(target_fighter.global_position)
	if dist > self_fighter.attack_range * 0.85:
		self_fighter.move_towards_target(target_fighter.global_position, delta)
	else:
		self_fighter.velocity.x = 0.0
		self_fighter.velocity.z = 0.0
		self_fighter.try_attack(target_fighter)
