; Usage Tray for Claude Code - Inno Setup 6 script (docs/02-design.md section 9, ADR-005)
; Built by harness/scripts/package.ps1, which passes /DMyAppVersion and /DPublishDir.

#ifndef MyAppVersion
  #define MyAppVersion "1.0.0"
#endif
#ifndef PublishDir
  #define PublishDir "..\artifacts\publish"
#endif

; Display name only (ADR-015). Exe, folders and the Run value keep the old internal name,
; so an existing install upgrades in place and keeps its settings.
#define MyAppName "Usage Tray for Claude Code"
#define MyOldAppName "Claude Usage Tray"
#define MyAppExeName "ClaudeUsageTray.exe"
#define MyRunValue "ClaudeUsageTray"

[Setup]
AppId={{6F1C3B52-8D4E-4A57-9B0D-2E7C51A9F3D4}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher=freehoon
DefaultDirName={localappdata}\Programs\ClaudeUsageTray
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
DisableDirPage=auto
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir=..\artifacts\installer
OutputBaseFilename=UsageTray-Setup-{#MyAppVersion}
SetupIconFile=..\src\ClaudeUsageTray\Assets\app.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
UninstallDisplayName={#MyAppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
RestartApplications=no

[Languages]
Name: "korean"; MessagesFile: "compiler:Languages\Korean.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
korean.AutoStart=Windows 시작 시 자동 실행 (트레이에서 조용히 시작)
english.AutoStart=Start automatically when I sign in to Windows (tray only)
korean.LaunchNow={#MyAppName} 실행
english.LaunchNow=Launch {#MyAppName}

[Tasks]
Name: "autostart"; Description: "{cm:AutoStart}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#PublishDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
; Shortcuts made by versions before the rename.
Type: files; Name: "{autoprograms}\{#MyOldAppName}.lnk"
Type: files; Name: "{autodesktop}\{#MyOldAppName}.lnk"

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Registry]
; Same value name the app writes when the toggle is switched (docs/02-design.md section 7).
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "{#MyRunValue}"; ValueData: """{app}\{#MyAppExeName}"" --background"; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchNow}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM {#MyAppExeName}"; Flags: runhidden; RunOnceId: "StopApp"

[UninstallDelete]
; Cache and logs. Settings in %APPDATA%\ClaudeUsageTray are kept on purpose.
Type: filesandordirs; Name: "{localappdata}\ClaudeUsageTray"

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    // The app may have written the Run value itself (toggle), even if the task was not selected.
    RegDeleteValue(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#MyRunValue}');
    RegDeleteValue(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', '{#MyRunValue}');
  end;
end;
