extends "res://scripts/level_base.gd"
## Level 3, Seafold (the old Hydro Level). Water and tile, from warm to too quiet. You walk toward -z.
##
##   Lockers   z   4 ..  -16   changing rooms; one locker open with a folded towel
##   Lido      z -16 ..  -58   pool under a painted-sky dome, a short slide, the west balcony
##              and the pump room above it; the plunge pool with the seed is below the balcony
##   Garden    z -58 ..  -90   hydroponic rows under purple lights, a sprinkler in time with the music
##   Steam     z -90 .. -120   a corridor of steam, floor lights only (the main way)
##   Canal     x 16 .. 22      a side branch: a current carries you from the garden to the drained pool
##   Drained   z -120 .. -152  a huge empty pool you walk down into; the Pearl Oracle and her orb
##   Tunnel    z -148 .. -178  a dark tiled tunnel under the floor, y -3
##   Flooded   z -186 .. -214  the lounge under knee-high still water; the frosted door out


var seed_water: MeshInstance3D = null
var sluices: Array[Node3D] = []
var drained := false
var sprinkler_cpu: CPUParticles3D = null
var grow_lights: Array[OmniLight3D] = []
var orb_light: OmniLight3D = null
var has_orb := false
var footprints: Array = []          # [mesh, age]
var next_print_z := -150.0
var print_side := 1.0
var flow_marks: Array[MeshInstance3D] = []
var wet_m: StandardMaterial3D = null

const SLUICE_NAMES := ["LEFTWISE", "STILL", "RIGHTWISE"]
const SLUICE_ANSWER := [2, 1, 2]


func _ready() -> void:
	rng.seed = 1979
	level_index = 3
	level_title = "Seafold"
	start_pos = Vector3(0, 0.05, 1.5)
	start_yaw = 0.0
	start_zone = "lockers"
	kill_y = -9.0
	intro_line = "Welcome to Seafold, where the tamed waters flow rightwise. You were all so good to come. Please walk, do not run, on the wet tiles."
	wet_m = mat(Color(0.1, 0.14, 0.18, 0.5), 0.05)
	wet_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_build_lockers()
	_build_lido()
	_build_pump_room()
	_build_garden()
	_build_steam()
	_build_canal()
	_build_drained()
	_build_tunnel()
	_build_flooded()
	_build_figures()
	_fold_dress()
	_build_areas()


func _tiles(base: Color, accent := Color(0.3, 0.45, 0.55), size := 0.3) -> ShaderMaterial:
	return surf("tile", base, accent, Color(0.86, 0.9, 0.9), size, 0.25, 0.4)


func _build_lockers() -> void:
	var floor_m := _tiles(Color(0.82, 0.9, 0.92), Color(0.3, 0.5, 0.6), 0.25)
	var wall_m := _tiles(Color(0.95, 0.96, 0.94), Color(0.6, 0.75, 0.8), 0.2)
	box_room(Vector3(0, 0, -6), Vector3(12, 3.6, 20), floor_m, wall_m, mat(Color(0.95, 0.97, 0.98), 0.9), {"n": [[6.0, 3.0, 3.0]]})
	omni(Vector3(0, 3.2, -1.0), Color(0.9, 0.97, 1.0), 0.9, 8.0)
	omni(Vector3(0, 3.2, -11.0), Color(0.9, 0.97, 1.0), 0.9, 8.0)
	var locker_m := glazed_mat(Color(0.35, 0.65, 0.75))
	var open_number := 27
	for side in [-1.0, 1.0]:
		for i in 12:
			var z := 2.0 - i * 1.3
			var number := 13 + i + (12 if side > 0 else 0)
			var pos := Vector3(5.65 * side, 1.15, z)
			if number == open_number:
				# The open one: a hollow box with a folded towel inside.
				mesh(box_mesh(Vector3(0.6, 2.3, 0.08)), locker_m, pos + Vector3(0, 0, 0.6), Vector3.ZERO, null, false)
				mesh(box_mesh(Vector3(0.6, 2.3, 0.08)), locker_m, pos + Vector3(0, 0, -0.6), Vector3.ZERO, null, false)
				mesh(box_mesh(Vector3(0.6, 0.08, 1.2)), locker_m, pos + Vector3(0, -0.2, 0), Vector3.ZERO, null, false)
				mesh(box_mesh(Vector3(0.05, 2.3, 1.2)), locker_m, pos + Vector3(-0.6 * side, 0, 0.4) , Vector3(0, 1.2 * side, 0), null, false)
				mesh(box_mesh(Vector3(0.45, 0.16, 0.5)), mat(Color(0.98, 0.95, 0.88), 0.95), pos + Vector3(0, -0.08, 0), Vector3.ZERO, null, false)
				solid(Vector3(0.6, 2.3, 1.2), pos)
				inspect(pos + Vector3(-0.4 * side, 0, 0), Vector3(0.6, 1.0, 1.0), "Look in locker 27", "A folded towel, still warm from a dryer. Stitched in the corner in lilac thread: your initials. The key is in the lock, and it is yours.", 7.0)
			else:
				block(Vector3(0.6, 2.3, 1.2), pos, locker_m)
				label(str(number), pos + Vector3(-0.31 * side, 0.85, 0), Vector3(0, -PI / 2.0 * side, 0), 28, Color(0.95, 0.95, 0.9))
	for z in [-3.0, -9.0]:
		block(Vector3(0.6, 0.45, 3.0), Vector3(0, 0.225, z), glazed_mat(Color(0.85, 0.7, 0.5)))
	seat(Vector3(0, 0.45, -3.0), PI / 2.0)
	speaking_bust(Vector3(-2.4, 0, 3.75), PI, [
		"You made it to the pools. Good. Rest your feet.",
		"The water used to run rightwise here. The pumps kept it so. Now the cloudspill runs it the wrong way round.",
		"There's a glow under the water. Turn the wheels rightwise and the water will show you.",
		"When you get to the dark, ask the lady with the pearl. She lends it to everyone. Almost everyone gives it back.",
	])
	visitor_card(Vector3(0.1, 0.47, -9.4), 0.5, "On a laundry tag: \"I left my face in locker 14. It is still there. I can hear it humming.\"")
	sign_board("POOLS →", Vector3(0, 2.8, -15.8), 0.0, 2.0, 0.45, Color(0.35, 0.65, 0.75), Color(1, 1, 1), 40)


func _build_lido() -> void:
	var deck_m := _tiles(Color(0.95, 0.92, 0.85), Color(0.85, 0.55, 0.45), 0.3)
	var pool_m := _tiles(Color(0.45, 0.78, 0.85), Color(0.2, 0.45, 0.6), 0.2)
	var wall_m := _tiles(Color(0.98, 0.9, 0.8), Color(0.9, 0.6, 0.5), 0.3)
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	# The deck round the pool, deep slabs so the pool sides read as tile walls.
	slab(-18, 18, -16, -22, 0, deck_m, 2.0)
	slab(-18, 18, -50, -58, 0, deck_m, 2.0)
	slab(9, 18, -22, -50, 0, deck_m, 2.0)
	slab(-12, -9, -22, -50, 0, deck_m, 2.0)
	slab(-18, -12, -22, -30, 0, deck_m, 2.0)
	slab(-18, -12, -36, -50, 0, deck_m, 2.0)
	slab(-18, -17, -30, -36, 0, deck_m, 2.0)
	# The main pool: shallow, warm, perfectly still.
	slab(-9, 9, -22, -50, -0.7, pool_m)
	water_plane(Vector3(0, -0.15, -36), Vector2(18, 28), Color(0.4, 0.82, 0.9))
	stairs(Vector3(-6, 0, -22.0), Vector3(-6, -0.7, -24.6), 2.0, deck_m)
	stairs(Vector3(6, -0.7, -47.4), Vector3(6, 0, -50.0), 2.0, deck_m)
	inspect(Vector3(0, -0.3, -30), Vector3(6, 0.8, 4), "Touch the water", "Warm as a bath. You move your hand and the surface doesn't move with it. Not a ripple.")
	# The plunge pool under the balcony, where the seed waits under the water.
	slab(-17, -12, -30, -36, -1.8, pool_m)
	stairs(Vector3(-12.9, 0, -30.2), Vector3(-12.9, -1.8, -34.5), 1.2, pool_m)
	seed_water = water_plane(Vector3(-14.5, -0.15, -33), Vector2(5, 6), Color(0.25, 0.55, 0.75))
	seed_stand(Vector3(-15.6, -1.8, -33.5), 0.0, true)
	sign_board("PLUNGE · KEEP RIGHTWISE", Vector3(-17.85, 2.2, -33.0), PI / 2.0, 3.2, 0.45, Color(0.2, 0.45, 0.6), Color(1, 1, 1), 34)
	# Moving marks on the plunge pool's floor show which way the water runs.
	for i in 6:
		var mk := mesh(box_mesh(Vector3(0.6, 0.02, 0.12)), glow(Color(0.6, 0.95, 1.0), 1.4), Vector3(-14.5, -1.78, -31.0 - i * 0.8), Vector3.ZERO, null, false)
		flow_marks.append(mk)
	# Walls and the painted-sky dome.
	wall_line(Vector3(-18, 0, -16), Vector3(-18, 0, -58), 4.5, wall_m)
	wall_line(Vector3(-18, 4.5, -16), Vector3(-18, 4.5, -58), 4.5, wall_m, [[24.0, 2.6, 3.0]])
	wall_line(Vector3(18, 0, -16), Vector3(18, 0, -58), 9.0, wall_m)
	wall_line(Vector3(-18, 0, -16), Vector3(-6, 0, -16), 9.0, wall_m)
	wall_line(Vector3(6, 0, -16), Vector3(18, 0, -16), 9.0, wall_m)
	wall_line(Vector3(-6, 3.0, -16), Vector3(6, 3.0, -16), 6.0, wall_m)
	wall_line(Vector3(-18, 0, -58), Vector3(18, 0, -58), 9.0, wall_m, [[18.0, 4.0, 3.4]])
	var dome_m := mat(Color(0.55, 0.78, 0.98), 1.0, Color(0.6, 0.82, 1.0), 0.9)
	dome_m.cull_mode = BaseMaterial3D.CULL_FRONT
	# Only the top half of the dome: a whole squashed sphere dipped below head height
	# in the middle of the pool, and stepping into the water put you inside it, so
	# its painted sky hid the whole room.
	var dome_sm := sphere(25.0, 25.0)
	dome_sm.is_hemisphere = true
	var dome := mesh(dome_sm, dome_m, Vector3(0, 9.0, -37.0), Vector3.ZERO, null, false)
	dome.scale = Vector3(0.75, 0.34, 0.86)
	block(Vector3(36.0, 0.3, 42.0), Vector3(0, 17.8, -37.0), mat(Color(0.5, 0.7, 0.9), 1.0))
	# Painted clouds on the dome.
	var cloud_m := mat(Color(1, 1, 1), 1.0, Color(1.0, 0.97, 0.95), 1.1)
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var c := mesh(sphere(2.0), cloud_m, Vector3(cos(a) * 11.0, 13.2 + rng.randf() * 1.5, -37.0 + sin(a) * 13.0), Vector3.ZERO, null, false)
		c.scale = Vector3(2.0, 0.45, 1.0)
	var sun := OmniLight3D.new()
	sun.position = Vector3(0, 14.0, -37.0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 2.0
	sun.omni_range = 28.0
	sun.shadow_enabled = not on_phone
	add_child(sun)
	for z in [-24.0, -48.0]:
		omni(Vector3(-14.0, 3.2, z), Color(1.0, 0.85, 0.7), 0.6, 8.0)
		omni(Vector3(14.0, 3.2, z), Color(1.0, 0.85, 0.7), 0.6, 8.0)
	# Loungers on the east deck.
	var lounger_z := [-25.0, -29.0, -40.0, -44.5]
	for i in lounger_z.size():
		var z: float = lounger_z[i]
		block(Vector3(0.8, 0.35, 2.0), Vector3(14.0, 0.175, z), glazed_mat(Color(0.95, 0.55, 0.45) if i % 2 == 0 else Color(0.98, 0.9, 0.7)))
	seat(Vector3(14.0, 0.35, -44.5), -PI / 2.0, "The lido is at its warmest now. It is always at its warmest now.")
	# The slide: a stair up the tower and a short chute into the pool.
	var slide_m := glazed_mat(Color(0.98, 0.75, 0.3))
	stairs(Vector3(16.6, 0, -24.0), Vector3(16.6, 3.2, -32.6), 1.6, deck_m)
	slab(14.0, 17.6, -32.6, -35.4, 3.2, deck_m, 0.3)
	railing(Vector3(14.0, 3.2, -35.4), Vector3(17.6, 3.2, -35.4), rail_m)
	railing(Vector3(14.0, 3.2, -32.6), Vector3(15.7, 3.2, -32.6), rail_m)
	for p in [Vector3(14.2, 0, -32.8), Vector3(14.2, 0, -35.2), Vector3(17.4, 0, -35.2)]:
		pillar(p, 0.12, 3.0, rail_m, 8)
	ramp(Vector3(14.0, 3.2, -34.0), Vector3(7.0, -0.65, -34.0), 1.4, slide_m, 0.25)
	ramp(Vector3(14.0, 3.6, -34.8), Vector3(7.8, 0.0, -34.8), 0.1, slide_m, 0.7)
	ramp(Vector3(14.0, 3.6, -33.2), Vector3(7.8, 0.0, -33.2), 0.1, slide_m, 0.7)
	belt(Vector3(10.5, 1.5, -34.0), Vector3(7.0, 5.0, 1.4), Vector3(-3.8, 0, 0))
	# The west balcony above the deck, reached by a stair along the north wall.
	slab(-18, -14, -16, -19.6, 4.5, deck_m, 0.4)
	slab(-18, -14, -19.6, -56, 4.5, deck_m, 0.4)
	stairs(Vector3(-5.0, 0, -17.8), Vector3(-13.9, 4.5, -17.8), 2.6, deck_m)
	railing(Vector3(-14.0, 0, -19.2), Vector3(-5.0, 0, -19.2), rail_m)
	railing(Vector3(-14.0, 4.5, -19.6), Vector3(-14.0, 4.5, -56.0), rail_m)
	railing(Vector3(-18.0, 4.5, -56.0), Vector3(-14.0, 4.5, -56.0), rail_m)
	visitor_card(Vector3(-15.0, 4.52, -50.0), 0.4, "Written on a wet sheet of paper, the ink running: \"The water stays where it is put. Only people go the wrong way round.\"")


func _build_pump_room() -> void:
	# Through the west wall from the balcony: pipes, gauges and three sluice wheels.
	var wall_m := _tiles(Color(0.78, 0.86, 0.82), Color(0.4, 0.55, 0.5), 0.25)
	box_room(Vector3(-23.0, 4.5, -40.0), Vector3(10.0, 3.4, 10.0), surf("metal", Color(0.5, 0.55, 0.55), Color(0.3, 0.32, 0.33), Color.BLACK, 0.3), wall_m, mat(Color(0.6, 0.65, 0.65), 0.9), {}, ["e"])
	omni(Vector3(-23.0, 7.4, -40.0), Color(0.85, 1.0, 0.92), 0.9, 8.0)
	var pipe_m := glazed_mat(Color(0.75, 0.45, 0.35))
	for i in 4:
		mesh(cyl(0.18, 0.18, 10.0, 12), pipe_m, Vector3(-27.6, 5.5 + i * 0.5, -40.0), Vector3(PI / 2.0, 0, 0), null, false)
	for i in 3:
		var pos := Vector3(-27.4, 5.7, -37.0 - i * 3.0)
		label("SLUICE " + str(i + 1), pos + Vector3(0.25, 0.62, 0), Vector3(0, PI / 2.0, 0), 26, Color(0.15, 0.2, 0.2))
		var d := dial(pos, PI / 2.0, SLUICE_NAMES.size(), SLUICE_NAMES, "Turn sluice " + str(i + 1), func(_v: int) -> void: _check_sluices())
		sluices.append(d)
	# Three orange robes keep the wheels, chanting under their breath.
	for k in 3:
		var robe := figure("orange_robe", Vector3(-21.0, 4.5, -37.0 - k * 3.0), -PI / 2.0, "kneel")
		if k == 1:
			talker(robe, "The orange robes", [
				"Turn the wheel. Bestow the wet.",
				"The tamed waters flowed rightwise. The mission amassed. Then the cloudspill returned.",
				"The middle one rests. It has always rested. Turn the wheel. Bestow the wet.",
			], "tall")
	sign_board("TURN THE WATER RIGHTWISE · THE MIDDLE GATE RESTS WHILE THE OTHERS TURN", Vector3(-23.0, 7.2, -44.85), 0.0, 9.0, 0.6, Color(0.95, 0.92, 0.82), Color(0.2, 0.3, 0.35), 30)
	inspect(Vector3(-23.0, 5.8, -35.4), Vector3(4.0, 1.4, 0.6), "Read the gauges", "Three gauges, every needle pointing the wrong way round. A brass plate: CLOUDSPILL PUMPS. KEEP RIGHTWISE.")
	visitor_card(Vector3(-20.0, 4.52, -43.0), 0.0, "On the back of a work order: \"Whoever drains the plunge gets what's at the bottom. Mind the middle one.\"")


func _check_sluices() -> void:
	if drained:
		return
	for i in 3:
		if int(sluices[i].get_meta("value")) != SLUICE_ANSWER[i]:
			return
	drained = true
	sfx.call("rumble")
	note("Far below, a long gurgle. The water is going rightwise, and somewhere a pool is letting go.", 6.0)
	main.call("announce", "Turn the wheel. Bestow the wet. Thank you, little one. The waters are tamed again.", 6.0)
	var tw := create_tween()
	tw.tween_property(seed_water, "position:y", -1.76, 9.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(reveal_seed)


func _build_garden() -> void:
	var floor_m := surf("tile", Color(0.35, 0.3, 0.42), Color(0.2, 0.15, 0.25), Color(0.5, 0.45, 0.55), 0.5)
	var wall_m := _tiles(Color(0.85, 0.82, 0.92), Color(0.5, 0.4, 0.6), 0.3)
	box_room(Vector3(0, 0, -74.0), Vector3(32.0, 6.0, 32.0), floor_m, wall_m, mat(Color(0.25, 0.2, 0.3), 0.9), {"s": [[16.0, 4.0, 3.4]], "n": [[16.0, 3.0, 3.0]], "e": [[16.0, 2.6, 3.0]]}, [])
	var bed_m := glazed_mat(Color(0.88, 0.85, 0.8))
	var leaf_m := mat(Color(0.3, 0.6, 0.35), 0.6)
	var lamp_m := glow(Color(0.85, 0.4, 1.0), 3.0)
	for row in 5:
		var x := -12.0 + row * 6.0
		if absf(x) < 1.0:
			continue
		block(Vector3(1.6, 0.8, 22.0), Vector3(x, 0.4, -74.0), bed_m)
		for k in 14:
			var z := -64.0 - k * 1.5
			var plant := mesh(sphere(0.35, 0.8), leaf_m, Vector3(x + rng.randf_range(-0.3, 0.3), 1.05, z), Vector3(0, rng.randf() * TAU, 0), null, false)
			plant.scale = Vector3(1.0, 1.0 + rng.randf() * 0.6, 1.0)
		mesh(box_mesh(Vector3(0.3, 0.06, 22.0)), lamp_m, Vector3(x, 3.2, -74.0), Vector3.ZERO, null, false)
		if not on_phone or row % 2 == 0:
			var gl := omni(Vector3(x, 2.9, -74.0), Color(0.85, 0.45, 1.0), 1.0, 9.0)
			grow_lights.append(gl)
	# The sprinkler in the middle aisle, raining in rhythm.
	var head := mesh(cyl(0.12, 0.2, 0.3, 12), glazed_mat(Color(0.8, 0.8, 0.82)), Vector3(0, 4.6, -74.0))
	head.name = "Sprinkler"
	sprinkler_cpu = CPUParticles3D.new()
	sprinkler_cpu.position = Vector3(0, 4.4, -74.0)
	sprinkler_cpu.amount = 160 if not on_phone else 70
	sprinkler_cpu.lifetime = 1.2
	sprinkler_cpu.direction = Vector3(0, -1, 0)
	sprinkler_cpu.spread = 50.0
	sprinkler_cpu.initial_velocity_min = 2.0
	sprinkler_cpu.initial_velocity_max = 3.5
	sprinkler_cpu.gravity = Vector3(0, -9.8, 0)
	sprinkler_cpu.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sprinkler_cpu.emission_sphere_radius = 0.2
	var drop := SphereMesh.new()
	drop.radius = 0.02
	drop.height = 0.08
	sprinkler_cpu.mesh = drop
	var drop_m := mat(Color(0.8, 0.9, 1.0, 0.7), 0.1)
	drop_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sprinkler_cpu.material_override = drop_m
	add_child(sprinkler_cpu)
	inspect(Vector3(0, 1.4, -74.0), Vector3(2.0, 2.0, 2.0), "Stand under the sprinkler", "Cool water on your face, coming and going in time with the music. When the music stops for a breath, so does the rain.")
	visitor_card(Vector3(-11.4, 0.82, -66.0), 0.0, "Tied to a stake with string: \"These plants have never seen the sun. They are doing very well anyway.\"")
	sign_board("HYDROPONICS", Vector3(0, 4.6, -58.3), PI, 3.4, 0.6, Color(0.55, 0.35, 0.7), Color(1, 0.95, 1.0), 50)
	sign_board("STEAM ROOMS ↓", Vector3(-3.4, 3.8, -89.7), 0.0, 3.0, 0.45, Color(0.9, 0.9, 0.92), Color(0.3, 0.3, 0.4), 36)
	sign_board("CANAL →", Vector3(15.7, 3.6, -70.5), -PI / 2.0, 2.2, 0.45, Color(0.25, 0.55, 0.7), Color(1, 1, 1), 36)


func _build_steam() -> void:
	var tile_m := _tiles(Color(0.85, 0.88, 0.9), Color(0.6, 0.65, 0.7), 0.22)
	box_room(Vector3(0, 0, -105.0), Vector3(5.0, 3.2, 30.0), tile_m, tile_m, mat(Color(0.85, 0.87, 0.9), 0.9), {"n": [[2.5, 2.4, 2.6]], "s": [[2.5, 2.4, 2.6]]})
	for i in 10:
		var z := -91.5 - i * 3.0
		floor_glow(Vector3(0, 0, z), 0.18, Color(1.0, 0.85, 0.6), 3.0)
		if i % 3 == 0:
			omni(Vector3(0, 0.4, z), Color(1.0, 0.85, 0.65), 0.35, 3.0)
	# Benches along the walls, half lost in the steam.
	for i in 4:
		block(Vector3(0.5, 0.45, 2.4), Vector3(-2.15, 0.225, -95.0 - i * 6.0), wall_m_for_steam())
	seat(Vector3(-2.15, 0.45, -101.0), PI / 2.0, "Breathe in. Breathe out. The steam will remember for you.")
	visitor_card(Vector3(-2.15, 0.47, -107.4), 0.0, "Fogged and barely readable: \"Counted the lights. Thirty. Counted them back. Thirty-one.\"")


func wall_m_for_steam() -> StandardMaterial3D:
	return glazed_mat(Color(0.75, 0.6, 0.45))


func _build_canal() -> void:
	# A narrow canal hall east of the garden and steam rooms. The current carries you.
	var wall_m := _tiles(Color(0.55, 0.75, 0.82), Color(0.25, 0.45, 0.55), 0.25)
	var edge_m := _tiles(Color(0.92, 0.92, 0.88), Color(0.5, 0.6, 0.65), 0.3)
	slab(16, 22, -60, -134, -0.7, _tiles(Color(0.3, 0.55, 0.7), Color(0.2, 0.35, 0.5), 0.3))
	slab(20.6, 22, -60, -134, 0.0, edge_m, 0.7)
	wall_line(Vector3(16, 0, -60), Vector3(16, 0, -120), 4.0, wall_m, [[14.0, 2.6, 3.0]])
	wall_line(Vector3(22, 0, -60), Vector3(22, 0, -134), 4.0, wall_m)
	wall_line(Vector3(16, 0, -60), Vector3(22, 0, -60), 4.0, wall_m)
	block(Vector3(6.0, 0.3, 74.0), Vector3(19.0, 4.15, -97.0), mat(Color(0.3, 0.42, 0.5), 0.9))
	stairs(Vector3(16.0, 0, -74.0), Vector3(18.6, -0.7, -74.0), 2.4, edge_m)
	stairs(Vector3(18.3, -0.7, -131.4), Vector3(18.3, 0, -134.0), 4.6, edge_m)
	water_plane(Vector3(18.3, -0.15, -97.0), Vector2(4.6, 74.0), Color(0.3, 0.65, 0.85))
	belt(Vector3(18.3, -0.2, -100.0), Vector3(4.6, 1.6, 52.0), Vector3(0, 0, -1.6))
	for i in 12:
		if i % 2 == 0 or not on_phone:
			omni(Vector3(19.0, 3.2, -64.0 - i * 6.0), Color(0.5, 0.85, 1.0), 0.5, 6.0)
	# Float rings drifting along, as company.
	for i in 4:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.3
		torus.outer_radius = 0.55
		ring.mesh = torus
		ring.material_override = glazed_mat(Color(0.98, 0.55, 0.4) if i % 2 == 0 else Color(0.98, 0.95, 0.9))
		ring.position = Vector3(17.5 + (i % 2) * 1.6, -0.12, -70.0 - i * 15.0)
		ring.set_meta("drift", true)
		add_child(ring)
		flow_marks.append(ring)
	visitor_card(Vector3(21.3, 0.02, -88.0), 1.0, "Scratched into a tile: \"Let it carry you. It knows the way better than the corridor does.\"")


func _build_drained() -> void:
	var deck_m := _tiles(Color(0.92, 0.9, 0.86), Color(0.5, 0.55, 0.6), 0.3)
	var pool_m := _tiles(Color(0.55, 0.78, 0.85), Color(0.25, 0.4, 0.5), 0.3)
	var wall_m := _tiles(Color(0.7, 0.8, 0.85), Color(0.35, 0.45, 0.5), 0.3)
	# The hall: deck round a huge empty pool. Thick slabs so the pool has deep sides.
	slab(-18, 16, -120, -126, 0, deck_m, 3.4)
	slab(-18, -10, -126, -152, 0, deck_m, 3.4)
	slab(10, 16, -126, -152, 0, deck_m, 3.4)
	slab(16, 22, -134, -152, 0, deck_m, 3.4)
	slab(-10, -1.6, -148, -152, 0, deck_m, 3.4)
	slab(1.6, 10, -148, -152, 0, deck_m, 3.4)
	slab(-1.6, 1.6, -148, -152, 0, deck_m, 0.8)
	slab(-10, 10, -126, -148, -3.0, pool_m)
	slab(-1.6, 1.6, -148, -152, -3.0, pool_m)
	stairs(Vector3(0, 0, -126.0), Vector3(0, -3.0, -131.0), 4.0, deck_m)
	var depth_m := mat(Color(0.2, 0.3, 0.45), 0.6)
	label("DEEP END", Vector3(0, -1.6, -147.9), Vector3.ZERO, 64, Color(0.2, 0.3, 0.45))
	label("1.0 M", Vector3(-9.9, -0.6, -128.0), Vector3(0, PI / 2.0, 0), 40, Color(0.2, 0.3, 0.45))
	label("3.0 M", Vector3(-9.9, -0.6, -146.0), Vector3(0, PI / 2.0, 0), 40, Color(0.2, 0.3, 0.45))
	mesh(box_mesh(Vector3(0.6, 0.01, 18.0)), depth_m, Vector3(0, -2.99, -137.0), Vector3.ZERO, null, false)
	wall_line(Vector3(-18, 0, -120), Vector3(-18, 0, -152), 8.0, wall_m)
	wall_line(Vector3(22, 0, -134), Vector3(22, 0, -152), 8.0, wall_m)
	wall_line(Vector3(-18, 0, -120), Vector3(-2.5, 0, -120), 8.0, wall_m)
	wall_line(Vector3(2.5, 0, -120), Vector3(16, 0, -120), 8.0, wall_m)
	wall_line(Vector3(-2.5, 3.2, -120), Vector3(2.5, 3.2, -120), 4.8, wall_m)
	wall_line(Vector3(-18, 0, -152), Vector3(22, 0, -152), 8.0, wall_m)
	block(Vector3(40.0, 0.3, 32.0), Vector3(2.0, 8.15, -136.0), mat(Color(0.45, 0.5, 0.58), 0.9))
	omni(Vector3(0, 6.5, -128.0), Color(0.75, 0.85, 1.0), 0.8, 14.0)
	omni(Vector3(0, 6.5, -144.0), Color(0.65, 0.75, 0.95), 0.6, 12.0)
	omni(Vector3(16.0, 4.0, -128.0), Color(0.75, 0.85, 1.0), 0.5, 8.0)
	# A ladder that goes nowhere, and a forgotten lane rope.
	for i in 8:
		mesh(cyl(0.03, 0.03, 0.8, 8), glazed_mat(Color(0.85, 0.85, 0.88)), Vector3(-9.6, -2.6 + i * 0.4, -138.0), Vector3(0, 0, PI / 2.0), null, false)
	for i in 20:
		mesh(sphere(0.12), glazed_mat(Color(0.95, 0.3, 0.3) if i % 2 == 0 else Color(0.95, 0.95, 0.95)), Vector3(-6.0 + i * 0.6, -2.88, -140.0 + sin(i * 0.7) * 0.4), Vector3.ZERO, null, false)
	inspect(Vector3(0, -2.4, -136.0), Vector3(6.0, 1.0, 6.0), "Listen", "The empty pool carries every sound you make back to you a moment late, and a little louder.")
	visitor_card(Vector3(5.0, -2.98, -146.0), 0.8, "Taped inside a goggle case: \"The tunnel is dark. Take the light if she offers it. Give it back if she asks.\"")
	sign_board("SERVICE TUNNEL", Vector3(0, -0.5, -147.75), 0.0, 3.0, 0.4, Color(0.25, 0.35, 0.5), Color(0.9, 0.95, 1.0), 34)


func _build_tunnel() -> void:
	var tile_m := _tiles(Color(0.6, 0.72, 0.75), Color(0.3, 0.4, 0.45), 0.2)
	box_room(Vector3(0, -3.0, -165.0), Vector3(3.2, 2.2, 26.0), tile_m, tile_m, tile_m, {}, ["n", "s"])
	slab(-1.6, 1.6, -178, -186, -3.0, tile_m)
	wall_line(Vector3(-1.6, -3, -178), Vector3(-1.6, -3, -186), 6.0, tile_m)
	wall_line(Vector3(1.6, -3, -178), Vector3(1.6, -3, -186), 6.0, tile_m)
	block(Vector3(3.2, 0.3, 8.0), Vector3(0, 3.15, -182.0), tile_m)
	stairs(Vector3(0, -3.0, -178.0), Vector3(0, 0, -185.6), 3.2, tile_m)
	# Only a few faint lights; the orb makes the rest of the way.
	for i in 3:
		floor_glow(Vector3(1.2, -3.0, -155.0 - i * 9.0), 0.08, Color(0.5, 0.8, 1.0), 2.0)
	omni(Vector3(0, -1.2, -184.0), Color(1.0, 0.95, 0.85), 0.5, 5.0)


func _build_flooded() -> void:
	var floor_m := surf("carpet", Color(0.35, 0.3, 0.45), Color(0.25, 0.2, 0.35))
	var wall_m := surf("plaster", Color(0.75, 0.82, 0.86))
	box_room(Vector3(0, 0, -200.0), Vector3(28.0, 4.2, 28.0), floor_m, wall_m, mat(Color(0.5, 0.55, 0.62), 0.9), {"n": [[14.0, 3.2, 3.2]], "s": [[14.0, 2.4, 3.0]]})
	water_plane(Vector3(0, 0.45, -200.0), Vector2(28.0, 28.0), Color(0.45, 0.65, 0.7))
	omni(Vector3(0, 3.4, -194.0), Color(0.85, 0.9, 1.0), 0.6, 12.0)
	omni(Vector3(0, 3.4, -208.0), Color(1.0, 0.95, 0.9), 0.8, 12.0)
	# Sofas, a low table and standing lamps, all sitting quietly under the water.
	var sofa_m := glazed_mat(Color(0.85, 0.55, 0.5))
	for spot in [[-8.0, -194.0, 0.0], [8.0, -196.0, PI], [-6.0, -206.0, 0.4], [7.0, -207.0, -0.5]]:
		var p := Vector3(spot[0], 0, spot[1])
		var yaw: float = spot[2]
		if prop("couch", p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.2), yaw + PI) == null:
			block(Vector3(3.0, 0.5, 1.0), p + Vector3(0, 0.25, 0), sofa_m, Vector3(0, yaw, 0))
			block(Vector3(3.0, 0.9, 0.25), p + Basis(Vector3.UP, yaw) * Vector3(0, 0.45, 0.55), sofa_m, Vector3(0, yaw, 0))
	prop("shag_rug", Vector3(0, 0.005, -200.0), 0.0, 1.4)
	if prop("coffee_table", Vector3(0, 0, -200.0), 0.0) == null:
		block(Vector3(2.0, 0.4, 1.2), Vector3(0, 0.2, -200.0), glazed_mat(Color(0.95, 0.9, 0.8)))
	for p in [Vector3(-12.0, 0, -190.0), Vector3(12.0, 0, -190.0), Vector3(-12.0, 0, -210.0), Vector3(12.0, 0, -210.0)]:
		if prop("floor_lamp", p, 0.0, 1.25) == null:
			mesh(cyl(0.04, 0.04, 1.6, 8), glazed_mat(Color(0.9, 0.75, 0.35)), p + Vector3(0, 0.8, 0), Vector3.ZERO, null, false)
			mesh(cyl(0.18, 0.32, 0.4, 16), glow(Color(1.0, 0.85, 0.6), 1.5), p + Vector3(0, 1.75, 0), Vector3.ZERO, null, false)
		omni(p + Vector3(0, 1.7, 0), Color(1.0, 0.85, 0.6), 0.25, 3.0)
	# Very tall and very thin, in a wet blue cloak, standing in the far corner. It only
	# ever moves when nobody is looking, and then only to face you.
	var cloaked := prop("cloaked_one", Vector3(10.5, 0, -209.5), -0.84)
	if cloaked != null:
		lurker(cloaked)
		inspect(Vector3(10.5, 1.6, -209.5), Vector3(1.4, 3.2, 1.4), "Look at the tall one", "Very tall and very thin, in a blue cloak that drips into the water. Its eyes are two small lamps. It has been facing you every time you look back.")
	inspect(Vector3(0, 0.6, -200.0), Vector3(2.2, 0.8, 1.4), "Look into the water", "A magazine lies open on the table under the water, perfectly dry. The page shows a desert, and a door like the one at the end of this room.")
	seat(Vector3(-8.0, 0.5, -193.8), PI, "Please do not mind the water. It has been told not to mind you.")
	# The frosted door: hot white light behind it.
	mesh(box_mesh(Vector3(2.4, 3.0, 0.08)), mat(Color(1.0, 0.98, 0.92), 0.2, Color(1.0, 0.95, 0.85), 3.0), Vector3(0, 1.5, -213.9), Vector3.ZERO, null, false)
	var heat := OmniLight3D.new()
	heat.position = Vector3(0, 1.6, -212.5)
	heat.light_color = Color(1.0, 0.92, 0.75)
	heat.light_energy = 2.4
	heat.omni_range = 10.0
	add_child(heat)
	slab(-1.2, 1.2, -214.0, -230.0, 0.0, mat(Color(1.0, 0.97, 0.9), 0.5, Color(1.0, 0.95, 0.85), 1.5))
	exit_at(Vector3(0, 1.2, -213.0), Vector3(2.4, 2.4, 1.0), "Evapopark beckons. Where water once was. Please wear a hat.")
	visitor_card(Vector3(0.6, 0.49, -199.8), 0.3, "In pencil on the table, under the water: \"It's warm out there. It's always going to be warm out there.\"")


func _build_figures() -> void:
	var bather := figure("bather", Vector3(12.5, 0.0, -30.0), PI, "wander", {"roam": 3.0, "walk_speed": 0.5})
	talker(bather, "A bather", [
		"The water doesn't move. You get used to it. Then you get to like it.",
		"Someone opened locker twenty-seven for you. That's a kindness here.",
	], "hostess")
	var sitter := figure("bather", Vector3(9.4, 0.0, -42.0), -PI / 2.0, "sit")
	talker(sitter, "A bather by the pool", [
		"I keep meaning to swim. I keep sitting. The water doesn't seem to mind.",
	], "child")
	var hood := figure("orange_hood", Vector3(-15.0, 4.5, -38.5), PI / 2.0, "stand")
	talker(hood, "An orange hood", [
		"The pumps answer to three wheels. The middle one must rest.",
		"There is Sacred Indigo at every door. Not here, though. Here we only turn the wheel.",
	], "tall")
	var gardener := figure("gardener", Vector3(-9.0, 0.0, -70.0), -PI / 2.0, "work")
	talker(gardener, "The Gardener", [
		"Purple is a kind of sun, down here. The leaves don't seem to mind.",
		"The cloudspill comes with the music. I don't control either. I just listen.",
	], "clerk")
	var drape := figure("drape", Vector3(1.4, 0.0, -110.0), PI, "float")
	talker(drape, "Someone in the steam", [
		"Keep to the little lights. The walls move about when nobody looks.",
	], "tall")
	var oracle := figure("pearl_oracle", Vector3(-3.5, 0.0, -124.0), PI, "stand")
	talker(oracle, "The Pearl Oracle", [
		"Emerge. The tunnel is very dark. Take my pearl. It likes to be carried.",
		"You will see footprints in there. Don't worry about whose.",
		"Bring it back one day. Or don't. It always finds its way to me.",
	], "hostess")
	var plinth := mesh(cyl(0.2, 0.25, 1.0, 16), glazed_mat(Color(0.9, 0.88, 0.95)), Vector3(-2.2, 0.5, -124.0))
	round_solid(Vector3(-2.2, 0, -124.0), 0.25, 1.0)
	var pearl := mesh(sphere(0.16), mat(Color(0.92, 0.94, 1.0), 0.15, Color(0.85, 0.9, 1.0), 1.6, 0.4), Vector3(-2.2, 1.16, -124.0))
	interact_area(plinth, Vector3(0, 0.7, 0), Vector3(0.6, 0.8, 0.6), "Borrow the silver orb", func() -> void:
		if has_orb:
			note("The orb is already with you, humming against your palm.")
			return
		has_orb = true
		pearl.visible = false
		_give_orb()
		say(oracle, "The Pearl Oracle", "There. Now the dark is only a room.", "hostess"))
	var guard := figure("lifeguard", Vector3(-12.0, 0.0, -140.0), PI / 2.0, "pace", {"roam": 3.0, "walk_speed": 0.4})
	talker(guard, "A lifeguard with nothing to guard", [
		"No swimming. There's no water any more. The sign stayed, the way signs do.",
	], "clerk")


func _give_orb() -> void:
	var orb := Node3D.new()
	orb.position = Vector3(0.28, 1.25, -0.55)
	player.add_child(orb)
	mesh(sphere(0.06), mat(Color(0.92, 0.94, 1.0), 0.15, Color(0.85, 0.9, 1.0), 2.2, 0.4), Vector3.ZERO, Vector3.ZERO, orb, false)
	orb_light = OmniLight3D.new()
	orb_light.light_color = Color(0.82, 0.88, 1.0)
	orb_light.light_energy = 1.5
	orb_light.omni_range = 8.0
	orb.add_child(orb_light)


func _build_areas() -> void:
	var tile := ["tile", 0.5, 0.16]
	var big := ["tile", 1.0, 0.3]
	var water := ["water", 0.7, 0.2]
	area("lockers", Vector3(0, 1.8, -6), Vector3(12, 3.6, 20), Color(0.8, 0.9, 0.95), 0.003, Color(0.6, 0.66, 0.7), 0.008, tile)
	area("lido", Vector3(0, 5.0, -37), Vector3(36, 12, 42), Color(0.95, 0.88, 0.78), 0.0028, Color(0.66, 0.62, 0.6), 0.008, big, "The lido is open for gentle wading. The water is kept perfectly still for your comfort.")
	area("lido", Vector3(0, -0.6, -36), Vector3(18, 1.4, 28), Color(0.85, 0.92, 0.95), 0.0028, Color(0.62, 0.66, 0.68), 0.008, water)
	area("lido", Vector3(-14.5, -1.0, -33), Vector3(5, 2.2, 6), Color(0.75, 0.85, 0.92), 0.003, Color(0.55, 0.6, 0.66), 0.008, water)
	area("lido", Vector3(-23.0, 6.2, -40.0), Vector3(10.0, 3.4, 10.0), Color(0.8, 0.9, 0.86), 0.004, Color(0.55, 0.62, 0.6), 0.01, ["metal", 0.4, 0.12])
	area("hydroponic", Vector3(0, 3.0, -74.0), Vector3(32, 6, 32), Color(0.7, 0.45, 0.85), 0.006, Color(0.5, 0.36, 0.6), 0.02, tile, "The garden is watered on the beat. Please enjoy the rain.")
	area("hydroponic", Vector3(19.0, 1.5, -97.0), Vector3(6.0, 5.0, 74.0), Color(0.5, 0.75, 0.9), 0.006, Color(0.42, 0.55, 0.62), 0.016, water)
	area("steam", Vector3(0, 1.6, -105.0), Vector3(5.0, 3.2, 30.0), Color(0.92, 0.92, 0.95), 0.07 if not on_phone else 0.045, Color(0.6, 0.6, 0.64), 0.09, ["tile", 0.3, 0.2], "Please keep to the lit tiles. The steam rooms are very large today.")
	area("drained", Vector3(2.0, 2.0, -136.0), Vector3(40.0, 12.0, 32.0), Color(0.6, 0.7, 0.82), 0.006, Color(0.42, 0.48, 0.56), 0.016, ["tile", 1.0, 0.45])
	area("drained", Vector3(0, -2.0, -163.0), Vector3(3.2, 3.0, 30.0), Color(0.12, 0.15, 0.2), 0.02, Color(0.05, 0.06, 0.08), 0.03, ["tile", 0.6, 0.4])
	area("flooded", Vector3(0, 1.5, -197.0), Vector3(28.0, 9.0, 34.0), Color(0.6, 0.72, 0.78), 0.008, Color(0.45, 0.52, 0.56), 0.02, water, "The lounge is closed for cleaning. Please make yourself at home.")


func _tick(delta: float) -> void:
	# The sprinkler rains for two bars, then breathes for one.
	if sprinkler_cpu != null:
		sprinkler_cpu.emitting = fmod(t, 6.0) < 4.0
	for gl in grow_lights:
		gl.light_energy = 0.9 + 0.15 * sin(t * 0.8 + gl.position.x)
	# The plunge pool's floor marks run leftwise until the sluices are set; the canal rings drift.
	for mk in flow_marks:
		if mk.has_meta("drift"):
			mk.position.z -= delta * 1.6
			if mk.position.z < -130.0:
				mk.position.z = -62.0
			mk.rotation.y += delta * 0.3
		else:
			var speed := 0.8 if drained else -0.8
			mk.position.z += speed * delta
			if mk.position.z > -30.6:
				mk.position.z = -35.4
			elif mk.position.z < -35.4:
				mk.position.z = -30.6
	_tick_footprints(delta)


## Wet footprints appear a few steps ahead of you in the tunnel, never behind.
func _tick_footprints(delta: float) -> void:
	var p := player.global_position
	if p.y < -1.5 and p.z < -149.0 and p.z > -178.0:
		if next_print_z > p.z - 2.5:
			next_print_z = p.z - 3.0
		while next_print_z > p.z - 4.2 and next_print_z > -177.0:
			var fp := mesh(cyl(0.07, 0.07, 0.01, 12), wet_m, Vector3(0.18 * print_side, -2.985, next_print_z), Vector3.ZERO, null, false)
			fp.scale = Vector3(1.0, 1.0, 1.9)
			footprints.append([fp, 0.0])
			print_side = -print_side
			next_print_z -= 0.68
	elif p.z > -147.0:
		next_print_z = -150.0
	for i in range(footprints.size() - 1, -1, -1):
		var entry: Array = footprints[i]
		entry[1] = float(entry[1]) + delta
		var fp: MeshInstance3D = entry[0]
		if float(entry[1]) > 9.0:
			fp.queue_free()
			footprints.remove_at(i)
		elif float(entry[1]) > 6.0:
			fp.transparency = (float(entry[1]) - 6.0) / 3.0


## From Emmanuel's Seafold recordings (IMG_49121, 49129): orange-robed bathers standing
## in the warm pool, and a violet oval of light at the far end, in low lavender fog.
func _fold_dress() -> void:
	for p in [Vector3(-3.0, -0.7, -40.0), Vector3(-1.4, -0.7, -41.2), Vector3(2.2, -0.7, -39.4), Vector3(4.0, -0.7, -42.2)]:
		robe_row(p, Vector3.RIGHT, 1, 0.2 * p.x, [Color(0.98, 0.5, 0.16)], false)
	var portal := mesh(cyl(1.0, 1.0, 0.06, 40), glow(Color(0.62, 0.38, 1.0), 2.6), Vector3(0, 2.8, -57.6), Vector3(PI / 2.0, 0, 0), null, false)
	portal.scale = Vector3(1.5, 1.0, 2.3)
	omni(Vector3(0, 2.6, -56.0), Color(0.62, 0.4, 1.0), 0.9, 10.0)
	ground_fog(Vector3(0, 0, -54.0), Vector2(18.0, 8.0), Color(0.86, 0.8, 0.98), 0.3, 2)
