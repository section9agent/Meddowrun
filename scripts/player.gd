extends CharacterBody3D
## First-person walker: unhurried by default, with a run and a small jump.
## Mouse or right stick to look, WASD or left stick to walk.
## Shift, the left trigger or a click of the left stick to run. Space or A to jump.
## On a touchscreen, touch.gd feeds touch_move, touch_run and jump() instead.

signal interacted(area: Area3D)

const WALK_SPEED := 2.7
const RUN_SPEED := 4.8
const JUMP_VELOCITY := 4.3
const ACCEL := 6.0
const GRAVITY := 9.8
const EYE_HEIGHT := 1.62
const SIT_EYE_HEIGHT := 1.05

var mouse_sensitivity := 0.0022
var stick_sensitivity := 2.2
var head_bob_enabled := true
var input_enabled := false
var carried := false       # held by a scripted ride (the Ghoulith): no gravity, no moving
var touch_mode := false            # set by touch.gd while the on-screen controls are in use
var touch_move := Vector2.ZERO     # the on-screen stick, -1 to 1 on each axis
var touch_run := false             # the on-screen stick pushed to its edge
var run_toggle := false            # a click of the left stick turns running on until you stop
var jump_queued := 0.0             # a jump pressed just before landing still counts
var coyote := 0.0                  # and a jump pressed just after a ledge still counts
var was_on_floor := true
var fall_speed := 0.0
var surface := "tile"              # what the floor is made of, for the footsteps

var head: Node3D
var camera: Camera3D
var ray: RayCast3D

var yaw := 0.0
var pitch := 0.0
var target_yaw := 0.0
var target_pitch := 0.0
var bob_time := 0.0
var last_bob_sign := 1.0
var sway_time := 0.0

var sitting := false
var sit_anchor: Node3D = null
var stand_position := Vector3.ZERO
var autowalk := false
## Drank the Sacred Indigo and forgot your weight: you fall more gently and jumps float a little longer.
var gravity_scale := 1.0
var belt := Vector3.ZERO           # set by the level while you stand on an escalator, a river or a slide

var sfx: Node = null
var focused_area: Area3D = null


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	add_child(shape)

	head = Node3D.new()
	head.position.y = EYE_HEIGHT
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 74.0
	camera.near = 0.05
	camera.far = 900.0
	head.add_child(camera)
	camera.current = true

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -2.6)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	ray.collision_mask = 2
	camera.add_child(ray)

	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	yaw = rotation.y
	target_yaw = yaw


func set_look(new_yaw: float) -> void:
	yaw = new_yaw
	target_yaw = new_yaw
	rotation.y = new_yaw


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	# Touchscreens also send pretend mouse events; ignore those so a drag isn't counted twice.
	if event is InputEventMouseMotion and not touch_mode and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		target_yaw -= motion.relative.x * mouse_sensitivity
		target_pitch -= motion.relative.y * mouse_sensitivity
		target_pitch = clampf(target_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
	if event.is_action_pressed("interact"):
		try_interact()
	if event.is_action_pressed("jump"):
		jump()
	if event.is_action_pressed("run_toggle"):
		run_toggle = not run_toggle


func jump() -> void:
	if not input_enabled or sitting:
		return
	jump_queued = 0.15


func is_running() -> bool:
	return input_enabled and (Input.is_action_pressed("run") or touch_run or run_toggle)


## The one button: stand up if sitting, otherwise use whatever you are looking at.
func try_interact() -> void:
	if not input_enabled:
		return
	if sitting:
		stand_up()
	elif focused_area != null:
		interacted.emit(focused_area)


## Look from a finger dragging on the right side of the screen (pixels moved).
func add_look(relative: Vector2) -> void:
	if not input_enabled:
		return
	target_yaw -= relative.x * mouse_sensitivity * 1.4
	target_pitch -= relative.y * mouse_sensitivity * 1.4
	target_pitch = clampf(target_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))


func sit_on(anchor: Node3D) -> void:
	if sitting:
		return
	sitting = true
	sit_anchor = anchor
	stand_position = global_position
	velocity = Vector3.ZERO
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "global_position", anchor.global_position, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(head, "position:y", SIT_EYE_HEIGHT, 1.2).set_trans(Tween.TRANS_SINE)


func stand_up() -> void:
	if not sitting:
		return
	sitting = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "global_position", stand_position, 1.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(head, "position:y", EYE_HEIGHT, 1.0).set_trans(Tween.TRANS_SINE)
	get_tree().call_group("sit_listeners", "on_player_sit", false)


func _physics_process(delta: float) -> void:
	# Look: mouse sets targets directly; the stick adds to them. Smoothing gives the camera weight.
	if input_enabled:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		target_yaw -= look.x * stick_sensitivity * delta
		target_pitch -= look.y * stick_sensitivity * 0.75 * delta
		target_pitch = clampf(target_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
	yaw = lerp_angle(yaw, target_yaw, clampf(delta * 14.0, 0.0, 1.0))
	pitch = lerpf(pitch, target_pitch, clampf(delta * 14.0, 0.0, 1.0))
	rotation.y = yaw

	# Gentle idle sway, as if someone is holding the camera.
	sway_time += delta
	var sway := Vector3(sin(sway_time * 0.37) * 0.004, sin(sway_time * 0.29 + 1.0) * 0.006, sin(sway_time * 0.21) * 0.003)
	head.rotation = Vector3(pitch + sway.x, sway.y, sway.z)

	if sitting:
		_update_focus()
		return
	if carried:
		velocity = Vector3.ZERO
		fall_speed = 0.0
		return

	var dir := Vector3.ZERO
	if autowalk:
		dir = -global_transform.basis.z
	elif input_enabled:
		var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		move = (move + touch_move).limit_length(1.0)
		dir = (global_transform.basis * Vector3(move.x, 0, move.y))
		dir.y = 0.0
		if dir.length() > 1.0:
			dir = dir.normalized()

	if dir.length() < 0.1:
		run_toggle = false
	var running := is_running() and dir.length() > 0.5
	var target_vel := dir * (RUN_SPEED if running else WALK_SPEED)
	var accel := ACCEL if is_on_floor() else ACCEL * 0.35
	velocity.x = lerpf(velocity.x, target_vel.x, clampf(delta * accel, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, clampf(delta * accel, 0.0, 1.0))

	jump_queued = maxf(0.0, jump_queued - delta)
	if is_on_floor():
		coyote = 0.12
	else:
		coyote = maxf(0.0, coyote - delta)
	if jump_queued > 0.0 and coyote > 0.0:
		jump_queued = 0.0
		coyote = 0.0
		velocity.y = JUMP_VELOCITY
		if sfx != null:
			sfx.call("jump", surface)
	elif not is_on_floor():
		velocity.y -= GRAVITY * gravity_scale * delta
		fall_speed = maxf(fall_speed, -velocity.y)
	else:
		velocity.y = -0.1
	velocity.x += belt.x
	velocity.z += belt.z
	move_and_slide()
	velocity.x -= belt.x
	velocity.z -= belt.z

	# Landing: a soft thud that grows with the fall, and a small dip of the head.
	var on_floor := is_on_floor()
	if on_floor and not was_on_floor:
		if fall_speed > 1.5 and sfx != null:
			sfx.call("land", surface, clampf(fall_speed / 7.0, 0.2, 1.0))
		if head_bob_enabled:
			camera.position.y = -clampf(fall_speed * 0.012, 0.0, 0.08)
		fall_speed = 0.0
	was_on_floor = on_floor

	# Head bob and footsteps. Running bobs a little harder and steps a little louder.
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.4 and on_floor:
		bob_time += delta * (speed * 2.0 + 1.6)
		var s := sin(bob_time)
		if head_bob_enabled:
			var amount := 0.028 if speed < 3.5 else 0.042
			camera.position.y = lerpf(camera.position.y, s * amount, clampf(delta * 18.0, 0.0, 1.0))
			camera.position.x = cos(bob_time * 0.5) * amount * 0.6
		if signf(s) != last_bob_sign and s < 0.0 and sfx != null:
			sfx.call("step", surface, speed > 3.5)
		last_bob_sign = signf(s)
	else:
		camera.position = camera.position.lerp(Vector3.ZERO, clampf(delta * 4.0, 0.0, 1.0))

	_update_focus()


func _update_focus() -> void:
	focused_area = null
	if ray.is_colliding():
		var c := ray.get_collider()
		if c is Area3D and (c as Area3D).has_meta("prompt"):
			focused_area = c as Area3D


func is_point_visible(p: Vector3) -> bool:
	# Seen means inside the view and not hidden behind a wall.
	if not camera.is_position_in_frustum(p):
		return false
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, p, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	return from.distance_to(hit["position"]) > from.distance_to(p) - 0.6
