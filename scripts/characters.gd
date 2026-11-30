extends Node
class_name Characters

static func get_roster() -> Dictionary:
	return {
		"Yodha": {
			"max_hp": 120.0,
			"speed": 6.5,
			"attack_power": 18.0,
			"color": Color(0.95, 0.35, 0.2)
		},
		"Vajra": {
			"max_hp": 150.0,
			"speed": 4.8,
			"attack_power": 24.0,
			"color": Color(0.2, 0.65, 0.95)
		},
		"Chhaya": {
			"max_hp": 100.0,
			"speed": 8.0,
			"attack_power": 15.0,
			"color": Color(0.65, 0.3, 0.9)
		}
	}
