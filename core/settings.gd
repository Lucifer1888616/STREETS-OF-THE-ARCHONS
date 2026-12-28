extends Node
## Input map, remapping and graphics options. Persisted to user://settings.cfg.

const PATH := "user://settings.cfg"

# action: [label, keys, mouse buttons, joy buttons, joy axis [axis, sign]]
const ACTIONS := {
	"move_forward": ["Move forward / Accelerate", [KEY_W, KEY_UP], [], [], [JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": ["Move back / Brake", [KEY_S, KEY_DOWN], [], [], [JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": ["Move left / Steer left", [KEY_A, KEY_LEFT], [], [], [JOY_AXIS_LEFT_X, -1.0]],
	"move_right": ["Move right / Steer right", [KEY_D, KEY_RIGHT], [], [], [JOY_AXIS_LEFT_X, 1.0]],
	"walk": ["Walk (hold)", [KEY_ALT], [], []],
	"sprint": ["Sprint / Boost", [KEY_SHIFT], [], [JOY_BUTTON_A]],
	"jump": ["Jump / Handbrake / Ascend", [KEY_SPACE], [], [JOY_BUTTON_X]],
	"crouch": ["Crouch / Dive / Descend", [KEY_CTRL, KEY_C], [], [JOY_BUTTON_LEFT_STICK]],
	"interact": ["Interact / Talk", [KEY_E], [], [JOY_BUTTON_B]],
	"vehicle": ["Enter / Exit vehicle", [KEY_F], [], [JOY_BUTTON_Y]],
	"attack": ["Attack / Fire", [KEY_J], [MOUSE_BUTTON_LEFT], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"aim": ["Free aim", [KEY_K], [MOUSE_BUTTON_RIGHT], [], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"lock_on": ["Lock on target", [KEY_TAB], [MOUSE_BUTTON_MIDDLE], [JOY_BUTTON_RIGHT_STICK]],
	"weapon_next": ["Next weapon", [KEY_Q], [MOUSE_BUTTON_WHEEL_UP], [JOY_BUTTON_RIGHT_SHOULDER]],
	"radio": ["Next radio station", [KEY_R], [], [JOY_BUTTON_LEFT_SHOULDER]],
	"horn": ["Horn", [KEY_B], [], [JOY_BUTTON_DPAD_LEFT]],
	"hydraulics": ["Lowrider hydraulics", [KEY_H], [], [JOY_BUTTON_DPAD_UP]],
	"recruit": ["Recruit / dismiss companion", [KEY_G], [], [JOY_BUTTON_DPAD_DOWN]],
	"map": ["World map", [KEY_M], [], [JOY_BUTTON_BACK]],
	"retry": ["Retry failed mission", [KEY_Y], [], [JOY_BUTTON_DPAD_RIGHT]],
	"pause": ["Pause menu", [KEY_ESCAPE, KEY_P], [], [JOY_BUTTON_START]],
}

var crt := false
var grade := true
var detail := true   # grass, kerbs and ground clutter
var render_scale := 1.0
var draw_distance := 1  # 0 near, 1 normal, 2 far
var ui_scale := 1.0
var volume := 0.8
var mouse_sens := 1.0
var custom_keys := {}  # action -> keycode

signal changed

func _ready() -> void:
	load_settings()
	setup_input()

func setup_input() -> void:
	for action: String in ACTIONS:
		var d: Array = ACTIONS[action]
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.25)
		var keys: Array = [custom_keys[action]] if custom_keys.has(action) else d[1]
		for k in keys:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		for b in d[2]:
			var m := InputEventMouseButton.new()
			m.button_index = b
			InputMap.action_add_event(action, m)
		for b in d[3]:
			var j := InputEventJoypadButton.new()
			j.button_index = b
			InputMap.action_add_event(action, j)
		if d.size() > 4:
			var a := InputEventJoypadMotion.new()
			a.axis = d[4][0]
			a.axis_value = d[4][1]
			InputMap.action_add_event(action, a)

func key_name(action: String) -> String:
	var k: int = custom_keys.get(action, ACTIONS[action][1][0])
	return OS.get_keycode_string(k)

func remap(action: String, keycode: int) -> void:
	custom_keys[action] = keycode
	setup_input()
	save_settings()

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	if is_inside_tree():
		get_viewport().scaling_3d_scale = render_scale
	changed.emit()
	save_settings()

func save_settings() -> void:
	var c := ConfigFile.new()
	for p in ["crt", "grade", "detail", "render_scale", "draw_distance", "ui_scale", "volume", "mouse_sens", "custom_keys"]:
		c.set_value("s", p, get(p))
	c.save(PATH)

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	for p in ["crt", "grade", "detail", "render_scale", "draw_distance", "ui_scale", "volume", "mouse_sens", "custom_keys"]:
		set(p, c.get_value("s", p, get(p)))
