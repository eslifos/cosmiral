# Switches the web that the server serves to a new version without breaking pages that are already open
# (informe 2026-11-30, X1). The same steps as actualizar-web.sh:
#  1. The new web is copied into its own folder (versions\<id>), never over the one being served.
#  2. The hashed files (*.<hash>.bundle.js, *.chunk.js, *.css, fonts...) of the version being served that the new
#     one no longer has are added to it, and kept for at least -Dias days after they stop being used.
#  3. index.html and serviceworker.js are the last files written.
#  4. The junction the server uses as --webdir is switched at the end.
param(
    [Parameter(Mandatory)][string]$Nueva,
    [Parameter(Mandatory)][string]$Versiones,
    [Parameter(Mandatory)][string]$Enlace,
    [int]$Dias = 7
)
$ErrorActionPreference = 'Stop'
$manifiesto = '.cosmic-heredados'
$entrada = @('index.html', 'serviceworker.js')
$hash = '\.[0-9a-f]{16,}\.|\.chunk\.js$|\.css$'

function Get-Relativos([string]$dir) {
    $base = (Get-Item -LiteralPath $dir).FullName.TrimEnd('\') + '\'
    Get-ChildItem -LiteralPath $dir -Recurse -File -Force | ForEach-Object { $_.FullName.Substring($base.Length) }
}

function Test-Union([string]$ruta) {
    $i = Get-Item -LiteralPath $ruta -Force -ErrorAction SilentlyContinue
    return $i -and ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)
}

# Removes only the junction, never what it points to (Remove-Item could empty the target)
function Remove-Union([string]$ruta) {
    if (Test-Union $ruta) { [IO.Directory]::Delete($ruta, $false) }
}

function Get-Destino([string]$ruta) {
    # Windows PowerShell 5.1 returns a list, PowerShell 7 a string
    return [string]@((Get-Item -LiteralPath $ruta -Force).Target)[0]
}

function Switch-Union([string]$destino) {
    Remove-Union "$Enlace.nuevo"
    New-Item -ItemType Junction -Path "$Enlace.nuevo" -Target $destino | Out-Null
    Remove-Union "$Enlace.viejo"
    if (Test-Path -LiteralPath $Enlace) { Rename-Item -LiteralPath $Enlace -NewName (Split-Path "$Enlace.viejo" -Leaf) }
    Rename-Item -LiteralPath "$Enlace.nuevo" -NewName (Split-Path $Enlace -Leaf)
    Remove-Union "$Enlace.viejo"
}

$Nueva = (Get-Item -LiteralPath $Nueva).FullName.TrimEnd('\')
$Enlace = $Enlace.TrimEnd('\')
$Versiones = $Versiones.TrimEnd('\')
if (-not (Test-Path -LiteralPath (Join-Path $Nueva 'index.html'))) { throw "No hay index.html en $Nueva" }

try {
    $Versiones = (New-Item -ItemType Directory -Force -Path $Versiones).FullName.TrimEnd('\')
    # Names, sizes and dates, not contents: reading freshly installed files makes the antivirus scan them (a minute)
    $sha = [Security.Cryptography.SHA256]::Create()
    $lineas = Get-ChildItem -LiteralPath $Nueva -Recurse -File -Force | ForEach-Object {
        "$($_.Length) $($_.LastWriteTimeUtc.Ticks) $($_.FullName.Substring($Nueva.Length))"
    } | Sort-Object -CaseSensitive
    $id = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($lineas -join "`n"))) | Select-Object -First 8 | ForEach-Object { $_.ToString('x2') })
    $destino = Join-Path $Versiones $id

    # The version being served now
    $anterior = $null
    if (Test-Union $Enlace) {
        $anterior = Get-Destino $Enlace
        if (-not (Test-Path -LiteralPath $anterior)) { $anterior = $null }
    } elseif (Test-Path -LiteralPath $Enlace -PathType Container) {
        # Installers before the switch to web-versions put the web straight into {app}\web
        $viejo = Join-Path $Versiones 'anterior'
        if (Test-Path -LiteralPath $viejo) { Remove-Item -LiteralPath $viejo -Recurse -Force }
        Move-Item -LiteralPath $Enlace -Destination $viejo
        $anterior = $viejo
    }
    if ($anterior) { $anterior = (Get-Item -LiteralPath $anterior).FullName.TrimEnd('\') }

    if ($anterior -eq $destino -and (Test-Path -LiteralPath (Join-Path $destino 'index.html'))) {
        Write-Output "La web $id ya está activa"
        exit 0
    }

    $tmp = Join-Path $Versiones ".$id.tmp"
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }

    # 1. The new web, without its entry pages. robocopy returns 0 to 7 when there were no errors
    $excluir = $entrada | ForEach-Object { Join-Path $Nueva $_ }
    robocopy $Nueva $tmp /E /XF @excluir /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy terminó con $LASTEXITCODE" }

    # 2. What the version being served still needs
    $heredados = New-Object System.Collections.Generic.List[string]
    if ($anterior) {
        $desde = @{}
        $m = Join-Path $anterior $manifiesto
        if (Test-Path -LiteralPath $m) {
            foreach ($l in Get-Content -LiteralPath $m) {
                if ($l -match '^(\d+) (.+)$') { $desde[$Matches[2]] = [long]$Matches[1] }
            }
        }
        $ahora = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        $limite = $ahora - $Dias * 86400
        foreach ($f in Get-Relativos $anterior) {
            $nombre = $f -replace '\\', '/'
            if ($nombre.StartsWith('.cosmic-') -or $entrada -contains $nombre -or $nombre -notmatch $hash) { continue }
            $copia = Join-Path $tmp $f
            if (Test-Path -LiteralPath $copia) { continue }
            $t = if ($desde.ContainsKey($nombre)) { $desde[$nombre] } else { $ahora }
            if ($t -lt $limite) { continue }
            New-Item -ItemType Directory -Force -Path (Split-Path $copia) | Out-Null
            Copy-Item -LiteralPath (Join-Path $anterior $f) -Destination $copia
            $heredados.Add("$t $nombre")
        }
    }
    [IO.File]::WriteAllLines((Join-Path $tmp $manifiesto), [string[]]$heredados)

    # 3. The entry pages, now that everything they ask for is in place
    foreach ($e in $entrada) {
        if (Test-Path -LiteralPath (Join-Path $Nueva $e)) { Copy-Item -LiteralPath (Join-Path $Nueva $e) -Destination (Join-Path $tmp $e) }
    }

    if (Test-Path -LiteralPath $destino) { Remove-Item -LiteralPath $destino -Recurse -Force }
    Rename-Item -LiteralPath $tmp -NewName $id

    # 4. The switch
    Switch-Union $destino

    # Older versions are no longer served: what is still needed was copied into the new one.
    # The one that was being served stays until the next update, for requests that were already under way
    Get-ChildItem -LiteralPath $Versiones -Force | Where-Object {
        $_.FullName -ne $destino -and $_.FullName -ne $anterior
    } | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force }

    Write-Output "Web $id activa ($($heredados.Count) archivos de versiones anteriores conservados)"
} catch {
    Write-Error -ErrorAction Continue "No se pudo cambiar la web: $_"
    # Whatever happened, the server must have a web to serve
    if (-not (Test-Path -LiteralPath (Join-Path $Enlace 'index.html'))) {
        Remove-Union $Enlace
        New-Item -ItemType Junction -Path $Enlace -Target $Nueva | Out-Null
    }
    exit 1
}
