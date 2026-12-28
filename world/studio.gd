class_name Studio
extends Node3D
## The Covenant's broadcast studio beneath the Black Cube. Like the cistern it stands far off the
## map and high up, and is entered through a door with a fade.

const ORIGIN := Vector3(-4600, 300, -4600)
const HALF := 30.0
const ENTRY := Vector3(0, 0.2, 21.5)
const DOOR := Vector3(2928, 0.3, -2708)   # outside, at the foot of the Black Cube
const CORES := [Vector3(-21, 0.2, -20), Vector3(21, 0.2, -20), Vector3(0, 0.2, -9)]
const CORE_HEALTH := 90.0
# low screens to hide behind: centre x, centre z, width, depth
const SCREENS := [[-12.0, 10.0, 10.0, 0.6], [10.0, 9.0, 12.0, 0.6], [-4.0, -4.0, 0.6, 8.0],
	[14.0, -5.0, 10.0, 0.6], [-16.0, -6.0, 8.0, 0.6], [0.0, -17.0, 12.0, 0.6]]

var cores: Array[Node3D] = []
var health: Array[float] = []

static func at(local: Vector3) -> Vector3:
	return ORIGIN + local

static func contains(p: Vector3) -> bool:
	return Vault.contains(p) and p.z < -3450.0

func _ready() -> void:
	position = ORIGIN
	var k := MeshKit.new()
	var floor_mat := Mats.flat(Color(0.14, 0.1, 0.22))
	var wall := Mats.make("metal", Color(0.55, 0.36, 0.85))
	k.box(floor_mat, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), null, Vector2(8, 8), true)
	var h := HALF + 0.5
	k.quad(floor_mat, Vector3(-h, 9.98, -h), Vector3(h, 9.98, -h), Vector3(h, 9.98, h), Vector3(-h, 9.98, h),
		Vector2(8, 8), Color(0.6, 0.55, 0.7), Color(0.6, 0.55, 0.7), true)
	for side in [-1.0, 1.0]:
		k.box(wall, Vector3(side * h, 5, 0), Vector3(1, 11, HALF * 2), null, Vector2(8, 5), true)
		k.box(wall, Vector3(0, 5, side * h), Vector3(HALF * 2, 11, 1), null, Vector2(8, 5), true)
	var lit := Mats.vglow()
	var violet := Color(0.66, 0.3, 1.0)
	var bone := Color(0.93, 0.9, 0.8)
	# taped floor marks and a raised stage, so distance can be judged
	var tape := Mats.flat(Color(0.42, 0.3, 0.66), 0.2)
	for i in 11:
		var t := -25.0 + i * 5.0
		k.cbox(tape, Vector3(t, 0.02, 0), Vector3(0.12, 0.02, HALF * 2 - 1), Color.WHITE)
		k.cbox(tape, Vector3(0, 0.025, t), Vector3(HALF * 2 - 1, 0.02, 0.12), Color.WHITE)
	k.cbox(Mats.flat(Color(0.3, 0.08, 0.22)), Vector3(0, 0.05, -24.0), Vector3(30.0, 0.05, 9.0), Color.WHITE)
	k.cbox(lit, Vector3(0, 0.08, -19.4), Vector3(30.0, 0.04, 0.3), Color(0.96, 0.72, 0.12))
	for s in SCREENS:
		k.box(Mats.flat(Color(0.34, 0.2, 0.56)), Vector3(s[0], 0.75, s[1]), Vector3(s[2], 1.5, s[3]), null, Vector2(4, 2), true)
		k.cbox(lit, Vector3(s[0], 1.54, s[1]), Vector3(s[2], 0.08, s[3]), violet)
	# the wall of screens: one great eye, repeated
	for x in [-18.0, -6.0, 6.0, 18.0]:
		k.cbox(Mats.flat(Color(0.07, 0.04, 0.14)), Vector3(x, 5.0, -29.4), Vector3(10.0, 5.6, 0.15), Color.WHITE)
		for i in 20:
			var a := TAU * i / 20.0
			var b := TAU * (i + 1) / 20.0
			k.tube(lit, Vector3(x + cos(a) * 3.6, 5.0 + sin(a) * 1.7, -29.2), Vector3(x + cos(b) * 3.6, 5.0 + sin(b) * 1.7, -29.2), 0.12, bone, 4)
			k.tube(lit, Vector3(x + cos(a) * 1.0, 5.0 + sin(a) * 1.0, -29.2), Vector3(x + cos(b) * 1.0, 5.0 + sin(b) * 1.0, -29.2), 0.2, violet, 4)
	# lighting rig and the script terminal
	for z in [-20.0, -6.0, 8.0]:
		k.tube(lit, Vector3(-HALF, 9.2, z), Vector3(HALF, 9.2, z), 0.1, bone)
		for x in [-20.0, -10.0, 0.0, 10.0, 20.0]:
			k.prism(lit, Vector3(x, 8.4, z), 0.5, 0.15, 0.7, 8)
	k.box(Mats.flat(Color(0.2, 0.16, 0.3)), Vector3(0, 0.6, -26.5), Vector3(3.0, 1.2, 1.2), null, Vector2(2, 2), true)
	k.cbox(lit, Vector3(0, 1.7, -26.7), Vector3(2.0, 1.0, 0.1), Color(0.3, 0.95, 1.0))
	for x in [-1.2, 1.2]:  # the way out
		k.tube(lit, Vector3(x, 0, 29.4), Vector3(x, 3.4, 29.4), 0.12, Color(0.3, 0.95, 1.0))
	k.tube(lit, Vector3(-1.2, 3.4, 29.4), Vector3(1.2, 3.4, 29.4), 0.12, Color(0.3, 0.95, 1.0))
	var mi := k.attach(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in CORES.size():
		_core(i)
	_doorway()

## The frame at the foot of the Cube, so the way in can be found without a marker.
func _doorway() -> void:
	var k := MeshKit.new()
	var glow := Mats.vglow()
	var violet := Color(0.66, 0.3, 1.0)
	for x in [-1.5, 1.5]:
		k.box(Mats.flat(Color(0.14, 0.1, 0.2)), Vector3(x, 1.8, -1.2), Vector3(0.6, 3.6, 0.8), null, Vector2(1, 2))
		k.cbox(glow, Vector3(x, 1.8, -0.77), Vector3(0.14, 3.4, 0.05), violet)
	k.box(Mats.flat(Color(0.14, 0.1, 0.2)), Vector3(0, 3.9, -1.2), Vector3(3.6, 0.6, 0.8), null, Vector2(2, 1))
	k.cbox(glow, Vector3(0, 3.9, -0.77), Vector3(3.2, 0.14, 0.05), violet)
	k.cbox(Mats.flat(Color(0.03, 0.02, 0.07)), Vector3(0, 1.8, -1.45), Vector3(2.4, 3.6, 0.1), Color.WHITE)
	var n := Node3D.new()
	add_child(n)
	n.position = DOOR - ORIGIN - Vector3(0, 0.3, 0)
	k.attach(n, false)

## A transmitter: a column of rings that can be shot to pieces.
func _core(i: int) -> void:
	var body := StaticBody3D.new()
	body.position = CORES[i]
	body.set_meta("core", i)
	add_child(body)
	cores.append(dress_core(body, Color(0.9, 0.25, 1.0)))
	health.append(CORE_HEALTH)

static func dress_core(body: StaticBody3D, ring: Color) -> Node3D:
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 3.2
	shape.shape = cyl
	shape.position.y = 1.6
	body.add_child(shape)
	var look := Node3D.new()
	body.add_child(look)
	var k := MeshKit.new()
	k.prism(Mats.flat(Color(0.82, 0.84, 0.95), 0.3), Vector3.ZERO, 0.5, 0.3, 3.2, 8)
	for j in 4:
		for s in 12:
			var a := TAU * s / 12.0
			var b := TAU * (s + 1) / 12.0
			var r := 0.95 - j * 0.14
			k.tube(Mats.vglow(), Vector3(cos(a) * r, 0.7 + j * 0.7, sin(a) * r), Vector3(cos(b) * r, 0.7 + j * 0.7, sin(b) * r), 0.09, ring, 4)
	k.attach(look, false)
	return look

func reset_cores() -> void:
	for i in cores.size():
		health[i] = CORE_HEALTH
		cores[i].scale = Vector3.ONE

## Returns true when this shot is the one that breaks it.
func hit_core(i: int, amount: float) -> bool:
	if health[i] <= 0.0:
		return false
	health[i] -= amount
	if health[i] > 0.0:
		return false
	create_tween().tween_property(cores[i], "scale", Vector3(1.0, 0.12, 1.0), 0.35)
	return true
