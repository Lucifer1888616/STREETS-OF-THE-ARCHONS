class_name Floaters
extends Node3D
## Huge solids drifting over the city. No collision: they are only there to be looked at.

const COUNT := 44
const REACH := 360.0

var items: Array = []   # {node, spin, bob, base}
var _t := 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1204
	for i in COUNT:
		var k := MeshKit.new()
		var m := Mats.flat(Color.WHITE, 0.3)
		var col: Color = Walls.ACCENTS[i % Walls.ACCENTS.size()]
		var r := rng.randf_range(6.0, 20.0)
		match i % 5:
			0:  # sphere
				var rings := []
				for j in 9:
					var a := -PI * 0.5 + PI * j / 8.0
					rings.append([Vector3(0, sin(a) * r, 0), maxf(0.05, cos(a) * r), maxf(0.05, cos(a) * r), col])
				k.loft(m, rings, 16)
			1:  # cube
				k.cbox(m, Vector3.ZERO, Vector3.ONE * r * 1.4, col, Basis.from_euler(Vector3(0.6, 0.8, 0.3)))
			2:  # great ring
				for j in 28:
					var a := TAU * j / 28.0
					var b := TAU * (j + 1) / 28.0
					k.tube(m, Vector3(cos(a), sin(a), 0) * r, Vector3(cos(b), sin(b), 0) * r, r * 0.08, col, 6)
			3:  # double pyramid
				k.loft(m, [[Vector3(0, -r, 0), 0.05, 0.05, col.darkened(0.2)], [Vector3.ZERO, r * 0.7, r * 0.7, col], [Vector3(0, r, 0), 0.05, 0.05, col]], 4, false)
			_:  # a long bar
				k.cbox(m, Vector3.ZERO, Vector3(r * 2.8, r * 0.28, r * 0.28), col, Basis(Vector3.BACK, 0.4))
		var n := Node3D.new()
		var mi := k.attach(n, false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.position = Vector3(rng.randf_range(-REACH, REACH), rng.randf_range(34.0, 110.0), rng.randf_range(-REACH, REACH))
		items.append({"node": n, "spin": Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(0.03, 0.14), rng.randf_range(-0.05, 0.05)),
			"bob": rng.randf() * TAU, "base": n.position.y})

## Drift in place, and wrap round so there is always something overhead.
func follow(focus: Vector3, delta: float) -> void:
	_t += delta
	for it in items:
		var n: Node3D = it.node
		n.rotation += it.spin * delta
		n.position.y = it.base + sin(_t * 0.25 + it.bob) * 3.0
		n.position.x = focus.x + wrapf(n.position.x - focus.x, -REACH, REACH)
		n.position.z = focus.z + wrapf(n.position.z - focus.z, -REACH, REACH)
