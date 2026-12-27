class_name SkyWar
extends Node3D
## What happens up there: rings to fly through, watcher drones, and the craft's own light.

const DRONE_HEALTH := 30.0
const BOLT := 15.0

var world: Node
var drones: Array = []   # {node, home, phase, health, full, fire, eye}
var ring: Node3D
var cooldown := 0.0
var kills := 0
var _t := 0.0

func clear() -> void:
	for d in drones:
		d.node.queue_free()
	drones.clear()
	hide_ring()
	kills = 0

func hide_ring() -> void:
	if ring != null:
		ring.queue_free()
		ring = null

## A gold hoop facing the way you should be coming from.
func show_ring(at: Vector3, from: Vector3, radius: float) -> void:
	hide_ring()
	ring = Node3D.new()
	add_child(ring)
	var k := MeshKit.new()
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		k.tube(Mats.vglow(), Vector3(cos(a), sin(a), 0) * radius, Vector3(cos(b), sin(b), 0) * radius, radius * 0.06, Color(1.0, 0.8, 0.2), 5)
	k.attach(ring, false)
	ring.position = at
	var face := from - at
	ring.rotation.y = atan2(face.x, face.z)

func spawn(at: Vector3, health := DRONE_HEALTH, eye := false) -> void:
	var n := Node3D.new()
	add_child(n)
	var k := MeshKit.new()
	var size := 9.0 if eye else 3.8
	var shell := Color(0.2, 0.18, 0.28)
	k.loft(Mats.paint(), [[Vector3(0, -size * 0.5, 0), 0.05, 0.05, shell], [Vector3.ZERO, size * 0.6, size * 0.6, shell],
		[Vector3(0, size * 0.5, 0), 0.05, 0.05, shell]], 8)
	var iris := Color(1.0, 0.2, 0.2)
	for i in 4:
		var a := TAU * i / 4.0
		var f := Vector3(cos(a), 0, sin(a))
		k.cbox(Mats.vglow(), f * size * 0.56, Vector3.ONE * size * 0.2, iris)
		k.tube(Mats.vcol(), f * size * 0.5, f * size * 1.1, size * 0.05, Color(0.8, 0.8, 0.9), 4)
	k.attach(n, false)
	n.position = at
	drones.append({"node": n, "home": at, "phase": randf() * TAU, "health": health, "full": health, "fire": randf_range(1.5, 3.5), "eye": eye})

func eye() -> Dictionary:
	for d in drones:
		if d.eye:
			return d
	return {}

## The craft fires at whatever it is roughly facing; height takes care of itself.
func fire(craft: Vehicle) -> void:
	if cooldown > 0.0:
		return
	cooldown = 0.28
	var from := craft.global_position + Vector3(0, craft.spec.h * 0.5, 0)
	var fwd := -craft.global_transform.basis.z
	var best: Dictionary = {}
	var score := 1e9
	for d in drones:
		var to: Vector3 = d.node.global_position - from
		var flat := Vector3(to.x, 0, to.z).normalized()
		if to.length() < 140.0 and flat.dot(Vector3(fwd.x, 0, fwd.z).normalized()) > 0.85 and to.length() < score:
			score = to.length()
			best = d
	var end: Vector3 = from + fwd * 90.0 if best.is_empty() else best.node.global_position
	world.tracer(from, end)
	Audio.sfx("shot", -10.0)
	if best.is_empty():
		return
	best.health -= BOLT
	world.puff(end)
	if best.health <= 0.0:
		drones.erase(best)
		best.node.queue_free()
		kills += 1
		Audio.sfx("boom", -8.0)

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	_t += delta
	var p: Player = world.player
	for d in drones:
		var r := 4.0 if d.eye else 11.0
		var a: float = _t * (0.25 if d.eye else 0.7) + d.phase
		d.node.position = d.home + Vector3(cos(a) * r, sin(a * 1.7) * 3.0, sin(a) * r)
		d.node.rotation.y += delta * 1.5
		var v := p.vehicle
		if v == null or v.wrecked or d.node.position.distance_to(v.global_position) > 110.0:
			continue
		d.fire -= delta
		if d.fire <= 0.0:
			d.fire = randf_range(1.0, 1.6) if d.eye else randf_range(2.6, 4.0)
			world.tracer(d.node.position, v.global_position + Vector3(0, 0.8, 0))
			v.hurt(3.0 if d.eye else 1.5)
