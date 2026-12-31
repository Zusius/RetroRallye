extends "res://tools/cockpits/kit.gd"
## Dachs: lange, kantige Limousine

const SKIN := "b97f5a"
const EYE := Vector3(-0.34, 0.55, 0.20)


func rooms() -> Dictionary:
	return {"dachs": _schalter, "dachs_a": _salon, "dachs_c": _werk}


## A: Salonwagen. Holz, Leder, Chrom, Holzlenkrad und ein Dachs mit Wackelkopf
func _salon() -> void:
	const LEATHER := "2b211d"
	const CHROME := "c9ced6"
	const COGNAC := "6a3018"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 0.80, 2.35), "radio": "ffc81e", "radio_face": "1a1614",
		"dial": {"mark": "f3f3ee", "num": "f3f3ee", "face": "15161a", "rim": "c9ced6", "needle": "ff6a1a", "gear": "ffc81e", "kmh": "f3f3ee", "hub": "0d0c10"}}
	wheel_r = 0.200
	wheel_at = Vector3(0, -0.357, -0.455)
	_shell("241d1a", "4a3d36", 0.30)
	_around([[-0.62, -0.550, 14, -0.236, 0.036, -0.365, 1.1], [-0.42, -0.568, 2, -0.238, 0.038, -0.372, 1.1], [-0.26, -0.558, 0, -0.216, 0.052, -0.410, 1.1],
		[-0.12, -0.546, 0, -0.194, 0.068, -0.430, 1.1], [0.12, -0.546, 0, -0.194, 0.068, -0.430, 1.1], [0.26, -0.558, -2, -0.202, 0.052, -0.415, 1.1],
		[0.44, -0.566, -5, -0.200, 0.046, -0.410, 1.1], [0.60, -0.566, -3, -0.214, 0.040, -0.405, 1.1], [0.78, -0.580, 0, -0.236, 0.034, -0.376, 1.1], [1.18, -0.572, -10, -0.236, 0.034, -0.366, 1.1]])
	_dashboard({"top": LEATHER, "crest": "3a2d27", "edge": "1c1512", "inside": ["6b3a1c", "7c4824", "5e3218", "744220", "653719", "7a4622", "5a2f16"], "trim": CHROME, "pad": COGNAC, "piping": CHROME, "seam": ["c8702c", "8a4a20"]})
	for g: Array in [["Rpm", -0.075], ["Speed", 0.075]]:
		_dial(g[0], _on(g[1], -0.319), 0.072, CHROME)
	screen_on("Lamps", _on(0.0, -0.252), Vector2(0.062, 0.018))
	for i in 3:
		_dial(["Boost", "Clock", "Oil"][i], _on(0.320 + i * 0.104, -0.273), 0.041, CHROME)
	place = _on(0.424, -0.350)
	_frame(Vector2(0.222, 0.058), 0.005, CHROME)
	box(Vector3(0, 0, 0.002), Vector3(0.218, 0.054, 0.022), "1a1614")
	screen_on("Radio", place, Vector2(0.196, 0.054), 0.0138)
	# Links: Lüfter in Chrom, drei Zugknöpfe, Zündschloss mit Schlüssel
	place = _on(-0.520, -0.308)
	_vent(0.041, CHROME, CHROME)
	for i in 3:
		place = _on(-0.428 + i * 0.052, -0.296)
		cylinder(Vector3(0, 0, 0.003), 0.019, 0.006, CHROME, Vector3(90, 0, 0), 14)
		cylinder(Vector3(0, 0, 0.016), 0.006, 0.026, CHROME, Vector3(90, 0, 0), 8)
		cylinder(Vector3(0, 0, 0.032), 0.014, 0.012, "15110f", Vector3(90, 0, 0), 12)
		cylinder(Vector3(0, 0, 0.0385), 0.007, 0.002, ["5fd35a00", "ffc81e00", "4cc9ff00"][i], Vector3(90, 0, 0), 8)
	place = _on(-0.290, -0.345)
	cylinder(Vector3(0, 0, 0.004), 0.016, 0.008, CHROME, Vector3(90, 0, 0), 12)
	box(Vector3(0, 0, 0.022), Vector3(0.006, 0.022, 0.030), CHROME)
	box(Vector3(0, -0.040, 0.030), Vector3(0.024, 0.044, 0.004), COGNAC, Vector3(0, 0, 6))
	# Rechts: Lüfter, Handschuhfach mit Schloss, Aschenbecher
	place = _on(1.215, -0.308)
	_vent(0.041, CHROME, CHROME)
	_groove(0.76, 1.13, -0.280, -0.352, "2a160c")
	place = _on(1.08, -0.292)
	cylinder(Vector3(0, 0, 0.005), 0.011, 0.010, CHROME, Vector3(90, 0, 0), 10)
	place = _on(0.93, -0.316)
	box(Vector3(0, 0, 0.003), Vector3(0.150, 0.004, 0.004), CHROME)
	box(Vector3(0, -0.012, 0.003), Vector3(0.150, 0.0025, 0.004), CHROME)
	_defrost(-0.62, 1.20, 0.28, "120e0c", "4a3a32")
	_doors(CHROME, COGNAC, "chrome")
	_visor(-0.62, 0.34, "3a2d27")
	_visor(0.62, 1.10, "4a3a32")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.21, 0.056), CHROME)
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "5a5f6a", "3a2418")
	rod(Vector3(0, -0.41, -0.64), Vector3(0, -0.372, -0.49), 0.036, "1c1512", 12)
	_bobble(_ledge(0.315, 0.86).origin, "3a3d44", "f2f4f6", "17181c", -18, 1.15)
	add("Room")
	_wheel({"rim": "7c4824", "wood": "8d5630", "thick": 0.0125, "spokes": [[190.0, 0.030], [350.0, 0.030], [270.0, 0.030]], "spoke": CHROME, "holes": "5a5f6a", "hub": "15110f", "hub_r": 0.040})
	_hands("3a2418", "f2f5f7", "2f4a3a", {"knuckles": SKIN})
	_glass(0.30)


## B: Schaltzentrale. Kantig, Mittelkonsole zum Fahrer gedreht, Tasten, Bordcomputer, Autotelefon
func _schalter() -> void:
	const BLACK := "1d1f24"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 0.80, 2.35), "radio": "ff8a1a", "radio_face": "101114",
		"dial": {"mark": "ff8a1a", "num": "ff8a1a", "face": "0d0e11", "rim": "24262c", "needle": "ff4a1a", "gear": "ffb060", "kmh": "ffb060", "hub": "08080a"}}
	soft = 0.28
	smooth = 0.94
	wheel_r = 0.186
	_shell("17181c", "8d929c", 0.30)
	_around([[-0.62, -0.552, 14, -0.230, 0.022, -0.362, 0.8], [-0.27, -0.568, 0, -0.230, 0.024, -0.375, 0.8], [-0.215, -0.548, 0, -0.187, 0.060, -0.432, 0.8],
		[0.0, -0.548, 0, -0.187, 0.060, -0.432, 0.8], [0.195, -0.554, 0, -0.187, 0.060, -0.432, 0.8], [0.250, -0.596, -10, -0.176, 0.028, -0.430, 0.8], [0.555, -0.542, -11, -0.172, 0.024, -0.425, 0.8],
		[0.610, -0.568, -2, -0.232, 0.024, -0.370, 0.8], [0.80, -0.592, 0, -0.232, 0.022, -0.362, 0.8], [1.18, -0.578, -10, -0.228, 0.022, -0.360, 0.8]], {"fat": 1.5})
	_dashboard({"top": BLACK, "crest": "2c2e35", "edge": "121317", "inside": "15161a", "trim": "3a3d46", "pad": "2a2c33", "piping": "3a3d46"})
	_cluster("24262c")
	# Konsole in drei Reihen: Bordcomputer, darunter eine Reihe Tasten, rechts daneben zwei kleine Uhren, unten Radio und Heizung
	place = _on(0.328, -0.2305)
	_frame(Vector2(0.126, 0.0250), 0.003, "3a3d46")
	screen_on("Obc", place, Vector2(0.124, 0.0240), 0.006)
	for i in 5:
		place = _on(0.274 + i * 0.0272, -0.2590)
		_button(Vector2(0.0205, 0.0155), "2a2c33", "ff8a1a00" if i in [0, 3] else "4a3018")
	for i in 2:
		_dial(["Boost", "Oil"][i], _on(0.432 + i * 0.068, -0.243), 0.027, "3a3d46", 0.5)
	place = _on(0.361, -0.3124)
	_frame(Vector2(0.196, 0.0535), 0.004, "3a3d46")
	box(Vector3(0, 0, 0.002), Vector3(0.192, 0.0495, 0.022), "101114")
	screen_on("Radio", place, Vector2(0.182, 0.0501), 0.0138)
	for i in 2:
		place = _on(0.500, -0.2950 - i * 0.031)
		_knob(0.0095, "2a2c33", "ff8a1a00", 30.0 - i * 80.0)
	# Links: eckiger Lüfter, Lichtknopf, Tasten
	place = _on(-0.505, -0.310)
	_louvre(Vector2(0.120, 0.066), "3a3d46", "2c2e35", 5)
	place = _on(-0.399, -0.306)
	_knob(0.018, "2a2c33", "ff8a1a00")
	for i in 3:
		place = _on(-0.351 + i * 0.033, -0.306)
		_button(Vector2(0.024, 0.046), "2a2c33", ["5fd35a00", "ff8a1a00", "4a3018"][i])
	# Rechts: Lüfter, Handschuhfach, Autotelefon am Spiralkabel
	place = _on(1.205, -0.314)
	_louvre(Vector2(0.120, 0.062), "3a3d46", "2c2e35", 5)
	_groove(0.82, 1.12, -0.276, -0.350, "08080a")
	place = _on(0.97, -0.290)
	box(Vector3(0, 0, 0.005), Vector3(0.070, 0.014, 0.010), "3a3d46")
	place = _on(0.700, -0.300).translated_local(Vector3(0, 0, 0.012))
	box(Vector3(0, 0, 0.010), Vector3(0.054, 0.120, 0.022), "23252b")
	box(Vector3(0, 0.046, 0.026), Vector3(0.050, 0.030, 0.018), "2f323a")
	box(Vector3(0, -0.046, 0.026), Vector3(0.050, 0.030, 0.018), "2f323a")
	for i in 12:
		box(Vector3(-0.014 + (i % 3) * 0.014, 0.018 - (i / 3) * 0.013, 0.0215), Vector3(0.010, 0.009, 0.002), "7dffa000" if i < 3 else "c9ced6")
	var from := place * Vector3(0, -0.062, 0.018)
	place = Transform3D.IDENTITY
	coil(from, Vector3(0.60, -0.44, -0.47), 0.05, "0c0c0f", 16)
	_defrost(-0.62, 1.20, 0.28, "0a0a0c", "2c2e35")
	_doors("3a3d46", "101114")
	_visor(-0.62, 0.34, "23252b")
	_visor(0.62, 1.10, "7a7f8a")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.22, 0.056), "101114")
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "7a2030", SKIN)
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.385, -0.50), 0.036, "121317", 12)
	add("Room")
	_crown(Vector3(0.45, 0.145, -0.555), "e0b43a", "c0203a")
	_wheel({"rim": "17181c", "thick": 0.0185, "spokes": [[196.0, 0.040], [344.0, 0.040], [222.0, 0.034], [318.0, 0.034]], "spoke": "202228", "hub": "26282e", "hub_r": 0.050, "pads": [[205.0, "8d929c"], [335.0, "8d929c"]]})
	_hands(SKIN, "f2f5f7", "26304a", {"watch": "d8a83a"})
	_glass(0.30)


## C: Werkswagen. Mattschwarz beflockt, oranger Käfig, Wegmesser, Sicherungsautomaten, Leselampe
func _werk() -> void:
	const FELT := "1b1c20"
	const ORANGE := "ff7a1a"
	info = {"eye": EYE, "fov": 62.0, "badge": "41", "mirror": Vector3(0, 0.80, 2.35), "radio": "5fd35a", "radio_face": "24262c", "trip": "ff3a2a",
		"dial": {"mark": "f3f3ee", "num": "f3f3ee", "face": "0d0e11", "rim": "3a3d46", "needle": "ff7a1a", "gear": "ff7a1a", "kmh": "f3f3ee", "hub": "08080a"}}
	soft = 0.75
	wheel_r = 0.172
	wheel_at = Vector3(0, -0.336, -0.440)
	_shell("1f2126", "2c2e35", 0.30)
	_around([[-0.62, -0.552, 14, -0.242, 0.018, -0.372, 0.5], [-0.24, -0.566, 0, -0.238, 0.024, -0.405, 0.5], [-0.12, -0.548, 0, -0.194, 0.064, -0.430, 0.5],
		[0.12, -0.548, 0, -0.194, 0.064, -0.430, 0.5], [0.24, -0.560, -4, -0.192, 0.034, -0.415, 0.5], [0.56, -0.552, -9, -0.192, 0.030, -0.410, 0.5],
		[0.70, -0.570, 0, -0.238, 0.022, -0.385, 0.5], [0.84, -0.572, 0, -0.222, 0.026, -0.385, 0.5], [1.08, -0.572, 0, -0.222, 0.026, -0.380, 0.5], [1.20, -0.570, -10, -0.242, 0.018, -0.372, 0.5]], {"fat": 0.7})
	_dashboard({"top": FELT, "crest": "232429", "edge": "121317", "inside": "17181c", "trim": ORANGE, "pad": "232429", "knee": "3a3d46"})
	_dial("Rpm", _on(-0.068, -0.320), 0.076, "3a3d46")
	_dial("Speed", _on(0.085, -0.312), 0.060, "3a3d46")
	screen_on("Lamps", _on(0.014, -0.246), Vector2(0.050, 0.0145))
	# Mitte: Wegmesser, Zusatzuhren, Bordfunk
	place = _on(0.335, -0.262)
	_plate(Vector2(0.176, 0.072), "3a3d46", "8d929c")
	screen_on("Trip", place, Vector2(0.158, 0.057), 0.007)
	for i in 2:
		_dial(["Boost", "Oil"][i], _on(0.450 + i * 0.071, -0.262), 0.034, "3a3d46")
	place = _on(0.386, -0.334)
	box(Vector3(0, 0, 0.004), Vector3(0.300, 0.078, 0.020), "24262c")
	screen_on("Radio", place.translated_local(Vector3(-0.030, 0, 0)), Vector2(0.226, 0.062), 0.0148)
	for i in 2:
		place = _on(0.386, -0.334).translated_local(Vector3(0.118, 0.018 - i * 0.036, 0.013))
		_knob(0.012, "8d929c", "15161a", -40.0 + i * 90.0)
	# Links: Sicherungsautomaten in zwei Reihen, Beschriftung auf Klebeband
	place = _on(-0.420, -0.306)
	_plate(Vector2(0.330, 0.098), "3a3d46", "8d929c")
	var plate := place
	for k in 2:
		for i in 8:
			place = plate.translated_local(Vector3(-0.135 + i * 0.030, 0.020 - k * 0.046, 0.005))
			box(Vector3(0, 0, 0.004), Vector3(0.022, 0.026, 0.008), "101114")
			box(Vector3(0, 0.004 if (i + k) % 4 != 1 else -0.004, 0.012), Vector3(0.010, 0.010, 0.010), ORANGE if k == 0 else "e4e9ed")
		place = plate.translated_local(Vector3(-0.030, -0.003 - k * 0.042, 0.005))
		box(Vector3(0, 0, 0.0005), Vector3(0.236, 0.009, 0.001), "e4e9ed")
	place = plate.translated_local(Vector3(0.130, 0.006, 0.005))
	cylinder(Vector3(0, 0, 0.004), 0.020, 0.008, "101114", Vector3(90, 0, 0), 14)
	cylinder(Vector3(0, 0, 0.011), 0.014, 0.012, "e8291c", Vector3(90, 0, 0), 12)
	# Beifahrer: Stoppuhr, Startnummer, Leselampe am Schwanenhals, Spiralkabel vom Helm
	_dial("Clock", _on(0.885, -0.302), 0.040, "c9ced6")
	place = _on(1.000, -0.302)
	box(Vector3(0, 0, 0.004), Vector3(0.090, 0.068, 0.004), "f7f7f2")
	screen_on("Badge", place, Vector2(0.074, 0.048), 0.008)
	place = Transform3D.IDENTITY
	cable([Vector3(1.10, -0.235, -0.60), Vector3(1.12, -0.15, -0.58), Vector3(1.10, -0.08, -0.54), Vector3(1.04, -0.05, -0.49), Vector3(0.98, -0.07, -0.45)], 0.006, "3a3d46")
	rod(Vector3(0.98, -0.07, -0.45), Vector3(0.95, -0.095, -0.44), 0.020, "15161a", 10)
	rod(Vector3(0.95, -0.095, -0.44), Vector3(0.947, -0.098, -0.4385), 0.016, "ffe9a800", 10)
	coil(Vector3(0.66, 0.24, -0.48), Vector3(0.585, -0.33, -0.52), 0.0, "0c0c0f", 26, 0.010)
	for q: Array in [[-0.50, "RAL"], [0.92, "RAL"]]:
		place = _on_top(q[0], 0.55)
		_sticker(Vector2(0.200, 0.026), ORANGE, [], 0)
	_doors(ORANGE, "15161a", "bare")
	_cage(ORANGE, "17171b", "y", 0.022)
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.25, 0.050), "101114")
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), ORANGE, "17181c")
	rod(Vector3(0, -0.40, -0.64), Vector3(0, -0.355, -0.49), 0.038, "3a3d46", 12)
	add("Room")
	_wheel({"rim": "26252a", "thick": 0.0185, "spokes": [[200.0, 0.030], [340.0, 0.030], [270.0, 0.032]], "spoke": "15161a", "mark": ORANGE, "hub": "3a3d46", "hub_r": 0.036, "pads": [[200.0, "e8291c"], [340.0, "5fd35a"]]})
	_hands("17181c", ORANGE, "e4e9ed", {"knuckles": ORANGE, "stripe": ORANGE})
	_glass(0.30)
