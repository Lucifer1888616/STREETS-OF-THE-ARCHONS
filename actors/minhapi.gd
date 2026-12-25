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
	var black := Color(0.03, 0.03, 0.045)
	var P := func(x: float, y: float, z := 0.0) -> Vector3: return Vector3(x, y, z)
	var matte := Mats.vcol()
	var lit := Mats.flat(Color.WHITE, 0.22)  # gentle: full glow washes gold out to white
	var k := MeshKit.new()
	# pleated linen sheath, flaring at the hem, with sash and apron
	k.loft(matte, [[P.call(0, 0.02), 0.33, 0.25, linen.darkened(0.1)], [P.call(0, 0.35), 0.26, 0.2, linen],
		[P.call(0, 0.75), 0.24, 0.17, linen], [P.call(0, 1.0), 0.17, 0.125, linen]], 16, false)
	k.loft(lit, [[P.call(0, 0.99), 0.18, 0.135, gold], [P.call(0, 1.08), 0.172, 0.128, gold]], 16, false)
	k.cbox(lit, P.call(0, 0.67, -0.215), Vector3(0.11, 0.66, 0.02), lapis, Basis(Vector3.RIGHT, 0.09))
	for i in 5:
		k.cbox(lit, P.call(0, 0.42 + i * 0.13, -0.245 + i * 0.012), Vector3(0.12, 0.028, 0.02), gold, Basis(Vector3.RIGHT, 0.09))
	# torso
	k.loft(matte, [[P.call(0, 1.07), 0.14, 0.1, green], [P.call(0, 1.22), 0.125, 0.092, green],
		[P.call(0, 1.42), 0.195, 0.12, green], [P.call(0, 1.56), 0.21, 0.11, green], [P.call(0, 1.66), 0.07, 0.065, green]], 14)
	k.loft(matte, [[P.call(0, 1.3), 0.162, 0.118, linen], [P.call(0, 1.45), 0.202, 0.128, linen]], 14, false)
	# broad collar in three courses
	var courses := [[1.66, 0.075, 0.07], [1.625, 0.135, 0.105], [1.585, 0.185, 0.13], [1.545, 0.225, 0.143]]
	for i in 3:
		var col: Color = [gold, turq, lapis][i]
		k.loft(lit, [[P.call(0, courses[i + 1][0]), courses[i + 1][1], courses[i + 1][2], col], [P.call(0, courses[i][0]), courses[i][1], courses[i][2], col]], 16, false)
	# neck and head
	k.loft(matte, [[P.call(0, 1.64), 0.052, 0.052, green], [P.call(0, 1.76), 0.048, 0.048, green]], 10, false)
	k.loft(matte, [[P.call(0, 1.75, -0.012), 0.045, 0.056, green], [P.call(0, 1.8, -0.008), 0.078, 0.088, green],
		[P.call(0, 1.87), 0.098, 0.106, green], [P.call(0, 1.95), 0.098, 0.108, green], [P.call(0, 2.02, 0.008), 0.064, 0.074, green]], 14)
	for sx in [-0.04, 0.04]:
		k.cbox(lit, P.call(sx, 1.89, -0.104), Vector3(0.042, 0.018, 0.012), gold)
		k.cbox(matte, P.call(sx, 1.89, -0.111), Vector3(0.012, 0.018, 0.004), black)
		k.cbox(matte, P.call(sx * 1.55, 1.888, -0.103), Vector3(0.035, 0.006, 0.008), black)  # kohl
		k.cbox(matte, P.call(sx, 1.918, -0.105), Vector3(0.052, 0.009, 0.008), black)
	k.cbox(matte, P.call(0, 1.855, -0.11), Vector3(0.016, 0.052, 0.022), green.darkened(0.08))
	k.cbox(matte, P.call(0, 1.805, -0.092), Vector3(0.05, 0.012, 0.01), green.darkened(0.4))
	# long black hair with gold-bound lappets
	k.loft(matte, [[P.call(0, 1.3, 0.14), 0.17, 0.04, black], [P.call(0, 1.7, 0.1), 0.16, 0.07, black], [P.call(0, 1.95, 0.045), 0.125, 0.1, black], [P.call(0, 2.035, 0.02), 0.085, 0.09, black]], 12)
	for sx in [-1.0, 1.0]:
		k.loft(matte, [[P.call(sx * 0.135, 1.54, -0.075), 0.03, 0.025, black], [P.call(sx * 0.122, 1.75, -0.02), 0.04, 0.045, black], [P.call(sx * 0.098, 1.96, 0.02), 0.028, 0.06, black]], 8)
		for y in [1.57, 1.63]:
			k.loft(lit, [[P.call(sx * 0.133, y, -0.068), 0.035, 0.032, gold], [P.call(sx * 0.131, y + 0.025, -0.062), 0.036, 0.033, gold]], 8, false)
	# Atef crown: white hedjet, two plumes, ram horns, uraeus
	k.loft(lit, [[P.call(0, 2.02), 0.092, 0.092, gold], [P.call(0, 2.06), 0.09, 0.09, gold]], 14, false)
	k.loft(lit, [[P.call(0, 2.05), 0.082, 0.082, linen], [P.call(0, 2.2), 0.088, 0.088, linen], [P.call(0, 2.42), 0.048, 0.048, linen], [P.call(0, 2.52), 0.028, 0.028, linen], [P.call(0, 2.55), 0.042, 0.042, gold], [P.call(0, 2.6), 0.012, 0.012, gold]], 14)
	for sx in [-1.0, 1.0]:
		var plume := [[2.06, 0.12, 0.035], [2.2, 0.128, 0.052], [2.36, 0.12, 0.05], [2.48, 0.11, 0.038], [2.56, 0.092, 0.014]]
		for i in plume.size() - 1:
			var col: Color = turq if i % 2 == 0 else lapis
			k.loft(lit, [[P.call(sx * plume[i][1], plume[i][0]), plume[i][2], 0.012, col], [P.call(sx * plume[i + 1][1], plume[i + 1][0]), plume[i + 1][2], 0.012, col]], 8, false)
		var horn := [P.call(sx * 0.07, 2.06), P.call(sx * 0.19, 2.085), P.call(sx * 0.28, 2.06), P.call(sx * 0.34, 2.1)]
		for i in 3:
			k.tube(lit, horn[i], horn[i + 1], 0.022 - i * 0.006, gold)
	k.tube(lit, P.call(0, 2.05, -0.095), P.call(0, 2.13, -0.105), 0.013, gold)
	k.cbox(lit, P.call(0, 2.14, -0.108), Vector3(0.035, 0.032, 0.02), turq)
	# golden solar disk with rays
	var c := Vector3(0, 1.95, 0.22)
	for i in 40:
		var a0 := TAU * i / 40.0
		var a1 := TAU * (i + 1) / 40.0
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		var inner := Color(1.0, 0.84, 0.35)
		var rim := Color(0.93, 0.55, 0.12)
		for face in [[c, c + d0 * 0.5, c + d1 * 0.5, inner], [c + d0 * 0.5, c + d0 * 0.56, c + d1 * 0.5, rim], [c + d0 * 0.56, c + d1 * 0.56, c + d1 * 0.5, rim]]:
			k.tri(lit, face[0], face[1], face[2], face[3])
			k.tri(lit, face[0], face[2], face[1], face[3])
	k.attach(self, false)
	# seven arms: three pairs and one raised from behind
	var layout := [[-1, 1.56, 2.2], [1, 1.56, -2.2], [-1, 1.48, 1.35], [1, 1.48, -1.35],
		[-1, 1.38, 0.5], [1, 1.38, -0.5], [0, 1.6, PI]]
	for d in layout:
		var j := Humanoid.joint(self, Vector3(d[0] * 0.2, d[1], 0.09 if d[0] == 0 else 0.0))
		j.rotation.z = -d[2]
		if d[0] == 0:
			j.position = Vector3(0, 1.62, 0.19)
			j.rotation = Vector3(0, 0, PI)
		var n := 1.55 if d[0] == 0 else 1.0  # the seventh rises above the crown
		var a := MeshKit.new()
		a.loft(matte, [[Vector3(0, -0.72 * n, 0), 0.026, 0.022, green], [Vector3(0, -0.5 * n, 0), 0.04, 0.038, green],
			[Vector3(0, -0.36 * n, 0), 0.035, 0.035, green], [Vector3(0, -0.18 * n, 0), 0.05, 0.048, green], [Vector3(0, 0.03, 0), 0.05, 0.05, green]], 10)
		for band in [[-0.22, 0.055, gold], [-0.62, 0.037, gold], [-0.67, 0.036, lapis]]:
			a.loft(lit, [[Vector3(0, band[0] * n - 0.025, 0), band[1], band[1], band[2]], [Vector3(0, band[0] * n + 0.025, 0), band[1], band[1], band[2]]], 10, false)
		# open hand: palm, four fingers, thumb
		a.cbox(matte, Vector3(0, -0.77 * n, 0), Vector3(0.072, 0.085, 0.03), green)
		for i in 4:
			a.tube(matte, Vector3(-0.027 + i * 0.018, -0.77 * n - 0.035, 0), Vector3(-0.034 + i * 0.023, -0.77 * n - 0.11, 0), 0.0085, green, 4)
		a.tube(matte, Vector3(0.035, -0.77 * n + 0.01, 0), Vector3(0.075, -0.77 * n - 0.03, 0), 0.01, green, 4)
		a.attach(j, false)
		arms.append(j)

func _process(delta: float) -> void:
	_t += delta
	for i in arms.size():
		arms[i].rotation.x = sin(_t * 0.8 + i * 0.9) * 0.08
