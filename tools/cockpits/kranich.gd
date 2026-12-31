extends "res://tools/cockpits/kit.gd"
## Kranich (Kazami GT28): JDM-Coupé, das Brett schwingt sich als Welle um den Fahrer


func rooms() -> Dictionary:
	return {"kranich": _tuner}


## Straßentuner der Neunziger: schwarzes Brett mit lila Einsätzen, drei Zusatzuhren in einem Schwung oben in der
## Mitte, Ladedruck am Fuß der Säule, Digitalanzeige, tiefes Dreispeichenlenkrad, Papierkranich am Spiegel
func _tuner() -> void:
	const BLACK := "1b1a22"
	const VIOLET := "5a2a9a"
	const PINK := "ff5aa8"
	const GOLD := "e0b43a"
	info = {"eye": Vector3(-0.34, 0.52, 0.12), "fov": 62.0, "badge": "99", "mirror": Vector3(0, 0.95, 2.15), "radio": "ff5aa8", "radio_face": "17151f", "eq": "8a5aff", "eq_top": "ff5aa8",
		"dial": {"mark": "f3f3ee", "num": "f3f3ee", "face": "14111c", "rim": "8a6ad0", "needle": "ff5aa8", "gear": "ffc81e", "kmh": "f3f3ee", "hub": "0a0810"}}
	soft = 1.15
	smooth = 0.60
	wheel_r = 0.172
	wheel_at = Vector3(0, -0.338, -0.445)
	_shell("1b1a22", "3a3646", 0.29)
	_around([[-0.62, -0.548, 16, -0.232, 0.024, -0.350, 1.3], [-0.42, -0.568, 4, -0.228, 0.026, -0.352, 1.3], [-0.27, -0.564, 0, -0.210, 0.044, -0.396, 1.2],
		[-0.15, -0.546, 0, -0.187, 0.064, -0.430, 1.1], [0.15, -0.546, 0, -0.184, 0.064, -0.430, 1.1], [0.27, -0.566, -7, -0.150, 0.044, -0.424, 1.1],
		[0.42, -0.560, -13, -0.138, 0.038, -0.418, 1.1], [0.57, -0.546, -13, -0.156, 0.030, -0.408, 1.2], [0.74, -0.580, 0, -0.228, 0.024, -0.360, 1.3], [1.18, -0.565, -12, -0.230, 0.024, -0.352, 1.3]], {"fat": 2.2})
	_dashboard({"top": BLACK, "crest": "2a2834", "edge": "121118", "inside": "201c2c", "trim": VIOLET, "pad": "4a2480", "piping": PINK, "seam": [PINK, "6a3ab0"], "knee": "2a1a48"})
	_cluster("8a6ad0")
	# Mitte: drei Zusatzuhren im Schwung, darunter Balken zur Musik und Radio
	for i in 3:
		_dial(["Oil", "Volt", "Clock"][i], _on(0.328 + i * 0.091, -0.226), 0.036, GOLD, 0.8)
	place = _on(0.330, -0.2882)
	_frame(Vector2(0.094, 0.0318), 0.0035, VIOLET)
	box(Vector3(0, 0, 0.001), Vector3(0.092, 0.0305, 0.004), "0a0810")
	screen_on("Eq", place, Vector2(0.088, 0.0293), 0.005)
	for i in 4:
		place = _on(0.412 + i * 0.030, -0.2890)
		_button(Vector2(0.0225, 0.024), "2f2a40", ["ff5aa800", "4a4460", "ffc81e00", "8a5aff00"][i])
	place = _on(0.392, -0.3393)
	_frame(Vector2(0.194, 0.0500), 0.0035, GOLD)
	box(Vector3(0, 0, 0.002), Vector3(0.192, 0.0470, 0.022), "17151f")
	screen_on("Radio", place, Vector2(0.176, 0.0485), 0.0138)
	# Ladedruck im Becher am Fuß der A-Säule, Schaltlampen über dem Kranz
	_cup("Boost", Vector3(-0.545, -0.172, -0.655), 0.038, BLACK, GOLD)
	place = Transform3D.IDENTITY
	rod(Vector3(-0.552, -0.200, -0.672), Vector3(-0.556, -0.262, -0.682), 0.011, "3a3646", 8)
	cylinder(Vector3(-0.556, -0.246, -0.682), 0.026, 0.012, "3a3646", Vector3.ZERO, 12)
	place = Transform3D(Basis.looking_at(Vector3(0, -0.162, -0.60).normalized()), Vector3(0, -0.162, -0.60))
	box(Vector3(0, 0, 0.001), Vector3(0.196, 0.025, 0.010), "121118")
	screen_on("Shift", place, Vector2(0.186, 0.0203), 0.007)
	# Links: runder Lüfter, Turbotimer mit Leuchtanzeige, zwei Kippschalter
	place = _on(-0.540, -0.306)
	_vent(0.030, GOLD, PINK)
	place = _on(-0.424, -0.306)
	_plate(Vector2(0.116, 0.044), "2f2a40", GOLD)
	box(Vector3(-0.008, 0, 0.006), Vector3(0.074, 0.028, 0.003), "0a0810")
	for i in 3:   # 2:30 als Leuchtsegmente
		for k: int in [[0, 2, 3, 4, 6], [0, 2, 3, 5, 6], [0, 1, 2, 4, 5, 6]][i]:
			var x := -0.031 + i * 0.022 + (0.004 if i > 0 else 0.0)
			if k % 3 == 0:
				box(Vector3(x, 0.009 - 0.009 * (k / 3), 0.008), Vector3(0.009, 0.0022, 0.001), "ff5aa800")
			else:
				box(Vector3(x + (-0.0045 if k in [1, 4] else 0.0045), 0.0045 if k < 3 else -0.0045, 0.008), Vector3(0.0022, 0.009, 0.001), "ff5aa800")
	cylinder(Vector3(0.044, 0, 0.007), 0.007, 0.006, PINK, Vector3(90, 0, 0), 10)
	for i in 2:
		place = _on(-0.336 + i * 0.034, -0.306)
		_toggle("" if i == 0 else PINK)
	# Beifahrer: Lüfter, lila Einsatz mit Startnummer, Aufkleber
	place = _on(1.215, -0.306)
	_vent(0.031, GOLD, PINK)
	place = _on(0.930, -0.304)
	box(Vector3(0, 0, 0.002), Vector3(0.300, 0.062, 0.004), VIOLET)
	for i in 3:
		box(Vector3(0.076 + i * 0.022, 0, 0.0045), Vector3(0.012, 0.062, 0.002), ["f7f7f2", PINK, "f7f7f2"][i], Vector3(0, 0, -18))
	box(Vector3(-0.070, 0, 0.0045), Vector3(0.094, 0.054, 0.002), "f7f7f2")
	place = place.translated_local(Vector3(-0.070, 0, 0))
	screen_on("Badge", place, Vector2(0.072, 0.0463), 0.008)
	_defrost(-0.30, 1.20, 0.30, "0c0b12", "34303f")
	place = _on_top(-0.500, 0.70)
	_sticker(Vector2(0.140, 0.030), VIOLET, [[0.0, 0.30, PINK]], 0)
	_doors(VIOLET, BLACK)
	_cage(PINK, "17171b", "slim", 0.018)
	_visor(0.62, 1.10, "2a2834")
	_mirror(Vector3(0.45, 0.165, -0.55), Vector2(0.27, 0.046), BLACK)
	_codriver(Vector3(0.80, -0.370, -0.43), Vector3(-38, -28, 0), VIOLET, "17171b")
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.384, -0.49), 0.032, BLACK, 12)
	add("Room")
	_paper_crane(Vector3(0.45, 0.140, -0.555))
	_wheel({"rim": "15141b", "thick": 0.0180, "spokes": [[200.0, 0.030], [340.0, 0.030], [270.0, 0.034]], "spoke": "2a2834", "holes": "8a6ad0", "hub": GOLD, "hub_r": 0.034, "mark": PINK, "pads": [[200.0, PINK], [340.0, "8a5aff"]]})
	_hands("17171b", PINK, "2a2834", {"knuckles": VIOLET, "stripe": "4a2480"})
	_glass(0.29)


## Gefalteter Papierkranich am Faden
func _paper_crane(at: Vector3) -> void:
	_string(0.052, "f2f2ec")
	const RED := "e8391f"
	const DARK := "b32614"
	var c := Vector3(0, -0.090, 0)
	for s: float in [-1.0, 1.0]:
		# Flügel, Rumpfseite
		for side: float in [-1.0, 1.0]:
			face([c + Vector3(s * 0.004, 0.012, -0.018), c + Vector3(s * 0.064, 0.044, 0.002), c + Vector3(s * 0.004, 0.008, 0.020)], Vector3(0, side, 0.2 * side), Color(RED if side > 0 else DARK))
			face([c + Vector3(s * 0.004, 0.012, -0.020), c + Vector3(s * 0.004, 0.010, 0.022), c + Vector3(0, -0.026, 0.0)], Vector3(s * side, 0, 0), Color(DARK if side > 0 else RED))
	# Hals mit Kopf nach links, Schwanz nach rechts
	rod(c + Vector3(-0.004, 0.0, 0.012), c + Vector3(-0.034, 0.036, 0.034), 0.0052, RED, 4)
	rod(c + Vector3(-0.034, 0.036, 0.034), c + Vector3(-0.052, 0.028, 0.040), 0.0040, RED, 4)
	rod(c + Vector3(0.004, 0.0, -0.012), c + Vector3(0.036, 0.034, -0.030), 0.0046, RED, 4)
	add("Dangle", root_node, at)
