extends Node
## A tiny real-time pad synth. Feeds an AudioStreamGenerator with a soft,
## slowly breathing chord. Used for the fallback drone and the choir's hum.

const MIX_RATE := 22050.0
## The most samples made in one frame. A slow frame then costs a short gap, not a stall.
const MAX_FRAMES := 2048

var player: Node = null
var playback: AudioStreamGeneratorPlayback = null

var target_freqs: Array[float] = [110.0, 164.81, 220.0]
var freqs: Array[float] = [110.0, 164.81, 220.0]
var phases: Array[float] = [0.0, 0.0, 0.0]
var phases2: Array[float] = [0.0, 0.0, 0.0]

var gain := 0.0
var target_gain := 0.0
var brightness := 0.35
var vibrato := 0.0
var lfo_phase := 0.0
var lowpass_l := 0.0
var lowpass_r := 0.0


func setup(p: Node) -> void:
	player = p
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.4
	player.set("stream", gen)
	player.call("play")
	playback = player.call("get_stream_playback") as AudioStreamGeneratorPlayback


func set_chord(new_freqs: Array) -> void:
	target_freqs.clear()
	for f in new_freqs:
		target_freqs.append(float(f))
	while freqs.size() < target_freqs.size():
		freqs.append(target_freqs[freqs.size()])
		phases.append(0.0)
		phases2.append(0.0)
	while freqs.size() > target_freqs.size():
		freqs.pop_back()
		phases.pop_back()
		phases2.pop_back()


func _process(delta: float) -> void:
	if playback == null:
		return
	var frames := mini(playback.get_frames_available(), MAX_FRAMES)
	if frames <= 0:
		return
	# Glide pitch and level gently toward their targets.
	for k in freqs.size():
		freqs[k] = lerpf(freqs[k], target_freqs[k], clampf(delta * 0.6, 0.0, 1.0))
	var voices := freqs.size()
	var amp := 0.16 / maxf(1.0, float(voices) * 0.6)
	var cutoff := clampf(brightness, 0.02, 0.95)
	for i in frames:
		gain = lerpf(gain, target_gain, 0.00004)
		lfo_phase += 0.09 / MIX_RATE
		var breath := 0.75 + 0.25 * sin(TAU * lfo_phase)
		var vib := 1.0 + vibrato * sin(TAU * lfo_phase * 47.0)
		var l := 0.0
		var r := 0.0
		for k in voices:
			var f: float = freqs[k] * vib
			phases[k] = fmod(phases[k] + TAU * f / MIX_RATE, TAU)
			# A second, slightly detuned voice makes it shimmer like a string machine.
			phases2[k] = fmod(phases2[k] + TAU * f * 1.0035 / MIX_RATE, TAU)
			var s1 := sin(phases[k])
			var s2 := sin(phases2[k])
			# Soft triangle-ish harmonic for warmth.
			var s3 := sin(phases[k] * 2.0) * 0.18
			l += (s1 * 0.6 + s3) * amp
			r += (s2 * 0.6 + s3) * amp
		lowpass_l += (l - lowpass_l) * cutoff
		lowpass_r += (r - lowpass_r) * cutoff
		var g := gain * breath
		playback.push_frame(Vector2(lowpass_l * g, lowpass_r * g))
