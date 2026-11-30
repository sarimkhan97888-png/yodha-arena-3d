# characters.gd - 20 fighters, unlock levels: 1 (free), 10, 20, 30 ...
# Used through a preload constant (no class_name) so it works without an editor import pass.
extends RefCounted

const CHARACTERS: Array = [
    {"id": 0, "name": "WUKONG", "unlock": 1, "hp": 1000, "dmg": 1.0, "spd": 7.0, "style": "monkey", "color": Color(0.85, 0.55, 0.25), "weapon": "staff"},
    {"id": 1, "name": "RAJPUT", "unlock": 10, "hp": 1100, "dmg": 1.1, "spd": 6.5, "style": "sword", "color": Color(0.75, 0.15, 0.15), "weapon": "sword"},
    {"id": 2, "name": "NINJA", "unlock": 20, "hp": 900, "dmg": 1.3, "spd": 8.5, "style": "stealth", "color": Color(0.1, 0.1, 0.15), "weapon": "katana"},
    {"id": 3, "name": "VIKING", "unlock": 30, "hp": 1300, "dmg": 1.2, "spd": 5.5, "style": "brute", "color": Color(0.4, 0.5, 0.6), "weapon": "axe"},
    {"id": 4, "name": "SPARTAN", "unlock": 40, "hp": 1200, "dmg": 1.15, "spd": 6.8, "style": "spear", "color": Color(0.8, 0.7, 0.3), "weapon": "spear"},
    {"id": 5, "name": "SAMURAI", "unlock": 50, "hp": 1050, "dmg": 1.35, "spd": 7.2, "style": "katana", "color": Color(0.6, 0.1, 0.1), "weapon": "katana"},
    {"id": 6, "name": "GLADIATOR", "unlock": 60, "hp": 1150, "dmg": 1.25, "spd": 6.2, "style": "brute", "color": Color(0.7, 0.45, 0.2), "weapon": "sword"},
    {"id": 7, "name": "MONK", "unlock": 70, "hp": 950, "dmg": 1.4, "spd": 8.0, "style": "fist", "color": Color(0.9, 0.85, 0.7), "weapon": "none"},
    {"id": 8, "name": "ASSASSIN", "unlock": 80, "hp": 850, "dmg": 1.6, "spd": 9.0, "style": "stealth", "color": Color(0.2, 0.15, 0.3), "weapon": "dagger"},
    {"id": 9, "name": "WARLORD", "unlock": 90, "hp": 1400, "dmg": 1.3, "spd": 5.8, "style": "brute", "color": Color(0.5, 0.2, 0.2), "weapon": "hammer"},
    {"id": 10, "name": "GOD OF WAR", "unlock": 100, "hp": 1500, "dmg": 1.5, "spd": 6.0, "style": "god", "color": Color(0.9, 0.3, 0.1), "weapon": "axe"},
    {"id": 11, "name": "SHADOW", "unlock": 15, "hp": 800, "dmg": 1.45, "spd": 9.5, "style": "stealth", "color": Color(0.05, 0.05, 0.1), "weapon": "katana"},
    {"id": 12, "name": "BERSERKER", "unlock": 25, "hp": 1250, "dmg": 1.35, "spd": 6.4, "style": "brute", "color": Color(0.6, 0.25, 0.1), "weapon": "axe"},
    {"id": 13, "name": "RANI LAXMI", "unlock": 35, "hp": 1000, "dmg": 1.3, "spd": 7.8, "style": "sword", "color": Color(0.9, 0.5, 0.6), "weapon": "sword"},
    {"id": 14, "name": "SHAOLIN", "unlock": 45, "hp": 920, "dmg": 1.5, "spd": 8.8, "style": "fist", "color": Color(0.85, 0.8, 0.4), "weapon": "staff"},
    {"id": 15, "name": "KNIGHT", "unlock": 55, "hp": 1350, "dmg": 1.2, "spd": 5.6, "style": "sword", "color": Color(0.55, 0.6, 0.7), "weapon": "sword"},
    {"id": 16, "name": "DEMON", "unlock": 65, "hp": 1100, "dmg": 1.55, "spd": 7.4, "style": "demon", "color": Color(0.5, 0.05, 0.05), "weapon": "claw"},
    {"id": 17, "name": "CELESTIAL", "unlock": 75, "hp": 980, "dmg": 1.6, "spd": 8.2, "style": "god", "color": Color(0.7, 0.85, 1.0), "weapon": "staff"},
    {"id": 18, "name": "BEAST", "unlock": 85, "hp": 1450, "dmg": 1.4, "spd": 6.6, "style": "brute", "color": Color(0.4, 0.3, 0.2), "weapon": "claw"},
    {"id": 19, "name": "YODHA PRIME", "unlock": 95, "hp": 1600, "dmg": 1.7, "spd": 7.6, "style": "god", "color": Color(1.0, 0.85, 0.2), "weapon": "sword"},
]


static func get_character(id: int) -> Dictionary:
    for c in CHARACTERS:
        if int(c["id"]) == id:
            return c
    return CHARACTERS[0]


# Returns the ids of every character unlocked once the player has reached `level`.
static func get_unlocked(level: int) -> Array:
    var out: Array = []
    for c in CHARACTERS:
        if int(c["unlock"]) <= level:
            out.append(int(c["id"]))
    return out


# Enemy stats scale with the level. AI level goes 1 (easy) .. 10 (near impossible).
@warning_ignore("integer_division")
static func enemy_for_level(level: int) -> Dictionary:
    var idx: int = clampi((level - 1) / 5, 0, CHARACTERS.size() - 1)
    var c: Dictionary = CHARACTERS[idx].duplicate()
    var steps: float = float(level - 1)
    c["hp"] = int(float(c["hp"]) * (1.0 + steps * 0.02))
    c["dmg"] = float(c["dmg"]) * (1.0 + steps * 0.015)
    c["spd"] = float(c["spd"]) * (1.0 + steps * 0.004)
    c["ai_level"] = clampi(level / 10, 1, 10)
    return c
