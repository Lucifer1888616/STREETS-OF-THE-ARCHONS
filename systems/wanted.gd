class_name Wanted
extends Node
## Fictional arcade pursuit system with six VIGIL levels.

const NAMES := ["", "Local attention", "Active pursuit", "Metropolitan response", "Special security units",
	"Federal containment", "Saturnian intervention"]
const THRESHOLDS := [0.0, 0.5, 1.5, 3.0, 5.0, 7.5, 10.0]
const SEARCH_RADIUS := 90.0
const ESCAPE_TIME := 14.0

var world: Node
var heat := 0.0
var level := 0
var last_seen := Vector3.ZERO
var unseen := 0.0
var units: Array = []
var cruisers: Array = []
var _t := 0.0
var _bust := 0.0

func reset() -> void:
	heat = 0.0
	level = 0
	unseen = 0.0
	_bust = 0.0
	_stand_down()

func _stand_down() -> void:
	for u in units:
		if is_instance_valid(u):
			u.queue_free()
	for c in cruisers:
		if is_instance_valid(c) and c.driver != "player":
			c.chase = null
			c.driver = ""
			c.ambient = true
	units.clear()
	cruisers.clear()

static func level_for(h: float) -> int:
	var l := 0
	for i in range(1, THRESHOLDS.size()):
		if h >= THRESHOLDS[i]:
			l = i
	return l

## A crime only counts if a witness or officer can perceive it (gunfire and assaults on police always do).
func report(pos: Vector3, weight: float, witnessed: bool) -> void:
	if not witnessed:
		return
	heat = minf(12.0, heat + weight)
	last_seen = pos
	unseen = 0.0
	var l := level_for(heat)
	if l > level:
		level = l
		Game.say("VIGIL: %s" % NAMES[level])

func bribe() -> void:
	level = maxi(0, level - 1)
	heat = THRESHOLDS[level]
	unseen = 0.0
	if level == 0:
		clear()
	else:
		Game.say("A palm is greased. VIGIL: %s" % NAMES[level])

func clear() -> void:
	reset()
	Game.say("The watch has lost you.")

func tick(delta: float) -> void:
	if level == 0:
		heat = maxf(0.0, heat - delta * 0.02)
		return
	var player: Node3D = world.player
	var ppos := player.global_position
	units = units.filter(func(u): return is_instance_valid(u) and u.alive())
	cruisers = cruisers.filter(func(c): return is_instance_valid(c) and not c.wrecked)
	var seen := false
	var close := 0
	var observers: Array = units.duplicate()
	observers.append_array(cruisers)
	for u in observers:
		var d: float = u.global_position.distance_to(ppos)
		if d < (18.0 if player.crouching else 40.0) and world.clear_line(u.global_position + Vector3(0, 1.5, 0), ppos + Vector3(0, 1.2, 0)):
			seen = true
			if d < 2.2 and u is NPC:
				close += 1
	if seen:
		unseen = 0.0
		last_seen = ppos
	else:
		unseen += delta
	# escape: leave the search circle, or stay hidden long enough
	var outside := ppos.distance_to(last_seen) > SEARCH_RADIUS
	if unseen > ESCAPE_TIME * (0.6 if outside else 1.6) + level * 2.0:
		level -= 1
		heat = THRESHOLDS[level]
		unseen = 0.0
		if level == 0:
			clear()
			return
	# arrest when surrounded and on foot
	if close > 0 and not player.in_vehicle() and level <= 3 and Vector2(player.velocity.x, player.velocity.z).length() < 1.0:
		_bust += delta
		if _bust > 1.8:
			world.busted()
			return
	else:
		_bust = maxf(0.0, _bust - delta)
	_t -= delta
	if _t <= 0.0:
		_t = 2.0
		_reinforce(ppos, seen)

func _reinforce(ppos: Vector3, seen: bool) -> void:
	var goal := [0, 2, 3, 4, 5, 6, 8]
	if units.size() < goal[level]:
		var a := randf() * TAU
		var p := ppos + Vector3(cos(a) * 34.0, 0, sin(a) * 34.0)
		p.y = MapData.height(p.x, p.z) + 0.3
		var u: NPC = world.population.spawn_npc(p, "police")
		u.mission_tag = "wanted"
		u.armed = level >= 2
		u.weapon = "smg" if level >= 4 else "pistol"
		u.health = 50.0 + level * 18.0
		u.damage = 3.0 + level * 1.5
		if level >= 4:
			u.name_tag("Containment" if level == 5 else ("Saturnian" if level == 6 else "Special Unit"), Color(0.7, 0.6, 1.0))
		u.engage(world.player)
		units.append(u)
	var cars_goal := [0, 0, 1, 2, 2, 3, 3]
	if cruisers.size() < cars_goal[level] and not MapData.district_at(ppos.x, ppos.z).is_empty():
		var b := Vector2(roundf(ppos.x / MapData.BLOCK), roundf(ppos.z / MapData.BLOCK)) * MapData.BLOCK
		var side := Vector2(1, 0) if randf() < 0.5 else Vector2(-1, 0)
		var id := "vigil_patrol" if level < 4 else ("vigil_interceptor" if level < 5 else "containment_transport")
		var c: Vehicle = world.population.spawn_vehicle(id, Vector3(b.x + side.x * 80.0, 0.3, b.y + 3.2), side.x * PI * 0.5, Color(0.9, 0.92, 0.95) if level < 4 else Color(0.08, 0.08, 0.12))
		c.driver = "ai"
		c.chase = world.player
		c.set_rider(true)
		cruisers.append(c)
	for u in units:
		if u.state != "fight":
			u.engage(world.player)
		if not seen and u.global_position.distance_to(last_seen) > 12.0:
			u.target = world.search_marker(last_seen)
		else:
			u.target = world.player
