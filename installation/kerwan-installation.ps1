# ============================================================================
#  KERWAN Launcher - installation et réparation automatiques
#   -Ia      : Ollama (IA locale) + modèle adapté au PC, vérifiés pour de vrai
#   -Projets : le jeu adapté à la carte graphique, depuis les sources officielles
#              NVIDIA -> Vodka (github.com/skuza-oss/vodka)
#              AMD    -> LARP V3 (AMD) (github.com/larpcity/larp, build AMD)
#  Aucun fichier du jeu GTA VI n'est fourni ni téléchargé.
#  Un projet n'est déclaré dans le launcher qu'après vérification de ses fichiers.
# ============================================================================
param(
    [string]$AppDir = '',
    [switch]$Ia,
    [switch]$Projets,
    [string]$Gpu = '',
    [string]$DataDir = '',
    [switch]$NoPause
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
try { $Host.UI.RawUI.WindowTitle = 'KERWAN - installation' } catch { }
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

if (-not $Ia -and -not $Projets) { $Ia = $true; $Projets = $true }
if (-not $AppDir) { $AppDir = Split-Path -Parent $PSScriptRoot }
$AppDir = [IO.Path]::GetFullPath($AppDir)
if (-not $DataDir) { $DataDir = Join-Path $env:LOCALAPPDATA 'KerwanLauncher' }
$Modeles = Join-Path $PSScriptRoot 'modeles'
$TmpDir = Join-Path $env:TEMP 'kerwan-installation'
New-Item -ItemType Directory -Force $DataDir, (Join-Path $DataDir 'logs'), $TmpDir | Out-Null
$LogFile = Join-Path $DataDir 'logs\installation.log'
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Log([string]$m, [string]$c = 'Gray') {
    Write-Host $m -ForegroundColor $c
    try { Add-Content -LiteralPath $LogFile -Value ('[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $m) -Encoding UTF8 } catch { }
}

# ---------------------------------------------------------------------------
#  Téléchargement : BITS (progression, vitesse, temps restant), repli direct,
#  3 essais. Une erreur réseau est affichée telle quelle.
# ---------------------------------------------------------------------------
function Get-File([string]$url, [string]$dest, [string]$label) {
    $last = ''
    for ($try = 1; $try -le 3; $try++) {
        Log ("Téléchargement : $label (essai $try/3)") Cyan
        if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue }
        try {
            $job = $null
            try { $job = Start-BitsTransfer -Source $url -Destination $dest -Asynchronous -DisplayName ('KERWAN ' + $label) -ErrorAction Stop } catch { $job = $null }
            if ($job) {
                $t0 = Get-Date
                while (@('Connecting', 'Transferring', 'Queued', 'TransientError') -contains [string]$job.JobState) {
                    Start-Sleep -Milliseconds 700
                    if ([string]$job.JobState -eq 'TransientError' -and ((Get-Date) - $t0).TotalSeconds -gt 20 -and $job.BytesTransferred -eq 0) { break }
                    $bt = [double]$job.BytesTransferred; $tot = [double]$job.BytesTotal
                    if ($tot -gt 0 -and $tot -lt 1e12) {
                        $sec = ((Get-Date) - $t0).TotalSeconds; $spd = $(if ($sec -gt 0) { $bt / 1MB / $sec } else { 0 })
                        $eta = $(if ($spd -gt 0) { [int](($tot - $bt) / 1MB / $spd) } else { 0 })
                        Write-Host ("`r  {0,3}%  {1,7:N1}/{2:N1} Mo  {3,5:N1} Mo/s  reste {4,5}s   " -f [int]($bt * 100 / $tot), ($bt / 1MB), ($tot / 1MB), $spd, $eta) -NoNewline
                    }
                }
                Write-Host ''
                if ([string]$job.JobState -eq 'Transferred') { Complete-BitsTransfer -BitsJob $job }
                else {
                    $e = ([string]$job.ErrorDescription).Trim(); Remove-BitsTransfer -BitsJob $job -ErrorAction SilentlyContinue
                    Log ('  BITS : ' + $e + ' -> essai en téléchargement direct...') Yellow
                    $job = $null
                }
            }
            if (-not $job) {
                Log '  (téléchargement direct, patiente...)' Yellow
                $wc = New-Object Net.WebClient; $wc.Headers.Add('User-Agent', 'KERWAN-Launcher'); $wc.DownloadFile($url, $dest)
            }
            if ((Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -gt 0)) { return }
            throw 'fichier vide'
        } catch {
            $last = $_.Exception.Message
            Log ("  Échec : $last") Yellow
            if ($try -lt 3) { Start-Sleep -Seconds (3 * $try) }
        }
    }
    throw ("Téléchargement impossible ($label) : $last. Vérifie la connexion Internet (pare-feu, proxy, VPN) puis relance la réparation.")
}

function Get-Sha([string]$f) { return (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash.ToUpper() }

function Expand-To([string]$zip, [string]$dest) {
    if (Test-Path -LiteralPath $dest) { Rename-Item -LiteralPath $dest -NewName ((Split-Path -Leaf $dest) + '-ancien-' + $Stamp) }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $dest)
}

# Fichier lien de larp.exe que le launcher attend pour un dossier LARP (lien dur, sinon copie).
function Set-EngineMarker([string]$lanceur, [string]$exe) {
    $t = Join-Path $lanceur 'target\release'
    New-Item -ItemType Directory -Force $t | Out-Null
    $m = Join-Path $t 'larp.exe'
    if (Test-Path -LiteralPath $m) {
        if ((Get-Item -LiteralPath $m).Length -eq (Get-Item -LiteralPath $exe).Length) { return }
        Rename-Item -LiteralPath $m -NewName ('larp.exe.ancien-' + $Stamp)
    }
    try { New-Item -ItemType HardLink -Path $m -Target $exe -ErrorAction Stop | Out-Null } catch { Copy-Item -LiteralPath $exe -Destination $m -Force }
}

function Test-EngineRuns([string]$exe) {
    $o = Join-Path $TmpDir 'help-out.txt'; $e = Join-Path $TmpDir 'help-err.txt'
    try {
        $pr = Start-Process -FilePath $exe -ArgumentList '--help' -WorkingDirectory (Split-Path -Parent $exe) -WindowStyle Hidden -PassThru -RedirectStandardOutput $o -RedirectStandardError $e
        $null = $pr.Handle
        if (-not $pr.WaitForExit(20000)) { try { $pr.Kill() } catch { }; return -2 }
        return $pr.ExitCode
    } catch { return -1 }
}

function Install-VcRedist {
    Log 'Composant Microsoft manquant : Visual C++ Redistributable (x64). Installation officielle...' Cyan
    $f = Join-Path $TmpDir 'vc_redist.x64.exe'
    Get-File 'https://aka.ms/vs/17/release/vc_redist.x64.exe' $f 'Microsoft Visual C++ Redistributable x64 (~25 Mo)'
    $sig = Get-AuthenticodeSignature -LiteralPath $f
    if (($sig.Status -ne 'Valid') -or ([string]$sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation')) {
        throw ('vc_redist.x64.exe : signature Microsoft invalide (' + [string]$sig.Status + '). Installation annulée par sécurité.')
    }
    Log 'Signature Microsoft : valide. Windows va demander une autorisation (clique sur Oui).' Yellow
    try {
        $p = Start-Process -FilePath $f -ArgumentList '/install', '/quiet', '/norestart' -Verb RunAs -PassThru -Wait
    } catch { throw "Installation du Visual C++ Redistributable refusée ou impossible (autorisation Windows non accordée). Relance la réparation et clique sur Oui." }
    Log ("  vc_redist : code $($p.ExitCode)")
    if (@(0, 1638, 3010) -notcontains $p.ExitCode) { throw ("Le Visual C++ Redistributable n'a pas pu s'installer (code $($p.ExitCode)).") }
    Log 'Visual C++ Redistributable : installé.' Green
}

function Write-Text([string]$path, [string]$text) {
    [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding($true)))
}

# ---------------------------------------------------------------------------
#  Matériel
# ---------------------------------------------------------------------------
function Get-Hardware {
    $g = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.Name })
    $vr = 0
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\*' -ErrorAction SilentlyContinue | ForEach-Object {
        $q = $_.'HardwareInformation.qwMemorySize'; if ($q) { $m = [int64]$q / 1MB; if ($m -gt $vr) { $vr = $m } }
    }
    $ram = [int]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $kind = ''
    if (@($g | Where-Object { $_ -match 'NVIDIA' }).Count) { $kind = 'nvidia' }
    elseif (@($g | Where-Object { $_ -match 'AMD|Radeon' }).Count) { $kind = 'amd' }
    elseif (@($g | Where-Object { $_ -match 'Intel' }).Count) { $kind = 'intel' }
    return @{ Names = ($g -join ' + '); Kind = $kind; VramMB = [int]$vr; RamGB = $ram }
}

# ---------------------------------------------------------------------------
#  IA : Ollama + modèle
# ---------------------------------------------------------------------------
function Find-Ollama {
    foreach ($p in @((Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe'), (Join-Path $env:ProgramFiles 'Ollama\ollama.exe'))) {
        if (Test-Path -LiteralPath $p) { return $p }
    }
    $c = Get-Command ollama.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    return ''
}
function Get-OllamaTags {
    try {
        $rq = [Net.HttpWebRequest]::Create('http://127.0.0.1:11434/api/tags'); $rq.Proxy = $null; $rq.Timeout = 3000
        $rs = $rq.GetResponse(); $sr = New-Object IO.StreamReader($rs.GetResponseStream()); $t = $sr.ReadToEnd(); $sr.Close(); $rs.Close()
        return @((ConvertFrom-Json $t).models | ForEach-Object { [string]$_.name })
    } catch { return $null }
}

function Install-Ia($hw) {
    $exe = Find-Ollama
    if (-not $exe) {
        $setup = Join-Path $TmpDir 'OllamaSetup.exe'
        Get-File 'https://ollama.com/download/OllamaSetup.exe' $setup 'Ollama (moteur IA, ~1 Go)'
        Log 'Installation silencieuse de Ollama...' Cyan
        $p = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT', '/NORESTART', '/SUPPRESSMSGBOXES' -PassThru -Wait
        Log ("  installateur Ollama terminé (code $($p.ExitCode))")
        for ($i = 0; $i -lt 30 -and -not (Find-Ollama); $i++) { Start-Sleep -Seconds 1 }
        $exe = Find-Ollama
        if (-not $exe) { throw "Ollama ne s'est pas installé (code $($p.ExitCode)) : ollama.exe introuvable après l'installation." }
    }
    Log ("Ollama : $exe") Green

    # Serveur local (127.0.0.1 seulement) : démarré seulement s'il ne tourne pas déjà.
    $tags = Get-OllamaTags
    if ($null -eq $tags) {
        Log 'Démarrage du moteur Ollama...' Cyan
        $app = Join-Path (Split-Path -Parent $exe) 'ollama app.exe'
        if (Test-Path -LiteralPath $app) { Start-Process -FilePath $app | Out-Null }
        else { Start-Process -FilePath $exe -ArgumentList 'serve' -WindowStyle Hidden | Out-Null }
        for ($i = 0; $i -lt 60 -and $null -eq $tags; $i++) { Start-Sleep -Seconds 1; $tags = Get-OllamaTags }
        if ($null -eq $tags -and (Test-Path -LiteralPath $app)) {
            Start-Process -FilePath $exe -ArgumentList 'serve' -WindowStyle Hidden | Out-Null
            for ($i = 0; $i -lt 30 -and $null -eq $tags; $i++) { Start-Sleep -Seconds 1; $tags = Get-OllamaTags }
        }
        if ($null -eq $tags) { throw "Le moteur Ollama ne répond pas sur 127.0.0.1:11434 après 90 s." }
    }
    Log 'Moteur Ollama : répond.' Green

    # Modèle adapté au PC (même règle que l'installateur), réglage existant respecté.
    $cfgDir = Join-Path $DataDir 'ai-launcher'; New-Item -ItemType Directory -Force $cfgDir | Out-Null
    $cfg = Join-Path $cfgDir 'config.json'
    $mode = ''
    if (Test-Path -LiteralPath $cfg) { try { $mode = [string](Get-Content -LiteralPath $cfg -Raw | ConvertFrom-Json).Mode } catch { } }
    if (@('precise', 'rapide') -notcontains $mode) {
        $mode = $(if ($hw.VramMB -ge 8000 -and $hw.RamGB -ge 16) { 'precise' } else { 'rapide' })
        Write-Text $cfg ('{"Mode":"' + $mode + '","Last":""}')
    }
    $model = $(if ($mode -eq 'precise') { 'qwen2.5-coder:7b' } else { 'qwen3-vl:4b-instruct' })
    if ($tags -contains $model) { Log ("Modèle $model : déjà présent.") Green; return "Ollama + modèle $model prêts" }
    for ($try = 1; $try -le 3 -and -not ($tags -contains $model); $try++) {
        Log ("Téléchargement du modèle $model (essai $try/3, plusieurs minutes)...") Cyan
        $pp = Start-Process -FilePath $exe -ArgumentList 'pull', $model -NoNewWindow -PassThru -Wait
        Log ("  ollama pull : code $($pp.ExitCode)")
        $tags = Get-OllamaTags
        if (-not ($tags -contains $model) -and $try -lt 3) { Start-Sleep -Seconds 5 }
    }
    if (-not ($tags -contains $model)) { throw "Le modèle $model n'a pas pu être téléchargé (absent de la liste Ollama)." }
    return "Ollama + modèle $model prêts (vérifié)"
}

# ---------------------------------------------------------------------------
#  Projets
# ---------------------------------------------------------------------------
$Projects = @{
    vodka = @{
        Id = 'vodka'; Name = 'Vodka (NVIDIA)'; Dir = 'vodka'; Engine = 'Vodka'; Exe = 'vodka.exe'
        Repo = 'https://github.com/skuza-oss/vodka.git'
        Zip = 'https://github.com/skuza-oss/vodka/releases/download/v0.5.3/vodka-win64.zip'
        Sums = 'https://github.com/skuza-oss/vodka/releases/download/v0.5.3/SHA256SUMS.txt'
        Modele = 'vodka-Play-Kerwan.ps1.modele'
        Root = "Dossier de lancement de VODKA pour le launcher KERWAN.`r`nLe moteur, son cache et ses sauvegardes sont dans ..\Vodka.`r`n"
        Need = @('vodka.exe', 'D3D12\D3D12Core.dll', 'streamline\sl.interposer.dll')
    }
    larpv3 = @{
        Id = 'larpv3'; Name = 'LARP V3 (AMD)'; Dir = 'larp-v3'; Engine = 'Larp'; Exe = 'bin\larp.exe'
        Repo = 'https://github.com/larpcity/larp.git'
        Zip = 'https://github.com/larpcity/larp/releases/download/v1.3.0/larp-v1.3.0-amd-windows-amd-FULL.zip'
        ZipSha = 'E767D83F171E1FBBE5526382F6FC766B973D24FCB01E4C45D59FA1BDEA256F73'
        ExeSha = '31DC46A7A7C46732B7B8BCA0A7E2EFE91008FC9C763ECA566B15E85564D41E4B'
        Modele = 'larp-v3-amd-Play-Kerwan.ps1.modele'
        Root = "Dossier de lancement de LARP V3 (AMD) pour le launcher KERWAN.`r`nLe jeu, son cache et ses sauvegardes sont dans ..\Larp.`r`n"
        Need = @('bin\larp.exe', 'bin\D3D12\D3D12Core.dll', 'bin\fsr')
    }
}

function Get-Paths($p) {
    $d = Join-Path $AppDir $p.Dir
    return @{ Dir = $d; Engine = (Join-Path $d $p.Engine); Lanceur = (Join-Path $d 'lanceur') }
}

# Vérification réelle : moteur, fichiers d'exécution, script de lancement, repère, lien moteur.
function Test-ProjectReady($p) {
    $x = Get-Paths $p; $miss = @()
    foreach ($n in $p.Need) { if (-not (Test-Path -LiteralPath (Join-Path $x.Engine $n))) { $miss += ($p.Engine + '\' + $n) } }
    foreach ($n in @('Play-Kerwan.ps1', '.larp-root', 'target\release\larp.exe')) { if (-not (Test-Path -LiteralPath (Join-Path $x.Lanceur $n))) { $miss += ('lanceur\' + $n) } }
    if ($p.ExeSha -and (Test-Path -LiteralPath (Join-Path $x.Engine $p.Exe))) {
        if ((Get-Sha (Join-Path $x.Engine $p.Exe)) -ne $p.ExeSha) { $miss += ($p.Exe + ' (empreinte SHA-256 différente de la version officielle)') }
    }
    return $miss
}

function Install-Engine($p) {
    $x = Get-Paths $p
    New-Item -ItemType Directory -Force $x.Dir | Out-Null
    $zip = Join-Path $TmpDir ($p.Id + '.zip')
    Get-File $p.Zip $zip ($p.Name + ' (source officielle)')
    $want = $p.ZipSha
    if ($p.Sums) {
        $sums = Join-Path $TmpDir ($p.Id + '-SHA256SUMS.txt')
        Get-File $p.Sums $sums ($p.Name + ' - sommes SHA-256')
        $leaf = Split-Path -Leaf $p.Zip
        $ln = @(Get-Content -LiteralPath $sums | Where-Object { $_ -match [regex]::Escape($leaf) }) | Select-Object -First 1
        if ($ln -match '([0-9A-Fa-f]{64})') { $want = $Matches[1].ToUpper() }
    }
    if (-not $want) { throw "Empreinte SHA-256 officielle introuvable pour $($p.Name)." }
    $got = Get-Sha $zip
    if ($got -ne $want) { throw "Archive $($p.Name) corrompue ou modifiée (SHA-256 $got au lieu de $want). Relance la réparation." }
    Log 'Empreinte SHA-256 de l''archive : conforme.' Green
    $ex = Join-Path $TmpDir ($p.Id + '-x')
    if (Test-Path -LiteralPath $ex) { Rename-Item -LiteralPath $ex -NewName ($p.Id + '-x-' + $Stamp) }
    Log 'Extraction...' Cyan
    Expand-To $zip $ex
    $exeLeaf = Split-Path -Leaf $p.Exe
    $hit = Get-ChildItem -LiteralPath $ex -Recurse -File -Filter $exeLeaf | Select-Object -First 1
    if (-not $hit) { throw "Structure inattendue : $exeLeaf absent de l'archive $($p.Name)." }
    $root = $hit.Directory.FullName
    if ($p.Exe -like 'bin\*') { $root = Split-Path -Parent $root }
    if (Test-Path -LiteralPath $x.Engine) { Rename-Item -LiteralPath $x.Engine -NewName ($p.Engine + '-ancien-' + $Stamp); Log ("Ancien dossier gardé : $($p.Engine)-ancien-$Stamp") Yellow }
    Move-Item -LiteralPath $root -Destination $x.Engine
    Log ("Moteur installé : " + $x.Engine) Green
}

function Install-Runtimes($p) {
    # Vodka : runtimes officiels (D3D12 Agility, Streamline, DLSS...) via son propre script.
    $x = Get-Paths $p
    $gr = Join-Path $x.Engine 'scripts\get-runtimes.ps1'
    if (-not (Test-Path -LiteralPath $gr)) { throw 'scripts\get-runtimes.ps1 absent du paquet Vodka.' }
    Log 'Runtimes officiels de Vodka (D3D12, Streamline, DLSS, FSR...)...' Cyan
    $ErrorActionPreference = 'Continue'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $gr -Destination $x.Engine 2>&1 | ForEach-Object { Log ('  ' + [string]$_) }
    $rc = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($rc -ne 0) { Log ("  get-runtimes.ps1 a terminé avec le code $rc") Yellow }
}

function Install-Glue($p) {
    $x = Get-Paths $p
    New-Item -ItemType Directory -Force $x.Lanceur | Out-Null
    $src = Join-Path $Modeles $p.Modele
    if (-not (Test-Path -LiteralPath $src)) { throw "Modèle de lancement manquant : $src (réinstalle le launcher)." }
    Copy-Item -LiteralPath $src -Destination (Join-Path $x.Lanceur 'Play-Kerwan.ps1') -Force
    $maj = Join-Path $Modeles ($p.Id + '-Maj-Vodka.ps1.modele')
    if (Test-Path -LiteralPath $maj) { Copy-Item -LiteralPath $maj -Destination (Join-Path $x.Lanceur 'Maj-Vodka.ps1') -Force }
    Write-Text (Join-Path $x.Lanceur '.larp-root') $p.Root
    Set-EngineMarker $x.Lanceur (Join-Path $x.Engine $p.Exe)
}

# --- Déclaration dans le launcher (versions.json + dossier du projet), avec sauvegarde ---
$script:Backed = @{}
function Backup-Once([string]$f) {
    if ($script:Backed[$f] -or -not (Test-Path -LiteralPath $f)) { return }
    Copy-Item -LiteralPath $f -Destination ($f + '.avant-installation-' + $Stamp) -Force
    $script:Backed[$f] = $true
}
function Read-Versions {
    $f = Join-Path $DataDir 'versions.json'
    $l = New-Object System.Collections.ArrayList
    if (Test-Path -LiteralPath $f) {
        try { $j = (Get-Content -LiteralPath $f -Raw -Encoding UTF8) | ConvertFrom-Json; foreach ($o in $j) { if ($o -and [string]$o.Id) { [void]$l.Add($o) } } }
        catch { Backup-Once $f; Log 'versions.json illisible : sauvegardé puis recréé.' Yellow; $l.Clear() }
    }
    return , $l
}
function Save-VersionsList($l) {
    $f = Join-Path $DataDir 'versions.json'
    Backup-Once $f
    Write-Text $f (ConvertTo-Json -InputObject @($l.ToArray()) -Depth 4)
}
function Register-Project($p) {
    $x = Get-Paths $p
    $l = Read-Versions
    foreach ($o in @($l)) { if ([string]$o.Id -eq $p.Id) { [void]$l.Remove($o) } }
    [void]$l.Add([pscustomobject][ordered]@{
        Id = $p.Id; Name = $p.Name; Repo = $p.Repo; Dir = $p.Dir; Type = 'auto'; Pkg = 'larp'; Local = '1'; Manual = '1'
        Kind = 'ps1'; StartFile = 'Play-Kerwan.ps1'; Args = '-Exe {GAME}'; Workdir = $x.Lanceur
        DetKind = 'ps1'; DetFile = 'Play-Kerwan.ps1'; DetArgs = '-Exe {GAME}'
    })
    Save-VersionsList $l
    $pf = Join-Path $DataDir ('project-' + $p.Id + '.txt')
    Backup-Once $pf
    Write-Text $pf $x.Lanceur
    Log ("Déclaré dans le launcher : $($p.Name) -> $($x.Lanceur)") Green
}
# Une entrée déjà enregistrée dont le dossier ne contient pas le vrai moteur (ex. dossier de construction) est retirée.
function Remove-BrokenEntry($p) {
    $pf = Join-Path $DataDir ('project-' + $p.Id + '.txt')
    $l = Read-Versions
    $e = @($l | Where-Object { [string]$_.Id -eq $p.Id -and [string]$_.Removed -ne '1' })
    if (-not $e.Count -and -not (Test-Path -LiteralPath $pf)) { return }
    $dir = ''
    if (Test-Path -LiteralPath $pf) { $dir = ([string](Get-Content -LiteralPath $pf -TotalCount 1)).Trim().Trim('"') }
    $engineOk = $dir -and (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $dir) ($p.Engine + '\' + $p.Exe)))
    if ($engineOk) { return }
    foreach ($o in $e) { [void]$l.Remove($o) }
    Save-VersionsList $l
    if (Test-Path -LiteralPath $pf) { Backup-Once $pf; Rename-Item -LiteralPath $pf -NewName ('project-' + $p.Id + '.txt.invalide-' + $Stamp) }
    Log ("Entrée invalide retirée du launcher : $($p.Name) (dossier sans moteur : $dir)") Yellow
}
# Projet affiché à l'ouverture du launcher : celui qui vient d'être installé, si le choix actuel n'est pas installé.
function Set-DefaultVersion([string]$id) {
    $f = Join-Path $DataDir 'settings.json'
    $o = $null
    if (Test-Path -LiteralPath $f) { try { $o = Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $o = $null } }
    if ($null -eq $o) { $o = [pscustomobject]@{} }
    $cur = [string]$o.VERSION
    if ($cur -eq $id) { return }
    if ($cur -and ($cur -notin @('victory', 'vodka', 'larpv3'))) {
        $pf = Join-Path $DataDir ('project-' + $cur + '.txt')
        if (Test-Path -LiteralPath $pf) { $d = ([string](Get-Content -LiteralPath $pf -TotalCount 1)).Trim(); if ($d -and (Test-Path -LiteralPath $d)) { return } }
    }
    if ($cur -in @('vodka', 'larpv3') -and $cur -ne $id) { if (-not (Test-ProjectReady $Projects[$cur]).Count) { return } }
    Backup-Once $f
    if ($o.PSObject.Properties.Name -contains 'VERSION') { $o.VERSION = $id } else { $o | Add-Member -NotePropertyName VERSION -NotePropertyValue $id }
    Write-Text $f (ConvertTo-Json -InputObject $o -Depth 8)
    Log ("Projet sélectionné par défaut dans le launcher : $id") Green
}

function Install-Project($p) {
    Remove-BrokenEntry $p
    # Déjà installé et utilisé ailleurs (ex. dossier du joueur avec ses sauvegardes et son cache) : on le garde, rien n'est réinstallé ni redirigé.
    $pf0 = Join-Path $DataDir ('project-' + $p.Id + '.txt')
    if (Test-Path -LiteralPath $pf0) {
        $cur = ([string](Get-Content -LiteralPath $pf0 -TotalCount 1)).Trim().Trim('"')
        $x0 = Get-Paths $p
        if ($cur -and ($cur.TrimEnd('\') -ne $x0.Lanceur.TrimEnd('\')) -and (Test-Path -LiteralPath (Join-Path $cur 'Play-Kerwan.ps1')) -and (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $cur) ($p.Engine + '\' + $p.Exe)))) {
            Log ("Déjà installé et utilisé par le launcher : $cur (gardé tel quel, sauvegardes et cache compris).") Green
            return ("déjà installé dans " + (Split-Path -Parent $cur))
        }
    }
    $x = Get-Paths $p
    $exeP = Join-Path $x.Engine $p.Exe
    $bad = $false
    if ((Test-Path -LiteralPath $exeP) -and $p.ExeSha -and ((Get-Sha $exeP) -ne $p.ExeSha)) { $bad = $true; Log 'Moteur présent mais différent de la version officielle : réinstallation.' Yellow }
    if (-not (Test-Path -LiteralPath $exeP) -or $bad) { Install-Engine $p } else { Log ("Moteur déjà présent : $exeP") Green }
    if ($p.Id -eq 'vodka') {
        $rtMiss = @($p.Need | Where-Object { $_ -ne 'vodka.exe' -and -not (Test-Path -LiteralPath (Join-Path $x.Engine $_)) })
        if ($rtMiss.Count) { Install-Runtimes $p }
    }
    Install-Glue $p
    $miss = @(Test-ProjectReady $p)
    if ($miss.Count) { throw ("Installation incomplète, fichiers manquants : " + ($miss -join ', ')) }
    # Le moteur démarre-t-il ? (sans le jeu : simple affichage de l'aide)
    $rc = Test-EngineRuns $exeP
    if ($rc -eq -1073741515) {
        # 0xC0000135 : DLL introuvable. Sur un Windows neuf, c'est le runtime Visual C++ de Microsoft.
        Install-VcRedist
        $rc = Test-EngineRuns $exeP
    }
    if ($rc -ne 0) { throw ("Le moteur ne démarre pas sur ce PC (" + $p.Exe + " --help : code $rc). Il manque peut-être le Visual C++ Redistributable ou un pilote graphique à jour.") }
    Log 'Moteur exécutable sur ce PC : OK (--help).' Green
    Register-Project $p
    Set-DefaultVersion $p.Id
    return ("installé et vérifié dans " + $x.Dir)
}

# ---------------------------------------------------------------------------
#  Déroulement + résumé + réparation
# ---------------------------------------------------------------------------
$hw = Get-Hardware
if ($Gpu) { $hw.Kind = $Gpu.ToLower() }
Log ''
Log '=== KERWAN Launcher : installation / réparation ===' Cyan
Log ("Dossier : $AppDir")
Log ("Carte graphique : " + $(if ($hw.Names) { $hw.Names } else { 'inconnue' }) + "  |  mémoire vidéo $($hw.VramMB) Mo  |  RAM $($hw.RamGB) Go")

$steps = New-Object System.Collections.ArrayList
if ($Ia) { [void]$steps.Add('ia') }
if ($Projets) {
    switch ($hw.Kind) {
        'nvidia' { [void]$steps.Add('vodka') }
        'amd' { [void]$steps.Add('larpv3') }
        default { [void]$steps.Add('gpu') }
    }
}

if ($Projets) {
    foreach ($k in $Projects.Keys) { try { Remove-BrokenEntry $Projects[$k] } catch { Log ('Nettoyage impossible (' + $k + ') : ' + $_.Exception.Message) Yellow } }
}

$results = [ordered]@{}
while ($true) {
    foreach ($s in @($steps)) {
        if ($results.Contains($s) -and $results[$s].Ok) { continue }
        Log ''
        try {
            switch ($s) {
                'ia' { Log '--- IA locale (Ollama) ---' Cyan; $r = Install-Ia $hw; $results[$s] = @{ Name = 'IA (Ollama)'; Ok = $true; Msg = $r } }
                'gpu' { throw ("Carte graphique non prise en charge (" + $(if ($hw.Names) { $hw.Names } else { 'inconnue' }) + ") : Vodka demande une carte NVIDIA RTX, LARP V3 (AMD) une carte AMD Radeon.") }
                default { $p = $Projects[$s]; Log ("--- $($p.Name) ---") Cyan; $r = Install-Project $p; $results[$s] = @{ Name = $p.Name; Ok = $true; Msg = $r } }
            }
        } catch {
            $nm = $(if ($s -eq 'ia') { 'IA (Ollama)' } elseif ($s -eq 'gpu') { 'Jeu' } else { $Projects[$s].Name })
            $results[$s] = @{ Name = $nm; Ok = $false; Msg = $_.Exception.Message }
            Log ("ERREUR : " + $_.Exception.Message) Red
        }
    }
    Log ''
    Log '=== Résumé ===' Cyan
    $fail = 0
    foreach ($k in $results.Keys) {
        $r = $results[$k]
        if ($r.Ok) { Log ("  OK      " + $r.Name + " : " + $r.Msg) Green } else { $fail++; Log ("  ÉCHEC   " + $r.Name + " : " + $r.Msg) Red }
    }
    try { Write-Text (Join-Path $DataDir 'installation-etat.json') (ConvertTo-Json -InputObject @($results.Values | ForEach-Object { [pscustomobject]$_ }) -Depth 3) } catch { }
    Log ("Journal complet : $LogFile")
    if ($fail -eq 0) {
        Log ''
        Log 'Tout est prêt. Ouvre KERWAN Launcher, choisis le dossier du jeu, puis clique sur JOUER.' Green
        if (-not $NoPause) { Write-Host ''; Write-Host 'Cette fenêtre se ferme dans 10 secondes.'; Start-Sleep -Seconds 10 }
        exit 0
    }
    if ($NoPause) { exit 1 }
    if (($results.Keys | Where-Object { -not $results[$_].Ok }) -eq 'gpu' -and $fail -eq 1) { Write-Host ''; Write-Host 'Appuie sur Entrée pour fermer.'; [void](Read-Host); exit 1 }
    Write-Host ''
    Write-Host 'R + Entrée = réparer automatiquement (réessayer ce qui a échoué)   |   Entrée = fermer' -ForegroundColor Yellow
    $a = Read-Host
    if ($a -notmatch '^[rR]') {
        Write-Host "Tu pourras réparer plus tard : menu Démarrer > KERWAN Launcher > « Réparer l'installation »." -ForegroundColor Yellow
        Start-Sleep -Seconds 4
        exit 1
    }
}
