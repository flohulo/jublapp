# Arbeitsablauf

[Zurück zum Entwickler-Handbuch](README.md)

## Neue Funktion hinzufügen (Checkliste)

1. Screen in `app/lib/screens/`, Route in `app/lib/router.dart` (`Routes` und `all`), Karte in `gruppenstunde_screen.dart` oder `overview_screen.dart`, Bereich in `desktop_sidebar.dart`.
2. Texte nur in `app/assets/locales/*.json`, in allen vier Sprachen. Der Test `i18n_test.dart` prüft Schlüssel und Platzhalter; ein Test in `app_flow_test.dart` prüft jede Route auf sichtbare Rohschlüssel.
3. Netlify-Form: Felder in `web-extras/forms.html` exakt gleich deklarieren. API-Aufruf: Function in `backend/functions/` (Logik in `lib/`, damit sie ohne Pakete testbar ist), Aufruf über einen Service in `app/lib/services/`.
4. Datenbank: neue Migration mit höherer Nummer als alle angewendeten (siehe [Aufbau](aufbau.md#datenbank-netlify-db)).
5. Tests: Flutter in `app/test/app_flow_test.dart` (Fake-Antwort in `helpers.dart`), Backend in `backend/functions/lib/*.test.js`.
6. Doku: Bedienung ins Anwender-Handbuch (`docs/`, `mkdocs.yml`) in einfachem Deutsch ohne Technik; bei Datenerhebung auch `docs/datenschutz.md`. Technisches und Admin-Abläufe in dieses Handbuch.

## Vorlage für Seiten im Anwender-Handbuch

Jede Funktionsseite in `docs/` ist gleich aufgebaut (Beispiel: `docs/rapport.md`):

1. `# Name wie die Karte in der App`, dann ein bis zwei Sätze, wofür die Funktion ist, und wo man sie findet („Du findest die Funktion unter **Gruppenstunde -> …**“ bzw. „auf der **Übersicht**“).
2. Link `[Name in der JUBL(A)PP öffnen](https://jubla-wald-reporting.netlify.app/<route>)` mit der aktuellen Route (ohne `/pages/`).
3. `## So ist die Seite aufgebaut`: Kopfzeile (Titel, X, Häkchen o. ä.) und was darunter steht.
4. `## Schritt für Schritt`: nummerierte Schritte; bei mehreren Aufgaben `###`-Unterabschnitte.
5. `## Was passiert danach?`: nur, wenn etwas gespeichert oder gesendet wird.
6. `## Gut zu wissen`: Tipps als Liste; ein Notfall-Hinweis (`!!! warning "Im Notfall"`) steht hier zuoberst.
7. Fusszeile: `---` und `[Aufbau und Bedienung](seitenaufbau.md) · [Alle Funktionen](funktionen.md)`. Allgemeine Seiten (Erste Schritte, Aufbau, Über die App, Funktionen, Datenschutz) enden mit `[Startseite](index.md) · [Alle Funktionen](funktionen.md)`.

Neue Seiten zusätzlich in `mkdocs.yml`, `docs/funktionen.md`, `docs/index.md` und `docs/erste-schritte.md` eintragen.

## Qualität vor dem Push

```bash
npm test
```

Der Hook `.claude/hooks/pre-push-check.sh` führt das für Claude-Pushes aus und blockiert bei Fehlern. Keine neuen Dependencies (`app/pubspec.yaml`, `package.json`) ohne Absprache. Bei Änderungen an `backend/` prüfen, dass die Functions weiterhin zu den Aufrufen in `app/lib/services/` passen.

## CI und Builds

| Workflow | Wann | Was |
| --- | --- | --- |
| `ci.yml` | Pull Request, Push auf `main`, von Hand | Backend-Tests, `flutter analyze`, `flutter test` und `mkdocs build --strict` |
| `pr-title.yml` | Pull Request | Titel muss Conventional Commits erfüllen; Beschreibung beginnt klein |
| `app-build.yml` | Release, von Hand | Baut Android (APK), Windows (EXE, Installer) und Web (ZIP) |
| `pr-build.yml` | Kommentar im Pull Request | Baut auf Zuruf, siehe unten |
| `release.yml` | Push auf `main` | release-please: Release-PR, danach Build und Veröffentlichung |
| `cleanup-artifacts.yml` | von Hand | Löscht alle Build-Dateien unter Actions |

Apps werden nie automatisch bei Pull Requests gebaut. Auf Zuruf kommentierst du im PR:

```text
/build android
/build windows web
/build all
```

Es zählen nur Kommentare von Inhaber:in, Mitgliedern und Mitarbeitenden, und nur für PRs aus diesem Repo. Die Artefakte liegen einen Tag unter Actions. Von Hand: Actions -> "App bauen" -> Run workflow, Plattformen wählbar.

## Deploys

| Adresse | Stand |
| --- | --- |
| Deploy-Vorschau pro PR (`deploy-preview-<nr>--jubla-wald-reporting.netlify.app`) | Stand des PRs, eigene Datenbank |
| [main--jubla-wald-reporting.netlify.app](https://main--jubla-wald-reporting.netlify.app) | neuester Stand von `main` |
| [jubla-wald-reporting.netlify.app](https://jubla-wald-reporting.netlify.app) | Produktion, Branch `production` |

Der Release-Workflow setzt `production` bei jedem Release auf den Release-Tag (nur Fast-Forward). Neue Funktionen sind im Web also erst mit dem Release live; einen dringenden Fix gibt es nur über einen Release. Renovate aktualisiert npm, pub und die GitHub Actions; kleine Updates alle 2 Wochen montags. Fremde Actions (nicht `actions/*`) sind auf einen Commit festgesetzt, die Version steht als Kommentar dahinter.

## Funktionen im Test

Eine Funktion im Test ist nur in den Web-Testversionen sichtbar, in der Produktion und in den Apps für Android und Windows nicht. Derzeit im Test: **Meldung** (`/praesident`) und **Leiterplanung** (`/leiterplanung`, samt Verwaltung).

- **Sichtbar:** Deploy-Vorschau pro PR und `main--jubla-wald-reporting.netlify.app`. Lokal und in Builds von GitHub Actions nur mit `--dart-define=TEST_FUNKTIONEN=true`.
- **Schalter:** `AppConfig.testFunctions`; `scripts/build-web.sh` setzt ihn anhand von `CONTEXT` (Netlify).
- **Ausgeblendet** sind Karte, Route (führt zur Gruppenstunde), der Verweis im Hinweis bei Ereignis melden und die Seiten im Anwender-Handbuch. Die API `/api/planung` bleibt erreichbar.
- **Achtung:** Netlify Forms gilt für die ganze Site. Testmeldungen landen im selben Eingang wie echte; schreib deshalb „Test“ in den Betreff. Die Leiterplanung ändert das Google Sheet, das beim Semester hinterlegt ist; teste mit einer Kopie.
- **Wieder freigeben:** Bedingungen auf `testFunctions` entfernen und die Seiten im Anwender-Handbuch aus dem Git-Verlauf zurückholen (`docs/praesident.md`, `docs/leiterplanung.md`, `docs/seitenaufbau.md`, `mkdocs.yml`, `docs/index.md`, `docs/funktionen.md`, `docs/erste-schritte.md`, README).
- Bereits installierte ältere Apps zeigen die Meldung, bis sie aktualisiert werden. Die Leiterplanung war noch in keinem Release.

## Pull Requests und Release

- Branch und PR, nie direkt auf `main`. Commits und PR-Titel nach Conventional Commits (`feat:`, `fix:`, `docs:`, `ci:`, `i18n:` …), Text auf Deutsch.
- Die Version steht nur in `package.json`. `node update-version.js` (oder `npm run build`) überträgt sie nach `app/pubspec.yaml` und `app/lib/version.dart`. Von Hand ändern musst du sie nicht: release-please erledigt das im Release-PR.
- Release: Nach dem Merge auf `main` legt release-please einen Release-PR an. Mergen löst Build und Veröffentlichung aus (APK, EXE-ZIP, Installer, Web-ZIP am GitHub-Release). Die Dateien kommen zusätzlich ins öffentliche Download-Repository (siehe unten). Die Überschriften im Changelog kommen aus `.release-please-config.json`; die Notizen im Download-Repository lassen Paket-Updates (`deps`) weg.
- Update-Hinweis in der App: Web vergleicht mit `version.json`, Android und Windows mit dem neuesten Release im Download-Repository. Das Banner erscheint erst bei höherer Versionsnummer, also nach dem Release-PR.

## Download-Repository

Dieses Repository ist für den privaten Betrieb ausgelegt. APKs, Windows-Installer und ZIPs liegen deshalb zusätzlich als Release im öffentlichen Repository [`flohulo/jublapp-downloads`](https://github.com/flohulo/jublapp-downloads/releases), das sonst nur eine README enthält. Von dort laden die Leitenden die App, dort prüfen Android und Windows auf Updates, und dorthin führt "Neuerungen anzeigen".

Einmalig einrichten:

1. Öffentliches Repository `flohulo/jublapp-downloads` anlegen, mit README (ohne ersten Commit kann GitHub keinen Release anlegen).
2. Unter GitHub Settings -> Developer settings ein Fine-grained Token erstellen, nur für dieses Repository, mit "Contents: Read and write".
3. Das Token in diesem Repository als Actions-Secret `DOWNLOADS_TOKEN` speichern. Läuft es ab, scheitert der letzte Schritt des Release: Token erneuern und den Job neu starten, solange die Build-Dateien des Laufs noch vorhanden sind. Der Workflow verlangt dafür 7 Tage, beim Release 0.16.0 waren sie aber nur einen Tag gültig. Sind sie verfallen, lädst du die Dateien aus dem GitHub-Release dieses Repositorys herunter und veröffentlichst sie im Download-Repository von Hand als Release mit demselben Tag.

Vor dem Umstellen auf privat:

- Einen Release über das Download-Repository veröffentlichen und die installierten Apps darauf aktualisieren. Ältere Versionen suchen Updates noch hier und finden danach keine mehr.
- Im Gratis-Konto gelten für private Repositories 2000 Actions-Minuten pro Monat (Windows zählt doppelt), und Schutzregeln für `main` werden nicht durchgesetzt.

## Typische Stolpersteine

- **`android`-Build scheitert am Upload:** „Artifact storage quota has been hit“. Actions -> "Artefakte aufräumen" -> Run workflow, danach den Job neu starten. Nach einem erfolgreichen Release löscht der Workflow seine Build-Dateien selbst. Der Zähler bei GitHub sinkt erst verzögert.
- **Deploy scheitert mit „out of order“:** Eine Migration hat eine kleinere Nummer als eine bereits angewendete, siehe [Aufbau](aufbau.md#datenbank-netlify-db).
- **Neuer Form-Eingang kommt nicht an:** Felder in `web-extras/forms.html` müssen exakt zu den Feldern der App passen. Benachrichtigungen unter Netlify -> Forms -> Notifications einrichten.
- **Login nicht möglich (503):** `PIN` oder `SESSION_SECRET` fehlt.
- **`dart format` auf ganze Ordner** formatiert auch fremde Dateien um; nur die geänderten Dateien formatieren, damit PRs keine Nebenbei-Änderungen enthalten.
