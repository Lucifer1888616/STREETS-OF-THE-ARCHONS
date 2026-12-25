class_name Mats
extends RefCounted
## Procedurally painted low-resolution textures and the shared PS2 materials.

static var _mats := {}
static var _shader: Shader
static var _black: ImageTexture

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
	var lit: Image = null
	var im: Image
	match name:
		"asphalt":
			im = _img(128, 128, Color(0.22, 0.22, 0.23), 0.05, rng)
		"road_ns", "road_ew":
			im = _img(128, 128, Color(0.22, 0.22, 0.23), 0.045, rng)
			for y in range(8, 128, 32):
				_rect(im, 63, y, 3, 18, Color(0.85, 0.7, 0.2))
			_rect(im, 6, 0, 2, 128, Color(0.75, 0.75, 0.72))
			_rect(im, 120, 0, 2, 128, Color(0.75, 0.75, 0.72))
			if name == "road_ew":
				im.rotate_90(CLOCKWISE)
		"sidewalk":
			im = _img(128, 128, Color(0.55, 0.53, 0.49), 0.05, rng)
			for i in range(0, 128, 32):
				_rect(im, i, 0, 1, 128, Color(0.38, 0.36, 0.34))
				_rect(im, 0, i, 128, 1, Color(0.38, 0.36, 0.34))
		"grass":
			im = _img(128, 128, Color(0.27, 0.38, 0.17), 0.08, rng)
		"sand":
			im = _img(128, 128, Color(0.72, 0.58, 0.37), 0.06, rng)
		"forest":
			im = _img(128, 128, Color(0.18, 0.28, 0.13), 0.08, rng)
		"rock":
			im = _img(128, 128, Color(0.42, 0.39, 0.37), 0.1, rng)
		"water":
			var fn := FastNoiseLite.new()
			fn.frequency = 0.07
			var src := fn.get_seamless_image(128, 128)
			im = Image.create(128, 128, false, Image.FORMAT_RGB8)
			for y in 128:
				for x in 128:
					var v := src.get_pixel(x, y).r
					im.set_pixel(x, y, Color(0.08, 0.22 + v * 0.16, 0.3 + v * 0.22))
		"roof":
			im = _img(128, 128, Color(0.3, 0.27, 0.26), 0.07, rng)
		"tile":
			im = _img(128, 128, Color(0.56, 0.24, 0.17), 0.05, rng)
			for y in range(0, 128, 12):
				_rect(im, 0, y, 128, 2, Color(0.34, 0.13, 0.1))
		"stucco", "brick", "concrete", "glass", "temple", "metal", "shop":
			var base: Color = {"stucco": Color(0.78, 0.68, 0.52), "brick": Color(0.5, 0.25, 0.18),
				"concrete": Color(0.56, 0.55, 0.52), "glass": Color(0.2, 0.3, 0.38),
				"temple": Color(0.78, 0.66, 0.43), "metal": Color(0.45, 0.47, 0.5),
				"shop": Color(0.66, 0.5, 0.4)}[name]
			im = _img(128, 128, base, 0.04, rng)
			lit = _img(128, 128, Color.BLACK, 0.0, rng)
			match name:
				"brick":
					for y in range(0, 128, 8):
						_rect(im, 0, y, 128, 1, base.lightened(0.3))
						for x in range((y / 8 % 2) * 8, 128, 16):
							_rect(im, x, y, 1, 8, base.lightened(0.3))
				"metal":
					for x in range(0, 128, 8):
						_rect(im, x, 0, 2, 128, base.darkened(0.3))
				"temple":
					for y in range(0, 128, 24):
						_rect(im, 0, y, 128, 2, base.darkened(0.3))
					_rect(im, 0, 4, 128, 7, Color(0.1, 0.42, 0.36))
					_rect(im, 0, 12, 128, 3, Color(0.72, 0.5, 0.14))
					_rect(im, 0, 117, 128, 6, Color(0.55, 0.2, 0.12))
					for x in range(6, 124, 11):
						var y := 30
						while y < 106:
							var h := rng.randi_range(3, 8)
							_rect(im, x + rng.randi_range(0, 2), y, rng.randi_range(2, 6), h, base.darkened(rng.randf_range(0.22, 0.42)))
							y += h + rng.randi_range(2, 5)
			# one texture tile = one storey, two windows wide
			if name == "glass":
				for x in range(0, 128, 32):
					for y in range(0, 128, 32):
						_rect(im, x + 2, y + 2, 28, 28, base.lightened(rng.randf() * 0.25))
						if rng.randf() < 0.45:
							_rect(lit, x + 2, y + 2, 28, 28, Color(0.9, 0.82, 0.55))
			elif name == "shop":
				_rect(im, 6, 44, 116, 84, Color(0.12, 0.2, 0.24))
				_rect(im, 0, 24, 128, 18, Color(0.1, 0.4, 0.32))
				for x in range(10, 118, 14):
					_rect(im, x, 29, 8, 8, Color(0.95, 0.8, 0.3))
				_rect(lit, 6, 44, 116, 84, Color(0.85, 0.7, 0.45))
			elif name != "temple":
				for x in [16, 80]:
					_rect(im, x - 3, 29, 38, 62, base.darkened(0.45))
					_rect(im, x, 32, 32, 56, Color(0.16, 0.22, 0.3))
					_rect(im, x + 15, 32, 2, 56, base.darkened(0.2))
					if rng.randf() < 0.7:
						_rect(lit, x, 32, 32, 56, Color(0.95, 0.75, 0.4))
		"relief":
			im = _relief(rng)
		_:
			im = _img(16, 16, Color.WHITE, 0.0, rng)
	return [_tex(im), _tex(lit) if lit != null else null]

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
		_shader = load("res://gfx/shaders/ps2.gdshader")
	var painted: Array = _paint(tex_name)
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
