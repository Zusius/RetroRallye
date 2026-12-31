extends "res://tools/cockpits/kit.gd"
## Luchs: flacher Keil mit Mittelmotor, man sitzt tief und weit vorn

const EYE := Vector3(-0.34, 0.52, 0.05)
const LYNX := [[Vector3(0, 0.006, 0), Vector3(0.060, 0.010, 0.040), "15161a"], [Vector3(-0.004, 0.030, 0), Vector3(0.046, 0.022, 0.018), "d8a83a"], [Vector3(-0.020, 0.018, 0.005), Vector3(0.008, 0.018, 0.007), "d8a83a"],
	[Vector3(0.014, 0.018, 0.005), Vector3(0.008, 0.018, 0.007), "d8a83a"], [Vector3(-0.030, 0.042, 0.003), Vector3(0.024, 0.021, 0.024), "e8bc50"], [Vector3(-0.038, 0.056, 0.003), Vector3(0.007, 0.012, 0.005), "e8bc50"],
	[Vector3(-0.022, 0.056, 0.003), Vector3(0.007, 0.012, 0.005), "e8bc50"], [Vector3(-0.030, 0.039, 0.016), Vector3(0.010, 0.008, 0.006), "fff0c0"], [Vector3(0.020, 0.043, 0), Vector3(0.007, 0.008, 0.007), "d8a83a"]]


func rooms() -> Dictionary:
	return {"luchs": _strasse, "luchs_a": _sport, "luchs_b": _digital, "luchs_c": _renn}


## Mischung aus A und C: Rennwagen mit Straßenzulassung. Leder, weiße Uhren, Tasten am Lenkrad und goldener Luchs vom
## Supersportler, dazu blankes Alublech, gelber Käfig, Schaltlampen, große Kippschalter und Fensternetz vom Rennwagen
func _strasse() -> void:
	const TAN := "9a4a20"
	const BLACK := "1c1c20"
	const DARK := "15161a"
	const YELLOW := "f2c21a"
	const STEEL := "8d929c"
	info = {"eye": EYE, "fov": 62.0, "badge": "3", "mirror": Vector3(0, 0.80, 2.0), "radio": "ffc81e", "radio_face": "17171b",
		"dial": {"mark": "15161a", "num": "15161a", "face": "eceff2", "rim": "15161a", "needle": "ff5a1a", "gear": "ffc81e", "kmh": "f7f7f2", "hub": "15161a"}}
	soft = 1.0
	smooth = 0.70
	wheel_r = 0.172
	wheel_at = Vector3(0, -0.336, -0.445)
	_shell("8d959f", "26272d", 0.29)
	_around([[-0.62, -0.550, 14, -0.230, 0.022, -0.350, 1.3], [-0.44, -0.568, 3, -0.228, 0.022, -0.350, 1.3], [-0.29, -0.568, 0, -0.218, 0.034, -0.378, 1.2],
		[-0.17, -0.547, 0, -0.190, 0.066, -0.430, 1.1], [0.17, -0.547, 0, -0.186, 0.062, -0.430, 1.1], [0.29, -0.564, -6, -0.171, 0.044, -0.420, 1.1],
		[0.44, -0.558, -12, -0.172, 0.036, -0.415, 1.1], [0.57, -0.546, -12, -0.186, 0.030, -0.405, 1.2], [0.74, -0.580, 0, -0.232, 0.022, -0.370, 1.2], [1.18, -0.565, -12, -0.236, 0.022, -0.364, 1.2]], {"fat": 2.1})
	_dashboard({"top": BLACK, "crest": "2a2a30", "edge": "141418", "inside": ["a2aab4", "969ea8", "a8b0ba", "9ca4ae", "929aa4", "a4acb6"], "trim": DARK, "pad": TAN, "piping": YELLOW, "seam": [YELLOW, "7a3a1a"], "knee": "5e2c14"})
	_cluster(DARK)
	place = Transform3D(Basis.looking_at(Vector3(0, -0.166, -0.60).normalized()), Vector3(0, -0.166, -0.60))   # Schaltlampen über dem Kranz
	box(Vector3(0, 0, 0.001), Vector3(0.226, 0.026, 0.010), DARK)
	screen_on("Shift", place, Vector2(0.214, 0.0234), 0.007)
	# Tastenträger links und rechts der Uhren, mit der Fingerspitze vom Kranz aus zu erreichen
	for e: float in [-1.0, 1.0]:
		place = Transform3D(Basis(Vector3.UP, deg_to_rad(-e * 24)) * Basis(Vector3.RIGHT, deg_to_rad(-10)), Vector3(e * 0.232, -0.262, -0.560))
		box(Vector3(0, 0, -0.012), Vector3(0.056, 0.062, 0.050), "232328")
		for i in 3:
			box(Vector3(0, 0.018 - i * 0.018, 0.015), Vector3(0.046, 0.014, 0.007), "35353d")
			box(Vector3(-0.013 * e, 0.018 - i * 0.018, 0.0192), Vector3(0.010, 0.004, 0.002), [["5fd35a00", "4cc9ff00", "4a4d57"], ["ff8a1a00", "4a4d57", "e8291c00"]][0 if e < 0 else 1][i])
	# Links: runder Lüfter, daneben vier große Kippschalter unter Schutzbügeln, beschriftet mit Klebeband
	place = _on(-0.556, -0.3075)
	_vent(0.030, DARK, YELLOW)
	for i in 4:
		place = _on(-0.477 + i * 0.054, -0.303)
		_mark("Schalter", Vector2(0.040, 0.052), 0.018)
		cylinder(Vector3(0, 0, 0.003), 0.013, 0.006, "5a606a", Vector3(90, 0, 0), 8)
		rod(Vector3(0, 0, 0.004), Vector3(0, 0.017 if i != 2 else -0.015, 0.024), 0.0055, "e8291c" if i == 0 else "f3f3ee", 6)
		for e: float in [-1.0, 1.0]:
			rod(Vector3(e * 0.018, -0.022, 0), Vector3(e * 0.018, 0.022, 0.018), 0.003, "3a3d46", 4)
		box(Vector3(0, -0.033, 0.001), Vector3(0.036, 0.010, 0.002), YELLOW if i % 2 == 0 else "f3f3ee")
	# Mitte: drei weiße Uhren zum Fahrer gedreht, darunter Radio und Not-Aus
	for i in 3:
		_dial(["Boost", "Oil", "Volt"][i], _on(0.322 + i * 0.088, -0.251), 0.036, DARK, 0.7)
	place = _on(0.384, -0.3265)
	_frame(Vector2(0.208, 0.057), 0.005, DARK)
	box(Vector3(0, 0, 0.002), Vector3(0.204, 0.053, 0.022), "17171b")
	screen_on("Radio", place, Vector2(0.194, 0.0535), 0.0138)
	place = _on(0.538, -0.3265)
	_mark("Not-Aus", Vector2(0.048, 0.048), 0.022, true)
	cylinder(Vector3(0, 0, 0.002), 0.024, 0.004, "ffc81e", Vector3(90, 0, 0), 16)
	cylinder(Vector3(0, 0, 0.012), 0.015, 0.020, "e8291c", Vector3(90, 0, 0), 12)
	# Beifahrer: Startnummer auf dem Blech, zwei Schlauchanschlüsse, Lüfter
	place = _on(0.90, -0.314)
	box(Vector3(0, 0, 0.001), Vector3(0.104, 0.074, 0.003), DARK)
	box(Vector3(0, 0, 0.002), Vector3(0.096, 0.066, 0.004), "f7f7f2")
	screen_on("Badge", place, Vector2(0.086, 0.055), 0.006)
	for i in 2:
		place = _on(1.005 + i * 0.056, -0.314)
		cylinder(Vector3(0, 0, 0.006), 0.016, 0.012, ["2f6fd6", "e8291c"][i], Vector3(90, 0, 0), 6)
		cylinder(Vector3(0, 0, 0.018), 0.010, 0.016, STEEL, Vector3(90, 0, 0), 8)
	place = _on(1.215, -0.312)
	_vent(0.031, DARK, YELLOW)
	for i in 19:   # Nieten entlang der Unterkante
		place = _on(-0.60 + i * 0.10, -0.345 if i < 3 else (-0.358 if i > 13 else -0.396))
		box(Vector3(0, 0, 0.001), Vector3(0.006, 0.006, 0.003), "5a606a")
	_defrost(-0.62, 1.20, 0.30, "0c0c0f", "33333b")
	_lynx(_ledge(0.400, 0.62, -16))
	_doors(YELLOW, DARK, "bare")
	_cage(YELLOW, "17171b", "x")
	_net(DARK)
	_visor(0.62, 1.10, TAN)
	_mirror(Vector3(0.45, 0.165, -0.55), Vector2(0.25, 0.048), DARK)
	_codriver(Vector3(0.80, -0.370, -0.43), Vector3(-38, -28, 0), YELLOW, DARK)
	rod(Vector3(0, -0.45, -0.64), Vector3(0, -0.392, -0.49), 0.032, DARK, 12)
	add("Room")
	_wheel({"rim": "1b1b1f", "thick": 0.0175, "spokes": [[188.0, 0.034], [352.0, 0.034], [270.0, 0.034]], "spoke": "b4bac4", "holes": "4a4d57", "hub": YELLOW, "hub_r": 0.034, "mark": YELLOW, "pads": [[188.0, "e8291c"], [352.0, "5fd35a"]]})
	_hands("17171b", YELLOW, "eef1f4", {"knuckles": YELLOW, "stripe": DARK})
	_glass(0.29)


## Goldener Luchs mit Pinselohren auf dem Brett
func _lynx(at: Transform3D) -> void:
	place = at
	for q: Array in LYNX:
		box(q[0], q[1], q[2])
	place = Transform3D.IDENTITY


## A: Supersportler. Leder, weiße Uhren, Satelliten neben dem Lenkrad, runde Lüfter, goldener Luchs
func _sport() -> void:
	const TAN := "9a4a20"
	const BLACK := "1c1c20"
	const ALU := "b4bac4"
	const YELLOW := "ffc81e"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 0.80, 2.0), "radio": "ffc81e", "radio_face": "17171b",
		"dial": {"mark": "15161a", "num": "15161a", "face": "eceff2", "rim": "b4bac4", "needle": "ff5a1a", "gear": "ffc81e", "kmh": "f7f7f2", "hub": "15161a"}}
	soft = 1.25
	wheel_r = 0.178
	wheel_at = Vector3(0, -0.340, -0.450)
	_shell("17171b", "2b2b31", 0.29)
	_around([[-0.62, -0.548, 16, -0.246, 0.030, -0.360, 1.4], [-0.44, -0.566, 4, -0.250, 0.032, -0.362, 1.4], [-0.29, -0.566, 0, -0.226, 0.044, -0.390, 1.3],
		[-0.17, -0.545, 0, -0.188, 0.070, -0.430, 1.2], [0.17, -0.545, 0, -0.188, 0.070, -0.430, 1.2], [0.29, -0.565, -6, -0.198, 0.050, -0.420, 1.2],
		[0.44, -0.560, -14, -0.196, 0.040, -0.415, 1.2], [0.57, -0.545, -14, -0.212, 0.032, -0.405, 1.3], [0.74, -0.582, 0, -0.248, 0.028, -0.366, 1.4], [1.18, -0.565, -12, -0.250, 0.028, -0.360, 1.4]], {"fat": 2.2})
	_dashboard({"top": BLACK, "crest": "2a2a30", "edge": "141418", "inside": "221611", "trim": ALU, "pad": TAN, "piping": YELLOW, "seam": [YELLOW, "7a3a1a"], "knee": "5e2c14"})
	for g: Array in [["Rpm", -0.075], ["Speed", 0.075]]:
		_dial(g[0], _on(g[1], -0.317), 0.072, ALU)
	screen_on("Lamps", _on(0.0, -0.250), Vector2(0.062, 0.018))
	# Satelliten: zwei Tastenträger links und rechts der Uhren
	for e: float in [-1.0, 1.0]:
		place = Transform3D(Basis(Vector3.UP, deg_to_rad(-e * 24)) * Basis(Vector3.RIGHT, deg_to_rad(-10)), Vector3(e * 0.238, -0.262, -0.560))
		box(Vector3(0, 0, -0.012), Vector3(0.062, 0.062, 0.050), "232328")
		for i in 3:
			box(Vector3(0, 0.018 - i * 0.018, 0.015), Vector3(0.050, 0.014, 0.007), "35353d")
			box(Vector3(-0.014 * e, 0.018 - i * 0.018, 0.0192), Vector3(0.010, 0.004, 0.002), [["5fd35a00", "4cc9ff00", "4a4d57"], ["ff8a1a00", "4a4d57", "e8291c00"]][0 if e < 0 else 1][i])
	# Links zwei runde Lüfter, in der Mitte drei Uhren zum Fahrer gedreht, darunter Radio
	for x: float in [-0.520, -0.410]:
		place = _on(x, -0.310)
		_vent(0.036, ALU, YELLOW)
	for i in 3:
		_dial(["Boost", "Oil", "Volt"][i], _on(0.328 + i * 0.090, -0.268), 0.037, ALU)
	place = _on(0.418, -0.339)
	_frame(Vector2(0.226, 0.064), 0.005, ALU)
	box(Vector3(0, 0, 0.002), Vector3(0.222, 0.060, 0.022), "17171b")
	screen_on("Radio", place, Vector2(0.214, 0.058), 0.0138)
	# Rechts: Lüfter, geprägtes Leder mit Zierleiste
	place = _on(1.215, -0.312)
	_vent(0.036, ALU, YELLOW)
	place = _on(0.96, -0.318)
	box(Vector3(0, 0, 0.002), Vector3(0.280, 0.006, 0.005), ALU)
	for i in 5:
		place = _on(0.86 + i * 0.050, -0.296)
		box(Vector3(0, 0, 0.001), Vector3(0.036, 0.012, 0.002), "33201a", Vector3(0, 0, 24))
	_defrost(-0.62, 1.20, 0.30, "0c0c0f", "33333b")
	_lynx(_ledge(0.400, 0.62, -16))
	_doors(ALU, "17171b")
	_visor(-0.62, 0.34, "2a2a30")
	_visor(0.62, 1.10, TAN)
	_mirror(Vector3(0.45, 0.165, -0.55), Vector2(0.21, 0.052), "17171b")
	_codriver(Vector3(0.80, -0.370, -0.43), Vector3(-38, -28, 0), "e4e9ed", "17171b")
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.375, -0.49), 0.034, "17171b", 12)
	add("Room")
	_wheel({"rim": "1b1b1f", "thick": 0.0165, "spokes": [[194.0, 0.034], [346.0, 0.034], [270.0, 0.034]], "spoke": ALU, "holes": "4a4d57", "hub": YELLOW, "hub_r": 0.036, "mark": YELLOW})
	_hands("17171b", "8d929c", "232329", {"knuckles": YELLOW})
	_glass(0.29)


## B: Digital. Eckiges Lenkrad, LCD-Tacho, Leuchtlinien, tanzende Balken zur Musik
func _digital() -> void:
	const NIGHT := "17152a"
	const CYAN := "35e6ff00"
	const PINK := "ff3fb400"
	info = {"eye": EYE, "fov": 62.0, "badge": "", "mirror": Vector3(0, 0.80, 2.0), "radio": "35e6ff", "radio_face": "15122a", "eq": "35e6ff", "eq_top": "ff3fb4",
		"dial": {"mark": "35e6ff", "num": "35e6ff", "face": "080612", "rim": "3a2f6a", "needle": "ff3fb4", "gear": "ff3fb4", "kmh": "8ff3ff", "hub": "080612"}}
	soft = 0.22
	smooth = 0.97
	wheel_r = 0.182
	wheel_at = Vector3(0, -0.336, -0.455)
	_shell("131122", "221e3a", 0.29)
	_around([[-0.62, -0.552, 14, -0.246, 0.020, -0.360, 0.6], [-0.30, -0.572, 0, -0.246, 0.022, -0.372, 0.6], [-0.235, -0.545, 0, -0.190, 0.060, -0.430, 0.6],
		[0.225, -0.548, 0, -0.190, 0.060, -0.430, 0.6], [0.270, -0.592, -9, -0.192, 0.022, -0.425, 0.6], [0.550, -0.545, -10, -0.192, 0.020, -0.420, 0.6],
		[0.605, -0.570, 0, -0.246, 0.020, -0.366, 0.6], [1.18, -0.570, -10, -0.246, 0.020, -0.360, 0.6]], {"fat": 1.2})
	_dashboard({"top": NIGHT, "crest": "231f40", "edge": "0f0d1c", "inside": "100e1e", "trim": CYAN, "pad": "1d1a34", "piping": PINK})
	place = _on(0.0, -0.304)
	_frame(Vector2(0.276, 0.106), 0.005, "3a2f6a")
	screen_on("Lcd", place, Vector2(0.270, 0.099), 0.006)
	screen_on("Lamps", _on(0.0, -0.241), Vector2(0.056, 0.016))
	# Tastenblöcke links und rechts vom Display
	for e: float in [-1.0, 1.0]:
		for k in 3:
			for i in 2:
				place = _on(e * (0.172 + i * 0.026), -0.262 - k * 0.022)
				_button(Vector2(0.022, 0.017), "25204a", CYAN if (i + k) % 2 == 0 else PINK)
	# Mitte: tanzende Balken, Ladedruck, Kassettenradio
	place = _on(0.345, -0.254)
	_frame(Vector2(0.150, 0.056), 0.004, "3a2f6a")
	box(Vector3(0, 0, 0.001), Vector3(0.148, 0.054, 0.004), "080612")
	screen_on("Eq", place, Vector2(0.144, 0.048), 0.005)
	_dial("Boost", _on(0.478, -0.258), 0.034, "3a2f6a")
	place = _on(0.396, -0.313)
	_frame(Vector2(0.226, 0.062), 0.005, "3a2f6a")
	box(Vector3(0, 0, 0.002), Vector3(0.222, 0.058, 0.022), "15122a")
	screen_on("Radio", place, Vector2(0.212, 0.0565), 0.0138)
	# Links: Schlitzlüfter mit Leuchtrand, Lichttasten
	place = _on(-0.500, -0.309)
	_louvre(Vector2(0.150, 0.062), "3a2f6a", "2a2550", 4)
	box(Vector3(0, -0.038, 0.004), Vector3(0.150, 0.004, 0.003), CYAN)
	for i in 3:
		place = _on(-0.392 + i * 0.034, -0.309)
		_button(Vector2(0.028, 0.044), "25204a", [CYAN, PINK, "ffc81e00"][i])
	# Rechts: Leuchtgitter, das nach hinten zusammenläuft, darüber eine halbe Sonne
	for i in 9:
		var t := i / 8.0
		place = Transform3D.IDENTITY
		beam(_on(lerpf(0.72, 1.12, t), -0.349).translated_local(Vector3(0, 0, 0.002)).origin, _on(lerpf(0.84, 1.00, t), -0.304).translated_local(Vector3(0, 0, 0.002)).origin, Vector2(0.0025, 0.0025), PINK)
	for i in 4:
		var y: float = [-0.349, -0.330, -0.315, -0.304][i]
		var half: float = [0.200, 0.146, 0.106, 0.080][i]
		for k in 6:
			beam(_on(0.92 - half + k * half / 3.0, y).translated_local(Vector3(0, 0, 0.002)).origin, _on(0.92 - half + (k + 1) * half / 3.0, y).translated_local(Vector3(0, 0, 0.002)).origin, Vector2(0.0025, 0.0025), PINK)
	for i in 4:
		place = _on(0.92, -0.300 + i * 0.0065)
		box(Vector3(0, 0, 0.002), Vector3([0.052, 0.049, 0.040, 0.024][i], 0.0045, 0.002), ["ff3fb400", "ff6a8000", "ff9a5000", "ffc81e00"][i])
	place = _on(1.205, -0.309)
	_louvre(Vector2(0.130, 0.062), "3a2f6a", "2a2550", 4)
	# Leuchtlinien auf dem Brett
	place = Transform3D.IDENTITY
	for q: Array in [[0.40, CYAN], [0.66, PINK]]:
		for i in 30:
			var a := _on_top(lerpf(-0.60, 1.20, i / 30.0), q[0]).origin + Vector3(0, 0.0015, 0)
			var b := _on_top(lerpf(-0.60, 1.20, (i + 1) / 30.0), q[0]).origin + Vector3(0, 0.0015, 0)
			beam(a, b, Vector2(0.003, 0.003), q[1])
	_doors("3a2f6a", "100e1e")
	_visor(-0.62, 0.34, "231f40")
	_visor(0.62, 1.10, "2a2550")
	_mirror(Vector3(0.45, 0.165, -0.55), Vector2(0.23, 0.050), "0f0d1c")
	_codriver(Vector3(0.80, -0.370, -0.43), Vector3(-38, -28, 0), "ff3fb4", "15161a")
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.380, -0.50), 0.040, "0f0d1c", 12)
	add("Room")
	_tree(Vector3(0.45, 0.140, -0.555), "ff3fb4")
	_wheel({"rim": "1a1730", "square": true, "thick": 0.0175, "spokes": [[205.0, 0.044], [335.0, 0.044]], "spoke": "25204a", "hub": "25204a", "hub_r": 0.052, "pads": [[205.0, "35e6ff00"], [335.0, "ff3fb400"]]})
	_hands("17171b", "35e6ff", "5a34a8", {"knuckles": "2a2550", "stripe": "eef2f4"})
	_glass(0.29)


## C: Rennwagen. Alublech mit Nieten, gelber Käfig, Schaltlampen, Schläuche, Fensternetz
func _renn() -> void:
	const ALU := "9ea6b0"
	const YELLOW := "f2c21a"
	info = {"eye": EYE, "fov": 62.0, "badge": "3", "mirror": Vector3(0, 0.80, 2.0), "radio": "f2c21a", "radio_face": "15161a",
		"dial": {"mark": "ffc81e", "num": "f3f3ee", "face": "0d0e11", "rim": "15161a", "needle": "f3f3ee", "gear": "ffc81e", "kmh": "f3f3ee", "hub": "08080a"}}
	soft = 0.30
	smooth = 0.96
	wheel_r = 0.165
	wheel_at = Vector3(0, -0.330, -0.440)
	_shell("8d959f", "7d858f", 0.29)
	_around([[-0.62, -0.555, 12, -0.248, 0.012, -0.378, 0.4], [-0.27, -0.570, 0, -0.248, 0.012, -0.400, 0.4], [-0.20, -0.550, 0, -0.192, 0.040, -0.425, 0.4],
		[0.0, -0.550, 0, -0.190, 0.040, -0.425, 0.4], [0.20, -0.552, 0, -0.192, 0.038, -0.420, 0.4], [0.38, -0.552, -4, -0.192, 0.036, -0.418, 0.4], [0.56, -0.550, -5, -0.194, 0.034, -0.415, 0.4], [0.63, -0.572, 0, -0.248, 0.012, -0.385, 0.4], [1.18, -0.565, -8, -0.248, 0.012, -0.378, 0.4]], {"fat": 0.6})
	_dashboard({"top": "2a2c32", "crest": "383b43", "edge": "1a1b1f", "inside": ALU, "trim": "15161a", "pad": "868e98", "piping": YELLOW, "knee": "6a727c"})
	_dial("Rpm", _on(0.0, -0.309), 0.071, "15161a")
	place = Transform3D(Basis.looking_at(Vector3(0, -0.166, -0.60).normalized()), Vector3(0, -0.166, -0.60))
	box(Vector3(0, 0, 0.001), Vector3(0.250, 0.028, 0.010), "15161a")
	screen_on("Shift", place, Vector2(0.238, 0.026), 0.007)
	_dial("Speed", _on(0.292, -0.271), 0.047, "15161a")
	_dial("Boost", _on(0.390, -0.266), 0.040, "15161a")
	_dial("Oil", _on(0.482, -0.266), 0.040, "15161a")
	screen_on("Lamps", _on(0.518, -0.332), Vector2(0.036, 0.0105))
	# Not-Aus und Funk
	place = _on(0.690, -0.312)
	cylinder(Vector3(0, 0, 0.002), 0.026, 0.004, YELLOW, Vector3(90, 0, 0), 14)
	cylinder(Vector3(0, 0, 0.012), 0.017, 0.020, "e8291c", Vector3(90, 0, 0), 12)
	place = _on(0.374, -0.340)
	box(Vector3(0, 0, 0.004), Vector3(0.236, 0.058, 0.018), "15161a")
	screen_on("Radio", place, Vector2(0.210, 0.054), 0.0138)
	for i in 4:   # Nieten entlang der Uhrentafel
		for y: float in [-0.236, -0.395]:
			place = _on(-0.17 + i * 0.225, y)
			box(Vector3(0, 0, 0.001), Vector3(0.006, 0.006, 0.003), "5a606a")
	# Links: große Kippschalter unter Schutzbügeln, beschriftet mit Klebeband
	place = _on(-0.445, -0.312)
	_plate(Vector2(0.310, 0.096), "24262c", "8d929c")
	var plate := place
	for i in 6:
		place = plate.translated_local(Vector3(-0.122 + i * 0.049, 0.010, 0.005))
		cylinder(Vector3(0, 0, 0.003), 0.013, 0.006, "8d929c", Vector3(90, 0, 0), 8)
		rod(Vector3(0, 0, 0.004), Vector3(0, 0.017 if i % 3 != 1 else -0.015, 0.024), 0.0055, "e8291c" if i == 0 else "d5d8de", 6)
		for e: float in [-1.0, 1.0]:
			rod(Vector3(e * 0.019, -0.022, 0), Vector3(e * 0.019, 0.022, 0.018), 0.003, "8d929c", 4)
		box(Vector3(0, -0.038, 0.001), Vector3(0.040, 0.012, 0.002), YELLOW if i % 2 == 0 else "e4e9ed")
	# Schläuche unter dem Brett, Startnummer, Ölkühlerleitung mit blau-roten Anschlüssen
	place = Transform3D.IDENTITY
	for q: Array in [["2a2c32", -0.392, 0.011], ["2f6fd6", -0.412, 0.008]]:
		for i in 14:
			rod(_on(-0.60 + i * 0.030, q[1]).translated_local(Vector3(0, sin(i * 0.9) * 0.004, 0.030)).origin, _on(-0.60 + (i + 1) * 0.030, q[1]).translated_local(Vector3(0, sin((i + 1) * 0.9) * 0.004, 0.030)).origin, q[2], q[0], 8)
	place = _on(0.94, -0.312)
	_plate(Vector2(0.360, 0.092), YELLOW, "5a606a")
	place = _on(0.88, -0.312)
	box(Vector3(0, 0, 0.007), Vector3(0.094, 0.078, 0.002), "f7f7f2")
	screen_on("Badge", place, Vector2(0.092, 0.059), 0.012)
	for i in 2:
		place = _on(1.00 + i * 0.06, -0.312)
		cylinder(Vector3(0, 0, 0.010), 0.016, 0.012, ["2f6fd6", "e8291c"][i], Vector3(90, 0, 0), 6)
	place = Transform3D.IDENTITY
	_doors("e8291c", "15161a", "bare")
	_cage(YELLOW, "17171b", "x")
	_net("15161a")
	_mirror(Vector3(0.45, 0.165, -0.55), Vector2(0.27, 0.046), "15161a")
	_codriver(Vector3(0.80, -0.370, -0.43), Vector3(-38, -28, 0), YELLOW, "15161a")
	rod(Vector3(0, -0.45, -0.64), Vector3(0, -0.395, -0.49), 0.030, "5a606a", 12)
	add("Room")
	_wheel({"rim": "2b2a2f", "thick": 0.019, "spokes": [[180.0, 0.034], [0.0, 0.034], [270.0, 0.034]], "spoke": "15161a", "mark": YELLOW, "hub": "15161a", "hub_r": 0.034, "pads": [[180.0, "e8291c"], [0.0, "5fd35a"]]})
	_hands("15161a", YELLOW, "eef1f4", {"knuckles": YELLOW, "stripe": "15161a"})
	_glass(0.29)
