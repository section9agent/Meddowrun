extends "res://scripts/level_base.gd"
## Level 9, The Everhalls (the old Broadcast Tower). The heart of it all: a lilac tower lit only
## in cobalt, reached over a fog bridge. You climb it floor by floor.
##
##   Bridge         z 8 .. -24, y 0        the last of the fog, the tower ahead
##   Monitor hall   y 0..8                 rows of screens showing every room you passed, empty;
##                                         they turn, slowly, to face a point just behind you
##   Radio studio   y 8..16, x -15..6      the live microphone with no one at the desk; the tuning console
##   The spine      y 8..40, x 6..15       switchback stairs, fewer lights each floor, Sunray Guards who bow
##   Control room   y 32..40, x -15..6     one chair before a huge console. Sitting in it is one ending.
##   The deck       y 40                   the glossy pink face in its orange ring, the Goblet, three
##                                         orange robes and the pool. Give your star seed, answer
##                                         Emerge, say Meadow Run and ride the Ghoulith home: the other ending.
##   The meadow     far away, at x 3000    where Lumenara lets you out, at dawn
##
## Puzzle: tune the four broadcast dials to the Meadow Run song (the four notes the faces sang
## in Suburbia; the studio's jingle plays it again). That opens the stair to the deck
## and shows the last glow. The control-room chair works either way.

const Sfx := preload("res://scripts/sfx.gd")
const RATE := 22050
const COLORS := {"ROSE": Color(0.98, 0.55, 0.65), "TEAL": Color(0.35, 0.8, 0.8), "GOLD": Color(1.0, 0.8, 0.35), "LILAC": Color(0.75, 0.6, 1.0)}
const PITCH := {"ROSE": 523.25, "TEAL": 587.33, "GOLD": 659.25, "LILAC": 783.99}
const NAMES := ["ROSE", "TEAL", "GOLD", "LILAC"]
const SONG := ["GOLD", "ROSE", "LILAC", "TEAL"]
const MEADOW := Vector3(3000, 0, 0)
# The colour of each wing, for the screens: Commonplace, Skye Mall, Seafold, Evapopark,
# Meridian Conclave, Drapevine Mires, Suburbia, Thundertop, the Everhalls.
const WING_COLORS := [Color(0.95, 0.7, 0.55), Color(0.6, 0.85, 0.95), Color(0.45, 0.85, 0.8), Color(1.0, 0.65, 0.35),
	Color(0.85, 0.85, 0.7), Color(0.95, 0.7, 0.85), Color(0.75, 0.55, 0.8), Color(0.7, 0.3, 0.35), Color(0.35, 0.45, 1.0)]
const MIC_LINES := [
	"Good evening. And good evening to you, the traveller in the lilac robe. Yes, you. I have been saying your name wrong all this time. Welcome. Welcome properly.",
	"This is the Everhalls. Every wing is open. Every light is on. Nobody is in them, and that is fine.",
	"We play the Meadow Run song at the top of every hour. Four notes. The colours go with them, if you want to tune in.",
	"Please hold the glow. The warmth endures. That is the whole of the message, and it goes out to everyone.",
	"If you are listening, you are nearly there. If you are not listening, you are also nearly there.",
	"You have all done so very well tonight. I am proud of every one of you. Time's up. Back to work.",
]

var tones := {}
var studio_speaker: AudioStreamPlayer3D = null
var jingle_lamps: Array[StandardMaterial3D] = []
var jingle_playing := false
var dial_nodes: Array[Node3D] = []
var tuned := false
var deck_gate: Node3D = null
var gate_body: StaticBody3D = null
var mic: Node3D = null
var mic_timer := 4.0
var mic_index := 0
var on_air_mat: StandardMaterial3D = null
var stands: Array = []          # [pivot Node3D, screen material, base energy]
var hall_screens: Array[StandardMaterial3D] = []
var control_screens: Array[StandardMaterial3D] = []
var guards: Array[Node3D] = []
var face_lids: Array[Node3D] = []
var lumen_mat: StandardMaterial3D = null
var lumen: MeshInstance3D = null
var ring_mat: StandardMaterial3D = null
var goblet_mat: StandardMaterial3D = null
var ending := false
var stage := 0                  # 0 seed not given, 1 Ghoulith waiting for the word, 2 busy
var ghoulith_star: Node3D = null
var ghoulith_mat: StandardMaterial3D = null
var ghoulith_bob: Tween = null
var stowaway: Node3D = null
var dawn_light: DirectionalLight3D = null
var glints: Array[Node3D] = []
var in_meadow := false
var chair: Node3D = null


func _ready() -> void:
	rng.seed = 909
	level_index = 9
	level_title = "The Everhalls"
	start_pos = Vector3(0, 0.1, 6.0)
	start_yaw = 0.0
	start_zone = "bridge"
	kill_y = -15.0
	intro_line = "Emerge. Welcome to the Everhalls, the heart of it all. Bring your star seed up to the face. We are all so proud of you."
	for c in PITCH:
		tones[c] = _bell(float(PITCH[c]))
	_build_sky()
	_build_bridge()
	_build_shell()
	_build_monitor_hall()
	_build_studio()
	_build_spine()
	_build_control_room()
	_build_deck()
	_build_meadow()
	_build_figures()
	_fold_dress()
	_build_areas()


func _bell(freq: float) -> AudioStreamWAV:
	var n := int(RATE * 1.8)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var tt := float(i) / RATE
		var env := minf(1.0, tt * 200.0) * exp(-tt * 2.2)
		var s := sin(TAU * freq * tt) * 0.6 + sin(TAU * freq * 2.0 * tt) * 0.18 * exp(-tt * 3.0) + sin(TAU * freq * 3.01 * tt) * 0.08 * exp(-tt * 5.0)
		s *= 1.0 + sin(TAU * 5.5 * tt) * 0.06
		out[i] = s * env * 0.55
	return Sfx.to_wav(out, RATE)


func _lilac() -> ShaderMaterial:
	return surf("plaster", Color(0.72, 0.64, 0.86), Color(0.6, 0.52, 0.75), Color(0.66, 0.6, 0.8), 2.0, 0.7, 0.3)


func _screen_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := mat(c, 0.3, c, energy)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


# ---------------------------------------------------------------- sky, clouds, bridge

func _build_sky() -> void:
	sky_dome(Vector3(0, -60, -40), 600.0, Color(0.04, 0.07, 0.3), Color(0.15, 0.25, 0.65), 1.2)
	var cloud := mat(Color(0.55, 0.6, 0.85), 1.0, Color(0.3, 0.35, 0.6), 0.3)
	var count := 40 if not on_phone else 18
	for i in count:
		var a := rng.randf() * TAU
		var d := rng.randf_range(30.0, 260.0)
		var p := Vector3(cos(a) * d, rng.randf_range(-26.0, -16.0), -40.0 + sin(a) * d)
		var c := mesh(sphere(rng.randf_range(12.0, 30.0)), cloud, p, Vector3.ZERO, null, false)
		c.scale = Vector3(1.0, 0.25, rng.randf_range(0.6, 1.2))


func _build_bridge() -> void:
	var deck := surf("wood", Color(0.62, 0.6, 0.72), Color(0.45, 0.42, 0.55), Color(0.35, 0.33, 0.45), 0.4)
	var rail_m := glazed_mat(Color(0.8, 0.82, 0.95))
	block(Vector3(3.0, 0.3, 32.6), Vector3(0, -0.15, -8.0), deck)
	block(Vector3(3.4, 0.3, 4.0), Vector3(0, -0.15, 10.0), deck)
	solid(Vector3(3.4, 3.0, 0.3), Vector3(0, 1.5, 12.1))
	railing(Vector3(-1.5, 0, 12), Vector3(-1.5, 0, -24), rail_m)
	railing(Vector3(1.5, 0, 12), Vector3(1.5, 0, -24), rail_m)
	for i in 4:
		var z := 6.0 - i * 9.0
		for side in [-1.0, 1.0]:
			pillar(Vector3(side * 1.5, 0, z), 0.05, 2.0, glazed_mat(Color(0.3, 0.3, 0.4)), 8)
			mesh(sphere(0.14), glow(Color(0.5, 0.65, 1.0), 2.5), Vector3(side * 1.5, 2.1, z), Vector3.ZERO, null, false)
		if not on_phone:
			omni(Vector3(0, 2.4, z), Color(0.5, 0.6, 1.0), 0.6, 7.0)
	visitor_card(Vector3(0.9, 0.02, -2.0), 0.3, "On the bridge: \"I thought the tower would be loud. It's the quietest place in the Everhalls. Everything else is just turned up.\"")


# ---------------------------------------------------------------- the tower's shell

func _build_shell() -> void:
	var lilac := _lilac()
	var floor_m := surf("tile", Color(0.25, 0.3, 0.55), Color(0.2, 0.24, 0.45), Color(0.4, 0.45, 0.7), 1.0, 0.4, 0.3)
	# Outer walls. The front has the door; the west wall stops at the control room's window.
	wall_line(Vector3(-15, 0, -24), Vector3(15, 0, -24), 40.0, lilac, [[15.0, 3.0, 4.0]], 0.5)
	wall_line(Vector3(-15, 0, -54), Vector3(15, 0, -54), 40.0, lilac, [], 0.5)
	wall_line(Vector3(15, 0, -24), Vector3(15, 0, -54), 40.0, lilac, [], 0.5)
	wall_line(Vector3(-15, 0, -24), Vector3(-15, 0, -54), 33.0, lilac, [], 0.5)
	block(Vector3(0.5, 1.6, 30.0), Vector3(-15, 39.2, -39), lilac)
	# Blue window strips on the outside, and a porch light over the door.
	var strip := glow(Color(0.35, 0.5, 1.0), 2.2)
	for y in [6.0, 14.0, 22.0, 30.0]:
		mesh(box_mesh(Vector3(26.0, 0.25, 0.05)), strip, Vector3(0, y, -23.72), Vector3.ZERO, null, false)
		mesh(box_mesh(Vector3(0.05, 0.25, 28.0)), strip, Vector3(15.28, y, -39), Vector3.ZERO, null, false)
		mesh(box_mesh(Vector3(0.05, 0.25, 28.0)), strip, Vector3(-15.28, y, -39), Vector3.ZERO, null, false)
	mesh(sphere(0.35), glow(Color(0.5, 0.65, 1.0), 3.0), Vector3(0, 4.6, -23.6), Vector3.ZERO, null, false)
	omni(Vector3(0, 3.8, -22.5), Color(0.45, 0.55, 1.0), 1.0, 9.0)
	label("BROADCAST", Vector3(0, 5.4, -23.7), Vector3.ZERO, 96, Color(0.75, 0.8, 1.0))
	# Ground floor.
	slab(-15, 15, -24, -54, 0.0, floor_m)
	# Floor one (studio and the foot of the spine), with a hole for the stair from the hall.
	var floor1 := surf("carpet", Color(0.22, 0.24, 0.48), Color(0.3, 0.3, 0.6), Color(0.2, 0.2, 0.4), 0.6, 0.95, 0.2)
	slab(-11.2, 15, -24, -54, 8.0, floor1)
	slab(-15, -11.2, -44, -54, 8.0, floor1)
	slab(-15, -11.2, -24, -28.5, 8.0, floor1)
	# The studio's ceiling, and between it and the control room, the tower's closed middle floors.
	slab(-15, 6, -24, -54, 16.4, lilac)
	slab(-15, 6, -24, -54, 32.0, surf("carpet", Color(0.2, 0.22, 0.42), Color(0.28, 0.28, 0.55), Color(0.18, 0.18, 0.38), 0.6, 0.95, 0.2))
	# Roof deck, with a hole for the stair up from the control room.
	var deck_m := surf("terrazzo", Color(0.78, 0.74, 0.88), Color(0.55, 0.5, 0.7), Color(0.7, 0.66, 0.8), 1.5, 0.5, 0.2)
	slab(-15, 2, -24, -54, 40.0, deck_m)
	slab(5, 15, -24, -54, 40.0, deck_m)
	slab(2, 5, -24, -34, 40.0, deck_m)
	slab(2, 5, -50.5, -54, 40.0, deck_m)


# ---------------------------------------------------------------- the monitor hall

func _build_monitor_hall() -> void:
	var lilac := _lilac()
	# The stair up to the studio, walled off from the hall.
	var step_m := glazed_mat(Color(0.7, 0.72, 0.9))
	stairs(Vector3(-13.1, 0, -28.5), Vector3(-13.1, 8, -44), 3.6, step_m)
	stair_fill(Vector3(-13.1, 0, -28.5), Vector3(-13.1, 8, -44), 3.6)
	wall_line(Vector3(-11.2, 0, -28.5), Vector3(-11.2, 0, -44), 9.0, lilac, [], 0.3)
	railing(Vector3(-15, 8, -28.5), Vector3(-11.2, 8, -28.5), glazed_mat(Color(0.8, 0.82, 0.95)))
	# Rows of screens on stands, each showing a room you walked through, with no one in it.
	var cols := [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0, 12.0]
	var rows := [-31.0, -35.5, -40.0, -44.5, -49.0] if not on_phone else [-33.0, -40.0, -47.0]
	var pole_m := glazed_mat(Color(0.25, 0.26, 0.35))
	var case_m := glazed_mat(Color(0.82, 0.8, 0.88))
	var n := 0
	for z in rows:
		for x in cols:
			var base := Vector3(float(x) + rng.randf_range(-0.3, 0.3), 0, float(z))
			mesh(cyl(0.05, 0.05, 1.1, 8), pole_m, base + Vector3(0, 0.55, 0), Vector3.ZERO, null, false)
			mesh(cyl(0.3, 0.35, 0.06, 16), pole_m, base + Vector3(0, 0.03, 0), Vector3.ZERO, null, false)
			round_solid(base, 0.3, 1.6)
			var pivot := Node3D.new()
			pivot.position = base + Vector3(0, 1.4, 0)
			pivot.rotation.y = rng.randf_range(-0.6, 0.6)
			add_child(pivot)
			mesh(box_mesh(Vector3(1.1, 0.85, 0.6)), case_m, Vector3(0, 0, -0.1), Vector3.ZERO, pivot)
			var c: Color = WING_COLORS[n % WING_COLORS.size()]
			var sm := _screen_mat(c, 1.2)
			mesh(box_mesh(Vector3(0.9, 0.66, 0.02)), sm, Vector3(0, 0, 0.21), Vector3.ZERO, pivot, false)
			# A dark doorway on each screen, the far end of the empty room.
			mesh(box_mesh(Vector3(0.16, 0.3, 0.01)), mat(c.darkened(0.6), 0.8), Vector3(rng.randf_range(-0.25, 0.25), -0.12, 0.225), Vector3.ZERO, pivot, false)
			stands.append([pivot, sm, 1.2])
			n += 1
	# Walls of screens on both sides.
	var per_row := 9 if not on_phone else 5
	for side in [-1.0, 1.0]:
		var east: bool = side > 0.0
		var x: float = 14.7 if east else -11.0
		var z0: float = -25.0 if east else -29.0
		var span: float = 28.0 if east else 14.0
		for r in 3:
			for i in per_row:
				var c: Color = WING_COLORS[(i + r * 4) % WING_COLORS.size()]
				var sm := _screen_mat(c, 1.0)
				var z := z0 - (i + 0.5) * span / per_row
				mesh(box_mesh(Vector3(0.05, 0.62, span / per_row * 0.82)), sm, Vector3(x - side * 0.04, 2.0 + r * 1.4, z), Vector3.ZERO, null, false)
				hall_screens.append(sm)
	for z in [-30.0, -40.0, -50.0]:
		omni(Vector3(0, 6.5, z), Color(0.35, 0.45, 1.0), 1.1, 14.0)
	inspect(Vector3(0, 1.4, -30.0), Vector3(3.0, 1.6, 1.4), "Look at the screens", "Every screen shows a room you walked through, from a camera in the corner. The rooms are empty. The lights are on. In one of them a chair is still turning, slowly, as if someone just stood up.", 8.0)
	visitor_card(Vector3(4.5, 0.02, -27.0), 0.0, "By the screens: \"I watched my own pit in Commonplace for an hour. Nobody woke up in it. Then somebody did.\"")


# ---------------------------------------------------------------- the radio studio

func _build_studio() -> void:
	var lilac := _lilac()
	var y := 8.0
	wall_line(Vector3(6, y, -24), Vector3(6, y, -54), 8.4, lilac, [[3.0, 2.4, 3.0]], 0.3)
	# The desk, the live microphone, and the ON AIR lamp.
	var desk_m := glazed_mat(Color(0.86, 0.84, 0.92))
	block(Vector3(4.0, 0.9, 1.4), Vector3(-3.0, y + 0.45, -38.0), desk_m)
	block(Vector3(0.9, 0.5, 0.9), Vector3(-3.0, y + 0.25, -36.3), glazed_mat(Color(0.3, 0.3, 0.5)))
	mic = Node3D.new()
	mic.position = Vector3(-3.0, y + 0.9, -37.8)
	add_child(mic)
	mesh(cyl(0.015, 0.015, 0.4, 8), mat(Color(0.2, 0.2, 0.25), 0.3, Color.BLACK, 0.0, 0.8), Vector3(0, 0.2, 0), Vector3.ZERO, mic, false)
	mesh(capsule_mesh(0.07, 0.24), mat(Color(0.7, 0.72, 0.78), 0.25, Color.BLACK, 0.0, 0.9), Vector3(0, 0.46, 0.05), Vector3(0.6, 0, 0), mic, false)
	on_air_mat = mat(Color(0.9, 0.1, 0.15), 0.4, Color(1.0, 0.1, 0.15), 2.5)
	block(Vector3(1.6, 0.5, 0.1), Vector3(-3.0, y + 5.5, -53.7), on_air_mat)
	label("ON AIR", Vector3(-3.0, y + 5.5, -53.62), Vector3.ZERO, 64, Color(1, 0.95, 0.95))
	inspect(Vector3(-3.0, y + 1.2, -36.8), Vector3(1.6, 1.0, 1.0), "Look at the microphone", "The microphone is live. The little needle on the desk moves with a voice. There is no one in the chair, and the chair is still warm.", 7.0)
	# The jingle machine and its four lamps over the window.
	studio_speaker = AudioStreamPlayer3D.new()
	studio_speaker.position = Vector3(-3.0, y + 4.0, -52.0)
	studio_speaker.unit_size = 10.0
	studio_speaker.max_distance = 40.0
	add_child(studio_speaker)
	for i in 4:
		var lm := mat(Color(0.9, 0.9, 0.95), 0.3, Color(1, 1, 1), 0.01)
		lm.emission_energy_multiplier = 0.0
		mesh(sphere(0.35), lm, Vector3(-6.0 + i * 2.0, y + 4.3, -53.5), Vector3.ZERO, null, false)
		label(str(i + 1), Vector3(-6.0 + i * 2.0, y + 3.65, -53.68), Vector3.ZERO, 48, Color(0.8, 0.85, 1.0))
		jingle_lamps.append(lm)
	var cart := block(Vector3(1.0, 1.0, 0.7), Vector3(2.6, y + 0.5, -45.0), glazed_mat(Color(0.95, 0.6, 0.35)))
	mesh(box_mesh(Vector3(0.5, 0.06, 0.4)), mat(Color(0.15, 0.12, 0.12), 0.5), Vector3(0, 0.53, 0), Vector3.ZERO, cart, false)
	interact_area(self, Vector3(2.6, y + 1.0, -45.0), Vector3(1.4, 1.0, 1.2), "Play the station jingle", _jingle)
	# The tuning console: four dials, set in the order of the song.
	block(Vector3(6.0, 1.6, 0.8), Vector3(-3.0, y + 0.8, -47.4), glazed_mat(Color(0.8, 0.78, 0.9)))
	label("TUNE THE STATION", Vector3(-3.0, y + 1.75, -46.98), Vector3.ZERO, 40, Color(0.3, 0.3, 0.55))
	for i in 4:
		var idx := i
		var d := dial(Vector3(-4.5 + i * 1.0, y + 1.0, -46.88), 0.0, 4, NAMES, "Turn dial %d" % (i + 1), func(_v: int) -> void: _dial_changed(idx))
		label(str(i + 1), Vector3(-4.5 + i * 1.0, y + 1.46, -46.98), Vector3.ZERO, 32, Color(0.3, 0.3, 0.55))
		dial_nodes.append(d)
	visitor_card(Vector3(-1.2, y + 0.91, -38.2), 0.4, "On the desk, in the announcer's hand: \"Top of the hour: gold, rose, lilac, teal. The faces in the square know it too.\"")
	# The last seed waits in the booth.
	block(Vector3(0.1, 3.0, 8.0), Vector3(-9.0, y + 1.5, -50.0), glazed_mat(Color(0.5, 0.55, 0.8)))
	seed_stand(Vector3(-12.0, y, -51.0), PI * 0.25, true)
	omni(Vector3(-3.0, y + 6.0, -38.0), Color(0.4, 0.5, 1.0), 1.0, 14.0)
	omni(Vector3(-11.0, y + 4.0, -50.0), Color(0.6, 0.55, 1.0), 0.6, 7.0)


func _jingle() -> void:
	if jingle_playing:
		return
	jingle_playing = true
	for i in SONG.size():
		var colour: String = SONG[i]
		var lamp := jingle_lamps[i]
		get_tree().create_timer(i * 0.8).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			lamp.albedo_color = COLORS[colour]
			lamp.emission = COLORS[colour]
			lamp.emission_energy_multiplier = 3.0
			studio_speaker.stream = tones[colour]
			studio_speaker.play())
	get_tree().create_timer(5.5).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		for l in jingle_lamps:
			l.emission_energy_multiplier = 0.0
		jingle_playing = false)


func _dial_changed(_i: int) -> void:
	if tuned:
		return
	for i in dial_nodes.size():
		if NAMES[int(dial_nodes[i].get_meta("value"))] != SONG[i]:
			return
	tuned = true
	sfx.call("chime")
	_jingle()
	main.call("announce", "You're tuned in. Thank you. The deck is open, and the face would like to see you. Please hold the glow.", 8.0)
	if deck_gate != null:
		var tw := create_tween()
		tw.tween_property(deck_gate, "scale", Vector3(1.0, 0.02, 1.0), 2.5).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			deck_gate.visible = false
			gate_body.collision_layer = 0)
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if is_inside_tree():
			reveal_seed())


# ---------------------------------------------------------------- the spine

func _build_spine() -> void:
	var lilac := _lilac()
	var step_m := glazed_mat(Color(0.72, 0.74, 0.92))
	var land_m := surf("metal", Color(0.45, 0.48, 0.68), Color(0.35, 0.38, 0.55), Color(0.4, 0.42, 0.6), 0.5, 0.4, 0.3)
	# The middle wall between the two flights, ribbed like a backbone.
	block(Vector3(0.3, 32.0, 16.0), Vector3(10.5, 24.0, -38.0), lilac)
	wall_line(Vector3(6, 16.4, -24), Vector3(6, 16.4, -54), 15.6, lilac, [], 0.3)
	var rib := glazed_mat(Color(0.85, 0.82, 0.95))
	for k in 8:
		var y := 9.0 + k * 4.0
		mesh(box_mesh(Vector3(0.5, 0.35, 16.0)), rib, Vector3(10.5, y, -38.0), Vector3.ZERO, null, false)
		mesh(box_mesh(Vector3(0.12, 0.3, 30.0)), rib, Vector3(14.68, y + 1.5, -39.0), Vector3.ZERO, null, false)
	for y0 in [8.0, 16.0, 24.0]:
		var ya: float = y0
		stairs(Vector3(8.2, ya, -30), Vector3(8.2, ya + 4.0, -46), 3.6, step_m)
		stair_fill(Vector3(8.2, ya, -30), Vector3(8.2, ya + 4.0, -46), 3.6)
		slab(6, 15, -46, -54, ya + 4.0, land_m)
		stairs(Vector3(12.8, ya + 4.0, -46), Vector3(12.8, ya + 8.0, -30), 3.6, step_m)
		stair_fill(Vector3(12.8, ya + 4.0, -46), Vector3(12.8, ya + 8.0, -30), 3.6)
		slab(6, 15, -24, -30, ya + 8.0, land_m)
	# Fewer lights each floor, and a Sunray Guard on each landing who bows as you pass.
	var landings := [[Vector3(10.5, 8, -27), 1.2], [Vector3(10.5, 12, -50), 1.0], [Vector3(10.5, 16, -27), 0.8], [Vector3(10.5, 20, -50), 0.6], [Vector3(10.5, 24, -27), 0.45], [Vector3(10.5, 28, -50), 0.3], [Vector3(10.5, 32, -27), 0.18]]
	for i in landings.size():
		var at: Vector3 = landings[i][0]
		var energy: float = landings[i][1]
		omni(at + Vector3(0, 3.2, 0), Color(0.35, 0.45, 1.0), energy, 9.0)
		if i >= 1 and i <= 5:
			var north := at.z > -40.0
			var g_pos: Vector3 = Vector3(14.0, at.y, -25.5) if north else Vector3(14.0, at.y, -51.5)
			var yaw: float = -PI * 0.7 if north else -PI * 0.3
			guards.append(figure("sunray_guard", g_pos, yaw, "still", {"greeted": true}))
	visitor_card(Vector3(13.5, 20.02, -48.0), 0.8, "On a landing: \"The guards bowed to me. I bowed back. We could have gone on all night.\"")


# ---------------------------------------------------------------- the control room

func _build_control_room() -> void:
	var lilac := _lilac()
	var y := 32.0
	wall_line(Vector3(6, y, -24), Vector3(6, y, -54), 8.0, lilac, [[3.0, 2.4, 3.0]], 0.3)
	# The great window on the west side, over the Everhalls.
	var glass := mat(Color(0.5, 0.6, 1.0, 0.18), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh(box_mesh(Vector3(0.05, 5.4, 30.0)), glass, Vector3(-15, y + 3.7, -39), Vector3.ZERO, null, false)
	solid(Vector3(0.4, 5.6, 30.0), Vector3(-15, y + 3.7, -39))
	for z in [-27.0, -33.0, -39.0, -45.0, -51.0]:
		mesh(box_mesh(Vector3(0.3, 5.4, 0.2)), lilac, Vector3(-15, y + 3.7, z), Vector3.ZERO, null, false)
	# The view: the wings of the Everhalls far below, every one lit warm.
	for i in 9:
		var c: Color = WING_COLORS[i]
		var p := Vector3(-90.0 - rng.randf_range(0, 120), rng.randf_range(-12, -4), -39.0 + rng.randf_range(-140, 140))
		mesh(box_mesh(Vector3(rng.randf_range(10, 28), rng.randf_range(3, 12), rng.randf_range(10, 28))), mat(c, 0.8, c, 1.4), p, Vector3.ZERO, null, false)
	# The console: a long sweep of dials and lights under the window.
	var con_m := glazed_mat(Color(0.82, 0.8, 0.9))
	block(Vector3(1.6, 1.0, 22.0), Vector3(-13.6, y + 0.5, -39.0), con_m)
	block(Vector3(0.9, 0.6, 22.0), Vector3(-14.4, y + 1.2, -39.0), con_m)
	var knob_m := glazed_mat(Color(0.95, 0.5, 0.3))
	for i in 40:
		var z := -29.0 - i * 0.5
		mesh(cyl(0.06, 0.06, 0.05, 12), knob_m, Vector3(-13.2, y + 1.03, z), Vector3.ZERO, null, false)
		var c: Color = WING_COLORS[i % 9]
		mesh(box_mesh(Vector3(0.08, 0.06, 0.08)), mat(c, 0.4, c, 1.8), Vector3(-13.8, y + 1.03, z + 0.2), Vector3.ZERO, null, false)
	# Screens on the north wall, for whoever sits.
	for r in 3:
		for i in 6:
			var sm := _screen_mat(WING_COLORS[(i + r * 3) % 9], 0.9)
			mesh(box_mesh(Vector3(2.4, 1.4, 0.05)), sm, Vector3(-12.0 + i * 2.9, y + 2.0 + r * 1.8, -53.7), Vector3.ZERO, null, false)
			control_screens.append(sm)
	# The one chair.
	chair = Node3D.new()
	chair.position = Vector3(-9.5, y, -39.0)
	chair.rotation.y = -PI / 2.0
	add_child(chair)
	var chair_m := glazed_mat(Color(0.95, 0.6, 0.35))
	mesh(cyl(0.35, 0.35, 0.12, 24), chair_m, Vector3(0, 0.5, 0), Vector3.ZERO, chair)
	mesh(cyl(0.06, 0.06, 0.45, 8), glazed_mat(Color(0.3, 0.3, 0.38)), Vector3(0, 0.22, 0), Vector3.ZERO, chair)
	mesh(sphere(0.55), chair_m, Vector3(0, 1.05, -0.38), Vector3.ZERO, chair).scale = Vector3(1.0, 1.1, 0.35)
	round_solid(chair.position, 0.45, 1.0)
	var anchor := Node3D.new()
	anchor.position = Vector3(0, 0.5, -0.05)
	chair.add_child(anchor)
	interact_area(chair, Vector3(0, 0.8, 0), Vector3(1.4, 1.2, 1.4), "Sit in the chair", func() -> void:
		main.call("ask", "Sit in the chair? The tower can carry on without anyone in it. If you sit, you stay.", ["Sit, and stay", "Not yet"], func(k: int) -> void:
			if k == 0:
				_sit_ending(anchor)))
	omni(Vector3(-6.0, y + 6.0, -39.0), Color(0.35, 0.45, 1.0), 0.9, 16.0)
	floor_glow(Vector3(-9.5, y, -39.0), 1.6, Color(0.95, 0.6, 0.35), 0.4)
	# The stair to the deck, closed until the station is tuned.
	var step_m := glazed_mat(Color(0.75, 0.76, 0.95))
	stairs(Vector3(3.5, y, -34.0), Vector3(3.5, y + 8.0, -50.5), 3.0, step_m)
	stair_fill(Vector3(3.5, y, -34.0), Vector3(3.5, y + 8.0, -50.5), 3.0)
	wall_line(Vector3(1.85, y, -34.0), Vector3(1.85, y, -50.5), 2.4, lilac, [], 0.2)
	wall_line(Vector3(5.15, y, -34.0), Vector3(5.15, y, -50.5), 2.4, lilac, [], 0.2)
	deck_gate = Node3D.new()
	deck_gate.position = Vector3(3.5, y, -33.6)
	add_child(deck_gate)
	var bar_m := glow(Color(0.45, 0.55, 1.0), 2.0)
	for i in 6:
		mesh(box_mesh(Vector3(0.06, 2.4, 0.06)), bar_m, Vector3(-1.25 + i * 0.5, 1.2, 0), Vector3.ZERO, deck_gate, false)
	mesh(box_mesh(Vector3(3.0, 0.1, 0.1)), bar_m, Vector3(0, 2.4, 0), Vector3.ZERO, deck_gate, false)
	gate_body = solid(Vector3(3.2, 3.0, 0.3), Vector3(3.5, y + 1.5, -33.6))
	inspect(Vector3(3.5, y + 1.2, -33.0), Vector3(3.0, 1.6, 0.8), "Look at the gate", "Bars of blue light across the stair up to the deck. A small plate says: OPENS WHEN THE STATION IS TUNED.")


func _sit_ending(anchor: Node3D) -> void:
	if ending:
		return
	ending = true
	main.call("sit", anchor)
	music.call("set_zone", "meadow")
	main.call("show_line", "The music settles, as if it had been waiting all along for somewhere to land.", 5.0, 2.0)
	# The screens show every wing you walked through, one after another.
	for w in 9:
		var c: Color = WING_COLORS[w]
		get_tree().create_timer(4.0 + w * 1.6).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			for sm in control_screens:
				sm.albedo_color = c
				sm.emission = c
				sm.emission_energy_multiplier = 1.4)
	get_tree().create_timer(4.0 + 9 * 1.6 + 0.5).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		for sm in control_screens:
			sm.albedo_color = WING_COLORS[0]
			sm.emission = WING_COLORS[0]
		main.call("show_line", "On every screen, Commonplace. In the pit, someone in a lilac robe is waking up.", 6.0))
	get_tree().create_timer(4.0 + 9 * 1.6 + 6.0).timeout.connect(func() -> void:
		if is_inside_tree():
			main.call("final_ending", "sit"))


# ---------------------------------------------------------------- the deck, the face and the Goblet

func _build_deck() -> void:
	var y := 40.0
	var rail_m := glazed_mat(Color(0.85, 0.85, 0.98))
	railing(Vector3(-14.8, y, -24.2), Vector3(14.8, y, -24.2), rail_m)
	railing(Vector3(-14.8, y, -24.2), Vector3(-14.8, y, -53.8), rail_m)
	railing(Vector3(14.8, y, -24.2), Vector3(14.8, y, -53.8), rail_m)
	railing(Vector3(2.0, y, -34.0), Vector3(5.0, y, -34.0), rail_m)
	railing(Vector3(2.0, y, -34.0), Vector3(2.0, y, -50.5), rail_m)
	railing(Vector3(5.0, y, -34.0), Vector3(5.0, y, -50.5), rail_m)
	# The giant glossy pink face in its orange ring, standing at the back of the deck.
	var fc := Vector3(-5.0, y + 9.0, -52.5)
	ring_mat = mat(Color(1.0, 0.5, 0.15), 0.4, Color(1.0, 0.45, 0.1), 1.2)
	var ring := TorusMesh.new()
	ring.inner_radius = 7.2
	ring.outer_radius = 8.8
	ring.rings = 48
	mesh(ring, ring_mat, fc, Vector3(PI / 2.0, 0, 0))
	var face_m := mat(Color(0.98, 0.6, 0.78), 0.12, Color(0.95, 0.42, 0.68), 0.45)
	mesh(sphere(6.8), face_m, fc + Vector3(0, 0, -0.6), Vector3.ZERO).scale = Vector3(1.0, 1.0, 0.3)
	for ex in [-2.3, 2.3]:
		# The eye itself, and over it a lid of the face's own plaster that lifts away.
		mesh(sphere(1.1), mat(Color(0.05, 0.05, 0.12), 0.3, Color(0.4, 0.5, 1.0), 0.6), fc + Vector3(ex, 1.4, 1.5), Vector3.ZERO, null, false).scale = Vector3(1.0, 0.7, 0.3)
		var lid := Node3D.new()
		lid.position = fc + Vector3(ex, 2.15, 1.62)
		add_child(lid)
		mesh(sphere(1.2), face_m, Vector3(0, -0.75, 0), Vector3.ZERO, lid, false).scale = Vector3(1.05, 0.75, 0.32)
		face_lids.append(lid)
	mesh(sphere(0.8), face_m, fc + Vector3(0, -0.6, 1.9), Vector3.ZERO, null, false).scale = Vector3(0.6, 1.0, 0.6)
	mesh(box_mesh(Vector3(3.2, 0.25, 0.3)), mat(Color(0.5, 0.42, 0.6), 0.6), fc + Vector3(0, -3.0, 1.6), Vector3.ZERO, null, false)
	solid(Vector3(16.0, 18.0, 2.0), fc + Vector3(0, 0, -0.5))
	lumen_mat = mat(Color(1, 1, 1, 0.0), 0.2, Color(1.0, 0.98, 0.92), 0.01)
	lumen_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lumen_mat.emission_energy_multiplier = 0.0
	lumen = mesh(cyl(7.2, 7.2, 0.1, 48), lumen_mat, fc + Vector3(0, 0, 2.4), Vector3(PI / 2.0, 0, 0), null, false)
	omni(fc + Vector3(0, 0, 6.0), Color(1.0, 0.7, 0.45), 1.2, 18.0)
	# The Goblet, dormant, waiting for a traveller's light.
	var gp := Vector3(-5.0, y, -45.0)
	goblet_mat = mat(Color(0.9, 0.75, 0.4), 0.25, Color(1.0, 0.8, 0.4), 0.01, 0.8)
	goblet_mat.emission_energy_multiplier = 0.0
	mesh(cyl(0.5, 0.7, 0.25, 24), goblet_mat, gp + Vector3(0, 0.12, 0), Vector3.ZERO)
	mesh(cyl(0.12, 0.12, 0.8, 12), goblet_mat, gp + Vector3(0, 0.65, 0), Vector3.ZERO)
	mesh(cyl(0.75, 0.15, 0.7, 32), goblet_mat, gp + Vector3(0, 1.4, 0), Vector3.ZERO)
	round_solid(gp, 0.7, 1.75)
	interact_area(self, gp + Vector3(0, 1.2, 0), Vector3(2.0, 1.6, 2.0), "Go to the orange robes", _speak_to_face)
	# The pool below the face, where the Ghoulith waits under the surface.
	water_plane(Vector3(-5.0, y + 0.04, -49.2), Vector2(7.0, 3.6), Color(0.85, 0.5, 0.75))
	omni(Vector3(-5.0, y + 0.8, -49.2), Color(1.0, 0.6, 0.85), 0.8, 7.0)
	# The Ghoulith itself: a pale, see-through star with two calm dark eyes, hidden until it rises.
	ghoulith_mat = mat(Color(0.92, 0.94, 1.0, 0.0), 0.2, Color(0.85, 0.9, 1.0), 0.8)
	ghoulith_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghoulith_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ghoulith_star = Node3D.new()
	ghoulith_star.position = Vector3(-5.0, y - 2.5, -49.2)
	add_child(ghoulith_star)
	mesh(sphere(1.0), ghoulith_mat, Vector3.ZERO, Vector3.ZERO, ghoulith_star, false).scale = Vector3(1.0, 1.0, 0.55)
	for i in 5:
		var a := TAU * i / 5.0 + PI / 2.0
		mesh(cyl(0.0, 0.62, 2.2, 10), ghoulith_mat, Vector3(cos(a) * 1.45, sin(a) * 1.45, 0), Vector3(0, 0, a - PI / 2.0), ghoulith_star, false).scale = Vector3(1.0, 1.0, 0.5)
	for ex in [-0.32, 0.32]:
		mesh(sphere(0.13), mat(Color(0.08, 0.06, 0.14), 0.3), Vector3(ex, 0.2, 0.5), Vector3.ZERO, ghoulith_star, false).scale = Vector3(1.0, 1.3, 0.5)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.85, 0.9, 1.0)
	gl.light_energy = 1.0
	gl.omni_range = 8.0
	ghoulith_star.add_child(gl)
	ghoulith_star.visible = false
	visitor_card(Vector3(-1.5, y + 0.02, -42.0), 0.2, "On the deck: \"I stood here and couldn't think of the word. I'd had it the whole way. It was in my pocket.\"")


func _speak_to_face() -> void:
	if ending or stage == 2:
		return
	if stage == 1:
		_ask_home()
		return
	main.call("ask", "Three orange robes stand by the Goblet, under the pink face. They hold out their hands for your star seed.", ["Give them your star seed", "Not yet"], func(k: int) -> void:
		if k == 0:
			_give_seed()
		else:
			note("The robes lower their hands. They will wait. They are very good at waiting.", 5.0))


## Your glows pour into the Goblet, then the star seed itself, and the face opens its eyes.
func _give_seed() -> void:
	stage = 2
	player.set("input_enabled", false)
	var kept := int(main.call("kept_seeds"))
	var gp := Vector3(-5.0, 41.6, -45.0)
	var from := player.global_position + Vector3(0, 1.2, 0)
	for i in kept:
		var s := mesh(sphere(0.08), glow(Color(1.0, 0.85, 0.55), 4.0), from, Vector3.ZERO, null, false)
		var tw := create_tween()
		tw.tween_interval(1.0 + i * 0.5)
		tw.tween_property(s, "global_position", gp + Vector3(0, 0.6, 0), 1.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(s, "global_position", gp, 0.4)
		tw.tween_callback(func() -> void:
			s.queue_free()
			sfx.call("chime"))
	# Last, the star seed itself, a little brighter for every glow it carried.
	var pour := 1.0 + kept * 0.5 + 0.8
	var star_seed := mesh(sphere(0.16), glow(Color(1.0, 0.92, 0.75), 3.0 + kept * 0.6), from, Vector3.ZERO, null, false)
	var stw := create_tween()
	stw.tween_interval(pour)
	stw.tween_property(star_seed, "global_position", gp + Vector3(0, 0.8, 0), 1.6).set_trans(Tween.TRANS_SINE)
	stw.tween_property(star_seed, "global_position", gp, 0.6)
	stw.tween_callback(func() -> void:
		star_seed.queue_free()
		sfx.call("rumble"))
	stw.tween_property(goblet_mat, "emission_energy_multiplier", 2.0 + kept * 0.4, 2.0)
	for lid in face_lids:
		stw.parallel().tween_property(lid, "scale", Vector3(1.0, 0.1, 1.0), 2.5).set_trans(Tween.TRANS_SINE)
	stw.tween_property(ring_mat, "emission_energy_multiplier", 4.0, 2.0)
	stw.tween_callback(func() -> void:
		main.call("announce", "Your star seed is accepted. Oh, you were so very good. I always knew you would be.", 6.0))
	stw.tween_interval(5.0)
	stw.tween_callback(_raise_ghoulith)


## The Ghoulith rises out of the pool below the face: pale, see-through, shaped like a star.
func _raise_ghoulith() -> void:
	if not is_inside_tree():
		return
	ghoulith_star.visible = true
	sfx.call("rumble")
	main.call("show_line", "The pool below the face goes bright. Something pale rises out of it, slowly, shaped like a star. The Ghoulith.", 7.0)
	var tw := create_tween()
	tw.tween_property(ghoulith_star, "position:y", 44.5, 7.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(ghoulith_mat, "albedo_color:a", 0.6, 5.0)
	tw.tween_callback(func() -> void:
		ghoulith_bob = ghoulith_star.create_tween().set_loops()
		ghoulith_bob.tween_property(ghoulith_star, "position:y", 44.8, 2.4).set_trans(Tween.TRANS_SINE)
		ghoulith_bob.tween_property(ghoulith_star, "position:y", 44.3, 2.4).set_trans(Tween.TRANS_SINE)
		main.call("announce", "Emerge.", 3.0))
	tw.tween_interval(2.6)
	tw.tween_callback(func() -> void:
		player.set("input_enabled", true)
		main.call("ask", "The Ghoulith turns toward you. The voice says: Emerge.", ["Unfold."], func(_k: int) -> void:
			answer_unfold()
			stage = 1
			get_tree().create_timer(2.5).timeout.connect(func() -> void:
				if is_inside_tree():
					_ask_home())))


func _ask_home() -> void:
	main.call("ask", "The Ghoulith lowers itself to the deck, close enough to climb on. Where is home?", ["Meadow Run", "The Everhalls", "I don't know yet"], func(k: int) -> void:
		if k == 0:
			_name_home()
		elif k == 1:
			note("The Ghoulith doesn't move. The Everhalls are where you are, not where you're from. Speak to it again when you remember.", 7.0)
		else:
			note("That's all right. The Ghoulith has waited this long. Check your pocket, then speak to it again.", 6.0))


## You say Meadow Run. Someone asks to come along, and you tell them no. Then you ride home.
func _name_home() -> void:
	ending = true
	player.set("input_enabled", false)
	main.call("announce", "Meadow Run. Yes. Float to Meadow Run, little one.", 5.0)
	stowaway.visible = true
	get_tree().create_timer(5.5).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		say(stowaway, "Someone behind you", "Wait. Can I come with you?", "child", 4.0)
		get_tree().create_timer(3.5).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			main.call("ask", "Someone in a lilac robe has followed you up. They ask: Can I come with you?", ["No, you cannot."], func(_k: int) -> void:
				player.set("input_enabled", false)
				main.call("show_line", "You: “No, you cannot.”", 3.5)
				voice.call("say", "No, you cannot.", null, "self")
				get_tree().create_timer(4.0).timeout.connect(_ride_home))))


func _ride_home() -> void:
	if not is_inside_tree():
		return
	main.call("show_line", "They nod, as if they had always known. You climb onto the Ghoulith, and it lifts you toward the face.", 6.0)
	player.set("carried", true)
	if ghoulith_bob != null:
		ghoulith_bob.kill()
	var tw := create_tween()
	var up := Vector3(-5.0, 47.0, -49.0)
	tw.tween_property(player, "global_position", Vector3(-5.0, 45.3, -47.6), 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(player, "global_position", up, 4.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(ghoulith_star, "position", up + Vector3(0, -1.6, 0), 4.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(lumen_mat, "albedo_color:a", 1.0, 3.0)
	tw.parallel().tween_property(lumen_mat, "emission_energy_multiplier", 6.0, 3.0)
	tw.tween_callback(func() -> void:
		main.call("show_line", "The face opens into light. Lumenara. You ride into it.", 5.0)
		main.call("fade_through", _arrive_meadow, 3.0, 3.0))


func _arrive_meadow() -> void:
	if not is_inside_tree():
		return
	in_meadow = true
	player.set("carried", false)
	ghoulith_star.visible = false
	var at := MEADOW + Vector3(0, 0.1, 30.0)
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.call("set_look", 0.0)
	checkpoint = at
	checkpoint_yaw = 0.0
	player.set("input_enabled", true)
	dawn_light.visible = true
	var moon: Node = main.get("moon")
	if moon != null:
		(moon as Node3D).visible = false
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_inside_tree():
			main.call("show_line", "A meadow at dawn. The water is running rightwise again. Stay as long as you like.", 7.0))


# ---------------------------------------------------------------- the meadow at dawn

func _build_meadow() -> void:
	var m := MEADOW
	sky_dome(m + Vector3(0, -30, 0), 300.0, Color(0.55, 0.68, 0.95), Color(1.0, 0.78, 0.55), 0.08)
	var sun := mesh(sphere(16.0), glow(Color(1.0, 0.85, 0.55), 3.0), m + Vector3(-60, 18, -250), Vector3.ZERO, null, false)
	sun.name = "DawnSun"
	dawn_light = DirectionalLight3D.new()
	dawn_light.light_color = Color(1.0, 0.85, 0.65)
	dawn_light.light_energy = 1.1
	dawn_light.shadow_enabled = not on_phone
	dawn_light.transform = Transform3D(Basis.looking_at(Vector3(0.25, -0.3, 1.0).normalized(), Vector3.UP), Vector3.ZERO)
	dawn_light.visible = false
	add_child(dawn_light)
	var grass := surf("ground", Color(0.45, 0.65, 0.35), Color(0.38, 0.58, 0.3), Color(0.5, 0.68, 0.4), 1.5, 0.95, 0.4)
	slab(m.x - 150, m.x + 150, m.z + 150, m.z - 150, 0.0, grass)
	for e in [[Vector3(0, 3, -150), Vector3(300, 6, 1)], [Vector3(0, 3, 150), Vector3(300, 6, 1)], [Vector3(-150, 3, 0), Vector3(1, 6, 300)], [Vector3(150, 3, 0), Vector3(1, 6, 300)]]:
		solid(e[1], m + e[0])
	# Soft hills all round, far off.
	var hill := mat(Color(0.4, 0.6, 0.35), 1.0)
	for i in 14:
		var a := TAU * i / 14.0
		var d := rng.randf_range(160.0, 230.0)
		var h := mesh(sphere(rng.randf_range(40.0, 70.0)), hill, m + Vector3(cos(a) * d, -10.0, sin(a) * d), Vector3.ZERO, null, false)
		h.scale = Vector3(1.4, 0.45, 1.0)
	# The stream, running rightwise, with bright glints carried along it.
	water_plane(m + Vector3(0, 0.06, -20.0), Vector2(300, 5), Color(0.5, 0.75, 0.9))
	var glint_m := glow(Color(1.0, 0.95, 0.85), 2.5)
	for i in (30 if not on_phone else 14):
		var g := mesh(box_mesh(Vector3(0.6, 0.02, 0.08)), glint_m, m + Vector3(rng.randf_range(-140, 140), 0.08, -20.0 + rng.randf_range(-2.0, 2.0)), Vector3.ZERO, null, false)
		glints.append(g)
	# Flowers, a few round trees, and lights floating low over the grass.
	var flower_cols := [Color(1.0, 0.7, 0.8), Color(1.0, 0.9, 0.5), Color(0.8, 0.7, 1.0), Color(1.0, 1.0, 0.95)]
	for i in (140 if not on_phone else 60):
		var p := m + Vector3(rng.randf_range(-70, 70), 0.12, rng.randf_range(-70, 60))
		if absf(p.z - (m.z - 20.0)) < 3.0:
			continue
		var c: Color = flower_cols[i % flower_cols.size()]
		mesh(sphere(0.09), mat(c, 0.6, c, 0.3), p, Vector3.ZERO, null, false)
	var trunk := glazed_mat(Color(0.98, 0.7, 0.8))
	var crown := mat(Color(1.0, 0.65, 0.3), 0.6, Color(1.0, 0.55, 0.2), 0.3)
	for p in [Vector3(-24, 0, -6), Vector3(18, 0, 8), Vector3(32, 0, -42), Vector3(-40, 0, -48), Vector3(6, 0, -64)]:
		var base: Vector3 = m + p
		pillar(base, 0.35, 6.0, trunk, 12)
		mesh(cyl(1.8, 1.8, 0.14, 24), crown, base + Vector3(0, 6.1, 0), Vector3.ZERO, null, false)
	# A soft place in the grass by the water.
	var rest := m + Vector3(6.0, 0, -16.0)
	floor_glow(rest, 1.2, Color(1.0, 0.9, 0.7), 0.5)
	interact_area(self, rest + Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 2.4), "Lie down in the grass", func() -> void:
		if in_meadow:
			main.call("show_line", "You lie down. The grass is warm. Somewhere upstream, someone laughs.", 5.0)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				if is_inside_tree():
					main.call("final_ending", "home")))
	inspect(m + Vector3(-3.0, 0.6, -18.0), Vector3(3.0, 1.2, 2.0), "Look at the water", "The stream runs left to right, the way it used to. Little lights ride on it. One of them looks like it could be yours.")


# ---------------------------------------------------------------- people

func _build_figures() -> void:
	var host := figure("broadcaster", Vector3(4.5, 0, -38.0), PI / 2.0, "pace", {"roam": 4.0, "walk_speed": 0.4})
	talker(host, "The Broadcaster", [
		"Every room you passed is still on. Somebody has to watch them. Tonight, it's me.",
		"The studio's upstairs. The voice doesn't need anyone at the desk. It never did.",
		"I saw you in the canal street. You were very careful with the planks.",
	], "pa")
	var crown := figure("crown", Vector3(-2.0, 32, -28.0), PI * 0.8, "stand")
	talker(crown, "The Crowned One", [
		"Emerge. The chair is yours, if you want it. Most people who sit in it stay.",
		"Or go up. The pink face is on the roof. Take your star seed to the orange robes.",
	], "tall")
	# Three orange robes round the Goblet, waiting for your star seed.
	var robe_spots := [[Vector3(-7.6, 40, -44.2), PI * 0.35], [Vector3(-2.4, 40, -44.2), -PI * 0.35], [Vector3(-5.0, 40, -42.2), PI]]
	for i in 3:
		var robe := figure("orange_robe", robe_spots[i][0], float(robe_spots[i][1]), "stand", {"greeted": i != 2})
		if i == 2:
			talker(robe, "The orange robes", [
				"Emerge. We have kept the Goblet warm for you.",
				"Your one star seed. Every glow you held is in it now. Give it, and the Ghoulith will rise.",
				"Turn the wheel. Bestow the wet. As above the eye, so below the will.",
			], "tall")
	# Someone in a lilac robe who followed you all the way up, standing back until the end.
	stowaway = figure("lilac_traveller", Vector3(-1.0, 40, -38.5), PI * 0.85, "stand", {"greeted": true})
	stowaway.visible = false
	var teacher := figure("teacher", Vector3(-8.0, 8, -30.0), PI * 0.75, "stand")
	talker(teacher, "The Teacher", [
		"The song is four notes. Gold first. You've heard it before, out in the square.",
		"The jingle machine plays it for anyone who asks. Ask it.",
	], "hostess")
	var g := figure("gardener", MEADOW + Vector3(-6.0, 0, -12.0), PI * 0.2, "kneel")
	talker(g, "A Foldren gardener", [
		"Oh, you're back. The water's running the right way again. Did you notice?",
		"Stay as long as you like. No more Indigo, and no more halls. The Ghoulith brought you. It brings everyone, in the end.",
	], "usher")
	figure("pod_child", MEADOW + Vector3(10.0, 0, -4.0), 0.0, "wander", {"roam": 8.0})
	# The Ghoulith, resting in the grass by the stream after the ride.
	var rest_m := mat(Color(0.92, 0.94, 1.0, 0.55), 0.2, Color(0.85, 0.9, 1.0), 0.6)
	rest_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var resting := Node3D.new()
	resting.position = MEADOW + Vector3(14.0, 0.6, -14.0)
	resting.rotation = Vector3(-PI / 2.0 + 0.25, 0.6, 0)
	add_child(resting)
	mesh(sphere(1.0), rest_m, Vector3.ZERO, Vector3.ZERO, resting, false).scale = Vector3(1.0, 1.0, 0.55)
	for i in 5:
		var a := TAU * i / 5.0 + PI / 2.0
		mesh(cyl(0.0, 0.62, 2.2, 10), rest_m, Vector3(cos(a) * 1.45, sin(a) * 1.45, 0), Vector3(0, 0, a - PI / 2.0), resting, false).scale = Vector3(1.0, 1.0, 0.5)
	inspect(MEADOW + Vector3(14.0, 0.8, -14.0), Vector3(4.0, 1.6, 4.0), "Look at the Ghoulith", "The Ghoulith lies in the grass like a star someone set down. It is breathing, very slowly. It looks pleased with itself.")
	figure("lamplighter_kid", MEADOW + Vector3(-16.0, 0, 6.0), 0.0, "wander", {"roam": 8.0})


func _build_areas() -> void:
	area("bridge", Vector3(0, 2.0, -6.0), Vector3(10, 8.0, 40), Color(0.35, 0.42, 0.7), 0.05, Color(0.3, 0.36, 0.62), 0.05, ["wood", 20.0, 0.0])
	area("monitors", Vector3(0, 4.0, -39.0), Vector3(30, 8.0, 30), Color(0.08, 0.1, 0.3), 0.01, Color(0.18, 0.22, 0.55), 0.01, ["tile", 10.0, 0.2], "Every room is still on. Please don't change the channel.")
	area("studio", Vector3(-4.5, 12.0, -39.0), Vector3(21, 8.0, 30), Color(0.08, 0.1, 0.32), 0.006, Color(0.2, 0.22, 0.55), 0.0, ["carpet", 4.0, 0.05])
	area("spine", Vector3(10.5, 24.5, -39.0), Vector3(9, 33.0, 30), Color(0.04, 0.05, 0.2), 0.02, Color(0.12, 0.14, 0.4), 0.02, ["metal", 8.0, 0.4], "Mind the stairs. There are fewer lights the higher you go. That is by design.")
	area("control", Vector3(-4.5, 36.0, -39.0), Vector3(21, 8.0, 30), Color(0.06, 0.08, 0.28), 0.004, Color(0.2, 0.22, 0.52), 0.0, ["carpet", 5.0, 0.05], "This is the control room. The chair has been kept for you.")
	area("control", Vector3(0, 47.0, -39.0), Vector3(32, 14.0, 32), Color(0.1, 0.14, 0.4), 0.004, Color(0.3, 0.3, 0.6), 0.0, ["stone", 30.0, 0.0])
	area("meadow", MEADOW + Vector3(0, 6.0, 0), Vector3(300, 20.0, 300), Color(1.0, 0.85, 0.7), 0.004, Color(0.75, 0.72, 0.7), 0.0, ["grass", 40.0, 0.0])


# ---------------------------------------------------------------- every frame

func _tick(delta: float) -> void:
	var p := player.global_position
	# The monitors turn, all together, to face the same spot: just behind you.
	if current_area == "monitors":
		var cam := get_viewport().get_camera_3d()
		var behind := p
		if cam != null:
			var back := cam.global_transform.basis.z
			behind = p + Vector3(back.x, 0, back.z).normalized() * 2.5
		for s in stands:
			var pivot: Node3D = s[0]
			var want := atan2(behind.x - pivot.global_position.x, behind.z - pivot.global_position.z)
			pivot.rotation.y = lerp_angle(pivot.rotation.y, want, clampf(delta * 0.5, 0.0, 1.0))
	if not on_phone or int(t * 10.0) % 3 == 0:
		for i in hall_screens.size():
			hall_screens[i].emission_energy_multiplier = 0.9 + sin(t * 7.0 + i * 1.7) * 0.12
	# The microphone keeps talking whether or not anyone is in the room.
	if current_area == "studio" and not ending:
		mic_timer -= delta
		if mic_timer <= 0.0:
			mic_timer = 24.0
			say(mic, "The announcer", MIC_LINES[mic_index % MIC_LINES.size()], "pa", 8.0)
			mic_index += 1
		on_air_mat.emission_energy_multiplier = 2.2 + sin(t * 3.0) * 0.4
	# The Sunray Guards bow as you climb past them, and stay bowed.
	for g in guards:
		if not bool(g.get("asleep")) and absf(p.y - g.global_position.y) < 2.0 and p.distance_to(g.global_position) < 6.0:
			g.set("asleep", true)
	if in_meadow:
		for gl in glints:
			gl.position.x += delta * 1.6
			if gl.position.x > MEADOW.x + 145.0:
				gl.position.x = MEADOW.x - 145.0


## From Emmanuel's Everhalls recordings (IMG_49125, 49130, 49128): a column of violet
## light on the deck with robed folk in a ring round it, reaching in, and a tall
## pointed window of hazy light behind the monitor hall.
func _fold_dress() -> void:
	var c := Vector3(9.0, 40.0, -44.0)
	var col_m := mat(Color(0.7, 0.5, 1.0, 0.35), 0.2, Color(0.66, 0.45, 1.0), 2.2)
	col_m.albedo_color.a = 0.35
	col_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	col_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh(cyl(0.7, 0.9, 16.0, 24), col_m, c + Vector3(0, 8.0, 0), Vector3.ZERO, null, false)
	omni(c + Vector3(0, 2.0, 0), Color(0.66, 0.45, 1.0), 1.2, 10.0)
	var hoods := [Color(0.98, 0.5, 0.16), Color(0.82, 0.4, 0.75), Color(0.45, 0.42, 0.9), Color(0.92, 0.88, 0.82)]
	robe_ring(c, 2.6, 8, hoods)
	arch_window(Vector3(0, 0.0, -53.7), 0.0, 4.0, 7.5)
