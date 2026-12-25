class_name MapData
extends RefCounted
## The whole 10 x 10 km Commonwealth as data. +x = east, +z = south, metres.

const HALF := 5000.0
const CHUNK := 192.0
const BLOCK := 96.0
const ROAD_W := 14.0
const SIDEWALK := 3.0
const WATER_Y := -0.8

# style: home, temple, shops, old, industrial, harbor, towers, coast, port, violet, crown, ash, iron, copper
const DISTRICTS := [
	# New Amenti
	{"id": "temple_heights", "name": "Temple Heights", "city": "New Amenti", "rect": Rect2(-1344, 2304, 768, 576), "style": "temple", "owner": "brotherhood"},
	{"id": "emerald_grove", "name": "Emerald Grove", "city": "New Amenti", "rect": Rect2(-1344, 2880, 768, 576), "style": "home", "owner": "serpents"},
	{"id": "lotus_boulevard", "name": "Lotus Boulevard", "city": "New Amenti", "rect": Rect2(-576, 2880, 384, 576), "style": "shops", "owner": "serpents"},
	{"id": "old_amenti", "name": "Old Amenti", "city": "New Amenti", "rect": Rect2(-576, 2304, 768, 576), "style": "old", "owner": "locusts"},
	{"id": "downtown", "name": "Downtown Amenti", "city": "New Amenti", "rect": Rect2(-192, 2880, 768, 576), "style": "towers", "owner": "crown"},
	{"id": "redwater", "name": "Redwater", "city": "New Amenti", "rect": Rect2(576, 2496, 960, 768), "style": "industrial", "owner": "serpents"},
	{"id": "harbor", "name": "Harbor District", "city": "New Amenti", "rect": Rect2(576, 3264, 1344, 768), "style": "harbor", "owner": "serpents"},
	{"id": "spaceport", "name": "International Spaceport", "city": "New Amenti", "rect": Rect2(1536, 1920, 768, 768), "style": "port", "owner": ""},
	{"id": "sun_coast", "name": "Sun Coast", "city": "New Amenti", "rect": Rect2(-1344, 3456, 1920, 576), "style": "coast", "owner": ""},
	# Crown City
	{"id": "violet_strip", "name": "Violet Strip", "city": "Crown City", "rect": Rect2(2112, -3072, 576, 768), "style": "violet", "owner": "crown"},
	{"id": "obsidian_heights", "name": "Obsidian Heights", "city": "Crown City", "rect": Rect2(2688, -3648, 768, 576), "style": "crown", "owner": "crown"},
	{"id": "black_cube_plaza", "name": "Black Cube Plaza", "city": "Crown City", "rect": Rect2(2688, -3072, 576, 576), "style": "towers", "owner": "crown"},
	{"id": "crown_financial", "name": "Crown Financial District", "city": "Crown City", "rect": Rect2(3264, -3072, 576, 768), "style": "towers", "owner": "crown"},
	{"id": "neon_gardens", "name": "Neon Gardens", "city": "Crown City", "rect": Rect2(2688, -2496, 576, 576), "style": "violet", "owner": "crown"},
	{"id": "research_park", "name": "Saturnian Research Park", "city": "Crown City", "rect": Rect2(3264, -2304, 576, 576), "style": "port", "owner": ""},
	# Ironhaven
	{"id": "ashlands", "name": "Ashlands", "city": "Ironhaven", "rect": Rect2(-3648, -3072, 768, 768), "style": "ash", "owner": "locusts"},
	{"id": "ironworks", "name": "Ironworks", "city": "Ironhaven", "rect": Rect2(-2880, -3072, 768, 576), "style": "iron", "owner": "locusts"},
	{"id": "copper_hills", "name": "Copper Hills", "city": "Ironhaven", "rect": Rect2(-2880, -2496, 768, 576), "style": "copper", "owner": "locusts"},
	{"id": "railway", "name": "Railway District", "city": "Ironhaven", "rect": Rect2(-3648, -2304, 768, 576), "style": "industrial", "owner": "locusts"},
	{"id": "military", "name": "Military-Industrial Complex", "city": "Ironhaven", "rect": Rect2(-2112, -3072, 576, 768), "style": "port", "owner": ""},
]

# Highways (polylines, x/z)
const HIGHWAYS := [
	[Vector2(-960, 2304), Vector2(-960, 1400), Vector2(-700, 500), Vector2(-1100, -300), Vector2(-2400, -1000), Vector2(-2496, -1920)],
	[Vector2(1152, 2496), Vector2(1100, 1500), Vector2(700, 300), Vector2(1400, -600), Vector2(2400, -1300), Vector2(2976, -1920)],
	[Vector2(-2112, -2496), Vector2(-900, -2700), Vector2(400, -2600), Vector2(1300, -2750), Vector2(2112, -2688)],
	[Vector2(-700, 500), Vector2(0, 150), Vector2(700, 300)],
	[Vector2(1400, -600), Vector2(2300, 0), Vector2(2900, 350)],
	[Vector2(400, -2600), Vector2(100, -3500), Vector2(0, -4150)],
]

# Points of interest shown on the map once discovered.
const PLACES := [
	{"id": "temple", "name": "Temple of Min-Hapi", "pos": Vector2(-960, 2544), "icon": "T"},
	{"id": "home", "name": "Reed House (safehouse)", "pos": Vector2(-1040, 3032), "icon": "H"},
	{"id": "garage", "name": "Master Sean's Garage", "pos": Vector2(-848, 3032), "icon": "G"},
	{"id": "kitchen", "name": "Community Kitchen", "pos": Vector2(-848, 2752), "icon": "K"},
	{"id": "gym", "name": "Iron Ankh Gym", "pos": Vector2(-1136, 2752), "icon": "Y"},
	{"id": "clothes", "name": "Lotus Threads", "pos": Vector2(-464, 3032), "icon": "C"},
	{"id": "diner", "name": "Blue Nile Diner", "pos": Vector2(-464, 3128), "icon": "D"},
	{"id": "barber", "name": "Scarab Cuts", "pos": Vector2(-368, 3032), "icon": "B"},
	{"id": "arms", "name": "Watchman Supply", "pos": Vector2(-368, 3224), "icon": "A"},
	{"id": "race", "name": "Street Race: Grove Loop", "pos": Vector2(-1232, 3224), "icon": "R"},
	{"id": "taxi", "name": "Ferryman Cab Co.", "pos": Vector2(-656, 3224), "icon": "X"},
	{"id": "airstrip", "name": "Commonwealth Airstrip", "pos": Vector2(1690, 1835), "icon": "F"},
	{"id": "dock", "name": "Sun Coast Jetty", "pos": Vector2(-200, 4090), "icon": "~"},
	{"id": "vaelith", "name": "Sanctuary of Vaelith", "pos": Vector2(0, -4180), "icon": "P"},
	{"id": "lake", "name": "Great Lotus Lake", "pos": Vector2(-2050, 700), "icon": "L"},
	{"id": "base", "name": "Research Base", "pos": Vector2(2920, 360), "icon": "M"},
	{"id": "ruins", "name": "Ancient Ruins", "pos": Vector2(420, -4060), "icon": "U"},
]

const BUSINESSES := [
	{"id": "kitchen", "name": "Community Kitchen", "cost": 600, "income": 30},
	{"id": "diner", "name": "Blue Nile Diner", "cost": 1500, "income": 110},
	{"id": "taxi", "name": "Ferryman Cab Co.", "cost": 2500, "income": 190},
]

## The temple precinct: the streets crossing it are paved over and closed to vehicles.
const CAR_FREE := Rect2(-1056, 2400, 192, 192)

const AIRSTRIP := Rect2(1660, 1320, 60, 540)

const LAKE_C := Vector2(-2050, 700)
const LAKE_R := 520.0
const COAST_Z := 4080.0

static var _noise: FastNoiseLite

static func business(id: String) -> Dictionary:
	for b in BUSINESSES:
		if b.id == id:
			return b
	return {}

static func place(id: String) -> Dictionary:
	for p in PLACES:
		if p.id == id:
			return p
	return {}

static func road_closed(x: float, z: float) -> bool:
	return CAR_FREE.grow(-8.0).has_point(Vector2(x, z))

static func district_at(x: float, z: float) -> Dictionary:
	var p := Vector2(x, z)
	for d in DISTRICTS:
		if d.rect.has_point(p):
			return d
	return {}

static func district(id: String) -> Dictionary:
	for d in DISTRICTS:
		if d.id == id:
			return d
	return {}

static func region_name(x: float, z: float) -> String:
	var d := district_at(x, z)
	if not d.is_empty():
		return d.name
	if z > COAST_Z:
		return "The Ocean"
	if Vector2(x, z).distance_to(LAKE_C) < LAKE_R:
		return "Great Lotus Lake"
	if z < -3500:
		return "Northern Mountains"
	if absf(x) < 1900 and z > -900 and z < 1300:
		return "Central Desert"
	if x < -900 and z < 0:
		return "Mountain Forests"
	if x > 1500 and z < 1200:
		return "Eastern Badlands"
	return "Commonwealth Countryside"

static func biome(x: float, z: float) -> String:
	if z < -3500:
		return "mountain"
	if x > -500 and z < 1500 and z > -2200:
		return "desert"
	if x < -700 and z < 200:
		return "forest"
	return "grass"

static func dist_to_highway(p: Vector2) -> float:
	var best := 1e9
	for line in HIGHWAYS:
		for i in line.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			best = minf(best, p.distance_to(c))
	return best

static func dist_to_city(p: Vector2) -> float:
	var best := 1e9
	for d in DISTRICTS:
		var r: Rect2 = d.rect
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		best = minf(best, p.distance_to(q))
	return best

static func height(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1904
		_noise.frequency = 0.0022
		_noise.fractal_octaves = 3
	var p := Vector2(x, z)
	if z > COAST_Z:
		return maxf(-12.0, -(z - COAST_Z) * 0.12)
	var lake := p.distance_to(LAKE_C)
	var flat := clampf((minf(dist_to_city(p) - 24.0, dist_to_highway(p) - 16.0)) / 220.0, 0.0, 1.0)
	var amp := 16.0
	if z < -3300:
		amp = 16.0 + clampf((-3300.0 - z) / 700.0, 0.0, 1.0) * 110.0
	var h := (_noise.get_noise_2d(x, z) * 0.5 + 0.3) * amp * flat
	var strip := Vector2(clampf(x, AIRSTRIP.position.x, AIRSTRIP.end.x), clampf(z, AIRSTRIP.position.y, AIRSTRIP.end.y))
	h *= clampf((p.distance_to(strip) - 12.0) / 90.0, 0.0, 1.0)
	if lake < LAKE_R:
		h = minf(h, lerpf(-9.0, 0.0, clampf((lake - LAKE_R * 0.6) / (LAKE_R * 0.4), 0.0, 1.0)))
	return h
