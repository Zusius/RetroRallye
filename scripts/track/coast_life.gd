extends Node3D
## Was sich an der Küste bewegt: Möwen, das Leuchtfeuer, Irrlichter im Moor und die Wellen, die am
## Damm über die Straße schlagen. Die Wellen kommen in festem Takt ab dem Start, für alle gleich.

const WAVE_EVERY := 4.2              ## s zwischen zwei Brechern an derselben Stelle
const WAVE_WET := 7.0                ## so weit ist die Straße dort nass (m, in jede Richtung)

var track: TrackBuilder
var bird := Color(0.95, 0.95, 0.95)
var waves: Array[Dictionary] = []    ## {d, side, phase, spray}
var _gulls: Array = []               ## [Knoten, Mitte, Radius, Tempo, Phase, Höhe]
var _beams: Array[Node3D] = []
var _wisps: Array = []
var _t := 0.0
var _gull: Mesh
var _timer: Node
var _barriers: Array = []            ## [Knoten, Körper, gilt in der letzten Runde]
var _last_lap := false


func _process(delta: float) -> void:
	_t += delta
	for g: Array in _gulls:
		var a: float = _t * g[3] + g[4]
		var n: Node3D = g[0]
		n.position = g[1] + Vector3(cos(a) * g[2], g[5] + sin(_t * 0.7 + g[4]) * 1.2, sin(a) * g[2])
		n.rotation = Vector3(0, -a if g[3] > 0.0 else PI - a, 0.35 * signf(g[3]))
		n.scale.y = 1.0 + 1.6 * maxf(0.0, sin(_t * 9.0 + g[4] * 3.0)) * float(sin(_t * 0.5 + g[4]) > 0.2)
	for b in _beams:
		b.rotation.y += delta * 0.7
	for w: Array in _wisps:
		w[0].position = w[1] + Vector3(sin(_t * 0.6 + w[2]) * 1.5, sin(_t * 0.9 + w[2] * 2.0) * 0.6, cos(_t * 0.5 + w[2]) * 1.5)


func _physics_process(_delta: float) -> void:
	if not _barriers.is_empty():
		var last := track.lap * track.laps - track._lap_hint < 260.0
		if last != _last_lap:
			_last_lap = last
			for b: Array in _barriers:
				_switch(b, b[2] == last)
	if waves.is_empty():
		return
	if not is_instance_valid(_timer):
		_timer = get_tree().get_first_node_in_group("stage_timer")
	var t: float = _timer.ticks / 120.0 if _timer and _timer.state == StageTimer.State.RUNNING else _t
	for w in waves:
		var n := floori((t + float(w.phase)) / WAVE_EVERY)
		if n != w.n:
			w.n = n
			(w.spray as CPUParticles3D).restart()


## Nass durch einen Brecher? Die Stellen sind immer nass, auch zwischen zwei Wellen.
func is_wet(d: float) -> bool:
	for w in waves:
		if absf(d - float(w.d)) < WAVE_WET:
			return true
	return false


func add_gulls(d: float, lat: float, height: float, n: int) -> void:
	if _gull == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Array in [[Vector3(-0.55, 0.12, 0), Vector3(1.2, 0.07, 0.34), 20.0], [Vector3(0.55, 0.12, 0), Vector3(1.2, 0.07, 0.34), -20.0], [Vector3.ZERO, Vector3(0.24, 0.22, 0.9), 0.0]]:
			var box := BoxMesh.new()
			box.size = q[1]
			st.append_from(box, 0, Transform3D(Basis(Vector3.BACK, deg_to_rad(q[2])), q[0]))
		_gull = st.commit()
		_gull.surface_set_material(0, track._mat(track._tex_noise(8, bird, 0.02, 311)))
	var r := RandomNumberGenerator.new()
	r.seed = int(d) + 9
	var i := track._index_at(d)
	var mid := track._point_at(d) + track._right_at(i) * lat * float(track._land.coast.side)
	for k in n:
		var mi := MeshInstance3D.new()
		mi.mesh = _gull
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 260.0
		add_child(mi)
		_gulls.append([mi, mid + Vector3(r.randf_range(-40, 40), 0, r.randf_range(-40, 40)), r.randf_range(7, 20), r.randf_range(0.25, 0.5) * (1.0 if k % 3 else -1.0),
			r.randf() * TAU, height + r.randf_range(-3, 5)])


func add_beam(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(1, 0.93, 0.7, 0.10)
	for k in 2:
		var c := CylinderMesh.new()
		c.bottom_radius = 0.8
		c.top_radius = 7.0
		c.height = 80.0
		c.radial_segments = 10
		c.rings = 0
		c.cap_top = false
		c.cap_bottom = false
		c.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis(Vector3.UP, PI * k) * Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.UP, PI * k) * Vector3(0, 0, 40.0))
		root.add_child(mi)
	_beams.append(root)


## Sperre quer über die Fahrbahn: Ballen und eine Pfeiltafel. arrow: +1 zeigt nach rechts, -1 nach links
func add_barrier(t: Transform3D, half: float, arrow: float, late: bool) -> void:
	var root := Node3D.new()
	root.transform = t
	add_child(root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("soft", true)
	body.set_meta("thing", "HayBales")
	root.add_child(body)
	var bale := CylinderMesh.new()
	bale.top_radius = 0.65
	bale.bottom_radius = 0.65
	bale.height = 1.2
	bale.radial_segments = 8
	bale.material = track._mats["hay"]
	var x := -half
	while x <= half:
		var mi := MeshInstance3D.new()
		mi.mesh = bale
		mi.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.65, 0))
		root.add_child(mi)
		x += 1.25
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2.0 + 1.0, 1.5, 1.3)
	cs.shape = box
	cs.position.y = 0.75
	body.add_child(cs)
	var img := Image.create(40, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.06, 0.08))
	for k in 4:
		for y in 10:
			var reach := 4 - absi(y - 4) if y < 5 else 4 - absi(y - 5)
			for w in 4:
				var px := k * 10 + reach + w
				if px < 40:
					img.set_pixel(px if arrow > 0.0 else 39 - px, y + 1, Color(1.0, 0.78, 0.10))
	var quad := QuadMesh.new()
	quad.size = Vector2(6.0, 1.8)
	var m := track._mat(track._img_tex(img))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = m
	var sign := MeshInstance3D.new()
	sign.mesh = quad
	sign.position = Vector3(0, 2.6, 0.2)
	root.add_child(sign)
	var b := [root, cs, late]
	_barriers.append(b)
	_switch(b, not late)


func _switch(b: Array, on: bool) -> void:
	(b[0] as Node3D).visible = on
	(b[1] as CollisionShape3D).set_deferred("disabled", not on)


func add_wisp(p: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 0.14
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.albedo_color = Color(0.55, 1.0, 0.75)
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	add_child(mi)
	_wisps.append([mi, p, p.x * 0.37 + p.z])


## Brecher: weiße Klötze schießen an der Steinschüttung hoch und klatschen auf die Straße
func add_wave(t: Transform3D, d: float, side: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.90, 0.95, 0.97)
	m.roughness = 1.0
	box.material = m
	var p := CPUParticles3D.new()
	p.mesh = box
	p.amount = 170
	p.lifetime = 1.7
	p.one_shot = true
	p.explosiveness = 0.86
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.3, 4.2)
	p.direction = Vector3(-0.42, 1.0, 0.0)
	p.spread = 17.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 11.5
	p.gravity = Vector3(0, -11.0, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.5
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-16, -4, -12), Vector3(32, 18, 24))
	add_child(p)
	var x := t if side > 0.0 else t.rotated_local(Vector3.UP, PI)
	p.transform = x.translated_local(Vector3(8.4, -0.8, 0))
	waves.append({"d": d, "side": side, "phase": fposmod(d * 0.37, WAVE_EVERY), "spray": p, "n": -1})
	# Lachen auf der Fahrbahn
	var film := StandardMaterial3D.new()
	film.albedo_color = Color(0.52, 0.62, 0.68, 0.55)
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.roughness = 0.08
	var r := RandomNumberGenerator.new()
	r.seed = int(d)
	for k in 9:
		var plane := PlaneMesh.new()
		plane.size = Vector2(r.randf_range(0.8, 2.8), r.randf_range(1.0, 3.4))
		plane.material = film
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.transform = t.translated_local(Vector3(r.randf_range(-3.0, 3.0), 0.09, r.randf_range(-WAVE_WET, WAVE_WET)))
		add_child(mi)
