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
    Write-Host "  ./lucky-terminal.ps1 update  [check] [-DryRun]    Met à jour vers la dernière release"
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

function Get-LuckyInstalledVersion {
    $marker = Join-Path $HOME ".config\mvnuel\version"
    if (Test-Path -LiteralPath $marker) {
        $v = (Get-Content -LiteralPath $marker -Raw).Trim()
        if ($v) { return $v }
    }
    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git -and (Test-Path -LiteralPath (Join-Path $scriptDir ".git"))) {
        $tag = & git -C $scriptDir describe --tags --abbrev=0 2>$null
        if ($tag) { return ([string]$tag).TrimStart('v') }
    }
    return "unknown"
}

function Get-LuckyLatestVersion {
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/mvnuel9/lucky_terminal/releases/latest" -Headers @{ "User-Agent" = "lucky-terminal" }
    return ([string]$release.tag_name).TrimStart('v')
}

function Invoke-LuckyUpdate {
    param([string[]]$UpdateArgs)
    $checkOnly = ($UpdateArgs -contains "check") -or ($UpdateArgs -contains "--check")
    $packaged = Test-Path -LiteralPath (Join-Path $scriptDir "packaged")

    $installed = if ($packaged) { Get-LuckyVersion } else { Get-LuckyInstalledVersion }
    Write-Host "Version installée : $installed"

    try {
        $latest = Get-LuckyLatestVersion
    } catch {
        Invoke-Die "Impossible de déterminer la dernière version (réseau ?)." -ExitCode $Script:Lucky_Exit_Generic
    }
    Write-Host "Dernière version   : $latest"

    if ($checkOnly) {
        if ($installed -eq $latest) {
            Write-Host "[OK] À jour ($installed)."
            exit 0
        }
        Write-Host "Mise à jour disponible : $installed -> $latest"
        exit 1
    }

    # Installé par .msi : le .msi remplace les fichiers ; on ne fait ici que
    # réappliquer la configuration du compte.
    if ($packaged) {
        $marker = Join-Path $HOME ".config\mvnuel\version"
        if ((Test-Path -LiteralPath $marker) -and
            ((Get-Content -LiteralPath $marker -Raw).Trim() -ne $installed)) {
            Write-Host "Nouvelle version installee : reapplication de la configuration..."
            & (Join-Path $scriptDir "windows\install_profile.ps1") -Yes -DryRun:$DryRun
        }
        if ([version]$installed -ge [version]$latest) {
            Write-Host "[OK] Lucky Terminal est a jour ($installed)."
        } else {
            Write-Host "Nouvelle version disponible : $latest. Installez le .msi puis relancez « lucky-terminal update » :"
            Write-Host "  https://github.com/mvnuel9/lucky_terminal/releases/latest"
        }
        return
    }

    if ($installed -eq $latest) {
        Write-Host "[OK] Déjà à jour ($installed)."
        exit 0
    }

    Write-Host "Mise à jour : $installed -> $latest"

    # Chemin 1 : dépôt git cloné.
    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git -and (Test-Path -LiteralPath (Join-Path $scriptDir ".git"))) {
        Write-Host "Dépôt git détecté : mise à jour via git pull."
        if ($DryRun) {
            Write-Host "[dry-run] git pull --ff-only"
        } else {
            & git -C $scriptDir pull --ff-only
        }
        & (Join-Path $scriptDir "windows\install_profile.ps1") -Yes -DryRun:$DryRun
        Write-Host "Mise à jour terminée ($latest)."
        return
    }

    # Chemin 2 : téléchargement du bundle Windows.
    $bundle = "lucky_terminal-windows-v$latest.zip"
    $baseUrl = "https://github.com/mvnuel9/lucky_terminal/releases/download/v$latest"
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("lucky-update-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    try {
        if ($DryRun) {
            Write-Host "[dry-run] Téléchargement $baseUrl/$bundle + vérification SHA256"
        } else {
            Invoke-WebRequest -Uri "$baseUrl/$bundle" -OutFile (Join-Path $tmp $bundle)
            Invoke-WebRequest -Uri "$baseUrl/SHA256SUMS" -OutFile (Join-Path $tmp "SHA256SUMS")
            $line = Get-Content -LiteralPath (Join-Path $tmp "SHA256SUMS") | Where-Object { $_ -like "* $bundle" } | Select-Object -First 1
            if (-not $line) { throw "Somme SHA256 introuvable pour $bundle" }
            $expected = ($line -split '\s+')[0]
            $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $tmp $bundle)).Hash.ToLower()
            if ($actual -ne $expected.ToLower()) { throw "Somme SHA256 invalide pour $bundle" }
            Expand-Archive -LiteralPath (Join-Path $tmp $bundle) -DestinationPath $tmp -Force
            $extracted = Join-Path $tmp "lucky_terminal-windows-v$latest"
            & (Join-Path $extracted "windows\install_profile.ps1") -Yes
            $markerDir = Join-Path $HOME ".config\mvnuel"
            New-Item -ItemType Directory -Path $markerDir -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $markerDir "version") -Value $latest -NoNewline
        }
        Write-Host "Mise à jour terminée ($latest)."
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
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
    "update" {
        Invoke-LuckyUpdate -UpdateArgs $Remaining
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
        if (-not (Test-Path -LiteralPath (Join-Path $scriptDir "scripts\bundle.sh"))) {
            Invoke-Die "« bundle » n'est disponible que depuis le dépôt." -ExitCode $Script:Lucky_Exit_MissingFile
        }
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
