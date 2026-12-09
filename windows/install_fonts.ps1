[CmdletBinding()]
param(
    [switch]$Yes,
    # Enregistre les .ttf/.otf d'un dossier (ex. Nerd Fonts extrait ailleurs) dans les polices utilisateur Windows.
    # Si vide, utilise windows/fonts/RobotoMono/ livré avec le dépôt.
    [string]$NerdFontDirectory = "",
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
    Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_fonts.ps1 [-Yes] [-DryRun]"
    Write-Host "  Options : -Yes  -NerdFontDirectory <chemin>  -DryRun  -Help"
    exit 0
}

Assert-Windows
Assert-PowerShellVersion -Yes:$Yes

if ($DryRun) {
    Write-Host "[dry-run] Mode simulation : aucune modification ne sera effectuee."
}

function Install-UserFontsFromDirectory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory
    )

    if (Test-RobotoMonoNerdFontInstalled) {
        Write-Host "    Police RobotoMono Nerd Font deja installee : aucun enregistrement depuis le dossier."
        return
    }

    if (-not (Test-Path -LiteralPath $Directory)) {
        Write-Warning "Dossier polices introuvable: $Directory"
        return
    }

    $fontFiles = @(
        Get-ChildItem -LiteralPath $Directory -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -match '^\.(ttf|otf)$' }
    )
    if ($fontFiles.Count -eq 0) {
        Write-Warning "Aucun fichier .ttf ou .otf dans: $Directory"
        return
    }

    Write-Host "    $($fontFiles.Count) fichier(s) police a enregistrer..."
    $shell = New-Object -ComObject Shell.Application
    $fontsNs = $shell.Namespace(0x14)
    foreach ($font in $fontFiles) {
        try {
            # 0x10 = pas de boite de dialogue de remplacement (equivalent "Oui a tout" selon versions Windows)
            $fontsNs.CopyHere($font.FullName, 0x10)
            Write-Host "       + $($font.Name)"
        } catch {
            Write-Warning "Echec copie police '$($font.Name)': $($_.Exception.Message)"
        }
    }
}

# Source = -NerdFontDirectory si fourni, sinon le dossier livré avec le dépôt.
$sourceDir = $NerdFontDirectory.Trim()
if ([string]::IsNullOrWhiteSpace($sourceDir)) {
    $sourceDir = Join-Path $scriptDir "fonts\RobotoMono"
}

if (Test-RobotoMonoNerdFontInstalled) {
    Write-Host "==> Police RobotoMono Nerd Font deja installee : rien a faire."
} elseif (-not (Test-Path -LiteralPath $sourceDir)) {
    Write-Warning "==> Dossier polices introuvable : $sourceDir"
    Write-Host "    Installez a la main ou relancez avec -NerdFontDirectory `"<chemin>`"."
} else {
    Write-Host "==> Enregistrement des polices utilisateur (source: $sourceDir)..."
    Invoke-LuckyAction -Message "Enregistrement des polices depuis $sourceDir" -Action {
        Install-UserFontsFromDirectory -Directory $sourceDir
    }
}

Write-Host "OK Etape Fonts terminee."
