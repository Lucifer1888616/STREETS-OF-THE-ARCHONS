extends Node
## Persistent campaign state, static data and save/load.

signal message(text: String)
signal dialogue_requested(lines: Array, done: Callable)
signal territory_changed
signal story_event(id: String)

const SAVE_PATH := "user://save_%d.json"
const STATS := ["strength", "stamina", "driving", "motorcycling", "flying", "swimming",
	"combat", "charisma", "reputation", "discernment", "muscle", "fat"]

var factions: Dictionary = {}
var vehicles: Array = []
var missions: Array = []
var manuscripts: Array = []
var radio: Array = []

var money := 250
var health := 100.0
var armor := 0.0
var stats := {}
var clock := 9.0          # hours, 0..24
var day := 1
var weather := "clear"
var weapons := ["fists"]
var weapon := 0
var ammo := {}           # weapon id -> rounds
var outfit := "street"
var owned_outfits := ["street"]
var missions_done: Array = []
var side_missions: Array = []
var mission_active := ""
var mission_step := 0
var flags := {}
var found_manuscripts: Array = []
var territories := {}     # id -> {owner, influence}
var relations := {}       # faction -> -100..100 toward the Brotherhood
var owned_businesses: Array = []
var skill := {}          # weapon id -> 0..100
var garage: Array = []    # [{id, color}]
var player_pos := Vector3.ZERO
var waypoint = null       # Vector2 or null

func _ready() -> void:
	factions = _load_json("res://data/factions.json", {})
	vehicles = _load_json("res://data/vehicles.json", [])
	missions = _load_json("res://data/missions.json", [])
	side_missions = _load_json("res://data/sidemissions.json", [])
	manuscripts = _load_json("res://data/manuscripts.json", [])
	radio = _load_json("res://data/radio.json", [])
	new_game()

func _load_json(path: String, fallback):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file " + path)
		return fallback
	var v = JSON.parse_string(f.get_as_text())
	if v == null:
		push_error("Bad JSON in " + path)
		return fallback
	return v

func new_game() -> void:
	money = 250
	health = 100.0
	armor = 0.0
	stats = {}
	for s in STATS:
		stats[s] = 10.0
	clock = 9.0
	day = 1
	weather = "clear"
	weapons = ["fists"]
	weapon = 0
	ammo = {}
	outfit = "street"
	owned_outfits = ["street"]
	missions_done = []
	mission_active = ""
	mission_step = 0
	flags = {}
	found_manuscripts = []
	owned_businesses = []
	skill = {}
	garage = []
	waypoint = null
	relations = {"serpents": -50.0, "crown": -30.0, "locusts": -15.0}
	reset_territories()

func reset_territories() -> void:
	territories = {}
	for d in MapData.DISTRICTS:
		if d.owner != "":
			territories[d.id] = {"owner": d.owner, "influence": 100.0}

func give(id: String, rounds := 0) -> void:
	if not weapons.has(id):
		weapons.append(id)
		weapons.sort_custom(func(a, b): return Arsenal.ORDER.find(a) < Arsenal.ORDER.find(b))
		weapon = weapons.find(id)
	if not Arsenal.get_def(id).get("melee", false):
		ammo[id] = int(ammo.get(id, 0)) + rounds

func rounds(id: String) -> int:
	return int(ammo.get(id, 0))

const LEVELS := ["ROOKIE", "GUNNER", "MARKSMAN"]

func skill_level(id: String) -> int:
	var v: float = skill.get(id, 0.0)
	return 2 if v >= 75.0 else (1 if v >= 35.0 else 0)

func practise(id: String, amount: float) -> void:
	var before := skill_level(id)
	skill[id] = minf(100.0, float(skill.get(id, 0.0)) + amount)
	if skill_level(id) > before:
		say("%s skill: %s" % [Arsenal.get_def(id).name.capitalize(), LEVELS[skill_level(id)].capitalize()])

func current_weapon() -> String:
	return weapons[clampi(weapon, 0, weapons.size() - 1)]

func say(text: String) -> void:
	message.emit(text)

func max_health() -> float:
	return 100.0 + stats.strength * 0.5

func train(stat: String, amount: float) -> void:
	var before := int(stats[stat])
	stats[stat] = clampf(stats[stat] + amount, 0.0, 100.0)
	if int(stats[stat]) / 5 > before / 5:
		say("%s increased (%d)" % [stat.capitalize(), int(stats[stat])])

func pay(cost: int) -> bool:
	if money < cost:
		say("Not enough money ($%d needed)." % cost)
		return false
	money -= cost
	return true

func owned_count(faction: String) -> int:
	var n := 0
	for t in territories.values():
		if t.owner == faction:
			n += 1
	return n

func daily_income() -> int:
	var total := owned_count("brotherhood") * 40
	for b in owned_businesses:
		total += int(MapData.business(b).get("income", 0))
	return total

func set_turf(district: String, faction: String) -> void:
	if not territories.has(district):
		return
	territories[district] = {"owner": faction, "influence": 100.0}
	territory_changed.emit()

func advance_time(hours: float) -> void:
	clock += hours
	while clock >= 24.0:
		clock -= 24.0
		day += 1
		var inc := daily_income()
		if inc > 0:
			money += inc
			say("Day %d. Territorial income: $%d" % [day, inc])

func to_dict() -> Dictionary:
	return {
		"version": 1, "money": money, "health": health, "armor": armor, "stats": stats,
		"clock": clock, "day": day, "weather": weather, "weapons": weapons, "weapon": weapon,
		"ammo": ammo, "outfit": outfit, "owned_outfits": owned_outfits,
		"missions_done": missions_done, "mission_active": mission_active,
		"flags": flags, "found_manuscripts": found_manuscripts, "territories": territories,
		"relations": relations, "owned_businesses": owned_businesses, "garage": garage, "skill": skill,
		"pos": [player_pos.x, player_pos.y, player_pos.z],
	}

func from_dict(d: Dictionary) -> void:
	new_game()
	for k in ["money", "health", "armor", "clock", "day", "weather", "weapons", "weapon",
			"outfit", "owned_outfits", "missions_done", "mission_active", "flags",
			"found_manuscripts", "owned_businesses", "garage", "skill"]:
		if d.has(k):
			set(k, d[k])
	for k in ["money", "day", "weapon"]:
		set(k, int(get(k)))
	# saves from before 0.6 kept a single pistol count
	ammo = d.ammo.duplicate() if d.get("ammo") is Dictionary else {"pistol": int(d.get("ammo", 0))}
	for w in ammo:
		ammo[w] = int(ammo[w])
	for k in d.get("stats", {}):
		stats[k] = d.stats[k]
	for k in d.get("territories", {}):
		territories[k] = d.territories[k]
	for k in d.get("relations", {}):
		relations[k] = d.relations[k]
	var p: Array = d.get("pos", [0, 0, 0])
	player_pos = Vector3(p[0], p[1], p[2])
	mission_step = 0  # active missions restart from their first step

func save_game(slot: int) -> bool:
	var f := FileAccess.open(SAVE_PATH % slot, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	return true

func load_game(slot: int) -> bool:
	if not FileAccess.file_exists(SAVE_PATH % slot):
		return false
	var v = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH % slot))
	if not v is Dictionary:
		return false
	from_dict(v)
	territory_changed.emit()
	return true
