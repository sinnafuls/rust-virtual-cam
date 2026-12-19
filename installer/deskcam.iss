; DeskCam installer (Inno Setup 6.5+).
;
; Installs the right camera for the running Windows:
;   Windows 11 (build 22000+): the Media Foundation virtual camera source (deskcam_source.dll)
;   Windows 10 (build 18362+): 64-/32-bit DirectShow filters plus a driverless software camera
;     backed by deskcam_source.dll for Media Foundation and WinRT apps
; plus the diagnostics tool on every Windows: deskcam-diagnostics.exe and its 32-bit helper in x86\.
; Mirrors scripts/install.ps1 and scripts/uninstall.ps1.
;
; Build (after cargo release builds for x64 and i686, including -p deskcam-diagnostics):
;   ISCC.exe /DAppVersion=0.1.3 installer\deskcam.iss

#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif
#ifndef BuildDir
  #define BuildDir "..\target\release"
#endif
#ifndef BuildDir32
  #define BuildDir32 "..\target\i686-pc-windows-msvc\release"
#endif

#define RunKey "Software\Microsoft\Windows\CurrentVersion\Run"

[Setup]
AppId={{6E095512-BE9A-4490-8A21-CF843DFCC74C}
AppName=DeskCam
AppVersion={#AppVersion}
AppVerName=DeskCam {#AppVersion}
AppPublisher=DeskCam
AppPublisherURL=https://github.com/sinnafuls/rust-virtual-cam
AppSupportURL=https://github.com/sinnafuls/rust-virtual-cam/issues
AppUpdatesURL=https://github.com/sinnafuls/rust-virtual-cam/releases
; The camera DLL is loaded by Windows services and other users' apps: it must live in Program Files.
DefaultDirName={autopf}\DeskCam
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=no
PrivilegesRequired=admin
; x64os, not x64compatible: ARM64 Windows can't load the x64 DLLs in its native Frame Server.
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
; Windows 10 version 1903: first build with the screen capture APIs DeskCam needs.
MinVersion=10.0.18362
; Apps that use the camera on Windows 10 keep the filter DLL loaded; offer to close them.
CloseApplications=yes
RestartApplications=no
OutputDir=..\target\installer
OutputBaseFilename=DeskCam-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\deskcam.exe
UninstallDisplayName=DeskCam
SetupLogging=yes

[Messages]
WelcomeLabel2=This will install [name/ver] on your computer.%n%nDeskCam adds a camera called "DeskCam" that shows your desktop, for Discord, OBS, browsers and other apps.%n%nIt runs in the background with a tray icon and only captures while an app is using the camera.

[Tasks]
Name: autostart; Description: "Start DeskCam automatically when I sign in"
Name: desktopicon; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "{#BuildDir}\deskcam.exe"; DestDir: "{app}"; Flags: ignoreversion restartreplace
Source: "{#BuildDir}\deskcam_source.dll"; DestDir: "{app}"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#BuildDir}\deskcam_dshow.dll"; DestDir: "{app}"; Check: not IsWin11; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#BuildDir32}\deskcam_dshow.dll"; DestDir: "{app}\x86"; Check: not IsWin11; Flags: ignoreversion restartreplace uninsrestartdelete
; Diagnostics on every Windows; the x86 helper checks the 32-bit camera view.
Source: "{#BuildDir}\deskcam-diagnostics.exe"; DestDir: "{app}"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#BuildDir32}\deskcam-diagnostics.exe"; DestDir: "{app}\x86"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion

[Dirs]
; Settings survive uninstall.
Name: "{commonappdata}\DeskCam"; Flags: uninsneveruninstall
; Remove the program folders when empty, even ones an older scripts\install.ps1 created.
Name: "{app}"; Flags: uninsalwaysuninstall
Name: "{app}\x86"; Flags: uninsalwaysuninstall

[Icons]
Name: "{autoprograms}\DeskCam"; Filename: "{app}\deskcam.exe"; Comment: "Share your desktop as a camera"
Name: "{autodesktop}\DeskCam"; Filename: "{app}\deskcam.exe"; Comment: "Share your desktop as a camera"; Tasks: desktopicon
; Runs as whoever opens it, unelevated; reports go to that user's %LOCALAPPDATA%\DeskCam.
Name: "{autoprograms}\DeskCam Diagnostics"; Filename: "{app}\deskcam-diagnostics.exe"; WorkingDir: "{app}"; Comment: "Collect a DeskCam troubleshooting report"

[Run]
; Folder permissions and camera registration run in [Code] (RegisterCamera), which checks exit codes.
; Autostart goes into the signed-in user's own registry, not the elevated account's.
Filename: "{sys}\reg.exe"; Parameters: "add ""HKCU\{#RunKey}"" /v DeskCam /t REG_SZ /d ""\""{app}\deskcam.exe\"""" /f"; Tasks: autostart; Flags: runhidden runasoriginaluser
Filename: "{sys}\reg.exe"; Parameters: "delete ""HKCU\{#RunKey}"" /v DeskCam /f"; Tasks: not autostart; Flags: runhidden runasoriginaluser
Filename: "{app}\deskcam.exe"; Description: "Start DeskCam now"; Flags: postinstall nowait runasoriginaluser skipifsilent; Check: CameraRegistered

[UninstallRun]
Filename: "{app}\deskcam.exe"; Parameters: "stop"; Flags: runhidden; RunOnceId: "StopApp"
Filename: "{sys}\taskkill.exe"; Parameters: "/f /im deskcam.exe"; Flags: runhidden; RunOnceId: "KillApp"
; Unregistration runs in [Code] (UnregisterCamera).
; Unload the media source from the camera services so its file can be deleted.
Filename: "{sys}\net.exe"; Parameters: "stop FrameServerMonitor /y"; Flags: runhidden; RunOnceId: "StopFSM"
Filename: "{sys}\net.exe"; Parameters: "stop FrameServer /y"; Flags: runhidden; RunOnceId: "StopFS"

[UninstallDelete]
Type: files; Name: "{commonappdata}\DeskCam\stream.bin"
Type: files; Name: "{commonappdata}\DeskCam\stream.bin.tmp"
; Renamed in-use files left by scripts\install.ps1.
Type: files; Name: "{app}\*.old-*"
Type: files; Name: "{app}\x86\*.old-*"

[Code]
var
  RegistrationFailed: Boolean;

{ Check: for the "Start DeskCam now" entry; [Run] Check: needs a function, not a variable. }
function CameraRegistered: Boolean;
begin
  Result := not RegistrationFailed;
end;

function IsWin11: Boolean;
var
  Version: TWindowsVersion;
begin
  GetWindowsVersionEx(Version);
  Result := Version.Build >= 22000;
end;

function ConfigPath: String;
begin
  Result := ExpandConstant('{commonappdata}\DeskCam\config.ini');
end;

{ Same length rule as the app (1-64 characters); the name goes into a regsvr32 command line, so
  quotes, control characters and a trailing backslash (which would escape the closing quote) are refused. }
function IsValidCameraName(const Name: String): Boolean;
var
  I: Integer;
begin
  if (Length(Name) < 1) or (Length(Name) > 64) then
  begin
    Result := False;
    Exit;
  end;
  Result := Name[Length(Name)] <> '\';
  for I := 1 to Length(Name) do
    if (Name[I] = '"') or (Ord(Name[I]) < 32) or (Ord(Name[I]) = 127) then Result := False;
end;

{ Camera name for the Windows 10 registration: `name =` from config.ini, else "DeskCam". }
function CameraName(Param: String): String;
var
  Lines: TArrayOfString;
  I, Eq: Integer;
  Line: String;
begin
  Result := 'DeskCam';
  if not LoadStringsFromFile(ConfigPath, Lines) then Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    Line := Trim(Lines[I]);
    Eq := Pos('=', Line);
    if (Eq > 0) and (CompareText(Trim(Copy(Line, 1, Eq - 1)), 'name') = 0) then
    begin
      Line := Trim(Copy(Line, Eq + 1, Length(Line)));
      if IsValidCameraName(Line) then
        Result := Line
      else
        Log('config.ini camera name is invalid (1-64 characters, no quotes or control characters, no trailing backslash); using DeskCam.');
      Exit;
    end;
  end;
end;

procedure RunHidden(const Exe, Params: String);
var
  Code: Integer;
begin
  Exec(Exe, Params, '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

{ Stops the running app and unloads the camera DLL that is about to be replaced. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  App: String;
begin
  Result := '';
  App := ExpandConstant('{app}');
  if FileExists(App + '\deskcam.exe') then
  begin
    RunHidden(App + '\deskcam.exe', 'stop');
    Sleep(1500);
  end;
  RunHidden(ExpandConstant('{sys}\taskkill.exe'), '/f /im deskcam.exe');

  if IsWin11 then
  begin
    { Drop a Windows 10 registration left from an older install so apps don't list DeskCam twice. }
    if FileExists(App + '\deskcam_dshow.dll') then
      RunHidden(ExpandConstant('{sys}\regsvr32.exe'), '/u /s "' + App + '\deskcam_dshow.dll"');
    if FileExists(App + '\x86\deskcam_dshow.dll') then
      RunHidden(ExpandConstant('{syswow64}\regsvr32.exe'), '/u /s "' + App + '\x86\deskcam_dshow.dll"');
  end;
  { Both platforms load the media source in the camera services; they restart on demand. }
  RunHidden(ExpandConstant('{sys}\net.exe'), 'stop FrameServerMonitor /y');
  RunHidden(ExpandConstant('{sys}\net.exe'), 'stop FrameServer /y');
end;

{ The installer always registers the camera for this Windows version, so the app must pick it too:
  reset a `backend = mf|dshow` override (e.g. from `install.ps1 -Backend`) to `auto`. }
procedure ResetBackendOverride;
var
  Lines: TArrayOfString;
  I, Eq: Integer;
  Changed: Boolean;
begin
  if not LoadStringsFromFile(ConfigPath, Lines) then Exit;
  Changed := False;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    Eq := Pos('=', Lines[I]);
    if (Eq > 0) and (CompareText(Trim(Copy(Lines[I], 1, Eq - 1)), 'backend') = 0)
      and (CompareText(Trim(Copy(Lines[I], Eq + 1, Length(Lines[I]))), 'auto') <> 0) then
    begin
      Lines[I] := 'backend = auto';
      Changed := True;
    end;
  end;
  if Changed then SaveStringsToUTF8FileWithoutBOM(ConfigPath, Lines, False);
end;

{ Runs a program hidden and waits; false (and a log line) if it can't start or exits non-zero. }
function RunChecked(const Exe, Params: String): Boolean;
var
  Code: Integer;
begin
  Result := Exec(Exe, Params, '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0);
  if Result then
    Log(Format('OK: %s %s', [Exe, Params]))
  else
    Log(Format('FAILED (exit code %d): %s %s', [Code, Exe, Params]));
end;

{ Unregisters whatever is registered; best effort, failures are only logged. }
procedure UnregisterCamera;
var
  App: String;
begin
  App := ExpandConstant('{app}');
  if FileExists(App + '\deskcam_source.dll') then
    RunChecked(ExpandConstant('{sys}\regsvr32.exe'), '/u /s "' + App + '\deskcam_source.dll"');
  if FileExists(App + '\deskcam_dshow.dll') then
    RunChecked(ExpandConstant('{sys}\regsvr32.exe'), '/u /s "' + App + '\deskcam_dshow.dll"');
  if FileExists(App + '\x86\deskcam_dshow.dll') then
    RunChecked(ExpandConstant('{syswow64}\regsvr32.exe'), '/u /s "' + App + '\x86\deskcam_dshow.dll"');
end;

{ Folder permissions, then camera registration. Users edit config.ini and the app writes stream.bin;
  LocalService (Frame Server), AppContainer and LPAC consumers read them. }
function RegisterCamera: Boolean;
var
  App, Name, Reg64: String;
begin
  App := ExpandConstant('{app}');
  Reg64 := ExpandConstant('{sys}\regsvr32.exe');
  Name := CameraName('');
  Result := RunChecked(ExpandConstant('{sys}\icacls.exe'),
    '"' + ExpandConstant('{commonappdata}\DeskCam') + '" /grant *S-1-5-32-545:(OI)(CI)M *S-1-5-19:(OI)(CI)RX *S-1-15-2-1:(OI)(CI)RX *S-1-15-2-2:(OI)(CI)RX');
  if not Result then Exit;
  if IsWin11 then
    Result := RunChecked(Reg64, '/s "' + App + '\deskcam_source.dll"')
  else
  begin
    Result := RunChecked(Reg64, '/s /n /i:"' + Name + '" "' + App + '\deskcam_source.dll"')
      and RunChecked(Reg64, '/s /n /i:"' + Name + '" "' + App + '\deskcam_dshow.dll"')
      and RunChecked(ExpandConstant('{syswow64}\regsvr32.exe'), '/s /n /i:"' + Name + '" "' + App + '\x86\deskcam_dshow.dll"');
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
begin
  if CurStep = ssPostInstall then
  begin
    ResetBackendOverride;
    WizardForm.StatusLabel.Caption := 'Registering the camera...';
    if not RegisterCamera then
    begin
      RegistrationFailed := True;
      UnregisterCamera;
      { The autostart entry was already written by [Run]; drop it for the user it was written for. }
      ExecAsOriginalUser(ExpandConstant('{sys}\reg.exe'), 'delete "HKCU\{#RunKey}" /v DeskCam /f', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
      SuppressibleMsgBox('DeskCam could not be set up (folder permissions or camera registration failed). ' +
        'Details are in the Setup log: ' + ExpandConstant('{log}'), mbCriticalError, MB_OK, IDOK);
    end;
  end;
end;

{ An exception in ssPostInstall would not fail setup, so a failed registration is reported through
  the exit code instead (non-zero for silent installs and scripts). }
function GetCustomSetupExitCode: Integer;
begin
  if RegistrationFailed then
    Result := 1
  else
    Result := 0;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  { Uninstall runs as the same (elevated) user who normally set the autostart value. }
  if CurUninstallStep = usUninstall then
  begin
    RegDeleteValue(HKCU, '{#RunKey}', 'DeskCam');
    UnregisterCamera;
  end;
end;
