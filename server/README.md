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
`TRUST_PROXY`). Python 3.11 oder neuer genügt.

Grenzen im Dienst: 40 Verbindungen gleichzeitig (5 s ohne Daten = Abbruch, 20 s je Upload), 20 neue Namen je Stunde und
40 je Tag von einer Adresse, 300 je Tag insgesamt. Namen ohne eine einzige Zeit werden nach 30 Tagen wieder frei.
Damit das greift, muss der Proxy die echte Adresse der Spieler sehen.

- Namen entfernen: `docker compose exec bestenliste python /app/server.py --delete NAME`; ohne Docker als Benutzer des
  Dienstes `DB=/pfad/bestenliste.db python3 server.py --delete NAME`
- Sichern: nicht die Datei kopieren (im WAL-Modus fehlen dann womöglich die neuesten Zeiten), sondern im laufenden Betrieb
  `python3 -c "import sqlite3; sqlite3.connect('bestenliste.db').backup(sqlite3.connect('kopie.db'))"`

## Schnittstelle

| Aufruf | Inhalt | Antwort |
|---|---|---|
| `GET /v1/health` | | `ok` |
| `POST /v1/register` | `name`, `key` | `name`, `code` (nur hier lesbar) |
| `POST /v1/recover` | `code`, `key` | `name` |
| `POST /v1/name` * | `name` | `name` |
| `POST /v1/runs` * | `stage`, `time_ms`, `penalty_ms`, `assisted`, `ghost` oder `legs` und `service_ms` | `place`, `total`, `time_ms` |
| `GET /v1/board?stage=` | mit Schlüssel auch der eigene Platz | `entries`, `place`, `total` |
| `POST /v1/delete` * | `{}` | löscht Name, Zeiten, Ghosts |

Ghosts werden nur gespeichert und geprüft; ein Aufruf zum Abholen fehlt noch (geplant: gegen die Bestzeit anderer fahren).

\* mit `Authorization: Bearer <key>`. Fehler: `{"error": "name_taken"}` usw.

Neue Strecken und Rallyes, geänderte Rallye-Etappen und eine neue Daily-Version müssen oben in `server.py` nachgetragen werden.
