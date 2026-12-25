class_name Chunk
extends Node3D
## One 192 m streaming cell. detail=true adds props and collision.

var coord: Vector2i
var detail := false

const HOUSE_TINTS := [Color(1, 1, 1), Color(0.8, 1.0, 0.85), Color(1.0, 0.85, 0.72), Color(0.82, 0.88, 1.0), Color(1.0, 0.95, 0.7)]
const NEON := [Color(1, 0.2, 0.7), Color(0.2, 0.9, 1.0), Color(0.7, 0.3, 1.0), Color(1.0, 0.75, 0.15)]

static func origin_of(c: Vector2i) -> Vector3:
	return Vector3(c.x * MapData.CHUNK, 0, c.y * MapData.CHUNK)

static func rng_for(x: int, z: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(x * 92821, z * 68917))
	return r

func build(c: Vector2i, full: bool) -> void:
	coord = c
	detail = full
	var o := origin_of(c)
	var kit := MeshKit.new()
	var props := MeshKit.new()
	var mid := o + Vector3(MapData.CHUNK, 0, MapData.CHUNK) * 0.5
	var urban := false
	for bx in 2:
		for bz in 2:
			var bo := o + Vector3(bx * MapData.BLOCK, 0, bz * MapData.BLOCK)
			var d := MapData.district_at(bo.x + 48.0, bo.z + 48.0)
			if not d.is_empty():
				_city_block(kit, props, bo, d)
				urban = true
			else:
				_wild_block(kit, props, bo)
	_highways(kit, o)
	kit.attach(self, full)
	if full:
		props.attach(self, true)
	_water(mid, o, urban)

func _ground(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y: float, mat: Material, tile: float, collide := true) -> void:
	kit.quad(mat, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0),
		Vector2((x1 - x0) / tile, (z1 - z0) / tile), Color.WHITE, Color.WHITE, detail and collide)

func _city_block(kit: MeshKit, props: MeshKit, o: Vector3, d: Dictionary) -> void:
	var rng := rng_for(int(o.x), int(o.z))
	var rw := MapData.ROAD_W * 0.5
	var b := MapData.BLOCK
	var x := o.x
	var z := o.z
	# Roads run along block boundaries; each block draws its west and north road halves in full.
	_ground(kit, x - rw, z + rw, x + rw, z + b - rw, 0.02, Mats.make("sidewalk" if MapData.road_closed(x, z + 48.0) else "road_ns"), 14.0)
	_ground(kit, x + rw, z - rw, x + b - rw, z + rw, 0.02, Mats.make("sidewalk" if MapData.road_closed(x + 48.0, z) else "road_ew"), 14.0)
	_ground(kit, x - rw, z - rw, x + rw, z + rw, 0.02, Mats.make("sidewalk" if MapData.road_closed(x, z) else "asphalt"), 14.0)
	var side := Mats.make("sidewalk")
	var i0 := rw
	var i1 := b - rw
	var sw := MapData.SIDEWALK
	_ground(kit, x + i0, z + i0, x + i1, z + i0 + sw, 0.06, side, 6.0)
	_ground(kit, x + i0, z + i1 - sw, x + i1, z + i1, 0.06, side, 6.0)
	_ground(kit, x + i0, z + i0 + sw, x + i0 + sw, z + i1 - sw, 0.06, side, 6.0)
	_ground(kit, x + i1 - sw, z + i0 + sw, x + i1, z + i1 - sw, 0.06, side, 6.0)
	# fill the east/south seam when the neighbouring block is outside the city
	if MapData.district_at(x + b + 48.0, z + 48.0).is_empty():
		_ground(kit, x + b - rw, z - rw, x + b + rw, z + b + rw, 0.01, Mats.make("asphalt"), 14.0)
	if MapData.district_at(x + 48.0, z + b + 48.0).is_empty():
		_ground(kit, x - rw, z + b - rw, x + b + rw, z + b + rw, 0.015, Mats.make("asphalt"), 14.0)
	var style: String = d.style
	var lot := "grass" if style in ["home", "temple", "coast", "copper"] else "sidewalk"
	if style in ["ash", "iron"]:
		lot = "rock"
	if style in ["violet", "crown", "research"]:
		lot = "sand"
	_ground(kit, x + i0 + sw, z + i0 + sw, x + i1 - sw, z + i1 - sw, 0.05, Mats.make(lot), 8.0)

	var centre := o + Vector3(b * 0.5, 0, b * 0.5)
	if not Landmarks.occupies(o):
		match style:
			"home", "temple", "copper", "coast", "crown":
				_houses(kit, o, rng, style, d)
			"shops", "old", "violet":
				_shops(kit, o, rng, style)
			"towers":
				_towers(kit, o, rng)
			"industrial", "harbor", "ash", "iron":
				_industry(kit, o, rng, style)
			"port":
				_port(kit, o, rng)
	if detail:
		_street_props(props, o, rng, style, d)

func _houses(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String, _d: Dictionary) -> void:
	var tile := Mats.make("tile")
	for row in 2:
		for i in 4:
			if rng.randf() < 0.1:
				continue
			var w := rng.randf_range(10.0, 14.0)
			var dpt := rng.randf_range(9.0, 12.0)
			var floors := 1 + int(rng.randf() < 0.3)
			var h := floors * 3.5
			var p := o + Vector3(21.0 + i * 18.0, h * 0.5, 23.0 if row == 0 else 73.0)
			var tint: Color = HOUSE_TINTS[rng.randi() % HOUSE_TINTS.size()]
			var tex := "stucco" if style != "copper" else "brick"
			kit.box(Mats.make(tex, tint, 0.0, 0.8), p, Vector3(w, h, dpt), Mats.make("roof"), Vector2(6, 3.5), detail)
			if detail:
				kit.roof(tile, p + Vector3(0, h * 0.5 + 0.02, 0), w, dpt, rng.randf_range(1.6, 2.6))
				var front := -1.0 if row == 0 else 1.0
				kit.box(Mats.flat(Color(0.35, 0.2, 0.12)), p + Vector3(0, -h * 0.5 + 1.15, front * dpt * 0.5), Vector3(1.3, 2.3, 0.15))

func _shops(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String) -> void:
	var wall := "stucco" if style == "shops" else ("temple" if style == "old" else "concrete")
	for row in 2:
		var cz := 22.0 if row == 0 else 74.0
		var cx := 13.0
		while cx < 80.0:
			var w := rng.randf_range(14.0, 22.0)
			w = minf(w, 85.0 - cx)
			if w < 8.0:
				break
			var h := rng.randf_range(2.0, 3.5) * 3.5
			if style == "violet":
				h = rng.randf_range(4.0, 9.0) * 3.5
			var p := o + Vector3(cx + w * 0.5, 0, cz)
			var tint: Color = HOUSE_TINTS[rng.randi() % HOUSE_TINTS.size()]
			if style == "violet":
				tint = Color(0.7, 0.55, 0.9)
			kit.box(Mats.make("shop", tint, 0.0, 0.9), p + Vector3(0, 1.75, 0), Vector3(w - 0.6, 3.5, 22.0), null, Vector2(6, 3.5), detail)
			kit.box(Mats.make(wall, tint, 0.0, 0.8), p + Vector3(0, 3.5 + h * 0.5, 0), Vector3(w - 0.6, h, 22.0), Mats.make("roof"), Vector2(6, 3.5), detail)
			if detail and rng.randf() < (0.9 if style == "violet" else 0.45):
				var neon: Color = NEON[rng.randi() % NEON.size()]
				var front := -11.15 if row == 0 else 11.15
				kit.box(Mats.flat(neon, 0.9), p + Vector3(0, 4.2, front), Vector3(w * 0.55, 0.9, 0.15))
			cx += w

func _towers(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator) -> void:
	for ix in 2:
		for iz in 2:
			var w := rng.randf_range(22.0, 30.0)
			var h := rng.randf_range(6.0, 24.0) * 3.5
			var p := o + Vector3(29.0 + ix * 38.0, h * 0.5, 29.0 + iz * 38.0)
			var tex := "glass" if rng.randf() < 0.6 else "concrete"
			kit.box(Mats.make(tex, Color.WHITE, 0.0, 0.85), p, Vector3(w, h, w), Mats.make("roof"), Vector2(7, 3.5), detail)
			if h > 50.0:
				kit.box(Mats.make(tex, Color(0.9, 0.9, 1.0), 0.0, 0.85), p + Vector3(0, h * 0.5 + 5.0, 0), Vector3(w * 0.55, 10.0, w * 0.55), Mats.make("roof"), Vector2(7, 3.5))

func _industry(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String) -> void:
	var metal := Mats.make("metal", Color(0.95, 0.7, 0.6) if style in ["industrial", "ash"] else Color.WHITE)
	for i in 2:
		var p := o + Vector3(28.0 + i * 40.0, 4.5, rng.randf_range(24.0, 34.0))
		kit.box(metal, p, Vector3(rng.randf_range(26, 34), 9.0, rng.randf_range(20, 28)), Mats.make("roof"), Vector2(6, 4.5), detail)
		if rng.randf() < 0.5:
			kit.prism(Mats.make("brick"), p + Vector3(8, 4.5, 0), 1.6, 1.1, 14.0, 8)
	var cols := [Color(0.7, 0.2, 0.15), Color(0.15, 0.4, 0.55), Color(0.8, 0.6, 0.15), Color(0.3, 0.45, 0.25)]
	for i in 9:
		var p := o + Vector3(18.0 + (i % 5) * 14.0, 1.3, 64.0 + (i / 5) * 12.0)
		if rng.randf() < 0.75:
			kit.box(Mats.make("metal", cols[rng.randi() % 4]), p, Vector3(12.0, 2.6, 3.0), null, Vector2(6, 3), detail)
			if style == "harbor" and rng.randf() < 0.5:
				kit.box(Mats.make("metal", cols[rng.randi() % 4]), p + Vector3(0, 2.62, 0), Vector3(12.0, 2.6, 3.0), null, Vector2(6, 3), detail)

func _port(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator) -> void:
	var c := o + Vector3(48, 0, 48)
	if rng.randf() < 0.5:
		kit.box(Mats.make("concrete", Color.WHITE, 0.0, 0.8), c + Vector3(0, 5, 0), Vector3(56, 10, 30), Mats.make("roof"), Vector2(6, 3.5), detail)
		kit.prism(Mats.flat(Color(0.75, 0.78, 0.8)), c + Vector3(18, 10, 0), 4.0, 2.5, 18.0, 8)
		kit.prism(Mats.flat(Color(0.3, 0.9, 1.0), 0.8), c + Vector3(18, 28, 0), 5.0, 0.1, 3.0, 8)
	else:
		kit.prism(Mats.make("concrete"), c, 26.0, 24.0, 1.2, 12, detail)
		kit.prism(Mats.flat(Color(0.8, 0.82, 0.86)), c + Vector3(0, 4.0, 0), 11.0, 4.0, 3.0, 12)
		kit.prism(Mats.flat(Color(0.25, 0.9, 1.0), 0.7), c + Vector3(0, 3.0, 0), 5.0, 10.0, 1.0, 12)

func _street_props(k: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String, d: Dictionary) -> void:
	var metal := Mats.flat(Color(0.2, 0.22, 0.22))
	var lamp := Mats.flat(Color(1.0, 0.85, 0.5), 0.15, 1.0)
	var e := MapData.ROAD_W * 0.5 + 1.0
	for spot in [Vector3(e, 0, 30), Vector3(e, 0, 70), Vector3(30, 0, e), Vector3(70, 0, e)]:
		var p: Vector3 = o + spot
		if MapData.road_closed(p.x, p.z):
			continue
		k.prism(metal, p, 0.14, 0.1, 6.0, 5, true)
		k.box(metal, p + Vector3(0, 6.0, 0), Vector3(0.9, 0.12, 0.3))
		k.box(lamp, p + Vector3(0, 5.85, 0), Vector3(0.6, 0.18, 0.4))
	# trees / palms
	if style in ["home", "temple", "coast", "shops", "crown", "old", "copper"]:
		var palm := style in ["coast", "shops", "crown", "home"]
		for i in 6:
			var p := o + (Vector3(13.0, 0, 14.0 + i * 13.0) if i % 2 == 0 else Vector3(82.0, 0, 14.0 + i * 13.0))
			if rng.randf() < 0.55:
				Chunk.tree(k, p, palm, rng)
	# turf graffiti follows the current owner of the district
	var t: Dictionary = Game.territories.get(d.id, {})
	if not t.is_empty() and Game.factions.has(t.owner):
		var f: Dictionary = Game.factions[t.owner]
		var main := Color(f.color)
		var trim := Color(f.trim)
		for i in 2:
			if rng.randf() < 0.7:
				var p := o + Vector3(rng.randf_range(24, 70), 0, e + 3.2 if i == 0 else MapData.BLOCK - e - 3.2)
				k.box(Mats.flat(Color(0.5, 0.48, 0.44)), p + Vector3(0, 0.9, 0), Vector3(7.0, 1.8, 0.3), null, Vector2(6, 3), true)
				var front := -0.17 if i == 0 else 0.17
				for j in 6:
					k.box(Mats.flat(main if j % 3 else trim, 0.12), p + Vector3(-2.6 + j, 0.7 + rng.randf() * 0.6, front), Vector3(rng.randf_range(0.5, 1.1), rng.randf_range(0.25, 0.8), 0.02))
				k.prism(metal, p + Vector3(4.2, 0, 0), 0.08, 0.08, 4.0, 4)
				k.box(Mats.flat(main, 0.2), p + Vector3(4.75, 3.2, 0), Vector3(1.1, 1.4, 0.06))
	# billboard
	if rng.randf() < 0.18:
		var p := o + Vector3(48, 0, MapData.BLOCK - e - 1.0)
		k.prism(metal, p + Vector3(-3, 0, 0), 0.25, 0.25, 7.0, 4, true)
		k.prism(metal, p + Vector3(3, 0, 0), 0.25, 0.25, 7.0, 4, true)
		var ads := ["VISIT CROWN CITY", "VIGIL-9 KEEPS YOU SAFE", "DRINK ORION COLA", "SUN COAST LIVING", "KNOW THE SKY", "LOTUS MOTORS"]
		k.box(Mats.flat(NEON[rng.randi() % NEON.size()].darkened(0.45), 0.2), p + Vector3(0, 8.5, 0), Vector3(10, 3.6, 0.3))
		for side in [-1.0, 1.0]:
			var lab := Label3D.new()
			lab.text = ads[rng.randi() % ads.size()]
			lab.font_size = 96
			lab.pixel_size = 0.0075
			lab.outline_size = 16
			lab.position = p + Vector3(0, 8.5, 0.19 * side)
			lab.rotation.y = 0.0 if side > 0 else PI
			add_child(lab)

static func tree(k: MeshKit, p: Vector3, palm: bool, rng: RandomNumberGenerator) -> void:
	var trunk := Mats.flat(Color(0.35, 0.24, 0.14))
	var leaf := Mats.flat(Color(0.18, 0.38, 0.14))
	if palm:
		var h := rng.randf_range(6.0, 9.0)
		k.prism(trunk, p, 0.28, 0.18, h, 5, true)
		var top := p + Vector3(0, h, 0)
		for i in 7:
			var a := TAU * i / 7.0 + rng.randf()
			var tip := top + Vector3(cos(a) * 3.0, -0.9, sin(a) * 3.0)
			var mid := top + Vector3(cos(a) * 1.5, 0.5, sin(a) * 1.5)
			var side := Vector3(-sin(a), 0, cos(a)) * 0.55
			k.tri(leaf, top, mid + side, mid - side)
			k.tri(leaf, top, mid - side, mid + side)
			k.tri(leaf, mid + side, tip, mid - side)
			k.tri(leaf, mid - side, tip, mid + side)
	else:
		var h := rng.randf_range(2.0, 3.0)
		k.prism(trunk, p, 0.3, 0.22, h, 5, true)
		k.prism(leaf, p + Vector3(0, h - 0.4, 0), 2.4, 1.5, 2.0, 6)
		k.prism(leaf, p + Vector3(0, h + 1.4, 0), 1.9, 0.0, 2.2, 6)

func _wild_block(kit: MeshKit, props: MeshKit, o: Vector3) -> void:
	var n := 8 if detail else 4
	var step := MapData.BLOCK / n
	var rng := rng_for(int(o.x), int(o.z))
	var biome := MapData.biome(o.x + 48, o.z + 48)
	var tex: String = {"desert": "sand", "forest": "forest", "mountain": "rock", "grass": "grass"}[biome]
	var mat := Mats.make(tex)
	var hs := []
	for i in n + 1:
		var col := PackedFloat32Array()
		for j in n + 1:
			col.append(MapData.height(o.x + i * step, o.z + j * step))
		hs.append(col)
	for i in n:
		for j in n:
			var a := Vector3(o.x + i * step, hs[i][j + 1], o.z + (j + 1) * step)
			var b := Vector3(o.x + (i + 1) * step, hs[i + 1][j + 1], o.z + (j + 1) * step)
			var c := Vector3(o.x + (i + 1) * step, hs[i + 1][j], o.z + j * step)
			var d := Vector3(o.x + i * step, hs[i][j], o.z + j * step)
			var shade := Color.WHITE.darkened(clampf(0.12 - (a.y - c.y) * 0.02, 0.0, 0.3))
			kit.quad(mat, a, b, c, d, Vector2(step / 8.0, step / 8.0), shade, shade, detail)
	if Landmarks.occupies(o):
		return
	var count: int = {"desert": 4, "forest": 22, "mountain": 5, "grass": 6}[biome]
	if not detail:
		count /= 3
	for i in count:
		var p := o + Vector3(rng.randf_range(4, 92), 0, rng.randf_range(4, 92))
		p.y = MapData.height(p.x, p.z) - 0.2
		if p.y < MapData.WATER_Y or MapData.dist_to_highway(Vector2(p.x, p.z)) < 16.0:
			continue
		var k := props if detail else kit
		match biome:
			"desert":
				if rng.randf() < 0.6:
					k.prism(Mats.flat(Color(0.2, 0.4, 0.2)), p, 0.35, 0.3, rng.randf_range(1.8, 3.4), 6, detail)
					k.box(Mats.flat(Color(0.2, 0.4, 0.2)), p + Vector3(0.6, 1.5, 0), Vector3(1.0, 0.35, 0.35))
				else:
					k.prism(Mats.make("rock", Color(1.0, 0.75, 0.55)), p, rng.randf_range(1, 3), 0.4, rng.randf_range(0.8, 2.6), 5, detail)
			"mountain":
				k.prism(Mats.make("rock"), p, rng.randf_range(2, 6), 0.6, rng.randf_range(2, 8), 5, detail)
			_:
				Chunk.tree(k, p, false, rng)
	if biome == "grass" and rng.randf() < 0.07:
		var p := o + Vector3(48, 0, 48)
		p.y = MapData.height(p.x, p.z)
		if p.y > 0.0 and MapData.dist_to_highway(Vector2(p.x, p.z)) > 30.0:
			kit.box(Mats.make("stucco", Color(0.9, 0.75, 0.6), 0.0, 0.8), p + Vector3(0, 2.0, 0), Vector3(10, 5.0, 8), Mats.make("roof"), Vector2(5, 3.5), detail)
			kit.roof(Mats.make("tile"), p + Vector3(0, 4.52, 0), 10, 8, 2.4)

func _highways(kit: MeshKit, o: Vector3) -> void:
	var bounds := Rect2(o.x, o.z, MapData.CHUNK, MapData.CHUNK)
	var mat := Mats.make("road_ns")
	for line in MapData.HIGHWAYS:
		for s in line.size() - 1:
			var a: Vector2 = line[s]
			var b: Vector2 = line[s + 1]
			var len := a.distance_to(b)
			var dir := (b - a) / len
			var side := Vector2(-dir.y, dir.x) * 8.0
			var n := int(ceil(len / 24.0))
			for i in n:
				var p0 := a + dir * (len * i / n)
				var p1 := a + dir * (len * (i + 1) / n)
				if not bounds.has_point((p0 + p1) * 0.5):
					continue
				if not MapData.district_at(p0.x, p0.y).is_empty() and not MapData.district_at(p1.x, p1.y).is_empty():
					continue
				var v := func(q: Vector2) -> Vector3:
					return Vector3(q.x, maxf(MapData.height(q.x, q.y), 0.0) + 0.12, q.y)
				p1 += dir * 1.0
				kit.quad(mat, v.call(p0 - side), v.call(p0 + side), v.call(p1 + side), v.call(p1 - side),
					Vector2(1, 2), Color.WHITE, Color.WHITE, detail)

func _water(mid: Vector3, o: Vector3, urban: bool) -> void:
	var wet := o.z + MapData.CHUNK > MapData.COAST_Z or Vector2(mid.x, mid.z).distance_to(MapData.LAKE_C) < MapData.LAKE_R + 150
	if urban and o.z + MapData.CHUNK <= MapData.COAST_Z:
		wet = false
	if not wet:
		return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MapData.CHUNK, MapData.CHUNK)
	pm.material = Mats.water()
	mi.mesh = pm
	mi.position = Vector3(mid.x, MapData.WATER_Y, mid.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
