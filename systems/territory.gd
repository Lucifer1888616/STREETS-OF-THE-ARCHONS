class_name Territory
extends Node
## Turf capture, defence, counter-attacks and diplomacy.

var world: Node
var active := ""          # district being contested
var mode := ""            # "capture" or "defend"
var wave := 0
var enemies: Array = []
var _pos := Vector3.ZERO
var _timer := 0.0
var counter_in := 420.0

func banner_pos(id: String) -> Vector3:
	var r: Rect2 = MapData.district(id).rect
	var c := r.get_center()
	c = Vector2(floorf(c.x / MapData.BLOCK), floorf(c.y / MapData.BLOCK)) * MapData.BLOCK
	return Vector3(c.x + 9.0, 0.1, c.y + 9.0)

func start(id: String, kind := "capture") -> bool:
	if active != "" or not Game.territories.has(id):
		return false
	var owner: String = Game.territories[id].owner
	if kind == "capture" and owner == "brotherhood":
		return false
	active = id
	mode = kind
	wave = 0
	_pos = banner_pos(id)
	_next_wave()
	Game.say(("Contest for %s begins. Hold the corner." if kind == "capture" else "%s is under attack. Defend it.") % MapData.district(id).name)
	return true

func _enemy_faction() -> String:
	if mode == "capture":
		return Game.territories[active].owner
	return "serpents"

func _next_wave() -> void:
	wave += 1
	var f := _enemy_faction()
	for i in 2 + wave:
		var a := randf() * TAU
		var p := _pos + Vector3(cos(a) * 18.0, 0.3, sin(a) * 18.0)
		var n: NPC = world.population.spawn_npc(p, "gang", f)
		n.mission_tag = "war"
		n.health = 40.0 + wave * 8.0
		n.armed = wave >= 3 and i == 0
		n.engage(world.player)
		enemies.append(n)

func can_parley(f: String) -> bool:
	return Game.stats.charisma + Game.stats.discernment * 0.6 + Game.relations.get(f, 0.0) * 0.3 >= 8.0

## Nonlethal resolution: pay for the neighbourhood and talk the crew down.
func parley() -> bool:
	if active == "":
		return false
	var f := _enemy_faction()
	var cost := 150 + wave * 50
	if not can_parley(f):
		Game.say("They will not hear you yet. (Charisma and discernment help.)")
		return false
	if not Game.pay(cost):
		return false
	Game.relations[f] = clampf(Game.relations.get(f, 0.0) + 12.0, -100, 100)
	Game.train("charisma", 6.0)
	Game.train("discernment", 4.0)
	Game.say("You put $%d into the block and ask them to go home. They do." % cost)
	_finish(true)
	return true

func abort(reason := "") -> void:
	if active == "":
		return
	if reason != "":
		Game.say(reason)
	_finish(false)

func _finish(won: bool) -> void:
	for n in enemies:
		if is_instance_valid(n):
			n.mission_tag = ""
			if n.alive():
				n.queue_free()
	enemies.clear()
	var id := active
	var was := mode
	active = ""
	if won:
		Audio.sfx("pass")
		if was == "capture":
			Game.set_turf(id, "brotherhood")
			Game.train("reputation", 10.0)
		Game.say("%s stands with the Brotherhood." % MapData.district(id).name)
		world.missions.on_event("captured", id)
	elif was == "defend":
		Game.set_turf(id, "serpents")

func tick(delta: float) -> void:
	if active == "":
		counter_in -= delta
		if counter_in <= 0.0:
			counter_in = randf_range(360.0, 600.0)
			_counter_attack()
		return
	var away: float = world.player.global_position.distance_to(_pos)
	if away > 90.0:
		_timer += delta
		if _timer > 12.0:
			abort("You left the fight.")
		return
	_timer = 0.0
	var standing := 0
	for n in enemies:
		if is_instance_valid(n) and n.alive():
			standing += 1
	if standing == 0:
		if wave >= (3 if mode == "capture" else 2):
			_finish(true)
		else:
			_next_wave()

func _counter_attack() -> void:
	var held := []
	for id in Game.territories:
		if Game.territories[id].owner == "brotherhood" and id != "temple_heights":
			held.append(id)
	if held.is_empty() or Game.mission_active != "" or Game.relations.get("serpents", 0.0) > 10.0:
		return
	var id: String = held[randi() % held.size()]
	start(id, "defend")
