import base64, json, os, sys, urllib.request, urllib.error, pathlib
keys = [os.environ.get(f"ELEVENLABS_API_KEY_{i}") for i in range(1, 9)]
keys = [k for k in keys[3:] if k]  # only the unused keys 4-8; keys 1-3 stay untouched
NAME = "Factonic Narrator"
DESC = ("A native Hindi speaking Indian man in his thirties. Natural, human, conversational mystery storyteller. "
        "Warm, slightly deep, very clear diction, confident pace with suspenseful pauses. Studio quality, close mic, no noise.")
SAMPLE = ("\u0938\u094b\u091a\u093f\u090f, \u090f\u0915 \u0939\u0935\u093e\u0908 \u091c\u0939\u093e\u091c\u093c \u0906\u0938\u092e\u093e\u0928 \u092e\u0947\u0902 \u0909\u0921\u093c\u093e, \u0914\u0930 \u092b\u093f\u0930 \u0915\u092d\u0940 \u0928\u0939\u0940\u0902 \u0932\u094c\u091f\u093e\u0964 "
          "\u0928 \u0915\u094b\u0908 \u092e\u0932\u092c\u093e \u092e\u093f\u0932\u093e, \u0928 \u0915\u094b\u0908 \u0928\u093f\u0936\u093e\u0928\u0964 \u0906\u0916\u093f\u0930 \u0909\u0938 \u0930\u093e\u0924 \u0939\u0941\u0906 \u0915\u094d\u092f\u093e \u0925\u093e? \u0906\u0907\u090f, \u0936\u0941\u0930\u0942 \u0938\u0947 \u0938\u092e\u091d\u0924\u0947 \u0939\u0948\u0902\u0964")
def api(key, url, body=None):
    r = urllib.request.Request("https://api.elevenlabs.io" + url, data=json.dumps(body).encode() if body else None,
        headers={"xi-api-key": key, "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(r, timeout=120))
def pick_voice():
    global keys
    for n, k in enumerate(keys):
        try:
            v = [x for x in api(k, "/v1/voices")["voices"] if x["name"] == NAME]
            if v: keys = [k]; return v[0]["voice_id"]
        except urllib.error.HTTPError as e:
            print("unused key", n + 4, "list HTTP", e.code, e.read()[:200])
    for n, k in enumerate(keys):
        try:
            pv = api(k, "/v1/text-to-voice/design", {"voice_description": DESC, "text": SAMPLE, "model_id": "eleven_ttv_v3"})["previews"]
            pathlib.Path("eleven/out").mkdir(exist_ok=True)
            for i, p in enumerate(pv): pathlib.Path(f"eleven/out/preview_{i}.mp3").write_bytes(base64.b64decode(p["audio_base_64"]))
            vid = api(k, "/v1/text-to-voice", {"voice_name": NAME, "voice_description": DESC, "generated_voice_id": pv[0]["generated_voice_id"]})["voice_id"]
            print("designed voice on key", n + 4, vid); keys = [k]; return vid
        except urllib.error.HTTPError as e:
            print("key", n + 4, "design HTTP", e.code, e.read()[:200])
    sys.exit("no voice could be created")
S = json.load(open("eleven/story.json")); V3 = S.get("model") == "eleven_v3"
ST = {"fear": (.35, .45), "tense": (.40, .40), "shock": (.30, .55), "climax": (.25, .65),
      "calm": (.55, .25), "reflect": (.50, .35), "love": (.50, .35)}
out = pathlib.Path("eleven/out"); out.mkdir(exist_ok=True)
flat = [(l["id"], i, p[0], l["mood"]) for l in S["lines"] for i, p in enumerate(l["ph"])]
VOICE = os.environ.get("EL_VOICE") or pick_voice()
start = 0
def call(key, text, mood, prev, nxt):
    stab, sty = ST.get(mood, (.45, .35))
    if V3:
        body = {"text": text, "model_id": "eleven_v3", "voice_settings": {"stability": 0.5, "similarity_boost": .85, "style": 0.15, "use_speaker_boost": True}}
        if False: pass
    else:
      body = {"text": text, "model_id": "eleven_multilingual_v2",
            "voice_settings": {"stability": stab, "similarity_boost": .8, "style": sty, "use_speaker_boost": True, "speed": float(os.environ.get("EL_SPEED", "1.12"))}}
    if prev and not V3: body["previous_text"] = prev
    if nxt and not V3: body["next_text"] = nxt
    r = urllib.request.Request(f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=mp3_44100_128",
        data=json.dumps(body).encode(), headers={"xi-api-key": key, "Content-Type": "application/json"})
    return urllib.request.urlopen(r, timeout=90).read()
ok = True
for n, (lid, i, text, mood) in enumerate(flat):
    prev = flat[n-1][2] if n else None; nxt = flat[n+1][2] if n+1 < len(flat) else None
    done = False
    for off in range(len(keys)):
        k = keys[(start + off) % len(keys)]
        try:
            (out / f"{lid}_{i}.mp3").write_bytes(call(k, text, mood, prev, nxt)); done = True; break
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
