# Guide détaillé — Lucky Terminal

> **Documentation complète** : dépannage, codes de sortie, empreinte sur `$HOME`,
> matrice de compatibilité, exemples avancés et sécurité des sources.
> Pour une prise en main rapide, voir le [README](../README.md) à la racine.

---

## 🛟 Dépannage rapide

Symptômes les plus courants et leur correction express. Si rien ne marche, lance le script avec `--verbose` (Bash) ou ajoute `-Verbose` (PowerShell) et copie l'erreur en issue.

### Linux & macOS (Bash)

| Symptôme                                                                                | Cause probable                                                                                            | Correction                                                                                                                        |
| --------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `Permission denied` au lancement                                                        | Le bit exécutable n'est pas posé.                                                                         | `chmod +x linux/install.sh` (idem `macos/`, sous-scripts `install_*`).                                                            |
| `Ce script est prévu pour macOS (Darwin)` (exit `20`)                                   | Tu as lancé un script `macos/` sur Linux (ou inversement).                                                | Utilise le dossier qui correspond à ton OS. Vérifie : `uname -s` doit être `Darwin` pour macOS.                                   |
| `Dépôt incomplet : <chemin>/.zshrc introuvable` (exit `21`)                             | Le dépôt a été cloné incomplètement, ou tu lances le script depuis le mauvais dossier.                    | Lance les scripts **depuis la racine** du dépôt cloné : `./linux/install.sh`, pas `cd linux && ./install.sh`.                     |
| `Oh My Zsh manquant. Lancez d'abord : ./<os>/install_terminal.sh` (exit `21`)           | Tu lances `install_profile.sh` en mode étape sans avoir fait `install_terminal.sh` avant.                 | Respecte l'ordre : `install_powerline.sh` → `install_terminal.sh` → `install_profile.sh`. Ou utilise `install.sh` (orchestrateur).|
| `Commande requise introuvable : 'brew'` (exit `2`)                                      | Homebrew n'est pas installé sur macOS.                                                                    | Installer Homebrew : `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"`.            |
| `URL non HTTPS refusée : http://...` (exit `1`)                                         | Une variable d'environnement (`OHMYZSH_INSTALL_URL`, etc.) pointe sur du HTTP non sécurisé.               | Utilise une URL `https://`. Si vraiment nécessaire (réseau d'entreprise) : `LUCKY_ALLOW_HTTP=1 ./linux/install.sh` (déconseillé). |
| `Vérification d'intégrité échouée` (exit `1`)                                           | Le SHA256 calculé ne correspond pas à `OHMYZSH_INSTALL_SHA256`.                                           | Recalcule le SHA256 sur la version courante du fichier amont, ou désactive le pinning (vide la variable).                         |
| Le prompt s'affiche, mais les **séparateurs** Powerline sont des points d'interrogation | La police Powerline / Nerd Font n'est pas active dans ton émulateur de terminal.                          | GNOME Terminal → Préférences → profil → Police : `RobotoMono Nerd Font` ou `Roboto Mono for Powerline`. iTerm2 → Profils → Texte. |
| `fc-cache introuvable` (warning Linux)                                                  | Le paquet `fontconfig` n'est pas installé.                                                                | `sudo apt install fontconfig` (Debian/Ubuntu) · `sudo dnf install fontconfig` (Fedora) · `sudo pacman -S fontconfig` (Arch). Sur macOS, ignore : Cocoa gère le cache des polices. |
| Le profil GNOME Terminal « Mvnuel » n'apparaît pas                                      | `dconf` n'a pas pu écrire (session non-GNOME, gestionnaire alternatif).                                   | Importe le profil à la main : Préférences → ⋮ → Importer → `linux/configs/terminal_profile.dconf`.                                |
| Le profil **Terminal.app** ne s'importe pas (macOS)                                     | `python3` absent ou Terminal.app fermé.                                                                   | Double-clic sur `macos/mvnuel.terminal`, puis Préférences → Profils → bouton « Par défaut ».                                      |

### Windows (PowerShell)

| Symptôme                                                                                  | Cause probable                                                                          | Correction                                                                                                                                                |
| ----------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `... cannot be loaded because running scripts is disabled`                                | Politique d'exécution restrictive.                                                      | Utilise `-ExecutionPolicy Bypass` à l'invocation : `powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1`.                           |
| `winget introuvable` (warning)                                                            | Windows < 10 1809 ou App Installer désinstallée.                                        | Installer **App Installer** depuis le Microsoft Store, ou télécharger Oh My Posh manuellement : <https://ohmyposh.dev/docs/installation/windows>.         |
| `oh-my-posh n'est pas encore dans le PATH` après install                                  | Le PATH n'a pas été rafraîchi dans la session courante.                                 | Ferme et rouvre **complètement** PowerShell / Windows Terminal. Si ça persiste, vérifie `Get-Command oh-my-posh`.                                         |
| `PSReadLine n'a peut-être pas été mis à jour (fichiers verrouillés)`                      | PSReadLine est chargé par la session courante, donc impossible à remplacer.             | Ferme **toutes** les fenêtres PowerShell / Windows Terminal, puis relance avec `-ForcePSReadLineUpdate`.                                                  |
| `Profil source introuvable: ...\Microsoft.PowerShell_profile.ps1` (exit `21`)             | Tu lances depuis l'extérieur du dépôt, ou le clone est partiel.                         | Vérifie que `windows\configs\Microsoft.PowerShell_profile.ps1` existe. Lance depuis la racine du dépôt cloné.                                             |
| Les **glyphes** du prompt apparaissent comme des carrés ☐ ou des `?`                      | Windows Terminal n'utilise pas de Nerd Font.                                            | `settings.json` → profil PowerShell → `"font": { "face": "RobotoMono Nerd Font" }`. Réinstaller la police via `install_fonts.ps1` si besoin.              |
| `Ce script est prevu pour Windows` (exit `20`)                                            | Tu as lancé un `.ps1` du dossier `windows/` sur PowerShell Core macOS/Linux.            | Les scripts `windows/` sont **Windows uniquement**. Sur macOS/Linux, utilise les scripts Bash de leur dossier respectif.                                  |
| `PowerShell 5.x detecte. Lucky Terminal requiert PowerShell Core 7.0+` (exit `20`)        | Tu lances l'installation depuis **Windows PowerShell 5.1** (Desktop).                   | Le script **propose d'installer PowerShell 7 via winget** (auto en `-Yes`). Sinon : `winget install Microsoft.PowerShell` puis relance via `pwsh -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1`. |

### Désinstallation / repartir de zéro

| Cas                                                       | Commande à exécuter                                                                                                       |
| --------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| Annuler l'install (Linux/macOS) et retrouver ses réglages | `./linux/uninstall.sh` (idem `macos/`).                                                                                   |
| Supprimer aussi Oh My Zsh, `~/.zshrc` **et ses sauvegardes** | `./linux/purge_zsh.sh` (idem `macos/`) — destructif, voir ci-dessous.                                                  |
| Annuler l'install Windows et retrouver ses réglages       | `powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\uninstall.ps1`.                                            |
| Tout virer côté Windows (profil + thème + historique)     | `powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\purge_profile.ps1 -Yes -WithHistory` (supprime aussi les sauvegardes). |
| Restaurer un fichier écrasé                               | Les anciennes versions sont sauvegardées avec le suffixe `.bak.mvnuel-<YYYYMMDD-HHMMSS>` à côté du fichier original.      |

> **Astuce** : prévisualise la désinstallation avec `--dry-run --yes` (Linux/macOS) ou `-DryRun` (Windows).

#### Ce que fait la désinstallation

- **Fichiers remplacés** (`~/.zshrc`, `~/.vimrc`, dircolors, Konsole, Alacritty, Kitty, WezTerm) : la sauvegarde `.bak.mvnuel-*` la plus récente qui vient de vous est restaurée ; sans sauvegarde, le fichier de Lucky Terminal est supprimé. Un fichier qui n'est pas le nôtre est laissé tel quel. Si vous l'avez modifié depuis l'installation, une copie `<fichier>.before-uninstall-<ts>` est gardée.
- **Ajouts en fin de fichier** (`~/.bashrc`, `config.fish`, `terminalrc` xfce4) : seules les lignes ajoutées sont retirées.
- **Profils GNOME Terminal / Terminal.app** : seul « Mvnuel » est retiré et le profil par défaut précédent est rétabli.
- **Journal d'installation** (`~/.config/mvnuel/install-state`) : il note ce que Lucky Terminal a réellement ajouté (Oh My Zsh, plug-ins, `oh-my-posh`, powerline-status, `~/.aliases`, `~/.functions`, shell précédent ; sous Windows : Oh My Posh, modules). Seul ce qui y figure est retiré avec `--yes`.
- **Sans trace dans le journal** (outil déjà présent, ou installation antérieure à ce journal) : l'élément est conservé avec `--yes`. En mode interactif, une confirmation explicite est demandée pour Oh My Zsh, powerline-status et le shell (sous Windows : modules et Oh My Posh). `oh-my-posh` sous Linux/macOS n'est jamais retiré sans trace : `rm ~/.local/bin/oh-my-posh`.
- **Toujours conservés** : les sauvegardes `.bak.mvnuel-*`, les paquets système et Homebrew, un thème retouché à la main, les polices présentes avant l'installation, les lignes `PATH` ajoutées par `pipx ensurepath`, les polices Windows.

> ⚠️ `purge_zsh.sh` supprime `~/.zshrc` et les `~/.zshrc.bak.mvnuel-*`. Lancé après `uninstall.sh`, il efface donc le `~/.zshrc` qui vient d'être restauré.

### Codes de sortie

Tous les scripts utilisent les mêmes codes pour faciliter le debug en CI / supervision :

| Code | Constante (Bash / PowerShell)                                       | Sens                                              |
| ---- | ------------------------------------------------------------------- | ------------------------------------------------- |
| `0`  | `LUCKY_EXIT_OK` / `$Script:Lucky_Exit_OK`                           | Succès.                                           |
| `1`  | `LUCKY_EXIT_GENERIC` / `$Script:Lucky_Exit_Generic`                 | Erreur générique non classée.                     |
| `2`  | `LUCKY_EXIT_MISSING_TOOL` / `$Script:Lucky_Exit_MissingTool`        | Une commande/dépendance attendue est absente.     |
| `3`  | `LUCKY_EXIT_USAGE` / `$Script:Lucky_Exit_Usage`                     | Mauvais usage CLI (option inconnue, etc.).        |
| `10` | `LUCKY_EXIT_CANCELLED` / `$Script:Lucky_Exit_Cancelled`             | Refus utilisateur (réponse `n` à un `--confirm`). |
| `20` | `LUCKY_EXIT_UNSUPPORTED_OS` / `$Script:Lucky_Exit_UnsupportedOS`    | Plateforme inattendue.                            |
| `21` | `LUCKY_EXIT_MISSING_FILE` / `$Script:Lucky_Exit_MissingFile`        | Fichier requis du dépôt absent.                   |

---

## 🧩 CLI unifiée `lucky-terminal` (v1.2.0)

Un point d'entrée racine `./lucky-terminal` regroupe les opérations courantes
sans remplacer les scripts historiques (qui restent fonctionnels).

### Commandes

| Commande                                | Effet                                                                 |
| --------------------------------------- | --------------------------------------------------------------------- |
| `./lucky-terminal install [options]`    | Installe pour l'OS auto-détecté (Linux → `linux/install.sh`, macOS → `macos/install.sh`). |
| `./lucky-terminal uninstall [options]`  | Désinstalle pour l'OS auto-détecté (`linux/uninstall.sh`, `macos/uninstall.sh`). |
| `./lucky-terminal doctor`               | Diagnostique l'installation (`scripts/doctor.sh`).                    |
| `./lucky-terminal report`               | Rapport de diagnostic écrit dans `logs/doctor-<timestamp>.log`.       |
| `./lucky-terminal rollback [--list] [<fichier>]` | Restaure la sauvegarde `.bak.mvnuel-*` la plus récente.      |
| `./lucky-terminal theme list\|set\|preview` | Gère les thèmes interchangeables (`themes/`).                      |
| `./lucky-terminal bundle [options]`     | Génère les archives de distribution (`scripts/bundle.sh`).            |
| `./lucky-terminal version`              | Affiche la version (fichier `version` ou tag git).                    |
| `./lucky-terminal help`                 | Affiche l'aide.                                                       |

### Options transmises

Les options `--yes`, `--dry-run` et `--verbose` sont transmises telles quelles au
script sous-jacent. Pour `bundle`, les options sont celles de `scripts/bundle.sh`
(`--os`, `--version`, `--out-dir`, `--dry-run`, …).

### `doctor` (diagnostic)

`./lucky-terminal doctor` vérifie l'état final de l'installation et affiche un
résumé `[OK]` / `[WARN]` / `[ERROR]` par élément :

- shell (`zsh` + shell de connexion par défaut),
- Oh My Zsh et ses plug-ins (`zsh-syntax-highlighting`, `zsh-autosuggestions`),
- moteur de prompt `oh-my-posh` + thème `~/.config/mvnuel/mvnuel.omp.json`,
  `~/.zshrc`, `~/.dircolors`,
- `powerline-status` (pipx) et config Vim (optionnels, informatif),
- polices Powerline,
- profil de terminal (GNOME Terminal, Konsole, xfce4-terminal, Alacritty, Kitty ou WezTerm selon ce qui est installé sur Linux ; Terminal.app sur macOS).

Sortie : `0` si aucun échec (les avertissements ne font pas échouer), `1` sinon.

**Windows** dispose de son propre doctor :

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\windows\doctor.ps1
```

Il vérifie : version PowerShell (7.0+), binaire Oh My Posh, modules
(`Terminal-Icons`, `z`, `PSReadLine`), profil PowerShell, thème `mvnuel.omp.json`,
police RobotoMono Nerd Font et profil Windows Terminal.

### `theme` (thèmes interchangeables)

Les variantes de thème vivent dans [`themes/`](../themes/) (`automnale`, `ocean`,
`foret`). Le format unique est `.omp.json` (Oh My Posh), sur les trois OS depuis
la v2.0.0 ; les `.zsh-theme` (v1.x) sont conservés en legacy, non utilisés.

```bash
./lucky-terminal theme list              # liste les thèmes + thème actif
./lucky-terminal theme preview ocean     # affiche la palette d'un thème
./lucky-terminal theme set ocean         # active un thème (Oh My Posh)
./lucky-terminal theme set ocean --dry-run  # prévisualise sans modifier
```

`theme set` copie le `.omp.json` dans `~/.config/mvnuel/mvnuel.omp.json` (avec
sauvegarde `.bak.mvnuel-*`) et écrit le marqueur `~/.config/mvnuel/theme`.
Côté Windows, le point d'entrée PowerShell fait exactement la même chose :
`pwsh -File .\lucky-terminal.ps1 theme set ocean`.

### Personnalisation via variables

Choisir le thème **dès l'installation** :

```bash
LUCKY_THEME=ocean ./lucky-terminal install --yes
# ou directement :
LUCKY_THEME=ocean ./linux/install_profile.sh --yes
```

`LUCKY_THEME` accepte n'importe quel dossier de `themes/` (`automnale`, `ocean`,
`foret`). Défaut = `automnale` (repli automatique si le nom est introuvable).

### Filtrage de l'historique (commandes introuvables)

Opt-in, **désactivé par défaut**. Quand il est actif, les commandes qui
échouent avec « commande introuvable » sont retirées de l'historique pour ne
pas polluer les suggestions (zsh-autosuggestions / PSReadLine) :

```bash
# Linux / macOS (zsh) — à ajouter dans ~/.zshrc
export MVNUEL_FILTER_FAILED_CMDS=1
```

```powershell
# Windows (PowerShell) — à ajouter dans $PROFILE
$env:MVNUEL_FILTER_FAILED_CMDS = "1"
```

Détection par plateforme :

- **zsh** : hook `precmd` — retire la dernière entrée quand le code de sortie
  vaut `127` (convention « command not found »).
- **PowerShell** : enveloppe la fonction `prompt` — retire la dernière entrée
  quand une `CommandNotFoundException` est apparue depuis le dernier prompt.
  Bascule PSReadLine sur `SaveAtExit` (l'historique est alors écrit en une
  fois à la fermeture, ce qui évite les doublons dans le fichier).

**Limites** : seules les commandes « introuvables » sont filtrées. Les autres
codes d'erreur ne le sont **pas** — par exemple `grep` sans correspondance
renvoie `1` légitimement et reste dans l'historique. En PowerShell, une
commande native qui retourne réellement `127` (script `exit 127`) sera aussi
filtrée ; et si PSReadLine n'est pas initialisé (session non interactive), le
filtrage est silencieusement ignoré.

#### Bash (bonus, non installé)

Le projet n'embarque pas de `.bashrc` (le shell interactif est Zsh). Les
utilisateurs de Bash interactif peuvent ajouter ceci à `~/.bashrc` :

```bash
if [[ "${MVNUEL_FILTER_FAILED_CMDS:-0}" == "1" ]]; then
  _mvnuel_filter_failed() {
    local rc=$?
    if (( rc == 127 )); then
      history -d $((HISTCMD - 1)) 2>/dev/null
    fi
  }
  PROMPT_COMMAND="_mvnuel_filter_failed${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
fi
```

### `rollback` et `report` (observabilité)

```bash
./lucky-terminal rollback --list          # liste les sauvegardes .bak.mvnuel-*
./lucky-terminal rollback ~/.zshrc        # restaure la sauvegarde la plus récente
./lucky-terminal report                   # diagnostic + copie dans logs/doctor-<ts>.log
```

`rollback` restaure la sauvegarde `.bak.mvnuel-*` la plus récente du fichier
donné, en conservant d'abord l'état courant (`*.before-rollback-<ts>`).
`report` équivaut à `doctor --report`.

### `update` (mise à jour)

```bash
./lucky-terminal update --check     # compare version installée vs distante
./lucky-terminal update --dry-run   # affiche le plan
./lucky-terminal update             # met à jour vers la dernière release
```

Deux chemins selon l'installation :

- **Dépôt git cloné** : `git pull` + ré-application de `install_profile.sh`.
- **Installé depuis une archive** : téléchargement du dernier bundle de l'OS,
  vérification SHA256, extraction, puis `install_profile.sh` + marqueur de
  version (`~/.config/mvnuel/version`).

Windows : `pwsh -File .\lucky-terminal.ps1 update [check]` (même logique,
via `install_profile.ps1`).

#### Notification automatique de mise à jour

Dès qu'une version est installée (via `install` ou `update`), elle est
enregistrée dans `~/.config/mvnuel/version`. Au démarrage du shell
(`.zshrc` sur Linux/macOS, profil PowerShell sur Windows), une vérification
légère est effectuée **une fois par jour** : si une version plus récente est
publiée sur GitHub, un message propose de lancer `lucky-terminal update`.

- **Désactivation** : `export LUCKY_UPDATE_CHECK=0` (zsh) ou
  `$env:LUCKY_UPDATE_CHECK = "0"` (PowerShell) dans votre config.
- La vérification interroge l'API GitHub Releases (timeout 2–3 s) et n'envoie
  aucune donnée ; en cas d'absence de réseau, elle reste silencieuse.

### Installation par paquet (`.deb`)

| Étape        | Commande                                                              |
| ------------ | --------------------------------------------------------------------- |
| Installer    | `sudo apt install ./lucky-terminal_<version>_all.deb`                 |
| Configurer   | `lucky-terminal install` (sans `sudo`)                                |
| Mettre à jour | installer le nouveau `.deb`, puis `lucky-terminal update`            |
| Retirer      | `lucky-terminal uninstall`, puis `sudo apt remove lucky-terminal`     |

Les fichiers vont dans `/usr/share/lucky-terminal`. `bundle` n'est disponible que depuis le dépôt, et les rapports de `doctor` sont écrits dans `~/.local/state/lucky-terminal/logs/`.

### Tes réglages : `~/.zshrc.local`

Mets tes ajouts (PATH, nvm, bun, variables comme `MVNUEL_FILTER_FAILED_CMDS=1`) dans `~/.zshrc.local` (Linux et macOS). Lucky Terminal le charge, mais ne le remplace ni ne le supprime jamais.

Lors d'une réinstallation ou d'une mise à jour :

- un `~/.zshrc` de Lucky Terminal **non modifié** est sauvegardé puis remplacé ;
- un `~/.zshrc` **modifié** est conservé (avec `--yes` ou sans terminal interactif ; sinon une confirmation est demandée) et la nouvelle version est posée dans `~/.zshrc.lucky-new` ;
- le thème actif est conservé.

Un `~/.zshrc` conservé ne charge `~/.zshrc.local` que s'il contient la ligne `[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local`.

> Certains installeurs (nvm, bun…) écrivent directement dans `~/.zshrc` : déplace ces lignes dans `~/.zshrc.local`.

### Installation par `.msi` (Windows)

Même principe que le `.deb` : installer le `.msi`, puis `lucky-terminal install`. Pour mettre à jour, installer le nouveau `.msi` puis `lucky-terminal update`. Les réglages personnels vont dans `profile.local.ps1`, à côté de `$PROFILE` ; un profil modifié et le thème actif sont conservés.

### Plateformes

- **Linux / macOS** : gérés par `./lucky-terminal` (Bash).
- **Windows** : géré par `./lucky-terminal.ps1` (PowerShell) — `install`,
  `uninstall`, `doctor`, `theme`, `bundle` (via bash), `version`, `help`.
  Les options communes `-Yes`, `-DryRun` et `-Help` sont acceptées.

### Exemples

```bash
./lucky-terminal install --dry-run --yes   # prévisualise l'installation
./lucky-terminal uninstall --yes           # désinstallation non interactive
./lucky-terminal doctor                    # vérifie l'état final
./lucky-terminal bundle --os linux         # bundle Linux uniquement
./lucky-terminal version
```

---

## 🏠 Empreinte sur ton `$HOME`

Liste exhaustive de ce que **chaque script** dépose, écrase ou modifie dans ton répertoire utilisateur. Tout fichier de configuration déjà présent et différent est **sauvegardé** sous la forme `<chemin>.bak.mvnuel-<YYYYMMDD-HHMMSS>` (Bash) ou `<chemin>.bak.mvnuel.<yyyyMMdd-HHmmss>` (PowerShell) avant écrasement.

### Linux (`linux/install.sh`)

| Cible                                                                       | Action                  | Posée par               | Source / contenu                                              |
| --------------------------------------------------------------------------- | ----------------------- | ----------------------- | ------------------------------------------------------------- |
| `~/.vimrc`                                                                  | sauvegarde + copie      | `install_powerline.sh`  | `linux/configs/.vimrc` (charge `powerline-status`).           |
| `~/.fonts/`                                                                 | `mkdir -p`              | `install_powerline.sh`  | dossier de polices utilisateur.                               |
| `~/.fonts/RobotoMono/`                                                      | copie récursive         | `install_powerline.sh`  | `linux/fonts/RobotoMono` (Roboto Mono for Powerline TTF).     |
| `~/.oh-my-zsh/`                                                             | clone + install         | `install_terminal.sh`   | script officiel Oh My Zsh (URL surchargeable, voir Sécurité) ; un `~/.zshrc` existant n'est pas touché (`KEEP_ZSHRC`). |
| `~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting/`                      | `git clone --depth=1`   | `install_profile.sh`    | <https://github.com/zsh-users/zsh-syntax-highlighting>        |
| `~/.oh-my-zsh/custom/plugins/zsh-autosuggestions/`                          | `git clone --depth=1`   | `install_profile.sh`    | <https://github.com/zsh-users/zsh-autosuggestions>            |
| `~/.local/bin/oh-my-posh`                                                   | copie binaire           | `install_terminal.sh`   | release GitHub épinglée (`OHMYPOSH_VERSION`, SHA256).         |
| `~/.config/mvnuel/mvnuel.omp.json`                                          | copie                   | `install_profile.sh`    | `themes/<actif>/<actif>.omp.json` (thème Oh My Posh).         |
| `~/.config/mvnuel/theme`                                                    | écriture                | `install_profile.sh`    | marqueur du thème actif (ex. `automnale`).                    |
| `~/.config/mvnuel/install-state`, `version`                                 | écriture                | scripts d'installation  | journal des ajouts (relu par `uninstall.sh`) et version.      |
| `~/.aliases`, `~/.functions`                                                | `touch` (placeholders)  | `install_terminal.sh`   | fichiers vides destinés à tes ajouts perso.                   |
| `~/.bashrc`, `~/.config/fish/config.fish`                                   | append (opt-in `MVNUEL_ENABLE_BASH/FISH`) | `install_profile.sh` | initialisation oh-my-posh.                |
| `~/.zshrc`                                                                  | sauvegarde + copie      | `install_profile.sh`    | `linux/configs/.zshrc` (initialise oh-my-posh).               |
| `~/.dircolors`                                                              | sauvegarde + copie      | `install_profile.sh`    | `linux/configs/dircolors`.                                    |
| Profil GNOME Terminal `fb358fc9-…-1d25c649e633`                             | `dconf load` + `write`  | `install_profile.sh`    | `linux/configs/terminal_profile.dconf` (devient profil défaut).|
| `~/.local/share/konsole/Mvnuel.colorscheme`                                 | copie (si Konsole installé) | `install_profile.sh` | `linux/configs/Mvnuel.colorscheme`.                            |
| `~/.config/xfce4/terminal/terminalrc`                                       | append (avec backup, si xfce4-terminal installé) | `install_profile.sh` | `linux/configs/xfce4-terminal.rc`. |
| `~/.config/alacritty/alacritty.toml`                                        | copie (avec backup, si Alacritty installé) | `install_profile.sh` | `linux/configs/alacritty-mvnuel.toml`. |
| `~/.config/kitty/kitty.conf`                                                | copie (avec backup, si Kitty installé) | `install_profile.sh` | `linux/configs/kitty-mvnuel.conf`. |
| `~/.config/wezterm/wezterm.lua`                                             | copie (avec backup, si WezTerm installé) | `install_profile.sh` | `linux/configs/wezterm-mvnuel.lua`. |
| Shell de connexion utilisateur                                              | `chsh -s $(which zsh)`  | `install_profile.sh`    | bascule vers Zsh, seulement s’il ne l’est pas déjà.            |

### macOS (`macos/install.sh`)

| Cible                                                                       | Action                  | Posée par               | Source / contenu                                              |
| --------------------------------------------------------------------------- | ----------------------- | ----------------------- | ------------------------------------------------------------- |
| `~/.vimrc`                                                                  | sauvegarde + copie      | `install_powerline.sh`  | `macos/configs/.vimrc`.                                       |
| `~/Library/Fonts/RobotoMono/`                                               | copie récursive         | `install_powerline.sh`  | `macos/fonts/RobotoMono`.                                     |
| `~/.aliases`, `~/.functions`                                                | `touch` (placeholders)  | `install_terminal.sh`   | fichiers vides destinés à tes ajouts perso.                   |
| `~/.oh-my-zsh/`                                                             | clone + install         | `install_terminal.sh`   | script officiel Oh My Zsh.                                    |
| `~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting/`                      | `git clone --depth=1`   | `install_profile.sh`    | mêmes sources qu'en Linux.                                    |
| `~/.oh-my-zsh/custom/plugins/zsh-autosuggestions/`                          | `git clone --depth=1`   | `install_profile.sh`    | idem.                                                         |
| `~/.local/bin/oh-my-posh`                                                   | copie binaire           | `install_terminal.sh`   | release GitHub épinglée (`OHMYPOSH_VERSION`, SHA256).         |
| `~/.config/mvnuel/mvnuel.omp.json`                                          | copie                   | `install_profile.sh`    | `themes/<actif>/<actif>.omp.json` (thème Oh My Posh).         |
| `~/.config/mvnuel/theme`                                                    | écriture                | `install_profile.sh`    | marqueur du thème actif.                                      |
| `~/.config/mvnuel/install-state`, `version`                                 | écriture                | scripts d'installation  | journal des ajouts (relu par `uninstall.sh`) et version.      |
| `~/.zshrc`                                                                  | sauvegarde + copie      | `install_profile.sh`    | `macos/configs/.zshrc` (initialise oh-my-posh).               |
| `~/.dircolors`, `~/.dircolors.terminal`                                     | sauvegarde + copie      | `install_profile.sh`    | `macos/configs/dircolors{,.terminal}`.                        |
| `~/Library/Preferences/com.apple.Terminal.plist`                            | merge via `plistlib`    | `install_profile.sh`    | profil « Mvnuel » défini comme défaut + au démarrage.         |

> macOS ne déclenche **pas** de `chsh` : Zsh est déjà le shell de login par défaut depuis Catalina.

### Windows (`windows\install.ps1`)

| Cible                                                                                            | Action                | Posée par              | Source / contenu                                          |
| ------------------------------------------------------------------------------------------------ | --------------------- | ---------------------- | --------------------------------------------------------- |
| `$env:LOCALAPPDATA\Microsoft\Windows\Fonts\RobotoMono*.ttf` (et `.otf`)                          | copie + registre user | `install_fonts.ps1`    | `windows\fonts\RobotoMono` (ou `-NerdFontDirectory`).     |
| `$HOME\.config\mvnuel\install-state`, `theme`                                                    | écriture              | scripts d'installation | journal des ajouts (relu par `uninstall.ps1`) et thème actif. |
| `$HOME\.config\mvnuel\mvnuel.omp.json`                                                           | copie (écrase)        | `install_profile.ps1`  | `themes\<actif>\<actif>.omp.json` (source unique, `$env:LUCKY_THEME`). |
| `$PROFILE.CurrentUserCurrentHost` (`Microsoft.PowerShell_profile.ps1`, dans `Documents\PowerShell\` ou `Documents\WindowsPowerShell\` selon l'hôte) | copie (écrase, **avec backup**) | `install_profile.ps1`  | `windows\configs\Microsoft.PowerShell_profile.ps1`.       |
| `<dossier $PROFILE>\aliases.ps1`, `functions.ps1`                                                | `New-Item` si absent  | `install_profile.ps1`  | placeholders vides pour tes ajouts perso.                 |
| `$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`    | copie (avec backup, après `Confirm-Step`) | `install_profile.ps1`  | `windows\configs\windows-terminal-settings.json`.         |
| `…\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json`                      | idem (si présent)     | `install_profile.ps1`  | idem.                                                     |

> `purge_profile.ps1 -WithHistory` est le **seul** script qui touche `$env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt`. L'install standard ne le lit ni ne le modifie.

### Ce qui sort de `$HOME` (modifications système)

Ces actions affectent la machine **au-delà** du répertoire utilisateur. Elles nécessitent généralement les droits administrateur.

| OS      | Modification                                                              | Déclenchée par            | Effet                                                  |
| ------- | ------------------------------------------------------------------------- | ------------------------- | ------------------------------------------------------ |
| Linux   | `sudo <pm> install -y git[-core] zsh curl` (`apt`/`dnf`/`pacman`/`zypper`) | `install_terminal.sh`     | Paquets système requis (Zsh, git, curl).               |
| Linux   | `sudo <pm> install -y <powerline-fonts>`                                   | `install_powerline.sh`    | Polices Powerline (noms adaptés à la distro).          |
| Linux   | `sudo <pm> install -y <python> <pip> <pipx>` (si `MVNUEL_VIM_POWERLINE=1`) | `install_powerline.sh`    | Dépendances Python (support Vim, opt-in).              |
| Linux   | `pipx install powerline-status[==<version>]` (si `MVNUEL_VIM_POWERLINE=1`) | `install_powerline.sh`    | Module Python utilisateur (pas système, opt-in).       |
| macOS   | `brew install zsh git pipx`                                               | `install_powerline.sh`    | Dépendances Homebrew (formules).                       |
| macOS   | `pipx install powerline-status[==<version>]`                              | `install_powerline.sh`    | Module Python utilisateur.                             |
| Linux/macOS | `~/.local/bin/oh-my-posh` (binaire téléchargé, SHA256 vérifié)        | `install_terminal.sh`     | Moteur de prompt unifié (niveau utilisateur).          |
| Windows | `winget install JanDeDobbeleer.OhMyPosh [--version <X>]`                  | `install_terminal.ps1`    | Installation Oh My Posh à l'échelle utilisateur.       |
| Windows | `Install-Module Terminal-Icons z PSReadLine -Scope CurrentUser`           | `install_terminal.ps1`    | Modules PowerShell utilisateur.                        |
| Windows | `Uninstall-Module oh-my-posh` (l'ancien module déprécié)                  | `install_terminal.ps1`    | Nettoyage de l'ancien module avant la version binaire. |

### Restauration d'un fichier remplacé

Toutes les sauvegardes sont posées **à côté** du fichier original, ce qui rend la restauration triviale :

```bash
ls -lh ~/.zshrc.bak.mvnuel-*
mv ~/.zshrc.bak.mvnuel-20260101-103045 ~/.zshrc
```

```powershell
Get-ChildItem $PROFILE.CurrentUserCurrentHost.Replace('.ps1','*')
Move-Item "$($PROFILE.CurrentUserCurrentHost).bak.mvnuel.20260101-103045" $PROFILE.CurrentUserCurrentHost -Force
```

---

## 🧭 Matrice de compatibilité

### OS

| Plateforme              | Testé en CI (`runs-on`) | Versions supportées (best-effort) | Versions non supportées                       | Notes                                                                      |
| ----------------------- | ----------------------- | --------------------------------- | --------------------------------------------- | -------------------------------------------------------------------------- |
| **Linux**               | `ubuntu-latest` (24.04) | Ubuntu/Debian · Fedora · Arch · openSUSE | distros sans gestionnaire connu (ex. Alpine, NixOS) | Gestionnaires : `apt`, `dnf`, `pacman`, `zypper`. Profil de terminal : GNOME (dconf) si présent — autres terminaux en cours (`v1.4.0`). |
| **macOS**               | `macos-latest` (14/15)  | macOS 12 Monterey → 15 Sequoia    | macOS ≤ 11 (Homebrew abandonne progressivement) | Apple Silicon (M1/M2/M3) **et** Intel x86_64. Zsh est shell par défaut depuis Catalina. |
| **Windows**             | `windows-latest` (Server 2022) | Windows 10 21H2+ · Windows 11    | Windows ≤ 10 1809 (pas de winget)             | Tester aussi sur **Windows Terminal** récent pour les glyphes Nerd Font.   |

### Shells & langages

| Composant                        | Version minimale | Version recommandée  | Comment vérifier                          |
| -------------------------------- | ---------------- | -------------------- | ----------------------------------------- |
| **Bash** (Linux/macOS)           | 4.0              | 5.1+                 | `bash --version` (sur macOS, Bash 3.2 livré par défaut **ne suffit pas** ; les scripts s'exécutent via `#!/usr/bin/env bash`, donc Homebrew Bash ou Apple Bash 5+ via update suffit). |
| **Zsh** (Linux/macOS, runtime)   | 5.0              | 5.8+                 | `zsh --version`                           |
| **PowerShell** (Windows)         | 7.0 (Core, requis pour installer) | 7.4+ (Core)          | `$PSVersionTable.PSVersion`               |
| **Python** (macOS, plistlib)     | 3.6              | 3.10+                | `python3 --version` (optionnel — macOS uniquement, pour l'import auto Terminal.app). |
| **Python** (Linux, `powerline-status` via pipx) | 3.8 | 3.10+              | `python3 --version`                       |

### Outils utilisateur (à fournir / installés par les scripts)

| OS      | Outils **prérequis**            | Installés par les scripts                                                              |
| ------- | ------------------------------- | -------------------------------------------------------------------------------------- |
| Linux   | `apt-get`, `git`, `curl`, `vim` | `zsh`, `git-core`, Oh My Zsh, plug-ins zsh, `powerline-status` (pipx), `dconf-cli`, polices. |
| macOS   | **Homebrew**, `git`             | `zsh`, `pipx`, `python`, `coreutils`, Oh My Zsh, plug-ins zsh, `powerline-status`, polices. |
| Windows | **winget** (App Installer), PowerShell 7.0+ | Oh My Posh (winget), `Terminal-Icons`, `z`, `PSReadLine` (PowerShell Gallery), polices Nerd Font. |

### Outils de développement (CI / contributeurs)

| Outil                  | Version testée (CI) | Rôle                                                |
| ---------------------- | ------------------- | --------------------------------------------------- |
| **shellcheck**         | apt (`ubuntu-latest`, ≥ 0.9) | Lint des `.sh` (`scripts/lint.sh`).          |
| **shfmt**              | **v3.8.0** épinglée | Formatage des `.sh` (`shfmt -i 2 -bn -ci`).         |
| **PSScriptAnalyzer**   | dernière (PowerShell Gallery, `Install-Module -Scope CurrentUser`) | Lint des `.ps1` / `.psm1` / `.psd1`.                |
| **PowerShell Core**    | `pwsh` 7+ fourni par les runners GitHub | Exécution lint + smoke Windows.        |
| **GitHub Actions**     | `actions/checkout@v4`            | Workflow `.github/workflows/ci.yml` (5 jobs).       |

> Voir `tests/smoke.sh` et `tests/smoke.ps1` pour la liste précise des assertions par OS, et `.shellcheckrc` / `PSScriptAnalyzerSettings.psd1` pour les règles activées.

### Hors périmètre (assumé)

Ce que **Lucky Terminal v1.0.x** ne prend volontairement **pas** en charge — voir `TODO.md` pour les versions cibles d'évolution :

- **Distros Linux exotiques** (Alpine, NixOS, etc., sans `apt`/`dnf`/`pacman`/`zypper`) → non couvertes.
- **Shells alternatifs** (Bash login, Fish, Nushell) → reporté à `v2.0.0` (moteur Oh My Posh unifié).
- **Terminaux graphiques** autres que GNOME Terminal, Konsole, xfce4-terminal, Alacritty, Kitty, WezTerm, Terminal.app, iTerm2, Windows Terminal (ex. Terminator, Tilix) → non couverts.
- **WSL / WSL2** : non testé. Les scripts `linux/` peuvent fonctionner si `apt` + `dconf` sont présents, mais le profil GNOME Terminal n'a pas d'effet visible.

---

## 🧪 Exemples d'utilisation avancée

Au-delà du `./<os>/install.sh` qui suffit dans 95 % des cas, voici les scénarios où il vaut la peine de connaître les options.

### 1. Mode étape par étape (debug ciblé, install partielle)

Utile quand un step échoue ou qu'on veut juste les polices, juste Oh My Zsh, etc. L'orchestrateur `install.sh` enchaîne ces trois étapes dans cet ordre — les invoquer à la main donne le **même résultat** :

```bash
./linux/install_powerline.sh    # polices + Vim + powerline-status (pipx)
./linux/install_terminal.sh     # apt install zsh + Oh My Zsh
./linux/install_profile.sh      # plugins Zsh + ~/.zshrc + thème + dconf + chsh
```

```bash
./macos/install_powerline.sh    # brew + pipx + polices + ~/.vimrc
./macos/install_terminal.sh     # Oh My Zsh + ~/.aliases / ~/.functions
./macos/install_profile.sh      # plugins Zsh + ~/.zshrc + thème + Terminal.app
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_fonts.ps1 -Yes
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_terminal.ps1 -Yes
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_profile.ps1 -Yes
```

> **Ordre obligatoire** côté Linux/macOS : `install_profile.sh` exige que `~/.oh-my-zsh` existe. Sinon il sort en `LUCKY_EXIT_MISSING_FILE` (21) avec le message « Lancez d'abord : ./<os>/install_terminal.sh ».

### 2. Prévisualiser sans rien toucher (`--dry-run`)

Tous les scripts Bash supportent `--dry-run` (via les helpers `scripts/_common.sh`). Aucun fichier n'est créé / déplacé / supprimé : seul le **plan d'exécution** est affiché.

```bash
./linux/uninstall.sh --dry-run --yes
./linux/purge_zsh.sh --dry-run --yes --with-history
```

C'est exactement ce que fait la CI (jobs `smoke-linux` / `smoke-macos`) : `bash -n` puis `--help` puis `--dry-run --yes` sur les scripts destructeurs, pour s'assurer qu'ils ne crashent pas.

### 3. Mode non interactif (CI, provisioning, Ansible)

Pour scripter une install dans un pipeline ou une image Docker / VM :

```bash
./linux/install.sh --yes
./macos/install.sh --yes
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes
```

Combine avec les variables d'épinglage si l'environnement doit être **reproductible** :

```bash
OHMYZSH_INSTALL_SHA256="$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh | sha256sum | cut -d' ' -f1)" \
ZSH_SYNTAX_HIGHLIGHTING_REF="0.8.0" \
ZSH_AUTOSUGGESTIONS_REF="v0.7.1" \
POWERLINE_STATUS_VERSION="2.8.4" \
./linux/install.sh --yes
```

```powershell
$env:OHMYPOSH_VERSION = "26.18.0"
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes
```

### 4. Restaurer un fichier remplacé

Les scripts d'installation **sauvegardent** systématiquement la version précédente avant d'écraser. Tu retrouves la sauvegarde à côté du fichier d'origine.

```bash
ls -lht ~/.zshrc.bak.mvnuel-* | head
mv ~/.zshrc.bak.mvnuel-20260101-103045 ~/.zshrc
```

```bash
ls -lht ~/Library/Preferences/com.apple.Terminal.plist.bak.mvnuel-* 2>/dev/null
```

```powershell
$profile = $PROFILE.CurrentUserCurrentHost
Get-ChildItem -Path (Split-Path $profile) -Filter '*.bak.mvnuel.*' | Sort-Object LastWriteTime -Descending
Copy-Item "$profile.bak.mvnuel.20260101-103045" $profile -Force
```

> Pour Windows Terminal : la sauvegarde du `settings.json` est posée dans le même dossier `LocalState` que l'original, sous `settings.json.bak.mvnuel.<TS>`.

### 5. Désinstallation puis réinstallation propre

```bash
./linux/uninstall.sh --yes              # retire les ajouts, restaure tes fichiers
./linux/install.sh --yes                # réinstalle
```

Pour repartir de zéro côté zsh, intercale `./linux/purge_zsh.sh` (ajoute `--with-history` pour `~/.zsh_history`). **Il supprime aussi ton `~/.zshrc` et ses sauvegardes** : copie-les ailleurs avant.

Côté Windows :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\uninstall.ps1 -Yes
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes
```

> Sur Linux, ajouter `--apt` à `uninstall.sh` enlève aussi `fonts-powerline` (paquet système). Les autres paquets (`python3-pip`, `pipx`, `git`…) restent en place.

### 6. Mise à jour minimale (juste les configs)

Si Lucky Terminal est déjà installé et que tu as juste mis à jour le dépôt (nouveau `.zshrc` ou nouveau thème), pas besoin de tout réinstaller — relance uniquement l'étape `profile` :

```bash
git pull
./linux/install_profile.sh --yes        # ou ./macos/install_profile.sh --yes
```

```powershell
git pull
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install_profile.ps1 -Yes
```

C'est l'étape la moins coûteuse (pas de téléchargement réseau hors clones de plug-ins) et c'est elle qui copie le thème et le `$PROFILE`.

### 7. Forcer la mise à jour de PSReadLine (Windows)

Si une session PowerShell garde verrouillée une vieille version de PSReadLine, l'install lève le warning « PSReadLine n'a peut-être pas été mis à jour ». Solution : ferme **toutes** les sessions, puis relance avec le flag dédié :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1 -Yes -ForcePSReadLineUpdate
```

### 8. Importer Windows Terminal sans casser ta config

Le step `install_profile.ps1` propose (`Confirm-Step`) d'écraser le `settings.json` de Windows Terminal. **Si tu as déjà une config riche**, réponds `n` à la question, puis ouvre `windows\configs\windows-terminal-settings.json` et copie-colle juste le profil PowerShell + le bloc `schemes` Mvnuel dans ton `settings.json` existant.

---

## 🔒 Sécurité des sources & épinglage

Par défaut, les scripts installent les dernières versions des dépendances distantes (Oh My Zsh, plug-ins zsh, `powerline-status`, Oh My Posh). En CI ou en environnement sensible, on peut figer ces versions et vérifier l’intégrité des scripts téléchargés **sans modifier le code** : toutes les sources passent par HTTPS obligatoire, et chaque script distant est téléchargé dans un fichier temporaire (plus de `curl | sh` aveugle).

Variables d’environnement reconnues (toutes optionnelles, valeurs vides = comportement par défaut) :

| Variable                        | Scripts concernés                                                      | Effet                                                                                 |
| ------------------------------- | ---------------------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| `OHMYZSH_INSTALL_URL`           | `linux/install_terminal.sh`, `macos/install_terminal.sh`               | Surcharge l’URL du script installer Oh My Zsh (défaut : `ohmyzsh/ohmyzsh/master`).    |
| `OHMYZSH_INSTALL_SHA256`        | idem                                                                   | Si défini, le script vérifie le SHA256 du fichier téléchargé avant exécution.         |
| `ZSH_SYNTAX_HIGHLIGHTING_REF`   | `linux/install_profile.sh`, `macos/install_profile.sh`                 | Ref git (branche/tag) de `zsh-syntax-highlighting` (défaut : `master`).               |
| `ZSH_AUTOSUGGESTIONS_REF`       | idem                                                                   | Ref git (branche/tag) de `zsh-autosuggestions` (défaut : `master`).                   |
| `OHMYPOSH_VERSION`              | `linux/install_terminal.sh`, `macos/install_terminal.sh`               | Version épinglée du binaire oh-my-posh (défaut : `v33.6.1`).                          |
| `OHMYPOSH_SHA256`               | idem                                                                   | SHA256 attendu du binaire (défaut : lu dans `checksums.txt` de la release).           |
| `POWERLINE_STATUS_VERSION`      | `linux/install_powerline.sh`, `macos/install_powerline.sh`             | Si défini, `pipx install powerline-status==$VERSION`.                                 |
| `MVNUEL_VIM_POWERLINE`          | `linux/install_powerline.sh`                                           | `=1` installe pipx + powerline-status + `~/.vimrc` (support Vim, défaut : `0`).       |
| `MVNUEL_ENABLE_BASH`            | `linux/install_profile.sh`                                             | `=1` configure le prompt oh-my-posh dans `~/.bashrc`.                                 |
| `MVNUEL_ENABLE_FISH`            | `linux/install_profile.sh`                                             | `=1` configure le prompt oh-my-posh dans `~/.config/fish/config.fish`.                |
| `LUCKY_ALLOW_HTTP`              | tout script Bash utilisant les helpers                                 | `=1` pour autoriser les URLs `http://` (fortement déconseillé).                       |

Côté Windows, l’installer PowerShell accepte `-OhMyPoshVersion` (ou `$env:OHMYPOSH_VERSION`) pour transmettre `--version` à `winget install JanDeDobbeleer.OhMyPosh`.

Exemple d’install reproductible (Linux) :

```bash
OHMYZSH_INSTALL_SHA256="<sha256 du install.sh vérifié à la main>" \
ZSH_SYNTAX_HIGHLIGHTING_REF="0.8.0" \
ZSH_AUTOSUGGESTIONS_REF="v0.7.1" \
POWERLINE_STATUS_VERSION="2.8.4" \
./linux/install.sh --yes
```

Les helpers sous-jacents (`lucky_download`, `lucky_verify_sha256`, etc.) vivent dans `scripts/_common.sh` et sont disponibles pour tout nouveau script Bash du dépôt.

---

---

## 🚀 Migration v1.x → v2.0.0 (moteur de prompt unifié Oh My Posh)

La v2.0.0 remplace le moteur de prompt Zsh (`mvnuel-agnoster`, Oh My Zsh) par
**oh-my-posh** sur Linux/macOS. Windows était déjà sur oh-my-posh : il ne change
pas. Le framework Oh My Zsh reste installé (plugins `git`,
`zsh-syntax-highlighting`, `zsh-autosuggestions`).

### Ce qui change

| Avant (v1.x)                              | Après (v2.0.0)                                 |
| ----------------------------------------- | ---------------------------------------------- |
| Prompt rendu par `ZSH_THEME="mvnuel-agnoster"` (`.zsh-theme`) | Prompt rendu par `oh-my-posh init zsh` (`.omp.json`) |
| Thème : `~/.oh-my-zsh/themes/*.zsh-theme` | Thème : `~/.config/mvnuel/mvnuel.omp.json`     |
| `lucky-terminal theme set` réécrit `ZSH_THEME` | `theme set` copie le `.omp.json` + marqueur `~/.config/mvnuel/theme` |
| powerline-status installé par défaut (Vim) | opt-in via `MVNUEL_VIM_POWERLINE=1`            |

### Migration manuelle (si tu ne réinstalles pas)

```bash
# 1. Installe le binaire oh-my-posh (épinglé + SHA256)
bash linux/install_terminal.sh

# 2. Réapplique le profil (copie le nouveau ~/.zshrc + le .omp.json)
bash linux/install_profile.sh --yes

# 3. Recharge
exec zsh
```

> Ton ancien `~/.zshrc` (avec `ZSH_THEME`) est conservé en
> `~/.zshrc.bak.mvnuel-*` par `install_profile.sh` (depuis la v2.0.1). Restaure-le
> avec `./lucky-terminal rollback ~/.zshrc`.

### Shells additionnels (opt-in)

```bash
MVNUEL_ENABLE_BASH=1 MVNUEL_ENABLE_FISH=1 bash linux/install_profile.sh --yes
```

configure respectivement `~/.bashrc` et `~/.config/fish/config.fish` avec
l'initialisation oh-my-posh. Le shell de connexion reste zsh.

Le guide détaillé est dans [`RELEASE_NOTES/v2.0.0.md`](../RELEASE_NOTES/v2.0.0.md).
