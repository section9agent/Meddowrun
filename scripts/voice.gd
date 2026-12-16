extends Node
## Voices for the figures and the ceiling speakers.
##
## Spoken lines: most lines are pre-rendered speech files in res://voices/, made by
## tools/make_voices.py (CMU Flite voices, shaped per figure). A file is named after
## the md5 of "profile|text". If a line has no file (a new line, or the cat and the
## choir, which never use words), it falls back to the made-up voice below.
##
## The made-up voice: each line on screen is turned into made-up
## syllables: a buzzing "throat" tone is shaped by three moving filters (the
## formants that make vowels sound like a, e, i, o, u), with short hisses and taps
## for consonants. The same line always comes out the same way, so a figure that
## repeats itself sounds like it is repeating itself.
##
## It all plays through a "Voice" bus with a short, light reverb (the fast chorus is baked into the files), which
## gives the slightly doubled, slightly too smooth, nearly human sound. The ceiling
## speakers use a "PA" bus that also thins the sound like an old loudspeaker.
##
## Rendering a line takes a moment of maths, so it happens on a worker thread and
## the voice starts a beat after the subtitle.

const RATE := 22050
const SfxScript := preload("res://scripts/sfx.gd")
const MAX_SYLLABLES := 18
const VOICE_DIR := "res://voices/"

## How each kind of figure sounds. f0 is the pitch of the throat tone in Hz,
## formant moves the vowels up or down (above 1 sounds smaller and stranger),
## rate is talking speed, breath mixes in air, drift is how far the pitch wanders.
const PROFILES := {
	"hostess": {"f0": 212.0, "formant": 1.12, "rate": 1.0, "breath": 0.22, "drift": 0.10, "db": -6.0},
	"usher": {"f0": 116.0, "formant": 0.96, "rate": 0.82, "breath": 0.12, "drift": 0.06, "db": -5.0},
	"choir": {"f0": 164.0, "formant": 1.0, "rate": 0.55, "breath": 0.08, "drift": 0.02, "db": -8.0, "sung": true},
	"tall": {"f0": 76.0, "formant": 0.84, "rate": 0.6, "breath": 0.18, "drift": 0.04, "db": -4.0},
	"clerk": {"f0": 142.0, "formant": 1.05, "rate": 1.15, "breath": 0.1, "drift": 0.08, "db": -6.0},
	"child": {"f0": 290.0, "formant": 1.3, "rate": 1.1, "breath": 0.15, "drift": 0.12, "db": -7.0},
	"cat": {"f0": 390.0, "formant": 1.7, "rate": 0.8, "breath": 0.3, "drift": 0.2, "db": -10.0, "short": true},
	"self": {"f0": 150.0, "formant": 1.0, "rate": 0.85, "breath": 0.3, "drift": 0.05, "db": -9.0},
	"pa": {"f0": 186.0, "formant": 1.06, "rate": 0.95, "breath": 0.1, "drift": 0.07, "db": -4.0},
}

# Formant frequencies (Hz) for six vowels: a, e, i, o, u and the lazy "uh".
const VOWELS := [
	[730.0, 1090.0, 2440.0],
	[530.0, 1840.0, 2480.0],
	[300.0, 2250.0, 3000.0],
	[570.0, 840.0, 2410.0],
	[320.0, 870.0, 2240.0],
	[500.0, 1500.0, 2500.0],
]

var pending: Array = []      # [task_id, holder, Callable that plays the result]
var cache := {}              # line + profile -> AudioStreamWAV


func _ready() -> void:
	_make_bus("Voice", false)
	_make_bus("PA", true)


func _make_bus(bus_name: String, loudspeaker: bool) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
	if loudspeaker:
		var bp := AudioEffectBandPassFilter.new()
		bp.cutoff_hz = 1400.0
		bp.resonance = 0.35
		AudioServer.add_bus_effect(idx, bp)
	# The fast chorus is now baked into each line (tools/make_voices.py, matched to
	# the Fold recordings), so it sounds the same on every device. Only the room is live.
	# The light reverb: a short, small room (the Fold voices die away within a third of a second).
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.36 if loudspeaker else 0.24
	reverb.damping = 0.7
	reverb.spread = 0.7
	reverb.dry = 1.0
	reverb.wet = 0.18 if loudspeaker else 0.1
	reverb.predelay_msec = 12.0
	AudioServer.add_bus_effect(idx, reverb)


## Speak a line. where is the figure saying it (the sound comes from them), or null for the ceiling.
func say(text: String, where: Node3D = null, profile_name := "pa") -> void:
	var profile: Dictionary = PROFILES.get(profile_name, PROFILES["pa"])
	var key := profile_name + "|" + text
	var play := func(stream: AudioStream) -> void:
		_play(stream, where, profile, profile_name == "pa")
	if cache.has(key):
		play.call(cache[key])
		return
	var spoken := _spoken(key)
	if spoken != null:
		cache[key] = spoken
		play.call(spoken)
		return
	var holder := {"wav": null}
	var job := func() -> void:
		holder["wav"] = SfxScript.to_wav(render(text, profile), RATE)
	var id := WorkerThreadPool.add_task(job, false, "voice line")
	pending.append([id, holder, play, key])


## Before this node goes away (quitting, or starting the slice again), wait for any line
## still being made on another thread, so nothing is left running against a freed node.
func _exit_tree() -> void:
	for entry in pending:
		WorkerThreadPool.wait_for_task_completion(entry[0])
	pending.clear()


func _process(_delta: float) -> void:
	for i in range(pending.size() - 1, -1, -1):
		var entry: Array = pending[i]
		if WorkerThreadPool.is_task_completed(entry[0]):
			WorkerThreadPool.wait_for_task_completion(entry[0])
			pending.remove_at(i)
			var wav: AudioStreamWAV = entry[1]["wav"]
			if wav != null:
				cache[entry[3]] = wav
				(entry[2] as Callable).call(wav)


## The pre-rendered speech for a line, or null if there is none.
func _spoken(key: String) -> AudioStream:
	var path := VOICE_DIR + key.md5_text() + ".ogg"
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null


## True if this line has real speech on file (cheap to play, nothing to build).
func has_line(text: String, profile_name := "pa") -> bool:
	return ResourceLoader.exists(VOICE_DIR + (profile_name + "|" + text).md5_text() + ".ogg")


## How long the spoken line lasts in seconds, or 0 if it has no speech file.
func line_length(text: String, profile_name := "pa") -> float:
	var key := profile_name + "|" + text
	var s: AudioStream = cache[key] if cache.has(key) else _spoken(key)
	if s == null:
		return 0.0
	cache[key] = s
	return s.get_length()


func _play(wav: AudioStream, where: Node3D, profile: Dictionary, loudspeaker: bool) -> void:
	var db: float = profile.get("db", -6.0)
	if where != null and is_instance_valid(where) and where.is_inside_tree():
		var p := AudioStreamPlayer3D.new()
		p.stream = wav
		p.bus = "Voice"
		p.volume_db = db
		p.unit_size = 5.0
		p.max_distance = 30.0
		p.attenuation_filter_cutoff_hz = 6000.0
		p.position = Vector3(0, 1.6, 0)
		where.add_child(p)
		p.finished.connect(p.queue_free)
		p.play()
	else:
		var p := AudioStreamPlayer.new()
		p.stream = wav
		p.bus = "PA" if loudspeaker else "Voice"
		p.volume_db = db
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()


# ------------------------------------------------------------------ the maths

## Turns a line of text into made-up speech. Safe to run on a worker thread:
## it only touches its own arrays and its own random number generator.
static func render(text: String, profile: Dictionary) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text)
	var f0_base: float = profile.get("f0", 180.0)
	var fscale: float = profile.get("formant", 1.0)
	var rate: float = profile.get("rate", 1.0)
	var breath: float = profile.get("breath", 0.1)
	var drift: float = profile.get("drift", 0.06)
	var sung: bool = profile.get("sung", false)
	var short: bool = profile.get("short", false)

	# 1. Plan the syllables from the words of the line.
	var plan: Array = []    # each: [consonant kind, vowel index, length in seconds, pause after]
	var words := text.replace("…", " ").replace("—", " ").split(" ", false)
	var count := 0
	for w in words:
		var letters := 0
		for ch in w:
			if ch.to_lower() != ch.to_upper():
				letters += 1
		if letters == 0:
			continue
		var syl := clampi(int(ceil(letters / 3.0)), 1, 3)
		for k in syl:
			if count >= MAX_SYLLABLES:
				break
			var cons := rng.randi_range(0, 4)   # 0 none, 1 hiss, 2 tap, 3 hum, 4 soft hiss
			var vowel := rng.randi_range(0, VOWELS.size() - 1)
			var length := rng.randf_range(0.09, 0.17) / rate
			if sung:
				length *= 1.8
			plan.append([cons, vowel, length, 0.0])
			count += 1
		if plan.size() > 0:
			var end_of_clause := w.ends_with(",") or w.ends_with(".") or w.ends_with("?")
			plan[plan.size() - 1][3] = (rng.randf_range(0.18, 0.3) if end_of_clause else rng.randf_range(0.02, 0.07)) / rate
	if short:
		plan = plan.slice(0, mini(plan.size(), 2))
	if plan.is_empty():
		plan.append([0, 5, 0.2, 0.0])
	var question := text.strip_edges().ends_with("?")

	# 2. Lay out targets over time: formants, how voiced, how noisy, pitch.
	var total := 0.08
	for s in plan:
		total += (0.05 if s[0] != 0 else 0.0) + s[2] + s[3]
	total += 0.25
	var n := int(total * RATE)
	var f1 := PackedFloat32Array()
	var f2 := PackedFloat32Array()
	var f3 := PackedFloat32Array()
	var voiced := PackedFloat32Array()
	var hiss := PackedFloat32Array()
	var pitch := PackedFloat32Array()
	f1.resize(n)
	f2.resize(n)
	f3.resize(n)
	voiced.resize(n)
	hiss.resize(n)
	pitch.resize(n)
	var cursor := int(0.08 * RATE)
	var syl_index := 0
	for s in plan:
		var cons: int = s[0]
		var v: Array = VOWELS[s[1]]
		var cons_len := int(0.05 * RATE) if cons != 0 else 0
		var vow_len := int(float(s[2]) * RATE)
		var pause_len := int(float(s[3]) * RATE)
		var phrase_pos := float(syl_index) / maxf(1.0, float(plan.size() - 1))
		# Pitch falls gently across a line, rises at the end of a question.
		var contour := 1.0 + drift * sin(syl_index * 1.7 + rng.randf() * 2.0) - 0.12 * phrase_pos
		if question and syl_index >= plan.size() - 2:
			contour += 0.18
		if sung:
			contour = 1.0 + [0.0, 0.122, 0.26, 0.122][syl_index % 4]
		for i in cons_len:
			var j := cursor + i
			if j >= n:
				break
			var t := float(i) / maxf(1.0, cons_len)
			f1[j] = 300.0 * fscale
			f2[j] = 1800.0 * fscale
			f3[j] = 2600.0 * fscale
			pitch[j] = f0_base * contour
			match cons:
				1:
					hiss[j] = sin(PI * t) * 0.9
					voiced[j] = 0.0
				2:
					hiss[j] = 1.0 if t > 0.55 and t < 0.7 else 0.0
					voiced[j] = 0.0
				3:
					voiced[j] = 0.55
					f1[j] = 260.0 * fscale
					f2[j] = 1100.0 * fscale
				4:
					hiss[j] = sin(PI * t) * 0.45
					voiced[j] = 0.3
		cursor += cons_len
		for i in vow_len:
			var j := cursor + i
			if j >= n:
				break
			var t := float(i) / maxf(1.0, vow_len)
			f1[j] = v[0] * fscale
			f2[j] = v[1] * fscale
			f3[j] = v[2] * fscale
			voiced[j] = pow(maxf(0.0, sin(PI * clampf(t * 1.2, 0.0, 1.0))), 0.4)
			hiss[j] = 0.0
			pitch[j] = f0_base * (contour - 0.04 * t)
		cursor += vow_len
		for i in pause_len:
			var j := cursor + i
			if j >= n:
				break
			f1[j] = f1[maxi(0, j - 1)]
			f2[j] = f2[maxi(0, j - 1)]
			f3[j] = f3[maxi(0, j - 1)]
			pitch[j] = pitch[maxi(0, j - 1)]
		cursor += pause_len
		syl_index += 1
	for j in range(cursor, n):
		f1[j] = f1[maxi(0, j - 1)]
		f2[j] = f2[maxi(0, j - 1)]
		f3[j] = f3[maxi(0, j - 1)]
		pitch[j] = f0_base * 0.85

	# 3. Make the sound, sample by sample, with smoothly moving filters.
	var out := PackedFloat32Array()
	out.resize(n)
	var cf := [f1[0], f2[0], f3[0]]
	var gains := [1.0, 0.55, 0.28]
	var st := [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
	var co := [[0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0]]
	var phase := 0.0
	var g_prev := 0.0
	var vib := 0.0
	var amp_v := 0.0
	var amp_h := 0.0
	var cur_pitch := pitch[0]
	var hiss_lp := 0.0
	for j in n:
		# Ease toward the targets so vowels glide into each other.
		cf[0] += (f1[j] - cf[0]) * 0.004
		cf[1] += (f2[j] - cf[1]) * 0.004
		cf[2] += (f3[j] - cf[2]) * 0.004
		amp_v += (voiced[j] - amp_v) * 0.006
		amp_h += (hiss[j] - amp_h) * 0.02
		cur_pitch += (pitch[j] - cur_pitch) * 0.002
		if j % 32 == 0:
			for k in 3:
				co[k] = _bp_coeffs(cf[k], 5.0 + k * 2.0)
		# The throat: a soft pulse per period, slightly unsteady, like a real voice.
		vib += TAU * 5.3 / RATE
		var f := cur_pitch * (1.0 + 0.006 * sin(vib) + rng.randf_range(-0.004, 0.004))
		phase += f / RATE
		if phase >= 1.0:
			phase -= 1.0
		var g := 0.0
		if phase < 0.42:
			g = 0.5 * (1.0 - cos(PI * phase / 0.42))
		elif phase < 0.58:
			g = cos(0.5 * PI * (phase - 0.42) / 0.16)
		var source := (g - g_prev) * 18.0 * amp_v
		g_prev = g
		var air := rng.randf_range(-1.0, 1.0)
		source += air * (breath * 0.12 * amp_v)
		var x := 0.0
		for k in 3:
			var c: Array = co[k]
			var s: Array = st[k]
			var y: float = c[0] * source + c[1] * s[0] + c[2] * s[1] - c[3] * s[2] - c[4] * s[3]
			s[1] = s[0]
			s[0] = source
			s[3] = s[2]
			s[2] = y
			x += y * gains[k]
		# Consonant hiss: bright noise, a little smoothed.
		hiss_lp += (air - hiss_lp) * 0.6
		x += (air - hiss_lp) * amp_h * 0.35
		out[j] = x

	# 4. Tidy up: remove any low rumble, fade the ends, set the level.
	out = SfxScript.biquad(out, "hp", 90.0, 0.7, RATE)
	var peak := 0.0001
	for v in out:
		peak = maxf(peak, absf(v))
	var fade := int(0.02 * RATE)
	for j in n:
		var e := minf(1.0, minf(float(j) / fade, float(n - 1 - j) / fade))
		out[j] = out[j] / peak * 0.7 * e
	return out


static func _bp_coeffs(freq: float, q: float) -> Array:
	var w0 := TAU * clampf(freq, 60.0, RATE * 0.45) / RATE
	var alpha := sin(w0) / (2.0 * q)
	var a0 := 1.0 + alpha
	return [alpha / a0, 0.0, -alpha / a0, -2.0 * cos(w0) / a0, (1.0 - alpha) / a0]
