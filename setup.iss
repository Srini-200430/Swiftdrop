[Setup]
AppName=SwiftDrop
AppVersion=0.6.0
DefaultDirName={localappdata}\Programs\SwiftDrop6
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\swiftdrop.exe
OutputDir=output
OutputBaseFilename=SwiftDrop-Setup-x64
WizardStyle=modern
[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{autoprograms}\SwiftDrop"; Filename: "{app}\swiftdrop.exe"
Name: "{autodesktop}\SwiftDrop"; Filename: "{app}\swiftdrop.exe"
[Run]
Filename: "{app}\swiftdrop.exe"; Description: "Open SwiftDrop"; Flags: postinstall nowait skipifsilent
