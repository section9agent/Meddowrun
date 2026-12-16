extends "res://scripts/level_base.gd"
## Level 4, Evapopark (it was Sundown Springs). A desert water park under a low sun that never quite sets.
## Outdoors, daylight, warm wind. You walk toward -z.
##
##   Desert    z   4 ..  -28   out of the frosted door; a path of pink tiles across the sand
##   Gate      z -28 ..  -36   blue tents, the EVAPOPARK sign, a turnstile
##   River     the lazy river, a loop channel round the island (x -30..30, z -40..-100)
##   Island    x -24..24, z -46..-94: rock spires, three slide towers, the dry pool with the seed,
##             and the snack terrace under orange parasols
##   Wave pool z -104 .. -140  the sun drops to the horizon and stops there
##   Mountain  z -146 ..       a tunnel lit by blue pool lights, then the dark slide down


const RIVER_OUT := Vector4(-30, 30, -40, -100)   # x0, x1, z0, z1 of the river's outer edge
const RIVER_IN := Vector4(-24, 24, -46, -94)     # the island

var sun_disc: MeshInstance3D = null
var sun_light: DirectionalLight3D = null
var gates: Array[Node3D] = []
var gate_water: Array[MeshInstance3D] = []
var pool_water: MeshInstance3D = null
var pool_full := false
var wave_water: MeshInstance3D = null
var wave_bar: MeshInstance3D = null
var hooded: Array[Node3D] = []
var hood_station := 0
var ghoulith: Node3D = null
var ghoulith_awake := false
var tunnel_lights: Array[OmniLight3D] = []
var swirl: MeshInstance3D = null
var heat_haze: Array[MeshInstance3D] = []
var hours_read := false

# Where the hooded visitors wait. Once you catch up and look away, they are at the next one.
const STATIONS := [
	Vector3(0, 0, -24.0),
	Vector3(-12.0, 0, -37.0),
	Vector3(8.0, 0, -52.0),
	Vector3(14.0, 0, -88.0),
	Vector3(-8.0, 0, -107.0),
	Vector3(4.0, 0, -143.0),
]


func _ready() -> void:
	rng.seed = 1980
	level_index = 4
	level_title = "Evapopark"
	start_pos = Vector3(0, 0.05, 1.5)
	start_yaw = 0.0
	start_zone = "desert"
	kill_y = -30.0
	intro_line = "Welcome to the Evapopark, where water once was. A reprieve after the rains, for my very best workers. Float, my darlings."
	_build_sky()
	_build_desert()
	_build_gate()
	_build_river()
	_build_island()
	_build_towers()
	_build_terrace()
	_build_wave_pool()
	_build_mountain()
	_build_figures()
	_fold_dress()
	_build_areas()


func on_begin() -> void:
	main.get("moon").visible = false
	super.on_begin()


func _sand() -> ShaderMaterial:
	return surf("ground", Color(0.93, 0.78, 0.6), Color(0.85, 0.62, 0.45), Color(0.8, 0.7, 0.55), 2.0, 0.95, 0.35)


func _build_sky() -> void:
	sky_dome(Vector3(0, -20, -80), 420.0, Color(0.48, 0.66, 0.92), Color(1.0, 0.78, 0.58), 0.0)
	# The sun you see sits low in the west-south. The light comes from the other side,
	# so every shadow leans toward the sun. Most people never notice.
	var sun_dir := Vector3(-0.55, 0.22, -1.0).normalized()
	sun_disc = mesh(sphere(22.0), mat(Color(1.0, 0.92, 0.7), 1.0, Color(1.0, 0.88, 0.6), 6.0), sun_dir * 360.0, Vector3.ZERO, null, false)
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.86, 0.68)
	sun_light.light_energy = 1.25
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 70.0
	sun_light.transform = Transform3D(Basis.looking_at(Vector3(sun_dir.x, -0.45, sun_dir.z).normalized(), Vector3.UP), Vector3.ZERO)
	add_child(sun_light)
	# Distant red mesas on the horizon.
	var mesa_m := mat(Color(0.82, 0.45, 0.35), 0.95)
	for i in 9:
		var a := -PI * 0.9 + i * 0.32 + rng.randf() * 0.1
		var r := 230.0 + rng.randf() * 60.0
		var h := 25.0 + rng.randf() * 35.0
		var m := mesh(cyl(18.0 + rng.randf() * 10.0, 26.0 + rng.randf() * 10.0, h, 10), mesa_m, Vector3(sin(a) * r, h / 2.0 - 4.0, -80.0 - cos(a) * r), Vector3.ZERO, null, false)
		m.scale = Vector3(1.6, 1, 1)


func _build_desert() -> void:
	# The frosted door you came out of, standing in a lone white wall.
	block(Vector3(8.0, 4.0, 0.6), Vector3(0, 2.0, 3.6), mat(Color(0.96, 0.95, 0.92), 0.8))
	mesh(box_mesh(Vector3(2.4, 3.0, 0.08)), mat(Color(1.0, 0.98, 0.92), 0.2, Color(1.0, 0.95, 0.85), 2.0), Vector3(0, 1.5, 3.25), Vector3.ZERO, null, false)
	inspect(Vector3(0, 1.4, 3.0), Vector3(2.4, 2.6, 0.6), "Look at the door", "The frosted door you came through. From this side it is warm to the touch and does not open.")
	# Sand everywhere, as one wide floor.
	slab(-200, 200, 30, RIVER_OUT.z, 0, _sand())
	slab(-200, RIVER_OUT.x, RIVER_OUT.z, RIVER_OUT.w, 0, _sand(), 1.0)
	slab(RIVER_OUT.y, 200, RIVER_OUT.z, RIVER_OUT.w, 0, _sand(), 1.0)
	slab(-200, 200, RIVER_OUT.w, -104.0, 0, _sand(), 1.0)
	slab(-200, -40, -146, -260, 0, _sand())
	slab(40, 200, -146, -260, 0, _sand())
	# The pink path to the gate.
	var pink_m := surf("tile", Color(0.96, 0.66, 0.68), Color(0.85, 0.5, 0.55), Color(0.98, 0.85, 0.82), 0.6, 0.6, 0.3)
	for i in 14:
		var z := 1.0 - i * 2.1
		var x := sin(i * 0.5) * 1.4
		mesh(box_mesh(Vector3(1.6, 0.04, 1.6)), pink_m, Vector3(x, 0.02, z), Vector3(0, 0.2 * sin(i), 0), null, false)
	# Shimmer: a few pale, slowly wobbling panes low over the sand ahead.
	var haze_m := mat(Color(1.0, 0.95, 0.9, 0.08), 0.0)
	haze_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 6:
		var pane := mesh(box_mesh(Vector3(40.0, 2.0, 0.02)), haze_m, Vector3(0, 1.0, -6.0 - i * 4.0), Vector3.ZERO, null, false)
		heat_haze.append(pane)
	# Cacti, for company and for bumping into.
	var cactus_m := mat(Color(0.35, 0.6, 0.4), 0.8)
	for p in [Vector3(-9, 0, -6), Vector3(11, 0, -14), Vector3(-15, 0, -22), Vector3(17, 0, -4), Vector3(-42, 0, -70), Vector3(44, 0, -60), Vector3(-36, 0, -118)]:
		var h := 2.0 + rng.randf() * 1.5
		mesh(capsule_mesh(0.3, h), cactus_m, p + Vector3(0, h / 2.0, 0))
		mesh(capsule_mesh(0.18, 1.0), cactus_m, p + Vector3(0.45, h * 0.6, 0), Vector3(0, 0, -0.3), null, false)
		round_solid(p, 0.35, h)
	visitor_card(Vector3(-1.2, 0.05, -2.0), 0.4, "Weighted with a pebble: \"I went out the door to see the sun. It has been setting for as long as I have been watching.\"")


func _build_gate() -> void:
	var tent_m := glazed_mat(Color(0.3, 0.55, 0.9))
	var stripe_m := glazed_mat(Color(0.95, 0.95, 0.98))
	for i in 7:
		var x := -15.0 + i * 5.0
		if absf(x) < 1.0:
			continue
		var tent := mesh(cyl(0.0, 2.4, 3.0, 6), tent_m if i % 2 == 0 else stripe_m, Vector3(x, 1.5, -32.0))
		tent.name = "Tent%d" % i
		round_solid(Vector3(x, 0, -32.0), 2.4 if absf(x) > 6.0 else 2.1, 3.0)
		mesh(cyl(0.04, 0.04, 1.0, 6), glazed_mat(Color(0.9, 0.85, 0.3)), Vector3(x, 3.4, -32.0), Vector3.ZERO, null, false)
	# The arch with the sign over the way in.
	for sx in [-2.4, 2.4]:
		pillar(Vector3(sx, 0, -32.0), 0.3, 5.0, tent_m)
	block(Vector3(6.0, 1.2, 0.4), Vector3(0, 5.4, -32.0), glazed_mat(Color(0.98, 0.6, 0.35)))
	label("EVAPOPARK", Vector3(0, 5.4, -31.75), Vector3.ZERO, 72, Color(1.0, 0.96, 0.85))
	label("EVAPOPARK", Vector3(0, 5.4, -32.25), Vector3(0, PI, 0), 72, Color(1.0, 0.96, 0.85))
	# Fences either side of the tents so the gate is the way in.
	var fence_m := glazed_mat(Color(0.95, 0.95, 0.98))
	railing(Vector3(-40, 0, -32.0), Vector3(-17.0, 0, -32.0), fence_m)
	railing(Vector3(17.0, 0, -32.0), Vector3(40, 0, -32.0), fence_m)
	railing(Vector3(-40, 0, -32.0), Vector3(-40, 0, -146.0), fence_m)
	railing(Vector3(40, 0, -32.0), Vector3(40, 0, -146.0), fence_m)
	# The turnstile: it clicks once for each of the visitors ahead of you, and once for you.
	mesh(cyl(0.12, 0.12, 1.0, 12), glazed_mat(Color(0.75, 0.75, 0.78)), Vector3(0.9, 0.5, -32.0), Vector3.ZERO, null, false)
	for k in 3:
		mesh(box_mesh(Vector3(0.7, 0.05, 0.05)), glazed_mat(Color(0.75, 0.75, 0.78)), Vector3(0.6, 0.9, -32.0), Vector3(0, TAU * k / 3.0, 0), null, false)
	trigger(Vector3(0, 1, -32.0), Vector3(4.0, 2.0, 1.2), func() -> void:
		for i in 4:
			get_tree().create_timer(0.35 * i).timeout.connect(func() -> void:
				if is_inside_tree():
					sfx.call("click")))
	sign_board("OPEN UNTIL THE WET RETURNS", Vector3(-5.5, 2.2, -31.6), 0.0, 3.6, 0.6, Color(0.98, 0.9, 0.7), Color(0.4, 0.25, 0.2), 40)


func _build_river() -> void:
	var bed_m := surf("tile", Color(0.35, 0.65, 0.85), Color(0.2, 0.45, 0.65), Color(0.75, 0.88, 0.95), 0.4)
	var edge_m := surf("tile", Color(0.95, 0.88, 0.8), Color(0.8, 0.6, 0.5), Color(0.9, 0.85, 0.8), 0.5)
	# The river bed under the whole loop; the island sits on top of it.
	slab(RIVER_OUT.x, RIVER_OUT.y, RIVER_OUT.z, RIVER_OUT.w, -0.8, bed_m)
	var river_c := Color(0.35, 0.72, 0.92)
	water_plane(Vector3(0, -0.2, -43.0), Vector2(60.0, 6.0), river_c)
	water_plane(Vector3(0, -0.2, -97.0), Vector2(60.0, 6.0), river_c)
	water_plane(Vector3(-27.0, -0.2, -70.0), Vector2(6.0, 48.0), river_c)
	water_plane(Vector3(27.0, -0.2, -70.0), Vector2(6.0, 48.0), river_c)
	# The current runs clockwise when seen from above: east along the north side, and so on.
	belt(Vector3(0, -0.3, -43.0), Vector3(60.0, 1.6, 6.0), Vector3(1.4, 0, 0))
	belt(Vector3(27.0, -0.3, -70.0), Vector3(6.0, 1.6, 48.0), Vector3(0, 0, -1.4))
	belt(Vector3(0, -0.3, -97.0), Vector3(60.0, 1.6, 6.0), Vector3(-1.4, 0, 0))
	belt(Vector3(-27.0, -0.3, -70.0), Vector3(6.0, 1.6, 48.0), Vector3(0, 0, 1.4))
	# Ways in and out of the river.
	for p in [[Vector3(-18.0, 0, -40.0), Vector3(-18.0, -0.8, -42.6)], [Vector3(18.0, -0.8, -97.4), Vector3(18.0, 0, -100.0)], [Vector3(-30.0, 0, -76.0), Vector3(-27.4, -0.8, -76.0)]]:
		stairs(p[0], p[1], 2.4, edge_m)
	# Arched bridges, high enough to float under.
	for z_pair in [[-37.6, -48.4], [-91.6, -102.4]]:
		var z0: float = z_pair[0]
		var z1: float = z_pair[1]
		ramp(Vector3(6.0, 0, z0), Vector3(6.0, 1.7, z0 - 2.4), 2.4, edge_m, 0.3)
		slab(4.8, 7.2, z0 - 2.4, z1 + 2.4, 1.7, edge_m, 0.3)
		ramp(Vector3(6.0, 1.7, z1 + 2.4), Vector3(6.0, 0, z1), 2.4, edge_m, 0.3)
		railing(Vector3(4.8, 1.7, z0 - 2.4), Vector3(4.8, 1.7, z1 + 2.4), edge_m, 0.9)
		railing(Vector3(7.2, 1.7, z0 - 2.4), Vector3(7.2, 1.7, z1 + 2.4), edge_m, 0.9)
	# A float ring drifting round with you.
	for i in 5:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.35
		torus.outer_radius = 0.62
		ring.mesh = torus
		ring.material_override = glazed_mat([Color(0.98, 0.5, 0.35), Color(0.98, 0.9, 0.4), Color(0.35, 0.8, 0.95)][i % 3])
		ring.position = Vector3(-20.0 + i * 9.0, -0.15, -43.0)
		ring.set_meta("loop", float(i) / 5.0)
		add_child(ring)
		flow_rings.append(ring)
	trigger(Vector3(0, -0.4, -43.0), Vector3(60, 1.2, 6), func() -> void:
		if not hours_read:
			hours_read = true
			main.call("announce", "The Evapopark is open until the wet returns. Meadow Run will soon be restored to its controlled condition. Thank you for floating with us.", 7.0))


var flow_rings: Array[MeshInstance3D] = []

func _river_point(k: float) -> Vector3:
	# A point on the middle of the loop, k from 0 to 1, going the way the current goes.
	var perim := 2.0 * (54.0 + 54.0)
	var d := fmod(k, 1.0) * perim
	if d < 54.0:
		return Vector3(-27.0 + d, -0.15, -43.0)
	d -= 54.0
	if d < 54.0:
		return Vector3(27.0, -0.15, -43.0 - d)
	d -= 54.0
	if d < 54.0:
		return Vector3(27.0 - d, -0.15, -97.0)
	d -= 54.0
	return Vector3(-27.0, -0.15, -97.0 + d)


func _build_island() -> void:
	var sand := _sand()
	var pool_m := surf("tile", Color(0.55, 0.82, 0.92), Color(0.3, 0.55, 0.7), Color(0.85, 0.92, 0.95), 0.3)
	# The island, with a square hole for the dry pool at x -5..5, z -55..-65.
	slab(RIVER_IN.x, RIVER_IN.y, RIVER_IN.z, -55.0, 0, sand, 1.4)
	slab(RIVER_IN.x, RIVER_IN.y, -65.0, RIVER_IN.w, 0, sand, 1.4)
	slab(RIVER_IN.x, -5.0, -55.0, -65.0, 0, sand, 1.4)
	slab(5.0, RIVER_IN.y, -55.0, -65.0, 0, sand, 1.4)
	slab(-5.0, 5.0, -55.0, -65.0, -1.2, pool_m)
	stairs(Vector3(3.6, 0, -55.0), Vector3(3.6, -1.2, -57.6), 1.4, pool_m)
	pool_water = water_plane(Vector3(0, -1.18, -60.0), Vector2(10.0, 10.0), Color(0.4, 0.8, 0.95))
	pool_water.visible = false
	seed_stand(Vector3(0, -1.2, -60.0), 0.0, true)
	inspect(Vector3(0, -0.6, -62.0), Vector3(8.0, 1.0, 4.0), "Look into the dry pool", "Dry as a dish. Sand has blown into the corners. Three slide chutes end above it, each with its gate shut.")
	# Red rock spires between the slides.
	var rock_m := surf("stone", Color(0.82, 0.42, 0.32), Color(0.6, 0.28, 0.22), Color(0.7, 0.4, 0.32), 2.5, 0.95, 0.6)
	var spires := [Vector3(-19, 0, -50), Vector3(-8, 0, -50), Vector3(9, 0, -76), Vector3(-15, 0, -72), Vector3(20, 0, -50), Vector3(-9, 0, -79), Vector3(10, 0, -91)]
	for i in spires.size():
		var p: Vector3 = spires[i]
		var h := 7.0 + rng.randf() * 9.0
		var r := 1.2 + rng.randf() * 0.8
		var sp := mesh(cyl(r * 0.35, r, h, 9), rock_m, p + Vector3(0, h / 2.0, 0))
		sp.rotation.y = rng.randf() * TAU
		mesh(cyl(r * 0.6, r * 0.35, 1.2, 9), rock_m, p + Vector3(0, h + 0.5, 0), Vector3(0, 0, 0.1), null, false)
		round_solid(p, r * 0.85, h)
	visitor_card(Vector3(-21.0, 0.05, -60.0), 1.0, "On a sun-bleached map of the park: \"Three gates up three towers. Water won't reach the pool unless all three are open.\"")


func _build_towers() -> void:
	var wood := surf("wood", Color(0.92, 0.85, 0.72), Color(0.6, 0.48, 0.35), Color(0.4, 0.3, 0.2), 0.5)
	var rail_m := glazed_mat(Color(0.98, 0.98, 0.98))
	var post_m := glazed_mat(Color(0.95, 0.55, 0.3))
	var slide_ms := [glazed_mat(Color(1.0, 0.5, 0.18)), glazed_mat(Color(0.74, 0.62, 0.94)), glazed_mat(Color(0.3, 0.5, 0.98))]
	# [platform x0, x1, z0, z1, height, stair from, stair to, slide from, slide to]
	var towers := [
		[-16.0, -12.0, -58.0, -62.0, 4.0, Vector3(-14.0, 0, -50.8), Vector3(-14.0, 4.0, -57.9), Vector3(-12.0, 4.0, -60.0), Vector3(-5.2, 0.05, -60.0)],
		[17.0, 23.4, -58.0, -62.0, 6.0, Vector3(22.5, 0, -72.0), Vector3(22.5, 6.0, -62.1), Vector3(17.0, 6.0, -60.0), Vector3(5.2, 0.05, -60.0)],
		[-2.0, 2.0, -86.0, -90.0, 10.0, Vector3(-20.0, 0, -88.0), Vector3(-2.1, 10.0, -88.0), Vector3(0.0, 10.0, -86.0), Vector3(0.0, 0.05, -65.2)],
	]
	for i in towers.size():
		var tw: Array = towers[i]
		var x0: float = tw[0]
		var x1: float = tw[1]
		var z0: float = tw[2]
		var z1: float = tw[3]
		var h: float = tw[4]
		slab(x0, x1, z0, z1, h, wood, 0.3)
		for px in [x0 + 0.2, x1 - 0.2]:
			for pz in [z0 - 0.2, z1 + 0.2]:
				mesh(cyl(0.14, 0.14, h, 8), post_m, Vector3(px, h / 2.0, pz), Vector3.ZERO, null, false)
		stairs(tw[5], tw[6], 1.6, wood)
		var a: Vector3 = tw[7]
		var b: Vector3 = tw[8]
		var dir := (b - a)
		dir.y = 0.0
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		ramp(a, b, 1.4, slide_ms[i], 0.25)
		ramp(a + side * 0.75 + Vector3(0, 0.4, 0), b + side * 0.75 + Vector3(0, 0.4, 0), 0.1, slide_ms[i], 0.7)
		ramp(a - side * 0.75 + Vector3(0, 0.4, 0), b - side * 0.75 + Vector3(0, 0.4, 0), 0.1, slide_ms[i], 0.7)
		var mid := (a + b) / 2.0
		_slide_belt(a, b, dir * 3.8)
		# Running water on the chute, shown once its gate is open.
		var water_strip := mesh(box_mesh(Vector3(1.0, 0.02, (b - a).length())), mat(Color(0.6, 0.9, 1.0, 0.6), 0.05, Color(0.5, 0.85, 1.0), 0.6), mid + Vector3(0, 0.03, 0), Vector3(-atan2(b.y - a.y, Vector2(b.x - a.x, b.z - a.z).length()), atan2(dir.x, dir.z), 0), null, false)
		(water_strip.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water_strip.visible = false
		gate_water.append(water_strip)
		# Railings round the platform, leaving the stair and the chute open.
		var cx := (x0 + x1) / 2.0
		var cz := (z0 + z1) / 2.0
		if i == 0:
			railing(Vector3(x0, h, z1), Vector3(x1, h, z1), rail_m)
			railing(Vector3(x0, h, z0), Vector3(x0, h, z1), rail_m)
		elif i == 1:
			railing(Vector3(x0, h, z0), Vector3(x1, h, z0), rail_m)
			railing(Vector3(x1, h, z0), Vector3(x1, h, z1), rail_m)
		else:
			railing(Vector3(x1, h, z0), Vector3(x1, h, z1), rail_m)
			railing(Vector3(x0, h, z1), Vector3(x1, h, z1), rail_m)
		# The gate lever at the top of the chute.
		var lever_pos := Vector3(cx, h + 1.0, cz) + (Vector3(0, 0, -1.2) if i != 2 else Vector3(1.4, 0, 0))
		var d := dial(lever_pos, 0.0 if i != 2 else -PI / 2.0, 2, ["SHUT", "OPEN"], "Work the slide gate", func(v: int) -> void: _gate_changed(i, v))
		gates.append(d)
		sign_board("TOWER %d" % (i + 1), Vector3(cx, h + 2.4, cz), 0.0, 1.6, 0.4, Color(0.95, 0.55, 0.3), Color(1, 1, 1), 30)
	seat(Vector3(0, 10.05, -89.2), PI, "From up here you can see the whole park, and past it, the desert going on and on with nothing in it at all.")
	inspect(Vector3(0, 11.0, -87.0), Vector3(3.0, 1.0, 2.0), "Look out", "The whole park, blue and pink and red. Past the fence the desert goes on to the mesas, and the mesas never get any closer.")


## A belt along a slope, cut into short boxes so it only pushes you on the slide itself.
func _slide_belt(a: Vector3, b: Vector3, push: Vector3, pieces := 5) -> void:
	for k in pieces:
		var p0 := a.lerp(b, float(k) / pieces)
		var p1 := a.lerp(b, float(k + 1) / pieces)
		var span := (p1 - p0).abs()
		belt((p0 + p1) / 2.0 + Vector3(0, 0.6, 0), Vector3(maxf(span.x, 1.4), span.y + 1.4, maxf(span.z, 1.4)), push)


func _gate_changed(i: int, v: int) -> void:
	gate_water[i].visible = v == 1
	if v == 1:
		note("The gate lifts. Water comes down the chute, glittering, and pours toward the dry pool.", 5.0)
	if pool_full:
		return
	for g in gates:
		if int(g.get_meta("value")) != 1:
			return
	pool_full = true
	pool_water.visible = true
	sfx.call("rumble")
	var tw := create_tween()
	tw.tween_property(pool_water, "position:y", -0.15, 10.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		reveal_seed()
		main.call("announce", "The plunge pool is now open. Please enter feet first.", 5.0))


func _build_terrace() -> void:
	# The snack terrace, south-east on the island: orange parasols, trays, a soft-serve machine still turning.
	var deck := surf("tile", Color(0.98, 0.9, 0.8), Color(0.95, 0.6, 0.45), Color(0.95, 0.88, 0.82), 0.5)
	slab(12.0, 21.4, -66.0, -84.0, 0.05, deck, 0.1)
	var para_m := glazed_mat(Color(0.98, 0.55, 0.25))
	var spots := [Vector3(14.5, 0, -69.0), Vector3(19.5, 0, -69.0), Vector3(14.5, 0, -75.0), Vector3(19.5, 0, -75.0), Vector3(17.0, 0, -81.5)]
	for p in spots:
		mesh(cyl(0.05, 0.05, 2.6, 8), glazed_mat(Color(0.95, 0.95, 0.95)), p + Vector3(0, 1.3, 0), Vector3.ZERO, null, false)
		mesh(cyl(0.0, 1.8, 0.6, 12), para_m, p + Vector3(0, 2.7, 0))
		mesh(cyl(0.6, 0.6, 0.05, 16), glazed_mat(Color(0.98, 0.98, 0.95)), p + Vector3(0, 0.75, 0))
		round_solid(p, 0.62, 0.8)
		mesh(box_mesh(Vector3(0.4, 0.03, 0.3)), glazed_mat(Color(0.35, 0.7, 0.9)), p + Vector3(0.1, 0.79, 0), Vector3(0, rng.randf(), 0), null, false)
	seat(Vector3(17.0, 0.5, -82.6), 0.0, "Rest in the shade. The shade is free.")
	block(Vector3(1.2, 0.45, 0.5), Vector3(17.0, 0.27, -82.6), glazed_mat(Color(0.98, 0.9, 0.5)))
	# The soft-serve machine.
	block(Vector3(1.2, 1.6, 0.9), Vector3(20.2, 0.85, -77.5), glazed_mat(Color(0.98, 0.75, 0.8)))
	swirl = mesh(cyl(0.0, 0.22, 0.5, 12), mat(Color(1.0, 0.98, 0.94), 0.5), Vector3(19.6, 1.2, -77.5))
	inspect(Vector3(19.6, 1.2, -77.5), Vector3(0.8, 1.0, 0.8), "Look at the soft-serve", "The machine is still turning out a swirl, very slowly, into a cone nobody is holding. It has been doing this for a long time and has not filled the cone.")
	visitor_card(Vector3(14.6, 0.82, -75.1), 0.6, "On a paper napkin: \"My shadow went the other way from everyone else's. I asked the lifeguard. She said mine is right.\"")


func _build_wave_pool() -> void:
	var beach_m := surf("ground", Color(0.95, 0.86, 0.72), Color(0.9, 0.75, 0.6), Color(0.9, 0.8, 0.7), 1.5, 0.95, 0.3)
	var pool_m := surf("tile", Color(0.35, 0.65, 0.85), Color(0.2, 0.45, 0.65), Color(0.75, 0.88, 0.95), 0.5)
	# The beach slopes gently into the pool; the deep end is a tiled wall.
	ramp(Vector3(0, 0, -104.0), Vector3(0, -1.6, -124.0), 40.0, beach_m, 1.0)
	slab(-20.0, 20.0, -124.0, -140.0, -1.6, pool_m)
	slab(-200.0, -20.0, -104.0, -146.0, 0, _sand(), 1.0)
	slab(20.0, 200.0, -104.0, -146.0, 0, _sand(), 1.0)
	slab(-20.0, 20.0, -140.0, -146.0, 0, _sand(), 2.0)
	wave_water = water_plane(Vector3(0, -0.4, -125.0), Vector2(40.0, 40.0), Color(0.35, 0.72, 0.95))
	wave_bar = mesh(box_mesh(Vector3(40.0, 0.25, 1.2)), mat(Color(0.85, 0.95, 1.0, 0.7), 0.1), Vector3(0, -0.3, -140.0), Vector3.ZERO, null, false)
	(wave_bar.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for x in [-14.0, -7.0, 7.0, 14.0]:
		block(Vector3(0.8, 0.3, 2.0), Vector3(x, 0.15, -106.0), glazed_mat(Color(0.98, 0.9, 0.7) if x < 0 else Color(0.98, 0.55, 0.45)))
	seat(Vector3(-7.0, 0.3, -106.0), PI, "The waves come in once a minute. You can set your watch by them. You can set yourself by them.")
	sign_board("WAVE POOL · WAVES EVERY MINUTE", Vector3(-12.0, 2.4, -103.6), PI, 5.0, 0.6, Color(0.35, 0.65, 0.9), Color(1, 1, 1), 40)
	pillar(Vector3(-12.0, 0, -103.6), 0.08, 2.1, glazed_mat(Color(0.95, 0.95, 0.95)), 8)


func _build_mountain() -> void:
	var rock_m := surf("stone", Color(0.78, 0.4, 0.3), Color(0.55, 0.26, 0.2), Color(0.65, 0.38, 0.3), 3.0, 0.95, 0.6)
	var tile_m := surf("tile", Color(0.25, 0.35, 0.5), Color(0.15, 0.2, 0.3), Color(0.4, 0.5, 0.6), 0.3)
	# The mountain: a great red bulk with a tunnel mouth in its face.
	block(Vector3(37.7, 40.0, 70.0), Vector3(-21.15, 20.0, -181.0), rock_m)
	block(Vector3(37.7, 40.0, 70.0), Vector3(21.15, 20.0, -181.0), rock_m)
	block(Vector3(8.0, 36.0, 70.0), Vector3(0, 22.0, -181.0), rock_m)
	var peak := mesh(cyl(4.0, 50.0, 60.0, 10), rock_m, Vector3(0, 30.0, -200.0), Vector3.ZERO, null, false)
	peak.rotation.y = 0.3
	# The tunnel: 4 m wide, z -146..-180, then the dark slide drops away.
	slab(-2.0, 2.0, -146.0, -182.0, 0.0, tile_m)
	block(Vector3(4.0, 0.4, 36.0), Vector3(0, 3.8, -164.0), tile_m)
	for sx in [-2.15, 2.15]:
		block(Vector3(0.3, 4.0, 36.0), Vector3(sx, 2.0, -164.0), tile_m)
	for i in 8:
		var z := -150.0 - i * 4.2
		for sx in [-1.7, 1.7]:
			mesh(cyl(0.12, 0.12, 0.04, 12), glow(Color(0.35, 0.75, 1.0), 2.5), Vector3(sx, 0.03, z), Vector3.ZERO, null, false)
		if i % 2 == 0:
			var l := omni(Vector3(0, 0.6, z), Color(0.35, 0.7, 1.0), 0.3, 6.0)
			tunnel_lights.append(l)
	sign_board("TO THE OFFICES · BY SLIDE", Vector3(0, 3.0, -180.5), 0.0, 3.6, 0.5, Color(0.2, 0.3, 0.5), Color(0.75, 0.9, 1.0), 34)
	# The dark slide: a long tube down through the rock. At its bottom, the next wing.
	var slide_m := glazed_mat(Color(0.2, 0.3, 0.45))
	ramp(Vector3(0, 0, -182.0), Vector3(0, -14.0, -212.0), 2.0, slide_m, 0.3)
	for sx in [-1.1, 1.1]:
		ramp(Vector3(sx, 1.2, -182.0), Vector3(sx, -12.8, -212.0), 0.15, slide_m, 2.4)
	ramp(Vector3(0, 3.0, -182.0), Vector3(0, -11.0, -212.0), 2.4, slide_m, 0.3)
	_slide_belt(Vector3(0, 0, -182.0), Vector3(0, -14.0, -212.0), Vector3(0, 0, -5.0), 6)
	exit_at(Vector3(0, -12.0, -207.0), Vector3(2.4, 3.0, 2.0), "Meridian Conclave is now in session. Please mind the gap between the slide and the floor.", true)
	slab(-2.0, 2.0, -212.0, -240.0, -14.0, slide_m)


func _build_figures() -> void:
	# The hooded visitors walk in single file and are always one place ahead of you.
	for i in 3:
		var h := figure("hooded_visitor", STATIONS[0] + Vector3(-1.2 + i * 1.2, 0.05, -0.6 * i), PI, "stand")
		hooded.append(h)
	talker(hooded[0], "A hooded visitor", [
		"Emerge. We bathe in water that chose its own path.",
		"We will see you at the next pool.",
		"You are always just behind us. Don't worry. That is the right place to be.",
		"We were promised permanence. We were given a park. It is a very nice park.",
	], "tall")
	var guard := figure("lifeguard", Vector3(-12.0, 0, -38.5), PI, "pace", {"roam": 4.0, "walk_speed": 0.5})
	talker(guard, "The lifeguard", [
		"Float with the current. Never against it. It has been going this way for a very long time.",
		"Your shadow? Yours is right. It's the sun that's wrong today.",
	], "clerk")
	var vendor := figure("snack_vendor", Vector3(16.5, 0.05, -72.0), PI, "wander", {"roam": 3.0, "walk_speed": 0.45})
	talker(vendor, "The snack vendor", [
		"Soft-serve? It's nearly ready. It has been nearly ready for as long as I can remember.",
		"Sit under the last parasol. It's the coolest place in the park.",
	], "hostess")
	var kid := figure("sun_child", Vector3(-10.0, 0, -110.0), PI, "wander", {"roam": 5.0, "walk_speed": 0.7})
	talker(kid, "A child with a float", [
		"Watch. Here comes the wave. Here it comes. Now.",
		"I've been waiting for the sun to go down so I can go home. It won't.",
	], "child")
	# The Ghoulith sleeps by the tunnel mouth until a seed's light looks at it.
	ghoulith = figure("ghoulith", Vector3(-4.5, 0, -142.0), PI, "kneel")
	talker(ghoulith, "The sleeping Ghoulith", [
		"It does not wake. It breathes very slowly, like the waves.",
	], "tall", "Look")


func _build_areas() -> void:
	var sand := ["sand", 2.0, 0.02]
	var water := ["water", 1.5, 0.04]
	area("desert", Vector3(0, 10, -60), Vector3(400, 60, 400), Color(1.0, 0.86, 0.7), 0.0022, Color(0.92, 0.78, 0.66), 0.0, sand)
	var river_line := "Please float with the current. The current knows where you are going."
	for box in [[Vector3(0, -0.5, -43), Vector3(60, 1.2, 6)], [Vector3(0, -0.5, -97), Vector3(60, 1.2, 6)], [Vector3(-27, -0.5, -70), Vector3(6, 1.2, 48)], [Vector3(27, -0.5, -70), Vector3(6, 1.2, 48)]]:
		area("river", box[0], box[1], Color(0.95, 0.86, 0.75), 0.0022, Color(0.85, 0.8, 0.76), 0.0, water, river_line)
	area("slides", Vector3(0, 6, -70), Vector3(48, 14, 48), Color(1.0, 0.84, 0.7), 0.0022, Color(0.92, 0.78, 0.66), 0.0, sand, "The slide towers are open. Please climb at your own pace.")
	area("wavepool", Vector3(0, 4, -124), Vector3(80, 12, 40), Color(1.0, 0.7, 0.55), 0.003, Color(0.85, 0.62, 0.55), 0.0, sand, "The sun is setting over the wave pool. Please take your time.")
	area("wavepool", Vector3(0, -0.8, -130), Vector3(40, 1.6, 26), Color(1.0, 0.7, 0.55), 0.003, Color(0.85, 0.62, 0.55), 0.0, water)
	area("mountain", Vector3(0, 0, -180), Vector3(8, 40, 70), Color(0.25, 0.4, 0.6), 0.012, Color(0.25, 0.3, 0.42), 0.02, ["tile", 0.5, 0.35], "Mind your head in the tunnel. The way to the offices is downhill from here.")


func _tick(delta: float) -> void:
	var p := player.global_position
	# The sun sinks as you near the wave pool, then stops on the horizon.
	var sink := clampf((-p.z - 60.0) / 60.0, 0.0, 1.0)
	var elev := lerpf(0.22, 0.02, sink)
	var sun_dir := Vector3(-0.55, elev, -1.0).normalized()
	sun_disc.position = sun_dir * 360.0
	sun_light.light_color = Color(1.0, 0.86, 0.68).lerp(Color(1.0, 0.55, 0.4), sink)
	sun_light.light_energy = lerpf(1.25, 0.8, sink)
	# The river's rings go round and round.
	for ring in flow_rings:
		var k: float = ring.get_meta("loop")
		k = fmod(k + delta * 1.4 / 216.0, 1.0)
		ring.set_meta("loop", k)
		ring.position = _river_point(k)
		ring.rotation.y += delta * 0.2
	if swirl != null:
		swirl.rotation.y += delta * 0.6
	for i in heat_haze.size():
		heat_haze[i].position.y = 1.0 + sin(t * 0.7 + i) * 0.3
		heat_haze[i].visible = p.z > -34.0
	# Waves: once a minute, perfectly even.
	var phase := fmod(t, 60.0)
	if wave_bar != null:
		if phase < 12.0:
			wave_bar.position.z = lerpf(-140.0, -108.0, phase / 12.0)
			wave_bar.position.y = -0.3 + sin(phase / 12.0 * PI) * 0.35
			wave_water.position.y = -0.4 + sin(phase / 12.0 * PI) * 0.25
		else:
			wave_bar.position.z = -140.0
			wave_water.position.y = -0.4
	_tick_hooded(p)
	_tick_ghoulith(p)


func _tick_hooded(p: Vector3) -> void:
	if hood_station >= STATIONS.size() - 1:
		return
	var here: Vector3 = STATIONS[hood_station]
	if Vector2(p.x - here.x, p.z - here.z).length() > 10.0:
		return
	var spot: Vector3 = STATIONS[hood_station + 1]
	# They only move when you can't see where they're going, or where they are.
	if player.call("is_point_visible", spot + Vector3(0, 1.4, 0)):
		return
	for h in hooded:
		if player.call("is_point_visible", h.global_position + Vector3(0, 1.4, 0)):
			return
	hood_station += 1
	for i in hooded.size():
		var h: Node3D = hooded[i]
		h.global_position = spot + Vector3(-1.2 + i * 1.2, 0.05, -0.6 * i)
		h.set("home", h.global_position)


func _tick_ghoulith(p: Vector3) -> void:
	if ghoulith_awake or not bool(main.call("has_seed", level_index)):
		return
	if p.z > -120.0:
		return
	ghoulith_awake = true
	ghoulith.set("behavior", "route")
	ghoulith.set("waypoints", wps([Vector3(-1.6, 0, -146.5)]))
	main.call("show_line", "The glow in your star seed falls on the Ghoulith. It wakes, very slowly, and walks to the tunnel to show you the way.", 6.0)
	for l in tunnel_lights:
		var tw := create_tween()
		tw.tween_property(l, "light_energy", 1.2, 4.0)


# ------------------------------------------------------- the Fold's Evapopark, from his clips

## Pieces matched to stills of Emmanuel's Evapopark recordings (IMG_49080, 49124, 49127
## and the pools in 49129): the arrow sign on its blue post, the salmon walk with round
## sunken blue pools, cone cypresses at the mountain foot, the orange sun with white
## rays, orange robes on a green islet, black-hooded bathers standing in the water,
## the purple figure with the wide orange hat, a head in the sand, the tar sphere on
## its yellow vat, orange globe towers, and pink clouds.
func _fold_dress() -> void:
	# The EVAPOPARK sign: an orange arrow board on a blue post, out in the sand.
	var post_m := glazed_mat(Color(0.25, 0.42, 0.9))
	var board_m := glazed_mat(Color(1.0, 0.5, 0.16))
	var sp := Vector3(5.5, 0, -12.0)
	pillar(sp, 0.16, 4.2, post_m, 12)
	mesh(box_mesh(Vector3(3.6, 0.9, 0.16)), board_m, sp + Vector3(-0.6, 3.6, 0), Vector3.ZERO, null, false)
	mesh(cyl(0.0, 0.75, 0.16, 3), board_m, sp + Vector3(-2.75, 3.6, 0), Vector3(PI / 2.0, 0, PI / 2.0), null, false)
	label("EVAPOPARK", sp + Vector3(-0.6, 3.6, 0.1), Vector3.ZERO, 64, Color(1.0, 0.97, 0.9))
	label("EVAPOPARK", sp + Vector3(-0.6, 3.6, -0.1), Vector3(0, PI, 0), 64, Color(1.0, 0.97, 0.9))
	inspect(sp + Vector3(0, 1.5, 0.4), Vector3(1.0, 3.0, 1.0), "Look at the sign", "An orange arrow on a blue post, pointing on toward the gate. Someone has polished it very recently. There is nobody out here to have done it.")
	# The salmon walk with round sunken pools, down the west side to the tunnel.
	var walk_m := surf("tile", Color(0.94, 0.6, 0.52), Color(0.85, 0.5, 0.45), Color(0.98, 0.78, 0.72), 1.2, 0.6, 0.2)
	mesh(box_mesh(Vector3(3.2, 0.06, 42.0)), walk_m, Vector3(-24.0, 0.03, -125.0), Vector3.ZERO, null, false)
	mesh(box_mesh(Vector3(22.0, 0.06, 3.2)), walk_m, Vector3(-13.0, 0.03, -144.4), Vector3.ZERO, null, false)
	var sunk_m := mat(Color(0.25, 0.45, 0.98), 0.08, Color(0.25, 0.45, 1.0), 0.55)
	var rim_m := glazed_mat(Color(0.98, 0.9, 0.86))
	for z in [-108.0, -116.0, -124.0, -132.0, -140.0]:
		for x in [-28.2, -19.8]:
			mesh(cyl(1.5, 1.5, 0.05, 32), rim_m, Vector3(x, 0.03, z), Vector3.ZERO, null, false)
			mesh(cyl(1.3, 1.3, 0.06, 32), sunk_m, Vector3(x, 0.04, z), Vector3.ZERO, null, false)
	# Cone cypresses at the foot of the mountain, either side of the tunnel.
	for x in [-18.0, -14.5, -11.0, -7.5, -4.6, 4.6, 7.5, 11.0, 14.5, 18.0]:
		cypress(Vector3(x, 0, -145.0 + absf(x) * 0.02), 5.5 + absf(sin(x)) * 2.5)
	# The orange sun with white rays, painted on the mountain face over the tunnel.
	ray_sun(Vector3(0, 21.0, -145.8), 0.0, 4.5)
	# Orange globe towers by the red mountain.
	for x in [-30.0, -36.0, 30.0, 36.0]:
		globe_lamp(Vector3(x, 0, -143.0), 9.0, false)
	# A green islet in the wave pool with orange robes standing on it, and black-hooded
	# bathers further out, standing in the water up to their waists.
	mesh(cyl(2.6, 3.0, 1.6, 24), mat(Color(0.35, 0.62, 0.32), 0.9), Vector3(12.0, -1.0, -131.0), Vector3.ZERO, null, false)
	robe_ring(Vector3(12.0, -0.2, -131.0), 1.5, 5, [Color(0.98, 0.5, 0.16)])
	for p in [Vector3(-11.0, -1.3, -133.0), Vector3(-8.0, -1.3, -136.0), Vector3(-14.0, -1.3, -137.0)]:
		robe_row(p, Vector3.RIGHT, 1, 0.3, [Color(0.04, 0.03, 0.05)], false)
	# The purple figure with the wide orange hat and the cone crown, by the terrace.
	var herald := Node3D.new()
	herald.position = Vector3(-20.0, 0, -70.0)
	herald.rotation.y = PI / 2.0
	add_child(herald)
	var purple := mat(Color(0.5, 0.24, 0.62), 0.9)
	mesh(cyl(0.16, 0.5, 1.7, 20), purple, Vector3(0, 0.85, 0), Vector3.ZERO, herald)
	mesh(sphere(0.17), glazed_mat(Color(0.62, 0.58, 0.9)), Vector3(0, 1.85, 0), Vector3.ZERO, herald).scale = Vector3(0.9, 1.15, 0.95)
	mesh(cyl(0.95, 0.95, 0.05, 32), glazed_mat(Color(1.0, 0.52, 0.18)), Vector3(0, 2.0, 0), Vector3.ZERO, herald)
	mesh(cyl(0.0, 0.3, 0.9, 16), purple, Vector3(0, 2.48, 0), Vector3.ZERO, herald)
	round_solid(herald.position, 0.5, 2.0)
	inspect(herald.position + Vector3(0, 1.4, 0), Vector3(1.4, 2.4, 1.4), "Look at the figure in the hat", "A tall shape in purple under a wide orange hat with a purple cone on top. It is watching the slides with great approval. When the water runs, it nods, very slightly.")
	# A bald lavender head buried to the chin in the sand, eyes closed, smiling.
	var hp := Vector3(-13.0, 0, -18.0)
	mesh(sphere(0.55), glazed_mat(Color(0.62, 0.58, 0.88)), hp + Vector3(0, 0.25, 0), Vector3.ZERO).scale = Vector3(0.9, 1.15, 1.0)
	for ex in [-0.18, 0.18]:
		mesh(box_mesh(Vector3(0.16, 0.03, 0.04)), mat(Color(0.1, 0.08, 0.14), 0.5), hp + Vector3(ex, 0.38, 0.5), Vector3.ZERO, null, false)
	round_solid(hp, 0.5, 0.9)
	inspect(hp + Vector3(0, 0.4, 0.6), Vector3(1.2, 1.0, 1.0), "Look at the head in the sand", "A bald lavender head, buried up to the chin, eyes closed, smiling a little. The sand round it is raked into neat rings. It seems perfectly comfortable.")
	# The black tar sphere, oozing slowly down over a yellow vat.
	var vp := Vector3(33.0, 0, -118.0)
	mesh(cyl(1.3, 1.2, 1.6, 28), glazed_mat(Color(1.0, 0.82, 0.18)), vp + Vector3(0, 0.8, 0), Vector3.ZERO)
	var tar := mat(Color(0.02, 0.02, 0.03), 0.08, Color.BLACK, 0.0, 0.3)
	mesh(sphere(1.2), tar, vp + Vector3(0, 2.4, 0), Vector3.ZERO, null, false)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		mesh(capsule_mesh(0.16, 1.0 + 0.3 * sin(i * 2.0)), tar, vp + Vector3(cos(a) * 1.15, 1.6, sin(a) * 1.15), Vector3.ZERO, null, false)
	round_solid(vp, 1.3, 3.6)
	inspect(vp + Vector3(0, 1.4, 1.6), Vector3(2.4, 2.4, 1.0), "Look at the black sphere", "A ball of something black and glossy sits on a yellow vat and runs slowly down its sides. It never gets any smaller. It smells of hot roads.")
	# Pink clouds low in the sky.
	pink_clouds(Vector3(0, 70.0, -230.0), 160.0, 7)
