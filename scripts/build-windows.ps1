[CmdletBinding()]
param(
    [ValidateSet("x64", "arm64")]
    [string]$Arch = "x64",
    [switch]$SkipFrontend,
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Invoke-Checked {
    param(
        [scriptblock]$Command,
        [string]$Label
    )
    & $Command
    if ($LASTEXITCODE -ne 0) {
        throw "$Label failed with exit code $LASTEXITCODE"
    }
}

function Require-Command {
    param([string]$Name)
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Missing required command: $Name"
    }
}

Write-Host "Lumen Windows build ($Arch)" -ForegroundColor Cyan

foreach ($tool in @("cargo", "npm", "tar")) {
    Require-Command $tool
}

if ($env:PROTOC) {
    if (-not (Test-Path $env:PROTOC)) {
        throw "PROTOC points to a missing file: $env:PROTOC"
    }
} elseif (-not (Get-Command protoc -ErrorAction SilentlyContinue)) {
    throw @"
protoc not found.

Install it with one of:
  winget install Google.Protobuf
  choco install protoc

Or set PROTOC to the protoc executable path.
"@
}

if ($Arch -eq "x64") {
    $Target = "x86_64-pc-windows-msvc"
    $ArchLabel = "x64"
    $TargetArgs = @()
    $ReleaseDir = "target/release"
} else {
    $Target = "aarch64-pc-windows-msvc"
    $ArchLabel = "arm64"
    Write-Host "Adding Rust target $Target"
    Require-Command "rustup"
    Invoke-Checked { rustup target add $Target } "rustup target add $Target"
    $TargetArgs = @("--target", $Target)
    $ReleaseDir = "target/$Target/release"
}

if (-not $SkipFrontend) {
    Push-Location frontend
    try {
        if (-not (Test-Path node_modules)) {
            Invoke-Checked { npm ci --no-audit --no-fund } "npm ci"
        }
        Invoke-Checked { npm run build } "npm run build"
    } finally {
        Pop-Location
    }
}

Write-Host "Building GUI and CLI" -ForegroundColor Cyan
Invoke-Checked { cargo build --release @TargetArgs -p lumen-tauri --bin lumen } "cargo build lumen"
Invoke-Checked { cargo build --release @TargetArgs -p lumen-cli --bin lumen-cli } "cargo build lumen-cli"

if (-not $SkipTests) {
    Write-Host "Running core and CLI tests" -ForegroundColor Cyan
    Invoke-Checked { cargo test --release @TargetArgs -p lumen-core -p lumen-cli } "cargo test"
}

Write-Host "Packaging installer payload" -ForegroundColor Cyan
New-Item -ItemType Directory -Force crates/lumen-installer | Out-Null
Invoke-Checked { tar -czf crates/lumen-installer/payload.tar.gz -C $ReleaseDir lumen.exe lumen-cli.exe } "tar payload"

Invoke-Checked { cargo build --release @TargetArgs -p lumen-installer --bin lumen-installer } "cargo build lumen-installer"

$TauriCargo = Get-Content "crates/lumen-tauri/Cargo.toml" -Raw
if ($TauriCargo -notmatch '(?m)^version\s*=\s*"([^"]+)"') {
    throw "Could not read the Lumen version from crates/lumen-tauri/Cargo.toml"
}
$Version = $Matches[1]

New-Item -ItemType Directory -Force dist | Out-Null
Copy-Item "$ReleaseDir/lumen-installer.exe" "dist/lumen_${Version}_windows_${ArchLabel}-setup.exe" -Force
Copy-Item "$ReleaseDir/lumen.exe" "dist/lumen_${Version}_windows_${ArchLabel}.exe" -Force
Copy-Item "$ReleaseDir/lumen-cli.exe" "dist/lumen-cli_${Version}_windows_${ArchLabel}.exe" -Force

Write-Host "Built:" -ForegroundColor Green
Get-ChildItem dist | ForEach-Object { Write-Host "  $($_.FullName)" }
