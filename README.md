<div align="center">

# JUBL(A)PP

**Die App für Leitende der Jubla Wald ZH: alles für die Gruppenstunde an einem Ort.**

[![CI](https://github.com/flohulo/jublapp/actions/workflows/ci.yml/badge.svg)](https://github.com/flohulo/jublapp/actions/workflows/ci.yml)
[![Netlify Status](https://api.netlify.com/api/v1/badges/5f437261-5c16-4d69-87a1-6d7bb4cb87f6/deploy-status)](https://app.netlify.com/projects/jubla-wald-reporting/deploys)
![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Plattformen](https://img.shields.io/badge/Web%20%C2%B7%20Android%20%C2%B7%20Windows-eine%20Codebasis-4c9a2a)
![Sprachen](https://img.shields.io/badge/Sprachen-DE%20%C2%B7%20FR%20%C2%B7%20IT%20%C2%B7%20EN-blue)
[![Lizenz: AGPL-3.0](https://img.shields.io/badge/Lizenz-AGPL--3.0-lightgrey)](LICENSE)

</div>

Die JUBL(A)PP unterstützt Leitende der Jubla Wald ZH im Scharalltag: Strikes erfassen, Ereignisse melden, die Gruppenstunde dokumentieren, einkaufen, das Wetter prüfen und wichtige Nummern finden. Sie läuft im Browser, auf Android und unter Windows.

## App öffnen

| Wo | Link | Für wen |
| --- | --- | --- |
| **Web-App** | [jubla-wald-reporting.netlify.app](https://jubla-wald-reporting.netlify.app) | Alle Leitenden, aktueller Release |
| **Vorschau** | [main--jubla-wald-reporting.netlify.app](https://main--jubla-wald-reporting.netlify.app) | Zum Testen: neuester Stand, noch nicht freigegeben, kann Fehler enthalten |
| **Android und Windows** | [Neuester Release](https://github.com/flohulo/jublapp/releases/latest) | APK für Android, Installer für Windows |
| **Handbuch** | [Handbuch öffnen](https://jubla-wald-reporting.netlify.app/handbuch/) | Schritt-für-Schritt-Anleitungen |

**So kommst du rein:** Öffne die App und gib den PIN der Schar ein. Den PIN bekommst du von der Scharleitung. Die Anmeldung gilt 3 Tage, danach fragt die App wieder nach dem PIN.

Die Web-App kannst du auf dem Handy auch zum Startbildschirm hinzufügen. Dann öffnet sie sich wie eine normale App.

## Was die App kann

**Unter Gruppenstunde**

| Funktion | Wofür |
| --- | --- |
| **Strike** | Strikes für mehrere Kinder erfassen |
| **Ereignis melden** | Unfälle, Konflikte und Sachschäden dokumentieren |
| **Rapport** | Die Gruppenstunde dokumentieren, landet im Monats-PDF der Scharleitung |
| **Leiterplanung** | Sehen, wer welche Gruppenstunde leitet, und sich eintragen |
| **Meldung** | Eine allgemeine Meldung schicken, auch anonym |
| **Einkaufsliste** | Gemeinsame Liste; Artikel auch per QR-Code an der Schublade hinzufügen |
| **Wetter** | Wetter und Prognose für die Gruppenstunde |

**Auf der Übersicht**

| Funktion | Wofür |
| --- | --- |
| **Links** | Notfallnummern, Jubla-Webseiten und Kontakte; dort auch **Feedback** für Fehler und Ideen |
| **Lager** | Das Padlet jedes Lagers |

Die App gibt es auf Deutsch, Französisch, Italienisch und Englisch. Die Sprache wählst du auf dem Handy auf dem Anmeldebildschirm oder der Übersicht oben rechts, am Computer jederzeit in der Seitenleiste.

## Hilfe und Feedback

- Anleitungen zu jeder Funktion stehen im [Handbuch](https://jubla-wald-reporting.netlify.app/handbuch/) (nach der Anmeldung mit dem PIN).
- Fehler oder Ideen meldest du direkt in der App unter **Links -> Feedback** oder als [Issue auf GitHub](https://github.com/flohulo/jublapp/issues).
- Was in welcher Version neu ist, steht im [Changelog](CHANGELOG.md).

## Für Entwickler:innen

Alles Technische steht im **[Entwickler-Handbuch](entwicklung/README.md)**: Einrichten, Aufbau mit API-Endpunkten, Datenbank und Google Sheet, Arbeitsablauf mit CI, Deploys und Release, App-Builds sowie Verwaltung und Betrieb (Admin-Anmeldung, Lager, Schubladen-Codes und Leiterplanung, PIN). Das Handbuch für die Leitenden in [`docs/`](docs/index.md) bleibt bewusst ohne Technik.

Schnellstart (Node.js 22, [Flutter](https://docs.flutter.dev/get-started/install) 3.47.9):

```bash
npm install
cp .env.example .env.local   # Werte eintragen, nie committen
npm run dev                  # Web-App bauen und lokal mit Backend starten
npm test                     # Backend-Tests, flutter analyze und flutter test
```

Jeder PR bekommt von Netlify eine eigene Deploy-Vorschau; der Stand von `main` liegt unter der [Vorschau](https://main--jubla-wald-reporting.netlify.app), live geht er erst mit dem nächsten Release.

## Mitmachen

Beiträge sind willkommen. Bitte lies zuerst [CONTRIBUTING.md](CONTRIBUTING.md). Sicherheitsprobleme meldest du privat gemäss [SECURITY.md](SECURITY.md).

## Lizenz

[GNU Affero General Public License v3.0](LICENSE)
