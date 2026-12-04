#ifndef AppVersion
  #error Falta AppVersion
#endif

[Setup]
; The same AppId as Jellyfin Cosmic (the name before Cosmiral): an update, not a second program
AppId={{7E3F6C54-9A1B-4D2E-8C37-2B5A91D0C4E6}
AppName=Cosmiral
AppVersion={#AppVersion}
AppPublisher=Cosmiral
AppPublisherURL=https://github.com/eslifos/jellyfin-cosmic
AppSupportURL=mailto:soportecosmiral@cosmiral.com
DefaultDirName={autopf}\Cosmiral
; Installs coming from Jellyfin Cosmic move to the new folder (the old one is removed in PrepareToInstall)
UsePreviousAppDir=no
DisableProgramGroupPage=yes
LicenseFile=..\LICENSE
OutputDir=..\dist
OutputBaseFilename=cosmiral-{#AppVersion}-windows-x64-setup
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
WizardStyle=modern
UninstallDisplayName=Cosmiral

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
spanish.OpenCosmiral=Abrir Cosmiral
english.OpenCosmiral=Open Cosmiral

[InstallDelete]
Type: filesandordirs; Name: "{app}\server"
; {app}\web is not deleted: it is the version being served and its hashed files are kept (scripts\actualizar-web.ps1)
Type: filesandordirs; Name: "{app}\web-dist"
Type: filesandordirs; Name: "{app}\ffmpeg"
; The shortcut of the old name
Type: files; Name: "{autoprograms}\Jellyfin Cosmic.url"
Type: files; Name: "{autoprograms}\Jellyfin Cosmic.lnk"

[Files]
Source: "payload\server\*"; DestDir: "{app}\server"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "payload\web\*"; DestDir: "{app}\web-dist"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "payload\ffmpeg\*"; DestDir: "{app}\ffmpeg"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "payload\tools\*"; DestDir: "{app}\tools"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "payload\scripts\*"; DestDir: "{app}\scripts"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "payload\winsw\CosmiralService.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "payload\winsw\CosmiralService.xml"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\NOTICE.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Cosmiral"; Filename: "http://localhost:8096"

[Run]
; Switches {app}\web to the new version without breaking pages that are already open (informe 2026-11-30, X1)
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\scripts\actualizar-web.ps1"" -Nueva ""{app}\web-dist"" -Versiones ""{app}\web-versions"" -Enlace ""{app}\web"""; Flags: runhidden waituntilterminated
Filename: "{app}\CosmiralService.exe"; Parameters: "install"; Flags: runhidden waituntilterminated
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Cosmiral"" dir=in action=allow program=""{app}\server\jellyfin.exe"" enable=yes profile=private,domain"; Flags: runhidden waituntilterminated
Filename: "{app}\CosmiralService.exe"; Parameters: "start"; Flags: runhidden waituntilterminated
Filename: "http://localhost:8096"; Description: "{cm:OpenCosmiral}"; Flags: postinstall shellexec nowait skipifsilent

[UninstallRun]
Filename: "{app}\CosmiralService.exe"; Parameters: "stop"; Flags: runhidden waituntilterminated; RunOnceId: "StopService"
Filename: "{app}\CosmiralService.exe"; Parameters: "uninstall"; Flags: runhidden waituntilterminated; RunOnceId: "RemoveService"
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Cosmiral"""; Flags: runhidden waituntilterminated; RunOnceId: "RemoveFirewall"
; The uninstaller only deletes what it installed. {app}\web is a junction: rmdir without /s removes only the junction
Filename: "{cmd}"; Parameters: "/c rmdir ""{app}\web"" & rmdir /s /q ""{app}\web-versions"""; Flags: runhidden waituntilterminated; RunOnceId: "RemoveWeb"

[Code]
procedure RemoveService(Service: String; FirewallRule: String);
var
  Code: Integer;
begin
  if FileExists(Service) then
  begin
    Exec(Service, 'stop', '', SW_HIDE, ewWaitUntilTerminated, Code);
    Exec(Service, 'uninstall', '', SW_HIDE, ewWaitUntilTerminated, Code);
  end;
  Exec(ExpandConstant('{sys}\netsh.exe'), 'advfirewall firewall delete rule name="' + FirewallRule + '"', '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  OldApp, Installed, OldData, NewData: String;
  Code: Integer;
begin
  Result := '';
  RemoveService(ExpandConstant('{app}\CosmiralService.exe'), 'Cosmiral');

  // Jellyfin Cosmic, the name before Cosmiral: its service goes away, its data moves and its folder is removed
  OldApp := ExpandConstant('{autopf}\Jellyfin Cosmic');
  if RegQueryStringValue(HKLM64, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{7E3F6C54-9A1B-4D2E-8C37-2B5A91D0C4E6}_is1', 'Inno Setup: App Path', Installed)
    and FileExists(Installed + '\JellyfinCosmicService.exe') then
    OldApp := Installed;
  RemoveService(OldApp + '\JellyfinCosmicService.exe', 'Jellyfin Cosmic');
  OldData := ExpandConstant('{commonappdata}\JellyfinCosmic');
  NewData := ExpandConstant('{commonappdata}\Cosmiral');
  if DirExists(OldData) and not DirExists(NewData) then
  begin
    if not RenameFile(OldData, NewData) then
    begin
      Result := 'No se pudieron mover los datos de ' + OldData + ' a ' + NewData + '. Cierra los programas que los usen y vuelve a intentarlo.';
      exit;
    end;
  end;
  if DirExists(OldApp) and (CompareText(OldApp, ExpandConstant('{app}')) <> 0) then
  begin
    // {app}\web is a junction into the same folder: remove it first, then the rest
    Exec(ExpandConstant('{cmd}'), '/c rmdir "' + OldApp + '\web"', '', SW_HIDE, ewWaitUntilTerminated, Code);
    DelTree(OldApp, True, True, True);
  end;
end;
