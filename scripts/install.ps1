<#
.SYNOPSIS
    oh-my-vim installer for Windows.
.DESCRIPTION
    Installs oh-my-vim, a Neovim distribution for Windows.
    Backs up existing config, clones the repo, and bootstraps lazy.nvim.
.NOTES
    Requires PowerShell 5.1+ and Git.
    Exit codes: 0 (success), 1 (prereq missing), 2 (clone failed), 3 (lazy failed)
#>

param(
    [switch]$Force,
    [switch]$NoBackup,
    [switch]$SkipPlugins
)

$ErrorActionPreference = "Stop"

# --- Configuration ---
$REPO_URL = "https://github.com/oh-my-vim/oh-my-vim.git"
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
    # Parse version from output like "NVIM v0.10.0"
    $match = [regex]::Match($VersionStr, "v(\d+\.\d+\.?\d*)")
    if ($match.Success) {
        return [version]$match.Groups[1].Value
    }
    return $null
}

function Backup-Config {
    param([string]$SourceDir)

    if ($NoBackup) {
        Write-Warning "Skipping backup (--NoBackup)"
        return
    }

    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $backupDir = Join-Path $BACKUP_BASE $timestamp

    if (-not (Test-Path $SourceDir)) {
        Write-Warning "No existing config to backup at: $SourceDir"
        return
    }

    Write-Step "Backing up existing config to: $backupDir"
    try {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

        # Copy key files/dirs if they exist
        $itemsToBackup = @("init.lua", "lua", "after", "plugin", "ftplugin", "autoload", "colors")
        foreach ($item in $itemsToBackup) {
            $source = Join-Path $SourceDir $item
            if (Test-Path $source) {
                Copy-Item -Path $source -Destination $backupDir -Recurse -Force
                Write-Success "Backed up: $item"
            }
        }

        Write-Success "Backup complete: $backupDir"
    }
    catch {
        Write-Warning "Backup failed: $($_.Exception.Message)"
        Write-Warning "Continuing installation anyway..."
    }
}

# ============================
# MAIN INSTALLATION
# ============================

Write-Host ""
Write-Host "  ========================================" -ForegroundColor White
Write-Host "       oh-my-vim Installer v0.1.0" -ForegroundColor White
Write-Host "  A Neovim distribution for Windows" -ForegroundColor Gray
Write-Host "  ========================================" -ForegroundColor White
Write-Host ""

# --- Step 1: Check prerequisites ---

Write-Step "Checking prerequisites..."

# Check PowerShell version
$psVersion = $PSVersionTable.PSVersion
if ($psVersion.Major -lt 5 -or ($psVersion.Major -eq 5 -and $psVersion.Minor -lt 1)) {
    Write-Failure "PowerShell 5.1 or higher required. Found: $($psVersion)"
    exit 1
}
Write-Success "PowerShell $($psVersion)"

# Check Git
try {
    $gitVersion = & git --version 2>&1
    if ($LASTEXITCODE -ne 0) { throw "git not found" }
    Write-Success "Git: $gitVersion"
}
catch {
    Write-Failure "Git is not installed or not in PATH."
    Write-Host ""
    Write-Host "  Install Git from: https://git-scm.com/download/win" -ForegroundColor Yellow
    Write-Host "  Make sure 'git' is available in your PATH." -ForegroundColor Yellow
    exit 1
}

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
        Write-Host ""
        Write-Host "  Install Neovim from: https://github.com/neovim/neovim/releases" -ForegroundColor Yellow
        exit 1
    }

    Write-Success "Neovim v$nvimVersion"
}
catch {
    Write-Failure "Neovim is not installed or not in PATH."
    Write-Host ""
    Write-Host "  Install Neovim from: https://github.com/neovim/neovim/releases" -ForegroundColor Yellow
    Write-Host "  Make sure 'nvim' is available in your PATH." -ForegroundColor Yellow
    exit 1
}

# --- Step 2: Resolve config directory ---

Write-Step "Resolving Neovim config directory..."

try {
    $configDir = & nvim --headless -c 'lua vim.fn.writefile({vim.fn.stdpath("config")}, "/dev/stdout")' -c 'qa!' 2>&1
    # On Windows, fallback to known path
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
    Backup-Config -SourceDir $configDir
}

# --- Step 4: Clone or update repository ---

Write-Step "Cloning oh-my-vim..."

$targetDir = $configDir

# Check if already installed
if (Test-Path (Join-Path $targetDir ".git")) {
    Write-Warning "oh-my-vim appears to be already installed at: $targetDir"

    if (-not $Force) {
        Write-Host ""
        Write-Host "  Use -Force to reinstall, or run uninstall.ps1 first." -ForegroundColor Yellow
        exit 0
    }

    Write-Step "Force reinstalling..."
}

try {
    if (Test-Path $targetDir) {
        # If dir exists but isn't a git repo or isn't oh-my-vim, remove it
        if (-not (Test-Path (Join-Path $targetDir ".git"))) {
            Remove-Item -Path $targetDir -Recurse -Force
        }
    }

    if (-not (Test-Path $targetDir)) {
        & git clone $REPO_URL $targetDir 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Failure "Failed to clone repository."
            Write-Host "  URL: $REPO_URL" -ForegroundColor Gray
            exit 2
        }
    }
    else {
        # Already a git repo — pull latest
        & git -C $targetDir pull --ff-only 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Failure "Failed to update repository."
            exit 2
        }
    }

    Write-Success "Repository ready at: $targetDir"
}
catch {
    Write-Failure "Clone failed: $($_.Exception.Message)"
    exit 2
}

# --- Step 5: Bootstrap lazy.nvim ---

if (-not $SkipPlugins) {
    Write-Step "Bootstrapping lazy.nvim..."

    $lazypath = & nvim --headless -c 'lua vim.fn.writefile({vim.fn.stdpath("data") .. "/lazy/lazy.nvim"}, "/dev/stdout")' -c 'qa!' 2>&1
    $lazypath = $lazypath.Trim()

    if (-not (Test-Path $lazypath)) {
        try {
            $dataDir = Split-Path $lazypath -Parent
            if (-not (Test-Path $dataDir)) {
                New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
            }

            & git clone --filter=blob:none https://github.com/folke/lazy.nvim.git --branch=stable $lazypath 2>&1
            if ($LASTEXITCODE -ne 0) {
                throw "git clone failed"
            }
            Write-Success "lazy.nvim cloned"
        }
        catch {
            Write-Failure "Failed to bootstrap lazy.nvim: $($_.Exception.Message)"
            Write-Host "  You can bootstrap manually by opening Neovim — oh-my-vim will handle it." -ForegroundColor Yellow
            exit 3
        }
    }
    else {
        Write-Success "lazy.nvim already present"
    }

    # --- Step 6: Install plugins ---

    Write-Step "Installing plugins (this may take a few minutes)..."

    try {
        & nvim --headless -c 'autocmd User LazyDone quitall' -c 'Lazy! sync' -c 'sleep 30' -c 'qa!' 2>&1
        # Don't fail on timeout — plugins may still be installing
        Write-Success "Plugin installation initiated"
    }
    catch {
        Write-Warning "Plugin install may still be running in background."
        Write-Host "  Open Neovim and run :Lazy sync to complete installation." -ForegroundColor Yellow
    }
}
else {
    Write-Warning "Skipping plugin installation (--SkipPlugins)"
}

# --- Step 7: Success ---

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
Write-Host "  Documentation:" -ForegroundColor White
Write-Host "    https://github.com/oh-my-vim/oh-my-vim#readme" -ForegroundColor Cyan
Write-Host ""

exit 0
