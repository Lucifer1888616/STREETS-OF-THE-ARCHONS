extends Node3D
## World root: wires the systems together and handles interaction.

var streamer: Streamer
var sky: SkyCycle
var landmarks: Landmarks
var player: Player
var population: Population
var wanted: Wanted
var territory: Territory
var missions: Missions
var activities: Activities
var pickups: Pickups
var stunts: Stunts
var sigils: Sigils
var phone: Phone
var minigames: Minigames
var cutscene: Cutscene
var street: StreetLife
var vault: Vault
var studio: Studio
var lab: Lab
var archive: Archive
var contacts := {}
var lattice: Lattice
var sky_war: SkyWar
var skids: SkidMarks
var hand: Array = []   # blackjack: your cards
var dealer: Array = []
var hud: Hud
var menus: Menus
var full_map: MapView
var map_layer: CanvasLayer
var crt_rect: ColorRect
var grade_rect: ColorRect
var time := 0.0
var playing := false
var givers := {}
var marker_node: MeshInstance3D
var light_nodes: Array = []
var scrolls := {}
var vision: MinHapi
var _search: Node3D
var _tracers: Array = []
var _radio_t := 3.0
var _discover_t := 0.0
var _context: Array = []  # [prompt, Callable]

func _ready() -> void:
	Mats.prewarm()
	streamer = Streamer.new()
	add_child(streamer)
	sky = SkyCycle.new()
	add_child(sky)
	landmarks = Landmarks.new()
	add_child(landmarks)
	landmarks.build()
	vault = Vault.new()
	add_child(vault)
	studio = Studio.new()
	add_child(studio)
	lab = Lab.new()
	add_child(lab)
	archive = Archive.new()
	add_child(archive)
	lattice = Lattice.new()
	add_child(lattice)
	sky_war = SkyWar.new()
	sky_war.world = self
	sky_war.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sky_war)
	skids = SkidMarks.new()
	add_child(skids)
	population = Population.new()
	population.world = self
	add_child(population)
	player = Player.new()
	add_child(player)
	player.setup(self)
	wanted = Wanted.new()
	territory = Territory.new()
	missions = Missions.new()
	activities = Activities.new()
	pickups = Pickups.new()
	stunts = Stunts.new()
	sigils = Sigils.new()
	phone = Phone.new()
	minigames = Minigames.new()
	cutscene = Cutscene.new()
	street = StreetLife.new()
	for s in [wanted, territory, missions, activities, pickups, stunts, sigils, phone, minigames, cutscene, street]:
		s.world = self
		add_child(s)
	_search = Node3D.new()
	add_child(_search)
	hud = Hud.new()
	hud.world = self
	add_child(hud)
	map_layer = CanvasLayer.new()
	map_layer.layer = 8
	add_child(map_layer)
	full_map = MapView.new()
	full_map.world = self
	full_map.full = true
	full_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_layer.add_child(full_map)
	map_layer.visible = false
	menus = Menus.new()
	menus.world = self
	add_child(menus)
	# colour grade sits under the HUD so text stays crisp
	var grade_layer := CanvasLayer.new()
	grade_layer.layer = 1
	add_child(grade_layer)
	grade_rect = ColorRect.new()
	grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = load("res://gfx/shaders/grade.gdshader")
	grade_rect.material = gm
	grade_layer.add_child(grade_rect)
	var crt_layer := CanvasLayer.new()
	crt_layer.layer = 20
	add_child(crt_layer)
	crt_rect = ColorRect.new()
	crt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://gfx/shaders/crt.gdshader")
	crt_rect.material = m
	var copy := BackBufferCopy.new()  # so the CRT sees the graded picture and the HUD
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	crt_layer.add_child(copy)
	crt_layer.add_child(crt_rect)
	Settings.changed.connect(func(): crt_rect.visible = Settings.crt; copy.visible = Settings.crt; grade_rect.visible = Settings.grade)
	Game.territory_changed.connect(func(): streamer.refresh())
	Settings.apply()
	_make_marker()
	_make_givers()
	_make_scrolls()
	_make_signals()
	_place_player(Vector3(-1040, 0.3, 3040))
	SkinPaint.prewarm(Looks.all())
	menus.title()

func _exit_tree() -> void:
	SkinPaint.shutdown()

# ------------------------------------------------------------------ set-up

func _place_player(p: Vector3) -> void:
	player.teleport(p)
	streamer.refresh()
	streamer.load_all_now(p)

func reset_world() -> void:
	if player.vehicle != null:
		player.vehicle.driver = ""
		player.vehicle = null
		player.get_node("Shape").disabled = false
		player.fig.visible = true
	wanted.reset()
	territory.active = ""
	territory.enemies.clear()
	missions._clear_step()
	missions.step = {}
	missions._busy = false
	activities.stop()
	pickups.reset()
	stunts.reset()
	sigils.progress = 0.0
	phone.reset()
	cutscene.stop()
	street.reset()
	minigames.stop()
	player.fold_chute()
	hand.clear()
	dealer.clear()
	player.entering = null
	player.roll_t = 0.0
	player.wheel_open = false
	player.get_node("Shape").disabled = false
	hud.banner_t = 0.0
	hud.fade = 0.0
	hud.dialogue.clear()
	hud.messages.clear()
	player.frozen = false
	for n in population.peds:
		if is_instance_valid(n):
			n.queue_free()
	for v in population.cars:
		if is_instance_valid(v):
			v.queue_free()
	population.peds.clear()
	population.cars.clear()

func new_game() -> void:
	Game.new_game()
	reset_world()
	player.wear(Game.outfit)
	player.cam_yaw = 0.0
	_place_player(Vector3(-1040, 0.3, 3040))
	_refresh_scrolls()
	sigils.redraw()
	playing = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.say("Emerald Grove, 2004. Sir Jacob is waiting on the porch.")
	Game.say("WASD move, mouse look, E interact, F vehicles, M map, Esc menu.")

func load_slot(slot: int) -> void:
	reset_world()
	if not Game.load_game(slot):
		Game.say("That save could not be read.")
		menus.title()
		return
	player.wear(Game.outfit)
	var active := Game.mission_active
	Game.mission_active = ""
	# a save made underground restarts the mission, so come back up first
	_place_player(Missions.door_of(Missions.room_of(Game.player_pos)) + Vector3(0, 0, 4) if Vault.contains(Game.player_pos) else Game.player_pos + Vector3(0, 0.3, 0))
	if active != "":
		missions.start(active)
	_refresh_scrolls()
	sigils.redraw()
	playing = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.say("Game loaded.")

func save_slot(slot: int) -> void:
	Game.player_pos = player.global_position
	Game.say("Game saved." if Game.save_game(slot) else "Save failed.")

func to_title() -> void:
	playing = false
	reset_world()
	menus.title()

func _make_marker() -> void:
	marker_node = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.6
	c.bottom_radius = 1.6
	c.height = 2.4
	c.radial_segments = 16
	c.rings = 0
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.8, 0.15, 0.4)
	c.material = m
	marker_node.mesh = c
	add_child(marker_node)

func _make_givers() -> void:
	var defs := {
		"jacob": ["Sir Jacob", {"skin": "6a4028", "top": "ede9dc", "pants": "1f6a44", "accent": "d8b23a", "style": "bald", "cut": "robe", "robe": true, "beard": true, "hair": "8a8680"}],
		"sean": ["Master Sean", {"skin": "c99a78", "top": "33608a", "pants": "2a3040", "accent": "1f9a55", "style": "cap", "cut": "jacket", "beard": true, "build": 1.12}],
	}
	for id in defs:
		var n := NPC.new()
		n.setup(self, defs[id][1], "story")
		add_child(n)
		n.name_tag(defs[id][0])
		n.state = "idle"
		givers[id] = n
	_position_givers()

## Side contacts stand a few steps from their place while they have work for you.
func _update_contacts() -> void:
	var offers := missions.side_offers() if Game.mission_active == "" else []
	var wanted := {}
	for m in offers:
		if m.contact != "Master Sean":  # he is already in his garage
			wanted[m.contact] = m.start
	for name in contacts.keys():
		var alive: bool = is_instance_valid(contacts[name])  # a reload clears the streets
		if not alive or not wanted.has(name):
			if alive:
				contacts[name].queue_free()
			contacts.erase(name)
	for name in wanted:
		if contacts.has(name):
			continue
		# a few steps to the side; at the jetty that means back up on the shore
		var p: Vector2 = MapData.place(wanted[name]).pos + (Vector2(6.0, -22.0) if wanted[name] == "dock" else Vector2(6.0, 3.0))
		var n: NPC = population.spawn_npc(Vector3(p.x, maxf(0.0, MapData.height(p.x, p.y)) + 0.1, p.y), "civilian")
		n.kind = "story"
		n.state = "idle"
		n.mission_tag = "contact"
		n.name_tag(name, Color(0.55, 0.85, 1.0))
		contacts[name] = n

## The side job on offer where you are standing, or nothing.
func offer_here(pos: Vector3) -> Dictionary:
	for m in missions.side_offers():
		var n = givers.sean if m.contact == "Master Sean" else contacts.get(m.contact)
		if n != null and is_instance_valid(n) and pos.distance_to(n.global_position) < 3.5:
			return m
	return {}

func _position_givers() -> void:
	var m := missions.next_available() if Game.mission_active == "" else missions.mission(Game.mission_active)
	for id in givers:
		var place := "temple" if id == "jacob" else "garage"
		if not m.is_empty() and m.get("giver", "") == id:
			place = m.start
		var p: Vector2 = MapData.place(place).pos
		var off := Vector3(2.5, 0.4, 0.0) if id == "jacob" else Vector3(-2.5, 0.4, 0.0)
		var g: NPC = givers[id]
		var want := Vector3(p.x, maxf(0.0, MapData.height(p.x, p.y)), p.y) + off
		if Vector2(g.global_position.x - want.x, g.global_position.z - want.z).length() > 1.0:
			g.global_position = want

func _make_scrolls() -> void:
	for m in Game.manuscripts:
		var n := Node3D.new()
		Humanoid.part(n, Vector3(0.5, 0.36, 0.06), Vector3.ZERO, Color(1.0, 0.85, 0.4), 0.8)
		Humanoid.part(n, Vector3(0.08, 0.46, 0.1), Vector3(-0.28, 0, 0), Color(0.55, 0.35, 0.15), 0.3)
		Humanoid.part(n, Vector3(0.08, 0.46, 0.1), Vector3(0.28, 0, 0), Color(0.55, 0.35, 0.15), 0.3)
		add_child(n)
		n.position = Vector3(m.pos[0], maxf(0.0, MapData.height(m.pos[0], m.pos[1])) + 1.2, m.pos[1])
		scrolls[m.id] = n
	_refresh_scrolls()

func _refresh_scrolls() -> void:
	for id in scrolls:
		scrolls[id].visible = not Game.found_manuscripts.has(id)

func _make_signals() -> void:
	for i in 2:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.3, 0.5, 0.3)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material = m
		mi.mesh = b
		light_nodes.append([mi, m])

	# four poles at the intersection nearest the player
	for c in 4:
		var pole := Node3D.new()
		Humanoid.part(pole, Vector3(0.16, 4.0, 0.16), Vector3(0, 2.0, 0), Color(0.15, 0.16, 0.17))
		for axis in 2:
			var lamp := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.08, 0.3, 0.3) if axis == 1 else Vector3(0.3, 0.3, 0.08)
			lamp.mesh = bm
			lamp.material_override = light_nodes[axis][1]
			lamp.position = Vector3(0.14 if axis == 1 else 0.0, 4.0 if axis == 0 else 3.6, 0.14 if axis == 0 else 0.0)
			pole.add_child(lamp)
		add_child(pole)
		light_nodes.append(pole)

func _update_signals() -> void:
	var p := player.global_position
	var n := Vector2(roundf(p.x / 96.0), roundf(p.z / 96.0)) * 96.0
	var urban := not MapData.district_at(n.x + 4, n.y + 4).is_empty() and not MapData.road_closed(n.x, n.y)
	var phase := Population.light_phase(time)
	for axis in 2:
		var m: StandardMaterial3D = light_nodes[axis][1]
		m.albedo_color = Color(0.1, 0.95, 0.3) if phase == axis else Color(1.0, 0.15, 0.1)
	var off := MapData.ROAD_W * 0.5 + 0.6
	var corners := [Vector2(-off, -off), Vector2(off, -off), Vector2(off, off), Vector2(-off, off)]
	for i in 4:
		var pole: Node3D = light_nodes[2 + i]
		pole.visible = urban
		pole.position = Vector3(n.x + corners[i].x, 0, n.y + corners[i].y)

# ------------------------------------------------------------------ services used by other systems

func damage(target: Node, amount: float, from: Node) -> void:
	if target == player:
		if player.vehicle != null:
			player.vehicle.hurt(amount * 0.7)
			amount *= 0.25
		if player.roll_t > 0.0:
			amount *= 0.3
		if player.blocking and from is NPC and not from.armed:
			amount *= 0.2
		var soak := minf(Game.armor, amount)
		Game.armor -= soak
		Game.health -= amount - soak
		if Game.health <= 0.0:
			_knocked_out()
	elif target is NPC and target.phantom:
		puff(target.global_position + Vector3(0, 1.2, 0))
		target.state = "down"
		target.visible = false
		target.collision_layer = 0
		target.queue_free()
	elif target is NPC:
		var was: bool = target.alive()
		target.hurt(amount, from as Node3D)
		if from == player and was:
			var police: bool = target.kind == "police"
			if target.kind == "gang":
				Game.relations[target.faction] = clampf(Game.relations.get(target.faction, 0.0) - 1.0, -100, 100)
			elif target.kind != "story":
				crime("assault", target.global_position, 0.9 if police else 0.45, police)
				if not police:
					Game.train("reputation", -0.5)
	elif target is Vehicle:
		target.hurt(amount * 0.6)
		if from == player and target.spec.category == "Emergency":
			crime("vandalism", target.global_position, 0.8, true)

func crime(kind: String, pos: Vector3, weight: float, certain := false) -> void:
	var witnessed := certain or kind == "gunfire"
	if not witnessed:
		for n in population.peds:
			if is_instance_valid(n) and n.alive() and n.kind not in ["gang", "ally"] and n.global_position.distance_to(pos) < 25.0 \
					and n.global_position.distance_to(pos) > 0.5 and clear_line(n.global_position + Vector3(0, 1.6, 0), pos + Vector3(0, 1.2, 0)):
				witnessed = true
				break
	if kind == "gunfire" and MapData.district_at(pos.x, pos.z).is_empty():
		witnessed = false
	wanted.report(pos, weight, witnessed)

func clear_line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func alert_gang(faction: String, pos: Vector3, attacker: Node3D) -> void:
	for n in population.peds:
		if is_instance_valid(n) and n.faction == faction and n.alive() and n.global_position.distance_to(pos) < 20.0:
			n.engage(attacker)

## friends=true also considers Brotherhood members (talking and recruiting).
func nearest_target(from: Vector3, dir: Vector3, range_m: float, friends := false) -> NPC:
	var best: NPC = null
	var score := 1e9
	for n in population.peds:
		if not is_instance_valid(n) or not n.alive() or n.kind in ["ally", "story"]:
			continue
		if not friends and n.faction == "brotherhood":
			continue
		var to: Vector3 = n.global_position - from
		var d := to.length()
		if d > range_m:
			continue
		var dot := Vector3(to.x, 0, to.z).normalized().dot(dir)
		if dot < 0.35:
			continue
		var s := d * (2.0 - dot) - (6.0 if n.state == "fight" else 0.0)
		if s < score:
			score = s
			best = n
	return best

func nearest_hostile(from: Vector3, range_m: float) -> NPC:
	for n in population.peds:
		if is_instance_valid(n) and n.alive() and n.state == "fight" and n.kind != "ally" and n.global_position.distance_to(from) < range_m:
			return n
	return null

func search_marker(p: Vector3) -> Node3D:
	_search.global_position = p
	return _search

func tracer(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.025, 0.025, len)
	m.material = Mats.flat(Color(1.0, 0.9, 0.5), 1.0)
	mi.mesh = m
	add_child(mi)
	mi.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf((b - a).normalized().y) < 0.98 else Vector3.RIGHT)
	_tracers.append([mi, 0.06])

func explosion(pos: Vector3, source: Vehicle) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 40
	p.lifetime = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 11.0
	var m := BoxMesh.new()
	m.size = Vector3(0.45, 0.45, 0.45)
	m.material = Mats.flat(Color(1.0, 0.5, 0.1), 1.0)
	p.mesh = m
	add_child(p)
	p.global_position = pos + Vector3(0, 1, 0)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	for n in population.peds:
		if is_instance_valid(n) and n.global_position.distance_to(pos) < 6.0:
			n.hurt(80.0, null)
	panic(pos, 45.0)
	player.shake = clampf(1.0 - player.global_position.distance_to(pos) / 30.0, player.shake, 1.0)
	if player.vehicle == source:
		exit_vehicle()
	if player.global_position.distance_to(pos) < 6.0:
		damage(player, 35.0, null)

func run_over(v: Vehicle) -> void:
	var fwd := -v.global_transform.basis.z
	for n in population.peds:
		if not is_instance_valid(n) or not n.alive() or n.kind == "story":
			continue
		var to: Vector3 = n.global_position - v.global_position
		if to.length() < v.spec.l * 0.5 + 0.7 and to.dot(fwd) * signf(v.speed) > 0.0:
			damage(n, absf(v.speed) * 6.0, player)
			Audio.sfx("punch")

func on_hop(v: Vehicle) -> void:
	for n in population.peds:
		if is_instance_valid(n) and n.global_position.distance_to(v.global_position) < 14.0 and n.kind != "police":
			Game.train("reputation", 0.4)
			return

func show_choice(step: Dictionary, cb: Callable) -> void:
	menus.choice(step, cb)

func gps_goal():
	if activities.marker != null:
		return Vector2(activities.marker.x, activities.marker.z)
	if Game.waypoint != null:
		return Game.waypoint
	if missions.marker != null:
		return Vector2(missions.marker.x, missions.marker.z)
	return null

## Route that follows the street grid in cities (staircase along the longer axis first).
func gps_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var snap := func(p: Vector2) -> Vector2: return Vector2(roundf(p.x / 96.0), roundf(p.y / 96.0)) * 96.0
	if MapData.district_at(a.x, a.y).is_empty() or MapData.district_at(b.x, b.y).is_empty():
		return PackedVector2Array([a, b])
	var na: Vector2 = snap.call(a)
	var nb: Vector2 = snap.call(b)
	var corner := Vector2(nb.x, na.y) if absf(nb.x - na.x) > absf(nb.y - na.y) else Vector2(na.x, nb.y)
	return PackedVector2Array([a, na, corner, nb, b])

# ------------------------------------------------------------------ failure states

func _knocked_out() -> void:
	Game.health = Game.max_health()
	var fee := mini(Game.money, 100)
	Game.money -= fee
	missions.fail("you were knocked out")
	activities.stop()
	territory.abort()
	wanted.reset()
	if player.vehicle != null:
		exit_vehicle()
	Game.advance_time(6.0)
	_place_player(Vector3(-1040, 0.3, 3040))
	Game.say("You wake at home. The neighbours carried you. Clinic fee $%d." % fee)
	hud.fade_in()
	hud.banner("FALLEN", "Clinic fee $%d" % fee, Color(0.95, 0.3, 0.25))

func busted() -> void:
	var fee := mini(Game.money, 150)
	Game.money -= fee
	Game.ammo = {}
	Game.weapons = ["fists"]
	Game.weapon = 0
	missions.fail("you were detained")
	activities.stop()
	territory.abort()
	wanted.reset()
	Game.advance_time(8.0)
	_place_player(Vector3(-848, 0.3, 2760))
	Game.say("Detained and released. Bail $%d. Weapons confiscated." % fee)
	hud.fade_in()
	hud.banner("DETAINED", "Bail $%d    weapons confiscated" % fee, Color(0.4, 0.6, 1.0))

# ------------------------------------------------------------------ vehicles

func nearest_vehicle(from: Vector3, range_m: float) -> Vehicle:
	var best: Vehicle = null
	var bd := range_m
	for v in population.cars:
		if not is_instance_valid(v) or v.wrecked or v.driver == "convoy":
			continue
		var d: float = v.global_position.distance_to(from) - v.spec.w * 0.5
		if d < bd:
			bd = d
			best = v
	return best

## Get the current driver out of the seat (and report it).
func jack(v: Vehicle) -> void:
	if v.chase != null:
		crime("theft", v.global_position, 1.5, true)
	else:
		crime("theft", v.global_position, 0.6)
	# the driver is hauled out onto the road, and some of them take it badly
	var n := population.spawn_npc(v.global_position + v.global_transform.basis.x * -2.0 + Vector3(0, 0.3, 0), "police" if v.chase != null else "civilian")
	if not v.rider_look.is_empty():
		n.fig.dress(v.rider_look)
	n.tumble(1.6, player, v.chase != null or randf() < 0.3)
	if v.chase != null:
		n.armed = true
	Audio.sfx("punch")
	v.driver = ""
	v.chase = null
	v.gunner = ""
	v.speed = 0.0
	v.set_rider(false)

func enter_vehicle(v: Vehicle) -> void:
	if v.driver == "ai":
		jack(v)
	elif v.ambient and not v.has_meta("mine"):
		crime("theft", v.global_position, 0.3)
	swing_door(v)
	v.chase = null
	v.set_rider(false)
	v.driver = "player"
	v.ambient = false
	v.set_meta("mine", true)
	player.vehicle = v
	player.lock = null
	player.meditating = false
	player.get_node("Shape").disabled = true
	player.fig.visible = false
	v.set_rider(true)
	player.cam_yaw = v.rotation.y
	Audio.set_radio_on(v.cls() != "bike" or v.spec.shape != "pedal")
	if Audio.station < 0:
		Audio.set_station(0)

func exit_vehicle() -> void:
	var v := player.vehicle
	if v == null:
		return
	if v.cls() in ["heli", "plane", "space"] and v.global_position.y > MapData.height(v.global_position.x, v.global_position.z) + 4.0 and not v.wrecked:
		_bail_from_air(v)
		return
	swing_door(v)
	v.driver = ""
	var bail := absf(v.speed) if v.cls() in ["car", "bike"] else 0.0
	if bail < 8.0:
		v.speed = 0.0
	v.set_rider(false)
	player.vehicle = null
	var side := v.global_transform.basis.x
	var spot: Vector3 = v.global_position - side * (v.spec.w * 0.5 + 0.8)
	if not clear_line(v.global_position + Vector3(0, 1, 0), spot + Vector3(0, 1, 0)):
		spot = v.global_position + side * (v.spec.w * 0.5 + 0.8)
	player.teleport(spot + Vector3(0, 0.3, 0))
	player.get_node("Shape").disabled = false
	player.fig.visible = true
	if bail <= 10.0:
		player.rotation.y = v.rotation.y
		player.step_out(v.global_transform * v.seat)
	if bail > 10.0:  # jumping from a moving car: the car rolls on without you
		player.start_roll(-v.global_transform.basis.z)
		damage(player, (bail - 10.0) * 1.2, null)
	Audio.set_radio_on(false)

## A hard enough knock puts a rider over the handlebars.
func throw_rider(v: Vehicle, impact: float) -> void:
	if player.vehicle != v or v.wrecked:
		return
	var fwd := -v.global_transform.basis.z
	v.speed = 0.0
	exit_vehicle()
	player._out_t = 0.0
	player.fig.position = Vector3.ZERO
	player.start_roll(fwd)
	player.shake = 0.7
	damage(player, (impact - 9.0) * 1.6, null)

## Jumping out of an aircraft: the parachute is under the seat. Space opens it.
func _bail_from_air(v: Vehicle) -> void:
	v.driver = ""
	v.set_rider(false)
	player.vehicle = null
	player.teleport(v.global_position + v.global_transform.basis.x * -(v.spec.w * 0.5 + 2.0))
	player.get_node("Shape").disabled = false
	player.fig.visible = true
	player.drop_from(Vector3(v.velocity.x, 0, v.velocity.z) * 0.5)
	Audio.set_radio_on(false)
	Game.say("Press %s to open the parachute." % Settings.key_name("jump"))

## Rammed drivers sometimes climb out to settle it.
func road_rage(v: Vehicle, impact: float) -> void:
	if impact < 12.0 or v.chase != null or v.gunner != "" or randf() > 0.35:
		return
	var n := population.spawn_npc(v.global_position + v.global_transform.basis.x * -2.0 + Vector3(0, 0.3, 0), "civilian")
	if not v.rider_look.is_empty():
		n.fig.dress(v.rider_look)
	v.driver = ""
	v.speed = 0.0
	v.set_rider(false)
	n.tumble(0.4, player, true)
	Game.say("\"Look what you did!\"")

## A door flaps open and shut as someone gets in or out.
func swing_door(v: Vehicle) -> void:
	if v.cls() != "car" or v.spec.shape in ["open", "hover"]:
		return
	var k := MeshKit.new()
	var h: float = v.spec.h * 0.42
	k.cbox(Mats.paint(), Vector3(0, 0, 0.5), Vector3(0.07, h, 1.0), v.color)
	k.cbox(Mats.glass(), Vector3(0, h * 0.75, 0.5), Vector3(0.03, h * 0.5, 0.8), Color(0.16, 0.24, 0.3))
	var door := k.attach(v, false)
	door.position = Vector3(-v.spec.w * 0.5 - 0.04, v.spec.h * 0.42, -0.55)
	var t := door.create_tween()
	t.tween_property(door, "rotation:y", -1.15, 0.18)
	t.tween_interval(0.22)
	t.tween_property(door, "rotation:y", 0.0, 0.18)
	t.tween_callback(door.queue_free)

## Companions take the free seats.
func board(n: NPC, v: Vehicle) -> bool:
	if v.cls() not in ["car", "bike"] or n.global_position.distance_to(v.global_position) > 14.0:
		return false
	var seats := 1
	if v.cls() == "car":
		seats = 3 if v.spec.shape in ["sedan", "lowrider", "bus", "van", "hover"] else 1
	var taken := []
	for p in population.peds:
		if is_instance_valid(p) and p.ride == v:
			taken.append(p.ride_slot)
	for i in seats:
		if not taken.has(i):
			n.armed = true
			n.weapon = "pistol"
			n.board_ride(v, i)
			return true
	return false

## Gunfire and explosions clear the street.
func panic(at: Vector3, radius: float) -> void:
	for n in population.peds:
		if is_instance_valid(n) and n.alive() and n.kind not in ["gang", "police", "ally", "story"] and n.state != "fight" \
				and n.global_position.distance_to(at) < radius:
			n.state = "flee"
			n.target = player
	for c in population.cars:
		if is_instance_valid(c) and c.driver == "ai" and c.chase == null and c.global_position.distance_to(at) < radius:
			c.panic = 6.0

func honk(v: Vehicle) -> void:
	Audio.sfx("horn", -4.0)
	var fwd := -v.global_transform.basis.z
	for n in population.peds:
		if is_instance_valid(n) and n.alive() and n.kind not in ["story", "ally"] and n.mission_tag != "evacuee" and n.state in ["walk", "idle"]:
			var to: Vector3 = n.global_position - v.global_position
			if to.length() < 14.0 and to.normalized().dot(fwd) > 0.6:
				n.state = "flee"
				n.target = v
	for c in population.cars:
		if is_instance_valid(c) and c != v and c.driver == "ai" and c.global_position.distance_to(v.global_position) < 20.0:
			c.panic = 2.0

## The player hit something hard: rattle the camera, and riders of two wheels come off.
func crashed(v: Vehicle, impact: float) -> void:
	player.shake = clampf(impact / 22.0, 0.2, 1.0)
	if v.cls() == "bike" and impact > 11.0:
		var fwd := -v.global_transform.basis.z
		exit_vehicle()
		player.teleport(v.global_position + fwd * 2.0 + Vector3(0, 1.0, 0))
		player.velocity = fwd * 6.0 + Vector3(0, 5.0, 0)
		damage(player, impact * 1.4, null)
		Game.say("Thrown from the saddle.")

func muzzle_flash(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.14
	m.height = 0.28
	m.radial_segments = 5
	m.rings = 2
	m.material = Mats.flat(Color(1.0, 0.85, 0.4), 1.0)
	mi.mesh = m
	add_child(mi)
	mi.global_position = at
	_tracers.append([mi, 0.05])

## Where a shooter aims: lower on someone crouching.
func aim_point(target: Node3D) -> Vector3:
	var h := 1.0
	if target == player:
		h = 0.7 if player.crouching else (1.0 if player.in_vehicle() else 1.55)
	return target.global_position + Vector3(0, h, 0)

## Where a shot from a to b actually stops: walls and, on foot, parked cars give cover.
func cover_between(a: Vector3, b: Vector3, target: Node3D, shooter: Vehicle = null) -> Vector3:
	var mask := 1 if target == player and player.in_vehicle() else 1 | 8
	var exclude: Array[RID] = []
	if shooter != null:
		exclude.append(shooter.get_rid())
	if target is Vehicle:  # a car is not cover against being shot at itself
		exclude.append(target.get_rid())
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return b if hit.is_empty() else hit.position

## A small burst where something lands.
func puff(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 6
	p.lifetime = 0.28
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	var m := BoxMesh.new()
	m.size = Vector3(0.07, 0.07, 0.07)
	m.material = Mats.flat(Color(1.0, 0.9, 0.65), 1.0)
	p.mesh = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)

# ------------------------------------------------------------------ interaction

## Through a hatch or door: fade, then stand just inside.
func enter_room(room: String) -> void:
	if player.vehicle != null:
		exit_vehicle()
	player.cam_yaw = 0.0
	_place_player(Missions.entry_of(room))
	hud.fade_in()

func leave_room(to: Vector3) -> void:
	_place_player(to)
	hud.fade_in()

func _near(place: String, r := 4.5) -> bool:
	var p: Vector2 = MapData.place(place).pos
	return Vector2(player.global_position.x, player.global_position.z).distance_to(p) < r

func _find_context() -> Array:
	var pos := player.global_position
	var flat := Vector2(pos.x, pos.z)
	if not missions.retry_info().is_empty() and pos.distance_to(Missions.door_of(missions.retry_info().get("room", "vault"))) < 7.0 and player.vehicle == null:
		return ["Go back down and try again", func(): missions.retry()]
	if missions.can_reconsider() and _near("temple", 8.0) and player.vehicle == null:
		return ["Sit with the last question again", func(): missions.reconsider()]
	var bystander := missions.evacuee_near(pos)
	if bystander != null:
		return ["Get them out of here", func(): missions.send_to_safety(bystander)]
	var copy := missions.copy_near(pos)
	if copy != null:
		return ["Reach for them", func(): missions.reach_for(copy)]
	var lamp := missions.lamp_near(pos)
	if lamp >= 0:
		return ["Touch the lamp", func(): missions.touch_lamp(lamp)]
	var valve := missions.valve_near(pos)
	if valve >= 0:
		return ["Turn the wheel", func(): missions.turn_valve(valve)]
	if activities.kind == "fishing":
		return ["Strike", activities.strike]
	if player.entering != null or player.falling or minigames.kind != "":
		return []
	if _near("grove_court", 30.0) and player.in_vehicle() and player.vehicle.has_hydraulics() and activities.kind == "":
		return ["Lowrider bounce contest ($100)", func(): minigames.start_lowrider()]
	if not player.in_vehicle() and flat.distance_to(MapData.place("amethyst").pos + Vector2(0, 14)) < 8.0:
		return ["Enter The Amethyst", casino_menu]
	if not player.in_vehicle() and sigils.near(pos) >= 0:
		return ["(hold) Paint over the sigil", func(): pass]
	if missions.step.get("type") == "meditate" and missions.marker != null and flat.distance_to(Vector2(missions.marker.x, missions.marker.z)) < 9.0 and not player.in_vehicle():
		return ["Meditate", func(): player.meditating = true; missions.meditate_here(pos)]
	if missions.step.get("type") == "defeat" and missions.marker != null and pos.distance_to(missions.marker) < 8.0 and not player.in_vehicle():
		return ["Negotiate with the Serpents ($60)", func(): missions.negotiate()]
	if territory.active != "":
		return ["Negotiate a ceasefire", func(): territory.parley()]
	if player.in_vehicle():
		if _near("race", 14.0) and activities.kind == "":
			return ["Enter the street race ($50)", func(): activities.start_race()]
		if _near("garage", 14.0):
			return ["Garage services", garage_menu]
		if player.vehicle.spec.id in ["vigil_patrol", "vigil_interceptor"] and activities.kind == "":
			return ["Start vigilante work", func(): activities.start_vigilante()]
		if player.vehicle.spec.id == "mercy_ambulance" and activities.kind == "":
			return ["Start a medic shift", func(): activities.start_medic()]
		if player.vehicle.spec.id == "ferryman_cab" and activities.kind == "":
			return ["Start taxi fare", func(): activities.start_job("taxi")]
		if _near("diner", 14.0) and activities.kind == "" and Game.mission_active == "":
			return ["Take a delivery job", func(): activities.start_job("delivery")]
		return []
	# mission givers
	if Game.mission_active == "":
		var m := missions.next_available()
		if not m.is_empty() and pos.distance_to(givers[m.giver].global_position) < 3.5:
			return ["Start mission: %s" % m.title, func(): missions.start(m.id)]
	if Game.mission_active == "" and player.vehicle == null:
		var job := offer_here(pos)
		if not job.is_empty():
			return ["%s: %s" % [job.contact, job.title], func(): missions.start(job.id)]
	for d in Game.territories:
		var bp := territory.banner_pos(d)
		if Game.territories[d].owner != "brotherhood" and flat.distance_to(Vector2(bp.x, bp.z)) < 5.0:
			return ["Contest %s" % MapData.district(d).name, func(): territory.start(d)]
	if _near("home"):
		return ["Safehouse: rest, save, wardrobe", home_menu]
	if _near("temple", 6.0) or flat.distance_to(MapData.place("temple").pos + Vector2(0, -64)) < 7.0:
		return ["Temple of Min-Hapi", temple_menu]
	if _near("gym"):
		return ["Train at Iron Ankh ($25)", gym_menu]
	if _near("diner"):
		return ["Blue Nile Diner", diner_menu]
	if _near("kitchen"):
		return ["Community Kitchen", kitchen_menu]
	if _near("clothes"):
		return ["Browse Lotus Threads", clothes_menu]
	if _near("barber"):
		return ["Scarab Cuts: fresh trim ($20)", func(): if Game.pay(20): Game.train("charisma", 4.0); Game.advance_time(0.5)]
	if _near("arms"):
		return ["Watchman Supply", arms_menu]
	if _near("taxi"):
		return ["Ferryman Cab Co.", taxi_menu]
	if _near("vaelith", 12.0):
		return ["Speak into the crystal", vaelith_menu]
	if not Vault.contains(pos) and (pos.z > MapData.COAST_Z - 10 or flat.distance_to(MapData.LAKE_C) < MapData.LAKE_R + 30):
		if not player.swimming:
			return ["Fish", func(): activities.start_fishing()]
	var n: NPC = nearest_target(pos, player.forward(), 2.6, true)
	if n != null and n.state != "fight":
		return ["Talk", func():
			Game.say("\"%s\"" % n.lines[randi() % n.lines.size()])
			Game.train("charisma", 0.25)]
	return []

func home_menu() -> void:
	menus.shop("REED HOUSE", "Your mother's porch. Someone kept it swept.", func():
		var out := [["Sleep six hours (restores health)", func(): Game.advance_time(6.0); Game.health = Game.max_health()],
			["Sleep until nightfall", func(): Game.advance_time(fposmod(20.0 - Game.clock, 24.0)); Game.health = Game.max_health()],
			["Save to slot 1", func(): save_slot(1)]]
		for id in Game.owned_outfits:
			out.append(["Wear: " + Player.OUTFITS[id].name, func(): Game.outfit = id; player.wear(id)])
		return out)

func temple_menu() -> void:
	menus.shop("TEMPLE OF MIN-HAPI", "Seven hands, and each is for showing. She grants no weapons here.", func():
		var restored: int = Game.flags.get("restoration", 0)
		return [["Meditate (one hour)", func():
				menus.close()
				player.meditating = true
				Game.advance_time(1.0)
				var gain := 4.0 if Game.flags.get("last_sit", -1) != Game.day else 0.5
				Game.flags["last_sit"] = Game.day
				Game.train("discernment", gain)
				Audio.sfx("chime")
				_vision()],
			["Restore the temple ($200)  [%d/5]" % restored, func():
				if restored < 5 and Game.pay(200):
					Game.flags["restoration"] = restored + 1
					Game.train("reputation", 6.0)
					if restored + 1 == 5:
						Game.say("The temple is whole again. It will not stay so without care.")],
			["Ask Sir Jacob: is she there when I am silent?", func():
				menus.close()
				Game.dialogue_requested.emit([["Sir Jacob", "Some here say she hears each word. Others say the Goddess is a finger pointing past every goddess."],
					["Sir Jacob", "I have sat with both kinds at deathbeds. Neither lacked for mercy. I leave the question open."]], Callable())]])

func _vision() -> void:
	if vision != null:
		return
	vision = MinHapi.new()
	add_child(vision)
	var f := player.forward()
	vision.global_position = player.global_position + f * 3.5
	vision.rotation.y = atan2(f.x, f.z)
	vision.scale = Vector3.ONE * 1.25
	var teachings := ["What you defend was assembled. Care for it, and do not call it eternal.",
		"Perceive the one who angers you as arising. So do you.", "A liberation that needs a throne has not finished.",
		"Nothing stands alone. Therefore no kindness is private."]
	Game.say("Min-Hapi: " + teachings[randi() % teachings.size()])
	get_tree().create_timer(7.0).timeout.connect(func():
		if is_instance_valid(vision):
			vision.queue_free()
		vision = null)

# ---- the Amethyst ----

const SYMBOLS := ["LOTUS", "SCARAB", "CUBE", "SERPENT", "SEVEN"]

## Three reels. Returns the winnings for one $20 pull.
static func slot_pay(a: int, b: int, c: int) -> int:
	if a == b and b == c:
		return 400 if a == 4 else 150
	return 20 if a == b or b == c or a == c else 0

static func total(cards: Array) -> int:
	var t := 0
	var aces := 0
	for c in cards:
		t += mini(c, 10) if c > 1 else 11
		aces += int(c == 1)
	while t > 21 and aces > 0:
		t -= 10
		aces -= 1
	return t

func _card() -> int:
	return randi_range(1, 13)

func deal() -> bool:
	if not hand.is_empty() or not Game.pay(50):
		return false
	hand = [_card(), _card()]
	dealer = [_card()]
	return true

func hit() -> void:
	hand.append(_card())
	if total(hand) > 21:
		Game.say("Bust with %d." % total(hand))
		hand.clear()

func stand() -> void:
	while total(dealer) < 17:
		dealer.append(_card())
	var mine := total(hand)
	var theirs := total(dealer)
	if theirs > 21 or mine > theirs:
		Game.money += 100
		Audio.sfx("pickup")
		Game.say("You win: %d against %d." % [mine, theirs])
	elif mine == theirs:
		Game.money += 50
		Game.say("Push at %d." % mine)
	else:
		Game.say("The house takes it: %d against %d." % [theirs, mine])
	hand.clear()

func casino_menu() -> void:
	menus.shop("THE AMETHYST", "Every clock is stopped. Play money of a fictional house.", func():
		if not hand.is_empty():
			return [["Your hand: %d    Dealer shows: %d" % [total(hand), total(dealer)], func(): pass],
				["Take a card", hit], ["Stand", stand]]
		return [["Blackjack ($50)", func(): deal()],
			["Slot machine ($20)", func():
				if Game.pay(20):
					var r := [randi() % 5, randi() % 5, randi() % 5]
					var won := slot_pay(r[0], r[1], r[2])
					Game.money += won
					Game.say("%s - %s - %s    %s" % [SYMBOLS[r[0]], SYMBOLS[r[1]], SYMBOLS[r[2]], "+$%d" % won if won > 0 else "nothing"])]])

func gym_menu() -> void:
	menus.shop("IRON ANKH GYM", "One session takes an hour.", func():
		var train := func(stat: String):
			if Game.pay(25):
				Game.train(stat, 5.0)
				Game.train("muscle", 2.0)
				Game.train("fat", -2.0)
				Game.advance_time(1.0)
				player.refresh_body()
		return [["Bench press challenge ($25)", func():
				menus.close()
				minigames.start_bench()],
			["Weights: strength", train.bind("strength")], ["Roadwork: stamina", train.bind("stamina")],
			["Sparring: combat", train.bind("combat")], ["Underground bout (win $200)", func():
				menus.close()
				fight_club()]])

func fight_club() -> void:
	var p := player.global_position + player.forward() * 4.0
	var n := population.spawn_npc(p, "gang", "locusts")
	n.name_tag("Pit fighter", Color.ORANGE)
	n.health = 90.0 + Game.stats.combat
	n.armed = false
	n.mission_tag = "bout"
	n.engage(player)
	n.knocked_out.connect(func(_w): Game.money += 200; Game.train("reputation", 4.0); Game.say("Bout won: +$200"))

func diner_menu() -> void:
	menus.shop("BLUE NILE DINER", "", func():
		var out := [["Plate of the day ($12)", func():
				if Game.pay(12):
					Game.health = minf(Game.max_health(), Game.health + 40)
					Game.train("fat", 2.0)
					player.refresh_body()],
			["Feast ($30)", func():
				if Game.pay(30):
					Game.health = Game.max_health()
					Game.train("fat", 6.0)
					player.refresh_body()]]
		_business_entry(out, "diner")
		return out)

func kitchen_menu() -> void:
	menus.shop("COMMUNITY KITCHEN", "Nobody is asked what they believe before they eat.", func():
		var out := [["Serve a shift (one hour)", func(): Game.advance_time(1.0); Game.train("reputation", 3.0); Game.train("charisma", 2.0)],
			["Donate groceries ($50)", func(): if Game.pay(50): Game.train("reputation", 4.0); Game.train("discernment", 1.0)]]
		_business_entry(out, "kitchen")
		return out)

func taxi_menu() -> void:
	menus.shop("FERRYMAN CAB CO.", "Take a cab and press Interact to pick up fares.", func():
		var out := [["Bring round a cab", func():
			population.spawn_vehicle("ferryman_cab", player.global_position + Vector3(6, 0.3, 4), PI * 0.5, Color(0.95, 0.8, 0.1))]]
		_business_entry(out, "taxi")
		return out)

func _business_entry(out: Array, id: String) -> void:
	var b := MapData.business(id)
	if Game.owned_businesses.has(id):
		out.append(["You own this ($%d a day)" % b.income, func(): pass])
	else:
		out.append(["Buy the business ($%d)" % b.cost, func():
			if Game.pay(b.cost):
				Game.owned_businesses.append(id)
				Game.say("%s is yours. Income arrives at midnight." % b.name)])

func clothes_menu() -> void:
	menus.shop("LOTUS THREADS", "", func():
		var out := []
		for id in Player.OUTFITS:
			var o: Dictionary = Player.OUTFITS[id]
			var owned := Game.owned_outfits.has(id)
			out.append(["%s %s" % [o.name, "(owned)" if owned else "$%d" % o.cost], func():
				if Game.owned_outfits.has(id) or Game.pay(o.cost):
					if not Game.owned_outfits.has(id):
						Game.owned_outfits.append(id)
						Game.train("charisma", 3.0)
					Game.outfit = id
					player.wear(id)])
		return out)

func arms_menu() -> void:
	menus.shop("WATCHMAN SUPPLY", "Licensed to 'private security'. In this game's fiction only.", func():
		var out := []
		for id in Arsenal.ORDER:
			var w := Arsenal.get_def(id)
			if not w.has("cost"):
				continue
			if not Game.weapons.has(id):
				out.append(["%s ($%d)" % [w.name.capitalize(), w.cost], func(): if Game.pay(w.cost): Game.give(id, w.get("pack", 0))])
			elif w.has("pack"):
				out.append(["%s: %d rounds ($%d)" % [w.name.capitalize(), w.pack, w.ammo_cost], func(): if Game.pay(w.ammo_cost): Game.give(id, w.pack)])
		out.append(["Padded vest ($200)", func(): if Game.pay(200): Game.armor = 100.0])
		return out)

func garage_menu() -> void:
	menus.shop("SEAN'S GARAGE", "Master Sean: \"I don't ask where it came from. I do ask what it's leaking.\"", func():
		var v: Vehicle = player.vehicle
		var out := [["Repair ($80)", func(): if Game.pay(80): v.health = 100.0]]
		for c in [["Emerald", Color(0.05, 0.55, 0.3)], ["Ivory", Color(0.92, 0.9, 0.82)], ["Gold", Color(0.85, 0.65, 0.15)], ["Midnight", Color(0.06, 0.07, 0.18)], ["Crimson", Color(0.65, 0.08, 0.1)]]:
			out.append(["Paint %s ($60)" % c[0], func(): if Game.pay(60): v.repaint(c[1])])
		if v.cls() == "car" and not v.spec.get("tuned", false):
			out.append(["Stiffen suspension: better steering ($250)", func():
				if Game.pay(250):
					v.spec = v.spec.duplicate()
					v.spec.turn = v.spec.turn * 1.2
					v.spec["tuned"] = true])
		if v.cls() == "car" and v.spec.shape not in ["hover"]:
			out.append(["Nitrous, three shots ($500)  [%d left]" % int(v.mods.get("nitro", 0)), func():
				if Game.pay(500):
					v.mods["nitro"] = 3
					Game.say("Press %s while driving to fire it." % Settings.key_name("sprint"))])
			var wheels := ["lowrider", "sport", "plain", "heavy"]
			var names := ["gold wire", "five-spoke", "chrome", "off-road"]
			var at := (wheels.find(v.mods.get("wheels", "plain")) + 1) % 4
			out.append(["Wheels: fit %s ($150)" % names[at], func(): if Game.pay(150): v.set_mod("wheels", wheels[at])])
			if not v.mods.get("spoiler", false):
				out.append(["Rear spoiler ($200)", func(): if Game.pay(200): v.set_mod("spoiler", true)])
			var neon := ["35ff9a", "33c8ff", "ff37c0", "ffb020", "9a4dff"]
			var next: String = neon[(neon.find(v.mods.get("neon", "")) + 1) % neon.size()]
			out.append(["Underglow: change colour ($250)", func(): if Game.pay(250): v.set_mod("neon", next)])
			if not v.has_hydraulics():
				out.append(["Hydraulics ($400)", func(): if Game.pay(400): v.mods["hydraulics"] = true])
		out.append(["Store this vehicle (%d/6)" % Game.garage.size(), func():
			if Game.garage.size() < 6:
				Game.garage.append({"id": v.spec.id, "color": v.color.to_html(false), "mods": v.mods.duplicate()})
				exit_vehicle()
				population.cars.erase(v)
				v.queue_free()
				Game.say("Stored. Take it out on foot at the garage.")
				menus.close()])
		return out)

func garage_collect() -> void:
	menus.shop("SEAN'S GARAGE", "Vehicles in storage.", func():
		var out := []
		for i in Game.garage.size():
			var g: Dictionary = Game.garage[i]
			out.append(["Take out %s" % Population.vehicle_spec(g.id).name, func():
				var v := population.spawn_vehicle(g.id, player.global_position + Vector3(5, 0.4, 5), PI * 0.5, Color(g.color))
				v.set_meta("mine", true)
				for key in g.get("mods", {}):
					v.mods[key] = g.mods[key]
				v.repaint(v.color)
				Game.garage.remove_at(i)
				return false])
		return out)

func vaelith_menu() -> void:
	menus.shop("SANCTUARY OF VAELITH", "\"We ask neither worship nor submission.\"", func():
		var out := []
		if Game.missions_done.has("m6"):
			out.append(["Request a craft", func():
				population.spawn_vehicle("vaelith_skiff", player.global_position + Vector3(7, 2, 0), 0.0, Color(0.75, 0.82, 0.95))
				return false])
		else:
			out.append(["The crystal is silent. (Finish Chapter I)", func(): pass])
		return out)

# ------------------------------------------------------------------ frame

func _unhandled_input(e: InputEvent) -> void:
	if not playing or menus.is_open():
		return
	if e.is_action_pressed("retry") and missions.redo_time > 0.0 and not hud.in_dialogue():
		missions.quick_retry()
		return
	if map_layer.visible:
		if e.is_action_pressed("map") or e.is_action_pressed("pause"):
			map_layer.visible = false
			get_tree().paused = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if e.is_action_pressed("pause"):
		menus.pause_menu()
	elif e.is_action_pressed("map"):
		open_map()
	elif e.is_action_pressed("interact"):
		interact()
	elif hud.in_dialogue():
		return
	elif e.is_action_pressed("vehicle"):
		toggle_vehicle()
	elif e.is_action_pressed("radio") and player.in_vehicle():
		Audio.next_station()
		_radio_t = 0.5
	elif e.is_action_pressed("recruit"):
		recruit()

func open_map() -> void:
	full_map.open_at(player.global_position)
	map_layer.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func interact() -> void:
	if hud.in_dialogue():
		hud.advance_dialogue()
	elif not _context.is_empty():
		_context[1].call()

func toggle_vehicle() -> void:
	if player.in_vehicle():
		exit_vehicle()
		return
	if player.entering != null or player.roll_t > 0.0:
		return
	var v := nearest_vehicle(player.global_position, 6.0)
	if v != null:
		player.begin_entry(v)
	elif _near("garage", 8.0) and not Game.garage.is_empty():
		garage_collect()

func recruit() -> void:
	var allies := population.peds.filter(func(n): return is_instance_valid(n) and n.kind == "ally")
	var n := nearest_target(player.global_position, player.forward(), 4.0, true)
	if n != null and n.kind == "gang" and n.faction == "brotherhood":
		var cap := 1 + int(Game.stats.reputation / 25.0)
		if allies.size() >= cap and n.mission_tag != "disciple":
			Game.say("Your reputation supports only %d companion(s)." % cap)
			return
		n.kind = "ally"
		n.state = "follow"
		n.health = 110.0
		n.set_meta("loyalty", 50)
		Game.say("A disciple walks with you.")
	elif not allies.is_empty():
		for a in allies:
			a.kind = "gang"
			a.state = "walk"
			a.visible = true
		Game.say("Companions sent home.")
	else:
		Game.say("Face a Brotherhood member to recruit them.")

func _process(delta: float) -> void:
	for t in _tracers:
		t[1] -= delta
		if t[1] <= 0.0:
			t[0].queue_free()
	_tracers = _tracers.filter(func(t): return t[1] > 0.0)
	if get_tree().paused:
		return
	var focus := player.global_position
	streamer.update(focus)
	sky.tick(delta, focus)
	if not playing:
		return
	time += delta
	population.tick(delta, focus)
	wanted.tick(delta)
	territory.tick(delta)
	missions.tick(delta)
	activities.tick(delta)
	pickups.tick(delta)
	stunts.tick(delta)
	sigils.tick(delta)
	phone.tick(delta)
	minigames.tick(delta)
	cutscene.tick(delta)
	street.tick(delta, focus)
	population.ambush_check(delta, focus)
	_position_givers()
	_update_signals()
	_context = [] if hud.in_dialogue() else _find_context()
	hud.prompt = "" if _context.is_empty() else "[%s] %s" % [Settings.key_name("interact"), _context[0]]
	if not player.in_vehicle() and player.entering == null and nearest_vehicle(focus, 2.8) != null and _context.is_empty():
		hud.prompt = "[%s] Drive %s" % [Settings.key_name("vehicle"), nearest_vehicle(focus, 2.8).spec.name]
	_update_marker()
	_discover(delta)
	_radio(delta)

func _update_marker() -> void:
	missions.redo_time = maxf(0.0, missions.redo_time - get_process_delta_time())
	if Engine.get_process_frames() % 30 == 0:
		_update_contacts()
	var m = activities.marker if activities.marker != null else missions.marker
	if m == null and territory.active != "":
		m = territory.banner_pos(territory.active)
	if m == null and Game.mission_active == "":
		var n := missions.next_available()
		if not n.is_empty():
			m = givers[n.giver].global_position
	# in a boss fight the health bar is enough; the beacon would only hide the boss
	marker_node.visible = m != null and not cutscene.active and missions.step.get("type") not in ["boss", "lamps", "rings", "drones", "eye", "memories"]
	if m != null:
		marker_node.global_position = m + Vector3(0, 1.2, 0)
		marker_node.rotation.y += 0.02
		marker_node.scale = Vector3.ONE * (1.0 + sin(time * 4.0) * 0.08)

func _discover(delta: float) -> void:
	for id in scrolls:
		var s: Node3D = scrolls[id]
		if not s.visible:
			continue
		s.rotation.y += delta * 1.6
		if s.global_position.distance_to(player.global_position + Vector3(0, 1, 0)) < 2.0:
			s.visible = false
			Game.found_manuscripts.append(id)
			Game.train("discernment", 4.0)
			Audio.sfx("chime")
			for m in Game.manuscripts:
				if m.id == id:
					Game.say("Manuscript found: %s (%d/%d)" % [m.title, Game.found_manuscripts.size(), Game.manuscripts.size()])
	_discover_t -= delta
	if _discover_t <= 0.0:
		_discover_t = 0.5
		var flat := Vector2(player.global_position.x, player.global_position.z)
		for p in MapData.PLACES:
			var key: String = "seen_" + p.id
			if not Game.flags.has(key) and flat.distance_to(p.pos) < 110.0:
				Game.flags[key] = true
				Game.say("Discovered: %s" % p.name)
				if p.has("note"):
					hud.radio_line(p.note)
					Audio.sfx("chime", -6.0)

func _radio(delta: float) -> void:
	if not player.in_vehicle() or Audio.station < 0:
		return
	var st: Dictionary = Game.radio[Audio.station]
	if not st.get("talk", false):
		return
	_radio_t -= delta
	if _radio_t <= 0.0:
		_radio_t = 12.0
		var ok: Array = st.lines.filter(func(l): return l.after == "" or Game.missions_done.has(l.after))
		# newer story lines are favoured
		var line: Dictionary = ok[ok.size() - 1] if randf() < 0.5 else ok[randi() % ok.size()]
		hud.radio_line("%s: %s" % [st.name, line.text])
