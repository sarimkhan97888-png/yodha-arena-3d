# Yodha Arena 3D

3D side-view fighting game for **Godot 4.2.2** (GL Compatibility renderer, Android-ready).

- 100 levels, 20 fighters (Wukong is free, others unlock as you progress)
- Human-like AI that gets smarter with the level (blocks, counters, predicts, punishes)
- Procedural sound effects (no audio files) and on-screen touch controls

## Controls

| Action | Keyboard | Touch |
|---|---|---|
| Move | A / D or arrows | < / > |
| Punch | J | PUNCH |
| Kick | K | KICK |
| Skill | L | SKILL |
| Block | U | BLOCK |
| Start / next | ENTER | FIGHT |
| Change fighter (menu) | Left / Right | < / > |

## Run

Open the folder in Godot 4.2.2 and press F5. The main scene is `res://scenes/main.tscn`.

## Android APK

**Locally:** install the 4.2.2 export templates, set the Android SDK + debug keystore in
Editor Settings, then Project > Export > Android, or:

```bash
godot --headless --export-debug "Android"
```

**GitHub Actions:** push this project to a GitHub repo. `.github/workflows/build.yml`
builds `build/YodhaArena3D.apk` and uploads it as the `YodhaArena3D-apk` artifact.

## Layout

```
project.godot
export_presets.cfg
scenes/main.tscn
scripts/main.gd  fighter.gd  characters.gd  ai_controller.gd
assets/icons/icon.png
.github/workflows/build.yml
```
