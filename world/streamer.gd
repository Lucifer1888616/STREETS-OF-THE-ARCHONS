class_name Streamer
extends Node3D
## Loads chunks around the focus point, one per frame.

var chunks := {}  # Vector2i -> Chunk
var _queue: Array = []
var _last := Vector2i(1 << 20, 0)

const NEAR := [1, 2, 2]
const FAR := [3, 4, 6]

static func coord_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / MapData.CHUNK), floori(p.z / MapData.CHUNK))

func update(focus: Vector3, budget := 1) -> void:
	var c := coord_of(focus)
	if c != _last:
		_last = c
		_plan(c)
	while budget > 0 and not _queue.is_empty():
		var job: Array = _queue.pop_front()
		_load(job[0], job[1])
		budget -= 1

func _plan(c: Vector2i) -> void:
	var near: int = NEAR[Settings.draw_distance]
	var far: int = FAR[Settings.draw_distance]
	var limit := int(ceil(MapData.HALF / MapData.CHUNK))
	_queue.clear()
	var wanted := {}
	for x in range(c.x - far, c.x + far + 1):
		for z in range(c.y - far, c.y + far + 1):
			if x < -limit or x >= limit or z < -limit or z >= limit:
				continue
			var cc := Vector2i(x, z)
			var full := maxi(absi(x - c.x), absi(z - c.y)) <= near
			wanted[cc] = true
			if not chunks.has(cc) or chunks[cc].detail != full:
				_queue.append([cc, full, Vector2(cc - c).length()])
	_queue.sort_custom(func(a, b): return a[2] < b[2])
	for cc in chunks.keys():
		if not wanted.has(cc):
			chunks[cc].queue_free()
			chunks.erase(cc)

func _load(c: Vector2i, full: bool) -> void:
	if chunks.has(c):
		chunks[c].queue_free()
	var ch := Chunk.new()
	add_child(ch)
	ch.build(c, full)
	chunks[c] = ch

func load_all_now(focus: Vector3) -> void:
	update(focus, 100000)

func refresh() -> void:
	for cc in chunks.keys():
		chunks[cc].queue_free()
	chunks.clear()
	_last = Vector2i(1 << 20, 0)

func pending() -> int:
	return _queue.size()
