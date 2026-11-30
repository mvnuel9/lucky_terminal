# Release Notes — Lucky Terminal

Ce dossier archive les notes de version publiées sur **GitHub Releases**.

## Convention de nommage

Un fichier par version publiée, nommé `v<X.Y.Z>.md` :

```
RELEASE_NOTES/
├── README.md        # Ce fichier (convention + modèle)
├── v1.0.0.md        # Changelog consolidé de la ligne v1.0.x
└── v1.1.0.md        # (à créer pour la prochaine release)
```

- Un fichier = une release `vX.Y.Z` (SemVer).
- Le tag Git correspondant doit exister et être poussé (`git tag -a vX.Y.Z …`).

## Lien avec scripts/release.sh

[`scripts/release.sh`](../scripts/release.sh) résout les notes de release dans cet ordre :

1. `--notes-file <fichier>`
2. `RELEASE_NOTES/v<VERSION>.md` (auto-détection)
3. notes génériques générées automatiquement

Il suffit donc de créer `RELEASE_NOTES/v1.1.0.md` **avant** de tagger `v1.1.0`
pour que la release GitHub soit créée avec ce contenu.

## Modèle

```markdown
# Lucky Terminal — Release Notes vX.Y.Z

## Description
<!-- Ce que cette version apporte, en une ou deux phrases. -->

## Nouveautés
- …

## Corrections
- …

## Notes de migration
<!-- Supprimer si aucune. -->

## Vérifications
- Lint : shellcheck + shfmt + PSScriptAnalyzer (CI verte)
- Smoke tests : Linux / macOS / Windows
```

## Historique

| Fichier             | Version | Tags                     | Dates                  |
| ------------------- | ------- | ------------------------ | ---------------------- |
| [v1.0.0.md](v1.0.0.md) | v1.0.x  | `v1.0.0` → `v1.0.3`      | 2026-04-22 → 2026-04-27 |
