# Group P – Game Design Document

> **Spieltitel:** Group P
> **Stand:** 31.12.2026 · Version 0.2
> **Genre:** Rallye-Rennspiel gegen die Zeit (Sim-Arcade)
> **Plattform:** PC · **Steuerung:** Gamepad (primär), Tastatur (alternativ)
> **Engine:** Godot 4 (Vorschlag)

---

## 1. Pitch

Ein pixeliges 3D-Rallyespiel im Geist der wilden Group-B-Ära. Man fährt allein gegen die Uhr über enge Wald- und Bergstrecken aus Matsch und Schnee, mit einem Auto, das eigentlich zu stark ist. Jede Kurve kann im Baum enden. Am Ende jubelt man, weil man es *gerade so* auf der Strecke gehalten hat.

## 2. Kerngefühl und Design-Säulen

| Säule | Bedeutung |
|---|---|
| **Am Limit** | Der Spieler ist immer ein bisschen zu schnell. Adrenalin entsteht aus dem ständigen Risiko, abzufliegen. |
| **Flow und Präzision** | Die größte Belohnung ist eine Kette perfekt getroffener Kurven. Das Spiel belohnt saubere Linien und kontrollierte Drifts. |
| **Gerade so geschafft** | Fehler beenden die Fahrt nicht, aber man spürt sie. Mit verbeultem Auto ins Ziel zu humpeln ist ein eigener Triumph. |
| **Pixel-Charme** | 3D-Welt mit grobem Pixel-Look, Retro-Atmosphäre der 80er. |

**Inspiration:** Group-B-Rallyevideos (80er), WRC-Spiele (Fahrgefühl, Sim-Anspruch). Eurobeat als optionaler Soundtrack.

## 3. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele (Version 1)**
- Ein Fahrgefühl, das sich am Gamepad präzise und gewichtig anfühlt
- Zwei Spielmodi: Zeitjagd und Rallye
- Fahrzeugschaden, der das Fahrverhalten spürbar verändert
- Lokale Bestenliste unter gleichen Bedingungen für alle

**Nicht-Ziele (Version 1)**
- Karrieremodus, Freischaltungen, mehrere Autos (später, siehe Roadmap)
- Online-Bestenliste, freiwillig (siehe Abschnitt 9)
- Mehrspieler auf der Strecke, Gegner-KI
- Fahrzeug-Setup oder Tuning
- Echte Autos, Marken oder Lizenzmusik

**Anti-Ziele (Vorschlag des Designers)**: Das Spiel ist gescheitert, wenn…
- …sich die Steuerung schwammig oder zufällig anfühlt. Fehler müssen immer nachvollziehbar sein.
- …Driften entweder von selbst passiert (zu arcadig) oder ohne Simulationserfahrung unmöglich ist (zu simulationslastig).
- …ein einzelner Fehler die ganze Rallye ruiniert und das Weiterfahren sinnlos wird.
- …man mehr Zeit in Menüs verbringt als auf der Strecke.

## 4. Gameplay

### 4.1 Core Loop

```
Etappe wählen → Start-Countdown → Fahren (Kurven, Drifts, Risiko)
     ↑                                         ↓
 Neuer Versuch / nächste Etappe  ←  Ziel: Zeit, Schaden, Bestenliste
```

### 4.2 Fahrmodell: Sim-Arcade

- **Echtes Gewicht:** Das Auto hat spürbare Masse, Schwung und Gewichtsverlagerung beim Bremsen, Beschleunigen und Einlenken.
- **Vereinfachte Physik:** Reifen und Fahrwerk sind nicht vollständig simuliert. Kleine Fehler werden verziehen, große nicht.
- **Gas zieht um die Kurve:** Wer quer steht und Gas gibt, wird zur Fahrzeugnase hin gezogen, statt geradeaus weiterzurutschen.
- **Driften ist der schnellere Weg (gebaut):** Wer eine Kurve sauber quer fährt, ist schneller durch als ohne Drift: Das Auto zieht mit Gas um die Kurve, und der Turbo bleibt unter Druck und schiebt am Kurvenausgang bis zu 1,8 s leicht nach. Der Gewinn kommt aus dem Drehen, nicht aus Extra-Tempo: Quer stehende Räder bringen weniger Antrieb auf die Straße, in langsamen Kehren deutlich weniger. Wer aneckt, verliert den Schub. Punkte gibt es dafür nicht, der Lohn ist die Zeit. Schlangenlinien auf der Geraden bringen nichts.
- **Drift muss gehalten werden:** Ein Drift entsteht durch Einlenken, Gewichtsverlagerung oder Handbremse und wird mit Gas und Gegenlenken kontrolliert.
- **Untergründe fühlen sich unterschiedlich an:**
  - *Matsch:* träge, rutscht weit, das Auto „schwimmt“
  - *Schnee:* wenig Grip, präzise Gasdosierung nötig
  - *Schotter/Asphalt-Abschnitte* (optional): mehr Grip als Kontrast
- **Fahrhilfen-Regler (gebaut):** Lenkhilfe und Traktionskontrolle, jeweils aus / leicht / mittel / stark. „Leicht“ ist der Standard und das abgestimmte Fahrgefühl. Die Lenkhilfe fängt ein ausbrechendes Heck ab, die Traktionskontrolle nimmt ab „mittel“ Gas weg, wenn das Heck kommt; Handbremsdrifts bleiben möglich. Zeiten mit Fahrhilfen zählen gleich, werden aber in der Bestenliste mit einem H markiert. Es zählt die stärkste Hilfe seit dem Start.

### 4.3 Steuerung

| Aktion | Gamepad | Tastatur |
|---|---|---|
| Lenken | Linker Stick (analog) | A / D oder Pfeiltasten |
| Gas | Rechter Trigger (analog) | W / ↑ |
| Bremse / Rückwärts | Linker Trigger (analog) | S / ↓ |
| Handbremse | X (PS) / A (Xbox) | Leertaste |
| Kamera wechseln | Y / Dreieck | C |
| Playlist wechseln | Steuerkreuz links / rechts | M |
| Lied wechseln | Steuerkreuz hoch / runter | N |
| Zurücksetzen auf Strecke | Select / Back | R |
| Pause | Start | Esc |

- **Gamepad zuerst:** Das Fahrgefühl wird auf analoges Lenken und Gas abgestimmt.
- **Vibration:** Untergrund, Treffer, Schaden, Motor am Drehzahllimit.
- **PS5-Controller (DualSense)** wird voll unterstützt (Referenz-Controller):
  - *Vibration:* feines Rauschen je Untergrund und Tempo, Drift, stotternder Drehzahlbegrenzer, harte Stöße bei Treffern
  - *Lightbar:* zeigt die Drehzahl (Orange → Gelb → Rot), blinkt weiß als Schaltblitz
  - *Adaptive Trigger (gebaut):* Gas mit leichtem, gleichmäßigem Widerstand, die Bremse wird nach hinten schwerer und pulsiert an der Haftgrenze wie bei ABS. Bei Totalschaden wird das Gas locker. Vier Stufen unter Optionen, Steuerung (Grundeinstellung: leicht), dort lässt es sich gleich ausprobieren. Godot kann das nicht selbst, deshalb hilft ein kleines Programm
  - *Gyrosensor/Touchpad:* vorhanden, im Moment ungenutzt
- **Tastatur:** Lenkeingaben laufen weich an und aus, damit kontrolliertes Driften möglich bleibt.
- **Tastenbelegung frei änderbar (gebaut):** Optionen, Steuerung. Je Aktion eine Taste und ein Knopf; ist etwas schon vergeben, tauschen die beiden Aktionen. Die Knöpfe heißen wie auf dem angeschlossenen Controller (PlayStation oder Xbox)

### 4.4 Fahrzeugschaden

Treffer (Bäume, Felsen, Zäune, Überschläge) beschädigen das Auto. Der Schaden **bleibt für den Rest der Etappe** und im Rallye-Modus auch darüber hinaus (siehe 5.2).

| Bereich | Auswirkung beim Fahren | Sichtbar |
|---|---|---|
| Lenkung | Auto zieht zu einer Seite | schiefes Rad |
| Motor | weniger Leistung, Aussetzer | Qualm aus der Motorhaube |
| Federung | schwammig, unruhig über Bodenwellen | tiefergelegte, schiefe Karosserie |
| Getriebe (optional) | langsamere Schaltvorgänge | – |
| Karosserie | rein optisch | Pixel-Dellen, gesprungene Scheibe, fehlender Scheinwerfer |

- **Kein Totalschaden** im Standardspiel: Man kann immer ins Ziel humpeln.
- **Hardcore (gebaut, nur Rallye):** Ist Motor, Lenkung oder Federung ganz kaputt, bleibt das Auto liegen und die Rallye ist vorbei (siehe 5.2).
- **Bäume und Masten:** Nach einem Treffer rutscht man mit Gas daran vorbei; beim Rangieren an derselben Stelle gibt es keinen neuen Schaden.
- **Fahnentore (gebaut):** An den engsten Kehren stehen zwei hohe Fahnen, mindestens zwei Tore je Strecke, auch im Daily. Wer innen abkürzt, landet mit 5 s Strafe wieder vor dem Tor. Außen vorbeirutschen ist erlaubt. Mehr Tore gibt es nur, wo sich quer durchs Gelände mehr als 60 m sparen ließen
- **Zurücksetzen:** Wer feststeckt, wird auf die Strecke gesetzt und bekommt eine Zeitstrafe (Vorschlag: 5 s).

### 4.5 Beifahrer (Pacenotes)

Der Beifahrer sagt kommende Kurven an, zum Beispiel „Links 3, eng, über Kuppe!“. Kurvenstärke von 1 (sehr eng) bis 6 (fast gerade), dazu Zusätze wie *eng*, *öffnet*, *Kuppe*, *nicht schneiden*.

Einstellbar in den Optionen unter Beifahrer (gebaut):
- **Funk-Brabbeln:** keine echte Sprache, sondern unverständliche Retro-Sprechlaute durch ein 80er-Funkgerät (prozedural erzeugt). Rhythmus folgt der Ansage, Dringlichkeit ist hörbar (Haarnadel/Abzweig höher und schneller, Kuppe steigend). Entscheidung nach Test: Computerstimme (Windows-Sprachausgabe) klang zu schlecht.
- **Symbole:** Pixel-Pfeile mit Kurvenstärke oben am Bildschirm
- **Beides** (Standard)
- **Aus:** für Spieler, die Strecken auswendig lernen wollen

### 4.6 Kamera

- **Verfolgerkamera** hinter dem Auto (Standard)
- **Motorhaube**
- **Cockpit:** jedes Auto hat seinen eigenen Innenraum, Bilder in `docs/bilder/cockpit/gebaut_alle.png`
  - **Kessler B8:** Straßensportler der 80er mit weißem Überrollkäfig: rote Nähte, orange Uhren, Kassettenradio, Würfel am Spiegel. Das Armaturenbrett ist ein durchgehender Schwung von Tür zu Tür, Uhren, runde Lüfter und Schalter sind darin eingelassen. Entwürfe in `docs/bilder/cockpit/`
  - **Marena 130 S:** Slalom-Umbau. Nacktes weißes Blech, blauer Käfig, großer Drehzahlmesser, Schaltlampen, Fensternetz, Medaille am Spiegel
  - **Warneck 624:** Schaltzentrale. Kantig und dunkel, Mittelkonsole zum Fahrer gedreht, Bordcomputer mit Uhrzeit und Außentemperatur, kleine Uhren, Autotelefon, Duftkrone
  - **Corvara M37:** Rennwagen mit Straßenzulassung. Leder, weiße Uhren und goldener Luchs auf dem Brett, dazu Alublech, gelber Käfig, Schaltlampen und Kippschalter
  - **Skarvik 770 T:** Familienkombi mit Käfig. Schiefergraues Brett mit grünen Nähten, große Drehregler, Thermoskanne, Schneebürste, Kinderzeichnung auf der Klappe, Elch mit Wackelkopf
  - **Kazami GT28:** Straßentuner der Neunziger. Schwarz und Lila mit pinkem Käfig, Zusatzuhren im Schwung, Ladedruck an der Säule, Schaltlampen, Turbotimer, tanzende Balken zur Musik, Papierkranich am Spiegel
  - **Zagora T5:** Dakar. Navi mit der Strecke, Roadbook, Kompass, Wegmesser, Sand auf dem Brett. In der freien Fahrt zeigen Navi und Roadbook die nächsten Wegpunkte
  - **Innenraum wählbar (gebaut):** Aus den übrigen Entwürfen sind 13 weitere Innenräume geworden, je Auto ein bis drei. In der Garage beim Aussehen, mit Vorschaubild, je 600 (der eigene kostet nichts). Der gewählte Raum gilt auch in Zeitjagd und Rallye
  - **Lebendig:** Lenkrad und Hände gehen mit, die rechte Hand schaltet und zieht die Handbremse. Drehzahl, Gang, Tempo und Ladedruck stehen auf den Uhren im Auto, dafür verschwinden sie aus dem HUD. Der Rückspiegel ist echt, das Radio zeigt Playlist und Lied, der Beifahrer hat die nächsten Ansagen auf dem Block. Bei Regen und Schnee sammeln sich Tropfen, und die Wischer laufen; bei starkem Schaden reißt die Scheibe
  - Der in der Garage gewählte Tacho färbt auch die Uhren im Auto
  - Der Kopf federt leicht mit, gleicht Nicken und Wanken etwas aus und schaut im Drift dorthin, wo es hingeht
- Das Spiel merkt sich die zuletzt gewählte Kamera

## 5. Spielmodi

### 5.1 Zeitjagd (Einzeletappe)

- **Kategorien (gebaut):** Klassiker (sieben Strecken, jedes Wetter) sowie Heimat, Küste, Gebirge, Norden und Wüste mit allen 126 Strecken der Karriere, sortiert nach Rallyes. Dort gibt es nur das Wetter, das die Karriere vorsieht. Alles ist von Anfang an offen
- Alle fahren den Kessler B8. Auf den Karriere-Strecken sind für alle dieselben, jeweils besten Reifen drauf, sonst käme er auf Eis und im Tiefsand kaum voran
- Eine Etappe, frisches Auto, beliebig viele Versuche
- Sofortiger Neustart per Tastendruck
- **Ghost-Auto** der eigenen Bestzeit (blau)
- **Ghosts anderer Spieler (gebaut):** Wer online angemeldet ist, fährt gegen bis zu drei andere aus der Online-Bestenliste, jeder in eigener Farbe. Nur der nächste vor einem trägt seinen Namen über dem Auto, die anderen einen kleinen Pfeil; links unter der Zeit stehen alle mit ihrem Abstand in Sekunden. Es sind die nächsten vor der eigenen Bestzeit, damit immer jemand in Reichweite ist. Unter Optionen, Bild wählbar: aus, nur der eigene, Gegner. Gilt auch fürs Daily
- Schaden zählt nur für den aktuellen Lauf
- Ergebnis: Etappen-Bestzeit für die Bestenliste

### 5.2 Rallye (gebaut)

- Sechs Etappen am Stück, die Zeiten werden addiert, **der Schaden wird mitgenommen**. Feste Reihenfolge, damit Gesamtzeiten vergleichbar sind:

| Nr. | Etappe | Zustand |
|---|---|---|
| 1 | Forstweg | Sommer |
| 2 | Moorpfad | Regen |
| | **Service** | |
| 3 | Seestraße | Winter |
| 4 | Talrunde | Nebel (schwer) |
| | **Service** | |
| 5 | Talfahrt | Winter |
| 6 | Passstraße | Sturm (schwer) |

- **Service direkt nach dem Ziel:** Vor einem Service steht kein Heuballen hinter dem Ziel, die Straße geht gerade weiter. Nach rund 160 m hält man im Teamzelt an, ohne neu zu starten; Entfernung und Hinweis stehen groß im Bild. Schaden auf dem Weg zählt mit, Zurücksetzen kostet hier nichts. Wer im Service aufhört, macht später im Zelt weiter
- **Service-Halt:** 12 Minuten, die man frei auf die Teile verteilt. Ein ganz kaputtes Teil braucht: Motor 18, Lenkung 14, Federung 14, Karosserie 6 Minuten. Jede Minute repariert ihren Anteil, Teile lassen sich also auch nur halb richten. Überziehen geht nicht: Sind Motor und Lenkung beide kaputt, bleibt etwas übrig. Kern-Entscheidung: *Was repariere ich, und womit fahre ich weiter?*
- **Reparatur-Szene:** Das Auto fährt auf einer Scherenbühne im Zeltboden hoch. Für den Motor klappt die echte Haube auf, darunter hat jedes Auto seinen eigenen Motor (Vier-, Fünf- und Sechszylinder mit Turbo, V8 hinten beim Corvara und offen beim Zagora)
- **Reparatur als Zeitraffer** (überspringbar): Auto auf Böcke, Räder ab oder Haube auf, Funken, Ausbeulen, dann der Zwischenstand
- **Jede Etappe zählt beim ersten Versuch:** kein Neustart. Zurücksetzen auf die Strecke geht und kostet Strafzeit
- **Zwischenstand** nach jeder Etappe (vor einem Service erst nach der Reparatur): Etappenzeiten, Gesamtzeit, Abstand zur eigenen besten Rallye
- **Speichern:** Zwischen den Etappen kann man aufhören und später weiterfahren. Wer mitten in einer Etappe abbricht, hat aufgegeben
- Eigene Bestenliste mit der Gesamtzeit; Zeitjagd-Zeiten und Ghosts bleiben unberührt, in der Rallye fährt kein Ghost mit
- **Zufalls-Rallye (gebaut):** Aus einer Nummer von 1 bis 9999 entstehen sechs Etappen, abwechselnd eine frisch erzeugte Strecke und eine aus drei verschiedenen Regionen der Karriere, jede mit eigenem Wetter. Dieselbe Nummer ergibt überall dieselbe Rallye, man kann sie also weitersagen. Statt einer Bestenliste fahren die elf Gegner der Karriere mit, nach jeder Etappe steht der Platz auf der Tafel
- **Hardcore (gebaut):** Regeln für beide Arten. Treffer machen 30 % mehr Schaden, Zurücksetzen kostet 10 statt 5 Sekunden, und Totalschaden beendet die Rallye. Die feste Rallye hat dafür eine eigene Bestenliste

### 5.3 Daily (gebaut)

- Jeden Tag eine neue, automatisch erzeugte Etappe von 2,5 bis 3,3 km. Das Datum bestimmt Verlauf, Landschaft, Wetter und Namen: Am selben Tag bekommen alle dieselbe Strecke, auch ohne Internet. Um Mitternacht kommt die nächste
- Bausteine: Dorfstraße, Abzweig, Schotter, Matsch, Haarnadeln, Kuppen, Sprünge, Bachfurt, See. Etwa jeder vierte Tag ist eine Bergstrecke mit Kehren, bergauf oder bergab
- Der Generator verwirft Verläufe, die sich zu nahe kommen, zu steil oder zu eng sind, und würfelt neu
- Wetter: meist Winter, Sommer oder Regen; Nebel oder Sturm etwa an jedem sechsten Tag
- Beliebig viele Versuche mit Ghost der Bestzeit. Die Zeit des **allerersten Versuchs** wird extra festgehalten; wer ihn abbricht, hat „nicht im Ziel“ stehen
- Jeder Tag hat eine eigene Bestenliste, vergangene Tage kann man dort durchblättern. Fahren kann man nur die Strecke von heute; Ghosts vergangener Tage werden gelöscht
- Zeiten hängen an der Version des Generators, damit ein Update keine alten Zeiten verfälscht
- Wer online mitmacht, steht auch dort in der Tagesliste: Alle fahren dieselbe Strecke

### 5.4 Karriere (gebaut, alle fünf Regionen)

Vom Neuling auf der Dorfrallye bis zum Wüstenmarathon. Ruf öffnet neue Regionen, Geld hält das Auto am Laufen und macht es besser. Ein Unfall soll wehtun, aber nie die Karriere beenden.

**Weltkarte: 5 Regionen, 30 Rallyes**

| Ruf | Region | Rallyes | Etappen je Rallye | Bedingungen |
|---|---|---|---|---|
| 1 | Heimat (lokal) | 7 | 3 | Wald, Schotter, Landstraße |
| 2 | Küste (regional, gebaut) | 7 | 3 | Klippen, Sand, Pflaster, Bohlen, Damm; Seitenwind, Nebel, Nacht im Hafen |
| 3 | Gebirge (national, gebaut) | 6 | 4 bis 5 | Pässe, Abhänge, Tunnel, Viadukte, Staumauer, Steinbruch; anderes Wetter je Etappe, oben Schnee |
| 4 | Norden (international, gebaut) | 5 | 5 bis 6 | Zugefrorene Seen, Taiga, Gletscher mit Eishöhle, Dorf, Schneewände, Lavafeld; klar, Abend, Schneetreiben, Nacht mit Polarlicht |
| 5 | Wüste (Marathon, gebaut) | 5 | 6 bis 8 | Dünenmeer, Canyon, Salzsee, Oasen und Lehmdörfer, Ruinen, Biwak; Hitze, Abendrot, Sternnacht, Sandsturm. Kein Schnee |

- Alle normalen Rallyes einer Region sind sofort offen. Für den nächsten Ruf reichen etwa vier gute Ergebnisse
- Jede Region hat ein Finale, das sich nach ein paar guten Ergebnissen öffnet. Das letzte ist der Wüstenmarathon im Dakar-Stil: längere Etappen, offenes Gelände, Wegpunkte statt Straße
- Alte Rallyes bleiben offen
- Karriere-Etappen sind etwa 5 km lang (rund 3 Minuten). Zwei bis drei besondere Strecken je Region werden von Hand gestaltet, die übrigen baut der Generator aus dem Daily mit festen Startwerten. Jede Rallye behält ihre Strecken, damit man sie lernen kann
- Alle Karriere-Strecken gibt es auch in der Zeitjagd. Die alten Strecken und ihre Bestzeiten bleiben unverändert

**Ablauf einer Rallye**
1. **Kalender:** Weltkarte, Region öffnen, Rallye wählen (Preisgeld, Startgeld, Etappen, Untergrund, Wetter)
2. **Anmeldung:** Auto und Sponsor wählen; der Sponsor klebt auf der Tür und zahlt für ein Ziel, je schwerer, desto mehr
3. **Probefahrt:** freiwillig, direkt von der Reifenwahl aus. Eine eigene Teststrecke (1,4 km, knapp eine Minute) mit Straße, Schotter, Sprung und Matsch, bei der Vorhersage der ersten Etappe. Kostet nichts, Schaden bleibt nicht. Die Zeiten stehen danach über den Reifen, so lassen sie sich vergleichen
4. **Reifenwahl:** Fahrplan der Rallye, darunter Schotter, Matsch, Asphalt, Spikes. Gilt bis zum nächsten Service; der Wetterbericht kann danebenliegen
5. **Etappen:** wie in der Rallye, dazu Zwischenzeiten gegen den Rivalen
6. **Zwischenstand:** Gesamtstand gegen 11 Fahrer, daneben das Duell mit dem Rivalen
7. **Service:** wie in der Rallye (12 Minuten verteilen), dazu Reifenwechsel
8. **Power Stage:** Die letzte Etappe gibt den drei Schnellsten Extra-Ruf
9. **Siegerehrung, Zeitung, Kassenbon,** dann Garage, je ein Knopfdruck. Auf dem Podest steht das eigene Auto samt Beulen. Die Zeitung druckt ein echtes Foto aus der Rallye: Ein Pressefotograf knipst den heftigsten Einschlag, Sprung und Drift, die Schlagzeile passt dazu

**Regeln**
- Kein Neustart. Wer mitten in der Etappe abbricht, hat aufgegeben; zwischen den Etappen kann man aufhören und später weiterfahren
- Während der Rallye zählt die Zeit im Service, danach das Geld: Was am Ende kaputt ist, repariert man in der Garage oder fährt damit weiter
- Das Konto fällt nie unter null. Notfalls fährt man mit dem Leihwagen kleine Rallyes ohne Startgeld und Reparaturkosten, für weniger Preisgeld
- Ruf-Punkte je Rallye: Sieg 3, Podest 2, bis Platz 6 einer, dazu einer für die ersten drei auf der letzten Etappe. Es zählt das beste Ergebnis je Rallye, damit man nicht immer dieselbe fährt; Geld gibt es jedes Mal
- Ruf verliert man nicht. Schlechte Ergebnisse kosten Geld, aber keinen Fortschritt
- Gegner sind Zeiten und Namen, keine Autos auf der Strecke. Ihre Zeiten stehen fest, sobald die Rallye beginnt, und passen sich nicht heimlich an. Auch sie verlieren Zeit oder fallen aus. Der Rivale begleitet einen durch die Karriere

**Autos und Tuning**
- Sieben Autos, die sich klar verschieden fahren:

| Auto | Region | Preis | Charakter |
|---|---|---|---|
| Marena 130 S (gebaut) | Heimat | Startauto, Leihwagen | klein, leicht, giftig |
| Warneck 624 (gebaut) | Küste | 12.000 | lange Limousine, schiebt von hinten, driftet lang und gutmütig, zieht im Matsch am schlechtesten an |
| Skarvik 770 T (gebaut) | Küste, Gebirge | 20.000 | tiefer Rallye-Kombi mit Allrad: schwer, gutmütig, hält viel aus, stark auf Schnee und Matsch |
| Corvara M37 (gebaut) | Gebirge | 28.000 | flacher Keil mit Mittelmotor, schnell und nervös, geht eher kaputt |
| Kazami GT28 (gebaut) | Gebirge, Norden | 42.000 | JDM-Coupé mit großem Turbo: unten müde, oben viel Druck, will quer fahren |
| Kessler B8 (gebaut) | Norden | 60.000 | Allrad-Monster, das Nonplusultra vor der Wüste |
| Zagora T5 (gebaut) | Wüste | 95.000 | breiter Buggy mit riesigen Rädern, offenem Motor und großem Flügel: stark auf Sand und Matsch, rutscht auf Asphalt früher weg |

- **Namen:** erfundene Marke und Modellcode. Die alten Arbeitsnamen leben im Code, in Dateinamen und in manchen Abschnitten hier weiter: Wiesel = Marena 130 S, Dachs = Warneck 624, Luchs = Corvara M37, Falke = Kessler B8, Skorpion = Zagora T5, Elch = Skarvik 770 T, Kranich = Kazami GT28
- Die Region sagt nur, wann der Preis ungefähr erreichbar ist. Kaufen kann man jedes Auto, sobald das Geld reicht
- Dachs und Luchs haben 20 und 18 Prozent Antrieb vorn. Als reine Hecktriebler kamen sie in Testfahrten im nassen Matsch kaum durch
- Gemessen mit dem Testfahrer (Serie): Der Skarvik liegt auf Asphalt knapp vor dem Warneck und auf losem Boden etwa beim Corvara, der Kazami zwischen Corvara und Kessler. Entwürfe in `docs/bilder/karriere/autos/`
- Schon das Startauto muss Spaß machen und darf sich nicht lahm anfühlen
- Teile in je drei Stufen: Motor, Turbo, Getriebe, Fahrwerk, Bremsen, Reifen. Bessere Stufen haben auch Nachteile (mehr Turbo = größeres Loch)
- Optik einzeln je Teil: acht Lackdesigns mit frei wählbarer Wagen- und Zweitfarbe, sieben Felgen mit eigener Farbe, Flügel, Dachaufbauten, Lampen, dazu neun Tachos (Flammen, Carbon, Digital, Neon und mehr). Kostet wenig, bringt keine Leistung
- Zeitjagd, Rallye, Daily und Bestenliste fährt man immer mit dem Falken im Serienzustand, damit die Bedingungen gleich bleiben. Karrierezeiten zählen dort nicht

**Oberfläche** (Skizzen in `docs/bilder/karriere/`)

| Seite | Gewählt |
|---|---|
| Kalender | Weltkarte mit Regionen, darin Karte je Region |
| Anmeldung | Auto im Mittelpunkt, Auswahl im Streifen darunter |
| Reifenwahl | Fahrplan mit Reifen darunter |
| Zwischenzeit | klein am Streckenbalken, verdeckt die Mitte nicht |
| Zwischenstand | Liste neben dem Auto mit Rivalen-Duell |
| Siegerehrung | Podest mit den drei besten Autos in 3D |
| Zeitung | Ausschnitt in der Garage, dazu der Ruf |
| Abrechnung | Kassenbon |
| Garage | Teile direkt am Auto, dort auch die Reparatur |
| Optik | jedes Teil einzeln am Auto |

**Bauschritte**
1. **Kern (gebaut):** Ruf, Geld, Gegnerzeiten, Leihwagen-Regel und drei kleine Rallyes (Birkental, Seeufer, Ackersprint), vorerst mit dem Falken, die Werkstatt als einfache Liste. Danach prüfen, ob es Spaß macht
2. **Garage (gebaut):** Reparatur am Auto, Tuning, Optik, Startauto, Reifenwahl, Probefahrt, Podest, Zeitung, alle sieben Rallyes der Heimat. Der Heimatpokal öffnet nach drei Podestplätzen; Schlossberg und Heimatring sind eigens entworfen
3. **Regionen und Wüste:** Küste (gebaut), Gebirge (gebaut), Norden (gebaut), Wüste (gebaut); die Strecken auch in der Zeitjagd (gebaut)
   - **Küste**, ab Ruf 2: Kap Finster (Klippe, Seitenwind), Klippenweg (Kehren am Abgrund), Hafennacht (nasses Pflaster im Dunkeln), Teufelsmoor (Bohlen, Matsch, Nebel), Strandlauf (Sand, Damm), Dünenjagd (Sand, Sprünge) und das Finale Küstenpokal mit dem Damm bei Flut und zwei Runden im Hafen
   - Neue Untergründe: Sand (weich, bremst), Kopfsteinpflaster (trocken griffig, nass glatt), Holzbohlen (nass sehr glatt)
   - Wer ins Meer fällt, wird nach einem Moment zurückgesetzt und bekommt 5 s Strafe. Am Damm schlagen an festen Stellen Wellen über die Straße, dort sind die Reifen danach nass
   - Preise 6.500 bis 15.000, das Feld fährt etwas schneller als in der Heimat
   - **Gebirge**, ab Ruf 3: Almabtrieb (Wiesen, zum Anfangen), Staudamm (am See entlang, Stollen, über die Staumauer), Steinbruch (Kipper, Kuppen, Brocken), Wolfsklamm (Schlucht, Viadukte, Tunnel), Passjagd (fünf Etappen von Sommer bis Schnee) und das Finale Gipfelpokal mit dem Königspass und der Talsperre bei Nacht
   - Wer in den Abgrund fällt, wird wie am Meer zurückgesetzt und bekommt 5 s Strafe. Steinschlag liegt immer an denselben Stellen am Fahrbahnrand, ein Schild warnt davor. Im Tunnel gibt es weder Regen noch Wind, dafür hallt der Motor
   - Jede Etappe hat anderes Wetter. Oben am Berg kann ganz Schnee liegen, dort lohnen sich Spikes
   - Preise 11.000 bis 26.000, das Feld fährt noch etwas schneller, der Rivale im Falken
   - **Norden**, ab Ruf 4 (Karte: Seenplatte, Skizzen in `docs/bilder/karriere/norden/`): Eisangler (zum Einfahren), Polarlicht (alles bei Nacht), Eissee (blankes Eis und Gletscher), Schneesturm (Schneewände und Vulkan) und das Finale Nordpokal mit sechs Etappen, darunter die Eisrunde (zwei Runden auf dem See unter dem Polarlicht) und Feuer und Eis (See, Schneewände, Lavafeld)
   - Neue Untergründe: blankes Eis (ohne Spikes sehr glatt, mit Spikes fast wie Schnee) und Lava-Asche (wie feiner Schotter, dort greifen Spikes schlecht). So bleibt die Reifenwahl eine Entscheidung. Neben der Straße liegt Tiefschnee
   - Preise 17.000 bis 38.000, die Schnellsten fahren Falken
   - **Wüste**, ab Ruf 5 (Karte: Große Durchquerung, Skizzen in `docs/bilder/karriere/wueste/`): Oasentour (Palmen und Lehmdörfer, zum Einfahren), Roter Fels (Schluchten und Felsbögen), Salzsee (Vollgas), Sandsturm (Dünen und die versunkene Stadt mit Sphinx) und das Finale Wüstenmarathon mit acht Etappen
   - Neue Untergründe: Piste (fester Sand, wie Schotter), Fels (griffig, dort lohnen sich Asphaltreifen), Salz (glatt und schnell) und Tiefsand neben der Straße (bremst stark, am besten mit Matschreifen)
   - **Freie Fahrt** (vorletzte Etappe des Marathons, 9 km): keine Straße, acht Wegpunkte der Reihe nach, ein Pfeil im Stil der Beifahrer-Symbole zeigt Richtung, Nummer und Entfernung (Grün = genau drauf, Rot = falsche Richtung). Der feste Sand macht zwischen den Dünen Bögen; geradeaus über die Kämme ist es kürzer und zwei bis drei Sekunden schneller, wenn man es sauber trifft, sonst kippt man um. Das Ziel zählt erst mit allen Wegpunkten. Zurücksetzen bringt an die Stelle von vor zwei Sekunden
   - **Nacht und Sturm** (letzte Etappe): Start im Dunkeln unter Sternen, nach zwei Dritteln geht die Sonne auf und der Sandsturm kommt
   - Preise 24.000 bis 60.000, der Rivale fährt einen schwarzen Skorpion
4. **Finale (gebaut):** Skorpion und Wüstenmarathon

**Größte Risiken:** Jedes neue Auto braucht eigenen Feinschliff am Fahrverhalten, und ob Gegnerzeiten und Preise passen, zeigen erst Playtests. Neue Zeitjagd-Strecken muss auch der Server der Bestenliste kennen.

**Bewusst nicht dabei:** Mitarbeiter verwalten, Funkgespräche, herumlaufende Figuren, Online-Karriere

### 5.5 Drift (gebaut, drei Strecken)

- Eigener Punkt im Hauptmenü. Zwei Runden auf einer Rennstrecke, gezählt werden Punkte statt Zeit. Alle fahren dasselbe Auto, den **Warneck D36**: Coupé mit Breitbau und Class-2-Spoiler, reiner Heckantrieb, viel Lenkwinkel, eigener Innenraum ohne Beifahrer, Reifenqualm und schwarze Spuren. In der Garage der Karriere steht es nicht
- **Punkte:** Tempo mal Winkel, solange das Auto quer steht. **Gelbes Feld** außen am Kurvenausgang: doppelt, solange das Heck darin ist. **Kegel** innen am Scheitel: 150 oder 300 extra, je nachdem wie nah die Nase daran vorbeizieht
- **Kette:** Jede Kurve im selben Drift erhöht den Faktor, bis mal 5. Beim Umsetzen darf es 1,3 Sekunden geradeaus gehen. Danach kommen die Punkte aufs Konto, mit SAUBER!, STARK! (ab 800) oder IRRE! (ab 2.500); wer anschlägt, abfliegt oder zurücksetzt, verliert den laufenden Drift. Kein Schaden, keine Strafzeit
- **Überdrehen kostet keine Punkte:** Der laufende Drift wird ausgezahlt, nur der Faktor ist weg. Das gilt auch, wenn der Dreher in den Reifen oder neben der Strecke endet. Wer das Auto noch abfängt, behält alles
- **360:** Einmal ganz herum bringt 500 Punkte extra, der Drift läuft mit seinem Faktor weiter. Auch über den Grasrand. Der nächste zählt erst 80 m weiter
- Am Ende Note von D bis S, bester Drift, getroffene Zonen und Scheitel, dazu die eigenen besten Läufe
- **Online (gebaut):** Der beste Lauf je Strecke geht in die Online-Bestenliste, mit Punkten und Note
- **Kreiseln auf der Stelle:** Drift zählt nur, solange es auf der Strecke vorangeht. Der Vorrat von 60 m reicht für jeden 360, danach heißt es FAHR WEITER. Verloren geht nichts
- **Kirschblütenpass** (gebaut): 1,3 km, 18 Kurven, 13 Zonen, 10,5 m breit, rund 20 m Höhenunterschied. Wunsch: keine lange Gerade, damit man den Drift halten kann. Deshalb ist die Startgerade nur 26 m lang, und nirgends geht es länger als 34 m praktisch geradeaus. Abendrot, Kirschbäume, Torii-Tore, Lampions, Pagode, Tribünen, Vulkan am Horizont
- **Klassischer Rundkurs** (gebaut, leicht): 1,4 km, 16 Kurven, 12 Zonen, 13 m breit. Sonnig, mit Kiesbetten vor den Reifen, Boxengebäude, Fahrerlager, Tribünen, zwei Bögen in Reifenform und Heißluftballons
- **Hafenring bei Nacht** (gebaut, mittel): 1,15 km, 15 Kurven, 13 Zonen, 14 m breit. Betonmauern auf beiden Seiten, Flutlicht, Containerstapel, Verladekräne, Frachter am Kai, Lichter der Stadt
- Ausgewählt wird mit links und rechts auf der Drift-Seite, mit kleiner Karte und eigener Rekordliste je Strecke. Die Notengrenzen wachsen mit der Länge der Runde. Auf keiner Strecke geht es länger als 34 bis 42 m praktisch geradeaus
- **Punkteanzeige:** Zähler (Entwurf A aus `docs/bilder/drift/anzeige.png`): laufende Punkte groß in der Mitte, daneben der Faktor, darunter die Restzeit beim Umsetzen
- **Fahrgefühl:** schnelles Driften ist sauber und stabil, so soll es bleiben. Langsam in Kurven war das Auto wacklig, dort sind Lenkung und Heck jetzt ruhiger
- Offen: Notengrenzen nach echten Runden

## 6. Inhalte (Version 1)

### 6.1 Auto

- **Kessler B8** (Falke): ein fiktives Auto im Stil der Group-B-Monster der 80er: kantige Karosserie, riesiger Heckflügel, Turbo-Zischen, Fehlzündungen, Flammen aus dem Auspuff
- Aussehen: klobig mit klaren Konturen, Rot mit gelben Streifen, Verbreiterungen in Wagenfarbe, vier runde Zusatzscheinwerfer, goldene Fünfspeichenfelgen, Startnummer 8
- Lackierung: Rot/Gelb ist gesetzt. Ideen für später, z. B. als Freischaltung im Karriere-Modus: Weiß/Rot/Gelb, Blau/Gelb (Achtung: Ghost ist auch blau), Schwarz/Gold, Gelb/Schwarz, Grün/Weiß mit Orange
- Keine echten Modelle oder Marken
- Alle Spieler fahren dasselbe Auto, damit die Bedingungen gleich sind

### 6.2 Schauplätze und Etappen

| Schauplatz | Untergrund | Charakter | Etappen |
|---|---|---|---|
| **Matschwald** | Matsch, nasser Schotter | enge Waldwege, Bäume dicht an der Strecke, Pfützen | 3 |
| **Schneepass** | Schnee, Eis | Serpentinen, Schneewände, Abgründe | 3 |

- Etappenlänge: **2–4 Minuten**
- **Forstweg** (gebaut, Matschwald, 3,0 km, gut 2 Minuten): Start im verschneiten Dorf, Kuppe, Abzweig auf den Feldweg, Schotter mit Sprung, Matschkehren mit Haarnadel, Vollgas über Wiesen ins Zieldorf. Die Teststrecke bleibt daneben wählbar
- **Landschaft bis zum Horizont:** Eine Strecke soll sich wie ein echter Ort anfühlen, nicht wie ein Ausschnitt. Berge in der Ferne, dichter Wald mit hohen Bäumen, Häuser, Weiden und Holzstapel; nirgends ist ein Rand der Welt zu sehen
- **Talrunde** (gebaut, Matschwald, 3,2 km, gut 2 Minuten): schnelle lange Bögen auf der verschneiten Straße, Kuppe, Abzweig ins Tal, Waldslalom, Matsch mit Bachfurt, Sprung mit Blick auf den See, zurück auf die Straße ins Dorf
- **Passstraße** (gebaut, Schneepass, 3,3 km, rund 2:30 Minuten): Bergdorf, fünf Rampen mit vier Kehren den Hang hinauf, Sprung auf der Passhöhe (89 m über dem Start), am Abgrund entlang bergab, Abzweig in den Bergwald, enge Matschkehren, Almwiesen ins Ziel. Leitplanken immer auf der Talseite
- **Moorpfad** (gebaut, Matschwald, 2,9 km, knapp 2:30 Minuten): früher Abzweig, Birkenwald mit Sprung, viel tiefer Matsch mit Bachfurt, am Moorsee entlang in die Haarnadel, trockener Rücken mit zweitem Sprung
- **Seestraße** (gebaut, 3,0 km, gut 2 Minuten): die schnelle Strecke. Lange Bögen am See entlang, Abkürzung auf Schotter über einen Hügel, zurück auf die Landstraße und Vollgas ins Dorf
- **Talfahrt** (gebaut, Schneepass, 2,9 km, gut 2 Minuten): Start im Bergdorf auf 96 m, lange schnelle Rampen und drei Kehren hinunter, Bergwald mit Sprung, Matschkehren am Hangfuß
- **Zustände** (gebaut): Jede Etappe gibt es im Winter (Schnee auf der Landstraße), im Sommer (trockener Asphalt, mehr Grip) und im Regen (nasser Asphalt, alles rutschiger, trüber Himmel). Der Verlauf bleibt gleich. Weitere Zustände (z. B. Nacht, Herbst) sind möglich
- **Schwere Verhältnisse** (im Menü rot als „schwer“ gekennzeichnet):
  - **Licht** (gebaut): Bei Regen, Nebel und Sturm ist es düster, das Auto fährt mit Scheinwerfern. Aus jeder Lampe kommt ein eigener weicher Strahl, im Nebel deutlicher als in klarer Nacht. Kaputte Zusatzlampen kosten Licht
  - **Nebel** (gebaut): nach knapp 60 m ist alles weg, Straße feucht wie im Regen. Der Beifahrer zeigt die Kurven früher an
  - **Sturm** (gebaut): Schneetreiben, nach gut 65 m ist alles weg, alles zugeschneit, weniger Grip als im Winter. Böen drücken das Auto spürbar zur Seite, auf der Passhöhe am stärksten. Verwehungen ragen von einer Seite in die Fahrbahn, daneben bleibt eine freie Spur. Böen und Verwehungen liegen immer an denselben Stellen, damit Zeiten vergleichbar sind
  - **Wetterwechsel (gebaut):** *Gewitter* beginnt im Sonnenschein, dann zieht es zu, blitzt und schüttet; die Straße wird nass. *Schneefront* (schwer) beginnt trocken, dann treibt Schnee und deckt alles zu. Umgeschlagen wird auf gut 400 m, immer an derselben Stelle der Strecke, damit Zeiten vergleichbar sind. Grip, Boden, Himmel, Scheinwerfer und Wischer gehen gemeinsam mit. Gibt es auf den Klassikern der Zeitjagd und in der Zufalls-Rallye, nicht im Daily
  - **Weitere Ideen:** tiefe Pfützen (Aquaplaning), Glatteis mit einzelnen spiegelnden Eisplatten, Tauwetter mit Schneematsch, Nacht mit Zusatzscheinwerfern
  - Regeln: eigene Bestenliste je Zustand, im Menü als „schwer“ gekennzeichnet, im Daily seltener als die normalen Zustände. Die Sicht darf nie so schlecht sein, dass man ohne Beifahrer-Symbole raten muss
- **Auslauf hinter dem Ziel:** Ein riesiger weicher Heuballen fängt das Auto auf. Er staucht sich, rutscht mit und verursacht keinen Schaden
- **Wasser** platscht beim Durchfahren und macht die Reifen kurz nass (weniger Grip, trocknet auf rund 45 m)
- Jeder Zustand hat eine **eigene Bestenliste** und eigene Ghosts, damit Zeiten vergleichbar sind
- Eine Rallye in Version 1 = alle 6 Etappen

### 6.3 Atmosphäre

- Pixel-Zuschauer am Streckenrand, die im letzten Moment zur Seite springen (reine Kulisse, nicht treffbar)
- Absperrbänder, Strohballen, Streckenposten
- Start und Ziel: Gittertor mit schwarzem Banner und Rallye-Streifen wie im Hauptmenü, am Ziel mit Karokante

## 7. Grafik

- **3D in niedriger Auflösung:** Die Welt wird intern in niedriger Auflösung gerendert und scharfkantig (Nearest-Neighbor) auf die Bildschirmauflösung hochskaliert
- Interne Auflösung wählbar: grob (480x270), mittel (640x360, Standard) oder fein (960x540)
- Straßen bleiben auch weit weg erkennbar: Fahrbahn in der Ferne ruhiger und dunkler, rote Schneestangen im Winter
- Wenige Polygone, grobe Texturen ohne Filterung
- Optional: begrenzte Farbpalette, leichtes Dithering, Wackeln der Vertices im Stil früher 3D-Konsolen
- Partikel als Pixel: Matsch- und Schneefontänen, Funken, Abgasflammen
- Schaden ist am Auto sichtbar (siehe 4.4)

## 8. Audio

- **Motor:** kräftig, leicht übersteuert, Turbo-Pfeifen, Fehlzündungen beim Gaswegnehmen
- **Untergrund:** Matsch, Schnee und Schotter klar unterscheidbar
- **Treffer:** dumpf und spürbar, Schadensgeräusche (klapperndes Blech, stotternder Motor)
- **Beifahrer:** Stimme im Funk-Stil (siehe 4.5)
- **Musik (gebaut):** vier Playlists mit je drei Stücken von rund zwei Minuten

  | Playlist | Klang | Stücke |
  |---|---|---|
  | Nachtfahrt | Synthwave | Nebellicht, Letzte Tankstelle, Mitternachtspass |
  | Pixel | Chiptune, wie aus der alten Konsole | Spielhalle, Bonusrunde, Neuer Rekord |
  | Eurobeat | schnell und bunt | Sutututu, Herz aus Boost, Funkenflug |
  | Vollgas | Eurobeat mit verzerrten Gitarren | Handbremse, Voller Einschlag, Schottergewitter |

  - **AUX (gebaut):** Statt einer Playlist die eigene Musik vom Rechner, zum Beispiel aus Spotify oder dem Browser. Sie läuft im Player weiter, das Spiel zeigt den Titel im Autoradio, dazu den Interpreten in der Einblendung und unter Optionen, und das Steuerkreuz schaltet dort weiter. Wer von AUX wegschaltet, hält den Player an, zurück auf AUX läuft er weiter. Kein Konto, nichts geht ins Internet
  - Bewusst nicht: das Spiel als Lautsprecher in Spotify. Spotifys Entwickler-Regeln schließen Spiele aus, und nachgebaute Empfänger werden gerade abgeschaltet
  - Unter Optionen, Musik hat das Menü und das Fahren je eine eigene Playlist. Grundeinstellung: Nachtfahrt im Menü, beim Fahren **aus** (nur Motor und Beifahrer)
  - Beim Fahren schaltet das Steuerkreuz um, ohne Pause; der Titel steht kurz unten im Bild
  - Alle Stücke sind selbst geschrieben und vollständig im Code berechnet (`tools/music`), ohne fremde Aufnahmen

## 9. Bestenliste

### 9.1 Version 1: lokal

- Gespeichert auf dem eigenen PC
- Pro Etappe (Zeitjagd) und pro Rallye (Gesamtzeit)
- Eintrag: Spielername, Zeit, Datum, Symbol für Fahrhilfen
- Ghost-Daten der Bestzeit werden mitgespeichert
- **Speicherformat von Anfang an online-tauglich:** Zeiten und Ghost-Daten werden so abgelegt, dass sie später unverändert hochgeladen werden können (z. B. JSON mit Etappen-ID, Spielversion, Eingabe-Replay oder Ghost-Spur)

### 9.2 Online

- **Freiwillig:** Ohne Zutun bleibt alles lokal. Wer mitmacht, schaltet es in den Optionen ein
- **Konto mit Nutzername und Passwort:** Der Name gehört dem, der ihn zuerst nimmt. Einmal anmelden genügt, der PC bleibt angemeldet (bis zu fünf PCs je Name). Keine E-Mail; ein vergessenes Passwort setzt der Betreiber des Servers zurück. Der Code zum Aufschreiben aus Testversion 2 war zu umständlich und ist abgelöst. Ein Login über Discord bleibt als spätere Ergänzung möglich
- **Gespeichert werden** Name, Bestzeit je Strecke (mit Strafen und H) und der Ghost der besten Zeiten. Jeder kann seine Daten im Spiel löschen
- **Prüfung:** Der Server rechnet nach, ob Zeit, Strafen und Ghost zusammenpassen (Tempo, Sprünge, gefahrene Länge). Das hält einfache Schummelei ab, keine entschlossenen Fälscher
- Ohne Verbindung wartet die Bestzeit und wird später nachgereicht. Eine Tagesstrecke kann man nur am Tag selbst einreichen (mit etwas Luft für Zeitzonen)
- **Standort:** der eigene VPS, im als Spielwiese reservierten Bereich
- **Rahmenbedingung:** Auf dem VPS laufen bereits andere Dienste. Der Bestenlisten-Dienst muss sie unberührt lassen:
  - eigener Container, isoliert vom Rest
  - harte Grenzen für Arbeitsspeicher, CPU und Speicherplatz
  - kleiner, schlanker Dienst (HTTP-API plus SQLite, ohne fremde Pakete)

## 10. Benutzeroberfläche

**HUD beim Fahren: Rundinstrumente und schwebende Symbole (minimal, Mitte bleibt frei)**
- Oben Mitte: Beifahrer-Symbole ohne Schild, großer Pfeil und Zahl mit dunklem Rand. Die Farbe zeigt, wie eng die Kurve ist (Grün = schnell bis Rot = eng oder gefährlich). Darunter ein Balken, der bis zur Kurve abläuft; die übernächste Kurve klein daneben. Wichtigste Anzeige
- Oben links: Etappenzeit und Live-Abstand zum Ghost der Bestzeit
- Unten rechts: runder Drehzahlmesser mit Gang und Tempo, daneben Ladedruck mit blauer Nadel, die beim Turbo-Flattern zittert
- Rechter Rand: Streckenlinie von Start bis Ziel mit Auto und Ghost
- Unten links: Schadensanzeige (Auto-Silhouette mit farbigen Bereichen), nur wenn etwas beschädigt ist
- Im Ziel: Klapptafel mit durchratternden Ziffern: eigene Zeit, persönliche Bestzeit, Top 5 mit Abstand
- Wählbare Tachos gibt es in der Garage der Karriere; überall sonst bleibt der schwarze
- Eigene Pixelschrift; Weiß und Gelb = normal, Rot = Gefahr, Blau = Turbo und Ghost

**Menüs**
- Hauptmenü: Spielen · Bestenliste · Optionen · Beenden. Schwarze Fläche mit Rallye-Streifen in Rot, Gelb und Weiß, daneben steht das Auto auf der Strecke
- **Spielen** ist ein eigener Bildschirm mit den Modi Karriere, Zeitjagd, Rallye, Daily und Drift, je mit einer Zeile dazu. Beim Wechsel schwenkt die Kamera um das Auto: vorn im Hauptmenü, schräg von hinten bei Spielen, von der Seite bei der Zeitjagd. Wunsch: Das Menü soll nicht gequetscht sein
- Zeitjagd: erst die Kategorie, dann Strecke und Wetter, mit Länge und eigener Bestzeit. L1/R1 oder Q/E wechselt die Kategorie
- Rallye: Art (klassisch oder Zufall mit Nummer), Regeln (normal oder Hardcore), Übersicht der sechs Etappen, Starten oder Weiterfahren; danach Zwischenstand als Tafel; Service als Liste neben dem Auto im Teamzelt
- Daily: Datum, Name, Länge und Wetter der Tagesstrecke, erster Versuch und Bestzeit
- Pause im gleichen Look: Weiter · Neustart · Optionen · Hauptmenü
- Bestenliste im Hauptmenü: große Klapptafel, ausführliche Ansicht mit Namen, Strafen und Fahrhilfen-Symbol, für Mitmacher auch online. Reiter oben für jede Kategorie, Rallye, Daily und Drift (L1/R1 oder Q/E)
- Beim ersten Start fragt das Spiel nach dem Namen für die Bestenliste (bis 11 Zeichen; tippen oder Buchstabenfeld am Controller), später änderbar in den Optionen
- Optionen: Lautstärken, Fahrhilfen, Bild (Fenster, Vollbild im Fenster, Vollbild; Schärfe), Musik, Beifahrer, Steuerung und Name (gebaut)
- Im Hintergrund ist das Spiel stumm; fällt der Controller aus, geht es in die Pause
- Wenig Klicks bis zur Strecke

## 11. Technik

| Thema | Entscheidung |
|---|---|
| Engine | Godot 4 (Vorschlag: kostenlos, gut für kleine 3D-Spiele, Pixel-Look leicht umsetzbar) |
| Plattform | PC (Windows zuerst) |
| Eingabe | Gamepad (XInput/SDL), Tastatur |
| Rendering | Niedrige interne Auflösung, Nearest-Neighbor-Skalierung |
| Physik | Eigenes, vereinfachtes Fahrzeugmodell auf Basis von Godot-Physik |
| Speicherung | Lokale JSON-Dateien (Bestzeiten, Ghosts, Einstellungen) |

**Installer und Updates (gebaut)**
- Installer für Windows mit Inno Setup: `GroupP-Setup.exe`, eigenes Icon und Bild, Eintrag im Startmenü, auf Wunsch auf dem Desktop. Installiert nur für den eigenen Nutzer und braucht so keine Administratorrechte. Beim Deinstallieren bleiben Zeiten und Karriere, außer man löscht sie ausdrücklich mit. Gebaut mit `tools/installer/build.py`. Die ZIP gibt es zusätzlich, Linux bleibt beim Archiv
- **Neue Versionen:** Das Spiel fragt beim Start einmal bei GitHub nach der neuesten. Gibt es eine, steht im Hauptmenü grün „Neue Version“. Ein Druck auf Installieren lädt das Setup, prüft die Datei und startet es; das Spiel geht kurz zu und kommt von selbst wieder. Nie ungefragt und nie während einer Fahrt. Wer aus der ZIP spielt, bekommt das normale Setup, unter Linux öffnet sich die Seite zum Herunterladen
- **Icon (gebaut):** Entwurf A, ein weißes P auf Schwarz mit den Rallye-Streifen aus dem Menü. Alle Entwürfe: `docs/bilder/icon/entwuerfe.png`, gezeichnet von `tools/entwuerfe/icon.gd`
- Zeiten, Einstellungen und Anmeldung liegen außerhalb des Spielordners und bleiben erhalten
- Offen: ob sich eine Signatur lohnt, damit Windows nicht mehr warnt (kostet Geld)

## 12. Roadmap

1. **Prototyp:** ein Auto, eine Teststrecke, Fahrgefühl am Gamepad abstimmen
2. **Vertical Slice:** eine fertige Etappe im Pixel-Look mit Schaden, Beifahrer und Zeitjagd
3. **Version 1:** beide Schauplätze, 6 Etappen, Rallye-Modus mit Service, lokale Bestenliste, Eurobeat-Option
4. **Online:** Bestenliste auf dem VPS (läuft) und Ghosts anderer Spieler (gebaut)
5. **Daily:** täglich erzeugte Etappe mit zufälligem Zustand (Abschnitt 5.3, lokal gebaut)
6. **Karriere:** vier Bauschritte, siehe Abschnitt 5.4
7. **Extras (gebaut):** adaptive Trigger, Hardcore, Zufalls-Rallye, wählbare Innenräume, Wetterwechsel während der Fahrt
8. **Version 1.0:** erste Vollversion nach zehn Testversionen, mit allem, was oben als gebaut markiert ist
9. **Version 1.1:** Scherenbühne und echte Motorräume im Service
10. **Optional:** weitere Schauplätze, Aquaplaning und Glatteis

## 13. Offene Fragen

- Prüfen, ob der Name „Group P“ und die erfundenen Automarken schon vergeben sind (z. B. Steam-Suche)
- Reparaturkosten und Zeitbudget im Service nach Playtests nachstellen
- Höhe der Zeitstrafe beim Zurücksetzen
- Beifahrer-Stimme: selbst eingesprochen oder beauftragt?
- Karriere: Preise, Startgelder und Ruf-Punkte nach Playtests nachstellen

## 14. Entscheidungsprotokoll

**Vom Auftraggeber entschieden**
- Retro-Rallye in 3D gegen die Zeit, pixeliger Look
- Gefühl: aufregend, am Limit, Freude, auf der Strecke geblieben zu sein; Flow und Präzision
- Untergründe: Matsch und Schnee, enge Kurven, Driften
- Fehler führen zu Fahrzeugschaden, der für den Rest der Etappe wirkt
- Zwei Modi: Zeitjagd (Einzeletappe) und Rallye (Schaden über mehrere Etappen)
- Beifahrer als Option: Stimme, Symbole oder beides
- PC mit Gamepad, Tastatur als Alternative
- Bestenliste mit gleichen Bedingungen für alle; Karriere und Freischaltungen später
- Bestenliste zuerst lokal; online später auf dem eigenen VPS
- Online-Anmeldung mit Name und Code statt Konto mit Passwort
- Im Ziel nur eine Klapptafel mit persönlicher Bestzeit; die ausführliche Online-Bestenliste kommt ins Hauptmenü
- Inspiration: Group B, WRC-Spiele; Eurobeat optional beim Fahren
- Fahrmodell: Sim-Arcade mit echtem Gewicht, vereinfachter Physik und Fahrhilfen-Regler
- HUD mit Rundinstrumenten und blauer Turbo-Nadel (statt Digitalcockpit); Beifahrer nur als farbige Symbole ohne Schild, kein Beige
- Strecken in mehreren Zuständen (Winter, Sommer, Regen); Daily mit täglich erzeugter Strecke
- Karriere mit Ruf, Geld, Tuning und Optik, von lokalen Rallyes bis zur Wüste. Geld ist spürbar, aber ohne Pleite dank Leihwagen; Etappen etwa 5 km; viele Rallyes je Ruf-Level; Oberfläche wie in 5.4
- Autos der Karriere: Wiesel, Dachs, Elch (tiefer Kombi, Variante Tourenwagen), Luchs, Kranich (JDM-Coupé wie in der Skizze), Falke als Spitze, danach der Skorpion für die Wüste
- Drift-Auto für den Drift-Modus: Warneck D36 als Coupé mit Breitbau und Class-2-Spoiler, gefahren wird auf einer Rennstrecke
- Drift-Strecken: Kirschblütenpass zuerst, dann Klassischer Rundkurs und Hafenring (alle gebaut). Keine Gerade, die zu lang ist, um einen Drift zu halten
- Sicht vom Fahrersitz mit eigenem Innenraum je Auto; der Falke ist ein Straßensportler mit Käfig. Uhren nie als aufgesetzter Kasten, sondern ins Brett eingearbeitet; keine großen kahlen Flächen, lieber Schwünge und Details; alle Uhren sind vom Sitz aus ganz zu sehen, nichts überlappt
- Musik in mehreren thematischen Playlists, zwischen denen man wechseln kann, dazu AUX für die eigene Musik
- Spielname **Group P** (Wortspiel aus Group B und Pixel)
- Autos heißen wie echte: erfundene Marke und Modellcode, keine Tiernamen mehr

**Vorschläge des Designers (änderbar)**
- Godot 4 als Engine
- Ein fiktives Group-B-artiges Auto statt echter Modelle
- Umfang V1: 2 Schauplätze × 3 Etappen, Etappenlänge 2–4 Minuten
- Service-Halt mit festem Zeitbudget
- Kein Totalschaden im Standardspiel; Zeitstrafe beim Zurücksetzen
- Ghost-Auto in der Zeitjagd
- Kameraperspektiven und Sound-Gestaltung
- Online-taugliches Speicherformat von Anfang an
- Anti-Ziele (Abschnitt 3)
