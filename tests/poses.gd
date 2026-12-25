extends Node3D
## Side view of every animation mode:  xvfb-run godot --rendering-driver opengl3 res://tests/poses.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.0
	add_child(cam)
	cam.position = Vector3(0, 1.0, 10)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.7, 0.5, 0)
	add_child(light)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.5, 0.56)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.65)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var poses := [["walk", 0.0, 0.0], ["walk", 1.7, 1.2], ["walk", 6.5, 1.3], ["walk", 6.5, 4.5], ["sit", 0.0, 0.0],
		["meditate", 0.0, 0.0], ["crouch", 1.5, 1.0], ["aim", 0.0, 0.0], ["punch", 0.0, 0.0]]
	for i in poses.size():
		var f := Humanoid.new()
		add_child(f)
		f.dress({"top": "1f7a48", "style": "cap"})
		f.position = Vector3(-4.8 + i * 1.2, 0, 0)
		f.rotation.y = -PI * 0.5  # face screen right
		var mode: String = poses[i][0]
		f.phase = poses[i][2]
		if mode == "punch":
			f.punch()
			f.animate(0.15, 0.0, "walk")
		else:
			f.gun.visible = mode == "aim"
			f.animate(0.0, poses[i][1], mode)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0] + "/poses.png")
	get_tree().quit()
