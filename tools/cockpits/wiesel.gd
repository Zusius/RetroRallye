extends "res://tools/cockpits/kit.gd"
## Wiesel: kleines, billiges Startauto

const SKIN := "c58a63"
const EYE := Vector3(-0.33, 0.55, 0.12)


func rooms() -> Dictionary:
	return {"wiesel": _slalom, "wiesel_a": _oma, "wiesel_b": _bastel}


## A: Omas Erstwagen. Lackiertes Blech, Chrom, Bandtacho, offene Ablage, dünnes weißes Lenkrad
func _oma() -> void:
	const PETROL := "1d4550"
	const CHROME := "c3c9d2"
	const PAINT := "e4e9ed"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "radio": "9fe8c0", "radio_face": "23282e",
		"dial": {"mark": "eef2f4", "num": "eef2f4", "face": "16262c", "rim": "c3c9d2", "needle": "ff5a2a", "gear": "ffc81e", "kmh": "eef2f4", "hub": "0f1a1e"}}
	wheel_r = 0.203
	wheel_tilt = 25.0
	wheel_at = Vector3(0, -0.360, -0.450)
	_shell("2a5966", "c9d3d8", 0.30)
	_around([[-0.62, -0.552, 12, -0.236, 0.110, -0.338, 1.0, 1.0], [-0.46, -0.566, 3, -0.238, 0.120, -0.338, 1.0, 1.0], [-0.29, -0.564, 0, -0.234, 0.100, -0.345, 1.0, 0.8],
		[-0.15, -0.550, 0, -0.203, 0.055, -0.415, 1.0], [0.15, -0.550, 0, -0.203, 0.055, -0.415, 1.0], [0.27, -0.562, 0, -0.232, 0.040, -0.405, 1.0],
		[0.58, -0.566, 0, -0.236, 0.040, -0.405, 1.0], [0.70, -0.566, 0, -0.238, 0.110, -0.338, 1.0, 1.0], [1.18, -0.560, -8, -0.238, 0.110, -0.338, 1.0, 1.0]])
	_dashboard({"top": PETROL, "crest": "2a5966", "edge": "17363f", "inside": PAINT, "trim": "16333b", "pad": PETROL, "piping": CHROME})
	# Bandtacho, darunter Drehzahl und die Uhr mit der echten Zeit
	place = _on(0.0, -0.257)
	_frame(Vector2(0.236, 0.046), 0.005, CHROME)
	screen_on("Band", place, Vector2(0.234, 0.044), 0.008)
	_dial("Rpm", _on(-0.062, -0.327), 0.048, CHROME)
	_dial("Clock", _on(0.062, -0.327), 0.044, CHROME)
	screen_on("Lamps", _on(0.0, -0.295), Vector2(0.044, 0.013))
	# Mitte: Heizungsschieber, Radio mit Chrom
	place = _on(0.414, -0.284)
	box(Vector3(0, 0, 0.001), Vector3(0.25, 0.040, 0.006), "23282e")
	for i in 3:
		box(Vector3(0, 0.012 - i * 0.012, 0.005), Vector3(0.21, 0.003, 0.002), ["d8262b", "ffc81e", "2f8fd6"][i])
		box(Vector3([-0.06, 0.05, -0.02][i], 0.012 - i * 0.012, 0.010), Vector3(0.012, 0.011, 0.012), CHROME)
	place = _on(0.414, -0.336)
	_frame(Vector2(0.240, 0.074), 0.006, CHROME)
	box(Vector3(0, 0, 0.002), Vector3(0.236, 0.070, 0.020), "23282e")
	screen_on("Radio", place, Vector2(0.228, 0.062), 0.0128)
	# Ablage links: gefaltete Karte, Pfefferminzdose, Sonnenbrille
	place = _shelf(-0.52, 0.55, 14)
	box(Vector3(0, 0.008, 0), Vector3(0.115, 0.014, 0.070), "e9eef2")
	box(Vector3(0.012, 0.0155, 0), Vector3(0.070, 0.002, 0.052), "3f9a5a")
	box(Vector3(-0.038, 0.0155, 0), Vector3(0.018, 0.002, 0.052), "2f6fd6")
	place = _shelf(-0.40, 0.60, -20)
	cylinder(Vector3(0, 0.010, 0), 0.026, 0.020, "2f8fd6", Vector3.ZERO, 14)
	cylinder(Vector3(0, 0.0205, 0), 0.018, 0.002, "eef2f4", Vector3.ZERO, 12)
	place = _shelf(-0.325, 0.55, 8)
	for e: float in [-1.0, 1.0]:
		cylinder(Vector3(e * 0.020, 0.014, 0.010), 0.016, 0.004, "101014", Vector3(80, 0, 0), 12)
	box(Vector3(0, 0.017, 0.010), Vector3(0.012, 0.003, 0.004), "b03040")
	# Rechts: Taschentücher unter der Häkeldecke, Vase mit Blume, Deckchen
	place = _shelf(0.93, 0.5, -10)
	box(Vector3(0, 0.024, 0), Vector3(0.150, 0.048, 0.080), "e07a9a")
	for i in 6:
		box(Vector3(-0.0625 + i * 0.025, 0.010, 0.0405), Vector3(0.014, 0.014, 0.002), "f7d3de")
	face([Vector3(-0.03, 0.048, 0), Vector3(0.03, 0.048, 0), Vector3(0.012, 0.085, 0.006)], Vector3.BACK, Color("ffffff"))
	place = _ledge(0.285, 0.80)
	cylinder(Vector3(0, 0.018, 0), 0.010, 0.040, CHROME, Vector3.ZERO, 8)
	rod(Vector3(0, 0.03, 0), Vector3(0.010, 0.085, 0.004), 0.002, "3f9a3a", 4)
	for i in 6:
		var a := TAU * i / 6.0
		cylinder(Vector3(0.010 + cos(a) * 0.013, 0.090 + sin(a) * 0.013, 0.006), 0.0085, 0.003, "f2f5f7", Vector3(90, 0, 0), 7)
	cylinder(Vector3(0.010, 0.090, 0.009), 0.007, 0.004, "ffc81e", Vector3(90, 0, 0), 8)
	_doors(CHROME, "f2f5f7", "chrome")
	place = Transform3D.IDENTITY
	_visor(-0.62, 0.34, "2a5966")
	_visor(0.62, 1.10, "2a5966")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.21, 0.056), CHROME)
	_codriver(Vector3(0.80, -0.360, -0.375), Vector3(-38, -28, 0), "3a7a5a", SKIN)
	rod(Vector3(0, -0.41, -0.64), Vector3(0, -0.375, -0.49), 0.034, "17363f", 12)
	add("Room")
	_weasel(Vector3(0.45, 0.145, -0.555), "8a5230", "f7f5f2")
	_wheel({"rim": "e4e9ed", "thick": 0.0105, "spokes": [[196.0, 0.020], [344.0, 0.020]], "spoke": CHROME, "horn": CHROME, "hub": "1d4550", "hub_r": 0.036})
	_hands(SKIN, "7a2436", "8c2c40", {"stripe": "e4e9ed"})
	_glass(0.30)


## B: Bastelbude. Eckiges Plastik, Teile aus anderen Autos, Klebeband, Kassettenrekorder, Kaffee
func _bastel() -> void:
	const PLASTIC := "2d3038"
	const TAPE := "aeb4bd"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "radio": "ff5a2a", "radio_face": "7d838e",
		"dial": {"mark": "eef2f4", "num": "eef2f4", "face": "121318", "rim": "4a4d57", "needle": "4cc9ff", "gear": "4cc9ff", "kmh": "eef2f4", "hub": "0c0c10"}}
	soft = 0.35
	smooth = 0.93
	_shell("d6dce2", "aeb6be", 0.30)
	_around([[-0.62, -0.552, 12, -0.236, 0.090, -0.338, 0.8, 1.0], [-0.34, -0.568, 0, -0.238, 0.100, -0.338, 0.8, 1.0], [-0.24, -0.560, 0, -0.232, 0.055, -0.40, 0.8, 0.3],
		[-0.19, -0.548, 0, -0.194, 0.066, -0.43, 0.8], [0.19, -0.548, 0, -0.194, 0.066, -0.43, 0.8], [0.25, -0.562, -4, -0.224, 0.060, -0.41, 0.8],
		[0.60, -0.552, -8, -0.224, 0.060, -0.40, 0.8], [0.68, -0.570, 0, -0.238, 0.110, -0.338, 0.8, 1.0], [1.18, -0.562, -8, -0.238, 0.110, -0.338, 0.8, 1.0]], {"fat": 1.4})
	_dashboard({"top": PLASTIC, "crest": "3b3f49", "edge": "202228", "inside": "1c1e23", "trim": "15161a", "pad": "343842"})
	for g: Array in [["Rpm", -0.075], ["Speed", 0.075]]:
		_dial(g[0], _on(g[1], -0.314), 0.070, "4a4d57")
	screen_on("Lamps", _on(0.0, -0.250), Vector2(0.062, 0.018))
	# Kassettenrekorder steckt im Radioschacht: Lautsprecher, Tasten, Antenne
	place = _on(0.405, -0.314)
	box(Vector3(0, 0, 0.012), Vector3(0.352, 0.118, 0.045), "7d838e")
	box(Vector3(0, 0.060, 0.012), Vector3(0.300, 0.004, 0.030), "a9afb9")
	for e: float in [-1.0, 1.0]:
		cylinder(Vector3(e * 0.131, -0.006, 0.035), 0.040, 0.004, "15161a", Vector3(90, 0, 0), 16)
		cylinder(Vector3(e * 0.131, -0.006, 0.0375), 0.016, 0.003, "ff5a2a", Vector3(90, 0, 0), 10)
	for i in 5:
		box(Vector3(-0.052 + i * 0.026, 0.045, 0.037), Vector3(0.021, 0.014, 0.010), "e4e9ed" if i != 2 else "d8262b")
	screen_on("Radio", place, Vector2(0.170, 0.047), 0.0355)
	var clip := place
	place = Transform3D.IDENTITY
	rod(clip * Vector3(0.16, 0.06, 0.01), Vector3(0.70, -0.02, -0.66), 0.0025, "d5d8de", 5)
	cable([clip * Vector3(-0.17, -0.03, 0.02), clip * Vector3(-0.20, -0.055, 0.03), clip * Vector3(-0.17, -0.085, 0.02)], 0.004, "0c0c0f")
	# Ladedruck im Becher an der Säule, Kabel mit Klebeband
	_cup("Boost", Vector3(-0.560, -0.165, -0.640), 0.036, "1c1e23", "4a4d57")
	place = Transform3D.IDENTITY
	cable([Vector3(-0.575, -0.20, -0.67), Vector3(-0.60, -0.235, -0.66), Vector3(-0.56, -0.245, -0.60)], 0.004, "d8262b")
	# Ablage: Pappbecher, Kassetten kreuz und quer, Schraubendreher
	place = _shelf(-0.545, 0.55)
	cylinder(Vector3(0, 0.032, 0), 0.026, 0.064, "e8ecef", Vector3.ZERO, 14)
	cylinder(Vector3(0, 0.030, 0), 0.0275, 0.026, "8a4a24", Vector3.ZERO, 14)
	cylinder(Vector3(0, 0.066, 0), 0.029, 0.006, "3a3d46", Vector3.ZERO, 14)
	for q: Array in [[-0.445, "ff3fb4", 8, 0], [-0.440, "ffc81e", -16, 1], [-0.335, "5fd35a", 24, 0]]:
		place = _shelf(q[0], 0.55, q[2]) * Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.25), Vector3(0, 0.010 + 0.018 * int(q[3]), 0))
		_tape(q[1])
	for i in 7:
		place = _shelf(0.78 + i * 0.022, 0.5) * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.034, 0))
		box(Vector3.ZERO, Vector3(0.080, 0.066, 0.016), "1a1a1e")
		box(Vector3(-0.0405, 0, 0), Vector3(0.002, 0.056, 0.012), ["ff3fb4", "4cc9ff", "ffc81e", "5fd35a", "ff5a2a", "eef2f4", "b06ae0"][i])
	place = _shelf(1.04, 0.5, 30)
	rod(Vector3(-0.05, 0.012, 0), Vector3(0.0, 0.012, 0), 0.010, "d8262b", 8)
	rod(Vector3(0.0, 0.012, 0), Vector3(0.09, 0.012, 0), 0.003, "aeb4bd", 6)
	# Klebeband, Aufkleber, Merkzettel
	place = _on_top(-0.27, 0.80)
	_sticker(Vector2(0.030, 0.090), TAPE, [], 18)
	place = _on_top(0.262, 0.78)
	_sticker(Vector2(0.028, 0.100), TAPE, [], -12)
	_sticker(Vector2(0.028, 0.080), TAPE, [], 66)
	place = _on_top(-0.45, 0.55)
	_sticker(Vector2(0.110, 0.050), "ffc81e", [[0.0, 0.36, "101014"]], 6)
	place = _on_top(-0.62, 0.62)
	_sticker(Vector2(0.060, 0.060), "2a5fc0", [[0.2, 0.18, "eef2f4"], [-0.15, 0.18, "eef2f4"]], -10)
	place = _on_top(0.80, 0.60)
	_sticker(Vector2(0.140, 0.060), "d8262b", [[0.0, 0.30, "eef2f4"]], -5)
	place = _on_top(1.02, 0.55)
	_sticker(Vector2(0.080, 0.080), "5fd35a", [[0.1, 0.2, "101014"], [-0.2, 0.2, "101014"]], 12)
	for q: Array in [[0.205, "fff06a", 7], [0.243, "ff9ad0", -9]]:
		place = _on(q[0], -0.262)
		_sticker(Vector2(0.032, 0.032), q[1], [[0.22, 0.07, "5a5d67"], [0.0, 0.07, "5a5d67"], [-0.22, 0.07, "5a5d67"]], q[2])
	_doors("aeb4bd", "15161a")
	_visor(-0.62, 0.34, "2d3038")
	_visor(0.62, 1.10, "3a3f4a")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.21, 0.056), "15161a")
	_codriver(Vector3(0.80, -0.360, -0.375), Vector3(-38, -28, 0), "d8862b", SKIN)
	rod(Vector3(0, -0.40, -0.64), Vector3(0, -0.365, -0.50), 0.040, "15161a", 12)
	add("Room")
	_tree(Vector3(0.45, 0.145, -0.555), "2f9a4a")
	_wheel({"rim": "1a1b20", "wood": "202229", "thick": 0.0155, "spokes": [[205.0, 0.030], [335.0, 0.030], [270.0, 0.034]], "spoke": "aeb4bd", "holes": "2d3038", "mark": TAPE})
	_hands(SKIN, "35507e", "41639c", {"watch": "15161a"})
	_glass(0.30)


## C: Slalom-Umbau. Nacktes weißes Blech, blauer Käfig, großer Drehzahlmesser, Schaltlampen
func _slalom() -> void:
	const PAINT := "c3cbd3"
	const BLUE := "2a5fc0"
	const ALU := "9aa1ab"
	info = {"eye": EYE, "fov": 62.0, "badge": "27", "radio": "4cc9ff", "radio_face": "1a1c22",
		"dial": {"mark": "15161a", "num": "15161a", "face": "e8ecef", "rim": "2a5fc0", "needle": "e8291c", "gear": "f7f7f2", "kmh": "f7f7f2", "hub": "15161a"}}
	soft = 0.30
	smooth = 0.95
	wheel_r = 0.168
	wheel_at = Vector3(0, -0.338, -0.440)
	_shell("cfd6dc", "c4ccd3", 0.30)
	_around([[-0.62, -0.555, 12, -0.226, 0.014, -0.375, 0.5], [-0.24, -0.570, 0, -0.226, 0.014, -0.400, 0.5], [-0.16, -0.552, 0, -0.192, 0.042, -0.425, 0.5],
		[0.16, -0.552, 0, -0.192, 0.042, -0.425, 0.5], [0.24, -0.566, 0, -0.178, 0.026, -0.412, 0.5], [0.56, -0.560, -6, -0.178, 0.026, -0.410, 0.5],
		[0.68, -0.572, 0, -0.226, 0.014, -0.385, 0.5], [1.18, -0.565, -8, -0.228, 0.014, -0.375, 0.5]], {"fat": 0.8})
	_dashboard({"top": PAINT, "crest": "d5dce2", "edge": BLUE, "inside": "b7c0c9", "trim": BLUE, "pad": "aab4be", "piping": BLUE, "knee": "9aa4ae"})
	_dial("Rpm", _on(0.0, -0.3065), 0.067, "15161a", 0.8)
	place = Transform3D(Basis.looking_at(Vector3(0, -0.166, -0.60).normalized()), Vector3(0, -0.166, -0.60))   # Schaltlampen über dem Kranz
	box(Vector3(0, 0, 0.001), Vector3(0.190, 0.024, 0.010), "15161a")
	screen_on("Shift", place, Vector2(0.180, 0.0197), 0.007)
	screen_on("Lamps", _on(0.118, -0.262), Vector2(0.044, 0.013))
	for i in 3:
		_dial(["Speed", "Boost", "Oil"][i], _on([0.292, 0.390, 0.482][i], -0.2545), [0.042, 0.038, 0.038][i], "15161a", 0.7)
	# Schaltertafel links: Kippschalter, Sicherungen, Startknopf
	place = _on(-0.435, -0.3170)
	_plate(Vector2(0.330, 0.082), ALU, "5a606a")
	var plate := place
	for i in 5:
		place = plate.translated_local(Vector3(-0.135 + i * 0.038, 0.018, 0.005))
		_toggle("e8291c" if i == 0 else "")
	for i in 5:
		place = plate.translated_local(Vector3(-0.135 + i * 0.038, -0.006, 0.005))
		box(Vector3(0, 0, 0.001), Vector3(0.028, 0.007, 0.002), "ffc81e" if i % 2 == 0 else "eef2f4")
	place = plate.translated_local(Vector3(-0.059, -0.029, 0.004))
	_fuses(8, 0.022)
	place = plate.translated_local(Vector3(0.110, 0.0, 0.004))
	cylinder(Vector3(0, 0, 0.004), 0.030, 0.008, "15161a", Vector3(90, 0, 0), 16)
	cylinder(Vector3(0, 0, 0.012), 0.022, 0.012, "3fbf4a", Vector3(90, 0, 0), 14)
	# Walkman mit Klebeband, Not-Aus mit Zugring
	place = _on(0.364, -0.3335)
	_mark("Walkman", Vector2(0.224, 0.052), 0.019)
	box(Vector3(0, 0, 0.008), Vector3(0.196, 0.052, 0.022), "1a1c22")
	screen_on("Radio", place, Vector2(0.180, 0.0496), 0.0205)
	for e: float in [-1.0, 1.0]:
		place = _on(0.364 + e * 0.101, -0.3335).translated_local(Vector3(0, 0, 0.016))
		_sticker(Vector2(0.022, 0.062), "aeb4bd", [], e * 7)
	place = _on(0.518, -0.3335)
	_mark("Not-Aus", Vector2(0.050, 0.050), 0.026, true)
	cylinder(Vector3(0, 0, 0.002), 0.025, 0.004, "ffc81e", Vector3(90, 0, 0), 16)
	cylinder(Vector3(0, 0, 0.012), 0.014, 0.022, "e8291c", Vector3(90, 0, 0), 12)
	box(Vector3(0, 0, 0.026), Vector3(0.040, 0.011, 0.010), "e8291c", Vector3(0, 0, 35))
	# Beifahrerseite: Startnummer, Nieten, Feuerlöscherknopf
	place = _on(0.98, -0.318)
	_plate(Vector2(0.300, 0.084), ALU, "5a606a")
	place = _on(0.93, -0.318)
	box(Vector3(0, 0, 0.007), Vector3(0.110, 0.074, 0.002), "f7f7f2")
	screen_on("Badge", place, Vector2(0.084, 0.054), 0.012)
	place = _on(1.075, -0.318)
	cylinder(Vector3(0, 0, 0.012), 0.022, 0.014, "e8291c", Vector3(90, 0, 0), 14)
	place = _on_top(-0.40, 0.62)
	_sticker(Vector2(0.330, 0.034), BLUE, [], 0)
	place = _on_top(0.92, 0.62)
	_sticker(Vector2(0.330, 0.034), BLUE, [], 0)
	_doors(BLUE, "15161a", "bare")
	_cage(BLUE, "17171b", "x")
	_net("15161a")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.25, 0.050), "15161a")
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "e8ecef", BLUE)
	rod(Vector3(0, -0.44, -0.64), Vector3(0, -0.385, -0.49), 0.030, ALU, 12)
	add("Room")
	_medal(Vector3(0.45, 0.150, -0.555), BLUE, "f7f7f2", "e0b43a")
	_wheel({"rim": "2a2b31", "thick": 0.0185, "spokes": [[196.0, 0.034], [344.0, 0.034], [270.0, 0.036]], "spoke": ALU, "holes": "5a606a", "mark": "ffc81e", "hub": "15161a", "hub_r": 0.034})
	_hands(BLUE, "f2f5f7", "e4e9ed", {"knuckles": "1f4690", "stripe": "2a5fc0"})
	_glass(0.30)
