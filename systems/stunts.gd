class_name Stunts
extends Node3D
## Stunt ramps, air time with slow motion, and the respray booths.

var world: Node
var air := 0.0
var _from := Vector3.ZERO
var _ramp := -1
var _spray_wait := 0.0
var last_length := 0.0

# [x, z, heading (direction of travel)]
const RAMPS := [[1690.0, 1600.0, 0.0], [-60.0, 222.0, 1.107], [-1150.0, 3930.0, -1.5708], [-2000.0, -900.0, 0.6]]
const SPRAYS := [Vector2(-624, 3024), Vector2(2544, -2448), Vector2(-2640, -2544)]
const SPRAY_COST := 100

static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func _ready() -> void:
	for r in RAMPS:
		var base := Vector3(r[0], maxf(0.0, MapData.height(r[0], r[1])) + 0.02, r[1])
		var f := forward_of(r[2])
		var s := Vector3(-f.z, 0, f.x) * 3.0
		var a := base - f * 5.0
		var b := base + f * 5.0 + Vector3(0, 2.6, 0)
		var c := base + f * 5.0
		var k := MeshKit.new()
		var wood := Mats.make("metal", Color(1.0, 0.75, 0.25))
		k.quad(wood, a - s, a + s, b + s, b - s, Vector2(2, 3), Color.WHITE, Color.WHITE, true)
		k.quad(wood, c + s, c - s, b - s, b + s, Vector2(2, 1), Color(0.6, 0.6, 0.6), Color.WHITE, true)
		k.tri(Mats.flat(Color(0.2, 0.2, 0.22)), a + s, c + s, b + s)
		k.tri(Mats.flat(Color(0.2, 0.2, 0.22)), a - s, b - s, c - s)
		k.attach(self)
	for i in SPRAYS.size():
		var p: Vector2 = SPRAYS[i]
		var o := Vector3(p.x, maxf(0.0, MapData.height(p.x, p.y)), p.y)
		var k := MeshKit.new()
		for x in [-4.5, 4.5]:
			k.box(Mats.make("brick", Color(0.9, 0.75, 0.65)), o + Vector3(x, 2.2, 0), Vector3(1.0, 4.4, 8.0), Mats.make("roof"), Vector2(4, 4), true)
		k.box(Mats.make("metal", Color(0.3, 0.75, 0.6)), o + Vector3(0, 4.9, 0), Vector3(11.0, 1.0, 8.4), Mats.make("roof"), Vector2(4, 1))
		for j in 5:
			k.cbox(Mats.vglow(), o + Vector3(-3.2 + j * 1.6, 4.3, 4.3), Vector3(1.0, 0.35, 0.1), [Color(1, 0.3, 0.3), Color(1, 0.8, 0.2), Color(0.3, 1, 0.5), Color(0.3, 0.7, 1), Color(0.8, 0.4, 1)][j])
		k.attach(self)
		var l := Label3D.new()
		l.text = "QUIET RESPRAY"
		l.font_size = 90
		l.outline_size = 20
		l.pixel_size = 0.012
		l.position = o + Vector3(0, 5.0, 4.35)
		l.visibility_range_end = 150.0
		add_child(l)

func reset() -> void:
	air = 0.0
	_ramp = -1
	_spray_wait = 0.0
	Engine.time_scale = 1.0

func nearest_ramp(p: Vector3) -> int:
	for i in RAMPS.size():
		if Vector2(p.x - RAMPS[i][0], p.z - RAMPS[i][1]).length() < 14.0:
			return i
	return -1

## Drive into a booth: new paint, repairs, and the watch forgets you.
func respray(v: Vehicle) -> bool:
	if not Game.pay(SPRAY_COST):
		return false
	v.health = 100.0
	v.extinguish()
	v.repaint(Color(Population.PAINTS[randi() % Population.PAINTS.size()]))
	world.wanted.reset()
	world.hud.fade_in()
	Game.advance_time(1.0)
	Audio.sfx("chime")
	Game.say("Resprayed. Nobody is looking for this car.")
	return true

func tick(delta: float) -> void:
	var p: Player = world.player
	var v: Vehicle = p.vehicle
	_spray_wait -= delta
	if v == null or v.wrecked:
		if air > 0.0:
			reset()
		return
	var flat := Vector2(v.global_position.x, v.global_position.z)
	for s in SPRAYS:
		var d := flat.distance_to(s)
		if d < 3.5 and _spray_wait <= 0.0 and v.cls() in ["car", "bike"]:
			_spray_wait = 8.0
			respray(v)
	if v.cls() not in ["car", "bike"]:
		return
	if not v.is_on_floor():
		if air == 0.0:
			_from = v.global_position
			_ramp = nearest_ramp(_from)
		air += delta / maxf(Engine.time_scale, 0.1)  # real seconds
		if air > 0.45 and v.global_position.y - maxf(0.0, MapData.height(flat.x, flat.y)) > 1.2:
			Engine.time_scale = 0.5
	elif air > 0.0:
		var length := Vector2(v.global_position.x - _from.x, v.global_position.z - _from.z).length()
		Engine.time_scale = 1.0
		if air > 0.6 and length > 10.0:
			last_length = length
			var pay := int(length * 2.0)
			var title := "AIR TIME"
			if _ramp >= 0 and not Game.flags.has("ramp_%d" % _ramp):
				Game.flags["ramp_%d" % _ramp] = true
				pay += 250
				title = "UNIQUE STUNT"
			Game.money += pay
			Game.train("driving", 4.0)
			world.hud.banner(title, "%.0f metres   %.1f seconds   +$%d" % [length, air, pay], Color(0.98, 0.8, 0.3))
			Audio.sfx("pass")
		air = 0.0
		_ramp = -1
