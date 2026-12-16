extends Node
## Small sounds made in code: footsteps for each kind of floor, jumps and
## landings, the announcer's chime and a gentle door rumble. No audio files needed.
##
## Footsteps are quiet on purpose. Each one is a heel and then a roll onto the toe,
## a few milliseconds apart, filtered differently for tile, carpet, stone, grass,
## snow and wood. A few takes of each are made at start, and every step picks one,
## with a little change of pitch and loudness, so no two in a row sound the same.
## They play through a "Steps" bus with a faint room echo that changes per area.

const RATE := 24000
const TAKES := 4
const SURFACES := ["tile", "carpet", "stone", "grass", "snow", "wood", "water", "metal", "sand"]
const STEP_DB := -23.0

var steps := {}            # surface name -> Array of AudioStreamWAV
var jumps := {}
var lands := {}
var chime_stream: AudioStreamWAV
var click_stream: AudioStreamWAV = null
var rumble_stream: AudioStreamWAV
var step_players: Array[AudioStreamPlayer] = []
var next_player := 0
var last_take := -1
var chime_player: AudioStreamPlayer
var rumble_player: AudioStreamPlayer
var steps_bus := 0
var steps_reverb: AudioEffectReverb
var step_pitch_base := 1.0


func _ready() -> void:
	_make_steps_bus()
	for surf in SURFACES:
		var takes: Array = []
		for k in TAKES:
			takes.append(_make_step(surf, k))
		steps[surf] = takes
		jumps[surf] = _make_jump(surf)
		lands[surf] = _make_land(surf)
	randomize()
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = "Steps"
		add_child(p)
		step_players.append(p)
	chime_stream = _make_chime()
	rumble_stream = _make_rumble()
	chime_player = _player(chime_stream, -10.0)
	rumble_player = _player(rumble_stream, -8.0)


func _make_steps_bus() -> void:
	steps_bus = AudioServer.get_bus_index("Steps")
	if steps_bus == -1:
		AudioServer.add_bus()
		steps_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(steps_bus, "Steps")
		AudioServer.set_bus_send(steps_bus, "Master")
		steps_reverb = AudioEffectReverb.new()
		steps_reverb.room_size = 0.45
		steps_reverb.damping = 0.6
		steps_reverb.wet = 0.08
		steps_reverb.dry = 1.0
		steps_reverb.spread = 0.6
		AudioServer.add_bus_effect(steps_bus, steps_reverb)
	else:
		steps_reverb = AudioServer.get_bus_effect(steps_bus, 0) as AudioEffectReverb


## How much the room answers your steps: big tiled halls a little, the forest hardly at all.
func set_room(size: float, wet: float) -> void:
	if steps_reverb == null:
		return
	create_tween().tween_property(steps_reverb, "room_size", size, 1.5)
	create_tween().tween_property(steps_reverb, "wet", wet, 1.5)


func _player(stream: AudioStreamWAV, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


func _play_step_stream(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	var p := step_players[next_player]
	next_player = (next_player + 1) % step_players.size()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func step(surface := "tile", running := false) -> void:
	var takes: Array = steps.get(surface, steps["tile"])
	var k := randi() % takes.size()
	if k == last_take:
		k = (k + 1) % takes.size()
	last_take = k
	var db := STEP_DB + randf_range(-2.0, 1.0) + (3.5 if running else 0.0)
	_play_step_stream(takes[k], db, step_pitch_base * randf_range(0.94, 1.06))


func jump(surface := "tile") -> void:
	_play_step_stream(jumps.get(surface, jumps["tile"]), STEP_DB + 1.0, randf_range(0.96, 1.04))


func land(surface := "tile", strength := 0.5) -> void:
	_play_step_stream(lands.get(surface, lands["tile"]), STEP_DB - 2.0 + strength * 8.0, randf_range(0.92, 1.02))


func chime() -> void:
	chime_player.play()


## A small mechanical click, for switches, lamps and buttons.
func click() -> void:
	if click_stream == null:
		var n := int(RATE * 0.06)
		var out := PackedFloat32Array()
		out.resize(n)
		_mix(out, biquad(_noise(n), "bp", 3200.0, 2.0, RATE), 0, 0.7, 0.0005, 120.0)
		_mix(out, biquad(_noise(n), "bp", 1800.0, 3.0, RATE), int(RATE * 0.012), 0.4, 0.0005, 150.0)
		_normalize(out, 0.6)
		click_stream = _to_wav(out)
	_play_step_stream(click_stream, -16.0, randf_range(0.95, 1.05))


## A speaking bust's hum: two low voices a little apart, swelling in and out over
## three seconds, then a breath of quiet before it hums again.
func make_hum() -> AudioStreamWAV:
	var n := int(RATE * 4.0)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in int(RATE * 3.0):
		var t := float(i) / RATE
		var swell := sin(PI * t / 3.0)
		var wob := 1.0 + 0.004 * sin(TAU * 5.5 * t)
		var v := sin(TAU * 110.0 * wob * t) * 0.5 + sin(TAU * 164.8 * t) * 0.3 + sin(TAU * 220.6 * t) * 0.12
		out[i] = v * 0.3 * swell * swell
	return _to_wav(out)


func rumble() -> void:
	rumble_player.play()


# ------------------------------------------------------------------ helpers

static func to_wav(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	return to_wav(samples, RATE)


## A standard two-pole filter (the "RBJ cookbook" kind). kind is "lp", "hp" or "bp".
static func biquad(x: PackedFloat32Array, kind: String, freq: float, q: float, rate: int) -> PackedFloat32Array:
	var w0 := TAU * clampf(freq, 20.0, rate * 0.45) / rate
	var alpha := sin(w0) / (2.0 * q)
	var c := cos(w0)
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	match kind:
		"lp":
			b0 = (1.0 - c) * 0.5
			b1 = 1.0 - c
			b2 = (1.0 - c) * 0.5
		"hp":
			b0 = (1.0 + c) * 0.5
			b1 = -(1.0 + c)
			b2 = (1.0 + c) * 0.5
		_:
			b0 = alpha
			b1 = 0.0
			b2 = -alpha
	var a0 := 1.0 + alpha
	var a1 := -2.0 * c / a0
	var a2 := (1.0 - alpha) / a0
	b0 /= a0
	b1 /= a0
	b2 /= a0
	var y := PackedFloat32Array()
	y.resize(x.size())
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in x.size():
		var xi := x[i]
		var yi := b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = xi
		y2 = y1
		y1 = yi
		y[i] = yi
	return y


func _noise(n: int) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		s[i] = randf_range(-1.0, 1.0)
	return s


## Adds src into dst starting at a sample offset, scaled by gain and shaped by an envelope.
func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, offset: int, gain: float, attack: float, decay: float) -> void:
	for i in src.size():
		var j := offset + i
		if j >= dst.size():
			break
		var t := float(i) / RATE
		var env := minf(1.0, t / maxf(attack, 0.0001)) * exp(-t * decay)
		dst[j] += src[i] * env * gain


func _normalize(s: PackedFloat32Array, peak: float) -> void:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	for i in s.size():
		s[i] = s[i] / m * peak


## A low body thump: a short sine that drops in pitch, like a heel meeting a floor.
func _thump(n: int, f_start: float, f_end: float, decay: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f_end, f_start, exp(-t * 40.0))
		ph += TAU * f / RATE
		s[i] = sin(ph) * exp(-t * decay)
	return s


## Little crackles: sparse random clicks, for grass and snow.
func _crackle(n: int, density: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(n)
	var amp := 0.0
	for i in n:
		if randf() < density:
			amp = randf_range(0.4, 1.0) * (1.0 if randf() < 0.5 else -1.0)
		s[i] = amp * randf_range(0.6, 1.0)
		amp *= 0.82
	return s


# ------------------------------------------------------------------ footsteps

func _make_step(surface: String, take: int) -> AudioStreamWAV:
	return _to_wav(_step_samples(surface, take))


func _step_samples(surface: String, take: int) -> PackedFloat32Array:
	seed(hash(surface) + take * 7919)
	var n := int(RATE * 0.24)
	var out := PackedFloat32Array()
	out.resize(n)
	var heel := 0
	var toe := int(RATE * randf_range(0.045, 0.075))
	match surface:
		"tile":
			# Hard floor: a small bright tap at the heel, a softer one at the toe, a whisper of scuff.
			_mix(out, biquad(_noise(n), "bp", randf_range(2600.0, 3400.0), 1.4, RATE), heel, 0.55, 0.0008, 70.0)
			_mix(out, _thump(n, 150.0, 85.0, 45.0), heel, 0.35, 0.001, 45.0)
			_mix(out, biquad(_noise(n), "bp", randf_range(1800.0, 2400.0), 1.2, RATE), toe, 0.3, 0.001, 90.0)
			_mix(out, biquad(_noise(n), "hp", 3000.0, 0.7, RATE), toe, 0.05, 0.02, 18.0)
		"carpet":
			# Soft and close: muffled pressure and the hush of fibres, no click at all.
			_mix(out, biquad(_noise(n), "lp", randf_range(500.0, 700.0), 0.7, RATE), heel, 0.8, 0.004, 32.0)
			_mix(out, _thump(n, 110.0, 70.0, 35.0), heel, 0.3, 0.003, 35.0)
			_mix(out, biquad(_noise(n), "bp", 1400.0, 0.8, RATE), toe, 0.12, 0.012, 22.0)
		"stone":
			# Like tile but lower and grittier, with a short scrape.
			_mix(out, biquad(_noise(n), "bp", randf_range(1400.0, 1900.0), 1.1, RATE), heel, 0.5, 0.0008, 60.0)
			_mix(out, _thump(n, 130.0, 75.0, 40.0), heel, 0.4, 0.001, 40.0)
			_mix(out, biquad(_crackle(n, 0.02), "bp", 2500.0, 0.9, RATE), toe, 0.25, 0.005, 28.0)
		"grass":
			# Blades bending: a soft rustle that rises and falls, a few tiny snaps.
			_mix(out, biquad(_noise(n), "bp", randf_range(3000.0, 4200.0), 0.6, RATE), heel, 0.35, 0.03, 14.0)
			_mix(out, biquad(_crackle(n, 0.008), "hp", 2000.0, 0.7, RATE), heel, 0.2, 0.01, 12.0)
			_mix(out, biquad(_noise(n), "lp", 350.0, 0.7, RATE), heel, 0.4, 0.006, 30.0)
		"snow":
			# Packed snow: a dense crunch that squeaks a little at the end.
			_mix(out, biquad(_crackle(n, 0.12), "bp", randf_range(1500.0, 2200.0), 0.8, RATE), heel, 0.7, 0.01, 11.0)
			_mix(out, biquad(_noise(n), "lp", 400.0, 0.7, RATE), heel, 0.35, 0.005, 28.0)
			_mix(out, biquad(_crackle(n, 0.05), "bp", 4200.0, 2.0, RATE), toe, 0.2, 0.02, 16.0)
		"wood":
			# Boards: a hollow knock that rings a moment, then the toe.
			_mix(out, _thump(n, 260.0, 180.0, 22.0), heel, 0.5, 0.001, 22.0)
			_mix(out, biquad(_noise(n), "bp", randf_range(900.0, 1200.0), 3.0, RATE), heel, 0.5, 0.0008, 35.0)
			_mix(out, biquad(_noise(n), "bp", 2200.0, 1.5, RATE), toe, 0.25, 0.001, 70.0)
		"water":
			# Wading: a low slosh as the foot goes in and a bright little spill as it lifts.
			_mix(out, biquad(_noise(n), "lp", randf_range(450.0, 650.0), 0.8, RATE), heel, 0.7, 0.012, 14.0)
			_mix(out, biquad(_noise(n), "bp", randf_range(1800.0, 2600.0), 1.2, RATE), toe + int(RATE * 0.04), 0.3, 0.02, 12.0)
			_mix(out, biquad(_crackle(n, 0.03), "bp", 3800.0, 1.0, RATE), toe, 0.15, 0.02, 10.0)
		"metal":
			# Grating or a steel step: a short ring with a dull body under it.
			_mix(out, _thump(n, 340.0, 300.0, 14.0), heel, 0.3, 0.001, 14.0)
			_mix(out, biquad(_noise(n), "bp", randf_range(3200.0, 4000.0), 6.0, RATE), heel, 0.35, 0.0006, 25.0)
			_mix(out, _thump(n, 140.0, 90.0, 40.0), heel, 0.35, 0.001, 40.0)
			_mix(out, biquad(_noise(n), "bp", 2400.0, 3.0, RATE), toe, 0.2, 0.001, 50.0)
		"sand":
			# Warm sand: a soft, dry hiss that gives way under the foot.
			_mix(out, biquad(_noise(n), "bp", randf_range(2200.0, 3000.0), 0.7, RATE), heel, 0.45, 0.02, 16.0)
			_mix(out, biquad(_noise(n), "lp", 300.0, 0.7, RATE), heel, 0.35, 0.008, 26.0)
			_mix(out, biquad(_crackle(n, 0.04), "hp", 2500.0, 0.7, RATE), toe, 0.12, 0.01, 18.0)
	_normalize(out, randf_range(0.55, 0.7))
	return out


func _make_jump(surface: String) -> AudioStreamWAV:
	# Pushing off: a short scuff and a breath of cloth.
	var n := int(RATE * 0.25)
	var out := PackedFloat32Array()
	out.resize(n)
	var bright := 2800.0 if surface in ["tile", "stone", "wood", "metal"] else 1200.0
	_mix(out, biquad(_noise(n), "bp", bright, 0.9, RATE), 0, 0.4, 0.004, 30.0)
	_mix(out, biquad(_noise(n), "bp", 900.0, 0.6, RATE), int(RATE * 0.03), 0.2, 0.03, 14.0)
	_normalize(out, 0.5)
	return _to_wav(out)


func _make_land(surface: String) -> AudioStreamWAV:
	# Both feet at once: two steps a few milliseconds apart, and a heavier thump.
	var a := _step_samples(surface, 11)
	var b := _step_samples(surface, 13)
	var off := int(RATE * 0.016)
	var n := a.size() + off
	var out := PackedFloat32Array()
	out.resize(n)
	for i in a.size():
		out[i] += a[i]
	for i in b.size():
		out[i + off] += b[i] * 0.8
	_mix(out, _thump(n, 90.0, 55.0, 18.0), 0, 0.5, 0.002, 18.0)
	_normalize(out, 0.7)
	return _to_wav(out)


# ------------------------------------------------------------------ other sounds

func _make_chime() -> AudioStreamWAV:
	# Two soft bell tones, like an old airport PA.
	var n := int(RATE * 2.2)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := [659.25, 523.25]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in notes.size():
			var start := 0.45 * k
			if t >= start:
				var tt := t - start
				var f: float = notes[k]
				var env := exp(-tt * 2.6) * minf(1.0, tt * 200.0)
				v += (sin(TAU * f * tt) + 0.3 * sin(TAU * f * 2.01 * tt) + 0.12 * sin(TAU * f * 3.0 * tt)) * env * 0.3
		s[i] = v
	return _to_wav(s)


func _make_rumble() -> AudioStreamWAV:
	# A slow stone-door slide: deep filtered noise that swells and fades.
	var n := int(RATE * 4.0)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := sin(PI * clampf(t / 4.0, 0.0, 1.0))
		lp += (randf_range(-1.0, 1.0) - lp) * 0.02
		s[i] = (lp * 3.0 + sin(TAU * 42.0 * t) * 0.3) * env * 0.6
	return _to_wav(s)
