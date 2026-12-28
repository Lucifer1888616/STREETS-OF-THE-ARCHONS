extends Node
## Headless play tests:  godot --headless --fixed-fps 60 res://tests/test.tscn

var main: Node
var fails := 0
var passes := 0

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  ok   ", label)
	else:
		fails += 1
		print("  FAIL ", label)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func hold(action: String, seconds: float) -> void:
	Input.action_press(action)
	await frames(int(seconds * 60))
	Input.action_release(action)

func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func skip_dialogue() -> void:
	for i in 40:
		if not main.hud.in_dialogue():
			return
		main.hud.advance_dialogue()
		await frames(1)

func quiet() -> void:
	# remove ambient actors so scripted checks are deterministic
	main.population.max_peds = 0
	main.population.max_traffic = 0
	main.population.max_parked = 0
	# entries may already be freed: calling into a freed object crashes release builds
	for n in main.population.peds:
		if is_instance_valid(n):
			n.queue_free()
	for v in main.population.cars:
		if is_instance_valid(v) and v != main.player.vehicle:
			v.queue_free()
	await frames(20)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(1234)
	main = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await frames(5)
	await test_data()
	main.menus.close()
	main.new_game()
	await frames(60)
	await test_world()
	await test_living_world()
	await test_precinct()
	await test_on_foot()
	await test_vehicles()
	await test_wanted()
	await test_campaign()
	await test_systems()
	await test_extras()
	await test_landmarks()
	await test_car_detail()
	await test_action()
	await test_feel()
	await test_signature()
	await test_chapter_two()
	await test_scenes()
	await test_chapter_three()
	await test_chapter_four()
	await test_chapter_five()
	await test_chapter_six()
	await test_chapter_seven()
	await test_chapter_eight()
	await test_side_stories()
	await test_retry()
	await test_draw_budget()
	await test_movement()
	await test_driving_feel()
	await test_seating()
	await test_looks()
	test_bodies()
	print("\n%d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)

func test_data() -> void:
	print("data")
	check(Game.vehicles.size() >= 60, "%d vehicle definitions" % Game.vehicles.size())
	var ids := {}
	for v in Game.vehicles:
		ids[v.id] = true
	check(ids.size() == Game.vehicles.size(), "vehicle ids are unique")
	for f in Game.factions.values():
		for id in f.vehicles:
			check(ids.has(id), "faction vehicle exists: " + id)
	for m in Game.missions:
		check(not MapData.place(m.start).is_empty(), "mission start exists: " + m.id)
		for s in m.steps:
			if s.has("at"):
				check(not MapData.place(s.at).is_empty(), "%s step location %s" % [m.id, s.at])
			if s.has("vehicle") and s.type == "enter_vehicle":
				check(ids.has(s.vehicle), "%s step vehicle %s" % [m.id, s.vehicle])
	var statue := MinHapi.new()
	add_child(statue)
	await frames(1)
	check(statue.arms.size() == 7, "Min-Hapi has exactly seven arms")
	statue.queue_free()

func test_world() -> void:
	print("world")
	check(main.streamer.chunks.size() > 30, "%d chunks streamed around the start" % main.streamer.chunks.size())
	check(MapData.HALF * 2.0 == 10000.0, "map is 10 x 10 km")
	var p: Player = main.player
	check(p.global_position.y > -0.5 and p.global_position.y < 1.0 and p.is_on_floor(), "player stands on the ground")
	for spot in [Vector3(2976, 0, -2760), Vector3(-2496, 0, -2400), Vector3(400, 0, 200), Vector3(0, 0, -4180)]:
		var q: Vector3 = spot
		q.y = MapData.height(q.x, q.z) + 2.0
		main._place_player(q)
		await frames(90)
		check(p.global_position.y > MapData.height(q.x, q.z) - 1.0 and p.global_position.y < MapData.height(q.x, q.z) + 14.0,
			"ground holds at %s" % MapData.region_name(q.x, q.z))
	main._place_player(Vector3(-1040, 0.3, 3040))
	await frames(30)
	check(main.streamer.chunks.size() < 120, "old chunks are unloaded (%d live)" % main.streamer.chunks.size())

func test_living_world() -> void:
	print("living world")
	await frames(900)
	check(main.population.peds.size() >= 8, "%d pedestrians present" % main.population.peds.size())
	var traffic: Array = main.population.cars.filter(func(v): return is_instance_valid(v) and v.driver == "ai")
	check(traffic.size() >= 3, "%d traffic vehicles present" % traffic.size())
	var before := {}
	for v in traffic:
		before[v] = v.global_position
	await frames(600)
	var moved := 0
	var tracked := 0
	for v in before:
		if is_instance_valid(v) and v.driver == "ai":
			tracked += 1
			if flat(v.global_position, before[v]) > 8.0:
				moved += 1
	check(moved >= maxi(1, tracked / 2), "traffic moves (%d of %d)" % [moved, tracked])
	var h := Game.clock
	await frames(120)
	check(Game.clock > h, "clock advances")
	Game.clock = 23.0
	main.sky.apply()
	check(SkyCycle.night_factor() == 1.0, "night turns on lit windows")
	Game.clock = 10.0

func test_precinct() -> void:
	print("temple precinct")
	main._place_player(Vector3(-960, 0.3, 2620))
	await frames(1800)
	var intruders := 0
	for v in main.population.cars:
		if is_instance_valid(v) and v.driver != "player" and MapData.road_closed(v.global_position.x, v.global_position.z):
			intruders += 1
	check(intruders == 0, "no traffic inside the temple precinct")

func test_on_foot() -> void:
	print("on foot")
	await quiet()
	var p: Player = main.player
	main._place_player(Vector3(-1056, 0.3, 3050))  # middle of a north-south road
	p.cam_yaw = 0.0
	await frames(30)
	var a := p.global_position
	await hold("move_forward", 2.0)
	check(flat(a, p.global_position) > 6.0, "walking (%.1f m)" % flat(a, p.global_position))
	a = p.global_position
	Input.action_press("sprint")
	await hold("move_forward", 2.0)
	Input.action_release("sprint")
	check(flat(a, p.global_position) > 11.0, "sprinting is faster (%.1f m)" % flat(a, p.global_position))
	var y := p.global_position.y
	Input.action_press("jump")
	await frames(12)
	Input.action_release("jump")
	check(p.global_position.y > y + 0.5, "jumping")
	await frames(90)
	main._place_player(Vector3(-200, -1.0, 4500))
	await frames(120)
	check(p.swimming, "swimming in the ocean")
	await hold("crouch", 1.5)
	check(p.global_position.y < MapData.WATER_Y - 2.0, "diving")
	await frames(200)
	var n: NPC = main.population.spawn_npc(Vector3(-1056, 0.3, 3000), "civilian")
	main._place_player(Vector3(-1056, 0.3, 3001.4))
	p.rotation.y = 0.0
	p.cam_yaw = 0.0
	await frames(10)
	for i in 8:
		p.cooldown = 0.0
		p.attack(false)
		await frames(2)
	check(not n.alive(), "melee knocks a target down")
	Game.weapons = ["fists", "pistol"]
	Game.weapon = 1
	Game.ammo = {"pistol": 10}
	var t: NPC = main.population.spawn_npc(Vector3(-1056, 0.3, 2990), "gang", "serpents")
	await frames(10)
	var hp := t.health
	p.lock = t
	p.cooldown = 0.0
	p.attack(true)
	await frames(2)
	check(t.health < hp and Game.rounds("pistol") == 9, "pistol hits and uses ammunition")
	p.lock = null
	Game.weapon = 0
	Game.health = Game.max_health()
	main.wanted.reset()

func test_vehicles() -> void:
	print("vehicles")
	await quiet()
	var built := 0
	for spec in Game.vehicles:
		var v: Vehicle = main.population.spawn_vehicle(spec.id, Vector3(-1056, 30, 3000), 0.0)
		if v.body_root.get_child_count() > 0:
			built += 1
		v.free()
	check(built == Game.vehicles.size(), "all %d vehicle models build" % built)
	main.population.cars.clear()
	var p: Player = main.player
	for id in ["grove_regal", "ankh_650", "grove_bmx", "amenti_transit", "skiff_mk_i"]:
		main._place_player(Vector3(-1056, 0.3, 3060))
		await frames(20)
		var v: Vehicle = main.population.spawn_vehicle(id, Vector3(-1056, 0.3, 3050), 0.0)
		await frames(20)
		main.enter_vehicle(v)
		var a := v.global_position
		await hold("move_forward", 3.0)
		check(flat(a, v.global_position) > 10.0, "%s drives (%.0f m)" % [id, flat(a, v.global_position)])
		main.exit_vehicle()
		check(p.vehicle == null and p.fig.visible, id + " can be left")
		v.queue_free()
		await frames(5)
	for id in ["kestrel_scout", "vaelith_skiff", "falcon_trainer"]:
		var start := Vector3(400, MapData.height(400, 200) + 1.0, 200) if id != "falcon_trainer" else Vector3(-960, 0.3, 3440)
		if id == "falcon_trainer":
			start = Vector3(1690, 0.3, 1835)
		main._place_player(start + Vector3(4, 0, 0))
		await frames(30)
		var v: Vehicle = main.population.spawn_vehicle(id, start, 0.0)
		await frames(20)
		main.enter_vehicle(v)
		var y := v.global_position.y
		Input.action_press("move_forward")
		await frames(200)
		Input.action_press("jump")
		await frames(100)
		Input.action_release("jump")
		Input.action_release("move_forward")
		check(v.global_position.y > y + 6.0, "%s flies (climbed %.0f m)" % [id, v.global_position.y - y])
		p.vehicle = null
		p.get_node("Shape").disabled = false
		p.fig.visible = true
		v.queue_free()
		await frames(5)
	main._place_player(Vector3(-200, -0.5, 4300))
	var boat: Vehicle = main.population.spawn_vehicle("sun_runner", Vector3(-200, -0.8, 4400), PI)
	await frames(30)
	main.enter_vehicle(boat)
	var a := boat.global_position
	await hold("move_forward", 3.0)
	check(flat(a, boat.global_position) > 15.0, "boat sails (%.0f m)" % flat(a, boat.global_position))
	main.exit_vehicle()
	boat.hurt(500.0)
	check(boat.wrecked, "vehicles can be destroyed")
	boat.queue_free()
	Game.health = Game.max_health()
	main.wanted.reset()
	await frames(5)

func test_wanted() -> void:
	print("wanted")
	await quiet()
	main._place_player(Vector3(-1056, 0.3, 3040))
	await frames(20)
	main.crime("assault", main.player.global_position, 0.6)
	check(main.wanted.level == 0, "unwitnessed crime is not reported")
	main.crime("gunfire", main.player.global_position, 0.6)
	check(main.wanted.level == 1, "gunfire raises level 1")
	main.wanted.report(main.player.global_position, 20.0, true)
	check(main.wanted.level == 6, "six levels maximum")
	await frames(400)
	check(main.wanted.units.size() > 0, "%d officers dispatched" % main.wanted.units.size())
	main.wanted.reset()
	main.wanted.report(main.player.global_position, 0.6, true)
	main._place_player(Vector3(400, 1.0, 200))
	for i in 3600:
		await get_tree().physics_frame
		Game.health = Game.max_health()
		if main.wanted.level == 0:
			break
	check(main.wanted.level == 0, "leaving the search zone loses the watch")

func _goto(pos: Vector3) -> void:
	if main.player.vehicle != null:
		var v: Vehicle = main.player.vehicle
		v.global_position = pos + Vector3(0, 0.4, 0)
		v.speed = 0.0
		main.streamer.load_all_now(pos)
	else:
		main._place_player(pos + Vector3(0, 0.3, 0))
	await frames(20)

func test_campaign() -> void:
	print("chapter I")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	# m1
	main._position_givers()
	await _goto(main.givers.jacob.global_position + Vector3(1.0, -0.3, 1.0))
	main.interact()
	check(Game.mission_active == "m1", "m1 starts from Sir Jacob")
	await skip_dialogue()
	await frames(10)
	var regal: Vehicle = null
	for v in main.population.cars:
		if v.has_meta("mission"):
			regal = v
	check(regal != null, "m1 provides the lowrider")
	await _goto(regal.global_position + Vector3(-2.0, 0, 0))
	main.toggle_vehicle()
	await frames(150)
	check(p.vehicle == regal, "enter the lowrider")
	await _goto(ms.marker)
	await skip_dialogue()
	check(Game.missions_done.has("m1"), "m1 complete")
	main.exit_vehicle()
	# m2
	check(ms.start("m2"), "m2 starts")
	await skip_dialogue()
	await _goto(ms.marker + Vector3(0, 0, 3))
	main.interact()
	await skip_dialogue()
	check(main.menus.current == "choice", "m2 offers a choice")
	main.menus.close()
	ms._chosen(2)
	await skip_dialogue()
	check(Game.missions_done.has("m2") and Game.stats.discernment > 20.0, "m2 complete, discernment grows")
	# m3
	ms.start("m3")
	await skip_dialogue()
	await frames(10)
	var van: Vehicle = null
	for v in main.population.cars:
		if is_instance_valid(v) and v.spec.id == "temple_kitchen_van":
			van = v
	await _goto(van.global_position + Vector3(-2.2, 0, 0))
	main.enter_vehicle(van)
	await frames(10)
	await _goto(ms.marker)
	await _goto(ms.marker)
	await frames(10)
	check(Game.missions_done.has("m3"), "m3 complete")
	main.exit_vehicle()
	# m4 (nonlethal route)
	ms.start("m4")
	await skip_dialogue()
	await _goto(ms.marker)
	check(ms.negotiate(), "m4 guards can be negotiated with")
	await frames(5)
	if ms.step.type == "collect":
		await _goto(ms.marker)
	check(ms.step.type == "goto", "crate collected")
	await _goto(ms.marker)
	await skip_dialogue()
	check(Game.missions_done.has("m4"), "m4 complete")
	# m5
	ms.start("m5")
	await skip_dialogue()
	await _goto(ms.marker)
	await frames(10)
	check(main.territory.active == "emerald_grove", "m5 starts the turf contest")
	for w in 4:
		for n in main.territory.enemies:
			if is_instance_valid(n) and n.alive():
				n.hurt(999.0, p)
		Game.health = Game.max_health()
		await frames(10)
	await skip_dialogue()
	check(Game.territories.emerald_grove.owner == "brotherhood", "Emerald Grove is reclaimed")
	check(Game.missions_done.has("m5"), "m5 complete")
	check(Game.daily_income() >= 80, "territory pays income")
	# m6
	ms.start("m6")
	await skip_dialogue()
	await _goto(ms.marker + Vector3(0, 0, 3))
	Game.clock = 12.0
	main.sky.apply()
	main.interact()
	check(Game.mission_active == "m6", "m6 waits for nightfall")
	Game.clock = 21.0
	main.interact()
	await skip_dialogue()
	check(Game.missions_done.size() == 6, "Chapter I finished (%d/6)" % Game.missions_done.size())

func test_systems() -> void:
	print("systems")
	Game.money = 5000
	Game.owned_businesses = ["kitchen"]
	var money := Game.money
	Game.clock = 23.9
	Game.advance_time(0.5)
	check(Game.money > money, "daily income arrives at midnight")
	main.player.global_position = Vector3(-1040, 0.3, 3032)
	Game.player_pos = main.player.global_position
	check(Game.save_game(9), "save")
	var snapshot := JSON.stringify(Game.territories)
	Game.new_game()
	check(Game.territories.emerald_grove.owner == "serpents", "new game resets turf")
	check(Game.load_game(9), "load")
	check(Game.missions_done.size() == 6 and JSON.stringify(Game.territories).length() == snapshot.length()
		and Game.territories.emerald_grove.owner == "brotherhood", "save round trip keeps campaign and turf")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH % 9))
	await quiet()
	main._place_player(Vector3(-1056, 0.3, 3224))
	var v: Vehicle = main.population.spawn_vehicle("falcon_rs", Vector3(-1056, 0.3, 3224), 0.0)
	await frames(10)
	main.enter_vehicle(v)
	Game.money = 500
	check(main.activities.start_race(), "street race starts")
	for i in Activities.RACE.size():
		await _goto(Vector3(Activities.RACE[i].x, 0.3, Activities.RACE[i].y))
	check(main.activities.kind == "" and Game.money >= 700, "street race can be won")
	check(main.activities.start_job("taxi"), "taxi job starts")
	for i in 2:
		await _goto(main.activities.marker)
		await frames(10)
	check(main.activities.kind == "", "taxi fare delivered")
	main.exit_vehicle()
	# every menu builds
	for screen in [main.menus.title, main.menus.pause_menu, main.menus.stats, main.menus.factions, main.menus.archive,
			main.home_menu, main.temple_menu, main.gym_menu, main.diner_menu, main.kitchen_menu, main.clothes_menu,
			main.arms_menu, main.taxi_menu, main.vaelith_menu]:
		screen.call()
		await get_tree().process_frame
	check(main.menus.is_open(), "all menu screens open")
	main.menus.close()
	main.open_map()
	await get_tree().process_frame
	check(main.map_layer.visible, "world map opens")
	main.map_layer.visible = false
	get_tree().paused = false
	var st := Audio.compose(Game.radio[0])
	check(st.data.size() > 100000, "radio station synthesises audio")

func test_extras() -> void:
	print("extras")
	main.new_game()
	await quiet()
	var p: Player = main.player
	main._place_player(Vector3(-1056, 0.3, 3050))
	await frames(20)
	p.cam_yaw = 0.0
	# recruitment
	var ally: NPC = main.population.spawn_npc(p.global_position + Vector3(0, 0, -2.5), "gang", "brotherhood")
	await frames(5)
	main.recruit()
	check(ally.kind == "ally" and ally.state == "follow", "recruit a companion")
	var a := p.global_position
	await hold("move_forward", 3.0)
	await frames(120)
	check(flat(ally.global_position, p.global_position) < 6.0, "companion follows")
	p.cam_yaw = PI
	await frames(2)
	main.recruit()
	check(ally.kind == "gang", "dismiss a companion")
	# lock-on
	var foe: NPC = main.population.spawn_npc(p.global_position + Vector3(0, 0, -6), "gang", "serpents")
	p.cam_yaw = 0.0
	await frames(3)
	p.lock = main.nearest_target(p.global_position, p.forward(), 25.0)
	check(p.lock == foe, "lock-on picks the target ahead")
	p.lock = null
	foe.queue_free()
	await frames(3)
	# defence and negotiation
	Game.set_turf("lotus_boulevard", "brotherhood")
	check(main.territory.start("lotus_boulevard", "defend"), "rival counter-attack starts")
	Game.money = 1000
	Game.stats.charisma = 40.0
	check(main.territory.parley() and Game.territories.lotus_boulevard.owner == "brotherhood", "negotiated ceasefire keeps the district")
	main.territory.start("lotus_boulevard", "defend")
	main.territory.abort()
	check(Game.territories.lotus_boulevard.owner == "serpents", "abandoning a defence loses the district")
	# law
	Game.money = 500
	Game.ammo = {"pistol": 5}
	main.busted()
	check(Game.money == 350 and Game.ammo.is_empty(), "detention costs bail and ammunition")
	main.damage(p, 999.0, null)
	check(Game.health == Game.max_health(), "knock-out returns you home healed")
	# economy, clothes, stats
	Game.money = 5000
	main.diner_menu()
	for b in main.menus.box.get_children():
		if b is Button and b.text.begins_with("Buy the business"):
			b.pressed.emit()
	check(Game.owned_businesses.has("diner") and Game.money == 3500, "buy a business")
	main.clothes_menu()
	for b in main.menus.box.get_children():
		if b is Button and b.text.begins_with("Ceremonial linen"):
			b.pressed.emit()
			break
	check(Game.outfit == "linen", "buy and wear clothing")
	var strength: float = Game.stats.strength
	main.gym_menu()
	for b in main.menus.box.get_children():
		if b is Button and b.text.begins_with("Weights"):
			b.pressed.emit()
			break
	check(Game.stats.strength > strength, "gym training raises strength")
	main.menus.close()
	# manuscript
	var m: Dictionary = Game.manuscripts[0]
	main._place_player(Vector3(m.pos[0], 0.5, m.pos[1]))
	await frames(20)
	check(Game.found_manuscripts.has(m.id), "collect a sacred manuscript")
	# garage, hydraulics, fishing, delivery
	main._place_player(Vector3(-848, 0.3, 3036))
	var v: Vehicle = main.population.spawn_vehicle("grove_regal", Vector3(-848, 0.3, 3040), PI * 0.5)
	await frames(20)
	main.enter_vehicle(v)
	Input.action_press("hydraulics")
	await frames(8)
	Input.action_release("hydraulics")
	check(v.hop > 0.0, "lowrider hydraulics hop")
	main.garage_menu()
	for b in main.menus.box.get_children():
		if b is Button and b.text.begins_with("Store this"):
			b.pressed.emit()
			break
	await frames(5)
	check(Game.garage.size() == 1 and not p.in_vehicle(), "store a vehicle")
	main.garage_collect()
	for b in main.menus.box.get_children():
		if b is Button and b.text.begins_with("Take out"):
			b.pressed.emit()
			break
	check(Game.garage.is_empty() and main.population.cars.any(func(c): return is_instance_valid(c) and c.spec.id == "grove_regal"), "take a vehicle out")
	main.menus.close()
	await quiet()
	main._place_player(Vector3(-200, 0.3, 4090))
	await frames(10)
	check(main.activities.start_fishing(), "cast a line")
	main.activities.fish_t = -0.1
	Game.money = 0
	main.activities.strike()
	check(Game.money > 0, "land a catch")
	var van: Vehicle = main.population.spawn_vehicle("harbor_van", Vector3(-1056, 0.3, 3050), 0.0)
	main._place_player(Vector3(-1052, 0.3, 3050))
	await frames(10)
	main.enter_vehicle(van)
	check(main.activities.start_job("delivery"), "delivery job starts")
	for i in 2:
		await _goto(main.activities.marker)
		await frames(10)
	check(main.activities.kind == "", "parcel delivered")
	main.exit_vehicle()
	# options
	Settings.crt = true
	Settings.changed.emit()
	check(main.crt_rect.visible, "CRT filter toggles")
	Settings.crt = false
	Settings.changed.emit()
	var keys := Settings.custom_keys.duplicate()
	Settings.remap("jump", KEY_V)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_V
	ev.pressed = true
	check(InputMap.event_is_action(ev, "jump"), "keys can be remapped")
	Settings.custom_keys = keys
	Settings.setup_input()
	Settings.save_settings()

func test_landmarks() -> void:
	print("landmarks")
	main.new_game()
	await quiet()
	var list: Array = MapData.PLACES.filter(func(p): return p.get("landmark", false))
	var wonders: Wonders = main.landmarks.get_children().filter(func(c): return c is Wonders)[0]
	check(list.size() >= 25, "%d landmarks on the map" % list.size())
	var bad_block := []
	var spill := []
	var near_road := []
	var sunk := []
	for p in list:
		var node: Node3D = wonders.sites.get(p.id)
		var mi: MeshInstance3D = node.get_children().filter(func(c): return c is MeshInstance3D)[0]
		var box := mi.mesh.get_aabb()
		if p.wild:
			if MapData.dist_to_highway(p.pos) < 45.0 or MapData.dist_to_city(p.pos) < 100.0:
				near_road.append(p.id)
			for d in [Vector2(30, 30), Vector2(-30, 30), Vector2(30, -30), Vector2(-30, -30)]:
				if absf(MapData.height(p.pos.x + d.x, p.pos.y + d.y) - MapData.height(p.pos.x, p.pos.y)) > 1.0:
					sunk.append(p.id)
					break
		else:
			var centre: Vector2 = (p.pos / MapData.BLOCK).floor() * MapData.BLOCK + Vector2(48, 48)
			if centre != p.pos or MapData.district_at(p.pos.x, p.pos.y).is_empty():
				bad_block.append(p.id)
			# nothing at ground level may reach the surrounding streets (cranes overhang on purpose)
			if p.id != "cranes" and (box.position.x < -40.0 or box.end.x > 40.0 or box.position.z < -40.0 or box.end.z > 40.0):
				spill.append(p.id)
	check(bad_block.is_empty(), "city landmarks sit on block centres %s" % str(bad_block))
	check(spill.is_empty(), "city landmarks stay off the streets %s" % str(spill))
	check(near_road.is_empty(), "countryside landmarks are clear of highways %s" % str(near_road))
	check(sunk.is_empty(), "countryside landmarks stand on level ground %s" % str(sunk))
	# arrive at each one: it is discovered and there is ground to stand on
	var lost := []
	var unfound := []
	for p in list:
		var q := Vector3(p.pos.x, maxf(0.0, MapData.height(p.pos.x, p.pos.y)), p.pos.y + 39.0)
		q.y = maxf(0.0, MapData.height(q.x, q.z)) + 0.4
		main._place_player(q)
		await frames(40)
		if main.player.global_position.y < q.y - 1.5:
			lost.append(p.id)
		if not Game.flags.has("seen_" + p.id):
			unfound.append(p.id)
	check(lost.is_empty(), "solid ground at every landmark %s" % str(lost))
	check(unfound.is_empty(), "every landmark can be discovered %s" % str(unfound))

func test_car_detail() -> void:
	print("car detail")
	await quiet()
	main._place_player(Vector3(-1056, 0.3, 3050))
	await frames(10)
	var v: Vehicle = main.population.spawn_vehicle("harbor_saloon", Vector3(-1056, 0.3, 3040), 0.0)
	await frames(10)
	check(v.bumper != null and v.cracks != null and not v.cracks.visible, "an intact car shows no damage")
	v.health = 30.0
	await frames(3)
	check(v.cracks.visible and v.bumper.rotation.z > 0.1, "a battered car cracks and drops its bumper")
	v.repaint(Color.RED)
	await frames(3)
	check(v.cracks.visible, "damage survives a repaint")
	v.health = 100.0
	main.enter_vehicle(v)
	await frames(3)
	check(v.rider != null and v.rider.position.x < 0.0, "the player sits in the driver's seat")
	main.exit_vehicle()
	await frames(3)
	check(v.rider == null, "the seat empties on leaving")
	v.queue_free()
	await frames(3)

func _car(id: String, pos: Vector3, yaw := 0.0) -> Vehicle:
	var v: Vehicle = main.population.spawn_vehicle(id, pos, yaw)
	await frames(10)
	return v

func _person(pos: Vector3, kind := "civilian", faction := "") -> NPC:
	var n: NPC = main.population.spawn_npc(pos, kind, faction)
	await frames(3)
	return n

func _clear() -> void:
	if main.player.vehicle != null:
		main.exit_vehicle()
	main.wanted.reset()
	await quiet()
	main.stunts.reset()
	Game.health = Game.max_health()

func test_action() -> void:
	print("action")
	main.new_game()
	await quiet()
	var p: Player = main.player
	var road := Vector3(-1056, 0.3, 3100)
	main._place_player(road)
	await frames(20)
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	# weapons
	for id in Arsenal.ORDER:
		Game.give(id, 200)
	check(Game.weapons == Arsenal.ORDER, "six weapons carried in order")
	var target: NPC = await _person(road + Vector3(0, 0, -6), "gang", "serpents")
	target.state = "idle"
	Game.weapon = Game.weapons.find("shotgun")
	await frames(3)
	check(p.fig.weapon_id == "shotgun", "the model in hand follows the weapon")
	target.health = 500.0
	p.lock = target
	p.cooldown = 0.0
	p.attack(true)
	check(Game.rounds("shotgun") == 199 and target.health < 480.0, "one shell, several pellets (%.0f damage)" % (500.0 - target.health))
	Game.weapon = Game.weapons.find("smg")
	p.cooldown = 0.0
	Input.action_press("attack")
	await frames(60)
	Input.action_release("attack")
	check(200 - Game.rounds("smg") >= 8, "holding the trigger fires the SMG (%d rounds)" % (200 - Game.rounds("smg")))
	p.lock = null
	await _clear()
	# pickups
	main._place_player(road)
	await frames(10)
	Game.money = 0
	main.pickups.drop(p.global_position, "cash", 50)
	main.pickups.items.back().node.global_position = p.global_position + Vector3(0, 0.6, 0)
	await frames(5)
	check(Game.money == 50, "walking over cash collects it")
	Game.health = 10.0
	main._place_player(Vector3(-948, 0.3, 2540))
	await frames(10)
	check(Game.health == Game.max_health(), "health pickup at the temple")
	var mugged: NPC = await _person(Vector3(-948, 0.3, 2520), "gang", "serpents")
	mugged.armed = true
	mugged.weapon = "smg"
	var before: int = main.pickups.items.size()
	mugged.hurt(999.0, p)
	check(main.pickups.items.size() > before, "an armed gang member drops their gun")
	await _clear()
	# drive-by
	main._place_player(road + Vector3(3, 0, 0))
	var car: Vehicle = await _car("harbor_saloon", road)
	main.enter_vehicle(car)
	var mark: NPC = await _person(road + Vector3(-10, 0, 0), "gang", "serpents")
	mark.state = "idle"
	mark.health = 500.0
	Game.weapon = Game.weapons.find("smg")
	p.cam_yaw = PI * 0.5  # look out of the left window
	var rounds := Game.rounds("smg")
	Input.action_press("attack")
	await frames(40)
	Input.action_release("attack")
	check(Game.rounds("smg") < rounds and mark.health < 500.0, "drive-by out of the side window")
	Game.weapon = Game.weapons.find("shotgun")
	rounds = Game.rounds("shotgun")
	p.cooldown = 0.0
	await hold("attack", 0.2)
	check(Game.rounds("shotgun") == rounds, "long guns stay holstered at the wheel")
	await _clear()
	# handbrake slide
	main._place_player(Vector3(403, 1.0, 200))
	var racer: Vehicle = await _car("falcon_rs", Vector3(400, MapData.height(400, 200) + 0.5, 200))
	main._place_player(Vector3(-1053, 0.3, 3380))
	racer.global_position = Vector3(-1056, 0.3, 3370)
	await frames(10)
	main.enter_vehicle(racer)
	await hold("move_forward", 2.2)
	Input.action_press("move_left")
	Input.action_press("jump")
	var slip := 0.0
	for i in 30:
		await frames(1)
		var flatv := Vector2(racer.velocity.x, racer.velocity.z)
		if flatv.length() > 4.0:
			var nose := Vector2(-racer.global_transform.basis.z.x, -racer.global_transform.basis.z.z).normalized()
			slip = maxf(slip, rad_to_deg(absf(flatv.angle_to(nose))))
	Input.action_release("move_left")
	Input.action_release("jump")
	check(slip > 12.0, "handbrake turns slide (%.0f degrees of slip)" % slip)
	await _clear()
	# stunt ramp
	var ramp: Array = Stunts.RAMPS[0]
	var dir := Stunts.forward_of(ramp[2])
	var start := Vector3(ramp[0], 0.3, ramp[1]) - dir * 75.0
	main._place_player(start + Vector3(4, 0, 0))
	var jumper: Vehicle = await _car("falcon_rs", start, ramp[2])
	main.enter_vehicle(jumper)
	Game.money = 0
	Input.action_press("move_forward")
	var peak := 0.0
	var slowed := false
	for i in 600:
		await get_tree().physics_frame
		peak = maxf(peak, jumper.global_position.y)
		slowed = slowed or Engine.time_scale < 1.0
		if main.stunts.last_length > 0.0:
			break
	Input.action_release("move_forward")
	check(peak > 2.8 and main.stunts.last_length > 12.0, "ramp launches the car (%.1f m up, %.0f m long)" % [peak, main.stunts.last_length])
	check(slowed and Engine.time_scale == 1.0, "slow motion in the air, normal on landing")
	check(Game.money >= 250 and Game.flags.has("ramp_0"), "unique stunt pays once")
	await _clear()
	# burning car
	main._place_player(road + Vector3(30, 0, 0))
	var wreck: Vehicle = await _car("harbor_saloon", road)
	wreck.hurt(88.0)
	check(wreck.on_fire and not wreck.wrecked, "a crippled car catches fire first")
	await frames(330)
	check(wreck.wrecked and not wreck.on_fire, "then it explodes")
	await _clear()
	# thrown from a bike
	main._place_player(road)
	var bike: Vehicle = await _car("ankh_650", road)
	main.enter_vehicle(bike)
	main.crashed(bike, 18.0)
	await frames(5)
	check(p.vehicle == null and Game.health < Game.max_health(), "a hard crash throws the rider")
	await _clear()
	# long fall
	main._place_player(road)
	await frames(10)
	p.global_position.y = 22.0
	await frames(180)
	check(Game.health < Game.max_health() - 20.0, "a long fall hurts")
	await _clear()
	# respray
	var booth := Vector3(Stunts.SPRAYS[0].x, 0.3, Stunts.SPRAYS[0].y)
	main._place_player(booth + Vector3(0, 0, 20))
	var hot: Vehicle = await _car("harbor_saloon", booth + Vector3(0, 0, 12))
	main.enter_vehicle(hot)
	hot.health = 40.0
	Game.money = 500
	main.wanted.report(p.global_position, 3.0, true)
	hot.global_position = booth
	await frames(5)
	check(main.wanted.level == 0 and hot.health == 100.0 and Game.money == 400, "respray repairs and loses the watch")
	await _clear()
	# carjacking
	main._place_player(road + Vector3(-3, 0, 0))
	var taxi: Vehicle = await _car("ferryman_cab", road)
	taxi.driver = "ai"
	taxi.set_rider(true)
	taxi.set_physics_process(false)
	var people: int = main.population.peds.size()
	main.enter_vehicle(taxi)
	taxi.set_physics_process(true)
	var victim: NPC = main.population.peds.back()
	check(main.population.peds.size() == people + 1 and victim.stun > 0.0, "the driver is dragged out")
	check(victim.fig.scale.x > 0.0 and p.vehicle == taxi, "and the car is yours")
	await frames(130)
	check(victim.stun <= 0.0, "they pick themselves up")
	await _clear()
	# companions ride along
	main._place_player(road)
	var mate: NPC = await _person(road + Vector3(4, 0, 0), "gang", "brotherhood")
	mate.kind = "ally"
	mate.state = "follow"
	var sedan: Vehicle = await _car("harbor_saloon", road + Vector3(2, 0, 0))
	main.enter_vehicle(sedan)
	await frames(10)
	check(mate.state == "ride" and mate.visible, "a recruit takes the passenger seat")
	var from := sedan.global_position
	await hold("move_forward", 2.0)
	check(flat(mate.global_position, sedan.global_position) < 2.0 and flat(from, sedan.global_position) > 8.0, "and travels with the car")
	sedan.speed = 0.0
	main.exit_vehicle()
	await frames(10)
	check(mate.state == "follow" and mate.collision_layer == 4, "and steps out again")
	await _clear()
	# panic and horn
	main._place_player(road)
	var walker: NPC = await _person(road + Vector3(0, 0, -8), "civilian")
	walker.state = "idle"
	main.panic(road, 30.0)
	check(walker.state == "flee", "civilians run from gunfire")
	walker.state = "idle"
	var horn: Vehicle = await _car("harbor_saloon", road)
	main.honk(horn)
	check(walker.state == "flee", "the horn moves people out of the way")
	await _clear()
	# mission banner and saving the arsenal
	main.missions.start("m1")
	main.missions.fail("testing")
	check(main.hud.banner_title == "MISSION FAILED", "failure banner")
	for id in Arsenal.ORDER:
		Game.give(id, 5)
	Game.save_game(9)
	var kept := JSON.stringify(Game.ammo)
	Game.new_game()
	Game.load_game(9)
	check(Game.weapons.size() == 6 and Game.rounds("rifle") >= 5 and JSON.stringify(Game.ammo).length() == kept.length(), "weapons and ammunition survive a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH % 9))
	Game.from_dict({"ammo": 7, "weapons": ["fists", "pistol"]})
	check(Game.rounds("pistol") == 7, "older saves still load")
	main.new_game()

func test_feel() -> void:
	print("feel")
	main.new_game()
	await quiet()
	var p: Player = main.player
	var road := Vector3(-1056, 0.3, 3100)
	main._place_player(road + Vector3(-5, 0, 0))
	await frames(20)
	# walking to the door and climbing in
	var car: Vehicle = await _car("harbor_saloon", road)
	main.toggle_vehicle()
	await frames(2)
	check(p.entering != null and p.vehicle == null, "F starts a walk to the door")
	var went := p.global_position
	await frames(120)
	check(p.vehicle == car and p.entering == null and flat(went, car.global_position) < 6.0, "then the player climbs in")
	# bailing out at speed
	await hold("move_forward", 2.5)
	var speed := car.speed
	var at := car.global_position
	Game.health = Game.max_health()
	main.exit_vehicle()
	await frames(20)
	check(speed > 12.0 and Game.health < Game.max_health() and flat(at, car.global_position) > 2.0, "bailing out hurts and the car rolls on")
	await _clear()
	# jacking on foot with the animation
	main._place_player(road + Vector3(-4, 0, 0))
	var taxi: Vehicle = await _car("ferryman_cab", road)
	taxi.driver = "ai"
	taxi.ai_dir = Vector2(0, -1)
	taxi.ai_next = Vector2(-1056, 3072)
	taxi.set_rider(true)
	var people: int = main.population.peds.size()
	main.toggle_vehicle()
	await frames(120)
	check(p.vehicle == taxi and main.population.peds.size() == people + 1, "carjack: walk up, pull them out, get in")
	await _clear()
	# aim locks on, and the roll
	main._place_player(road)
	await frames(30)
	Game.give("pistol", 50)
	var foe: NPC = await _person(road + Vector3(0, 0, -10), "gang", "serpents")
	foe.state = "idle"
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	Input.action_press("aim")
	await frames(5)
	check(p.lock == foe, "aiming snaps to the target ahead")
	var here := p.global_position
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(3)
	check(p.roll_t > 0.0, "jump while aiming is a dodge roll")
	Input.action_release("jump")
	await frames(40)
	Input.action_release("move_right")
	check(flat(here, p.global_position) > 2.5 and absf(p.fig.rotation.x) < 0.05, "the roll covers ground and ends upright")
	Input.action_release("aim")
	await frames(5)
	check(p.lock == null, "letting go of aim releases the target")
	await _clear()
	# three-hit combo
	Game.weapon = 0
	main._place_player(road)
	await frames(20)
	var bag: NPC = await _person(road + Vector3(0, 0, -1.4), "gang", "serpents")
	bag.health = 500.0
	bag.armed = false
	bag.state = "idle"
	p.cam_yaw = 0.0
	p.rotation.y = 0.0
	var hits := []
	for i in 3:
		var before := bag.health
		p.cooldown = 0.0
		p.attack(false)
		hits.append(before - bag.health)
	check(hits[2] > hits[0] * 1.5 and bag.knock.length() > 4.0, "third punch is a finisher (%.0f then %.0f)" % [hits[0], hits[2]])
	# blocking
	Game.health = Game.max_health()
	p.blocking = true
	main.damage(p, 20.0, bag)
	check(Game.max_health() - Game.health < 6.0, "a raised guard soaks fists")
	await _clear()
	# cover
	main._place_player(road)
	await frames(20)
	var wall: Vehicle = await _car("harbor_van", road + Vector3(0, 0, -2.2), PI * 0.5)
	var from := road + Vector3(0, 1.4, -14)
	var aim: Vector3 = main.aim_point(p)
	check(main.cover_between(from, aim, p).distance_to(aim) > 0.5, "a parked van is cover")
	wall.global_position += Vector3(30, 0, 0)
	await frames(3)
	check(main.cover_between(from, aim, p).distance_to(aim) < 0.05, "open ground is not")
	await _clear()
	# weapon wheel
	Game.give("bat")
	Game.give("smg", 30)
	Game.weapon = 0
	Input.action_press("weapon_next")
	await frames(30)
	check(p.wheel_open and Engine.time_scale < 1.0, "holding Q opens the wheel and slows time")
	p.wheel_vec = Vector2(0.0, 1.0)  # six o'clock of four weapons
	Input.action_release("weapon_next")
	await frames(10)
	check(not p.wheel_open and Engine.time_scale == 1.0 and Game.weapon == 2, "releasing picks the slot pointed at")
	Input.action_press("weapon_next")
	await frames(3)
	Input.action_release("weapon_next")
	await frames(3)
	check(Game.weapon == 3, "a tap still cycles")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_1
	ev.pressed = true
	p._unhandled_input(ev)
	check(Game.current_weapon() == "fists", "number keys pick directly")
	# police bribes
	main.wanted.report(p.global_position, 3.0, true)
	var lvl: int = main.wanted.level
	var spot: Array = Pickups.SPOTS.filter(func(s): return s[2] == "bribe")[0]
	main._place_player(Vector3(spot[0], 0.3, spot[1]))
	await frames(10)
	check(main.wanted.level == lvl - 1, "a bribe removes one wanted level")
	await _clear()
	# sigils
	check(main.sigils.spots.size() == 24, "%d rival sigils placed" % main.sigils.spots.size())
	var spot_s: Dictionary = main.sigils.spots[0]
	var stand: Vector3 = spot_s.pos + Vector3(-1.2, 0.3, 0)
	main._place_player(stand)
	await frames(10)
	check(p.global_position.distance_to(stand) < 1.0, "there is room to stand at the board")
	var money := Game.money
	await hold("interact", 0.5)
	check(main.sigils.count() == 0, "a tap is not enough to paint")
	await frames(60)
	await hold("interact", 2.0)
	check(main.sigils.count() == 1 and Game.money > money, "holding Interact paints it over")
	for i in range(1, 6):
		main.sigils.paint(i)
	check(Game.weapons.has("bat") and main.sigils.count() == 6, "six sigils earn a weapon")
	await _clear()
	# vigilante
	main._place_player(road + Vector3(4, 0, 0))
	var patrol: Vehicle = await _car("vigil_patrol", road)
	main.enter_vehicle(patrol)
	main.wanted.reset()
	Game.money = 0
	check(main.activities.start_vigilante(), "vigilante work starts in a patrol car")
	var q: Vehicle = main.activities.quarry
	var q_from := q.global_position
	await frames(240)
	check(flat(q_from, q.global_position) > 25.0, "the suspect flees (%.0f m)" % flat(q_from, q.global_position))
	q.hurt(70.0)
	await frames(5)
	check(Game.money == 150 and main.activities.level == 2 and main.activities.quarry != q, "stopping them pays and the next one runs")
	await _clear()
	# medic
	main._place_player(road + Vector3(4, 0, 0))
	var amb: Vehicle = await _car("mercy_ambulance", road)
	main.enter_vehicle(amb)
	Game.money = 0
	check(main.activities.start_medic(), "medic shift starts in an ambulance")
	for i in 2:
		await _goto(main.activities.marker + Vector3(3, 0, 0))
		await frames(20)
	check(Game.money == 100 and main.activities.level == 2, "patient delivered, next call")
	await _clear()
	check(main.activities.patient == null or not is_instance_valid(main.activities.patient), "ending a shift clears the patient")
	# enemy drive-by
	main._place_player(road)
	await frames(10)
	var crew: Vehicle = main.population.spawn_gunners("serpents", p.global_position)
	Game.health = Game.max_health()
	Game.armor = 0.0
	for i in 900:
		await get_tree().physics_frame
		if Game.health < Game.max_health():
			break
	check(crew != null and Game.health < Game.max_health(), "a rival crew can shoot you from their car")
	await _clear()

func _menu_press(prefix: String) -> bool:
	for b in main.menus.box.get_children():
		if b is Button and b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false

func test_signature() -> void:
	print("signature")
	main.new_game()
	await quiet()
	var p: Player = main.player
	var road := Vector3(-1056, 0.3, 3100)
	main._place_player(road + Vector3(-4, 0, 0))
	await frames(20)
	# mod garage
	var car: Vehicle = await _car("harbor_saloon", road)
	main.enter_vehicle(car)
	Game.money = 5000
	main.garage_menu()
	check(_menu_press("Nitrous") and _menu_press("Hydraulics") and _menu_press("Rear spoiler") and _menu_press("Underglow") and _menu_press("Wheels"), "garage offers five modifications")
	main.menus.close()
	check(car.mods.nitro == 3 and car.has_hydraulics() and car.mods.spoiler and car.mods.has("neon") and car.mods.has("wheels") and Game.money == 3500,
		"they are fitted and paid for")
	await hold("move_forward", 1.0)
	var before := car.speed
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await frames(3)
	Input.action_release("sprint")
	await frames(60)
	Input.action_release("move_forward")
	check(car.mods.nitro == 2 and car.speed > before + 12.0, "nitrous fires (%.0f to %.0f m/s)" % [before, car.speed])
	car.speed = 0.0
	car.velocity = Vector3.ZERO
	await hold("hydraulics", 0.1)
	check(car.hop > 0.0 or car.hop_v > 0.0, "a sedan with hydraulics can hop")
	await frames(60)
	# storage keeps the work
	main.garage_menu()
	_menu_press("Store this")
	await frames(5)
	main.garage_collect()
	_menu_press("Take out")
	main.menus.close()
	await frames(5)
	var back: Vehicle = main.population.cars.back()
	check(back.mods.get("spoiler", false) and back.has_hydraulics(), "stored cars keep their modifications")
	await _clear()
	# lowrider contest
	main._place_player(Vector3(-816, 0.3, 3190))
	var low: Vehicle = await _car("grove_regal", Vector3(-816, 0.5, 3192))
	main.enter_vehicle(low)
	Game.money = 100
	check(main.minigames.start_lowrider(), "bounce contest starts in a lowrider")
	var hops := 0
	for i in 1500:
		await get_tree().physics_frame
		for n in main.minigames.notes:
			if n[2] == 0 and absf(n[0] - main.minigames.t) < 0.05:
				if main.minigames.press(n[1]):
					hops += 1
		if main.minigames.kind == "":
			break
	check(hops == Minigames.LOWRIDER_BEATS and Game.money == Minigames.LOWRIDER_PRIZE and not p.frozen, "a perfect run wins the purse")
	Game.money = 100
	main.minigames.start_lowrider()
	await frames(1100)
	check(main.minigames.kind == "" and Game.money == 0 and main.hud.banner_title == "OUT-BOUNCED", "missing the beat loses the entry fee")
	await _clear()
	# bench press
	main._place_player(road)
	await frames(10)
	Game.money = 100
	var muscle: float = Game.stats.muscle
	var build: float = p.look.build
	check(main.minigames.start_bench(), "bench press starts")
	for i in 70:
		await hold("move_left", 0.08)
		await frames(2)
		await hold("move_right", 0.08)
		await frames(2)
		if main.minigames.kind == "":
			break
	check(Game.stats.muscle > muscle + 2.0 and main.minigames.kind == "", "lifting builds muscle")
	Game.stats.muscle = 80.0
	Game.stats.fat = 70.0
	p.refresh_body()
	check(p.look.build > build + 0.2, "and the body shows it")
	Game.money = 100
	Game.stats.fat = 10.0
	main.diner_menu()
	_menu_press("Feast")
	main.menus.close()
	check(Game.stats.fat == 16.0, "eating adds weight")
	await _clear()
	# weapon skill
	Game.give("pistol", 400)
	Game.weapon = Game.weapons.find("pistol")
	check(Game.skill_level("pistol") == 0, "everyone starts a rookie")
	for i in 370:
		p.cooldown = 0.0
		p.fire("pistol", p.global_position + Vector3(0, 3, 0), p.global_position + Vector3(0, 30, 0), [p.get_rid()])
	check(Game.skill_level("pistol") >= 1, "practice raises the skill level")
	await _clear()
	# parachute
	main._place_player(Vector3(403, 1.0, 200))
	var heli: Vehicle = await _car("kestrel_scout", Vector3(400, MapData.height(400, 200) + 0.5, 200))
	main.enter_vehicle(heli)
	heli.global_position.y += 90.0
	Game.health = Game.max_health()
	main.exit_vehicle()
	await frames(20)
	check(p.falling and p.vehicle == null, "bail out of an aircraft in flight")
	await hold("jump", 0.1)
	await frames(20)
	check(p.canopy != null and p.velocity.y > -12.0, "open the parachute (%.0f m/s)" % p.velocity.y)
	for i in 2400:
		await get_tree().physics_frame
		if not p.falling:
			break
	check(not p.falling and p.canopy == null and Game.health == Game.max_health(), "and land unhurt")
	heli.queue_free()
	await _clear()
	main._place_player(Vector3(403, MapData.height(403, 200) + 8.0, 200))
	p.drop_from(Vector3.ZERO)
	for i in 1200:
		await get_tree().physics_frame
		if not p.falling:
			break
	check(Game.health < Game.max_health(), "without it the landing hurts")
	await _clear()
	# phone
	main._place_player(road)
	await frames(10)
	main.phone.reset()
	Game.flags.erase("call_welcome")
	main.phone.tick(100.0)
	check(main.phone.active.get("id", "") == "welcome", "the phone rings")
	await frames(200)
	check(main.hud.subtitle.begins_with("Master Sean:") and not p.frozen, "the call plays without stopping you")
	await frames(600)
	check(main.phone.active.is_empty() and not main.phone.eligible(main.phone.calls[0]), "and does not ring twice")
	for c in main.phone.calls:
		check(c.get("after", "") == "" or not main.missions.mission(c.after).is_empty(), "call trigger exists: " + c.id)
	# casino
	Game.money = 1000
	check(main.total([1, 13]) == 21 and main.total([1, 1, 9]) == 21 and main.total([10, 12, 5]) == 25, "card totals")
	var paid := 0.0
	for a in 5:
		for b in 5:
			for c in 5:
				paid += main.slot_pay(a, b, c)
	check(paid / 125.0 < 20.0 and paid / 125.0 > 15.0, "slots favour the house (%.1f back per $20)" % (paid / 125.0))
	check(main.deal() and main.hand.size() == 2 and Game.money == 950, "blackjack deals")
	main.stand()
	check(main.hand.is_empty() and Game.money in [950, 1000, 1050], "and settles the bet")
	main.casino_menu()
	check(main.menus.is_open(), "casino menu opens")
	main.menus.close()
	# ramming traffic
	main._place_player(road + Vector3(-4, 0, 0))
	var mine: Vehicle = await _car("serpent_gt", road + Vector3(0, 0, 25))
	var theirs: Vehicle = await _car("ibis_compact", road)
	main.enter_vehicle(mine)
	var at := theirs.global_position
	await hold("move_forward", 2.5)
	await frames(60)
	check(mine.health < 100.0 and mine.speed < 15.0, "driving into something at speed is a crash (%.0f%% health)" % mine.health)
	check(flat(at, theirs.global_position) > 1.0, "a rammed car gets shoved (%.1f m)" % flat(at, theirs.global_position))
	await _clear()

func _start(id: String) -> void:
	check(main.missions.start(id), id + " starts")
	await frames(3)
	await skip_dialogue()
	await frames(5)

func _finish_talk(id: String) -> void:
	await frames(5)
	await skip_dialogue()
	await frames(3)
	check(Game.missions_done.has(id), id + " complete")

func test_chapter_two() -> void:
	print("chapter II")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	Game.missions_done = ["m1", "m2", "m3", "m4", "m5", "m6"]
	Game.money = 1000
	check(ms.next_available().id == "m7", "chapter II follows chapter I")
	# m7: paint the walls
	await _start("m7")
	for i in 3:
		check(ms.marker != null, "radar points at a sigil")
		main.sigils.paint(i)
		await frames(3)
	await _finish_talk("m7")
	# m8: recruit two disciples and bring them in
	await _start("m8")
	check(ms.disciples.size() == 2, "two disciples are waiting")
	for n in ms.disciples.duplicate():
		main._place_player(n.global_position + Vector3(0, 0.2, 2.2))
		await frames(10)
		p.cam_yaw = 0.0
		p.rotation.y = 0.0
		main.recruit()
		await frames(5)
	check(ms.step.type == "goto", "both recruited despite the reputation cap")
	await _goto(ms.marker)
	await _finish_talk("m8")
	for n in main.population.peds:
		if is_instance_valid(n) and n.kind == "ally":
			n.queue_free()
	await quiet()
	# m9: tail the courier, first badly, then well
	await _start("m9")
	var q: Vehicle = ms.quarry
	check(q != null, "a courier car to follow")
	for i in 600:
		await get_tree().physics_frame
		if Game.mission_active == "":
			break
		p.global_position = q.global_position + Vector3(0, 0.5, 4.0)
	check(Game.mission_active == "" and not Game.missions_done.has("m9"), "crowding the courier fails the job")
	await quiet()
	await _start("m9")
	q = ms.quarry
	for i in 3600:
		await get_tree().physics_frame
		if ms.step.get("type") != "tail" or not is_instance_valid(q):
			break
		var back := -Vector3(q.ai_dir.x, 0, q.ai_dir.y) * 25.0
		p.global_position = q.global_position + back + Vector3(0, 0.3, 0)
		p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
	await _finish_talk("m9")
	await quiet()
	# m10: the lookouts
	await _start("m10")
	check(Game.weapons.has("smg") and Game.rounds("smg") >= 180 and ms.step.type == "defeat", "the job comes with a weapon")
	for f in ms._foes:
		f.hurt(999.0, p)
	await _finish_talk("m10")
	await quiet()
	# m11: hot food, on the clock
	await _start("m11")
	var van: Vehicle = null
	for v in main.population.cars:
		if is_instance_valid(v) and v.has_meta("mission") and v.spec.id == "temple_kitchen_van":
			van = v
	await _goto(van.global_position + Vector3(-2.5, 0, 0))
	main.enter_vehicle(van)
	await frames(5)
	check(ms.time_left > 30.0 and ms.objective().ends_with("s"), "a countdown is running")
	ms.time_left = 0.05
	await frames(10)
	check(Game.mission_active == "", "running out of time fails it")
	main.exit_vehicle()
	await quiet()
	await _start("m11")
	for v in main.population.cars:
		if is_instance_valid(v) and v.has_meta("mission") and v.spec.id == "temple_kitchen_van" and not v.is_queued_for_deletion():
			van = v
	await _goto(van.global_position + Vector3(-2.5, 0, 0))
	main.enter_vehicle(van)
	await frames(5)
	for i in 3:
		await _goto(ms.marker)
		await frames(10)
	await _finish_talk("m11")
	main.exit_vehicle()
	await quiet()
	# m12: chase, take the case, deliver it
	main._place_player(Vector3(-864, 0.3, 3040))
	await _start("m12")
	q = ms.quarry
	var from := q.global_position
	await frames(150)
	check(flat(from, q.global_position) > 15.0, "the courier runs")
	main.damage(q, 120.0, p)
	await frames(5)
	check(ms.step.type == "collect", "wrecking or crippling the car stops him")
	await frames(10)
	if ms.step.type == "collect":
		await _goto(ms.marker)
	check(ms.step.get("type") == "goto", "the case is recovered")
	Game.health = Game.max_health()
	main.wanted.reset()
	await _goto(ms.marker)
	await _finish_talk("m12")
	await quiet()
	# m13: three waves
	main._place_player(Vector3(-960, 0.3, 2640))
	await _start("m13")
	var seen := 0
	for w in 6:
		if ms.step.get("type") != "survive":
			break
		seen = maxi(seen, ms.wave)
		for f in ms._foes:
			if is_instance_valid(f) and f.alive():
				f.hurt(999.0, p)
		Game.health = Game.max_health()
		await frames(10)
	check(seen == 3, "three waves attack the Temple")
	await _finish_talk("m13")
	check(Game.missions_done.size() == 13 and main.hud.banner_title == "CHAPTER II COMPLETE", "Chapter II finished (%d missions done)" % Game.missions_done.size())
	await quiet()

func test_scenes() -> void:
	print("scenes and street life")
	main.new_game()
	await quiet()
	var p: Player = main.player
	var jacob: NPC = main.givers.jacob
	main._place_player(jacob.global_position + Vector3(0, 0.2, 2.5))
	await frames(20)
	Game.dialogue_requested.emit([["Sir Jacob", "Sit."], ["Moshe Reed", "Here?"], ["Min-Hapi", "Anywhere."]], Callable())
	await frames(5)
	check(main.cutscene.active and p.cinematic and main.cutscene.speaker == jacob, "a cutscene frames the speaker")
	var first: Vector3 = p.cam.global_position
	check(first.distance_to(jacob.global_position) < 4.0 and jacob.talking, "close on Sir Jacob, who gestures")
	check(not main.marker_node.visible, "no mission marker in the shot")
	main.hud.advance_dialogue()
	await frames(3)
	check(main.cutscene.speaker == p and p.cam.global_position.distance_to(first) > 1.0, "reverse shot on the reply")
	main.hud.advance_dialogue()
	await frames(3)
	check(main.cutscene.speaker is MinHapi, "Min-Hapi appears to speak")
	main.hud.advance_dialogue()
	await frames(5)
	check(not main.cutscene.active and not p.cinematic and not p.frozen, "control returns afterwards")
	# street life
	main._place_player(Vector3(-1056, 0.3, 3040))
	await frames(10)
	var group: Array = main.street.spawn_group("chat", Vector3(-1046.8, 0.1, 3040))
	await frames(5)
	check(group.size() == 2 and group[0].pose == "talk" and group[0].state == "idle", "people stop to chat")
	main.panic(group[0].global_position, 10.0)
	await frames(5)
	check(group[0].state == "flee", "and run when shooting starts")
	main._place_player(Vector3(-1056, 0.3, 3100))
	await frames(5)
	var flock: Dictionary = main.street.spawn_flock(p.global_position + Vector3(12, 0, 0))
	await frames(10)
	check(not flock.flying, "pigeons peck quietly at a distance")
	p.teleport(flock.node.position + Vector3(2, 0.3, 0))
	await frames(40)
	check(flock.flying and flock.birds[0].node.position.y > 0.8, "and take off when you come close")
	main.street.reset()


func _meshes(n: Node) -> int:
	var total := 0
	if n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			total += n.mesh.surface_get_array_len(i)
	for c in n.get_children():
		total += _meshes(c)
	return total

func test_looks() -> void:
	print("looks")
	await quiet()
	var was := Settings.detail
	Settings.detail = true
	main.streamer.refresh()
	main._place_player(Vector3(-1056, 0.3, 3050))
	await frames(20)
	var high := _meshes(main.streamer)
	Settings.detail = false
	main.streamer.refresh()
	main.streamer.load_all_now(main.player.global_position)
	await frames(20)
	var low := _meshes(main.streamer)
	check(low > 0 and low < high * 0.97, "low world detail draws less (%d against %d vertices)" % [low, high])
	Settings.detail = was
	main.streamer.refresh()
	check(Backdrop.skyline(Vector2(0, -3000), Vector2(0, 3100)).z > 0.0, "a far city shows on the horizon")
	var here := Vector3(-960, 0, 3168)  # Emerald Grove
	Game.set_turf("emerald_grove", "serpents")
	var red := SkyCycle.turf_colour(here)
	Game.set_turf("emerald_grove", "brotherhood")
	var green := SkyCycle.turf_colour(here)
	check(red.r > red.g and green.g > green.r, "the sky takes the colour of whoever holds the ground")
	check(SkyCycle.turf_colour(Vector3(400, 0, 200)).a == 0.0, "open country stays neutral")
	check(Backdrop.skyline(Vector2(0, 3000), Vector2(0, 3100)).z == 0.0, "none while you are inside it")

## Every converted body must load whole: in range, human-sized, no stretched triangles.
func test_bodies() -> void:
	print("bodies")
	var bad := []
	var count := 0
	for sex in ["male", "female"]:
		for shape in ["mid", "fit", "big"]:
			for face in ["african", "asian", "caucasian"]:
				var id := "%s_%s_%s" % [sex, shape, face]
				var d := BodyData.load_body(id)
				if d == null:
					bad.append(id + " missing")
					continue
				count += 1
				var n := d.pos.size()
				var longest := 0.0
				var high := 0.0
				var in_range := d.index.size() % 3 == 0 and not d.index.is_empty()
				for i in d.index:
					in_range = in_range and i >= 0 and i < n
				if in_range:
					for i in range(0, d.index.size(), 3):
						var a := d.pos[d.index[i]]
						var b := d.pos[d.index[i + 1]]
						var c := d.pos[d.index[i + 2]]
						longest = maxf(longest, maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))))
				for p in d.pos:
					high = maxf(high, p.y)
				var weighted := true
				for i in n:
					weighted = weighted and d.bones[i * 4] < 11 and absf(d.weights[i * 4] + d.weights[i * 4 + 1] - 1.0) < 0.01
				if not in_range or longest > 0.45 or high < 1.6 or high > 1.9 or not weighted:
					bad.append("%s (range %s, longest edge %.2f, height %.2f)" % [id, in_range, longest, high])
	check(count == 18 and bad.is_empty(), "18 bodies are sound %s" % str(bad.slice(0, 3)))

func _clear_guards() -> void:
	for f in main.missions._foes:
		if is_instance_valid(f) and f.alive():
			f.hurt(9999.0, main.player)
	Game.health = Game.max_health()
	await frames(10)

func test_chapter_three() -> void:
	print("chapter III")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	for m in Game.missions:
		if int(m.chapter) < 3:
			Game.missions_done.append(m.id)
	Game.money = 1000
	var hatch := Vector3(1008, 0.3, 2762)
	check(ms.next_available().id == "m14", "chapter III follows chapter II")
	# m14
	await _start("m14")
	await _goto(ms.marker)
	await frames(10)
	await _clear_guards()
	await _finish_talk("m14")
	# m15
	await _start("m15")
	var q: Vehicle = ms.quarry
	for i in 4000:
		await get_tree().physics_frame
		if ms.step.get("type") != "tail" or not is_instance_valid(q):
			break
		p.global_position = q.global_position - Vector3(q.ai_dir.x, 0, q.ai_dir.y) * 25.0 + Vector3(0, 0.3, 0)
		p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
	await _finish_talk("m15")
	await quiet()
	# m16: the first descent, on real physics inside the vault
	await _start("m16")
	await _goto(hatch)
	await frames(20)
	check(Vault.contains(p.global_position) and p.is_on_floor(), "the hatch leads to a solid floor below")
	var start := p.global_position
	p.cam_yaw = 0.0
	await hold("move_forward", 1.5)
	check(flat(start, p.global_position) > 4.0 and Vault.contains(p.global_position), "you can walk about in it")
	var up := PhysicsRayQueryParameters3D.create(Vault.at(Vector3(0, 2, 20)), Vault.at(Vector3(0, 14, 20)), 1)
	check(not p.get_world_3d().direct_space_state.intersect_ray(up).is_empty(), "it has a ceiling")
	check(MapData.region_name(p.global_position.x, p.global_position.z) == "Martian Cistern" and (main._find_context().is_empty() or main._find_context()[0] != "Fish"), "and is not mistaken for the sea")
	p.global_position = Vault.at(Vector3(-28, 0.3, 20))
	p.cam_yaw = PI * 0.5
	await hold("move_forward", 2.0)
	check(p.global_position.x > Vault.ORIGIN.x - Vault.HALF, "and the walls hold")
	check(ms.step.type == "defeat", "guards are waiting")
	p.global_position = Vault.at(Vector3(0, 0.3, 8))
	await frames(10)
	check(ms._foes.any(func(f): return f.state == "fight"), "and come at you when they see you")
	p.global_position = Vault.at(Vector3(14, 0.3, -14))
	p.velocity = Vector3.ZERO
	p.cam_yaw = 0.0
	await hold("move_forward", 1.2)
	check(p.global_position.z > Vault.at(Vector3(0, 0, -17)).z, "the cell gate is shut")
	await _clear_guards()
	await _goto(ms.marker)
	await frames(10)
	if ms.step.type == "collect":
		await _goto(ms.marker)
	check(ms.step.get("type") == "goto", "ledger taken")
	await _goto(ms.marker)
	await frames(10)
	check(not Vault.contains(p.global_position), "the ladder brings you back up")
	await _finish_talk("m16")
	await quiet()
	# m17: escort, first losing them
	await _start("m17")
	await _goto(hatch)
	await frames(10)
	await _clear_guards()
	await _goto(ms.marker)
	await frames(10)
	await skip_dialogue()
	await frames(5)
	check(ms.step.type == "escort" and ms.escortee != null and ms.escortee.kind == "ally", "the prisoner follows")
	await frames(70)
	check(main.vault.gate_open and main.vault.gate.position.y > 4.0, "the cell gate lifts for them")
	ms.escortee.hurt(9999.0, null)
	await frames(10)
	check(Game.mission_active == "" and not Vault.contains(p.global_position), "losing them fails the job and returns you above ground")
	await quiet()
	check(ms.objective().begins_with("Retry"), "you are told you can retry")
	p.global_position = Vault.HATCH
	await frames(10)
	check(not main._find_context().is_empty() and main._find_context()[0].begins_with("Go back down"), "the hatch offers it")
	main.interact()
	await frames(10)
	check(Game.mission_active == "m17" and Vault.contains(p.global_position) and ms.step.type == "defeat", "and you restart inside, not at the Temple")
	await _clear_guards()
	await _goto(ms.marker)
	await frames(10)
	await skip_dialogue()
	await frames(5)
	var from := ms.escortee.global_position
	p.global_position = Vault.at(Vector3(0, 0.3, 24))
	for i in 900:
		await get_tree().physics_frame
		Game.health = Game.max_health()
		if ms.step.get("type") != "escort":
			break
	check(ms.step.get("type") != "escort" and from.distance_to(Vault.at(Vector3(0, 0.3, 24))) > 20.0, "Ilvenn walks to the ladder with you")
	await _finish_talk("m17")
	await quiet()
	# m18: the wheels
	await _start("m18")
	await _goto(hatch)
	await frames(10)
	check(ms.step.type == "activate" and ms.time_left > 60.0, "three wheels against the clock")
	await frames(240)
	check(main.vault.water.visible and main.vault.water.position.y > 0.05, "the water rises while you work")
	for i in 3:
		p.global_position = Vault.at(Vault.VALVES[i] + Vector3(0, 0, 1.6))
		p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
		await frames(5)
		main.interact()
		await frames(5)
		if i == 0:
			check(ms._foes.size() == 2 and ms._foes[0].state == "fight", "turning a wheel brings guards")
	check(ms.step.type == "goto", "all three turned")
	await _goto(ms.marker)
	await _finish_talk("m18")
	await quiet()
	# m19: chase, boss, choice
	main._place_player(Vector3(576, 0.3, 2760))
	await _start("m19")
	main.damage(ms.quarry, 130.0, p)
	await frames(10)
	check(ms.step.type == "boss" and ms.boss != null and ms.boss.health > 400.0, "Vane climbs out fighting")
	check(ms.boss.fig.scale.y > 1.1 and ms.boss.label_name == "Cassius Vane", "and looks like nobody else")
	await frames(3)
	check(not main.marker_node.visible, "with no beacon over them")
	await _clear_guards()
	await frames(5)
	await skip_dialogue()
	await frames(5)
	check(main.menus.current == "choice", "his fate is yours to choose")
	main.menus.close()
	ms._chosen(0)
	await frames(3)
	await skip_dialogue()
	await frames(3)
	await _finish_talk("m19")
	check(Game.missions_done.size() == 19 and main.hud.banner_title == "CHAPTER III COMPLETE", "Chapter III finished")
	check(Game.territories.redwater.owner == "brotherhood", "and Redwater changes hands")
	await quiet()

func _into_studio(hold_step: String) -> void:
	await _goto(Studio.DOOR)
	await frames(15)
	check(Studio.contains(main.player.global_position) and main.missions.step.get("type") == hold_step, "inside the studio for the %s" % hold_step)

func test_chapter_four() -> void:
	print("chapter IV")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	for m in Game.missions:
		if int(m.chapter) < 4:
			Game.missions_done.append(m.id)
	Game.money = 1000
	check(ms.next_available().id == "m20", "chapter IV follows chapter III")
	# m20: the drive north
	await _start("m20")
	var car: Vehicle = main.population.spawn_vehicle("grove_regal", Vector3(2400, 0.4, -2688), 0.0)
	main._place_player(car.global_position + Vector3(2, 0.2, 0))
	await frames(10)
	main.enter_vehicle(car)
	await frames(20)
	await _clear_guards()
	await _finish_talk("m20")
	main.exit_vehicle()
	await quiet()
	# m21: the limousine
	await _start("m21")
	var q: Vehicle = ms.quarry
	check(q != null and q.spec.id == "crown_limousine", "the long car sets off")
	for i in 4000:
		await get_tree().physics_frame
		if ms.step.get("type") != "tail" or not is_instance_valid(q):
			break
		p.global_position = q.global_position - Vector3(q.ai_dir.x, 0, q.ai_dir.y) * 25.0 + Vector3(0, 0.3, 0)
		p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
	await _goto(ms.marker)
	await _finish_talk("m21")
	await quiet()
	# m22: stealth
	await _start("m22")
	await _into_studio("sneak")
	await frames(10)
	var guard: NPC = ms._foes[0]
	check(ms._foes.size() == 4 and guard.state == "walk", "four watchers walk their rounds")
	var from := guard.global_position
	await frames(90)
	check(flat(from, guard.global_position) > 1.0, "and they do move")
	for f in ms._foes:
		f.set_physics_process(false)
		f.global_position = Studio.at(Vector3(25, 0.2, 25))
	guard.global_position = Studio.at(Vector3(-12, 0.2, 5))
	guard.rotation.y = 0.0  # looking north, at the screen
	p.global_position = Studio.at(Vector3(-12, 0.2, 13))
	p.velocity = Vector3.ZERO
	await frames(5)
	check(not ms.seen_by(guard), "behind them, you are not seen")
	guard.rotation.y = PI  # turns round
	await frames(5)
	check(ms.seen_by(guard), "standing over a screen, you are")
	Input.action_press("crouch")
	await frames(10)
	check(not ms.seen_by(guard), "crouched behind it, you are not")
	Input.action_release("crouch")
	await frames(100)
	check(ms.alarmed and ms.step.type == "sneak", "linger and the alarm sounds, but the job goes on")
	await _clear_guards()
	await _goto(ms.marker)
	await frames(10)
	await skip_dialogue()
	await frames(5)
	await _goto(ms.marker)
	await frames(10)
	check(not Vault.contains(p.global_position), "back out into the plaza")
	await _finish_talk("m22")
	await quiet()
	# m23: the presenter
	await _start("m23")
	await _into_studio("defeat")
	await _clear_guards()
	await frames(60)
	check(ms.step.type == "escort" and ms.escortee != null and ms.escortee.state == "idle" and flat(ms.escortee.global_position, Studio.at(Vector3(20, 0, -25))) < 2.0, "Delia waits across the floor")
	p.global_position = ms.escortee.global_position + Vector3(-2, 0.2, 2)
	p.velocity = Vector3.ZERO
	await frames(10)
	check(ms.escortee.state == "follow" and ms.step.type == "escort", "and comes once you reach her")
	p.global_position = Studio.at(Vector3(0, 0.3, 25))
	for i in 1500:
		await get_tree().physics_frame
		Game.health = Game.max_health()
		if ms.step.get("type") != "escort":
			break
	check(ms.step.get("type") == "goto", "and reaches the door")
	await frames(60)
	check(flat(ms.escortee.global_position, p.global_position) < 20.0, "she comes out with you")
	await _goto(ms.marker)
	await _finish_talk("m23")
	await quiet()
	# m24: fail once, retry, then break the transmitters with real bullets
	await _start("m24")
	await _into_studio("destroy")
	ms.fail("testing")
	await frames(10)
	check(not Vault.contains(p.global_position) and ms.objective().begins_with("Retry at the door"), "failing puts you outside the studio door")
	p.global_position = Studio.DOOR
	await frames(10)
	main.interact()
	await frames(15)
	check(Studio.contains(p.global_position) and Game.mission_active == "m24", "and you can go straight back in")
	if ms.step.type != "destroy":
		await frames(10)
	for i in 3:
		var core: Vector3 = Studio.at(Studio.CORES[i])
		for shot in 12:
			Game.give("rifle", 1)
			p.fire("rifle", core + Vector3(0, 1.6, 4), core + Vector3(0, 1.6, 0), [p.get_rid()])
			await frames(2)
		check(main.studio.health[i] <= 0.0, "transmitter %d shot out" % (i + 1))
		Game.health = Game.max_health()
	check(ms.step.type == "goto", "the city goes off air")
	await _clear_guards()
	await _goto(ms.marker)
	await _finish_talk("m24")
	await quiet()
	# m25: Marant
	await _start("m25")
	await _into_studio("boss")
	check(ms.boss != null and ms.boss.label_name == "Madame Marant" and Studio.contains(ms.boss.global_position), "she waits on her own stage")
	ms.boss.hurt(300.0, p)
	await frames(5)
	check(ms._foes.size() == 4, "half beaten, she calls security")
	await _clear_guards()
	await frames(5)
	await skip_dialogue()
	await frames(5)
	check(main.menus.current == "choice", "her fate is yours")
	main.menus.close()
	ms._chosen(0)
	await frames(3)
	await skip_dialogue()
	await frames(3)
	await _goto(ms.marker)
	await frames(10)
	await _finish_talk("m25")
	check(Game.missions_done.size() == 25 and main.hud.banner_title == "CHAPTER IV COMPLETE", "Chapter IV finished")
	check(Game.territories.violet_strip.owner == "brotherhood", "and the Violet Strip is yours")
	await quiet()

func test_movement() -> void:
	print("movement")
	main.new_game()
	await quiet()
	var p: Player = main.player
	var road := Vector3(-1056, 0.3, 3060)
	main._place_player(road)
	p.cam_yaw = 0.0
	await frames(30)
	var speed := func() -> float: return Vector2(p.velocity.x, p.velocity.z).length()
	Input.action_press("move_forward")
	await frames(4)
	check(speed.call() > 0.3 and speed.call() < Player.JOG - 1.0, "speed builds rather than snapping on (%.1f)" % speed.call())
	await frames(60)
	check(absf(speed.call() - Player.JOG) < 0.4, "settling into a jog")
	Input.action_press("walk")
	await frames(40)
	check(absf(speed.call() - Player.WALK) < 0.4, "holding walk slows to a stroll")
	Input.action_release("walk")
	Input.action_press("sprint")
	await frames(60)
	check(speed.call() > 6.8 and p.cam.fov > 72.0, "sprinting, with the view opening up")
	var h := p.heading
	Input.action_press("move_right")
	await frames(3)
	check(absf(angle_difference(h, p.heading)) < 0.5, "a sprint turns in an arc")
	await frames(30)
	check(absf(angle_difference(h, p.heading)) > 0.5, "and does come round")
	Input.action_release("move_right")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await frames(40)
	check(speed.call() < 0.1, "and you come to rest")
	main._place_player(road)
	p.cam_yaw = 0.0
	await frames(20)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	var landed := false
	var airborne := false
	for i in 90:
		await frames(1)
		airborne = airborne or (not p.is_on_floor() and p.air_t > 0.1)
		landed = landed or p.land_t > 0.0
	check(airborne and landed, "a jump ends in a landing")
	# a wall to climb
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 2.0, 1.5)
	shape.shape = box
	wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = Vector3(road.x, p.global_position.y + 1.0, road.z - 1.6)
	p.rotation.y = 0.0
	var floor_y := p.global_position.y
	await frames(5)
	check(p._try_climb(), "a ledge in front can be grabbed")
	await frames(10)
	check(p.climbing > 0.55 and p.global_position.y < floor_y + 1.2, "first hanging from it")
	await frames(60)
	check(p.climbing == 0.0 and p.global_position.y > floor_y + 1.6, "then hauling up on top")
	wall.queue_free()
	# fists
	main._place_player(road)
	await frames(20)
	Game.weapon = 0
	p.combo = 0
	p.cooldown = 0.0
	p.attack(false)
	p.cooldown = 0.0
	p.attack(false)
	check(p.fig.punch_left, "punches alternate hands")
	p.cooldown = 0.0
	p.attack(false)
	check(p.fig.kick_t > 0.0, "the third blow is a kick")
	p.fig.kick_t = 0.0
	p.combo = 0
	p.cooldown = 0.0
	p.pace = Player.SPRINT
	p.attack(false)
	check(p.fig.kick_t > 0.0, "a running attack is a flying kick")
	# stepping out of a car
	await frames(30)
	var car: Vehicle = await _car("harbor_saloon", road + Vector3(3, 0, 0))
	main.enter_vehicle(car)
	await frames(20)
	main.exit_vehicle()
	await frames(2)
	check(p.fig.position.length() > 0.2, "you are seen stepping out")
	await frames(40)
	check(p.fig.position.length() < 0.01, "and end up standing by the door")
	car.queue_free()
	await quiet()

func _ride(id: String, at: Vector3) -> Vehicle:
	var v: Vehicle = await _car(id, at)
	main.enter_vehicle(v)
	await frames(30)
	return v

func test_driving_feel() -> void:
	print("driving feel")
	main.new_game()
	await quiet()
	var p: Player = main.player
	var road := Vector3(-1056, 0.4, 3120)
	main._place_player(road + Vector3(-4, 0, 0))
	await frames(20)
	var car: Vehicle = await _ride("harbor_saloon", road)
	car.rotation.y = 0.0
	Input.action_press("move_forward")
	await frames(20)
	var squat := car.body_root.rotation.x
	check(squat > 0.015, "the nose lifts as you pull away (%.3f)" % squat)
	await frames(70)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await frames(12)
	check(car.body_root.rotation.x < -0.015, "and dips as you brake")
	Input.action_release("move_back")
	Input.action_press("move_forward")
	await frames(60)
	var laid: int = main.skids.count
	Input.action_press("move_left")
	Input.action_press("jump")
	await frames(20)
	check(car.body_root.rotation.z < -0.02, "the body rolls out of a corner")
	await frames(20)
	check(main.skids.count > laid + 3 and car.tyre_smoke != null, "a handbrake turn leaves marks and smoke (%d strips)" % (main.skids.count - laid))
	Input.action_release("jump")
	Input.action_release("move_left")
	Input.action_release("move_forward")
	# burnout and doughnut
	car.global_position = road
	car.speed = 0.0
	car.velocity = Vector3.ZERO
	car.rotation.y = 0.0
	await frames(60)
	Input.action_press("jump")
	Input.action_press("move_forward")
	await frames(5)
	var from := car.global_position
	Input.action_press("move_left")
	await frames(50)
	check(car.burnout and flat(from, car.global_position) < 1.0 and car.tyre_smoke.emitting, "brake and throttle spin the wheels on the spot")
	check(absf(angle_difference(0.0, car.rotation.y)) > 1.0, "and steering swings it round")
	Input.action_release("move_left")
	Input.action_release("jump")
	await frames(3)
	check(car.speed > 5.0, "let go of the brake and it launches")
	Input.action_release("move_forward")
	main.exit_vehicle()
	car.queue_free()
	await frames(20)
	# bikes
	main._place_player(road + Vector3(-4, 0, 0))
	await frames(10)
	var bike: Vehicle = await _ride("ankh_650", road)
	bike.rotation.y = 0.0
	Game.money = 100
	Input.action_press("move_forward")
	await frames(60)
	Input.action_press("crouch")
	await frames(150)
	var front: Node3D = bike.wheels[0].get_parent()
	check(bike.wheelie > 0.5 and front.position.y > front.get_meta("rest").y + 0.4, "crouch pulls a wheelie")
	Input.action_release("crouch")
	Input.action_release("move_forward")
	await frames(60)
	check(bike.wheelie < 0.05 and Game.money > 100, "a long one pays")
	bike.speed = 25.0
	var hp := Game.health
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 4, 1)
	shape.shape = box
	wall.add_child(shape)
	main.add_child(wall)
	wall.global_position = bike.global_position + Vector3(0, 1.5, -8)
	bike.rotation.y = 0.0
	Input.action_press("move_forward")
	await frames(60)
	Input.action_release("move_forward")
	check(p.vehicle == null and Game.health < hp, "hit a wall on a bike and you come off it")
	wall.queue_free()
	bike.queue_free()
	Game.health = Game.max_health()
	await quiet()

func test_seating() -> void:
	print("seating")
	main.new_game()
	await quiet()
	var road := Vector3(-1056, 0.4, 3120)
	main._place_player(road + Vector3(-6, 0, 0))
	await frames(10)
	var bad := []
	var tried := 0
	for spec in Game.vehicles:
		if spec.get("class", "car") not in ["car", "bike"]:
			continue
		var v: Vehicle = main.population.spawn_vehicle(spec.id, road, 0.0)
		v.driver = "player"
		v.set_rider(true)
		v.driver = ""
		var bike: bool = v.cls() == "bike"
		var bar := Vector3(0, 1.12, -float(spec.l) * 0.38 + 0.3)
		for i in 2:
			var want: Vector3 = bar + Vector3((i * 2 - 1) * 0.3, 0, 0) if bike else v.wheel_at + Vector3((i * 2 - 1) * 0.16, 0.02, 0.02)
			var got: Vector3 = v.rider.transform * v.rider.limb_end(i)
			if got.distance_to(want) > 0.07:
				bad.append("%s hand %d off by %.2f" % [spec.id, i, got.distance_to(want)])
		if bike:
			for i in 2:
				var foot: Vector3 = v.rider.transform * v.rider.limb_end(2 + i)
				var peg := Vector3((i * 2 - 1) * 0.25, 0.45, 0.06)
				if spec.shape == "pedal":
					peg = v.pedals[i].position + Vector3(0, 0.1, 0.03)
				elif i == 0:
					peg = Vector3(-0.46, 0.14, -0.2)  # parked: one foot down
				if foot.distance_to(peg) > 0.09:
					bad.append("%s foot %d off by %.2f" % [spec.id, i, foot.distance_to(peg)])
		var hip: Vector3 = v.rider.transform * v.rider.skeleton.get_bone_global_pose(0).origin
		if bike and (hip.y < 0.92 or hip.y > 1.06):
			bad.append("%s hips at %.2f" % [spec.id, hip.y])
		tried += 1
		v.free()
	check(bad.is_empty(), "riders meet the grips, wheel and pegs of %d vehicles %s" % [tried, str(bad.slice(0, 6))])
	var bmx: Vehicle = await _ride("grove_bmx", road)
	var before: Vector3 = bmx.rider.limb_end(2)
	Input.action_press("move_forward")
	await frames(20)
	var moved: Vector3 = bmx.rider.limb_end(2)
	await frames(9)
	Input.action_release("move_forward")
	check(before.distance_to(moved) > 0.03 or moved.distance_to(bmx.rider.limb_end(2)) > 0.03, "legs go round as you pedal")
	main.exit_vehicle()
	bmx.queue_free()
	await frames(10)
	main.exit_vehicle()
	await frames(30)
	main.street.spawn_group("bench", road + Vector3(9, 0, 0))
	await frames(5)
	var sitter: NPC = main.street.groups[-1].people[0]
	var bench: Node3D = sitter.get_children().filter(func(c): return c is Node3D and c.top_level)[0]
	check(bench.global_basis.is_equal_approx(Basis()), "a bench lies along the pavement, under the people on it")
	var moto: Vehicle = await _car("ankh_650", road)
	main._place_player(road + Vector3(-2, 0, 0))
	await frames(20)
	main.toggle_vehicle()
	var swung := false
	for i in 180:
		await frames(1)
		var p: Player = main.player
		if p.entering != null and p.entering.phase == "in":
			swung = swung or p.fig.skeleton.get_bone_pose_rotation(9).get_euler().z > 0.6
		if p.vehicle == moto:
			break
	check(swung and main.player.vehicle == moto, "you swing a leg over to mount a motorcycle")
	main.exit_vehicle()
	moto.queue_free()
	await frames(10)
	var car: Vehicle = await _ride("harbor_saloon", road)
	var left: Vector3 = car.rider.limb_end(0)
	car.steer = 1.0
	car.pose_rider()
	check(left.distance_to(car.rider.limb_end(0)) > 0.04, "hands turn with the wheel")
	main.exit_vehicle()
	car.queue_free()
	await quiet()

func _into_lab(hold_step: String) -> void:
	if not Lab.contains(main.player.global_position):
		await _goto(Lab.DOOR)
	await frames(15)
	check(Lab.contains(main.player.global_position) and main.missions.step.get("type") == hold_step, "inside the laboratory for the %s" % hold_step)

func _stand(at: Vector3) -> void:
	main.player.global_position = at + Vector3(0, 0.1, 1.4)
	main.player.velocity = Vector3.ZERO
	Game.health = Game.max_health()
	await frames(3)

func test_chapter_five() -> void:
	print("chapter V")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	for m in Game.missions:
		if int(m.chapter) < 5:
			Game.missions_done.append(m.id)
	Game.money = 1000
	check(ms.next_available().id == "m26", "chapter V follows chapter IV")
	# m26: the gate run
	await _start("m26")
	main._place_player(Vector3(-2496, 0.4, -2490))
	await frames(20)
	var bike: Vehicle = null
	for v in main.population.cars:
		if is_instance_valid(v) and v.spec.id == "locust_dirt_250" and v.has_meta("mission"):
			bike = v
	main.enter_vehicle(bike)
	await frames(20)
	check(ms.step.type == "gates" and ms.time_left > 100.0, "a timed run through five gates")
	for i in 5:
		bike.global_position = ms.marker + Vector3(0, 0.3, 0)
		bike.velocity = Vector3.ZERO
		bike.speed = 0.0
		await frames(8)
	await _finish_talk("m26")
	main.exit_vehicle()
	bike.queue_free()
	await quiet()
	# m27: the yard
	await _start("m27")
	await _goto(Lab.DOOR)
	await frames(10)
	await _clear_guards()
	for wave in 3:
		await _clear_guards()
		await frames(5)
	await _finish_talk("m27")
	await quiet()
	# m28: phantoms
	await _start("m28")
	await _into_lab("phantoms")
	check(ms._foes.size() == 4 and ms.copies.size() == 6, "four are real, six are not")
	var ghost: NPC = ms.copies[0]
	var shadows := func(n: NPC) -> bool:
		return n.fig.skeleton.get_children().any(func(c): return c is MeshInstance3D and c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(not shadows.call(ghost) and shadows.call(ms._foes[0]), "only the real ones cast shadows")
	check(ms._foes.all(func(f): return Lab.has_shadow(f)) and not ms.copies.any(func(c): return Lab.has_shadow(c)), "and only they stand on a shadow, sun or no sun")
	var wrong_room := []
	for x in [-28.0, 0.0, 28.0]:
		for z in [-28.0, 0.0, 28.0]:
			if Missions.room_of(Lab.at(Vector3(x, 0.2, z))) != "lab" or Missions.room_of(Studio.at(Vector3(x, 0.2, z))) != "studio" or Missions.room_of(Vault.at(Vector3(x, 0.2, z))) != "vault":
				wrong_room.append(Vector2(x, z))
	check(wrong_room.is_empty(), "every corner of each interior knows which it is %s" % str(wrong_room))
	var hp := Game.health
	main.damage(p, ghost.damage, ghost)
	check(Game.health == hp, "a phantom cannot hurt you")
	var rounds := Game.rounds("smg")
	main.damage(ghost, 5.0, p)
	await frames(3)
	check(not is_instance_valid(ghost) and ms.step.type == "phantoms", "and bursts at a touch")
	await _clear_guards()
	check(ms.step.type == "collect" and ms.copies.is_empty(), "with the real ones down, the rest are gone")
	await _goto(ms.marker)
	await frames(5)
	await _goto(ms.marker)
	await frames(10)
	check(not Vault.contains(p.global_position), "back out among the tanks")
	await _finish_talk("m28")
	await quiet()
	# m29: which is real
	await _start("m29")
	await _into_lab("discern")
	check(ms.copies.size() == 4 and shadows.call(ms.real_copy) and ms.copies.filter(func(c): return not shadows.call(c)).size() == 3, "four Teos, one with a shadow")
	var wrong: NPC = ms.copies.filter(func(c): return c != ms.real_copy)[0]
	await _stand(wrong.global_position)
	hp = Game.health
	main.interact()
	await frames(5)
	check(Game.health < hp and ms.round_no == 0, "the wrong one costs you")
	for i in 3:
		await _stand(ms.real_copy.global_position)
		check(main._find_context()[0] == "Reach for them", "you can reach for round %d" % (i + 1))
		main.interact()
		await frames(5)
	check(ms.step.type == "escort" and ms.escortee.state == "idle" and ms.copies.is_empty(), "the true one is found and waits")
	await _stand(ms.escortee.global_position)
	await frames(10)
	p.global_position = Lab.at(Vector3(0, 0.3, 25))
	for i in 1500:
		await get_tree().physics_frame
		if ms.step.get("type") != "escort":
			break
	await _finish_talk("m29")
	await quiet()
	# m30: the lamps
	await _start("m30")
	await _into_lab("lamps")
	check(ms.sequence.size() == 3 and ms.showing() and ms.lamp_near(Lab.at(Lab.LAMPS[0])) < 0, "three lamps are shown first")
	await frames(200)
	check(ms.showing() and ms._show_t > 2.8, "but not until you are close enough to see them")
	p.global_position = Lab.at(Vector3(0, 0.3, 0))
	p.velocity = Vector3.ZERO
	var seen: Array = []
	for i in 250:
		await frames(1)
		for l in Lab.LAMPS.size():
			if main.lab.is_lit(l) and (seen.is_empty() or seen[-1] != l):
				seen.append(l)
		if not ms.showing():
			break
	check(seen == ms.sequence, "in the order you must repeat %s %s" % [str(seen), str(ms.sequence)])
	var miss: int = (ms.sequence[0] + 1) % 5
	await _stand(Lab.at(Lab.LAMPS[miss]))
	main.interact()
	await frames(3)
	check(ms.showing() and ms.round_no == 0, "a mistake replays it")
	for r in 3:
		while ms.showing():
			await frames(5)
		for l in ms.sequence.duplicate():
			await _stand(Lab.at(Lab.LAMPS[l]))
			main.interact()
			await frames(3)
	await skip_dialogue()
	await frames(5)
	check(ms.step.get("type") == "goto", "all three rounds remembered")
	await _goto(ms.marker)
	await _finish_talk("m30")
	await quiet()
	# m31: the Tutor
	await _start("m31")
	await _into_lab("boss")
	check(ms.boss != null and ms.boss.label_name == "The Tutor" and ms.copies.size() == 3, "the Tutor stands among three doubles")
	check(shadows.call(ms.boss) and ms.copies.all(func(c): return not shadows.call(c)), "and only it casts a shadow")
	var at := ms.boss.global_position
	ms.boss.hurt(260.0, p)
	await frames(8)
	check(ms.copies.size() == 3 and flat(at, ms.boss.global_position) > 2.0, "hurt, it divides and changes places")
	await _clear_guards()
	await frames(5)
	await skip_dialogue()
	await frames(5)
	check(main.menus.current == "choice" and ms.copies.is_empty(), "the doubles die with it, and the choice is yours")
	main.menus.close()
	ms._chosen(0)
	await frames(3)
	await skip_dialogue()
	await frames(3)
	await _goto(ms.marker)
	await frames(10)
	await _finish_talk("m31")
	check(Game.missions_done.size() == 31 and main.hud.banner_title == "CHAPTER V COMPLETE", "Chapter V finished")
	check(Game.territories.ashlands.owner == "brotherhood", "and the Ashlands change hands")
	await quiet()

func _board(kind: String) -> Vehicle:
	var found: Vehicle = null
	for v in main.population.cars:
		if is_instance_valid(v) and v.spec.id == kind and v.has_meta("mission") and not v.wrecked:
			found = v
	if found == null:
		return null
	main._place_player(found.global_position + Vector3(2.5, 0.3, 0))
	await frames(10)
	main.enter_vehicle(found)
	await frames(20)
	return found

func _fly_rings(craft: Vehicle) -> void:
	var ms: Missions = main.missions
	for i in 8:
		if ms.step.get("type") != "rings":
			return
		craft.global_position = ms.marker
		craft.velocity = Vector3.ZERO
		craft.speed = 0.0
		craft.health = 100.0
		await frames(3)

## Point the craft at each drone in turn and hold the trigger.
func _shoot_down(craft: Vehicle) -> int:
	var war: SkyWar = main.sky_war
	var shots := 0
	var began: int = Game.mission_step
	while not war.drones.is_empty() and Game.mission_step == began and shots < 200:
		var d: Dictionary = war.drones[0]
		var at: Vector3 = d.node.global_position
		craft.global_position = at + Vector3(0, 0, 40)
		craft.rotation.y = 0.0
		craft.velocity = Vector3.ZERO
		craft.speed = 0.0
		craft.health = 100.0
		Input.action_press("attack")
		await frames(19)
		shots += 1
	Input.action_release("attack")
	await frames(5)
	return shots

func test_chapter_six() -> void:
	print("chapter VI")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	for m in Game.missions:
		if int(m.chapter) < 6:
			Game.missions_done.append(m.id)
	Game.money = 1000
	check(ms.next_available().id == "m32", "chapter VI follows chapter V")
	var high := Vector3(1000, 420, 1000)
	check(Missions.room_of(high) == "" and not Vault.contains(Vector3(-4600, 420, 0)), "flying high is not being indoors")
	# m32
	await _start("m32")
	await _goto(Vector3(0, 0, -4180) + Vector3(0, maxf(MapData.height(0, -4180), 0.0), 0))
	await frames(10)
	check(ms.step.type == "meditate" and ms.meditate_here(p.global_position), "sit by the crystal")
	await frames(5)
	check(ms.guest != null and ms.guest.label_name == "Commander Ilyra", "someone answers")
	await _finish_talk("m32")
	check(ms.guest == null, "and does not linger afterwards")
	await quiet()
	# m33: helicopter gates
	await _start("m33")
	var heli: Vehicle = await _board("kestrel_scout")
	check(heli != null and ms.step.type == "rings" and main.sky_war.ring != null, "a gate hangs in the air")
	var first: Vector3 = ms.marker
	heli.global_position = first + Vector3(0, -40, 0)
	await frames(5)
	check(ms.round_no == 0 and ms.objective().contains("up 4") , "passing far below does not count (%s)" % ms.objective())
	await _fly_rings(heli)
	await _finish_talk("m33")
	main.exit_vehicle()
	await quiet()
	# m34: ascent
	await _start("m34")
	var skiff: Vehicle = await _board("vaelith_skiff")
	Input.action_press("jump")
	var y := skiff.global_position.y
	await frames(120)
	Input.action_release("jump")
	check(skiff.global_position.y > y + 10.0, "the skiff climbs")
	await _fly_rings(skiff)
	check(skiff.global_position.y > 400.0, "far above the old ceiling of the world")
	await frames(10)
	var sm: ShaderMaterial = main.sky.sky_mat
	check(not Vault.contains(p.global_position) and float(sm.get_shader_parameter("night")) > 0.8, "where the sky turns to stars")
	await _finish_talk("m34")
	main.exit_vehicle()
	await quiet()
	# m35: drones
	await _start("m35")
	skiff = await _board("vaelith_skiff")
	check(ms.step.type == "drones" and main.sky_war.drones.size() == 6, "six watchers")
	var hp := skiff.health
	skiff.global_position = main.sky_war.drones[0].node.global_position + Vector3(0, 0, 30)
	for d in main.sky_war.drones:
		d.fire = 0.01
	await frames(10)
	check(skiff.health < hp, "they shoot back")
	var used := await _shoot_down(skiff)
	check(ms.step.type == "drones" and main.sky_war.drones.size() == 8, "the first flight falls (%d volleys), a second arrives" % used)
	await _shoot_down(skiff)
	await _finish_talk("m35")
	main.exit_vehicle()
	await quiet()
	# m36: the archive
	await _start("m36")
	await _goto(Archive.door())
	await frames(15)
	check(Archive.contains(p.global_position) and Missions.room_of(p.global_position) == "archive" and ms.step.type == "memories", "inside the archive")
	for i in 5:
		p.global_position = Archive.at(Archive.PILLARS[i]) + Vector3(0, 0.1, 1.8)
		p.velocity = Vector3.ZERO
		await frames(5)
		if i < 4:
			check(ms.heard.size() == i + 1 and main.hud.in_dialogue(), "%s speaks" % Archive.WARDENS[i])
		await skip_dialogue()
		await frames(5)
	await skip_dialogue()
	await frames(5)
	check(ms.step.get("type") == "goto", "all five heard")
	await _goto(ms.marker)
	await frames(10)
	check(not Vault.contains(p.global_position), "back beside the sanctuary")
	await _finish_talk("m36")
	await quiet()
	# m37: lose the craft once, then finish
	await _start("m37")
	skiff = await _board("vaelith_skiff")
	skiff.hurt(500.0)
	await frames(10)
	check(Game.mission_active == "" and main.sky_war.drones.is_empty(), "losing the skiff fails the flight")
	Game.health = Game.max_health()
	await quiet()
	await frames(200)
	await _start("m37")
	skiff = await _board("vaelith_skiff")
	await _fly_rings(skiff)
	check(ms.step.type == "eye" and main.sky_war.drones.size() == 5 and not main.sky_war.eye().is_empty(), "the relay and its guard")
	await _shoot_down(skiff)
	check(ms.step.get("type") == "goto" and main.sky_war.drones.is_empty(), "the relay falls")
	skiff.global_position = ms.marker + Vector3(0, 3, 0)
	await frames(10)
	await skip_dialogue()
	await frames(5)
	check(main.menus.current == "choice", "what the city hears is yours to say")
	main.menus.close()
	ms._chosen(1)
	await frames(3)
	await skip_dialogue()
	await frames(3)
	await _finish_talk("m37")
	check(Game.missions_done.size() == 37 and main.hud.banner_title == "CHAPTER VI COMPLETE", "Chapter VI finished")
	main.exit_vehicle()
	await quiet()

func _end_battle() -> void:
	for f in main.missions.fighters.duplicate():
		if is_instance_valid(f) and f.alive() and f.faction != "brotherhood":
			f.hurt(9999.0, main.player)
	Game.health = Game.max_health()
	await frames(10)

func test_chapter_seven() -> void:
	print("chapter VII")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	for m in Game.missions:
		if int(m.chapter) < 7:
			Game.missions_done.append(m.id)
	Game.money = 1000
	check(ms.next_available().id == "m38", "chapter VII follows chapter VI")
	# m38: two gangs fighting each other
	await _start("m38")
	await _goto(Vector3(96, 0, 3072))
	await frames(10)
	check(ms.step.type == "battle" and ms.fighters.size() == 10, "two banners in the street")
	p.global_position = Vector3(96, 0.3, 3160)  # well out of it
	var health := func() -> float:
		var total := 0.0
		for f in ms.fighters:
			total += maxf(0.0, f.health)
		return total
	var start: float = health.call()
	for i in 600:
		await frames(1)
		Game.health = Game.max_health()
	check(health.call() < start - 20.0 and ms.fighters.any(func(f): return f.state == "fight" and f.target is NPC), "they shoot one another without you")
	await _end_battle()
	await _finish_talk("m38")
	await quiet()
	# m39: fail once by letting them die, then get them out
	await _start("m39")
	await _goto(Vector3(288, 0, 3168))
	await frames(10)
	check(ms.step.type == "evacuate" and ms.evacuees.size() == 5, "five bystanders in the crossfire")
	check(ms.fighters.any(func(f): return f.get_meta("reckless", false)), "some gunmen do not care whom they hit")
	for i in 3:
		ms.evacuees[0].hurt(999.0, ms.fighters[0])
		await frames(5)
	check(Game.mission_active == "", "lose three and the job fails")
	Game.health = Game.max_health()
	await quiet()
	await _start("m39")
	await _goto(Vector3(288, 0, 3168))
	await frames(10)
	await _end_battle()
	var first: NPC = ms.evacuees[0]
	p.global_position = first.global_position + Vector3(1.2, 0.2, 0)
	p.velocity = Vector3.ZERO
	await frames(5)
	check(main._find_context().size() > 0 and main._find_context()[0] == "Get them out of here", "you can send one to safety")
	main.interact()
	var from := first.global_position
	await frames(60)
	check(not is_instance_valid(first) or flat(from, first.global_position) > 2.0, "and they run")
	for n in ms.evacuees.duplicate():
		if is_instance_valid(n) and not n.has_meta("sent"):
			ms.send_to_safety(n)
	for i in 3000:
		await get_tree().physics_frame
		if ms.step.get("type") != "evacuate":
			break
	check(int(Game.flags.get("civilians_saved", 0)) == 5, "all five counted (%d)" % int(Game.flags.get("civilians_saved", 0)))
	await _finish_talk("m39")
	await quiet()
	# m40: paymasters, with an earlier choice remembered
	Game.flags["m19_choice"] = 0.0
	main._place_player(Vector3(2304, 0.3, -2680))
	await _start("m40")
	main.damage(ms.quarry, 130.0, p)
	await frames(10)
	await _goto(ms.marker)
	await frames(10)
	check(ms.step.type == "tail", "orders taken, now the second car")
	var q: Vehicle = ms.quarry
	for i in 4000:
		await get_tree().physics_frame
		if ms.step.get("type") != "tail" or not is_instance_valid(q):
			break
		p.global_position = q.global_position - Vector3(q.ai_dir.x, 0, q.ai_dir.y) * 25.0 + Vector3(0, 0.3, 0)
		p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
	await frames(5)
	check(main.hud.in_dialogue() and str(main.hud.dialogue).contains("Cassius Vane"), "Vane speaks, having been taken to the kitchen")
	await skip_dialogue()
	await frames(5)
	await _finish_talk("m40")
	await quiet()
	# m41: the convoy
	main._place_player(Vector3(-668, 0.3, 2982))
	await _start("m41")
	var truck: Vehicle = ms.truck
	check(ms.step.type == "convoy" and truck != null and main.nearest_vehicle(truck.global_position, 6.0) != truck, "a truck that cannot be borrowed")
	await frames(60)
	var moved := truck.global_position.x
	check(moved > -670.0, "it sets off with you beside it")
	p.global_position = truck.global_position + Vector3(-80, 0.3, 0)
	await frames(30)
	check(absf(truck.speed) < 0.1, "and waits when you fall behind")
	var ambushed := 0
	var shot := false
	var lowest := 320.0
	for i in 20000:
		await get_tree().physics_frame
		if ms.step.get("type") != "convoy":
			break
		p.global_position = truck.global_position + Vector3(0, 0.3, 6)
		p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
		ambushed = maxi(ambushed, ms._ambushes)
		if truck.health < 320.0:
			shot = true
		lowest = minf(lowest, truck.health)
		if i % 600 == 599:  # about as long as a real firefight takes
			for f in ms._foes:
				if is_instance_valid(f) and f.alive():
					f.hurt(999.0, p)
	check(ambushed == 3 and shot, "three ambushes, and the truck takes fire (%d, %.0f left)" % [ambushed, lowest])
	check(lowest > 60.0, "a quick escort keeps it well clear of destruction")
	await _finish_talk("m41")
	await quiet()
	# left to the gunmen, the truck is lost
	Game.missions_done.erase("m41")
	main._place_player(Vector3(-668, 0.3, 2982))
	await _start("m41")
	truck = ms.truck
	for i in 30000:
		await get_tree().physics_frame
		if Game.mission_active == "":
			break
		if is_instance_valid(truck) and not truck.wrecked:
			p.global_position = truck.global_position + Vector3(0, 0.3, 6)
			p.velocity = Vector3.ZERO
		Game.health = Game.max_health()
	check(Game.mission_active == "" and not Game.missions_done.has("m41"), "ignore the ambushes and the truck does not arrive")
	Game.missions_done.append("m41")
	Game.health = Game.max_health()
	await quiet()
	# m42: everyone at once
	await _start("m42")
	await frames(10)
	check(ms.step.type == "survive", "hold the Temple")
	main._place_player(ms.marker + Vector3(0, 0.3, 0))
	var banners := {}
	for w in 4:
		for f in ms._foes:
			if is_instance_valid(f) and f.alive():
				banners[f.faction] = true
		await _clear_guards()
		await frames(5)
	check(banners.size() == 3, "all three banners come (%s)" % str(banners.keys()))
	await _finish_talk("m42")
	await quiet()
	# m43: one table
	await _start("m43")
	await _goto(Vector3(2880, 0, -2688))
	await frames(10)
	check(ms.step.type == "battle" and ms.fighters.filter(func(f): return f.faction == "brotherhood").size() == 4 and ms._enemies() == 9, "four of yours against nine")
	await _end_battle()
	check(ms.step.type == "boss" and ms.boss.label_name == "The Fourth Voice", "and the one behind it")
	await _clear_guards()
	await frames(5)
	for i in 3:
		await skip_dialogue()
		await frames(5)
	check(main.menus.current == "choice", "how it ends is yours")
	main.menus.close()
	ms._chosen(0)
	await frames(3)
	await skip_dialogue()
	await frames(3)
	await _finish_talk("m43")
	check(Game.missions_done.size() == 43 and main.hud.banner_title == "CHAPTER VII COMPLETE", "Chapter VII finished")
	check(int(Game.flags.get("m43_choice", -1)) == 0 and Game.territories.downtown.owner == "brotherhood", "the accord is remembered")
	await quiet()

func _into_lattice(hold_step: String) -> void:
	if not Lattice.contains(main.player.global_position):
		await _goto(Lattice.DOOR)
	await frames(15)
	check(Lattice.contains(main.player.global_position) and main.missions.step.get("type") == hold_step, "inside the lattice for the %s" % hold_step)

func _hear_all() -> void:
	for i in 12:
		await skip_dialogue()
		await frames(5)

func test_chapter_eight() -> void:
	print("chapter VIII")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	for m in Game.missions:
		if int(m.chapter) < 8:
			Game.missions_done.append(m.id)
	Game.money = 1000
	check(ms.next_available().id == "m44", "chapter VIII follows chapter VII")
	# m44: the pilgrimage
	await _start("m44")
	check(ms.step.type == "memories" and ms._sites().size() == 7, "seven places")
	var places: Array = ms.step.places
	for i in places.size():
		var at := MapData.place(places[i]).pos as Vector2
		main._place_player(Vector3(at.x, maxf(MapData.height(at.x, at.y + 30.0), 0.0) + 0.4, at.y + 30.0))
		await frames(10)
		check(ms.heard.size() == i + 1, "heard at %s" % places[i])
		Game.health = Game.max_health()
		await skip_dialogue()
		await frames(5)
	await _hear_all()
	check(Game.missions_done.has("m44"), "m44 complete")
	await quiet()
	# m45
	await _start("m45")
	await _goto(Vector3(3552, 0, -2016))
	await frames(10)
	check(ms.step.type == "survive", "hold while AION-7 copies")
	main._place_player(ms.marker + Vector3(0, 0.3, 0))
	for w in 3:
		await _clear_guards()
		await frames(5)
	await _finish_talk("m45")
	await quiet()
	# m46: anchors, with real bullets
	await _start("m46")
	await _into_lattice("destroy")
	check(main.lattice.bodies[0].visible, "three anchors stand")
	for i in 3:
		var core: Vector3 = Lattice.at(Lattice.CORES[i])
		for shot in 12:
			Game.give("rifle", 1)
			p.fire("rifle", core + Vector3(0, 1.6, 4), core + Vector3(0, 1.6, 0), [p.get_rid()])
			await frames(2)
		check(main.lattice.health[i] <= 0.0, "anchor %d falls" % (i + 1))
		Game.health = Game.max_health()
	await _clear_guards()
	await _goto(ms.marker)
	await _finish_talk("m46")
	check(not main.lattice.bodies[0].visible, "and are gone from the room")
	await quiet()
	# m47: the thrones
	await _start("m47")
	await _into_lattice("memories")
	for i in 7:
		p.global_position = Lattice.at(Lattice.THRONES[i]) + Vector3(-signf(Lattice.THRONES[i].x) * 1.8, 0.1, 1.8)
		p.velocity = Vector3.ZERO
		await frames(8)
		check(ms.heard.size() == i + 1, "%s speaks" % Lattice.NAMES[i])
		await skip_dialogue()
		await frames(5)
	await _hear_all()
	check(ms.step.get("type") == "goto", "all seven heard")
	await _goto(ms.marker)
	await frames(10)
	check(Game.missions_done.has("m47") and not Vault.contains(p.global_position), "m47 complete")
	await quiet()
	# m48: the revelation
	await _start("m48")
	await _goto(Vector3(-960, 0, 2544))
	check(ms.meditate_here(p.global_position), "sit in the Temple")
	await frames(5)
	await skip_dialogue()
	await frames(5)
	check(main.menus.current == "choice", "ask what you are afraid to ask")
	main.menus.close()
	ms._chosen(0)
	await _hear_all()
	check(Game.missions_done.has("m48"), "m48 complete")
	await quiet()
	# every ending, decided without playing it
	var wise := {"discernment": 60.0}
	var good := {"civilians_saved": 5, "m43_choice": 0}
	check(Endings.which(0, wise, good) == "open", "refusing the thrones, wisely and having cared, opens the city")
	check(Endings.which(0, {"discernment": 12.0}, good) == "unfinished" and Endings.which(0, wise, {"civilians_saved": 0, "m43_choice": 0}) == "unfinished" and Endings.which(0, wise, {"civilians_saved": 5, "m43_choice": 1}) == "unfinished", "each missing thing leaves it unfinished")
	check(Endings.which(1, wise, good) == "guardian" and Endings.which(2, wise, good) == "quiet" and Endings.which(3, wise, good) == "enclosure", "and there are three other roads")
	for id in Endings.TITLES:
		var said := Endings.lines(id, wise, {"civilians_saved": 4, "m19_choice": 0, "m25_choice": 1.0, "m31_choice": 2, "m43_choice": 0})
		check(said.size() >= 6 and str(said).contains("kitchen on Mondays"), "%s remembers what you did (%d lines)" % [id, said.size()])
	# m49: the end
	Game.flags["civilians_saved"] = 5
	Game.flags["m43_choice"] = 0
	Game.stats.discernment = 70.0
	await _start("m49")
	await _into_lattice("boss")
	check(ms.boss.label_name == "NEXUS-PRIME" and ms.copies.size() == 3 and Lab.has_shadow(ms.boss), "the coordinator takes a body, and three false ones")
	ms.boss.hurt(380.0, p)
	await frames(8)
	await _clear_guards()
	await frames(5)
	check(main.menus.current == "choice" and ms.step.options.size() == 4, "four futures")
	main.menus.close()
	ms._chosen(0)
	await frames(3)
	await skip_dialogue()
	await frames(5)
	check(Game.flags.get("ending") == "open", "and the city's future is decided")
	await _hear_all()
	check(Game.missions_done.size() == 49 and not Vault.contains(p.global_position), "all forty-nine missions, and back under the sky")
	check(main.hud.banner_title == "THE OPEN COMMONWEALTH", "the last word on screen is your ending")
	await quiet()
	main._place_player(Vector3(-960, 0.4, 2546))
	await frames(10)
	check(ms.can_reconsider() and main._find_context()[0] == "Sit with the last question again", "the Temple lets you think again")
	main.interact()
	await frames(3)
	check(ms.next_available().id == "m49", "and take another road")
	await quiet()

## Carry out whatever the current step asks, much as a player would but without the walking.
func _solve_step() -> void:
	var ms: Missions = main.missions
	var p: Player = main.player
	var step: Dictionary = ms.step
	var craft: Vehicle = p.vehicle
	Game.health = Game.max_health()
	match step.type:
		"talk":
			await skip_dialogue()
		"enter_vehicle":
			if craft != null:
				main.exit_vehicle()
				await frames(30)
			await _board(step.vehicle)
		"goto", "collect":
			var at: Vector3 = ms.marker
			if not step.get("vehicle", false) and craft != null:
				main.exit_vehicle()
				await frames(30)
				if craft.cls() in ["heli", "space"]:
					await frames(60)
			await _goto(at)
		"carry", "gates", "race", "rings":
			if p.vehicle != null:
				p.vehicle.global_position = ms.marker + Vector3(0, 0.3, 0)
				p.vehicle.velocity = Vector3.ZERO
				p.vehicle.speed = 0.0
				p.vehicle.health = 100.0
			await frames(6)
		"defeat", "survive", "phantoms", "boss":
			if step.type == "survive":
				main._place_player(ms.marker + Vector3(0, 0.3, 0))
			await _clear_guards()
		"evacuate":
			await _end_battle()
			for n in ms.evacuees.duplicate():
				if is_instance_valid(n) and not n.has_meta("sent"):
					ms.send_to_safety(n)
			for i in 2400:
				await get_tree().physics_frame
				if ms.step.get("type") != "evacuate":
					break
		"convoy":
			for i in 14000:
				await get_tree().physics_frame
				if ms.step.get("type") != "convoy" or not is_instance_valid(ms.truck):
					break
				p.global_position = ms.truck.global_position + Vector3(0, 0.3, 6)
				p.velocity = Vector3.ZERO
				Game.health = Game.max_health()
				if i % 300 == 299:
					for f in ms._foes:
						if is_instance_valid(f) and f.alive():
							f.hurt(999.0, p)
		"chase":
			main.damage(ms.quarry, 130.0, p)
			await frames(10)
		"paint":
			for i in int(step.count):
				for spot in main.sigils.spots:
					if not main.sigils.painted(spot.id):
						var flags: Array = Game.flags.get("sigils", [])
						flags.append(spot.id)
						Game.flags["sigils"] = flags
						break
			await frames(5)
		"activate":
			for i in 3:
				ms.turn_valve(i)
				await frames(3)
		"memories":
			for site in ms._sites():
				main._place_player(site + Vector3(0, 0.3, 28.0 if step.has("places") else 1.8))
				await frames(8)
				await skip_dialogue()
				await frames(5)
		"drones":
			await _shoot_down(p.vehicle)
		_:
			await frames(5)

func test_side_stories() -> void:
	print("side stories")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	check(Game.side_missions.size() == 21 and ms.side_offers().is_empty(), "21 side jobs, none before the story starts")
	var ids := {}
	var sound := true
	for m in Game.side_missions:
		ids[m.id] = true
		sound = sound and not MapData.place(m.start).is_empty() and not ms.mission(m.after).is_empty()
	check(ids.size() == 21 and sound, "each has its own id, a real place and a real point in the story")
	var reachable := Game.side_missions.all(func(m):
		for i in m.steps.size():
			if m.steps[i].type == "chase" and (i == 0 or not m.steps.slice(0, i).any(func(x): return x.type == "goto")):
				return false
		return true)
	check(reachable, "no side job starts a chase before taking you to the car")
	for m in Game.missions:
		Game.missions_done.append(m.id)
	check(ms.side_offers().size() == 7, "seven contacts have work")
	main._update_contacts()
	await frames(10)
	check(main.contacts.size() == 6, "six of them waiting at their own places, and Sean at his")
	check(main.contacts.values().all(func(n): return n.global_position.y > MapData.WATER_Y - 0.2), "none of them standing in the sea")
	var before: int = Game.missions_done.size()
	var finished := 0
	for m in Game.side_missions:
		Game.money = 1000
		main._update_contacts()
		await frames(5)
		if main.player.vehicle != null:
			main.exit_vehicle()
			await frames(90)
		var who: NPC = main.givers.sean if m.contact == "Master Sean" else main.contacts.get(m.contact)
		if m.contact == "Master Sean":
			main._position_givers()
		main._place_player(who.global_position + Vector3(1.6, 0.3, 0))
		await frames(12)
		var here: Array = main._find_context()
		check(not here.is_empty() and here[0].ends_with(m.title), "%s offers \"%s\" %s" % [m.contact, m.title, str(here[0] if not here.is_empty() else "")])
		ms.start(m.id)
		await frames(5)
		var guard := 0
		while Game.mission_active == m.id and guard < 80:
			guard += 1
			await _solve_step()
			await frames(4)
		var ok: bool = Game.missions_done.has(m.id)
		check(ok, "%s can be finished (stopped at %s)" % [m.id, "-" if ok else str(ms.step.get("type"))])
		if ok:
			finished += 1
		else:
			ms.fail("test")
			Game.missions_done.append(m.id)
		if main.hud.in_dialogue():
			await skip_dialogue()
		await quiet()
	check(finished == 21 and Game.missions_done.size() == before + 21 and ms.side_offers().is_empty(), "all side stories told (%d)" % finished)
	# a race can be lost, and a load ruined
	main.new_game()
	await quiet()
	for m in Game.missions:
		Game.missions_done.append(m.id)
	Game.missions_done.append("s_sean1")
	ms.start("s_sean2")
	await skip_dialogue()
	await frames(5)
	var racer: Vehicle = await _board("boardwalk_buggy")
	for i in 9000:
		await get_tree().physics_frame
		if Game.mission_active == "":
			break
	check(racer != null and Game.mission_active == "", "sit still and the rival wins")
	main.exit_vehicle()
	await quiet()
	Game.missions_done.erase("s_sean1")
	ms.start("s_sean1")
	await skip_dialogue()
	await frames(5)
	var load_car: Vehicle = await _board("harbor_saloon")
	load_car.hurt(40.0)
	await frames(8)
	check(Game.mission_active == "", "wreck the load and the job fails")
	main.exit_vehicle()
	await quiet()

func test_retry() -> void:
	print("retry")
	main.new_game()
	await quiet()
	var ms: Missions = main.missions
	var p: Player = main.player
	check(ms.redo_id() == "" and not ms.quick_retry(), "nothing to retry at the start")
	# every job in the game: fail it, take it up again, and it must still be going a while later
	var broken := []
	var all: Array = Game.missions + Game.side_missions
	for m in all:
		Game.missions_done.clear()
		for other in all:
			if other.id != m.id:
				Game.missions_done.append(other.id)
		Game.money = 1000
		main._place_player(Vector3(-1040, 0.4, 3040))
		ms.start(m.id)
		await frames(3)
		await skip_dialogue()
		await frames(3)
		if Game.mission_active == "":
			continue  # a job that finishes as it starts
		ms.fail("test")
		await frames(5)
		if ms.redo_id() != m.id or not ms.quick_retry():
			broken.append(m.id + " no retry")
			continue
		for i in 150:  # long enough for a lost car or a lost charge to show
			await get_tree().physics_frame
			Game.health = Game.max_health()
			if main.hud.in_dialogue():
				await skip_dialogue()
		if Game.mission_active != m.id and not Game.missions_done.has(m.id):
			broken.append("%s %s" % [m.id, main.hud.banner_sub])
		elif Game.mission_active == m.id:
			ms.fail("test")
		await frames(3)
		await skip_dialogue()
		main.menus.close()
		main.wanted.reset()
	check(broken.is_empty(), "all %d jobs can be retried and go on %s" % [all.size(), str(broken.slice(0, 12))])
	# knocked out in a fight: healed, armed and back where it was
	main.new_game()
	await quiet()
	for m in Game.missions:
		if int(m.chapter) < 7:
			Game.missions_done.append(m.id)
	ms.start("m38")
	await skip_dialogue()
	await _goto(Vector3(96, 0, 3072))
	await frames(10)
	var ammo := Game.rounds("smg")
	Game.health = 1.0
	main.damage(p, 50.0, ms.fighters[0])
	await frames(10)
	check(Game.mission_active == "" and ms.redo_time > 20.0 and flat(p.global_position, Vector3(96, 0, 3072)) > 500.0, "knocked out, you wake at home and are offered another go")
	Game.ammo["smg"] = 3
	var key := InputEventAction.new()
	key.action = "retry"
	key.pressed = true
	Input.parse_input_event(key)
	await frames(10)
	check(Game.mission_active == "m38" and ms.step.type == "goto" and flat(p.global_position, Vector3(96, 0, 3106)) < 3.0, "one key puts you back just short of the fight")
	check(ms.fighters.is_empty(), "with a moment before it starts")
	await _goto(Vector3(96, 0, 3072))
	await frames(10)
	check(ms.step.type == "battle" and Game.rounds("smg") >= ammo and ammo > 0, "walk in and you are armed as before")
	ms.fail("test")
	await frames(3)
	main.menus.pause_menu()
	main.menus.mission_log()
	await frames(2)
	var text := ""
	for node in main.menus.find_children("*", "", true, false):
		if node is Label or node is Button:
			text += node.text + " | "
	check(text.contains("MISSION LOG") and text.contains("Retry: Four Morning Papers") and text.contains("Chapter VII"), "the log shows where you are and offers the retry")
	main.menus.close()
	for i in 1700:
		await get_tree().physics_frame
		if ms.redo_time <= 0.0:
			break
	check(ms.redo_time <= 0.0 and ms.redo_id() == "m38", "the prompt fades; the log still remembers")
	await quiet()

func test_draw_budget() -> void:
	print("drawing cost")
	main.new_game()
	await quiet()
	for at in [Vector3(-960, 0.4, 2976), Vector3(96, 0.4, 3072), Vector3(2880, 0.4, -2688)]:
		main._place_player(at)
		await frames(5)
		var total := 0
		var tinted := 0
		var blocks := 0
		for ch in main.streamer.chunks.values():
			blocks += 1
			for mi in ch.find_children("*", "MeshInstance3D", true, false):
				for i in mi.mesh.get_surface_count():
					total += 1
					tinted += 1 if Mats.bake.has(mi.mesh.surface_get_material(i)) else 0
		var each := float(total) / maxf(1.0, blocks)
		check(each < 17.0 and tinted == 0, "city blocks share materials (%.1f draws each, %d loose tints)" % [each, tinted])
