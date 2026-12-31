extends RefCounted
## Trigger des PS5-Controllers: Gas und Bremse geben Widerstand, an der Haftgrenze pulsiert die Bremse wie bei ABS.
## Godot kann sie nicht ansteuern. Deshalb reicht ein kleines Programm fertige Daten an den Controller weiter: unter Windows
## GroupP-Trigger.exe (tools/trigger, dort steht auch, wie es angesprochen wird), unter Linux die paar Zeilen Shell in LINUX.
## Es startet nur, wenn ein PS5-Controller angeschlossen und die Einstellung nicht AUS ist, und läuft über Szenenwechsel weiter.

const HELPER := "GroupP-Trigger.exe"
const LINUX := """S=${1:-/sys/class/hidraw}; D=${2:-/dev}; dev=; last=
look() {
	dev=
	for p in "$S"/hidraw*; do
		[ -r "$p/device/uevent" ] || continue
		while read -r id; do case "$id" in HID_ID=*) break ;; esac; done < "$p/device/uevent"
		case "$id" in HID_ID=*:0000054C:00000CE6|HID_ID=*:0000054C:00000DF2) ;; *) continue ;; esac
		[ -w "$D/${p##*/}" ] || continue
		dev=$D/${p##*/}
		case "$id" in HID_ID=0005*) echo B ;; *) echo U ;; esac
		return
	done
	echo N
}
while read -r line; do
	case "$line" in
		"?") look ;;
		z*) last=${line#z} ;;
		*) [ -z "$dev" ] || printf "$line" > "$dev" 2>/dev/null || { dev=; echo N; } ;;
	esac
done
[ -z "$dev" ] || printf "$last" > "$dev" 2>/dev/null
"""

## Stufen wie in Settings.TRIGGER_NAMES: AUS, LEICHT, MITTEL, STARK. Kraft 0 bis 8
const GAS := [0, 1, 2, 4]
const BRAKE := [Vector2i(0, 0), Vector2i(1, 2), Vector2i(1, 4), Vector2i(2, 7)]   ## Kraft am Anfang und am Ende des Wegs
const PULSE := [0, 2, 4, 6]
const PULSE_HZ := 15
const PULSE_HOLD := 120            ## ms, damit das Pulsieren nicht flackert
const PULSE_SPEED := 15.0          ## km/h, darunter bremst das Auto ruhig
const GAP := 50                    ## ms zwischen zwei Paketen; warum sparsam, steht in haptics.gd
const PADS := ["4c050000e60c", "4c050000f20d"]   ## Sony DualSense und DualSense Edge in der Kennung von SDL

static var level := 1
static var bus := ""               ## "U" = Kabel, "B" = Bluetooth, "N" = nicht erreichbar, leer = noch keine Antwort
static var _io: FileAccess
static var _pid := 0
static var _broken := false        ## startet nicht oder ist abgestürzt: erst beim nächsten Anstecken wieder versuchen
static var _rest := PackedByteArray()
static var _sent := []
static var _sent_at := 0
static var _pulse_until := 0
static var fake_pad := false       ## für Tests ohne Controller
static var fake_helper := []       ## für Tests: [Programm, Argumente]


## Hängt ein PS5-Controller am Rechner?
static func pad_there() -> bool:
	return fake_pad or Input.get_connected_joypads().any(func(d: int) -> bool:
		var guid := Input.get_joy_guid(d).to_lower()
		return PADS.any(func(id: String) -> bool: return id in guid))


## Beim Fahren jeden Tick; weak und strong = laufende Vibration, sie steckt im selben Paket
static func drive(car: Node, weak: float, strong: float) -> void:
	if not _ready_to_send():
		return
	var now := Time.get_ticks_msec()
	if car.brake_limit and float(car.speed_kmh) > PULSE_SPEED:
		_pulse_until = now + PULSE_HOLD
	_want([0 if car.engine_dead else GAS[level], level, now < _pulse_until], weak, strong)


## Zum Ausprobieren auf der Seite STEUERUNG
static func preview() -> void:
	if _ready_to_send():
		_want([GAS[level], level, false], 0.0, 0.0)


## Alles locker lassen
static func off(weak := 0.0, strong := 0.0) -> void:
	if _pid != 0 and not _sent.is_empty() and _sent != [0, 0, false]:
		_sent_at = 0
		_want([0, 0, false], weak, strong)


## Controller angesteckt oder abgezogen
static func pads_changed() -> void:
	_broken = false
	if _pid != 0:
		_ask()


## Programm schon beim Laden starten, sonst ruckelt es beim Losfahren
static func warm_up() -> void:
	_ready_to_send()


static func close() -> void:
	if _pid == 0:
		return
	_io.close()   # daran merkt es, dass Schluss ist, und lässt die Trigger los
	_io = null
	_pid = 0
	bus = ""
	_sent = []


static func _ready_to_send() -> bool:
	if level == 0 or not pad_there():
		if _pid != 0:
			off()
			close()
		return false
	if _pid == 0 and not _broken:
		_open()
	if _pid == 0:
		return false
	_read()
	return bus == "U" or bus == "B"


static func helper_path() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://tools/trigger/" + HELPER)
	return OS.get_executable_path().get_base_dir().path_join(HELPER)


static func _open() -> void:
	var run := {}
	if not fake_helper.is_empty():
		run = OS.execute_with_pipe(fake_helper[0], fake_helper[1], false)
	elif OS.get_name() == "Windows" and FileAccess.file_exists(helper_path()):
		run = OS.execute_with_pipe(helper_path(), [], false)
	elif OS.get_name() == "Linux":
		run = OS.execute_with_pipe("/bin/sh", ["-c", LINUX], false)
	if run.is_empty():
		_broken = true
		bus = "N"
		return
	_io = run.stdio
	_pid = run.pid
	_rest.clear()
	_ask()


static func _ask() -> void:
	bus = ""
	_sent = []
	_line("?")


static func _read() -> void:
	if not OS.is_process_running(_pid):
		close()
		_broken = true
		bus = "N"
		return
	var ready := _io.get_length()   # erst fragen: Lesen aus der leeren Leitung macht sie unbrauchbar
	if ready > 0:
		_rest.append_array(_io.get_buffer(ready))
	var end := _rest.rfind(10)
	if end < 0:
		return
	bus = _rest.slice(0, end).get_string_from_ascii().strip_edges().right(1)
	_rest = _rest.slice(end + 1)
	_sent = []
	if bus != "N":
		_line("z" + _text(report(bus, 0, 0, false, 0.0, 0.0)))


static func _want(state: Array, weak: float, strong: float) -> void:
	if state == _sent or Time.get_ticks_msec() - _sent_at < GAP:
		return
	_sent = state
	_sent_at = Time.get_ticks_msec()
	_line(_text(report(bus, state[0], state[1], state[2], weak, strong)))


static func _line(s: String) -> void:
	_io.store_buffer((s + "\n").to_ascii_buffer())
	_io.flush()


## Jedes Byte als \ooo, das versteht auch printf in der Shell
static func _text(bytes: PackedByteArray) -> String:
	var out := ""
	for b in bytes:
		out += "\\%d%d%d" % [b >> 6, (b >> 3) & 7, b & 7]
	return out


## Ein Paket für den Controller. Aufbau wie in SDL (SDL_hidapi_ps5.c, DS5EffectsState_t); darin gelten nur die Trigger und
## die Vibration. Die muss mit, sonst schaltet ein Paket ohne sie die laufende ab.
static func report(to: String, gas: int, brake: int, pulse: bool, weak: float, strong: float) -> PackedByteArray:
	var wireless := to == "B"
	var b := PackedByteArray()
	b.resize(78 if wireless else 48)
	b[0] = 0x31 if wireless else 0x02
	if wireless:
		b[2] = 0x10
	var at := 3 if wireless else 1
	b[at] = 0x04 | 0x08
	if weak > 0.0 or strong > 0.0:
		b[at] |= 0x01 | 0x02
		b[at + 2] = int(clampf(weak, 0.0, 1.0) * 127.0)
		b[at + 3] = int(clampf(strong, 0.0, 1.0) * 127.0)
	var gas_zones := []
	var brake_zones := []
	for i in 10:
		gas_zones.append(gas if i >= 1 else 0)
		brake_zones.append(0 if i < 1 or brake == 0 else (PULSE[brake] if pulse else roundi(lerpf(BRAKE[brake].x, BRAKE[brake].y, (i - 1) / 8.0))))
	_effect(b, at + 10, gas_zones, 0)
	_effect(b, at + 21, brake_zones, PULSE_HZ if pulse else 0)
	if wireless:
		b.encode_u32(74, _crc(b.slice(0, 74)))
	return b


## Elf Bytes für einen Trigger: Kraft 0 bis 8 in zehn Abschnitten des Wegs; hz > 0 = er vibriert statt zu drücken
static func _effect(b: PackedByteArray, at: int, zones: Array, hz: int) -> void:
	var active := 0
	var force := 0
	for i in 10:
		if zones[i] > 0:
			active |= 1 << i
			force |= (int(zones[i]) - 1) << (3 * i)
	if active == 0:
		b[at] = 0x05
		return
	b[at] = 0x26 if hz > 0 else 0x21
	b.encode_u16(at + 1, active)
	b.encode_u32(at + 3, force)
	b[at + 9] = hz


## Prüfsumme, die der Controller über Bluetooth verlangt; 0xA2 gehört zum Funkpaket und zählt mit
static func _crc(bytes: PackedByteArray) -> int:
	var c := 0xFFFFFFFF
	for v: int in PackedByteArray([0xA2]) + bytes:
		c ^= v
		for k in 8:
			c = (c >> 1) ^ (0xEDB88320 if c & 1 else 0)
	return c ^ 0xFFFFFFFF
