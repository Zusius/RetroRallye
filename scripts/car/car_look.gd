extends RefCounted
## Optik der Karriere-Autos: Lack, Felgen, Flügel, Dach, Lampen, Tachoscheiben. Bringt keine
## Leistung. Gefärbt wird über material_override je Teil; Teilenamen siehe tools/build_falke.gd.

const COLORS := {"rot": "eb1a24", "blau": "1747b8", "weiss": "f0f0ea", "schwarz": "23232a", "gelb": "ffc714",
	"grün": "1d7a3e", "orange": "ff7a1c", "silber": "9aa0aa", "gold": "f2c65a"}
## Reihenfolge = Reihenfolge in der Garage. pick = Auswahl, cost je neue Wahl; einmal gekauft, bleibt sie dabei.
const PARTS := {
	"wing": {"title": "FLÜGEL", "cost": 250, "pick": ["gross", "klein", "ohne"]},
	"stripe": {"title": "STREIFEN", "cost": 200, "pick": ["gelb", "rot", "blau", "weiss", "schwarz", "grün", "orange", "silber", "ohne"]},
	"rim": {"title": "FELGEN", "cost": 200, "pick": ["gold", "silber", "weiss", "schwarz", "rot", "gelb", "blau"]},
	"dial": {"title": "TACHO", "cost": 100, "pick": ["schwarz", "weiss", "blau", "grün"]},
	"roof": {"title": "DACH", "cost": 200, "pick": ["streifen", "ohne", "weiss", "schwarz"]},
	"body": {"title": "KAROSSERIE", "cost": 300, "pick": ["rot", "blau", "weiss", "schwarz", "gelb", "grün", "orange", "silber"]},
	"lamps": {"title": "LAMPEN", "cost": 150, "pick": ["vier", "gelb", "ohne"]},
}
const STOCK := {
	"falke": {"body": "rot", "stripe": "gelb", "rim": "gold", "wing": "gross", "roof": "streifen", "lamps": "vier", "dial": "schwarz"},
	"wiesel": {"body": "weiss", "stripe": "blau", "rim": "weiss", "wing": "gross", "roof": "streifen", "lamps": "vier", "dial": "schwarz"},
}
const LOANER := {"body": "gelb", "stripe": "schwarz", "rim": "silber", "wing": "gross", "roof": "ohne", "lamps": "vier", "dial": "schwarz"}
## Tachoscheiben: Grund, Striche und Zahlen, Zeiger
const DIALS := {
	"schwarz": [Color("17161c"), Color("f3e9cf"), Color("ffc81e")],
	"weiss": [Color("eceef0"), Color("17161c"), Color("e8291c")],
	"blau": [Color("12305e"), Color("eceef0"), Color("ffc81e")],
	"grün": [Color("123c2a"), Color("eceef0"), Color("ffc81e")],
}

## Farben, mit denen die Modelle gebaut sind
const BODY := "eb1a24"
const SEAM := "7a0a14"
const STRIPE := "ffc714"
const RIM := "f2c65a"

static var _mats := {}


static func color(pick: String) -> Color:
	return Color(COLORS.get(pick, "b4b9c2"))


## visual = Knoten "Visual" eines Autos; car nur für die Form des kleinen Flügels
static func apply(visual: Node3D, car: String, look: Dictionary) -> void:
	var l: Dictionary = STOCK[car].duplicate()
	l.merge(look, true)
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh.surface_get_material(0) as StandardMaterial3D if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0 else null
		if m == null or mi.name in ["Plate", "WindshieldCrack"]:
			continue
		var c := ""
		match m.albedo_color.to_html(false):
			BODY: c = COLORS[l.roof] if mi.name in ["Cabin", "RoofVent"] and COLORS.has(l.roof) else COLORS[l.body]
			SEAM: c = Color(COLORS[l.body]).darkened(0.5).to_html(false)
			STRIPE: c = COLORS.get(l.stripe, COLORS[l.body])
			RIM: c = COLORS[l.rim]
		if c != "":
			mi.material_override = _paint(m, c)
		elif String(mi.name).begins_with("PodLamp") and l.lamps == "gelb":
			mi.material_override = _yellow(m)
	var body := visual.get_node("Body")
	var on := {"HoodStripe": l.stripe != "ohne", "SideStripeL": l.stripe != "ohne", "SideStripeR": l.stripe != "ohne",
		"RoofStripe": l.roof == "streifen" and l.stripe != "ohne",
		"Wing": l.wing == "gross" or (l.wing == "klein" and car == "wiesel"),
		"WingPostL": l.wing == "gross" or (l.wing == "klein" and car == "wiesel"), "WingEndL": l.wing == "gross",
		"LightPod": l.lamps != "ohne", "PodHousing": l.lamps != "ohne"}
	on["WingPostR"] = on.WingPostL
	on["WingEndR"] = on.WingEndL
	for i in 4:
		on["PodLamp%d" % (i + 1)] = l.lamps != "ohne"
	for n: String in on:
		(body.get_node(n) as Node3D).visible = on[n]
	_lip(body, l.wing == "klein" and car == "falke", COLORS[l.body])


## Kleine Abrisskante statt des großen Flügels
static func _lip(body: Node, on: bool, c: String) -> void:
	var lip := body.get_node_or_null("Lip") as MeshInstance3D
	if lip == null:
		if not on:
			return
		lip = MeshInstance3D.new()
		lip.name = "Lip"
		var box := PrismMesh.new()
		box.size = Vector3(0.12, 0.26, 1.5)   # liegt auf der Seite
		box.left_to_right = 1.0
		lip.mesh = box
		lip.basis = Basis(Vector3(0, 0.0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)) * Basis(Vector3.BACK, PI * 0.5)
		lip.position = Vector3(0, 0.2, 1.84)
		body.add_child(lip)
	lip.visible = on
	lip.material_override = _paint(null, c)


static func _paint(base: StandardMaterial3D, c: String) -> StandardMaterial3D:
	var key := "%s%s" % [base.get_instance_id() if base else 0, c]
	if not _mats.has(key):
		var m := base.duplicate() as StandardMaterial3D if base else StandardMaterial3D.new()
		m.albedo_color = Color(c)
		_mats[key] = m
	return _mats[key]


static func _yellow(base: StandardMaterial3D) -> StandardMaterial3D:
	var m := _paint(base, "ffd21e")
	m.emission = Color(1.0, 0.72, 0.05)
	return m
