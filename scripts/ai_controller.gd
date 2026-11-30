# ai_controller.gd — Human-like fighting AI
# Levels 1-3: basic | 4-6: blocks & counters | 7-8: predicts movement | 9-10: reads inputs, near-impossible
class_name AIController
extends Node

var ai_level: int = 1
var think_timer: float = 0.0
var decision: Dictionary = {"move":0, "attack":"", "block":false, "dash":false}
var player_history: Array = []       # last player positions for prediction
var reaction_time: float = 0.35      # seconds (lower = harder)
var aggression: float = 0.5
var patience: float = 0.5

func setup(level: int):
	ai_level = clampi(level, 1, 10)
	reaction_time = lerpf(0.45, 0.08, ai_level / 10.0)   # lvl1: slow, lvl10: instant
	aggression = lerpf(0.35, 0.95, ai_level / 10.0)
	patience = lerpf(0.6, 0.15, ai_level / 10.0)

func get_input(self_f, player_f, dt: float) -> Dictionary:
	think_timer -= dt
	# record player movement history (for prediction)
	player_history.append(player_f.x)
	if player_history.size() > 30:
		player_history.pop_front()

	if think_timer <= 0:
		think_timer = reaction_time * randf_range(0.8, 1.3)
		_make_decision(self_f, player_f)

	return decision

func _predict_player_x() -> float:
	# linear prediction from history
	if player_history.size() < 5:
		return player_history[-1] if player_history.size() > 0 else 0.0
	var vel = (player_history[-1] - player_history[-6]) / 5.0
	return player_history[-1] + vel * 10.0   # predict 10 frames ahead

func _make_decision(self_f, player_f):
	decision = {"move":0, "attack":"", "block":false, "dash":false}
	var dist = abs(player_f.x - self_f.x)
	var dir_to_player = sign(player_f.x - self_f.x)

	# LEVEL 7+: predict where player is GOING and intercept
	var target_x = player_f.x
	if ai_level >= 7:
		target_x = _predict_player_x()

	# blocking: if player is attacking and close
	if player_f.state == "attack" and dist < 3.0 and randf() < (0.25 + ai_level * 0.07):
		decision.block = true
		if ai_level >= 6 and randf() < 0.35:
			# counter-attack right after block
			decision.attack = ["punch","kick"].pick_random()
		return

	# LEVEL 9+: read player block — grab/attack breaks guard
	if ai_level >= 9 and player_f.blocking and dist < 2.5:
		decision.attack = "skill" if self_f.skill_cd <= 0 else "kick"
		return

	# spacing
	if dist > 3.2:
		# approach or dash
		if ai_level >= 5 and dist > 5.0 and randf() < 0.3:
			decision.dash = true
		decision.move = dir_to_player
		# occasional jump-in attack at high level
		if ai_level >= 8 and dist < 5.0 and randf() < 0.2:
			decision.attack = "kick"
	elif dist > 1.8:
		# mid range: approach or poke
		var r = randf()
		if r < aggression * 0.5:
			decision.move = dir_to_player
		elif r < aggression * 0.7:
			decision.attack = "punch"
		elif r < aggression * 0.8 and self_f.skill_cd <= 0:
			decision.attack = "skill"
		else:
			decision.move = -dir_to_player * 0.5   # bait
	else:
		# close range: attack mixups
		var r = randf()
		if r < aggression * 0.35:
			decision.attack = "punch"
		elif r < aggression * 0.6:
			decision.attack = "kick"
		elif r < aggression * 0.72 and self_f.skill_cd <= 0:
			decision.attack = "skill"
		elif r < aggression * 0.85:
			decision.move = -dir_to_player   # back off
		else:
			decision.block = randf() < 0.5

	# LEVEL 10: frame-perfect whiff punish
	if ai_level >= 10 and player_f.state == "attack" and dist > 2.5:
		decision.move = dir_to_player
		decision.attack = "kick"
