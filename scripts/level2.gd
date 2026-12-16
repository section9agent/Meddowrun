extends "res://scripts/level_base.gd"
## Level 2, Skye Mall (the old Concourse). A shopping hall above the clouds, three storeys high.
## You walk toward -z.
##
##   Arrival    z   4 ..  -4   a small landing hall at the foot of the escalators (y 0)
##   Escalator  z  -4 .. -44   two long escalators up to the top floor (y 0 to 12)
##   Atrium     z -44 .. -96   three floors (y 0, 6, 12) round an open well, x -7..7
##              Top floor:    travel agency (west), record hall (east), the bridge
##              Middle floor: arcade vault (east), lost property (west), a barer bridge
##              Ground floor: the food court and the lounge seat, a crossing with nothing on it
##   Vault      x 18 .. 44    the arcade mezzanine (y 6) and its slide down to the vault floor
##   Platform   z -96 ..-118  the monorail platform, its board and its three switches


const FLOORS := [0.0, 6.0, 12.0]
const WELL_X := 7.0
const EDGE_X := 18.0
const NORTH_Z := -44.0
const SOUTH_Z := -96.0
const BRIDGE_Z := -70.0

# The switch puzzle: each switch names a place and wants that place's colour.
const SWITCH_COLOURS := ["ROSE", "TEAL", "GOLD", "LILAC"]
const SWITCH_ANSWER := [1, 0, 2]   # record hall teal, agency rose, vault gold

var board_label: Label3D = null
var board_sub: Label3D = null
var countdown := 75.0
var train: Node3D = null
var train_state := "away"          # away, coming, docked, going, ride
var train_x := -160.0
var train_timer := 0.0
var train_floor: StaticBody3D = null
var ride_strip: StaticBody3D = null
var ride_speed := 0.0
var switches: Array[Node3D] = []
var route_set := false
var arrival_text := ""
var murmur: Node = null
var steam_puffs: Array[MeshInstance3D] = []
var platform_lip: StaticBody3D = null
const TRACK_Z := -113.7


# ================================================================== build

func _ready() -> void:
	rng.seed = 1978
	level_index = 2
	level_title = "Skye Mall"
	start_pos = Vector3(0, 0.05, 2.5)
	start_yaw = 0.0
	start_zone = "escalator"
	kill_y = -10.0
	intro_line = "Welcome to Skye Mall, high above the clouds. You have all worked so hard. Tonight is your reward. Shop slowly, my darlings."
	var now := Time.get_time_dict_from_system()
	arrival_text = "%d:%02d" % [int(now["hour"]) % 12 if int(now["hour"]) % 12 != 0 else 12, int(now["minute"])]
	_build_arrival()
	_build_escalators()
	_build_atrium()
	_build_agency()
	_build_records()
	_build_middle_floor()
	_build_vault()
	_build_ground()
	_build_platform()
	_build_figures()
	_fold_dress()
	_build_areas()


func _build_arrival() -> void:
	var floor_m := surf("terrazzo", Color(0.86, 0.8, 0.74), Color(0.55, 0.42, 0.5), Color(0.75, 0.72, 0.7), 1.2)
	var wall_m := surf("plaster", Color(0.93, 0.78, 0.72))
	var ceil_m := mat(Color(0.95, 0.88, 0.82), 0.9)
	box_room(Vector3(0, 0, 0), Vector3(10, 6, 8), floor_m, wall_m, ceil_m, {"n": [[5.0, 8.0, 6.0]]})
	sign_board("SKYE MALL · ABOVE THE CLOUDS", Vector3(0, 4.6, 3.8), PI, 6.0, 0.8, Color(0.25, 0.55, 0.6), Color(1.0, 0.95, 0.85), 56)
	omni(Vector3(0, 4.5, 0), Color(1.0, 0.86, 0.75), 1.2, 9.0)
	# A rubber plant and a bench to say this was once a place people waited.
	block(Vector3(2.2, 0.45, 0.6), Vector3(-3.4, 0.225, 2.6), glazed_mat(Color(0.9, 0.55, 0.35)))
	seat(Vector3(-3.4, 0.45, 2.6), PI)
	var pot := pillar(Vector3(3.6, 0, 2.8), 0.35, 0.6, glazed_mat(Color(0.95, 0.85, 0.7)))
	pot.name = "Pot"
	for i in 5:
		var a := TAU * i / 5.0
		mesh(sphere(0.32, 0.9), mat(Color(0.25, 0.5, 0.35), 0.6), Vector3(3.6 + cos(a) * 0.2, 1.1 + 0.1 * i, 2.8 + sin(a) * 0.2), Vector3(0.3, a, 0.2))
	visitor_card(Vector3(-3.0, 0.47, 2.5), 0.3, "In a neat, slanting hand: \"Took the stairs once. They came out at the bottom again. Ride, don't climb.\"")


func _build_escalators() -> void:
	var wall_m := surf("tile", Color(0.55, 0.72, 0.78), Color(0.3, 0.4, 0.5), Color(0.8, 0.85, 0.86), 0.4)
	var step_m := surf("metal", Color(0.7, 0.7, 0.72), Color(0.3, 0.3, 0.32), Color.BLACK, 0.35, 0.35)
	var rail_m := glazed_mat(Color(0.12, 0.1, 0.12))
	# The tube: tall tiled walls, a high ceiling, and a wall over the hall's door.
	wall_line(Vector3(-4, 0, -4), Vector3(-4, 0, NORTH_Z), 18.0, wall_m)
	wall_line(Vector3(4, 0, -4), Vector3(4, 0, NORTH_Z), 18.0, wall_m)
	wall_line(Vector3(-4, 6, -4), Vector3(4, 6, -4), 12.0, wall_m)
	block(Vector3(8.6, 0.3, 40.0), Vector3(0, 18.15, -24.0), mat(Color(0.25, 0.3, 0.42), 0.9))
	slab(-4, 4, -4, -6, 0.0, step_m)
	slab(-4, 4, -42, NORTH_Z, 12.0, step_m)
	# Up on the left, down on the right, a wide balustrade between.
	stairs(Vector3(-2.3, 0, -6), Vector3(-2.3, 12, -42), 3.4, step_m)
	stairs(Vector3(2.3, 12, -42), Vector3(2.3, 0, -6), 3.4, step_m)
	ramp(Vector3(0, 0.95, -6), Vector3(0, 12.95, -42), 1.2, rail_m, 1.9)
	belt(Vector3(-2.3, 7.0, -24.0), Vector3(3.4, 16.0, 36.6), Vector3(0, 0, -1.15))
	belt(Vector3(2.3, 7.0, -24.0), Vector3(3.4, 16.0, 36.6), Vector3(0, 0, 1.15))
	# Lamps all the way up, one every few metres, so the climb has a rhythm.
	for i in 8:
		var z := -8.0 - i * 4.6
		var y := 12.0 * (-6.0 - z) / 36.0
		for side in [-1.0, 1.0]:
			mesh(sphere(0.22), glow(Color(1.0, 0.82, 0.62), 3.0), Vector3(3.6 * side, y + 3.2, z), Vector3.ZERO, null, false)
		if i % 2 == 0 or not on_phone:
			omni(Vector3(0, y + 3.0, z), Color(1.0, 0.82, 0.66), 0.9, 7.0)
	# People-shaped stains, the same on the way up as on the way down.
	var stain_m := mat(Color(0.18, 0.14, 0.16, 0.55), 0.95)
	stain_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in [0.22, 0.47, 0.71]:
		for x in [-2.3, 2.3]:
			var n := 67
			var i := int(floor(k * n))
			var top := 12.0 * (i + 1.0) / n
			var z := -6.0 - 36.0 * (i + 0.5) / n
			var s := mesh(cyl(0.4, 0.4, 0.01, 16), stain_m, Vector3(x + 0.3, top + 0.012, z), Vector3.ZERO, null, false)
			s.scale = Vector3(0.8, 1, 0.35)
			mesh(cyl(0.16, 0.16, 0.01, 12), stain_m, Vector3(x - 0.25, top + 0.013, z), Vector3.ZERO, null, false)
	inspect(Vector3(-2.3, 3.5, -16.5), Vector3(3.0, 1.2, 2.0), "Look at the step", "A dark shape worn into the metal, like someone stood here a very long time. There is the same shape on the stair going down.")
	sign_board("PLEASE STAND ON THE RIGHT", Vector3(-3.85, 3.0, -7.0), PI / 2.0, 3.0, 0.5, Color(0.95, 0.9, 0.8), Color(0.25, 0.3, 0.45), 40)


func _build_atrium() -> void:
	var floor_m := surf("terrazzo", Color(0.9, 0.84, 0.78), Color(0.45, 0.55, 0.6), Color(0.8, 0.76, 0.72), 1.0)
	var wall_m := surf("plaster", Color(0.96, 0.84, 0.74))
	var bridge_m := surf("tile", Color(0.92, 0.72, 0.62), Color(0.5, 0.35, 0.35), Color(0.85, 0.78, 0.72), 0.5)
	var rail_m := glazed_mat(Color(0.55, 0.42, 0.28))
	var under_m := mat(Color(0.95, 0.9, 0.85), 0.9)
	# Ground: one whole floor.
	slab(-EDGE_X, EDGE_X, NORTH_Z, SOUTH_Z, 0.0, floor_m)
	# The two upper floors, each with a hole cut for its stair down.
	for fi in [1, 2]:
		var y: float = FLOORS[fi]
		slab(-EDGE_X, EDGE_X, NORTH_Z, -50.0, y, floor_m)
		slab(-EDGE_X, EDGE_X, -90.0, SOUTH_Z, y, floor_m)
		if fi == 2:
			# Top floor: east stair hole x 15.6..18, z -62..-86.
			slab(-EDGE_X, -WELL_X, -50.0, -90.0, y, floor_m)
			slab(WELL_X, 15.6, -50.0, -90.0, y, floor_m)
			slab(15.6, EDGE_X, -50.0, -62.0, y, floor_m)
			slab(15.6, EDGE_X, -86.0, -90.0, y, floor_m)
		else:
			# Middle floor: west stair hole x -18..-15.6, z -60..-84.
			slab(WELL_X, EDGE_X, -50.0, -90.0, y, floor_m)
			slab(-15.6, -WELL_X, -50.0, -90.0, y, floor_m)
			slab(-EDGE_X, -15.6, -50.0, -60.0, y, floor_m)
			slab(-EDGE_X, -15.6, -84.0, -90.0, y, floor_m)
		# Underside, so looking up shows soft ceilings rather than slab edges.
		mesh(box_mesh(Vector3(EDGE_X * 2.0, 0.05, 6.0)), under_m, Vector3(0, y - 0.43, -47.0), Vector3.ZERO, null, false)
		# The bridge across the well.
		slab(-WELL_X, WELL_X, BRIDGE_Z + 1.5, BRIDGE_Z - 1.5, y, bridge_m)
		# Railings round the well.
		railing(Vector3(-WELL_X, y, -50), Vector3(WELL_X, y, -50), rail_m)
		railing(Vector3(-WELL_X, y, -90), Vector3(WELL_X, y, -90), rail_m)
		for sx in [-WELL_X, WELL_X]:
			railing(Vector3(sx, y, -50), Vector3(sx, y, BRIDGE_Z + 1.5), rail_m)
			railing(Vector3(sx, y, BRIDGE_Z - 1.5), Vector3(sx, y, -90), rail_m)
		railing(Vector3(-WELL_X, y, BRIDGE_Z + 1.5), Vector3(WELL_X, y, BRIDGE_Z + 1.5), rail_m)
		railing(Vector3(-WELL_X, y, BRIDGE_Z - 1.5), Vector3(WELL_X, y, BRIDGE_Z - 1.5), rail_m)
	# Stairs between floors, each with a rail along its open side.
	var stair_m := surf("terrazzo", Color(0.82, 0.74, 0.7), Color(0.5, 0.4, 0.45), Color(0.8, 0.76, 0.72), 0.6)
	stairs(Vector3(16.8, 12, -62), Vector3(16.8, 6, -86), 2.4, stair_m)
	railing(Vector3(15.5, 12, -62), Vector3(15.5, 12, -86), rail_m)
	railing(Vector3(15.5, 6, -62), Vector3(15.5, 6, -85.6), rail_m)
	solid(Vector3(2.4, 5.6, 0.3), Vector3(16.8, 8.8, -61.9))
	stairs(Vector3(-16.8, 6, -60), Vector3(-16.8, 0, -84), 2.4, stair_m)
	railing(Vector3(-15.5, 6, -60), Vector3(-15.5, 6, -84), rail_m)
	railing(Vector3(-15.5, 0, -60), Vector3(-15.5, 0, -83.6), rail_m)
	solid(Vector3(2.4, 5.6, 0.3), Vector3(-16.8, 2.8, -59.9))
	# Outer walls, one storey at a time so each storey can have its own doors.
	# West and east walls run from the north end (z -44) south; door offsets count from there.
	var west_doors := [[], [[8.0, 2.6, 3.2]], [[19.0, 2.6, 3.2]]]   # lost property hatch, agency
	var east_doors := [[[10.0, 2.6, 3.2]], [[10.0, 2.6, 3.2]], [[10.0, 2.6, 3.2]]]   # vault, arcade, records
	for fi in 3:
		var y: float = FLOORS[fi]
		wall_line(Vector3(-EDGE_X, y, NORTH_Z), Vector3(-EDGE_X, y, SOUTH_Z), 6.0, wall_m, west_doors[fi])
		wall_line(Vector3(EDGE_X, y, NORTH_Z), Vector3(EDGE_X, y, SOUTH_Z), 6.0, wall_m, east_doors[fi])
		wall_line(Vector3(-EDGE_X, y, NORTH_Z), Vector3(EDGE_X, y, NORTH_Z), 6.0, wall_m, [[18.0, 8.0, 6.0]] if fi == 2 else [])
		wall_line(Vector3(-EDGE_X, y, SOUTH_Z), Vector3(EDGE_X, y, SOUTH_Z), 6.0, wall_m, [[18.0, 6.0, 4.0]] if fi == 0 else [])
	# The roof, and a soft skylight over the well.
	block(Vector3(EDGE_X * 2.0, 0.4, 52.0), Vector3(0, 18.2, -70.0), mat(Color(0.9, 0.85, 0.8), 0.9))
	mesh(box_mesh(Vector3(12.0, 0.05, 38.0)), glow(Color(0.75, 0.88, 1.0), 1.6), Vector3(0, 17.97, -70.0), Vector3.ZERO, null, false)
	var sky_light := OmniLight3D.new()
	sky_light.position = Vector3(0, 16.0, -70.0)
	sky_light.light_color = Color(0.85, 0.9, 1.0)
	sky_light.light_energy = 1.6
	sky_light.omni_range = 26.0
	add_child(sky_light)
	for fi in 3:
		var y: float = FLOORS[fi]
		for z in [-56.0, -84.0]:
			for x in [-12.5, 12.5]:
				if on_phone and fi == 1:
					continue
				omni(Vector3(x, y + 4.6, z), Color(1.0, 0.85, 0.72), 0.8, 9.0)
	# Columns at the corners of the well, on every floor.
	var col_m := glazed_mat(Color(0.95, 0.72, 0.6))
	for x in [-WELL_X - 0.6, WELL_X + 0.6]:
		for z in [-50.6, -89.4]:
			pillar(Vector3(x, 0, z), 0.45, 18.0, col_m)
	# Top floor bridge: planters and a bench. The middle bridge has only the bench.
	# The ground crossing (below) has nothing at all.
	var planter_m := glazed_mat(Color(0.95, 0.88, 0.78))
	for x in [-4.5, 4.5]:
		block(Vector3(1.2, 0.7, 1.2), Vector3(x, 12.35, BRIDGE_Z), planter_m)
		for k in 4:
			mesh(sphere(0.35, 1.1), mat(Color(0.3, 0.55, 0.38), 0.6), Vector3(x + rng.randf_range(-0.3, 0.3), 13.1 + k * 0.15, BRIDGE_Z + rng.randf_range(-0.3, 0.3)), Vector3(0.2, k, 0.3), null, false)
	for fi in [1, 2]:
		var y: float = FLOORS[fi]
		block(Vector3(2.0, 0.45, 0.6), Vector3(0, y + 0.225, BRIDGE_Z), glazed_mat(Color(0.25, 0.55, 0.6)))
	seat(Vector3(0, 12.45, BRIDGE_Z), PI / 2.0, "The bridge is a lovely place to look from. Please look from it.")
	inspect(Vector3(0, 6.6, BRIDGE_Z), Vector3(2.2, 0.8, 0.8), "Look at the bench", "The same bench as upstairs. The planters have gone. A ring of dust shows where one stood.")
	inspect(Vector3(0, 0.5, BRIDGE_Z), Vector3(14.0, 1.0, 3.0), "Look at the floor", "A pale strip in the terrazzo, the shape of a bridge, where something kept the sun off for years. Nothing is here now.")
	mesh(box_mesh(Vector3(14.0, 0.01, 3.0)), mat(Color(0.97, 0.94, 0.9), 0.8), Vector3(0, 0.006, BRIDGE_Z), Vector3.ZERO, null, false)
	# Store signs on the balconies.
	sign_board("TRAVEL", Vector3(-EDGE_X + 0.2, 16.2, -63.0), PI / 2.0, 3.2, 0.8, Color(0.92, 0.45, 0.5), Color(1, 0.96, 0.9), 64)
	sign_board("RECORD HALL", Vector3(EDGE_X - 0.2, 16.2, -54.0), -PI / 2.0, 4.0, 0.8, Color(0.2, 0.55, 0.6), Color(1, 0.96, 0.9), 60)
	sign_board("ARCADE VAULT", Vector3(EDGE_X - 0.2, 10.2, -54.0), -PI / 2.0, 4.0, 0.8, Color(0.95, 0.72, 0.3), Color(0.25, 0.12, 0.2), 60)
	sign_board("LOST PROPERTY", Vector3(-EDGE_X + 0.2, 10.2, -52.0), PI / 2.0, 4.0, 0.8, Color(0.55, 0.5, 0.75), Color(1, 0.96, 0.9), 56)
	sign_board("MONORAIL ↓", Vector3(0, 4.9, SOUTH_Z + 0.2), 0.0, 3.6, 0.8, Color(0.3, 0.42, 0.7), Color(1, 0.96, 0.9), 60)


func _build_agency() -> void:
	var floor_m := surf("carpet", Color(0.82, 0.42, 0.45), Color(0.6, 0.3, 0.35))
	var wall_m := surf("plaster", Color(0.98, 0.9, 0.82))
	var ceil_m := mat(Color(0.98, 0.94, 0.9), 0.9)
	box_room(Vector3(-23.0, 12.0, -63.0), Vector3(10.0, 4.0, 14.0), floor_m, wall_m, ceil_m, {}, ["e"])
	omni(Vector3(-23.0, 15.3, -63.0), Color(1.0, 0.86, 0.8), 1.1, 10.0)
	# The counter, and a Bronze Attendant who keeps working behind it.
	block(Vector3(1.0, 1.05, 6.0), Vector3(-25.5, 12.525, -63.0), glazed_mat(Color(0.95, 0.85, 0.72)))
	block(Vector3(1.2, 0.06, 6.2), Vector3(-25.5, 13.08, -63.0), glazed_mat(Color(0.75, 0.35, 0.38)))
	var posters := [
		["SEE THE LOWER LAKES", "Where the water is always just warm enough", Color(0.35, 0.65, 0.8)],
		["THE STATIC COAST", "Swim in the hiss. Every evening.", Color(0.85, 0.6, 0.45)],
		["MEADOW RUN", "Ask at the desk. The desk will not know.", Color(0.55, 0.75, 0.5)],
		["THE ORBIT HOTEL", "Rooms with a view of the room", Color(0.6, 0.5, 0.8)],
	]
	for i in posters.size():
		var p: Array = posters[i]
		var z := -57.5 - i * 3.6
		var pos := Vector3(-27.8, 14.0, z)
		mesh(box_mesh(Vector3(0.05, 1.6, 1.2)), mat(p[2], 0.8, p[2], 0.35), pos, Vector3.ZERO, null, false)
		label(str(p[0]), pos + Vector3(0.05, 0.45, 0), Vector3(0, PI / 2.0, 0), 22, Color(1, 0.98, 0.92))
		inspect(pos + Vector3(0.4, 0, 0), Vector3(0.6, 1.6, 1.2), "Read the poster", str(p[0]).capitalize() + ". " + str(p[1]) + ".")
	# The ticket, on the counter, already printed.
	var ticket := mesh(box_mesh(Vector3(0.25, 0.01, 0.12)), mat(Color(0.98, 0.7, 0.75), 0.8, Color(1.0, 0.75, 0.8), 0.2), Vector3(-25.3, 13.12, -62.0), Vector3(0, 0.4, 0))
	interact_area(ticket, Vector3(0, 0.1, 0), Vector3(0.6, 0.4, 0.6), "Read the ticket", func() -> void:
		note("A ticket on rose-coloured card. ADMIT ONE. ARRIVAL " + arrival_text + ". That is when you came in. It is already stamped.", 8.0))
	for i in 3:
		block(Vector3(0.7, 0.45, 0.7), Vector3(-21.0, 12.225, -59.0 - i * 2.2), glazed_mat(Color(0.25, 0.55, 0.6)))
	seat(Vector3(-21.0, 12.45, -61.2), PI / 2.0)
	visitor_card(Vector3(-21.0, 12.47, -63.4), 1.2, "On the back of a brochure: \"Asked for one ticket home. She smiled and gave me one for here.\"")


func _build_records() -> void:
	var floor_m := surf("checker", Color(0.15, 0.15, 0.2), Color(0.85, 0.82, 0.78), Color.BLACK, 0.6)
	var wall_m := surf("plaster", Color(0.3, 0.55, 0.6))
	var ceil_m := mat(Color(0.2, 0.22, 0.28), 0.9)
	box_room(Vector3(23.0, 12.0, -54.0), Vector3(10.0, 4.0, 12.0), floor_m, wall_m, ceil_m, {}, ["w"])
	omni(Vector3(23.0, 15.3, -54.0), Color(0.75, 0.95, 1.0), 1.0, 9.0)
	omni(Vector3(26.0, 14.0, -50.0), Color(1.0, 0.6, 0.8), 0.6, 6.0)
	# Racks of the same album, every sleeve a different colour.
	var sleeve_colours := [Color(0.95, 0.6, 0.65), Color(0.3, 0.7, 0.72), Color(0.95, 0.78, 0.35), Color(0.7, 0.6, 0.9), Color(0.5, 0.75, 0.5), Color(0.9, 0.5, 0.35)]
	for r in 3:
		var z := -50.0 - r * 3.2
		block(Vector3(3.6, 0.9, 0.9), Vector3(22.0, 12.45, z), glazed_mat(Color(0.6, 0.45, 0.32)))
		for i in 14:
			var c: Color = sleeve_colours[(i + r * 2) % sleeve_colours.size()]
			mesh(box_mesh(Vector3(0.02, 0.32, 0.32)), mat(c, 0.6), Vector3(20.5 + i * 0.22, 13.06, z), Vector3(0, 0, -0.15), null, false)
		inspect(Vector3(22.0, 13.1, z), Vector3(3.6, 0.6, 1.0), "Flip through the sleeves", "Every one is the same album: \"The Hours After\". Only the colour of the sleeve changes. The track list is the same, and so is the photo of an empty escalator.")
	# The turntable, playing one sleeve. Its colour is one of the switch clues.
	block(Vector3(1.4, 1.0, 0.8), Vector3(26.5, 12.5, -58.0), glazed_mat(Color(0.85, 0.8, 0.72)))
	var platter := mesh(cyl(0.3, 0.3, 0.03, 24), mat(Color(0.08, 0.08, 0.1), 0.3), Vector3(26.5, 13.03, -58.0))
	platter.set_meta("spin", true)
	mesh(box_mesh(Vector3(0.32, 0.32, 0.02)), mat(Color(0.3, 0.7, 0.72), 0.6), Vector3(26.5, 13.25, -58.38), Vector3(-0.3, 0, 0), null, false)
	interact_area(platter, Vector3(0, 0.2, 0), Vector3(0.9, 0.6, 0.9), "Look at what is playing", func() -> void:
		note("The record turning now came out of the teal sleeve. A card by the turntable says NOW PLAYING IN THE RECORD HALL: TEAL.", 7.0))
	sign_board("LISTENING BOOTH", Vector3(27.85, 15.0, -52.0), -PI / 2.0, 3.0, 0.5, Color(0.95, 0.6, 0.7), Color(0.2, 0.1, 0.2), 40)
	seat(Vector3(26.6, 12.45, -51.5), -PI / 2.0, "Please enjoy the listening booth. The record will play for as long as you listen.")
	block(Vector3(0.7, 0.45, 0.7), Vector3(26.6, 12.225, -51.5), glazed_mat(Color(0.95, 0.6, 0.7)))
	visitor_card(Vector3(21.0, 12.92, -53.2), 0.0, "Pencil on a price sticker: \"I bought every colour. They all sound like the walk here.\"")


func _build_middle_floor() -> void:
	# Lost property: a hatch in the west wall with a bell on the sill.
	var desk_m := glazed_mat(Color(0.7, 0.62, 0.85))
	block(Vector3(1.0, 1.0, 3.0), Vector3(-17.2, 6.5, -52.0), desk_m)
	var bell := mesh(sphere(0.12, 0.14), glazed_mat(Color(0.95, 0.8, 0.4)), Vector3(-17.0, 7.07, -51.5))
	var rings := [0]
	var finds := [
		"You ring. Behind the hatch a drawer slides open by itself. Inside: a left glove that fits your right hand.",
		"You ring again. The drawer offers a key on a fob that reads YOUR ROOM. You do not have a room.",
		"A third ring. The drawer opens on a photograph of this desk, taken from where you are standing.",
		"The drawer stays shut. Someone inside clears their throat, kindly, as if to say that is enough for now.",
	]
	interact_area(bell, Vector3(0, 0.1, 0), Vector3(0.5, 0.4, 0.5), "Ring the bell", func() -> void:
		sfx.call("chime")
		note(finds[mini(rings[0], finds.size() - 1)], 7.0)
		rings[0] += 1)
	box_room(Vector3(-20.5, 6.0, -52.0), Vector3(5.0, 3.2, 5.0), surf("carpet", Color(0.5, 0.45, 0.7)), surf("plaster", Color(0.8, 0.78, 0.9)), mat(Color(0.9, 0.9, 0.95)), {}, ["e"])
	omni(Vector3(-20.5, 8.8, -52.0), Color(0.85, 0.8, 1.0), 0.6, 5.0)
	for i in 6:
		mesh(box_mesh(Vector3(0.5, 0.35, 0.4)), mat(Color(0.6 + 0.05 * i, 0.5, 0.45), 0.8), Vector3(-22.4, 6.2 + (i % 3) * 0.4, -50.0 - floor(i / 3.0) * 0.6), Vector3(0, 0.1 * i, 0), null, false)


func _build_vault() -> void:
	var floor_m := surf("carpet", Color(0.25, 0.15, 0.35), Color(0.95, 0.7, 0.3), Color.BLACK, 0.5)
	var wall_m := surf("plaster", Color(0.18, 0.12, 0.25))
	var ceil_m := mat(Color(0.1, 0.06, 0.14), 0.9)
	# The vault: a tall dark room outside the east wall, x 18..44, z -48..-60.
	box_room(Vector3(31.0, 0.0, -54.0), Vector3(26.0, 10.5, 12.0), floor_m, wall_m, ceil_m, {}, ["w"])
	# The arcade mezzanine at middle-floor height, x 18..30.
	slab(EDGE_X, 30.0, -48.0, -60.0, 6.0, floor_m)
	mesh(box_mesh(Vector3(12.0, 0.05, 12.0)), mat(Color(0.12, 0.08, 0.16)), Vector3(24.0, 5.57, -54.0), Vector3.ZERO, null, false)
	var rail_m := glazed_mat(Color(0.95, 0.72, 0.3))
	railing(Vector3(30.0, 6.0, -48.0), Vector3(30.0, 6.0, -53.2), rail_m)
	railing(Vector3(30.0, 6.0, -54.8), Vector3(30.0, 6.0, -60.0), rail_m)
	# Cabinets along the mezzanine walls, glowing.
	var screen_colours := [Color(0.3, 0.9, 1.0), Color(1.0, 0.45, 0.8), Color(0.6, 1.0, 0.5), Color(1.0, 0.8, 0.35)]
	var games := [
		"The screen shows a small figure in a lilac robe walking down a long hall. It moves when you move. It stops when you stop.",
		"A high score table. Every name on it is yours, and every score is the same.",
		"INSERT TOKEN. The coin slot is already warm, as if someone has only just walked away.",
		"A racing game with no other cars. The road goes on. The music is very gentle about it.",
	]
	for i in 4:
		var z := -49.5 - i * 2.6
		var cab := Vector3(19.0, 6.0, z)
		block(Vector3(0.9, 1.8, 0.8), cab + Vector3(0, 0.9, 0), glazed_mat(Color(0.2, 0.15, 0.3)))
		mesh(box_mesh(Vector3(0.05, 0.6, 0.6)), glow(screen_colours[i], 2.2), cab + Vector3(0.46, 1.35, 0), Vector3(0, 0, 0.15), null, false)
		omni(cab + Vector3(1.0, 1.4, 0), screen_colours[i], 0.35, 3.0)
		inspect(cab + Vector3(0.7, 1.2, 0), Vector3(0.6, 1.0, 0.8), "Play", games[i])
	# The token counter: its colour is a switch clue.
	block(Vector3(2.0, 1.0, 0.7), Vector3(25.0, 6.5, -59.4), glazed_mat(Color(0.95, 0.75, 0.3)))
	var tokens := mesh(cyl(0.15, 0.15, 0.1, 16), mat(Color(1.0, 0.82, 0.3), 0.3, Color(1.0, 0.8, 0.3), 0.6, 0.8), Vector3(25.0, 7.06, -59.3))
	interact_area(tokens, Vector3(0, 0.1, 0), Vector3(0.6, 0.4, 0.6), "Look at the tokens", func() -> void:
		note("A dish of gold tokens. Stamped round the edge: THE VAULT RUNS ON GOLD.", 6.0))
	# The slide: a long chute from the mezzanine down to the vault floor.
	var slide_m := glazed_mat(Color(0.95, 0.5, 0.65))
	ramp(Vector3(30.0, 6.0, -54.0), Vector3(42.0, 0.05, -54.0), 1.6, slide_m, 0.3)
	ramp(Vector3(30.0, 6.45, -54.9), Vector3(42.0, 0.5, -54.9), 0.12, slide_m, 0.9)
	ramp(Vector3(30.0, 6.45, -53.1), Vector3(42.0, 0.5, -53.1), 0.12, slide_m, 0.9)
	belt(Vector3(36.0, 3.0, -54.0), Vector3(12.0, 7.0, 1.6), Vector3(3.6, 0, 0))
	sign_board("SLIDE · ONE AT A TIME", Vector3(30.2, 9.0, -54.0), -PI / 2.0, 3.0, 0.5, Color(0.95, 0.72, 0.3), Color(0.25, 0.12, 0.2), 40)
	# Lights along the slide, and a pool of soft cushions at the bottom.
	for i in 4:
		omni(Vector3(31.0 + i * 3.5, 7.5 - i * 1.6, -54.0), Color(1.0, 0.5, 0.75), 0.6, 5.0)
	for i in 6:
		mesh(sphere(0.6, 0.5), mat(Color(0.95, 0.6 + 0.05 * i, 0.7), 0.9), Vector3(42.5 + (i % 3) * 0.6, 0.2, -55.0 + floor(i / 3.0) * 1.4), Vector3.ZERO, null, false)
	# The way back into the atrium is the ground-floor door at z -54.
	floor_glow(Vector3(20.0, 0, -54.0), 1.2, Color(1.0, 0.75, 0.35), 1.2)


func _build_ground() -> void:
	# The food court under the well: tables set for nobody, warm food steaming.
	var table_m := glazed_mat(Color(0.95, 0.9, 0.82))
	var tray_m := glazed_mat(Color(0.95, 0.55, 0.3))
	var steam_m := mat(Color(1, 1, 1, 0.18), 1.0)
	steam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spots := []
	for x in [-4.5, 0.0, 4.5]:
		for z in [-56.0, -61.5, -78.0, -84.0]:
			spots.append(Vector3(x, 0, z))
	for p in spots:
		mesh(cyl(0.7, 0.7, 0.05, 24), table_m, p + Vector3(0, 0.75, 0))
		mesh(cyl(0.06, 0.06, 0.75, 8), mat(Color(0.2, 0.2, 0.22)), p + Vector3(0, 0.375, 0), Vector3.ZERO, null, false)
		round_solid(p, 0.72, 0.8)
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			var cp: Vector3 = p + Vector3(cos(a), 0, sin(a)) * 1.15
			mesh(cyl(0.22, 0.22, 0.45, 16), glazed_mat(Color(0.25, 0.55, 0.6) if k % 2 == 0 else Color(0.92, 0.55, 0.55)), cp + Vector3(0, 0.225, 0))
		mesh(box_mesh(Vector3(0.45, 0.03, 0.32)), tray_m, p + Vector3(0.15, 0.79, 0.1), Vector3(0, rng.randf() * TAU, 0), null, false)
		mesh(cyl(0.1, 0.08, 0.06, 12), mat(Color(0.95, 0.85, 0.6), 0.7), p + Vector3(0.15, 0.83, 0.1), Vector3.ZERO, null, false)
		var puff := mesh(sphere(0.12), steam_m, p + Vector3(0.15, 1.0, 0.1), Vector3.ZERO, null, false)
		steam_puffs.append(puff)
	inspect(Vector3(0, 1.0, -61.5), Vector3(1.6, 0.6, 1.6), "Look at the tray", "Soup, still hot. A roll, still warm. A paper cup with a straw already in it. The chair is pushed back, as if someone just stood up to greet you.")
	# Counters along the south wall, shutters half down.
	var counter_x := [-9.0, 8.0, 13.0]
	for i in 3:
		var x: float = counter_x[i]
		block(Vector3(4.4, 1.1, 1.0), Vector3(x, 0.55, -94.6), glazed_mat([Color(0.95, 0.6, 0.45), Color(0.4, 0.7, 0.7), Color(0.95, 0.85, 0.5)][i]))
		mesh(box_mesh(Vector3(4.4, 1.2, 0.05)), surf("metal", Color(0.75, 0.75, 0.78), Color(0.4, 0.4, 0.45), Color.BLACK, 0.12), Vector3(x, 3.6, -95.7), Vector3.ZERO, null, false)
		omni(Vector3(x, 3.0, -93.0), Color(1.0, 0.82, 0.6), 0.5, 5.0)
	sign_board("FOOD COURT", Vector3(-9.0, 4.9, -95.75), 0.0, 3.6, 0.7, Color(0.95, 0.6, 0.45), Color(1, 0.96, 0.9), 56)
	# The lounge: a deep sofa facing the empty crossing, and a sign over it.
	if prop("couch", Vector3(10.5, 0, -69.75), PI) == null:
		block(Vector3(3.2, 0.5, 1.0), Vector3(10.5, 0.25, -70.0), glazed_mat(Color(0.35, 0.55, 0.65)))
		block(Vector3(3.2, 0.7, 0.25), Vector3(10.5, 0.85, -69.4), glazed_mat(Color(0.35, 0.55, 0.65)))
	prop("shag_rug", Vector3(10.5, 0.005, -71.0), 0.0)
	prop("coffee_table", Vector3(10.5, 0, -71.5), 0.0)
	prop("floor_lamp", Vector3(12.7, 0, -69.6), 0.0)
	prop("lounge_chair", Vector3(7.4, 0, -71.4), PI * 0.75 - PI / 2.0)
	seat(Vector3(10.5, 0.5, -70.2), PI, "Sit awhile. The tide will wait.")
	sign_board("SIT AWHILE · THE TIDE WILL WAIT", Vector3(10.5, 3.2, -66.3), PI, 5.0, 0.6, Color(0.95, 0.88, 0.75), Color(0.3, 0.35, 0.5), 40)
	# The speaking bust by the stair foot, which plays your own footsteps back to you.
	speaking_bust(Vector3(-14.5, 0, -95.7), 0.0, [
		"Oh, hello. You're on the ground floor now. Good.",
		"I've been listening to you. Do you want to hear? Lean closer.",
	], 6.0, _phone_footsteps)
	visitor_card(Vector3(4.3, 0.79, -78.2), 0.8, "On a napkin: \"Everyone left the moment I sat down. Or I sat down the moment everyone left.\"")
	visitor_card(Vector3(14.0, 0.02, -88.0), 2.0, "On the floor, a boarding pass with no name: \"THE TRAIN WILL WAIT IF YOU SET THE ROUTE. THE ROUTE IS IN THE COLOURS.\"")


func _phone_footsteps() -> void:
	note("From its open mouth: footsteps on terrazzo. Yours. The same pace, the same little stop when you turn.", 6.0)
	var surface := str(player.get("surface"))
	for i in 10:
		get_tree().create_timer(0.8 + i * 0.52).timeout.connect(func() -> void:
			if is_inside_tree():
				sfx.call("step", surface, false))
	get_tree().create_timer(6.4).timeout.connect(func() -> void:
		if is_inside_tree():
			sfx.call("click"))


func _build_platform() -> void:
	var floor_m := surf("tile", Color(0.88, 0.86, 0.8), Color(0.3, 0.4, 0.6), Color(0.7, 0.7, 0.72), 0.6)
	var wall_m := surf("tile", Color(0.4, 0.5, 0.72), Color(0.25, 0.3, 0.45), Color(0.8, 0.82, 0.88), 0.4)
	var roof_m := mat(Color(0.2, 0.25, 0.38), 0.9)
	# The platform floor, open on its south edge to the track and the mist.
	slab(-EDGE_X, EDGE_X, SOUTH_Z, -112.0, 0.0, floor_m)
	mesh(box_mesh(Vector3(EDGE_X * 2.0, 0.02, 0.4)), glow(Color(1.0, 0.85, 0.4), 1.4), Vector3(0, 0.012, -111.6), Vector3.ZERO, null, false)
	wall_line(Vector3(-EDGE_X, 0, SOUTH_Z), Vector3(-EDGE_X, 0, -112.0), 8.0, wall_m)
	wall_line(Vector3(EDGE_X, 0, SOUTH_Z), Vector3(EDGE_X, 0, -112.0), 8.0, wall_m)
	block(Vector3(EDGE_X * 2.0, 0.4, 24.0), Vector3(0, 8.2, -108.0), roof_m)
	for x in [-12.0, 0.0, 12.0]:
		pillar(Vector3(x, 0, -110.5), 0.35, 8.0, glazed_mat(Color(0.9, 0.85, 0.78)))
	# A low invisible lip so you don't walk off the edge by accident; you can still jump it.
	# It drops away while the car waits at the platform.
	platform_lip = solid(Vector3(EDGE_X * 2.0, 0.5, 0.2), Vector3(0, 0.25, -112.1))
	# The track: a beam out into the mist both ways.
	var beam_m := glazed_mat(Color(0.85, 0.82, 0.78))
	mesh(box_mesh(Vector3(600.0, 0.6, 1.2)), beam_m, Vector3(0, -1.2, TRACK_Z), Vector3.ZERO, null, false)
	for x in range(-280, 300, 40):
		mesh(cyl(0.5, 0.7, 30.0, 16), beam_m, Vector3(x, -16.5, TRACK_Z), Vector3.ZERO, null, false)
	# The dome you left, far below in the mist.
	var dome_m := mat(Color(0.95, 0.75, 0.7), 0.6, Color(1.0, 0.75, 0.65), 0.5)
	var dome := mesh(sphere(40.0), dome_m, Vector3(80.0, -70.0, -320.0), Vector3.ZERO, null, false)
	dome.scale = Vector3(1, 0.6, 1)
	omni(Vector3(0, 6.5, -104.0), Color(0.8, 0.88, 1.0), 1.2, 14.0)
	omni(Vector3(-12.0, 6.5, -104.0), Color(0.8, 0.88, 1.0), 0.8, 10.0)
	omni(Vector3(12.0, 6.5, -104.0), Color(0.8, 0.88, 1.0), 0.8, 10.0)
	# The departure board.
	var board_pos := Vector3(0, 5.6, -99.0)
	mesh(box_mesh(Vector3(7.0, 1.8, 0.3)), mat(Color(0.06, 0.06, 0.08), 0.6), board_pos)
	label("NEXT CAR", board_pos + Vector3(-2.2, 0.45, 0.17), Vector3.ZERO, 44, Color(1.0, 0.75, 0.3))
	board_label = label("1:15", board_pos + Vector3(1.8, 0.45, 0.17), Vector3.ZERO, 64, Color(1.0, 0.75, 0.3))
	board_sub = label("ROUTE: RECORD HALL · AGENCY · VAULT", board_pos + Vector3(0, -0.4, 0.17), Vector3.ZERO, 30, Color(0.6, 0.9, 1.0))
	inspect(board_pos + Vector3(0, -1.6, 0.6), Vector3(6.0, 1.4, 1.0), "Read the board", "NEXT CAR, counting down slowly. Under it: SET THE ROUTE AT THE SWITCHES. EACH STOP ANSWERS TO ITS OWN COLOUR.")
	# Three switches on a stand by the wall, each named for a stop.
	var stops := ["RECORD HALL", "AGENCY", "VAULT"]
	for i in 3:
		var pos := Vector3(-16.6, 1.2, -100.0 - i * 2.0)
		label(stops[i], pos + Vector3(0.2, 0.62, 0), Vector3(0, PI / 2.0, 0), 26, Color(0.95, 0.92, 0.85))
		var d := dial(pos, PI / 2.0, SWITCH_COLOURS.size(), SWITCH_COLOURS, "Turn the " + stops[i].to_lower() + " switch", func(_v: int) -> void: _check_route())
		switches.append(d)
	sign_board("ROUTE SWITCHES", Vector3(-17.8, 3.4, -102.0), PI / 2.0, 3.6, 0.6, Color(0.3, 0.42, 0.7), Color(1, 0.96, 0.9), 44)
	seed_stand(Vector3(-12.0, 0, -100.0), 0.0, true)
	# Benches along the platform.
	for x in [-6.0, 6.0]:
		block(Vector3(3.0, 0.45, 0.6), Vector3(x, 0.225, -101.0), glazed_mat(Color(0.3, 0.42, 0.7)))
	seat(Vector3(6.0, 0.45, -101.0), PI, "The next car is on its way. It has always been on its way.")
	_build_train()


func _build_train() -> void:
	train = Node3D.new()
	train.position = Vector3(train_x, 0, TRACK_Z)
	add_child(train)
	var body_m := glazed_mat(Color(0.95, 0.93, 0.88))
	var stripe_m := glazed_mat(Color(0.25, 0.55, 0.65))
	var glass_m := mat(Color(0.6, 0.8, 0.95, 0.35), 0.05)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Floor, roof, back wall and rounded ends; the platform side is open where the doors are.
	mesh(box_mesh(Vector3(12.0, 0.3, 3.2)), body_m, Vector3(0, -0.15, 0), Vector3.ZERO, train)
	mesh(box_mesh(Vector3(12.0, 0.3, 3.2)), body_m, Vector3(0, 2.75, 0), Vector3.ZERO, train)
	mesh(box_mesh(Vector3(12.0, 2.6, 0.12)), glass_m, Vector3(0, 1.3, -1.55), Vector3.ZERO, train, false)
	mesh(box_mesh(Vector3(12.0, 0.35, 0.14)), stripe_m, Vector3(0, 0.9, 1.56), Vector3.ZERO, train)
	mesh(box_mesh(Vector3(4.0, 0.9, 0.12)), body_m, Vector3(-4.0, 0.45, 1.55), Vector3.ZERO, train)
	mesh(box_mesh(Vector3(4.0, 0.9, 0.12)), body_m, Vector3(4.0, 0.45, 1.55), Vector3.ZERO, train)
	for sx in [-1.0, 1.0]:
		var nose := mesh(sphere(1.6), body_m, Vector3(6.0 * sx, 1.3, 0), Vector3.ZERO, train)
		nose.scale = Vector3(0.8, 0.9, 1.0)
	for x in [-4.0, 4.0]:
		mesh(box_mesh(Vector3(3.0, 0.45, 0.6)), glazed_mat(Color(0.9, 0.5, 0.55)), Vector3(x, 0.22, -1.1), Vector3.ZERO, train)
	var inside := OmniLight3D.new()
	inside.position = Vector3(0, 2.2, 0)
	inside.light_color = Color(1.0, 0.9, 0.75)
	inside.light_energy = 1.0
	inside.omni_range = 7.0
	train.add_child(inside)
	# The floor you can stand on exists only while the car is at the platform.
	train_floor = solid(Vector3(12.0, 0.3, 3.2), Vector3(0, -0.15, TRACK_Z))
	train_floor.collision_layer = 0
	ride_strip = solid(Vector3(800.0, 0.3, 3.2), Vector3(300.0, -0.15, TRACK_Z))
	ride_strip.collision_layer = 0
	# Walls of the car you bump into while it waits.
	trigger(Vector3(0, 1.2, TRACK_Z - 0.3), Vector3(8.0, 2.4, 1.8), func() -> void:
		if train_state == "docked":
			main.call("level_exit", "Time's up. Back to work. This car descends to Seafold. Please hold the rail, and mind the wet.", false), false)


func _build_figures() -> void:
	# The Bronze Attendant at the travel desk, who stops working to watch you.
	var agent := figure("bronze_attendant", Vector3(-26.4, 12.0, -63.0), PI / 2.0, "work")
	talker(agent, "The Bronze Attendant", [
		"Emerge. Your ticket is ready. It was ready before you were.",
		"All our destinations are very close. You only have to keep walking.",
		"Meadow Run? Let me check. No, I'm sorry. Not from up here. Not yet.",
	], "tall")
	var clerk := figure("record_clerk", Vector3(24.0, 12.0, -56.5), -PI / 2.0, "wander", {"roam": 2.5, "walk_speed": 0.5, "citizen": 4})
	talker(clerk, "The record clerk", [
		"It's the only record we have. It's a very good record.",
		"The colour changes how you remember it. Not how it sounds.",
		"Teal is playing today. Teal is always playing today.",
	], "clerk")
	var gazer := figure("gazer", Vector3(-2.2, 12.0, BRIDGE_Z + 0.6), PI, "stand")
	talker(gazer, "Someone on the bridge", [
		"Look down. Gently. See how far everyone has gone.",
		"Each floor has less in it. I like the bottom best. It's so quiet down there you can hear the building think.",
	], "hostess")
	var novice := figure("neon_novice", Vector3(21.5, 6.0, -52.5), -PI / 2.0, "dance")
	talker(novice, "A dancer by the cabinets", [
		"The vault runs on gold. The music runs on its own.",
		"Take the slide, if you like. It's the only fast thing here. Everything else waits for you.",
	], "child")
	var crown := figure("lightcrown", Vector3(12.0, 6.0, -78.0), PI, "pace", {"roam": 5.0, "walk_speed": 0.6})
	talker(crown, "The Lightcrown", [
		"I walk this floor so it remembers being walked.",
		"The agency gives everyone a rose ticket. I keep mine somewhere safe. I have forgotten where.",
	], "tall")
	var traveller := figure("traveller", Vector3(-3.0, 0.0, -66.0), 0.6, "wander", {"roam": 6.0, "walk_speed": 0.55, "citizen": 1})
	# Two more people crossing the hall, who don't stop to talk.
	figure("townsperson", Vector3(2.0, 0.0, -62.0), -0.4, "wander", {"roam": 5.0, "walk_speed": 0.5, "citizen": 11})
	figure("townsperson", Vector3(-6.0, 0.0, -74.0), 2.4, "wander", {"roam": 4.0, "walk_speed": 0.45, "citizen": 2})
	talker(traveller, "A traveller with a case", [
		"I'm waiting for the car. The board says it's coming. The board always says it's coming.",
		"Set the switches, they told me. I've been setting them for years. I keep forgetting the colours.",
	], "clerk")
	var porter := figure("bronze_attendant", Vector3(8.0, 0.0, -100.5), PI / 2.0, "pace", {"roam": 5.0, "walk_speed": 0.5})
	talker(porter, "A Bronze Attendant on the platform", [
		"Please stand behind the yellow light.",
		"The car stops for anyone. It only leaves with someone.",
	], "tall")
	# Kyron and Zyra, out for the one night at Skye Mall the Grand Votive gave them.
	var kyron := figure("kyron", Vector3(-9.5, 0.0, -80.0), 0.8, "wander", {"roam": 3.0, "walk_speed": 0.45})
	talker(kyron, "Kyron", [
		"Emerge. My sweet Zyra. Oh. Forgive me. You are not Zyra.",
		"One night at Skye Mall, above the clouds. The Grand Votive promised, and here we are.",
		"Hold the glow. The warmth endures. That is what we say up here, so we say it.",
	], "tall")
	var zyra := figure("zyra", Vector3(-8.0, 0.0, -82.0), -0.6, "wander", {"roam": 2.5, "walk_speed": 0.55})
	talker(zyra, "Zyra", [
		"Kyron says we're above the clouds. I looked down. He's right.",
		"I was given a purpose today. The Grand Votive said I was very good. He says that to everyone.",
		"When the night ends he will say time's up. I want to be holding something nice when he does.",
	], "child")


func _build_areas() -> void:
	var tile := ["tile", 0.7, 0.16]
	var big := ["tile", 1.0, 0.24]
	var carpet := ["carpet", 0.25, 0.04]
	area("escalator", Vector3(0, 9, -20), Vector3(10, 20, 50), Color(0.62, 0.78, 0.86), 0.004, Color(0.52, 0.56, 0.62), 0.012, tile)
	area("shops", Vector3(0, 12.0, -70.0), Vector3(EDGE_X * 2.0, 12.0, 52.0), Color(0.92, 0.78, 0.68), 0.0035, Color(0.62, 0.54, 0.52), 0.01, big, "Skye Mall is open on all levels. The night is yours. Until it isn't.")
	area("shops", Vector3(-23.0, 14.0, -63.0), Vector3(10.0, 4.0, 14.0), Color(0.92, 0.72, 0.7), 0.003, Color(0.64, 0.5, 0.52), 0.008, carpet)
	area("shops", Vector3(23.0, 14.0, -54.0), Vector3(10.0, 4.0, 12.0), Color(0.6, 0.78, 0.82), 0.003, Color(0.42, 0.5, 0.56), 0.008, ["tile", 0.35, 0.06])
	area("foodcourt", Vector3(0, 3.0, -70.0), Vector3(EDGE_X * 2.0, 6.0, 52.0), Color(0.95, 0.8, 0.62), 0.004, Color(0.6, 0.52, 0.48), 0.012, big, "The food court is serving. Please take any table. All tables are yours.")
	area("shops", Vector3(-20.5, 7.5, -52.0), Vector3(5.0, 3.0, 5.0), Color(0.75, 0.72, 0.9), 0.003, Color(0.5, 0.48, 0.6), 0.008, carpet)
	area("arcade", Vector3(31.0, 5.0, -54.0), Vector3(26.0, 10.5, 12.0), Color(0.45, 0.3, 0.6), 0.006, Color(0.36, 0.28, 0.46), 0.016, carpet, "Tokens are available at the counter. All games are free play.")
	area("monorail", Vector3(0, 4.0, -108.0), Vector3(EDGE_X * 2.0, 10.0, 24.0), Color(0.55, 0.65, 0.92), 0.009, Color(0.44, 0.5, 0.66), 0.02, tile, "The monorail is on its way. Please set your route at the switches.")


# ================================================================== the train

func _check_route() -> void:
	if route_set:
		return
	for i in 3:
		if int(switches[i].get_meta("value")) != SWITCH_ANSWER[i]:
			return
	route_set = true
	board_sub.text = "ROUTE SET · THANK YOU FOR TRAVELLING"
	sfx.call("chime")
	reveal_seed()


func _tick(delta: float) -> void:
	for puff in steam_puffs:
		puff.position.y = 1.0 + fmod(t * 0.25 + puff.position.x * 0.1, 0.6)
		puff.scale = Vector3.ONE * (1.0 + fmod(t * 0.25 + puff.position.x * 0.1, 0.6) * 2.0)
	var frozen := str(main.get("state")) != "playing" and train_state != "ride"
	if exit_started and train_state != "ride":
		frozen = true
	if not frozen:
		_run_train(delta)
	if train_state == "ride":
		ride_speed = minf(ride_speed + delta * 3.0, 32.0)
		var dx := ride_speed * delta
		train_x += dx
		player.global_position.x += dx
		player.velocity = Vector3.ZERO
	train.position.x = train_x
	_update_board()


func _run_train(delta: float) -> void:
	match train_state:
		"away":
			countdown -= delta
			if countdown <= 12.0:
				train_state = "coming"
				train_x = -160.0
		"coming":
			countdown -= delta
			train_x = lerpf(-160.0, 0.0, 1.0 - pow(clampf(countdown / 12.0, 0.0, 1.0), 2.0))
			if countdown <= 0.0:
				train_x = 0.0
				train_state = "docked"
				train_timer = 30.0
				train_floor.collision_layer = 1
				platform_lip.collision_layer = 0
				main.call("announce", "The car is now at the platform. It will wait a little while.", 5.0)
		"docked":
			train_timer -= delta
			if train_timer <= 0.0:
				train_state = "going"
				train_timer = 0.0
				train_floor.collision_layer = 0
				platform_lip.collision_layer = 1
				# Anyone still in the doorway is set gently back on the platform.
				var p := player.global_position
				if p.z < -112.3 and absf(p.x) < 6.5:
					player.global_position = Vector3(p.x, 0.1, -110.5)
		"going":
			train_timer += delta
			train_x = 2.0 * train_timer * train_timer
			if train_x > 200.0:
				train_state = "away"
				countdown = 75.0


func _update_board() -> void:
	match train_state:
		"docked":
			board_label.text = "BOARD"
		"going":
			board_label.text = "--:--"
		"ride":
			board_label.text = "--:--"
		_:
			var s := maxi(0, int(ceil(countdown)))
			board_label.text = "%d:%02d" % [s / 60, s % 60]


func on_leave() -> void:
	train_state = "ride"
	ride_speed = 0.0
	ride_strip.collision_layer = 1
	train_floor.collision_layer = 0
	player.call("set_look", -PI / 2.0)


## From Emmanuel's Skye Mall recording (IMG_49085): orange glass globe lamps along the
## balconies over the well, and pink cloud below the mall's windows.
func _fold_dress() -> void:
	for fi in [1, 2]:
		var y: float = FLOORS[fi]
		for z in [-54.0, -62.0, -78.0, -86.0]:
			for sx in [-1.0, 1.0]:
				globe_lamp(Vector3(sx * (WELL_X + 0.7), y, z), 2.3, false)
	pink_clouds(Vector3(0, -24.0, -70.0), 150.0, 6, Color(0.96, 0.7, 0.82))
