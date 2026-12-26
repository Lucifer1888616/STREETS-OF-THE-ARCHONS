class_name Chunk
extends Node3D
## One 192 m streaming cell. detail=true adds props and collision.

var coord: Vector2i
var detail := false

const HOUSE_TINTS := [Color(1, 1, 1), Color(0.65, 1.0, 0.85), Color(1.0, 0.68, 0.55), Color(0.65, 0.75, 1.0), Color(1.0, 0.86, 0.4)]
const CHROME_TONE := Color(0.5, 0.52, 0.55)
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

	if detail and Settings.detail:
		_ground_detail(kit, o, rng, style, lot)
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
		if lot == "grass" and Settings.detail and not Landmarks.occupies(o):
			var lawn := MeshKit.new()
			_grass(lawn, o, rng)
			var mi := lawn.attach(self, false)
			mi.visibility_range_end = 75.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Raised kerbs, lane arrows, parking bays and bare patches. None of it collides.
func _ground_detail(k: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String, lot: String) -> void:
	var m := Mats.vcol()
	var b := MapData.BLOCK
	var rw := MapData.ROAD_W * 0.5
	var kerb := Color(0.68, 0.66, 0.6)
	var run := b - rw * 2.0
	if not MapData.road_closed(o.x, o.z + 48.0):
		k.cbox(m, o + Vector3(rw + 0.12, 0.09, b * 0.5), Vector3(0.24, 0.12, run), kerb)
		k.cbox(m, o + Vector3(b - rw - 0.12, 0.09, b * 0.5), Vector3(0.24, 0.12, run), kerb)
		var white := Color(0.8, 0.8, 0.76)
		var at := o + Vector3(2.9, 0.033, 22.0)
		k.cbox(m, at, Vector3(0.28, 0.006, 2.2), white)
		for side in [-1.0, 1.0]:
			k.cbox(m, at + Vector3(side * 0.3, 0, -1.0), Vector3(0.22, 0.006, 1.0), white, Basis(Vector3.UP, side * 0.7))
	if not MapData.road_closed(o.x + 48.0, o.z):
		k.cbox(m, o + Vector3(b * 0.5, 0.09, rw + 0.12), Vector3(run, 0.12, 0.24), kerb)
		k.cbox(m, o + Vector3(b * 0.5, 0.09, b - rw - 0.12), Vector3(run, 0.12, 0.24), kerb)
	if Landmarks.occupies(o):
		return
	for i in 3:
		var c := o + Vector3(rng.randf_range(20.0, 76.0), 0.07 + i * 0.003, rng.randf_range(20.0, 76.0))
		var col: Color = Walls.ACCENTS[rng.randi() % Walls.ACCENTS.size()]
		if i < 2:
			var r := rng.randf_range(3.0, 8.0)
			k.prism(Mats.flat(col), c - Vector3(0, 0.004, 0), r, r, 0.004, 24)
		else:
			k.cbox(m, c, Vector3(rng.randf_range(18.0, 34.0), 0.006, 0.9), col, Basis(Vector3.UP, rng.randf() * PI))
	if lot == "grass":
		var dirt := Mats.make("dirt")
		for i in 7:
			var p := o + Vector3(rng.randf_range(14.0, 82.0), 0.058 + i * 0.001, rng.randf_range(14.0, 82.0))
			var r := rng.randf_range(1.2, 3.6)
			k.prism(dirt, p - Vector3(0, 0.004, 0), r, r * 0.92, 0.004, 9)
	elif style in ["towers", "industrial", "port", "harbor", "violet"]:
		# a marked parking strip along the north pavement
		var line := Color(0.84, 0.82, 0.74)
		_ground(k, o.x + 14.0, o.z + 10.2, o.x + 82.0, o.z + 15.6, 0.062, Mats.make("asphalt"), 14.0, false)
		for i in 24:
			k.cbox(m, o + Vector3(14.4 + i * 2.9, 0.07, 12.9), Vector3(0.1, 0.006, 5.0), line)
		for i in 5:  # oil drips
			var p := o + Vector3(rng.randf_range(16.0, 80.0), 0.066, rng.randf_range(11.0, 14.5))
			k.prism(Mats.flat(Color(0.09, 0.08, 0.08)), p, 0.6, 0.55, 0.004, 8)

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
			var tex := "%s#%d" % ["stucco" if style != "copper" else "brick", rng.randi() % 3]
			kit.box(Mats.make(tex, tint, 0.0, 0.8), p, Vector3(w, h, dpt), Mats.make("roof"), Vector2(6, 3.5), detail)
			if detail:
				var lift := rng.randf_range(0.5, 1.5)  # the roof does not quite touch
				kit.roof(Mats.flat(Walls.ACCENTS[rng.randi() % 4]) if rng.randf() < 0.5 else tile, p + Vector3(0, h * 0.5 + lift, 0), w, dpt, rng.randf_range(1.8, 3.4))
				var front := -1.0 if row == 0 else 1.0
				_house_details(kit, p, w, h, dpt, front, rng)

func _house_details(kit: MeshKit, p: Vector3, w: float, h: float, dpt: float, front: float, rng: RandomNumberGenerator) -> void:
	var m := Mats.vcol()
	var base := p - Vector3(0, h * 0.5, 0)
	var f := front * dpt * 0.5
	var trim := Color(0.92, 0.89, 0.8)
	var door: Color = [Color(0.35, 0.2, 0.12), Color(0.12, 0.3, 0.25), Color(0.45, 0.12, 0.1), Color(0.18, 0.22, 0.4)][rng.randi() % 4]
	kit.cbox(m, base + Vector3(0, 1.2, f), Vector3(1.55, 2.45, 0.12), trim)
	kit.cbox(m, base + Vector3(0, 1.12, f + front * 0.07), Vector3(1.25, 2.2, 0.06), door)
	kit.cbox(Mats.paint(), base + Vector3(0.38, 1.15, f + front * 0.12), Vector3(0.09, 0.09, 0.05), Color(0.85, 0.7, 0.3))
	# porch slab, posts and awning
	kit.cbox(m, base + Vector3(0, 0.1, f + front * 1.0), Vector3(3.8, 0.2, 2.0), Color(0.55, 0.52, 0.48))
	for x in [-1.75, 1.75]:
		kit.tube(m, base + Vector3(x, 0.2, f + front * 1.85), base + Vector3(x, 2.75, f + front * 1.85), 0.08, trim)
	kit.cbox(m, base + Vector3(0, 2.85, f + front * 1.0), Vector3(4.0, 0.14, 2.25), Color(0.5, 0.2, 0.14), Basis(Vector3.RIGHT, front * 0.14))
	# chimney
	var cx := w * 0.28 * (1.0 if rng.randf() < 0.5 else -1.0)
	kit.cbox(m, p + Vector3(cx, h * 0.5 + 1.8, -front * dpt * 0.18), Vector3(0.75, 2.4, 0.75), Color(0.45, 0.22, 0.16))
	kit.cbox(m, p + Vector3(cx, h * 0.5 + 3.05, -front * dpt * 0.18), Vector3(0.95, 0.14, 0.95), Color(0.3, 0.28, 0.27))
	# low garden wall with a gap for the path
	var wall := Color(0.75, 0.7, 0.6)
	for side in [-1.0, 1.0]:
		kit.cbox(m, base + Vector3(side * (w * 0.25 + 1.1), 0.35, f + front * 3.6), Vector3(w * 0.5 - 0.6, 0.7, 0.22), wall)
	kit.cbox(m, base + Vector3(0, 0.07, f + front * 2.9), Vector3(1.5, 0.05, 2.0), Color(0.6, 0.57, 0.52))
	# window boxes and shutters
	for x in [-w * 0.3, w * 0.3]:
		if absf(x) > 2.4:
			for sx in [-0.95, 0.95]:
				kit.cbox(m, base + Vector3(x + sx, 1.75, f + front * 0.05), Vector3(0.34, 1.35, 0.08), door.lightened(0.15))
			kit.cbox(m, base + Vector3(x, 0.92, f + front * 0.22), Vector3(1.5, 0.2, 0.3), Color(0.5, 0.3, 0.2))
			for i in 5:
				kit.cbox(m, base + Vector3(x - 0.55 + i * 0.28, 1.1, f + front * 0.22), Vector3(0.18, 0.16, 0.18), [Color(0.85, 0.2, 0.3), Color(0.95, 0.75, 0.2), Color(0.25, 0.5, 0.2)][i % 3])
	# shrubs, mailbox, TV aerial
	for x in [-w * 0.45, w * 0.45]:
		var green := Color(0.14, 0.32, 0.13).lightened(rng.randf() * 0.12)
		var at: Vector3 = base + Vector3(x, 0, f + front * 0.8)
		kit.loft(m, [[at, 0.45, 0.45, green.darkened(0.3)], [at + Vector3(0, 0.45, 0), 0.62, 0.62, green], [at + Vector3(0, 0.95, 0), 0.2, 0.2, green.lightened(0.1)]], 7)
	var box: Vector3 = base + Vector3(1.9, 0, f + front * 3.9)
	kit.tube(m, box, box + Vector3(0, 1.0, 0), 0.05, Color(0.2, 0.2, 0.2), 4)
	kit.cbox(m, box + Vector3(0, 1.12, 0), Vector3(0.28, 0.24, 0.46), Color(0.2, 0.28, 0.45))
	var roof_at := p + Vector3(-cx, h * 0.5 + 1.6, 0)
	kit.tube(m, roof_at, roof_at + Vector3(0, 1.8, 0), 0.025, Color(0.3, 0.3, 0.32), 3)
	for i in 3:
		kit.tube(m, roof_at + Vector3(-0.45 + i * 0.1, 1.2 + i * 0.25, 0), roof_at + Vector3(0.45 - i * 0.1, 1.2 + i * 0.25, 0), 0.016, Color(0.3, 0.3, 0.32), 3)
	# a lean-to carport on some
	if rng.randf() < 0.45:
		var gx := (w * 0.5 + 1.7) * (1.0 if rng.randf() < 0.5 else -1.0)
		kit.cbox(m, base + Vector3(gx, 2.55, 0), Vector3(3.2, 0.12, dpt * 0.75), Color(0.52, 0.5, 0.46))
		for z in [-dpt * 0.3, dpt * 0.3]:
			kit.tube(m, base + Vector3(gx + signf(gx) * 1.45, 0, z), base + Vector3(gx + signf(gx) * 1.45, 2.55, z), 0.06, Color(0.75, 0.75, 0.73), 5)
		kit.cbox(m, base + Vector3(gx, 0.06, 0), Vector3(3.0, 0.04, dpt * 0.9), Color(0.42, 0.41, 0.4))

## Cornice, parapet and roof plant for flat-roofed buildings.
func _roofline(kit: MeshKit, c: Vector3, sx: float, sz: float, rng: RandomNumberGenerator, col: Color) -> void:
	var m := Mats.vcol()
	for side in [-1.0, 1.0]:
		kit.cbox(m, c + Vector3(0, 0.3, side * (sz * 0.5)), Vector3(sx + 0.3, 0.6, 0.3), col)
		kit.cbox(m, c + Vector3(side * (sx * 0.5), 0.3, 0), Vector3(0.3, 0.6, sz), col)
	if rng.randf() < 0.35:
		_sculpture(kit, c + Vector3(rng.randf_range(-0.2, 0.2) * sx, 0.3, 0), rng)
	for i in rng.randi_range(0, 1):
		var p := c + Vector3(rng.randf_range(-0.35, 0.35) * sx, 0.55, rng.randf_range(-0.35, 0.35) * sz)
		kit.cbox(m, p, Vector3(2.2, 1.1, 1.6), Color(0.55, 0.57, 0.58))
		kit.cbox(m, p + Vector3(0, 0.6, 0), Vector3(1.2, 0.14, 1.2), Color(0.18, 0.18, 0.2))
	if rng.randf() < 0.25:
		var p := c + Vector3(sx * 0.25, 0, -sz * 0.2)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				kit.tube(m, p + Vector3(x, 0, z), p + Vector3(x, 2.2, z), 0.09, Color(0.2, 0.2, 0.2), 4)
		var wood := Color(0.45, 0.3, 0.18)
		kit.loft(m, [[p + Vector3(0, 2.2, 0), 1.6, 1.6, wood], [p + Vector3(0, 4.4, 0), 1.6, 1.6, wood], [p + Vector3(0, 5.3, 0), 0.05, 0.05, wood.darkened(0.4)]], 10, false, true)

## A bright solid left on a roof, for no reason anyone will admit.
func _sculpture(kit: MeshKit, c: Vector3, rng: RandomNumberGenerator) -> void:
	var m := Mats.vcol()
	var col: Color = Walls.ACCENTS[rng.randi() % 4]
	var r := rng.randf_range(1.6, 3.2)
	match rng.randi() % 4:
		0:
			var rings := []
			for i in 7:
				var a := -PI * 0.5 + PI * i / 6.0
				rings.append([c + Vector3(0, r + sin(a) * r, 0), maxf(0.02, cos(a) * r), maxf(0.02, cos(a) * r), col])
			kit.loft(m, rings, 12)
		1:
			kit.loft(m, [[c, r, r, col], [c + Vector3(0, r * 2.4, 0), 0.02, 0.02, col]], 4, false, true)
		2:
			for i in 16:
				var a := TAU * i / 16.0
				var b := TAU * (i + 1) / 16.0
				kit.tube(m, c + Vector3(cos(a) * r, r + 0.2 + sin(a) * r, 0), c + Vector3(cos(b) * r, r + 0.2 + sin(b) * r, 0), 0.28, col, 5)
		_:
			kit.cbox(m, c + Vector3(0, r * 1.2, 0), Vector3(r, r, r) * 1.4, col, Basis.from_euler(Vector3(0.78, rng.randf() * TAU, 0.6)))

func _shops(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String) -> void:
	var wall := "stucco" if style == "shops" else ("temple" if style == "old" else "concrete")
	var mix_brick := style == "shops"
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
			kit.box(Mats.make("shop#%d" % (rng.randi() % 3), tint, 0.0, 0.9), p + Vector3(0, 1.75, 0), Vector3(w - 0.6, 3.5, 22.0), null, Vector2(6, 3.5), detail)
			var face_tex := wall if wall == "temple" else "%s#%d" % ["brick" if mix_brick and rng.randf() < 0.35 else wall, rng.randi() % 3]
			kit.box(Mats.make(face_tex, tint, 0.0, 0.8), p + Vector3(0, 3.5 + h * 0.5, 0), Vector3(w - 0.6, h, 22.0), Mats.make("roof"), Vector2(6, 3.5), detail)
			if detail:
				_roofline(kit, p + Vector3(0, 3.5 + h, 0), w - 0.6, 22.0, rng, Color(0.72, 0.66, 0.55) if style != "violet" else Color(0.4, 0.28, 0.55))
				var face := -1.0 if row == 0 else 1.0
				kit.cbox(Mats.vcol(), p + Vector3(0, 3.5, face * 11.2), Vector3(w - 0.6, 0.25, 0.5), Color(0.82, 0.76, 0.62))
				var cloth: Color = [Color(0.6, 0.12, 0.1), Color(0.1, 0.35, 0.3), Color(0.15, 0.2, 0.45), Color(0.75, 0.55, 0.15)][rng.randi() % 4]
				_shopfront(kit, p, w, h, face, style, rng)
				var bays := int((w - 1.5) / 1.1)
				for i in bays:
					kit.cbox(Mats.vcol(), p + Vector3(-bays * 0.55 + 0.55 + i * 1.1, 2.85, face * 11.75), Vector3(1.1, 0.08, 1.5), cloth if i % 2 == 0 else Color(0.9, 0.86, 0.76), Basis(Vector3.RIGHT, face * 0.35))
			if detail and rng.randf() < (0.9 if style == "violet" else 0.45):
				var neon: Color = NEON[rng.randi() % NEON.size()]
				var front := -11.15 if row == 0 else 11.15
				kit.box(Mats.flat(neon, 0.9), p + Vector3(0, 4.2, front), Vector3(w * 0.55, 0.9, 0.15))
			cx += w

const SHOP_NAMES := ["CLUCK PALACE", "NILE LAUNDRY", "PAWN & GOLD", "SCARAB LIQUOR", "24 HR DONUTS", "VIDEO ORBIT",
	"LOTUS PHARMACY", "BARGAIN BARGE", "TAQUERIA SOL", "RECORD CRATE", "IBIS TRAVEL", "CHECKS CASHED", "PIZZA PHARAOH",
	"HAIR BY NEF", "ATOMIC APPLIANCE", "PHONE CARDS", "TIRE KINGDOM", "PSYCHIC ADVICE"]

## Painted signboard, a projecting sign, then iron balconies or a fire escape above.
func _shopfront(kit: MeshKit, p: Vector3, w: float, h: float, face: float, style: String, rng: RandomNumberGenerator) -> void:
	var m := Mats.vcol()
	var front := p + Vector3(0, 0, face * 11.0)
	var colours := [Color(0.65, 0.1, 0.1), Color(0.08, 0.32, 0.5), Color(0.1, 0.38, 0.2), Color(0.8, 0.55, 0.05), Color(0.35, 0.1, 0.45), Color(0.1, 0.1, 0.12)]
	var board: Color = colours[rng.randi() % colours.size()]
	var bw := minf(w - 2.0, 11.0)
	kit.cbox(m, front + Vector3(0, 4.35, face * 0.3), Vector3(bw, 1.15, 0.18), board)
	kit.cbox(m, front + Vector3(0, 4.96, face * 0.32), Vector3(bw + 0.2, 0.09, 0.2), Color(0.9, 0.85, 0.6))
	var label := Label3D.new()
	label.text = SHOP_NAMES[rng.randi() % SHOP_NAMES.size()]
	label.font_size = 72
	label.outline_size = 14
	label.pixel_size = minf(0.0105, bw / (label.text.length() * 46.0))
	label.modulate = Color(1.0, 0.95, 0.75)
	label.double_sided = false
	label.position = front + Vector3(0, 4.35, face * 0.41)
	label.rotation.y = 0.0 if face > 0 else PI
	label.visibility_range_end = 75.0
	add_child(label)
	var blade: Vector3 = front + Vector3((w * 0.5 - 1.0) * (1.0 if rng.randf() < 0.5 else -1.0), 5.6, face * 0.75)
	kit.cbox(Mats.flat(board.lightened(0.25), 0.3), blade, Vector3(0.14, 1.3, 1.0), Color.WHITE)
	kit.tube(m, blade + Vector3(0, 0.7, -face * 0.7), blade + Vector3(0, 0.7, face * 0.4), 0.03, Color(0.15, 0.15, 0.15), 4)
	var floors := int(h / 3.5)
	if floors < 2 or style == "violet":
		return
	var iron := Color(0.13, 0.13, 0.15)
	var escape := rng.randf() < 0.5
	var width := 3.4 if escape else minf(w - 4.0, 9.0)
	var x := (-w * 0.22 if escape else 0.0)
	for i in range(1, mini(floors, 4)):
		var deck := front + Vector3(x, 3.5 + i * 3.5 - 3.4, face * 0.65)
		if not escape and i % 2 == 0:
			continue
		deck.y = 3.6 + i * 3.5 - 0.05
		if deck.y > 3.5 + h - 1.5:
			break
		kit.cbox(m, deck, Vector3(width, 0.1, 1.3), iron.lightened(0.15))
		kit.cbox(m, deck + Vector3(0, 0.95, face * 0.63), Vector3(width, 0.07, 0.07), iron)
		for j in int(width / 0.45) + 1:
			kit.cbox(m, deck + Vector3(-width * 0.5 + j * 0.45, 0.48, face * 0.63), Vector3(0.05, 0.95, 0.05), iron)
		if escape:
			kit.tube(m, deck + Vector3(-1.4, -3.4, face * 0.45), deck + Vector3(1.4, 0.0, face * 0.45), 0.05, iron, 4)
			kit.tube(m, deck + Vector3(-1.0, -3.4, face * 0.45), deck + Vector3(1.7, 0.0, face * 0.45), 0.05, iron, 4)

## Scattered triangles so lawns are not one flat field.
func _grass(k: MeshKit, o: Vector3, rng: RandomNumberGenerator) -> void:
	var mat := Mats.vcol()
	var tones := [Color(0.1, 0.45, 0.36), Color(0.62, 0.74, 0.28), Color(0.96, 0.72, 0.12)]
	for i in 45:
		var p := o + Vector3(rng.randf_range(11.0, 85.0), 0.05, rng.randf_range(11.0, 85.0))
		var r := rng.randf_range(0.22, 0.45)
		var side := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * r * 0.6
		var tip := p + Vector3(0, r * 1.3, 0)
		var col: Color = tones[2 if i % 17 == 0 else i % 2]
		k.tri(mat, p - side, p + side, tip, col)
		k.tri(mat, p + side, p - side, tip, col)

func _towers(kit: MeshKit, o: Vector3, rng: RandomNumberGenerator) -> void:
	for ix in 2:
		for iz in 2:
			var w := rng.randf_range(22.0, 30.0)
			var floors := rng.randi_range(6, 24)
			var p := o + Vector3(29.0 + ix * 38.0, 0, 29.0 + iz * 38.0)
			var tex := "%s#%d" % ["glass" if rng.randf() < 0.6 else "concrete", rng.randi() % 3]
			var mat := Mats.make(tex, Color.WHITE, 0.0, 0.85)
			# slabs hover one above another, each turned a little further
			var slabs := 1 + floors / 7
			var each := floors * 3.5 / slabs
			var y := 0.0
			var twist := rng.randf_range(-0.22, 0.22)
			for i in slabs:
				var size := w * (1.0 - i * 0.09)
				var lean := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
				kit.box(mat, p + lean + Vector3(0, y + each * 0.5, 0), Vector3(size, each, size), Mats.make("roof"), Vector2(7, 3.5), detail and i == 0, twist * i)
				y += each + 1.6
			if detail and rng.randf() < 0.45:
				_sculpture(kit, p + Vector3(0, y + 1.0, 0), rng)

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
		var pr := 6.5
		k.card(Mats.light_pool(), p + Vector3(-pr, 0.13, pr), p + Vector3(pr, 0.13, pr), p + Vector3(pr, 0.13, -pr), p + Vector3(-pr, 0.13, -pr))
	if not Landmarks.occupies(o):
		_furniture(k, o, rng, style, e)
	# trees / palms
	if Landmarks.occupies(o):
		return  # landmark blocks keep only road markings and lamps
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

## Zebra crossings, hydrants, bins, benches, shelters, utility poles and wires.
func _furniture(k: MeshKit, o: Vector3, rng: RandomNumberGenerator, style: String, e: float) -> void:
	var m := Mats.vcol()
	var b := MapData.BLOCK
	var rw := MapData.ROAD_W * 0.5
	if not MapData.road_closed(o.x, o.z):
		var paint := Color(0.82, 0.82, 0.78)
		for i in 6:
			var t := -rw + 1.6 + i * 2.15
			k.cquad(m, o + Vector3(t - 0.45, 0.035, rw + 3.2), o + Vector3(t + 0.45, 0.035, rw + 3.2), o + Vector3(t + 0.45, 0.035, rw + 0.7), o + Vector3(t - 0.45, 0.035, rw + 0.7), paint)
			k.cquad(m, o + Vector3(rw + 0.7, 0.035, t + 0.45), o + Vector3(rw + 3.2, 0.035, t + 0.45), o + Vector3(rw + 3.2, 0.035, t - 0.45), o + Vector3(rw + 0.7, 0.035, t - 0.45), paint)
		# manhole
		k.loft(m, [[o + Vector3(1.8, 0.0, 40), 0.55, 0.55, Color(0.13, 0.12, 0.12)], [o + Vector3(1.8, 0.032, 40), 0.55, 0.55, Color(0.17, 0.15, 0.14)]], 10)
	if rng.randf() < 0.7:
		var p := o + Vector3(e + 0.4, 0, rng.randf_range(16, 80))
		var red := Color(0.8, 0.16, 0.1)
		k.loft(m, [[p, 0.2, 0.2, red], [p + Vector3(0, 0.55, 0), 0.16, 0.16, red], [p + Vector3(0, 0.75, 0), 0.1, 0.1, red.lightened(0.15)]], 8)
		k.tube(m, p + Vector3(-0.27, 0.45, 0), p + Vector3(0.27, 0.45, 0), 0.07, red)
	for i in 2:
		if rng.randf() < 0.6:
			var p := o + Vector3(rng.randf_range(16, 80), 0, e + 1.6)
			var green := Color(0.14, 0.27, 0.22)
			k.loft(m, [[p, 0.32, 0.32, green.darkened(0.3)], [p + Vector3(0, 0.9, 0), 0.38, 0.38, green], [p + Vector3(0, 1.02, 0), 0.42, 0.42, CHROME_TONE]], 9)
	if rng.randf() < 0.45:
		var p := o + Vector3(e + 2.0, 0, rng.randf_range(20, 76))
		var wood := Color(0.5, 0.32, 0.16)
		k.cbox(m, p + Vector3(0, 0.45, 0), Vector3(0.55, 0.08, 1.9), wood)
		k.cbox(m, p + Vector3(0.3, 0.8, 0), Vector3(0.08, 0.45, 1.9), wood)
		for z in [-0.75, 0.75]:
			k.cbox(m, p + Vector3(0, 0.22, z), Vector3(0.5, 0.44, 0.08), Color(0.2, 0.2, 0.22))
	if style in ["shops", "towers", "violet", "old"] and rng.randf() < 0.3:
		var p := o + Vector3(e + 1.6, 0, 52)
		var frame := Color(0.25, 0.28, 0.3)
		for z in [-1.8, 1.8]:
			k.tube(m, p + Vector3(0.6, 0, z), p + Vector3(0.6, 2.5, z), 0.07, frame)
		k.cbox(m, p + Vector3(0.05, 2.55, 0), Vector3(1.6, 0.1, 4.1), frame)
		k.cbox(Mats.paint(), p + Vector3(0.65, 1.4, 0), Vector3(0.06, 1.6, 3.5), Color(0.1, 0.16, 0.22))
		k.cbox(Mats.vglow(), p + Vector3(0.6, 1.4, 1.5), Vector3(0.07, 1.3, 0.55), Color(0.55, 0.75, 0.6))
	if style in ["home", "industrial", "ash", "copper", "iron", "harbor"]:
		# wooden utility poles strung with sagging wires along the block
		var wood := Color(0.3, 0.21, 0.13)
		var px := b - rw - 2.6
		for z in [14.0, 48.0, 82.0]:
			var p := o + Vector3(px, 0, z)
			k.loft(m, [[p, 0.16, 0.16, wood], [p + Vector3(0, 8.4, 0), 0.11, 0.11, wood]], 6)
			k.cbox(m, p + Vector3(0, 7.9, 0), Vector3(1.6, 0.1, 0.1), wood)
		for x in [-0.7, 0.0, 0.7]:
			for span in [[14.0, 48.0], [48.0, 82.0], [82.0, 110.0]]:
				var a := o + Vector3(px + x, 7.98, span[0])
				var c := o + Vector3(px + x, 7.98, span[1])
				var mid := (a + c) * 0.5 - Vector3(0, 0.45, 0)
				k.tube(m, a, mid, 0.014, Color(0.05, 0.05, 0.06), 3)
				k.tube(m, mid, c, 0.014, Color(0.05, 0.05, 0.06), 3)

static func tree(k: MeshKit, p: Vector3, palm: bool, rng: RandomNumberGenerator) -> void:
	var m := Mats.vcol()
	var bark := Color(0.2, 0.1, 0.22)
	if palm:
		var h := rng.randf_range(6.0, 9.5)
		var top := p + Vector3(rng.randf_range(-0.8, 0.8), h, rng.randf_range(-0.8, 0.8))
		k.tube(m, p, p.lerp(top, 0.82), 0.14, bark, 5)
		var leaf: Color = [Color(0.06, 0.55, 0.45), Color(0.45, 0.7, 0.25), Color(0.95, 0.62, 0.12)][rng.randi() % 3]
		for i in 6:
			var a := TAU * i / 6.0 + rng.randf() * 0.3
			var tip := top + Vector3(cos(a) * 3.4, -0.9 if i % 2 == 0 else 0.6, sin(a) * 3.4)
			var side := Vector3(-sin(a), 0, cos(a)) * 0.9
			var mid := top.lerp(tip, 0.45)
			for f in [[top, mid + side, tip], [top, tip, mid - side], [top, tip, mid + side], [top, mid - side, tip]]:
				k.tri(m, f[0], f[1], f[2], leaf)
		k.loft(m, [[top + Vector3(0, -0.35, 0), 0.05, 0.05, bark], [top, 0.38, 0.38, Color(0.86, 0.23, 0.16)], [top + Vector3(0, 0.35, 0), 0.05, 0.05, bark]], 6)
		k.solid(p + Vector3(0, 1.0, 0), Vector3(0.4, 2.0, 0.4))
	else:
		var h := rng.randf_range(2.2, 3.2)
		k.tube(m, p, p + Vector3(0, h - 0.6, 0), 0.16, bark, 5)
		k.solid(p + Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.5))
		var leaf: Color = [Color(0.06, 0.5, 0.42), Color(0.2, 0.36, 0.62), Color(0.85, 0.35, 0.2), Color(0.55, 0.68, 0.22)][rng.randi() % 4]
		var c := p + Vector3(0, h + 2.2, 0)
		match rng.randi() % 3:
			0:  # a ball
				var rings := []
				for i in 7:
					var a := -PI * 0.5 + PI * i / 6.0
					rings.append([c + Vector3(0, sin(a) * 1.7, 0), maxf(0.02, cos(a) * 1.7), maxf(0.02, cos(a) * 1.7), leaf])
				k.loft(m, rings, 10)
			1:  # two cones
				for i in 2:
					var base := c + Vector3(0, -1.6 + i * 1.3, 0)
					k.loft(m, [[base, 1.8 - i * 0.5, 1.8 - i * 0.5, leaf.darkened(0.15 * (1 - i))], [base + Vector3(0, 2.0, 0), 0.02, 0.02, leaf]], 7, false, true)
			_:  # a turned cube
				k.cbox(m, c, Vector3(2.4, 2.4, 2.4), leaf, Basis.from_euler(Vector3(0.6, rng.randf() * TAU, 0.6)))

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
