#Requires -Version 5.1
<#
.SYNOPSIS
Builds the Windows x64 release bundle of MediaForge and zips it under target/release/bundle/windows.

.DESCRIPTION
Run from PowerShell on Windows after scripts/build-media-deps-windows.sh has produced
vendor/ffmpeg/windows-x64. Requires Flutter 3.47.0, the Rust 1.88.0 MSVC toolchain through rustup,
Visual Studio 2022 with the "Desktop development with C++" workload, and LLVM (libclang) for the
FFmpeg binding generator.
#>
[CmdletBinding()]
param(
    [string] $LibClangPath = $env:LIBCLANG_PATH
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$ProjectDir = Split-Path -Parent $PSScriptRoot
$FfmpegDir = Join-Path $ProjectDir 'vendor\ffmpeg\windows-x64'
$AppDir = Join-Path $ProjectDir 'app'
$ReleaseDir = Join-Path $AppDir 'build\windows\x64\runner\Release'
$BundleDir = Join-Path $ProjectDir 'target\release\bundle\windows'
$ExpectedFlutterVersion = '3.47.0'

function Assert-Tool([string] $Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Missing required tool on PATH: $Name"
    }
}

Assert-Tool flutter
Assert-Tool cargo
Assert-Tool rustup

if (-not (Test-Path (Join-Path $FfmpegDir 'lib\avcodec.lib'))) {
    throw "Media dependencies are missing in $FfmpegDir; run scripts/build-media-deps-windows.sh from an MSYS2 UCRT64 shell first."
}

if (-not $LibClangPath) {
    $DefaultLlvm = Join-Path ${env:ProgramFiles} 'LLVM\bin'
    if (Test-Path (Join-Path $DefaultLlvm 'libclang.dll')) {
        $LibClangPath = $DefaultLlvm
    } else {
        throw "libclang.dll was not found; install LLVM (winget install LLVM.LLVM) or pass -LibClangPath."
    }
}

$FlutterVersion = (& flutter --version --machine | ConvertFrom-Json).frameworkVersion
if ($FlutterVersion -ne $ExpectedFlutterVersion) {
    throw "Expected Flutter $ExpectedFlutterVersion, found $FlutterVersion."
}

# Contract: ffmpeg-sys-next links through FFMPEG_DIR on Windows, bindgen loads libclang from
# LIBCLANG_PATH, and the bundled DLLs must be on PATH for cargo tests to load them.
$env:FFMPEG_DIR = $FfmpegDir
$env:LIBCLANG_PATH = $LibClangPath
$env:PATH = "$(Join-Path $FfmpegDir 'bin');$env:PATH"

Push-Location $AppDir
try {
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
    & flutter build windows --release
    if ($LASTEXITCODE -ne 0) { throw 'flutter build windows failed.' }
} finally {
    Pop-Location
}

$Executable = Join-Path $ReleaseDir 'mediaforge.exe'
if (-not (Test-Path $Executable)) {
    throw "Build finished without producing $Executable."
}
$MissingLibraries = Get-ChildItem (Join-Path $FfmpegDir 'bin') -Filter '*.dll' |
    Where-Object { -not (Test-Path (Join-Path $ReleaseDir $_.Name)) } |
    ForEach-Object { $_.Name }
if ($MissingLibraries) {
    throw "The bundle lacks media libraries: $($MissingLibraries -join ', ')"
}

$Version = (Select-String -Path (Join-Path $ProjectDir 'Cargo.toml') -Pattern '^version = "([^"]+)"').Matches[0].Groups[1].Value
New-Item -ItemType Directory -Force -Path $BundleDir | Out-Null
$Archive = Join-Path $BundleDir "MediaForge_${Version}_x64.zip"
if (Test-Path $Archive) { Remove-Item $Archive }
Compress-Archive -Path (Join-Path $ReleaseDir '*') -DestinationPath $Archive

Write-Host "Windows bundle: $ReleaseDir"
Write-Host "Archive: $Archive"
