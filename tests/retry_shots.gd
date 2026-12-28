extends "res://tests/shots.gd"
## The retry prompt and the mission log:  xvfb-run godot --rendering-driver opengl3 res://tests/retry_shots.tscn -- <outdir>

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
	for m in Game.missions:
		if int(m.chapter) < 7:
			Game.missions_done.append(m.id)
	await view(Vector3(-1040, 0.4, 3040), 0.0, -0.1, 13.0)
	main.missions.start("m38")
	await frames(3)
	while main.hud.in_dialogue():
		main.hud.advance_dialogue()
		await frames(1)
	main.missions.fail("you were knocked out")
	await frames(20)
	main.hud.fade = 0.0
	await shot("retry_prompt")
	main.menus.pause_menu()
	main.menus.mission_log()
	await frames(5)
	await shot("mission_log")
	get_tree().quit()
