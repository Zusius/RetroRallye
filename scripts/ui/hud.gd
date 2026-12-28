extends Control
## HUD fuer Group P (960x540-Canvas, ausserhalb der Pixelansicht).
##
## Oben mittig: Etappenzeit, Bestzeit, Delta. Unten rechts: Tacho, Gang,
## Drehzahlbalken. Oben links: Debug-Panel (F3). Mitte: "ZIEL!" nach dem Ziel.
## Alle Elemente werden per Code gebaut (keine externen Assets).
## Pflichtfelder am Auto: speed_kmh, current_surface. Optional (defensiv
## gelesen): rpm, gear, is_drifting, slip_angle_deg, max_rpm/redline_rpm.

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
	timer.state_changed.connect(_on_timer_state_changed)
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
	_update_timing(delta)
	_update_speedo()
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
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -220
	box.offset_right = 220
	box.offset_top = 8
	box.add_theme_constant_override("separation", -2)
	add_child(box)

	_time_label = _label("00:00.00", _settings(48, COL_YELLOW, 6, 4), HORIZONTAL_ALIGNMENT_CENTER)
	_best_label = _label("BEST --:--.--", _settings(20, COL_WHITE, 4, 2), HORIZONTAL_ALIGNMENT_CENTER)
	_delta_label = _label("", _settings(26, COL_GREEN, 4, 3), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_time_label)
	box.add_child(_best_label)
	box.add_child(_delta_label)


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
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -70
	box.offset_bottom = 70
	add_child(box)
	_finish_label = _label("ZIEL!", _settings(84, COL_YELLOW, 8, 6), HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label = _label("R / Back = Neustart", _settings(22, COL_WHITE, 4, 3), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_finish_label)
	box.add_child(_hint_label)
	box.visible = false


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
	_time_label.text = StageTimer.format_ticks(timer.ticks)
	match timer.state:
		StageTimer.State.READY:
			_time_label.label_settings.font_color = COL_DIM
		StageTimer.State.RUNNING:
			_time_label.label_settings.font_color = COL_YELLOW
		StageTimer.State.FINISHED:
			_time_label.label_settings.font_color = COL_GREEN
			_blink += delta
			# Hartes Blinken statt Fade - passt zum Retro-Look.
			_finish_label.visible = fmod(_blink, 0.6) < 0.4 or _blink > 3.0
	_best_label.text = "BEST " + StageTimer.format_ticks(timer.best_ticks)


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
	_debug_label.text = "\n".join(lines)
