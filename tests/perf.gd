extends "res://tests/shots.gd"
## What a frame costs, by part:  xvfb-run godot --rendering-driver opengl3 res://tests/perf.tscn

func cost() -> Array:
	await frames(3)
	await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	for place in [["grove", Vector3(-960, 0.4, 2976), 0.0], ["downtown", Vector3(96, 0.4, 3072), 0.6], ["crown", Vector3(2880, 0.4, -2688), 0.3]]:
		await view(place[1], place[2], -0.12, 13.0)
		await frames(150)
		get_tree().paused = true
		var all: Array = await cost()
		print("PERF %s all  calls=%d tris=%d  peds=%d cars=%d chunks=%d" % [place[0], all[0], all[1], main.population.peds.size(), main.population.cars.size(), main.streamer.get_child_count()])
		var groups := {"people": main.population.peds, "cars": main.population.cars, "city": [main.streamer], "landmarks": [main.landmarks],
			"labels": main.find_children("*", "Label3D", true, false), "backdrop": [main.sky.backdrop]}
		for name in groups:
			var hidden: Array = groups[name].filter(func(n): return is_instance_valid(n) and n.visible)
			for n in hidden:
				n.visible = false
			var without: Array = await cost()
			for n in hidden:
				n.visible = true
			print("PERF %s %-9s calls=%d tris=%d" % [place[0], name, all[0] - without[0], all[1] - without[1]])
		var sun: DirectionalLight3D = main.sky.sun
		var had := sun.shadow_enabled
		sun.shadow_enabled = false
		var flat: Array = await cost()
		sun.shadow_enabled = had
		print("PERF %s shadows(%s) calls=%d tris=%d" % [place[0], had, all[0] - flat[0], all[1] - flat[1]])
		print("PERF %s logic ms: physics=%.2f process=%.2f" % [place[0], Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		get_tree().paused = false
	get_tree().quit()
