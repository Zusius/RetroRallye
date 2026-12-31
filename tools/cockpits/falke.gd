extends "res://tools/cockpits/kit.gd"
## Falke: Straßensportler der 80er mit Überrollkäfig


func rooms() -> Dictionary:
	return {"falke": _room}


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
