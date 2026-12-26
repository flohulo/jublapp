# Aufbau

[Zurück zum Entwickler-Handbuch](README.md)

## Architektur

```mermaid
flowchart LR
    App["Flutter-App<br/>Web, Android, Windows"] -->|"/api/*"| Edge["Edge Function<br/>auth"]
    Edge --> Fn["Netlify Functions"]
    Fn --> Google["Google<br/>Sheets, Gmail"]
    Fn --> DB["Netlify DB<br/>Postgres"]
    App -->|"Formulare"| Forms["Netlify Forms<br/>Ereignis, Meldung, Feedback"]
    App -.->|"Fehlerberichte"| GT["GlitchTip"]
    App -.->|"Wetter"| OM["Open-Meteo"]
```

Eine Codebasis für Web, Android und Windows (`app/`). Plattformspezifisches nur, wo es nicht anders geht (Cookie-Handling in `api_client.dart`, Kamera in `platform_services.dart`, Einbetten in `embedded_page*.dart`).

Die Oberfläche verwendet Material aus dem Paket `material_ui`: `package:material_ui/material_ui.dart` importieren, nicht das veraltete `package:flutter/material.dart`.

## Projektstruktur

| Pfad | Inhalt |
| --- | --- |
| `app/lib/screens/` | Screens (Login, Übersicht, Gruppenstunde, Strike, Ereignis, Meldung, Rapport, Leiterplanung und Leiterplanung-Verwaltung, Einkaufsliste und Schubladen-Codes, Wetter, Links, Lager und Lager-Verwaltung, Feedback) |
| `app/lib/services/` | `api_client.dart` (HTTP, Cookie), `forms_service.dart` (Netlify Forms), `lager_service.dart` (inkl. Admin-Anmeldung), `einkauf_service.dart`, `vorlage_service.dart`, Wetter, Update, Fehlerberichte |
| `app/lib/router.dart` | Routen (`Routes`), Weiterleitung und Login-Pflicht |
| `app/lib/widgets/` | Gemeinsame Bausteine: `PageScaffold`, Formularfelder, Seitenleiste, Sprachwahl, Admin-Dialog |
| `app/assets/locales/` | Übersetzungen `de`, `fr`, `it`, `en` (einziger Ort für Texte) |
| `app/test/` | Flutter-Tests; `helpers.dart` enthält `TestEnv` mit gefälschtem Backend |
| `backend/functions/` | Netlify Functions (siehe unten) |
| `backend/functions/lib/` | Gemeinsamer Code (Auth, Session, CORS, Sheets, Mail, Handler und Stores) und die Backend-Tests `*.test.js` |
| `backend/edge-functions/auth.js` | Prüft das Sitzungs-Token vor `/api/*`, Functions, `/forms.html` und dem Handbuch |
| `web-extras/forms.html` | Deklaration der Netlify Forms |
| `web-extras/passwort.html` | Zwischenseite für Netlify-Identity-Links (Passwort setzen) |
| `netlify/database/migrations/` | SQL-Migrationen der Datenbank |
| `scripts/` | Build-Skripte für Netlify und Web |
| `docs/` | Anwender-Handbuch, Navigation in `mkdocs.yml` |
| `entwicklung/` | Dieses Entwickler-Handbuch |

## API-Endpunkte

Die App ruft das Backend über `/api/*` auf; `netlify.toml` leitet das an `/.netlify/functions/*` weiter. Die Edge Function lässt nur `login`, `logout` und `schublade` ohne Sitzung durch. Functions im neuen Format (`*.mjs`, default export) bekommen die Datenbankverbindung; `@netlify/database` muss dort statisch importiert werden. Die eigentliche Logik steckt in `lib/*-handler.js` und `lib/*-store.js`, damit die Tests ohne installierte Pakete laufen.

| Endpunkt | Datei | Methoden | Zugriff | Speicher |
| --- | --- | --- | --- | --- |
| `/api/login`, `/api/logout` | `login.js`, `logout.js` | POST | offen, Rate-Limit 5 Fehlversuche / 15 min | Netlify Blobs (Zähler) |
| `/api/config` | `config.js` | GET | PIN | `SCHAR_EMAIL` |
| `/api/strikes` | `strikes.js` | POST | PIN | Sheet `Strikes`, `Alarme`, Mail |
| `/api/rapport` | `rapport.js` | POST | PIN | Sheet `Reporting`, Mail |
| `/api/lager` | `lager.mjs` | GET aktive; GET `?all=1`, POST, PUT, DELETE | PIN; Verwalten zusätzlich Identity | DB `lager` |
| `/api/einkauf` | `einkauf.mjs` | GET, POST, PUT `?id=`, DELETE `?id=` | PIN | DB `einkauf` |
| `/api/einkauf-vorlage` | `einkauf-vorlage.mjs` | GET `?id=`; GET `?all=1`, POST, PUT, DELETE | PIN; Verwalten zusätzlich Identity | DB `einkauf_vorlage` |
| `/api/schublade` | `schublade.mjs` | GET `?id=` (Artikel, Menge, mengeFrei), POST `?id=` `{menge?}` (auf die Liste) | ohne Sitzung erreichbar; die Function verlangt PIN-Login, ausser der Code hat `ohne_login` | DB `einkauf_vorlage`, `einkauf` |
| `/api/planung` | `planung.mjs` | GET `[?semester=]` (Termine ab heute, Zeitzone Europe/Zurich, ohne Angabe das neuste Semester), GET `?nur_semester=1` (Semester und `konto`, ohne das Sheet zu lesen), POST `?semester=&zeile=&rolle=haupt|hilfs` `{name}` (eintragen), DELETE `?semester=&zeile=&rolle=&name=` (austragen); POST `{name, link}` und DELETE `?semester=` (Semester hinzufügen/entfernen) nur Admin (sonst 403 `admin_required`) | PIN, Semester verwalten zusätzlich Admin | DB `planung_semester`, Google Sheet je Semester |
| kein HTTP-Endpunkt | `monthly-export.js` | zeitgesteuert, am 1. jedes Monats um 00:00 UTC | intern | liest Sheets, schickt PDF per Mail |

Fehlercodes kommen als `{"ok": false, "error": "<code>"}`; bei Datenbankfehlern zusätzlich ein kurzer `code` (Postgres-Code oder Fehlername) ohne Meldungstext.

## Datenbank (Netlify DB)

| Tabelle | Migration | Inhalt |
| --- | --- | --- |
| `lager` | `20261118120000_create_lager.sql` | Name, Padlet-Adresse, aufgeschaltet |
| `einkauf` | `20261120120000_create_einkauf.sql` | Artikel, Menge, erledigt (höchstens 500) |
| `einkauf_vorlage` | `20261129120000_create_einkauf_vorlage.sql`, `20261129150000_einkauf_vorlage_optionen.sql` | Schubladen-Codes: Artikel, Menge, `ohne_login`, `menge_frei` (höchstens 200) |
| `planung_semester` | `20261209120000_planung_semester.sql` | Leiterplanung: Name und Tabellen-ID des Google Sheets je Semester. Die Termine und Namen stehen im Sheet. Die Migration löscht die früheren Tabellen `planung_termin` und `planung_eintrag` (`20261129160000_create_planung.sql`) |

Migrationen laufen beim Deploy automatisch. Wichtig:

- Angewendete Migrationen nie ändern oder löschen, Schemaänderungen immer als neue Datei.
- Die Nummer einer neuen Migration muss grösser sein als die höchste bereits angewendete. Sonst meldet Netlify „out of order“ und der Deploy bricht ab. Liegen mehrere PRs mit Migrationen offen, vor dem Merge die Nummer des später gemergten PRs anheben.
- Deploy-Vorschauen haben eine eigene Datenbank. Wurde dort eine neuere Migration angewendet und kommt danach per Merge eine ältere dazu, scheitert die Vorschau mit demselben Fehler; dann die Vorschau-Datenbank zurücksetzen (`netlify database status` zeigt den Zustand).

## Google Sheet

Ein Tabellendokument (`GOOGLE_SHEET_ID`), Zugriff über einen Service-Account. Die Blätter müssen existieren; Zeile 1 sind Überschriften.

| Blatt | Schreibt | Spalten |
| --- | --- | --- |
| `Strikes` | `strikes.js` | Zeitstempel, Datum, Leiter:in, Name Kind, Strikes, Ausschluss (JA/NEIN), Version, Begründung (optional, höchstens 300 Zeichen, Formularfeld `child_reason_N`, Auslesen in `lib/strike-kids.js`) |
| `Alarme` | `strikes.js` | Zeitstempel, Datum, Name Kind, Strikes, Grund, Leiter:in |
| `Reporting` (`SHEET_NAME`) | `rapport.js` | A timestamp, B Datum, C Melder (= Hauptleitung), D Hauptleitung, E Hilfsleitung (leer), F Anzahl Kinder, G Zusätzliche Leiter (= weitere Leitende), H Dynamik (1–5), I Bemerkungen, J appVersion, K Email (leer), L Gruppe, M Programm |

### Sheet der Leiterplanung

Jedes Semester hat ein **eigenes Tabellendokument** (nicht `GOOGLE_SHEET_ID`); der Admin trägt dessen Link in der App ein (`lib/planung-sheet.js`). Gelesen und beschrieben wird das **erste Blatt**, Zeile 1 sind Überschriften, ab Zeile 2 je Datum eine Zeile (bis Zeile 300):

| Spalte | Inhalt |
| --- | --- |
| A | Datum (Datumszelle oder Text `TT.MM.JJJJ`); Zeilen ohne gültiges Datum werden ignoriert |
| B | Hauptleitung |
| C | Hilfsleitung |
| D | Bemerkung (Anzeige, z. B. „Vorbereitung Neuzuzügertag“) |
| E | Verlauf: die App hängt je Änderung eine Zeile `TT.MM.JJJJ HH:MM Name: Text` an (Schweizer Zeit) |
| F | Ausfall: Steht hier ein Text (der Grund), fällt die Gruppenstunde aus. Die App zeigt sie rot durchgestrichen, Eintragen ist gesperrt (409 `cancelled`). Aufheben leert F |

Die Termin-ID in der API ist die Zeilennummer. Alle Änderungen gehen als `POST /api/planung?semester=<id>` mit `{aktion, ...}` und mit PIN (kein Admin nötig): `eintragen` (Name als Text, `RAW`, in B oder C; keine Begründung), `austragen`, `wechseln`, `bemerkung` und `ausfall` (`ausfall: true|false`; Grund Pflicht, ausserdem `von` = Name der ändernden Person) sowie `termin` (hängt eine neue Zeile ans Ende, Datum nicht in der Vergangenheit; die App sortiert nach Datum). Mehrere Zellen schreibt der Server mit einem `values:batchUpdate`. Ist die Stelle inzwischen besetzt, antwortet er 409 `taken`, steht der Name schon in der Zeile 409 `duplicate`, hat sich die Stelle seit dem Laden geändert 409 `changed` (Wechsel), ist das Sheet voll 409 `full`. Ein Termin lässt sich nicht löschen und sein Datum nicht ändern. Klammern um einen Namen (`(Florian)`, unsichere Zusage) zählen als besetzt und werden beim Vergleich ignoriert.

**Hinweiszeilen:** Steht nur in B ein Text und C ist leer (`Ferien`, `Kinderfestival`), ist die Zeile ein Hinweis ohne Gruppenstunde (`typ: "hinweis"`). Eine Gruppenstunde mit offener Hilfsleitung sieht genauso aus; die App unterscheidet sie daran, dass der Text ein bekannter Name ist, also in einer Zeile mit Hilfsleitung als Haupt- oder Hilfsleitung vorkommt (`knownNames` in `planung-sheet.js`). Ein Name, der im ganzen Semester nur ein einziges Mal und ohne Hilfsleitung steht, erscheint deshalb als Hinweis. Zeilen mit leerem B und C sind Gruppenstunden, bei denen beide Stellen offen sind. Zwei gleichzeitige Eintragungen in dieselbe Zeile können sich überschreiben, das Risiko ist bei einer Schar klein.

---

Der Monatsexport liest aus `Reporting` die Spalten Datum (B), Hauptleitung (D), Kinder (F), Dynamik (H) und Bemerkungen (I) (`COL` in `monthly-export.js`); die Reihenfolge in `lib/rapport.js` muss dazu passen. Texte, die mit `=`, `+`, `-` oder `@` beginnen, bekommen ein `'` vorangestellt (keine Formeln).

## Netlify Forms

Ereignis (`ereignis`, bis zu zehn Fotos), Meldung (`praesident`) und Feedback (`feedback-form`) gehen per POST an `/forms.html`. Die Felder in `web-extras/forms.html` müssen exakt zu den Feldern der App passen, sonst kommt der Eingang nicht an.

## Anmeldung

- **PIN-Sitzung:** `login.js` prüft den PIN und setzt das HttpOnly-Cookie `auth` (3 Tage). Format `v1.<ID>.<Ablauf>.<HMAC>`; die Signatur deckt den PIN mit ab, ein neuer PIN beendet alle Sitzungen. Die Edge Function und `lib/session.js` prüfen dasselbe Format. Native Apps speichern das Token selbst und senden es als `Cookie`-Header.
- **Admin (Netlify Identity):** Die App holt per `/.netlify/identity/token` ein JWT (nur im Speicher, etwa eine Stunde gültig) und sendet es als `Authorization: Bearer`. Die Functions prüfen es gegen `/.netlify/identity/user` (`identityUser` in `lib/lager-function.mjs`).
- **Deep Links:** Ohne Sitzung leitet der Router auf `/?from=<Seite mit Query>` um; nach dem Login geht es zurück (`Routes.returnTarget` lässt nur bekannte Pfade zu). Ausnahme Schubladen-Codes: Ohne Sitzung leitet der Router `/einkauf?vorlage=<id>` auf die öffentliche Seite `/schublade?vorlage=<id>` (`ScanScreen`) um. Erlaubt der Code das Hinzufügen ohne Anmeldung, fragt sie nach und zeigt nur eine Bestätigung; sonst geht es zum PIN und danach zurück zum Code. Angemeldete landen auf `/einkauf` mit der gleichen Rückfrage. Weil die Links fortlaufende Nummern enthalten, können Codes ohne Anmeldung durch Ausprobieren gefunden werden (bewusst so entschieden; betroffen ist nur das Hinzufügen der angelegten Artikel).

## Content-Security-Policy

Die Web-App auf Netlify erlaubt kein Inline-JavaScript. Die Richtlinie steht in `netlify.toml` als Header für `/` und `/index.html` (beide gleich halten). `scripts/add-csp-meta.js` setzt sie beim Web-Build zusätzlich als Meta-Tag in `dist/index.html`, damit sie für alle Adressen der App gilt. `flutter run` läuft ohne diese Richtlinie.

Neue fremde Adressen (API, Einbettung, Schrift) dort ergänzen und mit `npm run dev` testen. Für `/*` gilt nur die kurze CSP, weil das Handbuch Inline-Skripte braucht.

## Weitere Dienste

- **Open-Meteo** für die Wetterprognose, direkt aus der App, feste Koordinaten (`AppConfig.weatherLat/Lon`).
- **GlitchTip** für Fehlerberichte der Release-Builds (`error_reporter.dart`), ohne Formularinhalte.
- **GitHub Releases** im öffentlichen Repository `jublapp-downloads` für Downloads und den Update-Hinweis der nativen Apps; im Web vergleicht die App mit `version.json`. Auf Android öffnet die App Webseiten in der eingebauten Webansicht (`WebViewScreen`); diese kann nichts herunterladen, darum gehen Adressen von `jublapp-downloads` in den Browser des Geräts (`AppConfig.opensInBrowser`).
