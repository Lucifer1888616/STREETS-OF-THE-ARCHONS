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

## Characters and vehicles lined up close to the camera.
func showroom() -> void:
	await view(Vector3(-1056, 0.3, 3120), 0.0, -0.1, 15.0)
	main.population.max_peds = 0
	main.population.max_traffic = 0
	main.population.max_parked = 0
	for n in main.population.peds:
		if is_instance_valid(n):
			n.queue_free()
	for c in main.population.cars:
		if is_instance_valid(c):
			c.queue_free()
	await frames(5)
	main.player.visible = false
	main.player.set_physics_process(false)
	main.hud.visible = false
	var cam: Camera3D = main.player.cam
	var looks := [["gang", "brotherhood"], ["gang", "serpents"], ["gang", "crown"], ["gang", "locusts"], ["pilgrim", ""], ["police", ""], ["alien", ""], ["civilian", ""]]
	var people := []
	for i in looks.size():
		var n: NPC = main.population.spawn_npc(Vector3(-1060.2 + i * 1.2, 0.05, 3100), looks[i][0], looks[i][1])
		n.state = "idle"
		n.rotation.y = PI + (i - 3.5) * 0.05
		for c in n.get_children():
			if c is Label3D:
				c.visible = false
		people.append(n)
	cam.global_position = Vector3(-1056, 1.6, 3106.2)
	cam.global_transform.basis = Basis(Vector3.RIGHT, -0.1)
	await frames(20)
	await shot("09_people")
	cam.global_position = Vector3(-1059.6, 1.7, 3102.0)
	await shot("10_faces")
	cam.global_position = Vector3(-1060.2, 1.68, 3100.75)
	cam.global_transform.basis = Basis(Vector3.RIGHT, -0.03)
	await shot("10b_face")
	for n in people:
		n.queue_free()
	await frames(2)
	people = []
	for i in 8:
		var n: NPC = main.population.spawn_npc(Vector3(-1059.5 + i * 1.0, 0.05, 3100), "civilian")
		n.fig.dress(Looks._civilians()[i * 3])
		n.state = "idle"
		n.rotation.y = PI
		people.append(n)
	cam.global_position = Vector3(-1056, 1.35, 3104.2)
	cam.global_transform.basis = Basis(Vector3.RIGHT, -0.08)
	await frames(10)
	await shot("10c_civilians")
	for n in people:
		n.queue_free()
	var line := [["grove_regal", -5.0, 3098.0], ["serpent_gt", -1.8, 3096.0], ["violet_ray", 1.8, 3096.0], ["ashland_pickup", 5.4, 3098.0],
		["ankh_650", -2.0, 3101.5], ["harbor_van", -5.5, 3089.0], ["amenti_transit", 5.0, 3084.0], ["vigil_patrol", 0.0, 3090.0]]
	var shown := []
	for d in line:
		var col := Color.from_hsv(fposmod(d[1] * 0.13, 1.0), 0.7, 0.7)
		if d[0] == "grove_regal":
			col = Color(0.04, 0.5, 0.27)
		var veh: Vehicle = main.population.spawn_vehicle(d[0], Vector3(-1056 + d[1], 0.2, d[2]), PI * 0.8 if d[1] < 0 else PI * 1.2, col)
		shown.append(veh)
	cam.global_position = Vector3(-1056, 3.0, 3108)
	cam.global_transform.basis = Basis(Vector3.RIGHT, -0.19)
	await frames(30)
	await shot("11_vehicles")
	cam.global_position = Vector3(-1061.5, 1.7, 3103.5)
	cam.global_transform.basis = Basis(Vector3.UP, -0.1) * Basis(Vector3.RIGHT, -0.16)
	await shot("12_lowrider_close")
	await car_studies(shown)
	for veh in shown:
		veh.queue_free()
	await frames(3)
	var craft := []
	for d in [["kestrel_scout", -8.0, 3092.0], ["dune_duster", 3.0, 3088.0], ["sun_runner", -2.5, 3100.0], ["vaelith_skiff", 5.5, 3099.0], ["skiff_mk_i", -7.0, 3101.0]]:
		var veh: Vehicle = main.population.spawn_vehicle(d[0], Vector3(-1056 + d[1], 0.2, d[2]), PI * 0.75, Color(0.7, 0.75, 0.82) if d[0] == "vaelith_skiff" else Color(0.75, 0.2, 0.15))
		craft.append(veh)
	cam.global_position = Vector3(-1056, 4.6, 3112)
	cam.global_transform.basis = Basis(Vector3.RIGHT, -0.25)
	await frames(30)
	await shot("13_craft")
	for veh in craft:
		veh.queue_free()
	await frames(3)
	Game.clock = 22.0
	main.sky.apply()
	cam.global_position = Vector3(-1056, 5.0, 3108)
	cam.global_transform.basis = Basis(Vector3.RIGHT, -0.32)
	await shot("14_night_street")
	Game.clock = 15.0
	main.sky.apply()
	main.player.visible = true
	main.player.set_physics_process(true)
	main.hud.visible = true

## Close views of front, rear, side with a driver, and a battered car.
func car_studies(shown: Array) -> void:
	for veh in shown:
		veh.visible = false
		veh.global_position.y += 60.0
		veh.set_physics_process(false)
	var cam: Camera3D = main.player.cam
	var at := Vector3(-1056, 0.05, 3098)
	var list := [["grove_regal", "0e6b3a"], ["harbor_saloon", "b9bec6"], ["ferryman_cab", "d9a514"], ["vigil_patrol", "17181c"], ["redwater_brute", "9c2b22"]]
	for i in list.size():
		var car: Vehicle = main.population.spawn_vehicle(list[i][0], at, 0.0, Color(list[i][1]))
		car.driver = "ai"
		car.set_rider(true)
		car.set_physics_process(false)
		for view_def in [["front", Vector3(-2.6, 1.6, -4.6)], ["rear", Vector3(2.4, 1.7, 4.8)], ["side", Vector3(-5.6, 1.35, -0.2)]]:
			if (i > 0 and view_def[0] == "rear" and i != 2) or (i == 0 and view_def[0] == "nothing"):
				continue
			cam.fov = 45.0
			cam.look_at_from_position(at + view_def[1], at + Vector3(0, 0.7, 0))
			await shot("car_%s_%s" % [list[i][0], view_def[0]])
		if i == 1:
			car.health = 30.0
			car._animate(0.016)
			cam.look_at_from_position(at + Vector3(-2.4, 1.6, -4.4), at + Vector3(0, 0.7, 0))
			await shot("car_damaged")
		car.queue_free()
		await frames(3)
	cam.fov = 68.0
	for veh in shown:
		veh.visible = true
		veh.global_position.y -= 60.0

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
	await showroom()
	main.open_map()
	main.full_map.pan = Vector2.ZERO
	main.full_map.zoom = 0.068
	await shot("08_map")
	main.map_layer.visible = false
	get_tree().paused = false
	get_tree().quit()
