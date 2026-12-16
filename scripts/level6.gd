extends "res://scripts/level_base.gd"
## Level 6, Drapevine Mires (the old Residential Pods). A round housing tower: a ring corridor of pods around an open
## shaft, a spiral ramp down the shaft, and a curtained chapel at the bottom.
##
##   Ring     y 0, the corridor between radius 8 and 12 round the shaft (centre C); twelve pods
##            open off it, each 6 m deep. You arrive in pod 0 (toward +z).
##            Pods 2, 4, 7 and 10 have sleepers whose door plates name the wrong colour.
##            Pod 6 is the laundry, with the wardrobe hall behind it; pod 8 is the play deck.
##   Spiral   inside the shaft, four slow turns down from y 0 to y -16. It passes the same room
##            four times through a window, and each time there is less in it.
##   Chapel   at the bottom, out along pod 1's direction: a corridor of curtains, then the chapel
##            with the Elder and the round blue window that opens onto the next wing.

const C := Vector3(0, 0, -30)
const RING_H := 3.2
const SPIRAL_START := 345.0           # degrees
const SPIRAL_R := 6.65
const SPIRAL_W := 2.3
const TURN_DROP := 4.0
const PLATES := ["ROSE", "TEAL", "GOLD", "MINT"]
const PLATE_COLORS := [Color(0.95, 0.55, 0.62), Color(0.35, 0.72, 0.72), Color(0.95, 0.78, 0.35), Color(0.6, 0.88, 0.72)]
const SLEEPERS := {2: 0, 4: 1, 7: 2, 10: 3}   # pod -> the colour of the sleeper's robe

var plates := {}                      # pod -> dial
var solved := false
var elder: Node3D = null
var seed_given := false
var floater: Node3D = null
var tv_screen: StandardMaterial3D = null
var tv_light: OmniLight3D = null
var tv_timer := 0.0
var drums: Array[MeshInstance3D] = []
var curtains: Array[MeshInstance3D] = []
var candle: OmniLight3D = null
var iris: MeshInstance3D = null
var iris_wall: StaticBody3D = null
var iris_open := false


func _ready() -> void:
	rng.seed = 1982
	level_index = 6
	level_title = "Drapevine Mires"
	start_pos = _lp(0, 0, 0.1, 4.5)
	start_yaw = 0.0
	start_zone = "ring"
	kill_y = -22.0
	intro_line = "Welcome to the Drapevine Mires. You have earned your rest. Please keep your voices down. Almost everyone is sleeping."
	sky_dome(C + Vector3(0, -20, 0), 320.0, Color(0.04, 0.05, 0.14), Color(0.18, 0.12, 0.26), 1.0)
	_build_ring()
	_build_pods()
	_build_laundry()
	_build_play_deck()
	_build_shaft()
	_build_spiral()
	_build_same_room()
	_build_chapel()
	_build_figures()
	_fold_dress()
	_build_areas()


# ---------------------------------------------------------------- the round frame

func _phi(k: float) -> float:
	return k * PI / 6.0


func _dir(k: float) -> Vector3:
	return Vector3(sin(_phi(k)), 0, cos(_phi(k)))


func _side(k: float) -> Vector3:
	var d := _dir(k)
	return Vector3(d.z, 0, -d.x)


## A point in pod k's own frame: x across the pod, y up, z outward from base_r.
func _lp(k: float, x: float, y: float, z: float, base_r := 12.0, y0 := 0.0) -> Vector3:
	return C + _dir(k) * (base_r + z) + _side(k) * x + Vector3(0, y0 + y, 0)


## A corner of the twelve-sided ring at apothem r (the corner just before pod k).
func _vert(k: float, r: float, y := 0.0) -> Vector3:
	var a := (k - 0.5) * PI / 6.0
	var rv := r / cos(PI / 12.0)
	return C + Vector3(sin(a) * rv, y, cos(a) * rv)


## A box in pod k's frame (pos is its centre).
func _lbox(k: float, size: Vector3, x: float, y: float, z: float, m: Material, base_r := 12.0, y0 := 0.0, turn := 0.0, collide := true) -> MeshInstance3D:
	var p := _lp(k, x, y, z, base_r, y0)
	if collide:
		return block(size, p, m, Vector3(0, _phi(k) + turn, 0))
	return mesh(box_mesh(size), m, p, Vector3(0, _phi(k) + turn, 0), null, false)


## A rectangular room behind side k of the ring, depth deep, height h.
func _pod(k: int, depth: float, floor_m: Material, wall_m: Material, ceil_m: Material, outer_doors := [], h := RING_H, base_r := 12.0, y0 := 0.0) -> void:
	var a := _vert(k, base_r, y0)
	var b := _vert(k + 1, base_r, y0)
	var d := _dir(k)
	wall_line(a, a + d * depth, h, wall_m)
	wall_line(b, b + d * depth, h, wall_m)
	wall_line(a + d * depth, b + d * depth, h, wall_m, outer_doors)
	var w := a.distance_to(b) + 0.3
	_lbox(k, Vector3(w, 0.4, depth + 0.2), 0, -0.2, depth / 2.0, floor_m, base_r, y0)
	_lbox(k, Vector3(w, 0.3, depth + 0.2), 0, h + 0.15, depth / 2.0, ceil_m, base_r, y0)


func _soft(c: Color) -> ShaderMaterial:
	return surf("carpet", c, c.darkened(0.2), c.lightened(0.1), 0.4, 0.95, 0.3)


func _plaster(c: Color) -> ShaderMaterial:
	return surf("plaster", c, c.darkened(0.1), c, 1.0, 0.85, 0.2)


# ---------------------------------------------------------------- the ring corridor

func _build_ring() -> void:
	var floor_m := surf("terrazzo", Color(0.88, 0.84, 0.8), Color(0.6, 0.5, 0.6), Color(0.84, 0.8, 0.76), 1.0, 0.4, 0.2)
	var wall_m := _plaster(Color(0.92, 0.88, 0.86))
	var ceil_m := mat(Color(0.9, 0.88, 0.92), 0.9)
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	var chord := 2.0 * 12.0 * tan(PI / 12.0)
	for k in 12:
		_lbox(k, Vector3(6.5, 0.4, 4.3), 0, -0.2, -1.95, floor_m)
		_lbox(k, Vector3(6.5, 0.3, 4.3), 0, RING_H + 0.15, -1.95, ceil_m)
		wall_line(_vert(k, 12.0), _vert(k + 1, 12.0), RING_H, wall_m, [[chord / 2.0, 1.6, 2.4]])
		if k != 0:
			railing(_vert(k, 8.0), _vert(k + 1, 8.0), rail_m)
		mesh(box_mesh(Vector3(1.2, 0.05, 0.4)), glow(Color(1.0, 0.92, 0.8), 1.2), _lp(k, 0, RING_H - 0.03, -2.0), Vector3(0, _phi(k), 0), null, false)
		if k % 2 == 0:
			omni(_lp(k, 0, RING_H - 0.4, -2.0), Color(1.0, 0.9, 0.78), 0.7, 9.0)
		# A small number over each door, except the floor with no number.
		if k != 8:
			label("%02d" % (k * 7 + 3) if k != 0 else "--", _lp(k, 0, 2.75, -0.18), Vector3(0, _phi(k) + PI, 0), 26, Color(0.4, 0.35, 0.45))
	# Window boxes on the ring, tended by people who never turn round.
	for k in [3, 9]:
		_lbox(k, Vector3(1.4, 0.6, 0.5), 2.3, 0.3, -0.45, glazed_mat(Color(0.9, 0.6, 0.45)))
		for i in 4:
			mesh(sphere(0.16), mat(Color(0.3, 0.6, 0.35), 0.9), _lp(k, 1.8 + i * 0.33, 0.72, -0.45), Vector3.ZERO, null, false)
			mesh(sphere(0.06), glazed_mat(PLATE_COLORS[(i + k) % 4]), _lp(k, 1.8 + i * 0.33, 0.9, -0.5), Vector3.ZERO, null, false)


# ---------------------------------------------------------------- the pods

func _build_pods() -> void:
	var walls := [_plaster(Color(0.95, 0.88, 0.8)), _plaster(Color(0.86, 0.9, 0.95)), _plaster(Color(0.95, 0.86, 0.9))]
	var ceil_m := mat(Color(0.95, 0.93, 0.9), 0.9)
	for k in 12:
		if k == 6 or k == 8:
			continue
		_pod(k, 6.0, _soft(Color(0.72, 0.6, 0.5).lerp(Color(0.6, 0.55, 0.7), float(k % 3) / 2.0)), walls[k % 3], ceil_m)
		omni(_lp(k, 0, 2.6, 3.0), Color(1.0, 0.85, 0.65), 0.55, 6.0)
		# A round window onto the dark, in every pod.
		mesh(cyl(0.7, 0.7, 0.06, 28), mat(Color(0.05, 0.07, 0.18), 0.2, Color(0.08, 0.1, 0.25), 0.5), _lp(k, 0, 1.7, 5.82), Vector3(PI / 2.0, _phi(k), 0), null, false)
		match k:
			0:
				_vestibule()
			1:
				_tv_pod()
			3:
				_floater_pod()
			5:
				_meal_pod()
			11:
				_furnish(11, 0, 0.0, 0.0)
			_:
				if SLEEPERS.has(k):
					_sleeper_pod(k)
				else:
					_furnish(k, 1, 0.0, 0.0)


## Everyday things in a pod. level 0 is everything; higher levels leave things out.
func _furnish(k: int, level: int, base_r_off: float, y0: float) -> void:
	var r := 12.0 + base_r_off
	var bed_m := glazed_mat(Color(0.95, 0.92, 0.85))
	var wood_m := glazed_mat(Color(0.7, 0.5, 0.35))
	_lbox(k, Vector3(1.4, 0.5, 2.2), 1.8, 0.25, 4.6, wood_m, r, y0)
	_lbox(k, Vector3(1.3, 0.15, 2.1), 1.8, 0.56, 4.6, bed_m, r, y0, 0.0, false)
	if level <= 2:
		# An avocado armchair from the couch set, turned toward the door.
		if prop("lounge_chair", _lp(k, -1.9, 0, 4.4, r, y0), _phi(k) + PI / 2.0) == null:
			_lbox(k, Vector3(0.9, 0.45, 0.9), -1.9, 0.225, 4.4, glazed_mat(Color(0.95, 0.6, 0.35)), r, y0)
	if level <= 1:
		if prop("floor_lamp", _lp(k, -2.65, 0, 5.3, r, y0), 0.0) == null:
			mesh(cyl(0.15, 0.2, 1.3, 12), glazed_mat(Color(0.95, 0.9, 0.7)), _lp(k, -2.6, 0.65, 5.2, r, y0), Vector3.ZERO, null, false)
			mesh(sphere(0.25), mat(Color(1.0, 0.85, 0.6), 0.5, Color(1.0, 0.8, 0.5), 1.2), _lp(k, -2.6, 1.45, 5.2, r, y0), Vector3.ZERO, null, false)
		# The rounded cubby shelf against the side wall.
		prop("pod_shelf", _lp(k, -2.95, 0, 2.3, r, y0), _phi(k))
	if level == 0:
		_lbox(k, Vector3(2.4, 0.02, 1.8), 0, 0.01, 2.6, _soft(Color(0.8, 0.45, 0.4)), r, y0, 0.0, false)
		mesh(cyl(0.22, 0.18, 0.4, 12), glazed_mat(Color(0.85, 0.55, 0.4)), _lp(k, -2.5, 0.2, 1.0, r, y0), Vector3.ZERO, null, false)
		mesh(sphere(0.35), mat(Color(0.3, 0.6, 0.35), 0.9), _lp(k, -2.5, 0.65, 1.0, r, y0), Vector3.ZERO, null, false)
		_lbox(k, Vector3(0.5, 0.4, 0.03), 1.8, 1.6, 5.85, glazed_mat(Color(0.95, 0.85, 0.7)), r, y0, 0.0, false)


func _vestibule() -> void:
	var metal := surf("metal", Color(0.8, 0.8, 0.82), Color(0.5, 0.5, 0.55), Color.BLACK, 0.5, 0.3)
	_lbox(0, Vector3(1.0, 2.6, 0.06), -0.52, 1.3, 5.82, metal, 12.0, 0.0, 0.0, false)
	_lbox(0, Vector3(1.0, 2.6, 0.06), 0.52, 1.3, 5.82, metal, 12.0, 0.0, 0.0, false)
	label("FLOOR —", _lp(0, 0, 2.85, 5.78), Vector3(0, PI, 0), 30, Color(0.85, 0.3, 0.3))
	inspect(_lp(0, 0, 1.4, 5.5), Vector3(2.2, 2.6, 0.8), "Look at the doors", "The elevator doors. Above them the floor number is a single dash. The button beside them has been taken out and smoothed over.")
	speaking_bust(_lp(0, -2.95, 0, 3.0), _phi(0) + PI / 2.0, [
		"You're in the pods now. This is where people stop. Some of them on purpose.",
		"Four of them are asleep behind doors with the wrong colour on the plate. Put their colours right and the Elder will wake.",
		"She has something for you. She's been holding it a long time.",
		"Go down slowly. Every time you pass the same room, look in.",
	])
	seat(_lp(0, 2.3, 0.45, 3.0), 0.0, "There is no hurry on this floor. There is no floor on this floor, officially.")
	_lbox(0, Vector3(0.9, 0.45, 1.6), 2.3, 0.225, 3.0, glazed_mat(Color(0.95, 0.6, 0.35)))


func _tv_pod() -> void:
	_furnish(1, 2, 0.0, 0.0)
	_lbox(1, Vector3(1.3, 0.6, 0.5), 0, 0.3, 5.5, glazed_mat(Color(0.6, 0.4, 0.25)))
	_lbox(1, Vector3(1.1, 0.85, 0.55), 0, 1.05, 5.5, glazed_mat(Color(0.75, 0.55, 0.35)))
	tv_screen = mat(Color(0.8, 0.7, 0.55), 0.3, Color(1.0, 0.8, 0.55), 1.0)
	_lbox(1, Vector3(0.8, 0.6, 0.02), 0, 1.07, 5.21, tv_screen, 12.0, 0.0, 0.0, false)
	tv_light = omni(_lp(1, 0, 1.1, 4.4), Color(1.0, 0.8, 0.6), 0.6, 4.5)
	_lbox(1, Vector3(2.2, 0.45, 0.9), 0, 0.225, 2.6, glazed_mat(Color(0.55, 0.7, 0.6)))
	_lbox(1, Vector3(2.2, 0.8, 0.25), 0, 0.6, 2.05, glazed_mat(Color(0.55, 0.7, 0.6)))
	seat(_lp(1, 0, 0.45, 2.6), 0.0, "Home movies. Please stay for the next reel.")
	inspect(_lp(1, 0, 1.1, 5.0), Vector3(1.2, 1.0, 1.0), "Watch the television", "Home movies. A birthday, a beach, a kitchen in the morning. Everyone is turned away from the camera, or just out of focus. Someone is laughing just off the edge of the picture.", 8.0)


func _floater_pod() -> void:
	_furnish(3, 1, 0.0, 0.0)
	_lbox(3, Vector3(2.2, 0.45, 0.9), 0, 0.225, 2.6, glazed_mat(Color(0.85, 0.55, 0.65)))
	_lbox(3, Vector3(2.2, 0.8, 0.25), 0, 0.6, 2.05, glazed_mat(Color(0.85, 0.55, 0.65)))


func _meal_pod() -> void:
	_furnish(5, 1, 0.0, 0.0)
	var wood := glazed_mat(Color(0.7, 0.5, 0.35))
	_lbox(5, Vector3(1.4, 0.76, 0.9), 0, 0.38, 3.0, wood)
	_lbox(5, Vector3(0.5, 0.45, 0.5), -1.0, 0.225, 3.0, wood)
	_lbox(5, Vector3(0.5, 0.45, 0.5), 1.15, 0.225, 2.5, wood, 12.0, 0.0, 0.5)
	for x in [-0.4, 0.4]:
		mesh(cyl(0.16, 0.14, 0.02, 20), glazed_mat(Color(0.98, 0.98, 0.96)), _lp(5, x, 0.77, 3.0), Vector3.ZERO, null, false)
		mesh(sphere(0.07), glazed_mat(Color(0.95, 0.6, 0.35)), _lp(5, x, 0.8, 3.0), Vector3.ZERO, null, false)
	mesh(cyl(0.025, 0.025, 0.2, 8), mat(Color(0.98, 0.95, 0.85), 0.6), _lp(5, 0, 0.86, 3.0), Vector3.ZERO, null, false)
	candle = omni(_lp(5, 0, 1.05, 3.0), Color(1.0, 0.7, 0.4), 0.5, 3.0)
	inspect(_lp(5, 0, 0.9, 3.0), Vector3(1.4, 0.6, 0.9), "Look at the table", "Dinner for two, still warm. One chair is pulled back, as if someone has just stood up, or is just about to sit down.")
	visitor_card(_lp(5, 0.5, 0.775, 3.25), 0.4, "Tucked under a plate: \"The second chair is pulled out for someone. I didn't sit. It didn't feel like my place.\"")


func _sleeper_pod(k: int) -> void:
	_furnish(k, 1, 0.0, 0.0)
	var c: Color = PLATE_COLORS[SLEEPERS[k]]
	_lbox(k, Vector3(0.95, 0.45, 0.95), 0, 0.225, 3.2, glazed_mat(Color(0.92, 0.88, 0.8)))
	_lbox(k, Vector3(0.95, 0.9, 0.2), 0, 0.7, 3.65, glazed_mat(Color(0.92, 0.88, 0.8)))
	var look: Dictionary = (NPC.LOOKS["sleeper"] as Dictionary).duplicate()
	look["body"] = "robe"
	look["main"] = c
	look["trim"] = c.lightened(0.3)
	figure("sleeper", _lp(k, 0, 0, 3.15), _phi(k) + PI, "sit", {"look": look, "asleep": true, "seat_height": 0.45})
	inspect(_lp(k, 0, 1.0, 2.6), Vector3(1.0, 1.4, 0.6), "Look at the sleeper", "Fast asleep in the armchair, in a %s robe. Their hands are folded as if they are holding a ticket." % PLATES[SLEEPERS[k]].to_lower())
	# The plate beside the door, on the ring side.
	var start: int = (int(SLEEPERS[k]) + 1 + k % 3) % 4
	var d := dial(_lp(k, 1.6, 1.5, -0.2), _phi(k) + PI, 4, PLATES, "Turn the door plate", func(_v: int) -> void: _check_plates())
	for i in start:
		d.set_meta("value", i + 1)
	_relabel_dial(d)
	plates[k] = d


## Puts the dial's face in step with its value (used once, for the starting colour).
func _relabel_dial(d: Node3D) -> void:
	var v := int(d.get_meta("value"))
	for child in d.get_children():
		if child is Label3D:
			(child as Label3D).text = PLATES[v]
		elif child is MeshInstance3D and (child as MeshInstance3D).mesh is CylinderMesh:
			(child as MeshInstance3D).rotation.y = TAU * v / 4.0


func _check_plates() -> void:
	if solved:
		return
	for k in plates:
		if int(plates[k].get_meta("value")) != int(SLEEPERS[k]):
			return
	solved = true
	sfx.call("chime")
	main.call("announce", "Thank you. Everyone is home now. The Elder is awake, and waiting for you downstairs.", 7.0)
	if elder != null:
		elder.set("asleep", false)
		elder.set("behavior", "stand")


func _build_laundry() -> void:
	var tile := surf("tile", Color(0.86, 0.92, 0.95), Color(0.5, 0.65, 0.75), Color(0.9, 0.92, 0.94), 0.3)
	_pod(6, 6.0, tile, _plaster(Color(0.85, 0.92, 0.96)), mat(Color(0.95, 0.97, 0.98), 0.9), [[3.21, 2.0, 2.6]])
	omni(_lp(6, 0, 2.6, 3.0), Color(0.9, 0.97, 1.0), 0.8, 7.0)
	var machine_m := glazed_mat(Color(0.96, 0.96, 0.94))
	var cloth := [Color(0.98, 0.55, 0.62), Color(0.35, 0.72, 0.72), Color(0.95, 0.78, 0.35), Color(0.72, 0.6, 0.92), Color(0.98, 0.5, 0.2)]
	for side in [-1.0, 1.0]:
		for i in 3:
			var z := 1.2 + i * 1.6
			_lbox(6, Vector3(0.9, 1.0, 0.95), side * 2.6, 0.5, z, machine_m)
			var turn: float = -PI / 2.0 * side
			mesh(cyl(0.3, 0.3, 0.04, 24), mat(Color(0.7, 0.85, 0.95, 0.5), 0.05), _lp(6, side * 2.13, 0.55, z), Vector3(PI / 2.0, _phi(6) + turn, 0), null, false)
			var drum := mesh(cyl(0.26, 0.26, 0.3, 10), glazed_mat(cloth[(i + int(side + 1.0)) % cloth.size()]), _lp(6, side * 2.3, 0.55, z), Vector3(PI / 2.0, _phi(6) + turn, 0), null, false)
			drums.append(drum)
	# The wardrobe hall: robes in every colour, hung both sides, ending at a painted desert.
	var hall_floor := _soft(Color(0.5, 0.42, 0.55))
	var hall_wall := _plaster(Color(0.75, 0.68, 0.78))
	var a := _lp(6, -2.5, 0, 0, 18.0)
	var b := _lp(6, 2.5, 0, 0, 18.0)
	var d := _dir(6)
	wall_line(a, a + d * 26.0, 3.6, hall_wall)
	wall_line(b, b + d * 26.0, 3.6, hall_wall)
	_lbox(6, Vector3(5.2, 0.4, 21.0), 0, -0.2, 10.5, hall_floor, 18.0)
	_lbox(6, Vector3(5.2, 0.4, 5.2), 0, -0.2, 23.5, surf("ground", Color(0.92, 0.72, 0.55), Color(0.8, 0.55, 0.4), Color(0.85, 0.7, 0.55), 1.5, 0.95, 0.3), 18.0)
	_lbox(6, Vector3(5.2, 0.3, 26.2), 0, 3.75, 13.0, mat(Color(0.25, 0.2, 0.3), 0.9), 18.0)
	var rail_m := glazed_mat(Color(0.85, 0.82, 0.75))
	var n := 40 if not on_phone else 24
	for side in [-1.0, 1.0]:
		_lbox(6, Vector3(0.05, 0.05, 20.0), side * 2.05, 2.7, 10.5, rail_m, 18.0, 0.0, 0.0, false)
		_lbox(6, Vector3(0.5, 1.6, 20.0), side * 2.05, 0.8, 10.5, rail_m, 18.0).visible = false
		for i in n:
			var z := 0.8 + i * (19.4 / n)
			var hue := fmod(float(i) / n + (0.5 if side > 0 else 0.0), 1.0)
			var robe := mesh(capsule_mesh(0.22, 1.5), mat(Color.from_hsv(hue, 0.45, 0.9), 0.9), _lp(6, side * 2.05, 1.85, z, 18.0), Vector3(0, _phi(6) + rng.randf_range(-0.3, 0.3), 0), null, false)
			robe.scale = Vector3(1.4, 1, 0.55)
	for i in 4:
		omni(_lp(6, 0, 3.2, 3.0 + i * 5.5, 18.0), Color(1.0, 0.88, 0.75), 0.5, 7.0)
	# The painted desert at the end.
	_lbox(6, Vector3(5.0, 1.6, 0.1), 0, 0.8, 25.9, mat(Color(0.95, 0.7, 0.5), 0.9, Color(0.95, 0.65, 0.45), 0.25), 18.0)
	_lbox(6, Vector3(5.0, 2.0, 0.1), 0, 2.6, 25.9, mat(Color(0.55, 0.45, 0.75), 0.9, Color(0.5, 0.4, 0.7), 0.35), 18.0)
	mesh(cyl(0.22, 0.22, 0.03, 24), glow(Color(1.0, 0.98, 0.9), 2.5), _lp(6, 1.4, 2.9, 25.82, 18.0), Vector3(PI / 2.0, _phi(6), 0), null, false)
	for i in 3:
		var dune := mesh(sphere(1.2), mat(Color(0.92, 0.66, 0.48), 0.95), _lp(6, -1.6 + i * 1.6, 0.0, 25.0, 18.0), Vector3.ZERO, null, false)
		dune.scale = Vector3(1.2, 0.35, 0.5)
	omni(_lp(6, 0, 2.0, 23.5, 18.0), Color(0.85, 0.75, 1.0), 0.6, 5.0)
	seat(_lp(6, 0, 0.45, 22.5, 18.0), PI, "The painted desert is open all night. The moon is very small, so as not to wake anyone.")
	_lbox(6, Vector3(1.6, 0.45, 0.5), 0, 0.225, 22.5, glazed_mat(Color(0.95, 0.9, 0.8)), 18.0)
	visitor_card(_lp(6, 0.6, 0.47, 22.5, 18.0), 0.2, "On the bench: \"I found a robe in my colour, in my size, with my ticket in the pocket. I left it. I already have one.\"")


func _build_play_deck() -> void:
	var pink := _soft(Color(0.98, 0.72, 0.8))
	_pod(8, 10.0, pink, _plaster(Color(0.98, 0.82, 0.86)), mat(Color(0.98, 0.88, 0.9), 0.9))
	omni(_lp(8, 0, 2.8, 4.0), Color(1.0, 0.82, 0.85), 0.8, 8.0)
	omni(_lp(8, 0, 2.8, 8.0), Color(1.0, 0.82, 0.85), 0.6, 8.0)
	var soft_m := glazed_mat(Color(0.98, 0.85, 0.5))
	var blue_m := glazed_mat(Color(0.55, 0.75, 0.95))
	# A soft platform with a rounded slide back down.
	_lbox(8, Vector3(2.0, 1.2, 2.0), -1.9, 0.6, 8.2, soft_m)
	stairs(_lp(8, -1.9, 0, 5.2), _lp(8, -1.9, 1.2, 7.15), 1.0, blue_m)
	ramp(_lp(8, -0.9, 1.2, 8.2), _lp(8, 2.4, 0.0, 8.2), 1.1, glazed_mat(Color(0.95, 0.55, 0.65)), 0.2)
	for p in [[1.8, 4.0, 0.7], [-2.2, 2.0, 0.5], [0.5, 6.4, 0.6]]:
		mesh(sphere(p[2]), glazed_mat(PLATE_COLORS[int(p[0] * 10.0) % 4]), _lp(8, p[0], p[2] * 0.6, p[1]), Vector3.ZERO)
		round_solid(_lp(8, p[0], 0, p[1]), p[2] * 0.85, p[2] * 1.2)
	for z in [2.0, 5.0, 8.0]:
		for side in [-1.0, 1.0]:
			mesh(cyl(0.45, 0.45, 0.05, 24), mat(Color(0.04, 0.05, 0.14), 0.2, Color(0.06, 0.08, 0.2), 0.4), _lp(8, side * 3.04, 1.6, z), Vector3(0, 0, PI / 2.0) + Vector3(0, _phi(8), 0), null, false)
	mesh(sphere(0.32), glazed_mat(Color(0.9, 0.15, 0.15)), _lp(8, 1.2, 0.32, 2.6), Vector3.ZERO)
	round_solid(_lp(8, 1.2, 0, 2.6), 0.3, 0.6)
	inspect(_lp(8, 1.2, 0.4, 2.6), Vector3(0.9, 0.9, 0.9), "Look at the red ball", "One red ball. It is warm, as if somebody let go of it a moment ago.")
	sign_board("PLAY DECK · SOFT SHOES ONLY", _lp(8, 0, 2.8, -0.2), _phi(8) + PI, 3.4, 0.45, Color(0.98, 0.7, 0.8), Color(1, 1, 1), 34)


# ---------------------------------------------------------------- the shaft and the spiral

func _build_shaft() -> void:
	var wall_m := _plaster(Color(0.78, 0.72, 0.85))
	var lit := glow(Color(1.0, 0.8, 0.55), 1.2)
	var chord := 2.0 * 8.0 * tan(PI / 12.0)
	for k in 12:
		# Below the ring: the shaft's own wall, down to the floor at y -16.
		if k == 11:
			_window_wall()
		elif k == 1:
			wall_line(_vert(k, 8.0, -16.0), _vert(k + 1, 8.0, -16.0), 15.6, wall_m, [[chord / 2.0, 2.6, 3.0]])
		else:
			wall_line(_vert(k, 8.0, -16.0), _vert(k + 1, 8.0, -16.0), 15.6, wall_m)
		# Above the ring: more floors you can't reach, all lit.
		wall_line(_vert(k, 8.0, RING_H), _vert(k + 1, 8.0, RING_H), 12.0, wall_m)
		for f in 3:
			mesh(box_mesh(Vector3(1.6, 0.9, 0.05)), lit, _lp(k, 0, RING_H + 2.0 + f * 4.0, -4.17), Vector3(0, _phi(k), 0), null, false)
	block(Vector3(17.5, 0.4, 17.5), C + Vector3(0, -16.2, 0), surf("terrazzo", Color(0.7, 0.65, 0.78), Color(0.45, 0.4, 0.55), Color(0.65, 0.62, 0.7), 1.0, 0.4, 0.2))
	for y in [-4.0, -8.0, -12.0, -15.0]:
		omni(C + Vector3(0, y, 0), Color(0.9, 0.85, 1.0), 0.5 if y > -14.0 else 0.7, 9.0)
	mesh(cyl(0.6, 0.6, 0.05, 24), glow(Color(0.95, 0.9, 1.0), 1.5), C + Vector3(0, -15.97, 0), Vector3.ZERO, null, false)


func _window_y(n: int) -> float:
	# Where the spiral passes pod 11's direction (330 degrees), turn by turn.
	var frac := fposmod(330.0 - SPIRAL_START, 360.0) / 360.0
	return -(frac + n) * TURN_DROP


func _window_wall() -> void:
	var wall_m := _plaster(Color(0.78, 0.72, 0.85))
	var glass := mat(Color(0.8, 0.85, 1.0, 0.12), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := _vert(11, 8.0)
	var b := _vert(12, 8.0)
	var half := a.distance_to(b) / 2.0
	var bands: Array = []
	var lo := -16.0
	for n in [3, 2, 1, 0]:
		var w_lo := _window_y(n) + 0.9
		bands.append([lo, w_lo, false])
		bands.append([w_lo, w_lo + 1.6, true])
		lo = w_lo + 1.6
	bands.append([lo, -0.4, false])
	for band in bands:
		var y0: float = band[0]
		var y1: float = band[1]
		if y1 - y0 < 0.05:
			continue
		var doors: Array = [[half, 2.4, y1 - y0 + 0.1]] if band[2] else []
		wall_line(a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), y1 - y0, wall_m, doors)
		if band[2]:
			var mid := (a + b) / 2.0 + Vector3(0, (y0 + y1) / 2.0, 0)
			solid(Vector3(2.4, y1 - y0, 0.1), mid, Vector3(0, _phi(11), 0))
			mesh(box_mesh(Vector3(2.4, y1 - y0, 0.03)), glass, mid, Vector3(0, _phi(11), 0), null, false)


func _spiral_point(deg: float, y: float, r := SPIRAL_R) -> Vector3:
	var a := deg_to_rad(deg)
	return C + Vector3(sin(a) * r, y, cos(a) * r)


func _build_spiral() -> void:
	var ramp_m := surf("carpet", Color(0.62, 0.5, 0.72), Color(0.45, 0.35, 0.55), Color(0.7, 0.6, 0.78), 0.4, 0.95, 0.3)
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	var per_turn := 12
	var drop := TURN_DROP / per_turn
	for i in per_turn * 4:
		var d0 := SPIRAL_START + i * 30.0
		var d1 := d0 + 30.0
		var p0 := _spiral_point(d0, -i * drop)
		var p1 := _spiral_point(d1, -(i + 1) * drop)
		var ext := (p1 - p0) * 0.13
		ramp(p0 - ext, p1 + ext, SPIRAL_W, ramp_m, 0.25)
		railing(_spiral_point(d0, -i * drop, 5.45), _spiral_point(d1, -(i + 1) * drop, 5.45), rail_m)
		if i % 3 == 0:
			mesh(sphere(0.08), glow(Color(1.0, 0.85, 0.6), 2.0), _spiral_point(d0, -i * drop + 0.05, 5.5), Vector3.ZERO, null, false)
	# A rail across the very top, so the start of the ramp has a back.
	railing(_spiral_point(SPIRAL_START - 2.0, 0.0, 5.4), _spiral_point(SPIRAL_START - 2.0, 0.0, 7.9), rail_m)
	visitor_card(_spiral_point(SPIRAL_START + 10.0, -TURN_DROP * 4.0 + 0.02, 4.0), 0.3, "On the floor of the shaft: \"Four times I looked into that room. Each time there was less of someone in it.\"")


## The room you pass four times on the way down, each one a little emptier.
func _build_same_room() -> void:
	var wall_m := _plaster(Color(0.95, 0.88, 0.8))
	var floor_m := _soft(Color(0.66, 0.55, 0.62))
	var ceil_m := mat(Color(0.95, 0.93, 0.9), 0.9)
	for n in 4:
		var y0 := _window_y(n)
		_pod(11, 6.0, floor_m, wall_m, ceil_m, [], RING_H, 8.0, y0)
		_furnish(11, n, -4.0, y0)
		omni(_lp(11, 0, 2.4, 3.0, 8.0, y0), Color(1.0, 0.85, 0.65), 0.6 - n * 0.12, 6.0)
		if n == 0:
			figure("gardener", _lp(11, -1.0, 0, 2.6, 8.0, y0), _phi(11), "kneel")


# ---------------------------------------------------------------- the chapel at the bottom

func _build_chapel() -> void:
	var k := 1.0
	var y0 := -16.0
	var phi := _phi(k)
	var floor_m := surf("terrazzo", Color(0.8, 0.74, 0.86), Color(0.5, 0.42, 0.6), Color(0.78, 0.72, 0.82), 1.0, 0.4, 0.2)
	var dark_m := mat(Color(0.06, 0.06, 0.14), 0.9)
	var orange := mat(Color(0.98, 0.55, 0.2), 0.9, Color(0.5, 0.2, 0.05), 0.2)
	var yellow := mat(Color(0.98, 0.82, 0.3), 0.9, Color(0.5, 0.4, 0.1), 0.2)
	# The corridor of curtains.
	_lbox(k, Vector3(4.4, 0.4, 22.0), 0, -0.2, 11.0, floor_m, 8.0, y0)
	_lbox(k, Vector3(4.4, 0.3, 22.0), 0, 3.65, 11.0, dark_m, 8.0, y0)
	wall_line(_lp(k, -2.2, 0, 0, 8.0, y0), _lp(k, -2.2, 0, 22, 8.0, y0), 3.5, dark_m)
	wall_line(_lp(k, 2.2, 0, 0, 8.0, y0), _lp(k, 2.2, 0, 22, 8.0, y0), 3.5, dark_m)
	var z := 0.4
	var i := 0
	while z < 21.8:
		for side in [-1.0, 1.0]:
			var c := _lbox(k, Vector3(0.1, 3.4, 0.62), side * 1.95, 1.7, z, orange if i % 2 == 0 else yellow, 8.0, y0, 0.0, false)
			curtains.append(c)
		z += 0.7
		i += 1
	_stars(k, 0.0, 22.0, 2.0, 3.48, 8.0, y0, 60)
	for zz in [4.0, 11.0, 18.0]:
		omni(_lp(k, 0, 2.6, zz, 8.0, y0), Color(1.0, 0.7, 0.4), 0.45, 6.0)
	# The chapel itself: 24 m wide, 36 m long, 10 m tall.
	var cz0 := 22.0
	var cz1 := 58.0
	_lbox(k, Vector3(24.4, 0.4, 36.4), 0, -0.2, 40.0, floor_m, 8.0, y0)
	_lbox(k, Vector3(24.4, 0.3, 36.4), 0, 10.15, 40.0, dark_m, 8.0, y0)
	wall_line(_lp(k, -12, 0, cz0, 8.0, y0), _lp(k, -12, 0, cz1, 8.0, y0), 10.0, dark_m)
	wall_line(_lp(k, 12, 0, cz0, 8.0, y0), _lp(k, 12, 0, cz1, 8.0, y0), 10.0, dark_m)
	wall_line(_lp(k, -12, 0, cz0, 8.0, y0), _lp(k, 12, 0, cz0, 8.0, y0), 10.0, dark_m, [[12.0, 4.4, 3.5]])
	wall_line(_lp(k, -12, 0, cz1, 8.0, y0), _lp(k, 12, 0, cz1, 8.0, y0), 10.0, mat(Color(0.25, 0.3, 0.55), 0.9), [[12.0, 6.0, 8.6]])
	_stars(k, cz0, cz1, 11.5, 9.98, 8.0, y0, 160)
	# Tall curtains down both side walls, moving very slightly.
	var zc := cz0 + 0.8
	i = 0
	while zc < cz1 - 0.5:
		for side in [-1.0, 1.0]:
			var c := _lbox(k, Vector3(0.12, 9.6, 1.5), side * 11.7, 4.8, zc, orange if i % 2 == 0 else yellow, 8.0, y0, 0.0, false)
			curtains.append(c)
		zc += 1.5
		i += 1
	# Pastel columns.
	var pastels := [Color(0.98, 0.75, 0.8), Color(0.7, 0.85, 0.98), Color(0.98, 0.9, 0.6), Color(0.75, 0.95, 0.8), Color(0.85, 0.75, 0.98)]
	for j in 5:
		for side in [-1.0, 1.0]:
			pillar(_lp(k, side * 9.5, 0, 26.0 + j * 6.0, 8.0, y0), 0.55, 10.0, glazed_mat(pastels[(j + int(side + 1.0)) % pastels.size()]), 16)
	# Pews either side of the aisle.
	var pew_m := glazed_mat(Color(0.75, 0.55, 0.4))
	for row in 7:
		var pz := 28.0 + row * 3.0
		for side in [-1.0, 1.0]:
			_lbox(k, Vector3(5.6, 0.5, 0.6), side * 5.2, 0.25, pz, pew_m, 8.0, y0)
			_lbox(k, Vector3(5.6, 0.9, 0.1), side * 5.2, 0.8, pz - 0.3, pew_m, 8.0, y0)
	seat(_lp(k, 4.2, 0.5, 40.0, 8.0, y0), phi, "Please sit as long as you like. The window will wait for you.")
	# The tunnel of nested arches over the aisle.
	for j in 8:
		var torus := TorusMesh.new()
		torus.inner_radius = 2.15
		torus.outer_radius = 2.4
		torus.rings = 32
		mesh(torus, glazed_mat(pastels[j % pastels.size()]), _lp(k, 0, 0, 26.0 + j * 3.2, 8.0, y0), Vector3(PI / 2.0, phi, 0), null, false)
	for zz in [28.0, 38.0, 48.0]:
		omni(_lp(k, 0, 6.0, zz, 8.0, y0), Color(1.0, 0.78, 0.55), 0.7, 14.0)
		floor_glow(_lp(k, 0, 0, zz, 8.0, y0), 0.6, Color(1.0, 0.8, 0.55), 0.8)
	# The round blue window, and the steps up to it.
	stairs(_lp(k, 0, 0, 53.5, 8.0, y0), _lp(k, 0, 1.5, 56.6, 8.0, y0), 4.0, floor_m)
	_lbox(k, Vector3(4.0, 1.5, 9.6), 0, 0.75, 61.4, floor_m, 8.0, y0)
	for side in [-1.0, 1.0]:
		_lbox(k, Vector3(1.0, 8.6, 0.3), side * 2.5, 4.3, cz1, dark_m, 8.0, y0)
	iris = mesh(cyl(3.5, 3.5, 0.1, 48), mat(Color(0.3, 0.5, 0.95), 0.3, Color(0.25, 0.45, 0.95), 1.6), _lp(k, 0, 5.0, cz1 - 0.1, 8.0, y0), Vector3(PI / 2.0, phi, 0), null, false)
	iris_wall = solid(Vector3(4.0, 7.0, 0.3), _lp(k, 0, 5.0, cz1, 8.0, y0), Vector3(0, phi, 0))
	omni(_lp(k, 0, 5.0, cz1 - 2.0, 8.0, y0), Color(0.4, 0.55, 1.0), 1.2, 14.0)
	# The porch beyond, at dusk.
	var porch_m := surf("wood", Color(0.85, 0.75, 0.62), Color(0.55, 0.42, 0.3), Color(0.4, 0.3, 0.2), 0.5)
	_lbox(k, Vector3(4.0, 0.05, 8.0), 0, 1.52, 62.0, porch_m, 8.0, y0, 0.0, false)
	var rail_m := glazed_mat(Color(0.95, 0.95, 0.95))
	railing(_lp(k, -2.0, 1.5, cz1, 8.0, y0), _lp(k, -2.0, 1.5, 66.0, 8.0, y0), rail_m)
	railing(_lp(k, 2.0, 1.5, cz1, 8.0, y0), _lp(k, 2.0, 1.5, 66.0, 8.0, y0), rail_m)
	railing(_lp(k, -2.0, 1.5, 66.0, 8.0, y0), _lp(k, 2.0, 1.5, 66.0, 8.0, y0), rail_m)
	omni(_lp(k, 0, 4.0, 62.0, 8.0, y0), Color(1.0, 0.75, 0.5), 1.0, 10.0)
	_lbox(k, Vector3(160.0, 50.0, 0.5), 0, 10.0, 140.0, mat(Color(0.95, 0.55, 0.55), 1.0, Color(0.85, 0.45, 0.5), 0.9), 8.0, y0, 0.0, false)
	_lbox(k, Vector3(160.0, 6.0, 0.6), 0, -12.0, 139.0, mat(Color(0.98, 0.7, 0.45), 1.0, Color(0.98, 0.65, 0.4), 1.4), 8.0, y0, 0.0, false)
	exit_at(_lp(k, 0, 2.5, 63.5, 8.0, y0), Vector3(3.0, 2.0, 3.0), "Please mind the step. Suburbia is very still this evening, and every porch light is on.", true)
	# The Elder, kneeling by the front pew with a small bust beside her, and the stand.
	elder = figure("elder", _lp(k, -3.2, 0, 48.8, 8.0, y0), phi, "kneel", {"asleep": true})
	interact_area(elder, Vector3(0, 1.0, 0), Vector3(1.2, 1.6, 1.2), "Talk", _talk_elder)
	mesh(cyl(0.18, 0.22, 0.7, 16), glazed_mat(Color(0.92, 0.9, 0.86)), _lp(k, -4.4, 0.35, 49.2, 8.0, y0), Vector3.ZERO)
	mesh(sphere(0.2), glazed_mat(Color(0.92, 0.9, 0.86)), _lp(k, -4.4, 0.92, 49.2, 8.0, y0), Vector3.ZERO)
	round_solid(_lp(k, -4.4, 0, 49.2, 8.0, y0), 0.25, 1.1)
	inspect(_lp(k, -4.4, 0.9, 49.2, 8.0, y0), Vector3(0.6, 0.6, 0.6), "Look at the bust", "A small plaster bust of someone you almost recognise. The face is worn smooth where a thumb has rested on it, many times.")
	seed_stand(_lp(k, 3.2, 0, 49.0, 8.0, y0), phi, true)
	# Marin's place in the front pew, kept empty, and the voice on the stage.
	_lbox(k, Vector3(0.5, 0.02, 0.35), 5.2, 0.51, 46.0, glow(Color(1.0, 0.85, 0.5), 1.2), 8.0, y0, 0.0, false)
	inspect(_lp(k, 5.2, 0.6, 46.0, 8.0, y0), Vector3(0.8, 0.6, 0.8), "Look at the kept seat", "One place in the front pew, kept clear. A gold card on it reads MARIN. Under the name, smaller: We honor his absence as if it were presence.")
	var voice_fig := figure("drape", _lp(k, -1.5, 1.5, 57.6, 8.0, y0), phi + PI, "float")
	talker(voice_fig, "A voice from the stage", [
		"Stage speaks true. Hollow, but honest.",
		"That seat is Marin's. We honor his absence as if it were presence.",
		"The Architect? He's up there. He is always up there.",
		"Uncle sees everything. As above the eye, so below the will. And the Lumenara awaits.",
	], "usher")


## Small lights scattered over a dark ceiling in pod k's frame.
func _stars(k: float, z0: float, z1: float, half_w: float, y: float, base_r: float, y0: float, count: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sphere(0.035)
	mm.instance_count = count if not on_phone else count / 2
	for j in mm.instance_count:
		var p := _lp(k, rng.randf_range(-half_w, half_w), y, rng.randf_range(z0, z1), base_r, y0)
		mm.set_instance_transform(j, Transform3D(Basis(), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = glow(Color(1.0, 0.96, 0.85), 2.5)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _talk_elder() -> void:
	var line := ""
	if not solved:
		line = "She does not wake. Her breathing is slow and even, like someone who has been waiting a long time and does not mind."
		note(line, 6.0)
		return
	if not seed_given:
		seed_given = true
		line = "Thank you for putting everyone to bed properly. I kept this for whoever did. It has been warm all this time."
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_inside_tree():
				reveal_seed())
	else:
		line = "Go on through the window. The streets are just outside. They are always just outside."
	say(elder, "The Elder", line, "usher")


# ---------------------------------------------------------------- people

func _build_figures() -> void:
	floater = figure("drape", _lp(3, 0, 0.0, 2.6), _phi(3), "float", {"asleep": true})
	inspect(_lp(3, 0, 2.5, 2.6), Vector3(1.0, 1.2, 1.0), "Look up", "Someone asleep in the air above the sofa, turning very slowly, like a mobile over a cot.")
	for k in [3, 9]:
		figure("gardener", _lp(k, 2.3, 0, -1.2), _phi(k), "kneel")
	var launderer := figure("launderer", _lp(6, 0, 0, 2.5), _phi(6) + PI, "work", {"citizen": 7})
	talker(launderer, "The launderer", [
		"Emerge. Everything comes out clean. The colours come out of everyone, eventually.",
		"The robes at the back are spares. Take one if yours wears thin.",
	], "hostess")
	var child := figure("pod_child", _lp(8, 0.5, 0, 4.5), _phi(8), "wander", {"roam": 2.2, "walk_speed": 0.5})
	talker(child, "A child on the play deck", [
		"Shh. Everyone's asleep. Except us.",
		"The ball was here when I got here. It's not mine. It's not anyone's.",
	], "child")
	var neighbour := figure("neighbour", _lp(10, 0.8, 0, -2.0), _phi(10) + PI / 2.0, "pace", {"roam": 2.5, "walk_speed": 0.45, "citizen": 6})
	talker(neighbour, "A neighbour", [
		"Good evening. Or morning. It's very hard to say in here.",
		"The plates on the doors get muddled. Somebody has to put them right, and it's never me.",
	], "clerk")


func _build_areas() -> void:
	var soft := ["carpet", 1.6, 0.0]
	area("ring", C + Vector3(0, 1.6, 0), Vector3(38, 3.6, 38), Color(0.75, 0.68, 0.72), 0.008, Color(0.6, 0.55, 0.62), 0.0, ["tile", 1.8, 0.05])
	area("laundry", C + Vector3(0, 1.8, -28), Vector3(8, 4.4, 32), Color(0.82, 0.86, 0.92), 0.008, Color(0.72, 0.76, 0.82), 0.0, ["tile", 1.4, 0.1], "The laundry is open all night. Please separate your colours.")
	area("playdeck", _lp(8, 0, 1.6, 5.0), Vector3(12, 3.6, 12), Color(0.95, 0.75, 0.8), 0.008, Color(0.85, 0.65, 0.72), 0.0, soft, "Quiet play only, please. Everyone is sleeping.")
	area("spiral", C + Vector3(0, -8, 0), Vector3(17, 16.4, 17), Color(0.5, 0.45, 0.62), 0.012, Color(0.45, 0.4, 0.55), 0.01, soft, "Please go down slowly. Please look in.")
	area("chapel", _lp(1, 0, 5.0, 33.0, 8.0, -16.0), Vector3(50, 10.5, 50), Color(0.32, 0.3, 0.5), 0.01, Color(0.35, 0.3, 0.45), 0.02, ["stone", 2.5, 0.2], "Sound check. As above the eye, so below the will. And the Lumenara awaits.")


func _tick(delta: float) -> void:
	var p := player.global_position
	if floater != null:
		floater.rotation.y += delta * 0.12
	for i in drums.size():
		drums[i].rotate_object_local(Vector3.UP, delta * (3.0 + i % 2))
	if tv_screen != null:
		tv_timer -= delta
		if tv_timer <= 0.0:
			tv_timer = rng.randf_range(0.15, 0.9)
			var c := Color.from_hsv(rng.randf_range(0.05, 0.14), rng.randf_range(0.2, 0.5), 1.0)
			tv_screen.emission = c
			tv_screen.emission_energy_multiplier = rng.randf_range(0.6, 1.4)
			tv_light.light_color = c
			tv_light.light_energy = rng.randf_range(0.35, 0.8)
	if candle != null:
		candle.light_energy = 0.45 + sin(t * 9.0) * 0.05 + sin(t * 13.7) * 0.04
	for i in curtains.size():
		curtains[i].rotation.z = sin(t * 0.6 + i * 0.37) * 0.015
	if not iris_open and p.y < -10.0 and p.distance_to(_lp(1, 0, 0, 58.0, 8.0, -16.0)) < 12.0:
		iris_open = true
		sfx.call("rumble")
		var tw := create_tween()
		tw.tween_property(iris, "scale", Vector3(0.02, 1.0, 0.02), 4.0).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			iris_wall.collision_layer = 0
			iris.visible = false)


## From Emmanuel's recordings of the curtained halls (IMG_49122, 49131, 49132): hooded
## folk in many colours, sitting very still in the chapel pews, faces masked.
func _fold_dress() -> void:
	var k := 1.0
	var hoods := [Color(0.98, 0.5, 0.16), Color(0.82, 0.4, 0.75), Color(0.45, 0.42, 0.9), Color(0.6, 0.8, 0.3), Color(0.98, 0.72, 0.2), Color(0.9, 0.55, 0.7)]
	for row in ([1, 3, 5] if on_phone else [1, 2, 3, 5]):
		for side in [-1.0, 1.0]:
			var start := _lp(k, side * 3.0, 0.05, 28.0 + row * 3.0, 8.0, -16.0)
			robe_row(start, _side(k) * side * 1.25, 3, _phi(k), hoods.slice(row % 3) + hoods.slice(0, row % 3), true, false)
