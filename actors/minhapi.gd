class_name MinHapi
extends Node3D
## Min-Hapi: seven arms, Osirian-green skin, golden eyes, long black hair, Atef crown, white linen.

const ARMS := 7
var arms: Array[Node3D] = []
var _t := 0.0

func _ready() -> void:
	var green := Color(0.13, 0.55, 0.34)
	var linen := Color(0.95, 0.93, 0.86)
	var gold := Color(0.96, 0.74, 0.2)
	var lapis := Color(0.1, 0.18, 0.6)
	var turq := Color(0.15, 0.75, 0.7)
	var black := Color(0.03, 0.03, 0.04)
	var P := Humanoid.part
	# linen sheath and sash
	P.call(self, Vector3(0.62, 1.0, 0.42), Vector3(0, 0.5, 0), linen, 0.12, 1.0)
	P.call(self, Vector3(0.4, 0.14, 0.28), Vector3(0, 1.05, 0), gold, 0.3)
	P.call(self, Vector3(0.1, 0.8, 0.03), Vector3(0, 0.6, -0.22), lapis, 0.2)
	P.call(self, Vector3(0.46, 0.55, 0.24), Vector3(0, 1.38, 0), green, 0.12, 0.7)
	P.call(self, Vector3(0.4, 0.3, 0.26), Vector3(0, 1.3, 0), linen, 0.12, 0.85)
	# broad collar
	for i in 3:
		P.call(self, Vector3(0.44 - i * 0.07, 0.045, 0.29), Vector3(0, 1.64 - i * 0.05, 0), [gold, turq, lapis][i], 0.35)
	# head
	P.call(self, Vector3(0.1, 0.12, 0.1), Vector3(0, 1.72, 0), green, 0.12)
	P.call(self, Vector3(0.22, 0.27, 0.22), Vector3(0, 1.9, 0), green, 0.15, 0.78)
	for sx in [-0.052, 0.052]:
		P.call(self, Vector3(0.045, 0.024, 0.012), Vector3(sx, 1.92, -0.113), gold, 1.0)
	P.call(self, Vector3(0.3, 0.62, 0.1), Vector3(0, 1.73, 0.13), black)
	for sx in [-0.14, 0.14]:
		P.call(self, Vector3(0.07, 0.5, 0.14), Vector3(sx, 1.77, 0.02), black)
	P.call(self, Vector3(0.25, 0.05, 0.25), Vector3(0, 2.05, 0), gold, 0.4)
	# Atef: white crown flanked by two plumes, on rams' horns, with a solar disk
	P.call(self, Vector3(0.09, 0.42, 0.09), Vector3(0, 2.3, 0), linen, 0.3, 2.0)
	P.call(self, Vector3(0.09, 0.08, 0.09), Vector3(0, 2.55, 0), gold, 0.6)
	for sx in [-1.0, 1.0]:
		P.call(self, Vector3(0.09, 0.44, 0.04), Vector3(sx * 0.13, 2.3, 0), turq, 0.35, 0.6)
		P.call(self, Vector3(0.22, 0.04, 0.05), Vector3(sx * 0.2, 2.07, 0), gold, 0.4)
	# golden solar disk behind the head
	var k := MeshKit.new()
	var disk := Mats.flat(Color(1.0, 0.78, 0.25), 0.55)
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		var c := Vector3(0, 1.95, 0.22)
		var p0 := c + Vector3(cos(a0), sin(a0), 0) * 0.55
		var p1 := c + Vector3(cos(a1), sin(a1), 0) * 0.55
		k.tri(disk, c, p0, p1)
		k.tri(disk, c, p1, p0)
	k.attach(self, false)
	# seven arms: three pairs and one raised from behind
	var layout := [[-1, 1.56, 2.2], [1, 1.56, -2.2], [-1, 1.48, 1.35], [1, 1.48, -1.35],
		[-1, 1.38, 0.5], [1, 1.38, -0.5], [0, 1.6, PI]]
	for d in layout:
		var j := Humanoid.joint(self, Vector3(d[0] * 0.24, d[1], 0.1 if d[0] == 0 else 0.0))
		j.rotation.z = -d[2]
		if d[0] == 0:
			j.position = Vector3(0, 1.62, 0.19)
			j.rotation = Vector3(0, 0, PI)
		var length := 1.55 if d[0] == 0 else 1.0  # the seventh rises above the crown
		P.call(j, Vector3(0.085, 0.36 * length, 0.085), Vector3(0, -0.18 * length, 0), green, 0.14)
		P.call(j, Vector3(0.07, 0.34 * length, 0.07), Vector3(0, -0.52 * length, 0), green, 0.14)
		P.call(j, Vector3(0.095, 0.05, 0.095), Vector3(0, -0.36 * length, 0), gold, 0.4)
		P.call(j, Vector3(0.085, 0.04, 0.085), Vector3(0, -0.66 * length, 0), lapis, 0.3)
		P.call(j, Vector3(0.09, 0.12, 0.05), Vector3(0, -0.75 * length, 0), green, 0.18)
		arms.append(j)

func _process(delta: float) -> void:
	_t += delta
	for i in arms.size():
		arms[i].rotation.x = sin(_t * 0.8 + i * 0.9) * 0.08
