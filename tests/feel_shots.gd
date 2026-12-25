extends "res://tests/shots.gd"
## Photographs the newer mechanics:  xvfb-run godot --rendering-driver opengl3 res://tests/feel_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(3)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	for id in Arsenal.ORDER:
		Game.give(id, 120)
	var p: Player = main.player
	var road := Vector3(-1056, 0.3, 3100)
	await view(road, 0.0, -0.14, 13.0)
	main.population.max_traffic = 0
	# wheel
	Game.weapon = 2
	p.wheel_open = true
	p.wheel_vec = Vector2(0.9, 0.5)
	await shot("h_wheel")
	p.wheel_open = false
	# lock-on marker
	var foe: NPC = main.population.spawn_npc(road + Vector3(1.0, 0, -7), "gang", "serpents")
	foe.state = "idle"
	foe.full = 80.0
	foe.health = 40.0
	p.lock = foe
	await frames(12)
	await shot("i_lockon")
	p.lock = null
	foe.queue_free()
	# walking to a car door
	var car: Vehicle = main.population.spawn_vehicle("grove_regal", road + Vector3(3.0, 0, -5), 0.0, Color(0.05, 0.5, 0.28))
	await frames(5)
	main.swing_door(car)
	p.cam_yaw = -0.5
	for i in 3:
		await get_tree().physics_frame
	get_tree().paused = true
	await shot("j_door")
	get_tree().paused = false
	car.queue_free()
	# sigil
	var s: Dictionary = main.sigils.spots[1]
	await view(s.pos + Vector3(-3.0, 0.3, 0.3), -PI * 0.5, -0.12, 14.0)
	main.player.global_position = s.pos + Vector3(-1.4, 0.2, 0)
	main.sigils.current = 1
	main.sigils.progress = 0.6
	await frames(2)
	await shot("k_sigil")
	main.sigils.paint(1)
	await shot("l_painted")
	get_tree().quit()
