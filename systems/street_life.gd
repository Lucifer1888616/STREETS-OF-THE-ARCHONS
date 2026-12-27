class_name StreetLife
extends Node3D
## People with somewhere to be still (chatting, sitting, dancing) and pigeons that scatter.

var world: Node
var groups: Array = []    # {at, people}
var flocks: Array = []    # {node, birds, flying, t}
var max_groups := 5
var _t := 0.0

func reset() -> void:
	for g in groups:
		for n in g.people:
			if is_instance_valid(n):
				n.queue_free()
	groups.clear()
	for f in flocks:
		f.node.queue_free()
	flocks.clear()

func tick(delta: float, focus: Vector3) -> void:
	_animate_birds(delta)
	_t -= delta
	if _t > 0.0 or world.population.max_peds == 0:
		return
	_t = 1.5
	for g in groups.duplicate():
		g.people = g.people.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
		if g.people.is_empty() or g.at.distance_to(focus) > 130.0:
			groups.erase(g)
	for f in flocks.duplicate():
		if f.node.position.distance_to(focus) > 130.0 or f.t > 6.0:
			f.node.queue_free()
			flocks.erase(f)
	if groups.size() < max_groups:
		var spot = _pavement(focus, 18.0, 90.0)
		if spot != null:
			spawn_group(["chat", "chat", "bench", "dance"][randi() % 4], spot)
	if flocks.size() < 3:
		var spot = _pavement(focus, 20.0, 70.0)
		if spot != null:
			spawn_flock(spot)

## A point on a pavement running north-south, facing the street.
func _pavement(focus: Vector3, rmin: float, rmax: float) -> Variant:
	for i in 8:
		var a := randf() * TAU
		var p := Vector2(focus.x, focus.z) + Vector2(cos(a), sin(a)) * randf_range(rmin, rmax)
		var o := (p / MapData.BLOCK).floor() * MapData.BLOCK
		if MapData.district_at(o.x + 48, o.y + 48).is_empty() or MapData.road_closed(o.x, o.y + 48):
			continue
		return Vector3(o.x + 9.2, 0.1, o.y + randf_range(20.0, 74.0))
	return null

func spawn_group(kind: String, at: Vector3) -> Array:
	var people := []
	var pop: Population = world.population
	var add := func(pos: Vector3, yaw: float, pose: String) -> void:
		var n := pop.spawn_npc(pos, "civilian")
		n.state = "idle"
		n.loop = []
		n.pose = pose
		n.rotation.y = yaw
		people.append(n)
	match kind:
		"chat":
			add.call(at + Vector3(0, 0, -0.65), PI, "talk")
			add.call(at + Vector3(0, 0, 0.65), 0.0, "talk")
		"bench":
			var seat := MeshKit.new()
			var wood := Color(0.48, 0.3, 0.16)
			seat.cbox(Mats.vcol(), Vector3(0.3, 0.45, 0), Vector3(0.5, 0.07, 1.9), wood)
			seat.cbox(Mats.vcol(), Vector3(0.58, 0.82, 0), Vector3(0.07, 0.42, 1.9), wood)
			for z in [-0.8, 0.8]:
				seat.cbox(Mats.vcol(), Vector3(0.3, 0.22, z), Vector3(0.45, 0.44, 0.08), Color(0.18, 0.18, 0.2))
			for i in 2:
				add.call(at + Vector3(0.25, -0.02, -0.45 + i * 0.9), PI * 0.5, "bench")
			var holder := Node3D.new()
			people[0].add_child(holder)
			holder.top_level = true
			holder.global_transform = Transform3D(Basis(), at)  # not turned with whoever owns it
			seat.attach(holder, false)
		"dance":
			for i in 3:
				var a := TAU * i / 3.0
				add.call(at + Vector3(cos(a) * 0.9, 0, sin(a) * 1.1), atan2(cos(a), sin(a)), "dance")
	groups.append({"at": at, "people": people})
	return people

func spawn_flock(at: Vector3) -> Dictionary:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var birds := []
	for i in 6:
		var b := Node3D.new()
		b.position = Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
		b.rotation.y = randf() * TAU
		n.add_child(b)
		var k := MeshKit.new()
		var grey := Color(0.45, 0.47, 0.52).darkened(randf() * 0.3)
		k.cbox(Mats.vcol(), Vector3(0, 0.09, 0), Vector3(0.11, 0.11, 0.2), grey)
		k.cbox(Mats.vcol(), Vector3(0, 0.18, -0.11), Vector3(0.07, 0.07, 0.07), grey.darkened(0.2))
		k.cbox(Mats.vcol(), Vector3(0, 0.09, 0.14), Vector3(0.07, 0.03, 0.1), grey.darkened(0.35))
		k.attach(b, false)
		var wings := []
		for side in [-1.0, 1.0]:
			var j := Node3D.new()
			j.position = Vector3(side * 0.05, 0.12, 0)
			b.add_child(j)
			var w := MeshKit.new()
			w.cbox(Mats.vcol(), Vector3(side * 0.08, 0, 0), Vector3(0.16, 0.015, 0.12), grey.lightened(0.1))
			w.attach(j, false)
			wings.append(j)
		birds.append({"node": b, "wings": wings, "vel": Vector3.ZERO})
	var f := {"node": n, "birds": birds, "flying": false, "t": 0.0}
	flocks.append(f)
	return f

func _animate_birds(delta: float) -> void:
	var p: Player = world.player
	for f in flocks:
		if not f.flying:
			var near := p.global_position.distance_to(f.node.position) < (14.0 if p.in_vehicle() else 6.0)
			if not near:
				for b in f.birds:  # pecking
					b.node.rotation.x = -maxf(0.0, sin(Time.get_ticks_msec() * 0.004 + b.node.position.x * 9.0)) * 0.5
				continue
			f.flying = true
			for b in f.birds:
				var away: Vector3 = f.node.position + b.node.position - p.global_position
				away.y = 0.0
				b.vel = away.normalized() * randf_range(3.0, 6.0) + Vector3(randf_range(-1.5, 1.5), randf_range(2.5, 4.5), randf_range(-1.5, 1.5))
				b.node.rotation = Vector3(0, atan2(-b.vel.x, -b.vel.z), 0)
		f.t += delta
		for b in f.birds:
			b.node.position += b.vel * delta
			var flap := sin(f.t * 26.0 + b.vel.x) * 0.9
			b.wings[0].rotation.z = -flap
			b.wings[1].rotation.z = flap
