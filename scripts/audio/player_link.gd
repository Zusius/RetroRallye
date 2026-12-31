extends Node
## AUX im Autoradio: welches Lied läuft gerade in Spotify, im Browser oder einem anderen Player auf diesem Rechner?
## Der Ton kommt weiter von dort, das Spiel zeigt nur an und schaltet weiter. Kein Konto, nichts geht ins Internet.
## Windows: GroupP-Radio.exe neben dem Spiel (Quelltext tools/radio). Linux: busctl fragt die Player über MPRIS.
## music.gd schaltet das hier nur an, solange irgendwo AUX gewählt ist.

signal changed   ## anderes Lied oder anderer Zustand

enum State { NONE, PAUSED, PLAYING, BROKEN }   ## kein Player offen, Pause, läuft, geht auf diesem Rechner nicht

const HELPER := "GroupP-Radio.exe"
const RETRY := 5.0             ## bricht die Leitung ab, neuer Versuch nach (s)
const MPRIS := "org.mpris.MediaPlayer2"
const MPRIS_AT := "/org/mpris/MediaPlayer2"
const MPRIS_CALLS := {"n": "Next", "p": "Previous", "a": "Play", "s": "Pause"}
## Jede Sekunde eine Zeile, auch wenn sich nichts ändert: Ist das Spiel weg, bricht das Schreiben ab und das Skript endet
const LINUX := "command -v busctl >/dev/null || { echo X; exit; }
while :; do
	best= state=
	for n in $(busctl --user --no-legend list 2>/dev/null | while read -r n rest; do echo \"$n\"; done); do
		case $n in org.mpris.MediaPlayer2.playerctld) continue;; org.mpris.MediaPlayer2.*) ;; *) continue;; esac
		case $(busctl --user get-property \"$n\" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player PlaybackStatus 2>/dev/null) in
			*Playing*) best=$n state=P; break;;
			*Paused*) [ -n \"$best\" ] || { best=$n; state=S; };;
		esac
	done
	if [ -n \"$best\" ]; then
		printf '%s\\t%s\\t' \"$state\" \"$best\"
		busctl --user --json=short get-property \"$best\" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player Metadata 2>/dev/null || echo
	else echo N; fi || exit
	sleep 1
done"

var state := State.NONE
var artist := ""
var title := ""
var _io: FileAccess
var _pid := 0
var _rest := PackedByteArray()
var _on := false
var _wait := 0.0
var _player := ""              ## Linux: Name des Players auf dem Bus


## An und aus. Beim Ausschalten bleibt der Player selbst, wie er ist.
func set_on(on: bool) -> void:
	if on == _on:
		return
	_on = on
	_wait = 0.0
	if not on:
		_close()
		_set_state(State.NONE, "", "")


## n = nächstes Lied, p = voriges, a = abspielen, s = Pause
func send(what: String) -> void:
	if _pid == 0 or state in [State.NONE, State.BROKEN]:
		return
	if OS.get_name() == "Windows":
		_io.store_8(what.unicode_at(0))
		_io.flush()
	else:
		OS.create_process("busctl", ["--user", "call", _player, MPRIS_AT, MPRIS + ".Player", MPRIS_CALLS[what]])


func _process(delta: float) -> void:
	if not _on:
		return
	if _pid == 0:
		_wait -= delta
		if _wait <= 0.0:
			_open()
		return
	if OS.is_process_running(_pid):
		_read()
	else:
		_close()
		_wait = RETRY
		if state != State.BROKEN:
			_set_state(State.NONE, "", "")


func _exit_tree() -> void:
	_close()


static func helper_path() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://tools/radio/" + HELPER)
	return OS.get_executable_path().get_base_dir().path_join(HELPER)


func _open() -> void:
	var run := {}
	match OS.get_name():
		"Windows":
			if FileAccess.file_exists(helper_path()):
				run = OS.execute_with_pipe(helper_path(), [], false)
		"Linux":
			run = OS.execute_with_pipe("/bin/sh", ["-c", LINUX], false)
	if run.is_empty():
		_on = false   # kein weiterer Versuch, bis AUX neu gewählt wird
		_set_state(State.BROKEN, "", "")
		return
	_io = run.stdio
	_pid = run.pid
	_rest.clear()


func _close() -> void:
	if _pid == 0:
		return
	_io.close()   # daran merkt es die Hilfsdatei
	_io = null
	if OS.get_name() != "Windows":
		OS.kill(_pid)
	_pid = 0


func _read() -> void:
	var ready := _io.get_length()   # erst fragen: Lesen aus der leeren Leitung macht sie unbrauchbar
	if ready > 0:
		_rest.append_array(_io.get_buffer(ready))
	var end := _rest.rfind(10)
	if end < 0:
		return
	var lines := _rest.slice(0, end).get_string_from_utf8().split("\n")
	_rest = _rest.slice(end + 1)
	_take(lines[-1])   # nur der letzte Stand zählt


func _take(line: String) -> void:
	var part := line.strip_edges(false, true).split("\t")
	match part[0]:
		"N":
			_set_state(State.NONE, "", "")
		"X":
			_on = false
			_close()
			_set_state(State.BROKEN, "", "")
		"P", "S":
			var who := part[1] if part.size() > 1 else ""
			var what := part[2] if part.size() > 2 else ""
			if OS.get_name() != "Windows":
				_player = who
				var song := _from_mpris(what)
				who = song[0]
				what = song[1]
			_set_state(State.PLAYING if part[0] == "P" else State.PAUSED, who, what)


## Interpret und Titel aus der Antwort von busctl
static func _from_mpris(json: String) -> PackedStringArray:
	var out := PackedStringArray(["", ""])
	var j := JSON.new()
	if j.parse(json) != OK:
		return out
	var data: Variant = j.data.get("data") if j.data is Dictionary else null
	if data is Dictionary:
		var who: Variant = (data.get("xesam:artist", {}) as Dictionary).get("data", [])
		out[0] = ", ".join(PackedStringArray(who)) if who is Array else str(who)
		out[1] = str((data.get("xesam:title", {}) as Dictionary).get("data", ""))
	return out


func _set_state(s: State, who: String, what: String) -> void:
	if s == state and who == artist and what == title:
		return
	state = s
	artist = who
	title = what
	changed.emit()
