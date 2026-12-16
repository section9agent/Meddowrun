extends SceneTree
## Test driver for Meddowrun. Run with:
##   godot --headless --path . --fixed-fps 60 --script tools/test_wing.gd -- --wing N [--phone] [--solve]
## Opens wing N the way the title menu does, walks into every area, presses every
## "Use" spot, fires every trigger, then takes the exit and checks the next wing loads.

var main: Node
var wing := 1
var choices_answered := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--wing")
	if i >= 0 and i + 1 < args.size():
		wing = int(args[i + 1])
	quick = args.has("--quick")
	if args.has("--shots"):
		shots = args[args.find("--shots") + 1]
		DirAccess.make_dir_recursive_absolute(shots)
	_run.call_deferred()


func mark(s: String) -> void:
	print("@@ [wing %d] %s" % [wing, s])


var quick := false
var shots := ""


func shot(name: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/w%d%s_%s.png" % [shots, wing, "p" if OS.get_cmdline_user_args().has("--phone") else "", name])


func frames(n: int) -> void:
	if quick:
		n = maxi(1, n / 6)
	for k in n:
		await process_frame
		_answer_choices()


func _answer_choices() -> void:
	if main == null or str(main.get("state")) != "choosing":
		return
	var box: Node = main.get("choice_box")
	for c in box.get_children():
		if c is Button and not c.is_queued_for_deletion():
			choices_answered += 1
			(c as Button).pressed.emit()
			return


func _all(n: Node, out: Array) -> void:
	for c in n.get_children():
		out.append(c)
		_all(c, out)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://meddowrun.cfg"))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	mark("title up, phone=%s renderer=%s" % [OS.get_cmdline_user_args().has("--phone"),
		ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	main.call("_begin", wing)
	if quick:
		(main.get("title_root") as Control).visible = false
	await frames(30)
	var lvl: Node = main.get("level")
	mark("built: %d nodes" % lvl.get_child_count())
	await frames(60 if OS.get_cmdline_user_args().has("--look") else 600)   # intro lines, Emerge/Unfold, music zone
	var player: Node3D = main.get("player")
	await shot("start")
	if OS.get_cmdline_user_args().has("--solve"):
		await solve()
		quit(0)
		return

	# Walk into every area box.
	var areas: Array = lvl.get("areas")
	mark("visiting %d areas" % areas.size())
	for a in areas:
		var box: AABB = a[1]
		var p := box.get_center()
		p.y = box.position.y + 0.6
		player.global_position = p
		player.set("velocity", Vector3.ZERO)
		await frames(20)
		await shot("area_%s" % str(a[0]).replace(" ", "_"))

	if OS.get_cmdline_user_args().has("--look"):
		mark("RESULT drew start + %d areas" % areas.size())
		quit(0)
		return

	# Fire every trigger, with the exit blocked so it cannot end the wing early.
	lvl.set("exit_started", true)
	var nodes: Array = []
	_all(lvl, nodes)
	var trig := 0
	var skip_trig := OS.get_cmdline_user_args().has("--no-trig")
	var skip_use := OS.get_cmdline_user_args().has("--no-use")
	var ua := OS.get_cmdline_user_args()
	var lo := int(ua[ua.find("--lo") + 1]) if ua.has("--lo") else 0
	var hi := int(ua[ua.find("--hi") + 1]) if ua.has("--hi") else 99999
	for n in nodes:
		if skip_trig:
			break
		if is_instance_valid(n) and n is Area3D and (n as Area3D).collision_mask == 1 \
				and (n as Area3D).body_entered.get_connections().size() > 0:
			player.global_position = (n as Area3D).global_position
			(n as Area3D).body_entered.emit(player)
			trig += 1
			await frames(5)
	mark("fired %d triggers" % trig)
	lvl.set("exit_started", false)

	# Show the glow, then press every Use spot (twice, so two-step puzzles move on).
	lvl.call("reveal_seed")
	nodes.clear()
	_all(lvl, nodes)
	var used := 0
	var idx := -1
	for pass_i in (0 if skip_use else 2):
		idx = -1
		for n in nodes:
			if is_instance_valid(n) and n is Area3D and n.has_meta("handler"):
				idx += 1
				if idx < lo or idx > hi:
					continue
			if not is_instance_valid(n) or not (n is Area3D) or not n.has_meta("handler"):
				continue
			if str(main.get("state")) != "playing" or lvl.get("exit_started"):
				break
			player.global_position = (n as Area3D).global_position + Vector3(0, -0.8, 0.8)
			main.call("_on_interacted", n)
			used += 1
			await frames(8)
			if player.get("sitting"):
				player.call("stand_up")
				await frames(4)
	mark("pressed %d Use spots, answered %d choices, glows=%s" % [used, choices_answered, str(main.get("seeds"))])
	await frames(120)
	var ua2 := OS.get_cmdline_user_args()
	if ua2.has("--seed"):
		main.call("collect_seed", wing)
	if ua2.has("--wait"):
		await frames(int(ua2[ua2.find("--wait") + 1]))

	if wing < 9:
		lvl = main.get("level")
		lvl.set("exit_started", false)
		mark("taking the exit")
		if quick:
			Engine.time_scale = 8.0
		main.call("level_exit", "", true)
		for k in 60 * 40:
			await process_frame
			_answer_choices()
			if int(main.get("current_level")) == wing + 1:
				break
		if int(main.get("current_level")) == wing + 1:
			await frames(120)
			mark("RESULT next wing %d loaded OK" % (wing + 1))
		else:
			mark("RESULT exit did NOT reach wing %d (state=%s)" % [wing + 1, main.get("state")])
	else:
		if quick:
			Engine.time_scale = 8.0
		for kind in ["sit", "home"]:
			main.set("state", "playing")
			main.call("final_ending", kind)
			await frames(60 * 12 if not quick else 60 * 9)
			mark("ending %s -> state=%s" % [kind, main.get("state")])
		mark("RESULT endings ran")
	quit(0)


# ------------------------------------------------------------- puzzle solving

func area_under(n: Node) -> Area3D:
	for c in n.get_children():
		if c is Area3D and c.has_meta("handler"):
			return c
	return null


func area_by_prompt(lvl: Node, prompt: String) -> Area3D:
	var all: Array = []
	_all(lvl, all)
	for n in all:
		if is_instance_valid(n) and n is Area3D and str(n.get_meta("prompt", "")) == prompt:
			return n
	return null


func press(a: Area3D) -> void:
	if a == null:
		mark("SOLVE missing a Use spot")
		return
	main.get("player").global_position = a.global_position + Vector3(0, -0.8, 0.8)
	main.call("_on_interacted", a)
	await frames(6)


## Turn a dial (by pressing it) until it shows the wanted setting.
func set_dial(d: Node, want: int) -> void:
	for k in 8:
		if int(d.get_meta("value")) == want:
			return
		await press(area_under(d))


func solve() -> void:
	var lvl: Node = main.get("level")
	match wing:
		1:
			var lamps: Array = lvl.get("niche_lamps")
			for i in 3:
				for k in 6:
					if int(lvl.get("niche_colors")[i]) == int(lvl.LAMP_TARGET[i]):
						break
					await press(area_under(lamps[i]))
			await frames(400)
			mark("SOLVE niche_solved=%s blocker_gone=%s" % [lvl.get("niche_solved"), lvl.get("niche_blocker") == null])
		2:
			var sw: Array = lvl.get("switches")
			for i in sw.size():
				await set_dial(sw[i], lvl.SWITCH_ANSWER[i])
		3:
			var sl: Array = lvl.get("sluices")
			for i in sl.size():
				await set_dial(sl[i], lvl.SLUICE_ANSWER[i])
			await frames(700)
		4:
			for g in lvl.get("gates"):
				await set_dial(g, 1)
			await frames(750)
		5:
			await press(area_by_prompt(lvl, "Open the lilac drawer"))
			# She moves upstairs while you're up there and not looking at her.
			main.get("player").global_position = Vector3(-11.5, 6.2, -46.0)
			await frames(120)
			mark("SOLVE receptionist upstairs=%s" % lvl.get("rec_upstairs"))
			lvl.call("_talk_receptionist")
			await frames(240)
		6:
			var plates: Dictionary = lvl.get("plates")
			for k in plates:
				await set_dial(plates[k], int(lvl.SLEEPERS[k]))
			mark("SOLVE plates solved=%s" % lvl.get("solved"))
			lvl.call("_talk_elder")
			await frames(300)
		7:
			for c in lvl.SONG:
				await press(area_by_prompt(lvl, "Light the %s window" % str(c).to_lower()))
				await frames(30)
			await frames(500)
		8:
			for g in lvl.get("ghouliths"):
				await press(area_under(g))
			await frames(500)
		9:
			var dn: Array = lvl.get("dial_nodes")
			for i in dn.size():
				await set_dial(dn[i], lvl.NAMES.find(lvl.SONG[i]))
			await frames(300)
	var stand := area_by_prompt(lvl, "Take the glow")
	var shown := true
	var sn: Node = lvl.get("seed_node")
	if sn != null:
		shown = sn.visible and not sn.get_meta("hidden", false)
	await press(stand)
	var got: bool = (main.get("seeds") as Array).has(wing)
	mark("RESULT puzzle %s: glow shown=%s, collected=%s" % ["SOLVED" if got else "FAILED", shown, got])
