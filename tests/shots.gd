extends Node
## Renders reference screenshots:  xvfb-run godot --rendering-driver opengl3 res://tests/shots.tscn -- <outdir>

var main: Node
var out := "user://"

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("shot ", name, "  draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"  tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func view(pos: Vector3, yaw: float, pitch: float, clock: float) -> void:
	Game.clock = clock
	Game.weather = "clear"
	main.sky.apply()
	main._place_player(pos)
	main.player.cam_yaw = yaw
	main.player.cam_pitch = pitch
	main.player.rotation.y = yaw
	await frames(50)
	main.hud.messages.clear()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(20)
	await shot("00_title")
	main.menus.close()
	main.new_game()
	await view(Vector3(-1054, 0.3, 3060), 0.0, -0.12, 9.0)
	await frames(200)
	await shot("01_grove_morning")
	await view(Vector3(-960, 0.3, 2560), 0.0, 0.08, 18.6)
	await shot("02_temple_sunset")
	await view(Vector3(-960, 0.3, 2484), 0.0, 0.12, 21.0)
	await shot("03_statue_night")
	await view(Vector3(-960, 0.3, 2475), 0.0, 0.2, 10.0)
	main.player.visible = false
	main.player.cam.global_position = Vector3(-960, 5.2, 2476.5)
	main.player.set_physics_process(false)
	main.player.cam.global_transform.basis = Basis(Vector3.RIGHT, 0.05)
	await shot("03b_min_hapi")
	main.player.cam.global_position = Vector3(-960, 7.0, 2572)
	main.player.cam.global_transform.basis = Basis(Vector3.RIGHT, 0.12)
	await shot("03c_temple_day")
	main.player.visible = true
	main.player.set_physics_process(true)
	await view(Vector3(-481, 0.3, 3090), -0.45, -0.05, 21.5)
	await frames(120)
	await shot("04_lotus_night")
	await view(Vector3(2016 + 190, 0.3, -2680), -PI * 0.5, 0.06, 20.0)
	await shot("05_crown_city")
	await view(Vector3(-1054, 0.3, 3060), 0.0, -0.2, 12.0)
	var v: Vehicle = main.population.spawn_vehicle("grove_regal", Vector3(-1056, 0.3, 3052), 0.35, Color(0.05, 0.55, 0.3))
	await frames(30)
	await shot("06_lowrider")
	main.enter_vehicle(v)
	await frames(30)
	await shot("07_driving")
	main.exit_vehicle()
	main.open_map()
	main.full_map.pan = Vector2.ZERO
	main.full_map.zoom = 0.068
	await shot("08_map")
	main.map_layer.visible = false
	get_tree().paused = false
	get_tree().quit()
