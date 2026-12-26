class_name BodyData
extends RefCounted
## A converted base body (tools/make_bodies.py): triangles, skin weights, joints and fit points.

var pos: PackedVector3Array
var nrm: PackedVector3Array
var uv: PackedVector2Array
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var index := PackedInt32Array()
var joints: PackedVector3Array

# measurements that hair, hats, shoes, chains and skirts are fitted to
var crown := 0.0
var eye_y := 0.0
var chin := 0.0
var head_z := 0.0
var head_rx := 0.0
var head_rz := 0.0
var chest_z := 0.0
var hip_rx := 0.0
var hip_rz := 0.0
var ankle := Vector3.ZERO

static var _cache := {}

static func pick(look: Dictionary) -> String:
	var female: bool = look.get("female", false)
	var build: float = look.get("build", 1.0)
	var shape := "big" if build >= 1.14 else ("fit" if build >= 1.06 else "mid")
	var face: String = look.get("face", "")
	if face == "":
		var tone := Color(look.get("skin", "8a5a3c")).get_luminance()
		if tone < 0.45:
			face = "african"
		else:
			face = "asian" if absi(hash(str(look.get("hair", "")) + str(look.get("top", "")))) % 3 == 0 else "caucasian"
	return "%s_%s_%s" % ["female" if female else "male", shape, face]

static func load_body(id: String) -> BodyData:
	if _cache.has(id):
		return _cache[id]
	var bytes := FileAccess.get_file_as_bytes("res://data/bodies/%s.bin" % id)
	if bytes.size() < 8 or bytes.slice(0, 4).get_string_from_ascii() != "BODY":
		push_error("Missing or bad body file: " + id)
		return null
	var b := BodyData.new()
	var n := bytes.decode_u32(4)
	var count := bytes.decode_u32(8)
	var at := [12]
	var floats := func(count: int) -> PackedFloat32Array:
		var out := bytes.slice(at[0], at[0] + count * 4).to_float32_array()
		at[0] += count * 4
		return out
	var vec3s := func(count: int) -> PackedVector3Array:
		var f: PackedFloat32Array = floats.call(count * 3)
		var out := PackedVector3Array()
		out.resize(count)
		for i in count:
			out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
		return out
	b.joints = vec3s.call(11)
	var fit: PackedFloat32Array = floats.call(12)
	b.crown = fit[0]
	b.eye_y = fit[1]
	b.chin = fit[2]
	b.head_z = fit[3]
	b.head_rx = fit[4]
	b.head_rz = fit[5]
	b.chest_z = fit[6]
	b.hip_rx = fit[7]
	b.hip_rz = fit[8]
	b.ankle = Vector3(fit[9], fit[10], fit[11])
	b.pos = vec3s.call(n)
	b.nrm = vec3s.call(n)
	var u: PackedFloat32Array = floats.call(n * 2)
	b.uv.resize(n)
	for i in n:
		b.uv[i] = Vector2(u[i * 2], u[i * 2 + 1])
	var pairs := bytes.slice(at[0], at[0] + n * 2)
	at[0] += n * 2
	var w: PackedFloat32Array = floats.call(n * 2)
	b.bones.resize(n * 4)
	b.weights.resize(n * 4)
	for i in n:
		b.bones[i * 4] = pairs[i * 2]
		b.bones[i * 4 + 1] = pairs[i * 2 + 1]
		b.weights[i * 4] = w[i * 2]
		b.weights[i * 4 + 1] = w[i * 2 + 1]
	b.index.resize(count)
	for i in count:
		b.index[i] = bytes.decode_u16(at[0] + i * 2)
	if at[0] + count * 2 != bytes.size():
		push_error("Body file has the wrong size: " + id)
		return null
	_cache[id] = b
	return b
