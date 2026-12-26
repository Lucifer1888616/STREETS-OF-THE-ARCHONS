extends "res://tests/shots.gd"
## The cistern under Redwater:  xvfb-run godot --rendering-driver opengl3 res://tests/vault_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(6)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	var p: Player = main.player
	Game.give("smg", 90)
	main.enter_vault()
	p.cam_pitch = -0.08
	await frames(20)
	main.hud.fade = 0.0
	main.hud.messages.clear()
	await shot("vault_entry")
	p.teleport(Vault.at(Vector3(4, 0.2, -4)))
	p.cam_yaw = -0.25
	p.rotation.y = -0.25
	for i in 3:
		var n: NPC = main.population.spawn_npc(Vault.at(Vector3(1.0 + i * 4.0, 0.3, -15.0)), "gang", "serpents")
		n.armed = true
		n.engage(p)
	await frames(8)
	get_tree().paused = true
	await shot("vault_fight")
	get_tree().paused = false
	for n in main.population.peds:
		if is_instance_valid(n):
			n.queue_free()
	var friend: NPC = main.population.spawn_npc(Vault.at(Vector3(-1.2, 0.3, -20)), "gang", "brotherhood")
	friend.fig.dress({"skin": "5fae8c", "top": "1e6f7a", "pants": "14333d", "accent": "f0c040", "style": "bald", "head": "prism", "cut": "robe", "robe": true})
	for c in friend.get_children():
		if c is Label3D:
			c.free()
	friend.name_tag("Ilvenn", Color(0.4, 0.95, 1.0))
	friend.state = "idle"
	friend.rotation.y = PI
	p.teleport(Vault.at(Vector3(0, 0.2, -17)))
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	await frames(12)
	await shot("vault_prisoner")
	friend.queue_free()
	# the cell, the flooding wheels and Vane
	p.teleport(Vault.at(Vector3(9, 0.2, -10)))
	p.cam_yaw = -0.45
	p.rotation.y = -0.45
	await frames(20)
	await shot("vault_cell")
	Game.mission_active = "m18"
	Game.mission_step = 3
	main.missions._enter_step()
	main.missions.time_left = 30.0
	p.teleport(Vault.at(Vector3(17, 0.2, -2)))
	p.cam_yaw = -0.7
	p.rotation.y = -0.7
	await frames(25)
	await shot("vault_flood")
	main.missions.fail("photograph taken")
	main.vault.set_water(0.0)
	await frames(10)
	main.hud.messages.clear()
	p.teleport(Vector3(1008, 0.3, 2800))
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	for i in 20:
		await frames(10)
	Game.mission_active = "m19"
	Game.mission_step = 3
	main.missions._enter_step()
	p.cam_yaw = 0.42
	p.cam_pitch = -0.05
	await frames(8)
	get_tree().paused = true
	main.hud.fade = 0.0
	main.hud.banner_title = ""
	await shot("vane")
	get_tree().quit()
