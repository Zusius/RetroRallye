class_name Pacenotes
extends RefCounted
## Erzeugt Beifahrer-Noten deterministisch aus der Streckengeometrie (TrackBuilder).
##
## Kurven: zusammenhängende Bereiche gleicher Krümmungsrichtung (|k| > K_LO),
## kurze Lücken werden überbrückt. Stärke 1 (sehr eng) .. 6 (fast gerade) aus
## dem engsten Radius (2 x Spitzenradius, entspricht bei gleichmäßigen Bögen
## dem mittleren Radius). Haarnadel ab 135° Richtungsänderung.
## Zusätze: lang, zieht zu, öffnet, Kuppe/Sprung, Abzweig, Achtung.
##
## Note (Dictionary):
##   kind     "corner" | "crest" | "finish"
##   entry    Lauflänge Kurveneingang (m) – darauf bezieht sich das Timing
##   exit     Lauflänge Kurvenausgang (m)
##   dir      -1 = links, +1 = rechts (0 bei Kuppe/Ziel)
##   sev      1..6, 0 = Haarnadel
##   radius   Klassifizierungsradius (m), angle Grad, length m
##   mods     Array (String): "lang", "zieht_zu", "oeffnet", "kuppe", "sprung", "abzweig", "achtung"
##   link     "in" wenn die nächste Note < IN_GAP folgt
##   dist_after  gerundete Distanz bis zur nächsten Note (0 = keine Angabe)
##   chained  true, wenn die Note bereits in der vorherigen Ansage enthalten ist
##   desc     Kurzbeschreibung ("Links drei lang")
##   call     vollständige Ansage ("Links drei lang in Rechts vier, 150")

const K_LO := 1.0 / 600.0        ## ab dieser Krümmung gilt ein Abschnitt als Kurve
const MERGE_GAP := 6.0           ## kürzere Lücken gleicher Richtung werden zusammengelegt
const MIN_ANGLE := 12.0          ## kleinere Richtungsänderungen werden ignoriert ...
const PRE_BEND_GAP := 15.0       ## ... bzw. mit einer gleichsinnigen Nachbarkurve in dieser Nähe vereint
const IN_GAP := 25.0             ## Folgekurve näher als das -> "in"
const LONG_ARC := 70.0           ## Bogen länger als das -> "lang"
const TIGHTEN_RATIO := 1.6       ## Krümmungsverhältnis 2. zu 1. Hälfte für "zieht zu"/"öffnet"
const CREST_PROMINENCE := 1.5    ## m, Kuppe muss so viel höher als ±40 m liegen
const JUMP_SPEED := 30.0         ## m/s angenommenes Tempo für die Sprung-Abschätzung
const SEV_RADII := [250.0, 150.0, 95.0, 60.0, 38.0]  ## > r -> 6, 5, 4, 3, 2; sonst 1
const NUM_WORDS := ["Haarnadel", "eins", "zwei", "drei", "vier", "fünf", "sechs"]


static func generate(track: Node) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var dists: PackedFloat32Array = track.dists
	var curv: PackedFloat32Array = track.curvature
	var pts: PackedVector3Array = track.points
	var n := dists.size()
	if n < 10:
		return notes

	# --- Kurvenbereiche ---
	var regions: Array[Dictionary] = []
	var i := 0
	while i < n:
		if absf(curv[i]) <= K_LO:
			i += 1
			continue
		var sgn := signf(curv[i])
		var a := i
		var e := i
		var j := i
		while j < n:
			if absf(curv[j]) > K_LO and signf(curv[j]) == sgn:
				e = j
				j += 1
			elif dists[j] - dists[e] < MERGE_GAP:
				j += 1
			else:
				break
		regions.append({"a": a, "e": e, "sgn": sgn})
		i = e + 1

	# Kleine Vorknicke (< MIN_ANGLE) mit der gleichsinnigen Nachbarkurve vereinen
	var merged_any := true
	while merged_any:
		merged_any = false
		for r in regions.size() - 1:
			var r1: Dictionary = regions[r]
			var r2: Dictionary = regions[r + 1]
			if r1.sgn != r2.sgn or dists[r2.a] - dists[r1.e] > PRE_BEND_GAP:
				continue
			if _region_angle(r1, dists, curv) < MIN_ANGLE or _region_angle(r2, dists, curv) < MIN_ANGLE:
				r1.e = r2.e
				regions.remove_at(r + 1)
				merged_any = true
				break

	var junctions: Array[float] = [track.segment_start[track.junction_segment]]
	if track.def.has("merge"):
		junctions.append(track.segment_start[int(track.def.merge)])
	for r in regions:
		var a: int = r.a
		var e: int = r.e
		var angle := 0.0
		var kmax := 0.0
		var half_a := 0.0
		var half_b := 0.0
		var mid := (a + e) / 2
		for k in range(a, e + 1):
			var ds := dists[mini(k + 1, n - 1)] - dists[k]
			var ak := absf(curv[k])
			angle += ak * ds
			kmax = maxf(kmax, ak)
			if k <= mid:
				half_a += ak * ds
			else:
				half_b += ak * ds
		var angle_deg := rad_to_deg(angle)
		if angle_deg < MIN_ANGLE:
			continue
		var length := dists[e] - dists[a]
		var radius := 2.0 / maxf(kmax, 0.0001)
		var note := {
			"kind": "corner", "entry": dists[a], "exit": dists[e],
			"dir": -1 if float(r.sgn) > 0.0 else 1,   # Krümmung + = links
			"radius": radius, "angle": angle_deg, "length": length,
			"mods": [], "link": "", "dist_after": 0, "chained": false,
		}
		var sev := 1
		for s in SEV_RADII.size():
			if radius > float(SEV_RADII[s]):
				sev = 6 - s
				break
		if angle_deg >= 135.0:
			sev = 0
			note.mods.append("achtung")
		note["sev"] = sev
		if length > LONG_ARC and sev != 0:
			note.mods.append("lang")
		if half_a > 0.0 and half_b > 0.0 and sev != 0:
			var ratio := half_b / half_a
			if ratio > TIGHTEN_RATIO:
				note.mods.append("zieht_zu")
			elif ratio < 1.0 / TIGHTEN_RATIO:
				note.mods.append("oeffnet")
		for jd in junctions:
			if jd >= dists[a] - 5.0 and jd <= dists[e]:
				note.mods.append("abzweig")
		notes.append(note)

	# --- Kuppen (Höhenprofil) ---
	var step := 40
	for k in range(step, n - step):
		var h := pts[k].y
		if h < pts[k - 1].y or h < pts[k + 1].y:
			continue
		var low := minf(pts[k - step].y, pts[k + step].y)
		if h - low < CREST_PROMINENCE:
			continue
		# Vertikale Krümmung über ±10 m -> Sprung, wenn das Auto bei JUMP_SPEED abhebt
		var k1 := maxi(k - 10, 0)
		var k2 := mini(k + 10, n - 1)
		var d1 := dists[k] - dists[k1]
		var d2 := dists[k2] - dists[k]
		var hpp := 2.0 * ((pts[k2].y - h) / d2 - (h - pts[k1].y) / d1) / (d1 + d2)
		var jump := -hpp * JUMP_SPEED * JUMP_SPEED > 9.81
		var crest_d := dists[k]
		# Kuppe innerhalb einer Kurve -> Zusatz an der Kurve
		var merged := false
		for c in notes:
			if c.kind == "corner" and crest_d >= float(c.entry) - 10.0 and crest_d <= float(c.exit) + 10.0:
				c.mods.append("sprung" if jump else "kuppe")
				merged = true
				break
		if not merged:
			notes.append({
				"kind": "crest", "entry": crest_d - 15.0, "exit": crest_d + 10.0, "dir": 0, "sev": -1,
				"radius": 0.0, "angle": 0.0, "length": 25.0, "crest_d": crest_d, "vert_curv": hpp,
				"mods": ["kuppe", "sprung"] if jump else ["kuppe"],
				"link": "", "dist_after": 0, "chained": false,
			})
	notes.sort_custom(func(x, y): return float(x.entry) < float(y.entry))

	if track.def.has("free"):   # keine Straße, keine Kurven: der Kompass im HUD zeigt den Weg
		notes.clear()

	# --- Ziel ---
	var fin: float = track.finish_dist
	var kept: Array[Dictionary] = []
	for x in notes:
		if float(x.entry) < fin - 30.0 and float(x.entry) > float(track.start_dist) - 15.0:
			kept.append(x)
	notes = kept
	notes.append({
		"kind": "finish", "entry": fin, "exit": fin, "dir": 0, "sev": -1, "radius": 0.0, "angle": 0.0,
		"length": 0.0, "mods": [], "link": "", "dist_after": 0, "chained": false,
	})

	# --- Verbindungen / Distanzen ---
	for k in notes.size() - 1:
		var cur: Dictionary = notes[k]
		var nxt: Dictionary = notes[k + 1]
		if nxt.kind == "finish":
			continue
		var gap := float(nxt.entry) - float(cur.exit)
		if gap < IN_GAP and not cur.chained:
			cur.link = "in"          # höchstens zwei Kurven pro Ansage
			nxt.chained = true
		elif gap >= IN_GAP:
			cur.dist_after = round_distance(gap)

	for nt in notes:
		nt["desc"] = describe(nt)
	for k in notes.size():
		var nt: Dictionary = notes[k]
		var text: String = nt.desc
		var m := k
		while notes[m].link == "in" and m + 1 < notes.size():
			m += 1
			text += " in " + String(notes[m].desc)
		if int(notes[m].dist_after) > 0:
			text += ", " + str(notes[m].dist_after)
		nt["call"] = text
	return notes


static func _region_angle(r: Dictionary, dists: PackedFloat32Array, curv: PackedFloat32Array) -> float:
	var angle := 0.0
	var n := dists.size()
	for k in range(int(r.a), int(r.e) + 1):
		angle += absf(curv[k]) * (dists[mini(k + 1, n - 1)] - dists[k])
	return rad_to_deg(angle)


## Distanzansage in Rallye-Stufen: 30, 50, 70, 100, 150, 200 ...
static func round_distance(gap: float) -> int:
	if gap < 40.0:
		return 30
	if gap < 60.0:
		return 50
	if gap < 85.0:
		return 70
	return maxi(100, roundi(gap / 50.0) * 50)


## Deutsche Kurzbeschreibung einer Note.
static func describe(nt: Dictionary) -> String:
	var mods: Array = nt.mods
	match String(nt.kind):
		"finish":
			return "Ziel 200"
		"crest":
			return "Kuppe, Sprung" if mods.has("sprung") else "Kuppe"
	var side := "links" if int(nt.dir) < 0 else "rechts"
	var t := ""
	if mods.has("abzweig"):
		t = "Abzweig %s, eng" % side
	elif int(nt.sev) == 0:
		t = "Achtung, Haarnadel %s" % side
	else:
		t = "%s %s" % [side.capitalize(), NUM_WORDS[int(nt.sev)]]
		if mods.has("lang"):
			t += " lang"
		if mods.has("zieht_zu"):
			t += " zieht zu"
		elif mods.has("oeffnet"):
			t += " öffnet"
	if mods.has("sprung"):
		t += " über Sprung"
	elif mods.has("kuppe"):
		t += " über Kuppe"
	return t
