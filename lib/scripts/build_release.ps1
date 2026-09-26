[CmdletBinding()]
param(
    [ValidateSet('all', 'android', 'windows')]
    [string]$Target = 'all'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$releaseDir = Join-Path $repoRoot 'build\releases'

$fvm = Get-Command fvm -ErrorAction SilentlyContinue
if ($null -ne $fvm) {
    $flutterCommand = $fvm.Source
    $flutterPrefix = @('flutter')
}
else {
    $flutter = Get-Command flutter -ErrorAction SilentlyContinue
    if ($null -eq $flutter) {
        throw 'FVM or Flutter was not found in PATH.'
    }
    $flutterCommand = $flutter.Source
    $flutterPrefix = @()
}

function Invoke-Flutter {
    param(
        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    $commandArguments = @($flutterPrefix) + $Arguments
    Write-Host "`n> $flutterCommand $($commandArguments -join ' ')" -ForegroundColor Cyan
    & $flutterCommand @commandArguments
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter command failed with exit code $LASTEXITCODE."
    }
}

function Assert-Artifact {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [Parameter(Mandatory)]
        [string]$Name
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "$Name finished, but the expected artifact was not found: $Path"
    }

    $item = Get-Item -LiteralPath $Path
    $size = if ($item.PSIsContainer) {
        'directory'
    }
    else {
        '{0:N2} MB' -f ($item.Length / 1MB)
    }
    Write-Host "[done] $Name`: $($item.FullName) ($size)" -ForegroundColor Green
}

function New-ReleaseMetadata {
    param(
        [switch]$Android
    )

    $pubspec = Get-Content -LiteralPath (Join-Path $repoRoot 'pubspec.yaml') -Raw
    $versionMatch = [regex]::Match($pubspec, '(?m)^\s*version:\s*([\d.]+)')
    if (-not $versionMatch.Success) {
        throw 'Version was not found in pubspec.yaml.'
    }

    $versionName = $versionMatch.Groups[1].Value
    $versionCode = (& git rev-list --count HEAD).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw 'Unable to read the Git commit count.'
    }
    $commitHash = (& git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw 'Unable to read the Git commit hash.'
    }
    if ($Android) {
        $versionName = "$versionName-$($commitHash.Substring(0, 9))"
    }

    $config = [ordered]@{
        'pili.name' = $versionName
        'pili.code' = [int]$versionCode
        'pili.hash' = $commitHash
        'pili.time' = [int]([DateTimeOffset]::Now.ToUnixTimeSeconds())
    } | ConvertTo-Json -Compress
    $configPath = Join-Path $repoRoot 'pili_release.json'
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText($configPath, $config, $utf8NoBom)

    return [pscustomobject]@{
        ConfigPath = $configPath
        VersionName = $versionName
        VersionCode = $versionCode
    }
}

function Invoke-AndroidBuild {
    $metadata = New-ReleaseMetadata -Android
    Invoke-Flutter @(
        'build',
        'apk',
        '--release',
        '--split-per-abi',
        '--target-platform',
        'android-arm64',
        '--build-name',
        $metadata.VersionName,
        '--build-number',
        $metadata.VersionCode,
        "--dart-define-from-file=$($metadata.ConfigPath)",
        '--no-pub'
    )

    $apk = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk'
    Assert-Artifact -Path $apk -Name 'Android arm64-v8a Release APK'
}

function Invoke-WindowsBuild {
    $metadata = New-ReleaseMetadata
    $previousParallelLevel = $env:CMAKE_BUILD_PARALLEL_LEVEL
    try {
        $env:CMAKE_BUILD_PARALLEL_LEVEL = '1'
        Invoke-Flutter @(
            'build',
            'windows',
            '--release',
            '--build-name',
            $metadata.VersionName,
            '--build-number',
            $metadata.VersionCode,
            "--dart-define-from-file=$($metadata.ConfigPath)",
            '--no-pub'
        )
    }
    finally {
        $env:CMAKE_BUILD_PARALLEL_LEVEL = $previousParallelLevel
    }

    $windowsOutput = Join-Path $repoRoot 'build\windows\x64\runner\Release'
    $windowsExecutable = Join-Path $windowsOutput 'piliplus.exe'
    Assert-Artifact -Path $windowsExecutable -Name 'Windows x64 Release'

    New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
    $windowsZip = Join-Path $releaseDir 'PiliPlus-windows-x64-release.zip'
    Compress-Archive -Path (Join-Path $windowsOutput '*') `
        -DestinationPath $windowsZip `
        -CompressionLevel Optimal `
        -Force
    Assert-Artifact -Path $windowsZip -Name 'Windows x64 Portable ZIP'
}

Push-Location $repoRoot
try {
    Write-Host "Using Flutter: $flutterCommand $($flutterPrefix -join ' ')" -ForegroundColor DarkGray
    Invoke-Flutter @('pub', 'get')

    if ($Target -in @('all', 'android')) {
        Invoke-AndroidBuild
    }
    if ($Target -in @('all', 'windows')) {
        Invoke-WindowsBuild
    }

    Write-Host "`nRelease builds completed." -ForegroundColor Green
}
finally {
    Pop-Location
}
