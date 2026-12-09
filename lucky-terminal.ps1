[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Command = "",
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Remaining = @(),
    # Options communes transmises aux scripts d'install/désinstall.
    [switch]$Yes,
    [switch]$DryRun,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Détermination du répertoire du script (compatible PS 5.1+)
$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $scriptDir = Split-Path -Parent -LiteralPath $MyInvocation.MyCommand.Path
}
# Helpers et codes de sortie partagés (Invoke-Die, $Script:Lucky_Exit_*).
. (Join-Path $scriptDir "windows\_common.ps1")

function Write-LuckyHelp {
    Write-Host "Lucky Terminal — commande unifiée (Windows)"
    Write-Host ""
    Write-Host "Usage :"
    Write-Host "  ./lucky-terminal.ps1 install   [-Yes] [-DryRun]   Installe"
    Write-Host "  ./lucky-terminal.ps1 uninstall [-Yes] [-DryRun]   Désinstalle"
    Write-Host "  ./lucky-terminal.ps1 doctor                       Diagnostique l'installation"
    Write-Host "  ./lucky-terminal.ps1 theme  list|set|preview      Gère les thèmes (Oh My Posh)"
    Write-Host "  ./lucky-terminal.ps1 bundle [options...]          Génère les archives (nécessite bash)"
    Write-Host "  ./lucky-terminal.ps1 version                      Affiche la version"
    Write-Host "  ./lucky-terminal.ps1 help                         Affiche cette aide"
    Write-Host ""
    Write-Host "Exemples :"
    Write-Host "  ./lucky-terminal.ps1 install -Yes"
    Write-Host "  ./lucky-terminal.ps1 theme set ocean"
    Write-Host "  ./lucky-terminal.ps1 doctor"
}

function Get-LuckyVersion {
    $versionFile = Join-Path $scriptDir "version"
    if (Test-Path -LiteralPath $versionFile) {
        return (Get-Content -LiteralPath $versionFile -Raw).Trim()
    }
    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git) {
        $tag = & git -C $scriptDir describe --tags --abbrev=0 2>$null
        if ($tag) {
            return ([string]$tag).TrimStart('v')
        }
    }
    return "unknown"
}

function Get-LuckyActiveTheme {
    $marker = Join-Path $HOME ".config\mvnuel\theme"
    if (Test-Path -LiteralPath $marker) {
        $v = (Get-Content -LiteralPath $marker -Raw).Trim()
        if ($v) { return $v }
    }
    return "automnale"
}

function Write-ThemeHelp {
    Write-Host "Usage :"
    Write-Host "  ./lucky-terminal.ps1 theme list"
    Write-Host "  ./lucky-terminal.ps1 theme preview <nom>"
    Write-Host "  ./lucky-terminal.ps1 theme set <nom> [-DryRun]"
    Write-Host "Thèmes disponibles dans themes/ (voir themes/README.md)."
}

function Invoke-ThemeList {
    $themesDir = Join-Path $scriptDir "themes"
    $active = Get-LuckyActiveTheme
    if (-not (Test-Path -LiteralPath $themesDir)) {
        Write-Host "Dossier themes/ introuvable : $themesDir"
        return
    }
    Get-ChildItem -LiteralPath $themesDir -Directory | Sort-Object Name | ForEach-Object {
        if ($_.Name -eq $active) {
            Write-Host "* $($_.Name) (actif)"
        } else {
            Write-Host "  $($_.Name)"
        }
    }
}

function Invoke-ThemePreview {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) {
        Write-Host "Utilisation : ./lucky-terminal.ps1 theme preview <nom>"
        Invoke-ThemeList
        return
    }
    $omp = Join-Path $scriptDir "themes\$Name\$Name.omp.json"
    if (-not (Test-Path -LiteralPath $omp)) {
        Invoke-Die "Thème inconnu : $Name" -ExitCode $Script:Lucky_Exit_MissingFile
    }
    Write-Host "Thème : $Name"
    Write-Host "Palette :"
    [regex]::Matches((Get-Content -LiteralPath $omp -Raw), '#[0-9a-fA-F]{6}') |
        ForEach-Object { $_.Value.ToUpper() } |
        Sort-Object -Unique |
        ForEach-Object { Write-Host "  $_" }
}

function Invoke-ThemeSet {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) {
        Invoke-Die "Usage : ./lucky-terminal.ps1 theme set <nom> [-DryRun]" -ExitCode $Script:Lucky_Exit_Usage
    }
    $src = Join-Path $scriptDir "themes\$Name\$Name.omp.json"
    if (-not (Test-Path -LiteralPath $src)) {
        Invoke-Die "Thème inconnu : $Name ($src introuvable)." -ExitCode $Script:Lucky_Exit_MissingFile
    }
    $destDir = Join-Path $HOME ".config\mvnuel"
    $dest = Join-Path $destDir "mvnuel.omp.json"

    if ($DryRun) {
        Write-Host "[dry-run] Copie $src -> $dest"
        Write-Host "[dry-run] Marqueur de thème actif : $Name"
    } else {
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        if (Test-Path -LiteralPath $dest) {
            $backup = "$dest.bak.mvnuel.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
            Copy-Item -LiteralPath $dest -Destination $backup -Force
            Write-Host "    Thème précédent sauvegardé : $backup"
        }
        Copy-Item -LiteralPath $src -Destination $dest -Force
        Set-Content -LiteralPath (Join-Path $destDir "theme") -Value $Name -NoNewline
        Write-Host "Thème $Name activé (ouvrez un nouveau terminal pour le voir)."
    }
}

# --- Help / version -------------------------------------------------------
if ($Help -or $Command -in @("", "help", "--help", "-h")) {
    Write-LuckyHelp
    exit 0
}

if ($Command -in @("version", "--version", "-V")) {
    Get-LuckyVersion
    exit 0
}

# --- Dispatch -------------------------------------------------------------
switch ($Command) {
    "install" {
        & (Join-Path $scriptDir "windows\install.ps1") -Yes:$Yes -DryRun:$DryRun
    }
    "uninstall" {
        & (Join-Path $scriptDir "windows\uninstall.ps1") -Yes:$Yes -DryRun:$DryRun
    }
    "doctor" {
        & (Join-Path $scriptDir "windows\doctor.ps1")
    }
    "theme" {
        $sub = if ($Remaining.Count -gt 0) { $Remaining[0] } else { "" }
        $name = if ($Remaining.Count -gt 1) { $Remaining[1] } else { "" }
        switch ($sub) {
            "list" { Invoke-ThemeList }
            "preview" { Invoke-ThemePreview -Name $name }
            "set" { Invoke-ThemeSet -Name $name }
            "" { Write-ThemeHelp }
            "--help" { Write-ThemeHelp }
            "-h" { Write-ThemeHelp }
            default {
                Write-ThemeHelp
                Invoke-Die "Sous-commande theme inconnue : $sub" -ExitCode $Script:Lucky_Exit_Usage
            }
        }
    }
    "bundle" {
        $bash = Get-Command bash -ErrorAction SilentlyContinue
        if ($bash) {
            & bash (Join-Path $scriptDir "scripts\bundle.sh") @Remaining
        } else {
            Invoke-Die "bash introuvable. La génération des bundles requiert Git Bash ou WSL (bash scripts/bundle.sh)." -ExitCode $Script:Lucky_Exit_MissingTool
        }
    }
    default {
        Write-LuckyHelp
        Invoke-Die "Sous-commande inconnue : $Command" -ExitCode $Script:Lucky_Exit_Usage
    }
}
