#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$AppDir       = Split-Path -Parent $MyInvocation.MyCommand.Path
$ScriptPath   = if ($env:SCRIPT_PATH) { $env:SCRIPT_PATH } else { Join-Path $AppDir "src\xfocus.py" }
$IconPng      = Join-Path $AppDir "assets\XFocusLogo.png"
$IconIco      = Join-Path $AppDir "assets\XFocusLogo.ico"
$LogPath      = Join-Path $AppDir "xfocus.log"
$LauncherPath = Join-Path $AppDir "start_xfocus.cmd"

$StartMenuDir = Join-Path ([Environment]::GetFolderPath("Programs")) "XFocus"
$DesktopDir   = [Environment]::GetFolderPath("Desktop")

$StartMenuLnk = Join-Path $StartMenuDir "XFocus.lnk"
$DesktopLnk   = Join-Path $DesktopDir "XFocus.lnk"

Write-Host "==============================================================="
Write-Host "XFocus Setup (Windows)"
Write-Host "==============================================================="

function Ask-YesNo([string]$Prompt) {
    while ($true) {
        $reply = (Read-Host "$Prompt [y/n]").Trim().ToLowerInvariant()
        if ($reply -in @("y", "yes")) { return $true }
        if ($reply -in @("n", "no"))  { return $false }
        Write-Host "Please answer y or n."
    }
}

Write-Host "==> Checking Python..."
$pyCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pyCmd) {
    Write-Error "Python not found in PATH. Install Python 3 from python.org."
    exit 1
}

$pyExe = $pyCmd.Source

if (-not (Test-Path $IconPng)) {
    Write-Warning "Icon not found at $IconPng"
}

Write-Host "==> Checking Python requirements..."
$required = @(
    @{ Import = "customtkinter";    Pip = "customtkinter" },
    @{ Import = "pygame";           Pip = "pygame" },
    @{ Import = "PIL";              Pip = "pillow" },
    @{ Import = "desktop_notifier"; Pip = "desktop-notifier" }
)
$missing = @()
foreach ($pkg in $required) {
    & $pyExe -c "import $($pkg.Import)" 2>$null
    if ($LASTEXITCODE -ne 0) { $missing += $pkg.Pip }
}

if ($missing.Count -gt 0) {
    Write-Host "Installing missing packages: $($missing -join ' ')"
    & $pyExe -m pip install --upgrade @missing
} else {
    Write-Host "All Python requirements are installed."
}

if ((Test-Path $IconPng) -and (-not (Test-Path $IconIco))) {
    & $pyExe -c "from PIL import Image; im = Image.open(r'$IconPng').convert('RGBA'); im.save(r'$IconIco', sizes=[(16,16),(32,32),(48,48),(256,256)])" 2>$null
}
$IconToUse = if (Test-Path $IconIco) { $IconIco } elseif (Test-Path $IconPng) { $IconPng } else { $pyExe }

Write-Host "==> Creating launcher: $LauncherPath"
$cmdContent = @"
@echo off
cd /d "$AppDir"
"$pyExe" -u "$ScriptPath" >> "$LogPath" 2>&1
"@
Set-Content -Path $LauncherPath -Value $cmdContent -Encoding ASCII

function New-Shortcut([string]$LnkPath) {
    $parent = Split-Path -Parent $LnkPath
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $wsh = New-Object -ComObject WScript.Shell
    $sc = $wsh.CreateShortcut($LnkPath)
    $sc.TargetPath = $LauncherPath
    $sc.WorkingDirectory = $AppDir
    $sc.IconLocation = $IconToUse
    $sc.Description = "XFocus - Study timer with presets, alarm, and desktop notifications"
    $sc.Save()
}

Write-Host ""
if (Ask-YesNo "Add XFocus to the Start Menu?") {
    New-Shortcut $StartMenuLnk
    Write-Host "  -> Added Start Menu entry: $StartMenuLnk"
} else {
    Write-Host "  -> Skipped Start Menu entry."
}

if (Ask-YesNo "Add XFocus shortcut to your Desktop?") {
    New-Shortcut $DesktopLnk
    Write-Host "  -> Added Desktop shortcut: $DesktopLnk"
} else {
    Write-Host "  -> Skipped Desktop shortcut."
}

Write-Host ""
if (Ask-YesNo "Start XFocus Right Now?") {
    Write-Host "==> Starting XFocus..."
    & $LauncherPath
} else {
    Write-Host "  -> Skipped XFocus Start."
}

Write-Host "Done!"
Write-Host "  Launcher: $LauncherPath"
Write-Host "  Icon:     $IconToUse"
Write-Host "  Logs:     $LogPath"
