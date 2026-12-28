extends Node
## Every mission, every step: interrupt it by failing, and by saving and loading. Look for
## SCRIPT ERROR in the output.  godot --headless --fixed-fps 60 res://tests/stress.tscn

var main: Node

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func close_all() -> void:
	for i in 12:
		if not main.hud.in_dialogue():
			break
		main.hud.advance_dialogue()
		await frames(1)
	main.menus.close()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(21)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	var args := OS.get_cmdline_user_args()
	var part: int = int(args[0]) if args.size() > 0 else 0
	var parts: int = int(args[1]) if args.size() > 1 else 1
	var all: Array = Game.missions + Game.side_missions
	var checked := 0
	for index in all.size():
		if index % parts != part:
			continue
		var m: Dictionary = all[index]
		for at in m.steps.size():
			if m.steps[at].type in ["talk", "give", "exit", "ending"]:
				continue
			main.new_game()
			for other in Game.missions:
				if other.id != m.id:
					Game.missions_done.append(other.id)
			await frames(3)
			await close_all()
			print("AT %s step %d %s" % [m.id, at, m.steps[at].type])
			var room := ""
			for i in at:
				if m.steps[i].type == "enter":
					room = m.steps[i].get("room", "vault")
				elif m.steps[i].type == "exit":
					room = ""
			if room != "" and m.steps[at].type != "enter":
				main.enter_room(room)
				await frames(3)
			Game.mission_active = m.id
			Game.mission_step = at
			main.missions._enter_step()
			await frames(40)
			await close_all()
			Game.health = Game.max_health()
			if Game.mission_active != "":
				main.save_slot(2)
				main.load_slot(2)
				await frames(20)
				await close_all()
			if Game.mission_active != "":
				main.missions.fail("interrupted")
			await frames(10)
			await close_all()
			checked += 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_2.json"))
	print("STRESS DONE ", checked, " interruptions")
	get_tree().quit()
