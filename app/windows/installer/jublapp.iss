; Inno-Setup-Skript für den Windows-Installer von JUBL(A)PP.
; Gebaut in .github/workflows/app-build.yml:
;   ISCC.exe /DAppVersion=1.2.3 /DSourceDir=<Release-Ordner> /DOutputDir=<Zielordner> jublapp.iss
; Installiert pro Benutzer (keine Administratorrechte, kein Zertifikat nötig).

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #error SourceDir fehlt (Ordner mit dem Windows-Release-Build).
#endif
#ifndef OutputDir
  #define OutputDir "."
#endif

[Setup]
; Feste ID: Sie sorgt dafür, dass neue Versionen die alte Installation ersetzen.
AppId={{6D1C3E0A-4B7F-4C58-9A52-1E7B0F3A8D21}
AppName=JUBL(A)PP
AppVersion={#AppVersion}
AppPublisher=Jubla Wald ZH
DefaultDirName={autopf}\JUBLAPP
DefaultGroupName=JUBL(A)PP
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\jublapp.exe
OutputDir={#OutputDir}
OutputBaseFilename=JUBLAPP-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "german"; MessagesFile: "compiler:Languages\German.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "italian"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\JUBL(A)PP"; Filename: "{app}\jublapp.exe"
Name: "{autodesktop}\JUBL(A)PP"; Filename: "{app}\jublapp.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\jublapp.exe"; Description: "{cm:LaunchProgram,JUBL(A)PP}"; Flags: nowait postinstall skipifsilent
