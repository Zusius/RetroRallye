class_name CarAudioState
extends RefCounted
## Momentaufnahme der Fahrzeugwerte, die die Klang-Synthese braucht.
## CarAudio füllt sie jedes Frame defensiv aus dem Auto (read_from), das
## Offline-Testskript setzt die Felder direkt. Die Synth-Klassen lesen nur hier.

var speed_kmh := 0.0
var rpm := 1000.0
var max_rpm := 7500.0
var gear := 1
var boost := 0.0
var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var surface := "gravel"
var drifting := false
var slip_angle_deg := 0.0
var grounded := true
var wheels_on_ground := 4
var misfiring := false
var engine_damage := 0.0
var body_damage := 0.0
## Vertikalgeschwindigkeit (m/s), für die Stärke des Aufsetzers.
var vel_y := 0.0
## 0..1 Entlangschrammen an Wand/Leitplanke (von CarAudio aus collided-Folgen).
var scrape := 0.0


## Liest alle bekannten Felder defensiv ("x" in car), fehlende bleiben stehen.
func read_from(car: Object) -> void:
	if car == null:
		return
	if "speed_kmh" in car: speed_kmh = float(car.speed_kmh)
	if "rpm" in car: rpm = float(car.rpm)
	if "max_rpm" in car: max_rpm = maxf(float(car.max_rpm), 2000.0)
	if "engine_tone" in car:   # kleiner Motor klingt heller
		rpm *= float(car.engine_tone)
		max_rpm *= float(car.engine_tone)
	if "gear" in car: gear = int(car.gear)
	if "boost" in car: boost = float(car.boost)
	if "input_throttle" in car: throttle = float(car.input_throttle)
	if "input_brake" in car: brake = float(car.input_brake)
	if "input_handbrake" in car: handbrake = float(car.input_handbrake)
	if "current_surface" in car: surface = String(car.current_surface)
	if "is_drifting" in car: drifting = bool(car.is_drifting)
	if "slip_angle_deg" in car: slip_angle_deg = float(car.slip_angle_deg)
	if "is_grounded" in car: grounded = bool(car.is_grounded)
	if "wheels_on_ground" in car: wheels_on_ground = int(car.wheels_on_ground)
	if "is_misfiring" in car: misfiring = bool(car.is_misfiring)
	if "damage" in car and car.damage is Dictionary:
		engine_damage = float(car.damage.get("engine", 0.0))
		body_damage = float(car.damage.get("body", 0.0))
	if "linear_velocity" in car: vel_y = float(car.linear_velocity.y)
