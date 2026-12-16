extends Node3D
## The Annex's costumed figures, built in code from turned (lathe) shapes,
## jointed arms and hands, and glazed or cloth materials.
## None of them ever attack or block the path. They either quietly
## interact with you or go about their own business.
##
## kinds: "hostess", "choir", "usher", "visitor" (the white cat), "tall", "saucer",
## "diver", "face", "operator", and "figure": a jointed person built from a look
## (see LOOKS) who can stand, wander, walk a route, sit, kneel, work or float.
## Everyone who stands on the floor has a body you bump into, and walkers step
## around walls, never walk off an edge, and stop to let you pass.

var kind := "choir"
var player: Node3D = null
var waypoints: Array[Vector3] = []
var waypoint_index := 0
var home := Vector3.ZERO

var body: Node3D
var arm_pivot: Node3D
var lamp_light: OmniLight3D
var face_turn := 0.0
var t := 0.0
var state := "idle"
var state_time := 0.0
var wander_target := Vector3.ZERO
var gone := false
var rest_target := Vector3.ZERO
var nap_length := 8.0
var robe_color := Color(0.1, 0.09, 0.3)
var disc_color := Color(1.0, 0.42, 0.15)
var eye_mat: StandardMaterial3D
var hover_base := 1.2
var torso: Node3D = null
var head_node: Node3D = null
var elbow_pivot: Node3D = null
var eyes: Array = []
var arms: Array = []
var blink_at := 3.0

## Walking and posing, shared by every figure with legs.
var behavior := ""            # stand, wander, route, sit, kneel, work, float, dance, pace
var look_name := ""
var look := {}
var roam := 3.0
var walk_speed := 0.9
var seat_height := 0.45
var leg_pivots: Array = []    # [hip, knee] for the left leg, then the right
var swing_arms: Array = []    # [left shoulder, right shoulder] for walking
var elbows: Array = []
var hip_height := 0.92
var stride := 0.0
var moved := 0.0
var last_pos := Vector3.ZERO
var collider: AnimatableBody3D = null
var blocked_time := 0.0
var greeted := false
var asleep := false            # eyes shut, head bowed, no greeting
var wave_time := -1.0
var pause_left := 2.0
var scale_h := 1.0
var spin_node: Node3D = null

## One of the fourteen townspeople from models/citizens (citizen_01 to citizen_14).
## 0 means the figure keeps its built body. Set it per figure with {"citizen": n},
## or in a look with "citizen": n.
var citizen := 0
var rig: Skeleton3D = null
var rig_bones: Array = []      # [bone index, pivot node] pairs, copied every frame
var rig_chest := -1


static func mat(color: Color, rough := 0.7, emit := Color.BLACK, energy := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


## Soft cloth: a faint sheen along the edges, the way felt and velour catch light,
## and both sides drawn so the inside of a hood or a hem shows.
static func cloth(color: Color, rough := 0.9, sheen := 0.45) -> StandardMaterial3D:
	var m := mat(color, rough)
	m.rim_enabled = true
	m.rim = sheen
	m.rim_tint = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Glazed ceramic or fibreglass: a hard clear coat over the colour.
static func glazed(color: Color, rough := 0.25, glow := 0.0) -> StandardMaterial3D:
	var m := mat(color, rough, color, glow)
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.clearcoat_roughness = 0.15
	m.rim_enabled = true
	m.rim = 0.2
	m.rim_tint = 0.3
	return m


func _part(mesh: Mesh, m: Material, pos: Vector3, parent: Node3D = null, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else body).add_child(mi)
	return mi


func _pivot(pos: Vector3, parent: Node3D = null, rot := Vector3.ZERO) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	p.rotation = rot
	(parent if parent != null else body).add_child(p)
	return p


static func cyl(top: float, bottom: float, height: float, segs := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = segs
	return c


static func sphere(r: float, h := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = 32
	s.rings = 16
	return s


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 16
	c.rings = 6
	return c


## A shape turned on a lathe: profile is a list of (radius, height) points from the
## bottom up. folds ripples the edge like hanging cloth, strongest at the hem.
## sweep below a full turn leaves the back or front open, for hoods and cowls.
static func lathe(profile: Array, segs := 40, folds := 0, fold_depth := 0.0, sweep := TAU) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := profile.size()
	var y0: float = (profile[0] as Vector2).y
	var y1: float = (profile[rows - 1] as Vector2).y
	var cols := segs + 1
	for r in rows:
		var pt: Vector2 = profile[r]
		var k := 1.0 - clampf((pt.y - y0) / maxf(0.001, y1 - y0), 0.0, 1.0)
		for c in cols:
			var a := -sweep * 0.5 + sweep * float(c) / segs
			var rad := pt.x * (1.0 + fold_depth * k * k * sin(a * folds))
			st.set_uv(Vector2(float(c) / segs, 1.0 - float(r) / (rows - 1)))
			st.add_vertex(Vector3(sin(a) * rad, pt.y, cos(a) * rad))
	for r in rows - 1:
		for c in segs:
			var i0 := r * cols + c
			var i1 := i0 + 1
			var i2 := i0 + cols
			var i3 := i2 + 1
			st.add_index(i0)
			st.add_index(i2)
			st.add_index(i1)
			st.add_index(i1)
			st.add_index(i2)
			st.add_index(i3)
	st.generate_normals()
	return st.commit()


static func pts(values: Array) -> Array:
	var out := []
	for i in range(0, values.size(), 2):
		out.append(Vector2(values[i], values[i + 1]))
	return out


## An arm: a shoulder pivot with an upper arm, an elbow pivot with a forearm, and a hand.
## Returns [shoulder, elbow].
func _arm(at: Vector3, sleeve: Material, skin: Material, upper := 0.3, fore := 0.28, r := 0.05, sleeve_flare := 1.0, parent: Node3D = null) -> Array:
	var shoulder := _pivot(at, parent)
	_part(sphere(r * 1.25), sleeve, Vector3.ZERO, shoulder)
	_part(cyl(r, r * 0.9, upper, 16), sleeve, Vector3(0, -upper * 0.5, 0), shoulder)
	var elbow := _pivot(Vector3(0, -upper, 0), shoulder)
	_part(sphere(r * 0.95), sleeve, Vector3.ZERO, elbow)
	_part(cyl(r * 0.9, r * sleeve_flare, fore, 16), sleeve, Vector3(0, -fore * 0.5, 0), elbow)
	# The hand: a soft flattened palm and a hint of fingers held together.
	var hand := _pivot(Vector3(0, -fore - 0.02, 0), elbow)
	_part(sphere(r * 0.85), skin, Vector3(0, -0.035, 0), hand, Vector3.ZERO, Vector3(0.9, 1.3, 0.45))
	_part(capsule(r * 0.35, r * 1.6), skin, Vector3(0, -0.09, 0.005), hand, Vector3.ZERO, Vector3(1.9, 1.0, 0.7))
	_part(capsule(r * 0.22, r * 1.1), skin, Vector3(-r * 0.75, -0.04, 0.02), hand, Vector3(0, 0, 0.5))
	return [shoulder, elbow]


func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	home = global_position
	wander_target = home
	blink_at = randf_range(2.0, 5.0)
	match kind:
		"hostess":
			_build_hostess()
		"choir", "floater":
			_build_choir()
		"usher":
			_build_usher()
		"visitor":
			_build_cat()
		"tall":
			_build_tall()
		"saucer":
			_build_saucer()
		"diver":
			_build_diver()
		"face":
			_build_face()
		"operator":
			_build_operator()
		"figure":
			_build_figure()
	_use_model_if_any()
	if kind == "figure":
		_use_citizen()
	_add_collider()
	last_pos = global_position
	if behavior == "":
		behavior = {"usher": "stand", "operator": "work", "diver": "stand"}.get(kind, "")
	pause_left = randf_range(1.0, 5.0)


## A body you bump into, shaped to each kind. Floaters, saucers and the cat have none.
func _add_collider() -> void:
	var dims := {"hostess": [0.32, 1.85], "usher": [0.42, 2.3], "choir": [0.45, 2.3],
		"operator": [0.4, 1.95], "diver": [0.3, 1.85], "tall": [0.25, 3.6]}
	var r := 0.0
	var h := 0.0
	if kind == "figure":
		r = float(look.get("width", 0.3)) * scale_h
		h = 1.85 * scale_h
		if behavior == "float":
			return
	elif dims.has(kind):
		r = dims[kind][0]
		h = dims[kind][1]
	else:
		return
	collider = AnimatableBody3D.new()
	collider.sync_to_physics = false
	collider.collision_layer = 1
	collider.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(h, r * 2.0 + 0.01)
	cs.shape = cap
	cs.position.y = h / 2.0
	collider.add_child(cs)
	add_child(collider)


## If a model file for this figure exists (res://models/<kind>.glb or .gltf, for
## example one made from a picture with an image-to-3D tool), show it in place of
## the code-built figure. The built joints, lamp and eyes stay as hidden helpers, so
## the figure still turns, breathes and lights its lamp the same way.
func _use_model_if_any() -> void:
	var path := ""
	for ext in ["glb", "gltf"]:
		var p := "res://models/%s.%s" % [kind, ext]
		if ResourceLoader.exists(p):
			path = p
			break
	if path == "":
		return
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Could not load the model " + path + ", keeping the built figure.")
		return
	_hide_meshes(body)
	var model := scene.instantiate()
	model.name = "Model"
	(torso if torso != null else body).add_child(model)
	var settings := "res://models/%s.txt" % kind
	if FileAccess.file_exists(settings):
		# One optional line: scale, then a height offset and a turn in degrees.
		var parts := FileAccess.get_file_as_string(settings).strip_edges().split(" ", false)
		if parts.size() > 0 and model is Node3D:
			(model as Node3D).scale = Vector3.ONE * float(parts[0])
		if parts.size() > 1 and model is Node3D:
			(model as Node3D).position.y = float(parts[1])
		if parts.size() > 2 and model is Node3D:
			(model as Node3D).rotation_degrees.y = float(parts[2])
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null and anim.get_animation_list().size() > 0:
		anim.play(anim.get_animation_list()[0])


## A townsperson's skinned body in place of the built one. The built joints stay as
## hidden helpers: walking, sitting, waving, breathing and looking at you all move
## them as before, and every frame their turns are copied onto the matching bones.
func _use_citizen() -> void:
	var n := citizen if citizen > 0 else int(look.get("citizen", 0))
	if n <= 0:
		return
	var path := "res://models/citizens/citizen_%02d.glb" % n
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Could not load " + path + ", keeping the built figure.")
		return
	_hide_meshes(body)
	_hide_lights(body)
	scale_h = 1.0
	body.scale = Vector3.ONE
	var model := scene.instantiate()
	model.name = "Citizen"
	body.add_child(model)
	rig = _find_skeleton(model)
	if rig == null:
		return
	var pairs := {"Shoulder_N": 0, "Shoulder_P": 1}
	for i in leg_pivots.size():
		var side := "N" if i == 0 else "P"
		for j in 3:
			var bi := rig.find_bone(["Thigh_", "Knee_", "Ankle_"][j] + side)
			if bi >= 0:
				rig_bones.append([bi, leg_pivots[i][j]])
	for bname in pairs:
		var bi := rig.find_bone(bname)
		var i: int = pairs[bname]
		if bi >= 0 and swing_arms.size() == 2:
			rig_bones.append([bi, swing_arms[i]])
		var ei := rig.find_bone(("Elbow_N" if i == 0 else "Elbow_P"))
		if ei >= 0 and elbows.size() == 2:
			rig_bones.append([ei, elbows[i]])
	var hb := rig.find_bone("Head")
	if hb >= 0 and head_node != null:
		rig_bones.append([hb, head_node])
	rig_chest = rig.find_bone("Chest")
	var th := rig.find_bone("Thigh_N")
	if th >= 0:
		hip_height = rig.get_bone_global_rest(th).origin.y


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


func _hide_lights(node: Node) -> void:
	for c in node.get_children():
		if c is Light3D:
			(c as Light3D).visible = false
		_hide_lights(c)


func _drive_rig() -> void:
	for pair in rig_bones:
		var pv := pair[1] as Node3D
		rig.set_bone_pose_rotation(int(pair[0]), pv.quaternion)
	if rig_chest >= 0 and torso != null:
		rig.set_bone_pose_scale(rig_chest, torso.scale)


func _hide_meshes(node: Node) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
		_hide_meshes(c)


func _build_hostess() -> void:
	# After the picture of the woman under the orange halo: a magenta tunic with a tall
	# folded collar up to the jaw, a pale face with wide blue-shadowed eyes, and a round
	# orange halo-cap behind her head carrying a raised violet eye.
	var magenta := cloth(Color(0.8, 0.27, 0.62), 0.82, 0.55)
	var magenta_dark := cloth(Color(0.62, 0.18, 0.5), 0.85, 0.45)
	var skin := glazed(Color(0.93, 0.78, 0.7), 0.45)
	var white := glazed(Color(0.98, 0.97, 0.95), 0.1)
	var iris := glazed(Color(0.25, 0.45, 0.85), 0.1)
	var dark := glazed(Color(0.03, 0.02, 0.04), 0.05)
	var shadow := glazed(Color(0.45, 0.42, 0.85), 0.5)
	var lips := glazed(Color(0.72, 0.36, 0.42), 0.3)
	var orange := glazed(Color(1.0, 0.55, 0.3), 0.35)
	var violet := glazed(Color(0.62, 0.42, 0.88), 0.3, 0.25)
	_legs(0.86, 0.1, magenta_dark, orange, 0.055)
	torso = _pivot(Vector3.ZERO)
	_part(lathe(pts([0.31, 0.58, 0.3, 0.64, 0.27, 0.82, 0.22, 1.05, 0.21, 1.15,
		0.23, 1.27, 0.25, 1.36, 0.22, 1.43, 0.1, 1.48]), 48, 10, 0.045), magenta, Vector3.ZERO, torso)
	# The tall collar, folded once, standing up around the neck.
	_part(lathe(pts([0.13, 0.0, 0.115, 0.08, 0.11, 0.17, 0.12, 0.22]), 36, 6, 0.03), magenta_dark, Vector3(0, 1.43, 0), torso)
	var right := _arm(Vector3(0.26, 1.34, 0.0), magenta, skin, 0.3, 0.27, 0.05, 1.25, torso)
	arm_pivot = right[0]
	elbow_pivot = right[1]
	var left := _arm(Vector3(-0.26, 1.34, 0.0), magenta, skin, 0.3, 0.27, 0.05, 1.25, torso)
	(left[0] as Node3D).rotation = Vector3(-0.25, 0, -0.08)
	(left[1] as Node3D).rotation = Vector3(-1.2, 0, 0.3)
	head_node = _pivot(Vector3(0, 1.5, 0), torso)
	_part(cyl(0.05, 0.055, 0.14, 16), skin, Vector3(0, 0.06, 0), head_node)
	# A long, gaunt face with high cheekbones.
	_part(sphere(0.12), skin, Vector3(0, 0.24, 0.02), head_node, Vector3.ZERO, Vector3(0.86, 1.25, 0.92))
	for side in [-1.0, 1.0]:
		_part(sphere(0.04), skin, Vector3(0.062 * side, 0.21, 0.08), head_node, Vector3.ZERO, Vector3(0.9, 0.6, 0.8))
		# Wide, staring eyes: white, blue iris, dark pupil, violet-blue shadow above.
		_part(sphere(0.026), white, Vector3(0.043 * side, 0.265, 0.1), head_node, Vector3.ZERO, Vector3(1.2, 1.0, 0.7))
		_part(sphere(0.014), iris, Vector3(0.043 * side, 0.265, 0.117), head_node, Vector3.ZERO, Vector3(1.0, 1.0, 0.5))
		eyes.append(_part(sphere(0.008), dark, Vector3(0.043 * side, 0.265, 0.124), head_node))
		_part(sphere(0.03), shadow, Vector3(0.045 * side, 0.29, 0.095), head_node, Vector3(0, 0, 0.2 * side), Vector3(1.3, 0.5, 0.5))
	_part(sphere(0.028), skin, Vector3(0, 0.225, 0.125), head_node, Vector3(0.3, 0, 0), Vector3(0.55, 1.2, 0.8))
	_part(capsule(0.011, 0.055), lips, Vector3(0, 0.17, 0.112), head_node, Vector3(0, 0, PI / 2.0), Vector3(1.0, 1.0, 0.6))
	# The halo-cap: a close round cap with a wide disc standing behind it.
	_part(sphere(0.14), orange, Vector3(0, 0.33, -0.005), head_node, Vector3(-0.15, 0, 0), Vector3(1.0, 0.62, 1.05))
	_part(cyl(0.34, 0.34, 0.045, 48), orange, Vector3(0, 0.3, -0.07), head_node, Vector3(PI / 2.0 - 0.15, 0, 0))
	_part(TorusMesh.new(), orange, Vector3(0, 0.3, -0.07), head_node, Vector3(PI / 2.0 - 0.15, 0, 0), Vector3(0.34, 0.34, 0.34))
	# The raised violet eye on the brow of the cap.
	var sigil := _pivot(Vector3(0, 0.36, 0.115), head_node, Vector3(-0.35, 0, 0))
	_part(sphere(0.06), violet, Vector3.ZERO, sigil, Vector3.ZERO, Vector3(1.6, 0.7, 0.35))
	_part(sphere(0.027), orange, Vector3(0, 0, 0.012), sigil, Vector3.ZERO, Vector3(1.0, 1.0, 0.5))
	_part(sphere(0.014), dark, Vector3(0, 0, 0.022), sigil)


func _build_choir() -> void:
	# After the robed circle around the pyramid: heavy robes that pool on the floor,
	# tall pointed hoods, sleeves joined in front, and a glowing disc in the dark hollow.
	var velour := cloth(robe_color, 0.95, 0.55)
	var hollow := mat(Color(0.01, 0.01, 0.015), 1.0)
	var disc := mat(disc_color, 0.4, disc_color, 2.6)
	torso = _pivot(Vector3.ZERO)
	_part(lathe(pts([0.56, 0.0, 0.52, 0.06, 0.42, 0.4, 0.32, 0.9, 0.26, 1.25, 0.27, 1.42, 0.24, 1.52, 0.14, 1.6]), 48, 9, 0.09), velour, Vector3.ZERO, torso)
	for side in [-1.0, 1.0]:
		var sleeve := _pivot(Vector3(0.25 * side, 1.45, 0.02), torso, Vector3(-0.9, 0.0, 0.55 * side))
		_part(lathe(pts([0.07, 0.0, 0.08, -0.15, 0.1, -0.32, 0.13, -0.42]), 24, 5, 0.06), velour, Vector3.ZERO, sleeve)
	head_node = _pivot(Vector3(0, 1.55, 0), torso)
	# A tall hood rising to a point, open at the front.
	_part(lathe(pts([0.3, 0.0, 0.27, 0.1, 0.25, 0.25, 0.21, 0.4, 0.15, 0.55, 0.08, 0.7, 0.03, 0.82, 0.0, 0.88]), 40, 5, 0.05, TAU * 0.8), velour, Vector3(0, 0, -0.02), head_node, Vector3(0.05, PI, 0))
	_part(sphere(0.2), hollow, Vector3(0, 0.27, 0.0), head_node, Vector3.ZERO, Vector3(0.9, 1.05, 0.8))
	_part(cyl(0.12, 0.12, 0.015, 40), disc, Vector3(0, 0.27, 0.16), head_node, Vector3(PI / 2.0, 0, 0))
	eyes.append(_part(sphere(0.02), mat(disc_color.lightened(0.4), 0.2, disc_color.lightened(0.5), 5.0), Vector3(0, 0.27, 0.175), head_node))


func _build_usher() -> void:
	# After the bearded man in the great orange hat: an orange robe, a half-violet,
	# half-white mask with a green cheek, a long white beard, and a huge flat brim.
	# He still carries the pearl lamp on a pole.
	var robe := cloth(Color(0.98, 0.47, 0.17), 0.85, 0.45)
	var robe_dark := cloth(Color(0.82, 0.34, 0.12), 0.85, 0.35)
	var skin := glazed(Color(0.88, 0.68, 0.56), 0.5)
	var white := glazed(Color(0.97, 0.96, 0.94), 0.15)
	var violet := glazed(Color(0.48, 0.32, 0.78), 0.2)
	var green := glazed(Color(0.45, 0.72, 0.6), 0.3)
	var dark := glazed(Color(0.03, 0.02, 0.04), 0.05)
	var beard := cloth(Color(0.93, 0.91, 0.88), 1.0, 0.7)
	var hat := glazed(Color(1.0, 0.56, 0.22), 0.5)
	var brass := mat(Color(0.95, 0.7, 0.35), 0.3, Color.BLACK, 0.0, 0.9)
	var pearl := mat(Color(1.0, 0.95, 0.9), 0.1, Color(1.0, 0.85, 0.7), 4.0)
	_legs(1.0, 0.12, robe_dark, glazed(Color(0.2, 0.12, 0.08), 0.4), 0.07)
	torso = _pivot(Vector3.ZERO)
	_part(lathe(pts([0.38, 0.42, 0.36, 0.5, 0.31, 0.78, 0.27, 1.2, 0.27, 1.4, 0.3, 1.6, 0.31, 1.74, 0.26, 1.86, 0.12, 1.94, 0.08, 1.98]), 44, 7, 0.05), robe, Vector3.ZERO, torso)
	_part(lathe(pts([0.275, 1.1, 0.285, 1.15, 0.275, 1.2]), 40), robe_dark, Vector3.ZERO, torso)
	var right := _arm(Vector3(0.3, 1.8, 0.0), robe, skin, 0.38, 0.34, 0.065, 1.45, torso)
	arm_pivot = right[0]
	(right[1] as Node3D).rotation.x = -1.3
	var left := _arm(Vector3(-0.3, 1.8, 0.0), robe, skin, 0.38, 0.34, 0.065, 1.45, torso)
	(left[0] as Node3D).rotation.z = -0.06
	var pole := _pivot(Vector3(0, -0.66, 0.0), right[1] as Node3D, Vector3(1.3, 0, 0))
	_part(cyl(0.014, 0.014, 2.0, 8), white, Vector3(0, 0.3, 0), pole)
	_part(TorusMesh.new(), brass, Vector3(0, 1.28, 0), pole, Vector3.ZERO, Vector3(0.12, 0.12, 0.12))
	_part(sphere(0.1), pearl, Vector3(0, 1.38, 0), pole)
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = Color(1.0, 0.78, 0.55)
	lamp_light.light_energy = 1.6
	lamp_light.omni_range = 7.0
	lamp_light.position = Vector3(0, 1.38, 0)
	pole.add_child(lamp_light)
	head_node = _pivot(Vector3(0, 1.97, 0), torso)
	_part(cyl(0.065, 0.075, 0.12, 16), skin, Vector3(0, 0.05, 0), head_node)
	# The mask: white, with its left half and brow painted violet and a green cheek.
	_part(sphere(0.145), white, Vector3(0, 0.25, 0.02), head_node, Vector3.ZERO, Vector3(0.9, 1.12, 1.0))
	_part(sphere(0.147), violet, Vector3(-0.035, 0.27, 0.02), head_node, Vector3.ZERO, Vector3(0.62, 1.05, 0.98))
	_part(sphere(0.04), green, Vector3(0.07, 0.2, 0.118), head_node, Vector3.ZERO, Vector3(1.0, 0.8, 0.4))
	_part(sphere(0.042), white, Vector3(0, 0.24, 0.15), head_node, Vector3(0.25, 0, 0), Vector3(0.6, 1.4, 0.9))
	for side in [-1.0, 1.0]:
		eyes.append(_part(sphere(0.024), dark, Vector3(0.055 * side, 0.29, 0.128), head_node, Vector3.ZERO, Vector3(1.4, 0.8, 0.5)))
	# A long white beard falling from the chin, in soft ripples.
	_part(lathe(pts([0.02, 0.0, 0.06, 0.12, 0.1, 0.25, 0.12, 0.34, 0.1, 0.4]), 28, 9, 0.12, TAU * 0.6), beard, Vector3(0, -0.2, 0.04), head_node, Vector3(0, PI, 0))
	_part(sphere(0.09), beard, Vector3(0, 0.15, 0.09), head_node, Vector3.ZERO, Vector3(1.1, 0.8, 0.7))
	# The great hat: a low crown and a brim wider than his shoulders.
	_part(lathe(pts([0.62, 0.0, 0.62, 0.025, 0.4, 0.045, 0.2, 0.06, 0.18, 0.2, 0.15, 0.25, 0.0, 0.26]), 56), hat, Vector3(0, 0.36, 0), head_node, Vector3(-0.12, 0, 0))


func _build_cat() -> void:
	# The Visitor: a small, very fluffy white cat in tiny round dark glasses.
	var fur := mat(Color(0.98, 0.96, 0.95), 1.0, Color(1, 1, 1), 0.06)
	fur.rim_enabled = true
	fur.rim = 0.9
	fur.rim_tint = 0.2
	var black := glazed(Color(0.02, 0.02, 0.03), 0.05)
	var pink := mat(Color(1.0, 0.62, 0.66), 0.6)
	torso = _pivot(Vector3.ZERO)
	_part(capsule(0.13, 0.52), fur, Vector3(0, 0.22, -0.02), torso, Vector3(PI / 2.0, 0, 0), Vector3(1.05, 1.0, 0.95))
	# Fluff: soft tufts all along the body and a ruff around the neck.
	for i in 14:
		var a := TAU * i / 14.0
		_part(sphere(0.07), fur, Vector3(cos(a) * 0.1, 0.24 + sin(a) * 0.07, -0.2 + (i % 7) * 0.065), torso)
	for i in 8:
		var a := TAU * i / 8.0
		_part(sphere(0.06), fur, Vector3(cos(a) * 0.1, 0.3 + sin(a) * 0.07, 0.16), torso)
	for leg in [Vector3(-0.07, 0, 0.14), Vector3(0.07, 0, 0.14), Vector3(-0.07, 0, -0.17), Vector3(0.07, 0, -0.17)]:
		_part(capsule(0.04, 0.2), fur, leg + Vector3(0, 0.1, 0), torso)
		_part(sphere(0.04), fur, leg + Vector3(0, 0.015, 0.012), torso, Vector3.ZERO, Vector3(1.0, 0.6, 1.3))
	var seg := _pivot(Vector3(0, 0.26, -0.27), torso, Vector3(-0.6, 0, 0))
	for i in 5:
		_part(capsule(0.045 - i * 0.004, 0.12), fur, Vector3(0, 0.045, 0), seg)
		seg = _pivot(Vector3(0, 0.085, 0), seg, Vector3(0.35, 0.08, 0))
	head_node = _pivot(Vector3(0, 0.37, 0.2), torso)
	_part(sphere(0.11), fur, Vector3.ZERO, head_node, Vector3.ZERO, Vector3(1.2, 0.95, 1.0))
	for side in [-1.0, 1.0]:
		_part(sphere(0.06), fur, Vector3(0.08 * side, -0.03, 0.02), head_node)
	_part(sphere(0.05), fur, Vector3(0, -0.03, 0.08), head_node, Vector3.ZERO, Vector3(1.2, 0.8, 0.9))
	for side in [-1.0, 1.0]:
		_part(cyl(0.0, 0.045, 0.08, 12), fur, Vector3(0.065 * side, 0.09, -0.01), head_node, Vector3(-0.1, 0, -0.4 * side), Vector3(1.0, 1.0, 0.5))
		_part(cyl(0.0, 0.028, 0.055, 12), pink, Vector3(0.065 * side, 0.085, 0.005), head_node, Vector3(-0.1, 0, -0.4 * side), Vector3(1.0, 1.0, 0.3))
		_part(cyl(0.032, 0.032, 0.008, 20), black, Vector3(0.042 * side, 0.015, 0.103), head_node, Vector3(PI / 2.0, 0, 0))
	_part(capsule(0.004, 0.08), black, Vector3(0, 0.017, 0.108), head_node, Vector3(0, 0, PI / 2.0))
	_part(sphere(0.012), pink, Vector3(0, -0.01, 0.13), head_node)


func _build_tall() -> void:
	# The Lamplighter, after the stilt figure in the snow: a thin black body high on
	# long jointed legs, arms that hang to the knees, and for a head a wide flat dark
	# disc with one red ringed eye in the middle of it.
	var black := glazed(Color(0.03, 0.025, 0.035), 0.35)
	var cloth_black := cloth(Color(0.02, 0.018, 0.025), 0.7, 0.35)
	torso = _pivot(Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var hip := _pivot(Vector3(0.09 * side, 2.05, 0), torso)
		_part(cyl(0.035, 0.03, 1.05, 10), black, Vector3(0, -0.52, 0), hip)
		var knee := _pivot(Vector3(0, -1.05, 0), hip, Vector3(-0.05, 0, 0))
		_part(sphere(0.045), black, Vector3.ZERO, knee)
		_part(cyl(0.03, 0.022, 1.0, 10), black, Vector3(0, -0.5, 0), knee)
		_part(sphere(0.05), black, Vector3(0, -1.0, 0.04), knee, Vector3.ZERO, Vector3(0.8, 0.4, 1.6))
	# A narrow body, like a folded umbrella, and a thin neck.
	_part(lathe(pts([0.06, 2.0, 0.13, 2.15, 0.16, 2.5, 0.15, 2.85, 0.08, 3.0]), 20, 4, 0.06), cloth_black, Vector3.ZERO, torso)
	head_node = _pivot(Vector3(0, 3.0, 0), torso)
	_part(cyl(0.025, 0.03, 0.3, 10), black, Vector3(0, 0.15, 0), head_node)
	# The head: a wide shallow disc, tipped toward you.
	var disc := _pivot(Vector3(0, 0.34, 0.05), head_node, Vector3(0.85, 0, 0))
	_part(lathe(pts([0.0, -0.06, 0.5, -0.03, 0.62, 0.0, 0.6, 0.02, 0.3, 0.05, 0.0, 0.06]), 48), black, Vector3.ZERO, disc)
	eye_mat = mat(Color(1.0, 0.25, 0.25), 0.3, Color(1.0, 0.22, 0.25), 3.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.06
	ring.outer_radius = 0.1
	ring.rings = 24
	_part(ring, eye_mat, Vector3(0.0, 0.06, 0.0), disc)
	_part(cyl(0.06, 0.06, 0.01, 24), glazed(Color(0.97, 0.94, 0.92), 0.1), Vector3(0, 0.062, 0), disc)
	eyes.append(_part(sphere(0.028), glazed(Color(0.02, 0.01, 0.02), 0.05), Vector3(0, 0.07, 0), disc, Vector3.ZERO, Vector3(1.0, 0.5, 1.0)))
	for side in [-1.0, 1.0]:
		var arm := _arm(Vector3(0.15 * side, 2.85, 0.0), black, black, 0.85, 0.8, 0.025, 1.0, torso)
		(arm[0] as Node3D).rotation.z = 0.06 * side
		(arm[1] as Node3D).rotation.x = -0.12
		for f in 3:
			var finger := _pivot(Vector3((f - 1) * 0.015, -0.86, 0.0), arm[1] as Node3D, Vector3(0.05 * f, 0, (f - 1) * 0.08))
			_part(capsule(0.007, 0.16), black, Vector3(0, -0.08, 0), finger)
			var tip := _pivot(Vector3(0, -0.16, 0), finger, Vector3(-0.3, 0, 0))
			_part(capsule(0.006, 0.13), black, Vector3(0, -0.06, 0), tip)
		arms.append(arm[0])


func _build_diver() -> void:
	# After the pink figure behind the red curtain: a glossy pink suit, a clear dome
	# helmet over a smooth pink head with two great dark lenses for eyes, a little
	# knob on top, and one violet tear that keeps running down the glass.
	var latex := glazed(Color(1.0, 0.4, 0.72), 0.12)
	latex.clearcoat = 1.0
	var lens := glazed(Color(0.04, 0.02, 0.06), 0.02)
	var glass := mat(Color(0.85, 0.85, 1.0, 0.16), 0.02)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.6
	var tear := mat(Color(0.7, 0.4, 1.0, 0.85), 0.05, Color(0.65, 0.35, 1.0), 1.5)
	tear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_legs(0.9, 0.1, latex, latex, 0.07)
	torso = _pivot(Vector3.ZERO)
	_part(lathe(pts([0.15, 0.85, 0.2, 0.95, 0.19, 1.15, 0.23, 1.35, 0.22, 1.45, 0.08, 1.55]), 36), latex, Vector3.ZERO, torso)
	var right := _arm(Vector3(0.24, 1.42, 0.0), latex, latex, 0.3, 0.28, 0.045, 1.0, torso)
	arm_pivot = right[0]
	var left := _arm(Vector3(-0.24, 1.42, 0.0), latex, latex, 0.3, 0.28, 0.045, 1.0, torso)
	(left[0] as Node3D).rotation.z = -0.08
	swing_arms = [left[0], right[0]]
	elbows = [left[1], right[1]]
	head_node = _pivot(Vector3(0, 1.52, 0), torso)
	_part(cyl(0.06, 0.08, 0.16, 20), latex, Vector3(0, 0.06, 0), head_node)
	_part(sphere(0.12), latex, Vector3(0, 0.25, 0), head_node, Vector3.ZERO, Vector3(0.95, 1.15, 0.95))
	for side in [-1.0, 1.0]:
		eyes.append(_part(sphere(0.06), lens, Vector3(0.055 * side, 0.27, 0.085), head_node, Vector3(0, 0.3 * side, 0), Vector3(0.9, 1.15, 0.5)))
	_part(sphere(0.2), glass, Vector3(0, 0.25, 0), head_node, Vector3.ZERO, Vector3(1.0, 1.1, 1.0))
	_part(cyl(0.012, 0.012, 0.1, 8), latex, Vector3(0, 0.49, 0), head_node)
	_part(sphere(0.035), latex, Vector3(0, 0.55, 0), head_node)
	var drop := _part(capsule(0.012, 0.16), tear, Vector3(0.06, 0.12, 0.19), head_node)
	drop.name = "Tear"


func _build_face() -> void:
	# After the great pale face among the trees: a head taller than a person, on a
	# segmented white neck, with heavy brows, glassy eyes that follow you, and red lips.
	var porcelain := glazed(Color(0.84, 0.88, 0.97), 0.35)
	var seg_m := glazed(Color(0.78, 0.8, 0.86), 0.4)
	var white := glazed(Color(0.98, 0.97, 0.95), 0.05)
	var dark := glazed(Color(0.04, 0.03, 0.06), 0.02)
	var lips := glazed(Color(0.75, 0.3, 0.38), 0.25)
	var brow := glazed(Color(0.62, 0.66, 0.8), 0.4)
	torso = _pivot(Vector3.ZERO)
	for i in 6:
		_part(cyl(0.28 - i * 0.015, 0.3 - i * 0.015, 0.3, 24), seg_m, Vector3(0, 0.15 + i * 0.33, 0), torso)
		_part(TorusMesh.new(), seg_m, Vector3(0, 0.32 + i * 0.33, 0), torso, Vector3.ZERO, Vector3(0.3, 0.3, 0.3))
	head_node = _pivot(Vector3(0, 2.05, 0), torso)
	_part(sphere(0.75), porcelain, Vector3(0, 0.9, 0), head_node, Vector3.ZERO, Vector3(0.82, 1.25, 0.85))
	_part(sphere(0.2), porcelain, Vector3(0, 0.8, 0.62), head_node, Vector3(0.35, 0, 0), Vector3(0.6, 1.35, 0.9))
	for side in [-1.0, 1.0]:
		_part(sphere(0.12), white, Vector3(0.24 * side, 1.08, 0.5), head_node, Vector3.ZERO, Vector3(1.25, 0.85, 0.6))
		eyes.append(_part(sphere(0.06), dark, Vector3(0.24 * side, 1.08, 0.57), head_node, Vector3.ZERO, Vector3(1.0, 1.0, 0.5)))
		_part(capsule(0.04, 0.34), brow, Vector3(0.25 * side, 1.26, 0.52), head_node, Vector3(0, 0, PI / 2.0 + 0.22 * side), Vector3(1.0, 1.0, 0.6))
		_part(sphere(0.16), porcelain, Vector3(0.3 * side, 0.7, 0.45), head_node, Vector3.ZERO, Vector3(1.0, 0.8, 0.7))
	_part(capsule(0.065, 0.36), lips, Vector3(0, 0.48, 0.6), head_node, Vector3(0, 0, PI / 2.0), Vector3(1.0, 1.0, 0.7))
	_part(capsule(0.05, 0.28), lips, Vector3(0, 0.4, 0.58), head_node, Vector3(0, 0, PI / 2.0), Vector3(1.0, 1.0, 0.6))


func _build_operator() -> void:
	# After the man in the orange hood with the round black goggles: a heavy orange
	# hooded cape and scarf, a knitted cap, and a headset of four round speakers on
	# two bent antennae.
	var orange := cloth(Color(0.95, 0.42, 0.14), 0.9, 0.45)
	var orange_knit := cloth(Color(0.9, 0.36, 0.14), 1.0, 0.3)
	var skin := glazed(Color(0.42, 0.27, 0.2), 0.5)
	var black := glazed(Color(0.03, 0.03, 0.04), 0.1)
	var chrome := mat(Color(0.85, 0.85, 0.9), 0.15, Color.BLACK, 0.0, 1.0)
	var red := glazed(Color(0.85, 0.25, 0.15), 0.3)
	_legs(0.9, 0.11, cloth(Color(0.12, 0.1, 0.12), 0.9, 0.3), black, 0.065)
	torso = _pivot(Vector3.ZERO)
	_part(lathe(pts([0.42, 0.5, 0.41, 0.56, 0.37, 0.8, 0.34, 1.1, 0.36, 1.3, 0.38, 1.42, 0.3, 1.5, 0.12, 1.55]), 44, 6, 0.06), orange, Vector3.ZERO, torso)
	_part(lathe(pts([0.16, 0.0, 0.2, 0.06, 0.17, 0.14, 0.11, 0.2]), 32, 10, 0.08), orange_knit, Vector3(0, 1.48, 0.01), torso)
	var right := _arm(Vector3(0.3, 1.4, 0.0), orange, skin, 0.3, 0.28, 0.06, 1.3, torso)
	arm_pivot = right[0]
	elbow_pivot = right[1]
	var op_left := _arm(Vector3(-0.3, 1.4, 0.0), orange, skin, 0.3, 0.28, 0.06, 1.3, torso)
	swing_arms = [op_left[0], right[0]]
	elbows = [op_left[1], right[1]]
	head_node = _pivot(Vector3(0, 1.62, 0), torso)
	_part(sphere(0.12), skin, Vector3(0, 0.13, 0.02), head_node, Vector3.ZERO, Vector3(0.9, 1.15, 0.95))
	_part(sphere(0.03), skin, Vector3(0, 0.1, 0.13), head_node, Vector3(0.3, 0, 0), Vector3(0.8, 1.1, 0.8))
	for side in [-1.0, 1.0]:
		_part(cyl(0.052, 0.052, 0.04, 24), chrome, Vector3(0.055 * side, 0.15, 0.11), head_node, Vector3(PI / 2.0, 0, 0))
		eyes.append(_part(cyl(0.044, 0.044, 0.045, 24), black, Vector3(0.055 * side, 0.15, 0.114), head_node, Vector3(PI / 2.0, 0, 0)))
	_part(sphere(0.135), orange_knit, Vector3(0, 0.22, 0.0), head_node, Vector3(-0.1, 0, 0), Vector3(1.0, 0.75, 1.0))
	# The headset: a band, two bent antennae, and four round speakers.
	var band := TorusMesh.new()
	band.inner_radius = 0.14
	band.outer_radius = 0.155
	_part(band, red, Vector3(0, 0.2, 0), head_node, Vector3(0, 0, PI / 2.0))
	for side in [-1.0, 1.0]:
		_part(cyl(0.008, 0.008, 0.26, 8), red, Vector3(0.12 * side, 0.4, 0), head_node, Vector3(0, 0, -0.5 * side))
		for k in 2:
			var c := Vector3((0.2 + k * 0.05) * side, 0.5 + k * 0.1, 0.0)
			_part(cyl(0.06, 0.06, 0.04, 24), black, c, head_node, Vector3(PI / 2.0, 0, 0))
			_part(cyl(0.035, 0.035, 0.045, 24), chrome, c, head_node, Vector3(PI / 2.0, 0, 0))


func _build_saucer() -> void:
	# A small orange saucer with one patient pilot under a glass dome and a blue headlamp.
	var orange := glazed(Color(0.95, 0.42, 0.18), 0.3)
	var dark := mat(Color(0.08, 0.07, 0.14), 0.25, Color.BLACK, 0.0, 0.6)
	var yellow := glazed(Color(1.0, 0.82, 0.2), 0.3)
	var blue := mat(Color(0.5, 0.6, 1.0), 0.2, Color(0.45, 0.55, 1.0), 4.0)
	var glass := mat(Color(0.8, 0.9, 1.0, 0.18), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 1.0
	_part(lathe(pts([0.0, -0.45, 0.5, -0.4, 0.95, -0.25, 1.6, -0.02, 1.62, 0.02, 1.2, 0.1, 0.55, 0.16, 0.0, 0.17]), 56), orange, Vector3.ZERO)
	_part(lathe(pts([0.6, -0.42, 0.62, -0.44, 0.6, -0.46]), 40), dark, Vector3.ZERO)
	for i in 8:
		var a := TAU * i / 8.0
		_part(sphere(0.05), mat(Color(1.0, 0.85, 0.6), 0.2, Color(1.0, 0.7, 0.4), 2.0), Vector3(sin(a) * 1.35, -0.1, cos(a) * 1.35))
	# The pilot: a small yellow round-headed figure, looking ahead.
	_part(cyl(0.18, 0.26, 0.3, 20), orange, Vector3(0, 0.3, -0.1))
	_part(sphere(0.19), yellow, Vector3(0, 0.62, -0.1))
	_part(sphere(0.03), dark, Vector3(-0.06, 0.65, 0.07))
	_part(sphere(0.03), dark, Vector3(0.06, 0.65, 0.07))
	_part(sphere(0.5, 0.6), glass, Vector3(0, 0.35, -0.1), null, Vector3.ZERO, Vector3(1.0, 1.4, 1.0))
	_part(sphere(0.07), blue, Vector3(0, -0.05, 1.05))
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = Color(0.55, 0.62, 1.0)
	lamp_light.light_energy = 2.0
	lamp_light.omni_range = 9.0
	lamp_light.position = Vector3(0, 0.1, 1.2)
	body.add_child(lamp_light)


## Small signs of life shared by all the figures: breathing, blinking, and the head
## turning to follow you while you are near. The head moves before the body does.
func _alive(delta: float) -> void:
	if torso != null and kind != "saucer":
		var breath := 1.0 + sin(t * 1.7 + home.x) * 0.008
		torso.scale = Vector3(breath, 1.0 + (breath - 1.0) * 0.4, breath)
	if asleep:
		for e in eyes:
			(e as Node3D).scale.y = 0.1
		if head_node != null:
			head_node.rotation.x = lerp_angle(head_node.rotation.x, 0.45 + sin(t * 0.4 + home.z) * 0.04, clampf(delta * 2.0, 0.0, 1.0))
			head_node.rotation.y = lerp_angle(head_node.rotation.y, 0.25, clampf(delta * 2.0, 0.0, 1.0))
		return
	if eyes.size() > 0 and kind != "tall":
		blink_at -= delta
		var closed := blink_at < 0.0 and blink_at > -0.12
		for e in eyes:
			(e as Node3D).scale.y = lerpf((e as Node3D).scale.y, 0.1 if closed else 1.0, clampf(delta * 30.0, 0.0, 1.0))
		if blink_at <= -0.12:
			blink_at = randf_range(2.5, 6.0)
	if head_node != null and player != null:
		var to := player.global_position + Vector3(0, 1.5, 0) - head_node.global_position
		var local := global_transform.basis.inverse() * to
		var want_yaw := 0.0
		var want_pitch := 0.0
		if to.length() < 9.0 and local.z > -0.2 and not player.has_meta("toll_face"):
			want_yaw = clampf(atan2(local.x, local.z), -0.9, 0.9)
			want_pitch = clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.4, 0.4)
		head_node.rotation.y = lerp_angle(head_node.rotation.y, want_yaw, clampf(delta * 2.5, 0.0, 1.0))
		head_node.rotation.x = lerp_angle(head_node.rotation.x, want_pitch, clampf(delta * 2.5, 0.0, 1.0))
	# The tall one's arms sway, very slightly, out of step.
	for i in arms.size():
		(arms[i] as Node3D).rotation.x = sin(t * 0.5 + i * 1.3) * 0.05


func _face_toward(target: Vector3, delta: float, speed := 1.5) -> void:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.01:
		return
	var want := atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, want, clampf(delta * speed, 0.0, 1.0))


func _visible_to_player(p: Vector3) -> bool:
	if player == null:
		return false
	return bool(player.call("is_point_visible", p))


func _physics_process(delta: float) -> void:
	if player == null:
		return
	t += delta
	state_time += delta
	_alive(delta)
	if kind == "figure" or (behavior != "" and kind in ["operator", "diver"]):
		_behave(delta)
	_animate_legs(delta)
	if rig != null:
		_drive_rig()
	if spin_node != null:
		spin_node.rotation.y += delta * 0.8
	match kind:
		"hostess":
			_hostess(delta)
		"choir":
			_choir(delta)
		"floater":
			# Someone who gave up their weight: drifting near the ceiling, turning slowly.
			body.position.y = hover_base + sin(t * 0.21 + home.z) * 0.5
			body.rotation.z = sin(t * 0.13) * 0.12
			rotation.y += delta * 0.04
		"usher":
			_usher(delta)
		"visitor":
			_cat(delta)
		"tall":
			_tall(delta)
		"saucer":
			_saucer(delta)
		"diver":
			# The violet tear runs down the glass, again and again.
			var tear: Node3D = null
			if head_node != null:
				tear = head_node.get_node_or_null("Tear") as Node3D
			if tear != null:
				var k := fmod(t * 0.35, 1.0)
				tear.position.y = 0.2 - k * 0.22
				tear.scale = Vector3.ONE * (1.0 - k * 0.6)
		"face":
			# It sways a little, like a tree.
			body.rotation.z = sin(t * 0.3) * 0.02


func _hostess(delta: float) -> void:
	var pp := player.global_position
	var dist := pp.distance_to(global_position)
	# She drifts very slightly, as if breathing.
	body.position.y = sin(t * 0.8) * 0.01
	if dist < 8.0:
		_face_toward(pp, delta, 1.2)
		# A slow, welcoming gesture toward the way onward.
		arm_pivot.rotation.x = lerpf(arm_pivot.rotation.x, -1.1, delta * 0.8)
	else:
		arm_pivot.rotation.x = lerpf(arm_pivot.rotation.x, 0.0, delta * 0.8)
	# When the player has passed her and she is out of sight, she is simply
	# waiting further ahead. She is never seen moving.
	if waypoint_index < waypoints.size() - 1:
		var passed := pp.z < global_position.z - 5.0
		if passed and not _visible_to_player(global_position + Vector3(0, 1.6, 0)):
			var nxt := waypoints[waypoint_index + 1]
			if not _visible_to_player(nxt + Vector3(0, 1.6, 0)):
				waypoint_index += 1
				global_position = nxt
				rotation.y = 0.0


func _choir(delta: float) -> void:
	# The choir turns as one to watch you, then slowly settles back.
	var pp := player.global_position
	if pp.distance_to(global_position) < 16.0:
		_face_toward(pp, delta, 0.7)
	else:
		_face_toward(rest_target, delta, 0.3)
	body.position.y = sin(t * 0.6 + home.x) * 0.012


func _usher(delta: float) -> void:
	var pp := player.global_position
	if gone:
		# Reappear at the next spot, but only where you are not looking.
		if waypoint_index < waypoints.size() - 1:
			var nxt := waypoints[waypoint_index + 1]
			if not _visible_to_player(nxt + Vector3(0, 1.5, 0)) and pp.distance_to(nxt) > 14.0:
				waypoint_index += 1
				global_position = nxt
				visible = true
				gone = false
				state = "idle"
		return
	if state == "idle":
		_face_toward(pp, delta, 0.8)
		arm_pivot.rotation.x = lerpf(arm_pivot.rotation.x, 0.15, delta)
		if pp.distance_to(global_position) < 9.0:
			state = "leaving"
			state_time = 0.0
	elif state == "leaving":
		# Lower the lamp, turn, and walk on.
		arm_pivot.rotation.x = lerpf(arm_pivot.rotation.x, 0.6, delta * 0.8)
		if state_time > 1.5:
			rotation.y = lerp_angle(rotation.y, PI, delta * 1.2)
			global_position.z -= 0.9 * delta
			lamp_light.light_energy = maxf(0.0, lamp_light.light_energy - delta * 0.4)
		if state_time > 6.0 or (state_time > 3.0 and not _visible_to_player(global_position + Vector3(0, 1.5, 0))):
			visible = false
			gone = true
			lamp_light.light_energy = 1.6


func _cat(delta: float) -> void:
	# Naps, then strolls a little, then naps again.
	if state == "idle":
		body.scale.y = lerpf(body.scale.y, 0.82, delta)
		if state_time > nap_length:
			nap_length = randf_range(6.0, 14.0)
			state = "walk"
			state_time = 0.0
			var a := randf() * TAU
			wander_target = home + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 3.5)
	elif state == "walk":
		body.scale.y = lerpf(body.scale.y, 1.0, delta * 2.0)
		var to := wander_target - global_position
		to.y = 0.0
		_face_toward(wander_target, delta, 3.0)
		if to.length() < 0.15 or state_time > 12.0:
			state = "idle"
			state_time = 0.0
		else:
			global_position += to.normalized() * 0.35 * delta
			body.position.y = absf(sin(t * 9.0)) * 0.015
	# If you come close, the cat looks up at you.
	if player.global_position.distance_to(global_position) < 2.5:
		_face_toward(player.global_position, delta, 2.0)


func _tall(delta: float) -> void:
	# Always at the far end of things. Turns to you, never comes closer.
	var pp := player.global_position
	var d := pp.distance_to(global_position)
	_face_toward(pp, delta, 0.25)
	if eye_mat != null:
		eye_mat.emission_energy_multiplier = lerpf(eye_mat.emission_energy_multiplier, 6.0 if d < 14.0 else 3.0, delta)
	if d < 13.0 and waypoint_index < waypoints.size() - 1:
		var head := global_position + Vector3(0, 3.5, 0)
		var nxt := waypoints[waypoint_index + 1]
		if not _visible_to_player(head) and not _visible_to_player(nxt + Vector3(0, 3.5, 0)):
			waypoint_index += 1
			global_position = nxt


func _saucer(delta: float) -> void:
	# Drifts ahead along the path, waits for you, and leaves at the end.
	var pp := player.global_position
	body.position.y = hover_base + sin(t * 1.3) * 0.12
	body.rotation.z = sin(t * 0.9) * 0.04
	if state == "leaving":
		global_position += Vector3(0.3, 0.8, -2.2) * delta
		if state_time > 14.0:
			visible = false
			set_process(false)
		return
	var flat := Vector2(pp.x - global_position.x, pp.z - global_position.z).length()
	if waypoint_index < waypoints.size() - 1:
		if flat < 11.0:
			var nxt := waypoints[waypoint_index + 1]
			var to := nxt - global_position
			to.y = 0.0
			if to.length() < 0.3:
				waypoint_index += 1
			else:
				global_position += to.normalized() * minf(1.9, to.length()) * delta
				_face_toward(nxt, delta, 1.0)
		else:
			_face_toward(pp, delta, 0.4)
	else:
		_face_toward(pp, delta, 0.6)
		if flat < 9.0:
			state = "leaving"
			state_time = 0.0



# =============================================================== legs and walking

## Two jointed legs from the hips down: thigh, knee, shin and a shoe.
## Called before the torso is built, so the clothes sit over the tops of the legs.
func _legs(hip_y: float, spread: float, leg_m: Material, shoe_m: Material, r := 0.06, parent: Node3D = null) -> void:
	hip_height = hip_y
	var thigh := hip_y * 0.5
	var shin := hip_y * 0.5 - r * 0.6
	leg_pivots.clear()
	for side in [-1.0, 1.0]:
		var hip := _pivot(Vector3(spread * side, hip_y, 0), parent)
		_part(sphere(r * 1.15), leg_m, Vector3.ZERO, hip)
		_part(cyl(r * 1.1, r * 0.85, thigh, 14), leg_m, Vector3(0, -thigh * 0.5, 0), hip)
		var knee := _pivot(Vector3(0, -thigh, 0), hip)
		_part(sphere(r * 0.9), leg_m, Vector3.ZERO, knee)
		_part(cyl(r * 0.85, r * 0.6, shin, 14), leg_m, Vector3(0, -shin * 0.5, 0), knee)
		var ankle := _pivot(Vector3(0, -shin, 0), knee)
		_part(sphere(r * 0.75), shoe_m, Vector3(0, 0.0, 0.03), ankle, Vector3.ZERO, Vector3(1.0, 0.75, 1.9))
		leg_pivots.append([hip, knee, ankle])


## Legs, arms and a little bob, driven by how fast the figure actually moved.
func _animate_legs(delta: float) -> void:
	var flat := Vector2(global_position.x - last_pos.x, global_position.z - last_pos.z).length()
	last_pos = global_position
	var speed := flat / maxf(delta, 0.001)
	if speed > 4.0:
		speed = 0.0   # a jump ahead while nobody looked, not a walk
	moved = lerpf(moved, speed, clampf(delta * 8.0, 0.0, 1.0))
	if leg_pivots.is_empty():
		return
	var posed := behavior in ["sit", "kneel", "float"]
	if posed:
		_pose(delta)
		return
	var amount := clampf(moved / 0.9, 0.0, 1.0)
	stride += moved * delta * TAU / (1.3 * scale_h)
	var k := clampf(delta * 10.0, 0.0, 1.0)
	for i in leg_pivots.size():
		var ph := stride + PI * i
		var hip := leg_pivots[i][0] as Node3D
		var knee := leg_pivots[i][1] as Node3D
		var ankle := leg_pivots[i][2] as Node3D
		hip.rotation.x = lerpf(hip.rotation.x, -sin(ph) * 0.42 * amount, k)
		knee.rotation.x = lerpf(knee.rotation.x, maxf(0.0, cos(ph)) * 0.75 * amount, k)
		ankle.rotation.x = lerpf(ankle.rotation.x, -knee.rotation.x * 0.4, k)
		# Standing still: a slow shift of weight from one foot to the other.
		hip.rotation.z = lerpf(hip.rotation.z, sin(t * 0.35 + home.x) * 0.025 * (1.0 - amount), k)
	if swing_arms.size() == 2 and wave_time < 0.0 and behavior != "work":
		for i in 2:
			var sh := swing_arms[i] as Node3D
			# Each arm swings with the opposite leg.
			var ph := stride + PI * (1 - i)
			sh.rotation.x = lerpf(sh.rotation.x, -sin(ph) * 0.35 * amount, k)
			sh.rotation.z = lerpf(sh.rotation.z, (0.06 if i == 1 else -0.06), k)
	if body != null and kind == "figure":
		body.position.y = absf(sin(stride)) * 0.03 * amount


## Sitting, kneeling or hanging in the air: legs and body held in shape.
func _pose(delta: float) -> void:
	var k := clampf(delta * 4.0, 0.0, 1.0)
	var hip_x := 0.0
	var knee_x := 0.0
	var drop := 0.0
	match behavior:
		"sit":
			hip_x = -PI / 2.0
			knee_x = PI / 2.0
			drop = hip_height - seat_height / scale_h
		"kneel":
			hip_x = -0.15
			knee_x = 1.6
			drop = hip_height * 0.48
		"float":
			hip_x = -0.25
			knee_x = 0.5
	for pair in leg_pivots:
		(pair[0] as Node3D).rotation.x = lerpf((pair[0] as Node3D).rotation.x, hip_x, k)
		(pair[1] as Node3D).rotation.x = lerpf((pair[1] as Node3D).rotation.x, knee_x, k)
	if body != null:
		if behavior == "float":
			body.position.y = 1.4 + sin(t * 0.5 + home.z) * 0.25
			body.rotation.z = sin(t * 0.21) * 0.08
		else:
			body.position.y = lerpf(body.position.y, -drop * scale_h, k)
	if behavior == "kneel" and swing_arms.size() == 2:
		for i in 2:
			(swing_arms[i] as Node3D).rotation.x = lerpf((swing_arms[i] as Node3D).rotation.x, -0.9, k)
			(elbows[i] as Node3D).rotation.x = lerpf((elbows[i] as Node3D).rotation.x, -1.1, k)
			(swing_arms[i] as Node3D).rotation.z = lerpf((swing_arms[i] as Node3D).rotation.z, 0.35 * (1.0 if i == 1 else -1.0), k)


## What a figure does with its time.
func _behave(delta: float) -> void:
	var pp := player.global_position
	var dist := pp.distance_to(global_position)
	# A small wave the first time you come close and they can see you.
	if not greeted and not asleep and dist < 5.0 and behavior in ["stand", "wander", "route", "work", "pace", "sit"] and not player.has_meta("toll_face"):
		greeted = true
		if swing_arms.size() == 2 and randf() < 0.75:
			wave_time = 0.0
	if wave_time >= 0.0:
		_wave(delta)
	match behavior:
		"stand":
			if dist < 7.0:
				_face_toward(pp, delta, 1.0)
			else:
				_face_toward(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) + Vector3(sin(t * 0.1), 0, 0) * 0.3, delta, 0.2)
		"wander", "pace":
			if state == "walk":
				if _step_toward(wander_target, delta):
					state = "idle"
					pause_left = randf_range(3.0, 9.0)
			else:
				pause_left -= delta
				if dist < 4.0:
					_face_toward(pp, delta, 1.2)
				if pause_left <= 0.0:
					state = "walk"
					blocked_time = 0.0
					if behavior == "pace":
						# Back and forth along a line, like someone waiting for news.
						var side := 1.0 if fmod(floor(t / 7.0), 2.0) == 0.0 else -1.0
						wander_target = home + Vector3(sin(rotation.y + PI / 2.0), 0, cos(rotation.y + PI / 2.0)) * roam * side
					else:
						var a := randf() * TAU
						wander_target = home + Vector3(cos(a), 0, sin(a)) * randf_range(roam * 0.3, roam)
		"route":
			if waypoints.is_empty():
				return
			if state == "walk":
				if _step_toward(waypoints[waypoint_index], delta):
					state = "idle"
					pause_left = randf_range(2.0, 6.0)
					waypoint_index = (waypoint_index + 1) % waypoints.size()
			else:
				pause_left -= delta
				if dist < 4.0:
					_face_toward(pp, delta, 1.2)
				if pause_left <= 0.0:
					state = "walk"
					blocked_time = 0.0
		"work":
			# Busy hands: typing, sorting, adjusting a dial. Looks up when you are close.
			if swing_arms.size() == 2 and wave_time < 0.0:
				for i in 2:
					var sh := swing_arms[i] as Node3D
					var el := elbows[i] as Node3D
					sh.rotation.x = lerpf(sh.rotation.x, -0.75 + sin(t * 5.0 + i * 2.1) * 0.08, clampf(delta * 6.0, 0.0, 1.0))
					el.rotation.x = lerpf(el.rotation.x, -0.9 + sin(t * 7.0 + i) * 0.12, clampf(delta * 6.0, 0.0, 1.0))
			if dist < 3.5:
				_face_toward(pp, delta, 0.6)
		"dance":
			rotation.y += delta * 0.4
			if body != null:
				body.rotation.z = sin(t * 1.6) * 0.08
				body.position.y = absf(sin(t * 3.2)) * 0.05
			if swing_arms.size() == 2 and wave_time < 0.0:
				(swing_arms[0] as Node3D).rotation.z = -1.2 + sin(t * 1.6) * 0.5
				(swing_arms[1] as Node3D).rotation.z = 1.2 + sin(t * 1.6 + 1.0) * 0.5
		"sit", "kneel":
			if dist < 5.0 and head_node == null:
				_face_toward(pp, delta, 0.3)


func _wave(delta: float) -> void:
	wave_time += delta
	var sh := swing_arms[1] as Node3D
	var el := elbows[1] as Node3D
	var up := clampf(minf(wave_time * 2.0, (3.0 - wave_time) * 2.0), 0.0, 1.0)
	sh.rotation.z = lerpf(0.06, 2.5, up)
	sh.rotation.x = 0.0
	el.rotation.z = sin(wave_time * 9.0) * 0.35 * up
	el.rotation.x = 0.0
	if wave_time > 3.0:
		wave_time = -1.0
		el.rotation.z = 0.0


## Take one step's worth toward a point. Returns true when there, or when the way is
## blocked for a while (the caller then picks somewhere else).
func _step_toward(target: Vector3, delta: float) -> bool:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.3:
		return true
	var pp := player.global_position
	var ahead := pp - global_position
	ahead.y = 0.0
	# You are in the way: they stop, look at you, and wait for you to pass.
	if ahead.length() < 1.4 and ahead.normalized().dot(to.normalized()) > 0.2:
		_face_toward(pp, delta, 2.0)
		blocked_time += delta * 0.3
		return blocked_time > 6.0
	_face_toward(target, delta, 3.0)
	var facing := Vector3(sin(rotation.y), 0, cos(rotation.y))
	if facing.dot(to.normalized()) < 0.8:
		return false
	if _blocked(facing):
		blocked_time += delta
		return blocked_time > 1.2
	global_position += facing * walk_speed * scale_h * delta
	_snap_to_floor()
	return false


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	if collider != null:
		q.exclude = [collider.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## A wall or a person just ahead, or no floor to step onto.
func _blocked(facing: Vector3) -> bool:
	var base := global_position
	var wall_hit := _ray(base + Vector3(0, 0.7, 0), base + Vector3(0, 0.7, 0) + facing * 0.75)
	if not wall_hit.is_empty():
		return true
	var ahead := base + facing * 0.55
	var floor_hit := _ray(ahead + Vector3(0, 0.6, 0), ahead + Vector3(0, -0.7, 0))
	return floor_hit.is_empty()


func _snap_to_floor() -> void:
	var hit := _ray(global_position + Vector3(0, 0.6, 0), global_position + Vector3(0, -1.0, 0))
	if not hit.is_empty():
		var y: float = (hit["position"] as Vector3).y
		global_position.y = lerpf(global_position.y, y, 0.5)


# ============================================================== figures from looks

## Every figure in the Everhalls that is built from a look. Each look picks a body, a
## head, a hat, colours and something to carry. Height 1.0 is about 1.8 m.
const LOOKS := {
	# Wing 2, Skye Mall
	"bronze_attendant": {"body": "suit", "main": Color(0.62, 0.42, 0.22), "trim": Color(0.85, 0.65, 0.35), "skin": Color(0.66, 0.46, 0.26), "metal": true, "head": "bust", "hat": "cap", "hat_color": Color(0.55, 0.36, 0.18), "carry": "tray"},
	"gazer": {"body": "coat", "main": Color(0.25, 0.22, 0.55), "trim": Color(0.9, 0.6, 0.85), "skin": Color(0.9, 0.78, 0.72), "head": "eyes6", "glow": Color(0.7, 0.5, 1.0), "hat": "bun", "hat_color": Color(0.15, 0.1, 0.2)},
	"neon_novice": {"body": "jumpsuit", "main": Color(0.1, 0.1, 0.14), "trim": Color(0.2, 1.0, 0.8), "skin": Color(0.85, 0.7, 0.6), "head": "face", "hat": "visor", "hat_color": Color(1.0, 0.3, 0.8), "glow": Color(0.2, 1.0, 0.8), "height": 0.92},
	"lightcrown": {"body": "robe", "main": Color(0.95, 0.92, 0.85), "trim": Color(1.0, 0.8, 0.4), "skin": Color(0.85, 0.68, 0.55), "head": "face", "hat": "rays", "hat_color": Color(1.0, 0.85, 0.4), "glow": Color(1.0, 0.85, 0.5), "height": 1.08},
	"townsperson": {"body": "suit", "main": Color(0.5, 0.5, 0.55), "head": "face", "width": 0.27},
	"traveller": {"body": "coat", "main": Color(0.55, 0.45, 0.75), "trim": Color(0.4, 0.3, 0.55), "skin": Color(0.88, 0.72, 0.62), "head": "face", "hat": "hair", "hat_color": Color(0.35, 0.22, 0.15), "carry": "case"},
	"zyra": {"body": "dress", "main": Color(0.82, 0.62, 0.95), "trim": Color(1.0, 0.85, 0.9), "skin": Color(0.9, 0.76, 0.68), "head": "face", "hat": "hair", "hat_color": Color(0.95, 0.7, 0.8), "height": 0.72, "carry": "basket"},
	"kyron": {"body": "coat", "main": Color(0.2, 0.55, 0.6), "trim": Color(0.95, 0.8, 0.5), "skin": Color(0.62, 0.45, 0.34), "head": "face", "hat": "brim", "hat_color": Color(0.15, 0.4, 0.45), "carry": "case", "build": 1.05},
	"record_clerk": {"body": "suit", "main": Color(0.85, 0.45, 0.2), "trim": Color(0.98, 0.85, 0.55), "skin": Color(0.6, 0.42, 0.3), "head": "face", "hat": "hair", "hat_color": Color(0.1, 0.07, 0.06), "build": 1.1},
	# Wing 3, Seafold
	"pearl_oracle": {"body": "robe", "main": Color(0.92, 0.9, 0.95), "trim": Color(0.75, 0.85, 1.0), "skin": Color(0.9, 0.85, 0.9), "head": "orb", "glow": Color(0.85, 0.92, 1.0), "height": 1.05},
	"bather": {"body": "swim", "main": Color(0.95, 0.5, 0.45), "trim": Color(1.0, 0.85, 0.3), "skin": Color(0.9, 0.72, 0.6), "head": "face", "hat": "cap", "hat_color": Color(1.0, 0.85, 0.3), "carry": "towel"},
	"orange_hood": {"body": "robe", "main": Color(0.98, 0.5, 0.15), "trim": Color(0.8, 0.35, 0.1), "skin": Color(0.2, 0.15, 0.12), "head": "hood", "glow": Color(1.0, 0.95, 0.85)},
	"drape": {"body": "robe", "main": Color(0.75, 0.9, 0.85), "trim": Color(0.6, 0.8, 0.75), "skin": Color(0.8, 0.9, 0.88), "head": "faceless", "hat": "veil", "hat_color": Color(0.8, 0.95, 0.9), "height": 1.12},
	"gardener": {"body": "jumpsuit", "main": Color(0.35, 0.6, 0.35), "trim": Color(0.95, 0.85, 0.4), "skin": Color(0.55, 0.38, 0.28), "head": "face", "hat": "brim", "hat_color": Color(0.9, 0.82, 0.55), "carry": "can"},
	# Wing 4, Evapopark
	"hooded_visitor": {"body": "robe", "main": Color(0.3, 0.45, 0.85), "trim": Color(0.2, 0.3, 0.6), "skin": Color(0.1, 0.1, 0.12), "head": "hood", "glow": Color(0.6, 0.85, 1.0)},
	"lifeguard": {"body": "swim", "main": Color(0.95, 0.25, 0.25), "trim": Color(1.0, 1.0, 1.0), "skin": Color(0.75, 0.55, 0.4), "head": "face", "hat": "visor", "hat_color": Color(1.0, 1.0, 1.0), "carry": "float", "glow": Color(0.2, 0.2, 0.2)},
	"snack_vendor": {"body": "suit", "main": Color(1.0, 0.7, 0.75), "trim": Color(1.0, 1.0, 1.0), "skin": Color(0.9, 0.72, 0.62), "head": "face", "hat": "cap", "hat_color": Color(1.0, 0.95, 0.95), "build": 1.15, "carry": "tray"},
	"sun_child": {"body": "swim", "main": Color(0.3, 0.75, 0.95), "trim": Color(1.0, 0.9, 0.3), "skin": Color(0.85, 0.66, 0.5), "head": "face", "hat": "hair", "hat_color": Color(0.95, 0.8, 0.45), "height": 0.66, "carry": "float"},
	"ghoulith": {"body": "robe", "main": Color(0.55, 0.52, 0.5), "trim": Color(0.4, 0.38, 0.36), "skin": Color(0.6, 0.58, 0.55), "head": "bust", "metal": false, "height": 1.6, "glow": Color(1.0, 0.75, 0.4), "width": 0.55},
	# Wing 5, Meridian Conclave
	"stack": {"body": "suit", "main": Color(0.4, 0.42, 0.48), "trim": Color(0.9, 0.9, 0.85), "skin": Color(0.85, 0.75, 0.68), "head": "tv", "glow": Color(0.5, 0.9, 0.7), "carry": "papers"},
	"reader": {"body": "coat", "main": Color(0.75, 0.6, 0.35), "trim": Color(0.55, 0.4, 0.2), "skin": Color(0.88, 0.75, 0.66), "head": "face", "hat": "hair", "hat_color": Color(0.85, 0.85, 0.82), "carry": "book"},
	"receptionist": {"body": "dress", "main": Color(0.3, 0.65, 0.6), "trim": Color(0.95, 0.9, 0.7), "skin": Color(0.62, 0.44, 0.34), "head": "face", "hat": "beehive", "hat_color": Color(0.25, 0.14, 0.1)},
	"typist": {"body": "dress", "main": Color(0.9, 0.55, 0.3), "trim": Color(0.98, 0.9, 0.78), "skin": Color(0.9, 0.76, 0.66), "head": "face", "hat": "bun", "hat_color": Color(0.4, 0.25, 0.15)},
	"vexel": {"body": "jumpsuit", "main": Color(0.18, 0.16, 0.24), "trim": Color(1.0, 0.55, 0.2), "skin": Color(0.78, 0.6, 0.48), "head": "face", "hat": "headset", "hat_color": Color(0.1, 0.1, 0.12), "glow": Color(1.0, 0.6, 0.3)},
	"tiled_idol": {"body": "robe", "main": Color(0.3, 0.6, 0.8), "trim": Color(0.95, 0.8, 0.3), "skin": Color(0.85, 0.85, 0.8), "head": "mask", "hat": "crown", "hat_color": Color(0.95, 0.8, 0.3), "height": 1.25, "metal": false},
	# Wing 6, Drapevine Mires
	"elder": {"body": "robe", "main": Color(0.6, 0.35, 0.7), "trim": Color(0.95, 0.85, 0.6), "skin": Color(0.82, 0.66, 0.58), "head": "face", "hat": "hair", "hat_color": Color(0.95, 0.95, 0.95), "carry": "staff", "height": 0.95},
	"sleeper": {"body": "jumpsuit", "main": Color(0.6, 0.7, 0.95), "trim": Color(0.95, 0.95, 1.0), "skin": Color(0.88, 0.76, 0.7), "head": "face", "hat": "hair", "hat_color": Color(0.55, 0.35, 0.2)},
	"pod_child": {"body": "jumpsuit", "main": Color(1.0, 0.6, 0.75), "trim": Color(1.0, 0.95, 0.6), "skin": Color(0.7, 0.5, 0.38), "head": "face", "hat": "hair", "hat_color": Color(0.12, 0.08, 0.06), "height": 0.62},
	"launderer": {"body": "dress", "main": Color(0.55, 0.8, 0.95), "trim": Color(1.0, 1.0, 1.0), "skin": Color(0.88, 0.74, 0.64), "head": "face", "hat": "cap", "hat_color": Color(1.0, 1.0, 1.0), "carry": "basket"},
	# Wing 7, Suburbia
	"screen_host": {"body": "suit", "main": Color(0.95, 0.85, 0.7), "trim": Color(0.8, 0.3, 0.3), "skin": Color(0.88, 0.72, 0.62), "head": "tv", "glow": Color(0.95, 0.75, 0.55), "build": 1.05},
	"caretaker": {"body": "coat", "main": Color(0.35, 0.4, 0.3), "trim": Color(0.6, 0.55, 0.35), "skin": Color(0.6, 0.45, 0.35), "head": "face", "hat": "brim", "hat_color": Color(0.3, 0.26, 0.2), "carry": "mop"},
	"neighbour": {"body": "coat", "main": Color(0.85, 0.5, 0.55), "trim": Color(0.95, 0.85, 0.75), "skin": Color(0.9, 0.78, 0.7), "head": "face", "hat": "hair", "hat_color": Color(0.6, 0.35, 0.18), "carry": "umbrella"},
	"lamplighter_kid": {"body": "jumpsuit", "main": Color(0.95, 0.75, 0.3), "trim": Color(0.6, 0.3, 0.2), "skin": Color(0.55, 0.38, 0.28), "head": "face", "hat": "cap", "hat_color": Color(0.7, 0.2, 0.2), "height": 0.7, "carry": "lamp"},
	# Wing 8, Thundertop
	"cave_seer": {"body": "robe", "main": Color(0.35, 0.2, 0.55), "trim": Color(0.75, 0.55, 1.0), "skin": Color(0.6, 0.55, 0.75), "head": "eyes6", "glow": Color(0.85, 0.6, 1.0), "hat": "veil", "hat_color": Color(0.3, 0.15, 0.45)},
	"pilgrim": {"body": "robe", "main": Color(0.95, 0.75, 0.82), "trim": Color(0.8, 0.5, 0.6), "skin": Color(0.88, 0.72, 0.65), "head": "hood", "glow": Color(1.0, 0.6, 0.75), "carry": "staff"},
	"keeper": {"body": "robe", "main": Color(0.15, 0.13, 0.2), "trim": Color(0.85, 0.75, 0.4), "skin": Color(0.75, 0.7, 0.65), "head": "mask", "hat": "cone", "hat_color": Color(0.85, 0.75, 0.4), "carry": "lamp", "height": 1.1},
	"owl_warden": {"body": "coat", "main": Color(0.5, 0.38, 0.28), "trim": Color(0.85, 0.75, 0.55), "skin": Color(0.6, 0.48, 0.36), "head": "owl", "glow": Color(1.0, 0.8, 0.3), "height": 1.05, "build": 1.2},
	"starhead": {"body": "jumpsuit", "main": Color(0.12, 0.12, 0.25), "trim": Color(0.8, 0.8, 1.0), "skin": Color(0.3, 0.3, 0.5), "head": "star", "glow": Color(1.0, 0.95, 0.75)},
	"orbit_eyes": {"body": "robe", "main": Color(0.2, 0.3, 0.55), "trim": Color(0.55, 0.85, 1.0), "skin": Color(0.6, 0.7, 0.85), "head": "orbit", "glow": Color(0.55, 0.85, 1.0)},
	"star_hermit": {"body": "robe", "main": Color(0.4, 0.35, 0.3), "trim": Color(0.9, 0.85, 0.6), "skin": Color(0.78, 0.65, 0.55), "head": "face", "hat": "cone", "hat_color": Color(0.2, 0.2, 0.45), "carry": "staff", "height": 0.9},
	"hollowist": {"body": "robe", "main": Color(0.2, 0.14, 0.42), "trim": Color(0.45, 0.35, 0.95), "skin": Color(0.7, 0.66, 0.82), "head": "face", "hat": "cone", "hat_color": Color(0.16, 0.1, 0.32), "glow": Color(0.45, 0.4, 1.0), "third_eye": true, "carry": "staff", "height": 1.08},
	"beacon": {"body": "robe", "main": Color(0.95, 0.95, 1.0), "trim": Color(1.0, 0.85, 0.4), "skin": Color(0.95, 0.9, 0.8), "head": "lamp", "glow": Color(1.0, 0.9, 0.6), "height": 1.2},
	# Wing 9, the Everhalls
	"sunray_guard": {"body": "suit", "main": Color(0.95, 0.55, 0.2), "trim": Color(1.0, 0.9, 0.5), "skin": Color(0.7, 0.5, 0.35), "head": "mask", "hat": "rays", "hat_color": Color(1.0, 0.75, 0.3), "glow": Color(1.0, 0.8, 0.4), "height": 1.1},
	"crown": {"body": "robe", "main": Color(0.85, 0.2, 0.3), "trim": Color(1.0, 0.85, 0.35), "skin": Color(0.88, 0.72, 0.62), "head": "face", "hat": "crown", "hat_color": Color(1.0, 0.82, 0.3), "height": 1.05},
	"teacher": {"body": "dress", "main": Color(0.4, 0.55, 0.75), "trim": Color(0.95, 0.95, 0.9), "skin": Color(0.9, 0.78, 0.7), "head": "face", "hat": "beehive", "hat_color": Color(0.75, 0.55, 0.3), "carry": "book"},
	"climber": {"body": "jumpsuit", "main": Color(0.95, 0.85, 0.3), "trim": Color(0.3, 0.3, 0.35), "skin": Color(0.66, 0.48, 0.36), "head": "face", "hat": "helmet", "hat_color": Color(0.95, 0.95, 0.95)},
	"broadcaster": {"body": "suit", "main": Color(0.22, 0.2, 0.3), "trim": Color(1.0, 0.4, 0.3), "skin": Color(0.88, 0.75, 0.66), "head": "face", "hat": "headset", "hat_color": Color(0.1, 0.1, 0.12), "build": 1.05},
	"orange_robe": {"body": "robe", "main": Color(0.98, 0.52, 0.16), "trim": Color(0.85, 0.36, 0.1), "skin": Color(0.2, 0.15, 0.12), "head": "hood", "glow": Color(1.0, 0.95, 0.85), "height": 1.08},
	"lilac_traveller": {"body": "robe", "main": Color(0.75, 0.62, 0.92), "trim": Color(0.6, 0.48, 0.8), "skin": Color(0.88, 0.74, 0.66), "head": "hood", "glow": Color(0.9, 0.85, 1.0)},
	"toll_keeper": {"body": "robe", "main": Color(0.98, 0.55, 0.2), "trim": Color(0.55, 0.3, 0.75), "skin": Color(0.95, 0.9, 0.85), "head": "mask", "hat": "brim", "hat_color": Color(1.0, 0.56, 0.22), "carry": "lamp", "height": 1.05},
}


func _build_figure() -> void:
	if look.is_empty():
		look = LOOKS.get(look_name, LOOKS["traveller"])
	scale_h = float(look.get("height", 1.0))
	var build_w := float(look.get("build", 1.0))
	var main_c: Color = look.get("main", Color(0.5, 0.5, 0.6))
	var trim_c: Color = look.get("trim", main_c.darkened(0.3))
	var skin_c: Color = look.get("skin", Color(0.85, 0.7, 0.6))
	var glow_c: Color = look.get("glow", Color(1.0, 0.9, 0.7))
	var metal := bool(look.get("metal", false))
	var main_m: Material = mat(main_c, 0.35, Color.BLACK, 0.0, 0.85) if metal else cloth(main_c, 0.85, 0.45)
	var trim_m: Material = mat(trim_c, 0.3, Color.BLACK, 0.0, 0.85) if metal else cloth(trim_c, 0.8, 0.4)
	var skin_m: Material = mat(skin_c, 0.35, Color.BLACK, 0.0, 0.85) if metal else glazed(skin_c, 0.5)
	var shoe_c: Color = look.get("shoes", trim_c.darkened(0.5))
	var legs_c: Color = look.get("legs", main_c.darkened(0.45))
	var hat_c: Color = look.get("hat_color", trim_c)
	var shoe_m := glazed(shoe_c, 0.3)
	var leg_m: Material = skin_m
	var kind_body: String = look.get("body", "suit")
	if kind_body in ["suit", "jumpsuit", "coat"]:
		leg_m = main_m if kind_body != "coat" else cloth(legs_c, 0.9, 0.3)
	body.scale = Vector3(scale_h * build_w, scale_h, scale_h * build_w)
	_legs(0.92, 0.095, leg_m, shoe_m, 0.06)
	torso = _pivot(Vector3.ZERO)
	# The trunk and the clothes over it.
	match kind_body:
		"robe":
			_part(lathe(pts([0.34, 0.06, 0.32, 0.12, 0.27, 0.55, 0.21, 0.95, 0.19, 1.1, 0.21, 1.28, 0.23, 1.38, 0.18, 1.46, 0.07, 1.51]), 40, 8, 0.06), main_m, Vector3.ZERO, torso)
			_part(lathe(pts([0.195, 1.02, 0.205, 1.06, 0.195, 1.1]), 32), trim_m, Vector3.ZERO, torso)
		"coat":
			_part(lathe(pts([0.28, 0.52, 0.27, 0.58, 0.22, 0.9, 0.19, 1.05, 0.21, 1.28, 0.23, 1.38, 0.18, 1.46, 0.07, 1.51]), 36, 6, 0.04), main_m, Vector3.ZERO, torso)
			for i in 3:
				_part(sphere(0.016), trim_m, Vector3(0, 1.05 + i * 0.11, 0.205 - i * 0.004), torso)
		"dress":
			_part(lathe(pts([0.3, 0.55, 0.29, 0.6, 0.22, 0.85, 0.17, 1.0, 0.2, 1.26, 0.22, 1.38, 0.17, 1.46, 0.07, 1.51]), 36, 7, 0.05), main_m, Vector3.ZERO, torso)
			_part(lathe(pts([0.175, 0.98, 0.18, 1.0, 0.175, 1.03]), 32), trim_m, Vector3.ZERO, torso)
		"swim":
			_part(lathe(pts([0.16, 0.88, 0.18, 0.95, 0.17, 1.05, 0.19, 1.25, 0.21, 1.37, 0.17, 1.46, 0.07, 1.51]), 32), skin_m, Vector3.ZERO, torso)
			_part(lathe(pts([0.165, 0.86, 0.185, 0.95, 0.175, 1.05, 0.195, 1.24, 0.2, 1.32]), 32), main_m, Vector3.ZERO, torso, Vector3.ZERO, Vector3(1.03, 1.0, 1.03))
		_:
			# suit and jumpsuit: a fitted top with a belt.
			_part(lathe(pts([0.16, 0.86, 0.185, 0.95, 0.17, 1.05, 0.2, 1.26, 0.22, 1.38, 0.17, 1.46, 0.07, 1.51]), 32), main_m, Vector3.ZERO, torso)
			_part(lathe(pts([0.172, 0.97, 0.178, 1.0, 0.172, 1.03]), 32), trim_m, Vector3.ZERO, torso)
			if kind_body == "suit":
				_part(box_mesh(Vector3(0.07, 0.26, 0.02)), trim_m, Vector3(0, 1.3, 0.19), torso, Vector3(-0.12, 0, 0))
	if bool(look.get("cape", false)):
		_part(lathe(pts([0.36, 0.35, 0.3, 0.8, 0.25, 1.25, 0.2, 1.45]), 32, 6, 0.06, PI), main_m, Vector3(0, 0, -0.02), torso, Vector3(0, PI, 0))
	var sleeve := main_m if kind_body != "swim" else skin_m
	var left := _arm(Vector3(-0.23, 1.42, 0.0), sleeve, skin_m, 0.3, 0.27, 0.045, 1.15 if kind_body == "robe" else 1.0, torso)
	var right := _arm(Vector3(0.23, 1.42, 0.0), sleeve, skin_m, 0.3, 0.27, 0.045, 1.15 if kind_body == "robe" else 1.0, torso)
	swing_arms = [left[0], right[0]]
	elbows = [left[1], right[1]]
	arm_pivot = right[0]
	elbow_pivot = right[1]
	(left[0] as Node3D).rotation.z = -0.06
	(right[0] as Node3D).rotation.z = 0.06
	_carry(str(look.get("carry", "")), left[1] as Node3D, right[1] as Node3D, trim_m, glow_c)
	head_node = _pivot(Vector3(0, 1.5, 0), torso)
	_part(cyl(0.045, 0.055, 0.12, 14), skin_m, Vector3(0, 0.05, 0), head_node)
	_head(str(look.get("head", "face")), skin_m, main_m, trim_m, glow_c)
	_hat(str(look.get("hat", "")), hat_c, glow_c)
	if look.get("third_eye", false):
		# The Hollowist's third eye: a lid of glow open on the brow.
		var eye_m := mat(glow_c * 0.3, 0.2, glow_c, 4.0)
		_part(sphere(0.022), glazed(Color(0.98, 0.97, 0.95), 0.1), Vector3(0, 0.3, 0.098), head_node, Vector3.ZERO, Vector3(0.8, 1.3, 0.5))
		eyes.append(_part(sphere(0.012), eye_m, Vector3(0, 0.3, 0.11), head_node, Vector3.ZERO, Vector3(1.0, 1.3, 0.5)))


func _head(kind_head: String, skin_m: Material, main_m: Material, trim_m: Material, glow_c: Color) -> void:
	var white := glazed(Color(0.98, 0.97, 0.95), 0.1)
	var dark := glazed(Color(0.03, 0.02, 0.04), 0.05)
	var glow_m := mat(glow_c * 0.3, 0.3, glow_c, 3.0)
	var c := Vector3(0, 0.22, 0.01)
	match kind_head:
		"face", "eyes6":
			_part(sphere(0.105), skin_m, c, head_node, Vector3.ZERO, Vector3(0.88, 1.12, 0.95))
			_part(sphere(0.025), skin_m, c + Vector3(0, -0.01, 0.095), head_node, Vector3(0.3, 0, 0), Vector3(0.6, 1.1, 0.8))
			_part(capsule(0.01, 0.05), glazed(skin_c_of(skin_m).darkened(0.35), 0.3), c + Vector3(0, -0.055, 0.09), head_node, Vector3(0, 0, PI / 2.0), Vector3(1.0, 1.0, 0.6))
			var rows := 3 if kind_head == "eyes6" else 1
			for row in rows:
				for side in [-1.0, 1.0]:
					var e := c + Vector3(0.038 * side, 0.03 + row * 0.04 - (rows - 1) * 0.02, 0.08 - row * 0.008)
					_part(sphere(0.02), white, e, head_node, Vector3.ZERO, Vector3(1.2, 0.9, 0.6))
					var pupil_m: Material = glow_m if kind_head == "eyes6" else dark
					eyes.append(_part(sphere(0.01), pupil_m, e + Vector3(0, 0, 0.014), head_node))
		"bust":
			# A smooth, calm statue head with closed eyes and a glow behind the lids.
			_part(sphere(0.11), skin_m, c, head_node, Vector3.ZERO, Vector3(0.88, 1.15, 0.95))
			_part(sphere(0.028), skin_m, c + Vector3(0, -0.01, 0.1), head_node, Vector3(0.3, 0, 0), Vector3(0.6, 1.2, 0.8))
			for side in [-1.0, 1.0]:
				eyes.append(_part(capsule(0.008, 0.04), glow_m, c + Vector3(0.04 * side, 0.03, 0.095), head_node, Vector3(0, 0, PI / 2.0)))
		"hood":
			_part(lathe(pts([0.2, 0.0, 0.19, 0.08, 0.17, 0.2, 0.13, 0.32, 0.08, 0.44, 0.02, 0.54, 0.0, 0.58]), 32, 4, 0.04, TAU * 0.8), main_m, Vector3(0, 0, -0.01), head_node, Vector3(0.05, PI, 0))
			_part(sphere(0.14), mat(Color(0.01, 0.01, 0.015), 1.0), Vector3(0, 0.2, 0.0), head_node, Vector3.ZERO, Vector3(0.9, 1.05, 0.8))
			_part(cyl(0.075, 0.075, 0.012, 28), glow_m, Vector3(0, 0.2, 0.11), head_node, Vector3(PI / 2.0, 0, 0))
			eyes.append(_part(sphere(0.014), mat(glow_c.lightened(0.4), 0.2, glow_c.lightened(0.5), 5.0), Vector3(0, 0.2, 0.12), head_node))
		"orb":
			_part(sphere(0.15), glow_m, c + Vector3(0, 0.03, 0), head_node)
			var l := OmniLight3D.new()
			l.light_color = glow_c
			l.light_energy = 0.8
			l.omni_range = 4.0
			l.position = c
			head_node.add_child(l)
		"star":
			var star := _pivot(c + Vector3(0, 0.03, 0), head_node)
			_part(sphere(0.07), glow_m, Vector3.ZERO, star)
			for i in 5:
				var a := TAU * i / 5.0
				_part(cyl(0.0, 0.045, 0.14, 8), glow_m, Vector3(sin(a) * 0.1, cos(a) * 0.1, 0), star, Vector3(0, 0, -a))
			spin_node = star
		"tv":
			_part(box_mesh(Vector3(0.3, 0.24, 0.24)), glazed(Color(0.85, 0.78, 0.65), 0.3), c + Vector3(0, 0.02, 0), head_node)
			eyes.append(_part(box_mesh(Vector3(0.24, 0.17, 0.01)), glow_m, c + Vector3(0, 0.02, 0.122), head_node))
			for side in [-1.0, 1.0]:
				_part(cyl(0.004, 0.004, 0.2, 6), dark, c + Vector3(0.06 * side, 0.22, 0), head_node, Vector3(0, 0, -0.4 * side))
		"mask":
			_part(sphere(0.11), white, c, head_node, Vector3.ZERO, Vector3(0.85, 1.2, 0.95))
			for side in [-1.0, 1.0]:
				eyes.append(_part(sphere(0.018), dark, c + Vector3(0.04 * side, 0.03, 0.1), head_node, Vector3.ZERO, Vector3(1.5, 0.6, 0.5)))
			_part(capsule(0.006, 0.04), trim_m, c + Vector3(0, -0.05, 0.1), head_node, Vector3(0, 0, PI / 2.0))
		"owl":
			_part(sphere(0.15), main_m, c + Vector3(0, 0.02, 0), head_node, Vector3.ZERO, Vector3(1.1, 0.95, 0.95))
			for side in [-1.0, 1.0]:
				_part(cyl(0.055, 0.055, 0.02, 24), white, c + Vector3(0.06 * side, 0.04, 0.13), head_node, Vector3(PI / 2.0, 0, 0))
				eyes.append(_part(sphere(0.03), glow_m, c + Vector3(0.06 * side, 0.04, 0.145), head_node))
				_part(cyl(0.0, 0.035, 0.1, 8), main_m, c + Vector3(0.1 * side, 0.17, 0), head_node, Vector3(0, 0, -0.35 * side))
			_part(cyl(0.0, 0.02, 0.05, 8), trim_m, c + Vector3(0, -0.01, 0.15), head_node, Vector3(PI, 0, 0))
		"orbit":
			_part(sphere(0.1), skin_m, c, head_node)
			var ring := _pivot(c, head_node)
			for i in 4:
				var a := TAU * i / 4.0
				eyes.append(_part(sphere(0.03), glow_m, Vector3(cos(a) * 0.2, 0, sin(a) * 0.2), ring))
			spin_node = ring
		"lamp":
			_part(cyl(0.12, 0.09, 0.05, 20), trim_m, c + Vector3(0, -0.08, 0), head_node)
			_part(sphere(0.13), glow_m, c + Vector3(0, 0.06, 0), head_node, Vector3.ZERO, Vector3(1.0, 1.3, 1.0))
			_part(cyl(0.02, 0.1, 0.06, 20), trim_m, c + Vector3(0, 0.24, 0), head_node)
			var ll := OmniLight3D.new()
			ll.light_color = glow_c
			ll.light_energy = 1.0
			ll.omni_range = 5.0
			ll.position = c + Vector3(0, 0.06, 0)
			head_node.add_child(ll)
		_:
			# faceless: a smooth head with nothing on the front of it.
			_part(sphere(0.105), skin_m, c, head_node, Vector3.ZERO, Vector3(0.88, 1.15, 0.95))


func skin_c_of(m: Material) -> Color:
	if m is StandardMaterial3D:
		return (m as StandardMaterial3D).albedo_color
	return Color(0.8, 0.6, 0.55)


func _hat(kind_hat: String, col: Color, glow_c: Color) -> void:
	var m := glazed(col, 0.4)
	var c := Vector3(0, 0.22, 0.01)
	match kind_hat:
		"brim":
			_part(lathe(pts([0.3, 0.0, 0.3, 0.02, 0.15, 0.04, 0.12, 0.14, 0.0, 0.15]), 40), m, c + Vector3(0, 0.07, 0), head_node, Vector3(-0.1, 0, 0))
		"cap":
			_part(sphere(0.115), m, c + Vector3(0, 0.04, -0.005), head_node, Vector3(-0.15, 0, 0), Vector3(1.0, 0.65, 1.05))
		"visor":
			_part(TorusMesh.new(), m, c + Vector3(0, 0.07, 0), head_node, Vector3.ZERO, Vector3(0.12, 0.12, 0.12))
			_part(cyl(0.11, 0.11, 0.01, 24), m, c + Vector3(0, 0.07, 0.1), head_node, Vector3(0.2, 0, 0), Vector3(1.0, 1.0, 0.6))
		"halo":
			_part(TorusMesh.new(), mat(glow_c * 0.3, 0.3, glow_c, 3.0), c + Vector3(0, 0.2, 0), head_node, Vector3.ZERO, Vector3(0.12, 0.12, 0.12))
		"rays":
			var rays_m := mat(col * 0.5, 0.3, col, 1.5)
			for i in 9:
				var a := -1.2 + 2.4 * i / 8.0
				_part(cyl(0.0, 0.025, 0.24, 6), rays_m, c + Vector3(sin(a) * 0.17, 0.08 + cos(a) * 0.17, -0.04), head_node, Vector3(0, 0, -a))
		"crown":
			_part(cyl(0.1, 0.09, 0.08, 24), m, c + Vector3(0, 0.11, 0), head_node)
			for i in 6:
				var a := TAU * i / 6.0
				_part(cyl(0.0, 0.02, 0.07, 6), m, c + Vector3(sin(a) * 0.09, 0.18, cos(a) * 0.09), head_node)
		"cone":
			_part(cyl(0.0, 0.13, 0.38, 24), m, c + Vector3(0, 0.25, 0), head_node, Vector3(-0.08, 0, 0))
		"beehive":
			_part(sphere(0.12), m, c + Vector3(0, 0.1, -0.02), head_node, Vector3.ZERO, Vector3(1.0, 1.45, 1.0))
		"bun":
			_part(sphere(0.108), m, c + Vector3(0, 0.025, -0.01), head_node, Vector3.ZERO, Vector3(0.95, 1.0, 0.98))
			_part(sphere(0.055), m, c + Vector3(0, 0.1, -0.08), head_node)
		"hair":
			_part(sphere(0.112), m, c + Vector3(0, 0.025, -0.012), head_node, Vector3.ZERO, Vector3(0.95, 1.08, 1.0))
		"veil":
			_part(lathe(pts([0.17, -0.25, 0.15, 0.0, 0.13, 0.15, 0.06, 0.25, 0.0, 0.27]), 32, 6, 0.05), cloth(col, 0.9, 0.6), c + Vector3(0, 0.05, -0.01), head_node)
		"helmet":
			_part(sphere(0.125), m, c + Vector3(0, 0.03, 0), head_node, Vector3.ZERO, Vector3(1.0, 0.85, 1.05))
			_part(sphere(0.03), mat(Color(1, 1, 0.8), 0.2, Color(1, 1, 0.8), 3.0), c + Vector3(0, 0.1, 0.11), head_node)
		"headset":
			var band := TorusMesh.new()
			band.inner_radius = 0.11
			band.outer_radius = 0.125
			_part(band, m, c + Vector3(0, 0.02, 0), head_node, Vector3(0, 0, PI / 2.0))
			for side in [-1.0, 1.0]:
				_part(cyl(0.04, 0.04, 0.03, 16), m, c + Vector3(0.115 * side, 0, 0), head_node, Vector3(0, 0, PI / 2.0))
			_part(cyl(0.005, 0.005, 0.14, 6), m, c + Vector3(0.1, -0.07, 0.07), head_node, Vector3(1.2, 0, 0))


## Something held in the hands.
func _carry(what: String, left_elbow: Node3D, right_elbow: Node3D, trim_m: Material, glow_c: Color) -> void:
	if what == "":
		return
	var hand := Vector3(0, -0.3, 0.02)
	match what:
		"tray":
			right_elbow.rotation.x = -1.4
			_part(cyl(0.18, 0.18, 0.015, 24), trim_m, hand + Vector3(0, 0, 0.05), right_elbow, Vector3(PI / 2.0, 0, 0))
			_part(cyl(0.03, 0.025, 0.08, 10), glazed(Color(1.0, 0.9, 0.8), 0.1), hand + Vector3(0.05, 0.0, 0.1), right_elbow, Vector3(PI / 2.0, 0, 0))
		"lamp", "float":
			var col := glow_c if what == "lamp" else Color(1.0, 0.5, 0.4)
			var m: Material = mat(col * 0.3, 0.3, col, 2.5) if what == "lamp" else glazed(col, 0.3)
			if what == "lamp":
				_part(cyl(0.005, 0.005, 0.2, 6), trim_m, hand + Vector3(0, -0.08, 0), right_elbow)
				_part(sphere(0.07), m, hand + Vector3(0, -0.22, 0), right_elbow)
				var l := OmniLight3D.new()
				l.light_color = col
				l.light_energy = 1.0
				l.omni_range = 5.0
				l.position = hand + Vector3(0, -0.22, 0)
				right_elbow.add_child(l)
			else:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.1
				ring.outer_radius = 0.2
				_part(ring, m, hand + Vector3(0.05, -0.05, 0), left_elbow, Vector3(0, 0, PI / 2.0))
		"book", "papers", "clipboard":
			right_elbow.rotation.x = -1.1
			_part(box_mesh(Vector3(0.16, 0.22, 0.03)), glazed(Color(0.85, 0.3, 0.25) if what == "book" else Color(0.97, 0.96, 0.9), 0.5), hand + Vector3(0, 0.02, 0.06), right_elbow, Vector3(0.4, 0, 0))
		"case":
			_part(box_mesh(Vector3(0.36, 0.26, 0.1)), glazed(Color(0.55, 0.32, 0.2), 0.4), hand + Vector3(0, -0.17, 0), left_elbow)
		"staff", "mop", "umbrella":
			var pole := _pivot(hand, right_elbow, Vector3(1.4, 0, 0))
			_part(cyl(0.015, 0.015, 1.6, 8), trim_m, Vector3(0, 0.3, 0), pole)
			if what == "staff":
				_part(sphere(0.05), mat(glow_c * 0.3, 0.3, glow_c, 2.5), Vector3(0, 1.12, 0), pole)
			elif what == "mop":
				_part(cyl(0.1, 0.08, 0.12, 12), cloth(Color(0.9, 0.88, 0.8)), Vector3(0, -0.5, 0), pole)
			else:
				_part(cyl(0.0, 0.5, 0.22, 16), cloth(Color(0.3, 0.3, 0.6)), Vector3(0, 1.15, 0), pole)
		"towel", "basket":
			left_elbow.rotation.x = -1.3
			var col2 := Color(1.0, 0.95, 0.85) if what == "towel" else Color(0.75, 0.6, 0.35)
			_part(box_mesh(Vector3(0.3, 0.12, 0.2)), cloth(col2), hand + Vector3(0, 0, 0.1), left_elbow)
		"can":
			_part(cyl(0.07, 0.08, 0.16, 12), glazed(Color(0.4, 0.6, 0.75), 0.3), hand + Vector3(0, -0.1, 0), right_elbow)


static func box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
