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
# shared so that a crowd reuses a bounded set of painted textures

var skeleton: Skeleton3D
var gun: MeshInstance3D
var weapon_id := "pistol"
var phase := 0.0
var punch_t := 0.0
var down := 0.0
var roll := 0.0     # 0..1 through a dodge roll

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
	var t := PackedVector2Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var wide := 1.0  # body build

	func vert(p: Vector3, normal: Vector3, uv: Vector2, bone: int, other := -1, tone := 1.0) -> void:
		v.append(p)
		n.append(normal)
		t.append(uv)
		c.append(Color(tone, tone, tone))
		b.append_array([bone, maxi(other, 0), 0, 0])
		w.append_array([1.0 if other < 0 else 0.5, 0.0 if other < 0 else 0.5, 0.0, 0.0])

	## rings bottom to top: [centre, rx, rz, bone, blend_bone]. region is in atlas pixels; heights
	## y_hi..y_lo map to its top..bottom. The seam is at the back so the front sits mid-texture.
	func loft(rings: Array, region: Rect2i, y_hi: float, y_lo: float, sides := 10, cap_top := true, cap_bottom := true) -> void:
		var at := func(k: int, i: int) -> Array:
			var r: Array = rings[k]
			var a := PI * 0.5 + TAU * i / sides
			var p: Vector3 = r[0] + Vector3(cos(a) * r[1], 0, sin(a) * r[2])
			var nn := Vector3(cos(a) / maxf(r[1], 0.001), 0, sin(a) / maxf(r[2], 0.001)).normalized()
			var lo: Array = rings[maxi(k - 1, 0)]
			var hi: Array = rings[mini(k + 1, rings.size() - 1)]
			var dy: float = hi[0].y - lo[0].y
			if absf(dy) > 0.001:
				nn.y = clampf(((lo[1] + lo[2]) - (hi[1] + hi[2])) * 0.5 / dy, -1.5, 1.5)
			var fy := clampf((y_hi - p.y) / (y_hi - y_lo), 0.02, 0.98)
			var uv := Vector2(region.position.x + 0.5 + (1.0 - float(i) / sides) * (region.size.x - 1.0),
				region.position.y + fy * region.size.y) / 256.0
			return [p, nn.normalized(), uv, r[3], r[4] if r.size() > 4 else -1]
		for k in rings.size() - 1:
			for i in sides:
				var bl: Array = at.call(k, i + 1)
				var br: Array = at.call(k, i)
				var tr: Array = at.call(k + 1, i)
				var tl: Array = at.call(k + 1, i + 1)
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
					var swap := a
					a = bb
					bb = swap
				vert(r[0], end[2], (a[2] + bb[2]) * 0.5, r[3])
				vert(a[0], end[2], a[2], r[3])
				vert(bb[0], end[2], bb[2], r[3])

	## Small plate facing -z, sampled from the middle of a swatch.
	func panel(x: float, y: float, z: float, sx: float, sy: float, region: Rect2i, bone: int) -> void:
		var h := Vector3(sx * 0.5, sy * 0.5, 0)
		var o := Vector3(x, y, z)
		var uv := (Vector2(region.position) + Vector2(region.size) * 0.5) / 256.0
		var a := o + Vector3(h.x, -h.y, 0)
		var bb := o + Vector3(-h.x, -h.y, 0)
		var cc := o + Vector3(-h.x, h.y, 0)
		var d := o + Vector3(h.x, h.y, 0)
		for p in [a, cc, bb, a, d, cc]:
			vert(p, Vector3(0, 0, -1), uv, bone)

	func mesh(mat: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = t
		arr[Mesh.ARRAY_BONES] = b
		arr[Mesh.ARRAY_WEIGHTS] = w
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		return m

static func _sculpt(look: Dictionary) -> ArrayMesh:
	var style: String = look.get("style", "cap")
	var top := Color(look.get("top", "2a7a4a"))
	var cut: String = look.get("cut", "tee")
	var female: bool = look.get("female", false)
	var shorts: bool = look.get("shorts", false)
	var build: float = look.get("build", 1.0)
	var robe: bool = look.get("robe", style == "hood" and top.get_luminance() > 0.6)
	var s := Skinner.new()
	var P := func(x: float, y: float, z := 0.0) -> Vector3: return Vector3(x, y, z)
	var sh := (0.88 if female else 1.0) * lerpf(1.0, build, 0.7)   # shoulders
	var wa := (0.86 if female else 1.0) * build * build            # waist
	var hp := (1.09 if female else 1.0) * build                    # hips
	var TO := SkinPaint.TORSO
	var LG := SkinPaint.LEG
	var AR := SkinPaint.ARM
	var HD := SkinPaint.HEAD
	var SK := SkinPaint.SKIN
	var HR := SkinPaint.HAIR
	var AC := SkinPaint.ACCENT
	var TP := SkinPaint.TOP
	# pelvis and seat
	s.loft([[P.call(0, 0.83), 0.12 * hp, 0.095 * hp, 0], [P.call(0, 0.92, 0.008), 0.172 * hp, 0.125 * hp, 0],
		[P.call(0, 1.02), 0.148 * wa, 0.106 * wa, 0, 1]], LG, 1.03, 0.0, 12, false, true)
	# belt, then the shirt from waist to neck
	s.loft([[P.call(0, 0.995), 0.155 * wa, 0.113 * wa, 0, 1], [P.call(0, 1.03), 0.155 * wa, 0.113 * wa, 0, 1]], AC, 1.6, 0.5, 12, false, false)
	s.loft([[P.call(0, 1.02), 0.152 * wa, 0.11 * wa, 0, 1], [P.call(0, 1.13, -0.004), 0.148 * wa, 0.108 * wa, 1],
		[P.call(0, 1.25, -0.006), 0.172 * sh, 0.12 * build, 1], [P.call(0, 1.34, -0.01), 0.205 * sh, (0.142 if female else 0.135) * build, 1],
		[P.call(0, 1.43), 0.232 * sh, 0.126, 1], [P.call(0, 1.5, 0.004), 0.205 * sh, 0.104, 1],
		[P.call(0, 1.55, 0.006), 0.082 * sh, 0.074, 1]], TO, 1.56, 1.02, 14, true, false)
	var neck := 0.86 if female else 1.0
	s.loft([[P.call(0, 1.53), 0.062 * neck, 0.062 * neck, 1, 2], [P.call(0, 1.6), 0.055 * neck, 0.056 * neck, 2]], SK, 1.62, 1.5, 10, false, false)
	# head: chin, jaw, cheeks, brow, skull
	var jaw := 0.88 if female else 1.0
	s.loft([[P.call(0, 1.578, -0.022), 0.036 * jaw, 0.048, 2], [P.call(0, 1.612, -0.014), 0.072 * jaw, 0.082, 2],
		[P.call(0, 1.655, -0.006), 0.093 * jaw, 0.102, 2], [P.call(0, 1.71), 0.101, 0.11, 2], [P.call(0, 1.76, 0.004), 0.105, 0.114, 2],
		[P.call(0, 1.805, 0.01), 0.088, 0.1, 2], [P.call(0, 1.834, 0.012), 0.046, 0.053, 2]], HD, 1.84, 1.575, 14, true, true)
	s.loft([[P.call(0, 1.668, -0.112), 0.019 * jaw, 0.017, 2], [P.call(0, 1.722, -0.106), 0.008, 0.007, 2]], SK, 1.9, 1.5, 4)
	for sx in [-0.104, 0.104]:
		s.loft([[P.call(sx, 1.668, 0.012), 0.012, 0.022, 2], [P.call(sx, 1.722, 0.014), 0.014, 0.024, 2]], SK, 1.9, 1.5, 6)
	# hair and headwear
	var crown := func(region: Rect2i, grow: float, lift: float) -> void:
		s.loft([[P.call(0, 1.762 + lift, 0.012), 0.108 + grow, 0.117 + grow, 2], [P.call(0, 1.815 + lift, 0.012), 0.093 + grow, 0.104 + grow, 2],
			[P.call(0, 1.85 + lift, 0.012), 0.046 + grow, 0.054 + grow, 2]], region, 1.9, 1.7, 14, true, false)
	match style:
		"cap":
			crown.call(AC, 0.006, 0.006)
			s.loft([[P.call(0, 1.766, -0.14), 0.074, 0.064, 2], [P.call(0, 1.781, -0.134), 0.069, 0.057, 2]], AC, 1.9, 1.6, 10)
		"bandana":
			crown.call(AC, 0.003, -0.006)
			s.loft([[P.call(0, 1.7, 0.135), 0.02, 0.012, 2], [P.call(0, 1.765, 0.122), 0.036, 0.022, 2]], AC, 1.8, 1.6, 6)
		"long":
			crown.call(HR, 0.014, -0.002)
			s.loft([[P.call(0, 1.44, 0.11), 0.09, 0.03, 2, 1], [P.call(0, 1.62, 0.085), 0.128, 0.058, 2], [P.call(0, 1.72, 0.06), 0.124, 0.08, 2], [P.call(0, 1.8, 0.042), 0.114, 0.09, 2]], HR, 1.9, 1.4, 12)
		"ponytail":
			crown.call(HR, 0.01, -0.004)
			s.loft([[P.call(0, 1.5, 0.16), 0.014, 0.014, 2, 1], [P.call(0, 1.63, 0.175), 0.042, 0.036, 2], [P.call(0, 1.74, 0.14), 0.034, 0.03, 2], [P.call(0, 1.77, 0.11), 0.022, 0.022, 2]], HR, 1.8, 1.5, 8)
		"afro":
			s.loft([[P.call(0, 1.71, 0.045), 0.105, 0.09, 2], [P.call(0, 1.765, 0.03), 0.152, 0.148, 2], [P.call(0, 1.835, 0.022), 0.15, 0.148, 2], [P.call(0, 1.885, 0.018), 0.094, 0.096, 2]], HR, 1.9, 1.7, 14, true, true)
		"hood":
			crown.call(TP, 0.024, 0.0)
			s.loft([[P.call(0, 1.52, 0.078), 0.115, 0.072, 1, 2], [P.call(0, 1.68, 0.064), 0.132, 0.088, 2], [P.call(0, 1.8, 0.042), 0.125, 0.098, 2]], TP, 1.9, 1.5, 12, false, false)
		"mask":
			crown.call(HR, 0.004, 0.0)
			s.loft([[P.call(0, 1.6, -0.028), 0.072, 0.095, 2], [P.call(0, 1.688, -0.016), 0.104, 0.111, 2]], AC, 1.7, 1.55, 14, false, false)
		"bald":
			pass
		_:
			crown.call(HR, 0.004, -0.002)
	if look.get("chain", style in ["bandana", "cap"] and not female):
		for i in 11:
			var f := (i - 5) / 5.0
			s.panel(f * 0.078, 1.405 + f * f * 0.11, -0.139 * build + absf(f) * 0.014, 0.017, 0.017, AC, 1)
	# arms: shoulder, bicep, elbow, forearm, wrist, hand with thumb
	var am := (0.82 if female else 1.0) * lerpf(1.0, build, 1.0) * (1.08 if cut in ["jacket", "hoodie", "uniform"] else 1.0)
	for side in [-1.0, 1.0]:
		var ua := 3 if side < 0 else 5
		var fa := 4 if side < 0 else 6
		var x: float = side * (0.262 * sh + 0.006)
		s.loft([[P.call(x + side * 0.012, 1.17), 0.049 * am, 0.051 * am, fa, ua], [P.call(x + side * 0.002, 1.27), 0.061 * am, 0.064 * am, ua],
			[P.call(x - side * 0.008, 1.37), 0.068 * am, 0.072 * am, ua], [P.call(x - side * 0.022, 1.47), 0.078 * am, 0.082 * am, ua, 1],
			[P.call(x - side * 0.062, 1.525), 0.038, 0.048, 1]], AR, 1.54, 0.89, 10, true, false)
		s.loft([[P.call(x + side * 0.03, 0.89), 0.028 * am, 0.033 * am, fa], [P.call(x + side * 0.025, 0.99), 0.038 * am, 0.04 * am, fa],
			[P.call(x + side * 0.018, 1.08), 0.052 * am, 0.054 * am, fa], [P.call(x + side * 0.012, 1.17), 0.049 * am, 0.051 * am, fa, ua]], AR, 1.54, 0.89, 10, false, false)
		s.loft([[P.call(x + side * 0.032, 0.79), 0.016, 0.03, fa], [P.call(x + side * 0.034, 0.835), 0.026, 0.048, fa],
			[P.call(x + side * 0.03, 0.892), 0.024, 0.035, fa]], SK, 0.95, 0.7, 8)
		s.loft([[P.call(x + side * 0.01, 0.832, -0.038), 0.011, 0.012, fa], [P.call(x + side * 0.018, 0.88, -0.022), 0.015, 0.017, fa]], SK, 0.95, 0.7, 6)
		# legs: hip, thigh, knee, calf, ankle
		var th := 7 if side < 0 else 9
		var sn := 8 if side < 0 else 10
		var bag := 0.9 if female else 1.0
		var flare := 1.0 if not shorts else 0.86
		s.loft([[P.call(side * 0.115, 0.5), 0.066 * build * bag, 0.072 * build * bag, sn, th], [P.call(side * 0.112, 0.66), 0.076 * hp * bag, 0.084 * hp * bag, th],
			[P.call(side * 0.1, 0.85), 0.092 * hp, 0.104 * hp, th], [P.call(side * 0.082, 0.96), 0.074 * hp, 0.094 * hp, 0]], LG, 0.99, 0.08, 10, false, false)
		s.loft([[P.call(side * 0.118, 0.095), 0.06 * bag * flare * (0.75 if shorts else 1.0), 0.068 * bag * (0.75 if shorts else 1.0), sn],
			[P.call(side * 0.118, 0.16), 0.064 * bag * (0.7 if shorts else 1.0), 0.072 * bag * (0.7 if shorts else 1.0), sn],
			[P.call(side * 0.117, 0.34, 0.008), 0.062 * build * bag, 0.07 * build * bag, sn], [P.call(side * 0.115, 0.5), 0.068 * build * bag, 0.072 * build * bag, sn, th]], LG, 0.99, 0.08, 10, false, false)
		var fz := -0.042
		var foot := 0.9 if female else 1.0
		s.loft([[P.call(side * 0.12, 0.0, fz), 0.066 * foot, 0.14 * foot, sn], [P.call(side * 0.12, 0.028, fz), 0.072 * foot, 0.146 * foot, sn],
			[P.call(side * 0.12, 0.072, fz + 0.008), 0.064 * foot, 0.122 * foot, sn], [P.call(side * 0.119, 0.118, 0.002), 0.05 * foot, 0.062 * foot, sn]], SkinPaint.SHOE, 0.12, 0.0, 12)
	# skirt or long robe over the legs
	if robe:
		s.loft([[P.call(0, 0.26), 0.23, 0.165, 0], [P.call(0, 0.62), 0.2 * hp, 0.145 * hp, 0], [P.call(0, 1.0), 0.162 * wa, 0.118 * wa, 0]], TO, 1.02, 0.26, 14, false, false)
	elif look.get("skirt", false):
		s.loft([[P.call(0, 0.56), 0.205 * hp, 0.152 * hp, 0], [P.call(0, 0.86, 0.008), 0.19 * hp, 0.138 * hp, 0], [P.call(0, 1.02), 0.153 * wa, 0.112 * wa, 0]], AC, 1.02, 0.56, 14, false, false)
	return s.mesh(Mats.textured(SkinPaint.paint(look)))

## look keys: skin, top, pants, shoes, hair, accent, style (cap, bandana, long, ponytail, afro, bald,
## hood, mask), cut (tee, tank, jacket, hoodie, robe, uniform), female, build, shorts, skirt, beard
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
	scale = Vector3.ONE * float(look.get("height", 0.97 if look.get("female", false) else 1.0))
	var grip := BoneAttachment3D.new()
	grip.bone_name = "fore_r"
	skeleton.add_child(grip)
	gun = MeshInstance3D.new()
	gun.mesh = Arsenal.mesh(weapon_id)
	grip.add_child(gun)
	gun.visible = false

func set_weapon(id: String) -> void:
	if id != weapon_id and gun != null and id != "fists":
		gun.mesh = Arsenal.mesh(id)
		weapon_id = id

func punch() -> void:
	punch_t = 0.3

func _bend(bone: int, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(euler))

## mode: roll, walk, sit, drive, swim, meditate, aim, crouch, down. +x bends a limb forward.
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
		"roll":
			hips.y = 0.62 - sin(roll * PI) * 0.25
			rotation.x = -roll * TAU
			torso.x = -1.0
			legs = [Vector3(1.9, 0, 0), Vector3(1.9, 0, 0)]
			knees = [-2.2, -2.2]
			arms = [Vector3(1.2, 0, 0), Vector3(1.2, 0, 0)]
			elbows = [1.6, 1.6]
		"block":
			arms = [Vector3(1.0, -0.4, 0), Vector3(1.0, 0.4, 0)]
			elbows = [2.0, 2.0]
			torso.x = -0.15
		"aim2":  # long guns are braced with both hands
			arms = [Vector3(1.15, -0.75, 0), Vector3(1.4, 0.1, 0)]
			elbows = [0.75, 0.2]
			torso.y = -0.25
		"freefall":
			hips.y = 0.9
			torso.x = -1.3
			head.x = 0.9
			arms = [Vector3(1.6, 0, -1.2), Vector3(1.6, 0, 1.2)]
			elbows = [0.5, 0.5]
			legs = [Vector3(-1.2, 0, -0.3), Vector3(-1.2, 0, 0.3)]
			knees = [-0.7, -0.7]
		"hang":
			arms = [Vector3(2.9, 0, -0.25), Vector3(2.9, 0, 0.25)]
			elbows = [0.2, 0.2]
			knees = [-0.3, -0.3]
		"talk":
			var beat := sin(phase * 2.3)
			arms = [Vector3(0.25 + maxf(0.0, beat) * 0.4, 0, -0.18), Vector3(0.55 + beat * 0.3, 0, 0.15)]
			elbows = [0.7 + maxf(0.0, beat) * 0.5, 1.25 - beat * 0.35]
			head = Vector3(sin(phase * 3.1) * 0.06, sin(phase * 0.9) * 0.18, 0)
		"bench":
			hips.y = 0.57
			legs = [Vector3(1.45, 0.08, -0.1), Vector3(1.45, -0.08, 0.1)]
			knees = [-1.45, -1.45]
			arms = [Vector3(0.45, 0, -0.12), Vector3(0.45, 0, 0.12)]
			elbows = [0.55, 0.55]
			head.y = sin(phase * 0.5) * 0.35
		"dance":
			var b := sin(phase * 4.2)
			hips.y = 0.9 + absf(b) * 0.05
			torso = Vector3(0.0, b * 0.35, b * 0.1)
			arms = [Vector3(0.9 + b * 0.8, 0, -0.5), Vector3(0.9 - b * 0.8, 0, 0.5)]
			elbows = [1.3, 1.3]
			legs = [Vector3(maxf(0.0, b) * 0.4, 0, -0.08), Vector3(maxf(0.0, -b) * 0.4, 0, 0.08)]
			knees = [-maxf(0.0, b) * 0.7, -maxf(0.0, -b) * 0.7]
		"ride":  # astride a motorcycle, hands out to the bars
			hips.y = 0.6
			torso.x = -0.5
			head.x = 0.42
			legs = [Vector3(1.15, 0, -0.14), Vector3(1.15, 0, 0.14)]
			knees = [-1.35, -1.35]
			arms = [Vector3(1.25, 0.05, -0.12), Vector3(1.25, -0.05, 0.12)]
			elbows = [0.25, 0.25]
		"drive":
			hips.y = 0.56
			legs = [Vector3(1.52, 0, -0.04), Vector3(1.52, 0, 0.04)]
			knees = [-0.12, -0.12]
			arms = [Vector3(0.85, 0, -0.05), Vector3(0.85, 0, 0.05)]
			elbows = [0.55, 0.55]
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
