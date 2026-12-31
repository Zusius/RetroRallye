extends "res://tools/cockpits/kit.gd"
## Skorpion: Wüstenbuggy, breit und hoch

const SKIN := "8a5636"
const EYE := Vector3(-0.40, 0.98, 0.12)


func rooms() -> Dictionary:
	return {"skorpion": _dakar, "skorpion_b": _rohr, "skorpion_c": _expedition}


## A: Dakar. Navi, Roadbook-Rolle, Kompass, Wegmesser, Sand auf dem Brett
func _dakar() -> void:
	const LIME := "8bd31f"
	const DARK := "1b1d1f"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 1.15, 2.2), "radio": "8bd31f", "radio_face": "17191a", "trip": "ff3a2a", "nav": "b8ff5a", "nav_face": "10231a",
		"dial": {"mark": "eef2f4", "num": "eef2f4", "face": "0f1112", "rim": "3a3d40", "needle": "8bd31f", "gear": "8bd31f", "kmh": "eef2f4", "hub": "08090a"}}
	soft = 0.55
	smooth = 0.85
	_shell("26292b", "33373a", 0.31)
	_around([[-0.62, -0.552, 14, -0.236, 0.022, -0.368, 0.8], [-0.27, -0.566, 0, -0.234, 0.026, -0.400, 0.8], [-0.19, -0.548, 0, -0.188, 0.058, -0.430, 0.8],
		[0.17, -0.548, 0, -0.186, 0.058, -0.430, 0.8], [0.26, -0.562, -5, -0.160, 0.034, -0.425, 0.8], [0.40, -0.558, -8, -0.150, 0.030, -0.422, 0.8],
		[0.55, -0.550, -8, -0.156, 0.026, -0.415, 0.8], [0.66, -0.570, 0, -0.222, 0.022, -0.385, 0.8], [1.18, -0.565, -10, -0.228, 0.022, -0.368, 0.8]], {"fat": 1.3})
	_dashboard({"top": "2a2d2f", "crest": "3a3e41", "edge": DARK, "inside": "1e2122", "trim": LIME, "pad": "2f3335", "piping": LIME})
	_cluster("4a4e52")
	# Mitte: Navi und Roadbook nebeneinander, darüber der Kompass, darunter das Radio
	place = _on(0.335, -0.2415)
	_mark("Navi", Vector2(0.130, 0.098), 0.012)
	box(Vector3(0, 0, 0.004), Vector3(0.130, 0.098, 0.016), "0f1112")
	screen_on("Nav", place, Vector2(0.108, 0.0857), 0.0128)
	for i in 4:
		for e: float in [-1.0, 1.0]:
			box(Vector3(e * 0.0595, 0.031 - i * 0.020, 0.0125), Vector3(0.006, 0.011, 0.004), LIME if i == 0 else "5a5f64")
	place = _on(0.470, -0.2435)
	_mark("Roadbook", Vector2(0.102, 0.102), 0.020)
	box(Vector3(0, 0, 0.002), Vector3(0.090, 0.094, 0.012), "4a4e52")
	for e: float in [-1.0, 1.0]:
		rod(Vector3(-0.038, e * 0.042, 0.014), Vector3(0.038, e * 0.042, 0.014), 0.009, "dfe3e6", 10)
		cylinder(Vector3(0.045, e * 0.042, 0.014), 0.011, 0.009, "15161a", Vector3(0, 0, 90), 10)
	screen_on("Roll", place, Vector2(0.0655, 0.0764), 0.0185)
	place = _on(0.400, -0.3338)
	_frame(Vector2(0.200, 0.051), 0.005, "4a4e52")
	box(Vector3(0, 0, 0.002), Vector3(0.196, 0.047, 0.022), "17191a")
	screen_on("Radio", place, Vector2(0.177, 0.0488), 0.0138)
	place = Transform3D(Basis.looking_at(Vector3(0.405, -0.128, -0.605).normalized()), Vector3(0.405, -0.128, -0.605))
	cylinder(Vector3(0, 0, -0.012), 0.022, 0.110, "15161a", Vector3(0, 0, 90), 14)
	screen_on("Compass", place, Vector2(0.092, 0.024), 0.0125)
	# Links: Wegmesser, zwei große Drehschalter, Lüfter
	place = _on(-0.448, -0.313)
	_plate(Vector2(0.180, 0.066), "3a3e41", "8d929c")
	screen_on("Trip", place, Vector2(0.160, 0.0578), 0.007)
	for i in 3:
		place = _on(-0.330 + i * 0.036, -0.300 - 0.026 * (i % 2))
		_toggle("" if i < 2 else "e8291c")
	place = _on(-0.592, -0.314)
	_vent(0.032, "4a4e52", LIME)
	_dial("Clock", _on(0.770, -0.312), 0.033, "4a4e52", 0.7)   # Uhr des Beifahrers
	# Beifahrer: Haltegriff, Trinkflasche am Gurt
	place = _on(1.03, -0.292)
	_grab(0.240, "8d929c", LIME, 0.050)
	place = Transform3D(Basis(), Vector3(1.235, -0.355, -0.505))
	_bottle(0.036, 0.190, "2f8fd6", "e8291c")
	place = Transform3D.IDENTITY
	_dust(["b98f5a", "a97e4a", "c79e68"], -0.62, 1.20, 46)
	_doors(LIME, "15161a", "bare")
	_cage(LIME, "17171b", "x", 0.024)
	_mirror(Vector3(0.45, 0.185, -0.55), Vector2(0.23, 0.052), "15161a")
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), LIME, "15161a")
	rod(Vector3(0, -0.41, -0.64), Vector3(0, -0.372, -0.49), 0.036, "15161a", 12)
	add("Room")
	_goggles(Vector3(0.45, 0.155, -0.555), "15161a", "ff8a1a", LIME)
	_wheel({"rim": "1b1c1f", "thick": 0.0185, "spokes": [[200.0, 0.034], [340.0, 0.034], [270.0, 0.034]], "spoke": "3a3e41", "mark": LIME, "hub": "15161a", "hub_r": 0.036, "holes": "15161a"})
	_hands("15161a", LIME, "e4e9ed", {"knuckles": LIME, "stripe": "15161a"})
	_glass(0.31)


## B: Rohrrahmen. Ganz offen: keine Scheibe, Rohre statt Armaturenbrett, freie Federbeine, Chilischoten
func _rohr() -> void:
	const LIME := "8bd31f"
	const ALU := "9ea6b0"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 1.15, 2.2), "radio": "4cc9ff", "radio_face": "ffc81e",
		"dial": {"mark": "f3f3ee", "num": "f3f3ee", "face": "121316", "rim": "8bd31f", "needle": "e8291c", "gear": "8bd31f", "kmh": "f3f3ee", "hub": "08080a"}}
	wheel_r = 0.176
	wheel_at = Vector3(0, -0.336, -0.450)
	# Überrollbügel und Dachkreuz, darüber ein Sonnensegel
	for s: Array in [[-0.84, -0.64, 1.0], [1.42, 1.22, -1.0]]:
		var foot := Vector3(s[0], -0.40, -0.95)
		var top := Vector3(s[1], 0.30, -0.56)
		rod(foot, top, 0.026, LIME, 10)
		rod(top, Vector3(s[1], 0.33, 0.6), 0.026, LIME, 10)
		rod(Vector3(s[0], -0.30, 0.6), Vector3(s[0], -0.30, -0.80), 0.026, LIME, 10)
		rod(Vector3(s[0], -0.30, -0.30), foot.lerp(top, 0.62), 0.018, LIME, 8)
		rod(Vector3(s[0], -0.62, 0.6), Vector3(s[0], -0.62, -0.95), 0.026, LIME, 10)
		rod(Vector3(s[0], -0.30, -0.10), Vector3(s[0], -0.62, -0.60), 0.016, LIME, 8)
	rod(Vector3(-0.64, 0.30, -0.56), Vector3(1.22, 0.30, -0.56), 0.026, LIME, 10)
	rod(Vector3(-0.62, 0.30, -0.56), Vector3(0.36, 0.30, -0.56), 0.036, "17171b", 10)
	profile([Vector2(0.330, -0.52), Vector2(0.336, -0.52), Vector2(0.352, 0.60), Vector2(0.346, 0.60)], -0.60, 1.18, "3a4a2a")
	# Vorderrahmen: dunkle Spritzwand, Bodenblech, zwei gelbe Federbeine
	box(Vector3(0.29, -0.62, -1.02), Vector3(2.50, 0.62, 0.02), "15171a")
	box(Vector3(0.29, -0.90, -0.40), Vector3(2.50, 0.02, 1.30), "1b1d20")
	for x: float in [-0.52, 0.80]:
		_shock(Vector3(x - 0.10, -0.56, -0.80), Vector3(x + 0.04, -0.285, -0.90), 0.034, "ffc81e", "8d929c")
	# Quertraverse: zwei Rohre, dazwischen Streben und die Uhrentafel aus Alu
	rod(Vector3(-0.84, -0.240, -0.640), Vector3(1.42, -0.240, -0.640), 0.026, LIME, 10)
	rod(Vector3(-0.84, -0.420, -0.600), Vector3(1.42, -0.420, -0.600), 0.022, LIME, 10)
	for i in 6:
		var x: float = [-0.74, -0.58, -0.42, 0.70, 0.88, 1.06][i]
		rod(Vector3(x, -0.240, -0.640), Vector3(x + 0.16, -0.420, -0.600), 0.013, LIME, 8)
	var panel := Basis(Vector3.RIGHT, deg_to_rad(-11))
	for q: Array in [[0.0, 0.370, 0.164], [0.432, 0.330, 0.164]]:
		place = Transform3D(panel, Vector3(q[0], -0.315, -0.600))
		_plate(Vector2(q[1], q[2]), ALU, "5a606a", 0.006)
		for e: float in [-1.0, 1.0]:   # Schellen um das obere Rohr
			place = Transform3D(Basis(), Vector3(q[0] + e * (q[1] * 0.5 - 0.035), -0.240, -0.640))
			cylinder(Vector3.ZERO, 0.032, 0.022, "3a3d46", Vector3(0, 0, 90), 12)
	var on := func(x: float, y: float) -> Transform3D:
		return Transform3D(panel, Vector3(x, -0.315, -0.600)) * Transform3D(Basis(), Vector3(0, y, 0.007))
	for g: Array in [["Rpm", -0.079], ["Speed", 0.079]]:
		_dial(g[0], on.call(g[1], -0.004), 0.071, "15161a")
	screen_on("Lamps", on.call(0.0, 0.066), Vector2(0.050, 0.0145))
	for i in 3:
		_dial(["Boost", "Oil", "Volt"][i], on.call(0.332 + i * 0.090, 0.036), 0.036, "15161a")
	# Wasserfester Walkman mit Spanngurt, daneben zwei Kippschalter
	place = on.call(0.410, -0.036)
	box(Vector3(0, 0, 0.008), Vector3(0.196, 0.062, 0.022), "ffc81e")
	screen_on("Radio", place, Vector2(0.176, 0.0485), 0.0198)
	for e: float in [-1.0, 1.0]:
		place = on.call(0.410 + e * 0.092, -0.036)
		box(Vector3(0, 0, 0.010), Vector3(0.012, 0.078, 0.026), "15161a")
	place = on.call(0.548, -0.030)
	_toggle("e8291c")
	# Kabelbaum am oberen Rohr, mit Klebeband umwickelt; Feuerlöscher und Kanister
	place = Transform3D.IDENTITY
	for k in 3:
		var last := Vector3(-0.80, -0.272 - k * 0.007, -0.622 + k * 0.004)
		for i in range(1, 40):
			var x := lerpf(-0.80, 1.38, i / 39.0)
			var next := Vector3(x, -0.272 - k * 0.007 + sin(i * 1.1 + k) * 0.004, -0.622 + k * 0.004)
			rod(last, next, 0.0036, ["d8262b", "ffc81e", "2f6fd6"][k], 5)
			last = next
	for i in 9:
		cylinder(Vector3(-0.70 + i * 0.25, -0.256, -0.634), 0.034, 0.020, "17171b", Vector3(0, 0, 90), 10)
	rod(Vector3(0.80, -0.330, -0.545), Vector3(1.10, -0.330, -0.545), 0.046, "d8262b", 14)
	rod(Vector3(1.10, -0.330, -0.545), Vector3(1.15, -0.330, -0.545), 0.020, "15161a", 10)
	for x: float in [0.86, 1.04]:
		rod(Vector3(x, -0.330, -0.545), Vector3(x + 0.022, -0.330, -0.545), 0.049, "8d929c", 14)
	box(Vector3(-0.560, -0.335, -0.565), Vector3(0.130, 0.110, 0.050), "4a6a2a")   # Kanister
	box(Vector3(-0.560, -0.335, -0.5385), Vector3(0.150, 0.010, 0.004), "15161a", Vector3(0, 0, 38))
	box(Vector3(-0.560, -0.335, -0.5385), Vector3(0.150, 0.010, 0.004), "15161a", Vector3(0, 0, -38))
	cylinder(Vector3(-0.520, -0.272, -0.565), 0.014, 0.020, "15161a", Vector3.ZERO, 10)
	_mirror(Vector3(0.45, 0.185, -0.55), Vector2(0.21, 0.052), "15161a")
	_codriver(Vector3(0.80, -0.385, -0.40), Vector3(-38, -28, 0), "ff8a1a", SKIN)
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.375, -0.49), 0.026, LIME, 10)
	add("Room")
	_chili(Vector3(0.45, 0.155, -0.555))
	_wheel({"rim": "24252a", "wood": "2f3138", "thick": 0.0170, "spokes": [[198.0, 0.030], [342.0, 0.030]], "spoke": ALU, "holes": "4a4d57", "mark": "e8291c", "hub": "e8291c", "hub_r": 0.030})
	_hands("15161a", "e8291c", SKIN, {"knuckles": SKIN})


## C: Expedition. Olives Blech, Höhenmesser, Kompass, Funkgerät, geteilte Scheibe, Plane
func _expedition() -> void:
	const OLIVE := "4c5636"
	const DARK := "272b1d"
	const STEEL := "8d929c"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 1.15, 2.2), "radio": "ffb040", "radio_face": "23261c",
		"dial": {"mark": "eef2f4", "num": "eef2f4", "face": "14160f", "rim": "2a2e1e", "needle": "ffc81e", "gear": "ffc81e", "kmh": "eef2f4", "hub": "0b0c08"}}
	soft = 0.22
	smooth = 0.97
	wheel_r = 0.204
	wheel_at = Vector3(0, -0.362, -0.455)
	_shell("3c4429", "59623f", 0.31)
	_around([[-0.62, -0.558, 10, -0.224, 0.012, -0.392, 0.5], [-0.26, -0.568, 0, -0.224, 0.012, -0.405, 0.5], [-0.18, -0.552, 0, -0.194, 0.036, -0.425, 0.5],
		[0.18, -0.552, 0, -0.194, 0.036, -0.425, 0.5], [0.26, -0.568, 0, -0.204, 0.012, -0.415, 0.5], [0.62, -0.562, -5, -0.204, 0.012, -0.412, 0.5],
		[0.70, -0.572, 0, -0.224, 0.012, -0.400, 0.5], [1.18, -0.566, -8, -0.224, 0.012, -0.390, 0.5]], {"fat": 0.7, "y": 0.012})
	_dashboard({"top": "424b2f", "crest": "5f6946", "edge": DARK, "inside": OLIVE, "trim": DARK, "pad": "363d25", "knee": "2f3521"})
	for g: Array in [["Rpm", -0.075], ["Speed", 0.075]]:
		_dial(g[0], _on(g[1] * 1.02, -0.3070), 0.0650, "2a2e1e", 0.8)
	screen_on("Lamps", _on(0.0, -0.2440), Vector2(0.050, 0.0143))
	# Mitte: Höhenmesser, Ladedruck, Öl; darüber der Kompass auf dem Brett
	for i in 3:
		_dial(["Alt", "Boost", "Oil"][i], _on([0.318, 0.404, 0.484][i], -0.2715), [0.0320, 0.0300, 0.0300][i], "2a2e1e", 0.8)
	place = _on(0.402, -0.3340)
	box(Vector3(0, 0, 0.006), Vector3(0.250, 0.064, 0.024), "23261c")
	_frame(Vector2(0.196, 0.0500), 0.004, STEEL)
	screen_on("Radio", place, Vector2(0.172, 0.0474), 0.0188)
	place = Transform3D(Basis.looking_at(Vector3(0.400, -0.180, -0.605).normalized()), Vector3(0.400, -0.180, -0.605))
	cylinder(Vector3(0, -0.016, -0.014), 0.032, 0.012, "15161a", Vector3.ZERO, 14)
	cylinder(Vector3(0, 0, -0.014), 0.026, 0.100, "23261c", Vector3(0, 0, 90), 14)
	screen_on("Compass", place, Vector2(0.090, 0.0195), 0.0145)
	# Links: Drehschalter, Kippschalter, Handlampe in Klammern
	for i in 3:
		place = _on(-0.300 - i * 0.060, -0.2890)
		_knob(0.019, "23261c", "eef2f4", [-40.0, 30.0, 90.0][i])
	for i in 4:
		place = _on(-0.296 - i * 0.040, -0.340)
		_toggle("e8291c" if i == 3 else "")
	place = _on(-0.538, -0.306).translated_local(Vector3(0, 0, 0.020))
	rod(Vector3(-0.056, 0, 0), Vector3(0.030, 0, 0), 0.015, "ffc81e", 10)
	rod(Vector3(0.030, 0, 0), Vector3(0.056, 0, 0), 0.022, "ffc81e", 12)
	rod(Vector3(0.056, 0, 0), Vector3(0.058, 0, 0), 0.018, "fff2c000", 12)
	for x: float in [-0.030]:
		box(Vector3(x, 0, -0.004), Vector3(0.014, 0.036, 0.040), "15161a")
	# Beifahrer: Haltestange, Karte unter dem Gummi, Handmikrofon
	place = _on(0.700, -0.286)
	_mic(Vector3(0.560, -0.350, -0.550), "23261c")
	place = _on(0.985, -0.300)
	box(Vector3(0, 0, 0.002), Vector3(0.300, 0.104, 0.004), "dfe5d8")
	for q: Array in [[-0.07, 0.01, 0.120, 0.050, "9ac07a"], [0.06, -0.02, 0.110, 0.044, "7aaad8"], [0.09, 0.030, 0.070, 0.026, "9ac07a"]]:
		box(Vector3(q[0], q[1], 0.0045), Vector3(q[2], q[3], 0.001), q[4])
	for i in 5:
		box(Vector3(-0.10 + i * 0.045, -0.02 + (i % 3) * 0.018, 0.0055), Vector3(0.052, 0.004, 0.001), "d8262b", Vector3(0, 0, [20, -30, 34, -12, 25][i]))
	for i in 3:
		box(Vector3(-0.11 + i * 0.11, 0, 0.007), Vector3(0.006, 0.118, 0.003), "15161a")
	place = Transform3D.IDENTITY
	for i in 14:   # Nietenreihe
		place = _on(-0.60 + i * 0.137, -0.384 if absf(-0.60 + i * 0.137) > 0.2 else -0.405)
		box(Vector3(0, 0, 0.001), Vector3(0.007, 0.007, 0.003), "7a8560")
	place = Transform3D.IDENTITY
	rod(Vector3(0.72, -0.196, -0.520), Vector3(1.22, -0.196, -0.505), 0.013, STEEL, 8)
	rod(Vector3(0.80, -0.196, -0.518), Vector3(1.14, -0.196, -0.507), 0.017, "15161a", 8)
	for x: float in [0.72, 1.22]:
		rod(Vector3(x, -0.196, -0.515), Vector3(x, -0.215, -0.585), 0.010, STEEL, 6)
	# Geteilte Scheibe, Dachspriegel unter der Plane
	beam(Vector3(0.330, -0.275, -0.925), Vector3(0.330, 0.31, -0.650), Vector2(0.022, 0.022), DARK)
	for z: float in [-0.30, 0.05, 0.40]:
		rod(Vector3(-0.66, 0.325, z), Vector3(1.24, 0.325, z), 0.014, STEEL, 6)
	_doors(STEEL, "15161a")
	_visor(-0.62, 0.30, "2f3521")
	_mirror(Vector3(0.47, 0.185, -0.55), Vector2(0.19, 0.060), "15161a")
	_codriver(Vector3(0.80, -0.370, -0.43), Vector3(-38, -28, 0), "59623f", SKIN)
	rod(Vector3(0, -0.42, -0.64), Vector3(0, -0.378, -0.49), 0.034, DARK, 12)
	add("Room")
	_tags(Vector3(0.47, 0.150, -0.555), "8d949e")
	_wheel({"rim": "1d1e1a", "wood": "33251a", "thick": 0.0150, "spokes": [[196.0, 0.022], [344.0, 0.022], [230.0, 0.022], [310.0, 0.022]], "spoke": STEEL, "hub": DARK, "hub_r": 0.042})
	_hands("7a4a26", "3c4429", "59623f", {"knuckles": "6a3f20", "watch": "15161a"})
	_glass(0.31)
