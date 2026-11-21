# Entwickler-Übersicht

Eine Seite mit allem, was du zum Entwickeln, Testen, Bauen und Veröffentlichen der JUBL(A)PP brauchst. Die Anleitungen für Leitende stehen im Handbuch (`docs/`), nicht hier. Regeln für Beiträge stehen in [CONTRIBUTING.md](CONTRIBUTING.md).

## Voraussetzungen

- Node.js 22, npm
- [Flutter](https://docs.flutter.dev/get-started/install) 3.47.9 (stable)
- [Netlify CLI](https://docs.netlify.com/cli/get-started/) (kommt als Dev-Abhängigkeit mit `npm install`)
- Python 3 mit `pip` (nur fürs Handbuch)

## Befehle

Im Hauptordner:

```bash
npm install                  # Abhängigkeiten
cp .env.example .env.local   # Werte eintragen, nie committen
npm run dev                  # Web-App bauen und lokal mit Backend starten (netlify dev)
npm test                     # Backend-Tests, dann flutter analyze und flutter test
npm run test:backend         # nur die Backend-Tests (node --test)
npm run build                # Version aus package.json in die App übertragen
npm run build:web            # Web-App nach dist/ bauen (ohne Handbuch)
```

Im Ordner `app`:

```bash
flutter pub get
flutter analyze
flutter test
flutter test test/app_flow_test.dart     # eine Testdatei
flutter run -d chrome                    # Web, API nur mit --dart-define=API_BASE_URL=...
flutter build apk --release --split-per-abi
flutter build windows --release          # nur unter Windows
```

Handbuch (MkDocs):

```bash
pip install -r requirements.txt
mkdocs serve                 # lokale Vorschau
mkdocs build --strict        # wie in der CI, Fehler bei kaputten Links
```

Weitere Details zu Android-Signatur, APK-Auswahl und Windows-Installer: [`app/README.md`](app/README.md).

## Projektstruktur

| Pfad | Inhalt |
| --- | --- |
| `app/lib/screens/` | Screens (Strike, Ereignis, Präsident, Auftrag, Wetter, Links, Lager, Feedback, Login) |
| `app/lib/services/` | `api_client.dart` (HTTP, Cookie), `forms_service.dart` (Netlify Forms), Wetter, Update, Fehlerberichte |
| `app/lib/router.dart` | Routen (`Routes`), Weiterleitung und Login-Pflicht |
| `app/assets/locales/` | Übersetzungen `de`, `fr`, `it`, `en` (einziger Ort für Texte) |
| `app/test/` | Flutter-Tests; `helpers.dart` enthält `TestEnv` mit gefälschtem Backend |
| `backend/functions/` | Netlify Functions: `login`, `logout`, `strikes`, `auftrag`, `lager`, `config`, `monthly-export` |
| `backend/functions/lib/` | Gemeinsamer Code (Auth, Session, CORS, Sheets, Mail, WorkFlowY) und die Backend-Tests `*.test.js` |
| `backend/edge-functions/auth.js` | Prüft das Sitzungs-Token vor `/api/*`, Functions, `/forms.html` und dem Handbuch (`/handbuch`, ohne Sitzung Umleitung auf `/`) |
| `web-extras/forms.html` | Deklaration der Netlify Forms (`ereignis`, `praesident`, `feedback-form`) |
| `netlify/database/migrations/` | SQL-Migrationen der Lager-Datenbank |
| `scripts/` | Build-Skripte für Netlify und Web |
| `docs/` | Handbuch-Quelltext, Navigation in `mkdocs.yml` |

Die App ruft das Backend über `/api/*` auf; `netlify.toml` leitet das an `/.netlify/functions/*` weiter. Formulare gehen per POST an `/forms.html`.

## Umgebungsvariablen

Vorlage: `.env.example`. Lokal in `.env.local`, auf Netlify unter Site configuration -> Environment variables. Nie Werte in Code, Log oder Issues.

| Variable | Zweck |
| --- | --- |
| `PIN`, `SESSION_SECRET` | Login. `SESSION_SECRET` zufällig und mindestens 32 Zeichen (`openssl rand -hex 32`). Fehlt eines, ist kein Login möglich. |
| `GOOGLE_SERVICE_ACCOUNT_EMAIL`, `GOOGLE_PRIVATE_KEY`, `GOOGLE_SHEET_ID`, `SHEET_NAME` | Google Sheets (Strikes, Alarme) |
| `SMTP_USER`, `SMTP_PASS` | Mailversand (Alarme, Monatsexport) |
| `SCHARLEITUNG_EMAIL` | Empfänger der Mails |
| `SCHAR_EMAIL`, `SUPPORT_PHONE` | Kontakt in der App (Links-Seite) |
| `WORKFLOWY_API_KEY` | Pflicht für Aufträge: API-Key von der "API key"-Seite in WorkFlowY |
| `WORKFLOWY_PARENT_ID` | Optional: Zielknoten für Aufträge (ID, Kurz-ID aus der URL, Shortcut-Key oder `inbox`). Leer = Inbox. |
| `ALLOWED_ORIGIN` | Optional: CORS-Origin für die lokale Entwicklung |

Die Datenbankverbindung (`NETLIFY_DB_URL`) setzt Netlify selbst. Eine geänderte Variable wirkt erst nach einem neuen Deploy.

## Neue Funktion hinzufügen (Checkliste)

1. Screen in `app/lib/screens/`, Route in `app/lib/router.dart` (`Routes` und `all`), Karte in `gruppenstunde_screen.dart`, Eintrag in `desktop_sidebar.dart`.
2. Texte nur in `app/assets/locales/*.json`, in allen vier Sprachen. Der Test `i18n_test.dart` prüft Schlüssel und Platzhalter.
3. Netlify-Form: Felder in `web-extras/forms.html` exakt gleich deklarieren. API-Aufruf: Function in `backend/functions/`, Aufruf per `ApiClient.postJson`.
4. Tests: Flutter in `app/test/app_flow_test.dart` (Fake-Antwort in `helpers.dart`), Backend in `backend/functions/lib/*.test.js`.
5. Doku in `docs/` und `mkdocs.yml`, bei Datenerhebung auch `docs/datenschutz.md`.

## Qualität vor dem Push

```bash
npm test
```

Der Hook `.claude/hooks/pre-push-check.sh` führt das für Claude-Pushes aus und blockiert bei Fehlern. Keine neuen Dependencies (`app/pubspec.yaml`, `package.json`) ohne Absprache.

## CI und Builds

| Workflow | Wann | Was |
| --- | --- | --- |
| `ci.yml` | Pull Request, Push auf `main`, von Hand | Backend-Tests, `flutter analyze`, `flutter test` und `mkdocs build --strict` |
| `pr-title.yml` | Pull Request | Titel muss Conventional Commits erfüllen; Beschreibung beginnt klein |
| `app-build.yml` | Release, von Hand | Baut Android (APK), Windows (EXE, Installer) und Web (ZIP) |
| `pr-build.yml` | Kommentar im Pull Request | Baut auf Zuruf, siehe unten |
| `release.yml` | Push auf `main` | release-please: Release-PR, danach Build und Veröffentlichung |

Apps werden nie automatisch bei Pull Requests gebaut. Auf Zuruf kommentierst du im PR:

```text
/build android
/build windows web
/build all
```

Es zählen nur Kommentare von Inhaber:in, Mitgliedern und Mitarbeitenden, und nur für PRs aus diesem Repo. Die Artefakte liegen einen Tag unter Actions. Dieser Workflow greift erst, wenn `pr-build.yml` auf `main` liegt. Von Hand: Actions -> "App bauen" -> Run workflow, Plattformen wählbar.

Netlify baut für jeden PR eine Deploy-Vorschau und für `main` einen Branch-Deploy (`main--<site>.netlify.app`) zum Testen. Die Produktion (Live-URL) baut Netlify aus dem Branch `production`, den der Release-Workflow bei jedem Release auf den Release-Tag setzt. Neue Funktionen sind im Web also erst mit dem Release live. Einen dringenden Fix gibt es nur über einen Release. Renovate aktualisiert npm und pub alle 2 Wochen montags.

## Pull Requests und Release

- Branch und PR, nie direkt auf `main`. Commits und PR-Titel nach Conventional Commits (`feat:`, `fix:`, `docs:`, `ci:`, `i18n:` …), Text auf Deutsch.
- Die Version steht nur in `package.json`. `node update-version.js` (oder `npm run build`) überträgt sie nach `app/pubspec.yaml` und `app/lib/version.dart`. Von Hand ändern musst du sie nicht: release-please erledigt das im Release-PR.
- Release: Nach dem Merge auf `main` legt release-please einen Release-PR an. Mergen löst Build und Veröffentlichung aus (APK, EXE-ZIP, Installer, Web-ZIP am GitHub-Release).
- Update-Hinweis in der App: Web vergleicht mit `version.json`, Android und Windows mit dem neuesten GitHub-Release. Das Banner erscheint erst bei höherer Versionsnummer, also nach dem Release-PR.

## Typische Stolpersteine

- **`android`-Build scheitert am Upload:** "Artifact storage quota has been hit". Alte Artefakte unter Settings -> Actions löschen und den Job neu starten.
- **Aufträge landen falsch oder gar nicht:** `WORKFLOWY_API_KEY` und `WORKFLOWY_PARENT_ID` prüfen (Scope Functions, passender Kontext, danach neu deployen). Die Function loggt nur den Status der WorkFlowY-API.
- **Neuer Form-Eingang kommt nicht an:** Felder in `web-extras/forms.html` müssen exakt zu den Feldern der App passen. Benachrichtigungen unter Netlify -> Forms -> Notifications einrichten.
- **Login nicht möglich (503):** `PIN` oder `SESSION_SECRET` fehlt.
