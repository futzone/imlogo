; Inno Setup script: builds Gapiring-Setup.exe from `flutter build windows --release`.
; iscc /DAppVersion=1.0.0 windows\installer\gapiring.iss
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{6F3C2B1E-4A7D-4C2B-9E3F-8A1D5B7C9E21}
AppName=Gapiring
AppVersion={#AppVersion}
AppPublisher=Gapiring
DefaultDirName={localappdata}\Programs\Gapiring
DefaultGroupName=Gapiring
PrivilegesRequired=lowest
OutputDir=..\..\build\installer
OutputBaseFilename=Gapiring-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\gapiring.exe
SetupIconFile=..\runner\resources\app_icon.ico

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Gapiring"; Filename: "{app}\gapiring.exe"
Name: "{autodesktop}\Gapiring"; Filename: "{app}\gapiring.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\gapiring.exe"; Description: "{cm:LaunchProgram,Gapiring}"; Flags: nowait postinstall skipifsilent
