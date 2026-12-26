extends "res://tests/shots.gd"
## Turf skies and the floating world:  xvfb-run godot --rendering-driver opengl3 res://tests/abstract_shots.tscn -- <outdir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(8)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	for v in [["green", Vector3(-960, 0.3, 2720), 0.0, 0.14], ["red", Vector3(1056, 0.3, 2900), 0.6, 0.14],
			["violet", Vector3(96, 0.3, 3060), -0.5, 0.2], ["amber", Vector3(-288, 0.3, 2620), 0.9, 0.16]]:
		await view(v[1], v[2], v[3], 13.0)
		main.sky.turf = SkyCycle.turf_colour(v[1])
		main.sky.apply()
		await shot("turf_" + v[0])
	get_tree().quit()
