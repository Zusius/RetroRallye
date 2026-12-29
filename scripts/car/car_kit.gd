extends RefCounted
## Autos, Tuning und Reifen der Karriere als Daten. values() macht daraus die Fahrwerte, die
## car.gd in set_kit() übernimmt. Ein leeres Kit ist der Falke im Serienzustand: Damit fahren
## Zeitjagd, Rallye, Daily und Bestenliste, dort ändert sich hier nichts.
##
## Kit: {car, levels: Teil -> 1..3, tires: Reifensorte, look: siehe car_look.gd}

const CARS := {
	"wiesel": {"title": "WIESEL", "price": 0, "scene": "res://scenes/car/wiesel.scn", "cost": 1.0,
		"text": ["LEICHT UND GIFTIG,", "DREHT WILLIG EIN"], "bars": [3, 6, 4, 4, 4]},
	"falke": {"title": "FALKE B8", "price": 18000, "scene": "res://scenes/car/falke_b8.scn", "cost": 1.6,
		"text": ["VIEL DRUCK, RUHIG", "BEI HOHEM TEMPO"], "bars": [6, 4, 5, 5, 5]},
}
const BARS := ["LEISTUNG", "ANSPRECHEN", "GRIP", "BREMSEN", "HALTBAR"]
const BAR_MAX := 10
const MAX_LEVEL := 3

## price und bars je Stufe 2 und 3; bars = Änderung gegenüber der Stufe davor, in der Reihenfolge von BARS
const PARTS := {
	"motor": {"title": "MOTOR", "price": [2400, 5200], "text": ["MEHR KRAFT,", "GEHT EHER KAPUTT"], "bars": [[1, 0, 0, 0, -1], [1, 0, 0, 0, -1]]},
	"turbo": {"title": "TURBO", "price": [2000, 4800], "text": ["MEHR DRUCK,", "GRÖSSERES LOCH"], "bars": [[1, -1, 0, 0, 0], [1, -1, 0, 0, 0]]},
	"gears": {"title": "GETRIEBE", "price": [1400, 3400], "text": ["SCHALTET SCHNELLER,", "OBENRUM KÜRZER"], "bars": [[0, 1, 0, 0, 0], [0, 1, 0, 0, 0]]},
	"chassis": {"title": "FAHRWERK", "price": [1600, 3800], "text": ["VERTRÄGT SPRÜNGE,", "HECK WIRD LEBHAFTER"], "bars": [[0, 0, 0, 0, 1], [0, 0, 1, 0, 1]]},
	"brakes": {"title": "BREMSEN", "price": [1000, 2600], "text": ["KÜRZERER BREMSWEG,", "HECK WIRD LEICHTER"], "bars": [[0, 0, 0, 1, 0], [0, 0, 0, 1, 0]]},
	"rubber": {"title": "REIFEN", "price": [1200, 3000], "text": ["MEHR GRIP, REISST", "ABER PLÖTZLICHER AB"], "bars": [[0, 0, 1, 0, 0], [0, 0, 1, 0, 0]]},
}

## Reifensorten: Grip gegenüber dem Serienreifen je Untergrund
const TIRES := {
	"schotter": {"title": "SCHOTTER", "text": "KANN ALLES EIN BISSCHEN",
		"grip": {"gravel": 1.03, "gravel_wet": 1.02, "mud": 0.97, "mud_wet": 0.96, "asphalt": 0.97, "asphalt_wet": 0.97}},
	"matsch": {"title": "MATSCH", "text": "GROBE STOLLEN FÜR MATSCH UND NÄSSE",
		"grip": {"gravel": 0.97, "gravel_wet": 1.04, "mud": 1.09, "mud_wet": 1.12, "asphalt": 0.91, "asphalt_wet": 0.95,
			"gravel_snow": 1.03, "mud_snow": 1.06}},
	"asphalt": {"title": "ASPHALT", "text": "KLEBT AUF DER STRASSE, SCHWIMMT IM MATSCH",
		"grip": {"gravel": 0.93, "gravel_wet": 0.90, "mud": 0.82, "mud_wet": 0.78, "asphalt": 1.09, "asphalt_wet": 1.08,
			"snow": 0.82, "snow_storm": 0.8, "snow_deep": 0.8, "gravel_snow": 0.85, "mud_snow": 0.8}},
	"spikes": {"title": "SPIKES", "text": "NUR FÜR SCHNEE UND EIS",
		"grip": {"gravel": 0.93, "gravel_wet": 0.95, "mud": 0.95, "mud_wet": 0.95, "asphalt": 0.84, "asphalt_wet": 0.86,
			"snow": 1.16, "snow_storm": 1.18, "snow_deep": 1.12, "gravel_snow": 1.08, "mud_snow": 1.05}},
}

## Werte, die mit dem Gewicht wachsen: So federt und bremst ein leichtes Auto wie ein schweres.
const BY_MASS := ["mass", "spring_stiffness", "damping_compression", "damping_rebound", "anti_roll_front", "anti_roll_rear",
	"bump_stop_stiffness", "bump_stop_damping", "max_suspension_force", "custom_inertia", "max_brake_force", "handbrake_force",
	"drag_coefficient", "downforce_coefficient", "assist_yaw_damping", "assist_align_torque", "power_slide_damping",
	"hs_yaw_damping", "engine_brake_torque", "suspension_noise_force"]
## Alles, was values() ändert; car.gd merkt sich davon den Serienstand.
const TOUCHED := BY_MASS + ["wheel_radius", "max_torque", "turbo_share", "turbo_start_rpm", "turbo_full_rpm", "turbo_spool_rate",
	"redline_rpm", "shift_up_rpm", "shift_down_rpm", "launch_rpm", "shift_time", "final_drive", "gear_ratios", "front_drive_share", "torque_curve",
	"rear_grip_factor", "front_grip_factor", "slide_turn", "max_steer_high_deg", "tire_grip", "surfaces", "brake_grip_limit", "brake_bias_front",
	"landing_damage_speed", "engine_fragility", "engine_tone"]

const WIESEL_MASS := 820.0


static func level(kit: Dictionary, part: String) -> int:
	return clampi(int(kit.get("levels", {}).get(part, 1)), 1, MAX_LEVEL)


static func price(car: String, part: String, to: int) -> int:
	return roundi(int(PARTS[part].price[to - 2]) * float(CARS[car].cost) / 50.0) * 50


## Balken der Garage, 0..BAR_MAX
static func bars(kit: Dictionary) -> Array:
	var out: Array = CARS[kit.car].bars.duplicate()
	for part: String in PARTS:
		for n in level(kit, part) - 1:
			for i in BARS.size():
				out[i] += int(PARTS[part].bars[n][i])
	return out


static func values(stock: Dictionary, kit: Dictionary) -> Dictionary:
	var v := stock.duplicate(true)
	if kit.is_empty():
		return v
	if kit.car == "wiesel":
		_wiesel(v)
	var n := {}
	for part: String in PARTS:
		n[part] = level(kit, part) - 1
	v.max_torque *= (1.0 + 0.08 * n.motor) * (1.0 + 0.09 * n.turbo)
	v.engine_fragility *= 1.0 + 0.2 * n.motor
	v.turbo_share = minf(v.turbo_share + 0.05 * n.turbo, 0.6)
	v.turbo_start_rpm += 200.0 * n.turbo
	v.turbo_full_rpm += 250.0 * n.turbo
	v.turbo_spool_rate *= 1.0 - 0.13 * n.turbo
	v.shift_time *= 1.0 - 0.3 * n.gears
	v.final_drive *= 1.0 + 0.03 * n.gears
	for k in ["spring_stiffness", "damping_compression", "damping_rebound", "anti_roll_front"]:
		v[k] *= 1.0 + 0.06 * n.chassis
	v.anti_roll_rear *= 1.0 + 0.14 * n.chassis
	v.landing_damage_speed += 1.0 * n.chassis
	v.max_brake_force *= 1.0 + 0.13 * n.brakes
	v.brake_grip_limit = minf(v.brake_grip_limit + 0.045 * n.brakes, 0.95)
	v.brake_bias_front -= 0.02 * n.brakes
	v.tire_grip *= 1.0 + 0.025 * n.rubber + 0.01 * n.chassis
	var sort: Dictionary = TIRES.get(kit.get("tires", ""), {}).get("grip", {})
	for s: String in v.surfaces:
		var e: Dictionary = v.surfaces[s]
		e.grip = float(e.grip) * float(sort.get(s, 1.0))
		if n.rubber > 0:
			e.tail = float(e.tail) - 0.02 * n.rubber
			if e.has("tail_rear"):
				e.tail_rear = float(e.tail_rear) - 0.02 * n.rubber
	return v


## Kurz, leicht, kleiner Motor, der sofort anspricht; das Heck kommt früher als beim Falken.
static func _wiesel(v: Dictionary) -> void:
	var k: float = WIESEL_MASS / v.mass
	for p: String in BY_MASS:
		v[p] *= k
	v.custom_inertia *= Vector3(0.85, 0.84, 0.95)
	v.wheel_radius = 0.31
	v.max_torque = 285.0
	v.turbo_share = 0.22
	v.turbo_start_rpm = 2200.0
	v.turbo_full_rpm = 3400.0
	v.turbo_spool_rate = 4.5
	v.redline_rpm = 7900.0
	v.shift_up_rpm = 7500.0
	v.shift_down_rpm = 4100.0
	v.launch_rpm = 4800.0
	v.shift_time = 0.12
	v.final_drive = 4.05
	v.torque_curve = PackedVector2Array([Vector2(1000, 0.45), Vector2(3000, 0.72), Vector2(4800, 0.94),
		Vector2(6000, 1.0), Vector2(7100, 1.0), Vector2(7900, 0.86)])
	v.front_drive_share = 0.40
	v.tire_grip = 0.98
	v.rear_grip_factor = 1.01
	v.slide_turn = 8.2
	v.engine_tone = 1.12
	v.max_steer_high_deg = 10.5
