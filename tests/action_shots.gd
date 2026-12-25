extends "res://tests/shots.gd"
## Photographs gameplay moments:  xvfb-run godot --rendering-driver opengl3 res://tests/action_shots.tscn -- <outdir>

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
	for id in Arsenal.ORDER:
		Game.give(id, 300)
	var p: Player = main.player
	var road := Vector3(-1056, 0.3, 3100)
	# on foot with a rifle
	await view(road, 0.0, -0.14, 11.0)
	main.population.max_traffic = 0
	Game.weapon = Game.weapons.find("rifle")
	var foe: NPC = main.population.spawn_npc(road + Vector3(1.5, 0, -9), "gang", "serpents")
	foe.state = "idle"
	foe.health = 999.0
	p.lock = foe
	await frames(20)
	p.cooldown = 0.0
	p.attack(true)
	await shot("a_rifle")
	p.lock = null
	foe.queue_free()
	# drive-by
	var car: Vehicle = main.population.spawn_vehicle("grove_regal", road + Vector3(0, 0, -4), 0.0, Color(0.05, 0.5, 0.28))
	await frames(20)
	main.enter_vehicle(car)
	Game.weapon = Game.weapons.find("smg")
	var mark: NPC = main.population.spawn_npc(road + Vector3(-9, 0, -6), "gang", "serpents")
	mark.state = "idle"
	mark.health = 999.0
	p.cam_yaw = PI * 0.3
	p.cam_pitch = -0.2
	await frames(40)
	p.cooldown = 0.0
	p.fire("smg", car.global_position + Vector3(-1.2, 1.3, 0), mark.global_position + Vector3(0, 1.0, 0), [p.get_rid(), car.get_rid()])
	await shot("b_driveby")
	# burning
	mark.queue_free()
	car.health = 100.0
	car.hurt(92.0)
	p.cam_yaw = -0.7
	await frames(3)
	await shot("c_fire")
	car.extinguish()
	car.health = 100.0
	main.exit_vehicle()
	car.queue_free()
	# stunt
	var ramp: Array = Stunts.RAMPS[0]
	var dir := Stunts.forward_of(ramp[2])
	await view(Vector3(ramp[0], 0.3, ramp[1]) - dir * 75.0, ramp[2], -0.15, 17.0)
	var jumper: Vehicle = main.population.spawn_vehicle("falcon_rs", Vector3(ramp[0], 0.3, ramp[1]) - dir * 75.0, ramp[2], Color(0.7, 0.1, 0.08))
	await frames(10)
	main.enter_vehicle(jumper)
	Input.action_press("move_forward")
	for i in 900:
		await get_tree().physics_frame
		if jumper.global_position.y > 3.6:
			break
	p.cam.global_position = jumper.global_position + Vector3(9, 0.5, 3)
	p.cam.look_at(jumper.global_position)
	get_tree().paused = true  # freeze the car mid-air for the photograph
	p.cam.global_position = jumper.global_position + Vector3(8, 0.3, 3)
	p.cam.look_at(jumper.global_position + Vector3(0, -0.6, 0))
	await shot("d_jump")
	get_tree().paused = false
	for i in 600:
		await get_tree().physics_frame
		if main.stunts.last_length > 0.0:
			break
	Input.action_release("move_forward")
	await frames(10)
	await shot("e_stunt_banner")
	main.exit_vehicle()
	# respray booth and banners
	var booth := Vector3(Stunts.SPRAYS[0].x, 0.3, Stunts.SPRAYS[0].y)
	await view(booth + Vector3(0, 0, 14), 0.0, -0.08, 15.0)
	main.hud.banner_t = 0.0
	await shot("f_respray")
	main._knocked_out()
	main.hud.fade = 0.25
	await shot("g_fallen")
	get_tree().quit()
