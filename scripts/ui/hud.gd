extends Control
## HUD fuer Group P: Rundinstrumente und frei schwebende Beifahrer-Symbole.
##
## Gezeichnet wird im 480x270-Raster (pixel_canvas.gd), angezeigt auf 960x540.
## Bildschirmaufteilung (960x540):
##   oben links   Etappenzeit, darunter Live-Abstand zum Ghost bzw. Bestzeit, Strafe, Gegner mit Abstand
##   oben mittig  y 10-126   Beifahrer-Symbole, in der freien Fahrt der Pfeil zum Wegpunkt
##   y 148-202               "ZIEL!" bzw. "NEUSTART"-Balken
##   Mitte        y 204-492  Klapptafel mit Bestenliste            (frei lassen)
##   y 502-520               Tastenhinweis im Ziel
##   rechter Rand Streckenlinie S-Z mit Auto und Ghost
##   unten rechts Drehzahlmesser (Gang, Tempo) und Ladedruck; vom Fahrersitz aus stecken sie im Auto
##   unten links  Schaden, nur wenn etwas beschaedigt ist
##   unten mittig y 460-506  Playlist und Lied, kurz nach jedem Wechsel
##   links ab y 116 Debug (F3)
## Farben: Weiss/Gelb = normal, Rot = Gefahr, Blau = Turbo und Ghost.
## Pflichtfelder am Auto: speed_kmh, current_surface. Optional (defensiv
## gelesen): rpm, gear, boost, is_drifting, slip_angle_deg, max_rpm/redline_rpm,
## damage {steering, engine, suspension, body} 0..1.

const Rally := preload("res://scripts/core/rally.gd")
const Stages := preload("res://scripts/track/stages.gd")
const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const Controls := preload("res://scripts/core/controls.gd")
const Pace := preload("res://scripts/core/pace.gd")
const Dials := preload("res://scripts/ui/dials.gd")
const Notes := preload("res://scripts/codriver/notes_display.gd")
const Music := preload("res://scripts/audio/music.gd")
const DriftHud := preload("res://scripts/ui/drift_hud.gd")

const COL_CYAN := Color("4cc9ff")
const COL_WHITE := Color("f4f4f4")
const COL_INK := Color("0d0c10")
const COL_PANEL := Color(0.05, 0.05, 0.07, 0.85)

const DEFAULT_MAX_RPM := 8000.0
const RPM_POS := Vector2(421, 210)
const RPM_FULL := 8000.0       ## Skalenende (Zahl 8)
const COMPASS_STEPS := 48      ## in so vielen Stufen dreht sich der Pfeil der freien Fahrt
const BOOST_POS := Vector2(349, 236)
const BOOST_FULL := 0.8        ## Zeigerstellung bei vollem Ladedruck (Beginn des roten Felds)
const TAG_RANGE := 160.0       ## so weit weg steht noch ein Pfeil über dem Ghost (m) ...
const TAG_RANGE_FOG := 50.0    ## ... bei Nebel und Sturm, sonst verrät er die Strecke
const DAMAGE_KEYS := ["steering", "engine", "suspension", "body"]
const DAMAGE_MIN := 0.02       ## darunter bleibt die Schadensanzeige weg

## Debug-Panel beim Start sichtbar (F3 schaltet um).
@export var debug_visible: bool = false

@onready var timer: StageTimer = get_node_or_null("StageTimer") as StageTimer

var _font: Font
var _car: Node3D
var _cam: Node
var _main: Node
var _track: Node
var _ghosts: Node
var _audio: Node
var _music: Music
var _debug_panel: PanelContainer
var _debug_label: Label

var _t := 0.0
var _drift: Node               ## Punktezähler, nur im Drift-Modus
var _drift_hud := DriftHud.new()
var _finish_t := 0.0
var _penalty_flash_t := 0.0
var _penalty_text := ""
var _ref_best := -1            ## Bestzeit vor diesem Lauf (Ticks)
var _live_delta := 0.0
var _has_live_delta := false
var _car_frac := 0.0
var _ghost_frac := -1.0
var _rival_fracs := []         ## [Anteil der Strecke, Farbe] je Gegner
var _tags: Array = []          ## Gegner, die gerade mitfahren, siehe _update_rivals()
var _named := ""               ## wessen Name über dem Auto steht
var _time_bottom := 40         ## untere Kante der Zeiten links oben
var _boost_shown := 0.0
var _symbols := {}             ## fertige Bilder für _symbol()
var _pace := PackedFloat32Array()   ## Karriere: Zeitverlauf der Etappe, siehe pace.gd
var _split := 0                ## zuletzt gefahrener Kilometer
var _split_gap := 0            ## Abstand zum Rivalen dort (Ticks)
var _split_t := 0.0            ## so lange steht er noch da
var _damage := {}
var _damage_prev := {}
var _damage_flash := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = _make_font()
	if timer == null:
		timer = StageTimer.new()
		timer.name = "StageTimer"
		add_child(timer)
	var fine := PixelCanvas.new()   # Drei Viertel der üblichen Schriftgröße
	fine.name = "Rivals"
	fine.grid = Vector2i(640, 360)
	fine.edge = PixelCanvas.THIN
	fine.painter = _paint_rivals
	add_child(fine)
	var canvas := PixelCanvas.new()
	canvas.name = "Pixels"
	canvas.painter = _paint
	add_child(canvas)
	_build_debug()
	timer.state_changed.connect(_on_timer_state_changed)
	timer.penalty_added.connect(_on_penalty_added)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		_debug_panel.visible = not _debug_panel.visible


func _process(delta: float) -> void:
	_t += delta
	_car = _lookup(_car, "player_car") as Node3D
	_cam = _lookup(_cam, "chase_camera")
	_main = _lookup(_main, "game_main")
	_track = _lookup(_track, "track")
	_ghosts = _lookup(_ghosts, "ghost_system")
	_audio = _lookup(_audio, "car_audio")
	_drift = _lookup(_drift, "drift_score")
	_music = Music.of(get_tree())
	_penalty_flash_t = maxf(0.0, _penalty_flash_t - delta)
	if timer.state == StageTimer.State.FINISHED:
		_finish_t += delta
	else:
		_ref_best = _best_ticks()
	_update_progress()
	_update_split(delta)
	_update_boost(delta)
	_update_damage(delta)
	if _debug_panel.visible:
		_update_debug()


func _lookup(n: Variant, group: String) -> Node:
	return n if is_instance_valid(n) else get_tree().get_first_node_in_group(group)


# --- Werte -------------------------------------------------------------------

func _best_ticks() -> int:
	var b := timer.best_ticks
	if is_instance_valid(_ghosts) and _ghosts.has_method("best_ticks"):
		var saved := int(_ghosts.call("best_ticks"))
		if saved >= 0 and (b < 0 or saved < b):
			b = saved
	return b


func _update_progress() -> void:
	_has_live_delta = false
	_ghost_frac = -1.0
	_rival_fracs.clear()
	_tags = []
	if not is_instance_valid(_track) or not is_instance_valid(_car) or not _track.has_method("project_distance"):
		return
	var a := float(_track.get("start_dist"))
	var b := float(_track.get("finish_dist"))
	if b <= a:
		return
	var d := float(_track.call("project_distance", _car.global_position))
	_car_frac = clampf((d - a) / (b - a), 0.0, 1.0)
	if not is_instance_valid(_ghosts):
		return
	var gn: Node3D = _ghosts.call("get_ghost_node")
	if bool(_ghosts.call("own_visible")) and is_instance_valid(gn):
		_ghost_frac = clampf((float(_track.call("project_distance", gn.global_position)) - a) / (b - a), 0.0, 1.0)
	_update_rivals(d, a, b)
	if timer.state == StageTimer.State.RUNNING:
		var gt := float(_ghosts.call("ghost_ticks_at", d))
		if gt >= 0.0:
			_has_live_delta = true
			_live_delta = timer.total_ticks() - gt


## Abstand zu jedem Gegner an dieser Stelle der Strecke; der vorderste steht oben.
func _update_rivals(d: float, a: float, b: float) -> void:
	if timer.state == StageTimer.State.FINISHED:
		return   # Platz für die Bestenliste
	for r: Dictionary in _ghosts.call("name_tags"):
		var at := float(_track.call("project_distance", r.car.global_position))
		_rival_fracs.append([clampf((at - a) / (b - a), 0.0, 1.0), r.color])
		var t := {"name": r.name, "color": r.color, "car": r.car, "at": at, "ahead": at > d}
		var ticks: float = r.run.ticks_at(d)
		if timer.state == StageTimer.State.RUNNING and ticks >= 0.0:
			t["gap"] = (timer.total_ticks() - ticks) / Engine.physics_ticks_per_second
		_tags.append(t)
	_tags.sort_custom(func(m: Dictionary, n: Dictionary) -> bool:
		return m.gap > n.gap if m.has("gap") and n.has("gap") else m.at > n.at)


## Karriere: jeden Kilometer der Abstand zum Rivalen
func _update_split(delta: float) -> void:
	_split_t = maxf(0.0, _split_t - delta)
	if not Rally.career or not Rally.driving or not is_instance_valid(_track) or not is_instance_valid(_car):
		return
	if timer.state != StageTimer.State.RUNNING:
		if timer.state == StageTimer.State.READY:
			_split = 0
			_split_t = 0.0
		return
	if _pace.is_empty():
		_pace = Pace.profile(_track)
	var next := (_split + 1) * 1000.0
	if next > float(_track.finish_dist) - 300.0 or float(_track.call("project_distance", _car.global_position)) < next:
		return
	_split += 1
	if _ref_best >= 0:
		_split_gap = timer.total_ticks() - roundi(_ref_best * Pace.share(_pace, next))
		_split_t = 5.0


func _update_boost(delta: float) -> void:
	var boost := float(_car.get("boost")) if is_instance_valid(_car) and "boost" in _car else 0.0
	var speed := 14.0 if boost > _boost_shown else 6.0
	_boost_shown = lerpf(_boost_shown, clampf(boost, 0.0, 1.0), 1.0 - exp(-speed * delta))


## Zittern im Takt des hoerbaren Turbo-Flatterns.
func _flutter() -> float:
	if is_instance_valid(_audio) and "engine" in _audio:
		return float(_audio.get("engine").call("flutter"))
	return 0.0


func _update_damage(delta: float) -> void:
	_damage = {}
	if is_instance_valid(_car) and "damage" in _car and _car.get("damage") is Dictionary:
		_damage = _car.get("damage")
	for k: String in DAMAGE_KEYS:
		var v := float(_damage.get(k, 0.0))
		_damage_flash[k] = 0.6 if v > float(_damage_prev.get(k, v)) + 0.005 \
				else maxf(0.0, float(_damage_flash.get(k, 0.0)) - delta)
		_damage_prev[k] = v


func _on_timer_state_changed(_s: int) -> void:
	_finish_t = 0.0


func _on_penalty_added(seconds: float, _total: float) -> void:
	_penalty_text = "+%s S" % _fmt_sec(seconds)
	_penalty_flash_t = 1.8


# --- Zeichnen (480x270-Raster) -----------------------------------------------

func _paint(p: PixelCanvas) -> void:
	if is_instance_valid(_drift) and is_instance_valid(_track) and is_instance_valid(_car):
		_drift_hud.paint(p, _drift, _track, _car, timer)
		_paint_boost(p)
		_paint_rpm(p)
		_paint_music(p)
		_paint_center(p)
		return
	var park: Node3D = _track.get("service_park") if is_instance_valid(_track) else null
	if park and Rally.driving and timer.state == StageTimer.State.FINISHED:
		_paint_service_way(p)
	_paint_time(p)
	_paint_progress(p)
	if timer.state != StageTimer.State.FINISHED:   # Platz fuer die Bestenliste
		_paint_boost(p)
	_paint_rpm(p)
	_paint_damage(p)
	if timer.state != StageTimer.State.FINISHED and is_instance_valid(_main) and _main.checkpoints and _main.checkpoints.is_open():
		_paint_compass(p)
	_paint_music(p)
	_paint_center(p)


## Freie Fahrt: Pfeil und Nummer des nächsten Wegpunkts, im Stil der Beifahrer-Symbole. Der Pfeil zeigt aus Sicht
## der Kamera hin, die Farbe, wie weit man danebenliegt (Grün = genau drauf, Rot = falsche Richtung).
func _paint_compass(p: PixelCanvas) -> void:
	if not is_instance_valid(_car):
		return
	var points: Node = _main.checkpoints
	var to: Vector3 = _track.to_global(points.goal()) - _car.global_position
	var ahead := -_car.global_basis.z
	var cam := _car.get_viewport().get_camera_3d()
	if cam:
		ahead = -cam.global_basis.z
	var turn := wrapf(atan2(to.x, -to.z) - atan2(ahead.x, -ahead.z), -PI, PI)
	var c: Color = Notes.SEV_COLORS[6 - mini(roundi(absf(turn) / PI * 7.0), 5)]
	if points.got_t > 0.0 and fmod(points.got_t, 0.3) > 0.12:
		c = p.WHITE
	var step := posmod(roundi(turn / TAU * COMPASS_STEPS), COMPASS_STEPS)
	_symbol(p, "pfeil%d" % step, func() -> Array[Vector2i]: return _needle_cells(TAU * step / COMPASS_STEPS), Vector2i(222, 28), 1, c)
	if points.next >= _track.gates.size():
		_symbol(p, "flagge", Notes.flag_cells, Vector2i(266, 28), 3, c)
	else:
		var digit := str(points.next + 1)
		for i in digit.length():
			_symbol(p, digit[i], Notes.glyph_cells.bind(digit[i]), Vector2i(263 + i * 30, 28), 5, c)
	var m := Vector2(to.x, to.z).length()
	p.text("%d M" % (roundi(m / 10.0) * 10 if m > 100.0 else roundi(m)), 240, 55, 2, p.WHITE, true, 1)


## Gerader Pfeil als Pixelmenge, um die Mitte gedreht: gleiche Strichstärke wie bei den Beifahrer-Symbolen
func _needle_cells(turn: float) -> Array[Vector2i]:
	var arr: Array[Vector2i] = []
	for y in range(-21, 22):
		for x in range(-21, 22):
			var q := Vector2(x, y).rotated(-turn)
			if (absf(q.x) <= 4.0 and q.y > -6.0 and q.y <= 19.0) or (q.y <= -4.0 and absf(q.x) <= (q.y + 20.0) * 0.8):
				arr.append(Vector2i(x, y))
	return arr


func _symbol(p: PixelCanvas, key: String, cells: Callable, center: Vector2i, s: int, c: Color) -> void:
	if not _symbols.has(key):
		_symbols[key] = Notes.build_symbol(cells.call(), s)
	var pos := Vector2(center - Vector2i(_symbols[key][0].get_size()) / 2)
	p.g.draw_texture(_symbols[key][0], pos)
	p.g.draw_texture(_symbols[key][1], pos, c)


## Was gerade läuft, nach jedem Wechsel ein paar Sekunden lang
func _paint_music(p: PixelCanvas) -> void:
	if _music == null or _music.settings == null or _music.notice_t <= 0.0 or _inside():   # im Auto zeigt es das Radio
		return
	var list: String = _music.settings.music.drive
	if list == "":
		p.text("MUSIK AUS", 180, 238, 2, p.GREY, true, 1)
		return
	var words: String = _music.title("drive")
	if list == Music.AUX and _music.link.artist != "" and _music.sounds("drive"):   # Interpret zu AUX, Titel groß darunter
		p.text(PixelCanvas.fit("AUX: " + PixelCanvas.plain(_music.link.artist), 1, 276), 180, 227, 1, Music.LISTS[list].color, true, 1, true)
		words = PixelCanvas.plain(_music.link.title)
	else:
		p.text(Music.LISTS[list].name, 180, 227, 1, Music.LISTS[list].color, true, 1)
	p.text(PixelCanvas.fit(words, 2, 276), 180, 240, 2, p.WHITE, true, 1, true)


## Hinter dem Ziel weiter ins Teamzelt: wohin und wie weit noch
func _paint_service_way(p: PixelCanvas) -> void:
	var m := 0.0
	if is_instance_valid(_car):
		m = float(_track.get("def").service_at) - float(_track.call("project_distance", _car.global_position))
	p.text("SERVICE", 240, 12, 3, p.YELLOW, true, 1)
	if m > 12.0:
		p.text("%d M" % (ceili(m / 10.0) * 10), 240, 38, 2, p.WHITE, true, 1)
	elif m > -4.0:
		p.text("IN DER BOX ANHALTEN", 240, 38, 2, p.WHITE, true, 1)
	else:
		p.text("ZU WEIT!", 240, 38, 2, p.RED, true, 1)
		p.text("ZURÜCKSETZEN BRINGT DICH VOR DIE BOX", 240, 56, 1, p.WHITE, true, 1)


## Gegner: Pfeil über jedem Ghost, nur der nächste vor mir trägt seinen Namen. Links alle mit Abstand.
func _paint_rivals(p: PixelCanvas) -> void:
	if _tags.is_empty():
		_named = ""
		return
	var cam: Camera3D = _tags[0].car.get_viewport().get_camera_3d() if is_instance_valid(_tags[0].car) else null
	if cam:
		_paint_arrows(p, cam)
	var y := roundi(_time_bottom * p.grid.y / float(PixelCanvas.GRID.y)) + 4
	for t: Dictionary in _tags:   # vorne liegende zuerst, siehe _update_rivals
		p.box(12, y - 1, 9, 9, p.INK)
		p.box(13, y, 7, 7, t.color)
		p.text(t.name, 25, y, 1, p.WHITE, true)
		if t.has("gap"):
			p.text(_fmt_gap(t.gap), 116, y, 1, p.GREEN if t.gap <= 0.0 else p.RED, true, 2)
		y += 12


func _paint_arrows(p: PixelCanvas, cam: Camera3D) -> void:
	var scale_to := Vector2(p.grid) / Vector2(cam.get_viewport().get_visible_rect().size)
	var reach := TAG_RANGE_FOG if Stages.condition in ["nebel", "sturm"] else TAG_RANGE
	var seen: Array[Dictionary] = []
	for t: Dictionary in _tags:
		if not is_instance_valid(t.car):
			continue
		var at: Vector3 = t.car.get_global_transform_interpolated().origin + Vector3.UP * 1.3
		var away := cam.global_position.distance_to(at)
		if away > reach or away < 8.5 or cam.is_position_behind(at):
			continue
		var pos := (cam.unproject_position(at) * scale_to).round()
		if pos.y > 92 and pos.x > 4 and pos.x < 616:   # oben stehen die Ansagen, rechts die Streckenlinie
			# Wer den Namen hat, behält ihn, bis ein anderer deutlich näher ist: sonst flackert es
			seen.append({"tag": t, "pos": pos, "away": away - (1.5 if t.name == _named else 0.0), "real": away})
	seen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.real > b.real)
	var next := {}
	for s in seen:
		_arrow(p, s.pos, s.tag.color)
		if s.tag.ahead and (next.is_empty() or s.away < next.away):
			next = s
	_named = next.tag.name if not next.is_empty() else ""
	if _named != "":
		_arrow(p, next.pos, next.tag.color)   # obenauf, damit Name und Pfeil zusammenpassen
		p.text(_named, int(next.pos.x), int(next.pos.y) - 14, 1, next.tag.color, true, 1)


func _arrow(p: PixelCanvas, tip: Vector2, c: Color) -> void:
	p.box(tip.x - 5, tip.y - 5, 11, 2, p.INK)
	for d in 5:
		p.box(tip.x - 5 + d, tip.y - 4 + d, 11 - d * 2, 2, p.INK)
	for d in 4:
		p.box(tip.x - 3 + d, tip.y - 4 + d, 7 - d * 2, 1, c)


## Abstand auf Zehntel, ab einer Minute nur noch grob
func _fmt_gap(sec: float) -> String:
	return "%s%.1f" % ["-" if sec <= 0.0 else "+", absf(sec)] if absf(sec) < 60.0 else ("-1 MIN" if sec < 0.0 else "+1 MIN")


func _paint_time(p: PixelCanvas) -> void:
	var c := p.WHITE
	if timer.state == StageTimer.State.READY:
		c = p.GREY
	elif timer.state == StageTimer.State.FINISHED:
		c = p.YELLOW
	p.text(StageTimer.format_ticks(timer.total_ticks()), 9, 9, 2, c, true)
	var y := 28
	if timer.state == StageTimer.State.RUNNING and _has_live_delta:
		p.text(_fmt_delta(_live_delta), 9, y, 2, p.GREEN if _live_delta <= 0.0 else p.RED, true)
		y += 19
	elif timer.state == StageTimer.State.FINISHED and _ref_best >= 0:
		# wie die Bestenliste auf Hundertstel abschneiden, damit beide gleich sind
		var rate := Engine.physics_ticks_per_second
		var d := (timer.total_ticks() * 100 / rate - _ref_best * 100 / rate) * rate / 100.0
		p.text(_fmt_delta(d), 9, y, 2, p.GREEN if d <= 0 else p.RED, true)
		y += 19
	else:
		p.text(("KRANZ " if Rally.career and Rally.driving else "BEST ") + StageTimer.format_ticks(_best_ticks()), 9, y, 1, p.WHITE, true)
		y += 12
	if _penalty_flash_t > 0.0:
		if fmod(_penalty_flash_t, 0.3) > 0.12:
			p.text(_penalty_text, 9, y, 2, p.RED, true)
	elif timer.penalty_ticks > 0:
		p.text("STRAFE %s S" % _fmt_sec(timer.penalty_seconds()), 9, y, 1, p.RED, true)
	_time_bottom = y + (19 if timer.penalty_ticks > 0 else 0)
	if is_instance_valid(_track) and int(_track.get("laps")) > 1:
		p.text("RUNDE %d/%d" % [_track.lap_at(_track._lap_hint), _track.laps], 9, _time_bottom + 2, 2, p.YELLOW, true)
		_time_bottom += 18


func _paint_progress(p: PixelCanvas) -> void:
	const X := 468
	const Y0 := 20
	const H := 120
	p.box(X - 2, Y0 - 1, 5, H + 2, p.INK)
	p.box(X, Y0, 1, H, p.WHITE)
	p.text("Z", X - 2, Y0 - 14, 1, p.WHITE, true)
	p.text("S", X - 2, Y0 + H + 7, 1, p.WHITE, true)
	for r: Array in _rival_fracs:
		_diamond(p, X, Y0 + roundi(H * (1.0 - r[0])), 3, p.INK)
		_diamond(p, X, Y0 + roundi(H * (1.0 - r[0])), 2, r[1])
	if _ghost_frac >= 0.0:
		_diamond(p, X, Y0 + roundi(H * (1.0 - _ghost_frac)), 4, p.INK)
		_diamond(p, X, Y0 + roundi(H * (1.0 - _ghost_frac)), 3, p.BLUE)
	if Rally.career and Rally.driving and is_instance_valid(_track):
		for k in int((float(_track.finish_dist) - 300.0) / 1000.0):
			p.box(X - 2, Y0 + roundi(H * (1.0 - (k + 1) * 1000.0 / float(_track.finish_dist))), 5, 1, p.WHITE)
		if _split_t > 0.0:
			var at := Y0 + roundi(H * (1.0 - _split * 1000.0 / float(_track.finish_dist)))
			p.box(X - 72, at - 11, 62, 22, p.INK)
			p.text("KRANZ", X - 41, at - 8, 1, p.WHITE, false, 1)
			p.text(_fmt_delta(_split_gap), X - 41, at + 2, 1, p.GREEN if _split_gap <= 0 else p.RED, false, 1)
			p.line(Vector2(X - 10, at), Vector2(X - 2, at), 1, p.WHITE)
	var y := Y0 + roundi(H * (1.0 - _car_frac))
	p.box(X - 4, y - 3, 9, 7, p.INK)
	p.box(X - 3, y - 4, 7, 9, p.INK)
	p.box(X - 3, y - 2, 7, 5, p.YELLOW)
	p.box(X - 2, y - 3, 5, 7, p.YELLOW)


func _diamond(p: PixelCanvas, x: int, y: int, r: int, c: Color) -> void:
	for d in range(-r, r + 1):
		var w := r - absi(d)
		p.box(x - w, y + d, w * 2 + 1, 1, c)


## In der Karriere wählbar, sonst der schwarze Serientacho
func _dial_kind() -> String:
	var kit: Dictionary = _car.kit if is_instance_valid(_car) and "kit" in _car else {}
	return kit.get("look", {}).get("dial", "schwarz")


func _paint_rpm(p: PixelCanvas) -> void:
	if not is_instance_valid(_car) or _inside():
		return
	var rpm := float(_car.get("rpm")) if "rpm" in _car else 0.0
	var max_rpm := _max_rpm()
	var gear := int(_car.get("gear")) if "gear" in _car else 0
	var kmh := absf(float(_car.get("speed_kmh"))) if "speed_kmh" in _car else 0.0
	Dials.rpm(p, RPM_POS, _dial_kind(), rpm / RPM_FULL, (max_rpm - 500.0) / RPM_FULL,
		"R" if gear < 0 else ("N" if gear == 0 else str(gear)), roundi(kmh), rpm >= max_rpm - 450.0 and fmod(_t, 0.12) < 0.06)


## Vom Fahrersitz aus stecken die Uhren im Armaturenbrett
func _inside() -> bool:
	return is_instance_valid(_car) and _car.has_method("in_cockpit") and _car.in_cockpit()


func _paint_boost(p: PixelCanvas) -> void:
	if _inside():
		return
	Dials.boost(p, BOOST_POS, _dial_kind(), clampf(_boost_shown * BOOST_FULL + _flutter() * 0.3, 0.0, 1.0), BOOST_FULL)


## Auto von oben, Front oben: Umriss = Karosserie, Balken vorne = Lenkung,
## Block = Motor, Raeder = Federung. Nur sichtbar, wenn etwas kaputt ist.
func _paint_damage(p: PixelCanvas) -> void:
	var worst := 0.0
	for k: String in DAMAGE_KEYS:
		worst = maxf(worst, float(_damage.get(k, 0.0)))
	if worst < DAMAGE_MIN:
		return
	const X := 12
	var y := 128 if _inside() else 208   # im Auto über dem Armaturenbrett, sonst läge es auf den Schaltern
	var body := _damage_color(p, "body")
	var wheel := _damage_color(p, "suspension")
	p.box(X + 5, y, 20, 52, p.INK)
	for w: Vector2i in [Vector2i(0, 6), Vector2i(24, 6), Vector2i(0, 35), Vector2i(24, 35)]:
		p.box(X + w.x - 1, y + w.y - 1, 7, 13, p.INK)
		p.box(X + w.x, y + w.y, 5, 11, wheel)
	p.box(X + 7, y + 2, 16, 48, body)
	p.box(X + 9, y + 4, 12, 44, p.INK)
	p.box(X + 5, y + 10, 20, 3, _damage_color(p, "steering"))
	p.box(X + 10, y + 15, 10, 9, _damage_color(p, "engine"))
	p.box(X + 10, y + 27, 10, 5, p.GREY)
	p.box(X + 10, y + 42, 10, 4, p.GREY)


func _damage_color(p: PixelCanvas, key: String) -> Color:
	var v := clampf(float(_damage.get(key, 0.0)), 0.0, 1.0)
	if float(_damage_flash.get(key, 0.0)) > 0.0 and fmod(_t, 0.16) < 0.08:
		return Color.WHITE
	if v < DAMAGE_MIN:
		return p.GREY
	return p.YELLOW.lerp(p.ORANGE, v / 0.4) if v < 0.4 else p.ORANGE.lerp(p.RED, minf((v - 0.4) / 0.3, 1.0))


func _paint_center(p: PixelCanvas) -> void:
	var hold := 0.0
	if is_instance_valid(_main) and "restart_hold_progress" in _main:
		hold = float(_main.get("restart_hold_progress"))
	# Kurz-Druck nicht aufblitzen lassen: erst ab einem Fuenftel anzeigen.
	if hold > 0.2:
		p.text("NEUSTART", 240, 74, 2, p.WHITE, true, 1)
		p.box(178, 91, 124, 10, p.INK)
		p.box(180, 93, 120 * hold, 6, p.YELLOW)
	elif is_instance_valid(_main) and _main.checkpoints and _main.checkpoints.missed_t > 0.0:
		p.text("TOR VERPASST!", 240, 74, 2, p.RED, true, 1)
		p.text("DURCH DIE FAHNEN FAHREN", 240, 93, 1, p.WHITE, true, 1)
	elif is_instance_valid(_main) and _main.checkpoints and _main.checkpoints.got_t > 0.0:
		p.text("WEGPUNKT %d" % _main.checkpoints.next, 240, 74, 2, p.GREEN, true, 1)
	elif is_instance_valid(_main) and _main.checkpoints and _main.checkpoints.is_open() and timer.locked and _main.checkpoints.goal().distance_to(_track.to_local(_car.global_position)) > 60.0 \
			and _track.to_local(_car.global_position).distance_to(_track.transform_at(_track.finish_dist).origin) < 45.0:
		p.text("ERST WEGPUNKT %d" % (_main.checkpoints.next + 1), 240, 74, 2, p.RED, true, 1)
	elif is_instance_valid(_main) and "sunk_t" in _main and _main.sunk_t > 0.0:
		p.text(_track.fall_text(), 240, 74, 2, p.RED, true, 1)
	elif Rally.wrecked:
		if fmod(_t, 0.5) < 0.36:
			p.text("TOTALSCHADEN", 240, 74, 3, p.RED, true, 1)
		p.text("DIE RALLYE IST VORBEI", 240, 104, 1, p.WHITE, true, 1)
	elif timer.state == StageTimer.State.READY and Rally.is_hard():
		p.text("HARDCORE", 200, 230, 2, p.RED, true, 1)
		p.text("TOTALSCHADEN HEISST RAUS", 200, 250, 1, p.WHITE, true, 1)
	elif timer.state == StageTimer.State.READY and Rally.testing:
		p.text("PROBEFAHRT", 200, 230, 2, p.YELLOW, true, 1)
		p.text("ZÄHLT NICHT, SCHADEN KOSTET NICHTS", 200, 250, 1, p.WHITE, true, 1)
	elif timer.state == StageTimer.State.FINISHED and Rally.driving and Rally.service_due:
		p.text("ZIEL! GERADEAUS WEITER INS ZELT", 240, 58, 1, p.WHITE, true, 1)
	elif timer.state == StageTimer.State.FINISHED and is_instance_valid(_drift):
		p.text("ZIEL!", 240, 104, 3, p.YELLOW, true, 1)
	elif timer.state == StageTimer.State.FINISHED:
		var record := _ref_best < 0 or timer.total_ticks() < _ref_best
		# Hartes Blinken statt Fade - passt zum Retro-Look.
		if _finish_t > 3.0 or fmod(_finish_t, 0.6) < 0.4:
			var text := "ERSTE ZEIT!" if _ref_best < 0 else "NEUE BESTZEIT!"
			if Rally.career and Rally.driving:
				text = "ZIEL!" if _ref_best < 0 else "SCHNELLER ALS KRANZ!"
			p.text(text if record else "ZIEL!", 240, 80 if record else 76, 2 if record else 3, p.YELLOW, true, 1)
		if not Rally.driving:
			var key: String = Controls.key_text("reset_car") if _car.is_on_keyboard() else Controls.pad_text("reset_car")
			p.text(key + " KURZ: ZURÜCK / HALTEN: NEUSTART", 240, 251, 1, p.WHITE, true, 1)


func _fmt_delta(ticks: float) -> String:
	var cs := roundi(absf(ticks) * 100.0 / Engine.physics_ticks_per_second)
	var sign_str := "-" if ticks < 0.0 else "+"
	if cs >= 6000:
		return "%s%d:%02d.%02d" % [sign_str, cs / 6000, (cs / 100) % 60, cs % 100]
	return "%s%d.%02d" % [sign_str, cs / 100, cs % 100]


## Sekunden mit deutschem Komma, eine Nachkommastelle.
func _fmt_sec(sec: float) -> String:
	return ("%.1f" % sec).replace(".", ",")


func _max_rpm() -> float:
	for key in ["max_rpm", "redline_rpm", "rpm_max", "rev_limit"]:
		if key in _car:
			var v := float(_car.get(key))
			if v > 100.0:
				return v
	return DEFAULT_MAX_RPM


# --- Debug (F3) --------------------------------------------------------------

func _make_font() -> Font:
	# Monospace, damit die Ziffern der Zeit nicht springen; ohne Antialiasing
	# fuer harte Pixelkanten. Fehlen die Systemschriften, nimmt Godot die Standardschrift.
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Lucida Console", "DejaVu Sans Mono", "Courier New", "monospace"])
	f.font_weight = 700
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NORMAL
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	return f


func _settings(size: int, color: Color, outline: int = 4, shadow: int = 3) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = _font
	s.font_size = size
	s.font_color = color
	s.outline_size = outline
	s.outline_color = COL_INK
	if shadow > 0:
		s.shadow_size = outline
		s.shadow_color = COL_INK
		s.shadow_offset = Vector2(shadow, shadow)
	return s


func _label(text: String, settings: LabelSettings, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = settings
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel_style(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.shadow_color = COL_INK
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(4, 4)
	sb.set_content_margin_all(8)
	return sb


func _build_debug() -> void:
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "Debug"
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_panel.add_theme_stylebox_override("panel", _panel_style(COL_CYAN))
	_debug_panel.position = Vector2(12, 116)
	add_child(_debug_panel)
	_debug_label = _label("", _settings(14, COL_WHITE, 3, 0), HORIZONTAL_ALIGNMENT_LEFT)
	_debug_panel.add_child(_debug_label)
	_debug_panel.visible = debug_visible


func _update_debug() -> void:
	var lines := PackedStringArray()
	lines.append("DEBUG (F3)")
	if is_instance_valid(_car):
		lines.append("Untergrund: %s" % str(_car.get("current_surface")) if "current_surface" in _car else "Untergrund: ?")
		lines.append("Tempo:      %.1f km/h" % (float(_car.get("speed_kmh")) if "speed_kmh" in _car else 0.0))
		lines.append("RPM:        %s" % (str(roundi(float(_car.get("rpm")))) if "rpm" in _car else "-"))
		lines.append("Gang:       %s" % (str(_car.get("gear")) if "gear" in _car else "-"))
		lines.append("Drift:      %s" % (("JA" if bool(_car.get("is_drifting")) else "nein") if "is_drifting" in _car else "-"))
		lines.append("Schraeglauf: %s" % (("%.1f°" % float(_car.get("slip_angle_deg"))) if "slip_angle_deg" in _car else "-"))
	else:
		lines.append("Kein Auto (player_car)")
	lines.append("FPS:        %d" % Engine.get_frames_per_second())
	var cam_name := "-"
	if is_instance_valid(_cam) and _cam.has_method("get_mode_name"):
		cam_name = _cam.get_mode_name()
	lines.append("Kamera:     %s" % cam_name)
	lines.append("Zeit:       %s" % timer.get_state_name())
	if timer.penalty_ticks > 0:
		lines.append("Strafe:     %s s" % _fmt_sec(timer.penalty_seconds()))
	if is_instance_valid(_main) and "last_valid_dist" in _main:
		lines.append("Rueckpunkt: %.0f m" % float(_main.get("last_valid_dist")))
	if is_instance_valid(_car) and "damage" in _car and _car.get("damage") is Dictionary:
		var d: Dictionary = _car.get("damage")
		lines.append("Schaden L/M/F/K: %d/%d/%d/%d" % [roundi(float(d.get("steering", 0)) * 100),
				roundi(float(d.get("engine", 0)) * 100), roundi(float(d.get("suspension", 0)) * 100),
				roundi(float(d.get("body", 0)) * 100)])
	_debug_label.text = "\n".join(lines)
