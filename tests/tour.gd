extends "res://tests/shots.gd"
## Photographs every landmark:  xvfb-run godot --rendering-driver opengl3 res://tests/tour.tscn -- <outdir>

# id -> [camera offset, look-at height, hour]
const VIEWS := {
	"black_cube": [Vector3(34, 14, 52), 15.0, 17.0], "amethyst": [Vector3(14, 9, 54), 11.0, 20.5],
	"crown_spire": [Vector3(60, 30, 95), 50.0, 17.5], "neon_dome": [Vector3(30, 18, 54), 9.0, 21.0],
	"ring_array": [Vector3(28, 22, 60), 24.0, 18.6], "marant": [Vector3(18, 14, 60), 6.0, 19.0],
	"foundry": [Vector3(36, 22, 62), 14.0, 16.0], "mantis": [Vector3(30, 18, 44), 12.0, 15.0],
	"station": [Vector3(26, 14, 40), 7.0, 14.0], "headframe": [Vector3(34, 20, 48), 16.0, 17.0],
	"mantid_lab": [Vector3(26, 16, 52), 7.0, 19.5], "pyramid": [Vector3(46, 20, 56), 8.0, 16.5],
	"monad_tower": [Vector3(70, 44, 120), 58.0, 18.4], "serpent_works": [Vector3(34, 24, 56), 14.0, 15.0],
	"cranes": [Vector3(-90, 40, 340), 8.0, 14.0], "lighthouse": [Vector3(30, 16, 46), 18.0, 18.8],
	"ferris": [Vector3(20, 16, 58), 24.0, 19.4], "rocket": [Vector3(46, 20, 66), 26.0, 11.0],
	"grove_court": [Vector3(20, 14, 34), 2.0, 10.0], "lotus_fountain": [Vector3(18, 14, 30), 3.0, 12.0],
	"last_water": [Vector3(26, 10, 34), 5.0, 18.2], "wreck": [Vector3(6, 20, 56), 4.0, 16.0],
	"dishes": [Vector3(52, 30, 66), 5.0, 9.0], "farm": [Vector3(20, 16, 52), 5.0, 11.0],
	"seven_stones": [Vector3(18, 13, 36), 4.0, 19.6], "lake_shrine": [Vector3(28, 16, 36), 1.0, 17.0],
}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(10)
	main.menus.close()
	main.new_game()
	for id in VIEWS:
		var v: Array = VIEWS[id]
		var p: Vector2 = MapData.place(id).pos
		var centre := Vector3(p.x, maxf(0.0, MapData.height(p.x, p.y)), p.y)
		await view(centre + Vector3(0, 0.4, 39), 0.0, 0.0, v[2])
		main.player.set_physics_process(false)
		main.player.visible = false
		main.hud.visible = false
		main.player.cam.look_at_from_position(centre + v[0], centre + Vector3(0, v[1], 0))
		await shot(id)
		main.player.set_physics_process(true)
	get_tree().quit()
