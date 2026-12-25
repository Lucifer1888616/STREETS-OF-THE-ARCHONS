class_name Population
extends Node3D
## Keeps the streets alive around the player: pedestrians, gangs, traffic, parked vehicles.

var world: Node
var peds: Array = []
var cars: Array = []
var _t := 0.0
var max_peds := 22
var max_traffic := 10
var max_parked := 8



## Factory colours of the period: silvers, deep blues and reds, beiges.
const PAINTS := ["b9bec6", "e4e2da", "17181c", "5a1b1f", "1c2f52", "2e4a3b", "8a7f66", "6d7783", "9c2b22", "284a6e", "4c3a2a", "c2a35a", "5d5f66", "31384a"]
const CIVIL_CARS := ["amenti_civic", "harbor_saloon", "ibis_compact", "delta_wagon", "ferryman_cab", "sunday_deacon",
	"redwater_brute", "coast_spider", "ashland_pickup", "harbor_van", "amenti_transit", "ankh_650", "sun_coast_drifter"]
const CHATTER := {
	"civilian": ["Bus is late again.", "You see the lights over the harbor?", "Rent went up. Again.", "My cousin swears the moon hummed."],
	"vendor": ["Hot lotus bread! Two for one.", "Cold drinks, honest prices."],
	"pilgrim": ["May your hands stay open.", "I walked from Copper Hills to sit here."],
	"musician": ["Request a song. No promises.", "Seven notes, one for each arm."],
	"worker": ["They want the pipes laid deeper. Nobody says why."],
	"tourist": ["Is that the famous temple?"],
	"alien": ["Your weather is... acceptable.", "Forgive me. I am practising small talk."],
	"police": ["Move along.", "Report irregularities to VIGIL."],
}

static func vehicle_spec(id: String) -> Dictionary:
	for v in Game.vehicles:
		if v.id == id:
			return v
	return Game.vehicles[0]

func _pick(a: Array):
	return a[randi() % a.size()]

func spawn_vehicle(id: String, pos: Vector3, yaw: float, col = null) -> Vehicle:
	var v := Vehicle.new()
	if col == null:
		col = Color(PAINTS[randi() % PAINTS.size()])
	v.setup(world, vehicle_spec(id), col)
	add_child(v)
	v.global_position = pos
	v.rotation.y = yaw
	cars.append(v)
	return v

func spawn_npc(pos: Vector3, kind: String, faction := "") -> NPC:
	var n := NPC.new()
	var look := Looks.make(kind, faction)
	n.setup(world, look, kind, faction)
	add_child(n)
	n.global_position = pos
	if kind == "gang":
		n.health = 55.0 if faction != "brotherhood" else 80.0
		n.armed = randf() < 0.2
		n.damage = 6.0
		n.weapon = ["pistol", "pistol", "pistol", "smg", "shotgun"][randi() % 5]
		n.name_tag(Game.factions[faction].name.split(" ")[-1], Color(Game.factions[faction].color).lightened(0.3))
	n.lines = CHATTER.get(kind, CHATTER.civilian)
	n.knocked_out.connect(world.pickups.on_knockout)
	peds.append(n)
	return n

## Sidewalk loop around one city block.
static func block_loop(o: Vector2) -> Array:
	var i0 := MapData.ROAD_W * 0.5 + 1.6
	var i1 := MapData.BLOCK - i0
	var pts := []
	for c in [Vector2(i0, i0), Vector2(i1, i0), Vector2(i1, i1), Vector2(i0, i1)]:
		pts.append(Vector3(o.x + c.x, 0.1, o.y + c.y))
	return pts

func _random_block(centre: Vector3, rmin: float, rmax: float) -> Variant:
	for i in 8:
		var a := randf() * TAU
		var p := Vector2(centre.x, centre.z) + Vector2(cos(a), sin(a)) * randf_range(rmin, rmax)
		var o := Vector2(floorf(p.x / MapData.BLOCK), floorf(p.y / MapData.BLOCK)) * MapData.BLOCK
		var d := MapData.district_at(o.x + 48, o.y + 48)
		if not d.is_empty():
			return [o, d]
	return null

func tick(delta: float, focus: Vector3) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	peds = peds.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
	cars = cars.filter(func(v): return is_instance_valid(v) and not v.is_queued_for_deletion())
	for n in peds:
		if n.mission_tag == "" and n.kind not in ["ally", "story"] and n.global_position.distance_to(focus) > 130.0:
			n.queue_free()
	for v in cars:
		if v.ambient and v.driver != "player" and v.global_position.distance_to(focus) > 190.0:
			v.queue_free()
	var night := Game.clock < 5.5 or Game.clock > 23.0
	var want := int(max_peds * (0.45 if night else (0.6 if Game.weather == "rain" else 1.0)))
	var ambient := 0
	var traffic := 0
	var parked := 0
	for n in peds:
		if n.mission_tag == "" and n.kind not in ["ally", "story"]:
			ambient += 1
	for v in cars:
		if v.ambient:
			if v.driver == "ai":
				traffic += 1
			elif v.driver == "":
				parked += 1
	if ambient < want:
		_spawn_ped(focus)
	if traffic < int(max_traffic * (0.4 if night else 1.0)):
		_spawn_traffic(focus)
	if parked < max_parked:
		_spawn_parked(focus)
	_airfield(focus)
	_depot(focus, Vector2(-856, 2783), "mercy_ambulance", Color(0.93, 0.93, 0.9))
	_depot(focus, Vector2(-652, 2790), "vigil_patrol", Color(0.09, 0.1, 0.14))

## An emergency vehicle stands ready at its post.
func _depot(focus: Vector3, at: Vector2, id: String, col: Color) -> void:
	if max_parked == 0 or Vector2(focus.x, focus.z).distance_to(at) > 120.0:
		return
	for v in cars:
		if v.spec.id == id and Vector2(v.global_position.x, v.global_position.z).distance_to(at) < 30.0:
			return
	spawn_vehicle(id, Vector3(at.x, 0.2, at.y), PI * 0.5, col).ambient = true

var _ambush_t := 45.0

## Crews the player has crossed come looking, guns out of the window.
func ambush_check(delta: float, focus: Vector3) -> void:
	_ambush_t -= delta
	if _ambush_t > 0.0:
		return
	_ambush_t = randf_range(40.0, 80.0)
	var d := MapData.district_at(focus.x, focus.z)
	if d.is_empty() or Game.mission_active != "" or max_traffic == 0:
		return
	var owner: String = Game.territories.get(d.id, {}).get("owner", "")
	if owner in ["", "brotherhood"] or Game.relations.get(owner, 0.0) > -55.0:
		return
	spawn_gunners(owner, focus)

func spawn_gunners(faction: String, focus: Vector3) -> Vehicle:
	var line := roundf(focus.z / 96.0) * 96.0
	var dir := Vector2(1, 0)
	var start := Vector2(focus.x - 60.0, line) + lane_offset(dir)
	if MapData.district_at(start.x, start.y + 8.0).is_empty():
		return null
	var v := spawn_vehicle(Game.factions[faction].vehicles[0], Vector3(start.x, 0.3, start.y), -PI * 0.5, Color(Game.factions[faction].color))
	v.driver = "ai"
	v.ai_dir = dir
	v.ai_next = Vector2((floorf(start.x / 96.0) + 1.0) * 96.0, line)
	v.gunner = faction
	v.speed = 9.0
	v.ambient = true
	v.set_rider(true)
	Game.say("A %s car is slowing down..." % Game.factions[faction].name.split(" ")[-1])
	return v

## One training plane waits at the airstrip.
func _airfield(focus: Vector3) -> void:
	var p: Vector2 = MapData.place("airstrip").pos
	if Vector2(focus.x, focus.z).distance_to(p) > 130.0:
		return
	for v in cars:
		if v.cls() == "plane":
			return
	spawn_vehicle("falcon_trainer", Vector3(p.x, 0.3, p.y), 0.0, Color(0.92, 0.9, 0.82)).ambient = true

func _spawn_ped(focus: Vector3) -> void:
	var b = _random_block(focus, 30.0, 100.0)
	if b == null:
		return
	var d: Dictionary = b[1]
	var loop := block_loop(b[0])
	var start := randi() % 4
	var pos: Vector3 = loop[start].lerp(loop[(start + 1) % 4], randf())
	var owner: String = Game.territories.get(d.id, {}).get("owner", "")
	var n: NPC
	if owner != "" and randf() < 0.28:
		n = spawn_npc(pos, "gang", owner)
		n.speed = 1.1
		if owner != "brotherhood" and Game.relations.get(owner, 0.0) < -60.0:
			n.armed = randf() < 0.5
	else:
		var roll := randf()
		var kind := "civilian"
		if d.style == "temple" and roll < 0.45:
			kind = "pilgrim"
		elif d.style in ["industrial", "harbor", "ash", "iron"] and roll < 0.55:
			kind = "worker"
		elif d.style in ["coast", "violet"] and roll < 0.4:
			kind = "tourist"
		elif roll > 0.96:
			kind = "alien"
		elif roll > 0.9:
			kind = "police"
		elif roll > 0.85:
			kind = "vendor"
		elif roll > 0.82:
			kind = "musician"
		n = spawn_npc(pos, kind)
		n.speed = randf_range(1.0, 1.8)
	n.loop = loop
	n.loop_i = (start + 1) % 4
	if n.kind in ["vendor", "musician"]:
		n.state = "idle"
		n.loop = []

func _spawn_traffic(focus: Vector3) -> void:
	var b = _random_block(focus, 70.0, 160.0)
	if b == null:
		_spawn_highway(focus)
		return
	var o: Vector2 = b[0]
	var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	var dir: Vector2 = _pick(dirs)
	var along := randf_range(20.0, 76.0)
	var line := o + (Vector2(along, 0) if dir.y == 0 else Vector2(0, along))
	var pos2 := line + lane_offset(dir)
	if MapData.road_closed(pos2.x, pos2.y):
		return
	for v in cars:
		if Vector2(v.global_position.x, v.global_position.z).distance_to(pos2) < 14.0:
			return
	var v := spawn_vehicle(_pick(CIVIL_CARS), Vector3(pos2.x, 0.15, pos2.y), atan2(-dir.x, -dir.y))
	v.ambient = true
	v.driver = "ai"
	v.ai_dir = dir
	v.ai_next = _next_node(line, dir)
	v.speed = 8.0
	v.set_rider(true)

func _spawn_highway(focus: Vector3) -> void:
	var f := Vector2(focus.x, focus.z)
	for li in MapData.HIGHWAYS.size():
		var line: Array = MapData.HIGHWAYS[li]
		for i in line.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(f, line[i], line[i + 1])
			if c.distance_to(f) < 120.0:
				var dir: Vector2 = (line[i + 1] - line[i]).normalized()
				var step := 1 if randf() < 0.5 else -1
				var p := c + dir * randf_range(60, 130) * -step
				p = Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
				if p.distance_to(f) < 50.0:
					return
				var d2 := dir * step
				var v := spawn_vehicle(_pick(CIVIL_CARS), Vector3(p.x, MapData.height(p.x, p.y) + 0.4, p.y), atan2(-d2.x, -d2.y))
				v.ambient = true
				v.driver = "ai"
				v.ai_line = li
				v.ai_index = i + 1 if step > 0 else i
				v.ai_step = step
				v.ai_dir = d2
				v.speed = 16.0
				v.set_rider(true)
				return

func _spawn_parked(focus: Vector3) -> void:
	var b = _random_block(focus, 35.0, 140.0)
	if b == null:
		return
	var o: Vector2 = b[0]
	var d: Dictionary = b[1]
	var along := randf_range(18.0, 78.0)
	var side := MapData.ROAD_W * 0.5 - 1.3
	var west := randf() < 0.5
	var pos := Vector3(o.x + side, 0.15, o.y + along) if west else Vector3(o.x + along, 0.15, o.y + side)
	if MapData.road_closed(pos.x, pos.z):
		return
	for v in cars:
		if v.global_position.distance_to(pos) < 8.0:
			return
	var id: String = _pick(CIVIL_CARS)
	var col = null
	var owner: String = Game.territories.get(d.id, {}).get("owner", "")
	if owner != "" and randf() < 0.35:
		id = _pick(Game.factions[owner].vehicles)
		col = Color(Game.factions[owner].color)
	elif d.style == "coast" and randf() < 0.3:
		id = _pick(["grove_bmx", "lotus_tourer"])
	var v := spawn_vehicle(id, pos, 0.0 if west else PI * 0.5)
	if col != null:
		v.repaint(col)
	v.ambient = true

## Right-hand lane centre for a direction of travel.
static func lane_offset(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x) * 3.2

static func _next_node(p: Vector2, dir: Vector2) -> Vector2:
	var b := MapData.BLOCK
	if dir.x != 0:
		var x := (floorf(p.x / b) + (1.0 if dir.x > 0 else 0.0)) * b
		if absf(x - p.x) < 1.0:
			x += dir.x * b
		return Vector2(x, roundf(p.y / b) * b)
	var y := (floorf(p.y / b) + (1.0 if dir.y > 0 else 0.0)) * b
	if absf(y - p.y) < 1.0:
		y += dir.y * b
	return Vector2(roundf(p.x / b) * b, y)

## Phase shared with the signal lamps: 0 = north/south green, 1 = east/west green.
static func light_phase(t: float) -> int:
	return int(t / 9.0) % 2

func _road_exists(node: Vector2, dir: Vector2) -> bool:
	var m := node + dir * 48.0
	if MapData.road_closed(m.x, m.y):
		return false
	var side := Vector2(-dir.y, dir.x) * 8.0
	return not MapData.district_at(m.x + side.x, m.y + side.y).is_empty() or not MapData.district_at(m.x - side.x, m.y - side.y).is_empty()

func drive(v: Vehicle, delta: float) -> void:
	var p := Vector2(v.global_position.x, v.global_position.z)
	var cruise := 11.0
	var target: Vector2
	if v.gunner != "":
		_shoot_from(v, delta)
		if Vector2(world.player.global_position.x, world.player.global_position.z).distance_to(p) < 42.0:
			cruise = 6.0
	if v.chase != null and is_instance_valid(v.chase):
		var t := Vector2(v.chase.global_position.x, v.chase.global_position.z)
		var to := v.chase.global_position - v.global_position
		var ang := wrapf(atan2(-to.x, -to.z) - v.rotation.y, -PI, PI)
		var th := 1.0 if t.distance_to(p) > 6.0 else 0.0
		v.drive(delta, th, clampf(ang * 2.0, -1.0, 1.0), t.distance_to(p) < 9.0 and v.speed > 8.0, 0.0)
		return
	if v.ai_line >= 0:
		var line: Array = MapData.HIGHWAYS[v.ai_line]
		if v.ai_index < 0 or v.ai_index >= line.size():
			v.queue_free()
			return
		var end: Vector2 = line[v.ai_index]
		var dir := (end - p).normalized()
		target = p + dir * 8.0
		cruise = 18.0
		if p.distance_to(end) < 7.0:
			v.ai_index += v.ai_step
	else:
		var lane := lane_offset(v.ai_dir)
		target = v.ai_next + lane
		var remain := (target - p).dot(v.ai_dir)
		if remain < 11.0 and remain > 7.0:
			var axis := 1 if v.ai_dir.x != 0 else 0
			if light_phase(world.time) != axis and v.panic <= 0.0:
				cruise = 0.0
		if remain < 3.5:
			var opts: Array = []
			for d in [v.ai_dir, Vector2(-v.ai_dir.y, v.ai_dir.x), Vector2(v.ai_dir.y, -v.ai_dir.x)]:
				if _road_exists(v.ai_next, d):
					opts.append(d)
			var nd: Vector2 = -v.ai_dir
			if not opts.is_empty():
				nd = opts[0] if opts[0] == v.ai_dir and randf() < 0.65 else _pick(opts)
			v.ai_dir = nd
			v.ai_next += nd * MapData.BLOCK
			target = v.ai_next + lane_offset(nd)
		else:
			# hold the lane rather than cutting toward the far node
			target = p + v.ai_dir * 7.0
			var off := (v.ai_next + lane - p)
			target += off - v.ai_dir * off.dot(v.ai_dir)
	if v.panic > 0.0:
		cruise = maxf(cruise, 17.0) if cruise > 0.0 else 17.0
	# brake for anything ahead
	var fwd := Vector2(-sin(v.rotation.y), -cos(v.rotation.y))
	var obstacles: Array = [world.player]
	obstacles.append_array(cars)
	for o in obstacles:
		if o == v or not is_instance_valid(o):
			continue
		var r := Vector2(o.global_position.x, o.global_position.z) - p
		var ahead := r.dot(fwd)
		if ahead > 0.0 and ahead < 9.0 and absf(r.cross(fwd)) < 1.8:
			cruise = 0.0
			break
	var want := atan2(-(target.x - p.x), -(target.y - p.y))
	v.rotation.y = lerp_angle(v.rotation.y, want, minf(1.0, delta * 4.0))
	v.speed = move_toward(v.speed, cruise, delta * (18.0 if cruise < v.speed else 6.0))
	v.velocity = Vector3(-sin(v.rotation.y) * v.speed, 0.0 if v.is_on_floor() else -6.0, -cos(v.rotation.y) * v.speed)
	v.move_and_slide()

func _shoot_from(v: Vehicle, delta: float) -> void:
	v._burst -= delta
	var to: Vector3 = world.player.global_position - v.global_position
	if v._burst > 0.0 or to.length() > 44.0:
		return
	v._burst = 0.28
	Audio.sfx("shot", -10.0)
	var muzzle := v.global_position + Vector3(0, 1.3, 0)
	var aim: Vector3 = world.aim_point(world.player)
	var hit: Vector3 = world.cover_between(muzzle + to.normalized() * (v.spec.w * 0.7), aim, world.player, v)
	world.tracer(muzzle, hit)
	if hit.distance_to(aim) < 0.05 and randf() < 0.35:
		world.damage(world.player, 4.0, null)
