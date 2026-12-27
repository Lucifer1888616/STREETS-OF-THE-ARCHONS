class_name Archive
extends Node3D
## The Pleiadian archive under the Sanctuary of Vaelith: one pillar of memory for each of the
## five Terran Wardens. Stands far off the map like the other interiors.

const ORIGIN := Vector3(-4600, 300, 2300)
const HALF := 30.0
const ENTRY := Vector3(0, 0.2, 21.5)
const PILLARS := [Vector3(-16, 0.2, 2), Vector3(-12, 0.2, -12), Vector3(0, 0.2, -17), Vector3(12, 0.2, -12), Vector3(16, 0.2, 2)]
const WARDENS := ["VIGIL-9", "CUSTOS", "MORPHON", "ONEIRON", "MANDATOR"]

var _awake: Array[Node3D] = []

static func door() -> Vector3:
	var p := Vector2(22.0, -4166.0)  # beside the sanctuary
	return Vector3(p.x, maxf(MapData.height(p.x, p.y), 0.0) + 0.3, p.y)

static func at(local: Vector3) -> Vector3:
	return ORIGIN + local

static func contains(p: Vector3) -> bool:
	return Vault.contains(p) and p.z > 1150.0 and p.z < 3450.0

func _ready() -> void:
	position = ORIGIN
	var k := MeshKit.new()
	var floor_mat := Mats.flat(Color(0.12, 0.16, 0.34))
	var wall := Mats.flat(Color(0.07, 0.09, 0.24), 0.25)
	k.box(floor_mat, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), null, Vector2(8, 8), true)
	var h := HALF + 0.5
	# boxes have no undersides, so the night overhead is its own face
	var h2 := HALF + 0.5
	var dome := Mats.flat(Color(0.02, 0.03, 0.1), 0.35)
	k.quad(dome, Vector3(-h2, 10.4, -h2), Vector3(h2, 10.4, -h2), Vector3(h2, 10.4, h2), Vector3(-h2, 10.4, h2),
		Vector2(1, 1), Color.WHITE, Color.WHITE, true)
	for side in [-1.0, 1.0]:
		k.box(wall, Vector3(side * h, 5, 0), Vector3(1, 11, HALF * 2), null, Vector2(8, 5), true)
		k.box(wall, Vector3(0, 5, side * h), Vector3(HALF * 2, 11, 1), null, Vector2(8, 5), true)
	var lit := Mats.vglow()
	var star := Color(0.86, 0.92, 1.0)
	var sky := Color(0.35, 0.75, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 220:
		k.cbox(lit, Vector3(rng.randf_range(-HALF, HALF), 10.3, rng.randf_range(-HALF, HALF)), Vector3.ONE * rng.randf_range(0.05, 0.16), star)
	for i in 260:  # a sky painted all round, with no ceiling in it
		var side := rng.randi() % 3
		var u := rng.randf_range(-HALF + 1.0, HALF - 1.0)
		var y := rng.randf_range(1.0, 10.0)
		var at_wall := Vector3(u, y, -HALF + 0.05) if side == 0 else Vector3((HALF - 0.05) * (1.0 if side == 1 else -1.0), y, u)
		k.cbox(lit, at_wall, Vector3.ONE * rng.randf_range(0.06, 0.18), star)
	for r in [6.0, 12.0, 22.0]:  # orbits on the floor
		for i in 48:
			var a := TAU * i / 48.0
			var b := TAU * (i + 1) / 48.0
			k.tube(lit, Vector3(cos(a) * r, 0.03, sin(a) * r), Vector3(cos(b) * r, 0.03, sin(b) * r), 0.05, sky.darkened(0.3), 3)
	for p in PILLARS:
		k.prism(Mats.flat(Color(0.55, 0.62, 0.8), 0.2), p - Vector3(0, 0.2, 0), 1.0, 0.7, 1.2, 6, true)
	for x in [-1.2, 1.2]:  # the way out
		k.tube(lit, Vector3(x, 0, 29.4), Vector3(x, 3.4, 29.4), 0.12, sky)
	k.tube(lit, Vector3(-1.2, 3.4, 29.4), Vector3(1.2, 3.4, 29.4), 0.12, sky)
	var mi := k.attach(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in PILLARS.size():
		_pillar(i)
	_doorway()

func _pillar(i: int) -> void:
	for awake in [false, true]:
		var k := MeshKit.new()
		var col := Color(1.0, 0.82, 0.35) if awake else Color(0.3, 0.7, 1.0)
		var mat := Mats.flat(col, 1.0)
		k.prism(mat, Vector3(0, 1.7, 0), 0.05, 0.6, 0.9, 6)
		k.prism(mat, Vector3(0, 2.6, 0), 0.6, 0.05, 0.9, 6)
		if not awake:
			k.prism(mat, Vector3(0, 3.6, 0), 0.05, 0.05, 6.0, 5)
		var n := Node3D.new()
		n.position = PILLARS[i] - Vector3(0, 0.2, 0)
		add_child(n)
		k.attach(n, false)
		n.visible = not awake
		if awake:
			_awake.append(n)
		else:
			var l := Label3D.new()
			l.text = WARDENS[i]
			l.font_size = 72
			l.outline_size = 16
			l.pixel_size = 0.008
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.position = PILLARS[i] + Vector3(0, 4.2, 0)
			add_child(l)

func set_heard(i: int, on: bool) -> void:
	_awake[i].visible = on
	_awake[i].get_parent().get_child(_awake[i].get_index() - 1).visible = not on

## A ring of standing light beside the sanctuary.
func _doorway() -> void:
	var k := MeshKit.new()
	var glow := Mats.vglow()
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		k.tube(glow, Vector3(cos(a) * 2.0, 2.2 + sin(a) * 2.0, -1.0), Vector3(cos(b) * 2.0, 2.2 + sin(b) * 2.0, -1.0), 0.16, Color(0.45, 0.8, 1.0), 5)
	var n := Node3D.new()
	add_child(n)
	n.position = door() - ORIGIN - Vector3(0, 0.3, 0)
	k.attach(n, false)
