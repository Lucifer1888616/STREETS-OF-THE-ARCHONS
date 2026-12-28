class_name Mats
extends RefCounted
## Procedurally painted low-resolution textures and the shared PS2 materials.

static var _mats := {}
static var _shader: Shader
static var _black: ImageTexture
static var _sheets := {}
## Tinted materials that a mesh can do without: material -> [untinted material, tint].
static var bake := {}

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
		"asphalt", "road_ns", "road_ew":
			im = _img(256, 256, Color(0.215, 0.215, 0.225), 0.035, rng)
			for i in 14:  # repairs and oil stains
				var shade := rng.randf_range(-0.018, 0.012)
				_rect(im, rng.randi_range(0, 220), rng.randi_range(0, 220), rng.randi_range(10, 40), rng.randi_range(8, 30), Color(0.21 + shade, 0.21 + shade, 0.22 + shade))
			for i in 9:  # wandering cracks
				var x := rng.randi_range(20, 236)
				var y := rng.randi_range(0, 200)
				for j in rng.randi_range(20, 55):
					x = clampi(x + rng.randi_range(-1, 1), 0, 255)
					_rect(im, x, mini(255, y + j), 1, 1, Color(0.1, 0.1, 0.11))
			if name != "asphalt":
				for y in range(16, 256, 64):
					_rect(im, 126, y, 5, 36, Color(0.86, 0.69, 0.18))
				_rect(im, 12, 0, 3, 256, Color(0.74, 0.74, 0.7))
				_rect(im, 241, 0, 3, 256, Color(0.74, 0.74, 0.7))
				if name == "road_ew":
					im.rotate_90(CLOCKWISE)
		"sidewalk":
			im = _img(256, 256, Color(0.56, 0.54, 0.5), 0.04, rng)
			for i in 16:  # odd slabs, gum and stains
				var shade := rng.randf_range(-0.05, 0.04)
				_rect(im, rng.randi_range(0, 3) * 64 + 2, rng.randi_range(0, 3) * 64 + 2, 62, 62, Color(0.55 + shade, 0.53 + shade, 0.49 + shade))
			for i in 60:
				_disc(im, rng.randi_range(2, 253), rng.randi_range(2, 253), rng.randi_range(1, 2), Color(0.3, 0.29, 0.28))
			for i in range(0, 256, 64):
				_rect(im, i, 0, 2, 256, Color(0.37, 0.35, 0.33))
				_rect(im, 0, i, 256, 2, Color(0.37, 0.35, 0.33))
				_rect(im, i + 2, 0, 1, 256, Color(0.66, 0.64, 0.6))
			for i in 5:
				var x := rng.randi_range(10, 245)
				var y := rng.randi_range(0, 200)
				for j in rng.randi_range(20, 50):
					x = clampi(x + rng.randi_range(-1, 1), 0, 255)
					_rect(im, x, mini(255, y + j), 1, 1, Color(0.3, 0.28, 0.27))
		"grass":
			im = _img(256, 256, Color(0.28, 0.38, 0.17), 0.06, rng)
			for i in 90:  # thin and lush patches
				var c := Color(0.42, 0.38, 0.2) if rng.randf() < 0.35 else Color(0.22, 0.34, 0.13)
				var cx := rng.randi_range(8, 247)
				var cy := rng.randi_range(8, 247)
				for j in 60:
					_rect(im, cx + rng.randi_range(-7, 7), cy + rng.randi_range(-7, 7), 2, 2, c.lightened(rng.randf() * 0.14))
		"dirt":
			im = _img(128, 128, Color(0.46, 0.35, 0.22), 0.09, rng)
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
		"temple", "metal":
			var base: Color = Color(0.45, 0.47, 0.5) if name == "metal" else Color(0.78, 0.66, 0.43)
			im = _img(256, 256, base, 0.04, rng)
			if name == "metal":
				for x in range(0, 256, 16):
					_rect(im, x, 0, 4, 256, base.darkened(0.3))
					_rect(im, x + 4, 0, 2, 256, base.lightened(0.18))
				for i in 26:  # rust
					var x := rng.randi_range(0, 250)
					_rect(im, x, rng.randi_range(0, 200), rng.randi_range(2, 6), rng.randi_range(10, 56), Color(0.45, 0.24, 0.13))
			else:
				for y in range(0, 256, 48):
					_rect(im, 0, y, 256, 3, base.darkened(0.3))
				_rect(im, 0, 8, 256, 14, Color(0.1, 0.42, 0.36))
				_rect(im, 0, 24, 256, 6, Color(0.72, 0.5, 0.14))
				_rect(im, 0, 234, 256, 12, Color(0.55, 0.2, 0.12))
				for x in range(12, 248, 22):
					var y := 60
					while y < 212:
						var h := rng.randi_range(6, 16)
						_rect(im, x + rng.randi_range(0, 4), y, rng.randi_range(4, 12), h, base.darkened(rng.randf_range(0.22, 0.42)))
						y += h + rng.randi_range(4, 10)
		"relief":
			im = _relief(rng)
		_:
			im = _img(16, 16, Color.WHITE, 0.0, rng)
	return [_tex(im), _tex(lit) if lit != null else null]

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
		_shader = load("res://gfx/shaders/dream.gdshader")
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
	# a plain tint can live in the vertex colours instead, so that neighbours share one draw
	if glow == 0.0 and tint != Color.WHITE and tint.a == 1.0 and maxf(tint.r, maxf(tint.g, tint.b)) <= 1.0:
		bake[m] = [make(tex_name, Color.WHITE, glow, night_glow), tint]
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

## Alpha-cut foliage cards. kind: "frond", "leaves" or "grass".
static func foliage(kind: String) -> ShaderMaterial:
	var key := "_fol_" + kind
	if _mats.has(key):
		return _mats[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.14, 0.3, 0.1, 0.0))
	if kind == "frond":
		# u runs stem to tip, v across the leaf
		for x in 128:
			var t := x / 127.0
			var half := int(sin(clampf(t * 0.92 + 0.08, 0.0, 1.0) * PI) * 58.0)
			for y in range(64 - half, 64 + half + 1):
				var d := absi(y - 64)
				if posmod(x * 2 - d, 14) < 9 or d < 5:
					var g := 0.34 + rng.randf_range(-0.05, 0.08) - d * 0.0012
					im.set_pixel(x, clampi(y, 0, 127), Color(g * 0.5, g, g * 0.28, 1))
			im.fill_rect(Rect2i(x, 62, 1, 3), Color(0.35, 0.36, 0.12, 1))
	elif kind == "grass":
		for i in 46:
			var x := rng.randi_range(8, 119)
			var tall := rng.randi_range(40, 120)
			var lean := rng.randf_range(-0.35, 0.35)
			for j in tall:
				var g := 0.24 + j * 0.0022 + rng.randf_range(-0.02, 0.02)
				var wx := clampi(x + int(lean * j), 0, 125)
				im.fill_rect(Rect2i(wx, 127 - j, 3 if j < tall / 2 else 2, 1), Color(g * 0.62, g, g * 0.28, 1))
	else:
		for i in 260:
			var c := Vector2(64, 64) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 54.0
			var g := rng.randf_range(0.24, 0.48) + (64.0 - c.y) * 0.0018
			var col := Color(g * 0.55, g, g * 0.3, 1)
			var rx := rng.randi_range(4, 8)
			for y in range(-rx, rx + 1):
				var w := int(sqrt(float(rx * rx - y * y)) * 0.7)
				im.fill_rect(Rect2i(int(c.x) - w, int(c.y) + y, w * 2 + 1, 1), col)
	return _shader_mat(key, "res://gfx/shaders/foliage.gdshader", {"tex": _tex(im)})

## A fresh PS2 material for a runtime-painted texture (character skins).
static func textured(tex: Texture2D) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://gfx/shaders/ps2.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("lit_tex", _blank())
	m.set_shader_parameter("tint", Color.WHITE)
	m.set_shader_parameter("glow", 0.06)
	m.set_shader_parameter("night_glow", 0.0)
	return m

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
