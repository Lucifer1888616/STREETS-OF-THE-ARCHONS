class_name SkinPaint
extends RefCounted
## Paints a 256 x 256 character texture: face, shirt, trousers, arms, shoes, swatches.

const HEAD := Rect2i(0, 0, 128, 96)
const TORSO := Rect2i(128, 0, 128, 128)
const LEG := Rect2i(0, 96, 128, 160)
const ARM := Rect2i(128, 128, 64, 128)
const SHOE := Rect2i(192, 128, 64, 64)
const SKIN := Rect2i(192, 192, 32, 32)
const HAIR := Rect2i(224, 192, 32, 32)
const ACCENT := Rect2i(192, 224, 32, 32)
const TOP := Rect2i(224, 224, 32, 32)

static var _cache := {}   # look -> Image, filled ahead of time by a worker thread
static var _textures := {}
static var _lock := Mutex.new()
static var _thread: Thread
static var _stop := false

var data := PackedByteArray()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	data.resize(256 * 256 * 3)

func px(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x > 255 or y > 255:
		return
	var i := (y * 256 + x) * 3
	data[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
	data[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
	data[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)

## Multiply the pixel: k < 1 shades, k > 1 highlights.
func shade(x: int, y: int, k: float) -> void:
	if x < 0 or y < 0 or x > 255 or y > 255:
		return
	var i := (y * 256 + x) * 3
	for j in 3:
		data[i + j] = mini(255, int(data[i + j] * k))

func fill(r: Rect2i, c: Color, grain := 0.0) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var n := rng.randf_range(-grain, grain) if grain > 0.0 else 0.0
			px(x, y, Color(c.r + n, c.g + n, c.b + n))

func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			px(i, j, c)

func dim(x: int, y: int, w: int, h: int, k: float) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			shade(i, j, k)

## Soft elliptical shading, strongest in the middle.
func blot(cx: float, cy: float, rx: float, ry: float, k: float) -> void:
	for j in range(int(cy - ry), int(cy + ry) + 1):
		for i in range(int(cx - rx), int(cx + rx) + 1):
			var d := Vector2((i - cx) / rx, (j - cy) / ry).length()
			if d < 1.0:
				shade(i, j, lerpf(k, 1.0, d * d))

func oval(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for j in range(int(cy - ry), int(cy + ry) + 1):
		for i in range(int(cx - rx), int(cx + rx) + 1):
			if Vector2((i - cx) / rx, (j - cy) / ry).length_squared() <= 1.0:
				px(i, j, c)

## Wandering crease, a dark line with a light edge under it.
func fold(x: float, y: float, dx: float, dy: float, n: int, r: Rect2i) -> void:
	for i in n:
		var p := Vector2i(int(x), int(y))
		if r.has_point(p):
			shade(p.x, p.y, 0.87)
			shade(p.x, p.y + 1, 1.07)
		x += dx + rng.randf_range(-0.4, 0.4)
		y += dy + rng.randf_range(-0.3, 0.3)

func image() -> Image:
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, data)
	im.generate_mipmaps()
	return im

## Texture for a look (main thread). Uses the pre-painted image when the worker got there first.
static func paint(look: Dictionary) -> ImageTexture:
	var key := str(look)
	if not _textures.has(key):
		if _textures.size() > 200:
			_textures.clear()
		_textures[key] = ImageTexture.create_from_image(_image_for(look, key))
	return _textures[key]

static func _image_for(look: Dictionary, key: String) -> Image:
	_lock.lock()
	var im: Image = _cache.get(key)
	_lock.unlock()
	if im == null:
		im = _render(look)
		_lock.lock()
		_cache[key] = im
		_lock.unlock()
	return im

## Paints the given looks in the background.
static func prewarm(looks: Array) -> void:
	if _thread != null:
		return
	_stop = false
	_thread = Thread.new()
	_thread.start(func():
		for look in looks:
			if _stop:
				return
			_image_for(look, str(look)))

static func shutdown() -> void:
	if _thread != null:
		_stop = true
		_thread.wait_to_finish()
		_thread = null

static func _render(look: Dictionary) -> Image:
	var p := SkinPaint.new()
	p.rng.seed = hash(str(look))
	var skin := Color(look.get("skin", "8a5a3c"))
	var top := Color(look.get("top", "2a7a4a"))
	var pants := Color(look.get("pants", "2b3548"))
	var shoes := Color(look.get("shoes", "e8e4da"))
	var hair := Color(look.get("hair", "14100e"))
	var accent := Color(look.get("accent", "d8b23a"))
	var cut: String = look.get("cut", "tee")
	var style: String = look.get("style", "cap")
	var female: bool = look.get("female", false)
	p._face(skin, hair, style, female, look.get("beard", false))
	p._torso(skin, top, accent, cut, female)
	if look.get("chain", look.get("style", "cap") in ["bandana", "cap"] and not female):
		for i in 33:
			var f := (i - 16) / 16.0
			p.oval(TORSO.position.x + 64 + f * 17.0, 4.0 + (1.0 - f * f) * 24.0, 1.3, 1.3, Color(0.95, 0.76, 0.25))
	p._legs(skin, pants, look.get("shorts", false))
	p._arms(skin, top, cut, look.get("tattoo", false))
	p._shoe(shoes, accent)
	p.fill(SKIN, skin, 0.015)
	p.fill(HAIR, hair, 0.05)
	p.fill(ACCENT, accent, 0.04)
	p.fill(TOP, top, 0.03)
	for r in [ACCENT, TOP]:
		for y in range(r.position.y + 3, r.end.y, 7):
			p.dim(r.position.x, y, r.size.x, 1, 0.86)
	return p.image()

## u runs ear to ear with the face in the middle; v = 0 crown, 96 chin.
func _face(skin: Color, hair: Color, style: String, female: bool, beard: bool) -> void:
	fill(HEAD, skin, 0.022)
	# modelling: eye sockets, cheek hollows, under-nose and under-chin shadow
	for sx in [-1.0, 1.0]:
		var ex: float = 64.0 + sx * 10.5
		blot(ex, 47, 9, 6, 0.74)
		blot(64.0 + sx * 19.0, 66, 9, 12, 0.86)
		blot(64.0 + sx * 33.0, 52, 6, 14, 0.82)
		# eye white, iris, lids, brow
		oval(ex, 48, 5.2, 2.6, Color(0.88, 0.85, 0.8))
		oval(ex - sx * 0.3, 48, 2.3, 2.5, Color(0.22, 0.12, 0.06))
		px(int(ex), 48, Color(0.02, 0.01, 0.01))
		px(int(ex) - 1, 47, Color(0.85, 0.85, 0.85))
		for i in range(-6, 6):
			var lid := int(absf(i) * absf(i) * 0.07)
			px(int(ex) + i, 45 + lid, skin.darkened(0.55 if not female else 0.8))
			if female:
				px(int(ex) + i, 46 + lid, skin.darkened(0.75))
			var by := 41 + lid / 2 - (1 if female else 0)
			px(int(ex) + i, by, hair)
			if not female:
				px(int(ex) + i, by + 1, hair.lerp(skin, 0.3))
	# nose bridge and nostrils
	for y in range(46, 63):
		shade(60, y, 0.87)
		shade(64, y, 1.1)
		shade(65, y, 1.1)
		shade(68, y, 0.87)
	blot(64, 65, 7, 3, 0.7)
	px(61, 64, skin.darkened(0.6))
	px(67, 64, skin.darkened(0.6))
	# mouth
	var lip := skin.lerp(Color(0.62, 0.16, 0.2), 0.62 if female else 0.3)
	for i in range(-8, 9):
		var h := int(round(3.0 * (1.0 - pow(i / 8.5, 2.0))))
		for j in range(-h + 1, h):
			px(64 + i, 73 + j, lip.darkened(0.25) if j < 0 else lip.lightened(0.08))
		px(64 + i, 73, skin.darkened(0.62))
	blot(64, 80, 9, 3, 0.85)
	if beard:
		for y in range(64, 92):
			for x in range(38, 91):
				var d := Vector2((x - 64) / 27.0, (y - 82) / 17.0).length()
				if d < 1.0 and not (absi(x - 64) < 9 and absi(y - 73) < 4) and rng.randf() < 0.82 * (1.0 - d * d * 0.6):
					px(x, y, hair.lerp(skin, rng.randf() * 0.35))
	dim(0, 88, 128, 8, 0.82)
	# hairline: scalp, sideburns and the back of the head
	if style != "bald":
		for x in 128:
			var front := absf(x - 64.0)
			var line := 22.0
			if front > 26.0:
				line = 34.0 + (front - 26.0) * 0.2
			if front > 36.0:
				line = 58.0 + (front - 36.0) * 0.8
			if female:
				line = maxf(line, 30.0 if front > 24.0 else 20.0)
				if front > 30.0:
					line = 90.0
			for y in int(minf(line + rng.randf_range(-1.5, 1.5), 92.0)):
				px(x, y, hair.lightened(rng.randf() * 0.14))
	else:
		blot(64, 10, 24, 12, 1.14)

func _torso(skin: Color, top: Color, accent: Color, cut: String, female: bool) -> void:
	var r := TORSO
	var x0 := r.position.x
	var cx := x0 + 64
	fill(r, top, 0.02)
	# side shading and chest modelling
	for x in range(x0, x0 + 128):
		var k := 1.0 - 0.2 * pow(absf(x - cx) / 64.0, 2.0)
		for y in range(r.position.y, r.end.y):
			shade(x, y, k)
	for sx in [-1.0, 1.0]:
		blot(cx + sx * 16.0, 50, 17, 9, 0.84 if not female else 0.78)
		blot(cx + sx * 15.0, 34, 14, 12, 1.1)
		blot(cx + sx * 27.0, 24, 9, 14, 0.8)  # armpits
		fold(cx + sx * 30, 34, -sx * 0.9, 1.1, 24, r)
		fold(cx + sx * 24, 96, -sx * 1.0, 0.35, 20, r)
	for i in 7:
		fold(x0 + rng.randi_range(8, 112), rng.randi_range(84, 116), rng.randf_range(0.6, 1.0), rng.randf_range(-0.25, 0.25), rng.randi_range(8, 22), r)
	# v runs neck (0) to waist (128)
	match cut:
		"tank":
			for y in range(0, 44):
				var w := 17 - int(pow(y / 44.0, 3.0) * 10.0)
				for i in range(-w, w + 1):
					px(cx + i, y, skin.darkened(0.04 if y < 38 else 0.1))
				px(cx - w - 1, y, top.darkened(0.3))
				px(cx + w + 1, y, top.darkened(0.3))
			for side in [-1, 1]:  # bare shoulders, right round to the back
				for y in range(0, 36):
					for i in range(28 + y / 5, 65):
						px(cx + side * i, y, skin.darkened(0.05))
		"jacket", "hoodie":
			if cut == "jacket":
				for y in range(0, 128):  # open front over a light undershirt
					var w := maxi(5, 16 - y / 5)
					for i in range(-w, w + 1):
						px(cx + i, y, Color(0.86, 0.84, 0.78).darkened(0.14 if absi(i) > w - 3 else 0.0))
					rect(cx - w - 3, y, 3, 1, top.darkened(0.35))
					rect(cx + w + 1, y, 3, 1, top.lightened(0.12))
				for side in [-1, 1]:
					for y in range(4, 34):
						rect(cx + side * (15 - y / 5) + (0 if side > 0 else -9 + y / 5), y, maxi(1, 9 - y / 5), 1, top.lightened(0.16))
			else:
				for i in range(-20, 21):  # hood opening and kangaroo pocket
					var y := 4 + int(pow(1.0 - absf(i) / 20.0, 1.0) * 18.0)
					rect(cx + i, y, 1, 3, top.darkened(0.4))
				for side in [-4, 3]:
					rect(cx + side, 20, 2, 22, Color(0.85, 0.83, 0.78))
				rect(cx - 26, 88, 52, 2, top.darkened(0.35))
				for y in range(88, 112):
					px(cx - 26 - (y - 88) / 4, y, top.darkened(0.35))
					px(cx + 26 + (y - 88) / 4, y, top.darkened(0.35))
		"robe":
			for y in range(0, 128):
				rect(cx - 6, y, 12, 1, accent if (y / 6) % 3 else Color(0.12, 0.2, 0.55))
			for i in range(-34, 35):
				var y := 6 + int((1.0 - pow(i / 34.0, 2.0)) * 22.0)
				rect(cx + i, y, 1, 4, accent)
				rect(cx + i, y + 5, 1, 2, Color(0.15, 0.6, 0.55))
		"uniform":
			rect(cx - 1, 6, 2, 122, top.darkened(0.45))
			for y in range(22, 120, 17):
				oval(cx + 0.5, y, 2.0, 2.0, Color(0.75, 0.75, 0.78))
			for side in [-28, 12]:
				rect(cx + side, 40, 17, 2, top.darkened(0.4))
				rect(cx + side, 40, 1, 18, top.darkened(0.3))
				rect(cx + side + 16, 40, 1, 18, top.darkened(0.3))
			oval(cx - 20, 30, 5, 6, Color(0.86, 0.72, 0.3))
		_:
			for i in range(-14, 15):  # ribbed crew neck
				var y := int((1.0 - pow(i / 14.0, 2.0)) * 11.0)
				rect(cx + i, 0, 1, y, skin.darkened(0.1))
				rect(cx + i, y, 1, 3, top.darkened(0.28))
			# chest print: a ring of seven around a disc, or a band of colour
			if rng.randf() < 0.6:
				oval(cx, 54, 9, 9, accent)
				oval(cx, 54, 5, 5, top)
				oval(cx, 54, 2.5, 2.5, accent)
				for i in 7:
					var a := TAU * i / 7.0 - PI * 0.5
					oval(cx + cos(a) * 15.0, 54 + sin(a) * 15.0, 2.2, 2.2, accent)
			else:
				rect(cx - 56, 46, 112, 7, accent)
				rect(cx - 56, 56, 112, 3, accent)
	dim(x0, 122, 128, 6, 0.72)  # hem

## v runs hip (0) to ankle (160); the front of the leg is in the middle.
func _legs(skin: Color, pants: Color, shorts: bool) -> void:
	var r := LEG
	var y0 := r.position.y
	fill(r, pants, 0.035)
	for x in range(0, 128):
		var k := 1.0 - 0.22 * pow(absf(x - 64) / 64.0, 2.0)
		for y in range(y0, y0 + 160):
			shade(x, y, k)
	blot(64, y0 + 40, 24, 34, 1.16)  # worn thigh and shin
	blot(64, y0 + 112, 18, 30, 1.1)
	for i in 8:  # knee and ankle creases
		fold(rng.randi_range(30, 70), y0 + rng.randi_range(70, 90), 1.1, rng.randf_range(-0.2, 0.2), rng.randi_range(12, 34), r)
		fold(rng.randi_range(20, 80), y0 + rng.randi_range(136, 156), 1.1, rng.randf_range(-0.35, 0.35), rng.randi_range(10, 30), r)
	for x in [32, 96]:  # stitched side seams
		for y in range(y0, y0 + 160):
			shade(x, y, 0.68)
			if y % 3 != 0:
				shade(x + 2, y, 1.25)
	rect(0, y0, 128, 3, pants.darkened(0.45))
	for i in range(0, 26):  # front pockets and fly
		px(40 + i / 2, y0 + 4 + i, pants.darkened(0.45))
		px(88 - i / 2, y0 + 4 + i, pants.darkened(0.45))
	for y in range(y0, y0 + 26):
		px(64, y, pants.darkened(0.4))
	for x in [4, 108]:  # back pockets
		for y in [y0 + 14, y0 + 36]:
			rect(x, y, 16, 1, pants.darkened(0.45))
	if shorts:
		for y in range(y0 + 82, y0 + 160):
			for x in range(0, 128):
				px(x, y, skin.darkened(0.06 + 0.18 * pow(absf(x - 64) / 64.0, 2.0)))
		rect(0, y0 + 79, 128, 4, pants.darkened(0.3))
		rect(0, y0 + 146, 128, 14, Color(0.9, 0.9, 0.86))  # socks
		rect(0, y0 + 149, 128, 2, pants)
	else:
		dim(0, y0 + 154, 128, 6, 0.75)

## v runs shoulder (0) to wrist (128).
func _arms(skin: Color, top: Color, cut: String, tattoo: bool) -> void:
	var r := ARM
	var x0 := r.position.x
	var y0 := r.position.y
	fill(r, skin, 0.015)
	for x in range(x0, x0 + 64):
		var k := 1.0 - 0.18 * pow(absf(x - x0 - 32) / 32.0, 2.0)
		for y in range(y0, y0 + 128):
			shade(x, y, k)
	blot(x0 + 32, y0 + 34, 15, 24, 1.12)
	blot(x0 + 32, y0 + 66, 14, 6, 0.86)
	if tattoo:
		for i in 60:
			var a := rng.randf() * TAU
			oval(x0 + 32 + cos(a) * rng.randf() * 17.0, y0 + 88 + sin(a) * rng.randf() * 22.0, 1.6, 1.6, skin.lerp(Color(0.06, 0.2, 0.22), 0.65))
	var sleeve := 0
	match cut:
		"tee": sleeve = 58
		"jacket", "hoodie", "uniform", "mask": sleeve = 122
		"robe": sleeve = 122
	if sleeve > 0:
		for y in range(y0, y0 + sleeve):
			for x in range(x0, x0 + 64):
				px(x, y, top.darkened(0.2 * pow(absf(x - x0 - 32) / 32.0, 2.0) + rng.randf() * 0.03))
		rect(x0, y0 + sleeve - 4, 64, 4, top.darkened(0.32))
		for i in 6:
			fold(x0 + rng.randi_range(4, 30), y0 + rng.randi_range(20, maxi(24, sleeve - 8)), 1.0, rng.randf_range(-0.3, 0.3), rng.randi_range(10, 28), r)

## v = 0 top of the shoe, 64 the sole; toe in the middle of u.
func _shoe(shoes: Color, accent: Color) -> void:
	var r := SHOE
	var x0 := r.position.x
	var y0 := r.position.y
	fill(r, shoes, 0.02)
	rect(x0, y0 + 46, 64, 18, Color(0.82, 0.8, 0.75))  # sole
	rect(x0, y0 + 46, 64, 2, shoes.darkened(0.45))
	rect(x0, y0 + 60, 64, 4, Color(0.18, 0.16, 0.15))
	for i in 5:  # laces
		rect(x0 + 24, y0 + 6 + i * 6, 16, 2, shoes.darkened(0.5) if shoes.get_luminance() > 0.5 else Color(0.85, 0.85, 0.82))
	for x in range(x0, x0 + 64):  # side stripe
		var y := y0 + 34 - int(absf(x - x0 - 32) * 0.45)
		rect(x, y, 1, 4, accent)
