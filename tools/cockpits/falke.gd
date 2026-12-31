extends "res://tools/cockpits/kit.gd"
## Falke: Straßensportler der 80er mit Überrollkäfig


func rooms() -> Dictionary:
	return {"falke": _room, "falke_a": _werk, "falke_c": _blech}


## Armaturenbrett in einem Zug von Tür zu Tür. Jede Zeile ist ein Querschnitt, dazwischen läuft es rund:
## Vorderkante x, z | Blickrichtung (Grad, 0 = zum Fahrer hin, 90 = Tür links) | Hinterkante x, z |
## Höhe des Kamms | Tiefe der Nische unter dem Kamm | Unterkante der Nische | Dicke des roten Polsters
const FALKE := [
	[-0.835, 0.25, 90, -0.90, 0.25, -0.262, 0.015, -0.385, 1.9],
	[-0.830, -0.15, 90, -0.90, -0.15, -0.257, 0.015, -0.380, 1.9],
	[-0.812, -0.36, 76, -0.90, -0.60, -0.245, 0.020, -0.372, 1.5],
	[-0.735, -0.490, 40, -0.88, -0.93, -0.233, 0.026, -0.364, 1.2],
	[-0.620, -0.548, 14, -0.68, -0.95, -0.226, 0.034, -0.352, 1.1],
	[-0.500, -0.570, 5, -0.50, -0.95, -0.222, 0.036, -0.350, 1.1],
	[-0.360, -0.572, 0, -0.36, -0.95, -0.224, 0.038, -0.362, 1.1],
	[-0.250, -0.556, 0, -0.25, -0.95, -0.211, 0.052, -0.420, 1.0],
	[-0.120, -0.545, 0, -0.12, -0.95, -0.189, 0.064, -0.440, 1.0],
	[0.120, -0.545, 0, 0.12, -0.95, -0.189, 0.064, -0.440, 1.0],
	[0.210, -0.556, -2, 0.21, -0.95, -0.176, 0.060, -0.430, 1.0],
	[0.320, -0.572, -6, 0.32, -0.95, -0.149, 0.054, -0.420, 1.0],
	[0.440, -0.572, -9, 0.44, -0.95, -0.153, 0.050, -0.412, 1.0],
	[0.570, -0.558, -7, 0.57, -0.95, -0.163, 0.042, -0.400, 1.0],
	[0.740, -0.572, 3, 0.74, -0.95, -0.211, 0.030, -0.370, 1.0],
	[0.960, -0.592, 0, 0.96, -0.95, -0.227, 0.028, -0.356, 1.0],
	[1.170, -0.580, -10, 1.20, -0.95, -0.225, 0.030, -0.356, 1.0],
	[1.320, -0.500, -44, 1.46, -0.92, -0.236, 0.026, -0.364, 1.2],
	[1.392, -0.36, -76, 1.48, -0.60, -0.246, 0.020, -0.372, 1.5],
	[1.405, 0.25, -90, 1.48, 0.25, -0.262, 0.015, -0.385, 1.9],
]

func _room() -> void:
	info = {"eye": Vector3(-0.35, 0.55, 0.12), "fov": 62.0, "badge": "B8",
		"dial": {"mark": "ff8a1a", "num": "ff8a1a", "face": "101014", "rim": "3a3b42", "needle": "f7f7f2", "gear": "f7f7f2", "kmh": "ff8a1a", "hub": "0d0c10"}}
	const DARK := "1d1e23"
	const RED := "a3201c"
	const PIPING := "e8291c"
	const CAGE := "eeeee8"
	const PAD := "17171b"
	const METAL := "6a6d77"
	_shell("26272d", "34353d", 0.30)
	_sweep(FALKE)
	_dashboard({"top": "2f3039", "crest": "3d3f4a", "edge": DARK, "inside": "1c1d23", "trim": METAL, "pad": RED, "piping": PIPING, "seam": [PIPING, "8d929c"]})
	_defrost(-0.62, 1.20, 0.30, "0e0e12", "3d3f4a")
	_speaker(_on_top(-0.60, 0.62), 0.042, "0e0e12", "3d3f4a")
	# Hauptuhren in der Nische, dazwischen drei Warnlampen
	_cluster(METAL)
	# Zusatzuhren im selben Schwung, darunter Kippschalter und Radio
	for i in 3:
		_dial(["Boost", "Oil", "Volt"][i], _on(0.332 + i * 0.099, -0.236), 0.039, METAL, 0.8)
	for i in 4:
		place = _on(0.365 + i * 0.045, -0.2965)
		_toggle(PIPING if i == 3 else "")
	place = _on(0.432, -0.3522)
	_frame(Vector2(0.212, 0.057), 0.005, METAL)
	box(Vector3(0, 0, 0.002), Vector3(0.208, 0.053, 0.022), "0f0f13")
	screen_on("Radio", place, Vector2(0.194, 0.0535), 0.0138)
	# Links vom Lenkrad: runder Lüfter, Lichtschalter, Wippschalter
	place = _on(-0.525, -0.3065)
	_vent(0.034, METAL, PIPING)
	place = _on(-0.448, -0.300)
	cylinder(Vector3(0, 0, 0.004), 0.019, 0.008, "0e0e12", Vector3(90, 0, 0), 12)
	cylinder(Vector3(0, 0, 0.014), 0.014, 0.020, "33353e", Vector3(90, 0, 0), 10)
	box(Vector3(0.004, 0.005, 0.025), Vector3(0.003, 0.015, 0.003), "f7f7f200", Vector3(0, 0, -40))
	for i in 3:
		place = _on(-0.398 + i * 0.0405, -0.300)
		_rocker(["5fd35a00", "ff8a1a00", "e8291c00"][i])
	# Beifahrerseite: Lüfter, Handschuhfach mit Griff und Schriftzug
	place = _on(1.215, -0.3085)
	_vent(0.034, METAL, PIPING)
	_groove(0.83, 1.14, -0.275, -0.342, "08080a")
	place = _on(0.90, -0.293)
	box(Vector3(0, 0, 0.004), Vector3(0.05, 0.012, 0.010), METAL)
	screen_on("Badge", _on(1.075, -0.310), Vector2(0.070, 0.045), 0.006)
	# Türen: Zuggriff über der Armlehne, Lautsprecher darunter
	for right: bool in [false, true]:
		place = _on_door(-0.26, -0.320, right)
		rod(Vector3(-0.07, 0, 0.004), Vector3(-0.055, 0, 0.030), 0.007, METAL)
		rod(Vector3(-0.055, 0, 0.030), Vector3(0.055, 0, 0.030), 0.008, METAL)
		rod(Vector3(0.055, 0, 0.030), Vector3(0.07, 0, 0.004), 0.007, METAL)
	place = Transform3D.IDENTITY
	_cage(CAGE, PAD)   # schwarzes Polster dort, wo Zeit und Ansagen stehen
	_visor(0.62, 1.10, "3d3e47")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.21, 0.056), DARK)
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "2b4fa8", "5a2f1c")
	rod(Vector3(0, -0.40, -0.64), Vector3(0, -0.365, -0.50), 0.040, PAD, 12)   # Lenksäule
	add("Room")
	_dice(Vector3(0.45, 0.145, -0.555), PIPING)
	_wheel({"rim": "141418", "thick": 0.0175, "spokes": [[198.0, 0.032], [342.0, 0.032], [235.0, 0.032], [305.0, 0.032]], "spoke": DARK, "mark": PIPING})
	_hands("5a2f1c", "d9dce2", "2b4fa8")
	_glass(0.30)


## A: Werkswagen. Beflocktes schwarzes Brett mit gelber Kante, weißer Käfig, ein großer Drehzahlmesser, Ladedruck,
## Wegmesser und eine Schalttafel vor dem Beifahrer
func _werk() -> void:
	const FELT := "1f2026"
	const YELLOW := "ffc714"
	const ALU := "9aa1ab"
	const DARK := "141519"
	info = {"eye": Vector3(-0.35, 0.55, 0.12), "fov": 62.0, "badge": "B8", "radio": "ffc81e", "radio_face": "17181d", "trip": "ffc81e",
		"dial": {"mark": "f3f3ee", "num": "f3f3ee", "face": "101014", "rim": "8d929c", "needle": "ffc81e", "gear": "ffc81e", "kmh": "f3f3ee", "hub": "0d0c10"}}
	soft = 0.45
	smooth = 0.90
	wheel_r = 0.176
	wheel_at = Vector3(0, -0.340, -0.448)
	_shell("26272d", "34353d", 0.30)
	_around([[-0.62, -0.555, 12, -0.226, 0.014, -0.375, 0.5], [-0.24, -0.570, 0, -0.226, 0.014, -0.400, 0.5], [-0.16, -0.552, 0, -0.192, 0.042, -0.425, 0.5],
		[0.16, -0.552, 0, -0.192, 0.042, -0.425, 0.5], [0.24, -0.566, 0, -0.178, 0.026, -0.412, 0.5], [0.56, -0.560, -6, -0.178, 0.026, -0.410, 0.5],
		[0.68, -0.572, 0, -0.226, 0.014, -0.385, 0.5], [1.18, -0.565, -8, -0.228, 0.014, -0.375, 0.5]], {"fat": 0.8})
	_dashboard({"top": FELT, "crest": "2b2c34", "edge": YELLOW, "inside": "17181d", "trim": YELLOW, "pad": "26272e", "piping": YELLOW, "knee": "1b1c21"})
	_dial("Rpm", _on(0.0, -0.3065), 0.067, ALU, 0.8)
	screen_on("Lamps", _on(0.118, -0.262), Vector2(0.044, 0.013))
	# Mitte: Tempo und Ladedruck, daneben der Öldruck, darunter Radio und Hauptschalter
	for i in 3:
		_dial(["Speed", "Boost", "Oil"][i], _on([0.292, 0.390, 0.482][i], -0.2545), [0.042, 0.038, 0.038][i], ALU, 0.7)
	place = _on(0.364, -0.3335)
	_frame(Vector2(0.196, 0.052), 0.004, ALU)
	box(Vector3(0, 0, 0.002), Vector3(0.192, 0.049, 0.022), "17181d")
	screen_on("Radio", place, Vector2(0.178, 0.0490), 0.0138)
	place = _on(0.518, -0.3335)
	_mark("Hauptschalter", Vector2(0.050, 0.050), 0.026, true)
	cylinder(Vector3(0, 0, 0.002), 0.025, 0.004, YELLOW, Vector3(90, 0, 0), 16)
	cylinder(Vector3(0, 0, 0.012), 0.014, 0.022, "e8291c", Vector3(90, 0, 0), 12)
	box(Vector3(0, 0, 0.026), Vector3(0.040, 0.011, 0.010), "e8291c", Vector3(0, 0, 35))
	# Links: Wegmesser wie im Roadbook-Auto, runder Lüfter
	place = _on(-0.375, -0.3170)
	_frame(Vector2(0.164, 0.060), 0.005, ALU)
	screen_on("Trip", place, Vector2(0.158, 0.057), 0.007)
	place = _on(-0.530, -0.3170)
	_vent(0.033, ALU, YELLOW)
	# Beifahrer: Schalttafel mit zwei Reihen Kippschaltern und Sicherungen, Schriftzug
	place = _on(0.90, -0.318)
	_plate(Vector2(0.300, 0.084), ALU, "5a606a")
	var plate := place
	for i in 5:
		place = plate.translated_local(Vector3(-0.122 + i * 0.045, 0.016, 0.005))
		_toggle(["e8291c", "", YELLOW, "", ""][i])
	place = plate.translated_local(Vector3(-0.025, -0.022, 0.004))
	_fuses(9, 0.022)
	for i in 3:
		place = plate.translated_local(Vector3(0.118, 0.024 - i * 0.022, 0.004))
		box(Vector3(0, 0, 0.003), Vector3(0.030, 0.014, 0.004), ["5fd35a00", "ffc81e00", "e8291c00"][i])
	screen_on("Badge", _on(1.120, -0.318), Vector2(0.070, 0.045), 0.006)
	_defrost(-0.62, 1.16, 0.30, DARK, "3a3b43")
	_doors(ALU, DARK, "bare")
	_cage("eeeee8", "17171b", "x")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.23, 0.052), DARK)
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "c4221d", "f3f3ee")
	rod(Vector3(0, -0.44, -0.64), Vector3(0, -0.385, -0.49), 0.030, DARK, 12)
	add("Room")
	_medal(Vector3(0.45, 0.150, -0.555), "e8291c", "ffc81e", "e0b43a")
	_wheel({"rim": "17181c", "thick": 0.0180, "spokes": [[198.0, 0.034], [342.0, 0.034], [270.0, 0.036]], "spoke": "2b2c34", "holes": "0d0d10", "mark": YELLOW, "hub": YELLOW, "hub_r": 0.032})
	_hands("f3f3ee", YELLOW, "c4221d", {"knuckles": "c9ced6", "stripe": YELLOW})
	_glass(0.30)


## C: Blech und Käfig. Alles in Wagenfarbe, schwarzer Käfig mit gelbem Polster, weiße Uhren, Schaltlampen, offene Kabel
func _blech() -> void:
	const PAINT := "b01c20"
	const DEEP := "7d1216"
	const ALU := "9aa1ab"
	const DARK := "15161a"
	info = {"eye": Vector3(-0.35, 0.55, 0.12), "fov": 62.0, "badge": "8", "radio": "ff8a1a", "radio_face": "1a1212",
		"dial": {"mark": "15161a", "num": "15161a", "face": "eceff1", "rim": "15161a", "needle": "e8291c", "gear": "ff5a4a", "kmh": "f7f7f2", "hub": "15161a"}}
	soft = 0.25
	smooth = 0.95
	wheel_r = 0.170
	wheel_at = Vector3(0, -0.338, -0.440)
	_shell("8f1519", "a5191d", 0.30)
	_around([[-0.62, -0.555, 12, -0.226, 0.014, -0.375, 0.5], [-0.24, -0.570, 0, -0.226, 0.014, -0.400, 0.5], [-0.16, -0.552, 0, -0.192, 0.042, -0.425, 0.5],
		[0.16, -0.552, 0, -0.192, 0.042, -0.425, 0.5], [0.24, -0.566, 0, -0.178, 0.026, -0.412, 0.5], [0.56, -0.560, -6, -0.178, 0.026, -0.410, 0.5],
		[0.68, -0.572, 0, -0.226, 0.014, -0.385, 0.5], [1.18, -0.565, -8, -0.228, 0.014, -0.375, 0.5]], {"fat": 0.8})
	_dashboard({"top": PAINT, "crest": "c4262a", "edge": DEEP, "inside": "8f1519", "trim": DARK, "pad": "96171b", "piping": DARK, "knee": DEEP})
	_dial("Rpm", _on(0.0, -0.3065), 0.067, DARK, 0.8)
	place = Transform3D(Basis.looking_at(Vector3(0, -0.166, -0.60).normalized()), Vector3(0, -0.166, -0.60))   # Schaltlampen über dem Kranz
	box(Vector3(0, 0, 0.001), Vector3(0.190, 0.024, 0.010), DARK)
	screen_on("Shift", place, Vector2(0.180, 0.0197), 0.007)
	screen_on("Lamps", _on(0.118, -0.262), Vector2(0.044, 0.013))
	# Mitte: Aluplatte mit zwei Uhren, zwei Tastern und dem Radio
	for i in 3:
		_dial(["Boost", "Oil", "Speed"][i], _on([0.290, 0.384, 0.480][i], -0.2545), [0.038, 0.038, 0.042][i], DARK, 0.7)
	place = _on(0.364, -0.3335)
	_mark("Radiohalter", Vector2(0.200, 0.052), 0.019)
	box(Vector3(0, 0, 0.008), Vector3(0.196, 0.052, 0.022), "1a1212")
	screen_on("Radio", place, Vector2(0.180, 0.0496), 0.0205)
	for i in 2:
		place = _on(0.508, -0.3190 - i * 0.034)
		cylinder(Vector3(0, 0, 0.004), 0.0145, 0.008, DARK, Vector3(90, 0, 0), 14)
		cylinder(Vector3(0, 0, 0.011), 0.0110, 0.010, ["3fbf4a", "e8291c"][i], Vector3(90, 0, 0), 12)
	# Links: genietete Platte mit Kippschaltern, daneben ein Streifen Klebeband
	place = _on(-0.435, -0.3170)
	_plate(Vector2(0.300, 0.076), ALU, "5a606a")
	var plate := place
	for i in 6:
		place = plate.translated_local(Vector3(-0.098 + i * 0.038, 0.014, 0.005))
		_toggle("e8291c" if i == 0 else "")
	place = plate.translated_local(Vector3(-0.020, -0.020, 0.004))
	_fuses(9, 0.022)
	# Beifahrer: Startnummer, dahinter der offene Kabelbaum
	place = _on(0.86, -0.318)
	box(Vector3(0, 0, 0.004), Vector3(0.150, 0.080, 0.003), "f7f7f2")
	screen_on("Badge", place, Vector2(0.090, 0.058), 0.008)
	place = Transform3D.IDENTITY
	for i in 4:
		var y := -0.296 - i * 0.012
		cable([_on(0.965, y).translated_local(Vector3(0, 0, 0.004)).origin, _on(1.06, y - 0.004).translated_local(Vector3(0, 0, 0.010)).origin,
			_on(1.165, y).translated_local(Vector3(0, 0, 0.004)).origin], 0.0045, ["ffc714", "2a6fd6", "f3f3ee", "3fbf4a"][i])
	place = _on_top(-0.40, 0.60)
	_sticker(Vector2(0.200, 0.040), "eef2f4", [[0.22, 0.14, "2a5fc0"], [-0.22, 0.14, "e8291c"]], 3)
	place = _on_top(0.92, 0.60)
	_sticker(Vector2(0.120, 0.048), "ffc714", [[0.0, 0.30, DARK]], -6)
	_doors(DARK, DEEP, "bare")
	_cage("1a1b20", "ffc714", "x")
	_net(DARK)
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.23, 0.052), DARK)
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "e8ecef", "ffc714")
	rod(Vector3(0, -0.44, -0.64), Vector3(0, -0.385, -0.49), 0.030, ALU, 12)
	add("Room")
	_tree(Vector3(0.45, 0.145, -0.555), "ffc714")
	_wheel({"rim": "1a1b20", "thick": 0.0185, "spokes": [[196.0, 0.034], [344.0, 0.034], [270.0, 0.036]], "spoke": ALU, "holes": "5a606a", "mark": "e8291c", "hub": DARK, "hub_r": 0.034})
	_hands("ffc714", DARK, "e8ecef", {"knuckles": "c99a10", "stripe": DARK})
	_glass(0.30)
