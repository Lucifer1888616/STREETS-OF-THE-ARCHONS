class_name Missions
extends Node
## Data-driven mission runner (data/missions.json).

var world: Node
var step: Dictionary = {}
var marker = null         # Vector3 or null
var _items: Array = []
var _foes: Array = []
var _busy := false

func mission(id: String) -> Dictionary:
	for m in Game.missions:
		if m.id == id:
			return m
	return {}

func next_available() -> Dictionary:
	for m in Game.missions:
		if not Game.missions_done.has(m.id):
			return m
	return {}

func pos_of(s: Dictionary) -> Vector3:
	var p := Vector2.ZERO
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
	Game.say("Mission: %s" % m.title)
	_enter_step()
	return true

func objective() -> String:
	if Game.mission_active == "":
		var n := next_available()
		return "" if n.is_empty() else "Next: %s (%s)" % [n.title, MapData.place(n.start).name]
	return step.get("text", "")

func _clear_step() -> void:
	for i in _items:
		if is_instance_valid(i):
			i.queue_free()
	_items.clear()
	for f in _foes:
		if is_instance_valid(f):
			f.mission_tag = ""
	_foes.clear()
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
	match step.type:
		"talk":
			_busy = true
			Game.dialogue_requested.emit(step.lines, _advance)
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
			marker = pos_of(step)
			var crate := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.9, 0.7, 0.9)
			box.material = Mats.flat(Color(0.7, 0.5, 0.2), 0.3)
			crate.mesh = box
			world.add_child(crate)
			crate.global_position = marker + Vector3(0, 0.3, 0)
			_items.append(crate)
		"defeat":
			marker = pos_of(step)
			_spawn_foes()
		"capture":
			marker = pos_of(step)
		_:
			push_error("Unknown mission step " + step.type)

func _spawn_foes() -> void:
	for i in int(step.count):
		var n: NPC = world.population.spawn_npc(pos_of(step) + Vector3(i * 2.5 - 1.0, 0, 2.0), "gang", step.faction)
		n.mission_tag = "mission"
		n.state = "idle"
		n.armed = false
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
	Game.missions_done.append(m.id)
	Game.mission_active = ""
	step = {}
	Game.money += int(m.reward)
	Game.train("reputation", 5.0)
	Audio.sfx("pass")
	Game.say("MISSION COMPLETE: %s  +$%d" % [m.title, int(m.reward)])
	world.hud.banner("MISSION PASSED", "%s    +$%d    RESPECT +" % [m.title, int(m.reward)], Color(0.98, 0.8, 0.3))
	Game.story_event.emit(m.id)
	if next_available().is_empty():
		Game.say("Chapter I complete. The later chapters are not built yet; the city stays open.")

func fail(reason: String) -> void:
	if Game.mission_active == "":
		return
	_clear_step()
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

func tick(_delta: float) -> void:
	if Game.mission_active == "" or _busy:
		return
	var p: Player = world.player
	var pos := p.global_position
	var flat := Vector2(pos.x, pos.z)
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
					if f.state == "idle" and f.global_position.distance_to(pos) < 4.0 and p.lock == f:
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
