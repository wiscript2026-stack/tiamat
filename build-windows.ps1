[CmdletBinding()]
param([string] $Godot = $env:GODOT)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $PSScriptRoot 'Godot'
$logs = Join-Path $root '.qa/tiamat/native'
$dest = Join-Path $PSScriptRoot 'Windows'
$release = Join-Path $dest 'Tiamat.exe'
$staging = Join-Path $logs 'Tiamat.exe'
if (-not $Godot) {
    $Godot = Join-Path $root '.native-tools/Godot_v4.8-stable_win64_console.exe'
    if (-not (Test-Path -LiteralPath $Godot)) {
        $Godot = (Get-Command 'godot' -CommandType Application).Source
    }
}
New-Item -ItemType Directory -Force -Path $logs,$dest | Out-Null

function Invoke-TiamatBuildStep {
    param([string]$Step, [string[]]$Options)
    $file = Join-Path $logs "$Step.log"
    Write-Output "TIAMAT / $Step"
    & $Godot --headless --path $project --log-file $file @Options | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $file)) {
        throw "Godot failed during $Step. See $file"
    }
    $report = Get-Content -LiteralPath $file -Raw
    # Godot 4.7.2 can drop the preceding syllable when the Windows Korean IME commits text.
    if ($Step -eq 'import' -and $report -match '(?m)^Godot Engine v4\.7\.2\b') {
        throw 'Godot 4.7.2 has a Windows IME regression (#123269). Use Godot 4.8 and its matching export templates.'
    }
    if ($report -match '(?m)^(?:SCRIPT |SHADER )?ERROR:') {
        throw "Godot reported an error during $Step. See $file"
    }
    if ($Step -eq 'self-test') {
        if ($report -notmatch 'RESULT \d+/\d+ failed=0') {
            throw "TIAMAT checks did not finish. See $file"
        }
        Write-Output $Matches[0]
    }
}

Invoke-TiamatBuildStep 'import' @('--import')
Invoke-TiamatBuildStep 'self-test' @('--fixed-fps','60','--quit-after','250','--','--self-test')
Invoke-TiamatBuildStep 'credits' @('--script',(Join-Path $PSScriptRoot 'credits.gd'),'--',(Join-Path $logs 'THIRD_PARTY_NOTICES.txt'))
try {
    Invoke-TiamatBuildStep 'export' @('--export-release','Windows Desktop',$staging.Replace('\','/'))
    Copy-Item -LiteralPath $staging -Destination $release -Force
} finally {
    if (Test-Path -LiteralPath $staging -PathType Leaf) {
        Remove-Item -LiteralPath $staging -Force
    }
}
Copy-Item -LiteralPath (Join-Path $logs 'THIRD_PARTY_NOTICES.txt') -Destination $dest -Force
Get-Item -LiteralPath $release | Select-Object FullName,Length
