class_name Cutscene
extends Node
## Frames whoever is speaking: letterbox bars, a shot and reverse shot, hands moving.

var world: Node
var active := false
var speaker: Node3D
var _key := ""
var _t := 0.0
var _goddess: MinHapi

func _figure_for(speaker_name: String) -> Node3D:
	match speaker_name:
		"Moshe Reed":
			return world.player
		"Sir Jacob":
			return world.givers.jacob
		"Master Sean":
			return world.givers.sean
		"Min-Hapi":
			if _goddess == null:
				_goddess = MinHapi.new()
				add_child(_goddess)
				var f: Vector3 = world.player.forward()
				_goddess.global_position = world.player.global_position + f * 3.4
				_goddess.rotation.y = atan2(f.x, f.z)
				_goddess.scale = Vector3.ONE * 1.2
			return _goddess
	return null

func stop() -> void:
	if _goddess != null:
		_goddess.queue_free()
		_goddess = null
	if not active:
		return
	active = false
	_key = ""
	speaker = null
	world.player.cinematic = false
	for g in world.givers.values():
		g.talking = false
	_tags(true)

## Where the camera goes for a shot of who, alternating sides of the line.
func shot(who: Node3D, side: float) -> Array:
	var head := 1.6
	var dist := 2.4
	if who is MinHapi:
		head = 2.1
		dist = 4.6
	var p: Player = world.player
	var toward: Vector3 = (p.global_position - who.global_position) if who != p else p.forward()
	if who == p:
		var other: Node3D = _nearest_listener()
		if other != null:
			toward = other.global_position - p.global_position
	toward.y = 0.0
	toward = Vector3.FORWARD if toward.length() < 0.1 else toward.normalized()
	var across := Vector3(-toward.z, 0, toward.x) * side
	var focus := who.global_position + Vector3(0, head, 0)
	var at := focus + toward * dist + across * dist * 0.45 + Vector3(0, 0.12, 0)
	# do not film from inside a wall
	var q := PhysicsRayQueryParameters3D.create(focus, at, 1)
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		at = focus.lerp(hit.position, 0.85)
	return [at, focus]

func _nearest_listener() -> Node3D:
	for g in world.givers.values():
		if g.global_position.distance_to(world.player.global_position) < 14.0:
			return g
	return null

func tick(delta: float) -> void:
	var lines: Array = world.hud.dialogue
	var p: Player = world.player
	if lines.is_empty() or p.in_vehicle() or p.falling:
		stop()
		return
	var name: String = lines[0][0]
	var key: String = name + "|" + lines[0][1]
	if key != _key:
		_key = key
		_t = 0.0
		var who := _figure_for(name)
		# someone far away is on the far end of a memory, not in the shot
		if who != null and who.global_position.distance_to(p.global_position) > 25.0:
			who = null
		speaker = who if who != null else (speaker if speaker != null else p)
		for g in world.givers.values():
			g.talking = g == speaker
		_face_each_other()
	_tags(false)
	_t += delta
	active = true
	p.cinematic = true
	var s := shot(speaker, -1.0 if speaker == p else 1.0)
	# a slow push in while the line is on screen
	var at: Vector3 = (s[0] as Vector3).lerp(s[1], minf(0.12, _t * 0.02))
	p.cam.global_position = at
	p.cam.look_at((s[1] as Vector3) + Vector3(0, -0.45, 0))  # keep faces above the text box

## Turn the people in the scene toward one another.
func _face_each_other() -> void:
	var other := _nearest_listener()
	if other == null:
		return
	var p: Player = world.player
	var to: Vector3 = other.global_position - p.global_position
	if Vector2(to.x, to.z).length() < 0.2:
		return
	p.rotation.y = atan2(-to.x, -to.z)
	other.rotation.y = atan2(to.x, to.z)

func _tags(on: bool) -> void:
	for g in world.givers.values():
		for c in g.get_children():
			if c is Label3D:
				c.visible = on
