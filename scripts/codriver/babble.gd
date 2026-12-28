class_name RadioBabble
extends RefCounted
## Prozedurales Funk-Brabbeln: unverständliche "Sprech"-Silben im Stil alter
## Konsolenspiele, durch ein 80er-Rallye-Funkgerät. Komplett zur Laufzeit
## synthetisiert, keine Dateien.
##
## Pro Ansage eine Silbenfolge, deren Länge und Rhythmus dem Text folgen
## (Silben aus den Vokalgruppen der Wörter, kurze Pausen zwischen Wörtern,
## längere bei "," und vor "in"). Silbe = Sägezahn-Quelle (Grundton 110–165 Hz)
## durch drei Formant-Bandpässe eines pro Wort deterministisch gewählten Vokals,
## Satzmelodie fällt am Ende. Funk-Kette: Bandpass 300–3000 Hz, Sättigung,
## Bitcrush, Grundrauschen, "Kschhk" beim Drücken und Loslassen der Sprechtaste.
##
## Dringlichkeit (0..1) aus der Note: höher, schneller, lauter. Kuppe/Sprung
## bekommen ein steigendes Silbenmuster. Gleicher Text + gleiche Note = gleicher Puffer.

const RATE := 22050
const MAX_SPEECH := 1.15          ## s, längere Silbenfolgen werden zusammengestaucht
const MIN_SPEECH := 0.42          ## s, kürzere werden gedehnt
const KEY_IN := 0.075             ## s Sprechtaste drücken
const KEY_OUT := 0.10             ## s Sprechtaste loslassen
## Formanten F1, F2, F3 (Hz) einer tiefen Männerstimme: a, e, i, o, u, ä
const VOWELS := [[730.0, 1090.0, 2440.0], [530.0, 1840.0, 2480.0], [290.0, 2250.0, 2890.0],
	[570.0, 840.0, 2410.0], [320.0, 870.0, 2240.0], [660.0, 1700.0, 2400.0]]
const FORMANT_GAIN := [1.0, 0.6, 0.28]


class Biquad:
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var z1 := 0.0
	var z2 := 0.0

	## RBJ-Filter: kind "bp" (0 dB Spitze), "lp", "hp".
	func setup(kind: String, freq: float, q: float) -> Biquad:
		var w := TAU * freq / RadioBabble.RATE
		var cw := cos(w)
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		match kind:
			"bp":
				b0 = alpha
				b1 = 0.0
				b2 = -alpha
			"lp":
				b0 = (1.0 - cw) * 0.5
				b1 = 1.0 - cw
				b2 = (1.0 - cw) * 0.5
			"hp":
				b0 = (1.0 + cw) * 0.5
				b1 = -(1.0 + cw)
				b2 = (1.0 + cw) * 0.5
		a1 = -2.0 * cw
		a2 = 1.0 - alpha
		b0 /= a0
		b1 /= a0
		b2 /= a0
		a1 /= a0
		a2 /= a0
		return self

	func process(x: float) -> float:
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		return y


## Dringlichkeit und Muster aus einer Note (Dictionary aus Pacenotes) oder leer.
static func profile_for(note: Dictionary) -> Dictionary:
	var u := 0.35
	var rising := false
	var mods: Array = note.get("mods", [])
	match String(note.get("kind", "")):
		"corner":
			var sev := int(note.get("sev", 4))
			u = [1.0, 0.72, 0.58, 0.42, 0.3, 0.22, 0.16][clampi(sev, 0, 6)]
			if mods.has("abzweig") or mods.has("achtung"):
				u = maxf(u, 0.95)
			if mods.has("zieht_zu"):
				u = minf(1.0, u + 0.15)
			if mods.has("kuppe") or mods.has("sprung"):
				rising = true
		"crest":
			u = 0.6 if mods.has("sprung") else 0.4
			rising = true
		"finish":
			u = 0.5
	return {"urgency": u, "rising": rising}


## Synthetisiert eine Ansage als Mono-Samples (-1..1, RATE Hz).
static func synth(text: String, prof: Dictionary) -> PackedFloat32Array:
	var u: float = clampf(float(prof.get("urgency", 0.35)), 0.0, 1.0)
	var rising: bool = prof.get("rising", false)

	# --- Silbenplan ---
	var plan: Array[Dictionary] = []    # {gap} oder {syl, word, j, nsyl}
	var cleaned := text.replace(",", " , ").replace("!", " ")
	var words := cleaned.split(" ", false)
	for w in words:
		if w == ",":
			plan.append({"gap": 0.13})
			continue
		if w == "in":
			plan.append({"gap": 0.07})
		elif not plan.is_empty() and not plan[-1].has("gap"):
			plan.append({"gap": 0.045})
		var n := _syllables(w)
		for j in n:
			plan.append({"syl": true, "word": w, "j": j, "nsyl": n})
	var syl_count := 0
	var gap_total := 0.0
	for e in plan:
		if e.has("gap"):
			gap_total += float(e.gap)
		else:
			syl_count += 1
	if syl_count == 0:
		return PackedFloat32Array()
	var syl_dur := lerpf(0.118, 0.082, u)
	var syl_gap := 0.016
	var speech := syl_count * (syl_dur + syl_gap) + gap_total
	# kurze Ansagen etwas dehnen (min. ~0.6 s gesamt), lange stauchen
	var squeeze := clampf(MIN_SPEECH / speech, 1.0, 1.7) if speech < MIN_SPEECH else minf(1.0, MAX_SPEECH / speech)
	syl_dur *= squeeze
	syl_gap *= squeeze

	var f0 := lerpf(112.0, 162.0, u)
	var amp := lerpf(0.6, 0.95, u)
	var total := KEY_IN + speech * squeeze + KEY_OUT + 0.02
	var out := PackedFloat32Array()
	out.resize(int(total * RATE) + 1)
	var pos := int(KEY_IN * RATE)
	var k := 0
	var phase := 0.0
	var crng := RandomNumberGenerator.new()

	for e in plan:
		if e.has("gap"):
			pos += int(float(e.gap) * squeeze * RATE)
			continue
		var w: String = e.word
		var j: int = e.j
		var wr := RandomNumberGenerator.new()
		wr.seed = absi(w.to_lower().hash()) + j * 7919
		var vowel: Array = VOWELS[wr.randi_range(0, VOWELS.size() - 1)]
		# Satzmelodie: leicht steigend, am Ende fallend
		var x := float(k) / maxf(1.0, float(syl_count - 1))
		var contour := 1.04 + 0.05 * sin(x * PI * 0.8) - 0.2 * pow(x, 2.2)
		var f := f0 * contour * (1.0 + wr.randf_range(-0.07, 0.09))
		if rising:
			f *= 1.0 + 0.11 * float(j) + 0.04 * float(k % 3)
		var f_end := f * (0.93 if not rising else 1.08)
		var ns := int(syl_dur * RATE * wr.randf_range(0.85, 1.15))
		var formants: Array[Biquad] = []
		for fi in 3:
			var ff: float = vowel[fi] * wr.randf_range(0.94, 1.06)
			formants.append(Biquad.new().setup("bp", ff, ff / 90.0))
		var onset := 0
		if wr.randf() < 0.6:
			onset = int(RATE * wr.randf_range(0.010, 0.022))
		crng.seed = wr.seed + 13
		var hiss := Biquad.new().setup("hp", 2200.0, 0.7)
		for s in ns + onset:
			var idx := pos + s
			if idx >= out.size():
				break
			var v := 0.0
			if s < onset:
				# Konsonant: kurzer Zischer
				var t := float(s) / onset
				v = hiss.process(crng.randf_range(-1.0, 1.0)) * 0.5 * (1.0 - t)
			else:
				var sv := s - onset
				var t := float(sv) / ns
				var fc := lerpf(f, f_end, t)
				phase = fmod(phase + fc / RATE, 1.0)
				var src := 2.0 * phase - 1.0
				var env := minf(1.0, sv / (0.008 * RATE)) * minf(1.0, (ns - sv) / (0.022 * RATE))
				for fi in 3:
					v += formants[fi].process(src) * FORMANT_GAIN[fi]
				v *= env * 3.2
			out[idx] += v
		pos += ns + onset + int(syl_gap * RATE)
		k += 1

	# --- Normieren, Funk-Kette ---
	var peak := 0.0001
	for v in out:
		peak = maxf(peak, absf(v))
	var hp := Biquad.new().setup("hp", 320.0, 0.75)
	var lp := Biquad.new().setup("lp", 2900.0, 0.75)
	var hp2 := Biquad.new().setup("hp", 320.0, 0.75)
	var lp2 := Biquad.new().setup("lp", 2900.0, 0.75)
	var nrng := RandomNumberGenerator.new()
	nrng.seed = absi(text.hash()) + 31
	var held := 0.0
	var drive := 2.6
	var norm := tanh(drive)
	var key_in_n := int(KEY_IN * RATE)
	var key_out_start := out.size() - int(KEY_OUT * RATE)
	for i in out.size():
		var v := out[i] / peak * amp * 0.75
		# Grundrauschen + Sprechtasten-"Kschhk"
		var noise := nrng.randf_range(-1.0, 1.0)
		var nv := noise * 0.035
		if i < key_in_n:
			var t := float(i) / key_in_n
			nv += noise * 0.42 * (1.0 - t) * (1.0 - t)
			if i < 4:
				nv += 0.7 if i % 2 == 0 else -0.7
		elif i >= key_out_start:
			var t := float(i - key_out_start) / maxf(1.0, out.size() - key_out_start)
			nv += noise * 0.36 * sin(t * PI) * (1.0 - 0.4 * t)
			if i - key_out_start < 4:
				nv += 0.6 if i % 2 == 0 else -0.6
		v += nv
		v = lp2.process(lp.process(hp2.process(hp.process(v))))
		v = tanh(v * drive) / norm
		# Bitcrush: halbe Abtastrate, 6 Bit
		if i % 2 == 0:
			held = roundf(v * 32.0) / 32.0
		out[i] = clampf(held * 0.9, -0.95, 0.95)
	return out


## Grobe Silbenzahl: Vokalgruppen, Zahlen nach Ziffern, 1..4.
static func _syllables(w: String) -> int:
	var s := w.to_lower()
	if s.is_valid_int():
		return clampi(s.length() + 1, 2, 4)
	var n := 0
	var in_vowel := false
	for c in s:
		var vowel := "aeiouäöüy".contains(c)
		if vowel and not in_vowel:
			n += 1
		in_vowel = vowel
	return clampi(n, 1, 4)


static func to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


static func length_seconds(samples: PackedFloat32Array) -> float:
	return samples.size() / float(RATE)
