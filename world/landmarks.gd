class_name Landmarks
extends Node3D
## Hand-placed story locations. Each reserves whole 96 m blocks.

# block origins (multiples of 96) kept clear of procedural buildings
const BLOCKS := [
	Vector2i(-1056, 2496), Vector2i(-960, 2496), Vector2i(-1056, 2400), Vector2i(-960, 2400),  # temple
	Vector2i(-1056, 2976), Vector2i(-864, 2976),                      # Reed house, garage
	Vector2i(-864, 2688), Vector2i(-1152, 2688),                      # kitchen, gym
	Vector2i(-480, 2976), Vector2i(-480, 3072), Vector2i(-384, 2976), Vector2i(-384, 3168),  # shops
	Vector2i(-672, 3168), Vector2i(-1248, 3168),                      # cab company, race start
	Vector2i(1632, 1344), Vector2i(1632, 1440), Vector2i(1632, 1536), Vector2i(1632, 1632), Vector2i(1632, 1728), Vector2i(1632, 1824),
	Vector2i(-672, 2976), Vector2i(2496, -2496), Vector2i(-2688, -2592),  # respray booths
	Vector2i(-96, -4224), Vector2i(0, -4224), Vector2i(384, -4128), Vector2i(2880, 288),
]

static var _reserved := {}

static func occupies(o: Vector3) -> bool:
	if _reserved.is_empty():
		for b in BLOCKS:
			_reserved[b] = true
		for s in MapData.PLACES:
			if not s.get("landmark", false):
				continue
			var at := Vector2i((s.pos / MapData.BLOCK).floor()) * int(MapData.BLOCK)
			if s.wild:  # keep trees and farmhouses clear of the site and its edges
				for dx in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						_reserved[at + Vector2i(dx, dz) * int(MapData.BLOCK)] = true
			else:
				_reserved[at] = true
	return _reserved.has(Vector2i(int(o.x), int(o.z)))

static func _label(parent: Node3D, text: String, pos: Vector3, col: Color, yaw := 0.0, size := 72) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 18
	l.pixel_size = 0.012
	l.modulate = col
	l.position = pos
	l.rotation.y = yaw
	l.visibility_range_end = 120.0
	parent.add_child(l)

func _site(id: String) -> Vector3:
	var p: Vector2 = MapData.place(id).pos
	return Vector3(p.x, MapData.height(p.x, p.y), p.y)

func build() -> void:
	_temple()
	# storefronts: [place id, width, tint, sign]
	for s in [["home", 12.0, Color(0.75, 1.0, 0.8), "REED HOUSE"], ["garage", 18.0, Color(0.85, 0.85, 0.9), "SEAN'S GARAGE"],
			["kitchen", 16.0, Color(1.0, 0.9, 0.7), "COMMUNITY KITCHEN"], ["gym", 16.0, Color(0.9, 0.7, 0.6), "IRON ANKH GYM"],
			["clothes", 14.0, Color(0.9, 0.8, 1.0), "LOTUS THREADS"], ["diner", 14.0, Color(0.7, 0.85, 1.0), "BLUE NILE DINER"],
			["barber", 10.0, Color(1.0, 0.8, 0.8), "SCARAB CUTS"], ["arms", 12.0, Color(0.7, 0.75, 0.6), "WATCHMAN SUPPLY"],
			["taxi", 16.0, Color(1.0, 0.9, 0.3), "FERRYMAN CABS"]]:
		_building(s[0], s[1], s[2], s[3])
	_race_start()
	_jetty()
	_sanctuary()
	_ruins()
	_base()
	_airstrip()
	add_child(Wonders.new())

func _airstrip() -> void:
	var r := MapData.AIRSTRIP
	var k := MeshKit.new()
	var c := r.get_center()
	k.box(Mats.make("asphalt"), Vector3(c.x, 0.03, c.y), Vector3(r.size.x, 0.1, r.size.y), null, Vector2(14, 14), true)
	for i in 16:
		k.box(Mats.flat(Color(0.9, 0.9, 0.85), 0.2), Vector3(c.x, 0.1, r.position.y + 20.0 + i * 33.0), Vector3(0.8, 0.02, 14.0))
	k.attach(self)

func _building(id: String, w: float, tint: Color, sign_text: String) -> void:
	var p := _site(id)
	var k := MeshKit.new()
	var back := Vector3(0, 0, -9.0)  # the door and marker face south
	var tex := "stucco" if id in ["home", "kitchen"] else ("metal" if id == "garage" else "shop")
	k.box(Mats.make(tex, tint, 0.0, 0.8), p + back + Vector3(0, 2.6, 0), Vector3(w, 5.2, 10.0), Mats.make("roof"), Vector2(6, 5.2), true)
	k.box(Mats.flat(Color(0.3, 0.18, 0.1)), p + Vector3(0, 1.2, -3.95), Vector3(1.6, 2.4, 0.15))
	if id == "home":
		k.roof(Mats.make("tile"), p + back + Vector3(0, 5.22, 0), w, 10.0, 2.6)
	if id == "garage":
		k.box(Mats.flat(Color(0.12, 0.12, 0.13)), p + Vector3(5, 2.0, -3.95), Vector3(5.5, 4.0, 0.14))
	k.box(Mats.flat(Color(0.05, 0.3, 0.22), 0.2), p + Vector3(0, 4.5, -3.8), Vector3(minf(w, 11.0), 1.1, 0.12))
	k.attach(self)
	_label(self, sign_text, p + Vector3(0, 4.5, -3.7), Color(1.0, 0.85, 0.35))

func _temple() -> void:
	var p := _site("temple")  # entrance steps; the sanctum lies north
	var k := MeshKit.new()
	var stone := Mats.make("temple")
	var gold := Mats.flat(Color(0.95, 0.72, 0.2), 0.25)
	var lapis := Mats.flat(Color(0.1, 0.18, 0.55), 0.1)
	var floor_c := p + Vector3(0, 0, -48)
	k.box(Mats.make("temple", Color(0.85, 0.85, 0.8)), floor_c + Vector3(0, 0.15, 0), Vector3(58, 0.3, 74), null, Vector2(8, 8), true)
	# entrance pylons
	for sx in [-1.0, 1.0]:
		var c: Vector3 = p + Vector3(sx * 16.0, 0, -12)
		k.box(stone, c + Vector3(0, 8, 0), Vector3(14, 16, 6), null, Vector2(7, 4), true)
		k.quad(Mats.make("relief"), c + Vector3(-5.5, 0.4, 3.04), c + Vector3(5.5, 0.4, 3.04), c + Vector3(5.5, 12.4, 3.04), c + Vector3(-5.5, 12.4, 3.04))
		k.box(gold, c + Vector3(0, 16.4, 0), Vector3(15, 0.8, 7))
		k.box(lapis, c + Vector3(0, 13.5, 3.05), Vector3(10, 1.4, 0.15))
		# obelisks
		var ob: Vector3 = p + Vector3(sx * 9.0, 0, -4)
		k.prism(stone, ob, 1.1, 0.7, 14.0, 4, true)
		k.prism(gold, ob + Vector3(0, 14, 0), 0.7, 0.0, 1.8, 4)
	# colonnade
	for i in 6:
		for sx in [-1.0, 1.0]:
			var c: Vector3 = p + Vector3(sx * 11.0, 0.3, -22.0 - i * 8.0)
			k.prism(stone, c, 1.3, 1.1, 8.0, 8, true)
			k.prism(Mats.flat(Color(0.12, 0.55, 0.4)), c + Vector3(0, 8, 0), 1.1, 1.8, 1.0, 8)
	# side and back walls
	for sx in [-1.0, 1.0]:
		k.box(stone, p + Vector3(sx * 26.0, 3.5, -52), Vector3(2, 7, 62), null, Vector2(8, 3.5), true)
	k.box(stone, p + Vector3(0, 6, -84), Vector3(54, 12, 2), null, Vector2(8, 4), true)
	# altar
	k.box(gold, p + Vector3(0, 0.8, -70), Vector3(7, 1.0, 3), null, Vector2(6, 3), true)
	for sx in [-2.6, 2.6]:
		k.prism(Mats.flat(Color(1.0, 0.6, 0.15), 1.0), p + Vector3(sx, 1.3, -70), 0.22, 0.0, 0.8, 5)
	k.attach(self)
	var statue := MinHapi.new()
	statue.position = p + Vector3(0, 0.3, -76)
	statue.scale = Vector3.ONE * 3.2
	statue.rotation.y = PI  # face the entrance
	add_child(statue)
	_label(self, "TEMPLE OF MIN-HAPI", p + Vector3(0, 11, -9), Color(1.0, 0.85, 0.35), 0.0, 110)

func _race_start() -> void:
	var p := _site("race")
	var k := MeshKit.new()
	for sx in [-6.0, 6.0]:
		k.prism(Mats.flat(Color(0.8, 0.8, 0.82)), p + Vector3(sx, 0, 0), 0.2, 0.2, 5.0, 6, true)
	for i in 12:
		k.box(Mats.flat(Color.WHITE if i % 2 == 0 else Color(0.08, 0.08, 0.08), 0.15), p + Vector3(-5.5 + i, 4.8, 0), Vector3(1, 0.8, 0.1))
	k.attach(self)
	_label(self, "GROVE LOOP", p + Vector3(0, 5.8, 0), Color.WHITE)

func _jetty() -> void:
	var p := _site("dock")
	var k := MeshKit.new()
	k.box(Mats.flat(Color(0.4, 0.28, 0.16)), Vector3(p.x, -0.3, 4100), Vector3(8, 0.5, 90), null, Vector2(4, 4), true)
	k.attach(self)

func _sanctuary() -> void:
	var p := _site("vaelith")
	var k := MeshKit.new()
	var crystal := Mats.flat(Color(0.45, 0.85, 1.0), 0.6)
	k.prism(Mats.make("concrete"), p + Vector3(0, -3, 0), 24, 20, 4.0, 10, true)
	for i in 7:
		var a := TAU * i / 7.0
		k.prism(crystal, p + Vector3(cos(a) * 14, 1, sin(a) * 14), 1.4, 0.0, 9.0, 5)
	k.prism(crystal, p + Vector3(0, 6, 0), 0.1, 3.0, 4.0, 6)
	k.prism(crystal, p + Vector3(0, 10, 0), 3.0, 0.1, 4.0, 6)
	k.attach(self)
	_label(self, "SANCTUARY OF VAELITH", p + Vector3(0, 16, 0), Color(0.7, 0.95, 1.0))

func _ruins() -> void:
	var p := _site("ruins")
	var k := MeshKit.new()
	var stone := Mats.make("temple", Color(0.65, 0.65, 0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 16:
		var q := p + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
		q.y = MapData.height(q.x, q.z) - 1.0
		k.prism(stone, q, 1.4, 1.1, rng.randf_range(2, 10), 6, true)
	k.attach(self)

func _base() -> void:
	var p := _site("base")
	var k := MeshKit.new()
	k.box(Mats.make("concrete", Color(0.8, 0.85, 0.75), 0.0, 0.8), p + Vector3(0, 3, -12), Vector3(40, 8, 16), Mats.make("roof"), Vector2(6, 4), true)
	k.prism(Mats.flat(Color(0.8, 0.8, 0.82)), p + Vector3(24, 0, -8), 1.0, 0.6, 12.0, 8, true)
	k.prism(Mats.flat(Color(0.85, 0.85, 0.9)), p + Vector3(24, 12, -8), 1.0, 7.0, 2.5, 10)
	k.attach(self)
