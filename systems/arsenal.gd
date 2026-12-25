class_name Arsenal
extends RefCounted
## Every weapon in one table, plus the little model held in the hand.

const DATA := {
	"fists": {"name": "FISTS", "melee": true, "damage": 12.0, "rate": 0.38, "range": 2.2},
	"bat": {"name": "BAT", "melee": true, "damage": 30.0, "rate": 0.6, "range": 2.7, "cost": 80},
	"pistol": {"name": "PISTOL", "damage": 22.0, "rate": 0.32, "range": 60.0, "spread": 0.01, "driveby": true, "cost": 350, "pack": 24, "ammo_cost": 60},
	"smg": {"name": "SMG", "damage": 11.0, "rate": 0.085, "range": 45.0, "spread": 0.05, "auto": true, "driveby": true, "cost": 900, "pack": 90, "ammo_cost": 120},
	"shotgun": {"name": "SHOTGUN", "damage": 13.0, "rate": 0.85, "range": 28.0, "spread": 0.075, "pellets": 7, "cost": 750, "pack": 16, "ammo_cost": 90},
	"rifle": {"name": "RIFLE", "damage": 30.0, "rate": 0.15, "range": 95.0, "spread": 0.018, "auto": true, "cost": 2200, "pack": 60, "ammo_cost": 180},
}
const ORDER := ["fists", "bat", "pistol", "smg", "shotgun", "rifle"]

static var _meshes := {}

static func get_def(id: String) -> Dictionary:
	return DATA.get(id, DATA.fists)

## Geometry in forearm-bone space: the hand is at about y = -0.34, pointing down the arm.
static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var k := MeshKit.new()
	var m := Mats.vcol()
	var steel := Color(0.14, 0.14, 0.16)
	var wood := Color(0.45, 0.28, 0.13)
	var x := 0.025
	match id:
		"bat":
			k.tube(m, Vector3(x, -0.34, 0.02), Vector3(x, -0.36, -0.3), 0.022, wood, 8)
			k.tube(m, Vector3(x, -0.36, -0.3), Vector3(x, -0.38, -0.78), 0.042, wood.lightened(0.15), 8)
		"pistol":
			k.cbox(m, Vector3(x, -0.4, -0.01), Vector3(0.035, 0.2, 0.055), steel)
			k.cbox(m, Vector3(x, -0.33, 0.04), Vector3(0.033, 0.055, 0.1), steel.darkened(0.3))
		"smg":
			k.cbox(m, Vector3(x, -0.42, 0.0), Vector3(0.05, 0.3, 0.08), steel)
			k.cbox(m, Vector3(x, -0.4, -0.11), Vector3(0.035, 0.06, 0.17), steel.darkened(0.3))
			k.tube(m, Vector3(x, -0.56, 0.0), Vector3(x, -0.66, 0.0), 0.018, steel.lightened(0.15), 6)
		"shotgun":
			k.tube(m, Vector3(x, -0.34, 0.01), Vector3(x, -0.96, 0.01), 0.022, steel.lightened(0.1), 7)
			k.tube(m, Vector3(x, -0.5, -0.035), Vector3(x, -0.76, -0.035), 0.028, wood, 7)
			k.cbox(m, Vector3(x, -0.26, 0.01), Vector3(0.045, 0.24, 0.08), wood.darkened(0.15))
		"rifle":
			k.cbox(m, Vector3(x, -0.46, 0.0), Vector3(0.05, 0.36, 0.085), steel)
			k.tube(m, Vector3(x, -0.64, 0.0), Vector3(x, -1.0, 0.0), 0.016, steel.lightened(0.1), 6)
			k.cbox(m, Vector3(x, -0.43, -0.11), Vector3(0.035, 0.09, 0.17), steel.darkened(0.3))
			k.cbox(m, Vector3(x, -0.22, 0.0), Vector3(0.045, 0.2, 0.09), wood)
	_meshes[id] = k.build()
	return _meshes[id]
