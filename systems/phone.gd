class_name Phone
extends Node
## Incoming calls (data/calls.json). They play as subtitles, so you can keep moving.

const RING := 2.4
const PER_LINE := 4.2

var world: Node
var calls: Array = []
var active: Dictionary = {}
var t := 0.0
var line := -1
var _wait := {}    # call id -> seconds still to wait once eligible
var _quiet := 0.0

func _ready() -> void:
	calls = Game._load_json("res://data/calls.json", [])

func reset() -> void:
	active = {}
	_wait.clear()
	_quiet = 0.0
	line = -1

func eligible(c: Dictionary) -> bool:
	if Game.flags.has("call_" + c.id):
		return false
	if c.get("after", "") != "" and not Game.missions_done.has(c.after):
		return false
	if Game.flags.get("sigils", []).size() < int(c.get("sigils", 0)):
		return false
	return Game.money >= int(c.get("money", 0))

func ring(c: Dictionary) -> void:
	active = c
	t = 0.0
	line = -1
	Game.flags["call_" + c.id] = true
	Audio.sfx("chime", -4.0)

func tick(delta: float) -> void:
	if not active.is_empty():
		t += delta
		var want := int(floorf((t - RING) / PER_LINE)) if t >= RING else -1
		if want != line:
			line = want
			if line >= active.lines.size():
				active = {}
				_quiet = 30.0
			elif line >= 0:
				world.hud.radio_line("%s: %s" % [active.caller, active.lines[line]])
		return
	_quiet -= delta
	# nobody rings in the middle of a job or a conversation
	if _quiet > 0.0 or Game.mission_active != "" or world.hud.in_dialogue() or world.wanted.level > 0:
		return
	for c in calls:
		if eligible(c):
			_wait[c.id] = float(_wait.get(c.id, c.delay)) - delta
			if _wait[c.id] <= 0.0:
				ring(c)
				return
