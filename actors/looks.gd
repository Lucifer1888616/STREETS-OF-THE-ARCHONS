class_name Looks
extends RefCounted
## Appearance presets. Crowds draw from small fixed pools so textures are painted once and reused.

const SKINS := ["8a5a3c", "c99a78", "5c3a28", "e0b898", "a8744e"]
const HAIRS := ["14100e", "2a1a10", "4a2c14", "0c0a0a", "9a8a70"]
const TOPS := ["d9d4c8", "3d6a9a", "7a5540", "4a4f58", "c06a30", "2f7f86", "a83a3a", "e8e4dc", "5a6b3a", "22242a"]
const PANTS := ["3a5070", "4a4038", "23252c", "8a7a58", "5a5e68"]
const SHOES := ["e8e4da", "2a2420", "7a5a38", "c8c8cc"]

static var _civ: Array = []

static func _civilians() -> Array:
	if _civ.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 404
		for i in 28:
			var female := i % 2 == 1
			var cut: String = ["tee", "tee", "tank", "jacket", "hoodie", "tee"][rng.randi() % 6]
			var styles := ["long", "ponytail", "long", "afro", "short"] if female else ["short", "cap", "bald", "afro", "short", "cap"]
			_civ.append({"skin": SKINS[rng.randi() % SKINS.size()], "hair": HAIRS[rng.randi() % HAIRS.size()],
				"top": TOPS[rng.randi() % TOPS.size()], "pants": PANTS[rng.randi() % PANTS.size()], "shoes": SHOES[rng.randi() % SHOES.size()],
				"accent": TOPS[rng.randi() % TOPS.size()], "style": styles[rng.randi() % styles.size()], "cut": cut, "female": female,
				"build": snappedf(rng.randf_range(0.92, 1.2 if not female else 1.1), 0.07), "shorts": rng.randf() < 0.22,
				"skirt": female and rng.randf() < 0.25, "beard": not female and rng.randf() < 0.3, "tattoo": rng.randf() < 0.18})
	return _civ

const KINDS := {"civilian": 28, "gang": 6, "police": 4, "pilgrim": 4, "worker": 4, "tourist": 4, "alien": 1}

static func make(kind: String, faction: String) -> Dictionary:
	var k := "gang" if kind == "ally" else (kind if KINDS.has(kind) else "civilian")
	return variant(k, faction, randi() % int(KINDS[k]))

## Every look the streets can produce, so textures can be painted ahead of time.
static func all() -> Array:
	var out := []
	for kind: String in KINDS:
		for faction: String in (Game.factions.keys() if kind == "gang" else [""]):
			for i in int(KINDS[kind]):
				out.append(variant(kind, faction, i))
	return out

static func variant(kind: String, faction: String, i: int) -> Dictionary:
	var civ := _civilians()
	var look: Dictionary = civ[i % civ.size()].duplicate()
	match kind:
		"gang":
			# a few variants per gang: same colours, different cut and face
			look = {"skin": SKINS[i % SKINS.size()], "hair": HAIRS[i % 3], "female": i == 4, "build": [1.0, 1.14, 1.07, 0.95, 0.98, 1.2][i],
				"cut": ["tee", "tank", "jacket", "tee", "tank", "hoodie"][i], "beard": i in [1, 5], "tattoo": i in [1, 3], "shorts": i == 3}
			look.merge(Game.factions[faction].look, true)
			look["head"] = {"brotherhood": "halo", "serpents": "cone", "crown": "cube", "locusts": "prism"}.get(faction, "orb")
			if i == 4:
				look["style"] = "ponytail"
		"police":
			look = {"skin": SKINS[i], "top": "1b2a4a", "pants": "141c30", "shoes": "151515", "accent": "1b2a4a", "style": "cap",
				"cut": "uniform", "female": i == 3, "build": [1.0, 1.14, 1.07, 0.96][i], "head": "drum"}
		"pilgrim":
			look.merge({"top": "ede9dc", "pants": "ddd8c8", "accent": "d8b23a", "style": "hood", "cut": "robe", "robe": true, "shorts": false, "skirt": false}, true)
		"worker":
			look.merge({"top": "d9861c", "accent": "e8c020", "style": "cap", "cut": "jacket", "shorts": false, "skirt": false, "female": false}, true)
		"tourist":
			look.merge({"top": "d8506a", "pants": "b9a87e", "shorts": true, "cut": "tee"}, true)
		"alien":
			look = {"skin": "cfd9ec", "top": "8a94a8", "pants": "606a80", "hair": "e8ecf4", "style": "long", "accent": "6fd8ff", "cut": "jacket", "build": 0.92, "height": 1.08}
	return look
