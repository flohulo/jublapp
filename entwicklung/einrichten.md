# Einrichten

[Zurück zum Entwickler-Handbuch](README.md)

## Voraussetzungen

- Node.js 22, npm
- [Flutter](https://docs.flutter.dev/get-started/install) 3.47.9 (stable)
- [Netlify CLI](https://docs.netlify.com/cli/get-started/) (kommt als Dev-Abhängigkeit mit `npm install`)
- Python 3 mit `pip` (nur fürs Anwender-Handbuch)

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

- Native Apps sprechen mit `https://jubla-wald-reporting.netlify.app` (überschreibbar: `--dart-define=API_BASE_URL=https://...`).
- Das Web-Build nutzt relative URLs (gleiche Origin wie das Backend, Cookie-Login).

Anwender-Handbuch (MkDocs):

```bash
pip install -r requirements.txt
mkdocs serve                 # lokale Vorschau
mkdocs build --strict        # wie in der CI, Fehler bei kaputten Links
```

## Umgebungsvariablen

Vorlage: `.env.example`. Lokal in `.env.local`, auf Netlify unter Site configuration -> Environment variables. Nie Werte in Code, Log oder Issues. Eine geänderte Variable wirkt erst nach einem neuen Deploy.

| Variable | Zweck |
| --- | --- |
| `PIN`, `SESSION_SECRET` | Login. `SESSION_SECRET` zufällig und mindestens 32 Zeichen (`openssl rand -hex 32`). Fehlt eines, ist kein Login möglich. |
| `GOOGLE_SERVICE_ACCOUNT_EMAIL`, `GOOGLE_PRIVATE_KEY`, `GOOGLE_SHEET_ID` | Google Sheets (Strikes, Alarme, Reporting) |
| `SHEET_NAME` | Name des Blatts für Rapporte und Monatsexport, Standard `Reporting` |
| `SMTP_USER`, `SMTP_PASS` | Mailversand über Gmail (Alarme, Rapporte, Monatsexport) |
| `SCHARLEITUNG_EMAIL` | Empfänger der Mails |
| `SCHAR_EMAIL` | Kontaktadresse in der App (Links-Seite), über `/api/config` |
| `ALLOWED_ORIGIN` | Optional: CORS-Origin für die lokale Entwicklung |

Die Datenbankverbindung (`NETLIFY_DB_URL`) setzt Netlify selbst; lokal stellt `netlify dev` sie bereit.
