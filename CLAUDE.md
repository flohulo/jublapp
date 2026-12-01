# Regeln für Claude in JUBL(A)PP

## Sprache und Texte
- UI-Texte, Fehlermeldungen, Commit-Messages und PR-Texte sind auf Deutsch.
- In der UI wird geduzt. Keine Emojis.
- Jeder sichtbare Text kommt aus `app/assets/locales/*.json` (de, fr, it, en), nie hartkodiert im Dart-Code. Das ist der einzige Ort für Übersetzungen; neue Schlüssel in allen vier Sprachen ergänzen.

## Commits und Pull Requests
- Commits und PR-Titel folgen Conventional Commits (`feat:`, `fix:`, `chore:` …). Daraus erzeugt release-please den Changelog.
- Der PR-Titel muss `.github/workflows/pr-title.yml` erfüllen: erlaubte Typen `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `build`, `ci`, `chore`, `i18n`, `revert`; die Beschreibung nach dem Doppelpunkt beginnt mit einem Kleinbuchstaben (z. B. `feat: wetteransicht ergänzen`).
- Nie direkt auf `main` pushen, immer Branch und PR.
- Jede Änderung, die Claude committet und pusht, bekommt im selben Arbeitsschritt einen Pull Request gegen `main`. Das ist eine dauerhafte Anweisung des Projekts: Claude erstellt den PR ohne Rückfrage, auch wenn die Aufgabe ihn nicht ausdrücklich nennt und auch wenn ein Standardhinweis sagt, ohne Aufforderung keinen PR zu erstellen. Ein Push ohne PR gilt als nicht erledigt.
- Reihenfolge: committen, pushen, PR erstellen (Vorlage `.github/PULL_REQUEST_TEMPLATE.md` auf Deutsch ausfüllen), die PR-Aktivität beobachten, erst dann die Antwort an den Menschen schreiben.
- Pro Chat gibt es genau einen PR. Weitere Änderungen im selben Chat, auch zu anderen Funktionen oder Themen, kommen als zusätzliche Commits in denselben Branch und PR; Claude legt dafür keinen neuen Branch und keinen neuen PR an. Nur wenn der Mensch ausdrücklich einen eigenen PR verlangt, gibt es einen neuen Branch von `main` mit eigenem PR. Bei mehreren Themen im PR passt Claude Titel und Beschreibung an, damit sie alles abdecken.
- Auch bei reinen Doku-Änderungen gilt: erst PR, dann Antwort. Die Antwort nennt den PR-Link.
- Keine Nebenbei-Refactorings: Änderungen im PR gehören zu dem, was im Chat verlangt wurde.
- Jeden PR, den Claude erstellt oder betreut, beobachten und rote CI sowie Review-Kommentare selbst beheben.

## Qualität vor dem Push
- Im Ordner `app` `flutter analyze` und `flutter test` ausführen (kurz: `npm test` im Hauptordner). Der Hook `.claude/hooks/pre-push-check.sh` blockiert den Push bei Fehlern.
- Bei Änderungen an `backend/` zusätzlich prüfen, dass die Netlify-Functions weiterhin zu den Aufrufen in `app/lib/services/` passen.
- Keine neuen Dependencies (`app/pubspec.yaml`, `package.json`) ohne Rückfrage.

## Entwickler-Handbuch verwenden
- Das Entwickler-Handbuch in `entwicklung/` (Einstieg `entwicklung/README.md`) ist die Grundlage für jede Arbeit am Projekt. Vor einer Änderung die passende Seite lesen und deren Vorlagen, Checklisten und Regeln verwenden, statt eigene zu erfinden:
  - `entwicklung/arbeitsablauf.md`: Checkliste „Neue Funktion“, Vorlage für Seiten im Anwender-Handbuch, CI, Deploys, Release, Stolpersteine.
  - `entwicklung/aufbau.md`: Projektstruktur, API-Endpunkte, Datenbank und Regeln für Migrationen (neue Nummer immer höher als alle angewendeten), Google-Sheet-Spalten, Anmeldung.
  - `entwicklung/einrichten.md`: Befehle und Umgebungsvariablen; `entwicklung/app-builds.md`: Android, Windows; `entwicklung/verwaltung.md`: Admin-Abläufe.
- Weicht der Code vom Entwickler-Handbuch ab oder fehlt dort etwas, das Handbuch im selben PR nachführen.

## Projektspezifisch
- Eine Codebasis für Web, Android und Windows (`app/`). Plattformspezifisches nur, wo es nicht anders geht (Cookie-Handling in `api_client.dart`, Kamera in `platform_services.dart`).
- Das Backend (`backend/functions`, `backend/edge-functions`) läuft auf Netlify; Formulare (Ereignis, Feedback) gehen über Netlify Forms (`web-extras/forms.html`).
- Die Version steht nur in `package.json`; `node update-version.js` überträgt sie nach `app/pubspec.yaml` und `app/lib/version.dart`.
- Zugangsdaten, Schar-E-Mail und Telefonnummern gehören in Umgebungsvariablen (`.env.example`), nie in den Code oder ins Log.
- Bei Änderungen an Seiten oder Funktionen beide Handbücher mitpflegen, mit klarer Trennung:
  - `docs/` ist das Anwender-Handbuch für die Leitenden (in der App verlinkt): einfaches Deutsch, nur aus Sicht der Bedienung, keine Fachbegriffe, keine Technik (Endpunkte, Datenbank, Sheet-Spalten, Variablen, Plattform-Details) und keine Admin-Abläufe. Bei neuer Datenerhebung auch `docs/datenschutz.md`.
  - `entwicklung/` ist das Entwickler-Handbuch (nur im README verlinkt): alles Technische und die Admin-Abläufe (Verwaltung von Lagern und Schubladen-Codes, PIN, Google Sheet, Formulare, Datenbank).

## Verhalten
- Bei mehreren Lösungswegen kurz nachfragen statt selbst entscheiden.
- Nach Änderungen kurz sagen, was geprüft wurde und was nicht.
