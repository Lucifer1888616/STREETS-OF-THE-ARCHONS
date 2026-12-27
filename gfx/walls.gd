class_name Walls
extends RefCounted
## 256 x 256 building textures: one tile is one storey with two bays. Variants keep streets varied.

const KINDS := ["stucco", "brick", "concrete", "glass", "shop"]
const VARIANTS := 3
const ACCENTS := [Color(0.86, 0.23, 0.16), Color(0.96, 0.72, 0.12), Color(0.12, 0.32, 0.66), Color(0.1, 0.55, 0.45), Color(0.93, 0.9, 0.8)]

var data := PackedByteArray()
var lit := PackedByteArray()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	data.resize(256 * 256 * 3)
	lit.resize(256 * 256 * 3)

func _put(buf: PackedByteArray, i: int, c: Color) -> void:
	buf[i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
	buf[i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
	buf[i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)

func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(maxi(y, 0), mini(y + h, 256)):
		for i in range(maxi(x, 0), mini(x + w, 256)):
			_put(data, (j * 256 + i) * 3, c)

## Night-time light map.
func glow(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(maxi(y, 0), mini(y + h, 256)):
		for i in range(maxi(x, 0), mini(x + w, 256)):
			_put(lit, (j * 256 + i) * 3, c)

func dim(x: int, y: int, w: int, h: int, k: float) -> void:
	for j in range(maxi(y, 0), mini(y + h, 256)):
		for i in range(maxi(x, 0), mini(x + w, 256)):
			var p := (j * 256 + i) * 3
			for n in 3:
				data[p + n] = mini(255, int(data[p + n] * k))

func grain(base: Color, amount: float) -> void:
	for y in 256:
		for x in 256:
			var n := rng.randf_range(-amount, amount)
			_put(data, (y * 256 + x) * 3, Color(base.r + n, base.g + n, base.b + n))

## Soft blotches of damp, patched render and soot.
func weather(count: int) -> void:
	for i in count:
		var cx := rng.randi_range(0, 255)
		var cy := rng.randi_range(0, 255)
		var rx := rng.randi_range(8, 34)
		var ry := rng.randi_range(6, 24)
		var k := rng.randf_range(0.88, 1.07)
		for y in range(-ry, ry):
			var w := int(rx * sqrt(1.0 - float(y * y) / float(ry * ry)))
			dim(cx - w, cy + y, w * 2, 1, k)
	for i in 14:  # rain streaks
		var x := rng.randi_range(0, 255)
		dim(x, rng.randi_range(0, 120), rng.randi_range(1, 3), rng.randi_range(30, 130), 0.93)

func _image(buf: PackedByteArray) -> Image:
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, buf)
	im.generate_mipmaps()
	return im

static func paint(kind: String, variant: int) -> Array:
	var w := Walls.new()
	w.rng.seed = hash(kind) + variant * 7919
	match kind:
		"glass":
			w._curtain_wall(variant)
		"shop":
			w._storefront(variant)
		_:
			w._masonry(kind, variant)
	var tex := ImageTexture.create_from_image(w._image(w.data))
	return [tex, ImageTexture.create_from_image(w._image(w.lit))]

func _masonry(kind: String, variant: int) -> void:
	var base: Color = {"stucco": Color(0.79, 0.69, 0.53), "brick": Color(0.52, 0.26, 0.18), "concrete": Color(0.58, 0.57, 0.54)}[kind]
	if kind == "brick" and variant == 2:
		base = Color(0.62, 0.42, 0.26)
	grain(base, 0.035)
	if kind == "brick":
		var mortar := base.lightened(0.34)
		for row in 21:
			var y := row * 12
			rect(0, y, 256, 2, mortar)
			var x := (row % 2) * 13
			while x < 256:
				rect(x, y, 2, 12, mortar)
				if rng.randf() < 0.3:
					dim(x + 2, y + 2, 24, 10, rng.randf_range(0.78, 1.18))
				x += 26
	elif kind == "concrete":
		for y in [0, 128]:
			dim(0, y, 256, 2, 0.75)
		for x in [0, 128]:
			dim(x, 0, 2, 256, 0.78)
		for y in [20, 108, 148, 236]:
			for x in [14, 114, 142, 242]:
				rect(x, y, 4, 4, base.darkened(0.35))
	weather(16)
	# string course at the top of the storey, plinth shadow below
	rect(0, 0, 256, 7, base.lightened(0.22))
	rect(0, 7, 256, 5, base.darkened(0.32))
	var frame := Color(0.9, 0.87, 0.78) if kind != "brick" else Color(0.76, 0.72, 0.64)
	if variant == 1:
		frame = Color(0.3, 0.42, 0.38)
	for x in [30, 158]:
		_window(x, 56, 68, 122, frame, base, variant)

## A sash window with the odds and ends people put in them.
func _window(x: int, y: int, w: int, h: int, frame: Color, base: Color, variant: int) -> void:
	if variant == 2:  # stone lintel and sill
		rect(x - 12, y - 20, w + 24, 16, base.lightened(0.3))
		dim(x - 12, y - 6, w + 24, 3, 0.7)
	rect(x - 7, y - 8, w + 14, 9, frame)
	rect(x - 4, y - 2, w + 8, h + 5, frame.darkened(0.15))
	rect(x - 11, y + h + 1, w + 22, 9, frame)
	dim(x - 9, y + h + 10, w + 18, 9, 0.7)
	var on := rng.randf() < 0.68
	var warm := Color(0.95, 0.74, 0.4) if rng.randf() < 0.75 else Color(0.55, 0.68, 0.92)
	for j in h - 2:
		var t := float(j) / h
		rect(x, y + 1 + j, w, 1, Color(0.1, 0.15, 0.22).lerp(Color(0.36, 0.48, 0.6), maxf(0.0, 1.0 - t * 1.8)))
	if on:
		glow(x, y + 1, w, h - 2, warm)
	for i in 30:  # sky reflected across the pane
		rect(x + 8 + i, y + h / 2 + 10 - i, 5, 1, Color(0.46, 0.57, 0.68))
	var dressing := rng.randi() % 4
	var cloth: Color = [Color(0.7, 0.2, 0.18), Color(0.85, 0.8, 0.62), Color(0.25, 0.4, 0.55), Color(0.35, 0.45, 0.25)][rng.randi() % 4]
	if dressing == 0:  # drawn curtains
		var cw := rng.randi_range(12, 26)
		for side in [x, x + w - cw]:
			rect(side, y + 1, cw, h - 2, cloth)
			for i in range(3, cw, 6):
				dim(side + i, y + 1, 2, h - 2, 0.78)
			glow(side, y + 1, cw, h - 2, warm.darkened(0.55))
	elif dressing == 1:  # a blind part way down
		var bh := rng.randi_range(20, h - 30)
		rect(x, y + 1, w, bh, Color(0.86, 0.83, 0.74))
		for i in range(4, bh, 8):
			rect(x, y + 1 + i, w, 2, Color(0.66, 0.63, 0.55))
		glow(x, y + 1, w, bh, warm.darkened(0.4))
	elif dressing == 2 and variant != 2:  # a window box
		rect(x - 2, y + h - 12, w + 4, 12, Color(0.45, 0.28, 0.18))
		for i in 16:
			rect(x + i * (w / 16), y + h - 20 + rng.randi_range(0, 6), 4, 9, Color(0.2, 0.45, 0.18) if i % 3 else Color(0.85, 0.3, 0.35))
	# glazing bars
	rect(x + w / 2 - 2, y, 4, h, frame)
	rect(x, y + h / 2 - 2, w, 4, frame)
	glow(x + w / 2 - 2, y, 4, h, Color.BLACK)
	glow(x, y + h / 2 - 2, w, 4, Color.BLACK)
	if rng.randf() < 0.22:  # air conditioner hung out below
		rect(x + 12, y + h - 26, 44, 30, Color(0.72, 0.73, 0.72))
		for i in range(6, 40, 6):
			rect(x + 12 + i, y + h - 22, 3, 22, Color(0.3, 0.32, 0.34))
		dim(x + 16, y + h + 6, 36, 30, 0.82)
		glow(x + 12, y + h - 26, 44, 30, Color.BLACK)
	elif variant == 1 and rng.randf() < 0.4:  # iron bars
		for i in range(6, w, 12):
			rect(x + i, y, 3, h, Color(0.12, 0.12, 0.13))
			glow(x + i, y, 3, h, Color.BLACK)

func _curtain_wall(variant: int) -> void:
	var base: Color = [Color(0.2, 0.31, 0.4), Color(0.24, 0.34, 0.3), Color(0.36, 0.3, 0.24)][variant]
	grain(base, 0.02)
	for x in range(0, 256, 64):
		for y in range(0, 256, 64):
			var k := rng.randf_range(-0.04, 0.2)
			for j in 56:
				rect(x + 3, y + 3 + j, 58, 1, base.lightened(maxf(0.0, k + 0.16 * (1.0 - j / 40.0))))
			if rng.randf() < 0.4:
				glow(x + 3, y + 3, 58, 56, Color(0.9, 0.82, 0.56).darkened(rng.randf() * 0.4))
			for i in 34:
				rect(x + 8 + i, y + 48 - i, 4, 1, base.lightened(0.35))
		rect(x, 0, 3, 256, base.darkened(0.45))
	for y in range(0, 256, 64):
		rect(0, y, 256, 3, base.darkened(0.45))
		rect(0, y + 59, 256, 5, base.darkened(0.25))

## Display windows with shelves and goods, a glazed door and a stall riser.
func _storefront(variant: int) -> void:
	var base: Color = [Color(0.66, 0.5, 0.4), Color(0.42, 0.52, 0.5), Color(0.55, 0.36, 0.34)][variant]
	grain(base, 0.03)
	weather(8)
	var frame: Color = [Color(0.2, 0.14, 0.12), Color(0.8, 0.8, 0.76), Color(0.12, 0.2, 0.3)][variant]
	rect(0, 40, 256, 40, base.darkened(0.25))
	for x in range(0, 256, 24):  # striped transom
		rect(x, 46, 12, 28, base.lightened(0.2))
	var goods := [Color(0.82, 0.25, 0.2), Color(0.2, 0.55, 0.5), Color(0.92, 0.72, 0.2), Color(0.38, 0.36, 0.76), Color(0.82, 0.82, 0.76), Color(0.3, 0.55, 0.2)]
	for bay in [[14, 94], [148, 94]]:
		var x: int = bay[0]
		var w: int = bay[1]
		for j in 134:
			var c := Color(0.64, 0.5, 0.3).darkened(j / 270.0)
			glow(x, 94 + j, w, 1, c)
			rect(x, 94 + j, w, 1, Color(0.12, 0.2, 0.26).lerp(Color(0.34, 0.46, 0.56), maxf(0.0, 1.0 - j / 50.0)))
		for shelf in [146, 188, 224]:
			rect(x, shelf, w, 4, Color(0.46, 0.31, 0.18))
			glow(x, shelf, w, 4, Color(0.2, 0.12, 0.06))
			var gx := x + 5
			while gx < x + w - 16:
				var gw := rng.randi_range(7, 17)
				var gh := rng.randi_range(12, 32)
				var c: Color = goods[rng.randi() % goods.size()]
				rect(gx, shelf - gh, gw, gh, c.darkened(0.2))
				rect(gx + 2, shelf - gh + 3, gw - 4, 4, c.lightened(0.45))
				glow(gx, shelf - gh, gw, gh, c.darkened(0.45))
				gx += gw + rng.randi_range(3, 9)
		for i in 60:  # reflection
			rect(x + 10 + i, 170 - i, 7, 1, Color(0.42, 0.54, 0.66))
		for fx in [x - 5, x + w / 2 - 3, x + w]:
			rect(fx, 90, 6, 140, frame)
			glow(fx, 90, 6, 140, Color.BLACK)
		rect(x - 5, 88, w + 11, 7, frame)
		# taped-up posters
		if rng.randf() < 0.8:
			var px := x + rng.randi_range(6, w - 34)
			var col: Color = goods[rng.randi() % goods.size()]
			rect(px, 108, 28, 36, Color(0.92, 0.9, 0.82))
			rect(px + 4, 112, 20, 14, col)
			for i in 3:
				rect(px + 4, 130 + i * 4, 20, 2, Color(0.2, 0.2, 0.22))
		rect(x - 5, 228, w + 11, 28, frame.lightened(0.12))
		glow(x - 5, 228, w + 11, 28, Color.BLACK)
	rect(110, 90, 36, 166, frame)
	glow(110, 90, 36, 166, Color.BLACK)
	rect(115, 98, 26, 96, Color(0.2, 0.3, 0.38))
	glow(115, 98, 26, 96, Color(0.46, 0.35, 0.2))
	rect(119, 120, 18, 10, Color(0.9, 0.2, 0.2))  # open sign
	rect(135, 176, 4, 14, Color(0.9, 0.76, 0.3))
