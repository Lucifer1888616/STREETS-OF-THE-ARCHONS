class_name SkidMarks
extends MultiMeshInstance3D
## A ring of dark strips left on the road; the oldest is reused first.

const MAX := 500

var count := 0      # strips laid since the start
var _next := 0

func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.24, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.03, 0.02, 0.04, 0.55)
	quad.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = MAX
	for i in MAX:
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-6000, -50, -6000), Vector3(12000, 700, 12000))

## One strip from a to b, lying just above the surface.
func lay(a: Vector3, b: Vector3) -> void:
	var run := b - a
	if run.length() < 0.05 or run.length() > 4.0:
		return
	var turned := Basis.looking_at(run.normalized(), Vector3.UP)
	turned.z *= run.length() * 1.1
	multimesh.set_instance_transform(_next, Transform3D(turned, (a + b) * 0.5 + Vector3(0, 0.035, 0)))
	_next = (_next + 1) % MAX
	count += 1
