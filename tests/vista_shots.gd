extends "res://tests/shots.gd"
## Views that show walls, ground and the distance:  xvfb-run godot --rendering-driver opengl3 res://tests/vista_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(21)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	await view(Vector3(400, 3.0, 200), 0.0, -0.03, 13.0)
	await shot("w_desert")
	await view(Vector3(0, 5.0, 900), PI, -0.02, 18.5)
	await shot("x_to_city")
	await view(Vector3(-481, 0.3, 3010), -0.5, 0.02, 14.0)
	await shot("y_shops")
	await view(Vector3(-1056, 0.3, 3050), 0.0, -0.1, 11.0)
	await shot("z_houses")
	Game.give("smg", 90)
	await view(Vector3(96, 0.3, 3040), -0.6, -0.08, 9.0)
	await shot("z2_downtown")
	await view(Vector3(-960, 0.3, 2700), 0.0, 0.12, 21.0)
	await shot("z3_night")
	Game.clock = 13.0
	main.sky.apply()
	main.population.max_peds = 0
	main.population.max_traffic = 0
	main.population.max_parked = 0
	await view(Vector3(-1056, 0.3, 3120), 0.0, -0.1, 13.0)
	for c in main.population.cars:
		if is_instance_valid(c):
			c.queue_free()
	for n in main.population.peds:
		if is_instance_valid(n):
			n.queue_free()
	main.street.reset()
	main.player.visible = false
	main.player.set_physics_process(false)
	main.hud.visible = false
	var list := [["ankh_650", Vector3(-2.4, 0.2, 3104), 1.9], ["grove_bmx", Vector3(-4.2, 0.2, 3105), 1.2], ["sun_runner", Vector3(2.0, 0.2, 3101), 2.4],
		["kestrel_scout", Vector3(-5.5, 0.2, 3095), 2.3], ["dune_duster", Vector3(5.0, 0.2, 3091), 2.5]]
	for d in list:
		var v: Vehicle = main.population.spawn_vehicle(d[0], Vector3(-1056 + d[1].x, d[1].y, d[1].z), d[2], Color(0.72, 0.16, 0.12))
		if d[0] == "ankh_650":
			v.driver = "ai"
			v.set_rider(true)
		v.set_physics_process(false)
	await frames(8)
	main.player.cam.look_at_from_position(Vector3(-1057, 2.6, 3110), Vector3(-1056, 0.9, 3099))
	await shot("z4_craft")
	main.player.cam.look_at_from_position(Vector3(-1061, 1.6, 3106.5), Vector3(-1058.6, 0.8, 3104.2))
	await shot("z5_bike")
	get_tree().quit()
