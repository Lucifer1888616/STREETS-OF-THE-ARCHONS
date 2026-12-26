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
	get_tree().quit()
