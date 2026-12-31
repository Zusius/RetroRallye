class_name ChaseCamera
extends Camera3D
## Kamera fuer Group P: Verfolger (Standard), Motorhaube, Cockpit.
##
## Findet das Auto ueber die Gruppe "player_car". Wechsel der Modi ueber die
## Action "camera_toggle" (zyklisch).
##
## Timing-Entscheidung: Die Kamera wird in _physics_process aktualisiert, NICHT
## in _process. Das Auto (RigidBody3D) bewegt sich nur in 120-Hz-Physik-Ticks;
## Godot uebernimmt seine Transform zu Beginn jedes Ticks (flush) und rendert
## genau diesen Stand. Rechnet die Kamera im selben Tick aus demselben Stand,
## stehen Auto und Kamera immer exakt zueinander - das Auto ruckelt im Bild
## nicht, egal ob 60, 120 oder 144 Hz Bildrate. Eine eigene Interpolation in
## _process wuerde dagegen das (nicht interpolierte) Auto gegen die Kamera
## zittern lassen. Wird spaeter physics/common/physics_interpolation aktiviert,
## interpoliert Godot eine in _physics_process bewegte Camera3D automatisch
## mit - der Code bleibt dann richtig.
##
## Alle Glaettungen sind framerate-unabhaengig: alpha = 1 - exp(-k * delta).

signal mode_changed(mode: int)

enum Mode { CHASE, HOOD, COCKPIT }

const Cockpit := preload("res://scripts/car/cockpit.gd")
const MODE_NAMES := ["Verfolger", "Motorhaube", "Cockpit"]

@export var mode: Mode = Mode.CHASE

@export_group("Verfolger")
## Abstand hinter dem Auto (m).
@export var chase_distance: float = 6.0
## Hoehe ueber dem Auto-Ursprung (m).
@export var chase_height: float = 2.2
## Hoehe des Blickpunkts ueber dem Auto (m).
@export var chase_look_height: float = 0.9
## So weit vor das Auto wird geschaut (m).
@export var chase_look_ahead: float = 3.0
## 0 = immer hinter der Fahrzeugnase, 1 = komplett hinter der Bewegungsrichtung.
@export_range(0.0, 1.0) var drift_velocity_follow: float = 0.6
## Ab diesem Tempo (m/s) beginnt das Mitgehen mit der Bewegungsrichtung (voll ab dem Doppelten).
@export var drift_follow_min_speed: float = 3.0
## Daempfung der Blickrichtung um die Hochachse (1/s). Kleiner = traeger.
@export var yaw_damping: float = 5.0
## Daempfung der Position (1/s).
@export var position_damping: float = 12.0
## Maximaler Positions-Nachlauf (m), damit die Kamera bei Vollgas nicht abreisst.
@export var max_position_lag: float = 2.5
## Daempfung des Blickpunkts (1/s).
@export var look_damping: float = 14.0
## Basis-FOV im Verfolgermodus.
@export var chase_fov: float = 70.0
## Zusaetzliche Grad FOV bei fov_speed_ref_kmh.
@export var fov_speed_gain: float = 10.0
@export var fov_speed_ref_kmh: float = 160.0
@export var fov_damping: float = 3.0

@export_group("Kollision")
@export var collision_enabled: bool = true
@export_flags_3d_physics var collision_mask: int = 1
## Abstand zur getroffenen Flaeche (m).
@export var collision_margin: float = 0.3
## Naeher als das wird die Kamera nie an den Drehpunkt gezogen (m).
@export var collision_min_distance: float = 1.2
## Wie schnell die Kamera nach einem Hindernis wieder zuruecklaeuft (1/s).
@export var collision_release_damping: float = 4.0

@export_group("Motorhaube")
## Kameraposition relativ zum Auto (Vorwaerts = -Z).
@export var hood_offset: Vector3 = Vector3(0.0, 1.05, -0.6)
## Blickpunkt relativ zum Auto.
@export var hood_look_offset: Vector3 = Vector3(0.0, 0.95, -20.0)
@export var hood_fov: float = 75.0

@export_group("Cockpit")
## Fahrerposition relativ zum Auto (Linkslenker: -X).
@export var cockpit_offset: Vector3 = Vector3(-0.35, 1.0, 0.15)
@export var cockpit_look_offset: Vector3 = Vector3(-0.35, 0.95, -20.0)
@export var cockpit_fov: float = 72.0
## Autos mit Innenraum: so weit schaut der Kopf im Drift dorthin, wo es hingeht (Anteil am Driftwinkel, Grenze in Grad).
@export_range(0.0, 1.0) var head_drift_look: float = 0.45
@export var head_drift_max_deg: float = 26.0
## Nicken und Wanken des Autos gleicht der Kopf kurz aus (größter Winkel in Grad, Rücklauf 1/s).
@export var head_level_max_deg: float = 3.0
@export var head_level_return: float = 7.0
## Federung des Kopfes: Weg je m/s² (m), Grenze (m), Steifigkeit und Dämpfung.
@export var head_give: float = 0.0011
@export var head_max: float = 0.03
@export var head_stiffness: float = 260.0
@export var head_damping: float = 22.0
## Blick leicht nach unten, dann passen Straße und Uhren ins Bild (Grad).
@export var head_pitch_deg: float = -2.6

@export_group("Sprung")
## Springt das Auto in einem Tick weiter als das (m), wird sofort gesnappt.
@export var snap_distance: float = 12.0

var _target: Node3D
var _initialized := false
var _last_target_pos := Vector3.ZERO
var _yaw := 0.0
var _anchor := Vector3.ZERO
var _look := Vector3.ZERO
var _col_dist := INF
var _head := Vector3.ZERO          ## Auslenkung des Kopfes im Auto (m)
var _head_v := Vector3.ZERO
var _head_tilt := Vector2.ZERO     ## Ausgleich von Nicken und Wanken (rad)
var _head_yaw := 0.0
var _head_vel := Vector3.ZERO
## Anzahl Snaps seit Start (fuer Tests/Debug).
var snap_count := 0


func _ready() -> void:
	add_to_group("chase_camera")
	current = true


func get_mode_name() -> String:
	return MODE_NAMES[mode]


## Naechster Modus: Verfolger -> Motorhaube -> Cockpit -> Verfolger.
func cycle_mode() -> void:
	set_mode(((mode as int) + 1) % MODE_NAMES.size())


func set_mode(m: int) -> void:
	mode = clampi(m, 0, MODE_NAMES.size() - 1) as Mode
	# Beim Wechsel neu aufsetzen, damit die Verfolgerkamera nicht aus dem Cockpit "herausfliegt".
	_initialized = false
	mode_changed.emit(mode)


## Setzt alle Glaettungen sofort auf den Zielzustand (z. B. nach einem Teleport).
func snap() -> void:
	_initialized = false


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("camera_toggle"):
		cycle_mode()

	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player_car") as Node3D
		_initialized = false
		if _target == null:
			return

	var car_xf := _target.global_transform.orthonormalized()
	var car_pos := car_xf.origin
	if not car_pos.is_finite():
		return

	var velocity := Vector3.ZERO
	var snapped := false
	if not _initialized or car_pos.distance_to(_last_target_pos) > snap_distance:
		_do_snap(car_xf)
		snapped = true
	elif delta > 0.0:
		velocity = (car_pos - _last_target_pos) / delta
	_last_target_pos = car_pos

	var inside := mode == Mode.COCKPIT and is_current() and _target.has_method("set_cockpit")
	if _target.has_method("set_cockpit"):
		_target.set_cockpit(inside)
	inside = inside and _target.in_cockpit()
	cull_mask = 0xFFFFF & ~Cockpit.OUTSIDE if inside else 0xFFFFF
	match mode:
		Mode.CHASE:
			_update_chase(car_xf, velocity, delta)
		Mode.HOOD:
			_update_attached(car_xf, hood_offset, hood_look_offset)
			fov = hood_fov
		Mode.COCKPIT when inside:
			_update_head(car_xf, snapped, delta)
		Mode.COCKPIT:
			_update_attached(car_xf, cockpit_offset, cockpit_look_offset)
			fov = cockpit_fov

	if snapped:
		reset_physics_interpolation()


func _do_snap(car_xf: Transform3D) -> void:
	_yaw = _yaw_from_dir(_flat_forward(car_xf))
	var heading := _dir_from_yaw(_yaw)
	_anchor = car_xf.origin
	_look = car_xf.origin + heading * chase_look_ahead + Vector3.UP * chase_look_height
	_col_dist = INF
	fov = chase_fov
	_initialized = true
	snap_count += 1


func _update_chase(car_xf: Transform3D, velocity: Vector3, delta: float) -> void:
	var car_pos := car_xf.origin
	var fwd := _flat_forward(car_xf)

	# Zielrichtung: Mischung aus Fahrzeugnase und Bewegungsrichtung (Drift).
	var dir := fwd
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var spd := hvel.length()
	if spd > 0.1 and drift_follow_min_speed > 0.0:
		var vdir := hvel / spd
		var speed_w := clampf((spd - drift_follow_min_speed) / drift_follow_min_speed, 0.0, 1.0)
		# Rueckwaertsfahrt: nicht umdrehen, nur bei Bewegung grob nach vorne mitgehen.
		var fwd_w := smoothstep(-0.1, 0.4, fwd.dot(vdir))
		var w := drift_velocity_follow * speed_w * fwd_w
		dir = fwd.lerp(vdir, w)
		if dir.length_squared() < 1e-4:
			dir = fwd
		dir = dir.normalized()

	_yaw = lerp_angle(_yaw, _yaw_from_dir(dir), _alpha(yaw_damping, delta))
	var heading := _dir_from_yaw(_yaw)

	# Ankerpunkt (gedaempfte Autoposition) mit begrenztem Nachlauf.
	_anchor = _anchor.lerp(car_pos, _alpha(position_damping, delta))
	var lag := car_pos - _anchor
	if lag.length() > max_position_lag:
		_anchor = car_pos - lag.normalized() * max_position_lag

	var desired := _anchor - heading * chase_distance + Vector3.UP * chase_height

	# Blickpunkt getrennt geglaettet.
	var look_target := car_pos + heading * chase_look_ahead + Vector3.UP * chase_look_height
	_look = _look.lerp(look_target, _alpha(look_damping, delta))
	var look_lag := look_target - _look
	if look_lag.length() > max_position_lag:
		_look = look_target - look_lag.normalized() * max_position_lag

	# Kollisionsvermeidung: Strahl vom Drehpunkt am Auto zur Wunschposition.
	var pivot := car_pos + Vector3.UP * chase_look_height
	var to_cam := desired - pivot
	var full := to_cam.length()
	var cam_pos := desired
	if full > 0.001:
		var target_dist := full
		if collision_enabled:
			var hit := _raycast(pivot, desired)
			if not hit.is_empty():
				var hit_dist: float = pivot.distance_to(hit.position) - collision_margin
				target_dist = clampf(hit_dist, minf(collision_min_distance, full), full)
		if target_dist < _col_dist:
			_col_dist = target_dist  # sofort vorziehen
		else:
			_col_dist = lerpf(_col_dist, target_dist, _alpha(collision_release_damping, delta))
		_col_dist = minf(_col_dist, full)
		cam_pos = pivot + to_cam / full * _col_dist

	global_position = cam_pos
	if cam_pos.distance_squared_to(_look) > 1e-4:
		look_at(_look, Vector3.UP)

	# FOV steigt mit dem Tempo.
	var kmh := spd * 3.6
	if "speed_kmh" in _target:
		kmh = absf(float(_target.get("speed_kmh")))
	var fov_target := chase_fov + fov_speed_gain * clampf(kmh / maxf(fov_speed_ref_kmh, 1.0), 0.0, 1.0)
	fov = lerpf(fov, fov_target, _alpha(fov_damping, delta))


func _update_attached(car_xf: Transform3D, offset: Vector3, look_offset: Vector3) -> void:
	if _target.has_method("eye_lift"):
		offset.y += _target.eye_lift()
		look_offset.y += _target.eye_lift()
	var look_dir := look_offset - offset
	if look_dir.length_squared() < 1e-6:
		look_dir = Vector3.FORWARD
	var local := Transform3D(Basis.looking_at(look_dir, Vector3.UP), offset)
	global_transform = car_xf * local


## Fahrersitz: Kopf federt mit, gleicht Nicken und Wanken etwas aus und schaut im Drift dorthin, wo es hingeht
func _update_head(car_xf: Transform3D, snapped: bool, delta: float) -> void:
	var room: Dictionary = _target.cockpit_room()
	fov = room.fov
	var body := _target as RigidBody3D
	var inv := car_xf.basis.inverse()
	var vel := body.linear_velocity
	if snapped:
		_head = Vector3.ZERO
		_head_v = Vector3.ZERO
		_head_tilt = Vector2.ZERO
		_head_yaw = 0.0
	elif delta > 0.0:
		var acc := (inv * (vel - _head_vel) / delta).limit_length(60.0)
		_head_v += (-acc * head_give * head_stiffness - _head * head_stiffness - _head_v * head_damping) * delta
		_head = (_head + _head_v * delta).limit_length(head_max)
		var spin := inv * body.angular_velocity
		var top := deg_to_rad(head_level_max_deg)
		_head_tilt = ((_head_tilt - Vector2(spin.x, spin.z) * delta) * exp(-head_level_return * delta)).clamp(Vector2(-top, -top), Vector2(top, top))
		var local := inv * vel
		var slip := atan2(-local.x, -local.z) if -local.z > 4.0 else 0.0
		var most := deg_to_rad(head_drift_max_deg)
		_head_yaw = lerpf(_head_yaw, clampf(slip * head_drift_look, -most, most), _alpha(5.0, delta))
	_head_vel = vel
	var look := Basis(Vector3.UP, _head_yaw) * Basis(Vector3.RIGHT, deg_to_rad(head_pitch_deg) + _head_tilt.x) * Basis(Vector3.BACK, _head_tilt.y)
	global_transform = car_xf * Transform3D(look, (room.eye as Vector3) + _head)


func _raycast(from: Vector3, to: Vector3) -> Dictionary:
	var world := get_world_3d()
	if world == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, to, collision_mask)
	if _target is CollisionObject3D:
		q.exclude = [(_target as CollisionObject3D).get_rid()]
	return world.direct_space_state.intersect_ray(q)


func _flat_forward(xf: Transform3D) -> Vector3:
	var f := -xf.basis.z
	f.y = 0.0
	if f.length_squared() < 1e-4:
		# Auto steht senkrecht (Ueberschlag): letzte Richtung behalten.
		return _dir_from_yaw(_yaw)
	return f.normalized()


## Yaw so definiert, dass yaw = 0 nach -Z schaut (wie rotation.y).
func _yaw_from_dir(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _dir_from_yaw(y: float) -> Vector3:
	return Vector3(-sin(y), 0.0, -cos(y))


func _alpha(k: float, delta: float) -> float:
	return 1.0 - exp(-k * delta)
