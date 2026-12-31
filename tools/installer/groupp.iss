; Setup für Windows. Gebaut mit tools/installer/build.py, die Version kommt aus project.godot.
;   /SILENT /update=1  Update aus dem Spiel heraus: nur ein Fortschrittsfenster, danach startet das Spiel wieder
;   unins000.exe /VERYSILENT /daten=1  löscht beim Deinstallieren ohne Nachfrage auch Zeiten, Karriere und Einstellungen

#ifndef Version
  #error Bitte ueber tools/installer/build.py bauen
#endif
#ifndef Daten
  #define Daten "{userappdata}\Godot\app_userdata\Group P"
#endif

[Setup]
AppId={{4988865D-A560-4174-B430-4C565A9F1CB8}
AppName=Group P
AppVersion={#Version}
AppVerName=Group P {#Label}
AppPublisher=Zusius
AppPublisherURL=https://github.com/Zusius/RetroRallye
AppSupportURL=https://github.com/Zusius/RetroRallye/issues
AppUpdatesURL=https://github.com/Zusius/RetroRallye/releases/latest
VersionInfoVersion={#FileVersion}
VersionInfoDescription=Group P Setup
; Nur für den eigenen Nutzer, deshalb ohne Administratorrechte
PrivilegesRequired=lowest
DefaultDirName={autopf}\Group P
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableReadyPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
Compression=lzma2/max
SolidCompression=yes
OutputDir={#Ziel}
OutputBaseFilename=GroupP-Setup
SetupIconFile=..\..\icon.ico
UninstallDisplayIcon={app}\GroupP.exe
WizardStyle=modern dark
WizardImageFile=setup.png
WizardSmallImageFile=..\..\icon.png
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "de"; MessagesFile: "compiler:Languages\German.isl"

[Messages]
; Das Spiel duzt, das Setup auch
de.WelcomeLabel2=Das Setup installiert Group P ({#Label}) nur für dich, Administratorrechte braucht es nicht.%n%nHast du das Spiel schon als ZIP? Zeiten, Karriere und Anmeldung sind danach einfach da. Den alten Ordner kannst du löschen.
de.SelectDirBrowseLabel=Mit "Weiter" geht es los. Mit "Durchsuchen" wählst du einen anderen Ordner.
de.BrowseDialogLabel=Wähle einen Ordner und klicke auf "OK".
de.DirExists=Den Ordner%n%n%1%n%ngibt es schon. Trotzdem dort installieren?
de.InvalidPath=Der Pfad muss vollständig sein, mit Laufwerksbuchstaben, zum Beispiel:%n%nC:\Spiele%n%noder ein Netzwerkpfad:%n%n\\Server\Freigabe
de.DiskSpaceWarning=Das Spiel braucht mindestens %1 KB, auf dem Laufwerk sind aber nur %2 KB frei.%n%nTrotzdem weitermachen?
de.WizardSelectTasks=Noch etwas?
de.SelectTasksDesc=Was soll das Setup zusätzlich anlegen?
de.SelectTasksLabel2=Ins Startmenü kommt Group P von selbst.
de.InstallingLabel=Einen Moment, Group P wird installiert.
de.FinishedHeadingLabel=Fertig!
de.FinishedLabel=Group P ist installiert. Du findest es im Startmenü.
de.FinishedLabelNoIcons=Group P ist installiert.
de.ClickFinish=
de.ExitSetupMessage=Group P ist noch nicht installiert. Du kannst das Setup später noch einmal starten.%n%nJetzt abbrechen?
de.ApplicationsFound=Group P läuft noch. Das Setup kann es für dich schließen.
de.ApplicationsFound2=Group P läuft noch. Das Setup kann es für dich schließen.
de.ConfirmUninstall=Soll %1 von diesem PC entfernt werden?
de.UninstallStatusLabel=Einen Moment, %1 wird entfernt.
de.UninstalledAll=%1 ist entfernt.
de.UninstalledMost=%1 ist entfernt. Ein paar Dateien ließen sich nicht löschen, die kannst du von Hand löschen.

[Tasks]
Name: "desktop"; Description: "Symbol auf dem Desktop"; Flags: unchecked

[Files]
Source: "{#Quelle}\GroupP.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Quelle}\GroupP-Radio.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Quelle}\GroupP-Trigger.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Quelle}\LIESMICH.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Group P"; Filename: "{app}\GroupP.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\Group P"; Filename: "{app}\GroupP.exe"; WorkingDir: "{app}"; Tasks: desktop

[Run]
Filename: "{app}\GroupP.exe"; Description: "Group P starten"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\GroupP.exe"; WorkingDir: "{app}"; Flags: nowait; Check: FromGame

[Code]
function FromGame: Boolean;
begin
  Result := WizardSilent and (ExpandConstant('{param:update|0}') = '1');
end;

{ Läuft das Spiel noch? Dann lässt sich seine Datei nicht zum Schreiben öffnen. }
function InUse(const Name: String): Boolean;
var
  F: TFileStream;
begin
  Result := False;
  if FileExists(Name) then
    try
      F := TFileStream.Create(Name, fmOpenReadWrite or fmShareExclusive);
      F.Free;
    except
      Result := True;
    end;
end;

{ Beim Update aus dem Spiel beendet es sich gerade selbst, das dauert einen Moment }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  I: Integer;
begin
  Result := '';
  I := 0;
  while InUse(ExpandConstant('{app}\GroupP.exe')) and (I < 40) do
  begin
    Sleep(250);
    I := I + 1;
  end;
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Data: String;
  Erase: Boolean;
begin
  if Step <> usPostUninstall then
    Exit;
  Data := ExpandConstant('{#Daten}');
  if not DirExists(Data) then
    Exit;
  Erase := ExpandConstant('{param:daten|0}') = '1';
  if not UninstallSilent then
    Erase := MsgBox('Sollen auch deine Zeiten, die Karriere und die Einstellungen gelöscht werden?' + #13#10#13#10
      + 'Mit Nein bleiben sie für später erhalten. Online eingetragene Zeiten betrifft das nicht.', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES;
  if Erase then
    DelTree(Data, True, True, True);
end;
