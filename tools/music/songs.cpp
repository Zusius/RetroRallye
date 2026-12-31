// Die Musik von Group P: zwölf Stücke in vier Playlists, komplett berechnet, ohne fremde Aufnahmen.
// Bauen und umwandeln: siehe build.py. Aufruf: songs <Nummer 0..11> <Ausgabeordner>
#include "synth.h"
typedef vector<string> VS;
typedef vector<Chord> VC;
static VS words(const string &s) { stringstream x(s); VS o; string w; while (x >> w) o.push_back(w); return o; }

struct Part { string chords, mel; };
enum Style { EURO, HARD, PIXEL, CHIP, SYNTH, CRUISE };
struct Def { const char *file; Style style; double bpm; int key; Part A, V, R; string form, bass, stab, arp; int color; }; // key = Grundton der Dur-Tonleiter, form: I A V R B, ^ = ein Ganzton höher

static const Def SONGS[] = {
// ---- EUROBEAT ----
{ "eurobeat_sutututu", EURO, 156, 5,
	{ "Bb C Am Dm Bb C A Dm", "f5:3 f5:3 d5:2 f5:3 g5:3 a5:2 | g5:3 g5:3 e5:2 g5:3 a5:3 bb5:2 | a5:3 c6:3 a5:2 e5:2 g5:2 a5:2 c6:2 | d6:6 c6:2 a5:4 a5:1 g5:1 f5:1 e5:1 | f5:3 f5:3 d5:2 f5:3 g5:3 a5:2 | g5:3 g5:3 e5:2 g5:3 a5:3 bb5:2 | a5:3 c#6:3 e6:2 d6:2 c#6:2 a5:2 g5:2 | d6:8 -:2 d5:1 e5:1 f5:1 g5:1 a5:1 c6:1" },
	{ "Dm Bb F C Dm Bb Gm A", "d5:2 d5:2 e5:2 f5:4 e5:2 d5:4 | f5:4 d5:2 bb4:6 d5:4 | c5:2 c5:2 d5:2 f5:4 g5:2 a5:4 | g5:6 e5:2 c5:8 | d5:2 d5:2 e5:2 f5:4 g5:2 a5:4 | bb5:4 a5:2 f5:6 d5:4 | g5:4 a5:2 bb5:6 g5:4 | a5:6 g5:2 e5:4 c#5:4" },
	{ "Gm C F Bb Gm A Dm Dm", "d6:6 c6:2 bb5:4 a5:2 bb5:2 | c6:6 bb5:2 g5:4 e5:2 g5:2 | a5:6 g5:2 f5:4 g5:2 a5:2 | bb5:6 a5:2 f5:4 d5:4 | g5:4 a5:2 bb5:6 d6:4 | c#6:6 d6:2 e6:6 c#6:2 | d6:12 a5:2 c6:2 | d6:8 -:8" },
	"IAVRAVRBR^A^", "L.HL", "..X...X...X...X.", "0123210321320123", 0 },
{ "eurobeat_herz_aus_boost", EURO, 158, 0,
	{ "F G Em Am F G Am Am", "c6:2 a5:2 -:1 a5:1 c6:2 a5:2 f5:2 a5:2 c6:2 | d6:2 b5:2 -:1 b5:1 d6:2 b5:2 g5:2 b5:2 d6:2 | e6:3 d6:3 b5:2 g5:4 b5:4 | c6:3 b5:3 a5:6 e5:2 g5:2 | c6:2 a5:2 -:1 a5:1 c6:2 a5:2 f5:2 a5:2 c6:2 | d6:2 b5:2 -:1 b5:1 d6:2 e6:2 d6:2 b5:2 d6:2 | e6:3 c6:3 a5:4 b5:2 c6:2 d6:2 | e6:8 a5:1 b5:1 c6:1 d6:1 e6:1 g6:1 a6:2" },
	{ "Am F C G Am F Dm E", "a4:3 c5:3 e5:4 d5:2 c5:4 | c5:6 a4:2 f4:4 a4:4 | g4:3 c5:3 e5:4 d5:2 e5:4 | d5:10 b4:2 d5:4 | e5:3 e5:3 c5:4 d5:2 e5:4 | f5:6 e5:2 c5:8 | d5:4 f5:4 a5:6 g5:2 | g#5:6 e5:2 b5:8" },
	{ "F G C Am F G E Am", "a5:4 c6:4 f6:6 e6:2 | d6:6 b5:2 g5:4 b5:4 | e6:6 d6:2 c6:4 g5:4 | a5:4 b5:2 c6:2 e6:8 | f6:4 e6:2 c6:6 a5:4 | d6:4 e6:2 d6:6 b5:4 | g#5:4 b5:4 e6:6 d6:2 | c6:6 b5:2 a5:8" },
	"IAVRAVRBR^A^", "..LH", "X..X..X...X..X..", "0321032103210321", 1 },
{ "eurobeat_funkenflug", EURO, 154, 2,
	{ "Bm A G F# Bm A G F#", "b5:1 b5:1 f#5:2 b5:2 d6:2 c#6:2 b5:2 c#6:2 d6:2 | c#6:1 c#6:1 a5:2 c#6:2 e6:2 d6:2 c#6:2 b5:2 a5:2 | b5:1 b5:1 g5:2 b5:2 d6:2 g6:4 f#6:2 d6:2 | c#6:4 a#5:4 f#5:4 a#5:2 c#6:2 | d6:1 d6:1 b5:2 d6:2 f#6:2 e6:2 d6:2 c#6:2 b5:2 | e6:1 e6:1 c#6:2 e6:2 a6:2 g6:2 e6:2 c#6:2 e6:2 | d6:3 b5:3 g5:2 b5:2 d6:2 g6:4 | f#6:6 e6:2 c#6:4 a#5:4" },
	{ "Bm G D A Bm G Em F#", "f#5:4 e5:2 d5:2 b4:4 d5:4 | d5:6 b4:2 g4:4 b4:4 | a4:2 d5:4 f#5:4 e5:2 d5:4 | e5:8 c#5:4 a4:4 | f#5:4 g5:2 f#5:2 d5:4 f#5:4 | g5:6 a5:2 b5:8 | g5:4 b5:4 e6:6 d6:2 | c#6:8 a#5:4 f#5:4" },
	{ "G A F#m Bm G A Bm Bm", "d6:6 b5:2 g5:4 b5:4 | c#6:6 a5:2 e6:4 c#6:4 | a5:4 c#6:4 f#6:6 e6:2 | d6:10 c#6:2 b5:4 | b5:4 d6:4 g6:6 f#6:2 | e6:6 d6:2 c#6:4 e6:4 | f#6:6 e6:2 d6:4 b5:4 | f#5:4 b5:4 d6:8" },
	"IARVARBVR^A^", "LLHL", "X.X...X.X...X.X.", "0213021302130213", 2 },
// ---- VOLLGAS ----
{ "vollgas_handbremse", HARD, 160, 7,
	{ "Em C D B Em C Am B", "e5:1 g5:1 b5:1 e6:1 b5:1 g5:1 e5:1 g5:1 b5:2 a5:2 g5:2 f#5:2 | e5:1 g5:1 c6:1 e6:1 c6:1 g5:1 e5:1 g5:1 c6:2 b5:2 a5:2 g5:2 | f#5:1 a5:1 d6:1 f#6:1 d6:1 a5:1 f#5:1 a5:1 d6:2 c6:2 b5:2 a5:2 | b5:1 d#6:1 f#6:1 d#6:1 b5:1 a5:1 f#5:1 d#5:1 b5:6 -:2 | e5:1 g5:1 b5:1 e6:1 b5:1 g5:1 e5:1 g5:1 b5:2 a5:2 g5:2 f#5:2 | e5:1 g5:1 c6:1 e6:1 c6:1 g5:1 e5:1 g5:1 c6:2 b5:2 a5:2 g5:2 | a5:1 c6:1 e6:1 a6:1 e6:1 c6:1 a5:1 c6:1 e6:2 d6:2 c6:2 a5:2 | b5:1 d#6:1 f#6:1 b6:1 f#6:1 d#6:1 b5:1 a5:1 f#5:2 a5:2 b5:2 d#6:2" },
	{ "Em Em C D Em Em Am B", "e5:3 e5:3 g5:2 f#5:2 e5:2 b4:4 | e5:3 e5:3 g5:2 a5:2 g5:2 e5:4 | g5:3 g5:3 a5:2 g5:2 e5:2 c5:4 | f#5:3 f#5:3 g5:2 a5:4 d5:4 | e5:3 e5:3 g5:2 f#5:2 e5:2 b4:4 | g5:3 g5:3 b5:2 a5:2 g5:2 e5:4 | a5:3 a5:3 b5:2 c6:4 a5:4 | b5:6 a5:2 f#5:4 d#5:4" },
	{ "Em C D B Em Am B Em", "e6:3 d6:3 b5:4 g5:2 a5:2 b5:2 | c6:3 b5:3 g5:6 e5:2 g5:2 | a5:3 a5:3 d6:4 a5:2 f#5:2 d5:2 | d#5:3 f#5:3 b5:6 a5:2 b5:2 | e6:3 d6:3 b5:4 d6:2 e6:2 g6:2 | e6:3 c6:3 a5:6 c6:2 e6:2 | d#6:3 f#6:3 d#6:4 b5:2 a5:2 f#5:2 | e6:10 -:6" },
	"IAVRAVRBR^A^", "L.HL", "X.XXX.XXX.XXX.XX", "0121", 0 },
{ "vollgas_voller_einschlag", HARD, 164, 0,
	{ "Am Am F G Am Am F E", "a5:1 a5:1 e6:2 a5:1 a5:1 d6:2 a5:1 a5:1 c6:2 b5:2 c6:2 | a5:1 a5:1 e6:2 a5:1 a5:1 f6:2 e6:2 d6:2 c6:2 b5:2 | a5:1 a5:1 c6:2 a5:1 a5:1 f6:2 e6:2 c6:2 a5:2 c6:2 | b5:1 b5:1 d6:2 b5:1 b5:1 g6:2 f6:2 d6:2 b5:2 d6:2 | a5:1 a5:1 e6:2 a5:1 a5:1 d6:2 a5:1 a5:1 c6:2 b5:2 c6:2 | a5:1 a5:1 e6:2 a5:1 a5:1 a6:2 g6:2 e6:2 d6:2 c6:2 | f6:3 e6:3 c6:2 a5:4 c6:4 | e6:3 d6:3 b5:2 g#5:4 b5:4" },
	{ "Am G F E Am G F E", "c5:2 c5:2 b4:2 a4:4 b4:2 c5:4 | d5:2 d5:2 c5:2 b4:4 g4:2 b4:4 | c5:2 c5:2 b4:2 a4:4 f4:2 a4:4 | b4:4 g#4:4 e5:8 | e5:2 e5:2 d5:2 c5:4 d5:2 e5:4 | g5:2 g5:2 f5:2 d5:4 b4:2 d5:4 | f5:2 f5:2 e5:2 c5:4 a4:2 c5:4 | e5:4 g#5:4 b5:8" },
	{ "F G Am C F G E Am", "c6:4 a5:2 c6:2 f6:8 | d6:4 b5:2 d6:2 g6:6 f6:2 | e6:6 d6:2 c6:4 a5:4 | e6:4 g6:4 e6:4 c6:4 | f6:4 e6:2 f6:2 a6:4 f6:4 | g6:4 f6:2 d6:6 b5:4 | e6:6 d6:2 b5:4 g#5:4 | a5:12 -:4" },
	"IAVRAVRBRA^R^", "LLHL", "XXX.XXX.XXX.XXXX", "0212", 2 },
{ "vollgas_schottergewitter", HARD, 152, 5,
	{ "Dm Dm Bb A Dm C Bb A", "d6:2 -:1 d6:1 c6:2 a5:2 d6:2 -:1 d6:1 f6:2 e6:2 | d6:2 -:1 d6:1 c6:2 a5:2 g5:2 a5:2 c6:2 a5:2 | bb5:2 -:1 bb5:1 d6:2 f6:2 e6:2 d6:2 c6:2 bb5:2 | a5:4 c#6:4 e6:6 c#6:2 | d6:2 -:1 d6:1 c6:2 a5:2 d6:2 -:1 d6:1 f6:2 e6:2 | e6:2 -:1 e6:1 d6:2 c6:2 g5:2 c6:2 d6:2 e6:2 | f6:3 d6:3 bb5:2 d6:4 f6:4 | e6:6 d6:2 c#6:8" },
	{ "Dm Dm Gm Gm Dm Dm A A", "d5:4 -:2 d5:2 f5:2 e5:2 d5:4 | a4:4 -:2 a4:2 c5:2 d5:2 a4:4 | g5:4 -:2 g5:2 bb5:2 a5:2 g5:4 | d5:4 -:2 d5:2 g5:2 a5:2 bb5:4 | a5:4 -:2 a5:2 g5:2 f5:2 d5:4 | f5:4 -:2 f5:2 g5:2 a5:2 d5:4 | e5:4 -:2 e5:2 g5:2 f5:2 e5:4 | c#5:4 e5:4 a5:8" },
	{ "Bb C Dm Dm Bb C A Dm", "d6:4 f6:4 d6:4 bb5:4 | e6:4 g6:4 e6:4 c6:4 | f6:6 e6:2 d6:4 a5:4 | d6:2 e6:2 f6:4 a6:8 | f6:4 d6:4 bb5:6 d6:2 | e6:4 c6:4 g5:6 c6:2 | c#6:4 e6:4 a6:4 g6:2 e6:2 | d6:12 -:4" },
	"IAVRABVR^A^", "L.HL", "X..XX..XX..XX.XX", "0123", 1 },
// ---- PIXEL ----
{ "pixel_spielhalle", CHIP, 128, 0,
	{ "Am F C G Am F Dm E", "a4:2 c5:2 e5:4 d5:2 c5:2 d5:2 e5:2 | f5:4 e5:2 c5:2 a4:4 c5:4 | g5:4 e5:2 g5:2 c6:4 b5:2 g5:2 | d5:4 b4:2 d5:2 g5:6 -:2 | a5:4 g5:2 e5:2 c5:4 d5:2 e5:2 | f5:2 e5:2 f5:2 a5:2 c6:6 a5:2 | d6:4 c6:2 a5:2 f5:4 a5:4 | g#5:4 b5:4 e5:6 -:2" },
	{ "Dm G C Am Dm G E E", "d5:2 f5:2 a5:2 f5:2 d5:4 f5:4 | g5:2 b5:2 d6:2 b5:2 g5:4 b5:4 | c6:4 g5:4 e5:4 g5:4 | a5:2 g5:2 e5:2 c5:2 a4:8 | f5:2 a5:2 d6:2 a5:2 f5:4 a5:4 | b5:2 d6:2 g6:2 d6:2 b5:4 d6:4 | e6:4 b5:4 g#5:4 b5:4 | e5:2 g#5:2 b5:2 d6:2 e6:6 -:2" },
	{ "F G Em Am F G A A", "c6:3 a5:3 f5:2 a5:4 c6:4 | d6:3 b5:3 g5:2 b5:4 d6:4 | e6:6 d6:2 b5:4 g5:4 | a5:2 b5:2 c6:2 b5:2 a5:6 -:2 | c6:3 a5:3 f5:2 a5:4 c6:4 | d6:3 b5:3 g5:2 d6:4 b5:4 | e6:4 c#6:4 a5:4 c#6:4 | e6:4 c#6:2 e6:2 a6:6 -:2" },
	"AVRABRA", "L..L..H.L.5.H.5.", "", "012", 0 },
{ "pixel_bonusrunde", CHIP, 150, 0,
	{ "C Am F G C Am F G", "e5:2 g5:2 c6:2 g5:2 e6:4 c6:2 g5:2 | a5:2 c6:2 e6:2 c6:2 a5:4 c6:4 | f5:2 a5:2 c6:2 a5:2 f6:4 e6:2 c6:2 | d6:4 b5:2 d6:2 g5:8 | e5:2 g5:2 c6:2 g5:2 e6:4 c6:2 g5:2 | a5:2 c6:2 e6:2 c6:2 a6:4 g6:2 e6:2 | f6:2 e6:2 d6:2 c6:2 a5:4 c6:4 | b5:2 d6:2 g6:4 g5:6 -:2" },
	{ "Am Em F C Dm G C G", "a5:6 e5:2 c5:4 e5:4 | g5:6 e5:2 b4:4 e5:4 | f5:4 a5:4 c6:4 a5:4 | g5:8 e5:4 c5:4 | d5:2 e5:2 f5:4 a5:6 f5:2 | g5:2 a5:2 b5:4 d6:6 b5:2 | c6:4 e6:4 g6:4 e6:4 | d6:6 b5:2 g5:6 -:2" },
	{ "F G Em Am Dm G C C", "a5:3 c6:3 f6:2 e6:2 f6:2 c6:4 | b5:3 d6:3 g6:2 f6:2 g6:2 d6:4 | e6:3 b5:3 g5:2 b5:2 d6:2 e6:4 | c6:3 a5:3 e5:2 a5:2 b5:2 c6:4 | d6:3 a5:3 f5:2 a5:2 c6:2 d6:4 | d6:3 b5:3 g5:2 b5:2 d6:2 g6:4 | e6:3 c6:3 g5:2 c6:2 d6:2 e6:4 | c6:8 g5:4 -:4" },
	"AVRAVBRA^R^", "L.H.L.H.L.H.5.H.", "", "0123", 1 },
{ "pixel_neuer_rekord", PIXEL, 152, 7,
	{ "C D Bm Em C D G G", "g5:2 e5:2 g5:2 c6:4 b5:2 a5:2 g5:2 | a5:2 f#5:2 a5:2 d6:4 c6:2 b5:2 a5:2 | b5:2 f#5:2 b5:2 d6:4 b5:2 a5:2 f#5:2 | g5:2 e5:2 b5:2 g5:2 e6:4 d6:2 b5:2 | g5:2 e5:2 g5:2 c6:4 b5:2 a5:2 g5:2 | a5:2 f#5:2 a5:2 d6:4 e6:2 f#6:2 d6:2 | g6:6 d6:2 b5:4 d6:4 | b5:2 c6:2 d6:2 b5:2 g5:6 -:2" },
	{ "G D Em C G D C D", "b5:2 d6:2 b5:2 g5:4 a5:2 b5:4 | a5:6 f#5:2 d5:4 f#5:4 | g5:2 b5:2 g5:2 e5:4 f#5:2 g5:4 | e5:6 g5:2 c6:8 | b5:2 d6:2 b5:2 g5:4 b5:2 d6:4 | d6:6 c6:2 a5:4 f#5:4 | e5:4 g5:4 c6:4 e6:4 | d6:8 a5:4 d6:4" },
	{ "Em C G D Em C D G", "b5:6 e6:6 d6:2 b5:2 | c6:6 g5:6 c6:2 b5:2 | b5:6 d6:6 g6:4 | f#6:4 e6:2 d6:6 a5:4 | g6:6 e6:6 b5:4 | e6:6 c6:6 g5:4 | a5:3 b5:3 c6:2 d6:4 f#6:4 | g6:12 -:4" },
	"IAVRABVR^A^", "L.HL", "", "012", 0 },
// ---- NACHTFAHRT ----
{ "nachtfahrt_nebellicht", SYNTH, 100, 3,
	{ "Cm Ab Eb Bb Cm Ab Fm G", "g4:6 c5:2 eb5:8 | eb5:6 d5:2 c5:8 | bb4:6 eb5:2 g5:8 | f5:6 d5:2 bb4:8 | c5:4 d5:2 eb5:6 g5:4 | ab5:6 g5:2 eb5:8 | f5:4 ab5:4 c6:6 bb5:2 | b5:8 g5:4 d5:4" },
	{ "Ab Bb Gm Cm Ab Bb Cm Cm", "c5:8 eb5:8 | d5:6 f5:2 d5:8 | bb4:6 d5:2 g5:8 | eb5:12 d5:2 c5:2 | ab4:4 c5:4 eb5:8 | f5:6 eb5:2 d5:4 bb4:4 | c5:8 g5:8 | eb5:12 -:4" },
	{ "Ab Bb Cm Eb Ab Bb G Cm", "ab5:6 g5:2 eb5:4 c5:4 | bb5:6 ab5:2 f5:4 d5:4 | c6:6 bb5:2 g5:4 eb5:4 | bb5:8 g5:8 | c6:4 bb5:2 ab5:6 eb5:4 | d6:6 c6:2 bb5:4 f5:4 | b5:6 d6:2 g5:8 | c6:12 -:4" },
	"IAVRABR", "L.L.L.L.L.L.L.H.", "", "0213021432130214", 0 },
{ "nachtfahrt_letzte_tankstelle", CRUISE, 116, 2,
	{ "Bm G D A Bm G A A", "f#5:3 b5:3 a5:2 f#5:4 e5:2 d5:2 | d5:3 g5:3 f#5:2 d5:4 b4:4 | a4:2 d5:2 f#5:4 a5:4 f#5:2 d5:2 | e5:6 c#5:2 a4:4 c#5:2 e5:2 | f#5:3 b5:3 c#6:2 d6:4 c#6:2 b5:2 | b5:3 g5:3 d5:2 g5:4 a5:2 b5:2 | c#6:6 b5:2 a5:4 e5:4 | a5:4 c#6:4 e6:6 -:2" },
	{ "D A Em G D A G A", "f#5:6 a5:2 d5:8 | e5:6 c#5:2 a4:8 | g5:6 b5:2 e5:8 | d5:6 g5:2 b4:8 | f#5:4 a5:4 d6:8 | c#6:6 a5:2 e5:8 | b5:4 d6:4 g5:6 a5:2 | a5:8 c#6:8" },
	{ "G A Bm D G A Bm Bm", "d6:3 b5:3 g5:2 b5:4 d6:4 | c#6:3 a5:3 e5:2 a5:4 c#6:4 | d6:4 c#6:2 b5:2 f#5:4 b5:4 | a5:6 f#5:2 d5:6 -:2 | g5:4 b5:4 d6:6 b5:2 | e6:6 c#6:2 a5:4 c#6:4 | d6:4 f#6:4 e6:2 d6:2 c#6:2 d6:2 | b5:12 -:4" },
	"IAVRABR", "L.LLL.LLL.LLL.LH", "", "0123213201232143", 0 },
{ "nachtfahrt_mitternachtspass", SYNTH, 108, 0,
	{ "Am Am F G Am Am F E", "e5:6 a5:2 c6:8 | c6:4 a5:4 e5:8 | a5:6 c6:2 f5:8 | g5:4 a5:2 b5:2 d6:8 | e6:6 d6:2 c6:4 a5:4 | c6:4 b5:2 a5:2 e5:8 | f5:4 a5:4 c6:6 a5:2 | b5:8 g#5:4 e5:4" },
	{ "F C G Am F C Dm E", "a4:6 c5:2 f5:8 | e5:6 d5:2 c5:8 | d5:6 g5:2 b4:8 | c5:6 b4:2 a4:8 | c5:4 f5:4 a5:8 | g5:6 e5:2 c5:8 | d5:4 f5:4 a5:8 | g#5:8 b5:8" },
	{ "F G Am C F G Am Am", "c6:4 a5:4 f6:8 | d6:4 b5:4 g6:8 | e6:6 d6:2 c6:4 e6:4 | g6:6 e6:2 c6:8 | f6:6 e6:2 c6:4 a5:4 | d6:6 c6:2 b5:4 g5:4 | a5:4 c6:4 e6:8 | a6:12 -:4" },
	"IAVRABR", "L.LLL.LLL.LLL.LL", "", "0321432103214321", 1 },
};

static const int SC[] = { 0, 2, 4, 5, 7, 9, 11 };
static VC W; static vector<int> TR; // Akkord und Transponierung je Takt des ganzen Stücks
static int KEY; static bool CHECK;
struct Sec { char t; int bar, n, pass, tr; const Part *p; };

// Melodie ab Takt bar0; lange Töne neben dem Akkord werden gemeldet
static void lead(Song &S, int b, const Sec &s, const string &mel, const Patch &P, double vel = 1, int oct = 0, double pan = 0) {
	for (auto &n : parse(mel, s.bar * 16)) { int m = n.m + s.tr; const Chord &c = W[n.bar]; if (CHECK && !in(c, m)) { bool rub = false; for (int q : c.t) { int z = (m - q + 120) % 12; if (z == 1 || z == 11) rub = true; } if (n.len >= 4 || (n.len >= 3 && rub)) printf("   ! Teil %c Takt %d: Ton %d, %g Schritte neben dem Akkord\n", s.t, n.bar - s.bar + 1, n.m, n.len); }
		voice(S, b, S.at(n.at), n.len * S.s16 * .92, m + oct, P, vel * (fmod(n.at, 4) == 0 ? 1 : .93), pan); } }
static void harmony(Song &S, int b, const Sec &s, const string &mel, const Patch &P, double vel, double pan = 0) { vector<int> sc; for (int q : SC) sc.push_back((q + KEY + s.tr) % 12);
	for (auto &n : parse(mel, s.bar * 16)) voice(S, b, S.at(n.at), n.len * S.s16 * .92, third(W[n.bar], sc, n.m + s.tr, n.len), P, vel, pan); }
static void bass(Song &S, int b, int from, int to, int lo, const Patch &P, const string &pat, double v = 1) { int n = pat.size(); for (int bar = from; bar < to; bar++) { int r = bassn(W[bar], lo); for (int s = 0; s < 16; s++) { char c = pat[s % n]; if (c == '.') continue; int l = 1; while (l < 2 && pat[(s + l) % n] == '.') l++; voice(S, b, S.at(bar * 16 + s), S.s16 * (l - .2), r + (c == 'H' ? 12 : c == '5' ? 7 : 0), P, v * (c == 'H' ? 1 : .9)); } } }
static bool same(const Chord &a, const Chord &b) { return a.t == b.t; }
static void pads(Song &S, int b, int from, int to, int lo, const Patch &P, double v = 1) { for (int bar = from; bar < to; bar++) { if (bar > from && same(W[bar], W[bar - 1])) continue; int l = 1; while (bar + l < to && same(W[bar + l], W[bar])) l++; for (int m : voicing(W[bar], lo)) voice(S, b, S.at(bar * 16), l * 16 * S.s16 * .98, m, P, v * .6); } }
static void stabs(Song &S, int b, int from, int to, int lo, const Patch &P, const string &pat, double len, double v = 1) { for (int bar = from; bar < to; bar++) for (int s = 0; s < 16; s++) if (pat[s % pat.size()] == 'X') for (int m : voicing(W[bar], lo)) voice(S, b, S.at(bar * 16 + s), len * S.s16, m, P, v * .7); }
static void arp(Song &S, int b, int from, int to, int lo, const Patch &P, const string &pat, double v = 1, double step = 1) { int n = pat.size(); for (int bar = from; bar < to; bar++) { auto c = voicing(W[bar], lo); int k = 0; for (double s = 0; s < 15.99; s += step, k++) { int i = pat[k % n] - '0'; voice(S, b, S.at(bar * 16 + s), step * S.s16 * .8, c[i % c.size()] + 12 * (i / c.size()), P, v, k % 2 ? .3 : -.3); } } }
// Verzerrte Gitarre: Grundton, Quinte, Oktave durch Übersteuerung und Lautsprecher-Filter
static void guitar(Song &S, int b, double t, double dur, int m, double v, bool mute, double rel = .02) { static map<int, pair<Buf, Buf>> memo; int key = m * 4 + mute * 2 + (rel > .1) + int(dur * 1000) * 1000; auto &z = memo[key];
	if (z.first.empty()) { Song T(S.bpm, 1); T.N = size_t((dur + rel * 6 + .3) * SR); int x = T.add("g", 1); Patch p; p.n = 2; p.det = 7; p.width = 1; p.a = .002; p.d = mute ? .05 : 1.6; p.s = mute ? 0 : .7; p.r = .03; p.cut = mute ? 1800 : 6000; for (int q : { 0, 7, 12 }) voice(T, x, 0, dur + (rel > .1 ? rel * 5 : 0), m + q, p, 1);
		Svf a[2], c[2], h[2]; for (int k = 0; k < 2; k++) { a[k].set(4200, .35); c[k].set(5200, .2); h[k].set(110, .3); } z.first.resize(T.N); z.second.resize(T.N);
		for (size_t i = 0; i < T.N; i++) { double l = tanh(T.bus[x].L[i] * 14 + .15) - .149, r = tanh(T.bus[x].R[i] * 14 + .15) - .149, e = i > dur * SR ? exp(-(i / SR - dur) / rel) : 1; l = c[0].lp(a[0].lp(l)); r = c[1].lp(a[1].lp(r)); h[0].lp(l); h[1].lp(r); z.first[i] = h[0].hp * e * .22; z.second[i] = h[1].hp * e * .22; } }
	size_t i0 = t * SR; for (size_t i = 0; i < z.first.size(); i++) put(S, b, i0 + i, z.first[i] * v, z.second[i] * v); }

static Patch bassP() { Patch p; p.n = 2; p.det = 5; p.cut = 520; p.env = 2.6; p.fd = .07; p.res = .3; p.a = .002; p.d = .16; p.s = .55; p.r = .015; p.drive = 1.2; return p; }
static Patch leadP(int c = 0) { Patch p; p.n = 7; p.det = c == 1 ? 11 : 16; p.width = .8; p.oct = c == 2 ? .2 : .45; p.cut = 11500; p.env = .6; p.fd = .12; p.a = .003; p.d = .25; p.s = .75; p.r = .05; p.vib = 14; p.vdel = .16; p.slide = -.7; p.slt = .012; if (c == 1) { p.wave = PULSE; p.pw = .35; p.n = 5; p.cut = 9000; } if (c == 2) { p.env = 1.4; p.cut = 6500; p.res = .2; p.fd = .09; } return p; }
static Patch singP(int c = 0) { Patch p; p.wave = c == 2 ? SAW : PULSE; p.pw = .42; p.pwm = .12; p.n = 3; p.det = 9; p.width = .4; p.cut = 6500; p.env = .7; p.fd = .2; p.res = .15; p.a = .008; p.d = .3; p.s = .85; p.r = .08; p.vib = 24; p.vdel = .15; p.slide = -1.2; p.slt = .02; return p; }
static Patch brassP() { Patch p; p.n = 5; p.det = 11; p.width = .9; p.cut = 1300; p.env = 2.3; p.fd = .11; p.res = .1; p.a = .004; p.d = .18; p.s = .5; p.r = .05; return p; }
static Patch padP(double cut = 1700) { Patch p; p.n = 5; p.det = 14; p.width = 1; p.cut = cut; p.a = .12; p.d = 1; p.s = .85; p.r = .25; return p; }
static Patch chip(double pw, double vib = 10) { Patch p; p.wave = PULSE; p.pw = pw; p.a = .001; p.d = .22; p.s = .6; p.r = .015; p.vib = vib; p.vrate = 6; p.vdel = .16; return p; }
static Patch pluck() { Patch p; p.wave = PULSE; p.pw = .3; p.n = 2; p.det = 6; p.width = .6; p.cut = 1500; p.env = 2.2; p.fd = .06; p.res = .25; p.a = .001; p.d = .1; p.s = .15; p.r = .04; return p; }
static Patch bell() { Patch p; p.wave = TRI; p.n = 2; p.det = 4; p.width = .5; p.oct = .35; p.a = .002; p.d = .35; p.s = .2; p.r = .2; return p; }
static Patch tri() { Patch t; t.wave = TRI; t.steps = 15; t.a = .001; t.s = .95; t.r = .006; return t; }

// Eurobeat-Schlagzeug: level 0 = nur Kick und Hi-Hat, 1 = dazu Klatschen, 2 = alles; fill = Wirbel im letzten Takt
static void eurodrums(Song &S, int k, int d, int from, int to, int level, bool fill) {
	for (int bar = from; bar < to; bar++) for (int s = 0; s < 16; s++) { double t = S.at(bar * 16 + s); bool last = bar == to - 1 && fill;
		if (s % 4 == 0 && !(last && s >= 12)) kick(S, k, t);
		if (level && s % 8 == 4 && !(last && s >= 8)) { clap(S, d, t, level > 1 ? .8 : .55); if (level > 1) snare(S, d, t, .55); }
		if (s % 4 == 2) hat(S, d, t, level ? .8 : .6, .07, .1); else if (level > 1) hat(S, d, t, s % 2 ? .28 : .4, .018, s % 4 == 1 ? -.35 : .35);
		if (level > 1 && !last && bar % 2 == 1 && s == 15) snare(S, d, t, .3);
		if (level > 1 && !last && bar % 4 == 3 && s >= 13) snare(S, d, t, .25 + .08 * (s - 13), .06, 230);
		if (last && s >= 8) { snare(S, d, t, .35 + .05 * (s - 8), .08, 200 + 6 * (s - 8)); if (s >= 12) tom(S, d, t, 210 - 32 * (s - 12), .7, (s - 13.5) * .3); } } }
// Aufbau vor dem letzten Refrain: Wirbel wird dichter und lauter
static void buildup(Song &S, int k, int d, int bar) { for (int q = 0; q < 4; q++) for (int s = 0; s < 16; s++) { double x = (q * 16 + s) / 64.0, t = S.at((bar + q) * 16 + s); int every = q < 2 ? 4 : q == 2 ? 2 : 1; if (s % every == 0) snare(S, d, t, .2 + .6 * x, .07, 185 + 60 * x); if (q < 3 && s % 4 == 0) kick(S, k, t, .8); } riser(S, d, S.at(bar * 16), S.at(64), 1); }

static vector<Sec> plan(const Def &D, Song *&S) { vector<Sec> o; int bar = 0; map<char, int> cnt; for (size_t i = 0; i < D.form.size(); i++) { char c = D.form[i]; if (c == '^') continue; int tr = i + 1 < D.form.size() && D.form[i + 1] == '^' ? 2 : 0; const Part *p = c == 'V' ? &D.V : c == 'R' ? &D.R : &D.A; int n = c == 'I' && D.style >= CHIP ? 4 : 8; o.push_back({ c, bar, n, cnt[c]++, tr, p });
		VS w = words(p->chords); if (w.size() != 8) { fprintf(stderr, "%s: %zu Akkorde\n", D.file, w.size()); exit(1); } for (int b = 0; b < n; b++) { Chord q = chord(w[b]); q.root = (q.root + tr) % 12; for (int &x : q.t) x = (x + tr) % 12; W.push_back(q); TR.push_back(tr); } bar += n; }
	S = new Song(D.bpm, bar); Chord last = chord(words(D.style == CHIP && D.key == 0 && D.color == 1 ? "C" : D.R.chords).back()); if (D.color == 0 && D.style == CHIP) last = chord("Am"); int tr = o.back().tr; last.root = (last.root + tr) % 12; for (int &x : last.t) x = (x + tr) % 12; W.push_back(last); return o; }

static void euro(const Def &D, const string &out) { Song *P; auto sec = plan(D, P); Song &S = *P; bool hard = D.style == HARD, pix = D.style == PIXEL; int C = D.color;
	int k = S.add("Kick", -18, 0), d = S.add("Drums", pix ? -20 : -18.4, .09), b = S.add("Bass", hard ? -19 : -18.5, 0, 0, .5, 45), l = S.add("Lead", -16.5, pix ? .1 : .19, .2, .1, 280), h = S.add("Zweite", pix ? -21.5 : -21, .2, .12, .1, 280), g = S.add("Gesang", hard ? -16.8 : -16, .22, .22, .1, 260), p = S.add("Flaeche", hard ? -25.5 : -24, .3, 0, .6, 260), a = S.add("Arpeggio", pix ? -24 : -25, .18, .22, .3, 450);
	int x = pix ? -1 : S.add(hard ? "Gitarre" : "Blaeser", hard ? -18.5 : -20.5, hard ? .1 : .18, 0, .27, hard ? 100 : 220);
	Patch bp = bassP(); if (pix) { bp = tri(); bp.drive = 1.5; bp.s = .8; } Patch ar = pluck(); if (pix) { ar = chip(.125, 0); ar.s = .4; ar.d = .06; } int blo = pix ? 36 : 28;
	Patch L = pix ? chip(.25) : leadP(C), H = pix ? chip(.5) : leadP(C), G = pix ? chip(.25, 18) : singP(C), G2 = pix ? chip(.5, 14) : singP(C);
	auto riff = [&](int bar, int kind, double v) { int r = bassn(W[bar], 40); if (kind == 0) { static const int st[] = { 0, 3, 6, 8, 11, 14 }, ln[] = { 3, 3, 2, 3, 3, 2 }; for (int q = 0; q < 6; q++) guitar(S, x, S.at(bar * 16 + st[q]), S.at(ln[q]) * .93, r, v * (q % 3 ? .85 : 1), false); }
		else if (kind == 1) { for (int s = 0; s < 16; s++) if (D.stab[s] == 'X') guitar(S, x, S.at(bar * 16 + s), S.s16 * .75, r, v * (s % 4 ? .7 : .9), true); } else guitar(S, x, S.at(bar * 16), S.at(15), r, v, false); };
	for (auto &s : sec) { int e = s.bar + s.n; double t0 = S.at(s.bar * 16); bool nextB = &s != &sec.back() && (&s + 1)->t == 'B';
		if (s.t != 'I') crash(S, d, t0, s.t == 'V' ? .6 : 1); else crash(S, d, t0, .7);
		if (s.t == 'I') { eurodrums(S, k, d, s.bar, s.bar + 4, 0, false); eurodrums(S, k, d, s.bar + 4, e, 1, true); bass(S, b, s.bar + 4, e, blo, bp, D.bass); riser(S, d, S.at((e - 2) * 16), S.at(32));
			if (hard) for (int q = s.bar; q < e; q++) riff(q, q < s.bar + 4 ? 1 : 0, 1); else if (pix) arp(S, a, s.bar, e, 72, ar, D.arp, 1, .5); else { stabs(S, x, s.bar, e, 58, brassP(), "X..X..X...X.X...", 1.3); arp(S, a, s.bar + 4, e, 65, ar, D.arp); } }
		if (s.t == 'A') { eurodrums(S, k, d, s.bar, e, 2, !nextB); bass(S, b, s.bar, e, blo, bp, D.bass); lead(S, l, s, s.p->mel, L); if (hard) { lead(S, h, s, s.p->mel, chip(.25, 0), .7, 0, .3); if (s.pass) harmony(S, h, s, s.p->mel, L, .8, -.3); } else harmony(S, h, s, s.p->mel, H, 1, .2);
			if (hard) for (int q = s.bar; q < e; q++) riff(q, 1, 1); else if (pix) { arp(S, a, s.bar, e, 72, ar, D.arp, .9, .5); pads(S, p, s.bar, e, 55, padP()); } else { stabs(S, x, s.bar, e, 55, brassP(), D.stab, .9, .8); if (s.pass) arp(S, a, s.bar, e, 65, ar, D.arp); } }
		if (s.t == 'V') { eurodrums(S, k, d, s.bar, e, 1, true); bass(S, b, s.bar, e, blo, bp, D.bass, .9); lead(S, g, s, s.p->mel, G, .75); if (s.pass) harmony(S, h, s, s.p->mel, G2, .7, .25); riser(S, d, S.at((e - 1) * 16), S.at(16), .8);
			if (hard) for (int q = s.bar; q < e; q++) riff(q, q < e - 1 ? 1 : 0, .75); else arp(S, a, s.bar + (s.pass ? 0 : 4), e, pix ? 67 : 65, ar, pix ? "0123432101234321" : D.arp, .9); if (s.pass || pix) pads(S, p, s.bar, e, 55, padP(1300), .8); }
		if (s.t == 'R') { eurodrums(S, k, d, s.bar, e, 2, !nextB); bass(S, b, s.bar, e, blo, bp, D.bass); lead(S, g, s, s.p->mel, G); if (hard) lead(S, l, s, s.p->mel, L, .8); if (pix) lead(S, h, s, s.p->mel, G2, .9, -12, -.25); else harmony(S, h, s, s.p->mel, hard ? L : G2, .9, -.2); pads(S, p, s.bar, e, 55, padP()); arp(S, a, s.bar, e, pix ? 67 : 65, ar, pix ? "0123432101234321" : D.arp);
			if (hard) for (int q = s.bar; q < e; q++) riff(q, 0, 1); else if (!pix && s.pass) stabs(S, x, s.bar, e, 55, brassP(), D.stab, .8, .5); }
		if (s.t == 'B') { pads(S, p, s.bar, e, 53, padP(1500), 1.7); Sec q = s; lead(S, a, q, s.p->mel, bell(), 1.7, hard ? 0 : -12); buildup(S, k, d, s.bar + 4); for (int z = s.bar; z < e; z++) { voice(S, b, S.at(z * 16), S.at(15), bassn(W[z], blo), pix ? tri() : padP(500), .7); if (hard) { riff(z, 2, .8); if (z < s.bar + 4) { kick(S, k, S.at(z * 16)); snare(S, d, S.at(z * 16 + 8), .9, .14, 180); } } } } }
	int end = S.bars; double t = S.at(end * 16); kick(S, k, t); crash(S, d, t, .9, .7); voice(S, b, t, .5, bassn(W[end], blo), bp, 1); if (hard) guitar(S, x, t, .5, bassn(W[end], 40), 1.1, false, .3); Patch q = pix ? chip(.25) : brassP(); q.d = .6; q.s = .3; q.r = .3; for (int m : voicing(W[end], 57)) voice(S, pix ? l : x, t, .5, m, q, hard ? .3 : .6); mix(S, out, pix ? .7 : .82); }

static void chiptune(const Def &D, const string &out) { Song *P; auto sec = plan(D, P); Song &S = *P; int l = S.add("Puls 1", -16.5, 0, .05), h = S.add("Puls 2", -20.5), b = S.add("Dreieck", -18), n = S.add("Rauschen", -23), k = S.add("Kick", -21); Patch ar = chip(.125, 0); ar.s = .5; ar.d = .08; double duty = D.color ? .5 : .25;
	for (auto &s : sec) { int e = s.bar + s.n; bool busy = s.t == 'R' || (s.t == 'A' && s.pass), calm = s.t == 'B';
		lead(S, l, s, s.p->mel, chip(calm ? .125 : s.t == 'V' ? .5 - duty / 2 : duty, 14), calm ? .7 : 1, calm ? -12 : 0, -.12); if (busy) harmony(S, h, s, s.p->mel, chip(.5, 10), 1, .4); else arp(S, h, s.bar, e, 60, ar, D.arp, .9, .5);
		if (!calm) bass(S, b, s.bar, e, 36, tri(), D.bass); else for (int z = s.bar; z < e; z++) voice(S, b, S.at(z * 16), S.at(z < s.bar + 4 ? 14 : 7), bassn(W[z], 36), tri(), .9);
		for (int bar = s.bar; bar < e; bar++) for (int q = 0; q < 16; q++) { double x = S.at(bar * 16 + q); bool roll = bar == e - 1 && q >= 12;
			if (calm) { if (bar >= s.bar + 4 && (bar < e - 1 ? q % 4 == 0 : true)) chipnoise(S, n, x, 14000, .03, .25 + .5 * (bar - s.bar - 4 + q / 16.0) / 4); continue; }
			if (q == 0 || q == 8 || (q == 10 && bar % 2) || (busy && q % 4 == 0)) kick(S, k, x, .8, .06, 55);
			if (q % 8 == 4 || roll) chipnoise(S, n, x, 14000, .05, roll ? .6 + .1 * (q - 12) : .8); else if (q % 2 == 0) chipnoise(S, n, x, 44000, .012, .45); else if (busy) chipnoise(S, n, x, 44000, .008, .22); }
		chipnoise(S, n, S.at(s.bar * 16), 30000, .22, .6); }
	double t = S.at(S.bars * 16); auto c = voicing(W[S.bars], 64); voice(S, l, t, .5, c[1], chip(duty), 1); voice(S, h, t, .5, c[0], chip(.5), 1); voice(S, b, t, .5, bassn(W[S.bars], 36), tri(), 1); chipnoise(S, n, t, 30000, .25, .6); mix(S, out, .5); }

static void night(const Def &D, const string &out) { Song *P; auto sec = plan(D, P); Song &S = *P; bool cr = D.style == CRUISE;
	int k = S.add("Kick", cr ? -19 : -18.5), d = S.add("Snare", cr ? -21.5 : -19.5, cr ? .16 : .42), hh = S.add("HiHat", -26, .05), b = S.add("Bass", -18.5, 0, 0, cr ? .55 : .45, 40), p = S.add("Flaeche", -21.2, .3, 0, cr ? .55 : .35, 200), a = S.add("Arpeggio", -23.7, .2, .33, .2, 400), l = S.add("Lead", -17, cr ? .16 : .28, .35, .05, 220), h = S.add("Zweite", -22.5, .24, .2, .05, 240);
	Patch L; if (cr) L = chip(.25, 16); else { L.n = 3; L.det = 8; L.width = .35; L.cut = 3000; L.env = .8; L.fd = .3; L.res = .2; L.a = .015; L.d = .4; L.s = .85; L.r = .14; L.vib = 20; L.vdel = .28; L.vrate = 5; L.slide = -2; L.slt = .035; if (D.color) { L.wave = PULSE; L.pw = .4; L.pwm = .1; L.cut = 2600; } } Patch H = L; if (cr) H = chip(.5, 12);
	Patch bp = bassP(); bp.cut = cr ? 420 : 380; bp.env = cr ? 2.6 : 2; bp.fd = cr ? .07 : .1; bp.d = .3; Patch ar = pluck(); if (cr) { ar = chip(.125, 0); ar.s = .3; ar.d = .08; } Patch pp = padP(cr ? 1500 : 1300);
	for (auto &s : sec) { int e = s.bar + s.n; bool calm = s.t == 'B'; crash(S, hh, S.at(s.bar * 16), calm || s.t == 'I' ? .7 : .9); pads(S, p, s.bar, e, D.key == 0 ? 52 : 53, pp, s.t == 'R' ? 1.1 : 1);
		string bpat = s.t == 'V' && !cr ? "L.....L.L.....L." : D.bass; if (!calm) bass(S, b, s.bar, e, D.key == 0 ? 33 : 31, bp, bpat); else for (int z = s.bar; z < e; z++) voice(S, b, S.at(z * 16), S.at(15), bassn(W[z], 31), padP(500), .8);
		if (s.t != 'V' || s.pass) arp(S, a, s.bar, e, cr ? 66 : 60, ar, D.arp, .9); if (s.t != 'I') lead(S, l, s, s.p->mel, calm ? bell() : L, s.t == 'V' ? .85 : calm ? 1.2 : 1); if (s.t == 'R' || (s.t == 'A' && s.pass)) harmony(S, h, s, s.p->mel, H, .9, .25); if (s.t == 'R' && s.pass) lead(S, h, s, s.p->mel, H, .6, 12, -.25);
		if (calm) riser(S, hh, S.at((e - 4) * 16), S.at(64), .9);
		for (int bar = s.bar; bar < e; bar++) for (int q = 0; q < 16; q++) { double t = S.at(bar * 16 + q); int i = bar - s.bar; bool fill = bar == e - 1 && q >= 12;
			if (calm) { if (i >= 4 && q % 4 == 0) kick(S, k, t, .7, .15, 48); if (i >= 6 && (i == 7 || q % 2 == 0)) snare(S, d, t, .2 + .5 * (i - 6 + q / 16.0) / 2, .08, 190); continue; }
			if (cr) { if (q % 4 == 0 && (s.t != 'I' || i >= 2 || q == 0)) kick(S, k, t, 1, .15, 48); if (s.t != 'I' && q % 8 == 4) { clap(S, d, t, .7, .1); snare(S, d, t, .45, .1); } if (q % 4 == 2) hat(S, hh, t, .8, .05, .1); else if (s.t != 'I') hat(S, hh, t, .3, .015, q % 4 == 1 ? -.3 : .3); if (fill && q >= 13) snare(S, d, t, .4, .07); }
			else { if (q == 0 || q == 8 || (s.t != 'I' && q == 10 && bar % 2) || (s.t == 'R' && q == 6 && bar % 4 == 2)) kick(S, k, t, 1, .16, 48); if ((s.t != 'I' || i >= 2) && q % 8 == 4) { snare(S, d, t, 1, .13, 175); clap(S, d, t, .4); } if (q % 2 == 0) hat(S, hh, t, q % 4 ? .75 : .4, q % 8 == 6 ? .06 : .02, .15); else if (s.t != 'I') hat(S, hh, t, .25, .015, -.2); if (fill && s.t != 'V') tom(S, d, t, 190 - 30 * (q - 12), .55, (q - 13.5) * .35); } } }
	double t = S.at(S.bars * 16); int e = S.bars; kick(S, k, t); crash(S, hh, t, .8, .8); for (int m : voicing(W[e], 55)) voice(S, p, t, 1, m, pp, .7); voice(S, b, t, .9, bassn(W[e], 31), bp); voice(S, l, t, .9, voicing(W[e], 72)[0], L, .7); mix(S, out, cr ? .8 : .86, 3, .42); }

int main(int c, char **v) { const Def &D = SONGS[atoi(v[1])]; KEY = D.key; CHECK = true; rs = 12345 + atoi(v[1]) * 7919; string out = string(v[2]) + "/" + D.file + ".wav"; if (D.style == CHIP) chiptune(D, out); else if (D.style == SYNTH || D.style == CRUISE) night(D, out); else euro(D, out); }
