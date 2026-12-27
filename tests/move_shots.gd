extends "res://tests/shots.gd"
## Movement poses side by side:  xvfb-run godot --rendering-driver opengl3 res://tests/move_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	await view(Vector3(-1056, 0.3, 3060), 0.0, -0.08, 10.0)
	var p: Player = main.player
	p.fig.visible = false
	get_tree().paused = true
	var names := ["run", "jump", "land", "hang", "kick", "punch", "strafe"]
	for i in names.size():
		var f := Humanoid.new()
		add_child(f)
		f.dress(p.look)
		f.global_position = Vector3(-1060.5 + i * 1.5, p.global_position.y, 3056.0)
		f.rotation.y = -PI * 0.55
		f.phase = 1.5
		var mode: String = "walk"
		var speed := 0.0
		match names[i]:
			"run": speed = 7.0
			"jump", "land", "hang": mode = names[i]
			"kick": f.kick(); f.kick_t = 0.21
			"punch": f.punch(true); f.punch_t = 0.15
			"strafe": speed = 2.4; f.move_angle = PI * 0.5; mode = "aim"
		f.animate(0.0, speed, mode)
	var cam := Camera3D.new()
	cam.fov = 48.0
	add_child(cam)
	cam.global_position = Vector3(-1056, p.global_position.y + 1.5, 3065.0)
	cam.look_at(Vector3(-1056, p.global_position.y + 0.9, 3056.0))
	cam.current = true
	main.hud.visible = false
	await shot("moves")
	get_tree().quit()
