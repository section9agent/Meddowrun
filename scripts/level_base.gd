extends Node3D
## Shared building blocks for every level: materials, boxes you can bump into, arch walls,
## lights, triggers, things to use, figures, signs, floor sounds, glows and the way out.
## Each level script extends this and builds its rooms in _ready().

const NPC := preload("res://scripts/npc.gd")
const Synth := preload("res://scripts/synth.gd")

var main: Node = null
var player: CharacterBody3D = null
var music: Node = null
var sfx: Node = null
var voice: Node = null

var t := 0.0
var checkpoint := Vector3(0, 0.05, 2.5)
var checkpoint_yaw := 0.0
var rng := RandomNumberGenerator.new()
## Phones and tablets get a lighter build: no fog volumes, CPU snow, smaller far scenery.
var on_phone := OS.has_feature("mobile")

## Set by each level: where you start, which way you face, and its name.
var start_pos := Vector3(0, 0.05, 2.5)
var start_yaw := 0.0
var level_index := 1
var level_title := ""
## What each zone's floor is made of and how its room echoes: [surface, room size, echo].
var zone_floors := {}
## Zones move the checkpoint to their start (Level 1 walks straight down -z).
var auto_checkpoints := true
var exit_started := false
## Said over the speakers a moment after you arrive, and the zone you arrive in.
var intro_line := ""
var start_zone := ""
## Below this height you have fallen out of the world and go back to the last checkpoint.
var kill_y := -12.0
var zone_enter := {}
var seed_node: Node3D = null
var lurkers: Array = []


## Called by main when you start playing in this wing (from the title or a threshold).
func on_begin() -> void:
	var look: Dictionary = WING_LOOK.get(level_index, {})
	if not look.is_empty() and main.has_method("set_grade"):
		main.call("set_grade", look["shadow"], look["high"], look["sat"])
	current_area = start_zone
	# Start in whichever area box holds the start point (the smallest one), so its own
	# fog, floor sound and line apply; fall back to the last box with the start zone's name.
	var here := _area_at(start_pos + Vector3(0, 0.5, 0))
	if not here.is_empty():
		current_box = here
		current_area = here[0]
		(here[2] as Callable).call()
	elif zone_enter.has(start_zone):
		(zone_enter[start_zone] as Callable).call()
	if intro_line != "":
		var rest := emerge_rest(intro_line)
		if rest == "":
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				if is_inside_tree():
					main.call("announce", intro_line))
		else:
			# The ceiling calls "Emerge.", you answer "Unfold.", and it goes on.
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				if is_inside_tree():
					main.call("announce", "Emerge.", 3.0))
			get_tree().create_timer(7.0).timeout.connect(func() -> void:
				if is_inside_tree():
					answer_unfold())
			if rest != "-":
				get_tree().create_timer(10.0).timeout.connect(func() -> void:
					if is_inside_tree():
						main.call("announce", rest))


func _process(delta: float) -> void:
	t += delta
	if player == null:
		return
	# If you ever fall off something, you are simply back where you were.
	if player.global_position.y < kill_y:
		player.velocity = Vector3.ZERO
		player.global_position = checkpoint
		player.call("set_look", checkpoint_yaw)
	_poll_areas(delta)
	_poll_belts()
	_poll_lurkers(delta)
	_tick(delta)


## Each wing's own per-frame business.
func _tick(_delta: float) -> void:
	pass


## Called by main as you pass the threshold, before the fade (a ride can start here).
func on_leave() -> void:
	pass



func mat(color: Color, rough := 0.7, emit := Color.BLACK, energy := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = fold_grade(color)
	m.roughness = rough
	m.metallic = metal
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	# Solid surfaces get a soft mottle and fine bumps, laid on from the world (so it
	# never stretches), so nothing reads as flat plastic. Lights and glass stay smooth.
	if color.a >= 0.999 and energy < 0.5:
		_add_grain(m)
	return m


static var _grain_tex: NoiseTexture2D = null
static var _grain_nrm: NoiseTexture2D = null

## Two small noise pictures, made once: one mottles the colour a little, the other
## makes fine bumps for the light to catch.
static func _make_grain() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 5
	n.seed = 7
	_grain_tex = NoiseTexture2D.new()
	_grain_tex.width = 256
	_grain_tex.height = 256
	_grain_tex.seamless = true
	_grain_tex.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.8, 0.79, 0.78))
	g.set_color(1, Color(1.0, 1.0, 1.0))
	_grain_tex.color_ramp = g
	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n2.frequency = 0.05
	n2.fractal_octaves = 3
	n2.seed = 11
	_grain_nrm = NoiseTexture2D.new()
	_grain_nrm.width = 256
	_grain_nrm.height = 256
	_grain_nrm.seamless = true
	_grain_nrm.as_normal_map = true
	_grain_nrm.bump_strength = 6.0
	_grain_nrm.noise = n2


func _add_grain(m: StandardMaterial3D) -> void:
	if _grain_tex == null:
		_make_grain()
	m.albedo_texture = _grain_tex
	m.normal_enabled = true
	m.normal_texture = _grain_nrm
	m.normal_scale = 0.45
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)


func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	# Mostly light, very little surface: a dark body with strong emission.
	return mat(color * 0.25, 0.4, color, energy)


func wps(points: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in points:
		out.append(p)
	return out


## A floor or wall surface from shaders/surface.gdshader. Patterns: plaster, terrazzo, tile,
## carpet, stone, checker, ground, snow, wood, metal. size is one tile or board in metres.
const PATTERNS := {"plaster": 0, "terrazzo": 1, "tile": 2, "carpet": 3, "stone": 4,
	"checker": 5, "ground": 6, "snow": 7, "wood": 8, "metal": 9,
	"linoleum": 10, "parquet": 11, "hex": 12, "concrete": 13, "cork": 14}
var surface_shader: Shader = null

## Hard floors asked for as "terrazzo" take turns between these, room by room, so
## the floors change as you go. Carpets take turns between four weaves.
const FLOOR_TURNS := ["terrazzo", "linoleum", "hex", "parquet", "concrete", "terrazzo", "cork", "linoleum", "hex"]
var _floor_turn := -1

func surf(pattern: String, base: Color, accent := Color(0.3, 0.25, 0.3), grout := Color(0.75, 0.72, 0.7), size := 1.0, rough := 0.6, bump := 0.5, extra := {}) -> ShaderMaterial:
	if surface_shader == null:
		surface_shader = load("res://shaders/surface.gdshader")
	var style := 0
	if pattern == "terrazzo" or pattern == "carpet":
		if _floor_turn < 0:
			_floor_turn = absi(hash(str(get_script().resource_path))) % 97
		_floor_turn += 1
		if pattern == "carpet":
			style = _floor_turn % 4
		else:
			pattern = FLOOR_TURNS[_floor_turn % FLOOR_TURNS.size()]
			match pattern:
				"parquet":
					base = Color(0.62, 0.43, 0.27).lerp(base, 0.2)
					accent = Color(0.42, 0.28, 0.17)
					size = 1.0
					rough = 0.5
				"cork":
					base = Color(0.74, 0.56, 0.38).lerp(base, 0.15)
					accent = Color(0.5, 0.35, 0.22)
					size = 0.3
					rough = 0.95
				"concrete":
					base = base.lerp(Color(0.72, 0.71, 0.72), 0.55)
					accent = base.darkened(0.2)
					size = 1.0
				"hex":
					size = 0.32
				"linoleum":
					size = 2.0
	var m := ShaderMaterial.new()
	m.shader = surface_shader
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("pattern", PATTERNS.get(pattern, 0))
	m.set_shader_parameter("base_color", fold_grade(base))
	m.set_shader_parameter("accent_color", fold_grade(accent))
	m.set_shader_parameter("grout_color", grout)
	m.set_shader_parameter("scale", size)
	m.set_shader_parameter("roughness_base", rough)
	m.set_shader_parameter("bump", bump)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m


## Smoothly change one shader setting. Godot can't tween "shader_parameter/..." on a
## material made in code (it reports the property as missing), so set it each step instead.
static func tween_param(tw: Tween, m: ShaderMaterial, param: String, to: float, duration: float) -> MethodTweener:
	var from := 0.0
	if m != null:
		var now: Variant = m.get_shader_parameter(param)
		if now == null and m.shader != null:
			now = RenderingServer.shader_get_parameter_default(m.shader.get_rid(), param)
		if now != null:
			from = float(now)
	return tw.tween_method(func(v: float) -> void:
		if m != null:
			m.set_shader_parameter(param, v), from, to, duration)


func shader_mat(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func mesh(m: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node3D = null, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(mi)
	return mi


func box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func cyl(top: float, bottom: float, height: float, segs := 32) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = segs
	c.rings = 1
	return c


func sphere(r: float, h := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	return s


## A solid box you can see and bump into. pos is its centre.
func block(size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := mesh(box_mesh(size), material, pos, rot)
	solid(size, pos, rot)
	return mi


## An invisible box you bump into.
func solid(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


## A wall with arch-shaped holes cut through it.
## along_x: the wall runs along x (faces z); otherwise it runs along z.
## Each hole is [offset along the wall, sill height, width, straight height].
func arch_wall(length: float, height: float, thick: float, center: Vector3, along_x: bool, holes: Array, material: Material, collide := true) -> CSGBox3D:
	var wall := CSGBox3D.new()
	wall.size = Vector3(length, height, thick) if along_x else Vector3(thick, height, length)
	wall.position = center + Vector3(0, height / 2.0, 0)
	wall.material = material
	wall.use_collision = collide
	for h in holes:
		var off: float = h[0]
		var sill: float = h[1]
		var w: float = h[2]
		var rect_h: float = h[3]
		var cut := CSGBox3D.new()
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		var cut_h := rect_h + 0.2
		cut.size = Vector3(w, cut_h, thick + 0.4) if along_x else Vector3(thick + 0.4, cut_h, w)
		var cy := sill - 0.2 + cut_h / 2.0 - height / 2.0
		cut.position = Vector3(off, cy, 0) if along_x else Vector3(0, cy, off)
		wall.add_child(cut)
		var top := CSGCylinder3D.new()
		top.operation = CSGShape3D.OPERATION_SUBTRACTION
		top.radius = w / 2.0
		top.height = thick + 0.4
		top.sides = 32
		var ty := sill + rect_h - height / 2.0
		if along_x:
			top.position = Vector3(off, ty, 0)
			top.rotation = Vector3(PI / 2.0, 0, 0)
		else:
			top.position = Vector3(0, ty, off)
			top.rotation = Vector3(0, 0, PI / 2.0)
		wall.add_child(top)
	add_child(wall)
	return wall


## A room: floor, two side walls and (optionally) a ceiling.
func room(x_half: float, z0: float, z1: float, height: float, floor_m: Material, wall_m: Material, ceil_m: Material, side_walls := true) -> void:
	var length := z0 - z1
	var cz := (z0 + z1) / 2.0
	block(Vector3(x_half * 2.0 + 1.0, 0.5, length), Vector3(0, -0.25, cz), floor_m)
	if side_walls:
		block(Vector3(0.5, height, length), Vector3(-x_half - 0.25, height / 2.0, cz), wall_m)
		block(Vector3(0.5, height, length), Vector3(x_half + 0.25, height / 2.0, cz), wall_m)
	if ceil_m != null:
		block(Vector3(x_half * 2.0 + 1.0, 0.4, length), Vector3(0, height + 0.2, cz), ceil_m)


func omni(pos: Vector3, color: Color, energy := 1.0, rng_m := 8.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.2
	add_child(l)
	return l


## Fires once when the player walks into a box.
func trigger(pos: Vector3, size: Vector3, cb: Callable, once := true) -> Area3D:
	var a := Area3D.new()
	a.position = pos
	a.collision_layer = 0
	a.collision_mask = 1
	a.monitorable = false
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	a.add_child(cs)
	add_child(a)
	a.body_entered.connect(func(b: Node3D) -> void:
		if b != player:
			return
		if once:
			if a.has_meta("done"):
				return
			a.set_meta("done", true)
		cb.call())
	return a


## Something you can look at and press E / A on.
func interact_area(parent: Node3D, pos: Vector3, size: Vector3, prompt: String, cb: Callable) -> Area3D:
	var a := Area3D.new()
	a.position = pos
	a.collision_layer = 2
	a.collision_mask = 0
	a.monitoring = false
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	a.add_child(cs)
	a.set_meta("prompt", prompt)
	a.set_meta("handler", cb)
	parent.add_child(a)
	return a


func npc(kind: String, pos: Vector3, yaw := 0.0, setup := {}) -> Node3D:
	var n: Node3D = NPC.new()
	n.set("kind", kind)
	n.set("player", player)
	for k in setup:
		n.set(k, setup[k])
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	return n


func checker_texture(a: Color, b: Color) -> ImageTexture:
	var img := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, a)
	img.set_pixel(1, 1, a)
	img.set_pixel(1, 0, b)
	img.set_pixel(0, 1, b)
	return ImageTexture.create_from_image(img)


func tile_texture(face: Color, grout: Color) -> ImageTexture:
	var img := Image.create_empty(32, 32, true, Image.FORMAT_RGB8)
	img.fill(face)
	for i in 32:
		img.set_pixel(i, 0, grout)
		img.set_pixel(0, i, grout)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)



func label(text: String, pos: Vector3, rot := Vector3.ZERO, font_size := 48, color := Color(1, 1, 1), parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation = rot
	l.font_size = font_size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(parent if parent != null else self).add_child(l)
	return l


## A box that, while you stand in it, sets what your feet hear and how the room echoes.
func floor_zone(pos: Vector3, size: Vector3, surface: String, room_size: float, wet: float) -> void:
	trigger(pos, size, func() -> void:
		player.set("surface", surface)
		sfx.call("set_room", room_size, wet), false)


## A figure says a line out loud: subtitle plus voice from where they stand.
func say(who: Node3D, who_name: String, text: String, profile: String, hold := 5.0) -> void:
	main.call("speak", who, who_name, text, profile, hold)


## Something you notice, written plainly at the bottom of the screen.
func note(text: String, hold := 5.0) -> void:
	main.call("show_line", text, hold)


func glazed_mat(color: Color) -> StandardMaterial3D:
	var m := mat(color, 0.3)
	m.clearcoat_enabled = true
	m.clearcoat = 0.7
	return m


func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


func _zone(zone_name: String, z0: float, z1: float, half_w: float, fog: Color, density: float, ambient: Color, vol: float, line := "", line_delay := 1.5) -> void:
	var cz := (z0 + z1) / 2.0
	var say_line := func() -> void:
		main.call("announce", line)
	var cb := func() -> void:
		if str(main.get("state")) == "title":
			return
		music.call("set_zone", zone_name)
		main.call("set_atmosphere", fold_air(fog), density, fold_air(ambient), vol)
		var floor_info: Array = zone_floors.get(zone_name, ["tile", 0.4, 0.08])
		player.set("surface", floor_info[0])
		sfx.call("set_room", floor_info[1], floor_info[2])
		if auto_checkpoints:
			checkpoint = Vector3(0, 0.1, z0 - 1.5)
		if line != "" and not has_meta("said_" + zone_name):
			set_meta("said_" + zone_name, true)
			get_tree().create_timer(line_delay).timeout.connect(say_line)
	zone_enter[zone_name] = cb
	trigger(Vector3(0, 2, cz), Vector3(half_w * 2.0, 4, absf(z0 - z1)), cb, false)




# ======================================================== building kit for wings 2 to 9

## An area of a wing: a box with its own music, fog, light, floor sound and echo.
## Areas may sit inside each other (a shop inside the atrium); wherever you stand,
## the smallest box around you wins. Stepping into a new area says its line once
## and makes where you stepped your checkpoint. floor_info is [surface, room size, echo].
var areas: Array = []
var current_area := ""
var current_box: Array = []
var area_poll := 0.0

func area(zone_name: String, center: Vector3, size: Vector3, fog: Color, density: float, ambient: Color, vol: float, floor_info: Array, line := "", line_delay := 1.5) -> void:
	var say_line := func() -> void:
		if is_inside_tree():
			main.call("announce", line)
	var cb := func() -> void:
		music.call("set_zone", zone_name)
		main.call("set_atmosphere", fold_air(fog), density, fold_air(ambient), vol)
		player.set("surface", floor_info[0])
		sfx.call("set_room", floor_info[1], floor_info[2])
		if line != "" and not has_meta("said_" + zone_name):
			set_meta("said_" + zone_name, true)
			get_tree().create_timer(line_delay).timeout.connect(say_line)
	zone_enter[zone_name] = cb
	areas.append([zone_name, AABB(center - size / 2.0, size), cb])


## Moving floors: escalators, walkways, rivers and slides carry you along while you stand
## in their box. push is in metres per second, flat (x and z).
var belts: Array = []

func belt(center: Vector3, size: Vector3, push: Vector3) -> void:
	belts.append([AABB(center - size / 2.0, size), Vector3(push.x, 0, push.z)])


func _poll_belts() -> void:
	if belts.is_empty():
		return
	var p := player.global_position + Vector3(0, 0.3, 0)
	var push := Vector3.ZERO
	for b in belts:
		if (b[0] as AABB).has_point(p):
			push = b[1]
			break
	player.set("belt", push)


func _poll_areas(delta: float) -> void:
	if areas.is_empty():
		return
	area_poll -= delta
	if area_poll > 0.0:
		return
	area_poll = 0.25
	if str(main.get("state")) == "title":
		return
	var best := _area_at(player.global_position + Vector3(0, 0.5, 0))
	if best.is_empty():
		return
	# Every box applies its own fog and floor sound; music only changes with the zone's name.
	if best != current_box:
		current_box = best
		current_area = best[0]
		(best[2] as Callable).call()
		if player.is_on_floor():
			checkpoint = player.global_position + Vector3(0, 0.15, 0)
			checkpoint_yaw = float(player.get("yaw"))


func _area_at(p: Vector3) -> Array:
	var best: Array = []
	var best_vol := INF
	for a in areas:
		var box: AABB = a[1]
		if box.has_point(p) and box.get_volume() < best_vol:
			best_vol = box.get_volume()
			best = a
	return best


## A wall_line from a to b on the floor (a straight line along x or z), height h, with
## doorways cut in it. Each door is [distance from a to the door's middle, width, height].
## Built from plain boxes, so it is cheap on phones. Returns nothing.
func wall_line(a: Vector3, b: Vector3, h: float, m: Material, doors := [], thick := 0.3) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.01:
		return
	var dir := along / length
	var yaw := atan2(dir.x, dir.z)
	var cuts: Array = doors.duplicate()
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var pos := 0.0
	for d in cuts:
		var mid: float = d[0]
		var w: float = d[1]
		var dh: float = d[2]
		var start := mid - w / 2.0
		if start > pos + 0.01:
			_wall_piece(a, dir, yaw, pos, start, 0.0, h, m, thick)
		if dh < h - 0.01:
			_wall_piece(a, dir, yaw, start, start + w, dh, h, m, thick)
		pos = mid + w / 2.0
	if pos < length - 0.01:
		_wall_piece(a, dir, yaw, pos, length, 0.0, h, m, thick)


func _wall_piece(a: Vector3, dir: Vector3, yaw: float, from: float, to: float, y0: float, y1: float, m: Material, thick: float) -> void:
	var seg_len := to - from
	var mid := a + dir * ((from + to) / 2.0) + Vector3(0, (y0 + y1) / 2.0, 0)
	block(Vector3(thick, y1 - y0, seg_len), mid, m, Vector3(0, yaw, 0))


## A whole room: floor, ceiling and four walls, each wall with its own doorways.
## c is the middle of the floor; size is width (x), height (y), depth (z).
## doors: {"n": [...], "s": [...], "e": [...], "w": [...]} where n is the -z wall,
## s the +z wall, e the +x wall, w the -x wall; offsets run from the wall's west or north end.
## skip lists walls to leave out entirely, for rooms that open onto each other.
func box_room(c: Vector3, size: Vector3, floor_m: Material, wall_m: Material, ceil_m: Material, doors := {}, skip := [], floor_thick := 0.4) -> void:
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	if floor_m != null:
		block(Vector3(size.x, floor_thick, size.z), c + Vector3(0, -floor_thick / 2.0, 0), floor_m)
	if ceil_m != null:
		block(Vector3(size.x, 0.3, size.z), c + Vector3(0, size.y + 0.15, 0), ceil_m)
	if wall_m == null:
		return
	if not skip.has("n"):
		wall_line(c + Vector3(-hx, 0, -hz), c + Vector3(hx, 0, -hz), size.y, wall_m, doors.get("n", []))
	if not skip.has("s"):
		wall_line(c + Vector3(-hx, 0, hz), c + Vector3(hx, 0, hz), size.y, wall_m, doors.get("s", []))
	if not skip.has("w"):
		wall_line(c + Vector3(-hx, 0, -hz), c + Vector3(-hx, 0, hz), size.y, wall_m, doors.get("w", []))
	if not skip.has("e"):
		wall_line(c + Vector3(hx, 0, -hz), c + Vector3(hx, 0, hz), size.y, wall_m, doors.get("e", []))


## A flight of stairs from one floor point to another, width w. You see steps and walk
## up a smooth hidden slope, so it never catches your feet.
func stairs(from: Vector3, to: Vector3, w: float, m: Material) -> void:
	var d := to - from
	var flat := Vector2(d.x, d.z).length()
	var rise := d.y
	var yaw := atan2(d.x, d.z)
	var n := maxi(2, int(round(absf(rise) / 0.18)))
	var turn := Basis(Vector3.UP, yaw)
	for i in n:
		var k := (i + 0.5) / n
		var top := from.y + rise * (i + 1.0) / n
		var foot := from + turn * Vector3(0, 0, flat * k)
		var hh := top - minf(from.y, to.y) + 0.05
		mesh(box_mesh(Vector3(w, hh, flat / n + 0.02)), m, Vector3(foot.x, top - hh / 2.0, foot.z), Vector3(0, yaw, 0))
	var slope := atan2(rise, flat)
	var length := sqrt(flat * flat + rise * rise)
	var mid := from + d / 2.0
	solid(Vector3(w, 0.2, length + 0.3), mid + Vector3(0, -0.1 * cos(slope), 0), Vector3(-slope, yaw, 0))


## Fills the space under a flight of stairs with three stepped solids, so nobody can walk
## inside the steps from the side. Each solid stays a little under the slope.
func stair_fill(from: Vector3, to: Vector3, w: float) -> void:
	var lo := from if from.y < to.y else to
	var hi := to if from.y < to.y else from
	var d := hi - lo
	var flat := Vector2(d.x, d.z)
	var yaw := atan2(d.x, d.z)
	for f in [0.34, 0.67]:
		var top: float = lo.y + d.y * f - 0.12
		var start: Vector3 = lo + d * f
		var length: float = flat.length() * (1.0 - f)
		var mid := Vector3((start.x + hi.x) / 2.0, (lo.y + top) / 2.0, (start.z + hi.z) / 2.0)
		if top - lo.y > 0.05 and length > 0.05:
			solid(Vector3(w, top - lo.y, length), mid, Vector3(0, yaw, 0))


## A sloped walk with no steps (ramps, spiral turns, slide runs).
func ramp(from: Vector3, to: Vector3, w: float, m: Material, thick := 0.2) -> void:
	var d := to - from
	var flat := Vector2(d.x, d.z).length()
	var yaw := atan2(d.x, d.z)
	var slope := atan2(d.y, flat)
	var length := sqrt(flat * flat + d.y * d.y)
	var mid := from + d / 2.0 + Vector3(0, -thick / 2.0 * cos(slope), 0)
	block(Vector3(w, thick, length + 0.05), mid, m, Vector3(-slope, yaw, 0))


## A flat floor between x0..x1 and z0..z1 (any order) whose top is at height y.
func slab(x0: float, x1: float, z0: float, z1: float, y: float, m: Material, thick := 0.4) -> void:
	var w := absf(x1 - x0)
	var d := absf(z1 - z0)
	if w < 0.01 or d < 0.01:
		return
	block(Vector3(w, thick, d), Vector3((x0 + x1) / 2.0, y - thick / 2.0, (z0 + z1) / 2.0), m)


## A low rail along a balcony edge: thin bars you can see, a wall you can't climb.
func railing(a: Vector3, b: Vector3, m: Material, h := 1.0) -> void:
	var d := b - a
	var length := d.length()
	var yaw := atan2(d.x, d.z)
	var mid := (a + b) / 2.0
	mesh(box_mesh(Vector3(0.06, 0.06, length)), m, mid + Vector3(0, h, 0), Vector3(0, yaw, 0))
	var posts := maxi(2, int(length / 1.2))
	for i in posts + 1:
		var p := a + d * (float(i) / posts)
		mesh(cyl(0.025, 0.025, h, 8), m, p + Vector3(0, h / 2.0, 0), Vector3.ZERO, null, false)
	solid(Vector3(0.12, 1.6, length), mid + Vector3(0, 0.8, 0), Vector3(0, yaw, 0))


## A round column you bump into.
func pillar(pos: Vector3, r: float, h: float, m: Material, segs := 24) -> MeshInstance3D:
	var mi := mesh(cyl(r, r, h, segs), m, pos + Vector3(0, h / 2.0, 0))
	round_solid(pos, r, h)
	return mi


## An invisible round post you bump into (trunks, columns, statues).
func round_solid(pos: Vector3, r: float, h: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, h / 2.0, 0)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## Still water you can see into: a tinted glassy plane. Wading is just walking.
func water_plane(center: Vector3, size: Vector2, color := Color(0.35, 0.75, 0.85)) -> MeshInstance3D:
	var m := mat(Color(color.r, color.g, color.b, 0.55), 0.05)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.4
	var pm := PlaneMesh.new()
	pm.size = size
	return mesh(pm, m, center, Vector3.ZERO, null, false)


## A visitor card left on a surface, with a note in someone else's hand.
func visitor_card(pos: Vector3, yaw: float, text: String) -> void:
	var card := mesh(box_mesh(Vector3(0.22, 0.01, 0.15)), mat(Color(0.98, 0.93, 0.82), 0.8, Color(1.0, 0.95, 0.85), 0.15), pos, Vector3(0, yaw, 0))
	interact_area(card, Vector3(0, 0.1, 0), Vector3(0.5, 0.4, 0.5), "Read the card", func() -> void:
		note(text, 9.0))


## Something to look at closely: press to read a line about it.
func inspect(pos: Vector3, size: Vector3, prompt: String, text: String, hold := 6.0) -> Area3D:
	return interact_area(self, pos, size, prompt, func() -> void: note(text, hold))


## A place to sit down. Sitting softens the picture and lets the music lean in.
func seat(pos: Vector3, yaw: float, line := "") -> Node3D:
	var anchor := Node3D.new()
	anchor.position = pos
	anchor.rotation.y = yaw
	add_child(anchor)
	interact_area(anchor, Vector3(0, 0.3, 0), Vector3(1.0, 0.8, 1.0), "Sit", func() -> void:
		main.call("sit", anchor)
		if line != "" and not anchor.has_meta("said"):
			anchor.set_meta("said", true)
			get_tree().create_timer(2.5).timeout.connect(func() -> void: main.call("announce", line)))
	return anchor


## A speaking bust: a bald lavender head on a salmon plinth, eyes shut, like the
## heads the robed folk carry in The Fold. There are no telephones in this world, so
## the voices that used to come down a line now come out of these. It hums when you
## come near; lean close and it opens its eyes and speaks. Returns [root, eyelids, mouth].
func bust_shape(parent: Node3D) -> Array:
	var skin := glazed_mat(Color(0.56, 0.55, 0.86))
	var plinth := glazed_mat(Color(0.93, 0.55, 0.45))
	mesh(cyl(0.3, 0.36, 1.0, 32), plinth, Vector3(0, 0.5, 0), Vector3.ZERO, parent)
	mesh(cyl(0.36, 0.36, 0.06, 32), glazed_mat(Color(0.98, 0.45, 0.16)), Vector3(0, 1.03, 0), Vector3.ZERO, parent)
	# Shoulders, neck and head.
	mesh(sphere(0.28, 0.3), skin, Vector3(0, 1.12, 0), Vector3.ZERO, parent).scale = Vector3(1.0, 0.55, 0.62)
	mesh(cyl(0.07, 0.08, 0.2, 20), skin, Vector3(0, 1.28, 0), Vector3.ZERO, parent)
	var head := Node3D.new()
	head.position = Vector3(0, 1.5, 0)
	parent.add_child(head)
	mesh(sphere(0.15), skin, Vector3.ZERO, Vector3.ZERO, head).scale = Vector3(0.88, 1.15, 0.98)
	mesh(sphere(0.03), skin, Vector3(0, -0.02, 0.145), Vector3.ZERO, head)
	var white := glazed_mat(Color(0.95, 0.93, 0.88))
	var dark := mat(Color(0.05, 0.04, 0.08), 0.3)
	var lids: Array = []
	for side in [-1.0, 1.0]:
		mesh(sphere(0.026), white, Vector3(0.05 * side, 0.03, 0.118), Vector3.ZERO, head)
		mesh(sphere(0.012), dark, Vector3(0.05 * side, 0.03, 0.14), Vector3.ZERO, head)
		var lid := mesh(sphere(0.031), skin, Vector3(0.05 * side, 0.03, 0.12), Vector3.ZERO, head)
		lids.append(lid)
		mesh(box_mesh(Vector3(0.06, 0.012, 0.02)), skin.duplicate(), Vector3(0.05 * side, 0.075, 0.125), Vector3(0, 0, -0.15 * side), head)
	var mouth := mesh(box_mesh(Vector3(0.05, 0.012, 0.02)), dark, Vector3(0, -0.075, 0.13), Vector3.ZERO, head)
	return [head, lids, mouth]


## The bust opens its eyes (open true) or lets them fall shut.
func bust_eyes(parts: Array, open: bool) -> void:
	for lid in parts[1]:
		var tw := create_tween()
		tw.tween_property(lid, "scale", Vector3(1.05, 0.35, 1.05) if open else Vector3.ONE, 0.6)
		tw.parallel().tween_property(lid, "position:y", 0.052 if open else 0.03, 0.6)


## The bust's mouth moves for a while, as if it is speaking.
func bust_talk(parts: Array, seconds: float) -> void:
	var mouth: Node3D = parts[2]
	var tw := create_tween()
	for i in int(seconds / 0.24):
		tw.tween_property(mouth, "scale:y", randf_range(1.5, 3.2), 0.12)
		tw.tween_property(mouth, "scale:y", 1.0, 0.12)


func speaking_bust(pos: Vector3, yaw: float, lines: Array, hum_from := 6.0, after := Callable()) -> Node3D:
	var bust := Node3D.new()
	bust.position = pos
	bust.rotation.y = yaw
	add_child(bust)
	var parts := bust_shape(bust)
	solid(Vector3(0.7, 1.7, 0.7), pos + Vector3(0, 0.85, 0))
	var hum := AudioStreamPlayer3D.new()
	hum.stream = sfx.call("make_hum")
	hum.position = Vector3(0, 1.5, 0)
	hum.volume_db = -10.0
	hum.unit_size = 4.0
	bust.add_child(hum)
	bust.set_meta("answered", false)
	hum.finished.connect(func() -> void:
		if bust.get_meta("humming", false) and not bust.get_meta("answered"):
			hum.play())
	var from := bust.position + Basis(Vector3.UP, yaw) * Vector3(0, 1, hum_from * 0.5)
	trigger(from, Vector3(hum_from, 3, hum_from), func() -> void:
		bust.set_meta("humming", true)
		hum.play())
	interact_area(bust, Vector3(0, 1.5, 0.1), Vector3(0.8, 0.9, 0.7), "Lean close to the bust", func() -> void:
		if bust.get_meta("answered"):
			note("Its eyes are shut again. It is humming something very old, under its breath.")
			return
		bust.set_meta("answered", true)
		bust.set_meta("humming", false)
		hum.stop()
		bust_eyes(parts, true)
		var delay := 0.9
		for line in lines:
			var len_s := maxf(5.6, float(voice.call("line_length", line, "clerk")) + 0.9)
			var d := delay
			get_tree().create_timer(d).timeout.connect(func() -> void:
				if is_inside_tree():
					bust_talk(parts, len_s - 1.0)
					say(bust, "The bust", line, "clerk", 4.8))
			delay += len_s
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_inside_tree():
				bust_eyes(parts, false)
				if after.is_valid():
					after.call()
				else:
					note("Its eyes close. The hum goes on, a long way inside it.")))
	return bust


## This wing's star seed on a small lit stand. If hidden, it appears when reveal_seed()
## is called (when the wing's puzzle is solved).
func seed_stand(pos: Vector3, yaw := 0.0, hidden := true) -> Node3D:
	var stand := Node3D.new()
	stand.position = pos
	stand.rotation.y = yaw
	add_child(stand)
	mesh(cyl(0.22, 0.3, 1.0, 24), glazed_mat(Color(0.92, 0.86, 0.95)), Vector3(0, 0.5, 0), Vector3.ZERO, stand)
	round_solid(pos, 0.3, 1.0)
	var star := Node3D.new()
	star.position = Vector3(0, 1.32, 0)
	stand.add_child(star)
	var star_m := mat(Color(1.0, 0.92, 0.7), 0.2, Color(1.0, 0.78, 0.45), 4.0)
	mesh(sphere(0.09), star_m, Vector3.ZERO, Vector3.ZERO, star, false)
	for i in 6:
		var a := TAU * i / 6.0
		mesh(cyl(0.0, 0.03, 0.16, 6), star_m, Vector3(cos(a) * 0.1, sin(a) * 0.1, 0), Vector3(0, 0, a - PI / 2.0), star, false)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.6)
	l.light_energy = 1.2
	l.omni_range = 4.0
	star.add_child(l)
	var tw := star.create_tween().set_loops()
	tw.tween_property(star, "position:y", 1.42, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(star, "position:y", 1.32, 1.6).set_trans(Tween.TRANS_SINE)
	if main.call("has_seed", level_index):
		star.visible = false
	elif hidden:
		star.visible = false
		star.set_meta("hidden", true)
	interact_area(stand, Vector3(0, 1.2, 0), Vector3(0.7, 0.9, 0.7), "Take the glow", func() -> void:
		if star.get_meta("hidden", false):
			note("An empty stand, made for something small and bright.")
			return
		if not bool(main.call("collect_seed", level_index)):
			note("The glow is already in your star seed. It hums when you walk.")
			return
		star.visible = false)
	seed_node = star
	return stand


func reveal_seed() -> void:
	if seed_node == null or main.call("has_seed", level_index):
		return
	seed_node.set_meta("hidden", false)
	seed_node.visible = true
	sfx.call("rumble")
	note("Somewhere nearby, something small and bright has come on.", 5.0)


## The way out of this wing: a lit doorway with its basin of Sacred Indigo, that carries you on.
func exit_at(pos: Vector3, size: Vector3, line := "", walk := true) -> void:
	trigger(pos, size, func() -> void: main.call("level_exit", line, walk))


## A sign on a wall, lit from behind.
func sign_board(text: String, pos: Vector3, yaw: float, w: float, h: float, bg: Color, fg: Color, font := 64) -> void:
	mesh(box_mesh(Vector3(w, h, 0.08)), mat(bg, 0.5, bg, 0.6), pos, Vector3(0, yaw, 0))
	label(text, pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.05), Vector3(0, yaw, 0), font, fg)


## A switch you press to step through settings. Returns the node; read its "value" meta.
## on_change gets the new value (0 to count-1).
func dial(pos: Vector3, yaw: float, count: int, names: Array, prompt: String, on_change: Callable, m: Material = null) -> Node3D:
	var d := Node3D.new()
	d.position = pos
	d.rotation.y = yaw
	add_child(d)
	d.set_meta("value", 0)
	mesh(box_mesh(Vector3(0.5, 0.7, 0.2)), m if m != null else glazed_mat(Color(0.85, 0.8, 0.72)), Vector3(0, 0, 0), Vector3.ZERO, d)
	var knob := mesh(cyl(0.12, 0.12, 0.08, 20), glazed_mat(Color(0.95, 0.45, 0.25)), Vector3(0, 0.05, 0.13), Vector3(PI / 2.0, 0, 0), d)
	mesh(box_mesh(Vector3(0.03, 0.1, 0.02)), mat(Color(0.1, 0.1, 0.1)), Vector3(0, 0.08, 0.04), Vector3.ZERO, knob)
	var lab := label(str(names[0]), Vector3(0, -0.24, 0.11), Vector3.ZERO, 26, Color(0.15, 0.1, 0.15), d)
	interact_area(d, Vector3(0, 0, 0.15), Vector3(0.6, 0.8, 0.4), prompt, func() -> void:
		var v := (int(d.get_meta("value")) + 1) % count
		d.set_meta("value", v)
		knob.rotation.y = TAU * v / count
		lab.text = str(names[v])
		sfx.call("click")
		on_change.call(v))
	return d


## A disc of light on the floor: nice to walk toward in a dark place.
func floor_glow(pos: Vector3, r: float, color: Color, energy := 1.5) -> void:
	mesh(cyl(r, r, 0.02, 32), glow(color, energy), pos + Vector3(0, 0.012, 0), Vector3.ZERO, null, false)


## A plain distant backdrop of sky, hills and stars (shaders/backdrop.gdshader).
func sky_dome(center: Vector3, r: float, top: Color, horizon: Color, stars := 0.6) -> void:
	var m := mat(top, 1.0, top, 0.9)
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sm := sphere(r)
	var dome := mesh(sm, m, center, Vector3.ZERO, null, false)
	dome.set_meta("stars", stars)
	var band := mat(horizon, 1.0)
	band.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	band.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := cyl(r * 0.98, r * 0.98, r * 0.25, 48)
	ring.cap_top = false
	ring.cap_bottom = false
	mesh(ring, band, center + Vector3(0, r * 0.1, 0), Vector3.ZERO, null, false)
	if stars > 0.0:
		var star_m := mat(Color(1, 1, 1), 1.0, Color(1.0, 0.96, 0.9), 2.0)
		star_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var count := int(160 * stars) if not on_phone else int(70 * stars)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sphere(r * 0.003)
		mm.instance_count = count
		for i in count:
			var a := rng.randf() * TAU
			var e := rng.randf_range(0.25, 1.4)
			var dirv := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
			mm.set_instance_transform(i, Transform3D(Basis(), center + dirv * r * 0.95))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = star_m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## A person built from one of the looks in npc.gd (LOOKS), doing one thing with
## their time: stand, wander, pace, route (give "waypoints" with wps()), sit,
## kneel, work, dance or float.
func figure(look_name: String, pos: Vector3, yaw := 0.0, behavior := "stand", opts := {}) -> Node3D:
	var setup := opts.duplicate()
	setup["look_name"] = look_name
	setup["behavior"] = behavior
	return npc("figure", pos, yaw, setup)


## Lets you talk to a figure: each press, the next of their lines.
## A line that starts with "Emerge." is a greeting that wants an answer: the figure
## says "Emerge.", waits, and the prompt becomes "Answer: Unfold". When you answer,
## they go on with the rest of the line.
func talker(who: Node3D, who_name: String, lines: Array, profile := "hostess", prompt := "Talk") -> void:
	var idx := [0]
	var waiting := [""]   # what they will say once you answer, or "" when not waiting
	var holder := [null]
	var a := interact_area(who, Vector3(0, 1.3, 0), Vector3(1.0, 1.6, 1.0), prompt, func() -> void:
		var area_node: Area3D = holder[0]
		if waiting[0] != "":
			var rest: String = waiting[0]
			waiting[0] = ""
			area_node.set_meta("prompt", prompt)
			answer_unfold()
			if rest != "-":
				get_tree().create_timer(2.0).timeout.connect(func() -> void:
					if is_instance_valid(who):
						say(who, who_name, rest, profile))
			return
		var line: String = lines[idx[0] % lines.size()]
		idx[0] += 1
		var rest_of := emerge_rest(line)
		if rest_of == "":
			say(who, who_name, line, profile)
			return
		say(who, who_name, "Emerge.", profile, 6.0)
		waiting[0] = rest_of
		area_node.set_meta("prompt", "Answer: Unfold")
		# If you walk away without answering, they let it go, gently.
		get_tree().create_timer(20.0).timeout.connect(func() -> void:
			if waiting[0] == rest_of and is_instance_valid(area_node):
				waiting[0] = ""
				area_node.set_meta("prompt", prompt)))
	holder[0] = a


## For a line that opens with the call "Emerge.", what comes after it ("-" when
## nothing does). For any other line, "".
static func emerge_rest(line: String) -> String:
	if not line.begins_with("Emerge."):
		return ""
	var rest := line.substr(7).strip_edges()
	if rest.begins_with("Unfold."):
		rest = rest.substr(7).strip_edges()
	return rest if rest != "" else "-"


## You answer the call. If you gave your voice at a threshold, the word has no sound.
func answer_unfold() -> void:
	var tolls: Array = main.get("tolls")
	if tolls.has("voice"):
		note("You shape the word: Unfold. No sound comes out, but they nod as if it had.", 5.0)
		return
	main.call("show_line", "You: “Unfold.”", 3.5)
	voice.call("say", "Unfold.", null, "self")


# =============================================================== furniture models

## Sizes (width x height x depth, metres) of the furniture in models/props, for their
## collision boxes. The models stand on the floor at 0, centred, front toward +Z.
const PROP_SIZE := {
	"couch": Vector3(3.37, 0.77, 0.75), "lounge_chair": Vector3(0.75, 0.77, 1.51),
	"coffee_table": Vector3(1.92, 0.48, 0.77), "floor_lamp": Vector3(0.3, 1.49, 0.3),
	"shag_rug": Vector3.ZERO, "pod_shelf": Vector3(0.39, 2.64, 1.62),
	"cloaked_one": Vector3(0.7, 3.3, 0.6), "candle_console": Vector3(0.81, 1.0, 1.52),
	"side_chair": Vector3(0.6, 1.07, 0.6), "piano_bench": Vector3(1.39, 0.69, 0.36),
	"side_table": Vector3(0.62, 0.5, 0.62), "sconce": Vector3.ZERO,
}


## Places a piece of furniture from models/props (on phones the lighter copy, if
## there is one), with a box you bump into. Returns null if the file is missing,
## so a wing still builds without it.
func prop(prop_name: String, pos: Vector3, yaw := 0.0, size_k := 1.0, with_solid := true) -> Node3D:
	var path := "res://models/props/%s.glb" % prop_name
	if on_phone and ResourceLoader.exists("res://models/props/%s_lite.glb" % prop_name):
		path = "res://models/props/%s_lite.glb" % prop_name
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	if node == null:
		return null
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size_k
	add_child(node)
	var size: Vector3 = PROP_SIZE.get(prop_name, Vector3.ZERO)
	if with_solid and size.y > 0.0:
		solid(size * size_k, pos + Vector3(0, size.y * size_k * 0.5, 0), Vector3(0, yaw, 0))
	return node


## Something tall that is only ever still while you look at it. Whenever it is out
## of sight it turns, a little at a time, to face wherever you are.
func lurker(node: Node3D) -> void:
	if node != null:
		lurkers.append(node)


func _poll_lurkers(delta: float) -> void:
	for l in lurkers:
		if not is_instance_valid(l):
			continue
		var n := l as Node3D
		if n == null:
			continue
		var top := n.global_position + Vector3(0, 2.2, 0)
		if top.distance_to(player.global_position) > 40.0:
			continue
		if bool(player.call("is_point_visible", top)):
			continue
		var to := player.global_position - n.global_position
		var want := atan2(to.x, to.z)
		n.rotation.y = lerp_angle(n.rotation.y, want, clampf(delta * 1.5, 0.0, 1.0))


# ======================================================== the Fold look, wing by wing

## Colours for each wing, measured from Emmanuel's Fold screen recordings (the main
## colours of every frame, Dec 13) and his reference pictures, then brightened a
## little for a lit 3D room. pal: the wing's colours; anything you build with a
## strong colour leans a little toward the nearest of them, so each wing hangs
## together. air: what fog and ambient light lean toward. shadow and high tint the
## darks and the lights on screen; sat is how rich the colour is.
const WING_LOOK := {
	1: {"pal": [Color(0.86, 0.42, 0.26), Color(0.68, 0.58, 0.86), Color(0.26, 0.24, 0.52), Color(0.62, 0.46, 0.64), Color(0.95, 0.58, 0.5)],
		"air": Color(0.5, 0.44, 0.7), "shadow": Color(0.92, 0.86, 1.12), "high": Color(1.07, 0.98, 0.9), "sat": 1.2},
	2: {"pal": [Color(0.3, 0.42, 0.85), Color(0.86, 0.4, 0.26), Color(0.66, 0.56, 0.82), Color(0.98, 0.58, 0.22), Color(0.2, 0.24, 0.5)],
		"air": Color(0.42, 0.48, 0.82), "shadow": Color(0.88, 0.9, 1.14), "high": Color(1.06, 0.98, 0.9), "sat": 1.22},
	3: {"pal": [Color(0.28, 0.3, 0.78), Color(0.6, 0.55, 0.85), Color(0.8, 0.46, 0.45), Color(0.5, 0.34, 0.6), Color(0.45, 0.62, 0.35)],
		"air": Color(0.4, 0.4, 0.8), "shadow": Color(0.88, 0.88, 1.16), "high": Color(1.04, 0.98, 0.96), "sat": 1.22},
	4: {"pal": [Color(0.92, 0.55, 0.45), Color(0.24, 0.4, 0.88), Color(0.76, 0.68, 0.86), Color(0.98, 0.5, 0.18), Color(0.4, 0.6, 0.3)],
		"air": Color(0.78, 0.6, 0.66), "shadow": Color(0.92, 0.9, 1.1), "high": Color(1.08, 0.98, 0.88), "sat": 1.24},
	5: {"pal": [Color(0.88, 0.36, 0.16), Color(0.7, 0.3, 0.62), Color(0.3, 0.24, 0.5), Color(0.95, 0.72, 0.2), Color(0.5, 0.42, 0.78)],
		"air": Color(0.42, 0.3, 0.5), "shadow": Color(0.95, 0.84, 1.1), "high": Color(1.08, 0.97, 0.88), "sat": 1.26},
	6: {"pal": [Color(0.66, 0.36, 0.74), Color(0.84, 0.52, 0.68), Color(0.24, 0.24, 0.52), Color(0.86, 0.42, 0.24), Color(0.5, 0.4, 0.8)],
		"air": Color(0.46, 0.34, 0.6), "shadow": Color(0.94, 0.84, 1.14), "high": Color(1.05, 0.96, 0.98), "sat": 1.22},
	7: {"pal": [Color(0.3, 0.38, 0.75), Color(0.92, 0.45, 0.18), Color(0.4, 0.58, 0.32), Color(0.92, 0.6, 0.62), Color(0.62, 0.5, 0.8)],
		"air": Color(0.46, 0.42, 0.7), "shadow": Color(0.9, 0.88, 1.14), "high": Color(1.07, 0.97, 0.9), "sat": 1.2},
	8: {"pal": [Color(0.82, 0.38, 0.26), Color(0.42, 0.36, 0.76), Color(0.82, 0.58, 0.9), Color(0.26, 0.2, 0.44), Color(0.95, 0.5, 0.2)],
		"air": Color(0.34, 0.24, 0.48), "shadow": Color(0.92, 0.84, 1.16), "high": Color(1.06, 0.96, 0.94), "sat": 1.24},
	9: {"pal": [Color(0.8, 0.34, 0.2), Color(0.44, 0.38, 0.72), Color(0.66, 0.6, 0.9), Color(0.22, 0.14, 0.24), Color(0.9, 0.42, 0.6)],
		"air": Color(0.3, 0.26, 0.56), "shadow": Color(0.94, 0.84, 1.16), "high": Color(1.06, 0.95, 0.92), "sat": 1.24},
}
const FOLD_PULL := 0.28


## Leans a colour toward the nearest of this wing's colours, more for strong colours,
## not at all for whites, greys and blacks, so tiles stay white and shadows stay dark.
func fold_grade(c: Color) -> Color:
	var look: Dictionary = WING_LOOK.get(level_index, {})
	if look.is_empty():
		return c
	var sat := c.s
	var lum := c.get_luminance()
	if sat < 0.15 or lum < 0.04:
		return c
	var best: Color = look["pal"][0]
	var best_d := 99.0
	for p in look["pal"]:
		var d: float = Vector3(c.r - p.r, c.g - p.g, c.b - p.b).length()
		if d < best_d:
			best_d = d
			best = p
	var k := FOLD_PULL * clampf((sat - 0.15) / 0.5, 0.0, 1.0)
	var out := c.lerp(best, k)
	out.a = c.a
	return out


## Leans fog and ambient light toward this wing's air.
func fold_air(c: Color) -> Color:
	var look: Dictionary = WING_LOOK.get(level_index, {})
	if look.is_empty():
		return c
	return c.lerp(look["air"], 0.3)


## Pale blue oval lights let into a ceiling, scattered, of different sizes.
func oval_lights(center: Vector3, size: Vector2, n: int, color := Color(0.6, 0.7, 1.0), energy := 2.0) -> void:
	var m := glow(color, energy)
	var r := RandomNumberGenerator.new()
	r.seed = int(absf(center.x * 13.0 + center.z * 7.0)) + n
	for i in n:
		var p := center + Vector3(r.randf_range(-0.5, 0.5) * size.x, 0, r.randf_range(-0.5, 0.5) * size.y)
		var w := r.randf_range(0.9, 1.6)
		var ov := mesh(cyl(1.0, 1.0, 0.04, 32), m, p, Vector3(0, r.randf() * PI, 0), null, false)
		ov.scale = Vector3(w, 1.0, w * 0.6)


## Heavy curtains hung from a to b (a straight run), h tall, in up to four colour bands.
func drapes(a: Vector3, b: Vector3, h: float, colors: Array, bands := 4.0) -> MeshInstance3D:
	var length := a.distance_to(b)
	var q := PlaneMesh.new()
	q.size = Vector2(length, h)
	q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = int(length * 6.0) if not on_phone else int(length * 3.0)
	var params := {"bands": bands, "folds": length * 2.6, "width": length}
	for i in colors.size():
		params["c" + str(i)] = fold_grade(colors[i])
	var dir := (b - a).normalized()
	var yaw := atan2(-dir.z, dir.x)
	return mesh(q, shader_mat("res://shaders/drape.gdshader", params), (a + b) * 0.5 + Vector3(0, h * 0.5, 0), Vector3(0, yaw, 0), null, false)


## Robed, hooded folk in a row, faces masked, as in the Fold's congregations. Seated
## ones sit on a long orange bench. Only meshes; they never move or block the way.
func robe_row(start: Vector3, step: Vector3, n: int, yaw: float, colors: Array, seated := true, bench := true) -> void:
	var mask_m := glazed_mat(Color(0.62, 0.58, 0.88))
	var eye_m := mat(Color(0.02, 0.02, 0.03), 0.3)
	if seated and bench:
		var bench_len := step.length() * n
		mesh(box_mesh(Vector3(bench_len, 0.45, 0.7)), mat(Color(0.95, 0.55, 0.18), 0.6), start + step * (n - 1) * 0.5 + Vector3(0, 0.22, 0), Vector3(0, atan2(-step.z, step.x), 0), null, false)
	for i in n:
		var p := start + step * i
		var robe_m := mat(colors[i % colors.size()], 0.95)
		var body_h := 1.05 if seated else 1.6
		var y0 := 0.45 if seated else 0.0
		mesh(cyl(0.12, 0.38, body_h, 16), robe_m, p + Vector3(0, y0 + body_h * 0.5, 0), Vector3(0, yaw, 0), null, false)
		var hood := mesh(sphere(0.2), robe_m, p + Vector3(0, y0 + body_h + 0.12, 0), Vector3(0, yaw, 0), null, false)
		hood.scale = Vector3(1.0, 1.25, 1.0)
		var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		var face := mesh(sphere(0.13), mask_m, p + Vector3(0, y0 + body_h + 0.1, 0) + fwd * 0.1, Vector3(0, yaw, 0), null, false)
		face.scale = Vector3(0.9, 1.15, 0.6)
		if on_phone:
			continue
		var side := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
		for sgn in [-1.0, 1.0]:
			var e := mesh(sphere(0.035), eye_m, p + Vector3(0, y0 + body_h + 0.13, 0) + fwd * 0.17 + side * 0.045 * sgn, Vector3.ZERO, null, false)
			e.scale = Vector3(1.0, 1.4, 0.6)


## A dark green cone cypress, as along the Fold's walkways.
func cypress(pos: Vector3, h := 6.0) -> void:
	var m := mat(Color(0.16, 0.36, 0.2), 0.9)
	mesh(cyl(0.0, h * 0.16, h, 12), m, pos + Vector3(0, h * 0.5 + 0.3, 0), Vector3.ZERO, null, false)
	mesh(cyl(0.08, 0.1, 0.6, 8), mat(Color(0.3, 0.2, 0.15), 0.9), pos + Vector3(0, 0.3, 0), Vector3.ZERO, null, false)


## An orange glass globe on a slim pole, lit from inside.
func globe_lamp(pos: Vector3, h := 3.2, light := true) -> void:
	mesh(cyl(0.04, 0.06, h, 10), mat(Color(0.18, 0.14, 0.2), 0.4, Color.BLACK, 0.0, 0.6), pos + Vector3(0, h * 0.5, 0), Vector3.ZERO, null, false)
	mesh(sphere(0.32), glow(Color(1.0, 0.55, 0.2), 2.4), pos + Vector3(0, h + 0.28, 0), Vector3.ZERO, null, false)
	if light and not on_phone:
		omni(pos + Vector3(0, h + 0.3, 0), Color(1.0, 0.55, 0.25), 0.8, 6.0)


## A tall pointed window of hazy light with a white rim, set into a wall.
func arch_window(pos: Vector3, yaw: float, w := 3.0, h := 6.0, low := Color(1.0, 0.5, 0.25), high := Color(0.6, 0.45, 0.85)) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	mesh(q, shader_mat("res://shaders/archwin.gdshader", {"low_color": low, "high_color": high}), pos + Vector3(0, h * 0.5, 0), Vector3(0, yaw, 0), null, false)
	# A thin dark cross standing in the light.
	var dark := mat(Color(0.12, 0.1, 0.2), 0.5)
	var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.05)
	mesh(box_mesh(Vector3(0.06, h * 0.55, 0.04)), dark, pos + Vector3(0, h * 0.42, 0) + fwd, Vector3(0, yaw, 0), null, false)
	mesh(box_mesh(Vector3(w * 0.25, 0.05, 0.04)), dark, pos + Vector3(0, h * 0.58, 0) + fwd, Vector3(0, yaw, 0), null, false)


## A great glossy purple disc standing behind a speaker, as in the Fold's halls.
func purple_disc(pos: Vector3, yaw: float, r := 2.2) -> void:
	var m := mat(Color(0.42, 0.26, 0.72), 0.2, Color(0.45, 0.3, 0.8), 0.35, 0.3)
	m.rim_enabled = true
	m.rim = 0.8
	mesh(cyl(r, r, 0.12, 48), m, pos, Vector3(PI / 2.0, yaw, 0), null, false)
	var ring := TorusMesh.new()
	ring.inner_radius = r - 0.06
	ring.outer_radius = r + 0.04
	mesh(ring, glow(Color(0.85, 0.75, 1.0), 1.2), pos, Vector3(PI / 2.0, yaw, 0), null, false)


## An orange sun with white rays, painted flat on the sky or a wall.
func ray_sun(pos: Vector3, yaw: float, r := 4.0) -> void:
	var disc_m := glow(Color(1.0, 0.52, 0.16), 2.0)
	mesh(cyl(r, r, 0.1, 48), disc_m, pos, Vector3(PI / 2.0, yaw, 0), null, false)
	var ray_m := glow(Color(1.0, 0.97, 0.92), 1.6)
	for i in 16:
		var a := TAU * i / 16.0
		var dir := Basis(Vector3.UP, yaw) * Vector3(cos(a), sin(a), 0)
		var len_r := r * (0.55 if i % 2 == 0 else 0.35)
		mesh(box_mesh(Vector3(0.16 * r / 4.0, len_r, 0.05)), ray_m, pos + dir * (r * 1.12 + len_r * 0.5) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.02), Vector3(0, yaw, a - PI / 2.0), null, false)


## Low drifting fog in a few thin layers over a floor: no cost beyond a few planes.
func ground_fog(center: Vector3, size: Vector2, tint := Color(0.9, 0.86, 0.98), opacity := 0.36, layers := 2) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	for i in layers:
		mesh(plane, shader_mat("res://shaders/fogsea.gdshader", {"tint": tint, "opacity": opacity - i * 0.1, "drift": 0.02 + i * 0.012}), center + Vector3(0, 0.25 + i * 0.4, 0), Vector3(0, i * 0.7, 0), null, false)


## A ring of standing robed folk facing a middle point, leaving a gap at gap_angle
## (radians, 0 is toward +z) so the way in stays open.
func robe_ring(center: Vector3, r: float, n: int, colors: Array, gap_angle := 0.0, gap := 0.0) -> void:
	for i in n:
		var a := TAU * i / n
		if gap > 0.0 and absf(wrapf(a - gap_angle, -PI, PI)) < gap * 0.5:
			continue
		var p := center + Vector3(sin(a) * r, 0, cos(a) * r)
		robe_row(p, Vector3.RIGHT, 1, atan2(center.x - p.x, center.z - p.z), [colors[i % colors.size()]], false)


## Soft pink clouds, as in the Fold's skies: flattened puffs in small heaps.
func pink_clouds(center: Vector3, spread: float, n: int, tint := Color(0.98, 0.66, 0.74)) -> void:
	var m := mat(tint, 1.0, tint, 0.35)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var r := RandomNumberGenerator.new()
	r.seed = n * 31 + int(absf(center.z))
	for i in n:
		var c := center + Vector3(r.randf_range(-spread, spread), r.randf_range(-spread * 0.08, spread * 0.08), r.randf_range(-spread, spread) * 0.5)
		for j in 5:
			var size := r.randf_range(6.0, 12.0)
			var puff := mesh(sphere(size), m, c + Vector3((j - 2) * size * 0.9, r.randf_range(-1.0, 2.0) - absf(j - 2) * 1.5, r.randf_range(-2.0, 2.0)), Vector3.ZERO, null, false)
			puff.scale = Vector3(1.4, 0.55, 0.8)
