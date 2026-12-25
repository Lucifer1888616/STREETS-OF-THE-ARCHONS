class_name MeshKit
extends RefCounted
## Batched low-poly geometry: one surface per material, baked ambient shading in vertex colour.

var _st := {}  # material -> SurfaceTool
var faces := PackedVector3Array()  # collision triangles

func _tool(mat: Material) -> SurfaceTool:
	if not _st.has(mat):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[mat] = s
	return _st[mat]

## Quad given counter-clockwise as seen from outside: a (bottom-left), b, c, d (top-left).
func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		uv := Vector2.ONE, col_a := Color.WHITE, col_c := Color.WHITE, collide := false) -> void:
	var st := _tool(mat)
	var n := (b - a).cross(d - a).normalized()
	var v := [a, b, c, d]
	var t := [Vector2(0, uv.y), Vector2(uv.x, uv.y), Vector2(uv.x, 0), Vector2.ZERO]
	var col := [col_a, col_a, col_c, col_c]
	for i in [0, 2, 1, 0, 3, 2]:  # Godot front faces are clockwise
		st.set_normal(n)
		st.set_uv(t[i])
		st.set_color(col[i])
		st.add_vertex(v[i])
		if collide:
			faces.append(v[i])

func tri(mat: Material, a: Vector3, b: Vector3, c: Vector3, col := Color.WHITE) -> void:
	var st := _tool(mat)
	var n := (b - a).cross(c - a).normalized()
	for p: Vector3 in [a, c, b]:
		st.set_normal(n)
		st.set_uv(Vector2(p.x, p.z) * 0.125)
		st.set_color(col)
		st.add_vertex(p)

## Box sitting on y0. Walls repeat the texture every (tile_w, tile_h) metres.
func box(mat: Material, centre: Vector3, size: Vector3, top_mat: Material = null,
		tile := Vector2(6, 3.5), collide := false, yaw := 0.0) -> void:
	var h := size * 0.5
	var basis := Basis(Vector3.UP, yaw)
	var p := func(x: float, y: float, z: float) -> Vector3:
		return centre + basis * Vector3(x * h.x, y * h.y, z * h.z)
	var dark := Color(0.62, 0.6, 0.66)
	var light := Color.WHITE
	var sides := [[-1, 1, 1, 1], [1, 1, 1, -1], [1, -1, -1, -1], [-1, -1, -1, 1]]
	for s in sides:
		var w := size.x if s[1] == s[3] else size.z
		var uv := Vector2(maxf(1.0, roundf(w / tile.x)), maxf(1.0, roundf(size.y / tile.y))) if size.y > 1.5 else Vector2(1, 1)
		quad(mat, p.call(s[0], -1, s[1]), p.call(s[2], -1, s[3]), p.call(s[2], 1, s[3]), p.call(s[0], 1, s[1]),
			uv, dark, light, collide)
	var tm: Material = top_mat if top_mat != null else mat
	quad(tm, p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1),
		Vector2(size.x, size.z) / 8.0, light, light, collide)

## Gable roof on top of a box.
func roof(mat: Material, centre: Vector3, sx: float, sz: float, rise: float) -> void:
	var hx := sx * 0.5 + 0.4
	var hz := sz * 0.5 + 0.4
	var a := centre + Vector3(-hx, 0, hz)
	var b := centre + Vector3(hx, 0, hz)
	var c := centre + Vector3(hx, 0, -hz)
	var d := centre + Vector3(-hx, 0, -hz)
	var r0 := centre + Vector3(-hx, rise, 0)
	var r1 := centre + Vector3(hx, rise, 0)
	quad(mat, a, b, r1, r0, Vector2(sx / 4.0, 2))
	quad(mat, c, d, r0, r1, Vector2(sx / 4.0, 2))
	tri(mat, b, c, r1)
	tri(mat, d, a, r0)

## Tapered vertical prism (columns, trunks, pylons).
func prism(mat: Material, base: Vector3, r0: float, r1: float, h: float, sides := 6, collide := false) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := base + Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p1 := base + Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p2 := base + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var p3 := base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		quad(mat, p0, p1, p2, p3, Vector2(1, maxf(1.0, h / 3.0)), Color(0.7, 0.7, 0.72), Color.WHITE, collide)
		if r1 > 0.01:
			tri(mat, base + Vector3(0, h, 0), p3, p2)

func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for m: Material in _st:
		var s: SurfaceTool = _st[m]
		s.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return mesh

## Adds the mesh (and static collision) as children of parent.
func attach(parent: Node3D, with_collision := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build()
	parent.add_child(mi)
	if with_collision and not faces.is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)
	return mi
