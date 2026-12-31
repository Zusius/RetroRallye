extends RefCounted
## Tastenbelegung: ändert die Aktionen aus project.godot. Je Aktion eine Taste und ein Knopf (oder eine Richtung) am
## Controller; die Pfeiltasten bleiben zusätzlich, bis man sie anders vergibt. In user://settings.cfg stehen unter
## [keys] und [pad] nur die Abweichungen von der Grundeinstellung.

const ACTIONS := [["throttle", "GAS"], ["brake", "BREMSE"], ["steer_left", "LINKS"], ["steer_right", "RECHTS"], ["handbrake", "HANDBREMSE"],
	["camera_toggle", "KAMERA"], ["reset_car", "ZURÜCKSETZEN"], ["restart_stage", "NEUSTART"], ["music_song_next", "NÄCHSTES LIED"],
	["music_song_prev", "LIED ZURÜCK"], ["music_list_next", "PLAYLIST VOR"], ["music_list_prev", "PLAYLIST ZURÜCK"]]
## Fest vergeben: Pause, Bestenliste, Ghosts und die Funktionstasten
const FIXED_KEYS := [KEY_ESCAPE, KEY_TAB, KEY_G, KEY_META, KEY_PRINT]
const FIXED_BUTTONS := [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
const KEY_NAMES := {KEY_SPACE: "LEERTASTE", KEY_UP: "PFEIL HOCH", KEY_DOWN: "PFEIL RUNTER", KEY_LEFT: "PFEIL LINKS", KEY_RIGHT: "PFEIL RECHTS",
	KEY_BACKSPACE: "RÜCKTASTE", KEY_ENTER: "ENTER", KEY_KP_ENTER: "NUM ENTER", KEY_SHIFT: "UMSCHALT", KEY_CTRL: "STRG", KEY_ALT: "ALT",
	KEY_CAPSLOCK: "FESTSTELL", KEY_INSERT: "EINFG", KEY_DELETE: "ENTF", KEY_HOME: "POS 1", KEY_END: "ENDE", KEY_PAGEUP: "BILD HOCH",
	KEY_PAGEDOWN: "BILD RUNTER"}
const PS := {JOY_BUTTON_A: "X", JOY_BUTTON_B: "O", JOY_BUTTON_X: "VIERECK", JOY_BUTTON_Y: "DREIECK", JOY_BUTTON_BACK: "CREATE",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_MISC1: "MIKRO", JOY_BUTTON_TOUCHPAD: "TOUCHPAD"}
const XBOX := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "VIEW",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_MISC1: "TEILEN", JOY_BUTTON_TOUCHPAD: "-"}
const DPAD := {JOY_BUTTON_DPAD_UP: "KREUZ HOCH", JOY_BUTTON_DPAD_DOWN: "KREUZ RUNTER", JOY_BUTTON_DPAD_LEFT: "KREUZ LINKS",
	JOY_BUTTON_DPAD_RIGHT: "KREUZ RECHTS"}
const STICKS := ["L LINKS", "L RECHTS", "L HOCH", "L RUNTER", "R LINKS", "R RECHTS", "R HOCH", "R RUNTER"]
const AXIS_ON := 0.6                 ## so weit muss Stick oder Trigger bewegt sein, um zu zählen

static var keys := {}                ## Aktion -> Tasten (physisch), die erste steht im Menü
static var pads := {}                ## Aktion -> "b<Knopf>", "a<Achse>+" oder "a<Achse>-", leer = nichts


## Grundeinstellung einer Aktion: [Tasten, Knopf]
static func _default(action: String) -> Array:
	var out := [[], ""]
	for e: InputEvent in ProjectSettings.get_setting("input/" + action).events:
		if e is InputEventKey:
			out[0].append(int(e.physical_keycode))
		else:
			out[1] = code_of(e)
	return out


static func reset() -> void:
	for a: Array in ACTIONS:
		var d := _default(a[0])
		keys[a[0]] = d[0]
		pads[a[0]] = d[1]
	_apply()


static func load_from(cf: ConfigFile) -> void:
	reset()
	for a: Array in ACTIONS:
		var k: Variant = cf.get_value("keys", a[0], 0)
		if k is Array:
			keys[a[0]] = k.filter(func(v: Variant) -> bool: return v is int and v > 0)
		var p: Variant = cf.get_value("pad", a[0], 0)
		if p is String and (p == "" or _event(p) != null):
			pads[a[0]] = p
	_apply()


static func save_to(cf: ConfigFile) -> void:
	for part: String in ["keys", "pad"]:
		if cf.has_section(part):
			cf.erase_section(part)
	for a: Array in ACTIONS:
		var d := _default(a[0])
		if keys[a[0]] != d[0]:
			cf.set_value("keys", a[0], keys[a[0]])
		if pads[a[0]] != d[1]:
			cf.set_value("pad", a[0], pads[a[0]])


## Taste vergeben. Hat sie schon eine andere Aktion, bekommt die dafür die alte Taste.
static func bind_key(action: String, code: int) -> void:
	var old: int = keys[action][0] if not keys[action].is_empty() else 0
	for a: Array in ACTIONS:
		if a[0] != action and code in keys[a[0]]:
			var first: bool = keys[a[0]][0] == code
			keys[a[0]].erase(code)
			if first and old > 0:
				keys[a[0]].push_front(old)
	keys[action].erase(code)
	keys[action].erase(old)
	keys[action].push_front(code)
	_apply()


static func bind_pad(action: String, code: String) -> void:
	_swap_pad(action, code)
	# Lenken auf einem Stick: die Gegenrichtung gehört zur anderen Seite
	if action in ["steer_left", "steer_right"] and code.begins_with("a") and int(code[1]) < JOY_AXIS_TRIGGER_LEFT:
		_swap_pad("steer_right" if action == "steer_left" else "steer_left", code.left(2) + ("-" if code.ends_with("+") else "+"))
	_apply()


static func _swap_pad(action: String, code: String) -> void:
	for a: Array in ACTIONS:
		if a[0] != action and pads[a[0]] == code:
			pads[a[0]] = pads[action]
	pads[action] = code


static func _apply() -> void:
	for a: Array in ACTIONS:
		InputMap.action_erase_events(a[0])
		for k: int in keys[a[0]]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(a[0], e)
		if pads[a[0]] != "":
			InputMap.action_add_event(a[0], _event(pads[a[0]]))


## Eingabe als Kurzform für pads; leer, wenn sie nicht zählt (halb gezogener Trigger, Tastatur)
static func code_of(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		return "b%d" % e.button_index
	if e is InputEventJoypadMotion and absf(e.axis_value) > AXIS_ON and e.axis <= JOY_AXIS_TRIGGER_RIGHT:
		return "a%d%s" % [e.axis, "+" if e.axis_value > 0.0 else "-"]
	return ""


static func _event(code: String) -> InputEvent:
	if code.begins_with("b") and code.substr(1).is_valid_int():
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = clampi(int(code.substr(1)), 0, JOY_BUTTON_MAX - 1) as JoyButton
		return b
	if code.length() == 3 and code[0] == "a" and code[1].is_valid_int() and int(code[1]) <= JOY_AXIS_TRIGGER_RIGHT and code[2] in "+-":
		var m := InputEventJoypadMotion.new()
		m.device = -1
		m.axis = int(code[1]) as JoyAxis
		m.axis_value = 1.0 if code[2] == "+" else -1.0
		return m
	return null


# --- Namen für die Menüs ---------------------------------------------------------

static func pad_there() -> bool:
	return not Input.get_connected_joypads().is_empty()


## Heißen die Knöpfe A, B, X, Y? Sonst gelten die Namen von PlayStation.
static func xbox() -> bool:
	var pads_there := Input.get_connected_joypads()
	var name := Input.get_joy_name(pads_there[0]).to_lower() if not pads_there.is_empty() else ""
	return ["xbox", "x-box", "xinput", "360"].any(func(s: String) -> bool: return s in name)


static func button_name(b: int) -> String:
	return DPAD.get(b, (XBOX if xbox() else PS).get(b, "KNOPF %d" % b))


static func key_text(action: String) -> String:
	return key_name(keys[action][0]) if not keys[action].is_empty() else "-"


static func pad_text(action: String) -> String:
	var code: String = pads[action]
	if code == "":
		return "-"
	if code[0] == "b":
		return button_name(int(code.substr(1)))
	var axis := int(code[1])
	if axis >= JOY_AXIS_TRIGGER_LEFT:
		return ("LT" if xbox() else "L2") if axis == JOY_AXIS_TRIGGER_LEFT else ("RT" if xbox() else "R2")
	return "STICK " + STICKS[axis * 2 + int(code[2] == "+")]


## Beschriftung der Taste auf dieser Tastatur
static func key_name(physical: int) -> String:
	if KEY_NAMES.has(physical):
		return KEY_NAMES[physical]
	var code := physical as Key
	if DisplayServer.get_name() != "headless":   # dort gibt es keine Tastatur
		code = DisplayServer.keyboard_get_keycode_from_physical(code)
	if code == KEY_NONE:
		code = physical as Key
	return String.chr(code).to_upper() if code < KEY_SPECIAL else OS.get_keycode_string(code).to_upper().replace("KP ", "NUM ")


## Knopf oder Taste für Hinweise im Menü
static func ok() -> String:
	return button_name(JOY_BUTTON_A) if pad_there() else "ENTER"


static func back() -> String:
	return button_name(JOY_BUTTON_B) if pad_there() else "ESC"
