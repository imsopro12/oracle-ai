[Setup]
AppName=ORACLE OS
AppVersion=0.1.0
DefaultDirName={autopf}\ORACLE OS
OutputDir=out
OutputBaseFilename=OracleOS-Setup
PrivilegesRequired=lowest
[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs
Source: "dist\OracleOrb.exe"; DestDir: "{app}"
[Icons]
Name: "{autoprograms}\ORACLE Orb"; Filename: "{app}\OracleOrb.exe"
Name: "{autodesktop}\ORACLE Orb"; Filename: "{app}\OracleOrb.exe"
Name: "{autoprograms}\ORACLE OS"; Filename: "{app}\oracle_os.exe"
Name: "{autodesktop}\ORACLE OS"; Filename: "{app}\oracle_os.exe"
