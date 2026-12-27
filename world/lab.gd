class_name Lab
extends Node3D
## The Mantid Laboratory, where perception was engineered. Stands far off the map like the
## other interiors and is entered through a door with a fade.

const ORIGIN := Vector3(-4600, 300, 0)
const HALF := 30.0
const ENTRY := Vector3(0, 0.2, 21.5)
const DOOR := Vector3(-1773, 0.3, -2718)   # beside the incubation tanks outside
const LAMPS := [Vector3(-9, 0.2, -10), Vector3(-5, 0.2, -13.5), Vector3(0, 0.2, -15), Vector3(5, 0.2, -13.5), Vector3(9, 0.2, -10)]
const COPIES := [Vector3(-8.5, 0.2, -3), Vector3(-3, 0.2, -9), Vector3(3, 0.2, -9), Vector3(8.5, 0.2, -3)]
const TANKS := [[-22.0, -16.0], [-22.0, -2.0], [-22.0, 12.0], [22.0, -16.0], [22.0, -2.0], [22.0, 12.0]]
const LAMP_COLOURS := [Color(0.95, 0.3, 0.2), Color(0.96, 0.72, 0.12), Color(0.3, 0.9, 0.45), Color(0.25, 0.8, 1.0), Color(0.8, 0.45, 1.0)]

var _lit: Array[Node3D] = []
static var _blob: CylinderMesh

## The dark patch under anything that is truly there. Independent of the sun and the settings.
static func contact_shadow(owner_node: Node3D) -> void:
	if _blob == null:
		_blob = CylinderMesh.new()
		_blob.top_radius = 0.6
		_blob.bottom_radius = 0.6
		_blob.height = 0.01
		_blob.radial_segments = 20
		_blob.rings = 0
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.02, 0.03, 0.02, 0.72)
		_blob.material = m
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = _blob
	mi.position.y = 0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner_node.add_child(mi)

static func has_shadow(n: Node3D) -> bool:
	return n.get_node_or_null("ContactShadow") != null

static func at(local: Vector3) -> Vector3:
	return ORIGIN + local

static func contains(p: Vector3) -> bool:
	return Vault.contains(p) and absf(p.z) < 2300.0

func _ready() -> void:
	position = ORIGIN
	var k := MeshKit.new()
	var floor_mat := Mats.flat(Color(0.4, 0.5, 0.43))  # pale, so that shadows read
	var wall := Mats.make("metal", Color(0.45, 0.72, 0.5))
	k.box(floor_mat, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), null, Vector2(8, 8), true)
	var h := HALF + 0.5
	k.quad(floor_mat, Vector3(-h, 9.98, -h), Vector3(h, 9.98, -h), Vector3(h, 9.98, h), Vector3(-h, 9.98, h),
		Vector2(8, 8), Color(0.55, 0.65, 0.58), Color(0.55, 0.65, 0.58), true)
	for side in [-1.0, 1.0]:
		k.box(wall, Vector3(side * h, 5, 0), Vector3(1, 11, HALF * 2), null, Vector2(8, 5), true)
		k.box(wall, Vector3(0, 5, side * h), Vector3(HALF * 2, 11, 1), null, Vector2(8, 5), true)
	var lit := Mats.vglow()
	var sap := Color(0.55, 1.0, 0.45)
	var amber := Color(0.96, 0.65, 0.1)
	# hexagonal floor cells
	var tape := Mats.flat(Color(0.3, 0.46, 0.34), 0.2)
	for ix in range(-3, 4):
		for iz in range(-3, 4):
			var c := Vector3(ix * 7.8, 0.025, iz * 9.0 + (4.5 if ix % 2 != 0 else 0.0))
			if absf(c.x) > 27.0 or absf(c.z) > 27.0:
				continue
			for i in 6:
				var a := TAU * i / 6.0
				var b := TAU * (i + 1) / 6.0
				k.tube(tape, c + Vector3(cos(a), 0, sin(a)) * 5.0, c + Vector3(cos(b), 0, sin(b)) * 5.0, 0.05, Color.WHITE, 3)
	for t in TANKS:  # incubation tanks, each with a sleeper's shadow
		k.prism(Mats.flat(Color(0.12, 0.18, 0.16)), Vector3(t[0], 0, t[1]), 1.7, 1.7, 0.8, 10, true)
		k.prism(Mats.flat(Color(0.3, 0.75, 0.4), 0.7), Vector3(t[0], 0.8, t[1]), 1.3, 1.3, 4.2, 10, true)
		k.cbox(Mats.flat(Color(0.05, 0.12, 0.07)), Vector3(t[0] - signf(t[0]) * 1.28, 2.7, t[1]), Vector3(0.1, 2.2, 0.7), Color.WHITE)
		k.prism(Mats.flat(Color(0.12, 0.18, 0.16)), Vector3(t[0], 5.0, t[1]), 1.6, 0.7, 1.0, 10)
	# the compound eye on the far wall
	for ring in 4:
		var n := 1 if ring == 0 else ring * 6
		for i in n:
			var a := TAU * i / n
			var c := Vector3(cos(a) * ring * 1.5, 5.0 + sin(a) * ring * 1.15, -29.3)
			for j in 6:
				var u := TAU * j / 6.0
				var v := TAU * (j + 1) / 6.0
				k.tube(lit, c + Vector3(cos(u), sin(u), 0) * 0.66, c + Vector3(cos(v), sin(v), 0) * 0.66, 0.07, amber if (ring + i) % 2 == 0 else sap, 3)
	for x in [-1.2, 1.2]:  # the way out
		k.tube(lit, Vector3(x, 0, 29.4), Vector3(x, 3.4, 29.4), 0.12, sap)
	k.tube(lit, Vector3(-1.2, 3.4, 29.4), Vector3(1.2, 3.4, 29.4), 0.12, sap)
	for i in LAMPS.size():
		k.prism(Mats.flat(Color(0.14, 0.18, 0.2)), LAMPS[i] - Vector3(0, 0.2, 0), 0.6, 0.35, 1.5, 8, true)
	var mi := k.attach(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in LAMPS.size():
		_lamp(i)
	_doorway()

func _lamp(i: int) -> void:
	for bright in [false, true]:
		var k := MeshKit.new()
		var col: Color = LAMP_COLOURS[i] if bright else LAMP_COLOURS[i].darkened(0.72)
		var mat := Mats.flat(col, 1.0 if bright else 0.15)
		k.prism(mat, Vector3(0, 1.3, 0), 0.25, 0.55, 0.55, 8)
		k.prism(mat, Vector3(0, 1.85, 0), 0.55, 0.05, 0.7 if bright else 0.5, 8)
		var n := Node3D.new()
		n.position = LAMPS[i] - Vector3(0, 0.2, 0)
		add_child(n)
		if bright:
			k.prism(mat, Vector3(0, 2.9, 0), 0.16, 0.16, 6.0, 6)
		k.attach(n, false)
		n.visible = not bright
		if bright:
			_lit.append(n)

func light(i: int, on: bool) -> void:
	_lit[i].visible = on

func is_lit(i: int) -> bool:
	return _lit[i].visible

## The frame outside, among the tanks of the old laboratory.
func _doorway() -> void:
	var k := MeshKit.new()
	var glow := Mats.vglow()
	var sap := Color(0.55, 1.0, 0.45)
	for x in [-1.5, 1.5]:
		k.box(Mats.flat(Color(0.14, 0.18, 0.16)), Vector3(x, 1.8, -1.2), Vector3(0.6, 3.6, 0.8), null, Vector2(1, 2))
		k.cbox(glow, Vector3(x, 1.8, -0.77), Vector3(0.14, 3.4, 0.05), sap)
	k.box(Mats.flat(Color(0.14, 0.18, 0.16)), Vector3(0, 3.9, -1.2), Vector3(3.6, 0.6, 0.8), null, Vector2(2, 1))
	k.cbox(glow, Vector3(0, 3.9, -0.77), Vector3(3.2, 0.14, 0.05), sap)
	k.cbox(Mats.flat(Color(0.02, 0.05, 0.03)), Vector3(0, 1.8, -1.45), Vector3(2.4, 3.6, 0.1), Color.WHITE)
	var n := Node3D.new()
	add_child(n)
	n.position = DOOR - ORIGIN - Vector3(0, 0.3, 0)
	k.attach(n, false)
