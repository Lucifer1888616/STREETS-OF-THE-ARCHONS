class_name Wonders
extends Node3D
## Hand-designed landmarks. One builder per id in MapData.PLACES, around a local origin.
## Each stays inside a single city block (about 76 x 76 m), so no street is cut.

const STONE := Color(0.72, 0.62, 0.45)
const CONCRETE := Color(0.55, 0.55, 0.54)
const STEEL := Color(0.38, 0.4, 0.44)
const DARK := Color(0.07, 0.07, 0.09)
const RUST := Color(0.48, 0.24, 0.14)
const WHITE := Color(0.9, 0.9, 0.86)
const GOLD := Color(0.93, 0.72, 0.22)
const VIOLET := Color(0.36, 0.16, 0.55)
const RED := Color(0.66, 0.1, 0.1)
const CYAN := Color(0.3, 0.88, 1.0)
const MAGENTA := Color(1.0, 0.22, 0.72)
const AMBER := Color(1.0, 0.62, 0.1)
const SIGHT := 800.0

var sites := {}          # id -> Node3D
var _spin: Array = []    # [node, axis, speed]
var _wheel: Node3D
var _cars: Array = []

func _ready() -> void:
	for p in MapData.PLACES:
		if not p.get("landmark", false):
			continue
		var n := Node3D.new()
		n.position = Vector3(p.pos.x, maxf(0.0, MapData.height(p.pos.x, p.pos.y)), p.pos.y)
		add_child(n)
		sites[p.id] = n
		var k := MeshKit.new()
		call("_" + p.id, k, n)
		_finish(k, n)

func _finish(k: MeshKit, n: Node3D) -> void:
	var mi := k.attach(n)
	mi.visibility_range_end = SIGHT

func _process(delta: float) -> void:
	for s in _spin:
		s[0].rotate_object_local(s[1], s[2] * delta)
	if _wheel != null:
		_wheel.rotate_object_local(Vector3.BACK, delta * 0.12)
		for c in _cars:
			c.rotation.z = -_wheel.rotation.z  # gondolas hang level

# ---- helpers ----

func _block(k: MeshKit, col: Color, c: Vector3, size: Vector3, collide := true) -> void:
	k.box(Mats.flat(col), c, size, null, Vector2(6, 4), collide)

func _ball(k: MeshKit, mat: Material, c: Vector3, r: float, col: Color, squash := 1.0, sides := 16) -> void:
	var rings := []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		var rr := maxf(0.02, cos(a) * r)
		rings.append([c + Vector3(0, sin(a) * r * squash, 0), rr, rr, col])
	k.loft(mat, rings, sides, false)

func _ring(k: MeshKit, mat: Material, c: Vector3, r: float, thick: float, col: Color, basis := Basis(), sides := 32) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		k.tube(mat, c + basis * Vector3(cos(a) * r, 0, sin(a) * r), c + basis * Vector3(cos(b) * r, 0, sin(b) * r), thick, col, 6)

func _sign(n: Node3D, text: String, pos: Vector3, col: Color, size := 110) -> void:
	for side in [0.0, PI]:
		var l := Label3D.new()
		l.text = text
		l.font_size = size
		l.outline_size = 20
		l.pixel_size = 0.014
		l.modulate = col
		l.double_sided = false
		l.position = pos + Vector3(0, 0, 0.1 if side == 0.0 else -0.1)
		l.rotation.y = side
		l.visibility_range_end = 220.0
		n.add_child(l)

func _spinner(parent: Node3D, pos: Vector3, axis: Vector3, speed: float) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	_spin.append([j, axis, speed])
	return j

func _smoke(parent: Node3D, pos: Vector3, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.direction = Vector3.UP
	p.spread = 9.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.4
	p.gravity = Vector3(0.45, 0.1, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.7
	var b := SphereMesh.new()
	b.radius = 1.3
	b.height = 2.6
	b.radial_segments = 7
	b.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	b.material = m
	p.mesh = b
	p.position = pos
	p.visibility_range_end = 450.0
	parent.add_child(p)

# ---- Crown City ----

func _black_cube(k: MeshKit, n: Node3D) -> void:
	var glass := Mats.paint()
	for i in 3:  # stepped plinth
		_block(k, Color(0.16, 0.14, 0.2), Vector3(0, 0.3 + i * 0.6, 0), Vector3(48 - i * 8, 0.6, 48 - i * 8))
	k.cbox(glass, Vector3(0, 17.5, 0), Vector3(22, 22, 22), Color(0.025, 0.02, 0.035))
	k.solid(Vector3(0, 17.5, 0), Vector3(22, 22, 22))
	for y in [6.5, 28.5]:
		for side in [-1.0, 1.0]:
			k.cbox(Mats.vglow(), Vector3(0, y, side * 11.05), Vector3(22.1, 0.18, 0.1), VIOLET.lightened(0.3))
			k.cbox(Mats.vglow(), Vector3(side * 11.05, y, 0), Vector3(0.1, 0.18, 22.1), VIOLET.lightened(0.3))
	_block(k, DARK, Vector3(0, 4.2, 0), Vector3(3, 4.6, 3))
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a) * 30.0, 0, sin(a) * 30.0)
		k.prism(Mats.flat(Color(0.2, 0.17, 0.26)), p, 1.6, 1.0, 14.0, 4, true)
		k.prism(Mats.flat(Color(0.8, 0.82, 0.9), 0.4), p + Vector3(0, 14, 0), 1.0, 0.0, 2.6, 4)
	var crown := _spinner(n, Vector3(0, 34, 0), Vector3.UP, 0.25)
	var c := MeshKit.new()
	_ring(c, Mats.vglow(), Vector3.ZERO, 7.0, 0.3, Color(0.82, 0.84, 0.95))
	for i in 7:
		var a := TAU * i / 7.0
		c.prism(Mats.flat(Color(0.82, 0.84, 0.95), 0.6), Vector3(cos(a) * 7.0, 0, sin(a) * 7.0), 0.7, 0.0, 3.4, 4)
	_finish(c, crown)

func _amethyst(k: MeshKit, n: Node3D) -> void:
	_block(k, Color(0.24, 0.1, 0.38), Vector3(0, 7, -12), Vector3(56, 14, 30))
	for x in [-22.0, 22.0]:
		k.loft(Mats.paint(), [[Vector3(x, 14, -12), 8, 8, VIOLET], [Vector3(x, 26, -12), 8, 8, VIOLET.lightened(0.15)]], 14, false)
		_ball(k, Mats.paint(), Vector3(x, 26, -12), 8.0, GOLD, 0.8)
		k.tube(Mats.vglow(), Vector3(x, 32, -12), Vector3(x, 36, -12), 0.2, GOLD)
	# giant cut gem over the doors
	k.loft(Mats.paint(), [[Vector3(0, 14.5, -2), 0.2, 0.2, MAGENTA.darkened(0.3)], [Vector3(0, 20, -2), 6.5, 6.5, VIOLET.lightened(0.35)],
		[Vector3(0, 23, -2), 4.0, 4.0, Color(0.75, 0.55, 1.0)], [Vector3(0, 24.5, -2), 0.3, 0.3, WHITE]], 7)
	# canopy, columns and running lights
	_block(k, GOLD.darkened(0.2), Vector3(0, 5.4, 8), Vector3(26, 0.8, 12), false)
	for x in [-11.0, -4.0, 4.0, 11.0]:
		k.prism(Mats.flat(GOLD, 0.15), Vector3(x, 0, 13), 0.45, 0.45, 5.0, 8, true)
	for i in 24:
		var x := -12.6 + i * 1.1
		k.cbox(Mats.vglow(), Vector3(x, 4.85, 14.05), Vector3(0.45, 0.35, 0.1), [MAGENTA, CYAN, AMBER][i % 3])
	for i in 9:
		k.cbox(Mats.vglow(), Vector3(-24 + i * 6.0, 9.0, 3.1), Vector3(0.35, 9.0, 0.12), MAGENTA if i % 2 == 0 else CYAN)
	_block(k, DARK, Vector3(0, 2.1, 3.1), Vector3(9, 4.2, 0.3), false)
	_sign(n, "THE AMETHYST", Vector3(0, 7.6, 14.2), Color(1.0, 0.8, 1.0), 150)

func _crown_spire(k: MeshKit, n: Node3D) -> void:
	var y := 0.0
	var w := 30.0
	for i in 6:
		var h := 17.0 - i * 1.3
		k.box(Mats.make("glass", Color(0.72, 0.6, 1.0), 0.0, 0.85), Vector3(0, y + h * 0.5, 0), Vector3(w, h, w), Mats.flat(DARK), Vector2(7, 3.5), i == 0)
		_block(k, Color(0.8, 0.82, 0.9), Vector3(0, y + h + 0.3, 0), Vector3(w + 1.0, 0.6, w + 1.0), false)
		y += h + 0.6
		w -= 4.0
	k.prism(Mats.flat(Color(0.82, 0.84, 0.95), 0.3), Vector3(0, y, 0), 3.0, 0.0, 22.0, 4)
	_ring(k, Mats.vglow(), Vector3(0, y + 7, 0), 5.0, 0.35, VIOLET.lightened(0.4))
	_sign(n, "CROWN", Vector3(0, 6, 15.2), Color(0.9, 0.85, 1.0))

func _neon_dome(k: MeshKit, n: Node3D) -> void:
	k.loft(Mats.flat(DARK), [[Vector3(0, 0, 0), 26, 26, Color.WHITE], [Vector3(0, 4, 0), 26, 26, Color.WHITE]], 24, true)
	k.solid(Vector3(0, 2, 0), Vector3(40, 4, 40))
	_ball(k, Mats.paint(), Vector3(0, 4, 0), 22.0, Color(0.12, 0.2, 0.34), 0.75, 24)
	for i in 8:
		var a := TAU * i / 8.0
		var prev := Vector3(cos(a) * 22.2, 4, sin(a) * 22.2)
		for j in range(1, 7):
			var t := j / 6.0 * PI * 0.5
			var q := Vector3(cos(a) * cos(t) * 22.2, 4 + sin(t) * 16.8, sin(a) * cos(t) * 22.2)
			k.tube(Mats.vglow(), prev, q, 0.22, [MAGENTA, CYAN, AMBER, VIOLET.lightened(0.4)][i % 4], 5)
			prev = q
	for i in 10:
		var a := TAU * i / 10.0 + 0.3
		var p := Vector3(cos(a) * 32.0, 0, sin(a) * 32.0)
		k.tube(Mats.vcol(), p, p + Vector3(0, 5, 0), 0.25, STEEL)
		_ball(k, Mats.vglow(), p + Vector3(0, 6, 0), 1.3, [MAGENTA, CYAN, AMBER][i % 3], 1.0, 8)
	_sign(n, "NEON GARDENS", Vector3(0, 6.5, 26.5), CYAN)

func _ring_array(k: MeshKit, n: Node3D) -> void:
	_block(k, CONCRETE, Vector3(0, 1, 0), Vector3(30, 2, 30))
	k.loft(Mats.vcol(), [[Vector3(0, 2, 0), 7, 7, CONCRETE], [Vector3(0, 12, 0), 3.0, 3.0, STEEL], [Vector3(0, 30, 0), 1.6, 1.6, STEEL]], 10)
	k.solid(Vector3(0, 8, 0), Vector3(9, 14, 9))
	_ball(k, Mats.vglow(), Vector3(0, 32, 0), 3.2, CYAN)
	var tilts := [Vector3(0.5, 0, 0), Vector3(-0.35, 0, 0.5), Vector3(0.1, 0, -0.6)]
	for i in 3:
		var j := _spinner(n, Vector3(0, 32, 0), Vector3.UP, 0.18 * (i + 1) * (1.0 if i != 1 else -1.0))
		var c := MeshKit.new()
		_ring(c, Mats.paint(), Vector3.ZERO, 9.0 + i * 5.0, 0.55, Color(0.75, 0.77, 0.85), Basis.from_euler(tilts[i]), 36)
		_finish(c, j)
	for x in [-24.0, 24.0]:
		k.prism(Mats.flat(STEEL), Vector3(x, 0, 18), 1.0, 0.4, 9.0, 6, true)
		_ball(k, Mats.paint(), Vector3(x, 11, 18), 3.0, WHITE, 0.45)

func _marant(k: MeshKit, n: Node3D) -> void:
	var wall := Color(0.3, 0.26, 0.36)
	_block(k, wall, Vector3(0, 6, -14), Vector3(34, 12, 18))
	for x in [-22.0, 22.0]:
		_block(k, wall.darkened(0.15), Vector3(x, 4.5, -10), Vector3(12, 9, 22))
		k.prism(Mats.flat(DARK), Vector3(x, 9, -10), 8.6, 0.0, 6.0, 4)
	k.roof(Mats.flat(DARK), Vector3(0, 12.02, -14), 34, 18, 5.0)
	for x in range(-14, 15, 4):
		for y in [3.0, 8.5]:
			k.cbox(Mats.flat(Color(0.9, 0.75, 0.4), 0.0, 0.9), Vector3(x, y, -4.9), Vector3(1.6, 3.0, 0.15), Color.WHITE)
	for x in range(-9, 10, 3):
		k.prism(Mats.flat(WHITE), Vector3(x, 0, -3.0), 0.35, 0.3, 7.0, 8, true)
	_block(k, WHITE, Vector3(0, 7.3, -3.5), Vector3(21, 0.6, 3), false)
	# pool, hedges and iron fence
	k.cbox(Mats.paint(), Vector3(0, 0.15, 14), Vector3(22, 0.2, 10), Color(0.08, 0.35, 0.5))
	for x in [-24.0, -18.0, 18.0, 24.0]:
		_ball(k, Mats.vcol(), Vector3(x, 1.4, 14), 1.8, Color(0.12, 0.28, 0.14), 1.3, 8)
	for side in [-1.0, 1.0]:
		for i in 26:
			var x: float = side * (6.0 + i * 1.2)
			k.tube(Mats.vcol(), Vector3(x, 0, 34), Vector3(x, 2.4, 34), 0.07, DARK, 4)
		k.tube(Mats.vcol(), Vector3(side * 6.0, 2.1, 34), Vector3(side * 36.0, 2.1, 34), 0.08, DARK, 4)
		k.solid(Vector3(side * 21.0, 1.2, 34), Vector3(30, 2.4, 0.3))
		_block(k, wall, Vector3(side * 5.0, 1.8, 34), Vector3(1.6, 3.6, 1.6))
		_ball(k, Mats.vglow(), Vector3(side * 5.0, 4.2, 34), 0.6, AMBER, 1.0, 8)

# ---- Ironhaven ----

func _foundry(k: MeshKit, n: Node3D) -> void:
	k.box(Mats.make("brick", Color(0.85, 0.7, 0.62), 0.0, 0.8), Vector3(0, 6, -4), Vector3(52, 12, 30), Mats.make("roof"), Vector2(6, 4), true)
	for x in [-17.0, 0.0, 17.0]:  # saw-tooth roof lights
		k.roof(Mats.make("metal", Color(0.8, 0.65, 0.55)), Vector3(x, 12.02, -4), 16, 30, 4.0)
	for i in 4:
		var p := Vector3(-20 + i * 13.0, 0, -28)
		var h := 30.0 + (i % 2) * 9.0
		k.prism(Mats.make("brick"), p, 2.4, 1.6, h, 10, true)
		for y in [h - 2.0, h - 6.0]:
			k.prism(Mats.flat(WHITE), p + Vector3(0, y, 0), 1.85, 1.82, 1.4, 10)
		_smoke(n, p + Vector3(0, h + 1.0, 0), Color(0.28, 0.25, 0.24, 0.42))
	# open furnace mouth and molten runner
	_block(k, DARK, Vector3(0, 4, 11.1), Vector3(14, 8, 0.4), false)
	k.cbox(Mats.vglow(), Vector3(0, 3.0, 11.4), Vector3(10, 5.5, 0.2), Color(1.0, 0.42, 0.05))
	k.cbox(Mats.vglow(), Vector3(0, 0.2, 22), Vector3(2.4, 0.2, 22), Color(1.0, 0.55, 0.08))
	for x in [-2.0, 2.0]:
		_block(k, RUST, Vector3(x, 0.4, 22), Vector3(0.6, 0.8, 22), false)
	for x in [-24.0, 24.0]:
		k.tube(Mats.vcol(), Vector3(x, 0, 24), Vector3(x, 13, 24), 0.6, RUST)
		k.solid(Vector3(x, 6, 24), Vector3(1.2, 12, 1.2))
	k.tube(Mats.vcol(), Vector3(-24, 13, 24), Vector3(24, 13, 24), 0.7, AMBER.darkened(0.3))
	k.tube(Mats.vcol(), Vector3(6, 13, 24), Vector3(6, 7, 24), 0.1, DARK, 4)
	k.loft(Mats.vcol(), [[Vector3(6, 3.5, 24), 1.6, 1.6, DARK], [Vector3(6, 7, 24), 2.3, 2.3, RUST]], 10, false, true)

func _mantis(k: MeshKit, n: Node3D) -> void:
	var m := Mats.paint()
	var bronze := Color(0.55, 0.38, 0.14)
	# abdomen, thorax and triangular head
	k.loft(m, [[Vector3(0, 7, -20), 0.5, 0.5, bronze.darkened(0.2)], [Vector3(0, 8, -14), 4.5, 4.0, bronze],
		[Vector3(0, 9, -6), 3.2, 3.0, bronze.darkened(0.1)], [Vector3(0, 12, -1), 2.0, 2.0, bronze]], 8, true, true)
	k.loft(m, [[Vector3(0, 11, -2), 1.8, 1.8, bronze], [Vector3(0, 19, 4), 1.4, 1.4, AMBER.darkened(0.35)]], 8)
	k.loft(m, [[Vector3(0, 18.5, 5), 0.6, 0.8, AMBER.darkened(0.3)], [Vector3(0, 22, 5), 4.6, 2.2, bronze], [Vector3(0, 23.6, 5), 3.6, 1.6, bronze]], 6)
	for x in [-3.6, 3.6]:
		_ball(k, Mats.vglow(), Vector3(x, 22.6, 5.8), 1.4, AMBER, 1.0, 10)
		k.tube(m, Vector3(x * 0.4, 24, 5), Vector3(x * 1.8, 30, 9), 0.18, bronze, 4)
	for side in [-1.0, 1.0]:
		# raised forearms
		k.tube(m, Vector3(side * 1.4, 14, 1), Vector3(side * 7, 11, 8), 0.8, RUST)
		k.tube(m, Vector3(side * 7, 11, 8), Vector3(side * 4, 19, 14), 0.65, bronze)
		k.tube(m, Vector3(side * 4, 19, 14), Vector3(side * 3, 14, 17), 0.3, DARK, 5)
		for z in [-12.0, -4.0]:
			var knee := Vector3(side * 12, 12, z - 2)
			k.tube(m, Vector3(side * 2.5, 9, z), knee, 0.55, RUST)
			k.tube(m, knee, Vector3(side * 17, 0, z), 0.4, DARK.lightened(0.15))
			k.solid(Vector3(side * 16.5, 2, z), Vector3(1.6, 4, 1.6))
	# the yard it was built from
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	for i in 34:
		var p := Vector3(rng.randf_range(-34, 34), 0, rng.randf_range(-34, 34))
		if absf(p.x) < 18.0:
			p.x = signf(p.x + 0.01) * rng.randf_range(20, 34)
		var s := Vector3(rng.randf_range(1.5, 4.5), rng.randf_range(0.6, 2.2), rng.randf_range(1.5, 3.5))
		var col: Color = [RUST, AMBER.darkened(0.4), STEEL, DARK.lightened(0.2)][i % 4]
		p.y = s.y * 0.5
		k.cbox(Mats.paint(), p, s, col, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)))
		k.solid(p, s * 0.8)
	_sign(n, "LOCUST YARD", Vector3(0, 4, 36), AMBER)

func _station(k: MeshKit, n: Node3D) -> void:
	k.box(Mats.make("brick", Color(0.95, 0.85, 0.7), 0.0, 0.85), Vector3(0, 6, -24), Vector3(50, 12, 14), Mats.make("roof"), Vector2(6, 4), true)
	k.box(Mats.make("brick", Color(0.95, 0.85, 0.7)), Vector3(0, 17, -24), Vector3(10, 10, 10), null, Vector2(5, 5), false)
	k.prism(Mats.make("tile"), Vector3(0, 22, -24), 8.0, 0.0, 7.0, 4)
	_ball(k, Mats.flat(WHITE, 0.0, 0.7), Vector3(0, 18, -18.8), 2.6, Color.WHITE, 1.0, 20)
	k.cbox(Mats.vcol(), Vector3(0, 18.8, -16.1), Vector3(0.2, 1.8, 0.1), DARK)
	k.cbox(Mats.vcol(), Vector3(0.6, 18, -16.1), Vector3(1.4, 0.2, 0.1), DARK)
	# platform canopy
	_block(k, CONCRETE, Vector3(0, 0.45, -10), Vector3(72, 0.9, 8))
	for x in range(-32, 33, 8):
		k.tube(Mats.vcol(), Vector3(x, 0.9, -12), Vector3(x, 5.4, -12), 0.18, STEEL)
	_block(k, RUST, Vector3(0, 5.6, -10.5), Vector3(70, 0.3, 7), false)
	# track, sleepers and a standing locomotive
	for z in [-1.6, 1.6]:
		_block(k, STEEL, Vector3(0, 0.18, z), Vector3(76, 0.2, 0.22), false)
	for i in 50:
		k.cbox(Mats.vcol(), Vector3(-37 + i * 1.5, 0.08, 0), Vector3(0.5, 0.12, 4.4), Color(0.25, 0.17, 0.1))
	var loco := Color(0.09, 0.12, 0.13)
	var side_on := Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-6, 3.0, 0))
	k.loft(Mats.paint(), [[Vector3(0, 0, 0), 1.7, 1.7, loco], [Vector3(0, 13, 0), 1.7, 1.7, loco], [Vector3(0, 14, 0), 1.2, 1.2, GOLD]], 14, true, true, side_on)
	k.cbox(Mats.paint(), Vector3(-10, 3.2, 0), Vector3(6, 4.4, 3.6), loco)
	k.cbox(Mats.vcol(), Vector3(-2, 1.4, 0), Vector3(18, 0.6, 3.2), RED)
	k.tube(Mats.paint(), Vector3(5, 4.4, 0), Vector3(5, 6.6, 0), 0.55, DARK, 10)
	for x in [-10.0, -6.0, -2.0, 2.0, 6.0]:
		for z in [-1.7, 1.7]:
			k.tube(Mats.paint(), Vector3(x, 1.1, z - 0.15), Vector3(x, 1.1, z + 0.15), 1.05, DARK.lightened(0.1), 14)
	k.solid(Vector3(-3, 2.8, 0), Vector3(21, 5.0, 3.6))
	for i in 2:
		var x := 14.0 + i * 13.0
		k.cbox(Mats.paint(), Vector3(x, 2.9, 0), Vector3(11.5, 3.6, 3.2), [RUST, Color(0.16, 0.3, 0.24)][i])
		k.solid(Vector3(x, 2.5, 0), Vector3(11.5, 4.4, 3.2))
		for dx in [-4.0, 4.0]:
			for z in [-1.6, 1.6]:
				k.tube(Mats.paint(), Vector3(x + dx, 0.8, z - 0.1), Vector3(x + dx, 0.8, z + 0.1), 0.7, DARK, 12)
	_sign(n, "IRONHAVEN CENTRAL", Vector3(0, 9.5, -16.8), GOLD)

func _headframe(k: MeshKit, n: Node3D) -> void:
	for sx in [-7.0, 7.0]:
		for sz in [-6.0, 6.0]:
			k.tube(Mats.vcol(), Vector3(sx, 0, sz), Vector3(sx * 0.4, 28, sz * 0.4), 0.45, RUST)
			k.solid(Vector3(sx * 0.95, 2, sz * 0.95), Vector3(1.2, 4, 1.2))
		for y in [8.0, 17.0, 25.0]:
			var w: float = sx * (1.0 - y / 46.0)
			k.tube(Mats.vcol(), Vector3(w, y, -6.0 * (1.0 - y / 46.0)), Vector3(w, y, 6.0 * (1.0 - y / 46.0)), 0.25, RUST, 4)
			k.tube(Mats.vcol(), Vector3(-absf(w), y, w * 0.85), Vector3(absf(w), y, w * 0.85), 0.25, RUST, 4)
	_block(k, DARK, Vector3(0, 29, 0), Vector3(8, 1, 7), false)
	for x in [-1.6, 1.6]:
		var j := _spinner(n, Vector3(x, 33, 0), Vector3.RIGHT, 0.7)
		var c := MeshKit.new()
		_ring(c, Mats.vcol(), Vector3.ZERO, 3.4, 0.3, DARK.lightened(0.2), Basis(Vector3.BACK, PI * 0.5), 20)
		for i in 6:
			var a := TAU * i / 6.0
			c.tube(Mats.vcol(), Vector3.ZERO, Vector3(0, cos(a), sin(a)) * 3.3, 0.14, STEEL, 4)
		_finish(c, j)
		k.tube(Mats.vcol(), Vector3(x, 33, 3.4), Vector3(x, 1, 3.4), 0.06, DARK, 3)
		k.tube(Mats.vcol(), Vector3(x, 33, -3.4), Vector3(x, 4, -20), 0.06, DARK, 3)
	k.box(Mats.make("metal", Color(0.85, 0.55, 0.4), 0.0, 0.7), Vector3(0, 4, -25), Vector3(18, 8, 11), Mats.make("roof"), Vector2(6, 4), true)
	k.prism(Mats.flat(Color(0.45, 0.25, 0.14)), Vector3(22, 0, 14), 11.0, 0.0, 9.0, 9, true)

func _mantid_lab(k: MeshKit, n: Node3D) -> void:
	var shell := Color(0.42, 0.45, 0.4)
	k.loft(Mats.vcol(), [[Vector3(0, 0, -6), 24, 24, shell.darkened(0.2)], [Vector3(0, 3, -6), 24, 24, shell]], 8, true)
	k.solid(Vector3(0, 1.5, -6), Vector3(36, 3, 36))
	_ball(k, Mats.paint(), Vector3(0, 3, -6), 16.0, shell, 0.8, 8)
	# broken geodesic hex ring and antennae
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a) * 28.0, 0, -6 + sin(a) * 28.0)
		if i == 2:
			k.tube(Mats.vcol(), p, p + Vector3(7, 1.5, 3), 0.7, STEEL)
			continue
		k.tube(Mats.vcol(), p, p + Vector3(-cos(a) * 8.0, 17, -sin(a) * 8.0), 0.7, STEEL)
		k.solid(p + Vector3(0, 1.5, 0), Vector3(1.6, 3, 1.6))
		_ball(k, Mats.vglow(), p + Vector3(-cos(a) * 8.0, 17.8, -sin(a) * 8.0), 1.0, AMBER, 1.0, 8)
	for i in 5:
		var x := -12.0 + i * 6.0
		var p := Vector3(x, 0, 24)
		k.loft(Mats.paint(), [[p, 1.4, 1.4, DARK], [p + Vector3(0, 1, 0), 1.4, 1.4, STEEL]], 10)
		if i != 3:  # incubation tanks
			k.loft(Mats.vglow(), [[p + Vector3(0, 1, 0), 1.1, 1.1, Color(0.35, 0.8, 0.35)], [p + Vector3(0, 4.6, 0), 1.1, 1.1, Color(0.65, 1.0, 0.5)]], 10, false)
			_ball(k, Mats.vcol(), p + Vector3(0, 2.8, 1.0), 0.5, Color(0.1, 0.22, 0.1), 1.8, 8)
		k.loft(Mats.paint(), [[p + Vector3(0, 4.6, 0), 1.4, 1.4, STEEL], [p + Vector3(0, 5.4, 0), 0.8, 0.8, DARK]], 10)
		k.solid(p + Vector3(0, 2.6, 0), Vector3(2.4, 5.2, 2.4))

# ---- New Amenti ----

func _pyramid(k: MeshKit, n: Node3D) -> void:
	var stone := Mats.make("temple", Color(1.0, 0.92, 0.75))
	for i in 9:  # each course can be climbed
		var w := 46.0 - i * 4.8
		k.box(stone, Vector3(0, 1.1 + i * 2.2, -10), Vector3(w, 2.2, w), Mats.make("temple", Color(0.85, 0.78, 0.6)), Vector2(8, 2.2), true)
	k.prism(Mats.flat(GOLD, 0.35), Vector3(0, 19.8, -10), 3.4, 0.0, 4.5, 4)
	for i in 14:  # front stair
		_block(k, STONE.lightened(0.1), Vector3(0, 0.4 + i * 0.66, 16 - i * 1.15), Vector3(7, 0.8, 1.6), false)
	# recumbent sphinx
	var c := Vector3(25, 0, 22)
	_block(k, STONE, c + Vector3(0, 1.0, 0), Vector3(9, 2, 17))
	k.loft(Mats.vcol(), [[c + Vector3(0, 2, -3), 3.0, 6.0, STONE], [c + Vector3(0, 4.6, -3), 2.6, 4.5, STONE], [c + Vector3(0, 5.6, -2), 1.4, 2.5, STONE]], 10)
	for x in [-2.6, 2.6]:
		_block(k, STONE.darkened(0.08), c + Vector3(x, 2.6, 6), Vector3(2, 1.2, 8), false)
	k.loft(Mats.vcol(), [[c + Vector3(0, 4.4, 2.5), 1.6, 1.6, STONE], [c + Vector3(0, 6.6, 3), 1.5, 1.5, STONE]], 8, false)
	k.loft(Mats.vcol(), [[c + Vector3(0, 6.2, 2.6), 3.0, 1.2, GOLD.darkened(0.1)], [c + Vector3(0, 9.0, 3.0), 1.6, 1.5, GOLD], [c + Vector3(0, 9.6, 3.2), 0.6, 0.9, GOLD]], 8)
	k.cbox(Mats.vcol(), c + Vector3(0, 7.7, 4.45), Vector3(1.9, 2.3, 0.7), STONE.lightened(0.12))
	for x in [-0.45, 0.45]:
		k.cbox(Mats.vcol(), c + Vector3(x, 8.1, 4.82), Vector3(0.45, 0.2, 0.06), DARK)
	for x in [-24.0, -16.0]:
		k.prism(stone, Vector3(x, 0, 26), 1.2, 0.8, 13.0, 4, true)
		k.prism(Mats.flat(GOLD, 0.3), Vector3(x, 13, 26), 0.8, 0.0, 1.8, 4)

func _monad_tower(k: MeshKit, n: Node3D) -> void:
	_block(k, CONCRETE, Vector3(0, 1, 0), Vector3(36, 2, 36))
	var rings := []
	for i in 25:
		var t := i / 24.0
		var r := 13.0 - 7.0 * sin(t * PI * 0.75)
		rings.append([Vector3(0, 2 + t * 96.0, 0), r, r, Color(0.16, 0.34, 0.45) if i % 2 == 0 else Color(0.26, 0.5, 0.62)])
	k.loft(Mats.paint(), rings, 16)
	k.solid(Vector3(0, 14, 0), Vector3(20, 26, 20))
	for y in [26.0, 50.0, 74.0]:
		var t: float = (y - 2.0) / 96.0
		_ring(k, Mats.vglow(), Vector3(0, y, 0), 13.6 - 7.0 * sin(t * PI * 0.75), 0.25, CYAN)
	var j := _spinner(n, Vector3(0, 108, 0), Vector3.UP, 0.4)
	var c := MeshKit.new()
	_ring(c, Mats.vglow(), Vector3.ZERO, 9.0, 0.45, GOLD, Basis(Vector3.RIGHT, 0.45))
	_ball(c, Mats.vglow(), Vector3.ZERO, 2.6, GOLD)
	_finish(c, j)
	_sign(n, "MONAD TRUST", Vector3(0, 5, 18.2), CYAN)

func _serpent_works(k: MeshKit, n: Node3D) -> void:
	for p in [Vector3(-18, 0, -14), Vector3(2, 0, -20), Vector3(22, 0, -12)]:
		k.prism(Mats.make("metal", Color(0.95, 0.3, 0.26)), p, 8.0, 8.0, 12.0, 14, true)
		_ball(k, Mats.paint(), p + Vector3(0, 12, 0), 8.0, RED.darkened(0.2), 0.35)
	# the serpent coiled round the flare stack
	var base := Vector3(2, 0, 8)
	k.prism(Mats.flat(STEEL), base, 2.2, 1.6, 30.0, 10, true)
	var prev := base + Vector3(5, 0.8, 0)
	for i in range(1, 80):
		var t := i / 79.0
		var a := t * TAU * 3.5
		var r := lerpf(5.0, 2.7, t)
		var q := base + Vector3(cos(a) * r, 0.8 + t * 29.0, sin(a) * r)
		k.tube(Mats.paint(), prev, q, lerpf(0.5, 1.35, sin(minf(1.0, t * 1.15) * PI * 0.7)), RED if i % 4 < 2 else DARK, 8)
		prev = q
	k.loft(Mats.paint(), [[prev + Vector3(0, -0.5, 0), 0.8, 0.8, RED], [prev + Vector3(0, 1.4, 0.4), 2.4, 1.8, RED], [prev + Vector3(0, 3.4, 1.2), 1.0, 0.9, RED.darkened(0.3)]], 8)
	for x in [-1.3, 1.3]:
		_ball(k, Mats.vglow(), prev + Vector3(x, 2.0, 2.0), 0.55, AMBER, 1.0, 8)
	_smoke(n, base + Vector3(0, 36, 0), Color(0.5, 0.2, 0.15, 0.35))
	k.cbox(Mats.vglow(), base + Vector3(0, 30.6, 0), Vector3(1.6, 1.4, 1.6), Color(1.0, 0.45, 0.1))
	for z in [20.0, 24.0]:
		k.tube(Mats.vcol(), Vector3(-34, 2.2, z), Vector3(34, 2.2, z), 0.7, RUST, 8)
		k.solid(Vector3(0, 1.4, z), Vector3(68, 2.8, 1.4))
	for x in range(-30, 31, 15):
		_block(k, CONCRETE, Vector3(x, 0.8, 22), Vector3(1, 1.6, 6), false)
	_sign(n, "REDWATER FREIGHT", Vector3(0, 6, 30), Color(1.0, 0.5, 0.45))

func _cranes(k: MeshKit, n: Node3D) -> void:
	for x in [-20.0, 18.0]:
		for dx in [-7.0, 7.0]:
			for dz in [-10.0, 10.0]:
				k.tube(Mats.vcol(), Vector3(x + dx, 0, dz), Vector3(x + dx * 0.8, 30, dz * 0.6), 0.8, AMBER.darkened(0.15))
				k.solid(Vector3(x + dx, 3, dz), Vector3(1.8, 6, 1.8))
		_block(k, AMBER.darkened(0.3), Vector3(x, 31, 0), Vector3(14, 2.4, 14), false)
		k.tube(Mats.vcol(), Vector3(x, 33, -16), Vector3(x, 33, 110), 0.9, AMBER.darkened(0.15))
		k.tube(Mats.vcol(), Vector3(x, 46, 4), Vector3(x, 33, 90), 0.15, DARK, 4)
		k.tube(Mats.vcol(), Vector3(x, 33, 4), Vector3(x, 46, 4), 0.5, AMBER.darkened(0.15))
		k.tube(Mats.vcol(), Vector3(x, 33, 62), Vector3(x, 16, 62), 0.1, DARK, 4)
		k.cbox(Mats.paint(), Vector3(x, 14.6, 62), Vector3(9, 2.8, 2.8), RED)
	# freighter moored off the quay (about 250 m south of the block's north edge)
	var z := 250.0
	var sea := MapData.WATER_Y - n.position.y
	var hull := Color(0.12, 0.14, 0.2)
	var sec := []
	for s in [[-48.0, 1.0, 9.0], [-36.0, 9.0, 8.0], [30.0, 10.0, 8.0], [44.0, 8.0, 9.0]]:
		sec.append(VehicleMesh._section(0, sea - 1.0, sea + s[2], s[1], s[1] * 1.05))
		for i in sec[-1].size():
			var v: Vector3 = sec[-1][i]
			sec[-1][i] = Vector3(s[0], v.y, z + v.x)
	for i in sec.size() - 1:
		for j in sec[i].size():
			var jj: int = (j + 1) % sec[i].size()
			k.cquad(Mats.paint(), sec[i][j], sec[i + 1][j], sec[i + 1][jj], sec[i][jj], hull)
			k.cquad(Mats.paint(), sec[i][jj], sec[i + 1][jj], sec[i + 1][j], sec[i][j], hull)
	k.cbox(Mats.paint(), Vector3(34, sea + 14, z), Vector3(10, 12, 14), WHITE)
	k.tube(Mats.paint(), Vector3(36, sea + 20, z), Vector3(36, sea + 27, z), 1.8, RED, 10)
	var cols := [RED, Color(0.14, 0.4, 0.55), AMBER.darkened(0.2), Color(0.25, 0.45, 0.25)]
	for i in 10:
		for h in 1 + (i * 7) % 3:
			k.cbox(Mats.paint(), Vector3(-30 + (i % 5) * 12.0, sea + 9.6 + h * 2.7, z - 4.0 + (i / 5) * 8.0), Vector3(11, 2.6, 6), cols[(i + h) % 4])

func _lighthouse(k: MeshKit, n: Node3D) -> void:
	k.loft(Mats.vcol(), [[Vector3(0, 0, 0), 11, 11, STONE.darkened(0.3)], [Vector3(0, 2, 0), 9, 9, STONE.darkened(0.15)]], 10)
	for i in 6:
		var y0 := 2.0 + i * 5.0
		var r0 := 5.4 - i * 0.45
		k.loft(Mats.vcol(), [[Vector3(0, y0, 0), r0, r0, RED if i % 2 == 0 else WHITE], [Vector3(0, y0 + 5.0, 0), r0 - 0.45, r0 - 0.45, RED if i % 2 == 0 else WHITE]], 14, false)
	k.solid(Vector3(0, 8, 0), Vector3(8.5, 16, 8.5))
	k.loft(Mats.vcol(), [[Vector3(0, 32, 0), 4.2, 4.2, DARK], [Vector3(0, 33, 0), 4.2, 4.2, DARK]], 14)
	_ring(k, Mats.vcol(), Vector3(0, 34.2, 0), 4.0, 0.1, DARK, Basis(), 16)
	k.loft(Mats.vglow(), [[Vector3(0, 33, 0), 2.0, 2.0, Color(1.0, 0.95, 0.7)], [Vector3(0, 36.4, 0), 2.0, 2.0, Color(1.0, 0.95, 0.7)]], 10, false)
	k.prism(Mats.flat(RED), Vector3(0, 36.4, 0), 3.0, 0.0, 3.0, 12)
	var j := _spinner(n, Vector3(0, 34.7, 0), Vector3.UP, 0.9)
	var c := MeshKit.new()
	for side in [-1.0, 1.0]:
		c.card(Mats.light_pool(), Vector3(-6, 0, 0), Vector3(6, 0, 0), Vector3(6, -6, side * 70.0), Vector3(-6, -6, side * 70.0))
	var beam := c.attach(j, false)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ferris(k: MeshKit, n: Node3D) -> void:
	_block(k, Color(0.5, 0.34, 0.2), Vector3(0, 0.25, 0), Vector3(60, 0.5, 40))
	var hub := Vector3(0, 27, 0)
	for z in [-4.0, 4.0]:
		for x in [-14.0, 14.0]:
			k.tube(Mats.vcol(), Vector3(x, 0.5, z), hub + Vector3(0, 0, z * 0.6), 0.7, WHITE)
			k.solid(Vector3(x * 0.95, 2, z), Vector3(1.6, 3, 1.6))
	k.tube(Mats.vcol(), hub + Vector3(0, 0, -3), hub + Vector3(0, 0, 3), 1.3, RED, 12)
	_wheel = Node3D.new()
	_wheel.position = hub
	n.add_child(_wheel)
	var c := MeshKit.new()
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	for z in [-1.8, 1.8]:
		_ring(c, Mats.vcol(), Vector3(0, 0, z), 22.0, 0.3, WHITE, flat, 36)
		_ring(c, Mats.vglow(), Vector3(0, 0, z), 20.5, 0.12, MAGENTA if z > 0 else CYAN, flat, 36)
		for i in 12:
			var a := TAU * i / 12.0
			c.tube(Mats.vcol(), Vector3(0, 0, z), Vector3(cos(a) * 22.0, sin(a) * 22.0, z), 0.15, STEEL, 4)
	_finish(c, _wheel)
	var cols := [RED, AMBER, CYAN.darkened(0.2), Color(0.2, 0.55, 0.3)]
	for i in 12:
		var a := TAU * i / 12.0
		var g := Node3D.new()
		g.position = Vector3(cos(a) * 22.0, sin(a) * 22.0, 0)
		_wheel.add_child(g)
		var q := MeshKit.new()
		q.tube(Mats.vcol(), Vector3(0, 0, -1.8), Vector3(0, 0, 1.8), 0.14, STEEL, 4)
		q.cbox(Mats.paint(), Vector3(0, -2.3, 0), Vector3(3.0, 1.5, 2.6), cols[i % 4])
		q.tube(Mats.vcol(), Vector3(0, 0, 0), Vector3(0, -1.0, 0), 0.1, STEEL, 4)
		q.prism(Mats.flat(cols[i % 4]), Vector3(0, -1.2, 0), 1.9, 0.0, 0.9, 6)
		_finish(q, g)
		_cars.append(g)
	for i in 4:  # boardwalk stalls
		var p := Vector3(-24 + i * 16.0, 0.5, 14)
		_block(k, cols[i], p + Vector3(0, 1.2, 0), Vector3(5, 2.4, 3))
		for s in 5:
			k.cbox(Mats.vcol(), p + Vector3(-2.0 + s, 3.3, 0.6), Vector3(1.0, 0.2, 4.2), WHITE if s % 2 == 0 else cols[i], Basis(Vector3.RIGHT, 0.22))
	_sign(n, "SUN COAST WHEEL", Vector3(0, 3.6, 20), Color(1.0, 0.85, 0.4))

func _rocket(k: MeshKit, n: Node3D) -> void:
	k.prism(Mats.make("concrete"), Vector3.ZERO, 22.0, 20.0, 2.0, 12, true)
	var body := [[6.0, 3.4, WHITE], [22.0, 4.2, WHITE], [30.0, 4.2, RED], [33.0, 4.0, WHITE], [44.0, 3.0, WHITE], [52.0, 1.2, RED], [55.0, 0.05, RED]]
	var rings := []
	for r in body:
		rings.append([Vector3(0, r[0], 0), r[1], r[1], r[2]])
	k.loft(Mats.paint(), rings, 18, false, true)
	k.solid(Vector3(0, 24, 0), Vector3(7, 44, 7))
	for i in 4:  # 1950s swept fins
		var a := TAU * i / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		var q := [d * 3.3 + Vector3(0, 8, 0), d * 10.5 + Vector3(0, 2.0, 0), d * 9.0 + Vector3(0, 10, 0), d * 3.9 + Vector3(0, 19, 0)]
		k.cquad(Mats.paint(), q[0], q[1], q[2], q[3], RED)
		k.cquad(Mats.paint(), q[3], q[2], q[1], q[0], RED)
	for y in [38.0, 26.0]:
		for i in 8:
			var a := TAU * i / 8.0
			var r := 3.7 if y > 30.0 else 4.3
			_ball(k, Mats.vglow(), Vector3(cos(a) * r, y, sin(a) * r), 0.55, CYAN, 1.0, 8)
	# gantry
	for x in [8.0, 13.0]:
		for z in [-2.5, 2.5]:
			k.tube(Mats.vcol(), Vector3(x, 2, z), Vector3(x, 48, z), 0.35, RUST, 5)
	for y in range(8, 49, 8):
		_block(k, RUST, Vector3(10.5, y, 0), Vector3(5.6, 0.4, 5.6), false)
		k.tube(Mats.vcol(), Vector3(8, y - 8, 2.5), Vector3(13, y, 2.5), 0.15, RUST, 4)
	_block(k, STEEL, Vector3(6, 40, 0), Vector3(5, 0.5, 1.4), false)
	k.solid(Vector3(10.5, 6, 0), Vector3(6, 8, 6))
	_smoke(n, Vector3(-4, 3, 4), Color(0.85, 0.85, 0.9, 0.3))
	k.prism(Mats.make("concrete"), Vector3(-30, 0, -24), 2.4, 2.0, 22.0, 8, true)
	k.prism(Mats.make("glass", Color.WHITE, 0.0, 0.9), Vector3(-30, 22, -24), 3.6, 4.6, 4.0, 8)
	k.prism(Mats.flat(DARK), Vector3(-30, 26, -24), 5.0, 0.0, 1.6, 8)

func _grove_court(k: MeshKit, n: Node3D) -> void:
	_block(k, Color(0.55, 0.26, 0.18), Vector3(0, 0.1, 0), Vector3(36, 0.2, 24), true)
	for l in [[0.0, -11.4, 34.0, 0.18], [0.0, 11.4, 34.0, 0.18], [-17.0, 0.0, 0.18, 23.0], [17.0, 0.0, 0.18, 23.0], [0.0, 0.0, 0.18, 23.0]]:
		k.cbox(Mats.vcol(), Vector3(l[0], 0.22, l[1]), Vector3(l[2], 0.03, l[3]), WHITE)
	_ring(k, Mats.vcol(), Vector3(0, 0.22, 0), 3.6, 0.07, WHITE, Basis(), 20)
	for side in [-1.0, 1.0]:
		var x: float = side * 17.6
		k.tube(Mats.vcol(), Vector3(x, 0, 0), Vector3(x, 4.1, 0), 0.16, STEEL)
		k.solid(Vector3(x, 2, 0), Vector3(0.4, 4, 0.4))
		k.cbox(Mats.vcol(), Vector3(x - side * 0.4, 3.9, 0), Vector3(0.12, 1.3, 2.0), WHITE)
		_ring(k, Mats.vcol(), Vector3(x - side * 1.0, 3.45, 0), 0.45, 0.05, AMBER, Basis(), 12)
	# fence and the Brotherhood mural
	for i in 29:
		var x := -28.0 + i * 2.0
		k.tube(Mats.vcol(), Vector3(x, 0, 19), Vector3(x, 3.4, 19), 0.07, STEEL, 4)
	for y in [1.2, 2.3, 3.4]:
		k.tube(Mats.vcol(), Vector3(-28, y, 19), Vector3(28, y, 19), 0.04, STEEL, 3)
	k.box(Mats.flat(STONE), Vector3(0, 3.5, -20), Vector3(40, 7, 1.2), null, Vector2(6, 4), true)
	k.quad(Mats.make("relief"), Vector3(-3.4, 0.2, -19.37), Vector3(3.4, 0.2, -19.37), Vector3(3.4, 6.8, -19.37), Vector3(-3.4, 6.8, -19.37))
	for i in 14:
		var x := -18.6 + i * 1.05 if i < 7 else 6.0 + (i - 7) * 2.0
		k.cbox(Mats.vcol(), Vector3(x, 1.6 + (i % 3) * 0.9, -19.36), Vector3(0.8, 1.6, 0.05), [Color(0.12, 0.6, 0.33), GOLD, WHITE][i % 3])
	_sign(n, "GROVE COURT", Vector3(0, 8.0, -20), Color(0.5, 1.0, 0.65))
	for x in [-30.0, 30.0]:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(x) + 100
		Chunk.tree(k, Vector3(x, 0, -14), true, rng)
		Chunk.tree(k, Vector3(x, 0, 14), true, rng)

func _lotus_fountain(k: MeshKit, n: Node3D) -> void:
	_block(k, Color(0.46, 0.42, 0.38), Vector3(0, 0.08, 0), Vector3(52, 0.16, 52))
	for t in [[14.0, 0.0, 1.0], [6.0, 1.0, 3.2]]:
		_ring(k, Mats.vcol(), Vector3(0, t[2], 0), t[0], 0.55, STONE, Basis(), 24)
		k.loft(Mats.paint(), [[Vector3(0, t[1], 0), t[0] * 0.6, t[0] * 0.6, STONE.darkened(0.2)], [Vector3(0, t[2] - 0.25, 0), t[0], t[0], Color(0.1, 0.4, 0.55)]], 24, true)
	k.solid(Vector3(0, 0.6, 0), Vector3(20, 1.2, 20))
	for i in 14:  # lotus petals
		var a := TAU * i / 14.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-sin(a), 0, cos(a)) * 1.1
		var root := Vector3(0, 3.6, 0) + d * 0.6
		var tip := Vector3(0, 6.6 if i % 2 == 0 else 5.2, 0) + d * (3.6 if i % 2 == 0 else 4.6)
		var mid := (root + tip) * 0.5 - Vector3(0, 0.7, 0)
		for f in [[root, mid + s, tip, mid - s], [root, mid - s, tip, mid + s]]:
			k.cquad(Mats.paint(), f[0], f[1], f[2], f[3], Color(0.95, 0.55, 0.72) if i % 2 == 0 else WHITE)
	_ball(k, Mats.vglow(), Vector3(0, 5.0, 0), 1.0, GOLD, 1.0, 10)
	for i in 7:
		if i == 4:
			continue  # one jet is always broken
		var a := TAU * i / 7.0
		var p := Vector3(cos(a) * 10.5, 1.0, sin(a) * 10.5)
		var prev := p
		for j in range(1, 7):
			var t := j / 6.0
			var q := p.lerp(Vector3(cos(a) * 7.0, 1.0, sin(a) * 7.0), t) + Vector3(0, sin(t * PI) * 4.0, 0)
			k.tube(Mats.flat(Color(0.7, 0.9, 1.0), 0.45), prev, q, 0.09, Color.WHITE, 4)
			prev = q
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var p := Vector3(cos(a) * 26.0, 0, sin(a) * 26.0)
		k.prism(Mats.make("temple"), p, 0.9, 0.7, 5.0, 8, true)
		_ball(k, Mats.vglow(), p + Vector3(0, 5.8, 0), 0.8, AMBER, 1.0, 10)

# ---- countryside ----

func _last_water(k: MeshKit, n: Node3D) -> void:
	_block(k, CONCRETE, Vector3(0, 0.06, 0), Vector3(40, 0.12, 30))
	k.box(Mats.make("stucco", Color(0.85, 0.95, 0.9), 0.0, 0.9), Vector3(0, 2.4, -11), Vector3(16, 4.8, 8), Mats.make("roof"), Vector2(5, 4.8), true)
	for x in [-9.0, 9.0]:
		k.tube(Mats.vcol(), Vector3(x, 0, 4), Vector3(x, 4.8, 4), 0.25, WHITE)
		k.solid(Vector3(x, 2, 4), Vector3(0.6, 4, 0.6))
	_block(k, WHITE, Vector3(0, 5.1, 4), Vector3(22, 0.6, 10), false)
	k.cbox(Mats.vglow(), Vector3(0, 5.1, 9.05), Vector3(22, 0.35, 0.1), RED)
	for x in [-4.0, 4.0]:
		k.cbox(Mats.paint(), Vector3(x, 1.0, 4), Vector3(0.8, 2.0, 0.6), RED)
		k.cbox(Mats.vglow(), Vector3(x, 1.6, 4.32), Vector3(0.55, 0.45, 0.05), WHITE)
		_ball(k, Mats.vglow(), Vector3(x, 2.35, 4), 0.35, AMBER, 1.0, 8)
		k.solid(Vector3(x, 1, 4), Vector3(0.8, 2, 0.6))
	k.tube(Mats.vcol(), Vector3(17, 0, 10), Vector3(17, 14, 10), 0.3, STEEL)
	k.cbox(Mats.paint(), Vector3(17, 15.5, 10), Vector3(7, 3.4, 0.6), Color(0.1, 0.3, 0.55))
	_sign(n, "LAST WATER", Vector3(17, 15.5, 10.4), Color(1.0, 0.9, 0.6), 90)
	k.prism(Mats.flat(RUST), Vector3(-16, 0, -8), 0.3, 0.3, 6.0, 4)
	k.prism(Mats.make("metal", Color(0.7, 0.85, 0.9)), Vector3(-16, 6, -8), 3.0, 3.0, 4.0, 10)

func _wreck(k: MeshKit, n: Node3D) -> void:
	var hull := Color(0.24, 0.19, 0.2)
	var m := Mats.paint()
	var tilted := Transform3D(Basis(Vector3.BACK, -1.25) * Basis(Vector3.RIGHT, 0.12), Vector3(-24, 1.0, 0))
	k.loft(m, [[Vector3(0, 0, 0), 2, 2, hull.darkened(0.3)], [Vector3(0, 10, 0), 8, 7, hull], [Vector3(0, 30, 0), 10, 8, hull], [Vector3(0, 44, 0), 5, 5, RED.darkened(0.45)], [Vector3(0, 54, 0), 0.2, 0.2, RED.darkened(0.3)]], 9, false, true, tilted)
	k.solid(Vector3(0, 4, 0), Vector3(34, 9, 12))
	for i in 9:  # exposed ribs
		var x := -28.0 - i * 3.4
		var r := 8.0 - i * 0.55
		var prev := Vector3(x, -0.5, -r)
		for j in range(1, 9):
			var a := PI * j / 8.0
			var q := Vector3(x, sin(a) * r, -cos(a) * r)
			if i % 3 != 1 or j < 5:
				k.tube(m, prev, q, 0.35, hull.lightened(0.15), 5)
			prev = q
	for side in [-1.0, 1.0]:
		var a := Vector3(4, 6, side * 7)
		var b := Vector3(22, 14, side * 24)
		var c := Vector3(18, 5, side * 9)
		k.cquad(m, a, b, c, c, hull)
		k.cquad(m, c, c, b, a, hull)
	for i in 6:
		_ball(k, Mats.vglow(), Vector3(-6.0 + i * 4.0, 7.6 - absf(i - 2.5) * 0.4, 7.4), 0.55, AMBER if i != 3 else DARK, 1.0, 8)

func _dishes(k: MeshKit, n: Node3D) -> void:
	for i in 9:
		var p := Vector3(-30 + (i % 3) * 30.0, 0, -30 + (i / 3) * 30.0)
		k.prism(Mats.flat(CONCRETE), p, 2.4, 1.4, 5.0, 8, true)
		var tilt := Basis(Vector3.RIGHT, 0.75)
		var at := p + Vector3(0, 8.2, 0)
		var prev_r := 0.4
		var prev_y := 0.0
		for ring in [[3.2, 0.5], [5.6, 1.5], [7.4, 2.8]]:
			for s in 18:
				var a0 := TAU * s / 18.0
				var a1 := TAU * (s + 1) / 18.0
				var v := func(r: float, y: float, a: float) -> Vector3: return at + tilt * Vector3(cos(a) * r, y, sin(a) * r)
				var q := [v.call(prev_r, prev_y, a0), v.call(ring[0], ring[1], a0), v.call(ring[0], ring[1], a1), v.call(prev_r, prev_y, a1)]
				k.cquad(Mats.paint(), q[0], q[1], q[2], q[3], WHITE.darkened(0.25))
				k.cquad(Mats.paint(), q[3], q[2], q[1], q[0], WHITE)
			prev_r = ring[0]
			prev_y = ring[1]
		k.tube(Mats.vcol(), p + Vector3(0, 5, 0), at, 0.5, STEEL)
		k.tube(Mats.vcol(), at, at + tilt * Vector3(0, 6.5, 0), 0.14, DARK, 4)
		k.cbox(Mats.vglow(), at + tilt * Vector3(0, 6.6, 0), Vector3(0.6, 0.6, 0.6), RED)

func _farm(k: MeshKit, n: Node3D) -> void:
	k.box(Mats.flat(RED), Vector3(-18, 4, -8), Vector3(16, 8, 22), null, Vector2(6, 4), true)
	k.roof(Mats.flat(DARK.lightened(0.15)), Vector3(-18, 8.02, -8), 16, 22, 5.0)
	k.cbox(Mats.vcol(), Vector3(-18, 2.8, 3.1), Vector3(6, 5.6, 0.2), WHITE)
	k.cbox(Mats.vcol(), Vector3(-18, 2.8, 3.22), Vector3(5.4, 5.0, 0.1), RED.darkened(0.3))
	k.prism(Mats.make("metal"), Vector3(-2, 0, -14), 4.0, 4.0, 14.0, 12, true)
	_ball(k, Mats.paint(), Vector3(-2, 14, -14), 4.0, STEEL.lightened(0.2), 0.6)
	k.box(Mats.make("stucco", Color(1.0, 0.95, 0.8), 0.0, 0.9), Vector3(20, 2.5, -14), Vector3(11, 5, 9), Mats.make("roof"), Vector2(5, 5), true)
	k.roof(Mats.make("tile"), Vector3(20, 5.02, -14), 11, 9, 2.6)
	var tower := Vector3(16, 0, 14)
	for x in [-2.0, 2.0]:
		for z in [-2.0, 2.0]:
			k.tube(Mats.vcol(), tower + Vector3(x, 0, z), tower + Vector3(x * 0.2, 14, z * 0.2), 0.18, STEEL, 5)
	k.solid(tower + Vector3(0, 3, 0), Vector3(3, 6, 3))
	var j := _spinner(n, tower + Vector3(0, 14.4, 0.8), Vector3.BACK, 1.6)
	var c := MeshKit.new()
	for i in 12:
		var b := Basis(Vector3.BACK, TAU * i / 12.0)
		c.cbox(Mats.vcol(), b * Vector3(0, 2.3, 0), Vector3(0.75, 3.0, 0.08), WHITE, b * Basis(Vector3.UP, 0.35))
	_ring(c, Mats.vcol(), Vector3.ZERO, 3.8, 0.08, STEEL, Basis(Vector3.RIGHT, PI * 0.5), 18)
	_finish(c, j)
	for i in 5:
		var z := 8.0 + i * 5.0
		for x in range(-30, 5, 3):
			k.cbox(Mats.vcol(), Vector3(x, 0.5, z), Vector3(2.0, 1.0, 1.0), Color(0.75, 0.62, 0.25))
	for i in 4:
		_ball(k, Mats.vcol(), Vector3(27, 1.1, 2.0 + i * 3.2), 1.3, Color(0.8, 0.66, 0.3), 0.85, 10)

func _seven_stones(k: MeshKit, n: Node3D) -> void:
	var stone := Mats.make("rock", Color(0.85, 0.9, 0.88))
	for i in 7:
		var a := TAU * i / 8.0  # eight places, seven stones
		var p := Vector3(cos(a) * 17.0, -0.5, sin(a) * 17.0)
		var lean := Vector3(-cos(a) * 3.0, 11.0, -sin(a) * 3.0)
		var st := Basis(Vector3.UP, -a)
		var w := st * Vector3(0.9, 0, 0)
		var d := st * Vector3(0, 0, 1.9)
		var lo := [p - w * 1.4 - d, p + w * 1.4 - d, p + w * 1.4 + d, p - w * 1.4 + d]
		var hi := [p + lean - w * 0.7 - d * 0.6, p + lean + w * 0.7 - d * 0.6, p + lean + w * 0.7 + d * 0.6, p + lean - w * 0.7 + d * 0.6]
		for s in 4:
			var t := (s + 1) % 4
			k.quad(stone, lo[t], lo[s], hi[s], hi[t], Vector2(1, 3))
		k.quad(stone, hi[3], hi[2], hi[1], hi[0])
		k.solid(p + lean * 0.3, Vector3(3, 6, 3))
		k.cbox(Mats.vglow(), p + lean * 0.55 - Vector3(cos(a), 0, sin(a)) * 1.15, Vector3(0.6, 0.9, 0.6), Color(0.3, 0.95, 0.55), st)
	k.loft(Mats.vcol(), [[Vector3(0, 0, 0), 5, 5, STONE.darkened(0.3)], [Vector3(0, 0.8, 0), 4.4, 4.4, STONE]], 8)
	_ball(k, Mats.vglow(), Vector3(0, 3.0, 0), 0.9, GOLD, 1.0, 10)

func _lake_shrine(k: MeshKit, n: Node3D) -> void:
	_block(k, STONE.darkened(0.1), Vector3(0, 0.4, 0), Vector3(20, 0.8, 16))
	for x in [-7.0, 7.0]:
		for z in [-5.0, 5.0]:
			k.prism(Mats.make("temple"), Vector3(x, 0.8, z), 0.9, 0.7, 6.0, 8, true)
	_block(k, STONE, Vector3(0, 7.2, 0), Vector3(17, 0.8, 13), false)
	k.prism(Mats.flat(GOLD, 0.2), Vector3(0, 7.6, 0), 8.0, 0.0, 5.0, 4)
	_block(k, Color(0.1, 0.18, 0.5), Vector3(0, 1.4, 0), Vector3(3, 1.2, 2))
	k.cbox(Mats.vglow(), Vector3(0, 2.4, 0), Vector3(0.5, 0.8, 0.5), AMBER)
	_block(k, Color(0.4, 0.28, 0.16), Vector3(-42, 0.0, 0), Vector3(66, 0.4, 4))
	for i in 12:  # floating lamps
		var p := Vector3(-52 - (i % 4) * 9.0, MapData.WATER_Y - n.position.y + 0.25, -18.0 + i * 3.4)
		k.cbox(Mats.vcol(), p, Vector3(0.9, 0.2, 0.9), Color(0.2, 0.45, 0.25))
		k.cbox(Mats.vglow(), p + Vector3(0, 0.35, 0), Vector3(0.3, 0.45, 0.3), AMBER)
