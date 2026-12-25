class_name Humanoid
extends Node3D
## Low-polygon jointed figure with procedural walk, fight, sit and swim cycles.

static var _boxes := {}

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var gun: MeshInstance3D
var phase := 0.0
var punch_t := 0.0
var down := 0.0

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

## look keys: skin, top, pants, shoes, hair, accent, style (cap, bandana, long, bald, hood, mask)
func dress(look: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	var skin := Color(look.get("skin", "8a5a3c"))
	var top := Color(look.get("top", "2a7a4a"))
	var pants := Color(look.get("pants", "2b3548"))
	var shoes := Color(look.get("shoes", "e8e4da"))
	var hair := Color(look.get("hair", "14100e"))
	var accent := Color(look.get("accent", "d8b23a"))
	var style: String = look.get("style", "cap")
	hips = joint(self, Vector3(0, 0.92, 0))
	part(hips, Vector3(0.32, 0.16, 0.2), Vector3.ZERO, pants)
	torso = joint(hips, Vector3(0, 0.06, 0))
	part(torso, Vector3(0.46, 0.56, 0.24), Vector3(0, 0.29, 0), top, 0.0, 0.74)
	part(torso, Vector3(0.14, 0.04, 0.02), Vector3(0, 0.46, -0.125), accent, 0.2)
	head = joint(torso, Vector3(0, 0.58, 0))
	part(head, Vector3(0.11, 0.1, 0.11), Vector3(0, 0.03, 0), skin)
	part(head, Vector3(0.21, 0.25, 0.22), Vector3(0, 0.2, 0), skin, 0.0, 0.8)
	for sx in [-0.05, 0.05]:
		part(head, Vector3(0.035, 0.022, 0.01), Vector3(sx, 0.22, -0.112), Color(0.08, 0.05, 0.04))
	match style:
		"cap":
			part(head, Vector3(0.23, 0.08, 0.24), Vector3(0, 0.33, 0), accent)
			part(head, Vector3(0.18, 0.02, 0.1), Vector3(0, 0.31, -0.16), accent)
		"bandana":
			part(head, Vector3(0.23, 0.07, 0.24), Vector3(0, 0.31, 0), accent)
		"long":
			part(head, Vector3(0.25, 0.1, 0.25), Vector3(0, 0.33, 0.01), hair)
			part(head, Vector3(0.25, 0.34, 0.07), Vector3(0, 0.14, 0.12), hair)
		"hood":
			part(head, Vector3(0.26, 0.12, 0.27), Vector3(0, 0.32, 0.01), top)
			part(head, Vector3(0.26, 0.3, 0.06), Vector3(0, 0.17, 0.12), top)
		"mask":
			part(head, Vector3(0.22, 0.11, 0.04), Vector3(0, 0.13, -0.11), accent)
			part(head, Vector3(0.22, 0.07, 0.23), Vector3(0, 0.33, 0), hair)
		"bald":
			pass
		_:
			part(head, Vector3(0.22, 0.07, 0.23), Vector3(0, 0.33, 0), hair)
	arm_l = joint(torso, Vector3(-0.3, 0.52, 0))
	arm_r = joint(torso, Vector3(0.3, 0.52, 0))
	for a in [arm_l, arm_r]:
		part(a, Vector3(0.12, 0.32, 0.13), Vector3(0, -0.13, 0), top)
		part(a, Vector3(0.095, 0.3, 0.095), Vector3(0, -0.43, 0), skin)
		part(a, Vector3(0.09, 0.1, 0.11), Vector3(0, -0.63, 0), skin)
	gun = part(arm_r, Vector3(0.06, 0.26, 0.09), Vector3(0, -0.76, -0.02), Color(0.1, 0.1, 0.12))
	gun.visible = false
	leg_l = joint(hips, Vector3(-0.11, -0.04, 0))
	leg_r = joint(hips, Vector3(0.11, -0.04, 0))
	for l in [leg_l, leg_r]:
		part(l, Vector3(0.17, 0.8, 0.18), Vector3(0, -0.4, 0), pants, 0.0, 0.7)
		part(l, Vector3(0.14, 0.09, 0.28), Vector3(0, -0.83, -0.04), shoes)

func punch() -> void:
	punch_t = 0.3

## mode: walk, sit, swim, meditate, aim, crouch, down
func animate(delta: float, speed: float, mode := "walk") -> void:
	if hips == null:
		return
	phase += delta * (4.0 + speed * 1.5) if speed > 0.1 else delta * 1.5
	punch_t = maxf(0.0, punch_t - delta)
	var swing := sin(phase) * clampf(speed / 6.0, 0.0, 1.0) if speed > 0.1 else 0.0
	down = move_toward(down, 1.0 if mode == "down" else 0.0, delta * 4.0)
	rotation.x = down * PI * 0.5
	hips.position.y = 0.92 + absf(swing) * 0.05 - down * 0.75
	torso.rotation = Vector3(-clampf(speed / 9.0, 0.0, 1.0) * 0.22, sin(phase) * 0.06 * swing, 0)
	leg_l.rotation = Vector3(swing * 0.9, 0, 0)
	leg_r.rotation = Vector3(-swing * 0.9, 0, 0)
	arm_l.rotation = Vector3(-swing * 0.8, 0, -0.06)
	arm_r.rotation = Vector3(swing * 0.8, 0, 0.06)
	match mode:
		"sit":
			hips.position.y = 0.55
			leg_l.rotation = Vector3(1.4, 0, -0.05)
			leg_r.rotation = Vector3(1.4, 0, 0.05)
			arm_l.rotation = Vector3(1.1, 0, -0.1)
			arm_r.rotation = Vector3(1.1, 0, 0.1)
		"meditate":
			hips.position.y = 0.2 + sin(phase) * 0.015
			leg_l.rotation = Vector3(1.5, 0.9, 0)
			leg_r.rotation = Vector3(1.5, -0.9, 0)
			arm_l.rotation = Vector3(0.7, 0, -0.45)
			arm_r.rotation = Vector3(0.7, 0, 0.45)
		"swim":
			hips.position.y = 0.6
			torso.rotation.x = -1.15
			arm_l.rotation.x = fmod(phase, TAU)
			arm_r.rotation.x = fmod(phase + PI, TAU)
			leg_l.rotation.x = sin(phase * 2.0) * 0.4 - 1.2
			leg_r.rotation.x = -sin(phase * 2.0) * 0.4 - 1.2
		"aim":
			arm_r.rotation = Vector3(PI * 0.5, 0, 0)
			arm_l.rotation = Vector3(1.35, 0, 0.55)
		"crouch":
			hips.position.y = 0.66
			torso.rotation.x = -0.5
			leg_l.rotation.x = 0.8 + swing * 0.5
			leg_r.rotation.x = 0.8 - swing * 0.5
	if punch_t > 0.0:
		var k := sin((1.0 - punch_t / 0.3) * PI)
		arm_r.rotation = Vector3(PI * 0.55 * k, 0, 0)
		torso.rotation.y = 0.45 * k
