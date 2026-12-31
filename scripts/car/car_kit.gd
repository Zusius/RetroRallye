extends RefCounted
## Autos, Tuning und Reifen der Karriere als Daten. values() macht daraus die Fahrwerte, die
## car.gd in set_kit() übernimmt. Ein leeres Kit ist der Falke im Serienzustand: Damit fahren
## Zeitjagd, Rallye, Daily und Bestenliste, dort ändert sich hier nichts.
##
## Kit: {car, levels: Teil -> 1..3, tires: Reifensorte, look: siehe car_look.gd}

## Reihenfolge = Reihenfolge in der Garage. Die Schlüssel sind die alten Arbeitsnamen und bleiben, weil sie in Spielständen
## und Dateinamen stecken; im Spiel steht nur title (Marke und Modell, alles erfunden). Die Zeitung nimmt das erste Wort.
## shape: hull und cabin = Stoßkörper gegenüber dem Falken,
## lift = so viel höher sitzt der Stoßkörper, eye = Kameras am Auto und Schilder, nose = Lage der Scheinwerfer, signs = Schilder der Garage, hood = Motorraum im Service [Größe, Lage, hinten]
const CARS := {
	"wiesel": {"title": "MARENA 130 S", "price": 0, "scene": "res://scenes/car/wiesel.scn", "cost": 1.0,
		"text": ["LEICHT UND GIFTIG,", "DREHT WILLIG EIN"], "bars": [3, 6, 4, 4, 4],
		"shape": {"hull": Vector3(0.905, 1.0, 0.86), "cabin": [Vector3(1.3, 0.5, 1.7), Vector3(0, 0.4, 0.35)], "nose": 0.87,
			"signs": Vector3(0.93, 1.0, 0.87), "hood": [Vector3(0.90, 1.0, 0.86), Vector3(0, 0.015, -0.066), false]}},
	"dachs": {"title": "WARNECK 624", "price": 12000, "scene": "res://scenes/car/dachs.scn", "cost": 1.2,
		"text": ["SCHIEBT VON HINTEN,", "DRIFTET LANG UND BRAV"], "bars": [4, 5, 4, 4, 5],
		"shape": {"hull": Vector3(0.92, 1.0, 1.04), "cabin": [Vector3(1.3, 0.48, 1.7), Vector3(0, 0.38, 0.28)], "nose": 1.05,
			"signs": Vector3(0.94, 1.0, 1.05), "hood": [Vector3(0.95, 1.0, 1.10), Vector3(0, 0.005, 0.19), false]}},
	"elch": {"title": "SKARVIK 770 T", "price": 20000, "scene": "res://scenes/car/elch.scn", "cost": 1.3,
		"text": ["SCHWERER ALLRADLER,", "STARK AUF SCHNEE"], "bars": [5, 3, 5, 4, 7],
		"shape": {"hull": Vector3(0.98, 1.0, 1.04), "cabin": [Vector3(1.35, 0.48, 2.5), Vector3(0, 0.35, 0.72)], "nose": 1.04,
			"signs": Vector3(0.98, 1.0, 1.04), "hood": [Vector3(0.98, 1.0, 1.0), Vector3(0, 0.0, -0.05), false]}},
	"luchs": {"title": "CORVARA M37", "price": 28000, "scene": "res://scenes/car/luchs.scn", "cost": 1.4,
		"text": ["MITTELMOTOR: SCHNELL,", "VERZEIHT WENIG"], "bars": [5, 5, 4, 5, 3],
		"shape": {"hull": Vector3(0.98, 1.0, 0.87), "cabin": [Vector3(1.3, 0.42, 1.3), Vector3(0, 0.31, 0.15)], "nose": 0.89,
			"signs": Vector3(0.98, 0.95, 0.88), "hood": [Vector3(0.80, 1.0, 0.80), Vector3(0, 0.13, 0.08), true]}},
	"kranich": {"title": "KAZAMI GT28", "price": 42000, "scene": "res://scenes/car/kranich.scn", "cost": 1.5,
		"text": ["VIEL DRUCK OBENRUM,", "WILL QUER FAHREN"], "bars": [6, 4, 5, 5, 4],
		"shape": {"hull": Vector3(0.99, 1.0, 0.99), "cabin": [Vector3(1.35, 0.45, 1.8), Vector3(0, 0.36, 0.30)], "nose": 1.0,
			"signs": Vector3(0.99, 1.0, 0.99), "hood": [Vector3(0.98, 1.0, 0.97), Vector3(0, 0.01, 0.0), false]}},
	"falke": {"title": "KESSLER B8", "price": 60000, "scene": "res://scenes/car/falke_b8.scn", "cost": 1.6,
		"text": ["VIEL DRUCK, RUHIG", "BEI HOHEM TEMPO"], "bars": [6, 4, 5, 5, 5],
		"shape": {"hull": Vector3.ONE, "cabin": [Vector3(1.4, 0.45, 1.8), Vector3(0, 0.35, 0.3)], "nose": 1.0,
			"signs": Vector3.ONE, "hood": [Vector3.ONE, Vector3.ZERO, false]}},
	"skorpion": {"title": "ZAGORA T5", "price": 95000, "scene": "res://scenes/car/skorpion.scn", "cost": 1.9,
		"text": ["WÜSTENBUGGY: SCHLUCKT", "ALLES, SCHWIMMT AUF SAND"], "bars": [7, 5, 5, 4, 7],
		"shape": {"hull": Vector3(1.12, 1.25, 0.95), "lift": Vector3(0, 0.24, -0.04), "cabin": [Vector3(1.5, 0.62, 1.7), Vector3(0, 0.68, 0.15)], "nose": 0.96,
			"signs": Vector3(1.12, 1.0, 0.96), "eye": 0.30, "hood": [Vector3(0.80, 1.0, 0.80), Vector3(0, 0.40, 0.14), true]}},
	# Nur im Drift-Modus: dort fahren alle dasselbe Auto, in der Garage steht es nicht
	"d36": {"title": "WARNECK D36", "price": 0, "scene": "res://scenes/car/d36.scn", "cost": 1.0, "drift": true,
		"text": ["HECKANTRIEB, VIEL LENKWINKEL,", "NUR ZUM QUERFAHREN"], "bars": [6, 5, 4, 4, 5],
		"shape": {"hull": Vector3(1.0, 1.0, 0.97), "cabin": [Vector3(1.3, 0.45, 1.7), Vector3(0, 0.33, 0.34)], "nose": 0.99,
			"signs": Vector3(1.0, 1.0, 0.98), "hood": [Vector3(0.96, 1.0, 1.0), Vector3(0, 0.0, 0.0), false]}},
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
		"grip": {"gravel": 1.03, "gravel_wet": 1.02, "mud": 0.97, "mud_wet": 0.96, "asphalt": 0.97, "asphalt_wet": 0.97,
			"cobble": 0.97, "cobble_wet": 0.97, "planks": 0.98, "planks_wet": 0.98, "ash": 1.03, "piste": 1.04, "fels": 1.0, "salz": 1.0, "tiefsand": 0.98}},
	"matsch": {"title": "MATSCH", "text": "GROBE STOLLEN FÜR MATSCH, NÄSSE UND SAND",
		"grip": {"gravel": 0.96, "gravel_wet": 1.0, "mud": 1.09, "mud_wet": 1.12, "asphalt": 0.91, "asphalt_wet": 0.95,
			"gravel_snow": 1.03, "mud_snow": 1.06, "sand": 1.05, "sand_wet": 1.05, "cobble": 0.92, "cobble_wet": 0.95, "planks": 0.95, "planks_wet": 1.0, "ash": 1.04, "piste": 1.01, "fels": 0.94, "salz": 0.94, "tiefsand": 1.10}},
	"asphalt": {"title": "ASPHALT", "text": "KLEBT AUF DER STRASSE, SCHWIMMT IM MATSCH",
		"grip": {"gravel": 0.93, "gravel_wet": 0.90, "mud": 0.82, "mud_wet": 0.78, "asphalt": 1.09, "asphalt_wet": 1.08,
			"snow": 0.82, "snow_storm": 0.8, "snow_deep": 0.8, "gravel_snow": 0.85, "mud_snow": 0.8,
			"sand": 0.86, "sand_wet": 0.86, "cobble": 1.07, "cobble_wet": 1.06, "planks": 1.03, "planks_wet": 1.01, "ice": 0.80, "ash": 0.90, "piste": 0.93, "fels": 1.08, "salz": 1.08, "tiefsand": 0.80}},
	"spikes": {"title": "SPIKES", "text": "NUR FÜR SCHNEE UND EIS",
		"grip": {"gravel": 0.93, "gravel_wet": 0.95, "mud": 0.95, "mud_wet": 0.95, "asphalt": 0.84, "asphalt_wet": 0.86,
			"snow": 1.16, "snow_storm": 1.18, "snow_deep": 1.12, "gravel_snow": 1.08, "mud_snow": 1.05,
			"sand": 0.93, "sand_wet": 0.93, "cobble": 0.82, "cobble_wet": 0.84, "planks": 0.90, "planks_wet": 0.92, "ice": 1.32, "ash": 0.84, "piste": 0.90, "fels": 0.80, "salz": 0.92, "tiefsand": 0.92}},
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
	"landing_damage_speed", "engine_fragility", "engine_tone", "center_of_mass_offset", "max_steer_low_deg", "countersteer_margin_deg",
	"power_slide_full_deg", "power_slide_end_deg", "power_slide_countersteer_deg", "slide_push", "slide_loss_slow", "slide_loss_fast",
	"handbrake_lateral_factor", "drift_kick_torque", "steer_slip_limit_deg", "slow_rear_grip", "slow_slide_damping"]


## So viel höher als der Falke steht dieses Modell, wenn es nur hingestellt wird (große Räder)
static func stand(visual: Node3D) -> float:
	var tire := visual.get_node("Wheels/FL/Steer/Spin/Tire") as MeshInstance3D
	return maxf(tire.mesh.get_aabb().size.z * 0.5 - 0.33, 0.0)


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
	match kit.car:
		"wiesel": _wiesel(v)
		"dachs": _dachs(v)
		"luchs": _luchs(v)
		"skorpion": _skorpion(v)
		"elch": _elch(v)
		"kranich": _kranich(v)
		"d36": _d36(v)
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


static func _weigh(v: Dictionary, kg: float) -> void:
	var k: float = kg / v.mass
	for p: String in BY_MASS:
		v[p] *= k


## Lang und fast reiner Hecktriebler: Der lange Radstand macht den Drift träge und gut zu halten, auf
## losem Boden fehlt ihm dafür Zug vorn. Ganz ohne Vorderradantrieb kam er im nassen Matsch nicht voran. Großer Sauger mit wenig Turbo, zieht von unten.
static func _dachs(v: Dictionary) -> void:
	_weigh(v, 960.0)
	v.custom_inertia *= Vector3(1.06, 1.10, 0.95)
	v.wheel_radius = 0.32
	v.max_torque = 375.0
	v.turbo_share = 0.12
	v.turbo_start_rpm = 2000.0
	v.turbo_full_rpm = 3200.0
	v.turbo_spool_rate = 4.0
	v.redline_rpm = 7300.0
	v.shift_up_rpm = 6900.0
	v.shift_down_rpm = 3700.0
	v.final_drive = 3.85
	v.torque_curve = PackedVector2Array([Vector2(1000, 0.68), Vector2(2500, 0.88), Vector2(4000, 1.0),
		Vector2(5500, 0.99), Vector2(6600, 0.92), Vector2(7300, 0.80)])
	v.front_drive_share = 0.20
	v.tire_grip = 1.01
	v.rear_grip_factor = 1.08
	v.engine_tone = 0.93
	v.engine_fragility = 0.9


## Wüstenbuggy: große Räder, langer Federweg, Motor hinten. Rollt über alles weg und versinkt im Sand kaum,
## legt sich dafür in schnellen Kurven spürbar auf die Seite.
static func _skorpion(v: Dictionary) -> void:
	_weigh(v, 1120.0)
	v.wheel_radius = 0.48
	v.center_of_mass_offset += Vector3(0, -0.17, 0.04)
	for k in ["spring_stiffness", "damping_compression", "damping_rebound"]:
		v[k] *= 0.92
	v.max_torque = 640.0
	v.turbo_share = 0.26
	v.turbo_start_rpm = 2300.0
	v.turbo_full_rpm = 3700.0
	v.final_drive = 5.5
	v.front_drive_share = 0.42
	v.tire_grip = 0.99
	v.landing_damage_speed += 3.0
	v.engine_fragility = 0.75
	v.engine_tone = 0.86
	for s: String in ["sand", "sand_wet", "tiefsand", "mud", "mud_wet"]:
		v.surfaces[s].rolling = float(v.surfaces[s].rolling) * 0.55
		v.surfaces[s].drag = float(v.surfaces[s].drag) * 0.4
		v.surfaces[s].grip = float(v.surfaces[s].grip) * 1.04
	for s: String in ["asphalt", "asphalt_wet", "cobble", "cobble_wet", "fels"]:   # grobe Stollen, hoher Schwerpunkt
		v.surfaces[s].grip = float(v.surfaces[s].grip) * 0.95


## Schwerer Kombi mit Allrad und viel Drehmoment von unten: liegt satt, lenkt gemächlich ein, schiebt bei zu viel
## Tempo über die Vorderräder und steckt alles weg. Auf Schnee, Eis und Matsch zieht er besser als alle in seiner Klasse.
static func _elch(v: Dictionary) -> void:
	_weigh(v, 1180.0)
	v.custom_inertia *= Vector3(1.05, 1.06, 1.02)
	v.wheel_radius = 0.34
	v.max_torque = 515.0
	v.turbo_share = 0.20
	v.turbo_start_rpm = 1900.0
	v.turbo_full_rpm = 3100.0
	v.turbo_spool_rate = 3.2
	v.redline_rpm = 6900.0
	v.shift_up_rpm = 6500.0
	v.shift_down_rpm = 3500.0
	v.final_drive = 3.75
	v.torque_curve = PackedVector2Array([Vector2(1000, 0.66), Vector2(2200, 0.90), Vector2(3400, 1.0),
		Vector2(4800, 1.0), Vector2(6000, 0.90), Vector2(6900, 0.76)])
	v.front_drive_share = 0.40
	v.rear_grip_factor = 1.03
	v.engine_tone = 0.90
	v.engine_fragility = 0.75
	v.landing_damage_speed += 0.8
	for s: String in ["snow", "snow_storm", "snow_deep", "gravel_snow", "mud_snow", "ice", "mud", "mud_wet"]:
		v.surfaces[s].grip = float(v.surfaces[s].grip) * 1.022


## Coupé mit großem Lader: unter 3500 Touren wenig, darüber sehr viel. Allrad, der den Löwenanteil nach hinten
## schickt, und viel Lenkeinschlag. Quer fühlt er sich wohl, auf losem Boden muss man den Druck dosieren.
static func _kranich(v: Dictionary) -> void:
	_weigh(v, 1010.0)
	v.custom_inertia *= Vector3(0.95, 0.92, 0.97)
	v.wheel_radius = 0.34
	v.max_torque = 390.0
	v.turbo_share = 0.42
	v.turbo_start_rpm = 2900.0
	v.turbo_full_rpm = 4300.0
	v.turbo_spool_rate = 2.4
	v.redline_rpm = 8000.0
	v.shift_up_rpm = 7600.0
	v.shift_down_rpm = 4400.0
	v.launch_rpm = 5000.0
	v.shift_time = 0.12
	v.final_drive = 4.35
	v.torque_curve = PackedVector2Array([Vector2(1000, 0.44), Vector2(2800, 0.70), Vector2(4300, 0.95),
		Vector2(5600, 1.0), Vector2(7000, 0.98), Vector2(8000, 0.86)])
	v.front_drive_share = 0.28
	v.rear_grip_factor = 1.04
	v.slide_turn = 8.4
	v.max_steer_high_deg = 10.8
	v.engine_tone = 1.10
	v.engine_fragility = 1.15
	for s: String in ["asphalt", "asphalt_wet", "cobble", "cobble_wet", "planks"]:
		v.surfaces[s].grip = float(v.surfaces[s].grip) * 1.02


## Drift-Auto: reiner Hecktriebler mit viel Lenkeinschlag und einem Sauger-Turbo-Mix, der sofort anspricht. Hinten schmale
## Reifen mit wenig Grip, vorn klebt er: So stellt er sich mit Gas quer und bleibt es auch.
static func _d36(v: Dictionary) -> void:
	_weigh(v, 1040.0)
	v.custom_inertia *= Vector3(1.0, 1.04, 0.97)
	v.wheel_radius = 0.335
	v.max_torque = 470.0
	v.turbo_share = 0.18
	v.turbo_start_rpm = 2400.0
	v.turbo_full_rpm = 3600.0
	v.turbo_spool_rate = 4.0
	v.redline_rpm = 7800.0
	v.shift_up_rpm = 7400.0
	v.shift_down_rpm = 3900.0
	v.shift_time = 0.11
	v.final_drive = 4.1
	v.torque_curve = PackedVector2Array([Vector2(1000, 0.62), Vector2(2600, 0.86), Vector2(4200, 1.0),
		Vector2(6000, 1.0), Vector2(7000, 0.93), Vector2(7800, 0.80)])
	v.front_drive_share = 0.0
	v.max_steer_low_deg = 54.0
	v.max_steer_high_deg = 15.0
	v.countersteer_margin_deg = 8.0
	v.power_slide_full_deg = 16.0
	v.power_slide_end_deg = 46.0
	v.power_slide_countersteer_deg = 1.0
	v.slide_loss_slow = 0.40
	v.slide_loss_fast = 0.10
	v.slide_turn = 2.2
	v.front_grip_factor = 1.12
	v.rear_grip_factor = 0.95
	v.handbrake_lateral_factor = 0.40
	# Langsam wäre er mit diesen Werten zappelig: Lenkung ohne Übermaß, Heck fester, Driftwinkel ruhiger
	v.steer_slip_limit_deg = 5.0
	v.slow_rear_grip = 0.16
	v.slow_slide_damping = 2.0
	v.drift_kick_torque = 0.0        # der Schub nach dem Drift ist für Etappen gedacht
	v.engine_tone = 1.04
	for s: String in ["asphalt", "asphalt_wet"]:
		v.surfaces[s].power_slide = 0.36


## Motor in der Mitte: Gewicht hinten, kurzer Radstand, wenig Trägheit. Dreht blitzschnell ein,
## und wer mitten in der Kurve vom Gas geht, den überholt das Heck.
static func _luchs(v: Dictionary) -> void:
	_weigh(v, 900.0)
	v.custom_inertia *= Vector3(0.82, 0.78, 0.95)
	v.max_torque = 340.0
	v.turbo_share = 0.30
	v.turbo_start_rpm = 2800.0
	v.turbo_full_rpm = 4200.0
	v.turbo_spool_rate = 3.0
	v.redline_rpm = 8200.0
	v.shift_up_rpm = 7800.0
	v.shift_down_rpm = 4300.0
	v.launch_rpm = 5000.0
	v.shift_time = 0.11
	v.final_drive = 4.4
	v.torque_curve = PackedVector2Array([Vector2(1000, 0.42), Vector2(3000, 0.72), Vector2(4800, 0.95),
		Vector2(6200, 1.0), Vector2(7400, 1.0), Vector2(8200, 0.88)])
	v.front_drive_share = 0.18
	v.rear_grip_factor = 1.08
	v.center_of_mass_offset += Vector3(0, -0.02, 0.12)
	v.tire_grip = 0.965
	v.engine_tone = 1.2
	v.engine_fragility = 1.2
	v.landing_damage_speed -= 0.4


## Kurz, leicht, kleiner Motor, der sofort anspricht; das Heck kommt früher als beim Falken.
static func _wiesel(v: Dictionary) -> void:
	_weigh(v, 820.0)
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
