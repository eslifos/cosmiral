param([Parameter(Mandatory)][string]$Setup)
# Installs on the build machine, checks that the service answers, and uninstalls.
$ErrorActionPreference = 'Stop'

$p = Start-Process $Setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -Wait -PassThru
if ($p.ExitCode -ne 0) { throw "El instalador terminó con $($p.ExitCode)" }

$ok = $false
foreach ($i in 1..60) {
    try {
        if ((Invoke-RestMethod 'http://127.0.0.1:8096/health' -TimeoutSec 3) -eq 'Healthy') { $ok = $true; break }
    } catch {
        Write-Verbose 'Todavía no responde'
    }
    Start-Sleep -Seconds 3
}
if (-not $ok) {
    Get-ChildItem "$env:ProgramData\JellyfinCosmic\service-log" -ErrorAction SilentlyContinue | Get-Content -Tail 40
    throw 'El servicio no respondió'
}
if ((Invoke-WebRequest 'http://127.0.0.1:8096/web/index.html' -UseBasicParsing).StatusCode -ne 200) { throw 'La web no respondió' }
if ((Get-Service JellyfinCosmic).StartType -ne 'Automatic') { throw 'El servicio no inicia con Windows' }

# A new web keeps the hashed files of the one being served (informe 2026-11-30, X1)
$app = Join-Path $env:ProgramFiles 'Jellyfin Cosmic'
if (-not ((Get-Item "$app\web" -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw '{app}\web no es una unión' }
$viejo = '99999.0123456789abcdef0123.chunk.js'
Set-Content "$app\web\$viejo" 'viejo'
$nueva = Join-Path $env:RUNNER_TEMP 'web-nueva'
Copy-Item "$app\web-dist" $nueva -Recurse
Set-Content "$nueva\version-nueva.txt" 'nueva'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$app\scripts\actualizar-web.ps1" -Nueva $nueva -Versiones "$app\web-versions" -Enlace "$app\web"
if ($LASTEXITCODE -ne 0) { throw "actualizar-web.ps1 terminó con $LASTEXITCODE" }
foreach ($f in 'version-nueva.txt', $viejo, 'index.html') {
    if ((Invoke-WebRequest "http://127.0.0.1:8096/web/$f" -UseBasicParsing).StatusCode -ne 200) { throw "No se sirve $f después de cambiar la web" }
}

$uninstaller = Join-Path $app 'unins000.exe'
$u = Start-Process $uninstaller -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -Wait -PassThru
if ($u.ExitCode -ne 0) { throw "El desinstalador terminó con $($u.ExitCode)" }
if (-not (Test-Path "$env:ProgramData\JellyfinCosmic\data")) { throw 'Desinstalar borró los datos' }
if ((Test-Path "$app\web") -or (Test-Path "$app\web-versions")) { throw 'Desinstalar dejó la web' }
Write-Output 'Instalación correcta'
