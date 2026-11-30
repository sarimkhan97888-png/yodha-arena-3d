# ai_controller.gd - Human-like fighting AI
# Levels 1-3: basic | 4-6: blocks & counters | 7-8: predicts movement | 9-10: reads blocks, near-impossible
extends Node

const FighterScript = preload("res://scripts/fighter.gd")

var ai_level: int = 1
var think_timer: float = 0.0
var decision: Dictionary = {"move": 0.0, "attack": "", "block": false, "dash": false}
var player_history: Array[float] = []   # recent player x positions, used for prediction
var reaction_time: float = 0.35         # seconds between decisions (lower = harder)
var aggression: float = 0.5
var patience: float = 0.5
var counter_queued: bool = false


func setup(level: int) -> void:
    ai_level = clampi(level, 1, 10)
    var f: float = float(ai_level) / 10.0
    reaction_time = lerpf(0.45, 0.08, f)
    aggression = lerpf(0.35, 0.95, f)
    patience = lerpf(0.6, 0.15, f)


# Returns the current decision. The attack entry is consumed so it fires only once.
func get_input(self_f: FighterScript, player_f: FighterScript, dt: float) -> Dictionary:
    think_timer -= dt
    player_history.append(player_f.global_position.x)
    if player_history.size() > 30:
        player_history.pop_front()

    if think_timer <= 0.0:
        think_timer = reaction_time * randf_range(0.8, 1.3)
        _make_decision(self_f, player_f)

    var out: Dictionary = decision.duplicate()
    decision["attack"] = ""
    return out


func _predict_player_x(current_x: float) -> float:
    if player_history.size() < 6:
        return current_x
    var last: int = player_history.size() - 1
    var vel: float = (player_history[last] - player_history[last - 5]) / 5.0
    return current_x + vel * 10.0   # look 10 frames ahead


func _make_decision(self_f: FighterScript, player_f: FighterScript) -> void:
    decision = {"move": 0.0, "attack": "", "block": false, "dash": false}
    var self_x: float = self_f.global_position.x
    var player_x: float = player_f.global_position.x
    var dist: float = absf(player_x - self_x)

    # LEVEL 7+: aim at where the player is GOING, not where they are
    var target_x: float = player_x
    if ai_level >= 7:
        target_x = _predict_player_x(player_x)
    var dir_to_player: float = signf(target_x - self_x)
    if dir_to_player == 0.0:
        dir_to_player = signf(player_x - self_x)

    # follow-up after a successful block (level 6+)
    if counter_queued:
        counter_queued = false
        if dist < 3.0:
            decision["attack"] = "punch" if randf() < 0.5 else "kick"
            return

    # block when the player is attacking nearby
    var player_attacking: bool = player_f.state == "attack" or player_f.state == "skill"
    if player_attacking and dist < 3.2 and randf() < (0.25 + float(ai_level) * 0.07):
        decision["block"] = true
        if ai_level >= 6 and randf() < 0.5:
            counter_queued = true
            think_timer = 0.3   # re-think quickly so the counter lands
        return

    # LEVEL 9+: punish a blocking player (skill breaks the guard)
    if ai_level >= 9 and player_f.blocking and dist < 2.6:
        decision["attack"] = "skill" if self_f.skill_cd <= 0.0 else "kick"
        return

    if dist > 3.2:
        # far: approach, dash, or jump-in poke
        decision["move"] = dir_to_player
        if ai_level >= 5 and dist > 5.0 and randf() < 0.3:
            decision["dash"] = true
        if ai_level >= 8 and dist < 5.0 and randf() < 0.2:
            decision["attack"] = "kick"
    elif dist > 1.8:
        # mid range: approach, poke, skill, or bait
        var r: float = randf()
        if r < aggression * 0.5:
            decision["move"] = dir_to_player
        elif r < aggression * 0.7:
            decision["attack"] = "punch"
        elif r < aggression * 0.8 and self_f.skill_cd <= 0.0:
            decision["attack"] = "skill"
        else:
            decision["move"] = -dir_to_player * 0.5
    else:
        # close range: mixups
        var r: float = randf()
        if r < aggression * 0.35:
            decision["attack"] = "punch"
        elif r < aggression * 0.6:
            decision["attack"] = "kick"
        elif r < aggression * 0.72 and self_f.skill_cd <= 0.0:
            decision["attack"] = "skill"
        elif r < aggression * 0.85:
            decision["move"] = -dir_to_player
        else:
            decision["block"] = randf() < 0.5

    # LEVEL 10: punish whiffed attacks instantly
    if ai_level >= 10 and player_attacking and dist > 2.5:
        decision["move"] = dir_to_player
        decision["attack"] = "kick"
