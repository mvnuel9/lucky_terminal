# Thèmes interchangeables — Lucky Terminal

Ce dossier regroupe les **variantes de thème** pour le prompt.

## Convention

Un sous-dossier par thème, nommé `<theme>/`, contenant :

| Fichier               | Cible                                                        |
| --------------------- | ------------------------------------------------------------ |
| `<theme>.omp.json`    | **Oh My Posh** — Linux / macOS / Windows (format unique)     |
| `<theme>.zsh-theme`   | ⚠️ **Legacy** (v1.x, Oh My Zsh) — conservé pour référence    |

Le nom du dossier = le nom du thème = le préfixe des fichiers.

Depuis la **v2.0.0**, le prompt est rendu par **oh-my-posh** sur les trois OS :
le `.omp.json` est le **seul format actif**. Les `.zsh-theme` (thème agnoster
de la v1.x) restent dans le dépôt à titre de référence mais ne sont plus
installés ni utilisés par l'installeur.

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
./lucky-terminal theme set ocean     # active un thème (Oh My Posh)
```

`theme set` copie le `.omp.json` dans `~/.config/mvnuel/mvnuel.omp.json` (avec
sauvegarde `.bak.mvnuel-*`) et écrit le marqueur `~/.config/mvnuel/theme`. Il
faut rouvrir le terminal pour voir le changement.

Côté Windows, le point d'entrée PowerShell fait exactement la même chose :
`pwsh -File .\lucky-terminal.ps1 theme set ocean`.
