# Online-Bestenliste

Kleiner HTTP-Dienst für Group P: `server.py`, nur Python-Standardbibliothek, Daten in einer SQLite-Datei.

## Lokal ausprobieren

    python server.py                 # http://127.0.0.1:8787/v1/health
    python -B test_server.py

## Betrieb mit Docker

`compose.yaml` begrenzt den Dienst auf 192 MB Speicher und eine halbe CPU, ohne Rechte und mit
schreibgeschütztem Dateisystem. Er lauscht nur auf `127.0.0.1:8787`; nach außen gehört ein HTTPS-Proxy
davor, der `X-Forwarded-For` setzt.

    docker compose up -d --build

Danach die Adresse in `scripts/save/online.gd` bei `SERVER_URL` eintragen und das Spiel neu exportieren.

Ohne Docker läuft `server.py` genauso als systemd-Dienst mit denselben Grenzen (Umgebung: `HOST`, `PORT`, `DB`,
`TRUST_PROXY`). Python 3.11 oder neuer genügt. Unter glibc (Debian, Ubuntu usw.) dazu `MALLOC_MMAP_THRESHOLD_=1048576` setzen, sonst behält
der Dienst nach vielen Anmeldungen bis zu 180 MB. Das Docker-Image nutzt Alpine mit musl, dort wirkt die Variable nicht.

Grenzen im Dienst: 40 Verbindungen gleichzeitig (5 s ohne Daten = Abbruch, 20 s je Upload), 20 neue Namen je Stunde und
40 je Tag von einer Adresse, 300 je Tag insgesamt, 20 Anmeldungen je Stunde von einer Adresse und 40 je Name. Namen ohne eine einzige Zeit werden nach 30 Tagen wieder frei.
Damit das greift, muss der Proxy die echte Adresse der Spieler sehen.

- Namen entfernen: `docker compose exec bestenliste python /app/server.py --delete NAME`; ohne Docker als Benutzer des
  Dienstes `DB=/pfad/bestenliste.db python3 server.py --delete NAME`
- Passwort vergessen: genauso mit `--password NAME` statt `--delete NAME`. Zeigt ein neues an, meldet alle PCs ab und sperrt einen alten Code
- Sichern: nicht die Datei kopieren (im WAL-Modus fehlen dann womöglich die neuesten Zeiten), sondern im laufenden Betrieb
  `python3 -c "import sqlite3; sqlite3.connect('bestenliste.db').backup(sqlite3.connect('kopie.db'))"`

## Schnittstelle

| Aufruf | Inhalt | Antwort |
|---|---|---|
| `GET /v1/health` | | `ok` |
| `POST /v1/register` | `name`, `password`, `key` | `name`, `password: true` |
| `POST /v1/login` | `name`, `password`, `key` | `name`, `password` (`false` = Konto hat noch keins) |
| `POST /v1/password` * | `password` | meldet alle anderen PCs ab |
| `POST /v1/logout` * | `{}` | meldet diesen PC ab |
| `POST /v1/name` * | `name` | `name` |
| `POST /v1/runs` * | `stage`, `time_ms`, `penalty_ms`, `assisted`, `ghost` oder `legs` und `service_ms` | `place`, `total`, `time_ms` |
| `POST /v1/runs` * (Drift) | `stage`, `points`, `time_ms`, `assisted` | `place`, `total`, `points` |
| `GET /v1/board?stage=` | mit Schlüssel auch der eigene Platz | `entries`, `place`, `total` |
| `GET /v1/ghost?stage=&name=` * | Spur eines der zehn Besten | gzip: `ticks`, `sample_ticks`, `samples` |
| `POST /v1/delete` * | `{}` | löscht Name, Zeiten, Ghosts |

Ghosts gehen so gepackt raus, wie sie gespeichert sind (rund 100 KB, auf den langen Strecken der Karriere 150 KB), höchstens
300 je Stunde und Name. Gespeichert werden nur die der zehn Besten je Liste. Wären alle Listen voll, käme die Datenbank auf
rund 400 MB.

Beim Driften zählen Punkte. In der Spalte `time_ms` stehen sie mit Minus davor, so sortiert dieselbe Tabelle beides; nach außen
heißt das Feld `points`.

Den `key` erzeugt das Spiel, er hält einen PC angemeldet (höchstens fünf je Name). Passwörter haben 8 bis 64 Zeichen, groß
oder klein ist egal; gespeichert wird nur ein scrypt-Hash. Für Testversion 2 gehen `register` ohne Passwort (liefert
einen `code`) und `/v1/recover` weiter; der Code gilt bei `login` als Passwort, bis eins festgelegt ist.

\* mit `Authorization: Bearer <key>`. Fehler: `{"error": "name_taken"}` usw.

Die Strecken der Karriere (`CAREER`) und die Rennstrecken (`DRIFT`) gibt `tools/zeitjagd_daten.gd --server` aus. Neue Strecken und Rallyes, geänderte Rallye-Etappen und eine neue Daily-Version müssen oben in `server.py` nachgetragen werden.
