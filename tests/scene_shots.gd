extends "res://tests/shots.gd"
## Cutscenes, streets and shopfronts:  xvfb-run godot --rendering-driver opengl3 res://tests/scene_shots.tscn -- <outdir>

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
	var j: NPC = main.givers.jacob
	await view(j.global_position + Vector3(0.4, 0.2, 2.6), 0.0, -0.1, 10.0)
	main.hud.say_lines([["Sir Jacob", "Seven years. The Grove kept your mother's porch swept."], ["Moshe Reed", "I saw the rest from the bus."]], Callable())
	await frames(15)
	await shot("r_cutscene")
	main.hud.advance_dialogue()
	await frames(10)
	await shot("s_reverse")
	main.hud.advance_dialogue()
	await view(Vector3(-481, 0.3, 3010), -0.5, 0.02, 14.0)
	await shot("t_shops")
	await view(Vector3(-1056, 0.3, 3050), 0.0, -0.1, 11.0)
	await shot("u_houses")
	main.population.max_peds = 1
	main.street.reset()
	await frames(3)
	var at := Vector3(-1046.8, 0.1, 3032)
	main.street.spawn_group("chat", at)
	main.street.spawn_group("bench", at + Vector3(0, 0, 4))
	main.street.spawn_group("dance", at + Vector3(0, 0, -4.5))
	main.street.spawn_flock(at + Vector3(-3.5, 0, 2))
	main.player.visible = false
	main.player.set_physics_process(false)
	main.hud.visible = false
	for i in 40:
		await get_tree().physics_frame
	main.player.cam.look_at_from_position(at + Vector3(-9.5, 2.7, 1.0), at + Vector3(0, 0.8, 0))
	await shot("v_street")
	get_tree().quit()
