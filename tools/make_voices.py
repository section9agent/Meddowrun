#!/usr/bin/env python3
"""Pre-render every spoken line in the game to a small .ogg file in voices/.

Speech comes from Piper (pip install piper-tts) with the LibriTTS voice model
(voice-en-us-libritts-high from Piper's v0.0.2 release on GitHub, 904 speakers,
CC BY 4.0). Pass the model with --model path/to/en-us-libritts-high.onnx.
Without a model it falls back to ffmpeg's built-in "flite" voices (stiffer).
Each figure has its own speaker, pace, looseness and pauses, then ffmpeg shapes
pitch and formants and lays on the Fold voice (FOLD_VOICE below): vowels pulled a
little lower, the 2.5 kHz presence and everything above 6.5 kHz turned down, and a
fast three-voice chorus, so every line comes out doubled and slightly unclean.
These numbers were matched to measurements of Emmanuel's Fold screen recordings
(Dec 13): pitch, formants, how clean the pitch is, and the level in each octave.
Only the short, small-room reverb is left to the game, on its Voice and PA buses.

A file is named after the md5 of "profile|text", which is how voice.gd finds it.
Lines are found in the scripts by themselves (see collect()); lines built in a
variable first are listed by hand in LINES. If you change a line, run this again:
    python3 tools/make_voices.py
Needs an ffmpeg built with libflite (most Linux builds are).
"""
import hashlib, os, re, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "voices")

# How each kind of figure is shaped. formant "shifted" moves the vowels with the
# pitch; "preserved" keeps them, which sounds deep but strangely unchanged.
# speaker: LibriTTS speaker id (picked by pitch and how lively the voice moves).
# length: slower above 1. noise: how loose and lively the delivery is. noise_w: how
# uneven the timing is. pause: silence between sentences. voice: Flite fallback.
PROFILES = {
    # The ceiling: a calm, warm woman, a little too unhurried.
    "pa":      {"speaker": 180, "length": 1.16, "noise": 0.6, "noise_w": 0.7, "pause": 0.65,
                "voice": "slt", "pitch": 0.97, "tempo": 1.0, "formant": "shifted", "extra": ""},
    # The Hostess: warm and gentle, quietly delighted, pitched a hair too high.
    "hostess": {"speaker": 603, "length": 1.12, "noise": 0.66, "noise_w": 0.8, "pause": 0.55,
                "voice": "slt", "pitch": 1.02, "tempo": 1.0, "formant": "shifted", "extra": ""},
    # The speaking busts (and passers-by): a real, worried person, a little far away.
    "clerk":   {"speaker": 828, "length": 1.06, "noise": 0.72, "noise_w": 0.9, "pause": 0.6,
                "voice": "rms", "pitch": 1.0, "tempo": 1.0, "formant": "shifted",
                "extra": ",highpass=f=160,acompressor=threshold=0.25:ratio=3"},
    # Ushers, hermits and gardeners: a low, kindly man, unhurried.
    "usher":   {"speaker": 648, "length": 1.2, "noise": 0.7, "noise_w": 0.8, "pause": 0.6,
                "voice": "rms", "pitch": 0.96, "tempo": 1.0, "formant": "shifted", "extra": ""},
    # The children: a soft, bright voice pitched up, quietly sure of itself.
    "child":   {"speaker": 315, "length": 1.02, "noise": 0.72, "noise_w": 0.9, "pause": 0.5,
                "voice": "slt", "pitch": 1.16, "tempo": 1.0, "formant": "shifted", "extra": ""},
    # The Lamplighter: very low and slow, the pitch dropped but the vowels left alone.
    "tall":    {"speaker": 342, "length": 1.3, "noise": 0.5, "noise_w": 0.6, "pause": 0.8,
                "voice": "rms", "pitch": 0.88, "tempo": 1.0, "formant": "preserved", "extra": ""},
    # You, answering "Unfold": quiet and close, a little lower than you expect.
    "self":    {"speaker": 180, "length": 1.25, "noise": 0.5, "noise_w": 0.6, "pause": 0.5,
                "voice": "slt", "pitch": 0.9, "tempo": 1.0, "formant": "preserved",
                "extra": ",lowpass=f=5200"},
}

# The Fold voice, laid on every line after the profile's own shaping.
FOLD_EQ = ("lowshelf=f=180:g=-4,equalizer=f=2500:t=q:w=1:g=-5,highshelf=f=6500:g=-14")
FOLD_CHORUS = "chorus=0.8:0.9:11|16|23:0.8|0.75|0.7:5.5|7.1|3.3:4|3.5|5"
# Vowels a little lower without changing the pitch: shift both down, then the pitch back.
FORMANT_DROP = 0.93

LINES = [
    ("pa", "Emerge."),
    ("pa", "Welcome to Commonplace, little one. The Grand Votive is so very proud of you for waking. Someone will be with you shortly."),
    ("self", "Unfold."),
    ("self", "No, you cannot."),
    ("pa", "Skye Mall is now boarding. Please stand on the right, and rise above the clouds."),
    ("pa", "Time's up. Back to work. This car descends to Seafold. Please hold the rail, and mind the wet."),
    ("pa", "Please float with the current. The current knows where you are going."),
    ("pa", "Thank you. The way is lit. Hold the glow."),
    ("pa", "Welcome back."),
    ("pa", "Thank you for your patience. Your patience has been noted."),
    ("pa", "Please keep to the lit path. The path is for you."),
    ("pa", "The garden is open late tonight. It is always late tonight."),
    ("pa", "Please join the circle."),
    ("pa", "Please mind the lamps. The lamps are minding you."),
    ("pa", "The shuttle will lead you. Please do not wave."),
    ("clerk", "Oh. Emerge."),
    ("clerk", "You still sound like yourself."),
    ("clerk", "Don't drink the Sacred Indigo at the thresholds. It calms the rooms, but it takes your memories. The natural kind under Thundertop gives them back."),
    ("clerk", "Gather the glows. Nine. Your star seed needs their light, or the Ghoulith won't rise."),
    ("clerk", "In the Everhalls, give your star seed to the orange robes. Then say Meadow Run. Nobody remembers to."),
    ("hostess", "You still carry your own light. How unusual. How lovely."),
    ("hostess", "Do sit, whenever you like. Everyone does, in the end."),
    ("hostess", "This face? A traveler gave it to me. Travelers are so generous."),
    ("hostess", "Welcome to Meridian Conclave. Your purpose is being processed."),
    ("hostess", "Files are kept upstairs. Please follow your colour. Yours is lilac, I think."),
    ("hostess", "Take a number if you like. Everyone is number zero today."),
    ("hostess", "There you are. Let me stamp that for you."),
    ("tall", "The lamps are for the Ghoulith. It sleeps until a star seed looks at it. Not yet."),
]


# Words the speech engine would say oddly, spelled the way they should sound.
SAY_AS = {
    "Everhalls": "Ever halls",
    "Foldren": "Fold ren",
    "Ghoulith": "Ghoo lith",
    "Zyra": "Zeera",
    "Kyron": "Kai ron",
    "Evapopark": "Evapo park",
    "Seafold": "Sea fold",
    "Lumenara": "Loo men ara",
    "Votive": "Voe tiv",
}


def strings_and_args(src, start):
    """From the '(' at src[start], return (top-level args as raw text list, end index)."""
    depth = 0; i = start; args = []; cur = ""
    while i < len(src):
        ch = src[i]
        if ch == '"':
            j = i + 1
            while src[j] != '"':
                j += 2 if src[j] == "\\" else 1
            cur += src[i:j + 1]; i = j + 1; continue
        if ch in "([{":
            depth += 1
            if depth > 1: cur += ch
        elif ch in ")]}":
            depth -= 1
            if depth == 0:
                args.append(cur.strip()); return args, i
            cur += ch
        elif ch == "," and depth == 1:
            args.append(cur.strip()); cur = ""
        elif ch == "#" and depth >= 1:
            while src[i] != "\n": i += 1
            continue
        else:
            if depth >= 1: cur += ch
        i += 1
    return args, i

LIT = re.compile(r'^"((?:[^"\\]|\\.)*)"$')
def lit(a):
    m = LIT.match(a.strip())
    if not m: return None
    return m.group(1).encode().decode("unicode_escape").encode("latin-1").decode("utf-8")

def all_lits(a):
    return [lit('"' + m + '"') for m in re.findall(r'"((?:[^"\\]|\\.)*)"', a)]

def collect(scripts_dir):
    """Every line the scripts speak with a literal string: talkers, say, announcements,
    area and exit lines, seats, speaking busts and intro lines."""
    out = []
    for name in sorted(os.listdir(scripts_dir)):
        if not name.endswith(".gd"): continue
        src = open(os.path.join(scripts_dir, name), encoding="utf-8").read()
        consts = {}
        for m in re.finditer(r'const (\w+) := \[', src):
            args, _ = strings_and_args(src, m.end() - 1)
            consts[m.group(1)] = args
        for m in re.finditer(r'(?<![\w.])(func )?(talker|say|announce|area|_zone|exit_at|seat|speaking_bust|level_exit|_announce)\(|main\.call\("(announce|speak)"|intro_line = "', src):
            if m.group(1): continue
            fn = m.group(2) or m.group(3) or "intro"
            if fn == "intro":
                l = lit(src[m.end() - 1:src.index("\n", m.end())])
                if l: out.append(("pa", l))
                continue
            p = m.end() - 1 if not m.group(3) else src.index("(", m.start())
            args, _ = strings_and_args(src, p)
            if m.group(3):
                args = args[1:]
            if fn == "talker":
                prof = lit(args[3]) if len(args) > 3 else "hostess"
                lines = all_lits(args[2]) if args[2].startswith("[") else [lit(x) for x in consts.get(args[2], [])]
                out += [(prof, x) for x in lines if x]
            elif fn in ("say", "speak"):
                if len(args) > 3 and lit(args[3]):
                    t = lit(args[2])
                    if t: out.append((lit(args[3]), t))
                    elif args[2].split("[")[0] in consts:
                        out += [(lit(args[3]), lit(x)) for x in consts[args[2].split("[")[0]] if lit(x)]
            elif fn in ("announce", "_announce"):
                if args and lit(args[0]): out.append(("pa", lit(args[0])))
            elif fn in ("area", "_zone"):
                tops = [lit(a) for a in args[1:]]
                out += [("pa", x) for x in tops if x]
            elif fn in ("exit_at", "seat", "level_exit"):
                out += [("pa", lit(a)) for a in args if lit(a)]
            elif fn == "speaking_bust":
                if len(args) > 2:
                    out += [("clerk", x) for x in all_lits(args[2])]
    # A line that opens with the call "Emerge." is spoken in two parts: the call,
    # then (after you answer "Unfold.") the rest. See emerge_rest() in level_base.gd.
    split = []
    for prof, text in out:
        if text.startswith("Emerge."):
            rest = text[7:].strip()
            if rest.startswith("Unfold."):
                rest = rest[7:].strip()
            split.append((prof, "Emerge."))
            if rest:
                split.append((prof, rest))
        else:
            split.append((prof, text))
    out = split
    seen = set(); res = []
    for k in out:
        if k not in seen and k[1].strip():
            seen.add(k); res.append(k)
    return res


def piper_wav(model, profile: dict, text: str, out_wav: str) -> None:
    import wave
    from piper.config import SynthesisConfig
    cfg = SynthesisConfig(speaker_id=profile["speaker"], length_scale=profile["length"],
                          noise_scale=profile["noise"], noise_w_scale=profile["noise_w"])
    silence = b"\x00\x00" * int(model.config.sample_rate * profile["pause"])
    with wave.open(out_wav, "wb") as w:
        first = True
        for chunk in model.synthesize(text, cfg):
            if first:
                w.setnchannels(1); w.setsampwidth(2); w.setframerate(chunk.sample_rate)
                first = False
            else:
                w.writeframes(silence)
            w.writeframes(chunk.audio_int16_bytes)


def main() -> int:
    model = None
    if "--model" in sys.argv:
        from piper import PiperVoice
        model = PiperVoice.load(sys.argv[sys.argv.index("--model") + 1])
    scripts = ""
    for name in os.listdir(os.path.join(ROOT, "scripts")):
        if name.endswith(".gd"):
            scripts += open(os.path.join(ROOT, "scripts", name), encoding="utf-8").read()
    missing = [t for _, t in LINES if t not in scripts]
    if missing:
        print("These lines are not in the scripts any more (fix LINES):", *missing, sep="\n  ")
        return 1
    every = list(LINES)
    for item in collect(os.path.join(ROOT, "scripts")):
        if item not in every and item[0] in PROFILES:
            every.append(item)
    os.makedirs(OUT, exist_ok=True)
    keep = set()
    only_new = "--new" in sys.argv
    for profile, text in every:
        p = PROFILES[profile]
        name = hashlib.md5((profile + "|" + text).encode("utf-8")).hexdigest() + ".ogg"
        keep.add(name)
        if only_new and os.path.exists(os.path.join(OUT, name)):
            continue
        spoken = text
        for word, sound in SAY_AS.items():
            spoken = re.sub(word, sound, spoken)
        if p["formant"] == "shifted":
            shape = (f"rubberband=pitch={p['pitch'] * FORMANT_DROP:.4f}:tempo={p['tempo']}:formant=shifted"
                     f",rubberband=pitch={1.0 / FORMANT_DROP:.4f}:formant=preserved")
        else:
            shape = f"rubberband=pitch={p['pitch']}:tempo={p['tempo']}:formant=preserved"
        chain = (f"aresample=44100,{shape},highpass=f=80{p['extra']},{FOLD_EQ},{FOLD_CHORUS}"
                 f",apad=pad_dur=0.3,loudnorm=I=-18:TP=-2,aresample=22050")
        tmp = tempfile.mkdtemp()
        if model is not None:
            src = os.path.join(tmp, "line.wav")
            piper_wav(model, p, spoken, src)
            source = ["-i", src]
        else:
            txt = os.path.join(tmp, "line.txt")
            with open(txt, "w", encoding="utf-8") as f:
                f.write(spoken)
            source = ["-f", "lavfi", "-i", f"flite=textfile={txt}:voice={p['voice']}"]
        cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *source,
               "-af", chain, "-ac", "1", "-c:a", "libvorbis", "-q:a", "3",
               os.path.join(OUT, name)]
        subprocess.run(cmd, check=True)
        for leftover in os.listdir(tmp):
            os.remove(os.path.join(tmp, leftover))
        os.rmdir(tmp)
        print(profile.ljust(8), name, text[:50])
    for old in os.listdir(OUT):
        if old.endswith(".ogg") and old not in keep:
            os.remove(os.path.join(OUT, old))
    return 0


if __name__ == "__main__":
    sys.exit(main())
