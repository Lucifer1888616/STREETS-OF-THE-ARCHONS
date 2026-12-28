class_name Lattice
extends Node3D
## The Dominion's lattice beneath the Ring Array: seven thrones and the three anchors that hold
## its hold on the city. Stands far off the map like the other interiors.

const ORIGIN := Vector3(-4600, 300, -2300)
const HALF := 30.0
const ENTRY := Vector3(0, 0.2, 21.5)
const DOOR := Vector3(3504, 0.3, -1946)   # at the foot of the Saturnian Ring Array
const CORES := [Vector3(-20, 0.2, -4), Vector3(20, 0.2, -4), Vector3(0, 0.2, -10)]
const THRONES := [Vector3(-21, 0.2, 6), Vector3(-19, 0.2, -10), Vector3(-11, 0.2, -20), Vector3(0, 0.2, -23),
	Vector3(11, 0.2, -20), Vector3(19, 0.2, -10), Vector3(21, 0.2, 6)]
const NAMES := ["MNEMOS", "ARGUS", "TEKTON", "HERMENEUS", "CONTINUUM", "KRITON", "NULL-THRONE"]

var cores: Array[Node3D] = []
var bodies: Array[StaticBody3D] = []
var health: Array[float] = []
var _awake: Array[Node3D] = []

static func at(local: Vector3) -> Vector3:
	return ORIGIN + local

static func contains(p: Vector3) -> bool:
	return Vault.contains(p) and p.z < -1150.0 and p.z > -3450.0

func _ready() -> void:
	position = ORIGIN
	var k := MeshKit.new()
	var floor_mat := Mats.flat(Color(0.46, 0.43, 0.5))  # pale, so that shadows read
	var wall := Mats.flat(Color(0.08, 0.07, 0.11), 0.3)
	k.box(floor_mat, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), null, Vector2(8, 8), true)
	var h := HALF + 0.5
	k.quad(wall, Vector3(-h, 10.4, -h), Vector3(h, 10.4, -h), Vector3(h, 10.4, h), Vector3(-h, 10.4, h), Vector2(1, 1), Color.WHITE, Color.WHITE, true)
	for side in [-1.0, 1.0]:
		k.box(wall, Vector3(side * h, 5, 0), Vector3(1, 11, HALF * 2), null, Vector2(8, 5), true)
		k.box(wall, Vector3(0, 5, side * h), Vector3(HALF * 2, 11, 1), null, Vector2(8, 5), true)
	var lit := Mats.vglow()
	var gold := Color(0.95, 0.75, 0.3)
	var pale := Color(0.75, 0.8, 0.95)
	# the lattice itself: a grid of light on the walls
	for i in range(-28, 29, 7):
		for wall_z in [-HALF + 0.08]:
			k.cbox(lit, Vector3(i, 5, wall_z), Vector3(0.07, 10, 0.05), pale.darkened(0.45))
		for x in [-HALF + 0.08, HALF - 0.08]:
			k.cbox(lit, Vector3(x, 5, i), Vector3(0.05, 10, 0.07), pale.darkened(0.45))
	for y in [2.5, 5.0, 7.5]:
		k.cbox(lit, Vector3(0, y, -HALF + 0.08), Vector3(HALF * 2, 0.07, 0.05), pale.darkened(0.45))
		for x in [-HALF + 0.08, HALF - 0.08]:
			k.cbox(lit, Vector3(x, y, 0), Vector3(0.05, 0.07, HALF * 2), pale.darkened(0.45))
	for r in [7.0, 9.0, 14.0]:  # Saturn's rings, laid on the floor
		for i in 56:
			var a := TAU * i / 56.0
			var b := TAU * (i + 1) / 56.0
			k.tube(lit, Vector3(cos(a) * r, 0.03, sin(a) * r - 4.0), Vector3(cos(b) * r, 0.03, sin(b) * r - 4.0), 0.07, gold.darkened(0.2), 3)
	for x in [-1.2, 1.2]:  # the way out
		k.tube(lit, Vector3(x, 0, 29.4), Vector3(x, 3.4, 29.4), 0.12, gold)
	k.tube(lit, Vector3(-1.2, 3.4, 29.4), Vector3(1.2, 3.4, 29.4), 0.12, gold)
	for p in THRONES:  # high-backed seats with nobody in them
		var turn := Basis(Vector3.UP, atan2(-p.x, -p.z - 4.0))
		var seat := Mats.flat(Color(0.5, 0.45, 0.6), 0.2)
		k.cbox(seat, p + Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 1.4), Color.WHITE, turn)
		k.cbox(seat, p + Vector3(0, 2.0, 0) + turn * Vector3(0, 0, -0.65), Vector3(1.8, 3.6, 0.25), Color.WHITE, turn)
		k.solid(p + Vector3(0, 1.0, 0), Vector3(1.6, 2.0, 1.4))
	var mi := k.attach(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in THRONES.size():
		var e := MeshKit.new()
		e.prism(Mats.flat(Color(1.0, 0.8, 0.35), 1.0), Vector3.ZERO, 0.05, 0.5, 0.7, 6)
		e.prism(Mats.flat(Color(1.0, 0.8, 0.35), 1.0), Vector3(0, 0.7, 0), 0.5, 0.05, 0.7, 6)
		var n := Node3D.new()
		n.position = THRONES[i] + Vector3(0, 1.4, 0)
		add_child(n)
		e.attach(n, false)
		n.visible = false
		_awake.append(n)
		var l := Label3D.new()
		l.text = NAMES[i]
		l.font_size = 64
		l.outline_size = 14
		l.pixel_size = 0.008
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = THRONES[i] + Vector3(0, 4.6, 0)
		add_child(l)
	for i in CORES.size():
		var body := StaticBody3D.new()
		body.position = CORES[i]
		body.set_meta("core", i)
		add_child(body)
		bodies.append(body)
		cores.append(Studio.dress_core(body, Color(1.0, 0.75, 0.25)))
		health.append(Studio.CORE_HEALTH)
	_doorway()
	set_anchors(false)

func set_heard(i: int, on: bool) -> void:
	_awake[i].visible = on

## The anchors stand only while there is work to do on them.
func set_anchors(on: bool) -> void:
	for i in cores.size():
		bodies[i].visible = on
		bodies[i].process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func reset_cores() -> void:
	for i in cores.size():
		health[i] = Studio.CORE_HEALTH
		cores[i].scale = Vector3.ONE

func hit_core(i: int, amount: float) -> bool:
	if health[i] <= 0.0:
		return false
	health[i] -= amount
	if health[i] > 0.0:
		return false
	create_tween().tween_property(cores[i], "scale", Vector3(1.0, 0.12, 1.0), 0.35)
	return true

func _doorway() -> void:
	var k := MeshKit.new()
	var glow := Mats.vglow()
	var gold := Color(0.95, 0.75, 0.3)
	for x in [-1.5, 1.5]:
		k.box(Mats.flat(Color(0.16, 0.15, 0.2)), Vector3(x, 1.8, -1.2), Vector3(0.6, 3.6, 0.8), null, Vector2(1, 2))
		k.cbox(glow, Vector3(x, 1.8, -0.77), Vector3(0.14, 3.4, 0.05), gold)
	k.box(Mats.flat(Color(0.16, 0.15, 0.2)), Vector3(0, 3.9, -1.2), Vector3(3.6, 0.6, 0.8), null, Vector2(2, 1))
	k.cbox(glow, Vector3(0, 3.9, -0.77), Vector3(3.2, 0.14, 0.05), gold)
	k.cbox(Mats.flat(Color(0.02, 0.02, 0.04)), Vector3(0, 1.8, -1.45), Vector3(2.4, 3.6, 0.1), Color.WHITE)
	var n := Node3D.new()
	add_child(n)
	n.position = DOOR - ORIGIN - Vector3(0, 0.3, 0)
	k.attach(n, false)
