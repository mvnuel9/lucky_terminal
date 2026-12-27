# Configurations **macOS** (Mvnuel)

Fichiers utilisés **uniquement** par `macos/install.sh` (pas par les scripts Linux).

| Fichier | Rôle |
|--------|------|
| `.vimrc` | Vim + Powerline : chemins `pipx` typiques sous macOS |
| `.zshrc` | Zsh + Oh My Zsh + `dircolors` (GNU coreutils Homebrew) |
| `dircolors` | Couleurs `ls` — copie dédiée ; vous pouvez la faire diverger de `../../linux/configs/dircolors` |
| `mvnuel-agnoster.zsh-theme` | ⚠️ Legacy (v1.x) — plus utilisé depuis la v2.0.0 (prompt via oh-my-posh, thème `themes/*.omp.json`) |

**Linux** utilise le dossier **`linux/configs/`**. Pour garder les deux plateformes alignées, vous pouvez reporter manuellement les changements importants d’un côté à l’autre, ou copier ponctuellement :

```bash
# Exemple (legacy) : resynchroniser l'ancien thème depuis Linux vers macOS (à adapter)
cp ../../linux/configs/mvnuel-agnoster.zsh-theme ./mvnuel-agnoster.zsh-theme
```
