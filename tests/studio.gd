extends Node3D
## Neutral-light turntable for checking characters:  xvfb-run godot --rendering-driver opengl3 res://tests/studio.tscn -- <outdir>

const LOOKS := [
	{"skin": "8a5a3c", "top": "1f7a48", "pants": "2b3548", "accent": "d8b23a", "style": "cap", "cut": "tee", "beard": true, "build": 1.08},
	{"skin": "c99a78", "top": "9a1620", "pants": "2a2c22", "accent": "d8b23a", "style": "bandana", "cut": "tank", "tattoo": true},
	{"skin": "e0b898", "top": "4b1f7a", "pants": "17151f", "accent": "c9ccd4", "style": "ponytail", "cut": "tank", "female": true, "hair": "4a2c14"},
	{"skin": "5c3a28", "top": "3d6a9a", "pants": "4a4038", "accent": "e8e4dc", "style": "long", "cut": "jacket", "female": true, "skirt": true},
	{"skin": "a8744e", "top": "c06a30", "pants": "8a7a58", "accent": "22242a", "style": "short", "cut": "tee", "shorts": true, "build": 1.2},
]

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.6, 0.45, 0)
	light.light_energy = 0.8
	add_child(light)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.5, 0.56)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.66, 0.68)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var figures := []
	for i in LOOKS.size():
		var f := Humanoid.new()
		add_child(f)
		f.dress(LOOKS[i])
		f.position.x = -2.4 + i * 1.2
		f.animate(0.0, 0.0)
		figures.append(f)
	for view in [["front", PI, Vector3(0, 0.95, 8), 3.5], ["back", 0.0, Vector3(0, 0.95, 8), 3.5], ["faces", PI, Vector3(0, 1.6, 8), 1.2], ["quarter", PI * 0.75, Vector3(0, 1.45, 8), 1.9]]:
		for f in figures:
			f.rotation.y = view[1]
		cam.position = view[2]
		cam.size = view[3]
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/studio_%s.png" % [out, view[0]])
	get_tree().quit()
