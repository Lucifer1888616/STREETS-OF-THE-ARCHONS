class_name VehicleMesh
extends RefCounted
## Vehicles as a few bold solids: wedges, discs and prisms in flat colour. Front is -z.

const INK := Color(0.08, 0.06, 0.13)
const BONE := Color(0.93, 0.9, 0.8)
const GOLD := Color(0.96, 0.72, 0.12)
const RED := Color(0.86, 0.23, 0.16)
const TINT := Color(0.16, 0.3, 0.55)

static var _wheels := {}

# ---- primitives ----

## A convex side outline (z, y) pushed out to half width hw: flat sides, faceted top.
static func extrude(k: MeshKit, mat: Material, outline: Array, hw: float, col: Color, x0 := 0.0) -> void:
	var pts := outline.duplicate()
	var area := 0.0
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		area += (-a.x) * b.y - (-b.x) * a.y
	if area < 0.0:
		pts.reverse()  # counter-clockwise as seen from +x
	var at := func(p: Vector2, side: float) -> Vector3: return Vector3(x0 + side * hw, p.y, p.x)
	for i in range(1, pts.size() - 1):
		k.tri(mat, at.call(pts[0], 1.0), at.call(pts[i], 1.0), at.call(pts[i + 1], 1.0), col)
		k.tri(mat, at.call(pts[0], -1.0), at.call(pts[i + 1], -1.0), at.call(pts[i], -1.0), col.darkened(0.12))
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		k.cquad(mat, at.call(a, 1.0), at.call(a, -1.0), at.call(b, -1.0), at.call(b, 1.0), col.darkened(0.06))

## Upright disc facing along dir (+1 back, -1 front).
static func disc(k: MeshKit, mat: Material, c: Vector3, r: float, col: Color, dir := 1.0, sides := 10) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := c + Vector3(cos(a) * r, sin(a) * r, 0)
		var q := c + Vector3(cos(b) * r, sin(b) * r, 0)
		if dir > 0.0:
			k.tri(mat, c, p, q, col)
		else:
			k.tri(mat, c, q, p, col)

## Half-circle mudguard standing proud of a wheel.
static func arch(k: MeshKit, z: float, r: float, x: float, thick: float, col: Color) -> void:
	var outline := []
	for i in 7:
		var a := PI * i / 6.0
		outline.append(Vector2(z - cos(a) * r * 1.3, r + sin(a) * r * 1.3))
	extrude(k, Mats.paint(), outline, thick, col, x)

## Ring of points across the vehicle; kept for hulls built elsewhere.
static func _section(z: float, yb: float, yt: float, wm: float, wt: float) -> Array:
	var mid := (yb + yt) * 0.5
	return [Vector3(wm * 0.7, yb, z), Vector3(wm, mid, z), Vector3(wt, yt, z), Vector3(-wt, yt, z), Vector3(-wm, mid, z), Vector3(-wm * 0.7, yb, z)]

static func _other(col: Color, seed: int) -> Color:
	var list := [BONE, GOLD, RED, INK, Color(0.1, 0.55, 0.45)]
	var c: Color = list[seed % list.size()]
	return c if absf(c.get_luminance() - col.get_luminance()) > 0.15 else (BONE if col.get_luminance() < 0.5 else INK)

# ---- road vehicles ----

static func car(k: MeshKit, v: Vehicle) -> void:
	var spec: Dictionary = v.spec
	var w: float = spec.w
	var l: float = spec.l
	var h: float = spec.h
	var shape: String = spec.shape
	var col: Color = v.color
	var seed: int = absi(hash(spec.id))
	var trim := _other(col, seed)
	var paint := Mats.paint()
	var matte := Mats.vcol()
	var glow := Mats.vglow()
	var wr: float = spec.get("wheel", 0.36)
	var hover := shape == "hover"
	var heavy := shape in ["truck", "tow", "van", "bus"]
	var sill := 0.55 if hover else wr * 0.85
	var belt := maxf(sill + 0.4, h * (0.5 if heavy else 0.56))
	var hw := w * 0.5
	var f := -l * 0.5
	var r := l * 0.5
	var axles := [-l * 0.31, l * 0.31]
	if shape == "bus" or spec.get("six", false):
		axles = [-l * 0.33, l * 0.22, l * 0.36]

	# the hull: one strong outline per kind
	var hull: Array
	match shape:
		"sports":
			hull = [Vector2(f, sill), Vector2(r, sill), Vector2(r, belt + 0.12), Vector2(f + 0.15, sill + 0.14)]
		"muscle":
			hull = [Vector2(f, sill), Vector2(r, sill), Vector2(r, belt + 0.1), Vector2(l * 0.1, belt + 0.04), Vector2(f, belt - 0.2)]
		"lowrider":
			hull = [Vector2(f, sill), Vector2(f + 0.25, sill - 0.06), Vector2(r - 0.25, sill - 0.06), Vector2(r, sill), Vector2(r, belt - 0.04), Vector2(f, belt - 0.04)]
		"hover":
			hull = [Vector2(f, sill + 0.2), Vector2(f + l * 0.25, sill), Vector2(r - l * 0.15, sill), Vector2(r, sill + 0.25), Vector2(r - l * 0.2, belt), Vector2(f + l * 0.3, belt)]
		_:
			hull = [Vector2(f, sill), Vector2(r, sill), Vector2(r, belt), Vector2(f + 0.18, belt), Vector2(f, belt - 0.14)]
	extrude(k, paint, hull, hw, col)

	# cabin: a glass prism under a lid, shaped to the kind
	var cl: float = l * spec.get("cab", 0.46)
	var cz: float = l * spec.get("cab_z", 0.06)
	var front_rake := 0.5
	var back_rake := 0.35
	match shape:
		"truck", "tow":
			cz = -l * 0.2
			cl = l * 0.3
			back_rake = 0.0
			front_rake = 0.2
		"van", "bus":
			cz = l * 0.04
			cl = l * (0.9 if shape == "bus" else 0.8)
			front_rake = 0.35
			back_rake = 0.05
		"sports":
			front_rake = 0.9
			back_rake = 0.7
		"muscle":
			back_rake = 0.9
		"hover":
			front_rake = 0.9
			back_rake = 0.9
		"lowrider":
			front_rake = 0.3
			back_rake = 0.3
	var z0 := cz - cl * 0.5
	var z3 := cz + cl * 0.5
	var rise := h - belt
	var z1 := z0 + minf(rise * front_rake * 1.4, cl * 0.4)
	var z2 := z3 - minf(rise * back_rake * 1.4, cl * 0.35)
	var base := belt - 0.02
	var seat_z := z0 + minf(cl * 0.42, 1.25)
	v.seat = Vector3(-w * 0.21, h - 1.56, seat_z - 0.12)
	if shape == "open":
		extrude(k, Mats.glass(), [Vector2(z0, base), Vector2(z0 + 0.1, base), Vector2(z0 + 0.4, belt + 0.42), Vector2(z0 + 0.3, belt + 0.42)], hw * 0.9, TINT)
		for x in [-w * 0.22, w * 0.22]:
			k.cbox(matte, Vector3(x, belt + 0.22, cz + 0.3), Vector3(0.4, 0.5, 0.14), trim)
	else:
		extrude(k, Mats.glass(), [Vector2(z0, base), Vector2(z3, base), Vector2(z2, h - 0.08), Vector2(z1, h - 0.08)], hw * 0.86, TINT)
		var lid := trim if shape in ["lowrider", "sedan", "bus"] and seed % 2 == 0 else col
		extrude(k, paint, [Vector2(z1 - 0.08, h - 0.1), Vector2(z2 + 0.08, h - 0.1), Vector2(z2, h + 0.03), Vector2(z1, h + 0.03)], hw * 0.9, lid)
		for side in [-1.0, 1.0]:
			var x: float = side * hw * 0.87
			k.tube(paint, Vector3(x, base, z0), Vector3(x, h - 0.08, z1), 0.05, col, 4)
			k.tube(paint, Vector3(x, base, z3), Vector3(x, h - 0.08, z2), 0.06, col, 4)
			for i in (int(cl / 1.3) if shape in ["bus", "van"] else 1):
				var t := (i + 1.0) / ((int(cl / 1.3) if shape in ["bus", "van"] else 1) + 1.0)
				k.tube(paint, Vector3(x, base, lerpf(z0, z3, t)), Vector3(x, h - 0.08, lerpf(z1, z2, t)), 0.04, col, 4)
		# seats and a wheel, seen through the glass
		for x in [-w * 0.21, w * 0.21]:
			k.cbox(matte, Vector3(x, belt + 0.12, seat_z + 0.16), Vector3(w * 0.28, 0.34, 0.12), trim.darkened(0.3))
		for i in 8:
			var a := TAU * i / 8.0
			var b := TAU * (i + 1) / 8.0
			var c := Vector3(-w * 0.21, belt + 0.1, z0 + 0.36)
			k.tube(matte, c + Vector3(cos(a), sin(a), 0) * 0.16, c + Vector3(cos(b), sin(b), 0) * 0.16, 0.022, INK, 3)

	match shape:
		"truck", "tow":
			for side in [-1.0, 1.0]:
				k.cbox(paint, Vector3(side * (hw - 0.07), belt + 0.2, (z3 + r) * 0.5 + 0.05), Vector3(0.14, 0.42, r - z3 - 0.1), trim)
			k.cbox(paint, Vector3(0, belt + 0.2, r - 0.07), Vector3(w - 0.14, 0.42, 0.14), trim)
			if shape == "tow":
				extrude(k, paint, [Vector2(l * 0.1, belt), Vector2(l * 0.3, belt), Vector2(l * 0.5, belt + 1.5)], 0.09, GOLD)
		"muscle":
			extrude(k, paint, [Vector2(f + l * 0.12, belt - 0.14), Vector2(f + l * 0.3, belt - 0.06), Vector2(f + l * 0.3, belt + 0.18)], 0.3, INK)
		"sports":
			k.cbox(paint, Vector3(0, belt + 0.34, r - 0.15), Vector3(w * 1.02, 0.06, 0.34), trim)
			for x in [-w * 0.34, w * 0.34]:
				k.cbox(paint, Vector3(x, belt + 0.2, r - 0.15), Vector3(0.08, 0.24, 0.2), INK)
		"hover":
			for z in [-l * 0.3, l * 0.3]:
				k.loft(glow, [[Vector3(0, sill - 0.3, z), 0.1, 0.1, Color(0.2, 0.9, 1.0)], [Vector3(0, sill - 0.06, z), hw * 0.9, l * 0.16, Color(0.2, 0.9, 1.0)]], 10, true, true)
		"lowrider":
			k.cbox(glow, Vector3(0, belt + 0.1, f + 0.12), Vector3(0.1, 0.2, 0.1), GOLD, Basis.from_euler(Vector3(0.78, 0, 0.78)))

	# one emblem per model along each flank
	var mark_y := (sill + belt) * 0.5
	for side in [-1.0, 1.0]:
		var x: float = side * (hw + 0.008)
		match seed % 3:
			0:
				k.cbox(matte, Vector3(x, mark_y, 0), Vector3(0.012, 0.09, l * 0.8), trim)
			1:
				for i in 3:
					var z := -0.3 + i * 0.45
					k.tri(matte, Vector3(x, mark_y - 0.16, z), Vector3(x, mark_y - 0.16, z + 0.36) if side < 0 else Vector3(x, mark_y + 0.16, z + 0.18),
						Vector3(x, mark_y + 0.16, z + 0.18) if side < 0 else Vector3(x, mark_y - 0.16, z + 0.36), trim)
			_:
				k.cbox(matte, Vector3(x, mark_y, l * 0.02), Vector3(0.012, 0.26, 0.26), trim, Basis(Vector3.RIGHT, PI * 0.25))
	if spec.id == "ferryman_cab":
		k.cbox(glow, Vector3(0, h + 0.18, cz), Vector3(0.55, 0.22, 0.3), GOLD)

	# big round lamps, square tail blocks
	var nose_y := (sill + (belt - 0.14 if shape != "sports" else sill + 0.14)) * 0.5 + 0.02
	for side in [-1.0, 1.0]:
		var x: float = side * w * 0.3
		disc(k, matte, Vector3(x, nose_y, f - 0.012), 0.17, INK, -1.0)
		disc(k, glow, Vector3(x, nose_y, f - 0.02), 0.11, Color(1.0, 0.93, 0.65), -1.0)
		k.cbox(glow, Vector3(side * w * 0.34, belt - 0.17, r + 0.012), Vector3(0.22, 0.14, 0.02), RED)
	k.cbox(matte, Vector3(0, sill + 0.12, r + 0.014), Vector3(0.5, 0.15, 0.015), BONE)
	k.cbox(paint, Vector3(0, sill + 0.02, r + 0.04), Vector3(w * 0.92, 0.12, 0.1), INK)

	var bk := MeshKit.new()
	bk.cbox(Mats.paint(), Vector3.ZERO, Vector3(w * 0.98, 0.13, 0.14), BONE if shape in ["lowrider", "sedan", "muscle"] else INK)
	v.bumper = bk.attach(v.body_root, false)
	v.bumper.position = Vector3(0, sill + 0.02, f - 0.05)

	# garage extras
	if v.mods.get("spoiler", false):
		k.cbox(paint, Vector3(0, belt + 0.45, r - 0.1), Vector3(w * 1.05, 0.06, 0.36), trim)
		for x in [-w * 0.3, w * 0.3]:
			k.cbox(paint, Vector3(x, belt + 0.25, r - 0.1), Vector3(0.07, 0.42, 0.14), INK)
	if v.mods.has("neon"):
		var tube_col := Color(v.mods.neon)
		for x in [-hw * 0.9, hw * 0.9]:
			k.cbox(glow, Vector3(x, sill - 0.08, 0), Vector3(0.07, 0.07, l * 0.45), tube_col)
		k.card(Mats.neon_pool(tube_col), Vector3(-w * 1.5, 0.06, l * 0.75), Vector3(w * 1.5, 0.06, l * 0.75), Vector3(w * 1.5, 0.06, -l * 0.75), Vector3(-w * 1.5, 0.06, -l * 0.75))

	if not open_top(shape):
		var ck := MeshKit.new()
		var at := func(x: float, t: float) -> Vector3: return Vector3(x, lerpf(belt, h - 0.08, t), lerpf(z0, z1, t) - 0.03)
		for i in 7:
			var a := TAU * i / 7.0
			ck.tube(Mats.vcol(), at.call(-hw * 0.34, 0.5), at.call(-hw * 0.34 + cos(a) * 0.28, clampf(0.5 + sin(a) * 0.42, 0.04, 0.96)), 0.007, BONE, 3)
		v.cracks = ck.attach(v.body_root, false)
		v.cracks.visible = false

	if not hover:
		var style := "lowrider" if shape == "lowrider" else ("sport" if shape in ["sports", "muscle"] else ("heavy" if heavy else "plain"))
		style = v.mods.get("wheels", style)
		for z: float in axles:
			for side in [-1.0, 1.0]:
				arch(k, z, wr, side * (hw - 0.04), 0.1, trim if shape in ["lowrider", "muscle"] else col.darkened(0.3))
				v.add_wheel(Vector3(side * (hw + 0.02), wr, z), wr, 0.34 if heavy or shape == "muscle" else 0.26, style)

static func open_top(shape: String) -> bool:
	return shape == "open"

## A wheel is a black disc with one loud mark that shows it turning.
static func wheel(r: float, width: float, style: String) -> ArrayMesh:
	var key := "%.2f|%.2f|%s" % [r, width, style]
	if _wheels.has(key):
		return _wheels[key]
	var k := MeshKit.new()
	var m := Mats.vcol()
	var mark: Color = {"lowrider": GOLD, "sport": RED, "heavy": Color(0.1, 0.55, 0.45)}.get(style, BONE)
	var sides := 14
	var h := width * 0.5
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(0, sin(a) * r, cos(a) * r)
		var q := Vector3(0, sin(b) * r, cos(b) * r)
		var x := Vector3(h, 0, 0)
		k.cquad(m, x + p, x + q, -x + q, -x + p, INK)
		k.cquad(m, -x + p, -x + q, x + q, x + p, INK)
		for side in [-1.0, 1.0]:
			var c: Vector3 = x * side
			k.tri(m, c, c + p, c + q, INK)
			k.tri(m, c, c + q, c + p, INK)
			for layer in [[0.62, mark, 1.04], [0.4, INK, 1.07], [0.16, mark, 1.1]]:
				var d: Vector3 = c * layer[2]
				k.tri(m, d, d + p * layer[0], d + q * layer[0], layer[1])
				k.tri(m, d, d + q * layer[0], d + p * layer[0], layer[1])
	for side in [-1.0, 1.0]:
		var spokes: int = {"lowrider": 8, "sport": 3, "heavy": 4}.get(style, 1)
		for i in spokes:
			var a := TAU * i / spokes
			k.tube(m, Vector3(side * h * 1.14, 0, 0), Vector3(side * h * 1.14, sin(a) * r * 0.6, cos(a) * r * 0.6), r * 0.05, mark, 4)
	_wheels[key] = k.build()
	return _wheels[key]

# ---- two wheels, water and air ----

static func bike(k: MeshKit, v: Vehicle) -> void:
	var l: float = v.spec.l
	var col: Color = v.color
	var paint := Mats.paint()
	var matte := Mats.vcol()
	var pedal: bool = v.spec.shape == "pedal"
	var zf := -l * 0.38
	var zr := l * 0.38
	var r := 0.34
	var head := Vector3(0, 0.95, zf + 0.2)
	if pedal:
		var crank := Vector3(0, 0.34, 0.05)
		var seat := Vector3(0, 0.82, 0.2)
		for bar in [[head, seat], [head, crank], [crank, seat], [seat, Vector3(0, r, zr)], [crank, Vector3(0, r, zr)]]:
			k.tube(paint, bar[0], bar[1], 0.035, col, 4)
		k.cbox(matte, seat + Vector3(0, 0.06, 0.02), Vector3(0.14, 0.06, 0.3), INK)
	else:
		extrude(k, paint, [Vector2(zf + 0.28, 0.66), Vector2(0.1, 0.6), Vector2(zr, 0.92), Vector2(-0.1, 1.04)], 0.17, col)
		extrude(k, matte, [Vector2(-0.28, 0.3), Vector2(0.24, 0.3), Vector2(0.1, 0.66), Vector2(-0.16, 0.66)], 0.13, _other(col, absi(hash(v.spec.id))))
		disc(k, Mats.vglow(), Vector3(0, 0.95, zf + 0.02), 0.12, Color(1.0, 0.93, 0.65), -1.0)
		k.cbox(Mats.vglow(), Vector3(0, 0.9, zr + 0.04), Vector3(0.14, 0.1, 0.04), RED)
		k.tube(matte, Vector3(0.16, 0.36, -0.1), Vector3(0.18, 0.42, zr + 0.15), 0.06, BONE, 5)
	for side in [-1.0, 1.0]:
		k.tube(matte, Vector3(side * 0.09, r, zf), head + Vector3(side * 0.07, 0.06, 0), 0.03, BONE, 4)
		k.tube(matte, Vector3(side * 0.09, r, zr), Vector3(side * 0.07, 0.48 if not pedal else 0.34, 0.06), 0.03, INK, 4)
		k.tube(matte, head + Vector3(0, 0.12, 0.02), head + Vector3(side * 0.34, 0.17, 0.1), 0.028, INK, 4)
	for z in [zf, zr]:
		v.add_wheel(Vector3(0, r, z), r, 0.08 if pedal else 0.16, "sport")

static func boat(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var l: float = v.spec.l
	var col: Color = v.color
	var paint := Mats.paint()
	var matte := Mats.vcol()
	var hw := w * 0.5
	var outline := [Vector2(0, -l * 0.56), Vector2(hw, -l * 0.12), Vector2(hw, l * 0.46), Vector2(-hw, l * 0.46), Vector2(-hw, -l * 0.12)]
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var top_a := Vector3(a.x, 0.62, a.y)
		var top_b := Vector3(b.x, 0.62, b.y)
		var low_a := Vector3(a.x * 0.6, 0.02, a.y * 0.9)
		var low_b := Vector3(b.x * 0.6, 0.02, b.y * 0.9)
		k.cquad(paint, low_b, low_a, top_a, top_b, col)
		k.cquad(paint, low_a, low_b, top_b, top_a, col)
		k.tri(matte, Vector3(0, 0.6, l * 0.1), top_b, top_a, BONE)
		k.tube(matte, top_a, top_b, 0.05, INK, 4)
	extrude(k, Mats.glass(), [Vector2(-l * 0.1, 0.62), Vector2(-l * 0.04, 0.62), Vector2(l * 0.01, 1.08), Vector2(-l * 0.02, 1.08)], hw * 0.6, TINT)
	for x in [-w * 0.2, w * 0.2]:
		k.cbox(matte, Vector3(x, 0.86, l * 0.2), Vector3(0.45, 0.46, 0.14), _other(col, 2))
	k.cbox(paint, Vector3(0, 0.7, l * 0.52), Vector3(0.45, 0.55, 0.34), INK)

static func heli(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var l: float = v.spec.l
	var h: float = v.spec.h
	var col: Color = v.color
	var matte := Mats.vcol()
	var paint := Mats.paint()
	var rings := []
	for i in 7:
		var a := -PI * 0.5 + PI * i / 6.0
		rings.append([Vector3(0, h * 0.5 + sin(a) * h * 0.34, -l * 0.18), maxf(0.02, cos(a) * w * 0.55), maxf(0.02, cos(a) * l * 0.24), col])
	k.loft(paint, rings, 8)
	disc(k, Mats.vglow(), Vector3(0, h * 0.55, -l * 0.425), h * 0.17, TINT.lightened(0.2), -1.0, 8)
	k.tube(paint, Vector3(0, h * 0.55, 0), Vector3(0, h * 0.62, l * 0.56), 0.13, col, 4)
	extrude(k, paint, [Vector2(l * 0.48, h * 0.55), Vector2(l * 0.58, h * 0.55), Vector2(l * 0.64, h * 0.95)], 0.06, _other(col, 1))
	for side in [-1.0, 1.0]:
		k.tube(matte, Vector3(side * w * 0.46, 0.1, -l * 0.36), Vector3(side * w * 0.46, 0.1, l * 0.1), 0.06, INK, 4)
		for z in [-l * 0.24, -l * 0.04]:
			k.tube(matte, Vector3(side * w * 0.46, 0.1, z), Vector3(side * w * 0.28, h * 0.26, z), 0.045, INK, 4)
	k.tube(matte, Vector3(0, h * 0.8, -l * 0.18), Vector3(0, h * 0.95, -l * 0.18), 0.09, BONE)
	var r := v.add_rotor(Vector3(0, h * 0.95, -l * 0.18))
	var blades := MeshKit.new()
	for i in 4:
		var b := Basis(Vector3.UP, i * PI * 0.5)
		blades.cbox(matte, b * Vector3(l * 0.3, 0, 0), Vector3(l * 0.54, 0.03, 0.24), INK if i % 2 == 0 else GOLD, b)
	blades.attach(r, false)

static func plane(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var l: float = v.spec.l
	var h: float = v.spec.h
	var col: Color = v.color
	var matte := Mats.vcol()
	var paint := Mats.paint()
	var y := h * 0.5
	extrude(k, paint, [Vector2(-l * 0.5, y - 0.2), Vector2(-l * 0.3, y - 0.45), Vector2(l * 0.5, y), Vector2(l * 0.5, y + 0.15), Vector2(-l * 0.3, y + 0.42), Vector2(-l * 0.5, y + 0.22)], 0.4, col)
	extrude(k, Mats.glass(), [Vector2(-l * 0.24, y + 0.4), Vector2(l * 0.05, y + 0.32), Vector2(-l * 0.1, y + 0.82)], 0.3, TINT)
	for side in [-1.0, 1.0]:
		var a := Vector3(side * 0.4, y, -l * 0.24)
		var b := Vector3(side * w * 0.62, y + 0.15, l * 0.04)
		var c := Vector3(side * 0.4, y, l * 0.08)
		var trim := _other(col, 1)
		k.tri(paint, a, b, c, trim)
		k.tri(paint, a, c, b, trim)
		k.tri(paint, Vector3(side * 0.2, y + 0.1, l * 0.32), Vector3(side * 1.6, y + 0.1, l * 0.5), Vector3(side * 0.2, y + 0.1, l * 0.5), trim)
		k.tri(paint, Vector3(side * 0.2, y + 0.1, l * 0.32), Vector3(side * 0.2, y + 0.1, l * 0.5), Vector3(side * 1.6, y + 0.1, l * 0.5), trim)
		k.tube(matte, Vector3(side * 0.9, 0.28, -l * 0.15), Vector3(side * 0.35, y - 0.3, -l * 0.15), 0.05, INK, 4)
		v.add_wheel(Vector3(side * 0.9, 0.28, -l * 0.15), 0.28, 0.16, "plain")
	v.add_wheel(Vector3(0, 0.2, l * 0.42), 0.2, 0.12, "plain")
	extrude(k, paint, [Vector2(l * 0.32, y + 0.12), Vector2(l * 0.5, y + 0.12), Vector2(l * 0.54, y + 1.15)], 0.05, _other(col, 1))
	var r := v.add_rotor(Vector3(0, y, -l * 0.52))
	var prop := MeshKit.new()
	prop.cbox(matte, Vector3.ZERO, Vector3(1.9, 0.18, 0.04), INK)
	disc(prop, Mats.vglow(), Vector3(0, 0, -0.06), 0.16, GOLD, -1.0)
	prop.attach(r, false)

static func saucer(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var h: float = v.spec.h
	var col: Color = v.color
	var r := w * 0.5
	var P := func(y: float) -> Vector3: return Vector3(0, y, 0)
	k.loft(Mats.paint(), [[P.call(h * 0.3), r * 0.2, r * 0.2, INK], [P.call(h * 0.45), r * 1.1, r * 1.1, col], [P.call(h * 0.56), r * 0.5, r * 0.5, col]], 7, true, true)
	k.loft(Mats.vglow(), [[P.call(h * 0.62), r * 0.3, r * 0.3, GOLD], [P.call(h * 1.0), 0.02, 0.02, BONE]], 4, false, true)
	k.loft(Mats.vglow(), [[P.call(0.0), 0.02, 0.02, Color(0.2, 0.9, 1.0)], [P.call(h * 0.26), r * 0.24, r * 0.24, Color(0.2, 0.9, 1.0)]], 4)
	for i in 14:
		var a := TAU * i / 14.0
		k.cbox(Mats.vglow(), Vector3(cos(a) * r * 1.35, h * 0.46, sin(a) * r * 1.35), Vector3(0.22, 0.22, 0.22), [RED, GOLD, BONE][i % 3], Basis.from_euler(Vector3(0.7, a, 0.7)))
