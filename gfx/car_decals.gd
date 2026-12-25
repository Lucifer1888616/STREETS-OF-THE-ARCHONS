class_name CarDecals
extends RefCounted
## One painted 256 x 256 sheet of small car parts: grilles, lenses, number plates, badges.

const GRILLE_BARS := Rect2(0, 0, 128, 40)
const GRILLE_MESH := Rect2(128, 0, 128, 40)
const GRILLE_SPLIT := Rect2(0, 40, 128, 40)
const HEAD_ROUND := Rect2(128, 40, 64, 32)   # twin round lamps
const HEAD_SQUARE := Rect2(192, 40, 64, 32)
const TAIL_BAR := Rect2(0, 80, 64, 32)
const TAIL_ROUND := Rect2(64, 80, 64, 32)
const TAIL_TALL := Rect2(128, 80, 32, 64)
const BADGE := Rect2(160, 80, 32, 32)
const PLATES := 6                            # 96 x 32 each, from y = 144

const FONT := {"A": "010101111101101", "B": "110101110101110", "E": "111100110100111", "H": "101101111101101",
	"I": "111010010010111", "T": "111010010010010", "C": "011100100100011", "O": "010101101101010",
	"W": "101101111111101",
	"K": "101101110101101", "M": "101111111101101", "N": "110101101101101", "P": "110101110100100",
	"R": "110101110101101", "S": "011100010001110", "V": "101101101101010", "X": "101101010101101",
	"0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010",
	"8": "111101111101111", "9": "111101111001110", "-": "000000111000000"}

static var _tex: ImageTexture
static var _matte: ShaderMaterial
static var _lit: ShaderMaterial

static func matte() -> ShaderMaterial:
	if _matte == null:
		_matte = Mats.textured(texture())
	return _matte

## Lenses keep a little glow of their own.
static func lit() -> ShaderMaterial:
	if _lit == null:
		_lit = Mats.textured(texture())
		_lit.set_shader_parameter("glow", 0.6)
	return _lit

static func plate(i: int) -> Rect2:
	var k := posmod(i, PLATES)
	return Rect2((k % 2) * 96, 144 + (k / 2) * 32, 96, 32)

## Textured quad, corners counter-clockwise from bottom-left as seen from outside.
static func quad(k: MeshKit, mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2) -> void:
	var st := k._tool(mat)
	var n := (b - a).cross(d - a).normalized()
	var uv := [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.position.y)]
	var v := [a, b, c, d]
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_normal(n)
		st.set_uv((uv[i] as Vector2) / 256.0)
		st.set_color(Color.WHITE)
		st.add_vertex(v[i])

## Panel facing forward (dir -1) or backward (dir +1), centred on c.
static func face(k: MeshKit, mat: Material, c: Vector3, w: float, h: float, dir: float, r: Rect2) -> void:
	var x := Vector3(-dir * -w * 0.5, 0, 0)
	var y := Vector3(0, h * 0.5, 0)
	quad(k, mat, c - x - y, c + x - y, c + x + y, c - x + y, r)

static func texture() -> ImageTexture:
	if _tex != null:
		return _tex
	var im := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var chrome := Color(0.82, 0.84, 0.88)
	var black := Color(0.05, 0.05, 0.06)
	var fill := func(x: int, y: int, w: int, h: int, c: Color) -> void: im.fill_rect(Rect2i(x, y, w, h), c)
	var disc := func(cx: int, cy: int, r: int, c: Color) -> void:
		for y in range(-r, r + 1):
			var w := int(sqrt(float(r * r - y * y)))
			im.fill_rect(Rect2i(cx - w, cy + y, w * 2 + 1, 1), c)
	# grilles
	for x0 in [0, 128]:
		fill.call(x0, 0, 128, 40, chrome)
		fill.call(x0 + 3, 3, 122, 34, black)
	for y in range(7, 34, 6):
		fill.call(3, y, 122, 2, chrome.darkened(0.2))
	fill.call(61, 3, 6, 34, chrome)
	for x in range(134, 250, 7):
		for y in range(6, 34, 6):
			fill.call(x + (y / 6 % 2) * 3, y, 3, 2, chrome.darkened(0.4))
	fill.call(0, 40, 128, 40, chrome)
	fill.call(3, 43, 122, 34, black)
	for x in range(7, 122, 8):
		fill.call(x, 43, 2, 34, chrome.darkened(0.15))
	fill.call(54, 40, 20, 40, chrome)
	# headlights: ringed round pairs, and faceted rectangles
	fill.call(128, 40, 64, 32, chrome.darkened(0.3))
	for cx in [144, 176]:
		disc.call(cx, 56, 14, chrome)
		disc.call(cx, 56, 11, Color(0.86, 0.86, 0.78))
		disc.call(cx - 3, 52, 4, Color(1, 1, 0.96))
		for x in range(cx - 9, cx + 10, 4):
			fill.call(x, 49, 1, 15, Color(0.7, 0.72, 0.68))
	fill.call(192, 40, 64, 32, chrome)
	fill.call(195, 43, 58, 26, Color(0.9, 0.9, 0.82))
	for x in range(198, 252, 5):
		fill.call(x, 43, 1, 26, Color(0.68, 0.7, 0.66))
	fill.call(236, 43, 16, 26, Color(1.0, 0.62, 0.1))
	disc.call(212, 56, 8, Color(1, 1, 0.95))
	# taillights
	var red := Color(0.72, 0.04, 0.03)
	fill.call(0, 80, 64, 32, chrome.darkened(0.2))
	fill.call(3, 83, 58, 26, red)
	fill.call(42, 83, 19, 26, Color(0.95, 0.5, 0.05))
	fill.call(30, 83, 10, 26, Color(0.9, 0.9, 0.86))
	for y in range(86, 108, 4):
		fill.call(3, y, 58, 1, Color(0.35, 0.0, 0.0))
	fill.call(64, 80, 64, 32, black)
	for cx in [80, 112]:
		disc.call(cx, 96, 14, chrome.darkened(0.2))
		disc.call(cx, 96, 11, red)
		disc.call(cx, 96, 5, red.lightened(0.3))
	fill.call(128, 80, 32, 64, chrome.darkened(0.2))
	fill.call(131, 83, 26, 34, red)
	fill.call(131, 119, 26, 11, Color(0.95, 0.5, 0.05))
	fill.call(131, 132, 26, 9, Color(0.9, 0.9, 0.86))
	# badge: seven points round a disc
	fill.call(160, 80, 32, 32, chrome.darkened(0.45))
	disc.call(176, 96, 14, chrome)
	disc.call(176, 96, 11, Color(0.1, 0.18, 0.5))
	disc.call(176, 96, 4, Color(0.95, 0.75, 0.2))
	for i in 7:
		var a := TAU * i / 7.0 - PI * 0.5
		disc.call(176 + int(cos(a) * 8.0), 96 + int(sin(a) * 8.0), 1, Color(0.95, 0.75, 0.2))
	# number plates
	var plates := [["AMENTI", "HAPI-7", Color(0.93, 0.9, 0.72)], ["AMENTI", "SNX-482", Color(0.92, 0.92, 0.9)],
		["CROWN", "VK-0666", Color(0.75, 0.68, 0.9)], ["AMENTI", "MSK-19", Color(0.93, 0.9, 0.72)],
		["HAVEN", "AB-3051", Color(0.95, 0.72, 0.3)], ["AMENTI", "RBK-204", Color(0.92, 0.92, 0.9)]]
	for i in PLATES:
		var r := plate(i)
		var x0 := int(r.position.x)
		var y0 := int(r.position.y)
		var bg: Color = plates[i][2]
		fill.call(x0, y0, 96, 32, black)
		fill.call(x0 + 2, y0 + 2, 92, 28, bg)
		_word(im, plates[i][0], x0 + 48, y0 + 4, 1, Color(0.55, 0.1, 0.1))
		_word(im, plates[i][1], x0 + 48, y0 + 12, 3, Color(0.08, 0.1, 0.25))
	im.generate_mipmaps()
	_tex = ImageTexture.create_from_image(im)
	return _tex

static func _word(im: Image, text: String, cx: int, y: int, size: int, col: Color) -> void:
	var x := cx - (text.length() * 4 - 1) * size / 2
	for ch in text:
		var bits: String = FONT.get(ch, "111111111111111")
		for i in 15:
			if bits[i] == "1":
				im.fill_rect(Rect2i(x + (i % 3) * size, y + (i / 3) * size, size, size), col)
		x += 4 * size
