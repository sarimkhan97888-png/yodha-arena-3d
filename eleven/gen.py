import json, os, sys, urllib.request, urllib.error, pathlib
keys = [os.environ.get(f"ELEVENLABS_API_KEY_{i}") for i in range(1, 9)]
keys = [k for k in keys[3:] if k]  # only the unused keys 4-8; keys 1-3 stay untouched
S = json.load(open("eleven/story.json")); V3 = S.get("model") == "eleven_v3"
ST = {"fear": (.35, .45), "tense": (.40, .40), "shock": (.30, .55), "climax": (.25, .65),
      "calm": (.55, .25), "reflect": (.50, .35), "love": (.50, .35)}
out = pathlib.Path("eleven/out"); out.mkdir(exist_ok=True)
flat = [(l["id"], i, p[0], l["mood"]) for l in S["lines"] for i, p in enumerate(l["ph"])]
VOICE = os.environ.get("EL_VOICE", "nPczCjzI2devNBz1zQrb")  # premade "Brian", works on free plan API
start = 0
VOICES = {l["id"]: l.get("voice") or VOICE for l in S["lines"]}
def call(key, text, mood, prev, nxt, voice=VOICE):
    stab, sty = ST.get(mood, (.45, .35))
    if V3:
        body = {"text": text, "model_id": "eleven_v3", "voice_settings": {"stability": 0.5, "similarity_boost": .85, "style": 0.15, "use_speaker_boost": True}}
        if False: pass
    else:
      body = {"text": text, "model_id": "eleven_multilingual_v2",
            "voice_settings": {"stability": stab, "similarity_boost": .8, "style": sty, "use_speaker_boost": True, "speed": float(os.environ.get("EL_SPEED", "1.12"))}}
    if prev and not V3: body["previous_text"] = prev
    if nxt and not V3: body["next_text"] = nxt
    r = urllib.request.Request(f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128",
        data=json.dumps(body).encode(), headers={"xi-api-key": key, "Content-Type": "application/json"})
    return urllib.request.urlopen(r, timeout=90).read()
ok = True
for n, (lid, i, text, mood) in enumerate(flat):
    prev = flat[n-1][2] if n else None; nxt = flat[n+1][2] if n+1 < len(flat) else None
    done = False
    for off in range(len(keys)):
        k = keys[(start + off) % len(keys)]
        try:
            (out / f"{lid}_{i}.mp3").write_bytes(call(k, text, mood, prev, nxt, VOICES[lid])); done = True; break
        except urllib.error.HTTPError as e:
            print(lid, i, "unused key #", off, "HTTP", e.code, e.read()[:120]); continue
        except Exception as e:
            print(lid, i, "err", e); continue
    if not done: ok = False
    print(lid, i, "ok" if done else "FAILED")
for j, k in enumerate(keys, 1):
    try:
        r = urllib.request.Request("https://api.elevenlabs.io/v1/user/subscription", headers={"xi-api-key": k})
        d = json.load(urllib.request.urlopen(r, timeout=20)); print("unused key #", j, "used", d["character_count"], "of", d["character_limit"])
    except Exception as e: print("key", j, "usage err", e)
sys.exit(0 if ok else 1)
