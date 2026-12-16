extends "res://scripts/level_base.gd"
## Level 5, Meridian Conclave (the old Office of Tomorrow). Where the Grand Votive hands out purposes, on two floors.
## You walk toward -z on the ground floor, climb, and walk back toward +z upstairs.
##
##   Ground floor, y 0, ceilings at 4.5
##     Reception   z   4 ..  -14   the slide drops you on a mat; the Receptionist; a clock running backward
##     Typing pool z -14 ..  -44   rows of typewriters all typing the same line; the tube post
##     Cubicles    z -44 ..  -84   a maze of colour-coded partitions; your colour is stamped on the floor
##     Stair hall  z -84 .. -100   two flights up to the first floor
##   First floor, y 6, ceilings at 10.5
##     Machines    z -84 ..  -44   tape reels, printers, the terminal, and the file archive at the far end
##     Boardroom   z -44 ..  -20   a meeting set for you; the slide projector shows where you are
##     Anteroom    z -20 ..  -14   the Receptionist again, with her stamp
##     Lounge      x  10 ..   30   a great window onto the night city; the glass elevator outside

const COLS := 8
const ROWS := 10
const CELL := 4.0
const MX0 := -16.0                     # maze west edge
const MZ0 := -44.0                     # maze north edge (it runs toward -z)
const ENTRY := Vector2i(4, 0)
const EXIT := Vector2i(4, ROWS - 1)

const LILAC := Color(0.72, 0.6, 0.92)
const ROSE := Color(0.95, 0.55, 0.62)
const TEAL := Color(0.35, 0.75, 0.75)
const GOLD := Color(0.95, 0.78, 0.35)

var walls_r: Array = []                # walls_r[c][r]: wall between (c, r) and (c + 1, r)
var walls_d: Array = []                # walls_d[c][r]: wall between (c, r) and (c, r + 1)
var reels: Array[MeshInstance3D] = []
var clock_hands: Array[Node3D] = []
var receptionist: Node3D = null
var rec_upstairs := false
var rec_line := 0
var has_file := false
var stamped := false
var attendant: Node3D = null
var attendant_spots: Array[Vector3] = []
var attendant_at := 0
var capsule: MeshInstance3D = null
var capsule_t := 0.0
var capsule_waiting := false
var slips_read := 0
var clack_timer := 0.0
var chatter_timer := 0.0
var slide_label: Label3D = null
var slide_index := 0
var terminal_label: Label3D = null
var terminal_index := 0
var car: AnimatableBody3D = null
var riding := false
var ride_v := 0.0

const SLIPS := [
	"A capsule, with a slip inside: TRAVELER, LILAC. ARRIVED BY SLIDE. FILE UPSTAIRS. FOLLOW YOUR COLOUR.",
	"Another slip: TRAVELER, LILAC. STILL CARRYING OWN LIGHT. PLEASE NOTE ON FILE.",
	"Another slip: TRAVELER, LILAC. PHOTOGRAPH MISSING. RECEPTIONIST TO STAMP.",
	"Another slip: TRAVELER, LILAC. HAS BEEN READING THESE SLIPS.",
	"Another slip, blank, except for a small drawing of a meadow.",
]

const SLIDES := [
	"THE OFFICE OF TOMORROW\n\n+----------+\n| BOARD  * |== LOUNGE\n+----------+\n| MACHINES |\n+---+  +---+\n    STAIRS\n\n* YOU ARE HERE",
	"AGENDA\n\n1. THE TRAVELER\n2. THE TRAVELER'S LIGHT\n3. ANY OTHER BUSINESS",
	"THE TRAVELER\n\n[ PHOTOGRAPH MISSING ]",
	"FORECAST\n\nTOMORROW:\nSAME AS TODAY",
	"THANK YOU FOR ATTENDING\n\nPLEASE TAKE THE CHAIR\nAT THE HEAD OF THE TABLE",
]

const TERMINAL := [
	["WHERE AM I", "YOU ARE AT A TERMINAL.\nTHANK YOU FOR ASKING."],
	["WHERE IS MEADOW RUN", "THAT FILE IS NOT AVAILABLE\nAT THIS TIME.\nPLEASE HOLD THE GLOW."],
	["WHO SPEAKS THROUGH THE BUSTS", "EVERY HEAD IS LISTENING.\nNO HEAD IS ASKED."],
	["WHAT TIME IS IT", "EARLIER THAN IT WAS."],
	["AM I EXPECTED", "YES."],
	["HOW DO I LEAVE", "BY ELEVATOR.\nIT STOPS WHERE IT STOPS."],
]


func _ready() -> void:
	rng.seed = 1981
	level_index = 5
	level_title = "Meridian Conclave"
	start_pos = Vector3(0, 0.1, 1.8)
	start_yaw = 0.0
	start_zone = "typing"
	kill_y = -15.0
	intro_line = "Good morning, and welcome to Meridian Conclave. Every Foldren here receives a purpose. I choose them myself. Please take a number."
	_gen_maze()
	_build_outside()
	_build_reception()
	_build_typing_pool()
	_build_maze()
	_build_stair_hall()
	_build_machines()
	_build_boardroom()
	_build_lounge()
	_build_elevator()
	_build_figures()
	_fold_dress()
	_build_areas()


func _carpet(c: Color) -> ShaderMaterial:
	return surf("carpet", c, c.darkened(0.25), c.lightened(0.15), 0.4, 0.95, 0.3)


func _plaster(c: Color) -> ShaderMaterial:
	return surf("plaster", c, c.darkened(0.1), c, 1.0, 0.85, 0.2)


# ---------------------------------------------------------------- the maze, worked out first

func _gen_maze() -> void:
	walls_r.clear()
	walls_d.clear()
	for c in COLS:
		walls_r.append([])
		walls_d.append([])
		for r in ROWS:
			walls_r[c].append(true)
			walls_d[c].append(true)
	var seen := {ENTRY: true}
	var stack: Array = [ENTRY]
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var opts: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if n.x >= 0 and n.x < COLS and n.y >= 0 and n.y < ROWS and not seen.has(n):
				opts.append(n)
		if opts.is_empty():
			stack.pop_back()
			continue
		var nxt: Vector2i = opts[rng.randi() % opts.size()]
		_open(cur, nxt)
		seen[nxt] = true
		stack.append(nxt)
	# A few extra gaps, so there is more than one way round.
	for i in 9:
		var c := rng.randi_range(0, COLS - 2)
		var r := rng.randi_range(0, ROWS - 2)
		if rng.randf() < 0.5:
			walls_r[c][r] = false
		else:
			walls_d[c][r] = false


func _open(a: Vector2i, b: Vector2i) -> void:
	if b.x == a.x + 1:
		walls_r[a.x][a.y] = false
	elif b.x == a.x - 1:
		walls_r[b.x][b.y] = false
	elif b.y == a.y + 1:
		walls_d[a.x][a.y] = false
	else:
		walls_d[b.x][b.y] = false


func _ways(cell: Vector2i) -> Array:
	var out: Array = []
	var c := cell.x
	var r := cell.y
	if c < COLS - 1 and not walls_r[c][r]:
		out.append(Vector2i(c + 1, r))
	if c > 0 and not walls_r[c - 1][r]:
		out.append(Vector2i(c - 1, r))
	if r < ROWS - 1 and not walls_d[c][r]:
		out.append(Vector2i(c, r + 1))
	if r > 0 and not walls_d[c][r - 1]:
		out.append(Vector2i(c, r - 1))
	return out


func _path(a: Vector2i, b: Vector2i) -> Array:
	var came := {a: a}
	var queue: Array = [a]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == b:
			break
		for n in _ways(cur):
			if not came.has(n):
				came[n] = cur
				queue.append(n)
	var out: Array = [b]
	var at: Vector2i = b
	while at != a:
		at = came[at]
		out.push_front(at)
	return out


func _cell_pos(cell: Vector2i, y := 0.0) -> Vector3:
	return Vector3(MX0 + cell.x * CELL + CELL / 2.0, y, MZ0 - cell.y * CELL - CELL / 2.0)


func _dead_ends() -> Array:
	var out: Array = []
	for c in COLS:
		for r in ROWS:
			var cell := Vector2i(c, r)
			if cell != ENTRY and cell != EXIT and _ways(cell).size() == 1:
				out.append(cell)
	return out


## Coloured ink stamps on the floor along a list of points.
func _stamp_trail(points: Array, color: Color, side: float) -> void:
	var stamp_m := mat(color, 0.6, color, 0.35)
	var dark_m := mat(color.darkened(0.35), 0.6)
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := b - a
		d.y = 0.0
		var length := d.length()
		if length < 0.01:
			continue
		var dir := d / length
		var off := Vector3(-dir.z, 0, dir.x) * side
		var yaw := atan2(dir.x, dir.z)
		var k := 0.7
		while k < length:
			var p := a + dir * k + off
			mesh(box_mesh(Vector3(0.3, 0.012, 0.22)), stamp_m, p + Vector3(0, 0.008, 0), Vector3(0, yaw + rng.randf_range(-0.15, 0.15), 0), null, false)
			mesh(box_mesh(Vector3(0.16, 0.014, 0.1)), dark_m, p + Vector3(0, 0.01, 0), Vector3(0, yaw, 0), null, false)
			k += 1.5


# ---------------------------------------------------------------- outside: the night city

func _build_outside() -> void:
	sky_dome(Vector3(40, -40, -40), 520.0, Color(0.05, 0.06, 0.16), Color(0.28, 0.16, 0.3), 1.0)
	var ground := mat(Color(0.03, 0.03, 0.06), 1.0)
	mesh(box_mesh(Vector3(900, 0.2, 900)), ground, Vector3(250, -45, -40), Vector3.ZERO, null, false)
	# City lights far below, as one multimesh.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box_mesh(Vector3(0.8, 0.8, 0.8))
	var count := 900 if not on_phone else 350
	mm.instance_count = count
	for i in count:
		var p := Vector3(rng.randf_range(60, 480), -44.5, rng.randf_range(-320, 240))
		mm.set_instance_transform(i, Transform3D(Basis(), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = glow(Color(1.0, 0.75, 0.45), 2.0)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# Office towers, dark with a few lit floors.
	var tower_m := mat(Color(0.08, 0.08, 0.12), 0.8)
	var lit_m := glow(Color(0.95, 0.85, 0.6), 0.8)
	for i in 10:
		var p := Vector3(rng.randf_range(80, 300), -45, rng.randf_range(-250, 150))
		var h := rng.randf_range(40, 120)
		var w := rng.randf_range(12, 24)
		mesh(box_mesh(Vector3(w, h, w)), tower_m, p + Vector3(0, h / 2.0, 0), Vector3.ZERO, null, false)
		for f in 4:
			var fy := rng.randf_range(4, h - 3)
			mesh(box_mesh(Vector3(w + 0.1, 1.2, w + 0.1)), lit_m, p + Vector3(0, fy, 0), Vector3.ZERO, null, false)
	# The Drapevine Mires tower, the next wing: a tall round stack with every window lit.
	var pod_dark := mat(Color(0.2, 0.18, 0.26), 0.8)
	var pod_lit := glow(Color(1.0, 0.72, 0.45), 1.6)
	var base := Vector3(190, -45, -70)
	for b in 26:
		var y := b * 6.0
		mesh(cyl(20, 20, 4.4, 32), pod_dark, base + Vector3(0, y + 2.2, 0), Vector3.ZERO, null, false)
		mesh(cyl(20.2, 20.2, 1.6, 32), pod_lit, base + Vector3(0, y + 5.2, 0), Vector3.ZERO, null, false)
	mesh(cyl(6, 20, 10, 32), pod_dark, base + Vector3(0, 161, 0), Vector3.ZERO, null, false)
	var beacon := omni(base + Vector3(0, 168, 0), Color(1.0, 0.4, 0.4), 2.0, 30.0)
	beacon.shadow_enabled = false


# ---------------------------------------------------------------- ground floor

func _build_reception() -> void:
	var floor_m := surf("terrazzo", Color(0.9, 0.86, 0.78), Color(0.6, 0.45, 0.4), Color(0.85, 0.8, 0.72), 1.0, 0.4, 0.2)
	var wall_m := _plaster(Color(0.93, 0.9, 0.82))
	box_room(Vector3(0, 0, -5), Vector3(16, 4.5, 18), floor_m, wall_m, mat(Color(0.95, 0.93, 0.88), 0.9), {"n": [[8.0, 3.0, 3.0]]})
	# Where the slide comes out: a hatch in the ceiling and a soft orange mat.
	mesh(cyl(1.0, 1.0, 0.1, 24), mat(Color(0.05, 0.05, 0.08), 1.0), Vector3(0, 4.45, 2.0), Vector3.ZERO, null, false)
	mesh(box_mesh(Vector3(2.6, 0.12, 2.6)), _carpet(Color(0.95, 0.55, 0.3)), Vector3(0, 0.06, 2.0), Vector3.ZERO, null, false)
	inspect(Vector3(0, 0.5, 2.0), Vector3(2.6, 1.0, 2.6), "Look at the mat", "A soft orange mat right under the hatch. It is worn in exactly the shape of someone landing.")
	omni(Vector3(0, 4.0, -2.0), Color(1.0, 0.92, 0.8), 1.0, 10.0)
	omni(Vector3(0, 4.0, -11.0), Color(1.0, 0.92, 0.8), 1.0, 10.0)
	# The desk.
	var desk_m := glazed_mat(Color(0.35, 0.65, 0.6))
	block(Vector3(5.0, 1.1, 0.9), Vector3(0, 0.55, -8.4), desk_m)
	block(Vector3(5.2, 0.06, 1.1), Vector3(0, 1.13, -8.4), glazed_mat(Color(0.95, 0.92, 0.85)))
	sign_board("RECEPTION", Vector3(0, 3.3, -13.75), 0.0, 3.0, 0.6, Color(0.35, 0.65, 0.6), Color(1, 1, 1), 48)
	# The clock on the west wall. It runs backward.
	var face := mesh(cyl(0.6, 0.6, 0.06, 32), glazed_mat(Color(0.98, 0.96, 0.9)), Vector3(-7.8, 3.0, -6.0), Vector3(0, 0, PI / 2.0))
	face.name = "Clock"
	for i in 12:
		var a := TAU * i / 12.0
		mesh(box_mesh(Vector3(0.02, 0.08, 0.02)), mat(Color(0.1, 0.1, 0.1)), Vector3(-7.76, 3.0 + cos(a) * 0.5, -6.0 + sin(a) * 0.5), Vector3(a, 0, 0), null, false)
	for len_w in [[0.28, 0.035], [0.45, 0.02]]:
		var pivot := Node3D.new()
		pivot.position = Vector3(-7.74, 3.0, -6.0)
		add_child(pivot)
		mesh(box_mesh(Vector3(0.02, len_w[0], len_w[1])), mat(Color(0.12, 0.1, 0.1)), Vector3(0, len_w[0] / 2.0, 0), Vector3.ZERO, pivot, false)
		clock_hands.append(pivot)
	inspect(Vector3(-7.6, 3.0, -6.0), Vector3(0.6, 1.4, 1.4), "Look at the clock", "The office clock. It runs backward, very steadily, as if it has somewhere earlier to be.")
	# Take a number.
	block(Vector3(0.5, 1.3, 0.4), Vector3(6.8, 0.65, -2.5), glazed_mat(Color(0.9, 0.3, 0.3)))
	label("TAKE A NUMBER", Vector3(6.8, 1.15, -2.29), Vector3.ZERO, 18, Color(1, 1, 1))
	inspect(Vector3(6.8, 0.9, -2.2), Vector3(0.7, 1.2, 0.6), "Take a number", "You take a number. It says 0. Above the desk a little sign says NOW SERVING 0. Nobody calls it.")
	# Waiting chairs along the east wall.
	var chair_m := glazed_mat(Color(0.95, 0.6, 0.3))
	for i in 4:
		var z := -4.5 - i * 1.3
		block(Vector3(0.8, 0.45, 0.8), Vector3(7.2, 0.23, z), chair_m)
		mesh(box_mesh(Vector3(0.12, 0.8, 0.8)), chair_m, Vector3(7.6, 0.8, z), Vector3.ZERO, null, false)
	seat(Vector3(7.2, 0.5, -6.5), -PI / 2.0, "Please wait to be called. You will not be called. Please wait.")
	speaking_bust(Vector3(-7.5, 0, 0.5), PI / 2.0, [
		"You came down the slide. Good. Most people drink the Indigo before that one and forget their weight.",
		"The offices keep a file on everyone who passes through. Yours is upstairs, with your colour on it.",
		"Follow the lilac on the floor. The other colours belong to other people. They lead to other endings.",
		"When she stamps your file, keep the glow it gives you. Your star seed will want every glow you can carry.",
	])
	visitor_card(Vector3(1.6, 1.17, -8.3), 0.3, "On the desk: \"I asked where my file was. She said, upstairs, follow your colour. I asked what my colour was. She looked at my robe for a long time.\"")


func _build_typing_pool() -> void:
	var floor_m := _carpet(Color(0.62, 0.45, 0.32))
	var wall_m := _plaster(Color(0.92, 0.86, 0.74))
	slab(-16, 16, -14, -84, 0, floor_m)
	wall_line(Vector3(-16, 0, -14), Vector3(-8, 0, -14), 4.5, wall_m)
	wall_line(Vector3(8, 0, -14), Vector3(16, 0, -14), 4.5, wall_m)
	wall_line(Vector3(-16, 0, -14), Vector3(-16, 0, -84), 4.5, wall_m)
	wall_line(Vector3(16, 0, -14), Vector3(16, 0, -84), 4.5, wall_m)
	wall_line(Vector3(-16, 0, -44), Vector3(16, 0, -44), 4.5, wall_m, [[18.0, 3.0, 3.0]])
	# The first floor is one thick slab over the whole ground floor: its underside is our ceiling.
	slab(-16, 16, -14, -44, 6.0, _carpet(Color(0.55, 0.3, 0.35)), 1.5)
	slab(-16, 16, -44, -84, 6.0, surf("tile", Color(0.85, 0.87, 0.88), Color(0.5, 0.55, 0.6), Color(0.7, 0.72, 0.74), 0.6, 0.4, 0.2), 1.5)
	for z in [-19.0, -29.0, -39.0]:
		for x in [-8.0, 0.0, 8.0]:
			mesh(box_mesh(Vector3(3.0, 0.06, 0.9)), glow(Color(1.0, 0.97, 0.9), 1.5), Vector3(x, 4.47, z), Vector3.ZERO, null, false)
		omni(Vector3(0, 3.8, z), Color(1.0, 0.95, 0.85), 0.9, 12.0)
	# Desks in rows, each with a typewriter typing the same line.
	var desk_m := glazed_mat(Color(0.85, 0.75, 0.55))
	var tw_m := glazed_mat(Color(0.3, 0.55, 0.5))
	var paper_m := mat(Color(0.98, 0.97, 0.94), 0.9)
	var chair_m := glazed_mat(Color(0.95, 0.55, 0.3))
	for x in [-11.0, -6.0, 6.0, 11.0]:
		for z in [-18.0, -23.0, -28.0, -33.0, -38.0]:
			block(Vector3(1.8, 0.75, 0.9), Vector3(x, 0.375, z), desk_m)
			mesh(box_mesh(Vector3(0.6, 0.18, 0.45)), tw_m, Vector3(x, 0.84, z + 0.05), Vector3.ZERO, null, false)
			mesh(box_mesh(Vector3(0.36, 0.3, 0.01)), paper_m, Vector3(x, 1.05, z - 0.12), Vector3(-0.25, 0, 0), null, false)
			mesh(box_mesh(Vector3(0.5, 0.45, 0.5)), chair_m, Vector3(x, 0.225, z + 0.85), Vector3.ZERO, null, false)
	inspect(Vector3(-6.0, 1.0, -23.0), Vector3(1.8, 0.8, 1.0), "Read the page", "THE TRAVELER IS EXPECTED. THE TRAVELER IS EXPECTED. THE TRAVELER IS EXPECTED. The same line, all the way down. Every machine in the room is typing it.")
	inspect(Vector3(11.0, 1.0, -38.0), Vector3(1.8, 0.8, 1.0), "Read the page", "THE TRAVELER HAS READ THE PAGE. The ink is still wet.")
	visitor_card(Vector3(6.3, 0.77, -33.1), 0.2, "Under a typewriter: \"Every machine types the same line. I checked them all. I wish I hadn't.\"")
	# The tube post: a pipe along the ceiling, and a mouth for it on the east wall.
	var tube_m := glazed_mat(Color(0.75, 0.8, 0.82))
	mesh(cyl(0.12, 0.12, 31.0, 12), tube_m, Vector3(-0.5, 4.0, -29.0), Vector3(0, 0, PI / 2.0), null, false)
	mesh(cyl(0.12, 0.12, 2.5, 12), tube_m, Vector3(15.0, 2.75, -29.0), Vector3.ZERO, null, false)
	block(Vector3(0.6, 0.8, 0.6), Vector3(15.4, 1.3, -29.0), glazed_mat(Color(0.95, 0.75, 0.3)))
	label("TUBE POST", Vector3(15.08, 1.85, -29.0), Vector3(0, -PI / 2.0, 0), 20, Color(0.3, 0.2, 0.1))
	capsule = mesh(capsule_mesh(0.1, 0.36), glazed_mat(Color(0.9, 0.95, 1.0)), Vector3(-16, 4.0, -29.0), Vector3(0, 0, PI / 2.0), null, false)
	capsule_t = 20.0
	interact_area(self, Vector3(15.0, 1.3, -29.0), Vector3(0.9, 1.0, 0.9), "Open the tube post", func() -> void:
		if not capsule_waiting:
			note("The tube's mouth is empty. Somewhere in the ceiling, a capsule is on its way.")
			return
		capsule_waiting = false
		capsule.visible = false
		note(SLIPS[mini(slips_read, SLIPS.size() - 1)], 8.0)
		slips_read += 1)
	# The lilac trail begins at the reception door.
	_stamp_trail([Vector3(0, 0, -13.0), Vector3(0, 0, -41.5), Vector3(2, 0, -43.0)], LILAC, 0.0)
	_stamp_trail([Vector3(0, 0, -13.0), Vector3(0, 0, -41.5), Vector3(2, 0, -43.0)], ROSE, 0.4)
	_stamp_trail([Vector3(0, 0, -13.0), Vector3(0, 0, -41.5), Vector3(2, 0, -43.0)], GOLD, -0.4)


func _build_maze() -> void:
	var colors := {0: _plaster(ROSE.lightened(0.35)), 1: _plaster(TEAL.lightened(0.4)), 2: _plaster(GOLD.lightened(0.35)), 3: _plaster(Color(0.7, 0.88, 0.75))}
	var trim_m := glazed_mat(Color(0.95, 0.93, 0.88))
	var H := 1.7
	for c in COLS:
		for r in ROWS:
			var quad := (0 if c < 4 else 1) + (0 if r < 5 else 2)
			var m: Material = colors[quad]
			var cp := _cell_pos(Vector2i(c, r))
			if c < COLS - 1 and walls_r[c][r]:
				var p := Vector3(MX0 + (c + 1) * CELL, H / 2.0, cp.z)
				block(Vector3(0.12, H, CELL + 0.12), p, m)
				mesh(box_mesh(Vector3(0.16, 0.05, CELL + 0.16)), trim_m, p + Vector3(0, H / 2.0, 0), Vector3.ZERO, null, false)
			if r < ROWS - 1 and walls_d[c][r]:
				var p := Vector3(cp.x, H / 2.0, MZ0 - (r + 1) * CELL)
				block(Vector3(CELL + 0.12, H, 0.12), p, m)
				mesh(box_mesh(Vector3(CELL + 0.16, 0.05, 0.16)), trim_m, p + Vector3(0, H / 2.0, 0), Vector3.ZERO, null, false)
	wall_line(Vector3(-16, 0, -84), Vector3(16, 0, -84), 4.5, _plaster(Color(0.92, 0.86, 0.74)), [[18.0, 3.0, 3.0]])
	for z in [-50.0, -62.0, -74.0]:
		for x in [-10.0, 0.0, 10.0]:
			mesh(box_mesh(Vector3(2.4, 0.06, 0.6)), glow(Color(0.95, 1.0, 0.95), 1.2), Vector3(x, 4.47, z), Vector3.ZERO, null, false)
		omni(Vector3(0, 3.8, z), Color(0.92, 1.0, 0.95), 0.7, 14.0)
	# Your colour's trail, from the door to the stair hall.
	var route := _path(ENTRY, EXIT)
	var pts: Array = [Vector3(2, 0, -44.5)]
	for cell in route:
		pts.append(_cell_pos(cell))
	pts.append(Vector3(2, 0, -83.5))
	_stamp_trail(pts, LILAC, 0.0)
	# Desks in the dead ends. One has your name on it; other colours lead to other people's.
	var ends := _dead_ends()
	ends.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _path(ENTRY, a).size() < _path(ENTRY, b).size())
	var mine_i := ends.size() / 2
	var others := [[ROSE, "ROSE", "A file with someone else's colour on it. ROSE. TOLL PAID: FACE. Where the photograph should be is a smile with nobody around it."],
		[GOLD, "GOLD", "A file marked GOLD. TOLL PAID: NAME. The name line has been carefully rubbed out, and then signed, in the same hand, THANK YOU."],
		[TEAL, "TEAL", "A file marked TEAL. TOLL PAID: SHADOW. Paper-clipped to it, a photograph of an empty floor in bright sun."]]
	var other_i := 0
	for i in ends.size():
		var cell: Vector2i = ends[i]
		var open_dir: Vector2i = _ways(cell)[0] - cell
		var into := Vector3(open_dir.x, 0, -open_dir.y)    # +row runs toward -z
		var desk_p := _cell_pos(cell) - into * 1.1
		var yaw := atan2(into.x, into.z)
		block(Vector3(1.6, 0.75, 0.8), desk_p + Vector3(0, 0.375, 0), glazed_mat(Color(0.88, 0.82, 0.7)), Vector3(0, yaw, 0))
		mesh(box_mesh(Vector3(0.45, 0.38, 0.4)), glazed_mat(Color(0.9, 0.88, 0.8)), desk_p + Vector3(0, 0.95, 0) - into * 0.1, Vector3(0, yaw, 0), null, false)
		mesh(box_mesh(Vector3(0.34, 0.24, 0.02)), glow(Color(0.5, 0.9, 0.7), 0.6), desk_p + Vector3(0, 0.97, 0) + into * 0.11, Vector3(0, yaw, 0), null, false)
		attendant_spots.append(desk_p + into * 0.95)
		if i == mine_i:
			label("TRAVELER · LILAC", desk_p + Vector3(0, 0.83, 0) + into * 0.38, Vector3(0, yaw, 0), 22, LILAC.darkened(0.3))
			seat(desk_p + into * 0.9 + Vector3(0, 0.45, 0), yaw, "This is your desk. The chair is still warm. Please make yourself at home.")
			block(Vector3(0.5, 0.45, 0.5), desk_p + into * 0.9 + Vector3(0, 0.225, 0), glazed_mat(LILAC))
			inspect(desk_p + Vector3(0, 0.9, 0), Vector3(1.6, 0.6, 0.8), "Look at the desk", "A nameplate with your colour on it. The in-tray holds one slip: PLEASE WAIT HERE. OR DON'T. Either is fine.")
		elif other_i < others.size() and i != mine_i:
			var o: Array = others[other_i]
			other_i += 1
			var tpts: Array = [Vector3(2, 0, -44.5)]
			for step in _path(ENTRY, cell):
				tpts.append(_cell_pos(step))
			_stamp_trail(tpts, o[0], 0.4 if other_i % 2 == 1 else -0.4)
			label("TRAVELER · " + str(o[1]), desk_p + Vector3(0, 0.83, 0) + into * 0.38, Vector3(0, yaw, 0), 22, (o[0] as Color).darkened(0.3))
			inspect(desk_p + Vector3(0, 0.9, 0), Vector3(1.6, 0.6, 0.8), "Open the file", o[2], 8.0)
	attendant_spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	visitor_card(_cell_pos(route[route.size() / 3]) + Vector3(0.6, 0.02, 0.6), 0.5, "On the carpet: \"I followed the gold stamps. They led to a file with a stranger's name in it. Follow your own colour.\"")


func _build_stair_hall() -> void:
	var floor_m := surf("terrazzo", Color(0.85, 0.82, 0.78), Color(0.5, 0.4, 0.45), Color(0.8, 0.78, 0.74), 1.0, 0.4, 0.2)
	var wall_m := _plaster(Color(0.88, 0.84, 0.92))
	var step_m := glazed_mat(Color(0.75, 0.62, 0.88))
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	slab(-4, 8, -84, -100, 0, floor_m)
	wall_line(Vector3(-4, 0, -84), Vector3(-4, 0, -100), 10.8, wall_m)
	wall_line(Vector3(8, 0, -84), Vector3(8, 0, -100), 10.8, wall_m)
	wall_line(Vector3(-4, 0, -100), Vector3(8, 0, -100), 10.8, wall_m)
	slab(-4, 8, -84, -100, 10.8, mat(Color(0.9, 0.88, 0.94), 0.9), 0.3)
	# Flight one: up toward -z to a landing at y 3. Flight two: back toward +z to y 6.
	stairs(Vector3(6, 0, -88.5), Vector3(6, 3, -96.0), 2.0, step_m)
	railing(Vector3(4.9, 0, -88.5), Vector3(4.9, 0, -95.0), rail_m)
	railing(Vector3(7.1, 0, -88.5), Vector3(7.1, 0, -95.0), rail_m)
	slab(0, 8, -96, -99.7, 3.0, step_m)
	stairs(Vector3(1.0, 3.0, -96.0), Vector3(1.0, 6.0, -88.2), 2.0, step_m)
	railing(Vector3(2.1, 3.0, -96.0), Vector3(4.9, 3.0, -96.0), rail_m)
	railing(Vector3(7.1, 3.0, -96.0), Vector3(8.0, 3.0, -96.0), rail_m)
	slab(-4, 8, -84, -88, 6.0, floor_m)
	railing(Vector3(2.1, 6.0, -88.0), Vector3(8.0, 6.0, -88.0), rail_m)
	railing(Vector3(-4.0, 6.0, -88.0), Vector3(-0.1, 6.0, -88.0), rail_m)
	sign_board("FLOOR 1", Vector3(7.85, 4.5, -97.5), -PI / 2.0, 1.6, 0.5, Color(0.75, 0.62, 0.88), Color(1, 1, 1), 34)
	sign_board("FLOOR 1", Vector3(7.85, 8.2, -86.0), -PI / 2.0, 1.6, 0.5, Color(0.75, 0.62, 0.88), Color(1, 1, 1), 34)
	inspect(Vector3(7.6, 4.5, -97.5), Vector3(0.6, 1.0, 1.8), "Read the sign", "FLOOR 1. The sign at the top says FLOOR 1 too. Both are right, according to a note taped under this one.")
	omni(Vector3(2, 5.0, -92), Color(0.95, 0.9, 1.0), 1.0, 12.0)
	omni(Vector3(2, 9.5, -92), Color(0.95, 0.9, 1.0), 0.8, 12.0)
	_stamp_trail([Vector3(2, 0, -84.5), Vector3(2, 0, -87.5), Vector3(6, 0, -87.8)], LILAC, 0.0)


# ---------------------------------------------------------------- first floor

func _build_machines() -> void:
	var wall_m := _plaster(Color(0.86, 0.88, 0.9))
	wall_line(Vector3(-16, 6, -44), Vector3(-16, 6, -84), 4.5, wall_m)
	wall_line(Vector3(16, 6, -44), Vector3(16, 6, -84), 4.5, wall_m)
	wall_line(Vector3(-16, 6, -44), Vector3(16, 6, -44), 4.5, wall_m, [[16.0, 3.0, 3.0]])
	wall_line(Vector3(-16, 6, -84), Vector3(16, 6, -84), 4.5, wall_m, [[18.0, 3.0, 3.0]])
	slab(-16, 16, -14, -84, 10.8, mat(Color(0.92, 0.92, 0.94), 0.9), 0.3)
	for z in [-50.0, -64.0, -78.0]:
		for x in [-9.0, 9.0]:
			mesh(box_mesh(Vector3(4.0, 0.06, 0.5)), glow(Color(0.85, 0.95, 1.0), 1.5), Vector3(x, 10.47, z), Vector3.ZERO, null, false)
		omni(Vector3(0, 9.8, z), Color(0.85, 0.95, 1.0), 0.8, 16.0)
	# Rows of tape machines with a clear aisle at x 2 and a cross aisle along the far wall.
	var cab_m := glazed_mat(Color(0.88, 0.86, 0.8))
	var reel_m := glazed_mat(Color(0.25, 0.25, 0.28))
	var panel_m := glazed_mat(Color(0.3, 0.45, 0.6))
	var step := 1.4 if not on_phone else 2.8
	for z in [-52.0, -60.0, -68.0, -76.0]:
		for run in [[-14.6, -0.5], [4.5, 14.6]]:
			var x: float = run[0] + 0.7
			while x < run[1]:
				block(Vector3(1.2, 2.2, 0.7), Vector3(x, 7.1, z), cab_m)
				mesh(box_mesh(Vector3(1.0, 0.5, 0.02)), panel_m, Vector3(x, 6.6, z + 0.36), Vector3.ZERO, null, false)
				for rx in [-0.28, 0.28]:
					var reel := mesh(cyl(0.22, 0.22, 0.04, 16), reel_m, Vector3(x + rx, 7.7, z + 0.37), Vector3(PI / 2.0, 0, 0), null, false)
					reels.append(reel)
				x += step
	# A printer at the end of each row, paper spilling onto the floor.
	for z in [-52.0, -68.0]:
		block(Vector3(1.0, 1.0, 0.7), Vector3(3.6, 6.5, z - 2.0), glazed_mat(Color(0.9, 0.6, 0.35)))
		mesh(box_mesh(Vector3(0.6, 0.01, 1.6)), mat(Color(0.97, 0.97, 0.94), 0.9), Vector3(3.6, 6.01, z - 3.0), Vector3.ZERO, null, false)
	inspect(Vector3(3.6, 7.0, -54.0), Vector3(1.2, 1.2, 1.0), "Read the printout", "Continuous paper, printing very fast: a list of every door you have walked through, in order. The last line is still being typed.")
	# The terminal, by the door you came in.
	block(Vector3(0.9, 1.1, 0.8), Vector3(-1.6, 6.55, -80.0), glazed_mat(Color(0.85, 0.82, 0.75)))
	mesh(box_mesh(Vector3(0.05, 0.5, 0.7)), glow(Color(0.2, 0.6, 0.35), 0.5), Vector3(-1.13, 7.4, -80.0), Vector3(0, 0, -0.15), null, false)
	terminal_label = label("READY.\n> _", Vector3(-1.1, 7.42, -80.0), Vector3(0, PI / 2.0, -0.15), 14, Color(0.6, 1.0, 0.7))
	interact_area(self, Vector3(-1.0, 7.1, -80.0), Vector3(0.8, 1.0, 1.0), "Type a question", func() -> void:
		var qa: Array = TERMINAL[terminal_index % TERMINAL.size()]
		terminal_index += 1
		terminal_label.text = "> " + str(qa[0]) + "?\n\n" + str(qa[1])
		sfx.call("click")
		note("You type: " + str(qa[0]).capitalize() + "? The terminal answers politely.", 4.0))
	# The archive along the far wall. Your drawer has your colour on it.
	var arch_m := glazed_mat(Color(0.7, 0.72, 0.68))
	block(Vector3(10.0, 1.4, 0.7), Vector3(-10.0, 6.7, -44.65), arch_m)
	var names := ["ROSE", "GOLD", "LILAC", "TEAL", "MINT", "PLUM", "CORAL"]
	var cols := [ROSE, GOLD, LILAC, TEAL, Color(0.6, 0.85, 0.7), Color(0.6, 0.35, 0.6), Color(0.95, 0.5, 0.4)]
	for i in names.size():
		var x := -14.3 + i * 1.4
		mesh(box_mesh(Vector3(1.2, 0.5, 0.04)), glazed_mat(cols[i]), Vector3(x, 6.9, -44.28), Vector3.ZERO, null, false)
		label(names[i], Vector3(x, 6.9, -44.25), Vector3.ZERO, 22, Color(0.15, 0.1, 0.15))
	interact_area(self, Vector3(-11.5, 6.9, -44.4), Vector3(1.2, 0.8, 0.8), "Open the lilac drawer", func() -> void:
		if has_file:
			note("The drawer is empty now. It smells faintly of rain.")
			return
		has_file = true
		sfx.call("click")
		note("Your file. TRAVELER, LILAC. ARRIVED: NOT YET. Where the photograph should be there is a blank square, and beside it a box marked STAMP HERE.", 9.0)
		get_tree().create_timer(9.5).timeout.connect(func() -> void:
			if is_inside_tree() and not stamped:
				main.call("announce", "Would the traveler in lilac please bring their file to the front desk. Thank you.", 6.0)))
	for x in [-14.3, -12.9, -8.7, -7.3, -5.9]:
		inspect(Vector3(x, 6.9, -44.4), Vector3(1.2, 0.8, 0.8), "Open the drawer", "Someone else's colour. The drawer is locked, kindly.")
	_stamp_trail([Vector3(2, 6, -84.5), Vector3(2, 6, -47.2), Vector3(-11.5, 6, -47.2), Vector3(-11.5, 6, -45.4)], LILAC, 0.0)


func _build_boardroom() -> void:
	var wall_m := surf("wood", Color(0.55, 0.35, 0.22), Color(0.4, 0.25, 0.15), Color(0.3, 0.2, 0.12), 0.8)
	var plaster := _plaster(Color(0.92, 0.88, 0.82))
	wall_line(Vector3(-10, 6, -14), Vector3(-10, 6, -44), 4.5, wall_m)
	wall_line(Vector3(-10, 6, -14), Vector3(10, 6, -14), 4.5, plaster)
	wall_line(Vector3(-10, 6, -20), Vector3(10, 6, -20), 4.5, wall_m, [[10.0, 3.0, 3.0]])
	wall_line(Vector3(10, 6, -14), Vector3(10, 6, -44), 4.5, wall_m, [[18.0, 3.0, 3.0]])
	# The long table, the chairs, and the empty one at the head.
	block(Vector3(3.0, 0.76, 14.0), Vector3(0, 6.38, -32.0), glazed_mat(Color(0.35, 0.22, 0.15)))
	var chair_m := glazed_mat(Color(0.9, 0.45, 0.3))
	for i in 7:
		var z := -26.0 - i * 2.0
		for sx in [-1.0, 1.0]:
			block(Vector3(0.55, 0.48, 0.55), Vector3(sx * 2.0, 6.24, z), chair_m)
			mesh(box_mesh(Vector3(0.1, 0.8, 0.55)), chair_m, Vector3(sx * 2.32, 6.85, z), Vector3.ZERO, null, false)
	block(Vector3(0.75, 0.5, 0.7), Vector3(0, 6.25, -40.1), glazed_mat(LILAC))
	mesh(box_mesh(Vector3(0.75, 1.4, 0.12)), glazed_mat(LILAC), Vector3(0, 7.2, -40.5), Vector3.ZERO, null, false)
	seat(Vector3(0, 6.5, -40.1), PI, "The chair at the head of the table fits you exactly. The meeting can begin whenever you are ready. It has been ready for some time.")
	# Water glasses, one per place, all poured, none touched.
	for i in 7:
		for sx in [-1.0, 1.0]:
			mesh(cyl(0.04, 0.035, 0.12, 10), mat(Color(0.85, 0.95, 1.0, 0.5), 0.05), Vector3(sx * 1.1, 6.82, -26.0 - i * 2.0), Vector3.ZERO, null, false)
	# The projector, and its screen on the north wall.
	block(Vector3(0.5, 0.3, 0.6), Vector3(0, 6.91, -26.5), glazed_mat(Color(0.25, 0.25, 0.28)))
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 7.0, -26.9)
	beam.rotation = Vector3(0.1, 0, 0)
	beam.light_color = Color(0.95, 0.95, 1.0)
	beam.light_energy = 2.0
	beam.spot_range = 20.0
	beam.spot_angle = 9.0
	add_child(beam)
	mesh(box_mesh(Vector3(4.6, 2.8, 0.04)), mat(Color(0.96, 0.96, 0.98), 0.9, Color(0.9, 0.92, 1.0), 0.35), Vector3(0, 8.4, -43.8), Vector3.ZERO, null, false)
	slide_label = label(SLIDES[0], Vector3(0, 8.4, -43.76), Vector3.ZERO, 22, Color(0.15, 0.15, 0.25))
	interact_area(self, Vector3(0, 7.0, -26.5), Vector3(0.8, 0.7, 0.9), "Next slide", func() -> void:
		slide_index = (slide_index + 1) % SLIDES.size()
		slide_label.text = SLIDES[slide_index]
		sfx.call("click"))
	omni(Vector3(-6, 9.8, -32.0), Color(1.0, 0.85, 0.65), 0.6, 10.0)
	omni(Vector3(6, 9.8, -32.0), Color(1.0, 0.85, 0.65), 0.6, 10.0)
	# The anteroom: a second front desk, and the stand where your seed will be.
	block(Vector3(4.0, 1.1, 0.9), Vector3(0, 6.55, -16.6), glazed_mat(Color(0.35, 0.65, 0.6)))
	block(Vector3(4.2, 0.06, 1.1), Vector3(0, 7.13, -16.6), glazed_mat(Color(0.95, 0.92, 0.85)))
	seed_stand(Vector3(4.0, 6.0, -15.4), 0.0, true)
	omni(Vector3(0, 9.6, -17.0), Color(1.0, 0.92, 0.8), 0.8, 8.0)
	sign_board("FRONT DESK", Vector3(0, 9.0, -14.2), 0.0, 2.6, 0.5, Color(0.35, 0.65, 0.6), Color(1, 1, 1), 40)


func _build_lounge() -> void:
	var floor_m := _carpet(Color(0.35, 0.3, 0.5))
	var wall_m := _plaster(Color(0.85, 0.78, 0.7))
	slab(16, 30, -20, -44, 6.0, floor_m, 1.5)
	mesh(box_mesh(Vector3(6, 0.02, 24)), floor_m, Vector3(13, 6.011, -32), Vector3.ZERO, null, false)
	slab(16, 30, -20, -44, 10.8, mat(Color(0.3, 0.25, 0.35), 0.9), 0.3)
	wall_line(Vector3(16, 6, -44), Vector3(30, 6, -44), 4.5, wall_m)
	wall_line(Vector3(10, 6, -20), Vector3(30, 6, -20), 4.5, wall_m)
	# The great window, with a door in it for the elevator.
	var glass := mat(Color(0.7, 0.8, 1.0, 0.12), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 1.0
	wall_line(Vector3(30, 6, -20), Vector3(30, 6, -44), 4.5, glass, [[21.5, 3.0, 3.0]], 0.08)
	var frame_m := glazed_mat(Color(0.85, 0.82, 0.75))
	for i in 7:
		mesh(box_mesh(Vector3(0.12, 4.5, 0.12)), frame_m, Vector3(30, 8.25, -20.0 - i * 3.33), Vector3.ZERO, null, false)
	mesh(box_mesh(Vector3(0.14, 0.12, 24)), frame_m, Vector3(30, 6.05, -32), Vector3.ZERO, null, false)
	# Low sofas facing the view, lamps, and plants.
	var sofa_m := glazed_mat(Color(0.95, 0.6, 0.35))
	for z in [-26.0, -35.0]:
		# The couch set from Emmanuel's models (see the credits), in orange and avocado.
		if prop("couch", Vector3(22.95, 6.0, z), PI / 2.0) == null:
			block(Vector3(1.0, 0.45, 4.0), Vector3(23.0, 6.225, z), sofa_m)
			block(Vector3(0.3, 0.9, 4.0), Vector3(22.35, 6.45, z), sofa_m)
		prop("shag_rug", Vector3(24.6, 6.005, z), PI / 2.0)
		if prop("coffee_table", Vector3(25.5, 6.0, z), PI / 2.0) == null:
			mesh(cyl(0.5, 0.5, 0.4, 20), glazed_mat(Color(0.98, 0.95, 0.9)), Vector3(25.5, 6.2, z), Vector3.ZERO)
			round_solid(Vector3(25.5, 6.0, z), 0.5, 0.4)
		prop("floor_lamp", Vector3(22.7, 6.0, z - 2.3), 0.0)
		prop("lounge_chair", Vector3(26.0, 6.0, z + 2.3), PI - PI / 2.0)
	seat(Vector3(23.0, 6.5, -26.0), -PI / 2.0, "Take a moment. Tomorrow is not going anywhere. That is rather the point of it.")
	for p in [Vector3(12, 6, -22), Vector3(12, 6, -42), Vector3(28.5, 6, -21.5)]:
		mesh(cyl(0.3, 0.22, 0.6, 12), glazed_mat(Color(0.95, 0.95, 0.92)), p + Vector3(0, 0.3, 0))
		mesh(sphere(0.55), mat(Color(0.3, 0.55, 0.35), 0.9), p + Vector3(0, 1.05, 0))
		round_solid(p, 0.35, 1.2)
	omni(Vector3(18, 8.0, -24), Color(1.0, 0.75, 0.5), 0.8, 9.0)
	omni(Vector3(18, 8.0, -40), Color(1.0, 0.75, 0.5), 0.8, 9.0)
	inspect(Vector3(29.6, 7.6, -30.0), Vector3(0.6, 2.0, 6.0), "Look out", "The city, all lit up and very far down. Off to the right is a round tower stacked with little lit rooms. Somebody is home in every one.")
	visitor_card(Vector3(25.5, 6.49, -35.0), 0.7, "On the coffee table: \"From the window you can see where the pods are. The lights are on in every one. I counted until I lost count, then I started again.\"")


func _build_elevator() -> void:
	# The glass car waits outside the window. Its frame runs down out of sight and up out of sight.
	var frame_m := glazed_mat(Color(0.85, 0.82, 0.75))
	for p in [Vector2(30.15, -39.65), Vector2(33.85, -39.65), Vector2(30.15, -43.35), Vector2(33.85, -43.35)]:
		mesh(cyl(0.08, 0.08, 160, 8), frame_m, Vector3(p.x, 30, p.y), Vector3.ZERO, null, false)
	car = AnimatableBody3D.new()
	car.position = Vector3(32, 6, -41.5)
	car.sync_to_physics = false
	add_child(car)
	var glass := mat(Color(0.75, 0.85, 1.0, 0.15), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var parts := [
		[Vector3(3.6, 0.3, 3.6), Vector3(0, -0.15, 0), glazed_mat(Color(0.9, 0.85, 0.75))],
		[Vector3(0.08, 3.0, 3.6), Vector3(1.8, 1.5, 0), glass],
		[Vector3(3.6, 3.0, 0.08), Vector3(0, 1.5, -1.8), glass],
		[Vector3(3.6, 3.0, 0.08), Vector3(0, 1.5, 1.8), glass],
		[Vector3(3.6, 0.2, 3.6), Vector3(0, 3.1, 0), glazed_mat(Color(0.9, 0.85, 0.75))],
	]
	for part in parts:
		mesh(box_mesh(part[0]), part[2], part[1], Vector3.ZERO, car, false)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = part[0]
		cs.shape = shape
		cs.position = part[1]
		car.add_child(cs)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.7, 0)
	l.light_color = Color(1.0, 0.92, 0.8)
	l.light_energy = 0.8
	l.omni_range = 4.0
	car.add_child(l)
	# The panel: six buttons, and none for where it will stop.
	mesh(box_mesh(Vector3(0.04, 0.9, 0.3)), glazed_mat(Color(0.8, 0.8, 0.82)), Vector3(1.74, 1.4, -1.2), Vector3.ZERO, car, false)
	for i in 6:
		mesh(cyl(0.035, 0.035, 0.02, 10), glazed_mat(Color(0.95, 0.9, 0.7)), Vector3(1.71, 1.1 + i * 0.12, -1.2), Vector3(0, 0, PI / 2.0), car, false)
	exit_at(Vector3(32.2, 7.0, -41.5), Vector3(2.6, 2.0, 2.6), "Going up to the Drapevine Mires. This car does not stop at any floor you can name.", false)


func _build_figures() -> void:
	receptionist = figure("receptionist", Vector3(0, 0, -9.6), 0.0, "work", {"citizen": 14})
	interact_area(receptionist, Vector3(0, 1.3, 0), Vector3(1.0, 1.6, 1.0), "Talk", _talk_receptionist)
	var typist_spots := [Vector3(-11, 0, -16.55), Vector3(6, 0, -21.55), Vector3(-6, 0, -26.55), Vector3(11, 0, -26.55), Vector3(-11, 0, -31.55), Vector3(6, 0, -36.55)]
	for i in typist_spots.size():
		var ty := figure("typist", typist_spots[i], PI, "work", {"citizen": [2, 7, 9, 13, 5, 7][i]})
		if i == 1:
			talker(ty, "A typist", [
				"Don't mind me. I'm nearly at the end of the page.",
				"It's always the same line. It's a very good line.",
			], "hostess")
	attendant = figure("bronze_attendant", attendant_spots[0] if not attendant_spots.is_empty() else Vector3(-10, 0, -50), 0.0, "work")
	talker(attendant, "A bronze attendant", [
		"Your file is being processed. There's no hurry. There never is.",
		"I am a little further along than I was. So are you.",
	], "clerk")
	for z in [-56.0, -72.0]:
		var op := figure("stack", Vector3(1.0, 6.0, z), 0.0, "route", {"waypoints": wps([Vector3(1.0, 6.0, z), Vector3(-13.5, 6.0, z)]), "walk_speed": 0.55})
		if z < -60.0:
			talker(op, "A filer", [
				"Emerge. Your file is in the archive at the far end. Lilac, I believe.",
				"The machines remember everything. That's why we never ask them anything.",
			], "tall")
	var presenter := figure("teacher", Vector3(-3.2, 6.0, -42.6), 0.0, "stand", {"citizen": 5})
	talker(presenter, "The presenter", [
		"Thank you all for coming. Our first item is you.",
		"The projector is yours. Please, go ahead.",
	], "usher")
	var reader := figure("reader", Vector3(23.1, 6.0, -35.0), PI / 2.0, "sit", {"seat_height": 0.45})
	talker(reader, "A reader on the sofa", [
		"I've read this page a hundred times. It keeps ending differently.",
		"The elevator is just outside. It only goes up, so don't worry about choosing.",
	], "child")
	var watcher := figure("traveller", Vector3(28.6, 6.0, -30.5), PI / 2.0, "stand", {"citizen": 3})
	talker(watcher, "A traveler at the window", [
		"I come up here to look at where I'm going next. I never go.",
	], "tall")
	# Vexel at the projector, aiming the light for the Grand Votive.
	var vexel := figure("vexel", Vector3(1.6, 6.0, -27.2), PI, "work")
	talker(vexel, "Vexel", [
		"Uh, yes, Grand Votive. Aiming now.",
		"Diffusion, not confusion. That's the whole job.",
		"My purpose is the light. Somebody else's purpose is standing in it. Mind the beam.",
	], "clerk")


func _talk_receptionist() -> void:
	var line := ""
	if not rec_upstairs:
		var ground := [
			"Welcome to Meridian Conclave. Your purpose is being processed.",
			"Files are kept upstairs. Please follow your colour. Yours is lilac, I think.",
			"Take a number if you like. Everyone is number zero today.",
		]
		line = ground[rec_line % ground.size()]
		rec_line += 1
	elif not has_file:
		line = "I'm up here now. We move with the work. Your file is still in the archive, past the machines."
	elif not stamped:
		stamped = true
		line = "There you are. Let me stamp that for you."
		get_tree().create_timer(2.6).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			sfx.call("click")
			note("She stamps your file: PURPOSE, TO FLOAT TO MEADOW RUN. In the blank square where your photograph should be, a small glow comes on, and then it is beside you, on the stand.", 8.0)
			reveal_seed()
			main.call("announce", "A purpose for the traveler in lilac. To float to Meadow Run. Oh, what a lovely purpose. I chose it myself.", 7.0))
	else:
		line = "You're all processed. The lounge is through the boardroom. The view is very good this evening."
	say(receptionist, "The Receptionist", line, "hostess")


func _build_areas() -> void:
	var carpet := ["carpet", 1.5, 0.0]
	var tile := ["tile", 1.8, 0.05]
	area("typing", Vector3(0, 2.5, -5), Vector3(16, 5, 18), Color(0.95, 0.9, 0.8), 0.006, Color(0.85, 0.8, 0.72), 0.0, ["tile", 1.4, 0.05], "Now serving, number zero. Number zero, please.")
	area("typing", Vector3(0, 2.5, -29), Vector3(32, 5, 30), Color(0.95, 0.88, 0.75), 0.008, Color(0.85, 0.78, 0.66), 0.0, carpet)
	area("cubicles", Vector3(0, 2.5, -64), Vector3(32, 5, 40), Color(0.86, 0.92, 0.86), 0.01, Color(0.78, 0.84, 0.78), 0.0, carpet, "Please keep to your colour. Every colour leads somewhere. Most of them lead somewhere else.")
	area("computers", Vector3(2, 5.5, -92), Vector3(12, 11, 16), Color(0.86, 0.84, 0.94), 0.008, Color(0.8, 0.78, 0.88), 0.0, ["stone", 1.8, 0.1])
	area("computers", Vector3(0, 8.5, -64), Vector3(32, 5, 40), Color(0.82, 0.88, 0.95), 0.008, Color(0.72, 0.8, 0.88), 0.0, tile, "The machines are thinking. Please think quietly.")
	area("boardroom", Vector3(0, 8.5, -29), Vector3(20, 5, 30), Color(0.9, 0.8, 0.7), 0.006, Color(0.75, 0.66, 0.6), 0.0, carpet, "The meeting is about to begin. Please take your seat.")
	area("lounge", Vector3(22, 8.5, -32), Vector3(24, 5, 26), Color(0.4, 0.35, 0.55), 0.004, Color(0.5, 0.45, 0.6), 0.0, carpet, "The executive lounge is open. Please enjoy the view of tomorrow.")


func _tick(delta: float) -> void:
	var p := player.global_position
	for i in clock_hands.size():
		clock_hands[i].rotation.x = t * (0.08 if i == 0 else 0.9)
	for i in reels.size():
		reels[i].rotate_object_local(Vector3.UP, delta * (2.0 + float(i % 3)) * (1.0 if i % 2 == 0 else -1.0))
	# Typewriters clatter, in bursts, while you are in the typing pool.
	if current_area == "typing" and p.z < -14.0:
		clack_timer -= delta
		if clack_timer <= 0.0:
			sfx.call("click")
			clack_timer = rng.randf_range(0.07, 0.22) if fmod(t, 4.0) < 2.6 else rng.randf_range(0.6, 1.1)
	if current_area == "computers" and p.y > 5.0:
		chatter_timer -= delta
		if chatter_timer <= 0.0:
			sfx.call("click")
			chatter_timer = rng.randf_range(0.05, 0.12) if fmod(t, 7.0) < 1.5 else rng.randf_range(1.0, 2.0)
	_tick_capsule(delta)
	_tick_attendant(p)
	_tick_receptionist(p)
	if riding:
		ride_v = minf(ride_v + delta * 1.2, 5.0)
		var dy := ride_v * delta
		car.position.y += dy
		player.global_position.y += dy


func _tick_capsule(delta: float) -> void:
	if capsule_waiting:
		return
	capsule_t -= delta
	if capsule_t > 6.0:
		capsule.visible = false
		return
	capsule.visible = true
	if capsule_t > 1.0:
		capsule.position = Vector3(lerpf(15.0, -16.0, (capsule_t - 1.0) / 5.0), 4.0, -29.0)
		capsule.rotation = Vector3(0, 0, PI / 2.0)
	elif capsule_t > 0.0:
		capsule.position = Vector3(15.0, lerpf(1.6, 4.0, capsule_t), -29.0)
		capsule.rotation = Vector3.ZERO
	else:
		capsule_waiting = true
		capsule.position = Vector3(15.0, 1.75, -29.0)
		capsule_t = 30.0
		if player.global_position.distance_to(capsule.position) < 16.0:
			sfx.call("click")
			note("Thunk. A capsule drops into the tube post.", 3.0)


func _tick_attendant(p: Vector3) -> void:
	if attendant == null or attendant_at >= attendant_spots.size() - 1:
		return
	var here := attendant_spots[attendant_at]
	if Vector2(p.x - here.x, p.z - here.z).length() > 6.0:
		return
	var nxt := attendant_spots[attendant_at + 1]
	if p.z > nxt.z + 2.0 and not player.call("is_point_visible", attendant.global_position + Vector3(0, 1.4, 0)) and not player.call("is_point_visible", nxt + Vector3(0, 1.4, 0)):
		attendant_at += 1
		attendant.global_position = nxt
		attendant.set("home", nxt)


func _tick_receptionist(p: Vector3) -> void:
	if rec_upstairs or not has_file or p.y < 5.0:
		return
	if player.call("is_point_visible", receptionist.global_position + Vector3(0, 1.4, 0)):
		return
	rec_upstairs = true
	var spot := Vector3(0, 6.0, -15.3)
	receptionist.global_position = spot
	receptionist.rotation.y = PI
	receptionist.set("home", spot)


func on_leave() -> void:
	riding = true
	ride_v = 0.0
	player.call("set_look", -PI / 2.0)


## From Emmanuel's Conclave recordings (IMG_49122, 49131, 49132, 49117): heavy curtains
## in orange, magenta, indigo and gold behind the head of the table, a glossy purple
## disc where a speaker would stand, and rows of seated hooded folk in many colours.
func _fold_dress() -> void:
	drapes(Vector3(-9.9, 6.0, -43.82), Vector3(9.9, 6.0, -43.82), 4.4, [Color(0.95, 0.42, 0.14), Color(0.8, 0.26, 0.6), Color(0.28, 0.22, 0.62), Color(0.98, 0.76, 0.22)])
	purple_disc(Vector3(0, 8.7, -43.5), 0.0, 1.5)
	var hoods := [Color(0.98, 0.5, 0.16), Color(0.82, 0.4, 0.75), Color(0.45, 0.42, 0.9), Color(0.92, 0.88, 0.82), Color(0.98, 0.72, 0.2), Color(0.86, 0.3, 0.3)]
	robe_row(Vector3(-8.4, 6.0, -23.0), Vector3(0, 0, -2.0), 8, PI / 2.0, hoods)
	robe_row(Vector3(8.4, 6.0, -22.0), Vector3(0, 0, -2.0), 3, -PI / 2.0, hoods)
	robe_row(Vector3(8.4, 6.0, -36.0), Vector3(0, 0, -2.0), 3, -PI / 2.0, hoods.slice(2) + hoods.slice(0, 2))
