[CmdletBinding()]
param(
    [switch]$Yes,
    # Affiche uniquement le plan d'execution sans rien modifier.
    [switch]$DryRun,
    # Affiche l'aide et quitte.
    [switch]$Help
)

# Détermination du répertoire du script (compatible PS 5.1+)
# $PSScriptRoot fonctionne sur PS 6+, fallback sur $MyInvocation.MyCommand.Path pour PS 5.1
$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $scriptDir = Split-Path -Parent -LiteralPath $MyInvocation.MyCommand.Path
}
# Chargement des fonctions utilitaires communes
. (Join-Path $scriptDir "_common.ps1")
$Script:Lucky_DryRun = $DryRun

if ($Help) {
    Write-Host "Usage :"
    Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_profile.ps1 [-Yes] [-DryRun]"
    Write-Host "  Options : -Yes  -DryRun  -Help"
    exit 0
}

Assert-Windows
Assert-PowerShellVersion -Yes:$Yes

if ($DryRun) {
    Write-Host "[dry-run] Mode simulation : aucune modification ne sera effectuee."
}

$configsDir = Join-Path -Path $scriptDir -ChildPath "configs"

# Profil courant / hote courant (chemin explicite ; $PROFILE seul peut etre ambigu selon l'hote).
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
$profileSource = Join-Path -Path $configsDir -ChildPath "Microsoft.PowerShell_profile.ps1"

$themeTargetDir = Join-Path -Path $HOME -ChildPath ".config\mvnuel"
$themeTarget = Join-Path -Path $themeTargetDir -ChildPath "mvnuel.omp.json"

# Thème Oh My Posh : $env:LUCKY_THEME (ex. ocean, foret) ou le défaut (automnale).
# Source unique : themes/ (même format que Linux/macOS/Windows).
$repoRoot = Split-Path -Parent $scriptDir
$themeName = $env:LUCKY_THEME
# Sans LUCKY_THEME, on garde le thème actif.
$themeMarker = Join-Path -Path $themeTargetDir -ChildPath "theme"
if ([string]::IsNullOrWhiteSpace($themeName) -and (Test-Path -LiteralPath $themeMarker)) {
    $themeName = (Get-Content -LiteralPath $themeMarker -Raw).Trim()
}
if ([string]::IsNullOrWhiteSpace($themeName)) {
    $themeName = "automnale"
}
$themeSource = Join-Path -Path $repoRoot -ChildPath "themes\$themeName\$themeName.omp.json"
if (-not (Test-Path -LiteralPath $themeSource)) {
    Write-Warning "LUCKY_THEME=$themeName introuvable : $themeSource (repli sur automnale)."
    $themeName = "automnale"
    $themeSource = Join-Path -Path $repoRoot -ChildPath "themes\automnale\automnale.omp.json"
}

$terminalSource = Join-Path -Path $configsDir -ChildPath "windows-terminal-settings.json"
$terminalTargets = @(
    (Join-Path -Path $env:LOCALAPPDATA -ChildPath "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"),
    (Join-Path -Path $env:LOCALAPPDATA -ChildPath "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json")
)

if (-not (Test-Path -LiteralPath $profileSource)) {
    Invoke-Die "Profil source introuvable: $profileSource" -ExitCode $Script:Lucky_Exit_MissingFile
}

Write-Host "==> Copie du theme Oh My Posh..."
Invoke-LuckyAction -Message "Copie du theme $themeName vers $themeTarget" -Action {
    Ensure-Dir -Path $themeTargetDir
    # Sauvegarde un thème retouché à la main avant de le remplacer.
    if ((Test-Path -LiteralPath $themeTarget) -and
        ((Get-LuckyTextHash -Path $themeTarget) -ne (Get-LuckyTextHash -Path $themeSource))) {
        Copy-Item -LiteralPath $themeTarget -Destination "$themeTarget.bak.mvnuel.$(Get-Date -Format 'yyyyMMdd-HHmmss')" -Force
    }
    Copy-Item -LiteralPath $themeSource -Destination $themeTarget -Force
    Set-Content -LiteralPath (Join-Path -Path $themeTargetDir -ChildPath "theme") -Value $themeName -NoNewline
}

Write-Host "==> Sauvegarde et installation du profil PowerShell..."

# Un profil Lucky Terminal auquel vous avez ajouté des réglages n'est pas
# remplacé sans accord : la nouvelle version est posée à côté (.lucky-new).
$keepProfile = $false
if ((Test-Path -LiteralPath $profileTarget) -and
    ((Get-LuckyTextHash -Path $profileTarget) -ne (Get-LuckyTextHash -Path $profileSource))) {
    $localProfile = Join-Path -Path $profileTargetDir -ChildPath "profile.local.ps1"
    if (Select-String -LiteralPath $profileTarget -Pattern '^# Mvnuel - PowerShell profile' -Quiet) {
        $current = Get-LuckyTextHash -Path $profileTarget
        $shipped = @(Get-Content -LiteralPath (Join-Path -Path $scriptDir -ChildPath "profile-shipped.sha256"))
        if (($current -ne (Get-LuckyState -Key "profile_sha")) -and ($shipped -notcontains $current)) {
            Write-Warning "Vous avez modifie votre profil. Placez vos ajouts dans $localProfile (jamais remplace)."
            $keepProfile = $Yes -or $DryRun -or
                (-not (Confirm-Step -Message "Remplacer le profil (une sauvegarde sera gardee) ?"))
        }
    } else {
        Write-Warning "Votre profil va etre remplace (sauvegarde gardee). Reprenez vos ajouts dans $localProfile."
    }
}

if ($keepProfile) {
    Write-Warning "Profil conserve. Nouvelle version : $profileTarget.lucky-new"
    Invoke-LuckyAction -Message "Copie de la nouvelle version vers $profileTarget.lucky-new" -Action {
        Copy-Item -LiteralPath $profileSource -Destination "$profileTarget.lucky-new" -Force
    }
} else {
    Invoke-LuckyAction -Message "Sauvegarde + installation du profil vers $profileTarget" -Action {
        Ensure-Dir -Path $profileTargetDir
        if ((Test-Path -LiteralPath $profileTarget) -and
            ((Get-LuckyTextHash -Path $profileTarget) -ne (Get-LuckyTextHash -Path $profileSource))) {
            $backup = "$profileTarget.bak.mvnuel.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
            Copy-Item -LiteralPath $profileTarget -Destination $backup -Force
            Write-Host "    Profil sauvegarde vers: $backup"
        }
        Copy-Item -LiteralPath $profileSource -Destination $profileTarget -Force
        if (Test-Path -LiteralPath "$profileTarget.lucky-new") {
            Remove-Item -LiteralPath "$profileTarget.lucky-new" -Force
        }
        Remove-LuckyState -Key "profile_sha"
        Ensure-Dir -Path (Split-Path -Parent -Path (Get-LuckyStatePath))
        Add-Content -LiteralPath (Get-LuckyStatePath) -Value "profile_sha=$(Get-LuckyTextHash -Path $profileTarget)"
    }
}

# Installé par .msi : note la version appliquée à ce compte.
if (Test-Path -LiteralPath (Join-Path -Path $repoRoot -ChildPath "packaged")) {
    Invoke-LuckyAction -Message "Marqueur de version" -Action {
        $applied = (Get-Content -LiteralPath (Join-Path -Path $repoRoot -ChildPath "VERSION") -Raw).Trim()
        Set-Content -LiteralPath (Join-Path -Path $themeTargetDir -ChildPath "version") -Value $applied -NoNewline
    }
}

Write-Host "==> Fichiers utilitaires (aliases/functions)..."
$aliasesPath = Join-Path -Path $profileTargetDir -ChildPath "aliases.ps1"
$functionsPath = Join-Path -Path $profileTargetDir -ChildPath "functions.ps1"
Invoke-LuckyAction -Message "Creation des fichiers aliases.ps1 / functions.ps1 si absents" -Action {
    if (-not (Test-Path -LiteralPath $aliasesPath)) {
        New-Item -ItemType File -Path $aliasesPath | Out-Null
        Add-LuckyState -Key "aliases_created"
    }
    if (-not (Test-Path -LiteralPath $functionsPath)) {
        New-Item -ItemType File -Path $functionsPath | Out-Null
        Add-LuckyState -Key "functions_created"
    }
}

if (Confirm-Step -Message "Importer un profil Windows Terminal Mvnuel d'exemple ?" -Yes:$Yes) {
    Invoke-LuckyAction -Message "Import du profil Windows Terminal (settings.json + backup)" -Action {
        $terminalInstalled = $false
        foreach ($target in $terminalTargets) {
            $targetDir = Split-Path -Parent $target
            if (-not (Test-Path -LiteralPath $targetDir)) {
                continue
            }

            if (Test-Path -LiteralPath $target) {
                $backup = "$target.bak.mvnuel.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
                Copy-Item -LiteralPath $target -Destination $backup -Force
                Write-Host "    Sauvegarde settings.json: $backup"
            }

            Copy-Item -LiteralPath $terminalSource -Destination $target -Force
            Write-Host "    Profil applique dans: $target"
            $terminalInstalled = $true
        }

        if (-not $terminalInstalled) {
            Write-Host "    Windows Terminal introuvable. Le fichier modele reste disponible dans windows/configs/."
        }
    }
} else {
    Write-Host "    Import Windows Terminal ignore."
}

Write-Host "OK Etape Profil terminee."
