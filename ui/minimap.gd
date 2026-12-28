class_name MapView
extends Control
## Draws the minimap (circular, player-up) or the full interactive world map.

var world: Node
var full := false
var zoom := 0.09          # pixels per metre
var pan := Vector2.ZERO   # world centre of the full map
var _drag := false

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP if full else Control.MOUSE_FILTER_IGNORE

func open_at(p: Vector3) -> void:
	pan = Vector2(p.x, p.z)
	zoom = 0.16

func _to_screen(p: Vector2, centre: Vector2, rot: float) -> Vector2:
	return size * 0.5 + (p - centre).rotated(rot) * zoom

func from_screen(s: Vector2) -> Vector2:
	return (s - size * 0.5) / zoom + pan

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = minf(0.8, zoom * 1.2)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(0.06, zoom / 1.2)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			Game.waypoint = from_screen(e.position)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			Game.waypoint = null
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE:
		_drag = e.pressed
	if e is InputEventMouseMotion and _drag:
		pan -= e.relative / zoom

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if full:
		var d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		pan += d * delta * 260.0 / zoom
		if Input.is_action_just_pressed("interact"):
			Game.waypoint = pan
		if Input.is_action_just_pressed("sprint"):
			zoom = 0.06 if zoom > 0.3 else zoom * 1.8
	queue_redraw()

func _draw() -> void:
	if world == null or world.player == null:
		return
	var p3: Vector3 = world.player.global_position
	if Vault.contains(p3):
		if not full:
			_draw_vault(p3)
			return
		p3 = Missions.door_of(Missions.room_of(p3))  # the big map shows the way in
	var me := Vector2(p3.x, p3.z)
	var centre := pan if full else me
	var rot: float = 0.0 if full else world.player.cam_yaw
	var font := ThemeDB.fallback_font
	var T := func(p: Vector2) -> Vector2: return _to_screen(p, centre, rot)
	var poly := func(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([T.call(r.position), T.call(Vector2(r.end.x, r.position.y)), T.call(r.end), T.call(Vector2(r.position.x, r.end.y))])
	if full:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.09, 0.97))
		draw_colored_polygon(poly.call(Rect2(-MapData.HALF, -MapData.HALF, MapData.HALF * 2, MapData.HALF * 2)), Color(0.24, 0.26, 0.17))
	else:
		draw_circle(size * 0.5, size.x * 0.5, Color(0.2, 0.22, 0.15, 0.92))
	var H := MapData.HALF
	draw_colored_polygon(poly.call(Rect2(-500, -2200, 2900, 3700)), Color(0.55, 0.45, 0.28, 0.8 if full else 0.5))
	draw_colored_polygon(poly.call(Rect2(-H, MapData.COAST_Z, H * 2, H - MapData.COAST_Z)), Color(0.12, 0.28, 0.44))
	draw_circle(T.call(MapData.LAKE_C), MapData.LAKE_R * 0.82 * zoom, Color(0.12, 0.28, 0.44))
	for d in MapData.DISTRICTS:
		var t: Dictionary = Game.territories.get(d.id, {})
		var col := Color(0.42, 0.42, 0.46)
		if not t.is_empty():
			col = Color(Game.factions[t.owner].color).darkened(0.2)
		draw_colored_polygon(poly.call(d.rect), Color(col, 0.75))
		var pts: PackedVector2Array = poly.call(d.rect)
		pts.append(pts[0])
		draw_polyline(pts, Color(0, 0, 0, 0.6), 1.5)
	for line in MapData.HIGHWAYS:
		for i in line.size() - 1:
			draw_line(T.call(line[i]), T.call(line[i + 1]), Color(0.85, 0.83, 0.75), maxf(2.0, 16.0 * zoom))
	if not full or zoom > 0.25:
		var b := MapData.BLOCK
		var rng := size.x / zoom * 0.75
		for d in MapData.DISTRICTS:
			var r: Rect2 = d.rect
			if not r.grow(rng).has_point(centre):
				continue
			var x := r.position.x
			while x <= r.end.x:
				draw_line(T.call(Vector2(x, r.position.y)), T.call(Vector2(x, r.end.y)), Color(0.75, 0.74, 0.7, 0.8), maxf(1.0, 12.0 * zoom))
				x += b
			var z := r.position.y
			while z <= r.end.y:
				draw_line(T.call(Vector2(r.position.x, z)), T.call(Vector2(r.end.x, z)), Color(0.75, 0.74, 0.7, 0.8), maxf(1.0, 12.0 * zoom))
				z += b
	# GPS route along the street grid
	var goal = world.gps_goal()
	if goal != null:
		var path: PackedVector2Array = world.gps_path(me, goal)
		for i in path.size() - 1:
			draw_line(T.call(path[i]), T.call(path[i + 1]), Color(1.0, 0.35, 0.9, 0.95), 3.0)
	if world.wanted.level > 0:
		draw_circle(T.call(Vector2(world.wanted.last_seen.x, world.wanted.last_seen.z)), Wanted.SEARCH_RADIUS * zoom, Color(1.0, 0.15, 0.1, 0.18))
	var icon := func(p: Vector2, text: String, col: Color) -> void:
		var s: Vector2 = T.call(p)
		if not full:
			var off := s - size * 0.5
			if off.length() > size.x * 0.5 - 9.0:
				s = size * 0.5 + off.normalized() * (size.x * 0.5 - 9.0)
		draw_circle(s, 8.0, Color(0, 0, 0, 0.85))
		draw_string(font, s + Vector2(-4.5, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
	for pl in MapData.PLACES:
		if Game.flags.has("seen_" + pl.id):
			if full or me.distance_to(pl.pos) < 130.0:
				icon.call(pl.pos, pl.icon, Color(1, 0.9, 0.5))
				if full and zoom > 0.14:
					draw_string(font, T.call(pl.pos) + Vector2(11, 5), pl.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	for sp in Stunts.SPRAYS:
		if full or me.distance_to(sp) < 260.0:
			icon.call(sp, "$", Color(0.4, 1.0, 0.8))
	for sg in world.sigils.spots:
		var at := Vector2(sg.pos.x, sg.pos.z)
		if not world.sigils.painted(sg.id) and me.distance_to(at) < 120.0:
			var sp: Vector2 = T.call(at)
			if full or (sp - size * 0.5).length() < size.x * 0.5 - 6.0:
				draw_rect(Rect2(sp - Vector2(4, 4), Vector2(8, 8)), Color(Game.factions[sg.faction].color).lightened(0.35))
	# in a street fight, show who is where
	for f in world.missions.fighters:
		if is_instance_valid(f) and f.alive():
			draw_circle(T.call(Vector2(f.global_position.x, f.global_position.z)), 4.0, Color(Game.factions[f.faction].color).lightened(0.45))
	for e in world.missions.evacuees:
		if is_instance_valid(e) and e.alive():
			var at: Vector2 = T.call(Vector2(e.global_position.x, e.global_position.z))
			draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Color.WHITE if not e.has_meta("sent") else Color(0.5, 1.0, 0.6))
	if Game.mission_active == "":
		for job in world.missions.side_offers():
			icon.call(MapData.place(job.start).pos, "?", Color(0.55, 0.85, 1.0))
	if world.missions.step.has("places"):
		for i in world.missions.step.places.size():
			if not world.missions.heard.has(i):
				icon.call(MapData.place(world.missions.step.places[i]).pos, "*", Color(0.5, 1.0, 0.75))
	var m = world.missions.marker
	if m != null:
		icon.call(Vector2(m.x, m.z), "!", Color(1.0, 0.85, 0.1))
	elif Game.mission_active == "":
		var n: Dictionary = world.missions.next_available()
		if not n.is_empty():
			icon.call(MapData.place(n.start).pos, "S" if n.giver == "sean" else "J", Color(0.4, 1.0, 0.6))
	if world.activities.marker != null:
		var am: Vector3 = world.activities.marker
		icon.call(Vector2(am.x, am.z), "*", Color(0.3, 0.9, 1.0))
	if Game.waypoint != null:
		icon.call(Game.waypoint, "W", Color(1.0, 0.4, 0.9))
	if world.territory.active != "":
		var bp: Vector3 = world.territory.banner_pos(world.territory.active)
		icon.call(Vector2(bp.x, bp.z), "X", Color(1.0, 0.2, 0.2))
	for u in world.wanted.units:
		if is_instance_valid(u):
			draw_circle(T.call(Vector2(u.global_position.x, u.global_position.z)), 3.0, Color(0.3, 0.5, 1.0))
	if full:
		var seen := {}
		for d in MapData.DISTRICTS:
			if not seen.has(d.city):
				seen[d.city] = d.rect
			else:
				seen[d.city] = seen[d.city].merge(d.rect)
		for c in seen:
			var s: Vector2 = T.call(Vector2(seen[c].get_center().x, seen[c].position.y))
			draw_string(font, s + Vector2(-60, -8), c.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.85, 0.4))
		draw_arc(size * 0.5, 9.0, 0, TAU, 16, Color(1, 1, 1, 0.5), 1.0)
		draw_string(font, Vector2(16, size.y - 16), "Wheel: zoom   Middle-drag / move keys: pan   Click or Interact: waypoint   Right click: clear   M: close",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	# player arrow
	var s: Vector2 = T.call(me)
	var yaw: float = world.player.rotation.y if not world.player.in_vehicle() else world.player.vehicle.rotation.y
	var a: float = -yaw + rot
	var tri := PackedVector2Array([s + Vector2(0, -9).rotated(a), s + Vector2(6, 7).rotated(a), s + Vector2(-6, 7).rotated(a)])
	draw_colored_polygon(tri, Color.WHITE)
	if not full:
		draw_arc(size * 0.5, size.x * 0.5 - 1.0, 0, TAU, 48, Color(0.95, 0.75, 0.25), 3.0)
		var north := Vector2(0, -1).rotated(rot) * (size.x * 0.5 - 10.0)
		draw_string(font, size * 0.5 + north + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

## Floor plan of an interior: walls, cover, foes, the goal and the way out.
func _draw_vault(p3: Vector3) -> void:
	var studio := Studio.contains(p3)
	var lab := Lab.contains(p3)
	var archive := Archive.contains(p3)
	var lattice := Lattice.contains(p3)
	var origin: Vector3 = Studio.ORIGIN if studio else (Lab.ORIGIN if lab else (Archive.ORIGIN if archive else (Lattice.ORIGIN if lattice else Vault.ORIGIN)))
	var half: float = Studio.HALF if studio else (Lab.HALF if lab else Vault.HALF)
	var rot: float = world.player.cam_yaw
	var k := size.x * 0.5 / (half * 1.45)
	var T := func(x: float, z: float) -> Vector2: return size * 0.5 + Vector2(x, z).rotated(rot) * k
	var box := func(x: float, z: float, hx: float, hz: float) -> PackedVector2Array:
		return PackedVector2Array([T.call(x - hx, z - hz), T.call(x + hx, z - hz), T.call(x + hx, z + hz), T.call(x - hx, z + hz)])
	draw_circle(size * 0.5, size.x * 0.5, Color(0.08, 0.05, 0.14, 0.94))
	draw_colored_polygon(box.call(0.0, 0.0, half, half), Color(0.2, 0.14, 0.34) if studio else (Color(0.14, 0.26, 0.18) if lab else (Color(0.1, 0.14, 0.34) if archive else Color(0.2, 0.18, 0.26) if lattice else Color(0.3, 0.14, 0.24))))
	var ms: Missions = world.missions
	if studio:
		for s in Studio.SCREENS:
			draw_colored_polygon(box.call(s[0], s[1], maxf(0.8, s[2] * 0.5), maxf(0.8, s[3] * 0.5)), Color(0.55, 0.45, 0.72))
		if ms.step.get("type") == "destroy":
			for i in 3:
				var c: Vector3 = Studio.CORES[i]
				draw_circle(T.call(c.x, c.z), 6.0, Color(0.35, 0.9, 0.5) if world.studio.health[i] <= 0.0 else Color(0.95, 0.3, 1.0))
	elif archive:
		for i in Archive.PILLARS.size():
			var a: Vector3 = Archive.PILLARS[i]
			draw_circle(T.call(a.x, a.z), 6.0, Color(1.0, 0.82, 0.35) if world.missions.heard.has(i) else Color(0.3, 0.7, 1.0))
	elif lattice:
		for i in Lattice.THRONES.size():
			var a: Vector3 = Lattice.THRONES[i]
			draw_circle(T.call(a.x, a.z), 5.0, Color(1.0, 0.82, 0.35) if world.missions.heard.has(i) else Color(0.5, 0.45, 0.7))
		if ms.step.get("type") == "destroy":
			for i in 3:
				var c: Vector3 = Lattice.CORES[i]
				draw_circle(T.call(c.x, c.z), 6.0, Color(0.35, 0.9, 0.5) if world.lattice.health[i] <= 0.0 else Color(1.0, 0.7, 0.2))
	elif lab:
		for t in Lab.TANKS:
			draw_circle(T.call(t[0], t[1]), 4.0, Color(0.4, 0.8, 0.5))
		if ms.step.get("type") == "lamps":
			for i in Lab.LAMPS.size():
				var l: Vector3 = Lab.LAMPS[i]
				draw_circle(T.call(l.x, l.z), 5.0, Lab.LAMP_COLOURS[i] if world.lab.is_lit(i) else Lab.LAMP_COLOURS[i].darkened(0.5))
	else:
		for x in Vault.PILLARS_X:
			for z in Vault.PILLARS_Z:
				draw_colored_polygon(box.call(x, z, 1.6, 1.6), Color(0.55, 0.45, 0.62))
		var cell: PackedVector2Array = box.call(Vault.CELL.x, Vault.CELL.z, 3.0, 3.0)
		cell.append(cell[0])
		draw_polyline(cell, Color(0.93, 0.9, 0.8), 2.0)
		if ms.step.get("type") == "activate":
			for i in 3:
				var v: Vector3 = Vault.VALVES[i]
				draw_circle(T.call(v.x, v.z), 6.0, Color(0.35, 0.9, 0.5) if ms.valves_done.has(i) else Color(0.95, 0.3, 0.2))
	draw_colored_polygon(box.call(0.0, 28.5, 2.0, 1.2), Color(0.3, 0.9, 1.0))
	for n in world.population.peds:
		if is_instance_valid(n) and n.alive() and Vault.contains(n.global_position):
			var at: Vector3 = n.global_position - origin
			draw_circle(T.call(at.x, at.z), 4.0, Color(0.4, 0.95, 1.0) if n.kind == "ally" else Color(1.0, 0.35, 0.3))
			if ms.step.get("type") == "sneak" and not ms.alarmed:  # which way they are looking
				var f: Vector3 = -n.global_transform.basis.z
				draw_colored_polygon(PackedVector2Array([T.call(at.x, at.z),
					T.call(at.x + f.rotated(Vector3.UP, 0.9).x * 9.0, at.z + f.rotated(Vector3.UP, 0.9).z * 9.0),
					T.call(at.x + f.rotated(Vector3.UP, -0.9).x * 9.0, at.z + f.rotated(Vector3.UP, -0.9).z * 9.0)]), Color(1.0, 0.8, 0.2, 0.25))
	var m = ms.marker
	if m != null and Vault.contains(m):
		var at: Vector3 = m - origin
		draw_arc(T.call(at.x, at.z), 9.0, 0, TAU, 16, Color(1.0, 0.85, 0.1), 3.0)
	var here: Vector3 = p3 - origin
	var me: Vector2 = T.call(here.x, here.z)
	var a: float = -world.player.rotation.y + rot
	draw_colored_polygon(PackedVector2Array([me + Vector2(0, -9).rotated(a), me + Vector2(6, 7).rotated(a), me + Vector2(-6, 7).rotated(a)]), Color.WHITE)
	draw_arc(size * 0.5, size.x * 0.5 - 1.0, 0, TAU, 48, Color(0.95, 0.75, 0.25), 3.0)
