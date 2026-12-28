# Fonctions utilitaires partagées par les scripts d'installation Windows.
# Dot-sourcer en début de script :  . (Join-Path $PSScriptRoot "_common.ps1")
#
# Pendant PowerShell de scripts/_common.sh (Bash). Les constantes
# $Lucky_Exit_* sont alignées sur les LUCKY_EXIT_* Bash pour permettre un
# diagnostic uniforme quelle que soit la plate-forme.

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# --- Codes de sortie (convention projet, alignée avec scripts/_common.sh) ---
$Script:Lucky_Exit_OK = 0
$Script:Lucky_Exit_Generic = 1
$Script:Lucky_Exit_MissingTool = 2
$Script:Lucky_Exit_Usage = 3
$Script:Lucky_Exit_Cancelled = 10
$Script:Lucky_Exit_UnsupportedOS = 20
$Script:Lucky_Exit_MissingFile = 21

# Version PowerShell minimale requise pour l'installation (PowerShell Core).
# Windows PowerShell 5.1 (Desktop) n'est plus supporté pour installer.
$Script:Lucky_MinPowerShellVersion = [version]'7.0'

# Mode simulation : positionné par chaque script depuis son paramètre -DryRun
# (après dot-source de _common.ps1). Confirm-Step et Invoke-LuckyAction le lisent.
$Script:Lucky_DryRun = $false

function Invoke-Die {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)][string]$Message,
        [int]$ExitCode = $Script:Lucky_Exit_Generic
    )

    Write-Host "[ERROR] $Message" -ForegroundColor Red
    exit $ExitCode
}

function Assert-Windows {
    if (-not (Test-IsWindowsHost)) {
        Invoke-Die 'Ce script est prevu pour Windows.' -ExitCode $Script:Lucky_Exit_UnsupportedOS
    }
}

function Get-PowerShellVersion {
    return $PSVersionTable.PSVersion
}

function Test-PowerShellVersionSupported {
    $v = Get-PowerShellVersion
    return ($null -ne $v) -and ($v -ge $Script:Lucky_MinPowerShellVersion)
}

function Assert-PowerShellVersion {
    [CmdletBinding()]
    param(
        [switch]$Yes
    )

    if (Test-PowerShellVersionSupported) {
        Write-Host "    PowerShell $($PSVersionTable.PSVersion) detecte (>= $($Script:Lucky_MinPowerShellVersion))."
        return
    }

    Write-Host "[WARN]  PowerShell $($PSVersionTable.PSVersion) detecte. Lucky Terminal requiert PowerShell Core $($Script:Lucky_MinPowerShellVersion)+." -ForegroundColor Yellow

    # pwsh (PowerShell 7+) deja installe : il suffit de relancer avec pwsh.
    if (Get-Command pwsh -ErrorAction SilentlyContinue) {
        Write-Host "    pwsh est deja installe. Relancez le script avec :"
        Write-Host "      pwsh -NoProfile -ExecutionPolicy Bypass -File <chemin>"
        exit $Script:Lucky_Exit_UnsupportedOS
    }

    # Mode simulation : on affiche le plan et on s'arrete.
    if ($Script:Lucky_DryRun) {
        Write-Host "[dry-run] winget install Microsoft.PowerShell"
        Write-Host "    (PowerShell 7 requis pour continuer — installation non effectuee en -DryRun)"
        exit $Script:Lucky_Exit_UnsupportedOS
    }

    $install = $Yes
    if (-not $Yes) {
        $answer = Read-Host "Installer PowerShell 7 via winget ? [y/N]"
        $install = $answer -match "^(y|yes|o|oui)$"
    }

    if ($install) {
        $winget = Get-Command winget -ErrorAction SilentlyContinue
        if ($winget) {
            Write-Host "    Installation de PowerShell 7 via winget..."
            & winget.exe install --id Microsoft.PowerShell --exact --accept-package-agreements --accept-source-agreements
        } else {
            Write-Host "    winget introuvable. Installez PowerShell 7 manuellement : https://aka.ms/powershell"
        }
        Write-Host ""
        Write-Host "    PowerShell 7 installe. Fermez toutes les fenetres, puis relancez avec :" -ForegroundColor Yellow
        Write-Host "      pwsh -NoProfile -ExecutionPolicy Bypass -File <chemin>" -ForegroundColor Yellow
        exit $Script:Lucky_Exit_UnsupportedOS
    }

    Invoke-Die "Installation annulee pour incompatibilite (PowerShell 7 requis)." -ExitCode $Script:Lucky_Exit_UnsupportedOS
}

function Confirm-Step {
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [Parameter()][switch]$Yes
    )

    if ($Script:Lucky_DryRun) {
        Write-Host "[dry-run] confirmation: $Message"
        return $true
    }

    if ($Yes) {
        Write-Host "OK (--Yes): $Message"
        return $true
    }

    $answer = Read-Host "$Message [y/N]"
    return $answer -match "^(y|yes|o|oui)$"
}

function Invoke-LuckyAction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [Parameter(Mandatory = $true)][scriptblock]$Action
    )

    if ($Script:Lucky_DryRun) {
        Write-Host "[dry-run] $Message"
        return
    }

    & $Action
}

function Test-RobotoMonoNerdFontInstalled {
    <#
    .SYNOPSIS
        Indique si une variante RobotoMono Nerd Font est deja enregistree (registre + fichiers .ttf/.otf).
    #>
    $faceNeedles = @('RobotoMono', 'Nerd')
    $fontRegPaths = @(
        'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts',
        'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    )
    foreach ($regPath in $fontRegPaths) {
        if (-not (Test-Path -LiteralPath $regPath)) {
            continue
        }
        try {
            $props = Get-ItemProperty -LiteralPath $regPath -ErrorAction Stop
        } catch {
            continue
        }
        foreach ($p in $props.PSObject.Properties) {
            $name = $p.Name
            if ($name -match '^(PS)') {
                continue
            }
            $ok = $true
            foreach ($needle in $faceNeedles) {
                if ($name -notlike "*$needle*") {
                    $ok = $false
                    break
                }
            }
            if ($ok) {
                return $true
            }
        }
    }

    $fontDirs = @(
        (Join-Path -Path $env:LOCALAPPDATA -ChildPath 'Microsoft\Windows\Fonts'),
        (Join-Path -Path $env:Windir -ChildPath 'Fonts')
    )
    foreach ($dir in $fontDirs) {
        if (-not (Test-Path -LiteralPath $dir)) {
            continue
        }
        $hit = Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
            Where-Object {
                $_.Extension -match '^\.(ttf|otf)$' -and
                $_.Name -match '(?i)RobotoMono' -and $_.Name -match '(?i)Nerd'
            } |
            Select-Object -First 1
        if ($hit) {
            return $true
        }
    }

    return $false
}

# --- Journal d'installation (même format que scripts/_common.sh) -------------
# Note ce que Lucky Terminal a réellement ajouté : la désinstallation ne retire
# sans question que ce qui y figure.
function Get-LuckyStatePath {
    return (Join-Path -Path $HOME -ChildPath '.config\mvnuel\install-state')
}

function Test-LuckyState {
    param([Parameter(Mandatory = $true)][string]$Key)

    $path = Get-LuckyStatePath
    if (-not (Test-Path -LiteralPath $path)) {
        return $false
    }
    return [bool](Select-String -LiteralPath $path -Pattern "^$([regex]::Escape($Key))=" -Quiet)
}

function Remove-LuckyState {
    param([Parameter(Mandatory = $true)][string]$Key)

    $path = Get-LuckyStatePath
    if ($Script:Lucky_DryRun -or -not (Test-Path -LiteralPath $path)) {
        return
    }
    $rest = @(Get-Content -LiteralPath $path | Where-Object { $_ -notmatch "^$([regex]::Escape($Key))=" })
    if ($rest.Count -gt 0) {
        Set-Content -LiteralPath $path -Value $rest
    } else {
        Remove-Item -LiteralPath $path -Force
    }
}

function Get-LuckyState {
    param([Parameter(Mandatory = $true)][string]$Key)

    $path = Get-LuckyStatePath
    if (-not (Test-Path -LiteralPath $path)) {
        return $null
    }
    foreach ($line in (Get-Content -LiteralPath $path)) {
        if ($line -like "$Key=*") {
            return $line.Substring($Key.Length + 1)
        }
    }
    return $null
}

# Empreinte d'un fichier texte, insensible au BOM et aux fins de ligne.
function Get-LuckyTextHash {
    param([Parameter(Mandatory = $true)][string]$Path)

    $text = [System.IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($text))
    } finally {
        $sha.Dispose()
    }
    return ([System.BitConverter]::ToString($bytes) -replace '-', '').ToLowerInvariant()
}

function Add-LuckyState {
    param([Parameter(Mandatory = $true)][string]$Key)

    if ($Script:Lucky_DryRun -or (Test-LuckyState -Key $Key)) {
        return
    }
    $path = Get-LuckyStatePath
    Ensure-Dir -Path (Split-Path -Parent -Path $path)
    Add-Content -LiteralPath $path -Value "$Key=1"
}

function Ensure-Dir {
    param(
        [Parameter(Mandatory = $true)][string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

function Test-IsWindowsHost {
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        return $IsWindows
    }

    return $env:OS -eq "Windows_NT"
}

function Refresh-UserPath {
    $machine = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $user = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machine;$user"
}

function Get-ScriptDir {
    param(
        [Parameter(Mandatory = $true)][System.Management.Automation.InvocationInfo]$Invocation
    )

    $dir = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($dir)) {
        $path = $PSCommandPath
        if ([string]::IsNullOrWhiteSpace($path)) {
            $path = $Invocation.MyCommand.Path
        }
        if ([string]::IsNullOrWhiteSpace($path)) {
            Invoke-Die "Impossible de determiner le repertoire du script (PSScriptRoot vide)." -ExitCode $Script:Lucky_Exit_Generic
        }
        $dir = Split-Path -Parent -LiteralPath $path
    }
    return [string](@($dir)[0])
}
