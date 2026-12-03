param([string] $CaptureDir, [ValidateSet('pad','keyboard','mouse','touch')] [string] $StartWith = 'pad', [switch] $Menu)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$stage = Join-Path ([IO.Path]::GetTempPath()) ('watergate-test-' + [guid]::NewGuid())
$null = New-Item -ItemType Directory -Path $stage
try {
    # Stage the real entry point, data and callbacks. No test hook in the game.
    Copy-Item "$root\*.lua" $stage
    Move-Item "$stage\main.lua" "$stage\game.lua"
    Copy-Item "$root\assets" $stage -Recurse
    if ($Menu) {
        Copy-Item "$PSScriptRoot\title_menu.lua" "$stage\main.lua"
        $id = 'watchpost-menu-test-' + [guid]::NewGuid()
        & lovec.exe $stage first $id
        if ($LASTEXITCODE -ne 0) { throw 'Menu save test failed' }
        & lovec.exe $stage second $id
    } else {
        Copy-Item "$PSScriptRoot\watergate.lua" "$stage\main.lua"
        Copy-Item "$PSScriptRoot\reference" $stage -Recurse
        & lovec.exe $stage $StartWith --watergate
    }
    $status = $LASTEXITCODE
    if ($CaptureDir) {
        $null = New-Item -ItemType Directory -Path $CaptureDir -Force
        Get-ChildItem "$stage\actual-*.png" | Copy-Item -Destination $CaptureDir
    }
    if ($status -ne 0) { throw "Acceptance failed ($status)" }
} finally { Remove-Item -LiteralPath $stage -Recurse -Force }
