extends "res://tests/shots.gd"
## The Covenant studio:  xvfb-run godot --rendering-driver opengl3 res://tests/studio_room_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(4)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	var p: Player = main.player
	var ms: Missions = main.missions
	await view(Studio.DOOR + Vector3(0, 0, 22), 0.0, 0.22, 13.0)
	await shot("studio_door")
	main.enter_room("studio")
	await frames(10)
	Game.mission_active = "m22"
	Game.mission_step = 3
	ms._enter_step()
	p.teleport(Studio.at(Vector3(-3, 0.2, 14)))
	p.cam_yaw = 0.15
	p.rotation.y = 0.15
	p.cam_pitch = -0.22
	Input.action_press("crouch")
	await frames(150)
	main.hud.fade = 0.0
	main.hud.messages.clear()
	main.hud.banner_title = ""
	await shot("studio_sneak")
	Input.action_release("crouch")
	ms.fail("photograph taken")
	main.enter_room("studio")
	main.hud.banner_title = ""
	main.hud.banner_sub = ""
	Game.give("rifle", 90)
	Game.mission_active = "m24"
	Game.mission_step = 3
	ms._enter_step()
	p.teleport(Studio.at(Vector3(-14, 0.2, -14)))
	p.cam_yaw = 0.85
	p.rotation.y = 0.85
	p.cam_pitch = -0.05
	await frames(20)
	main.hud.fade = 0.0
	main.hud.messages.clear()
	main.hud.banner_title = ""
	await shot("studio_core")
	ms.fail("photograph taken")
	main.enter_room("studio")
	main.hud.banner_title = ""
	main.hud.banner_sub = ""
	Game.mission_active = "m25"
	Game.mission_step = 3
	ms._enter_step()
	p.teleport(Studio.at(Vector3(5, 0.2, -12)))
	p.cam_yaw = 0.42
	p.rotation.y = 0.42
	await frames(30)
	get_tree().paused = true
	main.hud.fade = 0.0
	main.hud.messages.clear()
	main.hud.banner_title = ""
	await shot("studio_marant")
	get_tree().quit()
