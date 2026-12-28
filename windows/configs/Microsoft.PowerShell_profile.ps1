# Mvnuel - PowerShell profile (Windows)
# Copie vers $PROFILE par windows/install.ps1
#
# Oh My Posh : binaire + init (plus de module PowerShell).
# Doc : https://ohmyposh.dev/docs/migrating

# Evite un double affichage du venv dans le prompt.
$env:VIRTUAL_ENV_DISABLE_PROMPT = "1"

# Init Oh My Posh avant Set-StrictMode (le script genere par init n'est pas toujours compatible StrictMode).
$themePath = Join-Path -Path $HOME -ChildPath ".config\mvnuel\mvnuel.omp.json"
$ompShell = if ($PSVersionTable.PSVersion.Major -ge 6) { "pwsh" } else { "powershell" }

if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    if (Test-Path -LiteralPath $themePath) {
        try {
            (& oh-my-posh init $ompShell --config $themePath) | Out-String | Invoke-Expression
        } catch {
            Write-Host "[mvnuel] Echec init Oh My Posh : $($_.Exception.Message)" -ForegroundColor Yellow
        }
    } else {
        Write-Host "[mvnuel] Theme introuvable : $themePath" -ForegroundColor Yellow
    }
} else {
    Write-Host "[mvnuel] oh-my-posh absent du PATH. Installez : winget install JanDeDobbeleer.OhMyPosh --source winget" -ForegroundColor Yellow
    Write-Host "         Puis relancez ce profil :  . `$PROFILE" -ForegroundColor Yellow
}

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (Get-Module -ListAvailable -Name Terminal-Icons) {
    Import-Module Terminal-Icons -ErrorAction SilentlyContinue
}

if (Get-Module -ListAvailable -Name PSReadLine) {
    Import-Module PSReadLine -ErrorAction SilentlyContinue
    $psReadLineModule = Get-Module -ListAvailable -Name PSReadLine | Sort-Object Version -Descending | Select-Object -First 1
    if ($psReadLineModule -and $psReadLineModule.Version -ge [Version]"2.1.0") {
        # Prediction : PSReadLine 2.1+ (souvent absent sur PS 5.1 par defaut).
        Set-PSReadLineOption -PredictionSource History
        Set-PSReadLineOption -PredictionViewStyle ListView
    }
    Set-PSReadLineKeyHandler -Chord "Ctrl+d" -Function DeleteCharOrExit
}

if (Get-Module -ListAvailable -Name z) {
    Import-Module z -ErrorAction SilentlyContinue
}

# cls -> Clear-Host est deja un alias AllScope integre ; ne pas Set-Alias (erreur AllScope sous PS 5.1).

function ll { Get-ChildItem -Force }
function la { Get-ChildItem -Force -Hidden }

# PS 5.1 : Documents\WindowsPowerShell\ ; PS 7+ : souvent Documents\PowerShell\
$__mvnuelProfileDir = $null
if ($PROFILE) {
    $__mvnuelProfileDir = Split-Path -Parent -Path $PROFILE
}
if ($__mvnuelProfileDir) {
    $__aliases = Join-Path -Path $__mvnuelProfileDir -ChildPath "aliases.ps1"
    $__functions = Join-Path -Path $__mvnuelProfileDir -ChildPath "functions.ps1"
    if (Test-Path -LiteralPath $__aliases) {
        . $__aliases
    }
    if (Test-Path -LiteralPath $__functions) {
        . $__functions
    }
    # Vos reglages personnels : Lucky Terminal ne remplace ni ne supprime ce fichier.
    $__local = Join-Path -Path $__mvnuelProfileDir -ChildPath "profile.local.ps1"
    if (Test-Path -LiteralPath $__local) {
        . $__local
    }
}

# --- Lucky Terminal : notification de mise à jour (1x/jour, désactivable) ---
if ($env:LUCKY_UPDATE_CHECK -ne "0") {
    $__luckyMarker = Join-Path -Path $HOME -ChildPath ".config\mvnuel\version"
    if (Test-Path -LiteralPath $__luckyMarker) {
        $__luckyStamp = Join-Path -Path $HOME -ChildPath ".config\mvnuel\last-update-check"
        $__luckyNow = [DateTimeOffset]::Now.ToUnixTimeSeconds()
        $__luckyLast = 0
        if (Test-Path -LiteralPath $__luckyStamp) {
            $__luckyRaw = (Get-Content -LiteralPath $__luckyStamp -Raw).Trim()
            if ($__luckyRaw -match '^\d+$') {
                $__luckyLast = [int64]$__luckyRaw
            }
        }
        if (($__luckyNow - $__luckyLast) -ge 86400) {
            $__luckyInstalled = (Get-Content -LiteralPath $__luckyMarker -Raw).Trim()
            $__luckyLatest = $null
            try {
                $__luckyRelease = Invoke-RestMethod -Uri "https://api.github.com/repos/mvnuel9/lucky_terminal/releases/latest" -Headers @{ "User-Agent" = "lucky-terminal" } -TimeoutSec 3
                $__luckyLatest = ([string]$__luckyRelease.tag_name).TrimStart("v")
            } catch {
                # Réseau indisponible ou API injoignable : on ignore silencieusement.
                $null = $_.Exception.Message
            }
            New-Item -ItemType Directory -Path (Split-Path -Parent -Path $__luckyStamp) -Force | Out-Null
            Set-Content -LiteralPath $__luckyStamp -Value $__luckyNow -NoNewline
            if ($__luckyInstalled -and $__luckyLatest -and ($__luckyInstalled -ne $__luckyLatest)) {
                Write-Host ""
                Write-Host "[Lucky Terminal] Mise à jour disponible : $__luckyInstalled -> $__luckyLatest" -ForegroundColor Cyan
                Write-Host "                 Lancez : lucky-terminal update" -ForegroundColor Cyan
            }
        }
    }
}

# --- Lucky Terminal : filtrage de l'historique (commandes introuvables) ---
# Opt-in : $env:MVNUEL_FILTER_FAILED_CMDS = "1" retire de l'historique les
# commandes non reconnues (CommandNotFoundException) pour ne pas polluer les
# suggestions PSReadLine. Les autres erreurs ne sont pas filtrées (ex. `grep`
# sans correspondance renvoie 1 légitimement).
if ($env:MVNUEL_FILTER_FAILED_CMDS -eq "1") {
    # Le filtrage reconstruit l'historique en mémoire puis le fichier une seule
    # fois à la fermeture : on bascule sur SaveAtExit pour éviter les doublons
    # que SaveIncrementally provoquerait lors de la ré-insertion des entrées.
    try {
        Set-PSReadLineOption -HistorySaveStyle SaveAtExit
    } catch {
        $null = $_.Exception.Message
    }

    $Script:__mvnuelErrorSnapshot = $Error.Count

    if (-not [bool](Get-Variable -Name __mvnuelOriginalPrompt -Scope Global -ErrorAction SilentlyContinue)) {
        $Script:__mvnuelOriginalPrompt = $function:prompt
    }

    function global:prompt {
        # 1. Affiche d'abord le vrai prompt (Oh My Posh) : il lit $? et
        #    $LASTEXITCODE en entrée pour son segment d'erreur, il faut donc
        #    les préserver (aucune instruction avant cet appel).
        if ($Script:__mvnuelOriginalPrompt) {
            $__mvnuelOutput = & $Script:__mvnuelOriginalPrompt
        } else {
            $__mvnuelOutput = "PS $($executionContext.SessionState.Path.CurrentLocation)$('>' * ($nestedPromptLevel + 1)) "
        }

        # 2. Puis filtre l'historique si une commande introuvable est apparue
        #    depuis le dernier prompt (détection via $Error, indépendante de $?).
        $__mvnuelNewErrors = $Error.Count - $Script:__mvnuelErrorSnapshot
        $Script:__mvnuelErrorSnapshot = $Error.Count
        if ($__mvnuelNewErrors -gt 0) {
            $__mvnuelNotFound = $false
            for ($__i = 0; $__i -lt $__mvnuelNewErrors; $__i++) {
                if ($Error[$__i].FullyQualifiedErrorId -eq "CommandNotFoundException") {
                    $__mvnuelNotFound = $true
                    break
                }
            }
            if ($__mvnuelNotFound) {
                try {
                    $__mvnuelItems = @([Microsoft.PowerShell.PSConsoleReadLine]::GetHistoryItems())
                    if ($__mvnuelItems.Count -gt 1) {
                        [Microsoft.PowerShell.PSConsoleReadLine]::ClearHistory()
                        $__mvnuelItems[0..($__mvnuelItems.Count - 2)] | ForEach-Object {
                            [Microsoft.PowerShell.PSConsoleReadLine]::AddToHistory($_.CommandLine)
                        }
                    } elseif ($__mvnuelItems.Count -eq 1) {
                        [Microsoft.PowerShell.PSConsoleReadLine]::ClearHistory()
                    }
                } catch {
                    $null = $_.Exception.Message
                }
            }
        }

        $__mvnuelOutput
    }
}
