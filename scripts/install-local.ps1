<#
.SYNOPSIS
    oh-my-vim local installer for Windows.
.DESCRIPTION
    Installs oh-my-vim from a local directory to Neovim config.
    No internet connection required.
.NOTES
    Requires PowerShell 5.1+.
    Exit codes: 0 (success), 1 (prereq missing), 2 (copy failed)
#>

param(
    [string]$SourceDir = "D:\2026\vim\oh-my-vim",
    [switch]$Force,
    [switch]$NoBackup
)

$ErrorActionPreference = "Stop"

# --- Configuration ---
$MIN_NVIM_VERSION = [version]"0.9.0"
$BACKUP_BASE = "$env:USERPROFILE\.oh-my-vim\backup"

# --- Helpers ---

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host "  -> $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "  [OK] $Message" -ForegroundColor Green
}

function Write-Failure {
    param([string]$Message)
    Write-Host "  [FAIL] $Message" -ForegroundColor Red
}

function Write-Warning {
    param([string]$Message)
    Write-Host "  [WARN] $Message" -ForegroundColor Yellow
}

function Test-NvimVersion {
    param([string]$VersionStr)
    $match = [regex]::Match($VersionStr, "v(\d+\.\d+\.?\d*)")
    if ($match.Success) {
        return [version]$match.Groups[1].Value
    }
    return $null
}

# ============================
# MAIN INSTALLATION
# ============================

Write-Host ""
Write-Host "  ========================================" -ForegroundColor White
Write-Host "       oh-my-vim Local Installer v0.1.0" -ForegroundColor White
Write-Host "  Install from: $SourceDir" -ForegroundColor Gray
Write-Host "  ========================================" -ForegroundColor White
Write-Host ""

# --- Step 1: Check prerequisites ---

Write-Step "Checking prerequisites..."

# Check Neovim
try {
    $nvimOutput = & nvim --version 2>&1 | Select-Object -First 1
    if ($LASTEXITCODE -ne 0) { throw "nvim not found" }

    $nvimVersion = Test-NvimVersion $nvimOutput
    if ($null -eq $nvimVersion) {
        Write-Failure "Could not parse Neovim version from: $nvimOutput"
        exit 1
    }

    if ($nvimVersion -lt $MIN_NVIM_VERSION) {
        Write-Failure "Neovim $MIN_NVIM_VERSION or higher required. Found: v$nvimVersion"
        exit 1
    }

    Write-Success "Neovim v$nvimVersion"
}
catch {
    Write-Failure "Neovim is not installed or not in PATH."
    Write-Host ""
    Write-Host "  Install Neovim from: https://github.com/neovim/neovim/releases" -ForegroundColor Yellow
    exit 1
}

# Check source directory
if (-not (Test-Path $SourceDir)) {
    Write-Failure "Source directory not found: $SourceDir"
    exit 1
}

if (-not (Test-Path (Join-Path $SourceDir "init.lua"))) {
    Write-Failure "init.lua not found in: $SourceDir"
    Write-Host "  Is this a valid oh-my-vim directory?" -ForegroundColor Yellow
    exit 1
}

Write-Success "Source: $SourceDir"

# --- Step 2: Resolve config directory ---

Write-Step "Resolving Neovim config directory..."

try {
    $configDir = & nvim --headless -c 'lua vim.fn.writefile({vim.fn.stdpath("config")}, "/dev/stdout")' -c 'qa!' 2>&1
    if ([string]::IsNullOrWhiteSpace($configDir) -or $configDir -match "Error") {
        $configDir = Join-Path $env:LOCALAPPDATA "nvim"
    }
    $configDir = $configDir.Trim()
}
catch {
    $configDir = Join-Path $env:LOCALAPPDATA "nvim"
}

Write-Success "Config dir: $configDir"

# --- Step 3: Backup existing config ---

if (Test-Path (Join-Path $configDir "init.lua")) {
    Write-Warning "Existing Neovim config detected at: $configDir"

    if (-not $NoBackup) {
        $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
        $backupDir = Join-Path $BACKUP_BASE $timestamp

        Write-Step "Backing up to: $backupDir"
        try {
            New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
            $itemsToBackup = @("init.lua", "lua", "after", "plugin", "ftplugin", "autoload", "colors")
            foreach ($item in $itemsToBackup) {
                $source = Join-Path $configDir $item
                if (Test-Path $source) {
                    Copy-Item -Path $source -Destination $backupDir -Recurse -Force
                    Write-Success "Backed up: $item"
                }
            }
        }
        catch {
            Write-Warning "Backup failed: $($_.Exception.Message)"
        }
    }
    else {
        Write-Warning "Skipping backup (--NoBackup)"
    }
}

# --- Step 4: Copy oh-my-vim files ---

Write-Step "Copying oh-my-vim to Neovim config..."

try {
    # Clean target if force
    if ($Force -and (Test-Path $configDir)) {
        Remove-Item -Path "$configDir\*" -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -Path "$configDir\.*" -Force -ErrorAction SilentlyContinue
    }

    # Create config dir if needed
    if (-not (Test-Path $configDir)) {
        New-Item -ItemType Directory -Path $configDir -Force | Out-Null
    }

    # Copy root init.lua
    Copy-Item -Path (Join-Path $SourceDir "init.lua") -Destination (Join-Path $configDir "init.lua") -Force
    Write-Success "Copied: init.lua"

    # Copy lua directory
    $luaSource = Join-Path $SourceDir "lua"
    $luaDest = Join-Path $configDir "lua"
    if (Test-Path $luaSource) {
        Copy-Item -Path $luaSource -Destination $luaDest -Recurse -Force
        Write-Success "Copied: lua/"
    }

    # Copy after directory
    $afterSource = Join-Path $SourceDir "after"
    if (Test-Path $afterSource) {
        $afterDest = Join-Path $configDir "after"
        Copy-Item -Path $afterSource -Destination $afterDest -Recurse -Force
        Write-Success "Copied: after/"
    }

    # Copy .gitignore if exists
    $gitignore = Join-Path $SourceDir ".gitignore"
    if (Test-Path $gitignore) {
        Copy-Item -Path $gitignore -Destination (Join-Path $configDir ".gitignore") -Force
        Write-Success "Copied: .gitignore"
    }

    Write-Success "All files copied to: $configDir"
}
catch {
    Write-Failure "Copy failed: $($_.Exception.Message)"
    exit 2
}

# --- Step 5: Success ---

Write-Host ""
Write-Host "  ========================================" -ForegroundColor Green
Write-Host "       Installation Complete!" -ForegroundColor Green
Write-Host "  ========================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor White
Write-Host ""
Write-Host "    1. Open Neovim:" -ForegroundColor White
Write-Host "       nvim" -ForegroundColor Cyan
Write-Host ""
Write-Host "    2. The first-run wizard will guide you through setup." -ForegroundColor White
Write-Host ""
Write-Host "    3. Run :OhMyVim to open the configurator." -ForegroundColor White
Write-Host ""
Write-Host "    4. Run :checkhealth ohmyvim for diagnostics." -ForegroundColor White
Write-Host ""

exit 0
