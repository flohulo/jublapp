# JUBL(A)PP – Flutter-App

Eine Codebasis für Web (Netlify), Android (APK) und Windows (EXE, MSIX-Installer).

```bash
flutter pub get
flutter analyze && flutter test
flutter run -d chrome            # Web (API nur mit --dart-define=API_BASE_URL=..., siehe unten)
flutter build apk --release --split-per-abi   # eine APK pro CPU-Architektur
flutter build windows --release
dart run msix:create --build-windows false   # MSIX-Installer, braucht vorher den Windows-Build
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

## Windows-Installer (MSIX)

Die Release-Builds liefern neben der ZIP einen Installer `JUBLAPP.msix` (Startmenü-Eintrag,
Deinstallation über die Windows-Einstellungen). Windows installiert ein MSIX nur, wenn es mit
einem Zertifikat signiert ist, dem der Rechner vertraut. Die CI signiert mit einem festen
Zertifikat aus zwei GitHub-Secrets. Ohne diese Secrets (lokal, PRs von Forks) nimmt das
`msix`-Paket sein Test-Zertifikat; solche Pakete sind nur zum Testen.

Selbstsigniertes Zertifikat einmalig in PowerShell erzeugen (der Publisher der App ist der
Betreff des Zertifikats):

```powershell
$cert = New-SelfSignedCertificate -Type Custom -Subject "CN=Jubla Wald ZH" `
  -KeyUsage DigitalSignature -FriendlyName "JUBLAPP" -CertStoreLocation "Cert:\CurrentUser\My" `
  -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}") `
  -NotAfter (Get-Date).AddYears(10)
$pw = ConvertTo-SecureString "PASSWORT" -AsPlainText -Force
Export-PfxCertificate -Cert $cert -FilePath jublapp.pfx -Password $pw
[Convert]::ToBase64String([IO.File]::ReadAllBytes("jublapp.pfx"))   # als Secret WINDOWS_CERT_BASE64 speichern
```

Secrets im GitHub-Repository: `WINDOWS_CERT_BASE64` und `WINDOWS_CERT_PASSWORD`. Die PFX-Datei
und das Passwort sicher aufbewahren (nicht im Repository). Bei einem anderen Zertifikat ändert
sich der Publisher, und Windows behandelt die App dann als andere App.

Die CI hängt das öffentliche Zertifikat als `JUBLAPP.cer` an den Release. Es muss auf jedem
Rechner einmalig als vertrauenswürdig eingerichtet werden (siehe `docs/erste-schritte.md`).
Wer das nicht möchte, braucht ein Zertifikat einer öffentlichen Zertifizierungsstelle oder
Azure Trusted Signing; die Secrets bleiben dieselben.
