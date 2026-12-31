class_name Haptics
extends Node
## Controller-Rückmeldung (DualSense, Xbox u. a. über SDL):
## Vibration für Untergrund, Drift, Drehzahlbegrenzer und Treffer,
## Lightbar-Farbe nach Drehzahl, Widerstand in den Triggern des PS5-Controllers (triggers.gd). Liest das Auto nur über die Gruppe
## "player_car" und optionale Felder (rpm, is_drifting) defensiv.

const Triggers := preload("res://scripts/core/triggers.gd")

@export_group("Allgemein")
@export var enabled := true
## Gesamtstärke 0..1 (später als Option im Menü).
@export_range(0.0, 1.0) var intensity := 0.5
@export var lightbar_enabled := true

@export_group("Untergrund (schwacher Motor)")
## Grundrauschen pro Untergrund bei Referenztempo.
@export var surface_rumble := {"gravel": 0.10, "mud": 0.06, "snow": 0.03,
	"asphalt": 0.02, "asphalt_wet": 0.02, "gravel_wet": 0.09, "mud_wet": 0.06,
	"sand": 0.05, "sand_wet": 0.05, "cobble": 0.13, "cobble_wet": 0.12, "planks": 0.11, "planks_wet": 0.10, "ice": 0.02, "ash": 0.09,
	"piste": 0.07, "fels": 0.11, "salz": 0.03, "tiefsand": 0.06,
	"snow_storm": 0.03, "snow_deep": 0.06, "gravel_snow": 0.08, "mud_snow": 0.06}
## Tempo, bei dem das Untergrundrauschen voll ist.
@export var surface_full_speed_kmh := 120.0

@export_group("Drift und Motor")
@export_range(0.0, 1.0) var drift_rumble := 0.06
@export var rpm_limiter_start := 0.93  ## Anteil von max_rpm
@export_range(0.0, 1.0) var limiter_rumble := 0.10

@export_group("Treffer (starker Motor)")
## Geschwindigkeitsänderung pro Physik-Tick (m/s), ab der ein Treffer zählt.
@export var impact_threshold := 3.0
## Geschwindigkeitsänderung, die volle Stärke ergibt.
@export var impact_full := 15.0
@export var impact_duration := 0.18

@export_group("Lightbar")
@export var light_idle := Color(1.0, 0.45, 0.0)   ## Group-P-Orange
@export var light_mid := Color(1.0, 0.85, 0.0)
@export var light_high := Color(1.0, 0.05, 0.05)

const TELEPORT_DISTANCE := 5.0  ## Sprung pro Tick, der als Zurücksetzen gilt
const FALLBACK_MAX_RPM := 7500.0
## Jeder Befehl geht als eigenes Paket an den Controller. Reißt die Verbindung ab, wartet
## Windows auf jedes noch offene Paket; deshalb nur bei echter Änderung und nicht je Tick senden.
const SEND_MIN := 0.08             ## Mindestabstand (s), harte Treffer gehen sofort raus
const SEND_KEEP := 0.35            ## so oft wird ein gleichbleibender Effekt erneuert
const SEND_LENGTH := 0.5
const LIGHT_MIN := 0.15

var _device := -1
var _last_velocity := Vector3.ZERO
var _last_position := Vector3.ZERO
var _has_last := false
var _impact_strength := 0.0
var _impact_time_left := 0.0
var _last_light := Color.BLACK
var _sent := Vector2.ZERO          ## zuletzt gesendet: schwacher, starker Motor
var _since := 1.0
var _light_since := 1.0
var _pulling := false              ## Trigger geben gerade Widerstand


func _ready() -> void:
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		_device = pads[0]
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	Triggers.warm_up()


func _exit_tree() -> void:
	Triggers.off()
	if _device >= 0:
		Input.stop_joy_vibration(_device)


func _input(event: InputEvent) -> void:
	# Der zuletzt benutzte Controller bekommt die Rückmeldung.
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event.device != _device:
			_sent = Vector2.ZERO
		_device = event.device


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	Triggers.pads_changed()
	if connected and _device < 0:
		_device = device
	elif not connected and device == _device:
		var pads := Input.get_connected_joypads()
		_device = pads[0] if not pads.is_empty() else -1
		_sent = Vector2.ZERO
		_last_light = Color.BLACK


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _device >= 0:
		_send(0.0, 0.0)
		Triggers.off()


func _send(weak: float, strong: float) -> void:
	var want := Vector2(weak, strong)
	if want.x < 0.01 and want.y < 0.01:
		if _sent != Vector2.ZERO:
			_sent = Vector2.ZERO
			Input.stop_joy_vibration(_device)
		return
	var hit := strong > _sent.y + 0.08
	var changed := absf(want.x - _sent.x) > 0.02 or absf(want.y - _sent.y) > 0.02
	if hit or (changed and _since >= SEND_MIN) or _since >= SEND_KEEP:
		_sent = want
		_since = 0.0
		Input.start_joy_vibration(_device, weak, strong, SEND_LENGTH)


func _physics_process(delta: float) -> void:
	_since += delta
	_light_since += delta
	var car := get_tree().get_first_node_in_group("player_car") as RigidBody3D
	if car == null or _device < 0 or not enabled:
		if _device >= 0:
			_send(0.0, 0.0)
		_has_last = false
		return

	_detect_impact(car)
	_impact_time_left = maxf(_impact_time_left - delta, 0.0)

	var speed_kmh: float = car.get("speed_kmh") if "speed_kmh" in car else car.linear_velocity.length() * 3.6
	var surface: String = car.get("current_surface") if "current_surface" in car else "gravel"
	var rpm_ratio := _rpm_ratio(car)
	var on_ground := _is_on_ground(car)

	# Schwacher Motor: feines Rauschen (Untergrund, Drift, Begrenzer).
	var weak := 0.0
	if on_ground:
		weak += float(surface_rumble.get(surface, 0.15)) * clampf(speed_kmh / surface_full_speed_kmh, 0.0, 1.0)
		if "is_drifting" in car and car.get("is_drifting"):
			weak += drift_rumble
	if rpm_ratio >= rpm_limiter_start:
		# Pulsierend, damit der Begrenzer "stottert".
		weak += limiter_rumble * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.06))

	# Starker Motor: Treffer, abklingend; im Matsch zusätzlich dumpfes Wühlen.
	var strong := 0.0
	if _impact_time_left > 0.0:
		strong = _impact_strength * (_impact_time_left / impact_duration)
	if on_ground and surface.begins_with("mud"):
		strong += 0.02 * clampf(speed_kmh / surface_full_speed_kmh, 0.0, 1.0)

	weak = clampf(weak * intensity, 0.0, 1.0)
	strong = clampf(strong * intensity, 0.0, 1.0)
	_send(weak, strong)
	if car.get("use_player_input"):
		_pulling = true
		Triggers.drive(car, _sent.x, _sent.y)
	elif _pulling:   # nur einmal, im Menü probiert man sie auf der Seite STEUERUNG aus
		_pulling = false
		Triggers.off(_sent.x, _sent.y)

	_update_light(rpm_ratio)


func _detect_impact(car: RigidBody3D) -> void:
	var v := car.linear_velocity
	var p := car.global_position
	if _has_last:
		if p.distance_to(_last_position) > TELEPORT_DISTANCE:
			pass  # Zurückgesetzt: kein Treffer.
		else:
			var dv := (v - _last_velocity).length()
			if dv > impact_threshold:
				var s := clampf((dv - impact_threshold) / (impact_full - impact_threshold), 0.1, 1.0)
				if s >= _impact_strength * (_impact_time_left / impact_duration):
					_impact_strength = s
					_impact_time_left = impact_duration
	_last_velocity = v
	_last_position = p
	_has_last = true


func _rpm_ratio(car: Node) -> float:
	if not "rpm" in car:
		return 0.0
	var max_rpm: float = car.get("max_rpm") if "max_rpm" in car else FALLBACK_MAX_RPM
	return clampf(float(car.get("rpm")) / maxf(max_rpm, 1.0), 0.0, 1.0)


func _is_on_ground(car: RigidBody3D) -> bool:
	# Bevorzugt eine Angabe des Autos, sonst ein kurzer Strahl nach unten.
	if "is_grounded" in car:
		return car.get("is_grounded")
	var space := car.get_world_3d().direct_space_state
	var from := car.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.5, 1)
	q.exclude = [car.get_rid()]
	return not space.intersect_ray(q).is_empty()


func _update_light(rpm_ratio: float) -> void:
	if not lightbar_enabled or _light_since < LIGHT_MIN or not Input.has_joy_light(_device):
		return
	var c: Color
	if rpm_ratio < 0.6:
		c = light_idle
	elif rpm_ratio < 0.85:
		c = light_idle.lerp(light_mid, (rpm_ratio - 0.6) / 0.25)
	else:
		c = light_mid.lerp(light_high, clampf((rpm_ratio - 0.85) / 0.1, 0.0, 1.0))
	if rpm_ratio >= rpm_limiter_start and Time.get_ticks_msec() % 400 < 200:
		c = Color.WHITE  # Schaltblitz
	if absf(c.r - _last_light.r) + absf(c.g - _last_light.g) + absf(c.b - _last_light.b) > 0.1:
		_light_since = 0.0
		Input.set_joy_light(_device, c)
		_last_light = c
