[CmdletBinding()]
param(
    # Affiche l'aide et quitte.
    [switch]$Help
)

# Détermination du répertoire du script (compatible PS 5.1+)
$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $scriptDir = Split-Path -Parent -LiteralPath $MyInvocation.MyCommand.Path
}
# Chargement des fonctions utilitaires communes
. (Join-Path $scriptDir "_common.ps1")

if ($Help) {
    Write-Host "Usage :"
    Write-Host "  pwsh -NoProfile -ExecutionPolicy Bypass -File .\windows\doctor.ps1 [-Help]"
    exit 0
}

Assert-Windows

$script:Failures = 0
$script:Checks = 0

function Pass {
    param([Parameter(Mandatory = $true)][string]$Label)
    $script:Checks++
    Write-Host "[OK]    $Label" -ForegroundColor Green
}

function Fail {
    param([Parameter(Mandatory = $true)][string]$Label)
    $script:Checks++
    $script:Failures++
    Write-Host "[ERROR] $Label" -ForegroundColor Red
}

function WarnCheck {
    param([Parameter(Mandatory = $true)][string]$Label)
    $script:Checks++
    Write-Host "[WARN]  $Label" -ForegroundColor Yellow
}

function Test-ModuleInstalled {
    param([Parameter(Mandatory = $true)][string]$Name)
    return $null -ne (Get-Module -ListAvailable -Name $Name -ErrorAction SilentlyContinue)
}

Write-Host "=== Doctor Lucky Terminal — Windows ==="

# --- Version PowerShell ---------------------------------------------------
$v = $PSVersionTable.PSVersion
if ($v -ge [version]'7.0') {
    Pass "PowerShell $v (>= 7.0)"
} else {
    Fail "PowerShell $v — la version 7.0+ (PowerShell Core) est requise pour l'installation"
}

# --- Oh My Posh -----------------------------------------------------------
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    Pass "oh-my-posh (binaire) : present dans le PATH"
} else {
    Fail "oh-my-posh (binaire) : absent du PATH"
}

if (Get-Module -ListAvailable -Name oh-my-posh -ErrorAction SilentlyContinue) {
    WarnCheck "Ancien module PowerShell oh-my-posh encore present (deprecie) — relancez install_terminal.ps1 pour le retirer"
}

# --- Modules PowerShell ---------------------------------------------------
foreach ($moduleName in @('Terminal-Icons', 'z')) {
    if (Test-ModuleInstalled -Name $moduleName) {
        Pass "Module $moduleName : present"
    } else {
        Fail "Module $moduleName : absent"
    }
}

$psReadLine = Get-Module -ListAvailable -Name PSReadLine -ErrorAction SilentlyContinue |
    Sort-Object Version -Descending |
    Select-Object -First 1
if ($psReadLine) {
    if ($psReadLine.Version -ge [version]'2.1.0') {
        Pass "PSReadLine $($psReadLine.Version) (>= 2.1.0)"
    } else {
        Fail "PSReadLine $($psReadLine.Version) — version 2.1.0+ recommandee"
    }
} else {
    Fail "PSReadLine : absent"
}

# --- Profil PowerShell ----------------------------------------------------
$profileTarget = $null
if ($PROFILE | Get-Member -Name CurrentUserCurrentHost -ErrorAction SilentlyContinue) {
    $profileTarget = $PROFILE.CurrentUserCurrentHost
}
if ([string]::IsNullOrWhiteSpace($profileTarget)) {
    $profileTarget = [string]$PROFILE
} else {
    $profileTarget = [string]$profileTarget
}
$profileTargetDir = Split-Path -Parent -Path $profileTarget

if (Test-Path -LiteralPath $profileTarget) {
    $profileContent = Get-Content -LiteralPath $profileTarget -Raw -ErrorAction SilentlyContinue
    if ($profileContent -match 'oh-my-posh') {
        Pass "Profil PowerShell : present et initialise oh-my-posh"
    } else {
        Fail "Profil PowerShell : present mais n'initialise pas oh-my-posh"
    }
} else {
    Fail "Profil PowerShell : absent ($profileTarget)"
}

# --- Theme Oh My Posh -----------------------------------------------------
$themeTarget = Join-Path -Path $HOME -ChildPath '.config\mvnuel\mvnuel.omp.json'
if (Test-Path -LiteralPath $themeTarget) {
    Pass "Theme : $themeTarget present"
} else {
    Fail "Theme : $themeTarget absent"
}

# --- Fichiers utilitaires (placeholders) ----------------------------------
$aliasesPath = Join-Path -Path $profileTargetDir -ChildPath 'aliases.ps1'
$functionsPath = Join-Path -Path $profileTargetDir -ChildPath 'functions.ps1'
if (-not (Test-Path -LiteralPath $aliasesPath)) {
    WarnCheck "aliases.ps1 absent (placeholder non cree)"
}
if (-not (Test-Path -LiteralPath $functionsPath)) {
    WarnCheck "functions.ps1 absent (placeholder non cree)"
}

# --- Police Nerd Font -----------------------------------------------------
if (Test-RobotoMonoNerdFontInstalled) {
    Pass "Police RobotoMono Nerd Font : installee"
} else {
    Fail "Police RobotoMono Nerd Font : non detectee"
}

# --- Windows Terminal -----------------------------------------------------
$terminalTargets = @(
    (Join-Path -Path $env:LOCALAPPDATA -ChildPath 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path -Path $env:LOCALAPPDATA -ChildPath 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json')
)
$terminalOk = $false
foreach ($target in $terminalTargets) {
    if (Test-Path -LiteralPath $target) {
        $settingsContent = Get-Content -LiteralPath $target -Raw -ErrorAction SilentlyContinue
        if ($settingsContent -match 'Mvnuel') {
            $terminalOk = $true
        }
    }
}
if ($terminalOk) {
    Pass "Windows Terminal : profil Mvnuel present"
} else {
    WarnCheck "Windows Terminal : profil Mvnuel non importe (optionnel)"
}

# --- Résumé ---------------------------------------------------------------
Write-Host ""
if ($script:Failures -eq 0) {
    Write-Host "[OK]    Doctor : $($script:Checks) verification(s), 0 echec." -ForegroundColor Green
    exit 0
} else {
    Write-Host "[ERROR] Doctor : $($script:Failures) echec(s) sur $($script:Checks) verifications." -ForegroundColor Red
    exit 1
}
