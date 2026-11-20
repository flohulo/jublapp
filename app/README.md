# JUBL(A)PP – Flutter-App

Eine Codebasis für Web (Netlify), Android (APK) und Windows (EXE, Installer).

```bash
flutter pub get
flutter analyze && flutter test
flutter run -d chrome            # Web (API nur mit --dart-define=API_BASE_URL=..., siehe unten)
flutter build apk --release --split-per-abi   # eine APK pro CPU-Architektur
flutter build windows --release
# Windows-Installer (Inno Setup, nur unter Windows): siehe Abschnitt "Windows-Installer"
```

- Native Apps sprechen mit `https://jubla-wald-reporting.netlify.app`
  (überschreibbar: `--dart-define=API_BASE_URL=https://...`).
- Das Web-Build nutzt relative URLs (gleiche Origin wie Backend, Cookie-Login).
- Übersetzungen: einziger Ort ist `assets/locales/*.json`. Der Test
  `test/i18n_test.dart` prüft Schlüssel und Platzhalter.

## Android-APK wählen

Pro Release gibt es drei APKs, damit jede nur die passende Architektur enthält:

- `JUBLAPP-arm64-v8a.apk`: für praktisch alle aktuellen Handys (im Zweifel diese)
- `JUBLAPP-armeabi-v7a.apk`: für sehr alte 32-Bit-Geräte
- `JUBLAPP-x86_64.apk`: nur für Emulatoren

## Android-Signatur

Android installiert ein Update nur, wenn die APK mit demselben Schlüssel signiert ist wie die
installierte App. Die Release-Builds in der CI verwenden deshalb einen festen Keystore aus drei
GitHub-Secrets plus dem Keystore selbst. Ohne diese Secrets (lokal, PRs von Forks) wird mit dem
Debug-Schlüssel signiert; solche APKs lassen sich nicht über eine Release-APK drüberinstallieren.

Einmalig einrichten:

```bash
keytool -genkeypair -v -keystore release.keystore -alias jublapp \
  -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 release.keystore   # Ausgabe als Secret ANDROID_KEYSTORE_BASE64 speichern
```

Secrets im GitHub-Repository (Settings, Secrets and variables, Actions):
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

Den Keystore und die Passwörter sicher aufbewahren (nicht im Repository): Geht der Schlüssel
verloren, kann die App nicht mehr aktualisiert werden. Beim ersten Wechsel auf den festen
Schlüssel muss die installierte App einmalig deinstalliert werden.

## Windows-Installer (Inno Setup)

Die Release-Builds liefern neben der ZIP einen Installer `JUBLAPP-Setup.exe` (Startmenü-Eintrag,
Deinstallation über die Windows-Einstellungen). Er installiert pro Benutzer, braucht keine
Administratorrechte und kein Zertifikat. Weil er nicht signiert ist, zeigt Windows SmartScreen
beim ersten Start eine Warnung ("Weitere Informationen", "Trotzdem ausführen").

Das Skript liegt in `windows/installer/jublapp.iss`; die CI baut den Installer nach dem
Windows-Build (`.github/workflows/app-build.yml`). Apps werden nie automatisch bei Pull Requests gebaut, sondern nur beim Release, von Hand (Actions -> "App bauen" -> Run workflow) oder per Kommentar im PR (`/build android`, `/build windows web` oder `/build all`, siehe `.github/workflows/pr-build.yml`). Lokal unter Windows mit installiertem
[Inno Setup](https://jrsoftware.org/isinfo.php):

```powershell
flutter build windows --release
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" /DAppVersion=0.13.0 `
  /DSourceDir="$PWD\build\windows\x64\runner\Release" /DOutputDir="$PWD\build" windows\installer\jublapp.iss
```

Die `AppId` im Skript nicht ändern: Sie sorgt dafür, dass neue Versionen die alte Installation
ersetzen. Die früheren GitHub-Secrets `WINDOWS_CERT_BASE64` und `WINDOWS_CERT_PASSWORD` werden
nicht mehr gebraucht. Soll die Warnung verschwinden, muss der Installer mit einem Zertifikat einer
öffentlichen Zertifizierungsstelle oder mit Azure Trusted Signing signiert werden.
