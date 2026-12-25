class_name Activities
extends Node
## Repeatable side work: street race, taxi fares, deliveries, fishing.

var world: Node
var kind := ""
var marker = null
var time_left := 0.0
var points: Array = []
var index := 0
var pay := 0
var fish_t := -1.0

const RACE := [Vector2(-1056, 3264), Vector2(-864, 3264), Vector2(-864, 2976), Vector2(-1248, 2976), Vector2(-1248, 3224), Vector2(-1232, 3264)]

func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.3, p.y)

func start_race() -> bool:
	if kind != "" or not world.player.in_vehicle() or not Game.pay(50):
		return false
	kind = "race"
	points = RACE.duplicate()
	index = 0
	time_left = 75.0
	pay = 250
	marker = _v(points[0])
	Game.say("Grove Loop: six gates, 75 seconds.")
	return true

static func random_street(from: Vector2, rmin: float, rmax: float) -> Vector2:
	for i in 40:
		var a := randf() * TAU
		var p := from + Vector2(cos(a), sin(a)) * randf_range(rmin, rmax)
		p = Vector2(roundf(p.x / 96.0) * 96.0, roundf(p.y / 96.0) * 96.0) + Vector2(randf_range(20, 70), 3.0)
		if not MapData.district_at(p.x, p.y).is_empty():
			return p
	return MapData.place("taxi").pos

func start_job(job: String) -> bool:
	if kind != "" or not world.player.in_vehicle():
		return false
	kind = job
	var here := Vector2(world.player.global_position.x, world.player.global_position.z)
	var a := random_street(here, 100, 300)
	var b := random_street(a, 200, 500)
	points = [a, b]
	index = 0
	time_left = 40.0 + here.distance_to(a) / 10.0 + a.distance_to(b) / 10.0
	pay = 30 + int(a.distance_to(b) * 0.25)
	marker = _v(a)
	Game.say("Fare waiting. Pick them up, then deliver." if job == "taxi" else "Parcel run: collect, then deliver.")
	return true

func start_fishing() -> bool:
	if kind != "":
		return false
	kind = "fishing"
	fish_t = randf_range(3.0, 7.0)
	marker = null
	Game.say("Line cast. Press Interact when something bites.")
	return true

func strike() -> void:
	if fish_t <= 0.0 and fish_t > -1.5:
		var catch_names := ["Nile perch", "silver mullet", "lake carp", "a boot"]
		var i := randi() % catch_names.size()
		var value: int = [45, 25, 35, 1][i]
		Game.money += value
		Audio.sfx("pickup")
		Game.say("Caught %s: $%d" % [catch_names[i], value])
	else:
		Game.say("Too early. The water keeps its secret.")
	stop()

func stop() -> void:
	kind = ""
	marker = null

func objective() -> String:
	match kind:
		"race": return "RACE gate %d/%d  %ds" % [index + 1, points.size(), int(time_left)]
		"taxi": return "%s  %ds" % ["Pick up your fare" if index == 0 else "Drop off the fare ($%d)" % pay, int(time_left)]
		"delivery": return "%s  %ds" % ["Collect the parcel" if index == 0 else "Deliver the parcel ($%d)" % pay, int(time_left)]
		"fishing": return "Fishing... " + ("A BITE! Press Interact." if fish_t <= 0.0 else "waiting")
	return ""

func tick(delta: float) -> void:
	if kind == "":
		return
	if kind == "fishing":
		var before := fish_t
		fish_t -= delta
		if before > 0.0 and fish_t <= 0.0:
			Audio.sfx("chime")
		if fish_t < -1.5:
			Game.say("It got away.")
			stop()
		return
	time_left -= delta
	if time_left <= 0.0:
		Game.say("Out of time.")
		Audio.sfx("fail")
		stop()
		return
	var p: Vector3 = world.player.global_position
	if Vector2(p.x - marker.x, p.z - marker.z).length() < (12.0 if kind == "race" else 8.0):
		var slow: bool = world.player.vehicle == null or absf(world.player.vehicle.speed) < 4.0
		if kind != "race" and not (slow and world.player.in_vehicle()):
			return
		index += 1
		Audio.sfx("pickup")
		if index >= points.size():
			Game.money += pay
			Game.train("driving", 3.0)
			Game.train("reputation", 2.0)
			Audio.sfx("pass")
			Game.say("%s complete: +$%d" % [kind.capitalize(), pay])
			stop()
		else:
			marker = _v(points[index])
