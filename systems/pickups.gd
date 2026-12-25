class_name Pickups
extends Node3D
## Spinning collectables: fixed spawns that return, and drops from downed people.

var world: Node
var items: Array = []   # {node, kind, amount, weapon, respawn, ttl, wait}

# [x, z, kind, amount, weapon]
const SPOTS := [
	[-948.0, 2540.0, "health", 100, ""], [-1028.0, 3034.0, "health", 100, ""], [-356.0, 3232.0, "armor", 100, ""],
	[-800.0, 3216.0, "weapon", 0, "bat"], [-1300.0, 3420.0, "weapon", 24, "pistol"], [1000.0, 2790.0, "weapon", 60, "smg"],
	[60.0, 108.0, "weapon", 12, "shotgun"], [300.0, -480.0, "weapon", 40, "rifle"], [144.0, 3944.0, "cash", 200, ""],
	[-2448.0, -2780.0, "armor", 100, ""],
	[-848.0, 3340.0, "bribe", 0, ""], [-240.0, 2900.0, "bribe", 0, ""], [1150.0, 3200.0, "bribe", 0, ""],
	[-600.0, 3460.0, "bribe", 0, ""], [2700.0, -2500.0, "bribe", 0, ""], [-2500.0, -2500.0, "bribe", 0, ""], [2928.0, -2700.0, "health", 100, ""], [-1900.0, -900.0, "health", 100, ""],
]

func _ready() -> void:
	for s in SPOTS:
		var p := Vector3(s[0], maxf(0.0, MapData.height(s[0], s[1])) + 0.7, s[1])
		_add(p, s[2], s[3], s[4], 90.0, -1.0)

func reset() -> void:
	for it in items.duplicate():
		if it.ttl >= 0.0:
			it.node.queue_free()
			items.erase(it)
		else:
			it.wait = 0.0
			it.node.visible = true

func _add(pos: Vector3, kind: String, amount: int, weapon: String, respawn: float, ttl: float) -> Dictionary:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var k := MeshKit.new()
	var g := Mats.vglow()
	match kind:
		"health":
			k.cbox(g, Vector3.ZERO, Vector3(0.5, 0.17, 0.17), Color(1.0, 0.25, 0.25))
			k.cbox(g, Vector3.ZERO, Vector3(0.17, 0.5, 0.17), Color(1.0, 0.25, 0.25))
		"armor":
			k.cbox(g, Vector3(0, 0.06, 0), Vector3(0.46, 0.4, 0.14), Color(0.65, 0.78, 1.0))
			k.cbox(g, Vector3(0, -0.2, 0), Vector3(0.26, 0.14, 0.14), Color(0.65, 0.78, 1.0))
		"bribe":
			for i in 5:  # a five-pointed envelope seal
				var a := TAU * i / 5.0
				var b := TAU * (i + 2) / 5.0
				k.tube(g, Vector3(sin(a), cos(a), 0) * 0.32, Vector3(sin(b), cos(b), 0) * 0.32, 0.035, Color(0.4, 0.7, 1.0), 4)
		"cash":
			for i in 3:
				k.cbox(g, Vector3(0, i * 0.07, 0), Vector3(0.42, 0.05, 0.22), Color(0.3, 0.85, 0.35).darkened(i * 0.12))
		"weapon":
			mi.mesh = Arsenal.mesh(weapon)
			mi.rotation = Vector3(0, 0, PI * 0.5)
			mi.position = Vector3(-0.55, 0, 0)
	if kind != "weapon":
		mi.mesh = k.build()
	n.add_child(mi)
	add_child(n)
	n.position = pos
	var it := {"node": n, "kind": kind, "amount": amount, "weapon": weapon, "respawn": respawn, "ttl": ttl, "wait": 0.0}
	items.append(it)
	return it

func drop(pos: Vector3, kind: String, amount: int, weapon := "") -> void:
	_add(pos + Vector3(randf_range(-0.7, 0.7), 0.5, randf_range(-0.7, 0.7)), kind, amount, weapon, 0.0, 30.0)

## Anyone knocked down sheds what they carried.
func on_knockout(n: NPC) -> void:
	if randf() < 0.7:
		drop(n.global_position, "cash", randi_range(8, 45) if n.kind != "gang" else randi_range(20, 90))
	if n.armed and n.kind in ["gang", "police"]:
		drop(n.global_position, "weapon", 18, n.weapon)

func take(it: Dictionary) -> bool:
	match it.kind:
		"health":
			if Game.health >= Game.max_health():
				return false
			Game.health = Game.max_health()
			Game.say("Health restored.")
		"armor":
			if Game.armor >= 100.0:
				return false
			Game.armor = 100.0
			Game.say("Body armour.")
		"cash":
			Game.money += int(it.amount)
		"bribe":
			if world.wanted.level == 0:
				return false
			world.wanted.bribe()
		"weapon":
			Game.give(it.weapon, int(it.amount))
			Game.say("Picked up: %s" % Arsenal.get_def(it.weapon).name)
	Audio.sfx("pickup")
	return true

func tick(delta: float) -> void:
	var p: Player = world.player
	for it in items.duplicate():
		var n: Node3D = it.node
		if it.ttl >= 0.0:
			it.ttl = maxf(0.0, it.ttl - delta)
			if it.ttl <= 0.0:
				n.queue_free()
				items.erase(it)
				continue
		if it.wait > 0.0:
			it.wait -= delta
			if it.wait <= 0.0:
				n.visible = true
			continue
		n.rotate_y(delta * 2.2)
		var reach := 2.6 if p.in_vehicle() else 1.3
		var to := n.global_position - p.global_position
		if Vector2(to.x, to.z).length() > reach or absf(to.y) > 2.5:
			continue
		if p.in_vehicle() and it.kind not in ["cash", "bribe"]:
			continue
		if take(it):
			if it.ttl >= 0.0:
				n.queue_free()
				items.erase(it)
			else:
				n.visible = false
				it.wait = it.respawn
