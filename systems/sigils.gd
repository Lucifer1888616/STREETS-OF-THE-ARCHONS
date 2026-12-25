class_name Sigils
extends Node3D
## Rival marks on boards around New Amenti. Hold Interact to paint them over in Brotherhood green.

const DISTRICTS := ["emerald_grove", "lotus_boulevard", "redwater", "harbor", "old_amenti", "downtown"]
const PER_DISTRICT := 4
const PAINT_TIME := 1.6

var world: Node
var spots: Array = []    # {id, pos, faction, node}
var progress := 0.0
var current := -1

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for d_id in DISTRICTS:
		var d := MapData.district(d_id)
		var r: Rect2 = d.rect
		var blocks := []
		var x := r.position.x
		while x < r.end.x:
			var z := r.position.y
			while z < r.end.y:
				if not Landmarks.occupies(Vector3(x, 0, z)) and not MapData.road_closed(x + 48, z + 48):
					blocks.append(Vector2(x, z))
				z += MapData.BLOCK
			x += MapData.BLOCK
		for i in mini(PER_DISTRICT, blocks.size()):
			var b: Vector2 = blocks.pop_at(rng.randi() % blocks.size())
			# just inside the pavement on the block's west side, facing the street
			var pos := Vector3(b.x + 11.6, 0.0, b.y + rng.randf_range(24.0, 72.0))
			var id := "%s_%d" % [d_id, i]
			var faction: String = d.owner if d.owner != "" and d.owner != "brotherhood" else "serpents"
			spots.append({"id": id, "pos": pos, "faction": faction, "node": null})
	for s in spots:
		_draw_board(s)

func painted(id: String) -> bool:
	return Game.flags.get("sigils", []).has(id)

func count() -> int:
	return Game.flags.get("sigils", []).size()

func _draw_board(s: Dictionary) -> void:
	if s.node != null:
		s.node.queue_free()
	var n := Node3D.new()
	n.position = s.pos
	add_child(n)
	s.node = n
	var done := painted(s.id)
	var main_col := Color(0.12, 0.65, 0.36) if done else Color(Game.factions[s.faction].color)
	var trim := Color(0.93, 0.76, 0.25) if done else Color(Game.factions[s.faction].trim)
	var k := MeshKit.new()
	k.box(Mats.flat(Color(0.62, 0.58, 0.52)), Vector3(0, 1.2, 0), Vector3(0.35, 2.4, 3.6), null, Vector2(4, 3), true)
	var g := Mats.flat(Color.WHITE, 0.2) if done else Mats.vcol()  # full glow washes green to white
	var face := -0.2
	if done:  # seven rays round a disc
		for i in 7:
			var a := TAU * i / 7.0
			k.tube(g, Vector3(face, 1.3, 0), Vector3(face, 1.3 + cos(a) * 0.95, sin(a) * 0.95), 0.05, main_col, 4)
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			k.tube(g, Vector3(face, 1.3 + cos(a) * 0.4, sin(a) * 0.4), Vector3(face, 1.3 + cos(b) * 0.4, sin(b) * 0.4), 0.06, trim, 4)
	else:  # a jagged coil
		var pts := [Vector2(-1.3, 0.6), Vector2(-0.8, 1.9), Vector2(-0.2, 0.7), Vector2(0.4, 1.8), Vector2(1.0, 0.8), Vector2(1.4, 1.5)]
		for i in pts.size() - 1:
			k.tube(g, Vector3(face, pts[i].y, pts[i].x), Vector3(face, pts[i + 1].y, pts[i + 1].x), 0.09, main_col, 4)
		k.cbox(g, Vector3(face, 1.6, 1.45), Vector3(0.05, 0.25, 0.25), trim)
	k.attach(n)

func redraw() -> void:
	progress = 0.0
	current = -1
	for s in spots:
		_draw_board(s)

## Index of an unpainted sigil within arm's reach of p, or -1.
func near(p: Vector3) -> int:
	for i in spots.size():
		var s: Dictionary = spots[i]
		if not painted(s.id) and Vector2(p.x - (s.pos.x - 1.0), p.z - s.pos.z).length() < 2.2:
			return i
	return -1

func tick(delta: float) -> void:
	var p: Player = world.player
	var i := -1 if p.in_vehicle() or p.entering != null else near(p.global_position)
	if i != current:
		current = i
		progress = 0.0
	if i < 0:
		return
	if Input.is_action_pressed("interact"):
		if progress == 0.0:
			Audio.sfx("skid", -6.0)
		progress += delta / PAINT_TIME
		if progress >= 1.0:
			paint(i)
	else:
		progress = maxf(0.0, progress - delta)

func paint(i: int) -> void:
	var s: Dictionary = spots[i]
	var done: Array = Game.flags.get("sigils", [])
	done.append(s.id)
	Game.flags["sigils"] = done
	progress = 0.0
	current = -1
	_draw_board(s)
	Game.train("reputation", 2.0)
	Game.money += 25
	Audio.sfx("pickup")
	# the neighbours notice; the painters' friends notice too
	Game.relations[s.faction] = clampf(Game.relations.get(s.faction, 0.0) - 2.0, -100, 100)
	if done.size() % 6 == 0:
		Game.money += 300
		Game.give(["bat", "pistol", "shotgun", "smg"][clampi(done.size() / 6 - 1, 0, 3)], 60)
		world.hud.banner("SIGILS %d / %d" % [done.size(), spots.size()], "The Grove sends thanks:  +$300 and a weapon", Color(0.4, 1.0, 0.6))
		Audio.sfx("pass")
	else:
		Game.say("Sigil painted over (%d/%d)  +$25" % [done.size(), spots.size()])
