extends SceneTree
## Entwürfe für das Spielsymbol, gezeichnet auf 64x64 Pixeln. Das Auto ist das echte Modell des Kessler B8.
##   godot --path . -s res://tools/entwuerfe/icon.gd -- <Ordner>            alle Entwürfe und ein Bogen zum Vergleichen
##   godot --path . -s res://tools/entwuerfe/icon.gd -- <Ordner> einbauen A schreibt icon.png und icon.ico ins Projekt

const PC := preload("res://scripts/ui/pixel_canvas.gd")
const N := 64
const CAR := "res://scenes/car/falke_b8.scn"
const FRONT := Vector3(0, 0.6, -5.6)       ## Kamera für die Ansicht von vorn
const FRONT_AT := Vector3(0, 0.1, 0)
const SIZES := [256, 128, 64, 48, 32, 24, 16]
const TITLES := {"A": "P MIT STREIFEN", "B": "VON VORN", "C": "IM DRIFT", "D": "KEHRE", "E": "NACHTETAPPE", "F": "STARTNUMMER"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var all := {}
	for k: String in TITLES:
		all[k] = _round(await call("_draw_" + k.to_lower()))
	var dir := args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	if args.size() > 2:
		_install(all[args[2]])
		quit()
		return
	for k: String in all:
		_big(all[k], 256).save_png(dir + "/icon_%s.png" % k)
	(await _sheet(all)).save_png(dir + "/icon_entwuerfe.png")
	quit()


# --- Entwürfe ----------------------------------------------------------------------

func _draw_a() -> Image:
	var im := _plain(PC.INK)
	_stripes(im, 62.0, [[9.0, PC.RED], [6.0, PC.YELLOW], [3.0, PC.WHITE]], 0.45)
	_letter(im, "P", 7, 8, 7, PC.WHITE)
	return im


func _draw_b() -> Image:
	var im := _plain(PC.YELLOW)
	_stripes(im, 40.0, [[5.0, PC.WHITE], [40.0, PC.INK]], 0.45)
	_ground(im, 53, Color("4a4d59"))
	_ellipse(im, 32, 55, 27, 3, Color("23252d"))
	return await _with_car(im, FRONT, FRONT_AT, 29.5, 0.0, false)


func _draw_c() -> Image:
	var im := _plain(Color("8fb7dc"))
	for x in N:   # Berge und Schotter
		var h := 27 + int(5.0 * sin(x * 0.19) + 3.0 * sin(x * 0.47 + 1.0))
		for y in range(h, N):
			im.set_pixel(x, y, Color("5f8f4a") if y < 38 else (Color("c9a676") if (x * 7 + y * 13) % 11 > 2 else Color("b8946a")))
	_ellipse(im, 29, 52, 24, 5, Color("8c6f4e"))
	im = await _with_car(im, Vector3(-3.4, 1.2, -4.4), Vector3(0.12, 0.1, 0.1), 40.0, 0.0, false)
	for p: Array in [[57, 45, 8], [62, 37, 6], [50, 52, 6], [58, 54, 7], [63, 48, 8]]:   # Staub hinter dem Heck
		_disc(im, p[0], p[1], p[2], Color("e6d3b0"))
	for p: Array in [[59, 43, 5], [53, 51, 4], [62, 51, 5]]:
		_disc(im, p[0], p[1], p[2], Color("f5ead2"))
	return im


func _draw_d() -> Image:
	var im := _plain(PC.YELLOW)
	var pts := [Vector2(19, 56), Vector2(19, 38)]
	for k in 9:   # Rechtskurve wie auf den Symbolen des Beifahrers
		var a := PI + PI * 0.5 * k / 8.0
		pts.append(Vector2(33, 38) + Vector2(cos(a), sin(a)) * 14.0)
	pts.append(Vector2(38, 24))
	for w: Array in [[7.5, PC.INK], [4.6, PC.RED]]:
		for i in pts.size() - 1:
			for s in 24:
				_square(im, pts[i].lerp(pts[i + 1], s / 23.0), w[0], w[1])
		var grow: float = w[0] - 4.6
		for x in range(roundi(37 - grow), roundi(56 + grow * 1.6)):   # Spitze nach rechts
			var h: float = (16.0 + grow * 1.5) * (56 + grow * 1.6 - x) / (19.0 + grow * 2.6)
			im.fill_rect(Rect2i(x, roundi(24 - h), 1, roundi(h * 2.0)).intersection(Rect2i(0, 0, N, N)), w[1])
	_letter(im, "P", 38, 43, 2, PC.INK)
	return im


func _draw_e() -> Image:
	var im := _plain(Color("0b0d1c"))
	for s: Vector2i in [Vector2i(9, 9), Vector2i(20, 15), Vector2i(33, 7), Vector2i(47, 12), Vector2i(55, 21), Vector2i(13, 22), Vector2i(41, 19)]:
		im.set_pixelv(s, Color("9fb0d8"))
	_ground(im, 53, Color("20243d"))
	return await _with_car(im, FRONT, FRONT_AT, 29.5, 0.0, true)


func _draw_f() -> Image:
	var im := _plain(PC.WHITE)
	for y in N:
		for x in N:
			if y < 15:
				im.set_pixel(x, y, PC.RED)
			elif y < 19:
				im.set_pixel(x, y, PC.YELLOW)
			elif x < 3 or x >= N - 3 or y >= N - 3:
				im.set_pixel(x, y, PC.INK)
	_letter(im, "P", 17, 22, 5, PC.INK)
	for i in 5:   # GROUP in der kleinen Schrift
		_letter(im, "GROUP"[i], 17 + i * 6, 5, 1, PC.WHITE)
	return im


# --- Auto --------------------------------------------------------------------------

## Auto auf den Hintergrund; night = nur die Lampen leuchten
func _with_car(back: Image, eye: Vector3, at: Vector3, fov: float, yaw: float, night: bool) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(N, N)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("28305c") if night else Color("c8d0e8")
	env.ambient_light_energy = 1.1 if night else 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 0.15 if night else 1.35
	vp.add_child(sun)
	var car: Node3D = (load(CAR) as PackedScene).instantiate()
	car.rotation_degrees.y = yaw
	vp.add_child(car)
	var cam := Camera3D.new()
	cam.fov = fov
	vp.add_child(cam)
	cam.look_at_from_position(eye, at)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var shot := vp.get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	var out := back.duplicate() as Image
	for y in N:
		for x in N:
			var c := shot.get_pixel(x, y)
			if c.a > 0.5:
				c.a = 1.0
				out.set_pixel(x, y, c)
	if night:
		for n in car.find_children("*Lamp*", "Node3D", true, false) + car.find_children("Head*", "Node3D", true, false):
			var m := n as MeshInstance3D
			if m == null or m.mesh == null:
				continue
			var p := cam.unproject_position(m.global_transform * m.mesh.get_aabb().get_center())
			_glow(out, p, 9.0)
		for n in car.find_children("*Lamp*", "Node3D", true, false) + car.find_children("Head*", "Node3D", true, false):
			var m := n as MeshInstance3D
			if m and m.mesh:
				var p := cam.unproject_position(m.global_transform * m.mesh.get_aabb().get_center())
				_disc(out, int(p.x), int(p.y), 3, Color("fff6d0"))
	vp.queue_free()
	return out


# --- Zeichnen ----------------------------------------------------------------------

func _plain(c: Color) -> Image:
	var im := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	im.fill(c)
	return im


## Schräge Streifen ab x (oben), wie im Hauptmenü
func _stripes(im: Image, x: float, list: Array, slant: float) -> void:
	for y in N:
		var from := x - y * slant
		for s: Array in list:
			for k in range(maxi(roundi(from), 0), clampi(roundi(from + s[0]), 0, N)):
				im.set_pixel(k, y, s[1])
			from += s[0]


func _letter(im: Image, ch: String, x: int, y: int, s: int, c: Color) -> void:
	var rows := String(PC.FONT[ch]).split(" ")
	for r in rows.size():
		for k in rows[r].length():
			if rows[r][k] == "1":
				im.fill_rect(Rect2i(x + k * s, y + r * s, s, s), c)


func _ground(im: Image, y: int, c: Color) -> void:
	im.fill_rect(Rect2i(0, y, N, N - y), c)


func _square(im: Image, at: Vector2, half: float, c: Color) -> void:
	_disc(im, roundi(at.x), roundi(at.y), roundi(half), c)


func _disc(im: Image, x: int, y: int, r: int, c: Color) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r + 1 and x + dx >= 0 and x + dx < N and y + dy >= 0 and y + dy < N:
				im.set_pixel(x + dx, y + dy, c)


func _ellipse(im: Image, x: int, y: int, rx: int, ry: int, c: Color) -> void:
	for dy in range(-ry, ry + 1):
		var w := roundi(rx * sqrt(1.0 - float(dy * dy) / float(ry * ry + 1)))
		im.fill_rect(Rect2i(x - w, y + dy, w * 2, 1), c)


func _glow(im: Image, at: Vector2, r: float) -> void:
	for y in N:
		for x in N:
			var d := Vector2(x, y).distance_to(at) / r
			if d < 1.0:
				im.set_pixel(x, y, im.get_pixel(x, y).lerp(Color("ffd873"), (1.0 - d) * 0.6))


## Ecken rund, außen durchsichtig
func _round(im: Image) -> Image:
	var r := 9
	for y in N:
		for x in N:
			var dx := maxi(r - x, x - (N - 1 - r))
			var dy := maxi(r - y, y - (N - 1 - r))
			if dx > 0 and dy > 0 and dx * dx + dy * dy > r * r:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	return im


static func _big(im: Image, size: int) -> Image:
	var out := im.duplicate() as Image
	out.resize(size, size, Image.INTERPOLATE_NEAREST if size % N == 0 else Image.INTERPOLATE_LANCZOS)
	return out


# --- Ausgabe -----------------------------------------------------------------------

## Bogen: jeder Entwurf groß, daneben so klein wie in Taskleiste und Explorer
func _sheet(all: Dictionary) -> Image:
	var w := 3 * 370 + 10
	var out := Image.create_empty(w, 2 * 330 + 10, false, Image.FORMAT_RGBA8)
	out.fill(Color("d5d8de"))
	var i := 0
	for k: String in all:
		var at := Vector2i(20 + (i % 3) * 370, 44 + (i / 3) * 330)
		out.fill_rect(Rect2i(at - Vector2i(10, 38), Vector2i(360, 320)), Color("23252d"))
		var text := k + "  " + String(TITLES[k])
		for c in text.length():
			if PC.FONT.has(text[c]):
				var rows := String(PC.FONT[text[c]]).split(" ")
				for r in rows.size():
					for q in rows[r].length():
						if rows[r][q] == "1":
							out.fill_rect(Rect2i(at.x + c * 14 + q * 2, at.y - 26 + r * 2, 2, 2), Color.WHITE)
		out.blend_rect(_big(all[k], 256), Rect2i(0, 0, 256, 256), at)
		var y := at.y
		for s: int in [64, 48, 32, 16]:
			out.blend_rect(_big(all[k], s), Rect2i(0, 0, s, s), Vector2i(at.x + 270, y))
			y += s + 14
		i += 1
	return out


## icon.png fürs Fenster und Linux, icon.ico für die Windows-Datei
func _install(im: Image) -> void:
	_big(im, 256).save_png("res://icon.png")
	var parts: Array[PackedByteArray] = []
	for s: int in SIZES:
		parts.append(_big(im, s).save_png_to_buffer())
	var f := FileAccess.open("res://icon.ico", FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(parts.size())
	var at := 6 + 16 * parts.size()
	for i in parts.size():
		f.store_8(SIZES[i] % 256)
		f.store_8(SIZES[i] % 256)
		f.store_8(0)
		f.store_8(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(parts[i].size())
		f.store_32(at)
		at += parts[i].size()
	for p in parts:
		f.store_buffer(p)
