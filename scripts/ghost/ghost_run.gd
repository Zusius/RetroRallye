extends RefCounted
## Eine gefahrene Spur zum Abspielen: Pose des Autos zu jedem Lauf-Tick. Wird für den eigenen
## Ghost und für die Ghosts anderer Spieler benutzt. Zeilen wie in ghost_system.gd (FIELDS).

const STRIDE := 10
const SAMPLE_TICKS := 4

var data := PackedFloat32Array()
var ticks := 0                      ## Länge des Laufs
var penalty := 0.0                  ## Strafzeit in Ticks


## g wie in der Ghost-Datei bzw. vom Server. Leer oder kaputt: count() ist 0. Läuft auch im Nebenthread.
func _init(g: Dictionary = {}) -> void:
	var samples: Variant = g.get("samples")
	if typeof(samples) != TYPE_ARRAY:
		return
	var out := PackedFloat32Array()
	out.resize(samples.size() * STRIDE)
	var o := 0
	for s: Variant in samples:
		if typeof(s) != TYPE_ARRAY or s.size() < 7:
			return
		for i in mini(s.size(), STRIDE):
			var v: Variant = s[i]
			if not (v is float or v is int) or not is_finite(v):
				return
			out[o + i] = v
		o += STRIDE
	data = out
	var step := int(g.get("sample_ticks", SAMPLE_TICKS))
	if step != SAMPLE_TICKS and step > 0:
		data = _resample(data, step)
	ticks = int(g.get("ticks", last_tick()))
	penalty = maxf(0.0, float(g.get("time_ms", 0)) * Engine.physics_ticks_per_second / 1000.0 - ticks)
	if penalty < 2.0:
		penalty = 0.0   # nur Rundung


func count() -> int:
	return data.size() / STRIDE


func last_tick() -> float:
	return float((count() - 1) * SAMPLE_TICKS)


func pos(i: int) -> Vector3:
	return Vector3(data[i * STRIDE], data[i * STRIDE + 1], data[i * STRIDE + 2])


## Stellt das Ghost-Auto so hin, wie es zu diesem Tick stand.
func pose(ghost: Node3D, tick: float) -> void:
	var f := tick / SAMPLE_TICKS
	var i := clampi(int(floor(f)), 0, count() - 1)
	var oi := i * STRIDE
	var oj := mini(i + 1, count() - 1) * STRIDE
	var a := clampf(f - i, 0.0, 1.0)
	ghost.apply_pose(xf(f),
			lerp_angle(data[oi + 7], data[oj + 7], a),
			lerp_angle(data[oi + 8], data[oj + 8], a),
			lerp_angle(data[oi + 9], data[oj + 9], a))


## Pose an der (gebrochenen) Zeile f
func xf(f: float) -> Transform3D:
	if data.is_empty():
		return Transform3D.IDENTITY
	var i := clampi(int(floor(f)), 0, count() - 1)
	var j := mini(i + 1, count() - 1)
	var a := clampf(f - i, 0.0, 1.0)
	var pa := pos(i)
	var pb := pos(j)
	# Teleport (Zurücksetzen) nicht interpolieren.
	if pa.distance_to(pb) > 8.0:
		a = 0.0
	return Transform3D(Basis(_quat(i).slerp(_quat(j), a)), pa.lerp(pb, a))


func _quat(i: int) -> Quaternion:
	var o := i * STRIDE
	var q := Quaternion(data[o + 3], data[o + 4], data[o + 5], data[o + 6])
	return q.normalized() if q.length_squared() > 0.01 else Quaternion.IDENTITY


## Fremde Abtastraten auf SAMPLE_TICKS umrechnen (für spätere Formate).
static func _resample(src: PackedFloat32Array, src_ticks: int) -> PackedFloat32Array:
	var n := src.size() / STRIDE
	var out := PackedFloat32Array()
	var k := 0
	while k * SAMPLE_TICKS <= (n - 1) * src_ticks:
		var f := float(k * SAMPLE_TICKS) / src_ticks
		var i := mini(int(f), n - 1)
		var j := mini(i + 1, n - 1)
		for c in STRIDE:
			out.append(lerpf(src[i * STRIDE + c], src[j * STRIDE + c], f - i))
		k += 1
	return out
