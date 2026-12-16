extends "res://scripts/level_base.gd"
## Level 7, Suburbia (the old Evening Streets). A suburb held between dusk and night: a town that looks like
## Meadow Run and isn't. You walk toward -z.
##
##   Quiet street  z    6 ..  -62   pastel houses, lawns with open storm drains, the horn speaker,
##                                  the pink-door shed in purple fog, orange silos, a rooftop route
##   Storm drain   under the east lawn, x 7.5..10.5, from z -23 to the canal (y -3)
##   Canal street  z  -62 .. -134   houses standing in still floodwater, a plank path, one open house
##   Terraces      z -134 .. -192   white stepped apartments with palms; the orange stair between
##                                  grey blocks, toward a red sun
##   Fountain      z -192 .. -240   giant faces hang over the fountain; four houses, four windows
##   Last lane     z -240 .. -306   orange half-globe lamps, the Lamplighter, the cave mouth
##
## Puzzle: the horn speakers play a four-note song. Each window in the fountain square sings one
## of the notes when it is lit. Light them in the order of the song.

const Sfx := preload("res://scripts/sfx.gd")
const RATE := 22050
const COLORS := {"ROSE": Color(0.98, 0.55, 0.65), "TEAL": Color(0.35, 0.8, 0.8), "GOLD": Color(1.0, 0.8, 0.35), "LILAC": Color(0.75, 0.6, 1.0)}
const PITCH := {"ROSE": 523.25, "TEAL": 587.33, "GOLD": 659.25, "LILAC": 783.99}
const SONG := ["GOLD", "ROSE", "LILAC", "TEAL"]
const BED := -2.4            # the canal floor
const WATER := -1.95         # the floodwater's surface
const PLANK := -1.65         # the top of the plank path

# Where the Caretaker waves from. Once you have passed and looked away, they are at the next corner.
const CORNERS := [
	Vector3(-5.2, 0, -21.0),
	Vector3(5.4, 0, -44.0),
	Vector3(-5.5, 0, -60.0),
	Vector3(5.0, 0, -140.0),
	Vector3(-6.0, 0, -196.0),
	Vector3(5.5, 0, -246.0),
	Vector3(-4.5, 0, -280.0),
]

var tones := {}
var horns: Array[AudioStreamPlayer3D] = []
var horn_bells: Array[StandardMaterial3D] = []
var song_timer := 6.0
var song_step := -1
var song_wait := 0.0
var lit: Array = []
var windows := {}            # colour -> material of that house's big window
var window_players := {}     # colour -> player
var solved := false
var faces: Array[Node3D] = []
var porches: Array = []      # [z, bulb material, light or null, window materials]
var caretaker: Node3D = null
var corner := 0
var screen_glow: StandardMaterial3D = null
var lane_lights: Array = []


func _ready() -> void:
	rng.seed = 1983
	level_index = 7
	level_title = "Suburbia"
	start_pos = Vector3(0, 0.5, 4.2)
	start_yaw = 0.0
	start_zone = "street"
	kill_y = -12.0
	intro_line = "Good evening, and welcome to Suburbia. You are home. Please keep to the pavement, and wave if you are waved at."
	_make_tones()
	_build_sky()
	_build_quiet_street()
	_build_drain()
	_build_canal()
	_build_living_room()
	_build_terraces()
	_build_fountain()
	_build_last_lane()
	_build_figures()
	_fold_dress()
	_build_areas()


# ---------------------------------------------------------------- sound

func _bell(freq: float) -> AudioStreamWAV:
	var n := int(RATE * 1.8)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var tt := float(i) / RATE
		var env := minf(1.0, tt * 200.0) * exp(-tt * 2.2)
		var s := sin(TAU * freq * tt) * 0.6 + sin(TAU * freq * 2.0 * tt) * 0.18 * exp(-tt * 3.0) + sin(TAU * freq * 3.01 * tt) * 0.08 * exp(-tt * 5.0)
		# A slow wobble, like a tape that has been played too often.
		s *= 1.0 + sin(TAU * 5.5 * tt) * 0.06
		out[i] = s * env * 0.55
	return Sfx.to_wav(out, RATE)


func _make_tones() -> void:
	for c in PITCH:
		tones[c] = _bell(float(PITCH[c]))


func _speaker(pos: Vector3, range_m := 45.0) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.position = pos
	a.unit_size = 8.0
	a.max_distance = range_m
	a.volume_db = -4.0
	add_child(a)
	return a


## A horn speaker on a pole, like the ones on old school playgrounds.
func _horn(pos: Vector3, yaw: float) -> void:
	var pole_m := glazed_mat(Color(0.6, 0.62, 0.66))
	pillar(pos, 0.09, 5.2, pole_m, 10)
	var bell := mat(Color(0.85, 0.86, 0.88), 0.4, Color.WHITE, 0.01)
	bell.emission_energy_multiplier = 0.0
	var horn := mesh(cyl(0.38, 0.08, 0.7, 18), bell, pos + Vector3(0, 5.0, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.35), Vector3(PI / 2.0, yaw, 0), null, false)
	horn.name = "Horn"
	horn_bells.append(bell)
	horns.append(_speaker(pos + Vector3(0, 5.0, 0), 55.0))


# ---------------------------------------------------------------- the sky

func _build_sky() -> void:
	sky_dome(Vector3(0, -20, -150), 400.0, Color(0.16, 0.14, 0.36), Color(0.98, 0.58, 0.62), 0.5)
	# Painted clouds: flat, pink underneath, standing still.
	for i in 14:
		var c := Vector3(rng.randf_range(-120, 120), rng.randf_range(38, 60), rng.randf_range(-320, 40))
		for j in 4:
			var puff := mesh(sphere(rng.randf_range(5.0, 9.0)), mat(Color(0.98, 0.72, 0.78), 1.0, Color(0.9, 0.55, 0.65), 0.5), c + Vector3(j * 7.0 - 10.0, rng.randf_range(-1.5, 1.5), rng.randf_range(-3, 3)), Vector3.ZERO, null, false)
			puff.scale = Vector3(1.4, 0.45, 1.0)
	# The red sun, low over the rocks at the far end.
	mesh(sphere(28.0), mat(Color(0.95, 0.25, 0.2), 1.0, Color(1.0, 0.25, 0.18), 2.4), Vector3(0, 38, -430), Vector3.ZERO, null, false)


# ---------------------------------------------------------------- materials and houses

func _lawn() -> ShaderMaterial:
	return surf("ground", Color(0.42, 0.62, 0.42), Color(0.35, 0.55, 0.35), Color(0.4, 0.6, 0.4), 1.2, 0.95, 0.3)


func _road() -> ShaderMaterial:
	return surf("stone", Color(0.32, 0.3, 0.36), Color(0.26, 0.24, 0.3), Color(0.36, 0.34, 0.4), 3.0, 0.8, 0.2)


func _pave() -> ShaderMaterial:
	return surf("tile", Color(0.78, 0.76, 0.74), Color(0.6, 0.58, 0.58), Color(0.7, 0.68, 0.66), 1.2, 0.8, 0.2)


const HOUSE_COLORS := [Color(0.98, 0.78, 0.8), Color(0.75, 0.88, 0.95), Color(0.98, 0.9, 0.65), Color(0.8, 0.95, 0.82), Color(0.88, 0.8, 0.98), Color(0.98, 0.82, 0.65)]


## A 1970s street lamp: a thin grey pole, an arm reaching over the road, and a warm
## lens under its head. Only some of them cast real light, and none on phones.
func _street_lamp(base: Vector3, side: float, h: float, lit: bool) -> void:
	var pole_m := glazed_mat(Color(0.32, 0.32, 0.36))
	pillar(base, 0.07, h, pole_m, 8)
	var top := base + Vector3(0, h, 0)
	# The arm reaches toward the middle of the road (side is -1 on the left, 1 on the right).
	mesh(box_mesh(Vector3(1.4, 0.08, 0.1)), pole_m, top + Vector3(-side * 0.7, 0, 0), Vector3.ZERO, null, false)
	mesh(box_mesh(Vector3(0.7, 0.16, 0.34)), pole_m, top + Vector3(-side * 1.3, -0.02, 0), Vector3.ZERO, null, false)
	var lens := mat(Color(1.0, 0.85, 0.6), 0.3, Color(1.0, 0.8, 0.55), 2.6)
	mesh(box_mesh(Vector3(0.56, 0.04, 0.26)), lens, top + Vector3(-side * 1.3, -0.11, 0), Vector3.ZERO, null, false)
	if lit and not on_phone:
		omni(top + Vector3(-side * 1.3, -0.5, 0), Color(1.0, 0.8, 0.55), 0.7, 10.0)


## A house you can't go into: a solid body, a pitched roof, lit windows, a porch light.
## face is the side that looks at the street: +1 faces +x, -1 faces -x.
func _house(c: Vector3, face: float, w := 8.0, d := 9.0, h := 4.2, color := Color(-1, 0, 0), flat := false, dark_later := true, small_windows := true) -> Array:
	var col: Color = color if color.r >= 0.0 else HOUSE_COLORS[rng.randi() % HOUSE_COLORS.size()]
	block(Vector3(w, h, d), c + Vector3(0, h / 2.0, 0), _plaster_c(col))
	if flat:
		block(Vector3(w + 0.4, 0.3, d + 0.4), c + Vector3(0, h + 0.15, 0), glazed_mat(Color(0.92, 0.92, 0.9)))
	else:
		var roof := PrismMesh.new()
		roof.size = Vector3(w + 0.8, 2.2, d + 0.6)
		mesh(roof, glazed_mat(col.darkened(0.35)), c + Vector3(0, h + 1.1, 0), Vector3(0, PI / 2.0, 0))
	var wins: Array = []
	var front := c + Vector3(face * (w / 2.0 + 0.02), 0, 0)
	for z in ([-d / 4.0, d / 4.0] if small_windows else []):
		var wm := mat(Color(1.0, 0.85, 0.55), 0.4, Color(1.0, 0.78, 0.45), 1.3)
		mesh(box_mesh(Vector3(0.04, 1.1, 1.4)), wm, front + Vector3(0, 2.1, z), Vector3.ZERO, null, false)
		wins.append(wm)
	# The door and the porch light beside it.
	mesh(box_mesh(Vector3(0.05, 2.2, 1.1)), glazed_mat(col.darkened(0.5)), front + Vector3(0, 1.1, 0), Vector3.ZERO, null, false)
	var bulb := mat(Color(1.0, 0.9, 0.7), 0.3, Color(1.0, 0.85, 0.6), 3.0)
	mesh(sphere(0.12), bulb, front + Vector3(face * 0.15, 2.5, 0.85), Vector3.ZERO, null, false)
	var light: OmniLight3D = null
	if not on_phone:
		light = omni(front + Vector3(face * 0.8, 2.4, 0.85), Color(1.0, 0.82, 0.6), 0.7, 6.0)
	if dark_later:
		porches.append([c.z, bulb, light, wins])
	return wins


func _plaster_c(c: Color) -> ShaderMaterial:
	return surf("plaster", c, c.darkened(0.08), c, 1.0, 0.85, 0.15)


func _hedge(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length_m := d.length()
	block(Vector3(1.0, 1.6, length_m), (a + b) / 2.0 + Vector3(0, 0.8, 0), mat(Color(0.25, 0.45, 0.3), 0.95), Vector3(0, atan2(d.x, d.z), 0))


func _palm(p: Vector3, h := 6.0) -> void:
	var trunk_m := mat(Color(0.6, 0.48, 0.38), 0.9)
	for i in 6:
		mesh(cyl(0.16, 0.2, h / 6.0 + 0.02, 8), trunk_m, p + Vector3(sin(i * 0.4) * 0.1, h / 12.0 + i * h / 6.0, 0), Vector3(0, 0, sin(i * 0.4) * 0.05), null, false)
	round_solid(p, 0.25, h)
	var leaf_m := mat(Color(0.3, 0.55, 0.38), 0.8)
	for j in 7:
		var a := TAU * j / 7.0
		var leaf := mesh(box_mesh(Vector3(0.5, 0.05, 2.4)), leaf_m, p + Vector3(cos(a) * 1.0, h - 0.2, sin(a) * 1.0), Vector3(0.45, -a + PI / 2.0, 0), null, false)
		leaf.rotation_order = EULER_ORDER_YXZ


# ---------------------------------------------------------------- the quiet street

func _build_quiet_street() -> void:
	var lawn := _lawn()
	var road := _road()
	var pave := _pave()
	# The porch you arrive on, and the house behind it.
	block(Vector3(5.0, 0.45, 4.0), Vector3(0, 0.225, 4.0), surf("wood", Color(0.85, 0.75, 0.62), Color(0.55, 0.42, 0.3), Color(0.4, 0.3, 0.2), 0.5))
	stairs(Vector3(0, 0, 1.2), Vector3(0, 0.45, 2.05), 3.0, pave)
	block(Vector3(12.0, 5.0, 6.0), Vector3(0, 2.5, 9.0), _plaster_c(Color(0.88, 0.8, 0.98)))
	mesh(box_mesh(Vector3(1.8, 2.6, 0.05)), mat(Color(0.25, 0.45, 0.95), 0.3, Color(0.25, 0.4, 0.95), 1.2), Vector3(0, 1.75, 5.98), Vector3.ZERO, null, false)
	for x in [-2.2, 2.2]:
		mesh(cyl(0.08, 0.08, 2.6, 10), glazed_mat(Color(0.96, 0.96, 0.96)), Vector3(x, 1.75, 2.2), Vector3.ZERO)
		round_solid(Vector3(x, 0.45, 2.2), 0.1, 2.6)
	block(Vector3(5.2, 0.15, 4.2), Vector3(0, 3.1, 4.0), glazed_mat(Color(0.96, 0.96, 0.96)))
	var bulb := mat(Color(1.0, 0.9, 0.7), 0.3, Color(1.0, 0.85, 0.6), 3.0)
	mesh(sphere(0.14), bulb, Vector3(0, 2.9, 4.0), Vector3.ZERO, null, false)
	omni(Vector3(0, 2.6, 3.5), Color(1.0, 0.82, 0.6), 0.9, 7.0)
	porches.append([2.0, bulb, null, []])
	# The road, the pavements, and the lawns either side.
	slab(-4, 4, 6, -62, 0, road)
	slab(-6, -4, 6, -62, 0.0, pave)
	slab(4, 6, 6, -62, 0.0, pave)
	slab(-24, -6, 6, -72, 0, lawn)
	# The east lawn leaves room for the open drain (x 8.3..9.7, z -23..-24.4).
	slab(6, 24, 6, -23, 0, lawn)
	slab(6, 8.3, -23, -24.4, 0, lawn)
	slab(9.7, 24, -23, -24.4, 0, lawn)
	slab(6, 24, -24.4, -72, 0, lawn)
	_hedge(Vector3(-24, 0, 6), Vector3(-24, 0, -72))
	_hedge(Vector3(24, 0, 6), Vector3(24, 0, -72))
	_hedge(Vector3(-24, 0, 6.5), Vector3(-6, 0, 6.5))
	_hedge(Vector3(6, 0, 6.5), Vector3(24, 0, 6.5))
	# Kerb drains, every few metres, all dark.
	for z in range(-6, -62, -9):
		for side in [-1.0, 1.0]:
			mesh(box_mesh(Vector3(0.08, 0.14, 0.9)), mat(Color(0.05, 0.05, 0.06), 0.9), Vector3(side * 4.02, 0.07, z), Vector3.ZERO, null, false)
	# Houses down both sides.
	for z in [-12.0, -32.0, -52.0]:
		_house(Vector3(-15, 0, z), 1.0)
		if z != -32.0:
			_house(Vector3(15, 0, z), -1.0)
	_rooftops()
	# Street lamps in two even rows, one each side of the road, between the wire poles.
	var lamp_i := 0
	for z in [2.0, -18.0, -38.0, -58.0]:
		for side in [-1.0, 1.0]:
			_street_lamp(Vector3(side * 5.4, 0, z), side, 4.8, lamp_i % 2 == 0)
		lamp_i += 1
	# Pink cloud puffs strung on wires between poles.
	var wire_m := mat(Color(0.15, 0.15, 0.18), 0.8)
	for z in [-8.0, -28.0, -48.0]:
		for side in [-1.0, 1.0]:
			pillar(Vector3(side * 5.4, 0, z), 0.1, 6.5, glazed_mat(Color(0.55, 0.45, 0.4)), 8)
		mesh(box_mesh(Vector3(10.8, 0.02, 0.02)), wire_m, Vector3(0, 6.2, z), Vector3.ZERO, null, false)
		for i in 4:
			var puff := mesh(sphere(0.45), mat(Color(0.98, 0.7, 0.8), 0.9, Color(0.95, 0.6, 0.72), 0.6), Vector3(-3.6 + i * 2.4, 5.5 + sin(i * 1.3) * 0.2, z), Vector3.ZERO, null, false)
			puff.scale = Vector3(1.3, 0.85, 1.0)
	# The shed with the pink door, standing in its own purple fog.
	block(Vector3(3.2, 2.6, 2.6), Vector3(-19.5, 1.3, -25.5), _plaster_c(Color(0.82, 0.8, 0.86)))
	block(Vector3(3.6, 0.2, 3.0), Vector3(-19.5, 2.7, -25.5), glazed_mat(Color(0.55, 0.5, 0.6)))
	mesh(box_mesh(Vector3(0.05, 2.0, 1.0)), mat(Color(0.98, 0.45, 0.7), 0.4, Color(0.95, 0.35, 0.65), 0.6), Vector3(-17.88, 1.0, -25.5), Vector3.ZERO, null, false)
	omni(Vector3(-17.0, 1.2, -25.5), Color(0.75, 0.45, 1.0), 1.0, 6.0)
	inspect(Vector3(-17.6, 1.1, -25.5), Vector3(0.6, 2.0, 1.2), "Try the pink door", "Locked. Through the keyhole you can see the same street, from a little higher up, and somebody standing on the porch you arrived on.")
	# Orange silos on the west lawn, for no reason anyone remembers.
	for i in 3:
		var p := Vector3(-19.0 + i * 2.6, 0, -43.0 - (i % 2) * 1.5)
		pillar(p, 1.0, 6.0 + i, glazed_mat(Color(0.98, 0.5, 0.18)), 18)
		mesh(sphere(1.0), glazed_mat(Color(0.98, 0.58, 0.25)), p + Vector3(0, 6.0 + i, 0), Vector3.ZERO, null, false)
	_horn(Vector3(5.0, 0, -30.0), PI / 2.0 + PI)
	speaking_bust(Vector3(-5.5, 0, -36.0), PI / 2.0, [
		"It's me. I'm on the next street. I'm always on the next street.",
		"Listen to the speakers on the poles. They sing the same four notes, over and over.",
		"There are four houses round the fountain. Light their windows in the order of the song.",
		"If you can't hear it, look in the storm drain. Somebody painted it on the wall down there.",
	])
	visitor_card(Vector3(-5.0, 0.02, -14.0), 0.3, "On the pavement: \"Every house on this street has my front door. Not one has my key.\"")
	# The horn speaker reads out street names, which are the names of rooms.
	trigger(Vector3(0, 1, -26), Vector3(12, 3, 2), func() -> void:
		main.call("announce", "You are on Commonplace Lane. Next on the left, Conclave Close. Then Seafold Road.", 7.0))
	trigger(Vector3(0, 1, -50), Vector3(12, 3, 2), func() -> void:
		main.call("announce", "Please drive slowly. Children are sleeping on Drapevine Crescent.", 6.0))
	# The road runs down to the floodwater.
	ramp(Vector3(0, 0, -62), Vector3(0, PLANK, -72), 12.0, road, 0.3)
	_hedge(Vector3(-6.2, 0, -62), Vector3(-6.2, 0, -72))
	block(Vector3(1.0, 1.6, 10.0), Vector3(6.2, 0.8, -67.0), mat(Color(0.25, 0.45, 0.3), 0.95))


## A way up onto the roofs of the east side: a crate, a shed, a garage, then a flat roof.
func _rooftops() -> void:
	var wood := surf("wood", Color(0.7, 0.55, 0.4), Color(0.45, 0.35, 0.25), Color(0.4, 0.3, 0.2), 0.4)
	var white := glazed_mat(Color(0.94, 0.93, 0.9))
	block(Vector3(1.2, 0.85, 1.2), Vector3(10.5, 0.425, -29.0), wood)
	block(Vector3(2.4, 1.7, 2.4), Vector3(12.0, 0.85, -30.6), _plaster_c(Color(0.8, 0.9, 0.85)))
	block(Vector3(4.0, 2.55, 4.0), Vector3(13.2, 1.275, -34.2), _plaster_c(Color(0.95, 0.85, 0.75)))
	# The flat-roofed house at z -32 on the east side, reached from the garage.
	block(Vector3(7.0, 3.0, 9.0), Vector3(18.7, 1.5, -36.0), _plaster_c(Color(0.75, 0.88, 0.95)))
	block(Vector3(7.4, 0.3, 9.4), Vector3(18.7, 3.15, -36.0), white)
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	railing(Vector3(15.0, 3.3, -40.7), Vector3(22.4, 3.3, -40.7), rail_m)
	railing(Vector3(22.4, 3.3, -31.3), Vector3(22.4, 3.3, -40.7), rail_m)
	railing(Vector3(15.0, 3.3, -31.3), Vector3(22.4, 3.3, -31.3), rail_m)
	for z in [-34.0, -38.0]:
		mesh(box_mesh(Vector3(0.04, 1.1, 1.4)), mat(Color(1.0, 0.85, 0.55), 0.4, Color(1.0, 0.78, 0.45), 1.3), Vector3(15.18, 1.8, z), Vector3.ZERO, null, false)
	seat(Vector3(21.0, 3.75, -36.0), -PI / 2.0, "From up here every street curves back toward this one.")
	block(Vector3(0.6, 0.45, 2.0), Vector3(21.3, 3.525, -36.0), glazed_mat(Color(0.98, 0.6, 0.3)))
	visitor_card(Vector3(19.0, 3.32, -39.5), 1.0, "On the roof: \"I can see the whole town from here. It is shaped like my hand.\"")
	inspect(Vector3(16.0, 4.2, -36.0), Vector3(1.4, 1.4, 6.0), "Look out over the town", "The streets curve away under the painted clouds. Far off, past the water, there is a fountain with faces floating over it, and beyond that a rock wall with one dark door in it.", 7.0)


# ---------------------------------------------------------------- the storm drain

func _build_drain() -> void:
	var concrete := surf("stone", Color(0.5, 0.52, 0.55), Color(0.4, 0.42, 0.45), Color(0.45, 0.47, 0.5), 1.5, 0.9, 0.3)
	var dark := mat(Color(0.05, 0.05, 0.07), 0.9)
	# The rim of the open drain.
	for p in [[Vector3(9.0, 0.05, -22.95), Vector3(1.6, 0.1, 0.1)], [Vector3(9.0, 0.05, -24.45), Vector3(1.6, 0.1, 0.1)], [Vector3(8.25, 0.05, -23.7), Vector3(0.1, 0.1, 1.6)], [Vector3(9.75, 0.05, -23.7), Vector3(0.1, 0.1, 1.6)]]:
		mesh(box_mesh(p[1]), glazed_mat(Color(0.7, 0.7, 0.72)), p[0], Vector3.ZERO, null, false)
	inspect(Vector3(9.0, 0.3, -23.7), Vector3(1.6, 0.6, 1.6), "Look into the drain", "An open storm drain in a perfect lawn. It is dry, and there is a light on down there.")
	# The tunnel: floor y -3, under the lawn's own slab.
	slab(7.5, 10.5, -22.6, -66, -3.0, concrete)
	wall_line(Vector3(7.5, -3, -22.6), Vector3(7.5, -3, -72), 2.6, concrete)
	wall_line(Vector3(10.5, -3, -22.6), Vector3(10.5, -3, -72), 2.6, concrete)
	wall_line(Vector3(7.5, -3, -22.6), Vector3(10.5, -3, -22.6), 2.6, concrete)
	ramp(Vector3(9.0, -3.0, -66.0), Vector3(9.0, BED, -72.4), 3.0, concrete, 0.4)
	for z in [-25.0, -38.0, -52.0, -64.0]:
		omni(Vector3(9.0, -0.9, z), Color(0.7, 0.85, 1.0), 0.6, 8.0)
		mesh(box_mesh(Vector3(0.6, 0.05, 0.2)), glow(Color(0.8, 0.9, 1.0), 1.5), Vector3(9.0, -0.43, z), Vector3.ZERO, null, false)
	mesh(box_mesh(Vector3(3.0, 0.05, 50.0)), mat(Color(0.3, 0.45, 0.5, 0.6), 0.05), Vector3(9.0, -2.97, -45.0), Vector3.ZERO, null, false)
	# The song, painted on the wall for anyone who can't hear it: four bars of colour, in order.
	label("♪", Vector3(7.67, -1.3, -38.6), Vector3(0, PI / 2.0, 0), 90, Color(0.95, 0.95, 0.95))
	for i in SONG.size():
		var c: Color = COLORS[SONG[i]]
		mesh(box_mesh(Vector3(0.03, 0.5, 1.4)), mat(c, 0.6, c, 0.6), Vector3(7.67, -1.3, -40.0 - i * 1.8), Vector3.ZERO, null, false)
		label(str(i + 1), Vector3(7.68, -0.85, -40.0 - i * 1.8), Vector3(0, PI / 2.0, 0), 40, Color(0.95, 0.95, 0.95))
	inspect(Vector3(8.2, -1.3, -42.7), Vector3(0.8, 1.2, 7.4), "Look at the painted bars", "Four bars of colour, numbered one to four: gold, rose, lilac, teal. Underneath, small: \"the song the poles sing\".")
	visitor_card(Vector3(9.0, -2.98, -57.0), 0.6, "On the drain floor: \"I came down here to be somewhere the street couldn't see me. The street knew anyway.\"")
	block(Vector3(3.0, 2.0, 0.3), Vector3(9.0, -1.4, -22.45), dark)


# ---------------------------------------------------------------- the canal street

func _path_board(a: Vector3, b: Vector3, m: Material, w := 1.8) -> void:
	ramp(Vector3(a.x, PLANK, a.z), Vector3(b.x, PLANK, b.z), w, m, 0.2)
	var d := b - a
	var n := maxi(1, int(d.length() / 2.5))
	var post_m := mat(Color(0.35, 0.28, 0.22), 0.9)
	for i in n + 1:
		var p := a + d * (float(i) / n)
		for side in [-1.0, 1.0]:
			var off: Vector3 = Vector3(d.z, 0, -d.x).normalized() * (w / 2.0 - 0.1) * side
			mesh(cyl(0.07, 0.07, PLANK - BED, 6), post_m, Vector3(p.x, (PLANK + BED) / 2.0, p.z) + off, Vector3.ZERO, null, false)


func _build_canal() -> void:
	var bed_m := surf("stone", Color(0.25, 0.28, 0.32), Color(0.2, 0.22, 0.26), Color(0.25, 0.27, 0.3), 2.0, 0.9, 0.3)
	var wall_m := surf("stone", Color(0.55, 0.55, 0.58), Color(0.45, 0.45, 0.5), Color(0.5, 0.5, 0.54), 1.5, 0.9, 0.3)
	var plank := surf("wood", Color(0.72, 0.58, 0.44), Color(0.45, 0.35, 0.25), Color(0.35, 0.27, 0.2), 0.3)
	slab(-24, 24, -72, -134, BED, bed_m)
	# Retaining walls round the basin, with the drain's mouth on the east.
	wall_line(Vector3(-24, BED, -72), Vector3(-6, BED, -72), -BED, wall_m)
	wall_line(Vector3(6, BED, -72), Vector3(24, BED, -72), -BED, wall_m, [[3.0, 3.0, -0.4 - BED]])
	block(Vector3(12.0, PLANK - BED - 0.3, 0.3), Vector3(0, (BED + PLANK - 0.3) / 2.0, -72.0), wall_m)
	wall_line(Vector3(-24, BED, -72), Vector3(-24, BED, -134), 4.0 - BED, wall_m)
	wall_line(Vector3(24, BED, -72), Vector3(24, BED, -134), 4.0 - BED, wall_m)
	wall_line(Vector3(-24, BED, -134), Vector3(24, BED, -134), -BED, wall_m, [[24.0, 4.0, -BED + 0.1]])
	var water := water_plane(Vector3(0, WATER, -103), Vector2(48, 62), Color(0.2, 0.3, 0.55))
	water.name = "Floodwater"
	# The plank path, with a side board from the drain's mouth.
	var pts := [Vector2(0, -72), Vector2(0, -82), Vector2(-5, -90), Vector2(-5, -98), Vector2(3, -104), Vector2(3, -116), Vector2(-2, -124), Vector2(0, -130.5)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		_path_board(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), plank)
	stairs(Vector3(9.0, BED, -74.2), Vector3(9.0, PLANK, -76.0), 1.6, plank)
	_path_board(Vector3(9.0, 0, -76.6), Vector3(0.6, 0, -78.0), plank, 1.6)
	_path_board(Vector3(3.0, 0, -104), Vector3(10.2, 0, -104), plank, 1.6)
	# Up out of the water at the far end.
	stairs(Vector3(0, PLANK, -130.6), Vector3(0, 0, -134.2), 4.0, plank)
	# Stepping crates, so anyone who falls in can climb back out.
	for p in [Vector3(-0.6, 0, -86.5), Vector3(-3.6, 0, -101.0), Vector3(4.9, 0, -110.0), Vector3(-2.0, 0, -120.5), Vector3(1.6, 0, -76.0)]:
		block(Vector3(0.9, 0.45, 0.9), Vector3(p.x, BED + 0.225, p.z), surf("wood", Color(0.6, 0.48, 0.36), Color(0.4, 0.3, 0.22), Color(0.3, 0.24, 0.18), 0.3))
	# A farewell to the submerged: paper lanterns on the floodwater, and someone seeing them off.
	var lantern_m := glow(Color(1.0, 0.78, 0.5), 2.2)
	for j in (14 if not on_phone else 8):
		var lp := Vector3(rng.randf_range(-20.0, 20.0), WATER + 0.06, rng.randf_range(-80.0, -128.0))
		var lan := mesh(box_mesh(Vector3(0.22, 0.18, 0.22)), lantern_m, lp, Vector3(0, rng.randf() * TAU, 0), null, false)
		var ltw := lan.create_tween().set_loops()
		ltw.tween_property(lan, "position:y", WATER + 0.12, 2.0 + rng.randf()).set_trans(Tween.TRANS_SINE)
		ltw.tween_property(lan, "position:y", WATER + 0.04, 2.0 + rng.randf()).set_trans(Tween.TRANS_SINE)
	var mourner := figure("pilgrim", Vector3(3.6, PLANK, -112.0), -PI / 2.0, "kneel")
	talker(mourner, "Someone seeing the lanterns off", [
		"Kind halflings, all of them. They stayed when the cloudspill came.",
		"May our winds restore the fallen forms.",
		"We were promised permanence. So we light a lantern for each of them, and let it go.",
		"Descend, little ones. We will float to Meadow Run for you.",
	], "usher")
	inspect(Vector3(5.5, WATER + 0.3, -112.0), Vector3(3.0, 0.8, 3.0), "Look at the lanterns", "Paper lanterns drift over the roofs under the water. Each has a name on it, written too small to read, and each one is still lit.", 7.0)
	# Houses standing in the water, their windows doubled in it.
	for z in [-82.0, -122.0]:
		_house(Vector3(-15, BED, z), 1.0)
		_house(Vector3(15, BED, z), -1.0)
	_house(Vector3(-15, BED, -102), 1.0)
	# Street lamps in two even rows down the flooded street, standing in the water
	# where the pavements used to be. They miss the plank path and the crates.
	var row_i := 0
	for z in [-70.0, -82.0, -94.0, -106.0, -118.0, -130.0]:
		for side in [-1.0, 1.0]:
			_street_lamp(Vector3(side * 6.5, BED, z), side, 4.8 - BED, row_i % 2 == 0)
		row_i += 1
	visitor_card(Vector3(-5.0, PLANK + 0.02, -94.0), 0.4, "On the planks: \"The water is warm. It came up quietly while everyone was asleep, and nobody minds.\"")


## The one open house: the living room where the Screen Host smiles from the television.
func _build_living_room() -> void:
	var c := Vector3(14.0, PLANK, -104.0)
	var col := Color(0.98, 0.82, 0.65)
	var carpet := surf("carpet", Color(0.72, 0.5, 0.42), Color(0.55, 0.35, 0.3), Color(0.75, 0.55, 0.45), 0.4, 0.95, 0.3)
	box_room(c, Vector3(8.0, 3.0, 10.0), carpet, _plaster_c(Color(0.95, 0.9, 0.8)), mat(Color(0.95, 0.93, 0.88), 0.9), {"w": [[5.0, 1.4, 2.3]]})
	# The outside of the house, below the room and above it.
	block(Vector3(8.4, PLANK - BED - 0.4, 10.4), Vector3(14.0, (BED + PLANK - 0.4) / 2.0, -104.0), _plaster_c(col))
	var roof := PrismMesh.new()
	roof.size = Vector3(9.2, 2.2, 11.0)
	mesh(roof, glazed_mat(col.darkened(0.35)), c + Vector3(0, 4.4, 0), Vector3(0, PI / 2.0, 0))
	omni(c + Vector3(0, 2.5, 0), Color(1.0, 0.82, 0.62), 0.6, 8.0)
	# Sofa facing the television.
	var sofa_m := glazed_mat(Color(0.55, 0.72, 0.62))
	if prop("couch", c + Vector3(-2.0, 0, 0), PI / 2.0, 0.8) == null:
		block(Vector3(0.9, 0.45, 2.6), c + Vector3(-1.8, 0.225, 0), sofa_m)
		block(Vector3(0.25, 0.8, 2.6), c + Vector3(-2.35, 0.6, 0), sofa_m)
	prop("floor_lamp", c + Vector3(-2.9, 0, 1.9), 0.0)
	prop("side_table", c + Vector3(-2.7, 0, -1.9), 0.0)
	seat(c + Vector3(-1.8, 0.45, 0), -PI / 2.0, "Please stay for the programme. It is about you, mostly.")
	block(Vector3(2.4, 0.02, 3.0), c + Vector3(0.2, 0.01, 0), surf("carpet", Color(0.85, 0.45, 0.35), Color(0.6, 0.3, 0.25), Color(0.9, 0.6, 0.4), 0.3, 0.95, 0.3))
	block(Vector3(0.6, 0.4, 1.0), c + Vector3(0.3, 0.2, 0), glazed_mat(Color(0.7, 0.5, 0.35)))
	# The television: a big wooden cabinet, its screen a window into a small lit room.
	var wood := glazed_mat(Color(0.6, 0.42, 0.28))
	block(Vector3(1.0, 0.6, 2.8), c + Vector3(3.4, 0.3, 0), wood)
	block(Vector3(0.2, 1.6, 2.8), c + Vector3(3.8, 1.4, 0), wood)
	block(Vector3(0.5, 0.25, 2.8), c + Vector3(3.55, 2.05, 0), wood)
	for zs in [-1.25, 1.25]:
		block(Vector3(0.9, 1.4, 0.3), c + Vector3(3.35, 1.3, zs), wood)
	screen_glow = mat(Color(0.7, 0.8, 0.95), 0.2, Color(0.55, 0.75, 1.0), 0.9)
	mesh(box_mesh(Vector3(0.02, 1.2, 2.0)), screen_glow, c + Vector3(3.68, 1.35, 0), Vector3.ZERO, null, false)
	var host := figure("screen_host", c + Vector3(3.3, 0.05, 0), -PI / 2.0, "stand")
	host.scale = Vector3(0.62, 0.62, 0.62)
	host.position.y = c.y + 0.62
	var glass := mat(Color(0.75, 0.85, 1.0, 0.18), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh(box_mesh(Vector3(0.02, 1.25, 2.1)), glass, c + Vector3(2.92, 1.35, 0), Vector3.ZERO, null, false)
	solid(Vector3(0.1, 1.25, 2.1), c + Vector3(2.92, 1.35, 0))
	talker(host, "The Screen Host", [
		"Emerge. Good evening, and welcome home. Tonight's programme is the street outside.",
		"Every window round the fountain knows one note of the song. Light them in order and the faces will sing along.",
		"Thank you for watching. Please don't get up. Nobody ever gets up.",
	], "hostess")
	inspect(c + Vector3(0, 1.4, -4.85), Vector3(2.0, 1.2, 0.3), "Look at the photographs", "Framed photographs of this room, from this sofa, with the television on. In every one the Screen Host is looking straight out of the picture.")
	visitor_card(c + Vector3(0.3, 0.42, 0.2), 0.5, "On the coffee table: \"I sat here for one programme and it was dark when I stood up. It is always dark when you stand up.\"")


# ---------------------------------------------------------------- the terraces

func _build_terraces() -> void:
	var pave := _pave()
	var white := _plaster_c(Color(0.95, 0.94, 0.92))
	var grey := surf("plaster", Color(0.55, 0.56, 0.6), Color(0.5, 0.5, 0.55), Color(0.55, 0.56, 0.6), 2.0, 0.85, 0.2)
	var orange := surf("tile", Color(0.98, 0.52, 0.2), Color(0.85, 0.4, 0.15), Color(0.9, 0.5, 0.25), 0.6, 0.6, 0.2)
	slab(-24, 24, -134, -192, 0, pave)
	# White stepped apartments both sides, three tiers each, palms on every tier.
	for side in [-1.0, 1.0]:
		for tier in 3:
			var inner: float = 9.0 + tier * 4.5
			var h: float = 3.0 * (tier + 1)
			var x0: float = inner * side
			var x1: float = 24.0 * side
			block(Vector3(absf(x1 - x0), 3.0, 56.0), Vector3((x0 + x1) / 2.0, h - 1.5, -164.0), white)
			for z in [-146.0, -158.0, -172.0, -186.0]:
				_palm(Vector3((inner + 1.6) * side, h, z + tier * 2.0), 4.5)
				# Lit windows in the face of each tier.
				mesh(box_mesh(Vector3(0.04, 1.2, 2.2)), mat(Color(1.0, 0.85, 0.6), 0.4, Color(1.0, 0.8, 0.5), 1.1), Vector3((inner - 0.02) * side, h - 1.5, z + 3.0), Vector3.ZERO, null, false)
	# A stair up onto the west terraces, for the view.
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	for s in [[Vector3(-3.8, 0, -139.0), Vector3(-9.2, 3.0, -139.0)], [Vector3(-9.6, 3.0, -143.0), Vector3(-13.8, 6.0, -143.0)], [Vector3(-14.1, 6.0, -147.0), Vector3(-18.3, 9.0, -147.0)]]:
		stairs(s[0], s[1], 1.6, pave)
		stair_fill(s[0], s[1], 1.6)
	railing(Vector3(-24.0, 9.0, -136.4), Vector3(-18.0, 9.0, -136.4), rail_m)
	railing(Vector3(-23.6, 9.0, -136.4), Vector3(-23.6, 9.0, -191.6), rail_m)
	railing(Vector3(-23.6, 6.0, -136.4), Vector3(-23.6, 6.0, -191.6), rail_m)
	seat(Vector3(-21.0, 9.45, -150.0), PI / 2.0, "The red sun has been about to set for as long as anyone here can remember.")
	block(Vector3(0.6, 0.45, 2.0), Vector3(-21.2, 9.22, -150.0), glazed_mat(Color(0.98, 0.6, 0.3)))
	visitor_card(Vector3(-20.0, 9.02, -146.0), 0.8, "Up on the terrace: \"Palms, pink clouds, a red sun. A postcard of somewhere. You can't send it from here.\"")
	# The orange stair between tall grey blocks, toward the red sun.
	for side in [-1.0, 1.0]:
		block(Vector3(5.5, 16.0, 27.0), Vector3(side * 6.25, 8.0, -163.5), grey)
		for f in 4:
			for z in [-154.0, -162.0, -170.0]:
				mesh(box_mesh(Vector3(0.04, 0.9, 1.4)), mat(Color(0.8, 0.85, 0.9), 0.4, Color(0.6, 0.7, 0.85), 0.5), Vector3(side * 3.48, 8.0 + f * 2.2, z), Vector3.ZERO, null, false)
	stairs(Vector3(0, 0, -150.0), Vector3(0, 6.0, -170.0), 7.0, orange)
	slab(-3.5, 3.5, -170.0, -177.0, 6.0, orange, 0.4)
	stairs(Vector3(0, 6.0, -177.0), Vector3(0, 0, -192.0), 7.0, orange)
	# Fill under the stairs and the landing so nobody walks inside them.
	block(Vector3(7.0, 5.6, 7.0), Vector3(0, 2.8, -173.5), grey)
	block(Vector3(7.0, 3.7, 5.0), Vector3(0, 1.85, -179.5), grey)
	block(Vector3(7.0, 1.7, 5.0), Vector3(0, 0.85, -184.5), grey)
	stair_fill(Vector3(0, 0, -150.0), Vector3(0, 6.0, -170.0), 7.0)
	railing(Vector3(-3.5, 6.0, -177.0), Vector3(-3.5, 6.0, -170.0), rail_m)
	railing(Vector3(3.5, 6.0, -177.0), Vector3(3.5, 6.0, -170.0), rail_m)
	# The ground beside the down stair is closed off by planters, so the stair is the way.
	for side in [-1.0, 1.0]:
		block(Vector3(5.5, 1.0, 15.0), Vector3(side * 6.25, 0.5, -184.5), glazed_mat(Color(0.95, 0.94, 0.92)))
		for z in [-180.0, -186.0, -191.0]:
			mesh(sphere(0.6), mat(Color(0.35, 0.6, 0.4), 0.9), Vector3(side * 6.25, 1.4, z), Vector3.ZERO, null, false)
	inspect(Vector3(0, 6.9, -175.0), Vector3(5.0, 1.6, 2.0), "Look at the sun", "A red sun, low over a wall of rock. It hasn't moved since you got here. It is very slightly too big.")


# ---------------------------------------------------------------- the fountain square

const WINDOW_HOUSES := {"ROSE": Vector3(-16, 0, -201), "TEAL": Vector3(16, 0, -201), "GOLD": Vector3(16, 0, -231), "LILAC": Vector3(-16, 0, -231)}


func _build_fountain() -> void:
	var pave := surf("stone", Color(0.88, 0.82, 0.8), Color(0.65, 0.55, 0.6), Color(0.85, 0.8, 0.78), 1.2, 0.5, 0.2)
	slab(-24, 24, -192, -240, 0, pave)
	wall_line(Vector3(-24, 0, -134), Vector3(-24, 0, -240), 4.0, _plaster_c(Color(0.9, 0.85, 0.88)))
	wall_line(Vector3(24, 0, -134), Vector3(24, 0, -240), 4.0, _plaster_c(Color(0.9, 0.85, 0.88)))
	# The fountain.
	var stone := glazed_mat(Color(0.92, 0.88, 0.85))
	var rim := TorusMesh.new()
	rim.inner_radius = 3.7
	rim.outer_radius = 4.3
	rim.rings = 48
	var rim_node := mesh(rim, stone, Vector3(0, 0.3, -216), Vector3.ZERO)
	rim_node.scale = Vector3(1, 1.6, 1)
	mesh(cyl(4.0, 4.0, 0.3, 48), mat(Color(0.3, 0.4, 0.6), 0.6), Vector3(0, 0.15, -216), Vector3.ZERO)
	round_solid(Vector3(0, 0, -216), 4.3, 0.75)
	trigger(Vector3(0, 1.4, -216), Vector3(6.0, 1.0, 6.0), func() -> void:
		note("The water holds you up. It feels like a floor that is only pretending to be water.", 5.0))
	water_plane(Vector3(0, 0.42, -216), Vector2(7.6, 7.6), Color(0.35, 0.55, 0.85))
	omni(Vector3(0, 2.5, -216), Color(0.7, 0.8, 1.0), 0.8, 12.0)
	seat(Vector3(0, 0.75, -211.9), 0.0, "The water in the fountain runs the right way round. You notice because nothing else here does.")
	seed_stand(Vector3(0, 0.75, -216.0), 0.0, true)
	# The giant faces, hanging over the fountain like balloons, mouths open as if singing.
	var face_cols := [Color(0.98, 0.78, 0.8), Color(0.8, 0.9, 0.98), Color(0.98, 0.92, 0.7), Color(0.85, 0.8, 0.98)]
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var f := Node3D.new()
		f.position = Vector3(cos(a) * 5.5, 10.0 + i * 0.8, -216 + sin(a) * 5.5)
		add_child(f)
		mesh(sphere(2.4), mat(face_cols[i], 0.6, face_cols[i], 0.25), Vector3.ZERO, Vector3.ZERO, f, false).scale = Vector3(1, 1.2, 0.9)
		for ex in [-0.8, 0.8]:
			mesh(sphere(0.32), mat(Color(0.1, 0.08, 0.12), 0.3), Vector3(ex, 0.6, 2.05), Vector3.ZERO, f, false)
			mesh(sphere(0.08), glow(Color(1, 1, 1), 1.0), Vector3(ex + 0.1, 0.7, 2.32), Vector3.ZERO, f, false)
		mesh(sphere(0.5), mat(Color(0.3, 0.1, 0.15), 0.5), Vector3(0, -0.9, 1.95), Vector3.ZERO, f, false).scale = Vector3(1.0, 1.5, 0.5)
		mesh(sphere(0.25), mat(face_cols[i].darkened(0.2), 0.6), Vector3(0, -0.1, 2.25), Vector3.ZERO, f, false)
		mesh(cyl(0.01, 0.01, 7.6 + i * 0.8, 4), mat(Color(0.9, 0.9, 0.9), 0.5), Vector3(0, -(7.6 + i * 0.8) / 2.0 - 2.4, 0), Vector3.ZERO, f, false)
		faces.append(f)
	_horn(Vector3(-5.5, 0, -205.0), 0.0)
	_horn(Vector3(5.5, 0, -227.0), PI)
	# The four houses, each with one big window and a light switch beside it.
	for colour in WINDOW_HOUSES:
		var hc: Vector3 = WINDOW_HOUSES[colour]
		var face := -signf(hc.x)
		_house(hc, face, 8.0, 10.0, 4.6, Color(COLORS[colour]).lightened(0.45), false, false, false)
		var front := hc + Vector3(face * 4.03, 0, 0)
		var wm := mat(Color(0.2, 0.18, 0.25), 0.3, COLORS[colour], 0.01)
		wm.emission_energy_multiplier = 0.0
		mesh(box_mesh(Vector3(0.05, 1.8, 2.6)), wm, front + Vector3(0, 2.0, -2.6), Vector3.ZERO, null, false)
		mesh(box_mesh(Vector3(0.06, 0.08, 2.8)), glazed_mat(Color(0.96, 0.96, 0.96)), front + Vector3(0, 1.05, -2.6), Vector3.ZERO, null, false)
		windows[colour] = wm
		window_players[colour] = _speaker(front + Vector3(face * 0.5, 2.0, -2.6), 40.0)
		var sw := Node3D.new()
		sw.position = front + Vector3(face * 0.06, 1.3, -4.3)
		sw.rotation.y = PI / 2.0 * face
		add_child(sw)
		mesh(box_mesh(Vector3(0.2, 0.3, 0.05)), glazed_mat(Color(0.95, 0.93, 0.88)), Vector3.ZERO, Vector3.ZERO, sw, false)
		mesh(box_mesh(Vector3(0.05, 0.12, 0.05)), glazed_mat(COLORS[colour]), Vector3(0, 0, 0.04), Vector3.ZERO, sw, false)
		var name_c: String = colour
		interact_area(sw, Vector3(0, 0, 0.3), Vector3(0.8, 1.0, 0.6), "Light the %s window" % name_c.to_lower(), func() -> void: _light(name_c))
		label(name_c, front + Vector3(face * 0.03, 3.2, -2.6), Vector3(0, PI / 2.0 * face, 0), 36, Color(0.3, 0.25, 0.3))
	visitor_card(Vector3(4.6, 0.02, -219.5), -0.4, "By the fountain: \"The faces sang once, when I got the windows right. I have never heard anything so kind.\"")


func _light(colour: String) -> void:
	if solved or lit.has(colour):
		return
	lit.append(colour)
	sfx.call("click")
	var wm: StandardMaterial3D = windows[colour]
	var tw := create_tween()
	tw.tween_property(wm, "emission_energy_multiplier", 1.8, 0.6)
	var ap: AudioStreamPlayer3D = window_players[colour]
	ap.stream = tones[colour]
	ap.play()
	var i := lit.size() - 1
	if lit[i] != SONG[i]:
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			for c in lit:
				var m: StandardMaterial3D = windows[c]
				create_tween().tween_property(m, "emission_energy_multiplier", 0.0, 1.2)
			lit.clear()
			sfx.call("click")
			note("The windows go dark again, one after another, very politely.", 4.0))
		return
	if lit.size() == SONG.size():
		solved = true
		get_tree().create_timer(1.6).timeout.connect(_faces_sing)


func _faces_sing() -> void:
	if not is_inside_tree():
		return
	for i in SONG.size():
		var colour: String = SONG[i]
		get_tree().create_timer(i * 0.7).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			var ap: AudioStreamPlayer3D = window_players[colour]
			ap.stream = tones[colour]
			ap.play())
	sfx.call("chime")
	main.call("announce", "Thank you. That is the song. The faces would like to sing it back to you.", 7.0)
	for f in faces:
		var tw := create_tween()
		tw.tween_property(f, "scale", Vector3(1.12, 1.12, 1.12), 1.4).set_trans(Tween.TRANS_SINE)
		tw.tween_property(f, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_SINE)
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_inside_tree():
			reveal_seed())


# ---------------------------------------------------------------- the last lane

func _build_last_lane() -> void:
	var road := _road()
	var pave := _pave()
	var lawn := _lawn()
	slab(-4, 4, -240, -300, 0, road)
	slab(-6, -4, -240, -300, 0, pave)
	slab(4, 6, -240, -300, 0, pave)
	slab(-24, -6, -240, -300, 0, lawn)
	slab(6, 24, -240, -300, 0, lawn)
	_hedge(Vector3(-24, 0, -240), Vector3(-24, 0, -300))
	_hedge(Vector3(24, 0, -240), Vector3(24, 0, -300))
	# Boxy houses with flat roofs.
	for z in [-252.0, -270.0, -287.0]:
		_house(Vector3(-13, 0, z), 1.0, 8.0, 10.0, 3.6, Color(0.92, 0.9, 0.86), true)
		_house(Vector3(13, 0, z), -1.0, 8.0, 10.0, 3.6, Color(0.88, 0.9, 0.94), true)
	# Orange half-globe lamps along both pavements.
	for z in range(-244, -298, -8):
		for side in [-1.0, 1.0]:
			pillar(Vector3(side * 5.2, 0, z), 0.07, 2.6, glazed_mat(Color(0.3, 0.3, 0.32)), 8)
			var globe := mat(Color(1.0, 0.6, 0.25), 0.3, Color(1.0, 0.55, 0.2), 2.6)
			var dome := SphereMesh.new()
			dome.radius = 0.4
			dome.height = 0.4
			dome.is_hemisphere = true
			mesh(dome, globe, Vector3(side * 5.2, 2.6, z), Vector3.ZERO, null, false)
			var l: OmniLight3D = null
			if not on_phone and int(-z) % 16 == 4:
				l = omni(Vector3(side * 5.2, 2.4, z), Color(1.0, 0.6, 0.3), 0.8, 9.0)
			lane_lights.append([z, globe, l])
	# The rock face, and the cave mouth in it.
	var rock := surf("stone", Color(0.38, 0.3, 0.38), Color(0.28, 0.22, 0.3), Color(0.35, 0.28, 0.35), 4.0, 0.95, 0.5)
	block(Vector3(37.5, 22.0, 12.0), Vector3(-21.25, 11.0, -306.0), rock)
	block(Vector3(37.5, 22.0, 12.0), Vector3(21.25, 11.0, -306.0), rock)
	block(Vector3(5.0, 17.5, 12.0), Vector3(0, 13.25, -306.0), rock)
	for i in 8:
		var p := Vector3(rng.randf_range(-30, 30), rng.randf_range(4, 18), -300.5)
		if absf(p.x) < 4.0:
			continue
		mesh(sphere(rng.randf_range(2.0, 4.0)), rock, p, Vector3.ZERO, null, false).scale = Vector3(1.4, 1.0, 0.4)
	slab(-2.5, 2.5, -300, -312, 0, surf("stone", Color(0.3, 0.25, 0.32), Color(0.22, 0.18, 0.25), Color(0.3, 0.25, 0.3), 1.5, 0.95, 0.4))
	block(Vector3(5.0, 4.5, 0.4), Vector3(0, 2.25, -312.2), mat(Color(0.05, 0.03, 0.08), 0.9))
	omni(Vector3(0, 2.5, -306), Color(0.6, 0.35, 1.0), 1.4, 10.0)
	omni(Vector3(0, 2.0, -298), Color(1.0, 0.6, 0.3), 0.7, 8.0)
	exit_at(Vector3(0, 1.5, -307.0), Vector3(4.6, 3.0, 2.0), "Please mind your head. Thundertop is open all night, and the planet is up.", true)
	inspect(Vector3(0, 1.6, -299.6), Vector3(5.0, 3.0, 0.6), "Look into the cave", "The road runs straight into the rock and keeps going, darker. Far inside, the light is violet, and you can hear water falling.")


# ---------------------------------------------------------------- people

func _build_figures() -> void:
	caretaker = figure("caretaker", CORNERS[0], PI / 2.0, "stand", {"citizen": 12})
	var gardener := figure("gardener", Vector3(-11.5, 0, -18.0), -PI / 2.0, "kneel")
	inspect(Vector3(-11.5, 0.8, -18.0), Vector3(1.0, 1.4, 1.0), "Look at the gardener", "Trimming the lawn with nail scissors, one blade at a time. They have nearly finished. They have nearly finished for years.")
	gardener.name = "Gardener"
	var neighbour := figure("neighbour", Vector3(8.0, 0, -45.0), PI, "pace", {"roam": 3.0, "walk_speed": 0.45, "citizen": 10})
	talker(neighbour, "A neighbour", [
		"Lovely evening. It's been a lovely evening for a long time now.",
		"You'll want the fountain. Everybody wants the fountain, in the end.",
	], "clerk")
	figure("townsperson", Vector3(5.0, 0, -52.0), PI * 0.8, "wander", {"roam": 3.0, "walk_speed": 0.4, "citizen": 9})
	var child := figure("sun_child", Vector3(-12.0, 0, -58.0), 0.0, "wander", {"roam": 3.0, "walk_speed": 0.6})
	talker(child, "A child on the lawn", [
		"I know the song! Gold, then rose, then... I forget the rest. It goes up, then down.",
		"You can go in the water past the lamps. It's warm there. It remembers being a sea.",
	], "child")
	var climber := figure("climber", Vector3(-19.5, 9.0, -160.0), PI / 2.0, "stand")
	talker(climber, "Someone on the terrace", [
		"Every evening I come up here to watch it set. Every evening it doesn't.",
		"There's a stair straight down the middle, orange. You can't miss it. People try.",
	], "tall")
	var reader := figure("reader", Vector3(16.5, 0, -212.0), -PI / 2.0, "sit", {"seat_height": 0.45, "citizen": 13})
	block(Vector3(0.8, 0.45, 2.0), Vector3(16.7, 0.225, -212.0), glazed_mat(Color(0.98, 0.6, 0.3)))
	talker(reader, "Someone on a bench", [
		"The poles sing a little song. Gold, rose, lilac, teal. I've had it in my head since I moved in.",
		"The windows don't mind being lit in the wrong order. They just go out and wait.",
	], "usher")
	var kid := figure("lamplighter_kid", Vector3(2.2, 0, -294.5), PI * 0.9, "stand")
	talker(kid, "The Lamplighter", [
		"I light the lamps on this lane. Then the houses go dark behind you, so I light them again.",
		"The cave goes under everything. Out the other side there's the grounds, and the planet. Go on, it's not scary. It's just big.",
	], "child")


func _build_areas() -> void:
	var grass := ["grass", 2.0, 0.0]
	area("street", Vector3(0, 2.0, -33), Vector3(50, 9.0, 80), Color(0.55, 0.42, 0.58), 0.008, Color(0.45, 0.38, 0.5), 0.0, grass)
	area("street", Vector3(0, 1.0, -33), Vector3(12, 2.4, 80), Color(0.55, 0.42, 0.58), 0.008, Color(0.45, 0.38, 0.5), 0.0, ["stone", 6.0, 0.0])
	area("street", Vector3(-19.5, 1.5, -25.5), Vector3(8, 3, 8), Color(0.55, 0.3, 0.75), 0.05, Color(0.45, 0.3, 0.6), 0.04, grass)
	area("street", Vector3(9.0, -1.7, -47), Vector3(3.2, 2.8, 50), Color(0.3, 0.35, 0.42), 0.02, Color(0.3, 0.32, 0.4), 0.02, ["stone", 2.0, 0.3])
	area("canal", Vector3(0, 0.0, -103), Vector3(48, 7.0, 62), Color(0.35, 0.32, 0.55), 0.012, Color(0.32, 0.3, 0.5), 0.02, ["water", 7.0, 0.2], "Please mind the water. The dry has concluded. The wet shall now inherit this star plane.")
	area("canal", Vector3(0, PLANK + 0.65, -103), Vector3(13, 0.8, 62), Color(0.35, 0.32, 0.55), 0.012, Color(0.32, 0.3, 0.5), 0.02, ["wood", 7.0, 0.2])
	area("livingroom", Vector3(14, PLANK + 1.5, -104), Vector3(8, 3.0, 10), Color(0.6, 0.5, 0.45), 0.004, Color(0.55, 0.48, 0.45), 0.0, ["carpet", 1.5, 0.0], "Welcome home. The programme has already started.")
	area("terraces", Vector3(0, 5.0, -163), Vector3(50, 14, 58), Color(0.82, 0.55, 0.55), 0.006, Color(0.62, 0.48, 0.52), 0.0, ["stone", 8.0, 0.1], "The terraces are open to residents and to anyone who looks like one.")
	area("fountain", Vector3(0, 3.0, -216), Vector3(50, 12, 48), Color(0.45, 0.38, 0.6), 0.008, Color(0.42, 0.36, 0.52), 0.0, ["stone", 9.0, 0.15], "This is the square. Please listen to the song, and light the windows in its order.")
	area("street", Vector3(0, 3.0, -273), Vector3(50, 10, 66), Color(0.42, 0.32, 0.45), 0.01, Color(0.38, 0.3, 0.42), 0.0, ["stone", 6.0, 0.0], "This is the last lane. Lights out at the end of it, please.")


# ---------------------------------------------------------------- every frame

func _tick(delta: float) -> void:
	var p := player.global_position
	_tick_porches(p)
	_tick_song(delta, p)
	_tick_caretaker(p)
	for i in faces.size():
		var f := faces[i]
		f.position.y += sin(t * 0.5 + i * 1.7) * delta * 0.15
		var want := atan2(p.x - f.global_position.x, p.z - f.global_position.z)
		f.rotation.y = lerp_angle(f.rotation.y, want, clampf(delta * 0.4, 0.0, 1.0))
		f.rotation.z = sin(t * 0.3 + i) * 0.06
	if screen_glow != null:
		screen_glow.emission_energy_multiplier = 0.8 + sin(t * 7.0) * 0.06 + sin(t * 13.0) * 0.04


## Each porch light, and the windows of each house, go out just after you pass.
func _tick_porches(p: Vector3) -> void:
	for entry in porches:
		if entry.size() > 4:
			continue
		var z: float = entry[0]
		if p.z < z - 7.0 and not player.call("is_point_visible", Vector3(p.x, 2.0, z)):
			entry.append(true)
			var bulb: StandardMaterial3D = entry[1]
			create_tween().tween_property(bulb, "emission_energy_multiplier", 0.0, 0.4)
			var l: OmniLight3D = entry[2]
			if l != null:
				create_tween().tween_property(l, "light_energy", 0.0, 0.4)
			for w in entry[3]:
				create_tween().tween_property(w as StandardMaterial3D, "emission_energy_multiplier", 0.05, 0.6)
	for entry in lane_lights:
		if entry.size() > 3:
			continue
		var z: float = entry[0]
		if p.z < z - 6.0:
			entry.append(true)
			var globe: StandardMaterial3D = entry[1]
			create_tween().tween_property(globe, "emission_energy_multiplier", 0.1, 2.0)
			var l: OmniLight3D = entry[2]
			if l != null:
				create_tween().tween_property(l, "light_energy", 0.0, 2.0)


## The poles sing their four notes every so often while you are near one.
func _tick_song(delta: float, p: Vector3) -> void:
	if song_step >= 0:
		song_wait -= delta
		if song_wait > 0.0:
			return
		if song_step >= SONG.size():
			song_step = -1
			for b in horn_bells:
				b.emission_energy_multiplier = 0.0
			return
		var colour: String = SONG[song_step]
		var best: AudioStreamPlayer3D = null
		var best_d := INF
		for i in horns.size():
			var d := p.distance_to(horns[i].global_position)
			if d < best_d:
				best_d = d
				best = horns[i]
		if best != null:
			best.stream = tones[colour]
			best.play()
		for b in horn_bells:
			b.emission = COLORS[colour]
			b.emission_energy_multiplier = 1.6
		song_step += 1
		song_wait = 0.75
		return
	song_timer -= delta
	if song_timer > 0.0:
		return
	song_timer = 18.0
	var near := false
	for h in horns:
		if p.distance_to(h.global_position) < 45.0:
			near = true
	if near:
		song_step = 0
		song_wait = 0.0


func _tick_caretaker(p: Vector3) -> void:
	if caretaker == null:
		return
	var here: Vector3 = caretaker.global_position
	if not bool(caretaker.get("greeted")) and p.distance_to(here) < 16.0 and player.call("is_point_visible", here + Vector3(0, 1.4, 0)):
		caretaker.set("greeted", true)
		caretaker.set("wave_time", 0.0)
	if corner >= CORNERS.size() - 1:
		return
	# Once you have passed this corner and can't see it, they are already at the next one.
	if p.z > here.z - 3.0:
		return
	var spot: Vector3 = CORNERS[corner + 1]
	if player.call("is_point_visible", here + Vector3(0, 1.4, 0)) or player.call("is_point_visible", spot + Vector3(0, 1.4, 0)):
		return
	corner += 1
	caretaker.global_position = spot + Vector3(0, 0.05, 0)
	caretaker.set("home", caretaker.global_position)
	caretaker.rotation.y = atan2(-spot.x, 0.0) if absf(spot.x) > 0.1 else 0.0
	caretaker.set("greeted", false)


## From Emmanuel's pictures and clips: dark cone cypresses at the backs of the lawns,
## and pink clouds over the evening.
func _fold_dress() -> void:
	for z in [-2.0, -22.0, -42.0, -62.0]:
		for sx in [-1.0, 1.0]:
			cypress(Vector3(sx * 21.5, 0, z), 6.5 + absf(sin(z)) * 2.0)
	pink_clouds(Vector3(0, 60.0, -160.0), 150.0, 6)
