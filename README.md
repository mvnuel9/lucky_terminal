<p align="center">
    <img src="./header.svg" alt="Lucky Terminal — thème Automnale multi-plateforme" width="100%" />
</p>

---

## Description

**Lucky Terminal** applique le thème terminal **Automnale** (couleurs chaudes, prompt
style Agnoster) sur **Linux**, **macOS** et **Windows**. Depuis la v2.0.0, le prompt
est rendu par **Oh My Posh** sur les trois OS (un seul moteur, un seul format
`.omp.json`). Clone le dépôt, lance **un** script selon ton OS, et retrouve un
environnement cohérent.

---

## 🖼️ Aperçu

| ![linux](./linux/linux.png) | ![macos](./macos/macos.png) | ![windows](./windows/powershell.png) |
| --------------------------- | --------------------------- | ------------------------------------ |
| Linux                       | macOS                       | Windows                              |

---

## 📋 Prérequis

- **Linux** : Ubuntu/Debian · Fedora · Arch · openSUSE (gestionnaire `apt`/`dnf`/`pacman`/`zypper` auto-détecté), `git`, terminal graphique pris en charge : GNOME Terminal, Konsole, xfce4-terminal, Alacritty, Kitty ou WezTerm.
- **macOS** : [Homebrew](https://brew.sh), Terminal.app ou iTerm2.
- **Windows** : PowerShell 7.0+ (Core), connexion Internet.

---

## 🚀 Installation

Depuis la **racine** du dépôt cloné (`lucky_terminal/`) :

```bash
# Linux
chmod +x linux/install.sh && ./linux/install.sh

# macOS
chmod +x macos/install.sh && ./macos/install.sh
```

```powershell
# Windows
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\install.ps1
```

> **Non interactif** : ajoute `--yes` (Bash) ou `-Yes` (PowerShell).
> **Étape par étape** : `install_powerline` → `install_terminal` → `install_profile`
> (Linux/macOS) ou `install_fonts` → `install_terminal` → `install_profile` (Windows).

---

### Paquet Debian / Ubuntu (à partir de la v2.1.0)

Téléchargez le `.deb` de la [dernière release](https://github.com/mvnuel9/lucky_terminal/releases/latest), puis :

```bash
sudo apt install ./lucky-terminal_<version>_all.deb
lucky-terminal install      # sans sudo : configure votre compte
```

Mise à jour : installez le nouveau `.deb`, puis `lucky-terminal update`.
Vos réglages personnels vont dans `~/.zshrc.local`, jamais remplacé.
Retrait : `lucky-terminal uninstall`, **puis** `sudo apt remove lucky-terminal`.

---

### Installateur Windows `.msi` (à partir de la v2.1.0)

Téléchargez le `.msi` de la dernière release et lancez-le (sans droits administrateur). Il ajoute la commande `lucky-terminal` et le raccourci « Configurer Lucky Terminal » ; ouvrez ensuite un nouveau terminal PowerShell 7 :

```powershell
lucky-terminal install
```

Le `.msi` n'est pas signé : Windows SmartScreen peut afficher un avertissement. Avant de le désinstaller, lancez `lucky-terminal uninstall` pour restaurer votre ancien profil.

---

## 🗑️ Désinstallation

```bash
./linux/uninstall.sh      # ou macos/uninstall.sh : retire les ajouts, restaure tes fichiers
./linux/purge_zsh.sh      # destructif : zsh, Oh My Zsh, ~/.zshrc ET ses sauvegardes
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\uninstall.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\purge_profile.ps1 -Yes -WithHistory
```

La désinstallation ne retire avec `--yes` que ce que Lucky Terminal a ajouté ; détail dans [docs/GUIDE.md](docs/GUIDE.md).

---

## 🧩 CLI unifiée

À partir de la v1.2.0, une commande unique regroupe les opérations courantes.

**Linux / macOS** (`./lucky-terminal`) :

```bash
./lucky-terminal install [--yes] [--dry-run] [--verbose]   # installe (OS auto-détecté)
./lucky-terminal uninstall [--yes] [--dry-run] [--verbose] # désinstalle
./lucky-terminal doctor                                   # diagnostique l'installation
./lucky-terminal update [--check] [--dry-run]             # met à jour vers la dernière release
./lucky-terminal report                                   # rapport de diagnostic (logs/)
./lucky-terminal rollback [--list] [<fichier>]            # restaure une sauvegarde
./lucky-terminal theme list|set|preview                   # gère les thèmes
./lucky-terminal bundle [options...]                       # génère les archives
./lucky-terminal version                                   # affiche la version
./lucky-terminal help                                      # aide
```

Les scripts historiques (`linux/install.sh`, etc.) restent utilisables directement.

💡 **Mise à jour automatique** : à chaque ouverture de terminal, Lucky Terminal
vérifie (une fois par jour) si une nouvelle version est disponible et vous
propose `lucky-terminal update`. Désactivable via `LUCKY_UPDATE_CHECK=0`.

🧹 **Filtrage de l'historique** (opt-in) : `MVNUEL_FILTER_FAILED_CMDS=1` retire
de l'historique les commandes « introuvables » pour ne pas polluer les
suggestions (zsh-autosuggestions / PSReadLine). Voir `docs/GUIDE.md`.

**Windows** (`./lucky-terminal.ps1`) :

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 install [-Yes] [-DryRun]
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 doctor
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 update [check]
pwsh -NoProfile -ExecutionPolicy Bypass -File .\lucky-terminal.ps1 theme set ocean
```

---

## 📚 Documentation

| Sujet                                              | Fichier                                                                 |
| -------------------------------------------------- | ----------------------------------------------------------------------- |
| Guide détaillé (dépannage, compatibilité, sécurité, exemples avancés) | [docs/GUIDE.md](docs/GUIDE.md) |
| Doc Linux                                          | [linux/README.md](linux/README.md)                                      |
| Doc macOS                                          | [macos/README.md](macos/README.md)                                      |
| Doc Windows                                        | [windows/README.md](windows/README.md)                                  |
| Arborescence fichier par fichier                   | [tree.txt](tree.txt)                                                    |

---

## 🔗 Ressources utiles

[Oh My Zsh](https://github.com/ohmyzsh/ohmyzsh) · [Powerline fonts](https://github.com/powerline/fonts) · [Nerd Fonts](https://www.nerdfonts.com/) · [Oh My Posh](https://ohmyposh.dev/) · Inspiration : [pixegami/terminal-profile](https://github.com/pixegami/terminal-profile)

---

## 📄 Licence

Ce projet est distribué sous licence **[MIT](LICENSE)**. Les polices embarquées conservent leurs licences d'origine.
