extends "res://tests/shots.gd"
## The sky and the archive:  xvfb-run godot --rendering-driver opengl3 res://tests/sky_shots.tscn -- <outdir>

func _clean(name: String) -> void:
	main.hud.fade = 0.0
	main.hud.messages.clear()
	main.hud.banner_title = ""
	main.hud.banner_sub = ""
	await frames(3)
	get_tree().paused = true
	await shot(name)
	get_tree().paused = false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	var p: Player = main.player
	var ms: Missions = main.missions
	await view(Archive.door() + Vector3(0, 0, 9), 0.0, 0.05, 13.0)
	await _clean("sky_door")
	main._place_player(Vector3(0, 30, -4050))
	var skiff: Vehicle = main.population.spawn_vehicle("vaelith_skiff", Vector3(0, 100, -4050), 0.0)
	await frames(10)
	main.enter_vehicle(skiff)
	Game.mission_active = "m34"
	Game.mission_step = 2
	ms._enter_step()
	ms.round_no = 3
	ms._next_ring()
	skiff.global_position = ms.marker + Vector3(6, -4, 34)
	p.cam_pitch = -0.06
	await frames(12)
	skiff.global_position = ms.marker + Vector3(6, -4, 34)
	await _clean("sky_ring")
	ms.fail("photograph")
	await frames(3)
	Game.mission_active = "m35"
	Game.mission_step = 2
	main.enter_vehicle(skiff)
	skiff.global_position = Vector3(0, 250, -3940)
	ms._enter_step()
	main.sky_war.drones[0].home = Vector3(-6, 252, -3975)
	main.sky_war.drones[1].home = Vector3(16, 262, -3995)
	await frames(10)
	skiff.global_position = Vector3(0, 250, -3940)
	skiff.velocity = Vector3.ZERO
	skiff.rotation.y = 0.0
	p.cam_yaw = 0.0
	p.cam_pitch = -0.1
	await frames(6)
	main.sky_war.fire(skiff)
	await _clean("sky_drones")
	ms.fail("photograph")
	main.exit_vehicle()
	skiff.queue_free()
	await frames(5)
	main.enter_room("archive")
	await frames(10)
	Game.mission_active = "m36"
	Game.mission_step = 3
	ms._enter_step()
	ms.heard = [0]
	main.archive.set_heard(0, true)
	p.teleport(Archive.at(Vector3(0, 0.2, 6)))
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	p.cam_pitch = -0.02
	await frames(20)
	await _clean("sky_archive")
	get_tree().quit()
