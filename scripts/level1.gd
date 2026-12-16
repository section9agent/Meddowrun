extends "res://scripts/level_base.gd"
## Level 1, Commonplace (the old Welcome Dome). Built entirely in code. You walk toward -z.
##
##   Court     z   6 ..  -34   peach arch court, mint pool, painted sun window
##   Tunnel    z -34 ..  -64   mauve arch-in-arch corridor, glowing floor line, flower basins
##   Hall      z -64 .. -114   checkerboard mirror hall; side door to Lost Property (x 6..19, with a mezzanine)
##   Gallery   z -114.. -144   smoke tubes and a bench
##   Garden    z -144.. -194   arch garden on indigo carpet, the Visitor
##   Plaza     z -194.. -232   pink arcades under a starry sky, the Veiled Choir and the pyramid
##   Lane      z -239.. -300   snowy lane under hanging lamps, the Lamplighter
##   Forest    z -300.. -360   misty path, blue moon, the saucer
##   Overlook  z -360.. -378   above the fog sea; the walkway out


var hall_discs: Array[MeshInstance3D] = []
var lamps: Array[Node3D] = []
var walkway_marks: Array[MeshInstance3D] = []
var choir_synth: Node = null
var circle_done := false
var door_slab: Node3D = null
var floor_sigil_mat: ShaderMaterial = null
var face_sigil_mat: ShaderMaterial = null

# The court puzzle and the things you can use (see _build_court_upper).
var niche_panels: Array[MeshInstance3D] = []
var niche_lamps: Array[MeshInstance3D] = []
var niche_lights: Array[OmniLight3D] = []
var niche_colors := [0, 0, 0]
var niche_blocker: StaticBody3D = null
var niche_solved := false
var slide_index := 0
var slides: Array[Node3D] = []
var phone_ringing := false
var phone_answered := false
var phone_player: AudioStreamPlayer3D = null
var bust_parts: Array = []
var booth_light: OmniLight3D = null
var booth_writing: Label3D = null
var stamps := 0
var souvenir_index := 0
var greet_index := 0


# ================================================================== build

func _ready() -> void:
	rng.seed = 1977
	zone_floors = ZONE_FLOORS
	level_index = 1
	level_title = "Commonplace"
	start_zone = "court"
	kill_y = -8.0
	intro_line = "Emerge. Welcome to Commonplace, little one. The Grand Votive is so very proud of you for waking. Someone will be with you shortly."
	_build_court()
	_build_court_upper()
	_build_tunnel()
	_build_hall()
	_build_lost_property()
	_build_gallery()
	_build_garden()
	_build_plaza()
	_build_lane()
	_build_forest()
	_build_overlook()
	_build_zones()
	_build_npcs()


# ------------------------------------------------------------------ court

func _build_court() -> void:
	var peach := surf("plaster", Color(0.96, 0.66, 0.52), Color.BLACK, Color.BLACK, 1.0, 0.85, 0.7)
	var peach_dark := surf("plaster", Color(0.86, 0.5, 0.4), Color.BLACK, Color.BLACK, 1.0, 0.85, 0.7)
	var cream := surf("terrazzo", Color(0.98, 0.86, 0.74), Color(0.85, 0.48, 0.38), Color(0.55, 0.78, 0.72), 1.0, 0.2, 0.4)
	var mint_tile := surf("tile", Color(0.45, 0.85, 0.76), Color.BLACK, Color(0.85, 0.92, 0.9), 0.25, 0.15, 0.8)
	var white := mat(Color(0.97, 0.95, 0.92), 0.4)

	# Floor in pieces around a sunken pool (pool: x -6..6, z -8..-22).
	block(Vector3(10, 0.5, 41), Vector3(-10.5, -0.25, -14), cream)
	block(Vector3(10, 0.5, 41), Vector3(10.5, -0.25, -14), cream)
	block(Vector3(12, 0.5, 14.5), Vector3(0, -0.25, -0.75), cream)
	block(Vector3(12, 0.5, 12.5), Vector3(0, -0.25, -28.25), cream)
	# The pool itself: tiled basin and very still water.
	block(Vector3(12, 0.3, 14), Vector3(0, -1.05, -15), mint_tile)
	var water := mat(Color(0.5, 0.9, 0.82), 0.02, Color(0.35, 0.8, 0.7), 0.25, 0.1)
	mesh(box_mesh(Vector3(12, 0.02, 14)), water, Vector3(0, -0.18, -15), Vector3.ZERO, null, false)
	# Coping lip, and invisible rails so nobody falls in.
	for side in [-1.0, 1.0]:
		block(Vector3(0.3, 0.12, 14.6), Vector3(6.15 * side, 0.06, -15), white)
		block(Vector3(12.6, 0.12, 0.3), Vector3(0, 0.06, -15 + 7.15 * side), white)
		solid(Vector3(0.2, 1.2, 14.6), Vector3(6.2 * side, 0.6, -15))
		solid(Vector3(12.6, 1.2, 0.2), Vector3(0, 0.6, -15 + 7.2 * side))
	omni(Vector3(0, 0.2, -15), Color(0.55, 1.0, 0.85), 1.1, 9.0)

	# Walls. The left wall has a big arched window onto a painted sunset.
	# The back wall has a doorway high up, onto the balcony, into the projection booth.
	arch_wall(31, 9, 0.5, Vector3(0, 0, 6.25), true, [[0.0, 4.2, 1.4, 1.9]], peach)
	arch_wall(40, 9, 0.5, Vector3(-15.25, 0, -14), false, [[0.0, 1.8, 4.6, 3.2]], peach)
	# The right wall hides a small room behind the last niche (opened by the lamp puzzle).
	arch_wall(40, 9, 0.5, Vector3(15.25, 0, -14), false, [[-14.0, 0.6, 1.6, 1.6]], peach)
	block(Vector3(31, 0.4, 40.5), Vector3(0, 9.2, -14), peach_dark)
	# Front wall with the arch into the tunnel.
	arch_wall(31, 9, 0.6, Vector3(0, 0, -34), true, [[0.0, 0.0, 4.0, 3.0]], peach)
	# Layered arch frames around that doorway, five deep, from white to deep peach,
	# like the nested arches in your pictures.
	var ring_cols := [white, surf("plaster", Color(1.0, 0.8, 0.66)), surf("plaster", Color(0.98, 0.7, 0.56)),
		surf("plaster", Color(0.94, 0.6, 0.48)), surf("plaster", Color(0.86, 0.5, 0.42))]
	for i in 5:
		var w := 5.0 + i * 1.4
		var ring := arch_wall(w + 1.1, 5.6 + i * 0.8, 0.3, Vector3(0, 0, -33.55 + i * 0.3), true, [[0.0, 0.0, w, 3.0]], ring_cols[i], false)
		ring.name = "StepArch%d" % i

	# Painted sunset behind the window, and the hazy beam it throws.
	var backdrop := shader_mat("res://shaders/backdrop.gdshader", {
		"top_color": Color(0.55, 0.32, 0.55), "bottom_color": Color(1.0, 0.72, 0.5),
		"orb_color": Color(1.0, 0.45, 0.12), "orb_pos": Vector2(0.5, 0.55), "orb_radius": 0.14,
		"hill_color": Color(0.85, 0.48, 0.42), "star_amount": 0.0, "energy": 1.4})
	var quad := QuadMesh.new()
	quad.size = Vector2(16, 11)
	mesh(quad, backdrop, Vector3(-19.5, 4.5, -14), Vector3(0, PI / 2.0, 0), null, false)
	var beam := cyl(1.6, 4.2, 14.0, 24)
	beam.cap_top = false
	beam.cap_bottom = false
	var beam_m := shader_mat("res://shaders/beam.gdshader", {"color": Color(1.0, 0.6, 0.32), "strength": 0.22})
	var bm := mesh(beam, beam_m, Vector3(-9.5, 3.2, -14), Vector3(0, 0, deg_to_rad(62)), null, false)
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := SpotLight3D.new()
	sun.position = Vector3(-17.5, 6.8, -14)
	sun.rotation = Vector3(0, -PI / 2.0, 0)
	sun.rotate_object_local(Vector3.RIGHT, deg_to_rad(-28))
	sun.light_color = Color(1.0, 0.62, 0.35)
	sun.light_energy = 6.0
	sun.spot_range = 26.0
	sun.spot_angle = 16.0
	sun.light_volumetric_fog_energy = 3.0
	sun.shadow_enabled = true
	add_child(sun)

	# Arched niches along the right wall, each with a soft glow inside.
	for i in 4:
		var z := -4.0 - i * 8.0
		var niche := mesh(box_mesh(Vector3(0.1, 3.2, 2.4)), peach_dark, Vector3(14.95, 2.4, z))
		niche.name = "Niche"
		mesh(cyl(1.2, 1.2, 0.1, 32), peach_dark, Vector3(14.95, 4.0, z), Vector3(0, 0, PI / 2.0))
		var lamp_m := glow(Color(1.0, 0.8, 0.6), 2.5)
		var lamp := mesh(sphere(0.25), lamp_m, Vector3(14.6, 2.6, z), Vector3.ZERO, null, false)
		var light := omni(Vector3(14.0, 2.6, z), Color(1.0, 0.7, 0.5), 0.6, 5.0)
		niche_panels.append(niche)
		niche_lamps.append(lamp)
		niche_lights.append(light)

	# Ceiling discs.
	for x in [-8.0, 0.0, 8.0]:
		for z in [-4.0, -15.0, -26.0]:
			mesh(cyl(1.3, 1.3, 0.08, 40), glow(Color(1.0, 0.88, 0.75), 1.6), Vector3(x, 8.95, z), Vector3.ZERO, null, false)
	omni(Vector3(0, 7, -6), Color(1.0, 0.8, 0.65), 1.4, 16.0)
	omni(Vector3(0, 7, -25), Color(1.0, 0.8, 0.65), 1.4, 16.0)

	# An orange spiral stair in the corner that goes up into the ceiling.
	var orange := mat(Color(1.0, 0.5, 0.22), 0.45)
	mesh(cyl(0.18, 0.18, 9.0, 16), white, Vector3(11.5, 4.5, -29.5))
	for i in 26:
		var step := Node3D.new()
		step.position = Vector3(11.5, 0.3 + i * 0.33, -29.5)
		step.rotation.y = i * 0.42
		add_child(step)
		mesh(box_mesh(Vector3(1.6, 0.08, 0.55)), orange, Vector3(0.85, 0, 0), Vector3.ZERO, step)
	solid(Vector3(3.6, 9, 3.6), Vector3(11.5, 4.5, -29.5))

	if not on_phone:
		var probe := ReflectionProbe.new()
		probe.position = Vector3(0, 4.5, -14)
		probe.size = Vector3(30, 9, 40)
		probe.box_projection = true
		add_child(probe)


# ------------------------------------------------------------ court, upper floor

const LAMP_COLORS := [Color(1.0, 0.8, 0.6), Color(0.45, 1.0, 0.8), Color(1.0, 0.5, 0.18), Color(0.78, 0.55, 1.0)]
const LAMP_NAMES := ["warm white", "mint", "orange", "lilac"]
const LAMP_TARGET := [1, 2, 3]   # mint, orange, lilac: the order shown on the second slide





func _build_court_upper() -> void:
	var terrazzo := surf("terrazzo", Color(0.98, 0.86, 0.74), Color(0.85, 0.48, 0.38), Color(0.55, 0.78, 0.72), 1.0, 0.2, 0.4)
	var white := mat(Color(0.97, 0.95, 0.92), 0.4)
	var brass := mat(Color(0.95, 0.72, 0.4), 0.3, Color.BLACK, 0.0, 0.85)

	# --- The stair up the left wall: you climb toward the back of the court.
	var steps := 21
	var run := 10.0
	var rise := 4.2
	for i in steps:
		var top := (i + 1) * rise / steps
		var depth := run / steps
		var cz := -8.0 + (i + 0.5) * depth
		mesh(box_mesh(Vector3(2.0, top, depth)), terrazzo, Vector3(-14.0, top / 2.0, cz))
		var under := i * rise / steps - 0.1
		if under > 0.35:
			solid(Vector3(2.0, under, depth), Vector3(-14.0, under / 2.0, cz))
	# One smooth slope underfoot, so walking up feels like steps without catching on them.
	var slope := atan2(rise, run)
	solid(Vector3(2.0, 0.2, sqrt(run * run + rise * rise)), Vector3(-14.0, rise / 2.0 - 0.1, -3.0), Vector3(-slope, 0, 0))
	# A brass handrail on the open side.
	var rail := mesh(cyl(0.03, 0.03, sqrt(run * run + rise * rise), 10), brass, Vector3(-12.95, rise / 2.0 + 0.95, -3.0), Vector3(PI / 2.0 - slope, 0, 0))
	rail.rotation = Vector3(PI / 2.0 - slope, 0, 0)
	for i in 6:
		var f := i / 5.0
		mesh(cyl(0.02, 0.02, 0.95, 8), brass, Vector3(-12.95, f * rise + 0.47, -8.0 + f * run))

	# --- The balcony along the back wall.
	block(Vector3(30.0, 0.3, 4.0), Vector3(0, 4.05, 4.0), terrazzo)
	solid(Vector3(28.0, 1.1, 0.1), Vector3(1.0, 4.75, 2.05))
	mesh(box_mesh(Vector3(28.0, 0.06, 0.12)), brass, Vector3(1.0, 5.25, 2.05))
	for i in 36:
		mesh(cyl(0.018, 0.018, 1.05, 8), white, Vector3(-12.8 + i * 0.8, 4.72, 2.05))
	omni(Vector3(0, 3.4, 4.0), Color(1.0, 0.78, 0.6), 0.6, 7.0)
	omni(Vector3(-6, 7.5, 4.0), Color(1.0, 0.8, 0.65), 0.7, 8.0)
	floor_zone(Vector3(0, 5.3, 4.0), Vector3(30.0, 2.0, 3.8), "tile", 0.7, 0.14)

	# --- The projection booth, through the high doorway.
	var carpet := surf("carpet", Color(0.42, 0.2, 0.14), Color(0.78, 0.45, 0.2), Color.BLACK, 1.0, 1.0, 0.6)
	var panel := surf("wood", Color(0.5, 0.3, 0.18), Color(0.35, 0.2, 0.12), Color.BLACK, 0.3, 0.55, 0.6)
	block(Vector3(8.5, 0.3, 6.5), Vector3(0, 4.05, 9.5), carpet)
	block(Vector3(0.5, 3.2, 6.5), Vector3(-4.25, 5.8, 9.5), panel)
	block(Vector3(0.5, 3.2, 6.5), Vector3(4.25, 5.8, 9.5), panel)
	block(Vector3(9.0, 3.2, 0.5), Vector3(0, 5.8, 12.75), panel)
	block(Vector3(9.0, 0.3, 6.5), Vector3(0, 7.35, 9.5), surf("plaster", Color(0.3, 0.22, 0.2)))
	floor_zone(Vector3(0, 5.3, 9.5), Vector3(8.0, 2.0, 6.0), "carpet", 0.2, 0.03)
	booth_light = omni(Vector3(0, 6.9, 9.5), Color(1.0, 0.72, 0.5), 0.9, 8.0)

	# The screen on the far wall, and the slides it shows.
	mesh(box_mesh(Vector3(3.2, 2.0, 0.04)), mat(Color(0.95, 0.94, 0.9), 0.9, Color(1.0, 0.95, 0.85), 0.25), Vector3(0, 5.7, 12.45))
	var slide_texts := [
		["EMERGE. UNFOLD.", "Welcome, Foldren, to Commonplace\nMeadow Run · First Wing"],
		["THE WAY IS LIT IN ORDER", ""],
		["HOLD THE GLOW", "The warmth endures.\nYou may stay as long as you like."],
		["LOST PROPERTY", "one face · one voice · one weight\none glow · one way home\n(all unclaimed)"],
	]
	for i in slide_texts.size():
		var holder := Node3D.new()
		holder.position = Vector3(0, 5.7, 12.4)
		holder.rotation.y = PI
		add_child(holder)
		label(slide_texts[i][0], Vector3(0, 0.45, 0), Vector3.ZERO, 64, Color(0.35, 0.18, 0.3), holder)
		label(slide_texts[i][1], Vector3(0, -0.25, 0), Vector3.ZERO, 36, Color(0.4, 0.25, 0.35), holder)
		if i == 1:
			for k in 3:
				var dot := mesh(cyl(0.22, 0.22, 0.01, 32), glow(LAMP_COLORS[LAMP_TARGET[k]], 1.6), Vector3(-0.7 + k * 0.7, -0.2, 0.0), Vector3(PI / 2.0, 0, 0), holder, false)
				dot.name = "Dot%d" % k
		holder.visible = i == 0
		slides.append(holder)
	# The projector itself, on a little table, throwing its cone of light.
	block(Vector3(1.0, 0.8, 0.7), Vector3(0, 4.6, 8.0), panel)
	var proj := mesh(box_mesh(Vector3(0.45, 0.3, 0.55)), mat(Color(0.2, 0.2, 0.22), 0.4, Color.BLACK, 0.0, 0.5), Vector3(0, 5.15, 8.0))
	mesh(cyl(0.08, 0.08, 0.18, 16), mat(Color(0.1, 0.1, 0.12), 0.2), Vector3(0, 5.15, 8.35), Vector3(PI / 2.0, 0, 0))
	var cone := cyl(0.05, 1.2, 4.0, 24)
	cone.cap_top = false
	cone.cap_bottom = false
	var cm := mesh(cone, shader_mat("res://shaders/beam.gdshader", {"color": Color(1.0, 0.9, 0.75), "strength": 0.12}), Vector3(0, 5.4, 10.4), Vector3(-PI / 2.0 + 0.06, 0, 0), null, false)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interact_area(proj, Vector3.ZERO, Vector3(0.8, 0.7, 0.9), "Next slide", func() -> void:
		sfx.call("click")
		slides[slide_index].visible = false
		slide_index = (slide_index + 1) % slides.size()
		slides[slide_index].visible = true)

	# A light switch by the door. In the dark, the wall says something.
	var plate := mesh(box_mesh(Vector3(0.04, 0.16, 0.1)), white, Vector3(4.0, 5.5, 7.2))
	booth_writing = label("THE CLOUDSPILL CAME\nAND THE WATER CHOSE ITS OWN PATH", Vector3(-3.97, 5.8, 9.5), Vector3(0, PI / 2.0, 0), 80, Color(0.55, 1.0, 0.85))
	booth_writing.modulate.a = 0.0
	interact_area(plate, Vector3.ZERO, Vector3(0.4, 0.5, 0.5), "Light switch", func() -> void:
		sfx.call("click")
		var on := booth_light.visible
		booth_light.visible = not on
		create_tween().tween_property(booth_writing, "modulate:a", 0.85 if on else 0.0, 2.5 if on else 0.3))

	# Visitor card 1, left on the projector table.
	_visitor_card(Vector3(0.35, 5.01, 7.8), 0.4, "A visitor card, written in blue ink:\n“Day one in Commonplace. Lovely weather, somehow. I drank the Sacred Indigo at the first threshold and forgot my name. They say it comes back under Thundertop.” The signature has been scratched out.")

	# --- A speaking bust on the balcony. It starts to hum when you first step up there.
	var phone := Node3D.new()
	phone.position = Vector3(8.0, 4.2, 5.85)
	phone.rotation.y = PI
	add_child(phone)
	bust_parts = bust_shape(phone)
	phone_player = AudioStreamPlayer3D.new()
	phone_player.stream = sfx.call("make_hum")
	phone_player.position = Vector3(0, 1.5, 0)
	phone_player.volume_db = -10.0
	phone_player.unit_size = 4.0
	phone.add_child(phone_player)
	phone_player.finished.connect(func() -> void:
		if phone_ringing and not phone_answered:
			phone_player.play())
	trigger(Vector3(0, 5.3, 4.0), Vector3(30.0, 2.0, 3.8), func() -> void:
		phone_ringing = true
		phone_player.play())
	interact_area(phone, Vector3(0, 1.5, 0.1), Vector3(0.8, 0.9, 0.7), "Lean close to the bust", func() -> void:
		if phone_answered:
			note("Its eyes are shut again. It is humming something very old, under its breath.")
			return
		phone_answered = true
		phone_ringing = false
		phone_player.stop()
		bust_eyes(bust_parts, true)
		_phone_call(phone))

	# --- A souvenir machine under the balcony.
	var vend := Node3D.new()
	vend.position = Vector3(10.5, 0, 5.4)
	vend.rotation.y = PI
	add_child(vend)
	block(Vector3(1.2, 2.0, 0.8), Vector3(10.5, 1.0, 5.4), glazed_mat(Color(0.35, 0.75, 0.7)))
	mesh(box_mesh(Vector3(0.9, 1.0, 0.02)), mat(Color(1.0, 0.9, 0.7), 0.2, Color(1.0, 0.85, 0.6), 0.9), Vector3(0, 1.3, 0.41), Vector3.ZERO, vend)
	label("SOUVENIRS\n25¢", Vector3(0, 1.95, 0.42), Vector3.ZERO, 40, Color(1.0, 0.95, 0.85), vend)
	mesh(box_mesh(Vector3(0.6, 0.18, 0.06)), mat(Color(0.05, 0.05, 0.06), 0.3), Vector3(0, 0.45, 0.41), Vector3.ZERO, vend)
	interact_area(vend, Vector3(0, 1.1, 0.5), Vector3(1.0, 1.6, 0.4), "Press a button", func() -> void:
		sfx.call("click")
		var things := [
			"A small plastic sun drops into the tray. It is warm.",
			"A key drops out, for a door that is not in this building.",
			"Nothing drops out. The machine thanks you anyway.",
			"A tiny folded map of Meadow Run. Every path on it ends at the Everhalls.",
			"A ticket stub, already punched. It has someone else's name on it.",
		]
		note(things[souvenir_index % things.size()])
		souvenir_index += 1)

	# --- The niche lamps. Turning them to the slide's colours opens the last niche.
	for i in 3:
		var lamp := niche_lamps[i]
		interact_area(lamp, Vector3.ZERO, Vector3(0.8, 1.0, 1.4), "Turn the lamp", func() -> void:
			niche_colors[i] = (niche_colors[i] + 1) % LAMP_COLORS.size()
			_set_lamp(i, niche_colors[i])
			sfx.call("click")
			_check_niches())
	# Behind the last niche: a little room up a step you have to jump.
	niche_blocker = solid(Vector3(0.6, 2.6, 1.8), Vector3(15.25, 1.9, -28.0))
	block(Vector3(3.5, 0.6, 3.6), Vector3(17.0, 0.3, -28.0), carpet)
	block(Vector3(0.5, 3.0, 3.6), Vector3(19.0, 2.1, -28.0), peach_mat())
	block(Vector3(3.5, 3.0, 0.4), Vector3(17.0, 2.1, -30.0), peach_mat())
	block(Vector3(3.5, 3.0, 0.4), Vector3(17.0, 2.1, -26.0), peach_mat())
	block(Vector3(3.5, 0.3, 3.6), Vector3(17.0, 3.75, -28.0), peach_mat())
	floor_zone(Vector3(17.0, 1.6, -28.0), Vector3(3.0, 1.8, 3.0), "carpet", 0.2, 0.03)
	omni(Vector3(17.0, 3.0, -28.0), Color(1.0, 0.75, 0.55), 0.8, 5.0)
	# The stamp machine and the second visitor card.
	var stamp := Node3D.new()
	stamp.position = Vector3(18.3, 0.6, -28.6)
	stamp.rotation.y = -PI / 2.0
	add_child(stamp)
	mesh(box_mesh(Vector3(0.6, 1.1, 0.5)), glazed_mat(Color(0.85, 0.35, 0.3)), Vector3(0, 0.55, 0), Vector3.ZERO, stamp)
	mesh(cyl(0.07, 0.07, 0.05, 20), mat(Color(1.0, 0.9, 0.5), 0.3, Color(1.0, 0.8, 0.4), 1.5), Vector3(0, 1.0, 0.25), Vector3(PI / 2.0, 0, 0), stamp)
	label("GLOW\n1 OF 9", Vector3(0, 0.7, 0.26), Vector3.ZERO, 28, Color(1.0, 0.95, 0.85), stamp)
	var star_seed := mesh(sphere(0.09), mat(Color(1.0, 0.92, 0.7), 0.2, Color(1.0, 0.78, 0.45), 4.0), Vector3(0, 1.28, 0), Vector3.ZERO, stamp, false)
	var seed_tw := star_seed.create_tween().set_loops()
	seed_tw.tween_property(star_seed, "position:y", 1.36, 1.6).set_trans(Tween.TRANS_SINE)
	seed_tw.tween_property(star_seed, "position:y", 1.28, 1.6).set_trans(Tween.TRANS_SINE)
	if main.call("has_seed", 1):
		star_seed.visible = false
	interact_area(stamp, Vector3(0, 0.8, 0.2), Vector3(0.7, 0.8, 0.5), "Take the glow", func() -> void:
		if not bool(main.call("collect_seed", 1)):
			note("The glow is already with you. Your star seed hums when you walk.")
			return
		stamps = 1
		seed_tw.kill()
		star_seed.visible = false
		note("You take the glow. It sinks into the star seed you carry, and the lamps nearby lean toward it.", 6.0))
	_visitor_card(Vector3(16.6, 0.62, -26.8), 0.0, "A visitor card, the ink a little smudged:\n“Drank the Sacred Indigo at the second threshold and forgot my face. The Hostess wears one now. The orange robes said it was a fair trade. It still smiles, so that's all right.”")

	# --- Someone who gave up their weight, drifting high above the pool.
	npc("floater", Vector3(-2.0, 0, -16.0), 0.4, {"hover_base": 6.2, "robe_color": Color(0.55, 0.85, 0.75), "disc_color": Color(1.0, 0.85, 0.6)})

	# --- The pool, which pushes back.
	interact_area(self, Vector3(0, 0.4, -8.3), Vector3(11.0, 0.8, 0.6), "Touch the water", func() -> void:
		note("The water is warm, and it moves against your hand, the other way from how you pushed it. It is choosing its own path."))


func _set_lamp(i: int, c: int) -> void:
	var col: Color = LAMP_COLORS[c]
	var m := niche_lamps[i].material_override as StandardMaterial3D
	m.albedo_color = col * 0.25
	m.emission = col
	niche_lights[i].light_color = col


func _check_niches() -> void:
	if niche_solved:
		return
	for k in 3:
		if niche_colors[k] != LAMP_TARGET[k]:
			return
	niche_solved = true
	sfx.call("rumble")
	main.call("announce", "Thank you. The way is lit. Hold the glow.")
	var panel := niche_panels[3]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "position:y", -1.4, 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(niche_lamps[3], "position:y", -0.6, 4.0).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func() -> void:
		if niche_blocker != null:
			niche_blocker.queue_free()
			niche_blocker = null)


func _visitor_card(pos: Vector3, yaw: float, text: String) -> void:
	var card := mesh(box_mesh(Vector3(0.22, 0.01, 0.15)), mat(Color(0.98, 0.93, 0.82), 0.8, Color(1.0, 0.95, 0.85), 0.15), pos, Vector3(0, yaw, 0))
	interact_area(card, Vector3(0, 0.1, 0), Vector3(0.5, 0.4, 0.5), "Read the card", func() -> void:
		note(text, 9.0))


func _phone_call(phone: Node3D) -> void:
	var lines := [
		"Oh. Emerge.",
		"@unfold",
		"You still sound like yourself.",
		"Don't drink the Sacred Indigo at the thresholds. It calms the rooms, but it takes your memories. The natural kind under Thundertop gives them back.",
		"Gather the glows. Nine. Your star seed needs their light, or the Ghoulith won't rise.",
		"In the Everhalls, give your star seed to the orange robes. Then say Meadow Run. Nobody remembers to.",
	]
	var delay := 0.6
	for line in lines:
		if line == "@unfold":
			# The caller waits for the answer, and you give it.
			get_tree().create_timer(delay).timeout.connect(func() -> void: answer_unfold())
			delay += 2.6
			continue
		# Wait for the spoken line to finish (or about 5.6 s for the made-up voice).
		var len_s := maxf(5.6, float(voice.call("line_length", line, "clerk")) + 0.9)
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			bust_talk(bust_parts, len_s - 1.0)
			say(phone, "The bust", line, "clerk", 4.8))
		delay += len_s
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		bust_eyes(bust_parts, false)
		note("Its eyes close. The hum goes on, a long way inside it."))


func peach_mat() -> Material:
	return surf("plaster", Color(0.96, 0.66, 0.52), Color.BLACK, Color.BLACK, 1.0, 0.85, 0.7)


# ----------------------------------------------------------------- tunnel

func _build_tunnel() -> void:
	# After the mauve corridor picture: arch inside arch inside arch, all in soft mauve,
	# a single glowing line running down the middle of the floor, and a white basin of
	# flowers waiting at the far end.
	var mauve := Color(0.74, 0.52, 0.68)
	var lilac := Color(0.66, 0.56, 0.9)
	var carpet := surf("carpet", Color(0.55, 0.38, 0.55), Color(0.68, 0.48, 0.62), Color.BLACK, 1.5, 1.0, 0.6)
	block(Vector3(7, 0.5, 30), Vector3(0, -0.25, -49), carpet)
	var wall_m := surf("plaster", mauve.darkened(0.2), Color.BLACK, Color.BLACK, 1.0, 0.9)
	block(Vector3(0.5, 6.2, 30), Vector3(-3.25, 3.1, -49), wall_m)
	block(Vector3(0.5, 6.2, 30), Vector3(3.25, 3.1, -49), wall_m)
	block(Vector3(7, 0.4, 30), Vector3(0, 6.4, -49), mat(mauve.darkened(0.45), 0.9))
	# Twelve frames, each a little narrower, so the arches seem to nest inside each other.
	for i in 12:
		var f := i / 11.0
		var c := mauve.lerp(lilac, f * 0.6).lightened(0.08 * float(i % 2))
		var w := lerpf(4.4, 2.6, f)
		var h := lerpf(3.0, 2.2, f)
		arch_wall(6.0, 6.2, 0.4, Vector3(0, 0, -36.0 - i * 2.4), true, [[0.0, 0.0, w, h]], surf("plaster", c, Color.BLACK, Color.BLACK, 1.0, 0.8), true)
	# One unbroken glowing line down the middle of the floor.
	mesh(box_mesh(Vector3(0.07, 0.02, 29.0)), glow(Color(1.0, 0.82, 0.95), 2.6), Vector3(0, 0.012, -49.5), Vector3.ZERO, null, false)
	# The flower basins at the far end, either side of the way through.
	var basin_m := mat(Color(0.97, 0.96, 0.95), 0.2)
	var petal := [mat(Color(1.0, 0.7, 0.85), 0.6), mat(Color(1.0, 0.98, 0.98), 0.6), mat(Color(0.85, 0.7, 1.0), 0.6)]
	for side in [-1.0, 1.0]:
		var base := Vector3(2.25 * side, 0, -62.6)
		mesh(cyl(0.55, 0.35, 0.7, 32), basin_m, base + Vector3(0, 0.35, 0))
		solid(Vector3(1.1, 0.8, 1.1), base + Vector3(0, 0.4, 0))
		for k in 14:
			var a := k * 2.39
			var r := 0.12 + 0.03 * k
			mesh(sphere(0.09 + 0.02 * (k % 3)), petal[k % 3], base + Vector3(cos(a) * minf(r, 0.42), 0.75 + 0.05 * (k % 4), sin(a) * minf(r, 0.42)), Vector3.ZERO, null, false)
	omni(Vector3(0, 4.5, -42), Color(1.0, 0.72, 0.85), 0.9, 10.0)
	omni(Vector3(0, 4.5, -56), Color(0.82, 0.7, 1.0), 0.9, 10.0)
	omni(Vector3(0, 1.2, -62.5), Color(1.0, 0.85, 0.92), 0.6, 4.0)


# ------------------------------------------------------------------- hall

func _build_hall() -> void:
	var checker := surf("checker", Color(0.95, 0.92, 0.88), Color(0.1, 0.08, 0.2), Color(0.5, 0.48, 0.55), 1.0, 0.05, 0.6, {"grime": 0.1})
	var blue := mat(Color(0.36, 0.48, 0.88), 0.35)
	var white_gloss := mat(Color(0.96, 0.96, 1.0), 0.08)
	var mirror := mat(Color(0.85, 0.85, 0.95), 0.02, Color.BLACK, 0.0, 1.0)
	room(6.0, -64.0, -114.0, 8.0, checker, blue, mat(Color(0.2, 0.22, 0.45), 0.6), false)
	block(Vector3(0.5, 8.0, 50.0), Vector3(-6.25, 4.0, -89.0), blue)
	# The right wall has a side door, into Lost Property.
	arch_wall(50.0, 8.0, 0.5, Vector3(6.25, 0, -89.0), false, [[-1.0, 0.0, 2.4, 2.4]], blue)
	arch_wall(12.5, 8.0, 0.5, Vector3(0, 0, -64), true, [[0.0, 0.0, 3.0, 2.8]], blue)
	# Glossy arch frames across the hall.
	for i in 5:
		arch_wall(12.0, 8.0, 0.6, Vector3(0, 0, -72 - i * 9.0), true, [[0.0, 0.0, 8.4, 2.4]], white_gloss, true)
	# Mirror panels on the walls between the frames.
	for i in 4:
		var z := -76.5 - i * 9.0
		for side in [-1.0, 1.0]:
			mesh(box_mesh(Vector3(0.05, 4.2, 5.0)), mirror, Vector3(5.92 * side, 2.6, z), Vector3.ZERO, null, false)
	# Ceiling discs. They dim once you have walked past them.
	for i in 10:
		var m := mat(Color(0.85, 0.9, 1.0), 0.4, Color(0.85, 0.9, 1.0), 2.0)
		var d := mesh(cyl(0.9, 0.9, 0.06, 32), m, Vector3(0, 7.96, -68 - i * 5.0), Vector3.ZERO, null, false)
		hall_discs.append(d)
	omni(Vector3(0, 6, -78), Color(0.8, 0.85, 1.0), 1.2, 14.0)
	omni(Vector3(0, 6, -100), Color(0.8, 0.85, 1.0), 1.2, 14.0)
	# The orange arch at the far end.
	arch_wall(24.5, 8.0, 0.6, Vector3(0, 0, -114), true, [[0.0, 0.0, 4.0, 3.0]], blue)
	arch_wall(6.4, 6.0, 0.25, Vector3(0, 0, -113.55), true, [[0.0, 0.0, 4.0, 3.0]], mat(Color(1.0, 0.5, 0.2), 0.4, Color(1.0, 0.45, 0.15), 1.6), false)
	omni(Vector3(0, 3, -112), Color(1.0, 0.55, 0.25), 1.5, 8.0)
	# One mirror is not quite right.
	var odd := Node3D.new()
	odd.position = Vector3(-5.6, 1.6, -85.5)
	add_child(odd)
	interact_area(odd, Vector3.ZERO, Vector3(0.8, 2.0, 2.0), "Look in the mirror", func() -> void:
		note("Your reflection is half a second late. Then, just once, it waves first."))
	label("LOST PROPERTY", Vector3(5.98, 4.2, -90.0), Vector3(0, -PI / 2.0, 0), 40, Color(1.0, 0.75, 0.45))
	if not on_phone:
		var probe := ReflectionProbe.new()
		probe.position = Vector3(0, 4, -89)
		probe.size = Vector3(12, 8, 50)
		probe.box_projection = true
		add_child(probe)


# ---------------------------------------------------------- lost property

## A side room off the mirror hall, with a stair up to a mezzanine. Everything the
## Everhalls ever took from a traveler is kept here, labelled, and never claimed.
func _build_lost_property() -> void:
	var wood := surf("wood", Color(0.5, 0.3, 0.18), Color(0.35, 0.2, 0.12), Color.BLACK, 0.3, 0.55, 0.6)
	var wall_m := surf("plaster", Color(0.36, 0.46, 0.84), Color.BLACK, Color.BLACK, 1.0, 0.85)
	var cream := mat(Color(0.98, 0.9, 0.78), 0.6)
	var brass := mat(Color(0.95, 0.72, 0.4), 0.3, Color.BLACK, 0.0, 0.85)
	block(Vector3(12.5, 0.5, 16.5), Vector3(12.75, -0.25, -90.0), wood)
	block(Vector3(0.5, 7.0, 16.5), Vector3(19.25, 3.5, -90.0), wall_m)
	block(Vector3(12.5, 7.0, 0.5), Vector3(12.75, 3.5, -81.75), wall_m)
	block(Vector3(12.5, 7.0, 0.5), Vector3(12.75, 3.5, -98.25), wall_m)
	block(Vector3(12.5, 0.4, 16.5), Vector3(12.75, 7.2, -90.0), mat(Color(0.2, 0.22, 0.45), 0.6))
	floor_zone(Vector3(12.0, 1.0, -90.0), Vector3(11.0, 2.0, 15.0), "wood", 0.4, 0.06)

	# The counter, with a bell nobody answers.
	block(Vector3(0.8, 1.1, 5.0), Vector3(10.0, 0.55, -88.5), cream)
	mesh(box_mesh(Vector3(1.0, 0.06, 5.2)), brass, Vector3(10.0, 1.13, -88.5))
	var bell := mesh(sphere(0.09, 0.09), brass, Vector3(9.9, 1.2, -87.0))
	interact_area(bell, Vector3.ZERO, Vector3(0.5, 0.4, 0.5), "Ring the bell", func() -> void:
		sfx.call("chime")
		voice.call("say", "mm hm", bell, "clerk")
		note("Somewhere behind the shelves, someone says mm-hm, the way people do when they will be with you shortly. Nobody comes."))

	# Shelves along the back wall, full of what travelers left behind.
	var shelf_m := mat(Color(0.42, 0.24, 0.16), 0.7)
	var faces := [Color(0.93, 0.78, 0.7), Color(0.84, 0.88, 0.97), Color(1.0, 0.6, 0.75), Color(0.6, 0.85, 0.75)]
	for row in 3:
		var y := 0.5 + row * 0.75
		block(Vector3(1.0, 0.06, 13.0), Vector3(18.4, y, -90.5), shelf_m)
		for k in 9:
			var z := -96.0 + k * 1.4 + rng.randf_range(-0.2, 0.2)
			match (row + k) % 3:
				0:
					# A face, kept like a hat.
					var f := mesh(sphere(0.16), mat(faces[k % faces.size()], 0.35), Vector3(18.35, y + 0.2, z), Vector3(0, -PI / 2.0, 0), null, false)
					f.scale = Vector3(0.6, 1.15, 0.9)
					mesh(sphere(0.025), mat(Color(0.05, 0.03, 0.05), 0.2), Vector3(18.22, y + 0.24, z - 0.05), Vector3.ZERO, null, false)
					mesh(sphere(0.025), mat(Color(0.05, 0.03, 0.05), 0.2), Vector3(18.22, y + 0.24, z + 0.05), Vector3.ZERO, null, false)
				1:
					# A voice, in a stoppered bottle, still glowing faintly.
					var c := Color.from_hsv(rng.randf(), 0.45, 1.0)
					mesh(cyl(0.07, 0.09, 0.3, 16), mat(c, 0.1, c, 1.2), Vector3(18.35, y + 0.18, z), Vector3.ZERO, null, false)
					mesh(cyl(0.03, 0.03, 0.08, 8), shelf_m, Vector3(18.35, y + 0.37, z), Vector3.ZERO, null, false)
				2:
					# A weight, labelled with a little tag.
					mesh(cyl(0.12, 0.15, 0.2, 16), mat(Color(0.25, 0.25, 0.3), 0.4, Color.BLACK, 0.0, 0.7), Vector3(18.35, y + 0.13, z), Vector3.ZERO, null, false)
					mesh(box_mesh(Vector3(0.01, 0.07, 0.11)), cream, Vector3(18.2, y + 0.1, z + 0.12), Vector3.ZERO, null, false)
	solid(Vector3(1.0, 2.6, 13.0), Vector3(18.4, 1.3, -90.5))
	var shelf_spot := Node3D.new()
	shelf_spot.position = Vector3(17.6, 1.3, -90.5)
	add_child(shelf_spot)
	interact_area(shelf_spot, Vector3.ZERO, Vector3(0.8, 2.0, 12.0), "Look at the shelves", func() -> void:
		note("Faces, kept like hats. Voices in stoppered bottles, still faintly warm. Small weights with tags: “one traveler, 61 kg, light enough now.” None of it has ever been claimed."))

	# A stair along the far wall, up to a mezzanine over the shelves.
	var steps := 16
	var run := 6.4
	var rise := 3.2
	for i in steps:
		var top := (i + 1) * rise / steps
		var depth := run / steps
		var cx := 8.0 + (i + 0.5) * depth
		mesh(box_mesh(Vector3(depth, top, 1.6)), wood, Vector3(cx, top / 2.0, -97.0))
		var under := i * rise / steps - 0.1
		if under > 0.35:
			solid(Vector3(depth, under, 1.6), Vector3(cx, under / 2.0, -97.0))
	var slope := atan2(rise, run)
	solid(Vector3(sqrt(run * run + rise * rise), 0.2, 1.6), Vector3(8.0 + run / 2.0, rise / 2.0 - 0.1, -97.0), Vector3(0, 0, slope))
	# The mezzanine itself, with a rail on its open edge.
	block(Vector3(4.6, 0.3, 16.0), Vector3(16.7, 3.05, -90.0), wood)
	solid(Vector3(0.1, 1.1, 13.4), Vector3(14.45, 3.75, -88.7))
	mesh(box_mesh(Vector3(0.1, 0.06, 13.4)), brass, Vector3(14.45, 4.25, -88.7))
	for i in 17:
		mesh(cyl(0.018, 0.018, 1.05, 8), cream, Vector3(14.45, 3.72, -82.2 - i * 0.8))
	floor_zone(Vector3(16.7, 4.2, -90.0), Vector3(4.4, 2.0, 15.6), "wood", 0.4, 0.06)
	omni(Vector3(12.0, 5.8, -90.0), Color(1.0, 0.78, 0.55), 0.9, 11.0)
	omni(Vector3(16.7, 5.6, -86.0), Color(1.0, 0.7, 0.5), 0.6, 6.0)

	# Up here: the ledger, open, and one claim ticket with your name almost on it.
	block(Vector3(1.2, 0.8, 2.0), Vector3(17.6, 3.6, -86.0), shelf_m)
	var ledger := mesh(box_mesh(Vector3(0.5, 0.04, 0.7)), cream, Vector3(17.5, 4.03, -86.0), Vector3(0, 0.2, 0))
	interact_area(ledger, Vector3.ZERO, Vector3(1.0, 0.6, 1.2), "Read the ledger", func() -> void:
		note("The ledger, in the Hostess's round hand:\n“One face (lovely). One voice (kept for the choir). One weight (floating). One way home, folded small, filed under M.” The last line is your name, but the ink has run.", 10.0))
	var ticket := mesh(box_mesh(Vector3(0.18, 0.01, 0.1)), mat(Color(1.0, 0.55, 0.3), 0.6, Color(1.0, 0.5, 0.25), 0.4), Vector3(17.7, 4.03, -86.6), Vector3(0, -0.3, 0))
	interact_area(ticket, Vector3.ZERO, Vector3(0.5, 0.4, 0.5), "Take the claim ticket", func() -> void:
		ticket.queue_free()
		note("A claim ticket, orange, numbered 9. On the back: “Present at Meadow Run.” You keep it. It is warm, like something alive."))


# ---------------------------------------------------------------- gallery

func _build_gallery() -> void:
	var tile := surf("tile", Color(0.96, 0.95, 0.93), Color.BLACK, Color(0.72, 0.72, 0.74), 0.9, 0.25, 0.4)
	var wall_m := surf("plaster", Color(0.86, 0.85, 0.88), Color.BLACK, Color.BLACK, 1.0, 0.9)
	room(12.0, -114.0, -144.0, 6.0, tile, wall_m, tile)
	# The tube room, after the stills of Emmanuel's Fold clip (IMG_49119): glass tubes
	# with round tops on salmon drums, packed with glowing orange smoke, standing about
	# the room, not in rows; a black ceiling with pale blue ovals; a painted range of
	# blue mountains on the pale walls; and thick white fog rolling round the drums.
	var glass := mat(Color(0.9, 0.92, 1.0, 0.14), 0.03)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.35
	var drum := mat(Color(0.93, 0.6, 0.6), 0.85)
	var spots := [Vector3(-6.8, 0, -117.5), Vector3(5.6, 0, -118.8), Vector3(-3.6, 0, -122.6), Vector3(8.4, 0, -123.4),
		Vector3(-8.6, 0, -127.0), Vector3(4.2, 0, -125.8), Vector3(-5.2, 0, -132.4), Vector3(7.0, 0, -131.0),
		Vector3(-8.0, 0, -138.6), Vector3(3.8, 0, -136.0), Vector3(-3.4, 0, -140.2), Vector3(8.6, 0, -139.6)]
	var k := 0
	for p in spots:
		k += 1
		var tall := 1.0 + 0.12 * sin(k * 2.3)
		mesh(cyl(0.56, 0.56, 1.6, 32), drum, p + Vector3(0, 0.8, 0))
		var tube := CapsuleMesh.new()
		tube.radius = 0.55
		tube.height = 3.8 * tall
		tube.radial_segments = 32
		tube.rings = 8
		mesh(tube, glass, p + Vector3(0, 1.6 + 1.9 * tall, 0), Vector3.ZERO, null, false)
		var col_h := 3.0 * tall
		var column := CapsuleMesh.new()
		column.radius = 0.4
		column.height = col_h
		column.radial_segments = 20 if on_phone else 32
		column.rings = 16 if on_phone else 28
		var smoke := shader_mat("res://shaders/column.gdshader", {"seed": k * 1.37, "column_height": col_h, "churn": 0.09 + 0.03 * sin(k * 1.1)})
		mesh(column, smoke, p + Vector3(0, 1.62 + col_h * 0.5, 0), Vector3.ZERO, null, false)
		omni(p + Vector3(0, 1.9, 0), Color(1.0, 0.62, 0.25), 0.55, 3.5)
		round_solid(p, 0.58, 5.6)
	# Black ceiling with pale blue ovals of different sizes.
	block(Vector3(24.0, 0.05, 30.0), Vector3(0, 5.95, -129.0), mat(Color(0.02, 0.02, 0.03), 0.9))
	var oval_m := glow(Color(0.6, 0.7, 1.0), 2.2)
	for o in [[-5.5, -117.0, 2.4], [2.5, -116.5, 1.6], [7.0, -121.0, 2.0], [-1.0, -123.5, 2.8], [-7.5, -126.0, 1.5],
			[4.0, -128.5, 2.2], [-3.5, -131.5, 1.8], [8.0, -134.0, 1.6], [0.5, -136.0, 2.6], [-7.0, -139.0, 2.0], [5.0, -141.0, 1.4]]:
		var ov := mesh(cyl(1.0, 1.0, 0.04, 40), oval_m, Vector3(o[0], 5.9, o[1]), Vector3(0, 0.3 * o[0], 0), null, false)
		ov.scale = Vector3(o[2], 1.0, o[2] * 0.62)
	omni(Vector3(0, 5.0, -122), Color(0.6, 0.68, 1.0), 0.7, 12.0)
	omni(Vector3(0, 5.0, -136), Color(0.6, 0.68, 1.0), 0.7, 12.0)
	# The painted mountains along both long walls.
	for side in [-1.0, 1.0]:
		var wall_q := QuadMesh.new()
		wall_q.size = Vector2(30.0, 4.6)
		mesh(wall_q, shader_mat("res://shaders/mural.gdshader", {"seed": 2.0 if side > 0.0 else 0.0}), Vector3(11.97 * side, 2.6, -129.0), Vector3(0, -PI / 2.0 * side, 0), null, false)
	# The fog, rolling thick and white round the drums.
	var fog_plane := PlaneMesh.new()
	fog_plane.size = Vector2(24.0, 30.0)
	for i in 3:
		mesh(fog_plane, shader_mat("res://shaders/fogsea.gdshader", {"tint": Color(0.93, 0.9, 0.98), "opacity": 0.42 - i * 0.1, "drift": 0.02 + i * 0.012}), Vector3(0, 0.25 + i * 0.4, -129.0), Vector3(0, i * 0.7, 0), null, false)

	# A bench in the middle. You can sit down.
	var bench_m := mat(Color(0.82, 0.42, 0.34), 0.6)
	block(Vector3(3.2, 0.42, 0.8), Vector3(0, 0.21, -129), bench_m)
	var anchor := Node3D.new()
	anchor.position = Vector3(0, 0.0, -128.9)
	add_child(anchor)
	interact_area(self, Vector3(0, 0.6, -129), Vector3(3.4, 1.2, 1.2), "Sit down", _sit_on_bench.bind(anchor))
	# Gallery exit into the garden.
	arch_wall(40.5, 6.0, 0.5, Vector3(0, 0, -144), true, [[0.0, 0.0, 4.0, 2.6]], mat(Color(0.25, 0.2, 0.5), 0.9))


# ----------------------------------------------------------------- garden

func _sit_on_bench(anchor: Node3D) -> void:
	main.call("sit", anchor)
	if not has_meta("sat_once"):
		set_meta("sat_once", true)
		get_tree().create_timer(2.5).timeout.connect(_announce.bind("You may rest here. Resting is encouraged.", 6.0))


func _announce(text: String, hold := 6.0) -> void:
	main.call("announce", text, hold)


func _build_garden() -> void:
	var carpet := surf("carpet", Color(0.15, 0.12, 0.4), Color(0.45, 0.25, 0.55), Color.BLACK, 2.0, 1.0, 0.6)
	var wall_m := surf("plaster", Color(0.22, 0.17, 0.45), Color.BLACK, Color.BLACK, 1.0, 0.9)
	room(20.0, -144.0, -194.0, 6.0, carpet, wall_m, null)
	var pink := mat(Color(1.0, 0.62, 0.76), 0.6)
	var lilac := mat(Color(0.78, 0.66, 0.95), 0.6)
	# Freestanding arches you walk through, swaying gently left and right.
	for i in 6:
		var x := sin(i * 0.9) * 2.2
		arch_wall(6.4, 7.0, 0.6, Vector3(x, 0, -151.0 - i * 6.5), true, [[0.0, 0.0, 4.0, 3.0]], pink if i % 2 == 0 else lilac)
	# More arches standing off to the sides, facing the path.
	for i in 4:
		for side in [-1.0, 1.0]:
			arch_wall(5.0, 6.0, 0.5, Vector3(13.0 * side, 0, -152.0 - i * 11.0), false, [[0.0, 0.0, 3.0, 2.6]], lilac if i % 2 == 0 else pink)
	# Neon strips along the tops of the walls.
	for side in [-1.0, 1.0]:
		mesh(box_mesh(Vector3(0.08, 0.08, 50)), glow(Color(1.0, 0.45, 0.75), 3.0), Vector3(19.9 * side, 5.7, -169), Vector3.ZERO, null, false)
		mesh(box_mesh(Vector3(0.08, 0.08, 50)), glow(Color(0.45, 1.0, 0.85), 2.4), Vector3(19.9 * side, 5.3, -169), Vector3.ZERO, null, false)
	# A half-moon window at floor level, and a big sunset disc over the far wall.
	var disc := shader_mat("res://shaders/sundisc.gdshader")
	var half_moon := QuadMesh.new()
	half_moon.size = Vector2(7, 7)
	mesh(half_moon, disc, Vector3(-19.7, 0.0, -170), Vector3(0, PI / 2.0, 0), null, false)
	var big := QuadMesh.new()
	big.size = Vector2(10, 10)
	mesh(big, disc, Vector3(0, 12.0, -194.5), Vector3.ZERO, null, false)
	# A small orange pyramid, glowing a little.
	mesh(cyl(0.0, 1.3, 1.9, 4), mat(Color(1.0, 0.5, 0.2), 0.5, Color(1.0, 0.45, 0.15), 1.2), Vector3(-7.0, 0.95, -184), Vector3(0, PI / 4.0, 0))
	solid(Vector3(1.9, 2, 1.9), Vector3(-7.0, 1.0, -184))
	omni(Vector3(-7, 2.5, -184), Color(1.0, 0.5, 0.2), 1.0, 7.0)
	omni(Vector3(0, 4, -158), Color(1.0, 0.6, 0.8), 1.0, 16.0)
	omni(Vector3(0, 4, -180), Color(0.75, 0.6, 1.0), 1.0, 16.0)
	# Wall between the garden and the plaza.
	arch_wall(50.5, 6.0, 0.6, Vector3(0, 0, -194), true, [[0.0, 0.0, 5.0, 3.0]], wall_m)


# ------------------------------------------------------------------ plaza

func _pyramid_mesh(cz: float, b: float, hgt: float, door_w: float, door_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), true],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), true],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), false],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), false],
	]
	var c := Vector3(0, 0, cz)
	for f in faces:
		var d: Vector3 = f[0]
		var side_dir: Vector3 = f[1]
		var door: bool = f[2]
		var normal := (d * hgt + Vector3.UP * b).normalized()
		var pt := func(u: float, h: float) -> Vector3:
			return c + d * b * (1.0 - h / hgt) + side_dir * u + Vector3.UP * h
		var tris: Array = []
		var A := Vector2(-b, 0)
		var B := Vector2(b, 0)
		var P := Vector2(0, hgt)
		if door:
			var D1 := Vector2(-door_w, 0)
			var D2 := Vector2(door_w, 0)
			var D3 := Vector2(door_w, door_h)
			var D4 := Vector2(-door_w, door_h)
			tris = [[A, D1, D4], [A, D4, P], [D4, D3, P], [D3, D2, B], [D3, B, P]]
		else:
			tris = [[A, B, P]]
		for tri in tris:
			var p0: Vector3 = pt.call(tri[0].x, tri[0].y)
			var p1: Vector3 = pt.call(tri[1].x, tri[1].y)
			var p2: Vector3 = pt.call(tri[2].x, tri[2].y)
			# Godot treats clockwise as the front, so make the winding face outward.
			if (p1 - p0).cross(p2 - p0).dot(normal) > 0.0:
				var tmp := p1
				p1 = p2
				p2 = tmp
			for p in [p0, p1, p2]:
				st.set_normal(normal)
				st.set_uv(Vector2(p.x, p.y) * 0.1)
				st.add_vertex(p)
	return st.commit()


func _build_plaza() -> void:
	var stone := surf("stone", Color(0.78, 0.56, 0.46), Color(0.9, 0.7, 0.6), Color(0.45, 0.32, 0.3), 1.2, 0.55, 0.8)
	var wall_m := surf("plaster", Color(0.93, 0.6, 0.55), Color.BLACK, Color.BLACK, 1.0, 0.85)
	block(Vector3(51, 0.5, 42), Vector3(0, -0.25, -215), stone)
	block(Vector3(0.5, 6, 38), Vector3(-25.25, 3, -213), wall_m)
	block(Vector3(0.5, 6, 38), Vector3(25.25, 3, -213), wall_m)
	# After the pink arcade picture: rows of pink arches along both sides, a lit doorway
	# in each wall, and a deep violet sky full of stars overhead.
	var arcade := surf("plaster", Color(1.0, 0.62, 0.72), Color.BLACK, Color.BLACK, 1.0, 0.7)
	for i in 5:
		for side in [-1.0, 1.0]:
			arch_wall(6.4, 6.0, 0.5, Vector3(21.5 * side, 0, -199.0 - i * 6.5), false, [[0.0, 0.0, 3.6, 2.8]], arcade)
	for side in [-1.0, 1.0]:
		mesh(box_mesh(Vector3(0.05, 2.6, 1.4)), glow(Color(1.0, 0.85, 0.6), 2.2), Vector3(24.98 * side, 1.3, -212.0), Vector3.ZERO, null, false)
		omni(Vector3(23.6 * side, 1.6, -212.0), Color(1.0, 0.78, 0.5), 0.9, 7.0)
	var night := shader_mat("res://shaders/backdrop.gdshader", {
		"top_color": Color(0.16, 0.06, 0.32), "bottom_color": Color(0.42, 0.18, 0.5),
		"orb_radius": 0.0, "hill_height": 0.0, "hill_color": Color(0.42, 0.18, 0.5), "star_amount": 1.0, "energy": 1.0})
	var sky := QuadMesh.new()
	sky.size = Vector2(60, 60)
	var sky_mi := mesh(sky, night, Vector3(0, 18.0, -213.0), Vector3(PI / 2.0, 0, 0), null, false)
	sky_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Terrace walls either side of the pyramid, so the only way on is through it.
	block(Vector3(18, 6, 0.6), Vector3(-16, 3, -232), wall_m)
	block(Vector3(18, 6, 0.6), Vector3(16, 3, -232), wall_m)

	# The pyramid, glowing from within, with a doorway front and back.
	var cz := -232.0
	var gold := mat(Color(0.95, 0.55, 0.32), 0.5, Color(1.0, 0.5, 0.25), 0.55)
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(_pyramid_mesh(cz, 7.0, 13.0, 1.5, 3.3), gold, Vector3.ZERO)
	solid(Vector3(5.35, 13, 14), Vector3(-4.325, 6.5, cz))
	solid(Vector3(5.35, 13, 14), Vector3(4.325, 6.5, cz))
	solid(Vector3(3.3, 9.5, 14), Vector3(0, 8.2, cz))
	# The corridor through it.
	var inside := mat(Color(0.35, 0.14, 0.12), 0.8)
	block(Vector3(0.3, 3.5, 15.2), Vector3(-1.65, 1.75, cz), inside)
	block(Vector3(0.3, 3.5, 15.2), Vector3(1.65, 1.75, cz), inside)
	block(Vector3(3.6, 0.3, 15.2), Vector3(0, 3.6, cz), inside)
	for side in [-1.0, 1.0]:
		mesh(box_mesh(Vector3(0.06, 0.04, 15.0)), glow(Color(1.0, 0.5, 0.2), 3.0), Vector3(1.45 * side, 0.03, cz), Vector3.ZERO, null, false)
	omni(Vector3(0, 2.5, cz), Color(1.0, 0.5, 0.25), 0.8, 6.0)
	omni(Vector3(0, 2.0, -222), Color(1.0, 0.55, 0.3), 1.6, 12.0)
	# The door, which sinks into the floor when the circle is complete.
	door_slab = Node3D.new()
	door_slab.position = Vector3(0, 0, -224.35)
	add_child(door_slab)
	mesh(box_mesh(Vector3(3.3, 3.45, 0.25)), mat(Color(0.3, 0.12, 0.1), 0.5), Vector3(0, 1.72, 0), Vector3.ZERO, door_slab)
	var door_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.3, 3.45, 0.3)
	cs.shape = shape
	cs.position = Vector3(0, 1.72, 0)
	door_body.add_child(cs)
	door_slab.add_child(door_body)

	# Sigils: one on the pyramid's face, one on the floor in the circle.
	face_sigil_mat = shader_mat("res://shaders/sigil.gdshader", {"intensity": 1.2})
	var q := QuadMesh.new()
	q.size = Vector2(5, 5)
	var n := Vector3(0, 7, 13).normalized()
	var h := 7.4
	mesh(q, face_sigil_mat, Vector3(0, h, -225.0 - 7.0 * h / 13.0) + n * 0.06, Vector3(-atan2(7.0, 13.0), 0, 0), null, false)
	floor_sigil_mat = shader_mat("res://shaders/sigil.gdshader", {"intensity": 0.9})
	var fq := QuadMesh.new()
	fq.size = Vector2(6.5, 6.5)
	mesh(fq, floor_sigil_mat, Vector3(0, 0.03, -212), Vector3(-PI / 2.0, 0, 0), null, false)

	# The circle of the Veiled Choir. Step into the middle to join it.
	var robes := [Color(0.1, 0.09, 0.3), Color(0.8, 0.38, 0.12), Color(0.35, 0.18, 0.5), Color(0.85, 0.7, 0.2),
		Color(0.92, 0.42, 0.62), Color(0.18, 0.55, 0.58), Color(0.9, 0.88, 0.84)]
	for i in 7:
		var a := TAU * i / 7.0 + PI / 7.0
		var p := Vector3(sin(a) * 5.0, 0, -212 + cos(a) * 5.0)
		npc("choir", p, 0.0, {"rest_target": Vector3(0, 0, -212), "robe_color": robes[i % robes.size()]})
	var hum_player := AudioStreamPlayer3D.new()
	hum_player.position = Vector3(0, 1.6, -212)
	hum_player.unit_size = 6.0
	hum_player.max_distance = 60.0
	add_child(hum_player)
	choir_synth = Synth.new()
	add_child(choir_synth)
	choir_synth.call("setup", hum_player)
	choir_synth.call("set_chord", [130.81, 164.81, 196.0, 261.63])
	choir_synth.set("brightness", 0.2)
	choir_synth.set("target_gain", 0.3)
	trigger(Vector3(0, 1, -212), Vector3(3.4, 2, 3.4), _join_circle)
	omni(Vector3(0, 3, -212), Color(1.0, 0.55, 0.3), 1.2, 12.0)


func _join_circle() -> void:
	if circle_done:
		return
	circle_done = true
	choir_synth.set("target_gain", 1.0)
	choir_synth.set("brightness", 0.45)
	var tw := create_tween().set_parallel(true)
	tween_param(tw, floor_sigil_mat, "intensity", 3.2, 4.0)
	tween_param(tw, face_sigil_mat, "intensity", 3.6, 4.0)
	tween_param(tw, floor_sigil_mat, "pulse", 1.0, 4.0)
	get_tree().create_timer(4.2).timeout.connect(_open_pyramid)


func _open_pyramid() -> void:
	sfx.call("rumble")
	var dt := create_tween()
	dt.tween_property(door_slab, "position:y", -3.6, 4.0).set_trans(Tween.TRANS_SINE)
	_announce("Welcome back.", 4.0)
	get_tree().create_timer(9.0).timeout.connect(func() -> void: choir_synth.set("target_gain", 0.25))


# ------------------------------------------------------------------- lane

func _build_lane() -> void:
	var snow := surf("snow", Color(0.86, 0.9, 1.0), Color.BLACK, Color.BLACK, 1.0, 0.75, 1.0)
	block(Vector3(16, 0.5, 64), Vector3(0, -0.25, -268), snow)
	solid(Vector3(0.5, 6, 64), Vector3(-6.0, 3, -268))
	solid(Vector3(0.5, 6, 64), Vector3(6.0, 3, -268))
	# Snowbanks along the edges.
	var bank := mat(Color(0.88, 0.92, 1.0), 0.9)
	for i in 16:
		for side in [-1.0, 1.0]:
			var p := Vector3((4.6 + rng.randf() * 0.8) * side, 0.0, -241.0 - i * 3.8 - rng.randf() * 1.5)
			var s := mesh(sphere(1.0), bank, p)
			s.scale = Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.35, 0.6), rng.randf_range(1.4, 2.4))
	# Houses with gable roofs and warm windows behind the banks.
	var house_m := surf("wood", Color(0.13, 0.1, 0.18), Color(0.08, 0.06, 0.12), Color.BLACK, 0.4, 0.85, 0.6)
	var roof_m := mat(Color(0.7, 0.76, 0.95), 0.8)
	var window_cols := [Color(1.0, 0.55, 0.25), Color(0.5, 1.0, 0.7), Color(1.0, 0.8, 0.5)]
	for i in 7:
		for side in [-1.0, 1.0]:
			var z := -244.0 - i * 8.5
			var hh := rng.randf_range(4.0, 6.0)
			var base := Vector3(10.0 * side, 0, z)
			block(Vector3(5, hh, 6.5), base + Vector3(0, hh / 2.0, 0), house_m)
			var roof := PrismMesh.new()
			roof.size = Vector3(6.6, 3.0, 5.4)
			mesh(roof, roof_m, base + Vector3(0, hh + 1.5, 0), Vector3(0, PI / 2.0, 0))
			var wc: Color = window_cols[(i + int(side > 0.0)) % window_cols.size()]
			mesh(box_mesh(Vector3(0.05, 1.2, 1.0)), glow(wc, 1.8), base + Vector3(-2.52 * side, 1.6, rng.randf_range(-1.5, 1.5)), Vector3.ZERO, null, false)
	# Pines between the houses.
	for i in 12:
		for side in [-1.0, 1.0]:
			_pine(Vector3((6.8 + rng.randf() * 2.0) * side, 0, -240.0 - i * 5.2 - rng.randf() * 2.0), rng.randf_range(3.5, 6.0))

	# Hanging lamps: dark shades, orange bulbs, swaying very slightly.
	var shade_m := mat(Color(0.06, 0.05, 0.08), 0.5)
	shade_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wire_m := mat(Color(0.05, 0.05, 0.06), 0.8)
	var under := glow(Color(1.0, 0.42, 0.18), 2.2)
	var bulb := glow(Color(1.0, 0.62, 0.35), 4.0)
	# Two even rows, one down each side of the lane, every bulb at the same height.
	var lamp_rows := 17 if not on_phone else 12
	var lamp_gap := 54.0 / (lamp_rows - 1)
	for i in lamp_rows * 2:
		var row := int(i / 2.0)
		var z := -243.0 - row * lamp_gap
		var x := 3.2 * (-1.0 if i % 2 == 0 else 1.0)
		var y := 6.0
		var pivot := Node3D.new()
		pivot.position = Vector3(x, 16.0, z)
		pivot.set_meta("phase", row * 0.4)
		add_child(pivot)
		lamps.append(pivot)
		var drop := 16.0 - y
		mesh(cyl(0.008, 0.008, drop, 4), wire_m, Vector3(0, -drop / 2.0, 0), Vector3.ZERO, pivot, false)
		var shade := cyl(0.1, 0.55, 0.45, 20)
		shade.cap_bottom = false
		mesh(shade, shade_m, Vector3(0, -drop, 0), Vector3.ZERO, pivot)
		mesh(cyl(0.5, 0.5, 0.01, 20), under, Vector3(0, -drop - 0.2, 0), Vector3.ZERO, pivot, false)
		mesh(sphere(0.12), bulb, Vector3(0, -drop - 0.22, 0), Vector3.ZERO, pivot, false)
		if row % 2 == 0 and (i % 2 == 0) == (row % 4 == 0):
			var l := OmniLight3D.new()
			l.position = Vector3(0, -drop - 0.5, 0)
			l.light_color = Color(1.0, 0.5, 0.25)
			l.light_energy = 1.4
			l.omni_range = 7.0
			pivot.add_child(l)
	# Blue discs hanging high above the middle of the lane, like cold moons, in one
	# straight line at one height, all the same size, evenly spaced.
	var moon_m := glow(Color(0.35, 0.45, 1.0), 1.6)
	for i in 9:
		mesh(cyl(1.5, 1.5, 0.05, 40), moon_m, Vector3(0, 13.5, -246.0 - i * 6.5), Vector3(PI / 2.0, 0, 0), null, false)
	# Falling snow.
	if on_phone:
		_cpu_snow()
		return
	var snowfall := GPUParticles3D.new()
	snowfall.amount = 700
	snowfall.lifetime = 16.0
	snowfall.preprocess = 16.0
	snowfall.position = Vector3(0, 13, -270)
	snowfall.visibility_aabb = AABB(Vector3(-10, -16, -36), Vector3(20, 18, 72))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7, 0.5, 34)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.05, -0.25, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	snowfall.process_material = pm
	var flake := QuadMesh.new()
	flake.size = Vector2(0.05, 0.05)
	var flake_m := StandardMaterial3D.new()
	flake_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_m.albedo_color = Color(0.95, 0.96, 1.0)
	flake_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flake.material = flake_m
	snowfall.draw_pass_1 = flake
	add_child(snowfall)


## Phones: the same snow, worked out on the processor, with fewer flakes.
func _cpu_snow() -> void:
	var snow := CPUParticles3D.new()
	snow.amount = 260
	snow.lifetime = 16.0
	snow.preprocess = 16.0
	snow.position = Vector3(0, 13, -270)
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(7, 0.5, 34)
	snow.direction = Vector3(0, -1, 0)
	snow.spread = 12.0
	snow.initial_velocity_min = 0.4
	snow.initial_velocity_max = 0.9
	snow.gravity = Vector3(0.05, -0.25, 0)
	var flake := QuadMesh.new()
	flake.size = Vector2(0.06, 0.06)
	var flake_m := StandardMaterial3D.new()
	flake_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_m.albedo_color = Color(0.95, 0.96, 1.0)
	flake_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flake.material = flake_m
	snow.mesh = flake
	add_child(snow)


func _pine(base: Vector3, height: float) -> void:
	var needles := mat(Color(0.05, 0.12, 0.12), 0.95)
	var trunk := mat(Color(0.1, 0.07, 0.06), 0.95)
	var frost := mat(Color(0.75, 0.82, 0.95), 0.9)
	mesh(cyl(0.12, 0.16, height * 0.3, 8), trunk, base + Vector3(0, height * 0.15, 0))
	round_solid(base, 0.2, height * 0.6)
	for k in 3:
		var r := height * (0.32 - k * 0.08)
		var y := height * (0.3 + k * 0.22)
		mesh(cyl(0.0, r, height * 0.38, 10), needles, base + Vector3(0, y + height * 0.19, 0))
		mesh(cyl(0.0, r * 0.45, height * 0.12, 10), frost, base + Vector3(0, y + height * 0.33, 0))


# ----------------------------------------------------------------- forest

func _build_forest() -> void:
	var moss := surf("ground", Color(0.12, 0.2, 0.16), Color(0.1, 0.09, 0.12), Color.BLACK, 1.0, 1.0, 0.8)
	var path := surf("stone", Color(0.58, 0.52, 0.62), Color(0.5, 0.48, 0.58), Color(0.2, 0.18, 0.24), 0.8, 0.95, 0.8)
	block(Vector3(40, 0.5, 60), Vector3(0, -0.25, -330), moss)
	mesh(box_mesh(Vector3(4.2, 0.02, 60)), path, Vector3(0, 0.01, -330), Vector3.ZERO, null, false)
	solid(Vector3(0.5, 6, 60), Vector3(-7.0, 3, -330))
	solid(Vector3(0.5, 6, 60), Vector3(7.0, 3, -330))
	# Tall trunks with dark leafy crowns.
	var bark := mat(Color(0.09, 0.07, 0.1), 0.95)
	var leaves := mat(Color(0.1, 0.18, 0.16), 0.95)
	for i in 34:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := (rng.randf_range(4.0, 16.0)) * side
		var z := -301.0 - i * 1.75 - rng.randf() * 1.0
		var h := rng.randf_range(14.0, 22.0)
		var r := rng.randf_range(0.25, 0.55)
		mesh(cyl(r * 0.7, r, h, 10), bark, Vector3(x, h / 2.0, z))
		round_solid(Vector3(x, 0, z), r, h)
		for k in 3:
			var cr := rng.randf_range(1.8, 3.2)
			var c := mesh(sphere(cr), leaves, Vector3(x + rng.randf_range(-1.5, 1.5), h - k * 2.2, z + rng.randf_range(-1.5, 1.5)))
			c.scale = Vector3(1.0, 0.7, 1.0)
	# Bushes along the path.
	var bush := mat(Color(0.14, 0.26, 0.2), 0.95)
	for i in 30:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var br := rng.randf_range(0.6, 1.3)
		var b := mesh(sphere(br), bush, Vector3(rng.randf_range(2.8, 6.5) * side, 0.2, -302.0 - i * 1.9))
		b.scale.y = 0.7
		round_solid(b.position + Vector3(0, -0.2, 0), br * 0.75, 0.9)
	# Low mist lying on the ground.
	for i in 3:
		var plane := PlaneMesh.new()
		plane.size = Vector2(30, 60)
		mesh(plane, shader_mat("res://shaders/fogsea.gdshader", {"tint": Color(0.72, 0.68, 0.95), "opacity": 0.2, "drift": 0.015 + i * 0.01}), Vector3(0, 0.25 + i * 0.35, -330), Vector3.ZERO, null, false)
	# The big blue moon, painted on the night behind the trees.
	mesh(cyl(7.0, 7.0, 0.1, 64), glow(Color(0.38, 0.5, 1.0), 4.0), Vector3(12, 17, -398), Vector3(PI / 2.0, 0, 0), null, false)
	omni(Vector3(0, 6, -315), Color(0.55, 0.55, 1.0), 0.8, 18.0)
	omni(Vector3(0, 6, -345), Color(0.55, 0.55, 1.0), 0.8, 18.0)


# --------------------------------------------------------------- overlook

func _build_overlook() -> void:
	var deck := surf("wood", Color(0.92, 0.82, 0.78), Color(0.8, 0.66, 0.62), Color.BLACK, 0.5, 0.35, 0.6)
	var rail := mat(Color(1.0, 0.95, 0.9), 0.2)
	block(Vector3(17, 0.5, 18), Vector3(0, -0.25, -369), deck)
	solid(Vector3(0.5, 4, 18), Vector3(-8.25, 2, -369))
	solid(Vector3(0.5, 4, 18), Vector3(8.25, 2, -369))
	for side in [-1.0, 1.0]:
		mesh(box_mesh(Vector3(6.8, 0.08, 0.1)), rail, Vector3(4.6 * side, 1.0, -377.8))
		for k in 7:
			mesh(box_mesh(Vector3(0.05, 1.0, 0.05)), rail, Vector3((1.3 + k * 1.1) * side, 0.5, -377.8))
		solid(Vector3(6.8, 4, 0.3), Vector3(4.6 * side, 2, -378.0))

	# The fog sea, far below.
	for i in (1 if on_phone else 2):
		var plane := PlaneMesh.new()
		plane.size = Vector2(360, 360) if on_phone else Vector2(700, 700)
		mesh(plane, shader_mat("res://shaders/fogsea.gdshader", {"opacity": 0.55 - i * 0.15, "drift": 0.01 + i * 0.008}), Vector3(0, -22.0 - i * 4.0, -560), Vector3.ZERO, null, false)
	# Little towers, domes and castles rising out of it.
	var cols := [Color(1.0, 0.62, 0.76), Color(0.78, 0.66, 0.95), Color(1.0, 0.55, 0.28), Color(0.98, 0.86, 0.74)]
	for i in (12 if on_phone else 30):
		var p := Vector3(rng.randf_range(-160.0, 160.0), -40.0, rng.randf_range(-430.0, -700.0))
		var h := rng.randf_range(18.0, 48.0)
		var r := rng.randf_range(2.0, 6.0)
		var c: Color = cols[i % cols.size()]
		var m := mat(c, 0.6)
		mesh(cyl(r, r, h, 20), m, p + Vector3(0, h / 2.0, 0), Vector3.ZERO, null, false)
		mesh(cyl(r * 1.02, r * 1.02, 0.6, 20), glow(Color(1.0, 0.75, 0.45), 1.8), p + Vector3(0, h * 0.8, 0), Vector3.ZERO, null, false)
		if i % 3 == 0:
			# Mushroom-like dome on a stalk, with a ring of orange lights.
			var cap := mesh(sphere(r * 2.0), m, p + Vector3(0, h + r * 0.4, 0), Vector3.ZERO, null, false)
			cap.scale = Vector3(1.0, 0.4, 1.0)
			var ring := TorusMesh.new()
			ring.inner_radius = r * 1.9
			ring.outer_radius = r * 2.05
			ring.rings = 24 if on_phone else 64
			mesh(ring, glow(Color(1.0, 0.5, 0.2), 2.5), p + Vector3(0, h + r * 0.2, 0), Vector3.ZERO, null, false)
		else:
			mesh(sphere(r), mat(Color(1.0, 0.5, 0.22), 0.4), p + Vector3(0, h, 0), Vector3.ZERO, null, false)
	# A waterfall pouring off a pink cliff into the fog.
	block(Vector3(16, 40, 10), Vector3(-34, -12, -420), mat(Color(0.86, 0.55, 0.6), 0.9))
	var wq := QuadMesh.new()
	wq.size = Vector2(7, 34)
	mesh(wq, shader_mat("res://shaders/waterfall.gdshader"), Vector3(-30, -8, -414.9), Vector3.ZERO, null, false)

	# The moving walkway out over the fog.
	var belt := mat(Color(0.16, 0.13, 0.22), 0.25, Color.BLACK, 0.0, 0.4)
	mesh(box_mesh(Vector3(2.2, 0.2, 150)), belt, Vector3(0, -0.1, -453), Vector3.ZERO, null, false)
	solid(Vector3(2.2, 0.2, 150), Vector3(0, -0.1, -453))
	solid(Vector3(0.3, 4, 150), Vector3(-1.25, 2, -453))
	solid(Vector3(0.3, 4, 150), Vector3(1.25, 2, -453))
	for side in [-1.0, 1.0]:
		mesh(box_mesh(Vector3(0.08, 0.9, 150)), glow(Color(0.45, 1.0, 0.85), 1.6), Vector3(1.15 * side, 0.45, -453), Vector3.ZERO, null, false)
	for i in 40:
		var mk := mesh(box_mesh(Vector3(1.8, 0.02, 0.15)), glow(Color(0.55, 1.0, 0.88), 2.0), Vector3(0, 0.01, -378.0 - i * 3.6), Vector3.ZERO, null, false)
		walkway_marks.append(mk)
	exit_at(Vector3(0, 1, -379.5), Vector3(2.4, 2, 1.5), "Skye Mall is now boarding. Please stand on the right, and rise above the clouds.")


# ------------------------------------------------------------------ zones

## What each area's floor is made of, and how much its room echoes: [surface, room size, echo].

const ZONE_FLOORS := {
	"court": ["tile", 0.7, 0.14], "booth": ["carpet", 0.2, 0.03], "balcony": ["wood", 0.7, 0.12],
	"tunnel": ["carpet", 0.35, 0.05], "hall": ["tile", 0.8, 0.16],
	"gallery": ["tile", 0.5, 0.1], "garden": ["carpet", 0.6, 0.06], "plaza": ["stone", 0.6, 0.08],
	"lane": ["snow", 0.2, 0.03], "forest": ["grass", 0.1, 0.02], "overlook": ["wood", 0.15, 0.02],
}


func _build_zones() -> void:
	var warm_fog := Color(0.86, 0.62, 0.72)
	var warm_amb := Color(0.62, 0.48, 0.56)
	_zone("court", 6.0, -34.0, 30.0, warm_fog, 0.0035, warm_amb, 0.01)
	_zone("tunnel", -34.0, -64.0, 6.0, Color(0.8, 0.62, 0.85), 0.004, Color(0.56, 0.46, 0.6), 0.012, "Please keep to the lit path. The path is for you.")
	_zone("hall", -64.0, -114.0, 6.2, Color(0.6, 0.66, 0.92), 0.004, Color(0.5, 0.5, 0.66), 0.01)
	trigger(Vector3(0, 2, -90), Vector3(12, 4, 2), func() -> void:
		main.call("announce", "Thank you for your patience. Your patience has been noted."))
	_zone("gallery", -114.0, -144.0, 24.0, Color(0.82, 0.8, 0.94), 0.004, Color(0.56, 0.56, 0.7), 0.015)
	_zone("garden", -144.0, -194.0, 40.0, Color(0.45, 0.38, 0.75), 0.006, Color(0.36, 0.32, 0.56), 0.012, "The garden is open late tonight. It is always late tonight.")
	_zone("plaza", -194.0, -226.0, 50.0, Color(0.55, 0.36, 0.55), 0.006, Color(0.42, 0.3, 0.45), 0.012, "Please join the circle.", 3.0)
	_zone("lane", -238.0, -300.0, 12.0, Color(0.2, 0.24, 0.48), 0.012, Color(0.26, 0.28, 0.46), 0.02, "Please mind the lamps. The lamps are minding you.", 4.0)
	_zone("forest", -300.0, -360.0, 14.0, Color(0.45, 0.42, 0.78), 0.016, Color(0.3, 0.3, 0.52), 0.035, "The shuttle will lead you. Please do not wave.", 3.0)
	_zone("overlook", -360.0, -378.0, 16.0, Color(0.75, 0.6, 0.86), 0.006, Color(0.45, 0.4, 0.56), 0.01)


# ------------------------------------------------------------------- npcs

func _build_npcs() -> void:
	# The Hostess: always a little further ahead, never seen moving.
	var hostess := npc("hostess", Vector3(3.2, 0, -5), 0.0, {"waypoints": wps([
		Vector3(3.2, 0, -5), Vector3(4.4, 0, -88), Vector3(9.5, 0, -133), Vector3(-9.0, 0, -176),
		Vector3(-3.6, 0, -268), Vector3(5.5, 0, -366)])})
	talker(hostess, "The Hostess", [
		"Emerge. You are expected.",
		"You still carry your own light. How unusual. How lovely.",
		"Do sit, whenever you like. Everyone does, in the end.",
		"This face? A traveler gave it to me. Travelers are so generous.",
		"The Grand Votive asked me to tell you he is proud of you. He says it to everyone. He means it every time.",
	], "hostess", "Greet")
	# The Usher: lowers his lamp and walks ahead whenever you come close.
	npc("usher", Vector3(-4.4, 0, -104), PI, {"waypoints": wps([
		Vector3(-4.4, 0, -104), Vector3(9.5, 0, -141), Vector3(-14.0, 0, -190), Vector3(-2.8, 0, -350)])})
	# The Visitor, napping in the garden in tiny dark glasses.
	var cat := npc("visitor", Vector3(6.0, 0, -168), 0.6)
	interact_area(cat, Vector3(0, 0.3, 0), Vector3(0.8, 0.7, 0.9), "Pet the cat", func() -> void:
		voice.call("say", "mrrp", cat, "cat")
		note("The Visitor allows this. Under your hand it is warm, and very slightly humming."))
	_visitor_card(Vector3(7.4, 0.02, -166.5), 0.8, "A visitor card, pencil, in a child's careful letters:\n“The cat was here before Commonplace was. Don't ask it the way to Meadow Run. It will answer.”")
	# The Lamplighter, at the far end of the lane, with two robed companions.
	var tall := npc("tall", Vector3(2.4, 0, -293), 0.0, {"waypoints": wps([Vector3(2.4, 0, -293), Vector3(-4.8, 0, -338), Vector3(6.6, 0, -362)])})
	interact_area(tall, Vector3(0, 1.6, 0), Vector3(1.0, 3.2, 1.0), "Ask the Lamplighter", func() -> void:
		say(tall, "The Lamplighter", "The lamps are for the Ghoulith. It sleeps until a star seed looks at it. Not yet.", "tall", 5.5))
	for x in [0.6, 4.2]:
		var robe := Color(0.8, 0.38, 0.12) if x < 1.0 else Color(0.85, 0.7, 0.2)
		var singer := npc("choir", Vector3(x, 0, -294.5), 0.0, {"rest_target": Vector3(0, 0, -280), "robe_color": robe})
		interact_area(singer, Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 1.0), "Listen", func() -> void:
			voice.call("say", "la lu la lo la lu la", singer, "choir")
			note("They hum the old Meadow Run song, one note lower than it was written. Under it, very quietly, one voice calls Emerge, and the others answer Unfold."))
	# The shuttle: a small orange saucer that leads you through the forest.
	npc("saucer", Vector3(0, 0, -306), PI, {"hover_base": 1.3, "waypoints": wps([
		Vector3(0, 0, -306), Vector3(-1.2, 0, -318), Vector3(1.0, 0, -331), Vector3(-0.6, 0, -344), Vector3(0.4, 0, -356)])})
	# The Diver: a pink figure in a glass dome, sitting beside the projector in the booth.
	var diver := npc("diver", Vector3(2.9, 4.2, 11.3), PI + 0.4)
	solid(Vector3(0.7, 1.9, 0.7), Vector3(2.9, 5.15, 11.3))
	interact_area(diver, Vector3(0, 1.4, 0), Vector3(0.9, 1.0, 0.9), "Look at the Diver", func() -> void:
		note("Glossy pink, very still behind its glass. Each time the projector clicks, a violet tear runs down the inside of the dome. It does not seem sad. It seems to be keeping time."))
	# The Gardener's Face: a head taller than you, at the far corner of the garden.
	var face := npc("face", Vector3(15.5, 0, -189.5), -PI / 2.0 - 0.5)
	solid(Vector3(2.0, 4.0, 2.0), Vector3(15.5, 2.0, -189.5))
	interact_area(face, Vector3(0, 2.5, 0), Vector3(2.4, 2.0, 2.4), "Look up at the face", func() -> void:
		note("It has watched this garden grow for a very long time. Its eyes follow you, politely. Up close it smells of rain on warm stone, and it hums along with the neon."))
	# The Listener: listening to four small speakers at the side of the snowy lane.
	var operator := npc("operator", Vector3(-3.7, 0, -257), PI / 2.0)
	solid(Vector3(0.9, 2.0, 0.9), Vector3(-3.7, 1.0, -257))
	interact_area(operator, Vector3(0, 1.5, 0), Vector3(1.0, 1.4, 1.0), "Lean close to the Listener", func() -> void:
		voice.call("say", "kss tk tk kss", operator, "clerk")
		note("Four little speakers, all playing the same broadcast a few seconds apart: “...the Everhalls are still on the air. Keep walking toward the light. Keep walking.”"))

	# Other travellers, going about their own business.
	var trav := figure("traveller", Vector3(-7.0, 0, -22.0), 0.5, "wander", {"roam": 4.5, "citizen": 8})
	talker(trav, "A traveller", [
		"Oh. Hello. I came in for a moment out of the cloudspill. That was some cycles ago.",
		"The pool pushes back, softly, if you touch it. I think it's shy.",
		"I keep meaning to find the way out. I keep finding nicer rooms instead.",
	], "clerk")
	var attendant := figure("bronze_attendant", Vector3(-3.6, 0, -97.0), PI / 2.0, "pace", {"roam": 3.0, "walk_speed": 0.7})
	talker(attendant, "A Bronze Attendant", [
		"Lost property is through the arch. Everything in it was somebody's, once.",
		"Please keep hold of your belongings. Please keep hold of yourself.",
	], "tall")
	var gardener := figure("gardener", Vector3(-9.0, 0, -160.0), 0.0, "wander", {"roam": 6.0, "walk_speed": 0.6})
	talker(gardener, "The Gardener", [
		"The face at the corner? It was here first. I just water around it.",
		"Things grow better at night. It is always night here, so everything grows, slowly, without a sound.",
	], "hostess")
	var kid := figure("lamplighter_kid", Vector3(-1.6, 0, -250.0), PI, "route", {"walk_speed": 0.8, "waypoints": wps([
		Vector3(-1.6, 0, -250.0), Vector3(1.8, 0, -266.0), Vector3(-1.4, 0, -282.0), Vector3(1.6, 0, -266.0)])})
	talker(kid, "A child with a lamp", [
		"I'm helping. The tall one lets me carry the little lamp.",
		"If you're going up to Skye Mall, stand on the right. That's the rule.",
	], "child")


# ---------------------------------------------------------------- per frame

func _tick(delta: float) -> void:
	var pz := player.global_position.z
	# Hall discs dim once you have walked past them.
	for d in hall_discs:
		var m := d.material_override as StandardMaterial3D
		var want := 0.15 if d.global_position.z > pz + 4.0 else 2.0
		m.emission_energy_multiplier = lerpf(m.emission_energy_multiplier, want, clampf(delta * 0.8, 0.0, 1.0))
	# Lamps sway as if there were a breeze nobody can feel.
	for l in lamps:
		var ph: float = l.get_meta("phase")
		l.rotation = Vector3(sin(t * 0.5 + ph) * 0.012, 0, cos(t * 0.43 + ph) * 0.012)
	# The walkway markers glide away from you.
	for mk in walkway_marks:
		mk.position.z -= 1.2 * delta
		if mk.position.z < -522.0:
			mk.position.z += 144.0

