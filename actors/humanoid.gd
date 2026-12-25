class_name Humanoid
extends Node3D
## Low-polygon skinned figure on an 11-bone skeleton with procedural animation.

const BONES := ["hips", "torso", "head", "arm_l", "fore_l", "arm_r", "fore_r", "leg_l", "shin_l", "leg_r", "shin_r"]
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 0, 9]
# joint positions in model space (feet at 0, facing -z)
const JOINT := [Vector3(0, 0.94, 0), Vector3(0, 1.0, 0), Vector3(0, 1.54, 0),
	Vector3(-0.245, 1.47, 0), Vector3(-0.27, 1.17, 0), Vector3(0.245, 1.47, 0), Vector3(0.27, 1.17, 0),
	Vector3(-0.11, 0.91, 0), Vector3(-0.115, 0.5, 0), Vector3(0.11, 0.91, 0), Vector3(0.115, 0.5, 0)]

static var _boxes := {}
static var _bodies := {}  # look -> [ArrayMesh, Skin]

var skeleton: Skeleton3D
var gun: MeshInstance3D
var phase := 0.0
var punch_t := 0.0
var down := 0.0

# ---- static helpers used by props, scrolls and poles ----

static func part(parent: Node3D, size: Vector3, pos: Vector3, col: Color, glow := 0.0, taper := 1.0) -> MeshInstance3D:
	var key := "%s|%s|%.2f|%.2f" % [size, col.to_html(), glow, taper]
	if not _boxes.has(key):
		var k := MeshKit.new()
		var m := Mats.flat(col, glow)
		var h := size * 0.5
		var v := func(x: float, y: float, z: float) -> Vector3:
			var t := 1.0 if y > 0 else taper
			return Vector3(x * h.x * t, y * h.y, z * h.z * t)
		var lo := Color(0.82, 0.82, 0.86)
		for f in [[-1, 1, 1, 1], [1, 1, 1, -1], [1, -1, -1, -1], [-1, -1, -1, 1]]:
			k.quad(m, v.call(f[0], -1, f[1]), v.call(f[2], -1, f[3]), v.call(f[2], 1, f[3]), v.call(f[0], 1, f[1]), Vector2.ONE, lo)
		k.quad(m, v.call(-1, 1, 1), v.call(1, 1, 1), v.call(1, 1, -1), v.call(-1, 1, -1))
		k.quad(m, v.call(-1, -1, -1), v.call(1, -1, -1), v.call(1, -1, 1), v.call(-1, -1, 1), Vector2.ONE, lo, lo)
		_boxes[key] = k.build()
	var mi := MeshInstance3D.new()
	mi.mesh = _boxes[key]
	mi.position = pos
	parent.add_child(mi)
	return mi

static func joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

# ---- skinned body ----

class Skinner:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()

	func vert(p: Vector3, normal: Vector3, col: Color, bone: int, other := -1) -> void:
		v.append(p)
		n.append(normal)
		c.append(col)
		b.append_array([bone, maxi(other, 0), 0, 0])
		w.append_array([1.0 if other < 0 else 0.5, 0.0 if other < 0 else 0.5, 0.0, 0.0])

	## rings bottom to top: [centre, rx, rz, colour, bone, blend_bone]
	func loft(rings: Array, sides := 8, cap_top := true, cap_bottom := true) -> void:
		var at := func(k: int, i: int) -> Array:
			var r: Array = rings[k]
			var a := TAU * (i % sides) / sides
			var p: Vector3 = r[0] + Vector3(cos(a) * r[1], 0, sin(a) * r[2])
			var nn := Vector3(cos(a) / maxf(r[1], 0.001), 0, sin(a) / maxf(r[2], 0.001)).normalized()
			var lo: Array = rings[maxi(k - 1, 0)]
			var hi: Array = rings[mini(k + 1, rings.size() - 1)]
			var dy: float = hi[0].y - lo[0].y
			if absf(dy) > 0.001:
				nn.y = clampf(((lo[1] + lo[2]) - (hi[1] + hi[2])) * 0.5 / dy, -1.5, 1.5)
			return [p, nn.normalized(), r[3], r[4], r[5] if r.size() > 5 else -1]
		for k in rings.size() - 1:
			for i in sides:
				var bl: Array = at.call(k, i + 1)
				var br: Array = at.call(k, i)
				var tr: Array = at.call(k + 1, i)
				var tl: Array = at.call(k + 1, i + 1)
				# a ring takes its colour from itself, so changes of cloth stay crisp
				for q in [bl, tr, br, bl, tl, tr]:
					vert(q[0], q[1], q[2], q[3], q[4])
		for end in [[cap_top, rings.size() - 1, Vector3.UP], [cap_bottom, 0, Vector3.DOWN]]:
			if not end[0]:
				continue
			var r: Array = rings[end[1]]
			for i in sides:
				var a: Array = at.call(end[1], i)
				var bb: Array = at.call(end[1], i + 1)
				if end[2] == Vector3.DOWN:
					var t := a
					a = bb
					bb = t
				vert(r[0], end[2], r[3], r[4])
				vert(a[0], end[2], r[3], r[4])
				vert(bb[0], end[2], r[3], r[4])

	## small flat panel facing -z (or +z when back)
	func panel(x: float, y: float, z: float, sx: float, sy: float, col: Color, bone: int, back := false) -> void:
		var h := Vector3(sx * 0.5, sy * 0.5, 0)
		var o := Vector3(x, y, z)
		var a := o + Vector3(h.x, -h.y, 0)
		var bb := o + Vector3(-h.x, -h.y, 0)
		var cc := o + Vector3(-h.x, h.y, 0)
		var d := o + Vector3(h.x, h.y, 0)
		var pts := [a, cc, bb, a, d, cc]
		if back:
			pts = [a, bb, cc, a, cc, d]
		for p in pts:
			vert(p, Vector3(0, 0, 1 if back else -1), col, bone)

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		var uv := PackedVector2Array()
		uv.resize(v.size())
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_BONES] = b
		arr[Mesh.ARRAY_WEIGHTS] = w
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, Mats.vcol())
		return m

static func _sculpt(look: Dictionary) -> ArrayMesh:
	var skin := Color(look.get("skin", "8a5a3c"))
	var top := Color(look.get("top", "2a7a4a"))
	var pants := Color(look.get("pants", "2b3548"))
	var shoes := Color(look.get("shoes", "e8e4da"))
	var hair := Color(look.get("hair", "14100e"))
	var accent := Color(look.get("accent", "d8b23a"))
	var style: String = look.get("style", "cap")
	var robe: bool = look.get("robe", style == "hood" and top.get_luminance() > 0.6)
	var s := Skinner.new()
	var P := func(x: float, y: float, z := 0.0) -> Vector3: return Vector3(x, y, z)
	# pelvis, waist and chest
	s.loft([[P.call(0, 0.84), 0.13, 0.095, pants, 0], [P.call(0, 0.94), 0.165, 0.115, pants, 0],
		[P.call(0, 1.02), 0.14, 0.098, pants, 0, 1]], 10, false, true)
	s.loft([[P.call(0, 1.0), 0.146, 0.104, accent.darkened(0.45), 0, 1], [P.call(0, 1.035), 0.146, 0.104, accent.darkened(0.45), 0, 1]], 10, false, false)
	s.loft([[P.call(0, 1.02), 0.142, 0.1, top, 0, 1], [P.call(0, 1.15), 0.146, 0.102, top, 1],
		[P.call(0, 1.32), 0.19, 0.125, top, 1], [P.call(0, 1.43), 0.215, 0.12, top, 1],
		[P.call(0, 1.5), 0.19, 0.098, top, 1], [P.call(0, 1.545), 0.075, 0.07, top.darkened(0.15), 1]], 10, true, false)
	s.loft([[P.call(0, 1.53), 0.056, 0.056, skin, 1, 2], [P.call(0, 1.6), 0.052, 0.052, skin, 2]], 8, false, false)
	# head: jaw, cheeks, brow, crown
	s.loft([[P.call(0, 1.58, -0.012), 0.052, 0.062, skin, 2], [P.call(0, 1.625, -0.008), 0.084, 0.092, skin, 2],
		[P.call(0, 1.69), 0.1, 0.108, skin, 2], [P.call(0, 1.755, 0.004), 0.102, 0.112, skin, 2],
		[P.call(0, 1.805, 0.008), 0.082, 0.092, skin, 2], [P.call(0, 1.828, 0.01), 0.04, 0.045, skin, 2]], 10)
	var fz := -0.1105
	for sx in [-0.038, 0.038]:
		s.panel(sx, 1.708, fz, 0.034, 0.017, Color(0.92, 0.9, 0.86), 2)
		s.panel(sx * 0.95, 1.708, fz - 0.001, 0.015, 0.016, Color(0.07, 0.04, 0.02), 2)
		s.panel(sx, 1.73, fz - 0.001, 0.045, 0.01, hair, 2)
	s.loft([[P.call(0, 1.664, -0.112), 0.02, 0.017, skin.darkened(0.08), 2], [P.call(0, 1.712, -0.106), 0.007, 0.007, skin, 2]], 4)
	s.panel(0.0, 1.637, -0.103, 0.052, 0.012, skin.darkened(0.45), 2)
	for sx in [-0.103, 0.103]:
		s.loft([[P.call(sx, 1.67, 0.012), 0.013, 0.022, skin, 2], [P.call(sx, 1.72, 0.012), 0.013, 0.022, skin, 2]], 4)
	# hair and headwear
	var crown := func(col: Color, grow: float, lift: float) -> void:
		s.loft([[P.call(0, 1.752 + lift, 0.012), 0.106 + grow, 0.114 + grow, col, 2], [P.call(0, 1.81 + lift, 0.012), 0.092 + grow, 0.102 + grow, col, 2],
			[P.call(0, 1.845 + lift, 0.012), 0.045 + grow, 0.052 + grow, col, 2]], 10, true, false)
	match style:
		"cap":
			crown.call(accent, 0.006, 0.004)
			s.loft([[P.call(0, 1.752, -0.135), 0.075, 0.062, accent.darkened(0.2), 2], [P.call(0, 1.766, -0.13), 0.07, 0.055, accent, 2]], 8)
		"bandana":
			crown.call(accent, 0.004, -0.004)
			s.loft([[P.call(0, 1.7, 0.13), 0.02, 0.012, accent, 2], [P.call(0, 1.762, 0.12), 0.035, 0.02, accent, 2]], 4)
		"long":
			crown.call(hair, 0.012, 0.0)
			s.loft([[P.call(0, 1.46, 0.105), 0.095, 0.03, hair, 2, 1], [P.call(0, 1.66, 0.075), 0.122, 0.065, hair, 2], [P.call(0, 1.79, 0.045), 0.112, 0.085, hair, 2]], 8)
		"hood":
			crown.call(top, 0.022, 0.0)
			s.loft([[P.call(0, 1.52, 0.075), 0.11, 0.07, top, 1, 2], [P.call(0, 1.68, 0.062), 0.128, 0.085, top, 2], [P.call(0, 1.8, 0.04), 0.122, 0.095, top, 2]], 10, false, false)
		"mask":
			crown.call(hair, 0.004, 0.0)
			s.loft([[P.call(0, 1.6, -0.028), 0.072, 0.092, accent, 2], [P.call(0, 1.685, -0.016), 0.103, 0.108, accent, 2]], 10, false, false)
		"bald":
			pass
		_:
			crown.call(hair, 0.004, 0.0)
	# gang colours and jewellery
	if look.get("chain", style in ["bandana", "cap"]):
		for i in 9:
			var t := (i - 4) / 4.0
			s.panel(t * 0.075, 1.425 + t * t * 0.085, -0.128 + absf(t) * 0.014, 0.016, 0.016, Color(0.92, 0.72, 0.22), 1)
	s.panel(0.0, 1.27, -0.1245, 0.012, 0.3, top.darkened(0.35), 1)  # zip or placket
	# arms: sleeve, elbow, forearm, hand
	var long_sleeve: bool = style in ["hood", "mask"] or look.get("sleeves", false)
	for side in [-1.0, 1.0]:
		var ua := 3 if side < 0 else 5
		var fa := 4 if side < 0 else 6
		var sleeve := top
		var lower: Color = top if long_sleeve else skin
		s.loft([[P.call(side * 0.272, 1.17), 0.045, 0.047, lower, fa, ua], [P.call(side * 0.262, 1.27), 0.052, 0.054, skin if not long_sleeve else sleeve, ua]], 8, false, false)
		s.loft([[P.call(side * 0.262, 1.268), 0.058, 0.06, sleeve.darkened(0.12), ua], [P.call(side * 0.25, 1.4), 0.067, 0.07, sleeve, ua],
			[P.call(side * 0.228, 1.49), 0.062, 0.07, sleeve, ua, 1], [P.call(side * 0.19, 1.525), 0.03, 0.04, sleeve, 1]], 8, true, false)
		s.loft([[P.call(side * 0.29, 0.88), 0.028, 0.033, lower, fa], [P.call(side * 0.282, 1.02), 0.042, 0.044, lower, fa],
			[P.call(side * 0.272, 1.17), 0.047, 0.049, lower, fa, ua]], 8, false, false)
		s.loft([[P.call(side * 0.292, 0.79), 0.016, 0.028, skin, fa], [P.call(side * 0.294, 0.83), 0.026, 0.045, skin, fa],
			[P.call(side * 0.29, 0.885), 0.024, 0.033, skin, fa]], 6)
		s.loft([[P.call(side * 0.27, 0.83, -0.035), 0.011, 0.012, skin, fa], [P.call(side * 0.278, 0.875, -0.02), 0.014, 0.016, skin, fa]], 4)
		# legs: thigh, knee, shin, shoe
		var th := 7 if side < 0 else 9
		var sh := 8 if side < 0 else 10
		s.loft([[P.call(side * 0.115, 0.5), 0.06, 0.064, pants, sh, th], [P.call(side * 0.112, 0.72), 0.075, 0.08, pants, th],
			[P.call(side * 0.098, 0.9), 0.087, 0.098, pants, th], [P.call(side * 0.085, 0.95), 0.07, 0.085, pants, 0]], 8, false, false)
		s.loft([[P.call(side * 0.118, 0.09), 0.044, 0.05, pants.darkened(0.1), sh], [P.call(side * 0.118, 0.14), 0.056, 0.062, pants, sh],
			[P.call(side * 0.116, 0.34), 0.055, 0.06, pants, sh], [P.call(side * 0.115, 0.5), 0.062, 0.066, pants, sh, th]], 8, false, false)
		s.loft([[P.call(side * 0.118, 0.0, -0.035), 0.064, 0.13, shoes.darkened(0.4), sh], [P.call(side * 0.118, 0.025, -0.035), 0.066, 0.132, shoes, sh],
			[P.call(side * 0.118, 0.065, -0.028), 0.059, 0.112, shoes, sh], [P.call(side * 0.118, 0.105, 0.0), 0.046, 0.055, shoes, sh]], 10)
	# long ceremonial robe over the legs
	if robe:
		s.loft([[P.call(0, 0.28), 0.215, 0.15, top.darkened(0.08), 0], [P.call(0, 0.62), 0.19, 0.135, top, 0],
			[P.call(0, 1.0), 0.155, 0.112, top, 0]], 12, false, false)
		s.panel(0.0, 0.68, -0.15, 0.07, 0.6, accent, 0)
	return s.mesh()

## look keys: skin, top, pants, shoes, hair, accent, style (cap, bandana, long, bald, hood, mask), robe
func dress(look: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	for i in BONES.size():
		skeleton.add_bone(BONES[i])
		if PARENT[i] >= 0:
			skeleton.set_bone_parent(i, PARENT[i])
		var local: Vector3 = JOINT[i] - (JOINT[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)
		skeleton.set_bone_rest(i, Transform3D(Basis(), local))
	skeleton.reset_bone_poses()
	var key := str(look)
	if not _bodies.has(key):
		if _bodies.size() > 400:
			_bodies.clear()
		_bodies[key] = [_sculpt(look), skeleton.create_skin_from_rest_transforms()]
	var mi := MeshInstance3D.new()
	mi.mesh = _bodies[key][0]
	mi.skin = _bodies[key][1]
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	var grip := BoneAttachment3D.new()
	grip.bone_name = "fore_r"
	skeleton.add_child(grip)
	var k := MeshKit.new()
	var steel := Color(0.13, 0.13, 0.15)
	k.cbox(Mats.vcol(), Vector3(0.025, -0.36, -0.01), Vector3(0.035, 0.2, 0.055), steel)
	k.cbox(Mats.vcol(), Vector3(0.025, -0.31, 0.035), Vector3(0.033, 0.055, 0.1), steel.darkened(0.3))
	gun = k.attach(grip, false)
	gun.visible = false

func punch() -> void:
	punch_t = 0.3

func _bend(bone: int, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(euler))

## mode: walk, sit, swim, meditate, aim, crouch, down. +x bends a limb forward.
func animate(delta: float, speed: float, mode := "walk") -> void:
	if skeleton == null:
		return
	phase += delta * (3.2 + speed * 1.45) if speed > 0.1 else delta * 1.5
	punch_t = maxf(0.0, punch_t - delta)
	var amount := clampf(speed / 6.0, 0.0, 1.0) if speed > 0.1 else 0.0
	var run := clampf((speed - 3.0) / 4.0, 0.0, 1.0)
	var swing := sin(phase) * amount
	var idle := sin(phase) * 0.015 if speed <= 0.1 else 0.0
	down = move_toward(down, 1.0 if mode == "down" else 0.0, delta * 4.0)
	rotation.x = down * PI * 0.5
	var hips := Vector3(0, 0.94 + absf(swing) * 0.045 - down * 0.78, 0)
	var torso := Vector3(-run * 0.24 + idle, swing * 0.13, 0)
	var head := Vector3(run * 0.14, -swing * 0.09, 0)
	var legs := [Vector3(swing * 0.85, 0, 0), Vector3(-swing * 0.85, 0, 0)]
	var knees := [-maxf(0.0, cos(phase)) * amount * 1.5 - 0.03, -maxf(0.0, -cos(phase)) * amount * 1.5 - 0.03]
	var arms := [Vector3(-swing * 0.7, 0, -0.07 - idle), Vector3(swing * 0.7, 0, 0.07 + idle)]
	var elbows := [0.18 + run * 1.1 + maxf(0.0, -swing) * 0.4, 0.18 + run * 1.1 + maxf(0.0, swing) * 0.4]
	match mode:
		"sit":
			hips.y = 0.56
			legs = [Vector3(1.45, 0, -0.06), Vector3(1.45, 0, 0.06)]
			knees = [-1.35, -1.35]
			arms = [Vector3(0.7, 0, -0.1), Vector3(0.7, 0, 0.1)]
			elbows = [0.65, 0.65]
		"meditate":
			hips.y = 0.22 + sin(phase) * 0.012
			legs = [Vector3(1.45, 0.95, 0), Vector3(1.45, -0.95, 0)]
			knees = [-2.3, -2.3]
			arms = [Vector3(0.35, 0, -0.25), Vector3(0.35, 0, 0.25)]
			elbows = [1.0, 1.0]
		"swim":
			hips.y = 0.6
			torso.x = -1.2
			head.x = 0.8
			arms = [Vector3(fmod(phase, TAU), 0, -0.15), Vector3(fmod(phase + PI, TAU), 0, 0.15)]
			elbows = [0.3, 0.3]
			legs = [Vector3(sin(phase * 2.0) * 0.4 - 1.2, 0, 0), Vector3(-sin(phase * 2.0) * 0.4 - 1.2, 0, 0)]
			knees = [-0.25, -0.25]
		"aim":
			arms = [Vector3(1.3, -0.5, 0.0), Vector3(1.57, 0, 0)]
			elbows = [0.4, 0.0]
		"crouch":
			hips.y = 0.66
			torso.x = -0.55
			head.x = 0.45
			legs = [Vector3(1.0 + swing * 0.4, 0, 0), Vector3(1.0 - swing * 0.4, 0, 0)]
			knees = [-1.65, -1.65]
			elbows = [0.7, 0.7]
	if punch_t > 0.0:
		var k := sin((1.0 - punch_t / 0.3) * PI)
		arms[1] = Vector3(PI * 0.5 * k, 0, 0)
		elbows[1] = lerpf(1.7, 0.1, k)
		torso.y = 0.45 * k
	skeleton.set_bone_pose_position(0, hips)
	_bend(1, torso)
	_bend(2, head)
	for i in 2:
		_bend(3 + i * 2, arms[i])
		_bend(4 + i * 2, Vector3(elbows[i], 0, 0))
		_bend(7 + i * 2, legs[i])
		_bend(8 + i * 2, Vector3(knees[i], 0, 0))
