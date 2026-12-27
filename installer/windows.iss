[Setup]
AppName=AroundSend
AppVersion=1.0.0
DefaultDirName={autopf}\AroundSend
OutputDir=..
OutputBaseFilename=AroundSend-Setup
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs
[Icons]
Name: "{autoprograms}\AroundSend"; Filename: "{app}\aroundsend.exe"
Name: "{autodesktop}\AroundSend"; Filename: "{app}\aroundsend.exe"
