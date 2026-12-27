extends "res://tests/shots.gd"
## Riders from the side:  xvfb-run godot --rendering-driver opengl3 res://tests/seat_shots.tscn -- <outdir>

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
	var road := Vector3(-1056, 0.4, 3120)
	await view(road + Vector3(-12, 0, 0), 0.0, -0.15, 13.0)
	main.player.fig.visible = false
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.current = true
	main.hud.visible = false
	for id in ["ankh_650", "serpent_chopper", "falcon_superbike", "locust_dirt_250", "grove_bmx", "lotus_tourer", "boardwalk_buggy", "harbor_saloon"]:
		var v: Vehicle = main.population.spawn_vehicle(id, road, 0.0)
		v.driver = "player"
		v.set_rider(true)
		v.driver = ""
		await frames(20)
		get_tree().paused = true
		var car: bool = v.cls() == "car"
		cam.global_position = road + (Vector3(-2.6, 2.4, -2.6) if car else Vector3(-3.6, 1.3, -0.4))
		cam.look_at(road + Vector3(0, 0.95 if car else 0.75, 0))
		await shot("seat_" + id)
		if not car:  # the other side, rolling, feet on the pegs
			get_tree().paused = false
			v.driver = "player"
			v.speed = 6.0
			v.pose_rider()
			get_tree().paused = true
			cam.global_position = road + Vector3(3.6, 1.3, -0.4)
			cam.look_at(road + Vector3(0, 0.75, 0))
			v.driver = ""
			await shot("right_" + id)
		get_tree().paused = false
		v.queue_free()
		await frames(5)
	# a passenger behind
	var bike: Vehicle = main.population.spawn_vehicle("ankh_650", road, 0.0)
	await frames(5)
	main.enter_vehicle(bike)
	var friend: NPC = main.population.spawn_npc(road + Vector3(1, 0, 0), "gang", "brotherhood")
	friend.kind = "ally"
	friend.board_ride(bike, 0)
	await frames(30)
	main.player.fig.visible = false
	get_tree().paused = true
	cam.current = true
	cam.global_position = bike.global_position + Vector3(-3.6, 1.4, 0)
	cam.look_at(bike.global_position + Vector3(0, 0.9, 0))
	await shot("seat_pillion")
	get_tree().paused = false
	main.exit_vehicle()
	bike.queue_free()
	friend.queue_free()
	var at := Vector3(-1045, road.y - 0.3, 3120)
	main.street.spawn_group("bench", at)
	await frames(90)
	get_tree().paused = true
	cam.current = true
	cam.global_position = at + Vector3(-2.6, 1.2, -2.0)
	cam.look_at(at + Vector3(0.3, 0.6, 0))
	await shot("bench")
	get_tree().quit()
