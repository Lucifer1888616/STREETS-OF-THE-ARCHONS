class_name Mats
extends RefCounted
## Procedurally painted low-resolution textures and the shared PS2 materials.

static var _mats := {}
static var _shader: Shader
static var _black: ImageTexture
static var _sheets := {}

static func _img(w: int, h: int, base: Color, noise: float, rng: RandomNumberGenerator) -> Image:
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var n := rng.randf_range(-noise, noise)
			im.set_pixel(x, y, Color(base.r + n, base.g + n, base.b + n))
	return im

static func _rect(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	im.fill_rect(Rect2i(x, y, w, h), c)

static func _tex(im: Image) -> ImageTexture:
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func _disc(im: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		var w := int(sqrt(float(r * r - y * y)))
		_rect(im, cx - w, cy + y, w * 2 + 1, 1, c)

static func _limb(im: Image, a: Vector2, b: Vector2, c: Color) -> void:
	for i in 41:
		var p := a.lerp(b, i / 40.0)
		_rect(im, int(p.x) - 2, int(p.y) - 2, 5, 5, c)

## Painted pylon relief: the seven-armed figure before a solar disk.
static func _relief(rng: RandomNumberGenerator) -> Image:
	var im := _img(128, 128, Color(0.8, 0.68, 0.44), 0.04, rng)
	var green := Color(0.1, 0.45, 0.28)
	var gold := Color(0.92, 0.68, 0.16)
	var lapis := Color(0.1, 0.18, 0.5)
	var linen := Color(0.94, 0.91, 0.82)
	for r in [[0, 0, 128, 4], [0, 124, 128, 4], [0, 0, 4, 128], [124, 0, 4, 128]]:
		_rect(im, r[0], r[1], r[2], r[3], lapis)
	_disc(im, 64, 36, 27, gold)
	var shoulder := Vector2(64, 54)
	for end in [Vector2(20, 30), Vector2(108, 30), Vector2(14, 58), Vector2(114, 58), Vector2(24, 86), Vector2(104, 86), Vector2(64, 9)]:
		_limb(im, shoulder, end, green)
		_disc(im, int(end.x), int(end.y), 4, green)
		_disc(im, int(shoulder.lerp(end, 0.75).x), int(shoulder.lerp(end, 0.75).y), 3, gold)
	_rect(im, 54, 50, 21, 26, green)
	_rect(im, 52, 72, 25, 46, linen)
	_rect(im, 62, 72, 5, 40, lapis)
	_rect(im, 52, 50, 25, 5, gold)
	_rect(im, 55, 30, 19, 24, Color(0.05, 0.05, 0.06))
	_disc(im, 64, 40, 8, green)
	_rect(im, 59, 38, 3, 2, gold)
	_rect(im, 67, 38, 3, 2, gold)
	_rect(im, 61, 16, 7, 18, linen)
	_rect(im, 55, 19, 4, 15, lapis)
	_rect(im, 70, 19, 4, 15, lapis)
	return im

static func _paint(name: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var im: Image
	var ink: Color = Walls.INK
	match name:
		"asphalt", "road_ns", "road_ew":
			im = _flat_img(256, Color(0.34, 0.29, 0.44))
			for i in 5:
				Walls._disc(im, rng.randi_range(40, 216), rng.randi_range(40, 216), rng.randi_range(8, 22), Color(0.36, 0.31, 0.46))
			if name != "asphalt":
				for y in range(32, 256, 64):
					Walls._disc(im, 128, y, 7, Color(0.96, 0.72, 0.12))
				_rect(im, 10, 0, 6, 256, Color(0.93, 0.9, 0.8))
				_rect(im, 240, 0, 6, 256, Color(0.93, 0.9, 0.8))
				if name == "road_ew":
					im.rotate_90(CLOCKWISE)
		"sidewalk":
			im = _flat_img(256, Color(0.86, 0.78, 0.66))
			for i in range(0, 256, 128):
				_rect(im, i, 0, 4, 256, Color(0.62, 0.45, 0.4))
				_rect(im, 0, i, 256, 4, Color(0.62, 0.45, 0.4))
			Walls._disc(im, 64, 64, 9, Color(0.72, 0.34, 0.24))
		"grass", "forest", "sand", "rock", "dirt":
			var tones: Dictionary = {"grass": [Color(0.3, 0.6, 0.4), Color(0.22, 0.5, 0.36)], "forest": [Color(0.08, 0.36, 0.34), Color(0.06, 0.27, 0.3)],
				"sand": [Color(0.93, 0.7, 0.3), Color(0.87, 0.58, 0.24)], "rock": [Color(0.5, 0.42, 0.56), Color(0.4, 0.32, 0.48)],
				"dirt": [Color(0.66, 0.38, 0.24), Color(0.56, 0.3, 0.22)]}
			im = _flat_img(256, tones[name][0])
			for i in 14:
				var x := rng.randi_range(30, 226)
				var y := rng.randi_range(10, 196)
				if name == "sand" or name == "forest":
					Walls._disc(im, x, y + 20, rng.randi_range(10, 22), tones[name][1])
				else:
					Walls._triangle(im, x, y, rng.randi_range(24, 54), rng.randi_range(20, 46), tones[name][1])
		"water":
			im = _flat_img(128, Color(0.07, 0.36, 0.56))
			for y in range(8, 128, 32):
				for x in 128:
					_rect(im, x, posmod(y + int(sin(x * TAU / 64.0) * 6.0), 128), 1, 5, Color(0.2, 0.62, 0.72))
		"roof":
			im = _flat_img(128, Color(0.28, 0.2, 0.34))
			for y in 128:
				for x in 128:
					if posmod(x + y, 32) < 6:
						im.set_pixel(x, y, Color(0.36, 0.27, 0.42))
		"tile":
			im = _flat_img(128, Color(0.82, 0.29, 0.18))
			for y in range(0, 128, 24):
				_rect(im, 0, y, 128, 5, ink)
		"metal":
			im = _flat_img(256, Color(0.5, 0.53, 0.66))
			for x in range(0, 256, 40):
				_rect(im, x, 0, 12, 256, Color(0.36, 0.38, 0.54))
		"temple":
			im = _flat_img(256, Color(0.92, 0.7, 0.24))
			for y in range(0, 256, 64):
				_rect(im, 0, y, 256, 8, ink)
			for i in 4:
				var x := 32 + i * 64
				Walls._disc(im, x, 34, 14, Color(0.08, 0.5, 0.45))
				Walls._disc(im, x, 34, 5, ink)
				Walls._triangle(im, x, 80, 40, 36, Color(0.72, 0.2, 0.18))
				_rect(im, x - 18, 144, 36, 36, Color(0.12, 0.24, 0.58))
				Walls._disc(im, x, 224, 16, Color(0.93, 0.9, 0.8))
		"relief":
			im = _relief(rng)
		_:
			im = _flat_img(16, Color.WHITE)
	return [_tex(im), null]

static func _flat_img(size: int, c: Color) -> Image:
	var im := Image.create(size, size, false, Image.FORMAT_RGB8)
	im.fill(c)
	return im

## Textures are shared between tints; walls come in variants named "brick#2".
static func _painted(name: String) -> Array:
	if not _sheets.has(name):
		var parts := name.split("#")
		if parts[0] in Walls.KINDS:
			_sheets[name] = Walls.paint(parts[0], int(parts[1]) if parts.size() > 1 else 0)
		else:
			_sheets[name] = _paint(name)
	return _sheets[name]

static func _blank() -> ImageTexture:
	if _black == null:
		var im := Image.create(4, 4, false, Image.FORMAT_RGB8)
		im.fill(Color.BLACK)
		_black = ImageTexture.create_from_image(im)
	return _black

static func make(tex_name: String, tint := Color.WHITE, glow := 0.0, night_glow := 0.0) -> ShaderMaterial:
	var key := "%s|%s|%.2f|%.2f" % [tex_name, tint.to_html(), glow, night_glow]
	if _mats.has(key):
		return _mats[key]
	if _shader == null:
		_shader = load("res://gfx/shaders/abstract.gdshader")
	var painted: Array = _painted(tex_name)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tex", painted[0])
	m.set_shader_parameter("lit_tex", painted[1] if painted[1] != null else _blank())
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("night_glow", night_glow if painted[1] != null else 0.0)
	if night_glow > 0.0 and painted[1] == null:
		m.set_shader_parameter("lit_tex", painted[0])
		m.set_shader_parameter("night_glow", night_glow)
	_mats[key] = m
	return m

## Flat colour material (characters, cars, props).
static func flat(c: Color, glow := 0.0, night_glow := 0.0) -> ShaderMaterial:
	return make("white", c, glow, night_glow)

static func water() -> ShaderMaterial:
	if not _mats.has("_water"):
		var m := ShaderMaterial.new()
		m.shader = load("res://gfx/shaders/water.gdshader")
		m.set_shader_parameter("tex", _paint("water")[0])
		_mats["_water"] = m
	return _mats["_water"]

static func _shader_mat(key: String, path: String, params := {}) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		for p in params:
			m.set_shader_parameter(p, params[p])
		_mats[key] = m
	return _mats[key]

## Matte surface coloured entirely by vertex colour.
static func vcol() -> ShaderMaterial:
	return flat(Color.WHITE)

## Self-lit vertex colour (lamps, eyes of the divine, hover pads).
static func vglow() -> ShaderMaterial:
	return flat(Color.WHITE, 0.85)

## Glossy vehicle paint and glass with a faked sky reflection.
static func paint() -> ShaderMaterial:
	return _shader_mat("_paint", "res://gfx/shaders/paint.gdshader")

## Additive pool of light under a lamp after dark.
static func light_pool() -> ShaderMaterial:
	return _shader_mat("_pool", "res://gfx/shaders/pool.gdshader")

static func glass() -> ShaderMaterial:
	return _shader_mat("_glass", "res://gfx/shaders/glass.gdshader")

## Coloured light spilled on the road by underglow tubes.
static func neon_pool(c: Color) -> ShaderMaterial:
	return _shader_mat("_neon_" + c.to_html(), "res://gfx/shaders/pool.gdshader", {"colour": c, "day_level": 0.25})

## Paint every wall once up front so that no street stutters later.
static func prewarm() -> void:
	for kind in Walls.KINDS:
		for v in Walls.VARIANTS:
			_painted("%s#%d" % [kind, v])

static func figure() -> ShaderMaterial:
	return flat(Color.WHITE, 0.22)
