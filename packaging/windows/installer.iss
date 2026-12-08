; Inno Setup definition - compiled on the Windows runner, never locally.
#define MyAppName "mario-contra"
#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#define MyAppPublisher "mario-contra project"

[Setup]
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
OutputDir=..\..\dist
OutputBaseFilename=mario-contra-{#MyAppVersion}-setup
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
UninstallDisplayIcon={app}\run.bat

[Files]
Source: "..\..\dist\portable\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\run.bat"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\run.bat"

[Run]
Filename: "{app}\run.bat"; Description: "Play now"; Flags: nowait postinstall skipifsilent
