; ============================================================================
;  KERWAN - GTA VI Launcher  -  Installateur public 1.0  (Inno Setup, gratuit)
;  Compile avec : ISCC.exe installer.iss   ->   KERWAN-Launcher-Setup.exe
; ============================================================================
#define AppName "KERWAN - GTA VI Launcher"
#define AppVer  "1.0"
#define AppExe  "KERWAN-Launcher.exe"

[Setup]
AppId={{8F2C7A61-5D34-4E9B-9C2A-9A1B2C3D4E5F}
AppName={#AppName}
AppVersion={#AppVer}
AppPublisher=KERWAN
DefaultDirName={localappdata}\Programs\KERWAN Launcher
DisableProgramGroupPage=yes
DefaultGroupName=KERWAN Launcher
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..
OutputBaseFilename=KERWAN-Launcher-Setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExe}

[Languages]
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le Bureau"; GroupDescription: "Raccourcis :"
Name: "projets"; Description: "Installer le jeu adapté à ta carte graphique : Vodka (NVIDIA) ou LARP V3 (AMD), depuis les sources officielles"; GroupDescription: "Projets du launcher (recommandé) :"

[InstallDelete]
; Anciennes versions : modèles de construction et ancien script, qui pouvaient être pris pour un projet.
Type: filesandordirs; Name: "{app}\projets\glue"
Type: files; Name: "{app}\projets\install-projets.ps1"

[Files]
Source: "build\KERWAN-Launcher.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\projets\*"; DestDir: "{app}\projets"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\Désinstaller KERWAN Launcher"; Filename: "{uninstallexe}"
Name: "{group}\Réparer l'installation du jeu"; Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\projets\kerwan-installation.ps1"" -Projets -AppDir ""{app}"""; WorkingDir: "{app}\projets"; Comment: "Vérifie et répare Ollama, le modèle IA et le jeu (Vodka ou LARP V3 AMD) : téléchargement officiel, vérification, configuration du démarrage"
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Lancer KERWAN maintenant"; Flags: nowait postinstall skipifsilent

[Code]
var
  SysPage: TOutputMsgMemoWizardPage;
  CpuName, GpuName, GameName: String;
  VramMB, RamGB, FreeGB: Integer;
  ModelMode: String;
  SetupRc: Integer;

function PSOut(const Cmd: String): String;
var ps1, outf: String; rc: Integer; a: AnsiString;
begin
  Result := '';
  ps1 := ExpandConstant('{tmp}\kw.ps1');
  outf := ExpandConstant('{tmp}\kw_ps.txt');
  { On ecrit la commande dans un .ps1 et on l'execute en -File : evite tout probleme
    de guillemets et d'accolades imbriques dans -Command. }
  SaveStringToFile(ps1, AnsiString('& { ' + Cmd + ' } | Out-File -Encoding ASCII -FilePath ''' + outf + ''''), False);
  if Exec('powershell.exe', '-NoProfile -ExecutionPolicy Bypass -File "' + ps1 + '"', '', SW_HIDE, ewWaitUntilTerminated, rc) then
    if LoadStringFromFile(outf, a) then Result := String(a);
end;

procedure DetectHardware;
var s, line: String; p: Integer;
begin
  CpuName := 'inconnu'; GpuName := 'inconnu'; VramMB := 0; RamGB := 0;
  s := PSOut(
    '$c=(Get-CimInstance Win32_Processor | Select-Object -First 1).Name; ' +
    '$g=(@(Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join '' + ''); ' +
    '$vr=0; Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\*'' -ErrorAction SilentlyContinue | ForEach-Object { $q=$_.''HardwareInformation.qwMemorySize''; if ($q) { $m=[int64]$q/1MB; if ($m -gt $vr) { $vr=$m } } }; ' +
    '$ram=[int]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB); ' +
    'Write-Output ("CPU=" + $c); Write-Output ("GPU=" + $g); Write-Output ("VRAM=" + [int]$vr); Write-Output ("RAM=" + $ram)');
  while Length(s) > 0 do
  begin
    p := Pos(#10, s + #10); line := Trim(Copy(s, 1, p - 1)); Delete(s, 1, p);
    if Pos('CPU=', line) = 1 then CpuName := Copy(line, 5, 999)
    else if Pos('GPU=', line) = 1 then GpuName := Copy(line, 5, 999)
    else if Pos('VRAM=', line) = 1 then VramMB := StrToIntDef(Copy(line, 6, 999), 0)
    else if Pos('RAM=', line) = 1 then RamGB := StrToIntDef(Copy(line, 5, 999), 0);
  end;
  if (VramMB >= 8000) and (RamGB >= 16) then ModelMode := 'precise' else ModelMode := 'rapide';
  if Pos('NVIDIA', Uppercase(GpuName)) > 0 then GameName := 'Vodka (NVIDIA)'
  else if (Pos('AMD', Uppercase(GpuName)) > 0) or (Pos('RADEON', Uppercase(GpuName)) > 0) then GameName := 'LARP V3 (AMD)'
  else GameName := 'aucun : carte non prise en charge (NVIDIA RTX ou AMD Radeon requise)';
end;

procedure InitializeWizard;
var fb, disk, modl: String; freeB, totalB: Int64;
begin
  DetectHardware;
  FreeGB := 0;
  if GetSpaceOnDisk64(ExpandConstant('{localappdata}'), freeB, totalB) then
    FreeGB := Integer(freeB div Int64(1073741824));
  if FreeGB >= 12 then disk := IntToStr(FreeGB) + ' Go libres'
  else disk := IntToStr(FreeGB) + ' Go libres  (peu : prévois au moins 12 Go pour l''IA et le jeu)';
  if ModelMode = 'precise' then modl := 'qwen2.5-coder:7b (Précise)'
  else modl := 'qwen3-vl:4b-instruct (Rapide)';

  fb :=
    'Processeur : ' + CpuName + #13#10 +
    'Carte graphique : ' + GpuName + #13#10 +
    'Mémoire vidéo : ' + IntToStr(VramMB) + ' Mo' + #13#10 +
    'Mémoire vive : ' + IntToStr(RamGB) + ' Go' + #13#10 +
    'Espace disque : ' + disk + #13#10 + #13#10 +
    'Jeu installé pour cette carte : ' + GameName + #13#10 +
    'L''IA (KERWAN CORE) n''est pas installée ici : coche « Activer l''IA » dans le' + #13#10 + 'launcher (page KERWAN CORE > réglages) pour l''installer en arrière-plan.' + #13#10 + #13#10 +
    'Après la copie du launcher, une fenêtre télécharge et vérifie le jeu' + #13#10 +
    'depuis leurs sources officielles, puis affiche un résumé (OK / ÉCHEC).' + #13#10 +
    'En cas d''échec : réparation automatique proposée, ou plus tard via' + #13#10 +
    'menu Démarrer > KERWAN Launcher > « Réparer l''installation ».' + #13#10 +
    'Les fichiers du jeu GTA VI ne sont pas fournis.';

  SysPage := CreateOutputMsgMemoPage(wpWelcome,
    'Vérification du système', 'Ce qui a été détecté sur ce PC',
    'KERWAN fonctionne sur Windows 10 et 11 (64 bits).',
    fb);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = SysPage.ID) and (FreeGB < 3) then
    Result := (MsgBox('Il reste très peu d''espace disque (' + IntToStr(FreeGB) +
      ' Go). Le launcher tiendra, mais l''IA et le jeu risquent de manquer de place.'
      + #13#10 + #13#10 + 'Continuer quand même ?', mbConfirmation, MB_YESNO) = IDYES);
end;

{ IA et jeu : un seul script visible qui telecharge, installe, VERIFIE et declare au launcher.
  Pas de test Internet prealable (il donnait de faux "pas de connexion") : les vrais
  telechargements sont tentes, avec 3 essais, et toute erreur est affichee telle quelle. }
procedure RunSetupScript;
var script, params: String;
begin
  SetupRc := 0;
  if not WizardIsTaskSelected('projets') then Exit;
  script := ExpandConstant('{app}\projets\kerwan-installation.ps1');
  if not FileExists(script) then Exit;
  params := '-NoProfile -ExecutionPolicy Bypass -File "' + script + '" -AppDir "' + ExpandConstant('{app}') + '"';
  if WizardIsTaskSelected('projets') then params := params + ' -Projets';
  WizardForm.StatusLabel.Caption := 'Installation et vérification du jeu (voir la fenêtre ouverte)...';
  if not Exec('powershell.exe', params, '', SW_SHOW, ewWaitUntilTerminated, SetupRc) then SetupRc := -1;
  if SetupRc <> 0 then
    MsgBox('Une partie de l''installation n''a pas abouti (le détail était affiché dans la fenêtre,' + #13#10 +
      'et il est dans %LOCALAPPDATA%\KerwanLauncher\logs\installation.log).' + #13#10 + #13#10 +
      'Le launcher est installé. Pour réparer automatiquement : menu Démarrer >' + #13#10 +
      'KERWAN Launcher > « Réparer l''installation du jeu ».' + #13#10 +
      'Le launcher le propose aussi quand tu cliques sur JOUER.', mbInformation, MB_OK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then RunSetupScript;
end;