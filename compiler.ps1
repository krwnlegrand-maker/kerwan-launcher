# Compile KERWAN Launcher depuis les sources : launcher .exe (PS2EXE) puis installateur (Inno Setup 6).
# Prérequis : module PowerShell ps2exe (Install-Module ps2exe -Scope CurrentUser) et Inno Setup 6.
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$build = Join-Path $here 'installateur\build'
New-Item -ItemType Directory -Force (Join-Path $build 'projets\modeles') | Out-Null
Copy-Item (Join-Path $here 'installation\kerwan-installation.ps1') (Join-Path $build 'projets\') -Force
Copy-Item (Join-Path $here 'installation\modeles\*') (Join-Path $build 'projets\modeles\') -Force

Import-Module ps2exe
Invoke-ps2exe -inputFile (Join-Path $here 'launcher\KERWAN-Launcher.ps1') -outputFile (Join-Path $build 'KERWAN-Launcher.exe') `
    -noConsole -STA -title 'KERWAN - GTA VI Launcher' -product 'KERWAN Launcher' -company 'KERWAN' `
    -description 'KERWAN GTA VI Launcher' -version '1.0.0.0' -copyright 'KERWAN'

$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 introuvable : installe-le depuis https://jrsoftware.org/isinfo.php' }
& $iscc (Join-Path $here 'installateur\installer.iss')
Write-Host "Installateur créé : $(Join-Path $here 'KERWAN-Launcher-Setup.exe')"
