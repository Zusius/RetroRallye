extends RefCounted
## Karriere: Ruf, Geld, Gegner, eigenes Auto. Hält nur den Stand (statisch, übersteht den
## Wechsel der Etappe) und rechnet. Eine laufende Karriere-Rallye fährt über rally.gd, das dafür
## einen eigenen Plan und eine eigene Datei bekommt; Seiten in ui/career_pages.gd.
##
## Gespeichert in user://career.json. Das Startgeld ist beim Losfahren weg. Wer aufgibt, bekommt
## nichts, behält den Schaden und kann neu antreten. Abgerechnet wird sofort nach der letzten Etappe.

const Rally := preload("res://scripts/core/rally.gd")
const Kit := preload("res://scripts/car/car_kit.gd")
const Look := preload("res://scripts/car/car_look.gd")
const Newspaper := preload("res://scripts/ui/newspaper.gd")

const PATH := "user://career.json"
const RALLY_PATH := "user://career_rally.json"
const FORMAT := 2
const START_MONEY := 1500

## Ruf-Punkte, ab denen das nächste Level beginnt
const LEVELS := [0, 8, 20, 34, 50]
const REGIONS := ["HEIMAT", "KÜSTE", "GEBIRGE", "NORDEN", "WÜSTE"]
const BUILT_REGIONS := 5

## legs: [Etappe, Vorhersage, anderes Wetter, Wahrscheinlichkeit dafür]. Gewürfelt wird beim Losfahren.
## service = nach so vielen Etappen, pace = Faktor auf die Zeiten aller Gegner (unter 1 = schneller), final = erst nach FINAL_NEEDS Podestplätzen in der Region
const RALLIES := {
	"birkental": {"title": "BIRKENTAL", "km": 15, "fee": 400, "prize": 4500,
		"ground": "SCHOTTER, MATSCH, KEHREN", "text": "VON ALLEM ETWAS, AM ENDE BERGAUF",
		"legs": [["k_hirschwald", "sommer", "regen", 0.0], ["k_kaltenmoor", "regen", "sommer", 0.25], ["k_adlerstieg", "sommer", "regen", 0.5]], "service": [2]},
	"fuchswald": {"title": "FUCHSWALD", "km": 15, "fee": 350, "prize": 4200,
		"ground": "SCHOTTER, MATSCH, NEBEL", "text": "ENG IM WALD, VIELE SPRÜNGE",
		"legs": [["k_fuchsbau", "sommer", "regen", 0.25], ["k_dachsgraben", "nebel", "sommer", 0.25], ["k_eichenhain", "sommer", "regen", 0.0]], "service": [2]},
	"muehlbach": {"title": "MÜHLBACH", "km": 15, "fee": 350, "prize": 4000,
		"ground": "STRASSE, SCHOTTER, KEHREN", "text": "SCHNELL AM BACH ENTLANG, DANN BERGAB",
		"legs": [["k_muehlbach", "sommer", "regen", 0.25], ["k_wehrbruecke", "regen", "sommer", 0.25], ["k_steinmuehle", "sommer", "regen", 0.25]], "service": [2], "pace": 0.9},
	"hirschberg": {"title": "HIRSCHBERG", "km": 15, "fee": 500, "prize": 5200,
		"ground": "KEHREN, SCHOTTER, NEBEL", "text": "BERGAUF, BERGAB, KAUM AUSLAUF",
		"legs": [["k_hochwald", "sommer", "regen", 0.25], ["k_hirschkehren", "sommer", "regen", 0.25], ["k_gratweg", "nebel", "sommer", 0.5]], "service": [2]},
	"seeufer": {"title": "SEEUFER", "km": 15, "fee": 300, "prize": 3800,
		"ground": "STRASSE, MATSCH, REGEN", "text": "ENGE UFERSTRASSE, VIEL WASSER",
		"legs": [["k_uferstrasse", "regen", "sommer", 0.0], ["k_weihergrund", "sommer", "regen", 0.5], ["k_talblick", "regen", "sommer", 0.25]], "service": [1]},
	"ackersprint": {"title": "ACKERSPRINT", "km": 15, "fee": 200, "prize": 3000,
		"ground": "STRASSE, SCHOTTER, TROCKEN", "text": "SCHNELL, GUT ZUM ANFANGEN",
		"legs": [["k_kornfeld", "sommer", "regen", 0.0], ["k_muehlgrund", "sommer", "regen", 0.0], ["k_lerchenhang", "sommer", "regen", 0.25]], "service": [2]},
	"heimatpokal": {"title": "HEIMATPOKAL", "km": 15, "fee": 800, "prize": 9000, "final": true,
		"ground": "MATSCH, KEHREN, STRASSE", "text": "DAS FINALE: SCHLOSSBERG UND HEIMATRING",
		"legs": [["k_teufelsgraben", "regen", "sommer", 0.25], ["k_schlossberg", "sommer", "regen", 0.25], ["k_heimatring", "sommer", "regen", 0.25]], "service": [1, 2]},
	"kapfinster": {"title": "KAP FINSTER", "region": 1, "km": 14, "fee": 700, "prize": 7200,
		"ground": "STRASSE, SCHOTTER, SEITENWIND", "text": "AN DER KLIPPE ENTLANG, BÖEN VON DER SEITE",
		"legs": [["k_kapstrasse", "wind", "sommer", 0.25], ["k_windgrat", "wind", "regen", 0.25], ["k_moewenfels", "sommer", "wind", 0.5]], "service": [2]},
	"klippenweg": {"title": "KLIPPENWEG", "region": 1, "km": 14, "fee": 800, "prize": 7800,
		"ground": "SCHOTTER, KEHREN, ABGRUND", "text": "ENGE KEHREN, DANEBEN GEHT ES RUNTER",
		"legs": [["k_steilufer", "sommer", "regen", 0.25], ["k_abbruchkante", "regen", "sommer", 0.25], ["k_schafweide", "wind", "sommer", 0.25]], "service": [1]},
	"hafennacht": {"title": "HAFENNACHT", "region": 1, "km": 14, "fee": 800, "prize": 8000,
		"ground": "PFLASTER, STRASSE, NACHT", "text": "NASSES PFLASTER ZWISCHEN KISTEN UND KRÄNEN",
		"legs": [["k_fischmarkt", "nacht", "nacht", 0.0], ["k_containerkai", "nacht", "nacht", 0.0], ["k_werftstrasse", "nacht", "nacht", 0.0]], "service": [2]},
	"teufelsmoor": {"title": "TEUFELSMOOR", "region": 1, "km": 15, "fee": 700, "prize": 7400,
		"ground": "BOHLEN, MATSCH, NEBEL", "text": "GLATTE BRETTER, DANEBEN SUMPF",
		"legs": [["k_nebelpfad", "nebel", "regen", 0.25], ["k_irrlicht", "nebel", "sommer", 0.0], ["k_torfstich", "regen", "nebel", 0.25]], "service": [2]},
	"strandlauf": {"title": "STRANDLAUF", "region": 1, "km": 15, "fee": 600, "prize": 6500,
		"ground": "SAND, STRASSE, DAMM", "text": "SCHNELL AM WASSER, GUT ZUM ANFANGEN",
		"legs": [["k_badestrand", "sommer", "wind", 0.25], ["k_wellenweg", "wind", "sommer", 0.25], ["k_promenade", "sommer", "regen", 0.25]], "service": [2]},
	"duenenjagd": {"title": "DÜNENJAGD", "region": 1, "km": 15, "fee": 700, "prize": 7000,
		"ground": "SAND, KUPPEN, SPRÜNGE", "text": "WEICHER SAND UND VIEL LUFT UNTER DEN RÄDERN",
		"legs": [["k_wanderduene", "sommer", "wind", 0.25], ["k_sandkuhle", "wind", "sommer", 0.25], ["k_strandhafer", "sommer", "regen", 0.25]], "service": [1]},
	"kuestenpokal": {"title": "KÜSTENPOKAL", "region": 1, "km": 14, "fee": 1500, "prize": 15000, "final": true,
		"ground": "ALLES, WAS DIE KÜSTE HAT", "text": "DAS FINALE: DAMM BEI FLUT, ZWEI RUNDEN IM HAFEN",
		"legs": [["k_kuestenweg", "wind", "regen", 0.25], ["k_dammflut", "regen", "wind", 0.25], ["k_hafenrunde", "nacht", "nacht", 0.0]], "service": [1, 2]},
	"almabtrieb": {"title": "ALMABTRIEB", "region": 2, "km": 19, "fee": 1100, "prize": 11000,
		"ground": "WIESEN, SCHOTTER, WALD", "text": "SCHNELL ÜBER DIE ALM, GUT ZUM ANFANGEN",
		"legs": [["k_sonnenalm", "sommer", "regen", 0.0], ["k_kuhglocke", "regen", "sommer", 0.25], ["k_heuweg", "sommer", "wind", 0.25], ["k_talabtrieb", "nebel", "sommer", 0.25]], "service": [2]},
	"staudamm": {"title": "STAUDAMM", "region": 2, "km": 19, "fee": 1200, "prize": 12000,
		"ground": "STRASSE, SCHOTTER, TUNNEL", "text": "AM SEE ENTLANG UND ÜBER DIE STAUMAUER",
		"legs": [["k_uferpfad", "sommer", "regen", 0.25], ["k_staumauer", "wind", "sommer", 0.25], ["k_wildbach", "regen", "nebel", 0.25], ["k_druckstollen", "nacht", "nacht", 0.0]], "service": [2]},
	"steinbruch": {"title": "STEINBRUCH", "region": 2, "km": 19, "fee": 1200, "prize": 12500,
		"ground": "SCHOTTER, MATSCH, SPRÜNGE", "text": "KIPPER, KUPPEN UND LOSE BROCKEN",
		"legs": [["k_schotterwerk", "sommer", "wind", 0.25], ["k_adlerhorst", "wind", "regen", 0.25], ["k_sprengplatz", "regen", "sommer", 0.25], ["k_geroellhalde", "nebel", "regen", 0.25]], "service": [2]},
	"wolfsklamm": {"title": "WOLFSKLAMM", "region": 2, "km": 19, "fee": 1300, "prize": 13000,
		"ground": "SCHLUCHT, BRÜCKEN, TUNNEL", "text": "ENG ZWISCHEN FELSEN, HOCH ÜBER DEM BACH",
		"legs": [["k_wolfsklamm", "sommer", "regen", 0.25], ["k_felsentor", "regen", "sommer", 0.25], ["k_teufelsbruecke", "nebel", "sommer", 0.25], ["k_tropfstein", "nacht", "nacht", 0.0]], "service": [2]},
	"passjagd": {"title": "PASSJAGD", "region": 2, "km": 24, "fee": 1500, "prize": 14500,
		"ground": "KEHREN, ABGRUND, SCHNEE", "text": "UNTEN SOMMER, OBEN LIEGT SCHNEE",
		"legs": [["k_sonnenjoch", "sommer", "wind", 0.25], ["k_talwaerts", "regen", "sommer", 0.25], ["k_wetterjoch", "nebel", "winter", 0.25], ["k_eisjoch", "winter", "winter", 0.0], ["k_lawinenhang", "winter", "nebel", 0.25]], "service": [2, 3]},
	"gipfelpokal": {"title": "GIPFELPOKAL", "region": 2, "km": 24, "fee": 2500, "prize": 26000, "final": true,
		"ground": "ALLES, WAS DIE BERGE HABEN", "text": "DAS FINALE: KÖNIGSPASS UND TALSPERRE BEI NACHT",
		"legs": [["k_almrausch", "sommer", "regen", 0.25], ["k_steinschlag", "wind", "regen", 0.25], ["k_hoellental", "regen", "nebel", 0.25], ["k_koenigspass", "winter", "winter", 0.0], ["k_talsperre", "nacht", "nacht", 0.0]], "service": [3, 4]},
	"eisangler": {"title": "EISANGLER", "region": 3, "km": 25, "fee": 1800, "prize": 17000,
		"ground": "SCHNEE, WALD, EIN PAAR SEEN", "text": "ZUM EINFAHREN, MITTEN DURCH DIE ANGLER",
		"legs": [["k_anglerpfad", "klar", "winter", 0.25], ["k_dorfstrasse", "abend", "klar", 0.25], ["k_fichtenweg", "winter", "klar", 0.25], ["k_rentierpfad", "klar", "wehen", 0.25], ["k_eisloch", "klar", "abend", 0.25]], "service": [2, 4]},
	"polarlicht": {"title": "POLARLICHT", "region": 3, "km": 25, "fee": 2000, "prize": 18500,
		"ground": "SCHNEE, EIS, ASCHE BEI NACHT", "text": "GRÜNES LICHT AM HIMMEL, SONST NUR SCHEINWERFER",
		"legs": [["k_polarnacht", "polar", "polar", 0.0], ["k_sternsee", "polar", "polar", 0.0], ["k_mondeis", "abend", "polar", 0.25], ["k_feuernacht", "polar", "polar", 0.0], ["k_nordlicht", "polar", "polar", 0.0]], "service": [2, 4]},
	"eissee": {"title": "EISSEE", "region": 3, "km": 25, "fee": 2000, "prize": 19000,
		"ground": "BLANKES EIS, GLETSCHER", "text": "LANGE DRIFTS, OHNE SPIKES GEHT NICHTS",
		"legs": [["k_blankeis", "klar", "winter", 0.25], ["k_spiegelsee", "winter", "klar", 0.25], ["k_gletschertor", "klar", "abend", 0.25], ["k_eiskante", "wehen", "klar", 0.25], ["k_tausendseen", "abend", "polar", 0.25]], "service": [2, 4]},
	"schneesturm": {"title": "SCHNEESTURM", "region": 3, "km": 25, "fee": 2200, "prize": 20500,
		"ground": "SCHNEEWÄNDE, ASCHE, EIS", "text": "ZWISCHEN MANNSHOHEN WÄNDEN ZUM VULKAN",
		"legs": [["k_schneewand", "wehen", "winter", 0.25], ["k_weissewand", "wehen", "wehen", 0.0], ["k_feuerberg", "abend", "winter", 0.25], ["k_aschepfad", "winter", "wehen", 0.25], ["k_sturmgrat", "wehen", "winter", 0.25]], "service": [2, 4]},
	"nordpokal": {"title": "NORDPOKAL", "region": 3, "km": 30, "fee": 3500, "prize": 38000, "final": true,
		"ground": "ALLES, WAS DER NORDEN HAT", "text": "DAS FINALE: EISRUNDE BEI NACHT, DANN FEUER UND EIS",
		"legs": [["k_polarkreis", "klar", "winter", 0.25], ["k_packeis", "winter", "wehen", 0.25], ["k_eishoehle", "klar", "wehen", 0.25], ["k_dampfquelle", "abend", "winter", 0.25], ["k_eisrunde", "polar", "polar", 0.0], ["k_feuereis", "wehen", "wehen", 0.0]], "service": [2, 4]},
	"oasentour": {"title": "OASENTOUR", "region": 4, "km": 30, "fee": 2500, "prize": 24000,
		"ground": "PISTE, SAND, DÖRFER", "text": "VON BRUNNEN ZU BRUNNEN, GUT ZUM ANFANGEN",
		"legs": [["k_palmengarten", "hitze", "abendrot", 0.25], ["k_kamelpfad", "hitze", "sandsturm", 0.25], ["k_lehmgassen", "abendrot", "hitze", 0.25], ["k_datteltal", "hitze", "abendrot", 0.25], ["k_brunnenweg", "sandsturm", "hitze", 0.25], ["k_nachtbasar", "sternnacht", "sternnacht", 0.0]], "service": [2, 4]},
	"roterfels": {"title": "ROTER FELS", "region": 4, "km": 30, "fee": 2800, "prize": 26000,
		"ground": "FELS, PISTE, SCHLUCHTEN", "text": "TIEF IN DER SCHLUCHT, UNTER STEINBÖGEN DURCH",
		"legs": [["k_rotstein", "hitze", "abendrot", 0.25], ["k_geierschlucht", "abendrot", "hitze", 0.25], ["k_steinmeer", "sandsturm", "hitze", 0.25], ["k_felsnadel", "hitze", "sandsturm", 0.25], ["k_schlangenpass", "sternnacht", "sternnacht", 0.0], ["k_rotestor", "abendrot", "hitze", 0.25]], "service": [2, 4]},
	"salzsee": {"title": "SALZSEE", "region": 4, "km": 31, "fee": 2800, "prize": 27000,
		"ground": "SALZ, PISTE, SAND", "text": "VOLLGAS BIS ZUM HORIZONT",
		"legs": [["k_salzkruste", "hitze", "abendrot", 0.25], ["k_weissesmeer", "hitze", "sandsturm", 0.25], ["k_luftspiegel", "hitze", "hitze", 0.0], ["k_salzstrasse", "abendrot", "sternnacht", 0.25], ["k_flirrgrund", "sandsturm", "hitze", 0.25], ["k_horizont", "abendrot", "hitze", 0.25]], "service": [2, 4]},
	"sandsturm": {"title": "SANDSTURM", "region": 4, "km": 30, "fee": 3200, "prize": 30000,
		"ground": "DÜNEN, RUINEN, KAUM SICHT", "text": "ÜBER DIE KÄMME ZUR VERSUNKENEN STADT",
		"legs": [["k_gelbewand", "sandsturm", "hitze", 0.25], ["k_sphinx", "hitze", "sandsturm", 0.25], ["k_sandteufel", "sandsturm", "abendrot", 0.25], ["k_saeulengang", "abendrot", "sandsturm", 0.25], ["k_duenenkamm", "hitze", "sandsturm", 0.25], ["k_stadtimsand", "sandsturm", "sandsturm", 0.0]], "service": [2, 4]},
	"wuestenmarathon": {"title": "WÜSTENMARATHON", "region": 4, "km": 44, "fee": 5000, "prize": 60000, "final": true,
		"ground": "ALLES, WAS DIE WÜSTE HAT", "text": "DAS FINALE: FREIE FAHRT NACH WEGPUNKTEN, DANN NACHT UND STURM",
		"legs": [["k_aufbruch", "hitze", "abendrot", 0.25], ["k_rotewand", "abendrot", "hitze", 0.25], ["k_weisseebene", "hitze", "sandsturm", 0.25], ["k_duenental", "hitze", "sandsturm", 0.25], ["k_oasennacht", "sternnacht", "sternnacht", 0.0], ["k_koenigsgrab", "sandsturm", "hitze", 0.25], ["k_durchquerung", "hitze", "hitze", 0.0], ["k_wuestennacht", "nachtsturm", "nachtsturm", 0.0]], "service": [3, 6]},
}
const FINAL_NEEDS := 3

## Zeit eines guten Fahrers im Falken in Sekunden, je Etappe und Wetter: Mittel aus pace.gd und einer
## Testfahrt des Bots (geteilt durch 1,21). Neu messen, wenn sich Strecke oder Fahrverhalten ändern.
const PAR := {
	"k_hirschwald:sommer": 181.0, "k_hirschwald:regen": 193.7,
	"k_kaltenmoor:regen": 218.5, "k_kaltenmoor:sommer": 204.2,
	"k_adlerstieg:sommer": 188.7, "k_adlerstieg:regen": 203.4,
	"k_uferstrasse:regen": 170.1, "k_uferstrasse:sommer": 155.8,
	"k_weihergrund:sommer": 186.4, "k_weihergrund:regen": 198.8,
	"k_talblick:regen": 198.6, "k_talblick:sommer": 184.4,
	"k_kornfeld:sommer": 161.5, "k_kornfeld:regen": 176.4,
	"k_muehlgrund:sommer": 182.7, "k_muehlgrund:regen": 195.8,
	"k_lerchenhang:sommer": 183.6, "k_lerchenhang:regen": 195.7,
	"k_fuchsbau:sommer": 167.7, "k_fuchsbau:regen": 179.3,
	"k_dachsgraben:nebel": 212.1, "k_dachsgraben:sommer": 186.4,
	"k_eichenhain:sommer": 179.5, "k_eichenhain:regen": 192.3,
	"k_teufelsgraben:regen": 212.0, "k_teufelsgraben:sommer": 198.3,
	"k_muehlbach:sommer": 161.6, "k_muehlbach:regen": 176.6,
	"k_wehrbruecke:regen": 203.1, "k_wehrbruecke:sommer": 190.1,
	"k_steinmuehle:sommer": 180.8, "k_steinmuehle:regen": 193.7,
	"k_schlossberg:sommer": 183.0, "k_schlossberg:regen": 196.9,
	"k_hochwald:sommer": 179.4, "k_hochwald:regen": 191.6,
	"k_hirschkehren:sommer": 194.3, "k_hirschkehren:regen": 209.5,
	"k_gratweg:nebel": 217.8, "k_gratweg:sommer": 190.2,
	"k_heimatring:sommer": 181.2, "k_heimatring:regen": 194.0,
	# Küste: Rechnung aus pace.gd, am Bot geeicht
	"k_kapstrasse:wind": 155.1, "k_kapstrasse:sommer": 155.1,
	"k_windgrat:wind": 176.5, "k_windgrat:regen": 188.4,
	"k_moewenfels:sommer": 158.8, "k_moewenfels:wind": 158.8,
	"k_steilufer:sommer": 171.5, "k_steilufer:regen": 183.2,
	"k_abbruchkante:regen": 188.0, "k_abbruchkante:sommer": 175.8,
	"k_schafweide:wind": 156.4, "k_schafweide:sommer": 156.4,
	"k_fischmarkt:nacht": 182.4,
	"k_containerkai:nacht": 181.7,
	"k_werftstrasse:nacht": 178.2,
	"k_nebelpfad:nebel": 229.1, "k_nebelpfad:regen": 220.9,
	"k_irrlicht:nebel": 231.2, "k_irrlicht:sommer": 208.1,
	"k_torfstich:regen": 215.5, "k_torfstich:nebel": 223.0,
	"k_badestrand:sommer": 148.0, "k_badestrand:wind": 148.0,
	"k_wellenweg:wind": 143.9, "k_wellenweg:sommer": 143.9,
	"k_promenade:sommer": 148.1, "k_promenade:regen": 158.3,
	"k_wanderduene:sommer": 177.9, "k_wanderduene:wind": 177.9,
	"k_sandkuhle:wind": 169.0, "k_sandkuhle:sommer": 169.0,
	"k_strandhafer:sommer": 169.0, "k_strandhafer:regen": 169.5,
	"k_kuestenweg:wind": 153.7, "k_kuestenweg:regen": 164.0,
	"k_dammflut:regen": 181.1, "k_dammflut:wind": 168.1,
	"k_hafenrunde:nacht": 195.5,
	# Gebirge: ebenso
	"k_sonnenalm:sommer": 173.7, "k_sonnenalm:regen": 186.7,
	"k_kuhglocke:regen": 193.6, "k_kuhglocke:sommer": 179.9,
	"k_heuweg:sommer": 181.1, "k_heuweg:wind": 181.1,
	"k_talabtrieb:nebel": 216.2, "k_talabtrieb:sommer": 186.8,
	"k_uferpfad:sommer": 156.5, "k_uferpfad:regen": 169.3,
	"k_staumauer:wind": 161.8, "k_staumauer:sommer": 161.8,
	"k_wildbach:regen": 186.1, "k_wildbach:nebel": 199.4,
	"k_druckstollen:nacht": 177.5,
	"k_schotterwerk:sommer": 176.5, "k_schotterwerk:wind": 176.5,
	"k_adlerhorst:wind": 171.3, "k_adlerhorst:regen": 186.3,
	"k_sprengplatz:regen": 184.2, "k_sprengplatz:sommer": 173.2,
	"k_geroellhalde:nebel": 197.6, "k_geroellhalde:regen": 185.2,
	"k_wolfsklamm:sommer": 175.0, "k_wolfsklamm:regen": 186.2,
	"k_felsentor:regen": 202.1, "k_felsentor:sommer": 187.5,
	"k_teufelsbruecke:nebel": 197.4, "k_teufelsbruecke:sommer": 173.5,
	"k_tropfstein:nacht": 180.2,
	"k_sonnenjoch:sommer": 168.9, "k_sonnenjoch:wind": 168.9,
	"k_talwaerts:regen": 204.6, "k_talwaerts:sommer": 189.2,
	"k_wetterjoch:nebel": 202.2, "k_wetterjoch:winter": 192.7,
	"k_eisjoch:winter": 189.6,
	"k_lawinenhang:winter": 202.4, "k_lawinenhang:nebel": 213.2,
	"k_almrausch:sommer": 172.6, "k_almrausch:regen": 185.7,
	"k_hoellental:regen": 187.5, "k_hoellental:nebel": 200.2,
	"k_steinschlag:wind": 174.6, "k_steinschlag:regen": 185.7,
	"k_koenigspass:winter": 199.2,
	"k_talsperre:nacht": 181.2,
	# Norden: aus Fahrten des Testfahrers mit dem besseren Reifen, im selben Verhältnis wie die Schnee-Etappen im Gebirge
	"k_anglerpfad:klar": 182.0, "k_anglerpfad:winter": 182.0,
	"k_dorfstrasse:abend": 191.1, "k_dorfstrasse:klar": 191.1,
	"k_fichtenweg:winter": 173.6, "k_fichtenweg:klar": 173.6,
	"k_rentierpfad:klar": 177.2, "k_rentierpfad:wehen": 182.5,
	"k_eisloch:klar": 192.1, "k_eisloch:abend": 192.1,
	"k_polarnacht:polar": 186.2,
	"k_sternsee:polar": 215.4,
	"k_mondeis:abend": 182.8, "k_mondeis:polar": 186.5,
	"k_feuernacht:polar": 186.0,
	"k_nordlicht:polar": 181.5,
	"k_blankeis:klar": 211.1, "k_blankeis:winter": 211.1,
	"k_spiegelsee:winter": 191.0, "k_spiegelsee:klar": 191.0,
	"k_gletschertor:klar": 183.8, "k_gletschertor:abend": 183.8,
	"k_eiskante:wehen": 193.1, "k_eiskante:klar": 187.5,
	"k_tausendseen:abend": 198.8, "k_tausendseen:polar": 202.7,
	"k_schneewand:wehen": 188.2, "k_schneewand:winter": 182.7,
	"k_weissewand:wehen": 183.4,
	"k_feuerberg:abend": 187.8, "k_feuerberg:winter": 187.8,
	"k_aschepfad:winter": 175.5, "k_aschepfad:wehen": 180.7,
	"k_sturmgrat:wehen": 194.4, "k_sturmgrat:winter": 188.8,
	"k_polarkreis:klar": 185.2, "k_polarkreis:winter": 185.2,
	"k_packeis:winter": 195.0, "k_packeis:wehen": 200.8,
	"k_eishoehle:klar": 192.3, "k_eishoehle:wehen": 198.1,
	"k_dampfquelle:abend": 179.8, "k_dampfquelle:winter": 179.8,
	"k_eisrunde:polar": 208.5,
	"k_feuereis:wehen": 195.5,
	# Wüste: aus Fahrten des Testfahrers, im selben Verhältnis wie die trockenen Etappen der anderen Regionen
	"k_palmengarten:hitze": 182.0, "k_palmengarten:abendrot": 182.0,
	"k_kamelpfad:hitze": 175.5, "k_kamelpfad:sandsturm": 180.7,
	"k_lehmgassen:abendrot": 184.3, "k_lehmgassen:hitze": 184.3,
	"k_datteltal:hitze": 169.7, "k_datteltal:abendrot": 169.7,
	"k_brunnenweg:sandsturm": 179.6, "k_brunnenweg:hitze": 174.4,
	"k_nachtbasar:sternnacht": 176.4,
	"k_rotstein:hitze": 185.2, "k_rotstein:abendrot": 185.2,
	"k_geierschlucht:abendrot": 187.4, "k_geierschlucht:hitze": 187.4,
	"k_steinmeer:sandsturm": 167.8, "k_steinmeer:hitze": 162.9,
	"k_felsnadel:hitze": 193.6, "k_felsnadel:sandsturm": 199.4,
	"k_schlangenpass:sternnacht": 178.2,
	"k_rotestor:abendrot": 186.8, "k_rotestor:hitze": 186.8,
	"k_salzkruste:hitze": 169.7, "k_salzkruste:abendrot": 169.7,
	"k_weissesmeer:hitze": 163.5, "k_weissesmeer:sandsturm": 168.4,
	"k_luftspiegel:hitze": 153.8,
	"k_salzstrasse:abendrot": 178.1, "k_salzstrasse:sternnacht": 179.9,
	"k_flirrgrund:sandsturm": 160.5, "k_flirrgrund:hitze": 155.9,
	"k_horizont:abendrot": 157.5, "k_horizont:hitze": 157.5,
	"k_gelbewand:sandsturm": 196.9, "k_gelbewand:hitze": 191.2,
	"k_sphinx:hitze": 183.9, "k_sphinx:sandsturm": 189.4,
	"k_sandteufel:sandsturm": 191.3, "k_sandteufel:abendrot": 185.8,
	"k_saeulengang:abendrot": 178.7, "k_saeulengang:sandsturm": 184.0,
	"k_duenenkamm:hitze": 196.6, "k_duenenkamm:sandsturm": 202.5,
	"k_stadtimsand:sandsturm": 197.2,
	"k_aufbruch:hitze": 165.9, "k_aufbruch:abendrot": 165.9,
	"k_rotewand:abendrot": 174.9, "k_rotewand:hitze": 174.9,
	"k_weisseebene:hitze": 157.2, "k_weisseebene:sandsturm": 161.9,
	"k_duenental:hitze": 188.3, "k_duenental:sandsturm": 193.9,
	"k_oasennacht:sternnacht": 183.1,
	"k_koenigsgrab:sandsturm": 183.0, "k_koenigsgrab:hitze": 177.7,
	"k_durchquerung:hitze": 224.9,
	"k_wuestennacht:nachtsturm": 187.5,
}
## So schnell ist das Feld je Region: In der Heimat sitzen alle in Kleinwagen (pace.gd mit den Werten
## des Wiesels), an der Küste in Autos wie dem Dachs mit etwas Tuning, im Gebirge in getunten Luchsen,
## im Norden in Falken mit Spikes, in der Wüste kommen getunte Skorpione dazu.
const FIELD := [1.03, 1.005, 0.985, 0.97, 0.96]

## Name und Können (Vielfaches der PAR-Zeit). Der erste ist der Rivale.
const DRIVERS := [["M. KRANZ", 1.03], ["J. HOLM", 1.0], ["A. VETTER", 1.05], ["R. STAHL", 1.07], ["T. LINDE", 1.09],
	["K. OTTER", 1.11], ["E. MOOR", 1.13], ["L. BERG", 1.16], ["S. BRANDT", 1.19], ["H. NAGEL", 1.23], ["P. RABE", 1.28]]
## An der Küste fahren die Schnellsten etwas anderes
const COAST_CARS := {
	"M. KRANZ": ["luchs", {"body": "schwarz", "stripe": "gelb", "rim": "gold"}],
	"J. HOLM": ["dachs", {"body": "weiss", "stripe": "blau", "rim": "weiss"}],
	"A. VETTER": ["luchs", {"body": "grün", "stripe": "weiss", "rim": "weiss"}],
	"R. STAHL": ["elch", {"body": "blau", "stripe": "weiss", "rim": "silber"}],
	"P. RABE": ["elch", {"body": "grün", "design": "waldtarn", "roof": "ersatzrad", "wing": "ohne"}],
}
## Im Gebirge sitzen die Schnellsten im Luchs, der Rivale im Falken
const ALPS_CARS := {
	"M. KRANZ": ["falke", {"body": "schwarz", "stripe": "gelb", "rim": "gold"}],
	"J. HOLM": ["luchs", {"body": "weiss", "stripe": "blau", "rim": "weiss"}],
	"R. STAHL": ["luchs", {"body": "blau", "stripe": "weiss", "rim": "silber"}],
	"T. LINDE": ["dachs", {"body": "türkis", "design": "diagonal", "stripe": "weiss"}],
	"L. BERG": ["kranich", {"body": "lila", "stripe": "pink", "roof": "antennen"}],
	"K. OTTER": ["elch", {"body": "weiss", "design": "werksteam"}],
}
## Im Norden fahren die Schnellsten Falken
const NORTH_CARS := {
	"M. KRANZ": ["falke", {"body": "schwarz", "stripe": "gelb", "rim": "gold"}],
	"J. HOLM": ["falke", {"body": "weiss", "stripe": "blau", "rim": "weiss"}],
	"A. VETTER": ["falke", {"body": "grün", "stripe": "weiss", "rim": "weiss"}],
	"R. STAHL": ["elch", {"body": "blau", "stripe": "weiss", "rim": "silber", "lamps": "sechs"}],
	"T. LINDE": ["kranich", {"body": "türkis", "stripe": "weiss", "rim": "silber"}],
}
## In der Wüste hat der Rivale einen Skorpion
const DESERT_CARS := {
	"M. KRANZ": ["skorpion", {"body": "schwarz", "stripe": "gelb", "rim": "gold"}],
	"J. HOLM": ["falke", {"body": "weiss", "stripe": "blau", "rim": "weiss", "lamps": "sechs"}],
	"A. VETTER": ["skorpion", {"body": "grün", "stripe": "weiss", "rim": "weiss"}],
	"R. STAHL": ["falke", {"body": "blau", "stripe": "weiss", "rim": "silber", "roof": "ersatzrad"}],
	"T. LINDE": ["skorpion", {"body": "türkis", "stripe": "weiss", "rim": "silber", "wing": "bürzel"}],
}
## Ihre Autos auf dem Podest: [Modell, Optik]
const DRIVER_CARS := {
	"M. KRANZ": ["dachs", {"body": "schwarz", "stripe": "gelb", "rim": "gold"}],
	"J. HOLM": ["wiesel", {}],
	"A. VETTER": ["wiesel", {"body": "grün", "stripe": "weiss", "rim": "weiss"}],
	"R. STAHL": ["dachs", {"body": "blau", "stripe": "weiss", "rim": "silber"}],
	"T. LINDE": ["wiesel", {"body": "türkis", "design": "diagonal", "stripe": "weiss", "wing": "bürzel"}],
	"K. OTTER": ["dachs", {"body": "weiss", "design": "werksteam", "wing": "gross"}],
	"E. MOOR": ["wiesel", {"body": "orange", "design": "blitz", "stripe": "schwarz"}],
	"L. BERG": ["wiesel", {"body": "lila", "stripe": "pink", "roof": "antennen"}],
	"S. BRANDT": ["dachs", {"body": "rot", "stripe": "weiss", "lamps": "sechs"}],
	"H. NAGEL": ["wiesel", {"body": "silber", "design": "zielflagge", "stripe": "rot"}],
	"P. RABE": ["dachs", {"body": "grün", "design": "waldtarn", "roof": "ersatzrad"}],
}
const SPREAD := 0.013                ## Tagesform je Etappe
const TROUBLE := 0.08                ## Dreher oder Reifenschaden, kostet 8 bis 35 s
const DROP_OUT := 0.025              ## Ausfall je Etappe, trifft nie den Rivalen

const PRIZE_SHARE := [1.0, 0.67, 0.5, 0.38, 0.3, 0.24, 0.19, 0.15, 0.12, 0.1, 0.08, 0.06]
const POWER_PRIZE := 300             ## für den Sieg auf der letzten Etappe
const LOANER_SHARE := 0.5            ## Preisgeld mit dem Leihwagen

## Ziele der Sponsoren, siehe _sponsor_done()
const SPONSORS := [
	{"name": "ÖL-BRANDT", "goal": "UNTER DIE ERSTEN 5", "money": 500, "risk": 1},
	{"name": "REIFEN-OTTO", "goal": "OHNE SCHWEREN SCHADEN", "money": 800, "risk": 2},
	{"name": "TURBO-KING", "goal": "SCHNELLER ALS M. KRANZ", "money": 1500, "risk": 3},
]
const HEAVY := 0.45                  ## ab hier gilt ein Teil als schwer beschädigt

## Reparatur eines ganz kaputten Teils; mal REPAIR_SHARE und Preisklasse des Autos
const REPAIR := {"steering": 1000, "engine": 2200, "suspension": 1400, "body": 700}
const REPAIR_SHARE := 0.65

static var path := PATH              ## Tests schreiben woanders hin
static var rally_path := RALLY_PATH
static var money := START_MONEY
static var results := {}             ## Rallye -> {place, points, runs}, jeweils das Beste
static var cars := {"wiesel": _new_car()}              ## eigene Autos: Kennung -> {levels, look, owned, state}
static var car := "wiesel"           ## damit wird gefahren
static var car_state: Dictionary:    ## Schaden daran
	get:
		return cars[car].state
	set(v):
		cars[car].state = v
## laufende Rallye: {rally, loaner, sponsor, times, worst, weather je Etappe, tires, tires_for = gewählt vor Etappe}
static var event := {}
## Probefahrt: {rally, loaner, sponsor, tires, setup, times = Reifen -> beste Zeit in ms}. Nur im Speicher.
static var test := {}
static var moments := {}             ## Pressefotos der laufenden Rallye, siehe press.gd. Nur im Speicher.
static var last := {}                ## letzte Abrechnung für Podest, Zeitung und Kassenbon


# --- Stand --------------------------------------------------------------------

static func points() -> int:
	var sum := 0
	for id: String in results:
		sum += int(results[id].points)
	return sum


static func level() -> int:
	var n := 1
	while n < LEVELS.size() and points() >= int(LEVELS[n]):
		n += 1
	return n


## So viele Podestplätze fehlen noch für das Finale der Region (0 = offen)
static func missing(id: String) -> int:
	if not RALLIES[id].get("final", false):
		return 0
	var n := 0
	for r: String in RALLIES:
		if r != id and region_of(r) == region_of(id) and done(r) and int(results[r].place) <= 3:
			n += 1
	return maxi(FINAL_NEEDS - n, 0)


static func region_of(id: String) -> int:
	return int(RALLIES[id].get("region", 0))


static func rallies_in(region: int) -> Array:
	return RALLIES.keys().filter(func(id: String) -> bool: return region_of(id) == region)


static func region_open(region: int) -> bool:
	return region < BUILT_REGIONS and level() > region


## Autos der Gegner auf dem Podest
static func driver_cars(region: int) -> Dictionary:
	var out := DRIVER_CARS.duplicate()
	if region > 0:
		out.merge(COAST_CARS, true)
	if region > 1:
		out.merge(ALPS_CARS, true)
	if region > 2:
		out.merge(NORTH_CARS, true)
	if region > 3:
		out.merge(DESERT_CARS, true)
	return out


static func done(id: String) -> bool:
	return results.has(id) and int(results[id].place) > 0


## "12500" -> "12.500"
static func money_text(v: int, with_plus := false) -> String:
	var s := str(absi(v))
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ".")
	return ("-" if v < 0 else ("+" if with_plus else "")) + s


# --- Rallye -------------------------------------------------------------------

## Karriere betreten: Stand laden und rally.gd auf die Karriere umstellen.
static func enter() -> void:
	load_state()
	_use_event()
	Rally.load_state()
	if not event.is_empty() and not Rally.active:
		abandon(car_state)   # mitten in der Etappe beendet


static func _use_event() -> void:
	Rally.career = true
	Rally.path = rally_path
	var def: Dictionary = RALLIES[event.rally] if not event.is_empty() else {}
	var plan := []
	for i in def.get("legs", []).size():
		plan.append([def.legs[i][0], event.weather[i]])
	Rally.plan = plan
	Rally.services = def.get("service", [])
	Rally.rival_legs = event.times[0] if not event.is_empty() else []
	Rally.best = {}


static func can_pay(id: String) -> bool:
	return money >= int(RALLIES[id].fee)


static func start(id: String, loaner: bool, sponsor: int, tires: String) -> void:
	if not loaner:
		money -= int(RALLIES[id].fee)
	var weather := []
	for l: Array in RALLIES[id].legs:
		weather.append(l[2] if randf() < float(l[3]) else l[1])
	moments = {}
	event = {"rally": id, "loaner": loaner, "sponsor": sponsor, "worst": 0.0, "weather": weather, "tires": tires, "tires_for": 0,
		"times": _roll_times(RALLIES[id].legs, weather, float(RALLIES[id].get("pace", 1.0)) * FIELD[region_of(id)])}
	_use_event()
	Rally.start_new()
	if not loaner:
		Rally.car_state = car_state.duplicate(true)
	Rally.save()
	save()


const TEST_STAGE := "k_probe"


## Probefahrt vor der Anmeldung, mit der Vorhersage der ersten Etappe. Zeiten gelten nur für
## dasselbe Auto im selben Zustand bei derselben Rallye.
static func start_test(id: String, loaner: bool, sponsor: int, tires: String) -> void:
	var times := test_times(id, loaner)
	test = {"rally": id, "loaner": loaner, "sponsor": sponsor, "tires": tires, "setup": _setup(id, loaner), "times": times}
	Rally.test_best = int(times.get(tires, -1))
	Rally.testing = true


static func test_weather() -> String:
	return RALLIES[test.rally].legs[0][1]


static func finish_test(ms: int) -> void:
	var old := int(test.times.get(test.tires, -1))
	test.times[test.tires] = ms if old < 0 else mini(ms, old)


static func test_times(id: String, loaner: bool) -> Dictionary:
	return test.times if test.get("setup", "") == _setup(id, loaner) else {}


static func _setup(id: String, loaner: bool) -> String:
	return id + (" leihwagen" if loaner else " " + car + JSON.stringify(cars[car].levels) + JSON.stringify(car_state))


static func test_kit() -> Dictionary:
	return kit(test.loaner, test.tires)


static func test_state() -> Dictionary:
	return {} if test.loaner else car_state


## Alle Zeiten der Gegner stehen vor dem Start fest. -1 = ausgefallen, dann auch für den Rest.
static func _roll_times(legs: Array, weather: Array, pace := 1.0) -> Array:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var all := []
	for i in DRIVERS.size():
		var list := []
		var out := false
		for k in legs.size():
			var s: float = PAR[legs[k][0] + ":" + weather[k]] * pace * DRIVERS[i][1] * maxf(r.randfn(1.0, SPREAD), 0.96)
			if r.randf() < TROUBLE:
				s += r.randf_range(8.0, 35.0)
			out = out or (i > 0 and r.randf() < DROP_OUT)
			list.append(-1 if out else roundi(s * 1000.0))
		all.append(list)
	return all


## Reifen lassen sich vor der ersten Etappe und nach jedem Service wählen.
static func tires_due() -> bool:
	var n := Rally.legs.size()
	return not event.is_empty() and not Rally.service_due and n in Rally.services and int(event.tires_for) != n


static func choose_tires(sort: String) -> void:
	event.tires = sort
	event.tires_for = Rally.legs.size()
	save()


## Vorhersage für eine Etappe: [Wort, Symbol]
static func forecast(l: Array) -> Array:
	var word: String = {"sommer": "TROCKEN", "regen": "REGEN", "nebel": "NEBEL", "wind": "WIND", "nacht": "NACHT", "winter": "SCHNEE",
		"klar": "KLAR", "abend": "ABEND", "polar": "POLARLICHT", "wehen": "STURM",
		"hitze": "HITZE", "abendrot": "ABEND", "sternnacht": "NACHT", "sandsturm": "STURM", "nachtsturm": "NACHT, STURM"}[l[1]]
	if float(l[3]) >= 0.5:
		return ["UNSICHER", "wechsel"]
	return ["WOHL " + word if float(l[3]) > 0.0 else word, l[1]]


## Schwerster Schaden der Rallye, auch wenn ihn der Service wieder richtet
static func note_damage() -> void:
	for p: String in Rally.PARTS:
		event.worst = maxf(event.worst, Rally.damage_of(p))
	save()


## Gesamtstand nach n Etappen: [{name, ms, me, rival, out}], Ausgefallene am Ende.
static func standing(n: int) -> Array:
	var list := [{"name": "DU", "ms": _sum(Rally.legs.map(func(l: Dictionary) -> int: return int(l.ms)), n), "me": true, "rival": false, "out": false}]
	for i in DRIVERS.size():
		var ms := _sum(event.times[i], n)
		list.append({"name": DRIVERS[i][0], "ms": ms, "me": false, "rival": i == 0, "out": ms < 0})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.ms < b.ms if a.out == b.out else b.out)
	return list


static func _sum(times: Array, n: int) -> int:
	var sum := 0
	for i in n:
		if int(times[i]) < 0:
			return -1
		sum += int(times[i])
	return sum


static func place_of(list: Array) -> int:
	for i in list.size():
		if list[i].me:
			return i + 1
	return 0


## Platz auf einer einzelnen Etappe
static func leg_place(i: int) -> int:
	var place := 1
	for times: Array in event.times:
		if int(times[i]) >= 0 and int(times[i]) < int(Rally.legs[i].ms):
			place += 1
	return place


static func points_for(place: int) -> int:
	return 3 if place == 1 else (2 if place <= 3 else (1 if place <= 6 else 0))


static func _sponsor_done(i: int, place: int, list: Array) -> bool:
	match i:
		0: return place <= 5
		1: return float(event.worst) < HEAVY
	for e: Dictionary in list:   # wer zuerst kommt, ist vorn
		if e.me or e.rival:
			return e.me
	return false


## Nach der letzten Etappe: Preisgeld, Sponsor und Ruf gutschreiben.
static func settle() -> void:
	var def: Dictionary = RALLIES[event.rally]
	var list := standing(Rally.legs.size())
	var place := place_of(list)
	var power := leg_place(Rally.legs.size() - 1)
	var share := LOANER_SHARE if event.loaner else 1.0
	var prize := roundi(def.prize * PRIZE_SHARE[place - 1] * share / 10.0) * 10
	var sponsor: Dictionary = SPONSORS[int(event.sponsor)]
	var paid := int(sponsor.money) if _sponsor_done(int(event.sponsor), place, list) else 0
	var extra := POWER_PRIZE if power == 1 else 0
	var got := points_for(place) + (1 if power <= 3 else 0)
	var before := points()
	var old_level := level()
	var old: Dictionary = results.get(event.rally, {"place": 0, "points": 0, "runs": 0})
	results[event.rally] = {"place": place if int(old.place) == 0 else mini(place, int(old.place)),
		"points": maxi(got, int(old.points)), "runs": int(old.runs) + 1}
	money += prize + paid + extra
	if not event.loaner:
		car_state = Rally.car_state.duplicate(true)
	last = {"rally": event.rally, "place": place, "prize": prize, "sponsor": sponsor.name, "sponsor_money": paid,
		"power": power, "power_money": extra, "fee": 0 if event.loaner else int(def.fee), "loaner": event.loaner,
		"points": points() - before, "level_up": level() > old_level, "money": money,
		"board": list, "worst": event.worst, "duel": _duel()}
	last["news"] = Newspaper.write(last, moments, "LEIHWAGEN" if event.loaner else String(Kit.CARS[car].title).get_slice(" ", 0), def.title, REGIONS[region_of(event.rally)] if def.get("final", false) else "")
	Rally.active = false
	DirAccess.remove_absolute(rally_path)
	save()


## Vorsprung auf den Rivalen in ms, 0 = er ist ausgefallen
static func _duel() -> int:
	var n := Rally.legs.size()
	var his := _sum(event.times[0], n)
	return 0 if his < 0 else his - _sum(Rally.legs.map(func(l: Dictionary) -> int: return int(l.ms)), n)


## Nach dem Endstand ist die Rallye vorbei; Podest, Zeitung und Kassenbon lesen nur noch last.
static func close_event() -> void:
	event = {}
	save()


## Aufgegeben: kein Geld, kein Ruf. state = Schaden im Moment des Aufgebens, falls bekannt.
static func abandon(state := {}) -> void:
	if not event.is_empty() and not event.loaner:
		if not state.is_empty():
			car_state = state.duplicate(true)
		elif not Rally.car_state.is_empty():
			car_state = Rally.car_state.duplicate(true)
	Rally.clear()
	event = {}
	save()


# --- Garage -------------------------------------------------------------------

static func damage_of(part: String) -> float:
	return float(car_state.get("damage", {}).get(part, 0.0))


## Auf 10 gerundet, 0 = heil
static func repair_cost(part: String) -> int:
	var d := damage_of(part)
	return 0 if d < Rally.DAMAGE_MIN else maxi(10, roundi(d * REPAIR[part] * REPAIR_SHARE * float(Kit.CARS[car].cost) / 10.0) * 10)


static func repair_total() -> int:
	return Rally.PARTS.reduce(func(sum: int, p: String) -> int: return sum + repair_cost(p), 0)


static func repair(part: String) -> bool:
	var cost := repair_cost(part)
	if cost == 0 or cost > money:
		return false
	money -= cost
	Rally.heal(car_state, part, 0.0)
	save()
	return true


## Reifensorte dazu nur in der Rallye
static func kit(loaner := false, tires := "", model := car) -> Dictionary:
	if loaner:
		return {"car": "wiesel", "levels": {}, "look": Look.LOANER, "tires": tires}
	var c: Dictionary = cars.get(model, _new_car())
	return {"car": model, "levels": c.levels.duplicate(), "look": c.look.duplicate(), "tires": tires}


static func event_kit() -> Dictionary:
	return kit(event.loaner, event.tires) if not event.is_empty() else kit()


static func _new_car() -> Dictionary:
	return {"levels": {}, "look": {}, "owned": [], "state": {}}


static func buy_car(id: String) -> bool:
	if cars.has(id) or money < int(Kit.CARS[id].price):
		return false
	money -= int(Kit.CARS[id].price)
	cars[id] = _new_car()
	car = id
	save()
	return true


## Preis der nächsten Stufe, 0 = voll ausgebaut
static func upgrade_price(part: String) -> int:
	var n := Kit.level(kit(), part)
	return Kit.price(car, part, n + 1) if n < Kit.MAX_LEVEL else 0


static func upgrade(part: String) -> bool:
	var cost := upgrade_price(part)
	if cost == 0 or cost > money:
		return false
	money -= cost
	cars[car].levels[part] = Kit.level(kit(), part) + 1
	save()
	return true


## Innenraum, den dieses Auto in der Karriere hat; liest nur die Datei, wenn die Karriere noch nicht geladen ist
static func saved_room(model: String) -> String:
	var all: Variant = cars
	if not cars.has(model):
		all = JSON.parse_string(FileAccess.get_file_as_string(path)).get("cars", {}) if FileAccess.file_exists(path) and JSON.parse_string(FileAccess.get_file_as_string(path)) is Dictionary else {}
	var own: Variant = all.get(model, {}) if all is Dictionary else {}
	var look: Variant = own.get("look", {}) if own is Dictionary else {}
	var pick := str(look.get("room", "serie")) if look is Dictionary else "serie"
	return pick if Look.ROOMS[model].has(pick) else "serie"


static func look_of(part: String) -> String:
	return cars[car].look.get(part, Look.STOCK[car][part])


## 0 = gehört schon dazu
static func look_price(part: String, pick: String) -> int:
	return 0 if pick == Look.STOCK[car][part] or part + ":" + pick in cars[car].owned else int(Look.PARTS[part].cost)


static func set_look(part: String, pick: String) -> bool:
	var cost := look_price(part, pick)
	if cost > money:
		return false
	if cost > 0:
		money -= cost
		cars[car].owned.append(part + ":" + pick)
	cars[car].look[part] = pick
	save()
	return true


# --- Speichern ----------------------------------------------------------------

static func reset() -> void:
	money = START_MONEY
	results = {}
	cars = {"wiesel": _new_car()}
	car = "wiesel"
	event = {}
	last = {}


static func save() -> void:
	Leaderboard.write_json_atomic(path, {"format": FORMAT, "money": money, "results": results, "cars": cars, "car": car, "event": event}, "\t")


static func load_state() -> void:
	reset()
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary
	var d: Dictionary = json.data if ok else {}
	if int(d.get("format", 0)) != FORMAT or not d.get("results") is Dictionary or not d.get("cars") is Dictionary or not d.get("event") is Dictionary:
		# Kaputt oder aus einer neueren Version: beiseitelegen statt überschreiben
		DirAccess.rename_absolute(path, path + ".alt")
		return
	money = maxi(int(d.get("money", START_MONEY)), 0)
	for id: String in d.cars:
		var c: Variant = d.cars[id]
		if Kit.CARS.has(id) and c is Dictionary:
			cars[id] = _valid_car(id, c)
	car = d.get("car", "") if cars.has(d.get("car", "")) else "wiesel"
	for id: String in d.results:
		var e: Variant = d.results[id]
		if RALLIES.has(id) and e is Dictionary:
			results[id] = {"place": int(e.get("place", 0)), "points": int(e.get("points", 0)), "runs": int(e.get("runs", 0))}
	if _valid_event(d.event):
		event = d.event


static func _valid_car(id: String, c: Dictionary) -> Dictionary:
	var out := _new_car()
	for k: String in out:
		if typeof(c.get(k)) == typeof(out[k]):
			out[k] = c[k]
	for part: String in out.look.keys():
		if not Look.PARTS.has(part) or not out.look[part] in Look.picks(part, id):
			out.look.erase(part)
	return out


static func _valid_event(e: Dictionary) -> bool:
	if not RALLIES.has(e.get("rally", "")) or not e.get("times") is Array or not e.has_all(["loaner", "sponsor", "worst", "tires_for"]):
		return false
	var n: int = RALLIES[e.rally].legs.size()
	if not e.get("weather") is Array or e.weather.size() != n or not Kit.TIRES.has(e.get("tires")):
		return false
	for i in n:
		if not e.weather[i] in RALLIES[e.rally].legs[i]:
			return false
	return e.times.size() == DRIVERS.size() and e.times.all(func(t: Variant) -> bool: return t is Array and t.size() == n) \
		and int(e.sponsor) in range(SPONSORS.size())
