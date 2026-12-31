extends "res://tools/cockpits/kit.gd"
## Warneck D36: ausgeräumtes Drift-Coupé, der Fahrer sitzt allein


func rooms() -> Dictionary:
	return {"d36": _drift}


## Blankes Brett mit Flockstoff, türkiser Käfig, tiefes Wildlederlenkrad, Schaltlampen, Fliegerhebel für die Handbremse,
## Schalttafel, statt des Beifahrers Feuerlöscher und Netz, am Spiegel ein Glücksbeutel
func _drift() -> void:
	const FELT := "1c1d22"
	const TEAL := "19a7a0"
	const PINK := "ff5aa8"
	const STEEL := "3a3d46"
	info = {"eye": Vector3(-0.34, 0.51, 0.16), "fov": 62.0, "badge": "36", "mirror": Vector3(0, 0.80, 2.25), "radio": "4cf0e0", "radio_face": "12181a",
		"dial": {"mark": "f3f3ee", "num": "f3f3ee", "face": "0d0e11", "rim": "3a3d46", "needle": "ff5aa8", "gear": "4cf0e0", "kmh": "f3f3ee", "hub": "08080a"}}
	soft = 0.60
	wheel_r = 0.170
	wheel_at = Vector3(0, -0.336, -0.430)
	_shell("17181c", "2c2e35", 0.29)
	_around([[-0.62, -0.550, 14, -0.238, 0.020, -0.368, 0.7], [-0.25, -0.566, 0, -0.232, 0.026, -0.402, 0.7], [-0.13, -0.548, 0, -0.190, 0.062, -0.430, 0.7],
		[0.13, -0.548, 0, -0.190, 0.062, -0.430, 0.7], [0.25, -0.562, -6, -0.182, 0.034, -0.418, 0.7], [0.56, -0.548, -11, -0.184, 0.030, -0.410, 0.7],
		[0.70, -0.572, 0, -0.234, 0.022, -0.378, 0.7], [1.18, -0.568, -10, -0.238, 0.020, -0.366, 0.7]], {"fat": 0.8})
	_dashboard({"top": FELT, "crest": "25262c", "edge": "101114", "inside": "17181c", "trim": TEAL, "pad": "25262c", "piping": TEAL, "knee": "2c2e35"})
	_dial("Rpm", _on(-0.070, -0.310), 0.071, STEEL)
	_dial("Speed", _on(0.085, -0.312), 0.058, STEEL)
	screen_on("Lamps", _on(0.014, -0.246), Vector2(0.050, 0.0145))
	place = Transform3D(Basis.looking_at(Vector3(0, -0.150, -0.60).normalized()), Vector3(0, -0.150, -0.60))
	box(Vector3(0, 0, 0.001), Vector3(0.196, 0.025, 0.010), "101114")
	screen_on("Shift", place, Vector2(0.186, 0.0203), 0.007)
	# Mitte: drei Zusatzuhren auf Lochblech, darunter das Radio
	for i in 3:
		_dial(["Boost", "Oil", "Volt"][i], _on(0.320 + i * 0.086, -0.2520), 0.036, TEAL, 0.8)
	place = _on(0.392, -0.3265)
	_plate(Vector2(0.250, 0.058), STEEL, "8d929c")
	box(Vector3(0, 0, 0.002), Vector3(0.192, 0.0470, 0.020), "12181a")
	screen_on("Radio", place, Vector2(0.176, 0.0485), 0.0138)
	# Links: Schalttafel mit Kippschaltern, Startknopf und Notaus
	place = _on(-0.396, -0.318)
	_plate(Vector2(0.276, 0.072), STEEL, "8d929c")
	var plate := place
	for i in 5:
		place = plate.translated_local(Vector3(-0.112 + i * 0.0335, 0.008, 0.004))
		_toggle(PINK if i == 0 else ("" if i % 2 else TEAL))
	place = plate.translated_local(Vector3(-0.048, -0.0265, 0.005))
	box(Vector3(0, 0, 0.0005), Vector3(0.156, 0.010, 0.001), "e4e9ed")
	place = plate.translated_local(Vector3(0.066, 0.002, 0.005))
	cylinder(Vector3(0, 0, 0.004), 0.018, 0.008, "101114", Vector3(90, 0, 0), 14)
	cylinder(Vector3(0, 0, 0.010), 0.013, 0.010, "5fd35a00", Vector3(90, 0, 0), 12)
	place = plate.translated_local(Vector3(0.108, 0.002, 0.005))
	cylinder(Vector3(0, 0, 0.004), 0.018, 0.008, YELLOW_RING, Vector3(90, 0, 0), 14)
	cylinder(Vector3(0, 0, 0.013), 0.014, 0.016, "e8291c", Vector3(90, 0, 0), 12)
	place = _on(-0.582, -0.316)
	_vent(0.024, STEEL, TEAL)
	# Beifahrerseite: glattes Blech mit Startnummer und Streifen
	place = _on(0.900, -0.304)
	box(Vector3(0, 0, 0.002), Vector3(0.330, 0.066, 0.004), "f3f3ee")
	for i in 3:
		box(Vector3(0.090 + i * 0.026, 0, 0.0045), Vector3(0.015, 0.066, 0.002), [TEAL, PINK, TEAL][i], Vector3(0, 0, -18))
	place = place.translated_local(Vector3(-0.070, 0, 0))
	screen_on("Badge", place, Vector2(0.076, 0.0490), 0.008)
	place = Transform3D.IDENTITY
	_defrost(-0.30, 1.20, 0.30, "0a0a0c", "2c2e35")
	place = _on_top(0.62, 0.62)
	_sticker(Vector2(0.200, 0.030), TEAL, [[0.0, 0.26, PINK]], 0)
	_doors(TEAL, "17181c", "bare")
	_cage(TEAL, "17171b", "y", 0.022)
	_mirror(Vector3(0.45, 0.165, -0.55), Vector2(0.27, 0.046), "101114")
	_flying_e(Vector3(0.215, -0.470, -0.395), STEEL, PINK)
	rod(Vector3(0, -0.40, -0.64), Vector3(0, -0.358, -0.48), 0.036, STEEL, 12)
	add("Room")
	_charm(Vector3(0.45, 0.140, -0.555))
	_wheel({"rim": "232228", "thick": 0.0185, "spokes": [[200.0, 0.030], [340.0, 0.030], [270.0, 0.032]], "spoke": "15161a", "holes": "5a5f6a", "mark": PINK, "hub": TEAL, "hub_r": 0.034, "pads": [[200.0, PINK], [340.0, "5fd35a"]]})
	_hands("17181c", TEAL, "e4e9ed", {"knuckles": TEAL, "stripe": PINK})
	_glass(0.29)


const YELLOW_RING := "ffc81e"


## Stehender Hebel der hydraulischen Handbremse, gleich neben dem Lenkrad
func _flying_e(at: Vector3, steel: String, grip: String) -> void:
	box(at, Vector3(0.050, 0.060, 0.110), steel)
	cylinder(at + Vector3(0, 0.034, 0.010), 0.013, 0.060, "8d929c", Vector3(0, 0, 90), 10)
	var top := at + Vector3(0.004, 0.225, 0.052)
	rod(at + Vector3(0, 0.030, 0.010), top, 0.0085, "8d929c", 8)
	rod(at + Vector3(0.003, 0.140, 0.036), top + (top - at).normalized() * 0.012, 0.0155, grip, 10)
	for k in 4:
		var p := (at + Vector3(0.003, 0.150, 0.0375)).lerp(top, k / 3.6)
		rod(p, p + (top - at).normalized() * 0.005, 0.0168, "17181c", 10)
	rod(at + Vector3(-0.012, 0.0, -0.055), at + Vector3(-0.012, -0.03, -0.150), 0.006, "e8291c", 6)


## Glücksbeutel aus Stoff: rotes Säckchen mit heller Schleife und Goldrand
func _charm(at: Vector3) -> void:
	_string(0.050, "f2f2ec")
	box(Vector3(0, -0.092, 0), Vector3(0.036, 0.050, 0.010), "d2261c")
	box(Vector3(0, -0.063, 0), Vector3(0.026, 0.012, 0.009), "d2261c")
	box(Vector3(0, -0.092, 0.0052), Vector3(0.018, 0.034, 0.001), "f3e2a8")
	for k in 3:
		box(Vector3(0, -0.083 - k * 0.009, 0.0060), Vector3(0.010, 0.0032, 0.001), "7a1410")
	box(Vector3(0, -0.119, 0), Vector3(0.037, 0.004, 0.011), "e0b43a")
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 0.010, -0.056, 0.002), Vector3(0.018, 0.009, 0.007), "f7f7f2", Vector3(0, 0, s * 24))
		box(Vector3(s * 0.006, -0.071, 0.006), Vector3(0.004, 0.022, 0.002), "f7f7f2", Vector3(0, 0, s * 10))
	add("Dangle", root_node, at)
