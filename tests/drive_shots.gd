extends "res://tests/shots.gd"
## Wheelie, burnout and slide:  xvfb-run godot --rendering-driver opengl3 res://tests/drive_shots.tscn -- <outdir>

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
	await view(road + Vector3(-4, 0, 0), 0.0, -0.15, 13.0)
	var p: Player = main.player
	var bike: Vehicle = main.population.spawn_vehicle("ankh_650", road, 0.0)
	await frames(10)
	main.enter_vehicle(bike)
	await frames(20)
	Input.action_press("move_forward")
	await frames(60)
	Input.action_press("crouch")
	await frames(80)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	get_tree().paused = true
	cam.global_position = bike.global_position + Vector3(-5.5, 1.3, 0.5)
	cam.look_at(bike.global_position + Vector3(0, 0.9, 0))
	cam.current = true
	main.hud.visible = false
	await shot("wheelie")
	get_tree().paused = false
	Input.action_release("crouch")
	Input.action_release("move_forward")
	main.exit_vehicle()
	bike.queue_free()
	await frames(20)
	p.teleport(road + Vector3(-4, 0, -60))
	var car: Vehicle = main.population.spawn_vehicle("harbor_saloon", road + Vector3(0, 0, -60), 0.0)
	await frames(10)
	main.enter_vehicle(car)
	await frames(30)
	Input.action_press("jump")
	Input.action_press("move_forward")
	Input.action_press("move_left")
	await frames(120)
	get_tree().paused = true
	cam.global_position = car.global_position + Vector3(6.5, 4.0, 6.0)
	cam.look_at(car.global_position + Vector3(0, 0.3, 0))
	cam.current = true
	await shot("doughnut")
	get_tree().quit()
