# Thèmes interchangeables — Lucky Terminal

Ce dossier regroupe les **variantes de thème** pour le prompt.

## Convention

Un sous-dossier par thème, nommé `<theme>/`, contenant :

| Fichier               | Cible                          |
| --------------------- | ------------------------------ |
| `<theme>.zsh-theme`   | Zsh (Oh My Zsh) — Linux/macOS  |
| `<theme>.omp.json`    | Oh My Posh — Windows (et pwsh) |

Le nom du dossier = le nom du thème = le préfixe des fichiers.

## Thèmes disponibles

| Nom         | Ambiance |
| ----------- | -------- |
| `automnale` | Thème par défaut : tons terreux/chauds (actuel). |
| `ocean`     | Variante bleutée (tons océan). |
| `foret`     | Variante verte (tons forêt). |

## Utilisation

Via la CLI (Linux/macOS) :

```bash
./lucky-terminal theme list          # liste les thèmes + thème actif
./lucky-terminal theme preview ocean # affiche la palette d'un thème
./lucky-terminal theme set ocean     # active un thème (Zsh)
```

`theme set` copie le `.zsh-theme` dans `~/.oh-my-zsh/themes/` et met à jour
`ZSH_THEME` dans `~/.zshrc` (avec sauvegarde préalable). Il faut rouvrir le
terminal pour voir le changement.

Côté Windows, le `.omp.json` est fourni pour chaque variante ; l'activation
automatique (équivalent PowerShell de `theme set`) arrivera avec le point
d'entrée PowerShell unifié.
