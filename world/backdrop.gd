class_name Backdrop
extends MeshInstance3D
## The distant view: follows the player so it never gets closer.

const RADIUS := 1500.0
const CITY_CENTRES := [Vector2(0, 3100), Vector2(2900, -2700), Vector2(-2600, -2500)]

var material: ShaderMaterial

func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		var a := TAU * i / 96.0
		var b := TAU * (i + 1) / 96.0
		var p := [Vector3(sin(a), 0, cos(a)) * RADIUS, Vector3(sin(b), 0, cos(b)) * RADIUS]
		var v := [p[0] + Vector3(0, -8, 0), p[1] + Vector3(0, -8, 0), p[1] + Vector3(0, 260, 0), p[0] + Vector3(0, 260, 0)]
		for j in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[j])
	mesh = st.commit()
	material = ShaderMaterial.new()
	material.shader = load("res://gfx/shaders/backdrop.gdshader")
	material.render_priority = -10
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-RADIUS, -10, -RADIUS), Vector3(RADIUS * 2, 300, RADIUS * 2))

## A skyline shows only from outside its city, growing as you get nearer.
static func skyline(from: Vector2, centre: Vector2) -> Vector3:
	var to := centre - from
	var d := to.length()
	if d < 900.0:
		return Vector3(0, 1, 0)
	return Vector3(to.x / d, to.y / d, clampf(650.0 / d, 0.1, 0.6))

func follow(focus: Vector3) -> void:
	global_position = Vector3(focus.x, 0.0, focus.z)
	var list := PackedVector3Array()
	for c in CITY_CENTRES:
		list.append(skyline(Vector2(focus.x, focus.z), c))
	material.set_shader_parameter("cities", list)

func colours(horizon: Color, zenith: Color, night: float, haze: float) -> void:
	material.set_shader_parameter("horizon", horizon)
	material.set_shader_parameter("zenith", zenith)
	material.set_shader_parameter("night", night)
	material.set_shader_parameter("haze", haze)
