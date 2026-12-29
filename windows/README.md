# Lucky Terminal — Windows

![Aperçu du terminal PowerShell](./powershell.png)

Pour **Windows**, tout se passe ici : **PowerShell**, thème **Oh My Posh** façon Automnale, modules utiles (`Terminal-Icons`, navigation rapide, ligne de commande confortable) et un exemple de profil **Windows Terminal**. Pas besoin de lancer les scripts **Linux** ou **macOS** ce dossier est autonome.

---

## 🗂️ Arborescence du dossier

```
windows/
├── configs/
│   ├── Microsoft.PowerShell_profile.ps1
│   ├── mvnuel.omp.json
│   └── windows-terminal-settings.json
├── fonts/
│   ├── README.md
│   └── RobotoMono/          # RobotoMono Nerd Font (glyphes pour le thème)
├── _common.ps1              # Helpers partagés (dot-sourcé)
├── install.ps1              # Orchestre les trois étapes ci-dessous
├── install_fonts.ps1        # Enregistre les polices Nerd Font
├── install_terminal.ps1     # Oh My Posh + modules PowerShell
├── install_profile.ps1      # $PROFILE, thème Oh My Posh, Windows Terminal
├── doctor.ps1               # Diagnostic de l'installation (état final)
├── purge_profile.ps1
├── uninstall.ps1
└── README.md
```

Le dossier **`fonts/`** regroupe les polices **Nerd Font** compatibles avec Oh My Posh et les icônes du terminal ; l’installateur peut aussi pointer vers un dossier de **`.ttf`** que tu as déjà téléchargé ailleurs.

---

## 💡 En clair : à quoi sert chaque script

### Mode one-click (installation en un clic)
- **`install.ps1`** : le **parcours tout-en-un** — enchaîne les trois étapes modulaires ci-dessous et forwarde les paramètres (`-Yes`, `-ForcePSReadLineUpdate`, `-NerdFontDirectory`, `-DryRun`).

### Mode étapes (pour debugger / installer à la carte)
- **`install_fonts.ps1`** : enregistre **RobotoMono Nerd Font** depuis `fonts/RobotoMono/` (ou `-NerdFontDirectory`) dans les polices utilisateur Windows. Détecte les polices déjà installées pour ne pas doublonner.
- **`install_terminal.ps1`** : retire l'ancien module `oh-my-posh` déprécié, installe le **binaire Oh My Posh** via `winget`, puis installe les modules PowerShell (`Terminal-Icons`, `z`, `PSReadLine`).
- **`install_profile.ps1`** : copie le thème Oh My Posh vers `$HOME\.config\mvnuel\`, sauvegarde et remplace `$PROFILE`, crée `aliases.ps1`/`functions.ps1`, propose d'écraser le `settings.json` de Windows Terminal.

### Diagnostic
- **`doctor.ps1`** : vérifie l'état final (version PowerShell, Oh My Posh, modules, profil, thème, polices, Windows Terminal) et affiche un résumé `[OK]` / `[WARN]` / `[ERROR]`. Sortie `0` si tout va bien, `1` sinon.

### Installateur `.msi`

Construit sous Linux avec `./packaging/windows/build-msi.sh --version 2.1.0` (paquets `wixl` et `msitools`). Il installe le projet dans `%LOCALAPPDATA%\Programs\LuckyTerminal` et ajoute `lucky-terminal` au `PATH`.

- Mise à jour : installer le nouveau `.msi`, puis `lucky-terminal update`.
- Retrait : `lucky-terminal uninstall`, puis « Applications installées » de Windows.
- Vos réglages vont dans `profile.local.ps1` (à côté de `$PROFILE`), jamais remplacé. Un profil modifié est conservé à la mise à jour ; la nouvelle version est posée en `.lucky-new`.

### Désinstallation
- **`uninstall.ps1`** : retire ce que le projet a ajouté et restaure ton ancien profil et tes réglages Windows Terminal s'ils existaient. Un module ou Oh My Posh déjà présent avant est conservé ([détail](../docs/GUIDE.md#ce-que-fait-la-désinstallation)).
- **`purge_profile.ps1`** : nettoyage plus poussé quand il reste des réglages ou fichiers liés au profil (option pour l'historique si tu veux repartir vraiment à plat).

Les fichiers dans **`configs/`** sont les **modèles** copiés ou fusionnés vers ton utilisateur (`$PROFILE`, `.config`, etc.) selon ce que fait le script.
Le fichier **`_common.ps1`** contient des helpers partagés (`Confirm-Step`, `Ensure-Dir`, `Test-IsWindowsHost`, etc.) et n'est pas destiné à être lancé directement.

---

## 📌 Prérequis

- **PowerShell** 7.0+ (**PowerShell Core** requis pour installer ; Windows PowerShell 5.1 n'est plus supporté). Si tu lances le script depuis PowerShell 5.1, il **propose d'installer PowerShell 7 via winget** (auto en `-Yes`), puis il faudra relancer avec `pwsh`.
- Politique d’exécution qui permet de lancer les scripts utilisateur (souvent `RemoteSigned` en local)
- **Internet** pour winget / modules / téléchargements
- **Police Nerd Font** : le dépôt fournit **RobotoMono** sous `fonts/RobotoMono/` ; tu peux aussi passer un dossier contenant les `.ttf` à l’installation (voir ci-dessous)

---

## ⌨️ Commandes

**Point d'entrée unifié** (depuis la racine du dépôt) :

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 install -Yes
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 doctor
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 theme set ocean
```

Sous-commandes : `install`, `uninstall`, `doctor`, `theme list|set|preview`,
`bundle` (via bash), `version`, `help`.

**Installation one-click** (script direct, dans PowerShell ou en invoquant `powershell` / `pwsh`) :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1
```

**Sans questions** :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes
```

**Installation étape par étape** (même ordre que le script maître) :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_fonts.ps1 -Yes
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_terminal.ps1 -Yes
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_profile.ps1 -Yes
```

`-NoProfile` évite de charger un ancien profil pendant l’installation (anciennes invites du type `Set-PoshPrompt`, etc.).

**Forcer une mise à jour de PSReadLine** (si tu as un souci de version verrouillée) :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes -ForcePSReadLineUpdate
```

**Indiquer un dossier de polices déjà extraits** (fichiers `.ttf`) :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes -NerdFontDirectory "$env:USERPROFILE\Downloads\RobotoMono"
```

(adapte le chemin à ton dossier.)

**Désinstallation** :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\uninstall.ps1
```

**Sans invites** :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\uninstall.ps1 -Yes
```

**Purge résiduelle du profil** :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\purge_profile.ps1
```

Avec historique PSReadLine :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\purge_profile.ps1 -Yes -WithHistory
```

### Options communes

Tous les scripts acceptent :

| Option     | Effet                                                              |
| ---------- | ------------------------------------------------------------------ |
| `-Yes`     | Mode non interactif (répond « oui » aux confirmations).            |
| `-DryRun`  | Affiche le plan d'exécution sans rien modifier.                    |
| `-Help`    | Affiche l'aide.                                                    |

---

## 🖥️ Windows Terminal

Le fichier **`configs/windows-terminal-settings.json`** est un **exemple complet**. Si tu as déjà une config riche, il vaut mieux **fusionner** les couleurs et le profil PowerShell plutôt que d’écraser tout le fichier d’un coup.

Si Windows Terminal affiche une alerte « font not found », installe les polices depuis `fonts/RobotoMono/` (clic droit sur les `.ttf` → installer) ou repasse par **`-NerdFontDirectory`** à l’installation.

---

## 🌍 Autres plateformes & doc générale

- **Linux** : `[linux/](../linux/)`
- **macOS** : `[macos/](../macos/)`
- **Vue d’ensemble** : [README à la racine](../README.md)

Références : [Oh My Posh](https://ohmyposh.dev/) · [Nerd Fonts](https://www.nerdfonts.com/) · [Télécharger RobotoMono Nerd Font](https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/RobotoMono.zip)

Bon terminal ! 🍀