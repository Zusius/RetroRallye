extends CanvasLayer
## Hauptmenue und Pause: schwarze Flaeche mit Rallye-Streifen, rechts die
## Spielszene. Zeichnet und bedient nur; Ablauf und Kamera steuert main.gd
## ueber die Signale. Bedienung: ui_* (Tasten, Steuerkreuz, Stick) und Maus.

signal start_requested(stage_id: String, condition: String)
signal resume_requested
signal restart_requested
signal menu_requested
signal quit_requested
signal volume_changed(key: String)
signal assists_changed
signal name_changed
signal test_requested               ## Probefahrt der Karriere
signal test_ended
signal drift_requested(id: String)    ## Drift-Modus auf dieser Rennstrecke
signal drift_shown(on: bool)          ## Seite DRIFT offen: Das Auto dafür steht schon da
signal rally_leg_requested          ## nächste Etappe der Rallye fahren
signal service_requested(plan: Dictionary)   ## Reparatur starten: Teil -> Minuten
signal video_changed

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const FlipBoard := preload("res://scripts/ui/flip_board.gd")
const Settings := preload("res://scripts/core/settings.gd")
const Stages := preload("res://scripts/track/stages.gd")
const Daily := preload("res://scripts/track/daily.gd")
const Online := preload("res://scripts/save/online.gd")
const Rally := preload("res://scripts/core/rally.gd")
const ResultPanel := preload("res://scripts/ghost/leaderboard_panel.gd")
const Career := preload("res://scripts/core/career.gd")
const CareerPages := preload("res://scripts/ui/career_pages.gd")
const Music := preload("res://scripts/audio/music.gd")
const DriftPages := preload("res://scripts/ui/drift_pages.gd")

enum Page { MAIN, PAUSE, OPTIONS, BOARD, STAGES, RALLY, STANDING, SERVICE, DAILY, ASSISTS, NAME, ONLINE, VIDEO, WORK,
	WORLD, REGION, ENTRY, PODIUM, PAPER, RECEIPT, GARAGE, LOOK, TIRES, MUSIC, DRIFT, DRIFT_END }

const ITEMS := {
	Page.MAIN: ["KARRIERE", "ZEITJAGD", "RALLYE", "DAILY", "DRIFT", "BESTENLISTE", "OPTIONEN", "BEENDEN"],
	Page.DRIFT: ["LOSFAHREN", "ZURÜCK"],
	Page.DRIFT_END: ["NOCH EINMAL", "HAUPTMENÜ"],
	Page.OPTIONS: ["GESAMT", "MOTOR UND TURBO", "UMGEBUNG", "BEIFAHRER", "MUSIK", "FAHRHILFEN", "BILD", "NAME", "ZURÜCK"],
	Page.MUSIC: ["LAUTSTÄRKE", "IM MENÜ", "BEIM FAHREN", "ZURÜCK"],
	Page.VIDEO: ["ANZEIGE", "SCHÄRFE", "GHOSTS", "ZURÜCK"],
	Page.WORK: ["ÜBERSPRINGEN"],
	Page.ASSISTS: ["LENKHILFE", "TRAKTION", "ZURÜCK"],
	Page.DAILY: ["FAHREN", "ZURÜCK"],
}
const VIDEO_KEYS := ["window", "pixels", "ghosts"]
const VOLUME_STEP := 23
const VOLUME_KEYS := ["master", "engine", "world", "codriver"]
const MUSIC_KEYS := ["", "menu", "drive"]   ## Zeilen der Seite MUSIK mit einer Playlist
const AUX_WIDTH := 150         ## so breit darf ein fremder Liedtitel im Menü sein
const ASSIST_KEYS := ["steering", "traction"]
## Was die Stufe beim Fahren macht, je zwei Zeilen
const ASSIST_TEXTS := {
	"steering": [["DU FÄNGST DAS HECK", "GANZ ALLEINE AB"], ["FÄNGT NUR DIE", "SCHLIMMSTEN DREHER AB"],
		["LENKT MIT GEGEN,", "KAUM NOCH DREHER"], ["HÄLT DAS HECK FEST", "IM GRIFF"]],
	"traction": [["VOLLE KRAFT,", "IMMER"], ["ZÜGELT NUR", "DURCHDREHENDE RÄDER"],
		["NIMMT ETWAS GAS WEG,", "WENN DAS HECK KOMMT"], ["VOLLGAS OHNE DREHER,", "ABER KÜRZERE DRIFTS"]],
}
const PART_NAMES := {"steering": "LENKUNG", "engine": "MOTOR", "suspension": "FEDERUNG", "body": "KAROSSERIE"}
const PART_EFFECTS := {"steering": "ZIEHT ZUR SEITE", "engine": "WENIGER LEISTUNG", "suspension": "SCHWAMMIG",
	"body": "NUR OPTIK"}
## Seiten, die career_pages.gd übernimmt
const CAREER := {Page.WORLD: "WORLD", Page.REGION: "REGION", Page.ENTRY: "ENTRY", Page.PODIUM: "PODIUM", Page.PAPER: "PAPER",
	Page.RECEIPT: "RECEIPT", Page.GARAGE: "GARAGE",
	Page.LOOK: "LOOK", Page.TIRES: "TIRES"}
const COL_OFF := Color("34353d")
const SHOWN_STAGES := 4        ## so viele Strecken passen auf die Seite, der Rest scrollt
const COND_RECT := Rect2(0, 42, 170, 20)
const SLANT := 0.45
const SLIDE_TIME := 0.25
const ROWS := 10
const SLIDER_X := 16
const SLIDER_STEP := 11
const ASSIST_STEP := 32
## Eingaben fürs Online-Konto: Titel und Hinweis
const ENTRIES := {
	"new_name": ["NUTZERNAME", ""], "login_name": ["NUTZERNAME", ""],
	"new_pw": ["PASSWORT", "NEU AUSDENKEN, AB 8 ZEICHEN"], "change_pw": ["PASSWORT", "NEU AUSDENKEN, AB 8 ZEICHEN"],
	"new_pw2": ["NOCH EINMAL", "DAMIT KEIN TIPPFEHLER DRIN IST"], "change_pw2": ["NOCH EINMAL", "DAMIT KEIN TIPPFEHLER DRIN IST"],
	"login_pw": ["PASSWORT", "GROSS ODER KLEIN IST EGAL"],
}
const NAME_COLS := 8           ## Buchstabenfeld, darunter LEER, LÖSCHEN, FERTIG

var settings: Settings
var online: Online
var music: Music
var career := CareerPages.new()
## Bestenlisten je Etappe und Zustand (run_id -> sortierte Eintraege).
var boards := {}
var cond: String = Stages.condition         ## auf der Streckenseite gewählter Zustand
var board_stage: String = Stages.current   ## in der Bestenliste gezeigte Etappe
var rally_place := -1                      ## Platz der gerade beendeten Rallye, 0 = nicht in der Liste
var _day := ""                             ## Tagesstrecke auf der Daily-Seite
var _entry := ""                           ## was die Seite NAME gerade abfragt, siehe ENTRIES; leer = Spielername
var _account := ""                         ## Nutzername für das Passwort, das gerade eingegeben wird
var _password := ""                        ## erste Eingabe, bis sie wiederholt ist
var _music_row := "menu"                   ## Seite MUSIK: dieser Platz ist zu hören und seine Lieder stehen da
var _busy := false                         ## wartet auf den Server
var _msg := ""                             ## Meldung auf den Seiten NAME und ONLINE
var _online_view := false                  ## Bestenliste zeigt den Server statt der eigenen Zeiten
var _fetch_in := -1.0                      ## Zeit bis zum Abruf, damit Blättern nicht jede Seite lädt
var _asked_first := false                  ## Frage nach dem Namen beim allerersten Start
var _name := ""                            ## Name, der gerade eingegeben wird
var _repairs := {}                         ## im Service verteilte Minuten je Teil
var drift: Node                            ## Punktezähler des letzten Laufs für die Seite DRIFT_END
var work: Node3D                           ## laufende Reparatur (service_show.gd)
var _confirm := ""                         ## Menüpunkt, der noch einmal bestätigt werden muss
var _scroll := 0
var _loading_sub := ""
var _board_weather := 0
var _loading := ""                         ## Name der Etappe, die gerade geladen wird

var page := Page.MAIN
var sel := 0
var _home := Page.MAIN         ## MAIN oder PAUSE, Ziel von "Zurueck"
var _t := 0.0                  ## seit Seitenwechsel
var _open_t := 0.0             ## seit dem Oeffnen (Streifen fahren herein)
var _repeat := 0.0
var _wait_release := false     ## Taste, die das Menue geoeffnet hat, zaehlt nicht
var _rects: Array[Rect2] = []


func _ready() -> void:
	layer = 20
	_bind_pad("ui_accept", JOY_BUTTON_A)   # X am PS5-Controller
	_bind_pad("ui_cancel", JOY_BUTTON_B)   # O
	process_mode = Node.PROCESS_MODE_ALWAYS
	career.attach(self)
	var canvas := PixelCanvas.new()
	canvas.name = "Pixels"
	canvas.painter = _paint
	add_child(canvas)
	visible = false


## Godot belegt Bestaetigen und Zurueck nicht von Haus aus am Controller.
func _bind_pad(action: String, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)


func open(home: Page) -> void:
	_home = home
	_open_t = 0.0
	_wait_release = true
	_asked_first = home == Page.MAIN and settings.player == ""
	if home == Page.MAIN:
		CareerPages.CareerMap.prepare()
	_go(Page.NAME if _asked_first else home)
	visible = true


func close() -> void:
	visible = false
	music.preview = ""


## Ladebild; bleibt stehen, bis die neue Szene uebernimmt.
func show_loading(title: String, sub: String) -> void:
	_loading = title
	_loading_sub = sub


func _items() -> Array:
	if CAREER.has(page):
		return career.items(CAREER[page])
	match page:
		Page.PAUSE:
			if Rally.testing:
				return ["WEITER", "NEUSTART", "OPTIONEN", "PROBE ENDE"]
			if not Rally.driving:
				return ["WEITER", "NEUSTART", "OPTIONEN", "HAUPTMENÜ"]
			return ["WEITER", "OPTIONEN", "AUFGEBEN" if Rally.on_stage else "HAUPTMENÜ"]
		Page.OPTIONS:
			var list: Array = ITEMS[Page.OPTIONS].duplicate()
			if Online.available():
				list.insert(list.size() - 1, "ONLINE")
			return list
		Page.BOARD:
			return ["ZU LOKAL" if _online_view else "ZU ONLINE", "ZURÜCK"] if online.joined() else ["ZURÜCK"]
		Page.ONLINE:
			return ["PASSWORT", "ABMELDEN", "KONTO LÖSCHEN", "ZURÜCK"] if online.joined() else ["NEUES KONTO", "ANMELDEN", "ZURÜCK"]
		Page.NAME:
			return Array(Settings.NAME_CHARS.split("")) + ["LEER", "LÖSCHEN", "FERTIG"]
		Page.STAGES:
			var list := []
			for id: String in Stages.ORDER:
				list.append(Stages.title(id))
			return list + ["ZURÜCK"]
		Page.RALLY:
			if Rally.career:
				return ["WEITERFAHREN", "AUFGEBEN", "ZURÜCK"]
			return ["WEITERFAHREN", "NEUE RALLYE", "ZURÜCK"] if Rally.active else ["STARTEN", "ZURÜCK"]
		Page.STANDING:
			if Rally.career and Rally.finished():
				return ["ZUM PODEST"]
			return ["HAUPTMENÜ"] if Rally.finished() else [_next_label(), "HAUPTMENÜ"]
		Page.SERVICE:
			return Rally.PARTS + ["REPARIEREN" if Rally.minutes(_repairs) > 0 else ("FERTIG" if _all_fine() else "SO WEITER"), "HAUPTMENÜ"]
	return ITEMS[page]


## Was nach dem Zwischenstand bzw. Service kommt
func _next_label() -> String:
	return "ZUM SERVICE" if Rally.service_due else "ETAPPE %d" % (Rally.legs.size() + 1)


func _go(p: Page, item := 0) -> void:
	page = p
	sel = item
	_confirm = ""
	if p == Page.SERVICE:
		_repairs = {}
	elif p == Page.NAME:
		_name = "" if _secret() else (_account if _entry != "" and _account != "" else settings.player)
	elif p == Page.BOARD:
		_online_view = online.joined()   # wer angemeldet ist, sieht zuerst alle Fahrer
		_fetch_in = 0.0
	if p != Page.ONLINE:
		_msg = ""
	if p == Page.DAILY:
		_day = Daily.today_id()
	elif p == Page.DRIFT:
		drift_shown.emit(true)
	if p == Page.ONLINE and online.lost and not online.joined():
		_msg = Online.error_text("bad_key")
	if p == Page.ONLINE and online.joined():
		sel = 3 if online.has_password else 0   # nichts Endgültiges vorauswählen
	_t = 0.0
	if p == Page.MUSIC:
		_music_row = music.place
	music.preview = _music_row if p == Page.MUSIC else ""
	if CAREER.has(p):
		career.opened(CAREER[p])
	_layout()


func _process(delta: float) -> void:
	if not visible or _loading != "":
		return
	_t += delta
	_open_t += delta
	if _busy:
		return
	if page == Page.BOARD and _online_view and _fetch_in >= 0.0:
		_fetch_in -= delta
		if _fetch_in < 0.0:
			online.load_board(board_stage)
	if page == Page.DAILY and _day != Daily.today_id():
		_go(Page.DAILY)   # Mitternacht
	if _wait_release:
		_wait_release = Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("pause")
		return
	if page == Page.NAME:
		_name_move()
		return
	if CAREER.has(page):
		for a: Array in [["ui_down", Vector2i(0, 1)], ["ui_up", Vector2i(0, -1)], ["ui_right", Vector2i(1, 0)], ["ui_left", Vector2i(-1, 0)]]:
			if Input.is_action_just_pressed(a[0]) and _main_axis(a[1]):
				career.steer(CAREER[page], a[1])
				return
	if page == Page.BOARD and Input.is_action_just_pressed("ui_down"):
		_board_step(0, 1)
	elif page == Page.BOARD and Input.is_action_just_pressed("ui_up"):
		_board_step(0, -1)
	elif Input.is_action_just_pressed("ui_down"):
		_move(1)
	elif Input.is_action_just_pressed("ui_up"):
		_move(-1)
	elif Input.is_action_just_pressed("ui_accept"):
		_activate()
	elif Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		_back()
	elif page == Page.BOARD and Input.is_action_just_pressed("ui_right"):
		_board_step(1)
	elif page == Page.BOARD and Input.is_action_just_pressed("ui_left"):
		_board_step(-1)
	elif page == Page.STANDING and Input.is_action_just_pressed("ui_right"):
		_move(1)
	elif page == Page.STANDING and Input.is_action_just_pressed("ui_left"):
		_move(-1)
	elif page == Page.VIDEO and Input.is_action_just_pressed("ui_right"):
		_video_step(1)
	elif page == Page.VIDEO and Input.is_action_just_pressed("ui_left"):
		_video_step(-1)
	elif page == Page.MUSIC and Input.is_action_just_pressed("ui_right"):
		_music_step(1)
	elif page == Page.MUSIC and Input.is_action_just_pressed("ui_left"):
		_music_step(-1)
	elif page == Page.STAGES and Input.is_action_just_pressed("ui_right"):
		_cond_step(1)
	elif page == Page.STAGES and Input.is_action_just_pressed("ui_left"):
		_cond_step(-1)
	elif page == Page.DRIFT and Input.is_action_just_pressed("ui_right"):
		DriftPages.step(1)
	elif page == Page.DRIFT and Input.is_action_just_pressed("ui_left"):
		DriftPages.step(-1)
	elif page == Page.ASSISTS and Input.is_action_just_pressed("ui_right"):
		_assist_step(1)
	elif page == Page.ASSISTS and Input.is_action_just_pressed("ui_left"):
		_assist_step(-1)
	_slide_input(delta)


## Stick schräg gehalten: nur die stärkere Richtung zählt
static func _main_axis(dir: Vector2i) -> bool:
	var x := absf(Input.get_axis("ui_left", "ui_right"))
	var y := absf(Input.get_axis("ui_up", "ui_down"))
	return x >= y if dir.x != 0 else y >= x


# --- Name -----------------------------------------------------------------------

## Nur die Richtungen; Tasten und Knöpfe kommen über _name_input, weil Leertaste und
## Enter beim Tippen etwas anderes bedeuten als sonst im Menü.
func _name_move() -> void:
	var n := Settings.NAME_CHARS.length()
	var dx := int(Input.is_action_just_pressed("ui_right")) - int(Input.is_action_just_pressed("ui_left"))
	var dy := int(Input.is_action_just_pressed("ui_down")) - int(Input.is_action_just_pressed("ui_up"))
	if sel < n:
		if dx != 0:
			sel = sel - sel % NAME_COLS + posmod(sel % NAME_COLS + dx, NAME_COLS)
		if dy != 0:
			var to := sel + dy * NAME_COLS
			sel = n + 2 if to < 0 else (to if to < n else n + int(sel % NAME_COLS > 2))
	elif sel < n + 2:
		if dx != 0:
			sel = n + n + 1 - sel
		if dy != 0:
			sel = n + 2 if dy > 0 else n - NAME_COLS + (0 if sel == n else 4)
	elif dy != 0:
		sel = n if dy < 0 else 0


func _name_input(event: InputEvent) -> void:
	if _busy or not event.is_pressed():
		return   # Loslassen zählt nicht, sonst wäre jede Meldung sofort wieder weg
	_msg = ""
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if not event.echo:
				_name_done()
		elif event.keycode == KEY_BACKSPACE:
			_name = _name.left(-1)
		elif event.keycode == KEY_ESCAPE:
			if not event.echo:
				_back()
		elif event.unicode > 0:
			_name_add(String.chr(event.unicode).to_upper())
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_A:
			_activate()
		elif event.button_index == JOY_BUTTON_B:
			_name = _name.left(-1)
		elif event.button_index == JOY_BUTTON_START:
			_name_done()


func _secret() -> bool:
	return "_pw" in _entry


func _ask_for(entry: String, msg := "") -> void:
	_entry = entry
	_go(Page.NAME)
	_msg = msg


func _name_add(c: String) -> void:
	if _secret():
		if _name.length() < Online.PASSWORD_MAX and c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			_name += c
	elif _name.length() < Settings.NAME_MAX and (c in Settings.NAME_CHARS or c == " " and _name != ""):
		_name += c


func _name_done() -> void:
	if _secret():
		_password_done()
		return
	var clean := Settings.clean_name(_name)
	if clean == "":
		return
	if _entry != "":
		_account = clean
		_ask_for("new_pw" if _entry == "new_name" else "login_pw")
		return
	if online.joined() and clean != online.player:
		# Online gehört der Name einem allein: erst fragen, dann übernehmen
		_ask_server(online.rename.bind(clean), func() -> void:
			_take_name(online.player)
			_leave_name())
		return
	_take_name(clean)
	_leave_name()


func _password_done() -> void:
	if _name.length() < Online.PASSWORD_MIN:
		_msg = "MINDESTENS %d ZEICHEN" % Online.PASSWORD_MIN
		return
	var first := _entry.trim_suffix("2")
	if _entry in ["new_pw", "change_pw"]:
		_password = _name
		_ask_for(_entry + "2")
		return
	if _entry != "login_pw" and _name != _password:
		_ask_for(first, "WAR NICHT GLEICH, NOCH MAL")
		return
	var what := online.set_password.bind(_name)
	if _entry == "login_pw":
		what = online.login.bind(_account, _name)
	elif _entry == "new_pw2":
		what = online.join.bind(_account, _name)
	_ask_server(what, func() -> void:
		_take_name(online.player)
		_leave_name(),
	func(error: String) -> void:
		if error in ["name_taken", "bad_name"]:
			_ask_for("new_name", _msg)
		elif error in ["bad_password", "bad_login"]:
			_ask_for(first, _msg)
		elif error == "bad_key":
			_leave_name())


## Server fragen; bei Erfolg weiter mit ok, sonst Meldung anzeigen und failed(error).
func _ask_server(what: Callable, ok: Callable, failed := Callable()) -> void:
	_busy = true
	_msg = "MOMENT..."
	what.call(func(error: String) -> void:
		_busy = false
		_wait_release = true
		_msg = Online.error_text(error) if error != "" else ""
		if error == "":
			ok.call()
		elif failed.is_valid():
			failed.call(error))


func _take_name(clean: String) -> void:
	settings.player = clean
	settings.save()
	name_changed.emit()


func _leave_name() -> void:
	_wait_release = true   # die Taste soll nicht gleich den nächsten Menüpunkt auslösen
	if _asked_first:
		_asked_first = false
		_go(_home)
	elif _entry != "":
		_entry = ""
		_name = ""
		_password = ""
		_account = ""
		_go(Page.ONLINE)
	else:
		_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("NAME"))


func _video_step(dir: int) -> void:
	if sel >= VIDEO_KEYS.size():
		return
	var key: String = VIDEO_KEYS[sel]
	var n: int = Settings.VIDEO_NAMES[key].size()
	settings.video[key] = posmod(int(settings.video[key]) + dir, n)
	video_changed.emit()


## Nächste Playlist für die gewählte Zeile
func _music_step(dir: int) -> void:
	if sel in [1, 2]:
		music.step_list(MUSIC_KEYS[sel], dir)


## Wer auf einer Playlist steht, hört sie auch
func _music_hovered() -> void:
	if page == Page.MUSIC and sel in [1, 2]:
		_music_row = MUSIC_KEYS[sel]
		music.preview = _music_row


func _all_fine() -> bool:
	return Rally.PARTS.all(func(p: String) -> bool: return Rally.minutes_for(p) == 0)


## Minuten für das gewählte Teil, höchstens so viele, wie es braucht und noch übrig sind
func _repair_to(part: String, mins: int) -> void:
	var others := Rally.minutes(_repairs) - int(_repairs.get(part, 0))
	_repairs[part] = clampi(mins, 0, mini(Rally.minutes_for(part), Rally.BUDGET - others))


func _assist_step(dir: int) -> void:
	if sel < ASSIST_KEYS.size():
		_set_assist(sel, int(settings.assists[ASSIST_KEYS[sel]]) + dir)


func _set_assist(i: int, level: int) -> void:
	settings.assists[ASSIST_KEYS[i]] = clampi(level, 0, Settings.ASSIST_NAMES.size() - 1)
	assists_changed.emit()


func _cond_step(dir: int) -> void:
	cond = Stages.CONDITIONS[posmod(Stages.CONDITIONS.find(cond) + dir, Stages.CONDITIONS.size())]


## Bestenliste: links/rechts = Strecke, hoch/runter = Wetter
func _board_step(dir: int, weather := 0) -> void:
	var n := Stages.CONDITIONS.size()
	var at: int = Stages.all_runs().find(board_stage)
	# Hinter der letzten Strecke kommen Rallye (kein Wetter) und Daily (hoch/runter = Tage)
	var rally := Stages.ORDER.size()
	var stage := at / n if at >= 0 else (rally + 1 if Daily.is_daily(board_stage) else rally)
	if at >= 0:
		_board_weather = posmod(at % n + weather, n)
	if stage == rally + 1 and dir == 0:
		var days := _days()
		board_stage = days[posmod(days.find(board_stage) + weather, days.size())]
	else:
		stage = posmod(stage + dir, rally + 2)
		if stage == rally:
			board_stage = Rally.RUN
		elif stage > rally:
			board_stage = _days()[0]
		else:
			board_stage = Stages.run_id(Stages.ORDER[stage], Stages.CONDITIONS[_board_weather])
	_t = 0.0
	_fetch_in = 0.25


## Alle Tage mit Zeiten, der neueste zuerst; heute ist immer dabei.
func _days() -> Array:
	var list := boards.keys().filter(func(id: String) -> bool: return Daily.is_daily(id))
	if not Daily.today_id() in list:
		list.append(Daily.today_id())
	list.sort_custom(func(a: String, b: String) -> bool: return a.get_slice("_", 1) > b.get_slice("_", 1))
	return list


func _slide_input(delta: float) -> void:
	var minutes := page == Page.SERVICE and sel < Rally.PARTS.size()
	if not visible or not (minutes or _slider_key(sel) != ""):
		return
	var dir := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if dir == 0:
		_repeat = 0.0
		return
	if Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_left"):
		_repeat = 0.35
	else:
		_repeat -= delta
		if _repeat > 0.0:
			return
		_repeat = 0.09
	if minutes:
		_repair_to(Rally.PARTS[sel], int(_repairs.get(Rally.PARTS[sel], 0)) + dir)
		return
	_set_volume(_slider_key(sel), int(settings.levels[_slider_key(sel)]) + dir)


func _input(event: InputEvent) -> void:
	if not visible or _loading != "" or _busy:
		return
	if page == Page.NAME and not _wait_release and (event is InputEventKey or event is InputEventJoypadButton):
		_name_input(event)
		return
	if not event is InputEventMouse:
		return
	var m := (event as InputEventMouse).position * Vector2(PixelCanvas.GRID) / get_viewport().get_visible_rect().size
	if page == Page.DRIFT and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and DriftPages.arrow_at(m) != 0:
		DriftPages.step(DriftPages.arrow_at(m))
		return
	if page == Page.STAGES and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and COND_RECT.has_point(m):
		_cond_step(-1 if m.x < 96.0 else 1)
		return
	if page == Page.STAGES and event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_move(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if CAREER.has(page) and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and career.click(CAREER[page], m):
		return
	var hit := -1
	for i in _rects.size():
		if _rects[i].has_point(m):
			hit = i
	if hit < 0:
		return
	if event is InputEventMouseMotion:
		if sel != hit:
			_confirm = ""
			sel = hit
			_music_hovered()
			if CAREER.has(page):
				career.hovered(CAREER[page])
		if _slider_key(hit) != "" and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_volume_at(hit, m.x)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		sel = hit
		_music_hovered()
		if _slider_key(hit) != "":
			_volume_at(hit, m.x)
		elif page == Page.MUSIC and hit in [1, 2]:
			_music_step(-1 if m.x < SLIDER_X + 14 else 1)
		elif page == Page.ASSISTS and hit < ASSIST_KEYS.size():
			_set_assist(hit, int((m.x - SLIDER_X) / ASSIST_STEP))
		elif page == Page.SERVICE and hit < Rally.PARTS.size() and m.x > 150.0:
			_repair_to(Rally.PARTS[hit], int(_repairs.get(Rally.PARTS[hit], 0)) + (1 if m.x > 178.0 else -1))
		else:
			_activate()


func _move(dir: int) -> void:
	sel = posmod(sel + dir, _items().size())
	_confirm = ""
	_music_hovered()
	_layout()


func _back() -> void:
	_confirm = ""
	if CAREER.has(page):
		career.back(CAREER[page])
		return
	match page:
		Page.OPTIONS:
			settings.save()
			_go(_home)
			sel = _items().find("OPTIONEN")
		Page.NAME:
			if not _asked_first:   # beim ersten Start braucht es einen Namen
				_leave_name()
		Page.ONLINE:
			_go(Page.OPTIONS, _find_option("ONLINE"))
		Page.ASSISTS:
			settings.save()
			_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("FAHRHILFEN"))
		Page.VIDEO:
			settings.save()
			_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("BILD"))
		Page.MUSIC:
			settings.save()
			_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("MUSIK"))
		Page.WORK:
			_activate()
		Page.BOARD:
			_go(_home)
			sel = _items().find("BESTENLISTE")
		Page.RALLY:
			if Rally.career:
				menu_requested.emit()
				return
			_go(Page.MAIN, ITEMS[Page.MAIN].find("RALLYE"))
		Page.DAILY:
			_go(Page.MAIN, ITEMS[Page.MAIN].find("DAILY"))
		Page.STAGES:
			_go(Page.MAIN, ITEMS[Page.MAIN].find("ZEITJAGD"))
		Page.DRIFT:
			drift_shown.emit(false)
			_go(Page.MAIN, ITEMS[Page.MAIN].find("DRIFT"))
		Page.PAUSE:
			resume_requested.emit()


func _find_option(item: String) -> int:
	page = Page.OPTIONS
	return _items().find(item)


func _activate() -> void:
	if page == Page.STAGES and sel < Stages.ORDER.size():
		start_requested.emit(Stages.ORDER[sel], cond)
		return
	if page == Page.SERVICE and sel < Rally.PARTS.size():
		var part: String = Rally.PARTS[sel]
		_repair_to(part, 0 if int(_repairs.get(part, 0)) > 0 else Rally.BUDGET)
		return
	if page == Page.VIDEO and sel < VIDEO_KEYS.size():
		_video_step(1)
		return
	if page == Page.MUSIC and sel in [1, 2]:   # nächstes Lied, bei AUS die erste Playlist
		if settings.music[MUSIC_KEYS[sel]] == "":
			_music_step(1)
		else:
			music.step_song(MUSIC_KEYS[sel], 1)
		return
	if page == Page.MUSIC and sel == 0:
		return
	if page == Page.ASSISTS and sel < ASSIST_KEYS.size():
		_set_assist(sel, (int(settings.assists[ASSIST_KEYS[sel]]) + 1) % Settings.ASSIST_NAMES.size())
		return
	var item: String = _items()[sel]
	if page == Page.NAME:
		match item:
			"LEER": _name_add(" ")
			"LÖSCHEN": _name = _name.left(-1)
			"FERTIG": _name_done()
			_: _name_add(item)
		return
	# Rallye wegwerfen erst beim zweiten Druck
	if item in ["AUFGEBEN", "NEUE RALLYE", "KONTO LÖSCHEN", "NEU ANFANGEN"] and _confirm != item:
		_confirm = item
		return
	if CAREER.has(page):
		career.activate(CAREER[page], item)
		return
	if page == Page.STANDING and item == _next_label():
		_next_leg()
		return
	if item in ["REPARIEREN", "SO WEITER", "FERTIG"]:
		# Wer mit ungenutzten Minuten losfahren will, bestätigt das
		if item == "SO WEITER" and _confirm != item:
			_confirm = item
			return
		service_requested.emit(_repairs.duplicate())
		return
	if item == "ÜBERSPRINGEN":
		if is_instance_valid(work):
			work.skip()
		return
	match item:
		"ZU ONLINE", "ZU LOKAL":
			_online_view = not _online_view
			_fetch_in = 0.0
			_t = 0.0
		"ONLINE": _go(Page.ONLINE)
		"NEUES KONTO": _ask_for("new_name")
		"ANMELDEN": _ask_for("login_name")
		"PASSWORT": _ask_for("change_pw")
		"ABMELDEN": _ask_server(online.logout, func() -> void: _go(Page.ONLINE))
		"KONTO LÖSCHEN":
			_confirm = ""
			_ask_server(online.remove, func() -> void: _go(Page.ONLINE))
		"KARRIERE":
			Career.enter()
			if Rally.active:
				career.show_event_car()
			_go(Page.RALLY if Rally.active else Page.WORLD)
		"ZUM PODEST":
			Career.close_event()
			_go(Page.PODIUM)
		"RALLYE":
			Rally.use_normal()
			_go(Page.RALLY)
		"DAILY": _go(Page.DAILY)
		"DRIFT": _go(Page.DRIFT)
		"LOSFAHREN": drift_requested.emit(DriftPages.track)
		"NOCH EINMAL": restart_requested.emit()
		"FAHREN": start_requested.emit(_day, Daily.condition(_day))
		"STARTEN", "NEUE RALLYE":
			Rally.start_new()
			rally_leg_requested.emit()
		"WEITERFAHREN": _next_leg()
		"AUFGEBEN":
			if page == Page.RALLY:   # Karriere, zwischen zwei Etappen
				Career.abandon()
				_go(Page.WORLD)
			else:
				menu_requested.emit()
		"ZEITJAGD": _go(Page.STAGES, maxi(0, Stages.ORDER.find(Stages.current)))
		"BESTENLISTE": _go(Page.BOARD)
		"OPTIONEN": _go(Page.OPTIONS)
		"MUSIK": _go(Page.MUSIC)
		"FAHRHILFEN": _go(Page.ASSISTS)
		"NAME": _go(Page.NAME)
		"BILD": _go(Page.VIDEO)
		"BEENDEN": quit_requested.emit()
		"WEITER": resume_requested.emit()
		"NEUSTART": restart_requested.emit()
		"HAUPTMENÜ": menu_requested.emit()
		"PROBE ENDE": test_ended.emit()
		"ZURÜCK": _back()


## Nächste Etappe; in der Karriere nach dem Service erst die Reifenwahl
func _next_leg() -> void:
	if Rally.career and Career.tires_due():
		_go(Page.TIRES)
	else:
		rally_leg_requested.emit()


## Lautstärke, die an diesem Menüpunkt hängt, sonst leer
func _slider_key(i: int) -> String:
	if page == Page.OPTIONS and i < VOLUME_KEYS.size():
		return VOLUME_KEYS[i]
	return "music" if page == Page.MUSIC and i == 0 else ""


func _volume_at(i: int, x: float) -> void:
	_set_volume(_slider_key(i), ceili((x - SLIDER_X) / SLIDER_STEP))


func _set_volume(key: String, level: int) -> void:
	level = clampi(level, 0, Settings.MAX_LEVEL)
	if level == int(settings.levels[key]):
		return
	settings.set_level(key, level)
	volume_changed.emit(key)


func _layout() -> void:
	_rects.clear()
	if page == Page.STAGES and sel < Stages.ORDER.size():
		_scroll = clampi(_scroll, maxi(0, sel - SHOWN_STAGES + 1), sel)
	for i in _items().size():
		if CAREER.has(page):
			_rects.append(career.rect(CAREER[page], i))
			continue
		match page:
			Page.OPTIONS:
				_rects.append(Rect2(0, 52 + i * VOLUME_STEP, 150, VOLUME_STEP) if i < 4 else Rect2(0, _option_y(i) - 2, 144, 17))
			Page.MUSIC:
				_rects.append([Rect2(0, 42, 150, 26), Rect2(0, 74, 190, 46), Rect2(0, 124, 170, 46), Rect2(0, 226, 128, 21)][i])
			Page.ONLINE:
				_rects.append(Rect2(0, _rally_y(i) - 4, 170, 20))
			Page.NAME:
				var n := Settings.NAME_CHARS.length()
				if i < n:
					_rects.append(Rect2(14 + (i % NAME_COLS) * 19, 72 + (i / NAME_COLS) * 21, 19, 21))
				elif i < n + 2:
					_rects.append(Rect2(14 + (i - n) * 52, 180, 48 if i == n else 60, 17))
				else:
					_rects.append(Rect2(0, 206, 128, 21))
			Page.WORK:
				_rects.append(Rect2())
			Page.VIDEO:
				_rects.append(Rect2(0, 54 + i * 54, 170, 52) if i < 3 else Rect2(0, 226, 128, 21))
			Page.ASSISTS:
				_rects.append(Rect2(0, 62 + i * 76, 150, 66) if i < 2 else Rect2(0, 226, 128, 21))
			Page.STAGES:
				if i == Stages.ORDER.size():
					_rects.append(Rect2(0, 226, 128, 21))
				elif i >= _scroll and i < _scroll + SHOWN_STAGES:
					_rects.append(Rect2(0, 72 + (i - _scroll) * 36, 170, 34))
				else:
					_rects.append(Rect2())
			Page.RALLY, Page.DAILY, Page.DRIFT, Page.DRIFT_END:
				_rects.append(Rect2(0, _rally_y(i) - 4, 160, 21))
			Page.STANDING when Rally.career:
				_rects.append(Rect2(0, 212 + i * 20, 150, 20))
			Page.STANDING:
				_rects.append(Rect2(180, 243, 120, 21) if _items().size() == 1 else Rect2(116 + i * 128, 243, 120, 21))
			Page.SERVICE:
				_rects.append(Rect2(0, 46 + i * 32, 206, 30) if i < 4 else Rect2(0, 206 + (i - 4) * 21, 190, 21))
			Page.BOARD:
				_rects.append(Rect2(180, 243, 120, 21) if _items()[i] == "ZURÜCK" else Rect2(54, 243, 120, 21))
			_:
				_rects.append(Rect2(0, _home_y(i) - 2, 128, 17) if page == Page.MAIN else Rect2(0, _home_y(i) - 4, 128, 20))


# --- Zeichnen (480x270) ------------------------------------------------------

func _paint(p: PixelCanvas) -> void:
	if _loading != "":
		p.box(0, 0, 480, 270, p.INK)
		p.text(_loading, 240, 112, 4, p.YELLOW, false, 1)
		p.text(_loading_sub, 240, 148, 2, p.WHITE, false, 1)
		p.text("STRECKE WIRD GEBAUT", 240, 172, 1, p.WHITE, false, 1)
		return
	if page == Page.BOARD:
		_paint_board(p)
		return
	if CAREER.has(page):
		career.paint(p, CAREER[page])
		return
	if page == Page.STANDING and not Rally.career:
		_paint_standing(p)
		return
	if page == Page.WORK:
		_paint_work(p)
		return
	var k := 1.0 - clampf(_open_t / SLIDE_TIME, 0.0, 1.0)
	p.g.draw_set_transform(Vector2(roundf(-340.0 * k * k), 0))
	_band(p, -260, 274, p.INK)
	_band(p, 274, 300, p.RED)
	_band(p, 300, 312, p.YELLOW)
	_band(p, 312, 317, p.WHITE)
	_band(p, 317, 320, p.INK)
	if page == Page.STANDING:
		career.paint_standing(p)
	elif page == Page.OPTIONS:
		_paint_options(p)
	elif page == Page.STAGES:
		_paint_stages(p)
	elif page == Page.RALLY:
		_paint_rally(p)
	elif page == Page.SERVICE:
		_paint_service(p)
	elif page == Page.DAILY:
		_paint_daily(p)
	elif page == Page.DRIFT:
		DriftPages.paint_start(self, p)
	elif page == Page.DRIFT_END:
		DriftPages.paint_end(self, p)
	elif page == Page.ASSISTS:
		_paint_assists(p)
	elif page == Page.VIDEO:
		_paint_video(p)
	elif page == Page.MUSIC:
		_paint_music(p)
	elif page == Page.NAME:
		_paint_name(p)
	elif page == Page.ONLINE:
		_paint_online(p)
	else:
		var tight := page == Page.MAIN   # acht Punkte brauchen mehr Platz als die Pause
		p.text("GROUP", 16, 14 if tight else 16, 5 if tight else 6, p.WHITE)
		p.text("P", 16, 55 if tight else 66, 8 if tight else 10, p.RED)
		if page == Page.PAUSE:
			p.text("PAUSE", 78, 72, 2, p.YELLOW)
		else:
			for i in 3:
				p.text(["RALLYE", "GEGEN", "DIE ZEIT"][i], 66, 58 + i * 12, 1, p.GREY)
		for i in _items().size():
			_item(p, i, _home_y(i), 128, 17 if page == Page.MAIN else 21)
	var pad := not Input.get_connected_joypads().is_empty()
	var hint := "X: OK" if pad else "ENTER: OK"
	if page == Page.NAME:
		hint = "X: OK   O: LÖSCHEN" if pad else "TIPPEN, DANN ENTER"
	elif page == Page.MUSIC and sel in [1, 2] and settings.music[MUSIC_KEYS[sel]] != "":
		hint = "X: NÄCHSTES LIED" if pad else "ENTER: NÄCHSTES LIED"
	elif not page in [Page.MAIN, Page.SERVICE, Page.STANDING, Page.DRIFT_END]:
		hint += "   O: " if pad else "   ESC: "
		hint += "WEITER" if page == Page.PAUSE else "ZURÜCK"
	p.text(hint, 16, 259 if page == Page.MAIN else 257, 1, p.GREY)
	p.g.draw_set_transform(Vector2.ZERO)


func _band(p: PixelCanvas, x0: float, x1: float, c: Color) -> void:
	var d := PixelCanvas.GRID.y * SLANT
	p.g.draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0),
		Vector2(x1 - d, PixelCanvas.GRID.y), Vector2(x0 - d, PixelCanvas.GRID.y)]), c)


## h = Höhe des Balkens; steht die Liste enger, passt er sich an
func _item(p: PixelCanvas, i: int, y: int, w := 128, h := 21) -> void:
	var on := i == sel
	var sure: bool = _confirm == _items()[i]
	if on:
		p.box(0, y - (h - 14) / 2.0, w, h, p.RED if sure else p.YELLOW)
	p.text("SICHER?" if sure else _items()[i], 16, y, 2, p.WHITE if sure or not on else p.INK)


## Knopf unter einer Tafel
func _button(p: PixelCanvas, i: int) -> void:
	var r := _rects[i]
	p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.INK)
	if i == sel:
		p.box(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 4, p.YELLOW)
	p.text(_items()[i], int(r.get_center().x), int(r.position.y) + 4, 2, p.INK if i == sel else p.WHITE, false, 1)


func _paint_options(p: PixelCanvas) -> void:
	p.text("OPTIONEN", 16, 16, 3, p.WHITE)
	p.text("LAUTSTÄRKE", 16, 41, 1, p.GREY)
	for i in VOLUME_KEYS.size():
		_slider(p, i, VOLUME_KEYS[i], 54 + i * VOLUME_STEP)
	for i in range(4, _items().size()):
		_item(p, i, _option_y(i), 144, 17)


func _slider(p: PixelCanvas, i: int, key: String, y: int) -> void:
	var on := i == sel
	var level: int = settings.levels[key]
	if on:
		p.box(0, y - 1, 8, 20, p.YELLOW)
	p.text(_items()[i], SLIDER_X, y, 1, p.YELLOW if on else p.WHITE)
	p.text(str(level) if level > 0 else "AUS", SLIDER_X + SLIDER_STEP * 10, y, 1, p.YELLOW if on else p.GREY, false, 2)
	for n in Settings.MAX_LEVEL:
		var c := COL_OFF
		if n < level:
			c = p.RED if n >= 8 else (p.YELLOW if on else p.WHITE)
		p.box(SLIDER_X + n * SLIDER_STEP, y + 10, SLIDER_STEP - 2, 8, c)


## Lautstärke, je eine Playlist fürs Menü und fürs Fahren, darunter die Lieder der gerade hörbaren
func _paint_music(p: PixelCanvas) -> void:
	p.text("MUSIK", 16, 16, 3, p.WHITE)
	_slider(p, 0, "music", 44)
	for i in [1, 2]:
		var y: int = 26 + i * 50
		var on: bool = i == sel
		var key: String = settings.music[MUSIC_KEYS[i]]
		var info: Dictionary = Music.LISTS.get(key, {"name": "AUS", "text": "NUR MOTOR UND BEIFAHRER" if i == 2 else "ES BLEIBT STILL", "color": p.GREY})
		if on:
			p.box(0, y - 2, 8, 46, p.YELLOW)
		p.text(_items()[i], SLIDER_X, y, 1, p.YELLOW if on else p.WHITE)
		p.text("<", SLIDER_X, y + 11, 2, p.YELLOW if on else COL_OFF)
		p.text(info.name, SLIDER_X + 12, y + 11, 2, info.color)
		p.text(">", SLIDER_X + 16 + p.text_width(info.name, 2), y + 11, 2, p.YELLOW if on else COL_OFF)
		for n in Settings.PLAYLISTS.size():
			p.box(SLIDER_X + n * 24, y + 28, 22, 4, info.color if Settings.PLAYLISTS[n] == key else COL_OFF)
		p.text(info.text, SLIDER_X, y + 35, 1, p.GREY)
	var list: String = settings.music[_music_row]
	if list == Music.AUX:
		_paint_aux(p)
	elif list != "":
		for n in Music.LISTS[list].songs.size():
			var here: bool = n == music.song_index(_music_row)
			if here:
				p.text(">", SLIDER_X, 180 + n * 11, 1, Music.LISTS[list].color)
			p.text(Music.LISTS[list].songs[n][1], SLIDER_X + 8, 180 + n * 11, 1, p.WHITE if here else p.GREY)
	_item(p, 3, 230)


## Was der eigene Player gerade spielt
func _paint_aux(p: PixelCanvas) -> void:
	var lines := ["STARTE DEINE MUSIK, DANN", "STEHT HIER UND IM AUTORADIO,", "WAS GERADE LÄUFT."]
	match music.link.state:
		Music.PlayerLink.State.BROKEN:
			lines = ["AUF DIESEM RECHNER GEHT DAS", "LEIDER NICHT."]
		Music.PlayerLink.State.PLAYING, Music.PlayerLink.State.PAUSED:
			p.text(">", SLIDER_X, 180, 1, Music.LISTS[Music.AUX].color)
			p.text(PixelCanvas.fit(PixelCanvas.plain(music.link.title), 1, AUX_WIDTH), SLIDER_X + 8, 180, 1, p.WHITE, false, 0, true)
			p.text(PixelCanvas.fit(PixelCanvas.plain(music.link.artist), 1, AUX_WIDTH), SLIDER_X + 8, 191, 1, p.GREY, false, 0, true)
			lines = ["", "", "LAUTER GEHT ES IM PLAYER" if music.sounds(_music_row) else "PAUSE"]
	for i in lines.size():
		p.text(lines[i], SLIDER_X, 180 + i * 11, 1, p.GREY)


## Punkte unter den Lautstärken
func _option_y(i: int) -> int:
	return 150 + (i - 4) * 17


func _paint_video(p: PixelCanvas) -> void:
	p.text("BILD", 16, 16, 3, p.WHITE)
	var texts := [["F11 SCHALTET AUF VOLLBILD", "SCHNELL WECHSELN GEHT", "BILDSCHIRM NUR FÜRS SPIEL"],
		["GROSSE PIXEL", "PIXELIG, GUT ZU ERKENNEN", "AM MEISTEN ZU SEHEN"],
		["DU FÄHRST ALLEIN", "DEINE BESTZEIT FÄHRT MIT", "DAZU DIE NÄCHSTEN VOR DIR" if online.joined() else "DAFÜR ONLINE ANMELDEN"]]
	for i in VIDEO_KEYS.size():
		var y := 58 + i * 54
		var on := i == sel
		var level: int = settings.video[VIDEO_KEYS[i]]
		if on:
			p.box(0, y - 2, 8, 50, p.YELLOW)
		p.text(_items()[i], SLIDER_X, y, 1, p.YELLOW if on else p.WHITE)
		p.text(Settings.VIDEO_NAMES[VIDEO_KEYS[i]][level], SLIDER_X, y + 10, 2, p.WHITE)
		for n in 3:
			p.box(SLIDER_X + n * ASSIST_STEP, y + 27, ASSIST_STEP - 2, 7, p.YELLOW if n == level else COL_OFF)
		p.text(texts[i][level], SLIDER_X, y + 38, 1, p.GREY)
	_item(p, 3, 230)


func _paint_online(p: PixelCanvas) -> void:
	p.text("ONLINE", 16, 16, 3, p.WHITE)
	var lines := ["VERGLEICH DEINE ZEITEN MIT", "ANDEREN. HOCHGELADEN WERDEN", "DEIN NAME, DEINE BESTZEITEN", "UND DIE GHOSTS DAZU."]
	if online.joined():
		p.text(online.player, 16, 48, 2, p.YELLOW)
		lines = ["DU BLEIBST ANGEMELDET, NEUE", "BESTZEITEN GEHEN VON SELBST", "HOCH."]
		if not online.has_password:
			lines = ["LEG EIN PASSWORT FEST, DANN", "KOMMST DU AUCH AN EINEM", "ANDEREN PC AN DEINEN NAMEN.", "DER CODE GILT DANN NICHT MEHR."]
		if not online.queue.is_empty():
			p.text("%d ZEITEN WARTEN AUFS HOCHLADEN" % online.queue.size() if online.queue.size() > 1 else "1 ZEIT WARTET AUFS HOCHLADEN", 16, 142, 1, p.ORANGE)
	for n in lines.size():
		p.text(lines[n], 16, (76 if online.joined() else 48) + n * 12, 1, p.GREY)
	p.text(_msg, 16, 160, 1, p.WHITE if _busy else p.RED)
	for i in _items().size():
		_item(p, i, _rally_y(i), 170)


func _paint_name(p: PixelCanvas) -> void:
	var head: Array = ENTRIES.get(_entry, ["DEIN NAME", ""])
	p.text(head[0], 16, 10 if _secret() else 16, 3, p.WHITE)
	if _secret():
		p.text(head[1], 16, 35, 1, p.GREY)
		for i in Online.PASSWORD_MAX:
			p.box(16 + i * 9, 48, 8, 16, COL_OFF)
			if i < _name.length():
				p.box(18 + i * 9, 54, 4, 4, p.YELLOW)
			elif i == _name.length() and fmod(_t, 0.8) < 0.5:
				p.box(16 + i * 9, 62, 8, 2, p.YELLOW)
	for i in 0 if _secret() else Settings.NAME_MAX:
		var x := 16 + i * 14
		var here := i == _name.length()
		p.box(x, 44, 13, 20, COL_OFF)
		if here and fmod(_t, 0.8) < 0.5:
			p.box(x, 61, 13, 3, p.YELLOW)
		if i < _name.length():
			p.text(_name[i], x + 1, 47, 2, p.YELLOW)
	var n := Settings.NAME_CHARS.length()
	for i in n + 2:
		var r := _rects[i]
		if i == sel:
			p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.YELLOW)
		var big := 2 if i < n else 1
		p.text(_items()[i], int(r.get_center().x), int(r.position.y) + (4 if i < n else 5), big, p.INK if i == sel else p.WHITE, false, 1)
	_item(p, n + 2, 210)
	p.text(_msg, 16, 234, 1, p.WHITE if _busy else p.RED)


func _paint_assists(p: PixelCanvas) -> void:
	p.text("FAHRHILFEN", 16, 16, 3, p.WHITE)
	p.text("ZEITEN MIT HILFE BEKOMMEN EIN H", 16, 44, 1, p.GREY)
	for i in ASSIST_KEYS.size():
		var key: String = ASSIST_KEYS[i]
		var y := 64 + i * 76
		var on := i == sel
		var level: int = settings.assists[key]
		if on:
			p.box(0, y - 1, 8, 62, p.YELLOW)
		p.text(_items()[i], SLIDER_X, y, 1, p.YELLOW if on else p.WHITE)
		p.text(Settings.ASSIST_NAMES[level], SLIDER_X, y + 11, 2, p.WHITE if level > 0 else p.GREY)
		for n in Settings.ASSIST_NAMES.size():
			p.box(SLIDER_X + n * ASSIST_STEP, y + 29, ASSIST_STEP - 2, 8, p.BLUE if n <= level and level > 0 else COL_OFF)
		for n in 2:
			p.text(ASSIST_TEXTS[key][level][n], SLIDER_X, y + 42 + n * 10, 1, p.GREY)
	_item(p, 2, 230)


func _paint_stages(p: PixelCanvas) -> void:
	p.text("ZEITJAGD", 16, 16, 3, p.WHITE)
	var hard := cond in Stages.HARD
	p.text("SCHWER" if hard else "WETTER", 16, 49, 1, p.RED if hard else p.GREY)
	p.text("<", 62, 46, 2, p.WHITE)
	p.text(cond.to_upper(), 112, 46, 2, p.RED if hard else p.YELLOW, false, 1)
	p.text(">", 154, 46, 2, p.WHITE)
	for i in range(_scroll, mini(_scroll + SHOWN_STAGES, Stages.ORDER.size())):
		var id: String = Stages.ORDER[i]
		var y := 72 + (i - _scroll) * 36
		var on := i == sel
		if on:
			p.box(0, y, 170, 34, p.YELLOW)
		var list: Array = boards.get(Stages.run_id(id, cond), [])
		var best := Leaderboard.format_ms(int(list[0].get("time_ms", -1))) if not list.is_empty() else "--:--.--"
		p.text(Stages.title(id), 16, y + 5, 2, p.INK if on else p.WHITE)
		p.text(str(Stages.DATA[id].length_km) + " KM   BEST " + best, 16, y + 22, 1, p.INK if on else p.GREY)
	# Laufbalken: es gibt mehr Strecken, als auf die Seite passen
	var h := SHOWN_STAGES * 36 - 2
	p.box(2, 72, 3, h, COL_OFF)
	p.box(2, 72 + h * _scroll / Stages.ORDER.size(), 3, h * SHOWN_STAGES / Stages.ORDER.size(), p.RED)
	_item(p, Stages.ORDER.size(), 230)


## Hauptmenü und Pause
func _home_y(i: int) -> int:
	return 121 + i * 17 if page == Page.MAIN else 152 + i * 20


func _rally_y(i: int) -> int:
	return 240 - (_items().size() - 1 - i) * 20


func _paint_daily(p: PixelCanvas) -> void:
	var c := Daily.condition(_day)
	var list: Array = boards.get(_day, [])
	p.text("DAILY", 16, 16, 3, p.WHITE)
	p.text(Daily.date_text(_day), 16, 44, 1, p.GREY)
	p.text(Stages.title(_day), 16, 60, 2, p.YELLOW)
	p.text(str(Stages.get_def(_day).length_km) + " KM", 16, 80, 1, p.WHITE)
	p.text(c.to_upper(), 62, 80, 1, p.RED if c in Stages.HARD else p.WHITE)
	p.text("ERSTER VERSUCH", 16, 106, 1, p.GREY)
	p.text(Daily.first_text(_day), 16, 117, 2, p.WHITE)
	p.text("BESTZEIT", 16, 142, 1, p.GREY)
	p.text(Leaderboard.format_ms(int(list[0].get("time_ms", -1)) if not list.is_empty() else -1), 16, 153, 2, p.WHITE)
	p.text("NUR HEUTE. MORGEN KOMMT", 16, 184, 1, p.GREY)
	p.text("DIE NÄCHSTE STRECKE.", 16, 195, 1, p.GREY)
	for i in _items().size():
		_item(p, i, _rally_y(i), 160)


func _paint_rally(p: PixelCanvas) -> void:
	p.text(Career.RALLIES[Career.event.rally].title if Rally.career else "RALLYE", 16, 16, 3, p.WHITE)
	p.text("%d ETAPPEN. DER SCHADEN BLEIBT." % Rally.plan.size(), 16, 42, 1, p.GREY)
	var y := 58
	for i in Rally.plan.size():
		var done := Rally.active and i < Rally.legs.size()
		var next := Rally.active and not Rally.service_due and i == Rally.legs.size()
		var c := p.YELLOW if next else (p.GREY if done else p.WHITE)
		p.text(str(i + 1), 16, y, 1, c)
		if Rally.career and not done:   # nur die Vorhersage verraten
			var l: Array = Career.RALLIES[Career.event.rally].legs[i]
			p.text(Stages.title(l[0]), 28, y, 1, c)
			p.text(Career.forecast(l)[0], 190, y, 1, p.GREY, false, 2)
		else:
			p.text(Rally.leg_title(i), 28, y, 1, c)
		if done:
			p.text(Leaderboard.format_ms(int(Rally.legs[i].ms)), 190, y, 1, c, false, 2)
		y += 12
		if i + 1 in Rally.services:
			var due := Rally.active and Rally.service_due and Rally.legs.size() == i + 1
			p.text("SERVICE", 28, y, 1, p.YELLOW if due else p.BLUE)
			y += 12
	if Rally.active:
		p.text("BISHER " + Leaderboard.format_ms(Rally.total()), 16, y + 4, 1, p.WHITE)
	if Rally.career:
		p.text("PLATZ %d VON %d" % [Career.place_of(Career.standing(Rally.legs.size())), Career.DRIVERS.size() + 1] if not Rally.legs.is_empty() else "", 16, y + 16, 1, p.YELLOW)
	else:
		p.text("BESTE  " + Leaderboard.format_ms(int(Rally.best.get("time_ms", -1))), 16, y + 16, 1, p.GREY)
	for i in _items().size():
		_item(p, i, _rally_y(i), 160)


## Zwischenstand der normalen Rallye nach einer Etappe, am Ende das Ergebnis.
func _paint_standing(p: PixelCanvas) -> void:
	var n := Rally.legs.size()
	var done := Rally.finished()
	FlipBoard.case(p, Rect2i(74, 14, 332, 222))
	p.text("RALLYE BEENDET" if done else "ZWISCHENSTAND", 84, 22, 2, p.YELLOW)
	if done and rally_place > 0:
		p.text("NEUE BESTZEIT!" if rally_place == 1 else "PLATZ %d" % rally_place, 396, 26, 1, p.GREEN, false, 2)
	elif not done:
		p.text("ETAPPE %d/%d" % [n, Rally.LEGS.size()], 396, 26, 1, p.GREY, false, 2)
	p.text("ETAPPE", 84, 44, 1, p.GREY)
	p.text("ZEIT", 236, 44, 1, p.GREY)
	p.text("ZUR BESTEN", 396, 44, 1, p.GREY, false, 2)
	for i in Rally.LEGS.size():
		var y := 55 + i * 18
		var has := i < n
		p.text("%d  %s" % [i + 1, Rally.leg_title(i)], 84, y + 4, 1, p.WHITE if has else FlipBoard.COL_EMPTY)
		var ms: int = Rally.legs[i].ms if has else -1
		FlipBoard.tiles(p, 236, y, Leaderboard.format_ms(ms) if has else "        ", p.INK if i == n - 1 else p.WHITE, i == n - 1, _t, i, 0)
		var ref := Rally.best_leg_ms(i)
		FlipBoard.tiles(p, 336, y, ResultPanel._format_gap(ms, ref) if has and ref >= 0 else "      ",
			_gap_color(p, ms - ref), false, _t, i, 9)
	p.box(84, 166, 312, 1, Color("4a4c55"))
	var pen := Rally.penalty_total()
	p.text("DAVON STRAFEN", 84, 175, 1, p.GREY)
	p.text("+%d S" % roundi(pen / 1000.0), 316, 175, 1, p.RED if pen > 0 else p.GREY, false, 2)
	p.text("GESAMT", 84, 194, 2, p.YELLOW)
	FlipBoard.tiles(p, 236, 194, Leaderboard.format_ms(Rally.total()), p.YELLOW, false, _t, 7, 0)
	if Rally.has_best():
		var gap := Rally.gap()
		FlipBoard.tiles(p, 336, 194, ResultPanel._format_gap(gap, 0), _gap_color(p, gap), false, _t, 7, 9)
	var worst := 0.0
	for part: String in Rally.PARTS:
		worst = maxf(worst, Rally.damage_of(part))
	if not done:
		p.text("AUTO IST HEIL" if worst < Rally.DAMAGE_MIN else "GRÖSSTER SCHADEN %d VON 100" % roundi(worst * 100.0),
			84, 218, 1, p.GREY)
	for i in _items().size():
		_button(p, i)


func _gap_color(p: PixelCanvas, ms: int) -> Color:
	return p.GREEN if ms <= 0 else p.RED


## Links die Liste, rechts steht das Auto im Teamzelt.
func _paint_service(p: PixelCanvas) -> void:
	p.text("SERVICE %d/%d" % [Rally.service_ms.size() + 1, Rally.services.size()], 16, 12, 3, p.WHITE)
	var used := Rally.minutes(_repairs)
	p.text("NOCH %d VON %d MINUTEN" % [Rally.BUDGET - used, Rally.BUDGET], 16, 35, 1, p.YELLOW if used < Rally.BUDGET else p.GREY)
	for i in Rally.PARTS.size():
		var part: String = Rally.PARTS[i]
		var y := 46 + i * 32
		var need := Rally.minutes_for(part)
		var dmg := Rally.damage_of(part) if need > 0 else 0.0
		var mins := int(_repairs.get(part, 0))
		var left := Rally.left_after(part, mins)
		if i == sel:
			p.box(0, y, 206, 30, p.YELLOW)
			p.box(0, y + 2, 204, 26, Color("26272e"))
		p.text(PART_NAMES[part], 12, y + 4, 2, p.WHITE)
		if need > 0:
			p.text("< %d >" % mins if i == sel else str(mins), 178, y + 4, 2, p.GREEN if mins > 0 else p.WHITE, false, 1)
			p.text("VON %d MIN" % need, 200, y + 20, 1, p.GREY, false, 2)
		else:
			p.text("HEIL", 200, y + 8, 1, p.GREEN, false, 2)
		# Balken: rot bleibt kaputt, grün wird repariert
		for k in 20:
			var c := COL_OFF
			if k < ceili(dmg * 20.0):
				c = p.GREEN if k >= ceili(left * 20.0) else (p.RED if dmg >= 0.5 else p.ORANGE)
			p.box(12 + k * 6, y + 21, 5, 5, c)
	p.text("LINKS/RECHTS: MEHR ZEIT", 16, 180, 1, p.GREY)
	if Rally.PARTS.reduce(func(sum: int, q: String) -> int: return sum + Rally.minutes_for(q), 0) > Rally.BUDGET:
		p.text("FÜR ALLES REICHT ES NICHT", 16, 191, 1, p.GREY)
	for i in [4, 5]:
		_item(p, i, 210 + (i - 4) * 21, 190)


## Während der Reparatur: Teil, Uhr und Balken über dem Bild
func _paint_work(p: PixelCanvas) -> void:
	if not is_instance_valid(work):
		return
	p.box(0, 0, 480, 20, p.INK)
	p.box(0, 236, 480, 34, p.INK)
	p.box(0, 233, 480, 3, p.RED)
	var part: String = work.part
	p.text(PART_NAMES[part] if part != "" else "SERVICE", 16, 245, 2, p.YELLOW)
	for k in 20:
		p.box(150 + k * 9, 246, 7, 12, p.GREEN if part != "" and k < int(work.progress * 20.0) else COL_OFF)
	p.text("%d MIN" % ceili(work.minutes_done), 464, 245, 2, p.WHITE, false, 2)
	p.text("X: ÜBERSPRINGEN" if not Input.get_connected_joypads().is_empty() else "ENTER: ÜBERSPRINGEN", 464, 7, 1, p.GREY, false, 2)


func _paint_board(p: PixelCanvas) -> void:
	var answer: Dictionary = online.boards.get(board_stage, {}) if _online_view else {}
	var entries: Array = answer.get("entries", []) if _online_view else boards.get(board_stage, [])
	FlipBoard.case(p, Rect2i(74, 20, 332, 216))
	var title := "ONLINE" if _online_view else "LOKAL"
	p.text(title, 84, 28, 2, p.GREEN if _online_view else p.YELLOW)
	p.text("ALLE FAHRER" if _online_view else "NUR DIESER PC", 92 + PixelCanvas.text_width(title, 2), 35, 1, p.GREY)
	# Oben die Strecke (links/rechts), darunter Wetter oder Tag (hoch/runter)
	var at: int = Stages.all_runs().find(board_stage)
	var daily := Daily.is_daily(board_stage)
	var what := "RALLYE"
	var which := ""
	if at >= 0:
		what = Stages.title(Stages.ORDER[at / Stages.CONDITIONS.size()])
		which = Stages.CONDITIONS[at % Stages.CONDITIONS.size()].to_upper()
	elif daily:
		what = "DAILY"
		which = Stages.run_title(board_stage)
	p.text("< " + what + " >", 396, 26, 1, p.WHITE, false, 2)
	if which != "":
		p.text(which, 386, 37, 1, p.YELLOW, false, 2)
		for k in 3:   # Pfeile hoch und runter
			p.box(391 - k, 36 + k, 1 + 2 * k, 1, p.WHITE)
			p.box(391 - k, 44 - k, 1 + 2 * k, 1, p.WHITE)
	var hint := "LINKS/RECHTS: STRECKE"
	if which != "":
		hint += "   HOCH/RUNTER: " + ("TAG" if daily else "WETTER")
	p.box(74, 4, 332, 13, p.INK)
	p.text(hint, 240, 7, 1, p.WHITE, false, 1)
	p.text("PL", 84, 50, 1, p.GREY)
	p.text("NAME", 110, 50, 1, p.GREY)
	p.text("ZEIT", 226, 50, 1, p.GREY)
	p.text("STRAFE", 312, 50, 1, p.GREY)
	p.text("HILFE", 397, 50, 1, p.GREY, false, 2)
	for i in ROWS:
		var y := 62 + i * 17
		var has := i < entries.size()
		var e: Dictionary = entries[i] if has else {}
		var c := (p.YELLOW if i == 0 else p.WHITE) if has else FlipBoard.COL_EMPTY
		if e.get("me", false):
			c = p.GREEN
		var pen := int(e.get("penalty_ms", 0))
		FlipBoard.tiles(p, 84, y, "%2d" % (i + 1), c, false, _t, i, 0)
		FlipBoard.tiles(p, 110, y, str(e.get("name", "")).to_upper().left(11).rpad(11), c, false, _t, i, 2)
		FlipBoard.tiles(p, 226, y, Leaderboard.format_ms(int(e.get("time_ms", -1))) if has else "        ", c, false, _t, i, 8)
		FlipBoard.tiles(p, 312, y, ("+%.1f" % (pen / 1000.0) if pen > 0 else "").lpad(6), p.RED, false, _t, i, 14)
		FlipBoard.tiles(p, 380, y, "H" if e.get("assisted", false) else " ", p.BLUE, false, _t, i, 20)
	if _online_view:
		var info := "LADE..."
		if answer.has("error"):
			info = Online.error_text(answer.error)
		elif answer.has("total"):
			info = "NOCH KEINE ZEIT VON DIR" if answer.place == null else "DU: PLATZ %d VON %d" % [answer.place, answer.total]
		p.box(306, 243, 160, 21, p.INK)
		p.text(info, 386, 250, 1, p.WHITE, false, 1)
	elif daily:
		p.box(306, 243, 160, 21, p.INK)
		p.text("1. VERSUCH " + Daily.first_text(board_stage), 386, 250, 1, p.WHITE, false, 1)
	for i in _items().size():
		_button(p, i)
