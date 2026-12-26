class_name Vault
extends Node3D
## The Martian cistern under Redwater. It is modelled far from the streets and high up,
## and reached through a hatch with a fade, so no terrain has to be dug.

const ORIGIN := Vector3(-4600, 300, 4600)
const HALF := 30.0
const ENTRY := Vector3(0, 0.2, 21.5)
const VALVES := [Vector3(-22, 0.2, -6), Vector3(22, 0.2, -6), Vector3(0, 0.2, -25)]
const CELL := Vector3(14, 0.2, -20)

var wheels: Array[Node3D] = []

static func at(local: Vector3) -> Vector3:
	return ORIGIN + local

static func contains(p: Vector3) -> bool:
	return p.y > ORIGIN.y - 30.0

func _ready() -> void:
	position = ORIGIN
	var k := MeshKit.new()
	var floor_mat := Mats.flat(Color(0.28, 0.14, 0.2))
	var wall := Mats.make("metal", Color(0.95, 0.42, 0.34))
	k.box(floor_mat, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), null, Vector2(8, 8), true)
	k.box(wall, Vector3(0, 10.5, 0), Vector3(HALF * 2 + 2, 1, HALF * 2 + 2), null, Vector2(8, 8), true)
	# the boxes have no undersides, so the ceiling needs a face of its own
	var h := HALF + 0.5
	k.quad(floor_mat, Vector3(-h, 9.98, -h), Vector3(h, 9.98, -h), Vector3(h, 9.98, h), Vector3(-h, 9.98, h),
		Vector2(8, 8), Color(0.55, 0.5, 0.62), Color(0.55, 0.5, 0.62), true)
	for side in [-1.0, 1.0]:
		k.box(wall, Vector3(side * (HALF + 0.5), 5, 0), Vector3(1, 11, HALF * 2), null, Vector2(8, 5), true)
		k.box(wall, Vector3(0, 5, side * (HALF + 0.5)), Vector3(HALF * 2, 11, 1), null, Vector2(8, 5), true)
	var lit := Mats.vglow()
	var cyan := Color(0.2, 0.9, 1.0)
	# the open current: channels of moving colour across the floor
	for x in [-11.0, 11.0]:
		k.cbox(lit, Vector3(x, 0.03, 0), Vector3(1.6, 0.04, HALF * 1.8), cyan)
	for i in 9:
		k.cbox(lit, Vector3(0, 0.035, -24 + i * 6.0), Vector3(22.0, 0.03, 0.35), cyan.darkened(0.35))
	# pillars to take cover behind
	for x in [-18.0, -6.0, 6.0, 18.0]:
		for z in [-12.0, 6.0]:
			var col: Color = Walls.ACCENTS[int(absf(x + z)) % Walls.ACCENTS.size()]
			k.box(Mats.flat(col), Vector3(x, 3.0, z), Vector3(2.2, 6.0, 2.2), null, Vector2(6, 4), true, PI * 0.25)
			k.cbox(lit, Vector3(x, 6.4, z), Vector3(1.0, 0.5, 1.0), cyan, Basis(Vector3.UP, PI * 0.25))
	# reservoir tanks and great rings on the far wall
	for x in [-22.0, -8.0, 8.0, 22.0]:
		k.prism(Mats.flat(Color(0.12, 0.3, 0.36)), Vector3(x, 0, -27), 2.6, 2.6, 7.0, 10, true)
		k.prism(lit, Vector3(x, 7.0, -27), 2.4, 0.2, 1.6, 10)
	for r in [4.0, 6.0, 8.0]:
		for i in 28:
			var a := TAU * i / 28.0
			var b := TAU * (i + 1) / 28.0
			k.tube(lit, Vector3(cos(a) * r, 5.5 + sin(a) * r * 0.55, -29.3), Vector3(cos(b) * r, 5.5 + sin(b) * r * 0.55, -29.3), 0.16, Color(0.96, 0.72, 0.12) if r != 6.0 else cyan, 5)
	# the hatch ladder
	for x in [-0.6, 0.6]:
		k.tube(lit, Vector3(x, 0, 28.6), Vector3(x, 10, 28.6), 0.09, Color(0.93, 0.9, 0.8))
	for i in 12:
		k.tube(lit, Vector3(-0.6, 0.6 + i * 0.8, 28.6), Vector3(0.6, 0.6 + i * 0.8, 28.6), 0.06, Color(0.93, 0.9, 0.8))
	var mi := k.attach(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in VALVES:
		var w := Node3D.new()
		w.position = p + Vector3(0, 1.3, 0)
		add_child(w)
		wheels.append(w)
		var c := MeshKit.new()
		for i in 12:
			var a := TAU * i / 12.0
			var b := TAU * (i + 1) / 12.0
			c.tube(Mats.vglow(), Vector3(cos(a), sin(a), 0) * 0.7, Vector3(cos(b), sin(b), 0) * 0.7, 0.1, Color(0.86, 0.23, 0.16), 5)
		for i in 3:
			var a := PI * i / 3.0
			c.tube(Mats.vglow(), Vector3(cos(a), sin(a), 0) * 0.7, -Vector3(cos(a), sin(a), 0) * 0.7, 0.06, Color(0.93, 0.9, 0.8), 4)
		c.attach(w, false)

func turn(i: int) -> void:
	var t := create_tween()
	t.tween_property(wheels[i], "rotation:z", wheels[i].rotation.z + TAU * 1.5, 1.0)
