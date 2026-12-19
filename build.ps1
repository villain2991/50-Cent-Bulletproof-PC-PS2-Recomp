# Run by the launcher in the background: fetches the engine and build tools if missing, then builds the game.
param([Parameter(Mandatory)][string]$Iso, [Parameter(Mandatory)][string]$Name, [switch]$Fps60, [switch]$NoExplore, [switch]$Wide)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# ps2-native-recomp (MIT), pinned to the version this launcher was written against.
$Commit = '3f20af64d60e9f5de98cf018c27e54cdb45672f9'
$Engine = Join-Path $PSScriptRoot 'engine'

function Step([string]$text) { Write-Host "== $text" }
function Assert-Exit([string]$what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" } }

try {
    if (-not (Test-Path -LiteralPath (Join-Path $Engine 'scripts\port.sh'))) {
        Step 'Downloading the recompiler'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $temp = Join-Path $PSScriptRoot '.download'
        if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
        [void](New-Item -ItemType Directory -Path $temp)
        $zip = Join-Path $temp 'engine.zip'
        Invoke-WebRequest -UseBasicParsing "https://github.com/exoteric33/ps2-native-recomp/archive/$Commit.zip" -OutFile $zip
        Expand-Archive -LiteralPath $zip -DestinationPath $temp
        if (Test-Path -LiteralPath $Engine) { Remove-Item -LiteralPath $Engine -Recurse -Force }
        Move-Item -LiteralPath (Join-Path $temp "ps2-native-recomp-$Commit") -Destination $Engine
        Remove-Item -LiteralPath $temp -Recurse -Force
    }

    Step 'Getting the build tools (about 312 MB the first time)'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Engine 'scripts\portable.ps1')
    Assert-Exit 'Downloading the build tools'

    # In its own scope: env.ps1 has variables of its own, which would overwrite $Name. The PATH change still applies.
    & { . (Join-Path $Engine 'tools\portable\env.ps1') -Quiet }
    $bash = Join-Path $Engine 'tools\portable\mingit\usr\bin\bash.exe'
    $scripts = (Join-Path $Engine 'scripts').Replace('\', '/')

    # port.sh reuses an existing disc.iso, so drop the link left from an earlier build (the original file stays).
    $link = Join-Path $Engine "games\$Name\disc.iso"
    if ((Test-Path -LiteralPath $link) -and ($link -ne $Iso)) { Remove-Item -LiteralPath $link -Force }

    # 60 FPS and widescreen: sections of PCSX2's community patch file for the US disc, translated into the game by port.sh.
    $patch = @()
    $wanted = @()
    if ($Fps60) { $wanted += '60\s*FPS' }
    if ($Wide) { $wanted += 'Widescreen' }
    if ($wanted.Count -gt 0) {
        Step 'Getting the game patches'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $file = Join-Path $Engine 'SLUS-21315_E24FC804.pnach'
        Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/PCSX2/pcsx2_patches/main/patches/SLUS-21315_E24FC804.pnach' -OutFile $file
        $patch = @('--pnach', $file.Replace('\', '/'))
        $headers = @(Get-Content -LiteralPath $file | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\[.*\]$' })
        foreach ($want in $wanted) {
            $header = $headers | Where-Object { $_ -match $want } | Select-Object -First 1
            if (-not $header) { throw "The patch file has no section matching '$want'." }
            $patch += @('--pnach-section', $header.Substring(1, $header.Length - 2))
        }
    }

    $extra = @()
    if ($NoExplore) { $extra = @('--no-explore') }

    $ErrorActionPreference = 'Continue'
    Step 'Preparing the translator'
    & $bash "$scripts/setup.sh" --native-only
    Assert-Exit 'Preparing the translator'

    # Bulletproof PC's own changes to the recompiler (mouse, menu, cursor), then the game's icon for the program.
    Step 'Applying the Bulletproof PC changes'
    & python -I (Join-Path $PSScriptRoot 'patches\bpc_patch.py') $Engine
    Assert-Exit 'Applying the Bulletproof PC changes'
    $icon = Join-Path $PSScriptRoot 'assets\bulletproof.ico'
    if ((Test-Path -LiteralPath $icon) -and (Test-Path -LiteralPath (Join-Path $Engine 'assets'))) {
        $target = Join-Path $Engine 'assets\icon.ico'
        Copy-Item -LiteralPath $icon -Destination $target -Force
        (Get-Item -LiteralPath $target).LastWriteTime = Get-Date   # the copy keeps the old date of the file, and the build would not notice a new icon
        # the icon is packed into the program as a resource object; an earlier build left one with the recompiler's crab, so it must go
        foreach ($stale in @(Get-ChildItem -LiteralPath $Engine -Recurse -Filter '*.rc.obj' -ErrorAction SilentlyContinue)) { Remove-Item -LiteralPath $stale.FullName -Force -ErrorAction SilentlyContinue }
    }

    Step 'Building the game'
    & $bash "$scripts/port.sh" $Name $Iso.Replace('\', '/') --native-only @extra @patch
    Assert-Exit 'Building the game'
    exit 0
}
catch {
    Write-Host "ERROR: $_"
    exit 1
}
