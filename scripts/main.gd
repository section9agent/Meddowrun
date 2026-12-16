extends Node3D
## Sets up everything at runtime: controls, lighting, the film look, the
## menus, the music, the player and the nine wings of the Everhalls, one at a
## time. Nothing is imported, so the whole project is just scripts and shaders.

const PlayerScript := preload("res://scripts/player.gd")
const MusicScript := preload("res://scripts/music.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const LevelBase := preload("res://scripts/level_base.gd")
const TouchScript := preload("res://scripts/touch.gd")
const VoiceScript := preload("res://scripts/voice.gd")

const START_POS := Vector3(0.0, 0.05, 2.5)
const SAVE_PATH := "user://meddowrun.cfg"

## The nine wings, in order. Each is one script that builds its rooms when loaded.
const LEVELS := [
	["res://scripts/level1.gd", "Commonplace"],
	["res://scripts/level2.gd", "Skye Mall"],
	["res://scripts/level3.gd", "Seafold"],
	["res://scripts/level4.gd", "Evapopark"],
	["res://scripts/level5.gd", "Meridian Conclave"],
	["res://scripts/level6.gd", "Drapevine Mires"],
	["res://scripts/level7.gd", "Suburbia"],
	["res://scripts/level8.gd", "Thundertop"],
	["res://scripts/level9.gd", "The Everhalls"],
]
## A threshold offers a cup of Sacred Indigo instead of a wing's glow. Each cup
## calms the way and takes one thing from your memory, in this order. The natural
## Indigo under Thundertop gives them all back.
const PIECES := ["face", "voice", "weight", "shadow", "name"]
const PIECE_TEXT := {
	"face": "Drink the Sacred Indigo. You will forget your face, and figures will stop turning to look at you.",
	"voice": "Drink the Sacred Indigo. You will forget voices. You will read what figures say, but not hear them.",
	"weight": "Drink the Sacred Indigo. You will forget your weight. You will fall slowly and jump a little higher.",
	"shadow": "Drink the Sacred Indigo. You will forget your shadow, and your steps will make no sound.",
	"name": "Drink the Sacred Indigo. You will forget your name, and the halls will stop calling you by it.",
}

var env: Environment
var world_env: WorldEnvironment
var moon: DirectionalLight3D
var film_rect: ColorRect
var film_mat: ShaderMaterial

var player: CharacterBody3D
var music: Node
var sfx: Node
var voice: Node
var level: Node3D

var title_layer: CanvasLayer
var title_root: Control
var hud_layer: CanvasLayer
var subtitle: Label
var prompt_label: Label
var pause_layer: CanvasLayer
var pause_root: Control
var resume_button: Button
var end_layer: CanvasLayer
var end_root: Control
var title_press: Label
var end_hint: Label
var touch: Control
var touch_mode := false

var state := "title"   # title, playing, paused, choosing, ending, ended

## Saved between visits.
var current_level := 1
var reached := 1
var seeds: Array = []        # wings whose glow you gathered (saved under the old name)
var given_seeds: Array = []  # wings whose glow you left at a threshold
var tolls: Array = []        # memories the Sacred Indigo took instead

var title_menu: VBoxContainer
var title_sub: Label
var choice_layer: CanvasLayer
var choice_root: Control
var choice_label: Label
var choice_box: VBoxContainer
var card_label: Label
var end_title: Label
var end_body: Label
var white_rect: ColorRect
var subtitle_tween: Tween
var high_quality := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("sit_listeners")
	_setup_input()
	_setup_environment()
	_setup_film()

	music = MusicScript.new()
	music.name = "Music"
	add_child(music)
	sfx = SfxScript.new()
	sfx.name = "Sfx"
	add_child(sfx)
	voice = VoiceScript.new()
	voice.name = "Voice"
	add_child(voice)

	player = PlayerScript.new()
	player.name = "Player"
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = START_POS
	add_child(player)
	player.set("sfx", sfx)
	player.call("set_look", 0.0)
	player.connect("interacted", _on_interacted)

	_load_save()
	_spawn_level(current_level)

	_build_hud()
	_build_title()
	_build_pause()
	_build_end()
	_build_choice()
	_build_touch()

	# The Steam Deck screen is 1280x800, and phones and tablets can't do volumetric fog.
	# Start a little lighter on both.
	if DisplayServer.screen_get_size() == Vector2i(1280, 800) or OS.has_feature("mobile"):
		_set_quality(false)

	music.call("set_zone", "title")
	_show_title()


# ---------------------------------------------------------------- controls

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _action(action_name: String, events: Array, deadzone := 0.25) -> void:
	if InputMap.has_action(action_name):
		InputMap.erase_action(action_name)
	InputMap.add_action(action_name, deadzone)
	for e in events:
		InputMap.action_add_event(action_name, e)


func _setup_input() -> void:
	_action("move_forward", [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0), _pad(JOY_BUTTON_DPAD_UP)])
	_action("move_back", [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0), _pad(JOY_BUTTON_DPAD_DOWN)])
	_action("move_left", [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0), _pad(JOY_BUTTON_DPAD_LEFT)])
	_action("move_right", [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0), _pad(JOY_BUTTON_DPAD_RIGHT)])
	_action("look_left", [_key(KEY_LEFT), _axis(JOY_AXIS_RIGHT_X, -1.0)], 0.15)
	_action("look_right", [_key(KEY_RIGHT), _axis(JOY_AXIS_RIGHT_X, 1.0)], 0.15)
	_action("look_up", [_key(KEY_UP), _axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.15)
	_action("look_down", [_key(KEY_DOWN), _axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.15)
	_action("interact", [_key(KEY_E), _pad(JOY_BUTTON_X)])
	_action("jump", [_key(KEY_SPACE), _pad(JOY_BUTTON_A)])
	_action("run", [_key(KEY_SHIFT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	_action("run_toggle", [_pad(JOY_BUTTON_LEFT_STICK)])
	_action("pause", [_key(KEY_ESCAPE), _pad(JOY_BUTTON_START), _pad(JOY_BUTTON_BACK)])
	_action("back", [_pad(JOY_BUTTON_B)])
	_action("accept", [_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE), _pad(JOY_BUTTON_A)])
	_action("fullscreen", [_key(KEY_F11)])
	# Let the left stick move through the pause menu as well as the D-pad.
	var ui_axes := [["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0],
		["ui_left", JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_AXIS_LEFT_X, 1.0]]
	for entry in ui_axes:
		var ev := _axis(entry[1], entry[2])
		if InputMap.has_action(entry[0]) and not InputMap.action_has_event(entry[0], ev):
			InputMap.action_add_event(entry[0], ev)


# ------------------------------------------------------------- environment

func _setup_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.48, 0.56)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	var forward_plus := not OS.has_feature("mobile")   # SSAO, SSR and volumetric fog are Forward+ only
	env.ssao_enabled = forward_plus
	env.ssao_intensity = 1.2
	env.ssr_enabled = forward_plus
	env.ssr_max_steps = 48

	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.62, 0.72)
	env.fog_density = 0.0035 * FOG_K
	env.fog_sky_affect = 0.0

	env.volumetric_fog_enabled = forward_plus
	env.volumetric_fog_density = 0.01
	env.volumetric_fog_albedo = Color(1.0, 0.88, 0.9)
	env.volumetric_fog_emission = Color(0.05, 0.025, 0.05)
	env.volumetric_fog_length = 64.0

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.03

	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Moonlight from the pink moon painted in the sky.
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.86, 0.74, 1.0)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	moon.transform = Transform3D(Basis.looking_at(Vector3(0.35, -0.32, 1.0), Vector3.UP), Vector3.ZERO)
	add_child(moon)


## Each area can ask for its own air: fog colour, density and ambient light.
## How much of each area's fog to keep. Lower is clearer; phones see a little further still.
const FOG_K := 0.5
const FOG_K_PHONE := 0.42
const VOL_K := 0.55

func set_atmosphere(fog_color: Color, density: float, ambient: Color, vol_density: float) -> void:
	density *= FOG_K_PHONE if OS.has_feature("mobile") else FOG_K
	vol_density *= VOL_K
	var tw := create_tween().set_parallel(true)
	tw.tween_property(env, "fog_light_color", fog_color, 5.0)
	tw.tween_property(env, "fog_density", density, 5.0)
	tw.tween_property(env, "ambient_light_color", ambient, 5.0)
	tw.tween_property(env, "volumetric_fog_density", vol_density, 5.0)


## Each wing's colour grade on the film layer, from WING_LOOK in level_base.gd:
## how the darks and the lights are tinted, and how rich the colour is.
func set_grade(shadow: Color, high: Color, sat: float) -> void:
	if film_mat == null:
		return
	var tw := create_tween().set_parallel(true)
	var from_s: Variant = film_mat.get_shader_parameter("shadow_tint")
	var from_h: Variant = film_mat.get_shader_parameter("high_tint")
	var s0: Color = from_s if from_s is Color else Color(0.96, 0.9, 1.1)
	var h0: Color = from_h if from_h is Color else Color(1.06, 0.99, 0.9)
	tw.tween_method(func(c: Color) -> void: film_mat.set_shader_parameter("shadow_tint", c), s0, shadow, 2.0)
	tw.tween_method(func(c: Color) -> void: film_mat.set_shader_parameter("high_tint", c), h0, high, 2.0)
	film_mat.set_shader_parameter("saturation", sat)


func _setup_film() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	film_rect = ColorRect.new()
	film_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	film_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_mat = ShaderMaterial.new()
	film_mat.shader = load("res://shaders/film.gdshader")
	film_rect.material = film_mat
	layer.add_child(film_rect)


func _set_quality(on: bool) -> void:
	high_quality = on
	# SSR, SSAO and volumetric fog only exist on the Forward+ renderer, never on phones.
	var fx := on and not OS.has_feature("mobile")
	env.ssr_enabled = fx
	env.volumetric_fog_enabled = fx
	env.ssao_enabled = fx
	moon.shadow_enabled = on
	if OS.has_feature("mobile"):
		# Phones: plain film pass, small sky lighting, no glow blur chain.
		film_mat.set_shader_parameter("lite", true)
		env.sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.glow_enabled = false


# ---------------------------------------------------------------------- UI

func _label_settings(size: int, color: Color) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, int(size / 5.0))
	ls.outline_color = Color(0.12, 0.05, 0.12, 0.85)
	ls.shadow_size = 6
	ls.shadow_color = Color(0.2, 0.05, 0.15, 0.35)
	return ls


func _full_rect_control(parent: Node) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	var root := _full_rect_control(hud_layer)

	subtitle = Label.new()
	subtitle.label_settings = _label_settings(24, Color(1.0, 0.86, 0.78))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle.anchor_left = 0.12
	subtitle.anchor_right = 0.88
	subtitle.offset_left = 0
	subtitle.offset_right = 0
	subtitle.offset_top = -150
	subtitle.offset_bottom = -70
	subtitle.modulate.a = 0.0
	root.add_child(subtitle)

	prompt_label = Label.new()
	prompt_label.label_settings = _label_settings(20, Color(0.78, 0.95, 0.9))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -300
	prompt_label.offset_right = 300
	prompt_label.offset_top = 40
	prompt_label.offset_bottom = 80
	prompt_label.visible = false
	root.add_child(prompt_label)

	card_label = Label.new()
	card_label.label_settings = _label_settings(30, Color(1.0, 0.86, 0.72))
	card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card_label.offset_left = -500
	card_label.offset_right = 500
	card_label.offset_top = 90
	card_label.offset_bottom = 200
	card_label.modulate.a = 0.0
	root.add_child(card_label)

	# A tiny soft dot in the middle so you know where you are looking.
	var dot := ColorRect.new()
	dot.color = Color(1, 0.95, 0.9, 0.35)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -2
	dot.offset_right = 2
	dot.offset_top = -2
	dot.offset_bottom = 2
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dot)


func _build_title() -> void:
	title_layer = CanvasLayer.new()
	title_layer.layer = 20
	add_child(title_layer)
	title_root = _full_rect_control(title_layer)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.1, 0.04, 0.12, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -400
	box.offset_right = 400
	box.offset_top = -120
	box.offset_bottom = 120
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	title_root.add_child(box)

	var title := Label.new()
	title.text = "MEDDOWRUN"
	title.label_settings = _label_settings(56, Color(1.0, 0.72, 0.55))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := Label.new()
	title_sub = sub
	sub.text = "Emerge. Unfold. Float to Meadow Run."
	sub.label_settings = _label_settings(24, Color(0.82, 0.74, 1.0))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var credit := Label.new()
	credit.text = "A fan tribute to GLUMLOT's The Fold · made by Emmanuel · not affiliated"
	credit.label_settings = _label_settings(16, Color(0.7, 0.66, 0.82))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(credit)

	var credit2 := Label.new()
	credit2.text = "\"Midcentury Modern Couch Set\" by beeclark (Sketchfab), CC BY 4.0, recoloured · full credits in CREDITS.txt"
	credit2.label_settings = _label_settings(12, Color(0.62, 0.58, 0.72))
	credit2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(credit2)

	# What the music finder found, so a missing or misnamed music folder is easy to spot.
	var music_line := Label.new()
	music_line.text = str(music.get("status")) if music != null else ""
	music_line.label_settings = _label_settings(12, Color(0.85, 0.8, 0.6))
	music_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	music_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	music_line.custom_minimum_size = Vector2(560, 0)
	box.add_child(music_line)

	box.offset_top = -260
	box.offset_bottom = 260
	title_menu = VBoxContainer.new()
	title_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	title_menu.add_theme_constant_override("separation", 8)
	box.add_child(title_menu)

	var press := Label.new()
	press.name = "Press"
	press.text = "Arrows or stick to choose, Enter or A to go"
	title_press = press
	press.label_settings = _label_settings(16, Color(0.78, 0.95, 0.9))
	press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(press)

	var tw := press.create_tween().set_loops()
	tw.tween_property(press, "modulate:a", 0.45, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(press, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)


## The title menu: carry on, start over, or go back to any wing you have reached.
func _fill_title_menu() -> void:
	for c in title_menu.get_children():
		c.queue_free()
	var first: Button = null
	if reached > 1 or current_level > 1:
		first = _menu_button(title_menu, "Continue · Wing %d, %s" % [current_level, LEVELS[current_level - 1][1]], func() -> void: _begin(current_level))
	var fresh := _menu_button(title_menu, "Begin a new journey" if first != null else "Begin", func() -> void:
		seeds.clear()
		given_seeds.clear()
		tolls.clear()
		reached = 1
		_begin(1))
	if first == null:
		first = fresh
	if reached > 1:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		title_menu.add_child(grid)
		for k in range(1, reached + 1):
			var n := k
			var b := _menu_button(grid, "Wing %d" % k, func() -> void: _begin(n))
			b.custom_minimum_size = Vector2(124, 38)
			b.add_theme_font_size_override("font_size", 16)
			b.tooltip_text = LEVELS[k - 1][1]
	first.call_deferred("grab_focus")


func _menu_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 44)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _build_pause() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 30
	add_child(pause_layer)
	pause_root = Control.new()
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(pause_root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.03, 0.12, 0.7)
	pause_root.add_child(shade)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -200
	box.offset_right = 200
	box.offset_top = -230
	box.offset_bottom = 230
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	pause_root.add_child(box)

	var heading := Label.new()
	heading.text = "Please hold"
	heading.label_settings = _label_settings(34, Color(1.0, 0.72, 0.55))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)

	resume_button = _menu_button(box, "Resume", _resume)
	_menu_button(box, "Return to the title", func() -> void:
		_save()
		get_tree().paused = false
		get_tree().reload_current_scene())
	var film_b := _menu_button(box, "Film look: on", func() -> void: pass)
	film_b.pressed.connect(func() -> void:
		film_rect.visible = not film_rect.visible
		film_b.text = "Film look: " + ("on" if film_rect.visible else "off"))
	var bob_b := _menu_button(box, "Head bob: on", func() -> void: pass)
	bob_b.pressed.connect(func() -> void:
		var on := not bool(player.get("head_bob_enabled"))
		player.set("head_bob_enabled", on)
		bob_b.text = "Head bob: " + ("on" if on else "off"))
	var q_b := _menu_button(box, "", func() -> void: pass)
	q_b.text = "Fog and reflections: " + ("high" if high_quality else "light")
	q_b.pressed.connect(func() -> void:
		_set_quality(not high_quality)
		q_b.text = "Fog and reflections: " + ("high" if high_quality else "light"))
	pause_root.visibility_changed.connect(func() -> void:
		q_b.text = "Fog and reflections: " + ("high" if high_quality else "light"))

	var sens_label := Label.new()
	sens_label.text = "Look speed"
	sens_label.label_settings = _label_settings(18, Color(0.82, 0.74, 1.0))
	sens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sens_label)
	var slider := HSlider.new()
	slider.min_value = 0.4
	slider.max_value = 2.5
	slider.step = 0.05
	slider.value = 1.0
	slider.custom_minimum_size = Vector2(380, 28)
	slider.value_changed.connect(func(v: float) -> void:
		player.set("mouse_sensitivity", 0.0022 * v)
		player.set("stick_sensitivity", 2.2 * v))
	box.add_child(slider)

	_menu_button(box, "Quit", func() -> void: get_tree().quit())
	pause_root.visible = false


func _build_end() -> void:
	end_layer = CanvasLayer.new()
	end_layer.layer = 25
	add_child(end_layer)
	end_root = _full_rect_control(end_layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -460
	box.offset_right = 460
	box.offset_top = -140
	box.offset_bottom = 140
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	end_root.add_child(box)
	var a := Label.new()
	end_title = a
	a.text = "Hold the glow. The warmth endures."
	a.label_settings = _label_settings(32, Color(0.55, 0.3, 0.45))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(a)
	var b := Label.new()
	end_body = b
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = ""
	b.label_settings = _label_settings(22, Color(0.45, 0.35, 0.6))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(b)
	var cr := Label.new()
	cr.text = "Meddowrun is a fan tribute to GLUMLOT's The Fold, made by Emmanuel. Not affiliated with GLUMLOT."
	cr.label_settings = _label_settings(15, Color(0.42, 0.38, 0.55))
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(cr)
	var c := Label.new()
	c.text = "Press Enter or A to return to the title"
	end_hint = c
	c.label_settings = _label_settings(18, Color(0.3, 0.55, 0.5))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(c)
	end_root.visible = false


## On-screen controls for touchscreens (see touch.gd). Added last so it can read the labels above.
func _build_touch() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	touch = TouchScript.new()
	touch.name = "TouchControls"
	touch.set("main", self)
	touch.set("player", player)
	layer.add_child(touch)


## Called by touch.gd when the on-screen controls appear or go away.
func on_touch_mode(on: bool) -> void:
	touch_mode = on
	title_press.text = "Tap a choice" if on else "Arrows or stick to choose, Enter or A to go"
	end_hint.text = "Tap to return to the title" if on else "Press Enter or A to return to the title"
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif state == "playing" and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func request_pause() -> void:
	if state == "playing":
		_pause()


func _is_tap(event: InputEvent) -> bool:
	return event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed


# ------------------------------------------------------------- game states

func _show_title() -> void:
	state = "title"
	title_root.visible = true
	title_root.modulate.a = 1.0
	player.set("input_enabled", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill_title_menu()


func _begin(n := 1) -> void:
	if state != "title":
		return
	if n != current_level or level == null or bool(level.get("exit_started")):
		_spawn_level(n)
	else:
		_place_player()
	state = "playing"
	_save()
	var tw := create_tween()
	tw.tween_property(title_root, "modulate:a", 0.0, 2.5)
	tw.tween_callback(func() -> void: title_root.visible = false)
	player.set("input_enabled", true)
	if not touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	level.call("on_begin")
	_show_card()


# ----------------------------------------------------------- wings and saving

func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	current_level = clampi(int(cf.get_value("game", "level", 1)), 1, LEVELS.size())
	reached = clampi(int(cf.get_value("game", "reached", 1)), current_level, LEVELS.size())
	seeds = cf.get_value("game", "seeds", [])
	given_seeds = cf.get_value("game", "given_seeds", [])
	tolls = cf.get_value("game", "tolls", [])


func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "level", current_level)
	cf.set_value("game", "reached", reached)
	cf.set_value("game", "seeds", seeds)
	cf.set_value("game", "given_seeds", given_seeds)
	cf.set_value("game", "tolls", tolls)
	cf.save(SAVE_PATH)


## Build wing n and put you at its start. The old wing is thrown away first,
## so only one is ever in memory (this matters on phones).
func _spawn_level(n: int) -> void:
	if level != null:
		remove_child(level)
		level.queue_free()
		level = null
	var script := load(LEVELS[n - 1][0]) as GDScript
	level = script.new()
	level.name = "Level%d" % n
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	level.set("main", self)
	level.set("player", player)
	level.set("music", music)
	level.set("sfx", sfx)
	level.set("voice", voice)
	current_level = n
	reached = maxi(reached, n)
	# Each wing starts under the pink moon; an outdoor wing may hide it and bring its own sun.
	moon.visible = true
	moon.light_energy = 0.35
	_apply_tolls()
	add_child(level)
	_place_player()


func _place_player() -> void:
	var at: Vector3 = level.get("start_pos")
	var yaw: float = level.get("start_yaw")
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.call("set_look", yaw)
	level.set("checkpoint", at)
	level.set("checkpoint_yaw", yaw)


## The pieces you gave at thresholds change how the halls treat you from then on.
func _apply_tolls() -> void:
	player.set("gravity_scale", 0.72 if tolls.has("weight") else 1.0)
	if tolls.has("face"):
		player.set_meta("toll_face", true)
	elif player.has_meta("toll_face"):
		player.remove_meta("toll_face")
	var bus := AudioServer.get_bus_index("Steps")
	if bus != -1:
		AudioServer.set_bus_mute(bus, tolls.has("shadow"))


func has_seed(n: int) -> bool:
	return seeds.has(n)


## Gathering a wing's glow. Each glow brightens the one star seed you carry,
## the one you give at the Everhalls. Returns false if you already have it.
func collect_seed(n: int) -> bool:
	if seeds.has(n):
		return false
	seeds.append(n)
	_save()
	sfx.call("rumble")
	show_line("A glow, warm as a held breath. Your star seed burns a little brighter. %d of 9.\nHold the glow. The warmth endures." % seeds.size(), 6.0)
	return true


## The natural Indigo under Thundertop. Everything the Sacred Indigo took comes back.
func restore_tolls() -> bool:
	if tolls.is_empty():
		return false
	tolls.clear()
	_apply_tolls()
	_save()
	return true


func kept_seeds() -> int:
	return seeds.size() - given_seeds.size()


## A short card when a wing begins: its number, its name, and a greeting.
func _show_card() -> void:
	var greet := "Emerge, whoever you are." if tolls.has("name") else "Emerge. You are expected."
	card_label.text = "Wing %d · %s\n%s" % [current_level, LEVELS[current_level - 1][1], greet]
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(card_label, "modulate:a", 1.0, 1.5)
	tw.tween_interval(3.5)
	tw.tween_property(card_label, "modulate:a", 0.0, 2.0)


func _pause() -> void:
	state = "paused"
	get_tree().paused = true
	pause_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_button.grab_focus()


func _resume() -> void:
	state = "playing"
	get_tree().paused = false
	pause_root.visible = false
	if not touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	match state:
		"title":
			# The buttons take Enter, A and taps themselves. If focus was lost, get it back.
			if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") or event.is_action_pressed("accept"):
				if get_viewport().gui_get_focus_owner() == null and title_menu.get_child_count() > 0:
					var b := title_menu.get_child(0) as Control
					if b != null:
						b.grab_focus()
						get_viewport().set_input_as_handled()
		"playing":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_pause()
			elif event is InputEventMouseButton and not touch_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		"paused":
			if event.is_action_pressed("pause") or event.is_action_pressed("back"):
				get_viewport().set_input_as_handled()
				_resume()
		"ended":
			if event.is_action_pressed("accept") or _is_tap(event):
				get_viewport().set_input_as_handled()
				get_tree().paused = false
				get_tree().reload_current_scene()


func _process(_delta: float) -> void:
	# The interact prompt.
	if state == "playing":
		var key_hint := "  ·  Use" if touch_mode else "  ·  E / X"
		if bool(player.get("sitting")):
			prompt_label.text = "Stand up" + key_hint
			prompt_label.visible = true
		else:
			var area: Area3D = player.get("focused_area")
			if area != null:
				prompt_label.text = str(area.get_meta("prompt")) + key_hint
				prompt_label.visible = true
			else:
				prompt_label.visible = false
	else:
		prompt_label.visible = false


# --------------------------------------------------------- talking to you

## The building speaks through ceiling speakers. A chime, then a line.
func announce(text: String, hold := 6.0) -> void:
	sfx.call("chime")
	hold = maxf(hold, float(voice.call("line_length", text, "pa")) + 0.6)
	show_line("“" + text + "”", hold, 0.9)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		voice.call("say", text, null, "pa"))


## A figure speaks: their words on screen, their voice from where they stand.
func speak(who: Node3D, name_text: String, text: String, profile := "hostess", hold := 5.0) -> void:
	var shown := text if name_text == "" else name_text + ": “" + text + "”"
	hold = maxf(hold, float(voice.call("line_length", text, profile)) + 0.4)
	show_line(shown, hold)
	# Gave your voice at a threshold: you still read what figures say, but hear nothing.
	if tolls.has("voice") and profile != "pa":
		return
	voice.call("say", text, who, profile)


## A plain line at the bottom of the screen, for things you notice.
func show_line(text: String, hold := 4.5, delay := 0.0) -> void:
	if subtitle_tween != null and subtitle_tween.is_valid():
		subtitle_tween.kill()
	subtitle_tween = create_tween()
	if subtitle.modulate.a > 0.01:
		subtitle_tween.tween_property(subtitle, "modulate:a", 0.0, 0.4)
	subtitle_tween.tween_interval(delay)
	subtitle_tween.tween_callback(func() -> void: subtitle.text = text)
	subtitle_tween.tween_property(subtitle, "modulate:a", 1.0, 1.2)
	subtitle_tween.tween_interval(hold)
	subtitle_tween.tween_property(subtitle, "modulate:a", 0.0, 2.0)


func _on_interacted(area: Area3D) -> void:
	if area.has_meta("handler"):
		var cb: Callable = area.get_meta("handler")
		if cb.is_valid():
			cb.call()


## Sitting: the music leans in and the edges of the picture go soft.
func sit(anchor: Node3D) -> void:
	player.call("sit_on", anchor)
	music.call("set_sitting", true)
	LevelBase.tween_param(create_tween(), film_mat, "sit_focus", 1.0, 2.5)


func on_player_sit(on: bool) -> void:
	if not on:
		music.call("set_sitting", false)
		LevelBase.tween_param(create_tween(), film_mat, "sit_focus", 0.0, 1.5)


## A choice on screen: a question and up to four answers. The figures and the
## thresholds use it. cb gets the number of the answer picked, from 0.
func _build_choice() -> void:
	choice_layer = CanvasLayer.new()
	choice_layer.layer = 22
	add_child(choice_layer)
	choice_root = _full_rect_control(choice_layer)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.03, 0.12, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice_root.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -330
	box.offset_right = 330
	box.offset_top = -200
	box.offset_bottom = 200
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	choice_root.add_child(box)
	choice_label = Label.new()
	choice_label.label_settings = _label_settings(24, Color(1.0, 0.86, 0.78))
	choice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice_label.custom_minimum_size = Vector2(640, 0)
	box.add_child(choice_label)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 8)
	box.add_child(choice_box)
	choice_root.visible = false


func ask(question: String, options: Array, cb: Callable) -> void:
	if state != "playing":
		return
	state = "choosing"
	player.set("input_enabled", false)
	player.set("velocity", Vector3.ZERO)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	choice_label.text = question
	for c in choice_box.get_children():
		c.queue_free()
	var first: Button = null
	for i in options.size():
		var k := i
		var b := _menu_button(choice_box, str(options[i]), func() -> void:
			choice_root.visible = false
			state = "playing"
			player.set("input_enabled", true)
			if not touch_mode:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			cb.call(k))
		b.custom_minimum_size = Vector2(640, 46)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if first == null:
			first = b
	choice_root.visible = true
	first.call_deferred("grab_focus")


## Fade to white, do something while nobody can see, then fade back.
func fade_through(cb: Callable, out_time := 2.5, in_time := 2.5) -> void:
	var tw := create_tween()
	LevelBase.tween_param(tw, film_mat, "fade_white", 1.0, out_time).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(cb)
	tw.tween_interval(0.4)
	LevelBase.tween_param(tw, film_mat, "fade_white", 0.0, in_time).set_trans(Tween.TRANS_SINE)


## The way out of a wing. First the threshold offers its Sacred Indigo, then the
## building says its line, and you are carried into white and into the next wing.
func level_exit(line := "", walk := true) -> void:
	if state != "playing" or bool(level.get("exit_started")):
		return
	level.set("exit_started", true)
	if current_level >= LEVELS.size():
		return
	_ask_toll(func() -> void: _leave(line, walk))


func _ask_toll(then: Callable) -> void:
	var options: Array = []
	var picks: Array = []
	if seeds.has(current_level) and not given_seeds.has(current_level):
		options.append("Leave this wing's glow in the basin. Your star seed will be a little dimmer at the end.")
		picks.append("seed")
	var offered := 0
	for p in PIECES:
		if not tolls.has(p) and offered < 2:
			options.append(PIECE_TEXT[p])
			picks.append(p)
			offered += 1
	if options.is_empty():
		show_line("The basin is dry. The threshold looks at you for a long moment and lets you through.", 5.0)
		then.call()
		return
	var q := "A threshold, and a basin of Sacred Indigo. It hums. Drink, or leave a glow, before you pass."
	if not seeds.has(current_level):
		q += "\nYou did not gather this wing's glow, so only the cup is offered."
	ask(q, options, func(i: int) -> void:
		var pick: String = picks[i]
		if pick == "seed":
			given_seeds.append(current_level)
			show_line("The glow slips into the basin and goes on ahead of you, like a lamp someone else is carrying.", 5.0)
		else:
			tolls.append(pick)
			_apply_tolls()
			show_line("It tastes of nothing. The room is calm now. Something small and familiar is gone, and you can't remember what.", 5.0)
		_save()
		then.call())


func _leave(line: String, walk: bool) -> void:
	state = "ending"
	player.set("input_enabled", false)
	level.call("on_leave")
	if walk:
		player.set("autowalk", true)
	if line != "":
		if OS.has_feature("mobile") and not bool(voice.call("has_line", line, "pa")):
			sfx.call("chime")
			show_line("“" + line + "”", 5.0, 0.9)
		else:
			announce(line, 5.0)
	var tw := create_tween()
	tw.tween_interval(4.0 if walk else 1.5)
	LevelBase.tween_param(tw, film_mat, "fade_white", 1.0, 5.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		player.set("autowalk", false)
		_spawn_level(current_level + 1)
		_save())
	tw.tween_interval(0.6)
	LevelBase.tween_param(tw, film_mat, "fade_white", 0.0, 3.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		state = "playing"
		player.set("input_enabled", true)
		level.call("on_begin")
		_show_card())


## The two endings of the journey, both reached in the Everhalls.
## "sit": you take the chair and let the tower carry on. "home": you said Meadow Run.
func final_ending(kind: String) -> void:
	if state != "playing" and state != "ending":
		return
	state = "ending"
	player.set("input_enabled", false)
	var kept := kept_seeds()
	if kind == "sit":
		end_title.text = "You sit. The Everhalls hum on without needing you."
		end_body.text = "Back to work. Somewhere Meadow Run is waiting, patient as ever. You gathered %d of the nine glows and kept %d. The journey was the point, and it was a good one." % [seeds.size(), kept]
	else:
		end_title.text = "Meadow Run. You said it, and the Ghoulith carried you."
		if kept >= 6:
			end_body.text = "Your star seed went in bright with %d glows, and the morning comes up gold and loud with birds. The dry has concluded." % kept
		elif kept >= 3:
			end_body.text = "Your star seed went in with %d glows, and a soft dawn opens over the grass. The rest are lighting someone else's way." % kept
		else:
			end_body.text = "Your star seed was dim, only %d glows, so the dawn comes up pale and quiet. It is still home. It is still morning." % kept
	var tw := create_tween()
	tw.tween_interval(2.0)
	LevelBase.tween_param(tw, film_mat, "fade_white", 1.0, 6.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		state = "ended"
		end_root.modulate.a = 0.0
		end_root.visible = true
		create_tween().tween_property(end_root, "modulate:a", 1.0, 3.0))
