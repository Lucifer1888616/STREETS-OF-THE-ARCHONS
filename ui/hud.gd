class_name Hud
extends CanvasLayer
## Early-2000s style heads-up display, dialogue box and prompts.

var world: Node
var root: Control
var minimap: MapView
var overlay: Control      # bars, text
var messages: Array = []  # [text, ttl]
var prompt := ""
var subtitle := ""
var subtitle_t := 0.0
var dialogue: Array = []
var _done := Callable()
var _zone := ""
var _zone_t := 0.0
var banner_title := ""
var banner_sub := ""
var banner_col := Color.WHITE
var banner_t := 0.0
var fade := 0.0

const GOLD := Color(0.98, 0.78, 0.25)

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	root.add_child(overlay)
	minimap = MapView.new()
	minimap.world = world
	minimap.zoom = 0.6
	minimap.clip_contents = false
	root.add_child(minimap)
	Game.message.connect(push)
	Game.dialogue_requested.connect(say_lines)

func push(text: String) -> void:
	if text == "":
		return
	messages.append([text, 6.0])
	if messages.size() > 5:
		messages.pop_front()

func say_lines(lines: Array, done: Callable) -> void:
	dialogue = lines.duplicate()
	_done = done
	world.player.frozen = true

func in_dialogue() -> bool:
	return not dialogue.is_empty()

func advance_dialogue() -> void:
	if dialogue.is_empty():
		return
	dialogue.pop_front()
	if dialogue.is_empty():
		world.player.frozen = false
		var cb := _done
		_done = Callable()
		if cb.is_valid():
			cb.call()

## The big centre-screen card.
func banner(title: String, sub: String, col: Color, seconds := 3.5) -> void:
	banner_title = title
	banner_sub = sub
	banner_col = col
	banner_t = seconds

## Start black and clear: waking up, or leaving a booth.
func fade_in() -> void:
	fade = 1.0

func radio_line(text: String) -> void:
	subtitle = text
	subtitle_t = 7.0

func _process(delta: float) -> void:
	for m in messages:
		m[1] -= delta
	messages = messages.filter(func(m): return m[1] > 0.0)
	subtitle_t -= delta
	var real := delta / maxf(Engine.time_scale, 0.1)
	banner_t -= real
	fade = maxf(0.0, fade - real * 0.7)
	_zone_t -= delta
	if world.player != null:
		var p: Vector3 = world.player.global_position
		var z := MapData.region_name(p.x, p.z)
		if z != _zone:
			_zone = z
			_zone_t = 4.0
	var sc := Settings.ui_scale
	var side := 190.0 * sc
	var vs := overlay.size
	minimap.size = Vector2(side, side)
	minimap.position = Vector2(20, vs.y - side - 20)
	overlay.queue_redraw()

func _text(pos: Vector2, text: String, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := ThemeDB.fallback_font
	overlay.draw_string_outline(f, pos, text, align, width, px, maxi(4, px / 4), Color(0, 0, 0, 0.9))
	overlay.draw_string(f, pos, text, align, width, px, col)

func _bar(pos: Vector2, w: float, v: float, col: Color) -> void:
	overlay.draw_rect(Rect2(pos - Vector2(2, 2), Vector2(w + 4, 14)), Color(0, 0, 0, 0.85))
	overlay.draw_rect(Rect2(pos, Vector2(w * clampf(v, 0, 1), 10)), col)

## A watching eye inside a triangle: the VIGIL symbol.
func _vigil(c: Vector2, r: float, on: bool) -> void:
	var col := Color(0.95, 0.25, 0.2) if on else Color(1, 1, 1, 0.22)
	var tri := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.75), c + Vector2(-r, r * 0.75), c + Vector2(0, -r)])
	if on:
		overlay.draw_polyline(tri, Color.BLACK, 5.0)
	overlay.draw_polyline(tri, col, 2.5)
	overlay.draw_circle(c + Vector2(0, r * 0.2), r * 0.26, col)

func _draw_overlay() -> void:
	if world == null or world.player == null:
		return
	var s := overlay.size
	var sc := Settings.ui_scale
	var p: Player = world.player
	var rx := s.x - 260.0 * sc
	var fs := func(v: float) -> int: return int(v * sc)
	minimap.visible = not world.cutscene.active
	if world.cutscene.active:
		_draw_cinema(s, sc, fs)
		return
	# clock, money, bars, weapon
	var hh := int(Game.clock)
	var mm := int((Game.clock - hh) * 60.0)
	_text(Vector2(rx, 40 * sc), "%02d:%02d" % [hh, mm], fs.call(30), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 240 * sc)
	_text(Vector2(rx, 72 * sc), "$%08d" % Game.money, fs.call(30), Color(0.45, 0.9, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, 240 * sc)
	_bar(Vector2(rx + 40 * sc, 84 * sc), 200 * sc, Game.health / Game.max_health(), Color(0.85, 0.15, 0.15))
	if Game.armor > 0:
		_bar(Vector2(rx + 40 * sc, 100 * sc), 200 * sc, Game.armor / 100.0, Color(0.85, 0.85, 0.9))
	_bar(Vector2(rx + 40 * sc, 116 * sc), 200 * sc, (p.breath if p.swimming else p.stamina) / 100.0, Color(0.3, 0.6, 1.0) if p.swimming else Color(0.3, 0.8, 0.45))
	var wname: String = Game.weapons[Game.weapon]
	var wd := Arsenal.get_def(wname)
	_weapon_icon(Rect2(rx - 84 * sc, 16 * sc, 92 * sc, 92 * sc), wname)
	if not wd.get("melee", false):
		for i in Game.skill_level(wname) + 1:
			overlay.draw_circle(Vector2(rx + (44 + i * 13) * sc, 144 * sc), 4.5 * sc, GOLD)
	_text(Vector2(rx, 150 * sc), wd.name if wd.get("melee", false) else "%s  %d" % [wd.name, Game.rounds(wname)], fs.call(20), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 240 * sc)
	for i in 6:
		_vigil(Vector2(rx + (55 + i * 36) * sc, 180 * sc), 13 * sc, i < world.wanted.level)
	_text(Vector2(rx, 212 * sc), "Rep %d   Turf %d   Discern %d" % [int(Game.stats.reputation), Game.owned_count("brotherhood"), int(Game.stats.discernment)],
		fs.call(15), Color(0.8, 1.0, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 240 * sc)
	# objective and messages
	if world.missions.redo_time > 0.0 and world.missions.redo_id() != "":
		_text(Vector2(s.x * 0.5 - 300.0 * sc, s.y * 0.66), "Press %s to retry:  %s" % [Settings.key_name("retry"), world.missions.mission(world.missions.redo_id()).title],
			fs.call(22), Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 600.0 * sc)
	var obj: String = world.activities.objective()
	if obj == "":
		obj = world.missions.objective()
	if world.territory.active != "":
		obj = "Contest: wave %d. Defeat them, or press Interact to negotiate." % world.territory.wave
	if obj != "":
		_text(Vector2(20, 34 * sc), obj, fs.call(19), GOLD)
	var y := 66.0 * sc
	for m in messages:
		_text(Vector2(20, y), m[0], fs.call(16), Color(1, 1, 1, minf(1.0, m[1])))
		y += 24.0 * sc
	if _zone_t > 0:
		_text(Vector2(s.x - 520, s.y - 34), _zone, fs.call(32), Color(0.95, 0.9, 0.75, minf(1.0, _zone_t)), HORIZONTAL_ALIGNMENT_RIGHT, 500)
	if p.vehicle != null:
		var v: Vehicle = p.vehicle
		_text(Vector2(s.x - 280, s.y - 76), "%d km/h" % int(absf(v.speed) * 3.6), fs.call(34), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 260)
		_text(Vector2(s.x - 420, s.y - 112), v.spec.name, fs.call(18), GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 400)
		_bar(Vector2(s.x - 180, s.y - 66), 160, v.health / 100.0, Color(0.9, 0.7, 0.2))
		var st: String = "Radio off" if Audio.station < 0 else Game.radio[Audio.station].name
		_text(Vector2(0, 28), st, fs.call(17), Color(0.7, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if subtitle_t > 0:
		_text(Vector2(s.x * 0.2, s.y - 150), subtitle, fs.call(17), Color(0.75, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.6)
	if prompt != "" and dialogue.is_empty():
		_text(Vector2(0, s.y * 0.68), prompt, fs.call(20), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	for n in world.population.peds:
		if is_instance_valid(n) and n.alive() and n.state == "fight" and n.target == p and n != p.lock:
			var head: Vector3 = n.global_position + Vector3(0, 2.45, 0)
			if head.distance_to(p.global_position) < 45.0 and not p.cam.is_position_behind(head):
				var at := p.cam.unproject_position(head)
				var mark := PackedVector2Array([at + Vector2(-9, -12), at + Vector2(9, -12), at])
				overlay.draw_colored_polygon(mark, Color(1.0, 0.95, 0.9))
				overlay.draw_polyline(PackedVector2Array([mark[0], mark[1], mark[2], mark[0]]), Color(0.9, 0.1, 0.1), 3.0)
	var ms: Missions = world.missions
	if ms.step.get("type") == "sneak" and (ms.suspicion > 0.02 or ms.alarmed):
		var w := 220.0
		var at := Vector2((overlay.size.x - w) * 0.5, 54.0)
		overlay.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, 16)), Color(0.06, 0.04, 0.12))
		overlay.draw_rect(Rect2(at, Vector2(w * (1.0 if ms.alarmed else ms.suspicion), 10)), Color(0.9, 0.2, 0.15) if ms.alarmed else Color(1.0, 0.8, 0.2))
		overlay.draw_string(ThemeDB.fallback_font, at + Vector2(0, -8), "ALARM" if ms.alarmed else "NOTICED", HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(0.93, 0.9, 0.8))
	if ms.step.get("type") == "boss" and ms.boss != null and is_instance_valid(ms.boss) and ms.boss.alive():
		var w := minf(520.0, overlay.size.x * 0.4)
		var at := Vector2((overlay.size.x - w) * 0.5, 54.0)
		overlay.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, 20)), Color(0.06, 0.04, 0.12))
		overlay.draw_rect(Rect2(at, Vector2(w * clampf(ms.boss.health / ms.boss.full, 0.0, 1.0), 14)), Color(0.86, 0.23, 0.16))
		overlay.draw_string(ThemeDB.fallback_font, at + Vector2(0, -8), ms.step.name, HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(0.93, 0.9, 0.8))
	if ms.step.get("type") == "convoy" and ms.truck != null and is_instance_valid(ms.truck):
		var w := minf(420.0, overlay.size.x * 0.34)
		var at := Vector2((overlay.size.x - w) * 0.5, 54.0)
		overlay.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, 20)), Color(0.06, 0.04, 0.12))
		overlay.draw_rect(Rect2(at, Vector2(w * clampf(ms.truck.health / float(ms.truck.get_meta("full")), 0.0, 1.0), 14)), Color(0.96, 0.72, 0.12))
		overlay.draw_string(ThemeDB.fallback_font, at + Vector2(0, -8), "FOOD TRUCK", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(0.93, 0.9, 0.8))
	var relay: Dictionary = world.sky_war.eye()
	if not relay.is_empty():
		var w := minf(520.0, overlay.size.x * 0.4)
		var at := Vector2((overlay.size.x - w) * 0.5, 54.0)
		overlay.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, 20)), Color(0.06, 0.04, 0.12))
		overlay.draw_rect(Rect2(at, Vector2(w * clampf(relay.health / relay.full, 0.0, 1.0), 14)), Color(0.86, 0.23, 0.16))
		overlay.draw_string(ThemeDB.fallback_font, at + Vector2(0, -8), "VIGIL-9 RELAY", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(0.93, 0.9, 0.8))
	for d in world.sky_war.drones:  # where the drones are
		if not d.eye and p.vehicle != null and not p.cam.is_position_behind(d.node.position) and d.node.position.distance_to(p.global_position) < 300.0:
			var mark := p.cam.unproject_position(d.node.position)
			overlay.draw_rect(Rect2(mark - Vector2(11, 11), Vector2(22, 22)), Color(1.0, 0.25, 0.2), false, 2.0)
	if p.lock != null and is_instance_valid(p.lock):
		var wp: Vector3 = p.lock.global_position + Vector3(0, 2.2, 0)
		if not p.cam.is_position_behind(wp):
			# a marker over the head that drains from green to red
			var sp := p.cam.unproject_position(wp)
			var left := clampf(p.lock.health / maxf(p.lock.full, p.lock.health), 0.0, 1.0)
			var col := Color(1.0, 0.15, 0.1).lerp(Color(0.25, 1.0, 0.3), left)
			var tri := PackedVector2Array([sp + Vector2(-13, -20), sp + Vector2(13, -20), sp])
			overlay.draw_colored_polygon(tri, col)
			overlay.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color.BLACK, 2.0)
	var ph: Dictionary = world.phone.active
	if not ph.is_empty():
		var card := Rect2(s.x - 250 * sc, s.y * 0.4, 230 * sc, 66 * sc)
		var buzz := sin(world.phone.t * 40.0) * 3.0 if world.phone.line < 0 else 0.0
		card.position.x += buzz
		overlay.draw_rect(card, Color(0.02, 0.07, 0.05, 0.92))
		overlay.draw_rect(card, GOLD, false, 2.0)
		_text(card.position + Vector2(12, 24 * sc), "INCOMING CALL" if world.phone.line < 0 else "ON THE PHONE", fs.call(13), GOLD)
		_text(card.position + Vector2(12, 50 * sc), ph.caller, fs.call(20), Color.WHITE)
	_draw_minigame(s, sc, fs)
	var si: float = world.sigils.progress
	if si > 0.0:
		_bar(Vector2(s.x * 0.5 - 90, s.y * 0.62), 180, si, Color(0.3, 0.9, 0.5))
	if p.wheel_open:
		var c := s * 0.5
		var n := Game.weapons.size()
		var chosen := Player.wheel_sector(p.wheel_vec, n) if p.wheel_vec.length() > 0.3 else Game.weapon
		overlay.draw_circle(c, 175 * sc, Color(0, 0, 0, 0.55))
		for i in n:
			var a := TAU * i / n - PI * 0.5
			var at := c + Vector2(cos(a), sin(a)) * 118 * sc
			var id: String = Game.weapons[i]
			var w := Arsenal.get_def(id)
			overlay.draw_circle(at, 44 * sc, Color(0.1, 0.35, 0.22, 0.95) if i == chosen else Color(0.08, 0.1, 0.1, 0.9))
			overlay.draw_arc(at, 44 * sc, 0, TAU, 24, GOLD if i == chosen else Color(1, 1, 1, 0.3), 2.5)
			_text(at + Vector2(-44 * sc, 2), w.name, fs.call(15), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 88 * sc)
			if not w.get("melee", false):
				_text(at + Vector2(-44 * sc, 20 * sc), str(Game.rounds(id)), fs.call(14), GOLD, HORIZONTAL_ALIGNMENT_CENTER, 88 * sc)
	if (Input.is_action_pressed("aim") and not p.in_vehicle()) or (p.in_vehicle() and Arsenal.get_def(wname).get("driveby", false)):
		var c := s * 0.5
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			overlay.draw_line(c + d * 6, c + d * 15, Color.WHITE, 2.0)
	if fade > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, fade))
	if banner_t > 0.0:
		var a := minf(1.0, banner_t * 2.0)
		overlay.draw_rect(Rect2(0, s.y * 0.34, s.x, 130 * sc), Color(0, 0, 0, 0.5 * a))
		_text(Vector2(0, s.y * 0.34 + 66 * sc), banner_title, fs.call(62), Color(banner_col, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_text(Vector2(0, s.y * 0.34 + 106 * sc), banner_sub, fs.call(22), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_draw_dialogue(s, fs)

func _draw_cinema(s: Vector2, _sc: float, fs: Callable) -> void:
	overlay.draw_rect(Rect2(0, 0, s.x, s.y * 0.1), Color.BLACK)
	overlay.draw_rect(Rect2(0, s.y * 0.92, s.x, s.y * 0.08 + 1), Color.BLACK)
	_draw_dialogue(s, fs)

func _draw_dialogue(s: Vector2, fs: Callable) -> void:
	if not dialogue.is_empty():
		var box := Rect2(s.x * 0.14, s.y - 190, s.x * 0.72, 150)
		overlay.draw_rect(box, Color(0.02, 0.07, 0.05, 0.93))
		overlay.draw_rect(box, GOLD, false, 3.0)
		var line: Array = dialogue[0]
		if line[0] != "":
			_text(box.position + Vector2(20, 32), line[0], fs.call(22), GOLD)
		var f := ThemeDB.fallback_font
		overlay.draw_multiline_string(f, box.position + Vector2(20, 62), line[1], HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 40, fs.call(19), 4, Color.WHITE)
		_text(box.position + Vector2(box.size.x - 200, box.size.y - 12), "[Interact] continue", fs.call(13), Color(0.7, 0.7, 0.7))

const ARROW_NAMES := ["UP", "DOWN", "LEFT", "RIGHT"]

func _draw_minigame(s: Vector2, sc: float, fs: Callable) -> void:
	var g: Minigames = world.minigames
	if g.kind == "lowrider":
		var line := s.y * 0.66
		var cx := s.x * 0.5
		overlay.draw_rect(Rect2(cx - 170 * sc, s.y * 0.16, 340 * sc, line - s.y * 0.16 + 40), Color(0, 0, 0, 0.5))
		overlay.draw_line(Vector2(cx - 170 * sc, line), Vector2(cx + 170 * sc, line), GOLD, 4.0)
		for n in g.notes:
			var y: float = line - (n[0] - g.t) * 190.0 * sc
			if y < s.y * 0.18 or y > line + 30 or n[2] == 1:
				continue
			var x: float = cx + (n[1] - 1.5) * 80.0 * sc
			overlay.draw_circle(Vector2(x, y), 28 * sc, Color(0.85, 0.3, 0.25) if n[2] < 0 else Color(0.1, 0.5, 0.3))
			_text(Vector2(x - 40 * sc, y + 6), ARROW_NAMES[n[1]], fs.call(15), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80 * sc)
		_text(Vector2(0, s.y * 0.13), "%d / %d" % [g.score, g.notes.size()], fs.call(28), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	elif g.kind == "bench":
		_text(Vector2(0, s.y * 0.3), "%d reps    %ds" % [g.reps, int(Minigames.PRESS_TIME - g.t) + 1], fs.call(30), GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		_bar(Vector2(s.x * 0.5 - 150, s.y * 0.34), 300, g.effort, Color(0.95, 0.6, 0.2))
		_text(Vector2(0, s.y * 0.4), "LEFT  -  RIGHT", fs.call(18), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)

## Silhouettes on a unit square.
const ICONS := {
	"fists": [[0.24, 0.34, 0.5, 0.36], [0.24, 0.26, 0.11, 0.12], [0.37, 0.23, 0.11, 0.14], [0.5, 0.23, 0.11, 0.14], [0.63, 0.27, 0.11, 0.12], [0.32, 0.68, 0.34, 0.16]],
	"bat": [[0.14, 0.72, 0.2, 0.08], [0.28, 0.62, 0.2, 0.12], [0.42, 0.5, 0.2, 0.14], [0.55, 0.36, 0.2, 0.17], [0.66, 0.22, 0.2, 0.18]],
	"pistol": [[0.16, 0.34, 0.68, 0.14], [0.2, 0.48, 0.2, 0.34], [0.4, 0.48, 0.14, 0.1], [0.78, 0.3, 0.06, 0.05]],
	"smg": [[0.18, 0.32, 0.56, 0.18], [0.74, 0.36, 0.16, 0.06], [0.26, 0.5, 0.13, 0.3], [0.48, 0.5, 0.11, 0.34], [0.08, 0.34, 0.1, 0.08]],
	"shotgun": [[0.3, 0.34, 0.62, 0.07], [0.42, 0.43, 0.3, 0.09], [0.14, 0.34, 0.2, 0.16], [0.05, 0.42, 0.13, 0.22], [0.3, 0.5, 0.08, 0.14]],
	"rifle": [[0.24, 0.36, 0.46, 0.16], [0.7, 0.39, 0.25, 0.06], [0.06, 0.38, 0.2, 0.2], [0.34, 0.52, 0.1, 0.18], [0.5, 0.52, 0.12, 0.28], [0.36, 0.26, 0.2, 0.07]],
}

func _weapon_icon(box: Rect2, id: String) -> void:
	overlay.draw_rect(box, Color(0.02, 0.06, 0.05, 0.72))
	overlay.draw_rect(box, GOLD, false, 2.0)
	for r in ICONS.get(id, []):
		var part := Rect2(box.position + Vector2(r[0], r[1]) * box.size, Vector2(r[2], r[3]) * box.size)
		overlay.draw_rect(part.grow(1.5), Color.BLACK)
	for r in ICONS.get(id, []):
		var part := Rect2(box.position + Vector2(r[0], r[1]) * box.size, Vector2(r[2], r[3]) * box.size)
		overlay.draw_rect(part, Color(0.9, 0.92, 0.9))
