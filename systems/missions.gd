class_name Missions
extends Node
## Data-driven mission runner (data/missions.json).

var world: Node
var step: Dictionary = {}
var marker = null         # Vector3 or null
var _items: Array = []
var _foes: Array = []
var _busy := false
var time_left := 0.0
var quarry: Vehicle
var disciples: Array = []
var wave := 0
var _progress := 0.0
var _near := 0.0
var _far := 0.0
var _base := 0
var escortee: NPC
var boss: NPC
var valves_done: Array = []
var suspicion := 0.0      # 0 to 1 while sneaking
var alarmed := false
var _summoned := false
var copies: Array = []     # discern: identical figures, one of them real
var real_copy: NPC
var round_no := 0
var sequence: Array = []   # lamps: the order to repeat
var entered := 0
var _show_t := 0.0
var _swaps := 0
var fighters: Array = []    # both sides of a street battle
var evacuees: Array = []
var saved := 0
var lost := 0
var truck: Vehicle
var travelled := 0.0
var _ambushes := 0
const REDO_SECONDS := 25.0
var redo_time := 0.0       # while positive, one key starts the failed job again
var rival: Vehicle
var rival_run := 0.0
var cargo: Vehicle         # the vehicle whose condition a delivery is judged by
var guest: NPC             # someone who has come to speak
var craft: Vehicle         # the craft a flying step depends on
var heard: Array = []      # memories: which Wardens you have listened to

static func indoors(s: Dictionary) -> bool:
	return s.has("vault") or s.has("studio") or s.has("lab") or s.has("archive") or s.has("lattice")

## Which interior a point is in, or "" above ground.
static func room_of(p: Vector3) -> String:
	if not Vault.contains(p):
		return ""
	if Archive.contains(p):
		return "archive"
	if Lattice.contains(p):
		return "lattice"
	return "studio" if Studio.contains(p) else ("lab" if Lab.contains(p) else "vault")

static func room_at(room: String, local: Vector3) -> Vector3:
	match room:
		"studio": return Studio.at(local)
		"lab": return Lab.at(local)
		"archive": return Archive.at(local)
		"lattice": return Lattice.at(local)
	return Vault.at(local)

static func entry_of(room: String) -> Vector3:
	return room_at(room, {"studio": Studio.ENTRY, "lab": Lab.ENTRY, "archive": Archive.ENTRY, "lattice": Lattice.ENTRY}.get(room, Vault.ENTRY))

func mission(id: String) -> Dictionary:
	for m in Game.missions + Game.side_missions:
		if m.id == id:
			return m
	return {}

## The next unfinished job of each contact whose story has got that far.
func side_offers() -> Array:
	var out := []
	var seen := {}
	for m in Game.side_missions:
		if seen.has(m.strand) or Game.missions_done.has(m.id):
			continue
		seen[m.strand] = true
		if Game.missions_done.has(m.after):
			out.append(m)
	return out

func next_available() -> Dictionary:
	for m in Game.missions:
		if not Game.missions_done.has(m.id):
			return m
	return {}

func pos_of(s: Dictionary) -> Vector3:
	var p := Vector2.ZERO
	if s.has("vault"):
		return Vault.at(Vector3(s.vault[0], s.vault[1], s.vault[2]))
	for room in ["studio", "lab", "archive", "lattice"]:
		if s.has(room):
			return room_at(room, Vector3(s[room][0], s[room][1], s[room][2]))
	if s.has("at"):
		p = MapData.place(s.at).pos
	elif s.has("pos"):
		p = Vector2(s.pos[0], s.pos[1])
	if s.has("offset"):
		p += Vector2(s.offset[0], s.offset[1])
	return Vector3(p.x, maxf(MapData.height(p.x, p.y), 0.0) + 0.3, p.y)

func start(id: String) -> bool:
	var m := mission(id)
	if m.is_empty() or Game.mission_active != "" or Game.missions_done.has(id):
		return false
	Game.mission_active = id
	Game.mission_step = 0
	_keep_loadout()
	redo_time = 0.0
	Game.say("Mission: %s" % m.title)
	_enter_step()
	return true

func objective() -> String:
	if Game.mission_active == "":
		if not retry_info().is_empty():
			return {"studio": "Retry at the door of the studio, Black Cube Plaza", "lab": "Retry at the door of the Mantid Laboratory, Ironhaven", "archive": "Retry at the ring of light by the Sanctuary of Vaelith", "lattice": "Retry at the door of the Ring Array, Crown City"}.get(retry_info().get("room"), "Retry from the hatch at the Serpent Refinery, Redwater")
		var n := next_available()
		return "" if n.is_empty() else "Next: %s (%s)" % [n.title, MapData.place(n.start).name]
	var text: String = step.get("text", "")
	match step.get("type", ""):
		"paint": text += "  %d/%d" % [mini(step_count(), int(step.count)), int(step.count)]
		"tail": text += "  %d%%" % int(_progress / float(step.seconds) * 100.0)
		"survive": text += "  wave %d/%d" % [wave, int(step.waves)]
		"activate": text += "  %d/3  %ds" % [valves_done.size(), int(ceilf(time_left))]
		"sneak": text += "  (ALARM)" if alarmed else ""
		"destroy": text += "  %d/3" % _broken()
		"rings":
			text += "  gate %d/%d" % [round_no + 1, step.points.size()]
			if marker != null and world.player.vehicle != null:
				var rise: float = marker.y - world.player.vehicle.global_position.y
				if absf(rise) > 8.0:
					text += "  (%s %d m)" % ["up" if rise > 0.0 else "down", int(absf(rise))]
		"drones": text += "  %d left" % world.sky_war.drones.size()
		"memories": text += "  %d/%d" % [heard.size(), _sites().size()]
		"battle": text += "  %d left" % _enemies()
		"evacuate": text += "  saved %d  lost %d" % [saved, lost]
		"convoy": text += "  %d%%" % int(travelled / maxf(1.0, _route_length()) * 100.0)
		"race": text += "  gate %d/%d" % [round_no + 1, step.points.size()]
		"carry":
			if cargo != null and is_instance_valid(cargo):
				text += "  condition %d%%" % int(maxf(0.0, cargo.health))
		"gates": text += "  gate %d/%d" % [round_no + 1, step.points.size()]
		"discern": text += "  %d/%d" % [round_no, int(step.rounds)]
		"lamps": text += "  round %d/%d%s" % [round_no + 1, step.rounds.size(), "  watch" if _show_t > 0.0 else "  %d/%d" % [entered, sequence.size()]]
	if step.has("timer"):
		text += "  %ds" % int(ceilf(time_left))
	return text

func step_count() -> int:
	return Game.flags.get("sigils", []).size() - _base

func _clear_step() -> void:
	for i in _items:
		if is_instance_valid(i):
			i.queue_free()
	_items.clear()
	for f in _foes:
		if is_instance_valid(f):
			f.mission_tag = ""  # leftovers despawn like anyone else
	_foes.clear()
	for f in fighters + evacuees:
		if is_instance_valid(f):
			f.mission_tag = ""
	fighters.clear()
	evacuees.clear()
	if truck != null and is_instance_valid(truck):
		truck.driver = ""
		truck.ambient = true
	truck = null
	if rival != null and is_instance_valid(rival):
		rival.driver = ""
		rival.ambient = true
	rival = null
	cargo = null
	for c in copies:
		if is_instance_valid(c):
			c.queue_free()
	copies.clear()
	real_copy = null
	if world != null and world.get("sky_war") != null:
		world.sky_war.clear()
		for i in Archive.PILLARS.size():
			world.archive.set_heard(i, false)
		for i in Lattice.THRONES.size():
			world.lattice.set_heard(i, false)
		world.lattice.set_anchors(false)
	if world != null and world.get("lab") != null:
		for i in Lab.LAMPS.size():
			world.lab.light(i, false)
	marker = null

func _enter_step() -> void:
	_clear_step()
	var m := mission(Game.mission_active)
	if m.is_empty():
		return
	if Game.mission_step >= m.steps.size():
		_complete(m)
		return
	step = m.steps[Game.mission_step]
	time_left = float(step.get("timer", step.get("seconds", 0.0) if step.type == "activate" else 0.0))
	_progress = 0.0
	_near = 0.0
	_far = 0.0
	suspicion = 0.0
	alarmed = false
	_summoned = false
	_swaps = 0
	round_no = 0
	match step.type:
		"paint":
			_base = Game.flags.get("sigils", []).size()
		"give":
			Game.give(step.weapon, int(step.ammo))
			Game.say("Received: %s" % Arsenal.get_def(step.weapon).name)
			_advance.call_deferred()
		"recruit":
			marker = pos_of(step)
			disciples.clear()
			for i in int(step.count):
				var n: NPC = world.population.spawn_npc(pos_of(step) + Vector3(i * 4.0 - 2.0, 0, 0), "gang", "brotherhood")
				n.state = "idle"
				n.mission_tag = "disciple"
				n.name_tag("Disciple", Color(0.5, 1.0, 0.7))
				disciples.append(n)
		"tail", "chase":
			_spawn_quarry()
		"survive":
			marker = pos_of(step)
			wave = 0
			_next_wave()
		"enter":
			if step.get("room", "vault") == "studio":
				world.studio.reset_cores()
			elif step.get("room", "vault") == "lattice":
				world.lattice.reset_cores()
			elif step.get("room", "vault") == "vault":
				world.vault.set_gate(false)
				world.vault.set_water(0.0)
			world.enter_room(step.get("room", "vault"))
			_advance.call_deferred()
		"exit":
			world.leave_room(pos_of(step))
			_advance.call_deferred()
		"activate":
			valves_done.clear()
			marker = Vault.at(Vault.VALVES[0])
		"escort":
			if step.has("vault"):
				world.vault.set_gate(true)
			marker = pos_of(step)
			if escortee == null or not is_instance_valid(escortee):
				var start := Vault.at(Vault.CELL)
				if step.has("from"):
					start = room_at("lab" if step.has("lab") else "studio", Vector3(step.from[0], step.from[1], step.from[2]))
				escortee = world.population.spawn_npc(start, "gang", "brotherhood")
				escortee.fig.dress(step.look)
				_rename(escortee, step.who, Color(0.4, 0.95, 1.0))
			escortee.kind = "ally"
			escortee.mission_tag = "escort"
			escortee.health = 140.0
			# someone across the room waits to be fetched
			escortee.state = "idle" if step.has("from") else "follow"
		"boss":
			var at: Vector3 = world.player.global_position + world.player.forward() * 9.0
			if quarry != null and is_instance_valid(quarry):
				at = quarry.global_position + quarry.global_transform.basis.x * -3.0
			at.y = maxf(MapData.height(at.x, at.z), 0.0) + 0.4
			if indoors(step) or step.has("pos"):
				at = pos_of(step)
			boss = world.population.spawn_npc(at, "gang", step.faction)
			boss.mission_tag = "mission"
			boss.health = float(step.health)
			boss.full = boss.health
			boss.damage = 7.0
			boss.armed = true
			boss.weapon = "smg"
			boss.fig.dress(step.look)
			_rename(boss, step.name, Color(1.0, 0.4, 0.35))
			boss.engage(world.player)
			_foes.append(boss)
			marker = boss.global_position
			if step.has("doubles"):
				Lab.contact_shadow(boss)
				_make_doubles()
		"talk":
			_busy = true
			var lines: Array = step.lines
			if step.has("flag") and Game.flags.has(step.flag):  # what you chose earlier is remembered
				lines = step.variants[clampi(int(Game.flags[step.flag]), 0, step.variants.size() - 1)]
			Game.dialogue_requested.emit(lines, _advance)
		"choice":
			_busy = true
			world.show_choice(step, _chosen)
		"enter_vehicle":
			var p := pos_of(step) + Vector3(5, 0.2, 3)
			var v: Vehicle = world.population.spawn_vehicle(step.vehicle, p, PI * 0.5,
				Color(0.1, 0.55, 0.3))
			v.set_meta("mission", true)
			marker = p
			_items.append(Node3D.new())
			add_child(_items.back())
		"goto", "meditate":
			marker = pos_of(step)
		"collect":
			if not step.get("follow", false):
				marker = pos_of(step)
			elif quarry != null and is_instance_valid(quarry):
				marker = quarry.global_position + quarry.global_transform.basis.z * (quarry.spec.l * 0.5 + 1.2)
			else:
				marker = world.player.global_position + Vector3(3, 0, 0)
			var crate := MeshInstance3D.new()
			if indoors(step):  # a turning crystal
				var gem := SphereMesh.new()
				gem.radius = 0.45
				gem.height = 1.3
				gem.radial_segments = 4
				gem.rings = 1
				gem.material = Mats.flat(Color(0.3, 0.95, 1.0), 0.9)
				crate.mesh = gem
			else:
				var box := BoxMesh.new()
				box.size = Vector3(0.9, 0.7, 0.9)
				box.material = Mats.flat(Color(0.7, 0.5, 0.2), 0.3)
				crate.mesh = box
			world.add_child(crate)
			crate.global_position = marker + Vector3(0, 0.9 if indoors(step) else 0.3, 0)
			if indoors(step):
				crate.create_tween().set_loops().tween_property(crate, "rotation:y", TAU, 3.0).from(0.0)
			_items.append(crate)
		"defeat":
			marker = pos_of(step)
			_spawn_foes()
		"capture":
			marker = pos_of(step)
		"sneak":
			marker = pos_of(step)
			for w in step.watchers:
				var a := Studio.at(Vector3(w[0], 0.2, w[1]))
				var b := Studio.at(Vector3(w[2], 0.2, w[3]))
				var n: NPC = world.population.spawn_npc(a, "gang", "crown")
				n.mission_tag = "mission"
				n.armed = false
				n.loop = [a, b]
				n.loop_i = 1
				n.speed = 1.7
				n.state = "walk"
				_foes.append(n)
		"destroy":
			marker = pos_of(step)
			if step.has("lattice"):
				world.lattice.set_anchors(true)
		"gates":
			marker = pos_of({"pos": step.points[0]})
		"phantoms":
			marker = pos_of(step)
			var total := int(step.real) + int(step.get("false"))
			var order := range(total)
			order.shuffle()
			for i in total:
				var a: float = order[i] * TAU / total
				var n: NPC = world.population.spawn_npc(pos_of(step) + Vector3(cos(a) * 11.0, 0.1, sin(a) * 7.0), "gang", step.faction)
				n.mission_tag = "mission"
				n.state = "idle"
				n.armed = i % 3 == 0
				n.weapon = "pistol"
				if i < int(step.real):
					Lab.contact_shadow(n)
					_foes.append(n)
				else:
					n.make_phantom()
					copies.append(n)
		"discern":
			_shuffle_copies()
		"lamps":
			_new_sequence()
		"summon":
			var at := pos_of(step)
			guest = world.population.spawn_npc(at, "civilian")
			guest.kind = "story"
			guest.state = "idle"
			guest.mission_tag = "guest"
			guest.fig.dress(step.look)
			_rename(guest, step.who, Color(0.6, 0.85, 1.0))
			_advance.call_deferred()
		"rings":
			craft = world.player.vehicle
			_next_ring()
		"drones":
			craft = world.player.vehicle
			var c := _sky(step.center)
			for i in int(step.count):
				var a := TAU * i / int(step.count)
				world.sky_war.spawn(c + Vector3(cos(a) * 55.0, sin(a * 2.0) * 20.0, sin(a) * 55.0))
			marker = c
			_repair()
		"eye":
			craft = world.player.vehicle
			var c := _sky(step.center)
			world.sky_war.spawn(c, float(step.health), true)
			for i in int(step.guards):
				var a := TAU * i / int(step.guards)
				world.sky_war.spawn(c + Vector3(cos(a) * 40.0, 0, sin(a) * 40.0))
			marker = c
			_repair()
		"battle":
			marker = pos_of(step)
			_muster()
		"evacuate":
			marker = pos_of(step)
			_muster()
			_gather(int(step.count))
		"convoy":
			_load_truck()
		"race":
			_line_up()
		"carry":
			marker = pos_of(step)
			cargo = world.player.vehicle
			if cargo != null:
				cargo.health = 100.0
		"memories":
			heard.clear()
			marker = _sites()[0]
		"ending":
			_busy = true
			var id := Endings.which(int(Game.flags.get(Game.mission_active + "_choice", 0)), Game.stats, Game.flags)
			Game.flags["ending"] = id
			world.hud.banner(Endings.TITLES[id], "The future of New Amenti", Color(1.0, 0.85, 0.4), 12.0)
			Game.dialogue_requested.emit(Endings.lines(id, Game.stats, Game.flags), _advance)
		_:
			push_error("Unknown mission step " + step.type)

func _spawn_foes() -> void:
	for i in int(step.count):
		var n: NPC = world.population.spawn_npc(pos_of(step) + Vector3(i * 2.5 - 1.0, 0, 2.0), "gang", step.faction)
		n.mission_tag = "mission"
		n.state = "idle"
		n.armed = indoors(step) and i % 2 == 0
		n.weapon = "pistol"
		_foes.append(n)

func _chosen(i: int) -> void:
	var o: Dictionary = step.options[i]
	Game.train(o.stat, o.gain)
	Game.flags[Game.mission_active + "_choice"] = i
	Game.dialogue_requested.emit(o.reply, _advance)

func _advance() -> void:
	_busy = false
	if Game.mission_active == "":
		return
	Game.mission_step += 1
	_enter_step()

func _complete(m: Dictionary) -> void:
	_release_quarry()
	_dismiss_escort()
	_dismiss_guest()
	if m.id == "m19":
		Game.set_turf("redwater", "brotherhood")
	if m.id == "m43":
		Game.set_turf("downtown", "brotherhood")
	if m.id == "m31":
		Game.set_turf("ashlands", "brotherhood")
		Game.set_turf("ironworks", "brotherhood")
	if m.id == "m25":
		Game.set_turf("violet_strip", "brotherhood")
		Game.set_turf("black_cube_plaza", "brotherhood")
	Game.missions_done.append(m.id)
	Game.flags.erase("retry")
	Game.mission_active = ""
	step = {}
	Game.money += int(m.reward)
	Game.train("reputation", 5.0)
	Audio.sfx("pass")
	Game.say("MISSION COMPLETE: %s  +$%d" % [m.title, int(m.reward)])
	world.hud.banner("MISSION PASSED", "%s    +$%d    RESPECT +" % [m.title, int(m.reward)], Color(0.98, 0.8, 0.3))
	Game.story_event.emit(m.id)
	if m.get("side", false):
		return
	var following := next_available()
	if following.is_empty() or int(following.chapter) != int(m.chapter):
		var names := {1: "Return to Emerald Grove", 2: "Rise of the Brotherhood", 3: "Blood of the Crimson Serpent", 4: "The Violet Crown", 5: "Children of the Mantid", 6: "Beyond the Terran Veil", 7: "War of the Four Banners", 8: "The Seven-Armed Revelation"}
		var numeral: String = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"][int(m.chapter)]
		world.hud.banner("CHAPTER %s COMPLETE" % numeral, names[int(m.chapter)], Color(0.5, 1.0, 0.65), 6.0)
		if following.is_empty():
			Game.say("The story is told. The city stays open.")
	if m.id == "m49":  # the last thing on screen is the future you made
		world.hud.banner(Endings.TITLES.get(Game.flags.get("ending", ""), "THE END"), "Chapter VIII complete    The city stays open", Color(1.0, 0.85, 0.4), 14.0)

func fail(reason: String) -> void:
	if Game.mission_active == "":
		return
	_remember_checkpoint()
	Game.flags["redo"] = Game.mission_active
	redo_time = REDO_SECONDS
	_clear_step()
	_release_quarry()
	_dismiss_escort()
	_dismiss_guest()
	world.vault.set_water(0.0)
	var inside := room_of(world.player.global_position)
	if inside != "":
		world.leave_room(door_of(inside) + Vector3(0, 0, 4))
	for n in disciples:
		if is_instance_valid(n) and n.kind != "ally":
			n.queue_free()
	for v in world.population.cars:
		if is_instance_valid(v) and v.has_meta("mission") and v.driver != "player":
			v.queue_free()
	Game.mission_active = ""
	step = {}
	_busy = false
	Audio.sfx("fail")
	Game.say("Mission failed: %s" % reason)
	world.hud.banner("MISSION FAILED", reason.capitalize(), Color(0.95, 0.35, 0.3))

func on_event(kind: String, arg = null) -> void:
	if Game.mission_active == "" or _busy:
		return
	if kind == "captured" and step.get("type") == "capture" and arg == step.district:
		_advance()

func meditate_here(pos: Vector3) -> bool:
	if step.get("type") != "meditate" or _busy:
		return false
	if Vector2(pos.x, pos.z).distance_to(Vector2(marker.x, marker.z)) > 9.0:
		return false
	if step.get("night", false) and SkyCycle.night_factor() < 0.3:
		Game.say("It is not yet dark. Rest at a safehouse or wait.")
		return true
	_advance()
	return true

func negotiate() -> bool:
	if step.get("type") != "defeat":
		return false
	if not world.territory.can_parley(step.faction):
		Game.say("They laugh. (Charisma and discernment help.)")
		return true
	if Game.pay(60):
		Game.train("charisma", 8.0)
		for f in _foes:
			if is_instance_valid(f):
				f.queue_free()
		_foes.clear()
		Game.say("You pay their supper money and ask their names. They walk away.")
		_advance()
	return true

func tick(delta: float) -> void:
	if Game.mission_active == "" or _busy:
		return
	var p: Player = world.player
	var pos := p.global_position
	var flat := Vector2(pos.x, pos.z)
	_tick_new(delta, pos)
	if Game.mission_active == "" or _busy:
		return
	match step.get("type", ""):
		"enter_vehicle":
			if p.vehicle != null and p.vehicle.spec.id == step.vehicle:
				_advance()
		"goto":
			if flat.distance_to(Vector2(marker.x, marker.z)) < float(step.radius) and (not step.get("vehicle", false) or p.in_vehicle()):
				_advance()
		"collect":
			if flat.distance_to(Vector2(marker.x, marker.z)) < 2.0 and not p.in_vehicle():
				Audio.sfx("pickup")
				_advance()
		"defeat":
			var standing := 0
			for f in _foes:
				if is_instance_valid(f) and f.alive():
					standing += 1
					var alerted: bool = indoors(step) and f.global_position.distance_to(pos) < 17.0
					if f.state == "idle" and (alerted or (f.global_position.distance_to(pos) < 4.0 and p.lock == f)):
						f.engage(p)
			if standing == 0:
				_advance()
		"capture":
			if Game.territories[step.district].owner == "brotherhood":
				_advance()
			elif world.territory.active == "" and flat.distance_to(Vector2(marker.x, marker.z)) < 8.0:
				world.territory.start(step.district)

## Capture banners may sit away from the district centre while a mission points at them.
func capture_pos(district: String):
	if step.get("type") == "capture" and step.district == district:
		return marker
	return null

func _spawn_quarry() -> void:
	var at := pos_of(step)
	var line := Vector2(at.x, roundf(at.z / 96.0) * 96.0)
	var dir := Vector2(1, 0)
	var p := line + Population.lane_offset(dir)
	quarry = world.population.spawn_vehicle(step.vehicle, Vector3(p.x, 0.3, p.y), -PI * 0.5, Color(0.62, 0.05, 0.08))
	quarry.driver = "ai"
	quarry.ai_dir = dir
	quarry.ai_next = Vector2((floorf(line.x / 96.0) + 1.0) * 96.0, line.y)
	quarry.set_rider(true)
	if step.type == "chase":
		quarry.panic = 9999.0
	marker = quarry.global_position

func _next_wave() -> void:
	wave += 1
	for i in 2 + wave:
		var a := -PI * 0.5 + (i - (1 + wave) * 0.5) * 0.5
		var p: Vector3 = marker + Vector3(cos(a) * 24.0, 0.3, -sin(a) * 24.0)
		var who: String = step.faction
		if step.has("factions"):
			who = step.factions[(wave - 1) % step.factions.size()]
		var n: NPC = world.population.spawn_npc(p, "gang", who)
		n.mission_tag = "mission"
		n.health = 35.0 + wave * 8.0
		n.armed = wave >= 2 and i % 3 == 0
		n.weapon = "pistol"
		n.engage(world.player)
		_foes.append(n)
	Game.say("Wave %d of %d" % [wave, int(step.waves)])

func _release_quarry() -> void:
	if quarry != null and is_instance_valid(quarry):
		quarry.ambient = true
		quarry.panic = 0.0
	quarry = null

func _tick_new(delta: float, pos: Vector3) -> void:
	if step.has("timer"):
		time_left -= delta
		if time_left <= 0.0:
			fail("too slow")
			return
	match step.get("type", ""):
		"paint":
			# point at the nearest mark still standing
			var best := 1e9
			for s in world.sigils.spots:
				if not world.sigils.painted(s.id) and pos.distance_to(s.pos) < best:
					best = pos.distance_to(s.pos)
					marker = s.pos + Vector3(-1.2, 0.3, 0)
			if step_count() >= int(step.count):
				_advance()
		"recruit":
			var joined := 0
			for n in disciples:
				if is_instance_valid(n) and n.kind == "ally":
					joined += 1
			if joined >= int(step.count):
				_advance()
		"tail":
			if quarry == null or not is_instance_valid(quarry) or quarry.wrecked or quarry.health < 80.0:
				fail("the courier was spooked")
				return
			marker = quarry.global_position
			var d := Vector2(pos.x - marker.x, pos.z - marker.z).length()
			_near = _near + delta if d < 9.0 else maxf(0.0, _near - delta)
			_far = _far + delta if d > 70.0 else 0.0
			if _near > 3.0:
				fail("you were seen")
			elif _far > 6.0:
				fail("you lost the car")
			else:
				_progress += delta
				if _progress >= float(step.seconds):
					_release_quarry()
					_advance()
		"chase":
			if quarry == null or not is_instance_valid(quarry):
				fail("the courier got away")
				return
			marker = quarry.global_position
			if quarry.health < 45.0 or quarry.wrecked:
				if not quarry.wrecked:
					quarry.driver = ""
					quarry.speed = 0.0
					quarry.panic = 0.0
					quarry.set_rider(false)
				_advance()
			elif Vector2(pos.x - marker.x, pos.z - marker.z).length() > 260.0:
				fail("the courier got away")
		"escort":
			if escortee == null or not is_instance_valid(escortee) or not escortee.alive():
				fail("%s fell" % step.who)
			elif escortee.state == "idle":
				marker = escortee.global_position
				if pos.distance_to(marker) < 5.0:
					escortee.state = "follow"
					marker = pos_of(step)
					Game.say("%s is with you." % step.who)
			elif escortee.global_position.distance_to(marker) < float(step.radius) and pos.distance_to(marker) < float(step.radius):
				_advance()
		"activate":
			time_left -= delta
			if time_left <= 0.0:
				fail("the cistern flooded")
				return
			world.vault.set_water(1.0 - time_left / float(step.seconds))
			for i in 3:
				if not valves_done.has(i):
					marker = Vault.at(Vault.VALVES[i])
					break
		"gates":
			if flat_distance(pos, marker) < 12.0:
				Audio.sfx("chime")
				round_no += 1
				if round_no >= step.points.size():
					_advance()
				else:
					marker = pos_of({"pos": step.points[round_no]})
		"phantoms":
			var standing := 0
			for f in _foes:
				if is_instance_valid(f) and f.alive():
					standing += 1
					if f.state == "idle" and f.global_position.distance_to(pos) < 18.0:
						f.engage(world.player)
			for c in copies:
				if is_instance_valid(c) and c.alive() and c.state == "idle" and c.global_position.distance_to(pos) < 18.0:
					c.engage(world.player)
			if standing == 0:
				_advance()
		"lamps":
			_play_sequence(delta)
		"rings", "drones", "eye":
			if craft != null and (not is_instance_valid(craft) or craft.wrecked):
				fail("your craft was lost")
				return
			if craft == null:
				craft = world.player.vehicle
			if step.type == "rings":
				if world.player.vehicle != null and pos.distance_to(marker) < float(step.radius):
					Audio.sfx("chime")
					round_no += 1
					if round_no >= step.points.size():
						_advance()
					else:
						_next_ring()
			elif step.type == "drones":
				if world.sky_war.drones.is_empty():
					_advance()
				else:
					marker = world.sky_war.drones[0].node.position
			elif world.sky_war.eye().is_empty():
				_advance()
			else:
				marker = world.sky_war.eye().node.position
		"battle":
			_wage()
			if _enemies() == 0:
				_advance()
		"evacuate":
			_wage()
			_shepherd()
		"convoy":
			_drive_truck(delta)
		"race":
			_run_race(delta, pos)
		"carry":
			if cargo == null:
				cargo = world.player.vehicle
			if cargo != null:
				if not is_instance_valid(cargo) or cargo.wrecked or cargo.health < float(step.keep) * 100.0:
					fail("the load was ruined")
				elif world.player.vehicle == cargo and flat_distance(pos, marker) < float(step.radius):
					_advance()
		"memories":
			var sites := _sites()
			var reach := 34.0 if step.has("places") else 3.0
			var near := 1e9
			for i in sites.size():
				if heard.has(i):
					continue
				var d := flat_distance(pos, sites[i])
				if d < near:
					near = d
					marker = sites[i]
				if d < reach and not _busy:
					_listen(i)
		"boss":
			if boss == null or not is_instance_valid(boss) or not boss.alive():
				_advance()
			else:
				marker = boss.global_position
				if step.has("doubles") and _swaps < 2 and boss.health < boss.full * (0.66 - _swaps * 0.33):
					_swaps += 1
					_trade_places()
				if not _summoned and step.has("guards") and boss.health < boss.full * 0.5:
					_summoned = true
					Game.say("Security!")
					_send_guards(int(step.guards), step.faction)
		"sneak":
			_watch(delta)
			if pos.distance_to(marker) < float(step.radius):
				if not alarmed:
					Game.train("discernment", 6.0)
					Game.say("Nobody saw you.")
				_advance()
		"destroy":
			var spots: Array = Lattice.CORES if step.has("lattice") else Studio.CORES
			for i in 3:
				if _anchors().health[i] > 0.0:
					marker = room_at("lattice" if step.has("lattice") else "studio", spots[i])
					break
		"survive":
			var standing := 0
			for f in _foes:
				if is_instance_valid(f) and f.alive():
					standing += 1
			if pos.distance_to(marker) > 90.0:
				_far += delta
				if _far > 10.0:
					fail("the Temple was left undefended")
			elif standing == 0:
				if wave >= int(step.waves):
					_advance()
				else:
					_next_wave()

## Index of an unturned wheel within reach, or -1.
func valve_near(p: Vector3) -> int:
	if step.get("type") != "activate":
		return -1
	for i in 3:
		if not valves_done.has(i) and p.distance_to(Vault.at(Vault.VALVES[i])) < 2.6:
			return i
	return -1

func turn_valve(i: int) -> void:
	if valves_done.has(i):
		return
	valves_done.append(i)
	world.vault.turn(i)
	Audio.sfx("chime")
	if valves_done.size() >= 3:
		world.vault.drain()
		_advance()
	else:
		_send_guards(2, "serpents")

func _dismiss_escort() -> void:
	if escortee != null and is_instance_valid(escortee):
		escortee.queue_free()
	escortee = null

## Guards arrive at the door end of whichever room you are in.
func _send_guards(count: int, faction: String) -> void:
	var room := room_of(world.player.global_position)
	for i in count:
		var local := Vector3((i - (count - 1) * 0.5) * 7.0, 0.3, 17.0)
		var n: NPC = world.population.spawn_npc(room_at(room, local), "gang", faction)
		n.mission_tag = "mission"
		n.health = 40.0
		n.armed = i % 2 == 1
		n.weapon = "pistol"
		n.engage(world.player)
		_foes.append(n)

## Watchers see in front of them, not through walls or screens, and half as far if you crouch.
func seen_by(n: NPC) -> bool:
	var p: Player = world.player
	var to := p.global_position - n.global_position
	to.y = 0
	var d := to.length()
	if d > (6.5 if p.crouching else 13.0):
		return false
	if d > 2.0 and to.normalized().dot(-n.global_transform.basis.z) < 0.55:
		return false
	var at: Vector3 = world.aim_point(p)
	return world.cover_between(n.global_position + Vector3(0, 1.55, 0), at, p).distance_to(at) < 0.05

func _watch(delta: float) -> void:
	if alarmed:
		return
	var seen := false
	for f in _foes:
		if is_instance_valid(f) and f.alive():
			seen = seen or f.state == "fight" or seen_by(f)
	suspicion = clampf(suspicion + (delta / 1.1 if seen else -delta / 2.5), 0.0, 1.0)
	if suspicion >= 1.0:
		alarmed = true
		Audio.sfx("fail")
		Game.say("You have been seen. Reach the terminal anyway.")
		for f in _foes:
			if is_instance_valid(f) and f.alive():
				f.engage(world.player)
		_send_guards(2, "crown")

func _broken() -> int:
	return _anchors().health.filter(func(h): return h <= 0.0).size()

## Called for every bullet that strikes a transmitter.
func hit_core(i: int, amount: float) -> void:
	if step.get("type") != "destroy" or _busy:
		return
	if not _anchors().hit_core(i, amount):
		return
	Audio.sfx("chime")
	if _broken() >= 3:
		_advance()
	else:
		_send_guards(2, step.faction)

static func door_of(room: String) -> Vector3:
	match room:
		"studio": return Studio.DOOR
		"lab": return Lab.DOOR
		"archive": return Archive.door()
		"lattice": return Lattice.DOOR
	return Vault.HATCH

func _rename(n: NPC, text: String, col: Color) -> void:
	for c in n.get_children():
		if c is Label3D:
			c.free()
	n.name_tag(text, col)

## Failing below ground should not mean another trip to the mission giver.
func _remember_checkpoint() -> void:
	var m := mission(Game.mission_active)
	for i in mini(Game.mission_step, m.steps.size() - 1) + 1:
		if m.steps[i].type == "enter":
			Game.flags["retry"] = {"id": m.id, "step": i, "room": m.steps[i].get("room", "vault")}

func retry_info() -> Dictionary:
	var r: Dictionary = Game.flags.get("retry", {})
	if r.is_empty() or Game.mission_active != "" or Game.missions_done.has(r.id):
		return {}
	return r

func retry() -> bool:
	var r := retry_info()
	if r.is_empty():
		return false
	Game.mission_active = r.id
	Game.mission_step = int(r.step)
	redo_time = 0.0
	Game.say("Mission: %s (retry)" % mission(r.id).title)
	_enter_step()
	return true

static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ---- which one is real ----

func _shuffle_copies() -> void:
	for c in copies:
		if is_instance_valid(c):
			c.queue_free()
	copies.clear()
	var truth := randi() % Lab.COPIES.size()
	for i in Lab.COPIES.size():
		var n: NPC = world.population.spawn_npc(Lab.at(Lab.COPIES[i]), "civilian")
		n.kind = "story"
		n.state = "idle"
		n.mission_tag = "copy"
		n.fig.dress(step.look)
		_rename(n, step.who, Color(1.0, 0.8, 0.3))
		n.rotation.y = PI
		if i == truth:
			real_copy = n
			Lab.contact_shadow(n)
		else:
			n.make_phantom()
		copies.append(n)
	marker = null

func copy_near(p: Vector3) -> NPC:
	if step.get("type") != "discern":
		return null
	for c in copies:
		if is_instance_valid(c) and p.distance_to(c.global_position) < 2.6:
			return c
	return null

func reach_for(n: NPC) -> void:
	if n != real_copy:
		world.puff(n.global_position + Vector3(0, 1.2, 0))
		world.damage(world.player, 12.0, null)
		Audio.sfx("fail")
		Game.say("Your hand goes through. They have all moved.")
		_shuffle_copies()
		return
	round_no += 1
	Audio.sfx("chime")
	Game.train("discernment", 3.0)
	if round_no >= int(step.rounds):
		_advance()
	else:
		Game.say("Warm. Then the room folds, and there are four again.")
		_shuffle_copies()

# ---- the order of lamps ----

func _new_sequence() -> void:
	sequence.clear()
	for i in int(step.rounds[round_no]):
		var pick := randi() % Lab.LAMPS.size()
		while not sequence.is_empty() and pick == sequence[-1]:
			pick = randi() % Lab.LAMPS.size()
		sequence.append(pick)
	_replay()
	marker = Lab.at(Vector3(0, 0.2, -11))

func _replay() -> void:
	entered = 0
	_show_t = 0.8 + sequence.size() * 0.7

func _play_sequence(delta: float) -> void:
	if _show_t <= 0.0:
		return
	if flat_distance(world.player.global_position, marker) > 17.0:  # wait until you can see them
		_show_t = 0.8 + sequence.size() * 0.7
		return
	_show_t = maxf(0.0, _show_t - delta)
	var clock: float = 0.8 + sequence.size() * 0.7 - _show_t - 0.8
	var which := int(floor(clock / 0.7))
	for i in Lab.LAMPS.size():
		world.lab.light(i, clock >= 0.0 and which < sequence.size() and sequence[which] == i and fmod(clock, 0.7) < 0.5)

func showing() -> bool:
	return _show_t > 0.0

func lamp_near(p: Vector3) -> int:
	if step.get("type") != "lamps" or showing():
		return -1
	for i in Lab.LAMPS.size():
		if p.distance_to(Lab.at(Lab.LAMPS[i])) < 2.6:
			return i
	return -1

func touch_lamp(i: int) -> void:
	if step.get("type") != "lamps" or showing():
		return
	if sequence[entered] != i:
		Audio.sfx("fail")
		Game.say("That is not how it happened. Watch again.")
		_replay()
		return
	world.lab.light(i, true)
	get_tree().create_timer(0.35).timeout.connect(func(): if world.lab != null: world.lab.light(i, false))
	Audio.sfx("chime", -6.0)
	entered += 1
	if entered < sequence.size():
		return
	round_no += 1
	if round_no >= step.rounds.size():
		round_no = step.rounds.size() - 1
		_advance()
	else:
		Game.say("A little of it comes back.")
		_new_sequence()

# ---- the Tutor's doubles ----

func _make_doubles() -> void:
	for c in copies:
		if is_instance_valid(c):
			c.queue_free()
	copies.clear()
	for i in int(step.doubles):
		var x := (i - 1) * 11.0 + 5.5
		var n: NPC = world.population.spawn_npc(pos_of(step) + Vector3(x, 0.1, randf_range(-3.0, 3.0)), "gang", step.faction)
		n.mission_tag = "mission"
		n.fig.dress(step.look)
		_rename(n, step.name, Color(1.0, 0.4, 0.35))
		n.armed = true
		n.weapon = "smg"
		n.make_phantom()
		n.engage(world.player)
		copies.append(n)

## Hurt enough, it hides among fresh copies of itself.
func _trade_places() -> void:
	_make_doubles()
	var other: NPC = copies[randi() % copies.size()]
	var keep := boss.global_position
	boss.global_position = other.global_position
	other.global_position = keep
	Game.say("It divides again.")

# ---- the sky and the archive ----

## [x, height above the ground, z]
func _sky(at: Array) -> Vector3:
	return Vector3(at[0], maxf(MapData.height(at[0], at[2]), 0.0) + float(at[1]), at[2])

func _next_ring() -> void:
	marker = _sky(step.points[round_no])
	var from: Vector3 = world.player.global_position if round_no == 0 else _sky(step.points[round_no - 1])
	world.sky_war.show_ring(marker, from, float(step.radius) * 0.75)

func _repair() -> void:
	var v: Vehicle = world.player.vehicle
	if v != null:
		v.health = 100.0
		v.extinguish()

func _listen(i: int) -> void:
	if _busy or heard.has(i):
		return
	heard.append(i)
	var total := _sites().size()
	if not step.has("places"):
		if step.get("room", "archive") == "lattice":
			world.lattice.set_heard(i, true)
		else:
			world.archive.set_heard(i, true)
	_busy = true
	Audio.sfx("chime")
	Game.dialogue_requested.emit(step.stories[i], func():
		_busy = false
		if step.get("type") == "memories" and heard.size() >= total:
			Game.train("discernment", 8.0)
			_advance())

func _dismiss_guest() -> void:
	if guest != null and is_instance_valid(guest):
		guest.queue_free()
	guest = null

# ---- the war of the banners ----

func _fighter(at: Vector3, faction: String, i: int) -> void:
	var n: NPC = world.population.spawn_npc(at, "gang", faction)
	n.mission_tag = "mission"
	n.health = 110.0 if faction == "brotherhood" else 60.0
	n.armed = i % 3 != 2
	n.weapon = "pistol"
	n.damage = 5.0
	n.set_meta("reckless", faction != "brotherhood" and i == 0)  # will fire on bystanders
	fighters.append(n)

## Each side arrives from its own end of the street.
func _muster() -> void:
	var c := pos_of(step)
	var sides: Array = step.sides
	for k in sides.size():
		var a := TAU * k / sides.size() + 0.4
		for i in int(sides[k][1]):
			_fighter(c + Vector3(cos(a) * 14.0 + i * 1.4 - 2.0, 0.2, sin(a) * 14.0), sides[k][0], i)
	for i in int(step.get("allies", 0)):
		_fighter(c + Vector3(i * 1.8 - 3.0, 0.2, 3.0), "brotherhood", i)

func _enemies() -> int:
	return fighters.filter(func(f): return is_instance_valid(f) and f.alive() and f.faction != "brotherhood").size()

## Anyone without a target picks the nearest person from another banner.
func _wage() -> void:
	var p: Player = world.player
	for f in fighters:
		if not is_instance_valid(f) or not f.alive():
			continue
		if f.state == "fight" and f.target != null and is_instance_valid(f.target) and not (f.target is NPC and not f.target.alive()):
			continue
		var best: Node3D = null
		var bd := 45.0
		for o in fighters + (evacuees if f.get_meta("reckless", false) else []):
			if is_instance_valid(o) and o.alive() and o.faction != f.faction:
				var d: float = f.global_position.distance_to(o.global_position)
				if d < bd:
					bd = d
					best = o
		if f.faction != "brotherhood" and f.global_position.distance_to(p.global_position) < minf(bd, 25.0):
			best = p
		if best != null:
			f.engage(best)

func _gather(count: int) -> void:
	saved = 0
	lost = 0
	var c := pos_of(step)
	for i in count:
		var a := TAU * i / count + 1.1
		var n: NPC = world.population.spawn_npc(c + Vector3(cos(a) * 7.0, 0.2, sin(a) * 7.0), "civilian")
		n.state = "idle"
		n.mission_tag = "evacuee"
		n.health = 45.0
		n.pose = "crouch"
		_rename(n, "Bystander", Color(0.9, 0.95, 1.0))
		evacuees.append(n)

func evacuee_near(p: Vector3) -> NPC:
	if step.get("type") != "evacuate":
		return null
	for n in evacuees:
		if is_instance_valid(n) and n.alive() and not n.has_meta("sent") and p.distance_to(n.global_position) < 2.8:
			return n
	return null

func send_to_safety(n: NPC) -> void:
	n.set_meta("sent", true)
	n.pose = ""
	n.speed = 5.0
	n.health += 20.0  # keeping low and moving
	n.loop = [pos_of({"pos": step.safe})]
	n.loop_i = 0
	n.state = "walk"
	Audio.sfx("chime", -8.0)

func _shepherd() -> void:
	var refuge := pos_of({"pos": step.safe})
	for n in evacuees.duplicate():
		if not is_instance_valid(n) or not n.alive():
			lost += 1
			evacuees.erase(n)
		elif n.has_meta("sent"):
			if flat_distance(n.global_position, refuge) < 6.0:
				saved += 1
				evacuees.erase(n)
				n.queue_free()
			elif n.state != "walk":
				n.state = "walk"
	if lost > int(step.lose):
		fail("too many bystanders were hurt")
		return
	var waiting: Array = evacuees.filter(func(n): return not n.has_meta("sent"))
	marker = waiting[0].global_position if not waiting.is_empty() else refuge
	if evacuees.is_empty():
		Game.flags["civilians_saved"] = int(Game.flags.get("civilians_saved", 0)) + saved
		Game.train("reputation", saved * 1.5)
		_advance()

func _route_point(i: int) -> Vector3:
	return pos_of({"pos": step.route[i]})

func _route_length() -> float:
	var total := 0.0
	for i in step.route.size() - 1:
		total += flat_distance(_route_point(i), _route_point(i + 1))
	return total

func _load_truck() -> void:
	travelled = 0.0
	_ambushes = 0
	var from := _route_point(0)
	var dir := _route_point(1) - from
	truck = world.population.spawn_vehicle(step.vehicle, from, atan2(-dir.x, -dir.z), Color(0.85, 0.8, 0.6))
	truck.driver = "convoy"
	truck.ambient = false
	truck.health = float(step.health)
	truck.set_meta("mission", true)
	truck.set_meta("full", float(step.health))
	marker = from

## The truck follows its route by itself, and waits for its escort.
func _drive_truck(delta: float) -> void:
	if truck == null or not is_instance_valid(truck) or truck.wrecked:
		fail("the food truck was destroyed")
		return
	marker = truck.global_position
	var near := flat_distance(world.player.global_position, truck.global_position) < 40.0
	# gunmen standing in the road stop it where it is
	var blocked: bool = _foes.any(func(f): return is_instance_valid(f) and f.alive() and flat_distance(f.global_position, truck.global_position) < 30.0)
	truck.speed = 7.0 if near and not blocked else 0.0
	travelled += truck.speed * delta
	var total := _route_length()
	var left := travelled
	for i in step.route.size() - 1:
		var a := _route_point(i)
		var b := _route_point(i + 1)
		var len := flat_distance(a, b)
		if left <= len:
			var at := a.lerp(b, left / len)
			at.y = maxf(MapData.height(at.x, at.z), 0.0) + 0.05
			truck.global_position = at
			truck.rotation.y = lerp_angle(truck.rotation.y, atan2(-(b.x - a.x), -(b.z - a.z)), minf(1.0, delta * 4.0))
			break
		left -= len
	if _ambushes < step.ambushes.size() and travelled >= total * float(step.ambushes[_ambushes].at):
		var trap: Dictionary = step.ambushes[_ambushes]
		_ambushes += 1
		var ahead := -truck.global_transform.basis.z
		for i in int(trap.count):
			var side := truck.global_transform.basis.x * (11.0 if i % 2 == 0 else -11.0)
			var n: NPC = world.population.spawn_npc(truck.global_position + ahead * (14.0 + i * 3.0) + side + Vector3(0, 0.3, 0), "gang", trap.faction)
			n.mission_tag = "mission"
			n.health = 40.0
			n.armed = true
			n.weapon = "pistol"
			n.damage = 7.0
			n.engage(truck)
			_foes.append(n)
		Game.say("Ambush!")
	for f in _foes:
		if is_instance_valid(f) and f.alive() and (f.state != "fight" or f.target == null):
			f.engage(truck)
	if travelled >= total:
		Game.say("The bread arrived.")
		_advance()

## Where the memories wait: places in the world, or seats inside a room.
func _sites() -> Array:
	if step.has("places"):
		return step.places.map(func(id): return pos_of({"at": id}))
	var lattice: bool = step.get("room", "archive") == "lattice"
	var local: Array = Lattice.THRONES if lattice else Archive.PILLARS
	return local.map(func(p): return room_at("lattice" if lattice else "archive", p))

func _anchors() -> Node3D:
	return world.lattice if step.has("lattice") else world.studio

## Once the story is told you may sit with the last question again.
func can_reconsider() -> bool:
	return Game.mission_active == "" and Game.missions_done.has("m49")

func reconsider() -> void:
	Game.missions_done.erase("m49")
	Game.say("Sit with it again. Find Sir Jacob at the Temple.")

# ---- races ----

func _line_up() -> void:
	round_no = 0
	rival_run = -2.0  # a breath before they pull away
	var from: Vector3 = world.player.global_position
	var first := pos_of({"pos": step.points[0]})
	var dir := first - from
	var at := from + Vector3(-dir.z, 0, dir.x).normalized() * 3.5
	rival = world.population.spawn_vehicle(step.rival, at, atan2(-dir.x, -dir.z), Color(0.7, 0.1, 0.1))
	rival.driver = "convoy"
	rival.ambient = false
	rival.set_rider(true)
	rival.set_meta("mission", true)
	rival.set_meta("from", at)
	marker = first

func _run_race(delta: float, pos: Vector3) -> void:
	if world.player.vehicle != null and flat_distance(pos, marker) < 13.0:
		Audio.sfx("chime")
		round_no += 1
		if round_no >= step.points.size():
			Game.say("You win.")
			_advance()
			return
		marker = pos_of({"pos": step.points[round_no]})
	if rival == null or not is_instance_valid(rival):
		return
	rival_run += delta
	if rival_run <= 0.0:
		return
	var left := rival_run * float(step.speed)
	var a: Vector3 = rival.get_meta("from")
	for i in step.points.size():
		var b := pos_of({"pos": step.points[i]})
		var leg := flat_distance(a, b)
		if left <= leg:
			var at := a.lerp(b, left / maxf(leg, 0.01))
			at.y = maxf(MapData.height(at.x, at.z), 0.0) + 0.05
			rival.global_position = at
			rival.rotation.y = lerp_angle(rival.rotation.y, atan2(-(b.x - a.x), -(b.z - a.z)), minf(1.0, delta * 5.0))
			rival.speed = float(step.speed)
			return
		left -= leg
		a = b
	fail("the rival finished first")

# ---- trying again ----

## What you were carrying when the job began, so that a retry is not made harder by failing.
func _keep_loadout() -> void:
	Game.flags["loadout"] = {"weapons": Game.weapons.duplicate(), "ammo": Game.ammo.duplicate(), "weapon": Game.weapon}

func _restore_loadout() -> void:
	var kit: Dictionary = Game.flags.get("loadout", {})
	if kit.is_empty():
		return
	for id in kit.weapons:
		if not Game.weapons.has(id):
			Game.weapons.append(id)
	for id in kit.ammo:
		Game.ammo[id] = maxi(Game.rounds(id), int(kit.ammo[id]))
	Game.weapon = clampi(int(kit.weapon), 0, Game.weapons.size() - 1)

## The last failed mission, if it can be taken up again.
func redo_id() -> String:
	var id: String = Game.flags.get("redo", "")
	if id == "" or Game.mission_active != "" or Game.missions_done.has(id) or mission(id).is_empty():
		return ""
	return id

## Where to stand so that the job can begin at once: beside the first place it names.
func _anchor(m: Dictionary, from: int) -> Vector3:
	for i in range(from, m.steps.size()):
		var s: Dictionary = m.steps[i]
		if s.type in ["talk", "give"]:
			continue
		var at := Vector3.INF
		if s.has("pos") or s.has("at"):
			at = pos_of(s)
		elif s.has("route"):
			at = pos_of({"pos": s.route[0]})
		if at == Vector3.INF:
			break
		# not on top of the enemy, nor so near a followed car that it sees you
		var back: float = {"tail": 22.0, "defeat": 14.0, "survive": 4.0, "battle": 30.0, "boss": 18.0, "evacuate": 26.0,
			"enter_vehicle": 0.0, "convoy": 6.0}.get(s.type, 8.0)
		if s.type == "goto":  # just outside, so that arriving is still your own move
			back = float(s.radius) + 4.0
		var z := at.z + back
		return Vector3(at.x, maxf(MapData.height(at.x, z), 0.0) + 0.4, z)
	var p: Vector2 = MapData.place(m.start).pos + Vector2(3.0, 3.0)
	return Vector3(p.x, maxf(MapData.height(p.x, p.y), 0.0) + 0.4, p.y)

## Back to the job in one step: healed, re-armed, on the spot, without the opening talk.
func quick_retry() -> bool:
	var id := redo_id()
	if id == "":
		return false
	var m := mission(id)
	redo_time = 0.0
	Game.health = Game.max_health()
	world.wanted.reset()
	if world.player.vehicle != null:
		world.exit_vehicle()
	_restore_loadout()
	var inside := retry_info()
	if not inside.is_empty() and inside.id == id:  # an interior: start again just inside its door
		world.leave_room(door_of(inside.get("room", "vault")) + Vector3(0, 0, 2))
		return retry()
	var first := 0
	while first < m.steps.size() - 1 and m.steps[first].type == "talk":
		first += 1
	world.leave_room(_anchor(m, first))
	Game.mission_active = id
	Game.mission_step = first
	Game.say("Mission: %s (retry)" % m.title)
	_enter_step()
	return true
