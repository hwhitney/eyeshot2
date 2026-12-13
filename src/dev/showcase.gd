extends Node3D
## Developer turntable for reviewing art. Not part of the game flow.
##   --showcase=eyebot [--shot=FILE.png --shot-delay=2]
## Lines up the character in several poses and colours under neutral light.

const Eyebot := preload("res://src/characters/eyebot.gd")
const Grid := preload("res://levels/greybox/grid.gdshader")


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8f9bb5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9cfe6")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-35), 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30, 30)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = Grid
	floor_mat.set_shader_parameter("base", Color("7d8296"))
	floor_mat.set_shader_parameter("line_color", Color("6a6f84"))
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.material_override = floor_mat
	add_child(ground)

	# --showcase=hat --hat=ID [--yaw=DEG] [--focus=N]: one hat on each of the four heads, turned
	# DEG from facing the camera; --focus=N (0..3) moves in on one head.
	if "--showcase=hat" in OS.get_cmdline_user_args():
		var yaw := 0.0
		var one := -1
		for raw: String in OS.get_cmdline_user_args():
			if raw.begins_with("--yaw="):
				yaw = float(raw.substr(6))
			if raw.begins_with("--focus="):
				one = int(raw.substr(8))
		for i in 4:
			var bot := Eyebot.new()
			bot.head = StringName("abce"[i])
			bot.body_color = Color(["5736d9", "ff9a3a", "5eff8f", "ff5e5e"][i])
			bot.hat = Prefs.hat
			bot.position = Vector3(i * 1.0, 0, 0)
			bot.rotation.y = deg_to_rad(180.0 + yaw)
			add_child(bot)
		var study := Camera3D.new()
		add_child(study)
		study.fov = 22.0
		var aim := Vector3(1.5 if one < 0 else one * 1.0, 1.84, 0)
		study.position = aim + Vector3(0, 0.12, 9.5 if one < 0 else 2.9)
		study.look_at(aim)
		study.current = true
		return

	# --showcase=hats: every hat, on each of the four heads in turn.
	if "--showcase=hats" in OS.get_cmdline_user_args():
		var _hat_head := 0
		for raw: String in OS.get_cmdline_user_args():
			if raw.begins_with("--head-shift="):
				_hat_head = int(raw.substr(13))
		var hats: Array = preload("res://src/cosmetics/cosmetics.gd").HATS.keys()
		for i in hats.size():
			var bot := Eyebot.new()
			bot.head = StringName("abce"[(i + _hat_head) % 4])
			bot.body_color = Color(["5736d9", "ff9a3a", "5eff8f", "ff5e5e", "ffce5e"][i % 5])
			bot.hat = hats[i]
			bot.position = Vector3(i * 1.3, 0, 0)
			bot.rotation.y = deg_to_rad(180.0 + 18.0)
			add_child(bot)
			var tag := Label3D.new()
			tag.text = str(hats[i]).to_upper()
			tag.position = bot.position + Vector3(0, 2.72, 0)
			tag.pixel_size = 0.0016
			tag.outline_size = 8
			add_child(tag)
		var hat_cam := Camera3D.new()
		add_child(hat_cam)
		hat_cam.fov = 38.0
		hat_cam.position = Vector3(5.25, 3.6, 8.2)
		hat_cam.look_at(Vector3(5.25, 1.5, -1.0))
		for raw: String in OS.get_cmdline_user_args():
			if raw.begins_with("--focus="):          # --focus=N: close on four hats starting at N
				var n := int(raw.substr(8))
				var mid := Vector3(n * 1.3 + 1.95, 2.02, 0)
				hat_cam.fov = 24.0
				hat_cam.position = mid + Vector3(0.9, 0.25, 6.2)
				hat_cam.look_at(mid)
		hat_cam.current = true
		return

	# The heads players choose from: each stands bare, then wearing glasses,
	# then running. --focus=N (0..3) moves in on one; without it, all four.
	var names := ["VISOR", "BINOCULAR", "DOME", "SLAB"]
	var colours := ["5736d9", "ff9a3a", "5eff8f", "ff5e5e", "ffce5e"]
	var focus := -1
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--focus="):
			focus = int(raw.substr(8))
	for i in 4:
		var x0 := i * 3.6
		var gun: StringName = [&"opiagun", &"tonometer", &"gatling", &"penlight"][i]
		var poses := [[0.0, 0.0, {}], [1.0, 25.0, {"aid": &"glasses", "weapon": gun}], [2.1, -40.0, {"move_speed": 7.5, "weapon": gun}]]
		for pose: Array in poses:
			var bot := Eyebot.new()
			bot.head = StringName("abce"[i])
			bot.body_color = Color(colours[i])
			bot.position = Vector3(x0 + pose[0], 0, 0)
			bot.rotation.y = deg_to_rad(180.0 + pose[1])   # model faces -Z; camera sits at +Z
			add_child(bot)
			for key: String in pose[2]:
				bot.set(key, pose[2][key])
			if pose[0] == 1.0 and "--mark" in OS.get_cmdline_user_args():
				bot.mark(99.0)        # look-dev: the scheduled-inspection outline
		var tag := Label3D.new()
		tag.text = names[i]
		tag.position = Vector3(x0 + 0.5, 2.45, 0)
		tag.pixel_size = 0.004
		tag.outline_size = 8
		add_child(tag)

	var cam := Camera3D.new()
	add_child(cam)
	if focus >= 0:
		cam.fov = 30.0
		cam.position = Vector3(focus * 3.6 + 0.9, 1.75, 4.3)
		cam.look_at(Vector3(focus * 3.6 + 0.9, 1.50, 0))
	else:
		cam.fov = 50.0
		cam.position = Vector3(6.4, 1.6, 9.6)
		cam.look_at(Vector3(6.4, 1.15, 0))
	cam.current = true
