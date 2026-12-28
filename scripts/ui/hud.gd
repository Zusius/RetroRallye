extends Control
## HUD fuer Group P (960x540-Canvas, ausserhalb der Pixelansicht).
##
## Bildschirmaufteilung (960x540):
##   oben mittig  y   0-100  Zeit, Bestzeit/Delta, Strafe          (HUD)
##   oben mittig  y 100-185  Beifahrer-Symbole                     (frei lassen)
##   y 182-250               "ZIEL!" bzw. "NEUSTART..."-Balken      (HUD)
##   Mitte        y 250-520  Bestenlisten-Panel                    (frei lassen)
##   oben links Debug (F3) · unten rechts Tacho · unten links Schaden (HUD)
## Alle Elemente werden per Code gebaut (keine externen Assets).
## Pflichtfelder am Auto: speed_kmh, current_surface. Optional (defensiv
## gelesen): rpm, gear, is_drifting, slip_angle_deg, max_rpm/redline_rpm,
## damage {steering, engine, suspension, body} 0..1.

const COL_YELLOW := Color("ffd200")
const COL_ORANGE := Color("ff7a00")
const COL_RED := Color("ff2a2a")
const COL_GREEN := Color("3cff5a")
const COL_CYAN := Color("2ae6ff")
const COL_WHITE := Color("f4f4f4")
const COL_DIM := Color("8a90a8")
const COL_INK := Color("0a0c18")
const COL_PANEL := Color(0.06, 0.08, 0.16, 0.82)

const RPM_SEGMENTS := 18
const DEFAULT_MAX_RPM := 8000.0

## Debug-Panel beim Start sichtbar.
@export var debug_visible: bool = true

@onready var timer: StageTimer = get_node_or_null("StageTimer") as StageTimer

var _font: Font
var _car: Node3D
var _cam: Node

var _time_label: Label
var _best_label: Label
var _delta_label: Label
var _finish_label: Label
var _hint_label: Label
var _speed_label: Label
var _unit_label: Label
var _gear_label: Label
var _rpm_label: Label
var _rpm_segments: Array[ColorRect] = []
var _debug_panel: PanelContainer
var _debug_label: Label
var _blink := 0.0
var _main: Node

var _penalty_flash_label: Label
var _penalty_label: Label
var _penalty_flash_t := 0.0

const DAMAGE_KEYS := ["steering", "engine", "suspension", "body"]
const DAMAGE_PX := 6  ## Pixelgroesse der Silhouette
var _damage_panel: PanelContainer
var _damage_parts := {}  ## key -> Array[ColorRect]
var _damage_prev := {}
var _damage_flash := {}  ## key -> Restzeit Blinken
var _damage_label: Label

var _hold_box: VBoxContainer
var _hold_fill: ColorRect
const HOLD_BAR_W := 240.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = _make_font()
	if timer == null:
		timer = StageTimer.new()
		timer.name = "StageTimer"
		add_child(timer)
	_build_timing()
	_build_speedo()
	_build_debug()
	_build_finish()
	_build_damage()
	_build_hold()
	timer.state_changed.connect(_on_timer_state_changed)
	timer.penalty_added.connect(_on_penalty_added)
	_on_timer_state_changed(timer.state)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		_debug_panel.visible = not _debug_panel.visible


func _process(delta: float) -> void:
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
	if not is_instance_valid(_cam):
		_cam = get_tree().get_first_node_in_group("chase_camera")
	if not is_instance_valid(_main):
		_main = get_tree().get_first_node_in_group("game_main")
	_update_timing(delta)
	_update_speedo()
	_update_damage(delta)
	_update_hold()
	if _debug_panel.visible:
		_update_debug()


# --- Aufbau -----------------------------------------------------------------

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


func _build_timing() -> void:
	var box := VBoxContainer.new()
	box.name = "Timing"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -220
	box.offset_right = 220
	box.offset_top = 4
	box.offset_bottom = 100
	box.add_theme_constant_override("separation", -4)
	add_child(box)

	_time_label = _label("00:00.00", _settings(44, COL_YELLOW, 6, 4), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_time_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_best_label = _label("BEST --:--.--", _settings(18, COL_WHITE, 4, 2), HORIZONTAL_ALIGNMENT_CENTER)
	_delta_label = _label("", _settings(18, COL_GREEN, 4, 2), HORIZONTAL_ALIGNMENT_CENTER)
	row.add_child(_best_label)
	row.add_child(_delta_label)

	_penalty_label = _label("", _settings(14, COL_RED, 3, 2), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_penalty_label)

	# Kurz blinkendes "+5,0 s" rechts neben der Hauptzeit.
	_penalty_flash_label = _label("", _settings(24, COL_RED, 4, 3), HORIZONTAL_ALIGNMENT_LEFT)
	_penalty_flash_label.anchor_left = 0.5
	_penalty_flash_label.anchor_right = 0.5
	_penalty_flash_label.offset_left = 128
	_penalty_flash_label.offset_right = 260
	_penalty_flash_label.offset_top = 14
	_penalty_flash_label.offset_bottom = 46
	_penalty_flash_label.visible = false
	add_child(_penalty_flash_label)


func _build_speedo() -> void:
	var panel := PanelContainer.new()
	panel.name = "Speedo"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(COL_ORANGE))
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -268
	panel.offset_right = -16
	panel.offset_top = -124
	panel.offset_bottom = -16
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)

	var gear_box := VBoxContainer.new()
	gear_box.add_theme_constant_override("separation", -6)
	gear_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gear_box)
	gear_box.add_child(_label("GANG", _settings(12, COL_DIM, 3, 0), HORIZONTAL_ALIGNMENT_LEFT))
	_gear_label = _label("N", _settings(40, COL_CYAN, 5, 3), HORIZONTAL_ALIGNMENT_LEFT)
	_gear_label.custom_minimum_size = Vector2(48, 0)
	gear_box.add_child(_gear_label)

	var speed_box := VBoxContainer.new()
	speed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_box.add_theme_constant_override("separation", -8)
	speed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(speed_box)
	_speed_label = _label("0", _settings(52, COL_WHITE, 6, 4), HORIZONTAL_ALIGNMENT_RIGHT)
	_unit_label = _label("KM/H", _settings(14, COL_ORANGE, 3, 0), HORIZONTAL_ALIGNMENT_RIGHT)
	speed_box.add_child(_speed_label)
	speed_box.add_child(_unit_label)

	# Drehzahlbalken aus einzelnen Pixel-Bloecken.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	for i in RPM_SEGMENTS:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(10, 14)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.color = _segment_color(i, false)
		bar.add_child(seg)
		_rpm_segments.append(seg)
	_rpm_label = _label("0 RPM", _settings(12, COL_DIM, 3, 0), HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(_rpm_label)


func _build_debug() -> void:
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "Debug"
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_panel.add_theme_stylebox_override("panel", _panel_style(COL_CYAN))
	_debug_panel.position = Vector2(12, 12)
	add_child(_debug_panel)
	_debug_label = _label("", _settings(14, COL_WHITE, 3, 0), HORIZONTAL_ALIGNMENT_LEFT)
	_debug_panel.add_child(_debug_label)
	_debug_panel.visible = debug_visible


func _build_finish() -> void:
	var box := VBoxContainer.new()
	box.name = "Finish"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -320
	box.offset_right = 320
	box.offset_top = 182
	box.offset_bottom = 250
	box.add_theme_constant_override("separation", -6)
	add_child(box)
	_finish_label = _label("ZIEL!", _settings(46, COL_YELLOW, 7, 5), HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label = _label("R kurz = zurück auf Strecke · halten / Touchpad = Neustart",
			_settings(14, COL_WHITE, 3, 2), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_finish_label)
	box.add_child(_hint_label)
	box.visible = false


func _build_hold() -> void:
	_hold_box = VBoxContainer.new()
	_hold_box.name = "RestartHold"
	_hold_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_box.anchor_left = 0.5
	_hold_box.anchor_right = 0.5
	_hold_box.offset_left = -HOLD_BAR_W / 2.0 - 6.0
	_hold_box.offset_right = HOLD_BAR_W / 2.0 + 6.0
	_hold_box.offset_top = 192
	_hold_box.offset_bottom = 248
	_hold_box.add_theme_constant_override("separation", 2)
	add_child(_hold_box)
	_hold_box.add_child(_label("NEUSTART…", _settings(24, COL_ORANGE, 4, 3), HORIZONTAL_ALIGNMENT_CENTER))
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_INK
	sb.border_color = COL_ORANGE
	sb.set_border_width_all(3)
	sb.anti_aliasing = false
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(HOLD_BAR_W + 12.0, 20)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_box.add_child(frame)
	_hold_fill = ColorRect.new()
	_hold_fill.color = COL_YELLOW
	_hold_fill.position = Vector2(6, 5)
	_hold_fill.size = Vector2(0, 10)
	_hold_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_hold_fill)
	_hold_box.visible = false


## Schadensanzeige: Auto von oben aus Pixel-Bloecken, Front oben.
## Raster 10x18 Bloecke a DAMAGE_PX: Umriss = Karosserie, Achs-Balken vorne =
## Lenkung, Block dahinter = Motor, vier Raeder = Federung.
func _build_damage() -> void:
	_damage_panel = PanelContainer.new()
	_damage_panel.name = "Damage"
	_damage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_panel.add_theme_stylebox_override("panel", _panel_style(COL_DIM))
	_damage_panel.anchor_top = 1.0
	_damage_panel.anchor_bottom = 1.0
	_damage_panel.offset_left = 16
	_damage_panel.offset_right = 16 + 92
	_damage_panel.offset_top = -16 - 150
	_damage_panel.offset_bottom = -16
	_damage_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_damage_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_panel.add_child(v)
	_damage_label = _label("SCHADEN", _settings(12, COL_DIM, 3, 0), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_damage_label)

	var canvas := Control.new()
	canvas.custom_minimum_size = Vector2(10, 18) * DAMAGE_PX
	canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(canvas)

	for k in DAMAGE_KEYS:
		_damage_parts[k] = []
		_damage_flash[k] = 0.0
	# Kabine/Scheiben (neutral, Orientierung)
	_block(canvas, "", Rect2i(3, 9, 4, 6), Color("1c2340"))
	_block(canvas, "", Rect2i(3, 8, 4, 1), Color("6f86b8"))
	# Karosserie-Umriss
	_block(canvas, "body", Rect2i(1, 0, 8, 1))
	_block(canvas, "body", Rect2i(1, 17, 8, 1))
	_block(canvas, "body", Rect2i(1, 1, 1, 16))
	_block(canvas, "body", Rect2i(8, 1, 1, 16))
	# Lenkung: Achs-Balken vorne
	_block(canvas, "steering", Rect2i(2, 2, 6, 1))
	# Motor: Block hinter der Vorderachse
	_block(canvas, "engine", Rect2i(3, 4, 4, 3))
	# Federung: vier Raeder
	_block(canvas, "suspension", Rect2i(0, 2, 1, 3))
	_block(canvas, "suspension", Rect2i(9, 2, 1, 3))
	_block(canvas, "suspension", Rect2i(0, 13, 1, 3))
	_block(canvas, "suspension", Rect2i(9, 13, 1, 3))


func _block(parent: Control, key: String, r: Rect2i, col: Color = COL_DIM) -> void:
	var c := ColorRect.new()
	c.position = Vector2(r.position * DAMAGE_PX)
	c.size = Vector2(r.size * DAMAGE_PX)
	c.color = col
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	if key != "":
		_damage_parts[key].append(c)


func _damage_color(v: float) -> Color:
	v = clampf(v, 0.0, 1.0)
	if v < 0.5:
		return COL_GREEN.lerp(COL_YELLOW, v / 0.5)
	return COL_YELLOW.lerp(COL_RED, (v - 0.5) / 0.5)


func _segment_color(i: int, lit: bool) -> Color:
	var f := float(i) / float(RPM_SEGMENTS - 1)
	var c := COL_GREEN
	if f >= 0.85:
		c = COL_RED
	elif f >= 0.65:
		c = COL_YELLOW
	return c if lit else c.darkened(0.78)


# --- Aktualisierung ---------------------------------------------------------

func _on_timer_state_changed(s: int) -> void:
	var finish_box := _finish_label.get_parent() as Control
	finish_box.visible = s == StageTimer.State.FINISHED
	_blink = 0.0
	if s == StageTimer.State.FINISHED:
		if timer.last_had_previous_best:
			var d := timer.last_delta_ticks
			_delta_label.text = StageTimer.format_delta_ticks(d)
			_delta_label.label_settings.font_color = COL_GREEN if d < 0 else (COL_WHITE if d == 0 else COL_RED)
		else:
			_delta_label.text = "ERSTE ZEIT"
			_delta_label.label_settings.font_color = COL_CYAN
		if timer.last_was_new_best and timer.last_had_previous_best:
			_delta_label.text += "  NEUE BESTZEIT!"
	else:
		_delta_label.text = ""


func _update_timing(delta: float) -> void:
	_time_label.text = StageTimer.format_ticks(timer.total_ticks())
	match timer.state:
		StageTimer.State.READY:
			_time_label.label_settings.font_color = COL_DIM
		StageTimer.State.RUNNING:
			_time_label.label_settings.font_color = COL_YELLOW
		StageTimer.State.FINISHED:
			_time_label.label_settings.font_color = COL_GREEN
			_blink += delta
			# Hartes Blinken statt Fade - passt zum Retro-Look.
			# modulate statt visible, damit der Hinweis darunter nicht springt
			_finish_label.modulate.a = 1.0 if (fmod(_blink, 0.6) < 0.4 or _blink > 3.0) else 0.0
	_best_label.text = "BEST " + StageTimer.format_ticks(timer.best_ticks)
	_penalty_label.text = ("STRAFE: %s s" % _fmt_sec(timer.penalty_seconds())) if timer.penalty_ticks > 0 else ""
	if _penalty_flash_t > 0.0:
		_penalty_flash_t -= delta
		_penalty_flash_label.visible = _penalty_flash_t > 0.0 and fmod(_penalty_flash_t, 0.3) > 0.12
	else:
		_penalty_flash_label.visible = false


func _on_penalty_added(seconds: float, _total: float) -> void:
	_penalty_flash_label.text = "+%s s" % _fmt_sec(seconds)
	_penalty_flash_t = 1.8


## Sekunden mit deutschem Komma, eine Nachkommastelle.
func _fmt_sec(sec: float) -> String:
	return ("%.1f" % sec).replace(".", ",")


func _update_hold() -> void:
	var p := 0.0
	if is_instance_valid(_main) and "restart_hold_progress" in _main:
		p = float(_main.get("restart_hold_progress"))
	# Kurz-Druck nicht aufblitzen lassen: erst ab einem Fuenftel anzeigen.
	var show := p > 0.2
	_hold_box.visible = show
	_finish_label.get_parent().modulate.a = 0.0 if show else 1.0
	if show:
		_hold_fill.size = Vector2(roundf(HOLD_BAR_W * p / 6.0) * 6.0, 10)


func _update_damage(delta: float) -> void:
	var dmg: Variant = null
	if is_instance_valid(_car) and "damage" in _car:
		dmg = _car.get("damage")
	if not (dmg is Dictionary):
		_damage_panel.modulate = Color(1, 1, 1, 0.45)
		_damage_label.text = "SCHADEN –"
		for k in DAMAGE_KEYS:
			for c: ColorRect in _damage_parts[k]:
				c.color = COL_DIM.darkened(0.4)
		return
	_damage_panel.modulate = Color.WHITE
	_damage_label.text = "SCHADEN"
	var flash_on := Engine.get_process_frames() % 10 < 5
	for k in DAMAGE_KEYS:
		var v := float(dmg.get(k, 0.0))
		var prev := float(_damage_prev.get(k, v))
		if v > prev + 0.005:
			_damage_flash[k] = 0.6
		_damage_prev[k] = v
		_damage_flash[k] = maxf(0.0, float(_damage_flash[k]) - delta)
		var col := _damage_color(v)
		if float(_damage_flash[k]) > 0.0 and flash_on:
			col = COL_WHITE
		for c: ColorRect in _damage_parts[k]:
			c.color = col


func _update_speedo() -> void:
	if not is_instance_valid(_car):
		return
	var kmh := absf(float(_car.get("speed_kmh"))) if "speed_kmh" in _car else 0.0
	_speed_label.text = str(roundi(kmh))

	if "gear" in _car:
		var g := int(_car.get("gear"))
		_gear_label.text = "R" if g < 0 else ("N" if g == 0 else str(g))
	else:
		_gear_label.text = "-"

	var rpm := float(_car.get("rpm")) if "rpm" in _car else 0.0
	var max_rpm := _max_rpm()
	var frac := clampf(rpm / max_rpm, 0.0, 1.0)
	var lit := int(ceil(frac * RPM_SEGMENTS - 0.001))
	var redline := frac >= 0.95
	for i in RPM_SEGMENTS:
		var on := i < lit
		# Im Begrenzer blinkt der ganze Balken rot.
		if redline and Engine.get_process_frames() % 8 < 4:
			_rpm_segments[i].color = COL_RED
		else:
			_rpm_segments[i].color = _segment_color(i, on)
	_rpm_label.text = ("%d RPM" % roundi(rpm)) if "rpm" in _car else "-- RPM"


func _max_rpm() -> float:
	for key in ["max_rpm", "redline_rpm", "rpm_max", "rev_limit"]:
		if key in _car:
			var v := float(_car.get(key))
			if v > 100.0:
				return v
	return DEFAULT_MAX_RPM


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
