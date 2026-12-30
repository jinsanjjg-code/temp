$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$work = Join-Path $env:RUNNER_TEMP 'godot-4.8'
$env:APPDATA = Join-Path $env:RUNNER_TEMP 'godot-appdata'
$engineExe = Join-Path $work 'Godot_v4.8-stable_win64_console.exe'
$engineZip = Join-Path $work 'Godot_v4.8-stable_win64.exe.zip'
$templateZip = Join-Path $work 'Godot_v4.8-stable_export_templates.tpz'
$templateRoot = Join-Path $env:APPDATA 'Godot/export_templates/4.8.stable'
$releaseTemplate = Join-Path $templateRoot 'windows_release_x86_64.exe'
$buildDir = Join-Path $repoRoot 'build'
$exe = Join-Path $buildDir 'HighwayDuel.exe'

New-Item -ItemType Directory -Force -Path $work | Out-Null
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null

if (-not (Test-Path -LiteralPath $engineExe)) {
    Write-Host 'Downloading Godot 4.8 stable Windows console editor...'
    Invoke-WebRequest -Uri 'https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip' -OutFile $engineZip
    Expand-Archive -LiteralPath $engineZip -DestinationPath $work -Force
}
if (-not (Test-Path -LiteralPath $engineExe)) {
    $found = Get-ChildItem -LiteralPath $work -Filter 'Godot_v4.8-stable*win64*.exe' -File |
        Sort-Object @{ Expression = { if ($_.Name -match 'console') { 0 } else { 1 } } } |
        Select-Object -First 1
    if (-not $found) { throw "Godot 4.8 Windows x86_64 editor was not found in $work" }
    Copy-Item -LiteralPath $found.FullName -Destination $engineExe -Force
}

if (-not (Test-Path -LiteralPath $releaseTemplate)) {
    Write-Host 'Downloading Godot 4.8 stable export templates...'
    Invoke-WebRequest -Uri 'https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz' -OutFile $templateZip
    $templateExtract = Join-Path $work 'export-templates'
    if (Test-Path -LiteralPath $templateExtract) { Remove-Item -LiteralPath $templateExtract -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $templateExtract | Out-Null
    Expand-Archive -LiteralPath $templateZip -DestinationPath $templateExtract -Force
    $sourceTemplates = Join-Path $templateExtract 'templates'
    if (-not (Test-Path -LiteralPath $sourceTemplates)) {
        $sourceTemplates = Get-ChildItem -LiteralPath $templateExtract -Directory |
            Where-Object { $_.Name -eq 'templates' } |
            Select-Object -ExpandProperty FullName -First 1
    }
    if (-not $sourceTemplates -or -not (Test-Path -LiteralPath $sourceTemplates)) {
        throw 'Godot export templates archive does not contain the templates directory.'
    }
    New-Item -ItemType Directory -Force -Path $templateRoot | Out-Null
    Copy-Item -Path (Join-Path $sourceTemplates '*') -Destination $templateRoot -Recurse -Force
}
if (-not (Test-Path -LiteralPath $releaseTemplate)) {
    throw "Windows x86_64 export template is missing: $releaseTemplate"
}

Write-Host ("Starting Godot editor binary: {0}" -f $engineExe)
$versionOutput = & $engineExe --headless --version 2>&1
$versionExitCode = $LASTEXITCODE
$versionOutput | ForEach-Object { Write-Host $_ }
Write-Host ("Godot version command exit code: {0}" -f $versionExitCode)
if ($versionExitCode -ne 0) { throw "Could not start Godot editor (exit code $versionExitCode)." }
if (($versionOutput -join ' ') -notmatch '4\.8\.stable') {
    throw "Expected Godot 4.8 stable, received: $versionOutput"
}

Write-Host 'Importing project and parsing all GDScript files...'
$importLog = Join-Path $work 'godot-import.log'
& $engineExe --headless --editor --path $repoRoot --import --quit 2>&1 | Tee-Object -FilePath $importLog
if ($LASTEXITCODE -ne 0) { throw "Godot project import failed. See $importLog" }
$parseErrors = Select-String -Path $importLog -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script|Parse Error:'
if ($parseErrors) { throw "GDScript parse errors detected: $($parseErrors -join '; ')" }

Write-Host 'Running a short headless scene smoke test...'
$smokeLog = Join-Path $work 'godot-smoke.log'
& $engineExe --headless --path $repoRoot --quit-after 8 2>&1 | Tee-Object -FilePath $smokeLog
if ($LASTEXITCODE -ne 0) { throw "Headless scene smoke test failed. See $smokeLog" }
$runtimeErrors = Select-String -Path $smokeLog -Pattern 'SCRIPT ERROR|Parse Error|Invalid call|Invalid get index|Node not found'
if ($runtimeErrors) { throw "Runtime errors detected: $($runtimeErrors -join '; ')" }

if (Test-Path -LiteralPath $exe) { Remove-Item -LiteralPath $exe -Force }
Write-Host 'Exporting Windows Desktop x86_64 with embedded PCK...'
& $engineExe --headless --path $repoRoot --export-release 'Windows Desktop' $exe
if ($LASTEXITCODE -ne 0) { throw 'Godot Windows export failed.' }
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'HighwayDuel.exe was not created.' }

$stream = [System.IO.File]::OpenRead($exe)
try {
    $reader = [System.IO.BinaryReader]::new($stream)
    $stream.Position = 0x3C
    $peOffset = $reader.ReadInt32()
    if ($peOffset -lt 0 -or $peOffset -gt ($stream.Length - 6)) { throw 'Invalid PE header offset.' }
    $stream.Position = $peOffset
    $signature = $reader.ReadUInt32()
    $machine = $reader.ReadUInt16()
    if ($signature -ne 0x00004550 -or $machine -ne 0x8664) {
        throw ("Expected AMD64 PE. Signature=0x{0:X8}, machine=0x{1:X4}" -f $signature, $machine)
    }
}
finally { $stream.Dispose() }

$file = Get-Item -LiteralPath $exe
if ($file.Length -lt 10MB) { throw "Exported game executable is unexpectedly small: $($file.Length) bytes" }
Write-Host ("BUILD SUCCEEDED: {0} ({1:N1} MB, Windows x64, embedded PCK, single EXE)" -f $file.FullName, ($file.Length / 1MB))
