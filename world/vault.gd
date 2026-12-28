class_name Vault
extends Node3D
## The Martian cistern under Redwater. It is modelled far from the streets and high up,
## and reached through a hatch with a fade, so no terrain has to be dug.

const ORIGIN := Vector3(-4600, 300, 4600)
const HALF := 30.0
const ENTRY := Vector3(0, 0.2, 21.5)
const VALVES := [Vector3(-22, 0.2, -6), Vector3(22, 0.2, -6), Vector3(0, 0.2, -25)]
const CELL := Vector3(14, 0.2, -20)
const PILLARS_X := [-18.0, -6.0, 6.0, 18.0]
const PILLARS_Z := [-12.0, 6.0]
const HATCH := Vector3(1008, 0.3, 2762)   # the way down, above ground in Redwater
const FLOOD := 1.5

var gate: Node3D
var gate_shape: CollisionShape3D
var water: MeshInstance3D
var gate_open := false

var wheels: Array[Node3D] = []

static func at(local: Vector3) -> Vector3:
	return ORIGIN + local

## True inside any of the interiors. They share a column far to the west; flying high elsewhere
## must not count, since saucers climb to 500 m.
static func contains(p: Vector3) -> bool:
	return p.y > ORIGIN.y - 30.0 and p.y < ORIGIN.y + 30.0 and absf(p.x - ORIGIN.x) < 80.0 \
		and (absf(p.z - ORIGIN.z) < 80.0 or absf(p.z) < 80.0 or absf(p.z + 4600.0) < 80.0 or absf(p.z - 2300.0) < 80.0 or absf(p.z + 2300.0) < 80.0)

func _ready() -> void:
	position = ORIGIN
	var k := MeshKit.new()
	var floor_mat := Mats.flat(Color(0.28, 0.14, 0.2))
	var wall := Mats.make("metal", Color(0.95, 0.42, 0.34))
	k.box(floor_mat, Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), null, Vector2(8, 8), true)
	k.box(wall, Vector3(0, 10.5, 0), Vector3(HALF * 2 + 2, 1, HALF * 2 + 2), null, Vector2(8, 8), true)
	# the boxes have no undersides, so the ceiling needs a face of its own
	var h := HALF + 0.5
	k.quad(floor_mat, Vector3(-h, 9.98, -h), Vector3(h, 9.98, -h), Vector3(h, 9.98, h), Vector3(-h, 9.98, h),
		Vector2(8, 8), Color(0.55, 0.5, 0.62), Color(0.55, 0.5, 0.62), true)
	for side in [-1.0, 1.0]:
		k.box(wall, Vector3(side * (HALF + 0.5), 5, 0), Vector3(1, 11, HALF * 2), null, Vector2(8, 5), true)
		k.box(wall, Vector3(0, 5, side * (HALF + 0.5)), Vector3(HALF * 2, 11, 1), null, Vector2(8, 5), true)
	var lit := Mats.vglow()
	var cyan := Color(0.2, 0.9, 1.0)
	# the open current: channels of moving colour across the floor
	for x in [-11.0, 11.0]:
		k.cbox(lit, Vector3(x, 0.03, 0), Vector3(1.6, 0.04, HALF * 1.8), cyan)
	for i in 9:
		k.cbox(lit, Vector3(0, 0.035, -24 + i * 6.0), Vector3(22.0, 0.03, 0.35), cyan.darkened(0.35))
	# pillars to take cover behind
	for x in PILLARS_X:
		for z in PILLARS_Z:
			var col: Color = Walls.ACCENTS[int(absf(x + z)) % Walls.ACCENTS.size()]
			k.box(Mats.flat(col), Vector3(x, 3.0, z), Vector3(2.2, 6.0, 2.2), null, Vector2(6, 4), true, PI * 0.25)
			k.cbox(lit, Vector3(x, 6.4, z), Vector3(1.0, 0.5, 1.0), cyan, Basis(Vector3.UP, PI * 0.25))
	# reservoir tanks and great rings on the far wall
	for x in [-22.0, -8.0, 8.0, 22.0]:
		k.prism(Mats.flat(Color(0.12, 0.3, 0.36)), Vector3(x, 0, -27), 2.6, 2.6, 7.0, 10, true)
		k.prism(lit, Vector3(x, 7.0, -27), 2.4, 0.2, 1.6, 10)
	for r in [4.0, 6.0, 8.0]:
		for i in 28:
			var a := TAU * i / 28.0
			var b := TAU * (i + 1) / 28.0
			k.tube(lit, Vector3(cos(a) * r, 5.5 + sin(a) * r * 0.55, -29.3), Vector3(cos(b) * r, 5.5 + sin(b) * r * 0.55, -29.3), 0.16, Color(0.96, 0.72, 0.12) if r != 6.0 else cyan, 5)
	# the hatch ladder
	for x in [-0.6, 0.6]:
		k.tube(lit, Vector3(x, 0, 28.6), Vector3(x, 10, 28.6), 0.09, Color(0.93, 0.9, 0.8))
	for i in 12:
		k.tube(lit, Vector3(-0.6, 0.6 + i * 0.8, 28.6), Vector3(0.6, 0.6 + i * 0.8, 28.6), 0.06, Color(0.93, 0.9, 0.8))
	# the cell: bars on three sides, the fourth is a gate that lifts
	var bar := Color(0.93, 0.9, 0.8)
	for i in 9:
		var t := -3.0 + i * 0.75
		k.tube(lit, Vector3(CELL.x + t, 0, CELL.z - 3), Vector3(CELL.x + t, 4, CELL.z - 3), 0.07, bar)
		for side in [-3.0, 3.0]:
			k.tube(lit, Vector3(CELL.x + side, 0, CELL.z + t), Vector3(CELL.x + side, 4, CELL.z + t), 0.07, bar)
	for side in [-3.0, 3.0]:
		k.tube(lit, Vector3(CELL.x + side, 4, CELL.z - 3), Vector3(CELL.x + side, 4, CELL.z + 3), 0.12, bar)
	_solid(self, Vector3(CELL.x, 2, CELL.z - 3), Vector3(6, 4, 0.2))
	for side in [-3.0, 3.0]:
		_solid(self, Vector3(CELL.x + side, 2, CELL.z), Vector3(0.2, 4, 6))
	gate = Node3D.new()
	gate.position = Vector3(CELL.x, 0, CELL.z + 3)
	add_child(gate)
	var gk := MeshKit.new()
	for i in 9:
		var t := -3.0 + i * 0.75
		gk.tube(Mats.vglow(), Vector3(t, 0, 0), Vector3(t, 4, 0), 0.07, Color(0.86, 0.23, 0.16))
	for y in [1.3, 4.0]:
		gk.tube(Mats.vglow(), Vector3(-3, y, 0), Vector3(3, y, 0), 0.1, Color(0.96, 0.72, 0.12))
	gk.attach(gate, false)
	gate_shape = _solid(gate, Vector3(0, 2, 0), Vector3(6, 4, 0.2))
	water = MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(HALF * 2, HALF * 2)
	var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.albedo_color = Color(0.1, 0.75, 0.95, 0.5)
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material = wet
	water.mesh = sheet
	water.visible = false
	add_child(water)
	var mi := k.attach(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in VALVES:
		var w := Node3D.new()
		w.position = p + Vector3(0, 1.3, 0)
		add_child(w)
		wheels.append(w)
		var c := MeshKit.new()
		for i in 12:
			var a := TAU * i / 12.0
			var b := TAU * (i + 1) / 12.0
			c.tube(Mats.vglow(), Vector3(cos(a), sin(a), 0) * 0.7, Vector3(cos(b), sin(b), 0) * 0.7, 0.1, Color(0.86, 0.23, 0.16), 5)
		for i in 3:
			var a := PI * i / 3.0
			c.tube(Mats.vglow(), Vector3(cos(a), sin(a), 0) * 0.7, -Vector3(cos(a), sin(a), 0) * 0.7, 0.06, Color(0.93, 0.9, 0.8), 4)
		c.attach(w, false)

static func _solid(parent: Node3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return shape

func set_gate(open: bool) -> void:
	gate_open = open
	gate_shape.set_deferred("disabled", open)
	create_tween().tween_property(gate, "position:y", 4.2 if open else 0.0, 0.8 if open else 0.05)

## 0 is dry, 1 is the depth at which the clock runs out.
func set_water(f: float) -> void:
	water.visible = f > 0.01
	water.position.y = clampf(f, 0.0, 1.0) * FLOOD

func drain() -> void:
	var t := create_tween()
	t.tween_property(water, "position:y", 0.02, 2.0)
	t.tween_callback(water.hide)

func turn(i: int) -> void:
	var t := create_tween()
	t.tween_property(wheels[i], "rotation:z", wheels[i].rotation.z + TAU * 1.5, 1.0)
