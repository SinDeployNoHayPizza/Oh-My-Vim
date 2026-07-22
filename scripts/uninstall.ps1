<#
.SYNOPSIS
    oh-my-vim uninstaller for Windows.
.DESCRIPTION
    Removes oh-my-vim from the Neovim config directory.
    Optionally backs up config before removal and preserves user customizations.
.NOTES
    Requires PowerShell 5.1+.
#>

param(
    [switch]$KeepConfig,
    [switch]$NoBackup,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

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

# --- oh-my-vim items to remove ---
$OHMYVIM_ITEMS = @(
    "init.lua",
    "lua",
    "after",
    "plugin",
    "scripts"
)

# ============================
# MAIN UNINSTALLATION
# ============================

Write-Host ""
Write-Host "  ========================================" -ForegroundColor White
Write-Host "       oh-my-vim Uninstaller" -ForegroundColor White
Write-Host "  ========================================" -ForegroundColor White
Write-Host ""

# --- Resolve config directory ---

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

# --- Check if oh-my-vim is installed ---

$ohmyvimRoot = Join-Path $configDir ".oh-my-vim"
$isInstalled = Test-Path (Join-Path $configDir "lua\ohmyvim\init.lua")

if (-not $isInstalled -and -not (Test-Path $ohmyvimRoot)) {
    Write-Warning "oh-my-vim does not appear to be installed."
    Write-Host ""
    Write-Host "  Nothing to remove." -ForegroundColor Gray
    exit 0
}

# --- Confirm removal ---

if (-not $Force) {
    Write-Host ""
    Write-Host "  This will remove oh-my-vim from: $configDir" -ForegroundColor Yellow
    Write-Host ""

    $response = Read-Host "  Continue? (y/N)"
    if ($response -ne "y" -and $response -ne "Y") {
        Write-Host ""
        Write-Host "  Aborted." -ForegroundColor Gray
        exit 0
    }
}

# --- Backup ---

if (-not $NoBackup) {
    $backupDir = Join-Path $env:USERPROFILE ".oh-my-vim\backup\uninstall_$(Get-Date -Format 'yyyyMMdd_HHmmss')"

    Write-Step "Creating backup at: $backupDir"
    try {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

        foreach ($item in $OHMYVIM_ITEMS) {
            $source = Join-Path $configDir $item
            if (Test-Path $source) {
                Copy-Item -Path $source -Destination $backupDir -Recurse -Force
                Write-Success "Backed up: $item"
            }
        }

        # Also backup the .oh-my-vim directory (user config/state)
        if (Test-Path $ohmyvimRoot) {
            Copy-Item -Path $ohmyvimRoot -Destination $backupDir -Recurse -Force
            Write-Success "Backed up: .oh-my-vim/ (user config and state)"
        }

        Write-Success "Backup complete"
    }
    catch {
        Write-Warning "Backup failed: $($_.Exception.Message)"
    }
}

# --- Remove oh-my-vim files ---

Write-Step "Removing oh-my-vim files..."

foreach ($item in $OHMYVIM_ITEMS) {
    $target = Join-Path $configDir $item
    if (Test-Path $target) {
        try {
            Remove-Item -Path $target -Recurse -Force
            Write-Success "Removed: $item"
        }
        catch {
            Write-Warning "Could not remove $item : $($_.Exception.Message)"
        }
    }
}

# Remove lazy-lock.json if present
$lazyLock = Join-Path $configDir "lazy-lock.json"
if (Test-Path $lazyLock) {
    try {
        Remove-Item -Path $lazyLock -Force
        Write-Success "Removed: lazy-lock.json"
    }
    catch {
        Write-Warning "Could not remove lazy-lock.json"
    }
}

# --- Handle user config ---

if (-not $KeepConfig) {
    if (Test-Path $ohmyvimRoot) {
        Write-Host ""
        Write-Host "  The .oh-my-vim directory contains your user configuration." -ForegroundColor Yellow
        Write-Host "  This includes your theme, presets, and state." -ForegroundColor Yellow

        $keepResponse = Read-Host "  Keep user config? (Y/n)"
        if ($keepResponse -eq "n" -or $keepResponse -eq "N") {
            try {
                Remove-Item -Path $ohmyvimRoot -Recurse -Force
                Write-Success "Removed user config"
            }
            catch {
                Write-Warning "Could not remove user config: $($_.Exception.Message)"
            }
        }
        else {
            Write-Success "User config preserved at: $ohmyvimRoot"
        }
    }
}
else {
    Write-Success "User config preserved (--KeepConfig)"
}

# --- Clean up lazy.nvim ---

Write-Step "Checking for lazy.nvim..."

try {
    $dataDir = & nvim --headless -c 'lua vim.fn.writefile({vim.fn.stdpath("data")}, "/dev/stdout")' -c 'qa!' 2>&1
    $dataDir = $dataDir.Trim()

    $lazyDir = Join-Path $dataDir "lazy"
    if (Test-Path $lazyDir) {
        $lazyResponse = Read-Host "  Remove installed plugins ($lazyDir)? (y/N)"
        if ($lazyResponse -eq "y" -or $lazyResponse -eq "Y") {
            Remove-Item -Path $lazyDir -Recurse -Force
            Write-Success "Removed installed plugins"
        }
    }
}
catch {
    # Non-fatal — skip cleanup
}

# --- Success ---

Write-Host ""
Write-Host "  ========================================" -ForegroundColor Green
Write-Host "       Uninstall Complete!" -ForegroundColor Green
Write-Host "  ========================================" -ForegroundColor Green
Write-Host ""
Write-Host "  oh-my-vim has been removed from Neovim." -ForegroundColor White

if (-not $NoBackup) {
    Write-Host ""
    Write-Host "  A backup was saved. To restore:" -ForegroundColor White
    Write-Host "    Copy files from the backup directory back to:" -ForegroundColor Gray
    Write-Host "    $configDir" -ForegroundColor Cyan
}

Write-Host ""
Write-Host "  To reinstall:" -ForegroundColor White
Write-Host "    .\scripts\install.ps1" -ForegroundColor Cyan
Write-Host ""

exit 0
