class_name Humanoid
extends Node3D
## Low-polygon skinned figure on an 11-bone skeleton with procedural animation.

const BONES := ["hips", "torso", "head", "arm_l", "fore_l", "arm_r", "fore_r", "leg_l", "shin_l", "leg_r", "shin_r"]
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 0, 9]
static var _boxes := {}
static var _tips := {}    # body -> where the hands and feet are, relative to elbow and knee
static var _bodies := {}  # look -> [ArrayMesh, Skin]
# shared so that a crowd reuses a bounded set of painted textures

var skeleton: Skeleton3D
var gun: MeshInstance3D
var _tip: Array = []
var weapon_id := "pistol"
var stand := 0.94   # hip height when standing
var phase := 0.0
var punch_t := 0.0
var punch_left := false
var kick_t := 0.0
var lean := 0.0        # bank into a turn
var move_angle := 0.0  # travel direction relative to facing, for strafing legs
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
	var idx := PackedInt32Array()

	func vert(p: Vector3, normal: Vector3, uv: Vector2, bone: int, other := -1, tone := 1.0) -> void:
		idx.append(v.size())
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
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		return m

## The converted body, with hair, headwear, shoes and skirts fitted to its measurements.
static func _sculpt(look: Dictionary, d: BodyData) -> ArrayMesh:
	var style: String = look.get("style", "cap")
	var top := Color(look.get("top", "2a7a4a"))
	var female: bool = look.get("female", false)
	var robe: bool = look.get("robe", style == "hood" and top.get_luminance() > 0.6)
	var s := Skinner.new()
	s.v = d.pos.duplicate()
	s.n = d.nrm.duplicate()
	s.t = d.uv.duplicate()
	s.b = d.bones.duplicate()
	s.w = d.weights.duplicate()
	s.idx = d.index.duplicate()
	s.c.resize(s.v.size())
	s.c.fill(Color.WHITE)
	var TO := SkinPaint.TORSO
	var HR := SkinPaint.HAIR
	var AC := SkinPaint.ACCENT
	var TP := SkinPaint.TOP
	# head frame: x and z in head radii, y from the eyes (0) to the crown (1)
	var rise := d.crown - d.eye_y
	var at := func(x: float, y: float, z := 0.0) -> Vector3:
		return Vector3(x * d.head_rx, d.eye_y + y * rise, d.head_z + z * d.head_rz)
	var ring := func(x: float, y: float, z: float, rx: float, rz: float, bone := 2, blend := -1) -> Array:
		return [at.call(x, y, z), rx * d.head_rx, rz * d.head_rz, bone, blend]
	# a layer lifted straight off the skull: everything above a line from brow to nape
	var shell := func(region: Rect2i, grow: float, brow: float, nape: float) -> void:
		var uv := (Vector2(region.position) + Vector2(region.size) * 0.5) / 256.0
		for i in range(0, d.index.size(), 3):
			var first := d.index[i]
			if d.bones[first * 4] != 2 or d.uv[first].x > 0.5 or d.uv[first].y > 0.375:
				continue
			var mid := (d.pos[first] + d.pos[d.index[i + 1]] + d.pos[d.index[i + 2]]) / 3.0
			var back := clampf((mid.z - d.head_z) / d.head_rz * 0.5 + 0.5, 0.0, 1.0)  # 0 face, 1 nape
			if mid.y < d.eye_y + rise * lerpf(brow, nape, smoothstep(0.15, 0.8, back)):
				continue
			for j in 3:
				var k := d.index[i + j]
				s.vert(d.pos[k] + d.nrm[k] * grow, d.nrm[k], uv, 2)
	match style:
		"cap":
			shell.call(AC, 0.012, 0.42, -0.05)
			s.loft([ring.call(0, 0.46, -1.22, 0.62, 0.5), ring.call(0, 0.56, -1.16, 0.58, 0.45)], AC, d.crown, d.eye_y, 10)
		"bandana":
			shell.call(AC, 0.009, 0.38, -0.12)
			s.loft([ring.call(0, -0.2, 1.12, 0.14, 0.08), ring.call(0, 0.3, 1.04, 0.28, 0.16)], AC, d.crown, d.eye_y - 0.1, 6)
		"long":
			shell.call(HR, 0.016, 0.52, -0.6)
			s.loft([ring.call(0, -2.0, 0.78, 0.86, 0.26, 2, 1), ring.call(0, -0.8, 0.62, 1.1, 0.46), ring.call(0, 0.1, 0.46, 1.08, 0.66),
				ring.call(0, 0.5, 0.36, 0.96, 0.7)], HR, d.crown, d.chin - 0.3, 14, false, false)
		"ponytail":
			shell.call(HR, 0.012, 0.52, -0.45)
			s.loft([ring.call(0, -1.4, 1.3, 0.12, 0.12, 2, 1), ring.call(0, -0.3, 1.45, 0.36, 0.3), ring.call(0, 0.4, 1.18, 0.3, 0.26),
				ring.call(0, 0.55, 0.92, 0.18, 0.18)], HR, d.crown, d.chin - 0.1, 10)
		"afro":
			shell.call(HR, 0.035, 0.55, -0.3)
			s.loft([ring.call(0, 0.55, 0.18, 1.18, 1.14), ring.call(0, 0.95, 0.12, 1.34, 1.3),
				ring.call(0, 1.42, 0.1, 0.86, 0.86)], HR, d.crown + 0.12, d.eye_y, 16, true, false)
		"hood":
			shell.call(TP, 0.028, 0.55, -0.9)
			s.loft([ring.call(0, -1.6, 0.6, 1.1, 0.65, 1, 2), ring.call(0, -0.4, 0.55, 1.22, 0.78), ring.call(0, 0.4, 0.4, 1.12, 0.82)], TP, d.crown, d.chin - 0.2, 14, false, false)
		"mask":
			shell.call(HR, 0.008, 0.55, -0.3)
			s.loft([ring.call(0, -1.05, -0.16, 0.78, 0.96), ring.call(0, -0.16, -0.08, 1.02, 1.05)], AC, d.eye_y, d.chin, 16, false, false)
		"bald":
			pass
		_:
			shell.call(HR, 0.007, 0.55, -0.35)
	# shoes
	var foot := 0.9 if female else 1.0
	var fz := d.ankle.z - 0.055
	for side in [-1.0, 1.0]:
		var sn := 8 if side < 0 else 10
		var x: float = side * d.ankle.x
		var top_y := d.ankle.y + 0.045
		s.loft([[Vector3(x, 0.0, fz), 0.062 * foot, 0.14 * foot, sn], [Vector3(x, 0.028, fz), 0.069 * foot, 0.147 * foot, sn],
			[Vector3(x, 0.072, fz + 0.01), 0.06 * foot, 0.122 * foot, sn], [Vector3(x, top_y, d.ankle.z), 0.052 * foot, 0.064 * foot, sn]],
			SkinPaint.SHOE, top_y, 0.0, 12)
	# skirt or long robe over the legs
	var hip := d.joints[7].y
	var waist := hip + 0.13
	if robe:
		var flare := maxf(d.hip_rx * 1.45, d.ankle.x + 0.1)  # wide enough for the stance
		s.loft([[Vector3(0, 0.26, d.head_z * 0.4), flare, d.hip_rz * 1.6, 0], [Vector3(0, hip - 0.3, 0), d.hip_rx * 1.34, d.hip_rz * 1.5, 0],
			[Vector3(0, waist, 0), d.hip_rx * 1.02, d.hip_rz * 1.16, 0]], TO, waist, 0.26, 16, false, false)
	elif look.get("skirt", false):
		s.loft([[Vector3(0, hip - 0.34, 0), d.hip_rx * 1.46, d.hip_rz * 1.55, 0], [Vector3(0, hip - 0.06, 0.008), d.hip_rx * 1.3, d.hip_rz * 1.42, 0],
			[Vector3(0, waist, 0), d.hip_rx * 1.22, d.hip_rz * 1.36, 0]], AC, waist, hip - 0.34, 16, false, false)
	return s.mesh(Mats.textured(SkinPaint.paint(look)))

## look keys: skin, top, pants, shoes, hair, accent, style (cap, bandana, long, ponytail, afro, bald,
## hood, mask), cut (tee, tank, jacket, hoodie, robe, uniform), female, build, shorts, skirt, beard
func dress(look: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	var body_id := BodyData.pick(look)
	var data := BodyData.load_body(body_id)
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	for i in BONES.size():
		skeleton.add_bone(BONES[i])
		if PARENT[i] >= 0:
			skeleton.set_bone_parent(i, PARENT[i])
		var local: Vector3 = data.joints[i] - (data.joints[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)
		skeleton.set_bone_rest(i, Transform3D(Basis(), local))
	skeleton.reset_bone_poses()
	stand = data.joints[0].y
	_tip = _limb_tips(body_id, data)
	var key := str(look)
	if not _bodies.has(key):
		if _bodies.size() > 400:
			_bodies.clear()
		_bodies[key] = [_sculpt(look, data), skeleton.create_skin_from_rest_transforms()]
	var mi := MeshInstance3D.new()
	mi.mesh = _bodies[key][0]
	mi.skin = _bodies[key][1]
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	scale = Vector3.ONE * float(look.get("height", 1.0))
	var grip := BoneAttachment3D.new()
	grip.bone_name = "fore_r"
	skeleton.add_child(grip)
	gun = MeshInstance3D.new()
	gun.mesh = Arsenal.mesh(weapon_id)
	grip.add_child(gun)
	gun.visible = false

## [hand_l, hand_r, foot_l, foot_r] as offsets from the elbow or knee in the rest pose.
static func _limb_tips(id: String, d: BodyData) -> Array:
	if _tips.has(id):
		return _tips[id]
	var out := []
	for bone in [4, 6]:
		var far := Vector3.ZERO
		for i in d.pos.size():
			if d.bones[i * 4] == bone and d.weights[i * 4] >= 0.5 and d.pos[i].distance_to(d.joints[bone]) > far.length():
				far = d.pos[i] - d.joints[bone]
		out.append(far * 0.86)  # the grip sits a little short of the fingertips
	for bone in [8, 10]:
		var side := -1.0 if bone == 8 else 1.0
		out.append(Vector3(side * d.ankle.x, d.ankle.y, d.ankle.z) - d.joints[bone])
	_tips[id] = out
	return out

## Two-bone reach. Returns where the end lands, which is the target unless it is out of range.
func _reach(upper: int, root: Vector3, parent_turn: Quaternion, tip: Vector3, target: Vector3, pole: Vector3) -> Vector3:
	var a := skeleton.get_bone_rest(upper + 1).origin
	var la := a.length()
	var lb := tip.length()
	var line := target - root
	var d := clampf(line.length(), absf(la - lb) + 0.001, la + lb - 0.001)
	var dir := line.normalized()
	var side := (pole - dir * pole.dot(dir)).normalized()
	var cos_a := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var mid := root + (dir * cos_a + side * sqrt(1.0 - cos_a * cos_a)) * la
	var end := root + dir * d
	var q_up := Quaternion(a.normalized(), (mid - root).normalized())
	var q_low := Quaternion(tip.normalized(), (end - mid).normalized())
	skeleton.set_bone_pose_rotation(upper, parent_turn.inverse() * q_up)
	skeleton.set_bone_pose_rotation(upper + 1, q_up.inverse() * q_low)
	return end

## Sit with hips at a point, hands and feet on others. All points are in this node's space.
## lean tips the body forward and grows if the hands would not otherwise reach.
func seat_pose(hips: Vector3, lean: float, hands: Array, feet: Array, knee_out := 0.25) -> void:
	if skeleton == null:
		return
	rotation.x = 0.0
	skeleton.set_bone_pose_position(0, hips)
	skeleton.set_bone_pose_rotation(0, Quaternion.IDENTITY)
	var torso_at := hips + skeleton.get_bone_rest(1).origin
	var arm := skeleton.get_bone_rest(4).origin.length() + (_tip[1] as Vector3).length()
	var turn := Quaternion(Vector3.RIGHT, -lean)
	while lean < 1.1 and (torso_at + turn * skeleton.get_bone_rest(5).origin).distance_to(hands[1]) > arm * 0.94:
		lean += 0.05
		turn = Quaternion(Vector3.RIGHT, -lean)
	skeleton.set_bone_pose_rotation(1, turn)
	skeleton.set_bone_pose_rotation(2, Quaternion(Vector3.RIGHT, lean * 0.85))  # eyes on the road
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		var shoulder := torso_at + turn * skeleton.get_bone_rest(3 + i * 2).origin
		_reach(3 + i * 2, shoulder, turn, _tip[i], hands[i], Vector3(out * 0.7, -1.0, 0.25))
		var hip_joint := hips + skeleton.get_bone_rest(7 + i * 2).origin
		_reach(7 + i * 2, hip_joint, Quaternion.IDENTITY, _tip[2 + i], feet[i], Vector3(out * knee_out, 0.35, -1.0))

## Where a hand or foot has ended up, in this node's space (0, 1 hands; 2, 3 feet).
func limb_end(which: int) -> Vector3:
	var bone: int = [4, 6, 8, 10][which]
	return skeleton.get_bone_global_pose(bone) * (_tip[which] as Vector3)

func set_weapon(id: String) -> void:
	if id != weapon_id and gun != null and id != "fists":
		gun.mesh = Arsenal.mesh(id)
		weapon_id = id

func punch(left := false) -> void:
	punch_t = 0.3
	punch_left = left

func kick() -> void:
	kick_t = 0.42

func _bend(bone: int, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(euler))

## mode: roll, walk, sit, drive, swim, meditate, aim, crouch, down. +x bends a limb forward.
func animate(delta: float, speed: float, mode := "walk") -> void:
	if skeleton == null:
		return
	phase += delta * (3.2 + speed * 1.45) if speed > 0.1 else delta * 1.5
	punch_t = maxf(0.0, punch_t - delta)
	kick_t = maxf(0.0, kick_t - delta)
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
	if absf(move_angle) > 0.1:  # sidestep and backpedal rather than run on the spot
		var fore := cos(move_angle)
		var across := sin(move_angle)
		legs = [Vector3(swing * 0.85 * fore, 0, swing * 0.45 * across), Vector3(-swing * 0.85 * fore, 0, -swing * 0.45 * across)]
	match mode:
		"jump":
			legs = [Vector3(0.9, 0, -0.05), Vector3(-0.25, 0, 0.05)]
			knees = [-1.3, -0.6]
			arms = [Vector3(-0.3, 0, -0.55), Vector3(0.9, 0, 0.45)]
			elbows = [0.8, 0.8]
			torso.x = -0.18
		"mount":
			var swing_over := sin(roll * PI)
			hips.y = stand + swing_over * 0.06
			torso = Vector3(-0.35 * swing_over, 0, 0.3 * swing_over)
			legs = [Vector3(0.1, 0, 0), Vector3(-0.5 * swing_over, 0, 1.5 * swing_over)]
			knees = [-0.1, -1.0 * swing_over]
			arms = [Vector3(0.9, 0, -0.1), Vector3(0.9, 0, 0.1)]
			elbows = [0.4, 0.4]
		"land":
			hips.y = stand - 0.24
			torso.x = -0.45
			legs = [Vector3(0.75, 0, -0.08), Vector3(0.75, 0, 0.08)]
			knees = [-1.3, -1.3]
			arms = [Vector3(0.5, 0, -0.35), Vector3(0.5, 0, 0.35)]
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
		var hand := 0 if punch_left else 1
		arms[hand] = Vector3(PI * 0.5 * k, 0, 0)
		elbows[hand] = lerpf(1.7, 0.1, k)
		torso.y = -0.45 * k if punch_left else 0.45 * k
	if kick_t > 0.0:
		var k := sin((1.0 - kick_t / 0.42) * PI)
		legs[1] = Vector3(1.7 * k, 0, 0.1)
		knees[1] = -1.6 * (1.0 - k) - 0.05
		legs[0] = Vector3(-0.15 * k, 0, -0.05)
		torso.x = 0.3 * k
		arms = [Vector3(0.3, 0, -0.9 * k), Vector3(-0.5 * k, 0, 0.7 * k)]
	torso.z += lean
	skeleton.set_bone_pose_position(0, hips)
	_bend(1, torso)
	_bend(2, head)
	for i in 2:
		_bend(3 + i * 2, arms[i])
		_bend(4 + i * 2, Vector3(elbows[i], 0, 0))
		_bend(7 + i * 2, legs[i])
		_bend(8 + i * 2, Vector3(knees[i], 0, 0))
