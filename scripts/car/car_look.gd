extends RefCounted
## Optik der Karriere-Autos: Lack, Felgen, Flügel, Dach, Lampen, Tacho und Innenraum. Bringt keine Leistung.
## Gefärbt wird über material_override je Teil. Anbauteile und Lackdesigns kommen aus
## scenes/car/<auto>_extras.scn (gebaut von tools/build_extras.gd) und hängen nur am Auto, wenn sie
## gebraucht werden.

const COLORS := {"rot": "eb1a24", "blau": "1747b8", "weiss": "f0f0ea", "schwarz": "23232a", "gelb": "ffc714",
	"grün": "1d7a3e", "orange": "ff7a1c", "silber": "9aa0aa", "gold": "f2c65a", "türkis": "19a7a0", "lila": "6b2fa0", "pink": "f0509a", "giftgrün": "9ed81a",
	"tannengrün": "1d5a38"}
const PALETTE := ["rot", "orange", "gelb", "grün", "türkis", "blau", "lila", "pink", "weiss", "silber", "schwarz"]
const OWN_COLORS := {"skorpion": ["giftgrün"], "elch": ["tannengrün"]}   ## Serienfarben, die es nur bei diesem Auto gibt
## pick = Auswahl, cost je neue Wahl; einmal gekauft, bleibt sie dabei. color = Farbfelder statt Namen
const PARTS := {
	"wing": {"title": "FLÜGEL", "cost": 250, "pick": ["gross", "doppel", "bürzel", "lamellen", "finne", "ohne"]},
	"design": {"title": "LACK", "cost": 300, "pick": ["streifen", "werksteam", "blitz", "flammen", "zielflagge", "zweifarbig", "waldtarn", "diagonal", "ohne"]},
	"body": {"title": "WAGENFARBE", "cost": 200, "color": true, "pick": PALETTE},
	"stripe": {"title": "ZWEITFARBE", "cost": 100, "color": true, "pick": PALETTE},
	"rimstyle": {"title": "FELGEN", "cost": 300, "pick": ["stern", "vierloch", "achtspeiche", "turbolüfter", "kreuzgitter", "dreispeiche", "ypsilon"]},
	"rim": {"title": "FELGENFARBE", "cost": 100, "color": true, "pick": ["gold"] + PALETTE},
	"roof": {"title": "DACH", "cost": 200, "pick": ["hutze", "ersatzrad", "antennen", "nummer", "luke", "ohne"]},
	"roofpaint": {"title": "DACHFARBE", "cost": 100, "color": true, "pick": ["wagenfarbe"] + PALETTE},
	"lamps": {"title": "LAMPEN", "cost": 200, "pick": ["vier", "sechs", "dachbalken", "abgeklebt"]},
	"dial": {"title": "TACHO", "cost": 150, "pick": ["schwarz", "flammen", "carbon", "zielflagge", "rennuhr", "digital", "neon", "werksteam", "schrauber"]},
	"room": {"title": "INNENRAUM", "cost": 600, "pick": []},   ## je Auto verschieden, siehe ROOMS
}
## Innenräume je Auto: Wahl in der Garage -> scenes/car/cockpit_<raum>.scn, gebaut von tools/build_cockpit.gd.
## Vorschaubilder in assets/cockpits, gemacht von tools/cockpit_bilder.gd
const ROOMS := {
	"falke": {"serie": "falke", "werkswagen": "falke_a", "blech": "falke_c"},
	"wiesel": {"serie": "wiesel", "erstwagen": "wiesel_a", "bastelbude": "wiesel_b"},
	"dachs": {"serie": "dachs", "salonwagen": "dachs_a", "werkstatt": "dachs_c"},
	"luchs": {"serie": "luchs", "sportler": "luchs_a", "digital": "luchs_b", "rennwagen": "luchs_c"},
	"elch": {"serie": "elch", "tourenwagen": "elch_b"},
	"kranich": {"serie": "kranich", "clublounge": "kranich_b"},
	"skorpion": {"serie": "skorpion", "rohrrahmen": "skorpion_b", "expedition": "skorpion_c"},
	"d36": {"serie": "d36"},
}
const STOCK := {
	"falke": {"body": "rot", "design": "streifen", "stripe": "gelb", "rimstyle": "stern", "rim": "gold", "wing": "gross",
		"roof": "hutze", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"wiesel": {"body": "weiss", "design": "streifen", "stripe": "blau", "rimstyle": "vierloch", "rim": "weiss", "wing": "gross",
		"roof": "hutze", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"dachs": {"body": "orange", "design": "streifen", "stripe": "schwarz", "rimstyle": "achtspeiche", "rim": "silber", "wing": "bürzel",
		"roof": "ohne", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"luchs": {"body": "gelb", "design": "streifen", "stripe": "schwarz", "rimstyle": "stern", "rim": "gold", "wing": "bürzel",
		"roof": "ohne", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"elch": {"body": "tannengrün", "design": "streifen", "stripe": "weiss", "rimstyle": "dreispeiche", "rim": "weiss", "wing": "gross",
		"roof": "ohne", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"kranich": {"body": "lila", "design": "streifen", "stripe": "weiss", "rimstyle": "ypsilon", "rim": "gold", "wing": "gross",
		"roof": "hutze", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"d36": {"body": "türkis", "design": "streifen", "stripe": "weiss", "rimstyle": "kreuzgitter", "rim": "weiss", "wing": "gross",
		"roof": "ohne", "roofpaint": "wagenfarbe", "lamps": "vier", "dial": "schwarz", "room": "serie"},
	"skorpion": {"body": "giftgrün", "design": "streifen", "stripe": "schwarz", "rimstyle": "kreuzgitter", "rim": "gold", "wing": "gross",
		"roof": "hutze", "roofpaint": "wagenfarbe", "lamps": "sechs", "dial": "schwarz", "room": "serie"},
}
const LOANER := {"body": "gelb", "stripe": "schwarz", "rim": "silber"}
const EXTRAS := "res://scenes/car/%s_extras.scn"
## Felge, mit der das Modell gebaut ist
const OWN_RIM := {"falke": "stern"}

## Farben, mit denen die Modelle gebaut sind
const BODY := "eb1a24"
const SEAM := "7a0a14"
const STRIPE := "ffc714"
const RIM := "f2c65a"

static var _mats := {}
static var _lib := {}                ## Auto -> {Teil: [Mesh, Ort]}


static func color(pick: String) -> Color:
	return Color(COLORS.get(pick, "b4b9c2"))


static func full(car: String, look: Dictionary) -> Dictionary:
	var l: Dictionary = STOCK[car].duplicate()
	l.merge(look, true)
	return l


static func room_of(car: String, look: Dictionary) -> String:
	return ROOMS[car].get(look.get("room", "serie"), car)


## Was es für dieses Teil an diesem Auto zu wählen gibt
static func picks(part: String, car: String) -> Array:
	if part == "room":
		return ROOMS[car].keys()
	return OWN_COLORS.get(car, []) + PARTS[part].pick if part == "body" else PARTS[part].pick


## visual = Knoten "Visual" eines Autos. Kann Teile unter Body hinzufügen und entfernen.
static func apply(visual: Node3D, car: String, look: Dictionary) -> void:
	var l := full(car, look)
	var body := visual.get_node("Body")
	_attach(body, car, l)
	_rims(visual, car, l.rimstyle)
	var bare: bool = l.roof in ["ersatzrad", "nummer", "luke", "ohne"]
	var stripes: bool = l.design == "streifen"
	var twin: bool = l.wing == "doppel" and not _parts(car).has("W_doppel_2")   # setzt auf den hohen Flügel auf
	var show := {"HoodStripe": stripes, "SideStripeL": stripes, "SideStripeR": stripes, "RoofStripe": stripes and not bare,
		"DoorPanelL": not l.design in ["werksteam", "blitz", "flammen"],
		"Wing": l.wing == "gross" or twin, "WingEndL": l.wing == "gross",
		"WingPostL": l.wing == "gross" or twin,
		"RoofVent": not l.roof in ["ersatzrad", "ohne"] and l.lamps != "dachbalken",
		"LightPod": l.lamps != "dachbalken", "PodLamp1": l.lamps in ["vier", "sechs"]}
	for pair: Array in [["DoorPanelR", "DoorPanelL"], ["NumberL", "DoorPanelL"], ["NumberR", "DoorPanelL"], ["WingEndR", "WingEndL"],
			["WingPostR", "WingPostL"], ["RoofVentSlot", "RoofVent"], ["PodHousing", "LightPod"], ["PodLamp2", "PodLamp1"],
			["PodLamp3", "PodLamp1"], ["PodLamp4", "PodLamp1"]]:
		show[pair[0]] = show[pair[1]]
	for n: String in show:
		(body.get_node(n) as Node3D).visible = show[n]
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh.surface_get_material(0) as StandardMaterial3D if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0 else null
		if m == null or mi.name in ["Plate", "WindshieldCrack"]:
			continue
		var part := String(mi.name)
		var c := ""
		match m.albedo_color.to_html(false):
			BODY:
				c = COLORS[l.body]
				if part in ["Cabin", "RoofVent", "R_luke_1"] and COLORS.has(l.roofpaint):
					c = COLORS[l.roofpaint]
				elif l.design == "zweifarbig" and (part.begins_with("Flare") or part.begins_with("Bumper")):
					c = COLORS[l.stripe]
			SEAM: c = Color(COLORS[l.body]).darkened(0.5).to_html(false)
			STRIPE: c = COLORS[l.stripe]
			RIM: c = COLORS[l.rim]
		if c != "":
			mi.material_override = _paint(m, c)


## Genau die Anbauteile unter body hängen, die dieser Look braucht
static func _attach(body: Node, car: String, l: Dictionary) -> void:
	var want: Array[String] = []
	for n: String in _parts(car):
		var group := n.get_slice("_", 1)
		match n.get_slice("_", 0):
			"D":
				if group == l.design and not ("_roof" in n and l.roof in ["ersatzrad", "nummer", "luke"]):
					want.append(n)
			"W":
				if group == l.wing:
					want.append(n)
			"L":
				if group == l.lamps:
					want.append(n)
			"R":
				if group == l.roof:
					want.append(n)
	for c in body.get_children():
		if c.has_meta("extra"):
			if String(c.name) in want:
				want.erase(String(c.name))
			else:
				body.remove_child(c)
				c.queue_free()
	for n in want:
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = _parts(car)[n][0]
		mi.position = _parts(car)[n][1]
		mi.set_meta("extra", true)
		body.add_child(mi)


static func _parts(car: String) -> Dictionary:
	if not _lib.has(car):
		var out := {}
		var root := (load(EXTRAS % car) as PackedScene).instantiate()
		for c: MeshInstance3D in root.get_children():
			out[String(c.name)] = [c.mesh, c.position]
		root.free()
		_lib[car] = out
	return _lib[car]


## Die eigene Felge des Modells bleibt am Knoten gemerkt
static func _rims(visual: Node3D, car: String, style: String) -> void:
	for e: Array in [["Rim", "F_"], ["RimBack", "B_"]]:
		for mi: MeshInstance3D in visual.find_children(e[0], "MeshInstance3D", true, false):
			if not mi.has_meta("own"):
				mi.set_meta("own", mi.mesh)
			mi.mesh = mi.get_meta("own") if style == OWN_RIM.get(car, "vierloch") else _parts(car)[e[1] + style][0]


static func _paint(base: StandardMaterial3D, c: String) -> StandardMaterial3D:
	var key := "%s%s" % [base.get_instance_id(), c]
	if not _mats.has(key):
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_color = Color(c)
		_mats[key] = m
	return _mats[key]
