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

## Flat-shaded quad painted with one vertex colour (same winding rule as quad()).
func cquad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	quad(mat, a, b, c, d, Vector2.ONE, col, col)

## Box in vertex colour, optionally rotated.
func cbox(mat: Material, centre: Vector3, size: Vector3, col: Color, basis := Basis()) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3:
		return centre + basis * Vector3(x * h.x, y * h.y, z * h.z)
	for s in [[-1, 1, 1, 1], [1, 1, 1, -1], [1, -1, -1, -1], [-1, -1, -1, 1]]:
		cquad(mat, p.call(s[0], -1, s[1]), p.call(s[2], -1, s[3]), p.call(s[2], 1, s[3]), p.call(s[0], 1, s[1]), col)
	cquad(mat, p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1), col)
	cquad(mat, p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1), col.darkened(0.35))

## Round bar between two points.
func tube(mat: Material, a: Vector3, b: Vector3, r: float, col: Color, sides := 6) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in sides:
		var d0 := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var d1 := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		cquad(mat, a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r, col)

## Smooth surface of revolution-like rings. Each ring: [centre, rx, rz, colour]. Bottom to top.
func loft(mat: Material, rings: Array, sides := 8, cap_top := true, cap_bottom := false, offset := Transform3D()) -> void:
	var st := _tool(mat)
	var point := func(k: int, i: int) -> Array:
		var r: Array = rings[k]
		var a := TAU * (i % sides) / sides
		var p: Vector3 = r[0] + Vector3(cos(a) * r[1], 0, sin(a) * r[2])
		var n := Vector3(cos(a) / maxf(r[1], 0.001), 0, sin(a) / maxf(r[2], 0.001)).normalized()
		var lo: Array = rings[maxi(k - 1, 0)]
		var hi: Array = rings[mini(k + 1, rings.size() - 1)]
		var dy: float = hi[0].y - lo[0].y
		if absf(dy) > 0.001:
			n.y = ((lo[1] + lo[2]) - (hi[1] + hi[2])) * 0.5 / dy
		return [offset * p, (offset.basis * n).normalized(), r[3]]
	var emit := func(v: Array) -> void:
		st.set_normal(v[1])
		st.set_uv(Vector2.ZERO)
		st.set_color(v[2])
		st.add_vertex(v[0])
	for k in rings.size() - 1:
		for i in sides:
			var bl: Array = point.call(k, i + 1)
			var br: Array = point.call(k, i)
			var tr: Array = point.call(k + 1, i)
			var tl: Array = point.call(k + 1, i + 1)
			for v in [bl, tr, br, bl, tl, tr]:
				emit.call(v)
	for end in [[cap_top, rings.size() - 1, Vector3.UP], [cap_bottom, 0, Vector3.DOWN]]:
		if not end[0]:
			continue
		var r: Array = rings[end[1]]
		var n: Vector3 = (offset.basis * end[2]).normalized()
		for i in sides:
			var a: Vector3 = point.call(end[1], i)[0]
			var b: Vector3 = point.call(end[1], i + 1)[0]
			var tri := [offset * (r[0] as Vector3), a, b] if end[2] == Vector3.UP else [offset * (r[0] as Vector3), b, a]
			for p in tri:
				emit.call([p, n, r[3]])

## Flat card with explicit 0..1 texture coordinates: a, b at v=1 and c, d at v=0.
func card(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col := Color.WHITE) -> void:
	quad(mat, a, b, c, d, Vector2.ONE, col, col)

## Invisible collision box, for shapes drawn with non-colliding lofts and bars.
func solid(centre: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3:
		return centre + Vector3(x * h.x, y * h.y, z * h.z)
	for q in [[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]], [[1, -1, -1], [-1, -1, -1], [-1, 1, -1], [1, 1, -1]],
			[[1, -1, 1], [1, -1, -1], [1, 1, -1], [1, 1, 1]], [[-1, -1, -1], [-1, -1, 1], [-1, 1, 1], [-1, 1, -1]],
			[[-1, 1, 1], [1, 1, 1], [1, 1, -1], [-1, 1, -1]]]:
		for i in [0, 2, 1, 0, 3, 2]:
			faces.append(p.call(q[i][0], q[i][1], q[i][2]))

func build() -> ArrayMesh:
	var merged := {}  # material actually used -> vertex arrays
	for m: Material in _st:
		var arr: Array = (_st[m] as SurfaceTool).commit_to_arrays()
		var use: Material = m
		if Mats.bake.has(m):
			use = Mats.bake[m][0]
			var tint: Color = Mats.bake[m][1]
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			for i in cols.size():
				cols[i] = cols[i] * tint
			arr[Mesh.ARRAY_COLOR] = cols
		if not merged.has(use):
			merged[use] = arr
			continue
		var into: Array = merged[use]
		for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			var joined = into[slot]
			joined.append_array(arr[slot])
			into[slot] = joined
	var mesh := ArrayMesh.new()
	for use: Material in merged:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged[use])
		mesh.surface_set_material(mesh.get_surface_count() - 1, use)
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
