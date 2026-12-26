class_name Walls
extends RefCounted
## Building faces as geometric compositions: flat fields, inked shapes, a few loud panes.
## One 256 x 256 tile is one storey with two bays.

const KINDS := ["stucco", "brick", "concrete", "glass", "shop"]
const VARIANTS := 3
const INK := Color(0.08, 0.06, 0.13)
const ACCENTS := [Color(0.86, 0.23, 0.16), Color(0.96, 0.72, 0.12), Color(0.12, 0.32, 0.66), Color(0.1, 0.55, 0.45), Color(0.93, 0.9, 0.8)]
const FIELDS := {
	"stucco": [Color(0.9, 0.85, 0.72), Color(0.89, 0.66, 0.26), Color(0.8, 0.42, 0.28)],
	"brick": [Color(0.74, 0.25, 0.18), Color(0.5, 0.14, 0.25), Color(0.68, 0.36, 0.14)],
	"concrete": [Color(0.42, 0.5, 0.66), Color(0.62, 0.64, 0.66), Color(0.45, 0.6, 0.5)],
	"glass": [Color(0.13, 0.3, 0.55), Color(0.06, 0.42, 0.42), Color(0.34, 0.18, 0.5)],
	"shop": [Color(0.16, 0.12, 0.2), Color(0.85, 0.82, 0.7), Color(0.12, 0.24, 0.3)],
}

static func paint(kind: String, variant: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + variant * 7919
	var field: Color = FIELDS[kind][variant]
	var im := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var lit := Image.create(256, 256, false, Image.FORMAT_RGB8)
	im.fill(field)
	match kind:
		"glass":
			for x in range(0, 256, 64):
				for y in range(0, 256, 64):
					var r := rng.randf()
					if r < 0.12:
						im.fill_rect(Rect2i(x, y, 64, 64), ACCENTS[rng.randi() % ACCENTS.size()])
					elif r < 0.5:
						im.fill_rect(Rect2i(x, y, 64, 64), field.lightened(0.22))
						lit.fill_rect(Rect2i(x + 4, y + 4, 56, 56), Color(0.9, 0.8, 0.45))
			for i in range(0, 256, 64):
				im.fill_rect(Rect2i(i, 0, 5, 256), INK)
				im.fill_rect(Rect2i(0, i, 256, 5), INK)
		"shop":
			im.fill_rect(Rect2i(0, 40, 256, 34), ACCENTS[variant])
			for i in 8:
				_disc(im, 16 + i * 32, 57, 11, ACCENTS[(variant + 1 + i % 2) % ACCENTS.size()])
			for bay in [14, 148]:
				_pane(im, lit, Rect2i(bay, 96, 94, 132), Color(0.95, 0.9, 0.7), Color(0.75, 0.6, 0.3))
				for i in 3:
					var c: Color = ACCENTS[rng.randi() % ACCENTS.size()]
					var cx: int = bay + 20 + i * 27
					if i % 2 == 0:
						_disc(im, cx, 196, 13, c)
						_disc(lit, cx, 196, 13, c.darkened(0.4))
					else:
						_triangle(im, cx, 180, 26, 34, c)
						_triangle(lit, cx, 180, 26, 34, c.darkened(0.4))
			_pane(im, lit, Rect2i(112, 96, 32, 160), ACCENTS[(variant + 2) % ACCENTS.size()], Color(0.3, 0.2, 0.1))
			_disc(im, 137, 180, 4, INK)
		_:
			im.fill_rect(Rect2i(0, 0, 256, 10), INK)
			if kind == "brick":  # a few oversized blocks in a second tone
				for i in 9:
					im.fill_rect(Rect2i(rng.randi_range(0, 3) * 64, rng.randi_range(0, 5) * 40 + 12, 64, 36), field.darkened(0.14))
			for bay in [34, 158]:
				var loud := rng.randf() < 0.3
				var glass: Color = ACCENTS[rng.randi() % 4] if loud else Color(0.14, 0.22, 0.4)
				var glow: Color = ACCENTS[rng.randi() % ACCENTS.size()].lightened(0.1) if rng.randf() < 0.7 else Color.BLACK
				match variant:
					0:
						_pane(im, lit, Rect2i(bay, 64, 64, 110), glass, glow)
						im.fill_rect(Rect2i(bay + 29, 64, 6, 110), INK)
					1:  # round windows
						_disc(im, bay + 32, 118, 46, INK)
						_disc(im, bay + 32, 118, 38, glass)
						_disc(lit, bay + 32, 118, 38, glow)
						im.fill_rect(Rect2i(bay - 6, 115, 76, 6), INK)
					2:  # arches
						_disc(im, bay + 32, 100, 38, INK)
						im.fill_rect(Rect2i(bay - 6, 100, 76, 88), INK)
						_disc(im, bay + 32, 100, 31, glass)
						_disc(lit, bay + 32, 100, 31, glow)
						_pane(im, lit, Rect2i(bay + 4, 104, 56, 78), glass, glow)
			if rng.randf() < 0.8:
				_triangle(im, 128, 196, 34, 46, ACCENTS[rng.randi() % ACCENTS.size()])
	im.generate_mipmaps()
	lit.generate_mipmaps()
	return [ImageTexture.create_from_image(im), ImageTexture.create_from_image(lit)]

static func _pane(im: Image, lit: Image, r: Rect2i, glass: Color, glow: Color) -> void:
	im.fill_rect(r.grow(6), INK)
	im.fill_rect(r, glass)
	lit.fill_rect(r, glow)

static func _disc(im: Image, cx: int, cy: int, radius: int, c: Color) -> void:
	for y in range(-radius, radius + 1):
		var w := int(sqrt(float(radius * radius - y * y)))
		im.fill_rect(Rect2i(cx - w, cy + y, w * 2 + 1, 1), c)

static func _triangle(im: Image, cx: int, top: int, width: int, height: int, c: Color) -> void:
	for y in height:
		var w := width * y / height / 2
		im.fill_rect(Rect2i(cx - w, top + y, w * 2 + 1, 1), c)
