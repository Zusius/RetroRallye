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
signal codriver_changed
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
const Kit := preload("res://scripts/car/car_kit.gd")
const DriftPages := preload("res://scripts/ui/drift_pages.gd")
const Update := preload("res://scripts/save/update.gd")
const Controls := preload("res://scripts/core/controls.gd")
const Triggers := preload("res://scripts/core/triggers.gd")
const PULL := "PS5-TRIGGER"        ## Zeile auf der Seite STEUERUNG, nur mit so einem Controller
const RandomRally := preload("res://scripts/core/random_rally.gd")
const TimeTrial := preload("res://scripts/core/time_trial.gd")
const Drift := preload("res://scripts/core/drift.gd")

enum Page { MAIN, PAUSE, OPTIONS, BOARD, STAGES, RALLY, STANDING, SERVICE, DAILY, ASSISTS, NAME, ONLINE, VIDEO, WORK,
	WORLD, REGION, ENTRY, PODIUM, PAPER, RECEIPT, GARAGE, LOOK, TIRES, MUSIC, DRIFT, DRIFT_END, GROUPS, KEYS, CODRIVER, UPDATE, PLAY }

const ITEMS := {
	Page.MAIN: ["SPIELEN", "BESTENLISTE", "OPTIONEN", "BEENDEN"],
	Page.PLAY: ["KARRIERE", "ZEITJAGD", "RALLYE", "DAILY", "DRIFT", "ZURÜCK"],
	Page.DRIFT: ["LOSFAHREN", "BESTENLISTE", "ZURÜCK"],
	Page.DRIFT_END: ["NOCH EINMAL", "BESTENLISTE", "HAUPTMENÜ"],
	Page.OPTIONS: ["GESAMT", "MOTOR UND TURBO", "UMGEBUNG", "MUSIK", "BEIFAHRER", "STEUERUNG", "FAHRHILFEN", "BILD", "NAME", "ZURÜCK"],
	Page.CODRIVER: ["LAUTSTÄRKE", "ANSAGEN", "ZURÜCK"],
	Page.MUSIC: ["LAUTSTÄRKE", "IM MENÜ", "BEIM FAHREN", "ZURÜCK"],
	Page.VIDEO: ["ANZEIGE", "SCHÄRFE", "GHOSTS", "ZURÜCK"],
	Page.WORK: ["ÜBERSPRINGEN"],
	Page.ASSISTS: ["LENKHILFE", "TRAKTION", "ZURÜCK"],
	Page.DAILY: ["FAHREN", "ZURÜCK"],
}
const VIDEO_KEYS := ["window", "pixels", "ghosts"]
const VOLUME_STEP := 23
const VOLUME_KEYS := ["master", "engine", "world"]
const CODRIVER_TEXTS := [["ER SAGT DIE KURVEN AN", "UND ZEIGT SIE OBEN IM BILD"], ["NUR DER FUNK, OBEN", "IM BILD BLEIBT ES LEER"],
	["PFEILE UND ZAHLEN,", "ER SELBST IST STILL"], ["DU KENNST DIE STRECKE", "SCHON AUSWENDIG"]]
const KEYS_WIDE := 100.0       ## so viel breiter ist das Band auf der Seite STEUERUNG
const KEYS_X := [152, 236]     ## Mitte der Spalten Tastatur und Controller
const CATCH_TIME := 6.0        ## so lange wartet die Seite auf die neue Taste (s)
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
const COND_RECT := Rect2(0, 40, 230, 20)
const GROUP_STEP := 30
const PLAY_STEP := 35
const NEWS := "NEUE VERSION"   ## steht nur im Hauptmenü, wenn es eine gibt
const TABS := TimeTrial.GROUPS + ["RALLYE", "DAILY", "DRIFT"]   ## Reiter der Bestenliste
const RALLY_X := 70            ## hier fängt die Auswahl auf der Seite RALLYE an
const BOARD_TRACK := Rect2(230, 22, 170, 13)      ## links und rechts der Mitte anklicken blättert
const BOARD_WEATHER := Rect2(300, 35, 100, 12)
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
var cond: String = Stages.condition         ## auf der Streckenseite gewünschter Zustand; nicht jede Strecke hat jeden
var group := 0                             ## Kategorie der Zeitjagd
var _track_sel := 0                        ## zuletzt gewählte Strecke, auch wenn gerade ZURÜCK dran ist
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
var _board_wish := "winter"                ## Wetter in der Bestenliste, bleibt beim Blättern möglichst gleich
var _board_from := -1                      ## Seite, zu der es von der Bestenliste zurückgeht; -1 = Hauptmenü oder Pause
var _tab_rects: Array[Rect2] = []
var update: Update
var _key_col := 0                          ## Seite STEUERUNG: 0 = Tastatur, 1 = Controller
var _catch := 0.0                          ## Restzeit, in der die nächste Taste vergeben wird; 0 = aus
static var _mode := 0                      ## zuletzt gewählter Modus auf der Seite SPIELEN
var _driven := []                          ## gefahrene Strecken je Kategorie
var _loading := ""                         ## Name der Etappe, die gerade geladen wird

var page := Page.MAIN
var sel := 0
var _home := Page.MAIN         ## MAIN oder PAUSE, Ziel von "Zurueck"
var _t := 0.0                  ## seit Seitenwechsel
var _open_t := 0.0             ## seit dem Oeffnen (Streifen fahren herein)
var _repeat := 0.0
var _held := 0.0
var _wait_release := false     ## Taste, die das Menue geoeffnet hat, zaehlt nicht
var _rects: Array[Rect2] = []


func _ready() -> void:
	layer = 20
	_bind_pad("ui_accept", JOY_BUTTON_A)   # X am PS5-Controller
	_bind_pad("ui_cancel", JOY_BUTTON_B)   # O
	for a: Array in [["tab_prev", JOY_BUTTON_LEFT_SHOULDER, [KEY_Q, KEY_PAGEUP]], ["tab_next", JOY_BUTTON_RIGHT_SHOULDER, [KEY_E, KEY_PAGEDOWN]]]:
		if InputMap.has_action(a[0]):
			continue
		InputMap.add_action(a[0])
		_bind_pad(a[0], a[1])
		for k: Key in a[2]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a[0], e)
	process_mode = Node.PROCESS_MODE_ALWAYS
	career.attach(self)
	update = Update.new()
	update.started.connect(func() -> void: quit_requested.emit())
	update.found.connect(func() -> void:
		if page == Page.MAIN and sel >= _items().find(NEWS):   # BEENDEN rutscht eins tiefer
			sel += 1
		_layout())
	add_child(update)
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
		Page.MAIN when not Update.latest.is_empty():
			var list: Array = ITEMS[Page.MAIN].duplicate()
			list.insert(list.size() - 1, NEWS)
			return list
		Page.UPDATE:
			if update.step == Update.Step.LOADING:
				return ["ABBRECHEN"]
			if not Update.can_install():
				return ["SEITE ÖFFNEN", "ZURÜCK"]
			return ["INSTALLIEREN" if update.step == Update.Step.ASK else "NOCHMAL LADEN", "SEITE ÖFFNEN", "ZURÜCK"]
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
		Page.GROUPS:
			return TimeTrial.GROUPS + ["ZURÜCK"]
		Page.KEYS:
			return Controls.ACTIONS.map(func(a: Array) -> String: return a[1]) + ([PULL] if Triggers.pad_there() else []) + ["GRUNDEINSTELLUNG", "ZURÜCK"]
		Page.STAGES:
			return TimeTrial.stages(group).map(func(id: String) -> String: return Stages.title(id)) + ["ZURÜCK"]
		Page.RALLY:
			if Rally.career:
				return ["WEITERFAHREN", "AUFGEBEN", "ZURÜCK"]
			if Rally.active:
				return ["WEITERFAHREN", "NEUE RALLYE", "ZURÜCK"]
			return ["ART", "REGELN"] + (["NUMMER"] if Rally.random else []) + ["STARTEN", "ZURÜCK"]
		Page.STANDING when Rally.wrecked:
			return ["HAUPTMENÜ"]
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
		_open_board()
		_online_view = online.joined()   # wer angemeldet ist, sieht zuerst alle Fahrer
		_fetch_in = 0.0
	if p != Page.ONLINE:
		_msg = ""
	_catch = 0.0
	if p == Page.KEYS:
		_key_col = int(Controls.pad_there())
	if p == Page.GROUPS:
		_driven = range(TimeTrial.GROUPS.size()).map(func(g: int) -> int: return TimeTrial.driven(g, boards))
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
	if _catch > 0.0:
		_catch -= delta
		return
	if page == Page.BOARD and _online_view and _fetch_in >= 0.0:
		_fetch_in -= delta
		if _fetch_in < 0.0:
			online.load_board(board_stage)
	if page == Page.DAILY and _day != Daily.today_id():
		_go(Page.DAILY)   # Mitternacht
	if page == Page.KEYS:
		_sync_update()   # PS5-Controller angesteckt oder abgezogen
	if page == Page.KEYS and _items()[sel] == PULL:
		Triggers.preview()
	else:
		Triggers.off()
	if _wait_release:
		_wait_release = Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("pause")
		if page == Page.KEYS:   # die gerade vergebene Taste soll nicht auch noch das Menü bedienen
			for a: String in ["ui_up", "ui_down", "ui_left", "ui_right"]:
				_wait_release = _wait_release or Input.is_action_pressed(a)
		return
	if page == Page.NAME:
		_name_move()
		return
	if CAREER.has(page):
		for a: Array in [["ui_down", Vector2i(0, 1)], ["ui_up", Vector2i(0, -1)], ["ui_right", Vector2i(1, 0)], ["ui_left", Vector2i(-1, 0)]]:
			if Input.is_action_just_pressed(a[0]) and _main_axis(a[1]):
				career.steer(CAREER[page], a[1])
				return
	if page in [Page.BOARD, Page.STAGES] and Input.is_action_just_pressed("tab_next"):
		_tab_step(1)
	elif page in [Page.BOARD, Page.STAGES] and Input.is_action_just_pressed("tab_prev"):
		_tab_step(-1)
	elif page == Page.BOARD and Input.is_action_just_pressed("ui_down"):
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
	elif page == Page.KEYS and _items()[sel] == PULL and (Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_left")):
		_pull_step(1 if Input.is_action_just_pressed("ui_right") else -1)
	elif page == Page.KEYS and (Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_left")):
		_key_col = 1 - _key_col
	elif page == Page.CODRIVER and Input.is_action_just_pressed("ui_right"):
		_codriver_step(1)
	elif page == Page.CODRIVER and Input.is_action_just_pressed("ui_left"):
		_codriver_step(-1)
	elif page == Page.RALLY and _rally_rows() > sel and (Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("ui_left")):
		_rally_choice(1 if Input.is_action_just_pressed("ui_right") else -1)
	elif page == Page.ASSISTS and Input.is_action_just_pressed("ui_right"):
		_assist_step(1)
	elif page == Page.ASSISTS and Input.is_action_just_pressed("ui_left"):
		_assist_step(-1)
	_slide_input(delta)
	_hold_scroll(delta)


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


# --- Rallye: Auswahl vor dem Start ----------------------------------------------------

## So viele Zeilen mit einer Auswahl stehen oben auf der Seite RALLYE
func _rally_rows() -> int:
	return 0 if page != Page.RALLY or Rally.career or Rally.active else (3 if Rally.random else 2)


func _rally_choice(dir: int) -> void:
	match _items()[sel]:
		"ART": Rally.random = not Rally.random
		"REGELN": Rally.hard = not Rally.hard
		"NUMMER": Rally.number += dir
	_rally_changed()


## Plan und Bestzeit zur Auswahl; die Nummer läuft im Kreis
func _rally_changed() -> void:
	if Rally.number == 0:
		Rally.number = randi_range(1, RandomRally.NUMBERS)
	Rally.number = posmod(Rally.number - 1, RandomRally.NUMBERS) + 1
	Rally.plan = RandomRally.plan(Rally.number) if Rally.random else Rally.LEGS
	var list: Array = boards.get(Rally.run_id(), [])
	Rally.best = list[0] if not list.is_empty() else {}
	_layout()


func _codriver_step(dir: int) -> void:
	if sel != 1:
		return
	var list := Settings.CODRIVER_MODES
	settings.codriver = list[posmod(list.find(settings.codriver) + dir, list.size())]
	codriver_changed.emit()


# --- Steuerung ---------------------------------------------------------------------

func _start_catch() -> void:
	if _key_col == 1 and not Controls.pad_there():
		_msg = "KEIN CONTROLLER DA"
		return
	_msg = ""
	_catch = CATCH_TIME


## Die nächste Taste gehört der gewählten Aktion. ESC und OPTIONS brechen ab.
func _catch_input(event: InputEvent) -> void:
	var done := false
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		var code := int(event.physical_keycode)
		if code == KEY_ESCAPE:
			done = true
		elif _key_col == 0:
			if code in Controls.FIXED_KEYS or (code >= KEY_F1 and code <= KEY_F35) or code == 0:
				_msg = "SCHON FEST VERGEBEN, NIMM EINE ANDERE"
			else:
				Controls.bind_key(Controls.ACTIONS[sel][0], code)
				done = true
	elif event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion:
		var code := Controls.code_of(event)
		if event is InputEventJoypadButton and event.button_index in Controls.FIXED_BUTTONS:
			done = true
		elif _key_col == 1 and code != "":
			Controls.bind_pad(Controls.ACTIONS[sel][0], code)
			done = true
	elif event is InputEventMouseButton and event.pressed:
		done = true
	if done:
		_msg = ""
		_catch = 0.0
		_wait_release = true


## Widerstand der PS5-Trigger
func _pull_step(dir: int) -> void:
	Triggers.level = posmod(Triggers.level + dir, Settings.TRIGGER_NAMES.size())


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


func _shown_track() -> String:
	return TimeTrial.stages(group)[_track_sel]


func _cond_step(dir: int) -> void:
	var list := TimeTrial.weathers(_shown_track())
	cond = list[posmod(list.find(TimeTrial.weather_for(_shown_track(), cond)) + dir, list.size())]


## Nächste Kategorie, auf der Streckenseite oder in der Bestenliste
func _tab_step(dir: int) -> void:
	if page == Page.STAGES:
		group = posmod(group + dir, TimeTrial.GROUPS.size())
		_scroll = 0
		_go(Page.STAGES)
	else:
		_open_tab(posmod(_board_tab() + dir, TABS.size()))


# --- Bestenliste ------------------------------------------------------------------

func _open_board() -> void:
	var part := Stages.split_run(board_stage)
	if TimeTrial.has(part[0]):
		_board_wish = part[1]
	elif not (Daily.is_daily(board_stage) or Drift.is_track(board_stage) or board_stage.begins_with(Rally.RUN)):
		_open_tab(0)   # z. B. nach einer Probefahrt


func _board_tab() -> int:
	if Daily.is_daily(board_stage):
		return TABS.find("DAILY")
	if Drift.is_track(board_stage):
		return TABS.find("DRIFT")
	return TABS.find("RALLYE") if board_stage.begins_with(Rally.RUN) else TimeTrial.group_of(Stages.split_run(board_stage)[0])


func _open_tab(tab: int) -> void:
	match TABS[tab]:
		"RALLYE": _show_board(Rally.run_id())
		"DAILY": _show_board(_days()[0])
		"DRIFT": _show_board(DriftPages.track)
		_:
			var id: String = TimeTrial.stages(tab)[0]
			_show_board(Stages.run_id(id, TimeTrial.weather_for(id, _board_wish)))


func _show_board(id: String) -> void:
	board_stage = id
	_t = 0.0
	_fetch_in = 0.25


## links/rechts = Strecke, hoch/runter = Wetter; beim Daily beides Tage
func _board_step(dir: int, weather := 0) -> void:
	if Daily.is_daily(board_stage):
		var days := _days()
		_show_board(days[posmod(days.find(board_stage) + dir + weather, days.size())])
	elif Drift.is_track(board_stage):
		var list: Array = Drift.DriftTracks.LIST.keys()
		_show_board(list[posmod(list.find(board_stage) + dir, list.size())])
	elif board_stage.begins_with(Rally.RUN):
		_show_board(Rally.RUN if board_stage == Rally.RUN_HARD else Rally.RUN_HARD)
	else:
		var part := Stages.split_run(board_stage)
		var ids := TimeTrial.stages(_board_tab())
		var id: String = ids[posmod(ids.find(part[0]) + dir, ids.size())]
		if weather != 0:
			var list := TimeTrial.weathers(id)
			_board_wish = list[posmod(list.find(part[1]) + weather, list.size())]
		_show_board(Stages.run_id(id, TimeTrial.weather_for(id, _board_wish)))


## Einträge der gezeigten Liste, beim Driften mit Punkten statt Zeit
func _board_entries() -> Array:
	if _online_view:
		return online.boards.get(board_stage, {}).get("entries", [])
	if Drift.is_track(board_stage):
		return Drift.runs(board_stage).map(func(e: Dictionary) -> Dictionary: return e.merged({"name": e.get("name", settings.player)}, true))
	return boards.get(board_stage, [])


func _click_board(m: Vector2) -> bool:
	for i in _tab_rects.size():
		if _tab_rects[i].has_point(m):
			_open_tab(i)
			return true
	if BOARD_TRACK.has_point(m):
		_board_step(-1 if m.x < BOARD_TRACK.get_center().x else 1)
	elif BOARD_WEATHER.has_point(m):
		_board_step(0, 1)
	return BOARD_TRACK.has_point(m) or BOARD_WEATHER.has_point(m)


## Alle Tage mit Zeiten, der neueste zuerst; heute ist immer dabei.
func _days() -> Array:
	var list := boards.keys().filter(func(id: String) -> bool: return Daily.is_daily(id))
	if not Daily.today_id() in list:
		list.append(Daily.today_id())
	list.sort_custom(func(a: String, b: String) -> bool: return a.get_slice("_", 1) > b.get_slice("_", 1))
	return list


## Hoch oder runter gehalten: durch die langen Streckenlisten laufen
func _hold_scroll(delta: float) -> void:
	var dir := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	if page != Page.STAGES or dir == 0:
		_held = 0.0
		return
	_held += delta
	if _held > 0.45:
		_held -= 0.08
		if sel + dir >= 0 and sel + dir < _items().size():
			_move(dir)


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
	if _catch > 0.0:
		_catch_input(event)
		get_viewport().set_input_as_handled()
		return
	if page == Page.RALLY and sel < _rally_rows() and _items()[sel] == "NUMMER" and event is InputEventKey and event.pressed and event.unicode >= 48 and event.unicode <= 57:
		Rally.number = maxi((Rally.number * 10 + int(event.unicode) - 48) % (RandomRally.NUMBERS + 1), 1)
		_rally_changed()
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
		_cond_step(-1 if m.x < 30.0 else 1)
		return
	if page == Page.BOARD and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _click_board(m):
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
		elif page == Page.RALLY and hit < _rally_rows():
			_rally_choice(-1 if m.x < RALLY_X + 14 else 1)
		elif page == Page.CODRIVER and hit == 1:
			_codriver_step(-1 if m.x < SLIDER_X + 14 else 1)
		elif page == Page.KEYS and hit < Controls.ACTIONS.size() and m.x > 110.0:
			_key_col = int(m.x > (KEYS_X[0] + KEYS_X[1]) / 2.0)
			_start_catch()
		elif page == Page.KEYS and _items()[hit] == PULL:
			_pull_step(-1 if m.x < KEYS_X[1] else 1)
		elif page == Page.ASSISTS and hit < ASSIST_KEYS.size():
			_set_assist(hit, int((m.x - SLIDER_X) / ASSIST_STEP))
		elif page == Page.SERVICE and hit < Rally.PARTS.size() and m.x > 150.0:
			_repair_to(Rally.PARTS[hit], int(_repairs.get(Rally.PARTS[hit], 0)) + (1 if m.x > 178.0 else -1))
		else:
			_activate()


func _move(dir: int) -> void:
	sel = posmod(sel + dir, _items().size())
	if page == Page.KEYS:
		_msg = ""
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
		Page.UPDATE when update.step == Update.Step.LOADING:
			update.cancel()
			_go(Page.UPDATE)
		Page.UPDATE:
			_go(Page.MAIN)
			sel = _items().find(NEWS)
		Page.CODRIVER:
			settings.save()
			_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("BEIFAHRER"))
		Page.KEYS:
			settings.save()
			_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("STEUERUNG"))
		Page.MUSIC:
			settings.save()
			_go(Page.OPTIONS, ITEMS[Page.OPTIONS].find("MUSIK"))
		Page.WORK:
			_activate()
		Page.BOARD:
			_go(_home if _board_from < 0 else _board_from)
			sel = _items().find("BESTENLISTE")
			_board_from = -1
		Page.RALLY:
			if Rally.career:
				leave_career()
				return
			_go(Page.PLAY, ITEMS[Page.PLAY].find("RALLYE"))
		Page.DAILY:
			_go(Page.PLAY, ITEMS[Page.PLAY].find("DAILY"))
		Page.GROUPS:
			_go(Page.PLAY, ITEMS[Page.PLAY].find("ZEITJAGD"))
		Page.STAGES:
			_go(Page.GROUPS, group)
		Page.DRIFT:
			drift_shown.emit(false)
			_go(Page.PLAY, ITEMS[Page.PLAY].find("DRIFT"))
		Page.PLAY:
			_go(Page.MAIN)
		Page.PAUSE:
			resume_requested.emit()


## Aus der Karriere zurück zur Auswahl der Modi; main.gd stellt vorher das Auto wieder hin
func leave_career() -> void:
	menu_requested.emit()
	_go(Page.PLAY, ITEMS[Page.PLAY].find("KARRIERE"))


func _find_option(item: String) -> int:
	page = Page.OPTIONS
	return _items().find(item)


func _activate() -> void:
	if page == Page.STAGES and sel < TimeTrial.stages(group).size():
		start_requested.emit(_shown_track(), TimeTrial.weather_for(_shown_track(), cond))
		return
	if page == Page.GROUPS and sel < TimeTrial.GROUPS.size():
		_open_group(sel)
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
	if page in [Page.MUSIC, Page.CODRIVER] and sel == 0:
		return
	if page == Page.RALLY and sel < _rally_rows():
		if _items()[sel] == "NUMMER":   # neu würfeln
			Rally.number = randi_range(1, RandomRally.NUMBERS)
		_rally_choice(0)
		return
	if page == Page.CODRIVER and sel == 1:
		_codriver_step(1)
		return
	if page == Page.KEYS and sel < Controls.ACTIONS.size():
		_start_catch()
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
	if item in ["AUFGEBEN", "NEUE RALLYE", "KONTO LÖSCHEN", "NEU ANFANGEN", "GRUNDEINSTELLUNG"] and _confirm != item:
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
	if page == Page.PLAY and item != "ZURÜCK":
		_mode = sel
	match item:
		"SPIELEN": _go(Page.PLAY, _mode)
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
			if not Rally.active:
				_rally_changed()
			_go(Page.RALLY)
			sel = _items().find("WEITERFAHREN" if Rally.active else "STARTEN")
		"DAILY": _go(Page.DAILY)
		"DRIFT": _go(Page.DRIFT)
		"LOSFAHREN": drift_requested.emit(DriftPages.track)
		"NOCH EINMAL": restart_requested.emit()
		"FAHREN": start_requested.emit(_day, Daily.condition(_day))
		"NEUE RALLYE":
			Rally.clear()
			_rally_changed()
			_go(Page.RALLY)
			sel = _items().find("STARTEN")
		"STARTEN":
			Rally.start_new()
			rally_leg_requested.emit()
		"WEITERFAHREN": _next_leg()
		"AUFGEBEN":
			if page == Page.RALLY:   # Karriere, zwischen zwei Etappen
				Career.abandon()
				_go(Page.WORLD)
			else:
				menu_requested.emit()
		"ZEITJAGD": _go(Page.GROUPS, TimeTrial.group_of(Stages.current))
		"BESTENLISTE":
			if page in [Page.DRIFT, Page.DRIFT_END]:
				_board_from = page
				board_stage = DriftPages.track
			_go(Page.BOARD)
		"OPTIONEN": _go(Page.OPTIONS)
		NEWS:
			update.cancel()
			_go(Page.UPDATE)
		"INSTALLIEREN", "NOCHMAL LADEN":
			update.install()
			_go(Page.UPDATE)
		"ABBRECHEN": _back()
		"SEITE ÖFFNEN":
			_msg = "SCHAU IN DEINEN BROWSER" if OS.shell_open(Update.PAGE) == OK else "DER BROWSER GEHT NICHT AUF"
		"MUSIK": _go(Page.MUSIC)
		"BEIFAHRER": _go(Page.CODRIVER)
		"STEUERUNG": _go(Page.KEYS)
		PULL: _pull_step(1)
		"GRUNDEINSTELLUNG":
			_confirm = ""
			Controls.reset()
			Triggers.level = 1
		"FAHRHILFEN": _go(Page.ASSISTS)
		"NAME": _go(Page.NAME)
		"BILD": _go(Page.VIDEO)
		"BEENDEN": quit_requested.emit()
		"WEITER": resume_requested.emit()
		"NEUSTART": restart_requested.emit()
		"HAUPTMENÜ": menu_requested.emit()
		"PROBE ENDE": test_ended.emit()
		"ZURÜCK": _back()


## Streckenseite einer Kategorie; steht man gerade auf einer ihrer Strecken, ist die gewählt
func _open_group(g: int) -> void:
	group = g
	_scroll = 0
	_go(Page.STAGES, maxi(0, TimeTrial.stages(g).find(Stages.current)))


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
	if i == 0 and page in [Page.MUSIC, Page.CODRIVER]:
		return "music" if page == Page.MUSIC else "codriver"
	return ""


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
	if page == Page.STAGES and sel < _items().size() - 1:
		_track_sel = sel
		_scroll = clampi(_scroll, maxi(0, sel - SHOWN_STAGES + 1), sel)
	for i in _items().size():
		if CAREER.has(page):
			_rects.append(career.rect(CAREER[page], i))
			continue
		match page:
			Page.OPTIONS:
				_rects.append(Rect2(0, 52 + i * VOLUME_STEP, 150, VOLUME_STEP) if i < VOLUME_KEYS.size() else Rect2(0, _option_y(i) - 2, 144, 17))
			Page.CODRIVER:
				_rects.append([Rect2(0, 42, 150, 26), Rect2(0, 74, 230, 56), Rect2(0, 226, 128, 21)][i])
			Page.KEYS:
				_rects.append(Rect2(0, _key_y(i) - 3, 285, 12) if i < Controls.ACTIONS.size() or _items()[i] == PULL else Rect2(0, _key_y(i) - 2, 206, 17))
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
				if i == _items().size() - 1:
					_rects.append(Rect2(0, 226, 128, 21))
				elif i >= _scroll and i < _scroll + SHOWN_STAGES:
					_rects.append(Rect2(0, 75 + (i - _scroll) * 36, 170, 34))
				else:
					_rects.append(Rect2())
			Page.GROUPS:
				_rects.append(Rect2(0, 226, 128, 21) if i == TimeTrial.GROUPS.size() else Rect2(0, 42 + i * GROUP_STEP, 170, GROUP_STEP - 2))
			Page.RALLY when i < _rally_rows():
				_rects.append(Rect2(0, 43 + i * 17, 216, 17))
			Page.RALLY, Page.DAILY, Page.DRIFT, Page.DRIFT_END, Page.UPDATE:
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
				_rects.append(Rect2(0, _home_y(i) - 4, 158 if _items()[i] == NEWS else 144, 20))
			Page.PLAY:
				_rects.append(Rect2(0, 226, 128, 21) if i == _items().size() - 1 else Rect2(0, 44 + i * PLAY_STEP, 190, PLAY_STEP - 3))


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
	var wide := KEYS_WIDE if page == Page.KEYS else 0.0
	p.g.draw_set_transform(Vector2(roundf(-(340.0 + wide) * k * k), 0))
	_band(p, -260, 274 + wide, p.INK)
	_band(p, 274 + wide, 300 + wide, p.RED)
	_band(p, 300 + wide, 312 + wide, p.YELLOW)
	_band(p, 312 + wide, 317 + wide, p.WHITE)
	_band(p, 317 + wide, 320 + wide, p.INK)
	if page == Page.STANDING:
		career.paint_standing(p)
	elif page == Page.OPTIONS:
		_paint_options(p)
	elif page == Page.PLAY:
		_paint_play(p)
	elif page == Page.GROUPS:
		_paint_groups(p)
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
	elif page == Page.CODRIVER:
		_paint_codriver(p)
	elif page == Page.KEYS:
		_paint_keys(p)
	elif page == Page.UPDATE:
		_paint_update(p)
	elif page == Page.NAME:
		_paint_name(p)
	elif page == Page.ONLINE:
		_paint_online(p)
	else:
		p.text("GROUP", 16, 16, 6, p.WHITE)
		p.text("P", 16, 66, 10, p.RED)
		if page == Page.PAUSE:
			p.text("PAUSE", 78, 72, 2, p.YELLOW)
		else:
			for i in 3:
				p.text(["RALLYE", "GEGEN", "DIE ZEIT"][i], 78, 72 + i * 12, 1, p.GREY)
		for i in _items().size():
			_item(p, i, _home_y(i), 158 if _items()[i] == NEWS else 144, 21, p.GREEN if _items()[i] == NEWS else p.WHITE)
		if page == Page.MAIN:
			p.text(Update.label(Update.own()).replace("VERSION", "").strip_edges(), 146, 257, 1, p.GREY, false, 2)
	var hint := Controls.ok() + ": OK"
	if page == Page.NAME:
		hint += "   %s: LÖSCHEN" % Controls.back()
		if not Controls.pad_there():
			hint = "TIPPEN, DANN ENTER"
	elif page == Page.MUSIC and sel in [1, 2] and settings.music[MUSIC_KEYS[sel]] != "":
		hint = Controls.ok() + ": NÄCHSTES LIED"
	elif page == Page.KEYS and _items()[sel] == PULL:
		hint = "CONTROLLER NICHT ERREICHBAR" if Triggers.bus == "N" else "LINKS/RECHTS: WIDERSTAND"
	elif page == Page.KEYS and sel < Controls.ACTIONS.size():
		hint = "ESC: ABBRECHEN" if _catch > 0.0 else "%s: NEU BELEGEN   LINKS/RECHTS: SPALTE" % Controls.ok()
	elif not page in [Page.MAIN, Page.SERVICE, Page.STANDING, Page.DRIFT_END]:
		hint += "   %s: %s" % [Controls.back(), "WEITER" if page == Page.PAUSE else "ZURÜCK"]
	if page == Page.KEYS and _msg != "":
		hint = _msg
	p.text(hint, 16, 259 if page in [Page.OPTIONS, Page.KEYS, Page.RALLY, Page.DAILY, Page.DRIFT, Page.DRIFT_END, Page.ONLINE, Page.UPDATE] else 257, 1, p.RED if page == Page.KEYS and _msg != "" else p.GREY)
	p.g.draw_set_transform(Vector2.ZERO)


func _band(p: PixelCanvas, x0: float, x1: float, c: Color) -> void:
	var d := PixelCanvas.GRID.y * SLANT
	p.g.draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0),
		Vector2(x1 - d, PixelCanvas.GRID.y), Vector2(x0 - d, PixelCanvas.GRID.y)]), c)


## h = Höhe des Balkens; steht die Liste enger, passt er sich an
func _item(p: PixelCanvas, i: int, y: int, w := 128, h := 21, c := PixelCanvas.WHITE) -> void:
	var on := i == sel
	var sure: bool = _confirm == _items()[i]
	if on:
		p.box(0, y - (h - 14) / 2.0, w, h, p.RED if sure else p.YELLOW)
	p.text("SICHER?" if sure else _items()[i], 16, y, 2, (p.WHITE if sure else c) if sure or not on else p.INK)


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
	for i in range(VOLUME_KEYS.size(), _items().size()):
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
	return 124 + (i - VOLUME_KEYS.size()) * 17


func _paint_codriver(p: PixelCanvas) -> void:
	p.text("BEIFAHRER", 16, 16, 3, p.WHITE)
	_slider(p, 0, "codriver", 44)
	var on := sel == 1
	var at := Settings.CODRIVER_MODES.find(settings.codriver)
	var word: String = Settings.CODRIVER_NAMES[at]
	if on:
		p.box(0, 74, 8, 56, p.YELLOW)
	p.text("ANSAGEN", SLIDER_X, 76, 1, p.YELLOW if on else p.WHITE)
	p.text("<", SLIDER_X, 87, 2, p.YELLOW if on else COL_OFF)
	p.text(word, SLIDER_X + 12, 87, 2, p.WHITE if at < 3 else p.GREY)
	p.text(">", SLIDER_X + 16 + p.text_width(word, 2), 87, 2, p.YELLOW if on else COL_OFF)
	for n in Settings.CODRIVER_MODES.size():
		p.box(SLIDER_X + n * 24, 104, 22, 4, p.YELLOW if n == at else COL_OFF)
	for n in 2:
		p.text(CODRIVER_TEXTS[at][n], SLIDER_X, 112 + n * 10, 1, p.GREY)
	p.text("BEIM FAHREN SCHALTET F4 UM.", SLIDER_X, 144, 1, p.GREY)
	_item(p, 2, 230)


## Zeilen der Seite STEUERUNG
func _key_y(i: int) -> int:
	var n := Controls.ACTIONS.size()
	if not PULL in _items():
		return 58 + i * 13 if i < n else 220 + (i - n) * 18
	return 53 + i * 12 if i < n else [201, 218, 236][i - n]


func _paint_keys(p: PixelCanvas) -> void:
	p.text("STEUERUNG", 16, 14, 3, p.WHITE)
	p.text("TASTATUR", KEYS_X[0], _key_y(0) - 14, 1, p.GREY, false, 1)
	p.text("CONTROLLER", KEYS_X[1], _key_y(0) - 14, 1, p.GREY, false, 1)
	for i in Controls.ACTIONS.size():
		var y := _key_y(i)
		var on := i == sel
		p.text(Controls.ACTIONS[i][1], 16, y, 1, p.YELLOW if on else p.WHITE)
		for c in 2:
			var word := Controls.key_text(Controls.ACTIONS[i][0]) if c == 0 else Controls.pad_text(Controls.ACTIONS[i][0])
			var here := on and c == _key_col
			if here:
				p.box(KEYS_X[c] - 41, y - 3, 82, 13, p.RED if _catch > 0.0 else p.YELLOW)
			if here and _catch > 0.0:
				word = "DRÜCK ETWAS" if fmod(_catch, 0.8) > 0.25 else ""
			p.text(word, KEYS_X[c], y, 1, p.INK if here and _catch <= 0.0 else p.WHITE, false, 1)
	for i in range(Controls.ACTIONS.size(), _items().size()):
		if _items()[i] == PULL:
			var y := _key_y(i)
			if i == sel:
				p.box(KEYS_X[1] - 25, y - 3, 50, 13, p.YELLOW)
			p.text(PULL, 16, y, 1, p.YELLOW if i == sel else p.WHITE)
			p.text(Settings.TRIGGER_NAMES[Triggers.level], KEYS_X[1], y, 1, p.INK if i == sel else p.WHITE, false, 1)
		else:
			_item(p, i, _key_y(i), 206, 17)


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


## Die Modi, jeder mit einer Zeile dazu
func _paint_play(p: PixelCanvas) -> void:
	var lines := ["VOM KLEINWAGEN IN DIE WÜSTE", "%d STRECKEN GEGEN DIE UHR" % TimeTrial.count(), "%d ETAPPEN, DER SCHADEN BLEIBT" % Rally.LEGS.size(),
		"HEUTE: " + Stages.title(Daily.today_id()), "QUER ÜBER %d RENNSTRECKEN" % Drift.DriftTracks.LIST.size()]
	p.text("SPIELEN", 16, 14, 3, p.WHITE)
	for i in lines.size():
		var y := 44 + i * PLAY_STEP
		var on := i == sel
		if on:
			p.box(0, y, 190, PLAY_STEP - 3, p.YELLOW)
		p.text(_items()[i], 16, y + 4, 2, p.INK if on else p.WHITE)
		p.text(lines[i], 16, y + 21, 1, p.INK if on else p.GREY)
	_item(p, lines.size(), 230)


func _paint_groups(p: PixelCanvas) -> void:
	p.text("ZEITJAGD", 16, 14, 3, p.WHITE)
	for i in TimeTrial.GROUPS.size():
		var y := 42 + i * GROUP_STEP
		var on := i == sel
		if on:
			p.box(0, y, 170, GROUP_STEP - 2, p.YELLOW)
		p.text(TimeTrial.GROUPS[i], 16, y + 3, 2, p.INK if on else p.WHITE)
		p.text("%d VON %d GEFAHREN" % [_driven[i], TimeTrial.stages(i).size()], 16, y + 19, 1, p.INK if on else p.GREY)
	_item(p, TimeTrial.GROUPS.size(), 230)


func _paint_stages(p: PixelCanvas) -> void:
	var ids := TimeTrial.stages(group)
	var shown := _shown_track()
	var now := TimeTrial.weather_for(shown, cond)
	var hard := now in Stages.HARD
	p.text("%s/%s: KATEGORIE" % [_tab_key(false), _tab_key(true)], 16, 5, 1, p.GREY)
	p.text(TimeTrial.GROUPS[group], 16, 16, 3, p.WHITE)
	var word := Stages.weather_word(now)
	if TimeTrial.weathers(shown).size() > 1:
		p.text("<", 16, 43, 2, p.WHITE)
		p.text(">", 32 + p.text_width(word, 2), 43, 2, p.WHITE)
	p.text(word, 28, 43, 2, p.RED if hard else p.YELLOW)
	var line := ["SCHWER"] if hard else []
	if TimeTrial.rally_title(shown) != "":
		line = ["RALLYE " + TimeTrial.rally_title(shown), "REIFEN " + Kit.TIRES[TimeTrial.tires(shown, now)].title]
	p.text("   ".join(line), 16, 62, 1, p.GREY)
	for i in range(_scroll, mini(_scroll + SHOWN_STAGES, ids.size())):
		var id: String = ids[i]
		var y := 75 + (i - _scroll) * 36
		var on := i == sel
		if on:
			p.box(0, y, 170, 34, p.YELLOW)
		var list: Array = boards.get(Stages.run_id(id, TimeTrial.weather_for(id, cond)), [])
		var best := Leaderboard.format_ms(int(list[0].get("time_ms", -1))) if not list.is_empty() else "--:--.--"
		p.text(Stages.title(id), 16, y + 5, 2, p.INK if on else p.WHITE)
		p.text(TimeTrial.km(id) + " KM   BEST " + best, 16, y + 22, 1, p.INK if on else p.GREY)
	# Laufbalken: es gibt mehr Strecken, als auf die Seite passen
	var h := SHOWN_STAGES * 36 - 2
	p.box(2, 75, 3, h, COL_OFF)
	p.box(2, 75 + h * _scroll / ids.size(), 3, maxi(6, h * SHOWN_STAGES / ids.size()), p.RED)
	_item(p, ids.size(), 230)


## Schultertaste am Controller, sonst Q und E
func _tab_key(next: bool) -> String:
	if not Controls.pad_there():
		return "E" if next else "Q"
	return Controls.button_name(JOY_BUTTON_RIGHT_SHOULDER if next else JOY_BUTTON_LEFT_SHOULDER)


## Hauptmenü und Pause
func _home_y(i: int) -> int:
	return 152 + i * 20


func _paint_update(p: PixelCanvas) -> void:
	var mb := roundi(Update.setup_size / 1000000.0)
	p.text(NEWS, 16, 16, 3, p.WHITE)
	p.text(Update.label(Update.latest), 16, 48, 2, p.GREEN)
	p.text("DU HAST " + Update.label(Update.own()), 16, 68, 1, p.GREY)
	var lines := ["DER BROWSER ÖFFNET DIE SEITE ZUM", "HERUNTERLADEN. MACH DAS SPIEL ZU,", "BEVOR DU DIE NEUE VERSION", "ENTPACKST."]
	if Update.can_install() and Update.installed():
		lines = ["DAS SPIEL LÄDT DIE NEUE VERSION", "(%d MB), GEHT KURZ ZU UND STARTET" % mb, "DANN VON SELBST WIEDER."]
	elif Update.can_install():
		lines = ["DAS SPIEL LÄDT DAS SETUP (%d MB)" % mb, "UND GEHT ZU. DANACH STEHT GROUP P", "IM STARTMENÜ, DEN ALTEN ORDNER", "KANNST DU LÖSCHEN."]
	for n in lines.size():
		p.text(lines[n], 16, 90 + n * 12, 1, p.WHITE)
	p.text("ZEITEN UND KARRIERE BLEIBEN.", 16, 144, 1, p.GREY)
	if update.step == Update.Step.LOADING:
		p.text("%d VON %d MB" % [floori(update.progress() * mb), mb], 16, 170, 1, p.YELLOW)
		for k in 20:
			p.box(16 + k * 8, 182, 6, 10, p.GREEN if k < int(update.progress() * 20.0) else COL_OFF)
	elif update.step == Update.Step.FAILED:
		p.text("DAS HAT NICHT GEKLAPPT", 16, 170, 1, p.RED)
	else:
		p.text(_msg, 16, 170, 1, p.YELLOW)
	for i in _items().size():
		_item(p, i, _rally_y(i), 160)
	_sync_update()


## Bricht das Laden ab, hat die Seite wieder andere Punkte
func _sync_update() -> void:
	if _rects.size() != _items().size():
		sel = 0
		_layout()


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
	var y := 58
	var tight := 12
	if Rally.career or Rally.active:
		var rules := "" if Rally.career else (("NUMMER %d   " % Rally.number if Rally.random else "") + ("HARDCORE" if Rally.hard else ""))
		p.text(rules if rules != "" else "%d ETAPPEN. DER SCHADEN BLEIBT." % Rally.plan.size(), 16, 42, 1, p.RED if Rally.hard and not Rally.career else p.GREY)
	else:
		_paint_rally_rows(p)
		y = 85 + (_rally_rows() - 2) * 17
		tight = 11
	for i in Rally.plan.size():
		var done := Rally.active and i < Rally.legs.size()
		var next := Rally.active and not Rally.service_due and i == Rally.legs.size()
		var c := p.YELLOW if next else (p.GREY if done else p.WHITE)
		p.text(str(i + 1), 16, y, 1, c)
		if Rally.career and not done:   # nur die Vorhersage verraten
			var l: Array = Career.RALLIES[Career.event.rally].legs[i]
			p.text(Stages.title(l[0]), 28, y, 1, c)
			p.text(Career.forecast(l)[0], 190, y, 1, p.GREY, false, 2)
		elif Rally.random and not done:
			var name := Stages.title(Rally.plan[i][0])
			var sky := Stages.weather_word(Rally.plan[i][1])
			p.text(name, 28, y, 1, c)
			if sky != name:   # NACHT UND STURM heißt schon die Strecke
				p.text(sky, maxi(184, 32 + (name.length() + sky.length()) * 6), y, 1, p.GREY, false, 2)
		else:
			p.text(Rally.leg_title(i), 28, y, 1, c)
		if done:
			p.text(Leaderboard.format_ms(int(Rally.legs[i].ms)), 190, y, 1, c, false, 2)
		y += tight
		if i + 1 in Rally.services:
			var due := Rally.active and Rally.service_due and Rally.legs.size() == i + 1
			p.text("SERVICE", 28, y, 1, p.YELLOW if due else p.BLUE)
			y += tight
	if Rally.active:
		p.text("BISHER " + Leaderboard.format_ms(Rally.total()), 16, y + 4, 1, p.WHITE)
	if Rally.career:
		p.text("PLATZ %d VON %d" % [Career.place_of(Career.standing(Rally.legs.size())), Career.DRIVERS.size() + 1] if not Rally.legs.is_empty() else "", 16, y + 16, 1, p.YELLOW)
	elif Rally.random:
		if not Rally.legs.is_empty() and Rally.active:
			p.text("PLATZ %d VON %d" % [RandomRally.place(), Career.DRIVERS.size() + 1], 16, y + 16, 1, p.YELLOW)
	else:
		p.text("BESTE  " + Leaderboard.format_ms(int(Rally.best.get("time_ms", -1))), 16, y + (16 if Rally.active else 5), 1, p.GREY)
	for i in range(_rally_rows(), _items().size()):
		_item(p, i, _rally_y(i), 160)


## Auswahl vor dem Start, darunter in Rot, was Hardcore heißt
func _paint_rally_rows(p: PixelCanvas) -> void:
	var words := {"ART": "ZUFALL" if Rally.random else "KLASSISCH", "REGELN": "HARDCORE" if Rally.hard else "NORMAL", "NUMMER": str(Rally.number)}
	for i in _rally_rows():
		var y := 45 + i * 17
		var on := i == sel
		var name: String = _items()[i]
		if on:
			p.box(0, y - 2, 8, 17, p.YELLOW)
		p.text(name, 16, y + 4, 1, p.YELLOW if on else p.GREY)
		p.text("<", RALLY_X, y, 2, p.YELLOW if on else COL_OFF)
		p.text(words[name], RALLY_X + 12, y, 2, p.RED if words[name] == "HARDCORE" else p.WHITE)
		p.text(">", RALLY_X + 16 + p.text_width(words[name], 2), y, 2, p.YELLOW if on else COL_OFF)


## Zwischenstand der normalen Rallye nach einer Etappe, am Ende das Ergebnis.
func _paint_standing(p: PixelCanvas) -> void:
	var n := Rally.legs.size()
	var done := Rally.finished()
	FlipBoard.case(p, Rect2i(74, 14, 332, 222))
	p.text("TOTALSCHADEN" if Rally.wrecked else ("RALLYE BEENDET" if done else "ZWISCHENSTAND"), 84, 22, 2, p.RED if Rally.wrecked else p.YELLOW)
	if Rally.wrecked:
		p.text("RAUS IN ETAPPE %d" % (n + 1), 396, 26, 1, p.WHITE, false, 2)
	elif Rally.random:
		p.text("PLATZ %d VON %d" % [RandomRally.place(), Career.DRIVERS.size() + 1], 396, 26, 1, p.GREEN if RandomRally.place() == 1 else p.WHITE, false, 2)
	elif done and rally_place > 0:
		p.text("NEUE BESTZEIT!" if rally_place == 1 else "PLATZ %d" % rally_place, 396, 26, 1, p.GREEN, false, 2)
	elif not done:
		p.text("ETAPPE %d/%d" % [n, Rally.LEGS.size()], 396, 26, 1, p.GREY, false, 2)
	p.text("ETAPPE", 84, 44, 1, p.GREY)
	p.text("ZEIT", 236, 44, 1, p.GREY)
	p.text("PLATZ" if Rally.random else "ZUR BESTEN", 396, 44, 1, p.GREY, false, 2)
	for i in Rally.plan.size():
		var y := 55 + i * 18
		var has := i < n
		p.text(PixelCanvas.fit("%d  %s" % [i + 1, Rally.leg_title(i)], 1, 148), 84, y + 4, 1, p.WHITE if has else FlipBoard.COL_EMPTY)
		var ms: int = Rally.legs[i].ms if has else -1
		FlipBoard.tiles(p, 236, y, Leaderboard.format_ms(ms) if has else "        ", p.INK if i == n - 1 else p.WHITE, i == n - 1, _t, i, 0)
		if Rally.random:
			var at := RandomRally.leg_place(i) if has else 0
			FlipBoard.tiles(p, 336, y, str(at).lpad(6) if at > 0 else "      ", p.GREEN if at == 1 else p.WHITE, false, _t, i, 9)
			continue
		var ref := Rally.best_leg_ms(i)
		FlipBoard.tiles(p, 336, y, ResultPanel._format_gap(ms, ref) if has and ref >= 0 else "      ",
			_gap_color(p, ms - ref), false, _t, i, 9)
	p.box(84, 166, 312, 1, Color("4a4c55"))
	var pen := Rally.penalty_total()
	p.text("DAVON STRAFEN", 84, 175, 1, p.GREY)
	p.text("+%d S" % roundi(pen / 1000.0), 316, 175, 1, p.RED if pen > 0 else p.GREY, false, 2)
	p.text("GESAMT", 84, 194, 2, p.YELLOW)
	FlipBoard.tiles(p, 236, 194, Leaderboard.format_ms(Rally.total()), p.YELLOW, false, _t, 7, 0)
	if Rally.random and n > 0:   # Abstand zum Schnellsten, vorn der zum Zweiten
		var list := RandomRally.standing()
		var gap: int = Rally.total() - int(list[1 if list[0].me else 0].ms)
		FlipBoard.tiles(p, 336, 194, ResultPanel._format_gap(gap, 0), _gap_color(p, gap), false, _t, 7, 9)
	elif Rally.has_best():
		var gap := Rally.gap()
		FlipBoard.tiles(p, 336, 194, ResultPanel._format_gap(gap, 0), _gap_color(p, gap), false, _t, 7, 9)
	var worst := 0.0
	for part: String in Rally.PARTS:
		worst = maxf(worst, Rally.damage_of(part))
	if Rally.wrecked:
		p.text("DAS AUTO IST HIN. NÄCHSTES MAL MEHR GLÜCK.", 84, 218, 1, p.GREY)
	elif not done:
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
	p.text(Controls.ok() + ": ÜBERSPRINGEN", 464, 7, 1, p.GREY, false, 2)


func _paint_board(p: PixelCanvas) -> void:
	var answer: Dictionary = online.boards.get(board_stage, {}) if _online_view else {}
	var entries := _board_entries()
	var daily := Daily.is_daily(board_stage)
	var drift := Drift.is_track(board_stage)
	_paint_tabs(p)
	FlipBoard.case(p, Rect2i(74, 20, 332, 216))
	var title := "ONLINE" if _online_view else "LOKAL"
	p.text(title, 84, 28, 2, p.GREEN if _online_view else p.YELLOW)
	p.text("ALLE FAHRER" if _online_view else "NUR DIESER PC", 92 + PixelCanvas.text_width(title, 2), 35, 1, p.GREY)
	# Oben die Strecke (links/rechts), darunter Wetter oder Tag (hoch/runter)
	var part := Stages.split_run(board_stage)
	var what := Stages.title(part[0])
	var which := ""
	if board_stage.begins_with(Rally.RUN):
		what = "RALLYE HARDCORE" if board_stage == Rally.RUN_HARD else "RALLYE"
	elif daily:
		what = Stages.title(board_stage) if board_stage.begins_with(Daily.PREFIX) else "DAILY"
		which = Daily.date_text(board_stage)
	elif not drift and what != "RALLYE" and what != "RALLYE HARDCORE":
		which = Stages.weather_word(part[1])
	p.text("< " + what + " >", 396, 26, 1, p.WHITE, false, 2)
	if which != "":
		var more := daily or TimeTrial.weathers(part[0]).size() > 1
		p.text(which, 386 if more else 396, 37, 1, p.YELLOW, false, 2)
		for k in 3 if more else 0:   # Pfeile hoch und runter
			p.box(391 - k, 36 + k, 1 + 2 * k, 1, p.WHITE)
			p.box(391 - k, 44 - k, 1 + 2 * k, 1, p.WHITE)
	p.text("PL", 84, 50, 1, p.GREY)
	p.text("NAME", 110, 50, 1, p.GREY)
	p.text("PUNKTE" if drift else "ZEIT", 226, 50, 1, p.GREY)
	p.text("NOTE" if drift else "STRAFE", 312, 50, 1, p.GREY)
	p.text("HILFE", 397, 50, 1, p.GREY, false, 2)
	var lap := float(Drift.DriftTracks.data(board_stage).lap) if drift else 0.0
	for i in ROWS:
		var y := 62 + i * 17
		var has := i < entries.size()
		var e: Dictionary = entries[i] if has else {}
		var c := (p.YELLOW if i == 0 else p.WHITE) if has else FlipBoard.COL_EMPTY
		if e.get("me", false):
			c = p.GREEN
		var pen := int(e.get("penalty_ms", 0))
		var value := "        "
		var extra := ("+%.1f" % (pen / 1000.0) if pen > 0 else "").lpad(6)
		if has and drift:
			value = Drift.dots(int(e.get("points", 0))).lpad(8)
			extra = Drift.grade(int(e.get("points", 0)), lap)
		elif has:
			value = Leaderboard.format_ms(int(e.get("time_ms", -1)))
		FlipBoard.tiles(p, 84, y, "%2d" % (i + 1), c, false, _t, i, 0)
		FlipBoard.tiles(p, 110, y, str(e.get("name", "")).to_upper().left(11).rpad(11), c, false, _t, i, 2)
		FlipBoard.tiles(p, 226, y, value, c, false, _t, i, 8)
		FlipBoard.tiles(p, 312, y, extra if has or not drift else " ", p.RED, false, _t, i, 14)
		FlipBoard.tiles(p, 380, y, "H" if e.get("assisted", false) else " ", p.BLUE, false, _t, i, 20)
	if _online_view:
		var info := "LADE..."
		if answer.has("error"):
			info = Online.error_text(answer.error)
		elif answer.has("total"):
			info = ("NOCH KEIN LAUF VON DIR" if drift else "NOCH KEINE ZEIT VON DIR") if answer.place == null else "DU: PLATZ %d VON %d" % [answer.place, answer.total]
		p.box(306, 243, 160, 21, p.INK)
		p.text(info, 386, 250, 1, p.WHITE, false, 1)
	elif daily:
		p.box(306, 243, 160, 21, p.INK)
		p.text("1. VERSUCH " + Daily.first_text(board_stage), 386, 250, 1, p.WHITE, false, 1)
	for i in _items().size():
		_button(p, i)


## Kategorien über der Tafel, mit den Schultertasten oder der Maus zu wechseln
func _paint_tabs(p: PixelCanvas) -> void:
	var now := _board_tab()
	var w := 0
	for t: String in TABS:
		w += PixelCanvas.text_width(t, 1) + 10
	var x := 240 - w / 2
	p.box(x - 20, 3, w + 40, 13, p.INK)
	p.text(_tab_key(false), x - 11, 6, 1, p.GREY, false, 1)
	p.text(_tab_key(true), x + w + 10, 6, 1, p.GREY, false, 1)
	_tab_rects.clear()
	for i in TABS.size():
		var r := Rect2(x, 3, PixelCanvas.text_width(TABS[i], 1) + 10, 13)
		_tab_rects.append(r)
		if i == now:
			p.box(r.position.x, r.position.y, r.size.x, r.size.y, p.YELLOW)
		p.text(TABS[i], x + 5, 6, 1, p.INK if i == now else p.WHITE)
		x += int(r.size.x)
