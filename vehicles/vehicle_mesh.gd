class_name VehicleMesh
extends RefCounted
## Builds shaped low-polygon vehicle bodies from the catalogue dimensions. Front is -z.

const GLASS := Color(0.07, 0.11, 0.17)
const TINT := Color(0.16, 0.24, 0.3)
const LEATHER := Color(0.3, 0.2, 0.14)
const DARK := Color(0.06, 0.06, 0.07)
const CHROME := Color(0.72, 0.74, 0.78)
const HEAD := Color(1.0, 0.96, 0.8)
const TAIL := Color(0.85, 0.06, 0.04)
const AMBER := Color(1.0, 0.55, 0.05)

static var _wheels := {}

## Cross-section: rounded box from (yb) to (yt), half width wm at the flanks, wt at the top.
## The beltline has tumblehome and the deck is crowned, so smooth shading reads as pressed steel.
static func _section(z: float, yb: float, yt: float, wm: float, wt: float) -> Array:
	var h := yt - yb
	var half := [Vector2(wm * 0.82, yb), Vector2(wm * 0.965, yb + h * 0.07), Vector2(wm, yb + h * 0.3), Vector2(wm * 1.008, yb + h * 0.52),
		Vector2(wm * 0.985, yb + h * 0.72), Vector2(lerpf(wm, wt, 0.6), yt - h * 0.1), Vector2(wt * 0.93, yt - h * 0.025),
		Vector2(wt * 0.7, yt), Vector2(wt * 0.3, yt + h * 0.022)]
	var pts := []
	for p in half:
		pts.append(Vector3(p.x, p.y, z))
	for i in range(half.size() - 1, -1, -1):
		pts.append(Vector3(-half[i].x, half[i].y, z))
	return pts

## Skin consecutive sections (front to back) with smooth normals and close both ends.
static func shell(k: MeshKit, sections: Array, col: Color, mat: Material = null) -> void:
	var m: Material = mat if mat != null else Mats.paint()
	var n: int = sections[0].size()
	var count := sections.size()
	var normals := []
	for s in count:
		var row := PackedVector3Array()
		row.resize(n)
		normals.append(row)
	for s in count - 1:
		for i in n:
			var j := (i + 1) % n
			var p: Vector3 = sections[s + 1][i]
			var q: Vector3 = sections[s][i]
			var r: Vector3 = sections[s][j]
			var t: Vector3 = sections[s + 1][j]
			var face := (q - p).cross(t - p) + (r - q).cross(t - q)
			for v in [[s, i], [s, j], [s + 1, i], [s + 1, j]]:
				normals[v[0]][v[1]] += face
	var st := k._tool(m)
	var emit := func(s: int, i: int, c: Color) -> void:
		st.set_normal((normals[s][i] as Vector3).normalized())
		st.set_uv(Vector2.ZERO)
		st.set_color(c)
		st.add_vertex(sections[s][i])
	for s in count - 1:
		for i in n:
			var j := (i + 1) % n
			# the underside is left dark, and the sills pick up road grime
			var c := col.darkened(0.65) if i == n - 1 else col
			var low := i <= 0 or i >= n - 2
			if low and i != n - 1:
				c = col.darkened(0.3)
			# outward winding: (s+1,i) (s,j) (s,i) and (s+1,i) (s+1,j) (s,j)
			for v in [[s + 1, i], [s, j], [s, i], [s + 1, i], [s + 1, j], [s, j]]:
				emit.call(v[0], v[1], c)
	for end in [0, count - 1]:
		var sec: Array = sections[end]
		var mid := Vector3.ZERO
		for p in sec:
			mid += p
		mid /= n
		for i in n:
			var p0: Vector3 = sec[i]
			var p1: Vector3 = sec[(i + 1) % n]
			if end == 0:
				k.tri(m, mid, p1, p0, col.darkened(0.1))
			else:
				k.tri(m, mid, p0, p1, col.darkened(0.1))

static func _flat(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func car(k: MeshKit, v: Vehicle) -> void:
	var spec: Dictionary = v.spec
	var w: float = spec.w
	var l: float = spec.l
	var h: float = spec.h
	var shape: String = spec.shape
	var col: Color = v.color
	var paint := Mats.paint()
	var matte := Mats.vcol()
	var glow := Mats.vglow()
	var wr: float = spec.get("wheel", 0.36)
	var hover := shape == "hover"
	var heavy := shape in ["truck", "tow", "van", "bus"]
	var sill := 0.55 if hover else wr * 0.72
	var belt := maxf(sill + 0.42, h * (0.56 if shape in ["lowrider", "sedan", "muscle", "sports", "hover", "open"] else 0.5))
	var hw := w * 0.5
	var front := -l * 0.5
	var back := l * 0.5
	var axles := [-l * 0.31, l * 0.31]
	if shape == "bus" or spec.get("six", false):
		axles = [-l * 0.33, l * 0.22, l * 0.35]
	# --- lower body with wheel arches ---
	var stations := {front: true, front + 0.05: true, front + 0.14: true, front + 0.3: true, back - 0.3: true, back - 0.14: true, back - 0.05: true, back: true}
	var arch := wr * 1.18
	if not hover:
		for az in axles:
			for t in [-1.0, -0.88, -0.66, -0.36, 0.0, 0.36, 0.66, 0.88, 1.0]:
				stations[clampf(az + t * arch, front, back)] = true
			stations[clampf(az - arch - 0.03, front, back)] = true
			stations[clampf(az + arch + 0.03, front, back)] = true
	for i in 9:
		stations[lerpf(front, back, i / 8.0)] = true
	var zs := stations.keys()
	zs.sort()
	var nose_drop := 0.2 if shape in ["sports", "hover"] else (0.05 if heavy else 0.11)
	var tail_drop := 0.02 if shape in ["sports", "muscle", "lowrider"] else 0.06
	var seed: int = absi(hash(spec.id))
	var sections := []
	for z: float in zs:
		var t: float = (z - front) / l
		var yt := belt - nose_drop * clampf(1.0 - t / 0.3, 0.0, 1.0) - tail_drop * clampf((t - 0.8) / 0.2, 0.0, 1.0)
		var wm := hw * (1.0 - (0.13 if not heavy else 0.04) * pow(absf(t - 0.5) * 2.0, 5.0))
		var yb := sill
		if not hover:
			for az in axles:
				var d: float = absf(z - az) / arch
				if d <= 1.0:
					yb = maxf(yb, wr + sqrt(1.0 - d * d) * wr * 1.12)
		var edge := minf(z - front, back - z)
		if edge < 0.3:  # roll the nose and tail over
			var round_off := pow(1.0 - edge / 0.3, 2.0)
			wm *= 1.0 - 0.1 * round_off
			yt -= 0.09 * round_off
		# flare over the wheels
		if not hover:
			for az in axles:
				var f := 1.0 - clampf(absf(z - az) / (arch * 1.15), 0.0, 1.0)
				wm *= 1.0 + 0.035 * sqrt(f)
		yt = maxf(yt, yb + 0.1)
		if z == front or z == back:
			sections.append(_section(z, yb + 0.06, yt - 0.07, wm * 0.9, wm * 0.8))
		else:
			sections.append(_section(z, yb, yt, wm, wm * 0.94))
	shell(k, sections, col)
	var glaze := Mats.glass()
	# dark wheel wells and floor
	if not hover:
		var well_top := minf(belt - nose_drop - 0.12, wr * 1.9)
		k.cbox(matte, _flat(0, (well_top + wr * 0.6) * 0.5, 0), Vector3(w * 0.6, maxf(0.1, well_top - wr * 0.6), l * 0.82), DARK)
	# --- cabin ---
	var cab_len: float = l * spec.get("cab", 0.46)
	var cz: float = l * spec.get("cab_z", 0.06)
	var rake_f := 0.55
	var rake_r := 0.4
	match shape:
		"truck", "tow":
			cz = -l * 0.2
			cab_len = l * 0.3
			rake_f = 0.35
			rake_r = 0.05
		"bus":
			cz = l * 0.01
			cab_len = l * 0.95
			rake_f = 0.12
			rake_r = 0.05
		"van":
			cz = l * 0.07
			cab_len = l * 0.82
			rake_f = 0.5
			rake_r = 0.06
		"muscle":
			rake_r = 0.75
		"sports":
			rake_f = 0.75
			rake_r = 0.7
		"hover":
			rake_f = 0.8
			rake_r = 0.7
	var z0 := cz - cab_len * 0.5            # windscreen base
	var z3 := cz + cab_len * 0.5            # rear window base
	var rise := h - belt
	var z1 := z0 + minf(rise * rake_f * 1.5, cab_len * 0.4)
	var z2 := z3 - minf(rise * rake_r * 1.5, cab_len * 0.35)
	var bw := hw * 0.93                      # half width at the belt line
	var tw := hw * (0.93 if heavy else 0.76) # half width at the roof
	var roof_y := h
	if shape == "open":
		var wy := belt + 0.42
		k.cquad(paint, _flat(bw, belt, z0), _flat(-bw, belt, z0), _flat(-tw, wy, z0 + 0.3), _flat(tw, wy, z0 + 0.3), GLASS)
		k.cquad(paint, _flat(-bw, belt, z0), _flat(bw, belt, z0), _flat(tw, wy, z0 + 0.3), _flat(-tw, wy, z0 + 0.3), GLASS)
		k.tube(matte, _flat(-tw, wy, z0 + 0.3), _flat(tw, wy, z0 + 0.3), 0.025, CHROME)
		for x in [-w * 0.22, w * 0.22]:
			var seat := Color(0.45, 0.25, 0.14)
			k.cbox(matte, _flat(x, belt + 0.06, cz + 0.05), Vector3(0.48, 0.14, 0.5), seat)
			k.cbox(matte, _flat(x, belt + 0.28, cz + 0.34), Vector3(0.48, 0.5, 0.14), seat, Basis(Vector3.RIGHT, -0.2))
		k.cbox(matte, _flat(0, belt + 0.02, z0 + 0.25), Vector3(w * 0.86, 0.1, 0.28), DARK)
		v.hips = Vector3(-w * 0.22, belt + 0.23, cz + 0.02)
		v.seat = v.hips - Vector3(0, 0.56, 0)
		v.wheel_at = Vector3(-w * 0.22, belt + 0.2, cz - 0.48)
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			k.tube(matte, v.wheel_at + Vector3(cos(a) * 0.17, sin(a) * 0.15, -sin(a) * 0.05), v.wheel_at + Vector3(cos(b) * 0.17, sin(b) * 0.15, -sin(b) * 0.05), 0.018, DARK, 4)
	else:
		var bl := _flat(-bw, belt - 0.02, z0)
		var br := _flat(bw, belt - 0.02, z0)
		var rl := _flat(-tw, roof_y - 0.07, z1)
		var rr := _flat(tw, roof_y - 0.07, z1)
		var el := _flat(-tw, roof_y - 0.07, z2)
		var er := _flat(tw, roof_y - 0.07, z2)
		var tl := _flat(-bw, belt - 0.02, z3)
		var tr := _flat(bw, belt - 0.02, z3)
		var is_bus := shape == "bus"
		# curved windscreen: bulged through the middle column
		var wm0 := _flat(0, belt - 0.02, z0 - 0.09)
		var wm1 := _flat(0, roof_y - 0.06, z1 - 0.07)
		k.cquad(glaze, br, wm0, wm1, rr, TINT)
		k.cquad(glaze, wm0, bl, rl, wm1, TINT)
		k.cquad(glaze if not heavy or is_bus else paint, tl, tr, er, el, TINT if not heavy or is_bus else col)
		k.cquad(glaze, tr, br, rr, er, TINT)                     # right glass
		k.cquad(glaze, bl, tl, el, rl, TINT)                     # left glass
		# roof with a slight crown
		var roofsec := []
		for z: float in [z1 - 0.04, (z1 + z2) * 0.5, z2 + 0.04]:
			var lift := 0.025 if z == (z1 + z2) * 0.5 else 0.0
			roofsec.append(_section(z, roof_y - 0.1, roof_y + lift, tw * 1.03, tw * 0.95))
		var roof_col := col
		if shape in ["lowrider", "sedan"] and seed % 3 == 0 and not spec.get("light_bar", false):
			roof_col = Color(0.88, 0.85, 0.76) if seed % 2 == 0 else Color(0.09, 0.08, 0.08)  # two-tone or vinyl top
		shell(k, roofsec, roof_col, matte if roof_col != col else paint)
		_interior(k, v, shape, w, belt, roof_y, z0, z3, cz, cab_len)
		# pillars
		for side in [-1.0, 1.0]:
			k.tube(paint, _flat(side * bw, belt - 0.02, z0), _flat(side * tw, roof_y - 0.07, z1), 0.035, col, 5)
			k.tube(paint, _flat(side * bw, belt - 0.02, z3), _flat(side * tw, roof_y - 0.07, z2), 0.045 if heavy else 0.06, col, 5)
			var posts := 1
			if shape in ["bus", "van"]:
				posts = int(cab_len / 1.25)
			for i in posts:
				var f := (i + 1.0) / (posts + 1.0)
				k.tube(paint, _flat(side * (bw + 0.008), belt - 0.02, lerpf(z0, z3, f)), _flat(side * (tw + 0.008), roof_y - 0.07, lerpf(z1, z2, f)), 0.035, col, 4)
		if shape == "van":
			for side in [-1.0, 1.0]:
				k.cquad(paint, _flat(side * (bw + 0.02), belt, cz + cab_len * 0.05), _flat(side * (bw + 0.02), belt, z3 - 0.06),
					_flat(side * (tw + 0.02), roof_y - 0.12, z2 - 0.05), _flat(side * (tw + 0.02), roof_y - 0.12, cz + cab_len * 0.05), col)
				k.cquad(paint, _flat(side * (bw + 0.02), belt, z3 - 0.06), _flat(side * (bw + 0.02), belt, cz + cab_len * 0.05),
					_flat(side * (tw + 0.02), roof_y - 0.12, cz + cab_len * 0.05), _flat(side * (tw + 0.02), roof_y - 0.12, z2 - 0.05), col)
		# mirrors
		for side in [-1.0, 1.0]:
			k.cbox(paint, _flat(side * (hw + 0.1), belt + 0.1, z0 + 0.14), Vector3(0.16, 0.11, 0.09), col)
			k.tube(matte, _flat(side * bw, belt + 0.02, z0 + 0.15), _flat(side * (hw + 0.06), belt + 0.08, z0 + 0.14), 0.015, DARK, 4)
	# --- truck bed, wrecker boom ---
	if shape in ["truck", "tow"]:
		var bz0 := z3 + 0.08
		for side in [-1.0, 1.0]:
			k.cbox(paint, _flat(side * (hw - 0.08), belt + 0.2, (bz0 + back) * 0.5), Vector3(0.12, 0.44, back - bz0), col)
			k.tube(matte, _flat(side * (hw - 0.08), belt + 0.44, bz0), _flat(side * (hw - 0.08), belt + 0.44, back - 0.05), 0.03, CHROME, 5)
		k.cbox(paint, _flat(0, belt + 0.18, back - 0.07), Vector3(w - 0.16, 0.4, 0.12), col)
		k.cbox(matte, _flat(0, belt + 0.01, (bz0 + back) * 0.5), Vector3(w - 0.3, 0.04, back - bz0 - 0.2), DARK.lightened(0.1))
		if shape == "tow":
			k.tube(matte, _flat(0, belt, l * 0.18), _flat(0, belt + 1.3, l * 0.36), 0.09, AMBER)
			k.tube(matte, _flat(0, belt + 1.3, l * 0.36), _flat(0, belt + 0.55, l * 0.55), 0.025, DARK, 4)
			k.cbox(glow, _flat(0, roof_y + 0.08, cz), Vector3(0.7, 0.1, 0.22), AMBER)
	# --- shape trim ---
	var hood_y := belt - nose_drop * 0.45
	match shape:
		"muscle":
			k.cbox(matte, _flat(0, hood_y + 0.07, front + l * 0.2), Vector3(0.55, 0.12, 0.75), DARK)
			for x in [-0.28, 0.28]:
				k.cbox(paint, _flat(x, belt + 0.012, back - l * 0.1), Vector3(0.16, 0.015, l * 0.18), Color(0.92, 0.92, 0.9))
		"sports":
			for x in [-w * 0.34, w * 0.34]:
				k.cbox(matte, _flat(x, belt + 0.1, back - 0.25), Vector3(0.07, 0.2, 0.14), DARK)
			k.cbox(paint, _flat(0, belt + 0.22, back - 0.23), Vector3(w * 0.96, 0.055, 0.32), col, Basis(Vector3.RIGHT, -0.08))
		"lowrider":
			k.tube(matte, _flat(0, hood_y + 0.02, front + 0.05), _flat(0, hood_y + 0.16, front + 0.12), 0.025, Color(0.95, 0.75, 0.2), 5)
		"hover":
			k.cbox(glow, _flat(0, sill - 0.16, 0), Vector3(w * 0.62, 0.08, l * 0.72), Color(0.3, 0.85, 1.0))
			for x in [-hw - 0.04, hw + 0.04]:
				k.cbox(paint, _flat(x, sill + 0.14, l * 0.24), Vector3(0.13, 0.3, l * 0.4), col.darkened(0.2))
				k.tube(glow, _flat(x, sill + 0.14, l * 0.44), _flat(x, sill + 0.14, l * 0.49), 0.12, Color(0.4, 0.9, 1.0), 8)
	# --- front and rear fascia, built to fit the end sections ---
	_fascia(k, v, sections[0], sections[-1], front, back, sill, seed)
	_details(k, v, shape, seed, {"hw": hw, "belt": belt, "sill": sill, "front": front, "back": back, "z0": z0, "z3": z3,
		"z1": z1, "z2": z2, "roof": roof_y, "bw": bw, "tw": tw, "cz": cz, "axles": axles, "arch": arch, "hood": hood_y})
	# side trim: chrome strip, door seams, handles
	var side_x := hw * 0.992
	for side in [-1.0, 1.0]:
		var x: float = side * side_x
		if shape in ["lowrider", "sedan", "muscle", "open"]:
			k.cbox(matte, _flat(x, belt - 0.13, 0.02), Vector3(0.02, 0.035, l * 0.86), CHROME)
		var doors := [z0 + 0.12, cz + 0.05]
		if shape in ["sedan", "lowrider", "hover"]:
			doors.append(z3 - 0.2)
		if shape == "bus":
			doors = [front + 0.5, front + 1.6]
		for dz: float in doors:
			var clear := true
			for az in axles:
				if absf(dz - az) < arch:
					clear = false
			k.cbox(matte, _flat(x, (belt + (sill if clear else wr * 2.2)) * 0.5, dz), Vector3(0.012, maxf(0.1, belt - (sill if clear else wr * 2.2) - 0.08), 0.018), col.darkened(0.6))
			k.cbox(matte, _flat(side * (side_x + 0.008), belt - 0.07, dz + 0.3), Vector3(0.02, 0.035, 0.13), CHROME)
	# garage extras
	if v.mods.get("spoiler", false):
		for x in [-w * 0.3, w * 0.3]:
			k.cbox(matte, _flat(x, belt + 0.14, back - 0.2), Vector3(0.07, 0.3, 0.14), DARK)
		k.cbox(paint, _flat(0, belt + 0.31, back - 0.18), Vector3(w * 0.98, 0.05, 0.34), col, Basis(Vector3.RIGHT, -0.1))
	if v.mods.has("neon"):
		var tube_col := Color(v.mods.neon)
		for x in [-hw * 0.9, hw * 0.9]:
			k.cbox(glow, _flat(x, sill - 0.05, 0), Vector3(0.07, 0.07, l * 0.45), tube_col)
		k.cbox(glow, _flat(0, sill - 0.05, back - 0.35), Vector3(w * 0.7, 0.07, 0.07), tube_col)
		var pool := Mats.neon_pool(tube_col)
		k.card(pool, _flat(-w * 1.5, 0.06, l * 0.75), _flat(w * 1.5, 0.06, l * 0.75), _flat(w * 1.5, 0.06, -l * 0.75), _flat(-w * 1.5, 0.06, -l * 0.75))
	# wheels
	if not hover:
		var style := "lowrider" if shape == "lowrider" else ("sport" if shape in ["sports", "muscle"] else ("heavy" if heavy else "plain"))
		style = v.mods.get("wheels", style)
		var width := 0.34 if heavy or shape == "muscle" else 0.26
		for z: float in axles:
			for x in [-hw + 0.1, hw - 0.1]:
				v.add_wheel(Vector3(x, wr, z), wr, width, style)

## Seats, dashboard, steering wheel and parcel shelf, seen through the glass.
static func _interior(k: MeshKit, v: Vehicle, shape: String, w: float, belt: float, roof_y: float, z0: float, z3: float, cz: float, cab_len: float) -> void:
	var m := Mats.vcol()
	var seat_z := z0 + minf(cab_len * 0.42, 1.25)
	var back_top := minf(belt + 0.34, roof_y - 0.2)
	v.seat = Vector3(-w * 0.21, roof_y - 1.56, seat_z - 0.12)
	k.cbox(m, _flat(0, belt + 0.035, z0 + 0.12), Vector3(w * 0.78, 0.09, 0.24), DARK)          # dashboard
	for x in [-0.12, 0.04]:
		k.cbox(Mats.vglow(), _flat(-w * 0.2 + x, belt + 0.085, z0 + 0.22), Vector3(0.09, 0.025, 0.02), Color(0.5, 0.8, 0.45))
	var wheel_c := _flat(-w * 0.21, belt + 0.11, z0 + 0.36)
	v.wheel_at = wheel_c
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		k.tube(m, wheel_c + Vector3(cos(a) * 0.17, sin(a) * 0.15, -sin(a) * 0.05), wheel_c + Vector3(cos(b) * 0.17, sin(b) * 0.15, -sin(b) * 0.05), 0.018, DARK, 4)
	var rows := [seat_z]
	if shape in ["sedan", "lowrider", "hover"] and z3 - seat_z > 1.0:
		rows.append(seat_z + 0.82)
	if shape == "bus":
		rows.clear()
		var z := z0 + 0.8
		while z < z3 - 0.3:
			rows.append(z)
			z += 0.9
		v.seat = Vector3(-w * 0.26, belt - 0.62, z0 + 0.55)
	v.hips = v.seat + Vector3(0, 0.56, 0)
	for z: float in rows:
		for x in [-w * 0.21, w * 0.21]:
			k.cbox(m, _flat(x, (belt + back_top) * 0.5 - 0.04, z + 0.16), Vector3(w * 0.3, maxf(0.14, back_top - belt), 0.13), LEATHER, Basis(Vector3.RIGHT, 0.14))
			k.cbox(m, _flat(x, back_top + 0.05, z + 0.21), Vector3(w * 0.14, 0.13, 0.1), LEATHER.darkened(0.2))
	k.cbox(m, _flat(0, belt + 0.025, z3 - 0.14), Vector3(w * 0.72, 0.03, 0.24), DARK)          # parcel shelf

static func _fascia(k: MeshKit, v: Vehicle, nose: Array, tail: Array, front: float, back: float, sill: float, seed: int) -> void:
	var spec: Dictionary = v.spec
	var shape: String = spec.shape
	var m := Mats.vcol()
	var ends := []
	for sec in [nose, tail]:
		var lo := 1e9
		var hi := -1e9
		var half := 0.0
		for p: Vector3 in sec:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
			half = maxf(half, absf(p.x))
		ends.append([lo, maxf(hi, lo + 0.22), half])
	var bumper_chrome := shape in ["lowrider", "sedan", "muscle", "open", "truck", "tow"]
	var classic := shape in ["lowrider", "muscle"] or seed % 2 == 0
	# front: grille between two lamps
	var lo: float = ends[0][0]
	var hi: float = ends[0][1]
	var half: float = ends[0][2]
	var mid := (lo + hi) * 0.5 + 0.02
	var lh := clampf((hi - lo) * 0.66, 0.13, 0.24)
	var fz := front - 0.012
	var grille: Rect2 = [CarDecals.GRILLE_BARS, CarDecals.GRILLE_MESH, CarDecals.GRILLE_SPLIT][seed % 3]
	CarDecals.face(k, CarDecals.matte(), _flat(0, mid, fz), half * 0.95, lh, -1.0, grille)
	var head: Rect2 = CarDecals.HEAD_ROUND if classic else CarDecals.HEAD_SQUARE
	for side in [-1.0, 1.0]:
		CarDecals.face(k, CarDecals.lit(), _flat(side * half * 0.72, mid, fz - 0.004), half * 0.44, lh * 0.95, -1.0, head)
		k.cbox(Mats.vglow(), _flat(side * half * 0.86, lo + 0.04, fz), Vector3(half * 0.2, 0.06, 0.03), AMBER)
	if shape in ["lowrider", "sedan"]:
		CarDecals.face(k, CarDecals.matte(), _flat(0, hi - 0.01, fz - 0.006), 0.09, 0.09, -1.0, CarDecals.BADGE)
	# rear: lamps and number plate
	var rlo: float = ends[1][0]
	var rhi: float = ends[1][1]
	var rhalf: float = ends[1][2]
	var rmid := (rlo + rhi) * 0.5 + 0.02
	var rz := back + 0.012
	var tall := shape in ["van", "bus"]
	var tail_r: Rect2 = CarDecals.TAIL_TALL if tall else (CarDecals.TAIL_ROUND if classic else CarDecals.TAIL_BAR)
	for side in [-1.0, 1.0]:
		var size := Vector2(0.16, 0.5) if tall else Vector2(rhalf * 0.52, clampf((rhi - rlo) * 0.6, 0.12, 0.22))
		var x: float = side * (rhalf * 0.66 if not tall else rhalf - 0.12)
		var r := tail_r
		if side < 0.0 and tail_r == CarDecals.TAIL_BAR:  # mirror so the indicator stays outboard
			r = Rect2(tail_r.end.x, tail_r.position.y, -tail_r.size.x, tail_r.size.y)
		CarDecals.face(k, CarDecals.lit(), _flat(x, rmid + (0.3 if tall else 0.0), rz), size.x, size.y, 1.0, r)
	var plate := CarDecals.plate(0 if spec.id == "grove_regal" else seed)
	CarDecals.face(k, CarDecals.matte(), _flat(0, rmid, rz + 0.004), 0.44, 0.147, 1.0, plate)
	# bumpers: the front one hangs loose once the car is battered
	var bk := MeshKit.new()
	var bcol := CHROME if bumper_chrome else DARK
	var paint := Mats.paint() if bumper_chrome else m
	bk.cbox(paint, Vector3.ZERO, Vector3(half * 2.0 + 0.1, 0.13, 0.13), bcol)
	for side in [-1.0, 1.0]:
		bk.cbox(paint, Vector3(side * (half + 0.03), 0, 0.14), Vector3(0.1, 0.13, 0.28), bcol)
		bk.cbox(m, Vector3(side * half * 0.5, 0.01, -0.07), Vector3(0.07, 0.15, 0.04), DARK)
	CarDecals.face(bk, CarDecals.matte(), Vector3(0, 0, -0.072), 0.4, 0.125, -1.0, plate)
	v.bumper = bk.attach(v.body_root, false)
	v.bumper.position = _flat(0, lo - 0.01, front - 0.04)
	k.cbox(paint, _flat(0, rlo - 0.01, back + 0.04), Vector3(rhalf * 2.0 + 0.1, 0.13, 0.13), bcol)
	for side in [-1.0, 1.0]:
		k.cbox(paint, _flat(side * (rhalf + 0.03), rlo - 0.01, back - 0.1), Vector3(0.1, 0.13, 0.28), bcol)
	for side in ([-1.0, 1.0] if shape in ["muscle", "sports"] else [1.0]):
		var p := _flat(side * rhalf * 0.56, maxf(0.14, rlo - 0.1), back - 0.25)
		k.tube(m, p, p + Vector3(0, 0, 0.37), 0.055, CHROME.darkened(0.25), 8)
		k.tube(m, p + Vector3(0, 0, 0.371), p + Vector3(0, 0, 0.375), 0.037, DARK, 8)

## Wipers, shut lines, arch lips and the odds and ends that set one model apart from another.
static func _details(k: MeshKit, v: Vehicle, shape: String, seed: int, d: Dictionary) -> void:
	var m := Mats.vcol()
	var paint := Mats.paint()
	var col: Color = v.color
	var seam := col.darkened(0.65)
	var hw: float = d.hw
	var belt: float = d.belt
	var front: float = d.front
	var back: float = d.back
	var z0: float = d.z0
	var z3: float = d.z3
	var open := shape == "open"
	# wheel arch lips
	if shape != "hover":
		var wr: float = v.spec.get("wheel", 0.36)
		for az: float in d.axles:
			for side in [-1.0, 1.0]:
				var prev := Vector3.ZERO
				for i in 9:
					var a := PI * (0.04 + 0.92 * i / 8.0)
					var p := _flat(side * (hw * 1.005), wr + sin(a) * wr * 1.14, az + cos(a) * d.arch * 1.02)
					if i > 0:
						k.tube(m, prev, p, 0.032 if shape in ["truck", "tow"] else 0.02, DARK if seed % 2 == 0 or shape in ["truck", "tow"] else col.darkened(0.25), 4)
					prev = p
	if not open:
		# wipers and window surround
		for x in [-hw * 0.42, hw * 0.18]:
			var a := _flat(x, belt + 0.03, z0 - 0.085)
			var t: float = 0.3
			k.tube(m, a, _flat(x + hw * 0.34, lerpf(belt, d.roof, t) - 0.02, lerpf(z0, d.z1, t) - 0.095), 0.011, DARK, 4)
		var trim := CHROME if shape in ["lowrider", "sedan", "muscle", "bus"] else DARK
		for side in [-1.0, 1.0]:
			k.tube(m, _flat(side * (d.bw + 0.012), belt + 0.005, z0), _flat(side * (d.bw + 0.012), belt + 0.005, z3), 0.016, trim, 4)
			k.tube(m, _flat(side * (d.tw + 0.012), d.roof - 0.075, d.z1), _flat(side * (d.tw + 0.012), d.roof - 0.075, d.z2), 0.014, trim, 4)
	# bonnet and boot shut lines, fuel flap
	var hood: float = d.hood
	for side in [-1.0, 1.0]:
		k.tube(m, _flat(side * hw * 0.64, belt - 0.085, front + 0.34), _flat(side * hw * 0.68, belt - 0.004, z0 - 0.12), 0.007, seam, 3)
	k.tube(m, _flat(-hw * 0.64, belt - 0.085, front + 0.34), _flat(hw * 0.64, belt - 0.085, front + 0.34), 0.007, seam, 3)
	if shape in ["sedan", "lowrider", "muscle", "sports", "hover"]:
		k.tube(m, _flat(-hw * 0.66, belt + 0.012, z3 + 0.1), _flat(hw * 0.66, belt + 0.012, z3 + 0.1), 0.007, seam, 3)
		k.cbox(m, _flat(hw * 0.998, belt - 0.14, lerpf(z3, back, 0.55)), Vector3(0.012, 0.14, 0.16), seam)
		k.cbox(paint, _flat(hw * 1.004, belt - 0.14, lerpf(z3, back, 0.55)), Vector3(0.012, 0.11, 0.13), col.lightened(0.08))
	# rocker panels
	if shape != "hover":
		for side in [-1.0, 1.0]:
			k.cbox(m, _flat(side * hw * 0.93, d.sill + 0.01, 0.0), Vector3(0.08, 0.1, (back - front) * 0.4), DARK)
	# model-to-model variety
	if shape in ["muscle", "sports"] and seed % 2 == 0:
		var stripe := Color(0.93, 0.93, 0.9) if col.get_luminance() < 0.6 else Color(0.08, 0.08, 0.09)
		for x in [-0.2, 0.2]:
			k.cbox(paint, _flat(x, d.roof + 0.028, (d.z1 + d.z2) * 0.5), Vector3(0.14, 0.012, d.z2 - d.z1), stripe)
			k.cbox(paint, _flat(x, belt - 0.016, (front + 0.4 + z0 - 0.2) * 0.5), Vector3(0.14, 0.012, z0 - front - 0.6), stripe, Basis(Vector3.RIGHT, -0.05))
	if shape == "sedan" and v.spec.get("cab", 0.46) >= 0.55 and not v.spec.get("light_bar", false):  # wagons carry a rack
		for side in [-1.0, 1.0]:
			k.tube(m, _flat(side * d.tw * 0.8, d.roof + 0.09, d.z1 + 0.1), _flat(side * d.tw * 0.8, d.roof + 0.09, d.z2 - 0.1), 0.025, DARK, 5)
		for i in 3:
			var z := lerpf(d.z1 + 0.2, d.z2 - 0.2, i / 2.0)
			k.tube(m, _flat(-d.tw * 0.8, d.roof + 0.09, z), _flat(d.tw * 0.8, d.roof + 0.09, z), 0.02, DARK, 4)
	if v.spec.id == "ferryman_cab":
		k.cbox(Mats.vglow(), _flat(0, d.roof + 0.13, d.cz), Vector3(0.6, 0.18, 0.24), Color(1.0, 0.8, 0.15))
		for side in [-1.0, 1.0]:
			for i in 10:
				k.cbox(m, _flat(side * hw * 1.012, belt - 0.24 - (i % 2) * 0.06, -0.6 + i * 0.12), Vector3(0.012, 0.06, 0.12), DARK)
	if v.spec.get("light_bar", false) and shape == "sedan":  # VIGIL livery: pale doors and the watching eye
		for side in [-1.0, 1.0]:
			k.cbox(paint, _flat(side * hw * 1.012, belt - 0.27, d.cz - 0.1), Vector3(0.012, 0.32, 1.7), Color(0.9, 0.91, 0.94))
			k.cbox(m, _flat(side * hw * 1.022, belt - 0.27, d.cz - 0.1), Vector3(0.012, 0.16, 0.3), Color(0.1, 0.12, 0.3))
			k.cbox(Mats.vglow(), _flat(side * hw * 1.03, belt - 0.27, d.cz - 0.1), Vector3(0.012, 0.06, 0.08), Color(1.0, 0.3, 0.2))
	if shape in ["truck", "tow"]:
		for side in [-1.0, 1.0]:
			k.cbox(m, _flat(side * (hw - 0.14), d.sill - 0.05, back - 0.12), Vector3(0.3, 0.34, 0.05), DARK)
	if seed % 3 != 1 and not open and shape not in ["bus", "hover"]:
		k.tube(m, _flat(hw * 0.8, belt, z0 - 0.3), _flat(hw * 0.84, belt + 0.62, z0 - 0.14), 0.007, DARK, 3)  # aerial
	# windscreen cracks, shown only when badly damaged
	if not open:
		var ck := MeshKit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var pale := Color(0.82, 0.86, 0.9)
		var at := func(x: float, t: float) -> Vector3: return _flat(x, lerpf(belt, d.roof - 0.07, t), lerpf(z0, d.z1, t) - 0.1)
		for i in 9:
			var a := TAU * i / 9.0 + rng.randf() * 0.4
			var x := -hw * 0.34
			var t := 0.5
			for j in 3:
				var nx := x + cos(a) * rng.randf_range(0.06, 0.16)
				var nt := clampf(t + sin(a) * rng.randf_range(0.1, 0.22), 0.04, 0.96)
				ck.tube(Mats.vcol(), at.call(x, t), at.call(nx, nt), 0.0055, pale, 3)
				x = nx
				t = nt
		v.cracks = ck.attach(v.body_root, false)
		v.cracks.visible = false

## Cached wheel: rounded tyre, dished rim, spokes, hub.
static func wheel(r: float, width: float, style: String) -> ArrayMesh:
	var key := "%.2f|%.2f|%s" % [r, width, style]
	if _wheels.has(key):
		return _wheels[key]
	var k := MeshKit.new()
	var m := Mats.vcol()
	var gloss := Mats.paint()
	var tyre := Color(0.055, 0.055, 0.06)
	var rim: Color = {"lowrider": Color(0.95, 0.74, 0.22), "sport": Color(0.45, 0.47, 0.52), "heavy": Color(0.4, 0.4, 0.42)}.get(style, CHROME)
	var sides := 16
	var hwid := width * 0.5
	# profile (x, radius) from one sidewall to the other
	var prof := [Vector2(-hwid, r * 0.68), Vector2(-hwid, r * 0.9), Vector2(-hwid * 0.72, r), Vector2(hwid * 0.72, r), Vector2(hwid, r * 0.9), Vector2(hwid, r * 0.68)]
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p := func(q: Vector2, a: float) -> Vector3: return Vector3(q.x, sin(a) * q.y, cos(a) * q.y)
		for j in prof.size() - 1:
			k.cquad(m, p.call(prof[j], a0), p.call(prof[j + 1], a0), p.call(prof[j + 1], a1), p.call(prof[j], a1), tyre if j != 2 else tyre.lightened(0.05 if i % 2 == 0 else 0.0))
		for side in [-1.0, 1.0]:
			var face := func(x: float, rad: float, a: float) -> Vector3: return Vector3(side * x, sin(a) * rad, cos(a) * rad)
			var band := func(x0: float, r0: float, x1: float, r1: float, c: Color, mat: Material) -> void:
				var q0: Vector3 = face.call(x0, r0, a0)
				var q1: Vector3 = face.call(x0, r0, a1)
				var q2: Vector3 = face.call(x1, r1, a1)
				var q3: Vector3 = face.call(x1, r1, a0)
				if side > 0:
					k.cquad(mat, q0, q3, q2, q1, c)
				else:
					k.cquad(mat, q0, q1, q2, q3, c)
			band.call(hwid, r * 0.68, hwid * 1.03, r * 0.62, Color(0.92, 0.92, 0.88) if style == "lowrider" else tyre.lightened(0.08), m)
			band.call(hwid * 1.03, r * 0.62, hwid * 0.9, r * 0.56, rim, gloss)
			band.call(hwid * 0.55, r * 0.56, hwid * 0.55, r * 0.18, DARK, m)
			band.call(hwid * 1.08, r * 0.18, hwid * 1.15, 0.001, rim, gloss)
	var spokes: int = {"lowrider": 12, "sport": 5, "heavy": 6}.get(style, 8)
	for side in [-1.0, 1.0]:
		for i in spokes:
			var a := TAU * i / spokes
			var d := Vector3(0, sin(a), cos(a))
			k.tube(gloss, Vector3(side * hwid * 1.02, 0, 0) + d * r * 0.14, Vector3(side * hwid * 0.86, 0, 0) + d * r * 0.57,
				r * (0.022 if style == "lowrider" else 0.06), rim, 4)
	_wheels[key] = k.build()
	return _wheels[key]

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
			k.tube(paint, bar[0], bar[1], 0.028, col)
		k.cbox(matte, seat + Vector3(0, 0.06, 0.02), Vector3(0.14, 0.06, 0.3), DARK)
		for side in [-1.0, 1.0]:
			k.tube(matte, crank, crank + Vector3(side * 0.13, side * 0.14, 0), 0.015, CHROME, 4)
	else:
		# tank, seat, tail and engine
		shell(k, [_section(zf + 0.3, 0.68, 0.86, 0.1, 0.08), _section(-0.15, 0.62, 1.02, 0.2, 0.13), _section(0.08, 0.62, 0.9, 0.17, 0.12)], col)
		shell(k, [_section(0.06, 0.66, 0.86, 0.14, 0.12), _section(zr - 0.15, 0.7, 0.86, 0.13, 0.11), _section(zr + 0.12, 0.8, 0.9, 0.07, 0.05)], col)
		k.cbox(matte, Vector3(0, 0.88, 0.2), Vector3(0.22, 0.08, 0.55), DARK)
		k.cbox(matte, Vector3(0, 0.47, -0.02), Vector3(0.26, 0.34, 0.44), DARK.lightened(0.12))
		for i in 4:
			k.cbox(matte, Vector3(0, 0.38 + i * 0.07, -0.02), Vector3(0.3, 0.02, 0.4), CHROME.darkened(0.35))
		for side in [-1.0, 1.0]:
			k.tube(matte, Vector3(side * 0.15, 0.38, -0.2), Vector3(side * 0.17, 0.42, zr + 0.1), 0.045, CHROME, 7)
		shell(k, [_section(zf - 0.22, 0.6, 0.66, 0.08, 0.06), _section(zf, 0.72, 0.8, 0.09, 0.07), _section(zf + 0.24, 0.62, 0.7, 0.08, 0.06)], col)
		k.cbox(Mats.vglow(), Vector3(0, 0.92, zf + 0.08), Vector3(0.16, 0.14, 0.06), HEAD)
		k.cbox(Mats.vglow(), Vector3(0, 0.84, zr + 0.14), Vector3(0.12, 0.07, 0.04), TAIL)
	for side in [-1.0, 1.0]:
		k.tube(matte, Vector3(side * 0.09, r, zf), head + Vector3(side * 0.07, 0.06, 0), 0.028, CHROME)
		k.tube(matte, Vector3(side * 0.09, r, zr), Vector3(side * 0.07, 0.48 if not pedal else 0.34, 0.06), 0.028, DARK)
		k.tube(matte, head + Vector3(0, 0.12, 0.02), head + Vector3(side * 0.34, 0.17, 0.1), 0.022, CHROME)
		k.tube(matte, head + Vector3(side * 0.24, 0.155, 0.08), head + Vector3(side * 0.37, 0.172, 0.105), 0.033, DARK)
	k.tube(paint, head + Vector3(0, -0.05, 0), head + Vector3(0, 0.14, 0.02), 0.035, col)
	for z in [zf, zr]:
		v.add_wheel(Vector3(0, r, z), r, 0.08 if pedal else 0.15, "plain")
	var bar: Vector3 = head + Vector3(0, 0.12, 0.02)
	if pedal:
		for side in [-1.0, 1.0]:  # pedals are separate so that they can turn
			var pk := MeshKit.new()
			pk.cbox(matte, Vector3.ZERO, Vector3(0.14, 0.035, 0.09), DARK)
			var pedal_node := Node3D.new()
			v.body_root.add_child(pedal_node)
			pk.attach(pedal_node, false)
			pedal_node.position = Vector3(side * 0.16, 0.34 + side * 0.14, 0.05)
			v.pedals.append(pedal_node)
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			k.tube(matte, Vector3(0.05, 0.34 + sin(a) * 0.11, 0.05 + cos(a) * 0.11), Vector3(0.05, 0.34 + sin(b) * 0.11, 0.05 + cos(b) * 0.11), 0.012, CHROME, 3)
		k.cbox(Mats.vglow(), Vector3(0, 0.62, zr + 0.02), Vector3(0.06, 0.08, 0.02), TAIL)
		return
	for side in [-1.0, 1.0]:  # mirrors, grips, footpegs, indicators
		k.tube(matte, bar + Vector3(side * 0.22, 0.02, 0.05), bar + Vector3(side * 0.34, 0.24, 0.02), 0.011, CHROME, 4)
		k.cbox(paint, bar + Vector3(side * 0.36, 0.26, 0.02), Vector3(0.12, 0.08, 0.04), col)
		k.tube(matte, Vector3(side * 0.13, 0.36, 0.02), Vector3(side * 0.28, 0.36, 0.02), 0.022, DARK, 5)
		k.cbox(Mats.vglow(), Vector3(side * 0.14, 0.82, zr + 0.06), Vector3(0.06, 0.05, 0.07), AMBER)
		shell(k, [_section(-0.12, 0.7, 0.9, 0.04, 0.03), _section(0.02, 0.68, 0.94, 0.05, 0.035)], CHROME)
	CarDecals.face(k, CarDecals.matte(), Vector3(0, 0.68, zr + 0.16), 0.26, 0.09, 1.0, CarDecals.plate(absi(hash(v.spec.id))))
	k.cbox(paint, bar + Vector3(0, 0.03, -0.03), Vector3(0.1, 0.05, 0.08), DARK)          # dial
	for i in 12:  # drive chain
		var t := i / 11.0
		k.cbox(matte, Vector3(0.11, lerpf(0.42, r, t), lerpf(0.05, zr, t)), Vector3(0.025, 0.035, 0.05), DARK)
	k.tube(matte, Vector3(-0.1, 0.4, 0.1), Vector3(-0.3, 0.04, 0.22), 0.018, DARK, 4)      # side stand

static func boat(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var l: float = v.spec.l
	var col: Color = v.color
	var matte := Mats.vcol()
	var paint := Mats.paint()
	var hw := w * 0.5
	shell(k, [_section(-l * 0.55, 0.55, 0.72, 0.06, 0.05), _section(-l * 0.38, 0.2, 0.66, hw * 0.6, hw * 0.62),
		_section(-l * 0.1, 0.02, 0.6, hw * 0.96, hw), _section(l * 0.3, 0.02, 0.56, hw, hw), _section(l * 0.48, 0.1, 0.56, hw * 0.9, hw * 0.92)], col)
	shell(k, [_section(-l * 0.36, 0.64, 0.69, hw * 0.5, hw * 0.46), _section(l * 0.42, 0.55, 0.6, hw * 0.8, hw * 0.76)], Color(0.62, 0.45, 0.26), matte)
	for side in [-1.0, 1.0]:
		k.tube(matte, Vector3(side * hw * 0.62, 0.72, -l * 0.38), Vector3(side * hw * 0.97, 0.66, -l * 0.05), 0.022, CHROME, 5)
		k.tube(matte, Vector3(side * hw * 0.97, 0.66, -l * 0.05), Vector3(side * hw * 0.93, 0.62, l * 0.46), 0.022, CHROME, 5)
		k.cbox(matte, Vector3(side * hw * 0.99, 0.34, l * 0.1), Vector3(0.015, 0.09, l * 0.6), Color(0.92, 0.9, 0.85))
		var seat := Color(0.85, 0.82, 0.74)
		k.cbox(matte, Vector3(side * w * 0.2, 0.72, l * 0.16), Vector3(0.5, 0.16, 0.5), seat)
		k.cbox(matte, Vector3(side * w * 0.2, 0.92, l * 0.26), Vector3(0.5, 0.42, 0.12), seat)
	var y := 1.1
	k.cquad(paint, Vector3(hw * 0.7, 0.66, -l * 0.08), Vector3(-hw * 0.7, 0.66, -l * 0.08), Vector3(-hw * 0.56, y, -l * 0.02), Vector3(hw * 0.56, y, -l * 0.02), GLASS)
	k.cquad(paint, Vector3(-hw * 0.7, 0.66, -l * 0.08), Vector3(hw * 0.7, 0.66, -l * 0.08), Vector3(hw * 0.56, y, -l * 0.02), Vector3(-hw * 0.56, y, -l * 0.02), GLASS)
	k.cbox(matte, Vector3(0, 0.55, l * 0.53), Vector3(0.4, 0.55, 0.34), DARK)
	k.cbox(paint, Vector3(0, 0.88, l * 0.53), Vector3(0.44, 0.16, 0.42), col)                      # engine cowling
	for side in [-1.0, 1.0]:
		for z in [-l * 0.28, l * 0.32]:
			k.tube(matte, Vector3(side * hw * 0.7, 0.68, z - 0.1), Vector3(side * hw * 0.7, 0.68, z + 0.1), 0.03, CHROME, 5)
		k.cbox(Mats.vglow(), Vector3(side * hw * 0.32, 0.68, -l * 0.44), Vector3(0.08, 0.06, 0.08), Color(1, 0.1, 0.1) if side < 0 else Color(0.1, 1, 0.3))
	for i in 8:  # wheel
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		var c := Vector3(-w * 0.2, 0.96, -l * 0.02 + 0.2)
		k.tube(matte, c + Vector3(cos(a), sin(a), 0) * 0.17, c + Vector3(cos(b), sin(b), 0) * 0.17, 0.018, DARK, 4)
	k.tube(matte, Vector3(0, 0.6, l * 0.44), Vector3(0, 1.45, l * 0.46), 0.015, CHROME, 4)
	k.cbox(matte, Vector3(0.16, 1.35, l * 0.46), Vector3(0.3, 0.18, 0.01), Color(0.1, 0.55, 0.32))  # pennant

static func heli(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var l: float = v.spec.l
	var h: float = v.spec.h
	var col: Color = v.color
	var matte := Mats.vcol()
	var hw := w * 0.5
	shell(k, [_section(-l * 0.46, h * 0.28, h * 0.5, hw * 0.4, hw * 0.3), _section(-l * 0.36, h * 0.2, h * 0.68, hw * 0.82, hw * 0.6)], GLASS, Mats.paint())
	shell(k, [_section(-l * 0.36, h * 0.2, h * 0.68, hw * 0.82, hw * 0.6), _section(-l * 0.2, h * 0.18, h * 0.8, hw, hw * 0.7),
		_section(l * 0.04, h * 0.22, h * 0.8, hw * 0.92, hw * 0.66), _section(l * 0.16, h * 0.45, h * 0.7, hw * 0.24, hw * 0.2),
		_section(l * 0.56, h * 0.56, h * 0.66, 0.08, 0.06)], col)
	for side in [-1.0, 1.0]:
		k.cbox(Mats.paint(), Vector3(side * hw * 0.995, h * 0.56, -l * 0.15), Vector3(0.02, h * 0.3, l * 0.2), GLASS)
		k.tube(matte, Vector3(side * w * 0.46, 0.1, -l * 0.36), Vector3(side * w * 0.46, 0.1, l * 0.12), 0.055, DARK)
		for z in [-l * 0.22, -l * 0.02]:
			k.tube(matte, Vector3(side * w * 0.46, 0.1, z), Vector3(side * w * 0.3, h * 0.24, z), 0.04, DARK)
	k.cbox(Mats.paint(), Vector3(0, h * 0.78, l * 0.55), Vector3(0.09, h * 0.34, 0.45), col, Basis(Vector3.RIGHT, -0.35))
	k.cbox(Mats.paint(), Vector3(0, h * 0.62, l * 0.46), Vector3(0.9, 0.05, 0.25), col)
	k.tube(matte, Vector3(0, h * 0.78, -l * 0.1), Vector3(0, h * 0.94, -l * 0.1), 0.09, CHROME)
	var r := v.add_rotor(Vector3(0, h * 0.94, -l * 0.1))
	var blades := MeshKit.new()
	for i in 4:
		var b := Basis(Vector3.UP, i * PI * 0.5)
		blades.cbox(matte, b * Vector3(l * 0.3, 0, 0), Vector3(l * 0.54, 0.025, 0.2), DARK, b)
	blades.attach(r, false)
	k.cbox(matte, Vector3(0.12, h * 0.66, l * 0.55), Vector3(0.03, 0.9, 0.09), DARK)
	for i in 4:
		var a := PI * 0.25 + i * PI * 0.5
		k.cbox(matte, Vector3(0.14, h * 0.66 + sin(a) * 0.32, l * 0.55 + cos(a) * 0.32), Vector3(0.025, 0.07, 0.07), AMBER)
	var white := Color(0.92, 0.92, 0.9)
	for side in [-1.0, 1.0]:
		var x: float = side * (hw + 0.012)
		k.cbox(matte, Vector3(x, h * 0.36, -l * 0.08), Vector3(0.012, h * 0.08, l * 0.3), white)        # cheat line
		k.cbox(Mats.paint(), Vector3(x, h * 0.58, -l * 0.02), Vector3(0.012, h * 0.2, l * 0.09), GLASS)   # rear window
		k.cbox(matte, Vector3(x, h * 0.45, -l * 0.09), Vector3(0.02, 0.04, 0.18), CHROME)                   # door handle
		k.cbox(Mats.vglow(), Vector3(x, h * 0.3, -l * 0.3), Vector3(0.06, 0.08, 0.08), Color(1, 0.1, 0.1) if side < 0 else Color(0.1, 1, 0.3))
	k.tube(matte, Vector3(0, h * 0.82, l * 0.1), Vector3(0, h * 1.02, l * 0.18), 0.012, DARK, 3)
	k.cbox(Mats.vglow(), Vector3(0, h * 0.2, -l * 0.42), Vector3(0.22, 0.1, 0.1), HEAD)

static func plane(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var l: float = v.spec.l
	var h: float = v.spec.h
	var col: Color = v.color
	var matte := Mats.vcol()
	var paint := Mats.paint()
	var y := h * 0.5
	shell(k, [_section(-l * 0.5, y - 0.3, y + 0.28, 0.32, 0.22), _section(-l * 0.3, y - 0.48, y + 0.42, 0.55, 0.4),
		_section(l * 0.05, y - 0.46, y + 0.4, 0.52, 0.38), _section(l * 0.5, y - 0.08, y + 0.2, 0.09, 0.06)], col)
	shell(k, [_section(-l * 0.26, y + 0.36, y + 0.5, 0.36, 0.2), _section(-l * 0.14, y + 0.36, y + 0.82, 0.38, 0.22), _section(l * 0.06, y + 0.34, y + 0.5, 0.3, 0.2)], GLASS, paint)
	for side in [-1.0, 1.0]:
		var root := Vector3(side * 0.4, y - 0.1, -l * 0.18)
		var tip := Vector3(side * w * 0.62, y + 0.2, -l * 0.12)
		var rb := root + Vector3(0, 0, l * 0.22)
		var tb := tip + Vector3(0, 0, l * 0.13)
		var up := Vector3(0, 0.07, 0)
		for quadv in [[root + up, tip + up, tb + up, rb + up], [root, rb, tb, tip]]:
			k.cquad(paint, quadv[0], quadv[1], quadv[2], quadv[3], col)
			k.cquad(paint, quadv[3], quadv[2], quadv[1], quadv[0], col)
		k.tube(paint, root + up * 0.5, tip + up * 0.5, 0.06, CHROME)
		k.tube(paint, tip + up * 0.5, tb + up * 0.5, 0.05, Color(0.8, 0.12, 0.1))
		k.cbox(paint, Vector3(side * 0.75, y + 0.05, l * 0.43), Vector3(1.3, 0.06, 0.55), col)
		k.tube(matte, Vector3(side * 0.9, 0.28, -l * 0.15), Vector3(side * 0.35, y - 0.3, -l * 0.15), 0.05, DARK)
		v.add_wheel(Vector3(side * 0.9, 0.28, -l * 0.15), 0.28, 0.16, "plain")
	v.add_wheel(Vector3(0, 0.2, l * 0.42), 0.2, 0.12, "plain")
	var trim := Color(0.9, 0.9, 0.88) if col.get_luminance() < 0.6 else Color(0.12, 0.2, 0.45)
	for side in [-1.0, 1.0]:
		k.cbox(paint, Vector3(side * 0.52, y - 0.05, -l * 0.05), Vector3(0.02, 0.1, l * 0.55), trim)
		for i in 2:
			k.cbox(paint, Vector3(side * (0.5 - i * 0.04), y + 0.18, -l * 0.02 + i * 0.55), Vector3(0.02, 0.18, 0.3), GLASS)
		k.cbox(Mats.vglow(), Vector3(side * w * 0.625, y + 0.24, -l * 0.07), Vector3(0.1, 0.07, 0.14), Color(1, 0.1, 0.1) if side < 0 else Color(0.1, 1, 0.3))
		k.tube(matte, Vector3(side * 1.7, y - 0.04, -l * 0.06), Vector3(side * 0.45, y - 0.42, -l * 0.08), 0.03, CHROME, 4)  # strut
	for i in 3:
		k.tube(matte, Vector3(-0.56, y + 0.05 + i * 0.09, -l * 0.34), Vector3(-0.56, y + 0.05 + i * 0.09, -l * 0.26), 0.02, DARK, 4)  # exhaust stubs
	k.cbox(paint, Vector3(0, y + 0.6, l * 0.45), Vector3(0.09, 0.95, 0.55), col, Basis(Vector3.RIGHT, -0.3))
	var r := v.add_rotor(Vector3(0, y, -l * 0.52))
	var prop := MeshKit.new()
	prop.cbox(matte, Vector3.ZERO, Vector3(1.9, 0.15, 0.04), DARK)
	prop.tube(paint, Vector3(0, 0, 0.05), Vector3(0, 0, -0.22), 0.13, CHROME, 8)
	prop.attach(r, false)

static func saucer(k: MeshKit, v: Vehicle) -> void:
	var w: float = v.spec.w
	var h: float = v.spec.h
	var col: Color = v.color
	var r := w * 0.5
	var P := func(y: float) -> Vector3: return Vector3(0, y, 0)
	k.loft(Mats.paint(), [[P.call(h * 0.18), r * 0.32, r * 0.32, col.darkened(0.3)], [P.call(h * 0.34), r * 0.78, r * 0.78, col],
		[P.call(h * 0.46), r * 1.05, r * 1.05, CHROME], [P.call(h * 0.52), r * 0.98, r * 0.98, col], [P.call(h * 0.66), r * 0.5, r * 0.5, col]], 24, true, true)
	k.loft(Mats.paint(), [[P.call(h * 0.66), r * 0.42, r * 0.42, Color(0.3, 0.75, 0.95)], [P.call(h * 0.82), r * 0.33, r * 0.33, Color(0.4, 0.85, 1.0)],
		[P.call(h * 0.94), r * 0.12, r * 0.12, Color(0.8, 0.97, 1.0)]], 24)
	k.loft(Mats.vglow(), [[P.call(h * 0.1), r * 0.14, r * 0.14, Color(0.6, 1.0, 1.0)], [P.call(h * 0.18), r * 0.3, r * 0.3, Color(0.3, 0.8, 1.0)]], 24, false, true)
	for i in 12:
		var a := TAU * i / 12.0
		k.cbox(Mats.vglow(), Vector3(cos(a) * r * 1.02, h * 0.465, sin(a) * r * 1.02), Vector3(0.16, 0.1, 0.16), Color(0.55, 0.95, 1.0), Basis(Vector3.UP, -a))
