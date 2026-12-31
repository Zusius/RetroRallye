extends RefCounted
# Rundkurse aus Eckpunkten [x, y, Radius]; daraus Punkte im Abstand von 1 m
const A := {"name": "A: KLASSISCHER RUNDKURS", "w": 13.0, "v": [[-214, 128, 36], [208, 128, 40], [222, 26, 34], [104, 40, 24], [66, -26, 24], [140, -84, 26], [74, -146, 28], [-62, -134, 34], [-66, -44, 22], [14, 18, 17], [-58, 72, 17], [-150, 34, 24], [-140, -62, 22], [-228, -96, 24], [-250, 24, 46]]}
const B := {"name": "B: KIRSCHBLÜTENPASS", "w": 10.5, "v": [[-186, 116, 28], [44, 124, 20], [104, 76, 17], [20, 34, 14], [62, -20, 16], [150, 12, 20], [192, -70, 24], [112, -128, 24], [40, -72, 17], [-22, -126, 18], [-80, -62, 16], [-20, -10, 15], [-92, 34, 16], [-152, -22, 17], [-138, -102, 19], [-216, -112, 21], [-238, 6, 38]]}
const C := {"name": "C: HAFENRING BEI NACHT", "w": 14.0, "v": [[-220, 118, 20], [-22, 118, 17], [-22, 56, 15], [72, 56, 15], [72, 118, 17], [218, 118, 30], [218, -14, 44], [112, -26, 17], [112, -120, 20], [-8, -120, 18], [-8, -32, 16], [-102, -32, 15], [-102, -120, 20], [-220, -120, 28]]}
static func course(d: Dictionary) -> Dictionary:
	var v: Array = d.v; var n := v.size(); var p := PackedVector2Array(); var corners := []; var ends := []
	for i in n:
		var a := Vector2(v[posmod(i - 1, n)][0], v[posmod(i - 1, n)][1]); var b := Vector2(v[i][0], v[i][1]); var c := Vector2(v[(i + 1) % n][0], v[(i + 1) % n][1]); var u := (b - a).normalized(); var w := (c - b).normalized(); var th := u.angle_to(w); var r := float(v[i][2]); var t := r * tan(absf(th) / 2.0)
		ends.append({"in": b - u * t, "out": b + w * t, "th": th, "r": r, "u": u, "t": t, "len": a.distance_to(b)})
	for i in n:
		var e: Dictionary = ends[i]; var side := signf(e.th); var ctr: Vector2 = e["in"] + (e.u as Vector2).orthogonal() * -side * e.r; var arc := absf(e.th) * float(e.r); var k0 := p.size(); var m := maxi(int(arc), 4)
		for k in m: p.append(ctr + ((e["in"] as Vector2) - ctr).rotated(e.th * k / m))
		corners.append({"a": k0, "b": p.size(), "side": side, "deg": rad_to_deg(absf(e.th)), "r": e.r})
		var to: Vector2 = ends[(i + 1) % n]["in"]; var len := (e.out as Vector2).distance_to(to); assert((to - (e.out as Vector2)).dot(((to - (e.out as Vector2))) ) >= 0)
		if ((to - (e.out as Vector2)).normalized()).dot(ends[(i + 1) % n].u) < 0.9 and len > 1.0: print("ST ECKE PASST NICHT ", d.name, " nach ", i)
		for k in int(len): p.append((e.out as Vector2).lerp(to, k / maxf(int(len), 1)))
	return {"p": p, "corners": corners, "len": p.size()}
static func gap(c: Dictionary) -> float:   # engste Stelle zwischen zwei Streckenteilen
	var p: PackedVector2Array = c.p; var best := INF
	for i in range(0, p.size(), 4):
		for k in range(i + 60, p.size(), 4):
			if p.size() - k + i > 60: best = minf(best, p[i].distance_to(p[k]))
	return best
