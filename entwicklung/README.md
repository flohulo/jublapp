# Entwickler-Handbuch

Alles Technische zur JUBL(A)PP: Einrichten, Aufbau, Backend, Datenbank, Builds, Release und Verwaltung. Das Handbuch für die Leitenden (in der App verlinkt) liegt in [`docs/`](../docs/index.md) und enthält bewusst keine Technik.

| Seite | Inhalt |
| --- | --- |
| [Einrichten](einrichten.md) | Voraussetzungen, Befehle, Umgebungsvariablen |
| [Aufbau](aufbau.md) | Architektur, Projektstruktur, API-Endpunkte, Datenbank, Google Sheet, Formulare, Anmeldung |
| [Arbeitsablauf](arbeitsablauf.md) | Neue Funktion, Qualität, CI, Deploys, Pull Requests und Release, Stolpersteine |
| [App-Builds](app-builds.md) | Android-APK und Signatur, Windows-Installer |
| [Verwaltung und Betrieb](verwaltung.md) | Admin-Anmeldung, Lager, Schubladen-Codes und Leiterplanung verwalten, PIN, Google Sheet, Formulare, Datenbank |

Regeln für Beiträge und Übersetzungen stehen in [CONTRIBUTING.md](../CONTRIBUTING.md), Sicherheitsmeldungen in [SECURITY.md](../SECURITY.md).

## Zwei Handbücher

- **Anwender-Handbuch** (`docs/`, MkDocs, ausgeliefert unter `/handbuch`, nur mit PIN-Sitzung): für Leitende, einfaches Deutsch, keine Fachbegriffe, keine Admin-Abläufe. Die App verlinkt es (`AppConfig.handbookUrl`).
- **Entwickler-Handbuch** (dieser Ordner): nur im Repository, auf GitHub lesbar, nur im README verlinkt.

Ändert sich eine Funktion, gehört die Bedienung ins Anwender-Handbuch und alles Technische (Endpunkte, Tabellen, Spalten, Variablen, Admin) hierher.
