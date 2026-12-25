extends "res://tests/shots.gd"
## Photographs the 0.8 features:  xvfb-run godot --rendering-driver opengl3 res://tests/new_shots.tscn -- <outdir>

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
	# modified car at night
	var road := Vector3(-1056, 0.3, 3100)
	await view(road + Vector3(-4, 0, 4), -0.55, -0.2, 21.0)
	var v: Vehicle = main.population.spawn_vehicle("harbor_saloon", road + Vector3(0, 0, -1), 0.4, Color(0.3, 0.1, 0.45))
	for m in [["spoiler", true], ["wheels", "lowrider"], ["neon", "35ff9a"]]:
		v.set_mod(m[0], m[1])
	await frames(12)
	await shot("m_modded")
	v.queue_free()
	# bounce contest
	await view(Vector3(-816, 0.3, 3190), 0.0, -0.2, 16.0)
	var low: Vehicle = main.population.spawn_vehicle("grove_regal", Vector3(-816, 0.4, 3192), PI * 0.5, Color(0.05, 0.5, 0.28))
	await frames(6)
	main.enter_vehicle(low)
	p.cam_yaw = 0.0
	Game.money = 500
	main.minigames.start_lowrider()
	for i in 600:
		await get_tree().physics_frame
		if main.minigames.t > 2.6:
			break
	get_tree().paused = true
	await shot("n_bounce")
	get_tree().paused = false
	main.minigames.stop()
	main.exit_vehicle()
	low.queue_free()
	# parachute
	await view(Vector3(-960, 0.3, 2700), 0.0, -0.25, 17.5)
	p.teleport(Vector3(-960, 60.0, 2700))
	p.drop_from(Vector3.ZERO)
	await frames(8)
	p.open_chute()
	for i in 90:
		await get_tree().physics_frame
	get_tree().paused = true
	p.cam.global_position = p.global_position + Vector3(3.0, 4.0, 11.0)
	p.cam.look_at(p.global_position + Vector3(0, 1.5, -4))
	await shot("o_chute")
	get_tree().paused = false
	p.fold_chute()
	# phone and casino
	await view(road, 0.0, -0.12, 12.0)
	main.phone.ring(main.phone.calls[1])
	for i in 200:
		await get_tree().physics_frame
	await shot("p_phone")
	main.phone.reset()
	var a: Vector2 = MapData.place("amethyst").pos
	await view(Vector3(a.x, 0.3, a.y + 30), 0.0, 0.05, 20.5)
	Game.money = 500
	main.deal()
	main.casino_menu()
	await shot("q_casino")
	get_tree().paused = false
	get_tree().quit()
