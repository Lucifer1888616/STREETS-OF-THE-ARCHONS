class_name Humanoid
extends Node3D
## Abstract jointed figure on an 11-bone skeleton with procedural animation.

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
var stand := 0.94   # hip height when standing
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

## Flat-faceted solids bound rigidly to bones.
class Skinner:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()

	## Triangle given counter-clockwise from outside.
	func tri(p0: Vector3, p1: Vector3, p2: Vector3, col: Color, bone: int) -> void:
		var normal := (p1 - p0).cross(p2 - p0).normalized()
		for p in [p0, p2, p1]:
			v.append(p)
			n.append(normal)
			c.append(col)
			b.append_array([bone, 0, 0, 0])
			w.append_array([1.0, 0.0, 0.0, 0.0])

	## Stack of polygonal rings, bottom to top: [centre, rx, rz]. Faces are left flat.
	func solid(rings: Array, sides: int, col: Color, bone: int, turn := 0.0) -> void:
		var at := func(k: int, i: int) -> Vector3:
			var a := turn + TAU * i / sides
			var r: Array = rings[k]
			return r[0] + Vector3(cos(a) * r[1], 0, sin(a) * r[2])
		for k in rings.size() - 1:
			for i in sides:
				var p00: Vector3 = at.call(k, i)
				var p01: Vector3 = at.call(k, i + 1)
				var p10: Vector3 = at.call(k + 1, i)
				var p11: Vector3 = at.call(k + 1, i + 1)
				tri(p00, p10, p11, col, bone)
				tri(p00, p11, p01, col, bone)
		var low: Vector3 = rings[0][0]
		var high: Vector3 = rings[-1][0]
		for i in sides:
			tri(high, at.call(rings.size() - 1, i + 1), at.call(rings.size() - 1, i), col, bone)
			tri(low, at.call(0, i), at.call(0, i + 1), col, bone)

	func ball(at: Vector3, r: Vector3, col: Color, bone: int, sides := 6) -> void:
		solid([[at + Vector3(0, -r.y, 0), r.x * 0.15, r.z * 0.15], [at + Vector3(0, -r.y * 0.55, 0), r.x * 0.85, r.z * 0.85],
			[at + Vector3(0, r.y * 0.3, 0), r.x, r.z], [at + Vector3(0, r.y * 0.8, 0), r.x * 0.65, r.z * 0.65],
			[at + Vector3(0, r.y, 0), r.x * 0.1, r.z * 0.1]], sides, col, bone, PI / sides)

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
		m.surface_set_material(0, Mats.figure())
		return m

## A jointed figure of cones, wedges and faceted balls in flat colour.
static func _sculpt(look: Dictionary) -> ArrayMesh:
	var skin := Color(look.get("skin", "8a5a3c"))
	var top := Color(look.get("top", "2a7a4a")).lightened(0.05)
	var pants := Color(look.get("pants", "2b3548"))
	var shoes := Color(look.get("shoes", "e8e4da"))
	var hair := Color(look.get("hair", "14100e"))
	var accent := Color(look.get("accent", "d8b23a"))
	var style: String = look.get("style", "cap")
	var cut: String = look.get("cut", "tee")
	var female: bool = look.get("female", false)
	var build: float = look.get("build", 1.0)
	var robe: bool = look.get("robe", style == "hood" and top.get_luminance() > 0.6)
	var ink := Color(0.08, 0.06, 0.13)
	var s := Skinner.new()
	var P := func(x: float, y: float, z := 0.0) -> Vector3: return Vector3(x, y, z)
	var sh := (0.82 if female else 1.0) * build
	var hp := (1.12 if female else 1.0) * build
	# pelvis wedge, then a torso that widens to the shoulders
	s.solid([[P.call(0, 0.84), 0.11 * hp, 0.085], [P.call(0, 1.03), 0.17 * hp, 0.11]], 6, pants, 0)
	s.solid([[P.call(0, 1.05), 0.12 * build, 0.085], [P.call(0, 1.5), 0.27 * sh, 0.125 * build]], 6, top, 1)
	if female:
		s.solid([[P.call(0, 1.26, -0.04), 0.13 * build, 0.08], [P.call(0, 1.36, -0.06), 0.16 * build, 0.1], [P.call(0, 1.45, -0.02), 0.12, 0.08]], 6, top, 1)
	# one emblem on the chest, chosen by the wearer's colours
	var face_z := -0.105 * build - (0.055 if female else 0.0)
	match absi(hash(str(look.get("top", "")) + str(look.get("cut", "")))) % 3:
		0:
			s.ball(P.call(0, 1.3, face_z), Vector3(0.065, 0.065, 0.02), accent, 1, 8)
		1:
			s.tri(P.call(0, 1.38, face_z - 0.02), P.call(0.08, 1.24, face_z), P.call(-0.08, 1.24, face_z), accent, 1)
			s.tri(P.call(0, 1.38, face_z - 0.02), P.call(-0.08, 1.24, face_z), P.call(0.08, 1.24, face_z), accent, 1)
		_:
			s.solid([[P.call(0, 1.24, face_z), 0.02, 0.012], [P.call(0, 1.42, face_z), 0.02, 0.012]], 4, accent, 1)
	if cut == "jacket":
		s.solid([[P.call(0, 1.06, -0.09), 0.035, 0.015], [P.call(0, 1.47, -0.12), 0.08, 0.015]], 4, Color(0.93, 0.9, 0.8), 1)
	if look.get("chain", style in ["bandana", "cap"] and not female):
		for i in 9:
			var f := (i - 4) / 4.0
			s.ball(P.call(f * 0.11, 1.38 + f * f * 0.11, -0.13 * build + absf(f) * 0.025), Vector3(0.018, 0.018, 0.012), Color(0.96, 0.72, 0.12), 1, 4)
	# the head floats free: its shape says who you belong to
	var shape: String = look.get("head", ["orb", "cube", "drum", "disc"][absi(hash(str(look.get("top", "")) + str(look.get("pants", "")))) % 4])
	var hy := 1.8
	var front := -0.14
	match shape:
		"halo":  # Brotherhood: an orb inside seven golden beads
			s.ball(P.call(0, hy), Vector3(0.13, 0.15, 0.12), skin, 2, 10)
			for i in 7:
				var a := TAU * i / 7.0 + PI * 0.5
				s.ball(P.call(cos(a) * 0.25, hy + sin(a) * 0.25, 0.03), Vector3(0.035, 0.035, 0.035), Color(0.96, 0.72, 0.12), 2, 5)
		"cone":  # Serpents
			s.solid([[P.call(0, hy - 0.14), 0.15, 0.15], [P.call(0, hy + 0.3), 0.005, 0.005]], 8, skin, 2)
			s.solid([[P.call(0, hy - 0.17), 0.17, 0.17], [P.call(0, hy - 0.13), 0.17, 0.17]], 8, accent, 2)
			front = -0.12
		"cube":  # Violet Crown, and some who only pass through
			s.solid([[P.call(0, hy - 0.13), 0.18, 0.18], [P.call(0, hy + 0.13), 0.18, 0.18]], 4, skin, 2, PI * 0.25)
			front = -0.135
		"prism":  # Amber Locusts
			s.solid([[P.call(0, hy + 0.17), 0.19, 0.19], [P.call(0, hy - 0.19), 0.005, 0.005]], 3, skin, 2, -PI * 0.5)
			front = -0.1
		"drum":
			s.solid([[P.call(0, hy - 0.13), 0.12, 0.12], [P.call(0, hy + 0.14), 0.12, 0.12]], 12, skin, 2)
			front = -0.125
		"disc":
			s.solid([[P.call(0, hy - 0.16), 0.07, 0.035], [P.call(0, hy - 0.11), 0.15, 0.04], [P.call(0, hy + 0.11), 0.15, 0.04], [P.call(0, hy + 0.16), 0.07, 0.035]], 8, skin, 2)
			front = -0.05
		_:
			s.ball(P.call(0, hy), Vector3(0.14, 0.15, 0.13), skin, 2, 10)
	# one great eye
	s.ball(P.call(0, hy + 0.01, front), Vector3(0.055, 0.055, 0.012), Color(0.93, 0.9, 0.8), 2, 10)
	s.ball(P.call(0, hy + 0.01, front - 0.014), Vector3(0.024, 0.024, 0.008), ink, 2, 8)
	# what is worn or grown hovers above, never touching
	var above := hy + (0.42 if shape == "cone" else 0.27)
	match style:
		"cap":
			s.solid([[P.call(0, above), 0.15, 0.15], [P.call(0, above + 0.035), 0.15, 0.15]], 10, accent, 2)
		"bandana":
			s.solid([[P.call(0, above), 0.11, 0.11], [P.call(0, above + 0.05), 0.11, 0.11]], 4, accent, 2)
		"long":
			s.solid([[P.call(0, 1.5, 0.22), 0.14, 0.015], [P.call(0, 1.96, 0.17), 0.06, 0.015]], 4, hair, 2)
		"ponytail":
			s.ball(P.call(0, above + 0.02, 0.08), Vector3(0.06, 0.06, 0.06), hair, 2, 6)
			s.ball(P.call(0, above - 0.1, 0.2), Vector3(0.04, 0.04, 0.04), hair, 2, 6)
		"afro":
			s.ball(P.call(0, above + 0.06, 0.02), Vector3(0.15, 0.1, 0.15), hair, 2, 9)
		"hood":
			s.solid([[P.call(0, above - 0.02), 0.19, 0.19], [P.call(0, above + 0.2), 0.005, 0.005]], 6, top.darkened(0.15), 2)
		"mask":
			s.solid([[P.call(0, hy - 0.09, front - 0.05), 0.11, 0.012], [P.call(0, hy - 0.04, front - 0.05), 0.11, 0.012]], 4, accent, 2)
		"bald":
			pass
		_:
			s.ball(P.call(0, above, 0.01), Vector3(0.09, 0.025, 0.09), hair, 2, 8)
	# limbs: tapered, with a bright bead at each joint
	var bare := cut == "tank"
	var sleeves: bool = cut in ["jacket", "hoodie", "uniform", "robe", "mask"] or style == "hood"
	for side in [-1.0, 1.0]:
		var ua := 3 if side < 0 else 5
		var fa := 4 if side < 0 else 6
		var x: float = side * (0.245 + 0.03 * (sh - 1.0))
		s.ball(P.call(x, 1.45), Vector3(0.075, 0.075, 0.075) * build, skin if bare else top.darkened(0.2), ua)
		s.solid([[P.call(side * 0.272, 1.22), 0.03, 0.03], [P.call(x, 1.38), 0.068 * build, 0.068 * build]], 5, skin if bare else top, ua)
		s.ball(P.call(side * 0.272, 1.17), Vector3(0.042, 0.042, 0.042), accent, fa, 5)
		s.solid([[P.call(side * 0.29, 0.93), 0.018, 0.018], [P.call(side * 0.274, 1.11), 0.052 * build, 0.052 * build]], 5, top if sleeves else skin, fa)
		s.ball(P.call(side * 0.292, 0.84), Vector3(0.04, 0.06, 0.04), skin, fa, 5)
		var th := 7 if side < 0 else 9
		var sn := 8 if side < 0 else 10
		s.solid([[P.call(side * 0.115, 0.57), 0.035, 0.035], [P.call(side * 0.107, 0.82), 0.1 * hp, 0.1 * hp]], 6, pants, th)
		s.ball(P.call(side * 0.115, 0.5), Vector3(0.052, 0.052, 0.052), pants.lightened(0.2), sn, 5)
		s.solid([[P.call(side * 0.12, 0.15), 0.022, 0.022], [P.call(side * 0.115, 0.43), 0.074, 0.074]], 6, skin if look.get("shorts", false) else pants, sn)
		s.solid([[P.call(side * 0.12, 0.0, -0.05), 0.07, 0.14], [P.call(side * 0.12, 0.09, -0.01), 0.05, 0.07]], 4, shoes, sn, PI * 0.25)
	if robe:
		s.solid([[P.call(0, 0.24), 0.32, 0.22], [P.call(0, 1.06), 0.15, 0.11]], 8, top, 0)
		s.solid([[P.call(0, 0.26, -0.215), 0.05, 0.012], [P.call(0, 1.02, -0.112), 0.035, 0.012]], 4, accent, 0)
	elif look.get("skirt", false):
		s.solid([[P.call(0, 0.56), 0.3, 0.21], [P.call(0, 1.05), 0.15 * build, 0.11]], 8, accent, 0)
	return s.mesh()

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
	stand = JOINT[0].y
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
	scale = Vector3.ONE * float(look.get("height", 0.95 if look.get("female", false) else 1.0))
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
	var hips := Vector3(0, stand + absf(swing) * 0.045 - down * (stand - 0.16), 0)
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
