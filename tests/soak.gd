extends Node
## Random play to shake out crashes:  godot --headless --fixed-fps 60 res://tests/soak.tscn -- <seed>

var main: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	seed(int(args[0]) if not args.is_empty() else 1)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await get_tree().physics_frame
	main.menus.close()
	main.new_game()
	for id in Arsenal.ORDER:
		Game.give(id, 100000)
	var actions := ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump", "crouch", "aim"]
	var places := MapData.PLACES
	for round in 500:
		for a in actions:
			Input.action_release(a)
		if randf() < 0.8:
			Input.action_press("move_forward")
		Input.action_press(actions[randi() % actions.size()])
		var p: Player = main.player
		p.cam_yaw += randf_range(-1.5, 1.5)
		var roll := randf()
		if roll < 0.12:
			var v: Vehicle = main.nearest_vehicle(p.global_position, 60.0)
			if v != null and not p.in_vehicle():
				main.enter_vehicle(v)
		elif roll < 0.17:
			main.toggle_vehicle()
		elif roll < 0.45:
			p.cooldown = 0.0
			Game.weapon = randi() % Game.weapons.size()
			p.attack(randf() < 0.5)
		elif roll < 0.6:
			main.interact()
		elif roll < 0.62:
			main.recruit()
		elif roll < 0.635:
			var q: Vector2 = places[randi() % places.size()].pos
			if p.in_vehicle():
				main.exit_vehicle()
			if not p.in_vehicle():
				main._place_player(Vector3(q.x, maxf(0.0, MapData.height(q.x, q.y)) + 1.0, q.y))
		elif roll < 0.64:
			main.damage(p, 500.0, null)
		elif roll < 0.645:
			main.busted()
		elif roll < 0.655:
			main.save_slot(8)
			main.load_slot(8)
		if main.menus.is_open():
			main.menus.close()
		while main.hud.in_dialogue():
			main.hud.advance_dialogue()
		if main.menus.is_open():
			main.menus.close()
		for f in 12:
			await get_tree().physics_frame
		if round % 100 == 99:
			print("round %d  peds %d  cars %d  wanted %d  nodes %d" % [round + 1, main.population.peds.size(),
				main.population.cars.size(), main.wanted.level, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH % 8))
	print("SOAK OK")
	get_tree().quit()
