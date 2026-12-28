class_name Menus
extends CanvasLayer
## Title, pause, shop, choice, statistics, faction, archive, wardrobe and settings screens.

var world: Node
var panel: PanelContainer
var box: VBoxContainer
var title_label: Label
var bg: ColorRect
var current := ""
var _remap := ""
var _on_cancel := Callable()

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	bg = ColorRect.new()
	bg.color = Color(0.01, 0.05, 0.035, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.09, 0.07, 0.96)
	sb.border_color = Color(0.95, 0.75, 0.25)
	sb.set_border_width_all(3)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	centre.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	close()

func is_open() -> bool:
	return current != ""

func close() -> void:
	current = ""
	visible = false
	_remap = ""
	_on_cancel = Callable()
	if is_inside_tree():
		get_tree().paused = false

func _open(id: String, heading: String, pause := true) -> void:
	current = id
	visible = true
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	title_label = _label(heading, 30, Color(0.98, 0.8, 0.3))
	get_tree().paused = pause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _label(text: String, size := 17, col := Color.WHITE, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(size * Settings.ui_scale))
	l.add_theme_color_override("font_color", col)
	if wrap > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	else:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l

func _button(text: String, fn: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", int(17 * Settings.ui_scale))
	b.custom_minimum_size.x = 360
	b.pressed.connect(fn)
	(parent if parent != null else box).add_child(b)
	if box.get_children().filter(func(c): return c is Button).size() == 1:
		b.grab_focus.call_deferred()
	return b

func title() -> void:
	_open("title", "PLEIADIAN WARS\nSTREETS OF THE ARCHONS")
	_label("Four gangs. Three cities. One imprisoned world.", 16, Color(0.7, 0.95, 0.8))
	_button("New Game", func(): close(); world.new_game())
	for slot in [1, 2, 3]:
		if FileAccess.file_exists(Game.SAVE_PATH % slot):
			_button("Load slot %d" % slot, func(): close(); world.load_slot(slot))
	_button("Settings", func(): settings(title))
	_button("Quit", func(): get_tree().quit())
	_label("Adapted from The Pleiadian Wars by The Logos / Moshe Reed (CC BY-SA 4.0)", 12, Color(0.6, 0.65, 0.6))

func pause_menu() -> void:
	_open("pause", "PAUSED")
	_button("Resume", func(): close())
	_button("Mission log", mission_log)
	_button("Statistics", stats)
	_button("Factions and territory", factions)
	_button("Sacred manuscripts", archive)
	_button("Save game", func(): slots(true))
	_button("Load game", func(): slots(false))
	_button("Settings", func(): settings(pause_menu))
	_button("Quit to title", func(): world.to_title())

## Where you are in the story, who has other work, and the job you can take up again.
func mission_log() -> void:
	_open("log", "MISSION LOG")
	var ms: Missions = world.missions
	var numerals := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
	if Game.mission_active != "":
		_label("Now: %s" % ms.mission(Game.mission_active).title, 19, Color(1.0, 0.85, 0.3))
		_label(ms.objective(), 16, Color.WHITE, 560.0)
	else:
		var n := ms.next_available()
		if n.is_empty():
			_label("The main story is told.", 19, Color(0.5, 1.0, 0.65))
		else:
			_label("Chapter %s: %s" % [numerals[int(n.chapter)], n.title], 19, Color(1.0, 0.85, 0.3))
			_label("%s is at %s." % ["Master Sean" if n.giver == "sean" else "Sir Jacob", MapData.place(n.start).name], 16)
	var main_done := Game.missions_done.filter(func(id): return not id.begins_with("s_")).size()
	_label("Story %d/%d      Side jobs %d/%d" % [main_done, Game.missions.size(), Game.missions_done.size() - main_done, Game.side_missions.size()], 16)
	for job in ms.side_offers():
		_label("?  %s, %s: %s" % [job.contact, MapData.place(job.start).name, job.title], 15, Color(0.6, 0.85, 1.0), 560.0)
	if ms.redo_id() != "":
		_button("Retry: %s" % ms.mission(ms.redo_id()).title, func():
			close()
			ms.quick_retry())
	_button("Back", pause_menu)

func slots(saving: bool) -> void:
	_open("slots", "SAVE" if saving else "LOAD")
	for slot in [1, 2, 3]:
		var exists := FileAccess.file_exists(Game.SAVE_PATH % slot)
		var b := _button("Slot %d %s" % [slot, "(used)" if exists else "(empty)"], func():
			if saving:
				world.save_slot(slot)
				close()
			else:
				close()
				world.load_slot(slot))
		b.disabled = not saving and not exists
	_button("Back", pause_menu)

func stats() -> void:
	_open("stats", "STATISTICS")
	for s in Game.STATS:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = s.capitalize()
		l.custom_minimum_size.x = 190
		var bar := ProgressBar.new()
		bar.value = Game.stats[s]
		bar.custom_minimum_size = Vector2(240, 18)
		h.add_child(l)
		h.add_child(bar)
		box.add_child(h)
	var total := MapData.PLACES.filter(func(p): return p.get("landmark", false))
	_label("Landmarks found %d/%d" % [total.filter(func(p): return Game.flags.has("seen_" + p.id)).size(), total.size()], 15)
	_label("Sigils painted %d/%d" % [world.sigils.count(), world.sigils.spots.size()], 15)
	_label("Day %d   Missions %d/%d   Manuscripts %d/%d   Daily income $%d" % [Game.day, Game.missions_done.filter(func(id): return not id.begins_with("s_")).size(), Game.missions.size(),
		Game.found_manuscripts.size(), Game.manuscripts.size(), Game.daily_income()], 15)
	_button("Back", pause_menu)

func factions() -> void:
	_open("factions", "THE FOUR BANNERS")
	for id in Game.factions:
		var f: Dictionary = Game.factions[id]
		var rel := "Your house" if id == "brotherhood" else "Relation %d" % int(Game.relations[id])
		_label("%s  -  %s  -  districts %d" % [f.name, rel, Game.owned_count(id)], 19, Color(f.color).lightened(0.35), 620)
		_label("%s  Led by %s. HQ: %s." % [f.creed, f.leader, f.headquarters], 14, Color(0.85, 0.85, 0.85), 620)
	for id in ["locusts", "serpents"]:
		if Game.relations[id] > -60:
			_button("Offer the %s a truce gift ($400)" % Game.factions[id].name, func():
				if Game.pay(400):
					Game.relations[id] = minf(100.0, Game.relations[id] + 15.0)
					Game.train("charisma", 3.0)
					factions())
	_button("Back", pause_menu)

func archive() -> void:
	_open("archive", "SACRED MANUSCRIPTS")
	if Game.found_manuscripts.is_empty():
		_label("None found yet. Look for the floating golden scrolls.")
	for m in Game.manuscripts:
		if Game.found_manuscripts.has(m.id):
			_label(m.title, 18, Color(0.98, 0.8, 0.3), 640)
			_label(m.text, 14, Color(0.9, 0.9, 0.85), 640)
	_button("Back", pause_menu)

func settings(back: Callable) -> void:
	_open("settings", "SETTINGS")
	var redo := func(): Settings.apply(); settings(back)
	_button("CRT filter: %s" % ("on" if Settings.crt else "off"), func(): Settings.crt = not Settings.crt; redo.call())
	_button("Bold outlines: %s" % ("on" if Settings.grade else "off"), func(): Settings.grade = not Settings.grade; redo.call())
	_button("World detail: %s" % ("high" if Settings.detail else "low"), func():
		Settings.detail = not Settings.detail
		world.streamer.refresh()
		redo.call())
	_button("3D resolution: %d%%" % int(Settings.render_scale * 100), func():
		Settings.render_scale = {1.0: 0.75, 0.75: 0.5, 0.5: 1.0}.get(Settings.render_scale, 1.0)
		redo.call())
	_button("Draw distance: %s" % ["near", "normal", "far"][Settings.draw_distance], func():
		Settings.draw_distance = (Settings.draw_distance + 1) % 3
		world.streamer.refresh()
		redo.call())
	_button("Text scale: %d%%" % int(Settings.ui_scale * 100), func():
		Settings.ui_scale = 1.0 if Settings.ui_scale >= 1.5 else Settings.ui_scale + 0.25
		redo.call())
	_button("Volume: %d%%" % int(round(Settings.volume * 100)), func():
		Settings.volume = 0.0 if Settings.volume >= 0.99 else minf(1.0, Settings.volume + 0.2)
		redo.call())
	_button("Mouse sensitivity: %.1f" % Settings.mouse_sens, func():
		Settings.mouse_sens = 0.5 if Settings.mouse_sens >= 2.0 else Settings.mouse_sens + 0.25
		redo.call())
	_button("Remap keys", func(): controls(back))
	_button("Back", back)

func controls(back: Callable) -> void:
	_open("controls", "CONTROLS")
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for a in Settings.ACTIONS:
		var b := _button("%s: %s" % [Settings.ACTIONS[a][0], Settings.key_name(a)], func(): pass, grid)
		b.pressed.connect(func():
			_remap = a
			b.text = "Press a key for %s..." % Settings.ACTIONS[a][0])
		b.set_meta("action", a)
	_button("Reset to defaults", func(): Settings.custom_keys = {}; Settings.setup_input(); Settings.save_settings(); controls(back))
	_button("Back", func(): settings(back))
	_on_cancel = func(): controls(back)

## Generic list screen: entries = [[label, Callable], ...]. Stays open after a purchase.
func shop(heading: String, note: String, entries: Callable) -> void:
	_open("shop", heading)
	if note != "":
		_label(note, 15, Color(0.85, 0.9, 0.85), 460)
	for e in entries.call():
		_button(e[0], func():
			var keep = e[1].call()
			if current != "shop":
				return
			if keep == false:
				close()
			else:
				shop(heading, note, entries))
	_label("Money: $%d" % Game.money, 16, Color(0.5, 0.95, 0.5))
	_button("Leave", func(): close())

func choice(step: Dictionary, cb: Callable) -> void:
	_open("choice", step.prompt)
	for i in step.options.size():
		_button(step.options[i].text, func(): close(); cb.call(i))

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if _remap != "" and e is InputEventKey and e.pressed:
		if e.physical_keycode != KEY_ESCAPE:
			Settings.remap(_remap, e.physical_keycode)
		_remap = ""
		if _on_cancel.is_valid():
			_on_cancel.call()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("pause") and current in ["pause", "stats", "factions", "archive", "slots", "shop"]:
		close()
		get_viewport().set_input_as_handled()
