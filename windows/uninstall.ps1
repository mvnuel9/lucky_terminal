[CmdletBinding()]
param(
    [switch]$Yes,
    # Affiche uniquement le plan d'execution sans rien modifier.
    [switch]$DryRun,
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
$Script:Lucky_DryRun = $DryRun

if ($Help) {
    Write-Host "Usage :"
    Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\uninstall.ps1 [-Yes] [-DryRun]"
    Write-Host "  Options : -Yes  -DryRun  -Help"
    exit 0
}

Assert-Windows

if ($DryRun) {
    Write-Host "[dry-run] Mode simulation : aucune modification ne sera effectuee."
}

$profileTarget = $null
if ($PROFILE | Get-Member -Name CurrentUserCurrentHost -ErrorAction SilentlyContinue) {
    $profileTarget = $PROFILE.CurrentUserCurrentHost
}
if ([string]::IsNullOrWhiteSpace($profileTarget)) {
    $profileTarget = [string]$PROFILE
} else {
    $profileTarget = [string]$profileTarget
}
$themeTarget = Join-Path -Path $HOME -ChildPath ".config\mvnuel\mvnuel.omp.json"

$terminalTargets = @(
    (Join-Path -Path $env:LOCALAPPDATA -ChildPath "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"),
    (Join-Path -Path $env:LOCALAPPDATA -ChildPath "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json")
)

Write-Host "==> Desinstallation Lucky Terminal Windows"

# Fichiers livrés, reconnus à leur signature (versions précédentes comprises).
$profileMark = '^# Mvnuel - PowerShell profile'
$terminalMark = '"name"\s*:\s*"Mvnuel"'
$terminalSource = Join-Path -Path $scriptDir -ChildPath "configs\windows-terminal-settings.json"

# Sauvegarde .bak.mvnuel.* la plus récente qui ne vient pas de Lucky Terminal.
function Get-UserBackup {
    param(
        [Parameter(Mandatory = $true)][string]$Target,
        [Parameter(Mandatory = $true)][string]$Mark
    )

    $parent = Split-Path -Parent -Path $Target
    $leaf = Split-Path -Leaf -Path $Target
    $found = @(
        Get-ChildItem -LiteralPath $parent -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "$leaf.bak.mvnuel.*" } |
            Sort-Object Name -Descending |
            Where-Object { -not (Select-String -LiteralPath $_.FullName -Pattern $Mark -Quiet) }
    )
    if ($found.Count -gt 0) {
        return $found[0].FullName
    }
    return $null
}

# Sans trace dans le journal, -Yes ne suffit pas : on ne retire que sur réponse explicite.
function Confirm-Removal {
    param(
        [Parameter(Mandatory = $true)][string]$StateKey,
        [Parameter(Mandatory = $true)][string]$Label
    )

    if (Test-LuckyState -Key $StateKey) {
        return (Confirm-Step -Message "Desinstaller $Label (installe par Lucky Terminal) ?" -Yes:$Yes)
    }
    if ($Yes -or $DryRun) {
        Write-Host "    $Label conserve : rien n'indique que Lucky Terminal l'a installe."
        return $false
    }
    return (Confirm-Step -Message "$Label : origine inconnue. Le desinstaller quand meme ?")
}

if ((Test-Path -LiteralPath $profileTarget) -and
    (Select-String -LiteralPath $profileTarget -Pattern $profileMark -Quiet)) {
    if (Confirm-Step -Message "Retirer le profil PowerShell Mvnuel ($profileTarget) ?" -Yes:$Yes) {
        Invoke-LuckyAction -Message "Retrait du profil $profileTarget (avec restauration si sauvegarde)" -Action {
            $copy = "$profileTarget.bak.uninstall.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
            Copy-Item -LiteralPath $profileTarget -Destination $copy -Force
            $original = Get-UserBackup -Target $profileTarget -Mark $profileMark
            if ($original) {
                Copy-Item -LiteralPath $original -Destination $profileTarget -Force
                Write-Host "    Profil d'origine restaure depuis: $original"
            } else {
                Remove-Item -LiteralPath $profileTarget -Force
                Write-Host "    Profil retire. Copie: $copy"
            }
        }
    }
} elseif (Test-Path -LiteralPath $profileTarget) {
    Write-Host "    Le profil $profileTarget n'est pas celui de Lucky Terminal : conserve."
}

# Proposition laissee par une mise a jour : retiree si elle est intacte.
$luckyNew = "$profileTarget.lucky-new"
$profileSource = Join-Path -Path $scriptDir -ChildPath "configs\Microsoft.PowerShell_profile.ps1"
if ((Test-Path -LiteralPath $luckyNew) -and
    ((Get-LuckyTextHash -Path $luckyNew) -eq (Get-LuckyTextHash -Path $profileSource))) {
    Invoke-LuckyAction -Message "Suppression de $luckyNew" -Action {
        Remove-Item -LiteralPath $luckyNew -Force
    }
}
Remove-LuckyState -Key "profile_sha"

foreach ($name in @("aliases", "functions")) {
    $path = Join-Path -Path (Split-Path -Parent -Path $profileTarget) -ChildPath "$name.ps1"
    if ((Test-LuckyState -Key "${name}_created") -and (Test-Path -LiteralPath $path) -and
        ((Get-Item -LiteralPath $path).Length -eq 0)) {
        Invoke-LuckyAction -Message "Suppression de $path (vide)" -Action {
            Remove-Item -LiteralPath $path -Force
        }
    }
    Remove-LuckyState -Key "${name}_created"
}

foreach ($moduleName in @("Terminal-Icons", "z")) {
    if (-not (Get-Module -ListAvailable -Name $moduleName)) {
        Remove-LuckyState -Key "module_$moduleName"
        continue
    }
    if (Confirm-Removal -StateKey "module_$moduleName" -Label "le module $moduleName") {
        Invoke-LuckyAction -Message "Uninstall-Module $moduleName" -Action {
            Uninstall-Module -Name $moduleName -AllVersions -Force -ErrorAction SilentlyContinue
            Remove-LuckyState -Key "module_$moduleName"
        }
    }
}

if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    if (Confirm-Removal -StateKey "omp_winget" -Label "Oh My Posh (winget)") {
        Invoke-LuckyAction -Message "Desinstallation d'Oh My Posh via winget" -Action {
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                & winget.exe uninstall JanDeDobbeleer.OhMyPosh --source winget --accept-source-agreements 2>$null
                Remove-LuckyState -Key "omp_winget"
            } else {
                Write-Host "    winget introuvable - desinstallez Oh My Posh a la main si besoin."
            }
        }
    }
}

if (Confirm-Step -Message "Retirer les settings Windows Terminal Mvnuel ?" -Yes:$Yes) {
    foreach ($target in $terminalTargets) {
        if (-not (Test-Path -LiteralPath $target)) {
            continue
        }
        if (-not (Select-String -LiteralPath $target -Pattern $terminalMark -Quiet)) {
            continue
        }
        Invoke-LuckyAction -Message "Restauration de $target" -Action {
            $unchanged = (Get-FileHash -LiteralPath $target).Hash -eq (Get-FileHash -LiteralPath $terminalSource).Hash
            if (-not $unchanged) {
                Copy-Item -LiteralPath $target -Destination "$target.bak.uninstall.$(Get-Date -Format 'yyyyMMdd-HHmmss')" -Force
            }
            $original = Get-UserBackup -Target $target -Mark $terminalMark
            if ($original) {
                Copy-Item -LiteralPath $original -Destination $target -Force
                Write-Host "    Restaure: $target"
            } else {
                # Windows Terminal recree ses reglages par defaut au lancement.
                Remove-Item -LiteralPath $target -Force
                Write-Host "    Retire: $target"
            }
        }
    }
}

# Theme, marqueurs et dossier ~/.config/mvnuel.
$configDir = Split-Path -Parent -Path $themeTarget
if (Test-Path -LiteralPath $configDir) {
    if (Confirm-Step -Message "Supprimer le theme Mvnuel Oh My Posh ($configDir) ?" -Yes:$Yes) {
        Invoke-LuckyAction -Message "Suppression du theme Mvnuel" -Action {
            $repoThemes = @(Get-ChildItem -Path (Join-Path (Split-Path -Parent $scriptDir) "themes\*\*.omp.json") |
                    ForEach-Object { (Get-FileHash -LiteralPath $_.FullName).Hash })
            if (Test-Path -LiteralPath $themeTarget) {
                if ($repoThemes -contains (Get-FileHash -LiteralPath $themeTarget).Hash) {
                    Remove-Item -LiteralPath $themeTarget -Force
                } else {
                    Write-Host "    Theme personnalise conserve: $themeTarget"
                }
            }
            foreach ($name in @("theme", "version", "last-update-check")) {
                $path = Join-Path -Path $configDir -ChildPath $name
                if (Test-Path -LiteralPath $path) {
                    Remove-Item -LiteralPath $path -Force
                }
            }
            if (@(Get-ChildItem -LiteralPath $configDir -Force).Count -eq 0) {
                Remove-Item -LiteralPath $configDir -Force
            }
        }
    }
}

Write-Host ""
Write-Host 'Desinstallation terminee.'
Write-Host 'Les polices RobotoMono Nerd Font et PSReadLine sont conserves.'
Write-Host 'Si besoin d''un nettoyage plus profond, lance windows/purge_profile.ps1.'
