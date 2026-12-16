extends "res://scripts/level_base.gd"
## Level 8, Thundertop (the old Night Grounds). The open grounds below the Everhalls at night, under a huge red
## planet. The most peaceful level and the strangest. You walk toward -z.
##
##   Cave       y 6, z 4 .. -40      violet rock, pink waterfalls, Cave Seers; the first sleeping Ghoulith
##   The slope  z -40 .. -80        out of the cave mouth and down to the grounds; a lit orange town far off
##   Avenue     x -5..5, z -80..-196 a long double row of pillars toward the planet
##   Pink wood  x -62..-12           pink pillar trees with orange discs; the moon face asleep on its panel;
##                                   the floating stairs that carry you over the trees; the second Ghoulith
##   Spire pool x 14..48             the pink spire and the eye, doubled in still water; the third Ghoulith
##   Gathering  z -196 .. -226       a circle of seated robed figures round a giant bearded bust, one gap
##   Pyramid    x -36, z -234        the Pilgrim faces it; the fog bridge leaves from the cliff at z -250
##
## Puzzle: three Ghoulith sleep in the grounds. Hold up the light to each and it wakes and turns
## to face the pyramid. When all three face it, the pyramid's beam comes on and shows the seed.

const PYRAMID := Vector3(-36, 0, -234)
const STAIR_PATH := [Vector3(-16, 0, -110), Vector3(-30, 7, -126), Vector3(-44, 12, -142), Vector3(-44, 12, -176), Vector3(-34, 12, -194), Vector3(-14, 0, -204)]
const CAVE_Y := 6.0

var planet: MeshInstance3D = null
var planet_dist := 460.0
var planet_creep := false
var seers: Array[Node3D] = []
var planet_away := 0.0
var ghouliths: Array[Node3D] = []
var woken := 0
var beam: MeshInstance3D = null
var beam_light: OmniLight3D = null
var tip_mat: StandardMaterial3D = null
var eye: Node3D = null
var eye_mirror: Node3D = null
var starheads: Array[Node3D] = []
var falls: Array[StandardMaterial3D] = []
var keeper: Node3D = null
var keeper_nodded := false
var bridge_lamps: Array[StandardMaterial3D] = []


func _ready() -> void:
	rng.seed = 1984
	level_index = 8
	level_title = "Thundertop"
	start_pos = Vector3(0, CAVE_Y + 0.1, 1.5)
	start_yaw = 0.0
	start_zone = "cave"
	kill_y = -20.0
	intro_line = "Welcome to Thundertop. The grounds are open all night. Please stay on the paths, or don't. Nobody will mind."
	_build_sky()
	_build_cave()
	_build_slope()
	_build_grounds()
	_build_avenue()
	_build_wood()
	_build_floating_stairs()
	_build_spire()
	_build_gathering()
	_build_pyramid()
	_build_bridge()
	_build_figures()
	_fold_dress()
	_build_areas()


# ---------------------------------------------------------------- sky and planet

func _build_sky() -> void:
	sky_dome(Vector3(0, -40, -200), 650.0, Color(0.05, 0.04, 0.14), Color(0.35, 0.12, 0.25), 1.4)
	var pm := mat(Color(0.75, 0.15, 0.12), 1.0, Color(0.85, 0.2, 0.15), 1.3)
	planet = mesh(sphere(100.0), pm, Vector3(0, 40, -planet_dist), Vector3.ZERO, null, false)
	# Faint bands across it, slightly darker.
	for i in 3:
		var band := TorusMesh.new()
		band.inner_radius = 98.0 - i * 10.0
		band.outer_radius = 101.0 - i * 10.0
		mesh(band, mat(Color(0.55, 0.1, 0.1), 1.0, Color(0.5, 0.08, 0.08), 0.6), Vector3(0, 0, 15.0 + i * 9.0), Vector3(PI / 2.0 + 0.25, 0, 0), planet, false)
	var red := DirectionalLight3D.new()
	red.light_color = Color(1.0, 0.45, 0.4)
	red.light_energy = 0.35
	red.shadow_enabled = not on_phone
	red.transform = Transform3D(Basis.looking_at(Vector3(0.1, -0.25, 1.0), Vector3.UP), Vector3.ZERO)
	add_child(red)
	# The lit orange town in the valley that you never reach.
	var town_m := mat(Color(1.0, 0.6, 0.25), 0.5, Color(1.0, 0.55, 0.2), 2.2)
	var dark := mat(Color(0.05, 0.04, 0.08), 1.0)
	mesh(box_mesh(Vector3(240, 1, 260)), dark, Vector3(-200, 5.5, -200), Vector3.ZERO, null, false)
	mesh(box_mesh(Vector3(240, 1, 260)), dark, Vector3(200, 2.5, -200), Vector3.ZERO, null, false)
	for i in 60:
		var p := Vector3(rng.randf_range(-230, -130), 6.5, rng.randf_range(-300, -170))
		var sz := Vector3(rng.randf_range(1.0, 3.0), rng.randf_range(0.8, 3.0), rng.randf_range(1.0, 3.0))
		mesh(box_mesh(sz), town_m, p + Vector3(0, sz.y / 2.0, 0), Vector3.ZERO, null, false)


# ---------------------------------------------------------------- the cave

func _build_cave() -> void:
	var rock := surf("stone", Color(0.35, 0.25, 0.42), Color(0.25, 0.18, 0.32), Color(0.32, 0.24, 0.38), 3.0, 0.95, 0.6)
	var floor_m := surf("stone", Color(0.3, 0.24, 0.36), Color(0.22, 0.18, 0.28), Color(0.3, 0.25, 0.34), 1.5, 0.9, 0.4)
	var y := CAVE_Y
	# The passage in from the lane, then the chamber, then the passage out.
	slab(-2.5, 2.5, 4, -12, y, floor_m)
	wall_line(Vector3(-2.5, y, 4), Vector3(-2.5, y, -12), 4.5, rock)
	wall_line(Vector3(2.5, y, 4), Vector3(2.5, y, -12), 4.5, rock)
	wall_line(Vector3(-2.5, y, 4), Vector3(2.5, y, 4), 4.5, rock)
	block(Vector3(5.4, 0.5, 16.2), Vector3(0, y + 4.75, -4), rock)
	slab(-14, 14, -12, -36, y, floor_m)
	block(Vector3(28.4, 0.6, 24.4), Vector3(0, y + 8.3, -24), rock)
	wall_line(Vector3(-14, y, -12), Vector3(14, y, -12), 8.0, rock, [[14.0, 5.0, 4.5]])
	wall_line(Vector3(-14, y, -36), Vector3(14, y, -36), 8.0, rock, [[14.0, 5.0, 4.5]])
	wall_line(Vector3(-14, y, -12), Vector3(-14, y, -36), 8.0, rock)
	wall_line(Vector3(14, y, -12), Vector3(14, y, -36), 8.0, rock)
	slab(-2.5, 2.5, -36, -42, y, floor_m)
	wall_line(Vector3(-2.5, y, -36), Vector3(-2.5, y, -42), 4.5, rock)
	wall_line(Vector3(2.5, y, -36), Vector3(2.5, y, -42), 4.5, rock)
	block(Vector3(5.4, 0.5, 6.2), Vector3(0, y + 4.75, -39), rock)
	# Lumps of rock on the walls so the chamber doesn't look built.
	for i in 18:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(side * rng.randf_range(12.8, 13.6), y + rng.randf_range(1.0, 7.0), rng.randf_range(-14, -34))
		mesh(sphere(rng.randf_range(1.2, 2.2)), rock, p, Vector3.ZERO, null, false).scale = Vector3(0.6, 1.0, 1.2)
	for i in 6:
		var p := Vector3(rng.randf_range(-11, 11), y + 7.6, rng.randf_range(-15, -33))
		mesh(cyl(0.6, 0.02, rng.randf_range(1.5, 3.0), 8), rock, p + Vector3(0, -0.9, 0), Vector3.ZERO, null, false)
	# Pink waterfalls down the far corners, into a shallow pool.
	for x in [-10.0, 10.0]:
		var fm := mat(Color(1.0, 0.6, 0.8, 0.55), 0.2, Color(1.0, 0.45, 0.75), 1.4)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh(box_mesh(Vector3(2.4, 7.6, 0.08)), fm, Vector3(x, y + 3.9, -35.6), Vector3.ZERO, null, false)
		falls.append(fm)
		water_plane(Vector3(x, y + 0.05, -33.5), Vector2(5.0, 4.0), Color(0.95, 0.5, 0.75))
		omni(Vector3(x, y + 2.0, -33.0), Color(1.0, 0.5, 0.8), 1.0, 9.0)
	for z in [-2.0, -16.0, -28.0]:
		omni(Vector3(0, y + 3.5, z), Color(0.6, 0.35, 1.0), 0.9, 12.0)
	floor_glow(Vector3(0, y, -24), 1.6, Color(0.7, 0.45, 1.0), 0.8)
	visitor_card(Vector3(4.0, y + 0.02, -18.0), 0.5, "On the cave floor: \"The water falls up here, if you watch it long enough. Don't watch it long enough.\"")
	# The natural Indigo: a deep pool under Thundertop that gives back what the Sacred Indigo took.
	var indigo_m := mat(Color(0.18, 0.12, 0.6), 0.1, Color(0.3, 0.2, 1.0), 1.8)
	var pool := mesh(cyl(1.6, 1.6, 0.06, 40), indigo_m, Vector3(8.0, y + 0.03, -17.5), Vector3.ZERO, null, false)
	mesh(TorusMesh.new(), glazed_mat(Color(0.35, 0.28, 0.5)), Vector3(8.0, y + 0.02, -17.5), Vector3.ZERO, null, false).scale = Vector3(1.75, 0.3, 1.75)
	omni(Vector3(8.0, y + 1.2, -17.5), Color(0.35, 0.3, 1.0), 1.1, 6.0)
	var ptw := pool.create_tween().set_loops()
	ptw.tween_property(indigo_m, "emission_energy_multiplier", 2.6, 2.4).set_trans(Tween.TRANS_SINE)
	ptw.tween_property(indigo_m, "emission_energy_multiplier", 1.4, 2.4).set_trans(Tween.TRANS_SINE)
	interact_area(self, Vector3(8.0, y + 0.8, -17.5), Vector3(3.2, 1.6, 3.2), "Drink the natural Indigo", func() -> void:
		if bool(main.call("restore_tolls")):
			sfx.call("rumble")
			note("It tastes of rain and of your own name. Everything the Sacred Indigo took comes back to you, one small thing at a time.", 8.0)
		else:
			note("Cold and clear, and very old. You had forgotten nothing, so nothing comes back. You feel very awake."))
	# The Hollowist, with the third eye open, who has been waiting for you by the pool.
	var hollowist := figure("hollowist", Vector3(10.6, y, -20.5), -PI * 0.6, "stand")
	talker(hollowist, "The Hollowist", [
		"Emerge. I have waited through five moltings. You are etched to arrive.",
		"You seek only the known. I offer the forgotten.",
		"The Indigo they pour at the doors is a copy. This pool is the first one. Drink, and what was taken returns.",
		"The third eye does not close. That is the price of seeing. Go on. The Everhalls are waiting above you.",
	], "tall")
	# The first Ghoulith, asleep in an alcove of the chamber.
	ghouliths.append(_ghoulith(Vector3(-10.5, y, -20.0), PI / 2.0))


# ---------------------------------------------------------------- down to the grounds

func _build_slope() -> void:
	var grass := _grass()
	ramp(Vector3(0, CAVE_Y, -42), Vector3(0, 0, -80), 60.0, grass, 0.5)
	# The cave mouth: the rock face round the passage, seen from outside.
	var rock := surf("stone", Color(0.35, 0.25, 0.42), Color(0.25, 0.18, 0.32), Color(0.32, 0.24, 0.38), 3.0, 0.95, 0.6)
	block(Vector3(27.5, 18.0, 6.0), Vector3(-16.25, CAVE_Y + 5.0, -39.0), rock)
	block(Vector3(27.5, 18.0, 6.0), Vector3(16.25, CAVE_Y + 5.0, -39.0), rock)
	block(Vector3(5.0, 10.0, 6.0), Vector3(0, CAVE_Y + 9.5, -39.0), rock)
	# The winding road painted down the slope.
	var road_m := mat(Color(0.8, 0.72, 0.6), 0.9)
	var pts := [Vector3(0, 0, -42), Vector3(7, 0, -52), Vector3(-2, 0, -62), Vector3(-6, 0, -72), Vector3(0, 0, -80)]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ya := CAVE_Y * (1.0 - (-a.z - 42.0) / 38.0) + 0.03
		var yb := CAVE_Y * (1.0 - (-b.z - 42.0) / 38.0) + 0.03
		var d := Vector3(b.x, yb, b.z) - Vector3(a.x, ya, a.z)
		var flat := Vector2(d.x, d.z).length()
		mesh(box_mesh(Vector3(2.6, 0.02, d.length() + 0.4)), road_m, Vector3(a.x, ya, a.z) + d / 2.0, Vector3(-atan2(d.y, flat), atan2(d.x, d.z), 0), null, false)
	inspect(Vector3(0, CAVE_Y + 1.2, -44.0), Vector3(4.0, 2.0, 2.0), "Look out", "The grounds open out below: lawns, a long avenue of pillars, a pink wood, and the planet, enormous and red, hanging low at the end of everything. Far off to the right there is a little orange town, all its lights on.", 8.0)


func _grass() -> ShaderMaterial:
	return surf("ground", Color(0.18, 0.26, 0.24), Color(0.14, 0.2, 0.2), Color(0.18, 0.24, 0.22), 1.5, 0.95, 0.3)


func _build_grounds() -> void:
	var grass := _grass()
	slab(-64, 64, -80, -250, 0, grass)
	block(Vector3(34, CAVE_Y, 38), Vector3(-47, CAVE_Y / 2.0, -61), grass)
	block(Vector3(34, CAVE_Y, 38), Vector3(47, CAVE_Y / 2.0, -61), grass)
	# Low ridges of rock round the edge of the grounds.
	var rock := surf("stone", Color(0.25, 0.2, 0.3), Color(0.2, 0.16, 0.25), Color(0.25, 0.2, 0.28), 4.0, 0.95, 0.5)
	block(Vector3(2.0, 5.0, 210.0), Vector3(-64, 2.5, -145), rock)
	block(Vector3(2.0, 5.0, 210.0), Vector3(64, 2.5, -145), rock)
	block(Vector3(36.0, 14.0, 2.0), Vector3(-48, 7.0, -41), rock)
	block(Vector3(36.0, 14.0, 2.0), Vector3(48, 7.0, -41), rock)
	# The cliff at the far end, with a rail except where the bridge leaves.
	var rail_m := glazed_mat(Color(0.85, 0.8, 0.9))
	railing(Vector3(-64, 0, -249.6), Vector3(-1.5, 0, -249.6), rail_m)
	railing(Vector3(1.5, 0, -249.6), Vector3(64, 0, -249.6), rail_m)
	block(Vector3(128, 30, 4), Vector3(0, -15.4, -252), rock)
	# Starheads on the lawns, always facing you.
	for p in [Vector3(16, 0, -96), Vector3(-9, 0, -128), Vector3(12, 0, -176), Vector3(-40, 0, -96), Vector3(40, 0, -200)]:
		starheads.append(figure("starhead", p, 0.0, "stand"))


# ---------------------------------------------------------------- the pillar avenue

func _build_avenue() -> void:
	var pave := surf("concrete", Color(0.7, 0.62, 0.72), Color(0.45, 0.38, 0.5), Color(0.62, 0.56, 0.66), 1.5, 0.5, 0.2)
	slab(-3.5, 3.5, -80, -196, 0.02, pave, 0.1)
	var pillar_m := glazed_mat(Color(0.82, 0.76, 0.9))
	var cap_m := mat(Color(1.0, 0.85, 0.7), 0.4, Color(1.0, 0.7, 0.5), 1.4)
	var z := -84.0
	var n := 0
	while z > -194.0:
		for side in [-1.0, 1.0]:
			pillar(Vector3(side * 4.5, 0, z), 0.45, 9.0, pillar_m, 16)
			mesh(cyl(0.6, 0.45, 0.3, 16), cap_m, Vector3(side * 4.5, 9.15, z), Vector3.ZERO, null, false)
		if n % 3 == 0 and not on_phone:
			omni(Vector3(0, 7.5, z), Color(1.0, 0.75, 0.6), 0.5, 12.0)
		z -= 6.0
		n += 1
	visitor_card(Vector3(1.6, 0.08, -140.0), 0.2, "On the avenue: \"I walked toward the planet for an hour. I looked back once. The cave was right behind me.\"")


# ---------------------------------------------------------------- the pink wood

func _build_wood() -> void:
	var pink := glazed_mat(Color(0.98, 0.62, 0.78))
	var disc := mat(Color(1.0, 0.55, 0.2), 0.4, Color(1.0, 0.5, 0.18), 0.9)
	var count := 46 if not on_phone else 26
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < count and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(-60, -12), rng.randf_range(-96, -232))
		var ok := true
		for q in placed:
			if q.distance_to(p) < 5.0:
				ok = false
				break
		# Keep clear of the floating stairs' landings and the moon panel.
		if p.distance_to(Vector2(-56, -160)) < 7.0 or p.distance_to(Vector2(PYRAMID.x, PYRAMID.z)) < 17.0:
			ok = false
		if _near_stairs(p, 3.2):
			ok = false
		if not ok:
			continue
		placed.append(p)
		var h := rng.randf_range(6.5, 10.0)
		var base := Vector3(p.x, 0, p.y)
		pillar(base, 0.42, h, pink, 14)
		mesh(cyl(1.6, 1.6, 0.12, 24), disc, base + Vector3(0, h + 0.06, 0), Vector3(0, 0, 0.0), null, false)
		if placed.size() % 3 == 0:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.7
			ring.outer_radius = 0.95
			mesh(ring, pink, base + Vector3(0, h * 0.6, 0), Vector3(PI / 2.0, rng.randf() * PI, 0), null, false)
	# The moon face, asleep on an orange panel at the treeline.
	var panel := Vector3(-58.5, 0, -160)
	block(Vector3(0.6, 7.0, 7.0), panel + Vector3(0, 3.5, 0), mat(Color(1.0, 0.55, 0.2), 0.6, Color(1.0, 0.45, 0.15), 0.4))
	mesh(cyl(2.4, 2.4, 0.1, 40), mat(Color(0.95, 0.93, 0.85), 0.5, Color(0.9, 0.9, 0.85), 0.8), panel + Vector3(0.36, 3.6, 0), Vector3(0, 0, PI / 2.0), null, false)
	for dz in [-0.8, 0.8]:
		var lid := TorusMesh.new()
		lid.inner_radius = 0.32
		lid.outer_radius = 0.4
		var lid_node := mesh(lid, mat(Color(0.35, 0.3, 0.35), 0.6), panel + Vector3(0.44, 4.0, dz), Vector3(0, 0, PI / 2.0), null, false)
		lid_node.scale = Vector3(1, 1, 1)
	mesh(sphere(0.2), mat(Color(0.75, 0.6, 0.6), 0.6), panel + Vector3(0.45, 3.0, 0), Vector3.ZERO, null, false).scale = Vector3(0.5, 0.6, 1.4)
	inspect(panel + Vector3(1.4, 2.0, 0), Vector3(1.6, 3.0, 6.0), "Look at the moon face", "A pale round face on an orange panel, eyes shut, asleep. If you stand very still you can hear it breathing, slow, about once a minute.", 7.0)
	omni(panel + Vector3(3.0, 4.0, 0), Color(1.0, 0.95, 0.85), 0.8, 10.0)
	ghouliths.append(_ghoulith(Vector3(-36.0, 0, -186.0), PI * 0.25))
	visitor_card(Vector3(-30.0, 0.02, -120.0), 1.3, "In the wood: \"The trees are all the same height as each other, give or take. Like they agreed.\"")


## True when a point on the ground is under (or beside) the floating stairs.
func _near_stairs(p: Vector2, r: float) -> bool:
	for i in STAIR_PATH.size() - 1:
		var a3: Vector3 = STAIR_PATH[i]
		var b3: Vector3 = STAIR_PATH[i + 1]
		var a := Vector2(a3.x, a3.z)
		var b := Vector2(b3.x, b3.z)
		var ab := b - a
		var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if p.distance_to(a + ab * k) < r:
			return true
	return false


## Stairs in the open air that glow from underneath. You see floating steps; you walk a
## hidden slope, so you never catch your feet.
func _float_stairs(from: Vector3, to: Vector3, w: float) -> void:
	var d := to - from
	var flat := Vector2(d.x, d.z).length()
	var yaw := atan2(d.x, d.z)
	var n := maxi(2, int(flat / 0.9))
	var step_m := glazed_mat(Color(0.95, 0.92, 0.98))
	var under := glow(Color(0.7, 0.85, 1.0), 2.2)
	for i in n:
		var k := (i + 0.5) / n
		var p := from + d * k
		mesh(box_mesh(Vector3(w, 0.16, flat / n * 0.7)), step_m, p + Vector3(0, -0.08, 0), Vector3(0, yaw, 0), null, false)
		mesh(box_mesh(Vector3(w * 0.8, 0.02, flat / n * 0.5)), under, p + Vector3(0, -0.17, 0), Vector3(0, yaw, 0), null, false)
	var slope := atan2(d.y, flat)
	var length := sqrt(flat * flat + d.y * d.y)
	solid(Vector3(w, 0.2, length + 0.2), from + d / 2.0 + Vector3(0, -0.1 * cos(slope), 0), Vector3(-slope, yaw, 0))


func _build_floating_stairs() -> void:
	var pts := STAIR_PATH
	for i in pts.size() - 1:
		_float_stairs(pts[i], pts[i + 1], 1.8)
	# A glowing ring under each corner of the walk, and a resting place at the top.
	for i in [1, 2, 3, 4]:
		var p: Vector3 = pts[i]
		mesh(cyl(1.3, 1.3, 0.2, 24), glazed_mat(Color(0.95, 0.92, 0.98)), p + Vector3(0, -0.1, 0), Vector3.ZERO, null, false)
		mesh(cyl(1.1, 1.1, 0.02, 24), glow(Color(0.7, 0.85, 1.0), 2.0), p + Vector3(0, -0.22, 0), Vector3.ZERO, null, false)
		round_solid(p + Vector3(0, -0.2, 0), 1.3, 0.2)
		omni(p + Vector3(0, -1.0, 0), Color(0.7, 0.85, 1.0), 0.6, 6.0)
	seat(Vector3(-44, 12.0, -159), PI / 2.0, "Up here the trees are a pink floor, and the planet looks back at you over it.")
	visitor_card(Vector3(-43.2, 12.02, -150.0), 0.0, "Above the trees: \"I sat up here until the stairs forgot I was on them. They held me anyway.\"")


# ---------------------------------------------------------------- the spire in the pool

func _build_spire() -> void:
	var c := Vector3(32, 0, -150)
	var rim := glazed_mat(Color(0.88, 0.85, 0.92))
	var water := water_plane(c + Vector3(0, 0.05, 0), Vector2(26, 26), Color(0.08, 0.1, 0.2))
	water.name = "StillPool"
	for e in [[Vector3(0, 0.1, -13.2), Vector3(26.8, 0.2, 0.4)], [Vector3(0, 0.1, 13.2), Vector3(26.8, 0.2, 0.4)], [Vector3(-13.2, 0.1, 0), Vector3(0.4, 0.2, 26.8)], [Vector3(13.2, 0.1, 0), Vector3(0.4, 0.2, 26.8)]]:
		mesh(box_mesh(e[1]), rim, c + e[0], Vector3.ZERO, null, false)
	var pink := mat(Color(0.98, 0.55, 0.75), 0.3, Color(0.95, 0.45, 0.7), 0.5)
	mesh(cyl(0.05, 2.2, 28.0, 24), pink, c + Vector3(0, 14.0, 0), Vector3.ZERO)
	round_solid(c, 2.2, 28.0)
	eye = Node3D.new()
	eye.position = c + Vector3(0, 33.0, 0)
	add_child(eye)
	_eye_parts(eye, 1.0)
	# The reflection: the same spire and eye upside down under the water, a little dimmer.
	var dim := mat(Color(0.6, 0.3, 0.45), 0.3, Color(0.55, 0.25, 0.42), 0.35)
	mesh(cyl(2.2, 0.05, 28.0, 24), dim, c + Vector3(0, -14.0, 0), Vector3.ZERO, null, false)
	eye_mirror = Node3D.new()
	eye_mirror.position = c + Vector3(0, -33.0, 0)
	eye_mirror.scale = Vector3(1, -1, 1)
	add_child(eye_mirror)
	_eye_parts(eye_mirror, 0.5)
	omni(c + Vector3(0, 30.0, 6.0), Color(1.0, 0.8, 0.9), 1.0, 20.0)
	ghouliths.append(_ghoulith(c + Vector3(-10.0, 0, 15.5), PI))
	inspect(c + Vector3(-13.6, 1.0, 0), Vector3(0.8, 1.6, 26.0), "Look into the pool", "The water is perfectly still. The eye on the spire is looking at you, and the eye in the water is looking at you, and they are not quite looking at the same place.")


func _eye_parts(parent: Node3D, energy: float) -> void:
	mesh(sphere(2.0), mat(Color(0.98, 0.96, 0.95), 0.3, Color(0.95, 0.92, 0.9), 0.6 * energy), Vector3.ZERO, Vector3.ZERO, parent, false)
	mesh(sphere(0.95), mat(Color(0.3, 0.55, 0.85), 0.3, Color(0.25, 0.5, 0.85), 0.8 * energy), Vector3(0, 0, 1.4), Vector3.ZERO, parent, false).scale = Vector3(1, 1, 0.5)
	mesh(sphere(0.45), mat(Color(0.02, 0.02, 0.04), 0.2), Vector3(0, 0, 1.85), Vector3.ZERO, parent, false).scale = Vector3(1, 1, 0.4)


# ---------------------------------------------------------------- the gathering

func _build_gathering() -> void:
	var c := Vector3(0, 0, -212)
	var stone := glazed_mat(Color(0.75, 0.72, 0.78))
	# The bust: a giant bearded head on a plinth.
	block(Vector3(3.0, 2.0, 3.0), c + Vector3(0, 1.0, 0), stone)
	var head := Node3D.new()
	head.position = c + Vector3(0, 4.4, 0)
	add_child(head)
	var plaster := glazed_mat(Color(0.88, 0.86, 0.82))
	mesh(sphere(1.6), plaster, Vector3.ZERO, Vector3.ZERO, head).scale = Vector3(1.0, 1.25, 1.05)
	mesh(sphere(1.4), plaster, Vector3(0, -1.5, 0.35), Vector3.ZERO, head).scale = Vector3(1.0, 1.2, 0.8)
	for i in 7:
		var a := -0.9 + i * 0.3
		mesh(sphere(0.45), plaster, Vector3(sin(a) * 1.2, -1.9 - absf(a) * 0.3, 0.6 + cos(a) * 0.5), Vector3.ZERO, head, false)
	for ex in [-0.55, 0.55]:
		mesh(sphere(0.22), mat(Color(0.7, 0.68, 0.65), 0.5), Vector3(ex, 0.35, 1.5), Vector3.ZERO, head, false)
	mesh(sphere(0.3), plaster, Vector3(0, -0.1, 1.65), Vector3.ZERO, head, false).scale = Vector3(0.7, 1.0, 1.0)
	round_solid(c, 2.2, 7.0)
	inspect(c + Vector3(0, 3.0, 2.6), Vector3(3.0, 3.0, 1.0), "Look at the bust", "A giant plaster head with a long curled beard. The face is calm and very old. Its eyes are carved closed, but the stone around them is worn, as if they open sometimes.")
	omni(c + Vector3(0, 8.0, 0), Color(1.0, 0.82, 0.65), 1.2, 16.0)
	floor_glow(c, 9.0, Color(0.9, 0.7, 0.55), 0.25)
	# The circle of seated figures, with one gap the size of a person.
	var looks := ["pilgrim", "orange_hood", "star_hermit", "drape", "pilgrim", "orbit_eyes", "orange_hood", "star_hermit", "drape", "pilgrim", "orange_hood"]
	var count := 12
	for i in count:
		var a := TAU * i / count
		var p := c + Vector3(sin(a) * 7.5, 0, cos(a) * 7.5)
		var facing := atan2(c.x - p.x, c.z - p.z)
		block(Vector3(0.9, 0.42, 0.9), p + Vector3(0, 0.21, 0), mat(Color(0.5, 0.45, 0.55), 0.9))
		if i == 0:
			seat(p + Vector3(0, 0.42, 0), facing, "Everyone in the circle breathes out at the same time. After a while, so do you.")
			continue
		figure(looks[i % looks.size()], p, facing, "sit", {"seat_height": 0.42, "greeted": true})
	visitor_card(c + Vector3(1.0, 0.02, 9.2), 0.2, "In the gap: \"They kept a place for me. They kept it warm. I didn't sit. I wish I had.\"")


# ---------------------------------------------------------------- the pyramid and the bridge

func _build_pyramid() -> void:
	var pm := mat(Color(0.98, 0.55, 0.72), 0.5, Color(0.95, 0.45, 0.68), 0.45)
	var pyr := mesh(cyl(0.02, 13.0, 18.0, 4), pm, PYRAMID + Vector3(0, 9.0, 0), Vector3(0, PI / 4.0, 0))
	pyr.name = "Pyramid"
	round_solid(PYRAMID, 11.0, 4.0)
	round_solid(PYRAMID, 7.5, 10.0)
	round_solid(PYRAMID, 4.0, 16.0)
	tip_mat = mat(Color(1.0, 0.95, 0.9), 0.3, Color(1.0, 0.85, 0.9), 0.3)
	mesh(sphere(0.6), tip_mat, PYRAMID + Vector3(0, 18.2, 0), Vector3.ZERO, null, false)
	var beam_m := mat(Color(1.0, 0.85, 0.92, 0.5), 0.2, Color(1.0, 0.8, 0.9), 2.5)
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam = mesh(cyl(0.35, 0.35, 60.0, 16), beam_m, PYRAMID + Vector3(0, 48.0, 0), Vector3.ZERO, null, false)
	beam.visible = false
	beam_light = omni(PYRAMID + Vector3(10.0, 3.0, 10.0), Color(1.0, 0.7, 0.85), 0.0, 22.0)
	seed_stand(PYRAMID + Vector3(9.0, 0, 11.0), PI * 0.25, true)
	inspect(PYRAMID + Vector3(7.5, 2.0, 8.0), Vector3(3.0, 4.0, 3.0), "Look at the pyramid", "A pink pyramid, smooth as a sweet, taller than the trees. There is a small window at the very top, dark. Three shapes are carved round its base, each one a sleeping figure with its head bowed.")


func _build_bridge() -> void:
	var deck := surf("wood", Color(0.75, 0.7, 0.72), Color(0.5, 0.45, 0.48), Color(0.4, 0.36, 0.4), 0.4)
	var rail_m := glazed_mat(Color(0.9, 0.88, 0.95))
	block(Vector3(3.0, 0.3, 86.0), Vector3(0, -0.15, -293.0), deck)
	railing(Vector3(-1.5, 0, -250), Vector3(-1.5, 0, -336), rail_m)
	railing(Vector3(1.5, 0, -250), Vector3(1.5, 0, -336), rail_m)
	for i in 8:
		var z := -256.0 - i * 10.0
		for side in [-1.0, 1.0]:
			pillar(Vector3(side * 1.5, 0, z), 0.05, 2.0, glazed_mat(Color(0.3, 0.3, 0.4)), 8)
			var lamp := mat(Color(0.7, 0.8, 1.0), 0.3, Color(0.5, 0.65, 1.0), 0.6)
			mesh(sphere(0.14), lamp, Vector3(side * 1.5, 2.1, z), Vector3.ZERO, null, false)
			bridge_lamps.append(lamp)
	# The tower's blue light ahead, through the fog.
	mesh(sphere(3.0), glow(Color(0.3, 0.45, 1.0), 3.0), Vector3(0, 40.0, -420.0), Vector3.ZERO, null, false)
	mesh(cyl(6.0, 9.0, 80.0, 24), mat(Color(0.55, 0.5, 0.75), 0.6, Color(0.25, 0.3, 0.8), 0.4), Vector3(0, 0, -430.0), Vector3.ZERO, null, false)
	exit_at(Vector3(0, 1.2, -333.0), Vector3(3.0, 2.4, 2.0), "Welcome to the Everhalls. They are lit only in blue. That is their natural colour, and nothing is wrong.", true)


# ---------------------------------------------------------------- people

func _ghoulith(pos: Vector3, yaw: float) -> Node3D:
	var g := figure("ghoulith", pos, yaw, "kneel", {"asleep": true})
	interact_area(g, Vector3(0, 1.0, 0), Vector3(1.4, 1.8, 1.4), "Hold up the light", func() -> void: _wake(g))
	return g


func _wake(g: Node3D) -> void:
	if g.has_meta("awake"):
		note("It is awake, and facing the pyramid, waiting with the others.", 4.0)
		return
	g.set_meta("awake", true)
	woken += 1
	var seeds := int(main.call("kept_seeds"))
	if seeds > 0:
		note("You hold up your star seed and its glows. The Ghoulith lifts its head, stands, and turns to face the pyramid.", 6.0)
	else:
		note("You cup your hands, and the planet's red light pools in them. The Ghoulith lifts its head, stands, and turns to face the pyramid.", 6.0)
	sfx.call("rumble")
	g.set("asleep", false)
	g.set("behavior", "watch")
	if woken >= ghouliths.size():
		get_tree().create_timer(3.0).timeout.connect(_beam_on)


func _beam_on() -> void:
	if not is_inside_tree():
		return
	sfx.call("chime")
	beam.visible = true
	beam.scale = Vector3(0.05, 1, 0.05)
	var tw := create_tween()
	tw.tween_property(beam, "scale", Vector3.ONE, 3.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(tip_mat, "emission_energy_multiplier", 4.0, 3.0)
	tw.parallel().tween_property(beam_light, "light_energy", 1.4, 3.0)
	for l in bridge_lamps:
		tw.parallel().tween_property(l, "emission_energy_multiplier", 2.5, 3.0)
	main.call("announce", "Thank you for waking them. The pyramid is on. Please collect your glow at its base, and mind the bridge.", 7.0)
	get_tree().create_timer(3.5).timeout.connect(func() -> void:
		if is_inside_tree():
			reveal_seed())


func _build_figures() -> void:
	for p in [[Vector3(-6.0, CAVE_Y, -14.5), 0.5], [Vector3(6.0, CAVE_Y, -14.5), -0.5], [Vector3(11.0, CAVE_Y, -26.0), -PI / 2.0]]:
		var seer := figure("cave_seer", p[0], float(p[1]), "still")
		seers.append(seer)
	var seer_talk := figure("cave_seer", Vector3(-6.0, CAVE_Y, -30.0), 0.6, "stand")
	seers.append(seer_talk)
	talker(seer_talk, "A Cave Seer", [
		"Emerge. Welcome. We stand like this so you know there is nothing in our hands.",
		"Three of the old ones are sleeping in the grounds. One here, one in the pink wood, one by the eye. Hold up your light to them.",
		"When all three are looking at the pyramid, it will show you what it is keeping.",
	], "tall")
	var owl := figure("owl_warden", Vector3(-8.0, 0, -100.0), PI * 0.2, "pace", {"roam": 3.0, "walk_speed": 0.35})
	talker(owl, "The Owl Warden", [
		"Hoo. Late for you. Early for us.",
		"Don't stare at the planet for too long. It notices.",
	], "clerk")
	var hermit := figure("star_hermit", Vector3(20.0, 0, -132.0), -PI * 0.6, "stand")
	talker(hermit, "A star hermit", [
		"I came to see the eye. I've been seeing it for a long time now. It has been seeing me longer.",
		"There's an old one sleeping at the edge of the pool. Wake it gently.",
	], "usher")
	# The Pilgrim keeps its back to you; "still" is no behaviour, so it never turns round.
	var pilgrim := figure("pilgrim", Vector3(-18.0, 0, -244.0), atan2(PYRAMID.x + 18.0, PYRAMID.z + 244.0), "still", {"greeted": true})
	inspect(Vector3(-18.0, 1.2, -244.0), Vector3(1.0, 2.0, 1.0), "Look at the Pilgrim", "A figure in pink robes with its back to you, leaning on a staff, facing the pyramid. It doesn't turn. It has been facing the pyramid since before the pyramid was there.")
	keeper = figure("keeper", Vector3(4.5, 0, -244.0), -PI * 0.7, "stand")
	talker(keeper, "The Keeper", [
		"The bridge goes to the Everhalls. The Everhalls are where the voice is.",
		"You'll cross. I know because I've already nodded.",
	], "pa")
	var beacon := figure("beacon", Vector3(2.4, 0, -190.0), 0.0, "stand")
	talker(beacon, "A beacon", [
		"I'm lit so the circle can find itself in the dark.",
		"There's a gap in the circle. It's the right size for you. That's not an accident.",
	], "hostess")


## Arms held out, palms open, as the Cave Seers stand. Set every frame, after the figure's own
## animation, with a slow sway so they look held there on purpose.
func _open_arms(f: Node3D) -> void:
	var arms: Array = f.get("swing_arms")
	if arms.size() != 2 or float(f.get("wave_time")) >= 0.0:
		return
	var sway := sin(t * 0.6 + f.global_position.x) * 0.05
	(arms[0] as Node3D).rotation.z = -1.1 - sway
	(arms[1] as Node3D).rotation.z = 1.1 + sway
	(arms[0] as Node3D).rotation.x = -0.25
	(arms[1] as Node3D).rotation.x = -0.25


func _build_areas() -> void:
	area("cave", Vector3(0, CAVE_Y + 4.0, -19), Vector3(30, 9.0, 48), Color(0.3, 0.18, 0.4), 0.02, Color(0.35, 0.22, 0.45), 0.03, ["stone", 6.0, 0.4], "Please mind your head. The water here falls pink, and very slowly.")
	area("avenue", Vector3(0, 6.0, -150), Vector3(130, 20, 220), Color(0.18, 0.12, 0.22), 0.008, Color(0.22, 0.16, 0.28), 0.01, ["grass", 12.0, 0.1])
	area("avenue", Vector3(0, 1.0, -138), Vector3(8, 3.0, 116), Color(0.18, 0.12, 0.22), 0.008, Color(0.22, 0.16, 0.28), 0.01, ["stone", 12.0, 0.15], "This is the avenue. The planet is at the end of it. Please don't hurry; it isn't going anywhere.")
	area("pinkwood", Vector3(-37, 4.0, -164), Vector3(50, 9.0, 140), Color(0.4, 0.2, 0.32), 0.012, Color(0.4, 0.22, 0.35), 0.02, ["grass", 6.0, 0.1], "The pink wood. Please don't climb the trees. The stairs are for climbing.")
	area("stairs", Vector3(-38, 12.0, -160), Vector3(36, 8.0, 100), Color(0.2, 0.18, 0.35), 0.006, Color(0.3, 0.26, 0.45), 0.0, ["stone", 20.0, 0.0])
	area("avenue", Vector3(32, 2.0, -150), Vector3(27, 4.0, 27), Color(0.12, 0.1, 0.2), 0.008, Color(0.2, 0.15, 0.28), 0.0, ["water", 12.0, 0.2])
	area("gathering", Vector3(-8, 4.0, -228), Vector3(70, 10.0, 44), Color(0.25, 0.15, 0.22), 0.01, Color(0.3, 0.2, 0.26), 0.01, ["grass", 10.0, 0.1], "Please join the circle if you like. There is room.")
	area("gathering", Vector3(0, 2.0, -293), Vector3(8, 6.0, 86), Color(0.55, 0.58, 0.72), 0.08, Color(0.4, 0.42, 0.55), 0.06, ["wood", 20.0, 0.0])


# ---------------------------------------------------------------- every frame

func _tick(delta: float) -> void:
	var p := player.global_position
	_tick_planet(delta, p)
	for s in starheads:
		var want := atan2(p.x - s.global_position.x, p.z - s.global_position.z)
		s.rotation.y = lerp_angle(s.rotation.y, want, clampf(delta * 3.0, 0.0, 1.0))
	for g in ghouliths:
		if g.has_meta("awake"):
			var want := atan2(PYRAMID.x - g.global_position.x, PYRAMID.z - g.global_position.z)
			g.rotation.y = lerp_angle(g.rotation.y, want, clampf(delta * 0.6, 0.0, 1.0))
	if eye != null:
		var to := p + Vector3(0, 1.5, 0) - eye.global_position
		eye.rotation.y = atan2(to.x, to.z)
		eye.rotation.x = -atan2(to.y, Vector2(to.x, to.z).length())
		# The reflection looks a fraction of a second behind.
		eye_mirror.rotation.y = lerp_angle(eye_mirror.rotation.y, eye.rotation.y + 0.25, clampf(delta * 0.8, 0.0, 1.0))
		eye_mirror.rotation.x = lerp_angle(eye_mirror.rotation.x, -eye.rotation.x, clampf(delta * 0.8, 0.0, 1.0))
	for i in falls.size():
		falls[i].emission_energy_multiplier = 1.2 + sin(t * 2.0 + i) * 0.25
	if keeper != null and not keeper_nodded and p.distance_to(keeper.global_position) < 9.0:
		keeper_nodded = true
		# A slow nod, before you have decided to cross the bridge. "Asleep" bows the head.
		keeper.set("asleep", true)
		get_tree().create_timer(1.3).timeout.connect(func() -> void:
			if is_instance_valid(keeper):
				keeper.set("asleep", false))
	for s in seers:
		_open_arms(s)


## The planet is a little closer every time you look back at it. It only moves while you
## aren't looking: after two seconds out of view it creeps in, so the next look finds it nearer.
func _tick_planet(delta: float, p: Vector3) -> void:
	if planet == null:
		return
	var cam := get_viewport().get_camera_3d()
	var seen := cam != null and cam.is_position_in_frustum(planet.global_position)
	if seen:
		planet_away = 0.0
		planet_creep = false
		return
	planet_away += delta
	if planet_away > 2.0 and not planet_creep:
		planet_creep = true
		planet_dist = maxf(300.0, planet_dist - 25.0)
	planet.global_position = Vector3(p.x * 0.3, 40.0, p.z - planet_dist)


var bolts: Array[Node3D] = []

## From Emmanuel's Thundertop recordings (IMG_49103, 49104, 49128): a second, standing
## ring of robed folk in many colours round the gathering, and violet lightning that
## flickers across the sky now and then, without a sound.
func _fold_dress() -> void:
	var hoods := [Color(0.98, 0.5, 0.16), Color(0.82, 0.4, 0.75), Color(0.45, 0.42, 0.9), Color(0.6, 0.8, 0.3), Color(0.98, 0.72, 0.2), Color(0.92, 0.88, 0.82)]
	robe_ring(Vector3(0, 0, -212.0), 12.5, 22, hoods, 0.0, 1.3)
	var bolt_m := glow(Color(0.78, 0.55, 1.0), 5.0)
	var r := RandomNumberGenerator.new()
	r.seed = 49128
	for b in 4:
		var bolt := Node3D.new()
		bolt.position = Vector3(r.randf_range(-160.0, 160.0), 70.0, -260.0 - r.randf_range(0.0, 120.0))
		add_child(bolt)
		var p := Vector3.ZERO
		for seg in 6:
			var q := p + Vector3(r.randf_range(-6.0, 6.0), -11.0, 0)
			var d := q - p
			mesh(box_mesh(Vector3(0.5, d.length(), 0.5)), bolt_m, (p + q) * 0.5, Vector3(0, 0, atan2(-d.x, d.y)), bolt, false)
			p = q
		bolt.visible = false
		bolts.append(bolt)
	_next_flash()


func _next_flash() -> void:
	get_tree().create_timer(rng.randf_range(5.0, 11.0)).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		var bolt: Node3D = bolts[rng.randi() % bolts.size()]
		bolt.visible = true
		get_tree().create_timer(0.08).timeout.connect(func() -> void:
			bolt.visible = false
			get_tree().create_timer(0.07).timeout.connect(func() -> void:
				bolt.visible = true
				get_tree().create_timer(0.12).timeout.connect(func() -> void:
					bolt.visible = false)))
		_next_flash())
