#pragma once
#include <cmath>
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>
#include <sstream>
#include <algorithm>
using namespace std;
const double SR = 44100, PI = 3.14159265358979;
typedef vector<float> Buf;
static uint32_t rs = 12345;
inline float rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return (rs / 4294967295.0f) * 2 - 1; }
inline double hz(double m) { return 440 * pow(2, (m - 69) / 12); }

struct Svf { double a = 0, b = 0, g = 0, k = 1, a1 = 0, a2 = 0, a3 = 0;
	void set(double fc, double res) { fc = min(max(fc, 20.0), SR * .45); g = tan(PI * fc / SR); k = 2 - 1.9 * res; a1 = 1 / (1 + g * (g + k)); a2 = g * a1; a3 = g * a2; }
	double lp(double x) { double v3 = x - b, v1 = a1 * a + a2 * v3, v2 = b + a2 * a + a3 * v3; a = 2 * v1 - a; b = 2 * v2 - b; bp = v1; hp = x - k * v1 - v2; return v2; }
	double bp = 0, hp = 0; };

struct Bus { Buf L, R; double gain = 1, rev = 0, dly = 0, duck = 0, hp = 20; string name; };
struct Song { double bpm, s16; int bars; size_t N; vector<Bus> bus; vector<double> kicks; vector<string> chords; string key;
	Song(double b, int n) : bpm(b), bars(n) { s16 = 60 / b / 4; N = size_t((n * 16 * s16 + 2.6) * SR); }
	int add(string nm, double g, double rev = 0, double dly = 0, double duck = 0, double hp = 20) { Bus x; x.L.assign(N, 0); x.R.assign(N, 0); x.gain = g; x.rev = rev; x.dly = dly; x.duck = duck; x.hp = hp; x.name = nm; bus.push_back(x); return bus.size() - 1; }
	double at(double step) { return step * s16; } };

enum { SAW, PULSE, TRI, SINE };
struct Patch { int wave = SAW; double pw = .5, pwm = 0; int n = 1; double det = 0, width = 0, sub = 0, oct = 0;
	double cut = 18000, env = 0, fd = .2, res = 0; double a = .003, d = .1, s = .8, r = .05;
	double vib = 0, vrate = 5.6, vdel = .18; double slide = 0, slt = .04; double drive = 0; double steps = 0; };

inline double blep(double t, double dt) { if (t < dt) { t /= dt; return t + t - t * t - 1; } if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; } return 0; }
inline double osc(int w, double p, double dt, double pw) {
	if (w == SAW) return 2 * p - 1 - blep(p, dt);
	if (w == PULSE) { double q = p - pw; if (q < 0) q += 1; return ((p < pw ? 1 : -1) + blep(p, dt) - blep(q, dt)) - (2 * pw - 1); }
	if (w == TRI) return p < .5 ? 4 * p - 1 : 3 - 4 * p;
	return sin(2 * PI * p); }

inline void voice(Song &S, int b, double t, double dur, double note, const Patch &P, double vel = 1, double pan = 0) {
	size_t i0 = size_t(max(0.0, t) * SR), n = size_t((dur + P.r * 5) * SR); auto &B = S.bus[b];
	vector<double> ph(P.n), ph2(P.n), dt(P.n), pl(P.n), pr(P.n);
	for (int k = 0; k < P.n; k++) { ph[k] = P.n > 1 ? (rnd() * .5 + .5) : 0; ph2[k] = P.n > 1 ? (rnd() * .5 + .5) : 0; double x = P.n > 1 ? 2.0 * k / (P.n - 1) - 1 : 0;
		dt[k] = hz(note + x * P.det / 100) / SR; double q = (P.n > 1 ? ((k % 2 ? 1 : -1) * (.35 + .65 * fabs(x))) * P.width : 0) + pan; q = max(-1.0, min(1.0, q)); pl[k] = cos((q + 1) * PI / 4) * 1.414; pr[k] = sin((q + 1) * PI / 4) * 1.414; }
	double sp = 0, nrm = vel / sqrt((double)P.n), e = 0, rel = 1; Svf fl, fr; size_t rl = size_t(dur * SR); double relk = exp(-1 / (P.r * SR)), dk = exp(-1 / (P.d * SR));
	double env = 1; double m = 1; double dn = tanh(1 + P.drive);
	for (size_t i = 0; i < n && i0 + i < S.N; i++) { double tt = i / SR;
		if (i % 8 == 0) { m = 1; if (P.vib) { double v = min(1.0, max(0.0, (tt - P.vdel) / .15)); m *= pow(2, P.vib * v * sin(2 * PI * P.vrate * tt) / 1200); } if (P.slide) m *= pow(2, P.slide * exp(-tt / P.slt) / 12);
			double fc = P.cut * pow(2, P.env * exp(-tt / P.fd)); fl.set(fc, P.res); fr.set(fc, P.res); }
		if (tt < P.a) e = tt / P.a; else { env *= dk; e = P.s + (1 - P.s) * env; }
		if (i > rl) rel *= relk;
		double l = 0, r = 0, pw = P.pw + P.pwm * sin(2 * PI * .7 * (tt + t));
		for (int k = 0; k < P.n; k++) { double d = dt[k] * m; double x = osc(P.wave, ph[k], d, pw); if (P.steps) x = floor((x + 1) * .5 * P.steps + .5) / P.steps * 2 - 1;
			ph[k] += d; if (ph[k] >= 1) ph[k] -= 1;
			if (P.oct) { x += P.oct * osc(P.wave == SAW ? PULSE : P.wave, ph2[k], 2 * d, .5); ph2[k] += 2 * d; if (ph2[k] >= 1) ph2[k] -= 1; }
			l += x * pl[k]; r += x * pr[k]; }
		if (P.sub) { sp += dt[0] * m * .5; if (sp >= 1) sp -= 1; double x = sin(2 * PI * sp) * P.sub * sqrt((double)P.n); l += x; r += x; }
		if (P.cut < 17000) { l = fl.lp(l); r = fr.lp(r); }
		l *= nrm; r *= nrm; if (P.drive) { l = tanh(l * (1 + P.drive)) / dn; r = tanh(r * (1 + P.drive)) / dn; }
		double g = e * rel; if (i + 60 > n) g *= (n - i) / 60.0; B.L[i0 + i] += l * g * .3; B.R[i0 + i] += r * g * .3; } }

// ---- Noten ----
inline int pc(const string &s, size_t &i) { static const int b[] = { 9, 11, 0, 2, 4, 5, 7 }; int p = b[tolower(s[i]) - 'a']; i++; if (i < s.size() && s[i] == '#') { p++; i++; } else if (i < s.size() && s[i] == 'b') { p--; i++; } return (p + 12) % 12; }
struct Note { double at, len; int m; int bar; };
inline vector<Note> parse(const string &txt, double start) { vector<Note> o; stringstream ss(txt); string w; double p = start; int bar = 0; double inb = 0;
	while (ss >> w) { if (w == "|") { if (fabs(inb - 16) > .01) { fprintf(stderr, "TAKT %d hat %g Schritte\n", bar, inb); exit(1); } inb = 0; bar++; continue; }
		size_t c = w.find(':'); double l = atof(w.c_str() + c + 1); if (w[0] != '-') { size_t i = 0; int q = pc(w, i); int base = tolower(w[0]) == 'c' && q == 11 ? -1 : 0; int m = 12 * (atoi(w.c_str() + i) + 1 + base) + q; o.push_back({ p, l, m, int(p / 16) }); } p += l; inb += l; }
	if (fabs(inb - 16) > .01) { fprintf(stderr, "TAKT %d hat %g Schritte\n", bar, inb); exit(1); } return o; }
struct Chord { int root; vector<int> t; };
inline Chord chord(const string &s) { size_t i = 0; Chord c; c.root = pc(s, i); bool mi = i < s.size() && s[i] == 'm'; c.t = { c.root, (c.root + (mi ? 3 : 4)) % 12, (c.root + 7) % 12 }; if (s.find('7') != string::npos) c.t.push_back((c.root + 10) % 12); return c; }
inline vector<int> voicing(const Chord &c, int lo) { vector<int> o; for (int q : c.t) { int m = lo + ((q - lo) % 12 + 12) % 12; o.push_back(m); } sort(o.begin(), o.end()); return o; }
inline int bassn(const Chord &c, int lo) { return lo + ((c.root - lo) % 12 + 12) % 12; }
inline bool in(const Chord &c, int m) { for (int q : c.t) if (((m % 12) + 12) % 12 == q) return true; return false; }
// Zweite Stimme: eine Terz tiefer in der Tonart, lange Toene immer im Akkord
inline int third(const Chord &c, vector<int> scale, int m, double len) { set<int>* dummy = 0; (void)dummy; int seen = 0;
	auto has = [&](int x) { x = (x + 120) % 12; if (in(c, x)) return true; for (int q : c.t) if ((q + 1) % 12 == x || (q + 11) % 12 == x) { bool sc = false; for (int z : scale) if (z == q) sc = true; if (!sc) return false; } for (int z : scale) if (z == x) return true; return false; };
	int x = m - 1; for (; x > m - 12; x--) if (has(x) && ++seen == 2) break;
	if (len >= 3 && !in(c, x)) for (x = m - 3; x > m - 12; x--) if (in(c, x)) break; return x; }

// ---- Schlagzeug ----
inline void put(Song &S, int b, size_t i, double l, double r) { if (i < S.N) { S.bus[b].L[i] += l; S.bus[b].R[i] += r; } }
inline void kick(Song &S, int b, double t, double v = 1, double len = .11, double f0 = 48, bool mark = true) { size_t i0 = t * SR; double p = 0; if (mark) S.kicks.push_back(t);
	for (size_t i = 0; i < SR * len * 5; i++) { double tt = i / SR; double f = f0 + 210 * exp(-tt / .018) + 60 * exp(-tt / .06); p += f / SR; double x = sin(2 * PI * p) * exp(-tt / len) * min(1.0, tt / .0008); x += rnd() * .35 * exp(-tt / .003); x = tanh(x * 2.2) * .8 * v; put(S, b, i0 + i, x, x); } }
inline void clap(Song &S, int b, double t, double v = 1, double tail = .09) { size_t i0 = t * SR; Svf a, c; a.set(1500, .45); c.set(1750, .4);
	for (size_t i = 0; i < SR * tail * 6; i++) { double tt = i / SR, e = 0; for (int k = 0; k < 3; k++) if (tt >= k * .011) e = max(e, exp(-(tt - k * .011) / .006)); if (tt > .03) e = max(e, .75 * exp(-(tt - .03) / tail)); a.lp(rnd()); c.lp(rnd()); put(S, b, i0 + i, (a.bp * .9 + a.hp * .16) * e * v * 1.1, (c.bp * .9 + c.hp * .16) * e * v * 1.1); } }
inline void snare(Song &S, int b, double t, double v = 1, double len = .11, double tone = 190) { size_t i0 = t * SR; double p = 0; Svf h; h.set(1400, .1);
	for (size_t i = 0; i < SR * len * 6; i++) { double tt = i / SR; p += tone * (1 + .9 * exp(-tt / .012)) / SR; h.lp(rnd()); double x = sin(2 * PI * p) * exp(-tt / (len * .6)) * .7 + (h.hp * .55 + h.bp * .4) * exp(-tt / len); x = tanh(x * 1.6) * .62 * v; put(S, b, i0 + i, x, x); } }
inline void hat(Song &S, int b, double t, double v = 1, double len = .025, double pan = 0, double fc = 8500) { size_t i0 = t * SR; Svf h; h.set(fc, .2); static const double f[] = { 2093, 3171, 4217, 5430, 6219, 7411 }; double p[6] = {};
	for (size_t i = 0; i < SR * len * 6; i++) { double tt = i / SR, x = 0; for (int k = 0; k < 6; k++) { p[k] += f[k] / SR; if (p[k] > 1) p[k] -= 1; x += p[k] < .5 ? 1 : -1; } h.lp(x * .09 + rnd() * .4); double y = h.hp * exp(-tt / len) * v * .5; put(S, b, i0 + i, y * (1 - pan), y * (1 + pan)); } }
inline void crash(Song &S, int b, double t, double v = 1, double len = .55) { size_t i0 = t * SR; Svf h, g; h.set(4200, .1); g.set(4600, .1);
	for (size_t i = 0; i < SR * len * 6; i++) { double e = exp(-(i / SR) / len) * v * .42; h.lp(rnd()); g.lp(rnd()); put(S, b, i0 + i, h.hp * e, g.hp * e); } }
inline void tom(Song &S, int b, double t, double f, double v = 1, double pan = 0) { size_t i0 = t * SR; double p = 0; for (size_t i = 0; i < SR * .7; i++) { double tt = i / SR; p += f * (1 + .7 * exp(-tt / .03)) / SR; double x = tanh((sin(2 * PI * p) + rnd() * .12 * exp(-tt / .02)) * exp(-tt / .13) * 1.5) * .6 * v; put(S, b, i0 + i, x * (1 - pan), x * (1 + pan)); } }
inline void riser(Song &S, int b, double t, double len, double v = 1) { size_t i0 = t * SR, n = len * SR; Svf a, c; for (size_t i = 0; i < n; i++) { double x = i / (double)n; if (i % 16 == 0) { a.set(400 * pow(20, x), .6); c.set(430 * pow(20, x), .6); } a.lp(rnd()); c.lp(rnd()); double e = x * x * v * .32; put(S, b, i0 + i, a.bp * e, c.bp * e); } }
// Rauschen wie aus der alten Konsole: Schieberegister mit festem Takt
inline void chipnoise(Song &S, int b, double t, double rate, double len, double v) { size_t i0 = t * SR; double p = 0; static uint32_t l = 1; double o = 1; for (size_t i = 0; i < len * 5 * SR; i++) { p += rate / SR; while (p >= 1) { p -= 1; uint32_t bit = (l ^ (l >> 1)) & 1; l = (l >> 1) | (bit << 14); o = (l & 1) ? 1 : -1; } double e = floor(exp(-(i / SR) / len) * 15 + .5) / 15; put(S, b, i0 + i, o * e * v * .28, o * e * v * .28); } }

// ---- Hall, Echo, Summe ----
struct Reverb { vector<vector<double>> d; vector<double> lp; size_t i = 0; double fb, dmp; Reverb(double f, double da) : fb(f), dmp(da) { for (int n : { 1423, 1777, 1999, 2341, 2647, 2903, 3209, 3617 }) d.push_back(vector<double>(n, 0)); lp.assign(8, 0); }
	void run(double l, double r, double &ol, double &or_) { double y[8], s = 0; for (int k = 0; k < 8; k++) { y[k] = d[k][i % d[k].size()]; lp[k] += (y[k] - lp[k]) * dmp; s += lp[k]; } s *= .25; for (int k = 0; k < 8; k++) d[k][i % d[k].size()] = (lp[k] - s) * fb + (k % 2 ? r : l); i++; ol = (y[0] - y[2] + y[4] - y[6]) * .4; or_ = (y[1] - y[3] + y[5] - y[7]) * .4; } };

inline double lufs(const Buf &L, const Buf &R) { // K-Bewertung nach BS.1770, mit Torschwelle
	auto kf = [](const Buf &x) { vector<double> y(x.size()); double b[] = { 1.5308412300503478, -2.6509799951547297, 1.1690790799215869 }, a[] = { -1.6636551132560204, .7125954280732254 }, a2[] = { -1.9891696736297957, .9891990357870394 };
		double x1 = 0, x2 = 0, y1 = 0, y2 = 0, u1 = 0, u2 = 0, w1 = 0, w2 = 0; for (size_t i = 0; i < x.size(); i++) { double v = b[0] * x[i] + b[1] * x1 + b[2] * x2 - a[0] * y1 - a[1] * y2; x2 = x1; x1 = x[i]; y2 = y1; y1 = v; double w = v - 2 * u1 + u2 - a2[0] * w1 - a2[1] * w2; u2 = u1; u1 = v; w2 = w1; w1 = w; y[i] = w; } return y; };
	auto a = kf(L), b = kf(R); vector<double> z; size_t W = .4 * SR, H = .1 * SR; for (size_t s = 0; s + W < a.size(); s += H) { double e = 0; for (size_t i = s; i < s + W; i++) e += a[i] * a[i] + b[i] * b[i]; z.push_back(e / W); }
	auto mean = [&](double th) { double e = 0; int n = 0; for (double x : z) if (x > th) { e += x; n++; } return n ? e / n : 1e-12; }; double m = mean(pow(10, (-70 + .691) / 10)); m = mean(m * .1); return -.691 + 10 * log10(m); }

inline void mix(Song &S, const string &file, double revfb = .82, double dly16 = 3, double dfb = .38, double target = -14) {
	sort(S.kicks.begin(), S.kicks.end()); vector<float> duck(S.N, 0); for (double t : S.kicks) for (size_t i = 0; i < SR * .24; i++) { size_t j = t * SR + i; double x = i / (SR * .24); double e = i < 90 ? i / 90.0 : 1 - x * x * (3 - 2 * x); if (j < S.N) duck[j] = max(duck[j], (float)e); }
	Buf L(S.N, 0), R(S.N, 0), rl(S.N, 0), rr(S.N, 0), dl(S.N, 0), dr(S.N, 0);
	printf("%s\n", file.c_str());
	for (auto &B : S.bus) { Svf hl, hr; hl.set(B.hp, 0.31); hr.set(B.hp, 0.31); double e = 0; Buf tl(S.N), tr(S.N); for (size_t i = 0; i < S.N; i++) { double l = B.L[i], r = B.R[i]; if (B.hp > 25) { hl.lp(l); hr.lp(r); l = hl.hp; r = hr.hp; } double g = 1 - B.duck * duck[i]; tl[i] = l * g; tr[i] = r * g; }
		double G = pow(10, (B.gain - lufs(tl, tr)) / 20); for (size_t i = 0; i < S.N; i++) { double l = tl[i] *= G, r = tr[i] *= G; L[i] += l; R[i] += r; rl[i] += l * B.rev; rr[i] += r * B.rev; dl[i] += l * B.dly; dr[i] += r * B.dly; }
		printf("   %-8s %6.1f LUFS\n", B.name.c_str(), lufs(tl, tr)); }
	size_t D = dly16 * S.s16 * SR; vector<double> a(D, 0), b(D, 0); double la = 0, lb = 0; Svf ha, hb; ha.set(350, .3); hb.set(350, .3);
	for (size_t i = 0; i < S.N; i++) { double x = a[i % D], y = b[i % D]; la += (x - la) * .45; lb += (y - lb) * .45; ha.lp(la); hb.lp(lb); a[i % D] = (dl[i] + dr[i]) * .5 + hb.hp * dfb; b[i % D] = ha.hp * .95; L[i] += ha.hp + hb.hp * .25; R[i] += hb.hp + ha.hp * .25; rl[i] += ha.hp * .15; rr[i] += hb.hp * .15; }
	Reverb rv(revfb, .55); Svf r1, r2; r1.set(260, .3); r2.set(260, .3); for (size_t i = 0; i < S.N; i++) { double l, r; size_t j = i > 700 ? i - 700 : 0; rv.run(rl[j], rr[j], l, r); r1.lp(l); r2.lp(r); L[i] += r1.hp; R[i] += r2.hp; }
	Svf h1, h2; h1.set(32, .31); h2.set(32, .31); for (size_t i = 0; i < S.N; i++) { h1.lp(L[i]); h2.lp(R[i]); L[i] = h1.hp; R[i] = h2.hp; }
	size_t F = .9 * SR; for (size_t i = S.N - F; i < S.N; i++) { double g = (S.N - i) / (double)F; L[i] *= g; R[i] *= g; }
	double g = pow(10, (target - lufs(L, R)) / 20); Buf ol(S.N), orr(S.N); double red = 0; // Spitzenbegrenzer mit Vorausblick
	for (int it = 0; it < 4; it++) { const size_t A = 180; vector<float> need(S.N, 1); for (size_t i = 0; i < S.N; i++) { double p = max(fabs(L[i]), fabs(R[i])) * g; if (p > .89) need[i] = .89 / p; }
		vector<float> mn(S.N, 1); { vector<size_t> q(S.N); size_t h = 0, t = 0; for (size_t i = 0; i < S.N + A; i++) { if (i < S.N) { while (t > h && need[q[t - 1]] >= need[i]) t--; q[t++] = i; } if (i >= A) { size_t c = i - A; while (h < t && q[h] + 0 < c) h++; mn[c] = h < t ? need[q[h]] : 1; } } }
		double e = 1; vector<float> ge(S.N); for (size_t i = 0; i < S.N; i++) { if (mn[i] < e) e = mn[i]; else e += (mn[i] - e) * .0004; ge[i] = e; } double s = A; for (size_t i = 0; i < S.N; i++) { s += ge[i] - (i >= A ? ge[i - A] : 1.f); double k = s / A; red = max(red, 1 - k); ol[i] = L[i] * g * k; orr[i] = R[i] * g * k; }
		double d = target - lufs(ol, orr); if (fabs(d) < .1) break; if (it < 3) g *= pow(10, d / 20), red = 0; }
	double pk = 0, cor = 0, el = 0, er = 0; FILE *f = fopen(file.c_str(), "wb"); uint32_t n = S.N * 4, x; uint16_t w; fwrite("RIFF", 1, 4, f); x = 36 + n; fwrite(&x, 4, 1, f); fwrite("WAVEfmt ", 1, 8, f); x = 16; fwrite(&x, 4, 1, f); w = 1; fwrite(&w, 2, 1, f); w = 2; fwrite(&w, 2, 1, f); x = 44100; fwrite(&x, 4, 1, f); x = 176400; fwrite(&x, 4, 1, f); w = 4; fwrite(&w, 2, 1, f); w = 16; fwrite(&w, 2, 1, f); fwrite("data", 1, 4, f); fwrite(&n, 4, 1, f);
	for (size_t i = 0; i < S.N; i++) { pk = max(pk, (double)max(fabs(ol[i]), fabs(orr[i]))); cor += ol[i] * orr[i]; el += ol[i] * ol[i]; er += orr[i] * orr[i]; int16_t v[2] = { (int16_t)lrint(max(-1.f, min(1.f, ol[i])) * 32766 + rnd() * .5), (int16_t)lrint(max(-1.f, min(1.f, orr[i])) * 32766 + rnd() * .5) }; fwrite(v, 2, 2, f); } fclose(f);
	printf("   SUMME %.1f LUFS, Spitze %.2f, Begrenzer max -%.1f dB, Stereo %.2f, %.1f s\n", lufs(ol, orr), pk, -20 * log10(1 - red), cor / sqrt(el * er), S.N / SR); }
