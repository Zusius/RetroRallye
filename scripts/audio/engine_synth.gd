class_name EngineSynth
extends RefCounted
## Prozeduraler Motorklang des Falke B8 (4-Zylinder-Turbo, Group B), plus Turbo,
## Turbo-Flattern und Fehlzündungen. Läuft komplett zur Laufzeit, keine Dateien.
##
## Aufbau pro Sample:
## - Pulstabelle über einen Arbeitszyklus (720° = 4 Zündungen, Zylinder leicht
##   unterschiedlich laut/versetzt -> rauer, ungleichmäßiger Lauf). Zwei Tabellen
##   (Last / Schiebebetrieb), Überblendung nach Gaspedal. Phase läuft kontinuierlich
##   mit rpm/120 Hz, Zündfrequenz = rpm/60*2.
## - 8-Bit-Schicht: bandbegrenzter Puls (polyBLEP) mit Zündfrequenz, Pulsbreite
##   wird im Schiebebetrieb schmaler (dünner).
## - Rauheit: Rauschen, im Takt der Zündungen moduliert.
## - Feste Auspuff-/Ansaugresonanzen (Bandpässe 150 / 520 / 1400 Hz) – Klangfarbe
##   bleibt über die Drehzahl gleich, nur die Tonhöhe wandert.
## - Getriebe-Heulen (gerade verzahnt), mit Tempo und Last.
## - Sättigung (Last = mehr Drive), DC-Sperre.
## - Jede Zündung kann einzeln ausfallen (Begrenzer, Zündaussetzer) – weich
##   gegatet, ausgefallene Zündungen knallen gelegentlich im Auspuff nach.
## Danach sauber dazu: Turbo-Pfeifen (Sinus + Bandrauschen), Turbo-Flattern ("sutututu") beim Gaswegnehmen.

const RATE := 22050.0
const INV_RATE := 1.0 / 22050.0
const TN := 1024
const INV_RS := 1.0 / 2147483647.0

## Gesamtpegel (linear) vor dem Soft-Clip.
var level := 0.62
## Auspuff/Motor ohne Turbo (linear). Unter 1, damit der Turbo vorne steht.
var exhaust_level := 0.72
## So weit weicht der Auspuff zurück, solange das Turbo-Flattern läuft (0..1).
var flutter_duck := 0.6
var turbo_level := 2.6
var backfire_level := 0.55
var blowoff_level := 1.9
var whine_level := 1.0

static var _tab_on := PackedFloat32Array()
static var _tab_off := PackedFloat32Array()

# --- Zustand pro Sample ---
var _ph := 0.0
var _rpm := 1000.0
var _load := 0.0
var _g := 1.0
var _gt := 1.0
var _pulse := 0
var _cut_s := 0.0
var _rs := 0x1234567
var _clock := 0
var _z := PackedFloat32Array()      # Filterzustände
var _dcx := 0.0
var _dcy := 0.0
var _wph := 0.0
var _wf := 0.0
var _wamp := 0.0
var _tph := 0.0
var _tf := 1600.0
var _ta := 0.0
var _ts := 0.0
var _pop_env := 0.0
var _pop_lp := 0.0
var _th_env := 0.0
var _th_f := 60.0
var _th_ph := 0.0
var _bo_amp := 0.0
var _bo_att := 0.0
var _bo_dec := 0.0
var _bo_kdec := 0.999
var _bo_t := 0.0
var _bo_len := 0.4
# Turbo-Flattern ("sutututu", Verdichterpumpen) statt Abblasventil
var _fl_ph := 0.0
var _fl_tph := 0.0
var _fl_duck := 0.0
var _lift_bang_hi := 0.0
var _lift_bang_t := 0.0             # Fehlzündungen erst nach dem Flattern

# --- Steuerung pro Block ---
var _rng := RandomNumberGenerator.new()
var _last_gear := 1
var _shift_t := 0.0
var _blip_t := 0.0
var _thr_peak := 0.0
var _boost_peak := 0.0
var _rpm_peak := 0.0
var _lift_armed := false
var _lim_amt := 0.0
var _lim_ph := 0.0
var _bangs: Array = []              # [sample_time:int, amp:float], sortiert
var _first := true


func _init(seed_value: int = 8) -> void:
	_rng.seed = seed_value
	_rs = 0x1234567 + seed_value * 7919
	_z.resize(12)
	if _tab_on.is_empty():
		_build_tables()


## Aktueller Ausschlag des Turbo-Flatterns 0..1 (fuer die zitternde Ladedrucknadel).
func flutter() -> float:
	if _fl_ph < 0.0:
		return 0.0
	return clampf(_bo_amp / maxf(blowoff_level, 0.01) * _bo_dec, 0.0, 1.0) * (1.0 - _fl_ph)


static func _alpha(t: float, a: float) -> float:
	if t <= 0.0:
		return 0.0
	var u := t / a
	return u * exp(1.0 - u)


## Pulstabellen eines Arbeitszyklus (4 Zündungen, Zylinder 1-3-4-2 ungleich).
static func _build_tables() -> void:
	_tab_on.resize(TN)
	_tab_off.resize(TN)
	var amp_on := [1.0, 0.8, 0.94, 0.74]
	var amp_off := [0.62, 0.5, 0.58, 0.46]
	var offs := [0.0, 0.012, -0.008, 0.005]
	for i in TN:
		var x := float(i) / TN
		var von := 0.0
		var voff := 0.0
		for c in 4:
			var t: float = x - (c * 0.25 + offs[c])
			t = (t - floor(t)) * 4.0     # Zeit seit der Zündung in Zündperioden (0..4)
			von += amp_on[c] * (_alpha(t, 0.075) - 0.5 * _alpha(t - 0.2, 0.11) + 0.15 * _alpha(t - 0.55, 0.14))
			voff += amp_off[c] * (_alpha(t, 0.12) - 0.3 * _alpha(t - 0.32, 0.16))
		_tab_on[i] = von
		_tab_off[i] = voff
	for tab in [_tab_on, _tab_off]:
		var t2: PackedFloat32Array = tab
		# zweimal 3-Tap glätten (Kanten entschärfen gegen Aliasing)
		for _pass in 2:
			var cp := t2.duplicate()
			for i in TN:
				t2[i] = 0.25 * cp[(i - 1 + TN) % TN] + 0.5 * cp[i] + 0.25 * cp[(i + 1) % TN]
		var mean := 0.0
		for i in TN:
			mean += t2[i]
		mean /= TN
		for i in TN:
			t2[i] -= mean
	var pk := 0.0
	for i in TN:
		pk = maxf(pk, absf(_tab_on[i]))
	for i in TN:
		_tab_on[i] /= pk
		_tab_off[i] /= pk


## Turbo-Flattern (Gaswegnehmen) / kurzes Flattern beim Hochschalten auslösen.
func _blowoff(amp: float, tau: float, with_s: bool) -> void:
	if amp * blowoff_level <= _bo_amp * _bo_dec:
		return
	_bo_amp = amp * blowoff_level
	_bo_att = 1.0
	_bo_dec = 1.0
	_bo_kdec = SynthUtil.decay(tau)
	_bo_t = 0.0
	_bo_len = tau * 3.0
	_fl_ph = -0.6 if with_s else 0.0   # negative Phase = einleitendes "s"


func _schedule_bang(delay_s: float, amp: float) -> void:
	var t := _clock + int(delay_s * RATE)
	var e := [t, amp * backfire_level]
	var idx := 0
	while idx < _bangs.size() and int(_bangs[idx][0]) <= t:
		idx += 1
	_bangs.insert(idx, e)


## Rendert n Stereo-Frames (mono dupliziert). dt = verstrichene Spielzeit seit
## dem letzten Aufruf (Steuerwerte werden über den Block linear gerampt).
func render(st: CarAudioState, dt: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	if n <= 0:
		return out
	dt = clampf(dt, 0.0005, 0.25)

	# ------------------------------------------------ Steuerung (pro Block)
	var max_rpm := st.max_rpm
	var thr := clampf(st.throttle, 0.0, 1.0)
	if _first:
		_first = false
		_rpm = clampf(st.rpm, 500.0, max_rpm + 300.0)
		_last_gear = st.gear
	if st.gear != _last_gear:
		if st.gear > _last_gear and _last_gear >= 1:
			_shift_t = 0.12
			if _boost_peak > 0.4:
				_blowoff(0.35 * _boost_peak, 0.12, false)
			if st.rpm > 5000.0 and _rng.randf() < 0.45:
				_schedule_bang(0.03 + _rng.randf() * 0.04, 0.5)
		elif st.gear < _last_gear and st.gear >= 1:
			_blip_t = 0.09
		_last_gear = st.gear
	_shift_t = maxf(_shift_t - dt, 0.0)
	_blip_t = maxf(_blip_t - dt, 0.0)

	# Gaswegnehmen erkennen (aus hoher Last / Drehzahl)
	_thr_peak = maxf(thr, _thr_peak - dt * 2.5)
	_boost_peak = maxf(st.boost, _boost_peak - dt * 1.2)
	_rpm_peak = maxf(st.rpm, _rpm_peak - dt * 4000.0)
	if thr > 0.6:
		_lift_armed = true
	elif _lift_armed and thr < 0.2 and _thr_peak > 0.6:
		_lift_armed = false
		if _boost_peak > 0.3:
			_blowoff(0.55 + 0.45 * _boost_peak, 0.3 + 0.15 * _boost_peak, true)
		if _rpm_peak > 4800.0:
			_lift_bang_t = 0.75 if _boost_peak > 0.3 else 0.06
			_lift_bang_hi = clampf((_rpm_peak - 4800.0) / 2400.0, 0.0, 1.0)
	if _lift_bang_t > 0.0:
		_lift_bang_t -= dt
		if thr > 0.3:
			_lift_bang_t = 0.0   # wieder am Gas: kein Nachknallen
		elif _lift_bang_t <= 0.0:
			var count := mini(1 + int(_rng.randf() * (1.0 + 3.0 * _lift_bang_hi)), 4)
			var t := _rng.randf() * 0.08
			for k in count:
				_schedule_bang(t, lerpf(1.0, 0.55, float(k) / 4.0) * (0.7 + 0.3 * _rng.randf()))
				t += 0.045 + _rng.randf() * 0.12

	# Wieder am Gas (Schaltpause zählt nicht): Flattern sofort weich abbrechen
	if thr > 0.25 and _shift_t <= 0.0:
		_bo_kdec = minf(_bo_kdec, SynthUtil.decay(0.012))
	var load_t := thr
	if _shift_t > 0.0:
		load_t *= 0.08
	if _blip_t > 0.0:
		load_t = maxf(load_t, 0.75)
	var at_lim := st.rpm >= max_rpm - 100.0 and thr > 0.5
	_lim_amt = move_toward(_lim_amt, 1.0 if at_lim else 0.0, dt * 14.0)
	_lim_ph = fmod(_lim_ph + dt * 9.0, 1.0)
	var lim_cut := _lim_amt > 0.5 and _lim_ph < 0.5
	var p_mis := 0.0
	if st.misfiring:
		p_mis = 0.12 + 0.25 * thr
	p_mis += 0.04 * clampf(st.engine_damage - 0.3, 0.0, 1.0)
	var p_crackle := 0.0
	if thr < 0.1 and st.rpm > 3800.0 and _bo_amp * _bo_dec < 0.15:
		p_crackle = 0.035 * clampf((st.rpm - 3800.0) / 3000.0, 0.0, 1.0)
	var p_cutpop := 0.12 if not st.misfiring else 0.3

	var rpm_t := clampf(st.rpm, 500.0, max_rpm + 300.0)
	var rpm0 := _rpm
	var rpm1 := rpm0 + (rpm_t - rpm0) * SynthUtil.smooth_k(0.025, dt)
	var load0 := _load
	var load1 := load0 + (load_t - load0) * SynthUtil.smooth_k(0.035 if load_t > load0 else 0.07, dt)
	_rpm = rpm1
	_load = load1

	# Turbo: Laderdrehzahl folgt Ladedruck (träge, läuft nach)
	var ts_t := clampf(st.boost, 0.0, 1.0) * (0.35 + 0.65 * clampf(st.rpm / max_rpm, 0.0, 1.0))
	var ts0 := _ts
	_ts += (ts_t - _ts) * SynthUtil.smooth_k(0.3 if ts_t > _ts else 0.8, dt)
	var tf0 := _tf
	var tf1 := 1500.0 + 6200.0 * _ts
	_tf = tf1
	var ta0 := _ta
	var ta1 := 0.055 * pow(_ts, 1.5) * (0.35 + 0.65 * load1) * turbo_level
	_ta = ta1
	var tcf := SynthUtil.bp(tf1 * 1.02, 6.0)

	# Getriebe-Heulen (Tempo)
	var spd := absf(st.speed_kmh)
	var wf0 := _wf
	var wf1 := minf(spd / 3.6 / (TAU * 0.33) * 4.0 * 22.0, 4200.0)
	_wf = wf1
	var wa0 := _wamp
	var wa1 := 0.03 * smoothstep(10.0, 70.0, spd) * (0.35 + 0.65 * load1) * whine_level
	_wamp = wa1

	# Turbo-Flattern: weiche Luftstöße, Stoßrate fällt von 10,5 auf 6,5 pro Sekunde
	var bo_prog := clampf(_bo_t / maxf(_bo_len, 0.01), 0.0, 1.0)
	var fl_inc := lerpf(10.5, 6.5, bo_prog) * INV_RATE
	var fl_top := lerpf(1500.0, 1000.0, bo_prog)
	_bo_t += dt
	var bo_katt := SynthUtil.decay(0.004)

	# feste Resonanzen
	var c1 := SynthUtil.bp(150.0, 1.1)
	var c2 := SynthUtil.bp(520.0, 1.8)
	var c3 := SynthUtil.bp(1400.0, 2.4)
	var c1b := c1.x; var c1a := c1.y; var c1c := c1.z
	var c2b := c2.x; var c2a := c2.y; var c2c := c2.z
	var c3b := c3.x; var c3a := c3.y; var c3c := c3.z
	var tcb := tcf.x; var tca := tcf.y; var tcc := tcf.z
	var inv_n := 1.0 / n
	var d_rpm := (rpm1 - rpm0) * inv_n
	var d_load := (load1 - load0) * inv_n
	var d_tf := (tf1 - tf0) * inv_n
	var d_ta := (ta1 - ta0) * inv_n
	var d_wf := (wf1 - wf0) * inv_n
	var d_wa := (wa1 - wa0) * inv_n

	var next_bang := -1
	if not _bangs.is_empty():
		next_bang = int(_bangs[0][0])
	var pop_k := SynthUtil.decay(0.016)
	var th_k := SynthUtil.decay(0.055)

	# ------------------------------------------------ lokale Kopien
	var ton := _tab_on
	var toff := _tab_off
	var ph := _ph
	var g := _g
	var gt := _gt
	var pulse := _pulse
	var cut_s := _cut_s
	var rs := _rs
	var clk := _clock
	var z := _z
	var z11 := z[0]; var z12 := z[1]; var z21 := z[2]; var z22 := z[3]
	var z31 := z[4]; var z32 := z[5]; var zt1 := z[6]; var zt2 := z[7]
	var zb1 := z[8]; var zb2 := z[9]
	var dcx := _dcx
	var dcy := _dcy
	var wph := _wph
	var tph := _tph
	var pop_env := _pop_env
	var pop_lp := _pop_lp
	var th_env := _th_env
	var th_f := _th_f
	var th_ph := _th_ph
	var bo_amp := _bo_amp
	var bo_att := _bo_att
	var bo_dec := _bo_dec
	var bo_kdec := _bo_kdec
	var fl_ph := _fl_ph
	var fl_tph := _fl_tph
	var fl_duck := _fl_duck
	var duck_k := flutter_duck / maxf(blowoff_level, 0.01)
	var rpm_c := rpm0
	var load_c := load0
	var tf_c := tf0
	var ta_c := ta0
	var wf_c := wf0
	var wa_c := wa0
	var cutf := 1.0 if lim_cut else 0.0
	var lim := _lim_amt
	var lvl := level
	var rasp_base := 0.25 + 0.5 * clampf(st.engine_damage, 0.0, 1.0)

	for i in n:
		rpm_c += d_rpm
		load_c += d_load
		tf_c += d_tf
		ta_c += d_ta
		wf_c += d_wf
		wa_c += d_wa
		cut_s += (cutf - cut_s) * 0.003
		var f_cyc := (rpm_c - 350.0 * cut_s * lim) * (1.0 / 120.0)
		var inc := f_cyc * INV_RATE
		ph += inc
		if ph >= 1.0:
			ph -= 1.0
		var fp := ph * 4.0
		var pidx := int(fp)
		# --- neue Zündung: zündet sie?
		if pidx != pulse:
			pulse = pidx
			rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
			var u := float(rs) * INV_RS
			var cut := false
			if lim_cut:
				cut = u < 0.85
			elif u < p_mis:
				cut = true
			gt = 0.0 if cut else 1.0
			rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
			var u2 := float(rs) * INV_RS
			var pa := 0.0
			if cut and u2 < p_cutpop:
				pa = 0.35 + 0.3 * u
			elif load_c < 0.12 and u2 < p_crackle:
				pa = 0.25 + 0.35 * u
			if pa > 0.0:
				pa *= backfire_level
				pop_env = maxf(pop_env, pa)
				th_env = maxf(th_env, pa * 0.6)
				th_f = 95.0
		if clk == next_bang:
			var ba: float = _bangs[0][1]
			_bangs.pop_front()
			next_bang = int(_bangs[0][0]) if not _bangs.is_empty() else -1
			pop_env = maxf(pop_env, ba)
			th_env = maxf(th_env, ba)
			th_f = 110.0
		clk += 1
		g += (gt - g) * 0.07

		# --- Pulstabelle
		var x := ph * TN
		var ii := int(x)
		var fr := x - ii
		var i2 := (ii + 1) & (TN - 1)
		var a_on := ton[ii]
		var a_off := toff[ii]
		var von := a_on + (ton[i2] - a_on) * fr
		var voff := a_off + (toff[i2] - a_off) * fr
		var v := voff + (von - voff) * load_c

		# --- 8-Bit-Puls mit polyBLEP
		var fph := fp - pidx
		var dtp := inc * 4.0
		var duty := 0.5 - 0.25 * (1.0 - load_c)
		var sq := 1.0 if fph < duty else -1.0
		if fph < dtp:
			var t := fph / dtp
			sq += t + t - t * t - 1.0
		elif fph > 1.0 - dtp:
			var t := (fph - 1.0) / dtp
			sq += t * t + t + t + 1.0
		var fd := fph - duty
		if fd < 0.0:
			fd += 1.0
		if fd < dtp:
			var t := fd / dtp
			sq -= t + t - t * t - 1.0
		elif fd > 1.0 - dtp:
			var t := (fd - 1.0) / dtp
			sq -= t * t + t + t + 1.0

		# --- Rauheit
		rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
		var w := float(rs) * (2.0 * INV_RS) - 1.0
		var vp := maxf(v, 0.0)
		var src := (v * 0.9 + sq * (0.12 + 0.1 * load_c) + w * (0.06 + vp) * rasp_base * (0.5 + load_c)) * g

		# --- Resonanzen
		var y1 := c1b * src + z11
		z11 = z12 - c1a * y1
		z12 = -c1b * src - c1c * y1
		var y2 := c2b * src + z21
		z21 = z22 - c2a * y2
		z22 = -c2b * src - c2c * y2
		var y3 := c3b * src + z31
		z31 = z32 - c3a * y3
		z32 = -c3b * src - c3c * y3
		var e := src * 0.5 + y1 * 1.4 + y2 * 1.0 + y3 * (0.2 + 0.5 * load_c)

		# --- Auspuffknall: Rauschknack + tiefer Thump
		if pop_env > 0.0002:
			pop_env *= pop_k
			rs = (rs * 1103515245 + 12345) & 0x7FFFFFFF
			var pw := float(rs) * (2.0 * INV_RS) - 1.0
			pop_lp += (pw - pop_lp) * 0.5
			e += pop_lp * pop_env * 2.2
		if th_env > 0.0002:
			th_env *= th_k
			th_f += (38.0 - th_f) * 0.0012
			th_ph += th_f * INV_RATE
			if th_ph >= 1.0:
				th_ph -= 1.0
			e += sin(th_ph * TAU) * th_env * 1.6

		# --- Getriebe
		wph += wf_c * INV_RATE
		if wph >= 1.0:
			wph -= 1.0
		e += sin(wph * TAU) * wa_c

		# --- Sättigung + DC-Sperre
		var dr := e * (1.3 + 1.7 * load_c)
		e = dr / (1.0 + absf(dr))
		var yd := e - dcx + 0.996 * dcy
		dcx = e
		dcy = yd

		# --- Turbo
		tph += tf_c * INV_RATE
		if tph >= 1.0:
			tph -= 1.0
		var yt := tcb * w + zt1
		zt1 = zt2 - tca * yt
		zt2 = -tcb * w - tcc * yt
		# Auspuff geglättet absenken, solange der Turbo flattert
		fl_duck += (minf(bo_amp * bo_dec * duck_k, flutter_duck) - fl_duck) * 0.01
		var o := yd * exhaust_level * (1.0 - fl_duck) + (sin(tph * TAU) + yt * 1.6) * ta_c

		# --- Turbo-Flattern
		if bo_amp * bo_dec > 0.0002:
			bo_att *= bo_katt
			bo_dec *= bo_kdec
			fl_ph += fl_inc
			if fl_ph >= 1.0:
				fl_ph -= 1.0
			var gate := 0.0
			var fc := 3000.0
			if fl_ph < 0.0:
				gate = 0.45 * sin(fl_ph * -PI / 0.6)
			else:
				# "tu": weich anschwellen, Tonhöhe fällt, lang ausklingen
				var q := 1.0 - fl_ph
				gate = smoothstep(0.0, 0.2, fl_ph) * q * sqrt(q) * 1.5
				fc = 450.0 + fl_top * q * q
			# durchstimmbares Bandfilter (SVF) aufs Rauschen
			zb1 += TAU * INV_RATE * fc * zb2
			zb2 += TAU * INV_RATE * fc * (w - zb1 - 0.45 * zb2)
			fl_tph += fc * 0.5 * INV_RATE
			if fl_tph >= 1.0:
				fl_tph -= 1.0
			var tu := zb2 * 0.8 + sin(fl_tph * TAU) * 0.12
			o += tu * gate * bo_amp * (1.0 - bo_att) * bo_dec

		# --- Pegel + weicher Clip (Spitze <= 0.94)
		o *= lvl
		if o > 1.5:
			o = 1.5
		elif o < -1.5:
			o = -1.5
		o = (o - o * o * o * (1.0 / 6.75)) * 0.94
		out[i] = Vector2(o, o)

	# ------------------------------------------------ zurückschreiben
	_ph = ph
	_g = g
	_gt = gt
	_pulse = pulse
	_cut_s = cut_s
	_rs = rs
	_clock = clk
	z[0] = z11; z[1] = z12; z[2] = z21; z[3] = z22
	z[4] = z31; z[5] = z32; z[6] = zt1; z[7] = zt2
	z[8] = zb1; z[9] = zb2
	_z = z
	_dcx = dcx
	_dcy = dcy
	_wph = wph
	_tph = tph
	_pop_env = pop_env
	_pop_lp = pop_lp
	_th_env = th_env
	_th_f = th_f
	_th_ph = th_ph
	_bo_att = bo_att
	_bo_dec = bo_dec
	_fl_ph = fl_ph
	_fl_tph = fl_tph
	_fl_duck = fl_duck
	if bo_amp * bo_dec <= 0.0002:
		_bo_amp = 0.0
	# verpasste Knaller (Block übersprungen) nachholen statt hängen
	while not _bangs.is_empty() and int(_bangs[0][0]) < _clock:
		var late: Array = _bangs.pop_front()
		_pop_env = maxf(_pop_env, float(late[1]))
		_th_env = maxf(_th_env, float(late[1]))
		_th_f = 110.0
	return out
