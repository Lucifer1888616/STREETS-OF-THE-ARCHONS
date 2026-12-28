extends "res://tests/shots.gd"
## Side contacts at their places:  xvfb-run godot --rendering-driver opengl3 res://tests/contact_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(2)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	for m in Game.missions:
		Game.missions_done.append(m.id)
	for name in ["Mother Nefer", "Coach Amun", "Rosa Ibe", "Captain Oru", "Pilot Sefa", "Teo Okafor"]:
		main._update_contacts()
		var n: NPC = main.contacts[name]
		await view(n.global_position + Vector3(0, 0, 6), 0.0, -0.1, 13.0)
		await frames(20)
		main.hud.fade = 0.0
		main.hud.messages.clear()
		main.player.teleport(n.global_position + Vector3(1.5, 0.2, 1.5))
		main.player.cam_yaw = 0.35
		main.player.cam_pitch = -0.12
		await frames(20)
		get_tree().paused = true
		await shot("contact_" + name.split(" ")[-1])
		get_tree().paused = false
	get_tree().quit()
