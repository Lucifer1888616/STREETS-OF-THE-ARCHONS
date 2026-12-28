extends "res://tests/shots.gd"
## The finale:  xvfb-run godot --rendering-driver opengl3 res://tests/finale_shots.tscn -- <outdir>

func _clean(name: String, keep_banner := false) -> void:
	main.hud.fade = 0.0
	main.hud.messages.clear()
	if not keep_banner:
		main.hud.banner_title = ""
		main.hud.banner_sub = ""
	await frames(2)
	get_tree().paused = true
	await shot(name)
	get_tree().paused = false
	Game.health = Game.max_health()

func _room(id: String, step: int) -> void:
	main.missions.fail("photograph")
	main.enter_room("lattice")
	Game.mission_active = id
	Game.mission_step = step
	main.missions._enter_step()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(11)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	var p: Player = main.player
	var ms: Missions = main.missions
	await view(Lattice.DOOR + Vector3(0, 0, 11), 0.0, 0.1, 13.0)
	await _clean("fin_door")
	_room("m47", 2)
	ms.heard = [2, 3]
	for i in [2, 3]:
		main.lattice.set_heard(i, true)
	p.teleport(Lattice.at(Vector3(0, 0.2, 2)))
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	p.cam_pitch = -0.05
	await frames(20)
	await _clean("fin_thrones")
	_room("m49", 3)
	p.teleport(Lattice.at(Vector3(2, 0.2, -3.5)))
	p.cam_pitch = -0.26
	await frames(14)
	await _clean("fin_nexus")
	ms.fail("photograph")
	await view(Vector3(-960, 0.4, 2580), 0.0, 0.05, 6.8)
	Game.flags["m49_choice"] = 0
	Game.flags["civilians_saved"] = 5
	Game.stats.discernment = 70.0
	Game.mission_active = "m49"
	Game.mission_step = 6
	ms._enter_step()
	await frames(30)
	await _clean("fin_ending", true)
	get_tree().quit()
