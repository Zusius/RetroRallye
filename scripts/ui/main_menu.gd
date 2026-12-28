extends CanvasLayer
## Hauptmenue und Pause: schwarze Flaeche mit Rallye-Streifen, rechts die
## Spielszene. Zeichnet und bedient nur; Ablauf und Kamera steuert main.gd
## ueber die Signale. Bedienung: ui_* (Tasten, Steuerkreuz, Stick) und Maus.

signal start_requested
signal resume_requested
signal restart_requested
signal menu_requested
signal quit_requested
signal volume_changed(key: String)

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const FlipBoard := preload("res://scripts/ui/flip_board.gd")
const Settings := preload("res://scripts/core/settings.gd")

enum Page { MAIN, PAUSE, OPTIONS, BOARD }

const ITEMS := {
	Page.MAIN: ["ZEITJAGD", "RALLYE", "BESTENLISTE", "OPTIONEN", "BEENDEN"],
	Page.PAUSE: ["WEITER", "NEUSTART", "OPTIONEN", "HAUPTMENÜ"],
	Page.OPTIONS: ["GESAMT", "MOTOR UND TURBO", "UMGEBUNG", "BEIFAHRER", "ZURÜCK"],
	Page.BOARD: ["ZURÜCK"],
}
const VOLUME_KEYS := ["master", "engine", "world", "codriver"]
const LOCKED := ["RALLYE"]
const COL_LOCKED := Color("767b87")
const SLANT := 0.45
const SLIDE_TIME := 0.25
const ROWS := 10
const SLIDER_X := 16
const SLIDER_STEP := 11

var settings: Settings
## Liefert die Eintraege der Bestenliste (sortiert) und den Streckennamen.
var entries: Array = []
var stage_name := ""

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
	_go(home)
	visible = true


func close() -> void:
	visible = false


func _go(p: Page, item := 0) -> void:
	page = p
	sel = item
	_t = 0.0
	_layout()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_open_t += delta
	if _wait_release:
		_wait_release = Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("pause")
		return
	if Input.is_action_just_pressed("ui_down"):
		_move(1)
	elif Input.is_action_just_pressed("ui_up"):
		_move(-1)
	elif Input.is_action_just_pressed("ui_accept"):
		_activate()
	elif Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		_back()
	_slide_input(delta)


func _slide_input(delta: float) -> void:
	if not visible or page != Page.OPTIONS or sel >= VOLUME_KEYS.size():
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
	_set_volume(sel, int(settings.levels[VOLUME_KEYS[sel]]) + dir)


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse:
		return
	var m := (event as InputEventMouse).position * Vector2(PixelCanvas.GRID) / get_viewport().get_visible_rect().size
	var hit := -1
	for i in _rects.size():
		if _rects[i].has_point(m) and not _locked(i):
			hit = i
	if hit < 0:
		return
	if event is InputEventMouseMotion:
		sel = hit
		if page == Page.OPTIONS and hit < VOLUME_KEYS.size() and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_volume_at(hit, m.x)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		sel = hit
		if page == Page.OPTIONS and hit < VOLUME_KEYS.size():
			_volume_at(hit, m.x)
		else:
			_activate()


func _locked(i: int) -> bool:
	return ITEMS[page][i] in LOCKED


func _move(dir: int) -> void:
	var n: int = ITEMS[page].size()
	sel = posmod(sel + dir, n)
	while _locked(sel):
		sel = posmod(sel + dir, n)


func _back() -> void:
	match page:
		Page.OPTIONS:
			settings.save()
			_go(_home, ITEMS[_home].find("OPTIONEN"))
		Page.BOARD:
			_go(_home, ITEMS[_home].find("BESTENLISTE"))
		Page.PAUSE:
			resume_requested.emit()


func _activate() -> void:
	match ITEMS[page][sel]:
		"ZEITJAGD": start_requested.emit()
		"BESTENLISTE": _go(Page.BOARD)
		"OPTIONEN": _go(Page.OPTIONS)
		"BEENDEN": quit_requested.emit()
		"WEITER": resume_requested.emit()
		"NEUSTART": restart_requested.emit()
		"HAUPTMENÜ": menu_requested.emit()
		"ZURÜCK": _back()


func _volume_at(i: int, x: float) -> void:
	_set_volume(i, ceili((x - SLIDER_X) / SLIDER_STEP))


func _set_volume(i: int, level: int) -> void:
	var key: String = VOLUME_KEYS[i]
	level = clampi(level, 0, Settings.MAX_LEVEL)
	if level == int(settings.levels[key]):
		return
	settings.set_level(key, level)
	volume_changed.emit(key)


func _layout() -> void:
	_rects.clear()
	for i in ITEMS[page].size():
		match page:
			Page.OPTIONS:
				_rects.append(Rect2(0, 72 + i * 36, 150, 30) if i < 4 else Rect2(0, 226, 128, 21))
			Page.BOARD:
				_rects.append(Rect2(180, 243, 120, 21))
			_:
				_rects.append(Rect2(0, 148 + i * 20, 128, 20))


# --- Zeichnen (480x270) ------------------------------------------------------

func _paint(p: PixelCanvas) -> void:
	if page == Page.BOARD:
		_paint_board(p)
		return
	var k := 1.0 - clampf(_open_t / SLIDE_TIME, 0.0, 1.0)
	p.g.draw_set_transform(Vector2(roundf(-340.0 * k * k), 0))
	_band(p, -260, 274, p.INK)
	_band(p, 274, 300, p.RED)
	_band(p, 300, 312, p.YELLOW)
	_band(p, 312, 317, p.WHITE)
	_band(p, 317, 320, p.INK)
	if page == Page.OPTIONS:
		_paint_options(p)
	else:
		p.text("GROUP", 16, 16, 6, p.WHITE)
		p.text("P", 16, 66, 10, p.RED)
		if page == Page.PAUSE:
			p.text("PAUSE", 78, 72, 2, p.YELLOW)
		else:
			for i in 3:
				p.text(["RALLYE", "GEGEN", "DIE ZEIT"][i], 78, 72 + i * 12, 1, p.GREY)
		for i in ITEMS[page].size():
			_item(p, i, 152 + i * 20)
	var pad := not Input.get_connected_joypads().is_empty()
	var hint := "X: OK" if pad else "ENTER: OK"
	if page != Page.MAIN:
		hint += "   O: " if pad else "   ESC: "
		hint += "WEITER" if page == Page.PAUSE else "ZURÜCK"
	p.text(hint, 16, 257, 1, p.GREY)
	p.g.draw_set_transform(Vector2.ZERO)


func _band(p: PixelCanvas, x0: float, x1: float, c: Color) -> void:
	var d := PixelCanvas.GRID.y * SLANT
	p.g.draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0),
		Vector2(x1 - d, PixelCanvas.GRID.y), Vector2(x0 - d, PixelCanvas.GRID.y)]), c)


func _item(p: PixelCanvas, i: int, y: int) -> void:
	var on := i == sel
	if on:
		p.box(0, y - 4, 128, 21, p.YELLOW)
	p.text(ITEMS[page][i], 16, y, 2, p.INK if on else (COL_LOCKED if _locked(i) else p.WHITE))
	if _locked(i):
		p.text("BALD", 94, y + 4, 1, COL_LOCKED)


func _paint_options(p: PixelCanvas) -> void:
	p.text("OPTIONEN", 16, 16, 3, p.WHITE)
	p.text("LAUTSTÄRKE", 16, 48, 1, p.GREY)
	for i in VOLUME_KEYS.size():
		var y := 74 + i * 36
		var on := i == sel
		var level: int = settings.levels[VOLUME_KEYS[i]]
		if on:
			p.box(0, y - 1, 8, 25, p.YELLOW)
		p.text(ITEMS[page][i], SLIDER_X, y, 1, p.YELLOW if on else p.WHITE)
		p.text(str(level) if level > 0 else "AUS", SLIDER_X + SLIDER_STEP * 10, y, 1, p.YELLOW if on else p.GREY, false, 2)
		for n in Settings.MAX_LEVEL:
			var c := Color("34353d")
			if n < level:
				c = p.RED if n >= 8 else (p.YELLOW if on else p.WHITE)
			p.box(SLIDER_X + n * SLIDER_STEP, y + 11, SLIDER_STEP - 2, 12, c)
	_item(p, 4, 230)


func _paint_board(p: PixelCanvas) -> void:
	FlipBoard.case(p, Rect2i(74, 20, 332, 216))
	p.text("BESTENLISTE", 84, 28, 2, p.YELLOW)
	p.text(stage_name, 396, 32, 1, p.GREY, false, 2)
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
		var pen := int(e.get("penalty_ms", 0))
		FlipBoard.tiles(p, 84, y, "%2d" % (i + 1), c, false, _t, i, 0)
		FlipBoard.tiles(p, 110, y, str(e.get("name", "")).to_upper().left(11).rpad(11), c, false, _t, i, 2)
		FlipBoard.tiles(p, 226, y, Leaderboard.format_ms(int(e.get("time_ms", -1))) if has else "        ", c, false, _t, i, 8)
		FlipBoard.tiles(p, 312, y, ("+%.1f" % (pen / 1000.0) if pen > 0 else "").lpad(6), p.RED, false, _t, i, 14)
		FlipBoard.tiles(p, 380, y, "H" if e.get("assisted", false) else " ", p.BLUE, false, _t, i, 20)
	p.box(180, 243, 120, 21, p.INK)
	p.box(182, 245, 116, 17, p.YELLOW)
	p.text("ZURÜCK", 240, 247, 2, p.INK, false, 1)
