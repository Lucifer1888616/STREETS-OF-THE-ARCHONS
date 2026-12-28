extends "res://tests/shots.gd"
## The war of the banners:  xvfb-run godot --rendering-driver opengl3 res://tests/war_shots.tscn -- <outdir>

func _clean(name: String) -> void:
	main.hud.fade = 0.0
	main.hud.messages.clear()
	main.hud.banner_title = ""
	main.hud.banner_sub = ""
	await frames(2)
	get_tree().paused = true
	await shot(name)
	get_tree().paused = false
	Game.health = Game.max_health()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(9)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	var p: Player = main.player
	var ms: Missions = main.missions
	for v in [["m38", 3, "war_battle", Vector3(96, 0.3, 3093), 0.0], ["m39", 3, "war_evacuate", Vector3(288, 0.3, 3186), 0.0]]:
		await view(v[3], v[4], -0.2, 13.0)
		Game.mission_active = v[0]
		Game.mission_step = v[1]
		ms._enter_step()
		p.teleport(v[3])
		await frames(40)
		await _clean(v[2])
		ms.fail("photograph")
		await frames(5)
	await view(Vector3(-664, 0.3, 2984), -PI * 0.5, -0.18, 13.0)
	Game.mission_active = "m41"
	Game.mission_step = 2
	ms._enter_step()
	ms.travelled = 250.0
	for i in 70:
		p.global_position = ms.truck.global_position + Vector3(-11, 0.3, 3)
		p.velocity = Vector3.ZERO
		await frames(1)
		Game.health = Game.max_health()
	p.cam_yaw = -PI * 0.5 + 0.25
	await frames(4)
	await _clean("war_convoy")
	get_tree().quit()
