extends "res://tests/shots.gd"
## The Mantid Laboratory:  xvfb-run godot --rendering-driver opengl3 res://tests/lab_shots.tscn -- <outdir>

func _room(id: String, step: int) -> void:
	main.missions.fail("photograph")
	main.enter_room("lab")
	Game.mission_active = id
	Game.mission_step = step
	main.missions._enter_step()

func _clean(name: String) -> void:
	main.hud.fade = 0.0
	main.hud.messages.clear()
	main.hud.banner_title = ""
	main.hud.banner_sub = ""
	await frames(2)
	get_tree().paused = true
	await shot(name)
	get_tree().paused = false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(3)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	var p: Player = main.player
	await view(Lab.DOOR + Vector3(2.0, 0, 13), 0.15, 0.02, 13.0)
	await _clean("lab_door")
	_room("m29", 3)
	p.teleport(Lab.at(Vector3(0.5, 0.2, 2.5)))
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	p.cam_pitch = -0.24
	await frames(30)
	await _clean("lab_copies")
	_room("m30", 2)
	p.teleport(Lab.at(Vector3(0.5, 0.2, 1)))
	p.cam_pitch = -0.1
	await frames(10)
	main.missions._show_t = 0.0
	main.lab.light(main.missions.sequence[0], true)
	await _clean("lab_lamps")
	_room("m31", 3)
	p.teleport(Lab.at(Vector3(3, 0.2, -3)))
	p.cam_pitch = -0.2
	await frames(14)
	await _clean("lab_tutor")
	get_tree().quit()
