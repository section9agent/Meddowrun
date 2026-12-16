extends Control
## On-screen controls for phones and tablets.
## Left side of the screen: put a thumb down anywhere and drag to walk.
## Push the stick all the way to its edge to run.
## Right side: drag to look around. The round Use button talks, sits and stands.
## The Jump button beside it jumps.
## The two bars at the top right pause the game.
## Shows by itself on Android and iOS, and on any other device the moment the
## screen is touched. A keyboard, a real mouse or a gamepad hides it again.

const STICK_RADIUS := 90.0
const KNOB_RADIUS := 38.0
const USE_RADIUS := 62.0
const PAUSE_RADIUS := 34.0
const JUMP_RADIUS := 52.0
const RUN_AT := 0.92       # how far out the stick has to go before you run

var main: Node = null      # set by main.gd before this is added
var player: Node = null    # set by main.gd before this is added
var active := false
var mobile := false
var last_touch_ms := -100000

var stick_index := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var look_index := -1
var use_index := -1
var jump_index := -1
var font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Never block the pause menu's buttons underneath.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	mobile = OS.has_feature("android") or OS.has_feature("ios") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")
	set_active(mobile)


func set_active(on: bool) -> void:
	active = on
	if not on:
		_release_all()
	if player != null:
		player.set("touch_mode", on)
	if main != null:
		main.call("on_touch_mode", on)
	queue_redraw()


## The visible screen, in the same units as touch positions.
func _screen() -> Vector2:
	return get_viewport_rect().size


func _use_center() -> Vector2:
	return Vector2(_screen().x - 140.0, _screen().y - 150.0)


func _jump_center() -> Vector2:
	return Vector2(_screen().x - 270.0, _screen().y - 96.0)


func _pause_center() -> Vector2:
	return Vector2(_screen().x - 64.0, 64.0)


func _is_playing() -> bool:
	return main != null and str(main.get("state")) == "playing"


## Only a deliberate press on a keyboard, gamepad or real mouse hides the touch controls.
## Phones send lots of noise: pretend mouse events for every touch (not always marked as
## pretend), sensors that show up as joysticks, and the back and volume keys.
func _is_other_device(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return false
		return k.keycode not in [KEY_BACK, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_MENU, KEY_UNKNOWN]
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		# Phones report tilt sensors as joysticks, so on a phone only buttons count.
		return not mobile and absf((event as InputEventJoypadMotion).axis_value) > 0.6
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if mobile or event.device == -1:
			return false
		# Right after a touch, mouse events are the touch's own echo.
		if Time.get_ticks_msec() - last_touch_ms < 800:
			return false
		if event is InputEventMouseButton:
			return (event as InputEventMouseButton).pressed
		return (event as InputEventMouseMotion).relative.length() > 2.0
	return false


func _input(event: InputEvent) -> void:
	if active and _is_other_device(event):
		set_active(false)
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	last_touch_ms = Time.get_ticks_msec()
	if not active:
		set_active(true)
	# On the title, the pause menu and the end screen, touches go to main.gd and the menu buttons.
	if not _is_playing():
		_release_all()
		return
	var local := make_input_local(event)
	if local is InputEventScreenTouch:
		var t := local as InputEventScreenTouch
		if t.pressed:
			_touch_down(t.index, t.position)
		else:
			_touch_up(t.index)
	elif local is InputEventScreenDrag:
		var d := local as InputEventScreenDrag
		if d.index != stick_index and d.index != look_index and d.index != use_index and d.index != jump_index:
			# A finger we lost track of (it went down during a menu, say): pick it up again.
			if d.position.x < _screen().x * 0.45 and stick_index == -1:
				stick_index = d.index
				stick_origin = d.position
			elif d.position.x >= _screen().x * 0.45 and look_index == -1:
				look_index = d.index
		if d.index == stick_index:
			stick_pos = d.position
			_update_stick()
		elif d.index == look_index:
			player.call("add_look", d.relative)
	get_viewport().set_input_as_handled()


func _touch_down(index: int, pos: Vector2) -> void:
	if pos.distance_to(_pause_center()) < PAUSE_RADIUS + 18.0:
		_release_all()
		main.call("request_pause")
		return
	if pos.distance_to(_use_center()) < USE_RADIUS + 12.0:
		use_index = index
		player.call("try_interact")
		return
	if pos.distance_to(_jump_center()) < JUMP_RADIUS + 12.0:
		jump_index = index
		player.call("jump")
		return
	if pos.x < _screen().x * 0.45:
		if stick_index == -1:
			stick_index = index
			stick_origin = pos
			stick_pos = pos
			_update_stick()
	elif look_index == -1:
		look_index = index


func _touch_up(index: int) -> void:
	if index == stick_index:
		stick_index = -1
		if player != null:
			player.set("touch_move", Vector2.ZERO)
			player.set("touch_run", false)
	if index == look_index:
		look_index = -1
	if index == use_index:
		use_index = -1
	if index == jump_index:
		jump_index = -1


func _update_stick() -> void:
	var v := (stick_pos - stick_origin) / STICK_RADIUS
	player.set("touch_run", v.length() >= RUN_AT)
	player.set("touch_move", v.limit_length(1.0))


func _release_all() -> void:
	stick_index = -1
	look_index = -1
	use_index = -1
	jump_index = -1
	if player != null:
		player.set("touch_move", Vector2.ZERO)
		player.set("touch_run", false)


func _process(_delta: float) -> void:
	if active:
		queue_redraw()


func _draw() -> void:
	if not active or not _is_playing():
		return
	var fill := Color(1.0, 0.9, 0.85, 0.16)
	var rim := Color(1.0, 0.86, 0.78, 0.45)

	# The stick sits where your thumb lands; when idle, a faint hint shows its usual spot.
	var base := Vector2(170.0, _screen().y - 170.0)
	var knob := base
	if stick_index != -1:
		base = stick_origin
		knob = base + (stick_pos - stick_origin).limit_length(STICK_RADIUS)
	draw_circle(base, STICK_RADIUS, fill)
	draw_arc(base, STICK_RADIUS, 0.0, TAU, 48, rim, 2.0)
	var running := stick_index != -1 and (stick_pos - stick_origin).length() >= STICK_RADIUS * RUN_AT
	draw_circle(knob, KNOB_RADIUS, Color(1.0, 0.55, 0.4, 0.7) if running else Color(1.0, 0.72, 0.55, 0.5))
	if running:
		draw_arc(base, STICK_RADIUS + 6.0, 0.0, TAU, 48, Color(1.0, 0.6, 0.45, 0.5), 3.0)

	# Use: brighter when there is something to use, or while pressed.
	var uc := _use_center()
	var ready_to_use := player != null and (player.get("focused_area") != null or bool(player.get("sitting")))
	var alpha := 0.6 if use_index != -1 else (0.42 if ready_to_use else 0.2)
	draw_circle(uc, USE_RADIUS, Color(0.55, 0.95, 0.88, alpha))
	draw_arc(uc, USE_RADIUS, 0.0, TAU, 48, rim, 2.0)
	_draw_centered("Use", uc, 26, Color(1.0, 0.97, 0.94, 0.9))

	# Jump.
	var jc := _jump_center()
	draw_circle(jc, JUMP_RADIUS, Color(0.95, 0.7, 0.9, 0.55 if jump_index != -1 else 0.2))
	draw_arc(jc, JUMP_RADIUS, 0.0, TAU, 48, rim, 2.0)
	_draw_centered("Jump", jc, 22, Color(1.0, 0.97, 0.94, 0.9))

	# Pause: two bars.
	var pc := _pause_center()
	draw_circle(pc, PAUSE_RADIUS, fill)
	draw_rect(Rect2(pc + Vector2(-11.0, -13.0), Vector2(7.0, 26.0)), rim)
	draw_rect(Rect2(pc + Vector2(4.0, -13.0), Vector2(7.0, 26.0)), rim)


func _draw_centered(text: String, center: Vector2, font_size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center + Vector2(-w * 0.5, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
