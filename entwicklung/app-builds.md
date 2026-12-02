# App-Builds

[Zurück zum Entwickler-Handbuch](README.md)

Eine Codebasis für Web (Netlify), Android (APK) und Windows (EXE, Installer). Befehle stehen unter [Einrichten](einrichten.md), die Workflows unter [Arbeitsablauf](arbeitsablauf.md#ci-und-builds).

## Android-APK wählen

Pro Release gibt es drei APKs, damit jede nur die passende Architektur enthält:

- `JUBLAPP-arm64-v8a.apk`: für praktisch alle aktuellen Handys (im Zweifel diese)
- `JUBLAPP-armeabi-v7a.apk`: für sehr alte 32-Bit-Geräte
- `JUBLAPP-x86_64.apk`: nur für Emulatoren

## Android-Signatur

Android installiert ein Update nur, wenn die APK mit demselben Schlüssel signiert ist wie die installierte App. Die Release-Builds in der CI verwenden deshalb einen festen Keystore aus drei GitHub-Secrets plus dem Keystore selbst. Ohne diese Secrets (lokal, PRs von Forks) wird mit dem Debug-Schlüssel signiert; solche APKs lassen sich nicht über eine Release-APK drüberinstallieren.

Einmalig einrichten:

```bash
keytool -genkeypair -v -keystore release.keystore -alias jublapp \
  -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 release.keystore   # Ausgabe als Secret ANDROID_KEYSTORE_BASE64 speichern
```

Secrets im GitHub-Repository (Settings, Secrets and variables, Actions): `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

Den Keystore und die Passwörter sicher aufbewahren (nicht im Repository): Geht der Schlüssel verloren, kann die App nicht mehr aktualisiert werden. Beim ersten Wechsel auf den festen Schlüssel muss die installierte App einmalig deinstalliert werden.

## Windows-Installer (Inno Setup)

Die Release-Builds liefern neben der ZIP einen Installer `JUBLAPP-Setup.exe` (Startmenü-Eintrag, Deinstallation über die Windows-Einstellungen). Er installiert pro Benutzer, braucht keine Administratorrechte und kein Zertifikat. Weil er nicht signiert ist, zeigt Windows SmartScreen beim ersten Start eine Warnung („Weitere Informationen“, „Trotzdem ausführen“).

Das Skript liegt in `app/windows/installer/jublapp.iss`; die CI baut den Installer nach dem Windows-Build (`.github/workflows/app-build.yml`). Lokal unter Windows mit installiertem [Inno Setup](https://jrsoftware.org/isinfo.php):

```powershell
flutter build windows --release
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" /DAppVersion=0.13.0 `
  /DSourceDir="$PWD\build\windows\x64\runner\Release" /DOutputDir="$PWD\build" windows\installer\jublapp.iss
```

Die `AppId` im Skript nicht ändern: Sie sorgt dafür, dass neue Versionen die alte Installation ersetzen. Die früheren GitHub-Secrets `WINDOWS_CERT_BASE64` und `WINDOWS_CERT_PASSWORD` werden nicht mehr gebraucht. Soll die Warnung verschwinden, muss der Installer mit einem Zertifikat einer öffentlichen Zertifizierungsstelle oder mit Azure Trusted Signing signiert werden.

## Tastenkürzel der Windows-App

`app/lib/widgets/desktop_shortcuts.dart` hängt Tastenkürzel an die Computer-Ansicht (`PageScaffold`): Strg+1 bis Strg+4 (Bereiche der Seitenleiste), Alt+Pfeil links (zurück), F1 (Übersicht). Ein kurzer Druck auf Alt blendet die Menüleiste `app/lib/widgets/app_menu_bar.dart` (Material `MenuBar`) ein, Esc oder nochmals Alt blendet sie aus; die Web-Adressen dort stehen doppelt in `links_screen.dart` und müssen zusammen geändert werden. Sie sind nur aktiv, wenn `!kIsWeb` und die Plattform Windows ist, damit sie im Browser nicht mit den Browser-Kürzeln kollidieren. Die Seitenleiste zeigt weder Kürzel-Eintrag noch Tooltips; die Kürzel stehen nur im Menü „Gehe zu“ und im Dialog (F1). Das Menü „Hilfe“ enthält „Version prüfen“ (`UpdateService.checkNow`, Ergebnis als Snackbar) und „Über die JUBL(A)PP“ (Version, Build, Link zum Changelog). Neue Kürzel dort in `DesktopShortcuts`, im `ShortcutsDialog` und (Texte) unter `shortcuts.*` und `menu.*` in allen vier Sprachdateien ergänzen.

## Links aus QR-Codes

Die Schubladen-Codes (`/einkauf?vorlage=<id>`) öffnen auf allen Geräten die Web-App im Browser. Das Herunterladen des QR-Bilds läuft über `lib/services/file_saver*.dart` (Web: Download per Link mit `download`-Attribut über `dart:js_interop`, Windows: Ordner Downloads über `dart:io`, sonst nicht unterstützt). App-Links in die native Android-App (Intent-Filter und `assetlinks.json`) sind nicht eingerichtet.
