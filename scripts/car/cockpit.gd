extends Node3D
## Innenraum für die Sicht vom Fahrersitz: bewegt Lenkrad, Hände, Wischer und Anhänger und zeichnet Uhren, Radio,
## Schrieb und Scheibe. Die Modelle kommen aus tools/build_cockpit.gd, Teile werden am Namen erkannt, alle Bildflächen
## aus SLOTS sind freiwillig. Auge, Blickwinkel, Farben und Lenkrad stehen als Meta "room" im Modell.
## Wird von Car.set_cockpit() nur dann eingehängt, wenn man wirklich vom Fahrersitz aus fährt.
## Alles liegt auf Ebene 2: Pressefotos (press.gd) lassen sie weg.

const PixelCanvas := preload("res://scripts/ui/pixel_canvas.gd")
const Dials := preload("res://scripts/ui/dials.gd")
const Stages := preload("res://scripts/track/stages.gd")
const Music := preload("res://scripts/audio/music.gd")

const Look := preload("res://scripts/car/car_look.gd")
const LAYER := 2
const OUTSIDE := 4                 ## Ebene für Dach und Scheiben des Autos, solange man drin sitzt
const HAND_TURN := deg_to_rad(46.0)   ## so weit gehen die Hände mit, danach rutscht der Kranz durch
const WHEEL_RATIO := 5.0           ## Lenkradwinkel je Grad Radeinschlag
const RADIO_WIDTH := 63            ## so breit ist die Anzeige des Radios (Pixel)
const HANDS_OFF := 0.28            ## so lange ist die rechte Hand beim Schalten weg (s)
const MIRROR_SIZE := Vector2i(96, 26)
const MIRROR_EVERY := 3            ## der Spiegel zeichnet nur jedes dritte Bild neu
const GLASS := Vector2i(320, 92)
## Innenlicht je Wetter: So stark leuchten die Farben von selbst, damit der Schatten nicht absäuft
const FILL := {"nacht": 0.03, "sternnacht": 0.03, "hafennacht": 0.05, "polar": 0.06, "nachtsturm": 0.10, "sturm": 0.30, "nebel": 0.34, "sandsturm": 0.34, "regen": 0.34, "gewitter": 0.37, "einbruch": 0.37}
const FILL_DAY := 0.42
const WET := {"regen": Color(0.78, 0.86, 0.95, 0.55), "nacht": Color(0.78, 0.86, 0.95, 0.45), "sturm": Color(0.96, 0.97, 1.0, 0.85), "wehen": Color(0.96, 0.97, 1.0, 0.8),
	"gewitter": Color(0.78, 0.86, 0.95, 0.55), "einbruch": Color(0.96, 0.97, 1.0, 0.8)}
const WIPE_TIME := 1.1             ## einmal hin und zurück (s)
const WIPE_REST := 1.6             ## bei Regen danach Pause (s), im Schneetreiben nicht
const WIPE := [deg_to_rad(4.0), deg_to_rad(112.0)]
## Plätze auf dem gemeinsamen Zeichenblatt
const SHEET := Vector2i(256, 256)
const SLOTS := {"Rpm": Rect2i(0, 0, 76, 76), "Speed": Rect2i(76, 0, 76, 76), "Boost": Rect2i(152, 0, 38, 38), "Oil": Rect2i(190, 0, 38, 38),
	"Volt": Rect2i(152, 38, 38, 38), "Radio": Rect2i(152, 80, 98, 27), "Pad": Rect2i(0, 76, 76, 52), "Lamps": Rect2i(76, 109, 28, 8), "Badge": Rect2i(76, 118, 14, 9),
	"Band": Rect2i(0, 128, 128, 24), "Lcd": Rect2i(130, 128, 120, 44), "Nav": Rect2i(0, 153, 58, 46), "Clock": Rect2i(60, 153, 34, 34), "Alt": Rect2i(95, 153, 34, 34),
	"Trip": Rect2i(130, 173, 72, 26), "Roll": Rect2i(204, 173, 36, 42), "Shift": Rect2i(0, 201, 64, 7), "Compass": Rect2i(66, 201, 46, 12), "Eq": Rect2i(130, 201, 60, 20), "Obc": Rect2i(0, 216, 62, 12)}
const GAUGES := ["Rpm", "Speed", "Boost", "Oil", "Volt"]   ## werden so fein gezeichnet, wie sie im Bild groß sind
const PIXEL := 0.00334             ## Größe eines Bildpunkts in 1 m Abstand (360 Zeilen, Blickwinkel 62 Grad)
const START := deg_to_rad(135.0)
const SWEEP := deg_to_rad(270.0)
const SHADER := "shader_type spatial;
render_mode cull_disabled;
uniform float fill = 0.4;
void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION = c * mix(vec3(1.0), vec3(1.0, 0.95, 0.88) * fill, COLOR.a);   // Deckkraft 0 = leuchtet von selbst
}"

var room: Dictionary
var _car: RigidBody3D
var _model: Node3D
var _turn: Node3D
var _hands := {}                   ## "L"/"R" -> Knoten
var _paint_mat: ShaderMaterial
var _sheet: PixelCanvas
var _glass: PixelCanvas            ## nur bei Regen, Schnee oder Rissen
var _mirror_view: SubViewport
var _mirror_cam: Camera3D
var _dial := {}
var _angle := 0.0                  ## Lenkrad (rad), + = rechts
var _off := 0.0                    ## rechte Hand: 0 am Lenkrad, 1 am Hebel
var _shift_t := 0.0
var _last_gear := 0
var _speed := 0.0
var _oil := 0.2
var _wipe_t := 0.0
var _drops: Array[Vector3] = []    ## x, y auf der Scheibe, z = Größe
var _cracks: Array[PackedVector2Array] = _make_cracks()
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _last_vel := Vector3.ZERO
var _frame := 0
var _tape := 0.0                   ## Lauf der Kassette (s)
var _shown := {}                   ## Bildfläche -> hat dieser Raum sie?
var _rects := SLOTS.duplicate()    ## Plätze auf dem Blatt, Uhren auf ihre Größe gebracht
var _way := PackedVector2Array()   ## Straße auf dem Navi, vom Auto aus (m, vorn = -y)
var _far := 0.0                    ## gefahrene Strecke (m)
var _bars := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
var _words := ""                   ## steht im Radio
var _list := ""
var _read := 0.0                   ## Lauftext (Pixel)
var _read_wait := 0.0              ## so lange steht er noch (s)
var _codriver: Node
var _track: Node


static func has_room(model: String) -> bool:
	return Look.ROOMS.has(model)


func setup(car: RigidBody3D, model: String, look: Dictionary) -> void:
	_car = car
	name = "Cockpit"
	_model = (load("res://scenes/car/cockpit_%s.scn" % Look.room_of(model, look)) as PackedScene).instantiate()
	add_child(_model)
	room = _model.get_meta("room")
	position = room.eye
	_dial = room.dial
	var kind: String = look.get("dial", "schwarz")
	if kind != "schwarz" and Dials.STYLES.has(kind):   # in der Garage gewählter Tacho
		_dial = Dials.STYLES[kind]
	_paint_mat = ShaderMaterial.new()
	_paint_mat.shader = Shader.new()
	_paint_mat.shader.code = SHADER
	_paint_mat.set_shader_parameter("fill", _fill())
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.layers = LAYER
		if mi.mesh is ArrayMesh:
			mi.material_override = _paint_mat
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turn = _model.get_node("Wheel/Turn")
	for s: String in ["L", "R"]:
		_hands[s] = _model.get_node("Wheel/Hand" + s)
	_sheet = _canvas(SHEET, _paint_sheet)
	for part: String in SLOTS:
		var q := _model.get_node_or_null(part) as MeshInstance3D
		_shown[part] = q != null
		if q:
			if part in GAUGES:   # sonst fallen beim Verkleinern Striche aus den Ziffern
				var fit := roundi((q.mesh as QuadMesh).size.x / -q.position.z / PIXEL / 2.0) * 2
				_rects[part].size = Vector2i.ONE * mini(fit, SLOTS[part].size.x)
			q.material_override = _slot_material(_rects[part], 0.0 if part in ["Pad", "Roll"] else 0.5)
	_setup_glass()
	_setup_mirror()
	if _fill() < 0.2:   # Schein der Uhren im Dunkeln
		var glow := OmniLight3D.new()
		glow.position = Vector3(0, -0.2, -0.35)
		glow.omni_range = 0.9
		glow.light_energy = 0.10
		glow.light_color = Color("ffb060")
		glow.light_cull_mask = LAYER
		_model.add_child(glow)
	_last_gear = car.gear
	_last_vel = car.linear_velocity
	_codriver = get_tree().root.find_child("CoDriver", true, false) if is_inside_tree() else null
	_pose()


func _fill() -> float:
	return FILL.get(Stages.condition, FILL_DAY)


## Zeichenfläche ohne eigenes Bild auf dem Schirm
func _canvas(size: Vector2i, painter: Callable) -> PixelCanvas:
	var c := PixelCanvas.new()
	c.grid = size
	c.bare = true
	c.painter = painter
	add_child(c)
	return c


func _slot_material(r: Rect2i, light: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _sheet.texture()
	m.uv1_scale = Vector3(float(r.size.x) / SHEET.x, float(r.size.y) / SHEET.y, 1)
	m.uv1_offset = Vector3(float(r.position.x) / SHEET.x, float(r.position.y) / SHEET.y, 0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = (light if _fill() > 0.2 else light * 1.6) if light > 0.0 else _fill()
	if r.size.x == r.size.y or r.size.y <= 10 or r == SLOTS.Eq:   # runde Uhren, Lampen und Schriftzug sind freigestellt
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	return m


func _setup_mirror() -> void:
	var q := _model.get_node_or_null("Mirror") as MeshInstance3D
	if q == null:
		return
	_mirror_view = SubViewport.new()
	_mirror_view.size = MIRROR_SIZE
	_mirror_view.world_3d = get_world_3d()
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror_view)
	_mirror_cam = Camera3D.new()
	_mirror_cam.fov = 16.0
	_mirror_cam.far = 160.0
	_mirror_cam.cull_mask &= ~LAYER
	_mirror_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mirror_view.add_child(_mirror_cam)
	_mirror_cam.make_current()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _mirror_view.get_texture()
	m.albedo_color = Color(0.8, 0.84, 0.9)
	m.uv1_scale = Vector3(-1, 1, 1)   # spiegelverkehrt
	m.uv1_offset = Vector3(1, 0, 0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material_override = m


func _setup_glass() -> void:
	var q := _model.get_node_or_null("Glass") as MeshInstance3D
	var wet := WET.has(Stages.condition)
	if q == null:   # offenes Auto ohne Scheibe
		return
	for w: String in ["WiperL", "WiperR"]:
		(_model.get_node(w) as Node3D).visible = wet
	_glass = _canvas(GLASS, _paint_glass)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _glass.texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material_override = m
	_glass.visible = false
	q.visible = false


# --- Bewegung ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_car):
		return
	var ease_in := 1.0 - exp(-22.0 * delta)
	_angle = lerpf(_angle, _car.steer_angle() * WHEEL_RATIO, ease_in)
	_far += absf(_car.speed_kmh) / 3.6 * delta
	_speed = lerpf(_speed, absf(_car.speed_kmh), 1.0 - exp(-12.0 * delta))
	_oil = move_toward(_oil, 0.45 + 0.12 * _car.rpm / 8000.0 + 0.35 * float(_car.damage.engine), delta * 0.03)
	if _car.gear != _last_gear:
		_last_gear = _car.gear
		_shift_t = HANDS_OFF
	_shift_t = maxf(0.0, _shift_t - delta)
	# Rechte Hand: beim Schalten kurz, an der Handbremse so lange, wie sie gezogen ist
	var away: bool = (_shift_t > 0.0 and absf(_car.input_steer) < 0.5) or (_car.input_handbrake > 0.5 and _car.use_player_input)
	_off = move_toward(_off, 1.0 if away else 0.0, delta / 0.12)
	# Würfel pendeln mit der Beschleunigung
	var acc: Vector3 = _car.global_basis.inverse() * (_car.linear_velocity - _last_vel) / maxf(delta, 0.001)
	_last_vel = _car.linear_velocity
	acc = acc.limit_length(25.0)
	_swing_v += (Vector2(-acc.z, acc.x) * 1.6 - _swing * 70.0 - _swing_v * 3.0) * delta
	_swing = (_swing + _swing_v * delta).limit_length(0.9)
	if WET.has(Stages.condition) and (_rain() > 0.1 or _wipe_t > 0.0 and _wipe_t < WIPE_TIME):
		_wipe_t = fmod(_wipe_t + delta, WIPE_TIME + (WIPE_REST if Stages.condition in ["regen", "nacht", "gewitter"] else 0.0))
	_pose()


func _pose() -> void:
	_turn.rotation.z = -_angle
	var grip := clampf(-_angle, -HAND_TURN, HAND_TURN)
	for s: String in _hands:
		var side := -1.0 if s == "L" else 1.0
		var a := deg_to_rad(90.0 - side * float(room.hand_deg)) + grip
		var at := Transform3D(Basis(Vector3.BACK, a - PI / 2), Vector3(cos(a), sin(a), 0) * float(room.grip_r))
		if s == "R" and _off > 0.0:
			at = at.interpolate_with(Transform3D(Basis(Vector3.BACK, -0.5), Vector3(0.20, -0.20, 0.05)), smoothstep(0.0, 1.0, _off))
		(_hands[s] as Node3D).transform = at
		# Unterarm vom Handgelenk zum Ellbogen unterhalb des Bildes
		var wrist: Vector3 = (_model.get_node("Wheel") as Node3D).transform * at * Vector3(side * 0.034, -0.026, 0.038)
		var elbow := Vector3(side * 0.36, -0.72, 0.02)
		var d := (elbow - wrist).normalized()
		_tube("Sleeve" + s, wrist + d * 0.03, elbow)
		_tube("Cuff" + s, wrist, wrist + d * 0.032)
	if _model.has_node("Dangle"):
		(_model.get_node("Dangle") as Node3D).rotation = Vector3(_swing.x, 0, _swing.y)
	if _model.has_node("Nod"):   # Wackelfigur: nickt schneller und immer ein bisschen
		(_model.get_node("Nod") as Node3D).rotation = Vector3(_swing.x * 0.7 + sin(_tape * 9.0) * 0.05, sin(_tape * 6.3) * 0.06, _swing.y * 0.7)
	if WET.has(Stages.condition) and _glass:
		for w: String in ["WiperL", "WiperR"]:
			var n := _model.get_node(w) as Node3D
			n.basis = (_model.get_node("Glass") as Node3D).basis * Basis(Vector3.BACK, _wiper_angle())


## 0..1 wie stark es gerade regnet oder schneit; beim Wetterwechsel erst nach und nach
func _rain() -> float:
	return _car.turn if Stages.CHANGE.has(Stages.condition) else 1.0


func _wiper_angle() -> float:
	return lerpf(WIPE[0], WIPE[1], 0.5 - 0.5 * cos(TAU * minf(_wipe_t / WIPE_TIME, 1.0)))


## Rohr der Länge 1 zwischen zwei Punkte spannen
func _tube(part: String, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	(_model.get_node(part) as Node3D).transform = Transform3D(Basis(x, y * a.distance_to(b), x.cross(y)), (a + b) * 0.5)


func _process(delta: float) -> void:
	if not is_instance_valid(_car):
		return
	_frame += 1
	_tape += delta
	_read_wait -= delta
	if _read_wait <= 0.0:
		_read += 14.0 * delta
	var xf: Transform3D = _car.get_global_transform_interpolated()
	if _mirror_cam:
		_mirror_cam.global_transform = xf * Transform3D(Basis(Vector3.UP, PI), room.get("mirror", Vector3(0.0, 0.75, 2.15)))   # hinter dem Heckflügel, sonst sieht man nur den
		if _frame % MIRROR_EVERY == 0:
			_mirror_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_update_fill(delta)
	_update_glass(delta)


## Im Tunnel wird es auch innen dunkel
func _update_fill(delta: float) -> void:
	if not is_instance_valid(_track):
		_track = get_tree().get_first_node_in_group("track")
		return
	if not _track.def.has("alps"):
		return
	var dark: bool = _track.roofed(_track.nearest(_car.global_position.x, _car.global_position.z).along)
	var now: float = _paint_mat.get_shader_parameter("fill")
	_paint_mat.set_shader_parameter("fill", move_toward(now, minf(_fill(), 0.08) if dark else _fill(), delta * 0.9))


# --- Scheibe -----------------------------------------------------------------------

func _update_glass(delta: float) -> void:
	if _glass == null:
		return
	var wet := WET.has(Stages.condition) and (_rain() > 0.02 or not _drops.is_empty())
	var cracked: bool = float(_car.damage.body) >= 0.5
	var pane := _model.get_node("Glass") as MeshInstance3D
	pane.visible = wet or cracked
	_glass.visible = pane.visible
	if not wet:
		return
	var dry: bool = is_instance_valid(_track) and _track.def.has("alps") and _track.roofed(_track.nearest(_car.global_position.x, _car.global_position.z).along)
	if not dry:
		var rate := (70.0 + _speed * 0.8) * _rain()
		for i in int(rate * delta) + int(randf() < fmod(rate * delta, 1.0)):
			_drops.append(Vector3(randf() * GLASS.x, randf() * GLASS.y, 1 + randi() % 2))
	# Wischer räumen ihre Bahn frei
	var a := _wiper_angle()
	var scale_px := GLASS.x / 2.22
	_drops = _drops.filter(func(d: Vector3) -> bool:
		for x: float in [-0.42, 0.46]:
			var q := Vector2(d.x / scale_px - 1.11 + 0.29 - x, (GLASS.y - d.y) / scale_px)
			if q.length() < 0.51 and absf(q.angle() - a) < 0.16:
				return false
		return true)
	if _drops.size() > 260:
		_drops = _drops.slice(_drops.size() - 260)


func _paint_glass(p: PixelCanvas) -> void:
	var c: Color = WET.get(Stages.condition, Color.WHITE)
	for d in _drops:
		p.g.draw_rect(Rect2(d.x, d.y, d.z, d.z), c)
	if is_instance_valid(_car) and float(_car.damage.body) >= 0.5:
		for l in _cracks:
			p.g.draw_polyline(l, Color(0.10, 0.12, 0.16, 0.55), 2.0)
		for l in _cracks:
			p.g.draw_polyline(l, Color(0.95, 0.97, 1.0, 0.9), 1.0)


## Steinschlag vor dem Beifahrer: gezackte Strahlen, dazwischen ein paar Querrisse. Die Straße bleibt frei.
static func _make_cracks() -> Array[PackedVector2Array]:
	const ARMS := 9
	var rng := RandomNumberGenerator.new()
	rng.seed = 8086
	var arms: Array[PackedVector2Array] = []
	for i in ARMS:
		var a := TAU * i / ARMS + rng.randf_range(-0.2, 0.2)
		var at := Vector2(212, 38)
		var line := PackedVector2Array([at])
		for k in rng.randi_range(4, 8):
			at += Vector2.from_angle(a + rng.randf_range(-0.45, 0.45)) * rng.randf_range(5.0, 12.0)
			line.append(at)
		arms.append(line)
	var out := arms.duplicate()
	for i in ARMS:
		for k: int in [1, 3]:
			var next := arms[(i + 1) % ARMS]
			if k < arms[i].size() and k < next.size() and rng.randf() < 0.75:
				out.append(PackedVector2Array([arms[i][k], next[k]]))
	return out


# --- Zeichenblatt ------------------------------------------------------------------

func _paint_sheet(p: PixelCanvas) -> void:
	if not is_instance_valid(_car):
		return
	var gear: String = "R" if _car.gear < 0 else ("N" if _car.gear == 0 else str(_car.gear))
	if _shown.Rpm:
		_gauge(p, "Rpm", _car.rpm / 8000.0, 8, [[0.0, "0"], [0.25, "2"], [0.5, "4"], [0.75, "6"], [1.0, "8"]], (float(_car.max_rpm) - 500.0) / 8000.0, gear, "")
	if _shown.Speed:
		_gauge(p, "Speed", _speed / 240.0, 12, [[0.0, "0"], [0.25, "60"], [0.5, "120"], [0.75, "180"], [1.0, "240"]], 2.0, str(roundi(_speed)), "")
	if _shown.Boost:
		_gauge(p, "Boost", clampf(_car.boost, 0.0, 1.0) * 0.8, 4, [], 0.8, "", "BAR", p.BLUE)
	if _shown.Oil:
		_gauge(p, "Oil", _oil, 4, [], 0.85, "", "ÖL")
	if _shown.Volt:
		_gauge(p, "Volt", 0.62 if _car.rpm > 600.0 else 0.45, 4, [], 2.0, "", "V")
	if _shown.Radio:   # malt auch über seine Nachbarn, die anderen kommen danach
		_radio(p)
	for q: Array in [["Pad", _pad], ["Lamps", _lamps], ["Band", _band], ["Lcd", _lcd], ["Nav", _nav], ["Clock", _clock], ["Alt", _altimeter], ["Trip", _trip],
			["Roll", _roll], ["Shift", _shift], ["Compass", _compass], ["Eq", _equalizer], ["Obc", _computer]]:
		if _shown[q[0]]:
			(q[1] as Callable).call(p)
	if _shown.Badge:
		p.text(room.get("badge", ""), SLOTS.Badge.position.x + 1, SLOTS.Badge.position.y + 1, 1, p.WHITE)


func _gauge(p: PixelCanvas, slot: String, f: float, ticks: int, nums: Array, red: float, mid: String, label: String, needle := Color(_dial.needle)) -> void:
	var r: Rect2i = _rects[slot]
	var big := r.size.x > 50           # kleiner passen keine Ziffern auf den Rand
	var speed := slot == "Speed"       # Tempo steht groß in der Mitte wie der Gang
	var c := Vector2(r.position) + Vector2(r.size) * 0.5
	var radius := r.size.x * 0.5 - 1.0
	p.g.draw_circle(c, radius + 0.5, Color(_dial.rim))
	p.g.draw_circle(c, radius - 1.0, Color(_dial.face))
	if red < 1.0:
		p.g.draw_arc(c, radius - 3.5, START + SWEEP * red, START + SWEEP, 20, p.RED, 4.0)
	for i in ticks + 1:
		var d := Vector2.from_angle(START + SWEEP * i / ticks)
		p.line(c + d * (radius - (4.5 if speed else 6.0)), c + d * (radius - 1.5), 2.0 if big else 1.0, Color(_dial.mark))
	for n: Array in (nums if big else []):
		var q := c + Vector2.from_angle(START + SWEEP * float(n[0])) * (radius - (11.0 if speed else 12.0))
		p.text(n[1], roundi(q.x) + (-2 if speed and float(n[0]) > 0.5 else 1), roundi(q.y) - 3, 1, Color(_dial.num), false, 1)
	if label != "":
		p.text(label, roundi(c.x) + 1, roundi(c.y + (radius * 0.42 if radius > 15.0 else 3.0)), 1, Color(_dial.num), false, 1)
	var v := Vector2.from_angle(START + SWEEP * clampf(f, 0.0, 1.03))
	p.line(c - v * radius * 0.15, c + v * (radius - 4.0), 3.0 if big else 2.0, needle)
	if speed and big:                  # breites Fenster: drei Ziffern passen hinein, 60 und 180 bleiben frei
		p.box(c.x - 17, c.y - 4, 35, 16, Color(_dial.hub))
		p.box(c.x - 19, c.y - 3, 39, 13, Color(_dial.hub))
	else:
		p.g.draw_circle(c, radius * (0.47 if speed else 0.36) if mid != "" else 2.5, Color(_dial.hub))
	if mid != "":
		p.text(mid, roundi(c.x) + 1, roundi(c.y) - (6 if big and not speed else 3), 2 if big else 1, Color(_dial.kmh if speed else _dial.gear), false, 1)


## Kassettenradio: Playlist und Lied laufen durch, bei AUX nur der Titel. Was hineinpasst, bleibt stehen
func _radio(p: PixelCanvas) -> void:
	var o := Vector2(SLOTS.Radio.position)
	var amber := Color(room.get("radio", "ff8a1a"))
	var plate := Color(room.get("radio_face", "17181d"))
	p.box(o.x, o.y, 98, 27, plate)
	p.box(o.x + 16, o.y + 3, 66, 12, amber.darkened(0.88))
	var music := Music.of(get_tree())
	var list: String = music.settings.music.drive if music.settings else ""
	var words := "KEINE KASSETTE"
	if list == Music.AUX:
		words = PixelCanvas.plain(music.link.title) if music.sounds("drive") and music.link.title != "" else music.title("drive")
	elif list != "":
		words = "%s: %s" % [Music.LISTS[list].name, music.title("drive")]
	if words != _words:   # Neues steht erst kurz still: neue Kassette = ihr Name, nur neues Lied = dessen Titel
		_read = PixelCanvas.text_width(words.get_slice(" ", 0) + " ", 1) + 1.0 if list == _list and not list in ["", Music.AUX] else 0.0
		_read_wait = 1.8
		_words = words
		_list = list
	var width := PixelCanvas.text_width(words, 1, true)
	var runs := width > RADIO_WIDTH
	width += 10
	var on: bool = music.settings != null and music.sounds("drive")
	var shift := fmod(_read, width) if runs else 0.0
	for k in 2 if runs else 1:
		p.text(words, int(o.x) + 18 + k * width - int(shift), int(o.y) + 6, 1, amber if on else amber.darkened(0.5), false, 0, true)
	p.box(o.x - 160, o.y, 176, 27, plate)   # Ränder der Anzeige decken den Lauftext ab
	p.box(o.x + 82, o.y, 24, 27, plate)
	p.box(o.x + 22, o.y + 17, 54, 8, Color("05050a"))
	for x: float in [34.0, 64.0]:
		var c := o + Vector2(x, 21)
		p.g.draw_circle(c, 3.0, Color("6b7079"))
		var d := Vector2.from_angle(_tape * 3.0 if on else 0.4) * 2.5
		p.line(c - d, c + d, 1.0, p.INK)
	for x: float in [7.0, 90.0]:
		p.g.draw_circle(o + Vector2(x, 13), 5.5, Color("8d929c"))
		p.box(o.x + x, o.y + 8, 2, 5, p.INK)


## Warnlampen zwischen den Uhren: Handbremse, Motor beschädigt, Licht an
func _lamps(p: PixelCanvas) -> void:
	var on := [_car.input_handbrake > 0.5, float(_car.damage.engine) >= 0.3, _car.lights_on()]
	for i in 3:
		var c: Color = [p.RED, p.YELLOW, p.BLUE][i]
		p.box(SLOTS.Lamps.position.x + 1 + i * 9, SLOTS.Lamps.position.y + 1, 8, 6, p.INK)
		p.box(SLOTS.Lamps.position.x + 2 + i * 9, SLOTS.Lamps.position.y + 2, 6, 4, c if on[i] else c.darkened(0.78))


## Schrieb des Beifahrers: die nächsten Ansagen
func _pad(p: PixelCanvas) -> void:
	var o: Vector2i = SLOTS.Pad.position
	p.box(o.x, o.y, 76, 52, Color("e9ebee"))
	p.box(o.x + 37, o.y, 2, 52, Color("a9adb5"))
	for i in 6:
		p.box(o.x + 2, o.y + 6 + i * 8, 72, 1, Color("c5cad3"))
	if not is_instance_valid(_codriver):
		return
	var i := 0
	for u: Dictionary in _codriver.upcoming(6):
		var n: Dictionary = u.note
		var corner := String(n.kind) == "corner"
		var words := "%s%s" % ["R" if int(n.get("dir", 1)) > 0 else "L", "H" if int(n.sev) == 0 else str(n.sev)] if corner else "!"
		p.text(words, o.x + 5 + (i / 3) * 39, o.y + 3 + (i % 3) * 16, 2, Color("d2261a") if corner and int(n.sev) <= 2 or not corner else Color("1f4fd0"))
		i += 1
	for l: Dictionary in _legs(6):
		p.text(l.name, o.x + 5 + (i / 3) * 39, o.y + 3 + (i % 3) * 16, 2, Color("1f4fd0"))
		i += 1


## Freie Fahrt: die nächsten Wegpunkte bis zum Ziel mit Entfernung (m) und Abbiegewinkel (rad, + = rechts), sonst leer
func _legs(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var points := _points()
	if points == null:
		return out
	var from: Vector3 = _track.to_local(_car.global_position)
	var ahead: Vector3 = _track.global_basis.inverse() * -_car.global_basis.z
	for i in range(points.next, mini(points.next + count, _track.gates.size() + 1)):
		var last: bool = i == _track.gates.size()
		var to: Vector3 = (_track.transform_at(_track.finish_dist) if last else _track.gates[i].xf).origin
		var way := to - from
		out.append({"name": "Z" if last else "W%d" % (i + 1), "dist": Vector2(way.x, way.z).length(), "turn": Vector2(ahead.x, ahead.z).angle_to(Vector2(way.x, way.z))})
		from = to
		ahead = way
	return out


## Wegpunkte der freien Fahrt, null = normale Etappe
func _points() -> Node:
	if not is_instance_valid(_track) or not _track.def.has("free"):
		return null
	var main := get_tree().get_first_node_in_group("game_main")
	return main.checkpoints if main else null


# --- Anzeigen, die nur manche Autos haben ----------------------------------------------------

func _ink(key: String) -> Color:
	return Color(_dial[key])


## Bandtacho: waagerechte Skala, roter Zeiger, links der Gang, rechts das Tempo
func _band(p: PixelCanvas) -> void:
	var o := Vector2(SLOTS.Band.position)
	p.box(o.x, o.y, 128, 24, _ink("rim"))
	p.box(o.x + 1, o.y + 1, 126, 22, _ink("face"))
	for i in 25:
		var x := o.x + 10 + i * 4.5
		p.box(x, o.y + 11 - (4 if i % 5 == 0 else 2), 1, 4 if i % 5 == 0 else 2, _ink("mark"))
		if i % 5 == 0:
			p.text(str(i * 8), int(x) + 1, int(o.y) + 13, 1, _ink("num"), false, 1)
	p.box(o.x + 9, o.y + 10, minf(_speed / 200.0, 1.05) * 112.0, 2, p.RED)
	p.box(o.x + 8 + minf(_speed / 200.0, 1.05) * 112.0, o.y + 3, 2, 10, p.RED)


## Digitales Display: Drehzahl als steigende Balken, Tempo groß, Gang, Ladedruck
func _lcd(p: PixelCanvas) -> void:
	var o := Vector2i(SLOTS.Lcd.position)
	p.box(o.x, o.y, 120, 44, _ink("face"))
	var on := _ink("mark")
	var off := on.darkened(0.82)
	var full := float(_car.max_rpm)
	for i in 24:
		var h := 4 + i * 11 / 23
		var lit: bool = _car.rpm > (i + 0.5) / 24.0 * full
		var c := p.RED if i >= 21 else (p.YELLOW if i >= 18 else on)
		p.box(o.x + 3 + i * 3, o.y + 18 - h, 2, h, c if lit else c.darkened(0.82))
	p.text(str(roundi(_speed)), o.x + 63, o.y + 23, 2, _ink("kmh"), false, 2)
	p.text("KMH", o.x + 3, o.y + 30, 1, off.lerp(on, 0.5))
	p.box(o.x + 78, o.y + 3, 1, 38, off)
	var gear: String = "R" if _car.gear < 0 else ("N" if _car.gear == 0 else str(_car.gear))
	p.text(gear, o.x + 100, o.y + 4, 3, _ink("gear"), false, 1)
	for i in 10:
		p.box(o.x + 83 + i * 3, o.y + 31, 2, 5, _ink("needle") if _car.boost > (i + 0.5) / 10.0 else _ink("needle").darkened(0.82))


## Navi: die Straße vor dem Auto, Fahrtrichtung oben. In der freien Fahrt der Weg zum nächsten Wegpunkt
func _nav(p: PixelCanvas) -> void:
	var o := Vector2(SLOTS.Nav.position)
	var c := o + Vector2(29, 34)
	p.box(o.x, o.y, 58, 46, Color(room.get("nav_face", "10231a")))
	for i in 5:
		p.box(o.x, o.y + 4 + i * 10, 58, 1, Color(1, 1, 1, 0.05))
		p.box(o.x + 5 + i * 12, o.y, 1, 46, Color(1, 1, 1, 0.05))
	if _frame % 6 == 0 or _way.is_empty():
		_find_way()
	var last := Vector2.INF
	for q in _way:
		var at := c + q * 0.17
		if last != Vector2.INF and Rect2(o, Vector2(58, 46)).has_point(at) and Rect2(o, Vector2(58, 46)).has_point(last):
			p.g.draw_line(last, at, Color(room.get("nav", "7dffa0")), 2.0)
		last = at
	p.g.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(4, 4), c + Vector2(0, 2), c + Vector2(-4, 4)]), p.YELLOW)


func _find_way() -> void:
	_way.clear()
	if not is_instance_valid(_track):
		return
	var inv := _car.global_transform.affine_inverse()
	var flat := func(q: Vector3) -> Vector2:
		var l: Vector3 = inv * q
		return Vector2(l.x, l.z)
	var points := _points()
	if points:
		_way.append(Vector2.ZERO)
		_way.append((flat.call(_track.to_global(points.goal())) as Vector2).limit_length(190.0))
		return
	var here: Vector3 = _track.to_local(_car.global_position)
	var along: float = _track.nearest(here.x, here.z).along
	for i in range(-4, 24):
		_way.append(flat.call(_track.to_global(_track._point_at(clampf(along + i * 9.0, 0.0, _track.total_length)))))


## Borduhr mit der echten Uhrzeit
func _clock(p: PixelCanvas) -> void:
	var c := Vector2(SLOTS.Clock.position) + Vector2(17, 17)
	p.g.draw_circle(c, 16.5, _ink("rim"))
	p.g.draw_circle(c, 15.0, _ink("face"))
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		p.line(c + d * (10.0 if i % 3 == 0 else 12.0), c + d * 14.0, 1.0, _ink("mark"))
	var now := Time.get_time_dict_from_system()
	var minute: float = now.minute + now.second / 60.0
	p.line(c, c + Vector2.from_angle(TAU * (now.hour % 12 + minute / 60.0) / 12.0 - PI / 2) * 7.0, 2.0, _ink("num"))
	p.line(c, c + Vector2.from_angle(TAU * minute / 60.0 - PI / 2) * 11.0, 1.5, _ink("num"))
	p.line(c, c + Vector2.from_angle(TAU * now.second / 60.0 - PI / 2) * 12.0, 1.0, p.RED)


## Höhenmesser: ein Umlauf sind 200 m
func _altimeter(p: PixelCanvas) -> void:
	var c := Vector2(SLOTS.Alt.position) + Vector2(17, 17)
	var h := _car.global_position.y
	p.g.draw_circle(c, 16.5, _ink("rim"))
	p.g.draw_circle(c, 15.0, _ink("face"))
	for i in 10:
		var d := Vector2.from_angle(TAU * i / 10.0 - PI / 2)
		p.line(c + d * 11.5, c + d * 14.0, 1.0, _ink("mark"))
	p.text(str(roundi(h)), int(c.x) + 1, int(c.y) + 3, 1, _ink("num"), false, 1)
	p.line(c, c + Vector2.from_angle(TAU * h / 200.0 - PI / 2) * 12.0, 1.5, _ink("needle"))
	p.g.draw_circle(c, 2.0, _ink("hub"))


## Wegmesser mit Leuchtziffern: gefahrene Strecke und Zeit
func _trip(p: PixelCanvas) -> void:
	var o := Vector2i(SLOTS.Trip.position)
	var c := Color(room.get("trip", "ff3a2a"))
	p.box(o.x, o.y, 72, 26, Color("0a0506"))
	p.text("%.2f" % (_far / 1000.0), o.x + 68, o.y + 3, 1, c, false, 2)
	p.text("KM", o.x + 4, o.y + 3, 1, c.darkened(0.5))
	var timer := get_tree().get_first_node_in_group("stage_timer")
	var t: float = timer.total_ticks() / float(Engine.physics_ticks_per_second) if timer else 0.0
	p.text("%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)], o.x + 68, o.y + 15, 1, c, false, 2)
	p.text("T", o.x + 4, o.y + 15, 1, c.darkened(0.5))


## Roadbook: Papierrolle mit Pfeil und Entfernung je Kurve, in der freien Fahrt je Wegpunkt in Kilometern
func _roll(p: PixelCanvas) -> void:
	var o := Vector2i(SLOTS.Roll.position)
	p.box(o.x, o.y, 36, 42, Color("dfe3e6"))
	var i := 0
	for u: Dictionary in (_codriver.upcoming(3) if is_instance_valid(_codriver) else []):
		var y := o.y + 1 + i * 14
		var n: Dictionary = u.note
		p.box(o.x, y + 12, 36, 1, Color("8d929c"))
		p.text("%d" % mini(roundi(float(u.dist) / 10.0) * 10, 990), o.x + 19, y + 3, 1, p.INK, false, 2)
		if String(n.kind) == "corner":
			var s := 1.0 if int(n.get("dir", 1)) > 0 else -1.0
			var at := Vector2(o.x + 28, y + 6)
			var c := Color("d2261a") if int(n.sev) <= 2 else p.INK
			p.line(at + Vector2(0, 5), at, 2.0, c)
			p.line(at, at + Vector2(s * 5, -1 - int(n.sev) * 0.7), 2.0, c)
			p.box(at.x + s * 5 - 1, at.y - 2 - roundi(int(n.sev) * 0.7), 3, 3, c)
		else:
			p.text("!", o.x + 28, y + 3, 1, Color("d2261a"), false, 1)
		i += 1
	for l: Dictionary in _legs(3):
		var y := o.y + 1 + i * 14
		var at := Vector2(o.x + 28, y + 6)
		var d := Vector2.UP.rotated(l.turn)
		p.box(o.x, y + 12, 36, 1, Color("8d929c"))
		p.text("%.1f" % (float(l.dist) / 1000.0), o.x + 19, y + 3, 1, p.INK, false, 2)
		p.line(at - d * 5.0, at + d * 4.0, 2.0, p.INK)
		for e: float in [-1.0, 1.0]:
			p.line(at + d * 5.0, at + d * 1.5 + d.orthogonal() * e * 3.5, 1.5, p.INK)
		i += 1


## Schaltlampen: füllen sich zur Höchstdrehzahl hin, am Ende blinkt alles
func _shift(p: PixelCanvas) -> void:
	var o := Vector2(SLOTS.Shift.position)
	var f: float = _car.rpm / float(_car.max_rpm)
	var flash: bool = f > 0.955 and fmod(_tape, 0.12) < 0.06
	for i in 8:
		var c: Color = p.GREEN if i < 3 else (p.YELLOW if i < 6 else p.RED)
		var lit: bool = f > 0.62 + i * 0.042
		p.g.draw_circle(o + Vector2(4 + i * 8, 3.5), 3.0, c if lit and not flash else c.darkened(0.8))


## Trommelkompass
func _compass(p: PixelCanvas) -> void:
	var o := Vector2i(SLOTS.Compass.position)
	var turn := rad_to_deg(atan2(-_car.global_basis.z.x, _car.global_basis.z.z))   # 0 = Norden (-Z)
	p.box(o.x, o.y, 46, 12, Color("e4e7ea"))
	for i in 24:
		var x := wrapf(i * 15.0 - turn, -180.0, 180.0) * 0.4 + 23.0
		if x < 3.0 or x > 43.0:
			continue
		if i % 6 == 0:
			p.text(["N", "O", "S", "W"][i / 6], o.x + roundi(x) + 1, o.y + 2, 1, Color("d2261a") if i == 0 else p.INK, false, 1)
		else:
			p.box(o.x + roundi(x), o.y + 7, 1, 4, p.INK)
	p.box(o.x + 23, o.y, 1, 12, p.RED)


## Tanzende Balken zur Musik
func _equalizer(p: PixelCanvas) -> void:
	var o := Vector2(SLOTS.Eq.position)
	var bus := AudioServer.get_bus_index("Music")
	var loud := clampf(db_to_linear(AudioServer.get_bus_peak_volume_left_db(bus, 0)) * 2.2, 0.0, 1.0) if bus >= 0 else 0.0
	for i in 8:
		var to := loud * (0.55 + 0.45 * sin(_tape * (5.0 + i * 1.7) + i * 2.1))
		_bars[i] = maxf(to, _bars[i] - 0.05)
		for k in 5:
			var c := Color(room.get("eq", "35e6ff")).lerp(Color(room.get("eq_top", "ff3fb4")), k / 4.0)
			p.box(o.x + 1 + i * 7.4, o.y + 16 - k * 4, 6, 3, c if _bars[i] * 5.0 > k + 0.3 else c.darkened(0.82))


## Bordcomputer: Uhrzeit und Außentemperatur
func _computer(p: PixelCanvas) -> void:
	var o := Vector2i(SLOTS.Obc.position)
	const COLD := {"winter": -6, "sturm": -11, "wehen": -9, "polar": -17, "sommer": 24, "regen": 12, "nebel": 7, "nacht": 9, "sternnacht": 4, "hafennacht": 15, "kirschabend": 17, "sandsturm": 38, "nachtsturm": 16,
		"klar": -8, "abend": -12, "hitze": 44, "abendrot": 31, "gewitter": 19, "einbruch": 0}
	p.box(o.x, o.y, 62, 12, Color("1c0d04"))
	var now := Time.get_time_dict_from_system()
	p.text("%02d:%02d" % [now.hour, now.minute], o.x + 2, o.y + 3, 1, _ink("mark"))
	p.text("%+d C" % int(COLD.get(Stages.condition, 18)), o.x + 61, o.y + 3, 1, _ink("mark"), false, 2)
